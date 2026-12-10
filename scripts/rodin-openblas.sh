#!/usr/bin/env bash
# Aponta o BLAS/LAPACK do rodin para o OpenBLAS.
#
# O pacote `openblas` do ALARM instala só /usr/lib/libopenblas.so.0 (não declara
# provides de blas/cblas/lapack). Quem consome (numpy, vtk, opencv) linka em
# libblas.so.3 / libcblas.so.3 / liblapack.so.3 — então a troca é por symlink.
# Os arquivos pertencem a blas/cblas/lapack; um `pacman -Syu` que atualize esses
# três desfaz a troca. Rode este script de novo depois de cada atualização.
#
#   sudo scripts/rodin-openblas.sh            # aplica e mede
#   sudo scripts/rodin-openblas.sh --reverter # volta ao BLAS de referência
#
# Medido no POCO X7 Pro: 3,3 -> 74 GFLOPS fp64 e 3,5 -> 164 GFLOPS fp32.
set -euo pipefail

ALVO=/usr/lib/libopenblas.so.0
MEDIR=1

if [ "${1:-}" = "--reverter" ]; then
  pacman -S --noconfirm blas cblas lapack
  MEDIR=0
else
  pacman -S --noconfirm --needed openblas
  for l in libblas.so.3 libcblas.so.3 liblapack.so.3; do
    atual=$(readlink -f "/usr/lib/$l" 2>/dev/null || true)
    if [ "$atual" = "$ALVO" ]; then
      echo "já ok: $l"
    else
      ln -sfn "$ALVO" "/usr/lib/$l"
      echo "reapontado: $l -> $ALVO (antes: ${atual:-quebrado})"
    fi
  done
fi

if [ "$MEDIR" = 1 ]; then
  python3 - <<'PY'
import numpy as np, time
n = 1200
a = np.random.rand(n, n)
a @ a
melhor = min((lambda t: (a @ a, time.perf_counter() - t)[1])(time.perf_counter()) for _ in range(3))
print(f"numpy {np.__version__} fp64 {n}x{n}: {melhor*1000:.1f} ms ({2*n**3/melhor/1e9:.1f} GFLOPS)")
PY
fi
