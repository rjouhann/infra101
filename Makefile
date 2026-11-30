# make <target> ENV=staging|prod
# Settings (AWS profile, Region, state bucket, optional Cloudflare token) come from local.mk: copy local.mk.example.
ENV ?= staging
ifeq ($(filter $(ENV),staging prod),)
$(error ENV must be staging or prod, got "$(ENV)")
endif
# TOOL: ansible | puppet | chef | helm | argocd | packer (one tool per instance)
TOOL ?= ansible
# BIN: terraform | tofu (OpenTofu, see docs/opentofu.md). Each has its own state key. Run `make init BIN=...` to switch.
BIN ?= terraform
# SECRETS: local (token from local.mk) | vault (token read from the dev Vault, see vault/README.md)
SECRETS ?= local
# AWS_REGION: the Region of your AWS account (default eu-north-1). Set it in local.mk if yours differs.
AWS_REGION ?= eu-north-1
-include local.mk
export AWS_PROFILE AWS_REGION
export TF_VAR_region = $(AWS_REGION)
export CLOUDFLARE_API_TOKEN

# With SECRETS=vault the token comes from Vault. "override" makes it win over the value local.mk just set.
ifeq ($(SECRETS),vault)
VAULT_ADDR  := http://127.0.0.1:8200
VAULT_TOKEN := dev-only-token
export VAULT_ADDR VAULT_TOKEN
override CLOUDFLARE_API_TOKEN := $(shell docker exec -e VAULT_ADDR=$(VAULT_ADDR) -e VAULT_TOKEN=$(VAULT_TOKEN) lab-vault vault kv get -field=api_token secret/lab/cloudflare 2>/dev/null)
export TF_VAR_use_vault = true
endif
# Cloudflare is optional: with no token there is no DNS record and the lab is reached by the instance's IP.
# Evaluated here, after local.mk and the Vault override above.
export TF_VAR_dns_enabled = $(if $(CLOUDFLARE_API_TOKEN),true,false)
export TF_VAR_config_tool = $(TOOL)
# COUNT: how many servers (TOOL=ansible only). make down does not need it: destroy removes everything in the state.
COUNT ?= 1
export TF_VAR_instance_count = $(COUNT)
# Each environment is a folder (terraform/envs/staging, terraform/envs/prod) with its own state, so every command runs
# in the folder of ENV, and two shells can work on staging and prod at once.
# BIN=tofu runs OpenTofu in the same folder, exactly like Terraform. Use one tool at a time: `make init BIN=tofu`
# switches the folders to OpenTofu (-reconfigure), `make init` switches back. Each tool has its own state key
# (staging/terraform.tfstate, or tofu/staging/terraform.tfstate), so they never share state. While on OpenTofu,
# the .terraform.lock.hcl files show as modified: that is expected.
TF := cd terraform/envs/$(ENV) && $(BIN)

# Learning aid: every target prints the commands it runs (lines starting with "+").
# SHOWENV prints the settings make passes to Terraform (never the token itself).
# RUNFN defines `show` (print a command) and `run` (print it, then run it) for the recipes that are shell blocks.
SHOWENV = echo "+ env: ENV=$(ENV) AWS_PROFILE=$(AWS_PROFILE) AWS_REGION=$(AWS_REGION) TF_VAR_config_tool=$(TOOL) TF_VAR_instance_count=$(COUNT) TF_VAR_dns_enabled=$(if $(CLOUDFLARE_API_TOKEN),true,false) CLOUDFLARE_API_TOKEN=$(if $(CLOUDFLARE_API_TOKEN),<set>,<empty>)$(if $(filter vault,$(SECRETS)), TF_VAR_use_vault=true)"
RUNFN = show() { printf '+ %s\n' "$$*" >&2; }; run() { show "$$@"; "$$@"; };

.PHONY: state-bucket init plan up state configure deploy url ssh down policy vault-up vault-down drift image image-clean puppet-agent patch rotate-key
# One-time: create this project's own state bucket (versioned, private, tagged). Safe to run again.
# Default encryption (SSE-S3) is already on for every new bucket. In $(AWS_REGION).
state-bucket:
	@$(RUNFN) \
	acct=$$(run aws sts get-caller-identity --query Account --output text) || exit 1; \
	b=infra101-tfstate-$$acct; \
	show aws s3api head-bucket --bucket $$b; \
	if aws s3api head-bucket --bucket $$b 2>/dev/null; then echo "Bucket $$b already exists."; \
	else run aws s3api create-bucket --bucket $$b --region $(AWS_REGION) $(if $(filter us-east-1,$(AWS_REGION)),,--create-bucket-configuration LocationConstraint=$(AWS_REGION)) >/dev/null && echo "Created bucket $$b."; fi; \
	run aws s3api put-bucket-versioning --bucket $$b --versioning-configuration Status=Enabled; \
	run aws s3api put-public-access-block --bucket $$b --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true; \
	run aws s3api put-bucket-tagging --bucket $$b --tagging 'TagSet=[{Key=project,Value=infra101}]'; \
	echo "Set TF_STATE_BUCKET=$$b in local.mk"
# Initializes both environments. -reconfigure: switching bucket or key never asks to migrate state. Lab state is
# disposable; real teams use -migrate-state instead, so the existing state moves with them.
init:
	@$(SHOWENV)
	@test -n "$(TF_STATE_BUCKET)" || { echo "Set TF_STATE_BUCKET in local.mk (see local.mk.example)"; exit 1; }
	@$(RUNFN) for e in staging prod; do \
	  show "cd terraform/envs/$$e && $(BIN) init -upgrade -reconfigure -backend-config=\"bucket=$(TF_STATE_BUCKET)\" -backend-config=\"region=$(AWS_REGION)\"$(if $(filter tofu,$(BIN)), -backend-config=\"key=tofu/$$e/terraform.tfstate\")"; \
	  (cd terraform/envs/$$e && $(BIN) init -upgrade -reconfigure -backend-config="bucket=$(TF_STATE_BUCKET)" -backend-config="region=$(AWS_REGION)"$(if $(filter tofu,$(BIN)), -backend-config="key=tofu/$$e/terraform.tfstate")) || exit 1; \
	done
plan:
	@$(SHOWENV)
	$(TF) plan
up:
	@$(SHOWENV)
	@echo "Tool: $(TOOL) (changing the tool of an existing $(ENV) replaces its instance)"
	$(TF) apply
	@$(MAKE) --no-print-directory state
# Read-only local copy of the remote state, to look at. Terraform never reads it; S3 stays the source of truth.
# It holds the generated private key, so it is git-ignored and readable only by you.
state:
	mkdir -p state && umask 077 && ($(TF) state pull) > state/.tmp && mv state/.tmp state/$(BIN)-$(ENV).tfstate && echo "State copied to state/$(BIN)-$(ENV).tfstate"
configure:
ifeq ($(TOOL),ansible)
	cd ansible && ansible-playbook -i inventory/$(ENV).ini site.yml
else ifeq ($(TOOL),packer)
	@echo "nothing to configure: the image is baked"
else
	./$(TOOL)/run.sh $(ENV)
endif
deploy: up configure
ssh:
	@$(RUNFN) . hosts/$(ENV).env && show ssh -i $$SSH_KEY -o StrictHostKeyChecking=accept-new $$SSH_USER@$$HOST_IP && exec ssh -i $$SSH_KEY -o StrictHostKeyChecking=accept-new $$SSH_USER@$$HOST_IP
url:
	@$(SHOWENV)
	$(TF) output -raw url && echo
down:
	@$(SHOWENV)
	$(TF) destroy
policy:   # plan, then check it against policy/*.rego with conftest
	@$(SHOWENV)
	./policy/check.sh $(ENV)
drift:  # plan only: exit code 0 = no drift, 2 = the infrastructure differs from the code, 1 = error
	@$(SHOWENV)
	@$(RUNFN) show "$(TF) plan -detailed-exitcode -input=false -lock-timeout=5m   (output hidden, only the exit code is read)"; \
	$(TF) plan -detailed-exitcode -input=false -lock-timeout=5m >/dev/null 2>&1; code=$$?; \
	if [ $$code -eq 0 ]; then echo "No drift ($(ENV))"; \
	elif [ $$code -eq 2 ]; then echo "Drift found ($(ENV)): run make plan ENV=$(ENV) to see it"; \
	else echo "Error ($(ENV)): run make plan ENV=$(ENV) to see why"; exit 1; fi

# Puppet agent on a schedule: a systemd timer re-runs `puppet apply` every 2 minutes (see learn/04-puppet-chef.md).
puppet-agent: ; ./puppet/agent.sh $(ENV)

# Day 2 with Ansible (see learn/07-operate.md). Both run on every server of ENV.
patch:      ; cd ansible && ansible-playbook -i inventory/$(ENV).ini patch.yml
rotate-key: ; cd ansible && ansible-playbook -i inventory/$(ENV).ini rotate-ssh-key.yml -e lab_env=$(ENV)

# Local Vault (dev mode, in memory): start, wait until it answers, then write the lab's secrets into it.
vault-up:
	docker compose -f vault/compose.yml up -d
	@echo '+ until docker exec -e VAULT_ADDR=http://127.0.0.1:8200 lab-vault vault status; do sleep 1; done'
	@until docker exec -e VAULT_ADDR=http://127.0.0.1:8200 lab-vault vault status >/dev/null 2>&1; do sleep 1; done
	./vault/seed.sh
vault-down: ; docker compose -f vault/compose.yml down

# Packer: bake the AMI used by TOOL=packer (see packer/README.md).
image:
	cd packer && packer init web.pkr.hcl && packer build -var region=$(AWS_REGION) web.pkr.hcl
# Remove every AMI we baked (tag role=web-image, owned by this account) and its snapshots.
# Asks first; YES=1 skips the question. Running instances are not affected.
image-clean:
	@$(RUNFN) \
	ids=$$(run aws ec2 describe-images --region $(AWS_REGION) --owners self --filters Name=tag:role,Values=web-image --query 'Images[].ImageId' --output text); \
	if [ -z "$$ids" ]; then echo "No baked images."; exit 0; fi; \
	echo "Will deregister: $$ids (and delete their snapshots)"; \
	if [ "$(YES)" != "1" ]; then read -p "Continue? [y/N] " a; [ "$$a" = "y" ] || { echo Aborted; exit 1; }; fi; \
	for id in $$ids; do \
	  snaps=$$(run aws ec2 describe-images --region $(AWS_REGION) --image-ids $$id --query 'Images[].BlockDeviceMappings[].Ebs.SnapshotId' --output text); \
	  run aws ec2 deregister-image --region $(AWS_REGION) --image-id $$id && echo "Deregistered $$id"; \
	  for s in $$snaps; do run aws ec2 delete-snapshot --region $(AWS_REGION) --snapshot-id $$s && echo "Deleted $$s"; done; \
	done
