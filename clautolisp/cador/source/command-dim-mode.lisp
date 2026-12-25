;;;; clautolisp/cador/source/command-dim-mode.lisp
;;;;
;;;; DIM and DIM1: the dimensioning mode of the first releases, whose words both products still take
;;;; (probes/sunset/probe-dim-mode.lsp and probe-dim-mode-2.lsp). Each word is one of the DIM* commands with its answers
;;;; in the old order: the text comes after the place of the line. The selection of objects by DIM itself is not made here.

(in-package #:clautolisp.cador)

(defparameter *dim-mode-words*
  '((:exit "e" "exit") (:undo "u" "undo")
    (:horizontal "hor" "horizontal") (:vertical "ver" "vertical") (:rotated "rot" "rotated") (:aligned "ali" "aligned")
    (:radius "rad" "radius") (:diameter "dia" "diameter") (:center "cen" "center") (:angular "ang" "angular")
    (:ordinate "ord" "ordinate") (:continue "con" "continue") (:baseline "bas" "baseline")
    (:update "upd" "update") (:restore "res" "restore") (:save "sav" "save") (:status "sta" "status")
    (:variables "var" "variables") (:dimstyle "dimstyle") (:style "sty" "style") (:newtext "new" "newtext")
    (:hometext "hom" "hometext") (:oblique "obl" "oblique") (:trotate "tro" "trotate") (:tedit "ted" "tedit")
    (:override "ove" "override"))
  "The words of the prompt Dim: with their shortest and their whole spelling.")

(defun %take-dim-text (tokens)
  "(values TEXT REST DONE): the answer to the text of the dimension; TEXT is NIL for a RETURN, DONE too when it is missing."
  (cond ((%note-input-end (first tokens)) (values nil tokens nil))
        ((null tokens) (values nil nil nil))
        (t (values (and (%text-token (first tokens)) (string/= "" (first tokens)) (first tokens)) (rest tokens) t))))

(defun %dim-word-answers (host word tokens)
  "(values ANSWERS REST TEXT-PLACE TEXT) for one of the words that make a dimension: ANSWERS are those of the DIM* command, or NIL
when one is missing."
  (let ((start tokens) (origins nil) (text-place nil) (angle nil))
    (flet ((missing () (return-from %dim-word-answers (values nil tokens nil)))
           (taken () (prog1 (ldiff start tokens) (setf start tokens))))
      (flet ((point ()
               (multiple-value-bind (point rest) (%take-point tokens)
                 (setf tokens rest)
                 (if (consp point) point (missing))))
             (pick ()
               (multiple-value-bind (entity at rest) (%take-dimension-pick host tokens)
                 (declare (ignore at))
                 (setf tokens rest)
                 (or entity (missing)))))
        (case word
          ((:horizontal :vertical :rotated :aligned)
           (when (eq word :rotated)
             (multiple-value-bind (value rest) (%take-angle tokens)
               (unless value (setf tokens rest) (missing))
               (setf tokens rest angle (first (last (taken))))))
           (multiple-value-bind (from entity rest) (%take-point-or-pick host tokens)
             (setf tokens rest)
             (cond ((consp from) (point))
                   ((null entity) (missing)))))
          ((:radius :diameter) (pick))
          (:angular
           (if (equal (first tokens) "")
               (progn (pop tokens) (point) (point) (point))
               (case (entity-handle-kind (pick))
                 (:circle (point))
                 (:line (pick)))))
          (:ordinate
           (point)
           (loop while (or (%command-option-p (first tokens) "x" "xdatum") (%command-option-p (first tokens) "y" "ydatum"))
                 do (pop tokens)))
          ((:continue :baseline)
           (when (equal (first tokens) "") (pop tokens) (pick))))
        (setf origins (taken))
        ;; the text comes before the place only for a radius
        (let ((place nil) (text nil))
          (flet ((place () (point) (setf place (taken)))
                 (text () (multiple-value-bind (answer rest done) (%take-dim-text tokens)
                            (setf tokens rest start rest)
                            (unless done (missing))
                            (setf text answer))))
            (cond ((member word '(:radius :diameter)) (text) (place))
                  (t (place) (text))))
          (when (eq word :angular)
            ;; and where the text goes, which moves the line too
            (cond ((or (null tokens) (%note-input-end (first tokens))) (missing))
                  ((equal (first tokens) "") (pop tokens))
                  (t (setf text-place (point) place (taken)))))
          (values (append origins
                          (case word
                            (:horizontal (list "_H"))
                            (:vertical (list "_V"))
                            (:rotated (list "_R" angle)))
                          (and text (not (member word '(:continue :baseline))) (list "_T" text))
                          place
                          (and (member word '(:continue :baseline)) (list "" "")))
                  tokens text-place text))))))

(defun %make-dim-word (host word tokens)
  "Make the dimension of WORD; the rest of TOKENS."
  (multiple-value-bind (answers tokens text-place text) (%dim-word-answers host word tokens)
    (when answers
      (let ((before (%newest-entity host)))
        (funcall (ecase word
                   ((:horizontal :vertical :rotated) #'%cmd-dimlinear)
                   (:aligned #'%cmd-dimaligned) (:radius #'%cmd-dimradius) (:diameter #'%cmd-dimdiameter)
                   (:angular #'%cmd-dimangular) (:ordinate #'%cmd-dimordinate)
                   (:continue #'%cmd-dimcontinue) (:baseline #'%cmd-dimbaseline))
                 host answers)
        (let ((new (%newest-entity host)))
          (when (and new (not (eq new before)) (or text-place text))
            (%edit-dimensions host (list new)
                              (lambda (data)
                                (when text (setf data (%put-group data 1 text)))
                                (if text-place
                                    (%put-groups data 11 text-place 70 (logior 128 (%group data 70 0)))
                                    data)))))))
    tokens))

(defun %undo-dim-word (host made tokens)
  "Undo at the prompt Dim: takes away MADE, the entities of the last word. BricsCAD keeps them and goes on asking."
  (%report-edit-option "Undo in the dimensioning mode of DIM" "takes back the last dimension"
                       "keeps it and does not take the next answer")
  (cond ((not (%command-bricscad-p)) (dolist (entity made tokens) (%erase-entity-and-run host entity)))
        ((or (null tokens) (%note-input-end (first tokens))) tokens)
        (t (rest tokens))))

(defun %run-dim-word (host word tokens)
  (flet ((as (function option) (funcall function host (if option (cons option tokens) tokens))))
    (case word
      (:center (as #'%cmd-dimcenter nil))
      (:update (as #'%cmd-dimstyle "_A"))
      (:restore (as #'%cmd-dimstyle "_R"))
      (:save (as #'%cmd-dimstyle "_S"))
      (:status (as #'%cmd-dimstyle "_ST"))
      (:variables (as #'%cmd-dimstyle "_V"))
      (:dimstyle (as #'%cmd-dimstyle nil))
      (:style (%take-sysvar-value host "DIMTXSTY" tokens))
      (:newtext (as #'%cmd-dimedit "_N"))
      (:hometext (as #'%cmd-dimedit "_H"))
      (:oblique (as #'%cmd-dimedit "_O"))
      (:trotate (as #'%cmd-dimedit "_R"))
      (:tedit (as #'%cmd-dimtedit nil))
      (:override (as #'%cmd-dimoverride nil))
      (t (%make-dim-word host word tokens)))))

(defun %dim-variable (token)
  "The dimension variable that TOKEN names, or NIL."
  (and (%text-token token)
       (first (assoc (string-left-trim "_" token) *dimension-variables* :test #'string-equal))))

(defun %dim-mode (host tokens once)
  "The words of TOKENS up to Exit, or ONCE only one of them; RETURN gives the last one again."
  (let ((last nil) (made '()))
    (loop
      (when (or (null tokens) (%note-input-end (first tokens))) (return tokens))
      (let* ((token (pop tokens)) (variable (%dim-variable token))
             (word (if (equal token "")
                       last
                       (first (find-if (lambda (row) (apply #'%command-option-p token (rest row))) *dim-mode-words*)))))
        (cond ((eq word :exit) (return tokens))
              ((and (eq word :style)
                    (progn (%report-edit-option "Style in the dimensioning mode of DIM" "sets the text style"
                                                "ends the command")
                           (%command-bricscad-p)))
               (return tokens))
              ((eq word :undo) (setf tokens (%undo-dim-word host made tokens) made '()))
              (variable (setf tokens (%take-sysvar-value host variable tokens)))
              (word
               (let ((before (%newest-entity host)))
                 (setf tokens (%run-dim-word host word tokens) last word
                       made (loop for entity in (%selectable-entities host)
                                  until (eq entity before) collect entity))))
              ((not (equal token ""))
               (%note-refused-input "~A, for the dimensioning mode of DIM" token))))
      (when once (return tokens)))))

(defun %cmd-dim (host tokens) (%dim-mode host tokens nil))
(defun %cmd-dim1 (host tokens) (%dim-mode host tokens t))

(define-cador-command "DIM" '%cmd-dim)
(define-cador-command "DIM1" '%cmd-dim1)
