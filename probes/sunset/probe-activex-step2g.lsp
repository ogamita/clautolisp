;;;; probe-activex-step2g.lsp -- activex-emulation-2, slice 5: the methods of the
;;;; entities, transformations: Mirror, Mirror3D, Rotate3D, ScaleEntity, TransformBy. (2026-12-23)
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
(foreach s
  '(
    "(ax-op 'line '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'circle '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'arc '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'ellipse '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'lw '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'poly '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'poly3 '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'text '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'mtext '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'point '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'insert '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'minsert '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'spline '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'solid '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'face '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'ray '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'xline '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'hatch '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'dim '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'leader '(vla-mirror o (ax-p 0 0 0) (ax-p 1 2 0)))"
    "(ax-op 'line '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'circle '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'arc '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'ellipse '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'lw '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'poly '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'poly3 '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'text '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'mtext '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'point '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'insert '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'minsert '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'spline '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'solid '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'face '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'ray '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'xline '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'hatch '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'dim '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'leader '(vla-scaleentity o (ax-p 1 0 0) 2.0))"
    "(ax-op 'line '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'circle '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'arc '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'ellipse '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'lw '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'poly '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'poly3 '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'text '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'mtext '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'point '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'insert '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'minsert '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'spline '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'solid '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'face '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'ray '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'xline '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'hatch '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'dim '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'leader '(vla-rotate3d o (ax-p 0 0 0) (ax-p 1 0 0) (/ pi 2)))"
    "(ax-op 'line '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'circle '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'arc '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'ellipse '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'lw '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'poly '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'poly3 '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'text '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'mtext '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'point '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'insert '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'minsert '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'spline '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'solid '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'face '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'ray '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'xline '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'hatch '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'dim '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'leader '(vla-transformby o (vlax-tmatrix '((0. -2. 0. 5.) (2. 0. 0. 6.) (0. 0. 2. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'line '(vla-mirror3d o (ax-p 0 0 0) (ax-p 1 0 0) (ax-p 0 0 1)))"
    "(ax-op 'circle '(vla-mirror3d o (ax-p 0 0 0) (ax-p 1 0 0) (ax-p 0 0 1)))"
    "(ax-op 'arc '(vla-mirror3d o (ax-p 0 0 0) (ax-p 1 0 0) (ax-p 0 0 1)))"
    "(ax-op 'text '(vla-mirror3d o (ax-p 0 0 0) (ax-p 1 0 0) (ax-p 0 0 1)))"
    "(ax-op 'lw '(vla-mirror3d o (ax-p 0 0 0) (ax-p 1 0 0) (ax-p 0 0 1)))"
    "(ax-op 'insert '(vla-mirror3d o (ax-p 0 0 0) (ax-p 1 0 0) (ax-p 0 0 1)))"
    "(ax-op 'line '(vla-mirror3d o (ax-p 0 0 2) (ax-p 1 0 2) (ax-p 0 1 2)))"
    "(ax-op 'circle '(vla-mirror3d o (ax-p 0 0 2) (ax-p 1 0 2) (ax-p 0 1 2)))"
    "(ax-op 'lw '(vla-mirror3d o (ax-p 0 0 2) (ax-p 1 0 2) (ax-p 0 1 2)))"
    "(ax-op 'line '(vla-transformby o (vlax-tmatrix '((1. 0. 0. 5.) (0. 2. 0. 6.) (0. 0. 1. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'circle '(vla-transformby o (vlax-tmatrix '((1. 0. 0. 5.) (0. 2. 0. 6.) (0. 0. 1. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'lw '(vla-transformby o (vlax-tmatrix '((1. 0. 0. 5.) (0. 2. 0. 6.) (0. 0. 1. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'text '(vla-transformby o (vlax-tmatrix '((1. 0. 0. 5.) (0. 2. 0. 6.) (0. 0. 1. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'insert '(vla-transformby o (vlax-tmatrix '((1. 0. 0. 5.) (0. 2. 0. 6.) (0. 0. 1. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'point '(vla-transformby o (vlax-tmatrix '((1. 0. 0. 5.) (0. 2. 0. 6.) (0. 0. 1. 7.) (0. 0. 0. 1.)))))"
    "(progn (setvar \"MIRRTEXT\" 1) nil)"
    "(ax-op 'text '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-op 'mtext '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(progn (setvar \"MIRRTEXT\" 0) nil)"
    "(ax-op 'text '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-op 'mtext '(vla-mirror o (ax-p 0 0 0) (ax-p 0 1 0)))"
    "(ax-op 'line '(vla-mirror o (ax-p 1 1 0) (ax-p 1 1 0)))"
    "(ax-op 'line '(vla-mirror3d o (ax-p 0 0 0) (ax-p 1 0 0) (ax-p 2 0 0)))"
    "(ax-op 'line '(vla-scaleentity o (ax-p 0 0 0) 0.0))"
    "(ax-op 'line '(vla-scaleentity o (ax-p 0 0 0) -1.0))"
    "(ax-op 'line '(vla-rotate3d o (ax-p 1 0 0) (ax-p 1 0 0) 1.0))"
    "(ax-op 'line '(vlax-invoke o 'TransformBy '((1. 0. 0. 5.) (0. 1. 0. 6.) (0. 0. 1. 7.) (0. 0. 0. 1.))))"
    "(ax-op 'line '(vla-transformby o (vlax-tmatrix '((0. 0. 0. 5.) (0. 0. 0. 6.) (0. 0. 0. 7.) (0. 0. 0. 1.)))))"
    "(ax-op 'line '(vla-transformby o (vlax-tmatrix '((1. 0. 0. 5.) (0. 1. 0. 6.) (0. 0. 1. 7.) (0. 0. 1. 1.)))))")
  (ax-try s))
(princ)
