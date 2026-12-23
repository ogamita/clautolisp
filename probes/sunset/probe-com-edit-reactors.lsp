;;;; probe-com-edit-reactors.lsp -- the events that a database reactor and an object
;;;; reactor get when an entity is changed by ENTMOD, ENTDEL, ENTMAKE, a command, or
;;;; an ActiveX property or method (reactor-events-missed-by-com-edits). The callbacks
;;;; only record. Lines: SOURCE => (EVENT ...), D for the database reactor with the
;;;; arguments after the first, O for the object reactor with its arguments; the
;;;; entities are A (owner of the object reactor), B or a type. For a GUI CAD.
;;;; (2026-12-23)
(vl-load-com)
(setq cr-file (open okw-result-file "w") cr-log nil)
(defun cr-out (s) (write-line s cr-file))
(defun cr-name (x / d)
  (cond ((null x) nil)
        ((and (= (type x) 'ENAME) (equal x cr-a)) 'A)
        ((and (= (type x) 'ENAME) (equal x cr-b)) 'B)
        ((= (type x) 'ENAME) (setq d (entget x)) (if d (read (strcat "NEW-" (cdr (assoc 0 d)))) 'ENAME))
        ((= (type x) 'VLA-OBJECT) (if (equal x cr-va) 'VA 'VLA-OBJECT))
        ((= (type x) 'LIST) (mapcar 'cr-name x))
        (t x)))
(defun cr-db (reactor args)
  (setq cr-log (cons (list 'D (vlr-current-reaction-name) (mapcar 'cr-name (cdr args)) (type (car args))) cr-log)))
(defun cr-ob (owner reactor args)
  (setq cr-log (cons (list 'O (vlr-current-reaction-name) (cr-name owner) (mapcar 'cr-name args)) cr-log)))
(defun cr-try (src / r)
  (setq cr-log nil)
  (setq r (vl-catch-all-apply '(lambda () (eval (read src))) nil))
  (cr-out (strcat src " => " (if (vl-catch-all-error-p r) (strcat "ERR " (vl-catch-all-error-message r) " ") "")
                  (vl-prin1-to-string (reverse cr-log)))))
(defun cr-new ()
  (entmake '((0 . "LINE") (8 . "0") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0)))
  (setq cr-a (entlast) cr-va (vlax-ename->vla-object cr-a)))
(cr-out (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "ACADVER")) " " (vl-princ-to-string (getvar "_VERNUM"))))
(setvar "CMDECHO" 0)
(cr-new)
(entmake '((0 . "LINE") (8 . "0") (10 5.0 0.0 0.0) (11 6.0 1.0 0.0)))
(setq cr-b (entlast) cr-ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))))
(setq cr-r1 (vlr-acdb-reactor "db" (mapcar '(lambda (e) (cons e 'cr-db))
  '(:vlr-objectappended :vlr-objectunappended :vlr-objectreappended :vlr-objectopenedformodify :vlr-objectmodified :vlr-objecterased :vlr-objectunerased))))
(defun cr-arm ()
  (setq cr-r2 (vlr-object-reactor (list cr-va) "ob" (mapcar '(lambda (e) (cons e 'cr-ob))
    '(:vlr-cancelled :vlr-copied :vlr-erased :vlr-unerased :vlr-goodbye :vlr-openedformodify :vlr-modified :vlr-subobjmodified :vlr-modifyundone :vlr-modifiedxdata :vlr-unappended :vlr-reappended :vlr-objectclosed)))))
(cr-arm)
(setq cr-p0 (vlax-3d-point 0.0 0.0 0.0) cr-p1 (vlax-3d-point 1.0 0.0 0.0))
(foreach s
  '("(entmod (subst '(11 2.0 2.0 0.0) (assoc 11 (entget cr-a)) (entget cr-a)))"
    "(entmod (entget cr-a))"
    "(entdel cr-a)" "(entdel cr-a)"
    "(vla-move cr-va cr-p0 cr-p1)"
    "(vla-move cr-va cr-p0 cr-p0)"
    "(vla-rotate cr-va cr-p0 0.5)"
    "(vla-scaleentity cr-va cr-p0 2.0)"
    "(progn (vla-copy cr-va) nil)"
    "(progn (vla-mirror cr-va cr-p0 cr-p1) nil)"
    "(progn (vla-offset cr-va 1.0) nil)"
    "(progn (vla-arraypolar cr-va 3 1.0 cr-p0) nil)"
    "(vla-put-color cr-va 1)"
    "(vla-put-color cr-va 1)"
    "(vla-put-layer cr-va \"0\")"
    "(vla-put-startpoint cr-va cr-p1)"
    "(vlax-put cr-va 'EndPoint '(3.0 3.0 0.0))"
    "(vla-update cr-va)"
    "(vla-highlight cr-va :vlax-false)"
    "(progn (setq cr-c (vla-addcircle cr-ms cr-p0 1.0)) nil)"
    "(vla-delete cr-c)"
    "(progn (setq cr-pl (vlax-invoke cr-ms 'AddLightWeightPolyline '(0.0 0.0 1.0 0.0 1.0 1.0))) nil)"
    "(vla-setbulge cr-pl 0 0.5)"
    "(vlax-invoke cr-pl 'AddVertex 1 '(0.5 0.5))"
    "(progn (vla-explode cr-pl) nil)"
    "(progn (regapp \"CRAPP\") nil)"
    "(progn (entmod (list (cons -1 cr-a) '(-3 (\"CRAPP\" (1000 . \"x\"))))) nil)"
    "(progn (vla-getextensiondictionary cr-va) nil)"
    "(command \"_.MOVE\" cr-a \"\" \"0,0\" \"1,1\")"
    "(command \"_.COPY\" cr-a \"\" \"0,0\" \"2,2\" \"\")"
    "(command \"_.ERASE\" cr-a \"\")"
    "(command \"_.OOPS\")"
    "(vla-delete cr-va)"
    "(entdel cr-a)")
  (cr-try s))
(vlr-remove cr-r1)
(vlr-remove cr-r2)
(cr-out "end")
(close cr-file)
(princ)
