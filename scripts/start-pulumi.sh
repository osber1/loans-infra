#!/bin/bash
source "$(dirname "${BASH_SOURCE[0]}")/_cluster.sh"

require_tools kubectl pulumi java
require_local_cluster
require_default_ingress_class
require_no_plain_setup
update_hosts

kubectl apply -f ../k8s/infra/_namespace-loans.yaml
# Where Istio is installed, its proxies would tell the services not to record any request
kubectl label namespace loans istio-injection=disabled --overwrite

export PULUMI_CONFIG_PASSPHRASE=""
pulumi stack select local --create --cwd ../pulumi
pulumi up --cwd ../pulumi --stack local --refresh --yes
