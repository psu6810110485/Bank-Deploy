"""Cloud Run function (2nd gen) to handle Cloud Monitoring alerts from Pub/Sub."""

import base64
import binascii
import json
from datetime import datetime, timezone
from typing import Any

import functions_framework
from cloudevents.http import CloudEvent


def _log_json(severity: str, message: str, **fields: Any) -> None:
    """Emit a single-line structured JSON log recognized by Cloud Logging."""
    payload = {
        "severity": severity,
        "message": message,
        **fields,
    }
    print(json.dumps(payload, ensure_ascii=False), flush=True)


def _format_timestamp(raw_value: Any) -> str | None:
    """Convert Unix epoch seconds or ISO string into an ISO-8601 UTC string."""
    if raw_value is None:
        return None
    if isinstance(raw_value, (int, float)) and not isinstance(raw_value, bool):
        try:
            return datetime.fromtimestamp(raw_value, tz=timezone.utc).isoformat()
        except (OverflowError, ValueError, OSError):
            return None
    if isinstance(raw_value, str) and raw_value.strip():
        return raw_value.strip()
    return None


@functions_framework.cloud_event
def handle_alert(cloud_event: CloudEvent) -> None:
    """Decode a Pub/Sub alert CloudEvent and log structured alert details."""
    event_id = cloud_event.get("id")
    event_data = cloud_event.data

    if not isinstance(event_data, dict):
        _log_json(
            "WARNING",
            "Malformed alert event: CloudEvent data is not a JSON object",
            event_id=event_id,
            reason="invalid_event_data",
        )
        return

    pubsub_message = event_data.get("message")
    if not isinstance(pubsub_message, dict):
        _log_json(
            "WARNING",
            "Malformed alert event: missing Pub/Sub message object",
            event_id=event_id,
            reason="missing_message",
        )
        return

    encoded_data = pubsub_message.get("data")
    if not isinstance(encoded_data, str) or not encoded_data:
        _log_json(
            "WARNING",
            "Malformed alert event: missing or empty base64 message data",
            event_id=event_id,
            reason="missing_data",
        )
        return

    try:
        decoded_bytes = base64.b64decode(encoded_data, validate=True)
        decoded_text = decoded_bytes.decode("utf-8")
        alert_payload = json.loads(decoded_text)
    except (binascii.Error, ValueError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        _log_json(
            "WARNING",
            "Malformed alert event: failed to decode base64/UTF-8/JSON payload",
            event_id=event_id,
            reason="decode_error",
            error=str(exc),
        )
        return

    if not isinstance(alert_payload, dict):
        _log_json(
            "WARNING",
            "Malformed alert event: decoded JSON payload is not an object",
            event_id=event_id,
            reason="invalid_payload_type",
        )
        return

    incident = alert_payload.get("incident")
    if not isinstance(incident, dict):
        _log_json(
            "WARNING",
            "Malformed alert event: missing 'incident' object in payload",
            event_id=event_id,
            reason="missing_incident",
        )
        return

    alert_name = (
        incident.get("policy_name")
        or incident.get("condition_name")
        or "unknown"
    )
    state = incident.get("state") or "unknown"
    raw_time = (
        incident.get("ended_at")
        if state == "closed" and incident.get("ended_at") is not None
        else incident.get("started_at")
    )
    timestamp = _format_timestamp(raw_time) or _format_timestamp(
        pubsub_message.get("publishTime") or cloud_event.get("time")
    )
    summary = incident.get("summary") or ""

    _log_json(
        "INFO",
        f"Alert received: {alert_name} [{state}]",
        event_id=event_id,
        alert_name=alert_name,
        state=state,
        timestamp=timestamp,
        summary=summary,
        incident_id=incident.get("incident_id"),
    )
