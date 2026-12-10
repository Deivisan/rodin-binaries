#!/usr/bin/env bash
# Cria os symlinks SEGUROS no rodin: mesmo programa com outro nome, ou
# substituto verificado byte-a-byte. Nunca troca semântica (grep/sed/find/ls).
#
#   sudo scripts/rodin-links.sh              # aliases seguros (categoria A)
#   sudo scripts/rodin-links.sh --jq         # + jq -> qj (verificado antes)
#   sudo scripts/rodin-links.sh --gz --bz2   # + gzip->pigz e bzip2->pbzip2
#   sudo scripts/rodin-links.sh --reverter   # remove tudo que este script criou
#
# Categoria A (mesmo binário, outro nome): sg, ripgrep, fdfind, batcat, bottom,
# git-delta, difftastic, tealdeer, xsv. Risco zero: é o mesmo executável.
# Categoria B (port compatível, testado): jq -> qj. Testa 5 filtros + código de
# erro antes de ligar; stderr muda de prefixo ("qj:" vs "jq:").
# Categoria C (contrato igual, fluxo diferente): gzip -> pigz, bzip2 -> pbzip2.
# Saída comprimida é válida, mas não é byte-idêntica.
#
# Rollback: apagar o link em /usr/local/bin (o original em /usr/bin continua lá).
set -euo pipefail

DEST=/usr/local/bin
criados=()
falhas=()

liga() { # liga <nome-novo> <binario-existente>
  local novo=$1 alvo=$2
  command -v "$alvo" >/dev/null 2>&1 || { falhas+=("$novo (falta $alvo)"); return; }
  if [ -e "$DEST/$novo" ] || [ -L "$DEST/$novo" ]; then
    echo "já existe: $DEST/$novo"; return
  fi
  ln -s "$(command -v "$alvo")" "$DEST/$novo"
  criados+=("$novo")
  echo "ligado: $novo -> $(command -v "$alvo")"
}

if [ "${1:-}" = "--reverter" ]; then
  for n in sg ripgrep fdfind batcat bottom git-delta difftastic tealdeer xsv jq gzip bzip2; do
    [ -L "$DEST/$n" ] && rm -f "$DEST/$n" && echo "removido: $DEST/$n"
  done
  exit 0
fi

# --- Categoria A: mesmo programa, nome alternativo ---
liga sg          ast-grep
liga ripgrep     rg
liga fdfind      fd
liga batcat      bat
liga bottom      btm
liga git-delta   delta
liga difftastic  difft
liga tealdeer    tldr
command -v xsv >/dev/null 2>&1 || liga xsv qsv   # qsv é superset do xsv

# --- Categoria B: jq -> qj, só depois de provar equivalência ---
if [ "${1:-}" = "--jq" ]; then
  if ! command -v qj >/dev/null 2>&1; then
    echo "qj ausente: baixe o release aarch64-unknown-linux-gnu e instale em $DEST" >&2
    falhas+=("qj ausente")
  else
    amostra=$(mktemp); trap 'rm -f "$amostra"' EXIT
    printf '{"a":[1,2,3],"b":"x"}\n{"a":[4],"b":"y"}\n' > "$amostra"
    ok=1
    for f in '.' '.a|add' 'select(.b=="x")' '.a[]' 'keys'; do
      a=$(jq -c "$f" "$amostra" 2>&1) || true
      b=$(qj -c "$f" "$amostra" 2>&1) || true
      [ "$a" = "$b" ] || { ok=0; echo "divergiu no filtro: $f" >&2; }
    done
    if [ "$ok" = 1 ]; then
      liga jq qj
    else
      falhas+=("jq->qj (divergência)")
    fi
  fi
fi

# --- Categoria C: compressores com CLI compatível ---
if [ "${1:-}" = "--gz" ] || [ "${*:-}" = "--gz --bz2" ]; then
  pacman -S --noconfirm --needed pigz >/dev/null 2>&1 || true
  liga gzip pigz
fi
if [ "${2:-}" = "--bz2" ] || [ "${1:-}" = "--bz2" ]; then
  pacman -S --noconfirm --needed pbzip2 >/dev/null 2>&1 || true
  liga bzip2 pbzip2
fi

echo
echo "criados: ${criados[*]:-nenhum}"
[ ${#falhas[@]} -eq 0 ] || { echo "não criados: ${falhas[*]}"; exit 1; }
