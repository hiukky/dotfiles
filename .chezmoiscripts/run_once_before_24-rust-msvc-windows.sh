#!/bin/bash
set -euo pipefail

# Rust + the MSVC toolchain on the Windows host, for building native Windows
# binaries (Sotto's gpui UI compiles its HLSL shaders with the SDK's fxc.exe,
# which only exists on a Windows host). Host-wide, not per distro. Two installs:
#   - Rustlang.Rustup (per user, no prompt), then the stable MSVC toolchain
#   - Visual Studio Build Tools 2022 with the C++ workload and Windows 11 SDK
#     (several GB). It installs system components, so it triggers a real UAC
#     prompt and cannot be made fully silent.
# Guards: rustup/cargo under %USERPROFILE%\.cargo\bin; vswhere reporting the
# VC tools component; fxc.exe under Windows Kits. Re-running is a no-op.
if ! grep -qi microsoft /proc/version 2>/dev/null; then
  exit 0
fi

if ! command -v powershell.exe >/dev/null 2>&1; then
  exit 0
fi

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command '
$ErrorActionPreference = "Stop"

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
  Write-Host "winget not found -- install Rust (rustup) and VS Build Tools manually."
  exit 0
}

$pf86 = ${env:ProgramFiles(x86)}
$failed = @()
# winget exit codes that leave the package in place: already installed, no
# applicable update, installed but restart pending.
$ok = @(0, -1978335135, -1978335189, -1978334967)

function Has-Msvc {
  $vswhere = Join-Path $pf86 "Microsoft Visual Studio\Installer\vswhere.exe"
  if (-not (Test-Path $vswhere)) { return $false }
  $p = & $vswhere -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
  return [bool]$p
}
function Has-Fxc {
  $kits = Join-Path $pf86 "Windows Kits\10\bin"
  if (-not (Test-Path $kits)) { return $false }
  return [bool](Get-ChildItem $kits -Recurse -Filter fxc.exe -ErrorAction SilentlyContinue | Select-Object -First 1)
}

# --- Visual Studio Build Tools (C++ workload + Windows 11 SDK)
if ((Has-Msvc) -and (Has-Fxc)) {
  Write-Host "MSVC Build Tools and Windows SDK already installed, skipping."
} else {
  Write-Host "Installing Visual Studio Build Tools 2022 (accept the UAC prompt)..."
  $override = "--passive --wait --norestart --add Microsoft.VisualStudio.Workload.VCTools --add Microsoft.VisualStudio.Component.Windows11SDK.22621 --includeRecommended"
  winget install --id Microsoft.VisualStudio.2022.BuildTools --source winget --exact --accept-package-agreements --accept-source-agreements --override $override
  if ($ok -notcontains $LASTEXITCODE) {
    # winget treats "already installed" as done without adding workloads: ask the
    # VS installer to modify the existing instance instead.
    $setup = Join-Path $pf86 "Microsoft Visual Studio\Installer\setup.exe"
    $vswhere = Join-Path $pf86 "Microsoft Visual Studio\Installer\vswhere.exe"
    $path = if (Test-Path $vswhere) { & $vswhere -products * -property installationPath | Select-Object -First 1 }
    if ($path -and (Test-Path $setup)) {
      Start-Process $setup -Wait -Verb RunAs -ArgumentList ("modify --installPath `"" + $path + "`" " + $override)
    } else {
      $failed += "VS Build Tools"
    }
  }
  if (-not ((Has-Msvc) -and (Has-Fxc))) { $failed += "VS Build Tools (workload/SDK missing)" }
}

# --- Rust (rustup) with the MSVC host toolchain
$cargo = Join-Path $env:USERPROFILE ".cargo\bin\cargo.exe"
if (Test-Path $cargo) {
  Write-Host "Rust already installed, skipping."
} else {
  Write-Host "Installing rustup..."
  winget install --id Rustlang.Rustup --source winget --exact --accept-package-agreements --accept-source-agreements
  if ($ok -notcontains $LASTEXITCODE) { $failed += "Rustup" }
}
$rustup = Join-Path $env:USERPROFILE ".cargo\bin\rustup.exe"
if (Test-Path $rustup) {
  & $rustup default stable-x86_64-pc-windows-msvc
  if ($LASTEXITCODE -ne 0) { $failed += "rustup default stable-msvc" }
}

if ($failed.Count -gt 0) {
  Write-Host ("Failed: " + ($failed -join ", "))
  exit 1
}
'
