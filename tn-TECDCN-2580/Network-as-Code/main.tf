terraform {
  required_providers {
    aci = {
      source = "CiscoDevNet/aci"
    }
  }
}

provider "aci" {
  username = var.apic_username
  password = var.apic_password
  url      = var.apic_url
}

module "aci" {
  source = "github.com/spsharman/terraform-aci-nac-aci?ref=tcp_rules"

  # One file per plan. Switching files is a full replace.
  # 00 is selected. 01 is the next file and is not loaded.
  yaml_files = ["data/00-base-network.nac.yaml"]
  # yaml_files = ["data/01-migrate-to-esgs.nac.yaml"]

  manage_access_policies    = false
  manage_fabric_policies    = false
  manage_pod_policies       = false
  manage_node_policies      = false
  manage_interface_policies = false
  manage_tenants            = true
}
