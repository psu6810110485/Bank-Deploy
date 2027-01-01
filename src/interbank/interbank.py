"""Cloud Team - Phase 8: moves transfers between Bank A and Bank B.

When a customer of Bank A pays someone at Bank B, Bank A's own services take the
money out and record the payment in Bank A's ledger. This program finds those
payments and records the matching deposit in Bank B's ledger. It does the same
in the other direction.

Money is neither lost nor deposited twice:
  - The payment stays in the sender's ledger, so after a crash it is found again.
  - The deposit and the note "this payment is done" are saved in one database
    transaction: either both are stored or neither is.
"""

import logging
import os
import signal
import sys
import time

import psycopg2

POLL_SECONDS = float(os.getenv("POLL_SECONDS", "1"))
RETRY_SECONDS = 5

# Ledger ids can become visible slightly out of order when many payments are saved
# at the same moment, so every check also looks back at this many recent ids.
LOOKBACK_IDS = 1000

# Payments that were already deposited. It lives in the receiving bank's database.
# The time is part of the key because ids start again from 1 if a ledger is recreated.
CREATE_TABLE = """
    CREATE TABLE IF NOT EXISTS interbank_settled (
        from_route CHAR(9)   NOT NULL,
        payment_id BIGINT    NOT NULL,
        paid_at    TIMESTAMP NOT NULL,
        settled_at TIMESTAMP NOT NULL DEFAULT (now() AT TIME ZONE 'utc'),
        PRIMARY KEY (from_route, payment_id, paid_at)
    )
"""

LATEST_ID = "SELECT COALESCE(MAX(transaction_id), 0) FROM transactions"

FIND_PAYMENTS = """
    SELECT transaction_id, timestamp, from_acct, to_acct, amount
    FROM transactions
    WHERE transaction_id > %s AND transaction_id <= %s
      AND from_route = %s AND to_route = %s
    ORDER BY transaction_id
"""

MARK_SETTLED = """
    INSERT INTO interbank_settled (from_route, payment_id, paid_at)
    VALUES (%s, %s, %s)
    ON CONFLICT DO NOTHING
"""

ADD_DEPOSIT = """
    INSERT INTO transactions (from_acct, to_acct, from_route, to_route, amount, timestamp)
    VALUES (%s, %s, %s, %s, %s, now() AT TIME ZONE 'utc')
"""

log = logging.getLogger("interbank")


class Bank:
    """One bank: its name, routing number and ledger database."""

    def __init__(self, prefix):
        self.name = os.environ[f"{prefix}_NAME"]
        self.routing = os.environ[f"{prefix}_ROUTING_NUM"]
        self._db_url = os.environ[f"{prefix}_LEDGER_DB_URL"]
        self._conn = None

    def connect(self):
        """Return an open connection, creating it (and our table) if needed."""
        if self._conn is None:
            # The timeouts make a dead database fail fast instead of hanging.
            conn = psycopg2.connect(self._db_url, connect_timeout=5,
                                    options="-c statement_timeout=10000",
                                    keepalives_idle=5, keepalives_interval=5,
                                    keepalives_count=3, tcp_user_timeout=15000)
            try:
                with conn, conn.cursor() as cur:
                    cur.execute(CREATE_TABLE)
            except psycopg2.Error:
                conn.close()
                raise
            self._conn = conn
            log.info("connected to %s", self.name)
        return self._conn

    def disconnect(self):
        """Drop the connection, so that the next use opens a new one."""
        if self._conn is not None:
            self._conn.close()
            self._conn = None


class Route:
    """Transfers in one direction, for example from Bank A to Bank B."""

    def __init__(self, sender, receiver):
        self.sender = sender
        self.receiver = receiver
        self._checked_id = 0   # newest ledger id seen so far
        self._done = set()     # recent payments known to be settled

    def settle_new_payments(self):
        """Find payments that were not deposited yet, and deposit them."""
        with self.sender.connect() as conn, conn.cursor() as cur:
            cur.execute(LATEST_ID)
            latest_id = cur.fetchone()[0]
            cur.execute(FIND_PAYMENTS, (self._checked_id - LOOKBACK_IDS, latest_id,
                                        self.sender.routing, self.receiver.routing))
            payments = cur.fetchall()

        for payment in payments:
            key = payment[:2]
            if key not in self._done:
                self._settle(*payment)
                self._done.add(key)

        # Only move forward after every payment above was settled.
        self._checked_id = latest_id
        self._done = {key for key in self._done if key[0] > latest_id - LOOKBACK_IDS}

    def _settle(self, payment_id, paid_at, from_acct, to_acct, amount):
        # `with conn` is one transaction: it commits at the end, or undoes
        # everything if any statement fails.
        with self.receiver.connect() as conn, conn.cursor() as cur:
            cur.execute(MARK_SETTLED, (self.sender.routing, payment_id, paid_at))
            if cur.rowcount == 0:
                return  # deposited earlier, for example before a restart
            cur.execute(ADD_DEPOSIT, (from_acct, to_acct, self.sender.routing,
                                      self.receiver.routing, amount))
        log.info("settled payment %s from %s to %s: %.2f",
                 payment_id, self.sender.name, self.receiver.name, amount / 100)


def main():
    """Check both directions forever."""
    logging.basicConfig(level=logging.INFO, stream=sys.stdout,
                        format="%(asctime)s %(levelname)s %(message)s")
    # Stop at once when Kubernetes asks. An unfinished transaction is undone.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))

    bank_a, bank_b = Bank("BANK_A"), Bank("BANK_B")
    routes = []
    log.info("started")

    while True:
        try:
            if not routes:
                routes = [Route(bank_a, bank_b), Route(bank_b, bank_a)]
            for route in routes:
                route.settle_new_payments()
            time.sleep(POLL_SECONDS)
        except psycopg2.Error as err:
            log.error("database problem, retrying in %s s: %s", RETRY_SECONDS,
                      str(err).strip())
            bank_a.disconnect()
            bank_b.disconnect()
            # Check both ledgers from the start again, in case one was recreated.
            routes = []
            time.sleep(RETRY_SECONDS)


if __name__ == "__main__":
    main()
