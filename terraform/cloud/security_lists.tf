resource "oci_core_default_security_list" "public" {
  for_each = {
    osaka = {
      id         = oci_core_vcn.osaka.default_security_list_id
      cidr_block = one(oci_core_vcn.osaka.cidr_blocks)
    }
    monitoring = module.monitoring.default_security_list
  }

  manage_default_resource_id = each.value.id
  compartment_id             = oci_identity_compartment.minecraft.id

  dynamic "ingress_security_rules" {
    for_each = local.home_ssh_cidrs

    content {
      protocol    = "6"
      source      = ingress_security_rules.value
      source_type = "CIDR_BLOCK"

      tcp_options {
        min = 22
        max = 22
      }
    }
  }

  # Preserve the standard ICMP rules for path MTU discovery and VCN errors.
  ingress_security_rules {
    protocol = "1"
    source   = "0.0.0.0/0"

    icmp_options {
      type = 3
      code = 4
    }
  }

  ingress_security_rules {
    protocol = "1"
    source   = each.value.cidr_block

    icmp_options {
      type = 3
    }
  }

  ingress_security_rules {
    protocol = "58"
    source   = "::/0"

    icmp_options {
      type = 2
      code = 0
    }
  }

  dynamic "egress_security_rules" {
    for_each = local.anywhere_cidrs

    content {
      protocol    = "all"
      destination = egress_security_rules.value
    }
  }

  lifecycle {
    precondition {
      condition     = can(cidrnetmask(local.home_ssh_cidrs.ipv4))
      error_message = "The SOPS home_public_ip value must be a single IPv4 address."
    }

    precondition {
      condition     = can(regex("^([0-9A-Fa-f]{1,4}:){3}[0-9A-Fa-f]{1,4}$", local.home_ipv6_prefix))
      error_message = "The SOPS home_subnet value must contain four IPv6 hextets separated by colons."
    }
  }
}
