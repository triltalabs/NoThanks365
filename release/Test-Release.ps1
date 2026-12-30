#requires -Version 5.1
# Test a signed release offline. Start.cmd --check never opens the UI or applies a plan.
param([Parameter(Mandatory)][string] $Directory)
$ErrorActionPreference = 'Stop'
$bytes = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'win.ps1'))
$command = ((Get-Content (Join-Path $PSScriptRoot '..\README.md') -Encoding UTF8) -match '^& \{ .*trilta.com/win.*')[0]
$ru = ((Get-Content (Join-Path $PSScriptRoot '..\README.ru.md') -Encoding UTF8) -match '^& \{ .*trilta.com/win.*')[0]
if ($command -cne $ru -or !$command.Contains((Get-FileHash -InputStream ([IO.MemoryStream]::new($bytes))).Hash)) {
    throw 'The bilingual launch commands must both pin win.ps1.'
}
. ([scriptblock]::Create([Text.Encoding]::UTF8.GetString($bytes))) -CheckOnly
$manifest = [IO.File]::ReadAllBytes((Join-Path $Directory 'NoThanks365.txt'))
$package = [IO.File]::ReadAllBytes((Join-Path $Directory 'NoThanks365.zip'))
$info = Get-ReleaseInfo $manifest
Start-VerifiedPackage $package $info.Hash
function Assert-Rejection([scriptblock] $Action,[string] $Expected) {
    try { & $Action } catch {
        if ($_.Exception.Message -like $Expected) { return }
        throw
    }
    throw "Failed to reject invalid content ($Expected)"
}
$manifest[13] = if ($manifest[13] -eq 48) { 49 } else { 48 }
Assert-Rejection { Get-ReleaseInfo $manifest } 'Invalid Trilta release signature*'
Assert-Rejection { Get-ReleaseInfo ([byte[]]@(1,2,3)) } 'Invalid release manifest*'
$package[0] = $package[0] -bxor 1
Assert-Rejection { Start-VerifiedPackage $package $info.Hash } 'ZIP SHA-256 mismatch*'
$localCommand = $command.Replace("[Net.WebClient]::new().DownloadData('https://trilta.com/win')",'$bytes')
if ($localCommand -ceq $command) { throw 'Unexpected command format.' }
$bytes[0] = $bytes[0] -bxor 1
Assert-Rejection { & ([scriptblock]::Create($localCommand)) } 'Invalid launcher'
Write-Output "PASS $($info.Version) command pins, signature, ZIP, launcher check and negative cases."
