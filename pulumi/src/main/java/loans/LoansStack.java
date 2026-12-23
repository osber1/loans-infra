package loans;

import com.pulumi.Pulumi;
import com.pulumi.asset.FileAsset;
import com.pulumi.command.local.Command;
import com.pulumi.command.local.CommandArgs;
import com.pulumi.kubernetes.helm.v3.Release;
import com.pulumi.kubernetes.helm.v3.ReleaseArgs;
import com.pulumi.kubernetes.helm.v3.inputs.RepositoryOptsArgs;
import com.pulumi.kubernetes.helm.v4.Chart;
import com.pulumi.kubernetes.helm.v4.ChartArgs;
import com.pulumi.kubernetes.kustomize.v2.Directory;
import com.pulumi.kubernetes.kustomize.v2.DirectoryArgs;
import com.pulumi.resources.ComponentResourceOptions;
import com.pulumi.resources.CustomResourceOptions;
import com.pulumi.resources.Resource;

public class LoansStack {

    private static final String GRAFANA = "https://grafana-community.github.io/helm-charts";
    private static final String GROUNDHOG = "https://groundhog2k.github.io/helm-charts";

    public static void main(String[] args) {
        Pulumi.run(_ -> deploy());
    }

    private static void deploy() {
        var settings = new Directory("settings", DirectoryArgs.builder().directory("../shared").build());

        var postgres = chart("postgres", "postgres", GROUNDHOG, "1.6.10");
        var vault = chart("vault", "vault", "https://helm.releases.hashicorp.com", "0.35.0");
        var secrets = new Command("vault-secrets",
            CommandArgs.builder().dir("../scripts").create("./seed_vault.sh vault.osber.io").build(),
            after(vault));

        Resource[] neededByServices = {
            secrets,
            chart("rabbitmq", "rabbitmq", GROUNDHOG, "2.3.11", settings),
            chart("redis", "redis", GROUNDHOG, "2.5.6"),
            new Chart("mailpit", ownChart("mailpit").build()),
            new Chart("keycloak", ownChart("keycloak").build(), ComponentResourceOptions.builder().dependsOn(settings, postgres).build()),
            chart("otel-collector", "opentelemetry-collector", "https://open-telemetry.github.io/opentelemetry-helm-charts", "0.185.0")};

        chart("grafana", "grafana", GRAFANA, "15.5.2", settings);
        chart("loki", "loki", GRAFANA, "22.6.0");
        chart("tempo", "tempo", GRAFANA, "3.2.2");
        chart("prometheus", "prometheus", "https://prometheus-community.github.io/helm-charts", "31.3.1");
        chart("pgadmin", "pgadmin4", "https://helm.runix.net", "1.72.0");
        new Chart("redis-commander", ownChart("redis-commander").valueYamlFiles(values("redis-commander")).build());

        service("back-office", neededByServices);
        service("risk-checker", neededByServices);
        service("notification-service", neededByServices);
    }

    private static Release chart(String name, String chart, String repository, String version, Resource... needed) {
        return new Release(name, ReleaseArgs.builder()
            .name(name)
            .namespace("loans")
            .chart(chart)
            .version(version)
            .repositoryOpts(RepositoryOptsArgs.builder().repo(repository).build())
            .valueYamlFiles(values(name))
            .build(), after(needed));
    }

    // Unlike a Release, a Chart also notices changed templates
    private static ChartArgs.Builder ownChart(String chart) {
        return ChartArgs.builder().namespace("loans").chart("../helm/" + chart);
    }

    private static void service(String name, Resource... needed) {
        new Chart(name, ownChart("spring-boot").valueYamlFiles(values(name)).build(),
            ComponentResourceOptions.builder().dependsOn(needed).build());
    }

    private static FileAsset values(String name) {
        return new FileAsset("../helm/" + name + "-values.yml");
    }

    private static CustomResourceOptions after(Resource... needed) {
        return CustomResourceOptions.builder().dependsOn(needed).build();
    }

}
