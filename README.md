<div align="center">

# GameDVR & Fullscreen Optimizations Disabler

**Disable Fullscreen Optimizations globally and turn off Game DVR. One command.**

An open-source PowerShell script for Windows 10/11 players who would rather not tick "Disable fullscreen optimizations" on every game's `.exe`. It writes account-wide registry values meant to turn **Fullscreen Optimizations (FSO)** off, though some games ignore them, and it turns off **Game DVR / Xbox Game Bar capture**.
Nothing to install, no dependencies. A `.reg` undo file is saved first. [See what a run prints](#before--after). We have not measured the effect on FPS, stutter or input lag.

[![ci](https://img.shields.io/github/actions/workflow/status/vadyaravadim/gamedvr-fso-disabler/ci.yml?label=ci&logo=powershell)](https://github.com/vadyaravadim/gamedvr-fso-disabler/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Windows 10/11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?logo=windows)](https://www.microsoft.com/windows)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white)](https://docs.microsoft.com/en-us/powershell/)
[![Latest release](https://img.shields.io/github/v/release/vadyaravadim/gamedvr-fso-disabler)](https://github.com/vadyaravadim/gamedvr-fso-disabler/releases)
[![PowerShell Gallery](https://img.shields.io/powershellgallery/v/gamedvr-fso-disabler?logo=powershell&label=PS%20Gallery)](https://www.powershellgallery.com/packages/gamedvr-fso-disabler)
[![GitHub Stars](https://img.shields.io/github/stars/vadyaravadim/gamedvr-fso-disabler?style=social)](https://github.com/vadyaravadim/gamedvr-fso-disabler/stargazers)

**Part of the [RigPolice Latency Toolbox](https://rigpolice.com/system/latency-toolbox/?utm_source=github&utm_medium=readme&utm_campaign=gamedvr-fso-disabler) — six open-source Windows latency scripts, with what we measured and what we have not yet**

If it works for you, a ⭐ helps others find it.

</div>

---

## Quick Start

**Easiest — one line, in any PowerShell** (it self-elevates):

```powershell
irm https://github.com/vadyaravadim/gamedvr-fso-disabler/releases/latest/download/gamedvr-fso-disabler.ps1 | iex
```

The script downloads itself to `%USERPROFILE%\gamedvr-fso-disabler.ps1` (not a temp folder) on purpose: the `gamedvr_fso_undo_*.reg` rollback file is written next to it and must survive automatic temp cleanup. An existing copy at that path that differs is kept as `.bak`.

**Check it before it runs:** download `gamedvr-fso-disabler.ps1` from the [latest release](https://github.com/vadyaravadim/gamedvr-fso-disabler/releases/latest), verify it as [SECURITY.md](SECURITY.md#verifying-a-release) shows, then run that file with `powershell -ExecutionPolicy Bypass -File .\gamedvr-fso-disabler.ps1`.

**From the PowerShell Gallery**, in PowerShell 7 (`pwsh`):

```powershell
Install-Script gamedvr-fso-disabler
gamedvr-fso-disabler                 # then run it by name (open a NEW PowerShell window first, so the Scripts folder is on PATH)
```

The script self-elevates. Update later with `Update-Script gamedvr-fso-disabler`. Not in the Windows PowerShell 5.1 that comes with Windows: there `Install-Script` wants an admin console and the default execution policy blocks the installed script — use the one-liner instead.

**Or clone:**

```powershell
git clone https://github.com/vadyaravadim/gamedvr-fso-disabler.git
cd gamedvr-fso-disabler
.\Run.bat
```

**Or download the ZIP** (no PowerShell needed): click **Code ▸ Download ZIP** at the top of this page, unzip, then double-click **`Run.bat`** and click **Yes** on the UAC prompt.

Whichever method you use: click **Yes** on the UAC prompt (the script requests admin rights on its own), then **sign out and back in** (or reboot). No parameters, no configuration.

### Running it again

To re-apply after a Windows update resets the values, run it the way you installed it:

| Installed via | Command |
|---------------|---------|
| PowerShell Gallery (PowerShell 7) | `gamedvr-fso-disabler` |
| ZIP or clone | `.\Run.bat` from the script's folder |
| One-liner | `powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\gamedvr-fso-disabler.ps1"` |

**Just checking?** Add `-Status` to any of these commands: it shows every value next to its target and changes nothing, so it needs no admin rights. That is the quick way to see whether an update reset them.

Calling `.\gamedvr-fso-disabler.ps1` directly only works if your execution policy allows scripts — Windows blocks them by default, which is what `Run.bat` and `-ExecutionPolicy Bypass` get around.

## What It Does

1. **Backs up** the previous state of every value it touches to a timestamped `gamedvr_fso_undo_*.reg` file next to the script — **before** changing anything
2. **Disables Game DVR / Game Bar capture** — the machine-wide `AllowGameDVR` policy (the same value gpedit sets) plus the per-user capture toggles
3. **Disables Fullscreen Optimizations** globally via the `GameConfigStore` FSE values. A game can still ignore them: see [the FAQ](#can-i-disable-fullscreen-optimizations-globally-for-all-games)

Rollback = double-click the undo file, then sign out/in. Nothing else is touched — Game Mode, Game Bar hotkeys, and encoding settings stay as they are.

## Before & After

A one-liner run of v1.1.0 on our Windows 11 26H2 test PC, after we turned Game DVR and Fullscreen Optimizations back on (2026-11-07):

```
Script saved to: C:\Users\you\gamedvr-fso-disabler.ps1 (the undo file will be written next to it)

===================================
  GAMEDVR + FSO DISABLER v1.1.0
===================================

Current state -> target:
  [->] AllowGameDVR = (absent) -> 0  (Game Recording policy (machine-wide kill switch))
  [->] AppCaptureEnabled = 1 -> 0  (Game Bar capture (recording, screenshots))
  [ok] HistoricalCaptureEnabled = 0 -> 0  (Background recording ("Record what happened"))
  [->] GameDVR_Enabled = 1 -> 0  (Game DVR (per-user toggle))
  [->] GameDVR_FSEBehaviorMode = 0 -> 2  (Fullscreen Optimizations (2 = off))
  [->] GameDVR_HonorUserFSEBehaviorMode = 0 -> 1  (Honor the FSE behavior set above)
  [->] GameDVR_DXGIHonorFSEWindowsCompatible = 0 -> 1  (Apply FSE behavior to DXGI (compat path))
  [ok] GameDVR_EFSEFeatureFlags = 0 -> 0  (Enhanced FSE features off)

Undo file saved: C:\Users\you\gamedvr_fso_undo_20261107_172504.reg

Applying...
  [OK ] AllowGameDVR = 0
  [OK ] AppCaptureEnabled = 0
  [OK ] HistoricalCaptureEnabled = 0
  [OK ] GameDVR_Enabled = 0
  [OK ] GameDVR_FSEBehaviorMode = 2
  [OK ] GameDVR_HonorUserFSEBehaviorMode = 1
  [OK ] GameDVR_DXGIHonorFSEWindowsCompatible = 1
  [OK ] GameDVR_EFSEFeatureFlags = 0

===================================
  DONE
===================================

Applied:
  - Game DVR / Game Bar capture: DISABLED (policy + user values)
  - Fullscreen Optimizations: DISABLED (globally, for this user)

SIGN OUT and back in (or reboot) for all changes to take effect.
Revert any time: double-click the undo file above, then sign out/in.

Useful? A star on GitHub helps others find it: https://github.com/vadyaravadim/gamedvr-fso-disabler
```

> `[ok]` = already at the target value on this machine, `[->]` = will be changed. Values already correct are still recorded in the undo file. If **all** values are already at target, the script changes nothing and writes no undo file.

## Settings Changed

| Key | Value | After | What it controls |
|-----|-------|-------|------------------|
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR` | `AllowGameDVR` | **0** | Windows Game Recording and Broadcasting policy for the whole PC (what gpedit sets), documented for Pro, Enterprise, Education and IoT Enterprise |
| `HKCU\...\CurrentVersion\GameDVR` | `AppCaptureEnabled` | **0** | Game Bar capture: recording, screenshots, broadcast |
| `HKCU\...\CurrentVersion\GameDVR` | `HistoricalCaptureEnabled` | **0** | Background recording ("Record what happened") |
| `HKCU\System\GameConfigStore` | `GameDVR_Enabled` | **0** | Game DVR per-user toggle |
| `HKCU\System\GameConfigStore` | `GameDVR_FSEBehaviorMode` | **2** | Fullscreen Optimizations behavior (2 = off) |
| `HKCU\System\GameConfigStore` | `GameDVR_HonorUserFSEBehaviorMode` | **1** | Make Windows honor the FSE behavior above |
| `HKCU\System\GameConfigStore` | `GameDVR_DXGIHonorFSEWindowsCompatible` | **1** | Apply the FSE behavior on the DXGI compatibility path |
| `HKCU\System\GameConfigStore` | `GameDVR_EFSEFeatureFlags` | **0** | Enhanced fullscreen-exclusive features off |

All values are DWORD. `AllowGameDVR` is a [documented Microsoft policy](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-applicationmanagement#allowgamedvr). We found no Microsoft documentation for the `GameConfigStore` values. They come from tweak guides, and the guides differ: some set `GameDVR_FSEBehavior`, which this script leaves alone.

## The Problem: What Game DVR and FSO Do

**Game DVR** is the recording backend of the Xbox Game Bar. With background recording ("Record what happened") on, it records the game continuously so it can save the last moments on demand. On our Windows 11 machine that was already off (the `[ok]` row in the output above), so check **Settings ▸ Gaming ▸ Captures** before you blame it.

**Fullscreen Optimizations** take a game that asks for fullscreen exclusive and run it in what [Microsoft calls](https://devblogs.microsoft.com/directx/demystifying-full-screen-optimizations/) "a highly optimized borderless windowed format", so overlays and fast Alt-Tab work. Microsoft says almost all users get the same performance as in fullscreen exclusive. Its post also covers what to do about "performance regression or input lag": turn the feature off for that game. This script uses account-wide registry values instead of going exe by exe.

**What people turn them off for:**

- Frame drops or stutter that tweak guides blame on Game Bar capture
- Input lag or frame pacing problems that guides blame on Fullscreen Optimizations

We have not measured the effect of either on frame times yet. Turn them off, compare your own frame-time graph, and undo if nothing changed.

## Requirements

| | |
|---|---|
| **Windows** | 10, 11 |
| **PowerShell** | Windows PowerShell 5.1 (ships with Windows 10/11); PowerShell 7 works too |
| **Rights** | Administrator (the script self-elevates via UAC); `-Status` needs none |

## Verify

After signing back in:

- Run the script with `-Status` (no admin rights needed): all eight values should show `[ok]`.
- **Settings ▸ Gaming ▸ Captures**: "Record what happened" should be off.
- Press **Win+G**: Game Bar itself still opens. Only its capture is turned off.

## Reverting

Double-click the `gamedvr_fso_undo_*.reg` file saved next to the script, confirm the merge, then sign out and back in. It restores the previous state of every value and deletes the ones that didn't exist before (like the `AllowGameDVR` policy on a default system). Up to v1.2.0 there were rare exceptions: a value another tool had left as `REG_EXPAND_SZ` came back as plain text, and a `REG_NONE` value came back as binary. Later versions restore both types.

Ran the script several times? A run that finds nothing to change writes no undo file. If several runs did change values (something re-enabled them in between), apply their undo files newest-to-oldest — only the oldest holds the original state.

## FAQ

### What is Game DVR?

Game DVR is the recording backend of the **Xbox Game Bar**. It powers background recording ("Record what happened"), clips, and screenshots.

### Does disabling Game DVR increase FPS?

We have not measured it. Turning Game DVR off stops background recording if it was running; on our Windows 11 machine it was off already.
### What are Fullscreen Optimizations in Windows 11?

A Windows feature that runs fullscreen exclusive games as an optimized borderless window. The game still believes it is in fullscreen exclusive, and Windows can put overlays on top or switch away quickly. [Microsoft's post](https://devblogs.microsoft.com/directx/demystifying-full-screen-optimizations/) explains how it works.

### Should I disable Fullscreen Optimizations?

Only if a game gives you trouble. If your games run flawlessly, leave it on. We have not measured it in any game, so compare the same game before and after. Turning FSO off may have costs: [one guide](https://blog.tempered.to/blog/disable-fullscreen-optimizations) warns about slower Alt-Tab and overlay problems, and the [FsoTuner](https://github.com/Fodi9159/FsoTuner) README says its own FSO-off preset may affect overlays, HDR and color management. The undo file takes you back.

### Can I disable Fullscreen Optimizations globally, for all games?

You can set it for your whole Windows account in the registry, which is what this script does, but not every game follows it. The README of [FsoTuner](https://github.com/Fodi9159/FsoTuner), another FSO tool, says some games ignore the global values entirely. For those, use the per-game checkbox below.

### How do I disable Fullscreen Optimizations for one game?

Use the checkbox built into Windows. Right-click the game's `.exe`, open **Properties ▸ Compatibility**, tick **Disable fullscreen optimizations** and click **OK**. If only one game gives you trouble, this is the better choice and you don't need the script.

### Is it safe?

It's reversible. The script changes only the eight registry values [listed above](#settings-changed), and it writes a `.reg` undo file with their previous state **before** touching anything. `AllowGameDVR` is a documented policy; the `GameConfigStore` values are not documented by Microsoft as far as we could find. If something behaves worse afterwards, double-click the undo file and sign out/in.

### Does this uninstall or break Xbox Game Bar?

No. The Game Bar app stays installed and Win+G still opens it — only **capture** (recording, screenshots, background DVR) is disabled. Game Mode is untouched too. If you want the app itself gone, this script is the wrong tool: run `Get-AppxPackage Microsoft.XboxGamingOverlay | Remove-AppxPackage` in PowerShell. It removes the app for your account, and the undo file will not bring it back. If a "We can't open this 'ms-gamebar' link" popup appears afterwards, [ms-gamebar-fix](https://github.com/ajw0/ms-gamebar-fix) is built to disable it.

### How is this different from setting it in gpedit / Settings?

The policy part is identical: `AllowGameDVR = 0` **is** the gpedit setting "Enables or disables Windows Game Recording and Broadcasting". In Settings you can turn off background recording under **Gaming ▸ Captures**. The script adds the per-user capture and FSO values in the same run and saves an undo file first. Windows Home has no gpedit. The script writes the same values there, but Microsoft lists this policy only for Pro, Enterprise, Education and IoT Enterprise, and we have no test result from Home.

### How is this different from debloaters like Win11Debloat or O&O ShutUp10?

Those cover many Windows settings. This does **one** focused tweak, Game DVR + FSO, with a per-run undo file. If you also want to remove apps or change privacy settings, a debloater is the better choice.

### Do the changes survive a reboot? A Windows update?

Reboots: yes, they're plain registry values. A Windows feature update may reset them. Check with `-Status`, and if something changed, [run the script again](#running-it-again).

### Why does a game still stutter after this?

We have not measured whether turning off capture or FSO changes stutter. Guides go on to GPU driver overlays (GeForce Experience / ReLive), CPU core parking, legacy-mode interrupts and timer resolution; the last three have their own scripts among the [related utilities](#related), and each README says what we measured and what we have not.

### How do I remove the script itself?

Apply the undo files first if you want the old values back (see [Reverting](#reverting)). Then delete what the script left: with the one-liner, `gamedvr-fso-disabler.ps1`, a `gamedvr-fso-disabler.ps1.bak` if there is one, and the `gamedvr_fso_undo_*.reg` files in `%USERPROFILE%`; with the ZIP or a clone, the folder. From the PowerShell Gallery, the undo files sit in the folder `(Get-InstalledScript gamedvr-fso-disabler).InstalledLocation` prints; delete them, then run `Uninstall-Script gamedvr-fso-disabler`. The script installs nothing else.

## Related

- [CPU Parking Disabler](https://github.com/vadyaravadim/cpu-parking-disabler) — disable CPU core parking on Windows 10/11, with the parked-core count shown before and after
- [MSI Mode Utility](https://github.com/vadyaravadim/msi-mode-utility) — enable MSI mode (Message Signaled Interrupts) for GPU, USB, network & audio devices
- [Interrupt Affinity Utility](https://github.com/vadyaravadim/interrupt-affinity-utility) — pin GPU, network, USB & audio interrupts to specific CPU cores (P/E-core aware)
- [Timer Resolution Utility](https://github.com/vadyaravadim/timer-resolution-utility) — set 0.5 ms timer resolution, disable dynamic tick, un-force HPET — with a built-in Sleep(1) benchmark
- [Remove Hidden Devices](https://github.com/vadyaravadim/remove-hidden-devices) — remove ghost / hidden devices left behind by unplugged USB sticks, headsets & dongles cluttering Device Manager

Also from the author: [RigPolice Probe](https://github.com/vadyaravadim/rigpolice-probe) (beta) reads your BIOS settings and sensors from Windows and compares two snapshots. It is checked on one MSI board so far, so reports from other boards help.

Same idea across the series: one transparent PowerShell script, no binaries, you see exactly what changes.

## Disclaimer

The script changes one machine-wide policy and seven per-user registry values and writes a `.reg` undo file first; double-clicking it puts them back. Use at your own risk.

## License

[MIT](LICENSE) — use at your own risk.

---

<div align="center">

If this helped, consider giving it a ⭐

[Report Issues](https://github.com/vadyaravadim/gamedvr-fso-disabler/issues)

</div>
