# VPC Service Controls

If the monitored projects are inside a VPC Service Controls perimeter, Masthead's requests to BigQuery, Cloud Logging, Pub/Sub, Dataform, Dataplex, and Analytics Hub are blocked with `Request is prohibited by organization's policy` until the perimeter allows them.

The module doesn't change your perimeter. Instead, the `vpc_service_controls_config` output describes the rules Masthead needs:

- **Ingress**: Masthead service accounts, calling from Masthead's projects (`431544431936` for US, `136172083896` for UK), can use read-only BigQuery, Logging, and Pub/Sub methods, plus Dataform, Dataplex, and Analytics Hub on all resources in the perimeter.
- **Egress**: the Masthead BigQuery service account can create BigQuery jobs (`bigquery.jobs.create`) in Masthead's projects, so Masthead can run queries in its own projects that read metadata from yours.

The output lists only the service accounts you set in `masthead_service_accounts`, so a `null` entry for a disabled feature is left out.

## Apply the rules with Terraform

The `google_access_context_manager_service_perimeter_ingress_policy` and `google_access_context_manager_service_perimeter_egress_policy` resources add the rules to an existing perimeter without managing the rest of it:

```hcl
locals {
  masthead_vpc_sc = module.masthead_agent.vpc_service_controls_config
  perimeter       = "accessPolicies/POLICY_ID/servicePerimeters/PERIMETER_NAME"
}

resource "google_access_context_manager_service_perimeter_ingress_policy" "masthead" {
  perimeter = local.perimeter

  ingress_from {
    identities = local.masthead_vpc_sc.ingress_policies.identities
    dynamic "sources" {
      for_each = local.masthead_vpc_sc.ingress_policies.source_projects
      content {
        resource = "projects/${sources.value}"
      }
    }
  }

  ingress_to {
    resources = local.masthead_vpc_sc.ingress_policies.target_resources
    dynamic "operations" {
      for_each = local.masthead_vpc_sc.ingress_policies.operations
      content {
        service_name = operations.value.service_name
        dynamic "method_selectors" {
          for_each = try(operations.value.methods, [])
          content {
            method = method_selectors.value
          }
        }
        dynamic "method_selectors" {
          for_each = try(operations.value.permissions, [])
          content {
            permission = method_selectors.value
          }
        }
      }
    }
  }
}

resource "google_access_context_manager_service_perimeter_egress_policy" "masthead" {
  perimeter = local.perimeter

  egress_from {
    identities = local.masthead_vpc_sc.egress_policies.identities
  }

  egress_to {
    resources = [for p in local.masthead_vpc_sc.egress_policies.target_projects : "projects/${p}"]
    dynamic "operations" {
      for_each = local.masthead_vpc_sc.egress_policies.operations
      content {
        service_name = operations.value.service_name
        dynamic "method_selectors" {
          for_each = operations.value.permissions
          content {
            permission = method_selectors.value
          }
        }
      }
    }
  }
}
```

If the same perimeter is also managed by a `google_access_context_manager_service_perimeter` resource with inline `ingress_policies` or `egress_policies`, the two fight over the rules. Either move the Masthead rules into that resource or add `lifecycle { ignore_changes = [status[0].ingress_policies, status[0].egress_policies] }` to it.

To test the rules before enforcing them, add them to the perimeter's dry-run configuration (`spec`) first and check the dry-run violations in Cloud Logging.

## Apply the rules manually

Print the output and copy the values into your perimeter's ingress and egress rules in the Google Cloud console or a YAML policy file for `gcloud access-context-manager perimeters update`:

```bash
terraform output -json vpc_service_controls_config
```

In the rules, prefix source and target project numbers with `projects/`. BigQuery operations need both the listed methods and the listed permissions as method selectors.

Setting the rules requires `accesscontextmanager.servicePerimeters.update`, for example through `roles/accesscontextmanager.policyEditor` on the access policy.

## References

- [Ingress and egress rules](https://cloud.google.com/vpc-service-controls/docs/ingress-egress-rules)
- [Supported method restrictions](https://cloud.google.com/vpc-service-controls/docs/supported-method-restrictions)
