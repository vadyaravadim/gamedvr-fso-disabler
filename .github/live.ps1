param(
    [Parameter(Mandatory)][string]$Script,
    [Parameter(Mandatory)][string]$Root,
    [Parameter(Mandatory)][string]$Ps
)

$ErrorActionPreference = 'Stop'
$Script = (Resolve-Path -LiteralPath $Script).Path
$folder = Split-Path -Parent $Script
$problems = [System.Collections.Generic.List[string]]::new()
$label = 'start'
$dvr = 'Software\Microsoft\Windows\CurrentVersion\GameDVR'
$gcs = 'System\GameConfigStore'
$targets = [ordered]@{
    AllowGameDVR                          = @{ Hive = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Value = 0; Seed = $null }
    AppCaptureEnabled                     = @{ Hive = 'HKCU'; Path = $dvr; Value = 0; Seed = @{ Exists = $true; Kind = 'DWord'; Data = [int]1 } }
    HistoricalCaptureEnabled              = @{ Hive = 'HKCU'; Path = $dvr; Value = 0; Seed = $null }
    GameDVR_Enabled                       = @{ Hive = 'HKCU'; Path = $gcs; Value = 0; Seed = @{ Exists = $true; Kind = 'String'; Data = '0' } }
    GameDVR_FSEBehaviorMode               = @{ Hive = 'HKCU'; Path = $gcs; Value = 2; Seed = @{ Exists = $true; Kind = 'QWord'; Data = [long]1 } }
    GameDVR_HonorUserFSEBehaviorMode      = @{ Hive = 'HKCU'; Path = $gcs; Value = 1; Seed = @{ Exists = $true; Kind = 'ExpandString'; Data = '%SystemRoot%\System32' } }
    GameDVR_DXGIHonorFSEWindowsCompatible = @{ Hive = 'HKCU'; Path = $gcs; Value = 1; Seed = @{ Exists = $true; Kind = 'Binary'; Data = [byte[]](1, 0) } }
    GameDVR_EFSEFeatureFlags              = @{ Hive = 'HKCU'; Path = $gcs; Value = 0; Seed = @{ Exists = $true; Kind = 'MultiString'; Data = [string[]]('a', 'b c') } }
}
foreach ($name in $targets.Keys) { $targets[$name].Name = $name }
$undoText = @{
    absent       = '^"{0}"=-$'
    DWord        = '^"{0}"=dword:00000001$'
    String       = '^"{0}"="0"$'
    QWord        = '^"{0}"=hex\(b\):01,00,00,00,00,00,00,00$'
    ExpandString = '^"{0}"=hex\(2\):'
    Binary       = '^"{0}"=hex:01,00$'
    MultiString  = '^"{0}"=hex\(7\):'
}
$keys = @($targets.Values | ForEach-Object { "$($_.Hive)|$($_.Path)" } | Select-Object -Unique | ForEach-Object {
    $hive, $path = $_ -split '\|', 2
    @{ Hive = $hive; Path = $path }
})

function Write-Note([string[]]$Lines) { foreach ($l in $Lines) { Write-Host $l } }
function Add-Problem([string]$Text) { $problems.Add("$label - $Text"); Write-Host "PROBLEM: $Text" }
function Get-UndoFiles { @(Get-ChildItem -LiteralPath $folder -Filter 'gamedvr_fso_undo_*.reg' | ForEach-Object Name | Sort-Object) }
function Get-Hive($Setting) {
    if ($Setting.Hive -eq 'HKLM') { [Microsoft.Win32.Registry]::LocalMachine } else { [Microsoft.Win32.Registry]::CurrentUser }
}
function Open-SettingKey($Setting, [bool]$Writable) {
    if ($Writable) { Get-Hive $Setting | ForEach-Object { $_.CreateSubKey($Setting.Path) } }
    else { Get-Hive $Setting | ForEach-Object { $_.OpenSubKey($Setting.Path) } }
}
function Test-KeyExists($Setting) {
    $key = Open-SettingKey $Setting $false
    if ($key) { $key.Close(); return $true }
    $false
}
function Get-SettingState($Setting) {
    $absent = [pscustomobject]@{ Exists = $false; Kind = $null; Data = $null }
    $key = Open-SettingKey $Setting $false
    if (-not $key) { return $absent }
    try {
        if (@($key.GetValueNames()) -notcontains $Setting.Name) { return $absent }
        [pscustomobject]@{
            Exists = $true
            Kind   = $key.GetValueKind($Setting.Name)
            Data   = $key.GetValue($Setting.Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        }
    } finally { $key.Close() }
}
function Set-SettingState($Setting, $State) {
    if (-not $State.Exists -and -not (Test-KeyExists $Setting)) { return }
    $key = Open-SettingKey $Setting $true
    try {
        if ($State.Exists) { $key.SetValue($Setting.Name, $State.Data, [Microsoft.Win32.RegistryValueKind]$State.Kind) }
        else { $key.DeleteValue($Setting.Name, $false) }
    } finally { $key.Close() }
}
function Remove-EmptyKey($Setting) {
    $key = Open-SettingKey $Setting $false
    if (-not $key) { return }
    $empty = $key.ValueCount -eq 0 -and $key.SubKeyCount -eq 0
    $key.Close()
    if ($empty) { Get-Hive $Setting | ForEach-Object { $_.DeleteSubKey($Setting.Path, $false) } }
}
function Format-Data($Data) {
    if ($Data -is [byte[]]) { ($Data | ForEach-Object { '{0:x2}' -f $_ }) -join ',' }
    elseif ($Data -is [string[]]) { $Data -join '|' }
    else { "$Data" }
}
function Get-SettingLine($Setting) {
    $s = Get-SettingState $Setting
    if ($s.Exists) { "$($Setting.Hive)\$($Setting.Path) :: $($Setting.Name) = [$($s.Kind)] $(Format-Data $s.Data)" }
    else { "$($Setting.Hive)\$($Setting.Path) :: $($Setting.Name) = absent" }
}
function Get-AllLines {
    foreach ($k in $keys) {
        $key = Open-SettingKey $k $false
        if ($key) {
            try {
                foreach ($n in $key.GetValueNames()) {
                    "$($k.Hive)\$($k.Path) :: $n = [$($key.GetValueKind($n))] $(Format-Data ($key.GetValue($n, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)))"
                }
            } finally { $key.Close() }
        }
    }
}
function Get-AtTarget($Setting) {
    $s = Get-SettingState $Setting
    $s.Exists -and $s.Kind -eq 'DWord' -and $s.Data -is [int] -and $s.Data -eq $Setting.Value
}
function Test-SettingLines([string[]]$Out, [string]$Mark) {
    $rows = @($Out | ForEach-Object { [regex]::Match($_, '^\s+\[(->|ok)\] (\S+) = ') } | Where-Object Success)
    if ($rows.Count -ne $targets.Count) { Add-Problem "$($rows.Count) setting lines, not $($targets.Count)" }
    $names = @($rows | ForEach-Object { $_.Groups[2].Value } | Select-Object -Unique)
    if ($names.Count -ne $targets.Count) { Add-Problem "$($names.Count) distinct names in the setting lines, not $($targets.Count)" }
    foreach ($m in $rows) {
        $t = $targets[$m.Groups[2].Value]
        if (-not $t) { Add-Problem "a setting line for $($m.Groups[2].Value)"; continue }
        if ($m.Groups[1].Value -cne $Mark) { Add-Problem "$($t.Name) is reported '$($m.Groups[1].Value)', not '$Mark'" }
    }
}
function Test-AppliedLines([string[]]$Out) {
    $rows = @($Out | ForEach-Object { [regex]::Match($_, '^\s+\[OK \] (\S+) = (\d+)$') } | Where-Object Success)
    if ($rows.Count -ne $targets.Count) { Add-Problem "$($rows.Count) applied lines, not $($targets.Count)" }
    foreach ($m in $rows) {
        $t = $targets[$m.Groups[1].Value]
        if (-not $t) { Add-Problem "an applied line for $($m.Groups[1].Value)" }
        elseif ([int]$m.Groups[2].Value -ne $t.Value) { Add-Problem "$($t.Name) is reported applied as $($m.Groups[2].Value), not $($t.Value)" }
    }
}
function Invoke-Disabler([string[]]$Switches) {
    $ErrorActionPreference = 'Continue'
    $out = @(& $Ps -NoProfile -ExecutionPolicy Bypass -File $Script @Switches 2>&1 | ForEach-Object { "$_" -replace '\x1b\[[0-9;]*m', '' })
    $code = $LASTEXITCODE
    Write-Note "> gamedvr-fso-disabler.ps1 $($Switches -join ' ')"
    $out | ForEach-Object { Write-Host "  $_" }
    if ($code -ne 0) { Add-Problem "exit code $code" }
    if (@($out | Where-Object { $_ -match '^ERROR:' }).Count) { Add-Problem 'the run printed an ERROR: line' }
    if (@($out | Where-Object { $_ -match '^\s*GAMEDVR \+ FSO DISABLER ' }).Count -ne 1) { Add-Problem 'the banner is printed exactly once' }
    return , $out
}

$nt = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$psv = (& $Ps -NoProfile -Command '$PSVersionTable.PSVersion.ToString()')
Write-Note "$($nt.ProductName) $($nt.DisplayVersion), build $($nt.CurrentBuild).$($nt.UBR), $env:PROCESSOR_ARCHITECTURE"
Write-Note "PowerShell $($PSVersionTable.PSVersion) runs the check, $psv runs the script"
Write-Note "Elevated: $(([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator))"
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'PROBLEM: not elevated - the script would ask for UAC instead of writing'
    exit 1
}

$original = @{}
foreach ($t in $targets.Values) {
    $original[$t.Name] = Get-SettingState $t
    Write-Note "found: $(Get-SettingLine $t)"
}
$keysBefore = @{}
foreach ($k in $keys) { $keysBefore["$($k.Hive)|$($k.Path)"] = Test-KeyExists $k }

$label = 'seeding'
$seededLines = @()
$rootBefore = @(Get-ChildItem -LiteralPath $Root | ForEach-Object Name)
$undoBefore = @(Get-UndoFiles)
try {
    Push-Location $Root
    foreach ($t in $targets.Values) {
        Set-SettingState $t $t.Seed
        if ((Get-SettingState $t).Exists -ne ($null -ne $t.Seed)) { Add-Problem "$($t.Name): the seed did not take" }
    }
    $seededLines = @(Get-AllLines)
    Write-Note 'Seeded:'
    foreach ($t in $targets.Values) { Write-Note "  $(Get-SettingLine $t)" }
    if (@($targets.Values | Where-Object { Get-AtTarget $_ }).Count) { Add-Problem 'a seeded value is already at its target' }

    $label = '-Status before the apply'
    $status0 = Invoke-Disabler @('-Status')
    Test-SettingLines $status0 '->'
    if (@(Compare-Object $seededLines @(Get-AllLines) -CaseSensitive).Count) { Add-Problem '-Status changed the registry' }
    if (@(Compare-Object $undoBefore @(Get-UndoFiles)).Count) { Add-Problem '-Status wrote an undo file' }

    $label = 'apply'
    $apply = Invoke-Disabler @()
    Test-SettingLines $apply '->'
    Test-AppliedLines $apply
    $label = 'after the apply'
    foreach ($t in $targets.Values) { if (-not (Get-AtTarget $t)) { Add-Problem "$($t.Name) is not a DWORD at $($t.Value): $(Get-SettingLine $t)" } }
    $applied = @(Get-AllLines)
    $changed = @(Compare-Object $seededLines $applied -CaseSensitive)
    Write-Note 'Registry changes of the apply:'
    $changed | ForEach-Object { Write-Note "  $($_.SideIndicator) $($_.InputObject)" }
    $touched = @($changed | Where-Object { ($_.InputObject -split ' :: ')[1] -notmatch ('^(' + (($targets.Keys | ForEach-Object { [regex]::Escape($_) }) -join '|') + ') = ') })
    if ($touched.Count) { Add-Problem "the apply changed $($touched.Count) value(s) of the eight" }
    $removed = @($changed | Where-Object SideIndicator -eq '<=').Count
    $added = @($changed | Where-Object SideIndicator -eq '=>').Count
    $seededPresent = @($targets.Values | Where-Object { $_.Seed }).Count
    if ($removed -ne $seededPresent -or $added -ne $targets.Count) { Add-Problem "$removed removed and $added added value lines, not $seededPresent removed and $($targets.Count) added" }
    $undoFiles = @(Get-UndoFiles)
    if ($undoFiles.Count -ne $undoBefore.Count + 1) { Add-Problem "$($undoFiles.Count) undo files after the apply, $($undoBefore.Count) before" }
    $saved = @($apply | Where-Object { $_ -match '^Undo file saved: ' })
    if ($saved.Count -ne 1) { Add-Problem 'the apply did not say where it saved the undo file' }
    else {
        $savedPath = ($saved[0] -replace '^Undo file saved: ', '').Trim()
        if ((Split-Path -Parent $savedPath) -ne $folder) { Add-Problem "the undo file went to $savedPath, not next to the script" }
    }
    $undoFile = if ($undoFiles.Count -eq 1) { Join-Path $folder $undoFiles[0] } else { '' }
    if ($undoFile -and (Test-Path -LiteralPath $undoFile)) {
        $undoLines = @(Get-Content -LiteralPath $undoFile)
        $keyLines = @($undoLines | Where-Object { $_ -match '^\[' })
        if ($keyLines.Count -ne $keys.Count) { Add-Problem "the undo file has $($keyLines.Count) key lines, not $($keys.Count)" }
        foreach ($t in $targets.Values) {
            $kind = if ($t.Seed) { $t.Seed.Kind } else { 'absent' }
            $pattern = $undoText[$kind] -f [regex]::Escape($t.Name)
            if (@($undoLines | Where-Object { $_ -match $pattern }).Count -ne 1) { Add-Problem "the undo file has no '$($t.Name)' line of kind $kind" }
        }
    }

    $label = 'second apply'
    $again = Invoke-Disabler @()
    if (@($again | Where-Object { $_ -match '^All values already at target - nothing to do' }).Count -ne 1) { Add-Problem 'the second apply did not report nothing to do' }
    $label = 'after the second apply'
    if (@(Compare-Object $applied @(Get-AllLines) -CaseSensitive).Count) { Add-Problem 'the second apply changed the registry' }
    if (@(Compare-Object $undoFiles @(Get-UndoFiles)).Count) { Add-Problem 'the second apply wrote an undo file' }

    $label = '-Status after the apply'
    $status1 = Invoke-Disabler @('-Status')
    Test-SettingLines $status1 'ok'
    $label = 'after -Status'
    if (@(Compare-Object $applied @(Get-AllLines) -CaseSensitive).Count) { Add-Problem '-Status changed the registry' }

    $label = 'reg import of the undo file'
    if ($undoFiles.Count -ne 1 -or -not (Test-Path -LiteralPath $undoFile)) { Write-Note 'NOTE: no single undo file to import' }
    else {
        Write-Note "> reg.exe import $undoFile"
        $ErrorActionPreference = 'Continue'
        & reg.exe import $undoFile | ForEach-Object { Write-Note "  $_" }
        if ($LASTEXITCODE) { Add-Problem "exit code $LASTEXITCODE from reg.exe import" }
        $ErrorActionPreference = 'Stop'
        $label = 'after the undo file'
        foreach ($t in $targets.Values) {
            $now = Get-SettingState $t
            if ($now.Exists -ne ($null -ne $t.Seed)) { Add-Problem "$($t.Name) is $(Get-SettingLine $t) after the undo, the seed was $(if ($t.Seed) { $t.Seed.Kind } else { 'absent' })" }
            elseif ($t.Seed -and ($now.Kind -ne $t.Seed.Kind -or (Format-Data $now.Data) -cne (Format-Data $t.Seed.Data))) { Add-Problem "$($t.Name) is $(Get-SettingLine $t) after the undo, the seed was $($t.Seed.Kind) $(Format-Data $t.Seed.Data)" }
        }
        if (@(Compare-Object $seededLines @(Get-AllLines) -CaseSensitive).Count) { Add-Problem 'the registry differs from the seeded state after the undo' }
    }
} finally {
    Pop-Location
    $label = 'restore'
    foreach ($t in $targets.Values) {
        try { Set-SettingState $t $original[$t.Name] }
        catch { Add-Problem "$($t.Name) could not be put back: $_" }
    }
    foreach ($k in $keys) {
        if (-not $keysBefore["$($k.Hive)|$($k.Path)"]) {
            try { Remove-EmptyKey $k } catch { Add-Problem "$($k.Hive)\$($k.Path) could not be removed: $_" }
        }
    }
    Get-UndoFiles | Where-Object { $undoBefore -notcontains $_ } | ForEach-Object { Remove-Item -LiteralPath (Join-Path $folder $_) }
}

$label = 'after the runs'
$left = @(Compare-Object $rootBefore @(Get-ChildItem -LiteralPath $Root | ForEach-Object Name))
if ($left.Count) { Add-Problem "$($left.Count) file(s) appeared in $Root" }
if (@(Compare-Object $undoBefore @(Get-UndoFiles)).Count) { Add-Problem 'an undo file appeared or disappeared' }
$label = 'after the restore'
foreach ($t in $targets.Values) {
    $now = Get-SettingState $t
    $was = $original[$t.Name]
    if ($now.Exists -ne $was.Exists) { Add-Problem "$($t.Name) is $(Get-SettingLine $t), before the check it was $(if ($was.Exists) { "[$($was.Kind)] $(Format-Data $was.Data)" } else { 'absent' })" }
    elseif ($was.Exists -and ($now.Kind -ne $was.Kind -or (Format-Data $now.Data) -cne (Format-Data $was.Data))) { Add-Problem "$($t.Name) is $(Get-SettingLine $t), before the check it was [$($was.Kind)] $(Format-Data $was.Data)" }
}
foreach ($k in $keys) {
    $before = $keysBefore["$($k.Hive)|$($k.Path)"]
    if ((Test-KeyExists $k) -ne $before) { Add-Problem "$($k.Hive)\$($k.Path) exists after the check: $(Test-KeyExists $k), before: $before" }
}

Write-Note ''
Write-Note "Problems: $($problems.Count)"
$problems | ForEach-Object { Write-Host "  $_" }
exit ([int]($problems.Count -gt 0))
