# Retrospective logs export

Masthead can show observability insights within a few hours of integration by analyzing the last 30 days of BigQuery audit logs.

By default (`enable_privatelogviewer_role = true`), the module grants Masthead the [Private Logs Viewer](https://cloud.google.com/iam/docs/roles-permissions/logging#logging.privateLogViewer) role, and Masthead reads these logs automatically. If you set `enable_privatelogviewer_role = false`, export the logs to Masthead yourself as described below.

## Export the logs

Masthead grants your account `Storage Object Creator` on Masthead's Cloud Storage bucket for the exported logs. The account that runs the export also needs these roles in your project:

- [Logging Admin](https://cloud.google.com/iam/docs/roles-permissions/logging#logging.admin): `roles/logging.admin`
- [Logs Configuration Writer](https://cloud.google.com/iam/docs/roles-permissions/logging#logging.configWriter): `roles/logging.configWriter`

Replace `PROJECT_ID` with your project ID and `YYYY-MM-DD` with the export start date (30 days ago), then start the export:

```bash
gcloud logging copy _Default storage.googleapis.com/masthead_retro_logs_PROJECT_ID \
  --location=global \
  --log-filter='protoPayload.methodName="google.cloud.bigquery.storage.v1.BigQueryWrite.AppendRows" OR protoPayload.methodName="google.cloud.bigquery.v2.JobService.InsertJob" OR protoPayload.methodName="google.cloud.bigquery.v2.TableService.InsertTable" OR protoPayload.methodName="google.cloud.bigquery.v2.JobService.Query" resource.type="bigquery_table" OR resource.type="bigquery_dataset" OR resource.type="bigquery_project" timestamp > "YYYY-MM-DDT00:00:00.0Z"' \
  --quiet
```

The command prints an operation ID. Check its progress with:

```bash
gcloud logging operations describe OPERATION_ID \
  --location=global --project=PROJECT_ID
```

When the operation finishes, tell the Masthead team. Masthead then uses the exported logs to generate compute and cost insights.

## References

- [Copy log entries](https://cloud.google.com/logging/docs/routing/copy-logs)
