
# Beginner2Mastery — Full Express Web App Deployment to EKS with ALB

This guide provides a step-by-step walkthrough to deploy a full-stack Express.js application on AWS using **Terraform**, **EKS**, and **Helm**, enhanced with DevSecOps, SRE, FinOps, and Observability best practices.

---

## Architecture Diagram

![EKS Architecture](../images/eks-architecture-diagram.png)

---

## Prerequisites

**Tools to Install:**
- aws CLI
- kubectl
- terraform (>=1.3)
- helm
- docker
- jq
- git

**Set Local Environment Variables:**
```bash
export AWS_REGION="us-east-1"
export TF_BUCKET="emmanuel-tf-state-09112025"
export TF_LOCK_TABLE="terraform-locks"
export ENVIRONMENT="dev"
```

**AWS Permissions Required:**
- IAM
- VPC
- EKS
- ECR
- ALB

---

## Step 1: Terraform Remote State

**Directory:** `terraform/backend`

```bash
cd terraform/backend
terraform init
terraform apply -auto-approve
```

---

## Step 2: Provision ECR + Push Docker Image

**Directory:** `terraform/ecr`

```bash
cd ../../terraform/ecr
terraform init
terraform apply -auto-approve
bash build_and_push.sh
```

This outputs the image URL to be used in Kubernetes manifests:
```
<ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/t2s-express-app:latest
```

---

## Step 3: Provision EKS + ALB Controller

**Directory:** `terraform/eks`

```bash
cd ../../terraform/eks
terraform init
terraform apply -auto-approve
```

This provisions:
- VPC (with public/private subnets)
- EKS Cluster (Fargate + Managed Nodes)
- IAM roles
- ALB Ingress Controller

---

## Step 4: Update kubeconfig

```bash
aws eks update-kubeconfig --region $AWS_REGION --name t2s-eks --alias t2s-eks
kubectl config use-context t2s-eks
kubectl cluster-info
kubectl get nodes
```

---

## Step 5: Deploy Express App to EKS

Update `k8s/deployment.yaml`:
```yaml
image: 780593603882.dkr.ecr.us-east-1.amazonaws.com/t2s-express-app:latest  # Replace me
```

Apply resources:
```bash
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl apply -f k8s/ingress.yaml
```

---

## Step 6: Get ALB URL

```bash
kubectl -n ingress-nginx get svc ingress-nginx-controller
```

Open the DNS name under `EXTERNAL-IP` in your browser.

---

## Step 7: Platform Add-ons with Helm

### Add Namespaces
```bash
kubectl create ns devsecops --dry-run=client -o yaml | kubectl apply -f -
kubectl create ns sre --dry-run=client -o yaml | kubectl apply -f -
kubectl create ns finops --dry-run=client -o yaml | kubectl apply -f -
kubectl create ns observability --dry-run=client -o yaml | kubectl apply -f -
```

### Helm Repositories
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

### Add-on Summary
#### **DevSecOps**
- **Kyverno**: Admission control and policy enforcement for Kubernetes resources.
- **Trivy**: Vulnerability scanning for container images and infrastructure as code (IaC).
- **Falco**: Real-time runtime threat detection and alerting.

#### **SRE (Site Reliability Engineering)**
- **Argo Rollouts**: Progressive delivery and canary deployments.
- **Kured**: Safe automated Kubernetes node reboots after OS updates.
- **PagerDuty**: Real-time alerting and incident response integrated with Prometheus Alertmanager.

#### **FinOps**
- **Kubecost**: Kubernetes cost visibility, allocation, and optimization insights.

#### **Observability**
- **Prometheus + Grafana**: Metrics collection, alerting, and visualization dashboards.
- **Loki + Promtail**: Lightweight log aggregation and querying in Grafana.
- **OpenTelemetry**: Vendor-neutral framework for collecting distributed traces, metrics, and logs.

---

## Step 8: Cleanup

```bash
kubectl delete ns apps --ignore-not-found
cd terraform/eks && terraform destroy -auto-approve
cd ../ecr && terraform destroy -auto-approve
```

If destroy fails with `DependencyViolation`, run:
```bash
chmod +x scripts/cleanup.sh
AWS_REGION=$AWS_REGION VPC_ID=<your-vpc-id> bash scripts/cleanup.sh
```

---

## Diagram — Platform Integration with Add-ons

![Platform Add-ons](../images/devsecops-finops-observability.png)


---

## Author
By Emmanuel Naweji, 2025  
**Cloud | DevOps | SRE | FinOps | AI Engineer**  
Helping businesses modernize infrastructure and guiding engineers into top 1% career paths.


