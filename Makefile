# make <target> ENV=staging|prod
# Credentials come from Bitwarden (unlock it with `bw` first), never from a file:
#   - AWS: the profile kestra-demo, whose credential_process reads the item "AWS kestra-demo"
#   - Cloudflare: the field "API Token" of the item "Cloudflare"
ENV ?= staging
BW_LIB := $(HOME)/Documents/kestra-local-instances/aws/lib.sh
export AWS_PROFILE := kestra-demo
# Terraform state lives in S3, in the same bucket as the Kestra demo lab.
TF_STATE_BUCKET = kestra-demo-lab-tfstate-$(shell aws sts get-caller-identity --query Account --output text)
export CLOUDFLARE_API_TOKEN := $(shell bash -c 'source $(BW_LIB) && bw_unlocked && bw_field "$$(bw_item_named Cloudflare)" "API Token"')
TF := cd terraform && terraform workspace select $(ENV) >/dev/null && terraform

.PHONY: init plan up configure deploy url down
init:       ; cd terraform && terraform init -upgrade -backend-config="bucket=$(TF_STATE_BUCKET)" && (terraform workspace new staging || true) && (terraform workspace new prod || true)
plan:       ; $(TF) plan
up:         ; $(TF) apply
configure:  ; cd ansible && ansible-playbook -i inventory/$(ENV).ini site.yml
deploy: up configure
url:        ; $(TF) output -raw url && echo
down:       ; $(TF) destroy
