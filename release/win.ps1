# NoThanks365 | Trilta. This file is pinned by SHA-256 in the published command.
[CmdletBinding()]
param([switch] $CheckOnly)
$ErrorActionPreference = 'Stop'
$ru = $PSUICulture -like 'ru*' -or $PSCulture -like 'ru*'
$publicKey = 'BgIAAACkAABSU0ExAAwAAAEAAQChw9oDvdlttmDHGZH/d0cQA+3YsBUY+/lROy+caFzkbzvilkmW2PJax24+3iicaw9bbsIhTShWy6pOSd3dqBQDotTBRkPVIFJMIrb/Q+za1FjoiE4QzYSgrSpjlHLbGOZfdQwsWsfhYgVgfpFP045gmlE6g6USeNT0OJ6K0/yTLHpprae31at9IN291Q4RNjPgGN7CtaZrgg+bC+GP4Nx3heRdk5oUpeZKeOZOYQe+lk+c/C4cIYM8Yj0Txa+o/mwSFDcLxSDdBo7gALbEXJ3kPdj2K/XZvKpFllXQy+XSXIXvMeRcj8L8AM8sDiysmIf+zjryJQOfx8pv1lZgLox+rpnrUCYM7wFBloObO4EyFd0nhA/B6Jml8Av2Kaa7l7Tj/kyabohAVO2Wn9JuBRQ4XwhPB69QOuUjSRMTfLLbT1YkfWdktBZmthHSib/+Y6rTFH5x1cx8T4pDkA1T5tLJGC2rVn6AgMmrxZqzGdOoh+1n6qLEuWCSj9XEBK46xrg='
$releases = 'https://github.com/triltalabs/NoThanks365/releases'
function Get-ReleaseInfo([byte[]] $Bytes) {
    $parts = [Text.Encoding]::ASCII.GetString($Bytes).TrimEnd([char[]]@(10,13)) -split '\r?\n'
    if ($parts.Length -ne 2 -or $parts[0] -cnotmatch '^NoThanks365 v[0-9]+\.[0-9]+\.[0-9]+ [0-9A-F]{64}\z') {
        throw 'Invalid release manifest.'
    }
    $options = [Security.Cryptography.CspParameters]::new(24)
    $options.Flags = [Security.Cryptography.CspProviderFlags]::CreateEphemeralKey
    $rsa = [Security.Cryptography.RSACryptoServiceProvider]::new($options)
    try {
        $rsa.ImportCspBlob([Convert]::FromBase64String($publicKey))
        if (!$rsa.VerifyData([Text.Encoding]::ASCII.GetBytes($parts[0]),'SHA256',[Convert]::FromBase64String($parts[1]))) {
            throw 'Invalid Trilta release signature.'
        }
    } finally { $rsa.Dispose() }
    $fields = $parts[0].Split(' ')
    return @{ Version = $fields[1]; Hash = $fields[2] }
}

function Start-VerifiedPackage([byte[]] $Package,[string] $Digest) {
    $inputZip = [IO.MemoryStream]::new($Package,$false)
    try {
        if ((Get-FileHash -InputStream $inputZip -Algorithm SHA256).Hash -cne $Digest) {
            throw 'ZIP SHA-256 mismatch.'
        }
        $inputZip.Position = 0
        Add-Type -AssemblyName System.IO.Compression
        $archive = [IO.Compression.ZipArchive]::new($inputZip,[IO.Compression.ZipArchiveMode]::Read)
        $files = 'NoThanks365.ps1','WindowsSetup.ps1','NoThanks365.xaml','assets/start.json','Start.cmd'
        $dir = [IO.Path]::Combine([Environment]::GetFolderPath('LocalApplicationData'),'Temp',('NoThanks365-' + [guid]::NewGuid().ToString('N')))
        $assets = [IO.Path]::Combine($dir,'assets')
        $written = @()
        if (Test-Path -LiteralPath $dir) { throw 'Unexpected staging directory.' }
        [void][IO.Directory]::CreateDirectory($assets)
        try {
            foreach ($name in $files) {
                $entry = $archive.GetEntry($name)
                if (!$entry -or !$entry.Length) { throw "Missing $name" }
                $path = [IO.Path]::Combine($dir,$name)
                $output = [IO.File]::Open($path,'CreateNew','Write','None')
                $written += $path
                try {
                    $source = $entry.Open()
                    try { $source.CopyTo($output) } finally { $source.Dispose() }
                } finally { $output.Dispose() }
            }
            $start = [Diagnostics.ProcessStartInfo]::new()
            $start.FileName = [IO.Path]::Combine([Environment]::SystemDirectory,'cmd.exe')
            $start.WorkingDirectory = $dir
            $start.UseShellExecute = $false
            $start.Arguments = '/d /c Start.cmd'
            if ($CheckOnly) { $start.Arguments += ' --check' }
            $child = [Diagnostics.Process]::Start($start)
            try {
                $child.WaitForExit()
                if ($child.ExitCode -ne 0) { throw "Start.cmd ($($child.ExitCode))" }
            } finally { $child.Dispose() }
        } finally {
            $archive.Dispose()
            foreach ($file in $written) { [IO.File]::Delete($file) }
            [IO.Directory]::Delete($assets,$false)
            [IO.Directory]::Delete($dir,$false)
        }
    } finally { $inputZip.Dispose() }
}

if ($MyInvocation.InvocationName -ne '.') {
    $web = [Net.WebClient]::new()
    try {
        if ($env:OS -ne 'Windows_NT') { throw 'Windows 11 required.' }
        if ($ru) { Write-Host 'NoThanks365 | Проверяю подпись выпуска Trilta...' }
        else { Write-Host 'NoThanks365 | Verifying the Trilta release signature...' }
        $info = Get-ReleaseInfo ($web.DownloadData("$releases/latest/download/NoThanks365.txt"))
        $version = $info.Version
        if ($ru) { Write-Host "Подпись проверена. Скачиваю $version и проверяю SHA-256..." }
        else { Write-Host "Signature verified. Downloading $version and checking SHA-256..." }
        Start-VerifiedPackage ($web.DownloadData("$releases/download/$version/NoThanks365.zip")) $info.Hash
    } catch {
        if ($ru) { throw "NoThanks365 | Ошибка запуска. Проверьте подключение и источник. $($_.Exception.Message)" }
        throw "NoThanks365 | Launch failed. Check the connection and source. $($_.Exception.Message)"
    } finally { $web.Dispose() }
}
