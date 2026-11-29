#!/bin/bash
set -euo pipefail

# Workaround for Need for Speed Hot Pursuit Remastered (Steam 1328660) closing
# ~10-15 s after launch with no message: APPCRASH in NFS11Remastered.exe itself,
# 0xc0000005 at offset 0xd4d85, intermittent (about 1 launch in 15 survived).
# It is a known, unfixed bug reported on EA's forums and in Steam discussions
# 686357829243836075; EA points at its DRM (Activation64.dll). Overlays, admin,
# Win7 compatibility, a fresh config and closing background apps (FxSound,
# iCUE, Discord...) all failed. What fixed it on 2026-11-28 was the community fix:
#
#   1. DisplayMode=1 in config.NFS11Save instead of exclusive fullscreen (0).
#      The game writes 0 back on exit, so the file is made read-only. That also
#      means graphics changes made in game no longer persist: clear the
#      read-only bit, change them, and re-run this script.
#   2. Fullscreen optimizations disabled on the exe (the compatibility tab
#      checkbox, i.e. the DISABLEDXMAXIMIZEDWINDOWEDMODE AppCompat layer).
#
# Per-user on the Windows host; no admin needed. run_onchange_: re-runs only
# when this file changes. No-ops outside WSL. The config only exists after the
# game has been launched once; until then step 1 is skipped -- launch it, then
# run `bash ~/dotfiles/.chezmoiscripts/run_onchange_before_09-nfs-hot-pursuit-windows.sh`.
if ! grep -qi microsoft /proc/version 2>/dev/null; then
  exit 0
fi

EXE='C:\Program Files (x86)\Steam\steamapps\common\Need For Speed Hot Pursuit Remastered\NFS11Remastered.exe'

powershell.exe -NoProfile -Command "
  \$ErrorActionPreference = 'Stop'
  \$k = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'
  if (-not (Test-Path \$k)) { New-Item -Path \$k -Force | Out-Null }
  New-ItemProperty -Path \$k -Name '$EXE' -Value '~ DISABLEDXMAXIMIZEDWINDOWEDMODE' -PropertyType String -Force | Out-Null
  'nfs-hot-pursuit: fullscreen optimizations disabled'
" | tr -d '\r'

# Documents may be redirected (OneDrive), so ask Windows instead of guessing.
WIN_CFG="$(powershell.exe -NoProfile -Command "[Environment]::GetFolderPath('MyDocuments')" | tr -d '\r\n')\\Criterion Games\\Need for Speed(TM) Hot Pursuit Remastered\\config.NFS11Save"
CFG="$(wslpath "$WIN_CFG")"

if [ ! -f "$CFG" ]; then
  echo "nfs-hot-pursuit: no config yet ($WIN_CFG); launch the game once and re-run this script"
  exit 0
fi

powershell.exe -NoProfile -Command "attrib -R \"$WIN_CFG\""
sed -i 's/^DisplayMode=[0-9]*\r$/DisplayMode=1\r/' "$CFG"
powershell.exe -NoProfile -Command "attrib +R \"$WIN_CFG\""
echo "nfs-hot-pursuit: $(grep -a '^DisplayMode=' "$CFG" | tr -d '\r') (read-only)"
