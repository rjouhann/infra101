# 05. Helm: containers on Kubernetes

> **You will learn:** what a container, a pod and a Helm chart are, and how releases, history and rollback work.
> **Time:** about 20 minutes · **Cost:** about 2 cents per hour (t3.small) · **Creates in AWS:** 1 larger EC2 instance (20 GB disk) running k3s (small Kubernetes), a security group that also opens port 6443 to your IP, a DNS record

## Before you start
- `brew install kubectl helm` (the script installs them if missing).
- Step [04 Packer](04-packer.md) done, and `make down` run.
- Reference: [helm/README.md](../helm/README.md).

## Steps
1. **Deploy.** The script installs k3s on the instance, then installs the chart from your laptop.
   ```bash
   make deploy ENV=staging TOOL=helm
   ```
   **You should see:** `Waiting for the node and Traefik ...`, then `STATUS: deployed` and `Release hello installed (1 replica(s), configured by helm).`
2. **Point kubectl at the cluster.** The script saved a kubeconfig.
   ```bash
   export KUBECONFIG=helm/.kube/staging.yaml
   ```
3. **Look at what runs.**
   ```bash
   kubectl get pods,svc,ingress
   ```
   **You should see:** one pod `hello-...` `1/1 Running`, a service `hello` and an ingress `hello`.
4. **Open the page.** The footer says `helm`.
   ```bash
   make url ENV=staging TOOL=helm
   ```
5. **See the YAML Helm builds.** Nothing is installed.
   ```bash
   helm template hello helm/hello -f helm/hello/values-prod.yaml | head -40
   ```
   **You should see:** plain Kubernetes YAML with the prod values filled in.
6. **Scale to three copies.** In `helm/hello/values-staging.yaml`, set `replicas: 3`, then:
   ```bash
   make configure ENV=staging TOOL=helm
   kubectl get pods
   ```
   **You should see:** three `hello-...` pods.
7. **Read the history, then roll back.**
   ```bash
   helm history hello
   helm rollback hello 1
   kubectl get pods
   ```
   **You should see:** two revisions, then `Rollback was a success! Happy Helming!` and one pod again.

## Break it on purpose
1. Set `accent` in `helm/hello/values-staging.yaml` to `"#2BB673"` and run `make configure ENV=staging TOOL=helm`.
   **You should see:** a new revision and restarting pods. Reload the page: new colour.
2. Put the old value back and run `make configure ENV=staging TOOL=helm`.

## What just happened
- Earlier tools configured a **server**. Here you described a **container**: an app and its dependencies in one image (`nginx:1.27-alpine`).
- A **pod** runs the container. A **deployment** keeps the wanted number of pods alive. A **service** gives them one stable address. An **ingress** brings outside traffic in.
- **Helm** packages this YAML as a **chart** with values per environment. Installing it creates a **release**. Each change is a **revision** you can roll back.
- Like Ansible, Helm **pushes**. Unlike Ansible, you declare the end state and Kubernetes keeps it true, restarting pods that die.

## In real life
- Real clusters have many machines (EKS, GKE, AKS) shared by many apps, not one k3s node.
- Teams keep one chart and one values file per environment.
- A pipeline usually runs Helm, not a laptop. Step 06 lets the cluster pull instead.
- Words to know: **chart**, **release**, **values**, **rollback**.

## Clean up
```bash
unset KUBECONFIG
make down ENV=staging TOOL=helm
```
**You should see:** `Destroy complete!`

## Check yourself
1. What is the difference between a pod and a deployment?
2. What is a Helm release?
3. How did you go back to the first version?

<details><summary>Answers</summary>

1. A pod is one running copy. A deployment keeps the wanted number of pods alive and replaces them.
2. One installed copy of a chart, with a numbered history of revisions.
3. `helm rollback hello 1`.
</details>

Next: [06 Argo CD](06-argocd.md).
