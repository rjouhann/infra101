# Packer template: bakes an AMI (a "golden image") with nginx and the page already installed.
# Build:  make image      (see packer/README.md)

packer {
  required_plugins {
    amazon = {
      version = "= 1.8.4" # pinned: the same template builds the same way next year
      source  = "github.com/hashicorp/amazon"
    }
  }
}

variable "region" {
  type        = string
  default     = "eu-north-1"
  description = "AWS Region to build in: your account's Region (make passes AWS_REGION)."
}

locals {
  # Tags on everything Packer creates. project matches the Terraform default_tags and the IAM policy
  # (which only lets this key act on resources tagged project=infra101).
  tags = {
    project = "infra101"
    role    = "web-image" # Terraform finds the newest image by this tag
  }
}

source "amazon-ebs" "web" {
  region        = var.region
  instance_type = "t3.micro" # the temporary builder machine (Free Tier size)
  ssh_username  = "ec2-user"
  ami_name      = "tf-ansible-web-{{timestamp}}"

  # Start from the newest official Amazon Linux 2023 (x86_64, same as the instances Terraform launches).
  source_ami_filter {
    filters = {
      name                = "al2023-ami-2023.*-kernel-*-x86_64"
      root-device-type    = "ebs"
      virtualization-type = "hvm"
    }
    owners      = ["amazon"]
    most_recent = true
  }

  # IMDSv2 only on the builder, like the Terraform instances.
  metadata_options {
    http_tokens = "required"
  }

  # Temporary resources Packer creates for the build, and how each is kept small and tagged:
  # - builder instance + its volume + network interface: run_tags, run_volume_tags
  # - temporary key pair and temporary security group: run_tags too (the plugin applies them at creation,
  #   so the IAM policy can require the project tag). Both are deleted at the end of the build.
  # - the security group opens SSH to this computer's public IP only, not to the whole internet.
  temporary_security_group_source_public_ip = true
  run_tags                                  = local.tags
  run_volume_tags                           = local.tags

  # Tags on the result: the AMI and the snapshot behind it.
  tags          = merge(local.tags, { Name = "tf-ansible-web" })
  snapshot_tags = local.tags
}

build {
  sources = ["source.amazon-ebs.web"]

  # Same steps as the Ansible role: install nginx, start it at boot.
  provisioner "shell" {
    inline = [
      "sudo dnf install -y nginx",
      "sudo systemctl enable nginx",
    ]
  }

  # The page is the same for every instance, so it is baked in. config.json is NOT: it differs per
  # instance (name, id, deploy time), so Terraform's user_data writes it at first boot.
  provisioner "file" {
    source      = "${path.root}/../app/index.html"
    destination = "/tmp/index.html" # ec2-user cannot write to /usr/share directly
  }

  provisioner "shell" {
    inline = [
      "sudo install -m 0644 /tmp/index.html /usr/share/nginx/html/index.html",
    ]
  }
}
