#requires -Version 5.1
# Windows PowerShell, STA. Exercise real controls and runspaces with a synthetic
# engine. The file extensions example also uses the real preview with fake inputs.
if ($MyInvocation.InvocationName -eq '.') {
    function Invoke-WindowsSetup {
        [CmdletBinding(SupportsShouldProcess)]
        param(
            [string]$Mode, [string[]]$Items, [string[]]$Groups, [string]$Language,
            [string[]]$ExpectedPlan, [string]$ExpectedState, [switch]$SettingsOnly,
            [switch]$PassThru, [switch]$AllowRecallSnapshotDeletion, [switch]$NonInteractive
        )
        if (-not $NonInteractive) { throw 'Unexpected interactive worker' }
        Write-Host "MOCK $Mode / $Language / $Groups / $Items"
        if ($Mode -eq 'Preview') {
            if ($Items.Count -eq 1 -and $Items[0] -eq 'Extensions') {
                # Exercise the production pipeline for the documented example.
                # Only a read-only preview can reach this branch.
                $preview = @{ Mode = 'Preview'; Groups = $Groups; Items = $Items; Language = $Language; PassThru = $true }
                . (Join-Path $PSScriptRoot 'WindowsSetup.ps1')
                function Get-SetupContext { [pscustomobject]@{ Owner = 'mock'; Edition = 'Professional'; Build = 26100 } }
                function Read-Preference { 1 }
                function Test-PreferenceAccess { $true }
                function Read-SetupJournals {}
                Invoke-WindowsSetup @preview
                return
            }
            if ($Items -contains 'QuietSync' -or $Items -contains 'Sync') { throw 'Simulated failure' }
            if ($Items -contains 'AdsId') { Write-Warning 'Simulated warning' }
            # One selected setting and OneDrive deliberately fail eligibility checks.
            [pscustomobject]@{ PlanItems = [string[]]@($Items | Where-Object { $_ -notin 'Home','OneDrive' }); PlanState = 'mock-state' }
        } elseif ($Mode -eq 'Undo') {
            if ($Language -eq 'en' -and -not $SettingsOnly) { throw 'Mock Store unavailable' }
            if ($SettingsOnly) { Write-Host 'Settings only recovery' }
            if ($PassThru -and $WhatIfPreference) { [pscustomobject]@{ PlanItems = @('Extensions','Journal:test') } }
            elseif (($ExpectedPlan -join ',') -ne 'Extensions,Journal:test') { throw 'Missing Undo approval' }
        } elseif ($Mode -eq 'Apply') {
            if ($ExpectedState -cne 'mock-state') { throw 'Missing plan state' }
            if ($Items -contains 'Home' -or $Items -contains 'OneDrive') { throw 'Unapproved action' }
            if (($Items -contains 'NoSnapshots') -ne [bool]$AllowRecallSnapshotDeletion) { throw 'Wrong Recall consent' }
        }
    }
    return
}

$ErrorActionPreference = 'Stop'
if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') { throw 'Run this test in STA mode' }
$testBackend = $PSCommandPath
. (Join-Path $PSScriptRoot 'NoThanks365.ps1') -Language ru
$enginePath = $testBackend
$script:passed = 0
function Assert-View([bool]$ok, [string]$message) {
    if (-not $ok) { throw "FAILED $message. $($ui.ResultTitle.Text) $($ui.Log.Text)" }
    $script:passed++
}
function Invoke-Click($target) {
    if (-not $target.IsEnabled) { throw "Disabled control $($target.Name)" }
    if ($target -is [Windows.Controls.CheckBox]) { $target.IsChecked = -not $target.IsChecked }
    $target.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent,$target))
}
function Wait-UiWorker {
    $timeout = [Diagnostics.Stopwatch]::StartNew()
    while ($ui.Working -and $timeout.Elapsed.TotalSeconds -lt 12) {
        [void]$ui.Window.Dispatcher.Invoke([Windows.Threading.DispatcherPriority]::Background,[Action]{})
        Start-Sleep -Milliseconds 20
    }
    Assert-View (-not $ui.Working) 'worker timed out'
}
function Invoke-WorkerButton($button) {
    if ($enginePath -ne $testBackend -or $enginePath -notlike '*Test-NoThanks365.ps1') { throw 'Refusing to call a live engine' }
    Invoke-Click $button
    Assert-View ($ui.Working -and -not $ui.Back.IsEnabled -and -not $ui.EN.IsEnabled) 'work in progress, controls disabled'
    Wait-UiWorker
    Assert-View ($ui.FullLog.Contains('MOCK')) 'synthetic worker response'
}
Initialize-View
try {
    Assert-View ($ui.Page -eq 'Settings' -and $ui.Title.Text -eq 'Настройки') 'initial language and page'
    Assert-View (-not $ui.Working -and -not $ui.Worker) 'no startup scan'
    $choiceIds = @($ui.Rows | ForEach-Object { $_.Ids })
    $knownIds = @((Get-SetupCatalog).Id) + @((Get-SetupApps).Product) + 'OneDrive'
    Assert-View (-not (Compare-Object $knownIds $choiceIds)) 'all engine actions exactly once'
    Assert-View (@(Get-SelectedOptions | Where-Object Page -ne Settings).Count -eq 0) 'no removal by default'
    Invoke-Click $ui.Clear
    Assert-View (-not $ui.Review.IsEnabled) 'empty plan disabled'
    Invoke-Click $ui.Nav.Extras
    Invoke-Click $ui.Boxes.Extensions
    Invoke-WorkerButton $ui.Review
    Assert-View ($ui.Plan.Count -eq 1 -and $ui.Plan[0] -eq 'Extensions' -and $ui.PlanState.Length -gt 20) 'real preview with fake registry'
    Assert-View ($ui.Log.Text -match 'Показывать расширения файлов' -and $ui.FullLog -match 'Windows 11 Professional' -and $ui.Submit.IsEnabled) 'documented review flow'
    Invoke-Click $ui.Back
    Invoke-Click $ui.Nav.Settings
    Invoke-Click $ui.EN
    Assert-View ($ui.Title.Text -eq 'Settings' -and $ui.Counts.Extras.Text -eq '1') 'language switch preserves extras'
    $ui.Search.Text = 'gallery'
    Assert-View ($ui.Boxes.Count -eq 1 -and $ui.Boxes.Gallery) 'search'
    Invoke-Click $ui.Boxes.Gallery
    Invoke-Click $ui.ResetSearch
    Invoke-Click $ui.Boxes.Home
    Invoke-WorkerButton $ui.Review
    Assert-View ($ui.Plan.Count -eq 2 -and $ui.Plan -contains 'Gallery' -and $ui.Plan -contains 'Extensions') 'preview across pages'
    Assert-View ($ui.Log.Text -match 'CHANGE SETTINGS \(2\)' -and $ui.Log.Text -match 'SKIPPED \(1\)' -and $ui.Log.Text -notmatch 'MOCK') 'plain plan'
    Invoke-Click $ui.Details
    Assert-View ($ui.Log.Text -match 'MOCK Preview' -and $ui.Details.Content -eq 'Summary') 'plan details'
    Invoke-Click $ui.Details
    Assert-View ($ui.Log.Text -eq $ui.SummaryLog) 'return to summary'
    Invoke-Click $ui.Back
    Assert-View ($ui.Plan.Count -eq 0 -and -not $ui.PlanState -and $ui.Checked.Home) 'back invalidates approval'
    Invoke-WorkerButton $ui.Review
    Invoke-WorkerButton $ui.Submit
    Assert-View ($ui.ResultTitle.Text -eq 'Finished' -and $ui.Log.Text -match 'MOCK Apply' -and $ui.Log.Text -notmatch 'Home') 'only approved actions applied'
    Invoke-Click $ui.Back
    $ui.Search.Text = 'gallery'
    Invoke-Click $ui.Default
    Assert-View (-not $ui.Search.Text) 'preset clears filter'
    Invoke-Click $ui.Nav.Apps
    Assert-View ($ui.Boxes.Count -eq 18 -and $ui.Boxes.OneDrive.IsChecked) 'default includes apps'
    Invoke-Click $ui.Boxes.'9MWPM2CQNLHN'
    Invoke-Click $ui.RU
    Assert-View (-not $ui.Boxes.'9MWPM2CQNLHN'.IsChecked) 'gaming services deselection persists'
    Invoke-Click $ui.GroupButtons[2]
    Assert-View ($ui.Counts.Apps.Text -eq '7') 'game section can be cleared'
    Invoke-WorkerButton $ui.Review
    Assert-View (-not $ui.Submit.IsEnabled -and $ui.Risk.Visibility -eq 'Visible') 'removal requires consent'
    Assert-View ($ui.Log.Text -match 'УДАЛИТЬ ПРИЛОЖЕНИЯ \(6\)' -and $ui.Log.Text -match 'Simulated warning') 'warnings and removals in summary'
    Invoke-Click $ui.Consent
    Invoke-Click $ui.Consent
    Assert-View (-not $ui.Submit.IsEnabled) 'withdrawing consent blocks removal'
    Invoke-Click $ui.Consent
    Invoke-WorkerButton $ui.Submit
    Assert-View ($ui.Log.Text -notmatch '9MWPM2CQNLHN|OneDrive' -and $ui.Log.Text -match '9MV0B5HZVK9Z') 'app exclusions'
    Invoke-Click $ui.Back
    Invoke-Click $ui.Nav.Recall
    Assert-View (-not $ui.Review.IsEnabled) 'Recall is not in the default preset'
    Invoke-Click $ui.Boxes.NoSnapshots
    Invoke-WorkerButton $ui.Review
    Assert-View ($ui.Plan.Count -eq 1 -and $ui.ConsentText.Text -match 'Recall' -and -not $ui.Consent.IsChecked) 'separate Recall consent'
    Invoke-Click $ui.Consent
    Invoke-WorkerButton $ui.Submit
    Assert-View ($ui.Log.Text -match 'Recall / NoSnapshots' -and $ui.ResultTitle.Text -eq 'Операция завершена') 'only Recall, explicit consent'
    Invoke-Click $ui.Back
    $ui.IsAdmin = $false
    Invoke-Click $ui.Nav.Device
    Invoke-Click $ui.Boxes.WidgetBoard
    Invoke-WorkerButton $ui.Review
    Assert-View ($ui.Plan.Count -eq 1 -and $ui.Submit.Visibility -eq 'Collapsed') 'machine scope blocked without admin'
    Invoke-Click $ui.Back
    $ui.IsAdmin = $true
    Invoke-WorkerButton $ui.Undo
    Invoke-WorkerButton $ui.Submit
    Assert-View ($ui.Log.Text -match 'Undo / ru / Device' -and $ui.ResultTitle.Text -eq 'Операция завершена') 'machine undo token'
    Invoke-Click $ui.Back
    Invoke-Click $ui.Nav.Extras
    Invoke-Click $ui.Clear
    Invoke-Click $ui.Boxes.Sync
    Invoke-WorkerButton $ui.Review
    Assert-View ($ui.Log.Text -match 'Simulated failure' -and $ui.Submit.Visibility -eq 'Collapsed') 'preview failure cannot apply'
    Invoke-Click $ui.Back
    Invoke-Click $ui.Clear
    Invoke-Click $ui.Nav.Apps
    Invoke-Click $ui.Boxes.OneDrive
    Invoke-WorkerButton $ui.Review
    Assert-View ($ui.Plan.Count -eq 0 -and $ui.Submit.Visibility -eq 'Collapsed') 'no changes possible'
    Invoke-Click $ui.Back
    Invoke-WorkerButton $ui.Undo
    Invoke-WorkerButton $ui.Submit
    Assert-View ($ui.Log.Text -match 'Undo / ru /' -and $ui.Log.Text -notmatch 'Device' -and $ui.ResultTitle.Text -eq 'Операция завершена') 'profile undo independent of checkboxes'
    Invoke-Click $ui.Back
    Invoke-Click $ui.EN
    Invoke-WorkerButton $ui.Undo
    Assert-View ($ui.Log.Text -match 'Mock Store unavailable' -and $ui.UndoSettings.Visibility -eq 'Visible' -and $ui.Submit.Visibility -eq 'Collapsed') 'failed Store review offers settings recovery'
    Invoke-WorkerButton $ui.UndoSettings
    Assert-View ($ui.Log.Text -match 'Settings only recovery' -and $ui.ResultHint.Text -match 'Apps and OneDrive') 'settings only recovery preview'
    Invoke-WorkerButton $ui.Submit
    Assert-View ($ui.Log.Text -match 'Settings only recovery' -and $ui.ResultTitle.Text -eq 'Finished') 'settings only recovery confirmed'
    # Build the isolated admin view without invoking UAC or starting a process.
    $ui.Window.Close()
    $DeviceOnly = $true
    $DeviceIds = 'WidgetBoard,ActivityPublish'
    Initialize-View
    Assert-View ($ui.Nav.Count -eq 1 -and $ui.Nav.Device -and $ui.Page -eq 'Device') 'admin page isolated'
    Assert-View ($ui.Boxes.WidgetBoard.IsChecked -and $ui.Boxes.ActivityPublish.IsChecked -and @(Get-SelectedOptions).Count -eq 2) 'admin choices retained'
    Invoke-Click $ui.RU
    Assert-View ($ui.Counts.Device.Text -eq '2' -and $ui.Profiles.Visibility -eq 'Collapsed' -and -not $ui.Worker) 'admin view waits for review'
    Write-Output "PASS $script:passed GUI checks in PowerShell $($PSVersionTable.PSVersion). Simulated Windows actions only."
} finally {
    $ui.Timer.Stop()
    if ($ui.Worker) { $ui.Worker.Dispose() }
    $ui.Working = $false
    $ui.Window.Close()
}
