# CloudBankOps: คู่มือทีมและแผนงาน

ระบบธนาคารจำลองแบบ Microservices บน Google Kubernetes Engine พร้อมการจัดการโครงสร้างพื้นฐานอัตโนมัติ
จัดทำโดย Cloud Team (Sec 01 กลุ่มที่ 3) ต่อยอดจาก [Bank of Anthos](https://github.com/GoogleCloudPlatform/bank-of-anthos) ของ Google

| | |
|---|---|
| Repository | <https://github.com/psu6810110485/Bank-Deploy> |
| Branch หลักของทีม | `cloud-team` (ไม่ใช่ `main`) |
| สถานะ ณ 28 ธ.ค. 2569 | โค้ด Phase 1–3 เสร็จ, Phase 4–7 ยังไม่เริ่ม |
| รายงานความคืบหน้า | 29 ธ.ค. 2569 |
| นำเสนอจริง | 5 ม.ค. 2570 |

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
│   ├── network.tf           VPC และ subnet
│   ├── gke.tf               cluster และ node pool แบบ autoscaling
│   ├── artifact-registry.tf ที่เก็บ image
│   └── outputs.tf           ค่าที่แสดงหลัง apply
├── kubernetes-manifests/    ของ Google, ทีมปรับ frontend.yaml
├── src/                     โค้ดแอปของ Google, ทีมปรับหน้าเว็บ
├── extras/                  ตัวอย่างเสริมของ Google (HPA, backup, JWT ฯลฯ)
├── iac/                     ตัวอย่าง Terraform ของ Google (ทีมไม่ได้ใช้)
└── docs/                    เอกสารของ Google
```

ยังไม่มีโฟลเดอร์ `k8s-extras/` แต่ `Makefile` อ้างถึงแล้ว ดังนั้น `make deploy-gke` และ `make deploy-extras` จะยังไม่ผ่านจนกว่าอาณกรจะสร้างไฟล์

### สถานะแต่ละ Phase

| Phase | งาน | โค้ด | ใช้งานจริงบน GCP |
|---|---|---|---|
| 1 | branding, Cloud Build, Makefile, .gitignore | ✅ | Cloud Build ยังไม่เคยรัน |
| 2 | Terraform, VPC, subnet | ✅ | ✅ สร้างแล้ว |
| 3 | GKE, Artifact Registry | ✅ | ❌ ยังไม่ apply |
| 4 | IAM, Workload Identity | ❌ | ❌ |
| 5 | Backup, Snapshot | ❌ | ❌ |
| 6 | Pub/Sub, Alert, Cloud Function | ❌ | ❌ |
| 7 | หน้าเว็บ image ของทีม, HPA | ❌ | ❌ |

ก่อน Phase 2 ทีมเคยลอง deploy บน cluster ชั่วคราวชื่อ `bank-test` จนทั้ง 9 ส่วนทำงาน แล้วลบทิ้งเพื่อประหยัดเครดิต

### เทียบกับเกณฑ์คะแนน

✅ ทำแล้ว · 🟡 มีบางส่วน หรือต้องถามอาจารย์ · ❌ ยังขาด

| Category | หัวข้อ | สถานะ | มีอะไรแล้ว / ต้องทำอะไรเพิ่ม | ผู้รับผิดชอบ |
|---|---|:-:|---|---|
| **I** | docker | ✅ | build และรันหน้าเว็บบนเครื่องผ่านแล้ว | อาณกร |
| | Cloud Build / Cloud Run | 🟡 | มี `cloudbuild.yaml` แต่ต้องรันจริงให้ขึ้น SUCCESS | ชินดนัย |
| | cloud function | ❌ | สร้างตัวรับแจ้งเตือนจาก Pub/Sub | ชินดนัย |
| | vm | 🟡 | node ของ GKE เป็น VM ถามอาจารย์ว่านับไหม | พัสกร |
| | proxmox | ❌ | งานเสริม | พัสกร |
| **II** | terraform | ✅ | `terraform-gke/` | พัสกร |
| | yaml | ✅ | `kubernetes-manifests/`, `cloudbuild.yaml` | อาณกร |
| | git | ✅ | branch และ commit แยกตามงาน | ทุกคน |
| | makefile | ✅ | เขียนแล้ว ต้องลองรันจริงก่อนนำเสนอ | อาณกร |
| | Dockerfile | 🟡 | `src/frontend/Dockerfile` ยังเป็นของ Google ต้องปรับปรุงเอง | อาณกร |
| **III** | k8s | ✅ | เคย deploy ครบ 9 ส่วน | อาณกร |
| | load balancer | ✅ | Service ของ frontend เป็นแบบ `LoadBalancer` | อาณกร |
| | autoscaling | 🟡 | มี node autoscaling ใน `gke.tf` ขาด HPA และผลทดสอบ | อาณกร |
| | pub/sub | ❌ | สร้าง topic รับแจ้งเตือน | ชินดนัย |
| **IV** | IAM | ❌ | สิทธิ์เท่าที่จำเป็น และ Workload Identity | พัสกร |
| | Security | 🟡 | มี `.gitignore` และ pod ที่ไม่รันด้วย root ขาดเรื่องสิทธิ์และกุญแจ JWT ของทีม | พัสกร |
| | Backup | ❌ | CronJob สำรองฐานข้อมูลลง Cloud Storage | พัสกร + อาณกร |
| | Snapshot | ❌ | ต้องย้ายฐานข้อมูลจาก `emptyDir` ไปดิสก์ถาวรก่อน | พัสกร + อาณกร |
| | Monitoring | 🟡 | เปิดไว้ใน `gke.tf` ขาด dashboard | ชินดนัย |
| | alert | ❌ | แจ้งเตือนเมื่อ CPU สูง | ชินดนัย |
| **V** | multithreading | 🟡 | แอปมีอยู่แล้ว (ดูด้านล่าง) ถามอาจารย์ว่านับไหม | อาณกร |
| | parallel programming | 🟡 | เหมือนด้านบน | อาณกร |
| | concurrency | 🟡 | ใช้ load test แสดงผู้ใช้พร้อมกัน | อาณกร |
| | FinOps | 🟡 | ตั้งแจ้งเตือนงบแล้ว ขาดรายงานค่าใช้จ่าย | ชินดนัย |
| | Multiusers | 🟡 | แอปมีหลายผู้ใช้ ถามอาจารย์ว่านับไหม | อาณกร |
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

เส้นทึบคือมีโค้ดแล้ว เส้นประคือส่วนที่จะทำใน Phase 4–7

```mermaid
flowchart TB
    user(["ผู้ใช้"]) --> lb["Load Balancer"]

    subgraph gke["GKE: bank-of-anthos-cluster (2-3 nodes)"]
        fe["frontend"]
        load["loadgenerator"]
        subgraph acc["ระบบบัญชี (Python)"]
            us["userservice"]
            ct["contacts"]
        end
        subgraph led["ระบบธุรกรรม (Java)"]
            lw["ledgerwriter"]
            br["balancereader"]
            th["transactionhistory"]
        end
        adb[("accounts-db")]
        ldb[("ledger-db")]
        cron["db-backup CronJob"]
    end

    lb --> fe
    load --> fe
    fe --> us & ct & lw & br & th
    us --> adb
    ct --> adb
    lw --> ldb
    lw --> br
    br --> ldb
    th --> ldb

    adb -.-> cron
    ldb -.-> cron
    cron -.-> gcs[("Cloud Storage<br/>เก็บ 7 วัน")]
    adb -.-> snap["Disk Snapshot"]
    ldb -.-> snap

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
    ar -.-> fe
    git --> tf
    tf --> gke
    budget["Budget Alert 1,000 บาท"]
```

### ระบบทำงานอย่างไร

1. **เข้าเว็บ:** ผู้ใช้เข้าผ่าน Load Balancer ซึ่งส่งต่อไปที่ `frontend`
2. **ล็อกอิน:** `frontend` ส่งชื่อและรหัสให้ `userservice` ตรวจกับ `accounts-db` แล้วได้ JWT (บัตรผ่านดิจิทัล) กลับมา
3. **ดูหน้าแรก:** `frontend` ขอยอดเงิน ประวัติ และรายชื่อพร้อมกันจาก 3 บริการ
4. **โอนเงิน:** `ledgerwriter` ตรวจยอดกับ `balancereader` แล้วบันทึกลง `ledger-db`
5. **เพิ่มเครื่องเอง:** HPA เพิ่ม pod เมื่อ CPU สูง ถ้า node ไม่พอ Cluster Autoscaler จะเพิ่มจาก 2 เป็น 3
6. **สำรองข้อมูล:** CronJob คัดลอกฐานข้อมูลลง Cloud Storage และมี snapshot ของดิสก์
7. **แจ้งเตือน:** Monitoring พบ CPU สูง → ส่งเข้า Pub/Sub → Cloud Function อ่านและบันทึกเหตุการณ์
8. **ส่งโค้ดใหม่:** สั่ง Cloud Build ให้ build หน้าเว็บ เก็บใน Artifact Registry แล้ว deploy (ตอนนี้ยังสั่งด้วยมือ)
9. **คุมค่าใช้จ่าย:** ใช้ Budget Alert และลบ cluster เมื่อไม่ใช้

---

## ส่วนที่ 3: แบ่งงาน 3 คน

พัสกรรับงานโครงสร้างพื้นฐานต่อ เพราะเขียน Phase 2–3 และถือไฟล์ state อยู่
เลขในชื่อ branch เป็นเลขบทบาท ไม่ใช่ลำดับรายชื่อ

| | พัสกร | อาณกร | ชินดนัย |
|---|---|---|---|
| **บทบาท** | Infrastructure, IAM, Security | Kubernetes, Docker, Autoscaling | CI/CD, Events, Monitoring, FinOps |
| **Branch** | `feat/member1-infra` | `feat/member2-k8s-services` | `feat/member3-cicd-observability` |
| **Phase** | 4, 5 | 7 และส่วน k8s ของ 5 | 6 และ Cloud Build |

### เจ้าของไฟล์

| ไฟล์ | สถานะ | งาน |
|---|---|---|
| **พัสกร** | | |
| `terraform-gke/iam.tf` | สร้างใหม่ | service account และสิทธิ์ |
| `terraform-gke/storage-backup.tf` | สร้างใหม่ | bucket เก็บ 7 วัน และตาราง snapshot |
| `terraform-gke/gke.tf` | แก้ | ให้ node ใช้ service account ของทีม |
| `terraform-gke/providers.tf` | แก้ | เปิด API ของ Cloud Functions, Cloud Run, Eventarc และเพิ่ม provider `archive` |
| `terraform-gke/` ไฟล์อื่นที่มีอยู่แล้ว | ดูแล | – |
| `kubernetes-manifests/config.yaml` | แก้ | เอา service account ของโปรเจกต์ Google ออก |
| `.gitignore`, `README2.md` | ดูแล | – |
| **อาณกร** | | |
| `k8s-extras/frontend-gke.yaml` | สร้างใหม่ | หน้าเว็บที่ใช้ image ของทีม |
| `k8s-extras/hpa-frontend.yaml` | สร้างใหม่ | เพิ่ม pod หน้าเว็บอัตโนมัติ |
| `k8s-extras/hpa-ledgerwriter.yaml` | สร้างใหม่ | เพิ่ม pod ระบบโอนเงินอัตโนมัติ |
| `k8s-extras/backup-cronjob.yaml` | สร้างใหม่ | สำรองฐานข้อมูล |
| `k8s-extras/capacity-test.yaml` | สร้างใหม่ | บังคับให้ node เพิ่มจาก 2 เป็น 3 |
| `kubernetes-manifests/` ยกเว้น `config.yaml` | แก้ | ปิด tracing/metrics ของ Java และให้ฐานข้อมูลใช้ดิสก์ถาวร |
| `src/frontend/Dockerfile` | แก้ | แก้คำเตือนตอน build |
| `Makefile` | แก้ | ให้ `deploy-gke` ใช้หน้าเว็บของทีม |
| **ชินดนัย** | | |
| `cloudbuild.yaml` | แก้ | ใช้ service account ของทีม |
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
| Service account ของ Cloud Build | `cloudbuild-deployer` | พัสกร | ชินดนัย |
| Kubernetes ServiceAccount ของแอป | `bank-of-anthos` | มีอยู่แล้ว | พัสกรให้สิทธิ์ |
| Kubernetes ServiceAccount ของ backup | `db-backup` | อาณกร | พัสกรให้สิทธิ์ |
| Bucket เก็บ backup | `PROJECT_ID-db-backup` | พัสกร | อาณกร |
| Pub/Sub topic | `bank-alerts` | ชินดนัย | ชินดนัย |
| Cloud Function | `alert-handler` | ชินดนัย | ชินดนัย |

`PROJECT_ID` เป็นตัวแทน ค่าจริงให้ถามพัสกร และห้าม commit ค่าจริง

### กำหนดการ

| วันที่ | งาน | ใคร | ค่า cluster |
|---|---|---|---|
| 29 ธ.ค. | รายงานอาจารย์ ถามเกณฑ์ขั้นต่ำ แล้วแตก branch | ทุกคน | ไม่มี |
| 30 ธ.ค.–1 ม.ค. | เขียนและตรวจโค้ดใน branch ตัวเอง | ทุกคน | ไม่มี |
| 2 ม.ค. | เปิด PR เข้า `cloud-team` แล้วรวมตามลำดับด้านล่าง | ทุกคน | ไม่มี |
| 3 ม.ค. | เปิด cluster ทดสอบทั้งระบบ เก็บภาพและวิดีโอ | ทุกคน | มี |
| 4 ม.ค. | แก้จุดที่พัง ซ้อมนำเสนอ | ทุกคน | ถ้าจำเป็น |
| 5 ม.ค. | เปิด cluster ล่วงหน้าอย่างน้อย 1 ชั่วโมง แล้วนำเสนอ | ทุกคน | มี |

### การรวมงาน

เปิด Pull Request เข้า **`cloud-team`** ของ `psu6810110485/Bank-Deploy` เท่านั้น ตรวจทุกครั้งว่าช่อง base ไม่ใช่ repo ของ Google

1. **พัสกร** ก่อน เพราะคนอื่นต้องใช้สิทธิ์และ API
2. **ชินดนัย** เพราะต้อง build image ก่อน
3. **อาณกร** เพราะหน้าเว็บต้องใช้ image นั้น

### ขั้นตอนวันทดสอบรวม (3 ม.ค.)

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

# 3. เชื่อม kubectl แล้ว deploy
make gke-auth GCP_PROJECT_ID="$PROJECT_ID"
make deploy-gke GCP_PROJECT_ID="$PROJECT_ID"
make status
```

**เก็บหลักฐาน**

- [ ] Cloud Build ขึ้น SUCCESS และมี image ใน Artifact Registry
- [ ] pod ทั้งหมดขึ้น `1/1`
- [ ] เปิดเว็บ ล็อกอิน และโอนเงินผ่าน
- [ ] `kubectl get hpa -w` เห็น pod เพิ่มระหว่าง `make loadtest`
- [ ] `kubectl get nodes` เห็น node เพิ่มจาก 2 เป็น 3
- [ ] `make backup-now` แล้วมีไฟล์ใน bucket
- [ ] มี snapshot ของดิสก์ฐานข้อมูล
- [ ] alert ทำงาน และ Cloud Function มี log
- [ ] หน้า IAM แสดง service account ของทีม
- [ ] หน้า Billing แสดงค่าใช้จ่ายและ budget

**ปิดระบบทุกครั้งหลังใช้**

```bash
make clean
kubectl get pvc,svc    # ต้องไม่เหลือ PVC หรือ Service แบบ LoadBalancer

cd ~/Bank-Deploy/terraform-gke
terraform destroy -target=google_container_cluster.primary
# อ่านแผนก่อนพิมพ์ yes: ควรลบเฉพาะ cluster, node pool และสิ่งที่ผูกกับ cluster

# ตรวจว่าไม่มีของค้าง (ควรเป็น 0 ทั้งหมด)
gcloud container clusters list
gcloud compute forwarding-rules list
gcloud compute disks list
gcloud compute addresses list
```

ค่าใช้จ่ายโดยประมาณตอนเปิด cluster 2 node อยู่ที่ 6–8 บาทต่อชั่วโมง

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
อ่าน README2.md ทั้งไฟล์ก่อน โดยเฉพาะตารางเจ้าของไฟล์และชื่อกลาง
branch ของฉันคือ feat/member2-k8s-services แตกจาก cloud-team

# กฎ
- อ่านไฟล์จริงก่อนแก้ ห้ามเดาชื่อไฟล์ ชื่อ label หรือค่าต่าง ๆ
- แก้ได้เฉพาะ: k8s-extras/, kubernetes-manifests/ (ยกเว้น config.yaml), src/frontend/Dockerfile, Makefile
- ห้ามรัน terraform apply/destroy และห้ามสร้างหรือลบของบน GCP
- ห้ามใส่ Project ID จริง กุญแจ หรือรหัสผ่านใหม่ลงไฟล์ ให้ใช้ PROJECT_ID เป็นตัวแทน
- ทำทีละข้อ อธิบายสั้น ๆ แล้วรอฉันยืนยันก่อน commit

# งาน
1. แก้ kubernetes-manifests/balance-reader.yaml, ledger-writer.yaml และ transaction-history.yaml
   ให้ ENABLE_TRACING และ ENABLE_METRICS เป็น "false"
   เหตุผล: ตอนลอง deploy ทั้ง 3 ตัวล่มด้วย NullPointerException: projectId == null
2. แก้ accounts-db.yaml และ ledger-db.yaml ให้ใช้ PersistentVolumeClaim แทน emptyDir
   - สร้าง PVC เป็น object แยกในไฟล์เดียวกัน ขนาด 10Gi, storageClassName: standard-rwo
     ไม่ใช้ volumeClaimTemplates เพื่อให้ kubectl delete -f ลบดิสก์ไปด้วย
   - คง subPath เดิมของ volumeMounts ไว้
3. สร้าง k8s-extras/frontend-gke.yaml จาก kubernetes-manifests/frontend.yaml
   - คงชื่อ Deployment, Service, label และชื่อ container "front" ไว้เหมือนเดิม
   - image: asia-southeast1-docker.pkg.dev/PROJECT_ID/bank-of-anthos/frontend:latest
   - imagePullPolicy: Always, BANK_NAME เป็น "Cloud Team", ENABLE_TRACING เป็น "true"
   - Service เป็น LoadBalancer
4. สร้าง k8s-extras/hpa-frontend.yaml และ hpa-ledgerwriter.yaml
   ใช้ autoscaling/v2, min 1, max 5, CPU เฉลี่ย 60%
   ดูตัวอย่างได้ที่ extras/postgres-hpa/hpa/
5. สร้าง k8s-extras/backup-cronjob.yaml
   - ServiceAccount ชื่อ db-backup และ CronJob ชื่อ db-backup รันทุกวัน 02:00 เวลา Asia/Bangkok
   - Job และ pod ต้องมี label app: db-backup
   - initContainer ใช้ postgres:16-alpine รัน pg_dump ทั้ง accounts-db และ ledger-db
     อ่านค่าเชื่อมต่อจาก ConfigMap accounts-db-config และ ledger-db-config ที่มีอยู่
     ทั้งสอง ConfigMap ใช้ชื่อ key ซ้ำกัน จึงห้ามโหลดรวมใน container เดียวด้วย envFrom
   - container หลักใช้ google/cloud-sdk:slim อัปโหลดไป gs://PROJECT_ID-db-backup/
     ด้วย gcloud storage cp โดยใช้ Workload Identity ไม่ใช้ไฟล์กุญแจ
   - ถ้า pg_dump ล้มเหลว Job ต้องล้มเหลวด้วย ห้ามอัปโหลดไฟล์ว่าง
6. สร้าง k8s-extras/capacity-test.yaml เป็น Deployment ชื่อ capacity-test
   image registry.k8s.io/pause:3.10, 6 replicas, ขอ CPU ตัวละ 500m
   ใช้ทดสอบให้ node เพิ่มจาก 2 เป็น 3 ห้ามรวมใน make deploy-gke
7. แก้คำเตือน JSONArgsRecommended ของ CMD ใน src/frontend/Dockerfile
   โดยยังต้องแทนค่า $PORT และ $LOG_LEVEL ได้ และให้ gunicorn รับสัญญาณปิดได้ (ใช้ exec)
8. แก้ Makefile เฉพาะส่วน Cloud Team
   - deploy-gke ต้อง apply frontend-gke.yaml หลัง kubernetes-manifests/
   - แทน PROJECT_ID ในไฟล์ frontend-gke.yaml และ backup-cronjob.yaml ด้วย $(GCP_PROJECT_ID)
     ผ่าน sed ตอน apply โดยไม่แก้ไฟล์จริง และทำกับ deploy-extras ด้วย
   - clean ต้องลบไฟล์ใหม่ทั้งหมด รวม capacity-test.yaml

# ตรวจงาน
- docker build -t cloud-team-frontend ./src/frontend ต้องผ่านและไม่มีคำเตือนเรื่อง CMD
- รัน image แล้วเช็กว่า /ready ตอบ 200 (อ่าน env ที่ต้องใช้จาก frontend.yaml และ config.yaml)
- ตรวจ YAML ทุกไฟล์ที่แก้ด้วย kubeconform ผ่าน Docker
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
อ่าน README2.md ทั้งไฟล์ก่อน โดยเฉพาะตารางเจ้าของไฟล์และชื่อกลาง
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
   พัสกรเป็นคนสร้าง account นี้ใน iam.tf คงขั้นตอน build, push และ deploy เดิมไว้
2. สร้าง terraform-gke/monitoring.tf
   - Pub/Sub topic ชื่อ bank-alerts
   - notification channel ชนิด pubsub ชี้ไปที่ topic นี้
   - ให้ service agent ของ Cloud Monitoring มีสิทธิ์ roles/pubsub.publisher เฉพาะ topic นี้
     service agent อาจยังไม่ถูกสร้างในโปรเจกต์ใหม่ ให้ตรวจเอกสารและจัดการลำดับให้ถูก
   - alert policy เมื่อ CPU ของ node ใน cluster bank-of-anthos-cluster เกิน 70% นาน 5 นาที
   - dashboard แสดง CPU, memory, จำนวน node และจำนวนครั้งที่ container restart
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
     ปิด managed Prometheus, ลบ cluster เมื่อไม่ใช้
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

- [ ] สร้าง branch `feat/member1-infra`
- [ ] แก้ `providers.tf` ตั้งแต่วันแรก เพราะ Cloud Function ของชินดนัยต้องใช้
- [ ] เขียน `iam.tf`: service account ของ node และ `cloudbuild-deployer` และสิทธิ์ของแอป
- [ ] แก้ `gke.tf` ให้ node ใช้ service account ของทีม
- [ ] แก้ `config.yaml` ให้เลิกผูกกับ service account ของ Google
- [ ] เขียน `storage-backup.tf`: bucket ลบไฟล์เก่าใน 7 วัน, สิทธิ์ของ `db-backup`, ตาราง snapshot
- [ ] สร้างกุญแจ JWT ของทีมตอนเปิด cluster โดยไม่ commit (ตอนนี้ `extras/jwt/jwt-secret.yaml` เป็นกุญแจสาธิตที่เปิดเผยอยู่แล้ว)
- [ ] ผูกตาราง snapshot กับดิสก์ฐานข้อมูลหลังเปิด cluster และลบ snapshot เก่าหลังนำเสนอ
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
