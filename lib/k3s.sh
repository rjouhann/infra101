# Shared by helm/run.sh and argocd/run.sh: put a small Kubernetes (k3s) on the instance and reach it
# from this laptop. Source it after setting ROOT (repo root), ENV_NAME and TOOL (helm or argocd).
# k3s is Kubernetes packed into one binary: fine for a lab, and it ships Traefik, an ingress controller.

SSH_OPTS=(-i "$SSH_KEY" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$ROOT/$TOOL/.known_hosts")
remote() { ssh "${SSH_OPTS[@]}" "$SSH_USER@$HOST_IP" "$@"; }

# A freshly launched instance may still be booting: retry SSH for up to 5 minutes.
wait_for_ssh() {
  echo "Waiting for SSH on $HOST_IP ..."
  for _ in $(seq 60); do
    remote true 2>/dev/null && break
    sleep 5
  done
  remote true
}

# Install k3s once. --tls-san adds the public IP to the API certificate, so kubectl works from here.
# --write-kubeconfig-mode 644 lets ec2-user read the kubeconfig that we copy next.
install_k3s() {
  remote "command -v k3s >/dev/null || curl -sfL https://get.k3s.io | sudo sh -s - --tls-san $HOST_IP --write-kubeconfig-mode 644"
}

# Copy the kubeconfig (it points to 127.0.0.1) and aim it at the public IP. Sets KUBECONFIG for the script.
fetch_kubeconfig() {
  mkdir -p "$ROOT/$TOOL/.kube"
  export KUBECONFIG="$ROOT/$TOOL/.kube/$ENV_NAME.yaml"
  remote cat /etc/rancher/k3s/k3s.yaml | sed "s/127.0.0.1/$HOST_IP/" > "$KUBECONFIG"
  chmod 600 "$KUBECONFIG"
}

# Wait for the node to be Ready and for Traefik (it receives port 80 and routes it to our Service).
wait_for_k3s() {
  echo "Waiting for the node and Traefik ..."
  until kubectl get nodes >/dev/null 2>&1; do sleep 5; done
  kubectl wait --for=condition=Ready node --all --timeout=300s
  until kubectl -n kube-system get deploy traefik >/dev/null 2>&1; do sleep 5; done
  kubectl -n kube-system rollout status deploy/traefik --timeout=300s
}
