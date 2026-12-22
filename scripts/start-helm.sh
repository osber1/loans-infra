#!/bin/bash
source "$(dirname "${BASH_SOURCE[0]}")/_cluster.sh"

require_tools kubectl helm
require_local_cluster
require_default_ingress_class
require_no_plain_setup
update_hosts

kubectl apply -f ../k8s/infra/_namespace-loans.yaml
# Where Istio is installed, its proxies would tell the services not to record any request
kubectl label namespace loans istio-injection=disabled --overwrite
kubectl apply -f ../helm/grafana-dashboard.yaml
kubectl apply -f ../helm/rabbitmq-definitions.yaml

helm upgrade --install elasticsearch ../helm/elasticsearch -n loans
helm upgrade --install fluent-bit fluent-bit --repo https://fluent.github.io/helm-charts --version 0.59.1 --values ../helm/fluent-bit-values.yml -n loans
helm upgrade --install grafana grafana --repo https://grafana-community.github.io/helm-charts --version 15.5.2 --values ../helm/grafana-values.yml -n loans
helm upgrade --install kibana ../helm/kibana -n loans
helm upgrade --install loki loki --repo https://grafana-community.github.io/helm-charts --version 22.6.0 --values ../helm/loki-values.yml -n loans
helm upgrade --install mailpit ../helm/mailpit -n loans
helm upgrade --install otel-collector opentelemetry-collector --repo https://open-telemetry.github.io/opentelemetry-helm-charts --version 0.185.0 --values ../helm/otel-collector-values.yml -n loans
helm upgrade --install pgadmin pgadmin4 --repo https://helm.runix.net --version 1.72.0 --values ../helm/pgadmin-values.yml -n loans
helm upgrade --install postgres postgres --repo https://groundhog2k.github.io/helm-charts --version 1.6.10 --values ../helm/postgres-values.yml -n loans
helm upgrade --install prometheus prometheus --repo https://prometheus-community.github.io/helm-charts --version 31.3.1 --values ../helm/prometheus-values.yml -n loans
helm upgrade --install rabbitmq rabbitmq --repo https://groundhog2k.github.io/helm-charts --version 2.3.11 --values ../helm/rabbitmq-values.yml -n loans
helm upgrade --install redis redis --repo https://groundhog2k.github.io/helm-charts --version 2.5.6 --values ../helm/redis-values.yml -n loans
helm upgrade --install redis-commander ../helm/redis-commander --values ../helm/redis-commander-values.yml -n loans
helm upgrade --install tempo tempo --repo https://grafana-community.github.io/helm-charts --version 3.2.2 --values ../helm/tempo-values.yml -n loans
helm upgrade --install vault vault --repo https://helm.releases.hashicorp.com --version 0.35.0 --values ../helm/vault-values.yml -n loans

seed

helm upgrade --install back-office ../helm/spring-boot --values ../helm/back-office-values.yml -n loans
helm upgrade --install risk-checker ../helm/spring-boot --values ../helm/risk-checker-values.yml -n loans
helm upgrade --install notifications-service ../helm/spring-boot --values ../helm/notification-service-values.yml -n loans
wait_for_services
