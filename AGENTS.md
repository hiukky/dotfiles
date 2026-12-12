# AGENTS.md

Portable guidance for any coding agent working in this repository.

## What this repo is

This is a [chezmoi](https://www.chezmoi.io) source directory: it stores dotfiles in their chezmoi-encoded form (renamed/templated), not as literal copies of the files that end up in `$HOME`. Editing a file here does not directly change anything on disk until `chezmoi apply` runs.

Non-default setup: chezmoi's source directory is pointed at this repo (`~/dotfiles`) via `sourceDir = "/home/hiukky/dotfiles"` in `~/.config/chezmoi/chezmoi.toml`, instead of chezmoi's default `~/.local/share/chezmoi`. Any `chezmoi` command run on this machine operates on this repo.

## Agent context (this file)

This repo's agent instructions are portable by design: `AGENTS.md` is the single source, read natively by Claude Code, Codex, OpenCode and Antigravity alike. It was migrated here from a `CLAUDE.md` in 2026-09 using [uze](https://uze.hiukky.com)'s `uze context` (`inspect` -> `plan` -> `reconcile`), which reported the repo `VENDOR_LOCKED` before and `PORTABLE` after.

Nothing in the old file was actually harness-specific -- every mention of Claude in it is subject matter, since this repo provisions the `claude` CLI, `dot_claude/settings.json` and `run_once_after_98-claude-plugins.sh` -- so the whole body moved as-is and `CLAUDE.md` was dropped rather than left as a stub. `uze context reconcile` reports the claude-code bridge as `needed: false` and writes no bridge region into it.

Two rules follow from that:

- Don't hand-create a `CLAUDE.md` or `GEMINI.md` here. If a harness ever genuinely needs one, `uze context reconcile` is what creates it, and it owns everything between its `<!-- uze:begin -->` / `<!-- uze:end -->` markers. Run `uze context inspect` before assuming anything about the current state.
- `AGENTS.md` is in `.chezmoiignore` for the same reason `README.md` and `LICENSE` are: it's repo documentation, not a dotfile, and must never be applied into `$HOME`.

## Commands

```sh
chezmoi add ~/.zshrc      # import an existing dotfile into the source dir (encodes the name)
chezmoi edit ~/.zshrc     # edit the source-dir version of a managed file
chezmoi diff              # preview what `apply` would change on disk
chezmoi apply             # write changes from the source dir to $HOME
chezmoi apply -v          # same, but print each change
chezmoi status            # short status of pending changes
chezmoi cd                # open a subshell in the source dir (same as cd'ing here)
chezmoi managed           # list all files/dirs currently managed
bash .chezmoiscripts/run_once_before_XX-foo.sh   # run a single install script directly, without a full chezmoi apply
```

Bootstrap on a new machine (from `README.md`), same command whether chezmoi has run here before or not (see `setup.sh` below):

```sh
sh -c "$(curl -fsLS https://hiukky.com/setup.sh)"
```

## Source-file naming convention

chezmoi maps source filenames to target paths using prefixes/suffixes. This mapping is the main thing to get right when adding or renaming files here:

- `dot_foo` → `~/.foo`
- `private_dot_foo` → `~/.foo` applied with mode `0600`
- `executable_foo` → `foo` with the executable bit set
- `foo.tmpl` → rendered as a Go template before being written
- `.chezmoiignore` lists source-relative target paths to never apply (currently `README.md`, `LICENSE`, `AGENTS.md`, `CLAUDE.md`, plus `setup.sh`/`setup.ps1`, so the repo's own docs and bootstrap entry points aren't written into `$HOME`)
- `.chezmoiroot`, if added later, would rebase the source root to a subdirectory (not currently used; the repo root is the source root)

When adding a new dotfile, prefer `chezmoi add <path>` over manually creating the encoded filename, so the encoding matches what chezmoi expects.

## Making the repo forkable (`.chezmoi.toml.tmpl`)

Personal values that would otherwise be hardcoded (git name/email/GPG signing key) are parameterized via chezmoi's own data mechanism instead of a custom `.env` convention, so someone forking this repo gets prompted for their own values instead of inheriting the owner's:

- `.chezmoi.toml.tmpl` runs once, during `chezmoi init`, and uses `promptStringOnce` to ask for `name`, `email`, `signingKey` (each with the current owner's value shown as the suggested default). Offering a default is what makes forking friendly without forcing every field to be re-typed. The answers are saved to `~/.config/chezmoi/chezmoi.toml` under `[data]`, outside the repo.
- Any `.tmpl` file can then reference `{{ .name }}`, `{{ .email }}`, `{{ .signingKey }}` (see `dot_gitconfig.tmpl`, which also conditionally disables `commit.gpgsign` when `signingKey` is left blank, so a fork without GPG set up doesn't get broken commit signing).
- This machine's `~/.config/chezmoi/chezmoi.toml` already has `[data]` set manually (matching `.chezmoi.toml.tmpl`'s defaults), since it predates this file and was never re-initialized with `chezmoi init`. Only a fresh `chezmoi init` on a new machine actually triggers the prompts.
- Not every hardcoded personal value needs this treatment: scripts that already derive values at runtime (e.g. `run_once_after_95-account-setup.sh`'s SSH key comment uses `$(whoami)@$(hostname)`, not a fixed string) are already agnostic and don't need templating.

## Install scripts (`.chezmoiscripts/`)

Dotfiles alone are not enough: `.zshrc` assumes `zinit`, `eza`, `bat`, `fd`, `ripgrep`, `starship`, `mise`, `docker`, `claude`, `uze` etc. already exist. These are installed by scripts under `.chezmoiscripts/`, a directory chezmoi treats specially: its contents are executed as scripts (per the usual `run_once_`/`run_onchange_`/`before_`/`after_` naming rules), not written to `$HOME`, and are kept out of `chezmoi managed`'s regular dotfile listing conceptually (organizational separation from the actual dotfiles at the repo root).

- `run_once_before_*` scripts run before any dotfile is written to `$HOME`, in numeric-prefix order.
- `run_once_after_*` scripts run after all dotfiles are applied. Required for anything that depends on an applied config file, e.g. `run_once_after_80-mise-setup.sh` runs `mise install` only after `dot_config/mise/config.toml` has actually been written to `~/.config/mise/config.toml`.
- Each `run_once_` script is tracked by content hash: it runs once, and editing it makes it eligible to run again on the next `chezmoi apply`. All scripts are idempotent (`command -v` checks before installing), so re-applying is always safe.

Rust, bun, glow and rtk are all installed via mise (`dot_config/mise/config.toml`) rather than dedicated scripts. mise has core/aqua/github backends for all four, so there's no need for a separate curl-based installer per tool.

`asciinema` (terminal session recorder) comes from apt, not mise: mise's registry has no entry for it at all, so a dedicated backend would have to be invented. apt ships 2.4.0, the Python implementation, which records the v2 `.cast` format; upstream's 3.x Rust rewrite is packaged by neither and isn't worth a curl-based installer here. Rendering a cast to GIF needs `agg` (`cargo install --git https://github.com/asciinema/agg`), deliberately not installed — `asciinema play`/`upload` cover the common case, and `agg` is a Rust build only wanted when a GIF is.

`vim` is in the apt list only because `dot_zshrc` sets `EDITOR`/`VISUAL` to it and `dot_gitconfig.tmpl` sets `core.editor`: the editor is deliberately plain `vim` with no tracked config. `vi` was the tempting alternative and is the wrong one: it always exists, but it's an `update-alternatives` symlink whose target depends on what's installed. Ubuntu's WSL base image ships only `vim-tiny`, so there `vi` is `vim.tiny` (no syntax highlighting, no persistent undo) and `/usr/bin/vim` doesn't exist at all. Naming `vim` and installing the package makes the editor the same one on every machine; on a provisioned host both names then resolve to the same `/usr/bin/vim.basic`.

Coding harnesses are not installed here one curl-pipe script per vendor any more; `run_once_after_97-harnesses.sh` provisions all of them through `uze setup` (see below). `run_once_before_70-claude-code.sh` and `run_once_before_71-codex-cli.sh` were deleted in that move. mise's registry does know a `codex` tool (`npm:@openai/codex`/`aqua:openai/codex`), and it is still not used: uze reaches for the same official installer that the dedicated script used to. `bubblewrap` (in `run_once_before_00-apt-packages.sh`) is Codex's Linux sandbox backend; without it Codex falls back to a bundled copy and warns on every run, so it stays an apt package regardless of who installs Codex itself.

`dot_fzf.zsh` is tracked because Ubuntu's apt `fzf` package doesn't ship the `~/.fzf.zsh` shim that `.zshrc` sources for Ctrl+T/Ctrl+R key bindings and completion. Without this file, `fzf` installs but its shell integration silently does nothing.

`run_once_before_16-llama-windows.sh` is also WSL-specific, for the same shell-out-to-`powershell.exe` reason: local inference needs to run natively on Windows to access the GPU (WSL's own GPU passthrough is not what you want for a long-running local inference server), so this installs two independent things on the Windows host: llama.cpp itself, via its official installer (`irm https://llama.app/install.ps1 | iex`), and [llmfit](https://github.com/AlexsJones/llmfit) via scoop (bootstrapping scoop itself first if missing). llmfit only scores model fit and benchmarks against whatever runtime provider is already present (Ollama, llama.cpp, MLX, Docker Model Runner, LM Studio) -- it does not install or manage llama.cpp itself, so both installs are required. Like the font script, its effects are host-wide, not per-distro. Replaced a plain Ollama install (`OllamaSetup.exe /VERYSILENT`) on 2026-08-12 after a disk-space audit found ~69GB of unused Ollama models on the Windows host and a llm-compressor test leftover eating 123GB in the WSL-side HF cache; llama.cpp + llmfit were already doing the same job with lower footprint.

`run_once_before_18-windows-apps.sh` installs personal desktop apps (Discord, Notion, Steam, dev tools, media apps, utilities incl. qBittorrent; see README's table): Microsoft Store first, winget's community repo as fallback. Gotcha: its idempotency check (`winget list --id <id> --source <source> --exact`) only recognizes an app as "already installed" if winget itself installed it under that exact id/source, so an app installed some other way (e.g. Chrome, downloaded directly from the vendor's site) gets silently reinstalled/updated over the top. Harmless, but explains why a script here can appear to "reinstall" something already present. WhatsApp Desktop is a manual Store install; no id winget can resolve under either source. Corsair iCUE (for the Scimitar RGB Elite) needs one manual step after its first launch: turn on **Device Memory Mode** on the mouse's page. With it off, iCUE drives the mouse from its software "Default Profile", which maps none of the 12 side buttons, and the mouse stayed in that state even after iCUE was closed and the mouse replugged, so the side keypad went dead the day iCUE was installed. With it on, the onboard hardware profiles (HW1 maps the side buttons to `1`-`0`, `-`, `=`) are used whether iCUE is running or not; DPI must then be set on the hardware profile, not the software one.

`run_once_before_14-8bitdo-windows.sh` installs the three tools for the 8BitDo Ultimate 2.4G Wireless Controller on the Windows host, into `%LOCALAPPDATA%\Programs\8BitDo\<Tool>\` with Start Menu shortcuts, straight from `download.8bitdo.com`: 8BitDo ships them as bare zips, with no installer and no winget or Store listing, so there is no package to lean on. The guard is the presence of each tool's exe. The three are the Ultimate Software (V1), the Ultimate Pair Tools and the Firmware Updater; "Ultimate Software V2" is deliberately absent because it targets the Ultimate 2 / 2C / Pro 3 generation and enumerates nothing for this model, which is how a whole afternoon was lost once. Gotcha: the Ultimate Software zip has a GBK-named top folder (`精英软件V2.16`) that `Expand-Archive` turns into mojibake on a non-Chinese locale, so the script finds the exe by name and moves its parent folder into place under a clean name instead of trusting the archive's layout. The script also writes a `README.txt` next to the tools with everything that was non-obvious about this controller (which button combos change radio and Switch mode, the Pair Tool's stale "does not match" message, the Ultimate Software forcing D-input while open, receiver firmware 1.10); that file is the user-facing copy and the script is its source.

`run_once_before_17-virtualbox-windows.sh` is also WSL-specific: VirtualBox belongs on the Windows host (a Hyper-V guest can't meaningfully host its own type-2 hypervisor), installed via `winget install Oracle.VirtualBox`. Gotcha: it installs a kernel driver, so unlike every other WSL-host script here, **this one triggers a real UAC prompt** and cannot be made fully silent.

`run_once_before_19-windows-sandbox.sh` enables Windows Sandbox (`Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM -All -NoRestart`) on the host. It is the second WSL-host script with a UAC prompt: enabling a feature needs admin, so it elevates a child `powershell.exe` via `Start-Process -Verb RunAs -Wait`. Its guard is the presence of `%WINDIR%\System32\WindowsSandbox.exe` rather than `Get-WindowsOptionalFeature`, because querying the feature also needs admin and would prompt even on a host where it is already on. It skips Home editions (`EditionID` `Core*`), which don't ship the feature, and never reboots: `-NoRestart` leaves the restart the feature needs to the user.

`run_onchange_before_15-nerd-fonts.sh.tmpl` installs the Nerd Font catalog in `.chezmoidata/nerd_fonts.yaml` (one pinned release; per family an archive, its sha256 from the release's `SHA-256.txt`, and the plain and Mono faces) into the **Windows** user font store, and nowhere else. Under WSL the terminal is Windows Terminal, a Windows process that renders with Windows' fonts, so a Nerd Font installed on the Linux side is never drawn; the Linux side only downloads, verifies and extracts into `~/.cache/nerd-fonts/<release>`. It no-ops outside WSL, and its effects are host-wide rather than per distro. It is `run_onchange_` because the catalog is rendered into it: editing the catalog re-runs it. A font Windows has loaded cannot be overwritten, so an identical file is skipped and a changed one in use is reported and kept.

### Windows host drivers

Drivers are provisioned for the whole machine, not just the GPU. What this machine (Ryzen 7 5700G, ASRock B450M Steel Legend, RTX 4060 Ti) needs, and where each one lives:

- **GPU:** `run_before_13-nvidia-driver.sh`, every apply, Authenticode-checked. It carries a `PIN` that holds the host on exactly one release and also downgrades to it; empty (the state since 2026-12-06) follows the newest Game Ready. It was pinned to 617.42 for one test: the 621.x branch had crashed this card with GPU TDRs in Warzone (`GPU_WATCHDOG_TDR_HUNG` in all eight crash reports, on 621.01 and 621.40) and users report freezes and stutter across the branch, but the rollback did not improve FPS (about 108 against 144 the day before), so the pin was cleared. Warzone's own crash reports (zip with `gpu_crash*.txt` and `info.json`) are under `%LOCALAPPDATA%\Activision\Call of Duty\crash_reports` and name the driver in each one, which is the cheapest way to tell whether a driver change helped.
- **Chipset:** `run_onchange_before_12-amd-chipset-windows.sh`, one pinned AMD Chipset Software release from `drivers.amd.com` (needs an `amd.com` Referer; no winget package exists). Without it the host runs Windows' inbox 2015-2017 PSP/SMBus/GPIO drivers; the package brings current ones (PSP 5.40, SMBus 5.12.0.44, GPIO2 2.2.0.136) and the Ryzen Balanced power-plan driver. The "AMD Ryzen Balanced" plan itself did not show up in `powercfg /list` after the restart on this host, so the active plan (Balanced or High performance) is a manual choice. Bump `VERSION` to re-run. Gotcha: the installer exits **2** on a first install, which is MSI's "installed, restart pending" and not a failure; it was once treated as one and aborted the apply after a successful install.
- **BIOS:** manual, never scripted. A BIOS update resets every setting, XMP included, which is how this machine's RAM ended up at 2133 MT/s instead of the kit's 3200 (Corsair CMW64GX4M2E3200C16) until it was set again.
- **Radeon iGPU (Vega):** deliberately no driver. Its 2023 driver fails to start on current Windows (Device Manager Code 10, `CM_PROB_FAILED_POST_START`) and the monitor is on the RTX card, so the fix is disabling Integrated Graphics in the BIOS (Advanced > NB Configuration), left for last by choice.
- **LAN and audio:** inbox Windows drivers (Realtek GbE 2017, Microsoft HD Audio). They work, and ASRock's Realtek packages are only reachable through third-party mirrors, so none is provisioned.
- **Windows Update's driver bucket is not a source:** it offers the same 2017 AMD drivers the chipset package supersedes.

`~/.local/bin/nerd-font-lab` (`dot_local/bin/executable_nerd-font-lab.tmpl`) reads the same catalog: `--list` shows which faces are installed on Windows, and `--specimen` draws uze's glyphs in the current terminal. Fonts are compared by setting one on the Ubuntu profile in Windows Terminal and running `--specimen`; the catalog adds no profiles of its own. The Windows Terminal default face is the Mono build of Hack: Mono is the build whose icons sit inside one cell, at a letter's size.

## Windows-side config (`.chezmoitemplates/`)

`.wslconfig` and Windows Terminal's `settings.json` live on the Windows filesystem, outside `$HOME` on the Linux side, so they can't be managed as normal chezmoi dotfiles (which always target `$HOME`). Instead:

- Their content is kept as plain reference copies in `.chezmoitemplates/wslconfig` and `.chezmoitemplates/windows-terminal-settings.json` (a directory chezmoi never applies to `$HOME`, same as `.chezmoiscripts/`).
- `run_onchange_before_05-wslconfig.sh.tmpl` and `run_onchange_before_06-windows-terminal-settings.sh.tmpl` are templated scripts that `{{ template "..." . }}`-embed that content and write it to the Windows-side path (resolved at runtime via `cmd.exe`/`wslpath`, since the Windows username isn't known in advance). Both no-op outside WSL.
- These are `run_onchange_`, not `run_once_`, on purpose: they only re-run when the *tracked template content* changes. Day-to-day tweaks made through the Windows Terminal UI are left alone and never silently overwritten by `chezmoi apply`. To pull a live change back into the repo, manually copy the real file's content over the one in `.chezmoitemplates/` and commit.
- Caveat: `defaultProfile` and per-profile `guid`s in the Windows Terminal settings are generated per-machine (e.g. per WSL distro instance) and will not match on a different machine. Restoring this file there may leave `defaultProfile` pointing at a nonexistent profile, which just needs picking again in Settings; nothing breaks.

`run_onchange_before_07-idle-guard.sh.tmpl` is the third file in this cluster, and the only one that also changes Windows settings rather than just writing a file. It is the sleep profile for a machine that used to run 24/7: `powercfg /change` sets the AC idle timeouts (monitor 10 min, standby 30 min, hibernate off), and a per-user scheduled task runs `.chezmoitemplates/idle-guard.ps1`, which polls the Linux side once a minute and holds `ES_SYSTEM_REQUIRED` while WSL reports work.

The split exists because Windows' idle timer only counts keyboard and mouse input: on its own it would suspend the machine mid-build. Windows still owns the timeout and the suspend; the guard can only ever say "not yet". The Linux half is `dot_local/bin/executable_idle-guard` (`check`, `status`, `inhibit`, `release`, `report`) with its tunables in `dot_config/idle-guard/config`, re-read on every check so edits need no restart.

Design choices that are not obvious from the code:

- **Fails open, always.** If the guard dies, the distro is shut down, or the check errors, the answer is "idle" and the machine sleeps normally. A guard that can wedge a desktop permanently awake is worse than no guard, and it would fail the exact way it is meant to prevent: silently.
- **Presence, not CPU, for the work patterns.** An agent blocked on an API response or a build blocked on a network fetch burns ~0% CPU and must still hold the machine awake. The CPU threshold is only the catch-all for whatever the pattern list misses.
- **The pattern list is deliberately narrow and job-shaped** (`cargo build`, not bare `cargo`). This machine permanently runs `uze` daemons, jaeger, MCP servers and docker-proxy; a broad list matches those and the machine never sleeps again.
- **CPU comes from a `/proc/stat` delta, never load average.** Under WSL2 the load average reads far above actual utilisation -- measured here at 1.8 against a real 8% -- and on its own would veto sleep forever.
- **`/dev/pts` mtime was tried as an activity signal and rejected.** It looks ideal (an agent streaming output touches it, an idle shell does not), but tmux's status line redraws on its client's pts every few seconds, so an attached tmux session keeps it permanently hot.
- **The Windows side owns the log** (`%LOCALAPPDATA%\idle-guard\guard.log`), because it is the only half still running while the machine is asleep. It logs transitions, not every poll, plus a 30-minute heartbeat; a resume is inferred from a wall-clock gap much larger than the poll interval, which is the only way the guard can observe that it actually worked. `idle-guard report` reads that log back through `/mnt/c`.

Four gotchas, all found by running it rather than reading docs:

- **`Select-Object -First 1` on a native command destroys its exit code.** Stopping the pipeline early terminates the process and leaves `$LASTEXITCODE` at `-1`. Since the exit code *is* the busy/idle answer, the first working version silently decided "idle" forever and logged nothing, because the initial state was also idle. The output is collected into an array and indexed instead, and `$held` starts at `$null` so the very first decision is always logged.
- **Windows PowerShell 5.1 parses `0x80000000` as a signed `Int32`** and then throws converting the negative result to the `UInt32` that `SetThreadExecutionState` takes. `ES_CONTINUOUS` is written in decimal (`2147483648`) for that reason. Note also that `ES_CONTINUOUS` *alone* means "release the veto", not "no change".
- **`wsl.exe --list` emits UTF-16LE.** Read under the default console encoding the distro name comes back as `U\0b\0u\0n\0t\0u\0` and never matches. `[Console]::OutputEncoding` is set to `Unicode` for that call and back to `UTF8` for the `check` call, which passes through the Linux program's plain UTF-8.
- **The running distro is checked before asking it anything.** `wsl.exe -d <distro> -- ...` *starts* a stopped distro, so polling without the `--list --running` guard would boot the VM every 60 seconds and burn more power than the whole profile saves.

Task registration is non-admin (`Register-ScheduledTask` in the user's own namespace, no stored credentials), which has one visible cost: it runs in the interactive session, so `powershell.exe` flashes a window for an instant at logon. `ExecutionTimeLimit` must be `[TimeSpan]::Zero` -- the default three-day limit would quietly kill an infinite polling loop mid-week -- and `MultipleInstances IgnoreNew` stops a re-logon from stacking a second guard.

Hibernate-after-sleep is deliberately left at 0. S3 already takes this machine from roughly 80 W to 4 W, and S4 adds a slower resume plus more ways for a WSL2 VM to come back unhappy. Worth revisiting once the S3 cycle has proved itself; `powercfg /a` reports S3 and hibernate available here but **not** hybrid sleep, which Hyper-V (and therefore WSL2) disables.

`run_onchange_before_08-mouse-windows.sh` turns off Windows pointer acceleration ("Enhance pointer precision": `MouseSpeed`/`MouseThreshold1`/`MouseThreshold2` all `0`) and sets the pointer speed to `10` (notch 6/11, the only 1:1 one). It goes through `SystemParametersInfo` (`SPI_SETMOUSE`, `SPI_SETMOUSESPEED`) with `SPIF_UPDATEINIFILE|SPIF_SENDCHANGE` rather than writing `HKCU\Control Panel\Mouse` directly: the call applies live, with no logoff, and persists the same registry values itself. It is `run_onchange_` so a later change made in Windows Settings survives applies. What is deliberately *not* here: the mouse's DPI and polling rate (stored in the Corsair Scimitar's onboard memory, set via iCUE, travels with the device) and in-game sensitivity (Warzone rewrites its `g.1.0.l.txt0` on exit and syncs it to the Activision account, and the file's key suffixes change between seasons).

`run_onchange_before_09-nfs-hot-pursuit-windows.sh` is a per-game workaround, not a preference: Need for Speed Hot Pursuit Remastered crashed ~10-15 s after every launch (APPCRASH in `NFS11Remastered.exe`, `0xc0000005` at offset `0xd4d85`, intermittent -- one launch in fifteen survived, which is what made a "close background apps one at a time" bisection look conclusive and then fall apart). It is a known, unfixed bug that EA attributes to its DRM (`Activation64.dll`). The fix is the community one: `DisplayMode=1` in `config.NFS11Save` (under Documents, resolved through `GetFolderPath('MyDocuments')` because Documents is OneDrive-redirected here), made read-only because the game writes `0` back on exit, plus the `DISABLEDXMAXIMIZEDWINDOWEDMODE` AppCompat layer on the exe (the "disable fullscreen optimizations" checkbox). What did *not* help, so nobody retries it: overlays off (EA, Steam, NVIDIA), Win7 compatibility mode and run-as-admin, deleting the config, closing FxSound/iCUE/Discord/Wallpaper Engine, unplugging the controller. The config only exists after a first launch, so on a fresh machine the script skips that half and says to re-run it by hand. Cost of read-only: in-game graphics changes stop persisting until the bit is cleared.

**Windows game settings** live next to `run_onchange_before_09-nfs-hot-pursuit-windows.sh` (the NFS crash workaround). Steam's per-game overlay switch is deliberately not scripted: it sits in `localconfig.vdf`, which Steam rewrites on exit and which carries account keys (`CloudKey`), so it stays a manual toggle (Properties > General).

**Call of Duty (Warzone) graphics presets.** `.chezmoitemplates/cod-presets/<name>.preset` hold only the keys that define a preset (`Key@N = value`), never the whole config, so volume, sensitivity, hashes and the GPU/driver strings stay as the game wrote them. `run_onchange_before_23-cod-presets-windows.sh.tmpl` copies them to `%LOCALAPPDATA%\Activision\Call of Duty\players\_presets\`; `dot_local/bin/executable_cod-preset` (`cod-preset list|show|diff|apply <name>`) merges one into the live `s.1.0.cod26.txt`, after a backup, and refuses while `cod.exe` runs (the game rewrites the file on exit and would undo it).

- Presets: `stable` (measured baseline, 2026-12-06), `textures` (measured worse in one match against `stable` in a second match: it changes `TextureQuality` 3 -> 1, aniso 4x -> 16x, `TerrainQuality` Low -> Medium and `VideoMemoryScaleMP` 0.80 -> 0.85; VRAM reached 7.1 GB against ~5.8 GB, 4-minute 1% lows were 44-47 against 47-58, average 74-82 against ~81; the four changes were not separated, and `Tessellation` had come back as `1_Near` in that match), `balanced` (`TextureQuality 2` + aniso 16x; the recommended one: ~2 h of play, 4-minute windows with average 77-84 FPS and 1% low 50-56, so frame times as good as `stable`, with sharper distant textures by the owner's judgment; VRAM still reached 7.0 GB, so the VRAM ceiling alone did not explain `textures`). Edit the preset with the measurement when one is taken; do not leave "unverified" on a preset that has been played.
- `TextureQuality` is inverted: 0 = highest resolution, 3 = lowest. `VideoMemoryScaleMP` is a fraction of the OS VRAM budget (7181 MB on this 8 GB card), not of 8 GB.
- Steam's FPS counter counts generated frames, so a 144 shown with `DLSSFrameGeneration=true` is ~72 real. Compare presets with PresentMon (`MsBetweenPresents`, 1% / 0.1% lows, frames over 33 ms), and with the same Frame Generation setting.
- The game resets itself to its auto "Recommended" preset after a GPU or driver change; `DisableHWChangeDetection=true` (in every preset) stops that. It can also rewrite single keys on exit (`Tessellation` came back as `1_Near`), so run `cod-preset diff <name>` before a measured match.
- No preset is applied automatically: the config does not exist before the first launch and must not be rewritten while the game runs, so `cod-preset apply balanced` is a manual step after installing the game.
- The `_presets` directory is not owned by chezmoi: a preset saved there by hand under another name is left alone.
- The preset scripts render their presets into a quoted heredoc, so the call is `{{ template ... -}}`, never `{{- template`: a left trim eats the newline after `<<'EOF'` and the rendered script is invalid bash (this script shipped that way until 2026-12-11 and never wrote a preset on apply).

**Fortnite graphics presets.** Same pattern as Call of Duty, for `%LOCALAPPDATA%\FortniteGame\Saved\Config\WindowsClient\GameUserSettings.ini`. `.chezmoitemplates/fortnite-presets/<name>.preset` is an INI fragment (`[Section]` headers, then `Key=Value`), each key replacing the first line of that key inside the same section of the live file -- the file repeats some keys (`LastGPUBenchmarkSteps`, `RecentSelections`) and carries the account id (`EulaAcceptedUserId`), which is why it is never tracked whole. `run_onchange_before_26-fortnite-presets-windows.sh.tmpl` copies them to `WindowsClient\_presets\`; `dot_local/bin/executable_fortnite-preset` (`fortnite-preset list|show|diff|apply <name>`) merges one after a backup, keeps the file's CRLF, and refuses while `FortniteClient-Win64-Shipping.exe` runs.

- Presets: `competitive` (recommended: shadows, GI, reflections, effects, post processing and foliage off/low, view distance Epic, textures Medium, grass off, dynamic resolution off, Reflex on+boost, Nanite off) and `quality` (the same plus High textures and Medium effects/post/foliage, grass on). Both are **unmeasured** (written 2026-12-11): measure them with PresentMon as the Call of Duty ones were, and edit the header with the numbers.
- Scale for `sg.*`: 0 Low, 1 Medium, 2 High, 3 Epic. `LatencyTweak2` is NVIDIA Reflex (2 = on+boost). `FrameRateLimit=165` sits under the monitor's 180 Hz VRR ceiling and is a value the in-game list offers; check with `fortnite-preset diff` after a launch that the game kept it.
- Deliberately not in the presets: the DLSS mode (`DLSSQuality`'s numbers are not verified -- the only DLSS line in the game log reported `NGXPerfQuality=Balanced(1)` with `DLSSQuality=2`), so it is chosen in game ("Quality"); and the Performance renderer (DX11/`es31`), which lives in a section the game writes only once it is chosen in game.

`run_onchange_before_41-docker-daemon.sh.tmpl` is the same pattern for a Linux-side file outside `$HOME`: it writes `.chezmoitemplates/docker-daemon.json` to `/etc/docker/daemon.json` (with `sudo`, numbered right after `40-docker.sh` installs the engine). Its one job is the rule **the BuildKit cache is capped at 20 GB**. Left to its defaults the daemon sizes its garbage collection from the disk it sees -- the WSL virtual disk, 1 TB -- and nothing else: it kept cache for 60 days, collected only past 750 GB used or under 188 GB free *inside the VM*, and never knew that the Windows drive holding that virtual disk was at 99%. Image rebuilds (uze's Lab image is ~5 GB of cache per rebuild) had grown it past 40 GB unnoticed.

- The keys are `builder.gc.defaultMaxUsedSpace` / `defaultReservedSpace`, read case-insensitively into dockerd's `BuilderGCConfig`; `dockerd --validate` accepts the file but does **not** reject an unknown key there, so a typo is silent. Check the effect with `docker buildx inspect default` (the `GC Policy` rules show the new `Max Used Space`).
- The daemon reads the file only on start, and a restart stops every running container. The script restarts docker only when nothing is running and otherwise prints the command, so an apply never takes down someone's database or a running test.
- Removing the cap is not the fix when a build needs more room: a cache over 20 GB means something is rebuilding what it should reuse, which is the thing to find.

`run_once_after_81-ccstatusline.sh` installs the `ccstatusline` npm package (Claude Code's HUD/statusline renderer) via `bun install -g`, resolving `bun` the same `command -v || fallback path` way as `mise`/`cargo`/`claude` elsewhere in this file — it must run `after` (numbered past `80-mise-install.sh`), since `bun` itself comes from `mise install` in that script. `dot_claude/settings.json` wires it up (`statusLine.command = "ccstatusline"`) and also carries the model default, enabled plugins, and TUI/theme prefs; `dot_config/ccstatusline/settings.json` is the HUD's own layout (which segments show, colors, separators) and is unrelated to `~/.claude/settings.json` beyond that one command reference.

`run_once_after_82-openspec.sh` installs `@fission-ai/openspec` (spec-driven planning CLI for AI coding assistants) via `npm install -g`, same `after`-80/`command -v || fallback` pattern as `ccstatusline`. Global npm packages resolve `npm` via the mise shim path (`~/.local/share/mise/shims/npm`), not the version-pinned `mise/installs/node/<version>/bin/npm`, so the fallback keeps working across node version bumps.

`run_once_after_98-claude-plugins.sh` closes a gap `dot_claude/settings.json`'s `enabledPlugins` block used to leave open: that block is only a *preference* (`"playwright@claude-plugins-official": true`), not an installer — Claude Code's actual plugin state (marketplace registration, downloaded plugin code) lives under `~/.claude/plugins/` (`known_marketplaces.json`, `installed_plugins.json`, `cache/`), which chezmoi never touches. Before this script existed, a fresh machine got the `true` flag written into `~/.claude/settings.json` but the plugins themselves were never installed or enabled, requiring a manual `claude plugin install`/`enable` per plugin. This script reads `enabledPlugins` from the already-applied `~/.claude/settings.json` (run_once_after scripts always run after dotfiles are written, so the file is guaranteed present) and, for each plugin declared `true`, installs it if `claude plugin list --json` doesn't know about it yet and enables it if it's installed-but-disabled. The marketplace itself (`claude-plugins-official`, hardcoded since it's the only one in use) is registered first via `claude plugin marketplace add anthropics/claude-plugins-official` if missing.

Two gotchas found via direct end-to-end testing (uninstalling a plugin, then re-running the script to simulate a fresh machine), not obvious from the CLI's `--help` output:
- `claude plugin install <id>` respects an existing `true` value for that plugin already in `enabledPlugins` and auto-enables it as part of install. Calling `claude plugin enable` again right after unconditionally fails (`"already enabled"`, non-zero exit, fatal under `set -e`). The script re-checks state after install instead of assuming still-disabled.
- Distinguishing "plugin not installed at all" from "installed but disabled" in the `claude plugin list --json` output needs an explicit `if (length==0) then "absent" ... end` in the `jq` filter — a bare `.enabled // "absent"` default only fires on `null`, and silently collapses "not in the list" and "installed with `enabled: false`" into the same falsy case in the opposite way (or worse, outputs empty string), because `select()` on no match produces no output for the fallback to attach to.

Depends on `jq` (added to `run_once_before_00-apt-packages.sh` for this).

`run_once_after_96-uze.sh` installs [uze](https://uze.hiukky.com) (agent-tooling compatibility layer plus terminal workspace; it replaced `herdr`, whose script and `dot_config/herdr/config.toml` were removed). Unlike every other tool here it is **not** installed from its published installer (`curl -fsSL https://uze.hiukky.com/i | sh`): this machine develops uze, so the binary on `PATH` has to be the one built from the local checkout. The script clones `git@github.com:hiukky/uze.git` into `~/uze` over SSH only if that checkout doesn't exist yet, then `cargo install --path ~/uze --bin uze --locked --force` (landing in `~/.cargo/bin`, already on `PATH` via `dot_zshrc`).

Two constraints drive its numbering and its handling of an existing checkout:

- It is `after_96`, past `95-account-setup.sh`, because the SSH clone needs the machine's fresh key already registered with GitHub by that script. It also needs `cargo`, which comes from mise (`rust` in `dot_config/mise/config.toml`, installed by `80-mise-install.sh`), resolved via the usual `command -v cargo || ~/.local/share/mise/shims/cargo` fallback.
- `~/uze` on this machine is a live development checkout, not a build artifact. The script only runs `fetch`/`checkout main`/`merge --ff-only` when `git status --porcelain` is empty; with local changes present it builds the tree as-is and says so, rather than moving a branch out from under work in progress.

`~/.config/uze/` is deliberately untracked: it holds only generated state (`cache/`, `runtime/`, `shims/`, `state/`, `store/`), no hand-written config.

`run_once_after_97-harnesses.sh` runs `uze setup claude codex opencode`, and is the only thing that installs a coding harness here. uze knows each one's official installer, reports which route it took (`uze setup inspect <harness>`), verifies an existing install rather than blindly reinstalling, and covers `opencode`, which never had a script at all and used to sit in the "deliberately not scripted" list below. `antigravity` is deliberately left off the list -- uze can provision it, it just isn't used on this machine. It resolves `uze` via the usual `command -v uze || ~/.cargo/bin/uze` fallback.

This is what forces the tail of the run order, and the ordering is the whole subtlety of the change:

```
80 mise install        cargo
95 account-setup       SSH key + gh/glab login (interactive)
96 uze                 SSH clone of ~/uze + cargo install
97 harnesses           uze setup -> claude, codex, opencode appear HERE
98 claude-plugins      (was 83)
99 harness-auth        claude auth login (was part of 95, interactive)
```

`uze` can't exist before `96` (it needs cargo from `80` and the SSH key registered in `95`), so nothing that needs a harness binary can run before `97`. Both former consumers had to move: `claude-plugins` from `83` to `98`, and the `claude auth login` step out of `95` into `99-harness-auth.sh`. The old `83` would not have failed loudly -- it opens with `[ -x "$CLAUDE_BIN" ] || exit 0` and would simply have gone quiet on a fresh machine, installing no plugins at all.

`run_once_before_47-flutter.sh` clones the `stable` channel into `~/.flutter` (matches `dot_zshrc`'s existing `PATH` entry; kept as a plain git clone rather than switching to mise's `flutter`/`dart` plugins, to avoid touching an already-correct path).

`run_once_before_48-android-sdk.sh` is WSL-specific: provisions the Android SDK on the Windows host, matching `dot_zshrc`'s `ANDROID_HOME` (`/mnt/c/...`). Requires Android Studio already installed (`run_once_before_18-windows-apps.sh`, earlier by numeric order); uses its **bundled JBR** as `JAVA_HOME` to run `sdkmanager` instead of needing a separate Windows-side JDK. Downloads the SDK command-line tools from `dl.google.com` (version-pinned; Google has no stable "latest" URL, so bump the build number if it's ever pulled), accepts licenses non-interactively, installs `platform-tools`, `build-tools;36.1.0` (matches `dot_zshrc`'s `PATH`), `platforms;android-35`, and `emulator`. Skips NDK/CMake/system-images on purpose (large, specialized, add via Android Studio's own SDK Manager on demand).

Gotcha: `sdkmanager.bat` runs via `cmd.exe`, which always warns "UNC paths are not supported" on stderr (we're invoked from a `\\wsl.localhost\...` cwd). With `$ErrorActionPreference = "Stop"` (used elsewhere in this file) that warning becomes a script-terminating error before redirection can suppress it, so this script locally relaxes it to `"Continue"` around just the `sdkmanager` calls. Second gotcha (found via a real `chezmoi apply` failing with "exit status 1" even though the install had actually succeeded): the same cmd.exe wrapper can also return a non-zero process exit code on a cosmetically-successful run, which would otherwise kill the whole script under `set -e`. Since every real failure path already exits earlier via `"Stop"`, the script forces `exit 0` at the very end rather than trusting `sdkmanager.bat`'s own exit code.

Deliberately not scripted: a few personal/uncommon CLIs (kimi-code, craude, patrol_cli) whose install methods aren't well-known enough to script reliably. Install those manually if a new machine needs them. `opencode` used to be in this list and no longer is -- see `run_once_after_97-harnesses.sh`.

## Account setup (`run_once_after_95-account-setup.sh`, `99-harness-auth.sh`)

SSH keys, GitHub auth, and Claude Code auth are the one part of provisioning that can't be silently scripted. They need a human to click through browser OAuth / device-code flows. Rather than skip them, they run at the very end (so they read as "you're basically done, now finish these") and do each step interactively against the real TTY running `chezmoi apply`.

They are split across two scripts only because of the ordering above: `95` holds the git/forge credentials, which `96-uze.sh` needs in place before it can clone over SSH, while the Claude Code step had to move to `99-harness-auth.sh` because `claude` doesn't exist until `97`. `95` does:

1. Generates `~/.ssh/id_ed25519` if missing, with **no passphrase**, so it doesn't block automation on a prompt. This is a deliberate convenience/security trade-off (an unencrypted private key at rest); a fresh key per machine at least limits blast radius if one machine is compromised.
2. `gh auth login` if not already authenticated, then registers the new key with `gh ssh-key add`.
3. `glab auth login` if not already authenticated (no SSH key registration step for this one, not added yet). Gotcha: `glab auth status` always exits `0`, even when not authenticated at all (it only reports problems in its text output), so this step checks for the literal `"Logged in to"` success line instead of trusting the exit code, unlike `gh`'s check just above it. Found by actually observing `glab` silently skip login on a genuinely unauthenticated host.
`99-harness-auth.sh` then reports Claude Code's auth state -- and only reports it. The step it replaced called `claude auth status` and `claude auth login`, and **neither command exists**: `claude` has no `auth status` subcommand, so the words are taken as a prompt. Without a TTY that surfaces as `Error: Input must be provided ... when using --print`; *with* one -- which is exactly how chezmoi runs these scripts -- the full interactive Claude Code TUI opens instead, blocking the entire `chezmoi apply` until somebody notices and quits it. Confirmed by running the old line under a pty (`script -qec`).

So auth state is read from `~/.claude/.credentials.json` (`.claudeAiOauth.accessToken`, presence only -- the token value is never read or printed), and when it's missing the script prints what to run rather than launching anything. Logging in stays a deliberate manual step: there is no non-interactive `claude` login to script, and a provisioning run should never hang on a TUI.

Same class of bug as the `glab auth status` gotcha above, and worth the same caution: a CLI that "succeeds" is not evidence the subcommand you typed exists.

`dot_local/bin/executable_wsl-browser` opens a URL on the Windows side via `powershell.exe Start-Process`, reusing whatever's already logged in there (e.g. Edge), instead of a Linux-side browser. `wslu`/`wslview` was considered for this and rejected: its GitHub repo is archived as of 2025, so it's a dead dependency to lean on.

Two ways this is wired up, and only one of them is reliable:

- `BROWSER="wsl-browser"` in `dot_zshrc` covers tools that respect `$BROWSER` **and** run in a real interactive shell. It does *not* help inside `run_once_*` scripts, since chezmoi runs those without sourcing `dot_zshrc` (same lesson as the `claude` PATH gotcha above). `$BROWSER` is simply unset in that context.
- `run_once_after_85-default-browser.sh` registers `dot_local/share/applications/wsl-browser.desktop` as the default `x-scheme-handler/http(s)` via `xdg-mime`/`xdg-settings`. This is what actually matters: it's a persistent, machine-level default that `xdg-open` (and libraries that call it directly, like `gh`/`glab`'s OAuth flow, regardless of `$BROWSER`) picks up no matter which process or script invokes it. Found necessary after `$BROWSER` alone didn't stop `glab auth login` from opening a Linux-side Chrome that happened to already be `xdg-open`'s configured default on this machine. Runs after files are applied (`85` < `95`) so it's in place before `run_once_after_95-account-setup.sh`'s login steps.

SSH itself otherwise stays entirely out of this repo; see Security below.

Gotcha (found via a real `chezmoi apply`, not just direct `bash script.sh` testing): `chezmoi` runs each script in its own shell without `dot_zshrc`/`dot_profile` sourced, so tools installed to `~/.local/bin` (like `claude`, installed by `run_once_after_97-harnesses.sh`) aren't necessarily on `PATH` here even though they work fine in a normal interactive shell. This script resolves `claude` via `command -v claude || echo "$HOME/.local/bin/claude"` rather than calling it bare, the same pattern already used for `mise`/`cargo` elsewhere in this file. If a new tool is added to this script, resolve its path the same way instead of assuming it is on `PATH`.

## Bootstrap entry points (`setup.sh`, `setup.ps1`)

One command per OS, both `.chezmoiignore`d (repo root, tooling, not dotfiles), each doing whatever the machine actually needs rather than making the user choose between "first time" and "update" variants:

- **`setup.sh`** (Linux/WSL): installs chezmoi if missing, then checks whether chezmoi's source dir already has a `.git` (via `chezmoi source-path`) to decide `chezmoi update` vs `chezmoi init --apply hiukky`. This is also what fixed a real bug: before this script existed, re-running the old raw `chezmoi init` one-liner on a machine that already had it initialized didn't reliably pull the latest commit.
- **`setup.ps1`** (Windows, works even with no WSL yet): self-elevates via `Start-Process -Verb RunAs` if not already admin, runs `wsl --install -d Ubuntu` if Ubuntu isn't already listed in `wsl -l -q` (idempotent), then chains into `wsl -d Ubuntu -- sh -c '$(curl -fsLS .../setup.sh)'`, i.e. it delegates to `setup.sh` rather than duplicating its logic.

Two things in `setup.ps1` are deliberately left as manual, unavoidable interruptions rather than something scripted around:

- **A possible restart.** If this is the machine's first time enabling WSL/virtualization Windows features, `wsl --install` may require a restart before the distro can actually run. There's no reliable way to survive a mandatory OS restart mid-script (a scheduled-task/RunOnce auto-resume was considered and rejected as unnecessary complexity/fragility for a one-time setup step). The script just tells the user to restart and re-run the same command, which then no-ops the already-done parts.
- **Linux username/password creation.** WSL requires this on a distro's first launch and provides no way to skip it. This is intentionally different from `dotfiles-test`'s throwaway `tester`/`tester` account (see below). A real environment's login shouldn't be auto-generated or hardcoded, so this step stays interactive on purpose.

Gotcha, same class as the `sdkmanager.bat` one above: `wsl.exe -l -q` writes to stderr when WSL isn't installed at all ("The Windows Subsystem for Linux is not installed..."). With `$ErrorActionPreference = "Stop"` that becomes a terminating error before `2>$null` can suppress it, so the WSL-detection line in `setup.ps1` locally relaxes it to `"Continue"` and restores `"Stop"` right after. Found by actually running this script against a genuinely fresh Windows 11 Pro VM with no WSL yet.

**Real incident worth knowing about:** running `chezmoi init` on this machine (via an earlier, non-smart version of this bootstrap flow) silently rewrote `~/.config/chezmoi/chezmoi.toml` from `.chezmoi.toml.tmpl`, which only defines `[data]`, not `sourceDir`. That wiped the `sourceDir = "/home/hiukky/dotfiles"` line documented at the top of this file, causing chezmoi to fall back to its default location and clone a second, divergent copy of this repo at `~/.local/share/chezmoi`. Fixed by manually restoring the `sourceDir` line. `setup.sh`'s update-vs-init detection reads `chezmoi source-path` *before* deciding, so as long as that line stays correct, future runs on this machine will correctly resolve to `chezmoi update` against `~/dotfiles` and never hit `chezmoi init` (and this rewrite) again. If `~/.config/chezmoi/chezmoi.toml` on this machine is ever missing the `sourceDir` line, that's why, and the fix is to add it back.

**Short URLs (`hiukky.com`):** `README.md`, `setup.ps1`, and `setup.sh` all reference `https://hiukky.com/setup.sh` and `.../setup.ps1` instead of the long `raw.githubusercontent.com` URLs. The `rewrites` that proxy those two paths straight to the corresponding `raw.githubusercontent.com` files now live in `vercel.json` in the `hiukky/hiukky` repo (the main portfolio site's Vercel project), not in this repo — this repo no longer has its own `vercel.json` or Vercel deployment. This used to run on a dedicated `get.hiukky.com` subdomain/project specifically to avoid touching the main site's config; that's no longer a concern, so the short URLs were consolidated onto the apex domain. `hiukky.com`'s DNS is managed by Vercel (`ns1`/`ns2.vercel-dns.com`), with a legacy Route53 zone also still resolvable for it, a leftover from a prior DNS provider — worth knowing if DNS for this domain ever needs touching, since a stale Route53 record silently shadowing the Vercel one is a real thing that happened here.

Quoting gotcha if this script is ever edited: `'$(curl -fsLS get.chezmoi.io)'` must stay **single-quoted** in the `.ps1` file. PowerShell only expands `$(...)` inside double-quoted strings or bare expressions. Inside single quotes it's passed through as a literal string, which is what lets the *Linux* `sh` (not PowerShell) perform that command substitution once it reaches WSL. Verified by hand before writing this file; don't "simplify" the quoting without re-testing (`wsl -d Ubuntu -- sh -c 'echo $(hostname)'` is a safe way to re-check it).

## Security

This repo is **public** on GitHub. Nothing added here is private, including full git history. Anything committed is effectively permanent and world-readable (rewriting history after the fact doesn't reliably scrub caches/forks/clones).

Rules for adding new files or editing existing ones:

- **Never commit live credentials.** Before `chezmoi add`-ing anything from `$HOME` (or pasting content into a tracked file), check it for tokens/keys/passwords first. `chezmoi add` copies file content verbatim with zero awareness of what's sensitive.
- Already confirmed excluded and must stay excluded: `~/.npmrc` (has an npm `_authToken`), `~/.config/gh/hosts.yml` (has a GitHub `oauth_token`), anything under `~/.ssh/` or `~/.gnupg/` (private keys), shell history files. The one exception is `~/.gnupg/gpg-agent.conf` (`private_dot_gnupg/gpg-agent.conf`), which holds only the passphrase cache lifetimes; nothing else under `~/.gnupg/` is ever added.
- If a secret must be referenced (e.g. a script needs an API key), use an environment variable read at runtime or a template that pulls from a local, gitignored file. Never inline the value.
- The install scripts under `.chezmoiscripts/` run automatically and unattended during `chezmoi apply`; only pipe `curl | sh`/`curl | bash` from a tool's own official install domain (as the existing scripts do: `get.chezmoi.io`, `starship.rs`, `mise.run`, `get.docker.com`, `get.scoop.sh`, plus binary/installer downloads straight from `dl.k8s.io`/`kind.sigs.k8s.io`/GitHub releases for `kubectl`/`kind`). The harness installers (`claude.ai`, `chatgpt.com`, OpenCode's) are no longer invoked here directly -- `uze setup` reaches them, and `uze setup inspect <harness>` names the route it used, which is worth checking after a uze upgrade. Don't add a new one without being sure of the source.
- Full git history (including the pre-chezmoi `legacy-2026-08-09` era) was scanned on 2026-08-09 for known secret patterns (API tokens, private key headers, AWS keys, etc.); clean. Re-run a similar scan (`git grep` over `git rev-list --all`) before making history public again after any future rewrite.

## History note

This repo's git history predates the chezmoi setup (old shell-script-based dotfiles). The pre-chezmoi state is also tagged at `legacy-2026-08-09` for reference.
<!-- uze:begin project:worktree-policy/a7cad0f194468ad7 -->
## Concurrent work isolation

This section is for an agent `uze workspace` launched. An agent started any other way can ignore it: nothing below applies to it, and the `uze agent work` commands it names refuse outside the workspace.

- As soon as a user message gives the conversation a clear topic — normally the first message — make naming your work your first command, before reading a file, planning or editing: `uze agent work name <type>/<subject>`. Types this project accepts: `feat|fix|docs|refactor|perf|test|build|ci|chore|style|revert`. The subject is ideally one or two words, never more than three, naming the intention, not a description of the task — `fix/branch-naming`, not `fix/correct-the-problem-with-agent-branch-names`. The command always updates your label. In a checkout of your own it also renames your branch; in the operator's checkout only your label changes. Work that reaches a commit still unnamed is named by UZE from that commit's subject. Name it again with the same command whenever the work turns out to be something else — the last name given is the one that stands. Invoke the command directly; do not merely say you will name the work.
- An agent UZE isolated works in a checkout of its own under `.worktrees/<id>`, on branch `agent/<id>`. If your working directory is inside `.worktrees/`, you are already isolated; do not switch branches.
- If your working directory is not inside `.worktrees/`, you are in the operator's own checkout, on the branch they are on: commit there, as you go, and never switch, reset, stash or clean it — the operator's uncommitted work is theirs. Nothing below about delivery applies to you; the branch keeps the name it has. Naming your work still applies here, first: it names your label, never their branch.
- Commit your work on your own branch, as you go. Never commit to, merge into, rebase, or reset the target branch: your branch is left for a person to integrate; commit on it and stop.
- If UZE tells you a rebase is paused in your checkout, resolve the conflicts preserving the intent of your change, run `git rebase --continue`, run the project's checks, and end your turn.
- Before spawning parallel subagents that write files, give each its own checkout: `uze agent work split <topic>` prints the path of one cut from your current commit — hand that path to the subagent. When it is done, commit in both checkouts and run `uze agent work join <topic>` to bring its commits onto your branch; on a conflict, resolve it in the subagent's checkout, run `git rebase --continue` there, and join again. `uze agent work list` shows them. Never make a worktree with Git for this: UZE only knows the checkouts it made. An agent in the operator's checkout has no branch of its own to join into, and runs its subagents one after another instead.
<!-- uze:end project:worktree-policy/a7cad0f194468ad7 -->
