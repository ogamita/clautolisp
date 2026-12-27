;;;; layer-states.lisp -- the saved states of the layers: VL-LAYERSTATES-..., LAYERSTATE-... and -LAYER State.
;;;;
;;;; Measured on BricsCAD V26 (macOS), 2026-12-25: probes/sunset/probe-layer-states.lsp, -2.lsp and -3.lsp. A state is an XRECORD in
;;;; the dictionary ACAD_LAYERSTATES of the extension dictionary of the table of layers: 91 its mask, 301 its description,
;;;; 290 whether it was saved in a viewport, 302 the current layer, then for each layer 330 the layer, 90 its flags, 62, 370,
;;;; 331 its linetype, 1 the plot style, 92 the true colour, 440 the transparency.
;;;;
;;;; The bits of the mask: 1 on, 2 frozen, 4 locked, 8 plot, 16 frozen in new viewports, 32 colour, 64 linetype,
;;;; 128 lineweight, 256 plot style, 1024 transparency. 32768 hides the state, 65536 is on the one restored last. The flags of
;;;; a layer are the bits 1 (off) to 16.

(in-package #:clautolisp.cador)

(defconstant +whole-state+ 2047)
(defconstant +hidden-state+ 32768)
(defconstant +last-restored-state+ 65536)

(defun %layer-states-dictionary (host &optional make)
  "The handle of the dictionary of the states of the layers, or NIL; with MAKE it is made if there is none."
  (let* ((table (%extension-dictionary-owner-handle host '(:table :layer)))
         (extension (if make (%ensure-extension-dictionary host table) (%extension-dictionary-handle host table))))
    (when (and extension (%live-handle-p host extension))
      (when make
        (%add-dictionary-object host extension "ACAD_LAYERSTATES" (%dictionary-dxf)))
      (%dictionary-entry host extension "ACAD_LAYERSTATES"))))

(defun %saved-states (host)
  "((NAME . ENTITY) ...) of the states, the oldest first."
  (let ((dictionary (%layer-states-dictionary host)))
    (sort (loop for (name . handle) in (and dictionary (%dictionary-entries host dictionary))
                for entity = (safe-find-entity (cador-active-drawing host) handle)
                when entity collect (cons name entity))
          #'< :key (lambda (entry) (parse-integer (entity-handle-id (cdr entry)) :radix 16)))))

(defun %saved-state (host name)
  (cdr (assoc name (%saved-states host) :test #'string-equal)))

(defun %state-group (state code)
  (cdr (assoc code (%xrecord-pairs state))))

(defun %put-state-group (state code value)
  (setf (cdr (assoc code (%xrecord-pairs state))) value))

(defun %state-rows (state)
  "The groups of each layer of STATE."
  (let ((rows '()))
    (dolist (pair (%xrecord-pairs state) (mapcar #'reverse (nreverse rows)))
      (cond ((eql 330 (car pair)) (push (list pair) rows))
            (rows (push pair (first rows)))))))

(defun %put-state-rows (state rows)
  (let* ((data (entity-handle-data state)) (pairs (%xrecord-pairs state)))
    (setf (entity-handle-data state)
          (append (ldiff data (member 330 pairs :key #'car)) (apply #'append rows)))))

(defun %layers-in-order (host)
  "The records of the layers, the oldest first."
  (let ((records '()))
    (clautolisp.drawing:map-table-records (lambda (record) (push record records)) (cador-active-drawing host) :layer)
    (dolist (record records) (clautolisp.drawing:ensure-record-handle (cador-active-drawing host) record))
    (sort records #'< :key (lambda (record) (parse-integer (symbol-table-record-id record) :radix 16)))))

(defun %state-row (host record viewport)
  "The groups of the layer RECORD in a state; with VIEWPORT, an ENAME, what it has there."
  (let* ((name (symbol-table-record-name record)) (flags (or (%layer-record-group host name 70) 0))
         (color (or (%layer-record-group host name 62) 7)) (index (abs color)) (true (%layer-record-group host name 420))
         (weight (or (%layer-record-group host name 370) -3)) (ltype (or (%layer-record-group host name 6) "Continuous"))
         (transparency (or (%layer-transparency-group host name) 0)))
    (when viewport
      (flet ((own (property) (clautolisp.autolisp-host:host-viewport-layer-property host name viewport property)))
        (let ((own (own :color)))
          (if (eql 420 (car own)) (setf true (cdr own)) (setf index (cdr own) true nil)))
        (setf weight (own :lweight) ltype (or (%com-string (own :ltype)) ltype))
        (let ((opacity (own :transparency))) (unless (eql 255 opacity) (setf transparency (logior #x2000000 opacity))))))
    (let ((ltype-record (cador-find-table-record host :ltype ltype)))
      (append (list (cons 330 (symbol-table-record-id record))
                    (cons 90 (logior (if (minusp color) 1 0) (if (logtest 1 flags) 2 0) (if (logtest 4 flags) 4 0)
                                     (if (eql 0 (%layer-record-group host name 290)) 0 8) (if (logtest 2 flags) 16 0)))
                    (cons 62 index) (cons 370 weight)
                    (cons 331 (if ltype-record
                                  (clautolisp.drawing:ensure-record-handle (cador-active-drawing host) ltype-record)
                                  "0"))
                    (cons 1 (format nil "Color_~D" index)))
              (and true (list (cons 92 (- (logior #xC2000000 true) (ash 1 32)))))
              (list (cons 440 transparency))))))

(defun %save-layer-state (host name mask viewport &key replace)
  "Save the layers as the state NAME. True when done: one that is there stays, unless REPLACE."
  (let ((there (%saved-state host name)))
    (when (and (string/= "" name) (or replace (null there)))
      (let ((groups (append (list (cons 91 (if mask (logand +whole-state+ mask) +whole-state+)) (cons 301 "")
                                  (cons 290 (if viewport 1 0)) (cons 302 (%layer-current host)))
                            (loop for record in (%layers-in-order host) append (%state-row host record viewport)))))
        (unless there
          ;; any name but an empty one, "a|b" too
          (let ((drawing (cador-active-drawing host)) (dictionary (%layer-states-dictionary host t)))
            (setf there (clautolisp.drawing:add-entity drawing (%xrecord-dxf) :object-p t))
            (clautolisp.drawing:dictionary-remove-entry drawing dictionary name)
            (clautolisp.drawing:dictionary-add-entry drawing dictionary name (entity-handle-id there))))
        (%put-state-groups there groups)
        t))))

(defun %put-state-groups (state groups)
  (let ((data (entity-handle-data state)))
    (setf (entity-handle-data state) (append (ldiff data (%xrecord-pairs state)) groups))))

(defun %layer-of-row (host row)
  "The record of the layer of ROW, or NIL when it is gone."
  (let ((record (%find-table-record-by-id host (cdr (assoc 330 row)))))
    (and record (eq :layer (symbol-table-record-kind record)) record)))

(defun %restore-layer (host name row mask)
  "Give the layer NAME what ROW and the bits of MASK say."
  (let ((flags (or (cdr (assoc 90 row)) 8)))
    (flet ((wanted-p (bit) (logtest bit mask))
           (put (code value default)
             (unless (eql value (or (%layer-record-group host name code) default))
               (%set-layer-record-group host name code value))))
      (when (wanted-p 32)
        (%set-layer-color host name (cdr (assoc 62 row))
                          (let ((true (cdr (assoc 92 row)))) (and true (ldb (byte 24 0) true)))))
      (when (wanted-p 1)
        (let ((index (abs (or (%layer-record-group host name 62) 7)))) (put 62 (if (logtest 1 flags) (- index) index) 7)))
      (loop for (bit . flag) in '((2 . 1) (4 . 4) (16 . 2))
            when (wanted-p bit) do (%set-layer-flag host name flag (logtest bit flags)))
      (when (wanted-p 8) (put 290 (if (logtest 8 flags) 1 0) 1))
      (when (wanted-p 64)
        (let ((ltype (%linetype-name-of-handle host (cdr (assoc 331 row)))))
          (when ltype (%set-layer-record-group host name 6 ltype))))
      (when (wanted-p 128) (put 370 (cdr (assoc 370 row)) -3))
      (when (wanted-p 1024)
        (let ((transparency (or (cdr (assoc 440 row)) 0)) (there (or (%layer-transparency-group host name) 0)))
          (unless (eql transparency there)
            (%put-layer-xdata host name "AcCmTransparency"
                              (and (/= 0 transparency) (list (cons 1071 transparency))))))))))

(defun %restore-in-viewport (host name row mask viewport)
  "Give the layer NAME in VIEWPORT, an ENAME, properties of its own as ROW and MASK say."
  (flet ((put (bit property value)
           (when (logtest bit mask)
             (clautolisp.autolisp-host:host-put-viewport-layer-property host (list name) (list viewport) property value))))
    (let ((true (cdr (assoc 92 row))) (transparency (cdr (assoc 440 row))))
      (put 32 :color (if true (cons 420 (ldb (byte 24 0) true)) (cons 62 (cdr (assoc 62 row)))))
      (put 64 :ltype (%linetype-name-of-handle host (cdr (assoc 331 row))))
      (put 128 :lweight (cdr (assoc 370 row)))
      (put 1024 :transparency (and transparency (/= 0 transparency) (ldb (byte 8 0) transparency))))))

(defun %restore-layer-state (host name mask viewport flags)
  "Give the layers back what the state NAME says of the bits of MASK. FLAGS: 1 turns the layers off that are not in the
state, 2 freezes them, 4 gives the properties to the layers in VIEWPORT only. True when there is such a state."
  (let ((state (%saved-state host name)))
    (when state
      (%call-noting-layers
       host
       (lambda ()
         (let ((names '()))
           (dolist (row (%state-rows state))
             (let ((record (%layer-of-row host row)))
               (when record
                 (let ((layer (symbol-table-record-name record)))
                   (push layer names)
                   (cond ((and viewport (logtest 4 flags))
                          (%restore-in-viewport host layer row mask viewport)
                          (%restore-layer host layer row (logandc2 mask (logior 32 64 128 1024))))
                         (t (%restore-layer host layer row mask)))))))
           (let ((current (%state-group state 302)))
             (when (and current (cador-find-table-record host :layer current) (not (%layer-frozen-p host current)))
               (cador-set-sysvar host "CLAYER" current)))
           (dolist (record (%layers-in-order host))
             (let ((layer (symbol-table-record-name record)))
               (unless (member layer names :test #'string-equal)
                 (when (logtest 1 flags)
                   (%set-layer-record-group host layer 62 (- (abs (or (%layer-record-group host layer 62) 7)))))
                 (when (and (logtest 2 flags) (not (string-equal layer (%layer-current host))))
                   (%set-layer-flag host layer 1 t))))))))
      (loop for (nil . other) in (%saved-states host)
            do (%put-state-group other 91 (logandc2 (%state-group other 91) +last-restored-state+)))
      (%put-state-group state 91 (logior +last-restored-state+ (%state-group state 91)))
      t)))

;;; --- Files ----------------------------------------------------------------------------------------------------------
;;;
;;; A file .las is a part of a DXF file, with the names of the layers (8) and the linetypes (6), and 2 for the plot style.

(defun %state-with-names (state layer-name ltype-name)
  "The groups of STATE as a file has them; LAYER-NAME and LTYPE-NAME give the name of a handle, or NIL."
  (append (loop for pair in (%xrecord-pairs state) until (eql 330 (car pair)) collect pair)
          (loop for row in (%state-rows state)
                for layer = (funcall layer-name (cdr (assoc 330 row)))
                when layer
                  append (cons (cons 8 layer)
                               (loop for (code . value) in (rest row)
                                     collect (case code
                                               (331 (cons 6 (or (funcall ltype-name value) "Continuous")))
                                               (1 (cons 2 value))
                                               (t (cons code value))))))))

(defun %export-layer-state (host name path)
  "Write the state NAME to the file PATH. True when done."
  (let ((state (%saved-state host name)))
    (when state
      (let ((groups (%state-with-names state
                                       (lambda (handle)
                                         (let ((record (%find-table-record-by-id host handle)))
                                           (and record (symbol-table-record-name record))))
                                       (lambda (handle) (%linetype-name-of-handle host handle)))))
        (handler-case
            (with-open-file (out (uiop:parse-native-namestring path) :direction :output :if-exists :supersede
                                                                     :external-format :utf-8)
              (flet ((put (code value) (format out "~3D~%~A~%" code value)))
                (put 0 "LAYERSTATEDICTIONARY")
                (put 0 "LAYERSTATE")
                (put 1 name)
                (loop for (code . value) in groups
                      do (put code (cond ((stringp value) value)
                                         ((member code '(90 91 92 440)) (format nil "~9D" value))
                                         (t (format nil "~6D" value)))))
                t))
          (file-error () nil))))))

(defun %states-of-file (path)
  "((NAME GROUPS) ...) of the file PATH; :NO-FILE when it cannot be read."
  (let ((text (or (ignore-errors (uiop:read-file-string path :external-format :utf-8))
                  (ignore-errors (uiop:read-file-string path :external-format :latin-1)))))
    (if (null text)
        :no-file
        (let ((states '()))
          (loop for (code-line value) on (%split-string-on #\Newline (remove #\Return text)) by #'cddr
                for code = (ignore-errors (parse-integer code-line))
                while (and code value)
                do (cond ((eql 0 code) (when (string= value "LAYERSTATE") (push (list nil '()) states)))
                         ((null states))
                         ((and (eql 1 code) (null (first (first states)))) (setf (first (first states)) value))
                         (t (push (cons code (if (member code '(1 2 6 8 301 302))
                                                 value
                                                 (or (ignore-errors (parse-integer value)) 0)))
                                  (second (first states))))))
          (loop for (name groups) in (nreverse states)
                when name collect (list name (reverse groups)))))))

(defun %import-layer-state (host name groups)
  "Make the state NAME of GROUPS, which have names for the layers and linetypes. A layer that is not there is made."
  (let ((drawing (cador-active-drawing host)))
    (%save-layer-state host name nil nil :replace t)
    (%put-state-groups
     (%saved-state host name)
     (loop for (code . value) in groups
           collect (case code
                     (8 (%ensure-layer host value)
                      (cons 330 (clautolisp.drawing:ensure-record-handle drawing (cador-find-table-record host :layer value))))
                     (6 (let ((record (or (cador-find-table-record host :ltype value)
                                          (cador-find-table-record host :ltype "Continuous"))))
                          (cons 331 (if record (clautolisp.drawing:ensure-record-handle drawing record) "0"))))
                     (2 (cons 1 value))
                     (t (cons code value)))))
    t))

(defun %state-of-drawing (path name)
  "The groups, with names, of the state NAME in the drawing file PATH, or NIL."
  (let* ((found (%find-support-file (list path)))
         (drawing (and found (ignore-errors (clautolisp.drawing:read-drawing found)))))
    (when drawing
      (flet ((name-in (kind)
               (lambda (handle)
                 (let ((name nil))
                   (clautolisp.drawing:map-table-records
                    (lambda (record)
                      (when (equalp handle (symbol-table-record-id record)) (setf name (symbol-table-record-name record))))
                    drawing kind)
                   name))))
        ;; the state is an XRECORD of that name with layers in it
        (clautolisp.drawing:map-entities
         (lambda (entity)
           (when (eq :dictionary (entity-handle-kind entity))
             (loop for (key . handle) in (clautolisp.drawing:dictionary-object-entries drawing (entity-handle-id entity))
                   for state = (and (string-equal key name) (safe-find-entity drawing handle))
                   when (and state (eq :xrecord (entity-handle-kind state)) (%state-group state 302))
                     do (return-from %state-of-drawing
                          (%state-with-names state (name-in :layer) (name-in :ltype))))))
         drawing)
        nil))))

;;; --- What the functions call ----------------------------------------------------------------------------------------

(defmethod clautolisp.autolisp-host:host-layer-state ((host cador) operation &rest arguments)
  (destructuring-bind (&optional name a b c) arguments
    (let ((state (and (stringp name) (%saved-state host name))))
      (flet ((visible-names (hidden)
               (loop for (name . state) in (%saved-states host)
                     when (or hidden (not (logtest +hidden-state+ (%state-group state 91)))) collect name)))
        (ecase operation
          (:names (visible-names name))
          (:has (and state t))
          (:save (%save-layer-state host name a b :replace c))
          (:restore (%restore-layer-state host name (or a +whole-state+) b (or c 0)))
          (:restore-as-saved (and state (%restore-layer-state host name (logand +whole-state+ (%state-group state 91))
                                                              a (or b 0))))
          (:delete (when state
                     (%erase-dictionary-object host (entity-handle-id state))
                     t))
          (:rename (when (and state (string/= "" a) (null (%saved-state host a)))
                     (%rename-dictionary-entry host (%layer-states-dictionary host) name a)
                     t))
          (:mask (and state (%state-group state 91)))
          (:put-mask (when state (%put-state-group state 91 a) t))
          (:description (and state (%state-group state 301)))
          (:put-description (when state (%put-state-group state 301 a) t))
          (:last (car (find-if (lambda (entry) (logtest +last-restored-state+ (%state-group (cdr entry) 91)))
                               (%saved-states host))))
          (:layers (loop for row in (and state (%state-rows state))
                         for record = (%layer-of-row host row)
                         when record collect (symbol-table-record-name record)))
          (:remove-layers
           (when state
             (%put-state-rows state (remove-if (lambda (row)
                                                 (let ((record (%layer-of-row host row)))
                                                   (and record (member (symbol-table-record-name record) a :test #'string-equal))))
                                               (%state-rows state)))
             t))
          (:add-layers (and state (%add-layers-to-state host state a)))
          (:compare (and state (%layers-that-differ host state)))
          (:export (%export-layer-state host name a))
          (:import (let ((states (%states-of-file (or (%find-support-file (list name)) name))))
                     (cond ((eq :no-file states) :no-file)
                           (states (loop for (name groups) in states do (%import-layer-state host name groups)) t))))
          (:import-from-drawing (let ((groups (%state-of-drawing name a)))
                                  (cond (groups (and (%import-layer-state host a groups) t))
                                        ((not (%find-support-file (list name))) :no-file)))))))))

;;; AutoCAD only, from its documentation; not measured.

(defun %add-layers-to-state (host state layers)
  "LAYERS: (NAME FLAGS (CODE . COLOUR) LINETYPE LINEWEIGHT PLOT-STYLE) ... True when all are layers of the drawing."
  (when (every (lambda (layer) (cador-find-table-record host :layer (first layer))) layers)
    (dolist (layer layers t)
      (destructuring-bind (name flags color ltype weight plot-style) layer
        (let* ((record (cador-find-table-record host :layer name)) (row (%state-row host record nil))
               (true (and (eql 420 (car color)) (cdr color))) (index (if (eql 62 (car color)) (cdr color) 7))
               (ltype-record (cador-find-table-record host :ltype (or ltype "Continuous")))
               (flags (or flags 0)))
          (setf row (append (list (assoc 330 row)
                                  ;; here 8 is no plot
                                  (cons 90 (logxor 8 (logand 31 flags)))
                                  (cons 62 index) (cons 370 (or weight -3))
                                  (cons 331 (if ltype-record
                                                (clautolisp.drawing:ensure-record-handle (cador-active-drawing host) ltype-record)
                                                "0"))
                                  (cons 1 (or plot-style (format nil "Color_~D" index))))
                            (and true (list (cons 92 (- (logior #xC2000000 true) (ash 1 32)))))
                            (list (cons 440 0))))
          (let* ((rows (%state-rows state)) (there (find (cdr (assoc 330 row)) rows :key (lambda (row) (cdr (first row))) :test #'equalp)))
            (%put-state-rows state (if there (substitute row there rows) (append rows (list row))))))))))

(defun %layers-that-differ (host state)
  "The names of the layers that are not as STATE has them, by its mask."
  (let ((mask (%state-group state 91)))
    (loop for row in (%state-rows state)
          for record = (%layer-of-row host row)
          for now = (and record (%state-row host record nil))
          when (and now
                    (or (/= 0 (logand mask 31 (logxor (cdr (assoc 90 row)) (cdr (assoc 90 now)))))
                        (loop for (bit . code) in '((32 . 62) (32 . 92) (64 . 331) (128 . 370) (1024 . 440))
                              thereis (and (logtest bit mask) (not (equalp (cdr (assoc code row)) (cdr (assoc code now))))))))
            collect (symbol-table-record-name record))))

;;; --- -LAYER State ---------------------------------------------------------------------------------------------------

(defun %state-mask-of-options (tokens mask)
  "(values MASK REST): each option up to RETURN changes one bit of MASK."
  (loop
    (let ((token (first tokens)))
      (cond ((or (null tokens) (%note-input-end token)) (return (values mask tokens)))
            ((equal token "") (return (values mask (rest tokens))))
            (t (let ((bit (cond ((%command-option-p token "on" "o") 1) ((%command-option-p token "f" "frozen") 2)
                                ((%command-option-p token "l" "lock") 4) ((%command-option-p token "p" "plot") 8)
                                ((%command-option-p token "n" "newvpfreeze") 16) ((%command-option-p token "c" "color") 32)
                                ((%command-option-p token "t" "linetype") 64) ((%command-option-p token "w" "lineweight") 128)
                                ((%command-option-p token "s" "plotstyle") 256)
                                ((%command-option-p token "tr" "transparency") 1024))))
                 (when bit (setf mask (logxor bit mask)))
                 (pop tokens)))))))

(defun %layer-state-options (host tokens)
  "The option State of -LAYER: Save, Restore, Edit, Name, Delete, Import, EXport up to RETURN; ? ends it. Returns the rest."
  (flet ((ask (test)
           ;; what TEST does not take is asked again, a RETURN too
           (loop
             (cond ((or (null tokens) (%note-input-end (first tokens))) (return nil))
                   (t (let ((text (%text-token (pop tokens))))
                        (if (and (stringp text) (string/= "" text) (funcall test text))
                            (return text)
                            (%note-refused-input "~A for a layer state" text)))))))
         (there-p (name) (%saved-state host name)))
    (loop
      (let ((token (first tokens)))
        (cond
          ((or (null tokens) (%note-input-end token)) (return))
          ((equal "" token) (pop tokens) (return))
          ((%command-option-p token "?")
           (pop tokens)
           (unless (or (null tokens) (%note-input-end (first tokens))) (pop tokens))
           (return))
          ((%command-option-p token "s" "save")
           (pop tokens)
           (let ((name (ask (complement #'there-p))))
             (when name
               (multiple-value-bind (mask rest) (%state-mask-of-options tokens +whole-state+)
                 (setf tokens rest)
                 (%save-layer-state host name mask nil)))))
          ((%command-option-p token "r" "restore")
           (pop tokens)
           (let ((name (ask #'there-p)))
             (when name (clautolisp.autolisp-host:host-layer-state host :restore-as-saved name))))
          ((%command-option-p token "e" "edit")
           (pop tokens)
           (let ((name (ask #'there-p)))
             (when name
               (multiple-value-bind (mask rest) (%state-mask-of-options tokens (%state-group (%saved-state host name) 91))
                 (setf tokens rest)
                 (%put-state-group (%saved-state host name) 91 mask)))))
          ((%command-option-p token "n" "name")
           (pop tokens)
           (let* ((name (ask #'there-p)) (new (and name (ask (complement #'there-p)))))
             (when new (clautolisp.autolisp-host:host-layer-state host :rename name new))))
          ((%command-option-p token "d" "delete")
           (pop tokens)
           (let ((name (ask #'there-p)))
             (when name (clautolisp.autolisp-host:host-layer-state host :delete name))))
          ((%command-option-p token "i" "import")
           (pop tokens)
           (let ((path (ask (constantly t)))) (when path (clautolisp.autolisp-host:host-layer-state host :import path))))
          ((%command-option-p token "ex" "export")
           (pop tokens)
           (let* ((name (ask #'there-p)) (path (and name (ask (constantly t)))))
             (when path (%export-layer-state host name path))))
          ((or (not (stringp token)) (%explicit-command-token-p (string-left-trim "_" token))) (return))
          (t (pop tokens)))))
    tokens))
