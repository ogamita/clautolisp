;;;; probe-activex-step2i.lsp -- activex-emulation-2, slice 5: exploded blocks, mirrored
;;;; texts by MIRRTEXT, offset polylines, arrays with levels. (2026-12-23)
(vl-load-com)
;; each line reaches the disk before the next call: what stops the CAD is the last "?" line
(close (open okw-result-file "w"))
(defun ax-out (s / f) (setq f (open okw-result-file "a")) (write-line s f) (close f))
(defun ax-val (x / v)
  (cond ((= (type x) 'VARIANT) (list 'variant (vlax-variant-type x) (ax-val (vlax-variant-value x))))
        ((= (type x) 'SAFEARRAY) (list 'safearray (vlax-safearray-type x) (vlax-safearray->list x)))
        ((= (type x) 'VLA-OBJECT) (setq v (vl-catch-all-apply 'vlax-get (list x 'ObjectName)))
         (list 'object (if (vl-catch-all-error-p v) "?" v) (progn (setq v (vl-catch-all-apply 'vlax-get (list x 'Name))) (if (vl-catch-all-error-p v) "?" (if (= (type v) 'STR) (vl-filename-base v) v)))))
        ((= (type x) 'LIST) (if (listp (cdr x)) (mapcar 'ax-val x) x))
        ((= (type x) 'ENAME) 'ename)
        (t x)))
(defun ax-try (src / r)
  (ax-out (strcat "? " src))
  (setq r (vl-catch-all-apply '(lambda () (ax-val (eval (read src)))) nil))
  (ax-out (strcat src " => " (if (vl-catch-all-error-p r) (strcat "ERR " (vl-catch-all-error-message r)) (vl-prin1-to-string r)))))
(ax-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "ACADVER"))))
(setvar "CMDECHO" 0)
(setq ax-app (vlax-get-acad-object) ax-doc (vla-get-activedocument ax-app) ax-ms (vla-get-modelspace ax-doc) ax-sent nil)
;; an entity: its groups that say something of its geometry; and those of its vertices
(defun ax-dump (e)
  (vl-remove-if '(lambda (g) (or (= (type (cdr g)) 'ENAME) (member (car g) '(5 100 102 8 67 410 91 3 7)))) (entget e)))
(defun ax-ent (o / e r)
  (setq e (vlax-vla-object->ename o) r (list (ax-dump e)))
  (if (= (cdr (assoc 0 (entget e))) "POLYLINE")
    (progn (setq e (entnext e))
      (while (= (cdr (assoc 0 (entget e))) "VERTEX")
        (setq r (cons (vl-remove-if-not '(lambda (g) (member (car g) '(10 42 70))) (ax-dump e)) r) e (entnext e)))))
  (reverse r))
(defun ax-pts (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length l)))) l)))
(defun ax-objs (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbobject (cons 0 (1- (length l)))) l)))
(setvar "OSMODE" 0)
(setq ax-b (vla-add (vla-get-blocks ax-doc) (vlax-3d-point 0 0 0) "AXB"))
(vla-addline ax-b (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0))
(vla-addcircle ax-b (vlax-3d-point 1 0 0) 0.5)
(defun ax-p (x y z) (vlax-3d-point x y z))
;; a new entity of the kind K
(defun ax-mk (k / h)
  (cond ((= k 'line) (vla-addline ax-ms (ax-p 1 1 0) (ax-p 4 1 0)))
        ((= k 'circle) (vla-addcircle ax-ms (ax-p 1 2 0) 2.0))
        ((= k 'arc) (vla-addarc ax-ms (ax-p 1 2 0) 2.0 0.5 1.5))
        ((= k 'ellipse) (vla-addellipse ax-ms (ax-p 1 2 0) (ax-p 4 0 0) 0.5))
        ((= k 'lw) (setq h (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 4. 0. 4. 3.)))) (vla-setbulge h 0 0.5) h)
        ((= k 'lwc) (setq h (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 4. 0. 4. 3. 0. 3.)))) (vla-put-closed h :vlax-true) h)
        ((= k 'poly) (vla-addpolyline ax-ms (ax-pts '(0. 0. 0. 4. 0. 0. 4. 3. 0.))))
        ((= k 'poly3) (vla-add3dpoly ax-ms (ax-pts '(0. 0. 0. 4. 0. 1. 4. 3. 2.))))
        ((= k 'text) (vla-addtext ax-ms "abc" (ax-p 1 2 0) 2.0))
        ((= k 'mtext) (vla-addmtext ax-ms (ax-p 1 2 0) 10.0 "abc"))
        ((= k 'point) (vla-addpoint ax-ms (ax-p 1 2 3)))
        ((= k 'insert) (vla-insertblock ax-ms (ax-p 1 2 0) "AXB" 1.0 2.0 1.0 0.5))
        ((= k 'minsert) (vla-addminsertblock ax-ms (ax-p 1 2 0) "AXB" 1.0 1.0 1.0 0.0 2 3 4.0 5.0))
        ((= k 'spline) (vla-addspline ax-ms (ax-pts '(0. 0. 0. 4. 3. 0. 8. 0. 0.)) (ax-p 1 1 0) (ax-p 1 -1 0)))
        ((= k 'solid) (vla-addsolid ax-ms (ax-p 0 0 0) (ax-p 2 0 0) (ax-p 0 1 0) (ax-p 2 1 0)))
        ((= k 'face) (vla-add3dface ax-ms (ax-p 0 0 0) (ax-p 2 0 0) (ax-p 2 1 1) (ax-p 0 1 1)))
        ((= k 'ray) (vla-addray ax-ms (ax-p 1 1 0) (ax-p 4 5 0)))
        ((= k 'xline) (vla-addxline ax-ms (ax-p 1 1 0) (ax-p 4 5 0)))
        ((= k 'hatch) (setq h (vla-addhatch ax-ms achatchpatterntypepredefined "ANSI31" :vlax-false)) (vla-appendouterloop h (ax-objs (list (ax-mk 'circle)))) (vla-evaluate h) h)
        ((= k 'dim) (vla-adddimrotated ax-ms (ax-p 0 0 0) (ax-p 30 0 0) (ax-p 0 6 0) 0.0))
        ((= k 'leader) (vla-addleader ax-ms (ax-pts '(0. 0. 0. 2. 2. 0. 4. 2. 0.)) (ax-mk 'mtext) aclinewitharrow))))
;; what the method (the body F of a function of O) gives for a new K: the value, the
;; entity after it, and the entities of the value
(defun ax-op (k f / o r l)
  (setq o (ax-mk k) r (eval (list (list 'lambda '(o) f) 'o)))
  (setq l (cond ((= (type r) 'VLA-OBJECT) (list r))
                ((and (= (type r) 'VARIANT) (= (type (vlax-variant-value r)) 'SAFEARRAY) (= (vlax-safearray-type (vlax-variant-value r)) 9))
                 (vlax-safearray->list (vlax-variant-value r)))))
  (append (list (if l (list 'objects (type r) (if (= (type r) 'VARIANT) (vlax-variant-type r)) (length l)) (ax-val r))
                (if (vlax-erased-p o) 'erased (ax-ent o)))
          (mapcar 'ax-ent l)))
;; the groups of an exploded entity that say what it is, and its layer and colour
(defun ax-ex (o / r v)
  (setq r (vla-explode o) v (vlax-variant-value r))
  (list (vlax-variant-type r) (vlax-safearray-type v) (vlax-safearray-get-u-bound v 1)
        (if (< -1 (vlax-safearray-get-u-bound v 1))
          (mapcar '(lambda (x) (cons (cdr (assoc 8 (entget (vlax-vla-object->ename x)))) (ax-ent x))) (vlax-safearray->list v)))
        (vlax-erased-p o)))
(defun ax-tx (rot jus / o) (setq o (vla-addtext ax-ms "abc" (ax-p 1 2 0) 2.0)) (vla-put-rotation o rot)
  (if jus (progn (vla-put-alignment o jus) (vla-put-textalignmentpoint o (ax-p 1 2 0)))) o)
(defun ax-to (o f / r) (setq r (eval (list (list 'lambda '(o) f) 'o))) (vl-remove-if-not '(lambda (g) (member (car g) '(10 11 50 71 72 73 210))) (car (ax-ent r))))
(vla-add (vla-get-layers ax-doc) "AXL")
(vla-put-layer (vla-addtext ax-b "t" (ax-p 0 1 0) 0.5) "AXL")
(vla-put-color (vla-addarc ax-b (ax-p 0 0 0) 1.0 0.0 1.0) 3)
(setq ax-b2 (vla-add (vla-get-blocks ax-doc) (ax-p 1 1 0) "AXC"))
(vla-insertblock ax-b2 (ax-p 2 1 0) "AXB" 1.0 1.0 1.0 0.0)
(vla-addlightweightpolyline ax-b2 (ax-pts '(0. 0. 1. 0. 1. 1.)))
(vla-addattribute ax-b2 0.5 0 "Q" (ax-p 0 0 0) "TAG" "val")
(defun ax-in (n x y r / o) (setq o (vla-insertblock ax-ms (ax-p 1 2 0) n x y x r)) (vla-put-layer o "AXL") o)
(defun ax-of (r) (mapcar 'ax-ent (vlax-safearray->list (vlax-variant-value r))))
(defun ax-ar (r c l / n o v)
  (setq o (vla-addpoint ax-ms (ax-p 1 2 0)) n (vla-get-count ax-ms) v (vlax-variant-value (vla-arrayrectangular o r c l 10.0 20.0 30.0)))
  (list (- (vla-get-count ax-ms) n) (if v (mapcar '(lambda (x) (vlax-get x 'Coordinates)) (vlax-safearray->list v)))))
(foreach s
  '(
    "(ax-ex (ax-in \"AXB\" 1.0 1.0 0.5))"
    "(ax-ex (ax-in \"AXB\" 2.0 2.0 0.0))"
    "(ax-ex (ax-in \"AXB\" -1.0 1.0 0.5))"
    "(ax-ex (ax-in \"AXB\" 1.0 2.0 0.5))"
    "(ax-ex (ax-in \"AXC\" 1.0 1.0 0.5))"
    "(ax-ex (ax-mk 'minsert))"
    "(vlax-method-applicable-p (ax-mk 'minsert) 'Explode)"
    "(progn (setvar \"MIRRTEXT\" 0) nil)"
    "(ax-to (ax-tx (/ pi 2) nil) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx (/ pi 2) nil) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx 1.0 nil) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx 1.0 nil) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx 0.0 acalignmentcenter) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx 0.0 acalignmentcenter) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx 0.0 acalignmentright) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx 0.0 acalignmentright) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx 0.0 acalignmenttopleft) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx 0.0 acalignmenttopleft) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx 0.0 acalignmentmiddleright) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx 0.0 acalignmentmiddleright) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx pi nil) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx pi nil) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-op 'mtext '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-op 'hatch '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx 0.0 nil) '(vla-mirror3d o (ax-p 0 0 0) (ax-p 1 0 0) (ax-p 0 1 0)))"
    "(progn (setvar \"MIRRTEXT\" 1) nil)"
    "(ax-to (ax-tx (/ pi 2) nil) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx (/ pi 2) nil) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx 1.0 nil) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx 1.0 nil) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx 0.0 acalignmentcenter) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx 0.0 acalignmentcenter) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx 0.0 acalignmentright) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx 0.0 acalignmentright) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx 0.0 acalignmenttopleft) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx 0.0 acalignmenttopleft) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx 0.0 acalignmentmiddleright) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx 0.0 acalignmentmiddleright) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx pi nil) '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-to (ax-tx pi nil) '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-op 'mtext '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-op 'hatch '(vla-mirror o (ax-p 0 0 0) (ax-p 1 0 0)))"
    "(ax-to (ax-tx 0.0 nil) '(vla-mirror3d o (ax-p 0 0 0) (ax-p 1 0 0) (ax-p 0 1 0)))"
    "(progn (setvar \"MIRRTEXT\" 0) nil)"
    "(ax-of (progn (setq ax-o (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 0. 3. 4. 3. 4. 0.)))) (vla-put-closed ax-o :vlax-true) (vla-offset ax-o 1.0)))"
    "(ax-of (progn (setq ax-o (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 0. 3. 4. 3. 4. 0.)))) (vla-put-closed ax-o :vlax-true) (vla-offset ax-o -1.0)))"
    "(ax-of (progn (setq ax-o (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 4. 0. 4. 1. 8. 1.)))) nil (vla-offset ax-o 1.0)))"
    "(ax-of (progn (setq ax-o (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 4. 0. 4. 1. 8. 1.)))) nil (vla-offset ax-o 2.0)))"
    "(ax-of (progn (setq ax-o (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 4. 0. 4. 1. 8. 1.)))) nil (vla-offset ax-o -2.0)))"
    "(ax-of (progn (setq ax-o (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 4. 0. 8. 0.)))) nil (vla-offset ax-o 1.0)))"
    "(ax-of (progn (setq ax-o (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 2. 0. 4. 0.)))) (vla-setbulge ax-o 0 1.0) (vla-offset ax-o 1.0)))"
    "(ax-of (progn (setq ax-o (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 2. 0. 4. 0.)))) (vla-setbulge ax-o 0 1.0) (vla-offset ax-o -0.5)))"
    "(ax-of (progn (setq ax-o (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 2. 0. 4. 0.)))) (vla-setbulge ax-o 0 1.0) (vla-offset ax-o -1.5)))"
    "(ax-of (progn (setq ax-o (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 4. 0.)))) (progn (vla-put-closed ax-o :vlax-true) (vla-setbulge ax-o 0 1.0) (vla-setbulge ax-o 1 1.0)) (vla-offset ax-o 1.0)))"
    "(ax-of (progn (setq ax-o (vla-addlightweightpolyline ax-ms (ax-pts '(0. 0. 4. 0. 4. 4.)))) (vla-setwidth ax-o 0 0.5 0.5) (vla-offset ax-o 1.0)))"
    "(ax-ar 1 2 2)"
    "(ax-ar 2 2 2)"
    "(ax-ar 2 1 2)"
    "(ax-ar 2 1 1)"
    "(ax-ar 1 2 1)"
    "(ax-ar 1 1 2)"
    "(ax-ar 2 2 3)"
    "(ax-ar 3 2 2)")
  (ax-try s))
(princ)
