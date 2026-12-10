#!/usr/bin/env bash
# Gate de ABI/otimização de um binário ou de todos os executáveis de um diretório.
# Mesma checagem que os workflows fazem, para usar no build local com Zig.
#
#   scripts/verify.sh dist/fd dist/rg
#
# Regras: aarch64, GLIBC máxima <= 2.43, e conta instruções SVE2/dotprod
# (informativo: binário Go nunca tem SVE; Rust/C só se o código vetorizar).
set -euo pipefail

OBJDUMP=${OBJDUMP:-}
if [ -z "$OBJDUMP" ]; then
  if command -v aarch64-linux-gnu-objdump >/dev/null 2>&1; then
    OBJDUMP=aarch64-linux-gnu-objdump   # objdump do host é x86 e não desmonta aarch64
  else
    OBJDUMP=$(command -v llvm-objdump || command -v objdump)
  fi
fi
TETO="2.43"
rc=0

for alvo in "$@"; do
  if [ -d "$alvo" ]; then
    while IFS= read -r -d '' f; do
      [ -f "$f" ] || continue
      arquivo=$(file -b "$f")
      case "$arquivo" in *ELF*) "$0" "$f" || rc=1 ;; esac
    done < <(find "$alvo" -maxdepth 1 -type f -print0)
    continue
  fi

  [ -e "$alvo" ] || { echo "FALHA $alvo não existe"; rc=1; continue; }
  [ -L "$alvo" ] && alvo=$(readlink -f "$alvo")
  arq=$(file -b "$alvo")
  case "$arq" in
    *aarch64*) ;;
    *) echo "FALHA $(basename "$alvo"): não é aarch64 ($arq)"; rc=1; continue ;;
  esac

  max=$("$OBJDUMP" -T "$alvo" 2>/dev/null | grep -oE 'GLIBC_[0-9.]+' | sort -V | tail -1 || true)
  sve=$("$OBJDUMP" -d "$alvo" 2>/dev/null | grep -coE '\b(sdot|smmla|udot|ld1b|ld1w|bfdot)\b' || true)
  tam=$(du -h "$alvo" | cut -f1)
  if [ -z "$max" ]; then
    echo "ok    $(basename "$alvo") | estático | sve=$sve | $tam"
    continue
  fi
  if [ "$(printf '%s\n%s\n' "${max#GLIBC_}" "$TETO" | sort -V | tail -1)" != "$TETO" ]; then
    echo "FALHA $(basename "$alvo") | $max > $TETO | sve=$sve | $tam"
    rc=1
    continue
  fi
  echo "ok    $(basename "$alvo") | $max | sve=$sve | $tam"
done

exit $rc
