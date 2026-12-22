#
# Initialize-Sandbox.ps1
#
# Author: Denes Solti
#

#Requires -Version 7

[CmdletBinding()]
param([switch] $NoYubiKey)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

$envFile = Join-Path $PSScriptRoot '.env'
$original = @()
if (Test-Path -LiteralPath $envFile) {
  $original = @(Get-Content -LiteralPath $envFile)
  $settings = $original
  Write-Host "Using existing settings in $envFile."
} else {
  # Git prints the owning worktree first for a submodule, or just the checkout
  # root when the sandbox directory is tracked directly in the workspace.
  $roots = @(git -C $PSScriptRoot rev-parse --show-superproject-working-tree --show-toplevel)
  if ($LASTEXITCODE -ne 0 -or !$roots) { throw 'Could not locate the Git workspace.' }

  $workspace = Get-Item -LiteralPath $roots[0]
  $project = ($workspace.Name.ToLowerInvariant() -creplace '[^a-z0-9_-]', '').Trim('-', '_')
  $sandboxName = "$project-codex-sandbox".TrimStart('-')
  $settings = @(
    "CODEX_SANDBOX_NAME=$sandboxName"
    "CODEX_WORKSPACE_PATH=$([IO.Path]::GetRelativePath($PSScriptRoot, $workspace.FullName).Replace('\', '/'))"
    'NOVNC_PORT=6080'
    'VNC_PASSWORD=codexdev'
  )
}

# Refresh only the standard YubiKey configuration. A custom Compose file list
# may include other overrides that the initializer must not replace.
$separator = 'COMPOSE_PATH_SEPARATOR=,'
$files = 'COMPOSE_FILE=compose.yaml,compose.yubikey.yaml'
if ($settings -ccontains $files -and $settings -ccontains $separator) {
  $settings = @($settings | Where-Object {
    $_ -cne $files -and $_ -cne $separator -and $_ -cnotmatch '^CODEX_YUBIKEY_DEVICE=/dev/hidraw[0-9]+$'
  })
}
if ($settings -cmatch '^\s*(?:export\s+)?(?:COMPOSE_FILE|COMPOSE_PATH_SEPARATOR|CODEX_YUBIKEY_DEVICE)\s*[:=]') {
  Write-Warning 'Keeping custom Compose or YubiKey settings in .env. Skipping YubiKey setup.'
  return
}

$device = $null
if (!$NoYubiKey) {
  try {
    $device = & (Join-Path $PSScriptRoot 'Get-YubiKeyDevice.ps1')
  } catch {
    Write-Warning "Could not detect a YubiKey. $($_.Exception.Message)"
  }
}

if ($device) {
  $settings += "CODEX_YUBIKEY_DEVICE=$device", $separator, $files
}

$updated = $settings -join "`n"
if ($updated -cne ($original -join "`n")) {
  Set-Content -LiteralPath $envFile -Value "$updated`n" -NoNewline -Encoding utf8
}

if (!$original) {
  Write-Host "Created $envFile for the sandbox."
}
if ($device) {
  Write-Host "Configured YubiKey FIDO access using $device."
} else {
  Write-Host 'Configured sandbox without a YubiKey.'
}
