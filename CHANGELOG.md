<!-- markdownlint-disable MD024 -->
# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- **Docs**: Workload Identity Federation guide covers the Cloud Resource Manager API in the job project, which Masthead needs to check its Dataplex permissions, and explains why editing data scans needs read access to the scanned tables

## [0.5.0] - 2026-12-20

### Added

- **Docs**: Customer-owned service account setup with Workload Identity Federation (`docs/workload-identity-federation.md`) for organizations that don't allow external identities in IAM policies
- **Example**: `examples/workload-identity-federation` module with the service account, workload identity pool and provider from the Workload Identity Federation guide, usable as `masthead-data/masthead-agent/google//examples/workload-identity-federation`
- **Docs**: Retrospective logs export guide (`docs/retrospective-logs.md`) for `enable_privatelogviewer_role = false`, moved from the Masthead docs site
- **Outputs**: `vpc_service_controls_yaml` with the VPC Service Controls rules as YAML in the API format (`ingressPolicies`, `egressPolicies`)
- **Docs**: VPC Service Controls guide (`docs/vpc-service-controls.md`) showing how to print the rules with `terraform console`
- **Docs**: Domain Restricted Sharing guide (`docs/domain-restricted-sharing.md`) with Masthead's Google Cloud customer ID and an example org policy override
- **Example**: `quality_sa` in `examples/workload-identity-federation` for data scans, with no roles; you grant it read access to your metrics dataset when you set up data scans

### Changed

- **Outputs**: `vpc_service_controls_config` skips a `masthead_service_accounts` entry that is `null`, so a disabled feature's service account can be omitted
- **Outputs**: `vpc_service_controls_config` egress policy also skips a `null` `bigquery_sa`, and `reference_documentation` points to the module's VPC Service Controls guide
- **PII redaction**: The message transform runs on the Masthead subscription instead of the topic, so a failing UDF no longer blocks log sinks from publishing. A UDF that throws an error makes Pub/Sub retry the message for up to 24 hours (the subscription retention). On upgrade, messages already in the subscription backlog were redacted on the topic and are redacted again on delivery, so make sure your UDF gives the same result when run twice

## [0.4.3] - 2026-08-14

### Added

- **BigQuery Log Sink**: Added `google.cloud.bigquery.v2.TableService.DeleteTable` and `google.cloud.bigquery.storage.v1.BigQueryRead.CreateReadSession` methods to the BigQuery log sink filter

### Changed

- **Combinatorial Resource Generation**: Replaced nested `flatten` loops and `split()` calls with `setproduct` map iteration and `toset()` deduplication across all modules

### Fixed

- **BigQuery Log Sink**: Corrected `google.cloud.bigquery.storage.v1.BigQueryRead.ReadRows` method in the BigQuery log sink filter (was incorrectly under `BigQueryWrite`)

## [0.4.2] - 2026-06-15

### Added

- **BigQuery Custom Role**: Added `bigquery.config.get` permission to the `mastheadBigQueryCustomRole` custom IAM role (both organization-level and project-level variants) to allow reading BigQuery project-level configuration settings
- **Dataplex IAM**: Restored `roles/dataplex.storageDataReader` to Dataplex service account permissions, gated by `enable_datascan_editing = true`, to allow editing datascans

### Fixed

- **Mixed folder + project deployments**: Project-level IAM bindings for projects listed in `monitored_project_ids` were silently skipped whenever any `monitored_folder_ids` were also set. The modules treated folder and project monitoring as mutually exclusive (`iam_target_projects = local.has_folders ? [] : var.monitored_project_ids`), so standalone projects outside the monitored folders lost their grants on apply — including Private Log Viewer (`roles/logging.privateLogViewer`) for the retro service account and BigQuery `metadataViewer`/`resourceViewer` (INFORMATION_SCHEMA timelines access). Project-level IAM is now always applied to the explicitly listed `monitored_project_ids`, independent of folder monitoring, across the `bigquery`, `analytics-hub`, `dataplex`, and `dataform` modules.

## [0.4.1] - 2026-05-11

### Added

- **VPC Service Controls**: Added `bigquery.datasets.listSharedDatasetUsage` to BigQuery ingress permissions and missing `dataform.googleapis.com` ingress operation in the VPC SC reference output

## [0.4.0] - 2026-05-07

### Added

- **`create_organization_custom_roles` variable** (default `true`): in **folder mode**, allows opting out of org-level custom IAM role management. Default behaviour is unchanged. See README → "Externally managed custom IAM roles" for the manual setup runbook.

### Fixed

- **BigQuery Log Sink**: Added missing `google.cloud.bigquery.v2.JobService.GetQueryResults` method to the BigQuery log sink filter

## [0.3.1] - 2026-04-07

### Added

- **PII Redaction via Pub/Sub SMT**: Added opt-in `pii_redaction` variable to the BigQuery module. When enabled, a JavaScript UDF runs as a Pub/Sub message transform on the BigQuery topic and redacts email addresses from SQL query fields (`jobInsertRequest`, `jobUpdateRequest`, `jobQueryResponse`) in BigQuery audit log entries before messages are stored in the subscription backlog. A `custom_code` field allows supplying a fully custom UDF instead of the built-in email-redaction logic.

### Changed

- Bumped minimum Google provider version from `6.13.0` to `6.39.0` to support `message_transforms` on `google_pubsub_topic` (added in provider 6.39.0)

### Removed

- **Dataplex IAM**: Removed `roles/dataplex.storageDataReader` role from Dataplex service account permissions

## [0.3.0] - 2026-02-10

### Added

- Folder-level log sink support for monitoring all projects under a GCP folder
- Support for monitoring folders + projects simultaneously
- BigQuery Folder Viewer: Added `roles/resourcemanager.folderViewer` role for BigQuery service account on monitored folders to enable folder resource discovery

### Changed

- `project_id` is now optional and used only for project mode
- All service modules (BigQuery, Dataform, Dataplex) refactored to use a PubSub topic shared across the organization
- IAM bindings now support both folder-level and project-level assignments
- Output Structure: `logging_sink_id` and `logging_sink_writer_identity` now return different formats based on mode

### Breaking Changes

⚠️ **Backward Compatible for Project Mode**: Existing single-project configurations continue to work without changes.

For users migrating to folder mode, see [MIGRATION_0.3.0.md](./MIGRATION_0.3.0.md) for detailed upgrade instructions.

## [0.2.10] - 2026-01-12

### Changed

- **Dataplex IAM Role Update**: Changed from `roles/dataplex.catalogViewer` to `roles/dataplex.dataProductsViewer` to apply the minimum required permissions.

## [0.2.9] - 2025-12-12

### Added

- **Masthead BigQuery Custom Role**: Added custom IAM role `Masthead BigQuery Custom Role` with permission `bigquery.datasets.listSharedDatasetUsage`
- **Dataplex Catalog Viewer**: Added `roles/dataplex.catalogViewer` role to Dataplex service account

### Changed

- Renamed Analytics Hub custom role to `mastheadAnalyticsHubCustomRole` for clarity

## [0.2.8] - 2025-10-27

### Added

- **Dataplex Configuration Flag**: Added `enable_datascan_editing` variable to control DataScan creation/editing permissions
  - When `false` (default): Grants read-only access with `roles/dataplex.dataScanDataViewer`
  - When `true`: Grants full DataScan management with `roles/dataplex.dataScanEditor`, `roles/bigquery.jobUser` and `roles/dataplex.storageDataReader`

### Changed

- **Dataplex IAM**: Default permissions reduced to read-only `roles/dataplex.dataScanDataViewer` for improved security
- **Flexible Permissions**: DataScan editing capabilities now opt-in via `enable_datascan_editing` flag

## [0.2.7] - 2025-10-16

### Added

- **Enhanced BigQuery Monitoring**: Expanded logging sink filter to capture additional BigQuery operations:
  - `google.cloud.bigquery.storage.v1.BigQueryWrite.ReadRows` - BigQuery Storage API read operations
  - `google.cloud.bigquery.v2.TableDataService.List` - Listing the content of table in rows

## [0.2.6] - 2025-10-06

### Added

- **Analytics Hub Custom Role**: Added custom IAM role `analyticsHubSubscriptionViewer` with permission `analyticshub.listings.viewSubscriptions`

### Changed

- **Dataplex IAM**: Changed from `roles/dataplex.dataScanAdmin` to `roles/dataplex.dataScanEditor` for reduced permissions scope

### Removed

- **Dataplex IAM**: Removed `roles/dataplex.storageDataReader` role from Dataplex service account permissions

## [0.2.5] - 2025-08-26

### Removed

- **Custom IAM Role**: Removed custom role for Dataplex locations access

## [0.2.4] - 2025-07-23

### Added

- **Optional API Management**: Added `enable_apis` variable to control whether modules enable required Google Cloud APIs (enabled by default)

## [0.2.3] - 2025-07-12

### Added

- Added `roles/logging.privateLogViewer` role as optional for Masthead service account.

## [0.2.2] - 2025-07-11

### Removed

- Removed provider configuration to align with Terraform module best practices.

## [0.2.1] - 2025-07-01

### Removed

- Removed `roles/logging.privateLogViewer` permissions for Masthead service account.

## [0.2.0] - 2025-06-11

### Added

- **Conditional Module Deployment**: Added ability to enable/disable individual modules via `enable_modules` variable
- **Resource Labels**: Added `labels` variable to apply custom labels to all resources

### Fixed

- **Service Management**: Added `disable_on_destroy` and `disable_dependent_services` configuration for `google_project_service` resources

### Security

- **IAM Optimization**: Switched from `google_iam_member` to `google_pubsub_topic_iam_member` for more specific Pub/Sub permissions
- **Logging Sink Security**: Changed `unique_writer_identity` to `true` for better security isolation
- **IAM Security Enhancement**: Moved Masthead subscriber role from project level to specific subscription level for improved security isolation

### Migration Guide from 0.1.3

To upgrade from version 0.1.3 to the current version - update variable declaration:

**Before:**

```hcl
module "masthead_agent" {
  source  = "masthead-data/masthead-agent/google"
  project_id = "YOUR_PROJECT_ID"
}
```

**After:**

```hcl
module "masthead_agent" {
  source  = "masthead-data/masthead-agent/google"
  project_id = "YOUR_PROJECT_ID"

  # Optional: Enable only specific modules
  enable_modules = {
    bigquery      = true
    dataform      = true
    dataplex      = true
    analytics_hub = true
  }
}
```

## [0.1.3] - 2025-05-26

### Added

- Analytics Hub permissions

### Removed

- `project_number` variable is removed. Use `project_id` instead.

## [0.1.2] - 2025-04-10

## [0.1.1] - 2025-04-10

## [0.1.0] - 2025-03-31

### Added

- Basic BigQuery monitoring setup
- Dataform integration
- Dataplex monitoring

[Unreleased]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.5.0...HEAD
[0.5.0]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.4.3...v0.5.0
[0.4.3]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.4.2...v0.4.3
[0.4.2]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.4.1...v0.4.2
[0.4.1]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.3.1...v0.4.0
[0.3.1]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.2.10...v0.3.0
[0.2.10]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.2.9...v0.2.10
[0.2.9]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.2.8...v0.2.9
[0.2.8]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.2.7...v0.2.8
[0.2.7]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.2.6...v0.2.7
[0.2.6]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.2.5...v0.2.6
[0.2.5]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.2.4...v0.2.5
[0.2.4]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.2.3...v0.2.4
[0.2.3]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.2.2...v0.2.3
[0.2.2]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.2.1...v0.2.2
[0.2.1]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.1.3...v0.2.0
[0.1.3]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.1.2...v0.1.3
[0.1.2]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/masthead-data/terraform-google-masthead-agent/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/masthead-data/terraform-google-masthead-agent/releases/tag/v0.1.0
