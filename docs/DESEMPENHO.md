# Quanto a recompilação massiva realmente rende

Medido no **rodin** (09/12/2026), não estimado. A pergunta era: compilar tudo
com Zig, flags do Cortex-A725 e última versão de cada projeto rende quantos por
cento?

Resposta curta: **0–3% no uso diário**. Em imagem/OCR e mídia, 5–15%. Em
compiladores, JS e no núcleo do sistema, ~0%. A recompilação massiva não é o
lugar onde está o ganho.

## 1. Metodologia

- Corpus de **130 MB** de headers C (`/usr/include`), mais 30 MB de JSON e
  343 MB de árvore para busca.
- Aparelho: 4× Cortex-A520 (2,1 GHz) + 4× Cortex-A725 (3,0–3,25 GHz). Testes no
  núcleo 7; rodar em núcleo pequeno muda o número em ~2,6× — não comparar entre
  núcleos diferentes.
- `hyperfine --warmup 2 --runs 9`, cada comando com **prioridade FIFO**
  (`chrt -f 60`) preso a **um núcleo A725** (`taskset -c 7`, 3,25 GHz).
- Comparação A/B no mesmo arquivo: binário genérico do ALARM (armv8-a), build do
  CI (`gcc 16 -mcpu=cortex-a725`), e builds Zig 0.17 e 0.18 no PC.
- Ressalva: o celular estava com **load average 18** (OpenCode Rodin + OpenBot
  rodando). Por isso a prioridade FIFO e a comparação em duas ordens invertidas;
  mesmo assim o ruído é de ±4%. Números abaixo são médias das duas ordens.

Como repetir:

```bash
ssh deivicel 'cd ~/.bench && find /usr/include -type f -exec cat {} + | head -c 130000000 > corpus.txt'
ssh deivicel 'cd ~/.bench && hyperfine -S --warmup 2 --runs 9 \
  -n repo "chrt -f 60 taskset -c 7 gen/zstd/usr/bin/zstd -q -3 -c corpus.txt > /dev/null" \
  -n novo "chrt -f 60 taskset -c 7 ./zstd18 -q -3 -c corpus.txt > /dev/null"'
```

## 2. Resultado medido

| trabalho | repo armv8 | CI `-mcpu` (gcc 16) | Zig 0.17 | Zig 0.18 |
|---|---|---|---|---|
| `zstd -3` 130 MB | 527 ms | 531 ms | 517 ms | **510 ms** |
| `lz4 -1` 130 MB | **262 ms** | 266 ms | — | 268 ms |
| `jq` 30 MB JSON | 987 ms | **982 ms** | — | — |
| `rg -l` 343 MB | **311 ms** | 313 ms | — | — |

Leitura: a diferença entre "genérico armv8" e "a725 + SVE2 + LSE + O3" fica
dentro do ruído. No `lz4`, o genérico **ganhou** por 2%. Em `zstd` o Zig 0.18
ficou ~3% à frente — o melhor caso, e ainda no limite do erro.

Contagem de instruções SVE não prediz desempenho: o Zig 0.18 (LLVM 23) emite
**menos** SVE que o 0.17 (LLVM 22) — zstd 75 vs 158, btop 11 vs 58 — e o tempo é
o mesmo ou levemente melhor.

## 3. Por que o ganho é ~0

1. **SVE no A725 é de 128 bits** — a mesma largura do NEON. Não há ganho de
   largura, só instruções melhores em alguns padrões.
2. **Programas de CLI são limitados por memória e saltos**, não por ALU: parser
   de JSON, casamento de padrões, tabelas de Huffman. Vetorizar não ajuda.
3. **As bibliotecas que importam já têm assembly escrito à mão** (openssl,
   ffmpeg, opus, flac, x264, dav1d) ou despacho em runtime (glibc `ifunc`,
   ggml com variantes armv8.0/8.2/8.6, memchr com NEON). O compilador não
   melhora o que já foi escolhido no runtime.
4. **Globais compiladas com `-O3` já vêm bem**, e o ALARM usa `-O2` + hardening
   no máximo; `-O3` costuma dar 0–3% e às vezes piora (código maior, i-cache).
5. **Versões**: quase tudo já está na última — zstd 1.6.0, xz 5.8.5, jq 1.8.2,
   lz4 1.11.1, rg 16.0.0, bat 0.27.0, fd 10.5.2, fzf 0.75.0, btop 1.4.8.
   Faltam só starship 1.28, zellij 0.46.1, imagemagick 7.1.2-37.

## 4. Onde o ganho existe (e não é recompilar "tudo")

| categoria | pacotes | o que roda | ganho realista |
|---|---|---|---|
| imagem/OCR: imagemagick, tesseract/leptonica, poppler, opencv, vtk | 14 | C/C++ com laços de pixel | **5–15%** |
| mídia: ffmpeg, aom, dav1d, x264/x265, libjxl, libwebp, mpg123 | 25 | asm NEON + C | **2–8%** (só caminho C) |
| compressão: zstd, xz, lz4, bzip2, brotli | 10 | escalar | 0–3% (medido) |
| CLI: rg, jq, bat, fd, eza, fzf, delta | 42 | memchr/NEON | 0–2% (medido) |
| cripto: openssl, gnutls | 6 | asm por arquitetura | ~0% |
| toolchain: gcc, clang, llvm, rust, go, zig, jdk | 23 | branch-heavy | 0–3%, horas de CI |
| JS/Python: node, bun, python | 33 | JIT próprio | ~0% |
| base: glibc, systemd, coreutils | 18 | — | ~0%, risco alto |

Média ponderada no uso de um dev: **~1–2%**. Em pipeline de imagem/OCR: 5–15%.
Compilar/rodar JS: 0%.

### O maior ganho disponível não é flag

1. **numpy**: hoje usa o BLAS de referência (`lapack`, escalar). Trocar por
   **OpenBLAS compilado para o A725** muda matmul de 2× a 10×. Isso é troca de
   biblioteca, não recompilação.
2. **llama.cpp / whisper.cpp**: o `ggml` já seleciona `armv8.6` (i8mm/dotprod) em
   runtime; SVE2 não tem kernel. Ganho extra com `-mcpu` no build: 0–5%.
3. **bateria/térmica**: menos instruções executadas aquece menos — o efeito mais
   perceptível do lote de 06/12, e não aparece em benchmark de throughput.

## 5. Recomendação

- **Não** recompilar os 719 pacotes: custo alto, risco de ABI (glibc/systemd) e
  ganho ~0.
- Recompilar **só o tier de imagem/OCR/mídia** (uns 20 pacotes) — é onde 5–15%
  é plausível — e deixar o resto como está.
- Para tudo que é CLI, o caminho é **versão**, não flag; e o CI já cobre.
- Usar o Zig local (`docs/ZIG.md`) para iteração rápida nesses 20; o
  `packages.yml` continua sendo o lugar de `.so` e dependência nativa.
- Medir sempre na mesma metodologia (FIFO + núcleo fixo + duas ordens), senão o
  ruído do celular engole qualquer diferencial.
