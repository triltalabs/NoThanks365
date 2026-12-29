@echo off
setlocal DisableDelayedExpansion
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if defined PROCESSOR_ARCHITEW6432 set "PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
rem Use inbox Windows PowerShell modules, even when called from a PowerShell 7 host.
set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules"
set "NT365_ROOT=%~dp0"
if not exist "%~dp0assets\start.json" (
    echo NoThanks365 needs assets\start.json. Extract all files from the ZIP into one folder.
    set "rc=2"
    goto finish
)

rem Diagnose downloaded scripts before trying to run either one. Never remove zone marks.
rem Pass the directory as data so quotes and shell characters cannot become PowerShell code.
"%PS%" -NoLogo -NoProfile -NonInteractive -Command ^
  "$ErrorActionPreference='Stop'; $root=$env:NT365_ROOT;" ^
  "$lang=if ($PSUICulture -like 'ru*' -or $PSCulture -like 'ru*') { 'ru' } else { 'en' };" ^
  "$msg=(Get-Content -LiteralPath ($root+'assets\start.json') -Raw -Encoding UTF8 | ConvertFrom-Json).$lang;" ^
  "$scripts=@('NoThanks365.ps1','WindowsSetup.ps1');" ^
  "$missing=@(($scripts + 'NoThanks365.xaml') | Where-Object { -not (Test-Path -LiteralPath ($root+$_) -PathType Leaf) });" ^
  "if ($missing.Count) { Write-Host $msg.missing ($missing -join ', '); exit 2 };" ^
  "$policy=Get-ExecutionPolicy -List | Where-Object { $_.ExecutionPolicy -ne 'Undefined' } | Select-Object -First 1;" ^
  "if ($policy.ExecutionPolicy -in 'Restricted','AllSigned') { Write-Host $msg.policy $policy.Scope $policy.ExecutionPolicy; exit 3 };" ^
  "$blocked=foreach ($name in $scripts) {" ^
  "  $path=$root+$name; $zone=Get-Content -LiteralPath $path -Stream Zone.Identifier -ErrorAction SilentlyContinue;" ^
  "  if ($zone -match '^\s*ZoneId\s*=\s*4\s*$') { Write-Host $msg.restricted $name; exit 4 };" ^
  "  if ($zone -match '^\s*ZoneId\s*=\s*3\s*$') {" ^
  "    $status=(Get-AuthenticodeSignature -LiteralPath $path).Status;" ^
  "    if ($status -eq 'NotSigned') { $name } elseif ($status -ne 'Valid') { Write-Host $msg.invalid $name $status; exit 4 }" ^
  "  }" ^
  "};" ^
  "if ($blocked) {" ^
  "  Write-Host $msg.blocked ($blocked -join ', ');" ^
  "  if ($policy.Scope -in 'MachinePolicy','UserPolicy') { Write-Host $msg.managed; exit 3 };" ^
  "  Write-Host $msg.help; exit 5" ^
  "}; exit 0"
set "rc=%errorlevel%"
if not "%rc%"=="0" goto finish
if /i "%~1"=="--check" exit /b 0

"%PS%" -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0NoThanks365.ps1"
set "rc=%errorlevel%"
:finish
if /i "%~1"=="--check" exit /b %rc%
if "%rc%"=="0" exit /b 0
if "%rc%"=="1" echo NoThanks365 could not start. See the error above and README.md or README.ru.md.
pause
exit /b %rc%
