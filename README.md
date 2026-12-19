# Victory RX 580 — Edição Sem AVX2 (No-AVX2 / Ivy Bridge)

Runtime experimental de compatibilidade para executar títulos de **Xbox Series** nativamente no Windows, combinando o suporte dedicado à **AMD Radeon RX 580 (8 GB / Polaris)** com **tradução binária estática de instruções AVX2/FMA/BMI2** para processadores antigos que **não possuem AVX2** (como Intel Xeon E5 v2 / Ivy Bridge, Core i5/i7 de 2ª e 3ª geração, entre outros) — **sem precisar do Intel SDE**.

> [!IMPORTANT]
> **Nenhum arquivo de jogo, asset ou executável proprietário é incluído neste repositório ou nas Releases.** Você precisa utilizar sua própria cópia legítima dos arquivos do título de Xbox Series.

> [!WARNING]
> **Projeto experimental.** Espere desempenho variável dependendo do hardware, primeiros minutos mais lentos enquanto os pipelines gráficos são compilados no driver e possíveis instabilidades. Salve seus arquivos importantes antes de testar.

---

## Projetos Base & Créditos

Este port une dois projetos da comunidade sobre a base do **VIctory**:

- **[Old Wolf / `bymsec/victory-rx580`](https://github.com/bymsec/victory-rx580)** — Runtime DirectX 12 baseado no fork do **Simo (`@Nharzallah`)** sobre o **[VIctory](https://github.com/Marvisak/VIctory)** (Marvisak e contribuidores), com emulação de mesh shaders em Wave64 para Polaris/RX 580 8 GB, shaders HLSL otimizados (`shader-replace`), listas de skip, Mod Menu ao vivo e gerenciamento de VRAM.
- **[`allydevs0/unlarp-ivybridge`](https://github.com/allydevs0/unlarp-ivybridge)** — Mecanismo de tradução binária estática (via `iced-x86`) e handler VEH (`ud2` + `XSTATE_AVX`) que reescreve instruções **AVX2, FMA3, BMI1/BMI2, LZCNT, TZCNT e MOVBE** para equivalentes AVX1/SSE4.2/escalares nativos em tempo de carregamento, dispensando o Intel SDE.
- Créditos upstream adicionais herdados do Old Wolf: **Biskwit (`VIctory-reloaded`)**, **ToLIManl (`VIctory-Hydra`)**, **Dathinel (`victory-4gb`)** e **vix0e0e (`VIctory-LITE`)**.

---

## O que este port muda

1. **Execução sem AVX2 (sem Intel SDE):**
   - O tradutor binário estático do `unlarp-ivybridge` traduz as instruções incompatíveis diretamente na imagem carregada em memória antes da execução.
   - Fallback via Vectored Exception Handler (VEH) para instruções de borda preservando registradores YMM de 256 bits (`XSTATE_AVX`).
   - O próprio `victory.exe` é compilado com `-C target-cpu=ivybridge` e fallbacks SSE2 internos (ex.: `safecopy`), rodando normalmente em CPUs sem AVX2.
2. **Suporte completo à RX 580 preservado:**
   - Todo o backend gráfico DirectX 12, emulação de mesh shaders, shaders substitutos Wave64 (`shader-replace`), pacote `fps-wave`, Frame Generation na mesma GPU e controle de VRAM para 8 GB do Old Wolf permanecem intactos.
3. **Launcher em PowerShell fora do Old Wolf (`run_no_avx2.ps1`):**
   - Como o launcher gráfico `OldWolf.exe` bloqueia o botão **Jogar** quando detecta ausência de AVX2 na CPU, este pacote inclui scripts prontos para iniciar o runtime diretamente e criar um atalho na Área de Trabalho.

---

## Requisitos

| Componente | Requisito |
|---|---|
| **Sistema Operacional** | Windows 10 ou Windows 11 (64-bit) |
| **Processador (CPU)** | x86-64 com **AVX1 e SSE4.2** (ex.: Intel Xeon E5-2470 v2 / E5-26xx v2 / Ivy Bridge — **não exige AVX2, FMA ou BMI2**) |
| **Placa de Vídeo (GPU)** | AMD Radeon RX 580 8 GB (Polaris / GCN 4.0) com drivers atualizados |
| **Memória RAM** | **32 GB** recomendados (o runtime utiliza ~20–23 GB de RAM) |
| **Arquivo de Paginação** | Ativo no SSD (RAM + paginação somando **40 GB ou mais** para evitar fechamento por falta de memória) |
| **Dependência** | **[.NET 8 Desktop Runtime (x64)](https://dotnet.microsoft.com/download/dotnet/8.0)** (necessário para o `OldWolf.exe` e o `Mod Menu`) |
| **Arquivos do Título** | Sua própria cópia local de um título de Xbox Series |

---

## Tutorial: Como Instalar e Usar o Port

### Passo 1 — Baixar e extrair a build pronta

1. Acesse a aba **[Releases](../../releases)** deste repositório e baixe o arquivo `.zip` mais recente.
2. Clique com o botão direito no `.zip` → **Extrair Tudo...** e escolha uma pasta simples, por exemplo:
   ```text
   C:\Emuladores\Victory-RX580-NoAVX2
   ```
   > Não execute de dentro do `.zip` e evite pastas protegidas como `C:\Program Files`.
3. Se ainda não tiver, instale o **[.NET 8 Desktop Runtime (x64)](https://dotnet.microsoft.com/download/dotnet/8.0)**.

### Passo 2 — Preparar o cache de shaders (apenas na primeira vez)

Mesmo que o launcher gráfico `OldWolf.exe` avise que a CPU sem AVX2 não é suportada para iniciar, **você ainda pode (e deve) usá-lo uma vez para preparar os shaders**:

1. Abra o `OldWolf.exe` dentro da pasta extraída *(**não** execute como Administrador)*.
2. Selecione a pasta onde está sua cópia do título de Xbox Series.
3. Clique em **Prepare** (Preparar shaders) e aguarde concluir. Isso leva alguns minutos apenas na primeira vez.
4. Quando terminar, **feche o `OldWolf.exe`**.

> [!TIP]
> Se o cache de shaders ficar em `%LOCALAPPDATA%\OldWolf\cache-simo`, você também pode copiá-lo para `%LOCALAPPDATA%\victory\cache\` caso o `victory.exe` não o reutilize automaticamente:
> ```powershell
> Copy-Item "$env:LOCALAPPDATA\OldWolf\cache-simo\shaders" "$env:LOCALAPPDATA\victory\cache\" -Recurse -Force
> Copy-Item "$env:LOCALAPPDATA\OldWolf\cache-simo\pipelines" "$env:LOCALAPPDATA\victory\cache\" -Recurse -Force
> ```

### Passo 3 — Iniciar o título fora do launcher do Old Wolf

Abra o **PowerShell** (normal, **não** como Administrador), vá até a pasta onde você extraiu o `.zip` e execute o script `run_no_avx2.ps1`:

```powershell
cd "C:\Emuladores\Victory-RX580-NoAVX2"
powershell -NoProfile -ExecutionPolicy Bypass -File .\run_no_avx2.ps1 -GameDir "D:\Caminho\Do\Seu\Titulo"
```

> Se você já selecionou a pasta do título no `OldWolf.exe` no Passo 2, o script consegue ler o caminho automaticamente de `%LOCALAPPDATA%\OldWolf\settings.json` — basta rodar sem `-GameDir`!

#### Parâmetros úteis do `run_no_avx2.ps1`

| Parâmetro | Padrão | O que faz |
|---|---|---|
| `-GameDir "..."` | Auto (Old Wolf) | Caminho da pasta contendo o executável do título |
| `-Output 1280x720` | `1280x720` | Resolução da janela (`1280x720`, `1664x936`, `1920x1080`) |
| `-RenderScale 0.67` | `0.67` | Escala interna 3D (`0.5` mais leve, `0.67` equilibrada, `0.75` mais nítida, `1.0` nativa) |
| `-Fg 2` | `2` | Frame Generation na própria RX 580 (`0` = desligado, `2` = 2x, `3` = 3x) |
| `-Hdd` | Auto | Ativa **Modo HDD** (1 leitor sequencial de disco) — **essencial se o título estiver em HD mecânico** para evitar travamentos longos e sumiço de texturas |
| `-NoSunShadow` | Ligado | Desativa sombras do sol para ganhar mais FPS extras |
| `-NoSound` | Ligado | Desativa decodificação de áudio |
| `-NoMenu` | Ligado | Não abre o Mod Menu junto com o jogo |
| `-DryRun` | — | Testa os patches e o mapeamento sem executar o título |

---

## Como Criar um Atalho na Área de Trabalho (Fora do Launcher do Old Wolf)

Para não precisar abrir o PowerShell toda vez, você pode criar um atalho direto na Área de Trabalho de duas formas:

### Opção 1 — Automática (1 comando)

Abra o PowerShell na pasta extraída e execute o script `criar_atalho.ps1` (no código-fonte: `rx580\create_shortcut.ps1`):

**Se o título estiver em SSD:**
```powershell
cd "C:\Emuladores\Victory-RX580-NoAVX2"
powershell -NoProfile -ExecutionPolicy Bypass -File .\criar_atalho.ps1 -GameDir "D:\Caminho\Do\Seu\Titulo" -Output 1280x720 -RenderScale 0.67 -Fg 2
```

**Se o título estiver em HD mecânico (HDD):**
```powershell
cd "C:\Emuladores\Victory-RX580-NoAVX2"
powershell -NoProfile -ExecutionPolicy Bypass -File .\criar_atalho.ps1 -GameDir "D:\Caminho\Do\Seu\Titulo" -Output 1280x720 -RenderScale 0.67 -Fg 2 -Hdd
```

Isso cria automaticamente o atalho **`Victory RX 580 (No-AVX2)`** na sua Área de Trabalho pronto para dar dois cliques.

### Opção 2 — Manual (pelo Windows)

1. Clique com o botão direito em uma área vazia da **Área de Trabalho** → **Novo** → **Atalho**.
2. Em **Digite o local do item**, cole a linha abaixo ajustando os dois caminhos para os do seu PC:
   ```text
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Emuladores\Victory-RX580-NoAVX2\run_no_avx2.ps1" -GameDir "D:\Caminho\Do\Seu\Titulo" -Output 1280x720 -RenderScale 0.67 -Fg 2
   ```
   *(Adicione `-Hdd` no final se os arquivos estiverem em um HD mecânico.)*
3. Clique em **Avançar**, dê o nome que preferir (ex.: `Victory RX 580 (No-AVX2)`) e clique em **Concluir**.
4. *(Opcional)* Clique com o botão direito no atalho → **Propriedades**:
   - Em **Iniciar em**, coloque a pasta extraída (`C:\Emuladores\Victory-RX580-NoAVX2`).
   - Em **Alterar Ícone...**, aponte para `OldWolf.exe` dentro da pasta extraída.
   - Em **Avançados...**, garanta que **Executar como administrador** esteja **desmarcado** (rodar como admin muda o diretório de cache do driver de vídeo).

---

## Usando o Mod Menu ao Vivo

O Mod Menu abre junto com a janela do runtime e permite ajustar efeitos e qualidade **em tempo real** sem reiniciar:

| Sem Numpad | Com Numpad | Ação |
|---|---|---|
| **0** (fileira superior) ou **F8** | **Numpad 0** ou **Insert** | Mostrar / esconder o menu |
| **Setas Cima / Baixo** | **Numpad 8 / 2** | Navegar entre linhas |
| **Setas Esquerda / Direita** | **Numpad 4 / 6** | Alterar valor |
| **Enter** | **Numpad 5** | Alternar ON / OFF ou executar ação |
| **Tab** / **Page Up** / **Page Down** | **Numpad 7 / 9** | Trocar de aba |

**Dicas rápidas de desempenho x qualidade:**
- A primeira execução já cria uma configuração equilibrada (`texmax = 2048`, iluminação ambiente `1.0`, sombras do sol e `shader-replace` ativos, `killfx` desligado para evitar travamentos da GPU).
- Se precisar de **+3 a 5 FPS extras** sem destruir o visual, abra a aba `PASSES` e desligue **`Clouds and fog (all)`**.
- Evite clicar em **`Ultra potato mode`** na aba `TOOLS` se quiser manter a qualidade visual, pois ele reduz todos os multiplicadores da aba `WORLD` ao mínimo.
- Nos primeiros 10–15 minutos da primeira partida é normal ocorrerem engasgos enquanto o driver AMD compila os pipelines novos no disco; nas execuções seguintes o desempenho estabiliza.

---

## Onde ficam os arquivos salvos

Nada é gravado dentro da pasta do seu título:

| Dados | Caminho |
|---|---|
| Cache e dados do runtime | `%LOCALAPPDATA%\victory` |
| Configurações e cache do Old Wolf | `%LOCALAPPDATA%\OldWolf` |
| Configurações do Mod Menu (`modmenu.json` e `skip.txt`) | `%LOCALAPPDATA%\victory-rx580` |

---

## Compilando do Código-Fonte

Para compilar o `victory.exe` sem AVX2 por conta própria:

### Pré-requisitos de build
- [Rustup / Rust toolchain](https://rustup.rs/) (o arquivo `rust-toolchain.toml` seleciona a versão automaticamente)
- **Visual Studio Build Tools** com o componente *Desktop development with C++* (`link.exe` / MSVC)

### Comandos
```powershell
# O arquivo .cargo/config.toml já configura -C target-cpu=ivybridge
cargo build --release -p victory
```

O binário gerado ficará em `target\release\victory.exe`. Basta copiá-lo substituindo o `simo\victory.exe` dentro da pasta extraída do Old Wolf (mantendo `simo\D3D12\D3D12Core.dll` e `simo\shader-replace\` intactos ao lado dele).

Para rodar os testes unitários do tradutor Ivy Bridge e da emulação VEH:
```powershell
cargo test --release -p victory-loader ud2_traps
cargo test --release -p victory ivy_bridge_rewriter::tests
```

---

## Planos Futuros

Este repositório será mantido para receber atualizações upstream do **Old Wolf (`victory-rx580`)** e futuras otimizações no código-fonte voltadas para melhor estabilidade e desempenho em GPUs Polaris (RX 580) e CPUs sem AVX2.

---

## Licença

Distribuído sob a licença **GNU General Public License v3.0 ou posterior (`GPL-3.0-or-later`)**, em conformidade com os projetos base (`victory-rx580`, `VIctory` e `unlarp-ivybridge`). Consulte o arquivo [LICENSE](LICENSE) para mais detalhes.
