module "naming" {
  source  = "cloudnationhq/naming/azure"
  version = "~> 0.25"

  suffix = ["demo", "prd"]
}

module "rg" {
  source  = "cloudnationhq/rg/azure"
  version = "~> 3.0"

  groups = {
    demo = {
      name     = module.naming.resource_group.name_unique
      location = "germanywestcentral"
    }
  }
}

module "uai" {
  source  = "cloudnationhq/uai/azure"
  version = "~> 3.0"

  identity = {
    name                = module.naming.user_assigned_identity.name_unique
    location            = module.rg.groups.demo.location
    resource_group_name = module.rg.groups.demo.name
  }
}

data "azurerm_client_config" "current" {}

module "cosmosdb" {
  source  = "cloudnationhq/cosmosdb/azure"
  version = "~> 6.0"

  account = {
    name                         = module.naming.cosmosdb_account.name_unique
    location                     = module.rg.groups.demo.location
    resource_group_name          = module.rg.groups.demo.name
    kind                         = "GlobalDocumentDB"
    local_authentication_enabled = false

    geo_location = {
      francecentral = {
        location          = "francecentral"
        failover_priority = 0
      }
    }

    consistency_policy = {
      consistency_level = "Session"
    }

    databases = {
      sql = {
        app = {
          containers = {
            orders = {
              partition_key_paths = ["/id"]
            }
          }
        }
      }
    }

    sql_role_definitions = {
      orders_writer = {
        name = "Orders Writer"
        data_actions = [
          "Microsoft.DocumentDB/databaseAccounts/readMetadata",
          "Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers/items/*",
        ]
        assignable_scopes = ["/dbs/sql-app/colls/app-orders"]
      }
    }

    sql_role_assignments = {
      me_read = {
        principal_id               = data.azurerm_client_config.current.object_id
        role_definition_id_or_name = "Cosmos DB Built-in Data Reader"
      }
      app_orders_write = {
        principal_id               = module.uai.identity.principal_id
        role_definition_id_or_name = "orders_writer"
        scope                      = "/dbs/sql-app/colls/app-orders"
      }
    }
  }
}
