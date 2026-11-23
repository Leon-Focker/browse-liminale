#!/usr/bin/env bash
set -euo pipefail

PROJ="$HOME/quicklisp/local-projects/browse-liminale"
OUT="$PROJ/build/out"
WEB="$PROJ/webpage"
FAUST="${FAUSTWASM_SRC:-$HOME/faustwasm}"

# each instrument needs $PROJ/src/<name>.dsp
INSTS=(pluck sine pad guitar gong noise master)

for inst in "${INSTS[@]}"; do
  rm -rf "$OUT/$inst"
  ( cd "${FAUST}" && node scripts/faust2wasm.js "$PROJ/src/$inst.dsp" "$OUT/$inst" -ftz 2)

  mkdir -p "$WEB/$inst"
  cp "$OUT/$inst/dsp-module.wasm" "$OUT/$inst/dsp-meta.json" "$WEB/$inst/"
  if [ -f "$OUT/$inst/effect-module.wasm" ]; then
    cp "$OUT/$inst/effect-module.wasm" "$OUT/$inst/effect-meta.json" "$WEB/$inst/"
  else
    rm -f "$WEB/$inst/effect-module.wasm" "$WEB/$inst/effect-meta.json"
  fi
  echo "built: $inst -> $WEB/$inst"
done
