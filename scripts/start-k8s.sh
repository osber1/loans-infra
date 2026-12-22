#!/bin/bash
source "$(dirname "${BASH_SOURCE[0]}")/_cluster.sh"

require_tools kubectl helm istioctl
require_local_cluster
require_default_ingress_class
require_no_helm_setup

# Only the control plane: the cluster's own ingress controller handles incoming traffic
istioctl install --set profile=minimal -y
update_hosts

kubectl apply -f ../k8s/infra
kubectl apply -f ../k8s/istio
seed

kubectl apply -f ../k8s/services
wait_for_services
