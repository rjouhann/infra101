# Argo CD

## GitOps

**GitOps**: the desired state lives in Git, and the cluster **pulls** it. You change a file and commit. Nobody runs deploy commands.

With Helm (see `helm/`) you **push**: your laptop runs `helm upgrade`. With Argo CD an agent **inside** the cluster watches a Git repo (every 3 minutes, or at once if told) and applies what it finds. Git is the audit trail and the rollback (`git revert`), and the cluster needs no inbound access from your laptop.

An **Application** says: deploy the chart at `helm/hello` of your fork, with these values, into this cluster.

- **Sync**: make the cluster match Git. **Synced** means it does.
- **Drift**: the cluster differs from Git, for example after a manual `kubectl scale`.
- **Self-heal** (on here): Argo CD undoes drift. **Prune** deletes what you removed from Git.

## Run

```bash
make deploy ENV=staging TOOL=argocd                      # Argo CD pulls from GitHub
ARGOCD_REPO=local make deploy ENV=staging TOOL=argocd    # for testing, see below
export KUBECONFIG=$PWD/argocd/.kube/staging.yaml
kubectl -n argocd get applications
```

The script installs k3s, Argo CD (pinned in `run.sh`) and the Application. The page comes from `helm/hello` (`files/index.html` links to `app/index.html`, because Argo CD cannot use `--set-file`).

## Testing before anything is on GitHub: `ARGOCD_REPO=local`

`run.sh` snapshots this folder (committed or not), copies it to the instance and serves it in the cluster with a tiny Git server (`git-server.yaml`). Argo CD pulls from `git://git-server.argocd.svc/repo.git`. To "commit", edit and re-run `make configure ENV=staging TOOL=argocd` with `ARGOCD_REPO=local`. Nothing is pushed.

## The real setup: GitHub with a read-only deploy key

The default (`ARGOCD_REPO` unset) uses your fork, branch `main`. `run.sh` reads the address from `git remote get-url origin` and turns it into `https://github.com/<you>/infra101.git`. To use another address, set `ARGOCD_REPO_URL`. If the repo is private, give Argo CD a read-only key (run these yourself, once the repo is ready):

```bash
ssh-keygen -t ed25519 -N "" -f argocd/.kube/deploy-key        # a key only for this (git-ignored folder)
gh repo deploy-key add argocd/.kube/deploy-key.pub --repo <you>/infra101 --title argocd   # read-only by default
kubectl -n argocd create secret generic repo-hello \
  --from-literal=type=git --from-literal=url=git@github.com:<you>/infra101.git \
  --from-file=sshPrivateKey=argocd/.kube/deploy-key
kubectl -n argocd label secret repo-hello argocd.argoproj.io/secret-type=repository
```

Then set `ARGOCD_REPO_URL` to the `git@github.com:<you>/infra101.git` address when you run `make deploy` or `make configure`. With the `argocd` CLI, the Secret step is `argocd repo add git@github.com:<you>/infra101.git --ssh-private-key-path argocd/.kube/deploy-key`.

## Web UI

```bash
kubectl -n argocd port-forward svc/argocd-server 8080:443    # then open https://localhost:8080
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
```

Log in as `admin` with that password (the second command only prints it in your terminal).

Walkthrough: [learn/06-kubernetes.md](../learn/06-kubernetes.md).
