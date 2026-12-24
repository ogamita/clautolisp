;;;; command-viewport-layers.lisp -- the layers that are frozen in the viewports of the layouts: VPLAYER and LAYVPI.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-more-commands-4.lsp and -5.lsp.
;;;;
;;;; BricsCAD V25 has no LAYVPI.
;;;;
;;;; A VIEWPORT has a group 331 with the handle of each layer that is frozen in it, before its 90; the flag 2 of a
;;;; layer (group 70) says that it is frozen in the viewports that are made later.

(in-package #:clautolisp.cador)

(defun %frozen-layer-handles (viewport) (%entity-groups viewport 331))

(defun %layer-handle (host name)
  (let ((record (cador-find-table-record host :layer name)))
    (and record (clautolisp.drawing:ensure-record-handle (cador-active-drawing host) record))))

(defun %with-frozen-layers (data handles)
  "The groups DATA of a VIEWPORT with the frozen layers HANDLES: AutoCAD has them by their handles, BricsCAD in the
order in which they were frozen."
  (unless (equal handles (sort (copy-list handles) #'< :key (lambda (handle) (parse-integer handle :radix 16))))
    (%report-edit-option "the layers that are frozen in a viewport" "they are in the order of their handles"
                         "they are in the order in which they were frozen"))
  (let* ((handles (if (%bricscad-p)
                      handles
                      (sort (copy-list handles) #'< :key (lambda (handle) (parse-integer handle :radix 16)))))
         (data (remove 331 data :key (lambda (pair) (and (consp pair) (car pair)))))
         (at (or (position 90 data :key (lambda (pair) (and (consp pair) (car pair)))) (length data))))
    (append (subseq data 0 at) (loop for handle in handles collect (cons 331 handle)) (nthcdr at data))))

(defun %freeze-in-viewports (host viewports names frozen)
  "Freeze the layers NAMES in VIEWPORTS, or thaw them. FROZEN is T, NIL, or :DEFAULT for what each layer has in new
viewports."
  (dolist (viewport viewports)
    (let* ((before (%frozen-layer-handles viewport)) (handles before))
      (dolist (name names)
        (let ((handle (%layer-handle host name)))
          (when handle
            (setf handles (cond ((not (if (eq frozen :default) (%frozen-by-default-p host name) frozen))
                                 (remove handle handles :test #'equalp))
                                ((member handle handles :test #'equalp) handles)
                                (t (append handles (list handle))))))))
      (unless (equal handles before)
        (setf (entity-handle-data viewport) (%with-frozen-layers (entity-handle-data viewport) handles))
        (%note-entity-modified viewport)))))

(defun %frozen-by-default-p (host name) (logtest 2 (or (%layer-record-group host name 70) 0)))

(defun %new-viewport-layers (host data)
  "The groups DATA of a viewport that is made, with the layers that are frozen in new ones."
  (let ((names (remove-if-not (lambda (name) (%frozen-by-default-p host name)) (%table-names-sorted host :layer))))
    (if names
        (%with-frozen-layers data (loop for name in names collect (%layer-handle host name)))
        data)))

(defun %layout-viewports (host)
  "Those of the current layout, without the one of the sheet."
  (remove-if #'%sheet-p (%sheet-viewports host)))

(defun %current-viewport (host)
  (let ((number (%paper-viewport-id host)))
    (find number (%sheet-viewports host) :key #'%viewport-number)))

(defun %take-viewports (host tokens)
  "(values VIEWPORTS REST) of All, Select, Current or eXcept current; RETURN is Current."
  (let ((token (first tokens)))
    (cond ((%command-option-p token "a" "all") (values (%layout-viewports host) (rest tokens)))
          ((%command-option-p token "x" "except")
           (values (remove (%current-viewport host) (%layout-viewports host)) (rest tokens)))
          ((%command-option-p token "s" "select")
           (multiple-value-bind (entities rest) (%command-selection host (rest tokens))
             (values (remove-if-not (lambda (entity) (member entity (%layout-viewports host))) entities) rest)))
          ((or (equal token "") (%command-option-p token "c" "current"))
           (values (remove nil (list (%current-viewport host))) (rest tokens)))
          (t (values '() tokens)))))

(defun %cmd-vplayer (host tokens)
  "VPLAYER: Freeze, Thaw, Reset, Newfrz and Vpvisdflt until RETURN. What Color, Ltype, LWeight and TRansparency give
is read, and does nothing."
  (when (eql 1 (cador-tilemode host))
    (%note-refused-input "VPLAYER in the model")
    (return-from %cmd-vplayer '()))
  (flet ((take-layers ()
           ;; NIL leaves the option: RETURN, and on AutoCAD layers that are not there, which BricsCAD asks again
           (loop
             (let ((token (first tokens)))
               (multiple-value-bind (names rest) (%take-layers host tokens nil)
                 (setf tokens rest)
                 (unless (or names (%note-input-end token) (equal token ""))
                   (%report-edit-option "a layer that is not there for VPLAYER" "the option is left" "it is asked again"))
                 (when (or names (null rest) (%note-input-end token) (equal token "") (not (%command-bricscad-p)))
                   (return names))))))
         (take-viewports ()
           (multiple-value-bind (viewports rest) (%take-viewports host tokens)
             (setf tokens rest)
             viewports)))
    (loop
      (let ((token (first tokens)))
        (cond
          ((or (null tokens) (%note-input-end token)) (return))
          ((equal token "") (pop tokens) (return))
          ((%command-option-p token "f" "freeze" "t" "thaw" "r" "reset")
           (pop tokens)
           (let ((names (take-layers)))
             (when names
               (%freeze-in-viewports host (take-viewports) names
                                     (cond ((%command-option-p token "f" "freeze") t)
                                           ((%command-option-p token "r" "reset") :default))))))
          ((%command-option-p token "n" "newfrz")
           (pop tokens)
           (let ((names (and (not (%note-input-end (first tokens))) (%text-token (first tokens))
                             (remove "" (%split-string-on #\, (pop tokens)) :test #'string=))))
             ;; one that is there is refused
             (setf names (remove-if (lambda (name) (cador-find-table-record host :layer name)) names))
             (dolist (name names)
               (%ensure-layer host name)
               (%set-layer-flag host name 2 t))
             (%freeze-in-viewports host (%layout-viewports host) names t)))
          ((%command-option-p token "v" "vpvisdflt")
           (pop tokens)
           (let* ((names (take-layers)) (answer (and names (first tokens))))
             (unless (or (null names) (%note-input-end answer))
               (pop tokens)
               (dolist (name names)
                 (%set-layer-flag host name 2 (cond ((%command-option-p answer "f" "frozen") t)
                                                    ((equal answer "") (%frozen-by-default-p host name))))))))
          ((%command-option-p token "c" "color" "l" "ltype" "lw" "lweight" "tr" "transparency")
           (%note-refused-input "VPLAYER ~A: the layers have the same properties in every viewport" token)
           (pop tokens)
           (unless (%note-input-end (first tokens)) (pop tokens))
           (when (take-layers) (take-viewports)))
          ((equal token "?")
           (pop tokens)
           (unless (%note-input-end (first tokens)) (pop tokens)))
          (t (%note-refused-input "~A, an option of VPLAYER" token)
             (return)))))
    tokens))

(defun %cmd-layvpi (host tokens)
  "LAYVPI: the layer of each pick is frozen in every viewport but the current one."
  (if (or (eql 1 (cador-tilemode host)) (null (%layout-viewports host)))
      (progn (%note-refused-input "LAYVPI outside a viewport") '())
      (%turn-picked-layers host tokens
                           (lambda (name frozen)
                             (%freeze-in-viewports host (remove (%current-viewport host) (%layout-viewports host))
                                                   (list name) frozen))
                           nil)))

(define-cador-command "VPLAYER" '%cmd-vplayer)
(define-cador-command "LAYVPI" '%cmd-layvpi)
