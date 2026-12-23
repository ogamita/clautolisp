;;;; probe-activex-step2e.lsp -- activex-emulation-2, slice 4: the Add... methods of the
;;;; model space, hatches, leaders and dimensions. (2026-12-23)
;;;; Never AddLeader with nil for the annotation: BricsCAD V25 stopped there.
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
(defun ax-dim (o)
  (list (vla-get-measurement o) (vla-get-textoverride o) (vla-get-stylename o) (ax-val (vla-get-textposition o)) (vla-get-dimensionlinecolor o)))
(foreach s
  '(
    "(progn (setq ax-c (vla-addcircle ax-ms (vlax-3d-point 5 5 0) 2.0)) nil)"
    "(progn (setq ax-r (vla-addlightweightpolyline ax-ms (ax-pts (list 0. 0. 10. 0. 10. 10. 0. 10.)))) (vla-put-closed ax-r :vlax-true) nil)"
    "(ax-ent (vla-addhatch ax-ms achatchpatterntypepredefined \"SOLID\" :vlax-true))"
    "(setq ax-h ax-o)"
    "(vla-appendouterloop ax-h (ax-objs (list ax-r)))"
    "(vla-appendinnerloop ax-h (ax-objs (list ax-c)))"
    "(vla-evaluate ax-h)"
    "(ax-ent ax-h)"
    "(vla-get-numberofloops ax-h)"
    "(ax-ent (vla-addhatch ax-ms achatchpatterntypepredefined \"ANSI31\" :vlax-false))"
    "(setq ax-h ax-o)"
    "(vla-appendouterloop ax-h (ax-objs (list ax-c)))"
    "(vla-evaluate ax-h)"
    "(ax-ent ax-h)"
    "(ax-ent (vla-addhatch ax-ms achatchpatterntypepredefined \"NOPE\" :vlax-false))"
    "(ax-ent (vla-addhatch ax-ms achatchpatterntypeuserdefined \"_U\" :vlax-false))"
    "(progn (setq ax-t (vla-addmtext ax-ms (vlax-3d-point 4 2 0) 5.0 \"abc\")) nil)"
    "(ax-ent (vla-addleader ax-ms (ax-pts (list 0.0 0.0 0.0 2.0 2.0 0.0 4.0 2.0 0.0)) ax-t aclinewitharrow))"
    "(vlax-invoke ax-ms 'AddLeader '(0.0 0.0 0.0 2.0 2.0 0.0) ax-t aclinenoarrow)"
    "(ax-ent (vla-addleader ax-ms (ax-pts (list 0.0 0.0 0.0)) ax-t aclinewitharrow))"
    "(ax-ent (vla-adddimaligned ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0) (vlax-3d-point 0 3 0)))"
    "(ax-dim ax-o)"
    "(ax-ent (vla-adddimaligned ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 0 0 0) (vlax-3d-point 0 3 0)))"
    "(ax-ent (vla-adddimrotated ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0) (vlax-3d-point 0 6 0) 0.0))"
    "(ax-dim ax-o)"
    "(ax-ent (vla-adddimrotated ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0) (vlax-3d-point 6 0 0) (/ pi 2)))"
    "(ax-dim ax-o)"
    "(ax-ent (vla-adddimradial ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0) 2.0))"
    "(ax-dim ax-o)"
    "(ax-ent (vla-adddimdiametric ax-ms (vlax-3d-point 3 4 0) (vlax-3d-point -3 -4 0) 2.0))"
    "(ax-dim ax-o)"
    "(ax-ent (vla-adddimangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 4 0 0) (vlax-3d-point 0 4 0) (vlax-3d-point 3 3 0)))"
    "(ax-dim ax-o)"
    "(ax-ent (vla-adddim3pointangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 4 0 0) (vlax-3d-point 0 4 0) (vlax-3d-point 3 3 0)))"
    "(ax-dim ax-o)"
    "(ax-ent (vla-adddimordinate ax-ms (vlax-3d-point 3 4 0) (vlax-3d-point 3 8 0) :vlax-true))"
    "(ax-dim ax-o)"
    "(ax-ent (vla-adddimordinate ax-ms (vlax-3d-point 3 4 0) (vlax-3d-point 8 4 0) :vlax-false))"
    "(ax-dim ax-o)"
    "(ax-ent (vla-adddimarc ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 4 0 0) (vlax-3d-point 0 4 0) (vlax-3d-point 4 4 0)))"
    "(ax-dim ax-o)")
  (ax-try s))
(princ)
