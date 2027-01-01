(in-package #:clautolisp.autolisp-builtins-core)

;;;; The methods of the ActiveX Utility object (activex-emulation-2, slice 3), over the
;;;; functions AutoLISP has: POLAR, ANGLE, ANGTOF, ANGTOS, DISTOF, RTOS, TRANS, INITGET and
;;;; the GET... prompts. What each product answers was measured 2026-12-23 in GUI AutoCAD
;;;; 2022, BricsCAD V25.2 and V27.1 (probes/sunset/probe-activex-step2c.lsp); the prompts,
;;;; which wait for the user, were not.

(defun %utility-error (control &rest arguments)
  (apply #'clautolisp.autolisp-runtime:signal-autolisp-runtime-error :automation-error
         (concatenate 'string "Automation Error. " control) arguments))

(defun %utility-point (value method)
  "The list of doubles of the point VALUE: an array, its VARIANT, or a list."
  (let ((point (if (consp value)
                   value
                   (funcall clautolisp.autolisp-runtime:*com-point-unwrap-hook* value))))
    (unless (and (consp point) (every #'realp point) (<= 2 (length point) 3))
      (%utility-error "~A expects a point, got ~S." method value))
    (list (float (first point) 1d0) (float (second point) 1d0)
          (float (or (third point) 0) 1d0))))

(defun %utility-real (value method)
  (if (realp value)
      (float value 1d0)
      (%utility-error "~A expects a number, got ~S." method value)))

(defun %utility-string (value method)
  (cond ((typep value 'autolisp-string) value)
        ((realp value) (make-autolisp-string (princ-to-string value)))
        (t (%utility-error "~A expects a string, got ~S." method value))))

(defun %utility-point-variant (point)
  (%safearray-variant (%doubles->safearray point)))

(defun %utility-unit (unit low high method)
  "UNIT when it is from LOW to HIGH. Beyond, AutoCAD signals an error; BricsCAD takes the last mode."
  (cond ((and (integerp unit) (<= low unit high)) unit)
        ((and (integerp unit) (%bricscad-product-p)) high)
        (t (%utility-error "~A: invalid argument, the unit ~S." method unit))))

(defun %utility-default-unit (unit)
  "The mode of the AutoLISP function: nil, that of the drawing, for -1."
  (if (eql unit -1) nil unit))

(defun %utility-precision (precision method)
  "The decimals PRECISION, NIL for -1: those of the drawing (probe-odd-method-arguments-5.lsp, 2027-01-01)."
  (cond ((eql precision -1) nil)
        ((integerp precision) precision)
        (t (%utility-error "~A: invalid argument, the precision ~S." method precision))))

(defun %utility-angle-to-real (args)
  (destructuring-bind (string unit) args
    (let ((string (%utility-string string "AngleToReal")))
      (or (builtin-angtof string (%utility-default-unit (%utility-unit unit -1 4 "AngleToReal")))
          (%utility-error "AngleToReal: ~S is no angle." (autolisp-string-value string))))))

(defun %utility-distance-to-real (args)
  (destructuring-bind (string unit) args
    (let ((string (%utility-string string "DistanceToReal")))
      (or (builtin-distof string (%utility-default-unit
                                  (%utility-unit unit -1 5 "DistanceToReal")))
          (%utility-error "DistanceToReal: ~S is no distance." (autolisp-string-value string))))))

(defun %utility-translate (args)
  "TranslateCoordinates(Point, From, To, Displacement [, OCSNormal])."
  (destructuring-bind (point from to displacement &optional normal) args
    ;; probe-odd-method-arguments-5.lsp, 2027-01-01
    (unless (or (integerp displacement) (typep displacement 'autolisp-symbol))
      (%utility-error "TranslateCoordinates: invalid argument, the displacement ~S." displacement))
    (when (and (eql from 1) (eql to 1))
      (clautolisp.autolisp-runtime:report-vendor-crash "TranslateCoordinates" "the UCS (1) twice" :bricscad "BricsCAD V25 ends"))
    (flet ((space (number)
             (cond ((member number '(0 1 2 3)) number)
                   ((not (eql number 4))
                    (%utility-error "TranslateCoordinates: no coordinate system ~S." number))
                   (normal (%utility-point normal "TranslateCoordinates"))
                   (t (%utility-error "TranslateCoordinates needs the normal of the OCS.")))))
      (%utility-point-variant
       (or (builtin-trans (%utility-point point "TranslateCoordinates") (space from) (space to)
                          (or (eql displacement -1)
                              (and (typep displacement 'autolisp-symbol)
                                   (string= ":VLAX-TRUE" (autolisp-symbol-name displacement)))))
           (%utility-error "TranslateCoordinates: there is no such coordinate system here: ~S." from))))))

(defun %utility-url-p (string)
  (let ((text (string-downcase (autolisp-string-value (%utility-string string "IsURL")))))
    (some (lambda (scheme) (eql 0 (search scheme text))) '("http://" "https://" "ftp://" "file://"))))

(defun %utility-typed-array (args)
  "CreateTypedArray(VarArr, Type, Value...): the array for the quoted symbol VarArr."
  (destructuring-bind (type &rest values) args
    (list (builtin-vlax-safearray-fill
           (builtin-vlax-make-safearray type (cons 0 (1- (length values))))
           values))))

(defun %utility-prompt (function method args &key base)
  "The answer of FUNCTION, a GET... of AutoLISP, to the arguments ARGS of METHOD; an error
when the user gives none. With BASE the first argument is a point, or none."
  (let* ((args (mapcar (lambda (argument) (if (eq argument (autolisp-true)) nil argument)) args))
         (point (and base (first args) (not (typep (first args) 'autolisp-string))
                     (%utility-point (first args) method)))
         (prompt (find-if (lambda (argument) (typep argument 'autolisp-string)) args)))
    (or (apply function (append (and point (list point)) (and prompt (list prompt))))
        (%utility-error "~A: the user gave no input." method))))

(defun %utility-get-entity (args)
  "GetEntity(Object, PickedPoint [, Prompt]): the values of the two quoted symbols."
  (let ((pick (%utility-prompt #'builtin-entsel "GetEntity" args)))
    (list (host-vlax-ename->vla-object (current-evaluation-host) (first pick))
          (%utility-point-variant (second pick)))))

(defun %utility-boolean (value)
  (intern-autolisp-symbol (if value ":VLAX-TRUE" ":VLAX-FALSE")))

(defparameter *utility-methods*
  (flet ((getter (name function &rest options)
           (cons name (lambda (args) (apply #'%utility-prompt function name args options)))))
    (list
     (cons "PolarPoint"
           (lambda (args)
             (destructuring-bind (point angle distance) args
               (%utility-point-variant
                (builtin-polar (%utility-point point "PolarPoint")
                               (%utility-real angle "PolarPoint")
                               (%utility-real distance "PolarPoint"))))))
     (cons "AngleFromXAxis"
           (lambda (args)
             (destructuring-bind (start end) args
               (builtin-angle (%utility-point start "AngleFromXAxis")
                              (%utility-point end "AngleFromXAxis")))))
     (cons "AngleToReal" '%utility-angle-to-real)
     (cons "AngleToString"
           (lambda (args)
             (destructuring-bind (angle unit precision) args
               (builtin-angtos (%utility-real angle "AngleToString")
                               (%utility-default-unit (%utility-unit unit -1 4 "AngleToString"))
                               (%utility-precision precision "AngleToString")))))
     (cons "DistanceToReal" '%utility-distance-to-real)
     (cons "RealToString"
           (lambda (args)
             (destructuring-bind (value unit precision) args
               (builtin-rtos (%utility-real value "RealToString")
                             (%utility-default-unit (%utility-unit unit -1 5 "RealToString"))
                             (%utility-precision precision "RealToString") t))))
     (cons "TranslateCoordinates" '%utility-translate)
     (cons "IsURL" (lambda (args) (%utility-boolean (%utility-url-p (first args)))))
     (cons "CreateTypedArray" '%utility-typed-array)
     (cons "GetObjectIdString"
           (lambda (args)
             (destructuring-bind (object hexadecimal) args
               (let ((id (host-vlax-get-property (current-evaluation-host) object "ObjectID")))
                 (make-autolisp-string
                  (format nil (if (or (eql hexadecimal -1)
                                      (and (typep hexadecimal 'autolisp-symbol)
                                           (string= ":VLAX-TRUE" (autolisp-symbol-name hexadecimal))))
                                  "~X" "~D")
                          id))))))
     (cons "Prompt" (lambda (args)
                      (host-prompt (current-evaluation-host) (%utility-string (first args) "Prompt"))
                      nil))
     (cons "InitializeUserInput" (lambda (args) (apply #'builtin-initget args) nil))
     (cons "GetPoint" (lambda (args)
                        (%utility-point-variant
                         (%utility-point (%utility-prompt #'builtin-getpoint "GetPoint" args :base t)
                                         "GetPoint"))))
     (cons "GetCorner" (lambda (args)
                         (%utility-point-variant
                          (%utility-point (%utility-prompt #'builtin-getcorner "GetCorner" args :base t)
                                          "GetCorner"))))
     (getter "GetDistance" #'builtin-getdist :base t)
     (getter "GetAngle" #'builtin-getangle :base t)
     (getter "GetOrientation" #'builtin-getorient :base t)
     (getter "GetInteger" #'builtin-getint)
     (getter "GetReal" #'builtin-getreal)
     (getter "GetKeyword" #'builtin-getkword)
     (cons "GetString"
           (lambda (args)
             ;; GetString(HasSpaces [, Prompt]); a flag that is false is 0 or :vlax-false
             (let ((spaces (not (member (first args) (list nil 0 (%utility-boolean nil))))))
               (or (apply #'builtin-getstring (and spaces (autolisp-true)) (rest args))
                   (make-autolisp-string "")))))
     (cons "GetEntity" '%utility-get-entity)
     ;; a command of ObjectARX leaves something there
     (cons "GetInput" (lambda (args) (declare (ignore args)) (make-autolisp-string "")))
     ;; no file was fetched; the variable, then the value
     (cons "IsRemoteFile" (lambda (args)
                            (%utility-string (first args) "IsRemoteFile")
                            (list (make-autolisp-string "") (%utility-boolean nil))))
     (cons "SendModelessOperationStart" (lambda (args) (declare (ignore args)) nil))
     (cons "SendModelessOperationEnded" (lambda (args) (declare (ignore args)) nil))))
  "Method name -> function (ARGS). GetSubEntity, GetRemoteFile, PutRemoteFile and
LaunchBrowserDialog are not there: they are errors.")

(defun utility-method (name)
  "The function (ARGS) of the method NAME of Utility, or NIL."
  (cdr (assoc name *utility-methods* :test #'string-equal)))
