#!/usr/bin/env bash
set -Eeuo pipefail

# RouteWell Group 1 end-to-end Azure deployments.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"

if [[ -f "${REPO_ROOT}/.env" ]]; then
  # shellcheck disable=SC1091
  set -a; source "${REPO_ROOT}/.env"; set +a
fi

: "${AZURE_SUBSCRIPTION_ID:?Set AZURE_SUBSCRIPTION_ID in .env or the environment}"
AZURE_RESOURCE_GROUP="${AZURE_RESOURCE_GROUP:-rg-routewell-capstone}"
AZURE_LOCATION="${AZURE_LOCATION:-eastus}"
ADMIN_USERNAME="${ADMIN_USERNAME:-azureuser}"
SSH_PUBLIC_KEY_PATH="${SSH_PUBLIC_KEY_PATH:-${HOME}/.ssh/id_ed25519.pub}"
VM_SIZE="${VM_SIZE:-Standard_F1als_v7}"
VM_IMAGE="${VM_IMAGE:-Ubuntu2204}"

VNET_NAME="vnet-routewell"
WEB_SUBNET="snet-web"
APP_SUBNET="snet-app"
DB_SUBNET="snet-db"
WEB_IP="10.10.0.4"
APP_IP="10.10.0.68"
DB_IP="10.10.0.36"

log() { printf '\n==> %s\n' "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

command -v az >/dev/null 2>&1 || die "Azure CLI (az) is required."
[[ -r "${SSH_PUBLIC_KEY_PATH}" ]] || die "SSH public key not found: ${SSH_PUBLIC_KEY_PATH}"

log "Checking Azure authentication and selecting the requested subscription"
az account show --output none >/dev/null 2>&1 || die "Not signed in. Run: az login --use-device-code"
az account set --subscription "${AZURE_SUBSCRIPTION_ID}"
ACTIVE_SUBSCRIPTION="$(az account show --query id --output tsv)"
[[ "${ACTIVE_SUBSCRIPTION}" == "${AZURE_SUBSCRIPTION_ID}" ]] || die "Azure subscription selection failed."

if [[ "$(az group exists --name "${AZURE_RESOURCE_GROUP}")" == "true" ]]; then
  EXISTING_RESOURCES="$(az resource list --resource-group "${AZURE_RESOURCE_GROUP}" --query '[].id' --output tsv)"
  if [[ -n "${EXISTING_RESOURCES}" ]]; then
    [[ "${RESUME_DEPLOYMENT:-false}" == "true" ]] || die "Resource group ${AZURE_RESOURCE_GROUP} already contains resources; refusing to overwrite it. Set RESUME_DEPLOYMENT=true only to recover this script's partial deployment."
    log "Resuming the explicitly approved partial deployment in ${AZURE_RESOURCE_GROUP}"
  else
    log "Reusing existing empty resource group ${AZURE_RESOURCE_GROUP}"
  fi
else
  log "Creating resource group ${AZURE_RESOURCE_GROUP} in ${AZURE_LOCATION}"
  az group create \
    --name "${AZURE_RESOURCE_GROUP}" \
    --location "${AZURE_LOCATION}" \
    --tags project=RouteWell environment=capstone managed-by=azure-cli \
    --output none
fi

log "Creating the three subnet NSGs"
for nsg in nsg-web nsg-app nsg-db; do
  az network nsg create \
    --resource-group "${AZURE_RESOURCE_GROUP}" \
    --name "${nsg}" \
    --location "${AZURE_LOCATION}" \
    --output none
  az network nsg wait \
    --resource-group "${AZURE_RESOURCE_GROUP}" \
    --name "${nsg}" \
    --created \
    --interval 5 \
    --timeout 120
done

add_rule() {
  local nsg="$1" name="$2" priority="$3" direction="$4" access="$5"
  local protocol="$6" source="$7" destination="$8" destination_port="$9"
  local attempt
  for attempt in 1 2 3; do
    if az network nsg rule create \
      --resource-group "${AZURE_RESOURCE_GROUP}" \
      --nsg-name "${nsg}" \
      --name "${name}" \
      --priority "${priority}" \
      --direction "${direction}" \
      --access "${access}" \
      --protocol "${protocol}" \
      --source-address-prefixes "${source}" \
      --source-port-ranges '*' \
      --destination-address-prefixes "${destination}" \
      --destination-port-ranges "${destination_port}" \
      --output none; then
      return 0
    fi
    [[ "${attempt}" -lt 3 ]] || return 1
    printf 'Retrying NSG rule %s after Azure propagation delay (attempt %s/3)...\n' "${name}" "$((attempt + 1))"
    sleep 5
  done
}

log "Creating exactly the 11 Phase 0 user-defined NSG rules"
add_rule nsg-web Allow-Internet-HTTP-Inbound 100 Inbound Allow Tcp Internet 10.10.0.0/27 80
add_rule nsg-web Deny-VNet-Inbound 200 Inbound Deny '*' VirtualNetwork 10.10.0.0/27 '*'
add_rule nsg-web Allow-Web-To-App-Outbound 100 Outbound Allow Tcp 10.10.0.0/27 10.10.0.64/26 3000
add_rule nsg-web Deny-Web-To-VNet-Outbound 200 Outbound Deny '*' 10.10.0.0/27 VirtualNetwork '*'

add_rule nsg-app Allow-Web-To-App-Inbound 100 Inbound Allow Tcp 10.10.0.0/27 10.10.0.64/26 3000
add_rule nsg-app Deny-VNet-Inbound 200 Inbound Deny '*' VirtualNetwork 10.10.0.64/26 '*'
add_rule nsg-app Allow-App-To-DB-Outbound 100 Outbound Allow Tcp 10.10.0.64/26 10.10.0.32/28 5432
add_rule nsg-app Deny-App-To-VNet-Outbound 200 Outbound Deny '*' 10.10.0.64/26 VirtualNetwork '*'

add_rule nsg-db Allow-App-To-DB-Inbound 100 Inbound Allow Tcp 10.10.0.64/26 10.10.0.32/28 5432
add_rule nsg-db Deny-VNet-Inbound 200 Inbound Deny '*' VirtualNetwork 10.10.0.32/28 '*'
add_rule nsg-db Deny-DB-To-VNet-Outbound 200 Outbound Deny '*' 10.10.0.32/28 VirtualNetwork '*'

log "Creating VNet 10.10.0.0/16 and the approved right-sized subnets"
az network vnet create \
  --resource-group "${AZURE_RESOURCE_GROUP}" \
  --name "${VNET_NAME}" \
  --location "${AZURE_LOCATION}" \
  --address-prefixes 10.10.0.0/16 \
  --output none

# Explicit nonprivate outbound is required for apt bootstrap on new VNets after March 31, 2026.
# It adds no inbound public endpoint.
az network vnet subnet create --resource-group "${AZURE_RESOURCE_GROUP}" --vnet-name "${VNET_NAME}" --name "${WEB_SUBNET}" --address-prefixes 10.10.0.0/27 --network-security-group nsg-web --default-outbound-access true --output none
az network vnet subnet create --resource-group "${AZURE_RESOURCE_GROUP}" --vnet-name "${VNET_NAME}" --name "${APP_SUBNET}" --address-prefixes 10.10.0.64/26 --network-security-group nsg-app --default-outbound-access true --output none
az network vnet subnet create --resource-group "${AZURE_RESOURCE_GROUP}" --vnet-name "${VNET_NAME}" --name "${DB_SUBNET}" --address-prefixes 10.10.0.32/28 --network-security-group nsg-db --default-outbound-access true --output none

log "Creating the Standard static public IP for the Web VM only"
az network public-ip create \
  --resource-group "${AZURE_RESOURCE_GROUP}" \
  --name pip-routewell-web \
  --location "${AZURE_LOCATION}" \
  --sku Standard \
  --allocation-method Static \
  --version IPv4 \
  --output none

log "Creating NICs with the approved static private addresses"
az network nic create --resource-group "${AZURE_RESOURCE_GROUP}" --name nic-routewell-web --location "${AZURE_LOCATION}" --vnet-name "${VNET_NAME}" --subnet "${WEB_SUBNET}" --private-ip-address "${WEB_IP}" --public-ip-address pip-routewell-web --output none
az network nic create --resource-group "${AZURE_RESOURCE_GROUP}" --name nic-routewell-app --location "${AZURE_LOCATION}" --vnet-name "${VNET_NAME}" --subnet "${APP_SUBNET}" --private-ip-address "${APP_IP}" --output none
az network nic create --resource-group "${AZURE_RESOURCE_GROUP}" --name nic-routewell-db --location "${AZURE_LOCATION}" --vnet-name "${VNET_NAME}" --subnet "${DB_SUBNET}" --private-ip-address "${DB_IP}" --output none

create_vm() {
  local vm_name="$1" nic_name="$2" cloud_init="$3"
  az vm create \
    --resource-group "${AZURE_RESOURCE_GROUP}" \
    --name "${vm_name}" \
    --location "${AZURE_LOCATION}" \
    --nics "${nic_name}" \
    --image "${VM_IMAGE}" \
    --size "${VM_SIZE}" \
    --admin-username "${ADMIN_USERNAME}" \
    --ssh-key-values "${SSH_PUBLIC_KEY_PATH}" \
    --authentication-type ssh \
    --custom-data "${cloud_init}" \
    --os-disk-size-gb 30 \
    --storage-sku Standard_LRS \
    --output none
}

log "Provisioning one Ubuntu Linux VM in each tier"
create_vm vm-routewell-web nic-routewell-web "${SCRIPT_DIR}/cloud-init/web.yaml"
create_vm vm-routewell-app nic-routewell-app "${SCRIPT_DIR}/cloud-init/app.yaml"
create_vm vm-routewell-db nic-routewell-db "${SCRIPT_DIR}/cloud-init/db.yaml"

PUBLIC_IP="$(az network public-ip show --resource-group "${AZURE_RESOURCE_GROUP}" --name pip-routewell-web --query ipAddress --output tsv)"

log "Deployment complete"
printf 'Resource group: %s\nWeb public URL: http://%s\n' "${AZURE_RESOURCE_GROUP}" "${PUBLIC_IP}"
printf 'Next: run scripts/verify.sh, then capture the terminal and browser evidence described in screenshots/README.md.\n'
