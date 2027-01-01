;;;; Tests for the cador scene view (scene-view.lisp) -- the drawable display
;;;; list the cadgui canvas paints. cadgui-2-qt6-gui-host.issue slice B.

(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

(defun %scene-list (mock) (cador-scene-display-list mock))

(test scene-empty-host-has-empty-display-list
  (let ((mock (make-cador)))
    (is (null (cador-scene-display-list mock)))
    (is (null (cador-scene-extents mock)))))

(test scene-line-becomes-an-open-polyline
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "L1")
                             (cons 10 '(0.0d0 0.0d0 0.0d0))
                             (cons 11 '(1.0d0 1.0d0 0.0d0))))
    (let ((prims (%scene-list mock)))
      (is (= 1 (length prims)))
      (destructuring-bind (type handle layer aci closed points &rest style) (first prims)
        (declare (ignore style))
        (is (eq :polyline type))
        (is (stringp handle))
        (is (string= "L1" layer))
        (is (integerp aci))
        (is (null closed))
        (is (equal '(0.0d0 0.0d0 1.0d0 1.0d0) points))
        ;; coordinates are double-floats (clean to read across the ECL boundary)
        (is (every (lambda (x) (typep x 'double-float)) points))))))

(test scene-line-honours-its-colour-index
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "WALL") (cons 62 3)
                             (cons 10 '(0.0d0 0.0d0 0.0d0))
                             (cons 11 '(2.0d0 0.0d0 0.0d0))))
    (destructuring-bind (type handle layer aci closed points &rest style) (first (%scene-list mock))
      (declare (ignore type handle layer closed points style))
      (is (= 3 aci)))))

(test scene-line-without-colour-reports-bylayer-256
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "0")
                             (cons 10 '(0.0d0 0.0d0 0.0d0))
                             (cons 11 '(1.0d0 0.0d0 0.0d0))))
    (is (= 256 (fourth (first (%scene-list mock)))))))

;;; slice 3g -- resolved paint style appended to each primitive:
;;; (:polyline ... POINTS RGB LWEIGHT DASHES); seventh=RGB eighth=LWEIGHT ninth=DASHES

(test scene-style-aci-colour-resolves-to-palette-rgb
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "0") (cons 62 1)
                             (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(1.0d0 0.0d0 0.0d0))))
    (is (equal '(255 0 0) (seventh (first (%scene-list mock)))))))    ; ACI 1 -> red

(test scene-style-truecolor-overrides-aci
  (let ((mock (make-cador)))
    ;; 420 packed RGB #x123456 = (18 52 86) overrides the ACI 1 the entity also carries
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "0") (cons 62 1) (cons 420 #x123456)
                             (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(1.0d0 0.0d0 0.0d0))))
    (is (equal '(18 52 86) (seventh (first (%scene-list mock)))))))

(test scene-style-bylayer-colour-resolves-against-layer-zero
  (let ((mock (make-cador)))
    ;; no explicit colour -> BYLAYER; layer 0 is ACI 7 (white)
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "0")
                             (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(1.0d0 0.0d0 0.0d0))))
    (let ((prim (first (%scene-list mock))))
      (is (= 256 (fourth prim)))                        ; ACI reported BYLAYER
      (is (equal '(255 255 255) (seventh prim))))))     ; resolved to layer 0's white

(test scene-style-continuous-line-has-no-dashes
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "0")
                             (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(1.0d0 0.0d0 0.0d0))))
    (is (null (ninth (first (%scene-list mock)))))))     ; BYLAYER -> layer 0 Continuous -> solid

(test scene-linetype-dash-table-scales-the-pattern
  ;; the pure resolver: DASHED -> |.5| |.25| scaled; unknown / continuous / nil -> NIL
  (is (equal '(0.5d0 0.25d0) (clautolisp.cador::%scene-linetype-dashes "DASHED" 1.0d0)))
  (is (equal '(1.0d0 0.5d0)  (clautolisp.cador::%scene-linetype-dashes "DASHED" 2.0d0)))
  (is (= 4 (length (clautolisp.cador::%scene-linetype-dashes "CENTER" 1.0d0))))
  (is (null (clautolisp.cador::%scene-linetype-dashes "CONTINUOUS" 1.0d0)))
  (is (null (clautolisp.cador::%scene-linetype-dashes "NOSUCHLT" 1.0d0)))
  (is (null (clautolisp.cador::%scene-linetype-dashes nil 1.0d0))))

(test scene-style-lineweight-honours-lwdisplay
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "0") (cons 370 50)
                             (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(1.0d0 0.0d0 0.0d0))))
    ;; LWDISPLAY off: default width -1
    (clautolisp.autolisp-host:host-setvar mock "LWDISPLAY" 0)
    (is (eql -1 (eighth (first (%scene-list mock)))))
    ;; LWDISPLAY on: the entity lineweight (50 = 0.5 mm) is carried through
    (clautolisp.autolisp-host:host-setvar mock "LWDISPLAY" 1)
    (is (eql 50 (eighth (first (%scene-list mock)))))))

(test scene-circle-becomes-a-closed-sampled-polyline
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "CIRCLE") (cons 8 "0")
                             (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 40 1.0d0)))
    (destructuring-bind (type handle layer aci closed points &rest style) (first (%scene-list mock))
      (declare (ignore type handle layer aci style))
      (is (eq t closed))
      (is (> (length points) 16))      ; many sampled points
      (is (evenp (length points)))
      ;; every sampled vertex lies (within tolerance) on the unit circle
      (is (loop for (x y) on points by #'cddr
                always (< (abs (- 1.0d0 (sqrt (+ (* x x) (* y y))))) 1.0d-6))))))

(test scene-preserves-creation-order-back-to-front
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "A")
                             (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(1.0d0 0.0d0 0.0d0))))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "B")
                             (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(2.0d0 0.0d0 0.0d0))))
    (let ((prims (%scene-list mock)))
      (is (= 2 (length prims)))
      (is (string= "A" (third (first prims))))   ; oldest first (painted first)
      (is (string= "B" (third (second prims)))))))

(test scene-extents-span-all-entities
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "0")
                             (cons 10 '(-1.0d0 -2.0d0 0.0d0)) (cons 11 '(3.0d0 4.0d0 0.0d0))))
    (destructuring-bind (x0 y0 x1 y1) (cador-scene-extents mock)
      (is (= -1.0d0 x0)) (is (= -2.0d0 y0))
      (is (= 3.0d0 x1)) (is (= 4.0d0 y1))
      (is (every (lambda (v) (typep v 'double-float)) (list x0 y0 x1 y1))))))

(test scene-insert-expands-its-block-into-member-strokes
  ;; A block B1 holding one LINE (0,0)-(10,0), inserted at (5,5): the display list
  ;; EXPANDS the block into that member stroke transformed to (5,5)-(15,5) -- not the
  ;; old bounding-box placeholder. The KIND peer still reports one :insert entity.
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "BLOCK") (cons 2 "B1") (cons 70 0)
                             (cons 10 '(0.0d0 0.0d0 0.0d0))))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "0")           ; a member of B1
                             (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(10.0d0 0.0d0 0.0d0))))
    (host-entmake mock (list (cons 0 "ENDBLK")))
    (clautolisp.autolisp-host:host-command mock '("._insert" "B1" "5,5" "1" "1" "0" ""))
    (is (equal '(:insert) (clautolisp.cador:cador-scene-entity-kinds mock))) ; one INSERT entity
    (let ((prims (%scene-list mock)))
      (is (= 1 (length prims)))                                     ; one member stroke, not a box
      (destructuring-bind (type handle layer aci closed points &rest style) (first prims)
        (declare (ignore handle layer aci style))
        (is (eq :polyline type))
        (is (null closed))
        (is (equal '(5.0d0 5.0d0 15.0d0 5.0d0) points))))))         ; member line at the placement

(test scene-minsert-expands-into-a-grid
  ;; A block B1 holding one LINE (0,0)-(1,0), MINSERTed at (0,0) as a 2-row by
  ;; 3-column array (row spacing 10, column spacing 20, no rotation): the display
  ;; list expands to rows*cols = 6 member strokes, one per grid cell, each the
  ;; member line translated by (col*20, row*10). The KIND peer still reports one
  ;; :insert entity.
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "BLOCK") (cons 2 "B1") (cons 70 0)
                             (cons 10 '(0.0d0 0.0d0 0.0d0))))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "0")
                             (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(1.0d0 0.0d0 0.0d0))))
    (host-entmake mock (list (cons 0 "ENDBLK")))
    (clautolisp.autolisp-host:host-command
     mock '("._minsert" "B1" "0,0" "1" "1" "0" "2" "3" "10" "20"))
    (is (equal '(:insert) (clautolisp.cador:cador-scene-entity-kinds mock))) ; one INSERT entity
    (let* ((prims (%scene-list mock))
           (starts (loop for p in prims
                         for pts = (sixth p)
                         collect (list (first pts) (second pts)))))
      (is (= 6 (length prims)))                                   ; rows*cols member strokes
      (dolist (want '((0.0d0 0.0d0) (20.0d0 0.0d0) (40.0d0 0.0d0)
                      (0.0d0 10.0d0) (20.0d0 10.0d0) (40.0d0 10.0d0)))
        (is (find want starts
                  :test (lambda (a b)
                          (and (< (abs (- (first a) (first b))) 1d-6)
                               (< (abs (- (second a) (second b))) 1d-6)))))))))

(test scene-dimlinear-renders-as-expanded-dimension-geometry
  ;; DIMLINEAR between (0,0) and (10,0) with the dimension line at (5,3): one
  ;; :dimension entity whose anonymous *D block expands to the drawn geometry.
  ;; cador's *D block is the AutoCAD-faithful rendering: two extension lines
  ;; (offset from the measured points and extended a little past the dimension
  ;; line), the dimension line SPLIT into two segments around the measurement-
  ;; text gap, two filled arrowhead quads, the text strokes and the three
  ;; definition-point markers -- ten primitives in all. (P3 is offset vertically
  ;; from the P1-P2 midpoint, so it is a HORIZONTAL linear dimension measuring
  ;; the X span, hence vertical extension lines at x=0 and x=10 and a horizontal
  ;; dimension line at y=3.)
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "5,3"))
    (is (equal '(:dimension) (clautolisp.cador:cador-scene-entity-kinds mock))) ; one entity
    (let* ((prims (%scene-list mock))
           (segs  (remove-if-not (lambda (s) (= 4 (length s)))
                                 (mapcar #'sixth prims))))
      (is (= 10 (length prims)))                                    ; full expanded block
      (flet ((vertical-at (x)
               (find-if (lambda (s) (and (= x (first s)) (= x (third s)))) segs))
             (horizontal-at (y)
               (count-if (lambda (s) (and (= y (second s)) (= y (fourth s)))) segs)))
        (is (vertical-at 0.0d0))        ; extension line at x = 0
        (is (vertical-at 10.0d0))       ; extension line at x = 10
        (is (>= (horizontal-at 3.0d0) 2)))))) ; dimension line at y = 3, split by the text

(test scene-dimangular-renders-its-arc-as-a-sampled-curve
  ;; DIMANGULAR vertex (0,0), rays to (1,0) and (0,1), arc through (1,1), entered
  ;; via master's canonical RETURN-first 3-point form (RETURN, then the two ray
  ;; points, the vertex, and the arc location): one :dimension entity whose
  ;; anonymous *D block expands to its drawn geometry, including the dimension ARC
  ;; rendered as its true sampled outline (many vertices), not a four-corner
  ;; bounding box.
  ;;
  ;; PORT NOTE (deferred-cadgui-port-onto-master-cador): the epic drove this with
  ;; four bare points; master's DIMANGULAR -- like AutoCAD/BricsCAD -- takes an
  ;; entity pick unless RETURN selects the vertex-and-two-points form, so the test
  ;; uses the vendor-faithful form (the cadgui angular-dim action already feeds the
  ;; leading RETURN, fixed in 2.7.1). The angular *D block (%add-dim-3-point-angular
  ;; / %angular-look) and the arc sampler (%ss-entity-outline) already render on
  ;; master -- the only gap was the epic's non-standard command form -- so no cador
  ;; source change was needed, only this test's invocation.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._dimangular" "" "1,0" "0,1" "0,0" "1,1"))
    (is (equal '(:dimension) (clautolisp.cador:cador-scene-entity-kinds mock)))
    (let ((prims (%scene-list mock)))
      (is (= 10 (length prims)))                                   ; full expanded *D block
      (is (some (lambda (p) (> (length (sixth p)) 8)) prims)))))   ; the sampled arc curve

(test scene-leader-renders-as-a-vertex-polyline-plus-an-arrowhead
  ;; LEADER (0,0)-(5,0) with no annotation: one :leader entity rendering as two
  ;; strokes -- the open vertex polyline through (0,0)-(5,0), and a CLOSED
  ;; arrowhead triangle whose tip is the first (arrow) vertex (0,0).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._leader" "0,0" "5,0" ""))
    (is (equal '(:leader) (clautolisp.cador:cador-scene-entity-kinds mock)))
    (let ((prims (%scene-list mock)))
      (is (= 2 (length prims)))                                     ; polyline + arrowhead
      (let ((poly (find nil prims :key #'fifth))                    ; the open stroke
            (head (find t prims :key #'fifth)))                     ; the closed triangle
        (is (equal '(0.0d0 0.0d0 5.0d0 0.0d0) (sixth poly)))        ; the vertex polyline
        (is (not (null head)))                                      ; an arrowhead exists
        (is (< (abs (first (sixth head))) 1d-9))                    ; its tip X = 0
        (is (< (abs (second (sixth head))) 1d-9))))))               ; its tip Y = 0

(test scene-mleader-renders-as-leader-path-arrowhead-and-text-box
  ;; MLEADER arrowhead (0,0), landing (8,5), text "X": one :multileader entity that
  ;; renders as three strokes -- the open leader path (arrowhead -> landing ->
  ;; content base), a closed arrowhead triangle at the arrow vertex, and a closed
  ;; placeholder box for the MTEXT content.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._mleader" "0,0" "8,5" "X"))
    (is (equal '(:multileader) (clautolisp.cador:cador-scene-entity-kinds mock)))
    (let* ((prims (%scene-list mock))
           (open (remove-if #'fifth prims))        ; fifth = closed flag
           (closed (remove-if-not #'fifth prims)))
      (is (= 3 (length prims)))
      (is (= 1 (length open)))                      ; the leader path
      (is (= 2 (length closed)))                    ; arrowhead + text box
      (is (equal '(0.0d0 0.0d0) (subseq (sixth (first open)) 0 2)))  ; path starts at arrowhead
      (is (>= (length (sixth (first open))) 6))     ; arrowhead + landing + content base
      (is (member 8.0d0 (sixth (first open))))      ; the landing vertex X
      (is (member 5.0d0 (sixth (first open)))))))   ; the landing vertex Y

(test scene-nested-insert-expands-recursively
  ;; A block INNER holding a LINE (0,0)-(2,0); a block OUTER holding an INSERT of INNER
  ;; at (1,0); OUTER inserted at (10,10): the nested block expands with the composed
  ;; transform -> the line at (11,10)-(13,10).
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "BLOCK") (cons 2 "INNER") (cons 70 0)
                             (cons 10 '(0.0d0 0.0d0 0.0d0))))
    (host-entmake mock (list (cons 0 "LINE") (cons 8 "0")
                             (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 11 '(2.0d0 0.0d0 0.0d0))))
    (host-entmake mock (list (cons 0 "ENDBLK")))
    (host-entmake mock (list (cons 0 "BLOCK") (cons 2 "OUTER") (cons 70 0)
                             (cons 10 '(0.0d0 0.0d0 0.0d0))))
    (host-entmake mock (list (cons 0 "INSERT") (cons 2 "INNER")
                             (cons 10 '(1.0d0 0.0d0 0.0d0))
                             (cons 41 1.0d0) (cons 42 1.0d0) (cons 43 1.0d0) (cons 50 0.0d0)))
    (host-entmake mock (list (cons 0 "ENDBLK")))
    (clautolisp.autolisp-host:host-command mock '("._insert" "OUTER" "10,10" "1" "1" "0" ""))
    (let ((prims (%scene-list mock)))
      (is (= 1 (length prims)))
      (is (equal '(11.0d0 10.0d0 13.0d0 10.0d0) (sixth (first prims)))))))

;;; deferred-cadgui-text-hatch-rendering -- single-line TEXT glyph rendering.
;;; A TEXT entity emits a (:TEXT ... ) display primitive whose first nine fields
;;; match the :POLYLINE contract (the ink box is kept for pick/hover/extents) and
;;; whose trailing fields (TX TY HEIGHT ROT-DEG OBLIQUE-DEG WFACTOR HALIGN VALIGN
;;; STRING) let the shell paint the actual glyphs instead of the box placeholder.

(test scene-text-renders-as-a-text-primitive
  (let ((mock (make-cador)))
    ;; an explicit TTF style, so the TTF :text primitive is kept (the default Standard
    ;; style's font is the stroke font txt -- deferred-cadgui-mtext-shx-and-default-stroke
    ;; item 2 -- which would stroke instead)
    (%svt-add-style mock "TTFBODY" "arial.ttf")
    (host-entmake mock (list (cons 0 "TEXT") (cons 8 "ANNO")
                             (cons 10 '(2.0d0 3.0d0 0.0d0))
                             (cons 40 0.5d0) (cons 50 0.0d0) (cons 7 "TTFBODY")
                             (cons 1 "HELLO") (cons 72 0) (cons 73 0)))
    (let ((prims (%scene-list mock)))
      (is (= 1 (length prims)))
      (destructuring-bind (type handle layer aci closed points rgb lweight dashes
                           tx ty height rot obl wfactor halign valign string)
          (first prims)
        (declare (ignore handle aci rgb lweight dashes rot obl wfactor))
        (is (eq :text type))
        (is (string= "ANNO" layer))
        (is (eq t closed))                               ; the ink box is a closed loop
        (is (consp points))                              ; box kept for pick/hover/extents
        (is (= 2.0d0 tx)) (is (= 3.0d0 ty))              ; baseline anchor = group 10
        (is (= 0.5d0 height))
        (is (= 0 halign)) (is (= 0 valign))
        (is (string= "HELLO" string))
        (is (every (lambda (x) (typep x 'double-float)) (list tx ty height)))))))

(test scene-text-without-a-string-keeps-the-box-placeholder
  ;; A TEXT entity whose string is "" keeps a visible box placeholder -- one closed
  ;; :polyline at the insertion point -- so a GUI can show WHERE the empty text
  ;; sits. Master's %entity-bounding-box gives empty text no ink box (pick / extents
  ;; stay vendor-faithful -- an empty string has no glyphs), so the placeholder is
  ;; synthesized in the scene view (%scene-empty-text-box-item), not from the
  ;; bounding box (deferred-cadgui-port-onto-master-cador).
  (let ((mock (make-cador)))
    (host-entmake mock (list (cons 0 "TEXT") (cons 8 "0")
                             (cons 10 '(0.0d0 0.0d0 0.0d0))
                             (cons 40 1.0d0) (cons 1 "")))
    (let ((prims (%scene-list mock)))
      (is (= 1 (length prims)))
      (is (eq :polyline (first (first prims)))))))       ; empty string -> box, not :text

(test scene-text-with-top-right-justification-anchors-on-group-11
  (let ((mock (make-cador)))
    (%svt-add-style mock "TTFBODY" "arial.ttf")   ; TTF style -> TTF :text primitive
    (host-entmake mock (list (cons 0 "TEXT") (cons 8 "0")
                             (cons 10 '(0.0d0 0.0d0 0.0d0))          ; left baseline point
                             (cons 11 '(7.0d0 9.0d0 0.0d0))          ; alignment point
                             (cons 40 1.0d0) (cons 1 "TR") (cons 7 "TTFBODY")
                             (cons 72 2) (cons 73 3)))               ; top-right
    (destructuring-bind (type handle layer aci closed points rgb lweight dashes
                         tx ty height rot obl wfactor halign valign string)
        (first (%scene-list mock))
      (declare (ignore type handle layer aci closed points rgb lweight dashes
                       height rot obl wfactor string))
      (is (= 7.0d0 tx)) (is (= 9.0d0 ty))                ; anchored on group 11
      (is (= 2 halign)) (is (= 3 valign)))))

;;; deferred-cadgui-text-hatch-rendering -- SHX stroke-font text. A TEXT whose style
;;; uses an SHX (stroke) font is drawn as glyph strokes (the built-in single-stroke
;;; font) emitted as :polyline items, instead of the TTF :text primitive.

(test stroke-font-decodes-glyphs
  (multiple-value-bind (strokes adv) (clautolisp.cador::%stroke-char-glyph #\A)
    (is (= 3 (length strokes)))              ; two diagonals + crossbar
    (is (plusp adv))
    (is (every (lambda (st) (every (lambda (p) (and (realp (car p)) (realp (cdr p)))) st)) strokes)))
  (multiple-value-bind (strokes adv) (clautolisp.cador::%stroke-char-glyph #\Space)
    (is (null strokes))                      ; a space draws nothing
    (is (plusp adv))))                        ; but still advances the pen

(defun %svt-add-style (mock name font)
  "Install a text STYLE record NAME with primary FONT (group 3) in MOCK."
  (clautolisp.cador::cador-add-table-record
   mock (clautolisp.cador::make-symbol-table-record
         :kind :style :name name
         :data (list (cons 0 "STYLE") (cons 2 name) (cons 3 font) (cons 40 0.0d0)))))

(test scene-text-with-shx-style-renders-as-stroke-polylines
  (let ((mock (make-cador)))
    (%svt-add-style mock "ROMANS" "romans.shx")
    (host-entmake mock (list (cons 0 "TEXT") (cons 8 "0") (cons 10 '(0.0d0 0.0d0 0.0d0))
                             (cons 40 1.0d0) (cons 1 "AV") (cons 7 "ROMANS")))
    (let* ((prims (%scene-list mock))
           (texts (remove-if-not (lambda (p) (eq :text (first p))) prims))
           (segs (remove-if-not (lambda (p) (eq :polyline (first p))) prims)))
      (is (null texts))                        ; SHX style -> strokes, not a :text primitive
      (is (> (length segs) 4))                 ; several glyph strokes
      ;; strokes sit in the glyph band: x from ~0 rightward, y within [0, height].
      (is (every (lambda (p)
                   (loop for (x y) on (sixth p) by #'cddr
                         always (and (<= -0.5d0 x 6.0d0) (<= -0.1d0 y 1.2d0))))
                 segs)))))

(test scene-text-with-ttf-style-keeps-ttf-glyphs
  (let ((mock (make-cador)))
    (%svt-add-style mock "ARIALSTYLE" "arial.ttf")
    (host-entmake mock (list (cons 0 "TEXT") (cons 8 "0") (cons 10 '(0.0d0 0.0d0 0.0d0))
                             (cons 40 1.0d0) (cons 1 "AV") (cons 7 "ARIALSTYLE")))
    (let ((texts (remove-if-not (lambda (p) (eq :text (first p))) (%scene-list mock))))
      (is (= 1 (length texts))))))             ; a TTF style keeps the :TEXT primitive

;;; deferred-cadgui-mtext-shx-and-default-stroke item 1 -- MTEXT under an SHX style
;;; strokes the same way single-line TEXT does: each \P line is laid out top-to-bottom
;;; from the attachment point, each span honouring its char height and colour.

(test scene-mtext-with-shx-style-renders-as-stroke-polylines
  (let ((mock (make-cador)))
    (%svt-add-style mock "ROMANS" "romans.shx")
    ;; two lines ("AV", "BC"), top-left attachment at the origin, char height 1
    (host-entmake mock (list (cons 0 "MTEXT") (cons 100 "AcDbEntity") (cons 100 "AcDbMText")
                             (cons 8 "0") (cons 10 '(0.0d0 0.0d0 0.0d0))
                             (cons 40 1.0d0) (cons 71 1) (cons 1 "AV\\PBC") (cons 7 "ROMANS")))
    (let* ((prims (%scene-list mock))
           (mtexts (remove-if-not (lambda (p) (eq :mtext (first p))) prims))
           (segs (remove-if-not (lambda (p) (eq :polyline (first p))) prims)))
      (is (null mtexts))                       ; SHX style -> strokes, not an :mtext primitive
      (is (> (length segs) 4))                 ; several glyph strokes across both lines
      ;; the two lines stack downward: line 1 sits in y ~[-1,0], line 2 below ~[-2.7,-1.7]
      (let ((ys (loop for p in segs nconc (loop for (nil y) on (sixth p) by #'cddr collect y))))
        (is (some (lambda (y) (> y -0.6d0)) ys))     ; first line near the top edge
        (is (some (lambda (y) (< y -1.6d0)) ys))))))  ; second line clearly below it

(test scene-mtext-span-colour-is-honoured-in-strokes
  (let ((mock (make-cador)))
    (%svt-add-style mock "ROMANS" "romans.shx")
    ;; \C1; sets the span colour to ACI 1 (red) for the "A" that follows
    (host-entmake mock (list (cons 0 "MTEXT") (cons 100 "AcDbEntity") (cons 100 "AcDbMText")
                             (cons 8 "0") (cons 10 '(0.0d0 0.0d0 0.0d0))
                             (cons 40 1.0d0) (cons 71 1) (cons 1 "\\C1;A") (cons 7 "ROMANS")))
    (let ((segs (remove-if-not (lambda (p) (eq :polyline (first p))) (%scene-list mock))))
      (is (consp segs))
      (is (every (lambda (p) (eql 1 (fourth p))) segs)))))  ; span colour ACI 1 on every stroke

(test scene-mtext-shx-honours-per-run-width-oblique-and-weight
  ;; Per-run \W (width), \Q / italic (oblique) and bold (\f |b1) now reach the SHX
  ;; stroke layout: bold double-strikes (twice the polylines), width stretches the
  ;; x-extent, and oblique / italic shears the glyph forward.
  (flet ((segs (content)
           (let ((mock (make-cador)))
             (%svt-add-style mock "ROMANS" "romans.shx")
             (host-entmake mock (list (cons 0 "MTEXT") (cons 100 "AcDbEntity")
                                      (cons 100 "AcDbMText") (cons 8 "0")
                                      (cons 10 '(0.0d0 0.0d0 0.0d0)) (cons 40 1.0d0)
                                      (cons 71 1) (cons 1 content) (cons 7 "ROMANS")))
             (remove-if-not (lambda (p) (eq :polyline (first p))) (%scene-list mock))))
         (xmax (ss)
           (loop for p in ss maximize (loop for (x) on (sixth p) by #'cddr maximize x))))
    (let ((plain (segs "H"))
          (bold  (segs "\\fArial|b1;H"))
          (wide  (segs "\\W2;H"))
          (ital  (segs "\\Q30;H")))
      (is (consp plain))
      ;; bold emits every stroke twice -> exactly double the polyline count
      (is (= (length bold) (* 2 (length plain))))
      ;; width factor 2 stretches the glyph horizontally (same stroke count)
      (is (= (length wide) (length plain)))
      (is (> (xmax wide) (* 1.5d0 (xmax plain))))
      ;; a 30-degree oblique shears the upper strokes forward in x
      (is (= (length ital) (length plain)))
      (is (> (xmax ital) (xmax plain))))))

(test scene-mtext-shx-stacks-a-fraction-with-a-bar
  ;; A stacked fraction (\S1/2;) under an SHX style now strokes with TRUE stacked geometry:
  ;; numerator over denominator with a horizontal bar, not inline as "1/2". Top-left attach,
  ;; char height 1, no rotation -> local coords are world coords offset from the origin.
  (let ((mock (make-cador)))
    (%svt-add-style mock "ROMANS" "romans.shx")
    (host-entmake mock (list (cons 0 "MTEXT") (cons 100 "AcDbEntity") (cons 100 "AcDbMText")
                             (cons 8 "0") (cons 10 '(0.0d0 0.0d0 0.0d0))
                             (cons 40 1.0d0) (cons 71 1) (cons 1 "\\S1/2;") (cons 7 "ROMANS")))
    (let* ((prims (%scene-list mock))
           (segs (remove-if-not (lambda (p) (eq :polyline (first p))) prims)))
      (is (null (remove-if-not (lambda (p) (eq :mtext (first p))) prims)))  ; strokes, not :mtext
      (is (> (length segs) 2))
      ;; the fraction bar: a 2-point polyline with equal Y and distinct X (no glyph is that)
      (let ((bars (remove-if-not
                   (lambda (p) (let ((pts (sixth p)))
                                 (and (= 4 (length pts))
                                      (< (abs (- (second pts) (fourth pts))) 1d-9)   ; y0 = y1
                                      (> (abs (- (first pts) (third pts))) 1d-6))))  ; x0 /= x1
                   segs)))
        (is (= 1 (length bars)))
        ;; numerator strokes sit ABOVE the bar, denominator strokes BELOW it (stacked)
        (let* ((bar-y (second (sixth (first bars))))
               (glyphs (set-difference segs bars))
               (ys (loop for p in glyphs nconc (loop for (nil y) on (sixth p) by #'cddr collect y))))
          (is (some (lambda (y) (> y (+ bar-y 1d-6))) ys))     ; numerator above the bar
          (is (some (lambda (y) (< y (- bar-y 1d-6))) ys)))))))  ; denominator below the bar

(test scene-mtext-with-ttf-style-keeps-the-mtext-primitive
  (let ((mock (make-cador)))
    (%svt-add-style mock "ARIALSTYLE" "arial.ttf")
    (host-entmake mock (list (cons 0 "MTEXT") (cons 100 "AcDbEntity") (cons 100 "AcDbMText")
                             (cons 8 "0") (cons 10 '(0.0d0 0.0d0 0.0d0))
                             (cons 40 1.0d0) (cons 71 1) (cons 1 "AV") (cons 7 "ARIALSTYLE")))
    (let ((mtexts (remove-if-not (lambda (p) (eq :mtext (first p))) (%scene-list mock))))
      (is (= 1 (length mtexts))))))            ; a TTF style keeps the :MTEXT primitive

;;; deferred-cadgui-text-hatch-rendering -- SOLID hatch fill. A SOLID HATCH emits a
;;; (:FILL ... (LOOP...)) display primitive: the leading nine fields are the
;;; :POLYLINE contract (the outer boundary is kept for pick/hover/extents) and the
;;; trailing field is the list of boundary loops the shell fills (even-odd for
;;; islands). A pattern (non-SOLID) hatch keeps the boundary-outline placeholder.

(test scene-solid-hatch-renders-as-a-fill-primitive
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.RECTANG" "0,0" "4,3"))
    (clautolisp.autolisp-host:host-command mock '("_.-HATCH" "_P" "SOLID" "_S" "_L" "" ""))
    (let ((fills (remove-if-not (lambda (p) (eq :fill (first p))) (%scene-list mock))))
      (is (= 1 (length fills)))
      (destructuring-bind (type handle layer aci closed pts rgb lweight dashes loops)
          (first fills)
        (declare (ignore handle layer aci rgb lweight dashes))
        (is (eq :fill type))
        (is (eq t closed))
        (is (consp pts))                               ; outer loop kept for pick/hover
        (is (consp loops))                             ; at least one fill loop
        (is (>= (length (first loops)) 6))             ; >= 3 points, flat
        (is (every (lambda (x) (typep x 'double-float)) (first loops)))))))

(test scene-pattern-hatch-renders-as-clipped-line-segments
  ;; An ANSI31 pattern hatch expands into parallel 45-degree line segments
  ;; clipped to the boundary -- NOT a fill, NOT just the boundary outline.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.RECTANG" "0,0" "10,8"))
    (clautolisp.autolisp-host:host-command mock '("_.-HATCH" "_P" "ANSI31" "_S" "_L" "" ""))
    (let* ((prims (%scene-list mock))
           (fills (remove-if-not (lambda (p) (eq :fill (first p))) prims))
           ;; the pattern lines are the 2-point (4-coordinate) :polyline segments;
           ;; the boundary rectangle is a closed 4/5-point polyline (>= 8 coords).
           (segs (remove-if-not (lambda (p)
                                  (and (eq :polyline (first p))
                                       (= 4 (length (sixth p)))))
                                prims)))
      (is (null fills))                                ; a pattern hatch is not filled
      (is (> (length segs) 10))                        ; many clipped parallel lines
      (is (every (lambda (p)                           ; every endpoint within the box
                   (destructuring-bind (x0 y0 x1 y1) (sixth p)
                     (and (<= -1d-6 x0 (+ 10 1d-6)) (<= -1d-6 y0 (+ 8 1d-6))
                          (<= -1d-6 x1 (+ 10 1d-6)) (<= -1d-6 y1 (+ 8 1d-6)))))
                 segs)))))

(test scene-unknown-pattern-hatch-keeps-the-boundary-placeholder
  ;; A hatch whose pattern has no known line family (78 = 0) stays a boundary
  ;; polyline -- no fill, no spurious pattern segments.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.RECTANG" "0,0" "4,3"))
    (clautolisp.autolisp-host:host-command mock '("_.-HATCH" "_P" "NOSUCHPATTERN" "_S" "_L" "" ""))
    (let* ((prims (%scene-list mock))
           (fills (remove-if-not (lambda (p) (eq :fill (first p))) prims))
           (segs (remove-if-not (lambda (p)
                                  (and (eq :polyline (first p))
                                       (= 4 (length (sixth p)))))
                                prims)))
      (is (null fills))
      (is (null segs))                                 ; no pattern lines
      (is (consp prims))                               ; still displayed (boundary box)
      (is (every (lambda (p) (eq :polyline (first p))) prims)))))

(test scene-dash-runs-breaks-an-interval-by-the-dash-pattern
  ;; pattern (2 -1): dash 2, gap 1, repeating from phase 0 -> [0,2] [3,5] [6,8] [9,10].
  (let ((runs (clautolisp.cador::%scene-dash-runs 0d0 10d0 '(2 -1))))
    (is (= 4 (length runs)))
    (is (< (abs (- 0d0 (car (first runs)))) 1d-6))
    (is (< (abs (- 2d0 (cdr (first runs)))) 1d-6))
    (is (< (abs (- 3d0 (car (second runs)))) 1d-6))
    (is (< (abs (- 9d0 (car (fourth runs)))) 1d-6)))
  ;; an empty / zero pattern gives the whole interval (a solid line).
  (let ((runs (clautolisp.cador::%scene-dash-runs 0d0 5d0 '())))
    (is (= 1 (length runs)))
    (is (< (abs (- 5d0 (cdr (first runs)))) 1d-6))))

(test hatch-catalogue-has-the-ansi-family
  ;; ANSI32..ANSI38 were ported onto master's hatch catalogue from the stock
  ;; acad.pat / acadiso.pat (deferred-cadgui-port-onto-master-cador); master had
  ;; only ANSI31/33/37 before.
  (let ((mock (make-cador)))
    (dolist (name '("ANSI32" "ANSI33" "ANSI34" "ANSI35" "ANSI36" "ANSI38"))
      (is (not (eq :unknown (clautolisp.cador::%hatch-pattern-lines mock name)))))
    ;; ANSI33 has two families and family 2 is dashed (lengths after the offset).
    (let ((fams (clautolisp.cador::%hatch-pattern-lines mock "ANSI33")))
      (is (= 2 (length fams)))
      (is (plusp (length (nthcdr 5 (second fams))))))))

(test scene-dashed-pattern-hatch-renders-dashed-segments
  ;; ANSI33: a continuous family plus a dashed family. The dashed family breaks into
  ;; many short segments; still no fill, still clipped to the boundary.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.RECTANG" "0,0" "20,16"))
    (clautolisp.autolisp-host:host-command mock '("_.-HATCH" "_P" "ANSI33" "2" "0" "_S" "_L" "" ""))
    (let* ((prims (%scene-list mock))
           (fills (remove-if-not (lambda (p) (eq :fill (first p))) prims))
           (segs (remove-if-not (lambda (p) (and (eq :polyline (first p))
                                                 (= 4 (length (sixth p))))) prims)))
      (is (null fills))
      (is (> (length segs) 10))
      (is (every (lambda (p)
                   (destructuring-bind (x0 y0 x1 y1) (sixth p)
                     (and (<= -1d-6 x0 (+ 20 1d-6)) (<= -1d-6 y0 (+ 16 1d-6))
                          (<= -1d-6 x1 (+ 20 1d-6)) (<= -1d-6 y1 (+ 16 1d-6)))))
                 segs)))))

;;; deferred-cadgui-text-hatch-rendering -- MTEXT glyph rendering. An MTEXT emits a
;;; (:MTEXT ... (LINE...)) display primitive: the content is split on \P and the
;;; inline formatting codes are stripped, the attachment / height / width / spacing
;;; carried so the shell lays out the paragraph as glyphs instead of a box.

(test scene-mtext-renders-as-an-mtext-primitive
  (let ((mock (make-cador)))
    ;; an explicit TTF style keeps the :mtext primitive (whose span-lines this test reads);
    ;; the default Standard style strokes (item 2). Built with entmake rather than the MTEXT
    ;; command so the style is explicit -- the command path is covered in command-tests.
    (%svt-add-style mock "TTFBODY" "arial.ttf")
    (host-entmake mock (list (cons 0 "MTEXT") (cons 100 "AcDbEntity") (cons 100 "AcDbMText")
                             (cons 8 "0") (cons 10 '(0.0d0 10.0d0 0.0d0))
                             (cons 40 1.0d0) (cons 41 20.0d0) (cons 71 1) (cons 50 0.0d0)
                             (cons 7 "TTFBODY") (cons 1 "First line\\Psecond line")))
    (let ((mtexts (remove-if-not (lambda (p) (eq :mtext (first p))) (%scene-list mock))))
      (is (= 1 (length mtexts)))
      (destructuring-bind (type handle layer aci closed box rgb lw dashes
                           ix iy height rot refw attach spacing lines)
          (first mtexts)
        (declare (ignore handle layer aci rgb lw dashes ix iy refw spacing))
        (is (eq :mtext type))
        (is (eq t closed))
        (is (consp box))
        ;; lines is now a list of span-lines; each span-line a list of spans.
        (is (= 2 (length lines)))
        (is (string= "First line" (first (first (first lines)))))
        (is (string= "second line" (first (first (second lines)))))
        (is (= 1 attach))
        (is (plusp height))
        (is (= 0.0d0 rot))))))

(test scene-mtext-plain-lines-strip-inline-formatting-codes
  ;; The plain-text flatten (used for the pick / extents box) still drops the codes.
  (let ((lines (clautolisp.cador::%scene-mtext-lines
                "Red {\\C1;word} and \\H1.5;tall\\Pline two")))
    (is (= 2 (length lines)))
    (is (string= "Red word and tall" (first lines)))
    (is (string= "line two" (second lines)))))

(defun %mtext-first-mtext-lines (mock content &rest extra-groups)
  "Scene the MTEXT with CONTENT under an explicit TTF style -- so the :mtext primitive,
which carries the parsed span-lines this helper returns, is produced rather than strokes
(the default Standard style strokes; deferred-cadgui-mtext-shx-and-default-stroke item 2)
-- and return its span-lines. The span parser itself is font-independent."
  (%svt-add-style mock "TTFPARSE" "arial.ttf")
  (host-entmake mock
                (list* (cons 0 "MTEXT") (cons 100 "AcDbEntity") (cons 100 "AcDbMText")
                       (cons 8 "0") (cons 10 '(0.0d0 0.0d0)) (cons 40 2.0d0) (cons 71 1)
                       (cons 7 "TTFPARSE") (cons 1 content) extra-groups))
  (let ((mtexts (remove-if-not (lambda (p) (eq :mtext (first p))) (%scene-list mock))))
    (car (last (first mtexts)))))

(test scene-mtext-colour-code-sets-the-span-aci
  (let* ((lines (%mtext-first-mtext-lines (make-cador) "plain \\C1;red tail"))
         (spans (first lines)))
    (is (= 1 (length lines)))
    ;; "plain " inherits (-1), "red tail" is ACI 1.
    (is (string= "plain " (first (first spans))))
    (is (= -1 (fifth (first spans))))
    (is (string= "red tail" (first (second spans))))
    (is (= 1 (fifth (second spans))))))

(test scene-mtext-height-code-sets-the-span-height-factor
  ;; entity height 2.0; \H3; -> absolute 3.0 -> factor 1.5; \H2x; -> relative 2x.
  (let* ((lines (%mtext-first-mtext-lines (make-cador) "a\\H3;b\\H2x;c"))
         (spans (first lines)))
    (is (string= "a" (first (first spans))))
    (is (= 1.0d0 (second (first spans))))
    (is (string= "b" (first (second spans))))
    (is (= 1.5d0 (second (second spans))))
    (is (string= "c" (first (third spans))))
    (is (= 3.0d0 (second (third spans))))))

(test scene-mtext-stacked-fraction-is-a-stack-span
  (let* ((lines (%mtext-first-mtext-lines (make-cador) "x \\S1/2; y"))
         (spans (first lines))
         (stack (find "stack" spans :key #'seventh :test #'string=)))
    (is (not (null stack)))
    (is (string= "1" (eighth stack)))
    (is (string= "2" (ninth stack)))
    (is (= 1 (tenth stack)))))      ; bar = 1 (/ fraction)

(test scene-mtext-group-braces-restore-formatting
  (let* ((lines (%mtext-first-mtext-lines (make-cador) "a{\\C1;b}c"))
         (spans (first lines)))
    (is (string= "a" (first (first spans))))
    (is (= -1 (fifth (first spans))))
    (is (string= "b" (first (second spans))))
    (is (= 1 (fifth (second spans))))
    (is (string= "c" (first (third spans))))
    (is (= -1 (fifth (third spans))))))

(test scene-mtext-bold-flag-from-font-code
  (let* ((lines (%mtext-first-mtext-lines (make-cador) "n\\fArial|b1|i0;B"))
         (spans (first lines)))
    (is (= 0 (sixth (first spans))))      ; "n" no flags
    (is (= 8 (logand 8 (sixth (second spans)))))))   ; "B" bold bit set

(test scene-dimension-measurement-text-renders-as-mtext-not-a-box
  ;; A linear dimension expands through %scene-block-items; its block carries an
  ;; MTEXT with the measured value ("10.0000" for a 10-unit span). Before the
  ;; block-member TEXT/MTEXT handling was added, a block MTEXT was drawn as its
  ;; bounding-box polyline -- the empty box pjb saw where the number should be.
  ;; Now it is emitted as its glyphs, so the measurement shows.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._dimlinear" "0,0" "10,0" "0,5"))
    (let* ((prims (%scene-list mock))
           (mtexts (remove-if-not (lambda (p) (eq (first p) :mtext)) prims)))
      (is (= 1 (length mtexts)))                        ; exactly one dimension text
      (is (search "10.0000" (format nil "~S" (first mtexts)))))))  ; the measured value
