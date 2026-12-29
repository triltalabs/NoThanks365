#requires -Version 5.1
# Windows + NTFS. Exercise the real batch entry point with inert test files.
# No utility scripts, system policies or existing download marks are changed.
$ErrorActionPreference = 'Stop'
$folder = Join-Path ([IO.Path]::GetTempPath()) ("NoThanks365 проверка O'Brien & " + [guid]::NewGuid().ToString('N'))
$assets = Join-Path $folder 'assets'
$ui = Join-Path $folder 'NoThanks365.ps1'
$engine = Join-Path $folder 'WindowsSetup.ps1'
$layout = Join-Path $folder 'NoThanks365.xaml'
$messages = Join-Path $assets 'start.json'
$launcher = Join-Path $folder 'Start.cmd'
$script:passed = 0

function Test-Startup([int]$code, [string[]]$expected, [string]$policy) {
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = [IO.Path]::Combine([Environment]::SystemDirectory,'cmd.exe')
    $start.Arguments = '/d /c Start.cmd --check'
    $start.WorkingDirectory = $folder
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    # Only the test child receives these stricter process policies.
    if ($policy) { $start.EnvironmentVariables['PSExecutionPolicyPreference'] = $policy }
    $child = [Diagnostics.Process]::Start($start)
    try {
        $output = $child.StandardOutput.ReadToEndAsync()
        if (-not $child.WaitForExit(30000)) { $child.Kill(); throw 'Launcher timed out' }
        if ($child.ExitCode -ne $code) { throw "Expected $code, got $($child.ExitCode). $($output.Result)" }
        foreach ($word in $expected) {
            if (-not $output.Result.Contains($word)) { throw "Missing $word in $($output.Result)" }
        }
        $script:passed++
    } finally { $child.Dispose() }
}

if (Test-Path -LiteralPath $folder) { throw 'Unexpected test directory' }
[void][IO.Directory]::CreateDirectory($assets)
try {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Start.cmd') -Destination $launcher
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'assets\start.json') -Destination $messages
    foreach ($path in $ui,$engine) { [IO.File]::WriteAllText($path, "throw 'Unexpected script invocation'") }
    Test-Startup 2 'NoThanks365.xaml'
    [IO.File]::WriteAllText($layout, '<Window/>')
    Test-Startup 0
    Test-Startup 3 'AllSigned' 'AllSigned'
    Test-Startup 3 'Restricted' 'Restricted'
    Set-Content -LiteralPath $engine -Stream Zone.Identifier -Encoding Ascii -Value "[ZoneTransfer]`r`nZoneId=3"
    Test-Startup 5 @('RemoteSigned','WindowsSetup.ps1')
    Set-Content -LiteralPath $ui -Stream Zone.Identifier -Encoding Ascii -Value "[ZoneTransfer]`r`nZoneId=3"
    Test-Startup 5 @('NoThanks365.ps1','WindowsSetup.ps1')
    Test-Startup 3 'AllSigned' 'AllSigned'
    foreach ($path in $ui,$engine) {
        if ('ZoneId=3' -notin (Get-Content -LiteralPath $path -Stream Zone.Identifier)) { throw "Lost mark on $path" }
    }
    Set-Content -LiteralPath $ui -Stream Zone.Identifier -Encoding Ascii -Value "[ZoneTransfer]`r`nZoneId=4"
    Test-Startup 4 'NoThanks365.ps1'
    Write-Output "PASS $script:passed launcher checks. Both download marks preserved."
} finally {
    foreach ($path in $launcher,$ui,$engine,$layout,$messages) { [IO.File]::Delete($path) }
    [IO.Directory]::Delete($assets,$false)
    [IO.Directory]::Delete($folder,$false)
}
