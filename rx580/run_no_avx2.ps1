# Launcher para RX 580 8 GB + CPUs sem AVX2 (Ivy Bridge / Sandy Bridge / Xeon E5 v2, etc.)
# Executa o runtime victory.exe fora do launcher grafico do Old Wolf (que bloqueia CPUs sem AVX2).
#
# Exemplos de uso:
#   .\run_no_avx2.ps1 -GameDir "D:\Jogos\MeuTitulo"
#   .\run_no_avx2.ps1 -GameDir "D:\Jogos\MeuTitulo" -Output 1280x720 -RenderScale 0.67 -Fg 2 -Hdd
#   .\run_no_avx2.ps1                                 (le a pasta configurada no Old Wolf)
#
# IMPORTANTE: Nao execute como Administrador (sessao elevada usa outro cache de shaders do driver).
param(
    [string]$GameDir = '',           # Pasta contendo o executavel do titulo Xbox Series (se vazio, tenta ler do Old Wolf)
    [string]$Exe = '',               # Caminho para victory.exe (detectado automaticamente)
    [string]$ModMenu = '',           # Caminho para modmenu.exe (detectado automaticamente)
    [string]$Output = '1280x720',    # Resolucao da janela: 1280x720, 1664x936, 1920x1080
    [string]$RenderScale = '0.67',   # 0.5 = Baixa, 0.67 = Equilibrada, 0.75 = Nitida, 1.0 = Nativa
    [string]$Sharpen = '0.3',        # AMD CAS 9-tap (0 = desligado, 0.3 = suave)
    [int]$Fg = 2,                    # 0 = desligado, 2 = Frame Generation 2x, 3 = 3x
    [switch]$Hdd,                    # Ativa 1 leitor sequencial de disco (recomendado se o titulo estiver em HD mecanico)
    [switch]$NoHdd,                  # Forca desativar o modo HDD mesmo se estiver marcado no Old Wolf
    [switch]$NoSound,                # Desliga decodificacao de audio
    [switch]$NoSunShadow,            # Desliga sombras do sol (mais FPS, visual mais chapado)
    [switch]$NoMenu,                 # Nao abre o Mod Menu junto com o jogo
    [double]$MaxGB = 27,             # Limite de RAM privada do watchdog de seguranca
    [double]$MinFreeGB = 1.5,        # RAM livre minima antes do watchdog fechar o processo
    [switch]$DryRun                  # Apenas valida patches e mapeamento sem executar o titulo
)

$ErrorActionPreference = 'Stop'

# 1. Tenta ler configuracoes salvas pelo Old Wolf (pasta do titulo e modo HDD) se nao foram passadas
$oldWolfCfg = $null
$oldWolfSettingsPath = Join-Path $env:LOCALAPPDATA 'OldWolf\settings.json'
if (Test-Path $oldWolfSettingsPath) {
    try { $oldWolfCfg = Get-Content $oldWolfSettingsPath -Raw | ConvertFrom-Json } catch { }
}
if (-not $GameDir -and $oldWolfCfg -and $oldWolfCfg.GameFolder) {
    $GameDir = [string]$oldWolfCfg.GameFolder
}
if (-not $GameDir) {
    throw 'Informe a pasta do titulo com -GameDir "C:\Caminho\Do\Titulo" (ou selecione a pasta primeiro no OldWolf.exe).'
}
if (-not (Test-Path $GameDir)) {
    throw "Pasta do titulo nao encontrada: $GameDir"
}

# Localiza o executavel do titulo Xbox Series
$titleExe = Join-Path $GameDir 'game_scarlett_master.exe'
if (-not (Test-Path $titleExe)) {
    $candidates = Get-ChildItem -Path $GameDir -Filter '*.exe' -File | Where-Object {
        $_.Name -notmatch '^(OldWolf|victory|modmenu|unins|vc_redist|dxsetup)'
    }
    if ($candidates.Count -eq 1) {
        $titleExe = $candidates[0].FullName
    } else {
        throw "Executavel principal do titulo nao encontrado diretamente em: $GameDir"
    }
}

# 2. Localiza victory.exe (funciona tanto na pasta do .zip quanto no repositorio compilado)
if (-not $Exe) {
    $exeCandidates = @(
        (Join-Path $PSScriptRoot 'simo\victory.exe'),
        (Join-Path $PSScriptRoot '..\simo\victory.exe'),
        (Join-Path $PSScriptRoot '..\target\release\victory.exe'),
        (Join-Path $PSScriptRoot 'victory.exe')
    )
    $Exe = $exeCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $Exe -or -not (Test-Path $Exe)) {
    throw 'victory.exe nao encontrado. Extraia o pacote completo da Release ou compile com: cargo build --release -p victory'
}

if (-not $DryRun -and (Get-Process victory -ErrorAction SilentlyContinue)) {
    throw 'victory.exe ja esta em execucao.'
}

# Localiza modmenu.exe, skip/ e write-sites.txt
if (-not $ModMenu) {
    $menuCandidates = @(
        (Join-Path $PSScriptRoot 'modmenu\modmenu.exe'),
        (Join-Path $PSScriptRoot '..\modmenu\modmenu.exe'),
        (Join-Path $PSScriptRoot 'modmenu\bin\Release\net8.0-windows\modmenu.exe')
    )
    $ModMenu = $menuCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}

$skipDirCandidates = @(
    (Join-Path $PSScriptRoot 'rx580\skip'),
    (Join-Path $PSScriptRoot 'skip'),
    (Join-Path $PSScriptRoot '..\rx580\skip')
)
$skipDir = $skipDirCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1

$writeSitesCandidates = @(
    (Join-Path $PSScriptRoot 'rx580\write-sites.txt'),
    (Join-Path $PSScriptRoot 'write-sites.txt'),
    (Join-Path $PSScriptRoot '..\rx580\write-sites.txt')
)
$writeSites = $writeSitesCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1

# 3. Configura variaveis de ambiente otimizadas para RX 580 8 GB + CPU sem AVX2
Get-ChildItem Env:VICTORY_* -ErrorAction SilentlyContinue | ForEach-Object { Remove-Item "Env:$($_.Name)" }

$logicalCpus = [Environment]::ProcessorCount
$thinThreads = if ($logicalCpus -ge 12) { '6' } else { '4' }
$landThreads = if ($logicalCpus -ge 12) { '3' } else { '2' }

$settings = @{
    OUTPUT = $Output
    RENDER_SCALE = $RenderScale
    SHARPEN = $Sharpen
    ANISO = '8'
    MIP_BIAS = '-0.35'
    UPSCALER = '6'
    PANEL = '1'
    AMBIENT = '1'
    AMBIENT_FAST = '1'
    AMBIENT_SAFE = '1'
    AMBIENT_FLOOR = '0.15'
    FLOOR_GLOSS_FIX = '1'
    LUT_SAMPLER_FIX = '1'
    SHADER_REPLACE = '1'
    TEX_PACE = '1'
    SKIP_CLEAR = '1'
    SKIP_MOVIES = '1'
    PROCESS_PRIORITY = 'normal'
    FPS_WAVE = '1'
    # Gerenciamento de VRAM para RX 580 8 GB
    RESIDENCY = '1'; RESIDENCY_LIMITED = '1'; LEVELS_ON_DEMAND = '0'; TEXTURE_POOL = '1'; POOL_BLOCK_MB = '16'
    POOL_SPARE_BLOCKS = '4'; POOL_STAGING_BLOCKS = '2'; RIPE_BLOCKS = '2'; TEXTURE_KEEP = '2'; TEXTURE_OVERFLOW_L0 = '1'
    L0_MAX_MB = '4096'; CARD_ROOM_FOR_TARGETS_MB = '384'; CARD_ROOM_FOR_BUFFERS = '0'; CARD_BUFFERS_MIN_MB = '1'
    BAKE_TEXTURES_MS = '8000'; TEXTURE_NO_WAIT = '1'
    # Submissao e emulacao de mesh na arquitetura Polaris (GCN 4.0)
    RELAY = '1'; CARD_STEPS = '2'; FILL_TITLE = '1'; WIDE_BACK = '1'; CARD_REHASH_RUNS = '1'; JOIN_COPIES = '1'
    INDIRECT_WINDOW = '1'; RELAY_COPY = '1'; PLACED_ORDER = '1'; INDIRECT_BATCH = '2'; MESH_BATCH = '8'; MESH_SLOT_MB = '32'; JOIN_PARTS = '16'
    CARD_AWAKE = '0'
    # Threads da CPU
    MAP_THREADS = '1'; TITLE_HIGHEST = '-1'; THIN = '1'; THIN_THREADS = $thinThreads; LAND_THREADS = $landThreads; PIPELINE_BOOK = '1'
}

foreach ($k in $settings.Keys) { Set-Item "Env:VICTORY_$k" $settings[$k] }

# Modo HDD: 1 leitor sequencial para evitar travamentos e atrasos de streaming em HD mecanico
$useHdd = $Hdd -or (-not $NoHdd -and $oldWolfCfg -and $oldWolfCfg.SimoGameOnHdd -eq $true)
if ($useHdd) {
    $env:VICTORY_DSTORAGE_WORKERS = '1'
}

if ($writeSites) {
    $env:VICTORY_WRITE_SITES = $writeSites
}

# Frame Generation na propria RX 580 (util para CPUs Xeon / sem iGPU)
if ($Fg -ge 2) {
    $env:VICTORY_IGPU_FG = "$Fg"
    $env:VICTORY_IGPU_FG_DEVICE = 'same'
}

if ($NoSound) {
    $env:VICTORY_AUDIO = 'off'
}

# Patches em memoria (aplicados somente se os bytes esperados baterem; nenhum arquivo em disco e alterado).
# Mantem apenas boot + volumetria leve + ganchos que o Mod Menu ajusta ao vivo (LOD, small_cull, veh_cut, treeq, impq),
# preservando terreno, agua e reflexos.
$patch = @(
    '0x28d0d60=31c0c3:ffc9f7c1f7ffffff0f94c0c3',
    '0x1c9bea0=31c085c9b980000000c605c48b8b0601909090c4e279f7c9890582578b0683c007890d61578b0689055f578b06c3:31c085c9b980000000c605c48b8b06010f9fc0c4e279f7c9890582578b0683c007890d61578b0689055f578b06c3',
    '0x224360a=b80000403f8905ebabf107c5f96ec090:c5fa1086d4000000c5fa1105e6abf107',
    '0x2243651=c705f161600400002040909090909090:c5fa10860c010000c5fa1105eb616004',
    '0x2243720=c70526d1d9060000803f909090:c5fa108684010000e813bcca03',
    '0x22436ff=b90200000090:8b8e78010000',
    '0x2243715=b90200000090:8b8e78010000',
    '0x224370a=b90200000090:8b8e80010000'
)
if ($NoSunShadow) {
    $patch += @(
        '0x5705b63=c705cb72dd0200000000:c705cb72dd0204000000',
        '0x97dc50=b90000000083f800:b90400000083f804',
        '0xcc146b=c70000004842:c7003d8d3043',
        '0x1ce8bb7=be0002000083fa03eb0d:be0004000083fa03770d',
        '0x5ad0b19=31c090909090:8b805c010000',
        '0x22436f4=31c990909090:8b8e54010000',
        '0x5ad0a73=31c990909090:8a8e50010000',
        '0x5ad0a87=31c990909090:8a8659010000',
        '0x5ad0a66=c5f857c090909090:c5fa1086bc000000',
        '0x5ad09fd=c5f857c090909090:c5fa1086c4010000',
        '0xcc1a8c=31c990:8b4868',
        '0x2243775=31c99090909090:837e68030f9dc1'
    )
}
$env:VICTORY_PATCH = $patch -join ','

# 4. Estado do Mod Menu e skip.txt equilibrado na primeira execucao
$state = Join-Path $env:LOCALAPPDATA 'victory-rx580'
New-Item -ItemType Directory -Force $state | Out-Null
$skipFile = Join-Path $state 'skip.txt'
$modMenuJson = Join-Path $state 'modmenu.json'

if (-not (Test-Path $modMenuJson)) {
    $defaultSkip = [ordered]@{
        fog = $false; cableshadow = $true; fogvol = $true; cloudbake = $false
        sptrace = $true; sprays = $true; spfilter = $false; spinject = $false
        probegather = $true; probes = $false; refl = $false; dof = $false
        water = $false; shadow = $false; ao = $false; farshadow = $true
        rt = $true; hzbcpu = $false; hzb = $false; cullprev = $false
        killfx = $true; bloodcut = $false; blooddecal = $false; ptfxhit = $false
    }
    $defaultRate = [ordered]@{}
    foreach ($k in $defaultSkip.Keys) { $defaultRate[$k] = if ($defaultSkip[$k]) { 1 } else { 0 } }
    $fgIdx = if ($Fg -ge 3) { 2 } elseif ($Fg -eq 2) { 1 } else { 0 }
    $audioVal = if ($NoSound) { 0 } else { 1 }

    $initialJson = [ordered]@{
        Skip = $defaultSkip
        Val = [ordered]@{
            lod = 6; small = 4; veh = 2; treeq = 2; impq = 2; step = 2; smooth = 1
            w_skyline = 5; w_objects = 4; w_vehicles = 4; w_lights = 4; w_groupb = 4; w_groupd = 4; w_groupe = 4
            ambient = 3; texmax = 4; shade = 3; sharpen = 1; fpscap = -1; fps_wave = 0
            shader_replace = 1; tables_fast = 1; frame_view_cache = 1; placed_buf_fast = 1; view_cache_fine = 1
            ambient_fast = 1; half_shadow = 0; clamp_fits = 1; residency_priority = 1; tex_pace = 1
            lut_sampler_fix = 1; trim_backoff = 1; floor_gloss_fix = 1; ambient_safe = 1; ui_plane_fallback = 1
            max_frame_dt = -1; pipeprep_bg = 1; nonlasting_wait = 0; fg = $fgIdx; fg_min_fps = 0; audio = $audioVal
        }
        Rate = $defaultRate
        En = $false
        Lang = 'pt'
        Done = @(
            'probegather_off_028', 'spfilter_spinject_on_030', 'fg_follow_launcher_031',
            'sptrace_sprays_on_032', 'risky_off_032', 'pipewait_50_smooth1',
            'bvhskin_removed_033', 'probegather_on_029', 'hzb_on_031'
        )
    }
    $initialJson | ConvertTo-Json -Depth 5 -Compress | Set-Content -Path $modMenuJson -Encoding UTF8

    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add('# mod menu')
    if ($skipDir) {
        foreach ($k in $defaultSkip.Keys) {
            if ($defaultSkip[$k]) {
                $f = Join-Path $skipDir "skip_$k.txt"
                if (Test-Path $f) {
                    $lines.Add('%0')
                    $lines.Add((Get-Content $f -Raw).Trim())
                    $lines.Add('')
                }
            }
        }
    }
    $fgLive = if ($Fg -ge 2) { $Fg } else { 1 }
    @(
        '@lod_scale=0.75', '@small_cull=2.5', '@veh_cut=1', '@ambient=1', '@texmax=2048',
        '@shade=1', "@sharpen=$Sharpen", '@fps_wave=1', '@shader_replace=1', '@tables_fast=1',
        '@frame_view_cache=1', '@placed_buf_fast=1', '@view_cache_fine=1', '@ambient_fast=1',
        '@half_shadow=0', '@clamp_fits=1', '@residency_priority=1', '@tex_pace=1',
        '@lut_sampler_fix=1', '@trim_backoff=1', '@floor_gloss_fix=1', '@ambient_safe=1',
        '@ui_plane_fallback=1', '@pipeprep_bg=1', '@nonlasting_wait=50',
        "@fg=$fgLive", '@fg_min_fps=0', "@audio=$audioVal"
    ) | ForEach-Object { $lines.Add($_) }
    Set-Content -Path $skipFile -Value $lines -Encoding UTF8
}
$env:VICTORY_SKIP_FILE = $skipFile

# 5. Abre o Mod Menu (se disponivel) e inicia o watchdog de RAM
if (-not $DryRun -and -not $NoMenu -and $ModMenu -and (Test-Path $ModMenu)) {
    Start-Process $ModMenu
}

$watch = $null
if (-not $DryRun) {
    $watch = Start-Job -ArgumentList $MaxGB, $MinFreeGB -ScriptBlock {
        param($maxGB, $minFreeGB)
        Start-Sleep 5
        while ($p = Get-Process victory -ErrorAction SilentlyContinue | Select-Object -First 1) {
            $free = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1MB
            if ($p.PrivateMemorySize64 / 1GB -gt $maxGB -or $free -lt $minFreeGB) {
                Stop-Process -Id $p.Id -Force
                return 'closed by the memory watchdog'
            }
            Start-Sleep 2
        }
    }
}

$runArgs = @('run') + $(if (-not $DryRun) { '--execute' }) + @('--console', 'series-s', $titleExe)
& $Exe @runArgs
$code = $LASTEXITCODE
if ($watch) { Receive-Job $watch -Wait -AutoRemoveJob }
"exit code $code"
