# Dev container

This directory defines a reproducible environment for building the app with
ECL and Emscripten.

It is based on the official Emscripten SDK image
([emscripten-core/emsdk/docker](https://github.com/emscripten-core/emsdk/tree/main/docker))
and adds:

- Emscripten `6.0.11` (the version ECL `26.5.5` is tested against)
- Host ECL `26.5.5` in `/opt/ecl/ecl-host` (also on `PATH` as `ecl`)
- The same ECL version cross-compiled to WebAssembly in `/opt/ecl/ecl-wasm`
- Quicklisp, copied into `~/quicklisp` on first start
- `ECL_SRC`, `ECL_HOST` and `ECL_WASM` set, matching the project's build scripts
- `~/ecl` symlinked to `/opt/ecl`, because `build/build-wasm.lsp` uses that path

## Usage

Open the repository in an IDE with Dev Containers support (VS Code: **Dev
Containers: Reopen in Container**, JetBrains IDEs: the Dev Containers tool
window), or from the command line:

```bash
devcontainer up --workspace-folder .
```

Inside the container:

```bash
./build/build-wasm.sh
cd webpage
python3 -m http.server 8000
```

Port `8000` is forwarded automatically (in JetBrains IDEs check the backend
control center → Ports if it is not).

## Lisp dependencies

The `layers-utils` and `liminale` systems are not part of this repository.
`build/build-wasm.sh` clones or updates them in `~/quicklisp/local-projects/`
on every run, so no manual setup is needed. This project itself is registered
with ASDF as `~/quicklisp/local-projects/browse-liminale/` (a directory of
symlinks back into the workspace, created by `post-create.sh`), so
`(ql:quickload :browse-liminale)` and the hardcoded paths in
`build/build-wasm.lsp` work.

## Rebuilding

The first image build compiles ECL twice and can take several minutes. Docker
caches the layers, so later builds only repeat changed steps. After changing
`Dockerfile` or to update ECL/Emscripten, run
**Dev Containers: Rebuild Container**.
