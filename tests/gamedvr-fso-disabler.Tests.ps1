BeforeDiscovery {
    $script:valueCases = @(
        @{ Label = 'DWORD 0'; Value = [int]0; Expect = 'dword:00000000' }
        @{ Label = 'DWORD -1 as eight hex digits'; Value = [int]-1; Expect = 'dword:ffffffff' }
        @{ Label = 'QWORD 1 as hex(b)'; Value = [long]1; Expect = 'hex(b):01,00,00,00,00,00,00,00' }
        @{ Label = 'binary 01 ab'; Value = [byte[]](1, 171); Expect = 'hex:01,ab' }
        @{ Label = 'string with a backslash and quotes'; Value = 'C:\a "b"'; Expect = '"C:\\a \"b\""' }
    )
    $script:roundTripCases = @(
        @{ Kind = 'DWord'; Value = [int]1 }
        @{ Kind = 'QWord'; Value = [long]1 }
        @{ Kind = 'String'; Value = 'C:\a "b"' }
        @{ Kind = 'ExpandString'; Value = '%SystemRoot%\a' }
        @{ Kind = 'MultiString'; Value = [string[]]('a', 'b c') }
        @{ Kind = 'Binary'; Value = [byte[]](1, 171) }
        @{ Kind = 'None'; Value = [byte[]](1, 171) }
        @{ Kind = 'ExpandString'; Value = '' }
        @{ Kind = 'MultiString'; Value = [string[]]'a' }
        @{ Kind = 'MultiString'; Value = [string[]]@() }
        @{ Kind = 'Binary'; Value = [byte[]]@() }
        @{ Kind = 'None'; Value = [byte[]]@() }
    )
    $script:pathCases = @(
        @{ Path = 'HKCU:\System\GameConfigStore'; Expect = 'HKEY_CURRENT_USER\System\GameConfigStore' }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Expect = 'HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\GameDVR' }
        @{ Path = 'Registry::HKEY_USERS\S-1-5-21-1-2-3-1001\System\GameConfigStore'; Expect = 'HKEY_USERS\S-1-5-21-1-2-3-1001\System\GameConfigStore' }
    )
    $script:rerunCases = @(
        @{ Status = $true; Expect = 'Status=True' }
        @{ Status = $false; Expect = 'Status=False' }
    )
}

BeforeAll {
    $script:scriptPath = Join-Path $PSScriptRoot '..\gamedvr-fso-disabler.ps1'
    $script:scriptAst = [System.Management.Automation.Language.Parser]::ParseFile($scriptPath, [ref]$null, [ref]$null)

    function Find-ScriptNode([scriptblock]$Predicate) {
        $scriptAst.Find($Predicate, $true)
    }
}

Describe 'PSScriptInfo version placeholder' {
    It 'is exactly .VERSION 0.0.0, the line release.yml stamps' {
        $lines = @(Select-String -LiteralPath $scriptPath -Pattern '^\.VERSION\b' | ForEach-Object Line)
        $lines.Count | Should -Be 1
        $lines[0] | Should -BeExactly '.VERSION 0.0.0'
    }
}

Describe 'the irm | iex rerun forwards -Status to powershell.exe -File' {
    It 'binds -Status in the rerun only when it was given (<Expect>)' -ForEach $rerunCases {
        $bootstrap = Find-ScriptNode { param($n) $n -is [System.Management.Automation.Language.IfStatementAst] -and $n.Clauses[0].Item1.Extent.Text -eq '-not $PSCommandPath' }
        $rerun = @($bootstrap.Clauses[0].Item2.Statements | Where-Object { $_.Extent.Text -match '^(\$fwd\s*=|powershell\s)' })
        $rerun.Count | Should -Be 2
        $stub = Join-Path $TestDrive 'rerun-stub.ps1'
        Set-Content -LiteralPath $stub -Value 'param([switch]$Status) "Status=$Status"' -Encoding Ascii
        $code = @('param($Status, $saved)') + @($rerun | ForEach-Object { $_.Extent.Text })
        & ([scriptblock]::Create($code -join "`n")) $Status $stub | Should -Be $Expect
    }
}

Describe 'ConvertTo-RegValueText' {
    BeforeAll {
        $fn = Find-ScriptNode { param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'ConvertTo-RegValueText' }
        if (-not $fn) { throw 'gamedvr-fso-disabler.ps1 defines no ConvertTo-RegValueText' }
        . ([scriptblock]::Create($fn.Extent.Text))
    }

    It 'writes a <Label> as <Expect>' -ForEach $valueCases {
        ConvertTo-RegValueText $Value | Should -BeExactly $Expect
    }

    It 'refuses a type the .reg format cannot carry here instead of writing a wrong snapshot' {
        { ConvertTo-RegValueText ([double]1.5) } | Should -Throw '*cannot snapshot*'
    }
}

Describe 'the undo text restores a value with its original type' {
    BeforeAll {
        foreach ($name in 'Read-RegValue', 'ConvertTo-RegValueText', 'ConvertTo-RawRegPath') {
            $fn = Find-ScriptNode { param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name }
            if (-not $fn) { throw "gamedvr-fso-disabler.ps1 defines no $name" }
            . ([scriptblock]::Create($fn.Extent.Text))
        }
    }

    It 'round-trips <Kind> [<Value>] through reg import' -ForEach $roundTripCases {
        $path = 'TestRegistry:\undo'
        $key = New-Item -Path $path -Force
        $raw = "Registry::$($key.Name)"
        [Microsoft.Win32.Registry]::SetValue($key.Name, 'v', $Value, $Kind)
        $before = Read-RegValue $raw 'v'
        $undo = Join-Path $TestDrive 'undo.reg'
        $text = "Windows Registry Editor Version 5.00`r`n`r`n[$(ConvertTo-RawRegPath $raw)]`r`n`"v`"=$(ConvertTo-RegValueText $before.Value $before.Kind)`r`n"
        Set-Content -LiteralPath $undo -Value $text -Encoding Unicode
        [Microsoft.Win32.Registry]::SetValue($key.Name, 'v', 0, 'DWord')

        cmd /c "reg import `"$undo`" >nul 2>&1"

        $LASTEXITCODE | Should -Be 0
        $after = Read-RegValue $raw 'v'
        $after.Kind | Should -Be $Kind
        ($after.Value -join '|') | Should -BeExactly ($Value -join '|')
    }

    It 'reports a missing value and a missing key as absent' {
        $key = New-Item -Path 'TestRegistry:\empty' -Force
        ($null -eq (Read-RegValue "Registry::$($key.Name)" 'v').Value) | Should -BeTrue
        ($null -eq (Read-RegValue "Registry::$($key.Name)\nope" 'v').Value) | Should -BeTrue
    }

    It 'carries the type from the read loop into the undo file' {
        $key = New-Item -Path 'TestRegistry:\wired' -Force
        [Microsoft.Win32.Registry]::SetValue($key.Name, 'v', '%SystemRoot%\a', 'ExpandString')
        $tweaks = @(
            [PSCustomObject]@{ Path = "Registry::$($key.Name)"; Name = 'v'; Value = 0; Label = 'present' }
            [PSCustomObject]@{ Path = "Registry::$($key.Name)"; Name = 'gone'; Value = 0; Label = 'absent' }
        )
        $undo = New-Object System.Text.StringBuilder
        Mock Write-Host {}
        foreach ($marker in 'Read-RegValue', 'ConvertTo-RegValueText') {
            $loop = Find-ScriptNode { param($n) $n -is [System.Management.Automation.Language.ForEachStatementAst] -and $n.Extent.Text -match $marker }
            . ([scriptblock]::Create($loop.Extent.Text))
        }
        $tweaks.Count | Should -Be 2
        $undo.ToString() | Should -BeLike '*"v"=hex(2):25,00,53,00*'
        $undo.ToString() | Should -BeLike '*"gone"=-*'
    }
}

Describe 'ConvertTo-RawRegPath' {
    BeforeAll {
        $fn = Find-ScriptNode { param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'ConvertTo-RawRegPath' }
        if (-not $fn) { throw 'gamedvr-fso-disabler.ps1 defines no ConvertTo-RawRegPath' }
        . ([scriptblock]::Create($fn.Extent.Text))
    }

    It 'turns <Path> into <Expect>' -ForEach $pathCases {
        ConvertTo-RawRegPath $Path | Should -BeExactly $Expect
    }
}

Describe 'PSScriptInfo metadata for the PowerShell Gallery' {
    BeforeAll {
        $script:infoValue = {
            param([string]$Key)
            $line = @(Select-String -LiteralPath $scriptPath -Pattern "^\.$Key\b" | ForEach-Object Line)
            $line.Count | Should -Be 1 -Because "PSScriptInfo has exactly one .$Key line"
            ($line[0] -replace "^\.$Key\s*", '').Trim()
        }
    }

    It 'PSScriptInfo copyright is the LICENSE copyright line' {
        $license = Join-Path $PSScriptRoot '..\LICENSE'
        & $infoValue 'COPYRIGHT' | Should -BeExactly (Get-Content -LiteralPath $license)[2]
    }

    It 'PSScriptInfo tags list PSEdition_Desktop and PSEdition_Core' {
        $tags = (& $infoValue 'TAGS') -split '\s+'
        $tags | Should -Contain 'PSEdition_Desktop'
        $tags | Should -Contain 'PSEdition_Core'
    }

    It 'PSScriptInfo release notes are the CHANGELOG of .PROJECTURI' {
        & $infoValue 'RELEASENOTES' | Should -BeExactly ((& $infoValue 'PROJECTURI') + '/blob/main/CHANGELOG.md')
    }
}
