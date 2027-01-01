# CloudBankOps: คู่มือทีมและแผนงาน

ระบบธนาคารจำลองแบบ Microservices บน Google Kubernetes Engine พร้อมการจัดการโครงสร้างพื้นฐานอัตโนมัติ
จัดทำโดย Cloud Team (Sec 01 กลุ่มที่ 3) ต่อยอดจาก [Bank of Anthos](https://github.com/GoogleCloudPlatform/bank-of-anthos) ของ Google

| | |
|---|---|
| Repository | <https://github.com/psu6810110485/Bank-Deploy> |
| Branch หลักของทีม | `cloud-team` (ไม่ใช่ `main`) |
| สถานะ ณ 1 ม.ค. 2570 | โค้ด Phase 1–4 และ Terraform ของ Phase 5, 7 เสร็จ (ตั้งแต่ Phase 3 ยังไม่ apply) |
| รายงานความคืบหน้า | 29 ธ.ค. 2569 |
| นำเสนอจริง | 4 ม.ค. 2570 |

## แผนใหม่ (1 ม.ค. 2570)

อาจารย์แนะนำให้ระบบสเกลใหญ่ขึ้น ทีมจึงเพิ่ม 3 เรื่อง

1. **รับผู้ใช้ได้มากขึ้น:** ใช้ VM รัน Locust (โปรแกรมจำลองผู้ใช้) ยิงเข้า Load Balancer เพื่อโชว์ autoscaling
2. **มีหลายธนาคาร:** deploy แอปชุดเดิม 2 ครั้งใน cluster เดียว แยก namespace เป็น `bank-a` และ `bank-b`
3. **โอนเงินข้ามธนาคาร (Phase 8):** พัสกรทำใน branch แยก `feat/interbank` และรวมเมื่อระบบหลักทำงานแล้วเท่านั้น ถ้าไม่ทันภายในวันที่ 2 ม.ค. ให้นำเสนอเป็นแผนต่อยอด

ใช้ cluster เดียวเพื่อคุมค่าใช้จ่ายและให้ทันเวลา **ยังต้องถามอาจารย์** ว่า 2 ธนาคารใน cluster เดียวพอไหม และข้อ 3 เป็นข้อบังคับหรือไม่

**เริ่มอ่านตรงไหน:** อาณกรและชินดนัยไปที่ [ส่วนที่ 4](#ส่วนที่-4-คู่มือเริ่มงานและพร้อมต์สำหรับ-ai) ได้เลย แล้วค่อยย้อนมาดูภาพรวม

## กฎ 4 ข้อที่ทุกคนต้องรู้

1. **พัสกรรัน `terraform apply` และ `terraform destroy` คนเดียว** ไฟล์ state (สมุดจดว่า Terraform สร้างอะไรไปแล้ว) อยู่ใน Cloud Shell ของพัสกร ถ้าคนอื่นรันด้วยจะสร้างของซ้ำหรือชนกัน
2. **แก้เฉพาะไฟล์ที่ตัวเองเป็นเจ้าของ** ตาม[ส่วนที่ 3](#ส่วนที่-3-แบ่งงาน-3-คน) ถ้าต้องแก้ไฟล์คนอื่น ให้บอกเจ้าของไฟล์
3. **ห้าม commit กุญแจ รหัสผ่าน หรือ `terraform.tfvars`** เพราะ repo นี้เป็น public
4. **เปิด cluster เฉพาะตอนทดสอบ เสร็จแล้วลบ** ปิดคอมไม่ได้หยุดค่าใช้จ่าย

---

## ส่วนที่ 1: ตอนนี้มีอะไร และยังขาดอะไร

### โครงสร้างไฟล์จริงใน repo

```text
Bank-Deploy/
├── cloudbuild.yaml          ทีมเขียน: build, push และ deploy หน้าเว็บ
├── Makefile                 ทีมเพิ่มคำสั่งชุด Cloud Team ท้ายไฟล์
├── .gitignore               ทีมเพิ่มรายการกันกุญแจและค่าลับ
├── terraform-gke/           ทีมเขียน
│   ├── providers.tf         ผู้ให้บริการและ API ที่ต้องเปิด
│   ├── variables.tf         ค่าที่ปรับได้
│   ├── terraform.tfvars.example
│   ├── network.tf           VPC, subnet และ Cloud NAT
│   ├── gke.tf               cluster และ node pool แบบ autoscaling
│   ├── artifact-registry.tf ที่เก็บ image
│   └── outputs.tf           ค่าที่แสดงหลัง apply
├── kubernetes-manifests/    ของ Google, ทีมปรับ frontend.yaml
├── src/                     โค้ดแอปของ Google, ทีมปรับหน้าเว็บ
├── extras/                  ตัวอย่างเสริมของ Google (HPA, backup, JWT ฯลฯ)
├── iac/                     ตัวอย่าง Terraform ของ Google (ทีมไม่ได้ใช้)
└── docs/                    เอกสารของ Google
```

ยังไม่มีโฟลเดอร์ `k8s-extras/` แต่ `Makefile` อ้างถึงแล้ว ดังนั้น `make deploy-gke` และ `make deploy-extras` จะยังไม่ผ่านจนกว่างานของพัสกรและอาณกรในโฟลเดอร์นี้จะเสร็จ

### สถานะแต่ละ Phase

| Phase | งาน | โค้ด | ใช้งานจริงบน GCP |
|---|---|---|---|
| 1 | branding, Cloud Build, Makefile, .gitignore | ✅ | Cloud Build ยังไม่เคยรัน |
| 2 | Terraform, VPC, subnet | ✅ | ✅ สร้างแล้ว |
| 3 | GKE, Artifact Registry | ✅ | ❌ ยังไม่ apply |
| 4 | IAM, Workload Identity, ค่าตั้งต้นของ 2 ธนาคาร | ✅ | ❌ ยังไม่ apply |
| 5 | Backup, Snapshot | 🟡 Terraform เสร็จ เหลือ CronJob และดิสก์ถาวร | ❌ |
| 6 | Pub/Sub, Alert, Cloud Function | ❌ | ❌ |
| 7 | หน้าเว็บ image ของทีม, HPA, deploy 2 ธนาคาร, VM ยิงโหลด | 🟡 VM เสร็จ ที่เหลือยังไม่เริ่ม | ❌ |
| 8 | โอนเงินข้ามธนาคาร (ทำถ้าทัน) | ✅ ทดสอบใน Docker ผ่าน | ❌ |

ก่อน Phase 2 ทีมเคยลอง deploy บน cluster ชั่วคราวชื่อ `bank-test` จนทั้ง 9 ส่วนทำงาน แล้วลบทิ้งเพื่อประหยัดเครดิต

### เทียบกับเกณฑ์คะแนน

✅ ทำแล้ว · 🟡 มีบางส่วน หรือต้องถามอาจารย์ · ❌ ยังขาด

| Category | หัวข้อ | สถานะ | มีอะไรแล้ว / ต้องทำอะไรเพิ่ม | ผู้รับผิดชอบ |
|---|---|:-:|---|---|
| **I** | docker | ✅ | build และรันหน้าเว็บบนเครื่องผ่านแล้ว | อาณกร |
| | Cloud Build / Cloud Run | 🟡 | มี `cloudbuild.yaml` แต่ต้องรันจริงให้ขึ้น SUCCESS | ชินดนัย |
| | cloud function | ❌ | สร้างตัวรับแจ้งเตือนจาก Pub/Sub | ชินดนัย |
| | vm | 🟡 | มีโค้ด `loadtest-vm` สำหรับยิงโหลดแล้ว ต้องเปิดใช้จริง | พัสกร |
| | proxmox | ❌ | งานเสริม | พัสกร |
| **II** | terraform | ✅ | `terraform-gke/` | พัสกร |
| | yaml | ✅ | `kubernetes-manifests/`, `cloudbuild.yaml` | อาณกร |
| | git | ✅ | branch และ commit แยกตามงาน | ทุกคน |
| | makefile | ✅ | เขียนแล้ว ต้องลองรันจริงก่อนนำเสนอ | อาณกร |
| | Dockerfile | 🟡 | `src/frontend/Dockerfile` ยังเป็นของ Google ต้องปรับปรุงเอง | อาณกร |
| **III** | k8s | ✅ | เคย deploy ครบ 9 ส่วน | อาณกร |
| | load balancer | ✅ | Service ของ frontend เป็นแบบ `LoadBalancer` | อาณกร |
| | autoscaling | 🟡 | มี node autoscaling ใน `gke.tf` ขาด HPA และผลทดสอบจาก VM | อาณกร + พัสกร |
| | pub/sub | ❌ | สร้าง topic รับแจ้งเตือน | ชินดนัย |
| **IV** | IAM | ❌ | สิทธิ์เท่าที่จำเป็น และ Workload Identity | พัสกร |
| | Security | 🟡 | มี `.gitignore` และ pod ที่ไม่รันด้วย root ขาดเรื่องสิทธิ์และกุญแจ JWT ของทีม | พัสกร |
| | Backup | ❌ | CronJob สำรองฐานข้อมูลลง Cloud Storage | พัสกร + อาณกร |
| | Snapshot | ❌ | ต้องย้ายฐานข้อมูลจาก `emptyDir` ไปดิสก์ถาวรก่อน | พัสกร + อาณกร |
| | Monitoring | 🟡 | เปิดไว้ใน `gke.tf` ขาด dashboard | ชินดนัย |
| | alert | ❌ | แจ้งเตือนเมื่อ CPU สูง | ชินดนัย |
| **V** | multithreading | 🟡 | แอปมีอยู่แล้ว (ดูด้านล่าง) ถามอาจารย์ว่านับไหม | อาณกร |
| | parallel programming | 🟡 | เหมือนด้านบน | อาณกร |
| | concurrency | 🟡 | ใช้ load test จาก VM แสดงผู้ใช้พร้อมกัน | อาณกร + พัสกร |
| | FinOps | 🟡 | ตั้งแจ้งเตือนงบแล้ว ขาดรายงานค่าใช้จ่าย | ชินดนัย |
| | Multiusers | 🟡 | แอปมีหลายผู้ใช้อยู่แล้ว และจะมี 2 ธนาคาร ถามอาจารย์ว่านับไหม | อาณกร |
| | Hybrid Clouds | ❌ | งานเสริม ทำคู่กับ proxmox | พัสกร |
| | IoTs | ❌ | ไม่อยู่ในแผน เพราะไม่เข้ากับระบบธนาคาร | – |
| **VI** | Other I–III | 🟡 | เสนอ Artifact Registry, Cloud Trace, Locust load test | ชินดนัย / อาณกร |

**หลักฐาน Category V ในโค้ดของ Google**

- `src/frontend/frontend.py`: ใช้ `TracedThreadPoolExecutor(max_workers=3)` ขอยอดเงิน ประวัติ และรายชื่อพร้อมกัน
- `src/frontend/Dockerfile`: รันเว็บด้วย `gunicorn --threads 4`
- `LedgerReader.java` ใน `balancereader` และ `transactionhistory`: มี thread เบื้องหลังคอยอ่านรายการใหม่

ส่วนนี้ทีมไม่ได้เขียนเอง ตอนนำเสนอให้บอกตามจริงว่าเป็นของต้นฉบับ แล้วแสดงผลที่ทีมทดสอบเอง

---

## ส่วนที่ 2: สถาปัตยกรรมระบบ

เส้นทึบคือมีโค้ดแล้ว เส้นประคือส่วนที่จะทำใน Phase 4–8

```mermaid
flowchart TB
    user(["ผู้ใช้"]) --> lba["Load Balancer A"]
    user -.-> lbb["Load Balancer B"]
    vm["VM: loadtest-vm (Locust)"] -.-> lba

    subgraph gke["GKE: bank-of-anthos-cluster (2-3 nodes)"]
        subgraph a["namespace: bank-a"]
            appa["แอปธนาคาร A"] --> dba[("accounts-db<br/>ledger-db")]
        end
        subgraph b["namespace: bank-b"]
            appb["แอปธนาคาร B"] -.-> dbb[("accounts-db<br/>ledger-db")]
        end
        inter["interbank (Phase 8)"]
    end

    lba --> appa
    lbb -.-> appb
    dba -.-> inter
    dbb -.-> inter
    dba -.-> gcs[("Cloud Storage<br/>เก็บ 7 วัน")]
    dbb -.-> gcs
    dba -.-> snap["Disk Snapshot"]
    dbb -.-> snap

    subgraph ops["เฝ้าระบบและแจ้งเตือน"]
        mon["Cloud Monitoring"]
        alert["CPU Alert"]
        topic["Pub/Sub: bank-alerts"]
        fn["Cloud Function: alert-handler"]
        logs["Cloud Logging"]
    end

    gke --> mon
    mon -.-> alert
    alert -.-> topic
    topic -.-> fn
    fn -.-> logs

    subgraph cicd["สร้างระบบและส่งโค้ด"]
        git["GitHub"]
        cb["Cloud Build"]
        ar["Artifact Registry"]
        tf["Terraform"]
    end

    git --> cb
    cb --> ar
    ar -.-> gke
    git --> tf
    tf --> gke
    budget["Budget Alert 1,000 บาท"]
```

ข้างในแอปของแต่ละธนาคารมีส่วนประกอบเหมือนกัน

```mermaid
flowchart LR
    fe["frontend"] --> us["userservice"] & ct["contacts"] & lw["ledgerwriter"] & br["balancereader"] & th["transactionhistory"]
    us --> adb[("accounts-db")]
    ct --> adb
    lw --> ldb[("ledger-db")]
    lw --> br
    br --> ldb
    th --> ldb
```

### ระบบทำงานอย่างไร

1. **เข้าเว็บ:** แต่ละธนาคารมี Load Balancer ของตัวเอง ซึ่งส่งต่อไปที่ `frontend` ของธนาคารนั้น
2. **ล็อกอิน:** `frontend` ส่งชื่อและรหัสให้ `userservice` ตรวจกับ `accounts-db` แล้วได้ JWT (บัตรผ่านดิจิทัล) กลับมา
3. **ดูหน้าแรก:** `frontend` ขอยอดเงิน ประวัติ และรายชื่อพร้อมกันจาก 3 บริการ
4. **โอนเงิน:** `ledgerwriter` ตรวจยอดกับ `balancereader` แล้วบันทึกลง `ledger-db`
5. **เพิ่มเครื่องเอง:** HPA เพิ่ม pod เมื่อ CPU สูง ถ้า node ไม่พอ Cluster Autoscaler จะเพิ่มจาก 2 เป็น 3
6. **สำรองข้อมูล:** CronJob ของแต่ละธนาคารคัดลอกฐานข้อมูลลง Cloud Storage คนละโฟลเดอร์ และมี snapshot ของดิสก์
7. **แจ้งเตือน:** Monitoring พบ CPU สูง → ส่งเข้า Pub/Sub → Cloud Function อ่านและบันทึกเหตุการณ์
8. **ส่งโค้ดใหม่:** สั่ง Cloud Build ให้ build หน้าเว็บ เก็บใน Artifact Registry แล้ว deploy (ตอนนี้ยังสั่งด้วยมือ)
9. **คุมค่าใช้จ่าย:** ใช้ Budget Alert และลบ cluster กับ VM เมื่อไม่ใช้
10. **ยิงโหลด:** VM รัน Locust จำลองผู้ใช้เข้า Load Balancer A → CPU สูง → HPA เพิ่ม pod → ถ้า node เต็มจะเพิ่ม node ที่ 3

### โอนเงินข้ามธนาคาร (Phase 8 ทำถ้าทัน)

1. ผู้ใช้ธนาคาร A เลือกธนาคารปลายทางเป็น B ในหน้าโอนเงิน แล้วกรอกเลขบัญชีกับจำนวนเงิน
2. `ledgerwriter` ของ A ตรวจยอดและหักเงิน ส่วนนี้ระบบเดิมรองรับอยู่แล้ว จึงไม่ต้องแก้โค้ด Java
3. `interbank` ตรวจ `ledger-db` ของ A ทุก 1–2 วินาที หารายการที่โอนไป B
4. `interbank` บันทึกเงินเข้าใน `ledger-db` ของ B พร้อมจดเลขรายการที่ทำแล้วใน transaction เดียวกัน เงินจึงไม่เข้าซ้ำ
5. ผู้ใช้ B รีเฟรชหน้าเว็บแล้วเห็นเงินเข้า การโอนจาก B ไป A ทำงานแบบเดียวกัน

- ถ้า `interbank` ล่ม เงินไม่หาย เพราะรายการยังอยู่ใน `ledger-db` ของต้นทาง เมื่อกลับมาจะทำต่อ
- ถ้าหน้าเว็บไม่ได้ส่งธนาคารปลายทางมา ให้ถือว่าโอนภายในธนาคารเดิม สคริปต์ Locust จึงใช้ต่อได้
- ไม่ใช้ Pub/Sub กับการโอน เพื่อลดจุดที่พังได้ ส่วน Pub/Sub ใช้กับการแจ้งเตือน
- `interbank` ทำงานภายใน cluster ไม่ใช้ IP สาธารณะ

**ข้อจำกัดของรุ่นแรก:** ถ้าโอนไปเลขบัญชีที่ไม่มีจริง เงินจะไม่ถูกคืน (ระบบเดิมก็ไม่ตรวจเลขบัญชี) และยังบันทึกผู้รับต่างธนาคารเป็นรายชื่อไม่ได้

---

## ส่วนที่ 3: แบ่งงาน 3 คน

พัสกรรับงานโครงสร้างพื้นฐานต่อ เพราะเขียน Phase 2–3 และถือไฟล์ state อยู่
เลขในชื่อ branch เป็นเลขบทบาท ไม่ใช่ลำดับรายชื่อ

| | พัสกร | อาณกร | ชินดนัย |
|---|---|---|---|
| **บทบาท** | Infrastructure, IAM, Security | Kubernetes, Docker, Autoscaling | CI/CD, Events, Monitoring, FinOps |
| **Branch** | `feat/member1-infra` | `feat/member2-k8s-services` | `feat/member3-cicd-observability` |
| **Phase** | 4, 5 และ VM ของ 7 | 7 และส่วน k8s ของ 5 | 6 และ Cloud Build |

**Phase 8 เป็นของพัสกร** ทำใน branch `feat/interbank` เพื่อนไม่ต้องแก้อะไรเพิ่ม แต่ห้ามแก้ไฟล์ของ Phase 8 ในตารางด้านล่าง

### เจ้าของไฟล์

| ไฟล์ | สถานะ | งาน |
|---|---|---|
| **พัสกร** | | |
| `terraform-gke/iam.tf` | สร้างใหม่ | service account และสิทธิ์ |
| `terraform-gke/storage-backup.tf` | สร้างใหม่ | bucket เก็บ 7 วัน และตาราง snapshot |
| `terraform-gke/loadtest-vm.tf` | สร้างใหม่ | VM ที่ติดตั้ง Locust และ firewall สำหรับ SSH ผ่าน IAP |
| `terraform-gke/gke.tf` | แก้ | ให้ node ใช้ service account ของทีม |
| `terraform-gke/providers.tf` | แก้ | เปิด API ของ Cloud Functions, Cloud Run, Eventarc และเพิ่ม provider `archive` |
| `terraform-gke/` ไฟล์อื่นที่มีอยู่แล้ว | ดูแล | – |
| `k8s-extras/banks/bank-a.yaml`, `bank-b.yaml` | สร้างใหม่ | namespace และ ConfigMap `environment-config` ของแต่ละธนาคาร |
| `kubernetes-manifests/config.yaml` | แก้ | เอา service account ของโปรเจกต์ Google ออก และย้าย `environment-config` ไปไว้ในไฟล์ของแต่ละธนาคาร |
| `src/interbank/` | สร้างใหม่ (Phase 8) | โปรแกรมย้ายรายการโอนระหว่างธนาคาร |
| `k8s-extras/interbank.yaml` | สร้างใหม่ (Phase 8) | deploy `interbank` 1 pod |
| `src/frontend/frontend.py`, `templates/index.html`, `static/scripts/index.js` | แก้ (Phase 8) | ช่องเลือกธนาคารปลายทาง |
| `.gitignore`, `README2.md` | ดูแล | – |
| **อาณกร** | | |
| `k8s-extras/frontend-gke.yaml` | สร้างใหม่ | หน้าเว็บที่ใช้ image ของทีม |
| `k8s-extras/hpa-frontend.yaml` | สร้างใหม่ | เพิ่ม pod หน้าเว็บอัตโนมัติ |
| `k8s-extras/hpa-ledgerwriter.yaml` | สร้างใหม่ | เพิ่ม pod ระบบโอนเงินอัตโนมัติ |
| `k8s-extras/backup-cronjob.yaml` | สร้างใหม่ | สำรองฐานข้อมูล |
| `k8s-extras/capacity-test.yaml` | สร้างใหม่ | บังคับให้ node เพิ่มจาก 2 เป็น 3 |
| `kubernetes-manifests/` ยกเว้น `config.yaml` | แก้ | ปิด tracing/metrics ของ Java, ให้ฐานข้อมูลใช้ดิสก์ถาวร และปิด `loadgenerator` |
| `src/frontend/Dockerfile` | แก้ | แก้คำเตือนตอน build |
| `Makefile` | แก้ | ให้ deploy ได้ทั้ง 2 ธนาคาร ใช้หน้าเว็บของทีม และสั่งยิงโหลดจาก VM |
| **ชินดนัย** | | |
| `cloudbuild.yaml` | แก้ | ใช้ service account ของทีม และอัปเดตหน้าเว็บทั้ง 2 ธนาคาร |
| `terraform-gke/monitoring.tf` | สร้างใหม่ | Pub/Sub, alert, dashboard |
| `terraform-gke/cloud-function.tf` | สร้างใหม่ | ตัว Cloud Function |
| `functions/alert-handler/main.py` | สร้างใหม่ | โค้ดอ่านแจ้งเตือน |
| `functions/alert-handler/requirements.txt` | สร้างใหม่ | ไลบรารีที่ใช้ |
| `docs/cloud-team/finops.md` | สร้างใหม่ | รายงานค่าใช้จ่าย |

### ชื่อกลางที่ทุกคนต้องใช้ให้ตรงกัน

งานของแต่ละคนเชื่อมกันด้วยชื่อเหล่านี้ ห้ามเปลี่ยนโดยไม่บอกทีม

| สิ่งที่ใช้ | ชื่อ | คนสร้าง | คนใช้ |
|---|---|---|---|
| GKE cluster | `bank-of-anthos-cluster` | พัสกร | ทุกคน |
| Artifact Registry | `bank-of-anthos` (asia-southeast1) | พัสกร | อาณกร, ชินดนัย |
| ที่อยู่ image หน้าเว็บ | `asia-southeast1-docker.pkg.dev/PROJECT_ID/bank-of-anthos/frontend:latest` | ชินดนัย | อาณกร |
| Namespace ของธนาคาร | `bank-a` และ `bank-b` | พัสกร | ทุกคน |
| เลข routing (`LOCAL_ROUTING_NUM`) | A = `883745000`, B = `883745001` | พัสกร | อาณกร |
| ชื่อธนาคาร (`BANK_NAME`) | `Cloud Team Bank A` และ `Cloud Team Bank B` | พัสกร | อาณกร |
| Secret กุญแจ JWT | `jwt-key` แยกกุญแจคนละชุดในแต่ละ namespace | อาณกร (ผ่าน `Makefile`) | แอป |
| ธนาคารปลายทาง (Phase 8) | `PEER_BANK_NAME` และ `PEER_ROUTING_NUM` ใน `environment-config` | พัสกร | หน้าเว็บ |
| Namespace ของตัวกลางโอนเงิน (Phase 8) | `interbank` | พัสกร | พัสกร |
| VM ยิงโหลด | `loadtest-vm` | พัสกร | อาณกร |
| ไฟล์ Locust บน VM | `/opt/loadtest/locustfile.py` | พัสกร | อาณกร |
| Service account ของ Cloud Build | `cloudbuild-deployer` | พัสกร | ชินดนัย |
| Kubernetes ServiceAccount ของแอป | `bank-of-anthos` ในทั้ง 2 namespace | มีอยู่แล้ว | พัสกรให้สิทธิ์ |
| Kubernetes ServiceAccount ของ backup | `db-backup` ในทั้ง 2 namespace | อาณกร | พัสกรให้สิทธิ์ |
| Bucket เก็บ backup | `PROJECT_ID-db-backup` แยกโฟลเดอร์ `bank-a/` และ `bank-b/` | พัสกร | อาณกร |
| Pub/Sub topic | `bank-alerts` | ชินดนัย | ชินดนัย |
| Cloud Function | `alert-handler` | ชินดนัย | ชินดนัย |

`PROJECT_ID` เป็นตัวแทน ค่าจริงให้ถามพัสกร และห้าม commit ค่าจริง

### กำหนดการ

| วันที่ | งาน | ใคร | ค่า cluster |
|---|---|---|---|
| 29 ธ.ค. | รายงานอาจารย์ ถามเกณฑ์ขั้นต่ำ แล้วแตก branch | ทุกคน | ไม่มี |
| 30 ธ.ค.–1 ม.ค. | เขียนและตรวจโค้ดใน branch ตัวเอง | ทุกคน | ไม่มี |
| 2 ม.ค. ก่อนเที่ยง | เปิด PR เข้า `cloud-team` แล้วรวมตามลำดับด้านล่าง | ทุกคน | ไม่มี |
| 2 ม.ค. บ่าย | เปิด cluster ทดสอบรอบแรก จดจุดที่พังแล้วแก้ | ทุกคน | มี |
| 3 ม.ค. | ทดสอบทั้งระบบอีกรอบ เก็บภาพและวิดีโอ ซ้อมนำเสนอ | ทุกคน | มี |
| 4 ม.ค. | เปิด cluster ล่วงหน้าอย่างน้อย 1 ชั่วโมง แล้วนำเสนอ | ทุกคน | มี |

ไม่มีวันสำรองแล้ว หลังเที่ยงวันที่ 2 ม.ค. ให้แก้เฉพาะจุดที่พัง ไม่เพิ่มงานใหม่ ยกเว้น Phase 8 ที่รวมได้ภายในวันที่ 2 ม.ค. ถ้าระบบหลักผ่านการทดสอบรอบแรกแล้ว และเก็บวิดีโอไว้ใช้แทนถ้าระบบมีปัญหาวันจริง

### การรวมงาน

เปิด Pull Request เข้า **`cloud-team`** ของ `psu6810110485/Bank-Deploy` เท่านั้น ตรวจทุกครั้งว่าช่อง base ไม่ใช่ repo ของ Google

1. **พัสกร** ก่อน เพราะคนอื่นต้องใช้สิทธิ์และ API
2. **ชินดนัย** เพราะต้อง build image ก่อน
3. **อาณกร** เพราะหน้าเว็บต้องใช้ image นั้น

### ขั้นตอนทดสอบรวม (2–3 ม.ค.)

พัสกรรันใน Cloud Shell หลังรวม PR ครบ

```bash
cd ~/Bank-Deploy
git checkout cloud-team && git pull
export PROJECT_ID="$(gcloud config get-value project)"

# 1. สร้างระบบ: อ่านแผนให้ครบก่อนพิมพ์ yes (เริ่มคิดเงินค่า cluster)
cd terraform-gke
terraform init
terraform apply
cd ..

# 2. build หน้าเว็บของทีม
make build-frontend GCP_PROJECT_ID="$PROJECT_ID"

# 3. เชื่อม kubectl แล้ว deploy ทั้ง 2 ธนาคาร
make gke-auth GCP_PROJECT_ID="$PROJECT_ID"
make deploy-gke GCP_PROJECT_ID="$PROJECT_ID"
make status

# 4. ผูกตาราง snapshot กับดิสก์ฐานข้อมูล แล้วสั่ง snapshot ทันที 1 รอบเพื่อเก็บหลักฐาน
for DISK in $(gcloud compute disks list --filter="name~^pvc-" --format="value(name)"); do
  gcloud compute disks add-resource-policies "$DISK" --zone=asia-southeast1-a --resource-policies=db-daily-snapshot
  gcloud compute snapshots create "manual-${DISK: -12}-$(date +%H%M)" --source-disk="$DISK" --source-disk-zone=asia-southeast1-a
done

# 5. ยิงโหลดจาก VM เข้า Load Balancer ของ bank-a
make loadtest GCP_PROJECT_ID="$PROJECT_ID"

# ระหว่างยิง เปิดอีกแท็บดู pod และ node เพิ่ม
kubectl get hpa -n bank-a -w
kubectl get nodes -w
```

- เพิ่มจำนวนผู้ใช้ทีละน้อย เพราะ Locust ใช้ connection เดิมซ้ำ pod ใหม่จะได้งานก็ต่อเมื่อมีผู้ใช้ใหม่เข้ามา
- ฐานข้อมูลมี pod เดียว ความเร็วรวมจึงอาจไม่เพิ่มตามจำนวน pod ของหน้าเว็บ
- ถ้า node ยังไม่เพิ่มเป็น 3 ให้ใช้ `k8s-extras/capacity-test.yaml` ช่วย และบอกอาจารย์ตามจริง

**เปิดใช้การโอนข้ามธนาคาร (Phase 8)** รันหลังระบบหลักทำงานแล้วเท่านั้น

```bash
cd ~/Bank-Deploy
kubectl apply -f k8s-extras/interbank.yaml
kubectl create configmap interbank-code -n interbank --from-file=src/interbank/interbank.py --dry-run=client -o yaml | kubectl apply -f -
kubectl rollout status deployment/interbank -n interbank
kubectl logs -n interbank deployment/interbank    # ต้องเห็น connected to Bank A และ Bank B
```

ถ้าแก้ `interbank.py` ภายหลัง ให้รันคำสั่ง `create configmap` ซ้ำ แล้วตามด้วย `kubectl rollout restart deployment/interbank -n interbank`

**เก็บหลักฐาน**

- [ ] Cloud Build ขึ้น SUCCESS และมี image ใน Artifact Registry
- [ ] pod ทั้งหมดใน `bank-a` และ `bank-b` ขึ้น `1/1`
- [ ] เปิดเว็บของทั้ง 2 ธนาคาร เห็นชื่อธนาคารต่างกัน ล็อกอิน และโอนเงินภายในธนาคารผ่าน
- [ ] ผลของ Locust บน `loadtest-vm`: จำนวนคำขอต่อวินาที เวลาตอบ และเปอร์เซ็นต์ที่ล้มเหลว
- [ ] `kubectl get hpa -n bank-a -w` เห็น pod เพิ่มระหว่าง `make loadtest`
- [ ] `kubectl get nodes` เห็น node เพิ่มจาก 2 เป็น 3
- [ ] `make backup-now` แล้วมีไฟล์ของทั้ง 2 ธนาคารใน bucket
- [ ] มี snapshot ของดิสก์ฐานข้อมูล
- [ ] alert ทำงาน และ Cloud Function มี log
- [ ] หน้า IAM แสดง service account ของทีม
- [ ] หน้า Billing แสดงค่าใช้จ่ายและ budget
- [ ] ถ้าทำ Phase 8 ทัน: โอนจาก A ไป B แล้วยอดทั้งสองฝั่งถูกต้อง

**ปิดระบบทุกครั้งหลังใช้**

```bash
kubectl delete -f k8s-extras/interbank.yaml --ignore-not-found
make clean
kubectl get pvc,svc -A    # ต้องไม่เหลือ PVC หรือ Service แบบ LoadBalancer

cd ~/Bank-Deploy/terraform-gke
terraform destroy -target=google_container_cluster.primary -target=google_compute_instance.loadtest -target=google_compute_router.nat
# อ่านแผนก่อนพิมพ์ yes: ควรลบเฉพาะ cluster, node pool, VM ยิงโหลด, Cloud NAT และสิ่งที่ผูกกับของเหล่านี้

# ตรวจว่าไม่มีของค้าง (ควรเป็น 0 ทั้งหมด)
gcloud container clusters list
gcloud compute instances list
gcloud compute routers list
gcloud compute forwarding-rules list
gcloud compute disks list
gcloud compute addresses list
```

**โควตาของโปรเจกต์ (เช็กเมื่อ 1 ม.ค.)** ใช้เต็มพอดีทั้งสองอย่าง จึงห้ามเพิ่ม VM, node หรือ Service แบบ `LoadBalancer` โดยไม่บอกพัสกร

- IP สาธารณะ 4 ตัว: Load Balancer 2, VM ยิงโหลด 1, Cloud NAT 1 (node ไม่มี IP สาธารณะ)
- CPU แบบ E2 8 ตัว: node 3 เครื่อง 6, VM ยิงโหลด 2

ค่าใช้จ่ายโดยประมาณตอนเปิด cluster 2 node อยู่ที่ 6–8 บาทต่อชั่วโมง แผนใหม่จะสูงกว่านี้ เพราะมี VM, ดิสก์ และ Load Balancer เพิ่ม ให้ดูค่าจริงจากหน้า Billing

---

## ส่วนที่ 4: คู่มือเริ่มงานและพร้อมต์สำหรับ AI

### 4.1 พัสกรทำก่อน

1. เพิ่มเพื่อนใน GitHub: repo → Settings → Collaborators → Add people
2. ให้เพื่อนดู GCP และใช้ cluster ได้ โดยรันใน Cloud Shell แยกทีละคน

```bash
PROJECT_ID="$(gcloud config get-value project)"
MEMBER="อีเมล Google ของเพื่อน"

gcloud projects add-iam-policy-binding "$PROJECT_ID" --member="user:$MEMBER" --role="roles/viewer" --condition=None
gcloud projects add-iam-policy-binding "$PROJECT_ID" --member="user:$MEMBER" --role="roles/container.developer" --condition=None
```

สิทธิ์นี้ให้ดูระบบและใช้ `kubectl` ได้ แต่สร้างหรือลบ cluster ไม่ได้

### 4.2 เพื่อนติดตั้งโปรแกรม (Windows)

เปิด PowerShell แล้วรัน

```powershell
winget install --id Git.Git -e
winget install --id Hashicorp.Terraform -e
winget install --id Docker.DockerDesktop -e
winget install --id Google.CloudSDK -e
```

ปิดแล้วเปิด PowerShell ใหม่ จากนั้นเช็ก

```powershell
git --version
terraform version
docker --version
gcloud --version
```

- ไม่ต้องติดตั้ง Python, Java หรือไลบรารีของแอป เพราะ build ใน Docker
- Windows ไม่มี `make` ให้รันคำสั่ง `make` ใน Cloud Shell
- โปรเจกต์นี้ไม่ใช้ไฟล์ `.env`

### 4.3 โหลดโปรเจกต์และสร้าง branch

```powershell
git clone -b cloud-team https://github.com/psu6810110485/Bank-Deploy.git
cd Bank-Deploy
git config user.name "ชื่อของคุณ"
git config user.email "อีเมลที่ใช้กับ GitHub"
```

อาณกรรัน

```powershell
git checkout -b feat/member2-k8s-services
git push -u origin feat/member2-k8s-services
```

ชินดนัยรัน

```powershell
git checkout -b feat/member3-cicd-observability
git push -u origin feat/member3-cicd-observability
```

### 4.4 เชื่อม GCP (ทำหลังพัสกรให้สิทธิ์แล้ว)

```powershell
gcloud auth login
gcloud config set project PROJECT_ID
```

เปลี่ยน `PROJECT_ID` เป็นค่าที่ได้จากพัสกร ไม่ต้องสร้างหรือดาวน์โหลดไฟล์กุญแจ `.json`
ช่วงเขียนโค้ดยังไม่ต้องเชื่อม GCP ก็ทำงานได้

### 4.5 วิธีใช้พร้อมต์

1. เปิดโฟลเดอร์ `Bank-Deploy` ใน Antigravity หรือ AI IDE
2. เช็กว่าอยู่ branch ตัวเองด้วย `git branch --show-current`
3. ก๊อปพร้อมต์ของตัวเองทั้งกล่องไปวาง
4. อ่านสิ่งที่ AI แก้ก่อน commit เพราะอาจารย์อาจถามเจ้าของงาน

### 4.6 พร้อมต์ของอาณกร (Kubernetes, Docker, Autoscaling)

````text
คุณเป็นผู้ช่วย DevOps ของฉัน ฉันชื่ออาณกร เป็นมือใหม่ ช่วยอธิบายเป็นภาษาไทยง่าย ๆ

# โปรเจกต์
CloudBankOps คือ Bank of Anthos ที่ทีมนำมาปรับแต่งและ deploy บน GKE
ระบบมี 2 ธนาคารใน cluster เดียว แยก namespace เป็น bank-a และ bank-b ใช้ manifest ชุดเดียวกัน
อ่าน README2.md ทั้งไฟล์ก่อน โดยเฉพาะแผนใหม่ ตารางเจ้าของไฟล์ และชื่อกลาง
branch ของฉันคือ feat/member2-k8s-services แตกจาก cloud-team

# กฎ
- อ่านไฟล์จริงก่อนแก้ ห้ามเดาชื่อไฟล์ ชื่อ label หรือค่าต่าง ๆ
- แก้ได้เฉพาะ: k8s-extras/ (ยกเว้น banks/), kubernetes-manifests/ (ยกเว้น config.yaml), src/frontend/Dockerfile, Makefile
- ห้ามรัน terraform apply/destroy และห้ามสร้างหรือลบของบน GCP
- ห้ามใส่ Project ID จริง กุญแจ หรือรหัสผ่านใหม่ลงไฟล์ ให้ใช้ PROJECT_ID เป็นตัวแทน
- ห้ามแก้ไฟล์ของ Phase 8 (src/frontend/frontend.py, templates, static และ k8s-extras/interbank.yaml) เพราะพัสกรทำอยู่
- ห้ามเพิ่ม Service แบบ LoadBalancer นอกจาก frontend เพราะโควตา IP เต็มพอดี
- ห้ามเขียน namespace ตายตัวใน manifest ให้ Makefile ส่ง -n bank-a หรือ -n bank-b ตอน apply
- k8s-extras/banks/bank-a.yaml และ bank-b.yaml เป็นของพัสกร มี Namespace และ ConfigMap environment-config
  (LOCAL_ROUTING_NUM, PUB_KEY_PATH, BANK_NAME) ถ้ายังไม่มีให้เขียนอ้างถึงได้เลย ห้ามสร้างเอง
- ทำทีละข้อ อธิบายสั้น ๆ แล้วรอฉันยืนยันก่อน commit

# งาน
1. แก้ kubernetes-manifests/balance-reader.yaml, ledger-writer.yaml และ transaction-history.yaml
   ให้ ENABLE_TRACING และ ENABLE_METRICS เป็น "false"
   เหตุผล: ตอนลอง deploy ทั้ง 3 ตัวล่มด้วย NullPointerException: projectId == null
2. แก้ accounts-db.yaml และ ledger-db.yaml ให้ใช้ PersistentVolumeClaim แทน emptyDir
   - สร้าง PVC เป็น object แยกในไฟล์เดียวกัน ขนาด 10Gi, storageClassName: standard-rwo
     ไม่ใช้ volumeClaimTemplates เพื่อให้ kubectl delete -f ลบดิสก์ไปด้วย
   - คง subPath เดิมของ volumeMounts ไว้
   และแก้ loadgenerator.yaml ให้ replicas เป็น 0 เพราะย้ายไปยิงโหลดจาก VM แทน
3. สร้าง k8s-extras/frontend-gke.yaml จาก kubernetes-manifests/frontend.yaml
   - คงชื่อ Deployment, Service, label และชื่อ container "front" ไว้เหมือนเดิม
   - image: asia-southeast1-docker.pkg.dev/PROJECT_ID/bank-of-anthos/frontend:latest
   - imagePullPolicy: Always, ENABLE_TRACING เป็น "true"
   - ลบ env BANK_NAME ออก เพื่อให้ใช้ค่าจาก environment-config ของแต่ละธนาคารผ่าน envFrom ที่มีอยู่
   - Service เป็น LoadBalancer
4. สร้าง k8s-extras/hpa-frontend.yaml และ hpa-ledgerwriter.yaml
   ใช้ autoscaling/v2, min 1, CPU เฉลี่ย 60% โดย frontend max 10 และ ledgerwriter max 5
   ดูตัวอย่างได้ที่ extras/postgres-hpa/hpa/
5. สร้าง k8s-extras/backup-cronjob.yaml
   - ServiceAccount ชื่อ db-backup และ CronJob ชื่อ db-backup รันทุกวัน 02:00 เวลา Asia/Bangkok
   - Job และ pod ต้องมี label app: db-backup
   - initContainer ใช้ postgres:16-alpine รัน pg_dump ทั้ง accounts-db และ ledger-db
     อ่านค่าเชื่อมต่อจาก ConfigMap accounts-db-config และ ledger-db-config ที่มีอยู่
     ทั้งสอง ConfigMap ใช้ชื่อ key ซ้ำกัน จึงห้ามโหลดรวมใน container เดียวด้วย envFrom
   - container หลักใช้ google/cloud-sdk:slim อัปโหลดไป gs://PROJECT_ID-db-backup/
     แยกโฟลเดอร์ตาม namespace (bank-a/ และ bank-b/) โดยอ่านชื่อ namespace ผ่าน fieldRef
     ตั้งชื่อไฟล์ด้วยวันเวลาไม่ให้ซ้ำ เพราะสิทธิ์ที่ให้ไว้เขียนทับหรือลบไฟล์เดิมไม่ได้
     ใช้ gcloud storage cp โดยใช้ Workload Identity ไม่ใช้ไฟล์กุญแจ
   - ถ้า pg_dump ล้มเหลว Job ต้องล้มเหลวด้วย ห้ามอัปโหลดไฟล์ว่าง
6. สร้าง k8s-extras/capacity-test.yaml เป็น Deployment ชื่อ capacity-test
   image registry.k8s.io/pause:3.10, 3 replicas, ขอ CPU ตัวละ 500m
   เป็นตัวสำรอง ใช้เมื่อยิงโหลดแล้ว node ยังไม่เพิ่มจาก 2 เป็น 3 ห้ามรวมใน make deploy-gke
7. แก้คำเตือน JSONArgsRecommended ของ CMD ใน src/frontend/Dockerfile
   โดยยังต้องแทนค่า $PORT และ $LOG_LEVEL ได้ และให้ gunicorn รับสัญญาณปิดได้ (ใช้ exec)
8. แก้ Makefile เฉพาะส่วน Cloud Team ให้ทำงานกับ BANKS ?= bank-a bank-b
   - deploy-gke ทำตามลำดับนี้ในแต่ละธนาคาร
     ก. apply k8s-extras/banks/<ธนาคาร>.yaml
     ข. ถ้ายังไม่มี secret jwt-key ใน namespace นั้น ให้สร้างกุญแจ RSA ใหม่ด้วย openssl
        ในโฟลเดอร์ชั่วคราว สร้าง secret แล้วลบไฟล์ทิ้ง ห้ามแสดงหรือ commit กุญแจ
        ชื่อ key ใน secret ต้องตรงกับ extras/jwt/jwt-secret.yaml และห้าม apply ไฟล์นั้น
        เพราะเป็นกุญแจสาธิตที่เปิดเผยอยู่แล้ว
     ค. apply kubernetes-manifests/ แล้วตามด้วย frontend-gke.yaml, HPA และ backup-cronjob.yaml ด้วย -n
   - แทน PROJECT_ID ในไฟล์ frontend-gke.yaml และ backup-cronjob.yaml ด้วย $(GCP_PROJECT_ID)
     ผ่าน sed ตอน apply โดยไม่แก้ไฟล์จริง และทำกับ deploy-extras ด้วย
   - status และ backup-now ต้องทำครบทั้ง 2 ธนาคาร
   - loadtest อ่าน IP ของ Service frontend ใน bank-a แล้วสั่ง Locust บน loadtest-vm
     ผ่าน gcloud compute ssh --tunnel-through-iap ใช้ไฟล์ /opt/loadtest/locustfile.py แบบ headless
     ตั้งจำนวนผู้ใช้ด้วย LOADTEST_USERS เพิ่มผู้ใช้ทีละ 2 คนต่อวินาที และกำหนดเวลาจบ 10 นาที
   - loadtest-stop หยุด Locust บน VM
   - clean ลบทุกอย่างที่ deploy ในทั้ง 2 namespace รวม PVC และ capacity-test.yaml

# ตรวจงาน
- docker build -t cloud-team-frontend ./src/frontend ต้องผ่านและไม่มีคำเตือนเรื่อง CMD
- รัน image แล้วเช็กว่า /ready ตอบ 200 (อ่าน env ที่ต้องใช้จาก frontend.yaml และ config.yaml)
- ตรวจ YAML ทุกไฟล์ที่แก้ด้วย kubeconform ผ่าน Docker
- รัน make -n deploy-gke, make -n loadtest และ make -n clean ใน Cloud Shell หรือ Docker
  ตรวจว่าทุกคำสั่งระบุ namespace ถูกและครบทั้ง 2 ธนาคาร
- git diff --stat ต้องมีเฉพาะไฟล์ของฉัน

# เสร็จเมื่อ
- [ ] งาน 8 ข้อครบ และผลตรวจผ่าน
- [ ] ไม่มี Project ID จริงหรือข้อมูลลับใน git diff
- [ ] commit แยกตามเรื่อง เช่น feat(k8s): add HPA for frontend and ledgerwriter
- [ ] push แล้วเปิด PR เข้า cloud-team ของ psu6810110485/Bank-Deploy
- [ ] สรุปให้ฉันเป็นภาษาไทยว่าแต่ละไฟล์ทำอะไร และอาจารย์อาจถามอะไร
อะไรที่ยังไม่ได้ทดสอบบน GKE จริง ให้บอกตรง ๆ ว่ายังไม่ได้ทดสอบ

เริ่มจากอ่านไฟล์ที่เกี่ยวข้อง แล้วสรุปแผนให้ฉันดูก่อนแก้
````

### 4.7 พร้อมต์ของชินดนัย (CI/CD, Pub/Sub, Function, Monitoring, FinOps)

````text
คุณเป็นผู้ช่วย DevOps ของฉัน ฉันชื่อชินดนัย เป็นมือใหม่ ช่วยอธิบายเป็นภาษาไทยง่าย ๆ

# โปรเจกต์
CloudBankOps คือ Bank of Anthos ที่ทีมนำมาปรับแต่งและ deploy บน GKE
ระบบมี 2 ธนาคารใน cluster เดียว แยก namespace เป็น bank-a และ bank-b ใช้ manifest ชุดเดียวกัน
อ่าน README2.md ทั้งไฟล์ก่อน โดยเฉพาะแผนใหม่ ตารางเจ้าของไฟล์ และชื่อกลาง
branch ของฉันคือ feat/member3-cicd-observability แตกจาก cloud-team

# กฎ
- อ่านไฟล์จริงก่อนแก้ โดยเฉพาะ terraform-gke/ และ cloudbuild.yaml ห้ามเดาชื่อ resource
- แก้ได้เฉพาะ: cloudbuild.yaml, terraform-gke/monitoring.tf, terraform-gke/cloud-function.tf,
  functions/alert-handler/, docs/cloud-team/finops.md
- ห้ามรัน terraform apply/destroy, gcloud builds submit และห้ามสร้างหรือลบของบน GCP
  พัสกรเป็นคนรันตอนรวมงาน
- ห้ามใส่ Project ID จริง อีเมล หรือกุญแจลงไฟล์ ใช้ var.project_id หรือ $PROJECT_ID
- ทำทีละข้อ อธิบายสั้น ๆ แล้วรอฉันยืนยันก่อน commit

# งาน
1. แก้ cloudbuild.yaml ให้ใช้ service account cloudbuild-deployer ของโปรเจกต์
   (projects/$PROJECT_ID/serviceAccounts/cloudbuild-deployer@$PROJECT_ID.iam.gserviceaccount.com)
   พัสกรเป็นคนสร้าง account นี้ใน iam.tf คงขั้นตอน build และ push เดิมไว้
   ขั้นตอน deploy ต้องสั่ง set image และ rollout status ครบทั้ง namespace bank-a และ bank-b
   ถ้าธนาคารใดล้มเหลว build ต้องล้มเหลวด้วย
2. สร้าง terraform-gke/monitoring.tf
   - Pub/Sub topic ชื่อ bank-alerts
   - notification channel ชนิด pubsub ชี้ไปที่ topic นี้
   - ให้ service agent ของ Cloud Monitoring มีสิทธิ์ roles/pubsub.publisher เฉพาะ topic นี้
     service agent อาจยังไม่ถูกสร้างในโปรเจกต์ใหม่ ให้ตรวจเอกสารและจัดการลำดับให้ถูก
   - alert policy เมื่อ CPU ของ node ใน cluster bank-of-anthos-cluster เกิน 70% นาน 5 นาที
   - dashboard แสดง CPU, memory, จำนวน node และจำนวนครั้งที่ container restart
     โดยกราฟของ container แยกตาม namespace bank-a และ bank-b
   - metric ต้องมาจาก SYSTEM_COMPONENTS เพราะ gke.tf ปิด managed Prometheus ไว้
3. สร้าง functions/alert-handler/main.py และ requirements.txt
   - Python ใช้ functions-framework รับ CloudEvent จาก Pub/Sub
   - ถอดข้อความ แล้วเขียน log แบบ JSON: ชื่อ alert, สถานะ, เวลา, สรุป
   - ข้อความผิดรูปแบบต้องไม่ทำให้ function ล่ม ให้ log เป็น warning
4. สร้าง terraform-gke/cloud-function.tf
   - google_cloudfunctions2_function ชื่อ alert-handler ใน var.region ใช้ topic bank-alerts เป็น trigger
   - ใช้ service account แยกและให้สิทธิ์เท่าที่จำเป็น ทั้งตอน build และตอนรัน
   - min instance 0, max instance 1, memory เล็กที่สุดที่ใช้ได้
   - แพ็กโค้ดด้วย data "archive_file" และเก็บใน bucket แยกจาก bucket backup
   - พัสกรจะเพิ่ม provider archive และเปิด API cloudfunctions, run, eventarc ใน providers.tf
     ห้ามแก้ providers.tf เอง
5. สร้าง docs/cloud-team/finops.md
   - สิ่งที่ทำแล้ว: budget alert 1,000 บาท/เดือน (50%, 90%, 100%), node pool สูงสุด 3,
     ปิด managed Prometheus, ใช้ cluster เดียวสำหรับ 2 ธนาคาร, ลบ cluster และ VM เมื่อไม่ใช้
   - ตารางค่าใช้จ่ายจริง ให้เว้นช่องไว้กรอกจากหน้า Billing ห้ามแต่งตัวเลขเอง
   - ขั้นตอนปิดระบบและตรวจของค้าง อ้างจาก README2.md

# ตรวจงาน
- ใน terraform-gke: terraform fmt -check, terraform init -backend=false, terraform validate
- ทดสอบ alert-handler ในเครื่องหรือใน Docker ด้วย CloudEvent ตัวอย่าง
  ทั้งข้อความปกติและข้อความผิดรูปแบบ
- git diff --stat ต้องมีเฉพาะไฟล์ของฉัน และห้าม commit .terraform/ หรือไฟล์ .zip

# เสร็จเมื่อ
- [ ] งาน 5 ข้อครบ และผลตรวจผ่าน
- [ ] ไม่มี Project ID จริงหรือข้อมูลลับใน git diff
- [ ] commit แยกตามเรื่อง เช่น feat(iac): add Pub/Sub topic and CPU alert policy
- [ ] push แล้วเปิด PR เข้า cloud-team ของ psu6810110485/Bank-Deploy
- [ ] สรุปให้ฉันเป็นภาษาไทยว่าแต่ละไฟล์ทำอะไร และอาจารย์อาจถามอะไร
อะไรที่ยังไม่ได้ทดสอบบน GCP จริง ให้บอกตรง ๆ ว่ายังไม่ได้ทดสอบ

เริ่มจากอ่านไฟล์ที่เกี่ยวข้อง แล้วสรุปแผนให้ฉันดูก่อนแก้
````

### 4.8 งานของพัสกร

- [x] สร้าง branch `feat/member1-infra`
- [x] แก้ `providers.tf` ตั้งแต่วันแรก เพราะ Cloud Function ของชินดนัยต้องใช้
- [x] เขียน `iam.tf`: service account ของ node และ `cloudbuild-deployer` และสิทธิ์ของแอปในทั้ง 2 namespace
- [x] แก้ `gke.tf` ให้ node ใช้ service account ของทีม
- [x] สร้าง `k8s-extras/banks/bank-a.yaml` และ `bank-b.yaml` ตามชื่อกลาง
- [x] แก้ `config.yaml` ให้เลิกผูกกับ service account ของ Google และย้าย `environment-config` ออก
- [x] เขียน `storage-backup.tf`: bucket ลบไฟล์เก่าใน 7 วัน, สิทธิ์ของ `db-backup` ในทั้ง 2 namespace, ตาราง snapshot
- [x] เขียน `loadtest-vm.tf`: VM ชื่อ `loadtest-vm` (resource ชื่อ `google_compute_instance.loadtest`) ติดตั้ง Locust และวาง `locustfile.py`, เปิด SSH เฉพาะผ่าน IAP
- [ ] ตรวจตอนเปิด cluster ว่า `make deploy-gke` สร้างกุญแจ JWT แยกให้แต่ละธนาคาร และไม่ใช้กุญแจสาธิตใน `extras/jwt/jwt-secret.yaml`
- [ ] ผูกตาราง snapshot กับดิสก์ฐานข้อมูลหลังเปิด cluster และลบ snapshot เก่าหลังนำเสนอ
- [x] Phase 8: เขียน `interbank` แล้วทดสอบด้วยฐานข้อมูล 2 ตัวใน Docker
- [x] Phase 8: เพิ่มช่องเลือกธนาคารในหน้าโอนเงิน และค่า `PEER_*` ใน `k8s-extras/banks/`
- [ ] Phase 8: รวมเข้า `cloud-team` หลังระบบหลักผ่านการทดสอบรอบแรก
- [ ] งานเสริมถ้ามีเวลา: ดึงไฟล์ backup มาเก็บที่ Proxmox เพื่อแสดง Hybrid Cloud

### ส่งงาน (ทุกคน)

```bash
git status                 # ดูว่ามีเฉพาะไฟล์ของตัวเอง
git add ชื่อไฟล์ที่แก้
git commit -m "feat(ขอบเขต): สิ่งที่ทำ"
git fetch origin
git merge origin/cloud-team
git push
```

จากนั้นเปิด Pull Request เข้า `cloud-team` และให้เพื่อนอย่างน้อย 1 คนอ่านก่อน merge
