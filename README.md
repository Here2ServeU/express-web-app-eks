# Enterprise-Grade Express App Deployment on AWS EKS with ALB

*A complete, beginner-friendly guide to deploying a production-ready Express.js stack on AWS using Terraform, EKS, Docker, and Helm — enhanced with DevSecOps, SRE, FinOps, and Observability integrations inspired by Fortune 500 infrastructure standards.*

---

## Architecture Overview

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

## Prerequisites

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

## Step 1: Configure Terraform Backend

**Path:** `terraform/backend`

```bash
cd terraform/backend
terraform init
terraform apply -auto-approve
```

This creates an S3 bucket and DynamoDB table for remote state and locking.

---

## Step 2: Build and Push the Docker Image to ECR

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

## Step 3: Provision EKS and ALB Infrastructure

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

## Step 4: Configure kubectl Access

```bash
aws eks update-kubeconfig --region $AWS_REGION --name t2s-eks
kubectl config use-context t2s-eks
kubectl cluster-info
kubectl get nodes
```

---

## Step 5: Deploy the Express App to EKS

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

## Step 6: Install Recommended EBS CSI Add-on

Use the AWS-managed add-on (recommended):

```bash
aws eks create-addon --cluster-name ${CLUSTER_NAME} --addon-name aws-ebs-csi-driver --region ${AWS_REGION}
```

Verify readiness:

```bash
aws eks describe-addon --cluster-name ${CLUSTER_NAME} --addon-name aws-ebs-csi-driver --region ${AWS_REGION} --query "addon.status"
kubectl get pods -n kube-system | grep ebs
```

### Manual Configuration (if needed)

If the add-on doesn’t automatically configure, use the steps below to set up the EBS CSI Driver manually with IAM Role and ServiceAccount binding.


### 1️. Create the Trust Policy File

```bash
mkdir -p policies
nano policies/ebs_csi_trust_policy.json
```

Paste this content:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::730335276920:oidc-provider/oidc.eks.us-east-1.amazonaws.com/id/17E08011DA5A6EF1EC7F302FE65309E8"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "oidc.eks.us-east-1.amazonaws.com/id/17E08011DA5A6EF1EC7F302FE65309E8:sub": "system:serviceaccount:kube-system:ebs-csi-controller-sa"
        }
      }
    }
  ]
}
```

### 2️. Create the IAM Role

```bash
aws iam create-role --role-name AmazonEKS_EBS_CSI_DriverRole --assume-role-policy-document file://policies/ebs_csi_trust_policy.json
```

### 3️. Attach the AWS-Managed Policy

```bash
aws iam attach-role-policy --role-name AmazonEKS_EBS_CSI_DriverRole --policy-arn arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy
```

### 4️. Annotate the Kubernetes Service Account

```bash
kubectl annotate serviceaccount ebs-csi-controller-sa -n kube-system eks.amazonaws.com/role-arn=arn:aws:iam::730335276920:role/AmazonEKS_EBS_CSI_DriverRole --overwrite
```

### 5️. Restart the EBS CSI Controller Pods

```bash
kubectl delete pods -n kube-system -l app=ebs-csi-controller
```


### 6️. Verify EBS CSI Deployment

```bash
kubectl get pods -n kube-system | grep ebs
```

Expected:
```
ebs-csi-controller-xxxxx   6/6   Running
ebs-csi-node-xxxxx         3/3   Running
```

### 7️. Confirm Role Annotation

```bash
kubectl get sa ebs-csi-controller-sa -n kube-system -o yaml | grep role-arn
```

Expected:
```
eks.amazonaws.com/role-arn: arn:aws:iam::730335276920:role/AmazonEKS_EBS_CSI_DriverRole
```

### 8️. Verify IAM Policy Attachment

```bash
aws iam list-attached-role-policies --role-name AmazonEKS_EBS_CSI_DriverRole
```

Expected:
```
AmazonEBSCSIDriverPolicy
```

---


## Step 7: DevSecOps Add-ons (Kyverno, Trivy, Falco)

```bash
kubectl create namespace devsecops
```

### Kyverno
```bash
helm repo add kyverno https://kyverno.github.io/kyverno/
helm repo update
helm upgrade --install kyverno kyverno/kyverno -n devsecops --create-namespace
helm upgrade --install kyverno-policies kyverno/kyverno-policies -n devsecops
```

### Trivy
```bash
helm repo add aqua https://aquasecurity.github.io/helm-charts/
helm repo update
helm upgrade --install trivy-operator aqua/trivy-operator \
  -n devsecops \
  --set trivy.ignoreUnfixed=true \
  --set "trivy.severity={HIGH,CRITICAL}"
```

### Falco
```bash
helm repo add falcosecurity https://falcosecurity.github.io/charts
helm upgrade --install falco falcosecurity/falco -n devsecops -f k8s/falco-values.yaml
```

---

## Step 8: SRE & Observability (Prometheus, Grafana, Loki)

```bash
kubectl create namespace sre
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

helm upgrade --install kube-prom-stack prometheus-community/kube-prometheus-stack -n sre   --set grafana.adminUser=admin --set grafana.adminPassword=admin123
kubectl -n sre port-forward svc/kube-prom-stack-grafana 3000:80
```

**Loki + Promtail**
```bash
helm upgrade --install loki-stack grafana/loki-stack -n sre --set grafana.enabled=false --set promtail.enabled=true
```

---

## Step 9: FinOps (Kubecost)

```bash
kubectl create namespace finops
helm repo add kubecost https://kubecost.github.io/cost-analyzer/
helm repo update
helm upgrade --install kubecost kubecost/cost-analyzer -n finops -f k8s/kubecost-values.yaml
kubectl -n finops port-forward deployment/kubecost-cost-analyzer 9090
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

## **Outcome**
A secure, observable, and cost-optimized Express.js deployment aligned with **T2S Observability & Platform Engineering Framework (2025)**.

---

## Author

**Dr. Emmanuel Naweji**  
Cloud | DevOps | SRE | FinOps | AI Engineer  
Founder — **Transformed 2 Succeed (T2S)**  
Empowering businesses to scale with DevOps automation and AI-driven infrastructure.

---

**License:** MIT  
© 2025 Transformed 2 Succeed — All Rights Reserved.
