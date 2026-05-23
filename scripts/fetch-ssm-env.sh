#!/usr/bin/env bash

set -euo pipefail

ETC_DIR="/etc/sunibgram"
AWS_REGION="${AWS_REGION:-ap-southeast-3}"

write_env_file() {
  local component="$1"
  local prefix="/sunibgram/prod/${component}/"
  local out="${ETC_DIR}/${component}.env"

  echo "==> Writing ${out} from SSM ${prefix}*"
  : >"${out}.tmp"

  local next_token=""
  while :; do
    if [ -z "${next_token}" ]; then
      resp="$(aws ssm get-parameters-by-path \
        --path "${prefix}" \
        --with-decryption \
        --recursive \
        --region "${AWS_REGION}" \
        --output json)"
    else
      resp="$(aws ssm get-parameters-by-path \
        --path "${prefix}" \
        --with-decryption \
        --recursive \
        --region "${AWS_REGION}" \
        --starting-token "${next_token}" \
        --output json)"
    fi

    echo "${resp}" | jq -r --arg prefix "${prefix}" \
      '.Parameters[] | "\(.Name | sub($prefix; ""))=\(.Value)"' >>"${out}.tmp"

    next_token="$(echo "${resp}" | jq -r '.NextToken // empty')"
    [ -z "${next_token}" ] && break
  done

  chmod 640 "${out}.tmp"
  mv "${out}.tmp" "${out}"
}

mkdir -p "${ETC_DIR}"
chmod 750 "${ETC_DIR}"

write_env_file backend
write_env_file frontend

echo "==> SSM env fetch complete."
