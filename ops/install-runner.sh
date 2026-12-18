#!/bin/bash
# Install a GitHub Actions self-hosted runner on the k3s SERVER (run as root: `sudo -i`).
# It builds images and deploys; AWS access comes from the instance role (no keys in GitHub).
# Get the token: GitHub repo -> Settings -> Actions -> Runners -> New self-hosted runner (valid 1 h).
#
# usage: ops/install-runner.sh <registration-token>
set -euo pipefail
# shellcheck source=ops/lib.sh
source "$(dirname "$0")/lib.sh"

TOKEN="${1:-}"
[ -n "$TOKEN" ] && [ "$TOKEN" != "-h" ] || { sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
REPO_URL="https://github.com/AkamenYY/dv-madiyar-tokbergen-0814-campus-platform"

id runner >/dev/null 2>&1 || useradd -m -s /bin/bash runner
usermod -aG docker runner
apt-get install -y gh >/dev/null

# kubeconfig for the runner user
install -d -o runner -g runner -m 700 /home/runner/.kube
install -o runner -g runner -m 600 /etc/rancher/k3s/k3s.yaml /home/runner/.kube/config

VER=$(curl -fsSL https://api.github.com/repos/actions/runner/releases/latest | jq -r .tag_name | sed 's/^v//')
log "actions runner $VER"
install -d -o runner -g runner /home/runner/actions-runner
cd /home/runner/actions-runner
sudo -u runner curl -fsSL -o runner.tgz \
  "https://github.com/actions/runner/releases/download/v$VER/actions-runner-linux-x64-$VER.tar.gz"
sudo -u runner tar xzf runner.tgz
sudo -u runner ./config.sh --unattended --replace --url "$REPO_URL" --token "$TOKEN" \
  --name campus-k3s-server --labels campus
echo "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/snap/bin" | sudo -u runner tee .path >/dev/null
echo "KUBECONFIG=/home/runner/.kube/config" | sudo -u runner tee -a .env >/dev/null
./svc.sh install runner
./svc.sh start
log "runner installed; check GitHub -> Settings -> Actions -> Runners (status Idle)"
