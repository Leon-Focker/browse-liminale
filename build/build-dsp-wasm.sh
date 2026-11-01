#!/usr/bin/env bash
set -euo pipefail

PROJ=~/quicklisp/local-projects/browse-liminale
DSP="$PROJ/src/pluck.dsp"
OUT="$PROJ/build/out/faustwasm"
WEB="$PROJ/webpage"

rm -rf "$OUT"
( cd ~/faustwasm && node scripts/faust2wasm.js "$DSP" "$OUT" -poly )

cp "$OUT/dsp-module.wasm" "$OUT/dsp-meta.json" "$WEB/"
if [ -f "$OUT/effect-module.wasm" ]; then
  cp "$OUT/effect-module.wasm" "$OUT/effect-meta.json" "$WEB/"
else
  rm -f "$WEB/effect-module.wasm" "$WEB/effect-meta.json"
fi
echo "done: $WEB"
