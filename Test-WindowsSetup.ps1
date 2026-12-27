#requires -Version 5.1
# No Pester dependency. Replace every Windows boundary before calling the engine.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 3.0
. (Join-Path $PSScriptRoot 'WindowsSetup.ps1')

$sandbox = [IO.Path]::Combine([IO.Path]::GetTempPath(), 'WindowsSetup-Test-' + [guid]::NewGuid().ToString('N'))
$contextForTest = [pscustomobject]@{
    Owner = 'mock-device/mock-user'; Build = 26100; Edition = 'Professional'; Folder = $sandbox
}
$fake = @{
    Registry = @{}; Writes = 0; Denied = ''; FailAfter = 0; Drop = ''; Policy = $null; Unreadable = ''
}
function Get-SetupContext { return $contextForTest }
function Get-MachinePolicy($item) { return $fake.Policy }
# No real detection, installer discovery or process creation, including on failure.
$drive = @{
    State = 'Absent'; Usage = 'Unused'; Busy = $false; Signed = $true
    Removes = 0; Restores = 0; Fail = ''; Reads = 0; LinkOnRecheck = $false
}
function Get-OneDriveInstallation { return $drive.State }
function Get-OneDriveUsage {
    $drive.Reads++
    if ($drive.LinkOnRecheck -and $drive.Reads -gt 1) { return 'Account' }
    if ($drive.Usage -eq 'Denied') { throw [UnauthorizedAccessException]::new('Mock ACL') }
    return $drive.Usage
}
function Test-OneDriveSetupBusy { return $drive.Busy }
function Get-OneDriveInstaller {
    if (-not $drive.Signed) { throw 'Mock signature failure' }
    return 'Simulated'
}
function Start-OneDriveChange([switch]$Restore) {
    if ($Restore) {
        $drive.Restores++
        if ($drive.Fail -ne 'Restore') { $drive.State = 'User' }
    } else {
        if (-not [IO.File]::Exists([IO.Path]::Combine($sandbox, 'onedrive-pending.json'))) { throw 'Missing journal' }
        $drive.Removes++
        if ($drive.Fail -ne 'Remove') { $drive.State = 'Absent' }
        if ($drive.Fail -eq 'Interrupt') { throw 'Mock interrupt' }
    }
}
# Exercise the real read, access, write and delete adapters against in-memory keys.
$registryRoot = [pscustomobject]@{ Keys = @{} }
function Get-UserRegistry { return $registryRoot }
function Set-SimulatedValue($id, $value) {
    if (-not $id) { throw 'Unknown target in simulated registry' }
    $fake.Writes++
    if ($fake.Drop -eq $id) { return }
    if ($null -eq $value) { $fake.Registry.Remove($id) }
    else { $fake.Registry[$id] = $value }
    if ($fake.Writes -eq $fake.FailAfter) { throw 'Mock write failure' }
}
$registryRoot | Add-Member ScriptMethod OpenSubKey {
    param($path, $write = $false)
    if ($path -eq 'Software') { return $this }
    $key = $this.Keys[$path]
    if ($null -eq $key) { return $null }
    if ($fake.Unreadable -in $key.Ids.Values -or ($write -and $fake.Denied -in $key.Ids.Values)) {
        throw [UnauthorizedAccessException]::new('Mock ACL')
    }
    if ($key.GetValueNames()) { return $key }
    return $null
}
$registryRoot | Add-Member ScriptMethod Dispose {}
$registryRoot | Add-Member ScriptMethod CreateSubKey { param($path) return $this.Keys[$path] }
foreach ($pref in Get-SetupCatalog) {
    if (-not $registryRoot.Keys.ContainsKey($pref.Path)) {
        $key = [pscustomobject]@{ Ids = @{} }
        $key | Add-Member ScriptMethod GetValueNames {
            foreach ($name in $this.Ids.Keys) {
                if ($fake.Registry.ContainsKey($this.Ids[$name])) { $name }
            }
        }
        $key | Add-Member ScriptMethod GetValueKind {
            param($name)
            if ($this.GetValue($name) -is [string]) { return [Microsoft.Win32.RegistryValueKind]::String }
            return [Microsoft.Win32.RegistryValueKind]::DWord
        }
        $key | Add-Member ScriptMethod GetValue { param($name) return $fake.Registry[$this.Ids[$name]] }
        $key | Add-Member ScriptMethod DeleteValue { param($name, $strict) Set-SimulatedValue $this.Ids[$name] $null }
        $key | Add-Member ScriptMethod SetValue {
            param($name, $value, $kind)
            if ($kind -ne [Microsoft.Win32.RegistryValueKind]::DWord -or $value -isnot [int]) { throw 'Incorrect type' }
            Set-SimulatedValue $this.Ids[$name] $value
        }
        $key | Add-Member ScriptMethod Dispose {}
        $registryRoot.Keys.Add($pref.Path, $key)
    }
    $registryRoot.Keys[$pref.Path].Ids.Add($pref.Name, $pref.Id)
}
function Assert-True([bool]$condition, [string]$message) {
    if (-not $condition) { throw "FAILED: $message" }
    $script:passed++
}
function Assert-Failure([scriptblock]$action, $pattern) {
    try { & $action *> $null }
    catch {
        if ($_ -notmatch $pattern) { throw }
        $script:passed++
        return
    }
    throw "Expected error matching $pattern"
}
function Get-ActiveFiles {
    if ([IO.Directory]::Exists($sandbox)) { [IO.Directory]::GetFiles($sandbox, 'active-*.json') }
}
function Invoke-TestSetup([string]$action, [string]$selection) {
    $parameters = @{ Mode = $action; Confirm = $false }
    if ($selection) { $parameters.Groups = $selection }
    Invoke-WindowsSetup @parameters *> $null
}

$script:passed = 0
try {
    $catalog = @(Get-SetupCatalog)
    Assert-True ($catalog.Count -eq 22) 'expected catalog size'
    Assert-True (@($catalog | Group-Object Path, Name | Where-Object Count -ne 1).Count -eq 0) 'unique targets'
    Assert-True (@($catalog | Where-Object { $_.Path -notlike 'Software\*' -or $_.Value -notin 0,1 }).Count -eq 0) 'scope'
    Invoke-WindowsSetup *> $null
    Invoke-TestSetup List
    Invoke-WindowsSetup -Mode Apply -WhatIf *> $null
    Invoke-TestSetup Undo
    Assert-Failure { Invoke-TestSetup Apply 'Work,Typo' } 'Typo'
    Assert-Failure { Invoke-TestSetup Undo 'Explorer' } 'Groups'
    Assert-True ($fake.Writes -eq 0 -and -not [IO.Directory]::Exists($sandbox)) 'read-only modes'

    $fake.Registry = @{ ThisPC = 2; Tips = 0; Settings353698 = 'Other'; SoftLanding = -1; Unrelated = 38 }
    Invoke-TestSetup Apply
    Assert-True ($fake.Registry.Section -eq 1 -and $fake.Registry.Home -eq 0 -and $fake.Registry.Gallery -eq 0) 'Start and Explorer'
    Assert-True ($fake.Registry.ThisPC -eq 1 -and $fake.Registry.Settings353698 -eq 'Other') 'custom DWORD changed, non-DWORD preserved'
    Assert-True (-not $fake.Registry.ContainsKey('Extensions') -and -not $fake.Registry.ContainsKey('Sync')) 'optional settings excluded'
    $writes = $fake.Writes
    Invoke-TestSetup Apply
    Assert-True ($fake.Writes -eq $writes -and @(Get-ActiveFiles).Count -eq 1) 'idempotent and original snapshot retained'
    Invoke-TestSetup Apply 'Default,Work,Login'
    Assert-True ($fake.Registry.Extensions -eq 0 -and @(Get-ActiveFiles).Count -eq 2) 'incremental snapshot'
    Assert-True ($fake.Registry.RestartApps -eq 0 -and $fake.Registry.Highlights -eq 0) 'restart and search preferences'
    $fake.Registry.Home = 7
    $writes = $fake.Writes
    Assert-Failure { Invoke-TestSetup Apply 'Explorer' } 'Home'
    Invoke-WindowsSetup -Mode Undo -WhatIf *> $null
    Assert-True ($fake.Writes -eq $writes -and @(Get-ActiveFiles).Count -eq 2) 'undo preview does not close journals'
    Invoke-TestSetup Undo
    Assert-True ($fake.Registry.Home -eq 7 -and $fake.Registry.ThisPC -eq 2 -and $fake.Registry.SoftLanding -eq -1) 'manual drift and signed DWORD'
    Assert-True ($fake.Registry.Count -eq 6 -and $fake.Registry.Tips -eq 0 -and $fake.Registry.Unrelated -eq 38) 'exact value restoration'
    Assert-True (@(Get-ActiveFiles).Count -eq 0) 'journals archived'
    $writes = $fake.Writes
    Invoke-TestSetup Undo
    Assert-True ($fake.Writes -eq $writes) 'repeat undo'

    $fake.Registry = @{}
    $lock = [IO.File]::Open([IO.Path]::Combine($sandbox,'writer.lock'), 'Open', 'ReadWrite', 'None')
    try { Assert-Failure { Invoke-TestSetup Apply Explorer } 'writer.lock' }
    finally { $lock.Dispose() }
    Assert-True ($fake.Writes -eq $writes -and @(Get-ActiveFiles).Count -eq 0) 'concurrent writers blocked'
    $contextForTest.Folder = [IO.Path]::Combine($sandbox,'writer.lock')
    try { Assert-Failure { Invoke-TestSetup Apply Explorer } 'writer.lock' }
    finally { $contextForTest.Folder = $sandbox }
    Assert-True ($fake.Writes -eq $writes) 'no changes if storage is unavailable'
    $contextForTest.Build = 22000
    Invoke-TestSetup Apply Start
    Assert-True (-not $fake.Registry.ContainsKey('Section')) 'unsupported build'
    Invoke-TestSetup Undo
    $contextForTest.Build = 26100
    $contextForTest.Edition = 'Core'
    Invoke-TestSetup Apply Start
    Assert-True ($fake.Registry.Count -eq 1 -and $fake.Registry.Tips -eq 0) 'Home edition skips full section policy'
    Invoke-TestSetup Undo
    $contextForTest.Edition = 'Professional'
    $fake.Policy = 0
    Invoke-TestSetup Apply Start
    Assert-True (-not $fake.Registry.ContainsKey('Section')) 'existing machine policy wins'
    Invoke-TestSetup Undo
    $fake.Policy = $null
    $fake.Registry.Section = 0
    Invoke-TestSetup Apply Start
    Assert-True ($fake.Registry.Section -eq 0) 'existing user policy wins'
    Invoke-TestSetup Undo
    $fake.Registry = @{}
    $fake.Unreadable = 'Home'
    $fake.Denied = 'Gallery'
    Invoke-TestSetup Apply Explorer
    Assert-True ($fake.Registry.Count -eq 1 -and $fake.Registry.ThisPC -eq 1) 'limited access'
    $fake.Unreadable = $fake.Denied = ''
    Invoke-TestSetup Undo

    $fake.FailAfter = $fake.Writes + 2
    Assert-Failure { Invoke-TestSetup Apply Explorer } 'Mock write failure'
    Assert-True ($fake.Registry.Count -eq 0 -and @(Get-ActiveFiles).Count -eq 0) 'rollback after partial write'
    $fake.Drop = 'Gallery'
    Assert-Failure { Invoke-TestSetup Apply Explorer } 'Gallery'
    Assert-True ($fake.Registry.Count -eq 0) 'read-after-write verification'
    $fake.Drop = ''
    Invoke-TestSetup Apply Explorer
    $fake.Drop = 'Home'
    Assert-Failure { Invoke-TestSetup Undo } 'Undo'
    Assert-True ($fake.Registry.Count -eq 1 -and @(Get-ActiveFiles).Count -eq 1) 'failed undo is recoverable'
    $fake.Drop = ''
    Invoke-TestSetup Undo
    Assert-True ($fake.Registry.Count -eq 0) 'retry undo'

    Invoke-TestSetup Apply Bing
    $path = @(Get-ActiveFiles)[0]
    $valid = [IO.File]::ReadAllText($path)
    $writes = $fake.Writes
    $contextForTest.Owner = 'foreign'
    Assert-Failure { Invoke-TestSetup Undo } 'active-'
    $contextForTest.Owner = 'mock-device/mock-user'
    $duplicate = [IO.Path]::Combine($sandbox, "active-$([guid]::NewGuid().ToString('N'))-1.json")
    [IO.File]::Copy($path, $duplicate)
    Assert-Failure { Invoke-TestSetup Undo } 'active-'
    [IO.File]::Delete($duplicate)
    foreach ($invalid in '{', $valid.Replace('WebResults','NotAnId'), ($valid -replace '"After":\s*0', '"After": 2'), ($valid -replace '"Before":\s*null', '"Before": "text"')) {
        [IO.File]::WriteAllText($path, $invalid)
        Assert-Failure { Invoke-TestSetup Undo } '.'
    }
    Assert-True ($fake.Writes -eq $writes) 'invalid journals rejected before writes'
    [IO.File]::WriteAllText($path, $valid)
    Invoke-TestSetup Undo

    # Simulate interruption just before the second of three writes.
    $plan = @(Get-SetupPlan @($catalog | Where-Object Group -eq Explorer) $contextForTest 6>$null)
    $null = Save-SetupJournal $contextForTest $plan
    $fake.Registry = @{ ThisPC = 1 }
    Invoke-TestSetup Undo
    Assert-True ($fake.Registry.ThisPC -eq 1) 'interruption before first write'
    $path = Save-SetupJournal $contextForTest $plan
    [IO.File]::Move($path, ($path -replace '-0\.json$', '-1.json'))
    $fake.Registry = @{ ThisPC = 1; Gallery = 0 }
    Assert-Failure { Invoke-TestSetup Apply Start } 'Undo'
    Invoke-TestSetup Undo
    Assert-True ($fake.Registry.Count -eq 1 -and $fake.Registry.Gallery -eq 0) 'undo only attempted writes'
    $fake.Registry = @{ Gallery = 1; Extensions = 1; RestartApps = 1; WebResults = 1; Sync = 1 }
    Invoke-TestSetup Apply 'Default,Login,Work,Bing,QuietSync'
    Assert-True ($fake.Registry.Count -eq $catalog.Count) 'all groups'
    foreach ($pref in $catalog) {
        Assert-True ($fake.Registry[$pref.Id] -eq $pref.Value) "applied $($pref.Id)"
    }
    Invoke-TestSetup Undo
    Assert-True ($fake.Registry.Count -eq 5 -and $fake.Registry.Sync -eq 1 -and $fake.Registry.Gallery -eq 1) 'all groups restored'
    Assert-True ($drive.Removes -eq 0 -and $drive.Restores -eq 0) 'absent OneDrive left alone'
    Assert-True ((Resolve-OneDriveInstallation $false $false $true $true) -eq 'User') 'confirmed user install'
    Assert-True ((Resolve-OneDriveInstallation $true $true $false $false) -eq 'Machine') 'confirmed machine install'
    Assert-True ((Resolve-OneDriveInstallation $true $false $true $true) -eq 'Unknown') 'ambiguous machine registration'
    Assert-True ((Resolve-OneDriveInstallation $false $true $false $false) -eq 'Unknown') 'orphan machine file'
    Assert-True ((Resolve-OneDriveInstallation $false $false $true $false) -eq 'Unknown') 'orphan user registration'
    Assert-True ((Resolve-OneDriveInstallation $false $false $false $false) -eq 'Absent') 'no install'
    $drive.State = 'User'
    foreach ($lang in 'ru','en') {
        $lines = @(Invoke-WindowsSetup -Mode List -Language $lang 6>&1)
        $match = if ($lang -eq 'ru') { 'Галерея' } else { 'Gallery' }
        Assert-True ($lines.Count -eq 24 -and ($lines -match $match).Count -eq 1) "list $lang"
        Invoke-WindowsSetup -Mode Preview -Language $lang *> $null
    }
    Invoke-WindowsSetup -Mode Apply -Groups OneDrive -WhatIf *> $null
    Assert-True ($drive.Removes -eq 0 -and -not (Get-OneDriveRecord $contextForTest)) 'OneDrive read-only modes'
    Invoke-TestSetup Apply 'Start,Explorer,Offers'
    Invoke-TestSetup Undo
    Assert-True ($drive.Removes -eq 0 -and $drive.Restores -eq 0) 'explicit registry groups leave OneDrive alone'
    foreach ($state in 'Machine','Unknown','Absent') {
        $drive.State = $state
        Invoke-TestSetup Apply OneDrive
        Assert-True ($drive.Removes -eq 0) "skip state $state"
    }
    $drive.State = 'User'
    foreach ($usage in 'Account','Files','Folders','Policy','Unknown','Denied') {
        $drive.Usage = $usage
        Invoke-TestSetup Apply OneDrive
        Assert-True ($drive.Removes -eq 0) "skip usage $usage"
    }
    $drive.Usage = 'Unused'
    $drive.Signed = $false
    Invoke-TestSetup Apply OneDrive
    $drive.Signed = $true
    $drive.Busy = $true
    Invoke-TestSetup Apply OneDrive
    $drive.Busy = $false
    $drive.LinkOnRecheck = $true
    $drive.Reads = 0
    Invoke-TestSetup Apply OneDrive
    $drive.LinkOnRecheck = $false
    Assert-True ($drive.Removes -eq 0 -and -not (Get-OneDriveRecord $contextForTest)) 'skip invalid signature, setup in progress and newly linked account'
    Invoke-TestSetup Apply
    Invoke-TestSetup Apply
    Assert-True ($drive.Removes -eq 1 -and $drive.State -eq 'Absent' -and (Get-OneDriveRecord $contextForTest) -like '*-removed.json') 'default removes exactly once'
    Invoke-WindowsSetup -Mode Undo -WhatIf *> $null
    Assert-True ($drive.Restores -eq 0) 'preview cannot reinstall'
    $drive.Fail = 'Restore'
    Assert-Failure { Invoke-TestSetup Undo } 'OneDrive'
    Assert-True (@(Get-ActiveFiles).Count -eq 0 -and (Get-OneDriveRecord $contextForTest)) 'failed reinstall does not block preference rollback'
    $drive.Fail = ''
    Invoke-TestSetup Undo
    Assert-True ($drive.Restores -eq 2 -and $drive.State -eq 'User' -and -not (Get-OneDriveRecord $contextForTest)) 'retry reinstalls once'
    Invoke-TestSetup Apply OneDrive
    $drive.State = 'User'
    Invoke-TestSetup Apply OneDrive
    Invoke-TestSetup Undo
    Assert-True ($drive.Restores -eq 2 -and $drive.Removes -eq 2) 'preserve manual reinstall'
    $drive.Fail = 'Remove'
    Assert-Failure { Invoke-TestSetup Apply OneDrive } 'OneDrive'
    Invoke-TestSetup Undo
    Assert-True ($drive.Restores -eq 2 -and $drive.State -eq 'User') 'failed removal without a change'
    $drive.Fail = 'Interrupt'
    Assert-Failure { Invoke-TestSetup Apply OneDrive } 'interrupt'
    Assert-True ((Get-OneDriveRecord $contextForTest) -like '*-pending.json') 'interruption retained'
    $contextForTest.Owner = 'another profile'
    Assert-Failure { Invoke-TestSetup Undo } 'OneDrive'
    $contextForTest.Owner = 'mock-device/mock-user'
    $drive.Fail = ''
    $drive.State = 'Unknown'
    Assert-Failure { Invoke-TestSetup Undo } 'OneDrive'
    Assert-True ((Get-OneDriveRecord $contextForTest) -like '*-pending.json') 'incomplete installation keeps journal'
    $drive.State = 'Absent'
    Invoke-TestSetup Undo
    Assert-True ($drive.State -eq 'User' -and $drive.Restores -eq 3) 'interrupted removal recovered'
    Write-Output "PASS $script:passed checks in PowerShell $($PSVersionTable.PSVersion). Simulated registry and OneDrive only."
} finally {
    # Remove only files in this unique, flat scratch directory. Never recurse.
    if ([IO.Directory]::Exists($sandbox)) {
        $dir = Get-Item -LiteralPath $sandbox -Force
        if ($dir.FullName -ne [IO.Path]::GetFullPath($sandbox) -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw 'Unexpected scratch directory'
        }
        foreach ($file in [IO.Directory]::GetFiles($sandbox)) {
            if ([IO.Path]::GetFileName($file) -match '^(writer\.lock|(active|closed)-[0-9a-f]{32}-\d+\.json|[0-9a-f]{32}\.tmp|onedrive-(pending|removed)\.json|closed-onedrive-[0-9a-f]{32}\.json)$') {
                [IO.File]::Delete($file)
            }
        }
        [IO.Directory]::Delete($sandbox)
    }
}
