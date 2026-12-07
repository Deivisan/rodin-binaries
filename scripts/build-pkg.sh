#!/bin/bash
# Compila um pacote Arch Linux ARM dentro do rootfs oficial (container).
# Entrada: PKGDIR (nome do pacote no GitLab do Arch). Saída: /out/*.pkg.tar.zst
set -euo pipefail

ts() { date -u +%H:%M:%S; }
trap 'echo "[$(ts)] FALHOU na linha $LINENO (rc=$?)"' ERR

: "${PKGDIR:?PKGDIR nao definido}"
GLIBC_ALVO="2.43"

echo "[$(ts)] == alvo: $PKGDIR"
sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf
pacman-key --init >/dev/null 2>&1
pacman-key --populate archlinuxarm >/dev/null 2>&1
# chaves primeiro (rootfs do mirror pode estar defasado), depois upgrade completo
pacman -Sy --noconfirm archlinuxarm-keyring >/dev/null 2>&1 || true
pacman -Syu --noconfirm --needed base-devel git sudo >/dev/null
if [ -n "${EXTRA:-}" ]; then
  echo "[$(ts)] dependencias extras: $EXTRA"
  pacman -S --noconfirm --needed $EXTRA
fi

glibc=$(pacman -Q glibc | awk '{print $2}')
gcc=$(pacman -Q gcc | awk '{print $2}')
echo "[$(ts)] glibc=$glibc gcc=$gcc"
case "$glibc" in
  "$GLIBC_ALVO"*) echo "ABI do alvo confirmada" ;;
  *) echo "::error::glibc $glibc difere da $GLIBC_ALVO do rodin"; exit 1 ;;
esac

# -mcpu casa a CPU do aparelho; o GCC 16 do ALARM aceita cortex-a725.
# Mantem o hardening do ALARM (stack-protector, FORTIFY, stack-clash) e so acrescenta.
# O CFLAGS do makepkg.conf quebra em varias linhas com "\", entao le via shell.
BASE_CFLAGS=$(bash -c 'source /etc/makepkg.conf >/dev/null 2>&1; printf "%s" "$CFLAGS"')
# No aarch64 do GCC o -march tem PRECEDENCIA sobre o -mcpu: o -march=armv8-a do ALARM
# desligaria SVE2/i8mm/bf16. O -march e REMOVIDO e fica so o -mcpu, que ja traz o
# conjunto exato da CPU (armv9.2-a, sve2, sve2-bitperm, i8mm, bf16, dotprod, rcpc) —
# um -march explicito mais pobre removia o sve2-bitperm, que o A725 tem.
BASE_CFLAGS=$(echo "$BASE_CFLAGS" | sed -E 's/-march=[^ ]+//g')
# -fno-semantic-interposition: deixa o GCC otimizar chamadas internas das .so
# (libavcodec, libpoppler, libMagickCore) sem passar pela PLT.
NOVO_CFLAGS="$BASE_CFLAGS -mcpu=cortex-a725 -O3 -fno-semantic-interposition ${EXTRAFLAGS:-}"
cat >> /etc/makepkg.conf <<CONF
CFLAGS="$NOVO_CFLAGS"
CXXFLAGS="$NOVO_CFLAGS -Wp,-D_GLIBCXX_ASSERTIONS"
MAKEFLAGS="-j$(nproc)"
OPTIONS=(strip docs !libtool !staticlibs emptydirs zipman purge !debug !lto)
CONF
grep -E '^(CFLAGS|CXXFLAGS|MAKEFLAGS|OPTIONS)=' /etc/makepkg.conf | tail -4

printf 'int main(void){return 0;}\n' > /tmp/t.c
gcc -mcpu=cortex-a725 -O3 -o /tmp/t /tmp/t.c
echo "[$(ts)] gcc aceita -mcpu=cortex-a725"

id builder >/dev/null 2>&1 || useradd -m builder
mkdir -p /etc/sudoers.d
echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/builder

mkdir -p /build && chown builder /build
cd /build
url="https://gitlab.archlinux.org/archlinux/packaging/packages/${PKGDIR}/-/archive/main/${PKGDIR}-main.tar.gz"
curl -sL --retry 3 -o pkg.tar.gz "$url"
mkdir -p "$PKGDIR"
tar -xzf pkg.tar.gz -C "$PKGDIR" --strip-components=1
chown -R builder /build
cd "/build/$PKGDIR"

sed -i -E "s/^arch=\(.*\)/arch=('aarch64')/" PKGBUILD
# pkgrel + 1: o pacote passa a ser MAIS NOVO que o do repo (26.06-2 > 26.06-1),
# entao `pacman -Syu` nao troca por binario generico. Quando o upstream sobe a
# versao, o repo volta a ganhar (26.07-1 > 26.06-2) e a gente recompila.
pkgrel_atual=$(sed -nE 's/^pkgrel=(.*)/\1/p' PKGBUILD | head -1)
pkgrel_novo=$(( ${pkgrel_atual%%.*} + 1 ))
# Quando o pacote do repo ja foi compilado por nos uma vez, +1 empata com a
# versao instalada; PKGREL_OVERRIDE sobe o numero para o upgrade ser real.
if [ -n "${PKGREL_OVERRIDE:-}" ]; then pkgrel_novo=$PKGREL_OVERRIDE; fi
sed -i -E "s/^pkgrel=.*/pkgrel=$pkgrel_novo/" PKGBUILD
grep -E '^(pkgver|pkgrel)=' PKGBUILD | tr '\n' ' '; echo
if [ -n "${PATCH:-}" ]; then
  echo "[$(ts)] aplicando ajuste: $PATCH"
  eval "$PATCH"
fi
grep -E '^(pkgver|arch)=' PKGBUILD

echo "[$(ts)] iniciando makepkg"
sudo -u builder env PACKAGER="rodin aarch64" makepkg -sf --noconfirm --skippgpcheck --nocheck

shopt -s nullglob
pkgs=(./*.pkg.tar.zst ./*.pkg.tar.xz)
if [ ${#pkgs[@]} -eq 0 ]; then
  echo "::error::makepkg nao gerou pacote"
  exit 1
fi
cp -v "${pkgs[@]}" /out/
pacman -Scc --noconfirm >/dev/null 2>&1 || true
echo "[$(ts)] pacote pronto"
