# Build local com Zig — aarch64 / Cortex-A725

Cross-compile para o rodin **no PC**, sem Docker, sem qemu e sem sysroot montado.
O Zig traz clang + lld + headers e *stubs* de glibc, então o binário sai com o
teto de glibc que a gente escolhe — **2.43**, a do aparelho — em vez da glibc do
host. Era exatamente isso que o cross-gcc com dois sysroots vinha errando
(ver `~/rodin-build/AUDITORIA.md`: binário exigindo `GLIBC_2.44`).

## Requisitos (PC)

| item | versão usada | para quê |
|---|---|---|
| `zig` | 0.17.1 (clang 22.1.8, lld 22) | C, C++, `ar`, `ranlib` |
| `llvm` | `llvm-strip` do sistema | strip de ELF aarch64 |
| `rustup` + target `aarch64-unknown-linux-gnu` | stable 1.100.1 | crates |
| `aarch64-linux-gnu-objdump` | binutils 2.4x | auditoria (`scripts/verify.sh`) |

O `objdump` do host é x86 e **não desmonta** aarch64 — `scripts/verify.sh` já
prefere o `aarch64-linux-gnu-objdump`.

## Alvo fixo

```
-target aarch64-linux-gnu.2.43
-mcpu=cortex_a725+aes+sha2+sha3
-O3 -fno-semantic-interposition
```

- `cortex_a725` no LLVM 22 já traz `sve2`, `sve-bitperm`, `i8mm`, `bf16`,
  `dotprod`, `lse`, `lse2`, `rcpc`, `mte`, `bti`.
- **aes/sha2/sha3 vêm desligados** nesse modelo de CPU. O `-###` mostra
  `-target-feature -aes`, `-sha2`, `-sha3`; por isso o `+aes+sha2+sha3`
  (mesma decisão do `RODIN_RUSTFLAGS` do opencode-rust-lts).
- `-fno-semantic-interposition` deixa o compilador otimizar chamadas internas.

## Uso

```bash
cd ~/Projetos/rodin-binaries
source scripts/zig-env.sh          # exporta CC, CXX, AR, RANLIB, STRIP, RUSTFLAGS, linker do cargo

# C / C++ direto
"$CC"  -O3 app.c   -o app
"$CXX" -O3 app.cpp -o app

# projetos
scripts/zig-build.sh crate sd                         # -> dist/sd
scripts/zig-build.sh crate bottom                     # -> dist/btm
scripts/zig-build.sh make       ../zstd-1.5.7 zstd
scripts/zig-build.sh configure  ../pv-1.12.7 --disable-nls
scripts/zig-build.sh cmake      ../btop-1.4.8         # -DBUILD_TESTING=OFF por padrão

# gate de ABI/otimização antes de instalar
scripts/verify.sh dist/*

# instalar no celular (fora do pacman)
scp dist/* deivicel:/tmp/ && ssh deivicel 'sudo scripts/install.sh /tmp'
```

`scripts/verify.sh` falha se o arquivo não for aarch64 ou se exigir GLIBC acima
de **2.43**, e imprime a contagem de `sdot/smmla/udot/ld1b/ld1w/bfdot`.

## Medido neste PC (Ryzen 7 5700G, 16 threads, zig 0.17.1)

| projeto | tipo | tempo | GLIBC máx | SVE/dotprod | tamanho |
|---|---|---|---|---|---|
| lz4 1.11.1 | C, make | **2,0 s** | 2.34 | 11 | 2,2 M |
| zstd 1.5.7 | C, make | **5,6 s** | 2.34 | 177 | 4,7 M |
| pv 1.12.7 | C, autotools | **12 s** | 2.38 | 0 | 1,4 M |
| sd 1.0.0 | Rust, cargo+zig | **19 s** | 2.34 | 1 | 2,0 M |
| btop 1.4.8 | C++, cmake | **30 s** | 2.34 | 58 | 32 M (sem strip) |

Referência: o `packages.yml` no GitHub Actions leva ~10 min por pacote, porque
importa o rootfs do ALARM e roda `makepkg`. Para C/C++ **sem dependências
nativas**, o Zig local é ~20–100× mais rápido e itera no PC.

## Armadilhas (todas encontradas na prática)

1. **`-mcpu` do Zig é com underscore**: `cortex_a725`. Com hífen, o Zig lê
   `cortex` e tenta `-a725` como feature → `error: unknown CPU: 'cortex'`.
2. **Cripto não vem junto**: sem `+aes+sha2+sha3` o binário não usa AES/SHA.
   Em `curl`/`openssl`/`tor` isso é ganho real perdido.
3. **rustc injeta `--fix-cortex-a53-843419`**, que o lld do Zig não conhece.
   O `scripts/zig-linker` descarta o flag (o A725 não é A53).
4. **C++ sai com libc++/libunwind estáticas**, não libstdc++. Ótimo para
   binário standalone (btop); **ruim** para `.so` que outros programas carregam.
5. **Sem sysroot**: bibliotecas do ALARM (openssl, ncurses, icu, harfbuzz) não
   existem para o alvo. `find_package` acha a lib **do host** e o link quebra
   com `incompatible with aarch64linux` — por isso `BUILD_TESTING=OFF` no cmake.
   Projeto com dependência nativa continua no `packages.yml`.
6. **Go não ganha nada**: o compilador Go não gera SVE. Alvo Go fica no
   `targets.json` (`GOARM64=v9.2`, `CGO_ENABLED=0`).

## Quando usar cada caminho

| situação | caminho |
|---|---|
| crate Rust isolado, C/C++ sem deps | **Zig local** (`scripts/zig-*`) |
| pacote Arch, `.so`, dependência nativa (ffmpeg, poppler, icu, openssl) | **`packages.yml`** (ALARM, gcc 16, glibc 2.43) |
| binário Go, versão pinada, release reproduzível | **`targets.json`** (runner ARM) |

## Candidatos já mapeados

Sem dependência nativa, prontos para o caminho Zig (o resto do lote que hoje é
build manual no PC): `lz4`, `zstd`, `xz`, `jq` (precisa compilar oniguruma antes
como estática), `less`, `pv`, `unzip`, `wget`, `rsync`, `nano`, `btop`, `hexyl`.
Com dependência nativa — `curl` (openssl), `libcurl-*`, `git`, `sqlite`,
`imagemagick`, `tesseract`, `poppler`, `ffmpeg` — seguem no `packages.yml`.
