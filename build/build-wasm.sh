#!/usr/bin/env bash
# Builds webpage/app.js and webpage/app.wasm.
# Prerequisites (see README, "Run"): ECL_HOST and ECL_WASM are set and emsdk is loaded.
#   chmod +x ./build/build-wasm.sh && ./build/build-wasm.sh
set -euo pipefail

: "${ECL_HOST:?ECL_HOST is not set, see README (Run)}"
: "${ECL_WASM:?ECL_WASM is not set, see README (Run)}"
command -v emcc >/dev/null || { echo "Error: emcc not found. First run: source ~/path/to/emsdk/emsdk_env.sh" >&2; exit 1; }
: "${EMSDK:?EMSDK is not set. First run: source ~/path/to/emsdk/emsdk_env.sh}"

WASM_EH_FLAGS="${WASM_EH_FLAGS:--fwasm-exceptions -sSUPPORT_LONGJMP=wasm}"
export WASM_EH_FLAGS

HERE="$(cd "$(dirname "$0")" && pwd)"        # build/
SRC="$(dirname "$HERE")/src"                 # src/
WEB="$(dirname "$HERE")/webpage"             # webpage/
OUT="$HERE/out"                              # temporary files
export OUT_DIR="$OUT"                        # for build-wasm.lsp: write the library to $OUT_DIR

# 1. Pull the Lisp dependencies into Quicklisp's local-projects
LOCAL_PROJECTS="$HOME/quicklisp/local-projects"
mkdir -p "$LOCAL_PROJECTS"

pull_dependency() {
  local name="$1" url="$2"
  local dir="$LOCAL_PROJECTS/$name"
  if [ -d "$dir/.git" ]; then
    echo "Updating $name in $dir"
    git -C "$dir" pull --rebase --autostash
  else
    echo "Cloning $name into $dir"
    git clone "$url" "$dir"
  fi
}

pull_dependency layers-utils "https://github.com/Leon-Focker/layers-utils.git"
pull_dependency liminale "https://github.com/Leon-Focker/liminale.git"

# 2. Provide nm for WASM objects (GNU nm cannot read WASM)
[ -x "$EMSDK/upstream/bin/llvm-nm" ] || { echo "Error: $EMSDK/upstream/bin/llvm-nm not found." >&2; exit 1; }
mkdir -p "$OUT/bin"
ln -sf "$EMSDK/upstream/bin/llvm-nm" "$OUT/bin/nm"
export PATH="$OUT/bin:$PATH"

# 3. Remove old native objects, otherwise they end up in the WASM archive
rm -rf "$HOME/.cache/common-lisp"
rm -f "$OUT"/lib*.a

# 4. Compile the Lisp code to WASM objects and bundle them into a library
"$ECL_HOST/bin/ecl" --load "$HERE/build-wasm.lsp"

LIB="$OUT/libbrowse-liminale.a"
if [ ! -f "$LIB" ]; then
  echo "Error: $LIB was not created. Files in $OUT:" >&2
  ls "$OUT" >&2 || true
  exit 1
fi

# 5. Link with the ECL runtime into app.js and app.wasm
mkdir -p "$WEB"
emcc $WASM_EH_FLAGS "$SRC/wrapper.c" "$LIB" \
  "$ECL_WASM/libecl.a" "$ECL_WASM/libeclgc.a" "$ECL_WASM/libeclgmp.a" \
  -I"$ECL_WASM" -o "$WEB/app.js" \
  -sSTACK_SIZE=1048576 \
  -sALLOW_MEMORY_GROWTH=1 \
  -sEXPORTED_FUNCTIONS=_main,_eval_lisp \
  -sEXPORTED_RUNTIME_METHODS=ccall,cwrap,HEAPF64,HEAPU8

echo "Done. Wrote $WEB/app.js and $WEB/app.wasm."
