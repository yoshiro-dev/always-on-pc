@echo off
set "DIR=%~dp0"
powershell -NoProfile -Command "$s=(New-Object -ComObject WScript.Shell).CreateShortcut([Environment]::GetFolderPath('Desktop')+'\Always-On PC.lnk'); $s.TargetPath=$env:DIR+'Always-On-PC.bat'; $s.WorkingDirectory=$env:DIR; $s.IconLocation=$env:DIR+'assets\icono.ico'; $s.Save()"
if errorlevel 1 (echo No se pudo crear el acceso directo.) else (echo Acceso directo creado en el escritorio.)
pause
