#!/bin/bash
set -euo pipefail

# Intel PresentMon (console): records the frame time of every frame a game
# presents, to a CSV, so FPS, 1% / 0.1% lows and the exact second of each dip
# can be read from a file instead of from an on-screen counter. The Windows
# host is where the games run, so under WSL it is installed there -- a
# host-wide change, not per-distro.
#
# Its own script and not a line in 18-windows-apps.sh on purpose: that script
# is one `run_once_` hash, so editing it re-runs every app in it (and winget
# reinstalls over apps it did not install itself). `Intel.PresentMon.Console`
# is a winget `portable` package: one exe linked into the user's WinGet Links,
# no service and no UAC. (The service and overlay belong to the separate
# `Intel.PresentMon` app package, which is not installed.)
#
# Capturing another process's frames through ETW needs either elevation or
# membership in the local "Performance Log Users" group (SID S-1-5-32-559);
# that membership is a security-group change and is not made here.
if ! grep -qi microsoft /proc/version 2>/dev/null; then
  exit 0
fi

if ! command -v powershell.exe >/dev/null 2>&1; then
  exit 0
fi

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command '
$ErrorActionPreference = "Stop"
$id = "Intel.PresentMon.Console"

winget list --id $id --source winget --exact --accept-source-agreements --disable-interactivity *> $null
if ($LASTEXITCODE -eq 0) {
  Write-Host "PresentMon console already installed, skipping."
  exit 0
}

winget install --id $id --source winget --exact --accept-package-agreements --accept-source-agreements --disable-interactivity
# 0 ok; the others winget returns for "already installed" and "no upgrade".
$ok = @(0, -1978335135, -1978335189)
if ($ok -notcontains $LASTEXITCODE) {
  Write-Host ("PresentMon console failed (winget exit 0x{0:X8})." -f $LASTEXITCODE)
  exit 1
}
Write-Host "PresentMon console installed."
'
