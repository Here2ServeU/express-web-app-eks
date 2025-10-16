# 🌍 Enterprise-Grade Express App Deployment on AWS EKS with ALB

*A complete, beginner-friendly guide to deploying a production-ready Express.js stack on AWS using Terraform, EKS, Docker, and Helm — enhanced with DevSecOps, SRE, FinOps, and Observability integrations inspired by Fortune 500 infrastructure standards.*

---

## 🏗️ Architecture Overview

This project provisions a **production-style Express Web Application** on **AWS EKS** and integrates enterprise tools for security, reliability, observability, and cost management.

### Key Components
- **Terraform** → Automates provisioning for VPC, ECR, EKS, IAM, and ALB.
- **Docker + ECR** → Builds and stores container images securely.
- **EKS (Fargate + Managed Nodes)** → Runs containerized workloads with scalability and resilience.
- **ALB Ingress Controller** → Routes incoming traffic through an AWS Load Balancer.
- **Helm Add-ons** → Deploys integrated tools (Kyverno, Trivy, Falco, Grafana, Kubecost, etc.).
- **Prometheus + AlertManager + PagerDuty** → Enables observability and alerting for incidents.

### Diagram
![EKS Architecture](/images/eks-architecture-diagram.png)

> This diagram shows the full lifecycle: **Code → Container → Cloud**, including DevSecOps, SRE, FinOps, and Observability layers.

---

## 🧰 Prerequisites

Before starting, ensure these tools are installed on your local machine:

| Tool | Purpose |
|------|----------|
| [**AWS CLI**](https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html) | Manage AWS resources |
| [**kubectl**](https://kubernetes.io/docs/tasks/tools/install-kubectl/) | Interact with Kubernetes clusters |
| [**Terraform (>=1.3)**](https://developer.hashicorp.com/terraform/downloads) | Provision cloud resources as code |
| [**Helm**](https://helm.sh/docs/intro/install/) | Manage Kubernetes packages |
| [**Docker**](https://docs.docker.com/get-docker/) | Build and manage containers |
| [**jq**](https://stedolan.github.io/jq/download/) | Parse JSON data |
| [**Git**](https://git-scm.com/downloads) | Version control |

### Configure Environment Variables

```bash
export AWS_REGION="us-east-1"
export TF_BUCKET="t2s-terraform-state"
export TF_LOCK_TABLE="terraform-locks"
export ENVIRONMENT="dev"
```

---

## 🧑‍💻 Step 1: Configure Terraform Backend

**Path:** `terraform/backend`

```bash
cd terraform/backend
terraform init
terraform apply -auto-approve
```

This creates an S3 bucket and DynamoDB table for remote state and locking.

---

## 🐳 Step 2: Build and Push the Docker Image to ECR

**Path:** `terraform/ecr`

```bash
cd ../../terraform/ecr
terraform init
terraform apply -auto-approve
bash build_and_push.sh
```

This script builds and uploads your Express app image to ECR.

Output example:
```
<ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/t2s-express-app:latest
```

---

## ☁️ Step 3: Provision EKS and ALB Infrastructure

**Path:** `terraform/eks`

```bash
cd ../../terraform/eks
terraform init
terraform apply -auto-approve
```

This provisions:
- VPC (public/private subnets)
- EKS Cluster (Fargate + Managed Nodes)
- IAM roles and OIDC
- AWS ALB Ingress Controller

---

## 🔐 Step 4: Configure kubectl Access

```bash
aws eks update-kubeconfig --region $AWS_REGION --name t2s-eks
kubectl config use-context t2s-eks
kubectl cluster-info
kubectl get nodes
```

---

## 🚀 Step 5: Deploy the Express App to EKS

Edit the deployment image in `k8s/deployment.yaml`:

```yaml
image: <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/t2s-express-app:latest
```

Then deploy to the cluster:

```bash
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl apply -f k8s/ingress.yaml
```

Get your ALB URL:

```bash
kubectl -n ingress-nginx get svc ingress-nginx-controller
```

Visit the DNS name listed under `EXTERNAL-IP` in your browser.

---

## 🧩 Step 6: Install DevSecOps Add-ons with Helm

### Kyverno — Policy Engine
```bash
helm upgrade --install kyverno kyverno/kyverno -n devsecops --create-namespace
helm upgrade --install kyverno-policies kyverno/kyverno-policies -n devsecops
```

### Trivy Operator — Vulnerability & Config Scanning
```bash
helm upgrade --install trivy-operator aqua/trivy-operator -n devsecops   --set trivy.ignoreUnfixed=true   --set 'trivy.severity={HIGH,CRITICAL}'
```

### Falco — Runtime Threat Detection
Create `k8s/falco-values.yaml` and add Falco configurations, then install:
```bash
helm upgrade --install falco falcosecurity/falco -n devsecops -f k8s/falco-values.yaml
```

Verify Falco logs:
```bash
kubectl -n devsecops logs -l app.kubernetes.io/name=falco -c falco --tail=100
```

---

## 🧠 Step 7: Add SRE and Observability Tools

### Prometheus + Grafana Stack
```bash
kubectl create namespace sre
helm upgrade --install kube-prom-stack prometheus-community/kube-prometheus-stack -n sre   --set grafana.adminPassword="admin123"   --set prometheus.prometheusSpec.scrapeInterval="30s"
```

Access Grafana:
```bash
kubectl -n sre port-forward svc/kube-prom-stack-grafana 3000:80
# Visit http://localhost:3000 (user: admin / pass: admin123)
```

### Loki + Promtail (Logging)
```bash
helm upgrade --install loki grafana/loki -n sre
helm upgrade --install promtail grafana/promtail -n sre   --set "config.clients[0].url=http://loki.sre.svc.cluster.local:3100/loki/api/v1/push"
```

---

## 💰 Step 8: Configure FinOps (Kubecost)

Create `k8s/kubecost-values.yaml`:

```yaml
kubecostProductConfigs:
  clusterName: "<YOUR_EKS_CLUSTER_NAME>"

prometheus:
  enabled: false
  fqdn: "http://kube-prom-stack-kube-prome-prometheus.sre.svc.cluster.local:9090"
```

Then install Kubecost:

```bash
kubectl create namespace finops
helm upgrade --install kubecost kubecost/cost-analyzer -n finops -f k8s/kubecost-values.yaml
```

Access Kubecost:
```bash
kubectl port-forward -n finops deployment/kubecost-cost-analyzer 9090
# Visit http://localhost:9090
```

---

## ⚡ Step 9: Enable AWS EBS CSI Driver (Persistent Storage)

1. Create IAM service account:
```bash
eksctl create iamserviceaccount   --name ebs-csi-controller-sa   --namespace kube-system   --cluster <YOUR_EKS_CLUSTER_NAME>   --attach-policy-arn arn:aws:iam::<ACCOUNT_ID>:policy/AmazonEBSCSIDriverPolicy   --approve   --override-existing-serviceaccounts
```

2. Install driver via Helm:
```bash
helm repo add aws-ebs-csi-driver https://kubernetes-sigs.github.io/aws-ebs-csi-driver
helm repo update
helm upgrade --install aws-ebs-csi-driver aws-ebs-csi-driver/aws-ebs-csi-driver   -n kube-system   --set controller.serviceAccount.create=false   --set controller.serviceAccount.name=ebs-csi-controller-sa
```

3. Validate pods:
```bash
kubectl get pods -n kube-system | grep ebs
```

---

## Step 10: Cleanup Resources

```bash
# Uninstall Helm releases
helm uninstall kyverno kyverno-policies trivy-operator falco -n devsecops || true
helm uninstall kube-prom-stack loki promtail -n sre || true
helm uninstall kubecost -n finops || true

# Delete namespaces
kubectl delete ns devsecops sre finops || true

# Destroy infrastructure
cd terraform/eks && terraform destroy -auto-approve
cd ../ecr && terraform destroy -auto-approve
```

- If destroy fails with `DependencyViolation`, run:
```bash
chmod +x scripts/cleanup.sh
export FORCE_TERMINATE_INSTANCES=true
AWS_REGION=$AWS_REGION VPC_ID=<your-vpc-id> bash scripts/cleanup.sh
```
- And then run, 
```bash
cd terraform/eks && terraform destroy -auto-approve
```

---

## Summary

| Layer | Tools | Purpose |
|-------|--------|----------|
| **App Layer** | Express.js + Docker | Web Application |
| **Infra Layer** | Terraform + EKS + ALB | Cloud foundation |
| **DevSecOps** | Kyverno, Trivy, Falco | Security & compliance |
| **SRE/Observability** | Prometheus, Grafana, Loki | Monitoring & alerting |
| **FinOps** | Kubecost | Cost visibility |
| **Storage** | EBS CSI Driver | Persistent volumes |

---

## Author

**Dr. Emmanuel Naweji**  
Cloud | DevOps | SRE | FinOps | AI Engineer  
Founder — **Transformed 2 Succeed (T2S)**  
Empowering businesses to scale with DevOps automation and AI-driven infrastructure.

---

**License:** MIT  
© 2025 Transformed 2 Succeed — All Rights Reserved.
