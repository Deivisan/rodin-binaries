# Auditoria do rodin — binários e pacotes

Data: **09/12/2026**. Método: SSH `deivicel` (chroot Arch Linux ARM), **somente
leitura** — nada instalado, removido ou reinstalado; `pacman -Sy` não foi rodado.
Versões online comparadas aqui no PC contra os DBs do espelho
`mirror.archlinuxarm.org/aarch64` (core/extra/alarm, de 05–07/12).

## Máquina

- Kernel 6.6.163-EronXCore, aarch64; chroot `Arch Linux ARM`, **glibc 2.43+r22**,
  **gcc 16.1.1**. Mirrorlist: `mirror.archlinuxarm.org/$arch/$repo`.
- `/` do SSH cai no chroot, mas com zsh de root (cuidado: `echo ===` é expansão
  de `=` no zsh e falha).

## Pacotes

- **719 instalados**, **2 foreign**: `paru 2.2.1-1`, `reflector 2023-5`.
- **8 com atualização disponível**:

| pacote | instalado | repo |
|---|---|---|
| imagemagick | 7.1.2.36-3 | 7.1.2.37-1 |
| linux-aarch64 | 7.3.7-1 | 7.3.8-1 |
| perf | 7.3.7-1 | 7.3.8-1 |
| mpg123 | 1.33.7-1 | 1.34.1-1 |
| pango | 1:1.58.3-1 | 1:1.59.0-1 |
| pcsclite | 2.5.4-1 | 2.5.5-1 |
| starship | 1.27.0-1 | 1.28.0-1 |
| tor | 0.4.9.17-1 | 0.4.9.18-1 |

- **10 pacotes nossos à frente do repo** (build do CI instalado; `-Syu` não
  derruba): 7zip, duf, ffmpeg, hexyl, icu, nano, openssl, poppler, tesseract,
  zstd. Exceção: `hexyl` está em **0.17.0-2** e o repo do ALARM ainda publica
  **0.9.0-1** — o ALARM está atrás do upstream.
- Pins do `packages.json` acima do instalado: `7zip` (pin 3, instalado -2),
  `nano` (pin 3, -2), `ffmpeg` (pin 5, -3). Falta reaplicar os artefatos novos.

## Binários fora do pacman

- **60 arquivos em `/usr/local/bin`** sem dono no pacman: o alvo do repo
  (gh, yq, just, delta, xh, sd, procs, btm), `shellcheck 0.12.0` (Haskell,
  estático), `pandoc 3.6.4` (Haskell, estático), shims do Android
  (`am`, `pm`, `cmd`, `dumpsys`, `settings`, `logcat`, `screencap`…),
  `fakeroot`/`faked`, `euidroot`, `ksu-su`, `systemctl` shim e a suíte
  **OpenBot** (`openbot-headless` + 8 backups, `openbot-go-hostd` 32 M,
  `openbot-*`).
- ~30 em `~/.local/bin`: `OpenCode-Rodin` + 6 backups (~589 MiB), `agy 1.5.25`
  (299 M, Antigravity CLI), `omp 19.4.4` (313 M), `go-nethuntech`/`nh-mcp`/
  `nh-rs`, `esptool`, `lua`, `zig` (dev).
- Backups em `/root`: 13 `openbot-go-hostd-*.bak` (~406 MiB) + diretórios
  `openbot-backup-*`.

## Otimização real (instruções SVE2/dotprod por binário)

Contagem de `sdot/smmla/udot/ld1b/ld1w/bfdot` no executável instalado:

| com SVE | | sem SVE | |
|---|---|---|---|
| xh | 70 | starship | 0 |
| bat | 47 | gitui | 0 |
| delta | 37 | bandwhich | 0 |
| btop | 30 | lazygit | 0 |
| rsync | 29 | glow | 0 |
| lz4 | 28 | curl | 0 |
| rga | 26 | xz | 0 |
| nano | 25 | fzf | 0 |
| jq / rg | 23 | gdu / duf / gh / yq | 0 (Go) |
| eza | 21 | zellij | >45 M, não medido |
| procs | 18 | | |
| wget / unzip | 17 | | |
| fd | 13 | | |
| hexyl | 8 | | |
| just | 6 | | |
| tokei | 5 | | |
| pv | 4 | | |
| zoxide / btm | 3 | | |
| sd / zstd / less | 1 | | |

Observações:

- Go **não gera SVE** — `gdu`, `duf`, `gh`, `yq` zerados é esperado; o ganho Go
  é `GOARM64=v9.2` (atômicas LSE, scheduling), não vetorização.
- `curl`, `xz`, `fzf`, `starship`, `gitui`, `bandwhich`, `lazygit`, `glow` são
  builds genéricos (mtime de out/2026) ou do lote local antigo.
- O lote local de 06/12 (bat, btop, eza, fd, fzf, gdu, jq, tokei, zoxide, rg,
  rga, hexyl, lz4, less, nano, oniguruma, pv, ripgrep, rsync, tokei, unzip,
  wget, xz, zstd) foi compilado com `-march=armv9.2-a+sve2+i8mm+bf16`, o esquema
  que este repo abandonou — falta `sve2-bitperm`/`sha3`.
- `~/tmp-pkgs` tem 27 pacotes desses builds + `sysroot-rodin.tar.gz`; `rsync`
  ali está em 3.4.1 (instalado é 3.5.2-3), ou seja, defasado.

## OpenCode Rodin (o util Rust)

- `~/.local/bin/OpenCode-Rodin` → `OpenCode Rodin Rs v2.4.6-rodin.2+46802a3
  (opencode 2.4.6)`, 103 MB, aarch64, PIE, stripped, **GLIBC máx 2.39**
  (`libc/libm/libgcc_s`), symlink `opencode`.
- Rodando como `serve --service`; o OpenBot sobe `acp` e `serve --stdio` via
  shim `/var/lib/openbot/bin/opencode-rodin` (devolve `opencode v2.4.6` no probe
  de versão, delega o resto).
- Repo `~/Projetos/opencode-rust-lts`, branch `lts/2.4.6` limpa em `46802a3` =
  tag `v2.4.6-rodin.2`; release publicada 09/12 16:38Z, binário instalado 16:39Z.
  **Em dia.**
- Build do fork usa `-C target-cpu=cortex-a725 -C target-feature=+aes,+sha2,+sha3`
  — o `build.yml` daqui só usa `target-cpu` (ver `docs/ZIG.md`).
