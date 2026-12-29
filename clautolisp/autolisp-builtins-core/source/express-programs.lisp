(in-package #:clautolisp.autolisp-builtins-core)

;;;; The functions of the Express Tools around a program (errors, commands, loading) and on polylines taken apart. They do
;;;; what BricsCAD V26 (macOS) does, measured 2026-12-25: probes/sunset/probe-express-programs.lsp, -2.lsp and -3.lsp.

;;; ACET-ERROR-INIT

(defun %express-errors ()
  "The variable with what ACET-ERROR-INIT has to put back: (HANDLER VARIABLES UNDO EXPRESSION) for each call, the last first."
  (intern-autolisp-symbol "*CLAL-EXPRESS-ERRORS*"))

(defun %express-error-stack ()
  (let ((stack (%express-errors))) (and (autolisp-symbol-value-bound-p stack) (autolisp-symbol-value stack))))

(defun %express-error-handler () (intern-autolisp-symbol "*ERROR*"))

(defun %express-leave-error (failed)
  "Put back what the last ACET-ERROR-INIT changed; when the program FAILED, undo and evaluate its expression too."
  (destructuring-bind ((handler variables undo expression) . rest) (%express-error-stack)
    (clautolisp.autolisp-runtime:set-autolisp-symbol-value (%express-errors) rest)
    (when undo
      (%express-cancel)
      (%express-command "_.UNDO" "_End")
      (when (and failed (eql 1 undo)) (%express-command "_.UNDO" "1")))
    (unwind-protect (when (and failed expression) (%express-run expression))
      (loop for (name . value) in variables do (builtin-setvar name value))
      (clautolisp.autolisp-runtime:set-autolisp-symbol-value (%express-error-handler) handler))))

(defun %express-run (expression)
  "Call EXPRESSION if it is a function, evaluate it if not."
  (if (or (typep expression '(or autolisp-subr autolisp-usubr))
          (and (consp expression) (typep (first expression) 'autolisp-symbol)
               (string= "LAMBDA" (autolisp-symbol-name (first expression)))))
      (call-autolisp-function (%applied-function expression "ACET-ERROR-INIT"))
      (builtin-eval expression)))

(defun %express-command-active-p () (logtest 3 (builtin-getvar (make-autolisp-string "CMDACTIVE"))))

(defun %express-cancel ()
  (loop repeat 4 while (%express-command-active-p) do (builtin-command-function)))

;;; Polylines

(defun %express-widths (data)
  "The start and end widths of the vertices of the light polyline DATA."
  (let ((widths '()) (all (%express-group 43 data)))
    (loop for (code . value) in data
          do (case code
               (10 (push (list (or all 0d0) (or all 0d0)) widths))
               (40 (when widths (setf (first (first widths)) value)))
               (41 (when widths (setf (second (first widths)) value)))))
    (nreverse widths)))

(defun %express-segment-ends (data)
  "(values START END BULGE) of the line or arc DATA in its own plane; nil for another kind."
  (let ((kind (%express-kind data)))
    (cond ((string= kind "LINE")
           (let ((normal (%express-normal data)))
             (values (builtin-trans (%express-group 10 data) 0 normal) (builtin-trans (%express-group 11 data) 0 normal) 0d0)))
          ((string= kind "ARC")
           (destructuring-bind (x y &optional (z 0d0)) (%express-group 10 data)
             (let ((radius (%express-group 40 data)) (from (%express-group 50 data)) (to (%express-group 51 data)))
               (flet ((place (angle) (list (+ x (* radius (cos angle))) (+ y (* radius (sin angle))) z)))
                 (values (place from) (place to) (tan (/ (mod (- to from) (* 2 pi)) 4))))))))))

(defun %express-chains (pieces start)
  "PIECES, (START END BULGE DATA), as chains of (POINT BULGE DATA), each with its last point; the first begins at START if it can."
  (let ((chains '()) (chain '()) (at start))
    (flet ((finish () (when chain (push (cons at (nreverse chain)) chains) (setf chain '()))))
      (loop for ((a b bulge data) next) on pieces
            for backwards = (cond ((and at (%express-same-place-p a at)) nil)
                                  ((and at (%express-same-place-p b at)) t)
                                  (t (finish)
                                     (and next (not (some (lambda (p) (%express-same-place-p b p)) (subseq next 0 2)))
                                          (some (lambda (p) (%express-same-place-p a p)) (subseq next 0 2)))))
            do (push (list (if backwards b a) (if backwards (- bulge) bulge) data) chain)
               (setf at (if backwards a b)))
      (finish))
    (nreverse chains)))

(defun %express-chain-polyline (chain normal generate widths)
  "Make the light polyline of CHAIN, (LAST-POINT (POINT BULGE DATA) ...); its entity name. WIDTHS has one entry for
all the points, or one for each."
  (destructuring-bind (last . pieces) chain
    (let* ((data (third (first pieces))) (closed (and (rest pieces) (%express-same-place-p last (first (first pieces)))))
           (corners (append (loop for (point bulge) in pieces collect (cons point bulge)) (unless closed (list (cons last 0d0))))))
      (flet ((text (string) (make-autolisp-string string)))
        (builtin-entmakex
         (append (list (cons 0 (text "LWPOLYLINE")) (cons 100 (text "AcDbEntity")))
                 (remove-if-not (lambda (pair) (member (car pair) '(6 8 48 60 62 67 370 410 420 440))) data)
                 (list (cons 100 (text "AcDbPolyline")) (cons 90 (length corners))
                       (cons 70 (logior (if closed 1 0) (if generate 128 0))) (cons 38 (third (car (first corners)))))
                 (loop with widths = (cond ((null (rest widths)) (loop repeat (length corners) collect (or (first widths) '(0d0 0d0))))
                                           ((= (length widths) (length corners)) widths)
                                           (t (loop repeat (length corners) collect '(0d0 0d0))))
                       for ((x y) . bulge) in corners
                       for (start end) in widths
                       collect (list 10 x y) collect (cons 40 start) collect (cons 41 end) collect (cons 42 bulge))
                 (list (cons 210 normal))))))))

(defun %express-taken-apart (ename)
  "Take the entity ENAME apart; the entity names of its parts, nil when it cannot be."
  (let ((parts (handler-case (builtin-vlax-invoke (builtin-vlax-ename->vla-object ename) (make-autolisp-string "Explode"))
                 (autolisp-runtime-error () nil))))
    (when parts
      (builtin-entdel ename)
      (mapcar #'builtin-vlax-vla-object->ename parts))))

;;; Text

(defun %express-turn-text (ename angle operator)
  "Turn the text ENAME by ANGLE: an MTEXT around its point, another around its middle."
  (let ((data (builtin-entget ename)))
    (unless (member (%express-kind data) '("TEXT" "MTEXT" "ATTRIB" "ATTDEF") :test #'string=)
      (signal-builtin-argument-error :invalid-entity-type operator "~A expects a text, got ~S." operator (%express-kind data)))
    (if (string= "MTEXT" (%express-kind data))
        (let ((turn (+ angle (or (%express-group 50 data) 0d0))))
          (builtin-entmod (append (remove-if (lambda (pair) (member (car pair) '(11 50))) data) (list (cons 50 turn)))))
        (destructuring-bind ((ax ay &rest az) b (cx cy &rest cz) &rest d) (%express-text-corners data 0d0)
          (declare (ignore az b cz d))
          (let ((x (/ (+ ax cx) 2)) (y (/ (+ ay cy) 2)) (c (cos angle)) (s (sin angle)))
            (builtin-entmod
             (mapcar (lambda (pair)
                       (case (car pair)
                         ((10 11) (destructuring-bind (px py &rest pz) (cdr pair)
                                    (if (and (eql 11 (car pair)) (zerop (or (%express-group 72 data) 0))
                                             (zerop (or (%express-group 73 data) (%express-group 74 data) 0)))
                                        pair
                                        (list* (car pair) (+ x (- (* c (- px x)) (* s (- py y)))) (+ y (* s (- px x)) (* c (- py y))) pz))))
                         (50 (cons 50 (mod (+ angle (cdr pair)) (* 2 pi))))
                         (t pair)))
                     data)))))
    ename))

;;; The scale of a viewport

(defun %express-viewport-scale (vport operator)
  "Units of paper for one of the model in the viewport VPORT, an entity name or a number, or in the current one; nil when there is none."
  (let ((data (cond ((typep vport 'autolisp-ename) (builtin-entget vport))
                    ((and (null vport) (eql 1 (builtin-getvar (make-autolisp-string "TILEMODE")))) nil)
                    (t (let ((number (if vport (require-int32 vport operator) (builtin-getvar (make-autolisp-string "CVPORT")))))
                         (and (< 1 number)
                              (loop for ename = (builtin-entnext) then (builtin-entnext ename) while ename
                                    for data = (builtin-entget ename)
                                    when (and (string= "VIEWPORT" (%express-kind data)) (eql number (%express-group 69 data))) return data)))))))
    (let ((height (%express-group 41 data)) (view (%express-group 45 data)))
      (and height view (plusp view) (/ height view)))))

(defun %express-autoload-name (text)
  "The name of the function in TEXT, \"(NAME ARGUMENT...)\" or without parentheses."
  (let ((text (string-trim "() " text))) (string-upcase (subseq text 0 (position #\Space text)))))

(defun %express-file-to-load (name operator)
  (let ((text (%express-text name operator)))
    (%express-find-with-types text '(".lsp"))))

(defun %express-duplicate-p (one other ignored fuz)
  "Whether the groups of ONE and OTHER are the same but for those IGNORED, their numbers within FUZ."
  (flet ((clean (data) (remove-if (lambda (pair) (or (not (consp pair)) (member (car pair) ignored))) data)))
    (autolisp-true-p (builtin-equal (clean one) (clean other) fuz))))

(defun %express-rounded-duplicate-p (one other ignored fuz)
  "As %EXPRESS-DUPLICATE-P, the numbers rounded to FUZ."
  (labels ((rounded (object)
             (cond ((consp object) (cons (rounded (car object)) (rounded (cdr object))))
                   ((and (floatp object) (plusp fuz)) (floor (+ (/ object fuz) 0.5d0)))
                   (t object))))
    (%express-duplicate-p (rounded one) (rounded other) ignored 0d0)))

(defun %express-turned-line (data)
  "The groups of the line DATA drawn the other way."
  (sublis (list (cons (assoc 10 data) (cons 10 (%express-group 11 data))) (cons (assoc 11 data) (cons 11 (%express-group 10 data))))
          data :test #'eq))

(defvar *express-dbmods* '() "What ACAD-PUSH-DBMOD kept.")

(defparameter +autocad-reaction-names+
  '((:deepclone "BEGINDEEPCLONE" "BEGINDEEPCLONEXLATION" "ABORTDEEPCLONE" "ENDDEEPCLONE")
    (:dwg "BEGINDWGOPEN" "ENDDWGOPEN" "DWGFILEOPENED" "DATABASECONSTRUCTED" "DATABASETOBEDESTROYED" "BEGINSAVE"
     "SAVECOMPLETE" "BEGINCLOSE")
    (:editor "UNKNOWNCOMMAND" "COMMANDWILLSTART" "COMMANDENDED" "COMMANDCANCELLED" "COMMANDFAILED" "LISPWILLSTART"
     "LISPENDED" "LISPCANCELLED" "BEGINCLOSE" "BEGINDXFIN" "ABORTDXFIN" "DXFINCOMPLETE" "BEGINDXFOUT" "ABORTDXFOUT"
     "DXFOUTCOMPLETE" "BEGINDWGOPEN" "ENDDWGOPEN" "DWGFILEOPENED" "DATABASECONSTRUCTED" "DATABASETOBEDESTROYED"
     "BEGINSAVE" "SAVECOMPLETE" "SYSVARWILLCHANGE" "SYSVARCHANGED")
    (:insert "BEGININSERT" "BEGININSERTM" "OTHERINSERT" "ABORTINSERT" "ENDINSERT")
    (:object "CANCELLED" "COPIED" "ERASED" "UNERASED" "GOODBYE" "OPENEDFORMODIFY" "MODIFIED" "SUBOBJMODIFIED"
     "MODIFYUNDONE" "MODIFIEDXDATA" "UNAPPENDED" "REAPPENDED" "OBJECTCLOSED"))
  "Those that AutoCAD 2022 gives in an order of its own; of the others the last of +REACTION-NAMES+ comes first.")

(defparameter +reaction-names+
  '((:acdb "OBJECTUNERASED" "OBJECTERASED" "OBJECTMODIFIED" "OBJECTOPENEDFORMODIFY" "OBJECTREAPPENDED"
     "OBJECTUNAPPENDED" "OBJECTAPPENDED")
    (:docmanager "DOCUMENTTOBEDEACTIVATED" "DOCUMENTTOBEACTIVATED" "DOCUMENTBECAMECURRENT" "DOCUMENTLOCKMODECHANGED"
     "DOCUMENTLOCKMODECHANGEVETOED" "DOCUMENTLOCKMODEWILLCHANGE" "DOCUMENTTOBEDESTROYED" "DOCUMENTCREATED")
    (:deepclone "BEGINDEEPCLONEXLATION" "ENDDEEPCLONE" "ABORTDEEPCLONE" "BEGINDEEPCLONE")
    (:dwg "SAVECOMPLETE" "BEGINSAVE" "DWGFILEOPENED" "ENDDWGOPEN" "BEGINDWGOPEN" "DATABASETOBEDESTROYED"
     "DATABASECONSTRUCTED" "BEGINCLOSE")
    (:dxf "DXFOUTCOMPLETE" "ABORTDXFOUT" "BEGINDXFOUT" "DXFINCOMPLETE" "ABORTDXFIN" "BEGINDXFIN")
    (:editor "SYSVARCHANGED" "SYSVARWILLCHANGE" "SAVECOMPLETE" "BEGINSAVE" "DWGFILEOPENED" "ENDDWGOPEN" "BEGINDWGOPEN"
     "LISPCANCELLED" "LISPENDED" "LISPWILLSTART" "COMMANDFAILED" "COMMANDCANCELLED" "COMMANDENDED"
     "COMMANDWILLSTART" "UNKNOWNCOMMAND" "DATABASETOBEDESTROYED" "DXFOUTCOMPLETE" "ABORTDXFOUT" "BEGINDXFOUT"
     "DXFINCOMPLETE" "ABORTDXFIN" "BEGINDXFIN" "BEGINCLOSE")
    (:insert "ABORTINSERT" "ENDINSERT" "OTHERINSERT" "BEGININSERTM" "BEGININSERT")
    (:linker "RXAPPUNLOADED" "RXAPPLOADED")
    (:lisp "LISPCANCELLED" "LISPENDED" "LISPWILLSTART")
    (:miscellaneous "LAYOUTSWITCHED" "PICKFIRSTMODIFIED")
    (:mouse "BEGINRIGHTCLICK" "BEGINDOUBLECLICK")
    (:sysvar "SYSVARCHANGED" "SYSVARWILLCHANGE")
    (:undo "UNDOSUBCOMMANDNUMBER" "UNDOSUBCOMMANDBACK" "UNDOSUBCOMMANDMARK" "UNDOSUBCOMMANDEND" "UNDOSUBCOMMANDBEGIN"
     "UNDOSUBCOMMANDCONTROL" "UNDOSUBCOMMANDAUTO")
    (:wblock "BEGINWBLOCKOBJECTS" "ENDWBLOCK" "ABORTWBLOCK" "OTHERWBLOCK" "BEGINWBLOCK" "BEGINWBLOCKID" "BEGINWBLOCKPT"
     "WBLOCKNOTICE")
    (:window "MAINFRAMEMOVEDORRESIZED" "DOCFRAMEMOVEDORRESIZED")
    (:xref "XREFSUBCOMMANDUNLOADITEM" "XREFSUBCOMMANDRELOADITEM" "XREFSUBCOMMANDPATHITEM" "XREFSUBCOMMANDDETACHITEM"
     "XREFSUBCOMMANDOVERLAYITEM" "XREFSUBCOMMANDATTACHITEM" "XREFSUBCOMMANDBINDITEM" "ENDRESTORE" "ABORTRESTORE"
     "BEGINRESTORE" "COMANDEERED" "REDIRECTED" "ENDATTACH" "ABORTATTACH" "OTHERATTACH" "BEGINATTACH")
    (:toolbar "TOOLBARBITMAPSIZECHANGED" "TOOLBARBITMAPSIZEWILLCHANGE")
    (:command "COMMANDFAILED" "COMMANDCANCELLED" "COMMANDENDED" "COMMANDWILLSTART" "UNKNOWNCOMMAND")
    (:object "SUBOBJMODIFIED" "COPIED" "OBJECTCLOSED" "REAPPENDED" "UNAPPENDED" "MODIFIEDXDATA" "MODIFYUNDONE" "MODIFIED"
     "OPENEDFORMODIFY" "GOODBYE" "UNERASED" "ERASED" "CANCELLED"))
  "(REACTOR EVENT...) in the order of BricsCAD V26.")

(defun %reaction-names-of (kind)
  "The names, without VLR-, of the reactions of KIND, in the order of the dialect's product."
  (let ((names (rest (assoc kind +reaction-names+))))
    (if (%bricscad-product-p)
        names
        (or (rest (assoc kind +autocad-reaction-names+)) (reverse names)))))

(%define-express-functions
 (("ACET-ERROR-INIT") (&optional settings)
  ;; ((NAME VALUE ...) UNDO EXPRESSION); UNDO only for the outermost
  (destructuring-bind (&optional variables undo expression &rest more) (require-proper-list settings operator)
    (declare (ignore more))
    (let* ((stack (%express-error-stack)) (saved '()) (handler (%express-error-handler))
           (undo (and undo (notany #'third stack) (if (eql 1 undo) 1 0)))
           (old (and (autolisp-symbol-value-bound-p handler) (autolisp-symbol-value handler))))
      (when undo (%express-command "_.UNDO" "_Begin"))
      (loop for (name . value) in (%express-names-and-values variables operator)
            do (push (cons name (builtin-getvar name)) saved) (builtin-setvar name value))
      (clautolisp.autolisp-runtime:set-autolisp-symbol-value (%express-errors) (cons (list old saved undo expression) stack))
      (clautolisp.autolisp-runtime:set-autolisp-symbol-value
       handler
       (clautolisp.autolisp-runtime:make-autolisp-subr
        "*ERROR*"
        (lambda (&rest arguments)
          ;; the program is over: also what the calls around this one changed
          (loop while (%express-error-stack) do (%express-leave-error t))
          (when (typep (first arguments) 'autolisp-string)
            (builtin-princ (make-autolisp-string (format nil "~%Error: ~A" (autolisp-string-value (first arguments))))))
          (%express-void))))
      (%express-nothing))))
 (("ACET-ERROR-RESTORE") () (when (%express-error-stack) (%express-leave-error nil)) (%express-void))
 (("ACET-SAFE-COMMAND") (start end tokens)
  ;; START: a new command, and with END it does not stay open; without START: more for the one that is open
  (let ((tokens (require-proper-list tokens operator)))
    (when start (%express-cancel))
    (when (or start (%express-command-active-p)) (apply #'builtin-command-function tokens))
    (when (and start end) (%express-cancel))
    (autolisp-true)))
 (("ACET-CMD-EXIT") () (%express-cancel) (%express-nothing))
 (("ACET-INIT-FAS-LIB") (&rest flags) (declare (ignore flags)) (if (%bricscad-product-p) (%express-void) (autolisp-true)))
 (("ACET-LOAD-EXPRESSTOOLS") () (autolisp-true))
 (("ACET-LAYERP-MODE") (&optional (mode nil mode-p))
  (let ((name (make-autolisp-string "LAYERPMODE")))
    (when mode-p (builtin-setvar name (if mode 1 0)))
    (%express-truth (eql 1 (builtin-getvar name)))))
 (("ACET-LAYERP-MARK") (&optional mark) (%express-truth mark))
 (("ACET-ARXLOAD-OR-BUST") (name) (builtin-arxload name))
 (("ACET-AUTOLOAD") (definition)
  ;; (FILE "(NAME ARGUMENT...)" ...): nothing without the file
  (destructuring-bind (file &rest functions) (require-proper-list definition operator)
    (let ((found (%express-file-to-load file operator)))
      (when found
        (dolist (text functions)
          (let ((text (%express-text text operator)))
            (when (and (string/= "(" (string-left-trim " " text) :end2 (min 1 (length (string-left-trim " " text))))
                       (%express-autocad-does-p operator "a function without parentheses" "is an error" "defines it"))
              (signal-builtin-argument-error :invalid-string-argument operator "~A expects \"(NAME ARGUMENT...)\", got ~S." operator text))
            (%define-autoload (autolisp-string-value found) (%express-autoload-name text)))))
      (%express-nothing))))
 (("ACET-AUTOLOAD2") (definition)
  (when (and (some (lambda (object) (typep object 'autolisp-string)) (rest (require-proper-list definition operator)))
             (%express-autocad-does-p operator "a function as a string" "is an error" "loads the file"))
    (signal-builtin-argument-error :invalid-list-argument operator "~A expects lists after the file, got ~S." operator (rest definition)))
  (let ((found (%express-file-to-load (first definition) operator)))
    (when found (builtin-load found))
    (%express-nothing)))
 (("ACET-AUTOLOADARX") (definition)
  (destructuring-bind (file &optional function command &rest more) (require-proper-list definition operator)
    (declare (ignore function more))
    (let ((found (%express-find (%express-text file operator))))
      (when found
        (builtin-arxload found)
        (when (typep command 'autolisp-string) (builtin-eval (builtin-read command))))
      (%express-void))))
 (("ACET-PREF-SUPPORTPATH-LIST") ()
  (mapcar (lambda (path) (make-autolisp-string (if (pathnamep path) (uiop:native-namestring path) path)))
          (remove nil (cons (autolisp-current-directory) (autolisp-support-paths)))))
 (("ACET-SHX-LOADED") (name)
  ;; a style of the drawing has it
  (flet ((bare (text) (let ((text (string-downcase (subseq text (%express-cut text))))) (subseq text 0 (search ".shx" text :from-end t)))))
    (let ((name (bare (%express-text name operator))))
      (%express-truth (some (lambda (record)
                              (let ((font (%express-group 3 record))) (and font (string= name (bare (autolisp-string-value font))))))
                            (%express-records (make-autolisp-string "STYLE")))))))
 (("ACET-SHX-RELOAD") (name) (%express-truth (%express-find-with-types (%express-text name operator) '(".shx"))))
 (("ACET-MS-TO-PS") (value &optional vport)
  (let ((scale (%express-viewport-scale vport operator))) (and scale (* scale (%express-real value operator)))))
 (("ACET-PS-TO-MS") (value &optional vport)
  (let ((scale (%express-viewport-scale vport operator))) (and scale (/ (%express-real value operator) scale))))
 (("ACET-ROTATE-TEXT") (ename angle) (%express-turn-text (require-ename ename operator) (%express-real angle operator) operator))
 (("ACET-EXPLODE") (object)
  (let ((parts (loop for ename in (if (typep object 'autolisp-ename) (list object) (%express-members object operator))
                     append (%express-taken-apart ename))))
    (if (and (null parts) (%express-autocad-does-p operator "what has no parts" "nil" "an empty set"))
        nil
        (%express-set parts))))
 (("ACET-GEOM-IMAGE-BOUNDS") (ename)
  (let ((data (builtin-entget (require-ename ename operator))))
    (when (string= "IMAGE" (%express-kind data))
      (destructuring-bind (wide tall &rest more) (%express-group 13 data)
        (declare (ignore more))
        (let* ((corner (%express-group 10 data)) (u (%express-times (%express-group 11 data) wide)) (v (%express-times (%express-group 12 data) tall))
               (right (%express-plus corner u)))
          (list corner right (%express-plus right v) (%express-plus corner v) corner))))))
 (("ACET-PLINE-SEGMENT-LIST") (data)
  ;; BricsCAD cuts the arcs in short lines, by a rule that is not known; here they stay, with their bulge
  (let ((data (require-proper-list data operator)))
    (multiple-value-bind (points bulges closed) (%express-vertices data)
      (let ((widths (if (string= "LWPOLYLINE" (%express-kind data)) (%express-widths data) (mapcar (constantly (list 0d0 0d0)) points))))
        (when closed
          (setf points (append points (list (first points))) bulges (append bulges (list 0d0)) widths (append widths (list (first widths)))))
        (list points (mapcar #'first widths) (mapcar #'second widths) bulges)))))
 (("ACET-PLINE-SEGMENT-LIST-APPLY") (object segments)
  (let ((data (%express-data object operator)))
    (destructuring-bind (points starts ends bulges &rest more) (require-proper-list segments operator)
      (declare (ignore more))
      (when (string= "LWPOLYLINE" (%express-kind data))
        (let ((count (if (and (logtest 1 (%express-group 70 data)) (rest points)
                              (%express-equal-p (first points) (first (last points))))
                         (1- (length points))
                         (length points)))
              (head (subseq data 0 (position 10 data :key #'car))))
          (%express-truth
           (builtin-entmod
            (append (mapcar (lambda (pair) (if (eql 90 (car pair)) (cons 90 count) pair)) (remove 43 head :key #'car))
                    (loop repeat count for (x y) in points for start in starts for end in ends for bulge in bulges
                          collect (list 10 x y) collect (cons 40 start) collect (cons 41 end) collect (cons 42 bulge))
                    (remove-if-not (lambda (pair) (eql 210 (car pair))) data)))))))))
 (("ACET-PLINES-EXPLODE") (set)
  ;; (SET ((LTYPEGEN ENAMES WIDTHS NORMAL START nil nil) ...)), the last part of each first; on AutoCAD the last polyline
  ;; first, its parts in order, and all its widths unless they are the same
  (let ((entries '()) (all '())
        (autocad-p (and set (%express-autocad-does-p operator "a set" "gives the last polyline first, its parts in order"
                                                     "gives the first polyline first, its last part first"))))
    (dolist (ename (%express-members set operator))
      (let* ((data (builtin-entget ename)) (kind (%express-kind data)))
        (when (member kind '("LWPOLYLINE" "POLYLINE") :test #'string=)
          (let* ((start (first (%express-vertices data)))
                 (widths (if (string= kind "LWPOLYLINE") (%express-widths data) (list (list 0d0 0d0))))
                 (parts (%express-taken-apart ename)))
            (unless autocad-p (setf parts (reverse parts)))
            (when parts
              (setf all (append all parts))
              (push (list (make-autolisp-string (if (logtest 128 (or (%express-group 70 data) 0)) "_on" "_off"))
                          parts
                          ;; the widths that follow each other are said once
                          (if (and autocad-p (notevery (lambda (width) (equal width (first widths))) widths))
                              widths
                              (loop for (width next) on widths unless (equal width next) collect width))
                          (%express-normal data) start nil nil)
                    entries))))))
    (list (and (plusp (builtin-sslength set)) (%express-set all)) (if autocad-p entries (nreverse entries)))))
 (("ACET-PLINES-REBUILD") (entries)
  ;; without the widths on V25, V26 and V27
  (%express-set-or-nil
   (loop with autocad-p = (and entries (%express-autocad-does-p operator "polylines" "gives them their widths" "loses them"))
         for (generation enames widths normal start) in (require-proper-list entries operator)
         for pieces = (loop for ename in (if autocad-p enames (reverse enames)) for data = (builtin-entget ename)
                            for piece = (and data (multiple-value-list (%express-segment-ends data)))
                            when (first piece) collect (append piece (list data)))
         append (prog1 (loop for chain in (%express-chains pieces start)
                             for new = (%express-chain-polyline chain normal (string-equal "_on" (autolisp-string-value generation))
                                                                (and autocad-p widths))
                             when new collect new)
                  (dolist (piece pieces) (builtin-entdel (%express-group -1 (fourth piece))))))))
 (("ACET-SS-REMOVE-DUPS") (set fuz ignored)
  ;; what is there again further on goes out of SET; a line drawn the other way is another, and one of another layer or
  ;; colour, unless IGNORED has the group
  ;; AutoCAD goes from the first on, and compares the numbers rounded to FUZ
  (let ((kept '()) (removed '()) (fuz (%express-real fuz operator))
        (ignored (append '(-1 5 330 360 102) (require-proper-list ignored operator))))
    (dolist (ename (let ((members (%express-members set operator)))
                     (if (and (rest members)
                              (%express-autocad-does-p operator "a set" "keeps the first of the same, and a line drawn the other way is the same"
                                                       "keeps the last of the same, and a line drawn the other way is another"))
                         members
                         (reverse members))))
      (let ((data (builtin-entget ename)))
        (if (if (%bricscad-product-p)
                (some (lambda (other) (%express-duplicate-p data other ignored fuz)) kept)
                (let ((ignored (set-difference ignored '(10 11))))
                  (flet ((same-p (data) (some (lambda (other) (%express-rounded-duplicate-p data other ignored fuz)) kept)))
                    (or (same-p data) (and (string= "LINE" (%express-kind data)) (same-p (%express-turned-line data))))))) (push ename removed) (push data kept))))
    (cond ((%bricscad-product-p) (dolist (ename removed) (builtin-ssdel ename set)))
          ;; AutoCAD leaves SET as it is
          (set (setf set (%express-set (mapcar (lambda (data) (%express-group -1 data)) (reverse kept))))))
    (list set (%express-set-or-nil removed))))
 (("ACET-SS-CLEAR-PREV") () (host-forget-previous-selection (current-evaluation-host)) nil)
 (("ACAD-PUSH-DBMOD") ()
  (setf *express-dbmods* (list* (builtin-getvar (make-autolisp-string "DBMOD")) *express-dbmods*))
  (autolisp-true))
 (("ACAD-POP-DBMOD") ()
  (cond (*express-dbmods* (host-set-dbmod (current-evaluation-host) (pop *express-dbmods*)) (autolisp-true))
        ((%express-autocad-does-p operator "nothing pushed" "nil" "T") nil)
        (t (autolisp-true))))
 (("VLR-REACTION-NAMES") (type)
  ;; a reactor does as well as its type
  (let ((kind (if (typep type 'reactor) (reactor-kind type) (%reactor-kind-of-type type))))
    (unless (assoc kind +reaction-names+)
      (signal-builtin-argument-error :invalid-reactor-type operator "~A expects the type of a reactor, got ~S." operator type))
    (when (cddr (assoc kind +reaction-names+))
      (%express-autocad-does-p operator (lambda () (%reactor-type-symbol-name kind)) "the names in another order" "this one"))
    (mapcar (lambda (name) (intern-autolisp-symbol (concatenate 'string ":VLR-" name))) (%reaction-names-of kind))))
 ;; the meter at the foot of the window: only what it answers
 (("ACET-UI-PROGRESS-INIT") (message limit) (%express-text message operator) (require-number limit operator) (autolisp-true))
 (("ACET-UI-PROGRESS-SAFE") (value) (if (typep value 'autolisp-string) (autolisp-true) (require-number value operator)))
 (("ACET-UI-PROGRESS-DONE") () nil))
