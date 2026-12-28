[English](README.md) | Русский

# NoThanks365

[Скачать ZIP](https://github.com/dimonbaly/NoThanks365/archive/refs/heads/main.zip) · [Лицензия MIT](LICENSE) · [Запуск](#запуск) · [Откат](#откат)

Windows 11 снова предлагает завершить настройку компьютера. Спасибо, я уже закончил. **Запуск без параметров только показывает план.**

> [!WARNING]
> **Стандартный набор может удалить приложения из Store, включая Xbox, Game Bar и Gaming Services, а также клиент OneDrive.** Чтобы оставить все приложения, выбери [только настройки](#оставить-все-приложения). При удалении возможна потеря локальных данных и доступа к играм Game Pass. Удаление и откат проверялись только на симуляции. Заранее сохрани копии важных файлов.

## В стандартном наборе

`Default` = `Start,Explorer,Offers,Privacy,Bing,Widgets,Apps,OneDrive`. Скрипт нацелен на текущий профиль. Для Gaming Services есть оговорка ниже.

✅ Включено при применении `Default` · ⚙️ Только по выбору · 🛡️ Скрипт сохраняет

Галочка означает, что действие входит в план. Фактический результат зависит от сборки Windows, прав и состояния приложения.

| Действие | Группа | Что важно знать |
| --- | --- | --- |
| ✅ Скрыть раздел «Рекомендуем» | `Start` | Windows 11 22H2 и новее, от Pro. Заданная политика важнее. |
| ✅ Убрать советы и предложения приложений из «Пуска» | `Start` | На Home доступна только эта часть группы. |
| ✅ Открывать «Этот компьютер» по Win+E | `Explorer` | Меняется стартовая страница Проводника. |
| ✅ Скрыть раздел «Главная» слева | `Explorer` | Закреплённые папки останутся. |
| ✅ Скрыть раздел «Галерея» слева | `Explorer` | Фотографии и папки останутся. |
| ✅ Убрать приветствие после обновлений | `Offers` | Обновления продолжат работать. |
| ✅ Убрать напоминания завершить настройку | `Offers` | Уведомления учётной записи сохранятся. |
| ✅ Убрать советы и обучающие подсказки | `Offers` | Только в интерфейсе Windows. |
| ✅ Скрыть предложения в «Параметрах» | `Offers` | Отключает несколько источников рекомендаций. |
| ✅ Убрать рекламу приложений в меню «Поделиться» | `Offers` | Само меню останется. |
| ✅ Отключить уведомления с рекламой сервисов | `Offers` | Остальные каналы уведомлений сохранятся. |
| ✅ Отключить автоустановку предлагаемых приложений | `Offers` | Уже установленные программы обрабатывает `Apps`. |
| ✅ Скрыть тематические подборки в поиске | `Offers` | Локальный поиск остаётся. |
| ✅ Убрать советы и надписи на экране блокировки | `Offers` | Фон сохраняется. |
| ✅ Отключить рекламный идентификатор приложений | `Privacy` | После включения Windows может выдать новый ID. |
| ✅ Отключить персональные предложения по данным диагностики | `Privacy` | Другая реклама может остаться. |
| ✅ Ограничить отправку образцов текста и рукописного ввода | `Privacy` | Способы ввода сохранятся. |
| ✅ Оставить только обязательную диагностику Windows | `Privacy` | Редакции от Pro. Обязательные данные по-прежнему отправляются. |
| ✅ Ограничить веб-результаты в «Пуске» | `Bing` | Зависит от сборки. **Проводник также перестанет сохранять запросы.** |
| ✅ Скрыть кнопку виджетов | `Widgets` | Если `TaskbarDa` защищён, скрипт пропустит его. Панель может работать. |

### Удаление приложений

`Apps` объединяет `Copilot`, `News`, `Clipchamp`, `Games`, `Xbox` и `GamingServices`. Каждую группу можно выбрать отдельно. `OneDrive` выбирается независимо.

| Действие | Группа | Что важно знать |
| --- | --- | --- |
| ✅ Удалить приложение Copilot | `Copilot` | Только `Microsoft.Copilot`. |
| ✅ Удалить «Новости» MSN | `News` | Панель виджетов останется. |
| ✅ Удалить «Погоду» MSN | `News` | Виджеты погоды настраиваются отдельно. |
| ✅ Удалить Clipchamp | `Clipchamp` | Заранее сохрани копии проектов. |
| ✅ Удалить выбранные предустановленные игры | `Games` | Только игры из списка ниже. Можно потерять сохранения. |
| ✅ Удалить Xbox, если Windows разрешает | `Xbox` | Для Game Pass сохрани `Microsoft.GamingApp`. |
| ✅ Удалить Xbox Game Bar, если Windows разрешает | `Xbox` | Перестанут работать Win+G и запись через Game Bar. |
| ✅ Удалить пакет Gaming Services для текущего профиля | `GamingServices` | Может нарушить запуск и установку игр Xbox, Game Pass и Microsoft Store. Общие службы могут остаться. |
| ✅ Удалить ненастроенный клиент OneDrive | `OneDrive` | Только установка для текущего пользователя без признаков использования. |

**Игры** · Microsoft Solitaire Collection, Candy Crush Saga, Candy Crush Soda Saga, March of Empires (обе версии), Disney Magic Kingdoms, Bubble Witch 3 Saga, FarmVille 2 Country Escape, Asphalt 8 и Asphalt 9 (Legends).

## Только по выбору

| Действие | Группа | Что важно знать |
| --- | --- | --- |
| ⚙️ Не открывать приложения повторно при входе | `Login` | Обычная автозагрузка продолжит работать. |
| ⚙️ Показывать расширения файлов | `Work` | Имена файлов на диске не изменятся. |
| ⚙️ Добавить «Завершить задачу» на панели задач | `Work` | При завершении возможна потеря несохранённой работы. |
| ⚙️ Скрыть уведомления поставщиков синхронизации | `QuietSync` | Вместе с рекламой могут исчезнуть полезные сообщения. |
| ⚙️ Отключить панель виджетов и ленту | `Device` | Для всех пользователей, нужны права администратора. |
| ⚙️ Запретить публикацию действий пользователя | `Device` | Прежняя история не очищается. |
| ⚙️ Запретить загрузку истории действий в облако | `Device` | Для всего компьютера. |
| ⚙️ Оставить обязательную диагностику для всего ПК | `Device` | Отправка обязательных данных сохранится. |
| ⚙️ Запретить веб-результаты в поиске Windows | `Device` | Только Enterprise, Education и IoT Enterprise. |
| ⚙️ Запретить новые снимки Recall | `Recall` | **Windows безвозвратно удалит прежние снимки.** |

`Device` действует на весь компьютер в Windows 11 Pro, Enterprise, Education и IoT Enterprise. Запускай эту группу отдельно от имени администратора. Для `Recall` нужно отдельное подтверждение.

## Что сохраняется

| Что сохраняется | Компоненты |
| --- | --- |
| 🛡️ Защита | Microsoft Defender, брандмауэр Windows, SmartScreen, UAC, Windows Update |
| 🛡️ Компоненты Windows | Индексирование, Microsoft Store, App Installer, WinGet, WebView2. Скрипт не отключает и не удаляет службы вручную. |
| 🛡️ Разработка и сеть | Git, VPN, SSH, сетевые адаптеры и DNS |
| 🛡️ Виртуализация | WSL 2, VMware, Docker, Hyper-V |
| 🛡️ Игры и лаунчеры | Steam, Battle.net, другие сторонние лаунчеры, античиты, игровой режим Windows, Xbox Identity Provider |
| 🛡️ Полезные приложения | Калькулятор, Блокнот, Paint, Фотографии, Ножницы, Терминал, Быстрая помощь |

## Запуск

Распакуй архив и проверь [WindowsSetup.ps1](WindowsSetup.ps1). В его папке открой обычный 64-разрядный PowerShell под своей учётной записью. Windows PowerShell 5.1 входит в Windows 11. Для PowerShell 7 замени `powershell.exe` на `pwsh`.

`List` перечисляет доступные настройки. `Preview` показывает план без изменений на ПК. Добавь `-Verbose`, чтобы увидеть пути в реестре.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode List
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Preview
```

На русскоязычной Windows сообщения выводятся по-русски, на остальных системах — по-английски. Выбрать язык можно через `-Language en` или `-Language ru`. `RemoteSigned` действует только для этого процесса. Если Windows блокирует запуск, проверь источник файла и правила компьютера.

### Оставить все приложения

Выполни первую команду и проверь план, затем выполни вторую. В обеих командах исключены `Apps` и `OneDrive`.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Preview -Groups "Start,Explorer,Offers,Privacy,Bing,Widgets"
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Apply -Groups "Start,Explorer,Offers,Privacy,Bing,Widgets"
```

`-Groups` заменяет стандартный набор. Например, `-Groups "Start,Explorer"` выберет только «Пуск» и Проводник, а `-Groups "Default,Work"` добавит `Work` к полному набору. Указывай одинаковые группы при просмотре и применении.

**Нужен Xbox для Game Pass?** Чтобы оставить Xbox, Game Bar и Gaming Services, укажи в обеих командах `-Groups "Start,Explorer,Offers,Privacy,Bing,Widgets,Copilot,News,Clipchamp,Games,OneDrive"`. Наборы `Default` и `Apps` включают обе группы `Xbox` и `GamingServices`.

### Применить стандартный набор с удалением приложений

**Приложения Store.** Лучше запускать на новой Windows до первого открытия приложений. Скрипт проверяет точные имена семейств пакетов AppX текущего пользователя. Пакеты для новых пользователей остаются. Без App Installer или WinGet, а также при обнаружении данных приложения скрипт пропустит удаление. Он проверяет папки LocalState, RoamingState, LocalCache, Settings и SystemAppData. В них могут быть служебные файлы даже у нового приложения. Данные в других местах могут остаться незамеченными. **Возможна потеря настроек, кэша, проектов и сохранений игр.**

**Xbox.** Группа `Xbox` удаляет только `Microsoft.GamingApp` и `Microsoft.XboxGamingOverlay`. Защищённые пакеты сохраняются. После удаления Game Bar при запуске игры или нажатии горячих клавиш Windows может предложить найти приложение для `ms-gamingoverlay`.

**Gaming Services.** Скрипт запрашивает удаление только `Microsoft.GamingServices` для текущего пользователя и проверяет, исчез ли пакет из его профиля. Установкой общих служб управляет Windows. Если это последний профиль, Windows может удалить их вместе с пакетом. При отказе скрипт не переходит к удалению для всех пользователей. Для возврата может потребоваться [установка из Store](https://apps.microsoft.com/detail/9MWPM2CQNLHN) с правами администратора. После восстановления проверь запуск нужных игр.

**OneDrive.** Скрипт использует штатный установщик Windows с проверенной подписью Microsoft и параметром `/uninstall`. При общей установке, признаках привязки аккаунта, наличии файлов OneDrive, перенаправлении папок или неопределённом состоянии удаление пропускается. Вручную папки OneDrive не удаляются. Если на этом ПК уже была синхронизация, исключи `OneDrive`.

Если тебя устраивает план стандартного набора, примени его.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Apply
```

### Политики компьютера

Открой отдельное окно от имени администратора. Проверь вывод первой команды перед запуском второй. `ConnectedSearchUseWeb` применяется только на Enterprise, Education и IoT Enterprise. `AllowTelemetry=1` ограничивает диагностику Windows обязательными данными. У сторонних программ собственные настройки.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Preview -Groups Device
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Apply -Groups Device
```

### Recall

> [!CAUTION]
> **Windows безвозвратно удалит имеющиеся снимки Recall.** Чтобы сохранить их, исключи эту группу и приостанови запись через [настройки Recall](https://support.microsoft.com/en-us/windows/privacy/privacy-and-control-over-your-recall-experience).
>
> Для применения нужно отдельно указать `-Groups Recall -AllowRecallSnapshotDeletion`. Скрипт задаёт политику `DisableAIDataAnalysis=1` для текущего пользователя на Windows 11 24H2 от сборки 26100.3915 в редакции Pro и выше. Компонент Recall остаётся установленным. Обычный откат вернёт только политику.

## Проверка результата

Прочитай предупреждения, сохрани работу, выйди из учётной записи и войди снова. Проверь «Пуск», Win+E, панель задач и **Параметры → Приложения → Установленные приложения**. Повтори `Preview` с теми же группами. Windows может проигнорировать настройку или сбросить её после обновления. Защищённые параметры пропускаются. Ускорение системы не гарантируется.

## Откат

Используй ту же учётную запись на том же ПК. Сначала проверь план через `-WhatIf`, затем второй командой отмени **все изменения скрипта в этом профиле**. При сбое установщика предыдущие изменения могут сохраниться. Перед повторной попыткой проверь план отката.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo -WhatIf
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo
```

**Для Device** используй отдельное окно с повышенными правами под той же учётной записью администратора. У этой группы свой журнал.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo -Groups Device -WhatIf
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo -Groups Device
```

| Что | Возможности отката |
| --- | --- |
| Реестр | Возвращает исходные значения и удаляет добавленные. Более поздние изменения, отличающиеся от записанных скриптом, сохраняет. Пустые разделы могут остаться. |
| Приложения Store | Сначала пробует повторную локальную регистрацию, затем WinGet с источником `msstore`. Возможны запросы согласия с условиями Store. Может понадобиться интернет. Доступность приложений и версии могут измениться. |
| OneDrive | Если удалённый скриптом клиент по-прежнему отсутствует, запускает `OneDriveSetup.exe /silent`. Если установщик недоступен, верни [клиент с сайта Microsoft](https://support.microsoft.com/en-us/onedrive/reinstall-onedrive) и повтори откат. |
| Данные | **Файлы, настройки приложений, проекты, сохранения игр, снимки Recall, вход в аккаунт и выбор папок синхронизации не восстанавливаются.** |

Сохрани журналы профиля в `%LOCALAPPDATA%\WindowsSetup\Backups` и журнал политик в `%ProgramFiles%\NoThanks365\Device`. Не публикуй журналы, в них есть идентификаторы компьютера и пользователя. После прерывания проверь план отката. При ошибке сохрани журналы, устрани причину и повтори откат. Выйди из учётной записи и войди снова для проверки.

## Проверки на симуляции

Выбери команду под свою версию PowerShell. Тесты имитируют реестр, приложения Store и OneDrive. Применение и откат на реальной Windows 11 пока не проверены. Для первого запуска лучше использовать временную виртуальную машину.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Test-WindowsSetup.ps1
pwsh -NoProfile -ExecutionPolicy RemoteSigned -File .\Test-WindowsSetup.ps1
```

## Источники

- [Пуск](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-start#hiderecommendedsection) · [Виджеты](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-newsandinterests#allownewsandinterests) · [Веб-поиск](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-search#donotusewebresults) · [История поиска в Проводнике](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-windowsexplorer#disablesearchboxsuggestions)
- [Диагностика](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-system#allowtelemetry) · [Конфиденциальность и действия](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-privacy) · [Удаление снимков Recall](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#disableaidataanalysis)
- [Remove-AppxPackage](https://learn.microsoft.com/en-us/powershell/module/appx/remove-appxpackage) · [Add-AppxPackage](https://learn.microsoft.com/en-us/powershell/module/appx/add-appxpackage) · [Установка через WinGet](https://learn.microsoft.com/en-us/windows/package-manager/winget/install)
- [Тип установки OneDrive](https://learn.microsoft.com/en-us/sharepoint/per-machine-installation) · [Параметры установки](https://learn.microsoft.com/en-us/sharepoint/deploy-on-windows) · [Удаление](https://support.microsoft.com/en-us/onedrive/turn-off-disable-or-uninstall-onedrive) · [Переустановка](https://support.microsoft.com/en-us/onedrive/reinstall-onedrive)
- [WinUtil](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/tweaks.json) · [Win11Debloat](https://github.com/Raphire/Win11Debloat/blob/3d9cf0438b3a9e09cf2d86bd78e9cc974913a1d3/Regfiles/Disable_Windows_Suggestions.reg) · [Sophia Script](https://github.com/farag2/Sophia-Script-for-Windows/blob/e5f22e74d102d3653c27351e166dbadafc5e73a5/src/Sophia_Script_for_Windows_11/Module/Sophia.psm1)
