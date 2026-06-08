# AKS on Azure — Terraform

Production-grade, modular Terraform for provisioning an Azure Kubernetes Service
(AKS) cluster and everything it needs: networking, container registry,
monitoring, identity, and remote state.

## What gets created

| Resource | Notes |
|---|---|
| Resource group | Holds all resources for the environment |
| Virtual network + subnet | `/16` VNet, `/20` node subnet (Azure CNI) |
| Log Analytics workspace | Container Insights, 90-day retention |
| Azure Container Registry | Premium SKU, admin user disabled (RBAC only) |
| AKS cluster | System + workload node pools, autoscaling, 3 availability zones |

### Best-practice defaults baked in

- **Managed identity** (`SystemAssigned`) — no service principal secrets.
- **Azure AD + Azure RBAC** for Kubernetes authz; **local accounts disabled**.
- **OIDC issuer + workload identity** enabled for federated pod identity.
- **Azure CNI** networking with **Calico** network policy.
- **Cluster autoscaler** on every pool; nodes spread across **3 zones**.
- **AcrPull** role granted to the kubelet identity (no registry credentials in cluster).
- **Container Insights**, **Azure Policy** add-on, and **Key Vault CSI** secrets provider.
- **Automatic patch upgrades** with a weekly maintenance window.
- **Standard** SKU tier (API server uptime SLA).
- Remote state in Azure Storage (versioned, GRS, TLS 1.2, no public blobs).

## Layout

```
.
├── bootstrap/                 # one-time: creates the remote-state storage backend
├── modules/
│   ├── network/               # VNet + subnet
│   ├── log_analytics/         # Log Analytics workspace
│   ├── acr/                   # Azure Container Registry
│   └── aks/                   # the cluster + node pools + role assignment
├── .azuredevops/
│   └── templates/             # reusable pipeline steps (terraform install)
├── scripts/
│   └── tf.ps1                 # local workflow wrapper (bootstrap/plan/apply/…)
├── .pre-commit-config.yaml    # fmt + validate + tflint git hooks
├── .tflint.hcl                # tflint config (azurerm ruleset)
├── azure-pipelines.yml        # CI/CD: validate -> plan -> apply (approval gate)
├── providers.tf               # provider + version pinning
├── backend.tf                 # remote state config
├── main.tf                    # wires the modules together
├── variables.tf
├── outputs.tf
└── terraform.tfvars           # your values (edit before applying)
```

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.6
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli)
- An Azure subscription, and `az login` completed with rights to create
  resource groups, role assignments, and AAD-integrated AKS clusters.

## Deploy

### 1. Create the state backend (once per subscription)

```sh
cd bootstrap
terraform init
terraform apply -var="subscription_id=<your-sub-id>"
```

Note the `storage_account_name` from the output.

### 2. Configure the root config

- In `backend.tf`, set `storage_account_name` to the value from step 1.
- In `terraform.tfvars`, set at least:
  - `subscription_id`
  - `acr_name` (globally unique, alphanumeric)
  - `admin_group_object_ids` — **required**; local accounts are disabled, so
    without an admin AAD group nobody can administer the cluster.
  - `authorized_ip_ranges` — recommended; lock the API server to known IPs.

### 3. Apply

```sh
cd ..
terraform init
terraform plan -out tfplan
terraform apply tfplan
```

### 4. Connect

```sh
# the exact command is also printed as a Terraform output
az aks get-credentials --resource-group aks-prod-rg --name aks-prod-aks
kubectl get nodes
```

Because Azure RBAC is enabled, your AAD user must be in an admin group (or hold
an appropriate Kubernetes Azure RBAC role) to run `kubectl`.

## Pipeline (Azure DevOps)

`azure-pipelines.yml` provisions everything through three stages:

```
Validate  →  Plan  →  Apply (manual approval)
```

- **Validate** — `terraform fmt -check`, `init -backend=false`, `validate`.
- **Plan** — authenticates with **OIDC** (no stored secrets), runs `terraform plan`,
  and publishes the whole workspace (providers + `tfplan`) as an artifact.
- **Apply** — deploys to an Environment with an **approval check**; nothing applies
  until a human approves. Only runs on `main` (PRs stop after Plan).

### One-time pipeline setup

1. **Service connection (OIDC).** In *Project settings → Service connections*,
   create an **Azure Resource Manager** connection using **Workload Identity
   federation (automatic)**. Name it to match the `serviceConnection` variable
   in `azure-pipelines.yml` (default `azure-aks-oidc`). Grant its app/identity
   `Contributor` **and** `User Access Administrator` (or `Owner`) on the
   subscription — the latter is needed to create the AcrPull role assignment.

2. **Environment + approval gate.** In *Pipelines → Environments*, create an
   environment matching the `environmentName` variable (default
   `aks-production`). Add **Approvals and checks → Approvals** with the approvers
   who may release a production apply.

3. **Backend variables.** Set `backendStorageAccount` (and the others if you
   changed the bootstrap defaults) in `azure-pipelines.yml` to the `bootstrap`
   output values. The pipeline injects these via `-backend-config`, so they do
   not need to be hard-coded in `backend.tf`.

4. **State backend access.** Ensure the service connection identity has
   **Storage Blob Data Contributor** on the state storage account (the backend
   uses `use_azuread_auth`).

5. **Create the pipeline.** *Pipelines → New pipeline → Azure Repos Git →
   Existing Azure Pipelines YAML file → `/azure-pipelines.yml`.*

## Customising

Most tuning happens in `main.tf` (module inputs) and `terraform.tfvars`:

- **Node sizing / scaling** — `system_node_pool` and `user_node_pools` in `main.tf`.
- **Add a node pool** — add an entry to the `user_node_pools` map, e.g. a
  GPU or spot pool with `node_labels` / `node_taints`.
- **Private cluster** — set `private_cluster_enabled = true` (requires private
  DNS and network connectivity to reach the API server).
- **Region / naming** — `location`, `project`, `environment`.

## Local workflow helpers

A PowerShell wrapper covers the common commands so you don't have to remember
flags or `cd` between directories:

```powershell
./scripts/tf.ps1 bootstrap   # provision the state backend (once)
./scripts/tf.ps1 fmt         # format
./scripts/tf.ps1 validate    # init -backend=false + validate
./scripts/tf.ps1 lint        # tflint
./scripts/tf.ps1 init        # init against the remote backend
./scripts/tf.ps1 plan        # plan -out tfplan
./scripts/tf.ps1 apply       # apply tfplan (or apply directly if no plan)
./scripts/tf.ps1 creds       # az aks get-credentials for the cluster
./scripts/tf.ps1 destroy
```

### Pre-commit hooks

[`pre-commit`](https://pre-commit.com/) runs `terraform fmt`, `validate`, and
`tflint` before each commit (config in `.pre-commit-config.yaml` / `.tflint.hcl`):

```sh
pip install pre-commit   # once
pre-commit install       # install the git hook in this repo
pre-commit run -a        # run against everything on demand
```

Requires `terraform` and `tflint` on PATH. The same checks run in the pipeline's
Validate stage, so failing locally mirrors failing CI.

## Notes

- State files and `*.tfvars` containing secrets are git-ignored. The
  `.terraform.lock.hcl` lock file **should** be committed.
- `node_count` changes are ignored after creation (the autoscaler owns it).
- Destroy with `terraform destroy` — `prevent_deletion_if_contains_resources`
  is on, so empty the resource group's manually-created resources first if any.
