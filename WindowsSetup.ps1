#requires -Version 5.1
<#
.SYNOPSIS
    Preview, apply or undo Windows 11 preferences and remove selected unused apps.
.EXAMPLE
    .\WindowsSetup.ps1 -Mode Preview -Groups Default,Work
.EXAMPLE
    .\WindowsSetup.ps1 -Mode Apply
.EXAMPLE
    .\WindowsSetup.ps1 -Mode Undo -WhatIf
#>
[CmdletBinding(SupportsShouldProcess, PositionalBinding = $false)]
param(
    [ValidateSet('Preview', 'List', 'Apply', 'Undo')]
    [string] $Mode = 'Preview',
    [string[]] $Groups,
    [switch] $AllowRecallSnapshotDeletion,
    [ValidateSet('en', 'ru')]
    [string] $Language = $(if ($PSUICulture -match '^ru(-|$)') { 'ru' } else { 'en' })
)

function Get-Text([string]$ru, [string]$en) {
    if ($Language -eq 'ru') { return $ru }
    return $en
}

# The catalog is the only source of direct registry writes. Journals store IDs.
function Get-SetupCatalog {
    $current = 'Software\Microsoft\Windows\CurrentVersion'
    $advanced = "$current\Explorer\Advanced"
    $content = "$current\ContentDeliveryManager"
    $classes = 'Software\Classes\CLSID'
    $policies = 'Software\Policies\Microsoft\Windows'
    function New-Preference($group, $id, $path, $name, [int]$value, $label) {
        [pscustomobject]@{
            Group = $group; Id = $id; Path = $path; Name = $name; Value = $value; Label = $label
            Machine = $group -eq 'Device'
        }
    }

    New-Preference Start Section 'Software\Policies\Microsoft\Windows\Explorer' HideRecommendedSection 1 (Get-Text 'Скрыть раздел «Рекомендуем» целиком на поддерживаемых редакциях' 'Hide the entire Recommended section on supported editions')
    New-Preference Start Tips $advanced Start_IrisRecommendations 0 (Get-Text 'Убрать советы и предложения приложений из «Пуска»' 'Hide tips and app suggestions in Start')
    New-Preference Explorer ThisPC $advanced LaunchTo 1 (Get-Text 'Открывать «Этот компьютер» при запуске Проводника' 'Open File Explorer to This PC')
    New-Preference Explorer Home "$classes\{f874310e-b6b7-47dc-bc84-b9e6b38f5903}" System.IsPinnedToNameSpaceTree 0 (Get-Text 'Скрыть «Главная» в панели навигации' 'Hide Home in the navigation pane')
    New-Preference Explorer Gallery "$classes\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}" System.IsPinnedToNameSpaceTree 0 (Get-Text 'Скрыть «Галерея» в панели навигации' 'Hide Gallery in the navigation pane')

    New-Preference Offers Welcome $content SubscribedContent-310093Enabled 0 (Get-Text 'Убрать приветствие после обновлений' 'Skip the Windows welcome screen after updates')
    New-Preference Offers Setup "$current\UserProfileEngagement" ScoobeSystemSettingEnabled 0 (Get-Text 'Убрать предложения завершить настройку устройства' 'Turn off reminders to finish setting up this device')
    New-Preference Offers WindowsTips $content SubscribedContent-338389Enabled 0 (Get-Text 'Отключить советы по использованию Windows' 'Turn off Windows tips and suggestions')
    New-Preference Offers SoftLanding $content SoftLandingEnabled 0 (Get-Text 'Отключить обучающие подсказки оболочки' 'Turn off introductory tips in the Windows shell')
    foreach ($number in 338393, 353694, 353696, 353698) {
        New-Preference Offers "Settings$number" $content "SubscribedContent-${number}Enabled" 0 (Get-Text "Скрыть предложения в «Параметрах» ($number)" "Hide suggestions in Settings ($number)")
    }
    New-Preference Offers Share "$current\CDP" EnablePromotionalAppsForShare 0 (Get-Text 'Убрать продвижение приложений в меню «Поделиться»' 'Hide promoted apps in the Share dialog')
    New-Preference Offers Suggested "$current\Notifications\Settings\Windows.SystemToast.Suggested" Enabled 0 (Get-Text 'Отключить уведомления с предложениями сервисов' 'Turn off notifications that promote services')
    New-Preference Offers SilentApps $content SilentInstalledAppsEnabled 0 (Get-Text 'Отключить автоматическую установку предлагаемых приложений' 'Disable automatic installation of suggested apps')
    New-Preference Offers Highlights "$current\SearchSettings" IsDynamicSearchBoxEnabled 0 (Get-Text 'Убрать тематические подборки в поиске Windows' 'Hide search highlights in Windows Search')
    New-Preference Offers LockTips $content SubscribedContent-338387Enabled 0 (Get-Text 'Отключить советы на экране блокировки' 'Turn off lock screen tips')
    New-Preference Offers LockOverlay $content RotatingLockScreenOverlayEnabled 0 (Get-Text 'Убрать подсказки поверх обоев экрана блокировки' 'Hide suggestions over lock screen backgrounds')
    New-Preference Privacy AdsId "$current\AdvertisingInfo" Enabled 0 (Get-Text 'Отключить рекламный идентификатор приложений' 'Turn off the advertising ID for apps')
    New-Preference Privacy PersonalAds "$current\Privacy" TailoredExperiencesWithDiagnosticDataEnabled 0 (Get-Text 'Не использовать диагностику для персональных предложений' 'Stop using diagnostic data for tailored offers')
    New-Preference Privacy InkSamples 'Software\Microsoft\Input\TIPC' Enabled 0 (Get-Text 'Ограничить отправку образцов рукописного и текстового ввода' 'Limit inking and typing samples sent to Microsoft')
    New-Preference Privacy Diagnostics "$policies\DataCollection" AllowTelemetry 1 (Get-Text 'Оставить только обязательную диагностику Windows на поддерживаемых редакциях' 'Limit Windows diagnostics to required data on supported editions')
    New-Preference Widgets WidgetButton $advanced TaskbarDa 0 (Get-Text 'Скрыть кнопку виджетов, если Windows разрешает' 'Hide the Widgets button where writable')
    New-Preference Bing SearchSuggestions "$policies\Explorer" DisableSearchBoxSuggestions 1 (Get-Text 'Ограничить веб-поиск в «Пуске». Также отключает историю запросов Проводника' 'Limit Start web search. Also disables File Explorer search query history')
    New-Preference Recall NoSnapshots "$policies\WindowsAI" DisableAIDataAnalysis 1 (Get-Text 'Запретить снимки Recall. Windows удалит прежние снимки без возможности отката' 'Block Recall snapshots. Windows permanently deletes existing snapshots')

    # Machine policies are a separate operation with a separate rollback journal.
    New-Preference Device WidgetBoard 'Software\Policies\Microsoft\Dsh' AllowNewsAndInterests 0 (Get-Text 'Отключить панель виджетов и ленту для всех пользователей' 'Disable the Widgets board and feed for all users')
    New-Preference Device ActivityPublish "$policies\System" PublishUserActivities 0 (Get-Text 'Запретить публикацию действий пользователя' 'Block publishing of user activities')
    New-Preference Device ActivityUpload "$policies\System" UploadUserActivities 0 (Get-Text 'Запретить загрузку истории действий в облако' 'Block upload of user activities')
    New-Preference Device DeviceDiagnostics "$policies\DataCollection" AllowTelemetry 1 (Get-Text 'Ограничить диагностику устройства обязательными данными' 'Limit device diagnostic data to required only')
    New-Preference Device WebPolicy "$policies\Windows Search" ConnectedSearchUseWeb 0 (Get-Text 'Запретить веб-результаты на Enterprise и Education' 'Disable web results on Enterprise and Education')

    New-Preference Login RestartApps 'Software\Microsoft\Windows NT\CurrentVersion\Winlogon' RestartApps 0 (Get-Text 'Не открывать заново поддерживаемые приложения после входа' 'Keep Windows from reopening supported apps at sign-in')
    New-Preference Work Extensions $advanced HideFileExt 0 (Get-Text 'Показывать расширения файлов' 'Show file name extensions')
    New-Preference Work EndTask "$advanced\TaskbarDeveloperSettings" TaskbarEndTask 1 (Get-Text 'Добавить «Завершить задачу» на панели задач (возможна потеря несохранённых данных при нажатии)' 'Add End task to the taskbar menu (using it may discard unsaved work)')
    New-Preference Bing WebResults "$current\Search" BingSearchEnabled 0 (Get-Text 'Ограничить веб-результаты Bing (может игнорироваться)' 'Limit Bing web results (some builds may ignore this setting)')
    New-Preference QuietSync Sync $advanced ShowSyncProviderNotifications 0 (Get-Text 'Скрыть уведомления поставщиков синхронизации, включая полезные' 'Hide sync provider notifications, including potentially useful ones')
}

function Get-SetupContext {
    if ([Environment]::OSVersion.Platform -ne 'Win32NT' -or -not [Environment]::Is64BitProcess) {
        throw (Get-Text 'Используйте 64-разрядный PowerShell в Windows 11.' 'Run 64-bit PowerShell on Windows 11.')
    }
    $os = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SOFTWARE\Microsoft\Windows NT\CurrentVersion')
    try {
        $build = [int]$os.GetValue('CurrentBuildNumber')
        $revision = [int]$os.GetValue('UBR', 0)
        $edition = [string]$os.GetValue('EditionID')
        if ($build -lt 22000 -or $os.GetValue('InstallationType') -ne 'Client') {
            throw (Get-Text 'Этот профиль предназначен для клиентской Windows 11.' 'This profile requires a client edition of Windows 11.')
        }
    } finally { if ($os) { $os.Dispose() } }

    $local = [Environment]::GetFolderPath('LocalApplicationData')
    $machine = [Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Cryptography', 'MachineGuid', $null)
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    if (-not $local -or -not $machine -or -not $sid) { throw (Get-Text 'Не удалось определить компьютер или профиль пользователя.' 'Could not identify the computer or user profile.') }
    [pscustomobject]@{
        Edition = $edition; Build = $build; Revision = $revision; Owner = "$machine/$sid"
        Folder = [IO.Path]::Combine($local, 'WindowsSetup', 'Backups')
    }
}

function Get-UserRegistry { return [Microsoft.Win32.Registry]::CurrentUser }

function Get-SetupRegistry($item) {
    if ($item.Machine) { return [Microsoft.Win32.Registry]::LocalMachine }
    return Get-UserRegistry
}

function Test-SetupAdmin {
    $principal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-DeviceSetupFolder {
    # Use one administrator-writable directory and lock for all machine-policy runs.
    $base = [Environment]::GetFolderPath('ProgramFiles')
    if (-not $base) { throw 'ProgramFiles' }
    foreach ($part in 'NoThanks365','Device') {
        $base = [IO.Path]::Combine($base, $part)
        if ([IO.Directory]::Exists($base) -and ([IO.File]::GetAttributes($base) -band [IO.FileAttributes]::ReparsePoint)) {
            throw (Get-Text 'Нельзя использовать ссылку для журнала Device.' 'Device journal paths cannot contain links.')
        }
    }
    return $base
}

# Read only the named value. Never coerce an unfamiliar registry type to DWORD.
function Read-Preference($item) {
    $key = (Get-SetupRegistry $item).OpenSubKey($item.Path)
    if ($null -eq $key) { return $null }
    try {
        if ($key.GetValueNames() -notcontains $item.Name) { return $null }
        if ($key.GetValueKind($item.Name) -ne [Microsoft.Win32.RegistryValueKind]::DWord) { return 'Other' }
        $value = $key.GetValue($item.Name)
        if ($value -isnot [int]) { throw (Get-Text "Значение $($item.Id) изменилось при чтении." "$($item.Id) changed while being read.") }
        return $value
    } finally { $key.Dispose() }
}

function Write-Preference($item, $value) {
    $root = Get-SetupRegistry $item
    if ($null -eq $value) {
        $key = $root.OpenSubKey($item.Path, $true)
        if ($null -eq $key) { return }
        try { $key.DeleteValue($item.Name, $false) } finally { $key.Dispose() }
    } else {
        $key = $root.CreateSubKey($item.Path)
        try { $key.SetValue($item.Name, [int]$value, [Microsoft.Win32.RegistryValueKind]::DWord) }
        finally { $key.Dispose() }
    }
}

function Get-MachinePolicy($item) {
    [Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\$($item.Path)", $item.Name, $null)
}

function Test-AccessError($exception) {
    $cause = $exception.GetBaseException()
    return ($cause -is [System.Security.SecurityException] -or $cause -is [UnauthorizedAccessException])
}

function Test-StartPolicy($context, $item) {
    if ($context.Build -lt 22621 -or $context.Edition -notmatch '^(Professional|Enterprise|Education|IoTEnterprise)') {
        Write-Warning (Get-Text 'Политика скрытия всего раздела «Рекомендуем» не поддерживается на этой редакции или сборке. Останется только настройка советов.' 'This Windows edition or build does not support hiding the full Recommended section. Only the tips setting will be available.')
        return $false
    }
    $machinePolicy = Get-MachinePolicy $item
    if ($null -ne $machinePolicy) {
        Write-Warning (Get-Text 'Раздел «Рекомендуем» настроен политикой компьютера. Пропускаю.' 'Skipping the Recommended section because a computer policy controls it.')
        return $false
    }
    return $true
}

function Test-PreferenceAccess($item) {
    # Check the nearest existing parent without creating keys or changing ACLs.
    $path = $item.Path
    $root = Get-SetupRegistry $item
    try {
        while ($path) {
            $key = $root.OpenSubKey($path, $true)
            if ($null -ne $key) { $key.Dispose(); return $true }
            if (-not $path.Contains('\')) { break }
            $path = $path.Substring(0, $path.LastIndexOf('\'))
        }
    } catch {
        if (-not (Test-AccessError $_.Exception)) { throw }
        return $false
    }
    return $false
}

function Get-SetupPlan($items, $context) {
    foreach ($item in $items) {
        $hive = if ($item.Machine) { 'HKLM' } else { 'HKCU' }
        Write-Verbose "$hive\$($item.Path) -> $($item.Name)"
        try {
            if ($item.Id -eq 'Section' -and -not (Test-StartPolicy $context $item)) { continue }
            if ($item.Machine -or $item.Id -in 'Diagnostics','NoSnapshots') {
                $supported = $context.Edition -match '^(Professional|Enterprise|Education|IoTEnterprise)'
                if ($item.Id -eq 'WebPolicy') { $supported = $context.Edition -match '^(Enterprise|Education|IoTEnterprise)' }
                if ($item.Id -eq 'NoSnapshots' -and ($context.Build -lt 26100 -or ($context.Build -eq 26100 -and $context.Revision -lt 3915))) { $supported = $false }
                if (-not $supported) {
                    Write-Warning (Get-Text "$($item.Id) — политика не поддерживается в этой версии Windows." "$($item.Id) policy is unsupported on this edition or build.")
                    continue
                }
            }
            if ($item.Id -in 'Diagnostics','NoSnapshots','SearchSuggestions' -and $null -ne (Get-MachinePolicy $item)) {
                Write-Warning (Get-Text "$($item.Id) — сохранена политика компьютера." "$($item.Id) is already managed by a machine policy.")
                continue
            }
            $before = Read-Preference $item
        } catch {
            if (-not (Test-AccessError $_.Exception)) { throw }
            Write-Warning (Get-Text "Нет доступа для чтения $($item.Id). Пропускаю." "Skipping $($item.Id) because read access was denied.")
            continue
        }
        if ($before -is [string]) {
            Write-Warning (Get-Text "$($item.Id) имеет тип, отличный от DWORD. Пропускаю." "Skipping $($item.Id) because its type differs from DWORD.")
        } elseif ($null -ne $before -and $before -eq $item.Value) {
            Write-Host "[=] $($item.Label)"
        } elseif ($item.Path -like 'Software\Policies\*' -and $null -ne $before) {
            Write-Warning (Get-Text "$($item.Id) — существующая политика сохранена." "$($item.Id) — preserving existing policy.")
        } else {
            $from = if ($null -eq $before) { (Get-Text 'нет' 'absent') } else { $before }
            Write-Host "[$from -> $($item.Value)] $($item.Label)"
            [pscustomobject]@{ Id = $item.Id; Before = $before; After = $item.Value }
        }
    }
}

# Publish an immutable journal before the first write. A power loss can leave
# a .tmp file, which was never used to authorize changes.
function Write-SetupRecord($path, $record) {
    $temp = [IO.Path]::Combine([IO.Path]::GetDirectoryName($path), [guid]::NewGuid().ToString('N') + '.tmp')
    $bytes = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $record -Depth 5))
    $stream = [IO.File]::Open($temp, 'CreateNew', 'Write', 'None')
    try { $stream.Write($bytes, 0, $bytes.Length); $stream.Flush($true) }
    finally { $stream.Dispose() }
    [IO.File]::Move($temp, $path)
}

function Save-SetupJournal($context, $changes) {
    $id = [guid]::NewGuid().ToString('N')
    $path = [IO.Path]::Combine($context.Folder, "active-$id-0.json")
    Write-SetupRecord $path ([ordered]@{
        Version = 1; Owner = $context.Owner; CreatedUtc = [datetime]::UtcNow.ToString('o')
        Changes = @($changes)
    })
    return $path
}

function Read-SetupJournals($context, $catalog) {
    if (-not [IO.Directory]::Exists($context.Folder)) { return }
    $seen = @{}
    foreach ($path in [IO.Directory]::GetFiles($context.Folder, 'active-*.json')) {
        $record = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($path))
        if (($record.Version -isnot [int] -and $record.Version -isnot [long]) -or $record.Version -ne 1 -or
            $record.Owner -isnot [string] -or $record.Owner -cne $context.Owner -or
            $record.Changes -isnot [array] -or $record.Changes.Count -eq 0 -or
            [IO.Path]::GetFileName($path) -notmatch '^active-[0-9a-f]{32}-(\d{1,3})\.json$') {
            throw (Get-Text "Несовместимая резервная копия или другой профиль Windows. Файл $path" "Incompatible backup or different Windows profile. Check $path")
        }
        $attemptedCount = [int]$Matches[1]
        if ($attemptedCount -gt $record.Changes.Count) { throw (Get-Text "Неполная резервная копия $path" "Incomplete backup at $path") }
        foreach ($change in $record.Changes) {
            $id = $change.Id
            $before = $change.Before
            if ($id -isnot [string] -or -not $catalog.ContainsKey($id) -or $seen.ContainsKey($id) -or
                ($change.After -isnot [int] -and $change.After -isnot [long]) -or
                $change.After -ne $catalog[$id].Value -or
                ($catalog[$id].Machine -and $null -ne $before) -or
                ($null -ne $before -and $before -isnot [int] -and $before -isnot [long]) -or
                ($null -ne $before -and ($before -gt [int]::MaxValue -or $before -lt [int]::MinValue))) {
                throw (Get-Text "Некорректная запись в резервной копии $path" "Invalid entry in backup $path")
            }
            $seen[$id] = $true
        }
        # A stopped process may have written only a prefix of its plan.
        $attempted = @()
        if ($attemptedCount) { $attempted = @($record.Changes[0..($attemptedCount - 1)]) }
        [pscustomobject]@{ Path = $path; Changes = $attempted; Interrupted = $attemptedCount -lt $record.Changes.Count }
    }
}

function Restore-SetupChanges($changes, $catalog, [switch]$Preview) {
    $errorsFound = 0
    $kept = 0
    for ($i = $changes.Count - 1; $i -ge 0; $i--) {
        $change = $changes[$i]
        $item = $catalog[$change.Id]
        try {
            $current = Read-Preference $item
            if ($current -eq $change.Before) { continue }
            if ($current -ne $change.After) {
                $kept++
                Write-Warning (Get-Text "$($item.Id) изменён после настройки. Оставляю текущее значение." "$($item.Id) changed since setup. Keeping its current value.")
                continue
            }
            $to = if ($null -eq $change.Before) { (Get-Text 'удалить добавленное значение' 'remove the added value') } else { (Get-Text "вернуть $($change.Before)" "restore $($change.Before)") }
            Write-Host (Get-Text "[Откат] $($item.Id) — $to ($($item.Label))" "[Undo] $($item.Id) — $to ($($item.Label))")
            if ($Preview) { continue }
            Write-Preference $item $change.Before
            if ((Read-Preference $item) -ne $change.Before) { throw (Get-Text 'Проверка отката не прошла.' 'Could not verify the restored value.') }
        } catch {
            $errorsFound++
            Write-Warning "$($item.Id) — $_"
        }
    }
    if ($errorsFound) { throw (Get-Text "Ошибок отката — $errorsFound. Копия сохранена. Исправьте причину и повторите -Mode Undo." "Undo failed for $errorsFound settings. The backup was retained. Fix the issue and retry -Mode Undo.") }
    if ($kept) { Write-Warning (Get-Text "Сохранено более поздних изменений — $kept." "Kept $kept subsequent changes.") }
}

function Close-SetupJournal($path) {
    $name = [IO.Path]::GetFileName($path) -replace '^active-', 'closed-'
    [IO.File]::Move($path, [IO.Path]::Combine([IO.Path]::GetDirectoryName($path), $name))
}

function Set-SetupChanges($changes, $catalog, $context) {
    $path = Save-SetupJournal $context $changes
    Write-Host (Get-Text "Каталог резервных копий — $($context.Folder)" "Backup folder — $($context.Folder)")
    $attempted = @()
    try {
        foreach ($change in $changes) {
            $item = $catalog[$change.Id]
            if ((Read-Preference $item) -ne $change.Before) { throw (Get-Text "$($item.Id) изменён во время подготовки." "$($item.Id) changed during preparation.") }
            # Move the recovery boundary forward before each individual write.
            $next = $path -replace '-\d+\.json$', "-$($attempted.Count + 1).json"
            [IO.File]::Move($path, $next)
            $path = $next
            $attempted += $change
            Write-Preference $item $change.After
            if ((Read-Preference $item) -ne $change.After) { throw (Get-Text "$($item.Id) — проверка записи не прошла." "Could not verify the write to $($item.Id).") }
        }
    } catch {
        $failure = $_
        Write-Warning (Get-Text "Ошибка применения. Возвращаю изменения этого запуска. $failure" "Could not apply settings. Reverting the changes from this run. $failure")
        Restore-SetupChanges $attempted $catalog
        Close-SetupJournal $path
        throw $failure
    }
    $undo = if ($catalog[$changes[0].Id].Machine) { '-Mode Undo -Groups Device' } else { '-Mode Undo' }
    Write-Host (Get-Text "Проверено записанных значений — $($changes.Count). Для отмены используйте $undo." "Verified $($changes.Count) registry writes. Use $undo to revert them.")
}

# Require both registration and a binary. A leftover key is not a working install.
function Resolve-OneDriveInstallation($machineKey, $machineFile, $userKey, $userFile) {
    if ($machineKey -and $machineFile) { return 'Machine' }
    if ($machineKey -or $machineFile) { return 'Unknown' }
    if ($userKey -and $userFile) { return 'User' }
    if ($userKey -or $userFile) { return 'Unknown' }
    return 'Absent'
}

# Only the desktop sync client installed for this user can be removed.
function Get-OneDriveInstallation {
    $arp = 'Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe'
    $machine = [Microsoft.Win32.Registry]::LocalMachine
    $machineKey = $false
    $machineFile = $false
    foreach ($branch in 'SOFTWARE', 'SOFTWARE\WOW6432Node') {
        $key = $machine.OpenSubKey("$branch\$arp")
        if ($key) { $key.Dispose(); $machineKey = $true }
        if ([Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\$branch\Microsoft\OneDrive", 'Version', $null)) { $machineKey = $true }
    }
    foreach ($folder in 'ProgramFiles', 'ProgramFilesX86') {
        $base = [Environment]::GetFolderPath($folder)
        if ($base -and (Test-Path -LiteralPath "$base\Microsoft OneDrive\OneDrive.exe" -PathType Leaf -ErrorAction Stop)) { $machineFile = $true }
    }
    $key = (Get-UserRegistry).OpenSubKey("Software\$arp")
    $registered = $null -ne $key
    if ($key) { $key.Dispose() }
    $local = [Environment]::GetFolderPath('LocalApplicationData')
    $binary = Test-Path -LiteralPath "$local\Microsoft\OneDrive\OneDrive.exe" -PathType Leaf -ErrorAction Stop
    Resolve-OneDriveInstallation $machineKey $machineFile $registered $binary
}

function Get-OneDriveUsage {
    if ([Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\OneDrive','SilentAccountConfig',0)) { return 'Policy' }
    $root = Get-UserRegistry
    foreach ($subkey in 'Software\Microsoft\OneDrive\Accounts', 'Software\SyncEngines\Providers\OneDrive') {
        $key = $root.OpenSubKey($subkey)
        if ($key) {
            try { if ($key.SubKeyCount -or $key.ValueCount) { return 'Account' } }
            finally { $key.Dispose() }
        }
    }
    if ([Microsoft.Win32.Registry]::GetValue('HKEY_CURRENT_USER\Software\Microsoft\OneDrive','UserFolder',$null)) { return 'Account' }
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $roots = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\SyncRootManager')
    if ($roots) {
        try { if ($roots.GetSubKeyNames() -like "OneDrive!$sid!*") { return 'Account' } }
        finally { $roots.Dispose() }
    }
    $profileDir = [Environment]::GetFolderPath('UserProfile')
    if (-not $profileDir) { return 'Unknown' }
    $key = $root.OpenSubKey('Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders')
    if (-not $key) { return 'Unknown' }
    try {
        $defaults = @{ Desktop = 'Desktop'; Personal = 'Documents'; 'My Pictures' = 'Pictures' }
        foreach ($name in $key.GetValueNames()) {
            $raw = $key.GetValue($name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            if ($raw -is [string] -and ($raw -match 'OneDrive' -or [Environment]::ExpandEnvironmentVariables($raw) -match 'OneDrive')) { return 'Folders' }
        }
        foreach ($name in $defaults.Keys) {
            if ($key.GetValue($name) -ne "$profileDir\$($defaults[$name])") { return 'Folders' }
        }
    } finally { $key.Dispose() }
    $folder = "$profileDir\OneDrive"
    if (Get-ChildItem -LiteralPath $profileDir -Directory -Filter 'OneDrive - *' -Force -ErrorAction Stop | Select-Object -First 1) { return 'Folders' }
    foreach ($name in 'OneDrive', 'OneDriveConsumer', 'OneDriveCommercial') {
        foreach ($scope in 'Process', 'User') {
            $value = [Environment]::GetEnvironmentVariable($name, $scope)
            if ($value -and ($name -ne 'OneDrive' -or $value -ne $folder)) { return 'Account' }
        }
    }
    if (Test-Path -LiteralPath $folder -ErrorAction Stop) {
        $dir = Get-Item -LiteralPath $folder -Force -ErrorAction Stop
        if (-not $dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return 'Files' }
        if (Get-ChildItem -LiteralPath $folder -Force -ErrorAction Stop | Select-Object -First 1) { return 'Files' }
    }
    return 'Unused'
}

function Get-OneDriveInstaller {
    # Never run an uninstall string, an executable in the user profile or a path from a journal.
    foreach ($folder in 'System', 'SystemX86') {
        $base = [Environment]::GetFolderPath($folder)
        if (-not $base) { continue }
        $path = [IO.Path]::Combine($base, 'OneDriveSetup.exe')
        if (-not [IO.File]::Exists($path)) { continue }
        $signature = Get-AuthenticodeSignature -LiteralPath $path -ErrorAction Stop
        if ($signature.Status -eq 'Valid' -and $signature.SignerCertificate.Subject -match '(^|,\s*)O=Microsoft Corporation(,|$)') { return $path }
    }
    throw (Get-Text 'Не найден системный OneDriveSetup.exe с действительной подписью Microsoft.' 'No system OneDriveSetup.exe with a valid Microsoft signature was found.')
}

function Test-OneDriveSetupBusy {
    return ([Diagnostics.Process]::GetProcessesByName('OneDriveSetup').Length -gt 0)
}

function Get-OneDrivePlan($context) {
    try {
        if ([IO.Directory]::Exists($context.Folder) -and (Get-OneDriveRecord $context)) {
            Write-Host (Get-Text '[OneDrive] Уже есть журнал. Повторное удаление пропущено. Проверьте -Mode Undo -WhatIf.' '[OneDrive] An active journal exists. Skipping removal. Review -Mode Undo -WhatIf.')
            return $false
        }
        $state = Get-OneDriveInstallation
        if ($state -eq 'Absent') {
            Write-Host (Get-Text '[OneDrive] Клиент синхронизации не найден.' '[OneDrive] Sync client not found.')
            return $false
        }
        if ($state -ne 'User' -or (Test-OneDriveSetupBusy)) {
            Write-Warning (Get-Text 'OneDrive пропущен. Общая, неоднозначная или незавершённая установка.' 'Skipping OneDrive. Installation is shared, ambiguous or in progress.')
            return $false
        }
        $usage = Get-OneDriveUsage
        if ($usage -ne 'Unused') {
            Write-Warning (Get-Text "OneDrive пропущен. Возможна синхронизация, перенаправление папок или наличие файлов ($usage)." "Skipping OneDrive. Possible sync, redirected folders, files or uncertain state ($usage).")
            return $false
        }
        $null = Get-OneDriveInstaller
        return $true
    } catch {
        Write-Warning (Get-Text "OneDrive пропущен. Проверка не завершена. $_" "Skipping OneDrive. Preflight did not complete. $_")
        return $false
    }
}

function Start-OneDriveChange([switch]$Restore) {
    $setup = Get-OneDriveInstaller
    $argument = if ($Restore) { '/silent' } else { '/uninstall' }
    $expected = if ($Restore) { 'User' } else { 'Absent' }
    $process = Start-Process -FilePath $setup -ArgumentList $argument -WorkingDirectory ([IO.Path]::GetDirectoryName($setup)) -PassThru -ErrorAction Stop
    try {
        if (-not $process.WaitForExit(180000)) {
            throw (Get-Text 'OneDriveSetup ещё работает. Дождитесь окончания и проверьте -Mode Undo -WhatIf.' 'OneDriveSetup is still running. Wait for it to finish and review -Mode Undo -WhatIf.')
        }
        if ($process.ExitCode -ne 0) { throw "OneDriveSetup $argument (exit $($process.ExitCode))" }
    } finally { $process.Dispose() }
    for ($i = 0; $i -lt 30; $i++) {
        if ((Get-OneDriveInstallation) -eq $expected) { return }
        Start-Sleep -Seconds 1
    }
}

function Get-OneDriveRecord($context) {
    $paths = @([IO.Directory]::GetFiles($context.Folder, 'onedrive-*.json'))
    if (-not $paths.Count) { return }
    $record = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($paths[0]))
    if ($paths.Count -ne 1 -or [IO.Path]::GetFileName($paths[0]) -notin 'onedrive-pending.json','onedrive-removed.json' -or
        $record.Owner -isnot [string] -or $record.Owner -cne $context.Owner -or
        $record.Action -isnot [string] -or $record.Action -cne 'RemovePerUserOneDrive-v1') {
        throw (Get-Text 'Журнал OneDrive не подходит для этого профиля.' 'OneDrive journal does not match this profile.')
    }
    return $paths[0]
}

function Remove-SetupOneDrive($context) {
    if (-not (Get-OneDrivePlan $context)) { return }
    $pending = [IO.Path]::Combine($context.Folder, 'onedrive-pending.json')
    Write-SetupRecord $pending ([ordered]@{
        Owner = $context.Owner; Action = 'RemovePerUserOneDrive-v1'; CreatedUtc = [datetime]::UtcNow.ToString('o')
    })
    Start-OneDriveChange
    if ((Get-OneDriveInstallation) -ne 'Absent') {
        throw (Get-Text 'Удаление OneDrive не подтверждено. Журнал сохранён.' 'OneDrive removal could not be verified. Journal retained.')
    }
    [IO.File]::Move($pending, [IO.Path]::Combine($context.Folder, 'onedrive-removed.json'))
    Write-Host (Get-Text 'Клиент OneDrive удалён. Для переустановки используйте -Mode Undo.' 'OneDrive client removed. Use -Mode Undo to reinstall it.')
}

function Restore-SetupOneDrive($context, [switch]$Preview) {
    $path = Get-OneDriveRecord $context
    if (-not $path) { return }
    if (Test-OneDriveSetupBusy) { throw (Get-Text 'Дождитесь завершения OneDriveSetup и повторите откат.' 'Wait for OneDriveSetup to finish and retry Undo.') }
    $state = Get-OneDriveInstallation
    if ($state -eq 'Absent') {
        Write-Host (Get-Text '[OneDrive] Переустановить клиент для текущего пользователя. Вход и синхронизация не восстанавливаются.' '[OneDrive] Reinstall the current user client. Sign-in and sync settings are not restored.')
        if ($Preview) { return }
        Start-OneDriveChange -Restore
        if ((Get-OneDriveInstallation) -ne 'User') {
            throw (Get-Text 'Переустановка OneDrive не подтверждена. Повторите откат.' 'Could not verify OneDrive reinstallation. Retry Undo.')
        }
    } elseif ($state -in 'User','Machine') {
        Write-Host (Get-Text '[OneDrive] Клиент уже установлен. Оставляю его без изменений.' '[OneDrive] An installation already exists. Preserving it.')
    } else {
        throw (Get-Text 'Состояние OneDrive неясно. Проверьте установку вручную и повторите откат.' 'OneDrive state is ambiguous. Check the installation manually and retry Undo.')
    }
    if (-not $Preview) { [IO.File]::Move($path, [IO.Path]::Combine($context.Folder, "closed-onedrive-$([guid]::NewGuid().ToString('N')).json")) }
}

# These package families and product IDs are paired in the Microsoft Store catalog.
# Never feed wildcards, a path or a command from a journal to AppX or WinGet.
function Get-SetupApps {
    function New-StoreApp($group, $label, $family, $product) {
        [pscustomobject]@{
            Group = $group; Label = $label; Family = $family; Product = $product
            Name = $family.Substring(0, $family.LastIndexOf('_'))
        }
    }
    New-StoreApp Copilot 'Microsoft Copilot' Microsoft.Copilot_8wekyb3d8bbwe 9NHT9RB2F4HD
    New-StoreApp News 'MSN News' Microsoft.BingNews_8wekyb3d8bbwe 9WZDNCRFHVFW
    New-StoreApp News 'MSN Weather' Microsoft.BingWeather_8wekyb3d8bbwe 9WZDNCRFJ3Q2
    New-StoreApp Clipchamp 'Clipchamp' Clipchamp.Clipchamp_yxz26nhyzhsrt 9P1J8S7CCWWT
    New-StoreApp Xbox 'Xbox' Microsoft.GamingApp_8wekyb3d8bbwe 9MV0B5HZVK9Z
    New-StoreApp Xbox 'Xbox Game Bar' Microsoft.XboxGamingOverlay_8wekyb3d8bbwe 9NZKPSTSNW4P
    New-StoreApp Games 'Microsoft Solitaire Collection' Microsoft.MicrosoftSolitaireCollection_8wekyb3d8bbwe 9WZDNCRFHWD2
    New-StoreApp Games 'Candy Crush Saga' king.com.CandyCrushSaga_kgqvnymyfvs32 9NBLGGH18846
    New-StoreApp Games 'Candy Crush Soda Saga' king.com.CandyCrushSodaSaga_kgqvnymyfvs32 9NBLGGH1ZRPV
    New-StoreApp Games 'March of Empires' A278AB0D.59409702A30C3_h6adky7gbf63m 9NB79X98BTC7
    New-StoreApp Games 'March of Empires: War of Lords' A278AB0D.MarchofEmpires_h6adky7gbf63m 9NBLGGH33ZDV
    New-StoreApp Games 'Disney Magic Kingdoms' A278AB0D.DisneyMagicKingdoms_h6adky7gbf63m 9NBLGGH6BNG3
    New-StoreApp Games 'Bubble Witch 3 Saga' king.com.BubbleWitch3Saga_kgqvnymyfvs32 9PHNB71MKR4J
    New-StoreApp Games 'FarmVille 2 Country Escape' D52A8D61.FarmVille2CountryEscape_jwbwg6xx0377a 9WZDNCRDQWJK
    New-StoreApp Games 'Asphalt 8' GAMELOFTSA.Asphalt8Airborne_0pp20fcewvvtj 9WZDNCRFJ26J
    New-StoreApp Games 'Asphalt 9 / Legends' A278AB0D.Asphalt9_h6adky7gbf63m 9NZQPT0MWTD0
    New-StoreApp GamingServices 'Gaming Services' Microsoft.GamingServices_8wekyb3d8bbwe 9MWPM2CQNLHN
}

function Initialize-SetupAppx {
    if ($PSVersionTable.PSVersion.Major -ge 7) {
        Import-Module Appx -UseWindowsPowerShell -Scope Script -WarningAction SilentlyContinue -ErrorAction Stop
    } else {
        Import-Module Appx -Scope Script -ErrorAction Stop
    }
}

function Get-SetupWinGet {
    $installer = @(Get-AppxPackage -Name Microsoft.DesktopAppInstaller -ErrorAction Stop)
    $aliasPath = [IO.Path]::Combine([Environment]::GetFolderPath('LocalApplicationData'),'Microsoft\WindowsApps\winget.exe')
    if ($installer.Count -eq 1 -and $installer[0].PackageFamilyName -eq 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe' -and
        $installer[0].Status -eq 'Ok' -and (Test-Path -LiteralPath $aliasPath -PathType Leaf -ErrorAction Stop)) {
        return $aliasPath
    }
}

function Get-UserApp($app) {
    Get-AppxPackage -Name $app.Name -PackageTypeFilter Main -ErrorAction Stop
}

function Get-VerifiedApp($app) {
    $found = @(Get-UserApp $app)
    if (-not $found.Count) { return }
    $pkg = $found[0]
    if ($found.Count -ne 1 -or $pkg.Name -ne $app.Name -or $pkg.PackageFamilyName -ne $app.Family -or
        $pkg.Status -ne 'Ok' -or $pkg.IsFramework -or $pkg.IsResourcePackage -or $pkg.IsDevelopmentMode -or
        $pkg.NonRemovable -or $pkg.SignatureKind -ne 'Store' -or -not $pkg.PackageFullName) {
        throw (Get-Text 'Неоднозначный, защищённый или неподдерживаемый пакет.' 'Ambiguous, protected or unsupported package.')
    }
    return $pkg.PackageFullName
}

function Test-UserAppData($app) {
    $root = [IO.Path]::Combine([Environment]::GetFolderPath('LocalApplicationData'),'Packages',$app.Family)
    foreach ($subdir in '', 'LocalState', 'RoamingState', 'LocalCache', 'SystemAppData', 'Settings') {
        $path = [IO.Path]::Combine($root, $subdir)
        if (-not (Test-Path -LiteralPath $path -ErrorAction Stop)) { continue }
        $dir = Get-Item -LiteralPath $path -Force -ErrorAction Stop
        if (-not $dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $true }
        if ($subdir -and (Get-ChildItem -LiteralPath $path -Force -ErrorAction Stop | Select-Object -First 1)) { return $true }
    }
    return $false
}

function Get-AppPlan($apps, $context) {
    if (-not $apps.Count) { return }
    try {
        Initialize-SetupAppx
        if (-not (Get-SetupWinGet)) { throw (Get-Text 'Нет WinGet для переустановки.' 'WinGet unavailable for reinstallation.') }
    } catch {
        Write-Warning (Get-Text "Пропускаю приложения Store. $_" "Skipping Store apps. $_")
        return
    }
    foreach ($app in $apps) {
        try {
            $path = [IO.Path]::Combine($context.Folder, "store-$($app.Product).json")
            if ([IO.File]::Exists($path)) {
                Write-Host (Get-Text "[=] $($app.Label) — есть журнал отката." "[=] $($app.Label) — active recovery journal.")
                continue
            }
            $fullName = Get-VerifiedApp $app
            if (-not $fullName) {
                Write-Host (Get-Text "[=] $($app.Label) — нет в профиле." "[=] $($app.Label) — absent from this profile.")
            } elseif (Test-UserAppData $app) {
                Write-Warning (Get-Text "$($app.Label) — обнаружены данные. Пропускаю." "$($app.Label) — local data detected. Skipping.")
            } else {
                Write-Host (Get-Text "[-] Удалить $($app.Label) для текущего пользователя." "[-] Uninstall $($app.Label) for the current user.")
                [pscustomobject]@{ App = $app; FullName = $fullName; Path = $path }
            }
        } catch { Write-Warning "$($app.Label) — $_" }
    }
}

function Remove-UserApp($fullName) {
    Remove-AppxPackage -Package $fullName -PreserveRoamableApplicationData -Confirm:$false -ErrorAction Stop
}

function Remove-SetupApps($plan, $context) {
    $failed = 0
    foreach ($step in $plan) {
        $app = $step.App
        try {
            if ((Get-VerifiedApp $app) -ne $step.FullName -or (Test-UserAppData $app) -or -not (Get-SetupWinGet)) {
                Write-Warning (Get-Text "$($app.Label) — состояние изменилось. Пропускаю." "$($app.Label) changed after preview. Skipping.")
                continue
            }
            Write-SetupRecord $step.Path ([ordered]@{
                Owner = $context.Owner; Action = 'RemoveStoreApp-v1'; Family = $app.Family
                PreviousPackage = $step.FullName; CreatedUtc = [datetime]::UtcNow.ToString('o')
            })
            Remove-UserApp $step.FullName
            if (Get-VerifiedApp $app) { throw (Get-Text 'Удаление не подтверждено.' 'Could not verify removal.') }
            Write-Host (Get-Text "Удалено из профиля — $($app.Label)" "Removed from profile — $($app.Label)")
        } catch {
            $failed++
            Write-Warning "$($app.Label) — $_"
        }
    }
    if ($failed) { throw (Get-Text "Не удалось удалить приложений — $failed." "Failed to uninstall $failed apps.") }
}

function Install-UserApp($app) {
    # Reuse an existing staged family if possible, otherwise let WinGet present Store terms.
    try {
        Add-AppxPackage -RegisterByFamilyName -MainPackage $app.Family -ErrorAction Stop
    } catch { Write-Verbose "$($app.Label) — $_" }
    if (Get-VerifiedApp $app) { return }
    $client = Get-SetupWinGet
    if (-not $client -or (Test-SetupAdmin)) {
        throw (Get-Text 'Запустите откат с WinGet без повышения прав.' 'Run Undo with WinGet in a non-elevated shell.')
    }
    & $client install --exact --id $app.Product --source msstore --scope user --no-upgrade
    if ($LASTEXITCODE -ne 0) { throw "WinGet ($LASTEXITCODE)" }
}

function Restore-SetupApps($context, [switch]$Preview) {
    $paths = [IO.Directory]::GetFiles($context.Folder, 'store-*.json')
    if (-not $paths.Count) { return }
    $catalog = @{}
    foreach ($app in Get-SetupApps) { $catalog["store-$($app.Product).json"] = $app }
    Initialize-SetupAppx
    $failed = 0
    foreach ($path in $paths) {
        $app = $catalog[[IO.Path]::GetFileName($path)]
        $url = if ($app) { "https://apps.microsoft.com/detail/$($app.Product)" } else { '' }
        try {
            $record = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($path))
            if (-not $app -or $record.Owner -isnot [string] -or $record.Owner -cne $context.Owner -or
                $record.Action -isnot [string] -or $record.Action -cne 'RemoveStoreApp-v1' -or
                $record.Family -isnot [string] -or $record.Family -cne $app.Family) {
                throw (Get-Text 'Неверный журнал Store.' 'Invalid Store journal.')
            }
            if (-not (Get-VerifiedApp $app)) {
                Write-Host (Get-Text "[Откат] Переустановить $($app.Label). $url" "[Undo] Reinstall $($app.Label). $url")
                if ($Preview) { continue }
                Install-UserApp $app
                if (-not (Get-VerifiedApp $app)) { throw (Get-Text 'Переустановка не подтверждена.' 'Reinstallation could not be verified.') }
            }
            if (-not $Preview) {
                [IO.File]::Move($path, [IO.Path]::Combine($context.Folder, "closed-store-$([guid]::NewGuid().ToString('N')).json"))
            }
        } catch {
            $failed++
            Write-Warning "$_ $url"
        }
    }
    if ($failed) { throw (Get-Text "Не восстановлено приложений — $failed. Сохранены журналы. Повторите Undo." "Could not restore $failed apps. Journals retained. Retry Undo.") }
}

function Restore-SetupSoftware($context, [switch]$Preview) {
    $failure = $null
    try { Restore-SetupApps $context -Preview:$Preview }
    catch { $failure = $_; Write-Warning "$_" }
    Restore-SetupOneDrive $context -Preview:$Preview
    if ($failure) { throw $failure }
}

function Restore-SetupBatches($context, $journals, $catalog, $device, [switch]$Preview) {
    $failure = $null
    foreach ($journal in $journals) {
        try {
            Restore-SetupChanges $journal.Changes $catalog -Preview:$Preview
            if (-not $Preview) { Close-SetupJournal $journal.Path }
        } catch { $failure = $_; Write-Warning "$_" }
    }
    if (-not $device) { Restore-SetupSoftware $context -Preview:$Preview }
    if ($failure) { throw $failure }
}

function Invoke-WindowsSetup {
    [CmdletBinding(SupportsShouldProcess, PositionalBinding = $false)]
    param(
        [ValidateSet('Preview', 'List', 'Apply', 'Undo')]
        [string] $Mode = 'Preview',
        [string[]] $Groups,
        [switch] $AllowRecallSnapshotDeletion,
        [ValidateSet('en', 'ru')]
        [string] $Language = $(if ($PSUICulture -match '^ru(-|$)') { 'ru' } else { 'en' })
    )
    Set-StrictMode -Version 3.0
    $ErrorActionPreference = 'Stop'
    $items = @(Get-SetupCatalog)
    $apps = @(Get-SetupApps)
    $defaults = 'Start','Explorer','Offers','Privacy','Bing','Widgets','Apps','OneDrive'
    $appGroups = @($apps.Group | Select-Object -Unique)
    $device = $null -ne $Groups -and $Groups.Count -eq 1 -and $Groups[0] -eq 'Device'
    if ($PSBoundParameters.ContainsKey('Groups') -and ($Mode -eq 'List' -or ($Mode -eq 'Undo' -and -not $device))) {
        throw (Get-Text 'Для Undo можно указать только -Groups Device или опустить -Groups.' 'Undo accepts only -Groups Device or no groups. List accepts no groups.')
    }
    if ($Mode -eq 'List') {
        Write-Host "Default = $($defaults -join ',')"
        Write-Host "Apps = $($appGroups -join ',')"
        Write-Host (Get-Text 'Отдельно — Login, Work, QuietSync. Device и Recall запускаются отдельно.' 'Optional groups include Login, Work and QuietSync. Run Device and Recall separately.')
        foreach ($item in $items) { Write-Host "[$($item.Group)] $($item.Label)" }
        foreach ($app in $apps) { Write-Host (Get-Text "[$($app.Group)] Удалить $($app.Label) при успешной проверке" "[$($app.Group)] Uninstall $($app.Label) if checks pass") }
        Write-Host (Get-Text '[OneDrive] Удалить ненастроенный клиент текущего пользователя при успешной проверке.' '[OneDrive] Remove an unused per-user client if safety checks pass.')
        return
    }
    if (-not $PSBoundParameters.ContainsKey('Groups')) { $Groups = @('Default') }
    $selected = @(foreach ($group in ($Groups -split ',')) {
        $name = $group.Trim()
        if ($name -eq 'Default') { $defaults }
        elseif ($name -in $items.Group -or $name -in $appGroups -or $name -in 'OneDrive','Apps') { $name }
        else { throw (Get-Text "Неизвестная группа «$name». Посмотрите -Mode List." "Unknown group «$name». Use -Mode List to see available groups.") }
    })
    if (-not $selected) { throw (Get-Text 'Не выбраны группы настроек.' 'No groups selected.') }
    if ('Apps' -in $selected) { $selected += $appGroups }
    if (('Device' -in $selected -and -not $device) -or ('Recall' -in $selected -and $selected.Count -ne 1)) {
        throw (Get-Text 'Device и Recall запускаются только отдельными группами.' 'Run Device and Recall separately, without other groups.')
    }
    if ($AllowRecallSnapshotDeletion -and 'Recall' -notin $selected) { throw '-AllowRecallSnapshotDeletion requires -Groups Recall' }
    if ('Recall' -in $selected) {
        Write-Warning (Get-Text 'Политика Recall безвозвратно удаляет существующие снимки. Откат вернёт только настройку.' 'The Recall policy permanently deletes existing snapshots. Undo only restores the policy.')
        if ($Mode -eq 'Apply' -and -not $WhatIfPreference -and -not $AllowRecallSnapshotDeletion) {
            throw (Get-Text 'Для удаления снимков требуется -AllowRecallSnapshotDeletion.' 'Snapshot deletion requires -AllowRecallSnapshotDeletion.')
        }
    }
    $context = Get-SetupContext
    if ($device) {
        $context = $context.PSObject.Copy()
        $context.Folder = Get-DeviceSetupFolder
        Write-Host (Get-Text 'Device — политики всего компьютера. Для отката — -Mode Undo -Groups Device.' 'Device affects all users. Undo with -Mode Undo -Groups Device.')
        if ($Mode -in 'Apply','Undo' -and -not $WhatIfPreference -and -not (Test-SetupAdmin)) {
            throw (Get-Text 'Для Device нужен PowerShell от имени администратора.' 'Device requires an elevated PowerShell session.')
        }
    } else {
        Write-Host (Get-Text "Windows 11 $($context.Edition), сборка $($context.Build). Только текущий пользователь." "Windows 11 $($context.Edition), build $($context.Build). Current user only.")
    }
    $items = @($items | Where-Object { $_.Machine -eq $device })
    $catalog = @{}
    foreach ($item in $items) { $catalog.Add($item.Id, $item) }
    if ($Mode -ne 'Undo') {
        $preferences = @($items | Where-Object { $_.Group -in $selected })
        $changes = @(Get-SetupPlan $preferences $context)
        Write-Host (Get-Text "Параметров реестра к изменению — $($changes.Count)." "Planned registry changes — $($changes.Count).")
        $appPlan = @(Get-AppPlan @($apps | Where-Object { $_.Group -in $selected }) $context)
        if ($appPlan.Count) {
            Write-Warning (Get-Text 'Store — удаление может стереть данные приложений. Undo возвращает только приложения. Сохраните проекты и игровой прогресс отдельно.' 'Store removal may erase app data. Undo restores apps only. Back up projects and game progress first.')
            if ('GamingServices' -in $appPlan.App.Group) {
                Write-Warning (Get-Text 'Удаление Gaming Services может нарушить запуск игр из Xbox, Game Pass и Store. Windows управляет общими службами.' 'Removing Gaming Services can break Xbox, Game Pass and Store games. Windows manages the shared services.')
            }
        }
        $removeClient = 'OneDrive' -in $selected -and (Get-OneDrivePlan $context)
        if ($removeClient) {
            Write-Host (Get-Text '[OneDrive] Будет удалён клиент текущего пользователя. Откат переустановит клиент без восстановления настроек.' '[OneDrive] Will remove the current user client. Undo reinstalls the app without restoring its settings.')
        }
        if ($Mode -eq 'Preview') {
            Write-Host (Get-Text 'Предпросмотр. Все группы доступны через -Mode List. Для записи используйте -Mode Apply с теми же группами.' 'Preview only. Use -Mode List to see all groups. To apply these changes, use -Mode Apply with the same groups.')
            return
        }
        if (-not $changes.Count -and -not $removeClient -and -not $appPlan.Count) { return }
        $action = Get-Text 'Применить настройки и сохранить копию' 'Apply settings and save a backup'
        if ($appPlan.Count) { $action += Get-Text " и удалить приложений Store — $($appPlan.Count)" " and uninstall $($appPlan.Count) Store apps" }
        if ($removeClient) { $action += Get-Text ' и удалить OneDrive' ' and uninstall OneDrive' }
        if (-not $PSCmdlet.ShouldProcess('Windows', $action)) { return }
        [void][IO.Directory]::CreateDirectory($context.Folder)
    } else {
        if (-not [IO.Directory]::Exists($context.Folder)) {
            Write-Host (Get-Text "Каталог резервных копий не найден или недоступен — $($context.Folder)" "Backup folder missing or inaccessible — $($context.Folder)")
            return
        }
        if ($WhatIfPreference) {
            $journals = @(Read-SetupJournals $context $catalog)
            Restore-SetupBatches $context $journals $catalog $device -Preview
            return
        }
        if (-not $PSCmdlet.ShouldProcess('Windows', (Get-Text 'Откатить выбранный набор и при необходимости переустановить приложения' 'Undo this scope and reinstall removed apps where needed'))) { return }
    }

    # Serialize writers even across separate PowerShell sessions.
    $lock = [IO.File]::Open([IO.Path]::Combine($context.Folder, 'writer.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
    try {
        $journals = @(Read-SetupJournals $context $catalog)
        if ($Mode -eq 'Apply') {
            foreach ($journal in $journals) {
                if ($journal.Interrupted) { throw (Get-Text 'Есть прерванная настройка. Сначала выполните -Mode Undo.' 'A previous run was interrupted. Run -Mode Undo first.') }
                foreach ($entry in $journal.Changes) {
                    if ($changes.Count -and $entry.Id -in $changes.Id) {
                        throw (Get-Text "$($entry.Id) уже есть в копии. Сначала проверьте -Mode Undo -WhatIf и выполните откат." "$($entry.Id) already has an active backup. Review -Mode Undo -WhatIf, then run -Mode Undo.")
                    }
                }
            }
            $writable = @(foreach ($change in $changes) {
                if (Test-PreferenceAccess $catalog[$change.Id]) { $change }
                else { Write-Warning (Get-Text "Нет права записи $($change.Id) ($($catalog[$change.Id].Label)). Пропускаю без изменения прав доступа." "Skipping $($change.Id) ($($catalog[$change.Id].Label)) because write access was denied. Permissions will stay unchanged.") }
            })
            if ($changes.Count -and -not $writable.Count) { throw (Get-Text 'Нет доступных для записи настроек.' 'No writable settings available.') }
            $regular = @($writable | Where-Object { $_.Id -ne 'WidgetButton' })
            if ($regular.Count) { Set-SetupChanges $regular $catalog $context }
            # Recent builds can protect TaskbarDa even if its parent is writable.
            $widget = @($writable | Where-Object { $_.Id -eq 'WidgetButton' })
            if ($widget.Count) {
                try { Set-SetupChanges $widget $catalog $context }
                catch {
                    if (-not (Test-AccessError $_.Exception)) { throw }
                    Write-Warning (Get-Text 'Windows запрещает менять TaskbarDa. Скройте виджеты в параметрах панели задач.' 'Windows protects TaskbarDa. Hide Widgets in Taskbar settings.')
                }
            }
            $appError = $null
            if ($appPlan.Count) {
                try { Remove-SetupApps $appPlan $context }
                catch { $appError = $_; Write-Warning "$_"; }
            }
            if ($removeClient) {
                try { Remove-SetupOneDrive $context }
                catch { throw (Get-Text "Ошибка OneDrive. Проверьте -Mode Undo -WhatIf. Ранее применённые настройки остаются в силе. $_" "OneDrive error. Review -Mode Undo -WhatIf. Earlier preferences remain applied. $_") }
            }
            if ($appError) { throw (Get-Text "Ошибка Store. Проверьте -Mode Undo -WhatIf. $appError" "Store error. Review -Mode Undo -WhatIf. $appError") }
        } else {
            Restore-SetupBatches $context $journals $catalog $device
            Write-Host (Get-Text "Откат завершён. Архив копий — $($context.Folder)" "Undo complete. Archived backups — $($context.Folder)")
        }
        Write-Host (Get-Text 'Выйдите из учётной записи и войдите снова. Проверьте результат в интерфейсе Windows.' 'Sign out and sign back in, then check the results in Windows.')
    } finally { $lock.Dispose() }
}

# Dot sourcing loads functions for isolated tests without invoking the entry point.
if ($MyInvocation.InvocationName -ne '.') {
    $ErrorActionPreference = 'Stop'
    Invoke-WindowsSetup @PSBoundParameters
}
