;;;; command-viewport-layers.lisp -- the layers that are frozen in the viewports of the layouts: VPLAYER and LAYVPI.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-more-commands-4.lsp and -5.lsp.
;;;;
;;;; BricsCAD V25 has no LAYVPI.
;;;;
;;;; A VIEWPORT has a group 331 with the handle of each layer that is frozen in it, before its 90; the flag 2 of a
;;;; layer (group 70) says that it is frozen in the viewports that are made later.
;;;;
;;;; The properties that a layer has in one viewport are in XRECORDs of the extension dictionary of the layer, one for
;;;; the colours, one for the linetypes...: probes/sunset/probe-hatches-frames-overrides.lsp and -2.lsp.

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

;;; --- the properties of the layers in one viewport ------------------------------------------------------------------

(defparameter *viewport-layer-properties*
  '((:color "ADSK_XREC_LAYER_COLOR_OVR" "{ADSK_LYR_COLOR_OVERRIDE" 420)
    (:ltype "ADSK_XREC_LAYER_LINETYPE_OVR" "{ADSK_LYR_LINETYPE_OVERRIDE" 343)
    (:lweight "ADSK_XREC_LAYER_LINEWT_OVR" "{ADSK_LYR_LINEWT_OVERRIDE" 91)
    (:transparency "ADSK_XREC_LAYER_ALPHA_OVR" "{ADSK_LYR_ALPHA_OVERRIDE" 440))
  "(PROPERTY ENTRY MARK CODE): the entry of the extension dictionary of a layer, what its groups begin with, and the
group of the value.")

(defun %signed-32 (number) (if (logbitp 31 number) (- number (expt 2 32)) number))

(defun %viewport-color-group (index true)
  "The group 420 of a colour, #xC2 before a true one and #xC3 before an index."
  (%signed-32 (if true (logior #xC2000000 true) (logior #xC3000000 index))))

(defun %layer-overrides (host name property)
  "((VIEWPORT . VALUE) ...) of the layer NAME, the viewports by their handles."
  (destructuring-bind (entry mark code) (rest (assoc property *viewport-layer-properties*))
    (declare (ignore mark))
    (let* ((layer (%layer-handle host name))
           (dictionary (and layer (%extension-dictionary-handle host layer)))
           (handle (and dictionary (%live-handle-p host dictionary)
                        (cdr (assoc entry (%dictionary-entries host dictionary) :test #'string-equal))))
           (record (and handle (safe-find-entity (cador-active-drawing host) handle))))
      (loop for ((nil . viewport) (value-code . value)) on (member 335 (and record (entity-handle-data record)) :key #'car)
            when (eql code value-code) collect (cons viewport value)))))

(defun %set-layer-overrides (host name property overrides)
  "Write OVERRIDES, as %LAYER-OVERRIDES gives them; without any the entry goes."
  (destructuring-bind (entry mark code) (rest (assoc property *viewport-layer-properties*))
    (let* ((drawing (cador-active-drawing host)) (dictionary (%ensure-extension-dictionary host (%layer-handle host name)))
           (groups (loop for (viewport . value) in overrides
                         append (list (cons 102 mark) (cons 335 viewport) (cons code value) (cons 102 "}")))))
      (if (null groups)
          (when (assoc entry (%dictionary-entries host dictionary) :test #'string-equal)
            (clautolisp.drawing:dictionary-remove-entry drawing dictionary entry))
          (progn
            (%add-dictionary-object host dictionary entry
                                    (list (cons 0 "XRECORD") (cons 330 dictionary) (cons 100 "AcDbXrecord") (cons 280 1)))
            (let* ((record (safe-find-entity drawing (cdr (assoc entry (%dictionary-entries host dictionary)
                                                                 :test #'string-equal))))
                   (data (entity-handle-data record)))
              (setf (entity-handle-data record)
                    (append (subseq data 0 (1+ (position 280 data :key #'car :from-end t))) groups))))))))

(defun %put-viewport-property (host viewports names property value)
  "Give the layers NAMES the VALUE of PROPERTY in VIEWPORTS. On BricsCAD the value the layer has anyway is none."
  (dolist (name names)
    (let ((overrides (%layer-overrides host name property)) (same (%layer-has-value-p host name property value)))
      (when same
        (%report-edit-option "a property for VPLAYER that the layer has anyway" "the viewport has it too"
                             "the viewport has none of its own"))
      (dolist (viewport viewports)
        (let* ((handle (entity-handle-id viewport)) (known (assoc handle overrides :test #'equalp)))
          (cond ((and same (%command-bricscad-p)) (setf overrides (remove known overrides)))
                (known (setf overrides (substitute (cons handle value) known overrides)))
                (t (setf overrides (append overrides (list (cons handle value))))))))
      (%set-layer-overrides host name property
                            ;; BricsCAD has them as they were made
                            (if (%command-bricscad-p)
                                overrides
                                (sort (copy-list overrides) #'< :key (lambda (pair) (parse-integer (car pair) :radix 16))))))))

;;; What VL-VPLAYER-GET-... and VL-VPLAYER-SET-... of BricsCAD do: probes/sunset/probe-vl-vplayer.lsp.

(defmethod clautolisp.autolisp-host:host-layout-viewport ((host cador) number)
  (let ((viewport (and (not (eql 1 (cador-tilemode host)))
                       (find number (%sheet-viewports host) :key #'%viewport-number))))
    (and viewport (handle->ename host (entity-handle-id viewport)))))

(defmethod clautolisp.autolisp-host:host-viewport-layer-property ((host cador) layer viewport property)
  (let ((own (assoc (ename->handle viewport 'vl-vplayer host) (%layer-overrides host layer property) :test #'equalp)))
    (if own
        (let ((value (cdr own)))
          (values (ecase property
                    (:color (if (eql #xC2 (ldb (byte 8 24) value))
                                (cons 420 (ldb (byte 24 0) value))
                                (cons 62 (ldb (byte 16 0) value))))
                    (:ltype (%linetype-name-of-handle host value))
                    (:lweight value)
                    (:transparency (ldb (byte 8 0) value)))
                  t))
        (values (ecase property
                  (:color (let ((true (%layer-record-group host layer 420)))
                            (if true (cons 420 true) (cons 62 (abs (or (%layer-record-group host layer 62) 7))))))
                  (:ltype (or (%layer-record-group host layer 6) "Continuous"))
                  (:lweight (or (%layer-record-group host layer 370) -3))
                  (:transparency (let ((group (%layer-transparency-group host layer)))
                                   (if group (ldb (byte 8 0) group) 255))))
                nil))))

(defun %linetype-name-of-handle (host handle)
  (loop for name in (%table-names-sorted host :ltype)
        when (equalp handle (clautolisp.drawing:ensure-record-handle (cador-active-drawing host)
                                                                     (cador-find-table-record host :ltype name)))
          return name))

(defmethod clautolisp.autolisp-host:host-put-viewport-layer-property ((host cador) layers viewports property value)
  (let ((group (and value
                    (ecase property
                      (:color (%viewport-color-group (cdr value) (and (eql 420 (car value)) (cdr value))))
                      (:ltype (clautolisp.drawing:ensure-record-handle
                               (cador-active-drawing host) (cador-find-table-record host :ltype value)))
                      (:lweight value)
                      (:transparency (logior #x2000000 value))))))
    (dolist (layer layers)
      (let ((overrides (%layer-overrides host layer property)))
        (dolist (viewport viewports)
          (let* ((handle (ename->handle viewport 'vl-vplayer host)) (known (assoc handle overrides :test #'equalp)))
            (setf overrides (cond ((null group) (remove known overrides))
                                  (known (substitute (cons handle group) known overrides))
                                  (t (append overrides (list (cons handle group))))))))
        (when (or overrides (%layer-overrides host layer property))
          (%set-layer-overrides host layer property overrides))))
    t))

(defun %layer-has-value-p (host name property value)
  (ecase property
    (:color (let ((true (%layer-record-group host name 420)))
              (eql value (%viewport-color-group (abs (or (%layer-record-group host name 62) 7)) true))))
    (:ltype (let ((record (cador-find-table-record host :ltype (or (%layer-record-group host name 6) "Continuous"))))
              (and record (equalp value (clautolisp.drawing:ensure-record-handle (cador-active-drawing host) record)))))
    (:lweight (eql value (or (%layer-record-group host name 370) -3)))
    ;; none is not 0 here
    (:transparency (eql value (%layer-transparency-group host name)))))

(defun %layer-transparency-group (host name)
  (let* ((record (cador-find-table-record host :layer name))
         (xdata (and record (cdr (assoc -3 (symbol-table-record-data record))))))
    (cdr (assoc 1071 (cdr (assoc "AcCmTransparency" xdata :test #'equal))))))

(defun %overrides-in-viewport-p (host handle)
  "Whether a layer has a property of its own in the viewport HANDLE."
  (loop for name in (%table-names-sorted host :layer)
        thereis (loop for (property) in *viewport-layer-properties*
                      thereis (assoc handle (%layer-overrides host name property) :test #'equalp))))

(defun %viewport-overrides-p (host)
  "Whether a layer has a property of its own in the current viewport of a layout."
  (let ((viewport (and (not (eql 1 (cador-tilemode host))) (%current-viewport host))))
    (and viewport (%overrides-in-viewport-p host (entity-handle-id viewport)))))

(defun %viewport-layer-value (host tokens)
  "(values PROPERTY VALUE REST) of the options Color, Ltype, LWeight and TRansparency of VPLAYER."
  (let ((option (first tokens)) (tokens (rest tokens)))
    (flet ((value (property reader &optional default)
             (multiple-value-bind (value rest) (%take-layer-value tokens reader default)
               (values property value rest))))
      (cond ((%command-option-p option "c" "color")
             (if (%command-option-p (first tokens) "t" "truecolor")
                 (progn (pop tokens)
                        (value :color (lambda (token)
                                        (let ((true (%layer-true-color-number token)))
                                          (and true (%viewport-color-group 0 true))))))
                 (value :color (lambda (token)
                                 (let ((index (%layer-color-number token))) (and index (%viewport-color-group index nil)))))))
            ((%command-option-p option "l" "lt" "ltype")
             (flet ((handle-of (name)
                      (let ((record (or (cador-find-table-record host :ltype name)
                                        (and (%linetype-of-file-p name) (%ensure-linetype host name)
                                             (cador-find-table-record host :ltype name)))))
                        (and record (clautolisp.drawing:ensure-record-handle (cador-active-drawing host) record)))))
               (value :ltype #'handle-of (handle-of "Continuous"))))
            ((%command-option-p option "lw" "lweight")
             (value :lweight (lambda (token)
                               (let ((weight (%line-weight-near token)))
                                 (when (eql weight -3)
                                   (%report-edit-option "Default for the LWeight of VPLAYER" "it is -3" "it is asked again")
                                   (when (%command-bricscad-p) (setf weight nil)))
                                 weight))))
            (t (value :transparency (lambda (token)
                                      (let ((percent (%command-token-number token)))
                                        (and percent (<= 0 percent 90) (%transparency-group percent))))))))))

(defun %cmd-vplayer (host tokens)
  "VPLAYER: Color, Ltype, LWeight, TRansparency, Freeze, Thaw, Reset, Newfrz and Vpvisdflt until RETURN."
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
         (take-viewports (&optional sheet-too)
           (multiple-value-bind (viewports rest)
               ;; All has the sheet too for the properties
               (if (and sheet-too (%command-option-p (first tokens) "a" "all"))
                   (values (%sheet-viewports host) (rest tokens))
                   (%take-viewports host tokens))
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
          ((%command-option-p token "c" "color" "l" "lt" "ltype" "lw" "lweight" "tr" "transparency")
           (multiple-value-bind (property value rest) (%viewport-layer-value host tokens)
             (setf tokens rest)
             (let ((names (and value (take-layers))))
               (when names (%put-viewport-property host (take-viewports t) names property value)))))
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
