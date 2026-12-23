# Loans infrastructure

Docker Compose, Kubernetes, Pulumi and Argo CD setups for the [loans](https://github.com/osber1/loans) services.

## Links

| Docker                                                           | Kubernetes                                                               |
|------------------------------------------------------------------|--------------------------------------------------------------------------|
| [Client website](http://localhost:8080/app/)                     | [Client website](http://back-office.osber.io/app/)                       |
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
| [Keycloak](http://localhost:8180)                                | [Keycloak](http://keycloak.osber.io)                                     |
|                                                                  | [Argo CD](http://argocd.osber.io)                                        |

## Logins

| UI       | Login                                                                                       |
|----------|---------------------------------------------------------------------------------------------|
| pgAdmin  | `admin@admin.com` / `admin`                                                                 |
| Vault    | Token `super-secret-token`                                                                  |
| RabbitMQ | `guest` / `guest`                                                                           |
| Grafana  | `admin` / `admin`; no login with the plain manifests or Argo CD                             |
| Keycloak | `admin` / `admin`                                                                           |
| Argo CD  | `admin`, and the password `start-argocd.sh` prints                                          |

To see the database in pgAdmin, add a server with the host `postgres`, username `root` and password `root`.

The loans services have their own users in Keycloak's `loans` realm: `admin` / `admin`, and `guest` / `guest` without any
rights. A client gets a login when they activate their account. Users can't change their name or email in Keycloak.
After 5 wrong passwords in a row a login is locked for a minute, and longer after more, but the login page doesn't say so.

The realm comes from `shared/keycloak/loans-realm.json`, which is read only when the realm doesn't exist yet. To start over
with that file, which **deletes the client logins**, run this from the `scripts` folder:

* Docker:

  ```shell
  docker stop keycloak
  docker exec postgres psql -U root -d loans -c 'DROP SCHEMA keycloak CASCADE'
  ./start-infra.sh
  ```

* Kubernetes (with Argo CD, leave out the first line):

  ```shell
  kubectl apply -k ../shared
  kubectl exec -n loans service/postgres -- psql -U root -d loans -c 'DROP SCHEMA keycloak CASCADE'
  kubectl rollout restart -n loans deployment/keycloak
  ```

## Startup

Run the scripts from the `scripts` folder.

### Docker

* `./start.sh` starts everything.
* `./start-infra.sh` starts only the infrastructure.
* `./stop.sh` stops everything and removes the service images.

### Kubernetes

The scripts install into the local cluster `kubectl` points at, such as Rancher Desktop or minikube. Start it first, with about
12 GB of memory. It needs a default ingress class: Rancher Desktop has one, and on minikube run `minikube addons enable ingress`.

| Script              | Installs                                         | Also needs         |
|---------------------|--------------------------------------------------|--------------------|
| `./start-k8s.sh`    | The plain manifests, with Istio                  | `helm`, `istioctl` |
| `./start-argocd.sh` | Argo CD, which installs the manifests from GitHub | `helm`             |
| `./start-pulumi.sh` | The Helm charts, with Pulumi                     | `pulumi`, Java 25  |

* Only `./start-k8s.sh` uses Istio. The other two turn its proxies off for the `loans` namespace.
* After changing `pulumi` or `helm`, run `PULUMI_CONFIG_PASSPHRASE= pulumi preview --stack local` in the `pulumi` folder to see what
  would change, and `./start-pulumi.sh` to apply it.
* The Pulumi setup can't run next to the other two, so run `./stop-k8s.sh` before switching.
* `./stop-k8s.sh` keeps the PostgreSQL and (except with Pulumi) pgAdmin data. Add `--delete-data` to delete it too.
  Istio stays installed.
* The scripts ask for your password when the `osber.io` names in `/etc/hosts` need updating. If they pick the wrong address,
  set `INGRESS_IP`.
* Service images that already exist locally are used as they are. Run `docker pull` to get newer ones. Docker Hub has only
  amd64 images; on Apple silicon, build them with `./gradlew bootBuildImage` in the `loans` repository.

## Dashboard and alerts

**Loans overview** in Grafana's Services folder shows the business numbers, response and query times, and the latest warnings
and errors.

Grafana sends these alerts to Mailpit, and another email when the problem is over:

| Alert          | When                                                       |
|----------------|------------------------------------------------------------|
| Service down   | A service hasn't answered Prometheus for a minute          |
| Emails failing | An attempt to send an email failed in the last 5 minutes   |
| Emails stuck   | Emails have been waiting for RabbitMQ for 5 minutes        |
| Server errors  | A service answered 3 requests with a 5xx within 5 minutes  |

## Logs

In every setup the Collector also reads the container logs and sends them to Loki. To see them, open Explore in Grafana and
pick Loki. `{service_name="back-office"}` shows one service's lines, and `{service_name=~".+"} | trace_id="<trace ID>"` those
of every service in one trace. Logs are kept for 72 hours, or until the Loki container or pod is replaced.

Open a log line and click **View trace** to see the request it belongs to. Lines logged outside a request have no such button.

* In Docker only the three services are collected, on Kubernetes every container except the Collector.
* Services started from the IDE log only to their `logs` folder.

## Tracing

In every setup the services send traces to an OpenTelemetry Collector, which stores them in Tempo. To see them, open Explore
in Grafana and pick Tempo. A new trace takes about 30 seconds to show up in the search. Traces are kept for 72 hours, or until
the Tempo container or pod is replaced.

**Related logs** on a trace or on one of its steps shows what every service logged for the whole request.

* Only incoming HTTP requests start a trace, so scheduled tasks don't. `/actuator` requests, such as health checks and metric
  scrapes, aren't traced or counted in the HTTP request metrics.
* Database queries are the spans named `query`. Their SQL is in the `jdbc.query[0]` attribute, without the values.
* RabbitMQ traffic isn't HTTP, so only the applications report spans for it.
* With Istio (`./start-k8s.sh`) a trace also has the proxies' spans, listed as `back-office.loans` and so on, and
  `istioctl dashboard kiali` shows the traces of each service.
* The Collector drops the proxies' spans of actuator requests and Vault calls, and hides the activation token.
