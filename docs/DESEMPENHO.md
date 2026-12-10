# Quanto a recompilação massiva realmente rende

Medido no **rodin** (09/12/2026), não estimado. A pergunta: compilar tudo —
inclusive glibc, toolchain e bibliotecas críticas — com Zig/gcc 16, flags do
Cortex-A725 e a última versão de cada projeto rende quantos por cento, no melhor
cenário em que tudo funciona?

Resposta: **0–5%**, mediana ~0. Em três dos dez testes reais o build "otimizado"
ficou **mais lento**. Os 2× que aparecem em microbenchmark só existem em laço
denso escolhido a dedo — e as bibliotecas que importam já têm esse caminho
escrito à mão ou escolhido em runtime.

## 1. Metodologia

- Corpus de **130 MB** de headers C, 30 MB de JSON, 343 MB de árvore.
- Aparelho: 4× Cortex-A520 (2,1 GHz) + 4× Cortex-A725 (3,0–3,25 GHz).
  Tudo preso ao **núcleo 7** com `chrt -f 60` (FIFO) — em núcleo pequeno o
  resultado muda ~2,6×.
- `hyperfine --warmup 2 --runs 9`, comparando no mesmo arquivo: pacote genérico
  do ALARM (armv8-a, `-O2`), build do CI (`gcc 16 -mcpu=cortex-a725`), build Zig
  0.18 e, no caso do zstd, build com PGO.
- Repetido depois com o aparelho em 51 °C e load ~15 (antes: 60 °C e load 18).
  Os números abaixo são do reteste.

Como repetir:

```bash
ssh deivicel 'cd ~/.bench && find /usr/include -type f -exec cat {} + | head -c 130000000 > corpus.txt'
ssh deivicel 'cd ~/.bench && hyperfine -S --warmup 2 --runs 9 \
  -n repo "chrt -f 60 taskset -c 7 gen/zstd/usr/bin/zstd -q -3 -c corpus.txt > /dev/null" \
  -n novo "chrt -f 60 taskset -c 7 ./zstd18 -q -3 -c corpus.txt > /dev/null"'
```

## 2. Resultado real (pacote otimizado x genérico do repo)

| trabalho | repo armv8 | build nosso | delta |
|---|---|---|---|
| `zstd -3` 130 MB | 453,4 ms | 453,9 ms | 0% |
| `zstd -d` | 103,5 ms | 100,1 ms | +3,3% |
| `lz4 -1` | 241,2 ms | 237,8 ms | +1,4% |
| `jq` 30 MB JSON | **827,3 ms** | 860,4 ms | **−4,0%** |
| `rg -l` 343 MB | **308,1 ms** | 314,4 ms | **−2,0%** |
| `openssl` aes-256-gcm / sha256 | — | — | 0% (asm) |
| `xz` | binário **idêntico** ao do repo | | 0% |
| `ffmpeg` x264 720p, preset fast | **2,044 s** | 2,208 s | **−8,0%** |
| `ffmpeg` swscale 720p→1080p | 706 ms | 670 ms | +5,1% (σ alto) |
| `imagemagick` plasma+blur+resize | **6,01 s** | 6,65 s | **−10,6%** |

Média: **ligeiramente negativa**. Não há ganho de sistema a colher aqui.

## 3. O teto das flags (microbenchmark, mesma fonte)

Compilado no próprio celular, gcc 16.1.1, melhor de 7 rodadas:

| kernel | `-O2 armv8-a` | `-O3 armv8-a` | `-O3 +dotprod/i8mm` | `-O3 a725` (SVE2) |
|---|---|---|---|---|
| dot produto int8 | 47 ms | 33 ms | **28 ms** | 32 ms |
| blur 3×3 float | 35 ms | **17 ms** | 18 ms | 19 ms |
| soma de bytes | 110 ms | 109 ms | 109 ms | 95 ms |
| scan de byte | 35 ms | 35 ms | 33 ms | **29 ms** |
| matmul int8 ingênuo | 320 ms | 320 ms | 320 ms | 315 ms |
| interpretador (switch) | **26 ms** | — | — | 29 ms |

O que rende é **`-O3`** (até 2× em laço vetorizável), depois `dotprod/i8mm` (~20%
em int8). **SVE2 além do NEON ≈ 0** — e em código de salto (interpretador,
compilador) o build a725 ficou 11% **mais lento**.

## 4. PGO (o único truque que sobra para compilador)

zstd 1.6.0, clang 21, duas passadas instrumentadas no aparelho (perfil real de
compressão + descompressão do corpus):

| | repo | CI `-mcpu` | Zig 0.18 | PGO |
|---|---|---|---|---|
| `zstd -3` | **453 ms** | 454 ms | 455 ms | 477 ms (−5%) |
| `zstd -d` | 103,5 ms | 100,1 ms | 106,1 ms | 101,6 ms |

PGO não ajudou o zstd (perfil de um único tipo de dado piorou o layout). Em
compiladores PGO costuma dar 5–15%, mas compilar gcc/clang com PGO no aparelho é
trabalho de horas e o resultado só acelera *compilar*, não o uso.

Curiosidade útil do mesmo teste: **clang compila o zstd 2,3× mais rápido que o
gcc** no aparelho (10,5 s x 24 s). Trocar de compilador rende mais que qualquer
flag.

## 5. Por que o ganho é ~0

1. **SVE no A725 é 128 bits** — mesma largura do NEON. Sem ganho de largura.
2. Software de verdade é limitado por memória, saltos e I/O: parser, Huffman,
   regex, escala de imagem, cópia. Vetorizar não muda.
3. Quem importa **já tem asm à mão** (openssl, ffmpeg, x264, dav1d, opus) ou
   **despacho em runtime** (glibc `ifunc`, ggml com armv8.0/8.2/8.6, memchr com
   NEON; glibc com variantes SVE de memcpy/strlen).
4. `-O3` global às vezes **piora** (código maior, i-cache, layout) — foi o caso
   de jq, rg, ffmpeg e imagemagick.
5. Versões já estão no bleeding edge: zstd 1.6.0, xz 5.8.5, jq 1.8.2, lz4
   1.11.1, rg 16.0.0, bat 0.27.0, fd 10.5.2, fzf 0.75.0, btop 1.4.8. Só
   starship 1.28, zellij 0.46.1 e imagemagick 7.1.2-37 atrás.

## 6. Cenário melhor possível

Se **todos** os 719 pacotes fossem recompilados com o melhor toolchain e tudo
funcionasse:

- CLI, shell, git, texto, compressão: **0–2%**.
- imagem/OCR/mídia: **0–5%** medidos (não os 5–15% que eu projetava antes do
  teste; o caminho C já é bem compilado e o asm não muda).
- cripto, JS, Python, toolchain: **~0%**.
- Ganho agregado no uso diário: **≈0–2%**, com perda em parte dos binários.
- Os 2× só aparecem em kernel denso (dotprod/blur) e em **BLAS**: trocar o BLAS
  de referência por **OpenBLAS** compilado para o A725 muda matmul de 2× a 10×.
  Isso é troca de biblioteca, não recompilação.

## 7. Recomendação

- Não recompilar o sistema. O retorno não paga o risco (ABI de glibc/systemd) nem
  o calor.
- Se quiser ganho real: **OpenBLAS** para o numpy, e medir antes/depois.
- Manter o CI (`packages.yml` / `targets.json`) para *versão*, que é o que
  realmente entrega ganho ao longo do tempo.
- Usar o Zig local (`docs/ZIG.md`) pelo tempo de build (segundos) e ABI
  previsível, não por performance de execução.
- Sempre medir com FIFO, núcleo fixo e duas ordens; sem isso o ruído do Android
  (load 15–20) engole qualquer diferencial.

## 8. O que foi aplicado no aparelho (09/12/2026)

**OpenBLAS** — o único ganho grande e reprodutível. `openblas 0.3.34-1`, com
`libblas.so.3`, `libcblas.so.3` e `liblapack.so.3` apontados para
`libopenblas.so.0` (o pacote do ALARM não declara *provides* de blas/lapack, então
a troca é por symlink — ver `scripts/rodin-openblas.sh`).

| numpy | BLAS de referência | OpenBLAS | ganho |
|---|---|---|---|
| fp64 1200×1200 | 3,30 GFLOPS | 60–74 GFLOPS | **18–22×** |
| fp32 2000×2000 | 3,45 GFLOPS | 153–164 GFLOPS | **44–47×** |

Threads (fp32 4096²): 1 = 163, **4 = 178**, 8 = 148 GFLOPS. Quatro threads é o
melhor ponto; as A520 atrapalham. Para fixar: `OPENBLAS_NUM_THREADS=4`.

Atenção: uma transação do pacman no mesmo minuto reverteu os três symlinks (voltaram
para o BLAS de referência). Reaplicados e estáveis numa transação de teste
posterior. **Rode o script depois de todo `pacman -Syu` e confira** com
`ls -l /usr/lib/libblas.so.3`.

**Pacotes atualizados** (fila do espelho zerada): imagemagick 7.1.2.37, starship
1.28.0, mpg123 1.34.1, pango 1.59.0, tor 0.4.9.18, pcsclite 2.5.5,
linux-aarch64/perf 7.3.8.

O ganho do imagemagick **não se comprovou**: duas execuções do mesmo binário .37
deram 5,82 s e 6,44 s — o ruído desse benchmark é ~10%, maior que a diferença
entre versões. Atualização vale por correção/versão, não por velocidade.

**Binários CLI**: nada a aplicar. zstd 0%, zstd -d +3,3%, lz4 +1,4%, jq −4%,
rg −2% — tudo dentro do ruído, e já são os instalados.

## 9. zram: lz4 x zstd (medido em 10/12/2026)

Estado do aparelho: `lz4` ativo, 12 GiB de zram, 2,65 GiB de dados originais
comprimidos em 915 MB (RAM usada pelo zram: 944 MB) — **taxa real 2,97×**.
Desde o boot: **189 GB escritos** no swap (49,5M páginas), 128 GB lidos,
35,2M falhas de página maiores.

| | lz4 | zstd |
|---|---|---|
| CPU por GB comprimido | ~2,3 s | ~4,5 s |
| CPU na leitura | ~1,3 GB/s | ~1,3 GB/s (empate medido) |
| RAM ocupada (dados atuais) | 915 MB | ~600–660 MB |
| CPU extra desde o boot | — | ~415 s ≈ **0,5% de um núcleo** |

Conclusão: o argumento de CPU do lz4 é real e pequeno; o zstd devolveria
~250–300 MB de RAM. Mantido lz4 por decisão do dono. O gargalo de verdade não é
o algoritmo, é o volume de swap — que vem de pressão de memória.

## 10. Onde a memória vai no OpenCode/OpenBot

| processo | RSS | observação |
|---|---|---|
| `OpenCode-Rodin serve --service` | 361 MB | único servidor do aparelho (ppid 1) |
| 4× `acp` | 4×45 MB | um servidor ACP **por cliente** |
| 4× `serve --stdio` | 203+199+194+193 MB | backend de cada sessão ACP |
| 4× helper `opencode-pty` | ~30 MB | |
| `openbot-go-hostd` (Go) | 52 MB | pai dos ACP |
| Android | ~10 GB | não recompilável |

Cada sessão ACP custa ~240 MB. Não é vazamento nem duplicação acidental: é
multi-agente. Reduzir = menos sessões simultâneas, não reescrever em Rust.

## 11. Perfil de uso real (comandos dos agentes)

Do `session_part` do `opencode.db`: `grep` 1964, `sed` 646, `git` 629,
`python3` 602, `echo` 282, `ls` 211, `gh` 143, `rg` 118, `cat` 92, `adb` 44,
`sqlite3` 37, `ps` 35, `tail` 35, `find` 33.

Consequência direta: symlinkar `grep`→`rg` ou `sed`→`sd` mudaria o resultado de
~2600 chamadas em silêncio. Detalhes em `docs/SUBSTITUICOES.md`.
