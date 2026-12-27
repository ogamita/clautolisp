;;;; command-script.lisp -- SCRIPT, RSCRIPT, and how what is typed on the command line is cut into answers.
;;;;
;;;; Measured on BricsCAD V26 (macOS), 2026-12-25: probes/sunset/probe-more-commands-19.lsp, -20.lsp and -21.lsp. A script
;;;; begins when the running LISP has ended. Its lines are as typed: a space or the end of the line ends an answer, but at
;;;; the prompt of a text; the value of an expression answers the prompt; a line that begins with a ; is a comment. A
;;;; script that runs SCRIPT or RSCRIPT ends there.

(in-package #:clautolisp.cador)

(defparameter *commands-that-ask-for-a-text*
  '("TEXT" "-TEXT" "DTEXT" "MTEXT" "-MTEXT" "ATTDEF" "-ATTDEF" "INSERT" "-INSERT" "LEADER" "QLEADER" "MLEADER"
    "DIMLINEAR" "DIMROTATED" "DIMALIGNED" "DIMANGULAR" "DIMARC" "DIMRADIUS" "DIMDIAMETER" "DIMJOGGED" "DIMORDINATE")
  "The commands with a prompt that takes a line with its spaces.")

(defmethod clautolisp.autolisp-host:host-open-prompt ((host cador))
  (let ((run (cador-open-command host)))
    (cond ((null run) nil)
          ((run-wants-line run) :line)
          ((member (run-name run) *commands-that-ask-for-a-text* :test #'string-equal) :word)
          (t :words))))

(defmethod clautolisp.autolisp-host:host-command-input-kind ((host cador) name)
  (let ((name (%resolve-command-name host (%command-name name))))
    (cond ((null name) nil)
          ((member name '("SCRIPT" "RSCRIPT") :test #'string-equal) :script)
          ((member name *commands-that-ask-for-a-text* :test #'string-equal) :one))))

(defmethod clautolisp.autolisp-host:host-typed-input-ended ((host cador))
  (setf (cador-script-running-p host) nil))

(defun %script-text (path)
  "What the script file PATH types, without its comments; NIL when it cannot be read."
  (let ((text (or (ignore-errors (uiop:read-file-string path :external-format :utf-8))
                  (ignore-errors (uiop:read-file-string path :external-format :latin-1)))))
    (when text
      (with-output-to-string (out)
        (with-input-from-string (in text)
          (loop for line = (read-line in nil)
                while line
                ;; the line of a comment is no RETURN
                unless (and (plusp (length line)) (char= #\; (char line 0)))
                  do (write-line (string-right-trim '(#\Return) line) out)))))))

(defun %type-script (host path)
  (let ((text (%script-text path)))
    (cond (text (setf (cador-last-script host) path (cador-script-running-p host) t)
                (clautolisp.autolisp-runtime:replace-command-line-input text))
          (t (%note-refused-input "the script ~A, which cannot be read" path)))))

(defun %cmd-script (host tokens)
  "SCRIPT: the name of a file, .scr by default. It runs when the running LISP has ended."
  (let ((name (first tokens)))
    (when (%text-token name)
      (pop tokens)
      (unless (string= name "")
        (let ((path (or (%find-support-file (if (search "." (file-namestring name))
                                                (list name)
                                                (list (concatenate 'string name ".scr") name)))
                        name)))
          (%type-script host path))))
    tokens))

(defun %cmd-rscript (host tokens)
  "RSCRIPT: the last script again."
  (when (cador-last-script host) (%type-script host (cador-last-script host)))
  tokens)

(define-cador-command "SCRIPT" '%cmd-script)
(define-cador-command "RSCRIPT" '%cmd-rscript)
