(in-package #:clautolisp.autolisp-builtins-core)

;;;; The Express Tools of AutoCAD: the functions that only compute and do not give there what they give on BricsCAD.
;;;; Measured on AutoCAD 2022, BricsCAD V27 and V25, 2026-12-25: probes/sunset/probe-express-pure.lsp, -2.lsp and
;;;; probe-express-measured.lsp. The BricsCAD dialects have the functions of express-tools.lisp, the others these.

(defun %express-outcome (function arguments)
  "What FUNCTION gives, and whether it is an error."
  (handler-case (values (apply function arguments) nil)
    (error () (values nil t))))

(defun %express-same-p (a b)
  (cond ((and (numberp a) (numberp b))
         (and (eq (integerp a) (integerp b))
              (or (= a b) (<= (abs (- a b)) (* 1d-9 (max 1 (abs a) (abs b)))))))
        ((and (consp a) (consp b)) (and (%express-same-p (car a) (car b)) (%express-same-p (cdr a) (cdr b))))
        ((and (typep a 'autolisp-string) (typep b 'autolisp-string))
         (string= (autolisp-string-value a) (autolisp-string-value b)))
        ((and (typep a 'autolisp-pickset) (typep b 'autolisp-pickset))
         (%express-same-p (mapcar #'autolisp-ename-value (%express-members a "SSNAME"))
                          (mapcar #'autolisp-ename-value (%express-members b "SSNAME"))))
        ((and (stringp a) (stringp b)) (string= a b))
        (t (eql a b))))

(defun %express-said (value error-p)
  (if error-p
      "is an error"
      (let ((text (autolisp-value->string value nil)))
        (format nil "gives ~A" (if (< 60 (length text)) (concatenate 'string (subseq text 0 57) "...") text)))))

(defun %express-by-product (operator arguments autocad bricscad)
  "What the function AUTOCAD or BRICSCAD gives for ARGUMENTS, by the dialect; the two are compared for the warning."
  (let ((own (if (%bricscad-product-p) bricscad autocad)))
    (multiple-value-bind (a a-error-p) (%express-outcome autocad arguments)
      (multiple-value-bind (b b-error-p) (%express-outcome bricscad arguments)
        (unless (and (eq a-error-p b-error-p) (%express-same-p a b))
          (%divergence "express-function" operator
                       (lambda () (format nil "~{~A~^ ~}" (mapcar (lambda (argument) (autolisp-value->string argument nil)) arguments)))
                       (%express-said a a-error-p) (%express-said b b-error-p)))
        (cond ((if (eq own autocad) a-error-p b-error-p) (apply own arguments)) ; its own error, for whoever handles it
              ((eq own autocad) a)
              (t b))))))

(defmacro %define-express-autocad-functions (&rest definitions)
  "((NAMES LAMBDA-LIST BODY...) ...): what AutoCAD's functions NAMES do; the operators choose by the dialect."
  `(progn
     ,@(loop for (names lambda-list . body) in definitions
             append (loop for name in names
                          for autocad = (intern (concatenate 'string "AUTOCAD-" name))
                          for chooser = (intern (concatenate 'string "EXPRESS-" name))
                          collect `(defun ,autocad ,lambda-list
                                     (let ((operator ,name)) (declare (ignorable operator)) ,@body))
                          collect `(defun ,chooser ,lambda-list
                                     (%express-by-product ,name (list ,@(remove '&optional lambda-list))
                                                          ',autocad ',(intern (concatenate 'string "BUILTIN-" name))))
                          collect `(%register-express-function ,name ',chooser)))))

;;; Points as they are given: with two coordinates or three

(defun %express-given-point (object operator)
  (let ((point (require-proper-list object operator)))
    (unless (and (<= 2 (length point) 3) (every #'numberp point))
      (signal-builtin-argument-error :invalid-point operator "~A expects a point, got ~S." operator object))
    point))

(defun %express-spatial (object operator)
  (let ((point (%express-given-point object operator)))
    (unless (third point)
      (signal-builtin-argument-error :invalid-point operator "~A expects three coordinates, got ~S." operator object))
    point))

(defun %express-turn-from (center from to)
  "The angle from the direction of FROM to that of TO, counterclockwise, seen from above."
  (let ((turn (* 2 pi)) (angle (- (builtin-angle center to) (builtin-angle center from))))
    (cond ((<= turn angle) (- angle turn)) ((minusp angle) (+ angle turn)) (t angle))))

(defun %express-flat-center (p1 p2 p3)
  "Where the lines in the middle of P1 P2 and of P2 P3, square to them, meet; nil when they do not."
  (flet ((middle (a b) (mapcar (lambda (x y) (/ (+ x y) 2d0)) a b)))
    (let ((a (middle p1 p2)) (b (middle p2 p3)) (turn (- (builtin-angle p2 p3) (builtin-angle p1 p2))))
      (when (< 1d-9 (abs (sin turn)))
        (builtin-inters a (builtin-polar a (+ (builtin-angle p1 p2) (/ pi 2)) 1d0)
                        b (builtin-polar b (+ (builtin-angle p2 p3) (/ pi 2)) 1d0) nil)))))

;;; File names: "/", "\" and a drive end a directory, on every system; a directory ends with the separator of this one.

(defun %express-autocad-cut (name)
  (let ((at (position-if (lambda (c) (find c "/\\:")) name :from-end t))) (if at (1+ at) 0)))

(defun %express-autocad-directory (name)
  (let ((directory (string-right-trim "/\\" (subseq name 0 (%express-autocad-cut name)))))
    (cond ((or (zerop (%express-autocad-cut name)) (char= #\: (char name (1- (%express-autocad-cut name))))) directory)
          ((uiop:os-windows-p) (concatenate 'string directory "\\"))
          (t (concatenate 'string directory "/")))))

(%define-express-autocad-functions
 ;; numbers
 (("ACET-ANGLE-FORMAT") (angle)
  (let ((angle (require-number angle operator)) (turn (* 2 pi)))
    (if (and (<= 0 angle) (< angle (- turn 1d-9)))
        angle
        (let ((rest (mod angle turn))) (if (< (- turn rest) 1d-9) 0d0 rest)))))
 (("ACET-ANGLE-EQUAL") (a b fuzz)
  (flet ((first-turn (angle) (mod (%express-real angle operator) (* 2 pi))))
    (let ((apart (abs (- (first-turn a) (first-turn b)))) (fuzz (abs (%express-real fuzz operator))))
      ;; a little less than a turn is not near to 0, but for the last digits
      (%express-truth (or (<= apart fuzz) (<= (- (* 2 pi) apart) 1d-9))))))
 (("ACET-CALC-BITLIST") (number)
  (let ((number (require-int32 number operator)))
    (when (plusp number) (loop for bit from 0 below 31 when (logbitp bit number) collect (ash 1 bit)))))
 (("ACET-CALC-ROUND") (number precision)
  (let ((number (%express-real number operator)) (precision (%express-real precision operator)))
    (if (zerop precision)
        number
        (let ((steps (* number (/ precision)))) (* precision (signum steps) (ftruncate (+ (abs steps) 0.5d0)))))))
 ;; lists
 (("ACET-LIST-ASSOC-PUT") (entry list)
  (if (builtin-assoc (car entry) list) (builtin-acet-list-assoc-put entry list) (cons entry list)))
 (("ACET-LIST-ISORT") (list index)
  ;; the case of strings counts; of equal ones the last comes first
  (when (require-proper-list list operator)
    (let ((index (require-int32 index operator)))
      (dolist (entry list) (require-proper-list entry operator))
      (flet ((key (entry) (nth index entry)))
        (let* ((values (remove nil (mapcar #'key list)))
               (less (cond ((every #'numberp values) #'<)
                           ((every (lambda (value) (typep value 'autolisp-string)) values)
                            (lambda (a b) (and (string< (autolisp-string-value a) (autolisp-string-value b)) t)))
                           (t (signal-builtin-argument-error :invalid-list-argument operator
                                                             "~A expects numbers only, or strings only, got ~S."
                                                             operator values)))))
          (stable-sort (reverse list) (lambda (a b) (and b (or (null a) (funcall less a b)))) :key #'key))))))
 (("ACET-LIST-PUT-NTH") (item list index)
  (let ((index (require-int32 index operator)))
    (require-proper-list list operator)
    (cond ((minusp index) (append (list item) (rest list) (make-list (- index))))
          ((null list) (append (make-list index) (list item)))
          (t (builtin-acet-list-put-nth item list index)))))
 (("ACET-LIST-REMOVE-NTH") (index list)
  (if (minusp (require-int32 index operator))
      (append (rest (require-proper-list list operator)) (make-list (- index)))
      (builtin-acet-list-remove-nth index list)))
 (("ACET-LIST-REMOVE-DUPLICATES") (list &optional fuzz)
  ;; with a fuzz, the numbers are compared after they are rounded to it
  (if (null fuzz)
      (builtin-acet-list-remove-duplicates list fuzz)
      (let ((fuzz (%express-real fuzz operator)) (seen '()))
        (labels ((rounded (object)
                   (cond ((consp object) (cons (rounded (car object)) (and (cdr object) (rounded (cdr object)))))
                         ((zerop fuzz) object)
                         (t (floor (+ (/ (%express-real object operator) fuzz) 0.5d0))))))
          (loop for item in (require-proper-list list operator)
                for key = (rounded item)
                unless (member key seen :test #'equal)
                  do (push key seen) and collect item)))))
 (("ACET-LIST-SPLIT") (list item)
  (if list (builtin-acet-list-split list item) (list nil nil)))
 ;; strings
 (("ACET-BS-STRIP") (text) text)
 (("ACET-STR-SPACE-TRIM") (text)
  (make-autolisp-string (string-trim '(#\Space #\Tab) (%express-text text operator))))
 (("ACET-STR-M-FIND") (part text)
  ;; one after the other: those that overlap count for one
  (let ((part (%express-text part operator)) (text (%express-text text operator)))
    (when (plusp (length part))
      (loop for at = (search part text) then (search part text :start2 (+ at (length part)))
            while at collect (1+ at)))))
 ;; file names
 (("ACET-FILENAME-DIRECTORY") (name)
  (make-autolisp-string (%express-autocad-directory (%express-text name operator))))
 (("ACET-FILENAME-PATH-REMOVE") (name)
  (let ((name (%express-text name operator))) (make-autolisp-string (subseq name (%express-autocad-cut name)))))
 (("ACET-FILENAME-EXT-REMOVE") (name)
  ;; at the last dot, in a directory too
  (let ((name (%express-text name operator)))
    (make-autolisp-string (subseq name 0 (position #\. name :from-end t)))))
 (("ACET-FILENAME-EXTENSION") (name)
  (let* ((name (%express-text name operator)) (at (position #\. name :from-end t)))
    (make-autolisp-string (if (and at (< (%express-autocad-cut name) at)) (subseq name at) ""))))
 (("ACET-FILENAME-VALID") (name)
  (let* ((name (%express-text name operator))
         (rooted-p (and (< 2 (length name)) (alpha-char-p (char name 0)) (string= ":\\" name :start2 1 :end2 3))))
    (%express-truth (notany (lambda (c) (find c "*?:|<>/\\")) (subseq name (if rooted-p 3 0))))))
 (("ACET-FILENAME-SUPPORTPATH-REMOVE") (name)
  (and name (builtin-acet-filename-supportpath-remove name)))
 ;; vectors: numbers stay as they are, two coordinates stay two
 (("ACET-GEOM-DELTA-VECTOR") (from to) (mapcar #'- (%express-given-point to operator) (%express-given-point from operator)))
 (("ACET-GEOM-VECTOR-ADD") (a b) (mapcar #'+ (%express-given-point a operator) (%express-given-point b operator)))
 (("ACET-GEOM-VECTOR-SCALE") (vector scale)
  (let ((scale (require-number scale operator)))
    (mapcar (lambda (n) (* n scale)) (%express-given-point vector operator))))
 (("ACET-GEOM-CROSS-PRODUCT") (a b) (%express-cross (%express-spatial a operator) (%express-spatial b operator)))
 (("ACET-GEOM-UNIT-VECTOR") (from to)
  (let ((from (%express-spatial from operator)) (to (%express-spatial to operator)))
    (when (every #'= from to)
      (signal-builtin-argument-error :division-by-zero operator "~A expects two points apart, got ~S twice." operator from))
    (builtin-acet-geom-unit-vector from to)))
 (("ACET-GEOM-VECTOR-D-ANGLE") (a b)
  ;; 0 for opposite ones too
  (let ((a (mapcar (lambda (n) (coerce n 'double-float)) (%express-spatial a operator)))
        (b (mapcar (lambda (n) (coerce n 'double-float)) (%express-spatial b operator))))
    (if (< (%express-length (%express-cross (%express-unit a) (%express-unit b))) 1d-9)
        0d0
        (%express-angle-between a b))))
 (("ACET-GEOM-VECTOR-PARALLEL") (a b)
  (let ((a (%express-unit (%express-spatial a operator))) (b (%express-unit (%express-spatial b operator))))
    (%express-truth (< (%express-length (%express-cross a b)) 5d-7))))
 (("ACET-GEOM-VECTOR-SIDE") (point from to) (or (builtin-acet-geom-vector-side point from to) 0d0))
 ;; points
 (("ACET-GEOM-MIDPOINT") (a b)
  (mapcar (lambda (x y) (/ (+ x y) 2d0)) (%express-given-point a operator) (%express-given-point b operator)))
 (("ACET-GEOM-POINT-SCALE") (point from scale)
  ;; at its distance in space, on the height of FROM
  (builtin-polar from (builtin-angle from point) (* (require-number scale operator) (builtin-distance from point))))
 (("ACET-GEOM-POINT-ROTATE") (point from angle)
  ;; it keeps its height, or gets that of FROM
  (flet ((flat (p) (list (first p) (second p))))
    (let ((center (flat (%express-given-point from operator))) (place (flat (%express-given-point point operator))))
      (append (builtin-polar center (+ (builtin-angle center place) (require-number angle operator)) (builtin-distance center place))
              (or (cddr point) (cddr from))))))
 (("ACET-GEOM-RECT-POINTS") (a b)
  (destructuring-bind (ax ay &rest az) (%express-given-point a operator)
    (declare (ignore az))
    (destructuring-bind (bx by &rest bz) (%express-given-point b operator)
      (declare (ignore bz))
      (builtin-acet-geom-rect-points (list (min ax bx) (min ay by)) (list (max ax bx) (max ay by))))))
 (("ACET-GEOM-LIST-EXTENTS") (points)
  (if points
      (flet ((extreme (function)
               (apply #'mapcar (lambda (&rest numbers)
                                 (let ((n (apply function numbers))) (if (some #'floatp numbers) (coerce n 'double-float) n)))
                      points)))
        (dolist (point (require-proper-list points operator)) (%express-given-point point operator))
        (list (extreme #'min) (extreme #'max)))
      (list (list 0 0 0) (list 0 0 0))))
 (("ACET-GEOM-POINT-INSIDE") (point points reach)
  ;; no box, and the line stays open; the direction was found by trying, and is wrong in one case of 37 (2.6.161)
  (%express-truth (oddp (%express-crossings point 5.67d0 (require-number reach operator) (require-proper-list points operator)))))
 (("ACET-GEOM-CALC-ARC-ERROR") (radius)
  (let ((radius (%express-real radius operator)))
    ;; without a radius, a pixel
    (if (zerop radius)
        (let ((height (%express-sysvar "VIEWSIZE")) (screen (%express-sysvar "SCREENSIZE")))
          (if (and (plusp height) (plusp (second screen))) (/ height (second screen)) 2.44939d0))
        (* 1.272727d-4 (abs radius)))))
 (("ACET-GEOM-SELF-INTERSECT") (points &optional flag)
  (declare (ignore flag))
  ;; the first two sides that meet, but for a side and the next, and for the ends of a closed line
  (let* ((sides (loop for (a b) on (require-proper-list points operator) while b collect (list a b)))
         (last (car (last sides))))
    (block search
      (loop for (side . rest) on sides
            for first-p = t then nil
            do (loop for other in (cdr rest)
                     for at = (builtin-inters (first side) (second side) (first other) (second other))
                     when (and at (not (and first-p (eq other last) (%express-same-place-p at (first side))
                                            (%express-same-place-p at (second other)))))
                       do (return-from search at))))))
 (("ACET-POINT-FLAT") (point from to)
  ;; on the plane of the current coordinate system
  (let ((point (builtin-trans point from 1)))
    (builtin-trans (list (first point) (second point) 0d0) 1 to)))
 ;; arcs
 (("ACET-GEOM-ARC-CENTER") (p1 p2 p3)
  (%express-flat-center (%express-given-point p1 operator) (%express-given-point p2 operator) (%express-given-point p3 operator)))
 (("ACET-GEOM-ARC-D-ANGLE") (center p1 p2) (%express-turn-from center p1 p2))
 (("ACET-GEOM-ARC-3P-D-ANGLE") (p1 p2 p3)
  ;; clockwise it is negative
  (flet ((flat (p) (let ((p (%express-given-point p operator))) (list (first p) (second p)))))
    (let* ((p1 (flat p1)) (p2 (flat p2)) (p3 (flat p3)) (center (%express-flat-center p1 p2 p3)))
      (if center
          (let ((whole (%express-turn-from center p1 p3)))
            (if (< (%express-turn-from center p1 p2) whole) whole (- whole (* 2 pi))))
          0d0))))
 (("ACET-GEOM-IS-ARC") (p1 p2 p3 p4 fuzz)
  (builtin-acet-geom-is-arc p1 p2 p3 p4 (require-number fuzz operator))))

;;; The drawing: probes/sunset/probe-express-drawing.lsp. The functions here change nothing but the sets they make.

(%define-express-autocad-functions
 (("ACET-SS-NEW") (ename)
  ;; without the attributes
  (%express-set (remove "ATTRIB" (%express-members (builtin-acet-ss-new ename) operator)
                        :key (lambda (new) (%express-kind (builtin-entget new))) :test #'string=)))
 (("ACET-SS-UNION") (sets)
  (when (some #'identity (require-proper-list sets operator)) (builtin-acet-ss-union sets)))
 (("ACET-LAYER-LOCKED") (name) (and (builtin-acet-layer-locked name) name))
 (("ACET-GENERAL-PROPS-GET") (object)
  ;; the colour is a string, the lineweight in millimetres
  (loop for (name value) on (builtin-acet-general-props-get object) by #'cddr
        for key = (autolisp-string-value name)
        append (list name (cond ((not (integerp value)) value)
                                ((string= "_color" key) (make-autolisp-string (if (zerop value) "_byblock" (princ-to-string value))))
                                ((string= "_lweight" key) (/ value 100d0))
                                (t value)))))
 (("ACET-INSERT-ATTRIB-GET") (object)
  ;; a list without a mode that it knows: nil
  (if (and (consp object) (not (member (second object) '(1 2 3 4))))
      (progn (require-ename (first object) operator) nil)
      (builtin-acet-insert-attrib-get object)))
 (("ACET-ENT-GEOMEXTENTS") (ename) (builtin-acet-ent-geomextents (require-ename ename operator)))
 (("ACET-ELIST-ADD-DEFAULTS") (data)
  ;; after the layer
  (let* ((data (require-proper-list data operator)) (layer (assoc 8 data)))
    (unless layer (signal-builtin-argument-error :invalid-list-argument operator "~A expects a group 8 in ~S." operator data))
    (loop for pair in data
          collect pair
          when (eq pair layer)
            append (remove-if (lambda (group) (assoc (car group) data))
                              (list (cons 6 (make-autolisp-string "BYLAYER")) (cons 39 0d0) (cons 48 1d0) (cons 62 256) (cons 370 -1))))))
 (("ACET-TJUST-KEYWORD") (data)
  (let ((kind (%express-kind (require-proper-list data operator))))
    (unless (and (typep kind 'string) (not (member kind '("TEXT" "MTEXT" "ATTRIB" "ATTDEF" "") :test #'string=)))
      (let* ((keyword (autolisp-string-value (builtin-acet-tjust-keyword data)))
             (own (cdr (assoc keyword '(("START" . "Start") ("CENTER" . "Center") ("RIGHT" . "Right") ("MIDDLE" . "Middle")
                                        ("ALIGNED" . "AL") ("FIT" . "F"))
                              :test #'string=))))
        (make-autolisp-string (or own keyword))))))
 (("ACET-GEOM-OBJECT-END-POINTS") (object)
  ;; of what is a curve
  (unless (member (%express-kind (%express-data object operator)) '("TEXT" "MTEXT" "ATTRIB" "ATTDEF" "POINT" "INSERT") :test #'equal)
    (builtin-acet-geom-object-end-points object)))
 (("ACET-PLINE-IS-2D") (object) (builtin-acet-pline-is-2d (%express-data object operator)))
 (("ACET-PLINE-SEGMENT-LIST") (object)
  ;; a closed one: the first point once more, but nothing for a segment from it
  (let* ((data (%express-data object operator)) (list (builtin-acet-pline-segment-list data)))
    (if (logtest 1 (or (%express-group 70 data) 0))
        (cons (first list) (mapcar #'butlast (rest list)))
        list))))
