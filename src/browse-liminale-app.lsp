(in-package :liminale)

(setf *liminale-grid-mseconds* 100)

(defun js-start-loop ()
  (set-rt-note-types '(:pad :guitar :gong :noise))
  (reset-rt)
  (print "Resetting Liminale for :pad :guitar :gong :noise")
  (terpri))

(defun js-start-loop-piano ()
  (set-rt-note-types '(:piano-chords))
  (reset-rt)
  (print "Resetting Liminale for :piano-chords")
  (terpri))

(defun js-set-seed (seed)
  (format t "~&Setting Seed: ~a~&" seed)
  (set-liminale-seed seed))

(defun js-set-rest-parameter (value)
  (format t "~&Setting Rest Parameter: ~a~&" value)
  (unless (<= 0 value 1)
    (error "js-set-rest-parameter: Value should be between 0 and 1, was ~a!" value))
  (setf (rest-param :pad) value))

(defun format-note (note)
  (when (> (note-velocity note) 0)
    (list (case (note-type note)
	    ((:pluck :contemplative) 1)
	    (:pad 2)
	    (:guitar 3)
	    (:gong 4)
	    (:noise 5)
	    (t 0))
	  (note-start note)
	  (note-duration note)
	  (note-freq note)
	  (case (note-type note)
	    (:pad 1)
	    (t (note-velocity note)))
	  ;; delay time (for pluck and gong only)
	  (scale-until-in-range (note-duration note) 200 450 3))))

(defun js-generate-notes-until (horizon-ms)
  ;; (ext:gc t)
  (handler-case
      (let ((notes (remove-if #'null (mapcar #'format-note (generate-notes-until horizon-ms)))))
	(when notes (mapc (lambda (n) (format t "~&note: ~a~&" n)) notes))
	notes)
    (error (e)
      (format t "js-generate-notes-until: generate error at ~a: ~a~%" horizon-ms (type-of e))
      nil)))

(defun js-set-cursor (time-ms)
  (handler-case
      (let ((notes (remove-if #'null (mapcar #'format-note (set-cursor time-ms)))))
	(when notes (mapc (lambda (n) (format t "~&note: ~a~&" n)) notes))
	notes)
    (error (e)
      (format t "js-set-cursor: generate error for ~a: ~a~%" time-ms (type-of e))
      nil)))

;; EOF browse-liminale-app.lsp
