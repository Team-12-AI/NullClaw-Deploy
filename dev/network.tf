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
