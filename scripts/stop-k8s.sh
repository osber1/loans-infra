#!/bin/bash
source "$(dirname "${BASH_SOURCE[0]}")/_cluster.sh"

delete_data=false
case "${1:-}" in
  "") ;;
  --delete-data) delete_data=true ;;
  *) fail "Usage: $0 [--delete-data]" ;;
esac

require_tools kubectl helm
require_local_cluster

# Argo CD's applications go first, otherwise it would put everything back
if kubectl get crd applications.argoproj.io >/dev/null 2>&1; then
  kubectl delete applications.argoproj.io --all -n loans
fi
for release in $(helm list -n loans -q); do
  helm uninstall "$release" -n loans
done
kubectl delete all,ingress,configmap,secret,serviceaccount,role,rolebinding --all -n loans
# Older setups have a fluent-bit cluster role
kubectl delete clusterrole,clusterrolebinding fluent-bit loans-prometheus --ignore-not-found

if $delete_data; then
  kubectl delete namespace loans --ignore-not-found
  # Older installs kept pgAdmin's files in a folder that Kubernetes never clears
  if kubectl get persistentvolume pgadmin-pv-volume >/dev/null 2>&1; then
    kubectl delete persistentvolume pgadmin-pv-volume
    echo "pgAdmin's old files are still in /var/lib/pgadmin on the cluster node. Delete that folder yourself if you don't need it."
  fi
else
  echo "Volumes that were kept:"
  kubectl get persistentvolumeclaims -n loans
fi
