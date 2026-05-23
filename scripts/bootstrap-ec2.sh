#!/usr/bin/env bash

set -euo pipefail

REPO_URL="${REPO_URL:-https://github.com/Artificed/sunibgram-infra.git}"
REPO_DIR="/opt/sunibgram-infra"
ETC_DIR="/etc/sunibgram"
AWS_REGION="${AWS_REGION:-ap-southeast-3}"
DOMAIN="${DOMAIN:-sunibgram.com}"
LE_EMAIL="${LE_EMAIL:?LE_EMAIL env var required for Let's Encrypt registration}"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
ECR_REGISTRY="${ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

echo "==> Installing git"
sudo dnf install -y git

echo "==> Cloning infra repo to ${REPO_DIR}"
if [ ! -d "${REPO_DIR}" ]; then
  sudo git clone "${REPO_URL}" "${REPO_DIR}"
else
  sudo git -C "${REPO_DIR}" pull
fi

echo "==> Creating ${ETC_DIR}"
sudo mkdir -p "${ETC_DIR}"
sudo chmod 750 "${ETC_DIR}"

echo "==> Writing stack.env (image tags + registry + domain + LE email)"
sudo tee "${ETC_DIR}/stack.env" >/dev/null <<EOF
ECR_REGISTRY=${ECR_REGISTRY}
BACKEND_REPO=sunibgram-backend
FRONTEND_REPO=sunibgram-frontend
BACKEND_TAG=${BACKEND_TAG:-latest}
FRONTEND_TAG=${FRONTEND_TAG:-latest}
DOMAIN=${DOMAIN}
LE_EMAIL=${LE_EMAIL}
EOF
sudo chmod 640 "${ETC_DIR}/stack.env"

echo "==> Fetching app env vars from SSM"
sudo "${REPO_DIR}/scripts/fetch-ssm-env.sh"

echo "==> Logging docker into ECR"
aws ecr get-login-password --region "${AWS_REGION}" |
  sudo docker login --username AWS --password-stdin "${ECR_REGISTRY}"

echo "==> Installing systemd unit"
sudo cp "${REPO_DIR}/deploy/systemd/sunibgram.service" /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable sunibgram.service

echo "==> Done. Next:"
echo "    1. DOMAIN=${DOMAIN} LE_EMAIL=${LE_EMAIL} ${REPO_DIR}/scripts/setup-tls.sh"
echo "    2. sudo systemctl start sunibgram"
