# make <target> ENV=staging|prod
# Settings (AWS profile, state bucket, Cloudflare token) come from local.mk: copy local.mk.example.
ENV ?= staging
-include local.mk
export AWS_PROFILE
export CLOUDFLARE_API_TOKEN
TF := cd terraform && terraform workspace select $(ENV) >/dev/null && terraform

.PHONY: init plan up configure deploy url down
init:
	@test -n "$(TF_STATE_BUCKET)" || { echo "Set TF_STATE_BUCKET in local.mk (see local.mk.example)"; exit 1; }
	cd terraform && terraform init -upgrade -backend-config="bucket=$(TF_STATE_BUCKET)" && (terraform workspace new staging || true) && (terraform workspace new prod || true)
plan:       ; $(TF) plan
up:         ; $(TF) apply
configure:  ; cd ansible && ansible-playbook -i inventory/$(ENV).ini site.yml
deploy: up configure
url:        ; $(TF) output -raw url && echo
down:       ; $(TF) destroy
