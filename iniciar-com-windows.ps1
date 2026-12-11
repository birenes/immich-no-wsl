# Cria uma tarefa agendada que liga o Ubuntu do WSL quando você entra no
# Windows e mantém ele ligado em segundo plano, sem janela aberta.
# Com o systemd ligado, o Docker e o Immich sobem junto.
#
# Uso (PowerShell):
#   powershell -ExecutionPolicy Bypass -File .\iniciar-com-windows.ps1
#   powershell -ExecutionPolicy Bypass -File .\iniciar-com-windows.ps1 -Distro Ubuntu-24.04
#
# Pra remover depois:
#   Unregister-ScheduledTask -TaskName "Immich no WSL" -Confirm:$false

param(
    [string]$Distro = "Ubuntu-24.04"
)

$nome = "Immich no WSL"

# conhost --headless roda o wsl sem abrir janela; "sleep infinity" mantém a distro ligada
$acao = New-ScheduledTaskAction -Execute "conhost.exe" `
    -Argument "--headless wsl.exe -d $Distro --exec sleep infinity"

$gatilho = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME

$config = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -MultipleInstances IgnoreNew

Register-ScheduledTask -TaskName $nome -Action $acao -Trigger $gatilho -Settings $config `
    -Description "Liga o $Distro no login pra manter o Immich no ar." -Force | Out-Null

Write-Host "Tarefa '$nome' criada. Ela roda no próximo login."
Write-Host "Pra testar agora: Start-ScheduledTask -TaskName '$nome'"
