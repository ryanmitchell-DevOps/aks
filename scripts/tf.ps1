#Requires -Version 5.1
<#
.SYNOPSIS
    Wrapper for the common AKS Terraform workflow.

.DESCRIPTION
    Thin convenience layer over terraform for this repo. Run from anywhere;
    paths are resolved relative to the repo root.

.PARAMETER Command
    One of:
      bootstrap  Provision the remote-state storage backend (run once).
      fmt        terraform fmt -recursive (rewrites files).
      fmt-check  terraform fmt -check -recursive (CI-style, no writes).
      validate   init -backend=false + validate.
      lint       Run tflint (must be installed).
      init       terraform init against the configured backend.
      plan       terraform plan -out tfplan.
      apply      terraform apply (uses tfplan if present, else prompts).
      output     Show terraform outputs.
      creds      az aks get-credentials for the provisioned cluster.
      destroy    terraform destroy.

.EXAMPLE
    ./scripts/tf.ps1 bootstrap
    ./scripts/tf.ps1 plan
    ./scripts/tf.ps1 apply
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet('bootstrap', 'fmt', 'fmt-check', 'validate', 'lint',
        'init', 'plan', 'apply', 'output', 'creds', 'destroy')]
    [string]$Command,

    # Extra args passed straight through to terraform.
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Passthrough
)

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$BootstrapDir = Join-Path $RepoRoot 'bootstrap'

function Assert-Tool($name) {
    if (-not (Get-Command $name -ErrorAction SilentlyContinue)) {
        throw "'$name' was not found on PATH. Please install it first."
    }
}

function Invoke-Terraform {
    param([string]$WorkDir, [string[]]$Args)
    Push-Location $WorkDir
    try {
        Write-Host "==> terraform $($Args -join ' ')  (in $WorkDir)" -ForegroundColor Cyan
        & terraform @Args
        if ($LASTEXITCODE -ne 0) { throw "terraform exited with code $LASTEXITCODE" }
    }
    finally {
        Pop-Location
    }
}

Assert-Tool terraform

switch ($Command) {
    'bootstrap' {
        Invoke-Terraform $BootstrapDir @('init')
        Invoke-Terraform $BootstrapDir (@('apply') + $Passthrough)
        Write-Host "`nCopy storage_account_name above into backend.tf / pipeline variables." -ForegroundColor Yellow
    }
    'fmt' {
        Invoke-Terraform $RepoRoot @('fmt', '-recursive')
    }
    'fmt-check' {
        Invoke-Terraform $RepoRoot @('fmt', '-check', '-recursive')
    }
    'validate' {
        Invoke-Terraform $RepoRoot @('init', '-backend=false')
        Invoke-Terraform $RepoRoot @('validate')
    }
    'lint' {
        Assert-Tool tflint
        Push-Location $RepoRoot
        try {
            & tflint --init
            & tflint --recursive
            if ($LASTEXITCODE -ne 0) { throw "tflint exited with code $LASTEXITCODE" }
        }
        finally { Pop-Location }
    }
    'init' {
        Invoke-Terraform $RepoRoot (@('init') + $Passthrough)
    }
    'plan' {
        Invoke-Terraform $RepoRoot (@('plan', '-out', 'tfplan') + $Passthrough)
    }
    'apply' {
        $planFile = Join-Path $RepoRoot 'tfplan'
        if (Test-Path $planFile) {
            Invoke-Terraform $RepoRoot @('apply', 'tfplan')
        }
        else {
            Invoke-Terraform $RepoRoot (@('apply') + $Passthrough)
        }
    }
    'output' {
        Invoke-Terraform $RepoRoot (@('output') + $Passthrough)
    }
    'creds' {
        Assert-Tool az
        Push-Location $RepoRoot
        try {
            $rg = (& terraform output -raw resource_group_name)
            $name = (& terraform output -raw aks_cluster_name)
            Write-Host "==> az aks get-credentials -g $rg -n $name" -ForegroundColor Cyan
            & az aks get-credentials --resource-group $rg --name $name --overwrite-existing
        }
        finally { Pop-Location }
    }
    'destroy' {
        Invoke-Terraform $RepoRoot (@('destroy') + $Passthrough)
    }
}
