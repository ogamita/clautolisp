;;;; probe-activex-step2f.lsp -- activex-emulation-2, slice 4: where the dimensions and leaders
;;;; put their line and their text. (2026-12-23)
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
(defun ax-place (o / e)
  (setq e (entget (vlax-vla-object->ename o)))
  (append (list (cdr (assoc 0 e)))
    (vl-remove-if-not '(lambda (g) (member (car g) '(70 71 72 73 74 75 76 40 41 42 10 11 14 15 16 211))) e)))
(foreach s
  '(
    "(ax-place (vla-adddimangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 10.0 0.0 0) (vlax-3d-point 8.660254038 5.0 0) (vlax-3d-point 19.318516526 5.176380902 0)))"
    "(ax-place (vla-adddim3pointangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 10.0 0.0 0) (vlax-3d-point 8.660254038 5.0 0) (vlax-3d-point 19.318516526 5.176380902 0)))"
    "(ax-place (vla-adddimarc ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 10.0 0.0 0) (vlax-3d-point 8.660254038 5.0 0) (vlax-3d-point 19.318516526 5.176380902 0)))"
    "(ax-place (vla-adddimangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 8.660254038 5.0 0) (vlax-3d-point -8.660254038 5.0 0) (vlax-3d-point 0.0 20.0 0)))"
    "(ax-place (vla-adddim3pointangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 8.660254038 5.0 0) (vlax-3d-point -8.660254038 5.0 0) (vlax-3d-point 0.0 20.0 0)))"
    "(ax-place (vla-adddimarc ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 8.660254038 5.0 0) (vlax-3d-point -8.660254038 5.0 0) (vlax-3d-point 0.0 20.0 0)))"
    "(ax-place (vla-adddimangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 9.84807753 1.736481777 0) (vlax-3d-point 6.427876097 7.660444431 0) (vlax-3d-point 17.320508076 10.0 0)))"
    "(ax-place (vla-adddim3pointangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 9.84807753 1.736481777 0) (vlax-3d-point 6.427876097 7.660444431 0) (vlax-3d-point 17.320508076 10.0 0)))"
    "(ax-place (vla-adddimarc ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 9.84807753 1.736481777 0) (vlax-3d-point 6.427876097 7.660444431 0) (vlax-3d-point 17.320508076 10.0 0)))"
    "(ax-place (vla-adddimangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 10.0 0.0 0) (vlax-3d-point 0.0 10.0 0) (vlax-3d-point 21.213203436 21.213203436 0)))"
    "(ax-place (vla-adddim3pointangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 10.0 0.0 0) (vlax-3d-point 0.0 10.0 0) (vlax-3d-point 21.213203436 21.213203436 0)))"
    "(ax-place (vla-adddimarc ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 10.0 0.0 0) (vlax-3d-point 0.0 10.0 0) (vlax-3d-point 21.213203436 21.213203436 0)))"
    "(ax-place (vla-adddimangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 6.427876097 7.660444431 0) (vlax-3d-point 9.84807753 1.736481777 0) (vlax-3d-point 17.320508076 10.0 0)))"
    "(ax-place (vla-adddim3pointangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 6.427876097 7.660444431 0) (vlax-3d-point 9.84807753 1.736481777 0) (vlax-3d-point 17.320508076 10.0 0)))"
    "(ax-place (vla-adddimarc ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 6.427876097 7.660444431 0) (vlax-3d-point 9.84807753 1.736481777 0) (vlax-3d-point 17.320508076 10.0 0)))"
    "(ax-place (vla-adddimangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 9.84807753 1.736481777 0) (vlax-3d-point 6.427876097 7.660444431 0) (vlax-3d-point -18.793852416 -6.840402867 0)))"
    "(ax-place (vla-adddim3pointangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 9.84807753 1.736481777 0) (vlax-3d-point 6.427876097 7.660444431 0) (vlax-3d-point -18.793852416 -6.840402867 0)))"
    "(ax-place (vla-adddimarc ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 9.84807753 1.736481777 0) (vlax-3d-point 6.427876097 7.660444431 0) (vlax-3d-point -18.793852416 -6.840402867 0)))"
    "(ax-place (vla-adddimangular ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 4 0 0) (vlax-3d-point 0 2 0) (vlax-3d-point 3 3 0)))"
    "(ax-place (vla-adddim3pointangular ax-ms (vlax-3d-point 1 1 0) (vlax-3d-point 5 1 0) (vlax-3d-point 1 4 0) (vlax-3d-point 4 4 0)))"
    "(ax-place (vla-adddimradial ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0) 0.0))"
    "(ax-place (vla-adddimdiametric ax-ms (vlax-3d-point 3 4 0) (vlax-3d-point -3 -4 0) 0.0))"
    "(ax-place (vla-adddimradial ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0) 10.0))"
    "(ax-place (vla-adddimdiametric ax-ms (vlax-3d-point 3 4 0) (vlax-3d-point -3 -4 0) 10.0))"
    "(ax-place (vla-adddimradial ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 3 4 0) 30.0))"
    "(ax-place (vla-adddimdiametric ax-ms (vlax-3d-point 3 4 0) (vlax-3d-point -3 -4 0) 30.0))"
    "(ax-place (vla-adddimradial ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point -30 40 0) 10.0))"
    "(ax-place (vla-adddimradial ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 30 -40 0) 10.0))"
    "(ax-place (vla-adddimradial ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 50 0 0) 10.0))"
    "(ax-place (vla-adddimdiametric ax-ms (vlax-3d-point -30 40 0) (vlax-3d-point 30 -40 0) 10.0))"
    "(ax-place (vla-adddimrotated ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 30 4 0) (vlax-3d-point 0 -6 0) 0.0))"
    "(ax-place (vla-adddimrotated ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 30 40 0) (vlax-3d-point -6 0 0) (/ pi 2)))"
    "(ax-place (vla-adddimrotated ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 30 40 0) (vlax-3d-point 0 50 0) 0.5))"
    "(ax-place (vla-adddimrotated ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point -30 40 0) (vlax-3d-point 0 50 0) pi))"
    "(ax-place (vla-adddimaligned ax-ms (vlax-3d-point 30 0 0) (vlax-3d-point 0 0 0) (vlax-3d-point 0 9 0)))"
    "(ax-place (vla-adddimaligned ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point -30 40 0) (vlax-3d-point 0 -9 0)))"
    "(ax-place (vla-adddimaligned ax-ms (vlax-3d-point 0 0 0) (vlax-3d-point 30 40 0) (vlax-3d-point 9 0 0)))"
    "(ax-place (vla-adddimordinate ax-ms (vlax-3d-point 30 40 0) (vlax-3d-point 30 20 0) :vlax-true))"
    "(ax-place (vla-adddimordinate ax-ms (vlax-3d-point 30 40 0) (vlax-3d-point 35 50 0) :vlax-true))"
    "(ax-place (vla-adddimordinate ax-ms (vlax-3d-point 30 40 0) (vlax-3d-point 20 40 0) :vlax-false))"
    "(ax-place (vla-adddimordinate ax-ms (vlax-3d-point 30 40 0) (vlax-3d-point 40 45 0) :vlax-false))"
    "(progn (setq ax-t (vla-addmtext ax-ms (vlax-3d-point 40 20 0) 50.0 \"abc\")) nil)"
    "(ax-place (vla-addleader ax-ms (ax-pts (list 0. 0. 0. 20. 20. 0. 40. 20. 0.)) ax-t aclinewitharrow))"
    "(ax-place (vla-addleader ax-ms (ax-pts (list 0. 0. 0. 20. 20. 0.)) ax-t 2))"
    "(ax-place (vla-addleader ax-ms (ax-pts (list 80. 0. 0. 60. 20. 0.)) ax-t 3))")
  (ax-try s))
(princ)
