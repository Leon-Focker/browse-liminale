(in-package :liminale)

(defun js-demo ()
  (print "starting")
  (terpri)
  (cl-user::%play-note 0 0.5 440 100)
  (cl-user::%play-note 0.5 0.5 450 100)
  (cl-user::%play-note 1 0.5 500 100))

(defun js-liminale ()
  (print "liminale")
  (terpri)
  (let ((notes (reverse (generate-notes 50 '(:piano-chords)))))
    (loop for n in notes do
      (cl-user::%play-note (/ (note-start n) 1000.0) (/ (note-duration n) 1000.0) (note-freq n) 100))))


;; EOF browse-liminale-app.lsp
