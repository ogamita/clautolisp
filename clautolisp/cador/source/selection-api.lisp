(in-package #:clautolisp.cador)

;;;; Selection-set HAL methods on cador (Phase 11).
;;;;
;;;; Implements: host-ssget, host-ssadd, host-ssdel, host-ssname,
;;;; host-sslength, host-ssmemb, host-ssgetfirst, host-sssetfirst.
;;;;
;;;; AutoLISP-visible PICKSET wraps the host-internal pickset's id;
;;;; the host stores the pickset itself in cador-picksets keyed
;;;; on that same id.

;;; --- Pickset wrapping helpers ------------------------------------

(defun pickset->ap (pickset)
  "Wrap a host-internal pickset in an AutoLISP autolisp-pickset
value carrying its id."
  (clautolisp.autolisp-runtime:make-autolisp-pickset
   :value (pickset-id pickset)))

(defun ap->pickset (host ap operator-name)
  "Resolve an AutoLISP autolisp-pickset value back to the host's
internal pickset struct, signalling :invalid-pickset on type or
identity mismatch."
  (unless (typep ap 'clautolisp.autolisp-runtime:autolisp-pickset)
    (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
     :invalid-pickset
     "~A expects a PICKSET, got ~S."
     operator-name ap))
  (let* ((id (clautolisp.autolisp-runtime:autolisp-pickset-value ap))
         (set (gethash id (cador-picksets host))))
    (or set
        (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
         :invalid-pickset
         "~A: pickset has been released or never existed: ~S."
         operator-name ap))))

(defun cador-register-pickset (host pickset)
  (setf (gethash (pickset-id pickset) (cador-picksets host)) pickset)
  pickset)

;;; --- Filter-list matching ----------------------------------------
;;;
;;; A filter list is a list of dotted pairs (CODE . VALUE). An entity
;;; matches the filter iff every pair matches one of its data list
;;; entries with the same CODE and a compatible VALUE.
;;;
;;; String values support comma-separated alternation and the AutoCAD
;;; wildcard grammar (re-using wcmatch via the autolisp-builtins-core
;;; layer's helpers — but those live in a sibling system, so we
;;; reimplement the small subset we need here to keep the dependency
;;; graph clean).
;;;
;;; Group code -4 (logical-operator alternation: <AND, <OR, <NOT,
;;; <XOR plus their > closers) is *not* yet honoured; entities are
;;; assumed to AND-match every supplied pair. Phase 12+ may extend.

(defun cador-string-value (object)
  "Return the host CL-string corresponding to OBJECT (an
AutoLISP-string wrapper, a CL string, or nil)."
  (cond
    ((null object) nil)
    ((typep object 'clautolisp.autolisp-runtime:autolisp-string)
     (clautolisp.autolisp-runtime:autolisp-string-value object))
    ((stringp object) object)
    (t nil)))

(defun %wildcard-match-p (text pattern)
  "Whether the text TEXT, a value and no name, is matched by PATTERN."
  (clautolisp.autolisp-runtime:wcmatch-p text pattern :product (funcall '%current-product)))

(defun simple-wildcard-match-p (name pattern)
  "Whether the NAME of something is matched by PATTERN, whatever the case: so do -LAYER, -PURGE and others take names
(probe-wildcards-in-filters.lsp)."
  (clautolisp.autolisp-runtime:wcmatch-p name pattern :product (funcall '%current-product) :fold t))

(defun %names-with-case-p (kind code)
  "Whether AutoCAD tells the case of the group CODE of an entity of KIND in a filter: that of texts, and of the names of hatch patterns."
  (case code
    ((0 6 8 410) nil)
    (7 (eq kind :mtext))
    (2 (eq kind :hatch))
    (3 (not (member kind '(:dimension :leader :tolerance))))
    (t t)))

(defun %filter-text-match-p (target actual &optional kind code)
  "Whether the text ACTUAL of the group CODE is taken by TARGET in a filter: the same text, or one that the pattern matches. BricsCAD
ignores the case everywhere, AutoCAD in names; and there the name of an anonymous block is matched by *U1 with a backquote before it, and
by nothing else."
  (let* ((bricscad (or (string-equal target actual) (simple-wildcard-match-p actual target)))
         (autocad (cond ((and (eql code 2) (eq kind :insert) (plusp (length actual)) (char= #\* (char actual 0)))
                         (loop for one in (%split-string-on #\, target)
                                 thereis (and (< 1 (length one)) (string= "`*" one :end2 2) (simple-wildcard-match-p actual one))))
                        ((%names-with-case-p kind code) (or (string= target actual) (%wildcard-match-p actual target)))
                        (t bricscad))))
    (unless (eq (and autocad t) (and bricscad t))
      (%report-entity-group "SSGET" (if (eq kind :insert) "a name that an anonymous block has" "a text in another case")
                            (if (eq kind :insert) "it is taken only by a pattern with `* first" "it is not taken")
                            "it is taken"))
    (if (eq :bricscad (funcall '%current-product)) bricscad autocad)))

(defun filter-value-match-p (target actual &optional kind code)
  "Return non-nil iff ACTUAL, the group CODE of an entity of KIND, satisfies the filter TARGET. Strings
match by alternation/wildcard; numbers by =; everything else by EQUAL."
  (cond
    ((or (stringp target)
         (typep target 'clautolisp.autolisp-runtime:autolisp-string))
     (let ((target-str (cador-string-value target))
           (actual-str (cador-string-value actual)))
       (and target-str actual-str
            (%filter-text-match-p target-str actual-str kind code))))
    ((and (numberp target) (numberp actual)) (= target actual))
    ((and (consp target) (consp actual) (every #'realp target) (every #'realp actual))
     ;; points, the third coordinate is 0 when it is not given; BricsCAD takes a point near by for the same (1e-8, not 1e-3)
     (let ((near (if (%bricscad-p) 1d-7 0d0)))
       (loop for i below 3
             always (<= (abs (- (or (nth i target) 0) (or (nth i actual) 0))) near))))
    (t (equal target actual))))

(defun group-code-equal-pair (code pair)
  (and (consp pair) (group-code-equal-p code (car pair))))

;;; --- ssget filter grammar (full) ---------------------------------
;;;
;;; A filter list is a flat list of dotted pairs. Most pairs are
;;; ordinary attribute tests (CODE . VALUE). Interspersed are:
;;;
;;;   -3  xdata application filter: value is a list of per-application
;;;       sublists ((APPNAME . xdata-pairs) ...); an entity matches when
;;;       it carries xdata registered under each requested application.
;;;
;;;   -4  a relational or logical operator, encoded as a string:
;;;         relational: "=", "/=", "!=", "<", ">", "<=", ">=",
;;;                     "&" (bit-AND non-zero), "&=" (masked-equal),
;;;                     "*" (value present, any) — applies to the pair
;;;                     that immediately follows.
;;;         logical:    "<AND".."AND>", "<OR".."OR>", "<XOR".."XOR>",
;;;                     "<NOT".."NOT>" — bracket a nested test sequence.
;;;
;;; Top-level tests combine with implicit AND. The grammar is parsed
;;; into a tree of predicate closures once, then evaluated per entity.

(defparameter *ss-logical-openers*
  '(("<AND" . "AND>") ("<OR" . "OR>") ("<XOR" . "XOR>") ("<NOT" . "NOT>")))

(defparameter *ss-relational-ops*
  '("=" "/=" "!=" "<>" "<" ">" "<=" ">=" "&" "&=" "*"))

(defun %ss-operator (pair)
  "The operator string of a (-4 . \"OP\") cell, or NIL if PAIR is not one."
  (and (consp pair) (group-code-equal-p (car pair) -4)
       (cador-string-value (cdr pair))))

(defun %long-text-values (entity code)
  "What the groups CODE, 1 or 3, of an MTEXT with a long text are for a filter; NIL for others (probe-long-texts.lsp)."
  (let* ((data (and (eq :mtext (entity-handle-kind entity)) (or (group-code-equal-p code 1) (group-code-equal-p code 3))
                    (entity-handle-data entity)))
         (text (cdr (assoc 1 data))))
    (when (and (stringp text) (<= 250 (length text)))
      (let ((parts (clautolisp.drawing:mtext-parts text)) (one-p (group-code-equal-p code 1)))
        (%report-entity-group "SSGET" "the group 1 or 3 of an MTEXT with a long text" "1 is its last part, no 3 is found"
                              "1 is the whole text, 3 each part of 250 characters")
        (values (cond ((not (%bricscad-p)) (and one-p (last parts)))
                      (one-p (list text))
                      (t (remove 250 parts :key #'length :test-not #'eql)))
                t)))))

(defparameter *kinds-with-a-thickness*
  '(:line :circle :arc :text :attdef :attrib :point :lwpolyline :polyline :solid :trace :shape)
  "The kinds of entities in which BricsCAD finds a group 39, 0 when it is not written (probe-selection-filters-3.lsp).")

(defparameter *kinds-with-points-on-the-ground*
  '(:spline :ray :xline :mtext :ellipse :leader :hatch :tolerance)
  "The kinds of entities whose points 10 have a Z of 0 in a filter on AutoCAD, whatever it is (probe-selection-filters-4.lsp).")

(defun %in-space-p (entity)
  "Whether ENTITY is a 3D polyline."
  (and (eq :polyline (entity-handle-kind entity)) (logtest 8 (or (%entity-group-value entity 70) 0))))

(defun %unwritten-values (entity code)
  "The values of the group CODE that ENTITY has without its being written, in a list: the color is 256, the linetype BYLAYER and so on
(probe-selection-filters.lsp)."
  (let* ((code (if (realp code) (truncate code) code))
         (own (and (integerp code)
                   (let ((type (%data-type-string (entity-handle-data entity))))
                     (and type (assoc code (funcall '%entget-type-defaults (funcall '%entget-layout-type entity (string-upcase type))
                                                    (or (funcall '%current-product) :autocad))))))))
    (if own
        (list (cdr own))
        (case code
          (60 (list 0))
          (62 (list 256))
          (6 (list "BYLAYER"))
          (39 (and (or (not (%bricscad-p))
                       (and (member (entity-handle-kind entity) *kinds-with-a-thickness*) (not (%in-space-p entity))))
                   (list 0d0)))
          (48 (list 1d0))
          (370 (list -1))
          (210 (and (not (member (entity-handle-kind entity) '(:3dface :ray :xline))) (list (list 0d0 0d0 1d0))))
          (66 (and (eq :insert (entity-handle-kind entity)) (list 0)))
          ;; the size of the text
          ((42 43) (and (eq :mtext (entity-handle-kind entity))
                        (let ((size (cdr (assoc code (%mtext-extent-groups entity))))) (and size (list size)))))
          ;; the true color is 0 on BricsCAD for what has the color of its layer
          (420 (and (%bricscad-p) (null (%entity-group-value entity 62)) (list 0)))))))

(defun %entity-values-for-code (entity code)
  "All values the entity carries under group CODE, in order (a code may
repeat, e.g. multiple 10 vertices). One without a group 60, which shows, has the
value 0 for it on the three products (probe-meshes-and-hidden.lsp)."
  (let ((layout (and (or (group-code-equal-p code 410) (group-code-equal-p code 67))
                     (%entity-layout-name entity))))
    (cond ((nth-value 1 (%long-text-values entity code)) (values (%long-text-values entity code)))
          ((null layout)
           (or (loop for pair in (entity-handle-data entity)
                     when (and (consp pair) (group-code-equal-p code (car pair))
                               ;; a POLYLINE has no 66 on BricsCAD
                               (not (and (eql code 66) (eq :polyline (entity-handle-kind entity)) (%bricscad-p))))
                       collect (cdr pair))
               (%unwritten-values entity code)))
          ((group-code-equal-p code 410) (list layout))
          (t (list (if (string-equal layout "Model") 0 1))))))

(defun %elevations (entity)
  "What the group 38 of ENTITY is for AutoCAD in a filter: the Z of the object, for a line those of both ends, 0 for the types that have
none (probe-selection-filters-4.lsp)."
  (flet ((z (code) (let ((point (%entity-group-value entity code))) (or (and (consp point) (third point)) 0d0))))
    (case (entity-handle-kind entity)
      (:line (list (z 10) (z 11)))
      (:lwpolyline (list (or (%entity-group-value entity 38) 0d0)))
      ((:circle :arc :point :text :attdef :attrib :insert :solid :trace :shape :polyline) (list (z 10)))
      (t (list 0d0)))))

(defun %elevation-satisfies-p (entity operator value)
  "Whether the group 38 satisfies OPERATOR with VALUE: both ends of a line must."
  (if (member operator '("/=" "!=" "<>") :test #'string=)
      (not (%elevation-satisfies-p entity "=" value))
      (every (lambda (z) (%ss-relational-satisfied-p operator value z)) (%elevations entity))))

(defun %values-for-filter (entity code)
  "As %ENTITY-VALUES-FOR-CODE, with the points 10 on the ground where a product has them there in a filter
(probe-selection-filters-3.lsp, -4)."
  (let ((values (%entity-values-for-code entity code)) (product (funcall '%current-product)))
    (if (and (group-code-equal-p code 10)
             (case product
               (:autocad (member (entity-handle-kind entity) *kinds-with-points-on-the-ground*))
               (:bricscad (%in-space-p entity))))
        (mapcar (lambda (point) (if (consp point) (list (first point) (second point) 0d0) point)) values)
        values)))

(defun %ss-numeric (x)
  (and (numberp x) x))

(defun %ss-relational-satisfied-p (op target-value actual-value)
  "True iff ACTUAL-VALUE (a stored pure-CL value) satisfies OP against
the filter TARGET-VALUE."
  (cond
    ((string= op "*") t)                ; presence: any value matches
    ((or (string= op "=")) (filter-value-match-p target-value actual-value))
    ((member op '("/=" "!=" "<>") :test #'string=)
     (not (filter-value-match-p target-value actual-value)))
    ;; Numeric / ordered comparisons.
    ((member op '("<" ">" "<=" ">=") :test #'string=)
     (let ((tv (%ss-numeric target-value)) (av (%ss-numeric actual-value)))
       (and tv av
            (cond ((string= op "<")  (< av tv))
                  ((string= op ">")  (> av tv))
                  ((string= op "<=") (<= av tv))
                  ((string= op ">=") (>= av tv))))))
    ;; Bitwise group tests (integer codes).
    ((string= op "&")
     (let ((tv (%ss-numeric target-value)) (av (%ss-numeric actual-value)))
       (and tv av (integerp tv) (integerp av) (not (zerop (logand tv av))))))
    ((string= op "&=")
     (let ((tv (%ss-numeric target-value)) (av (%ss-numeric actual-value)))
       (and tv av (integerp tv) (integerp av) (= (logand tv av) tv))))
    (t nil)))

(defun %ss-xdata-groups (entity)
  "The entity's per-application xdata groups ((APPNAME . pairs) ...),
or NIL."
  (let ((cell (find-if #'xdata-cell-p (entity-handle-data entity))))
    (and cell (cdr cell))))

(defun %report-extended-data (app-sublists)
  "AutoCAD finds nothing with data in a group -3. Return whether it is so here."
  (when (some (lambda (sub) (and (consp sub) (cdr sub))) app-sublists)
    (clautolisp.autolisp-runtime:report-vendor-divergence
     "selection-filter" "SSGET" "a group -3 with data after the name of the application" "nothing is found"
     "the entities that have those data")
    (eq :autocad (funcall '%current-product))))

(defun %ss-xdata-matches-p (entity app-sublists)
  "True iff ENTITY carries xdata satisfying every APP sublist in the -3
filter APP-SUBLISTS. Each sublist is (APPNAME . xdata-pairs); the entity
must have xdata under an application matching APPNAME (wildcard), and any
extra xdata pairs in the sublist must be present under that application."
  (let ((groups (%ss-xdata-groups entity)))
    (every
     (lambda (sub)
       (let* ((name (cador-string-value (car sub)))
              (match (and name
                          (find-if (lambda (g)
                                     (and (consp g) (stringp (car g))
                                          (simple-wildcard-match-p (car g) name)))
                                   groups))))
         (and match
              ;; Optional inner pair constraints (rarely used): each
              ;; requested (code . value) pair must appear in the app's
              ;; xdata.
              (every (lambda (want)
                       (and (consp want)
                            (find-if (lambda (have)
                                       (and (consp have)
                                            (group-code-equal-p (car want) (car have))
                                            (filter-value-match-p (cdr want) (cdr have))))
                                     (cdr match))))
                     (cdr sub)))))
     app-sublists)))

(defun %report-elevation ()
  (clautolisp.autolisp-runtime:report-vendor-divergence
   "selection-filter" "SSGET" "a group 38" "it is the Z of any object" "only a LWPOLYLINE has one"))

(defun %ss-plain-node (pair)
  "A predicate for an ordinary (CODE . VALUE) filter pair. Group -3 is
the xdata application filter; every other code is an attribute test that
succeeds when any of the entity's pairs under CODE matches VALUE."
  (let ((code (car pair)) (value (cdr pair)))
    (cond
      ;; BricsCAD passes over what is no group
      ((and (realp code) (%bricscad-p) (< 1071 code)) (constantly t))
      ;; and leaves out the decimals of a number that is an integer
      ((and (floatp value) (realp code) (<= 60 code 99) (%bricscad-p) (/= value (ffloor value)))
       (%ss-plain-node (cons code (truncate value))))
      ((and (group-code-equal-p code -3) (null value)) (constantly nil))
      ((group-code-equal-p code -3)
       (let ((app-sublists (if (listp value) value (list value))))
         (if (%report-extended-data app-sublists)
             (constantly nil)
             (lambda (entity) (%ss-xdata-matches-p entity app-sublists)))))
      ;; no handle is taken by a pattern
      ((and (group-code-equal-p code 5) (find #\* (or (cador-string-value value) ""))) (constantly nil))
      ;; BricsCAD wants the handle as it is written: 1F, not 1f nor 01F
      ((and (group-code-equal-p code 5) (%bricscad-p))
       (lambda (entity) (equal (cador-string-value value) (cador-string-value (entity-handle-id entity)))))
      ((and (group-code-equal-p code 100)
            (progn (%report-entity-group "SSGET" "a group 100" "it takes everything" "it takes those with that marker")
                   (eq :autocad (funcall '%current-product))))
       (constantly t))
      ((and (group-code-equal-p code 38) (not (%bricscad-p)))
       (%report-elevation)
       (lambda (entity) (%elevation-satisfies-p entity "=" value)))
      (t (lambda (entity)
           (some (lambda (actual) (filter-value-match-p value actual (entity-handle-kind entity) code))
                 (%values-for-filter entity code)))))))

(defun %ss-operators (text)
  "The operators of TEXT, one or some with commas between."
  (%split-string-on #\, text))

(defun %coordinates-satisfy-p (operators target actual &optional direction-p)
  "Whether the point ACTUAL satisfies the OPERATORS with TARGET, each for its coordinate; those without an operator are free. One operator
alone is for the first coordinate on AutoCAD; BricsCAD compares the whole points with = and !=, and finds nothing with others or with more
than three. A direction, DIRECTION-P, is compared as a whole by the first operator on AutoCAD, and has no order on BricsCAD
(probe-selection-filters-3.lsp)."
  (flet ((whole (operator)
           (cond ((string= operator "*") t)
                 ((string= operator "=") (filter-value-match-p target actual))
                 ((member operator '("!=" "/=" "<>") :test #'string=) (not (filter-value-match-p target actual))))))
    (cond ((if (%bricscad-p) (null (rest operators)) direction-p) (whole (first operators)))
          ((and (%bricscad-p)
                (or (nthcdr 3 operators)
                    (and direction-p (some (lambda (one) (member one '("<" "<=" ">" ">=") :test #'string=)) operators))))
           nil)
          (t (loop for operator in operators
                   for i below 3
                   always (%ss-relational-satisfied-p operator (or (nth i target) 0) (or (nth i actual) 0)))))))

(defun %ss-relational-node (op target-pair)
  "A predicate applying the relational operators of the text OP to TARGET-PAIR (CODE . VALUE)."
  ;; with a text the operators take nothing, neither /= nor * (probe-wildcards-in-filters-2.lsp)
  (if (or (null target-pair) (cador-string-value (cdr target-pair)))
      (constantly nil)
      (let* ((code (car target-pair)) (value (cdr target-pair)) (operators (%ss-operators op))
             (direction-p (and (realp code) (<= 210 code 219))))
        (cond
          ;; BricsCAD looks at nothing when the integer is given as a real (probe-selection-filters.lsp)
          ((and (floatp value) (realp code) (<= 60 code 99) (%bricscad-p)) (constantly t))
          ((and (group-code-equal-p code 38) (not (%bricscad-p)))
           (%report-elevation)
           (lambda (entity) (%elevation-satisfies-p entity (first operators) value)))
          (t (lambda (entity)
               (let ((values (%values-for-filter entity code)))
                 (when (%bricscad-p)
                   ;; the first of several, and no color that is not written
                   (setf values (unless (and (group-code-equal-p code 420) (null (%entity-group-value entity 420)))
                                  (and values (list (first values))))))
                 (some (lambda (actual)
                         (cond ((and (consp value) (consp actual))
                                (%coordinates-satisfy-p operators value actual direction-p))
                               ((or (consp value) (consp actual)
                                    (and (rest operators) (or (%bricscad-p) (notevery (lambda (one) (string= "*" one)) (rest operators)))))
                                nil)
                               (t (%ss-relational-satisfied-p (first operators) value actual))))
                       values))))))))

(defun %ss-group-node (opener sub-nodes)
  "A predicate combining SUB-NODES under the logical OPENER string."
  (cond
    ((string= opener "<AND")
     (lambda (entity) (every (lambda (n) (funcall n entity)) sub-nodes)))
    ((string= opener "<OR")
     (lambda (entity) (some (lambda (n) (funcall n entity)) sub-nodes)))
    ((string= opener "<XOR")
     (lambda (entity)
       (oddp (count-if (lambda (n) (funcall n entity)) sub-nodes))))
    ((string= opener "<NOT")
     (lambda (entity)
       (not (every (lambda (n) (funcall n entity)) sub-nodes))))
    (t (constantly nil))))

(defun %parse-ss-tests (pairs closer)
  "Parse PAIRS into a list of predicate closures until CLOSER (an
operator string like \"AND>\") is consumed, or the list ends. Returns
 (values NODES REMAINING-PAIRS)."
  (let ((nodes '()))
    (loop
      (when (null pairs)
        (return (values (nreverse nodes) nil)))
      (let* ((pair (first pairs))
             (op (let ((op (%ss-operator pair))) (and op (string-upcase op)))))
        ;; BricsCAD passes over blanks around an operator
        (when (and op (%bricscad-p) (member (string-trim " " op) *ss-relational-ops* :test #'string=))
          (setf op (string-trim " " op)))
        (cond
          ((and closer op (string= op closer))
           (return (values (nreverse nodes) (rest pairs))))
          ((and op (assoc op *ss-logical-openers* :test #'string=))
           (let ((sub-closer (cdr (assoc op *ss-logical-openers* :test #'string=))))
             (multiple-value-bind (sub-nodes rest)
                 (%parse-ss-tests (rest pairs) sub-closer)
               (push (%ss-group-node op sub-nodes) nodes)
               (setf pairs rest))))
          ((and op (every (lambda (one) (member one *ss-relational-ops* :test #'string=)) (%ss-operators op)))
           (push (%ss-relational-node op (second pairs)) nodes)
           (setf pairs (cddr pairs)))
          (op
           ;; Unknown / stray -4 operator (including an unmatched closer):
           ;; skip it rather than crash — vendor tolerates malformed tails.
           (setf pairs (rest pairs)))
          (t
           (push (%ss-plain-node pair) nodes)
           (setf pairs (rest pairs))))))))

(defun entity-matches-filter-p (entity filter)
  "True iff ENTITY satisfies the ssget FILTER list. Top-level tests
combine with AND. Malformed filters degrade to a partial match rather
than signalling (the builtin layer validates gross filter shape)."
  (or (null filter)
      (multiple-value-bind (nodes rest) (%parse-ss-tests filter nil)
        (declare (ignore rest))
        (every (lambda (node) (funcall node entity)) nodes))))

;;; --- Window / crossing geometry ---------------------------------------
;;;
;;; (ssget "_W" P1 P2) selects the entities lying ENTIRELY inside the
;;; rectangle P1-P2, (ssget "_C" P1 P2) those INSIDE OR CROSSING it -- an
;;; entity crossing a boundary with no vertex inside included
;;; (ssget-crossing-selection-unsupported). The rectangle is taken in the XY
;;; plane of the WCS: cador has no view. The points are given in the current
;;; UCS (probe-ucs-command-3.lsp, 2026-12-24).
;;; SPEC-UNCERTAIN: the vendors' view-dependent behaviour (an entity off
;;; screen) is not modelled.
;;;
;;; Exact for LINE, LWPOLYLINE (straight segments; a bulge is taken as its
;;; chord), CIRCLE, ARC (sampled), POINT; solids, surfaces, regions and faces
;;; go by their edges and isolines (solid-picks.lisp); the other kinds use the entity's
;;; conservative bounding box (%ENTITY-BOUNDING-BOX), so a crossing may
;;; over-select one whose box, not its ink, meets the rectangle.

(defun %ss-num (x) (coerce x 'double-float))

(defun %ss-rect (p1 p2)
  "(XMIN YMIN XMAX YMAX) of the rectangle with corners P1 and P2."
  (let ((x1 (%ss-num (first p1))) (y1 (%ss-num (second p1)))
        (x2 (%ss-num (first p2))) (y2 (%ss-num (second p2))))
    (list (min x1 x2) (min y1 y2) (max x1 x2) (max y1 y2))))

(defun %ss-in-rect-p (x y rect)
  (destructuring-bind (x0 y0 x1 y1) rect
    (and (<= x0 x x1) (<= y0 y y1))))

(defun %ss-segment-meets-rect-p (ax ay bx by rect)
  "True when the segment A-B has a point in RECT (Liang-Barsky clipping)."
  (destructuring-bind (x0 y0 x1 y1) rect
    (let ((dx (- bx ax)) (dy (- by ay)) (t0 0d0) (t1 1d0))
      (flet ((clip (p q)
               ;; p * t <= q
               (cond ((zerop p) (>= q 0))
                     (t (let ((r (/ q p)))
                          (if (< p 0)
                              (when (<= r t1) (setf t0 (max t0 r)) t)
                              (when (>= r t0) (setf t1 (min t1 r)) t)))))))
        (and (clip (- dx) (- ax x0))
             (clip dx (- x1 ax))
             (clip (- dy) (- ay y0))
             (clip dy (- y1 ay))
             (<= t0 t1))))))

(defun %ss-polyline-meets-rect-p (points closed rect)
  (loop for (a b) on (if (and closed (cddr points))
                         (append points (list (first points)))
                         points)
        while b
        thereis (%ss-segment-meets-rect-p (first a) (second a) (first b) (second b) rect)))

(defun %ss-circle-meets-rect-p (cx cy r rect)
  "True when the CIRCLE (the curve, not the disk) has a point in RECT: the
rectangle's nearest point is within R of the centre, and its farthest
corner is not strictly inside the circle (else the rectangle sits inside
the circle, touching no part of the curve)."
  (destructuring-bind (x0 y0 x1 y1) rect
    (let* ((nx (max x0 (min cx x1))) (ny (max y0 (min cy y1)))
           (near (sqrt (+ (expt (- nx cx) 2) (expt (- ny cy) 2))))
           (far (sqrt (+ (expt (max (abs (- x0 cx)) (abs (- x1 cx))) 2)
                         (expt (max (abs (- y0 cy)) (abs (- y1 cy))) 2)))))
      (and (<= near r) (>= far r)))))

(defun %ss-arc-points (cx cy r a0 a1 &optional (steps 64))
  "Points along the counter-clockwise arc from A0 to A1 (radians)."
  (let ((sweep (let ((s (- a1 a0))) (if (<= s 0) (+ s (* 2 pi)) s))))
    (loop for i from 0 to steps
          for a = (+ a0 (* sweep (/ i steps)))
          collect (list (+ cx (* r (cos a))) (+ cy (* r (sin a)))))))

(defun %ss-xy (point) (list (%ss-num (first point)) (%ss-num (second point))))

(defun %ss-lwpolyline-points (entity)
  (loop for pair in (entity-handle-data entity)
        when (and (consp pair) (group-code-equal-p (car pair) 10) (consp (cdr pair)))
          collect (%ss-xy (cdr pair))))

(defun %ss-entity-outline (entity)
  "(values POINTS CLOSED) tracing ENTITY's ink as a polyline, or NIL for a
kind with no exact outline here (the bounding box is used for it)."
  (case (entity-handle-kind entity)
    (:line (let ((a (%entity-group-value entity 10)) (b (%entity-group-value entity 11)))
             (and a b (values (list (%ss-xy a) (%ss-xy b)) nil))))
    (:lwpolyline (values (%ss-lwpolyline-points entity)
                         (let ((flags (%entity-group-value entity 70)))
                           (and (integerp flags) (logtest flags 1)))))
    (:arc (let ((c (%entity-group-value entity 10)) (r (%entity-group-value entity 40))
                (a0 (%entity-group-value entity 50)) (a1 (%entity-group-value entity 51)))
            (and c (realp r) (realp a0) (realp a1)
                 (values (%ss-arc-points (%ss-num (first c)) (%ss-num (second c)) (%ss-num r)
                                         (%ss-num a0) (%ss-num a1))
                         nil))))
    (:point (let ((p (%entity-group-value entity 10))) (and p (values (list (%ss-xy p)) nil))))
    ((:ray :xline) (values (funcall '%long-segment entity) nil))
    (t nil)))

(defun %ss-entity-box (host entity)
  "ENTITY's (XMIN YMIN XMAX YMAX): exact for a CIRCLE, else from its outline,
else from %ENTITY-BOUNDING-BOX; NIL when it has no geometry."
  (if (eq (entity-handle-kind entity) :circle)
      (let ((c (%entity-group-value entity 10)) (r (%entity-group-value entity 40)))
        (and c (realp r)
             (let ((x (%ss-num (first c))) (y (%ss-num (second c))) (r (%ss-num r)))
               (list (- x r) (- y r) (+ x r) (+ y r)))))
      (let ((points (%ss-entity-outline entity)))
        (if points
            (list (reduce #'min points :key #'first) (reduce #'min points :key #'second)
                  (reduce #'max points :key #'first) (reduce #'max points :key #'second))
            (let ((box (ignore-errors (%entity-bounding-box host entity))))
              (and box (first box) (second box)
                   (list (%ss-num (first (first box))) (%ss-num (second (first box)))
                         (%ss-num (first (second box))) (%ss-num (second (second box))))))))))

(defun %ss-by-outline-p (entity)
  "Whether ENTITY is a flat curve in a plane that is not the one of the drawing, or a polyline with arcs."
  (and (member (entity-handle-kind entity) '(:circle :arc :lwpolyline))
       (or (let ((normal (%entity-group-value entity 210)))
             (and (consp normal) (not (and (zerop (first normal)) (zerop (second normal)) (plusp (third normal))))))
           (and (eq :lwpolyline (entity-handle-kind entity))
                (loop for pair in (entity-handle-data entity)
                      thereis (and (consp pair) (group-code-equal-p (car pair) 42) (realp (cdr pair)) (not (zerop (cdr pair)))))))))

(defun %ss-outline-test (function host entity rect)
  "FUNCTION, of the outline of ENTITY seen from above, and RECT."
  (destructuring-bind (x0 y0 x1 y1) rect
    (funcall function (funcall '%entity-outline host entity) (list x0 y0) (list x1 y1))))

(defun %ss-entity-inside-rect-p (host entity rect)
  "Window selection: ENTITY lies entirely inside RECT."
  (when (%ss-by-outline-p entity)
    (return-from %ss-entity-inside-rect-p (%ss-outline-test '%outline-in-window-p host entity rect)))
  (let ((box (%ss-entity-box host entity)))
    (and box
         (destructuring-bind (x0 y0 x1 y1) rect
           (destructuring-bind (bx0 by0 bx1 by1) box
             (and (<= x0 bx0) (<= bx1 x1) (<= y0 by0) (<= by1 y1)))))))

(defun %ss-entity-meets-rect-p (host entity rect)
  "Crossing selection: ENTITY has a point inside RECT or crosses its boundary."
  (when (%ss-by-outline-p entity)
    (return-from %ss-entity-meets-rect-p (%ss-outline-test '%outline-crosses-window-p host entity rect)))
  (if (eq (entity-handle-kind entity) :circle)
      (let ((c (%entity-group-value entity 10)) (r (%entity-group-value entity 40)))
        (and c (realp r)
             (%ss-circle-meets-rect-p (%ss-num (first c)) (%ss-num (second c)) (%ss-num r) rect)))
      (multiple-value-bind (points closed) (%ss-entity-outline entity)
        (cond ((rest points) (%ss-polyline-meets-rect-p points closed rect))
              (points (%ss-in-rect-p (first (first points)) (second (first points)) rect))
              ((eq :multileader (entity-handle-kind entity))
               (funcall '%multileader-meets-rect-p host entity rect))
              ((or (member (entity-handle-kind entity) (symbol-value '*kinds-in-parts*)) (funcall '%with-sides-p entity))
               (destructuring-bind (x0 y0 x1 y1) rect
                 (funcall '%shown-in-window-p host entity (list x0 y0) (list x1 y1))))
              (t (let ((box (%ss-entity-box host entity)))
                   (and box
                        (destructuring-bind (x0 y0 x1 y1) rect
                          (destructuring-bind (bx0 by0 bx1 by1) box
                            (and (<= bx0 x1) (<= x0 bx1) (<= by0 y1) (<= y0 by1)))))))))))

(defun %ss-whole-entity-p (entity)
  "Whether ENTITY is graphical and no part of another one: a selection never has a VERTEX, an ATTRIB or a SEQEND."
  (and (clautolisp.drawing:graphical-entity-p entity)
       (not (member (entity-handle-kind entity) '(:attrib :vertex :seqend)))))

(defun %ss-with-groups (host filter entities)
  "ENTITIES, with the others of their groups that FILTER takes."
  (remove-if-not (lambda (entity)
                   (or (null filter) (member entity entities) (entity-matches-filter-p entity filter)))
                 (funcall '%with-groups host entities)))

(defun %ss-picked (members method place)
  "MEMBERS as PICKSET-PICKED has them: all taken by METHOD at the same PLACE."
  (loop for entity in members collect (list* entity method place)))

(defun %ss-select-in-rect (host filter points method)
  "The pickset AP of the graphical main-space entities inside the rectangle of
the two POINTS (METHOD \"W\"), or meeting it, that FILTER takes, the newest first,
or NIL when there are none."
  (let ((matches '())
        (rect (%ss-rect (first points) (second points)))
        (predicate (if (equal method "W") #'%ss-entity-inside-rect-p #'%ss-entity-meets-rect-p))
        (place (funcall '%screen-place host)))
    (when place
      (let ((from (funcall place (first points))) (to (funcall place (second points))))
        (setf predicate (lambda (host entity rect)
                          (declare (ignore rect))
                          (funcall '%in-window-on-screen-p host entity from to place (not (equal method "W")))))))
    (dolist (handle (reverse (cador-creation-order host)))
      (let ((entity (gethash handle (cador-entities host))))
        (when (and entity (not (entity-handle-deleted-p entity))
                   (main-space-entity-p entity)
                   (%ss-whole-entity-p entity)
                   (or (null filter) (entity-matches-filter-p entity filter))
                   (funcall predicate host entity rect))
          (push entity matches))))
    (setf matches (%ss-with-groups host filter matches))
    (and matches
         (let ((set (make-pickset :members matches
                                  :picked (%ss-picked matches (if (equal method "W") 2 3)
                                                      (cons :rectangle points)))))
           (cador-register-pickset host set)
           (pickset->ap set)))))

;;; (ssget "_WP" POINTS), "_CP", "_F" and (ssget POINT): probe-ucs-command-3.lsp,
;;; AutoCAD 2022, BricsCAD V25.2 and V27.1, 2026-12-24. The newest is first, but
;;; along a fence on AutoCAD, where they come as the fence meets them.

(defun %ss-in-polygon-p (point polygon)
  "Whether the 2D POINT is in the closed chain of segments POLYGON."
  (let ((in nil) (x (first point)) (y (second point)))
    (loop for ((x0 y0) (x1 y1)) in polygon
          when (and (not (eq (> y0 y) (> y1 y)))
                    (< x (+ x0 (/ (* (- x1 x0) (- y y0)) (- y1 y0)))))
            do (setf in (not in)))
    in))

(defun %ss-segment-in-polygon-p (segment polygon)
  "Whether the segment is in the closed chain POLYGON, or on it, all along."
  (destructuring-bind (a b) segment
    (flet ((in-p (point)
             (or (%ss-in-polygon-p point polygon)
                 (loop for (p q) in polygon thereis (< (funcall '%point-segment-distance point p q) 1d-9))))
           (side (p q r) (- (* (- (first q) (first p)) (- (second r) (second p))) (* (- (second q) (second p)) (- (first r) (first p))))))
      (and (in-p a) (in-p b) (in-p (list (/ (+ (first a) (first b)) 2) (/ (+ (second a) (second b)) 2)))
           (loop for (p q) in polygon
                 never (and (< (* (side p q a) (side p q b)) -1d-12) (< (* (side a b p) (side a b q)) -1d-12)))))))

(defun %ss-way-along (fence outline)
  "How far along the segments FENCE is the first one that meets OUTLINE, and where on it."
  (loop for (a b) in fence
        for index from 0
        for d = (%v- b a)
        for ways = (loop for (p q) in outline
                         when (funcall '%segments-intersect-p a b p q)
                           collect (let* ((e (%v- q p))
                                          (den (- (* (first d) (second e)) (* (second d) (first e))))
                                          (w (%v- p a)))
                                     (if (zerop den)
                                         0
                                         (/ (- (* (first w) (second e)) (* (second w) (first e)))
                                            den))))
        when ways return (+ index (reduce #'min ways))))

(defun %ss-places (host points)
  "The POINTS of the world as the screen has them."
  (mapcar (or (funcall '%screen-place host) #'%ss-xy) points))

(defun %ss-outline (host entity &optional letters)
  "The segments that the screen has of ENTITY; with LETTERS, those of its parts and not of the box around them."
  (let ((place (funcall '%screen-place host)))
    (cond (place (funcall '%segments-on-screen host entity place :letters letters))
          (letters (funcall '%shown-segments host entity))
          (t (funcall '%entity-outline host entity)))))

(defun %ss-chain-members (host entities points method)
  "Those of ENTITIES that METHOD -- \"WP\", \"CP\" or \"F\" -- takes with the POINTS, those of the screen."
  (let ((chain (loop for (a b) on (if (equal method "F") points (append points (list (first points))))
                     while b collect (list a b))))
    (flet ((meets-p (outline)
             (loop for (a b) in chain
                   thereis (loop for (p q) in outline
                                 thereis (funcall '%segments-intersect-p a b p q))))
           (inside-p (outline every)
             (funcall (if every #'every #'some)
                      (lambda (segment) (%ss-in-polygon-p (first segment) chain)) outline)))
      (remove-if-not (lambda (entity)
                       (let ((outline (%ss-outline host entity (and (not (equal method "WP"))
                                                                    (member (entity-handle-kind entity)
                                                                            (symbol-value '*kinds-in-parts*))))))
                         (cond ((null outline) nil)
                               ;; a bow that touches the polygon from within is in it, a line that ends there is not
                               ((and (equal method "WP") (member (entity-handle-kind entity) '(:circle :arc :ellipse)))
                                (every (lambda (segment) (%ss-segment-in-polygon-p segment chain)) outline))
                               ((equal method "WP") (and (inside-p outline t)
                                                         (not (meets-p outline))))
                               ((equal method "F") (meets-p outline))
                               (t (or (inside-p outline nil) (meets-p outline))))))
                     entities))))

(defun %ss-select-by-chain (host filter points method)
  "The pickset of METHOD -- \"WP\", \"CP\", \"F\", or NIL for a pick at the only point of POINTS."
  (let* ((entities (remove-if-not (lambda (entity)
                                    (or (null filter) (entity-matches-filter-p entity filter)))
                                  (funcall '%selectable-entities host)))
         (given (first points))
         (places (%ss-places host points))
         (points (mapcar #'%ss-xy points))
         (members
           (if (null method)
               (let ((picked (find-if (lambda (entity)
                                        (<= (funcall '%entity-point-distance host entity given)
                                            (symbol-value '*pick-tolerance*)))
                                      entities)))
                 (and picked (list picked)))
               (%ss-chain-members host entities places method))))
    (when (and (equal method "F") (rest members))
      (let* ((chain (loop for (a b) on places while b collect (list a b)))
             (along (stable-sort (reverse members) #'<
                                 :key (lambda (entity)
                                        (%ss-way-along chain (%ss-outline host entity))))))
        (unless (equal along members)
          (clautolisp.autolisp-runtime:report-vendor-divergence
           "result-order" "SSGET" "a fence" "along the fence" "the newest first")
          (unless (eq (ignore-errors (%current-product)) :bricscad)
            (setf members along)))))
    (setf members (%ss-with-groups host filter members))
    (and members
         (let ((set (make-pickset
                     :members members
                     :picked (cond ((null method) (%ss-picked members 1 (cons :point points)))
                                   ((equal method "F") (%ss-picked members 4 (cons :fence points)))
                                   (t (%ss-picked members (if (equal method "WP") 2 3)
                                                  (cons :polygon points)))))))
           (cador-register-pickset host set)
           (pickset->ap set)))))

(defun %ss-world-points (host points)
  "The POINTS given to SSGET, in the UCS, in the world."
  (let ((frame (funcall '%ucs-frame host)))
    (if (funcall '%world-frame-p frame)
        points
        (let ((motion (funcall '%frame-motion frame)))
          (mapcar (lambda (point) (funcall '%move-point motion (%3d point))) points)))))

;;; --- Method definitions ------------------------------------------

;;; (ssget "_A"), "_L" and "_P", measured 2026-12-23 on AutoCAD 2022, BricsCAD
;;; V25.2 and V27.1 (probe-catalogue-gaps-9.lsp):
;;;   - "_X" and "_A" give the newest entity first, over both spaces on AutoCAD,
;;;     model space then paper space on BricsCAD;
;;;   - "_A" takes what "_X" does but the entities on frozen layers; those on
;;;     layers that are off or locked, and in the other space, are taken;
;;;   - "_L" takes the last entity of the current space, on AutoCAD the last whose
;;;     layer is on and thawed; a filter that refuses it gives nil, not another;
;;;   - "_P" takes the last selection SSGET made, less what was erased since: "_X",
;;;     "_A", "_L" and "_P" itself make one, but not an SSGET that gave nil, and
;;;     SSADD does not change it.

(defun %ssget-method-p (string method)
  (member string (list method (concatenate 'string "_" method)) :test #'string-equal))

(defun %ss-layer-group (host entity code default)
  (let ((layer (cdr (assoc 8 (entity-handle-data entity)))))
    (or (and (stringp layer) (%layer-record-group host layer code)) default)))

(defun %ss-frozen-p (host entity)
  (logbitp 0 (%ss-layer-group host entity 70 0)))

(defun %ss-select-if (host filter predicate &optional all)
  "The pickset of the live graphical entities PREDICATE and FILTER take, NIL when
there are none; with ALL, but those on frozen layers. The newest is first, on both
products; BricsCAD puts those of paper space after those of model space."
  (let ((matches '()))
    (dolist (handle (reverse (cador-creation-order host)))
      (let ((entity (gethash handle (cador-entities host))))
        (when (and entity (not (entity-handle-deleted-p entity))
                   (funcall predicate entity)
                   (%ss-whole-entity-p entity)
                   (not (and all (%ss-frozen-p host entity)))
                   (or (null filter) (entity-matches-filter-p entity filter)))
          (push entity matches))))
    (let ((model-first (append (remove-if #'%ss-paper-space-entity-p matches)
                               (remove-if-not #'%ss-paper-space-entity-p matches))))
      (unless (equal model-first matches)
        (clautolisp.autolisp-runtime:report-vendor-divergence
         "result-order" "SSGET" "entities of both spaces"
         "the newest first" "those of model space first"))
      (when (eq (ignore-errors (%current-product)) :bricscad)
        (setf matches model-first)))
    (and matches
         (let ((set (make-pickset :members matches)))
           (cador-register-pickset host set)
           (pickset->ap set)))))

(defun %ss-paper-space-entity-p (entity)
  (or (%paper-block-name-p (entity-handle-block entity))
      (eql 1 (cdr (assoc 67 (entity-handle-data entity))))))

(defun %ss-last-entity (host visible-p)
  "The entity (ssget \"_L\") takes, or NIL (see above): with VISIBLE-P, AutoCAD's, the
newest one whose layer is neither frozen nor off."
  (flet ((value (name)
           (let ((cell (cador-sysvar host name))) (and cell (sysvar-cell-value cell)))))
    (progn
      (dolist (handle (cador-creation-order host))
        (let ((entity (gethash handle (cador-entities host))))
          (when (and entity (not (entity-handle-deleted-p entity))
                     (main-space-entity-p entity)
                     (%ss-whole-entity-p entity)
                     (%in-active-space-p host entity)
                     (or (not visible-p)
                         (not (or (%ss-frozen-p host entity)
                                  (minusp (%ss-layer-group host entity 62 7))))))
            (return entity)))))))

(defmethod host-ssget :around ((host cador) filter &key &allow-other-keys)
  (declare (ignore filter))
  (let ((selection (call-next-method)))
    (when selection
      (let ((set (ap->pickset host selection 'ssget)))
        (setf (cador-previous-selection host) (copy-list (pickset-members set))
              (cador-previous-picked host) (copy-list (pickset-picked set)))))
    selection))

(defun %ssget-mode-string-p (string)
  "True when STRING is a selection mode of SSGET, modelled here or not: a
method, options after colons (\"_X\", \"_:S\", \"_+.:E:S\"), or both."
  (let* ((text (string-left-trim "_.+" string))
         (colon (position #\: text))
         (method (string-right-trim "+." (subseq text 0 colon)))
         (options (and colon (uiop:split-string (subseq text (1+ colon)) :separator ":"))))
    (and (or (string= method "")
             (member method '("A" "B" "C" "CP" "F" "G" "I" "L" "M" "P" "W" "WP" "X")
                     :test #'string-equal))
         (every (lambda (option)
                  (member (string-right-trim "+." option)
                          '("A" "D" "E" "L" "N" "P" "R" "S" "T" "U" "V")
                          :test #'string-equal))
                options))))

(defun %ssget-several-letters-p (string)
  "Whether STRING is a word of several letters that starts with X, which AutoCAD
2022 takes for the mode X."
  (let ((word (string-left-trim "_" string)))
    (and (< 1 (length word))
         (char-equal #\X (char word 0))
         (every #'alpha-char-p word))))

(defmethod host-ssget ((host cador) filter &key mode points)
  ;; Phase-11 supported modes:
  ;;   "X" / "_X"     all entities, optionally filtered.
  ;;   nil            (interactive pick) — what is typed, when there is an
  ;;                  input (typed-input.lisp: %SSGET-BY-HAND); without one
  ;;                  signals UNAVAILABLE-IN-HEADLESS-CONTEXT, code
  ;;                  :host-unavailable-headless (D1 §15). A design
  ;;                  boundary of a headless host, not a gap.
  ;; Other modes (window, crossing, fence, last, previous, etc.)
  ;; signal :unsupported-ssget-mode for now.
  (let ((mode-string (and mode (cador-string-value mode))))
    (when (and mode-string
               (or (string= mode-string "")
                   (not (%ssget-mode-string-p mode-string))))
      (if (%ssget-several-letters-p mode-string)
          (clautolisp.autolisp-runtime:report-vendor-divergence
           "unknown-mode" "SSGET" "a word that starts with X" "the mode X" "nil")
          (clautolisp.autolisp-runtime:report-vendor-divergence
           "unknown-mode" "SSGET" "a string that is no mode" "an error" "nil")))
    (when points
      (unless (every (lambda (p) (and (consp p) (realp (first p)) (consp (rest p)) (realp (second p))))
                     points)
        (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
         :invalid-ssget-arguments "SSGET ~@[~S ~]needs points, got ~S." mode-string points))
      (setf points (%ss-world-points host points)))
    (cond
      ((and points (null mode-string))
       (%ss-select-by-chain host filter points nil))
      ((and points (find-if (lambda (method) (%ssget-method-p mode-string method)) '("WP" "CP" "F")))
       (%ss-select-by-chain host filter points (string-upcase (string-left-trim "_" mode-string))))
      ;; Inside a LISP command run by COMMAND, the selection comes from
      ;; COMMAND's remaining input, up to its RETURN (as on the vendors).
      ((and (null mode-string) (cador-pending-input host))
       (multiple-value-bind (entities rest)
           (%command-selection host (cador-pending-input host))
         (setf (cador-pending-input host) rest)
         (let ((members (remove-if-not (lambda (e) (or (null filter)
                                                       (entity-matches-filter-p e filter)))
                                       entities)))
           (and members
                (let ((set (make-pickset :members members)))
                  (cador-register-pickset host set)
                  (pickset->ap set))))))
      ((or (null mode-string) (funcall '%by-hand-options mode-string))
       (funcall '%ssget-by-hand host filter (funcall '%by-hand-options mode-string)))
      ((or (string-equal mode-string "X")
           (string-equal mode-string "_X")
           ;; AutoCAD 2022 takes "XX" and "_XL" for "X"
           (and (eq (ignore-errors (%current-product)) :autocad)
                (%ssget-several-letters-p mode-string)))
       ;; Only graphical entities of model and paper space, as on the vendors:
       ;; no dictionary or xrecord, nor what a block definition holds.
       (%ss-select-if host filter #'main-space-entity-p))
      ;; What follows down to the modes that cador lacks: known modes.
      ((or (string-equal mode-string "I")
           (string-equal mode-string "_I"))
       ;; Implied (pickfirst) selection — the read side of sssetfirst's
       ;; storage. It is passive: no pointer, no geometry, no prompt, and
       ;; it never signals (ssget-implied-selection-not-graphical.issue).
       ;;   - PICKFIRST 0 suppresses it regardless of what is stored.
       ;;   - The stored set is *consumed* on read (vendor parity, pjb
       ;;     decision): a second (ssget "_I") without an intervening
       ;;     sssetfirst returns nil.
       ;;   - A FILTER applies the shared "_X" grammar to that set.
       (let ((pf (cador-pickfirst host))
             (cell (cador-sysvar host "PICKFIRST")))
         (cond
           ((and cell (eql 0 (sysvar-cell-value cell))) nil)
           ((null pf) nil)
           (t
            (let ((matches '()))
              (dolist (entity (pickset-members pf))
                (when (and entity (not (entity-handle-deleted-p entity))
                           (%ss-whole-entity-p entity)
                           (or (null filter)
                               (entity-matches-filter-p entity filter)))
                  (push entity matches)))
              ;; Consume-on-read: taking the implied set clears it.
              (setf (cador-pickfirst host) nil)
              (let ((set (make-pickset :picked (%ss-picked matches 6 '())
                                       :members (nreverse matches))))
                (and (pickset-members set)
                     (progn (cador-register-pickset host set)
                            (pickset->ap set)))))))))
      ((member mode-string '("W" "_W" "C" "_C") :test #'string-equal)
       ;; Window / crossing over the rectangle POINTS (two corners).
       (unless (and (= (length points) 2)
                    (every (lambda (p) (and (consp p) (realp (first p)) (realp (second p))))
                           points))
         (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
          :invalid-ssget-arguments
          "SSGET ~S needs two corner points, got ~S." mode-string points))
       (%ss-select-in-rect host filter points (string-upcase (string-left-trim "_" mode-string))))
      ((%ssget-method-p mode-string "A")
       (%ss-select-if host filter #'main-space-entity-p :all))
      ((%ssget-method-p mode-string "P")
       (let ((members (remove-if-not (lambda (entity)
                                       (and (not (entity-handle-deleted-p entity))
                                            (or (null filter)
                                                (entity-matches-filter-p entity filter))))
                                     (cador-previous-selection host))))
         (and members
              (let ((set (make-pickset :members (copy-list members)
                                       :picked (copy-list (cador-previous-picked host)))))
                (cador-register-pickset host set)
                (pickset->ap set)))))
      ((%ssget-method-p mode-string "L")
       (let* ((shown (%ss-last-entity host t))
              (newest (%ss-last-entity host nil))
              (entity (if (eq (ignore-errors (%current-product)) :autocad) shown newest)))
         (flet ((matching (entity)
                  (and entity
                       (or (null filter) (entity-matches-filter-p entity filter))
                       entity)))
           (unless (eq (matching shown) (matching newest))
             (clautolisp.autolisp-runtime:report-vendor-divergence
              "host-answer" "SSGET"
              "the mode L when the newest entity is on a layer frozen or off"
              "the newest one that shows" "the newest one")))
         (and entity
              (or (null filter) (entity-matches-filter-p entity filter))
              (let ((set (make-pickset :members (list entity))))
                (cador-register-pickset host set)
                (pickset->ap set)))))
      ((and (eq (ignore-errors (%current-product)) :bricscad) (string= mode-string ""))
       nil)
      ((not (%ssget-mode-string-p mode-string))
       ;; No mode of SSGET at all: nil on BricsCAD V25 / V26, an error leaving
       ;; ERRNO 98 on AutoCAD 2022 (catalogue case 312).
       (if (eq (ignore-errors (%current-product)) :bricscad)
           nil
           (clautolisp.autolisp-runtime:signal-autolisp-runtime-error-errno
            98 :invalid-ssget-mode
            "SSGET has no mode ~S." mode-string)))
      (t
       (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
        :unsupported-ssget-mode
        "cador does not yet support ssget mode ~S; accepted modes are ~{~S~^, ~}."
        mode-string '("_X" "_A" "_I" "_L" "_P" "_W" "_C" "_WP" "_CP" "_F"))))))

(defun %entity-for-a-set (host handle)
  "The entity of HANDLE, erased or not: a set takes both, and ENTDEL brings the erased ones back from it (AutoCAD 2022,
BricsCAD V25, V26 and V27: probes/sunset/probe-express-drawing.lsp)."
  (safe-find-entity (cador-active-drawing host) handle :include-deleted t))

(defmethod host-ssadd ((host cador) ap ename)
  ;; (ssadd)        — create a new empty pickset (handled via the
  ;;                  builtin's optional args).
  ;; (ssadd ENAME)  — create a new pickset containing one entity.
  ;; (ssadd ENAME PICKSET) — add ENAME to PICKSET, returning the
  ;;                          updated pickset (or PICKSET unchanged
  ;;                          if ENAME already a member).
  (cond
    ((and (null ap) (null ename))
     ;; (ssadd) -> empty pickset.
     (let ((set (make-pickset)))
       (cador-register-pickset host set)
       (pickset->ap set)))
    ((null ap)
     (let* ((handle (clautolisp.autolisp-runtime:autolisp-ename-value ename))
            (entity (%entity-for-a-set host handle))
            (set (make-pickset :members (and entity (list entity)))))
       (cador-register-pickset host set)
       (pickset->ap set)))
    (t
     (let* ((set (ap->pickset host ap 'ssadd))
            (handle (clautolisp.autolisp-runtime:autolisp-ename-value ename))
            (entity (%entity-for-a-set host handle)))
       (when (and entity (not (member entity (pickset-members set))))
         (setf (pickset-members set)
               (append (pickset-members set) (list entity))))
       ap))))

(defmethod host-forget-previous-selection ((host cador))
  (setf (cador-previous-selection host) '() (cador-previous-picked host) '()))

(defmethod host-set-dbmod ((host cador) value)
  (let ((drawing (cador-active-drawing host)))
    (when drawing (setf (clautolisp.drawing:drawing-dbmod drawing) value))))

(defmethod host-ssdel ((host cador) ap ename)
  (let* ((set (ap->pickset host ap 'ssdel))
         (handle (clautolisp.autolisp-runtime:autolisp-ename-value ename))
         (entity (%entity-for-a-set host handle)))
    (cond
      ((and entity (member entity (pickset-members set)))
       (setf (pickset-members set) (remove entity (pickset-members set))
             (pickset-picked set) (remove entity (pickset-picked set) :key #'first))
       ap)
      (t nil))))

(defmethod host-ssname ((host cador) ap index)
  (let* ((set (ap->pickset host ap 'ssname))
         (i (cond
              ((integerp index) index)
              (t
               (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
                :invalid-number-argument
                "ssname expects an integer index, got ~S."
                index))))
         (members (pickset-members set)))
    (cond
      ((or (minusp i) (>= i (length members))) nil)
      (t
       (let ((entity (nth i members)))
         (handle->ename host (entity-handle-id entity)))))))

(defmethod host-sslength ((host cador) ap)
  (length (pickset-members (ap->pickset host ap 'sslength))))

(defmethod host-ssmemb ((host cador) ap ename)
  (let* ((set (ap->pickset host ap 'ssmemb))
         (handle (clautolisp.autolisp-runtime:autolisp-ename-value ename))
         (entity (%entity-for-a-set host handle)))
    (and entity (member entity (pickset-members set)) ename)))

(defmethod host-ssgetfirst ((host cador))
  ;; AutoLISP returns a list of (grip-set . pickset). cador has
  ;; no grip semantics; we model it as (nil . PICKSET).
  (let ((current (cador-pickfirst host)))
    (and current
         (list nil (pickset->ap current)))))

(defmethod host-sssetfirst ((host cador) ap)
  (cond
    ((null ap)
     (setf (cador-pickfirst host) nil)
     nil)
    (t
     (let ((set (ap->pickset host ap 'sssetfirst)))
       (setf (cador-pickfirst host) set)
       ap))))
