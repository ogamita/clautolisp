(in-package #:clautolisp.cador)

;;;; -LAYER, from what BricsCAD V26 answers to probes/sunset/probe-layer-command.lsp (2026-12-24):
;;;;
;;;; - RETURN for the layers of Color, Ltype, LWeight, Plot and TRansparency means the current one;
;;;;   it is refused for those of LOck and Description, and means none for the other options;
;;;; - the names can be a list, with wildcards; one that is not there changes nothing, none is made;
;;;; - a value that is refused is asked again;
;;;; - the current layer cannot be frozen; OFF asks whether it is to be off; a frozen one cannot be Set
;;;;   nor Made, one that is off is on again when it is Made.

(defun %linetype-of-file-p (name)
  "Whether NAME is a linetype of the files of the products, which Ltype loads by itself."
  (or (loop for family in '("BORDER" "CENTER" "DASHDOT" "DASHED" "DIVIDE" "DOT" "HIDDEN" "PHANTOM")
            thereis (member name (list family (concatenate 'string family "2")
                                       (concatenate 'string family "X2"))
                            :test #'string-equal))
      (loop for number from 2 to 15
            thereis (string-equal name (format nil "ACAD_ISO~2,'0DW100" number)))))

(defun %layer-current (host) (%getvar-string host "CLAYER" "0"))

(defun %layers-named (host token)
  "The names of the layers of the drawing that TOKEN, a list of names and patterns, takes."
  (and (stringp token)
       (loop for name in (%split-string-on #\, token)
             if (cador-find-table-record host :layer name) collect name
             else if (and (clautolisp.autolisp-runtime:wildcard-pattern-p name))
                    append (remove-if-not (lambda (layer) (simple-wildcard-match-p layer name))
                                          (%record-names host :layer)))))

(defun %take-layers (host tokens default)
  "(values NAMES REST) of the layers an option asks for. DEFAULT is what RETURN means: T for the
current one, :REFUSED when they are asked again, NIL for none."
  (when (eq default :refused)
    (loop while (equal (first tokens) "") do (pop tokens)))
  (cond ((%note-input-end (first tokens)) (values '() tokens))
        ((null tokens) (values '() '()))
        ((equal (first tokens) "")
         (values (and default (list (%layer-current host))) (rest tokens)))
        (t (%text-token (first tokens))
           (values (%layers-named host (first tokens)) (rest tokens)))))

(defun %take-layer-value (tokens reader default)
  "(values VALUE REST) of the first of TOKENS that READER takes; DEFAULT is the value of RETURN."
  (loop
    (cond ((or (null tokens) (%note-input-end (first tokens))) (return (values nil tokens)))
          ((equal (first tokens) "") (return (values default (rest tokens))))
          (t (let ((value (and (stringp (first tokens)) (funcall reader (first tokens)))))
               (when value (%text-token (first tokens)))
               (pop tokens)
               (when value (return (values value tokens))))))))

(defun %layer-true-color-number (token)
  "The colour \"red,green,blue\" as the group 420 has it."
  (let ((parts (mapcar (lambda (part) (ignore-errors (parse-integer part)))
                       (%split-string-on #\, token))))
    (and (= 3 (length parts))
         (every (lambda (part) (and part (<= 0 part 255))) parts)
         (reduce (lambda (color part) (+ (* 256 color) part)) parts))))

(defun %line-weight-near (token)
  "The lineweight, in hundredths of a millimeter, nearest to TOKEN millimeters; -3 for Default."
  (if (%command-option-p token "d" "default")
      -3
      (let ((given (%command-token-number token)))
        (and given (<= 0 given)
             (let ((best 0))
               (dolist (weight (remove-if #'minusp *line-weights*) best)
                 (when (< (abs (- weight (* 100 given))) (abs (- best (* 100 given))))
                   (setf best weight))))))))

(defun %set-layer-color (host name index &optional true)
  "Give the layer the colour INDEX, and the true one TRUE; one that is off stays off."
  (%set-layer-record-group host name 62
                           (if (minusp (or (%layer-record-group host name 62) 7)) (- index) index))
  (if true
      (%set-layer-record-group host name 420 true)
      (%remove-layer-record-group host name 420)))

(defun %put-layer-xdata (host name application pairs)
  (let ((record (cador-find-table-record host :layer name)))
    (setf (symbol-table-record-data record)
          (%put-xdata host (symbol-table-record-data record) application pairs))))

(defun %set-layer-flag (host name bit on)
  (let ((flags (or (%layer-record-group host name 70) 0)))
    (%set-layer-record-group host name 70 (if on (logior flags bit) (logandc2 flags bit)))))

(defun %layer-frozen-p (host name)
  (logtest 1 (or (%layer-record-group host name 70) 0)))

(defun %cmd-layer (host tokens)
  "LAYER / -LAYER: Make, Set, New, Rename, ON, OFF, Color, Ltype, LWeight, TRansparency, Plot,
Freeze, Thaw, LOck, Unlock and Description, until RETURN."
  (macrolet ((with-layers ((name &key default) &body body)
               `(multiple-value-bind (names rest) (%take-layers host tokens ,default)
                  (setf tokens rest)
                  (dolist (,name names) ,@body)))
             (with-value ((value reader &optional default) &body body)
               `(multiple-value-bind (,value rest) (%take-layer-value tokens ,reader ,default)
                  (setf tokens rest)
                  (when ,value ,@body))))
    (flet ((on (name)
             (%set-layer-record-group host name 62 (abs (or (%layer-record-group host name 62) 7))))
           (off (name)
             (%set-layer-record-group host name 62 (- (abs (or (%layer-record-group host name 62) 7)))))
           (current-p (name) (string-equal name (%layer-current host)))
           (name-token ()
             (cond ((%note-input-end (first tokens)) nil)
                   ((%plain-string-token (first tokens)) (pop tokens)))))
      (loop
        (let ((token (first tokens)))
          (cond
            ((or (null tokens) (%note-input-end token)) (return))
            ((equal token "") (pop tokens) (return))
            ((%command-option-p token "n" "new")
             (pop tokens)
             (let ((names (name-token)))
               (when names
                 (dolist (name (%split-string-on #\, names))
                   (when (setf name (%name-for-command name :trim t)) (%ensure-layer host name))))))
            ((%command-option-p token "m" "make")
             (pop tokens)
             (let* ((given (name-token)) (name (and given (or (cador-find-table-record host :layer given) (%name-for-command given :trim t)))))
               (when name
                 (setf name (if (stringp name) name (symbol-table-record-name name)))
                 (%ensure-layer host name)
                 (cond ((%layer-frozen-p host name)
                        (%note-refused-input "~A, a frozen layer" name))
                       (t (on name)
                          (cador-set-sysvar host "CLAYER" name))))))
            ;; Set does not make a layer: a name the drawing lacks changes nothing
            ;; on AutoCAD 2022 and BricsCAD V25 / V27 (probe-catalogue-gaps-8.lsp).
            ((%command-option-p token "s" "set")
             (pop tokens)
             (let ((name (name-token)))
               (when name
                 (cond ((not (cador-find-table-record host :layer name))
                        (%note-refused-input "~A, a layer that LAYER does not find" name))
                       ((find #\| name)
                        (%note-refused-input "~A, a layer of an external reference" name))
                       ((%layer-frozen-p host name)
                        (%note-refused-input "~A, a frozen layer" name))
                       (t (cador-set-sysvar host "CLAYER" name))))))
            ((%command-option-p token "r" "rename")
             (pop tokens)
             (let* ((old (name-token)) (new (and old (name-token)))
                    (record (and old (cador-find-table-record host :layer old))))
               (when (and new record (string/= old "0") (not (%refused-record-name-p new))
                          (not (cador-find-table-record host :layer new)))
                 (host-vlax-put-property host (com-object->vla (%layer-object host old))
                                           "Name" (%al-string new)))))
            ((%command-option-p token "c" "color" "colour")
             (pop tokens)
             (cond ((%command-option-p (first tokens) "t" "truecolor")
                    (pop tokens)
                    (with-value (true #'%layer-true-color-number)
                      (with-layers (name :default t)
                        (%set-layer-color host name
                                          (clautolisp.autolisp-runtime:aci-nearest-index
                                           (ldb (byte 8 16) true) (ldb (byte 8 8) true)
                                           (ldb (byte 8 0) true))
                                          true))))
                   (t (with-value (index #'%layer-color-number)
                        (with-layers (name :default t)
                          (%set-layer-color host name index))))))
            ((%command-option-p token "l" "ltype" "linetype")
             (pop tokens)
             ;; RETURN is Continuous here
             (with-value (linetype (lambda (name)
                                     (cond ((member name '("BYLAYER" "BYBLOCK") :test #'string-equal) nil)
                                           ((cador-find-table-record host :ltype name)
                                            (symbol-table-record-name
                                             (cador-find-table-record host :ltype name)))
                                           ((%linetype-of-file-p name) (%ensure-linetype host name))))
                                   "Continuous")
               (with-layers (name :default t)
                 (%set-layer-record-group host name 6 linetype))))
            ((%command-option-p token "lw" "lweight")
             (pop tokens)
             (with-value (weight #'%line-weight-near)
               (with-layers (name :default t)
                 (%set-layer-record-group host name 370 weight))))
            ((%command-option-p token "tr" "transparency")
             (pop tokens)
             (with-value (percent (lambda (token)
                                    (let ((n (%command-token-number token)))
                                      (and n (<= 0 n 90) n))))
               (with-layers (name :default t)
                 (%put-layer-xdata host name "AcCmTransparency"
                                   (list (cons 1071 (%transparency-group percent)))))))
            ((%command-option-p token "d" "description")
             (pop tokens)
             (let ((text (name-token)))
               (when text
                 (with-layers (name :default :refused)
                   (%put-layer-xdata host name *layer-description-application*
                                     (list (cons 1000 "") (cons 1000 text)))))))
            ((%command-option-p token "p" "plot")
             (pop tokens)
             (with-value (answer (lambda (token)
                                   (cond ((%command-option-p token "p" "plot") :plot)
                                         ((%command-option-p token "n" "no") :no))))
               (with-layers (name :default t)
                 (%set-layer-record-group host name 290 (if (eq answer :no) 0 1)))))
            ((%command-option-p token "on")
             (pop tokens)
             (with-layers (name) (on name)))
            ((%command-option-p token "off")
             (pop tokens)
             (with-layers (name)
               ;; the current one: "really want it off? <N>"
               (cond ((not (current-p name)) (off name))
                     ((%command-option-p (first tokens) "y" "yes") (pop tokens) (off name))
                     ((or (%command-option-p (first tokens) "n" "no") (equal (first tokens) ""))
                      (pop tokens)))))
            ((%command-option-p token "f" "freeze")
             (pop tokens)
             (with-layers (name)
               (unless (current-p name) (%set-layer-flag host name 1 t))))
            ((%command-option-p token "t" "thaw")
             (pop tokens)
             (with-layers (name) (%set-layer-flag host name 1 nil)))
            ((%command-option-p token "lo" "lock")
             (pop tokens)
             (with-layers (name :default :refused) (%set-layer-flag host name 4 t)))
            ((%command-option-p token "u" "unlock")
             (pop tokens)
             (with-layers (name) (%set-layer-flag host name 4 nil)))
            ;; the list; what cador does not have, with its answer
            ((%command-option-p token "a" "state")
             (pop tokens)
             (setf tokens (funcall '%layer-state-options host tokens)))
            ((%command-option-p token "mat" "material")
             (pop tokens)
             (let* ((name (name-token)) (material (and name (%named-object-handle host "ACAD_MATERIAL" name))))
               (with-layers (layer :default t)
                 (when material (%set-layer-record-group host layer 347 material)))))
            ((%command-option-p token "?" "e" "reconcile")
             (pop tokens)
             (when (stringp (first tokens))
               (let ((names (pop tokens))) (when (equal token "?") (funcall '%list-layers host names)))))
            ;; a command that comes next; anything else is refused, and the option asked again
            ((or (not (stringp token)) (%explicit-command-token-p (string-left-trim "_" token)))
             (return))
            (t (pop tokens))))))
    tokens))
