# Shared by the Kubernetes scripts: source it, don't run it.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

require_tools() {
  local tool
  for tool in "$@"; do
    command -v "$tool" >/dev/null || fail "$tool is not installed or not on the PATH."
  done
}

# These scripts install into, and remove from, whatever cluster kubectl points at
require_local_cluster() {
  local context
  context=$(kubectl config current-context) || fail "kubectl has no current context. Start your cluster first."
  case "$context" in
    rancher-desktop | minikube | docker-desktop | orbstack | colima* | kind-* | k3d-*) ;;
    *) [[ "${ALLOW_CONTEXT:-}" == "$context" ]] || fail "'$context' doesn't look like a local cluster. To use it anyway, set ALLOW_CONTEXT=$context." ;;
  esac
  kubectl get nodes >/dev/null || fail "Cluster '$context' is not reachable. Start it first."
  echo "Using cluster: $context"
}

# The manifests name no ingress class, so the cluster needs a default one
require_default_ingress_class() {
  kubectl get ingressclass -o yaml | grep 'is-default-class: "true"' >/dev/null ||
    fail "The cluster has no default ingress class. On minikube run: minikube addons enable ingress"
}

ingress_ip() {
  if [[ -n "${INGRESS_IP:-}" ]]; then
    echo "$INGRESS_IP"
    return
  fi
  local ip
  # The ingress controller's load balancer if it has one, otherwise the node
  ip=$(kubectl get service -A -o jsonpath='{range .items[?(@.spec.type=="LoadBalancer")]}{.metadata.namespace}{" "}{.status.loadBalancer.ingress[0].ip}{.status.loadBalancer.ingress[0].hostname}{"\n"}{end}' |
    awk '$1 != "istio-system" && $2 != "" && !found++ { print $2 }')
  [[ "$ip" == "localhost" ]] && ip=127.0.0.1
  [[ -n "$ip" ]] || ip=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
  echo "$ip"
}

update_hosts() {
  local ip host missing=""
  ip=$(ingress_ip)
  for host in $(./hosts_populator.sh --list); do
    awk -v ip="$ip" -v host="$host" '
      /^[[:space:]]*#/ { next }
      { for (i = 2; i <= NF; i++) if ($i == host) { if ($1 == ip) ok = 1; else other = 1 } }
      END { exit !(ok && !other) }' /etc/hosts || missing="$missing $host"
  done
  if [[ -z "$missing" ]]; then
    echo "/etc/hosts already points to $ip"
    return
  fi
  echo "Pointing the osber.io names to $ip in /etc/hosts (needs sudo)"
  sudo ./hosts_remover.sh /etc/hosts
  sudo ./hosts_populator.sh /etc/hosts "$ip"
}

# The Helm and plain setups use the same names, so only one can be installed
require_no_helm_setup() {
  if helm status postgres -n loans >/dev/null 2>&1; then
    fail "The Helm setup is installed. Run ./stop-k8s.sh first."
  fi
}

require_no_plain_setup() {
  if kubectl get deployment postgres -n loans >/dev/null 2>&1; then
    fail "The plain Kubernetes or Argo CD setup is installed. Run ./stop-k8s.sh first."
  fi
}

seed() {
  ./seed_vault.sh vault.osber.io
  ./seed_kibana.sh kibana.osber.io create_data_view-k8s-1.json
  ./seed_kibana.sh kibana.osber.io create_data_view-k8s-2.json
}

wait_for_services() {
  local service
  for service in back-office risk-checker notification-service; do
    kubectl rollout status -n loans "deployment/$service" --timeout=5m
  done
}
