#!/usr/bin/env bash
# Configure the instance of <env> with Helm: install k3s (a small Kubernetes) there, then install our chart
# (helm/hello) into it from this laptop. Usage (from the repo root): ./helm/run.sh staging
set -euo pipefail

ENV_NAME="${1:?usage: helm/run.sh <env>}"
TOOL=helm
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/hosts/$ENV_NAME.env"        # HOST_IP, SSH_USER, SSH_KEY, LAB_*
source "$ROOT/lib/run.sh"
source "$ROOT/lib/k3s.sh"
cd "$ROOT"

# Local tools: helm and kubectl run on this laptop and talk to the cluster on port 6443.
for t in helm kubectl; do command -v "$t" >/dev/null || run brew install "$t"; done

# 1-3. Kubernetes on the instance, and a kubeconfig for it in helm/.kube/<env>.yaml.
wait_for_ssh
install_k3s
fetch_kubeconfig
wait_for_k3s

# 4. Install or upgrade the release "hello". The accent and replicas come from values-<env>.yaml, the facts of
#    this deployment from --set-string, the page itself from --set-file. --wait returns once the pods are ready.
run helm upgrade --install hello helm/hello \
  -f "helm/hello/values-$LAB_ENV.yaml" \
  --set-file page=app/index.html \
  --set-string config.env="$LAB_ENV" \
  --set-string config.fqdn="$LAB_FQDN" \
  --set-string config.instanceId="$LAB_INSTANCE_ID" \
  --set-string config.instanceType="$LAB_INSTANCE_TYPE" \
  --set-string config.region="$LAB_REGION" \
  --set-string config.deployedAt="$LAB_DEPLOYED_AT" \
  --wait --timeout 5m

echo "Open http://$HOST_IP ($LAB_ENV, helm). Try: KUBECONFIG=helm/.kube/$ENV_NAME.yaml helm history hello"
