#!/bin/bash

./start-infra.sh

docker compose -f ../docker/docker-compose-applications.yml up -d