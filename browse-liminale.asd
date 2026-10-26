(asdf:defsystem #:browse-liminale
  :version "0.1"
  :default-component-class "cl-source-file.lsp"
  :depends-on (:layers-utils/light :liminale)
  :serial t
  :pathname "src/"
  :components ((:file "browse-liminale-app")))

;; EOF browse-liminale.asd
