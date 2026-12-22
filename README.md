<p align="center"><img src="assets/icono.png" width="128" alt="Icono de Always-On PC"></p>

# Always-On PC

Mantén tu PC con Windows 11 despierta el tiempo que quieras, sin cambiar tu plan de energía.

## Funciones
- Modo sin límite (tecla `Enter`, con contador desde que se abre la app) o por 1, 3, 6, 12, 24, 48 horas u otra duración.
- Al terminar: no hacer nada (por defecto), apagar, suspender o hibernar, con 60 segundos para cancelar.
- Pausar la cuenta, añadir 30 minutos o cancelar.
- Temas de alto contraste, sonidos opcionales y modo para lector de pantalla.
- Detecta PC de escritorio o laptop y muestra sus componentes principales.

## Instalación
1. Descarga el repositorio (**Code > Download ZIP**) y descomprímelo.
2. Haz doble clic en `Always-On-PC.bat`.
3. Opcional: ejecuta `crear-acceso-directo.bat` para tener el icono en el escritorio.

Si Windows bloquea el archivo: clic derecho > Propiedades > **Desbloquear**.

## Notas
- Requiere Windows PowerShell (incluido en Windows 11).
- Evita la suspensión por inactividad; no impide reinicios de Windows Update.
- La configuración se guarda en `%APPDATA%\MantenerPC.json`.
- Historial de uso (tecla H).
