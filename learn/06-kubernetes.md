# 06. Kubernetes: Helm pushes, Argo CD pulls

Day 1: configure. You need a server from 01a (here `make deploy` creates a bigger one running k3s, a small Kubernetes).

> **You will learn:** containers, pods and Helm releases, then GitOps: a cluster that pulls its state from Git.
> **Time:** about 30 minutes · **Cost:** about 2 cents per hour (t3.small) · **Creates in AWS:** 1 EC2 instance (20 GB) running k3s, a security group that also opens port 6443 to your IP, a DNS record (one tool at a time)

## Before you start
- `brew install kubectl helm`. Step [05 Packer](05-packer.md) done, and `make down` run.
- References: [helm/README.md](../helm/README.md), [argocd/README.md](../argocd/README.md).

## Steps
### Helm (push)
1. **Deploy.** The script installs k3s, then the chart from your laptop.
   ```bash
   make deploy ENV=staging TOOL=helm
   ```
   <details><summary>What make runs</summary>

   ```bash
   export TF_VAR_config_tool=helm   # terraform apply as in 01a, then ./helm/run.sh staging:
   . hosts/staging.env
   ssh $SSH_USER@$HOST_IP 'curl -sfL https://get.k3s.io | sudo sh -s - --tls-san '$HOST_IP' --write-kubeconfig-mode 644'   # k3s, once
   ssh $SSH_USER@$HOST_IP cat /etc/rancher/k3s/k3s.yaml | sed "s/127.0.0.1/$HOST_IP/" > helm/.kube/staging.yaml; export KUBECONFIG=$PWD/helm/.kube/staging.yaml
   helm upgrade --install hello helm/hello -f helm/hello/values-staging.yaml --set-file page=app/index.html \
     --set-string config.env=$LAB_ENV --set-string config.fqdn="$LAB_FQDN" --wait --timeout 5m   # plus config.instanceId, instanceType, region, deployedAt
   ```
   </details>

   **You should see:** `STATUS: deployed` and `Release hello installed (1 replica(s), configured by helm).`
2. **Point kubectl at the cluster.** `kubectl` and `helm` run on your laptop, not on the server. They read the
   cluster's address and credentials from a kubeconfig file. `make deploy` copied it from the server
   (`/etc/rancher/k3s/k3s.yaml`) to `helm/.kube/staging.yaml`, but the `KUBECONFIG` it set ended with `make`.
   Set it in your own terminal (each new terminal tab needs it again):
   ```bash
   export KUBECONFIG=$PWD/helm/.kube/staging.yaml
   kubectl get nodes
   ```
   **You should see:** one node `ip-...` `Ready` `control-plane`. Without the export, `kubectl` uses
   `~/.kube/config`: with OrbStack that is OrbStack's own local cluster (context `orbstack`), so you see its
   resources or `No resources found`; with no file it fails with `connection refused` on `localhost:8080`. The
   server's API answers on port 6443, open to your IP only.
3. **Look at what runs.**
   ```bash
   kubectl get pods,svc,ingress
   ```
   **You should see:** one pod `hello-...` `1/1 Running`, a service and an ingress. `make url ENV=staging TOOL=helm` shows the page, footer `helm`.
4. **Scale to three.** Set `replicas: 3` in `helm/hello/values-staging.yaml`, then:
   ```bash
   make configure ENV=staging TOOL=helm
   kubectl get pods
   ```
   **You should see:** three `hello-...` pods.
5. **History and rollback.**
   ```bash
   helm history hello
   helm rollback hello 1
   ```
   **You should see:** two revisions, then `Rollback was a success! Happy Helming!`.

### Argo CD (pull)
6. **Switch.** Set `replicas` back to 1, then:
   ```bash
   unset KUBECONFIG
   make down ENV=staging TOOL=helm
   ARGOCD_REPO=local make deploy ENV=staging TOOL=argocd
   export KUBECONFIG=$PWD/argocd/.kube/staging.yaml   # a new cluster, so a new kubeconfig
   ```
   <details><summary>What make runs</summary>

   ```bash
   export TF_VAR_config_tool=argocd ARGOCD_REPO=local   # terraform apply as in 01a, then ./argocd/run.sh staging:
   # k3s and kubeconfig as in helm above, then:
   kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.3/manifests/install.yaml
   kubectl apply -f argocd/git-server.yaml   # local mode only: a Git server inside the cluster, fed with a copy of this folder
   kubectl apply -f - <<< '<Application "hello": repo, path helm/hello, parameters from hosts/staging.env>'   # see argocd/run.sh
   kubectl -n argocd get applications   # wait for Synced/Healthy
   ```
   </details>

   **You should see:** a table with `hello`, `Synced`, `Healthy`, then `Open http://<ip> (staging, argocd, repo: local)`.

   **Where is "Git"?** Argo CD only reads from a Git repository. Normally that is GitHub, and you change the
   desired state with a commit and a push. To keep this lab off GitHub, `ARGOCD_REPO=local` gives Argo CD its own
   small Git server instead:

   ```
   your laptop                        the server (k3s)
   ───────────                        ────────────────────────────────────────────────
   this folder ──snapshot──ssh──>     /srv/git/repo.git ──> pod git-server ──> Argo CD
   (one commit,                       (a bare repo on      (git daemon,        (reads helm/hello,
    saved or not)                      the server's disk)   port 9418)          syncs the cluster)
   ```

   - **The snapshot.** `make` copies every file of this folder that Git would see, committed or not (git-ignored
     files stay out). It makes a throwaway repo with one commit, "snapshot of the working folder", and replaces
     `/srv/git/repo.git` on the server with it. Your own repo and its history are not touched.
   - **The Git server.** `argocd/git-server.yaml` runs `git daemon` in a pod that reads `/srv/git`. A Service
     names it `git://git-server.argocd.svc/repo.git` inside the cluster. Nothing outside the cluster reaches it.
   - **The Application.** `argocd/run.sh` tells Argo CD: "deploy the chart in `helm/hello` from that repo, branch
     `main`, with `values-staging.yaml`, and keep the cluster that way". Argo CD checks the repo every 3 minutes.
     `make` also asks it to check now.

   So in this lab, **saving a file and running `ARGOCD_REPO=local make configure` is the "commit and push"**. Use
   `ARGOCD_REPO=local` on every Argo CD command: without it, `make` points Argo CD at GitHub.
7. **Open the Argo CD UI.** Argo CD has a web UI. It is not published on the internet, so forward it to your
   laptop. Leave this command running:
   ```bash
   kubectl -n argocd port-forward svc/argocd-server 8080:443
   ```
   In a second terminal, set `KUBECONFIG` again (step 6), then print the password (it stays in your terminal):
   ```bash
   kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
   ```
   Open https://localhost:8080, accept the self-signed certificate warning, log in as `admin` with that password.
   **You should see:** the app `hello`, `Healthy` and `Synced`. Click it: the tree shows the deployment, its
   replica set, pod, service and ingress. Keep the page open for the next steps.
8. **Change the state in "Git".** In `helm/hello/values-staging.yaml`, set `replicas: 2`, save, then:
   ```bash
   ARGOCD_REPO=local make configure ENV=staging TOOL=argocd
   kubectl get deploy hello
   ```
   **You should see:** `hello   2/2` after a few seconds. In the UI, a second pod appears, and **History and
   rollback** shows the new commit. You sent no command to the deployment: Argo CD read the new snapshot and changed
   the cluster itself.

## Break it on purpose
1. Change the cluster by hand, against Git.
   ```bash
   kubectl scale deploy hello --replicas=5
   kubectl get deploy hello -w
   ```
   **You should see:** the count goes to 5, then self-heal brings it back to the value in Git. Stop with Ctrl-C.
   In the UI, extra pods appear and are deleted within seconds.
2. Put `replicas: 1` back and run `ARGOCD_REPO=local make configure ENV=staging TOOL=argocd`.

## What just happened
- You described a **container** (an app and its dependencies in one image). A **pod** runs it, a **deployment** keeps the wanted count alive, a **service** gives one stable address, an **ingress** brings traffic in.
- **Helm** packages that YAML as a **chart**. Installing it makes a **release**, and each change is a **revision** you can roll back. Helm **pushes** from your laptop.
- **Argo CD** runs in the cluster and **pulls** from Git. That is **GitOps**: Git is the desired state and the audit trail, and `git revert` is the rollback.
- **Self-heal** undid your `kubectl scale`: the cluster follows Git, not the last person who typed a command. **Prune** deletes what you removed from Git.
- For GitHub mode, push your changes to your fork, then run `make deploy ENV=staging TOOL=argocd` with no `ARGOCD_REPO`. Argo CD reads the `origin` remote of your clone. A private repo needs a read-only deploy key and `ARGOCD_REPO_URL` (see the [reference](../argocd/README.md)).

## In real life
- Real clusters have many machines (EKS, GKE, AKS) shared by many apps. A pipeline runs Helm, not a laptop.
- With GitOps each environment has a folder or branch. A merged pull request is a deployment, and the cluster needs no inbound access from CI.
- Words to know: **chart**, **release**, **sync**, **self-heal**, **Application**.

## Clean up
Stop the port-forward with Ctrl-C, then:
```bash
unset KUBECONFIG
make down ENV=staging TOOL=argocd
```
**You should see:** `Destroy complete!`

## Check yourself
1. What is the difference between a pod and a deployment?
2. How does GitOps differ from `helm upgrade`?
3. What did self-heal do?

<details><summary>Answers</summary>

1. A pod is one running copy. A deployment keeps the wanted number of pods alive and replaces them.
2. The cluster pulls the state from Git, instead of you pushing a command to it.
3. It reverted the manual change to match Git.
</details>

Next: [07 Operate](07-operate.md).
