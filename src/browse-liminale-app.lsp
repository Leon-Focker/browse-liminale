(in-package :liminale)

(defun js-start-loop ()
  (set-rt-note-types '(:pad :contemplative :guitar :noise))
  (reset-rt)
  (print "Resetting the liminale real-time loop.")
  (terpri))

(defun js-start-loop-piano ()
  (set-rt-note-types '(:piano-chords))
  (reset-rt)
  (print "Resetting the liminale real-time loop.")
  (terpri))

(defun js-set-seed (seed)
  (format t "~&Setting Seed: ~a~&" seed)
  (set-liminale-seed seed))

(defun format-note (note)
  (when (> (note-velocity note) 0)
    (list (case (note-type note)
	    ((:pluck :contemplative) 1)
	    (:pad 2)
	    (:guitar 3)
	    (:noise 4)
	    (t 0))
	  (note-start note)
	  (note-duration note)
	  (note-freq note)
	  (case (note-type note)
	    (:pad 1)
	    (t (note-velocity note)))
	  ;; delay time (for pluck only)
	  (scale-until-in-range (note-duration note) 200 450 3))))

(defun js-generate-notes-until (horizon-ms)
  ;; (ext:gc t)
  (handler-case
      (let ((notes (remove-if #'null (mapcar #'format-note (generate-notes-until horizon-ms)))))
	(when notes (mapc (lambda (n) (format t "~&note: ~a~&" n)) notes))
	notes)
    (error (e)
      (format t "generate error at ~a: ~a~%" horizon-ms (type-of e))
      nil)))

;; EOF browse-liminale-app.lsp

;; 2. A Lisp REPL on your machine (SBCL/ECL in WSL) driving the page

;; The page can’t be called directly from a native Lisp process, so you need a small bridge. A WebSocket is the simplest. The page connects to your Lisp process, and every message you send from the REPL becomes a note.

;; JS side, in index.js:

;; js
;; const ws = new WebSocket("ws://localhost:8081");
;; ws.onmessage = (e) => {
;;   const [pitch, vel, ms] = e.data.split(" ").map(Number);
;;   playNote(pitch, vel, ms);
;; };

;; Lisp side: run a WebSocket server in your REPL image (for example with hunchensocket or websocket-driver) and write a function like:

;; lisp
;; (defun play-note (pitch vel ms)
;;   (broadcast-to-clients (format nil "~d ~d ~d" pitch vel ms)))

;; I’m not certain of the exact API of those libraries, so check their READMEs for the server and send calls. After that you just type (play-note 60 100 500) at the REPL, or run a Lisp sequencer that calls it on a timer.
