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
if [[ -d ../pulumi/.pulumi ]]; then
  PULUMI_CONFIG_PASSPHRASE="" pulumi destroy --cwd ../pulumi --stack local --refresh --yes
fi
for release in $(helm list -n loans -q); do
  helm uninstall "$release" -n loans
done
kubectl delete all,ingress,configmap,secret,serviceaccount,role,rolebinding --all -n loans
kubectl delete clusterrole,clusterrolebinding loans-prometheus --ignore-not-found

if $delete_data; then
  kubectl delete namespace loans --ignore-not-found
else
  echo "Volumes that were kept:"
  kubectl get persistentvolumeclaims -n loans
fi
