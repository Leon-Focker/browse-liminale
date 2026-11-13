# Dev container for the ECL + WebAssembly project.
#
# Base image: the official Emscripten SDK container
# https://github.com/emscripten-core/emsdk/tree/main/docker
#
# ECL 26.5.5 is built twice:
#   * ecl-host: native compiler used to run the build script
#   * ecl-wasm: the same version cross-compiled with Emscripten
#
# Both are installed below /opt/ecl and exposed through ECL_SRC, ECL_HOST and
# ECL_WASM (see devcontainer.json).

ARG EMSCRIPTEN_VERSION=6.0.11
FROM emscripten/emsdk:${EMSCRIPTEN_VERSION}

# emsdk_env.sh needs bash; Docker's default /bin/sh cannot determine its path.
SHELL ["/bin/bash", "-c"]

ARG ECL_VERSION=26.5.5
ARG ECL_ROOT=/opt/ecl
ARG QUICKLISP_URL=https://beta.quicklisp.org/quicklisp.lisp

ENV DEBIAN_FRONTEND=noninteractive

# Build dependencies for ECL, plus small tools used while working on the project.
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        autoconf \
        automake \
        libtool \
        bison \
        file \
        libffi-dev \
        libgmp-dev \
        libncurses-dev \
        pkg-config \
        rlwrap \
    ; \
    rm -rf /var/lib/apt/lists/*

# The image already contains an "ubuntu" user with UID/GID 1000, which is used
# as the non-root devcontainer user. Give it passwordless sudo.
RUN set -eux; \
    echo "ubuntu ALL=(root) NOPASSWD:ALL" > /etc/sudoers.d/ubuntu; \
    chmod 0440 /etc/sudoers.d/ubuntu

# Pre-create these so bind mounts below ~/quicklisp/local-projects do not leave
# root-owned parent directories that post-create.sh cannot write to.
RUN set -eux; \
    mkdir -p /home/ubuntu/quicklisp/local-projects; \
    chown -R ubuntu:ubuntu /home/ubuntu/quicklisp

# Make the SDK environment available to login shells as well. The image already
# sets EMSDK and PATH, but activation also picks up the correct Node.js version.
RUN printf '%s\n' \
        'export EMSDK=/emsdk' \
        '[ -f /emsdk/emsdk_env.sh ] && . /emsdk/emsdk_env.sh >/dev/null 2>&1' \
        > /etc/profile.d/emsdk.sh

# ---------------------------------------------------------------------------
# Host ECL
# ---------------------------------------------------------------------------

RUN set -eux; \
    git clone --depth 1 --branch "${ECL_VERSION}" \
        https://gitlab.com/embeddable-common-lisp/ecl.git "${ECL_ROOT}/ecl-src"; \
    cd "${ECL_ROOT}/ecl-src"; \
    ./configure --prefix="${ECL_ROOT}/ecl-host"; \
    make -j"$(nproc)"; \
    make install; \
    "${ECL_ROOT}/ecl-host/bin/ecl" --version

# Quicklisp is installed once in the image and copied into the user's home by
# post-create.sh, so the user owns a writable installation.
RUN set -eux; \
    curl -fsSL "${QUICKLISP_URL}" -o /tmp/quicklisp.lisp; \
    "${ECL_ROOT}/ecl-host/bin/ecl" \
        --load /tmp/quicklisp.lisp \
        --eval '(quicklisp-quickstart:install :path "/opt/quicklisp/")' \
        --eval '(quit)'; \
    rm -f /tmp/quicklisp.lisp

# ---------------------------------------------------------------------------
# ECL cross-compiled for WebAssembly
# ---------------------------------------------------------------------------

# emconfigure sets HOST_CC to emsdk's clang, which cannot compile native host
# tools. ECL's bundled GMP needs such a compiler for its generators.
# --profiling-funcs keeps a name section in the wasm module; without it,
# binaryen 133's --spill-pointers pass cannot locate the stack pointer.

ARG WASM_EH_FLAGS="-fwasm-exceptions -sSUPPORT_LONGJMP=wasm"
ENV EMCC_CFLAGS="${WASM_EH_FLAGS}"
ENV WASM_EH_FLAGS="${WASM_EH_FLAGS}"

RUN set -eux; \
    EMSDK_QUIET=1 . /emsdk/emsdk_env.sh; \
    cd "${ECL_ROOT}/ecl-src"; \
    rm -rf build Makefile; \
    export ECL_TO_RUN="${ECL_ROOT}/ecl-host/bin/ecl"; \
    emconfigure env HOST_CC=/usr/bin/gcc HOST_CXX=/usr/bin/g++ \
        LDFLAGS=--profiling-funcs ./configure \
        --host=wasm32-unknown-emscripten \
        --build="$(gcc -dumpmachine)" \
        --with-cross-config="${ECL_ROOT}/ecl-src/src/util/wasm32-unknown-emscripten.cross_config" \
        --prefix="${ECL_ROOT}/ecl-wasm" \
        --disable-shared \
        --with-tcp=no \
        --with-cmp=no \
        --enable-gmp=portable \
        --with-dffi=no; \
    emmake make -j"$(nproc)"; \
    emmake make install; \
    cp build/bin/ecl.js build/bin/ecl.wasm "${ECL_ROOT}/ecl-wasm/"; \
    node "${ECL_ROOT}/ecl-wasm/ecl.js" \
        --eval '(format t "ECL for WebAssembly is working.~%")' \
        --eval '(quit)'; \
    rm -rf build Makefile; \
    rm -rf "${ECL_ROOT}/ecl-src/.git"

# The ECL build ran emcc as root, which leaves some cache subdirectories
# owned by root. Make the whole cache writable for the non-root devcontainer
# user, like the emsdk image does for its build stage.
RUN chmod -R a+rwX /emsdk/upstream/emscripten/cache

ENV ECL_SRC="${ECL_ROOT}" \
    ECL_HOST="${ECL_ROOT}/ecl-host" \
    ECL_WASM="${ECL_ROOT}/ecl-wasm" \
    PATH="/opt/ecl/ecl-host/bin:${PATH}"

WORKDIR /workspaces

# ---------------------------------------------------------------------------
# Faust
# ---------------------------------------------------------------------------

# ARG FAUSTWASM=/faustwasm

# RUN git clone --depth 1 https://github.com/grame-cncm/faustwasm.git ${FAUSTWASM} \
#     && cd ${FAUSTWASM} \
#     && npm install \
#     && npm run build
   
# RUN chmod -R a+rwX ${FAUSTWASM}

# # Runtime variable pointing at the faustwasm source
# ENV FAUSTWASM_SRC=${FAUSTWASM}

ARG FAUST2WAM=/faust2wam

RUN git clone --depth 1 https://github.com/Fr0stbyteR/faust2wam.git ${FAUST2WAM} \
    && cd ${FAUST2WAM} \
    && npm install \
    && npm run build
    
RUN chmod -R a+rwX ${FAUST2WAM}

# Runtime variable pointing at the faust2wam source
ENV FAUST2WAM_SRC=${FAUST2WAM}
