# Argo CD

## GitOps

**GitOps** means the desired state of the system lives in Git, and the cluster **pulls** it from there. Nobody
runs deploy commands: you change a file, commit, and the cluster follows.

With Helm (see `helm/`) you **push**: your laptop runs `helm upgrade` against the cluster. With Argo CD an agent
**inside** the cluster watches a Git repo (every 3 minutes, or at once if told) and applies what it finds. Benefits:
Git is the audit trail and the rollback (`git revert`), and the cluster needs no inbound access from your laptop.

Argo CD works with an **Application**: "deploy the chart at `helm/hello` of this repo, with these values, into this
cluster". The pieces:

- **Sync**: make the cluster match Git. **Synced** means it does.
- **Drift**: the cluster differs from Git, for example someone ran `kubectl scale` by hand.
- **Self-heal** (turned on here): Argo CD undoes drift. Try `kubectl scale deploy hello --replicas=5`
  and watch it return to the value in Git. **Prune** deletes what you removed from Git.

## Run

```bash
make deploy ENV=staging TOOL=argocd                      # Argo CD pulls from GitHub
ARGOCD_REPO=local make deploy ENV=staging TOOL=argocd    # for testing, see below
export KUBECONFIG=argocd/.kube/staging.yaml
kubectl -n argocd get applications
```

The script installs k3s, Argo CD (pinned in `run.sh`) and the Application. The page comes from `helm/hello`
(`files/index.html` is a link to `app/index.html`, because Argo CD cannot use `--set-file`).

## Testing before anything is on GitHub: `ARGOCD_REPO=local`

`run.sh` takes a snapshot of this folder (committed or not), copies it to the instance and serves it inside the
cluster with a tiny Git server (`git-server.yaml`). Argo CD pulls from `git://git-server.argocd.svc/repo.git`.
To "commit", just edit and re-run `make configure ENV=staging TOOL=argocd` with `ARGOCD_REPO=local`; it publishes the
new snapshot. Nothing is pushed anywhere.

## The real setup: GitHub with a read-only deploy key

The default (`ARGOCD_REPO` unset) points at `https://github.com/rjouhann/terraform-ansible-demo.git`, branch `main`. If
the repo is private, give Argo CD a read-only key (run these yourself, once the repo is ready):

```bash
ssh-keygen -t ed25519 -N "" -f argocd/.kube/deploy-key        # a key only for this (git-ignored folder)
gh repo deploy-key add argocd/.kube/deploy-key.pub --repo rjouhann/terraform-ansible-demo --title argocd   # read-only by default
kubectl -n argocd create secret generic repo-hello \
  --from-literal=type=git --from-literal=url=git@github.com:rjouhann/terraform-ansible-demo.git \
  --from-file=sshPrivateKey=argocd/.kube/deploy-key
kubectl -n argocd label secret repo-hello argocd.argoproj.io/secret-type=repository
```

Then change `REPO_URL` in `run.sh` to the `git@github.com:...` address. (With the `argocd` CLI the Secret step is
`argocd repo add git@github.com:rjouhann/terraform-ansible-demo.git --ssh-private-key-path argocd/.kube/deploy-key`.)

## Exercise

1. Edit `helm/hello/values-staging.yaml` (`accent` or `replicas`). Commit and push (local mode: re-run as above).
2. `kubectl -n argocd get applications -w` shows the sync; reload the page.
3. Revert the change the same way and watch it come back.

## The Argo CD web UI

```bash
kubectl -n argocd port-forward svc/argocd-server 8080:443    # then open https://localhost:8080
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
```

Log in as `admin` with that password (the second command only displays it in your terminal).
