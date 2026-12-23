# CLAUDE.md

See [README.md](README.md) for the scripts, addresses and logins. The services are in
[osber1/loans](https://github.com/osber1/loans).

## Layout

| Folder                      | Used by                                                                 |
|-----------------------------|-------------------------------------------------------------------------|
| `docker`                    | Docker Compose. `docker/vault` also seeds Kubernetes                    |
| `k8s/infra`, `k8s/services` | The plain manifests and Argo CD                                         |
| `k8s/istio`                 | Istio's add-ons and tracing, only with the plain manifests              |
| `pulumi`                    | The Pulumi program, in Java, which installs the Helm charts             |
| `helm`                      | Values and local charts for Pulumi, and the values for Argo CD itself   |
| `shared`                    | Grafana, RabbitMQ and Keycloak settings, every setup                    |
| `argo-cd-applications`      | Argo CD applications, which install from `main` on GitHub               |

## Gotchas

* Docker, the plain manifests and Helm each have their own copy of the settings. Change an image version, the
  Collector, Loki or Tempo config or an environment variable in all three.
* A new dashboard goes in `shared/grafana/dashboards` and in `shared/kustomization.yaml`. All dashboards share one ConfigMap,
  and `kubectl apply` fails when it gets over 256 KB, so a large one needs its own.
* Keycloak reads `shared/keycloak/loans-realm.json` only when the realm doesn't exist, so start over to test a change (see
  the README).
* A running Argo CD setup applies a change as soon as it is merged to `main`, and undoes manual changes in the cluster.
* Argo CD can't test a branch. Test the manifests with `start-k8s.sh` first.
* A new host name goes in the ingress, `scripts/hosts_populator.sh` and the README.
* `k8s/istio/install` is input for `istioctl`, so it must stay out of the folder that `kubectl apply -f k8s/istio` reads.
* `helm/redis-commander` and Istio's `grafana`, `kiali` and `prometheus` files are copied from their projects. Keep
  changes there small.

## Testing a change

There is no CI. Start each setup you changed, then run the acceptance test from the `loans` repository:

```shell
./gradlew :acceptance-tests:acceptanceTest \
  -Pacceptance.baseUri=http://back-office.osber.io -Pacceptance.mailpitUri=http://mailpit.osber.io \
  -Pacceptance.keycloakUri=http://keycloak.osber.io
```

For Docker, leave out the `-P` options. The scripts refuse to run against a cluster that doesn't look local; don't work
around that.

After the acceptance test, check the traces with `scripts/check_traces.sh <tempo-url>`, which needs `jq` and takes about a
minute. For Docker the URL is `http://localhost:3200`. On Kubernetes, use the same one while
`kubectl port-forward -n loans service/tempo 3200` runs.

## Conventions

* Scripts that touch the cluster start with `source .../_cluster.sh`, and must work on macOS and Linux.
* Comment only the reason for something that isn't obvious. Don't restate the config.
* Keep PR descriptions to a few lines. PRs are merged with a merge commit.
