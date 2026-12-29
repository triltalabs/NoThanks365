#requires -Version 5.1
<#
.SYNOPSIS
    Preview, apply or undo Windows 11 preferences and remove selected unused apps.
.EXAMPLE
    .\WindowsSetup.ps1 -Mode Preview -Groups Default,Work
.EXAMPLE
    .\WindowsSetup.ps1 -Groups Explorer,News -Items Gallery,9WZDNCRFHVFW -PassThru
.EXAMPLE
    .\WindowsSetup.ps1 -Mode Apply
.EXAMPLE
    .\WindowsSetup.ps1 -Mode Undo -WhatIf
.EXAMPLE
    .\WindowsSetup.ps1 -Mode Undo -SettingsOnly -WhatIf
.EXAMPLE
    .\WindowsSetup.ps1 -Mode History
.EXAMPLE
    .\WindowsSetup.ps1 -Mode Undo -Items Gallery -WhatIf
#>
[CmdletBinding(SupportsShouldProcess, PositionalBinding = $false)]
param(
    [ValidateSet('Preview', 'List', 'Apply', 'Undo', 'History')]
    [string] $Mode = 'Preview',
    [string[]] $Groups,
    [string[]] $Items,
    [switch] $PassThru,
    [string[]] $ExpectedPlan,
    [string] $ExpectedState,
    [switch] $SettingsOnly,
    [switch] $NonInteractive,
    [switch] $AllowRecallSnapshotDeletion,
    [ValidateSet('en', 'ru')]
    [string] $Language = $(if ($PSUICulture -match '^ru(-|$)' -or $PSCulture -match '^ru(-|$)') { 'ru' } else { 'en' })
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

function Get-SetupPlan($items, $context, [switch]$CheckAccess) {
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
        } elseif ($CheckAccess -and -not (Test-PreferenceAccess $item)) {
            Write-Warning (Get-Text "Нет права записи $($item.Id) ($($item.Label)). Пропускаю." "Skipping $($item.Id) ($($item.Label)) because write access was denied.")
        } else {
            $from = if ($null -eq $before) { (Get-Text 'нет' 'absent') } else { $before }
            Write-Host "[$from -> $($item.Value)] $($item.Label)"
            [pscustomobject]@{ Id = $item.Id; Before = $before; After = $item.Value }
        }
    }
}

# Publish an immutable journal before the first write. A power loss can leave
# a .tmp file, which was never used to authorize changes.
function Write-SetupRecord($path, $record, $archive = $null) {
    $temp = [IO.Path]::Combine([IO.Path]::GetDirectoryName($path), [guid]::NewGuid().ToString('N') + '.tmp')
    $bytes = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $record -Depth 5))
    $stream = [IO.File]::Open($temp, 'CreateNew', 'Write', 'None')
    try { $stream.Write($bytes, 0, $bytes.Length); $stream.Flush($true) }
    finally { $stream.Dispose() }
    if ($archive) { [IO.File]::Replace($temp, $path, $archive) }
    else { [IO.File]::Move($temp, $path) }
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
        if (($record.Version -isnot [int] -and $record.Version -isnot [long]) -or $record.Version -notin 1,2 -or
            $record.Owner -isnot [string] -or $record.Owner -cne $context.Owner -or
            $record.Changes -isnot [array] -or $record.Changes.Count -eq 0 -or
            [IO.Path]::GetFileName($path) -notmatch '^active-[0-9a-f]{32}-(\d{1,3})\.json$') {
            throw (Get-Text "Несовместимая резервная копия или другой профиль Windows. Файл $path" "Incompatible backup or different Windows profile. Check $path")
        }
        $attemptedCount = [int]$Matches[1]
        # V1 keeps the original plan. V2 contains only pending entries inside
        # the attempted prefix. The original boundary in the filename stays put.
        if ($record.Version -eq 2) {
            if ($record.Interrupted -isnot [bool] -or $record.Changes.Count -ge $attemptedCount -or $attemptedCount -gt $catalog.Count) {
                throw (Get-Text "Некорректный остаток журнала $path" "Invalid partial journal at $path")
            }
            $interrupted = $record.Interrupted
            $attemptedCount = $record.Changes.Count
        } else {
            if ($attemptedCount -gt $record.Changes.Count) { throw (Get-Text "Неполная резервная копия $path" "Incomplete backup at $path") }
            $interrupted = $attemptedCount -lt $record.Changes.Count
        }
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
        [pscustomobject]@{ Path = $path; Changes = $attempted; Interrupted = $interrupted }
    }
}

function Assert-UndoAction($approved, $id) {
    # A previous step may take minutes. A record reviewed as archive-only
    # must never turn into a new write or installation during that interval.
    if ($approved -and $id -notin $approved) {
        throw (Get-Text "Состояние $id изменилось. Повторите проверку отката." "The state of $id changed. Review Undo again.")
    }
}

function Restore-SetupChanges($changes, $catalog, [switch]$Preview, [string[]]$Approved) {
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
            if ($Preview) { $item.Id; continue }
            Assert-UndoAction $Approved $item.Id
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

function Complete-UndoJournal($context, $journal) {
    if (-not $journal.Remaining.Count) { Close-SetupJournal $journal.Path; return }
    # Atomically publish the pending entries and keep an archive of the full
    # prior journal. An older client rejects v2 before attempting any writes.
    $boundary = [IO.Path]::GetFileName($journal.Path).Split('-')[-1]
    $archive = [IO.Path]::Combine($context.Folder, "closed-$([guid]::NewGuid().ToString('N'))-$boundary")
    Write-SetupRecord $journal.Path ([ordered]@{
        Version = 2; Owner = $context.Owner; CreatedUtc = [datetime]::UtcNow.ToString('o')
        Interrupted = $journal.Interrupted; Changes = $journal.Remaining
    }) $archive
}

function Set-SetupChanges($changes, $catalog, $context, [switch]$NonInteractive) {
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
    $undo = if ($NonInteractive) { Get-Text 'кнопку «Откат»' 'the Undo button' }
        elseif ($catalog[$changes[0].Id].Machine) { '-Mode Undo -Groups Device' }
        else { '-Mode Undo' }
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
    $process = Start-Process -FilePath $setup -ArgumentList $argument -WorkingDirectory ([IO.Path]::GetDirectoryName($setup)) -WindowStyle Hidden -PassThru -ErrorAction Stop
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
    Write-Host (Get-Text 'Клиент OneDrive удалён. Для переустановки используйте «Откат».' 'OneDrive client removed. Use Undo to reinstall it.')
}

function Restore-SetupOneDrive($context, [switch]$Preview, [string[]]$Approved) {
    $path = Get-OneDriveRecord $context
    if (-not $path) { return }
    if (Test-OneDriveSetupBusy) { throw (Get-Text 'Дождитесь завершения OneDriveSetup и повторите откат.' 'Wait for OneDriveSetup to finish and retry Undo.') }
    $state = Get-OneDriveInstallation
    if ($state -eq 'Absent') {
        Write-Host (Get-Text '[OneDrive] Переустановить клиент для текущего пользователя. Вход и синхронизация не восстанавливаются.' '[OneDrive] Reinstall the current user client. Sign-in and sync settings are not restored.')
        if ($Preview) { return 'OneDrive' }
        Assert-UndoAction $Approved 'OneDrive'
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

function Register-UserApp($app) {
    Add-AppxPackage -RegisterByFamilyName -MainPackage $app.Family -ErrorAction Stop
}

function Invoke-SetupWinGet($client, [string[]]$arguments) {
    if ('--disable-interactivity' -in $arguments) {
        # A GUI runspace has no console for agreement prompts. Never accept terms for the user.
        $process = Start-Process -FilePath $client -ArgumentList $arguments -WindowStyle Hidden -PassThru -ErrorAction Stop
        try {
            if (-not $process.WaitForExit(300000)) {
                throw (Get-Text 'WinGet ещё работает. Дождитесь завершения и повторите откат.' 'WinGet is still running. Wait for it to finish and retry Undo.')
            }
            if ($process.ExitCode -ne 0) { throw "WinGet ($($process.ExitCode))" }
        } finally { $process.Dispose() }
    } else {
        & $client @arguments
        if ($LASTEXITCODE -ne 0) { throw "WinGet ($LASTEXITCODE)" }
    }
}

function Install-UserApp($app, [switch]$NonInteractive) {
    # Reuse an existing staged family before contacting the Store.
    try {
        Register-UserApp $app
    } catch { Write-Verbose "$($app.Label) — $_" }
    if (Get-VerifiedApp $app) { return }
    $client = Get-SetupWinGet
    if (-not $client -or (Test-SetupAdmin)) {
        throw (Get-Text 'Запустите откат с WinGet без повышения прав.' 'Run Undo with WinGet in a non-elevated shell.')
    }
    $arguments = @('install','--exact','--id',$app.Product,'--source','msstore','--scope','user','--no-upgrade')
    if ($NonInteractive) { $arguments += '--disable-interactivity' }
    Invoke-SetupWinGet $client $arguments
}

function Restore-SetupApps($context, $paths, [switch]$Preview, [switch]$NonInteractive, [string[]]$Approved) {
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
                if ($Preview) { $app.Product; continue }
                Assert-UndoAction $Approved $app.Product
                Install-UserApp $app -NonInteractive:$NonInteractive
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

function Restore-SetupBatches($context, $scope, $catalog, [switch]$Preview, [switch]$NonInteractive, [string[]]$Approved) {
    $failure = $null
    foreach ($journal in $scope.Journals) {
        try {
            Restore-SetupChanges $journal.Changes $catalog -Preview:$Preview -Approved $Approved
            if (-not $Preview) { Complete-UndoJournal $context $journal }
        } catch { $failure = $_; Write-Warning "$_" }
    }
    if ($scope.Store.Count) {
        try { Restore-SetupApps $context $scope.Store -Preview:$Preview -NonInteractive:$NonInteractive -Approved $Approved }
        catch { $failure = $_; Write-Warning "$_" }
    }
    if ($scope.OneDrive.Count) { Restore-SetupOneDrive $context -Preview:$Preview -Approved $Approved }
    if ($failure) { throw $failure }
}

# History describes pending records, not live system state. For software, the
# filename identifies a candidate. Validate its contents only for the chosen Undo.
function Get-UndoScope($context, $catalog, $registryOnly, $ids) {
    $keys = @()
    $journals = @()
    $storePaths = @()
    $drivePaths = @()
    if (-not $ids -or 'ArchiveEmpty' -in $ids -or @($ids | Where-Object { $catalog.ContainsKey($_) }).Count) {
        foreach ($journal in Read-SetupJournals $context $catalog) {
            $chosen = @($journal.Changes | Where-Object { -not $ids -or $_.Id -in $ids })
            if (-not $journal.Changes.Count) {
                if ($ids -and 'ArchiveEmpty' -notin $ids) { continue }
                $keys += 'ArchiveEmpty'
            } elseif (-not $chosen.Count) { continue }
            else { $keys += $chosen.Id }
            $journals += [pscustomobject]@{
                Path = $journal.Path; Changes = $chosen; Interrupted = $journal.Interrupted
                Remaining = @($journal.Changes | Where-Object { $ids -and $_.Id -notin $ids })
            }
        }
    }
    if (-not $registryOnly) {
        $products = (Get-SetupApps).Product
        if (-not $ids -or @($ids | Where-Object { $_ -in $products }).Count) {
            foreach ($path in [IO.Directory]::GetFiles($context.Folder, 'store-*.json')) {
                $product = [IO.Path]::GetFileNameWithoutExtension($path).Substring(6).ToUpperInvariant()
                if ($ids -and $product -notin $ids) { continue }
                if ($product -in $products) { $keys += $product }
                $storePaths += $path
            }
        }
        if (-not $ids -or 'OneDrive' -in $ids) {
            $drivePaths = @([IO.Directory]::GetFiles($context.Folder, 'onedrive-*.json'))
            if ($drivePaths.Count) { $keys += 'OneDrive' }
        }
    }
    foreach ($id in $ids) {
        if ($id -notin $keys) {
            throw (Get-Text "Нет активной записи для -Items «$id». Обновите список отката." "No active record for -Items '$id'. Refresh the recovery list.")
        }
    }
    $keys = @($keys | Sort-Object -Unique)
    [pscustomobject]@{
        Journals = $journals; Store = $storePaths; OneDrive = $drivePaths; Keys = $keys
        Selection = "RegistryOnly=$registryOnly;Filtered=$([bool]$ids);Items=$($keys -join ',')"
    }
}

# Bind confirmation to the exact selection, including records that only need
# archiving, and to the complete contents of every file that will be updated.
function Get-UndoJournalToken($scope) {
    $files = @(
        foreach ($journal in $scope.Journals) { $journal.Path }
        $scope.Store
        $scope.OneDrive
    )
    if (-not $files.Count) { return }
    $hash = [Security.Cryptography.SHA256]::Create()
    try {
        $entries = foreach ($path in ($files | Sort-Object)) {
            $digest = $hash.ComputeHash([IO.File]::ReadAllBytes($path))
            [IO.Path]::GetFileName($path) + '=' + [Convert]::ToBase64String($digest)
        }
        $bytes = [Text.Encoding]::UTF8.GetBytes("$($scope.Selection)`n" + ($entries -join "`n"))
        return 'Journal:' + [Convert]::ToBase64String($hash.ComputeHash($bytes))
    } finally { $hash.Dispose() }
}

function Get-UndoPlan($context, $catalog, $scope) {
    $token = Get-UndoJournalToken $scope
    $actions = @(Restore-SetupBatches $context $scope $catalog -Preview)
    if ($token -cne (Get-UndoJournalToken $scope)) {
        throw (Get-Text 'Журналы изменились. Повторите просмотр отката.' 'Journals changed. Preview Undo again.')
    }
    if ($token) {
        if (-not $actions.Count) {
            Write-Host (Get-Text '[Откат] Только архивировать активные журналы.' '[Undo] Archive active journals only.')
        }
        $actions | Sort-Object
        $token
    }
}

function Assert-SetupBatches($journals, $changes) {
    foreach ($journal in $journals) {
        if ($journal.Interrupted) { throw (Get-Text 'Есть прерванная настройка. Сначала выполните -Mode Undo.' 'A previous run was interrupted. Run -Mode Undo first.') }
        foreach ($entry in $journal.Changes) {
            if ($changes.Count -and $entry.Id -in $changes.Id) {
                throw (Get-Text "$($entry.Id) уже есть в копии. Сначала проверьте -Mode Undo -WhatIf и выполните откат." "$($entry.Id) already has an active backup. Review -Mode Undo -WhatIf, then run -Mode Undo.")
            }
        }
    }
}

# Only effective actions enter the fingerprint, in stable catalog order.
# A package full name includes its version. Missing DWORDs differ from zero.
function Get-ApplyPlanState($context, $changes, $appPlan, $removeClient) {
    $entries = @(
        "Profile:$($context.Owner)"
        foreach ($change in $changes) {
            $before = if ($null -eq $change.Before) { 'absent' } else { $change.Before }
            "Registry:$($change.Id):$before->$($change.After)"
        }
        foreach ($step in $appPlan) { "Store:$($step.App.Product):$($step.FullName)" }
        if ($removeClient) { 'OneDrive' }
    )
    $hash = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes(($entries -join "`n"))
        return [Convert]::ToBase64String($hash.ComputeHash($bytes))
    } finally { $hash.Dispose() }
}

function Invoke-WindowsSetup {
    [CmdletBinding(SupportsShouldProcess, PositionalBinding = $false)]
    param(
        [ValidateSet('Preview', 'List', 'Apply', 'Undo', 'History')]
        [string] $Mode = 'Preview',
        [string[]] $Groups,
        [string[]] $Items,
        [switch] $PassThru,
        [string[]] $ExpectedPlan,
        [string] $ExpectedState,
        [switch] $SettingsOnly,
        [switch] $NonInteractive,
        [switch] $AllowRecallSnapshotDeletion,
        [ValidateSet('en', 'ru')]
        [string] $Language = $(if ($PSUICulture -match '^ru(-|$)' -or $PSCulture -match '^ru(-|$)') { 'ru' } else { 'en' })
    )
    Set-StrictMode -Version 3.0
    $ErrorActionPreference = 'Stop'
    $filterItems = $PSBoundParameters.ContainsKey('Items')
    $checkUndo = $PSBoundParameters.ContainsKey('ExpectedPlan')
    $checkApply = $PSBoundParameters.ContainsKey('ExpectedState')
    $recovery = $Mode -in 'Undo','History'
    if ($SettingsOnly -and (-not $recovery -or $PSBoundParameters.ContainsKey('Groups'))) {
        throw (Get-Text '-SettingsOnly доступен только для Undo или History без -Groups.' 'Use -SettingsOnly only with Undo or History without -Groups.')
    }
    if ($checkApply -and ($Mode -ne 'Apply' -or -not $filterItems -or [string]::IsNullOrWhiteSpace($ExpectedState))) {
        throw (Get-Text 'Передайте непустой -ExpectedState только для Apply с -Groups и -Items.' 'Use a non-empty -ExpectedState only with Apply, -Groups and -Items.')
    }
    if ($filterItems -and $Mode -ne 'Undo' -and (-not $PSBoundParameters.ContainsKey('Groups') -or $Mode -notin 'Preview','Apply')) {
        throw (Get-Text '-Items доступен для Undo либо для Preview и Apply с -Groups.' 'Use -Items for Undo or with explicit -Groups for Preview and Apply.')
    }
    if ($PassThru -and $Mode -notin 'Preview','History' -and -not ($Mode -eq 'Undo' -and $WhatIfPreference)) {
        throw (Get-Text '-PassThru доступен только для Preview, History и Undo -WhatIf.' 'Use -PassThru only with Preview, History or Undo -WhatIf.')
    }
    if ($checkUndo -and ($Mode -ne 'Undo' -or $WhatIfPreference -or -not $ExpectedPlan)) {
        throw (Get-Text 'Передайте непустой -ExpectedPlan только для выполнения Undo.' 'Only an actual Undo accepts a non-empty -ExpectedPlan.')
    }
    $allPreferences = @(Get-SetupCatalog)
    $apps = @(Get-SetupApps)
    $defaults = 'Start','Explorer','Offers','Privacy','Bing','Widgets','Apps','OneDrive'
    $appGroups = @($apps.Group | Select-Object -Unique)
    $device = $null -ne $Groups -and $Groups.Count -eq 1 -and $Groups[0] -eq 'Device'
    $registryOnly = $device -or $SettingsOnly
    if ($PSBoundParameters.ContainsKey('Groups') -and ($Mode -eq 'List' -or ($recovery -and -not $device))) {
        throw (Get-Text 'Для Undo и History можно указать только -Groups Device или опустить -Groups.' 'Undo and History accept only -Groups Device or no groups. List accepts no groups.')
    }
    if ($Mode -eq 'List') {
        Write-Host "Default = $($defaults -join ',')"
        Write-Host "Apps = $($appGroups -join ',')"
        Write-Host (Get-Text 'Отдельно — Login, Work, QuietSync. Device и Recall запускаются отдельно.' 'Optional groups include Login, Work and QuietSync. Run Device and Recall separately.')
        foreach ($item in $allPreferences) { Write-Host "[$($item.Group)] $($item.Label)" }
        foreach ($app in $apps) { Write-Host (Get-Text "[$($app.Group)] Удалить $($app.Label) при успешной проверке" "[$($app.Group)] Uninstall $($app.Label) if checks pass") }
        Write-Host (Get-Text '[OneDrive] Удалить ненастроенный клиент текущего пользователя при успешной проверке.' '[OneDrive] Remove an unused per-user client if safety checks pass.')
        return
    }
    if (-not $PSBoundParameters.ContainsKey('Groups')) { $Groups = @('Default') }
    $selected = @(foreach ($group in ($Groups -split ',')) {
        $name = $group.Trim()
        if ($name -eq 'Default') { $defaults }
        elseif ($name -in $allPreferences.Group -or $name -in $appGroups -or $name -in 'OneDrive','Apps') { $name }
        else { throw (Get-Text "Неизвестная группа «$name». Посмотрите -Mode List." "Unknown group «$name». Use -Mode List to see available groups.") }
    })
    if (-not $selected) { throw (Get-Text 'Не выбраны группы настроек.' 'No groups selected.') }
    if ('Apps' -in $selected) { $selected += $appGroups }
    if (('Device' -in $selected -and -not $device) -or ('Recall' -in $selected -and $selected.Count -ne 1)) {
        throw (Get-Text 'Device и Recall запускаются только отдельными группами.' 'Run Device and Recall separately, without other groups.')
    }
    # An item can only narrow an explicit group. Never infer additional groups
    # or substitute defaults for an empty selection from the UI.
    $preferences = @($allPreferences | Where-Object { $_.Group -in $selected })
    $selectedApps = @($apps | Where-Object { $_.Group -in $selected })
    $includeOneDrive = 'OneDrive' -in $selected
    $undoIDs = $null
    if ($filterItems) {
        $allowed = @(
            if ($recovery) {
                foreach ($item in $allPreferences) { if ($item.Machine -eq $device) { $item.Id } }
                'ArchiveEmpty'
                if (-not $registryOnly) { $apps.Product; 'OneDrive' }
            } else {
                foreach ($item in $preferences) { $item.Id }
                foreach ($app in $selectedApps) { $app.Product }
                if ($includeOneDrive) { 'OneDrive' }
            }
        )
        if (-not $Items) { throw (Get-Text 'Пустой список -Items.' 'Empty -Items selection.') }
        $ids = @(foreach ($part in ($Items -split ',')) {
            $id = $part.Trim()
            if (-not $id -or $id -notin $allowed) {
                throw (Get-Text "Недопустимый -Items «$id» для выбранных групп." "Invalid -Items value '$id' for the selected groups.")
            }
            $id
        })
        if ($recovery) { $undoIDs = $ids }
        else {
            $preferences = @($preferences | Where-Object { $_.Id -in $ids })
            $selectedApps = @($selectedApps | Where-Object { $_.Product -in $ids })
            $includeOneDrive = $includeOneDrive -and 'OneDrive' -in $ids
        }
    }
    if ($AllowRecallSnapshotDeletion -and 'Recall' -notin $selected) { throw '-AllowRecallSnapshotDeletion requires -Groups Recall' }
    if ('Recall' -in $selected) {
        if (-not ($checkApply -and $NonInteractive)) {
            Write-Warning (Get-Text 'Политика Recall безвозвратно удаляет существующие снимки. Откат вернёт только настройку.' 'The Recall policy permanently deletes existing snapshots. Undo only restores the policy.')
        }
        if ($Mode -eq 'Apply' -and -not $WhatIfPreference -and -not $AllowRecallSnapshotDeletion) {
            throw (Get-Text 'Для удаления снимков требуется -AllowRecallSnapshotDeletion.' 'Snapshot deletion requires -AllowRecallSnapshotDeletion.')
        }
    }
    $context = Get-SetupContext
    if ($device) {
        $context = $context.PSObject.Copy()
        $context.Folder = Get-DeviceSetupFolder
        if ($Mode -ne 'History' -and $NonInteractive) {
            Write-Host (Get-Text 'Политики компьютера затрагивают всех пользователей.' 'Device policies affect all users.')
        } elseif ($Mode -ne 'History') {
            Write-Host (Get-Text 'Device — политики всего компьютера. Для отката — -Mode Undo -Groups Device.' 'Device affects all users. Undo with -Mode Undo -Groups Device.')
        }
        if ($Mode -in 'Apply','Undo' -and -not $WhatIfPreference -and -not (Test-SetupAdmin)) {
            throw (Get-Text 'Для Device нужен PowerShell от имени администратора.' 'Device requires an elevated PowerShell session.')
        }
    } elseif ($Mode -ne 'History') {
        Write-Host (Get-Text "Windows 11 $($context.Edition), сборка $($context.Build). Только текущий пользователь." "Windows 11 $($context.Edition), build $($context.Build). Current user only.")
    }
    $catalog = @{}
    foreach ($item in $allPreferences) {
        if ($item.Machine -eq $device) { $catalog.Add($item.Id, $item) }
    }
    if (-not $recovery) {
        $changes = @(Get-SetupPlan $preferences $context -CheckAccess:($PassThru -or $checkApply))
        Write-Host (Get-Text "Параметров реестра к изменению — $($changes.Count)." "Planned registry changes — $($changes.Count).")
        $appPlan = @(Get-AppPlan $selectedApps $context)
        # A reviewed UI request already displayed these warnings before consent.
        if ($appPlan.Count -and -not ($checkApply -and $NonInteractive)) {
            Write-Warning (Get-Text 'Удаление приложений из Store может стереть их данные. Откат возвращает только приложения. Сохраните проекты и игровой прогресс отдельно.' 'Removing Store apps may erase their data. Undo restores apps only. Back up projects and game progress first.')
            if ('GamingServices' -in $appPlan.App.Group) {
                Write-Warning (Get-Text 'Удаление Gaming Services может нарушить запуск игр из Xbox, Game Pass и Store. Windows управляет общими службами.' 'Removing Gaming Services can break Xbox, Game Pass and Store games. Windows manages the shared services.')
            }
        }
        $removeClient = $includeOneDrive -and (Get-OneDrivePlan $context)
        if ($removeClient) {
            Write-Host (Get-Text '[OneDrive] Будет удалён клиент текущего пользователя. Откат переустановит клиент без восстановления настроек.' '[OneDrive] Will remove the current user client. Undo reinstalls the app without restoring its settings.')
        }
        if ($Mode -eq 'Preview') {
            if ($PassThru) {
                Assert-SetupBatches @(Read-SetupJournals $context $catalog) $changes
                [pscustomobject]@{
                    PlanItems = [string[]]@(
                        foreach ($change in $changes) { $change.Id }
                        foreach ($step in $appPlan) { $step.App.Product }
                        if ($removeClient) { 'OneDrive' }
                    )
                    PlanState = Get-ApplyPlanState $context $changes $appPlan $removeClient
                }
            }
            if (-not $PassThru) {
                Write-Host (Get-Text 'Предпросмотр. Все группы доступны через -Mode List. Для записи используйте -Mode Apply с теми же группами.' 'Preview only. Use -Mode List to see all groups. To apply these changes, use -Mode Apply with the same groups.')
            }
            return
        }
        if ($checkApply) {
            $stale = Get-Text 'Состояние изменилось. Повторите проверку перед применением.' 'The system state changed. Preview the changes again before applying.'
            if ($ExpectedState -cne (Get-ApplyPlanState $context $changes $appPlan $removeClient)) { throw $stale }
        }
        if (-not $changes.Count -and -not $removeClient -and -not $appPlan.Count) { return }
        $action = Get-Text 'Применить настройки и сохранить копию' 'Apply settings and save a backup'
        if ($appPlan.Count) { $action += Get-Text " и удалить приложений Store — $($appPlan.Count)" " and uninstall $($appPlan.Count) Store apps" }
        if ($removeClient) { $action += Get-Text ' и удалить OneDrive' ' and uninstall OneDrive' }
        if (-not $PSCmdlet.ShouldProcess('Windows', $action)) { return }
        [void][IO.Directory]::CreateDirectory($context.Folder)
    } else {
        $stale = Get-Text 'План отката изменился. Повторите Undo -WhatIf.' 'The recovery plan changed. Repeat Undo -WhatIf.'
        if (-not [IO.Directory]::Exists($context.Folder)) {
            if ($checkUndo) { throw $stale }
            if ($filterItems) { throw (Get-Text 'Нет активных журналов для -Items.' 'No active journals for -Items.') }
            if (-not ($PassThru -and $Mode -eq 'History')) {
                Write-Host (Get-Text "Каталог резервных копий не найден или недоступен — $($context.Folder)" "Backup folder missing or inaccessible — $($context.Folder)")
            }
            if ($PassThru) { [pscustomobject]@{ PlanItems = [string[]]@() } }
            return
        }
        if ($Mode -eq 'History') {
            $scope = Get-UndoScope $context $catalog $registryOnly $null
            if ($PassThru) { [pscustomobject]@{ PlanItems = [string[]]$scope.Keys } }
            else { $scope.Keys }
            return
        }
        if ($WhatIfPreference) {
            $scope = Get-UndoScope $context $catalog $registryOnly $undoIDs
            $undoPlan = @(Get-UndoPlan $context $catalog $scope)
            if ($PassThru) { [pscustomobject]@{ PlanItems = [string[]]$undoPlan } }
            return
        }
        $action = if ($filterItems) {
            Get-Text "Откатить выбранное ($($undoIDs -join ', '))" "Undo selected items ($($undoIDs -join ', '))"
        } elseif ($registryOnly) {
            Get-Text 'Откатить только настройки реестра' 'Restore registry settings only'
        } else {
            Get-Text 'Откатить выбранный набор и при необходимости переустановить приложения' 'Undo this scope and reinstall removed apps where needed'
        }
        if (-not $PSCmdlet.ShouldProcess('Windows', $action)) { return }
    }

    # Serialize writers even across separate PowerShell sessions.
    $lock = [IO.File]::Open([IO.Path]::Combine($context.Folder, 'writer.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
    try {
        if ($recovery) { $scope = Get-UndoScope $context $catalog $registryOnly $undoIDs }
        if ($checkUndo) {
            $currentPlan = @(Get-UndoPlan $context $catalog $scope 6>$null)
            if ($ExpectedPlan.Count -ne $currentPlan.Count) { throw $stale }
            for ($i = 0; $i -lt $currentPlan.Count; $i++) {
                if ($ExpectedPlan[$i] -cne $currentPlan[$i]) { throw $stale }
            }
        }
        if ($Mode -eq 'Apply') {
            $journals = @(Read-SetupJournals $context $catalog)
            Assert-SetupBatches $journals $changes
            # Confirmation can take time. Recheck the approved batch under the
            # writer lock before the first change, then retain per-write checks.
            if ($checkApply) {
                foreach ($change in $changes) {
                    if ((Read-Preference $catalog[$change.Id]) -ne $change.Before) { throw $stale }
                }
                foreach ($step in $appPlan) {
                    if ((Get-VerifiedApp $step.App) -cne $step.FullName -or (Test-UserAppData $step.App)) { throw $stale }
                }
                if ($removeClient -and -not (Get-OneDrivePlan $context)) { throw $stale }
            }
            $writable = @(foreach ($change in $changes) {
                if (Test-PreferenceAccess $catalog[$change.Id]) { $change }
                else { Write-Warning (Get-Text "Нет права записи $($change.Id) ($($catalog[$change.Id].Label)). Пропускаю без изменения прав доступа." "Skipping $($change.Id) ($($catalog[$change.Id].Label)) because write access was denied. Permissions will stay unchanged.") }
            })
            if ($checkApply -and $changes.Count -ne $writable.Count) { throw $stale }
            if ($changes.Count -and -not $writable.Count) { throw (Get-Text 'Нет доступных для записи настроек.' 'No writable settings available.') }
            $regular = @($writable | Where-Object { $_.Id -ne 'WidgetButton' })
            if ($regular.Count) { Set-SetupChanges $regular $catalog $context -NonInteractive:$NonInteractive }
            # Recent builds can protect TaskbarDa even if its parent is writable.
            $widget = @($writable | Where-Object { $_.Id -eq 'WidgetButton' })
            if ($widget.Count) {
                try { Set-SetupChanges $widget $catalog $context -NonInteractive:$NonInteractive }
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
            Restore-SetupBatches $context $scope $catalog -NonInteractive:$NonInteractive -Approved $ExpectedPlan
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
