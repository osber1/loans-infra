#!/bin/bash
source "$(dirname "${BASH_SOURCE[0]}")/_cluster.sh"

require_tools kubectl helm istioctl
require_local_cluster
require_default_ingress_class
require_no_pulumi_setup

istioctl install -f ../k8s/istio/install/istio-operator.yaml -y
update_hosts

kubectl apply -f ../k8s/infra/_namespace-loans.yaml
kubectl apply -k ../shared
kubectl apply -f ../k8s/infra
kubectl apply -f ../k8s/istio
seed

kubectl apply -f ../k8s/services
wait_for_services
