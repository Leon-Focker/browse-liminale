(asdf:defsystem #:browse-liminale
  :author "Leon Focker"
  :license "GNU Affero General Public License v3.0"
  :version "0.1"
  :default-component-class "cl-source-file.lsp"
  :depends-on (:layers-utils/light :liminale)
  :serial t
  :pathname "src/"
  :components ((:file "browse-liminale-app")))

;; EOF browse-liminale.asd
