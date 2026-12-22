#!/bin/bash

docker compose -f ../docker/docker-compose.yml up -d

./seed_vault.sh localhost:8200

docker compose -f ../docker/docker-compose-applications.yml up -d