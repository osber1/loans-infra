#!/bin/bash

# Init
minikube start --memory 20000 --cpus=6 --driver=kvm2 --addons ingress
sudo ./hosts_remover.sh /etc/hosts
sudo ./hosts_populator.sh /etc/hosts $(minikube ip)
kubectl apply -f ../k8s/infra/_namespace-loans.yaml
kubectl apply -f ../helm/grafana-dashboard.yaml
kubectl apply -f ../helm/rabbitmq-definitions.yaml

sleep 20

# Install Helm services
helm upgrade --install elasticsearch ../helm/elasticsearch -n loans
helm upgrade --install fluent-bit fluent-bit --repo https://fluent.github.io/helm-charts --version 0.59.1 --values ../helm/fluent-bit-values.yml -n loans
helm upgrade --install grafana grafana --repo https://grafana-community.github.io/helm-charts --version 15.5.2 --values ../helm/grafana-values.yml -n loans
helm upgrade --install kibana ../helm/kibana -n loans
helm upgrade --install mailhog mailhog --repo https://codecentric.github.io/helm-charts --version 5.8.0 --values ../helm/mailhog-values.yml -n loans
helm upgrade --install pgadmin pgadmin4 --repo https://helm.runix.net --version 1.72.0 --values ../helm/pgadmin-values.yml -n loans
helm upgrade --install postgres postgres --repo https://groundhog2k.github.io/helm-charts --version 1.6.10 --values ../helm/postgres-values.yml -n loans
helm upgrade --install prometheus prometheus --repo https://prometheus-community.github.io/helm-charts --version 31.3.1 --values ../helm/prometheus-values.yml -n loans
helm upgrade --install rabbitmq rabbitmq --repo https://groundhog2k.github.io/helm-charts --version 2.3.11 --values ../helm/rabbitmq-values.yml -n loans
helm upgrade --install redis redis --repo https://groundhog2k.github.io/helm-charts --version 2.5.6 --values ../helm/redis-values.yml -n loans
helm upgrade --install redis-commander ../helm/redis-commander --values ../helm/redis-commander-values.yml -n loans
helm upgrade --install vault vault --repo https://helm.releases.hashicorp.com --version 0.35.0 --values ../helm/vault-values.yml -n loans

# Seed
./seed_vault.sh vault.osber.io
./seed_kibana.sh kibana.osber.io create_data_view-k8s-1.json
./seed_kibana.sh kibana.osber.io create_data_view-k8s-2.json

helm upgrade --install back-office ../helm/spring-boot --values ../helm/back-office-values.yml -n loans
helm upgrade --install risk-checker ../helm/spring-boot --values ../helm/risk-checker-values.yml -n loans
helm upgrade --install notifications-service ../helm/spring-boot --values ../helm/notification-service-values.yml -n loans

