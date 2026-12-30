#requires -Version 5.1
# Offline packaging only. Does not publish or access GitHub.
[CmdletBinding(DefaultParameterSetName='Package')]
param(
    [Parameter(Mandatory,ParameterSetName='Init')][switch] $Initialize,
    [Parameter(Mandatory,ParameterSetName='Package')][ValidatePattern('^v[0-9]+\.[0-9]+\.[0-9]+\z')][string] $Version,
    [Parameter(Mandatory,ParameterSetName='Package')][string] $OutputDirectory
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Security
$keyPath = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Trilta\Signing\NoThanks365.dpapi'
$publicPath = Join-Path $PSScriptRoot 'public.txt'
$options = [Security.Cryptography.CspParameters]::new(24)
$options.Flags = [Security.Cryptography.CspProviderFlags]::CreateEphemeralKey
$rsa = [Security.Cryptography.RSACryptoServiceProvider]::new(3072,$options)
try {
    if ($Initialize) {
        if ([IO.File]::Exists($keyPath) -or [IO.File]::Exists($publicPath)) { throw 'Signing identity already exists.' }
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($keyPath))
        $sealed = [Security.Cryptography.ProtectedData]::Protect($rsa.ExportCspBlob($true),$null,'CurrentUser')
        $out = [IO.File]::Open($keyPath,'CreateNew','Write','None')
        try { $out.Write($sealed,0,$sealed.Length) } finally { $out.Dispose() }
        [IO.File]::WriteAllText($publicPath,[Convert]::ToBase64String($rsa.ExportCspBlob($false)))
        return
    }
    $rsa.ImportCspBlob([Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($keyPath),$null,'CurrentUser'))
    $key = [Convert]::ToBase64String($rsa.ExportCspBlob($false))
    if ($key -cne [IO.File]::ReadAllText($publicPath).Trim() -or
        -not [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'win.ps1')).Contains($key)) { throw 'Signing key mismatch.' }
    $dir = [IO.Directory]::CreateDirectory($OutputDirectory).FullName
    $zip = Join-Path $dir 'NoThanks365.zip'
    $manifest = Join-Path $dir 'NoThanks365.txt'
    if ((Test-Path -LiteralPath $zip) -or (Test-Path -LiteralPath $manifest)) { throw 'Use an empty output directory.' }
    $repo = Split-Path $PSScriptRoot
    $dirty = git -C $repo status --porcelain --untracked-files=no
    if ($LASTEXITCODE -or $dirty) { throw 'Commit or set aside tracked edits first.' }
    git -C $repo -c core.autocrlf=false -c core.eol=lf archive --format=zip "--output=$zip" HEAD -- Start.cmd NoThanks365.ps1 WindowsSetup.ps1 NoThanks365.xaml LICENSE README.md README.ru.md assets release/win.ps1 Test-Launcher.ps1 Test-WindowsSetup.ps1 Test-NoThanks365.ps1
    if ($LASTEXITCODE) { throw 'git archive failed.' }
    $line = "NoThanks365 $Version $((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash)"
    $signature = $rsa.SignData([Text.Encoding]::ASCII.GetBytes($line),'SHA256')
    [IO.File]::WriteAllLines($manifest,[string[]]@($line,[Convert]::ToBase64String($signature)),[Text.Encoding]::ASCII)
    Write-Output $line
} finally { $rsa.Dispose() }
