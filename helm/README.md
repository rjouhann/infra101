# Helm

## Containers vs servers

Until now each tool configured a **server**: install nginx on it, copy the page. A **container** packs the app
and everything it needs into one image (here `nginx:1.27-alpine`), which runs the same anywhere. You no longer
configure the server, you tell a container platform which images to run.

## Kubernetes in 5 lines

- A **pod** is one running container (or a few that belong together).
- A **deployment** keeps N identical pods alive and replaces them when you change them.
- A **service** is a stable address in front of the pods, which come and go.
- An **ingress** routes outside HTTP traffic to a service (k3s ships Traefik for that).
- You describe all of it in YAML and Kubernetes makes reality match.

**k3s** is Kubernetes in one small binary, so one t3.small can run it. `run.sh` installs it over SSH.

## What Helm adds

Plain Kubernetes YAML is repetitive: staging and prod differ by a number and a colour. Helm turns it into a
**chart** (`hello/`: templates plus defaults in `values.yaml`). You give **values** (`values-staging.yaml`) and Helm
fills the templates. Installing a chart creates a **release** (`hello`). Every `helm upgrade` adds a numbered
revision, so you get a **history** and can **roll back**.

## Run

```bash
make deploy ENV=staging TOOL=helm   # Terraform, then k3s, then helm upgrade --install
export KUBECONFIG=helm/.kube/staging.yaml
kubectl get pods,svc,ingress
```

The page answers on the instance's IP, port 80. `run.sh` passes the page with `--set-file` and the facts of the
deployment (instance id, region ...) with `--set-string`. Re-run `make configure ENV=staging TOOL=helm` after any edit.

## Exercises

1. In `hello/values-staging.yaml` set `replicas: 3`, run `make configure ENV=staging TOOL=helm`, then `kubectl get pods`.
2. Change `accent`, run it again, reload the page: the colour changes. The checksum annotation in
   `deployment.yaml` is what makes the pods restart when the ConfigMap changes.
3. `helm history hello` lists the revisions. `helm rollback hello 1` goes back to the first one; look at the page.
4. `helm template hello helm/hello -f helm/hello/values-prod.yaml` prints the YAML Helm would send, without installing.
