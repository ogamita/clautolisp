;;;; probe-activex-step2d.lsp -- activex-emulation-2, slice 4: the Add... methods of the
;;;; model space, but hatches, leaders and dimensions. (2026-12-23)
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
;; an entity: its groups without names, handles and owners; and those of its vertices
(defun ax-dump (e)
  (vl-remove-if '(lambda (g) (or (= (type (cdr g)) 'ENAME) (= (car g) 5))) (entget e)))
(defun ax-ent (o / e r)
  (setq ax-o o e (vlax-vla-object->ename o) r (list (vla-get-objectname o) (ax-dump e)))
  (if (= (cdr (assoc 0 (entget e))) "POLYLINE")
    (progn (setq e (entnext e))
      (while (= (cdr (assoc 0 (entget e))) "VERTEX") (setq r (cons (ax-dump e) r) e (entnext e)))
      (setq r (cons (ax-dump e) r))))
  (reverse r))
(defun ax-pts (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length l)))) l)))
(defun ax-objs (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbobject (cons 0 (1- (length l)))) l)))
(setvar "OSMODE" 0)
(foreach s
  '(
    "(setq ax-b (vla-add (vla-get-blocks ax-doc) (vlax-3d-point 0 0 0) \"AXB\"))"
    "(vla-addline ax-b (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0))"
    "(ax-ent (vla-addtext ax-ms \"abc\" (vlax-3d-point 1 2 3) 2.5))"
    "(ax-ent (vla-addtext ax-ms \"\" (vlax-3d-point 1 2 0) 2.5))"
    "(ax-ent (vla-addtext ax-ms \"abc\" (vlax-3d-point 1 2 0) 0.0))"
    "(ax-ent (vla-addtext ax-ms \"abc\" (vlax-3d-point 1 2 0) -1.0))"
    "(ax-ent (vla-addtext ax-ms \"%%d%%uabc\" (vlax-3d-point 1 2 0) 1))"
    "(ax-ent (vla-addtext ax-ms 12 (vlax-3d-point 1 2 0) 1.0))"
    "(ax-ent (vlax-invoke ax-ms 'AddText \"abc\" '(1.0 2.0 0.0) 2.5))"
    "(ax-ent (vla-addmtext ax-ms (vlax-3d-point 1 2 3) 10.0 \"abc\\\\Pdef\"))"
    "(ax-ent (vla-addmtext ax-ms (vlax-3d-point 1 2 0) 0.0 \"abc\"))"
    "(ax-ent (vla-addmtext ax-ms (vlax-3d-point 1 2 0) -1.0 \"abc\"))"
    "(ax-ent (vla-addmtext ax-ms (vlax-3d-point 1 2 0) 10.0 \"\"))"
    "(ax-ent (vla-addpoint ax-ms (vlax-3d-point 1 2 3)))"
    "(ax-ent (vla-addpolyline ax-ms (ax-pts (list 0.0 0.0 0.0 4.0 0.0 0.0 4.0 3.0 0.0))))"
    "(ax-ent (vla-addpolyline ax-ms (ax-pts (list 0.0 0.0 1.0 4.0 0.0 2.0))))"
    "(ax-ent (vla-addpolyline ax-ms (ax-pts (list 0.0 0.0 0.0))))"
    "(ax-ent (vla-addpolyline ax-ms (ax-pts (list 0.0 0.0 0.0 1.0))))"
    "(ax-ent (vla-add3dpoly ax-ms (ax-pts (list 0.0 0.0 0.0 4.0 0.0 1.0 4.0 3.0 2.0))))"
    "(ax-ent (vla-add3dpoly ax-ms (ax-pts (list 0.0 0.0 0.0))))"
    "(ax-ent (vla-add3dpoly ax-ms (ax-pts (list 0.0 0.0 0.0 1.0))))"
    "(ax-ent (vla-addlightweightpolyline ax-ms (ax-pts (list 0.0 0.0 4.0 0.0))))"
    "(ax-ent (vla-addlightweightpolyline ax-ms (ax-pts (list 0.0 0.0))))"
    "(ax-ent (vla-addlightweightpolyline ax-ms (ax-pts (list 0.0 0.0 1.0))))"
    "(ax-ent (vla-addray ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0)))"
    "(ax-ent (vla-addray ax-ms (vlax-3d-point 1 1 0) (vlax-3d-point 1 1 0)))"
    "(ax-ent (vla-addxline ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0)))"
    "(ax-ent (vla-addxline ax-ms (vlax-3d-point 1 1 0) (vlax-3d-point 1 1 0)))"
    "(ax-ent (vla-addellipse ax-ms (vlax-3d-point 1 2 3) (vlax-3d-point 4 0 0) 0.5))"
    "(ax-ent (vla-addellipse ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 4 0 0) 1.0))"
    "(ax-ent (vla-addellipse ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 4 0 0) 1.5))"
    "(ax-ent (vla-addellipse ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 4 0 0) 0.0))"
    "(ax-ent (vla-addellipse ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 0 0 0) 0.5))"
    "(ax-ent (vla-addellipse ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 4 0 3) 0.5))"
    "(ax-ent (vla-addspline ax-ms (ax-pts (list 0.0 0.0 0.0 1.0 1.0 0.0 3.0 0.0 0.0)) (vlax-3d-point 1 1 0) (vlax-3d-point 1 -1 0)))"
    "(ax-ent (vla-addspline ax-ms (ax-pts (list 0.0 0.0 0.0 1.0 1.0 0.0 3.0 0.0 0.0)) (vlax-3d-point 0 0 0) (vlax-3d-point 0 0 0)))"
    "(ax-ent (vla-addspline ax-ms (ax-pts (list 0.0 0.0 0.0 3.0 0.0 0.0)) (vlax-3d-point 1 1 0) (vlax-3d-point 1 -1 0)))"
    "(ax-ent (vla-addspline ax-ms (ax-pts (list 0.0 0.0 0.0)) (vlax-3d-point 1 1 0) (vlax-3d-point 1 -1 0)))"
    "(ax-ent (vla-addsolid ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0) (vlax-3d-point 0 1 0) (vlax-3d-point 1 1 0)))"
    "(ax-ent (vla-addsolid ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0) (vlax-3d-point 0 1 0) (vlax-3d-point 0 1 0)))"
    "(ax-ent (vla-addsolid ax-ms (vlax-3d-point 0 0 2) (vlax-3d-point 1 0 2) (vlax-3d-point 0 1 2) (vlax-3d-point 1 1 2)))"
    "(ax-ent (vla-addsolid ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 1) (vlax-3d-point 0 1 2) (vlax-3d-point 1 1 3)))"
    "(ax-ent (vla-addtrace ax-ms (ax-pts (list 0.0 0.0 0.0 1.0 0.0 0.0 0.0 1.0 0.0 1.0 1.0 0.0))))"
    "(ax-ent (vla-addtrace ax-ms (ax-pts (list 0.0 0.0 0.0 1.0 0.0 0.0))))"
    "(ax-ent (vla-add3dface ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0) (vlax-3d-point 1 1 1) (vlax-3d-point 0 1 0)))"
    "(ax-ent (vla-add3dface ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 1 0 0) (vlax-3d-point 1 1 1)))"
    "(ax-ent (vla-addline ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 0 0 0)))"
    "(ax-ent (vla-addcircle ax-ms (vlax-3d-point 0 0 0) 0.0))"
    "(ax-ent (vla-addcircle ax-ms (vlax-3d-point 0 0 0) -1.0))"
    "(ax-ent (vla-addarc ax-ms (vlax-3d-point 0 0 0) 1.0 0.0 0.0))"
    "(ax-ent (vla-addshape ax-ms \"nope\" (vlax-3d-point 0 0 0) 1.0 0.0))"
    "(ax-ent (vla-addminsertblock ax-ms (vlax-3d-point 1 2 0) \"AXB\" 1.0 2.0 1.0 0.5 2 3 4.0 5.0))"
    "(ax-ent (vla-addminsertblock ax-ms (vlax-3d-point 1 2 0) \"AXB\" 1.0 1.0 1.0 0.0 1 1 4.0 5.0))"
    "(ax-ent (vla-addminsertblock ax-ms (vlax-3d-point 1 2 0) \"AXB\" 1.0 1.0 1.0 0.0 0 1 4.0 5.0))"
    "(ax-ent (vla-addminsertblock ax-ms (vlax-3d-point 1 2 0) \"NOPE\" 1.0 1.0 1.0 0.0 1 1 4.0 5.0))")
  (ax-try s))
(princ)
