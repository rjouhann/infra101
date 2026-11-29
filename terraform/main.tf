# --- Who may use SSH: your current public IP, unless allowed_cidrs is set ------------------------------
data "http" "my_ip" {
  url = "https://checkip.amazonaws.com"
}

locals {
  allowed_cidrs = length(var.allowed_cidrs) > 0 ? var.allowed_cidrs : ["${chomp(data.http.my_ip.response_body)}/32"]
}

# --- Network: the default VPC of the selected Region -------------------------------------------------
data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

# --- Latest Amazon Linux 2023 (x86_64, matches the t3 family) ---------------------------------------
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# For tool "packer": the newest AMI we baked ourselves (make image), found by its tag. Other tools do not need one.
data "aws_ami" "baked" {
  count       = local.tool == "packer" ? 1 : 0
  owners      = ["self"]
  most_recent = true

  filter {
    name   = "tag:role"
    values = ["web-image"]
  }
}

# The image the instance boots from: the baked AMI for tool "packer", plain Amazon Linux 2023 otherwise.
locals {
  ami_id = local.tool == "packer" ? data.aws_ami.baked[0].id : data.aws_ssm_parameter.al2023.value
}

# --- SSH key. Locally Terraform generates one per workspace, written to keys/<deployment>.pem (and kept in
# the state). A CI runner can pass its own public key instead.
resource "tls_private_key" "ssh" {
  count     = var.ssh_public_key == "" ? 1 : 0
  algorithm = "ED25519"
}

resource "aws_key_pair" "this" {
  key_name   = local.name
  public_key = var.ssh_public_key != "" ? var.ssh_public_key : tls_private_key.ssh[0].public_key_openssh
}

resource "local_sensitive_file" "private_key" {
  count           = var.write_local_files && var.ssh_public_key == "" ? 1 : 0
  content         = tls_private_key.ssh[0].private_key_openssh
  filename        = "${path.module}/keys/${local.deployment}.pem"
  file_permission = "0600"
}

# --- Security group: HTTP from anywhere, SSH from the allowed CIDRs only, nothing else inbound --------
resource "aws_security_group" "web" {
  name        = local.name
  description = "Demo web server (${local.env}): HTTP from anywhere, SSH from allowed IPs only"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH (Ansible)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = local.allowed_cidrs
  }

  ingress {
    description = "HTTP from anywhere"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Kubernetes API (k3s), only for the tools that install it, from the allowed CIDRs only.
  dynamic "ingress" {
    for_each = local.settings.kubernetes ? [1] : []
    content {
      description = "Kubernetes API"
      from_port   = 6443
      to_port     = 6443
      protocol    = "tcp"
      cidr_blocks = local.allowed_cidrs
    }
  }

  egress {
    description = "Package downloads"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle {
    precondition {
      condition     = local.known
      error_message = "Select a workspace first: `terraform workspace select staging` or `prod` (current: ${terraform.workspace})."
    }
  }
}

# --- First-boot script (user_data) -------------------------------------------------------------------
# Every tool records its name. With "packer" the page is already in the image, so the script also writes
# the per-instance config.json (the part the image cannot know) and restarts nginx. The instance id and type
# come from the instance's own metadata (IMDSv2), because Terraform does not know them yet at this point.
locals {
  user_data_default = <<-EOT
    #!/bin/bash
    echo "${local.tool}" > /etc/lab-tool
  EOT

  user_data_packer = <<-EOT
    #!/bin/bash
    echo "${local.tool}" > /etc/lab-tool
    TOKEN=$(curl -s -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 60")
    META() { curl -s -H "X-aws-ec2-metadata-token: $TOKEN" "http://169.254.169.254/latest/meta-data/$1"; }
    cat > /usr/share/nginx/html/config.json <<JSON
    {
      "env": "${local.env}",
      "fqdn": "${local.fqdn}",
      "instance_id": "$(META instance-id)",
      "instance_type": "$(META instance-type)",
      "region": "${var.region}",
      "accent": "${local.settings.accent}",
      "tool": "packer",
      "deployed_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    }
    JSON
    chmod 0644 /usr/share/nginx/html/config.json
    systemctl restart nginx
  EOT

  user_data = local.tool == "packer" ? local.user_data_packer : local.user_data_default
}

# --- The instance(s) ------------------------------------------------------------------------------------
# count = how many servers (var.instance_count, 1 by default). Each one is aws_instance.web[0], [1], ...
# The moved block tells Terraform that the old single instance "web" is now "web[0]": no replacement.
moved {
  from = aws_instance.web
  to   = aws_instance.web[0]
}

resource "aws_instance" "web" {
  count                       = var.instance_count
  ami                         = local.ami_id
  instance_type               = local.settings.instance_type
  subnet_id                   = sort(data.aws_subnets.default.ids)[0]
  vpc_security_group_ids      = [aws_security_group.web.id]
  key_name                    = aws_key_pair.this.key_name
  associate_public_ip_address = true

  # Records the tool on the instance. A different tool means different user_data, which replaces the instance.
  user_data                   = local.user_data
  user_data_replace_on_change = true

  metadata_options {
    http_tokens   = "required" # IMDSv2 only
    http_endpoint = "enabled"
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = local.settings.volume_size
    encrypted             = true
    delete_on_termination = true
  }

  tags        = { Name = local.name, tool = local.tool }
  volume_tags = { Name = local.name, project = "terraform-ansible-demo", environment = local.env }

  lifecycle {
    ignore_changes = [ami] # a newer AL2023 release should not replace a running demo

    # More than one server only works with Ansible: the other tools configure a single host.
    precondition {
      condition     = var.instance_count == 1 || local.tool == "ansible"
      error_message = "instance_count > 1 needs TOOL=ansible (the other tools configure one instance only)."
    }
  }
}

# --- When this instance was created (stable until the instance is replaced) ---------------------------
resource "terraform_data" "deployed_at" {
  input            = timestamp()
  triggers_replace = [aws_instance.web[0].id] # the first server stands for the whole deployment

  lifecycle {
    ignore_changes = [input]
  }
}

# --- Ansible inventory --------------------------------------------------------------------------------
locals {
  inventory = <<-EOT
    [web]
    %{for i in aws_instance.web~}
    ${i.public_ip} demo_instance_id=${i.id} demo_instance_type=${i.instance_type}
    %{endfor~}

    [web:vars]
    ansible_user=ec2-user
    demo_env=${local.env}
    demo_fqdn=${local.fqdn}
    demo_accent=${local.settings.accent}
    demo_region=${var.region}
    demo_tool=${local.tool}
    demo_deployed_at=${terraform_data.deployed_at.output}
  EOT
}

resource "local_file" "inventory" {
  count           = var.write_local_files ? 1 : 0
  filename        = "${path.module}/../ansible/inventory/${local.deployment}.ini"
  file_permission = "0644"
  content         = <<-EOT
    # Generated by Terraform (${local.deployment}). Do not edit.
    ${local.inventory}
    %{if length(local_sensitive_file.private_key) > 0~}
    ansible_ssh_private_key_file=${abspath(local_sensitive_file.private_key[0].filename)}
    %{endif~}
  EOT
}

# --- Optional: a message read from Vault (only when use_vault = true) ---------------------------------------
# Caveat: a value read by a provider is stored in the Terraform state. Fine for a greeting, not for a password.
data "vault_kv_secret_v2" "page" {
  count = var.use_vault ? 1 : 0
  mount = "secret"
  name  = "lab/page"
}

locals {
  vault_message = var.use_vault ? nonsensitive(data.vault_kv_secret_v2.page[0].data["message"]) : "" # the provider marks all Vault data sensitive; this is a greeting
}

# --- Host file for the tools that are not Ansible (puppet/run.sh, chef/run.sh, ... source it) ------------
# These tools are single-instance, so HOST_IP is the first server.
resource "local_file" "host_env" {
  count           = var.write_local_files ? 1 : 0
  filename        = "${path.module}/../hosts/${local.deployment}.env"
  file_permission = "0644"
  content         = <<-EOT
    # Generated by Terraform (${local.deployment}). Do not edit.
    HOST_IP=${aws_instance.web[0].public_ip}
    SSH_USER=ec2-user
    SSH_KEY=${abspath("${path.module}/keys/${local.deployment}.pem")}
    LAB_ENV=${local.env}
    LAB_FQDN=${local.fqdn}
    LAB_ACCENT=${local.settings.accent}
    LAB_INSTANCE_ID=${aws_instance.web[0].id}
    LAB_INSTANCE_TYPE=${aws_instance.web[0].instance_type}
    LAB_REGION=${var.region}
    LAB_TOOL=${local.tool}
    LAB_DEPLOYED_AT=${terraform_data.deployed_at.output}
    LAB_MESSAGE=${local.vault_message}
  EOT
}
