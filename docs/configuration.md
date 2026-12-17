# Configuration

Configuration example with all available options:

```hcl
module "masthead_agent" {
  source  = "masthead-data/masthead-agent/google"
  version = ">=0.4.3"

  # Choose ONE mode:

  # PROJECT MODE: Set project_id only
  project_id = var.project_id

  # ORGANIZATION MODE: Set deployment_project_id + folders and/or projects
  deployment_project_id = var.deployment_project_id
  monitored_folder_ids  = ["folders/123456789"]  # Optional: monitor folders
  monitored_project_ids = ["project-1", "project-2"]  # Optional: monitor specific projects
  organization_id       = "123456789"  # Required when using folders

  # Module configuration
  enable_modules = {
    bigquery      = true
    dataform      = true
    dataplex      = true
    analytics_hub = true
  }

  # Optional features
  enable_apis                  = true
  enable_privatelogviewer_role = true  # For retrospective log export
  enable_datascan_editing      = false # Dataplex DataScan editing permissions
  create_organization_custom_roles          = true  # Create the organization level custom roles (relevant only for monitored folders). Set to false if the organization level custom IAM roles are managed outside of this module.

  # PII redaction (optional) — provide a UDF to enable SMT on the BigQuery topic
  # See ## PII Redaction below for a ready-to-use email redaction example
  pii_redaction = {
    custom_code = <<-JAVASCRIPT
      function redactPii(message, metadata) { ... }
    JAVASCRIPT
  }

  # Labels for governance and cost management
  labels = {
    environment = "production"
    team        = "data"
    cost_center = "engineering"
    monitoring  = "masthead"
  }
}
```

## PII Redaction

The BigQuery module supports opt-in PII redaction via a [Pub/Sub message transform (SMT)](https://docs.cloud.google.com/pubsub/docs/smts/smts-overview). A JavaScript UDF runs on the Masthead subscription (`logs_subscription`) when messages are delivered, so Masthead receives only redacted messages.

The SMT is disabled by default. It is enabled only when `pii_redaction.custom_code` is set.

### PII redaction starter template

The following UDF redacts PII patterns from BigQuery audit log SQL query fields. Copy and customise as needed.

```hcl
pii_redaction = {
  custom_code = <<-JAVASCRIPT
    function redactPii(message, metadata) {
      try {
        var data = JSON.parse(message.data);

        function safeGet(obj, keys) {
          var current = obj;
          for (var i = 0; i < keys.length; i++) {
            if (current == null || typeof current !== "object") return null;
            current = current[keys[i]];
          }
          return current != null ? current : null;
        }

        function maskText(text) {
          if (!text) return text;
          text = text.replace(/[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}/g, "[EMAIL_ADDRESS]");

          // Add more regex patterns for other PII types as needed

          return text;
        }

        function maskFields(config) {
          if (config == null) return;
          if (typeof config.query === "string") config.query = maskText(config.query);
        }

        maskFields(safeGet(data, ["protoPayload", "metadata", "jobChange", "job", "jobConfig", "queryConfig"]));
        maskFields(safeGet(data, ["protoPayload", "metadata", "jobInsertion", "job", "jobConfig", "queryConfig"]));

        message.data = JSON.stringify(data);
        return message;
      } catch (e) {
        // Fail closed: rethrow so Pub/Sub redelivers the message instead of sending it unredacted
        throw e;
      }
    }
  JAVASCRIPT
}
```

### Behaviour details

- Disabled by default. The SMT is enabled only when `custom_code` is provided.
- The UDF must export a function named `redactPii(message, metadata)` matching the [Pub/Sub SMT UDF signature](https://docs.cloud.google.com/pubsub/docs/smts/udfs-overview).
- The transform runs on the **subscription** (`logs_subscription`), so log publishing to the topic is never blocked by UDF errors. Unredacted logs are stored in the topic's subscription backlog in your deployment project; Masthead receives only the transformed messages.
- When the UDF throws an error, Pub/Sub doesn't deliver the message to Masthead and retries it until the UDF succeeds. Retries always run the UDF on the original message, never on a previously transformed one. Let errors propagate (as the template does) rather than returning the original message, which would send unredacted data to Masthead.
- The subscription keeps undelivered messages for **7 days**. If the UDF still fails after that, the messages expire and those logs are permanently lost to Masthead.
- To catch failures, alert on the subscription's `subscription/oldest_unacked_message_age` metric, or on `subscription/message_transform_latencies` with a non-OK `status`.
- To test a new version of the UDF, create a second subscription on the same topic with the new code, pull from it, and check the output before updating `pii_redaction.custom_code`. Delete the test subscription afterwards, since it receives a copy of every message.
- Only applies to the BigQuery module. Other modules (Dataform, Dataplex) are unaffected.

### Externally managed organization level custom IAM roles

Monitoring folders scope requires organization level custom roles. To apply such terraform configuration your Terraform pipeline must have `iam.roles.create` permission on the organization scope. If this is not the case, you can set `create_organization_custom_roles = false` to skip roles creation and the service account binding. In this case you are responsible for creating the identical roles at the organization level and granting them to the Masthead service account at folders scope.

```hcl
module "masthead_agent" {
  source  = "masthead-data/masthead-agent/google"
  version = ">=0.4.3"

  monitored_folder_ids  = ["folders/111111111"]
  deployment_project_id = "project-3"

  create_organization_custom_roles = false  # org admin manages the custom roles separate from this module
}
```

Create roles and bind service accounts (example using gcloud):

```bash
gcloud iam roles create mastheadCustomRole \
  --organization=<ORG_ID> \
  --title="Masthead Custom Role" \
  --description="Custom role required by the Masthead Data agent" \
  --permissions=bigquery.datasets.listSharedDatasetUsage,analyticshub.listings.viewSubscriptions

# Run per each monitored folder
gcloud resource-manager folders add-iam-policy-binding <FOLDER_ID> \
  --member=serviceAccount:<MASTHEAD_SA> \
  --role=organizations/<ORG_ID>/roles/mastheadCustomRole
```

Or, equivalently, as a standalone Terraform configuration:

```hcl
variable "organization_id" {
  type        = string
  description = "GCP organization ID (numeric, no organizations/ prefix)."
}

variable "folder_ids" {
  type        = list(string)
  description = "Folders where the Masthead service account should receive the custom role. Each entry can be 'folders/123456789' or just the numeric ID."
}

variable "masthead_sa" {
  type        = string
  description = "Email of the Masthead service account that the custom role is granted to."
  default     = "masthead-data@masthead-prod.iam.gserviceaccount.com"
}

variable "custom_role_id" {
  type        = string
  description = "Role ID for the combined Masthead custom role at the org level."
  default     = "mastheadCustomRole"
}

resource "google_organization_iam_custom_role" "masthead" {
  org_id      = var.organization_id
  role_id     = var.custom_role_id
  title       = "Masthead Custom Role"
  description = "Permissions required by the Masthead agent (BigQuery shared dataset usage + Analytics Hub subscription viewing)"
  permissions = [
    "bigquery.datasets.listSharedDatasetUsage",
    "analyticshub.listings.viewSubscriptions",
  ]
}

resource "google_folder_iam_member" "masthead_custom_role" {
  for_each = toset(var.folder_ids)

  folder = each.value
  role   = google_organization_iam_custom_role.masthead.id
  member = "serviceAccount:${var.masthead_sa}"
}
```

Example `terraform.tfvars`:

```hcl
organization_id = "123456789"
folder_ids = [
  "folders/111111111",
  "folders/222222222",
]
```
