English | [Русский](README.ru.md)

# NoThanks365

[Download ZIP](https://github.com/dimonbaly/NoThanks365/archive/refs/heads/main.zip) · [MIT license](LICENSE) · [Quick start](#quick-start) · [Undo](#undo)

Windows 11 would like to finish setting up your PC. You already did. **Run without arguments to preview changes.**

> [!WARNING]
> **Default can remove Store apps including Xbox, Game Bar and Gaming Services, plus the OneDrive sync client.** Use the [settings-only profile](#keep-all-apps) to keep them. Removal can erase local app data and break Game Pass games. Removal and recovery have only been tested in simulations. Back up your work before applying changes.

## Included in Default

`Default` = `Start,Explorer,Offers,Privacy,Bing,Widgets,Apps,OneDrive`. The script targets the current user. See the Gaming Services caveat below.

✅ Included in `Default` · ⚙️ Opt-in · 🛡️ Left alone

A check mark means an action is included in the plan. Results depend on Windows version, permissions and app state.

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

### App removal

`Apps` includes `Copilot`, `News`, `Clipchamp`, `Games`, `Xbox` and `GamingServices`. Each group can be selected separately. `OneDrive` is independent.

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

## Optional changes

| Action | Group | Limit or side effect |
| --- | --- | --- |
| ⚙️ Stop reopening restartable apps at sign-in | `Login` | Startup apps still run. |
| ⚙️ Show file extensions | `Work` | Names on disk stay the same. |
| ⚙️ Add End task to the taskbar menu | `Work` | Using it can discard unsaved work. |
| ⚙️ Hide sync provider notifications in Explorer | `QuietSync` | May also hide useful messages. |
| ⚙️ Disable the Widgets board and feed | `Device` | All users. Requires admin rights. |
| ⚙️ Block publishing user activities | `Device` | Does not erase earlier activity. |
| ⚙️ Block cloud upload of activity history | `Device` | Applies across this PC. |
| ⚙️ Limit device diagnostics to required data | `Device` | Keeps required reporting. |
| ⚙️ Block web results in Windows Search | `Device` | Enterprise, Education and IoT Enterprise only. |
| ⚙️ Block future Recall snapshots | `Recall` | **Windows permanently deletes existing snapshots.** |

`Device` applies to the whole PC on Windows 11 Pro, Enterprise, Education and IoT Enterprise. Run it separately as administrator. `Recall` requires a separate, explicit decision.

## What stays in place

| Area | Components left alone |
| --- | --- |
| 🛡️ Protection | Microsoft Defender, Windows Firewall, SmartScreen, UAC, Windows Update |
| 🛡️ Windows components | Indexing, Microsoft Store, App Installer, WinGet, WebView2. The script never disables or deletes services manually. |
| 🛡️ Development and networking | Git, VPN, SSH, network adapters and DNS |
| 🛡️ Virtualization | WSL 2, VMware, Docker, Hyper-V |
| 🛡️ Games and launchers | Steam, Battle.net, other third-party launchers, anti-cheat software, Windows Game Mode and Xbox Identity Provider |
| 🛡️ Everyday apps | Calculator, Notepad, Paint, Photos, Snipping Tool, Terminal, Quick Assist |

## Quick start

Extract the ZIP and review [WindowsSetup.ps1](WindowsSetup.ps1). Open a regular 64-bit PowerShell window in its folder under your own account. Windows PowerShell 5.1 comes with Windows 11. For PowerShell 7, replace `powershell.exe` with `pwsh`.

`List` shows the available options. `Preview` checks your PC without applying changes. Add `-Verbose` to see registry targets.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode List
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Preview
```

Messages appear in Russian on Russian-language systems and in English elsewhere. Use `-Language en` or `-Language ru` to override. `RemoteSigned` applies only to this process. If Windows blocks the script, verify the download and your organization’s policies.

### Keep all apps

Run the first command, review the plan, then run the second. Both exclude `Apps` and `OneDrive`.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Preview -Groups "Start,Explorer,Offers,Privacy,Bing,Widgets"
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Apply -Groups "Start,Explorer,Offers,Privacy,Bing,Widgets"
```

`-Groups` replaces the default selection. Use `-Groups "Start,Explorer"` for just Start and File Explorer or `-Groups "Default,Work"` to add Work to the full profile. Use the same groups for preview and application.

**Keeping Xbox for Game Pass?** Replace the group list in both commands with `-Groups "Start,Explorer,Offers,Privacy,Bing,Widgets,Copilot,News,Clipchamp,Games,OneDrive"` to keep Xbox, Game Bar and Gaming Services. The `Default` and `Apps` shortcuts include both `Xbox` and `GamingServices`.

### Apply Default with app removal

**Store apps.** Prefer a fresh profile before opening any apps. The script matches exact AppX package family names for the current user. It leaves packages provisioned for new users alone. It skips removal if App Installer or WinGet is unavailable or if it detects app data in LocalState, RoamingState, LocalCache, Settings or SystemAppData. Even unused apps may have files there. Detection can miss data elsewhere. **Settings, caches, projects and game saves may be lost.**

**Xbox.** `Xbox` targets only `Microsoft.GamingApp` and `Microsoft.XboxGamingOverlay`. Protected packages stay installed. After Game Bar removal, a game or keyboard shortcut may trigger a prompt for an app to open `ms-gamingoverlay`.

**Gaming Services.** The script requests removal of `Microsoft.GamingServices` only for this account and verifies that the package disappears from this profile. Windows manages the shared services and may remove them with the last user registration. If Windows refuses, the script never retries for all users. Restoring the package may require administrator approval in the [Microsoft Store](https://apps.microsoft.com/detail/9MWPM2CQNLHN). Check that your games launch after recovery.

**OneDrive.** The script uses the Microsoft-signed Windows installer with `/uninstall`. It skips removal if it detects a shared installation, a linked account, OneDrive files or redirected folders, or if it cannot verify the client’s status. It never manually deletes OneDrive folders. If you have ever used sync here, leave `OneDrive` out.

If the default preview matches what you want, apply it.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Apply
```

### Device policies

Open a separate elevated shell. Review the first command’s output before running the second. `ConnectedSearchUseWeb` applies only to Enterprise, Education and IoT Enterprise. `AllowTelemetry=1` limits Windows to required diagnostic data. Third-party apps have their own settings.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Preview -Groups Device
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Apply -Groups Device
```

### Recall

> [!CAUTION]
> **Windows permanently deletes existing Recall snapshots.** To keep them, leave this group out and use [Recall settings](https://support.microsoft.com/en-us/windows/privacy/privacy-and-control-over-your-recall-experience) to pause capture.
>
> Only an explicit `-Groups Recall -AllowRecallSnapshotDeletion` selection during Apply requests this change. It sets the current user’s `DisableAIDataAnalysis=1` policy on Windows 11 24H2 build 26100.3915 or later, Pro and above. Recall stays installed. The regular Undo command restores only the policy.

## Verify the result

Review warnings, save your work, sign out and sign back in. Check Start, Win+E, the taskbar and **Settings → Apps → Installed apps**. Repeat Preview with the same groups. Windows can ignore a registry value or reset it after an update. Protected values are skipped. Performance gains are not guaranteed.

## Undo

Use the same account on the same PC. First preview Undo with `-WhatIf`, then run the second command to undo **all changes still tracked for your account**. Earlier changes may remain after an installer failure. Check the rollback plan before retrying.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo -WhatIf
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo
```

**For Device only**, use the original administrator account in an elevated shell. The device journal is separate.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo -Groups Device -WhatIf
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo -Groups Device
```

| Item | What Undo can restore |
| --- | --- |
| Registry | Restores prior values and removes entries that were absent. Preserves later changes that differ from the script’s values. Empty keys can remain. |
| Store apps | Tries local registration first, then WinGet with the `msstore` source. You may need internet access and may be asked to accept Store terms. Availability and versions can change. |
| OneDrive | If the client removed by the script is still missing, tries `OneDriveSetup.exe /silent`. If setup is unavailable, install the [desktop client](https://support.microsoft.com/en-us/onedrive/reinstall-onedrive) and retry Undo. |
| User data | **No recovery of files, app settings, projects, game saves, Recall snapshots, account sign-in or sync choices.** |

Keep the profile journals in `%LOCALAPPDATA%\WindowsSetup\Backups` and the machine policy journals in `%ProgramFiles%\NoThanks365\Device` intact. They contain machine and user identifiers. Keep them private. If interrupted, preview Undo. If recovery fails, keep the journals, resolve the reported problem and retry. Sign out and back in to verify the result.

## Simulated tests

Run either command. The suite simulates the registry, Store apps and OneDrive. Applying changes and recovering on real Windows 11 installations remain unverified. Try a disposable VM first.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Test-WindowsSetup.ps1
pwsh -NoProfile -ExecutionPolicy RemoteSigned -File .\Test-WindowsSetup.ps1
```

## References

- [Start](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-start#hiderecommendedsection) · [Widgets](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-newsandinterests#allownewsandinterests) · [Web results](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-search#donotusewebresults) · [Explorer search history](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-windowsexplorer#disablesearchboxsuggestions)
- [Diagnostics](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-system#allowtelemetry) · [Privacy and activities](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-privacy) · [Recall snapshot deletion](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#disableaidataanalysis)
- [Remove-AppxPackage](https://learn.microsoft.com/en-us/powershell/module/appx/remove-appxpackage) · [Add-AppxPackage](https://learn.microsoft.com/en-us/powershell/module/appx/add-appxpackage) · [WinGet install](https://learn.microsoft.com/en-us/windows/package-manager/winget/install)
- [OneDrive installation scope](https://learn.microsoft.com/en-us/sharepoint/per-machine-installation) · [Deployment switches](https://learn.microsoft.com/en-us/sharepoint/deploy-on-windows) · [Uninstall](https://support.microsoft.com/en-us/onedrive/turn-off-disable-or-uninstall-onedrive) · [Reinstall](https://support.microsoft.com/en-us/onedrive/reinstall-onedrive)
- [WinUtil](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/tweaks.json) · [Win11Debloat](https://github.com/Raphire/Win11Debloat/blob/3d9cf0438b3a9e09cf2d86bd78e9cc974913a1d3/Regfiles/Disable_Windows_Suggestions.reg) · [Sophia Script](https://github.com/farag2/Sophia-Script-for-Windows/blob/e5f22e74d102d3653c27351e166dbadafc5e73a5/src/Sophia_Script_for_Windows_11/Module/Sophia.psm1)
