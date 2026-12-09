#!/bin/bash
set -euo pipefail

# Smart App Control (Windows 11) blocks every unsigned executable by cloud
# reputation, per file, with no "run anyway": the host-built binaries of
# in-development apps (Sotto, cargo output under C:\dev) are intermittently
# refused, so this machine runs with it off. Host-wide, not per distro.
#
# IRREVERSIBLE: once off, Windows offers no way to turn it back on short of
# reinstalling. It is a deliberate choice for a development machine; classic
# SmartScreen (which does have "run anyway") stays in force.
#
# State lives in HKLM\...\CI\Policy\VerifiedAndReputablePolicyState:
#   0 off, 1 on (enforcing), 2 evaluation. Writing it needs admin, so this
# triggers a UAC prompt -- not silent. Guard: already 0 never prompts.
if ! grep -qi microsoft /proc/version 2>/dev/null; then
  exit 0
fi

if ! command -v powershell.exe >/dev/null 2>&1; then
  exit 0
fi

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command '
$ErrorActionPreference = "Stop"
$key = "HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy"
$name = "VerifiedAndReputablePolicyState"

$state = (Get-ItemProperty $key -ErrorAction SilentlyContinue).$name
if ($null -eq $state) {
  Write-Host "Smart App Control not present on this Windows, skipping."
  exit 0
}
if ($state -eq 0) {
  Write-Host "Smart App Control already off, skipping."
  exit 0
}

Write-Host "Turning Smart App Control off (accept the UAC prompt)..."
Start-Process powershell.exe -Verb RunAs -Wait -ArgumentList @(
  "-NoProfile", "-Command",
  "Set-ItemProperty -Path ''$key'' -Name ''$name'' -Type DWord -Value 0"
)

$after = (Get-ItemProperty $key).$name
if ($after -ne 0) {
  Write-Host "Still on (state $after). Turn it off in Windows Security > App & browser control > Smart App Control."
  exit 1
}
Write-Host "Smart App Control is off (a restart may be needed for it to take full effect)."
'
