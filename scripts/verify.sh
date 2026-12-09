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
EVIDENCE_DIR="${REPO_ROOT}/screenshots/command-output"
mkdir -p "${EVIDENCE_DIR}"

az account set --subscription "${AZURE_SUBSCRIPTION_ID}"

run_test() {
  local vm="$1" evidence_name="$2" command_text="$3"
  printf '\n==> %s on %s\n' "${evidence_name}" "${vm}"
  az vm run-command invoke \
    --resource-group "${AZURE_RESOURCE_GROUP}" \
    --name "${vm}" \
    --command-id RunShellScript \
    --scripts "cloud-init status --wait >/dev/null; ${command_text}" \
    --query 'value[0].message' \
    --output tsv | tee "${EVIDENCE_DIR}/${evidence_name}.txt"
}

run_test vm-routewell-web web-to-app-success \
  "curl --fail --show-error --max-time 5 http://10.10.0.68:3000/health && echo 'PASS: Web -> App TCP 3000 is allowed'"

run_test vm-routewell-app app-to-db-success \
  "if timeout 5 bash -c '</dev/tcp/10.10.0.36/5432'; then echo 'PASS: App -> DB TCP 5432 is allowed'; else echo 'FAIL: App -> DB TCP 5432 did not connect'; exit 1; fi"

run_test vm-routewell-web web-to-db-blocked \
  "if timeout 5 bash -c '</dev/tcp/10.10.0.36/5432'; then echo 'FAIL: Web -> DB TCP 5432 unexpectedly connected'; exit 1; else echo 'PASS: Web -> DB TCP 5432 is blocked as designed'; fi"

printf '\nAll three required connectivity checks passed. Raw command output is in %s.\n' "${EVIDENCE_DIR}"
