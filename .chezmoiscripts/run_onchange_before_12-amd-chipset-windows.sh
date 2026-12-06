#!/bin/bash
set -euo pipefail

# AMD Chipset Software on the Windows host: the chipset drivers (PSP, SMBus,
# GPIO, I2C, PCI) and the AMD Ryzen Balanced power-plan driver. Without the
# package Windows runs its generic 2015-2017 inbox drivers; it works, but it
# is not what the CPU was tuned for. Windows Update does not fix it: it still
# offers the same 2017 AMD drivers. The "AMD Ryzen Balanced" plan itself did
# not appear in `powercfg /list` after the restart on this host (5700G,
# Windows 11 build 26300), so the power plan is chosen by hand.
#
# winget has no package for it, so this downloads AMD's own installer from
# drivers.amd.com (it answers only with a amd.com Referer). AMD publishes no
# checksum, so the package is refused unless its Authenticode signature is
# valid and AMD's.
#
# `run_onchange_` on purpose: the version is pinned below, so a bump is a
# one-line edit that re-runs the script. The package covers every Ryzen
# chipset still supported (AM4 400/500, AM5), so no lookup per board is
# needed; a non-AMD CPU is skipped.
VERSION="8.11.26.148"
URL="https://drivers.amd.com/drivers/amd_chipset_software_${VERSION}.exe"

if ! grep -qi microsoft /proc/version 2>/dev/null; then
  exit 0
fi

if ! command -v powershell.exe >/dev/null 2>&1; then
  exit 0
fi

cpu="$(powershell.exe -NoProfile -Command '(Get-CimInstance Win32_Processor | Select-Object -First 1).Manufacturer' 2>/dev/null | tr -d '\r')"
if [ "$cpu" != "AuthenticAMD" ]; then
  echo "CPU is '$cpu', not AMD; skipping the AMD chipset drivers."
  exit 0
fi

# Installer is downloaded to a Windows path, since it runs on Windows.
local_app_data="$(cmd.exe /c "echo %LOCALAPPDATA%" 2>/dev/null | tr -d '\r\n')"
cache="$(wslpath "$local_app_data")/amd-chipset"
installer="$cache/amd_chipset_software_${VERSION}.exe"
mkdir -p "$cache"

# The uninstall entry is the only record the package leaves of its version.
installed="$(powershell.exe -NoProfile -Command '
$keys = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
Get-ItemProperty $keys -ErrorAction SilentlyContinue |
  Where-Object { $_.DisplayName -like "AMD Chipset Software*" } |
  Select-Object -First 1 -ExpandProperty DisplayVersion
' 2>/dev/null | tr -d '\r\n')"

if [ -n "$installed" ] && [ "$(printf '%s\n%s\n' "$VERSION" "$installed" | sort -V | tail -1)" = "$installed" ]; then
  echo "AMD Chipset Software $installed is current."
  exit 0
fi

echo "Installing AMD Chipset Software ${installed:+$installed -> }$VERSION..."

if [ ! -f "$installer" ]; then
  curl -fL -A "Mozilla/5.0" -e "https://www.amd.com/" -o "$installer.part" "$URL"
  mv "$installer.part" "$installer"
fi

INSTALLER_WIN="$(wslpath -w "$installer")" WSLENV="${WSLENV:+$WSLENV:}INSTALLER_WIN" \
  powershell.exe -NoProfile -ExecutionPolicy Bypass -Command '
$ErrorActionPreference = "Stop"
$installer = $env:INSTALLER_WIN

$sig = Get-AuthenticodeSignature $installer
if ($sig.Status -ne "Valid" -or $sig.SignerCertificate.Subject -notmatch "Advanced Micro Devices") {
  Write-Host ("Refusing the AMD installer: signature " + $sig.Status + ", " + $sig.SignerCertificate.Subject)
  exit 1
}

# /S is silent; the restart the drivers want is left to the user, never
# forced mid-apply. RunAs prompts only when the session is not elevated.
# Exit 2 is not a failure: it is the MSI "installed, restart pending" code
# (the log shows MsiSystemRebootPending=1), which is what a first install of
# the PSP and power-plan drivers always ends with.
$p = Start-Process $installer -ArgumentList "/S" -Verb RunAs -Wait -PassThru
Write-Host ("AMD chipset installer exited with " + $p.ExitCode + ".")
if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 2) { exit $p.ExitCode }
'

echo "AMD Chipset Software $VERSION installed; restart Windows to finish."
