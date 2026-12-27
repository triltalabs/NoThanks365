English | [Русский](README.ru.md)

# NoThanks365

[Download ZIP](https://github.com/dimonbaly/NoThanks365/archive/refs/heads/main.zip) · [MIT license](LICENSE) · [Русская версия](README.ru.md)

Windows 11 keeps asking if you'd like to finish setting up your PC. You did. This PowerShell script helps it get the message.

Choose which suggestions to silence and which File Explorer shortcuts to hide. Running the script without arguments only previews changes.

> [!WARNING]
> **The default profile attempts to uninstall an unused OneDrive sync client.** To keep it, use `-Groups "Start,Explorer,Offers"` for both preview and application.
>
> Applying changes, uninstalling or reinstalling OneDrive and rolling back on a real Windows 11 PC have yet to be verified. Back up important data separately. Try a disposable Windows 11 VM first.

## Quick start

Extract the project, review [WindowsSetup.ps1](WindowsSetup.ps1), then open a regular **64-bit Windows PowerShell 5.1 or PowerShell 7** window in its folder. Use the account you want to configure. No extra modules are required.

Start with these read-only commands. `Preview` shows proposed changes and `List` shows every option.

```powershell
# Windows PowerShell 5.1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Preview
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode List

# PowerShell 7
pwsh -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Preview -Language en
```

You can replace `powershell.exe` with `pwsh` in the examples below. `RemoteSigned` applies only to that process. If Windows blocks a downloaded script, check its source, contents and your organization's policies before proceeding.

**To keep OneDrive**, run the first command, review the plan, then run the second.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Preview -Groups "Start,Explorer,Offers"
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Apply -Groups "Start,Explorer,Offers"
```

**To apply the default profile, including the OneDrive check**, run this command instead.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Apply
```

Use `-Verbose` to inspect registry targets. Messages appear in Russian on Russian-language systems and English elsewhere. Override this with `-Language en` or `-Language ru`. Group names and command options stay in English.

## What changes

`Default` includes `Start,Explorer,Offers,OneDrive`. That covers 17 of 22 per-user registry settings (DWORDs) and one separate installer action. An explicit group list replaces the default. Use `-Groups "Default,Login"` to add Login.

| Group | Preferences | What it does |
| --- | --- | --- |
| Start | 2 | Hides tips and suggested apps. Tries to hide the entire Recommended section on supported editions. |
| Explorer | 3 | Opens This PC with Win+E. Hides Home and Gallery in the navigation pane. Your files and photos stay where they are. |
| Offers | 4 | Suppresses the post-update welcome screen, finish-setup prompts, Windows tips and onboarding hints. |
| Offers | 4 | Reduces suggested content in Settings through four separate switches. |
| Offers | 4 | Hides promoted apps in Share, service promotions and Search highlights. Asks Windows to stop silently installing suggested apps. |
| Login | 1 | Stops Windows from reopening restartable apps at sign-in. Regular startup apps still run. |
| Work | 2 | Shows file extensions and adds End task to the taskbar menu. Using End task can discard unsaved work. |
| Bing | 1 | Requests local search results without Bing. Some Windows builds ignore this preference. |
| QuietSync | 1 | Hides sync provider notifications in Explorer, including potentially useful ones. |

All three Offers rows apply together. Hiding the entire Recommended section requires Windows 11 22H2 or later on Pro, Enterprise, Education or IoT Enterprise. On Home, Start only turns off tips and app suggestions.

The script skips inaccessible values, unexpected registry types and existing Start policies. It leaves Defender, Windows Update, services, indexing and virtualization alone. No speedup is guaranteed.

### OneDrive

Use `-Groups OneDrive` to preview just this action. Removal requires a per-user installation and the Microsoft-signed OneDrive installer supplied with Windows. The script skips removal if it detects an account, OneDrive files, redirected folders or a shared installation, or if it can't determine the client's status. It never manually deletes OneDrive folders or files. Detection is conservative and may skip an unused client. If you have ever used sync on this PC, exclude this group and review your local and online files first.

The installer runs last, using `OneDriveSetup.exe /uninstall`. If it fails, preferences already applied stay in place. Check `-Mode Undo -WhatIf` before retrying. Windows may require internet access for installation. If the system installer is unavailable, use [Microsoft's desktop client](https://support.microsoft.com/en-us/onedrive/reinstall-onedrive), then repeat Undo.

If the client is still missing after removal by the script, Undo attempts to reinstall it using `OneDriveSetup.exe /silent`. It cannot restore a specific version, sign you in, recreate sync choices or recover files.

## Verify and undo

After applying, review any warnings, save your work, sign out and sign back in. Check Start, press Win+E and look under **Settings → Apps → Installed apps** for OneDrive. Repeat the same preview to spot differences. A verified registry write doesn't guarantee a visible change, and Windows updates can reset preferences.

To undo **all active batches**, use the same PC and Windows account. Undo cannot target individual groups. Preview the rollback first.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo -WhatIf
```

If the plan looks right, run Undo.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\WindowsSetup.ps1 -Mode Undo
```

The script saves original values before writing. Undo restores those values, removes entries that were absent and preserves later edits that differ from what the script wrote. Empty registry keys can remain. Sign out and back in to verify the result.

Keep `%LOCALAPPDATA%\WindowsSetup\Backups` intact and private. Its journals identify the machine and account. If a run is interrupted, preview Undo first. If restoration fails, keep the journals, resolve the reported problem and retry Undo.

## Run the simulated tests

The standalone suite uses a simulated registry and OneDrive client. Run it in either shell.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Test-WindowsSetup.ps1
pwsh -NoProfile -ExecutionPolicy RemoteSigned -File .\Test-WindowsSetup.ps1
```

## References

- [Microsoft Start policy and edition matrix](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-start#hiderecommendedsection)
- Microsoft OneDrive [installation scope](https://learn.microsoft.com/en-us/sharepoint/per-machine-installation), [deployment switches](https://learn.microsoft.com/en-us/sharepoint/deploy-on-windows), [uninstall](https://support.microsoft.com/en-us/onedrive/turn-off-disable-or-uninstall-onedrive) and [reinstallation](https://support.microsoft.com/en-us/onedrive/reinstall-onedrive)
- [WinUtil 26.12.13 preference definitions](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/tweaks.json)
- [Win11Debloat suggestion settings](https://github.com/Raphire/Win11Debloat/blob/3d9cf0438b3a9e09cf2d86bd78e9cc974913a1d3/Regfiles/Disable_Windows_Suggestions.reg)
- [Sophia Script user preferences](https://github.com/farag2/Sophia-Script-for-Windows/blob/e5f22e74d102d3653c27351e166dbadafc5e73a5/src/Sophia_Script_for_Windows_11/Module/Sophia.psm1)
