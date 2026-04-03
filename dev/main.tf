terraform {
  required_version = ">= 1.3.0"

  required_providers {
    openstack = {
      source  = "terraform-provider-openstack/openstack"
      version = "~> 1.54"
    }
  }
}

# ---------------------------------------------------------------------------
# Provider – credentials are read from variables (or OS_* env vars)
# ---------------------------------------------------------------------------
provider "openstack" {
    cloud = var.cloud_name
}

# ---------------------------------------------------------------------------
# Data sources
# ---------------------------------------------------------------------------
data "openstack_images_image_v2" "ubuntu_2404" {
  name        = var.image_name
  most_recent = true
}

data "openstack_compute_flavor_v2" "vm_flavor" {
  name = var.flavor_name
}

# ---------------------------------------------------------------------------
# Key pair
# ---------------------------------------------------------------------------
resource "openstack_compute_keypair_v2" "vm_keypair" {
  name       = "${var.instance_name}-keypair"
  public_key = file(var.ssh_public_key_path)
}

###############################################################################
# Private Network
###############################################################################
resource "openstack_networking_network_v2" "private" {
  name                  = "${var.prefix}-network"
  admin_state_up        = true
  port_security_enabled = true

  tags = local.common_tags
}

###############################################################################
# IPv4 Subnet
###############################################################################
resource "openstack_networking_subnet_v2" "ipv4" {
  name            = "${var.prefix}-subnet-v4"
  network_id      = openstack_networking_network_v2.private.id
  cidr            = var.ipv4_cidr
  ip_version      = 4
  dns_nameservers = var.ipv4_dns

  # DHCP on so instances get addresses automatically
  enable_dhcp = true

  allocation_pool {
    start = cidrhost(var.ipv4_cidr, 10)
    end   = cidrhost(var.ipv4_cidr, 250)
  }

  tags = local.common_tags
}

###############################################################################
# IPv6 Subnet
# OVH supports SLAAC (stateless address auto-config) on tenant networks.
# Use ipv6_ra_mode / ipv6_address_mode = "slaac" for that, or "dhcpv6-stateful"
# if you need explicit DHCPv6 assignment.
###############################################################################
resource "openstack_networking_subnet_v2" "ipv6" {
  name            = "${var.prefix}-subnet-v6"
  network_id      = openstack_networking_network_v2.private.id
  cidr            = var.ipv6_cidr
  ip_version      = 6
  dns_nameservers = var.ipv6_dns

  enable_dhcp       = true
  ipv6_ra_mode      = var.ipv6_mode   # "slaac" | "dhcpv6-stateful" | "dhcpv6-stateless"
  ipv6_address_mode = var.ipv6_mode

  tags = local.common_tags
}

###############################################################################
# Router (NAT Gateway)
# Setting external_network_id enables SNAT → this router acts as a NAT GW
# for all instances on the private subnet that do NOT have a floating IP.
###############################################################################
resource "openstack_networking_router_v2" "nat_gw" {
  name                = "${var.prefix}-router"
  admin_state_up      = true
  external_network_id = data.openstack_networking_network_v2.ext_net.id

  # Enable SNAT so private instances can reach the internet via IPv4 NAT.
  enable_snat = true

  tags = local.common_tags
}

###############################################################################
# Router Interfaces – attach both subnets to the router
###############################################################################
resource "openstack_networking_router_interface_v2" "ipv4" {
  router_id = openstack_networking_router_v2.nat_gw.id
  subnet_id = openstack_networking_subnet_v2.ipv4.id
}

resource "openstack_networking_router_interface_v2" "ipv6" {
  router_id = openstack_networking_router_v2.nat_gw.id
  subnet_id = openstack_networking_subnet_v2.ipv6.id
}


# ---------------------------------------------------------------------------
# Compute instance
# ---------------------------------------------------------------------------

resource "openstack_compute_instance_v2" "vm" {
  name            = var.instance_name
  image_id        = data.openstack_images_image_v2.ubuntu_2404.id
  flavor_id       = data.openstack_compute_flavor_v2.vm_flavor.id
  key_pair        = openstack_compute_keypair_v2.vm_keypair.name
  security_groups = ["default"]

  # Cloud-init: set hostname and configure SSH
  user_data = <<-EOF
    #cloud-config
    hostname: ${var.instance_name}
    manage_etc_hosts: true
    ssh_pwauth: false
    package_update: true
  EOF

  network {
    uuid = var.external_network_id
  }

  connection {
    type        = "ssh"
    host        = self.access_ip_v4
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    timeout     = "5m"
  }

  provisioner "remote-exec" {
    inline = [
      # Wait for cloud-init to finish 
      "cloud-init status --wait || true",

      # Refresh package index 
      "sudo apt-get update -y",

      # Install prerequisites 
      "sudo apt-get install -y software-properties-common",

      # Refresh package index 
      "sudo apt-get update -y",

      # Install git and vim and snap and jq
      "sudo apt-get install -y git vim snapd jq",

      # Zig with SNAP
      "sudo snap install zig --beta --classic",

      # Clone the NullClaw installer 
      "git clone https://github.com/nullclaw/nullclaw.git",

      # Refresh package index 
      "sudo apt-get update -y",
      
      # CD into the NullClaw directory 
      "cd nullclaw",

      # Build NullClaw
      "zig build -Doptimize=ReleaseSmall",

      # Build NullClaw
      "zig build test --summary all"
    ]
  }

  metadata = {
    environment = var.environment_tag
    managed_by  = "terraform"
  }
}