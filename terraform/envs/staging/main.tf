# The staging environment: the shared module "web" with the values that are specific to staging.
# envs/staging and envs/prod are the same code with different arguments: that is what you change here.
module "web" {
  source = "../../modules/web"

  # Specific to this environment
  environment = "staging"
  accent      = "#F2A93B" # banner colour on the page

  # Passed through from the inputs in variables.tf
  region            = var.region
  domain            = var.domain
  dns_enabled       = var.dns_enabled
  deployment        = var.deployment
  ssh_public_key    = var.ssh_public_key
  write_local_files = var.write_local_files
  allowed_cidrs     = var.allowed_cidrs
  use_vault         = var.use_vault
  instance_count    = var.instance_count
  config_tool       = var.config_tool

  # Where the generated keys, inventory and host files go: the repository root.
  repo_root = abspath("${path.root}/../../..")
}
