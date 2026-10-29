(in-package :liminale)

(defun js-start-loop ()
  (set-rt-note-types '(:piano-chords))
  (reset-rt)
  (print "Resetting the liminale real-time loop.")
  (terpri))

(defun js-set-seed (seed)
  (format t "~&Setting Seed: ~a~&" seed)
  (set-liminale-seed seed))

(defun js-generate-notes-until (horizon-ms)
  ;; (ext:gc t)
  (handler-case
      (let ((notes (generate-notes-until horizon-ms)))
	(when notes (format t "~&freqs: ~a~&" (mapcar #'note-freq notes)))
	(mapcar (lambda (n) (list (note-start n) (note-duration n)
				  (note-freq n) (note-velocity n)))
		notes))
    (error (e)
           (format t "generate error at ~a: ~a~%" horizon-ms (type-of e))
           nil)))

;; EOF browse-liminale-app.lsp
