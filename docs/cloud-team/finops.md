# CloudBankOps — รายงาน FinOps และการควบคุมค่าใช้จ่าย

เอกสารนี้สรุปแนวทางควบคุมค่าใช้จ่ายของโปรเจกต์ **CloudBankOps** (Bank of Anthos 2 ธนาคารบน GKE) พร้อมตารางบันทึกค่าใช้จ่ายจริงจากหน้า Billing และขั้นตอนปิดระบบเพื่อป้องกันค่าใช้จ่ายค้าง

> หมายเหตุ: เอกสารนี้ไม่ใส่ Project ID จริง อีเมล หรือตัวเลขที่ยังไม่ได้ตรวจสอบจากหน้า Billing ของ GCP

---

## 1. มาตรการควบคุมค่าใช้จ่ายที่ทำแล้ว

| มาตรการ | รายละเอียด | แหล่งอ้างอิงในโปรเจกต์ |
|---|---|---|
| **Budget Alert** | ตั้งแจ้งเตือนงบประมาณ **1,000 บาท/เดือน** ที่ระดับ **50%**, **90%**, และ **100%** | ตั้งค่าใน GCP Billing (อ้างอิงจาก `README2.md`) |
| **จำกัดขนาด Node Pool** | Cluster Autoscaler ตั้ง `max_node_count = 3` (และ `node_count` validation 1–3) | `terraform-gke/gke.tf`, `terraform-gke/variables.tf` |
| **ปิด Managed Prometheus** | ตั้ง `managed_prometheus.enabled = false` เพราะคิดค่าบริการตามจำนวน metric sample โดยใช้เฉพาะ `SYSTEM_COMPONENTS` | `terraform-gke/gke.tf`, `terraform-gke/monitoring.tf` |
| **ใช้ Cluster เดียวสำหรับ 2 ธนาคาร** | แยกธนาคารด้วย Kubernetes namespace (`bank-a` และ `bank-b`) แทนการสร้าง 2 cluster เพื่อประหยัดค่า control plane, node และ IP | `README2.md` |
| **ลบ Cluster และ VM เมื่อไม่ใช้** | เปิดระบบเฉพาะตอนทดสอบ/นำเสนอ ปิดคอมไม่ได้หยุดการคิดเงิน | `README2.md` |
| **ควบคุมขนาดทรัพยากรเสริม** | ใช้ zonal cluster (`asia-southeast1-a`), node disk `pd-standard` 30 GB, Cloud NAT ใช้ IP สาธารณะร่วมกัน 1 ตัว, backup เก็บ 7 วัน, Cloud Function `alert-handler` ตั้ง `min_instance_count = 0`, `max_instance_count = 1`, `available_memory = 256Mi` | `terraform-gke/gke.tf`, `network.tf`, `storage-backup.tf`, `cloud-function.tf` |

### โควตาโปรเจกต์ที่ต้องระวัง (อ้างอิงจาก `README2.md`)

- **IP สาธารณะ 4 ตัว:** Load Balancer 2 (`bank-a`, `bank-b`), VM ยิงโหลด (`loadtest-vm`) 1, Cloud NAT 1 (node ไม่มี IP สาธารณะ)
- **CPU แบบ E2 8 ตัว:** GKE node สูงสุด 3 เครื่อง (6 vCPU) + VM ยิงโหลด (2 vCPU)

ห้ามเพิ่ม VM, node หรือ Service แบบ `LoadBalancer` เพิ่มโดยไม่แจ้งทีม (พัสกร)

---

## 2. ตารางค่าใช้จ่ายจริง (กรอกจากหน้า GCP Billing)

> เว้นช่องว่างไว้เพื่อกรอกตัวเลขจริงจากเมนู **Billing → Reports** หลังเปิดใช้งานทดสอบจริง (ห้ามประมาณหรือแต่งตัวเลขเอง)

| วันที่ | กิจกรรมที่ทำ | ระยะเวลาเปิดระบบ | GKE (บาท) | Compute VM (บาท) | Load Balancer / Network (บาท) | Disk / Snapshot (บาท) | Cloud Build / AR / GCS / Monitoring / Function (บาท) | รวม (บาท) | หมายเหตุ |
|---|---|---|---:|---:|---:|---:|---:|---:|---|
| 2 ม.ค. 2570 | ทดสอบรวมรอบแรก | | | | | | | | |
| 3 ม.ค. 2570 | ทดสอบทั้งระบบและเก็บหลักฐาน | | | | | | | | |
| 4 ม.ค. 2570 | นำเสนอจริง | | | | | | | | |
| **รวมทั้งหมด** | | | | | | | | | |

### สรุปเทียบกับงบประมาณ

- **งบประมาณที่ตั้งไว้:** 1,000 บาท/เดือน (แจ้งเตือนที่ 500 / 900 / 1,000 บาท)
- **ค่าใช้จ่ายจริงสะสมจากหน้า Billing:** `__________` บาท
- **สถานะ Budget Alert ที่ได้รับ:** `__________`

*(ข้อมูลอ้างอิงเบื้องต้นจาก `README2.md`: ตอนเคยเปิด cluster 2 node ประมาณ 6–8 บาท/ชั่วโมง แต่แผนใหม่มี VM, ดิสก์ และ Load Balancer เพิ่มขึ้น จึงต้องดูตัวเลขจริงจากหน้า Billing เท่านั้น)*

---

## 3. ขั้นตอนปิดระบบและตรวจของค้าง

อ้างอิงจาก [README2.md](../../README2.md) (พัสกรเป็นผู้รัน `terraform destroy` เพราะไฟล์ state อยู่ที่ Cloud Shell ของพัสกร)

### 3.1 ลบ workload, PVC และ Load Balancer ใน Kubernetes

```bash
make clean
kubectl get pvc,svc -A    # ต้องไม่เหลือ PVC หรือ Service แบบ LoadBalancer
```

### 3.2 ลบทรัพยากรที่มีค่าใช้จ่ายรายชั่วโมงด้วย Terraform

```bash
cd ~/Bank-Deploy/terraform-gke
terraform destroy \
  -target=google_container_cluster.primary \
  -target=google_compute_instance.loadtest \
  -target=google_compute_router.nat
```

> อ่านแผน (plan) ให้ครบก่อนพิมพ์ `yes` ควรลบเฉพาะ cluster, node pool, VM ยิงโหลด, Cloud NAT และสิ่งที่ผูกกับทรัพยากรเหล่านี้

### 3.3 ตรวจว่าไม่มีของค้างบน GCP (ทุกคำสั่งควรได้ 0 รายการ)

```bash
gcloud container clusters list
gcloud compute instances list
gcloud compute routers list
gcloud compute forwarding-rules list
gcloud compute disks list
gcloud compute addresses list
```

### 3.4 รายการตรวจหลังจบการนำเสนอ

- [ ] ตรวจ `gcloud compute snapshots list` และลบ snapshot ที่ไม่ต้องการเก็บต่อ (ตาราง snapshot อัตโนมัติลบตาม `max_retention_days = 7` แต่ manual snapshot ต้องลบเอง)
- [ ] ตรวจหน้า **Billing → Reports** และบันทึกตัวเลขจริงลงตารางหัวข้อที่ 2
- [ ] เก็บภาพหน้าจอหน้า Billing และ Budget Alert ไว้เป็นหลักฐานประกอบการนำเสนอ
