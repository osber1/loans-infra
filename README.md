# Loans Project Config Files

In this folder lays all configuration files and Argo CD setup. Other part of the project can be found [here](https://github.com/osber1/loans).

## Links

| Docker                                                           | Kubernetes                                                               |
|------------------------------------------------------------------|--------------------------------------------------------------------------|
| [Back-office Actuator](http://localhost:8080/actuator)           | [Back-office Actuator](http://back-office.osber.io/actuator)             |
| [Risk Checker Actuator](http://localhost:8081/actuator)          | [Risk Checker Actuator](http://risk.osber.io/actuator)                   |
| [Notifications Service Actuator](http://localhost:8082/actuator) | [Notifications Service Actuator](http://notifications.osber.io/actuator) |
| [RabbitMQ](http://localhost:15672)                               | [RabbitMQ](http://rabbitmq.osber.io)                                     |
| [Mailpit](http://localhost:8025)                                 | [Mailpit](http://mailpit.osber.io)                                       |
| [pgAdmin](http://localhost:5050)                                 | [pgAdmin](http://pgadmin.osber.io)                                       |
| [Redis Commander](http://localhost:5123)                         | [Redis Commander](http://redis.osber.io)                                 |
| [Vault](http://localhost:8200)                                   | [Vault](http://vault.osber.io)                                           |
| [Prometheus](http://localhost:9090)                              | [Prometheus](http://prometheus.osber.io)                                 |
| [Grafana](http://localhost:3000)                                 | [Grafana](http://grafana.osber.io)                                       |
| [Kibana](http://localhost:5601)                                  | [Kibana](http://kibana.osber.io)                                         |

## Startup

Run the scripts from the `scripts` folder.

### Docker

* `./start.sh` starts everything.
* `./start-infra.sh` starts only the infrastructure.
* `./stop.sh` stops everything and removes the service images.

### Kubernetes

The scripts install into the local cluster `kubectl` points at, such as Rancher Desktop or minikube. Start it first, with about
16 GB of memory. It needs a default ingress class: Rancher Desktop has one, and on minikube run `minikube addons enable ingress`.

| Script              | Installs                                         | Also needs         |
|---------------------|--------------------------------------------------|--------------------|
| `./start-k8s.sh`    | The plain manifests, with Istio                  | `helm`, `istioctl` |
| `./start-argocd.sh` | Argo CD, which installs the manifests from GitHub | `helm`             |
| `./start-helm.sh`   | The Helm charts                                  | `helm`             |

* The Helm setup can't run next to the other two, so run `./stop-k8s.sh` before switching.
* `./stop-k8s.sh` keeps the PostgreSQL, Elasticsearch and (except with Helm) pgAdmin data. Add `--delete-data` to delete it too. Istio stays installed.
* The scripts ask for your password when the `osber.io` names in `/etc/hosts` need updating. If they pick the wrong address,
  set `INGRESS_IP`.
* Service images that already exist locally are used as they are. Run `docker pull` to get newer ones.

### Tracing

`./start-k8s.sh` makes Istio send traces to Jaeger over OpenTelemetry. Every request to the three services is traced; the
other pods start no traces. Open the UIs with `istioctl dashboard jaeger` and `istioctl dashboard kiali`.

* `back-office.loans` is the Istio proxy of back-office, `back-office` is the application itself. The other services follow
  the same pattern.
* RabbitMQ traffic isn't HTTP, so only the applications report spans for it.
* Prometheus' own metric scrapes show up too. Pick an operation such as `http post /api/v1/clients` to skip them.
* The settings are in `k8s/istio/install/istio-operator.yaml` and `k8s/istio/tracing.yaml`.
## Upgrading PostgreSQL 18 to 19

PostgreSQL 19 can't read a volume written by 18. It stops with `database files are incompatible with server` and leaves the
data as it was. If you don't need the old data, delete the volume. Otherwise move it once with the steps below, from the
`scripts` folder. They move the `loans` database and keep the old files. If a command fails, stop there.

### Docker

1. Stop everything, copy the old volume to `postgres-18` and dump the database from the copy:

   ```bash
   docker compose -f ../docker/docker-compose.yml -f ../docker/docker-compose-applications.yml down
   docker run --rm -v docker_postgres:/old:ro -v postgres-18:/data/postgres postgres:18.7-alpine cp -a /old/. /data/postgres/
   docker run --rm -v postgres-18:/data/postgres postgres:18.7-alpine sh -c 'gosu postgres pg_ctl -D /data/postgres -w start >&2 && pg_dump -U root -Fc loans && gosu postgres pg_ctl -D /data/postgres stop >&2' > loans-18.dump
   ```

2. Only if the dump succeeded, replace the original volume with an empty one and restore into 19:

   ```bash
   docker volume rm docker_postgres
   docker compose -f ../docker/docker-compose.yml up -d postgres
   until docker exec postgres pg_isready -h localhost; do sleep 1; done
   docker exec -i postgres pg_restore -h localhost -U root -d loans --single-transaction < loans-18.dump
   ```

3. Run `./start.sh`. Once you have checked the data, `docker volume rm postgres-18` removes the old copy.

### Kubernetes

1. Set the values for your setup. For the plain manifests or Argo CD:

   ```bash
   CLAIM=postgres-pv-claim IMAGE=postgres:18.7-alpine DIR=postgres WORKLOAD=deployment/postgres
   ```

   For Helm:

   ```bash
   CLAIM=postgres-data-postgres-0 IMAGE=postgres:18.7 DIR=pg WORKLOAD=statefulset/postgres
   ```

2. Stop everything (this keeps the volume) and start a temporary pod on it:

   ```bash
   ./stop-k8s.sh
   kubectl apply -n loans -f - <<YAML
   apiVersion: v1
   kind: Pod
   metadata:
     name: postgres-18
   spec:
     containers:
       - name: postgres
         image: $IMAGE
         command: ["sleep", "infinity"]
         volumeMounts:
           - name: data
             mountPath: /data
     volumes:
       - name: data
         persistentVolumeClaim:
           claimName: $CLAIM
   YAML
   kubectl wait -n loans --for=condition=Ready pod/postgres-18 --timeout=5m
   ```

3. Dump the database and stop 18:

   ```bash
   kubectl exec -n loans postgres-18 -- sh -c "gosu postgres pg_ctl -D /data/$DIR -w start >&2 && pg_dump -U root -Fc loans && gosu postgres pg_ctl -D /data/$DIR stop >&2" > loans-18.dump
   ```

4. Only if the dump succeeded, set the old files aside and remove the pod:

   ```bash
   kubectl exec -n loans postgres-18 -- mv -T /data/$DIR /data/$DIR-18
   kubectl delete pod -n loans postgres-18
   ```

5. Start only PostgreSQL 19. For the plain manifests or Argo CD:

   ```bash
   kubectl apply -f ../k8s/infra/postgres.yaml
   ```

   For Helm, run the `helm upgrade --install postgres` line from `start-helm.sh`.

6. Restore, then run the start script of your setup:

   ```bash
   until kubectl exec -n loans $WORKLOAD -- pg_isready -h localhost; do sleep 1; done
   kubectl exec -i -n loans $WORKLOAD -- pg_restore -h localhost -U root -d loans --single-transaction < loans-18.dump
   ```

The old files stay on the volume, in `postgres-18` or `pg-18` next to the new data directory, until you delete them.

## pgAdmin

* Username: admin@admin.com
* Password: admin

### Add new server connection

- url: postgres
- username: root
- password: root

## Vault

* Method: Token
* Token: super-secret-token

## RabbitMQ

* Username: guest
* Password: guest

## Grafana

* Username: admin
* Password: admin