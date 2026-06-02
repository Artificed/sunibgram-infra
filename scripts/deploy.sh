#!/usr/bin/env bash

set -euo pipefail

ETC_DIR="/etc/sunibgram"
COMPOSE_DIR="/opt/sunibgram-infra/deploy/compose"
FETCH_ENV_SCRIPT="/opt/sunibgram-infra/scripts/fetch-ssm-env.sh"
AWS_REGION="${AWS_REGION:-ap-southeast-3}"

if [ -z "${BACKEND_TAG:-}" ] && [ -z "${FRONTEND_TAG:-}" ]; then
  echo "error: set BACKEND_TAG and/or FRONTEND_TAG" >&2
  exit 1
fi

NEW_BACKEND_TAG="${BACKEND_TAG:-}"
NEW_FRONTEND_TAG="${FRONTEND_TAG:-}"

source "${ETC_DIR}/stack.env"

BACKEND_TAG="${NEW_BACKEND_TAG:-${BACKEND_TAG}}"
FRONTEND_TAG="${NEW_FRONTEND_TAG:-${FRONTEND_TAG}}"

echo "==> Refreshing ECR docker login"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
ECR_REGISTRY="${ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
aws ecr get-login-password --region "${AWS_REGION}" |
  docker login --username AWS --password-stdin "${ECR_REGISTRY}"

echo "==> Writing ${ETC_DIR}/stack.env"
sudo tee "${ETC_DIR}/stack.env" >/dev/null <<EOF
ECR_REGISTRY=${ECR_REGISTRY}
BACKEND_REPO=${BACKEND_REPO}
FRONTEND_REPO=${FRONTEND_REPO}
BACKEND_TAG=${BACKEND_TAG}
FRONTEND_TAG=${FRONTEND_TAG}
DOMAIN=${DOMAIN}
LE_EMAIL=${LE_EMAIL}
EOF

echo "==> Pulling new images"
cd "${COMPOSE_DIR}"
sudo docker compose --env-file "${ETC_DIR}/stack.env" pull backend frontend

echo "==> Refreshing app env vars from SSM"
sudo "${FETCH_ENV_SCRIPT}"

echo "==> Recreating containers"
sudo systemctl restart sunibgram.service

echo "==> Deploy complete."
