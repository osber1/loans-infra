# Loans Project Config Files

In this folder lays all configuration files and Argo CD setup. Other part of the project can be found [here](https://github.com/osber1/loans).

## Links

| Docker                                                           | Kubernetes                                                               |
|------------------------------------------------------------------|--------------------------------------------------------------------------|
| [Back-office Actuator](http://localhost:8080/actuator)           | [Back-office Actuator](http://back-office.osber.io/actuator)             |
| [Risk Checker Actuator](http://localhost:8081/actuator)          | [Risk Checker Actuator](http://risk.osber.io/actuator)                   |
| [Notifications Service Actuator](http://localhost:8082/actuator) | [Notifications Service Actuator](http://notifications.osber.io/actuator) |
| [RabbitMQ](http://localhost:15672)                               | [RabbitMQ](http://rabbitmq.osber.io)                                     |
| [Mailhog](http://localhost:8025)                                 | [Mailhog](http://mailhog.osber.io)                                       |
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
* `./stop-k8s.sh` keeps the PostgreSQL and Elasticsearch data. Add `--delete-data` to delete it too. Istio stays installed.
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