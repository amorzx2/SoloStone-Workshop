@echo off
setlocal
set "pwsh=%ProgramFiles%\PowerShell\7\pwsh.exe"
if not exist "%pwsh%" for %%P in (pwsh.exe) do set "pwsh=%%~$PATH:P"
if not exist "%pwsh%" (
    echo Please install PowerShell 7.4 or later for Windows x64, or see README.md.
    pause
    exit /b 1
)
"%pwsh%" -NoLogo -NoProfile -File "%~dp0Workshop.ps1" -Action Menu
set "result=%errorlevel%"
if not "%result%"=="0" echo Operation stopped. See the message above and README.md.
pause
exit /b %result%
