#!/usr/bin/env bash
# Builds webpage/app.js and webpage/app.wasm.
# Prerequisites (see README, "Run"): ECL_HOST and ECL_WASM are set and emsdk is loaded.
#   chmod +x build-wasm.sh && ./build-wasm.sh
set -euo pipefail

: "${ECL_HOST:?ECL_HOST is not set, see README (Run)}"
: "${ECL_WASM:?ECL_WASM is not set, see README (Run)}"
command -v emcc >/dev/null || { echo "Error: emcc not found. First run: source ~/emsdk/emsdk_env.sh" >&2; exit 1; }
: "${EMSDK:?EMSDK is not set. First run: source ~/emsdk/emsdk_env.sh}"

HERE="$(cd "$(dirname "$0")" && pwd)"       # build/
WEB="$(dirname "$HERE")/webpage"             # webpage/
OUT="$HERE/out"                              # temporary files
export OUT_DIR="$OUT"                        # for build-wasm.lsp: write the library to $OUT_DIR

# 1. Provide nm for WASM objects (GNU nm cannot read WASM)
[ -x "$EMSDK/upstream/bin/llvm-nm" ] || { echo "Error: $EMSDK/upstream/bin/llvm-nm not found." >&2; exit 1; }
mkdir -p "$OUT/bin"
ln -sf "$EMSDK/upstream/bin/llvm-nm" "$OUT/bin/nm"
export PATH="$OUT/bin:$PATH"

# 2. Remove old native objects, otherwise they end up in the WASM archive
rm -rf "$HOME/.cache/common-lisp"
rm -f "$OUT"/lib*.a

# 3. Compile the Lisp code to WASM objects and bundle them into a library
"$ECL_HOST/bin/ecl" --load "$HERE/build-wasm.lsp"

LIB="$OUT/libbrowse-liminale.a"
if [ ! -f "$LIB" ]; then
  echo "Error: $LIB was not created. Files in $OUT:" >&2
  ls "$OUT" >&2 || true
  exit 1
fi

# 4. Link with the ECL runtime into app.js and app.wasm
mkdir -p "$WEB"
emcc "$HERE/wrapper.c" "$LIB" \
  "$ECL_WASM/libecl.a" "$ECL_WASM/libeclgc.a" "$ECL_WASM/libeclgmp.a" \
  -I"$ECL_WASM" -o "$WEB/app.js" \
  -sSTACK_SIZE=1048576 \
  -sALLOW_MEMORY_GROWTH=1 \
  -sEXPORTED_FUNCTIONS=_main,_eval_lisp \
  -sEXPORTED_RUNTIME_METHODS=ccall,cwrap,HEAPF64

echo "Done. Next:  cd $WEB && python3 -m http.server"
echo "Then open in the browser: http://localhost:8000/"
