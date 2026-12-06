#!/bin/bash
set -euo pipefail

# Adds the Windows user to the local "Performance Log Users" group so
# PresentMon (21-presentmon-windows.sh) can capture a game's frames through
# ETW as the user, with no elevation and no UAC prompt in the middle of a
# match. Without it PresentMon fails with "access denied" unless it runs
# elevated, and an elevated capture running all session would be a
# bigger grant than this group.
#
# The group is addressed by its well-known SID (S-1-5-32-559), because its
# name is localized ("Usuarios de log de desempenho" on pt-BR). Adding a
# member needs admin, so this raises one UAC prompt; the new membership only
# reaches processes started after the user signs out and in again, which
# is left to the user. A host-wide security-group change, not per-distro.
if ! grep -qi microsoft /proc/version 2>/dev/null; then
  exit 0
fi

if ! command -v powershell.exe >/dev/null 2>&1; then
  exit 0
fi

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command '
$ErrorActionPreference = "Stop"
$sid = "S-1-5-32-559"
$user = [Security.Principal.WindowsIdentity]::GetCurrent().Name

$members = Get-LocalGroupMember -SID $sid -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name
if ($members -contains $user) {
  Write-Host "$user is already in Performance Log Users, skipping."
  exit 0
}

Start-Process powershell.exe -Verb RunAs -Wait -ArgumentList @(
  "-NoProfile", "-Command",
  "Add-LocalGroupMember -SID $sid -Member ''$user''"
)

$members = Get-LocalGroupMember -SID $sid -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name
if ($members -notcontains $user) {
  Write-Host "$user was not added to Performance Log Users."
  exit 1
}
Write-Host "$user added to Performance Log Users -- sign out of Windows and back in for it to apply."
'
