;;;; probe-activex-step4b.lsp -- deferred-activex-entities-and-fits: multilines, large radial
;;;; dimensions, the Type of polylines, gradients, offsets of curves, ID pairs: what step4a left
;;;; open, first of all the tangents of a polyline of Type 1. (2026-12-23)
;; GetLoopAt is not here: AutoCAD 2022 stopped at (vla-getloopat hatch 0 'a). Do not run it there.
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
;; set the property N of a new K to V: what it is then, and the groups that changed
(defun ax-raw (o) (vl-remove-if '(lambda (g) (= (type (cdr g)) 'ENAME)) (entget (vlax-vla-object->ename o) '("*"))))
(defun ax-put (k n v / o a b r)
  (setq o (ax-mk k) a (ax-raw o))
  (setq r (vl-catch-all-apply 'vlax-put-property (list o n v)))
  (setq b (ax-raw o))
  (list n (if (vl-catch-all-error-p r) 'refused r)
        (progn (setq r (vl-catch-all-apply '(lambda () (ax-val (vlax-get-property o n))))) (if (vl-catch-all-error-p r) 'err r))
        (list 'new (vl-remove-if '(lambda (g) (member g a)) b) 'gone (vl-remove-if '(lambda (g) (member g b)) a))))

(defun ax-ml (l) (vla-addmline ax-ms (ax-pts l)))
(setq ax-l1 '(0. 0. 0. 4. 0. 0. 4. 3. 0.) ax-l2 '(0. 0. 0. 10. 0. 0. 14. 8. 0. 2. 9. 0. 0. 4. 0.))
(defun ax-sv (l) (foreach p l (setvar (car p) (cadr p))))
;; the entities of the block of a dimension
(defun ax-blk (o / e r)
  (setq e (cdr (assoc -2 (tblsearch "BLOCK" (cdr (assoc 2 (entget (vlax-vla-object->ename o))))))))
  (while e (setq r (cons (cons (cdr (assoc 0 (entget e))) (vl-remove-if-not '(lambda (g) (member (car g) '(10 11 40 41 42 50 51 1 2 62 71))) (entget e))) r) e (entnext e)))
  (reverse r))
(defun ax-rl (a b c d g) (vla-adddimradiallarge ax-ms a b c d g))
;; every group of a polyline and of its vertices
(defun ax-all (o / e r)
  (setq e (vlax-vla-object->ename o) r (list (ax-dump e)) e (entnext e))
  (while (= (cdr (assoc 0 (entget e))) "VERTEX")
    (setq r (cons (vl-remove-if-not '(lambda (g) (member (car g) '(10 40 41 42 50 70))) (entget e)) r) e (entnext e)))
  (reverse r))
(defun ax-pl (l) (vla-addpolyline ax-ms (ax-pts l)))
(defun ax-p3 (l) (vla-add3dpoly ax-ms (ax-pts l)))
(defun ax-ty (o v) (vlax-put-property o 'Type v) (list (vlax-get o 'Type) (length (vlax-get o 'Coordinates)) (ax-all o)))
(defun ax-gr (n) (vla-addhatch ax-ms 0 n :vlax-false 1))
(defun ax-grl (n / h) (setq h (ax-gr n)) (vla-appendouterloop h (ax-objs (list (ax-mk 'circle)))) (vla-evaluate h) h)
(foreach v '(("DIMTXT" 2.5) ("DIMASZ" 2.5) ("DIMGAP" 0.625) ("DIMTAD" 1) ("DIMTIH" 0) ("DIMEXE" 1.25) ("DIMEXO" 0.625) ("DIMDEC" 2) ("DIMZIN" 8) ("MEASUREMENT" 1) ("CMLSCALE" 1.0) ("CMLJUST" 0)) (setvar (car v) (cadr v)))
(defun ax-gets (o ns)
  (mapcar '(lambda (n / v) (setq v (vl-catch-all-apply '(lambda () (ax-val (vlax-get-property o n)))))
             (list n (cond ((vl-catch-all-error-p v) (if (vlax-property-available-p o n) 'E 'X)) (t v)) (if (vlax-property-available-p o n t) 'W 'R)))
          ns))
;; the bulges of a fitted polyline through the points L, in the plane
(defun ax-fit (l c / o e r)
  (setq o (ax-pl (apply 'append (mapcar '(lambda (p) (list (car p) (cadr p) 0.0)) l))))
  (if c (vla-put-closed o :vlax-true))
  (vla-put-type o 1)
  (setq e (entnext (vlax-vla-object->ename o)))
  (while (= (cdr (assoc 0 (entget e))) "VERTEX")
    (setq r (cons (list (rtos (cadr (assoc 10 (entget e))) 2 12) (rtos (caddr (assoc 10 (entget e))) 2 12) (rtos (cdr (assoc 42 (entget e))) 2 14)) r) e (entnext e)))
  (reverse r))
(setvar "DIMZIN" 8)
(foreach s '(
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (3.0 1.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (2.0 2.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (3.0 2.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (3.0 3.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (4.0 1.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (6.0 1.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (1.0 2.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (2.0 0.5)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (3.0 0.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (12.0 1.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (2.1 1.0)) nil)"
    "(ax-fit '((0.0 1.0) (1.0 0.0) (2.0 1.0) (3.0 1.0)) nil)"
    "(ax-fit '((0.0 -1.0) (1.0 0.0) (2.0 1.0) (3.0 1.0)) nil)"
    "(ax-fit '((-3.0 0.0) (1.0 0.0) (2.0 1.0) (3.0 1.0)) nil)"
    "(ax-fit '((1.0 1.0) (1.0 0.0) (2.0 1.0) (3.0 1.0)) nil)"
    "(ax-fit '((0.9 0.0) (1.0 0.0) (2.0 1.0) (3.0 1.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (3.0 1.0) (4.0 3.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (3.0 1.0) (4.0 -3.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 1.0) (3.0 1.0) (4.0 3.0) (5.0 3.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 0.0) (3.0 0.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (2.0 0.0) (3.0 1.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (1.0 1.0) (0.0 1.0)) t)"
    "(ax-fit '((0.0 0.0) (2.0 0.0) (2.0 1.0) (0.0 1.0)) t)"
    "(ax-fit '((0.0 0.0) (4.0 0.0) (4.0 3.0)) t)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (0.0 0.0) (0.0 1.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (1.0 0.0) (2.0 1.0)) nil)"
    "(ax-fit '((0.0 0.0) (4.0 0.0) (4.0 3.0)) nil)"
    "(ax-fit '((0.0 0.0) (1.0 0.0) (1.0 1.0) (0.0 1.0)) nil)"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 10 0) 0.785398)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 12 0) 0.785398)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 5 0) 0.785398)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 -10 0) 0.785398)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 20 0) 0.785398)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 40 0) 0.785398)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 90 5 0) 0.785398)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 30 0 0) 0.785398)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 30 0) 1.2)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 -20 0) (ax-p 70 30 0) 1.2)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 10 0) 0.05)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 10 0) 0.0872665)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 10 0) 0.09)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 10 0) 1.57)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 10 0) 1.5707963)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 10 0) 1.58)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 10 0) 3.0)) (list (assoc 14 (ax-raw o)) (assoc 11 (ax-raw o)) (assoc -3 (ax-raw o)) (cdr (nth 0 (ax-blk o))) (cdr (nth 1 (ax-blk o)))))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 6 8 0) (ax-p 1 0 0) (ax-p 2 2 0) 0.785398)) (list (ax-raw o) (ax-blk o)))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 9 12 0) (ax-p 1 0 0) (ax-p 2 2 0) 0.785398)) (list (ax-raw o) (ax-blk o)))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 12 16 0) (ax-p 1 0 0) (ax-p 2 2 0) 0.785398)) (list (ax-raw o) (ax-blk o)))"
    "(progn (setq o (ax-rl (ax-p 0 0 0) (ax-p 15 20 0) (ax-p 1 0 0) (ax-p 2 2 0) 0.785398)) (list (ax-raw o) (ax-blk o)))"
    "(ax-gets (ax-rl (ax-p 0 0 0) (ax-p 100 0 0) (ax-p 50 20 0) (ax-p 70 10 0) 0.785398) '(Center ChordPoint OverrideCenter JogLocation JogAngle Measurement TextPosition TextOverride CenterType Arrowhead1Type ArrowheadType ArrowheadBlock TextRotation Rotation LeaderLength ExtensionLineColor DimensionLineColor ObjectName Normal StyleName))"
    "(ax-gets (ax-grl \"LINEAR\") '(HatchObjectType GradientName GradientAngle GradientCentered GradientColor1 GradientColor2 PatternName PatternType PatternAngle PatternScale Area))"
    "(ax-gets (ax-ml ax-l1) '(ObjectName EntityType Coordinates Coordinate StyleName Justification MLineScale Normal Layer Length))"
    "(progn (setq o (ax-ml ax-l1)) (list (ax-val (vla-getxdata o \"\" 'a 'b))))"
    "(progn (setq o (ax-grl \"LINEAR\")) (vla-put-gradientname o \"NOPE\") (cdr (assoc 470 (ax-raw o))))"
    "(progn (setq o (ax-mk 'hatch)) (vla-put-gradientname o \"LINEAR\") (ax-raw o))"
    "(progn (setq o (ax-ml ax-l1)) (vla-move o (ax-p 0 0 0) (ax-p 1 2 0)) (vla-rotate o (ax-p 0 0 0) 0.5) (vla-scaleentity o (ax-p 0 0 0) 2.0) (ax-raw o))"
    "(progn (setq o (ax-ml ax-l1)) (vla-getboundingbox o 'a 'b) (list (ax-val a) (ax-val b)))"
    "(progn (setq c nil l (list (ax-mk 'line) (ax-mk 'circle)) r (vla-copyobjects ax-doc (ax-objs l) (vla-get-paperspace ax-doc) 'c)) (list (type c) (if c (mapcar '(lambda (i) (list (type i) (vl-catch-all-apply 'vla-get-objectname (list i)) (vlax-dump-object i t) (mapcar '(lambda (p) (vlax-property-available-p i p)) '(Key Value IsPrimary IsCloned IsOwnerXlated)) (vlax-get i 'IsPrimary) (vlax-get i 'IsCloned) (vlax-get i 'IsOwnerXlated) (= (vlax-get i 'Key) (vla-get-objectid (car l))) (= (vlax-get i 'Value) (vla-get-objectid (car (vlax-safearray->list (vlax-variant-value r))))))) (vlax-safearray->list c)))))"
    )
  (setq a nil b nil) (ax-try s))
(ax-out "done")
