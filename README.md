# Beginner2Mastery — Express Web App → EKS with ALB (Dev-Ready, Prod-Style)

This is a **complete beginner-friendly step-by-step guide** to deploy the full stack (VPC, ECR, EKS, ALB Controller, Ingress) on AWS using **Terraform and Helm**.  
By the end, your Dockerized Express.js app will run on AWS EKS, fronted by an AWS ALB with platform add-ons for DevSecOps, SRE, FinOps, and Observability.

---

## 0) Prereqs
- **CLI tools:** `aws`, `kubectl`, `terraform >= 1.3`, `helm`, `docker`, `jq`, `git`
- **AWS access:** IAM user/role with permissions for IAM, VPC, EKS, ECR, and ALB
- **Region:** defaults to `us-east-1`  
- **Local variables:** Set once in your shell
```bash
export AWS_REGION="us-east-1"
export TF_BUCKET="emmanuel-tf-state-09112025"
export TF_LOCK_TABLE="terraform-locks"
export ENVIRONMENT="dev"
```

---

## 1) Remote State (Terraform Backend)
**Folder:** `terraform/backend`  
This module provisions (or references) the S3 bucket + DynamoDB table for Terraform remote state and locking.

```bash
cd terraform/backend
terraform init
terraform apply -auto-approve
```

> Ensure backend config matches across `terraform/ecr` and `terraform/eks`.

---

## 2) ECR Repository + Push the Image
**Folder:** `terraform/ecr`

1. Provision the ECR repository:
```bash
cd ../../terraform/ecr
terraform init
terraform apply -auto-approve
```

2. Build & push the Docker image (uses `app/Dockerfile`):
```bash
bash build_and_push.sh
```

This prints an image URI like:
```
<ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/express-web-app:<TAG>
```

---

## 3) Provision the EKS Cluster + ALB Controller
**Folder:** `terraform/eks`

This module creates:
- VPC with public/private subnets + NAT  
- EKS cluster (managed node groups)  
- IAM roles for service accounts (IRSA)  
- AWS Load Balancer Controller via Helm  
- (Optional) Ingress-NGINX via Helm  

```bash
cd ../../terraform/eks
terraform init
terraform apply -auto-approve
```

---

## 4) Refresh kubeconfig for kubectl
Update your kubeconfig so kubectl points to the right cluster:

```bash
aws eks update-kubeconfig --region $AWS_REGION --name t2s-eks --alias t2s-eks
kubectl config use-context t2s-eks
```

Validate:
```bash
kubectl cluster-info
kubectl get nodes
```

---

## 5) Deploy the App
Update the image in `k8s/deployment.yaml` with your ECR image URI (from step 2). Then:

```bash
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl apply -f k8s/ingress.yaml
```

Check rollout:
```bash
kubectl -n apps get pods
kubectl -n apps get svc
kubectl -n ingress-nginx get svc
```

---

## 6) Get the ALB URL
List the ALB hostname created by the ingress:
```bash
kubectl -n ingress-nginx get svc ingress-nginx-controller
```
Look for the `EXTERNAL-IP` (DNS name). Open it in your browser:
```
http://<alb-dns>
```

---

## 7) Platform Add-ons with Helm

### Helm Basics
Helm is Kubernetes’ package manager. Think of it like apt/yum/Homebrew for Kubernetes.

- Packages manifests into versioned charts  
- Manages install/upgrade/rollback  
- Allows templating with values.yaml  
- Tracks releases for auditing and rollback  

### Namespaces
```bash
kubectl create ns devsecops --dry-run=client -o yaml | kubectl apply -f -
kubectl create ns sre --dry-run=client -o yaml | kubectl apply -f -
kubectl create ns finops --dry-run=client -o yaml | kubectl apply -f -
kubectl create ns observability --dry-run=client -o yaml | kubectl apply -f -
```

### Repos
```bash
helm repo add kyverno https://kyverno.github.io/kyverno/
helm repo add aqua https://aquasecurity.github.io/helm-charts/
helm repo add falcosecurity https://falcosecurity.github.io/charts
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo add opentelemetry https://open-telemetry.github.io/opentelemetry-helm-charts
helm repo add argo https://argoproj.github.io/argo-helm
helm repo add kubecost https://kubecost.github.io/cost-analyzer/
helm repo add kured https://weaveworks.github.io/kured/
helm repo update
```

### DevSecOps
- **Kyverno**: Admission policies  
- **Trivy**: Vulnerability scanning  
- **Falco**: Runtime detection  

### SRE
- **Argo Rollouts**: Progressive delivery  
- **Kured**: Safe automated reboots  

### FinOps
- **Kubecost**: Cost visibility  

### Observability
- **Prometheus + Grafana**: Metrics/dashboards  
- **Loki + Promtail**: Logs  
- **OpenTelemetry**: Traces/logs/metrics pipelines  

---

## 8) Cleanup
1. Remove Kubernetes resources:
```bash
kubectl delete ns apps --ignore-not-found
```

2. Destroy infra (reverse order):
```bash
cd terraform/eks  && terraform destroy -auto-approve
cd ../ecr         && terraform destroy -auto-approve
# usually keep terraform/backend state infra
```

3. If destroy fails with **DependencyViolation**, run:
```bash
chmod +x scripts/cleanup.sh
export FORCE_TERMINATE_INSTANCES=true
AWS_REGION=$AWS_REGION VPC_ID=<your-vpc-id> bash scripts/cleanup.sh
```

---

## Author
By Emmanuel Naweji, 2025  
**Cloud | DevOps | SRE | FinOps | AI Engineer**  
Helping businesses modernize infrastructure and guiding engineers into top 1% career paths.


