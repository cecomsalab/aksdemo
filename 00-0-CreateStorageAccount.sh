#!/usr/bin/env bash
# Creates the storage account and the container that keep the Terraform state.
# Used from Lab 05 onward. Run it once per learner.
#
# Usage:
#   export RESOURCE_GROUP=rg-student01-usa
#   export STUDENT=student01
#   ./create-state-storage.sh
set -euo pipefail

: "${RESOURCE_GROUP:?Set RESOURCE_GROUP, for example rg-student01-usa}"
: "${STUDENT:?Set STUDENT, for example student01}"

LOCATION=$(az group show --name "$RESOURCE_GROUP" --query location -o tsv)

# Storage account names: 3 to 24 lowercase letters and numbers, unique in Azure.
ACCOUNT=$(printf 'sttfstate%s%s' "$STUDENT" "$RANDOM" | tr -cd 'a-z0-9' | cut -c1-24)

az storage account create \
  --name "$ACCOUNT" \
  --resource-group "$RESOURCE_GROUP" \
  --location "$LOCATION" \
  --sku Standard_LRS \
  --kind StorageV2 \
  --min-tls-version TLS1_2 \
  --allow-blob-public-access false \
  --output none

# Keep earlier versions of the state file (recovery after a mistake).
az storage account blob-service-properties update \
  --account-name "$ACCOUNT" \
  --resource-group "$RESOURCE_GROUP" \
  --enable-versioning true \
  --output none

# --auth-mode key: the lab identity has no data plane role assignments.
az storage container create \
  --name tfstate \
  --account-name "$ACCOUNT" \
  --auth-mode key \
  --output none

echo "State storage ready."
echo "TF_STATE_ACCOUNT=$ACCOUNT"
