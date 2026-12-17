# VPC Service Controls

If the monitored projects are inside a VPC Service Controls perimeter, Masthead's requests to BigQuery, Cloud Logging, Pub/Sub, Dataform, Dataplex, and Analytics Hub are blocked with `Request is prohibited by organization's policy` until you add ingress and egress rules for Masthead to the perimeter.

The rules allow:

- **Ingress**: Masthead service accounts, calling from Masthead's projects (`431544431936` for US, `136172083896` for UK), can use read-only BigQuery, Logging, and Pub/Sub methods, plus Dataform, Dataplex, and Analytics Hub on resources in the perimeter.
- **Egress**: the Masthead BigQuery service account can create BigQuery jobs (`bigquery.jobs.create`) in Masthead's projects.

The module doesn't change your perimeter. It outputs the rules in the VPC Service Controls API format (`ingressPolicies` and `egressPolicies`), so you can append them to your perimeter with the tooling you already use.

## Print the rules

In the configuration that calls the module, run (replace `masthead_agent` with your module name):

```bash
echo 'module.masthead_agent.vpc_service_controls_yaml' | terraform console | sed '1d;$d'
```

`terraform console` evaluates the output without `terraform apply` and without access to Google Cloud. The rules include only the service accounts set in `masthead_service_accounts`, so a `null` entry for a disabled feature is left out.

To see the rules for the default service accounts before you add the module to your configuration:

```bash
mkdir masthead-vpc-sc && cd masthead-vpc-sc
printf 'module "masthead_agent" {\n  source     = "masthead-data/masthead-agent/google"\n  project_id = "any"\n}\n' > main.tf
terraform init -backend=false
echo 'module.masthead_agent.vpc_service_controls_yaml' | terraform console | sed '1d;$d'
```

The same rules are available as a Terraform object in the `vpc_service_controls_config` output.

## Add the rules to your perimeter

Append the printed ingress and egress policies to the perimeter's existing ones. To test them first, add them to the perimeter's dry-run configuration and check the dry-run violations in Cloud Logging before enforcing them.

`gcloud access-context-manager perimeters update` with `--set-ingress-policies` or `--set-egress-policies` replaces all the perimeter's existing rules of that kind, so merge the Masthead rules into your current list before using it.

Updating a perimeter requires `accesscontextmanager.servicePerimeters.update`, for example through `roles/accesscontextmanager.policyEditor` on the access policy.

## References

- [Ingress and egress rules](https://cloud.google.com/vpc-service-controls/docs/ingress-egress-rules)
- [Supported method restrictions](https://cloud.google.com/vpc-service-controls/docs/supported-method-restrictions)
