#!/bin/bash
source "$(dirname "${BASH_SOURCE[0]}")/_cluster.sh"

require_tools kubectl helm
require_local_cluster
require_default_ingress_class
require_no_pulumi_setup
update_hosts

kubectl apply -f ../k8s/infra/_namespace-loans.yaml
# Where Istio is installed, its proxies would tell the services not to record any request
kubectl label namespace loans istio-injection=disabled --overwrite
helm upgrade --install argocd argo-cd --repo https://argoproj.github.io/argo-helm --version 10.20.12 --values ../helm/argocd-values.yml -n loans --wait

kubectl apply -f ../argo-cd-applications/infra
seed

kubectl apply -f ../argo-cd-applications/services

echo "Argo CD: http://argocd.osber.io (admin)"
echo "Password: $(kubectl -n loans get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d)"
