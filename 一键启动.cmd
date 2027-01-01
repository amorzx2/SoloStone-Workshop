@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "SS11_DIR=%~dp0."
if exist "%~dp0Workshop\QuickStart.cs" set "SS11_DIR=%~dp0Workshop"
set "SS11_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "SS11_PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%SS11_PS%" goto missing
set "SS11_LOAD=$ErrorActionPreference='Stop'; $src=[IO.Path]::Combine($env:SS11_DIR,'QuickStart.cs'); $bytes=[IO.File]::ReadAllBytes($src); $sha=[Security.Cryptography.SHA256]::Create(); $digest=[BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-',''); $sha.Dispose(); if($digest -ne 'A25EC655C695C10DD46462DE6A87749E6C43DCB2B90C2756563875185A5F34A4'){throw 'QuickStart.cs SHA256 mismatch. Please extract the complete download again.'}; Add-Type -TypeDefinition ([Text.Encoding]::UTF8.GetString($bytes)) -ReferencedAssemblies 'System.dll','System.Core.dll','System.Drawing.dll','System.Windows.Forms.dll','System.Web.Extensions.dll','System.IO.Compression.dll','System.IO.Compression.FileSystem.dll';"
if /i "%~1"=="--check" goto check
start "" "%SS11_PS%" -NoProfile -NoLogo -STA -WindowStyle Hidden -Command "try { %SS11_LOAD% [SoloStoneWorkshop.QuickStart]::Run($env:SS11_DIR,$false) }catch{Add-Type -AssemblyName System.Windows.Forms; [void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message,'SoloStone Workshop 1.1.1');exit 1}"
exit /b %errorlevel%
:check
"%SS11_PS%" -NoProfile -NoLogo -STA -NonInteractive -Command "%SS11_LOAD% [SoloStoneWorkshop.QuickStart]::Check($env:SS11_DIR)"
exit /b %errorlevel%
:missing
echo Windows PowerShell 5.1 x64 is required.
pause
exit /b 1
