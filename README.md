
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

### DevSecOps
#### Kyverno (Policy Engine)
```bash
helm upgrade --install kyverno kyverno/kyverno -n devsecops --create-namespace
# Optional baseline policies (disallow :latest, require limits, etc.)
helm upgrade --install kyverno-policies kyverno/kyverno-policies -n devsecops
```

#### Trivy Operator (Image/Config Scanning)
```bash
helm upgrade --install trivy-operator aqua/trivy-operator -n devsecops \
  --set trivy.ignoreUnfixed=true \
  --set 'trivy.severity={HIGH,CRITICAL}'
# View reports:
kubectl get vulnerabilityreports -A
# Verify install
helm ls -n devsecops
kubectl -n devsecops get pods -l app.kubernetes.io/name=trivy-operator
```

#### Falco (Runtime Threat Detection)
- Create this file, falco-values.yaml in the k8s/ directory and add the following code: 
```yaml
driver:
  enabled: true
  kind: modern_ebpf

falcoctl:
  artifact:
    install:
      enabled: true
    follow:
      enabled: false
  config:
    artifact:
      install:
        refs:
          - falco-rules:4
          - ghcr.io/falcosecurity/plugins/plugin/container:0.3.6

daemonset:
  resources:
    requests:
      cpu: 100m
      memory: 256Mi
    limits:
      memory: 1024Mi
```
- Run this command to apply:
```bash
helm upgrade --install falco falcosecurity/falco -n devsecops -f k8s/falco-values.yaml
```
- Verify:
```bash
helm get values falco -n devsecops
kubectl -n devsecops rollout status ds/falco
kubectl -n devsecops logs -l app.kubernetes.io/name=falco -c falco --tail=100
```

---

### SRE/Observability
#### kube-prometheus-stack (Prometheus, Alertmanager, Grafana)
```bash
kubectl create namespace sre
helm upgrade --install kube-prom-stack prometheus-community/kube-prometheus-stack -n sre \
  --set grafana.adminPassword="admin123" \
  --set prometheus.prometheusSpec.scrapeInterval="30s"
```
- Access Grafana locally:
```bash
kubectl -n sre port-forward svc/kube-prom-stack-grafana 3000:80
# Open http://localhost:3000 (user: admin, pass: admin123), then change your password
```

#### Loki + Promtail (Cluster Logging)
```bash
helm upgrade --install loki grafana/loki -n sre

helm upgrade --install promtail grafana/promtail -n sre \
  --set "config.clients[0].url=http://loki.sre.svc.cluster.local:3100/loki/api/v1/push"
```
- Add Loki datasource in Grafana (if not auto-added):
> URL: http://loki.sre.svc.cluster.local:3100

#### Tempo (traces) and OpenTelemetry Operator (Optional)
```bash
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update
helm upgrade --install loki grafana/loki-stack -n sre \
  --set grafana.enabled=false \
  --set promtail.enabled=true \
  --set loki.persistence.enabled=false

# Validate
kubectl get pods -n sre | grep promtail

# Confirm Logs are Flowing
kubectl logs -n sre -l app.kubernetes.io/name=promtail --tail=20
```
- Check the metrics/logs on Grafana
```bash
kubectl port-forward -n sre svc/kube-prom-stack-grafana 3000:80
```
- Go to http://localhost:3000/ to view the Dashboard

---

### FinOps

#### Create and Attach the IAM Role for EBS CSI Controller if Not Attached to the User
- Use this policy and attach to the IAM Role to create the resources:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "cloudformation:*",
        "iam:*",
        "eks:*",
        "sts:*",
        "ec2:*"
      ],
      "Resource": "*"
    }
  ]
}
```
- Follow these steps:
> 1.	Go to AWS Console → IAM → Users → t2s-user → Add permissions → Create inline policy
> 2.	Paste the JSON above.
>	3.	Save → Attach.

#### AWS EBS CSI Driver Setup for EKS

- The **AWS EBS CSI Driver** enables Kubernetes workloads on **Amazon EKS** to dynamically provision and manage Amazon Elastic Block Store (EBS) volumes.  
- Starting with **EKS v1.23**, this driver must be installed separately.


#### Create IAM Service Account for the EBS CSI Controller

- This IAM service account grants the EBS CSI Controller permission to create, attach, tag, and delete EBS volumes on your behalf.

```bash
eksctl create iamserviceaccount   --name ebs-csi-controller-sa   --namespace kube-system   --cluster <YOUR_EKS_CLUSTER_NAME>   --attach-policy-arn arn:aws:iam::<ACCOUNT_ID>:policy/AmazonEBSCSIDriverPolicy   --approve   --override-existing-serviceaccounts
```

> **Tip:**  
> If your IAM user doesn’t have CloudFormation or IAM privileges, create the IAM role manually in the AWS Console and link it to your EKS OIDC provider.  
> Then annotate the service account with that IAM role using:
>
> ```bash
> kubectl annotate serviceaccount ebs-csi-controller-sa >   -n kube-system >   eks.amazonaws.com/role-arn=arn:aws:iam::<ACCOUNT_ID>:role/AmazonEKS_EBS_CSI_DriverRole --overwrite
> ```

#### Install or Upgrade the AWS EBS CSI Driver Using Helm

- Once the IAM service account exists, install (or upgrade) the driver in the `kube-system` namespace:

```bash
helm repo add aws-ebs-csi-driver https://kubernetes-sigs.github.io/aws-ebs-csi-driver
helm repo update

helm upgrade --install aws-ebs-csi-driver aws-ebs-csi-driver/aws-ebs-csi-driver   -n kube-system   --set controller.serviceAccount.create=false   --set controller.serviceAccount.name=ebs-csi-controller-sa
```

> **Notes:**
> - The flag `controller.serviceAccount.create=false` tells Helm to use your existing IAM-bound service account instead of creating a new one.
> - Verify the installation:
>
>   ```bash
>   kubectl get pods -n kube-system | grep ebs
>   ```
>
>   You should see controller pods showing `6/6 Running`.

#### Validate the Installation

- Check that the driver has been registered:
```bash
kubectl get csidrivers
```

- Expected output:
```
NAME              ATTACHREQUIRED   PODINFOONMOUNT   MODE       AGE
ebs.csi.aws.com   true             false            Persistent 5m
```

- Then confirm pods:
```bash
kubectl get pods -n kube-system | grep ebs
```

- Expected output:
```
ebs-csi-controller-xxxxx   6/6   Running   0   1m
ebs-csi-node-xxxxx         3/3   Running   0   1m
```

#### Test Dynamic Volume Provisioning

(Optional) Test by creating a small PersistentVolumeClaim:

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: ebs-test
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
  storageClassName: gp2
```

Apply and check status:

```bash
kubectl apply -f ebs-test.yaml
kubectl get pvc ebs-test
```

Expected result:
```
NAME       STATUS   VOLUME                                     CAPACITY   ACCESS MODES   STORAGECLASS   AGE
ebs-test   Bound    pvc-xxxxxx                                 1Gi        RWO            gp2            30s
```

#### Troubleshooting

If the controller pods crash or stay in `CrashLoopBackOff`:

- **Verify IAM binding**
  ```bash
  kubectl get sa ebs-csi-controller-sa -n kube-system -o yaml | grep eks.amazonaws.com/role-arn
  ```

- **Restart controller pods**
  ```bash
  kubectl delete pods -n kube-system -l app=ebs-csi-controller
  ```

- **Check logs**
  ```bash
  kubectl logs -n kube-system deployment/ebs-csi-controller --all-containers --tail=50
  ```

Common errors and fixes:

| Error | Description | Fix |
|-------|--------------|-----|
| `UnauthorizedOperation: ec2:DescribeAvailabilityZones` | Missing IAM policy or unannotated SA | Ensure SA has correct IAM role |
| `region not found` | Missing AWS_REGION env var | Add region via Helm set flag |
| `CrashLoopBackOff` | Outdated pods still using old SA | Delete and redeploy driver |


#### Verification Summary

| Component | Expected Status | Purpose |
|------------|----------------|----------|
| `ebs-csi-controller` | 6/6 Running | Manages EBS volume lifecycle |
| `ebs-csi-node` | 3/3 Running | Mounts EBS volumes on nodes |
| `ebs-csi-controller-sa` | Annotated | Linked to IAM role with permissions |
| `kubecost-cost-analyzer PVC` | Bound | Verifies dynamic provisioning works |

#### Quick Verification Command

```bash
kubectl get pods -n kube-system | grep ebs && kubectl get pvc -A | grep Bound
```

If all pods are `Running` and PVCs are `Bound`, the **EBS CSI Driver** is successfully configured


#### Option A: Kubecost (Recommended)
- Create a values file for Kubecost to use your existing Prometheus.
- Save as, **kubecost-values.yaml**
```
kubecostProductConfigs:
  clusterName: "<YOUR_EKS_CLUSTER_NAME>"

prometheus:
  enabled: false
  fqdn: "http://kube-prom-stack-kube-prome-prometheus.sre.svc.cluster.local:9090"
  # NOTE: Service name can vary by chart version.
  # Verify with:
  #   kubectl -n sre get svc | grep prometheus
```
- Create the **finops** namespace
```bash
kubectl create namespace finops
```
- Install **Kubecost**
```bash
helm upgrade --install kubecost kubecost/cost-analyzer -n finops -f k8s/kubecost-values.yaml
```
##### Tips for AWS cost accuracy: 
- Start with in-cluster estimates; later integrate with AWS CUR/Billing APIs.
- Use consistent labels/tags (team, env, app) for showback/chargeback.

#### Option B: OpenCost (lighter weight)
```bash
helm upgrade --install opencost opencost/opencost -n finops \
  --set opencost.prometheus.internal.serviceName="kube-prom-stack-kube-p-prometheus" \
  --set opencost.prometheus.internal.namespaceName="sre" \
  --set opencost.prometheus.internal.port="9090"

kubectl -n finops port-forward svc/opencost 9003:9003
# Open http://localhost:9003
```

---

### Optional: Single-Run Bootstrap Script
- Use the bootstrap-observability-security-finops.sh located in the script directory
- Configure the file to use the correct values for region, cluster name and Grafana Admin password
- Run the following commands:
```bash
chmod +x scripts/bootstrap-observability-security-finops.sh
REGION=<region> CLUSTER_NAME=<cluster> GRAFANA_ADMIN_PASS=<pass> bash/scripts/bootstrap-observability-security-finops.sh
```

---

### Quick Validation
```bash
# Kyverno policies loaded?
kubectl -n devsecops get cpol,pol

# Trivy reports appearing?
kubectl get vulnerabilityreports -A | head

# Falco running?
kubectl -n devsecops get pods -l app.kubernetes.io/name=falco

# Prometheus targets:
# (port-forward Prometheus if desired; or check via Grafana)
kubectl -n sre get svc | grep prometheus

# Grafana dashboards (port-forward above)
# Visit http://localhost:3000 and check Kubernetes/Node/Pod dashboards

# Loki reachable?
kubectl -n sre port-forward svc/loki 3100:3100
# In Grafana, query logs via Loki datasource

# Kubecost reachable?
# Visit http://localhost:9090 (after port-forward)
```

### Sample Kyverno Policies (Apply to Improve Hygiene)
- Save as **disallow-latest.yaml**
```yaml
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: disallow-latest
spec:
  validationFailureAction: enforce
  rules:
    - name: require-not-latest
      match:
        any:
          - resources:
              kinds: ["Pod"]
      validate:
        message: "Using 'latest' tag is not allowed."
        pattern:
          spec:
            containers:
              - image: "!*:latest"
```

- Save as **require-requests-limits.yaml**
```yaml
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: require-requests-limits
spec:
  validationFailureAction: enforce
  rules:
    - name: check-resources
      match:
        any:
          - resources:
              kinds: ["Pod"]
      validate:
        message: "Containers must set resources.requests and resources.limits."
        pattern:
          spec:
            containers:
              - resources:
                  requests:
                    memory: "?*"
                    cpu: "?*"
                  limits:
                    memory: "?*"
                    cpu: "?*"
```
- Apply:
```
kubectl apply -f disallow-latest.yaml
kubectl apply -f require-requests-limits.yaml
```

### Production Tips
- Pin chart versions with --version for reproducible installs.
- Use Ingress/ALB (AWS Load Balancer Controller) for team access (instead of port-forward).
- Enable IRSA for any component needing AWS API access.
- Persist data: set persistent volumes for Grafana/Loki/Tempo where appropriate.
- Store Helm values and policies in Git; manage releases via GitOps (Argo CD or Flux).
- Limit access to Grafana/Kubecost with auth and network policies.

---

## Step 8: Cleanup

### Uninstall Helm Charts and Resources
- Run only if you wish to remove the stack.
```bash
# DevSecOps
helm uninstall kyverno -n devsecops || true
helm uninstall kyverno-policies -n devsecops || true
helm uninstall trivy-operator -n devsecops || true
helm uninstall falco -n devsecops || true

# SRE / Observability
helm uninstall kube-prom-stack -n sre || true
helm uninstall loki -n sre || true
helm uninstall promtail -n sre || true
helm uninstall tempo -n sre || true
helm uninstall opentelemetry-operator -n sre || true

# FinOps
helm uninstall kubecost -n finops || true
helm uninstall opencost -n finops || true

# Namespaces (optional)
kubectl delete ns devsecops sre finops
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


