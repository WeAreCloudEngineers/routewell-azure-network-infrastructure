#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"

if [[ -f "${REPO_ROOT}/.env" ]]; then
  # shellcheck disable=SC1091
  set -a; source "${REPO_ROOT}/.env"; set +a
fi

: "${AZURE_SUBSCRIPTION_ID:?Set AZURE_SUBSCRIPTION_ID in .env or the environment}"
AZURE_RESOURCE_GROUP="${AZURE_RESOURCE_GROUP:-rg-routewell-capstone}"

az account set --subscription "${AZURE_SUBSCRIPTION_ID}"
[[ "$(az account show --query id --output tsv)" == "${AZURE_SUBSCRIPTION_ID}" ]] || { echo "Subscription mismatch" >&2; exit 1; }

RESOURCE_ID="$(az group show --name "${AZURE_RESOURCE_GROUP}" --query id --output tsv 2>/dev/null || true)"
if [[ -z "${RESOURCE_ID}" ]]; then
  printf 'Resource group %s does not exist; nothing to delete.\n' "${AZURE_RESOURCE_GROUP}"
  exit 0
fi

printf 'This permanently deletes resource group %s and every resource in it.\n' "${AZURE_RESOURCE_GROUP}"
read -r -p "Type the exact resource group name to continue: " CONFIRMATION
[[ "${CONFIRMATION}" == "${AZURE_RESOURCE_GROUP}" ]] || { echo "Teardown cancelled."; exit 1; }

az group delete --name "${AZURE_RESOURCE_GROUP}" --yes --no-wait
printf 'Deletion requested. Track it with: az group wait --deleted --name %s\n' "${AZURE_RESOURCE_GROUP}"
