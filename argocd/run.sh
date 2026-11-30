#!/usr/bin/env bash
# Configure the instance of <env> with Argo CD: install k3s and Argo CD there, then tell Argo CD to deploy the
# chart helm/hello from Git. Usage (from the repo root): ./argocd/run.sh staging
#   ARGOCD_REPO=github (default)  Argo CD pulls your fork, from the "origin" remote of this folder
#                                 (set ARGOCD_REPO_URL to use another address)
#   ARGOCD_REPO=local             Argo CD pulls a copy of this folder served inside the cluster (for testing
#                                 before anything is pushed to GitHub). Re-run to publish your latest edits.
set -euo pipefail

ENV_NAME="${1:?usage: argocd/run.sh <env>}"
TOOL=argocd
ARGOCD_VERSION=v3.6.3
ARGOCD_REPO="${ARGOCD_REPO:-github}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/hosts/$ENV_NAME.env"        # HOST_IP, SSH_USER, SSH_KEY, LAB_*
source "$ROOT/lib/run.sh"
source "$ROOT/lib/k3s.sh"
cd "$ROOT"

command -v kubectl >/dev/null || run brew install kubectl

# 1-3. Kubernetes on the instance, and a kubeconfig for it in argocd/.kube/<env>.yaml.
wait_for_ssh
install_k3s
fetch_kubeconfig
wait_for_k3s

# 4. Argo CD itself (pinned version). --server-side because its CRDs are too big for a plain apply.
show "kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -"
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
run kubectl apply -n argocd --server-side --force-conflicts \
  -f "https://raw.githubusercontent.com/argoproj/argo-cd/$ARGOCD_VERSION/manifests/install.yaml"
run kubectl -n argocd wait --for=condition=Available deploy --all --timeout=600s
run kubectl -n argocd rollout status statefulset/argocd-application-controller --timeout=600s

# 5. Where Argo CD finds the chart.
if [ "$ARGOCD_REPO" = local ]; then
  REPO_URL=git://git-server.argocd.svc/repo.git
  # Make a throwaway Git repo holding one commit with the files of this folder (committed or not, not git-ignored).
  show "snapshot of this folder -> temporary git repo -> ssh $SSH_USER@$HOST_IP: unpack in /srv/git/repo.git"
  TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
  mkdir "$TMP/work"
  git ls-files -co --exclude-standard -z | COPYFILE_DISABLE=1 tar --null -T - -cf - | tar -C "$TMP/work" -xf -
  git -C "$TMP/work" init -q -b main
  git -C "$TMP/work" add -A
  git -C "$TMP/work" -c user.name=lab -c user.email=lab@localhost commit -q -m "snapshot of the working folder"
  git clone -q --bare "$TMP/work" "$TMP/repo.git"
  # Copy it to the instance, where the in-cluster git server serves it.
  COPYFILE_DISABLE=1 tar --no-xattrs -C "$TMP" -cf - repo.git | remote \
    'sudo mkdir -p /srv/git && sudo rm -rf /srv/git/repo.git && sudo tar -C /srv/git --no-same-owner -xf -'
  run kubectl apply -f argocd/git-server.yaml
  run kubectl -n argocd rollout status deploy/git-server --timeout=300s
else
  # Public https address of your fork: from ARGOCD_REPO_URL, or from the "origin" remote.
  # A private repo needs a deploy key (README).
  REPO_URL="${ARGOCD_REPO_URL:-}"
  if [ -z "$REPO_URL" ]; then
    show "git remote get-url origin"
    ORIGIN="$(git remote get-url origin 2>/dev/null || true)"
    [ -n "$ORIGIN" ] || { echo "No git remote named origin. Clone your fork, or set ARGOCD_REPO_URL=https://github.com/<you>/infra101.git"; exit 1; }
    case "$ORIGIN" in
      git@github.com:*)          REPO_URL="https://github.com/${ORIGIN#git@github.com:}" ;;
      ssh://git@github.com/*)    REPO_URL="https://github.com/${ORIGIN#ssh://git@github.com/}" ;;
      *)                         REPO_URL="$ORIGIN" ;;   # already https
    esac
    REPO_URL="${REPO_URL%.git}.git"
  fi
fi

# 6. The Application: "deploy the chart at <repo>/helm/hello into this cluster and keep it that way".
#    The facts of this deployment go in as Helm parameters (the equivalent of --set); the page comes from the repo.
show "kubectl apply -f - (the Application \"hello\": repo $REPO_URL, path helm/hello, parameters from hosts/$ENV_NAME.env)"
kubectl apply -f - <<YAML
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: hello
  namespace: argocd
spec:
  project: default
  source:
    repoURL: $REPO_URL
    targetRevision: main
    path: helm/hello
    helm:
      valueFiles: [values-$LAB_ENV.yaml]
      parameters:
        - { name: config.tool,         value: argocd,             forceString: true }
        - { name: config.env,          value: "$LAB_ENV",          forceString: true }
        - { name: config.fqdn,         value: "$LAB_FQDN",         forceString: true }
        - { name: config.instanceId,   value: "$LAB_INSTANCE_ID",  forceString: true }
        - { name: config.instanceType, value: "$LAB_INSTANCE_TYPE", forceString: true }
        - { name: config.region,       value: "$LAB_REGION",       forceString: true }
        - { name: config.deployedAt,   value: "$LAB_DEPLOYED_AT",  forceString: true }
  destination:
    server: https://kubernetes.default.svc
    namespace: default
  syncPolicy:
    automated:
      prune: true      # delete what was removed from Git
      selfHeal: true   # undo changes made by hand in the cluster
YAML
# Do not wait for the next poll (every 3 minutes): ask Argo CD to look at Git now.
run kubectl -n argocd annotate application hello argocd.argoproj.io/refresh=hard --overwrite

# 7. Wait until the cluster matches Git.
echo "Waiting for the application to sync ..."
show "kubectl -n argocd get application hello -o jsonpath=... (every 5 seconds until Synced/Healthy)"
for _ in $(seq 60); do
  state="$(kubectl -n argocd get application hello -o jsonpath='{.status.sync.status}/{.status.health.status}' 2>/dev/null || true)"
  [ "$state" = "Synced/Healthy" ] && break
  sleep 5
done
run kubectl -n argocd get applications
[ "$state" = "Synced/Healthy" ] || { echo "Not synced: kubectl -n argocd describe application hello"; exit 1; }

echo "Open http://$HOST_IP ($LAB_ENV, argocd, repo: $ARGOCD_REPO)"
