#!/usr/bin/env bash
set -euo pipefail

PROJ="$HOME/quicklisp/local-projects/browse-liminale"
OUT="$PROJ/build/out"
WEB="$PROJ/webpage"
FAUST="${FAUST2WAM_SRC:-$HOME/faust2wam}"

# each instrument needs $PROJ/src/<name>.dsp
INSTS=(pluck sine pad)

for inst in "${INSTS[@]}"; do
  rm -rf "$OUT/$inst"
  ( cd "${FAUST}" && node faust2wam.js "$PROJ/src/$inst.dsp" "$OUT/$inst")

  mkdir -p "$WEB/$inst"
  cp "$OUT/$inst/descriptor.json" "$OUT/$inst/dsp-meta.json" "$OUT/$inst/dsp-module.wasm" \
     "$OUT/$inst/index.js" "$OUT/$inst/types.d.ts" "$WEB/$inst/"
  if [ -f "$OUT/$inst/effect-module.wasm" ]; then
    cp "$OUT/$inst/effect-module.wasm" "$OUT/$inst/effect-meta.json" "$WEB/$inst/"
  else
    rm -f "$WEB/$inst/effect-module.wasm" "$WEB/$inst/effect-meta.json"
  fi
  # point imports at the shared runtime one level up, drop the GUI
  sed -i "s#'\./sdk/#'../sdk/#; s#'\./sdk-parammgr/#'../sdk-parammgr/#; s#\"\./faustwasm/#\"../faustwasm/#; /gui\.js/d; /createGui() {/,/^\t}/d" "$WEB/$inst/index.js"
  echo "built: $inst -> $WEB/$inst"
donex
