(in-package #:clautolisp.cador)

;;;; The current UCS and elevation of the model, of each sheet and of each viewport on it.
;;;; Measured 2026-12-27 on AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-ucs-of-layouts.lsp and -2.lsp.
;;;;
;;;; The cells of UCSORG, UCSXDIR, UCSYDIR, UCSNAME and ELEVATION have those of the model, as the header of a file. In a paper layout
;;;; the variables are read from and put into the object LAYOUT for its sheet, and the VIEWPORT for a viewport that is current.
;;;; What the products share: a new viewport takes the UCS of the model; UCS Previous in a viewport goes back in the model's history.
;;;; AutoCAD lets it go back on a sheet, after another sheet was shown, to the UCSs of that one: not followed, a sheet has its own.
;;;; A viewport whose UCSVP is 0 has in all three, once it is current again, the UCS that was current last; here it keeps its own.

(defparameter *ucs-variables*
  ;; the variable, and its group in a VPORT or VIEWPORT and in a LAYOUT
  '(("UCSORG" 110 13) ("UCSXDIR" 111 16) ("UCSYDIR" 112 17) ("ELEVATION" 146 146) ("UCSNAME" 345 345) ("WORLDUCS" nil nil) ("UCSVP" 71 nil)))

(defparameter *default-ucs-values*
  '(("UCSORG" 0.0d0 0.0d0 0.0d0) ("UCSXDIR" 1.0d0 0.0d0 0.0d0) ("UCSYDIR" 0.0d0 1.0d0 0.0d0) ("ELEVATION" . 0.0d0)))

(defun %sheet-layout-entity (host)
  "The object LAYOUT of the paper layout that is current."
  (let ((layout (%layout-of-block host "*Paper_Space")))
    (and layout (layout-entity layout))))

(defun %ucs-place (host)
  "Where the current UCS is kept: NIL for the model, else the viewport that is current and, for a sheet, the LAYOUT."
  (when (eql 0 (cador-tilemode host))
    (let ((current (or (first (%shown-viewports host)) (find-if #'%sheet-p (%sheet-viewports host)))))
      (if (and current (not (%sheet-p current)))
          (list current)
          (let ((layout (%sheet-layout-entity host)))
            (and (or current layout) (list current layout)))))))

(defun %ucs-name-of-group (host id)
  (let ((record (and id (%find-table-record-by-id host (princ-to-string id)))))
    (if record (symbol-table-record-name record) "")))

(defun %place-ucs-value (host place name)
  "The value of the variable NAME of *UCS-VARIABLES* at PLACE."
  (destructuring-bind (viewport &optional layout) place
    (destructuring-bind (group layout-group) (rest (assoc name *ucs-variables* :test #'string-equal))
      (let* ((pair (or (and layout layout-group (assoc layout-group (rest (%layout-groups layout))))
                       (and viewport group (find group (entity-handle-data viewport) :key (lambda (pair) (and (consp pair) (car pair)))))))
             (value (cdr pair)))
        (cond ((string-equal name "UCSNAME") (%ucs-name-of-group host value))
              ((null value) (copy-tree (cdr (assoc name *default-ucs-values* :test #'string-equal))))
              ((consp value) (%3d value))
              ((string-equal name "UCSVP") value)
              (t (%num value)))))))

(defun %ucs-variable (host name)
  "The value of the system variable NAME when it says something of the current UCS and is not simply in its cell, else NIL."
  (when (assoc name *ucs-variables* :test #'string-equal)
    (flet ((cell (name) (let ((cell (ignore-errors (cador-sysvar host name)))) (and cell (sysvar-cell-value cell)))))
      (let ((place (%ucs-place host)))
        (flet ((value (name) (if place (%place-ucs-value host place name) (cell name))))
          (cond ((string-equal name "WORLDUCS")
                 (if (%world-frame-p (loop for name in '("UCSORG" "UCSXDIR" "UCSYDIR")
                                           collect (or (value name) (cdr (assoc name *default-ucs-values* :test #'string=)))))
                     1 0))
                ((string-equal name "UCSNAME")
                 (let ((own (value name)))
                   (if (and (%bricscad-p) (member own '("" nil) :test #'equal) (eql 0 (%ucs-variable host "WORLDUCS")))
                       "*NO NAME*"
                       own)))
                (place (value name))))))))

(defun %group-with (data code value after)
  "DATA with the group CODE of VALUE: in its place, else after the group AFTER, else at the end. Without it when VALUE is NIL."
  (let ((old (find code data :key (lambda (pair) (and (consp pair) (car pair)))))
        (new (and value (cons code value))))
    (cond ((and old new) (substitute new old data :test #'eq))
          (old (remove old data :test #'eq))
          ((null new) data)
          (t (let ((before (position after data :key (lambda (pair) (and (consp pair) (car pair))) :from-end t)))
               (if before
                   (append (subseq data 0 (1+ before)) (list new) (nthcdr (1+ before) data))
                   (append data (list new))))))))

(defun %ucs-group-value (host name value)
  "What the group for the variable NAME says for VALUE."
  (cond ((string-equal name "UCSNAME")
         (let ((record (and (stringp value) (cador-find-table-record host :ucs value))))
           (and record (symbol-table-record-id record))))
        ((consp value) (%3d value))
        ((string-equal name "UCSVP") value)
        (t (%num value))))

(defun %put-ucs-variable (host name value)
  "Put VALUE for the variable NAME where the current UCS is kept; NIL when that is its cell."
  (let ((row (assoc name *ucs-variables* :test #'string-equal)))
    (when row
      (destructuring-bind (group layout-group) (rest row)
        (let ((place (%ucs-place host)) (value (if (or (numberp value) (listp value)) value (%com-string value))))
          (cond
            (place
             (destructuring-bind (viewport &optional layout) place
               (let ((put (%ucs-group-value host name value)))
                 (when (and viewport group)
                   (setf (entity-handle-data viewport) (%group-with (entity-handle-data viewport) group put 112))
                   (%note-entity-modified viewport))
                 (when (and layout layout-group)
                   (let* ((data (entity-handle-data layout)) (own (%layout-groups layout)))
                     (setf (entity-handle-data layout)
                           (append (ldiff data own) (%group-with own layout-group put 76)))
                     (%note-entity-modified layout)))))
             t)
            ;; AutoCAD shows the elevation in the record VPORT only when it saves
            ((and group (not (string-equal name "UCSVP")) (or (%bricscad-p) (/= group 146)))
             (let ((record (%active-vport-record host)))
               (when record (%store-ucs-group host record name value)))
             nil)))))))

(defun %store-ucs-group (host record name value)
  "Say in RECORD, a VPORT, that VALUE is that of the variable NAME."
  (setf (symbol-table-record-data record)
        (%group-with (symbol-table-record-data record) (second (assoc name *ucs-variables* :test #'string-equal))
                     (%ucs-group-value host name value) 112)))

(defun %model-ucs-value (host name)
  (let ((cell (ignore-errors (cador-sysvar host name))))
    (or (and cell (sysvar-cell-value cell)) (cdr (assoc name *default-ucs-values* :test #'string-equal)))))

(defun %with-model-ucs (host data)
  "DATA, the groups of a new VIEWPORT, with the UCS and the elevation of the model."
  (loop for name in '("UCSORG" "UCSXDIR" "UCSYDIR" "ELEVATION" "UCSNAME")
        do (setf data (%group-with data (second (assoc name *ucs-variables* :test #'string-equal))
                                   (%ucs-group-value host name (%model-ucs-value host name)) 112)))
  data)

(defparameter *sheet-ucs-variables*
  '(("PUCSORG" "UCSORG" :point) ("PUCSXDIR" "UCSXDIR" :point) ("PUCSYDIR" "UCSYDIR" :point) ("PELEVATION" "ELEVATION" :real)
    ("PUCSNAME" "UCSNAME" :string))
  "The variables of the header of a file for the UCS of its sheet: they are no system variables.")

(defun %store-ucss (host)
  "Before a drawing is saved: the UCS of the model in its record VPORT, that of the first sheet in the header."
  (let ((record (%active-vport-record host)) (drawing (cador-active-drawing host)) (layout (%sheet-layout-entity host)))
    (when record
      (dolist (name '("UCSORG" "UCSXDIR" "UCSYDIR" "ELEVATION" "UCSNAME"))
        (%store-ucs-group host record name (%model-ucs-value host name)))
      (setf (symbol-table-record-data record)
            (%group-with (symbol-table-record-data record) 65 (or (%model-ucs-value host "UCSVP") 1) 71)))
    (when layout
      (loop for (variable name kind) in *sheet-ucs-variables*
            do (setf (sysvar-cell-value (clautolisp.drawing:ensure-drawing-variable drawing variable :kind kind))
                     (%place-ucs-value host (list nil layout) name))))))

(defun %load-sheet-ucs (host cells)
  "Give the first sheet of a drawing that was read the UCS that its header says in CELLS, when no LAYOUT says one: old files have none."
  (flet ((said (variable) (let ((cell (gethash variable cells))) (and cell (sysvar-cell-value cell)))))
    ;; to ask for a layout makes the usual ones where there are none: only when there is something to say
    (when (and (every #'said '("PUCSORG" "PUCSXDIR" "PUCSYDIR"))
               (not (and (%world-frame-p (mapcar #'said '("PUCSORG" "PUCSXDIR" "PUCSYDIR"))) (zerop (%num (or (said "PELEVATION") 0))))))
      (let ((layout (%sheet-layout-entity host)))
        (when (and layout
                   (%world-frame-p (loop for name in '("UCSORG" "UCSXDIR" "UCSYDIR") collect (%place-ucs-value host (list nil layout) name))))
          (loop for (variable name) in *sheet-ucs-variables*
                for value = (said variable)
                when value
                  do (let ((data (entity-handle-data layout)) (own (%layout-groups layout)))
                       (setf (entity-handle-data layout)
                             (append (ldiff data own)
                                     (%group-with own (third (assoc name *ucs-variables* :test #'string-equal))
                                                  (%ucs-group-value host name value) 76))))))))))
