#!/usr/bin/env bash
# One-time setup executed by the devcontainer after it has been created.
# Runs as the non-root container user.
set -euo pipefail

ECL_HOST="${ECL_HOST:-/opt/ecl/ecl-host}"
WORKSPACE="${CONTAINER_WORKSPACE_FOLDER:-$PWD}"
QUICKLISP_HOME="${HOME}/quicklisp"

# build/build-wasm.lsp still refers to ~/ecl/ecl-wasm directly.
if [ ! -e "${HOME}/ecl" ]; then
    ln -s /opt/ecl "${HOME}/ecl"
fi

# Quicklisp is pre-installed in the image; give the user a writable copy.
mkdir -p "${QUICKLISP_HOME}"
if [ ! -f "${QUICKLISP_HOME}/setup.lisp" ]; then
    cp -a /opt/quicklisp/. "${QUICKLISP_HOME}/"
fi

# ECL loads only the first existing file from ("~/.ecl" "~/.eclrc").
ECL_INIT="${HOME}/.eclrc"
if [ -e "${HOME}/.ecl" ]; then
    ECL_INIT="${HOME}/.ecl"
fi

# build-wasm.lsp uses ql:quickload, so Quicklisp must be loaded at startup.
if ! grep -qsF '(load "~/quicklisp/setup.lisp")' "${ECL_INIT}"; then
    printf '%s\n' '(load "~/quicklisp/setup.lisp")' >> "${ECL_INIT}"
fi

# build-wasm.lsp refers to ~/quicklisp/local-projects/browse-liminale/src/browse-liminale-app.lsp.
# ASDF does not follow a symlinked directory, so use a real directory whose
# entries point back into the workspace.
PROJECT_LINK="${QUICKLISP_HOME}/local-projects/browse-liminale"
# Remove a stale registration from the predecessor project, if present.
LEGACY_LINK="${QUICKLISP_HOME}/local-projects/test-app"
if [ -e "${LEGACY_LINK}" ] || [ -L "${LEGACY_LINK}" ]; then
    rm -rf "${LEGACY_LINK}"
fi
if [ -L "${PROJECT_LINK}" ]; then
    rm -f "${PROJECT_LINK}"
fi
mkdir -p "${PROJECT_LINK}"
for entry in "${WORKSPACE}"/*; do
    ln -sfn "${entry}" "${PROJECT_LINK}/"
done

# layers-utils and liminale are not part of this repository; build/build-wasm.sh
# clones or updates them in ~/quicklisp/local-projects on every run.

# Smoke test: both Quicklisp and the host ECL must work.
"${ECL_HOST}/bin/ecl" \
    --eval '(format t "ECL ~a, Quicklisp ~:[missing~;loaded~]~%" (lisp-implementation-version) (find-package :ql))' \
    --eval '(quit)'
