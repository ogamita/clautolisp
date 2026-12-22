(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

;;; --- Phase 11: selection sets, tables, sysvars on cador --------

(defun ent-of (handle) (cdr (first handle)))

(defun seed-three-lines (mock)
  ;; Supply the vendor-required geometry codes so ENTMAKE's family
  ;; validation accepts these entities (LINE needs 10/11; CIRCLE 10/40).
  (let ((a (host-entmake mock (list (cons 0 "LINE") (cons 8 "L1")
                                    (cons 10 '(0.0d0 0.0d0 0.0d0))
                                    (cons 11 '(1.0d0 1.0d0 0.0d0)))))
        (b (host-entmake mock (list (cons 0 "LINE") (cons 8 "L2")
                                    (cons 10 '(0.0d0 0.0d0 0.0d0))
                                    (cons 11 '(2.0d0 2.0d0 0.0d0)))))
        (c (host-entmake mock (list (cons 0 "CIRCLE") (cons 8 "L1")
                                    (cons 10 '(0.0d0 0.0d0 0.0d0))
                                    (cons 40 1.0d0)))))
    (values (ent-of a) (ent-of b) (ent-of c))))

;;; ssget -----------------------------------------------------------

(test ssget-x-without-filter-returns-pickset-of-all-entities
  (let ((mock (make-cador)))
    (multiple-value-bind (a b c) (seed-three-lines mock)
      (declare (ignore a b c))
      (let ((set (host-ssget mock nil :mode (clautolisp.autolisp-runtime:make-autolisp-string "X"))))
        (is (typep set 'clautolisp.autolisp-runtime:autolisp-pickset))
        (is (eql 3 (host-sslength mock set)))))))

(test ssget-x-with-type-filter-returns-only-matches
  (let ((mock (make-cador)))
    (seed-three-lines mock)
    (let ((set (host-ssget mock '((0 . "LINE"))
                                :mode (clautolisp.autolisp-runtime:make-autolisp-string "X"))))
      (is (eql 2 (host-sslength mock set))))))

(test ssget-x-with-layer-filter-honours-string-match
  (let ((mock (make-cador)))
    (seed-three-lines mock)
    (let ((set (host-ssget mock '((8 . "L1"))
                                :mode (clautolisp.autolisp-runtime:make-autolisp-string "X"))))
      (is (eql 2 (host-sslength mock set))))))

;;; ssget "_I" — implied / pickfirst selection
;;; (ssget-implied-selection-not-graphical.issue)

(defun al-mode (s) (clautolisp.autolisp-runtime:make-autolisp-string s))

(test ssget-implied-empty-returns-nil
  "With nothing implied, (ssget \"_I\") returns nil and never signals."
  (let ((mock (make-cador)))
    (seed-three-lines mock)
    (is (null (host-ssget mock nil :mode (al-mode "_I"))))
    ;; the localized bare "I" is the same passive mode
    (is (null (host-ssget mock nil :mode (al-mode "I"))))))

(test ssget-implied-returns-the-pickfirst-set
  "(sssetfirst nil js) then (ssget \"_I\") returns that set's membership."
  (let ((mock (make-cador)))
    (seed-three-lines mock)
    (host-sssetfirst mock (host-ssget mock nil :mode (al-mode "X")))
    (let ((set (host-ssget mock nil :mode (al-mode "_I"))))
      (is (typep set 'clautolisp.autolisp-runtime:autolisp-pickset))
      (is (eql 3 (host-sslength mock set))))))

(test ssget-implied-applies-the-shared-filter-grammar
  "(ssget \"_I\" filter) filters the implied set with the \"_X\" grammar."
  (let ((mock (make-cador)))
    (seed-three-lines mock)
    (host-sssetfirst mock (host-ssget mock nil :mode (al-mode "X")))
    (let ((set (host-ssget mock '((0 . "LINE")) :mode (al-mode "_I"))))
      (is (eql 2 (host-sslength mock set))))))

(test ssget-implied-honours-pickfirst-sysvar-zero
  "PICKFIRST 0 suppresses the implied selection regardless of storage."
  (let ((mock (make-cador)))
    (seed-three-lines mock)
    (host-sssetfirst mock (host-ssget mock nil :mode (al-mode "X")))
    (host-setvar mock (al-mode "PICKFIRST") 0)
    (is (null (host-ssget mock nil :mode (al-mode "_I"))))))

(test ssget-implied-is-consumed-on-read
  "Consume-on-read: the first (ssget \"_I\") returns the set, the second
returns nil without an intervening sssetfirst (vendor parity)."
  (let ((mock (make-cador)))
    (seed-three-lines mock)
    (host-sssetfirst mock (host-ssget mock nil :mode (al-mode "X")))
    (is (eql 3 (host-sslength mock (host-ssget mock nil :mode (al-mode "_I")))))
    (is (null (host-ssget mock nil :mode (al-mode "_I"))))))

;;; ssget "_W" / "_C" -- window and crossing over a rectangle
;;; (ssget-crossing-selection-unsupported)

(defun seed-window-crossing (mock)
  "Entities around the rectangle (0,0)-(10,10), each named by what it tests:
returns an alist (NAME . ENAME)."
  (flet ((make (name data) (cons name (ent-of (host-entmake mock data)))))
    (list
     (make :line-inside '((0 . "LINE") (10 1.0d0 1.0d0 0.0d0) (11 2.0d0 2.0d0 0.0d0)))
     ;; through the rectangle, neither endpoint inside
     (make :line-through '((0 . "LINE") (10 -5.0d0 5.0d0 0.0d0) (11 15.0d0 5.0d0 0.0d0)))
     (make :line-outside '((0 . "LINE") (10 20.0d0 20.0d0 0.0d0) (11 30.0d0 30.0d0 0.0d0)))
     (make :circle-inside '((0 . "CIRCLE") (10 5.0d0 5.0d0 0.0d0) (40 . 1.0d0)))
     ;; its curve crosses the right edge
     (make :circle-crossing '((0 . "CIRCLE") (10 10.0d0 5.0d0 0.0d0) (40 . 2.0d0)))
     ;; encloses the whole rectangle: its CURVE never enters it
     (make :circle-around '((0 . "CIRCLE") (10 5.0d0 5.0d0 0.0d0) (40 . 50.0d0)))
     ;; arc of radius 3 about the origin from -45 to +45 degrees: its upper
     ;; half (2.12, 2.12) is inside, its lower half below y = 0 is not
     (make :arc-partly '((0 . "ARC") (100 . "AcDbEntity") (100 . "AcDbCircle")
                         (10 0.0d0 0.0d0 0.0d0) (40 . 3.0d0)
                         (100 . "AcDbArc") (50 . 5.497787143782138d0) (51 . 0.7853981633974483d0)))
     ;; a closed square around the rectangle: no vertex, no edge inside
     (make :square-around '((0 . "LWPOLYLINE") (100 . "AcDbEntity") (100 . "AcDbPolyline")
                            (90 . 4) (70 . 1)
                            (10 -1.0d0 -1.0d0) (10 11.0d0 -1.0d0)
                            (10 11.0d0 11.0d0) (10 -1.0d0 11.0d0))))))

(defun selected-names (mock set seeded)
  "The NAMEs of SEEDED whose ename is in the pickset SET, sorted."
  (sort (loop for (name . ename) in seeded
              when (and set (host-ssmemb mock set ename))
                collect name)
        #'string< :key #'symbol-name))

(test ssget-window-selects-entities-entirely-inside
  (let* ((mock (make-cador))
         (seeded (seed-window-crossing mock))
         (set (host-ssget mock nil :mode (al-mode "_W")
                                   :points '((0.0d0 0.0d0 0.0d0) (10.0d0 10.0d0 0.0d0)))))
    (is (equal '(:circle-inside :line-inside) (selected-names mock set seeded)))))

(test ssget-crossing-selects-inside-and-crossing-entities
  "Crossing: inside or crossing the boundary -- a line through the rectangle
with no endpoint inside included; a circle ENCLOSING the rectangle and a
square polyline around it excluded (their ink never enters it)."
  (let* ((mock (make-cador))
         (seeded (seed-window-crossing mock))
         (set (host-ssget mock nil :mode (al-mode "_C")
                                   :points '((0.0d0 0.0d0 0.0d0) (10.0d0 10.0d0 0.0d0)))))
    (is (equal '(:arc-partly :circle-crossing :circle-inside :line-inside :line-through)
               (selected-names mock set seeded)))
    ;; the corners in either order, and the bare "C" spelling
    (let ((swapped (host-ssget mock nil :mode (al-mode "C")
                                        :points '((10.0d0 10.0d0 0.0d0) (0.0d0 0.0d0 0.0d0)))))
      (is (equal (selected-names mock set seeded) (selected-names mock swapped seeded))))))

(test ssget-crossing-applies-the-filter-and-may-select-nothing
  (let* ((mock (make-cador))
         (seeded (seed-window-crossing mock)))
    (is (equal '(:line-inside :line-through)
               (selected-names mock
                               (host-ssget mock '((0 . "LINE")) :mode (al-mode "_C")
                                           :points '((0.0d0 0.0d0) (10.0d0 10.0d0)))
                               seeded)))
    ;; nothing in that rectangle: nil, not an empty set
    (is (null (host-ssget mock nil :mode (al-mode "_C")
                          :points '((100.0d0 100.0d0) (101.0d0 101.0d0)))))))

(test ssget-window-or-crossing-without-two-points-signals
  (let ((mock (make-cador)))
    (seed-window-crossing mock)
    (is (typep (handler-case
                   (progn (host-ssget mock nil :mode (al-mode "_C") :points '((0.0d0 0.0d0)))
                          nil)
                 (clautolisp.autolisp-runtime:autolisp-runtime-error (c) c))
               'clautolisp.autolisp-runtime:autolisp-runtime-error))))

;;; ssget "_F" / "_WP" / "_CP" -- fence and polygon selection.  The
;;; rectangle fixture SEED-WINDOW-CROSSING doubles as the polygon fixture:
;;; a polygon tracing the rectangle must agree with "_W"/"_C", and a
;;; polygon with a diagonal edge must differ from any bounding box.

(test ssget-window-polygon-matches-the-rectangle-of-window
  "A WP polygon tracing the rectangle (0,0)-(10,10) selects exactly what
ssget _W does: the entities lying entirely inside it."
  (let* ((mock (make-cador))
         (seeded (seed-window-crossing mock))
         (set (host-ssget mock nil :mode (al-mode "_WP")
                          :points '((0.0d0 0.0d0) (10.0d0 0.0d0)
                                    (10.0d0 10.0d0) (0.0d0 10.0d0)))))
    (is (equal '(:circle-inside :line-inside) (selected-names mock set seeded)))))

(test ssget-crossing-polygon-matches-the-rectangle-of-crossing
  "A CP polygon tracing the rectangle agrees with ssget _C: inside or
crossing, so the enclosing circle and surrounding square stay excluded."
  (let* ((mock (make-cador))
         (seeded (seed-window-crossing mock))
         (set (host-ssget mock nil :mode (al-mode "_CP")
                          :points '((0.0d0 0.0d0) (10.0d0 0.0d0)
                                    (10.0d0 10.0d0) (0.0d0 10.0d0)))))
    (is (equal '(:arc-partly :circle-crossing :circle-inside :line-inside :line-through)
               (selected-names mock set seeded)))))

(test ssget-crossing-polygon-respects-a-diagonal-edge
  "A triangle (0,0)-(12,0)-(0,12) has a diagonal hypotenuse no bounding box
has: the crossing circle at (10,5) r2, selected by the rectangle, now lies
beyond the hypotenuse and is excluded, while the lines through the area
stay selected.  This proves genuine point-in-polygon geometry, not a bbox."
  (let* ((mock (make-cador))
         (seeded (seed-window-crossing mock))
         (names (selected-names mock
                 (host-ssget mock nil :mode (al-mode "_CP")
                             :points '((0.0d0 0.0d0) (12.0d0 0.0d0) (0.0d0 12.0d0)))
                 seeded)))
    (is (null (member :circle-crossing names)))
    (is (member :line-inside names))
    (is (member :line-through names))))

(test ssget-fence-selects-entities-its-line-crosses
  "A vertical fence x=5 crosses the line spanning the area and the small
circle centred on it, but not the line wholly off to the side (x in 1..2)
nor the crossing circle at x=10."
  (let* ((mock (make-cador))
         (seeded (seed-window-crossing mock))
         (names (selected-names mock
                 (host-ssget mock nil :mode (al-mode "_F")
                             :points '((5.0d0 -5.0d0) (5.0d0 15.0d0)))
                 seeded)))
    (is (member :line-through names))
    (is (member :circle-inside names))
    (is (null (member :line-inside names)))
    (is (null (member :circle-crossing names)))))

(test ssget-polygon-without-enough-points-signals
  "WP/CP need at least three points; two is a runtime error, as _W/_C need
exactly two."
  (let ((mock (make-cador)))
    (seed-window-crossing mock)
    (is (typep (handler-case
                   (progn (host-ssget mock nil :mode (al-mode "_WP")
                                      :points '((0.0d0 0.0d0) (10.0d0 10.0d0)))
                          nil)
                 (clautolisp.autolisp-runtime:autolisp-runtime-error (c) c))
               'clautolisp.autolisp-runtime:autolisp-runtime-error))))

(test ssget-x-with-comma-alternation-matches-any
  (let ((mock (make-cador)))
    (seed-three-lines mock)
    (let ((set (host-ssget mock '((0 . "LINE,CIRCLE"))
                                :mode (clautolisp.autolisp-runtime:make-autolisp-string "X"))))
      (is (eql 3 (host-sslength mock set))))))

(test ssget-x-with-wildcard-matches-prefix
  (let ((mock (make-cador)))
    (seed-three-lines mock)
    (let ((set (host-ssget mock '((8 . "L*"))
                                :mode (clautolisp.autolisp-runtime:make-autolisp-string "X"))))
      (is (eql 3 (host-sslength mock set))))))

(test ssget-empty-result-returns-nil
  (let ((mock (make-cador)))
    (seed-three-lines mock)
    (let ((set (host-ssget mock '((0 . "ARC"))
                                :mode (clautolisp.autolisp-runtime:make-autolisp-string "X"))))
      (is (null set)))))

(test ssget-without-mode-is-unavailable-headless
  ;; An interactive pick needs a pointer: a DESIGN BOUNDARY of a headless host,
  ;; graded UNAVAILABLE-IN-HEADLESS-CONTEXT (D1 §15) -- it used to reuse
  ;; :host-not-supported, which told a test nothing about why.
  (let ((mock (make-cador))
        (signalled nil))
    (handler-case (host-ssget mock nil)
      (clautolisp.autolisp-runtime:unavailable-in-headless-context (condition)
        (setf signalled t)
        (is (eq :host-unavailable-headless (autolisp-runtime-error-code condition)))
        (is (typep condition 'clautolisp.autolisp-runtime:host-error))))
    (is (eq t signalled))))

(test ssget-with-unsupported-mode-signals
  ;; "ZZ" is not a mode cador implements (it was "L" before Last/Previous landed).
  (let ((mock (make-cador)))
    (handler-case (host-ssget mock nil :mode (clautolisp.autolisp-runtime:make-autolisp-string "ZZ"))
      (autolisp-runtime-error (condition)
        (is (eq :unsupported-ssget-mode
                (autolisp-runtime-error-code condition)))))))

;;; ssget "_L" (Last) and "_P" (Previous) -- ssget-previous-and-last (slice 3f)

(test ssget-last-selects-the-newest-entity
  (let ((mock (make-cador)))
    (seed-three-lines mock)
    (let ((set (host-ssget mock nil :mode (al-mode "_L"))))
      (is (eql 1 (host-sslength mock set)))
      (is (host-ssmemb mock set (host-entlast mock))))))

(test ssget-previous-returns-the-last-selection-set
  ;; seed-three-lines makes two LINEs and one CIRCLE (three entities).
  (let ((mock (make-cador)))
    (seed-three-lines mock)
    ;; nothing selected yet -> Previous is nil
    (is (null (host-ssget mock nil :mode (al-mode "_P"))))
    ;; select all three; that becomes the previous set
    (host-ssget mock nil :mode (al-mode "X"))
    (is (eql 3 (host-sslength mock (host-ssget mock nil :mode (al-mode "_P")))))
    ;; reading Previous does not consume it -- a second read returns it again
    (is (eql 3 (host-sslength mock (host-ssget mock nil :mode (al-mode "_P")))))
    ;; a filter narrows the returned set (two of the three are LINEs) without
    ;; changing the stored previous
    (is (eql 2 (host-sslength mock (host-ssget mock '((0 . "LINE")) :mode (al-mode "_P")))))
    (is (eql 3 (host-sslength mock (host-ssget mock nil :mode (al-mode "_P")))))))

;;; ssget filter grammar: -4 relational / logical, -3 xdata ---------

(defun ss-x (mock filter)
  "Run (ssget \"X\" FILTER) on MOCK and return its member count (0 when
the result is nil)."
  (let ((set (host-ssget mock filter
                         :mode (clautolisp.autolisp-runtime:make-autolisp-string "X"))))
    (if set (host-sslength mock set) 0)))

(defun seed-mixed (mock)
  "Three LINEs with colour (62) 1/2/3 on layers WALL/WALL/DOOR, plus a
CIRCLE with xdata under application MYAPP."
  (host-entmake mock (list (cons 0 "LINE") (cons 8 "WALL") (cons 62 1)
                           (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(1.0d0 0.0d0 0.0d0))))
  (host-entmake mock (list (cons 0 "LINE") (cons 8 "WALL") (cons 62 2)
                           (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(2.0d0 0.0d0 0.0d0))))
  (host-entmake mock (list (cons 0 "LINE") (cons 8 "DOOR") (cons 62 3)
                           (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(3.0d0 0.0d0 0.0d0))))
  (let ((c (host-entmakex mock (list (cons 0 "CIRCLE") (cons 8 "DOOR")
                                     (cons 10 '(5.0d0 5.0d0 0.0d0)) (cons 40 1.0d0)))))
    (host-regapp mock (clautolisp.autolisp-runtime:make-autolisp-string "MYAPP"))
    ;; entmod the vendor way: append xdata to the full entget list so no
    ;; ordinary group code (here the layer 8) is dropped.
    (host-entmod mock (append (host-entget mock c)
                              (list (list -3 (list "MYAPP" (cons 1000 "tag")
                                                   (cons 1070 7))))))
    c))

(test ssget-comma-layer-list-matches-any
  (let ((mock (make-cador)))
    (seed-mixed mock)
    (is (= 2 (ss-x mock '((0 . "LINE") (8 . "WALL,SLAB")))))
    (is (= 4 (ss-x mock '((8 . "WALL,DOOR")))))))

(test ssget-or-logical-operator
  (let ((mock (make-cador)))
    (seed-mixed mock)
    ;; colour 1 OR colour 3 -> two LINEs
    (is (= 2 (ss-x mock (list (cons 0 "LINE")
                              (cons -4 "<OR") (cons 62 1) (cons 62 3)
                              (cons -4 "OR>")))))))

(test ssget-and-not-logical-operators
  (let ((mock (make-cador)))
    (seed-mixed mock)
    ;; LINEs that are NOT on layer WALL -> the single DOOR line
    (is (= 1 (ss-x mock (list (cons 0 "LINE")
                              (cons -4 "<NOT") (cons 8 "WALL") (cons -4 "NOT>")))))
    ;; explicit AND of type + layer
    (is (= 2 (ss-x mock (list (cons -4 "<AND") (cons 0 "LINE") (cons 8 "WALL")
                              (cons -4 "AND>")))))))

(test ssget-xor-logical-operator
  (let ((mock (make-cador)))
    (seed-mixed mock)
    ;; XOR: on WALL xor colour 1. line1 (WALL,1)=T xor T = nil;
    ;; line2 (WALL,2)=T xor nil = T; line3 (DOOR,3)=nil xor nil = nil;
    ;; circle (DOOR) excluded by neither -> nil xor nil = nil.
    (is (= 1 (ss-x mock (list (cons -4 "<XOR") (cons 8 "WALL") (cons 62 1)
                              (cons -4 "XOR>")))))))

(test ssget-relational-comparisons
  (let ((mock (make-cador)))
    (seed-mixed mock)
    ;; colour > 1  -> colours 2 and 3
    (is (= 2 (ss-x mock (list (cons 0 "LINE") (cons -4 ">") (cons 62 1)))))
    ;; colour <= 2 -> colours 1 and 2
    (is (= 2 (ss-x mock (list (cons 0 "LINE") (cons -4 "<=") (cons 62 2)))))
    ;; colour != 2 -> colours 1 and 3
    (is (= 2 (ss-x mock (list (cons 0 "LINE") (cons -4 "!=") (cons 62 2)))))))

(test ssget-xdata-application-filter
  (let ((mock (make-cador)))
    (seed-mixed mock)
    ;; -3 MYAPP -> only the circle carries xdata for MYAPP
    (is (= 1 (ss-x mock (list (cons 0 "CIRCLE") (list -3 (list "MYAPP"))))))
    ;; -3 with a wildcard app name
    (is (= 1 (ss-x mock (list (list -3 (list "MY*"))))))
    ;; -3 for an application nobody registered data under -> empty
    (is (= 0 (ss-x mock (list (list -3 (list "OTHER"))))))))

(test ssget-handle-filter
  (let ((mock (make-cador)))
    (let ((e (host-entmakex mock (list (cons 0 "LINE")
                                       (cons 10 '(0.0d0 0.0d0 0.0d0))
                                       (cons 11 '(1.0d0 1.0d0 0.0d0))))))
      (let* ((data (host-entget mock e))
             (handle (autolisp-string-value (cdr (assoc 5 data)))))
        (is (= 1 (ss-x mock (list (cons 5 handle)))))))))

(test ssget-malformed-filter-tail-does-not-crash
  (let ((mock (make-cador)))
    (seed-mixed mock)
    ;; a dangling operator with no operand degrades gracefully
    (is (integerp (ss-x mock (list (cons 0 "LINE") (cons -4 ">")))))
    ;; an unmatched closer is skipped
    (is (= 3 (ss-x mock (list (cons 0 "LINE") (cons -4 "AND>")))))))

;;; ssadd / ssdel / ssname / sslength / ssmemb -----------------------

(test ssadd-creates-and-extends-pickset
  (let ((mock (make-cador)))
    (multiple-value-bind (a b c) (seed-three-lines mock)
      (declare (ignore c))
      (let* ((empty (host-ssadd mock nil nil))
             (with-a (host-ssadd mock nil a)))
        (is (eql 0 (host-sslength mock empty)))
        (is (eql 1 (host-sslength mock with-a)))
        (host-ssadd mock with-a b)
        (is (eql 2 (host-sslength mock with-a)))))))

(test ssdel-removes-when-present-and-nil-otherwise
  (let ((mock (make-cador)))
    (multiple-value-bind (a b c) (seed-three-lines mock)
      (declare (ignore c))
      (let ((set (host-ssadd mock nil a)))
        (host-ssadd mock set b)
        (is (eq set (host-ssdel mock set a)))
        (is (eql 1 (host-sslength mock set)))
        ;; Removing again: returns nil.
        (is (null (host-ssdel mock set a)))))))

(test ssname-returns-ename-by-zero-based-index
  (let ((mock (make-cador)))
    (multiple-value-bind (a b c) (seed-three-lines mock)
      (declare (ignore c))
      (let* ((set (host-ssadd mock nil a)))
        (host-ssadd mock set b)
        (is (string= (clautolisp.autolisp-runtime:autolisp-ename-value a)
                     (clautolisp.autolisp-runtime:autolisp-ename-value
                      (host-ssname mock set 0))))
        (is (string= (clautolisp.autolisp-runtime:autolisp-ename-value b)
                     (clautolisp.autolisp-runtime:autolisp-ename-value
                      (host-ssname mock set 1))))
        (is (null (host-ssname mock set 99)))))))

(test ssmemb-distinguishes-members-from-non-members
  (let ((mock (make-cador)))
    (multiple-value-bind (a b c) (seed-three-lines mock)
      (let ((set (host-ssadd mock nil a)))
        (host-ssadd mock set b)
        (is (eq a (host-ssmemb mock set a)))
        (is (null (host-ssmemb mock set c)))))))

(test ssgetfirst-and-sssetfirst-round-trip
  (let ((mock (make-cador)))
    (multiple-value-bind (a b c) (seed-three-lines mock)
      (declare (ignore b c))
      (is (null (host-ssgetfirst mock)))
      (let ((set (host-ssadd mock nil a)))
        (host-sssetfirst mock set)
        (let ((got (host-ssgetfirst mock)))
          (is (and (consp got) (typep (second got)
                                       'clautolisp.autolisp-runtime:autolisp-pickset))))))))

;;; tblsearch / tblnext / tblobjname --------------------------------

(test tblsearch-finds-default-records
  (let ((mock (make-cador)))
    (let ((data (host-tblsearch mock "LAYER" "0")))
      (is (consp data))
      ;; string values come back AutoLISP-wrapped (autolisp-string).
      (is (string= "0" (autolisp-string-value (cdr (assoc 2 data))))))
    (is (null (host-tblsearch mock "LAYER" "Nope")))))

(test tblnext-walks-and-rewinds
  (let ((mock (make-cador :populate-tables-p nil)))
    (cador-add-table-record mock (make-symbol-table-record :kind :layer :name "Alpha"
                                                                :data '((0 . "LAYER") (2 . "Alpha"))))
    (cador-add-table-record mock (make-symbol-table-record :kind :layer :name "Beta"
                                                                :data '((0 . "LAYER") (2 . "Beta"))))
    (let ((first (host-tblnext mock "LAYER" :rewind t)))
      (is (string= "Alpha" (autolisp-string-value (cdr (assoc 2 first))))))
    (let ((second (host-tblnext mock "LAYER")))
      (is (string= "Beta" (autolisp-string-value (cdr (assoc 2 second))))))
    (is (null (host-tblnext mock "LAYER")))
    ;; Rewind restarts.
    (let ((rewound (host-tblnext mock "LAYER" :rewind t)))
      (is (string= "Alpha" (autolisp-string-value (cdr (assoc 2 rewound))))))))

(test tblobjname-returns-an-ename-for-known-records
  (let ((mock (make-cador)))
    (let ((ename (host-tblobjname mock "LAYER" "0")))
      (is (typep ename 'clautolisp.autolisp-runtime:autolisp-ename)))
    (is (null (host-tblobjname mock "LAYER" "Nope")))))

;;; getvar / setvar ------------------------------------------------

(test getvar-returns-cell-value-with-string-wrapping
  (let ((mock (make-cador)))
    (let ((cmdecho (host-getvar mock "CMDECHO")))
      (is (eql 1 cmdecho)))
    (let ((clayer (host-getvar mock "CLAYER")))
      (is (typep clayer 'clautolisp.autolisp-runtime:autolisp-string))
      (is (string= "0"
                   (clautolisp.autolisp-runtime:autolisp-string-value clayer))))))

(test getvar-on-unknown-name-returns-nil
  (let ((mock (make-cador)))
    (is (null (host-getvar mock "DOES-NOT-EXIST")))))

(test setvar-coerces-and-mutates-writable-cells
  (let ((mock (make-cador)))
    (host-setvar mock "CMDECHO" 0)
    (is (eql 0 (host-getvar mock "CMDECHO")))
    (host-setvar mock "ANGBASE" 1.5)
    (is (= 1.5d0 (host-getvar mock "ANGBASE")))
    (host-setvar mock "CLAYER"
                 (clautolisp.autolisp-runtime:make-autolisp-string "Drafting"))
    (is (string= "Drafting"
                 (clautolisp.autolisp-runtime:autolisp-string-value
                  (host-getvar mock "CLAYER"))))))

(test setvar-rejects-read-only-and-unknown
  (let ((mock (make-cador)))
    (handler-case
        (host-setvar mock "DWGNAME"
                     (clautolisp.autolisp-runtime:make-autolisp-string "Other"))
      (autolisp-runtime-error (condition)
        (is (eq :sysvar-read-only
                (autolisp-runtime-error-code condition)))))
    (handler-case (host-setvar mock "NO-SUCH" 1)
      (autolisp-runtime-error (condition)
        (is (eq :unknown-sysvar
                (autolisp-runtime-error-code condition)))))))

(test setvar-rejects-type-mismatch
  (let ((mock (make-cador)))
    (handler-case
        (host-setvar mock "CLAYER" 42)
      (autolisp-runtime-error (condition)
        (is (eq :invalid-sysvar-value
                (autolisp-runtime-error-code condition)))))))

;;; XData read from a DXF file (dxf-import-xdata-not-folded-into-minus-3-cell):
;;; the file's flat 1001 groups must reach AutoLISP as the (-3 ...) cell, so
;;; SSGET's -3 filter and ENTGET's application list see them.

(defparameter +xdata-file-dxf-lines+
  '("0" "SECTION" "2" "HEADER" "9" "$ACADVER" "1" "AC1027" "9" "$HANDSEED" "5" "64"
    "0" "ENDSEC"
    "0" "SECTION" "2" "TABLES"
    "0" "TABLE" "2" "APPID" "70" "1"
    "0" "APPID" "5" "12" "2" "TESTAPP" "70" "0"
    "0" "ENDTAB"
    "0" "TABLE" "2" "LAYER" "70" "1"
    "0" "LAYER" "5" "13" "2" "NOTED" "70" "0" "62" "7" "6" "CONTINUOUS"
    "1001" "TESTAPP" "1000" "layer-note"
    "0" "ENDTAB"
    "0" "ENDSEC"
    "0" "SECTION" "2" "ENTITIES"
    "0" "INSERT" "5" "20" "8" "0" "2" "BLK" "10" "1.0" "20" "2.0" "30" "0.0"
    "1001" "TESTAPP" "1000" "/a/b/c" "1070" "2"
    "0" "LINE" "5" "21" "8" "0" "10" "0.0" "20" "0.0" "30" "0.0"
    "11" "1.0" "21" "1.0" "31" "0.0"
    "0" "ENDSEC" "0" "EOF"))

(test ssget-and-entget-see-xdata-read-from-a-dxf-file
  (uiop:with-temporary-file (:pathname path :type "dxf")
    (with-open-file (s path :direction :output :if-exists :supersede)
      (format s "~{~A~%~}" +xdata-file-dxf-lines+))
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-open-startup-drawing mock (namestring path))
      (is (= 1 (ss-x mock (list (cons 0 "INSERT") (list -3 (list "TESTAPP"))))))
      (is (= 0 (ss-x mock (list (list -3 (list "OTHER"))))))
      (let* ((ename (host-handent mock "20"))
             (plain (host-entget mock ename))
             (view (host-entget mock ename (list (make-autolisp-string "TESTAPP"))))
             (group (first (cdr (assoc -3 view)))))
        ;; Without an application list ENTGET shows no XData at all ...
        (is (null (assoc -3 plain)))
        (is (null (assoc 1001 plain)))
        ;; ... with one, the -3 cell holds the file's groups.
        (is (null (assoc 1001 view)))
        (is (string= "TESTAPP" (autolisp-string-value (first group))))
        (is (string= "/a/b/c" (autolisp-string-value (cdr (assoc 1000 (rest group))))))
        (is (eql 2 (cdr (assoc 1070 (rest group)))))))))

(test table-record-xdata-read-from-a-dxf-file-shows-only-on-request
  ;; A record's XData, as an entity's: ENTGET shows the -3 cell only for the
  ;; applications asked for; TBLSEARCH / TBLNEXT never show it.
  (uiop:with-temporary-file (:pathname path :type "dxf")
    (with-open-file (s path :direction :output :if-exists :supersede)
      (format s "~{~A~%~}" +xdata-file-dxf-lines+))
    (let ((mock (make-cador)))
      (clautolisp.autolisp-host:host-open-startup-drawing mock (namestring path))
      (let* ((layer (make-autolisp-string "LAYER"))
             (name (make-autolisp-string "NOTED"))
             (searched (host-tblsearch mock layer name))
             (ename (host-tblobjname mock layer name))
             (plain (host-entget mock ename))
             (other (host-entget mock ename (list (make-autolisp-string "OTHER"))))
             (view (host-entget mock ename (list (make-autolisp-string "TESTAPP"))))
             (group (first (cdr (assoc -3 view)))))
        (is (not (null searched)))
        (is (null (assoc -3 searched)))
        (is (null (assoc 1001 searched)))
        (is (null (loop for rec = (host-tblnext mock layer :rewind t)
                          then (host-tblnext mock layer)
                        while rec
                        when (assoc -3 rec) collect rec)))
        (is (not (null plain)))
        (is (null (assoc -3 plain)))
        (is (null (assoc -3 other)))
        (is (eq -3 (car (car (last view)))))
        (is (string= "TESTAPP" (autolisp-string-value (first group))))
        (is (string= "layer-note"
                     (autolisp-string-value (cdr (assoc 1000 (rest group))))))))))

;;; --- VLE-SELECTIONSET->LIST (end-to-end over a cador host) ------

(test vle-selectionset->list-returns-the-picked-enames
  (let ((mock (make-cador)))
    (seed-three-lines mock)
    (let* ((set (host-ssget mock nil :mode (al-mode "X")))
           (clautolisp.autolisp-runtime:*default-runtime-host* mock)
           (lst (clautolisp.autolisp-builtins-core::builtin-vle-selectionset->list set)))
      (is (eql 3 (length lst)))
      (is (every (lambda (e) (typep e 'clautolisp.autolisp-runtime:autolisp-ename)) lst))
      ;; same enames, same order, as walking the set with host-ssname
      (is (equal (mapcar #'clautolisp.autolisp-runtime:autolisp-ename-value lst)
                 (loop for i from 0 below 3
                       collect (clautolisp.autolisp-runtime:autolisp-ename-value
                                (host-ssname mock set i))))))))
