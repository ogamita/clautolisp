(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; Properties and methods by their names, and what is given to them, with the answers of AutoCAD 2022 and BricsCAD V25, 2026-12-29:
;;;; probe-members-by-name.lsp and -2.lsp

(defun %by-name-gives (dialect setup calls answers)
  "CALLS one after the other, after SETUP; ANSWERS are their texts, nil where clautolisp does not follow the product."
  (let ((got (%dialect-print
              dialect
              (format nil "(progn (vl-load-com) ~A (setq rf-wrong nil rf-answers '(~A))
(foreach rf-x '(~A) (setq rf-1r (vl-catch-all-apply 'eval (list rf-x)) rf-1r (if (vl-catch-all-error-p rf-1r) \"ERROR\" (strcase (rf-p rf-1r))))
 (if (and (car rf-answers) (/= rf-1r (car rf-answers))) (setq rf-wrong (cons (list rf-x rf-1r (car rf-answers)) rf-wrong))) (setq rf-answers (cdr rf-answers)))
 rf-wrong)" setup answers calls))))
    (is (string-equal "nil" got) "~A: ~A" dialect got)))

(test members-by-their-names
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 4)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(entmake '((0 . \"LINE\") (8 . \"0\") (62 . 1) (10 0.0 0.0 0.0) (11 3.0 4.0 0.0))) (setq el (entlast) vl (vlax-ename->vla-object el))
(entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 5.0 5.0 0.0) (40 . 2.0))) (setq ec (entlast) vc (vlax-ename->vla-object ec))
(entmake '((0 . \"TEXT\") (8 . \"0\") (10 0.0 9.0 0.0) (40 . 1.0) (1 . \"abc\"))) (setq et (entlast) vt (vlax-ename->vla-object et))
(setq app (vlax-get-acad-object) doc (vla-get-activedocument app) ms (vla-get-modelspace doc) lay (vla-get-layers doc) p1 (vlax-3d-point '(1.0 2.0 0.0)) p2 (vlax-3d-point '(4.0 6.0 0.0)))
")
        (calls "(vlax-get-property vl 'color) (vlax-get-property vl \"color\") (vlax-get-property vl \"COLOR\") (vlax-get-property vl 'Length)
(vlax-get-property vl 'startpoint) (vlax-get-property vl 'nosuch) (vlax-get-property vl \"nosuch\") (vlax-get-property vl nil)
(vlax-get-property vl 5) (vlax-get-property vl \"\") (vlax-get-property vl 'delete) (vlax-get-property vl 'erase)
(vlax-get-property vl) (vlax-get-property) (vlax-get-property vl 'color 1) (vlax-get-property el 'color)
(vlax-get-property nil 'color) (vlax-get-property 5 'color) (vlax-get-property \"a\" 'color) (vlax-get-property vl \" color\")
(vlax-get-property vl :color) (vlax-get-property vl 'vla-get-color) (vlax-get-property vl '(color)) (vlax-get vl 'color)
(vlax-get vl \"color\") (vlax-get vl 'startpoint) (vlax-get vl 'angle) (vlax-get vl 'delta) (vlax-get vl 'layer)
(vlax-get vl 'nosuch) (vlax-get vl nil) (vlax-get vl 5) (vlax-get vl \"\") (vlax-get el 'color) (vlax-get nil 'color)
(vlax-get vl) (vlax-get vl 'color 1) (vlax-get vl 'visible) (vlax-get vl 'hyperlinks) (vlax-get doc 'saved) (vlax-get doc 'name)
(vlax-put-property vl 'color 3) (vlax-get vl 'color) (vlax-put-property vl \"Color\" 4) (vlax-get vl 'color)
(vlax-put-property vl 'color 2.0) (vlax-get vl 'color) (vlax-put-property vl 'color \"5\") (vlax-get vl 'color)
(vlax-put-property vl 'color nil) (vlax-put-property vl 'color 300) (vlax-get vl 'color) (vlax-put-property vl 'color -1)
(vlax-put-property vl 'color) (vlax-put-property vl) (vlax-put-property) (vlax-put-property vl 'color 1 2) (vlax-get vl 'color)
(vlax-put-property vl 'length 5) (vlax-put-property vl 'nosuch 5) (vlax-put-property vl 'objectname \"a\")
(vlax-put-property vl 'layer \"NOSUCH\") (vlax-put-property vl 'layer 0) (vlax-put-property vl 'startpoint p1)
(vlax-get vl 'startpoint) (vlax-put-property vl 'startpoint '(0.0 0.0 0.0)) (vlax-get vl 'startpoint)
(vlax-put-property vl 'startpoint 5) (vlax-put-property vl 'visible :vlax-false) (vlax-get-property vl 'visible)
(vlax-put-property vl 'visible T) (vlax-get-property vl 'visible) (vlax-put-property vl 'visible nil)
(vlax-put-property vl 'visible 1) (vlax-get-property vl 'visible) (vlax-put-property vl 'visible :vlax-true)
(vlax-put-property el 'color 1) (vlax-put vl 'color 6) (vlax-get vl 'color) (vlax-put vl 'color 2.0) (vlax-get vl 'color)
(vlax-put vl 'color \"5\") (vlax-put vl 'color nil) (vlax-put vl 'startpoint '(1.0 1.0 0.0)) (vlax-get vl 'startpoint)
(vlax-put vl 'startpoint '(2 2 0)) (vlax-get vl 'startpoint) (vlax-put vl 'startpoint '(3.0 3.0)) (vlax-get vl 'startpoint)
(vlax-put vl 'startpoint p1) (vlax-get vl 'startpoint) (vlax-put vl 'startpoint 5) (vlax-put vl 'startpoint nil)
(vlax-put vl 'visible 0) (vlax-get vl 'visible) (vlax-put vl 'visible -1) (vlax-put vl 'visible T)
(vlax-put vl 'visible :vlax-true) (vlax-put vl 'nosuch 1) (vlax-put vl 'length 1) (vlax-put vl 'color) (vlax-put el 'color 1)
(vlax-put vt 'textstring \"xyz\") (vlax-get vt 'textstring) (vlax-put vt 'textstring 5) (vlax-get vt 'textstring)
(vlax-put vt 'textstring nil) (vlax-put vt 'height 2) (vlax-get vt 'height) (vlax-put vt 'height \"3\") (vlax-get vt 'height)
(vlax-put vt 'height 0) (vlax-put vt 'height -1.0) (vlax-get vt 'height) (vlax-invoke-method vl 'move p1 p2)
(vlax-get vl 'startpoint) (vlax-invoke-method vl \"Move\" p1 p2) (vlax-invoke-method vl 'move '(0.0 0.0 0.0) '(1.0 1.0 0.0))
(vlax-invoke-method vl 'move p1) (vlax-invoke-method vl 'move p1 p2 p1) (vlax-invoke-method vl 'move) (vlax-invoke-method vl)
(vlax-invoke-method) (vlax-invoke-method vl 'nosuch) (vlax-invoke-method vl nil) (vlax-invoke-method vl 5)
(vlax-invoke-method vl 'color) (vlax-invoke-method vl 'color 1) (vlax-invoke-method el 'move p1 p2)
(vlax-invoke-method nil 'move) (vlax-invoke-method vl 'update) (vlax-invoke-method vl 'update 1)
(vlax-invoke-method vc 'offset 1.0) (vlax-invoke-method vc 'offset 1) (vlax-invoke-method vc 'offset \"1\")
(vlax-invoke-method vl 'copy) (vlax-invoke-method vl 'intersectwith vc acextendnone) (vlax-invoke-method vl 'intersectwith vc)
(vlax-invoke-method vl 'intersectwith ec 0) (vlax-invoke-method ms 'addline p1 p2) (vlax-invoke-method ms 'addcircle p1 3)
(vlax-invoke-method ms 'addcircle p1 0) (vlax-invoke-method ms 'addcircle p1 \"3\") (vlax-invoke-method ms 'addcircle p1 nil)
(vlax-invoke vl 'move '(0.0 0.0 0.0) '(1.0 1.0 0.0)) (vlax-get vl 'startpoint) (vlax-invoke vl 'move '(0 0 0) '(1 1 0))
(vlax-invoke vl 'move '(0.0 0.0) '(1.0 1.0)) (vlax-get vl 'startpoint) (vlax-invoke vl 'move p1 p2)
(vlax-invoke vl 'move '(0.0 0.0 0.0)) (vlax-invoke vl 'nosuch) (vlax-invoke vl nil) (vlax-invoke vl) (vlax-invoke vl 'color)
(vlax-invoke vl \"update\") (vlax-invoke vc 'offset 1.0) (vlax-invoke vc 'offset 1) (vlax-invoke vl 'intersectwith vc 0)
(vlax-invoke vl 'intersectwith vc 3) (vlax-invoke vl 'intersectwith vt 0)
(vlax-invoke ms 'addline '(0.0 0.0 0.0) '(1.0 0.0 0.0)) (vlax-invoke ms 'addcircle '(0.0 0.0 0.0) 3)
(vlax-invoke ms 'addlightweightpolyline '(0.0 0.0 1.0 0.0 1.0 1.0)) (vlax-invoke ms 'addlightweightpolyline '(0.0 0.0 1.0))
(vlax-invoke ms 'item 0) (vlax-invoke lay 'item \"0\") (vlax-invoke lay 'item \"NOSUCH\") (vlax-invoke lay 'item 0)
(vlax-invoke lay 'item 9999) (vlax-invoke lay 'item -1) (vlax-invoke-method lay 'item 0.0) (vlax-invoke-method lay 'item nil)
(vlax-invoke el 'update) (vlax-invoke vl 'getboundingbox 'mn 'mx) (type mn) (vlax-invoke-method vl 'getboundingbox 'mn 'mx)
mn
  (vlax-property-available-p vl 'color) (vlax-property-available-p vl \"color\") (vlax-property-available-p vl 'color T)
(vlax-property-available-p vl 'length) (vlax-property-available-p vl 'length T) (vlax-property-available-p vl 'length nil)
(vlax-property-available-p vl 'length 1) (vlax-property-available-p vl 'move) (vlax-property-available-p vl 'nosuch)
(vlax-property-available-p vl nil) (vlax-property-available-p vl 5) (vlax-property-available-p vl \"\")
(vlax-property-available-p el 'color) (vlax-property-available-p nil 'color) (vlax-property-available-p vl)
(vlax-property-available-p vl 'color T T) (vlax-property-available-p vl 'area) (vlax-property-available-p vc 'area)
(vlax-property-available-p vc 'area T) (vlax-method-applicable-p vl 'move) (vlax-method-applicable-p vl \"MOVE\")
(vlax-method-applicable-p vl 'color) (vlax-method-applicable-p vl 'nosuch) (vlax-method-applicable-p vl nil)
(vlax-method-applicable-p vl 5) (vlax-method-applicable-p vl \"\") (vlax-method-applicable-p el 'move)
(vlax-method-applicable-p nil 'move) (vlax-method-applicable-p vl) (vlax-method-applicable-p vl 'move 1)
(vlax-method-applicable-p vl 'getextensiondictionary) (vlax-method-applicable-p doc 'save)
(vlax-method-applicable-p ms 'addline) (vlax-method-applicable-p ms 'item) (vlax-method-applicable-p ms 'count)
(vlax-method-applicable-p vl 'explode) (vlax-typeinfo-available-p vl) (vlax-typeinfo-available-p app)
(vlax-typeinfo-available-p el) (vlax-typeinfo-available-p nil) (vlax-typeinfo-available-p) (vlax-typeinfo-available-p vl vl)
(vlax-map-collection lay 'vla-get-name) (vlax-map-collection lay \"vla-get-name\") (vlax-map-collection lay nil)
(vlax-map-collection lay 'rf-nosuch) (vlax-map-collection vl 'princ) (vlax-map-collection nil 'princ)
(vlax-map-collection el 'princ) (vlax-map-collection lay) (vlax-map-collection lay '(lambda (a) (setq rf-seen a)))
rf-seen
  (vlax-for rf-l lay (setq rf-n (vla-get-name rf-l))) rf-l (vlax-for rf-l lay) (vlax-for rf-l vl (princ))
(vlax-for rf-l nil (princ)) (vlax-for rf-l el (princ)) (vlax-for \"a\" lay 1) (vlax-for nil lay 1) (vlax-for 5 lay 1)
(vlax-for rf-l lay 1 2 3) (vlax-for rf-l) (vlax-for) (vlax-ename->vla-object el) (vlax-ename->vla-object vl)
(vlax-ename->vla-object nil) (vlax-ename->vla-object 5) (vlax-ename->vla-object \"a\") (vlax-ename->vla-object)
(vlax-ename->vla-object el 1) (equal (vlax-vla-object->ename vl) el) (vlax-vla-object->ename el) (vlax-vla-object->ename nil)
(vlax-vla-object->ename doc) (vlax-create-object \"No.Such.Thing\") (vlax-create-object nil) (vlax-create-object 5)
(vlax-create-object \"\") (vlax-create-object) (vlax-get-object \"No.Such.Thing\") (vlax-get-object nil) (vlax-get-object)
(vlax-get-or-create-object \"No.Such.Thing\") (vlax-get-or-create-object nil) (vlax-get-acad-object 1)
(vlax-invoke-method doc 'handletoobject \"FFFFFF\") (vlax-invoke-method doc 'handletoobject 5)
(vlax-invoke-method doc 'handletoobject \"\") (vlax-dump-object nil) (vlax-dump-object el) (vlax-dump-object 5) (vlax-dump-object)
(vlax-dump-object vl 1 2) (vlax-release-object nil) (vlax-release-object el) (vlax-release-object 5) (vlax-release-object)
(vla-get-color vl) (vla-get-color el) (vla-get-color nil) (vla-get-color) (vla-get-color vl 1) (vla-get-radius vl)
(vla-put-color vl) (vla-put-color vl nil) (vla-put-color vl 7 8) (vla-get-nosuch vl) (vla-move vl p1) (vla-move vl p1 p2 p1)
(vla-move vl nil nil) (vla-put-layer vl \"0\") (vla-put-layer vl '0) (vla-put-textstring vl \"a\") (vla-get-count ms 1)
(vla-item lay \"NOSUCH\") (vla-item lay) (vla-add lay \"RF-NEW\") (vla-add lay \"RF-NEW\") (vla-add lay \"\") (vla-add lay nil)
(vla-add lay \"a*b\") (vla-add lay 5) (setq vd (vlax-invoke-method vl 'copy)) (vla-delete vd) (vla-get-color vd)
(vlax-get vd 'color) (vlax-get-property vd 'color) (vlax-property-available-p vd 'color) (vlax-method-applicable-p vd 'move)
(vlax-invoke vd 'update) (vlax-erased-p vd) (vla-delete vd) (vlax-vla-object->ename vd) (vla-delete vl) (entget el)"))
    (%by-name-gives :autocad-2022 setup calls
                    "\"1\" \"1\" \"1\" \"5.0000\" \"<V8197 <A (0.0000 0.0000 0.0000 )>>\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"1\" \"1\" \"(0.0000 0.0000 0.0000 )\" \"0.9273\"
\"(3.0000 4.0000 0.0000 )\" \"\\\"0\\\"\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"-1\" \"<VLA>\" \"0\" nil \"NIL\" \"3\"
\"NIL\" \"4\" \"NIL\" \"2\" \"NIL\" \"5\" \"ERROR\" \"ERROR\" \"5\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"5\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"NIL\" \"NIL\" \"(1.0000 2.0000 0.0000 )\" \"ERROR\" \"(1.0000 2.0000 0.0000 )\" \"ERROR\" \"NIL\" \":VLAX-FALSE\" \"NIL\" \":VLAX-TRUE\" \"ERROR\"
\"NIL\" \":VLAX-TRUE\" \"NIL\" \"ERROR\" \"NIL\" \"6\" \"NIL\" \"2\" \"NIL\" \"ERROR\" \"NIL\" \"(1.0000 1.0000 0.0000 )\" \"ERROR\"
\"(1.0000 1.0000 0.0000 )\" \"ERROR\" \"(1.0000 1.0000 0.0000 )\" \"ERROR\" \"(1.0000 1.0000 0.0000 )\" \"ERROR\" \"ERROR\" \"NIL\" \"0\" \"NIL\"
\"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"\\\"XYZ\\\"\" \"NIL\" \"\\\"5\\\"\" \"ERROR\" \"NIL\" \"2.0000\" \"NIL\" \"3.0000\" \"ERROR\" \"ERROR\"
\"3.0000\" \"NIL\" \"(4.0000 5.0000 0.0000 )\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"<V8201 <A (<ACDBCIRCLE> )>>\" \"<V8201 <A (<ACDBCIRCLE> )>>\" \"<V8201 <A (<ACDBCIRCLE> )>>\"
\"<ACDBLINE>\" \"<V8197 <A ERR>>\" \"ERROR\" \"ERROR\" \"<ACDBLINE>\" \"<ACDBCIRCLE>\" \"ERROR\" \"<ACDBCIRCLE>\" \"ERROR\" \"NIL\"
\"(8.0000 10.0000 0.0000 )\" \"ERROR\" \"ERROR\" \"(8.0000 10.0000 0.0000 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\"
\"(<ACDBCIRCLE> )\" \"(<ACDBCIRCLE> )\" \"NIL\" \"(3.6705 3.5058 0.0000 5.8679 6.8019 0.0000 )\" \"NIL\" \"<ACDBLINE>\" \"<ACDBCIRCLE>\"
\"<ACDBPOLYLINE>\" \"ERROR\" \"<ACDBLINE>\" \"<ACDBLAYERTABLERECORD>\" \"ERROR\" \"<ACDBLAYERTABLERECORD>\" \"ERROR\" \"ERROR\"
\"<ACDBLAYERTABLERECORD>\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"<A (8.0000 10.0000 0.0000 )>\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"T\" \"NIL\" \"NIL\"
\"NIL\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"NIL\" \"T\" \"T\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"<ACDBLAYERTABLE>\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"<ACDBLAYERTABLE>\" \"<ACDBLAYERTABLERECORD>\" \"\\\"0\\\"\" nil \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"3\" \"ERROR\" \"ERROR\" \"<ACDBLINE>\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"ERROR\" \"ERROR\"
\"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"<ACDBLINETYPETABLE>\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"5\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"<ACDBLAYERTABLERECORD>\"
\"<ACDBLAYERTABLERECORD>\" \"ERROR\" \"ERROR\" \"ERROR\" \"<ACDBLAYERTABLERECORD>\" \"<ACDBLINE>\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"T\"
\"ERROR\" \"T\" \"ERROR\"")
    (%by-name-gives :bricscad-v25 setup calls
                    "\"1\" \"1\" \"1\" \"5.0000\" \"<V8197 <A (0.0000 0.0000 0.0000 )>>\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"1\" \"1\" \"(0.0000 0.0000 0.0000 )\" \"0.9273\"
\"(3.0000 4.0000 0.0000 )\" \"\\\"0\\\"\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"-1\" \"<VLA>\" \"0\" nil \"NIL\" \"3\"
\"NIL\" \"4\" \"NIL\" \"2\" \"NIL\" \"5\" \"ERROR\" \"ERROR\" \"5\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"5\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"NIL\" \"NIL\" \"(1.0000 2.0000 0.0000 )\" \"NIL\" \"(0.0000 0.0000 0.0000 )\" \"ERROR\" \"NIL\" \":VLAX-FALSE\" \"NIL\" \":VLAX-TRUE\" \"NIL\" \"NIL\"
\":VLAX-TRUE\" \"NIL\" \"ERROR\" \"NIL\" \"6\" \"NIL\" \"2\" \"NIL\" \"ERROR\" \"NIL\" \"(1.0000 1.0000 0.0000 )\" \"NIL\" \"(2.0000 2.0000 0.0000 )\"
\"NIL\" \"(3.0000 3.0000 0.0000 )\" \"NIL\" \"(1.0000 2.0000 0.0000 )\" \"ERROR\" \"ERROR\" \"NIL\" \"0\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"NIL\" \"\\\"XYZ\\\"\" \"NIL\" \"\\\"5\\\"\" \"ERROR\" \"NIL\" \"2.0000\" \"NIL\" \"3.0000\" \"ERROR\" \"ERROR\" \"3.0000\" \"NIL\"
\"(4.0000 6.0000 0.0000 )\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"NIL\" \"ERROR\" \"<V8201 <A (<ACDBCIRCLE> )>>\" \"<V8201 <A (<ACDBCIRCLE> )>>\" \"<V8201 <A (<ACDBCIRCLE> )>>\" \"<ACDBLINE>\"
\"<V8204 <A ERR>>\" \"ERROR\" \"ERROR\" \"<ACDBLINE>\" \"<ACDBCIRCLE>\" \"<ACDBCIRCLE>\" \"<ACDBCIRCLE>\" \"ERROR\" \"NIL\"
\"(9.0000 12.0000 0.0000 )\" \"NIL\" \"NIL\" \"(11.0000 14.0000 0.0000 )\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\"
\"(<ACDBCIRCLE> )\" \"(<ACDBCIRCLE> )\" \"NIL\" \"NIL\" \"NIL\" \"<ACDBLINE>\" \"<ACDBCIRCLE>\" \"<ACDBPOLYLINE>\" \"ERROR\" \"<ACDBLINE>\"
\"<ACDBLAYERTABLERECORD>\" \"ERROR\" \"<ACDBLAYERTABLERECORD>\" \"ERROR\" nil \"<ACDBLAYERTABLERECORD>\" \"ERROR\" \"ERROR\" \"NIL\" \"SAFEARRAY\"
\"NIL\" \"<A (14.0000 18.0000 0.0000 )>\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\"
\"T\" \"NIL\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"T\" \"T\" \"T\" \"NIL\" \"NIL\" \"T\" \"T\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"<ACDBLAYERTABLE>\" \"ERROR\" \"ERROR\" \"ERROR\" \"<ACDBLINE>\" \"ERROR\" \"ERROR\" \"ERROR\"
\"<ACDBLAYERTABLE>\" \"<ACDBLAYERTABLERECORD>\" \"\\\"0\\\"\" nil \"<ACDBLAYERTABLE>\" \"<ACDBLINE>\" \"NIL\" \"<ENAME>\" \"ERROR\" \"ERROR\" \"ERROR\"
\"3\" \"ERROR\" \"ERROR\" \"<ACDBLINE>\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\"
\"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"<ACDBLINETYPETABLE>\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"5\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"<ACDBLAYERTABLERECORD>\" \"<ACDBLAYERTABLERECORD>\" \"ERROR\" \"ERROR\" \"ERROR\"
\"<ACDBLAYERTABLERECORD>\" \"<ACDBLINE>\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"T\" \"T\" \"ERROR\" \"T\" \"NIL\"")))

(test values-converted-for-members
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 4)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(entmake '((0 . \"LINE\") (8 . \"0\") (62 . 1) (10 0.0 0.0 0.0) (11 3.0 4.0 0.0))) (setq el (entlast) vl (vlax-ename->vla-object el))
(entmake '((0 . \"CIRCLE\") (8 . \"0\") (10 5.0 5.0 0.0) (40 . 2.0))) (setq ec (entlast) vc (vlax-ename->vla-object ec))
(entmake '((0 . \"TEXT\") (8 . \"0\") (10 0.0 9.0 0.0) (40 . 1.0) (1 . \"abc\"))) (setq et (entlast) vt (vlax-ename->vla-object et))
(entmake '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (10 0.0 0.0) (10 1.0 0.0) (10 1.0 1.0))) (setq vp (vlax-ename->vla-object (entlast)))
(entmake '((0 . \"LINE\") (8 . \"0\") (10 1.0 5.0 0.0) (11 2.0 5.0 0.0))) (setq lk (vlax-ename->vla-object (entlast)))
(setq app (vlax-get-acad-object) doc (vla-get-activedocument app) ms (vla-get-modelspace doc) lay (vla-get-layers doc) l0 (vla-add lay \"RF-L1\") p1 (vlax-3d-point '(1.0 2.0 0.0)) p2 (vlax-3d-point '(4.0 6.0 0.0)))
")
        (calls "(vlax-put-property vl 'color 2) (vlax-get vl 'color) (vlax-put-property vl 'color 2.5) (vlax-get vl 'color)
(vlax-put-property vl 'color 3.5) (vlax-get vl 'color) (vlax-put-property vl 'color 4.49) (vlax-get vl 'color)
(vlax-put-property vl 'color \"6\") (vlax-get vl 'color) (vlax-put-property vl 'color \"2.7\") (vlax-get vl 'color)
(vlax-put-property vl 'color \"abc\") (vlax-get vl 'color) (vlax-put-property vl 'color \"\") (vlax-get vl 'color)
(vlax-put-property vl 'color T) (vlax-get vl 'color) (vlax-put-property vl 'color :vlax-true) (vlax-get vl 'color)
(vlax-put-property vl 'color :vlax-false) (vlax-get vl 'color) (vlax-put-property vl 'color (vlax-make-variant 7))
(vlax-get vl 'color) (vlax-put-property vl 'color (vlax-make-variant \"5\")) (vlax-get vl 'color)
(vlax-put-property vl 'color (vlax-make-variant 3.5)) (vlax-get vl 'color) (vlax-put-property vl 'color '(1))
(vlax-get vl 'color) (vlax-put-property vl 'color 'red) (vlax-get vl 'color) (vlax-put-property vl 'color el)
(vlax-get vl 'color) (vlax-put-property vl 'color 300.0) (vlax-get vl 'color) (vlax-put-property vl 'color 1e10)
(vlax-get vl 'color) (vlax-put-property vl 'color \"-1\") (vlax-get vl 'color) (vlax-put-property vt 'height 2)
(vlax-get vt 'height) (vlax-put-property vt 'height 2.5) (vlax-get vt 'height) (vlax-put-property vt 'height \"3.5\")
(vlax-get vt 'height) (vlax-put-property vt 'height \"4\") (vlax-get vt 'height) (vlax-put-property vt 'height \"3,5\")
(vlax-get vt 'height) (vlax-put-property vt 'height \" 6 \") (vlax-get vt 'height) (vlax-put-property vt 'height \"1e1\")
(vlax-get vt 'height) (vlax-put-property vt 'height \"abc\") (vlax-get vt 'height) (vlax-put-property vt 'height \"\")
(vlax-get vt 'height) (vlax-put-property vt 'height T) (vlax-get vt 'height) (vlax-put-property vt 'height :vlax-true)
(vlax-get vt 'height) (vlax-put-property vt 'height (vlax-make-variant 7)) (vlax-get vt 'height)
(vlax-put-property vt 'height (vlax-make-variant \"5\")) (vlax-get vt 'height) (vlax-put-property vt 'height '(1.0))
(vlax-get vt 'height) (vlax-put-property vt 'height vl) (vlax-get vt 'height)
(vlax-put-property vt 'height (vlax-make-variant 0.5 4)) (vlax-get vt 'height) (vlax-put-property vt 'textstring \"a\")
(vlax-get vt 'textstring) (vlax-put-property vt 'textstring 5) (vlax-get vt 'textstring) (vlax-put-property vt 'textstring 5.5)
(vlax-get vt 'textstring) (vlax-put-property vt 'textstring 100000.0) (vlax-get vt 'textstring)
(vlax-put-property vt 'textstring 1e20) (vlax-get vt 'textstring) (vlax-put-property vt 'textstring -3)
(vlax-get vt 'textstring) (vlax-put-property vt 'textstring T) (vlax-get vt 'textstring)
(vlax-put-property vt 'textstring :vlax-true) (vlax-get vt 'textstring) (vlax-put-property vt 'textstring 'sym)
(vlax-get vt 'textstring) (vlax-put-property vt 'textstring (vlax-make-variant \"b\")) (vlax-get vt 'textstring)
(vlax-put-property vt 'textstring (vlax-make-variant 8)) (vlax-get vt 'textstring) (vlax-put-property vt 'textstring '(\"a\"))
(vlax-get vt 'textstring) (vlax-put-property vt 'textstring vl) (vlax-get vt 'textstring)
(vlax-put-property vl 'visible :vlax-false) (vlax-get vl 'visible) (vlax-put-property vl 'visible 0) (vlax-get vl 'visible)
(vlax-put-property vl 'visible 1) (vlax-get vl 'visible) (vlax-put-property vl 'visible 2.0) (vlax-get vl 'visible)
(vlax-put-property vl 'visible -1) (vlax-get vl 'visible) (vlax-put-property vl 'visible \"0\") (vlax-get vl 'visible)
(vlax-put-property vl 'visible \"1\") (vlax-get vl 'visible) (vlax-put-property vl 'visible \"true\") (vlax-get vl 'visible)
(vlax-put-property vl 'visible \"abc\") (vlax-get vl 'visible) (vlax-put-property vl 'visible (vlax-make-variant 0))
(vlax-get vl 'visible) (vlax-put-property vl 'visible (vlax-make-variant :vlax-false)) (vlax-get vl 'visible)
(vlax-put-property vl 'visible 'x) (vlax-get vl 'visible) (vlax-put vl 'visible :vlax-false) (vlax-get vl 'visible)
(vlax-put vl 'visible 0) (vlax-get vl 'visible) (vlax-put vl 'visible 1) (vlax-get vl 'visible) (vlax-put vl 'visible nil)
(vlax-get vl 'visible) (vlax-put vl 'visible T) (vlax-get vl 'visible) (vlax-put vl 'visible \"0\") (vlax-get vl 'visible)
(vlax-put-property vl 'startpoint p1) (vlax-get vl 'startpoint) (vlax-put-property vl 'startpoint (vlax-variant-value p2))
(vlax-get vl 'startpoint) (vlax-put-property vl 'startpoint (vlax-make-variant '(1.0 2.0 3.0))) (vlax-get vl 'startpoint)
(vlax-put-property vl 'startpoint (vlax-safearray-fill (vlax-make-safearray vlax-vbinteger '(0 . 2)) '(7 8 9)))
(vlax-get vl 'startpoint)
(vlax-put-property vl 'startpoint (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble '(0 . 1)) '(1.0 2.0)))
(vlax-get vl 'startpoint)
(vlax-put-property vl 'startpoint (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble '(0 . 3)) '(1.0 2.0 3.0 4.0)))
(vlax-get vl 'startpoint)
(vlax-put-property vl 'startpoint (vlax-safearray-fill (vlax-make-safearray vlax-vbvariant '(0 . 2)) '(3 4 5)))
(vlax-get vl 'startpoint)
(vlax-put-property vl 'startpoint (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble '(1 . 3)) '(6.0 6.0 6.0)))
(vlax-get vl 'startpoint) (vlax-put-property vl 'startpoint \"a\") (vlax-get vl 'startpoint) (vlax-put-property vl 'startpoint el)
(vlax-get vl 'startpoint) (vlax-put vl 'startpoint '(1.0 2.0 3.0)) (vlax-get vl 'startpoint) (vlax-put vl 'startpoint '(4 5 6))
(vlax-get vl 'startpoint) (vlax-put vl 'startpoint '(4.0 5 6)) (vlax-get vl 'startpoint) (vlax-put vl 'startpoint '(7.0 8.0))
(vlax-get vl 'startpoint) (vlax-put vl 'startpoint '(7.0 8.0 9.0 1.0)) (vlax-get vl 'startpoint)
(vlax-put vl 'startpoint '(\"1\" \"2\" \"3\")) (vlax-get vl 'startpoint) (vlax-put vl 'startpoint (vlax-variant-value p2))
(vlax-get vl 'startpoint) (vlax-put vl 'startpoint p1) (vlax-get vl 'startpoint) (vlax-put vl 'startpoint '(1.0 2.0 nil))
(vlax-get vl 'startpoint) (vlax-put vl 'startpoint '(1.0 2.0 . 3.0)) (vlax-get vl 'startpoint)
(vlax-put vl 'normal '(0.0 0.0 2.0)) (vlax-get vl 'normal) (vlax-put vl 'normal '(0.0 0.0 0.0)) (vlax-get vl 'normal)
(vlax-put vl 'normal '(0.0 0.0 1.0)) (vlax-get vl 'normal) (vlax-put vp 'coordinates '(0.0 0.0 5.0 0.0 5.0 5.0))
(vlax-get vp 'coordinates) (vlax-put vp 'coordinates '(0 0 6 0 6 6)) (vlax-get vp 'coordinates)
(vlax-put vp 'coordinates '(0.0 0.0 5.0)) (vlax-get vp 'coordinates) (vlax-put vp 'coordinates '(0.0 0.0 7.0 0.0))
(vlax-get vp 'coordinates) (vla-put-layeron l0 0) (vla-get-layeron l0) (vla-put-layeron l0 1) (vla-get-layeron l0)
(vla-put-layeron l0 nil) (vla-get-layeron l0) (vla-put-layeron l0 T) (vla-get-layeron l0) (vla-put-layeron l0 \"0\")
(vla-get-layeron l0) (vla-put-layeron l0 :vlax-true) (vlax-put l0 'layeron 0) (vlax-get l0 'layeron) (vlax-put l0 'layeron -1)
(vlax-get l0 'layeron) (vla-put-lineweight vl \"25\") (vla-get-lineweight vl) (vla-put-lineweight vl 13.0) (vla-get-lineweight vl)
(vla-put-lineweight vl 14) (vla-put-linetypescale vl 2) (vla-get-linetypescale vl) (vla-put-linetypescale vl \"3\")
(vla-get-linetypescale vl) (vla-put-radius vc \"2.5\") (vla-get-radius vc) (vla-put-radius vc 3) (vla-get-radius vc)
(vla-put-alignment vt 4.0) (vla-get-alignment vt) (vla-put-alignment vt \"0\") (vla-get-alignment vt) (vla-put-layer vl 5)
(vla-put-layer vl 'RF-L1) (vla-get-layer vl) (vla-put-linetype vl 0) (vla-get-linetype vl) (vla-move vl p1 p2)
(vla-move vl (vlax-variant-value p1) (vlax-variant-value p2)) (vla-move vl '(0.0 0.0 0.0) '(1.0 1.0 0.0))
(vla-move vl '(0 0 0) '(1 1 0)) (vlax-invoke vl 'move '(0 0 0) '(1 1 0)) (vlax-invoke vl 'move '(0.0 0.0 0.0) '(1 1 0))
(vlax-invoke vl 'move '(0.0 0.0) '(1.0 1.0)) (vlax-invoke vl 'move (vlax-variant-value p1) (vlax-variant-value p2))
(vlax-invoke vl 'move p1 p2) (vlax-invoke vl 'rotate '(0.0 0.0 0.0) 1) (vlax-invoke vl 'rotate '(0.0 0.0 0.0) \"1\")
(vlax-invoke vl 'rotate '(0.0 0.0 0.0) T) (vlax-invoke vl 'scaleentity '(0.0 0.0 0.0) 0)
(vlax-invoke vl 'scaleentity '(0.0 0.0 0.0) 2) (vlax-invoke ms 'addtext \"a\" '(0.0 0.0 0.0) 1)
(vlax-invoke ms 'addtext 5 '(0.0 0.0 0.0) 1) (vla-get-textstring (vlax-invoke ms 'addtext 5 '(0.0 0.0 0.0) 1))
(vlax-invoke ms 'addtext nil '(0.0 0.0 0.0) 1) (vlax-invoke ms 'addtext \"a\" '(0.0 0.0 0.0) \"2\")
(vlax-invoke ms 'addtext 'sym '(0.0 0.0 0.0) 1) (vlax-invoke ms 'addpoint '(1 2 3)) (vlax-invoke ms 'addpoint '(1.0 2.0))
(vlax-invoke ms 'addpoint nil) (vlax-invoke ms 'addarc '(0.0 0.0 0.0) 1 0 \"1\")
(vlax-invoke ms 'addlightweightpolyline '(0 0 1 1)) (vlax-invoke ms 'addlightweightpolyline '(0.0 0.0))
(vlax-invoke ms 'addlightweightpolyline '(0.0 0.0 1.0)) (vlax-invoke ms 'add3dpoly '(0.0 0.0 0.0 1.0 1.0 1.0))
(vlax-invoke ms 'addspline '(0.0 0.0 0.0 1.0 1.0 1.0 2.0 0.0 0.0) '(1.0 0.0 0.0) '(1.0 0.0 0.0))
(vlax-invoke vl 'intersectwith vc) (vlax-invoke vl 'intersectwith vc 0 0) (vlax-invoke vl 'intersectwith vc \"0\")
(vlax-invoke vl 'intersectwith vc 0.0) (vlax-invoke vl 'intersectwith vc 9) (vlax-invoke vl 'intersectwith el 0)
(vlax-invoke vl 'intersectwith vt 0) (vlax-invoke lk 'intersectwith vc 0) (vlax-invoke lk 'intersectwith vc 1)
(vlax-invoke lk 'intersectwith vc 2) (vlax-invoke lk 'intersectwith vc 3) (vlax-invoke-method doc 'handletoobject 1)
(vlax-invoke-method doc 'handletoobject \"1\") (vlax-invoke-method doc 'handletoobject 2.0)
(vlax-invoke doc 'getvariable \"OSMODE\") (vlax-invoke doc 'getvariable 5) (vlax-invoke doc 'setvariable \"LTSCALE\" 2)
(getvar \"LTSCALE\") (vlax-invoke doc 'setvariable \"LTSCALE\" \"3\") (getvar \"LTSCALE\") (vlax-invoke doc 'setvariable \"LTSCALE\" 1.0)
(vlax-invoke doc 'setvariable \"OSMODE\" 0.0) (vlax-invoke doc 'setvariable \"OSMODE\" \"0\") (vla-add lay 5)
(vlax-invoke lay 'add 5.5) (vlax-invoke lay 'add 'rf-sym) (vlax-invoke lay 'item \"0\") (vlax-invoke lay 'item 5)
(vlax-invoke lay 'item 0.6) (vlax-invoke lay 'item 0.5) (vlax-invoke lay 'item T) (vlax-invoke lay 'item (vlax-make-variant 0))
(vlax-invoke lay 'item (vlax-make-variant \"0\")) (progn (setq mn nil) (vlax-invoke vl 'getboundingbox 'mn 'mx) mn)
(progn (setq mn nil) (vla-getboundingbox vl 'mn 'mx) mn) (progn (setq mn 5) (vla-getboundingbox vl 'mn 'mx) mn)"))
    (%by-name-gives :autocad-2022 setup calls
                    "\"NIL\" \"2\" \"NIL\" \"2\" \"NIL\" \"4\" \"NIL\" \"4\" \"NIL\" \"6\" \"ERROR\" \"6\" \"ERROR\" \"6\" \"ERROR\" \"6\" \"ERROR\" \"6\" \"ERROR\" \"6\" \"NIL\" \"0\" \"NIL\"
\"7\" \"NIL\" \"5\" \"NIL\" \"4\" \"ERROR\" \"4\" \"ERROR\" \"4\" \"ERROR\" \"4\" \"ERROR\" \"4\" \"ERROR\" \"4\" \"ERROR\" \"4\" \"NIL\" \"2.0000\" \"NIL\" \"2.5000\"
nil nil \"NIL\" \"4.0000\" nil nil \"NIL\" \"6.0000\" \"NIL\" \"10.0000\" \"ERROR\" \"10.0000\" \"ERROR\" \"10.0000\" \"ERROR\" \"10.0000\" \"ERROR\"
\"10.0000\" \"NIL\" \"7.0000\" \"NIL\" \"5.0000\" \"ERROR\" \"5.0000\" \"ERROR\" \"5.0000\" \"NIL\" \"0.5000\" \"NIL\" \"\\\"A\\\"\" \"NIL\" \"\\\"5\\\"\" \"NIL\" nil
\"NIL\" \"\\\"100000\\\"\" \"NIL\" \"\\\"1E+20\\\"\" \"NIL\" \"\\\"-3\\\"\" \"NIL\" \"\\\"-1\\\"\" \"NIL\" \"\\\"-1\\\"\" \"ERROR\" \"\\\"-1\\\"\" \"NIL\" \"\\\"B\\\"\" \"NIL\" \"\\\"8\\\"\"
\"ERROR\" \"\\\"8\\\"\" \"ERROR\" \"\\\"8\\\"\" \"NIL\" \"0\" \"NIL\" \"0\" \"NIL\" \"-1\" \"NIL\" \"-1\" \"NIL\" \"-1\" \"NIL\" \"0\" \"NIL\" \"-1\" \"NIL\" \"-1\" \"ERROR\"
\"-1\" \"NIL\" \"0\" \"NIL\" \"0\" \"ERROR\" \"0\" \"NIL\" \"-1\" \"NIL\" \"0\" \"NIL\" \"-1\" \"ERROR\" \"-1\" \"NIL\" \"-1\" \"NIL\" \"0\" \"NIL\"
\"(1.0000 2.0000 0.0000 )\" \"NIL\" \"(4.0000 6.0000 0.0000 )\" \"ERROR\" \"(4.0000 6.0000 0.0000 )\" \"ERROR\" \"(4.0000 6.0000 0.0000 )\"
\"ERROR\" \"(4.0000 6.0000 0.0000 )\" \"ERROR\" \"(4.0000 6.0000 0.0000 )\" \"ERROR\" \"(4.0000 6.0000 0.0000 )\" \"NIL\"
\"(6.0000 6.0000 6.0000 )\" \"ERROR\" \"(6.0000 6.0000 6.0000 )\" \"ERROR\" \"(6.0000 6.0000 6.0000 )\" \"NIL\" \"(1.0000 2.0000 3.0000 )\"
\"ERROR\" \"(1.0000 2.0000 3.0000 )\" \"ERROR\" \"(1.0000 2.0000 3.0000 )\" \"ERROR\" \"(1.0000 2.0000 3.0000 )\" \"ERROR\"
\"(1.0000 2.0000 3.0000 )\" \"ERROR\" \"(1.0000 2.0000 3.0000 )\" \"ERROR\" \"(1.0000 2.0000 3.0000 )\" \"ERROR\" \"(1.0000 2.0000 3.0000 )\"
\"ERROR\" \"(1.0000 2.0000 3.0000 )\" \"ERROR\" \"(1.0000 2.0000 3.0000 )\" \"NIL\" \"(0.0000 0.0000 1.0000 )\" \"ERROR\"
\"(0.0000 0.0000 1.0000 )\" \"NIL\" \"(0.0000 0.0000 1.0000 )\" \"NIL\" \"(0.0000 0.0000 5.0000 0.0000 5.0000 5.0000 )\" \"ERROR\"
\"(0.0000 0.0000 5.0000 0.0000 5.0000 5.0000 )\" \"ERROR\" \"(0.0000 0.0000 5.0000 0.0000 5.0000 5.0000 )\" \"NIL\"
\"(0.0000 0.0000 7.0000 0.0000 )\" \"NIL\" \":VLAX-FALSE\" \"NIL\" \":VLAX-TRUE\" \"ERROR\" \":VLAX-TRUE\" \"NIL\" \":VLAX-TRUE\" \"NIL\"
\":VLAX-FALSE\" \"NIL\" \"NIL\" \"0\" \"NIL\" \"-1\" \"NIL\" \"25\" \"NIL\" \"13\" \"ERROR\" \"NIL\" \"2.0000\" \"NIL\" \"3.0000\" nil nil \"NIL\" \"3.0000\"
\"NIL\" \"4\" \"NIL\" \"0\" \"ERROR\" \"ERROR\" \"\\\"0\\\"\" \"ERROR\" \"\\\"BYLAYER\\\"\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"<ACDBTEXT>\" \"<ACDBTEXT>\" \"\\\"5\\\"\" \"ERROR\" \"<ACDBTEXT>\" nil \"ERROR\" \"ERROR\" \"ERROR\"
\"<ACDBARC>\" \"ERROR\" \"ERROR\" \"ERROR\" \"<ACDB3DPOLYLINE>\" \"<ACDBSPLINE>\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"NIL\"
\"(2.0000 5.0000 0.0000 )\" \"(8.0000 5.0000 0.0000 2.0000 5.0000 0.0000 )\" \"(2.0000 5.0000 0.0000 )\"
\"(8.0000 5.0000 0.0000 2.0000 5.0000 0.0000 )\" \"<ACDBBLOCKTABLE>\" \"<ACDBBLOCKTABLE>\" \"<ACDBLAYERTABLE>\" \"0\" \"ERROR\" \"NIL\"
\"2.0000\" nil \"2.0000\" \"NIL\" \"NIL\" nil \"<ACDBLAYERTABLERECORD>\" nil nil \"<ACDBLAYERTABLERECORD>\" \"ERROR\" \"<ACDBLAYERTABLERECORD>\"
\"<ACDBLAYERTABLERECORD>\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" nil nil")
    (%by-name-gives :bricscad-v25 setup calls
                    "\"NIL\" \"2\" \"NIL\" \"2\" \"NIL\" \"3\" \"NIL\" \"4\" \"NIL\" \"6\" \"ERROR\" \"6\" \"ERROR\" \"6\" \"ERROR\" \"6\" \"ERROR\" \"6\" \"ERROR\" \"6\" \"NIL\" \"0\" \"NIL\"
\"7\" \"NIL\" \"5\" \"NIL\" \"4\" \"ERROR\" \"4\" \"ERROR\" \"4\" \"ERROR\" \"4\" \"ERROR\" \"4\" nil nil \"ERROR\" nil \"NIL\" \"2.0000\" \"NIL\" \"2.5000\" nil
nil \"NIL\" \"4.0000\" nil nil \"NIL\" \"6.0000\" \"NIL\" \"10.0000\" \"ERROR\" \"10.0000\" \"ERROR\" \"10.0000\" \"ERROR\" \"10.0000\" \"ERROR\"
\"10.0000\" \"NIL\" \"7.0000\" \"NIL\" \"5.0000\" \"ERROR\" \"5.0000\" \"ERROR\" \"5.0000\" \"NIL\" \"0.5000\" \"NIL\" \"\\\"A\\\"\" \"NIL\" \"\\\"5\\\"\" \"NIL\" nil
\"NIL\" \"\\\"100000\\\"\" \"NIL\" \"\\\"1E+20\\\"\" \"NIL\" \"\\\"-3\\\"\" \"NIL\" \"\\\"TRUE\\\"\" \"NIL\" \"\\\"TRUE\\\"\" \"ERROR\" \"\\\"TRUE\\\"\" \"NIL\" \"\\\"B\\\"\" \"NIL\"
\"\\\"8\\\"\" \"ERROR\" \"\\\"8\\\"\" \"ERROR\" \"\\\"8\\\"\" \"NIL\" \"0\" \"NIL\" \"0\" \"NIL\" \"-1\" \"NIL\" \"-1\" \"NIL\" \"-1\" \"NIL\" \"0\" \"NIL\" \"-1\" \"NIL\" \"-1\"
\"ERROR\" \"-1\" \"NIL\" \"0\" \"NIL\" \"0\" \"ERROR\" \"0\" \"NIL\" \"0\" \"NIL\" \"0\" \"NIL\" \"-1\" \"NIL\" \"0\" \"NIL\" \"-1\" \"NIL\" \"0\" \"NIL\"
\"(1.0000 2.0000 0.0000 )\" \"NIL\" \"(4.0000 6.0000 0.0000 )\" \"ERROR\" \"(4.0000 6.0000 0.0000 )\" \"NIL\" \"(7.0000 8.0000 9.0000 )\"
\"NIL\" \"(1.0000 2.0000 0.0000 )\" \"NIL\" \"(1.0000 2.0000 3.0000 )\" \"ERROR\" \"(1.0000 2.0000 3.0000 )\" \"NIL\"
\"(6.0000 6.0000 6.0000 )\" \"ERROR\" \"(6.0000 6.0000 6.0000 )\" \"ERROR\" \"(6.0000 6.0000 6.0000 )\" \"NIL\" \"(1.0000 2.0000 3.0000 )\"
\"NIL\" \"(4.0000 5.0000 6.0000 )\" \"NIL\" \"(4.0000 5.0000 6.0000 )\" \"NIL\" \"(7.0000 8.0000 0.0000 )\" \"NIL\" \"(7.0000 8.0000 9.0000 )\"
\"ERROR\" \"(7.0000 8.0000 9.0000 )\" \"NIL\" \"(4.0000 6.0000 0.0000 )\" \"NIL\" \"(1.0000 2.0000 0.0000 )\" \"ERROR\"
\"(1.0000 2.0000 0.0000 )\" nil \"(1.0000 2.0000 0.0000 )\" \"NIL\" \"(0.0000 0.0000 1.0000 )\" \"ERROR\" \"(0.0000 0.0000 1.0000 )\" \"NIL\"
\"(0.0000 0.0000 1.0000 )\" \"NIL\" \"(0.0000 0.0000 5.0000 0.0000 5.0000 5.0000 )\" \"NIL\"
\"(0.0000 0.0000 6.0000 0.0000 6.0000 6.0000 )\" \"ERROR\" \"(0.0000 0.0000 6.0000 0.0000 6.0000 6.0000 )\" \"NIL\"
\"(0.0000 0.0000 7.0000 0.0000 )\" \"NIL\" \":VLAX-FALSE\" \"NIL\" \":VLAX-TRUE\" \"NIL\" \":VLAX-FALSE\" \"NIL\" \":VLAX-TRUE\" \"NIL\"
\":VLAX-FALSE\" \"NIL\" \"NIL\" \"0\" \"NIL\" \"-1\" \"NIL\" \"25\" \"NIL\" \"13\" \"NIL\" \"NIL\" \"2.0000\" \"NIL\" \"3.0000\" nil nil \"NIL\" \"3.0000\" \"NIL\"
\"4\" \"NIL\" \"0\" \"ERROR\" \"ERROR\" \"\\\"0\\\"\" \"ERROR\" \"\\\"BYLAYER\\\"\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"<ACDBTEXT>\" \"<ACDBTEXT>\" \"\\\"5\\\"\" \"ERROR\" \"<ACDBTEXT>\" nil \"<ACDBPOINT>\" \"<ACDBPOINT>\" \"ERROR\" \"<ACDBARC>\"
\"<ACDBPOLYLINE>\" \"ERROR\" \"ERROR\" \"<ACDB3DPOLYLINE>\" \"<ACDBSPLINE>\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" nil
\"(2.0000 5.0000 0.0000 )\" \"(8.0000 5.0000 0.0000 2.0000 5.0000 0.0000 )\" \"(2.0000 5.0000 0.0000 )\"
\"(8.0000 5.0000 0.0000 2.0000 5.0000 0.0000 )\" \"<ACDBBLOCKTABLE>\" \"<ACDBBLOCKTABLE>\" \"<ACDBLAYERTABLE>\" \"0\" \"NIL\" \"NIL\" \"2.0000\"
\"NIL\" \"3.0000\" \"NIL\" \"NIL\" \"NIL\" \"<ACDBLAYERTABLERECORD>\" nil \"ERROR\" \"<ACDBLAYERTABLERECORD>\" \"ERROR\" \"<ACDBLAYERTABLERECORD>\"
\"<ACDBLAYERTABLERECORD>\" \"ERROR\" \"<ACDBLAYERTABLERECORD>\" \"<ACDBLAYERTABLERECORD>\" \"<A (0.0000 0.0000 0.0000 )>\"
\"<A (0.0000 0.0000 0.0000 )>\" \"<A (0.0000 0.0000 0.0000 )>\"")))

(test bricscad-on-macos-takes-no-integers-for-booleans
  (is (string-equal "(T nil)"
                    (%dialect-print :bricscad-v26-macos "(progn (vl-load-com) (entmake (list (cons 0 \"POINT\") (list 10 5.0 5.0 0.0)))
(setq v (vlax-ename->vla-object (entlast)))
(mapcar '(lambda (x) (vl-catch-all-error-p (vl-catch-all-apply 'vlax-put-property (list v 'visible x)))) (list 1 :vlax-false)))"))))

(test members-take-lists-and-arrays-where-no-product-is-followed
  (dolist (point '("'(1 2 0)" "(list 1.0 2.0 0.0)" "(vlax-3d-point 1.0 2.0)"))
    (is (string-equal "(1.0 2.0 0.0)"
                      (%dialect-print :lax (format nil "(progn (vl-load-com) (entmake (list (cons 0 \"POINT\") (list 10 5.0 5.0 0.0)))
(setq v (vlax-ename->vla-object (entlast))) (vlax-put v 'coordinates ~A) (vlax-get v 'coordinates))" point))))))

(test a-loop-over-what-is-no-collection
  "Interpreted, and compiled in a function."
  (dolist (source '("(vlax-for x nil 1)" "(progn (defun f () (vlax-for x nil 1)) (f))"))
    (is (string-equal "nil" (%dialect-print :bricscad-v25 (format nil "(progn (vl-load-com) ~A)" source))))
    (is (string-equal "T" (%dialect-print :autocad-2022 (format nil "(progn (vl-load-com) (vl-catch-all-error-p (vl-catch-all-apply '(lambda () ~A))))" source))))))
