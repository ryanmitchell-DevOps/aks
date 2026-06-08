subscription_id = "00000000-0000-0000-0000-000000000000" # <-- your subscription ID
location        = "uksouth"
environment     = "prod"
project         = "aks"

# Must be globally unique, alphanumeric only.
acr_name = "aksprodacrCHANGEME"

# Pin the Kubernetes version in production. Check available versions with:
#   az aks get-versions --location uksouth --output table
kubernetes_version = "1.30"

# REQUIRED for production access: Azure AD group(s) whose members get
# cluster-admin. local_account_disabled is true, so without this no one can
# administer the cluster. Get a group's object ID with:
#   az ad group show --group "<group-name>" --query id -o tsv
admin_group_object_ids = []

# Strongly recommended for production: restrict the public API server to known
# egress IPs (office / VPN / CI). Leave empty only if using a private cluster.
authorized_ip_ranges = []

# Set true to make the API server private (needs private DNS + network line of
# sight to run kubectl / terraform against it).
private_cluster_enabled = false
