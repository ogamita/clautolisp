(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

;;;; Dynamic-block tests, recovered from the pre-2.7.0-merge epic history
;;;; (clautolisp 2.5.205 .. 2.5.315) when command-dynamic-block.lisp was
;;;; re-ported to master's cador. See deferred-cadgui-dynamic-blocks.


(test command-dynamic-block-round-trips-a-linear-move
  ;; A linear parameter + a move action: instantiating with a property value produces
  ;; an anonymous *U representation whose selected member is translated by it.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYN"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYN"
     :parameters (list (list :name "D" :type :linear :base 0.0d0 :value 0.0d0
                             :direction '(1.0d0 0.0d0)))
     :actions (list (list :type :move :parameter "D" :selection '(0))))
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYN" '(("D" . 5.0d0))))
           (members (clautolisp.cador::%block-member-entities mock rep)))
      (is (= 1 (length members)))
      (let* ((line (first members))
             (p1 (clautolisp.cador::%entity-group-value line 10))
             (p2 (clautolisp.cador::%entity-group-value line 11)))
        (is (< (abs (- (first p1) 5.0d0)) 1d-6))    ; start 0 -> 5
        (is (< (abs (- (first p2) 6.0d0)) 1d-6))))))  ; end 1 -> 6

(test command-clal-dynblock-authors-and-instantiates-a-dynamic-block
  ;; The user-facing authoring path: CLAL-DYNBLOCK marks a block dynamic from descriptor
  ;; strings and CLAL-DYNINSERT instantiates it.  A linear D + move on member 0,
  ;; instantiated at D=5, moves the base line 0,0->1,0 to 5,0->6,0.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYNC"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.autolisp-host:host-command
     mock
     (list "._clal-dynblock" "DYNC"
           "((:name \"D\" :type :linear :base 0.0 :value 0.0 :direction (1.0 0.0)))"
           "((:type :move :parameter \"D\" :selection (0)))"))
    (is (clautolisp.cador::%block-record-dynamic-p mock "DYNC"))
    (clautolisp.autolisp-host:host-command
     mock (list "._clal-dyninsert" "DYNC" "((\"D\" . 5.0))" "0" "0"))
    (let* ((ins (host-entlast mock))
           (e (clautolisp.cador::cador-find-entity-by-handle
               mock (clautolisp.autolisp-runtime:autolisp-ename-value ins)))
           (rep (clautolisp.cador::%entity-group-value e 2))
           (members (clautolisp.cador::%block-member-entities mock rep)))
      (is (= 1 (length members)))
      (let* ((line (first members))
             (p1 (clautolisp.cador::%entity-group-value line 10))
             (p2 (clautolisp.cador::%entity-group-value line 11)))
        (is (< (abs (- (first p1) 5.0d0)) 1d-6))      ; start 0 -> 5
        (is (< (abs (- (first p2) 6.0d0)) 1d-6)))      ; end 1 -> 6
      ;; a malformed descriptor is a no-op (no error), leaving a fresh block non-dynamic
      (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYND"))
      (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
      (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
      (clautolisp.autolisp-host:host-command
       mock (list "._clal-dynblock" "DYND" "((:name" "oops"))   ; unbalanced sexp
      (is (not (clautolisp.cador::%block-record-dynamic-p mock "DYND"))))))

(test command-dynamic-block-round-trips-a-rotate
  ;; A rotation parameter + a rotate action: instantiating with a property value rotates
  ;; the selected member about the parameter's location by (value - base) degrees.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYNR"))
    (clautolisp.autolisp-host:host-command mock '("._line" "1,0" "2,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNR"
     :parameters (list (list :name "R" :type :rotation :base 0.0d0 :value 0.0d0
                             :location '(0.0d0 0.0d0)))
     :actions (list (list :type :rotate :parameter "R" :selection '(0))))
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNR" '(("R" . 90.0d0))))
           (members (clautolisp.cador::%block-member-entities mock rep)))
      (is (= 1 (length members)))
      (let* ((line (first members))
             (p1 (clautolisp.cador::%entity-group-value line 10))
             (p2 (clautolisp.cador::%entity-group-value line 11)))
        ;; 90 deg about the origin: (1,0) -> (0,1), (2,0) -> (0,2)
        (is (< (abs (- (first p1) 0.0d0)) 1d-6))
        (is (< (abs (- (second p1) 1.0d0)) 1d-6))
        (is (< (abs (- (first p2) 0.0d0)) 1d-6))
        (is (< (abs (- (second p2) 2.0d0)) 1d-6))))))

(test command-dynamic-block-round-trips-a-flip
  ;; A flip parameter + a flip action: in the flipped state the selected member is
  ;; mirrored about the parameter's reflection line; in the base state it is unchanged.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYNF"))
    (clautolisp.autolisp-host:host-command mock '("._line" "1,0" "3,2" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNF"
     :parameters (list (list :name "F" :type :flip :base 0 :value 0
                             :axis-point '(0.0d0 0.0d0) :axis-direction '(0.0d0 1.0d0)))
     :actions (list (list :type :flip :parameter "F" :selection '(0))))
    ;; base state (0): unchanged
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNF" '(("F" . 0))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10)))
      (is (< (abs (- (first p1) 1.0d0)) 1d-6)))
    ;; flipped about the Y axis (x = 0): (1,0)-(3,2) -> (-1,0)-(-3,2)
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNF" '(("F" . 1))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10))
           (p2 (clautolisp.cador::%entity-group-value line 11)))
      (is (< (abs (- (first p1) -1.0d0)) 1d-6))
      (is (< (abs (- (second p1) 0.0d0)) 1d-6))
      (is (< (abs (- (first p2) -3.0d0)) 1d-6))
      (is (< (abs (- (second p2) 2.0d0)) 1d-6)))))

(test command-dynamic-block-round-trips-a-scale
  ;; A linear-scale parameter + a scale action: instantiating with a property value scales
  ;; the selected member about the parameter's location by value / base (points and the
  ;; size group 40).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYNS"))
    (clautolisp.autolisp-host:host-command mock '("._circle" "2,0" "1"))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNS"
     :parameters (list (list :name "S" :type :linear-scale :base 1.0d0 :value 1.0d0
                             :location '(0.0d0 0.0d0)))
     :actions (list (list :type :scale :parameter "S" :selection '(0))))
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNS" '(("S" . 2.0d0))))
           (circle (first (clautolisp.cador::%block-member-entities mock rep)))
           (c (clautolisp.cador::%entity-group-value circle 10))
           (r (clautolisp.cador::%entity-group-value circle 40)))
      ;; factor 2 about the origin: centre 2,0 -> 4,0 ; radius 1 -> 2
      (is (< (abs (- (first c) 4.0d0)) 1d-6))
      (is (< (abs (- (second c) 0.0d0)) 1d-6))
      (is (< (abs (- r 2.0d0)) 1d-6)))))

(test command-dynamic-block-round-trips-an-array
  ;; A linear parameter + an array action: instantiating with a property value adds
  ;; floor((value - base) / spacing) copies of the selected member along the direction.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYNA"))
    (clautolisp.autolisp-host:host-command mock '("._circle" "0,0" "1"))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNA"
     :parameters (list (list :name "A" :type :linear :base 0.0d0 :value 0.0d0
                             :direction '(1.0d0 0.0d0)))
     :actions (list (list :type :array :parameter "A" :selection '(0) :spacing 5.0d0)))
    ;; value 15, spacing 5 -> 3 copies at x = 5, 10, 15, plus the original at x = 0
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNA" '(("A" . 15.0d0))))
           (members (clautolisp.cador::%block-member-entities mock rep))
           (xs (sort (mapcar (lambda (e) (first (clautolisp.cador::%entity-group-value e 10)))
                             members)
                     #'<)))
      (is (= 4 (length members)))
      (is (every (lambda (a b) (< (abs (- a b)) 1d-6)) xs '(0.0d0 5.0d0 10.0d0 15.0d0))))))

(test command-dynamic-block-lookup-table-drives-another-parameter
  ;; A lookup parameter whose value selects a table row that drives another parameter: the
  ;; lookup pre-sets "D", which a move action then applies -- so picking the lookup value
  ;; chooses a configuration.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYNL"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNL"
     :parameters (list (list :name "D" :type :linear :base 0.0d0 :value 0.0d0
                             :direction '(1.0d0 0.0d0))
                       (list :name "Size" :type :lookup :value "Small"
                             :table '(("Small" ("D" . 2.0d0)) ("Large" ("D" . 8.0d0)))))
     :actions (list (list :type :move :parameter "D" :selection '(0))))
    ;; Size Large -> the table sets D = 8 -> the member is moved 8 along X
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNL" '(("Size" . "Large"))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10)))
      (is (< (abs (- (first p1) 8.0d0)) 1d-6)))
    ;; Size Small -> D = 2
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNL" '(("Size" . "Small"))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10)))
      (is (< (abs (- (first p1) 2.0d0)) 1d-6)))))

(test command-dynamic-block-round-trips-a-stretch
  ;; A linear parameter + a stretch action: only the member points inside the stretch
  ;; frame move, so a line with one endpoint in the frame is stretched, not moved.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYNT"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "10,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNT"
     :parameters (list (list :name "D" :type :linear :base 0.0d0 :value 0.0d0
                             :direction '(1.0d0 0.0d0)))
     :actions (list (list :type :stretch :parameter "D" :selection '(0)
                          :frame '(5.0d0 -1.0d0 15.0d0 1.0d0))))
    ;; value 3: the right endpoint (10,0) is in the frame -> (13,0); (0,0) is outside -> stays
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYNT" '(("D" . 3.0d0))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10))
           (p2 (clautolisp.cador::%entity-group-value line 11)))
      (is (< (abs (- (first p1) 0.0d0)) 1d-6))     ; start stays at 0
      (is (< (abs (- (first p2) 13.0d0)) 1d-6)))))  ; end 10 -> 13

(test command-dynamic-block-round-trips-a-point-move
  ;; A point parameter + a move action: the grip is free in X and Y, so instantiating
  ;; with a 2D property value translates the selected member by (value - base).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYNP"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNP"
     :parameters (list (list :name "P" :type :point :base '(0.0d0 0.0d0)
                             :value '(0.0d0 0.0d0)))
     :actions (list (list :type :move :parameter "P" :selection '(0))))
    ;; value (3,4): both endpoints translate by (3,4)
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block
                 mock "DYNP" '(("P" . (3.0d0 4.0d0)))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10))
           (p2 (clautolisp.cador::%entity-group-value line 11)))
      (is (< (abs (- (first p1) 3.0d0)) 1d-6))     ; (0,0) -> (3,4)
      (is (< (abs (- (second p1) 4.0d0)) 1d-6))
      (is (< (abs (- (first p2) 4.0d0)) 1d-6))     ; (1,0) -> (4,4)
      (is (< (abs (- (second p2) 4.0d0)) 1d-6)))))

(test command-dynamic-block-round-trips-a-polar-move
  ;; A polar parameter + a move action: the grip point is (distance angle), angle in
  ;; degrees; the move is polar(value) - polar(base). base (10 @ 0deg) = (10,0); value
  ;; (10 @ 90deg) = (0,10); displacement = (-10,10).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYNPOL"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNPOL"
     :parameters (list (list :name "Q" :type :polar :base-distance 10.0d0 :base-angle 0.0d0
                             :value '(10.0d0 0.0d0)))
     :actions (list (list :type :move :parameter "Q" :selection '(0))))
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block
                 mock "DYNPOL" '(("Q" . (10.0d0 90.0d0)))))
           (line (first (clautolisp.cador::%block-member-entities mock rep)))
           (p1 (clautolisp.cador::%entity-group-value line 10))
           (p2 (clautolisp.cador::%entity-group-value line 11)))
      (is (< (abs (- (first p1) -10.0d0)) 1d-6))   ; (0,0) -> (-10,10)
      (is (< (abs (- (second p1) 10.0d0)) 1d-6))
      (is (< (abs (- (first p2) -9.0d0)) 1d-6))    ; (1,0) -> (-9,10)
      (is (< (abs (- (second p2) 10.0d0)) 1d-6)))))

(test command-dynamic-block-vlax-reports-truth
  ;; IsDynamicBlock is true for a dynamic block (base or representation) and false for a
  ;; plain block; EffectiveName of a *U representation is its dynamic parent.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYN2"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYN2"
     :parameters (list (list :name "D" :type :linear :base 0.0d0 :direction '(1.0d0 0.0d0)))
     :actions (list (list :type :move :parameter "D" :selection '(0))))
    (is (clautolisp.cador::%block-record-dynamic-p mock "DYN2"))
    (is (not (clautolisp.cador::%block-record-dynamic-p mock "NOPE")))
    ;; the AutoCAD.Block object reports IsDynamicBlock
    (let ((obj (clautolisp.cador::%block-object mock "DYN2")))
      (is (gethash "IsDynamicBlock" (clautolisp.cador::cador-com-object-properties obj))))
    (let ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYN2" '(("D" . 3.0d0)))))
      (is (clautolisp.cador::%block-record-dynamic-p mock rep))
      (is (string-equal "DYN2" (clautolisp.cador::%block-effective-name mock rep)))
      ;; a non-representation block's effective name is itself
      (is (string-equal "DYN2" (clautolisp.cador::%block-effective-name mock "DYN2"))))))

(test command-dynamic-block-properties-report-instantiated-values
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYN3"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYN3"
     :parameters (list (list :name "D" :type :linear :base 2.0d0 :value 2.0d0
                             :direction '(1.0d0 0.0d0)))
     :actions nil)
    (let* ((rep (clautolisp.cador::%instantiate-dynamic-block mock "DYN3" '(("D" . 7.0d0))))
           (props (clautolisp.cador::%dynamic-block-properties mock rep)))
      (is (= 1 (length props)))
      (is (string-equal "D" (car (first props))))
      (is (< (abs (- (cdr (first props)) 7.0d0)) 1d-6)))))

(test command-dynamic-block-visibility-state-hides-members
  ;; A visibility parameter + a visibility action: members are visible by default; in a
  ;; state that lists a member as hidden, instantiating drops it from the *U representation.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYNV"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))   ; member 0
    (clautolisp.autolisp-host:host-command mock '("._circle" "3,3" "1"))      ; member 1
    (clautolisp.autolisp-host:host-command mock '("._line" "5,5" "6,6" ""))   ; member 2
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "DYNV"
     :parameters (list (list :name "V" :type :visibility :states '("S1" "S2") :value "S1"))
     :actions (list (list :type :visibility :parameter "V" :hidden '(("S2" . (1))))))
    ;; state S1 hides nothing: all three members present
    (let* ((rep1 (clautolisp.cador::%instantiate-dynamic-block mock "DYNV" '(("V" . "S1"))))
           (m1 (clautolisp.cador::%block-member-entities mock rep1)))
      (is (= 3 (length m1)))
      (is (find :circle m1 :key #'clautolisp.cador::entity-handle-kind)))
    ;; state S2 hides member 1 (the circle): only the two lines remain
    (let* ((rep2 (clautolisp.cador::%instantiate-dynamic-block mock "DYNV" '(("V" . "S2"))))
           (m2 (clautolisp.cador::%block-member-entities mock rep2)))
      (is (= 2 (length m2)))
      (is (not (find :circle m2 :key #'clautolisp.cador::entity-handle-kind)))
      (is (every (lambda (e) (eq :line (clautolisp.cador::entity-handle-kind e))) m2)))))


(test a-dynamic-block-descriptor-round-trips-through-dxf
  ;; deferred-cadgui-dynamic-blocks-residual-cases (persistence): the descriptor is
  ;; flushed into the block's BLOCK_RECORD extension dictionary on save and rebuilt on
  ;; open, so after a DXF round-trip the authored block is still a dynamic block (with
  ;; its parameter) and an inserted *U representation keeps its EffectiveName.
  (let* ((directory (%log-temp-directory))
         (path (concatenate 'string directory "dyn.dxf")))
    (unwind-protect
         (progn
           (ensure-directories-exist directory)
           (let ((mock (make-cador)) (rep nil))
             (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "DYN"))
             (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
             (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
             (clautolisp.cador::%define-dynamic-block
              mock "DYN"
              :parameters (list (list :name "D" :type :linear :base 0.0d0 :value 0.0d0
                                      :direction '(1.0d0 0.0d0)))
              :actions (list (list :type :move :parameter "D" :selection '(0))))
             (setf rep (clautolisp.cador::%instantiate-dynamic-block mock "DYN" '(("D" . 5.0d0))))
             (is (clautolisp.cador::%block-record-dynamic-p mock "DYN"))
             (is (stringp rep))
             (is (equal "DYN" (clautolisp.cador::%block-effective-name mock rep)))
             (clautolisp.cador::cador-save-drawing mock (cador-active-drawing mock)
                                                   path :format :dxf-ascii)
             ;; reopen as a fresh document in the same host
             (let ((other (clautolisp.cador::cador-prepare-document-drawing
                           mock (clautolisp.drawing:read-drawing path))))
               (setf (cador-active-drawing mock) other)
               ;; the authored dynamic block is dynamic again, parameter intact
               (is (clautolisp.cador::%block-record-dynamic-p mock "DYN"))
               (let* ((descriptor (clautolisp.cador::%dynamic-block-descriptor mock "DYN"))
                      (param (first (getf descriptor :parameters))))
                 (is (not (null descriptor)))
                 (is (equal "D" (getf param :name)))
                 (is (eq :linear (getf param :type)))
                 ;; :effective-name NIL round-trips as NIL (not the keyword :NIL)
                 (is (null (getf descriptor :effective-name))))
               ;; the *U representation kept its EffectiveName = the dynamic parent
               (is (equal "DYN" (clautolisp.cador::%block-effective-name mock rep))))))
      (uiop:delete-directory-tree (uiop:ensure-directory-pathname directory)
                                  :validate t :if-does-not-exist :ignore))))

(defun %dynblock-rep-line (mock rep)
  "The first LINE member entity of the *U representation block REP, or NIL."
  (find :line (clautolisp.cador::%block-member-entities mock rep)
        :key #'clautolisp.cador::entity-handle-kind))

(test a-point-parameter-grip-re-instantiates-the-reference-on-drag
  ;; deferred-cadgui-dynamic-blocks-residual-cases (parameter grips, point parameters):
  ;; a point parameter's grip sits at the insert base plus the parameter value, and
  ;; dragging it (the %drag-dynamic-grip behind CLAL-DYNGRIP) sets the value to the
  ;; destination in the insert's coordinates and re-instantiates the reference, so the
  ;; moved member follows.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "PT"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "PT"
     :parameters (list (list :name "P" :type :point :base '(0.0d0 0.0d0)
                             :value '(2.0d0 0.0d0)))
     :actions (list (list :type :move :parameter "P" :selection '(0))))
    ;; instantiate at P=(2,0) and insert at (10,10)
    (clautolisp.autolisp-host:host-command
     mock (list "._clal-dyninsert" "PT" "((\"P\" 2.0 0.0))" "10" "10"))
    (let* ((ins (host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ins)))
           (rep0 (clautolisp.cador::%entity-group-value entity 2)))
      ;; one point grip, at base (10,10) + value (2,0) = (12,10)
      (let ((grips (clautolisp.cador::cador-dynamic-parameter-grips mock entity)))
        (is (= 1 (length grips)))
        (is (equal "P" (first (first grips))))
        (is (< (abs (- (second (first grips)) 12.0d0)) 1d-6))
        (is (< (abs (- (third (first grips)) 10.0d0)) 1d-6)))
      ;; drag the grip (pick near it) to (10,13): the new value is (0,3), so the member
      ;; moves to (0,3)->(1,3) in the new representation, and the insert's block changes
      (let ((newrep (clautolisp.cador::%drag-dynamic-grip
                     mock entity '(12.0d0 10.0d0) '(10.0d0 13.0d0))))
        (is (stringp newrep))
        (is (not (equal rep0 newrep)))
        (is (equal newrep (clautolisp.cador::%entity-group-value entity 2)))
        (let* ((line (%dynblock-rep-line mock newrep))
               (p1 (and line (clautolisp.cador::%entity-group-value line 10)))
               (p2 (and line (clautolisp.cador::%entity-group-value line 11))))
          (is (not (null line)))
          (is (< (abs (- (first p1) 0.0d0)) 1d-6))
          (is (< (abs (- (second p1) 3.0d0)) 1d-6))
          (is (< (abs (- (first p2) 1.0d0)) 1d-6))
          (is (< (abs (- (second p2) 3.0d0)) 1d-6)))))))

(test clal-dyngrip-on-a-non-dynamic-reference-is-a-no-op
  ;; CLAL-DYNGRIP on a plain block reference does nothing and signals no error.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "PLAIN"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.autolisp-host:host-command mock '("_.-INSERT" "PLAIN" "0,0" "1" "1" "0" ""))
    (let* ((ins (host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ins))))
      (is (null (clautolisp.cador::cador-dynamic-parameter-grips mock entity)))
      (is (null (clautolisp.cador::%drag-dynamic-grip
                 mock entity '(0.0d0 0.0d0) '(5.0d0 5.0d0)))))))

(test a-linear-parameter-grip-re-instantiates-the-reference-on-drag
  ;; deferred-cadgui-dynamic-blocks-residual-cases (parameter grips, linear parameters):
  ;; a linear parameter's grip sits at grip-base + direction*value (the moving end of the
  ;; distance); dragging it projects the destination onto the direction to get the new
  ;; scalar distance, re-instantiating the reference so the member moves by
  ;; (value-base)*direction.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "LN"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "LN"
     :parameters (list (list :name "D" :type :linear :base 0.0d0 :value 2.0d0
                             :direction '(1.0d0 0.0d0) :grip-base '(0.0d0 0.0d0)))
     :actions (list (list :type :move :parameter "D" :selection '(0))))
    ;; instantiate at D=2 (dotted: a linear value is a scalar) and insert at (10,10)
    (clautolisp.autolisp-host:host-command
     mock (list "._clal-dyninsert" "LN" "((\"D\" . 2.0))" "10" "10"))
    (let* ((ins (host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ins)))
           (rep0 (clautolisp.cador::%entity-group-value entity 2)))
      ;; one linear grip, at base (10,10) + grip-base (0,0) + dir (1,0) * value 2 = (12,10)
      (let ((grips (clautolisp.cador::cador-dynamic-parameter-grips mock entity)))
        (is (= 1 (length grips)))
        (is (equal "D" (first (first grips))))
        (is (< (abs (- (second (first grips)) 12.0d0)) 1d-6))
        (is (< (abs (- (third (first grips)) 10.0d0)) 1d-6)))
      ;; drag to (15,12): the destination projected onto (1,0) from the grip origin (10,10)
      ;; is 5, so D becomes 5 and the member moves by (5-0)*(1,0) -> line (5,0)->(6,0). The
      ;; perpendicular component (y) is dropped, as a linear grip is constrained to its axis.
      (let ((newrep (clautolisp.cador::%drag-dynamic-grip
                     mock entity '(12.0d0 10.0d0) '(15.0d0 12.0d0))))
        (is (stringp newrep))
        (is (not (equal rep0 newrep)))
        (is (equal newrep (clautolisp.cador::%entity-group-value entity 2)))
        (let* ((line (%dynblock-rep-line mock newrep))
               (p1 (and line (clautolisp.cador::%entity-group-value line 10)))
               (p2 (and line (clautolisp.cador::%entity-group-value line 11))))
          (is (not (null line)))
          (is (< (abs (- (first p1) 5.0d0)) 1d-6))
          (is (< (abs (- (second p1) 0.0d0)) 1d-6))
          (is (< (abs (- (first p2) 6.0d0)) 1d-6))
          (is (< (abs (- (second p2) 0.0d0)) 1d-6)))))))

(test a-rotation-parameter-grip-re-instantiates-the-reference-on-drag
  ;; deferred-cadgui-dynamic-blocks-residual-cases (parameter grips, rotation parameters):
  ;; a rotation parameter's grip is a handle at :grip-radius and the current angle about
  ;; :location; dragging it sets the value to the angle from :location to the destination,
  ;; re-instantiating the reference so the member rotates by (value-base) degrees.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "RT"))
    (clautolisp.autolisp-host:host-command mock '("._line" "1,0" "2,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "RT"
     :parameters (list (list :name "R" :type :rotation :base 0.0d0 :value 0.0d0
                             :location '(0.0d0 0.0d0) :grip-radius 1.0d0))
     :actions (list (list :type :rotate :parameter "R" :selection '(0))))
    ;; instantiate at R=0 (no rotation) and insert at (10,10)
    (clautolisp.autolisp-host:host-command
     mock (list "._clal-dyninsert" "RT" "((\"R\" . 0.0))" "10" "10"))
    (let* ((ins (host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ins)))
           (rep0 (clautolisp.cador::%entity-group-value entity 2)))
      ;; grip at base(10,10) + location(0,0) + grip-radius 1 at angle 0 = (11,10)
      (let ((grips (clautolisp.cador::cador-dynamic-parameter-grips mock entity)))
        (is (= 1 (length grips)))
        (is (equal "R" (first (first grips))))
        (is (< (abs (- (second (first grips)) 11.0d0)) 1d-6))
        (is (< (abs (- (third (first grips)) 10.0d0)) 1d-6)))
      ;; drag straight up to (10,11): the angle from location (10,10) is 90 degrees, so the
      ;; member rotates 90 degrees about (0,0): line (1,0)->(2,0) becomes (0,1)->(0,2)
      (let ((newrep (clautolisp.cador::%drag-dynamic-grip
                     mock entity '(11.0d0 10.0d0) '(10.0d0 11.0d0))))
        (is (stringp newrep))
        (is (not (equal rep0 newrep)))
        (let* ((line (%dynblock-rep-line mock newrep))
               (p1 (and line (clautolisp.cador::%entity-group-value line 10)))
               (p2 (and line (clautolisp.cador::%entity-group-value line 11))))
          (is (not (null line)))
          (is (< (abs (- (first p1) 0.0d0)) 1d-6))
          (is (< (abs (- (second p1) 1.0d0)) 1d-6))
          (is (< (abs (- (first p2) 0.0d0)) 1d-6))
          (is (< (abs (- (second p2) 2.0d0)) 1d-6)))))))

(test a-polar-parameter-grip-re-instantiates-the-reference-on-drag
  ;; deferred-cadgui-dynamic-blocks-residual-cases (parameter grips, polar parameters):
  ;; a polar parameter's grip is :grip-base plus the current (distance angle) resolved to a
  ;; vector; dragging it sets the value to the destination's distance and angle,
  ;; re-instantiating the reference so the member moves by resolve(value) - resolve(base).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "PL"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "PL"
     :parameters (list (list :name "P" :type :polar :base-distance 0.0d0 :base-angle 0.0d0
                             :value '(2.0d0 0.0d0) :grip-base '(0.0d0 0.0d0)))
     :actions (list (list :type :move :parameter "P" :selection '(0))))
    ;; instantiate at (distance 2, angle 0) and insert at (10,10)
    (clautolisp.autolisp-host:host-command
     mock (list "._clal-dyninsert" "PL" "((\"P\" 2.0 0.0))" "10" "10"))
    (let* ((ins (host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ins)))
           (rep0 (clautolisp.cador::%entity-group-value entity 2)))
      ;; grip at base(10,10) + grip-base(0,0) + resolve(2 @ 0deg)=(2,0) = (12,10)
      (let ((grips (clautolisp.cador::cador-dynamic-parameter-grips mock entity)))
        (is (= 1 (length grips)))
        (is (equal "P" (first (first grips))))
        (is (< (abs (- (second (first grips)) 12.0d0)) 1d-6))
        (is (< (abs (- (third (first grips)) 10.0d0)) 1d-6)))
      ;; drag to (10,13): distance 3 at 90 degrees, so the member moves by (0,3):
      ;; line (0,0)->(1,0) becomes (0,3)->(1,3)
      (let ((newrep (clautolisp.cador::%drag-dynamic-grip
                     mock entity '(12.0d0 10.0d0) '(10.0d0 13.0d0))))
        (is (stringp newrep))
        (is (not (equal rep0 newrep)))
        (let* ((line (%dynblock-rep-line mock newrep))
               (p1 (and line (clautolisp.cador::%entity-group-value line 10)))
               (p2 (and line (clautolisp.cador::%entity-group-value line 11))))
          (is (not (null line)))
          (is (< (abs (- (first p1) 0.0d0)) 1d-6))
          (is (< (abs (- (second p1) 3.0d0)) 1d-6))
          (is (< (abs (- (first p2) 1.0d0)) 1d-6))
          (is (< (abs (- (second p2) 3.0d0)) 1d-6)))))))

(test an-alignment-parameter-rotates-the-whole-block-to-its-value
  ;; deferred-cadgui-dynamic-blocks-residual-cases (:alignment parameter): an alignment
  ;; parameter rotates the WHOLE block (every member, no :selection and no action) about its
  ;; :base by (value - base-angle) degrees. With value 90 and base-angle 0 about (0,0) BOTH
  ;; lines rotate 90 degrees -- unlike a :rotate action, which moves only its selected member.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "AL"))
    (clautolisp.autolisp-host:host-command mock '("._line" "1,0" "2,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,1" "0,2" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "AL"
     :parameters (list (list :name "A" :type :alignment :base '(0.0d0 0.0d0)
                             :base-angle 0.0d0 :value 90.0d0 :grip-radius 1.0d0))
     :actions '())
    (let ((rep (clautolisp.cador::%instantiate-dynamic-block mock "AL" '(("A" . 90.0d0)))))
      (is (stringp rep))
      (let* ((lines (loop for e in (clautolisp.cador::%block-member-entities mock rep)
                          when (eq (clautolisp.cador::entity-handle-kind e) :line)
                            collect (list (clautolisp.cador::%entity-group-value e 10)
                                          (clautolisp.cador::%entity-group-value e 11))))
             (match (lambda (p1 p2)
                      (some (lambda (ln)
                              (and (< (abs (- (first (first ln)) (first p1))) 1d-6)
                                   (< (abs (- (second (first ln)) (second p1))) 1d-6)
                                   (< (abs (- (first (second ln)) (first p2))) 1d-6)
                                   (< (abs (- (second (second ln)) (second p2))) 1d-6)))
                            lines))))
        (is (= 2 (length lines)))
        ;; line (1,0)->(2,0) rotates to (0,1)->(0,2)
        (is (funcall match '(0.0d0 1.0d0) '(0.0d0 2.0d0)))
        ;; line (0,1)->(0,2) rotates to (-1,0)->(-2,0)
        (is (funcall match '(-1.0d0 0.0d0) '(-2.0d0 0.0d0)))))))

(test an-alignment-parameter-grip-re-instantiates-the-reference-on-drag
  ;; deferred-cadgui-dynamic-blocks-residual-cases (:alignment parameter grip): the alignment
  ;; grip is a handle at :grip-radius and the current angle about :base; dragging it points
  ;; the block's alignment direction at the destination and rotates the whole block about
  ;; :base, re-instantiating the reference.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "AL"))
    (clautolisp.autolisp-host:host-command mock '("._line" "1,0" "2,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "AL"
     :parameters (list (list :name "A" :type :alignment :base '(0.0d0 0.0d0)
                             :base-angle 0.0d0 :value 0.0d0 :grip-radius 1.0d0))
     :actions '())
    ;; instantiate at alignment 0 (no rotation) and insert at (10,10)
    (clautolisp.autolisp-host:host-command
     mock (list "._clal-dyninsert" "AL" "((\"A\" . 0.0))" "10" "10"))
    (let* ((ins (host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ins)))
           (rep0 (clautolisp.cador::%entity-group-value entity 2)))
      ;; grip at base(10,10) + alignment base(0,0) + grip-radius 1 at angle 0 = (11,10)
      (let ((grips (clautolisp.cador::cador-dynamic-parameter-grips mock entity)))
        (is (= 1 (length grips)))
        (is (equal "A" (first (first grips))))
        (is (< (abs (- (second (first grips)) 11.0d0)) 1d-6))
        (is (< (abs (- (third (first grips)) 10.0d0)) 1d-6)))
      ;; drag up to (10,11): the angle from base (10,10) is 90 degrees, so the whole block
      ;; rotates 90 degrees about (0,0): line (1,0)->(2,0) becomes (0,1)->(0,2)
      (let ((newrep (clautolisp.cador::%drag-dynamic-grip
                     mock entity '(11.0d0 10.0d0) '(10.0d0 11.0d0))))
        (is (stringp newrep))
        (is (not (equal rep0 newrep)))
        (let* ((line (%dynblock-rep-line mock newrep))
               (p1 (and line (clautolisp.cador::%entity-group-value line 10)))
               (p2 (and line (clautolisp.cador::%entity-group-value line 11))))
          (is (not (null line)))
          (is (< (abs (- (first p1) 0.0d0)) 1d-6))
          (is (< (abs (- (second p1) 1.0d0)) 1d-6))
          (is (< (abs (- (first p2) 0.0d0)) 1d-6))
          (is (< (abs (- (second p2) 2.0d0)) 1d-6)))))))

(defun %dynblock-rep-line-count (mock rep)
  "How many LINE members the *U representation block REP has."
  (count :line (clautolisp.cador::%block-member-entities mock rep)
         :key #'clautolisp.cador::entity-handle-kind))

(test a-flip-discrete-grip-toggles-and-re-instantiates-the-reference
  ;; deferred-cadgui-dynamic-blocks-residual-cases (discrete-state grips, flip): a flip
  ;; parameter's discrete grip reports choices (0 1); setting it to 1 (CLAL-DYNSTATE) mirrors
  ;; the selected member about the reflection line and re-instantiates.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "FP"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "FP"
     :parameters (list (list :name "F" :type :flip :base 0 :value 0
                             :axis-point '(0.0d0 0.0d0) :axis-direction '(0.0d0 1.0d0)))
     :actions (list (list :type :flip :parameter "F" :selection '(0))))
    (clautolisp.autolisp-host:host-command
     mock (list "._clal-dyninsert" "FP" "((\"F\" . 0))" "10" "10"))
    (let* ((ins (host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ins))))
      ;; the discrete grip: name F, type :flip, current 0, choices (0 1), at axis-point world
      (let ((grips (clautolisp.cador::cador-dynamic-discrete-grips mock entity)))
        (is (= 1 (length grips)))
        (destructuring-bind (name type current choices x y) (first grips)
          (is (equal "F" name))
          (is (eq :flip type))
          (is (eql 0 current))
          (is (equal '(0 1) choices))
          (is (< (abs (- x 10.0d0)) 1d-6))
          (is (< (abs (- y 10.0d0)) 1d-6))))
      ;; set F=1: the member mirrors about the y-axis through the origin -> (0,0)->(-1,0)
      (let ((newrep (clautolisp.cador::%set-dynamic-parameter mock entity "F" 1)))
        (is (stringp newrep))
        (let* ((line (%dynblock-rep-line mock newrep))
               (p1 (and line (clautolisp.cador::%entity-group-value line 10)))
               (p2 (and line (clautolisp.cador::%entity-group-value line 11))))
          (is (not (null line)))
          (is (< (abs (- (first p1) 0.0d0)) 1d-6))
          (is (< (abs (- (first p2) -1.0d0)) 1d-6))
          (is (< (abs (- (second p2) 0.0d0)) 1d-6)))))))

(test a-visibility-discrete-grip-switches-state-and-re-instantiates
  ;; discrete-state grips, visibility: a visibility parameter's grip reports its :states;
  ;; switching to a state that hides a member (CLAL-DYNSTATE) drops it from the representation.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "VB"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "0,1" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "VB"
     :parameters (list (list :name "V" :type :visibility
                             :states '("all" "just-a") :value "all"
                             :grip-base '(0.0d0 0.0d0)))
     :actions (list (list :type :visibility :parameter "V"
                          :hidden '(("just-a" . (1))))))
    (clautolisp.autolisp-host:host-command
     mock (list "._clal-dyninsert" "VB" "((\"V\" . \"all\"))" "5" "5"))
    (let* ((ins (host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ins)))
           (rep0 (clautolisp.cador::%entity-group-value entity 2)))
      (is (= 2 (%dynblock-rep-line-count mock rep0)))     ; "all" -> both lines
      (let ((grips (clautolisp.cador::cador-dynamic-discrete-grips mock entity)))
        (is (= 1 (length grips)))
        (destructuring-bind (name type current choices x y) (first grips)
          (declare (ignore x y))
          (is (equal "V" name))
          (is (eq :visibility type))
          (is (equal "all" current))
          (is (equal '("all" "just-a") choices))))
      ;; switch to "just-a": member index 1 (the second line) is hidden -> one line left
      (let ((newrep (clautolisp.cador::%set-dynamic-parameter mock entity "V" "just-a")))
        (is (stringp newrep))
        (is (= 1 (%dynblock-rep-line-count mock newrep)))))))

(test a-lookup-discrete-grip-drives-another-parameter-and-re-instantiates
  ;; discrete-state grips, lookup: a lookup parameter's grip reports its :table keys; picking
  ;; a key (CLAL-DYNSTATE) drives the OTHER parameters from that row and re-instantiates.
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "LK"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "LK"
     :parameters (list (list :name "D" :type :linear :base 0.0d0 :value 0.0d0
                             :direction '(1.0d0 0.0d0))
                       (list :name "L" :type :lookup :value "small"
                             :grip-base '(0.0d0 0.0d0)
                             :table '(("small" ("D" . 0.0)) ("big" ("D" . 5.0)))))
     :actions (list (list :type :move :parameter "D" :selection '(0))))
    (clautolisp.autolisp-host:host-command
     mock (list "._clal-dyninsert" "LK" "((\"L\" . \"small\"))" "0" "0"))
    (let* ((ins (host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ins))))
      ;; the lookup is a discrete grip; the linear D is a continuous (drag) grip, not discrete
      (let ((grips (clautolisp.cador::cador-dynamic-discrete-grips mock entity)))
        (is (= 1 (length grips)))
        (destructuring-bind (name type current choices x y) (first grips)
          (declare (ignore x y))
          (is (equal "L" name))
          (is (eq :lookup type))
          (is (equal "small" current))
          (is (equal '("small" "big") choices))))
      ;; pick "big": the row sets D=5, so the member moves by (5,0) -> line (5,0)->(6,0)
      (let ((newrep (clautolisp.cador::%set-dynamic-parameter mock entity "L" "big")))
        (is (stringp newrep))
        (let* ((line (%dynblock-rep-line mock newrep))
               (p1 (and line (clautolisp.cador::%entity-group-value line 10)))
               (p2 (and line (clautolisp.cador::%entity-group-value line 11))))
          (is (not (null line)))
          (is (< (abs (- (first p1) 5.0d0)) 1d-6))
          (is (< (abs (- (first p2) 6.0d0)) 1d-6)))))))

(test clal-dynstate-rejects-an-unknown-value-and-a-continuous-parameter
  ;; CLAL-DYNSTATE / %set-dynamic-parameter only acts on a discrete parameter and only for a
  ;; value among its choices; anything else is a no-op (NIL).
  (let ((mock (make-cador)))
    (clautolisp.autolisp-host:host-command mock '("_.-BEDIT" "FP2"))
    (clautolisp.autolisp-host:host-command mock '("._line" "0,0" "1,0" ""))
    (clautolisp.autolisp-host:host-command mock '("_.BCLOSE" "_S"))
    (clautolisp.cador::%define-dynamic-block
     mock "FP2"
     :parameters (list (list :name "F" :type :flip :base 0 :value 0
                             :axis-point '(0.0d0 0.0d0) :axis-direction '(0.0d0 1.0d0))
                       (list :name "P" :type :point :base '(0.0d0 0.0d0) :value '(0.0d0 0.0d0)))
     :actions (list (list :type :flip :parameter "F" :selection '(0))))
    (clautolisp.autolisp-host:host-command
     mock (list "._clal-dyninsert" "FP2" "((\"F\" . 0))" "0" "0"))
    (let* ((ins (host-entlast mock))
           (entity (clautolisp.cador::cador-find-entity-by-handle
                    mock (clautolisp.autolisp-runtime:autolisp-ename-value ins))))
      (is (null (clautolisp.cador::%set-dynamic-parameter mock entity "F" 7)))    ; not a choice
      (is (null (clautolisp.cador::%set-dynamic-parameter mock entity "P" 1)))    ; not discrete
      (is (null (clautolisp.cador::%set-dynamic-parameter mock entity "Z" 1)))))) ; unknown
