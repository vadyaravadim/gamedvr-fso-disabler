# GameDVR & FSO Disabler

Maintainer notes for coding agents and the maintainer. Contributors start with [CONTRIBUTING.md](https://github.com/vadyaravadim/.github/blob/main/CONTRIBUTING.md); `rigpolice`, named below, is the maintainer's private website repository.

A single self-contained PowerShell script (`gamedvr-fso-disabler.ps1`) that turns off Game DVR / Xbox Game
Bar capture (the `AllowGameDVR` machine policy plus the per-user `GameDVR` values) and Fullscreen
Optimizations (the `GameConfigStore` FSE values) - eight registry values, listed in the `$tweaks` array.
Part of a family of six single-script Windows tuning tools that share this layout: one `.ps1`, `Run.bat`,
`PSScriptAnalyzerSettings.psd1`, and two thin workflows, `ci.yml` and `release.yml`, that call the family's
shared pipeline in `vadyaravadim/latency-toolbox-ci`.

**`-Status` skips elevation on purpose** - it only reads, and a UAC prompt for a read-only check is what
makes people stop checking. Unelevated, `HKCU` is the launching user's own hive, so `-UserSid` is not
needed there. The `irm | iex` rerun forwards `-Status`; dropping it would turn a read-only request into a
full elevated run that writes.

## Invariants the undo file depends on

- **The undo `.reg` is value-level, never `[-key]`.** A key-deletion stanza would also wipe values this
  tool never wrote (capture bitrate, hotkeys). A value that did not exist before is recorded as `"name"=-`;
  the empty key `reg import` may leave behind is harmless.
- **A run that changes nothing writes NO undo file.** A second run would otherwise snapshot the
  already-tweaked state, and double-clicking that newest file would "revert" to the tweak instead of the
  original. Do not make undo-file writing unconditional.
- **The original value TYPE is preserved** (`ConvertTo-RegValueText`): a foreign tweaker may have left one
  of these as `REG_SZ` / QWORD / binary, and the revert has to restore what was actually there. The
  target-state check is a strict `[int]` comparison for the same reason - a string `'0'` compares loosely
  equal to `0` but still has to be rewritten as a DWORD.
- **The launching user's SID is forwarded through UAC** (`-UserSid`). If UAC elevates into a different
  administrator account, `HKCU` in the elevated process is that account's hive and the per-user values land
  in the wrong profile. Never simplify this to plain `HKCU:`.
- **A piped run saves the script into the user profile, not `%TEMP%`.** The undo file is written next to
  the script, so it has to sit somewhere that survives automatic temp cleanup.

## The CI gates

The gates and the release job live in `.github/workflows/pipeline.yml` of `vadyaravadim/latency-toolbox-ci`,
not here: `ci.yml` runs it on every pull request and push to `main`, `release.yml` on a `v*` tag. Change a gate there.

**`main` moves only through a pull request, squashed or rebased, whose `ci` passed.** Its ruleset requires
`ci / psanalyzer`, `ci / ascii`, `ci / pester (5.1)` and `ci / pester (runner)` from GitHub Actions, the code
owner's approval, resolved conversations and a linear history. Any direct push is rejected, the maintainer's
included. The maintainer cannot approve their own pull request and bypasses the ruleset in it: push the branch,
open a pull request, wait for `ci`, then `gh pr merge --squash --admin`. That bypass skips red checks too, so look at
them first. The branch must be up to date with `main` (strict checks) and stays on GitHub after the merge. A commit
made on `main` locally goes to a branch first (`git push origin main:<branch>`), then through a pull request. A
pin bump that renames one of these checks needs the new name in the ruleset before the pull request merges. The
preview leg is not required: it only warns.

- **The ASCII gate - every tracked `.ps1` must be pure ASCII with no BOM.** Both halves are load-bearing: a
  BOM makes `irm | iex` choke on a leading U+FEFF, and non-ASCII in a BOM-less file turns into mojibake when
  Windows PowerShell 5.1 runs it with `-File`. Write `\uXXXX` regex escapes rather than literals; em-dashes
  and typographic quotes are the usual way this reds. Only `.ps1` files are checked - Markdown is free.
- **The lint gate - PSScriptAnalyzer over the whole repo, Error + Warning, any finding fails.** Suppressions
  live in `PSScriptAnalyzerSettings.psd1` with the reason written next to each rule; add a justified
  exclusion there instead of an inline suppression attribute. The file is the family's: lint fails unless it
  is byte-identical to the one in `vadyaravadim/latency-toolbox-ci` at the pinned commit, so change it there
  and copy it into all six repos. Lint also fails unless `ci.yml` and `release.yml` pin `latency-toolbox-ci`
  to the full SHA of the commit the run uses. It also checks syntax and .NET types against Windows
  PowerShell 5.1 (`PSUseCompatibleSyntax`/`PSUseCompatibleTypes`). The type check knows APIs only up to .NET
  Core 3.1, so a newer one such as `[Convert]::ToHexString` passes lint and only a test running under 5.1
  would catch it. `PSUseCompatibleCommands` stays off: it flagged every Pester 5 parameter against the
  Pester 3.4 built into 5.1.
- **The Pester gate runs every tracked `*.Tests.ps1` under Windows PowerShell 5.1 and the runner's `pwsh`,
  and both legs block the release.** `tests/gamedvr-fso-disabler.Tests.ps1` loads single functions from the
  script's syntax tree and runs the `irm | iex` rerun against a stub script, so it never touches this
  machine's settings; keep new tests that way, contributors run them on their own PCs. Test code stays
  5.1-safe: `Run.bat` and the elevated relaunch always run 5.1.

- **The `live` leg only warns, and `.github/live.ps1` is what it runs here.** On every pull request and push to `main` the
  pipeline runs that file on the real `windows-2022`, `windows-2025` and `windows-11-arm` images, under Windows PowerShell 5.1
  and the runner's `pwsh`, with the script run by the same PowerShell. The file seeds the eight values with a state unlike the target -
  absent, a foreign DWORD, a REG_SZ `'0'`, a QWORD, a REG_EXPAND_SZ, REG_BINARY and a REG_MULTI_SZ - and leaves a key that does not
  exist to the script, then runs the script from `$env:RUNNER_TEMP` and imports the undo file with `reg.exe`: `-Status` reports every
  value `->` and changes nothing; the apply exits 0 without an `ERROR:` line, prints the banner once, reports the eight values
  `->` and then eight `[OK ]` lines with the target values, writes exactly one undo file next to the script, not into the
  folder it was started from, whose eight lines keep each seeded type, and leaves every value a DWORD at its target with no other
  value of the three keys changed; a second apply finds nothing to do and writes no second undo file; `-Status` after the apply
  reports eight `ok` marks and changes nothing; and the import puts every value of the three keys back to the seeded kind and
  data. Afterwards the file puts the values and keys back as it found them, removes the undo file and checks that nothing appeared
  in the folder it was started from. It needs an elevated token and exits 1 without it. It never proves the `irm | iex`
  bootstrap, the self-elevation through UAC, the undo after a sign-out or the effect of the change. It is `continue-on-error`, in no
  ruleset and not in the release's `needs:`.

## Release - the tag is the version

Pushing a `vX.Y.Z` tag to a commit of `main` releases that version (`git tag vX.Y.Z <sha>`, then
`git push origin vX.Y.Z`): the pipeline gates that commit, stamps the version into `.VERSION`, hashes the script,
attests build provenance, publishes to the PowerShell Gallery and, last, creates the GitHub Release. The release
stops before anything is written when a gate fails, the commit is not on `main`, the tag is not `vX.Y.Z`, or the
version is lower than the highest `v*` tag. Nothing ships from a push to `main`.

- **The `irm | iex` URL is `releases/latest/download/gamedvr-fso-disabler.ps1` - in the README AND in the
  script's bootstrap download, never `raw.githubusercontent.com/.../main`.** That is what keeps the
  sentence above true for the one-liner, and makes the saved copy byte-identical to the attested asset.
- **`ci.yml` and `release.yml` pin `pipeline.yml` of `vadyaravadim/latency-toolbox-ci` to the same full
  commit SHA, with its version tag as a comment.** There the release job `needs:` the lint, ASCII and Pester
  jobs of the same run, on the same commit: the push-triggered `ci` runs on `main` do not block a release,
  and a PSGallery version cannot be re-published. A pipeline change reaches this repo only when the pin
  moves: Dependabot proposes the bump monthly, a hand bump changes both lines together (lint fails while
  they differ), and reverting the whole bump - including a `PSScriptAnalyzerSettings.psd1` copy it brought -
  undoes it.
- **The provenance is signed by `pipeline.yml` of `vadyaravadim/latency-toolbox-ci`, not by this repo.**
  `gh attestation verify` needs
  `--signer-workflow vadyaravadim/latency-toolbox-ci/.github/workflows/pipeline.yml` (SECURITY.md); 1.0.1 to
  1.1.0 were signed by this repo's own `release.yml`, 1.0.0 carries no provenance. Never rename or
  delete `latency-toolbox-ci`: GitHub does not redirect a renamed reusable workflow, so every caller breaks.
- **`NUGET_API_KEY` is a secret of the `release` environment, which only `v*` tags can use; the repository has no
  secret of that name.** `release.yml` passes it by name and the shared pipeline's release job runs in that
  environment, so no workflow on a branch can read the key. Rotate it with `gh secret set NUGET_API_KEY
  --env release`.
- **Only the maintainer can create a `v*` tag, nobody can move or delete one (tag rulesets), and releases are
  immutable (repo setting).** A broken release is fixed by releasing a new patch version, never by re-tagging.
- **Tag only a commit of `main` whose `ci` is green, and check the number twice.** A tag whose release fails on the
  code burns that version, and a tag with a too high number blocks every lower version after it.
- **Finish a failed release with "Re-run failed jobs" on that run, not a new run.** The re-run builds the
  same commit with the same pinned pipeline: the Gallery step (`.github/Publish-GalleryScript.ps1` of
  `vadyaravadim/latency-toolbox-ci`) skips a version already there with identical bytes and fails on
  different bytes. A run cancelled during the GitHub Release step can leave a draft - delete it before
  re-running. Release the next version instead only when that run is older than 30 days and can no longer
  be re-run. A failure inside the pipeline itself needs a fixed `latency-toolbox-ci` version, a bump here and
  the tag of the next version: the tagged commit keeps the old pin.
- **The release notes are generated by GitHub from the merged pull requests, and the release fails when the
  generated body holds no pull-request link.** `.github/release.yml` of this repo maps labels to the note
  categories. Land changes through pull requests with user-facing English titles: the title becomes the
  release-notes line, so it says what changed on the user's machine and why it matters, not what the diff
  touched. A fix says what was broken and what it cost them.
  The labels are `enhancement`, `bug`, `documentation` and `dependencies`; none means Other.

Do NOT bump `.VERSION` in the `.ps1` by hand - it is a placeholder the workflow overwrites, and a
hand-edited value that disagrees with the tag would only mislead whoever reads the committed file.
**The placeholder is `0.0.0` and must stay exactly that**: the banner reads its own `.VERSION` line and
prints `dev build` for `0.0.0`, the stamped tag otherwise. It used to be `1.0.0`, which is also a real tag,
so a clone of `main` was indistinguishable from the v1.0.0 release.

## README claims

**The README claims only what a published measurement shows** (the companion article, `bench/results`).
An effect nobody measured, on frame times, DPC latency, stutter or input lag, is attributed to the guides
that recommend the tweak or marked as not measured, never stated as fact, and the star ask names no
effect. Frame time and ISR/DPC time are not input lag. The method lives in rigpolice's
`bench-methodology.md`, section "Conclusions".

## The RigPolice pages that mirror this script

- **The hub card.** `src/lib/latency-toolbox.ts` in the rigpolice repo holds this script's card on
  https://rigpolice.com/system/latency-toolbox/: what it does, what was measured with it, and whether it
  writes an undo file. A release that changes any of those updates the card in the same pass; nothing
  there reads this repo, so the card drifts silently otherwise.
