# Cria um atalho na Area de Trabalho para iniciar o runtime fora do launcher do Old Wolf.
# Exemplo:
#   .\create_shortcut.ps1 -GameDir "D:\Jogos\MeuTitulo" -Hdd
param(
    [string]$GameDir = '',
    [string]$Output = '1280x720',
    [string]$RenderScale = '0.67',
    [int]$Fg = 2,
    [switch]$Hdd,
    [switch]$NoSound,
    [switch]$NoSunShadow,
    [switch]$NoMenu,
    [string]$ShortcutName = 'Victory RX 580 (No-AVX2)'
)

$ErrorActionPreference = 'Stop'

$launcher = @(
    (Join-Path $PSScriptRoot 'run_no_avx2.ps1'),
    (Join-Path $PSScriptRoot 'rx580\run_no_avx2.ps1')
) | Where-Object { Test-Path $_ } | Select-Object -First 1

if (-not $launcher) {
    throw 'run_no_avx2.ps1 nao encontrado ao lado deste script.'
}
$launcher = (Resolve-Path $launcher).Path
$workDir = Split-Path -Parent $launcher

$argList = @(
    '-NoProfile',
    '-ExecutionPolicy', 'Bypass',
    '-File', "`"$launcher`"",
    '-Output', $Output,
    '-RenderScale', $RenderScale,
    '-Fg', "$Fg"
)
if ($GameDir) { $argList += @('-GameDir', "`"$GameDir`"") }
if ($Hdd) { $argList += '-Hdd' }
if ($NoSound) { $argList += '-NoSound' }
if ($NoSunShadow) { $argList += '-NoSunShadow' }
if ($NoMenu) { $argList += '-NoMenu' }

$desktop = [Environment]::GetFolderPath('Desktop')
$lnkPath = Join-Path $desktop "$ShortcutName.lnk"

$wsh = New-Object -ComObject WScript.Shell
$sc = $wsh.CreateShortcut($lnkPath)
$sc.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$sc.Arguments = $argList -join ' '
$sc.WorkingDirectory = $workDir
$sc.Description = 'Executa o runtime Xbox Series para RX 580 sem AVX2 fora do launcher do Old Wolf'

$iconCandidates = @(
    (Join-Path $PSScriptRoot 'OldWolf.exe'),
    (Join-Path $PSScriptRoot '..\OldWolf.exe'),
    (Join-Path $workDir 'OldWolf.exe')
)
$icon = $iconCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($icon) {
    $sc.IconLocation = "$((Resolve-Path $icon).Path),0"
}

$sc.Save()
Write-Host "Atalho criado com sucesso em: $lnkPath" -ForegroundColor Green
