#!/usr/bin/env bash

set -euo pipefail

if [ -z "${BACKEND_TAG:-}" ] && [ -z "${FRONTEND_TAG:-}" ]; then
  echo "error: set BACKEND_TAG and/or FRONTEND_TAG to the version you want" >&2
  echo "       list prior tags with: aws ecr list-images --repository-name sunibgram-backend" >&2
  exit 1
fi

exec "$(dirname "$0")/deploy.sh"
