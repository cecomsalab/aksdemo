#!/usr/bin/env bash
# Lab 10 facilitator: removes the Azure environment created by create-azure-environment.sh.
# Run it after the destroy workflow, when the environment is no longer needed.
#
# Permanently deletes:
#   - the resource group rg-<facilitator>-usa, with the state storage account and
#     anything else still in it
#   - the app registration and the service principal sp-devops-<facilitator>
#   - the values file ~/.devops-capstone.env
#
# Usage:
#   az login
#   az account set --subscription "<subscription-id>"
#   export FACILITATOR=jdoe
#   bash remove-azure-environment.sh
set -euo pipefail
export MSYS_NO_PATHCONV=1
azv() { az "$@" | tr -d '\r'; }

: "${FACILITATOR:?Set FACILITATOR first, for example: export FACILITATOR=jdoe}"
RG="rg-${FACILITATOR}-usa"
SP_NAME="sp-devops-${FACILITATOR}"
VALUES_FILE="${VALUES_FILE:-$HOME/.devops-capstone.env}"

echo "Subscription: $(azv account show --query name -o tsv)"
echo "This permanently deletes:"
echo "   - the resource group $RG and every resource in it (including the Terraform state)"
echo "   - the app registration and service principal $SP_NAME"
echo "   - the values file $VALUES_FILE"
read -r -p "Type the resource group name to confirm: " answer
if [ "$answer" != "$RG" ]; then
  echo "Cancelled. Nothing was deleted."
  exit 1
fi

for app_id in $(azv ad app list --display-name "$SP_NAME" --query "[].appId" -o tsv); do
  az ad app delete --id "$app_id"
  echo "Deleted the app registration $SP_NAME ($app_id)."
done

if [ "$(azv group exists --name "$RG")" = "true" ]; then
  az group delete --name "$RG" --yes --no-wait
  echo "Deletion of $RG started. It takes a few minutes."
else
  echo "The resource group $RG does not exist."
fi

rm -f "$VALUES_FILE"
echo "Deleted $VALUES_FILE."
