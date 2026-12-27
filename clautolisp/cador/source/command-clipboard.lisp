;;;; command-clipboard.lisp -- COPYBASE, COPYCLIP, CUTCLIP, PASTECLIP, PASTEORIG and PASTEBLOCK.
;;;; From the documentation: a probe would write over the clipboard of the user. The clipboard is one of the program, for
;;;; all its drawings; that of the system is not touched.

(in-package #:clautolisp.cador)

(defstruct clipping
  drawing                               ; a copy, where only what was taken is left in the space
  space                                 ; the name of the block of that space
  base                                  ; what goes to the point that PASTECLIP asks for, in the world
  frame                                 ; the UCS, or NIL for the world
  units                                 ; INSUNITS
  session)                              ; the document it comes from

(defun %current-space-name (host) (if (%in-model-space-p host) "*Model_Space" "*Paper_Space"))

(defun %lower-left (host entities)
  "The lower left corner of ENTITIES, in the plane of the world."
  (let ((corners (loop for entity in entities for box = (%entity-bounding-box host entity) when box collect (first box))))
    (if corners
        (list (reduce #'min corners :key #'first) (reduce #'min corners :key #'second) 0.0d0)
        (list 0.0d0 0.0d0 0.0d0))))

(defun %put-on-clipboard (host entities base)
  "Put a copy of ENTITIES on the clipboard."
  (when (and entities (not (%input-ended-early-p)))
    (setf (cador-clipping host)
          (make-clipping :drawing (%selected-only host entities) :space (%current-space-name host)
                         :base (or base (%lower-left host entities)) :frame *command-ucs*
                         :units (%sysvar-value host "INSUNITS" 0) :session (cador-document-session host)))))

(defun %cmd-copybase (host tokens)
  "COPYBASE: the base point, then a selection."
  (let ((base (%command-token-point (first tokens))))
    (if base
        (multiple-value-bind (entities rest) (%command-selection host (rest tokens))
          (%put-on-clipboard host entities base)
          rest)
        tokens)))

(defun %cmd-copyclip (host tokens)
  "COPYCLIP: a selection; its lower left corner is the base point."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (%put-on-clipboard host entities nil)
    rest))

(defun %cmd-cutclip (host tokens)
  "CUTCLIP: as COPYCLIP, and the selection is erased."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (when (%put-on-clipboard host entities nil)
      (%note-erased-entities host entities)
      (dolist (entity entities) (%erase-entity-and-run host entity)))
    rest))

(defun %metres-of-units (host units)
  (let ((units (if (eql 0 units) (%sysvar-value host "INSUNITSDEFTARGET" 0) units)))
    (and (integerp units) (<= 1 units 20) (nth units *insertion-units*))))

(defun %unit-factor (host clipping)
  "What the lengths of CLIPPING are multiplied with in the current drawing; 1 when the units of one are not known."
  (let ((from (and (/= 0 (clipping-units clipping)) (%metres-of-units host (clipping-units clipping))))
        (to (%metres-of-units host (%sysvar-value host "INSUNITS" 0))))
    (if (and from to (not (eq (clipping-session clipping) (cador-document-session host)))) (/ from to) 1.0d0)))

(defun %paste-into (host clipping name motions)
  "Copy what is in CLIPPING into the block NAME, and apply MOTIONS to it. Return the new entities, the oldest first."
  (let ((there (make-hash-table :test #'equalp)))
    (dolist (handle (%block-entity-handles host name)) (setf (gethash handle there) t))
    (clautolisp.drawing:insert-block-contents (cador-active-drawing host) name (clipping-drawing clipping) (clipping-space clipping))
    (let ((new (loop for handle in (%block-entity-handles host name)
                     unless (gethash handle there) collect (cador-find-entity-by-handle host handle))))
      (dolist (entity new new)
        (dolist (one (cons entity (%entity-parts host entity)))
          (setf (entity-handle-data one) (%without-space-groups (entity-handle-data one))))
        (dolist (motion motions) (%move-entity host entity motion))
        (%signal-entity-appended entity)))))

(defun %to-the-base (clipping)
  "The motion that takes the base point of CLIPPING to the origin, and the axes of its UCS to those of the world."
  (let ((base (clipping-base clipping)) (frame (clipping-frame clipping)))
    (if frame (%frame-inverse (cons base (rest frame))) (apply #'%translation (%v* -1 base)))))

(defun %clipping-or-notice (host)
  (or (cador-clipping host) (progn (%command-notice host "There is nothing on the clipboard") nil)))

(defun %cmd-pasteclip (host tokens)
  "PASTECLIP: the point where the base point goes."
  (let* ((clipping (%clipping-or-notice host)) (point (and clipping (%command-token-point (first tokens)))))
    (cond ((null point) tokens)
          (t (let ((factor (%unit-factor host clipping)))
               (%paste-into host clipping (%current-space-name host)
                            `(,(%to-the-base clipping)
                              ,@(unless (= 1 factor) (list (%scaling '(0.0d0 0.0d0 0.0d0) factor)))
                              ,(if *command-ucs* (%frame-motion (cons point (rest *command-ucs*))) (apply #'%translation point)))))
             (rest tokens)))))

(defun %cmd-pasteorig (host tokens)
  "PASTEORIG: where it was in the drawing it comes from, which must be another one."
  (let ((clipping (%clipping-or-notice host)))
    (when clipping
      (if (eq (clipping-session clipping) (cador-document-session host))
          (%command-notice host "What is on the clipboard comes from this drawing")
          (%paste-into host clipping (%current-space-name host) '())))
    tokens))

(defun %pasted-block-name (host)
  "A name as AutoCAD makes them, A$C and eight hexadecimal digits, that no block has."
  ;; another one in each session: blocks of one name would be taken for the same
  (loop with state = (make-random-state t)
        for name = (format nil "A$C~8,'0X" (random (expt 2 32) state))
        unless (cador-find-table-record host :block-record name) return name))

(defun %cmd-pasteblock (host tokens)
  "PASTEBLOCK: the insertion point of a new block with what is on the clipboard."
  (let* ((clipping (%clipping-or-notice host)) (point (and clipping (%command-token-point (first tokens)))))
    (cond ((null point) tokens)
          (t (let ((name (%pasted-block-name host)) (factor (%unit-factor host clipping)))
               (%define-block-of host name (list 0.0d0 0.0d0 0.0d0) '())
               (%paste-into host clipping name (list (%to-the-base clipping)))
               (let ((attreq (%sysvar-value host "ATTREQ" 1)) (scale (%number-word factor)))
                 (unwind-protect
                      (progn (cador-set-sysvar host "ATTREQ" 0)
                             (%insert-named-block host name (list (first tokens) scale scale "0")))
                   (cador-set-sysvar host "ATTREQ" attreq))))
             (rest tokens)))))

(defun %number-word (number) (let ((*read-default-float-format* 'double-float)) (format nil "~F" number)))

(define-cador-command "COPYBASE" '%cmd-copybase)
(define-cador-command "COPYCLIP" '%cmd-copyclip)
(define-cador-command "CUTCLIP" '%cmd-cutclip)
(define-cador-command "PASTECLIP" '%cmd-pasteclip)
(define-cador-command "PASTEORIG" '%cmd-pasteorig)
(define-cador-command "PASTEBLOCK" '%cmd-pasteblock)
