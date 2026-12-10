# rodin-binaries

Binários e pacotes `aarch64` otimizados para o **rodin** (POCO X7 Pro, MediaTek
Dimensity 8400-Ultra, 8× Cortex-A725, ARMv9.2-A com SVE2, i8mm, bf16, dotprod,
LSE), compilados no GitHub Actions sobre o runner ARM nativo.

O objetivo é usar o que a CPU tem e o build genérico do repositório não usa:
vetorização SVE2 de 128 bits, atômicas LSE e instruções de multiplicação de
matriz (`smmla`, `sdot`).

## Estrutura

| caminho | o que é |
|---|---|
| `targets.json` | alvos Go/Rust: `name`, `lang`, `src`, `bin` |
| `packages.json` | pacotes Arch ARM: `name`, `pkgdir`, e opcionais `extra`, `extraflags`, `patch`, `pkgrel` |
| `.github/workflows/build.yml` | compila os binários de `targets.json` |
| `.github/workflows/packages.yml` | compila os pacotes de `packages.json` dentro do rootfs ALARM |
| `scripts/build-pkg.sh` | roda dentro do container ALARM: `makepkg` com as flags do rodin |
| `scripts/install.sh` | instala os binários em `/usr/local/bin` |
| `scripts/zig-*` | cross-compile aarch64 no PC com Zig (C/C++/Rust), glibc fixada em 2.43 |
| `scripts/verify.sh` | gate local: aarch64, GLIBC ≤ 2.43 e contagem SVE/dotprod |
| `scripts/rodin-openblas.sh` | no aparelho: aponta blas/cblas/lapack para o OpenBLAS e mede |
| `docs/ZIG.md` | como e quando usar o Zig; tempos medidos e armadilhas |
| `docs/DESEMPENHO.md` | quanto a recompilação massiva rende (medido no aparelho) |
| `docs/SUBSTITUICOES.md` | alternativas Rust/Go prontas para aarch64 e o que é drop-in (quase nada) |
| `docs/AUDITORIA-CELULAR.md` | retrato do aparelho: pacotes, atualizações e SVE por binário |

## Compatibilidade de ABI (gate obrigatório)

- Todo artefato tem que ser `aarch64` (`file`).
- A maior versão `GLIBC_*` exigida não pode passar de **2.43** (glibc do rodin).
  Acima disso o job falha. Binários estáticos (Go com `CGO_ENABLED=0`) passam
  sem depender de glibc.
- Os binários são conferidos antes do upload; os pacotes são extraídos e cada
  executável/`.so` é auditado com `objdump -T`.

## Como rodar

Aba **Actions** → escolha o workflow → **Run workflow**.

- `only`: nomes separados por vírgula (`gh,yq` ou `ffmpeg,nano`); vazio = todos.
- `release`: publica um release com os artefatos aprovados.

O `build.yml` também roda em push para `main` quando muda `targets.json` ou o
próprio workflow.

## Flags usadas

- `-mcpu=cortex-a725` (GCC 15+/LLVM 20+): já traz `armv9.2-a`, `sve2`,
  `sve2-bitperm`, `i8mm`, `bf16`, `dotprod` e `rcpc`.
- **Nunca** junto de um `-march` mais pobre: no GCC aarch64 o `-march` tem
  precedência e desligaria SVE2/i8mm. O `build-pkg.sh` remove o `-march` do
  `makepkg.conf` do ALARM.
- `-msve-vector-bits=128` em pacotes vetorizados (ffmpeg).
- `-fno-semantic-interposition`: otimiza chamadas internas das `.so`.
- Go: `GOOS=linux GOARCH=arm64 GOARM64=v9.2 CGO_ENABLED=0`.
- Rust: `RUSTFLAGS="-C target-cpu=cortex-a725 -C opt-level=3"`.

## Build local com Zig (sem container)

Para C/C++ sem dependência nativa e para crates isolados, dá para compilar no PC
em segundos, com a glibc fixada em 2.43:

```bash
source scripts/zig-env.sh
scripts/zig-build.sh crate sd              # -> dist/sd
scripts/zig-build.sh make ../zstd-1.5.7 zstd
scripts/verify.sh dist/*
```

O Zig resolve a raiz do problema do cross-gcc (glibc do host ≠ glibc do rodin,
linker scripts com caminho absoluto). Limites: sem sysroot, então pacote com
biblioteca nativa continua no `packages.yml`; Go continua no `targets.json`.
Detalhes, tempos medidos e armadilhas: **[docs/ZIG.md](docs/ZIG.md)**.

## Instalar no rodin

```bash
# binários (release ou artefato de uma run)
gh release download <tag> -D dist
sudo scripts/install.sh dist

# pacotes Arch
sudo pacman -U dist/*.pkg.tar.zst
```

Os binários vão para `/usr/local/bin`, que vem antes de `/usr/sbin` no PATH.
Rollback de binário: apagar o arquivo em `/usr/local/bin`; de pacote:
`pacman -R <nome>`.

## Limites conhecidos

- O GCC 14 do runner Ubuntu **não** conhece `-mcpu=cortex-a725`; por isso os
  binários são Go/Rust (toolchains próprias) e os pacotes C/C++ compilam no
  rootfs ALARM, que tem GCC 16.
- Runner: `ubuntu-24.04-arm` (arm64 nativo, gratuito em repositório público).
- `pkgrel` é incrementado (ou forçado via `pkgrel` no JSON) para o pacote vencer
  o binário genérico do repositório Arch.
