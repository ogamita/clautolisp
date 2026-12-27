(in-package #:clautolisp.autolisp-builtins-core)

;;;; The functions of the Express Tools (ACET-...) that only compute: numbers, lists, strings, file names, geometry. They
;;;; do what BricsCAD V26 (macOS) does, measured 2026-12-25: probes/sunset/probe-express-pure.lsp and -2.lsp. The file names
;;;; are cut at "/" there; on Windows "\" cuts them too. BricsCAD V25 and V27 (Windows) give the same but where it is said;
;;;; what AutoCAD gives otherwise is in express-autocad.lisp.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun %declaration-p (form) (and (consp form) (eq 'declare (car form)))))

(defmacro %define-express-functions (&rest definitions)
  "((NAMES LAMBDA-LIST BODY...) ...): BODY for each of the operators NAMES, whose name is OPERATOR in it."
  `(progn
     ,@(loop for (names lambda-list . body) in definitions
             append (loop for name in names
                          for function = (intern (concatenate 'string "BUILTIN-" name))
                          collect `(defun ,function ,lambda-list
                                     ,@(remove-if-not #'%declaration-p body)
                                     (let ((operator ,name)) (declare (ignorable operator)) ,@(remove-if #'%declaration-p body)))
                          collect `(%register-express-function ,name ',function)))))

(defun %register-express-function (name function)
  (setf *express-functions* (append (remove name *express-functions* :key #'car :test #'string=) (list (cons name function)))))

(defun %express-truth (value) (and value (autolisp-true)))

(defun %express-text (object operator) (autolisp-string-value (require-string object operator)))

(defun %express-real (object operator) (coerce (require-number object operator) 'double-float))

(defun %express-equal-p (a b) (autolisp-true-p (builtin-equal a b)))

(defun %express-key (entry)
  "What ENTRY of an association list is found by; nil, which nothing asked for is, when it is no pair."
  (and (consp entry) (car entry)))

;;; Order

(defun %express-sort (list key operator)
  "LIST by the values of KEY: all numbers, or all strings, whose case does not count; what has none comes first."
  (let* ((values (remove nil (mapcar key list)))
         (less (cond ((every #'numberp values) #'<)
                     ((every (lambda (value) (typep value 'autolisp-string)) values)
                      (lambda (a b) (string-lessp (autolisp-string-value a) (autolisp-string-value b))))
                     (t (signal-builtin-argument-error :invalid-list-argument operator
                                                       "~A expects numbers only, or strings only, got ~S." operator values)))))
    (stable-sort (copy-list list) (lambda (a b) (and b (or (null a) (funcall less a b)))) :key key)))

;;; Points: with three coordinates, 0.0 for one that lacks; whole numbers stay.

(defun %express-point (object operator)
  (let ((point (require-proper-list object operator)))
    (unless (and (<= 2 (length point) 3) (every #'numberp point))
      (signal-builtin-argument-error :invalid-point operator "~A expects a point, got ~S." operator object))
    (list (first point) (second point) (or (third point) 0d0))))

(defun %express-reals (object operator) (mapcar (lambda (n) (coerce n 'double-float)) (%express-point object operator)))

(defun %express-minus (a b) (mapcar #'- a b))
(defun %express-plus (a b) (mapcar #'+ a b))
(defun %express-times (a scale) (mapcar (lambda (n) (* n scale)) a))
(defun %express-dot (a b) (reduce #'+ (mapcar #'* a b)))
(defun %express-length (a) (sqrt (%express-dot a a)))

(defun %express-cross (a b)
  (destructuring-bind (ax ay az) a
    (destructuring-bind (bx by bz) b
      (list (- (* ay bz) (* az by)) (- (* az bx) (* ax bz)) (- (* ax by) (* ay bx))))))

(defun %express-unit (a)
  (let ((length (%express-length a))) (if (zerop length) (list 0d0 0d0 0d0) (%express-times a (/ length)))))

(defun %express-angle-between (a b)
  "The angle between the vectors A and B, 0 to pi; a quarter turn when one has no length."
  (acos (max -1d0 (min 1d0 (%express-dot (%express-unit a) (%express-unit b))))))

(defun %express-in-box-p (point points)
  (loop for coordinate in (list #'first #'second)
        always (<= (reduce #'min points :key coordinate) (funcall coordinate point) (reduce #'max points :key coordinate))))

(defun %express-crossings (point angle reach points)
  "How many of the sides between POINTS a ray of the length REACH from POINT crosses; not one that POINT is on."
  (let ((dx (* reach (cos angle))) (dy (* reach (sin angle))))
    (loop for (a b) on points
          while b
          count (let* ((ex (- (first b) (first a))) (ey (- (second b) (second a)))
                       (px (- (first a) (first point))) (py (- (second a) (second point)))
                       (d (- (* dx ey) (* dy ex))))
                  (and (< 1d-12 (abs d))
                       (< 1d-9 (/ (- (* px ey) (* py ex)) d) (+ 1 1d-9))
                       (<= -1d-9 (/ (- (* px dy) (* py dx)) d) (+ 1 1d-9)))))))

(defun %express-same-place-p (a b)
  (and (< (abs (- (first a) (first b))) 1d-9) (< (abs (- (second a) (second b))) 1d-9)))

(defun %express-center (p1 p2 p3)
  "The centre of the circle by three points in space; nil when they are on a line."
  (let* ((a (%express-minus p2 p1)) (b (%express-minus p3 p1)) (n (%express-cross a b)) (nn (%express-dot n n)))
    (unless (<= nn (* 1d-24 (max 1d-300 (* (%express-dot a a) (%express-dot b b)))))
      (%express-plus p1 (%express-times (%express-plus (%express-times (%express-cross b n) (%express-dot a a))
                                                       (%express-times (%express-cross n a) (%express-dot b b)))
                                        (/ (* 2 nn)))))))

(defun %express-angle-format (angle)
  "ANGLE, in the first turn; a whole number that is there stays one. BricsCAD V26 takes 7, for a turn, from the whole numbers
of two turns and more."
  (let* ((turn (* 2 pi)) (angle (if (and (integerp angle) (<= (* 2 turn) (abs angle))) (rem angle 7) angle)))
    (if (<= 0 angle turn)
        angle
        (let ((rest (mod angle turn))) (if (and (zerop rest) (plusp angle)) turn rest)))))

(defun %express-same-angle-p (a b fuzz)
  (let ((apart (mod (abs (- a b)) (* 2 pi)))) (<= (min apart (- (* 2 pi) apart)) fuzz)))

;;; File names

(defun %express-separator-p (character) (or (char= character #\/) (and (uiop:os-windows-p) (char= character #\\))))

(defun %express-cut (name)
  "Where the last part of NAME begins."
  (let ((at (position-if #'%express-separator-p name :from-end t))) (if at (1+ at) 0)))

(defun %express-bricscad-version ()
  "The number of the version of the dialect; nil when it has none, or is of another product."
  (and (%bricscad-product-p)
       (let ((version (clautolisp.autolisp-reader:autolisp-dialect-version (clautolisp.autolisp-runtime:current-evaluation-dialect))))
         (and (integerp version) version))))

(defun %express-directory (name)
  "The directory of NAME: of a bare name that of the root, on V25 none. V27 on Windows writes it with \\."
  (let ((cut (%express-cut name)) (v25 (eql 25 (%express-bricscad-version))))
    (if v25
        (subseq name 0 cut)
        (let ((directory (if (zerop cut) "/" (subseq name 0 cut))))
          (if (uiop:os-windows-p) (substitute #\\ #\/ directory) directory)))))

(defun %express-type-start (name)
  "Where the type of NAME begins; nil without one. V26 (macOS) takes a dot in a directory too."
  (let ((at (position #\. name :from-end t)))
    (and at (or (eql 26 (%express-bricscad-version)) (<= (%express-cut name) at)) at)))

(%define-express-functions
 ;; numbers
 (("ACET-ANGLE-FORMAT") (angle) (%express-angle-format (require-number angle operator)))
 (("ACET-ANGLE-EQUAL") (a b fuzz)
  ;; an error in every case on BricsCAD V26, a fault of its own: this is what its documentation says
  (%express-truth (%express-same-angle-p (%express-real a operator) (%express-real b operator)
                                         (if fuzz (abs (%express-real fuzz operator)) 0))))
 (("ACET-CALC-BITLIST") (number)
  (let ((number (require-int32 number operator)))
    (loop for bit from 0 below 16 when (logbitp bit number) collect (ash 1 bit))))
 (("ACET-CALC-ROUND") (number precision)
  (let ((number (%express-real number operator)) (precision (%express-real precision operator)))
    (if (zerop precision)
        number
        ;; half a step is added before the division: 1.2345 to 0.001 is 1.234, 0.15 to 0.1 is 0.2
        (* precision (signum number) (signum precision)
           (ftruncate (/ (+ (abs number) (/ (abs precision) 2)) (abs precision)))))))
 (("ACET-CALC-TAN") (angle) (tan (%express-real angle operator)))
 (("ACET-DTOR") (angle) (/ (* pi (%express-real angle operator)) 180))
 (("ACET-RTOD") (angle) (/ (* 180 (%express-real angle operator)) pi))
 (("ACET::ACOS") (value)
  (let ((value (%express-real value operator)))
    (if (<= -1 value 1) (acos value) (builtin-abs (clautolisp.autolisp-reader:autolisp-nan)))))
 (("ACET-UTIL-VER") () 1.38d0)
 ;; association lists
 (("ACET-DXF") (key list) (let ((entry (builtin-assoc key list))) (and entry (cdr entry))))
 (("ACET-LIST-ASSOC-APPEND") (first second) (cons first (require-proper-list second operator)))
 (("ACET-LIST-ASSOC-PUT") (entry list)
  (let ((at (position-if (lambda (old) (%express-equal-p (%express-key old) (car entry))) (require-proper-list list operator))))
    (if at (append (subseq list 0 at) (list entry) (nthcdr (1+ at) list)) (append list (list entry)))))
 (("ACET-LIST-ASSOC-REMOVE") (key list)
  (remove-if (lambda (entry) (%express-equal-p (%express-key entry) key)) (require-proper-list list operator)))
 (("ACET-LIST-M-ASSOC") (key list)
  (remove-if-not (lambda (entry) (and (consp entry) (%express-equal-p (car entry) key))) (require-proper-list list operator)))
 (("ACET-LIST-GROUP-BY-ASSOC") (list)
  ;; the entries of a key together; the key met last comes first
  (let ((groups '()))
    (dolist (entry (require-proper-list list operator))
      (require-proper-list entry operator)
      (let ((group (assoc (car entry) groups :test #'%express-equal-p)))
        (if group (setf (cdr group) (append (cdr group) (cdr entry))) (push (copy-list entry) groups))))
    groups))
 ;; lists
 (("ACET-LIST-IS-DOTTED-PAIR") (object)
  (%express-truth (and (consp object) (cdr object) (atom (cdr object)))))
 (("ACET-LIST-ISORT") (list index)
  (unless (consp (require-proper-list list operator))
    (signal-builtin-argument-error :invalid-list-argument operator "~A expects a list of lists, got ~S." operator list))
  (let ((index (require-int32 index operator)))
    (dolist (entry list) (require-proper-list entry operator))
    (%express-sort list (lambda (entry) (nth index entry)) operator)))
 (("ACET-LIST-PUT-NTH") (item list index)
  (unless (consp (require-proper-list list operator))
    (signal-builtin-argument-error :invalid-list-argument operator "~A expects a list, got ~S." operator list))
  (let ((index (require-int32 index operator)))
    (if (minusp index)
        list
        (loop for i from 0 below (max (length list) (1+ index)) collect (if (= i index) item (nth i list))))))
 (("ACET-LIST-REMOVE-NTH") (index list)
  (let ((index (require-int32 index operator)))
    (loop for item in (require-proper-list list operator) for i from 0 unless (= i index) collect item)))
 (("ACET-LIST-REMOVE-ADJACENT-DUPS") (list)
  (loop for (item . rest) on (require-proper-list list operator)
        for first = t then nil
        for previous = nil then kept
        for kept = item
        when (or first (not (%express-equal-p previous item))) collect item))
 (("ACET-LIST-REMOVE-DUPLICATE-POINTS") (list &optional fuzz)
  (dolist (point (require-proper-list list operator)) (%express-point point operator))
  (builtin-acet-list-remove-duplicates list fuzz))
 (("ACET-LIST-SPLIT") (list item)
  (when (require-proper-list list operator)
    (let ((at (or (position-if (lambda (other) (%express-equal-p item other)) list) (length list))))
      (list (subseq list 0 at) (nthcdr at list)))))
 ;; strings
 (("ACET-BS-STRIP") (text) (make-autolisp-string (remove (code-char 8) (%express-text text operator))))
 (("ACET-STR-ESC-WILDCARDS") (text)
  (make-autolisp-string
   (with-output-to-string (out)
     (loop for c across (%express-text text operator)
           do (when (find c "*?#@.~[],") (write-char #\` out)) (write-char c out)))))
 (("ACET-STR-LR-TRIM") (characters text)
  (make-autolisp-string (string-trim (%express-text characters operator) (%express-text text operator))))
 (("ACET-STR-SPACE-TRIM") (text) (make-autolisp-string (string-trim " " (%express-text text operator))))
 (("ACET-STR-M-FIND") (part text)
  (let ((part (%express-text part operator)) (text (%express-text text operator)))
    (loop for at = (search part text) then (search part text :start2 (1+ at))
          while (and at (< at (length text))) collect (1+ at))))
 ;; file names
 (("ACET-FILENAME-DIRECTORY" "ACET::PATHONLY") (name)
  (make-autolisp-string (%express-directory (%express-text name operator))))
 (("ACET-FILENAME-PATH-REMOVE" "ACET::NAMEONLY") (name)
  (let ((name (%express-text name operator))) (make-autolisp-string (subseq name (%express-cut name)))))
 (("ACET-FILENAME-EXT-REMOVE") (name)
  (let ((name (%express-text name operator))) (make-autolisp-string (subseq name 0 (%express-type-start name)))))
 (("ACET-FILENAME-EXTENSION" "ACET::FILETYPE") (name)
  (let* ((name (%express-text name operator)) (at (%express-type-start name)))
    (cond (at (make-autolisp-string (subseq name at)))
          ((eql 25 (%express-bricscad-version)) (make-autolisp-string "")))))
 (("ACET-FILENAME-SUPPORTPATH-REMOVE") (name)
  ;; without its directory when it is found so
  (let* ((full (%express-text name operator)) (bare (subseq full (%express-cut full)))
         (found (and (string/= bare full) (string/= bare "") (builtin-findfile (make-autolisp-string bare)))))
    (make-autolisp-string
     (if (and found (string= (substitute #\/ #\\ (autolisp-string-value found)) (substitute #\/ #\\ full))) bare full))))
 (("ACET-FILENAME-VALID") (name)
  (let* ((name (%express-text name operator))
         (start (if (and (uiop:os-windows-p) (< 1 (length name)) (alpha-char-p (char name 0)) (char= #\: (char name 1))) 2 0)))
    (%express-truth (and (string/= "" (string-trim " " (subseq name (max start (%express-cut name)))))
                         (notany (lambda (c) (or (find c "*?:|<>\"") (and (char= c #\\) (not (%express-separator-p c)))))
                                 (subseq name start))))))
 (("ACET::NORMALIZE-FILENAME") (name)
  (let ((name (%express-text name operator)))
    (make-autolisp-string (if (uiop:os-windows-p) name (substitute #\/ #\\ name)))))
 (("ACET::EXPANDFN") (name &optional check)
  (if check (progn (require-string name operator) (builtin-findfile name)) (require-string name operator)))
 (("ACET-GET-WINFONT-PATH") ()
  (make-autolisp-string (cond ((uiop:os-macosx-p) "/Library/Fonts/")
                              ((uiop:os-windows-p) (format nil "~A\\Fonts" (or (uiop:getenv "SystemRoot") "C:\\Windows")))
                              (t "/usr/share/fonts/"))))
 ;; vectors
 (("ACET-GEOM-DELTA-VECTOR") (from to) (%express-minus (%express-point to operator) (%express-point from operator)))
 (("ACET-GEOM-VECTOR-ADD") (a b) (%express-plus (%express-point a operator) (%express-point b operator)))
 (("ACET-GEOM-VECTOR-SCALE") (vector scale) (let ((scaled (%express-times (%express-reals vector operator) (require-number scale operator))))
    (if (and (integerp scale) (every #'integerp vector)) (mapcar #'truncate scaled) scaled)))
 (("ACET-GEOM-UNIT-VECTOR") (from to)
  (%express-unit (%express-minus (%express-reals to operator) (%express-reals from operator))))
 (("ACET-GEOM-CROSS-PRODUCT") (a b) (%express-cross (%express-reals a operator) (%express-reals b operator)))
 (("ACET-GEOM-VECTOR-D-ANGLE") (a b)
  (dolist (vector (list a b))
    (unless (third (require-proper-list vector operator))
      (signal-builtin-argument-error :invalid-point operator "~A expects a vector in space, got ~S." operator vector)))
  (%express-angle-between (%express-reals a operator) (%express-reals b operator)))
 (("ACET-GEOM-VECTOR-PARALLEL") (a b)
  (let ((a (%express-unit (%express-reals a operator))) (b (%express-unit (%express-reals b operator))))
    (%express-truth (and (notevery #'zerop a) (notevery #'zerop b) (< (%express-length (%express-cross a b)) 1d-10)))))
 (("ACET-GEOM-VECTOR-SIDE") (point from to)
  (let* ((from (%express-reals from operator)) (along (%express-minus (%express-reals to operator) from)))
    (unless (every #'zerop along)
      (let ((side (third (%express-cross along (%express-minus (%express-reals point operator) from)))))
        (cond ((plusp side) 1d0) ((minusp side) -1d0) (t 0d0))))))
 (("ACET-GEOM-ARBITRARY-X") (normal)
  ;; as long as the normal makes it
  (let ((z (%express-reals normal operator)))
    (%express-cross (if (and (< (abs (first z)) (/ 64d0)) (< (abs (second z)) (/ 64d0))) '(0d0 1d0 0d0) '(0d0 0d0 1d0)) z)))
 ;; points
 (("ACET-GEOM-MID-POINT" "ACET-GEOM-MIDPOINT") (a b)
  (%express-times (%express-plus (%express-reals a operator) (%express-reals b operator)) 0.5d0))
 (("ACET-GEOM-POINT-SCALE") (point from scale)
  (let ((from (%express-reals from operator)))
    (%express-plus from (%express-times (%express-minus (%express-reals point operator) from)
                                        (if scale (require-number scale operator) 1)))))
 (("ACET-GEOM-POINT-ROTATE") (point from angle)
  ;; at its distance in space, on the height of FROM
  (builtin-polar from (+ (builtin-angle from point) (require-number angle operator)) (builtin-distance from point)))
 (("ACET-GEOM-RECT-POINTS") (a b)
  (destructuring-bind (ax ay z) (%express-point a operator)
    (declare (ignore z))
    (destructuring-bind (bx by z) (%express-point b operator)
      (declare (ignore z))
      (list (list ax ay 0d0) (list bx ay 0d0) (list bx by 0d0) (list ax by 0d0) (list ax ay 0d0)))))
 (("ACET-GEOM-LIST-EXTENTS") (points)
  ;; in space when all the points are
  (if (require-proper-list points operator)
      (progn (dolist (point points) (%express-point point operator))
             (list (apply #'mapcar #'min points) (apply #'mapcar #'max points)))
      (list (list 0d0 0d0 0d0) (list 0d0 0d0 0d0))))
 (("ACET-GEOM-SELF-INTERSECT") (points &optional flag)
  (declare (ignore flag))
  ;; the first two sides that cross; to touch is not to cross
  (let ((sides (loop for (a b) on (require-proper-list points operator) while b collect (list a b))))
    (block search
      (loop for (side . rest) on sides
            do (loop for other in (cdr rest)
                     for at = (builtin-inters (first side) (second side) (first other) (second other))
                     when (and at (notany (lambda (end) (%express-same-place-p at end)) (append side other)))
                       do (return-from search at))))))
 (("ACET-GEOM-POINT-INSIDE") (point points reach)
  ;; whether the point is in the box of the points, and a slanted ray of the length REACH crosses an odd number of
  ;; the sides, the last point joined with the first; the direction was found by trying (2.6.161)
  (require-proper-list points operator)
  (%express-truth (and (%express-in-box-p point points)
                       (oddp (%express-crossings point 3.6d0 (require-number reach operator)
                                                 (append points (list (first points))))))))
 (("ACET-GEOM-M-TRANS") (points from to)
  (mapcar (lambda (point) (builtin-trans point from to)) (require-proper-list points operator)))
 (("ACET-POINT-FLAT") (point from to)
  ;; BricsCAD V26 does not look at the coordinate systems, against its documentation
  (declare (ignore from to))
  (let ((point (%express-point point operator))) (list (first point) (second point) 0d0)))
 (("ACET-GEOM-ANGLE-TRANS") (angle from to)
  (builtin-angle '(0d0 0d0 0d0)
                 (builtin-trans (builtin-polar '(0d0 0d0 0d0) angle 1d0) from to (autolisp-true))))
 (("ACET-GEOM-Z-AXIS") () (builtin-trans '(0d0 0d0 1d0) 1 0 (autolisp-true)))
 ;; arcs
 (("ACET-GEOM-CALC-ARC-ERROR") (radius)
  ;; how far a chord may be from its arc
  (let ((radius (%express-real radius operator)))
    (if (zerop radius) 3.65552d0 (* 1.272729d-4 (abs radius)))))
 (("ACET-GEOM-ARC-CENTER") (p1 p2 p3)
  (%express-center (%express-reals p1 operator) (%express-reals p2 operator) (%express-reals p3 operator)))
 (("ACET-GEOM-ARC-D-ANGLE") (center p1 p2)
  (let ((center (%express-reals center operator)))
    (%express-angle-between (%express-minus (%express-reals p1 operator) center)
                            (%express-minus (%express-reals p2 operator) center))))
 (("ACET-GEOM-ARC-3P-D-ANGLE") (p1 p2 p3)
  (let* ((p1 (%express-reals p1 operator)) (p3 (%express-reals p3 operator))
         (center (or (%express-center p1 (%express-reals p2 operator) p3)
                     (signal-builtin-argument-error :invalid-point operator "~A: the points are on a line." operator))))
    (%express-angle-between (%express-minus p1 center) (%express-minus p3 center))))
 (("ACET-GEOM-ARC-BULGE") (center point angle)
  (declare (ignore center point))
  (tan (/ (%express-real angle operator) 4)))
 (("ACET-GEOM-IS-ARC") (p1 p2 p3 p4 fuzz)
  ;; an error in every case on BricsCAD V26, a fault of its own: this is what its documentation says
  (let* ((points (mapcar (lambda (point) (%express-reals point operator)) (list p1 p2 p3 p4)))
         (center (%express-center (first points) (second points) (third points))))
    (%express-truth
     (and center
          (<= (abs (- (%express-length (%express-minus (fourth points) center))
                      (%express-length (%express-minus (first points) center))))
              (max 1d-12 (if fuzz (abs (%express-real fuzz operator)) 0)))
          ;; in the plane of the others
          (let ((normal (%express-unit (%express-cross (%express-minus (second points) (first points))
                                                       (%express-minus (third points) (first points))))))
            (<= (abs (%express-dot normal (%express-minus (fourth points) (first points))))
                (max 1d-12 (if fuzz (abs (%express-real fuzz operator)) 0))))))))
 (("ACET-GEOM-PLINE-ARC-INFO") (p1 p2 bulge)
  ;; the centre, the radius, the angle, the length and the height of the arc
  (let* ((bulge (%express-real bulge operator)) (from (%express-reals p1 operator)) (to (%express-reals p2 operator))
         (along (%express-minus to from)) (angle (* 4 (atan bulge))))
    (when (zerop bulge) (signal-builtin-argument-error :invalid-number-argument operator "~A: a bulge of 0 is no arc." operator))
    (let* ((chord (sqrt (+ (expt (first along) 2) (expt (second along) 2))))
           (radius (/ (* chord (1+ (* bulge bulge))) (* 4 (abs bulge))))
           (aside (/ (- 1 (* bulge bulge)) (* 4 bulge)))
           (center (list (- (/ (+ (first from) (first to)) 2) (* aside (second along)))
                         (+ (/ (+ (second from) (second to)) 2) (* aside (first along))))))
      (list (if (third p1) (append center (list (third from))) center) radius angle (* radius (abs angle))
            (/ (* (abs bulge) chord) 2)))))
 (("ACET::ARC-POINT-LIST") (center from to angle resolution)
  ;; nine for a turn, four at least, and the end
  (when resolution (require-number resolution operator))
  (let* ((c (%express-reals center operator)) (start (%express-reals from operator)) (turn (* 2 pi))
         (angle (%express-real angle operator)) (reach (if (plusp angle) angle turn))
         (step (if (plusp angle) (min (/ turn 9) (/ angle 4)) (/ turn 9)))
         (radius (%express-length (%express-minus start c)))
         (first (atan (- (second start) (second c)) (- (first start) (first c))))
         (points (loop for i from 1 while (<= (* i step) (+ reach 1d-9))
                       collect (let ((at (+ first (* i step))))
                                 (list* (+ (first c) (* radius (cos at))) (+ (second c) (* radius (sin at)))
                                        (and (cddr from) (list (third start))))))))
    (append (list from) points (unless (and points (%express-same-place-p (car (last points)) to)) (list to)))))
 (("ACET-SS-FLT-CSPACE") ()
  ;; the space that is current: in a viewport of a layout it is the model's
  (let ((paper (and (eql 0 (builtin-getvar (make-autolisp-string "TILEMODE")))
                    (eql 1 (builtin-getvar (make-autolisp-string "CVPORT"))))))
    (list (cons 410 (if paper (builtin-getvar (make-autolisp-string "CTAB")) (make-autolisp-string "Model")))
          (cons 67 (if paper 1 0))))))
