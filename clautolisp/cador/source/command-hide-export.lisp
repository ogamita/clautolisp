;;;; command-hide-export.lisp -- HIDEOBJECTS, ISOLATEOBJECTS, UNISOLATEOBJECTS, ATTDISP, -LWEIGHT, DXFOUT, and LIST,
;;;; DBLIST and TIME, which only show something.
;;;;
;;;; Measured on BricsCAD V26 (macOS), 2026-12-25: probes/sunset/probe-more-commands-6.lsp and -7.lsp, and on
;;;; AutoCAD 2022, BricsCAD V25 and V27: those, and probe-meshes-and-hidden.lsp.

(in-package #:clautolisp.cador)

;;; --- Hidden entities: the group 60 --------------------------------------------------------------------------------

(defun %hide-entities (host entities)
  "Those that are not hidden yet get the group 60, and are remembered for UNISOLATEOBJECTS."
  (dolist (entity entities)
    (unless (eql 1 (%entity-group-value entity 60))
      (%entity-set-group entity 60 1)
      (%note-entity-modified entity)
      (pushnew (entity-handle-id entity) (cador-hidden-objects host) :test #'equal))))

(defun %cmd-hideobjects (host tokens)
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (%hide-entities host entities)
    rest))

(defun %cmd-isolateobjects (host tokens)
  "ISOLATEOBJECTS: what is not selected in the current space is hidden."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (when entities
      (%hide-entities host (remove-if-not (lambda (entity) (%in-active-space-p host entity))
                                          (set-difference (%selectable-entities host) entities))))
    rest))

(defun %cmd-unisolateobjects (host tokens)
  "What these commands hid shows again; what was hidden otherwise stays hidden, but on BricsCAD V27."
  (when (and (%command-bricscad-p) (<= 27 (or (%current-dialect-version) 27)))
    (dolist (entity (%selectable-entities host))
      (when (eql 1 (%entity-group-value entity 60))
        (pushnew (entity-handle-id entity) (cador-hidden-objects host) :test #'equal))))
  (dolist (handle (shiftf (cador-hidden-objects host) '()))
    (let ((entity (safe-find-entity (cador-active-drawing host) handle)))
      (when entity
        (setf (entity-handle-data entity) (remove 60 (entity-handle-data entity) :key #'car))
        (%note-entity-modified entity))))
  tokens)

;;; --- Settings ----------------------------------------------------------------------------------------------------------

(defun %cmd-attdisp (host tokens)
  "ATTDISP: Normal, ON or OFF, in ATTMODE."
  (let ((mode (cond ((%command-option-p (first tokens) "n" "normal") 1)
                    ((%command-option-p (first tokens) "on") 2)
                    ((%command-option-p (first tokens) "off" "of") 0))))
    (cond (mode (cador-set-sysvar host "ATTMODE" mode) (rest tokens))
          ((equal (first tokens) "") (rest tokens))
          (t tokens))))

(defparameter *lineweights*
  '(0 5 9 13 15 18 20 25 30 35 40 50 53 60 70 80 90 100 106 120 140 158 200 211)
  "Those that an entity can have, in hundredths of a millimetre.")

(defun %cmd-lweight (host tokens)
  "-LWEIGHT (AutoCAD): ByLayer, ByBlock, Default or a width in millimetres, the nearest one that there is; ? lists them."
  (let* ((token (first tokens)) (width (%command-token-number token))
         (weight (cond ((%command-option-p token "bylayer") -1)
                       ((%command-option-p token "byblock") -2)
                       ((%command-option-p token "default") -3)
                       ((and width (<= 0 width))
                        (let ((width (* 100 width)))
                          (first (sort (copy-list *lineweights*) #'< :key (lambda (known) (abs (- known width))))))))))
    (cond (weight (cador-set-sysvar host "CELWEIGHT" weight) (rest tokens))
          ((member token '("" "?") :test #'equal) (rest tokens))
          (t tokens))))

;;; --- DXFOUT ------------------------------------------------------------------------------------------------------------

(defun %cmd-dxfout (host tokens)
  "DXFOUT: a file; Version and a release, Binary, or the number of decimals, which has no effect here. The drawing keeps
its name, and is no less modified than before."
  (when (or (%note-input-end (first tokens)) (not (%file-answer-p (first tokens)))) (return-from %cmd-dxfout tokens))
  (let* ((drawing (cador-active-drawing host)) (path (pop tokens)) (version nil)
         (name (clautolisp.drawing:drawing-name drawing)) (own-path (clautolisp.drawing:drawing-path drawing))
         (modified (clautolisp.drawing:drawing-dbmod drawing)))
    (loop
      (let ((token (first tokens)))
        (cond ((%note-input-end token) (return))
              ((and (%command-option-p token "v" "version") (%note-input-end (second tokens))) (return))
              ((and (%command-option-p token "v" "version") (stringp (second tokens)))
               (let ((row (assoc (string-left-trim "_" (second tokens)) (rest *saveas-format-answers*) :test #'string-equal)))
                 (if row (setf version (third row)) (%note-refused-input "the release ~A, for DXFOUT" (second tokens)))
                 (setf tokens (cddr tokens))))
              ((and (%command-token-number token) (<= 0 (%command-token-number token) 16)) (pop tokens) (return))
              ((equal token "") (pop tokens) (return))
              (t (return)))))
    (unless (pathname-type (pathname path)) (setf path (concatenate 'string path ".dxf")))
    (unless (%input-ended-early-p)
      (unwind-protect (cador-save-drawing host drawing path :format :dxf-ascii :version version)
        (setf (clautolisp.drawing:drawing-name drawing) name
              (clautolisp.drawing:drawing-path drawing) own-path
              (clautolisp.drawing:drawing-dbmod drawing) modified)))
    tokens))

;;; --- What only shows something -----------------------------------------------------------------------------------------

(defun %cmd-list (host tokens)
  "LIST: a selection; what the products write of it in the text window is not written here."
  (nth-value 1 (%command-selection host tokens)))

(defun %cmd-time (host tokens)
  "TIME: Display, ON, OFF and Reset, until RETURN."
  (declare (ignore host))
  (loop while (%command-option-p (first tokens) "d" "display" "on" "off" "r" "reset") do (pop tokens))
  (when (equal (first tokens) "") (pop tokens))
  tokens)

(define-cador-command "HIDEOBJECTS" '%cmd-hideobjects)
(define-cador-command "ISOLATEOBJECTS" '%cmd-isolateobjects)
(define-cador-command "UNISOLATEOBJECTS" '%cmd-unisolateobjects)
(define-cador-command "ATTDISP" '%cmd-attdisp)
(define-cador-command "-LWEIGHT" '%cmd-lweight)
(define-cador-command "DXFOUT" '%cmd-dxfout)
(define-cador-command "LIST" '%cmd-list)
(define-cador-command "DBLIST" '%cmd-nothing)
(define-cador-command "TIME" '%cmd-time)
