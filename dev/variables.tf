# ---------------------------------------------------------------------------
# OpenStack authentication
# ---------------------------------------------------------------------------
variable "cloud_name" {
  description = "Name of the OpenStack cloud env configured in clouds.yaml"
  type        = string
  default     = "ovhbhs5"
}

# ---------------------------------------------------------------------------
# Instances
# ---------------------------------------------------------------------------
variable "agent_instance_name" {
  description = "Name given to the VM instance (also used as a prefix for related resources)"
  type        = string
  default     = "ubuntu-2404-vm"
}

variable "nginx_instance_name" {
  description = "Name given to the VM instance (also used as a prefix for related resources)"
  type        = string
  default     = "ubuntu-2404-vm"
}

variable "image_name" {
  description = "Name of the Ubuntu 24.04 image in Glance"
  type        = string
  default     = "Ubuntu 24.04 - UEFI"
}

variable "image_id" {
    description = "ID of the image in Glance"
    type = string
}

variable "flavor_name" {
  description = "Compute flavor / size for the instance"
  type        = string
  default     = "d2-8"
}

variable "flavor_id" {
    description = "Compute flavor / size of the instance ID"
    type        = string
}

variable "environment_tag" {
  description = "Value for the 'environment' metadata tag"
  type        = string
  default     = "dev"
}

# ---------------------------------------------------------------------------
# SSH / access
# ---------------------------------------------------------------------------
variable "ssh_user" {
  description = "Default SSH user for Ubuntu cloud images"
  type        = string
  default     = "ubuntu"
}

variable "ssh_public_key_path" {
  description = "Path to the SSH public key file on the machine running Terraform"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "ssh_private_key_path" {
  description = "Path to the SSH private key file on the machine running Terraform"
  type        = string
  default     = "~/.ssh/id_rsa"
}

variable "ssh_allowed_cidr" {
  description = "CIDR that is allowed inbound SSH and ICMP access (restrict to your IP in production)"
  type        = string
  default     = "0.0.0.0/0"
}

# ---------------------------------------------------------------------------
# Networking
# ---------------------------------------------------------------------------

variable "dns_nameservers" {
  description = "DNS servers assigned to the subnet"
  type        = list(string)
  default     = ["8.8.8.8", "8.8.4.4"]
}

variable "external_network_id" {
  description = "ID of the external / provider network used for the router gateway and floating IPs"
  type        = string
}

variable "prefix" {
  description = "Name prefix applied to all resources"
  type        = string
  default     = "dualstack"
}

variable "ext_net_name" {
  description = "Name of the OVH external network used for the router gateway"
  type        = string
  default     = "Ext-Net"
}

# ── IPv4 ──────────────────────────────────────────────────────────────────────
variable "ipv4_cidr" {
  description = "IPv4 CIDR block for the private subnet"
  type        = string
  default     = "192.168.100.0/24"

  validation {
    condition     = can(cidrnetmask(var.ipv4_cidr))
    error_message = "ipv4_cidr must be a valid CIDR block."
  }
}

variable "ipv4_dns" {
  description = "IPv4 DNS resolvers for the subnet"
  type        = list(string)
  default     = ["1.1.1.1", "8.8.8.8"]
}

# ── IPv6 ──────────────────────────────────────────────────────────────────────
variable "ipv6_cidr" {
  description = <<-EOT
    IPv6 CIDR for the private subnet. OVH typically allocates a /56 per project;
    carve out a /64 for each subnet (e.g. 2001:db8:abcd:0001::/64).
    Replace with your actual OVH-delegated prefix.
  EOT
  type        = string
  default     = "fd00:cafe:0001::/64"

  validation {
    condition     = can(cidrnetmask(var.ipv6_cidr))
    error_message = "ipv6_cidr must be a valid IPv6 CIDR block."
  }
}

variable "ipv6_dns" {
  description = "IPv6 DNS resolvers for the subnet"
  type        = list(string)
  default     = ["2606:4700:4700::1111", "2001:4860:4860::8888"]
}

variable "ipv6_mode" {
  description = "IPv6 addressing mode: slaac | dhcpv6-stateful | dhcpv6-stateless"
  type        = string
  default     = "slaac"

  validation {
    condition     = contains(["slaac", "dhcpv6-stateful", "dhcpv6-stateless"], var.ipv6_mode)
    error_message = "ipv6_mode must be one of: slaac, dhcpv6-stateful, dhcpv6-stateless."
  }
}