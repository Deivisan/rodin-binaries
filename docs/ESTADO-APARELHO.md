# Estado do aparelho — o que está aplicado (10/12/2026)

Registro do que foi mudado no rodin, como reverter e o que ficou de fora.
Tudo abaixo foi executado e verificado por SSH; nada é estimativa.

## OpenBLAS (maior ganho medido)

- `openblas 0.3.34-1` instalado; `libblas.so.3`, `libcblas.so.3` e
  `liblapack.so.3` apontam para `libopenblas.so.0`.
- `OPENBLAS_NUM_THREADS=4` em `/etc/profile.d/openblas.sh`, `/etc/environment`
  e `/etc/zsh/zshenv` (o shell do root é zsh).
- Ganho: numpy fp64 1200² de 3,30 → 60–74 GFLOPS; fp32 2000² de 3,45 →
  153–164 GFLOPS. 4 threads é o melhor ponto (178 GFLOPS em 4096²); 8 cai para 148.
- **Atenção**: uma transação do pacman no mesmo minuto reverteu os symlinks uma
  vez. Rode `sudo scripts/rodin-openblas.sh` após cada `pacman -Syu` e confira
  com `ls -l /usr/lib/libblas.so.3`.
- Reverter: `sudo scripts/rodin-openblas.sh --reverter`.

## Pacotes atualizados (fila do espelho zerada)

imagemagick 7.1.2.37 · linux-aarch64 e perf 7.3.8 · mpg123 1.34.1 ·
pango 1.59.0 · pcsclite 2.5.5 · starship 1.28.0 · tor 0.4.9.18.

## Pacotes instalados para agentes

ast-grep 0.51.1 · ruff 0.17.6 · tree-sitter 0.26.9 · jless 0.9.0 · htmlq 0.4.0 ·
qsv 28.0.0 · hurl 8.1.0 · typos 1.53.0 · gron 0.7.1 · jaq 3.2.0 · oxipng 10.2.1 ·
libvips 8.19.0 · tealdeer 1.9.1 · mcfly 0.9.4 · difftastic 0.72.0 · ouch 0.8.3.

`qj 0.3.0` instalado à mão em `/usr/local/bin/qj` (release aarch64-unknown-linux-gnu).

Fora do espelho (404 ou ausente): watchexec, resvg, sq, usql, scc, biome, oxlint,
mise, comby, frawk, fcp.

## Symlinks criados

| link | alvo | tipo |
|---|---|---|
| `sg` | ast-grep | mesmo binário |
| `ripgrep` | rg | mesmo binário |
| `fdfind` | fd | mesmo binário (nome Debian) |
| `batcat` | bat | mesmo binário (nome Debian) |
| `bottom` | btm | mesmo binário |
| `git-delta` | delta | mesmo binário |
| `difftastic` | difft | mesmo binário |
| `tealdeer` | tldr | mesmo binário |
| `xsv` | qsv | superset do xsv |
| `jq` | qj | port verificado (14 testes) |

Reverter: `sudo rodin-links --reverter`.

## O que NÃO foi trocado (proibido por semântica)

`grep`→rg, `sed`→sd, `find`→fd, `ls`→eza, `cat`→bat, `du`→dust, `ps`→procs,
`jaq`→jq, `uutils`→coreutils. O perfil real de uso é `grep` 1964× e `sed` 646×;
trocar em silêncio mudaria resultado de script e de agente.

## zram

Continua em **lz4** (decisão do dono). Taxa real 2,97× (2,65 GiB → 915 MB),
189 GB escritos no swap desde o boot. zstd custaria ~0,5% de um núcleo a mais e
devolveria ~250–300 MB de RAM. Para trocar: `swapoff`, escrever `zstd` em
`/sys/block/zram0/comp_algorithm`, `swapon`.

## OpenCode/OpenBot

- `serve --service` (um só, ppid 1): ~360 MB.
- Cada sessão ACP do OpenBot = `acp` (45 MB) + `serve --stdio` (~200 MB). Com 4
  multi-agentes: ~960 MB. Não é vazamento; é concorrência.
- Nada foi fechado. Reduzir = menos sessões simultâneas.

## Medições de referência

| item | número |
|---|---|
| qj x jq em 30 MB | 135 ms x 1088 ms; 103,5 MB x 271 MB |
| fd com LTO+abort | 27 ms, 11,1 MB (x 14,6 MB do instalado) |
| zstd/lz4 em 130 MB | 453 ms / 241 ms (compressão) |
| OpenBLAS fp64 | 60–74 GFLOPS |
| flags `-mcpu` em CLI | 0–3% (dentro do ruído) |

## Checkpoint de 10/12/2026 (pós `pacman -Syu`)

- **23 pacotes atualizados**, fila zerada (`pacman -Qu` = 0): dbus 1.16.6,
  nodejs 26.15.0, sqlite 3.55.0, tmux 3.8_a, simdjson 5.4.1, protobuf 36.2,
  opencv/python-opencv 5.1.0-5, go 1.27.5, rclone 1.76.1, gdu 6.0.0,
  linux-aarch64 7.3.8-2, entre outros.
- `node-gyp` conflitou com arquivos deixados pelo npm; resolvido com
  `pacman -Syu --overwrite '/usr/lib/node_modules/node-gyp/*'`.
- **OpenBLAS é desfeito pelo upgrade**: os symlinks voltaram para
  `libblas.so.3.12.0`. Reaplicado com `rodin-openblas`.
- **Symlinks intactos** (`jq`→`qj` e os 9 aliases).
- Binários novos vindos de release oficial aarch64, em `/usr/local/bin`:
  `qj 0.3.0`, `resvg 0.51.0`, `scc 4.1.0`, `oxlint 1.97.0`, `pup 0.4.0`,
  `biome 2.6.10`. `watchexec` não tem assets no release; `entr` instalado no
  lugar.
- Medição OpenBLAS no momento (SoC 64 °C, core 7 em 1,0 GHz): fp64 1600²
  ≈ 30–33 GFLOPS, contra 3,3 do BLAS de referência. Com o aparelho frio já deu
  60–74 GFLOPS — o ganho relativo (~10×) se mantém.
