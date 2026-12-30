English | [Русский](README.ru.md)

# NoThanks365 · [by Trilta](https://trilta.com/)

![An orange cat swats away a flock of pop-ups with one paw](assets/no-thanks.svg)

[Download ZIP](https://github.com/triltalabs/NoThanks365/releases/latest/download/NoThanks365.zip) · [Choose changes](#choose-changes) · [Checklists](#checklists) · [Undo](#undo) · [PowerShell](#powershell) · [MIT license](LICENSE)

Pick what to hide, turn off or remove from Windows 11. You get to review the plan before anything changes.

## One-command launch

Open **PowerShell** as your regular user. Copy the full line using the button on the right, paste it and press Enter.

```powershell
& { $ErrorActionPreference='Stop'; $b=[Net.WebClient]::new().DownloadData('https://trilta.com/win'); if ((Get-FileHash -InputStream ([IO.MemoryStream]::new($b))).Hash -ne '7E1FFCA104D9F1C7CEAF9EFE66A401336D67517CB911A4A3A07F2C4E29862AD4') { throw 'Invalid launcher' }; & ([scriptblock]::Create([Text.Encoding]::UTF8.GetString($b))) }
```

The command opens the selection window. Click **Review** to see your plan. Changes start only when you click **Apply**.

<details>
<summary>What does the command verify and why is it long?</summary>

The command pins the SHA-256 of the [launcher](release/win.ps1) at trilta.com/win. PowerShell checks it before running any downloaded code. The launcher verifies Trilta's RSA-3072/SHA-256 signature on the [release manifest](https://github.com/triltalabs/NoThanks365/releases/latest/download/NoThanks365.txt), then checks the SHA-256 of that version's ZIP. A mismatch stops the launch. Temporary files are removed when the window closes.

Trust starts with the command itself. Copy it from [Trilta](https://trilta.com/#nothanks365) or this repository. Compare both sources if verification fails. The release signature is separate from Windows Authenticode. The PowerShell files are unsigned and organizational policies still apply.

</details>

## Launch from ZIP

Keep the archive from the [latest release](https://github.com/triltalabs/NoThanks365/releases/latest) to launch offline.

1. [Download the ZIP](https://github.com/triltalabs/NoThanks365/releases/latest/download/NoThanks365.zip) and **extract all files**.
2. Double-click **`Start.cmd`** in the extracted folder. Choose **EN** or **RU**.
3. Check the actions you want and click **Review**. Windows stays unchanged until you click **Apply**.

The **by Trilta** link in the title bar opens [trilta.com](https://trilta.com/) in your browser when you click it. Use your usual Windows account. Personal settings require no administrator rights or commands. The app uses Windows PowerShell 5.1, included with Windows 11.

> [!TIP]
> **“The file is not digitally signed”?** Windows may mark files extracted from a browser download as coming from the internet. Check the source and code, then expand the steps below. You can use the copy you already downloaded.

<details>
<summary>How to start the app if RemoteSigned blocks it</summary>

The scripts in this version are unsigned. If you downloaded the ZIP from the [official repository](https://github.com/triltalabs/NoThanks365), reviewed the code and trust it, you can unblock just the files needed to start the app.

1. Open the folder containing `Start.cmd`. In File Explorer, enable **View → Show → File name extensions**.
2. Right-click **`NoThanks365.ps1`** and choose **Properties → General → Unblock → Apply → OK**.
3. Repeat for **`WindowsSetup.ps1`**. If a file has no Unblock option, continue to the next step.
4. Double-click **`Start.cmd`** again. To run diagnostics without opening the window, run `.\Start.cmd --check` from PowerShell in this folder.

Both files may have the download mark even if the error names only the first one. NoThanks365 never removes it automatically. If your organization restricts scripts, a signature is required (`AllSigned`), scripts are disabled (`Restricted`) or signature verification fails, stop and contact your administrator. Keep PowerShell protections enabled.

</details>

## Choose changes

**A check means “do this.”** On **Apps**, check the apps you want to **remove**. Pick a preset at the top of the window first, then adjust individual checkboxes. Choosing a preset again replaces all profile selections.

| Starting selection | What gets checked |
| --- | --- |
| **Settings only** · selected on opening | Start, File Explorer, suggestions, privacy, web search and the Widgets button. Keeps all apps and OneDrive. |
| **Default** | The same settings **plus app removal**, including Xbox, Game Bar, Gaming Services and unused OneDrive. |
| **Clear all** | Unchecks everything so you can pick individual actions. It leaves past changes in place. |

> [!WARNING]
> **Back up important data first.** App removal can erase settings, caches, projects and game saves. If you play Game Pass or Store games, uncheck **Xbox, Xbox Game Bar and Gaming Services** under Apps. If you use OneDrive, uncheck that too. Removal and recovery have only been tested in simulations.

**Example · Show file name extensions only**

Choose **Clear all → Extras → Show file name extensions**. Look for **Selected options — 1** at the bottom. All other settings and apps will stay as they are.

![One option selected under Extras. Click Review to see the plan](assets/options-en.png)

1. **Check the counts on the left.** Settings, Apps and Extras share one plan. Switching pages keeps your choices. Search filters only the current page and preserves hidden selections.
2. **Click Review.** Check the planned actions, warnings and skipped items. **Details** shows reasons for skips. To keep an app, choose **Back to options**, uncheck it under Apps and review again.
3. **Click Apply when the plan looks right.** For app removal, first check the confirmation box below the plan. If something changed since the preview, the app may ask you to review again.
4. Read the result, save your work and sign out and back in. Check Start, Win+E, the taskbar and **Settings → Apps → Installed apps**.

Each time you open the window, it starts with **Settings only**. The checkboxes show what you selected for this run, even if Windows already has those settings. To see what still needs changing, select the same items and click **Review**.

## Checklists

✅ Included in **Default** · ⚙️ Choose individually · 🛡️ Left alone

The middle column gives the group name for the command line. In the window you can select individual actions within a group. Windows may block or ignore a setting or reset it after an update.

### Settings

Both **Settings only** and **Default** select these actions.

| Action | Group | Limit or side effect |
| --- | --- | --- |
| ✅ Hide the Recommended section | `Start` | Pro and above, Windows 11 22H2 or later. Existing policies win. |
| ✅ Hide tips and suggested apps in Start | `Start` | On Home, only this Start setting applies. |
| ✅ Open This PC with Win+E | `Explorer` | Changes the starting view. |
| ✅ Hide Home in the sidebar | `Explorer` | Keeps pinned folders. |
| ✅ Hide Gallery in the sidebar | `Explorer` | Keeps photos and folders. |
| ✅ Skip the welcome screen after updates | `Offers` | Updates still run. |
| ✅ Stop “Finish setting up” reminders | `Offers` | Keeps account alerts. |
| ✅ Turn off Windows tips and tutorials | `Offers` | Applies to the Windows shell. |
| ✅ Hide suggested content in Settings | `Offers` | Covers several suggestion feeds. |
| ✅ Hide promoted apps in Share | `Offers` | Keeps the Share menu. |
| ✅ Silence notifications promoting services | `Offers` | Leaves other notification channels unchanged. |
| ✅ Block silent installs of suggested apps | `Offers` | Already installed apps are handled separately. |
| ✅ Hide search highlights | `Offers` | Local search stays available. |
| ✅ Hide lock screen tips and overlays | `Offers` | Keeps the background. |
| ✅ Turn off the advertising ID for apps | `Privacy` | Turning it back on may generate a new ID. |
| ✅ Stop personalized offers based on diagnostics | `Privacy` | Other ads may still appear. |
| ✅ Limit sharing of typing and handwriting samples | `Privacy` | Keeps input methods. |
| ✅ Limit Windows diagnostics to required data | `Privacy` | Pro and above. Required data still goes to Microsoft. |
| ✅ Limit web results in Start | `Bing` | Build-dependent. **File Explorer also stops saving search queries.** |
| ✅ Hide the taskbar Widgets button | `Widgets` | Skips `TaskbarDa` if protected. The board can still run. |

### Apps

**Default** preselects app removal. **Settings only** leaves this page unchecked. To remove just OneDrive, choose **Clear all → Apps**, check only OneDrive, then review the plan.

| Action | Group | Limit or side effect |
| --- | --- | --- |
| ✅ Remove the Copilot app | `Copilot` | Only `Microsoft.Copilot`. |
| ✅ Remove MSN News | `News` | Leaves the Widgets board alone. |
| ✅ Remove MSN Weather | `News` | Weather widgets are handled separately. |
| ✅ Remove Clipchamp | `Clipchamp` | Back up projects first. |
| ✅ Remove selected preinstalled games | `Games` | Only the titles below. Local saves are at risk. |
| ✅ Remove Xbox where allowed | `Xbox` | Keep `Microsoft.GamingApp` for Game Pass. |
| ✅ Remove Xbox Game Bar where allowed | `Xbox` | Win+G and Game Bar recording will stop working. |
| ✅ Remove the Gaming Services package for this profile | `GamingServices` | Some Xbox, Game Pass and Store games may stop installing or launching. Shared services can remain. |
| ✅ Uninstall an unused OneDrive sync client | `OneDrive` | Only a per-user installation with no signs of use. |

**Games** · Microsoft Solitaire Collection, Candy Crush Saga, Candy Crush Soda Saga, March of Empires (both editions), Disney Magic Kingdoms, Bubble Witch 3 Saga, FarmVille 2 Country Escape, Asphalt 8 and Asphalt 9 (Legends).

<details>
<summary>Why an app might be skipped and what removal can affect</summary>

**Store apps.** Prefer a fresh profile before opening any apps. The script matches exact AppX package family names for the current user. It leaves packages provisioned for new users alone. It skips removal if App Installer or WinGet is unavailable or if it detects app data in LocalState, RoamingState, LocalCache, Settings or SystemAppData. Even unused apps may have files there. Detection can miss data elsewhere. **Settings, caches, projects and game saves may be lost.**

**Xbox.** `Xbox` targets only `Microsoft.GamingApp` and `Microsoft.XboxGamingOverlay`. Protected packages stay installed. After Game Bar removal, a game or keyboard shortcut may trigger a prompt for an app to open `ms-gamingoverlay`.

**Gaming Services.** The script requests removal of `Microsoft.GamingServices` only for this account and verifies that the package disappears from this profile. Windows manages the shared services and may remove them with the last user registration. If Windows refuses, the script never retries for all users. Restoring the package may require administrator approval in the [Microsoft Store](https://apps.microsoft.com/detail/9MWPM2CQNLHN). Check that your games launch after recovery.

**OneDrive.** The script uses the Microsoft-signed Windows installer with `/uninstall`. It skips removal if it detects a shared installation, a linked account, OneDrive files or redirected folders, or if it cannot verify the client’s status. It never manually deletes OneDrive folders. If you have ever used sync here, leave `OneDrive` out.

</details>

### Extras

| Action | Group | Limit or side effect |
| --- | --- | --- |
| ⚙️ Stop reopening restartable apps at sign-in | `Login` | Startup apps still run. |
| ⚙️ Show file extensions | `Work` | Names on disk stay the same. |
| ⚙️ Add End task to the taskbar menu | `Work` | Using it can discard unsaved work. |
| ⚙️ Hide sync provider notifications in Explorer | `QuietSync` | May also hide useful messages. |

### Device

This page starts empty and has its own plan. Check the policies you want, choose **Open as admin** and approve the Windows prompt. Only your device policy selections carry over to the new window. If already elevated, stay in the current window. Click **Review**, then **Apply**. These changes affect everyone using this PC. Supported editions are Windows 11 Pro, Enterprise, Education and IoT Enterprise.

| Action | Group | Limit or side effect |
| --- | --- | --- |
| ⚙️ Disable the Widgets board and feed | `Device` | All users. Requires admin rights. |
| ⚙️ Block publishing user activities | `Device` | Does not erase earlier activity. |
| ⚙️ Block cloud upload of activity history | `Device` | Applies across this PC. |
| ⚙️ Limit device diagnostics to required data | `Device` | Keeps required reporting. |
| ⚙️ Block web results in Windows Search | `Device` | Enterprise, Education and IoT Enterprise only. |

### Recall

| Action | Group | Limit or side effect |
| --- | --- | --- |
| ⚙️ Block future Recall snapshots | `Recall` | **Windows permanently deletes existing snapshots.** |

> [!CAUTION]
> **Undo cannot bring back deleted snapshots.** To keep them, leave this page unchecked and [pause capture in Windows](https://support.microsoft.com/en-us/windows/privacy/privacy-and-control-over-your-recall-experience).
>
> Recall has a separate plan, initially empty. Select the action and click **Review**. To proceed, check the separate consent box for deleting snapshots and click **Apply**. Recall stays installed. The policy applies to the current account on Windows 11 24H2 build 26100.3915 or later, Pro and above.

### What stays in place

| Area | Components left alone |
| --- | --- |
| 🛡️ Protection | Microsoft Defender, Windows Firewall, SmartScreen, UAC, Windows Update |
| 🛡️ Windows components | Indexing, Microsoft Store, App Installer, WinGet, WebView2. The script never disables or deletes services manually. |
| 🛡️ Development and networking | Git, VPN, SSH, network adapters and DNS |
| 🛡️ Virtualization | WSL 2, VMware, Docker, Hyper-V |
| 🛡️ Games and launchers | Steam, Battle.net, other third-party launchers, anti-cheat software, Windows Game Mode and Xbox Identity Provider |
| 🛡️ Everyday apps | Calculator, Notepad, Paint, Photos, Snipping Tool, Terminal, Quick Assist |

## Undo

**To bring back just Gallery** and keep your other changes, open `Start.cmd` on the same PC under the same Windows account.

1. On **Settings**, click **Undo**. The list shows changes you can still undo from previous runs. All switches start off, regardless of the boxes checked on the setup pages.
2. Search for **Gallery** and turn on only that switch. Choosing an item leaves Windows unchanged.
3. Click **Review**. Check that the plan lists only Gallery, then click **Undo changes**. Reopen File Explorer. If Gallery is still hidden, sign out and back in.

![Undo selection with only Gallery enabled](assets/undo-en.png)

- **Multiple items.** Turn on individual switches or click **Select all**. To restore only settings, leave apps and OneDrive off. Unselected changes stay in history.
- **Search.** **Select matches** turns on visible items and leaves the rest as you chose them. **Review** includes every selection, even those hidden by the filter. **Clear all** resets the entire selection.
- **Device policies** — open **Device** as the same administrator who applied them. Click **Undo** for a separate list. The Recall policy appears in your personal history.
- **Older journals** — you can use them with this version. After a partial undo, keep using this version or a newer one.
- **Close records only** means the app will keep a setting you already restored or changed manually. Confirmation retires the selected record from the undo list. The same applies to apps already installed.

| Item | What Undo can restore |
| --- | --- |
| Registry | Restores prior values and removes entries that were absent. Preserves later changes that differ from the script’s values. Empty keys can remain. |
| Store apps | Tries local registration first, then WinGet from the Microsoft Store. If you need to accept terms or install manually, copy the link shown into a browser, install the app in the Store and retry Undo. Internet access may be required. Availability and versions can change. |
| OneDrive | Tries to reinstall the client if it is still missing after removal. If setup is unavailable, install the [desktop client](https://support.microsoft.com/en-us/onedrive/reinstall-onedrive) and retry Undo. |
| User data | **No recovery of files, app settings, projects, game saves, Recall snapshots, account sign-in or sync choices.** |

If the installation or rollback stops midway, some changes may remain. Keep the journals, fix the reported issue and review **Undo** again. The journals contain machine and user identifiers. Keep them private and leave these folders intact.

- **Your account** — `%LOCALAPPDATA%\WindowsSetup\Backups`
- **Device** — `%ProgramFiles%\NoThanks365\Device`

## PowerShell

<details>
<summary>Command line, groups and simulated tests</summary>

Run these commands from the extracted folder in 64-bit Windows PowerShell 5.1. For PowerShell 7, replace `powershell.exe` with `pwsh`. Add `-Language en` or `-Language ru` to choose a language and `-Verbose` to see registry targets. `RemoteSigned` applies only to the launched process.

**The command line and the window start with different selections.** Running `WindowsSetup.ps1` without arguments previews `Default`. `-Mode Apply` without groups includes app removal. Select `-Groups` explicitly to replace that list.

- `Default` = `Start,Explorer,Offers,Privacy,Bing,Widgets,Apps,OneDrive`
- `Apps` = `Copilot,News,Clipchamp,Games,Xbox,GamingServices`

**List groups and preview Default**

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode List
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Preview
```

**Keep all apps** · Review the first command’s output before running the second.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Preview -Groups "Start,Explorer,Offers,Privacy,Bing,Widgets"
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Apply -Groups "Start,Explorer,Offers,Privacy,Bing,Widgets"
```

`-Groups "Start,Explorer"` limits changes to Start and File Explorer. `-Groups "Default,Work"` adds Work to the full profile. To keep Xbox, Game Bar and Gaming Services while applying the other defaults, use `-Groups "Start,Explorer,Offers,Privacy,Bing,Widgets,Copilot,News,Clipchamp,Games,OneDrive"`. Always use the same group list for preview and application.

For `Preview` and `Apply`, use `-Items` to narrow down a group. For example, `-Groups Work -Items Extensions` selects just the file extension setting.

**Apply Default including app removal**

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Apply
```

**Undo selected changes** · List active IDs for your account using the `PlanItems` property.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -Command "(& .\WindowsSetup.ps1 -Mode History -PassThru).PlanItems"
```

If the list includes `Gallery`, preview its rollback with `-WhatIf`, then run the second command. Omit `-Groups` for personal changes.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo -Items Gallery -WhatIf
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo -Items Gallery
```

**Full account rollback** · Without `-Items`, Undo selects all active changes for the current account.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo -WhatIf
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo
```

To restore all profile settings without reinstalling apps or OneDrive, add `-SettingsOnly` to both full rollback commands.

**Device policies** · Use the same elevated account for both operations. `ConnectedSearchUseWeb` applies only to Enterprise, Education and IoT Enterprise. `AllowTelemetry=1` retains required Windows diagnostics. Other software has its own settings.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Preview -Groups Device
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Apply -Groups Device
```

**Undo device policies** · In the same elevated shell, use `-Groups Device` for both History and Undo. To select individual policies, add `-Items` with their IDs to both commands below.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo -Groups Device -WhatIf
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo -Groups Device
```

**Recall is separate.** Applying `-Groups Recall -AllowRecallSnapshotDeletion` sets the current user’s `DisableAIDataAnalysis=1` policy. **Windows permanently deletes existing snapshots.** Undo restores only the policy.

**Simulated tests** · Choose the command for your shell. These tests simulate the registry, Store apps and OneDrive. Verify real changes in a disposable Windows 11 VM before relying on recovery.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Test-WindowsSetup.ps1
pwsh -NoProfile -ExecutionPolicy RemoteSigned -File .\Test-WindowsSetup.ps1
```

On Windows, run the separate UI test to exercise buttons and checkboxes with simulated system actions.

```powershell
powershell.exe -STA -NoProfile -ExecutionPolicy RemoteSigned -File .\Test-NoThanks365.ps1
```

To test startup from an extracted ZIP, use a local checkout on NTFS without enforced Group Policy. The test marks temporary files as internet downloads and calls `Start.cmd --check`. It leaves Windows settings and the original files unchanged.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Test-Launcher.ps1
```

</details>

<details>
<summary>References</summary>

- [Start](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-start#hiderecommendedsection) · [Widgets](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-newsandinterests#allownewsandinterests) · [Web results](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-search#donotusewebresults) · [Explorer search history](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-windowsexplorer#disablesearchboxsuggestions)
- [Diagnostics](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-system#allowtelemetry) · [Privacy and activities](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-privacy) · [Recall snapshot deletion](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#disableaidataanalysis)
- [Remove-AppxPackage](https://learn.microsoft.com/en-us/powershell/module/appx/remove-appxpackage) · [Add-AppxPackage](https://learn.microsoft.com/en-us/powershell/module/appx/add-appxpackage) · [WinGet install](https://learn.microsoft.com/en-us/windows/package-manager/winget/install)
- [OneDrive installation scope](https://learn.microsoft.com/en-us/sharepoint/per-machine-installation) · [Deployment switches](https://learn.microsoft.com/en-us/sharepoint/deploy-on-windows) · [Uninstall](https://support.microsoft.com/en-us/onedrive/turn-off-disable-or-uninstall-onedrive) · [Reinstall](https://support.microsoft.com/en-us/onedrive/reinstall-onedrive)
- [WinUtil](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/tweaks.json) · [Win11Debloat](https://github.com/Raphire/Win11Debloat/blob/3d9cf0438b3a9e09cf2d86bd78e9cc974913a1d3/Regfiles/Disable_Windows_Suggestions.reg) · [Sophia Script](https://github.com/farag2/Sophia-Script-for-Windows/blob/e5f22e74d102d3653c27351e166dbadafc5e73a5/src/Sophia_Script_for_Windows_11/Module/Sophia.psm1)

</details>
