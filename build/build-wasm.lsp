;;; Baut ~/libtest-app.a aus test-app und metrical-hierarchies für WASM.
;;; Aufruf über build.sh (emsdk muss aktiv sein, nm muss auf llvm-nm zeigen).

(require :asdf)

;; (push (pathname "/path/to/ECL-WASM-test-project/") asdf:*central-registry*)

;; This removes code with complications from some packages
(pushnew :wasm *features*)

(ql:quickload :browse-liminale)

;; Ab hier mit emcc kompilieren.
(ext:install-c-compiler)
(setf c::*cc* "emcc"
      c::*user-cc-flags* (format nil "-O0 ~a" (ext:getenv "WASM_EH_FLAGS"))
      c::*ar* "emar"
      c::*ranlib* "emranlib"
      c::*ecl-include-directory* (namestring (truename "~/ecl/ecl-wasm/"))
      c::*ecl-library-directory* (namestring (truename "~/ecl/ecl-wasm/")))

(ensure-directories-exist "/tmp/wasm/")

;; Reihenfolge = Ladereihenfolge in den .asd-Dateien. Bei Änderungen anpassen.
(defparameter *files*
  '(
    ;; lyu/light
    "~/quicklisp/local-projects/layers-utils/src/package-light.lsp"
    "~/quicklisp/local-projects/layers-utils/src/paths.lsp"
    "~/quicklisp/local-projects/layers-utils/src/thingy.lsp"
    "~/quicklisp/local-projects/layers-utils/src/list-thingy.lsp"
    "~/quicklisp/local-projects/layers-utils/src/wichmann-hill.lsp"
    "~/quicklisp/local-projects/layers-utils/src/random.lsp"
    "~/quicklisp/local-projects/layers-utils/src/slippery-utils.lsp"
    "~/quicklisp/local-projects/layers-utils/src/utilities.lsp"
    "~/quicklisp/local-projects/layers-utils/src/transitions.lsp"
    "~/quicklisp/local-projects/layers-utils/src/morph.lsp"
    "~/quicklisp/local-projects/layers-utils/src/duration-layers.lsp"
    "~/quicklisp/local-projects/layers-utils/src/lindenmayer-ratios.lsp"
    "~/quicklisp/local-projects/layers-utils/src/lindenmayer-layers.lsp"
    ;; liminale
    "~/quicklisp/local-projects/liminale/src/package.lsp"
    "~/quicklisp/local-projects/liminale/src/helpers.lsp"
    "~/quicklisp/local-projects/liminale/src/note-types.lsp"
    "~/quicklisp/local-projects/liminale/src/modulators.lsp"
    "~/quicklisp/local-projects/liminale/src/notes.lsp"
    "~/quicklisp/local-projects/liminale/src/real-time.lsp"
    "~/quicklisp/local-projects/liminale/src/piano.lsp"
    "~/quicklisp/local-projects/liminale/src/pad.lsp"
    "~/quicklisp/local-projects/liminale/src/contemplative.lsp"
    "~/quicklisp/local-projects/liminale/src/noise.lsp"
    "~/quicklisp/local-projects/browse-liminale/src/browse-liminale-app.lsp"))

(defparameter *objs*
  (loop for f in *files*
        for i from 0
        for o = (format nil "/tmp/wasm/~2,'0d-~a.o" i (pathname-name f))
        do (let ((result (compile-file f :system-p t :output-file o)))
             (unless result
               (error "FATAL: Compilation failed via emcc for file: ~A (output: ~A)" f o)))
        collect o))

(c:build-static-library (concatenate 'string (ext:getenv "OUT_DIR") "/browse-liminale")
                        :lisp-files *objs*
                        :init-name "init_browse_liminale")

(ext:quit)
