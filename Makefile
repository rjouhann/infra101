# make <target> ENV=staging|prod
# Settings (AWS profile, state bucket, Cloudflare token) come from local.mk: copy local.mk.example.
ENV ?= staging
# TOOL: ansible | puppet | chef | helm | argocd | packer (one tool per instance)
TOOL ?= ansible
-include local.mk
export AWS_PROFILE
export CLOUDFLARE_API_TOKEN
export TF_VAR_config_tool = $(TOOL)
# TF_WORKSPACE picks the environment per command, so two shells can work on staging and prod at once.
TF := cd terraform && TF_WORKSPACE=$(ENV) terraform

.PHONY: init plan up configure deploy url ssh down policy drift
init:
	@test -n "$(TF_STATE_BUCKET)" || { echo "Set TF_STATE_BUCKET in local.mk (see local.mk.example)"; exit 1; }
	cd terraform && terraform init -upgrade -backend-config="bucket=$(TF_STATE_BUCKET)" && (terraform workspace new staging || true) && (terraform workspace new prod || true)
plan:       ; $(TF) plan
up:
	@echo "Tool: $(TOOL) (changing the tool of an existing $(ENV) replaces its instance)"
	$(TF) apply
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
	@. hosts/$(ENV).env && exec ssh -i $$SSH_KEY -o StrictHostKeyChecking=accept-new $$SSH_USER@$$HOST_IP
url:        ; $(TF) output -raw url && echo
down:       ; $(TF) destroy
policy:     ; ./policy/check.sh $(ENV)   # plan, then check it against policy/*.rego with conftest
drift:  # plan only: exit code 0 = no drift, 2 = the infrastructure differs from the code, 1 = error
	@$(TF) plan -detailed-exitcode -input=false -lock-timeout=5m >/dev/null 2>&1; code=$$?; \
	if [ $$code -eq 0 ]; then echo "No drift ($(ENV))"; \
	elif [ $$code -eq 2 ]; then echo "Drift found ($(ENV)): run make plan ENV=$(ENV) to see it"; \
	else echo "Error ($(ENV)): run make plan ENV=$(ENV) to see why"; exit 1; fi
