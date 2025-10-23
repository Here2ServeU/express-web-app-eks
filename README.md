# Enterprise-Grade Express App Deployment on AWS EKS with Helm Add-Ons

A complete, beginner-friendly guide to deploying a production-ready Express.js stack on AWS using **Terraform**, **EKS**, **Docker**, and **Helm** — enhanced with **DevSecOps**, **SRE**, **FinOps**, and **Observability** integrations inspired by Fortune 500 infrastructure standards.

---

## Project Overview

This project provisions a **production-ready Express.js web application** on **AWS EKS** using **Terraform** and **Helm**.  
It integrates **DevSecOps**, **SRE**, and **FinOps** stacks to reflect real-world enterprise infrastructure for **security**, **observability**, and **cost optimization**.

---

## Project Structure

```
project-root/
├── app/                 # Express.js application source code
├── images/              # Architecture and diagram assets
├── k8s/                 # Kubernetes manifests (deployment, service, ingress)
├── policies/            # IAM and security policies (EBS, ALB, etc.)
├── scripts/             # Automation scripts (e.g., build_and_push.sh)
├── terraform/
│   ├── eks/             # EKS cluster infrastructure
│   └── helm/            # Helm add-ons for DevSecOps, SRE, FinOps
├── .gitignore
└── README.md
```

---

## Architecture Overview

The solution deploys an **Express.js web application** containerized with **Docker**, hosted on **AWS EKS**, and managed through **Terraform**.  
It uses **Helm** to install operational add-ons for **security**, **observability**, and **financial visibility**.

### Key Components
- **Terraform** — Provisions AWS infrastructure (VPC, EKS, IAM, ALB)
- **Docker + ECR** — Builds and stores container images securely
- **EKS (Managed Nodes + Fargate)** — Runs workloads with scalability and reliability
- **ALB Ingress Controller** — Routes external traffic securely
- **Helm Add-ons** — Deploys DevSecOps, SRE, and FinOps stacks
- **Prometheus, Grafana, Loki, Kubecost** — Observability and cost tracking

---

## Prerequisites

Before starting, ensure the following tools are installed:

| Tool | Purpose |
|------|----------|
| [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html) | Manage AWS resources |
| [kubectl](https://kubernetes.io/docs/tasks/tools/install-kubectl/) | Interact with Kubernetes clusters |
| [Terraform (>=1.3)](https://developer.hashicorp.com/terraform/downloads) | Infrastructure as Code |
| [Helm](https://helm.sh/docs/intro/install/) | Kubernetes package manager |
| [Docker](https://docs.docker.com/get-docker/) | Build and manage containers |
| [jq](https://stedolan.github.io/jq/download/) | Parse JSON output |
| [Git](https://git-scm.com/downloads) | Version control |

---

## Environment Configuration

Export the environment variables before deployment:

```bash
export AWS_REGION="us-east-1"
export TF_BUCKET="t2s-terraform-state"
export TF_LOCK_TABLE="terraform-locks"
export CLUSTER_NAME="t2s-eks"
```

---

## Step 1 — Build and Push Docker Image to ECR

The Docker image is built, tagged, and pushed to **ECR** using the provided build script.

**Path:** `scripts/build_and_push.sh`

```bash
bash scripts/build_and_push.sh
```

This script:
1. Builds the Express.js image  
2. Tags it with the ECR repository URL  
3. Authenticates with AWS ECR  
4. Pushes the image to ECR  

**Example output:**
```
<ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/t2s-express-app:latest
```

---

## Step 2 — Provision AWS EKS Infrastructure

Navigate to the **EKS** Terraform directory and apply infrastructure changes:

```bash
cd terraform/eks
terraform init
terraform apply -auto-approve
```

This provisions:
- A VPC with public and private subnets  
- EKS cluster with managed node groups  
- IAM roles, OIDC provider, and networking  
- ALB ingress controller IAM integration  

**Verify your cluster:**

```bash
aws eks describe-cluster --name t2s-eks --region us-east-1 --query "cluster.status"
```

Expected output:
```
"ACTIVE"
```

---

## Step 3 — Configure kubectl Access

```bash
aws eks update-kubeconfig --region us-east-1 --name t2s-eks
kubectl get nodes
```

Expected output shows your nodes in **Ready** state.

---

## Step 4 — Deploy Express Application to EKS

Update the container image in the Kubernetes manifest.

**Path:** `k8s/deployment.yaml`

```yaml
image: <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/t2s-express-app:latest
```

Deploy resources:

```bash
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl apply -f k8s/ingress.yaml
```

Retrieve the ALB URL:

```bash
kubectl get ingress -A
```

Access the application using the `EXTERNAL-IP` DNS URL.

---

## Step 5 — Install EBS CSI Driver (Persistent Storage)

Use the AWS-managed EBS CSI Driver:
```bash
aws eks create-addon   --cluster-name ${CLUSTER_NAME}   --addon-name aws-ebs-csi-driver   --region ${AWS_REGION}
```
- Run the following command to get the OIDC ID:
```bash
aws eks describe-cluster \
  --name t2s-eks \
  --query "cluster.identity.oidc.issuer" \
  --output text
```
- The output will be like this:
```txt
https://oidc.eks.us-east-1.amazonaws.com/id/B6CF34701328057FA525FCC384639B61
```
- Update the policy file, policies/ebs_csi_trust_policy.json to look like this:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::730335276920:oidc-provider/oidc.eks.us-east-1.amazonaws.com/id/1489BFBEF2DA0CF0DFA7BA4620BAA235"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "oidc.eks.us-east-1.amazonaws.com/id/1489BFBEF2DA0CF0DFA7BA4620BAA235:sub": "system:serviceaccount:kube-system:ebs-csi-controller-sa"
        }
      }
    }
  ]
}
```
- Apply the policy to your IAM role using this command:
```bash
aws iam update-assume-role-policy \
  --role-name AmazonEKS_EBS_CSI_DriverRole \
  --policy-document file://policies/ebs_csi_trust_policy.json
```
- Verify the policy:
```bash
aws iam get-role --role-name AmazonEKS_EBS_CSI_DriverRole --query "Role.AssumeRolePolicyDocument.Statement" --output json
```
- Link and start (or restart) the controller pods:
```bash
kubectl annotate serviceaccount ebs-csi-controller-sa \
  -n kube-system \
  eks.amazonaws.com/role-arn=arn:aws:iam::730335276920:role/AmazonEKS_EBS_CSI_DriverRole \
  --overwrite
```
- Restart the controller pods:
```bash
kubectl delete pods -n kube-system -l app=ebs-csi-controller
kubectl get pods -n kube-system | grep ebs
``` 
Expected:
```
ebs-csi-controller-xxxxx   6/6   Running
ebs-csi-node-xxxxx         3/3   Running
```

---

## Step 6 — Deploy Helm Add-Ons

Helm add-ons are managed under `terraform/helm`.

**Initialize providers:**
```bash
cd ../helm
terraform init
```

**Apply all Helm deployments:**
```bash
terraform apply -auto-approve
```

This installs:
- **DevSecOps:** Kyverno, Trivy Operator, Falco  
- **SRE:** Prometheus, Grafana, Loki  
- **FinOps:** Kubecost  

---

## Step 7 — Verify Helm Deployments

### DevSecOps
```bash
kubectl get pods -n devsecops
```

### SRE
```bash
kubectl get pods -n sre
kubectl -n sre port-forward svc/kube-prom-stack-grafana 3000:80
```
Visit: [http://localhost:3000](http://localhost:3000)

### FinOps
```bash
kubectl get pods -n finops
kubectl -n finops port-forward deployment/kubecost-cost-analyzer 9090
```
Visit: [http://localhost:9090](http://localhost:9090)

---

## Step 8 — Cleanup

To remove all resources:

```bash
cd terraform/helm && terraform destroy -auto-approve
cd ../eks && terraform destroy -auto-approve
```

If destroy fails with `DependencyViolation`, run:

```bash
chmod +x scripts/cleanup.sh
export FORCE_TERMINATE_INSTANCES=true
AWS_REGION=$AWS_REGION VPC_ID=<your-vpc-id> bash scripts/cleanup.sh
```

Then re-run:

```bash
cd terraform/eks && terraform destroy -auto-approve
```

---

## Summary

| Layer | Tools | Purpose |
|-------|-------|----------|
| Infrastructure | Terraform + AWS | EKS, VPC, IAM, ALB |
| Application | Docker + ECR | Express.js app containerization |
| Security | Kyverno, Trivy, Falco | Policy enforcement and threat detection |
| Observability | Prometheus, Grafana, Loki | Metrics and logs |
| Cost Optimization | Kubecost | FinOps visibility and analysis |

---

## Author

**Dr. Emmanuel Naweji**  
Cloud | DevOps | SRE | FinOps | AI Engineer  
Founder — **Transformed 2 Succeed (T2S)**  
Email: info@transformed2succeed.com  
Phone: +1 (605) 400-7773  

---

**License:** MIT  
© 2025 Transformed 2 Succeed — All Rights Reserved.
