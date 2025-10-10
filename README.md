
# **Enterprise-Grade Express App Deployment on AWS EKS with ALB**

*A complete beginner-friendly walkthrough to deploy a production-ready Express.js stack using Terraform, EKS, and Helm, integrated with DevSecOps, SRE, FinOps, and Observability tools used by Fortune 500 companies.*

---

## Architecture Diagram

This project deploys a production-style Express Web App on AWS using the following components:

- **Terraform**: Automates provisioning of VPC, ECR, EKS, IAM, and ALB.
- **Docker & ECR**: Builds and stores the Express app image.
- **EKS (Fargate + Managed Nodes)**: Hosts the containerized app securely and scalably.
- **ALB Ingress Controller**: Routes external traffic to the Kubernetes service via a load balancer.
- **Helm Add-ons**: Install DevSecOps, FinOps, SRE, and Observability tooling (Kyverno, Grafana, Kubecost, etc.).
- **PagerDuty + Prometheus AlertManager**: Enables real-time incident alerting and escalation.

### Visual Overview

![EKS Architecture](/images/eks-architecture-diagram.png)

> This diagram illustrates how your application moves from **code → container → cloud** with full support for security, observability, reliability, and cost optimization.


---

## Prerequisites

### Tools to Install

Make sure the following tools are installed on your machine before starting:

- [**AWS CLI**](https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html)  
  Command-line interface for interacting with AWS services.

- [**kubectl**](https://kubernetes.io/docs/tasks/tools/install-kubectl/)  
  CLI for running commands against Kubernetes clusters.

- [**Terraform** (>= 1.3)](https://developer.hashicorp.com/terraform/downloads)  
  Infrastructure as Code tool to provision and manage cloud resources.

- [**Helm**](https://helm.sh/docs/intro/install/)  
  Kubernetes package manager (like apt, yum, or Homebrew but for K8s).

- [**Docker**](https://docs.docker.com/get-docker/)  
  Build, run, and manage containers locally before pushing to ECR or deploying to EKS.

- [**jq**](https://stedolan.github.io/jq/download/)  
  Lightweight and flexible command-line JSON processor.

- [**Git**](https://git-scm.com/downloads)  
  Version control system for managing source code.

**Set Local Environment Variables:**
```bash
export AWS_REGION="us-east-1"                    # Use the appropriate region where to deploy the infrastructure. 
export TF_BUCKET="emmanuel-tf-state-09112025"    # Use the appropriate remote backend storage. E.g.: s3, etc.
export TF_LOCK_TABLE="terraform-locks"           # Use the appropriate DynamoDB Table for locking the State File. 
export ENVIRONMENT="dev"
```

### AWS Permissions Required

To deploy this infrastructure using Terraform, your AWS IAM user or role must have sufficient permissions across several services.

#### Required AWS Services:
- **IAM**: For creating roles and attaching policies (e.g., EKS, ALB, service accounts)
- **VPC**: To provision subnets, route tables, gateways, etc.
- **EKS**: To create and manage Kubernetes clusters
- **ECR**: To push Docker images for your Express app
- **ALB**: To configure ingress and expose services

#### How to Grant Permissions:

You can use:
- The [AdministratorAccess policy](https://docs.aws.amazon.com/IAM/latest/UserGuide/access_policies_job-functions.html#admin-access) (for full access), or
- A **custom IAM policy** that includes:
  - `iam:*`
  - `ec2:*`
  - `eks:*`
  - `ecr:*`
  - `elasticloadbalancing:*`

If using a **CI/CD pipeline** or **Terraform Cloud**, ensure the IAM **role** has trust relationships and access to these services.

> 🔗 [AWS IAM Policy Generator](https://awspolicygen.s3.amazonaws.com/policygen.html)  
> 🔗 [IAM Permissions Reference](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_actions-resources-contextkeys.html)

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
kubectl create ns opa --dry-run=client -o yaml | kubectl apply -f -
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
helm repo add openpolicyagent https://openpolicyagent.github.io/opa-helm-charts/charts
helm repo update
```

### Install Helm Charts into the Right Namespaces
#### DevSecOps
```bash
helm -n devsecops install kyverno kyverno/kyverno
helm -n devsecops install trivy-operator aqua/trivy-operator
helm -n devsecops install falco falcosecurity/falco
```

#### SRE
```bash
helm -n sre install argo-rollouts argo/argo-rollouts
helm -n sre install kured kured/kured
```
> 1. For Kured, first create a file and name it, **kured.yaml**
> 2. Add the following content:
```yaml
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: kured
  namespace: sre
spec:
  selector:
    matchLabels:
      name: kured
  template:
    metadata:
      labels:
        name: kured
    spec:
      containers:
      - name: kured
        image: weaveworks/kured:1.9.2
        securityContext:
          privileged: true
        volumeMounts:
        - name: dev
          mountPath: /dev
        - name: run
          mountPath: /run
      volumes:
      - name: dev
        hostPath:
          path: /dev
      - name: run
        hostPath:
          path: /run
      hostPID: true
```
> 3. Apply the file to the EKS cluster:
```bash
kubectl apply -f k8s/kured.yaml -n sre
```

#### FinOps
```bash
helm -n finops install kubecost kubecost/cost-analyzer
```

#### Observability
```bash
helm -n observability install kps prometheus-community/kube-prometheus-stack
helm -n observability install loki grafana/loki
helm -n observability install promtail grafana/promtail
helm -n observability install otel-operator opentelemetry/opentelemetry-operator
```

#### OPA (Open Policy Agent)
> 1. Create a file and name it, **opa.yaml**.
> 2. Add the following content:
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: opa
  namespace: opa
spec:
  replicas: 1
  selector:
    matchLabels:
      app: opa
  template:
    metadata:
      labels:
        app: opa
    spec:
      containers:
      - name: opa
        image: openpolicyagent/opa:0.42.2
        args:
        - "run"
        - "--server"
        - "--addr=0.0.0.0:8181"
        - "--log-level=debug"
        - "/policies/main.rego"
        volumeMounts:
        - name: policies
          mountPath: /policies
          readOnly: true
      volumes:
      - name: policies
        emptyDir: {}
---
apiVersion: v1
kind: Service
metadata:
  name: opa
  namespace: opa
spec:
  selector:
    app: opa
  ports:
  - protocol: TCP
    port: 8181
    targetPort: 8181
```
> 3. Apply the file to your EKS cluster:
```bash
kubectl apply -f opa.yaml -n opa
```
> 4. Configure OPA policies
- Create your desired OPA policies as Kubernetes ConfigMaps in the opa namespace.
- For example, use the following policy that enforces a specific label on all Pods and name it **opa-policies.yaml**:
```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: opa-policies
  namespace: opa
data:
  main.rego: |
    package kubernetes.admission

    deny[msg] {
      input.review.kind.kind == "Pod"
      not input.review.object.metadata.labels["app"]
      msg = "Pods must have the 'app' label"
    }
```
- Apply this ConfigMap to your cluster:
```bash
kubectl apply -f opa-policies.yaml
```
- Validate the OPA policy by creating a new Pod without the "app" label and see if OPA blocks the admission:
```bash
kubectl run nginx --image nginx
```
- The Pod creation should be denied with the error message defined in the OPA policy. 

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

## Validate All Tools & Access Dashboards

To validate that all tools are installed and access monitoring dashboards like Grafana or Prometheus, follow these steps:

---

### How to Validate Helm-Based Add-Ons Are Installed

**1. Check Helm Releases in Each Namespace**

Use this to verify all Helm charts were installed:

```bash
helm list -A
```

Expected output:
- `kyverno` in `devsecops`
- `falco` in `devsecops`
- `prometheus` in `observability`
- `grafana` in `observability`
- `kubecost` in `finops`
- `kured` in `sre`
- `argo-rollouts` in `sre`
- `opentelemetry` in `observability`
- `pagerduty` in `observability` *(connected via Prometheus Alertmanager)*

---

**2. Verify Kubernetes Resources**

Use `kubectl` to confirm the deployments, pods, and services are up:

```bash
kubectl get all -n devsecops
kubectl get all -n observability
kubectl get all -n finops
kubectl get all -n sre
```

Look for `Running` or `Completed` pods and `READY` status.

---

### How to Access Dashboards (Grafana, Prometheus, Kubecost)

> You’ll need `kubectl` port-forwarding to securely access dashboards from your local machine.

---

#### A. Grafana Dashboard

```bash
kubectl port-forward -n observability svc/grafana 3000:80
```

Access:
```
http://localhost:3000
```

Default login (if not customized via `values.yaml`):
- Username: `admin`
- Password: `prom-operator` or check secret:

```bash
kubectl get secret -n observability grafana -o jsonpath="{.data.admin-password}" | base64 --decode
```

---

#### B. Prometheus UI

```bash
kubectl port-forward -n observability svc/prometheus-server 9090:80
```

Access:
```
http://localhost:9090
```

Sample metrics to query:
```
up
node_cpu_seconds_total
container_memory_usage_bytes
```

---

#### C. Kubecost Dashboard (Cost Analysis)

```bash
kubectl port-forward -n finops svc/kubecost-cost-analyzer 9091:9090
```

Access:
```
http://localhost:9091
```

Insights:
- Cluster cost breakdown
- Workload cost trends
- Monthly savings recommendations

---

#### D. PagerDuty (Connected via Alertmanager)

1. Prometheus Alertmanager is usually installed alongside Prometheus.
2. PagerDuty integration uses a **receiver config** inside Alertmanager YAML:
   - You must configure this manually or via `Helm values.yaml`.
3. To verify:

```bash
kubectl -n observability get secret alertmanager-prometheus-alertmanager -o yaml
```

Decode and review `alertmanager.yaml` to confirm the PagerDuty webhook exists.

---

### Optional: Check Logs via Loki

If you’ve installed Loki and Promtail:

```bash
kubectl port-forward -n observability svc/loki 3100:3100
```

Inside Grafana:
- Navigate to **Explore**
- Choose **Loki** as the data source
- Search using:

```logql
{job="express-web-app"}
```

---

## Step 8: Cleanup

### Uninstall Helm Charts and Resources
To clean up your environment after testing or demoing, you can uninstall the Helm releases and delete associated Kubernetes namespaces.

Use the following `helm uninstall` commands to remove the charts:

```bash
helm uninstall kyverno -n devsecops
helm uninstall falco -n devsecops

helm uninstall prometheus -n observability
helm uninstall grafana -n observability
helm uninstall opentelemetry-collector -n observability
helm uninstall pagerduty -n observability  # If installed via Helm

helm uninstall kubecost -n finops

helm uninstall kured -n sre
helm uninstall argo-rollouts -n sre
```
### Delete Namespaces

```bash
kubectl delete ns devsecops --ignore-not-found
kubectl delete ns observability --ignore-not-found
kubectl delete ns finops --ignore-not-found
kubectl delete ns sre --ignore-not-found
helm list -A                                       # To validate the removal of all helm resources
kubectl get all -A                                 # To validate the removal of namespaces
```

> Note: If PagerDuty was installed via direct config to Alertmanager, you may need to delete the related alertmanager secret or config map:
```bash
kubectl -n observability delete secret alertmanager-prometheus-alertmanager
```

### Delete EKS Cluster and ECR
```bash
kubectl delete ns apps --ignore-not-found
cd terraform/eks && terraform destroy -auto-approve
cd ../ecr && terraform destroy -auto-approve
```

If destroy fails with `DependencyViolation`, run:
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


