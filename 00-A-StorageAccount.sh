export RESOURCE_GROUP=rg-josue-usa
export STUDENT=josue

#Create Storage Account
bash ./00-0-CreateStorageAccount.sh

#Review Storage Accoutn
az storage account list --resource-group "$RESOURCE_GROUP" --query "[?starts_with(name, 'sttfstate')].name" -o tsv

#Create values file outside of the repo
touch ~/.devops-lab-values.env && chmod 600 ~/.devops-lab-values.env
code ~/.devops-lab-values.env

#Requires prepopulating correct values on the ~/.devops-lab-values.env before sourcing it.
source ~/.devops-lab-values.env

#Check Resoruce Providers
for rp in Microsoft.ContainerService Microsoft.OperationalInsights Microsoft.Insights \
          Microsoft.Storage Microsoft.Network Microsoft.Compute; do
  printf '%-32s %s\n' "$rp" "$(az provider show --namespace "$rp" --query registrationState -o tsv)"
done

#Check vCPU Quotas
az vm list-usage --location southcentralus \
  --query "[?name.value=='standardDASv5Family' || name.value=='cores'].{name:localName, used:currentValue, limit:limit}" -o table

export 