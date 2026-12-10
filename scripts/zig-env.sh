#!/usr/bin/env bash
# Ambiente de cross-compile aarch64/Cortex-A725 com Zig, sem container e sem sysroot.
#
#   source scripts/zig-env.sh
#
# Zig (>= 0.15) traz clang + lld + headers e stubs de glibc, então o binário sai
# com o teto de glibc que a gente escolher (aqui 2.43, a do rodin) em vez da glibc
# do host. Foi isso que o cross-gcc com dois sysroots vinha errando.
#
# Uso típico:
#   source scripts/zig-env.sh
#   "$CC" -O3 app.c -o app            # C
#   "$CXX" -O3 app.cpp -o app         # C++ (libc++ estática)
#   cargo install --target aarch64-unknown-linux-gnu --root dist sd
#   make -j16                          # autotools/cmake respeitam CC/CXX
#
# Cuidados documentados em docs/ZIG.md: -mcpu=cortex_a725 NÃO liga aes/sha2/sha3
# (por isso o +aes+sha2+sha3), C++ sai com libc++ e não libstdc++, e Go não
# aproveita nada disso (para Go use targets.json).

# Descobre o diretório do script tanto em bash quanto em zsh (o shell do Deivi).
if [ -n "${BASH_SOURCE[0]:-}" ]; then
  _ZIG_AQUI=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
elif [ -n "${ZSH_VERSION:-}" ]; then
  _ZIG_AQUI=$(cd "$(dirname "${(%):-%x}")" && pwd)
else
  _ZIG_AQUI=$(pwd)
fi

# Zig 0.18 (clang 23 / lld). Aceita um ZIG explícito; senão usa o dev local
# instalado em ~/.local (zig-x86_64-linux-0.18*), senão o do PATH.
if [ -z "${ZIG:-}" ]; then
  ZIG=$(ls -d "$HOME"/.local/zig-*0.18*/zig 2>/dev/null | sort -V | tail -1 || true)
  [ -n "$ZIG" ] || ZIG=$(command -v zig)
fi
export ZIG

ZIG_GLIBC="2.43"
ZIG_TRIPLE="aarch64-linux-gnu.${ZIG_GLIBC}"
ZIG_CPU="cortex_a725"           # ARMv9.2-A: sve2, sve-bitperm, i8mm, bf16, dotprod, lse2, rcpc
ZIG_CPU_FEATURES="aes+sha2+sha3" # cripto é opcional no v9.2 e o modelo da CPU vem sem ela
ZIG_OPTFLAGS="-O3 -fno-semantic-interposition"

export ZIG_CC="$_ZIG_AQUI/zig-cc"
export ZIG_CXX="$_ZIG_AQUI/zig-cxx"
export CC="$ZIG_CC"
export CXX="$ZIG_CXX"
export AR="$_ZIG_AQUI/zig-ar"
export RANLIB="$_ZIG_AQUI/zig-ranlib"
export STRIP="$_ZIG_AQUI/zig-strip"

# Rust: o rustup fornece o std de aarch64-unknown-linux-gnu; o Zig entra só como
# linker (é o que permite fixar a glibc em 2.43).
export CARGO_TARGET=aarch64-unknown-linux-gnu
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER="$_ZIG_AQUI/zig-linker"
export RUSTFLAGS="-C target-cpu=cortex-a725 -C target-feature=+aes,+sha2,+sha3"

# Pkg-config e cmake de cross não têm sysroot aarch64 aqui: dependências nativas
# (openssl, ncurses, icu...) continuam sendo trabalho do packages.yml no ALARM.
export PKG_CONFIG_ALLOW_CROSS=1
