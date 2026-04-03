# ---------------------------------------------------------------------------
# Agent Compute instance
# ---------------------------------------------------------------------------

resource "openstack_compute_instance_v2" "agent_vm" {
  name            = var.agent_instance_name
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