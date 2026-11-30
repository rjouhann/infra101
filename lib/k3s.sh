# shellcheck shell=bash
# Shared by helm/run.sh and argocd/run.sh (they source lib/run.sh first for show, run, show_ssh): put a small Kubernetes (k3s) on the instance and reach it
# from this laptop. Source it after setting ROOT (repo root), ENV_NAME and TOOL (helm or argocd).
# k3s is Kubernetes packed into one binary: fine for a lab, and it ships Traefik, an ingress controller.

SSH_OPTS=(-i "$SSH_KEY" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$ROOT/$TOOL/.known_hosts")
remote() { show_ssh "$@"; ssh "${SSH_OPTS[@]}" "$SSH_USER@$HOST_IP" "$@"; }
remote_q() { ssh "${SSH_OPTS[@]}" "$SSH_USER@$HOST_IP" "$@"; }   # no printing: used while retrying

# A freshly launched instance may still be booting: retry SSH for up to 5 minutes.
wait_for_ssh() {
  echo "Waiting for SSH on $HOST_IP ..."
  show_ssh true "(retried every 5 seconds)"
  for _ in $(seq 60); do
    remote_q true 2>/dev/null && break
    sleep 5
  done
  remote_q true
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
  show "ssh $SSH_USER@$HOST_IP cat /etc/rancher/k3s/k3s.yaml | sed s/127.0.0.1/$HOST_IP/ > $KUBECONFIG"
  remote_q cat /etc/rancher/k3s/k3s.yaml | sed "s/127.0.0.1/$HOST_IP/" > "$KUBECONFIG"
  show "export KUBECONFIG=$KUBECONFIG"
  chmod 600 "$KUBECONFIG"
}

# Wait for the node to be Ready and for Traefik (it receives port 80 and routes it to our Service).
wait_for_k3s() {
  echo "Waiting for the node and Traefik ..."
  show "kubectl get nodes (retried every 5 seconds until the API answers)"
  until kubectl get nodes >/dev/null 2>&1; do sleep 5; done
  run kubectl wait --for=condition=Ready node --all --timeout=300s
  show "kubectl -n kube-system get deploy traefik (retried until it exists)"
  until kubectl -n kube-system get deploy traefik >/dev/null 2>&1; do sleep 5; done
  run kubectl -n kube-system rollout status deploy/traefik --timeout=300s
}
