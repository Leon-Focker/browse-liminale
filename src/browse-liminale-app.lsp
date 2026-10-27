(in-package :liminale)

(defun js-start-loop ()
  (set-rt-note-types '(:piano-chords))
  (reset-rt)
  (print "Resetting the liminale real-time loop.")
  (terpri))

(defun js-generate-notes-until (horizon-ms)
  (mapcar (lambda (n) (list (note-start n)
			    (note-duration n)
			    (note-freq n)
			    (note-velocity n)))
	  (generate-notes-until horizon-ms)))


;; EOF browse-liminale-app.lsp
