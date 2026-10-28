(in-package :liminale)

(defun js-start-loop ()
  (set-rt-note-types '(:piano-chords))
  (reset-rt)
  (print "Resetting the liminale real-time loop.")
  (terpri))

(defun js-generate-notes-until (horizon-ms)
  (ext:gc t)
  (handler-case
      (mapcar (lambda (n) (list (note-start n) (note-duration n)
                           (note-freq n) (note-velocity n)))
              (generate-notes-until horizon-ms))
    (error (e)
           (format t "generate error at ~a: ~a~%" horizon-ms (type-of e))
           nil)))


;; EOF browse-liminale-app.lsp
