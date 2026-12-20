# Copyright 2019 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     https://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

.-PHONY: cluster deploy deploy-continuous logs checkstyle check-env

CLUSTER=bank-of-anthos
E2E_PATH=${PWD}/.github/workflows/ui-tests/

cluster: check-env
	gcloud container clusters create ${CLUSTER} \
		--project=${PROJECT_ID} --zone=${ZONE} \
		--machine-type=e2-standard-4 --num-nodes=4 \
		--enable-stackdriver-kubernetes --subnetwork=default \
		--labels dev-tutorial=bank-of-anthos

deploy: check-env
	echo ${CLUSTER}
	gcloud container clusters get-credentials --project ${PROJECT_ID} ${CLUSTER} --zone ${ZONE}
	skaffold run --default-repo=us-central1-docker.pkg.dev/${PROJECT_ID}/bank-of-anthos -l skaffold.dev/run-id=${CLUSTER}-${PROJECT_ID}-${ZONE}

deploy-continuous: check-env
	gcloud container clusters get-credentials --project ${PROJECT_ID} ${CLUSTER} --zone ${ZONE}
	skaffold dev --default-repo=us-central1-docker.pkg.dev/${PROJECT_ID}/bank-of-anthos

monolith-fw-rule: check-env
	export CLUSTER_POD_CIDR="$(shell gcloud container clusters describe ${CLUSTER} --format="value(clusterIpv4Cidr)" --project ${PROJECT_ID} --zone=${ZONE})" && \
	gcloud compute firewall-rules create monolith-gke-cluster --allow=TCP:8080 --project=${PROJECT_ID} --source-ranges=$${CLUSTER_POD_CIDR} --target-tags=monolith

monolith: check-env
ifndef GCS_BUCKET
	# GCS_BUCKET is undefined
	# ATTENTION: Deployment proceeding with canonical pre-built monolith artifacts
endif
	# build and deploy Bank of Anthos along with a monolith backend service
	mvn -f src/ledgermonolith/ package
	src/ledgermonolith/scripts/build-artifacts.sh
	src/ledgermonolith/scripts/deploy-monolith.sh
	sed -i 's/\[PROJECT_ID\]/${PROJECT_ID}/g' src/ledgermonolith/config.yaml
	gcloud container clusters get-credentials --project ${PROJECT_ID} ${CLUSTER} --zone ${ZONE}
	kubectl apply -f src/ledgermonolith/config.yaml
	kubectl apply -f extras/jwt/jwt-secret.yaml
	kubectl apply -f kubernetes-manifests/accounts-db.yaml
	kubectl apply -f kubernetes-manifests/userservice.yaml
	kubectl apply -f kubernetes-manifests/contacts.yaml
	kubectl apply -f kubernetes-manifests/frontend.yaml
	kubectl apply -f kubernetes-manifests/loadgenerator.yaml

monolith-build: check-env
ifndef GCS_BUCKET
	$(error GCS_BUCKET is undefined; specify a Google Cloud Storage bucket to store your build artifacts)
endif
	# build the artifacts for the ledgermonolith service 
	mvn -f src/ledgermonolith/ package
	src/ledgermonolith/scripts/build-artifacts.sh

monolith-deploy: check-env
ifndef GCS_BUCKET
	# GCS_BUCKET is undefined
	# ATTENTION: Deployment proceeding with canonical pre-built monolith artifacts
endif
	# deploy the ledgermonolith service to a GCE VM
	src/ledgermonolith/scripts/deploy-monolith.sh

checkstyle:
	mvn checkstyle:check
	# disable warnings: import loading, todos, function members, duplicate code, public methods
	(cd src/frontend && uv run pylint --rcfile=../../.pylintrc *.py)
	(cd src/accounts/contacts && uv run pylint --rcfile=../../../.pylintrc *.py)
	(cd src/accounts/userservice && uv run pylint --rcfile=../../../.pylintrc *.py)

test-e2e:
	E2E_URL="http://$(shell kubectl get service frontend -o jsonpath='{.status.loadBalancer.ingress[0].ip}')" && \
	docker run -it -v ${E2E_PATH}:/e2e -w /e2e -e CYPRESS_baseUrl=$${E2E_URL} cypress/included:5.0.0 $(E2E_FLAGS)

test-unit:
	mvn test
	for SERVICE in "accounts/contacts" "accounts/userservice"; \
	do \
		(cd src/$$SERVICE && uv run pytest -v -p no:warnings); \
	done

upgrade-py-deps:
	for SERVICE in "frontend" "accounts/contacts" "accounts/userservice" "loadgenerator"; \
	do \
		echo "Upgrading dependencies in src/$$SERVICE..."; \
		(cd src/$$SERVICE && uv lock --upgrade); \
	done

check-env:
ifndef PROJECT_ID
	$(error PROJECT_ID is undefined)
else ifndef ZONE
	$(error ZONE is undefined)
endif

# =============================================================================
# Cloud Team — GCP Deployment, IaC, Scaling, Backup & FinOps Targets
# =============================================================================
GCP_PROJECT_ID ?= your-gcp-project-id
REGION         ?= asia-southeast1
ZONE           ?= asia-southeast1-a
GKE_CLUSTER    ?= bank-of-anthos-cluster
AR_REPO        ?= bank-of-anthos
TF_DIR         ?= terraform-gke
LOADTEST_USERS ?= 50

.PHONY: help-cloud-team tf-init tf-plan tf-apply tf-destroy gke-auth \
        build-frontend deploy-gke deploy-extras status loadtest loadtest-stop \
        backup-now clean

help-cloud-team:
	@echo "Cloud Team GCP Targets:"
	@echo "  make tf-init        - Initialize Terraform in $(TF_DIR)"
	@echo "  make tf-plan        - Preview Terraform changes"
	@echo "  make tf-apply       - Provision GCP resources (GKE, AR, IAM, Backup, Monitoring)"
	@echo "  make tf-destroy     - Destroy all Terraform-managed GCP resources (FinOps)"
	@echo "  make gke-auth       - Configure kubectl credentials for $(GKE_CLUSTER)"
	@echo "  make build-frontend - Build & push frontend image via Cloud Build"
	@echo "  make deploy-gke     - Deploy Bank of Anthos + Cloud Team extras to GKE"
	@echo "  make deploy-extras  - Apply HPA autoscaling & DB backup CronJob"
	@echo "  make status         - Show pods, services (External IP), and HPA status"
	@echo "  make loadtest       - Ramp up Locust loadgenerator (USERS=$(LOADTEST_USERS), 3 replicas)"
	@echo "  make loadtest-stop  - Reset loadgenerator back to default (USERS=5, 1 replica)"
	@echo "  make backup-now     - Trigger an immediate PostgreSQL backup job to GCS"
	@echo "  make clean          - Remove Kubernetes workloads from the active cluster"

tf-init:
	cd $(TF_DIR) && terraform init

tf-plan:
	cd $(TF_DIR) && terraform plan

tf-apply:
	cd $(TF_DIR) && terraform apply

tf-destroy:
	cd $(TF_DIR) && terraform destroy

gke-auth:
	gcloud container clusters get-credentials $(GKE_CLUSTER) \
		--zone=$(ZONE) --project=$(GCP_PROJECT_ID)

build-frontend:
	gcloud builds submit --project=$(GCP_PROJECT_ID) \
		--config=cloudbuild.yaml \
		--substitutions=_REGION=$(REGION),_ZONE=$(ZONE),_CLUSTER_NAME=$(GKE_CLUSTER),_AR_REPO=$(AR_REPO) .

deploy-gke:
	kubectl apply -f extras/jwt/jwt-secret.yaml
	kubectl apply -f kubernetes-manifests/
	kubectl apply -f k8s-extras/hpa-frontend.yaml
	kubectl apply -f k8s-extras/hpa-ledgerwriter.yaml
	kubectl apply -f k8s-extras/backup-cronjob.yaml

deploy-extras:
	kubectl apply -f k8s-extras/hpa-frontend.yaml
	kubectl apply -f k8s-extras/hpa-ledgerwriter.yaml
	kubectl apply -f k8s-extras/backup-cronjob.yaml

status:
	@echo "=== Pods ==="
	kubectl get pods
	@echo "=== Frontend Service (External IP) ==="
	kubectl get svc frontend
	@echo "=== HorizontalPodAutoscalers ==="
	kubectl get hpa

loadtest:
	kubectl set env deployment/loadgenerator USERS=$(LOADTEST_USERS)
	kubectl scale deployment/loadgenerator --replicas=3
	@echo "Load test started (USERS=$(LOADTEST_USERS), replicas=3). Run 'kubectl get hpa -w' to watch scaling."

loadtest-stop:
	kubectl set env deployment/loadgenerator USERS=5
	kubectl scale deployment/loadgenerator --replicas=1
	@echo "Load test reset to default (USERS=5, replicas=1)."

backup-now:
	kubectl create job --from=cronjob/db-backup db-backup-manual-$$(date +%Y%m%d%H%M%S)
	kubectl get jobs -l app=db-backup

clean:
	-kubectl delete -f k8s-extras/hpa-frontend.yaml --ignore-not-found
	-kubectl delete -f k8s-extras/hpa-ledgerwriter.yaml --ignore-not-found
	-kubectl delete -f k8s-extras/backup-cronjob.yaml --ignore-not-found
	-kubectl delete -f kubernetes-manifests/ --ignore-not-found
	-kubectl delete -f extras/jwt/jwt-secret.yaml --ignore-not-found
