;;;; probe-table-contents-2.lsp -- blocks in the cells of tables: their groups, attributes, places; value formats; data types
(vl-load-com)
(close (open okw-result-file "w"))
(defun dr-out (s / o) (setq o (open okw-result-file "a")) (write-line s o) (close o))
(defun tb-kind (e / d) (setq d (vl-catch-all-apply 'entget (list e))) (if (or (vl-catch-all-error-p d) (null d)) 'NOTHING (cdr (assoc 0 d))))
(defun dr-rd (x) (cond ((= (type x) 'REAL) (/ (fix (+ (* 100000.0 x) (if (< x 0) -0.5 0.5))) 100000.0)) ((= (type x) 'ENAME) (tb-kind x)) ((and (listp x) x) (if (listp (cdr x)) (mapcar 'dr-rd x) (cons (car x) (dr-rd (cdr x))))) (t x)))
(defun dr-str (x) (vl-prin1-to-string (dr-rd x)))
(dr-out (strcat "product " (dr-str (getvar "PRODUCT")) " " (dr-str (getvar "ACADVER"))))
(setvar "CMDECHO" 0) (setvar "OSMODE" 0)
(setq tb-doc (vla-get-activedocument (vlax-get-acad-object)) tb-ms (vla-get-modelspace tb-doc))
;; one expression: what it gives, plain
(defun tb-plain (v)
  (cond ((vl-catch-all-error-p v) "ERR") ((= (type v) 'VARIANT) (strcat "V" (itoa (vlax-variant-type v)) ":" (tb-plain (vlax-variant-value v)))) ((= (type v) 'SAFEARRAY) (dr-str (vlax-safearray->list v)))
        ((= (type v) 'VLA-OBJECT) (if (vlax-property-available-p v 'ObjectName) (vlax-get v 'ObjectName) "OBJECT")) (t (dr-str v))))
(defun tb-ev (s) (dr-out (strcat s " => " (tb-plain (vl-catch-all-apply 'eval (list (read s)))))))
(defun tb-all (l) (foreach s l (tb-ev s)))
(setq tb-none '((171 . 1) (172 . 0) (173 . 0) (174 . 0) (175 . 1) (176 . 1) (91 . 0) (178 . 0) (145 . 0.0) (92 . 0) (301 . "CELL_VALUE") (93 . 3) (93 . 6) (93 . 7) (90 . 0) (90 . 4) (94 . 0) (300 . "") (302 . "") (304 . "ACVALUE_END")))
(defun tb-show (label e / l g cell n) (dr-out (strcat label " groups")) (setq l (cdr (member '(100 . "AcDbTable") (entget e))) cell "" n -1)
  (foreach g l (if (equal g '(171 . 1)) (progn (if (or (< n 0) (/= cell "")) (dr-out (strcat "  " (itoa n) ":" cell))) (setq cell "" n (1+ n))))
    (if (or (< n 0) (not (member g tb-none))) (setq cell (strcat cell " " (dr-str g)))))
  (dr-out (strcat "  " (itoa n) ":" cell)))
(defun tb-block (label e / b x d) (setq b (cdr (assoc 2 (entget e)))) (dr-out (strcat label " block " (dr-str b)))
  (if (and b (setq x (cdr (assoc -2 (tblsearch "BLOCK" b)))))
    (while x (setq d (entget x)) (dr-out (strcat "  " (dr-str (vl-remove-if (function (lambda (g) (member (car g) '(-1 0 5 100 102 330 360 67 410 210 440 8 72 73 44 46)))) (cons (cons 1000 (cdr (assoc 0 d))) d))))) (setq x (entnext x)))))
(defun tb-new (x) (setq ta (vlax-invoke tb-ms 'AddTable (list x 50.0 0.0) 4 3 9.0 30.0) te (vlax-vla-object->ename ta)) (vlax-invoke ta 'SetText 0 0 "Parts") (vlax-invoke ta 'SetText 1 0 "No") (vlax-invoke ta 'SetText 2 1 "abc") te)
(defun tb-section (name) (dr-out (strcat "---- " name)))
(entmake '((0 . "BLOCK") (2 . "TBK") (70 . 0) (10 0.0 0.0 0.0)))
(entmake '((0 . "LINE") (10 0.0 0.0 0.0) (11 2.0 0.0 0.0)))
(entmake '((0 . "CIRCLE") (10 1.0 0.5 0.0) (40 . 0.5)))
(entmake '((0 . "ENDBLK")))
(setq tb-blk (vla-item (vla-get-blocks tb-doc) "TBK") tb-id (vla-get-objectid tb-blk))

;; all the groups of one cell, in their order
(defun tb-cell (label e k / n s) (setq n -1 s "") (foreach g (cdr (member '(100 . "AcDbTable") (entget e))) (if (= 171 (car g)) (setq n (1+ n))) (if (= n k) (setq s (strcat s " " (dr-str g))))) (dr-out (strcat label " cell " (itoa k) s)))
(entmake '((0 . "BLOCK") (2 . "TBA") (70 . 2) (10 0.0 0.0 0.0)))
(entmake '((0 . "LINE") (10 0.0 0.0 0.0) (11 2.0 1.0 0.0)))
(entmake '((0 . "ATTDEF") (10 0.0 1.5 0.0) (40 . 0.5) (1 . "def") (3 . "prompt") (2 . "TAGA") (70 . 0)))
(entmake '((0 . "ENDBLK")))
(tb-section "groups") (tb-new 100.0)
(tb-all '("(vlax-invoke-method ta 'setblocktablerecordid 2 0 tb-id :vlax-true)"
  "(vlax-invoke-method ta 'setblocktablerecordid 2 2 tb-id :vlax-false)"
  "(vlax-invoke-method ta 'settextrotation 2 2 1)"
  "(vlax-invoke-method ta 'getblockrotation 2 2)"
  "(vlax-invoke-method ta 'setcellalignment 2 2 9)"))
(tb-cell "text" te 7) (tb-cell "fit" te 6) (tb-cell "free" te 8) (tb-cell "empty" te 9) (tb-block "groups" te)
(tb-all '("(vlax-invoke-method ta 'setblockrotation 2 0 0.5)"
  "(vlax-invoke-method ta 'getblockscale 2 0)"
  "(vlax-invoke-method ta 'setcellalignment 2 0 1)"
  "(vlax-invoke-method ta 'setcolumnwidth 0 8.0)"
  "(vlax-invoke-method ta 'getblockscale 2 0)"))
(tb-cell "turned" te 6) (tb-block "turned" te)
(tb-all '("(vlax-invoke-method ta 'setblockscale 2 2 20.0)"
  "(vlax-invoke-method ta 'getrowheight 2)"
  "(vlax-invoke-method ta 'getminimumrowheight 2)"
  "(vlax-invoke-method ta 'setrowheight 2 40.0)"
  "(vlax-invoke-method ta 'getblockscale 2 0)"
  "(vlax-invoke-method ta 'setautoscale 2 2 :vlax-true)"
  "(vlax-invoke-method ta 'getblockscale 2 2)"
  "(vlax-invoke-method ta 'setblockrotation 2 2 1.0)"
  "(vlax-invoke-method ta 'getblockscale 2 2)"))
(tb-cell "tall" te 8) (tb-block "tall" te)
(tb-all '("(vlax-invoke-method ta 'mergecells 2 3 0 1)"
  "(vlax-invoke-method ta 'getblockscale 2 0)"
  "(vlax-invoke-method ta 'getcelltype 2 0)"
  "(vlax-invoke-method ta 'getcelltype 3 1)"))
(tb-block "merged" te)
(tb-section "formats") (tb-new 300.0)
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu1%pr3\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu2%pr0\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu2\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%pr3\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu3%pr2\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu5%pr4\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu6\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu2%pr4%zs8\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu2%pr4%ds44\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu2%pr1%th32\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu2%pr2%ct8[0.01]\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu2%pr0%ps[,%]\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu2%pr2%ps[(,)]%zs4\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%au0%pr2\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%au1%pr2\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"abc\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 1234.5678))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"\")"
  "(vlax-invoke-method ta 'gettext 3 0)"))
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 0 (vlax-make-variant 0.256))"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu2%pr2%zs4\")"
  "(vlax-invoke-method ta 'gettext 3 0)"
  "(vlax-invoke-method ta 'setcellformat 3 0 \"%lu2%pr1\")"
  "(vlax-invoke-method ta 'gettext 3 0)"
  "(vlax-invoke-method ta 'getcellvalue 3 0)"
  "(vlax-invoke-method ta 'settext 3 0 \"3.75\")"
  "(vlax-invoke-method ta 'gettext 3 0)"
  "(vlax-invoke-method ta 'getcellvalue 3 0)"
  "(vlax-invoke-method ta 'getcellformat 3 0)"))
(tb-cell "text after a format" te 9)
(tb-all '("(vlax-invoke-method ta 'setcellformat 3 1 \"%lu2%pr1\")"
  "(vlax-invoke-method ta 'getcellformat 3 1)"
  "(vlax-invoke-method ta 'setcellvalue 3 1 (vlax-make-variant 2.25))"
  "(vlax-invoke-method ta 'gettext 3 1)"
  "(vlax-invoke-method ta 'getcellformat 3 1)"
  "(vlax-invoke-method ta 'setcellvalue 2 1 (vlax-make-variant 3.5))"
  "(vlax-invoke-method ta 'gettext 2 1)"
  "(vlax-invoke-method ta 'setcellvalue 2 1 (vlax-make-variant \"s\"))"
  "(vlax-invoke-method ta 'gettext 2 1)"
  "(vlax-invoke-method ta 'setcellvalue 2 1 (vlax-make-variant 4 vlax-vblong))"
  "(vlax-invoke-method ta 'gettext 2 1)"
  "(vlax-invoke-method ta 'setcellformat 3 1 \"%lu2%pr1\")"
  "(vlax-invoke-method ta 'setdataformat 3 1 0 \"\")"
  "(vlax-invoke-method ta 'gettext 3 1)"
  "(vlax-invoke-method ta 'getcellformat 3 1)"))
(tb-section "types") (tb-new 500.0)
(setq dt nil ut nil)
(tb-all '("(vlax-invoke-method ta 'setcelldatatype 3 0 1 0)"
  "(progn (setq dt nil ut nil) (vlax-invoke-method ta 'getcelldatatype 3 0 'dt 'ut) (list dt ut))"))
(tb-all '("(vlax-invoke-method ta 'setcelldatatype 3 0 2 0)"
  "(progn (setq dt nil ut nil) (vlax-invoke-method ta 'getcelldatatype 3 0 'dt 'ut) (list dt ut))"))
(tb-all '("(vlax-invoke-method ta 'setcelldatatype 3 0 2 1)"
  "(progn (setq dt nil ut nil) (vlax-invoke-method ta 'getcelldatatype 3 0 'dt 'ut) (list dt ut))"))
(tb-all '("(vlax-invoke-method ta 'setcelldatatype 3 0 2 2)"
  "(progn (setq dt nil ut nil) (vlax-invoke-method ta 'getcelldatatype 3 0 'dt 'ut) (list dt ut))"))
(tb-all '("(vlax-invoke-method ta 'setcelldatatype 3 0 4 0)"
  "(progn (setq dt nil ut nil) (vlax-invoke-method ta 'getcelldatatype 3 0 'dt 'ut) (list dt ut))"))
(tb-all '("(vlax-invoke-method ta 'setcelldatatype 3 0 8 0)"
  "(progn (setq dt nil ut nil) (vlax-invoke-method ta 'getcelldatatype 3 0 'dt 'ut) (list dt ut))"))
(tb-all '("(vlax-invoke-method ta 'setcelldatatype 3 0 16 0)"
  "(progn (setq dt nil ut nil) (vlax-invoke-method ta 'getcelldatatype 3 0 'dt 'ut) (list dt ut))"))
(tb-all '("(vlax-invoke-method ta 'setcelldatatype 3 0 0 0)"
  "(progn (setq dt nil ut nil) (vlax-invoke-method ta 'getcelldatatype 3 0 'dt 'ut) (list dt ut))"))
(tb-cell "typed" te 9)
(tb-all '("(vlax-invoke-method ta 'setcellvalue 3 1 (vlax-make-variant 1.5))"
  "(vlax-invoke-method ta 'setcelldatatype 3 1 1 0)"
  "(vlax-invoke-method ta 'gettext 3 1)"
  "(vlax-invoke-method ta 'getcellvalue 3 1)"
  "(vlax-invoke-method ta 'setcelldatatype 3 1 4 0)"
  "(vlax-invoke-method ta 'gettext 3 1)"
  "(vlax-invoke-method ta 'getcellvalue 3 1)"
  "(vlax-invoke-method ta 'setcelldatatype 3 1 2 1)"
  "(progn (setq dt nil ut nil) (vlax-invoke-method ta 'getcelldatatype 3 1 'dt 'ut) (list dt ut))"
  "(progn (setq dt nil ut nil) (vlax-invoke-method ta 'getcelldatatype 0 1 'dt 'ut) (list dt ut))"))
(tb-cell "typed value" te 10)
(tb-section "wrong") (tb-new 700.0)
(tb-all '("(vlax-invoke-method ta 'getblockscale 9 0)"
  "(vlax-invoke-method ta 'getblocktablerecordid 9 0)"
  "(vlax-invoke-method ta 'setblockscale 9 0 2.0)"
  "(vlax-invoke-method ta 'setcelltype 9 0 2)"
  "(vlax-invoke-method ta 'setcelltype 3 0 7)"
  "(vlax-invoke-method ta 'getautoscale 3 0)"
  "(vlax-invoke-method ta 'setautoscale 3 0 :vlax-true)"
  "(vlax-invoke-method ta 'setblockrotation 3 0 0.5)"
  "(vlax-invoke-method ta 'getblockrotation 3 0)"
  "(vlax-invoke-method ta 'gettextrotation 3 0)"
  "(vlax-invoke-method ta 'getcellformat 9 0)"
  "(vlax-invoke-method ta 'setcellformat 9 0 \"%lu2\")"
  "(vlax-invoke-method ta 'getcontenttype 9 0)"
  "(vlax-invoke-method ta 'deletecellcontent 9 0)"
  "(vlax-invoke-method ta 'getscale 3 0 0)"
  "(vlax-invoke-method ta 'setcelltype 3 2 2)"
  "(vlax-invoke-method ta 'getcelltype 3 2)"
  "(vlax-invoke-method ta 'getblocktablerecordid 3 2)"))
(tb-cell "wrong" te 9) (tb-cell "made a block" te 11)
(tb-all '("(vlax-invoke-method ta 'settext 2 0 \"x\")"
  "(vlax-invoke-method ta 'setblocktablerecordid 2 0 tb-id :vlax-true)"
  "(vlax-invoke-method ta 'settextstring 2 0 0 \"y\")"
  "(vlax-invoke-method ta 'getcelltype 2 0)"
  "(vlax-invoke-method ta 'gettext 2 0)"
  "(vlax-invoke-method ta 'setblocktablerecordid 2 0 tb-id :vlax-true)"
  "(vlax-invoke-method ta 'setcellvalue 2 0 (vlax-make-variant 3.0))"
  "(vlax-invoke-method ta 'getcelltype 2 0)"
  "(vlax-invoke-method ta 'gettext 2 0)"
  "(vlax-invoke-method ta 'setblocktablerecordid 2 0 tb-id :vlax-true)"
  "(vlax-invoke-method ta 'settext 2 0 \"\")"
  "(vlax-invoke-method ta 'getcelltype 2 0)"
  "(vlax-invoke-method ta 'setblocktablerecordid 2 0 tb-id :vlax-true)"
  "(vlax-invoke-method ta 'deletecellcontent 2 0)"
  "(vlax-invoke-method ta 'getcelltype 2 0)"))
(tb-cell "deleted" te 6)
(tb-section "attributes") (tb-new 900.0)
(setq tb-aid nil) (vlax-for x (vla-item (vla-get-blocks tb-doc) "TBA") (if (= "AcDbAttributeDefinition" (vla-get-objectname x)) (setq tb-aid (vla-get-objectid x))))
(setq tb-bid (vla-get-objectid (vla-item (vla-get-blocks tb-doc) "TBA")))
(tb-all '("(vlax-invoke-method ta 'setblocktablerecordid 2 0 tb-bid :vlax-true)"
  "(vlax-invoke-method ta 'getblockscale 2 0)"
  "(vlax-invoke-method ta 'getblockattributevalue 2 0 tb-aid)"
  "(vlax-invoke-method ta 'setblockattributevalue 2 0 tb-aid \"longer\")"
  "(vlax-invoke-method ta 'getblockattributevalue 2 0 tb-aid)"
  "(vlax-invoke-method ta 'getblockscale 2 0)"))
(tb-cell "attribute" te 6) (tb-block "attribute" te)
(tb-all '("(vlax-invoke-method ta 'setblocktablerecordid 2 0 tb-id :vlax-true)"
  "(vlax-invoke-method ta 'getblockattributevalue 2 0 tb-aid)"))
(tb-cell "other block" te 6)
