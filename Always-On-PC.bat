@echo off
title Always-On PC
set "SELF=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$c=Get-Content -Raw -Encoding UTF8 -LiteralPath $env:SELF; iex ($c -split ('#'+'PS#'),2)[1]"
if errorlevel 1 pause
exit /b
#PS#
$reloj = [Diagnostics.Stopwatch]::StartNew()
$ruta = Join-Path $env:APPDATA 'MantenerPC.json'
$cfg = @{ Accion=0; Pantalla=$true; Sonido=$true; Aviso=5; Tema=0; Lector=$false }
if (Test-Path $ruta) {
  try { (Get-Content -Raw $ruta | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $cfg[$_.Name] = $_.Value } } catch {}
}
$cfg.Accion = 0
$acciones = 'No hacer nada','Apagar','Suspender','Hibernar'
$temas = 'Normal','Alto contraste (blanco/negro)','Amarillo sobre negro'
$avisos = 0,1,5,10,15

$q = [char]34
$d = '[DllImport(' + $q + 'kernel32.dll' + $q + ')] public static extern uint SetThreadExecutionState(uint f);'
$api = Add-Type -MemberDefinition $d -Name Energia -Namespace Win -PassThru

function SiNo($v) { if ($v) { 'Sí' } else { 'No' } }
function Tecla { [string][Console]::ReadKey($true).KeyChar }
function Pitido($n) { if ($cfg.Sonido) { 1..$n | ForEach-Object { [Console]::Beep(900,250) } } }
function Guardar { $cfg | ConvertTo-Json | Set-Content $ruta }
function Tema {
  $ui = $Host.UI.RawUI
  if ($cfg.Tema -eq 1) { $ui.ForegroundColor='White'; $ui.BackgroundColor='Black' }
  elseif ($cfg.Tema -eq 2) { $ui.ForegroundColor='Yellow'; $ui.BackgroundColor='Black' }
  else { [Console]::ResetColor() }
  Clear-Host
}

function Configurar {
  while ($true) {
    Tema
    Write-Host "CONFIGURACIÓN (se guarda sola)`n"
    Write-Host "  1. Al terminar:            $($acciones[$cfg.Accion])"
    Write-Host "  2. Pantalla encendida:     $(SiNo $cfg.Pantalla)"
    Write-Host "  3. Sonidos:                $(SiNo $cfg.Sonido)"
    Write-Host "  4. Aviso antes (minutos):  $($cfg.Aviso)  (0 = sin aviso)"
    Write-Host "  5. Tema de color:          $($temas[$cfg.Tema])"
    Write-Host "  6. Modo lector de pantalla: $(SiNo $cfg.Lector)"
    Write-Host "  0. Volver`n"
    switch (Tecla) {
      '1' { $cfg.Accion = ($cfg.Accion + 1) % 4 }
      '2' { $cfg.Pantalla = -not $cfg.Pantalla }
      '3' { $cfg.Sonido = -not $cfg.Sonido }
      '4' { $cfg.Aviso = $avisos[([array]::IndexOf($avisos,[int]$cfg.Aviso) + 1) % $avisos.Count] }
      '5' { $cfg.Tema = ($cfg.Tema + 1) % 3 }
      '6' { $cfg.Lector = -not $cfg.Lector }
      '0' { return }
    }
    Guardar
  }
}

function Terminar {
  $null = $api::SetThreadExecutionState([uint32]2147483648)
  Pitido 3
  if ($cfg.Accion -eq 0) {
    Write-Host "`nTiempo terminado. Pulsa una tecla para volver."
    $null = Tecla; return
  }
  Write-Host "`nSe va a $($acciones[$cfg.Accion].ToUpper()) en 60 segundos."
  Write-Host 'Pulsa cualquier tecla para CANCELAR.'
  while ([Console]::KeyAvailable) { $null = Tecla }
  foreach ($s in 60..1) {
    if ([Console]::KeyAvailable) { $null = Tecla; Write-Host 'Cancelado.'; Start-Sleep 2; return }
    if ($s % 10 -eq 0 -or $s -le 5) { Write-Host "Quedan $s segundos"; Pitido 1 }
    Start-Sleep 1
  }
  if ($cfg.Accion -eq 1) { shutdown.exe /s /t 0 }
  else {
    Add-Type -AssemblyName System.Windows.Forms
    $modo = 'Suspend'; if ($cfg.Accion -eq 3) { $modo = 'Hibernate' }
    $null = [System.Windows.Forms.Application]::SetSuspendState($modo,$false,$false)
  }
  Start-Sleep 5
}

function TipoEquipo {
  $ch = @((Get-CimInstance Win32_SystemEnclosure).ChassisTypes)
  if ($ch | Where-Object { 8,9,10,14,30,31,32 -contains $_ }) { return 'Laptop' }
  if ($ch | Where-Object { 3,4,5,6,7,13,15,16,35,36 -contains $_ }) { return 'PC de escritorio' }
  if (Get-CimInstance Win32_Battery) { return 'Laptop (probable, tiene batería)' }
  return 'PC de escritorio (probable)'
}

function Componentes {
  Tema
  Write-Host "Leyendo componentes...`n"
  $so = Get-CimInstance Win32_OperatingSystem
  $pb = Get-CimInstance Win32_BaseBoard
  Write-Host "Equipo:     $tipo"
  Write-Host "Windows:    $($so.Caption) (compilación $($so.BuildNumber))"
  Get-CimInstance Win32_Processor | ForEach-Object { Write-Host "Procesador: $($_.Name.Trim()) ($($_.NumberOfCores) núcleos, $($_.NumberOfLogicalProcessors) hilos)" }
  Write-Host "Placa base: $($pb.Manufacturer) $($pb.Product)"
  $ram = @(Get-CimInstance Win32_PhysicalMemory)
  $total = ($ram | Measure-Object Capacity -Sum).Sum / 1GB
  $ddr = @{ 24='DDR3'; 26='DDR4'; 34='DDR5' }[[int]$ram[0].SMBIOSMemoryType]
  Write-Host "RAM:        $total GB $ddr ($($ram.Count) módulo(s), $($ram[0].Speed) MT/s)"
  Get-CimInstance Win32_VideoController | ForEach-Object { Write-Host "Gráficos:   $($_.Name)" }
  $fisicos = @()
  try { $fisicos = @(Get-PhysicalDisk -ErrorAction Stop) } catch {}
  Get-CimInstance Win32_DiskDrive | Sort-Object Index | ForEach-Object {
    $disco = $_
    $f = $fisicos | Where-Object { "$($_.DeviceId)" -eq "$($disco.Index)" }
    $clase = 'Tipo no detectado'
    if ("$($f.MediaType)" -eq 'SSD' -or $disco.Model -match 'SSD|NVMe') { $clase = 'SSD' }
    elseif ("$($f.MediaType)" -eq 'HDD') { $clase = 'HDD' }
    if ("$($f.BusType)" -eq 'NVMe') { $clase = 'SSD NVMe' }
    if ($disco.InterfaceType -eq 'USB') { $clase = "$clase (USB)" }
    $bytes = [double]$disco.Size
    if ($bytes -ge 1e12) { $comercial = "$([math]::Round($bytes / 1e12, 1)) TB" }
    elseif ($bytes -ge 1e9) { $comercial = "$([math]::Round($bytes / 1e9)) GB" }
    else { $comercial = "$([math]::Round($bytes / 1e6)) MB" }
    if ($bytes -ge 1TB) { $real = '{0:N2} TB' -f ($bytes / 1TB) }
    elseif ($bytes -ge 1GB) { $real = '{0:N0} GB' -f ($bytes / 1GB) }
    else { $real = '{0:N0} MB' -f ($bytes / 1MB) }
    Write-Host "Disco:      [$clase] $comercial (real en Windows: $real) - $($disco.Model)"
  }
  Write-Host "`nPulsa una tecla para volver."
  $null = Tecla
}

$historial = Join-Path $env:APPDATA 'AlwaysOnPC-historial.csv'

function IniciarRegistro($modo) {
  $script:previo = @()
  if (Test-Path $historial) { $script:previo = @(Import-Csv $historial | Select-Object -Last 499) }
  $script:inicio = Get-Date
  $script:modo = $modo
  Registrar
}

function Registrar {
  $ahora = Get-Date
  $d = $ahora - $script:inicio
  $fila = [pscustomobject]@{
    Inicio = $script:inicio.ToString('yyyy-MM-dd HH:mm')
    Fin = $ahora.ToString('yyyy-MM-dd HH:mm')
    Duracion = '{0:00}:{1:00}:{2:00}' -f [math]::Floor($d.TotalHours), $d.Minutes, $d.Seconds
    Modo = $script:modo
  }
  try { @($script:previo) + $fila | Export-Csv $historial -NoTypeInformation -Encoding UTF8 } catch {}
  $script:guardado = $ahora
}

function VerHistorial {
  Tema
  Write-Host "HISTORIAL (últimas 20 sesiones)`n"
  if (Test-Path $historial) { Import-Csv $historial | Select-Object -Last 20 | Format-Table -AutoSize | Out-Host }
  else { Write-Host 'Todavía no hay sesiones.' }
  Write-Host "Archivo: $historial"
  Write-Host 'Pulsa una tecla para volver.'
  $null = Tecla
}

function SinLimite {
  Tema
  $flags = [uint32]2147483649
  if ($cfg.Pantalla) { $flags = [uint32]2147483651 }
  $null = $api::SetThreadExecutionState($flags)
  Write-Host "PC activa sin límite. No se apagará ni se suspenderá por inactividad."
  Write-Host "Deja esta ventana abierta (puedes minimizarla). C = cancelar"
  Write-Host ''
  $ultimo = -1
  IniciarRegistro 'Sin límite'
  while ($true) {
    if ([Console]::KeyAvailable -and (Tecla) -eq 'c') { break }
    $t = $reloj.Elapsed
    $txt = '{0:00}:{1:00}:{2:00}' -f [math]::Floor($t.TotalHours), $t.Minutes, $t.Seconds
    if ($cfg.Lector) {
      $bloque = [math]::Floor($t.TotalMinutes / 15)
      if ($bloque -ne $ultimo) { Write-Host "Tiempo encendida: $txt"; $ultimo = $bloque }
    } else { Write-Host -NoNewline "`rTiempo encendida: $txt   " }
    if (((Get-Date) - $script:guardado).TotalSeconds -ge 30) { Registrar }
    Start-Sleep -Milliseconds 250
  }
  Registrar
  $null = $api::SetThreadExecutionState([uint32]2147483648)
}

function Contar($horas) {
  Tema
  $flags = [uint32]2147483649
  if ($cfg.Pantalla) { $flags = [uint32]2147483651 }
  $null = $api::SetThreadExecutionState($flags)
  $fin = (Get-Date).AddHours($horas)
  Write-Host "PC activa. Termina: $($fin.ToString('dddd dd/MM HH:mm'))"
  Write-Host "Al terminar: $($acciones[$cfg.Accion])"
  Write-Host "Teclas: P = pausar, + = añadir 30 min, C = cancelar`n"
  $pausa = $null; $avisado = $false; $ultimo = -1
  IniciarRegistro "Temporizador $horas h"
  while ($true) {
    if ([Console]::KeyAvailable) {
      switch (Tecla) {
        'p' {
          if ($pausa -eq $null) { $pausa = $fin - (Get-Date); Write-Host "`nEn pausa (la PC sigue activa). P para seguir." }
          else { $fin = (Get-Date) + $pausa; $pausa = $null; Write-Host 'Continúa.' }
        }
        '+' {
          if ($pausa -eq $null) { $fin = $fin.AddMinutes(30) } else { $pausa = $pausa.Add([timespan]::FromMinutes(30)) }
          $avisado = $false; $ultimo = -1; Write-Host "`nAñadidos 30 minutos."
        }
        'c' { Registrar; $null = $api::SetThreadExecutionState([uint32]2147483648); return }
      }
    }
    if ($pausa -eq $null) {
      $r = $fin - (Get-Date)
      if ($r.TotalSeconds -le 0) { break }
      $t = '{0:00}:{1:00}:{2:00}' -f [math]::Floor($r.TotalHours), $r.Minutes, $r.Seconds
      $min = [math]::Ceiling($r.TotalMinutes)
      if ($cfg.Lector) {
        if ($min -ne $ultimo -and ($ultimo -eq -1 -or $min % 15 -eq 0)) { Write-Host "Quedan $min minutos"; $ultimo = $min }
      } else { Write-Host -NoNewline "`rTiempo restante: $t   " }
      if (-not $avisado -and $cfg.Aviso -gt 0 -and $r.TotalMinutes -le $cfg.Aviso) {
        Write-Host "`nAVISO: quedan menos de $($cfg.Aviso) minutos."; Pitido 2; $avisado = $true
      }
    }
    if (((Get-Date) - $script:guardado).TotalSeconds -ge 30) { Registrar }
    Start-Sleep -Milliseconds 250
  }
  Registrar
  Terminar
}

$tipo = TipoEquipo
$opciones = @{ '1'=1; '2'=3; '3'=6; '4'=12; '5'=24; '6'=48 }
while ($true) {
  Tema
  Write-Host "ALWAYS-ON PC  -  $tipo`n"
  Write-Host "  Enter. Sin límite, no se apaga (recomendado)"
  foreach ($k in '1','2','3','4','5','6') { Write-Host "  $k. $($opciones[$k]) hora(s)" }
  Write-Host "  7. Otra duración"
  Write-Host "  8. Configuración"
  Write-Host "  9. Ver componentes"
  Write-Host "  H. Historial de uso"
  Write-Host "  0. Salir`n"
  Write-Host "Al terminar: $($acciones[$cfg.Accion]). Pulsa un número."
  $k = Tecla
  if ($k -eq "`r") { SinLimite }
  elseif ($opciones.ContainsKey($k)) { Contar $opciones[$k] }
  elseif ($k -eq '7') {
    $txt = (Read-Host "`nHoras (ej. 2 o 1,5; máximo 168)").Replace(',','.')
    $n = 0.0
    $ok = [double]::TryParse($txt, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$n)
    if ($ok -and $n -gt 0 -and $n -le 168) { Contar $n }
    else { Write-Host 'Valor no válido.'; Start-Sleep 2 }
  }
  elseif ($k -eq '8') { Configurar }
  elseif ($k -eq '9') { Componentes }
  elseif ($k -eq 'h') { VerHistorial }
  elseif ($k -eq '0') { break }
}
