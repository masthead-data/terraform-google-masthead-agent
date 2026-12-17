# Validation: Ensure correct mode is selected
locals {
  has_folders       = length(var.monitored_folder_ids) > 0
  project_mode      = var.project_id != null && var.deployment_project_id == null
  organization_mode = var.deployment_project_id != null && var.project_id == null

  # Determine which project hosts the Pub/Sub infrastructure
  # Using try() to handle linting when both values are null (validation will catch this at runtime)
  pubsub_project_id = try(coalesce(var.deployment_project_id, var.project_id), null)

  # Normalize folder IDs to include "folders/" prefix
  normalized_folder_ids = [
    for folder_id in var.monitored_folder_ids :
    can(regex("^folders/", folder_id)) ? folder_id : "folders/${folder_id}"
  ]

  # Extract numeric organization ID for IAM custom roles
  numeric_organization_id = var.organization_id != null ? (
    can(regex("^organizations/", var.organization_id)) ? split("/", var.organization_id)[1] : var.organization_id
  ) : null

  # All projects that need IAM bindings (includes folder projects implicitly via folder IAM)
  all_monitored_projects = concat(
    var.project_id != null ? [var.project_id] : [],
    var.monitored_project_ids
  )
}

# VPC Service Controls rules Masthead needs; the module doesn't apply them
locals {
  vpc_service_controls_config = {
    ingress_policies = {
      description = "Ingress policies to allow Masthead service accounts to access customer resources"
      identities = [
        for sa in [
          var.masthead_service_accounts.bigquery_sa,
          var.masthead_service_accounts.dataform_sa,
          var.masthead_service_accounts.dataplex_sa,
          var.masthead_service_accounts.retro_sa,
        ] : "serviceAccount:${sa}" if sa != null
      ]
      source_projects = [
        "431544431936", # masthead-prod
        "136172083896", # masthead-prod-uk
      ]
      target_resources = ["*"]
      operations = {
        bigquery = {
          service_name = "bigquery.googleapis.com"
          methods = [
            "DatasetService.GetDataset",
            "DatasetService.ListDatasets",
            "JobService.GetJob",
            "ModelService.ListModels",
            "ProjectService.ListProjects",
            "ReservationService.GetBiReservation",
            "ReservationService.GetCapacityCommitment",
            "ReservationService.GetReservation",
            "ReservationService.GetReservationGroup",
            "ReservationService.ListAssignments",
            "ReservationService.ListCapacityCommitments",
            "ReservationService.ListReservationGroups",
            "ReservationService.ListReservations",
            "ReservationService.SearchAllAssignments",
            "RoutineService.GetRoutine",
            "RoutineService.ListRoutines",
            "TableService.GetTable",
            "TableService.ListTables",
          ]
          permissions = [
            "bigquery.capacityCommitments.list",
            "bigquery.datasets.get",
            "bigquery.datasets.listSharedDatasetUsage",
            "bigquery.jobs.get",
            "bigquery.jobs.list",
            "bigquery.jobs.listAll",
            "bigquery.models.getMetadata",
            "bigquery.models.list",
            "bigquery.reservationAssignments.list",
            "bigquery.reservations.list",
            "bigquery.routines.get",
            "bigquery.routines.list",
            "bigquery.tables.get",
            "bigquery.tables.getIamPolicy",
            "bigquery.tables.list",
          ]
        }
        logging = {
          service_name = "logging.googleapis.com"
          methods      = ["LoggingServiceV2.ListLogEntries"]
        }
        pubsub = {
          service_name = "pubsub.googleapis.com"
          methods = [
            "Publisher.GetTopic",
            "Publisher.ListTopics",
            "Publisher.ListTopicSubscriptions",
            "IAMPolicy.GetIamPolicy",
            "IAMPolicy.TestIamPermissions",
            "Subscriber.Acknowledge",
            "Subscriber.ModifyAckDeadline",
            "Subscriber.Pull",
            "Subscriber.StreamingPull",
          ]
        }
        analyticshub = {
          service_name = "analyticshub.googleapis.com"
          methods      = ["*"]
        }
        dataplex = {
          service_name = "dataplex.googleapis.com"
          methods      = ["*"]
        }
        dataform = {
          service_name = "dataform.googleapis.com"
          methods      = ["*"]
        }
      }
    }
    egress_policies = {
      description = "Egress policies to allow Masthead to create BigQuery jobs in customer projects"
      identities = [
        for sa in [var.masthead_service_accounts.bigquery_sa] : "serviceAccount:${sa}" if sa != null
      ]
      target_projects = [
        "431544431936", # masthead-prod
        "136172083896", # masthead-prod-uk
      ]
      operations = {
        bigquery = {
          service_name = "bigquery.googleapis.com"
          permissions  = ["bigquery.jobs.create"]
        }
      }
    }
    reference_documentation = "https://github.com/masthead-data/terraform-google-masthead-agent/blob/main/docs/vpc-service-controls.md"
  }

  vpc_sc_ingress = local.vpc_service_controls_config.ingress_policies
  vpc_sc_egress  = local.vpc_service_controls_config.egress_policies

  vpc_service_controls_yaml = yamlencode({
    ingressPolicies = [{
      ingressFrom = {
        identities = local.vpc_sc_ingress.identities
        sources    = [for p in local.vpc_sc_ingress.source_projects : { resource = "projects/${p}" }]
      }
      ingressTo = {
        resources = local.vpc_sc_ingress.target_resources
        operations = [for op in values(local.vpc_sc_ingress.operations) : {
          serviceName = op.service_name
          methodSelectors = concat(
            [for m in try(op.methods, []) : { method = m }],
            [for p in try(op.permissions, []) : { permission = p }],
          )
        }]
      }
    }]
    egressPolicies = [{
      egressFrom = {
        identities = local.vpc_sc_egress.identities
      }
      egressTo = {
        resources = [for p in local.vpc_sc_egress.target_projects : "projects/${p}"]
        operations = [for op in values(local.vpc_sc_egress.operations) : {
          serviceName     = op.service_name
          methodSelectors = [for p in op.permissions : { permission = p }]
        }]
      }
    }]
  })
}
