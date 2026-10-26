# Browse-Liminale

Hosting my liminale system for live music generation in the Browser via an WASM app.

## Structure of this Project

```
test-app/
├── README.md             
├── test-app.asd          ASDF-System and dependencies.
├── src/
│   └── app.lsp           Lisp-Code for the app / JS interface.
├── build/
│   ├── build-wasm.lsp    load the system in ecl, compile each file, then compile the .a
│   ├── build-wasm.sh     builds webpage/app.js and app.wasm.
│   ├── wrapper.c         C-Bridge between JavaScript and ECL.
│   └── out/              tmp files.
└── webpage/
    ├── index.html        The Test-Webpage.
    └── app.js, app.wasm  The output from the WASM build.
```

## AI Notice

The C and JS Code, as well as the .sh script were written with the help of generative AI, as I am too thick to understand everything that's happening there in every detail. I aim to replace these parts with proper solutions in the future.


# Building

## Requirements

These need to be built and installed once per machine:

- Emscripten
- Host-ECL
- ECL for Wasm (same version)
- Quicklisp in ECL to load systems and dependencies.

- All lisp files and packages for the program must be findable by ASDF, for example by living in ~/quicklisp/local-projects/

## Run

When ECL and Emscripten are installed, make sure these variables are set from the ecl dir (for example ~/ecl/):
```
export ECL_SRC=`pwd`
export ECL_HOST=${ECL_SRC}/ecl-host
export ECL_WASM=${ECL_SRC}/ecl-wasm
```

Then load Emscripten (for example from ~/emsdk/):
```
source ~/emsdk/emsdk_env.sh 
emcc --version
```

Then you should be able to run the build script:
```
chmod +x ./build/build-wasm.sh && ./build/build-wasm.sh
```

This compiles the Lisp Code into WASM objects and bundles them into a library. build-wasm.lsp writes the compiled library to build/out/ (via the OUT_DIR environment variable set by build-wasm.sh). This library is then linked with the ECL runtime into app.js and app.wasm into ./webpage/

You can view the generated Page with:
```
cd webpage
python3 -m http.server
```
then open http://localhost:8000/.
