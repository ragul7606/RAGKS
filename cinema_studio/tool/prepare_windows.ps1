$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot\..
Write-Host 'Preparing RAGKS Studio Windows desktop runner...' -ForegroundColor Cyan
flutter config --enable-windows-desktop
flutter create --platforms=windows .
if (!(Test-Path 'windows\runner\resources\app_icon.ico')) {
  Write-Host 'Flutter generated the Windows runner. Set the app icon at windows/runner/resources/app_icon.ico.' -ForegroundColor Yellow
}
flutter pub get
Write-Host 'Windows runner prepared. Ensure ffmpeg.exe is on PATH before running exports.' -ForegroundColor Green
