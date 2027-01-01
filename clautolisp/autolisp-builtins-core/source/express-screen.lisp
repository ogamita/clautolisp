;;;; express-screen.lisp -- functions that draw for a moment, blink or show progress: nothing is shown here, but their
;;;; arguments are checked and their answers are those of the products.
;;;;
;;;; Measured by probes/sunset/probe-unmeasured-functions-2.lsp and -3.lsp on AutoCAD 2022 and BricsCAD V25, 2027-01-01.

(in-package #:clautolisp.autolisp-builtins-core)

(defun %screen-point (object operator)
  "OBJECT, a point or nil."
  (when object (%require-point object operator))
  object)

(defvar *progress-limit* nil "The limit that ACET-UI-PROGRESS-INIT was given, until ACET-UI-PROGRESS-DONE.")
(defvar *progress-place* 0 "Where the meter of BricsCAD stands.")

(defun %bricscad-progress (value)
  "Put the meter at VALUE, or on by it when it is less than 0, up to the limit; where it stands then, NIL when there is none."
  (when *progress-limit*
    (setf *progress-place* (min (truncate *progress-limit*)
                                (if (minusp value) (- *progress-place* (truncate value)) (truncate value))))))

(%define-express-functions
 (("ACET-ACAD-REFRESH") () nil)
 (("ACET-CLEAR-TEMP-GRAPHICS") () nil)
 (("ACET-TEMP-SEGMENT") (from to end highlight)
  (let ((points (mapcar (lambda (point) (%screen-point point operator)) (list from to end))))
    (require-int32 highlight operator)
    (when (and (some #'identity points) (%express-autocad-does-p operator "three points" "their list" "nil"))
      points)))
 (("ACET-BLINK-AND-SHOW-OBJECT") (settings)
  ;; (ENAME COLOR)
  (cond ((consp settings) (require-ename (first settings) operator) nil)
        ((and (null settings) (not (%express-autocad-does-p operator "nil" "an error" "nil"))) nil)
        (t (require-proper-list (or settings 0) operator))))
 (("ACET-FILENAME-ASSOCIATED-APP") (name)
  ;; no program is known for a file here; BricsCAD on Windows gives its editor of texts
  (unless (and (null name) (not (%express-autocad-does-p operator "nil" "an error" "the program for texts")))
    (%express-text name operator))
  nil)
 (("GRCLEAR") () nil)
 (("GRARC") (center radius start end color &optional highlight)
  (declare (ignore highlight))
  (%require-point center operator)
  (dolist (number (list radius start end)) (require-number number operator))
  (require-int32 color operator)
  nil)
 (("GRFILL") (points color)
  (let ((points (require-proper-list points operator)))
    (when (< (length points) 3)
      (signal-builtin-argument-error :invalid-proper-list-argument operator "~A expects three points or more, got ~D." operator (length points)))
    (when (and (integerp color) (not (<= -1 color 256)))
      (clautolisp.autolisp-runtime:report-vendor-crash operator (format nil "the color ~D" color) :bricscad "BricsCAD ends" :signal-p nil))
    (mapc (lambda (point) (%require-point point operator)) points)
    (require-int32 color operator)
    nil))
 (("VL-ARX-IMPORT") (&optional (name nil name-p))
  (when (and name-p (not (typep name 'autolisp-symbol))
             (%express-autocad-does-p operator "what is no symbol" "an error" "nil"))
    (signal-builtin-argument-error :invalid-symbol-argument operator "~A expects the name of a function, got ~S." operator name))
  nil)
 ;; the meter at the foot of the window
 (("ACET-UI-PROGRESS-INIT") (message limit)
  (%express-text message operator)
  (require-number limit operator)
  ;; AutoCAD keeps the first limit until the meter is done with, BricsCAD takes the last one
  (when (or (null *progress-limit*) (%bricscad-product-p))
    (setf *progress-limit* limit *progress-place* 0))
  (autolisp-true))
 (("ACET-UI-PROGRESS-SAFE") (value)
  (cond ((%bricscad-product-p) (if (typep value 'autolisp-string) (autolisp-true) (%bricscad-progress (require-number value operator))))
        (t (require-number value operator)
           (if (and *progress-limit* (plusp *progress-limit*) (<= value *progress-limit*))
               ;; of 32767
               (values (round (* 32767 (rational value)) (rational *progress-limit*)))
               (builtin-princ (make-autolisp-string (format nil "~%acet-ui-progress was not initialized properly.")))))))
 (("ACET-UI-PROGRESS") (&optional (value nil value-p) limit)
  (cond ((not value-p) nil)
        ((typep value 'autolisp-string)
         (when limit (setf *progress-limit* (require-number limit operator) *progress-place* 0))
         (autolisp-true))
        ((%bricscad-product-p) (%bricscad-progress (require-number value operator)))
        (t (require-number value operator) (if *progress-limit* value (autolisp-true)))))
 (("ACET-UI-PROGRESS-DONE") () (setf *progress-limit* nil) nil))

(defvar *spinner-place* 0 "The sign that ACET-SPINNER writes next.")

(%define-express-functions
 (("ACET-SPINNER") ()
  (if (%bricscad-product-p)
      nil
      (let ((sign (char "\\|/-" *spinner-place*)))
        (setf *spinner-place* (mod (1+ *spinner-place*) 4))
        (builtin-princ (make-autolisp-string (format nil "~C~C" (code-char 8) sign)))))))
