# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Each released section below IS the GitHub Release body for that version: `release.yml` releases the newest
section, copies it verbatim into the release, and fails before anything is tagged or published if the
section is empty or its compare link at the bottom is missing.

## [Unreleased]

## [1.2.1] - 2026-12-25

### Fixed

- The undo file now restores expandable, multi-line and untyped values with their original type. If another
  tweaker had left one of the eight values as expandable text (`REG_EXPAND_SZ`), the undo restored it as
  plain text with the variables already filled in, a `REG_NONE` value came back as binary, and a multi-line text value (`REG_MULTI_SZ`) stopped the
  script before it changed anything. Values that were normal numbers or missing were always restored correctly.

## [1.2.0] - 2026-11-12

### Added

- Each release also carries `gamedvr-fso-disabler.ps1.sigstore.json`, the script's signed build provenance, as
  a file next to it.
- The README's Quick Start says how to check a downloaded script before running it, and SECURITY.md now
  starts with `gh release verify-asset`, which works for every immutable release whichever workflow built it.
- The README FAQ says how to remove the script and the files it leaves behind.
- The README has Requirements and Disclaimer sections like the other five scripts.

### Changed

- Releases are tagged only after every check has passed on the commit they are built from, and the
  PowerShell Gallery package always holds the same file as the GitHub release.
- Before a release is published, the script is now checked against the syntax and .NET types of Windows
  PowerShell 5.1, the version `Run.bat` and the elevated relaunch run it under.
- Checking that a downloaded script was built from this repository takes a new `gh attestation verify` command
  from this release on: releases are now built by the release workflow all six RigPolice scripts share.
  SECURITY.md has both commands.
- On the PowerShell Gallery the script page links this changelog as its release notes, shows the license's
  copyright line, and lists the script for both Windows PowerShell and PowerShell 7.
- The FAQ no longer calls disabling FSO "the standard fix" or ranks the next stutter suspects as fact; neither
  is measured, and the answers now say so.

## [1.1.0] - 2026-10-03

### Added

- `-Status` shows all eight values next to their targets and changes nothing. It needs no admin rights,
  so checking whether a Windows update turned Game DVR or Fullscreen Optimizations back on no longer
  costs a UAC prompt - or a hand-typed registry query that covered only two of the eight values.

### Changed

- A successful run now ends with one line linking to this repo and asking for a star, so people who got
  the one-liner from an article or a chatbot know where the tool lives. It is printed only after the
  tweaks were applied.

### Fixed

- A value another tweaker had left as text (`"0"` instead of the number 0) showed as `= 0 -> 0` next to a
  "will change" mark, so it looked like the script was about to rewrite something already correct. It
  now shows the value with its type, e.g. `'0' (String, not DWORD) -> 0`. What gets written, and what the
  undo file restores, is unchanged.
- The README's first install method, the PowerShell Gallery, failed in the Windows PowerShell 5.1 that
  comes with Windows: `Install-Script` stopped with "Administrator rights are required", and the installed
  script was then blocked by the default execution policy. The one-liner, which works in any PowerShell,
  is now listed first, and the Gallery route is marked as PowerShell 7.
- After the `irm | iex` one-liner, the PowerShell window you ran it from was left treating every error as
  fatal, so a later command or another script in that window could stop on an error it would normally
  shrug off. The one-liner no longer changes that setting in your window.
- Run from a folder with `[` or `]` in its path, the script stopped at once with "A parameter cannot be
  found that matches parameter name 'Raw'". It now runs, and writes its undo file, from any folder.
- The sample output in the README showed a banner without the version and stopped before the end of the
  run; it now matches what the script prints.

## [1.0.3] - 2026-09-23

### Added

- The banner shows the script version (`GAMEDVR + FSO DISABLER v1.0.3`), so you can tell at a glance
  whether the copy you are running is the current release - and a bug report that includes the output
  says which version it is about. A copy cloned or zipped from `main` rather than taken from a release
  says `dev build`.

### Changed

- The `irm ... | iex` one-liner, and the copy it saves into your user profile, now download the latest
  tagged release instead of whatever sits on `main`. Until now the one-liner ran - as Administrator - a
  file that had not been through the release checks and had no checksum or provenance behind it. It is
  now byte-for-byte the release asset, so `SHA256SUMS.txt` and `gh attestation verify` cover it too. The
  old command keeps working; swap the URL for the one in the README when convenient.
- A release is no longer published unless `lint` and `ascii-check` pass on the tagged commit.

## [1.0.2] - 2026-09-05

### Changed

- `Run.bat` now waits for a keypress before its window closes, so if the launch itself fails - the
  script blocked or missing next to it - the reason stays on screen instead of the window vanishing.

### Fixed

- The copy a piped `irm ... | iex` run saves into your user profile was written with a UTF-8 BOM, which
  then broke running that saved copy through `irm | iex` again - the parser chokes on the leading byte
  order mark. It is now written without one.

## [1.0.1] - 2026-07-19

### Added

- The tool runs from a one-line `irm ... | iex` command. A piped run has no file on disk, and this tool
  writes its undo file next to the script, so the run saves itself into your user profile first and reruns
  from there - the `.reg` undo lands beside it and survives, which it would not have in `%TEMP%`. An
  existing copy that differs is kept as `.bak` rather than overwritten.
- Published to the PowerShell Gallery: `Install-Script gamedvr-fso-disabler`.
- Every tagged release ships a `SHA256SUMS.txt` alongside the script plus a signed build-provenance
  attestation, so you can verify the file you downloaded is the one the workflow built from this source.

### Fixed

- Non-ASCII characters in the script showed up as mojibake when Windows PowerShell 5.1 ran the file with
  `-File`. The script is now pure ASCII with no BOM, and a CI check keeps it that way: a BOM would break
  `irm | iex`, and non-ASCII in a BOM-less file breaks the 5.1 `-File` path.
- A failed elevation now prints the actual reason and keeps the window open, instead of the console closing
  on an empty screen. Elevation can fail for reasons other than a refused UAC prompt - a disabled UAC
  service, for one - and the old message assumed a refusal.

## [1.0.0] - 2026-07-18

### Added

- First release. Turns off Game DVR / Xbox Game Bar background capture through the documented
  `AllowGameDVR` machine policy plus the per-user `GameDVR` values, and turns off Fullscreen Optimizations
  globally through the `GameConfigStore` FSE values - eight values in total, each printed with its current
  and target state before anything is written. The changes take hold once you sign out and back in.
- Writes a `.reg` undo file next to the script before making any change, holding the previous state of
  every value. Double-clicking the `gamedvr_fso_undo_*.reg` it leaves behind reverts everything. The
  snapshot is value-level rather than whole-key, so reverting cannot wipe settings this tool never wrote -
  your capture bitrate and hotkeys are left alone.
- A run that finds every value already at target changes nothing and writes no undo file, so a repeat run
  cannot leave you with a "revert" file that restores the tweaked state instead of the original.
- Forwards the launching user's SID through the UAC prompt. When UAC elevates into a different
  administrator account, `HKCU` in the elevated process is that other account's hive, and the per-user
  values would have silently landed in the wrong profile.
- Preserves the original value type in the undo file. A value another tweaker left behind as a string or a
  binary blob instead of a DWORD is snapshotted as what it actually was, so the revert restores it exactly.
  A value that was absent before the run is recorded as absent, so reverting deletes it again rather than
  leaving this tool's own DWORD behind.
- Self-elevates through UAC: double-click the bundled `Run.bat` or start the script yourself, and it asks
  for admin rights on its own. It keeps the elevated window open on both success and error, runs on
  Windows 10 and Windows 11, and depends on nothing outside Windows.

[Unreleased]: https://github.com/vadyaravadim/gamedvr-fso-disabler/compare/v1.2.1...HEAD
[1.2.1]: https://github.com/vadyaravadim/gamedvr-fso-disabler/compare/v1.2.0...v1.2.1
[1.2.0]: https://github.com/vadyaravadim/gamedvr-fso-disabler/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/vadyaravadim/gamedvr-fso-disabler/compare/v1.0.3...v1.1.0
[1.0.3]: https://github.com/vadyaravadim/gamedvr-fso-disabler/compare/v1.0.2...v1.0.3
[1.0.2]: https://github.com/vadyaravadim/gamedvr-fso-disabler/compare/v1.0.1...v1.0.2
[1.0.1]: https://github.com/vadyaravadim/gamedvr-fso-disabler/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/vadyaravadim/gamedvr-fso-disabler/releases/tag/v1.0.0
