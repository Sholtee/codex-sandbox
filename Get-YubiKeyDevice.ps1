#
# Get-YubiKeyDevice.ps1
#
# Author: Denes Solti
#

#Requires -Version 7

[CmdletBinding()]
[OutputType([string])]
param()

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

if ($IsWindows) {
  if (!(Get-Command wsl.exe -ErrorAction Ignore)) { return }

  # Only inspect Docker Desktop if its WSL distribution is already running.
  $running = @(wsl.exe --list --running --quiet) -replace "`0", ''
  if ('docker-desktop' -notin $running) { return }

  $wsl = '--distribution', 'docker-desktop', '--exec'
  $names = wsl.exe @wsl ls -1 /dev
} elseif ($IsLinux) {
  $names = Get-ChildItem -LiteralPath '/dev' -Filter 'hidraw*' -Name
} else {
  return
}

foreach ($name in @($names) -cmatch '^hidraw[0-9]+$') {
  $path = "/sys/class/hidraw/$name/device"
  $info = if ($IsWindows) {
    wsl.exe @wsl cat "$path/uevent"
  } else {
    Get-Content -LiteralPath "$path/uevent"
  }

  # A Yubico USB device (vendor 1050) can also present a keyboard.
  if (!($info -match '^HID_ID=0003:00001050:')) { continue }

  # Match the FIDO usage page (0xF1D0) and authenticator usage (0x01).
  $header = if ($IsWindows) {
    -split (wsl.exe @wsl od -An -N5 -tu1 "$path/report_descriptor")
  } else {
    Get-Content -LiteralPath "$path/report_descriptor" -AsByteStream -TotalCount 5
  }
  if ([BitConverter]::ToString([byte[]]$header) -eq '06-D0-F1-09-01') {
    return "/dev/$name"
  }
}
