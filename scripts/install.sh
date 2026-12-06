#!/usr/bin/env bash
# Instala binários baixados do rodin-binaries em /usr/local/bin (fora do pacman).
# Rollback: apagar o arquivo em /usr/local/bin (ou rodar com -r).
set -euo pipefail
SRC="${1:?uso: install.sh <dir-com-binarios>}"
for f in "$SRC"/*; do
  [ -f "$f" ] || continue
  b=$(basename "$f")
  install -m755 "$f" "/usr/local/bin/$b"
  echo "instalado /usr/local/bin/$b ($(stat -c%s "$f") bytes)"
done
