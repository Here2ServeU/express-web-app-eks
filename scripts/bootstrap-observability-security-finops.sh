#!/usr/bin/env bash
set -euo pipefail

REGION="${REGION:-us-east-1}"
CLUSTER_NAME="${CLUSTER_NAME:-my-eks}"
GRAFANA_ADMIN_PASS="${GRAFANA_ADMIN_PASS:-admin123}"

echo "[+] Updating kubeconfig for $CLUSTER_NAME in $REGION"
aws eks update-kubeconfig --region "$REGION" --name "$CLUSTER_NAME"

echo "[+] Creating namespaces"
kubectl create namespace devsecops || true
kubectl create namespace sre || true
kubectl create namespace finops || true

echo "[+] Adding Helm repos"
helm repo add kyverno https://kyverno.github.io/kyverno/ || true
helm repo add aqua https://aquasecurity.github.io/helm-charts/ || true
helm repo add falcosecurity https://falcosecurity.github.io/charts || true
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts || true
helm repo add grafana https://grafana.github.io/helm-charts || true
helm repo add opentelemetry https://open-telemetry.github.io/opentelemetry-helm-charts || true
helm repo add kubecost https://kubecost.github.io/cost-analyzer/ || true
helm repo add opencost https://opencost.github.io/opencost-helm-chart || true
helm repo update

echo "[+] Installing Kyverno"
helm upgrade --install kyverno kyverno/kyverno -n devsecops --create-namespace
helm upgrade --install kyverno-policies kyverno/kyverno-policies -n devsecops

echo "[+] Installing Trivy Operator"
helm upgrade --install trivy-operator aqua/trivy-operator -n devsecops \
  --set trivy.ignoreUnfixed=true \
  --set "trivy.severity=HIGH,CRITICAL"

echo "[+] Installing Falco (eBPF)"
helm upgrade --install falco falcosecurity/falco -n devsecops \
  --set driver.enabled=true \
  --set driver.kind=ebpf

echo "[+] Installing kube-prometheus-stack"
helm upgrade --install kube-prom-stack prometheus-community/kube-prometheus-stack -n sre \
  --set grafana.adminPassword="$GRAFANA_ADMIN_PASS" \
  --set prometheus.prometheusSpec.scrapeInterval="30s"

echo "[+] Installing Loki and Promtail"
helm upgrade --install loki grafana/loki -n sre
helm upgrade --install promtail grafana/promtail -n sre \
  --set "config.clients[0].url=http://loki.sre.svc.cluster.local:3100/loki/api/v1/push"

echo "[+] Installing Tempo and OpenTelemetry Operator"
helm upgrade --install tempo grafana/tempo -n sre
helm upgrade --install opentelemetry-operator opentelemetry/opentelemetry-operator -n sre

echo "[+] Kubecost install requires Prometheus service FQDN. Detecting..."
PROM_SVC=$(kubectl -n sre get svc -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}' | grep prometheus | head -n1)
if [[ -z "${PROM_SVC:-}" ]]; then
  echo "[!] Could not auto-detect Prometheus service. Set manually in kubecost-values.yaml"
else
  echo "prometheus:
  enabled: false
  fqdn: \"http://${PROM_SVC}.sre.svc:9090\"
kubecostProductConfigs:
  clusterName: \"${CLUSTER_NAME}\"" > kubecost-values.yaml

  echo "[+] Installing Kubecost with detected Prometheus: ${PROM_SVC}"
  helm upgrade --install kubecost kubecost/cost-analyzer -n finops -f kubecost-values.yaml
fi

echo "[✓] Installed DevSecOps, SRE, and FinOps baseline on EKS."
echo "Next steps:"
echo "- Port-forward Grafana: kubectl -n sre port-forward svc/kube-prom-stack-grafana 3000:80"
echo "- Port-forward Kubecost: kubectl -n finops port-forward svc/kubecost-cost-analyzer 9090:9090"
