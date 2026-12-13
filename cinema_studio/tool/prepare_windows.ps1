$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot\..
Write-Host 'Preparing RAGKS Studio Windows desktop runner...' -ForegroundColor Cyan
flutter config --enable-windows-desktop
flutter create --platforms=windows .
$iconPath = Join-Path (Get-Location) 'windows\runner\resources\app_icon.ico'
Add-Type -AssemblyName System.Drawing
$bitmap = New-Object System.Drawing.Bitmap 256, 256
$graphics = [System.Drawing.Graphics]::FromImage($bitmap)
$graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$graphics.Clear([System.Drawing.Color]::FromArgb(13, 15, 20))
$gold = [System.Drawing.Color]::FromArgb(218, 165, 62)
$pen = New-Object System.Drawing.Pen($gold, 10)
$graphics.DrawRoundedRectangle 2>$null
$graphics.DrawRectangle($pen, 18, 18, 220, 220)
$font = New-Object System.Drawing.Font('Arial', 150, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::WhiteSmoke)
$format = New-Object System.Drawing.StringFormat
$format.Alignment = [System.Drawing.StringAlignment]::Center
$format.LineAlignment = [System.Drawing.StringAlignment]::Center
$graphics.DrawString('R', $font, $brush, (New-Object System.Drawing.RectangleF(0, 0, 256, 256)), $format)
$hIcon = $bitmap.GetHicon()
$icon = [System.Drawing.Icon]::FromHandle($hIcon)
$file = [System.IO.File]::Create($iconPath)
$icon.Save($file)
$file.Close()
$icon.Dispose()
$bitmap.Dispose()
$graphics.Dispose()
Write-Host 'Created RAGKS Studio application icon.' -ForegroundColor Green
flutter pub get
Write-Host 'Ensure ffmpeg.exe is on PATH before running exports.' -ForegroundColor Yellow
