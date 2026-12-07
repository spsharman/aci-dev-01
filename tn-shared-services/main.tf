terraform {
  required_providers {
    aci = {
      source = "CiscoDevNet/aci"
      # version = ">=2.13.2"
    }
  }
}
provider "aci" {
  username = var.apic_username
  password = var.apic_password
  url      = var.apic_url
}
module "aci" {
  source  = "netascode/nac-aci/aci"
  version = "1.2.0"

  # yaml_directories = ["data"]
  # yaml_files = ["data/configuration.nac.yaml"]
  # yaml_files = ["data/configuration-bgp-applied-to-node-v1.nac.yaml"]
  # yaml_files = ["data/configuration-bgp-applied-to-node-v2.nac.yaml"]
  # yaml_files = ["data/configuration-bgp-applied-to-node-v3.nac.yaml"]
  yaml_files = ["data/configuration-bgp-applied-to-node-v4.nac.yaml"]

  manage_access_policies    = false
  manage_fabric_policies    = false
  manage_pod_policies       = false
  manage_node_policies      = false
  manage_interface_policies = false
  manage_tenants            = true
}
