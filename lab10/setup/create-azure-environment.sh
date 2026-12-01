#!/usr/bin/env bash
# Lab 10 facilitator: creates the Azure environment of the capstone from nothing.
#
#   1. Reads the signed-in subscription and tenant.
#   2. Registers the resource providers used by the capstone (AKS, Log Analytics, monitoring).
#   3. Shows the vCPU quota for the node size Standard_D2as_v5.
#   4. Creates the resource group rg-<facilitator>-usa.
#   5. Creates the service principal sp-devops-<facilitator> with Contributor on that
#      resource group only.
#   6. Creates the storage account for the Terraform state (versioning on, container tfstate).
#   7. Writes the values file ~/.devops-capstone.env (permissions 600) with the IDs and the
#      client secret. The secret is never printed on the screen.
#
# The signed-in account needs:
#   - Owner on the subscription, or Contributor plus Role Based Access Control Administrator
#     (or User Access Administrator), to create the group, register providers, and assign the role
#   - permission to create app registrations in Microsoft Entra ID
#
# Usage (Git Bash on Windows, Terminal on macOS, or a Linux shell):
#   az login
#   az account set --subscription "<subscription-id>"
#   export FACILITATOR=jdoe            # 3 to 10 lowercase letters or numbers
#   bash create-azure-environment.sh
#
# Running the script again reuses the resource group and the state storage account,
# and creates a new client secret for the service principal.
set -euo pipefail

# Git Bash on Windows converts arguments that start with "/" (resource IDs) into Windows paths.
export MSYS_NO_PATHCONV=1

# Azure CLI on Windows can end each output line with a carriage return; remove it.
azv() { az "$@" | tr -d '\r'; }

: "${FACILITATOR:?Set FACILITATOR first, for example: export FACILITATOR=jdoe}"
if ! [[ "$FACILITATOR" =~ ^[a-z0-9]{3,10}$ ]]; then
  echo "FACILITATOR must be 3 to 10 lowercase letters or numbers, for example jdoe." >&2
  exit 1
fi

LOCATION="${LOCATION:-southcentralus}"
NODE_FAMILY="${NODE_FAMILY:-standardDASv5Family}"   # vCPU family of Standard_D2as_v5
RG="rg-${FACILITATOR}-usa"
SP_NAME="sp-devops-${FACILITATOR}"
VALUES_FILE="${VALUES_FILE:-$HOME/.devops-capstone.env}"
PROVIDERS=(Microsoft.ContainerService Microsoft.OperationalInsights Microsoft.Insights
           Microsoft.Storage Microsoft.Network Microsoft.Compute)

echo "== 1. Subscription"
SUBSCRIPTION_ID=$(azv account show --query id -o tsv)
TENANT_ID=$(azv account show --query tenantId -o tsv)
echo "   $(azv account show --query name -o tsv) ($SUBSCRIPTION_ID)"
echo "   Signed in as $(azv account show --query user.name -o tsv)"

echo "== 2. Resource providers"
for rp in "${PROVIDERS[@]}"; do
  state=$(azv provider show --namespace "$rp" --query registrationState -o tsv)
  if [ "$state" != "Registered" ]; then
    echo "   Registering $rp (this can take a few minutes)..."
    az provider register --namespace "$rp" --wait --output none
  fi
  echo "   $rp: Registered"
done

echo "== 3. vCPU quota in $LOCATION (each team cluster needs 2 free vCPUs in both lines)"
az vm list-usage --location "$LOCATION" \
  --query "[?name.value=='$NODE_FAMILY' || name.value=='cores'].{name:localName, used:currentValue, limit:limit}" \
  --output table

echo "== 4. Resource group $RG"
if [ "$(azv group exists --name "$RG")" = "true" ]; then
  echo "   Exists, reused."
else
  az group create --name "$RG" --location "$LOCATION" \
    --tags course=devops owner="$FACILITATOR" --output none
  echo "   Created in $LOCATION."
fi
RG_ID=$(azv group show --name "$RG" --query id -o tsv)

echo "== 5. Service principal $SP_NAME (Contributor on $RG only)"
SP_OUT=$(azv ad sp create-for-rbac --display-name "$SP_NAME" --role Contributor \
  --scopes "$RG_ID" --years 1 --query "[appId, password]" -o tsv --only-show-errors)
AZURE_CLIENT_ID=$(printf '%s\n' "$SP_OUT" | sed -n 1p)
AZURE_CLIENT_SECRET=$(printf '%s\n' "$SP_OUT" | sed -n 2p)
unset SP_OUT
if [ -z "$AZURE_CLIENT_ID" ] || [ -z "$AZURE_CLIENT_SECRET" ]; then
  echo "The service principal was not created. Check the permissions listed at the top of this script." >&2
  exit 1
fi
echo "   Client ID $AZURE_CLIENT_ID; client secret valid for 1 year."

echo "== 6. Storage account for the Terraform state"
TF_STATE_ACCOUNT=$(azv storage account list --resource-group "$RG" \
  --query "[?starts_with(name, 'sttfstate')].name | [0]" -o tsv)
if [ -n "$TF_STATE_ACCOUNT" ]; then
  echo "   $TF_STATE_ACCOUNT exists, reused."
else
  # Storage account names: 3 to 24 lowercase letters and numbers, unique in Azure.
  while :; do
    TF_STATE_ACCOUNT=$(printf 'sttfstate%s%s' "$FACILITATOR" "$RANDOM" | cut -c1-24)
    [ "$(azv storage account check-name --name "$TF_STATE_ACCOUNT" --query nameAvailable -o tsv)" = "true" ] && break
  done
  az storage account create --name "$TF_STATE_ACCOUNT" --resource-group "$RG" \
    --location "$LOCATION" --sku Standard_LRS --kind StorageV2 --min-tls-version TLS1_2 \
    --allow-blob-public-access false --tags course=devops purpose=terraform-state \
    --output none
  # Earlier versions of the state file stay available after a mistake.
  az storage account blob-service-properties update --account-name "$TF_STATE_ACCOUNT" \
    --resource-group "$RG" --enable-versioning true --output none
  echo "   $TF_STATE_ACCOUNT created with blob versioning."
fi
# --auth-mode key: the Terraform backend of the pipeline reads the account key in the same way.
az storage container create --name tfstate --account-name "$TF_STATE_ACCOUNT" \
  --auth-mode key --only-show-errors --output none
echo "   Container tfstate ready."

echo "== 7. Values file $VALUES_FILE"
umask 077
{
  echo "# Lab 10 capstone values, created by create-azure-environment.sh on $(date +%F)."
  echo "# Contains a client secret: never commit, share, or paste this file."
  printf 'export %s=%q\n' \
    FACILITATOR "$FACILITATOR" \
    AZURE_SUBSCRIPTION_ID "$SUBSCRIPTION_ID" \
    AZURE_TENANT_ID "$TENANT_ID" \
    AZURE_CLIENT_ID "$AZURE_CLIENT_ID" \
    AZURE_CLIENT_SECRET "$AZURE_CLIENT_SECRET" \
    AZURE_RESOURCE_GROUP "$RG" \
    AZURE_LOCATION "$LOCATION" \
    TF_STATE_ACCOUNT "$TF_STATE_ACCOUNT"
} > "$VALUES_FILE"
chmod 600 "$VALUES_FILE"
unset AZURE_CLIENT_SECRET

echo
echo "Azure environment ready."
echo "   Resource group:        $RG"
echo "   Service principal:     $SP_NAME ($AZURE_CLIENT_ID)"
echo "   State storage account: $TF_STATE_ACCOUNT (container tfstate)"
echo "   Values file:           $VALUES_FILE (the only copy of the client secret)"
echo "Next step: source $VALUES_FILE"
