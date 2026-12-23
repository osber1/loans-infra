#!/bin/bash

services=(
"back-office.osber.io"
"risk.osber.io"
"notifications.osber.io"
"vault.osber.io"
"redis.osber.io"
"rabbitmq.osber.io"
"prometheus.osber.io"
"pgadmin.osber.io"
"mailpit.osber.io"
"grafana.osber.io"
"keycloak.osber.io"
"argocd.osber.io"
)

if [ "$1" = "--list" ]; then
    printf '%s\n' "${services[@]}"
    exit
fi

if [ $# -ne 2 ]; then
    echo "Usage: $0 <filename> <ip>"
    exit 1
fi

for service in "${services[@]}"; do
    echo "$2 $service" >> "$1"
done
