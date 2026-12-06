#!/bin/bash
# Compila um pacote Arch Linux ARM dentro do rootfs oficial (container).
# Entrada: PKGDIR (nome do pacote no GitLab do Arch). Saída: /out/*.pkg.tar.zst
set -euo pipefail

: "${PKGDIR:?PKGDIR nao definido}"
GLIBC_ALVO="2.43"

echo "== alvo: $PKGDIR"
sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf
pacman-key --init >/dev/null 2>&1
pacman-key --populate archlinuxarm >/dev/null 2>&1
pacman -Syy --noconfirm >/dev/null
pacman -S --noconfirm --needed base-devel git sudo >/dev/null

glibc=$(pacman -Q glibc | awk '{print $2}')
gcc=$(pacman -Q gcc | awk '{print $2}')
echo "glibc=$glibc gcc=$gcc"
case "$glibc" in
  "$GLIBC_ALVO"*) echo "ABI do alvo confirmada" ;;
  *) echo "::error::glibc $glibc difere da $GLIBC_ALVO do rodin"; exit 1 ;;
esac

# -mcpu casa a CPU do aparelho; o GCC 16 do ALARM aceita cortex-a725.
cat >> /etc/makepkg.conf <<CONF
CFLAGS="-mcpu=cortex-a725 -O3 -pipe -fno-plt"
CXXFLAGS="-mcpu=cortex-a725 -O3 -pipe -fno-plt"
MAKEFLAGS="-j$(nproc)"
OPTIONS=(strip docs !libtool !staticlibs emptydirs zipman purge !debug !lto)
CONF
grep -E '^(CFLAGS|MAKEFLAGS|OPTIONS)=' /etc/makepkg.conf | tail -3

printf 'int main(void){return 0;}\n' > /tmp/t.c
gcc -mcpu=cortex-a725 -O3 -o /tmp/t /tmp/t.c
echo "gcc aceita -mcpu=cortex-a725"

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
grep -E '^(pkgver|arch)=' PKGBUILD

PACKAGER="rodin aarch64" sudo -u builder makepkg -sf --noconfirm --skippgpcheck --nocheck

shopt -s nullglob
pkgs=(./*.pkg.tar.zst ./*.pkg.tar.xz)
if [ ${#pkgs[@]} -eq 0 ]; then
  echo "::error::makepkg nao gerou pacote"
  exit 1
fi
cp -v "${pkgs[@]}" /out/
