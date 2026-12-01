# Browse-Liminale

Hosting my liminale system for live music generation in the Browser via a WASM app using mainly Lisp/ECL and Faust.

## Structure of this Project

```
test-app/
├── README.md             
├── test-app.asd		ASDF-System and dependencies.
├── src/
│   └── app.lsp			Lisp-Code for the app / JS interface.
│   ├── wrapper.c         	C-Bridge between JavaScript and ECL.
│   ├── pluck.dsp         	Faust DSP Code.
├── build/
│   ├── build-wasm.lsp		load the system in ecl, compile each file, then compile the .a
│   ├── build-wasm.sh     	builds webpage/app.js and app.wasm.
│   └── out/              	tmp files.
└── webpage/
    ├── index.html		The Test-Webpage.
    ├── other .js and wasm      FaustWasm Api.
    ├── app.js, app.wasm        The compiled Lisp App (not included in repo).
    └── pluck/                  Compiled dsp instruments are foudn in separate directories (not included in repo).

```

## AI Notice

The Code in src/wrapper.c, the .sh build scripts and the Code for offline rendering was written with the help of generative AI, as I am too thick to understand everything that's happening there in every detail. I aim to replace these parts with proper solutions in the future.


# Building the Lisp Program

## Requirements

These need to be built and installed once per machine:

- Emscripten
- Host-ECL
- ECL for Wasm (same version)
- Quicklisp in ECL to load systems and dependencies.
- faustwasm

- All lisp files and packages for the program must be findable by ASDF, for example by living in ~/quicklisp/local-projects/

## Build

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

To build the Faust DSP Instruments, install faustwasm (https://github.com/grame-cncm/faustwasm). Then call the build script (which assumes faustwasm to be found at ~/faustwasm).
```
chmod +x ./build/build-dsp-wasm.sh && ./build/build-dsp-wasm.sh
```

You can view the generated Page with:
```
cd webpage
python3 -m http.server
```
then open http://localhost:8000/.

# Building the Faust DSP

Follow the instructions for installation/Usage of the faustwasm framework here: https://github.com/grame-cncm/faustwasm.

Then build the dsp Program using the ./build/build-dsp-wasm.sh script (adjust the path to the browse-liminale project set at the beginning of this script).

# Docker

All of the build instructions above can alternatively be done automatically within the Docker Container. On WSL with podman this could be done like this:

Start the container

```
devcontainer up --workspace-folder . --docker-path podman --remove-existing-container
```

Run the build scripts in the container:

```
devcontainer exec --workspace-folder . --docker-path podman ./build/build-wasm.sh
```

