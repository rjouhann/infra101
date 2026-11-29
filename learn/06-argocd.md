# 06. Argo CD: GitOps, the cluster pulls its state

> **You will learn:** what GitOps is, and how a cluster that pulls from Git corrects changes made by hand.
> **Time:** about 25 minutes · **Cost:** about 2 cents per hour (t3.small) · **Creates in AWS:** 1 larger EC2 instance running k3s and Argo CD, a security group with port 6443 for your IP, a DNS record

## Before you start
- `brew install kubectl`, and step [05 Helm](05-helm.md) done (same chart). Run `make down` for it first.
- Reference: [argocd/README.md](../argocd/README.md).
- **Why `ARGOCD_REPO=local`?** By default Argo CD pulls from GitHub, which needs the repo pushed (and a read-only key if private). `local` copies a snapshot of this folder, unsaved edits included, to a tiny Git server in the cluster. Nothing is pushed.

## Steps
1. **Deploy with the local snapshot.** Use the variable on every command that configures.
   ```bash
   ARGOCD_REPO=local make deploy ENV=staging TOOL=argocd
   ```
   **You should see:** `Waiting for the application to sync ...`, a table with `hello`, `Synced`, `Healthy`, then `Open http://<ip> (staging, argocd, repo: local)`.
2. **Point kubectl at the cluster.**
   ```bash
   export KUBECONFIG=argocd/.kube/staging.yaml
   ```
3. **Look at the Application.** It says: deploy the chart `helm/hello` from this repo.
   ```bash
   kubectl -n argocd get applications
   ```
   **You should see:** `hello   Synced   Healthy`.
4. **Open the page.** The footer says `argocd`.
   ```bash
   make url ENV=staging TOOL=argocd
   ```
5. **Change the state in "Git".** In `helm/hello/values-staging.yaml`, set `replicas: 2`, then publish a new snapshot:
   ```bash
   ARGOCD_REPO=local make configure ENV=staging TOOL=argocd
   kubectl get deploy hello
   ```
   **You should see:** `hello   2/2` after a few seconds. You pushed no command to the cluster: it pulled the change.
6. **Put it back.** Set `replicas: 1` and run `ARGOCD_REPO=local make configure ENV=staging TOOL=argocd`.

## Break it on purpose
1. Change the cluster by hand, against Git.
   ```bash
   kubectl scale deploy hello --replicas=5
   kubectl get deploy hello -w
   ```
   **You should see:** the count goes to 5, then self-heal brings it back to the value in Git. Stop with Ctrl-C.
2. Optional: open the web UI.
   ```bash
   kubectl -n argocd port-forward svc/argocd-server 8080:443
   ```
   Open https://localhost:8080 and log in as `admin`. The password is in `argocd-initial-admin-secret` (see the reference).

## What just happened
- With Helm you **pushed** (`helm upgrade` from your laptop). With Argo CD you **pulled**: an agent in the cluster watches Git and applies what it finds.
- That is **GitOps**. Git holds the desired state, so Git is the audit trail and `git revert` is the rollback.
- **Self-heal** undid your `kubectl scale`: the cluster follows Git, not the last person who typed a command. **Prune** deletes what you removed from Git.
- The chart is the same as step 05. Only the way it gets there changed.
- For GitHub mode, run `make deploy ENV=staging TOOL=argocd` with no variable. A private repo needs a read-only deploy key (see the [reference](../argocd/README.md)).

## In real life
- Each environment gets a folder or branch in Git. A merged pull request is a deployment, and approval happens on the pull request.
- The cluster needs no inbound access from CI: it reaches out to Git. That is safer than pushing credentials into a pipeline.
- Argo CD shows drift and health for hundreds of apps in one UI.
- Words to know: **GitOps**, **sync**, **self-heal**, **prune**, **Application**.

## Clean up
```bash
unset KUBECONFIG
make down ENV=staging TOOL=argocd
```
**You should see:** `Destroy complete!`

## Check yourself
1. How does GitOps differ from running `helm upgrade`?
2. What did self-heal do?
3. Why did we set `ARGOCD_REPO=local`?

<details><summary>Answers</summary>

1. The cluster pulls the state from Git, instead of you pushing a command to it.
2. It reverted the manual change to match Git.
3. To test with a snapshot of the folder, without pushing to GitHub.
</details>

Next: [07 Policy as code](07-policy.md).
