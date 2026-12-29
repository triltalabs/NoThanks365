#requires -Version 5.1
<#
.SYNOPSIS
    Checkbox interface for WindowsSetup.ps1. Opening the window only builds the catalog.
#>
[CmdletBinding()]
param(
    [ValidateSet('ru','en')]
    [string] $Language = $(if ($PSUICulture -like 'ru*' -or $PSCulture -like 'ru*') { 'ru' } else { 'en' }),
    [switch] $DeviceOnly,
    [ValidatePattern('^[a-zA-Z,]*$')]
    [string] $DeviceIds = ''
)
$ErrorActionPreference = 'Stop'
$enginePath = Join-Path $PSScriptRoot 'WindowsSetup.ps1'
. $enginePath -Language $Language
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

function Get-ViewOptions {
    # One checkbox can represent several switches with the same visible effect.
    $settings = @(Get-SetupCatalog)
    foreach ($item in $settings) {
        $page = switch ($item.Group) {
            { $_ -in 'Login','Work','QuietSync' } { 'Extras' }
            'Recall' { 'Recall' }
            'Device' { 'Device' }
            default { 'Settings' }
        }
        $ids = @($item.Id)
        $label = $item.Label
        $hint = ''
        if ($item.Id -in 'SoftLanding','LockOverlay','Settings353694','Settings353696','Settings353698') { continue }
        switch ($item.Id) {
            'Section' {
                $label = Get-Text 'Скрыть раздел «Рекомендуем»' 'Hide the Recommended section'
                $hint = Get-Text 'Windows 11 Pro и выше, начиная с 22H2.' 'Windows 11 Pro or higher, version 22H2 or later.'
            }
            'WindowsTips' {
                $ids += 'SoftLanding'
                $label = Get-Text 'Убрать советы и обучающие подсказки Windows' 'Turn off Windows tips and tutorials'
            }
            'Settings338393' {
                $ids += 'Settings353694','Settings353696','Settings353698'
                $label = Get-Text 'Скрыть предложения в «Параметрах» Windows' 'Hide suggestions in Windows Settings'
            }
            'LockTips' {
                $ids += 'LockOverlay'
                $label = Get-Text 'Убрать советы и подписи на экране блокировки' 'Hide tips and overlays on the lock screen'
            }
            'WidgetButton' { $hint = Get-Text 'Для отключения всей панели выберите «Весь компьютер».' 'To disable the entire board, go to Device.' }
            'EndTask' {
                $label = Get-Text 'Добавить «Завершить задачу» на панели задач' 'Add End task to the taskbar menu'
                $hint = Get-Text 'Принудительное завершение может привести к потере несохранённой работы.' 'Ending a task can discard unsaved work.'
            }
            'NoSnapshots' { $label = Get-Text 'Запретить сохранение снимков Recall' 'Block saving Recall snapshots' }
        }
        [pscustomobject]@{ Id = $item.Id; Ids = $ids; Group = $item.Group; Page = $page; Section = $item.Group; Label = $label; Hint = $hint }
    }
    foreach ($app in Get-SetupApps) {
        $hint = switch ($app.Name) {
            'Microsoft.GamingApp' { Get-Text 'Приложение Xbox для игр и Game Pass.' 'The Xbox app for games and Game Pass.' }
            'Microsoft.GamingServices' { Get-Text 'Могут перестать запускаться игры из Xbox, Game Pass и Store.' 'Xbox, Game Pass and Store games may stop launching.' }
            'Microsoft.XboxGamingOverlay' { Get-Text 'Отключатся Win+G и запись через Game Bar.' 'Win+G and Game Bar recording will no longer work.' }
            'Clipchamp.Clipchamp' { Get-Text 'Перед удалением сохраните копии проектов.' 'Back up your projects before removing the app.' }
            default { '' }
        }
        $section = if ($app.Group -in 'Xbox','GamingServices') { 'Xbox' } elseif ($app.Group -eq 'Games') { 'Games' } else { 'Software' }
        [pscustomobject]@{ Id = $app.Product; Ids = @($app.Product); Group = $app.Group; Page = 'Apps'; Section = $section; Label = $app.Label; Hint = $hint }
    }
    [pscustomobject]@{
        Id = 'OneDrive'; Ids = @('OneDrive'); Group = 'OneDrive'; Page = 'Apps'; Section = 'Software'
        Label = 'Microsoft OneDrive'; Hint = Get-Text 'Только клиент без признаков использования и синхронизации.' 'Only an unused client with no signs of sync.'
    }
}

function Set-ButtonLook($button, [bool]$active) {
    $button.Background = if ($active) { '#E8F0FF' } else { 'Transparent' }
    $button.Foreground = if ($active) { '#194BC7' } else { '#51627B' }
    $button.BorderBrush = if ($active) { '#AEC8FF' } else { '#D6DEEB' }
}

function Get-ViewScope {
    if ($ui.Page -in 'Device','Recall') { return $ui.Page }
    return 'Profile'
}

function Get-SelectedOptions {
    $scope = Get-ViewScope
    foreach ($row in $ui.Rows) {
        if (-not $ui.Checked[$row.Id]) { continue }
        if ($row.Page -eq $scope -or ($scope -eq 'Profile' -and $row.Page -notin 'Device','Recall')) { $row }
    }
}

function Update-ViewTotals {
    $scope = Get-ViewScope
    $picked = @(Get-SelectedOptions)
    $n = $picked.Count
    $removals = @($picked | Where-Object Page -eq Apps).Count
    foreach ($page in $ui.Counts.Keys) {
        $ui.Counts[$page].Text = [string]@($ui.Rows | Where-Object { $_.Page -eq $page -and $ui.Checked[$_.Id] }).Count
    }
    $profile = @($ui.Rows | Where-Object { $_.Page -notin 'Device','Recall' })
    $safe = @($profile | Where-Object { [bool]$ui.Checked[$_.Id] -ne ($_.Page -eq 'Settings') }).Count -eq 0
    $standard = @($profile | Where-Object { [bool]$ui.Checked[$_.Id] -ne ($_.Page -ne 'Extras') }).Count -eq 0
    Set-ButtonLook $ui.Safe $safe
    Set-ButtonLook $ui.Default $standard
    $ui.Total.Text = Get-Text "Выбрано пунктов — $n" "Selected options — $n"
    $ui.TotalHint.Foreground = '#586981'
    $ui.TotalHint.Text = if ($scope -eq 'Device') {
        Get-Text 'Отдельный план для всех пользователей компьютера.' 'Separate plan for everyone on this computer.'
    } elseif ($scope -eq 'Recall') {
        Get-Text 'Отдельный план для Recall. Другие галочки не учитываются.' 'Separate plan for Recall. Other choices are excluded.'
    } elseif ($removals) {
        $ui.TotalHint.Foreground = '#99470D'
        Get-Text "Приложений к удалению до проверки — $removals. Проверьте список." "Apps marked for removal before checks — $removals. Review the list."
    } else {
        Get-Text 'Приложения останутся. Проверка ничего не меняет.' 'Apps will stay installed. Review makes no changes.'
    }
    $ui.Review.IsEnabled = $n -gt 0
    $ui.Clear.IsEnabled = $n -gt 0
    foreach ($entry in $ui.GroupButtons) {
        $anyOff = @($entry.Tag | Where-Object { -not $ui.Checked[$_] }).Count -gt 0
        $entry.Content = if ($anyOff) { Get-Text 'Выбрать все' 'Select all' } else { Get-Text 'Снять' 'Clear' }
    }
}

function Set-ViewPreset($preset) {
    foreach ($row in $ui.Rows) {
        if ($row.Page -in 'Device','Recall') { continue }
        $ui.Checked[$row.Id] = ($preset -ne 'Clear' -and ($row.Page -eq 'Settings' -or ($preset -eq 'Default' -and $row.Page -eq 'Apps')))
    }
    # A preset affects the whole profile, even when search hid some rows.
    if ($ui.Search.Text) { $ui.Search.Clear() }
    else { Update-OptionList }
}

function New-ViewText($text, $style) {
    $block = [Windows.Controls.TextBlock]::new()
    if ($style) { $block.Style = $ui.Window.FindResource($style) }
    $block.Text = $text
    $block.TextWrapping = 'Wrap'
    return $block
}

function Update-OptionList {
    $ui.Options.Children.Clear()
    $ui.GroupButtons = @()
    $ui.Boxes = @{}
    $query = $ui.Search.Text.Trim()
    $ui.Placeholder.Visibility = if ($query) { 'Collapsed' } else { 'Visible' }
    $ui.ResetSearch.Visibility = if ($query) { 'Visible' } else { 'Collapsed' }
    $visibleRows = @($ui.Rows | Where-Object {
        $_.Page -eq $ui.Page -and (-not $query -or "$($_.Label) $($_.Hint) $($_.Group) $($ui.Headings[$_.Section])".IndexOf($query,[StringComparison]::CurrentCultureIgnoreCase) -ge 0)
    })
    if (-not $visibleRows.Count) {
        $empty = New-ViewText (Get-Text 'На этой странице ничего не найдено. Измените запрос или выберите другой раздел.' 'No matches here. Change your search or try another section.') Description
        $empty.Margin = '0,20,0,0'
        [void]$ui.Options.Children.Add($empty)
    }
    foreach ($section in $ui.Headings.Keys) {
        $entries = @($visibleRows | Where-Object Section -eq $section)
        if (-not $entries.Count) { continue }
        $header = [Windows.Controls.DockPanel]::new()
        $header.Margin = '2,10,0,6'
        if ($entries.Count -gt 1) {
            $all = [Windows.Controls.Button]::new()
            $all.Style = $ui.Window.FindResource('Light')
            $all.FontSize = 12
            $all.Tag = @($entries.Id)
            $all.Padding = '9,4'
            [Windows.Controls.DockPanel]::SetDock($all, 'Right')
            $all.Add_Click({
                param($sender, $eventArgs)
                $set = @($sender.Tag | Where-Object { -not $ui.Checked[$_] }).Count -gt 0
                foreach ($id in $sender.Tag) {
                    $ui.Checked[$id] = $set
                    $ui.Boxes[$id].IsChecked = $set
                }
                Update-ViewTotals
            })
            $ui.GroupButtons += $all
            [void]$header.Children.Add($all)
        }
        $caption = New-ViewText $ui.Headings[$section] Caption
        $caption.VerticalAlignment = 'Center'
        $caption.FontSize = 14
        $caption.Foreground = '#394E6C'
        [void]$header.Children.Add($caption)
        [void]$ui.Options.Children.Add($header)
        $card = [Windows.Controls.Border]::new()
        $card.CornerRadius = '10'
        $card.Background = 'White'
        $card.BorderBrush = '#DDE4EE'
        $card.BorderThickness = '1'
        $list = [Windows.Controls.StackPanel]::new()
        $card.Child = $list
        foreach ($row in $entries) {
            if ($list.Children.Count) {
                $line = [Windows.Controls.Border]::new()
                $line.Height = 1
                $line.Background = '#EDF0F6'
                $line.Margin = '48,0,15,0'
                [void]$list.Children.Add($line)
            }
            $check = [Windows.Controls.CheckBox]::new()
            $check.IsChecked = [bool]$ui.Checked[$row.Id]
            $check.Tag = $row.Id
            $check.HorizontalContentAlignment = 'Stretch'
            [Windows.Automation.AutomationProperties]::SetName($check, "$($row.Label) $($row.Hint)")
            $body = [Windows.Controls.StackPanel]::new()
            [void]$body.Children.Add((New-ViewText $row.Label $null))
            if ($row.Hint) {
                $extra = New-ViewText $row.Hint Description
                $extra.Margin = '0,3,0,0'
                [void]$body.Children.Add($extra)
            }
            $check.Content = $body
            $check.Add_Click({
                param($sender, $eventArgs)
                $ui.Checked[$sender.Tag] = [bool]$sender.IsChecked
                Update-ViewTotals
            })
            $ui.Boxes[$row.Id] = $check
            [void]$list.Children.Add($check)
        }
        [void]$ui.Options.Children.Add($card)
    }
    $ui.ListScroll.ScrollToTop()
    Update-ViewTotals
}

function Set-ViewPage($page) {
    $ui.Page = $page
    $ui.Search.Clear()
    foreach ($key in $ui.Nav.Keys) {
        $nav = $ui.Nav[$key]
        Set-ButtonLook $nav ($key -eq $page)
        $nav.BorderBrush = 'Transparent'
    }
    $ui.Title.Text = $ui.Titles[$page]
    $ui.Hint.Text = $ui.Hints[$page]
    $ui.Profiles.Visibility = if ($page -in 'Device','Recall') { 'Collapsed' } else { 'Visible' }
    $ui.SearchBox.Visibility = if ($page -in 'Settings','Apps') { 'Visible' } else { 'Collapsed' }
    $ui.Notice.Visibility = if ($page -in 'Device','Recall','Apps') { 'Visible' } else { 'Collapsed' }
    $ui.Admin.Visibility = if ($page -eq 'Device' -and -not $ui.IsAdmin) { 'Visible' } else { 'Collapsed' }
    $ui.NoticeText.Text = switch ($page) {
        'Device' {
            if ($ui.IsAdmin) { Get-Text 'Изменения затронут всех пользователей. Для отката откройте эту страницу под той же учётной записью администратора.' 'Changes affect everyone. For Undo, open this page with the same administrator account.' }
            else { Get-Text 'Для применения и отката нужны права администратора. Откроется отдельное окно с вашим выбором.' 'Applying and undoing require admin rights. Your choices will open in a separate window.' }
        }
        'Recall' { Get-Text 'Windows навсегда удалит существующие снимки. Откат вернёт только настройку, без снимков.' 'Windows will permanently delete existing snapshots. Undo restores the setting only.' }
        'Apps' { Get-Text 'Галочка означает удаление. Откат может вернуть программу, но её данные и сохранения могут быть потеряны.' 'Checked apps will be removed if eligible. Undo may reinstall apps, but local files and saves may be lost.' }
        default { '' }
    }
    $ui.UndoHint.Text = if ($page -eq 'Device') { Get-Text 'Выбрать политики компьютера' 'Choose device policies' } else { Get-Text 'Вернуть одно или несколько изменений профиля' 'Restore one or more profile changes' }
    Update-OptionList
}

function Set-ViewLanguage($code) {
    $script:Language = $code
    $ui.Rows = @(Get-ViewOptions)
    $ui.Titles = [ordered]@{
        Settings = Get-Text 'Настройки' 'Settings'
        Apps = Get-Text 'Приложения' 'Apps'
        Extras = Get-Text 'Дополнительно' 'Extras'
        Device = Get-Text 'Весь компьютер' 'Device'
        Recall = 'Recall'
    }
    $ui.Hints = @{
        Settings = Get-Text 'Отметьте, что хотите изменить. Снять галочку можно до применения.' 'Check the changes you want. You can edit your choices before applying.'
        Apps = Get-Text 'Нажмите «Проверить», чтобы узнать, что можно удалить.' 'Click Review to check which apps can be removed.'
        Extras = Get-Text 'Каждый пункт можно включить отдельно. Он добавится к общему плану профиля.' 'Check individual extras to add them to your profile plan.'
        Device = Get-Text 'Эти параметры проверяются и применяются отдельно от личных настроек.' 'These options are reviewed and applied separately from your profile.'
        Recall = Get-Text 'Только для поддерживаемых редакций Windows 11 24H2 и новее.' 'For supported editions of Windows 11 version 24H2 or later.'
    }
    $ui.Headings = [ordered]@{
        Start = Get-Text 'Меню «Пуск»' 'Start menu'
        Explorer = Get-Text 'Проводник' 'File Explorer'
        Bing = Get-Text 'Поиск в интернете' 'Web search'
        Widgets = Get-Text 'Виджеты' 'Widgets'
        Privacy = Get-Text 'Конфиденциальность' 'Privacy'
        Offers = Get-Text 'Реклама и советы' 'Ads and suggestions'
        Software = Get-Text 'Приложения и сервисы' 'Apps and services'
        Xbox = Get-Text 'Xbox и игровые компоненты' 'Xbox and gaming components'
        Games = Get-Text 'Предустановленные игры' 'Preinstalled games'
        Work = Get-Text 'Работа с файлами и задачами' 'Files and tasks'
        Login = Get-Text 'Вход в систему' 'Sign-in'
        QuietSync = Get-Text 'Синхронизация' 'Sync'
        Device = Get-Text 'Политики Windows' 'Windows policies'
        Recall = Get-Text 'Снимки экрана' 'Screen snapshots'
        Recovery = Get-Text 'Прерванные операции' 'Interrupted operations'
    }
    $ui.Subtitle.Text = Get-Text 'Настройка Windows 11' 'Windows 11 preferences'
    $ui.Trilta.ToolTip = Get-Text 'Открыть trilta.com в браузере' 'Open trilta.com in your browser'
    [Windows.Automation.AutomationProperties]::SetName($ui.Trilta, "by Trilta — $($ui.Trilta.ToolTip)")
    $ui.Help.Content = Get-Text 'Как пользоваться' 'How it works'
    $ui.Safe.Content = Get-Text 'Только настройки' 'Settings only'
    $ui.Default.Content = Get-Text 'Стандартный' 'Default'
    $ui.Clear.Content = Get-Text 'Снять всё' 'Clear all'
    $ui.Safe.ToolTip = Get-Text 'Настройки профиля без удаления приложений' 'Profile settings without removing apps'
    $ui.Default.ToolTip = Get-Text 'Настройки и удаление приложений, включая Xbox и OneDrive' 'Settings and app removal, including Xbox and OneDrive'
    $ui.Clear.ToolTip = Get-Text 'Снять галочки на всех трёх страницах профиля' 'Clear choices on all three profile pages'
    $ui.Placeholder.Text = Get-Text 'Поиск на странице' 'Search this page'
    $ui.ResetSearch.ToolTip = Get-Text 'Очистить поиск' 'Clear search'
    $ui.UndoText.Text = Get-Text 'Откат' 'Undo'
    $ui.Review.Content = Get-Text 'Проверить   →' 'Review   →'
    $ui.Admin.Content = Get-Text 'От администратора' 'Open as admin'
    $ui.UndoSettings.Content = Get-Text 'Загрузить только настройки' 'Load settings only'
    $ui.Back.Content = Get-Text '←   К выбору' '←   Back to options'
    [Windows.Automation.AutomationProperties]::SetName($ui.Undo, $ui.UndoText.Text)
    [Windows.Automation.AutomationProperties]::SetName($ui.Search, $ui.Placeholder.Text)
    [Windows.Automation.AutomationProperties]::SetName($ui.ResetSearch, $ui.ResetSearch.ToolTip)
    Set-ButtonLook $ui.RU ($code -eq 'ru')
    Set-ButtonLook $ui.EN ($code -eq 'en')
    $ui.Nav = @{}
    $ui.Counts = @{}
    $ui.Sections.Children.Clear()
    $icons = @{ Settings=0xE713; Apps=0xE71D; Extras=0xE9E9; Device=0xE7F4; Recall=0xE81C }
    foreach ($page in $ui.Titles.Keys) {
        if ($DeviceOnly -and $page -ne 'Device') { continue }
        if ($page -in 'Settings','Device') {
            $heading = if ($page -eq 'Settings') { Get-Text 'МОЙ ПРОФИЛЬ' 'MY PROFILE' } else { Get-Text 'ОТДЕЛЬНЫЙ ЗАПУСК' 'SEPARATE ACTIONS' }
            $caption = New-ViewText $heading Caption
            $caption.Margin = if ($page -eq 'Device' -and -not $DeviceOnly) { '11,24,0,6' } else { '11,3,0,6' }
            [void]$ui.Sections.Children.Add($caption)
        }
        $button = [Windows.Controls.Button]::new()
        $button.Style = $ui.Window.FindResource('Nav')
        $button.Tag = $page
        $panel = [Windows.Controls.DockPanel]::new()
        $icon = New-ViewText ([string][char]$icons[$page]) $null
        $icon.FontFamily = 'Segoe MDL2 Assets'
        $icon.FontSize = 16
        $icon.VerticalAlignment = 'Center'
        $icon.Margin = '0,0,9,0'
        $number = New-ViewText '' $null
        $number.VerticalAlignment = 'Center'
        $number.FontSize = 12
        $number.Margin = '4,0,0,0'
        [Windows.Controls.DockPanel]::SetDock($number, 'Right')
        [void]$panel.Children.Add($number)
        [void]$panel.Children.Add($icon)
        [void]$panel.Children.Add((New-ViewText $ui.Titles[$page] $null))
        $button.Content = $panel
        [Windows.Automation.AutomationProperties]::SetName($button, $ui.Titles[$page])
        $button.Add_Click({ param($sender, $eventArgs) Set-ViewPage $sender.Tag })
        $ui.Nav[$page] = $button
        $ui.Counts[$page] = $number
        [void]$ui.Sections.Children.Add($button)
    }
    Set-ViewPage $ui.Page
    if ($ui.UndoPanel.Visibility -eq 'Visible') { Show-UndoPicker }
}

# Undo is a separate selection. Labels name the setting being restored,
# without implying that flipping a switch immediately changes Windows.
function Get-UndoRows {
    $names = @{
        ThisPC = Get-Text 'Начальная папка Проводника' 'File Explorer start folder'
        Home = Get-Text '«Главная» в панели навигации' 'Home in the navigation pane'
        Gallery = Get-Text '«Галерея» в панели навигации' 'Gallery in the navigation pane'
        Section = Get-Text 'Раздел «Рекомендуем»' 'Recommended section'
        Tips = Get-Text 'Советы и предложения приложений' 'Tips and app suggestions'
        WidgetButton = Get-Text 'Кнопка виджетов на панели задач' 'Widgets button on the taskbar'
        SearchSuggestions = Get-Text 'Веб-поиск в «Пуске» и история запросов Проводника' 'Start web search and File Explorer search history'
        WebResults = Get-Text 'Результаты Bing в поиске' 'Bing search results'
        Welcome = Get-Text 'Приветствие после обновлений' 'Welcome screen after updates'
        Setup = Get-Text 'Напоминания о настройке устройства' 'Device setup reminders'
        WindowsTips = Get-Text 'Советы и подсказки Windows' 'Windows tips and tutorials'
        Settings338393 = Get-Text 'Предложения в «Параметрах» Windows' 'Suggestions in Windows Settings'
        Share = Get-Text 'Реклама в меню «Поделиться»' 'Promotions in the Share dialog'
        Suggested = Get-Text 'Уведомления с предложениями сервисов' 'Service suggestions'
        SilentApps = Get-Text 'Автоустановка предлагаемых приложений' 'Automatic installation of suggested apps'
        Highlights = Get-Text 'Тематические подборки в поиске' 'Search highlights'
        LockTips = Get-Text 'Подсказки на экране блокировки' 'Lock screen tips'
        AdsId = Get-Text 'Рекламный идентификатор' 'Advertising ID'
        PersonalAds = Get-Text 'Персональные предложения по диагностическим данным' 'Tailored offers based on diagnostics'
        InkSamples = Get-Text 'Отправка образцов ввода' 'Inking and typing samples'
        Diagnostics = Get-Text 'Уровень диагностики Windows' 'Windows diagnostic data level'
        NoSnapshots = Get-Text 'Разрешение на сохранение снимков Recall' 'Recall snapshot policy'
        WidgetBoard = Get-Text 'Панель виджетов и лента' 'Widgets board and feed'
        ActivityPublish = Get-Text 'Публикация действий пользователя' 'Publishing user activities'
        ActivityUpload = Get-Text 'Загрузка истории действий в облако' 'Activity history uploads'
        DeviceDiagnostics = Get-Text 'Уровень диагностики устройства' 'Device diagnostic data level'
        WebPolicy = Get-Text 'Веб-результаты в поиске Windows' 'Web results in Windows Search'
        RestartApps = Get-Text 'Повторное открытие приложений при входе' 'Reopening apps at sign-in'
        Extensions = Get-Text 'Отображение расширений файлов' 'File name extensions'
        EndTask = Get-Text 'Пункт «Завершить задачу» на панели задач' 'End task on the taskbar'
        Sync = Get-Text 'Уведомления поставщиков синхронизации' 'Sync provider notifications'
    }
    foreach ($row in $ui.Rows) {
        $ids = @($row.Ids | Where-Object { $_ -in $ui.ActiveIds })
        if (-not $ids.Count) { continue }
        if (($row.Page -eq 'Device') -ne ($ui.Page -eq 'Device')) { throw 'Unexpected recovery scope' }
        $isApp = $row.Page -eq 'Apps'
        $label = if ($isApp) { $row.Label } else { $names[$row.Id] }
        if (-not $label) { throw "Missing restore label for $($row.Id)" }
        [pscustomobject]@{ Id = $row.Id; Ids = $ids; Label = $label; Section = $row.Section; App = $isApp }
    }
    if ('ArchiveEmpty' -in $ui.ActiveIds) {
        [pscustomobject]@{ Id = 'ArchiveEmpty'; Ids = @('ArchiveEmpty'); Section = 'Recovery'; App = $false
            Label = Get-Text 'Закрыть пустой журнал прерванного запуска' 'Close an empty journal from an interrupted run' }
    }
}

function Update-UndoTotals {
    $n = @($ui.UndoRows | Where-Object { $ui.UndoChecked[$_.Id] }).Count
    $total = $ui.UndoRows.Count
    $ui.UndoTotal.Text = Get-Text "Выбрано для отката — $n из $total" "Selected for undo — $n of $total"
    $ui.UndoClear.IsEnabled = $ui.UndoReview.IsEnabled = $n -gt 0
    $ui.UndoAll.IsEnabled = @($ui.UndoBoxes.Keys | Where-Object { -not $ui.UndoChecked[$_] }).Count -gt 0
    $hiddenCount = $n - @($ui.UndoBoxes.Keys | Where-Object { $ui.UndoChecked[$_] }).Count
    $ui.UndoNote.Text = if ($hiddenCount) {
        Get-Text "Поиск скрыл выбранные пункты ($hiddenCount). Они войдут в план." "Search hides $hiddenCount selected options. They are included in the plan."
    } else {
        Get-Text 'Остальные изменения сохранятся. Проверка ничего не меняет.' 'Other changes will stay in place. Review makes no changes.'
    }
}

function Update-UndoList {
    $ui.UndoList.Children.Clear()
    $ui.UndoBoxes = @{}
    $query = $ui.UndoSearch.Text.Trim()
    $ui.UndoPlaceholder.Visibility = if ($query) { 'Collapsed' } else { 'Visible' }
    $ui.UndoReset.Visibility = if ($query) { 'Visible' } else { 'Collapsed' }
    $ui.UndoAll.Content = if ($query) { Get-Text 'Выбрать найденное' 'Select matches' } else { Get-Text 'Выбрать всё' 'Select all' }
    foreach ($key in $ui.Headings.Keys) {
        $heading = $ui.Headings[$key]
        $entries = @($ui.UndoRows | Where-Object {
            $_.Section -eq $key -and "$heading $($_.Label) $($_.Id)".IndexOf($query,[StringComparison]::CurrentCultureIgnoreCase) -ge 0
        })
        if (-not $entries.Count) { continue }
        $title = New-ViewText $heading Caption
        $title.FontSize = 14
        $title.Margin = '2,13,0,6'
        [void]$ui.UndoList.Children.Add($title)
        $card = [Windows.Controls.Border]::new()
        $card.CornerRadius = '10'
        $card.Background = 'White'
        $card.BorderBrush = '#DDE4EE'
        $card.BorderThickness = '1'
        $card.Padding = '3'
        $body = [Windows.Controls.StackPanel]::new()
        $card.Child = $body
        foreach ($row in $entries) {
            $toggle = [Windows.Controls.CheckBox]::new()
            $toggle.Style = $ui.Window.FindResource('RestoreSwitch')
            $toggle.Tag = $row.Id
            $toggle.IsChecked = [bool]$ui.UndoChecked[$row.Id]
            $label = if ($row.App) { Get-Text "Переустановить $($row.Label)" "Reinstall $($row.Label)" } else { $row.Label }
            $toggle.Content = New-ViewText $label $null
            [Windows.Automation.AutomationProperties]::SetName($toggle, (Get-Text "Откат — $label" "Undo — $label"))
            $toggle.Add_Click({
                param($sender, $eventArgs)
                $ui.UndoChecked[$sender.Tag] = [bool]$sender.IsChecked
                Update-UndoTotals
            })
            $ui.UndoBoxes[$row.Id] = $toggle
            [void]$body.Children.Add($toggle)
        }
        [void]$ui.UndoList.Children.Add($card)
    }
    if (-not $ui.UndoBoxes.Count) {
        [void]$ui.UndoList.Children.Add((New-ViewText (Get-Text 'Ничего не найдено. Измените запрос.' 'No matches. Try another search.') Description))
    }
    Update-UndoTotals
    $ui.UndoScroll.ScrollToTop()
}

function Show-UndoPicker {
    $ui.UndoRows = @(Get-UndoRows)
    if (@($ui.UndoRows | ForEach-Object { $_.Ids }).Count -ne $ui.ActiveIds.Count) {
        throw (Get-Text 'Некоторые записи неизвестны. Обновите программу.' 'Some entries are unknown. Update the app.')
    }
    $ui.UndoTitle.Text = Get-Text 'Выборочный откат' 'Selective undo'
    $ui.UndoScope.Text = if ($ui.Page -eq 'Device') { $ui.Titles.Device } elseif ($ui.SettingsOnly) { $ui.Safe.Content } else { Get-Text 'Мой профиль' 'My profile' }
    $ui.UndoIntro.Text = Get-Text 'Включите только то, что хотите вернуть к прежнему состоянию. Список составлен по сохранённым изменениям.' 'Switch on only what you want to restore. This list comes from your saved changes.'
    $ui.UndoPlaceholder.Text = Get-Text 'Поиск по изменениям' 'Search saved changes'
    $ui.UndoReset.ToolTip = $ui.ResetSearch.ToolTip
    [Windows.Automation.AutomationProperties]::SetName($ui.UndoSearch,$ui.UndoPlaceholder.Text)
    [Windows.Automation.AutomationProperties]::SetName($ui.UndoReset,$ui.UndoReset.ToolTip)
    $ui.UndoClear.Content = $ui.Clear.Content
    $ui.UndoReview.Content = $ui.Review.Content
    $ui.UndoExit.Content = Get-Text '←   К настройкам' '←   Back to settings'
    Update-UndoList
    $ui.Plan = @()
    $ui.ReviewPanel.Visibility = 'Collapsed'
    $ui.UndoPanel.Visibility = 'Visible'
    $ui.RU.IsEnabled = $ui.EN.IsEnabled = $ui.Help.IsEnabled = $true
}

# All commands are executed in a fresh runspace. Requests contain data only.
function Start-ViewWorker($request) {
    $worker = [PowerShell]::Create()
    try {
        [void]$worker.AddScript({
            param($engine, $request)
            $ErrorActionPreference = 'Stop'
            $ProgressPreference = 'SilentlyContinue'
            $result = [pscustomobject]@{
                Messages = [Collections.Generic.List[string]]::new()
                Warnings = [Collections.Generic.List[string]]::new()
                Plan = $null; Failed = $false
            }
            try {
                . $engine
                Invoke-WindowsSetup @request *>&1 | ForEach-Object {
                    if ($_.PSObject.Properties['PlanItems']) { $result.Plan = $_ }
                    else {
                        if ($_ -is [Management.Automation.WarningRecord]) { $result.Warnings.Add([string]$_) }
                        if ($_ -is [Management.Automation.ErrorRecord]) { $result.Failed = $true }
                        $result.Messages.Add([string]$_)
                    }
                }
            } catch {
                $result.Failed = $true
                $result.Messages.Add([string]$_)
            }
            return $result
        }).AddArgument($enginePath).AddArgument($request)
        $ui.Job = $worker.BeginInvoke()
        $ui.Worker = $worker
        $ui.Timer.Start()
    } catch { $worker.Dispose(); throw }
}

function Set-ReviewControls([bool]$working) {
    $ui.RU.IsEnabled = $ui.EN.IsEnabled = $ui.Help.IsEnabled = $false
    $ui.Working = $working
    $ui.Busy.Visibility = if ($working) { 'Visible' } else { 'Collapsed' }
    $ui.Back.IsEnabled = -not $working
    $ui.Details.Visibility = 'Collapsed'
    $ui.UndoSettings.Visibility = 'Collapsed'
    $ui.Submit.Visibility = 'Collapsed'
    $ui.Risk.Visibility = 'Collapsed'
    $ui.Consent.IsChecked = $false
}

function Get-PlanSummary($warnings) {
    # Present the same rows the user picked. One choice can set multiple values.
    $apps = @()
    $settings = @()
    $skip = @()
    foreach ($row in $ui.Selected) {
        $planned = @($row.Ids | Where-Object { $_ -in $ui.Plan }).Count
        $label = $row.Label
        if (-not $planned) { $skip += $label }
        elseif ($row.Page -eq 'Apps') { $apps += $label }
        else {
            if ($planned -lt $row.Ids.Count) {
                $label += Get-Text " ($planned из $($row.Ids.Count) параметров)" " ($planned of $($row.Ids.Count) values)"
            }
            $settings += $label
        }
    }
    if ($apps.Count) {
        Get-Text "УДАЛИТЬ ПРИЛОЖЕНИЯ ($($apps.Count))" "UNINSTALL APPS ($($apps.Count))"
        foreach ($label in $apps) { "•  $label" }
        ''
    }
    if ($warnings.Count) {
        Get-Text 'ОБРАТИТЕ ВНИМАНИЕ' 'WARNINGS'
        foreach ($warning in $warnings) { "•  $warning" }
        ''
    }
    if ($settings.Count) {
        Get-Text "ИЗМЕНИТЬ НАСТРОЙКИ ($($settings.Count))" "CHANGE SETTINGS ($($settings.Count))"
        foreach ($label in $settings) { "•  $label" }
        ''
    }
    if ($skip.Count) {
        Get-Text "ПРОПУСТИТЬ ($($skip.Count))" "SKIPPED ($($skip.Count))"
        Get-Text 'Уже настроено, отсутствует или недоступно. Причины указаны в подробностях.' 'Already set, missing or unavailable. See details for reasons.'
        foreach ($label in $skip) { "•  $label" }
    }
}

function Show-PlanLog([bool]$details) {
    $ui.ShowDetails = $details
    $ui.Details.Content = if ($details) { Get-Text 'Краткий план' 'Summary' } else { Get-Text 'Подробности' 'Details' }
    $ui.Log.Text = if ($details) { $ui.FullLog } else { $ui.SummaryLog }
    $ui.Log.ScrollToHome()
}

function Get-UndoSummary($warnings) {
    $restore = @()
    $archive = @()
    foreach ($row in $ui.Selected) {
        $count = @($row.Ids | Where-Object { $_ -in $ui.Plan }).Count
        if (-not $count) { $archive += $row.Label; continue }
        $label = if ($row.App) { Get-Text "Переустановить $($row.Label)" "Reinstall $($row.Label)" } else { $row.Label }
        if ($count -lt $row.Ids.Count) {
            $label += Get-Text " ($count из $($row.Ids.Count) параметров)" " ($count of $($row.Ids.Count) values)"
        }
        $restore += $label
    }
    if ($restore.Count) {
        Get-Text "ВОССТАНОВИТЬ ($($restore.Count))" "RESTORE ($($restore.Count))"
        foreach ($label in $restore) { "•  $label" }
        ''
    }
    if ($archive.Count) {
        Get-Text 'ТОЛЬКО ЗАКРЫТЬ ЗАПИСИ В ЖУРНАЛЕ' 'CLOSE RECORDS ONLY'
        Get-Text 'Текущие значения и установленные приложения сохранятся. Эти пункты исчезнут из списка отката.' 'Current settings and installed apps will be kept. These entries will leave the undo list.'
        foreach ($label in $archive) { "•  $label" }
        ''
    }
    if ($ui.Selected.App -contains $true) {
        Get-Text 'Для переустановки может потребоваться интернет. Данные и настройки приложений не восстанавливаются.' 'Reinstallation may require internet access. App data and preferences cannot be restored.'
    }
    if ('NoSnapshots' -in $ui.UndoIds) {
        Get-Text 'Вернётся только политика Recall. Удалённые снимки восстановить невозможно.' 'Only the Recall policy can be restored. Deleted snapshots cannot be recovered.'
    }
    foreach ($warning in $warnings) { "•  $warning" }
}

function Complete-ViewAction($result) {
    Set-ReviewControls $false
    $ui.FullLog = $result.Messages -join [Environment]::NewLine
    $ui.Log.Text = $ui.FullLog
    $ui.Log.ScrollToHome()
    if ($result.Failed) {
        $ui.ResultTitle.Text = Get-Text 'Не удалось завершить операцию' 'Could not finish the operation'
        $ui.ResultHint.Text = if ($ui.Executing) {
            Get-Text 'Часть изменений могла сохраниться. Прочитайте сообщения ниже и проверьте план отката.' 'Some changes may remain. Read the details below and review Undo before retrying.'
        } else {
            Get-Text 'Проверка ничего не изменила. Прочитайте сообщения ниже и вернитесь к выбору.' 'The check made no changes. Read the details below and go back to options.'
        }
        if ($ui.LoadingHistory -and -not $ui.SettingsOnly -and $ui.Page -ne 'Device') {
            $ui.UndoSettings.Visibility = 'Visible'
            $ui.ResultHint.Text += Get-Text ' Можно отдельно проверить возврат настроек без переустановки приложений.' ' You can review settings recovery separately without reinstalling apps.'
        }
        return
    }
    if ($ui.Executing) {
        $ui.ResultTitle.Text = if ($result.Warnings.Count) { Get-Text 'Завершено с предупреждениями' 'Finished with warnings' } else { Get-Text 'Операция завершена' 'Finished' }
        $ui.ResultHint.Text = Get-Text 'Проверьте результат ниже. После изменения настроек сохраните работу, выйдите из системы и войдите снова.' 'Check the results below. After changing settings, save your work and sign out and back in.'
        return
    }
    if ($null -eq $result.Plan) { throw (Get-Text 'Не удалось получить план. Обновите все файлы программы.' 'Missing plan. Update all files from the same package.') }
    $ui.Plan = @($result.Plan.PlanItems)
    if ($ui.LoadingHistory) {
        $ui.ActiveIds = $ui.Plan
        $ui.Plan = @()
        if ($ui.ActiveIds.Count) { Show-UndoPicker }
        else {
            $ui.ResultTitle.Text = Get-Text 'Нет сохранённых изменений' 'No saved changes'
            $ui.ResultHint.Text = Get-Text 'Здесь появятся изменения, которые программа сохранила для отката.' 'Changes recorded by this app will appear here for recovery.'
        }
        return
    }
    if (-not $ui.Reverting) {
        $ui.PlanState = $result.Plan.PlanState
        if (-not $ui.PlanState) { throw (Get-Text 'Обновите все файлы программы и повторите проверку.' 'Update all program files and review again.') }
        $choices = @($ui.Selected | ForEach-Object { $_.Ids })
        if (@($ui.Plan | Where-Object { $_ -notin $choices }).Count) {
            throw (Get-Text 'В плане есть лишние действия. Применение заблокировано.' 'Unselected actions in plan. Apply is blocked.')
        }
        $ui.SummaryLog = (Get-PlanSummary $result.Warnings) -join [Environment]::NewLine
        $ui.Details.Visibility = 'Visible'
        Show-PlanLog $false
    }
    $hasPlan = $ui.Plan.Count -gt 0
    if (-not $hasPlan) {
        $ui.ResultTitle.Text = if ($ui.Reverting) { Get-Text 'Нет активных копий для отката' 'No active backups to undo' } else { Get-Text 'Нет доступных изменений' 'No applicable changes' }
        $ui.ResultHint.Text = Get-Text 'Ничего не изменено. Уже заданные или недоступные параметры пропускаются.' 'Nothing was changed. Existing or unavailable settings are skipped.'
        if ($ui.Page -eq 'Device' -and -not $ui.IsAdmin) {
            $ui.ResultHint.Text = Get-Text 'Для полной проверки вернитесь к выбору и нажмите «От администратора».' 'Go back and choose Open as admin to check device policies with full access.'
        }
        return
    }
    $ui.Submit.IsEnabled = $true
    $ui.Submit.Visibility = 'Visible'
    $ui.Submit.Content = if ($ui.Reverting) { Get-Text 'Откатить' 'Undo changes' } else { Get-Text 'Применить' 'Apply' }
    if ($ui.Reverting) {
        $tokens = @($ui.Plan | Where-Object { $_ -like 'Journal:*' })
        if ($tokens.Count -ne 1 -or @($ui.Plan | Where-Object { $_ -notin $tokens -and $_ -notin $ui.UndoIds }).Count) {
            throw (Get-Text 'План отката не соответствует выбору. Откройте откат заново.' 'Undo plan does not match your selection. Reopen Undo.')
        }
        $ui.ResultTitle.Text = Get-Text 'План отката' 'Undo plan'
        $ui.ResultHint.Text = if ($ui.Page -eq 'Device') {
            Get-Text 'Выбранные политики затронут всех пользователей компьютера. Остальные политики сохранятся.' 'The selected policies affect everyone on this computer. Other policies will stay as they are.'
        } else {
            Get-Text 'Проверьте выбранные пункты. Остальные изменения останутся в силе и будут доступны для отката позже.' 'Check your selection. Other changes will stay in place and can be undone later.'
        }
        $ui.SummaryLog = (Get-UndoSummary $result.Warnings) -join [Environment]::NewLine
        $ui.Details.Visibility = 'Visible'
        Show-PlanLog $false
    } else {
        $ui.ResultTitle.Text = Get-Text 'План изменений' 'Review changes'
        $ui.ResultHint.Text = Get-Text 'Пока ничего не изменено. Проверьте действия и пропуски. Кнопка «К выбору» позволит изменить список.' 'Nothing has changed yet. Check the planned actions and skips. Use Back to options to edit your selection.'
        $risk = if ($ui.Page -eq 'Recall') {
            Get-Text 'Понимаю, что Windows навсегда удалит снимки Recall. Подтверждаю удаление.' 'I understand that Windows will permanently delete existing Recall snapshots. I confirm deletion.'
        } elseif (@($ui.Selected | Where-Object { $_.Page -eq 'Apps' -and $_.Id -in $ui.Plan }).Count) {
            Get-Text 'Подтверждаю удаление указанных приложений. Локальные данные, проекты и сохранения могут быть потеряны.' 'I confirm removal of the listed apps. Local data, projects and game saves may be lost.'
        }
        if ($risk) {
            $ui.Risk.Visibility = 'Visible'
            $ui.ConsentText.Text = $risk
            [Windows.Automation.AutomationProperties]::SetName($ui.Consent, $risk)
            $ui.Submit.IsEnabled = $false
        }
    }
    if ($ui.Page -eq 'Device' -and -not $ui.IsAdmin) {
        $ui.Submit.Visibility = 'Collapsed'
        $ui.ResultHint.Text = Get-Text 'Вернитесь к выбору и нажмите «От администратора». Затем повторите проверку в новом окне.' 'Go back, choose Open as admin, then review again in the new window.'
    }
}

function Show-ViewError($failure) {
    Set-ReviewControls $false
    $ui.ResultTitle.Text = Get-Text 'Операция остановлена' 'Operation stopped'
    $ui.ResultHint.Text = Get-Text 'Проверьте сообщения и при необходимости посмотрите план отката.' 'Check the details and review the undo plan if needed.'
    $ui.Log.Text = [string]$failure
}

function Start-ViewAction([switch]$Undo, [switch]$Execute, [switch]$SettingsOnly, [switch]$History) {
    if ($ui.Working) { return }
    if (-not $Execute) {
        $ui.Reverting = $Undo -or $History
        $ui.LoadingHistory = [bool]$History
        $ui.Plan = @()
        $ui.PlanState = $null
        if ($History) {
            $ui.SettingsOnly = [bool]$SettingsOnly
            $ui.UndoChecked = @{}
            $ui.ActiveIds = $ui.UndoRows = $ui.UndoIds = @()
            $ui.UndoSearch.Clear()
        } elseif ($Undo) {
            $ui.Selected = @($ui.UndoRows | Where-Object { $ui.UndoChecked[$_.Id] })
            $ui.UndoIds = @($ui.Selected | ForEach-Object { $_.Ids })
            if (-not $ui.UndoIds.Count) { return }
        } else {
            $ui.Selected = @(Get-SelectedOptions)
            if (-not $ui.Selected.Count) { return }
        }
    } elseif (-not $ui.Plan.Count -or -not $ui.Submit.IsEnabled -or $ui.Submit.Visibility -ne 'Visible') { return }
    if ($Execute -and $ui.Risk.Visibility -eq 'Visible' -and -not $ui.Consent.IsChecked) { return }
    $ui.Executing = [bool]$Execute
    $request = @{ Language = $script:Language; NonInteractive = $true; Confirm = $false }
    if ($ui.Reverting) {
        if ($ui.Page -eq 'Device') { $request.Groups = @('Device') }
        elseif ($ui.SettingsOnly) { $request.SettingsOnly = $true }
        if ($History) {
            $request.Mode = 'History'
            $request.PassThru = $true
        } else {
            # Never send an unfiltered Undo from the UI, even for Select all.
            if (-not $ui.UndoIds.Count) { return }
            $request.Mode = 'Undo'
            $request.Items = [string[]]$ui.UndoIds
            if ($Execute) { $request.ExpectedPlan = [string[]]$ui.Plan }
            else { $request.WhatIf = $true; $request.PassThru = $true }
        }
    } else {
        $choices = [string[]]@($ui.Selected | ForEach-Object { $_.Ids })
        if ($Execute) {
            if (@($ui.Plan | Where-Object { $_ -notin $choices }).Count) { throw 'Unexpected plan item' }
            $request.Mode = 'Apply'
            $request.Items = [string[]]$ui.Plan
            $request.ExpectedState = $ui.PlanState
            if ($ui.Page -eq 'Recall') { $request.AllowRecallSnapshotDeletion = [bool]$ui.Consent.IsChecked }
        } else {
            $request.Mode = 'Preview'
            $request.Items = $choices
            $request.PassThru = $true
        }
        # Derive groups from this request, excluding any rows skipped in Review.
        $itemGroups = foreach ($row in $ui.Selected) {
            foreach ($id in $row.Ids) {
                if ($id -in $request.Items) { $row.Group; break }
            }
        }
        $request.Groups = [string[]]@($itemGroups | Select-Object -Unique)
    }
    $ui.Editor.Visibility = 'Collapsed'
    $ui.UndoPanel.Visibility = 'Collapsed'
    $ui.ReviewPanel.Visibility = 'Visible'
    $ui.Back.Content = if ($ui.Reverting -and ($History -or $Execute)) { Get-Text '←   К настройкам' '←   Back to settings' }
        else { Get-Text '←   К выбору' '←   Back to options' }
    Set-ReviewControls $true
    $ui.ResultTitle.Text = if ($History) { Get-Text 'Читаем сохранённые изменения…' 'Reading saved changes…' }
        elseif (-not $Execute) { Get-Text 'Проверяем выбранные действия…' 'Checking selected actions…' }
        elseif ($ui.Reverting) { Get-Text 'Выполняем откат…' 'Undoing changes…' }
        else { Get-Text 'Применяем изменения…' 'Applying changes…' }
    $ui.ResultHint.Text = Get-Text 'Не закрывайте программу до завершения.' 'Keep this window open until the operation finishes.'
    $ui.Log.Text = ''
    try { Start-ViewWorker $request }
    catch { Show-ViewError $_ }
}

function Open-DeviceWindow {
    $deviceKeys = @($ui.Rows | Where-Object { $_.Page -eq 'Device' -and $ui.Checked[$_.Id] })
    $argsText = '-NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "' + $PSCommandPath + '" -DeviceOnly -Language ' + $script:Language
    if ($deviceKeys.Count) { $argsText += ' -DeviceIds ' + ($deviceKeys.Id -join ',') }
    try {
        $shell = [IO.Path]::Combine([Environment]::GetFolderPath('System'),'WindowsPowerShell\v1.0\powershell.exe')
        Start-Process -FilePath $shell -ArgumentList $argsText -Verb RunAs -WindowStyle Hidden -ErrorAction Stop
    } catch {
        [void][Windows.MessageBox]::Show($ui.Window, [string]$_, 'NoThanks365', 'OK', 'Warning')
    }
}

function Initialize-View {
    $layout = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'NoThanks365.xaml'))
    $window = [Windows.Markup.XamlReader]::Parse($layout)
    $script:ui = @{
        Window = $window; Page = 'Settings'; Checked = @{}; Working = $false
        IsAdmin = Test-SetupAdmin; Timer = [Windows.Threading.DispatcherTimer]::new()
    }
    foreach ($match in [regex]::Matches($layout,'x:Name="(\w+)"')) {
        $key = $match.Groups[1].Value
        $control = $window.FindName($key)
        if ($null -ne $control) { $ui[$key] = $control }
    }
    $workArea = [Windows.SystemParameters]::WorkArea
    $window.MinWidth = [Math]::Min($window.MinWidth,$workArea.Width)
    $window.MinHeight = [Math]::Min($window.MinHeight,$workArea.Height)
    $window.Width = [Math]::Min($window.Width,$workArea.Width)
    $window.Height = [Math]::Min($window.Height,$workArea.Height)
    if ($window.Height -lt 600 -or $window.Width -lt 850) { $window.WindowState = 'Maximized' }
    if ($DeviceOnly) {
        $ui.Page = 'Device'
        foreach ($id in ($DeviceIds -split ',')) { if ($id) { $ui.Checked[$id] = $true } }
    }
    Set-ViewLanguage $script:Language
    if (-not $DeviceOnly) { Set-ViewPreset 'Safe' }
    $ui.Safe.Add_Click({ Set-ViewPreset 'Safe' })
    $ui.Default.Add_Click({ Set-ViewPreset 'Default' })
    $ui.Clear.Add_Click({ Set-ViewPreset 'Clear' })
    $ui.Search.Add_TextChanged({ Update-OptionList })
    $ui.ResetSearch.Add_Click({ $ui.Search.Clear(); [void]$ui.Search.Focus() })
    $ui.RU.Add_Click({ Set-ViewLanguage 'ru' })
    $ui.EN.Add_Click({ Set-ViewLanguage 'en' })
    $ui.Review.Add_Click({ Start-ViewAction })
    $ui.Undo.Add_Click({ Start-ViewAction -History })
    $ui.UndoSettings.Add_Click({ Start-ViewAction -History -SettingsOnly })
    $ui.UndoSearch.Add_TextChanged({ Update-UndoList })
    $ui.UndoReset.Add_Click({ $ui.UndoSearch.Clear(); [void]$ui.UndoSearch.Focus() })
    $ui.UndoAll.Add_Click({
        foreach ($id in $ui.UndoBoxes.Keys) {
            $ui.UndoChecked[$id] = $true
            $ui.UndoBoxes[$id].IsChecked = $true
        }
        Update-UndoTotals
    })
    $ui.UndoClear.Add_Click({
        $ui.UndoChecked = @{}
        foreach ($toggle in $ui.UndoBoxes.Values) { $toggle.IsChecked = $false }
        Update-UndoTotals
    })
    $ui.UndoExit.Add_Click({
        $ui.UndoPanel.Visibility = 'Collapsed'
        $ui.Editor.Visibility = 'Visible'
        $ui.LoadingHistory = $ui.Reverting = $false
        $ui.UndoIds = $ui.Plan = @()
    })
    $ui.UndoReview.Add_Click({ Start-ViewAction -Undo })
    $ui.Submit.Add_Click({ Start-ViewAction -Execute })
    $ui.Details.Add_Click({ Show-PlanLog (-not $ui.ShowDetails) })
    $ui.Admin.Add_Click({ Open-DeviceWindow })
    $ui.Trilta.Add_Click({
        try {
            Start-Process -FilePath 'https://trilta.com/' -ErrorAction Stop
        } catch {
            $message = Get-Text 'Не удалось открыть браузер. Адрес сайта — https://trilta.com/' 'Could not open your browser. Visit https://trilta.com/'
            [void][Windows.MessageBox]::Show($ui.Window, $message, 'NoThanks365', 'OK', 'Warning')
        }
    })
    $ui.Consent.Add_Click({ $ui.Submit.IsEnabled = [bool]$ui.Consent.IsChecked })
    $ui.Back.Add_Click({
        if ($ui.Reverting -and -not $ui.Executing -and -not $ui.LoadingHistory) {
            Show-UndoPicker
            return
        }
        $ui.ReviewPanel.Visibility = 'Collapsed'
        $ui.Editor.Visibility = 'Visible'
        $ui.RU.IsEnabled = $ui.EN.IsEnabled = $ui.Help.IsEnabled = $true
        $ui.Plan = @()
        $ui.PlanState = $null
        $ui.Log.Clear()
    })
    $ui.Help.Add_Click({
        $message = Get-Text "1. Выберите набор или нажмите «Снять всё». Отметьте нужные действия. На странице «Приложения» галочка означает удаление.`n`n2. «Проверить» покажет общий план профиля. «Весь компьютер» и Recall проверяются отдельно.`n`n3. Прочитайте план. Для удаления нужно подтвердить риск. Нажмите «Применить», чтобы внести изменения.`n`nХотите вернуть только «Галерею»? Откройте «Откат», включите один переключатель «Галерея», нажмите «Проверить» и «Откатить». Галочки на главной странице на откат не влияют." "1. Choose a preset or Clear all. Check individual actions. Checking an app means removing it.`n`n2. Review shows your combined profile plan. Device and Recall are separate.`n`n3. Read the plan and acknowledge risks before removing apps. Click Apply to make changes.`n`nTo restore just Gallery, open Undo, switch on Gallery only, click Review and then Undo changes. The main checkboxes do not affect Undo."
        [void][Windows.MessageBox]::Show($ui.Window, $message, 'NoThanks365', 'OK', 'Information')
    })
    $ui.Window.Add_Closing({
        param($sender, $eventArgs)
        if ($ui.Working) { $eventArgs.Cancel = $true }
    })
    $ui.Timer.Interval = [TimeSpan]::FromMilliseconds(150)
    $ui.Timer.Add_Tick({
        if (-not $ui.Job.IsCompleted) { return }
        $ui.Timer.Stop()
        try {
            $output = $ui.Worker.EndInvoke($ui.Job)
            if ($ui.Worker.HadErrors -and $ui.Worker.Streams.Error.Count) { throw $ui.Worker.Streams.Error[0] }
            if ($output.Count -ne 1) { throw (Get-Text 'Не удалось прочитать результат проверки.' 'Unexpected response from the setup engine.') }
            Complete-ViewAction $output[0]
        } catch { Show-ViewError $_ }
        finally {
            $ui.Worker.Dispose()
            $ui.Worker = $ui.Job = $null
        }
    })
}

if ($MyInvocation.InvocationName -ne '.') {
    try {
        Initialize-View
        [void]$ui.Window.ShowDialog()
    } catch {
        [void][Windows.MessageBox]::Show([string]$_, 'NoThanks365', 'OK', 'Error')
        exit 1
    }
}
