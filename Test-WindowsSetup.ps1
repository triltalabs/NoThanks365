#requires -Version 5.1
# No Pester dependency. Replace every Windows boundary before calling the engine.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 3.0
. (Join-Path $PSScriptRoot 'WindowsSetup.ps1')

$sandbox = [IO.Path]::Combine([IO.Path]::GetTempPath(), 'WindowsSetup-Test-' + [guid]::NewGuid().ToString('N'))
$contextForTest = [pscustomobject]@{
    Owner = 'mock-device/mock-user'; Build = 26100; Revision = 4000; Edition = 'Professional'; Folder = $sandbox
}
$fake = @{
    Registry = @{}; Writes = 0; Denied = ''; FailAfter = 0; Drop = ''; Policy = $null; Unreadable = ''
}
function Get-SetupContext { return $contextForTest }
function Get-DeviceSetupFolder { return [IO.Path]::Combine($sandbox,'Device') }
function Get-MachinePolicy($item) { return $fake.Policy }
$store = @{
    Installed = @{}; Removed = @(); Restored = @(); Data = ''; Block = ''; BadFamily = ''
    WinGet = $true; FailRestore = $false; FailRemove = $false; Admin = $false; FailScan = $false
    LastArguments = @(); Register = $false; NoInstall = $false; Version = '1.0.0.0'
}
function Test-SetupAdmin { return $store.Admin }
function Initialize-SetupAppx { if ($store.FailScan) { throw 'Mock AppX unavailable' } }
function Get-SetupWinGet { if ($store.WinGet) { return 'Mock' } }
function Get-UserApp($app) {
    if ($store.Installed[$app.Family]) {
        [pscustomobject]@{
            Name = $app.Name; PackageFullName = "$($app.Name)_$($store.Version)_x64__mock"
            PackageFamilyName = if ($store.BadFamily -eq $app.Name) { 'unknown' } else { $app.Family }
            Status = 'Ok'; IsFramework = $false; IsResourcePackage = $false; IsDevelopmentMode = $false
            NonRemovable = $store.Block -eq $app.Name; SignatureKind = 'Store'
        }
    }
}
function Test-UserAppData($app) { return $store.Data -eq $app.Name }
function Remove-UserApp($fullName) {
    $item = @(Get-SetupApps | Where-Object { "$($_.Name)_$($store.Version)_x64__mock" -eq $fullName })[0]
    if (-not [IO.File]::Exists([IO.Path]::Combine($sandbox, "store-$($item.Product).json"))) { throw 'Missing app journal' }
    $store.Removed += $item.Family
    if (-not $store.FailRemove) { $store.Installed.Remove($item.Family) }
}
function Register-UserApp($app) {
    if (-not $store.Register) { throw 'Mock package is not staged' }
    $store.Installed[$app.Family] = $true
}
function Invoke-SetupWinGet($client, [string[]]$arguments) {
    if ($client -ne 'Mock') { throw 'Unexpected WinGet client' }
    $store.LastArguments = $arguments
    if ($store.FailRestore) { throw 'Mock offline' }
    if ($store.NoInstall) { return }
    $app = @(Get-SetupApps | Where-Object { $_.Product -eq $arguments[3] })[0]
    $store.Restored += $app.Family
    $store.Installed[$app.Family] = $true
}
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
function Get-SetupRegistry($item) {
    if ($item.Machine) { return $deviceRoot }
    return $registryRoot
}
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
$deviceRoot = $registryRoot.PSObject.Copy()
$deviceRoot.Keys = @{}
foreach ($pref in Get-SetupCatalog) {
    $hive = Get-SetupRegistry $pref
    if (-not $hive.Keys.ContainsKey($pref.Path)) {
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
        $hive.Keys.Add($pref.Path, $key)
    }
    $hive.Keys[$pref.Path].Ids.Add($pref.Name, $pref.Id)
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
function Get-TestPreview($parameters) {
    # The GUI consumes merged host, warning and success streams.
    $output = @(Invoke-WindowsSetup @parameters -PassThru *>&1)
    $plans = @($output | Where-Object { $_.PSObject.Properties['PlanItems'] })
    Assert-True ($plans.Count -eq 1 -and $plans[0].PlanItems -is [string[]]) 'one typed plan among merged streams'
    if ($parameters['Mode'] -eq 'History') {
        Assert-True ($output.Count -eq 1) 'History returns only one object in a GUI runspace'
    } elseif ($parameters['Mode'] -ne 'Undo') {
        Assert-True ($plans[0].PlanState -is [string] -and $plans[0].PlanState.Length -gt 0) 'state token even for an empty preview'
    }
    return $plans[0]
}

$script:passed = 0
try {
    $catalog = @(Get-SetupCatalog)
    Assert-True ($catalog.Count -eq 36) 'expected catalog size'
    Assert-True (@($catalog | Group-Object Machine, Path, Name | Where-Object Count -ne 1).Count -eq 0) 'unique targets'
    Assert-True (@($catalog | Where-Object { $_.Path -notlike 'Software\*' -or $_.Value -notin 0,1 }).Count -eq 0) 'scope'
    Invoke-WindowsSetup *> $null
    Invoke-TestSetup List
    Invoke-WindowsSetup -Mode Apply -WhatIf *> $null
    Invoke-TestSetup Undo
    Assert-Failure { Invoke-TestSetup Apply 'Work,Typo' } 'Typo'
    Assert-Failure { Invoke-TestSetup Undo 'Explorer' } 'Groups'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Items ThisPC } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Explorer -Items @() } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Default -Items $null } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Explorer -Items 'Gallery, ' } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Explorer -Items ThisPC,NotListed } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Apps -Items OneDrive } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Games -Items 9WZDNCRFHVFW } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Default -Items NoSnapshots } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Default -Items WidgetBoard } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Recall -Items NoSnapshots } 'AllowRecall'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Recall,Offers -Items NoSnapshots -AllowRecallSnapshotDeletion } 'Recall'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Device,Work -Items WidgetBoard } 'Device'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Device -Items WidgetBoard } 'Device'
    Assert-Failure { Invoke-WindowsSetup -Mode List -Groups Start -Items Tips } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -Groups Device -Items WidgetBoard } 'Device'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -Items Gallery } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode History -Items Gallery } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode History -Groups Explorer } 'Groups'
    Assert-Failure { Invoke-WindowsSetup -Mode History -Groups Device -SettingsOnly } 'SettingsOnly'
    Assert-True ((Get-TestPreview @{Mode='History'}).PlanItems.Count -eq 0) 'History before setup'
    Assert-Failure { Invoke-WindowsSetup -Mode Preview -ExpectedPlan Tips } 'ExpectedPlan'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Explorer -PassThru } 'PassThru'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -ExpectedPlan @() } 'ExpectedPlan'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -ExpectedPlan Tips } 'WhatIf'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -SettingsOnly } 'SettingsOnly'
    Assert-Failure { Invoke-WindowsSetup -Mode Preview -SettingsOnly } 'SettingsOnly'
    Assert-Failure { Invoke-WindowsSetup -Mode List -SettingsOnly } 'SettingsOnly'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -Groups Device -SettingsOnly } 'SettingsOnly'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -Groups Start -SettingsOnly } 'SettingsOnly'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -ExpectedState 'wrong' } 'ExpectedState'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Start -ExpectedState 'wrong' } 'ExpectedState'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Start -Items Tips -ExpectedState ' ' } 'ExpectedState'
    Assert-Failure { Invoke-WindowsSetup -Mode Apply -Groups Start -Items Tips -ExpectedState 'wrong' -Language en } 'Preview'
    $undoRequest = @{Mode = 'Undo'; WhatIf = $true}
    Assert-True ((Get-TestPreview $undoRequest).PlanItems.Count -eq 0) 'no journals or backup directory'
    $fake.Registry.ThisPC = 1
    $fake.Denied = 'Gallery'
    $preview = Get-TestPreview @{Groups = 'Explorer'; Items = 'ThisPC,Gallery,Home'}
    Assert-True (($preview.PlanItems -join ',') -ceq 'Home') 'preview excludes matching and unwritable values'
    $fake.Denied = ''
    $fake.Registry = @{}
    Assert-True ($fake.Writes -eq 0 -and -not [IO.Directory]::Exists($sandbox)) 'read-only modes'

    $fake.Registry = @{ ThisPC = 2; Tips = 0; Settings353698 = 'Other'; SoftLanding = -1; Unrelated = 38 }
    Invoke-TestSetup Apply
    Assert-True ($fake.Registry.Section -eq 1 -and $fake.Registry.Home -eq 0 -and $fake.Registry.Gallery -eq 0) 'Start and Explorer'
    Assert-True ($fake.Registry.ThisPC -eq 1 -and $fake.Registry.Settings353698 -eq 'Other') 'custom DWORD changed, non-DWORD preserved'
    Assert-True (-not $fake.Registry.ContainsKey('Extensions') -and -not $fake.Registry.ContainsKey('Sync')) 'optional settings excluded'
    $writes = $fake.Writes
    Invoke-TestSetup Apply
    Assert-True ($fake.Writes -eq $writes -and @(Get-ActiveFiles).Count -eq 2) 'idempotent and original snapshot retained'
    Invoke-TestSetup Apply 'Default,Work,Login'
    Assert-True ($fake.Registry.Extensions -eq 0 -and @(Get-ActiveFiles).Count -eq 3) 'incremental snapshot'
    Assert-True ($fake.Registry.RestartApps -eq 0 -and $fake.Registry.Highlights -eq 0) 'restart and search preferences'
    $fake.Registry.Home = 7
    $writes = $fake.Writes
    Assert-Failure { Invoke-TestSetup Apply 'Explorer' } 'Home'
    Invoke-WindowsSetup -Mode Undo -WhatIf *> $null
    Assert-True ($fake.Writes -eq $writes -and @(Get-ActiveFiles).Count -eq 3) 'undo preview does not close journals'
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
    $duplicate = [IO.Path]::Combine($sandbox, "active-$([guid]::NewGuid().ToString('N'))-2.json")
    [IO.File]::Copy($path, $duplicate)
    Assert-Failure { Invoke-TestSetup Undo } 'active-'
    [IO.File]::Delete($duplicate)
    foreach ($invalid in '{', $valid.Replace('WebResults','NotAnId'), $valid.Replace('WebResults','WidgetBoard'), ($valid -replace '"After":\s*0', '"After": 2'), ($valid -replace '"Before":\s*null', '"Before": "text"')) {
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
    $emptyBatch = Get-TestPreview $undoRequest
    Assert-True ($emptyBatch.PlanItems.Count -eq 1 -and $emptyBatch.PlanItems[0] -like 'Journal:*') 'journal cleanup before first write'
    Assert-True (((Get-TestPreview @{Mode='History'}).PlanItems -join ',') -ceq 'ArchiveEmpty') 'interruption before first write listed as archive only'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -Items ThisPC } 'Items'
    $cleanupPlan = Get-TestPreview @{Mode='Undo'; WhatIf=$true; Items='ArchiveEmpty'}
    Invoke-WindowsSetup -Mode Undo -Items ArchiveEmpty -ExpectedPlan $cleanupPlan.PlanItems *> $null
    Assert-True ($fake.Registry.ThisPC -eq 1) 'interruption before first write'
    $path = Save-SetupJournal $contextForTest $plan
    [IO.File]::Move($path, ($path -replace '-0\.json$', '-1.json'))
    $fake.Registry = @{ ThisPC = 1; Gallery = 0 }
    Assert-Failure { Invoke-TestSetup Apply Start } 'Undo'
    Invoke-TestSetup Undo
    Assert-True ($fake.Registry.Count -eq 1 -and $fake.Registry.Gallery -eq 0) 'undo only attempted writes'
    $fake.Registry = @{ Gallery = 1; Extensions = 1; RestartApps = 1; WebResults = 1; Sync = 1 }
    Invoke-TestSetup Apply 'Default,Login,Work,Bing,QuietSync'
    $userSettings = @($catalog | Where-Object { -not $_.Machine -and $_.Group -ne 'Recall' })
    Assert-True ($fake.Registry.Count -eq $userSettings.Count) 'all regular groups'
    foreach ($pref in $userSettings) {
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
        Assert-True ($lines.Count -eq ($catalog.Count + @(Get-SetupApps).Count + 4) -and ($lines -match $match).Count -eq 1) "list $lang"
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
    $drive.State = 'Absent'
    $fake.Registry = @{ Diagnostics = 0; AdsId = 1 }
    Invoke-TestSetup Apply Privacy
    Assert-True ($fake.Registry.Diagnostics -eq 0 -and $fake.Registry.AdsId -eq 0) 'never relax an existing diagnostic policy'
    Invoke-TestSetup Undo
    Assert-True ($fake.Registry.Diagnostics -eq 0 -and $fake.Registry.AdsId -eq 1) 'restore advertising preference'
    $fake.Registry = @{}
    Assert-Failure { Invoke-TestSetup Apply 'Recall,Default' } 'Recall'
    Assert-Failure { Invoke-TestSetup Apply Recall } 'AllowRecallSnapshotDeletion'
    Invoke-WindowsSetup -Mode Apply -Groups Recall -WhatIf *> $null
    $contextForTest.Revision = 100
    Invoke-WindowsSetup -Mode Apply -Groups Recall -AllowRecallSnapshotDeletion *> $null
    Assert-True ($fake.Registry.Count -eq 0) 'Recall skips old builds and requires consent'
    $contextForTest.Revision = 4000
    Invoke-WindowsSetup -Mode Apply -Groups Recall -AllowRecallSnapshotDeletion *> $null
    Assert-True ($fake.Registry.NoSnapshots -eq 1 -and $fake.Registry.Count -eq 1) 'Recall explicit choice only'
    Invoke-TestSetup Undo
    Assert-Failure { Invoke-TestSetup Apply 'Default,Device' } 'Device'
    Assert-Failure { Invoke-TestSetup Apply Device } 'Device'
    $store.Admin = $true
    $contextForTest.Edition = 'Core'
    Invoke-TestSetup Apply Device
    Assert-True ($fake.Registry.Count -eq 0) 'unsupported edition'
    $contextForTest.Edition = 'Professional'
    Invoke-TestSetup Apply Device
    Assert-True ($fake.Registry.Count -eq 4 -and $fake.Registry.WidgetBoard -eq 0 -and -not $fake.Registry.ContainsKey('WebPolicy')) 'Pro machine policies'
    Invoke-TestSetup Undo
    Assert-True ($fake.Registry.Count -eq 4 -and $contextForTest.Folder -eq $sandbox) 'profile undo cannot touch machine policies'
    Invoke-TestSetup Undo Device
    Assert-True ($fake.Registry.Count -eq 0) 'separate machine rollback'
    $contextForTest.Edition = 'Enterprise'
    Invoke-TestSetup Apply Device
    Assert-True ($fake.Registry.Count -eq 5 -and $fake.Registry.WebPolicy -eq 0) 'Enterprise web policy'
    Invoke-TestSetup Undo Device
    $store.Admin = $false
    $contextForTest.Edition = 'Professional'

    $apps = @(Get-SetupApps)
    Assert-True ($apps.Count -eq 17 -and @($apps | Group-Object Product | Where-Object Count -ne 1).Count -eq 0) 'unique Store IDs'
    foreach ($app in $apps) {
        Assert-True ($app.Family -match '^[A-Za-z0-9.]+_[a-z0-9]{13}$' -and $app.Product -match '^[A-Z0-9]{12}$') "exact Store identity $($app.Label)"
        $store.Installed[$app.Family] = $true
    }
    $keep = 'Microsoft.WindowsStore','Microsoft.DesktopAppInstaller','Microsoft.WindowsCalculator','Microsoft.XboxIdentityProvider','Microsoft.WindowsTerminal','Microsoft.Windows.Photos'
    foreach ($name in $keep) { $store.Installed["$($name)_8wekyb3d8bbwe"] = $true }
    $gaming = 'Microsoft.GamingServices_8wekyb3d8bbwe'
    $clip = 'Clipchamp.Clipchamp_yxz26nhyzhsrt'
    $copilot = 'Microsoft.Copilot_8wekyb3d8bbwe'
    Invoke-TestSetup Preview
    Invoke-WindowsSetup -Mode Apply -WhatIf *> $null
    $store.WinGet = $false
    Invoke-TestSetup Apply Apps
    $store.WinGet = $true
    $store.FailScan = $true
    Invoke-TestSetup Apply Apps
    $store.FailScan = $false
    Assert-True ($store.Removed.Count -eq 0) 'Store dry run and missing tooling'
    $store.Data = 'Clipchamp.Clipchamp'
    $store.BadFamily = 'Microsoft.Copilot'
    $store.Block = 'Microsoft.GamingServices'
    Invoke-TestSetup Apply
    Assert-True ($store.Removed.Count -eq 14 -and $store.Installed[$gaming] -and $store.Installed[$copilot] -and $store.Installed[$clip]) 'skip data, wrong publisher and protected services'
    Assert-True ($store.Installed.Count -eq $keep.Count + 3 -and 'Microsoft.XboxGamingOverlay_8wekyb3d8bbwe' -in $store.Removed) 'only selected packages removed'
    Invoke-WindowsSetup -Mode Undo -WhatIf *> $null
    Assert-True ($store.Restored.Count -eq 0) 'Store Undo preview'
    $store.Installed['Microsoft.GamingApp_8wekyb3d8bbwe'] = $true
    $fake.Drop = 'Home'
    Assert-Failure { Invoke-TestSetup Undo } 'Undo'
    Assert-True ($store.Restored.Count -eq 13 -and 'Microsoft.GamingApp_8wekyb3d8bbwe' -notin $store.Restored) 'restore software despite registry failure, leave manual reinstall'
    $fake.Drop = ''
    Invoke-TestSetup Undo
    $store.Block = $store.BadFamily = $store.Data = ''
    Invoke-TestSetup Apply GamingServices
    Assert-True (-not $store.Installed[$gaming] -and $store.Installed[$copilot]) 'explicit Gaming Services removal'
    $store.FailRestore = $true
    Assert-Failure { Invoke-TestSetup Undo } 'Undo'
    $store.FailRestore = $false
    $ticket = [IO.Path]::Combine($sandbox,'store-9MWPM2CQNLHN.json')
    $original = [IO.File]::ReadAllText($ticket)
    [IO.File]::WriteAllText($ticket,$original.Replace($gaming,$copilot))
    Assert-Failure { Invoke-TestSetup Undo } 'Undo'
    Assert-True (-not $store.Installed[$gaming]) 'foreign package rejected'
    [IO.File]::WriteAllText($ticket,$original)
    Invoke-TestSetup Undo
    Assert-True ($store.Installed[$gaming] -and -not [IO.File]::Exists($ticket)) 'recover from offline restoration'
    $store.FailRemove = $true
    Assert-Failure { Invoke-TestSetup Apply Copilot } 'Store'
    $store.FailRemove = $false
    Invoke-TestSetup Undo
    Invoke-TestSetup Apply
    Assert-True ($store.Installed.Count -eq $keep.Count -and -not $store.Installed[$gaming]) 'all unused apps including Gaming Services removed by default'
    Invoke-TestSetup Undo
    Assert-True ($store.Installed.Count -eq ($keep.Count + $apps.Count) -and $fake.Registry.Count -eq 0) 'restore entire profile'
    # A user may tick a single item in a large group. Other items can become
    # eligible between Preview and Apply and must still be left alone.
    $drive.State = 'User'
    $drive.Usage = 'Account'
    $store.Data = 'Microsoft.BingWeather'
    $selection = @{ Groups = 'Default'; Items = @('OneDrive','Gallery','9WZDNCRFHVFW','9WZDNCRFJ3Q2') }
    $preview = Get-TestPreview $selection
    Assert-True (($preview.PlanItems -join ',') -ceq 'Gallery,9WZDNCRFHVFW') 'mixed filtered preview'
    $drive.Usage = 'Unused'
    $store.Data = ''
    $selection.Items = $preview.PlanItems
    Invoke-WindowsSetup -Mode Apply @selection -NonInteractive *> $null
    Assert-True ($fake.Registry.Count -eq 1 -and $fake.Registry.Gallery -eq 0 -and $drive.State -eq 'User') 'only approved preference'
    Assert-True (-not $store.Installed['Microsoft.BingNews_8wekyb3d8bbwe'] -and $store.Installed.Count -eq ($keep.Count + $apps.Count - 1)) 'only approved app'
    Assert-True ((Get-TestPreview $selection).PlanItems.Count -eq 0) 'matching and journalled items excluded'
    $first = Get-TestPreview $undoRequest
    Assert-True ($first.PlanItems.Count -eq 3 -and 'Gallery' -in $first.PlanItems -and '9WZDNCRFHVFW' -in $first.PlanItems) 'undo planned IDs plus batch token'
    Invoke-WindowsSetup -Mode Apply -Groups Default -Items OneDrive *> $null
    $writes = $fake.Writes
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -ExpectedPlan $first.PlanItems } 'WhatIf'
    Assert-True ($fake.Writes -eq $writes -and $drive.State -eq 'Absent') 'new journals abort stale Undo before writing'
    $next = Get-TestPreview $undoRequest
    Assert-True ('OneDrive' -in $next.PlanItems) 'OneDrive undo planned'
    $drive.State = 'User'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -ExpectedPlan $next.PlanItems } 'WhatIf'
    $updated = Get-TestPreview $undoRequest
    Assert-True ('OneDrive' -notin $updated.PlanItems) 'manual reinstall only archives journal'
    $store.NoInstall = $true
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -ExpectedPlan $updated.PlanItems -NonInteractive } 'Undo'
    $store.NoInstall = $false
    Assert-True (($store.LastArguments -join ' ') -ceq 'install --exact --id 9WZDNCRFHVFW --source msstore --scope user --no-upgrade --disable-interactivity') 'GUI refuses interactive Store terms'
    $retry = Get-TestPreview $undoRequest
    Assert-True ($retry.PlanItems.Count -eq 2 -and '9WZDNCRFHVFW' -in $retry.PlanItems) 'unsuccessful reinstall retains journal'
    Invoke-WindowsSetup -Mode Undo -ExpectedPlan $retry.PlanItems *> $null
    Assert-True ('--disable-interactivity' -notin $store.LastArguments) 'CLI still permits agreement prompts'
    $store.Admin = $true
    Invoke-WindowsSetup -Mode Apply -Groups Device -Items WidgetBoard *> $null
    $deviceUndo = Get-TestPreview @{Mode = 'Undo'; Groups = 'Device'; WhatIf = $true}
    Assert-True ($fake.Registry.Count -eq 1 -and 'WidgetBoard' -in $deviceUndo.PlanItems) 'device single preference'
    Assert-True ((Get-TestPreview $undoRequest).PlanItems.Count -eq 0) 'device journal isolated'
    Invoke-WindowsSetup -Mode Undo -Groups Device -ExpectedPlan $deviceUndo.PlanItems *> $null
    $store.Admin = $false
    $choice = @{Mode = 'Apply'; Groups = 'Explorer'; Items = 'Gallery'}
    Invoke-WindowsSetup @choice *> $null
    $old = Get-TestPreview $undoRequest
    Invoke-TestSetup Undo
    Invoke-WindowsSetup @choice *> $null
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -ExpectedPlan $old.PlanItems } 'WhatIf'
    Assert-True ($fake.Registry.Count -eq 1) 'new journal with identical preference IDs invalidates confirmation'
    Invoke-TestSetup Undo
    Assert-True ((Get-TestPreview $undoRequest).PlanItems.Count -eq 0) 'no pending batches'
    # Bind approval to the actual before values and package versions. Selection
    # order, language, and skipped items must not affect what the GUI submits.
    $drive.State = 'User'
    $fake.Registry.ThisPC = 2
    $store.Data = 'Microsoft.BingWeather'
    $approved = Get-TestPreview @{Groups='Default'; Items='OneDrive,9WZDNCRFJ3Q2,ThisPC,9WZDNCRFHVFW,Section'; Language='en'}
    $request = @{
        Mode='Apply'; Groups='OneDrive,News,Explorer,Start'; Items=$approved.PlanItems
        ExpectedState=$approved.PlanState; Language='en'
    }
    $permuted = Get-TestPreview @{Groups='News,Start,OneDrive,Explorer'; Items='Section,ThisPC,9WZDNCRFHVFW,OneDrive'; Language='ru'}
    Assert-True ($approved.PlanState -ceq $permuted.PlanState) 'state from effective actions independent of language and order'
    $writes = $fake.Writes
    $removed = $store.Removed.Count
    $driveRemoves = $drive.Removes
    $fake.Registry.ThisPC = 3
    Assert-Failure { Invoke-WindowsSetup @request } 'Preview'
    $fake.Registry.ThisPC = 1
    Assert-Failure { Invoke-WindowsSetup @request } 'Preview'
    $fake.Registry.ThisPC = 2
    $store.Version = '2.0.0.0'
    Assert-Failure { Invoke-WindowsSetup @request } 'Preview'
    $store.Version = '1.0.0.0'
    $drive.Usage = 'Files'
    Assert-Failure { Invoke-WindowsSetup @request } 'Preview'
    $drive.Usage = 'Unused'
    $contextForTest.Owner = 'other profile'
    Assert-Failure { Invoke-WindowsSetup @request } 'Preview'
    $contextForTest.Owner = 'mock-device/mock-user'
    Assert-True ($fake.Writes -eq $writes -and $store.Removed.Count -eq $removed -and $drive.Removes -eq $driveRemoves) 'stale approval blocks the entire batch'
    Assert-True ((Get-TestPreview $undoRequest).PlanItems.Count -eq 0) 'rejected approval leaves no journals'
    $store.Data = ''
    Invoke-WindowsSetup @request *> $null
    Assert-True ($fake.Registry.ThisPC -eq 1 -and $store.Removed.Count -eq ($removed + 1) -and $drive.State -eq 'Absent') 'approved changes applied without a previously skipped app'
    Invoke-WindowsSetup -Mode Apply -Groups Recall -Items NoSnapshots -AllowRecallSnapshotDeletion *> $null
    $store.FailScan = $true
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -WhatIf -PassThru } 'Mock AppX'
    $drive.Busy = $true
    $settings = @{Mode = 'Undo'; SettingsOnly = $true; WhatIf = $true}
    $settingsPlan = Get-TestPreview $settings
    Assert-True ($settingsPlan.PlanItems.Count -eq 4 -and 'NoSnapshots' -in $settingsPlan.PlanItems -and 'ThisPC' -in $settingsPlan.PlanItems) 'profile settings incl. Recall remain recoverable without AppX or OneDrive'
    $storePath = [IO.Path]::Combine($sandbox,'store-9WZDNCRFHVFW.json')
    $drivePath = Get-OneDriveRecord $contextForTest
    $savedStore = [IO.File]::ReadAllText($storePath)
    $savedDrive = [IO.File]::ReadAllText($drivePath)
    [IO.File]::WriteAllText($storePath, '{')
    [IO.File]::WriteAllText($drivePath, '{')
    Invoke-WindowsSetup -Mode Undo -SettingsOnly -ExpectedPlan $settingsPlan.PlanItems *> $null
    Assert-True ($fake.Registry.Count -eq 1 -and $fake.Registry.ThisPC -eq 2) 'settings-only restores all profile preferences'
    Assert-True ((Get-TestPreview $settings).PlanItems.Count -eq 0) 'settings-only ignores software journals in plan and token'
    Assert-True ([IO.File]::ReadAllText($storePath) -eq '{' -and [IO.File]::ReadAllText($drivePath) -eq '{') 'software journals neither read for validation nor archived'
    [IO.File]::WriteAllText($storePath, $savedStore)
    [IO.File]::WriteAllText($drivePath, $savedDrive)
    $store.FailScan = $false
    $drive.Busy = $false
    $software = Get-TestPreview $undoRequest
    Assert-True ($software.PlanItems.Count -eq 3 -and 'OneDrive' -in $software.PlanItems -and '9WZDNCRFHVFW' -in $software.PlanItems) 'normal recovery still available after settings-only undo'
    Invoke-WindowsSetup -Mode Undo -ExpectedPlan $software.PlanItems *> $null
    Assert-True ($drive.State -eq 'User' -and $store.Installed.Count -eq ($keep.Count + $apps.Count)) 'restore remaining clients'
    # Selective recovery can narrow a single V1 file, then narrow V2 again.
    $history = @{Mode='History'}
    $fake.Registry = @{ ThisPC = 2; Gallery = 1 }
    Invoke-TestSetup Apply Explorer
    $batch = @(Get-ActiveFiles)[0]
    $original = [IO.File]::ReadAllText($batch)
    $writes = $fake.Writes
    foreach ($bad in @($null,'','  ','Unknown','Gallery,','Gallery,Extensions','ArchiveEmpty','OneDrive','9WZDNCRFHVFW','WidgetBoard')) {
        Assert-Failure { Invoke-WindowsSetup -Mode Undo -Items $bad } 'Items'
    }
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -Items @() } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -Items @('Gallery',$null) } 'Items'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -Items '9WZDNCRFHVFW' -SettingsOnly } 'Items'
    Assert-True ($fake.Writes -eq $writes -and [IO.File]::ReadAllText($batch) -ceq $original) 'empty and missing selections never widen Undo'
    $one = @{Mode='Undo'; WhatIf=$true; Items='Gallery'}
    $galleryPlan = Get-TestPreview $one
    Assert-True ($galleryPlan.PlanItems.Count -eq 2 -and 'Gallery' -in $galleryPlan.PlanItems) 'Gallery only preview'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -Items 'Gallery,Home' -ExpectedPlan $galleryPlan.PlanItems } 'WhatIf'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -ExpectedPlan $galleryPlan.PlanItems } 'WhatIf'
    $fake.Drop = 'Gallery'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -Items Gallery -ExpectedPlan $galleryPlan.PlanItems } 'Undo'
    Assert-True ([IO.File]::ReadAllText($batch) -ceq $original) 'failed write leaves all prior records'
    $fake.Drop = ''
    Invoke-WindowsSetup -Mode Undo -Items Gallery -ExpectedPlan $galleryPlan.PlanItems *> $null
    Assert-True ($fake.Registry.Gallery -eq 1 -and $fake.Registry.ThisPC -eq 1 -and $fake.Registry.Home -eq 0) 'undo one preference in a batch'
    $remaining = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($batch))
    Assert-True ($remaining.Version -eq 2 -and $remaining.Changes.Count -eq 2) 'atomic replacement retains a readable subset'
    $archives = @([IO.Directory]::GetFiles($sandbox,'closed-*.json') | Where-Object { [IO.File]::ReadAllText($_) -ceq $original })
    Assert-True ($archives.Count -eq 1) 'previous full batch is archived'
    Assert-True (((Get-TestPreview $history).PlanItems -join ',') -eq 'Home,ThisPC') 'partial undo removes just its own history item'
    Invoke-WindowsSetup -Mode Apply -Groups Explorer -Items Gallery *> $null
    $fake.Registry.Home = 7
    $manual = Get-TestPreview @{Mode='Undo'; WhatIf=$true; Items='Home'; SettingsOnly=$true}
    Assert-True ($manual.PlanItems.Count -eq 1 -and $manual.PlanItems[0] -like 'Journal:*') 'manual change needs journal closure only'
    Invoke-WindowsSetup -Mode Undo -Items Home -SettingsOnly -ExpectedPlan $manual.PlanItems *> $null
    Assert-True (((Get-TestPreview $history).PlanItems -join ',') -eq 'Gallery,ThisPC') 'reapply restored item then retire a manual override'
    Invoke-TestSetup Undo
    Assert-True ($fake.Registry.ThisPC -eq 2 -and $fake.Registry.Gallery -eq 1 -and $fake.Registry.Home -eq 7) 'full undo after selective undo and reapplication'

    $fake.Registry = @{}
    # Keep a read handle open that denies File.Replace. The original must
    # survive and a second Undo must be able to complete the pending split.
    Invoke-TestSetup Apply Explorer
    $batch = @(Get-ActiveFiles)[0]
    $original = [IO.File]::ReadAllText($batch)
    $denyReplace = [IO.File]::Open($batch, 'Open', 'Read', 'Read')
    try { Assert-Failure { Invoke-WindowsSetup -Mode Undo -Items Gallery } 'Replace' }
    finally { $denyReplace.Dispose() }
    Assert-True ([IO.File]::ReadAllText($batch) -ceq $original -and -not $fake.Registry.ContainsKey('Gallery')) 'busy journal remains retryable after registry write'
    Invoke-WindowsSetup -Mode Undo -Items Gallery *> $null
    Assert-True (((Get-TestPreview $history).PlanItems -join ',') -eq 'Home,ThisPC') 'resumes after interrupted journal replacement'
    Invoke-TestSetup Undo

    $prefix = Save-SetupJournal $contextForTest $plan
    [IO.File]::Move($prefix, ($prefix -replace '-0\.json$', '-2.json'))
    $fake.Registry = @{ThisPC=1; Home=0; Gallery=0}
    $interruptPlan = Get-TestPreview @{Mode='Undo'; Items='ThisPC'; WhatIf=$true}
    Invoke-WindowsSetup -Mode Undo -Items ThisPC -ExpectedPlan $interruptPlan.PlanItems *> $null
    Assert-True (((Get-TestPreview $history).PlanItems -join ',') -eq 'Home') 'V2 never includes unattempted suffix of interrupted V1'
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -Items Gallery } 'Items'
    Assert-Failure { Invoke-TestSetup Apply Start } 'Undo'
    Invoke-TestSetup Undo
    Assert-True ($fake.Registry.Count -eq 1 -and $fake.Registry.Gallery -eq 0) 'pending prefix only after interrupted partial rollback'
    $fake.Registry = @{}
    $store.Admin = $true
    Invoke-TestSetup Apply Device
    Assert-True ((Get-TestPreview @{Mode='History'; Groups='Device'}).PlanItems.Count -eq 4) 'device history'
    Assert-True ((Get-TestPreview $history).PlanItems.Count -eq 0) 'device entries absent in profile history'
    $machinePlan = Get-TestPreview @{Mode='Undo'; Groups='Device'; Items='ActivityUpload,ActivityPublish'; WhatIf=$true}
    Invoke-WindowsSetup -Mode Undo -Groups Device -Items ActivityPublish,ActivityUpload -ExpectedPlan $machinePlan.PlanItems *> $null
    Assert-True ($fake.Registry.Count -eq 2 -and $fake.Registry.WidgetBoard -eq 0 -and $fake.Registry.DeviceDiagnostics -eq 1) 'device batch split'
    Invoke-TestSetup Undo Device
    $store.Admin = $false

    Invoke-TestSetup Apply 'News,OneDrive,Explorer'
    # Simulate records changing from archive-only to actionable after the
    # final preview, while a different restoration step was still running.
    $byId = @{}
    foreach ($pref in Get-SetupCatalog) { if (-not $pref.Machine) { $byId[$pref.Id] = $pref } }
    $pending = Get-UndoScope $contextForTest $byId $false $null
    $writes = $fake.Writes
    $installed = $store.Installed.Count
    $restores = $drive.Restores
    Assert-Failure { Restore-SetupBatches $contextForTest $pending $byId -Approved 'Journal:archive-only' } 'OneDrive'
    Assert-True ($fake.Writes -eq $writes -and $store.Installed.Count -eq $installed -and $drive.Restores -eq $restores) 'archive-only approval cannot write settings or reinstall software'
    Assert-True ((Get-TestPreview $history).PlanItems.Count -eq 6) 'changed archive-only records remain pending'
    $store.FailScan = $true
    $drive.Busy = $true
    $fake.Unreadable = 'Home'
    $allPending = Get-TestPreview $history
    Assert-True ($allPending.PlanItems.Count -eq 6 -and 'OneDrive' -in $allPending.PlanItems -and '9WZDNCRFHVFW' -in $allPending.PlanItems) 'history uses no live app checks'
    Assert-True ((Get-TestPreview @{Mode='History'; SettingsOnly=$true}).PlanItems.Count -eq 3) 'history settings-only'
    $galleryPlan = Get-TestPreview $one
    $newsJson = [IO.File]::ReadAllText($storePath)
    [IO.File]::WriteAllText($storePath,'{')
    Invoke-WindowsSetup -Mode Undo -Items Gallery -ExpectedPlan $galleryPlan.PlanItems *> $null
    Assert-True ($fake.Registry.Count -eq 2 -and [IO.File]::ReadAllText($storePath) -eq '{') 'irrelevant software journals never validated for registry Undo'
    $fake.Unreadable = ''
    $store.FailScan = $false
    $weather = Get-TestPreview @{Mode='Undo'; WhatIf=$true; Items='9WZDNCRFJ3Q2'}
    Invoke-WindowsSetup -Mode Undo -Items 9WZDNCRFJ3Q2 -ExpectedPlan $weather.PlanItems *> $null
    Assert-True ($store.Installed['Microsoft.BingWeather_8wekyb3d8bbwe'] -and -not $store.Installed['Microsoft.BingNews_8wekyb3d8bbwe'] -and $drive.State -eq 'Absent') 'restore exactly one app without touching other records'
    $drive.Busy = $false
    $store.FailScan = $true
    Invoke-WindowsSetup -Mode Undo -Items OneDrive *> $null
    Assert-True ($drive.State -eq 'User' -and $fake.Registry.Count -eq 2) 'OneDrive only without AppX'
    $store.FailScan = $false
    [IO.File]::WriteAllText($storePath,$newsJson)
    $store.Installed['Microsoft.BingNews_8wekyb3d8bbwe'] = $true
    $fake.Registry.Remove('Home')
    Assert-True ((Get-TestPreview $history).PlanItems.Count -eq 3) 'manual restoration does not remove history'
    $archive = Get-TestPreview @{Mode='Undo'; WhatIf=$true; Items='Home'}
    Assert-Failure { Invoke-WindowsSetup -Mode Undo -Items 'Home,9WZDNCRFHVFW' -ExpectedPlan $archive.PlanItems } 'WhatIf'
    Invoke-WindowsSetup -Mode Undo -Items 'Home,9WZDNCRFHVFW' *> $null
    Assert-True (((Get-TestPreview $history).PlanItems -join ',') -eq 'ThisPC') 'archive manually restored items only'
    Invoke-TestSetup Undo
    Assert-True ($fake.Registry.Count -eq 0 -and (Get-TestPreview $history).PlanItems.Count -eq 0) 'legacy full Undo still works'
    Write-Output "PASS $script:passed checks in PowerShell $($PSVersionTable.PSVersion). Simulated registry, Store and OneDrive only."
} finally {
    # Remove only files in this unique, flat scratch directory. Never recurse.
    if ([IO.Directory]::Exists($sandbox)) {
        $dir = Get-Item -LiteralPath $sandbox -Force
        if ($dir.FullName -ne [IO.Path]::GetFullPath($sandbox) -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw 'Unexpected scratch directory'
        }
        foreach ($folder in @([IO.Path]::Combine($sandbox,'Device'),$sandbox)) {
            if (-not [IO.Directory]::Exists($folder)) { continue }
            if ([IO.File]::GetAttributes($folder) -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected link' }
            foreach ($file in [IO.Directory]::GetFiles($folder)) {
                if ([IO.Path]::GetFileName($file) -match '^(writer\.lock|(active|closed)-[0-9a-f]{32}-\d+\.json|[0-9a-f]{32}\.tmp|onedrive-(pending|removed)\.json|closed-(onedrive|store)-[0-9a-f]{32}\.json|store-[a-z0-9]{12}\.json)$') {
                    [IO.File]::Delete($file)
                }
            }
            [IO.Directory]::Delete($folder)
        }
    }
}
