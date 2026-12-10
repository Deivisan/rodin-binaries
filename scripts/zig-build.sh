#!/usr/bin/env bash
# Build local aarch64/Cortex-A725 com Zig, no PC (sem container, sem sysroot).
#
#   scripts/zig-build.sh crate sd            -> dist/sd
#   scripts/zig-build.sh crate bottom        -> dist/btm (nome do binário != crate)
#   scripts/zig-build.sh make ../zstd-1.5.7 zstd
#   scripts/zig-build.sh configure ../pv-1.12.7 --disable-nls
#   scripts/zig-build.sh cmake ../btop-1.4.8  (precisa do toolchain cmake)
#
# Depois: scripts/verify.sh dist/*
set -euo pipefail

aqui=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=scripts/zig-env.sh
. "$aqui/zig-env.sh"

dist=${DIST:-$PWD/dist}
mkdir -p "$dist"
cmd=${1:?uso: zig-build.sh crate <nome> | make <dir> [alvo] | configure <dir> [flags] | cmake <dir> [flags]}
shift

case "$cmd" in
  crate)
    nome=${1:?informe o crate}
    shift || true
    cargo install --locked --target "$CARGO_TARGET" --root "$dist/.root" "$nome" "$@"
    cp -f "$dist/.root/bin/"* "$dist/"
    rm -rf "$dist/.root"
    ;;
  make)
    dir=${1:?informe o diretório}; shift || true
    make -C "$dir" -j"$(nproc)" CC="$ZIG_CC" CXX="$ZIG_CXX" "$@"
    ;;
  configure)
    dir=${1:?informe o diretório}; shift || true
    ( cd "$dir" && ./configure --host=aarch64-linux-gnu --build=x86_64-linux-gnu "$@" && make -j"$(nproc)" )
    ;;
  cmake)
    dir=${1:?informe o diretório}; shift || true
    cmake -S "$dir" -B "$dir/build-rodin" \
      -DCMAKE_TOOLCHAIN_FILE="$aqui/aarch64-zig.cmake" \
      -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF "$@"
    cmake --build "$dir/build-rodin" -j"$(nproc)"
    ;;
  *)
    echo "comando desconhecido: $cmd" >&2; exit 2 ;;
esac
