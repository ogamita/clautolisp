;;;; probe-table-entities-2.lsp -- tables: values, colours, borders, alignments, rows without a title, upward tables,
;;;; sizes, copies, ENTMOD, EXPLODE and table styles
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
;; a table: its head, then each cell without the groups that say nothing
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
(tb-section "values") (tb-new 100.0)
(tb-all '("(vla-getcellvalue ta 0 0)" "(vla-getcellvalue ta 3 0)" "(vla-setcellvalue ta 3 0 (vlax-make-variant 12.5))" "(vla-getcellvalue ta 3 0)" "(vla-gettext ta 3 0)" "(vla-setcellvalue ta 3 1 (vlax-make-variant 7 vlax-vblong))" "(vla-gettext ta 3 1)"
  "(vla-setcellvalue ta 3 2 (vlax-make-variant \"xy\"))" "(vla-gettext ta 3 2)" "(vla-gettextstring ta 2 1 0)" "(vla-settextstring ta 2 1 0 \"new\")" "(vla-gettext ta 2 1)" "(vla-settext ta 2 1 \"{\\\\C1;red}\\\\Pline\")" "(vla-gettext ta 2 1)" "(vla-getrowheight ta 2)"
  "(vla-settext ta 2 2 5)" "(vla-gettext ta 2 2)" "(vla-settext ta 2 2 \"\")" "(vla-gettext ta 2 2)" "(vla-getcellextents ta 2 1 :vlax-true)" "(vla-getcellextents ta 0 0 :vlax-false)" "(vla-getattachmentpoint ta 2 1)" "(vla-gettextrotation ta 2 1)" "(vla-settextrotation ta 2 1 acdegrees090)"
  "(vla-gettextrotation ta 2 1)" "(vla-getrowheight ta 2)" "(vla-gethasformula ta 2 1 0)" "(vla-hittest ta (vlax-3d-point 115.0 45.0 0.0) (vlax-3d-point 0 0 1) 'r 'c)" "(list r c)" "(vla-clearsubselection ta)" "(vla-iscontenteditable ta 2 1)" "(vla-isempty ta 2 2)" "(vla-isempty ta 2 1)"))
(tb-show "values" te) (tb-block "values" te)
(tb-section "looks") (tb-new 300.0)
(setq tb-col (vl-catch-all-apply 'vla-getinterfaceobject (list (vlax-get-acad-object) (strcat (if (= "AutoCAD" (getvar "PRODUCT")) "AutoCAD.AcCmColor." "BricscadDb.AcadAcCmColor") (if (= "AutoCAD" (getvar "PRODUCT")) (substr (getvar "ACADVER") 1 2) "")))))
(if (vl-catch-all-error-p tb-col) (setq tb-col (vl-catch-all-apply 'vla-get-truecolor (list (vlax-ename->vla-object (entmakex '((0 . "POINT") (10 0.0 0.0 0.0))))))))
(dr-out (strcat "colour " (tb-plain tb-col)))
(tb-all '("(vla-put-colorindex tb-col 1)" "(vla-setcellcontentcolor ta 1 0 tb-col)" "(vla-get-colorindex (vla-getcellcontentcolor ta 1 0))" "(vla-get-colorindex (vla-getcellcontentcolor ta 1 1))" "(vla-setcellbackgroundcolor ta 1 1 tb-col)" "(vla-get-colorindex (vla-getcellbackgroundcolor ta 1 1))"
  "(vla-getcellbackgroundcolornone ta 1 1)" "(vla-setcellbackgroundcolornone ta 1 1 :vlax-true)" "(vla-setcellbackgroundcolor ta 2 0 tb-col)" "(vla-setcellgridcolor ta 2 1 acbottommask tb-col)" "(vla-get-colorindex (vla-getcellgridcolor ta 2 1 acbottommask))" "(vla-setcellgridlineweight ta 2 1 actopmask aclnwt050)"
  "(vla-getcellgridlineweight ta 2 1 actopmask)" "(vla-setcellgridvisibility ta 2 2 acrightmask :vlax-false)" "(vla-getcellgridvisibility ta 2 2 acrightmask)" "(vla-setcelltextstyle ta 2 0 \"Standard\")" "(vla-setcelltextstyle ta 2 0 \"NOSUCH\")" "(vla-setcellalignment ta 2 0 99)" "(vla-setcelltextheight ta 2 0 0.0)"
  "(vla-setgridcolor ta achorzinside acdatarow tb-col)" "(vla-setgridvisibility ta acvertinside acdatarow :vlax-false)" "(vla-setbackgroundcolor ta actitlerow tb-col)" "(vla-setcontentcolor ta acheaderrow tb-col)" "(vla-settextstyle ta acdatarow \"Standard\")"))
(tb-show "looks" te) (tb-block "looks" te)
(tb-section "alignments") (tb-new 500.0)
(setq k 0) (repeat 9 (setq k (1+ k)) (vlax-invoke ta 'SetText (+ 1 (/ (1- k) 3)) (rem (1- k) 3) (itoa k)) (vlax-invoke ta 'SetCellAlignment (+ 1 (/ (1- k) 3)) (rem (1- k) 3) k)) (vlax-invoke ta 'SetRowHeight 2 20.0)
(tb-show "alignments" te) (tb-block "alignments" te)
(tb-section "title") (tb-new 700.0)
(tb-all '("(vla-put-titlesuppressed ta :vlax-true)" "(vla-get-rows ta)" "(vla-gettext ta 0 0)" "(vla-getrowtype ta 0)" "(vla-getrowtype ta 1)" "(vla-ismergedcell ta 0 0 'a 'b 'c 'd)" "(vla-getcelltextheight ta 0 0)" "(vla-getrowheight ta 0)" "(vla-unmergecells ta 0 0 0 2)" "(vla-put-headersuppressed ta :vlax-true)" "(vla-getrowtype ta 0)"
  "(vla-getcellalignment ta 0 0)" "(vla-put-titlesuppressed ta :vlax-false)" "(vla-getrowtype ta 0)" "(vla-getrowtype ta 1)" "(vla-deleterows ta 0 1)" "(vla-get-rows ta)" "(vla-gettext ta 0 0)" "(vla-getrowtype ta 0)" "(vla-get-titlesuppressed ta)" "(vla-insertrows ta 0 12.0 1)" "(vla-getrowheight ta 0)" "(vla-getrowtype ta 0)" "(vla-getrowtype ta 1)"
  "(vla-insertrowsandinherit ta 2 1 1)" "(vla-get-rows ta)" "(vla-insertcolumnsandinherit ta 1 0 1)" "(vla-get-columns ta)" "(vla-getcolumnwidth ta 1)" "(vla-insertrows ta 99 5.0 1)" "(vla-deleterows ta 99 1)" "(vla-deletecolumns ta 0 9)" "(vla-get-columns ta)"))
(tb-show "title" te)
(tb-section "upward") (tb-new 900.0)
(tb-all '("(vla-put-flowdirection ta actablebottomtotop)" "(vla-get-insertionpoint ta)" "(vla-getcellextents ta 0 0 :vlax-true)" "(vla-getcellextents ta 3 0 :vlax-true)")) (tb-show "upward" te) (tb-block "upward" te)
(tb-section "sizes") (tb-new 1100.0)
(tb-all '("(vla-setrowheight ta 2 20.0)" "(vla-settext ta 2 0 \"a a a a a a a a a a a a a a\")" "(vla-getrowheight ta 2)" "(vla-settext ta 2 0 \"\")" "(vla-getrowheight ta 2)" "(vla-setcolumnwidth ta 0 1.0)" "(vla-getcolumnwidth ta 0)" "(vla-setcolumnwidth ta 9 1.0)" "(vla-put-columnwidth ta 25.0)" "(vla-get-width ta)" "(vla-put-rowheight ta 14.0)" "(vla-get-height ta)"
  "(vla-put-width ta 5.0)" "(vla-get-width ta)" "(vla-put-height ta 5.0)" "(vla-get-height ta)" "(vla-put-rows ta 6)" "(vla-get-rows ta)" "(vla-put-columns ta 4)" "(vla-get-columns ta)" "(vla-put-stylename ta \"NOSUCH\")" "(vla-put-direction ta (vlax-3d-point 0.0 2.0 0.0))" "(vla-get-direction ta)" "(vla-scaleentity ta (vlax-3d-point 1100.0 50.0 0.0) 2.0)" "(vla-get-height ta)"
  "(vla-getcelltextheight ta 1 0)" "(vla-get-horzcellmargin ta)"))
(tb-show "sizes" te)
(tb-section "other ways") (tb-new 1300.0)
(tb-all '("(setq tc (vla-copy ta))" "(cdr (assoc 2 (entget (vlax-vla-object->ename tc))))" "(vla-settext tc 0 0 \"copy\")" "(vla-gettext ta 0 0)" "(setq m (entmod (subst '(1 . \"Changed\") '(1 . \"Parts\") (subst '(302 . \"Changed\") '(302 . \"Parts\") (entget te)))))" "(vla-gettext ta 0 0)" "(entupd te)" "(vla-recomputetableblock ta :vlax-true)"
  "(type (entmakex (vl-remove-if '(lambda (g) (member (car g) '(-1 5 330))) (entget te))))" "(vla-gettext (vlax-ename->vla-object (entlast)) 1 0)" "(cdr (assoc 2 (entget (entlast))))" "(length (vlax-invoke ta 'Explode))" "(cdr (assoc 0 (entget (entlast))))" "(vla-delete tc)" "(vla-get-name (vla-item (vla-get-blocks tb-doc) (cdr (assoc 2 (entget te)))))"
  "(progn (command \"_.EXPLODE\" te \"\") (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command)) (cdr (assoc 0 (entget (entlast)))))" "(entget te)" "(sslength (ssget \"_X\" '((0 . \"ACAD_TABLE\"))))"))
(tb-section "style")
(setq ts (vl-catch-all-apply 'vla-item (list (vla-item (vla-get-dictionaries tb-doc) "ACAD_TABLESTYLE") "Standard")))
(tb-all '("ts" "(vla-get-name ts)" "(vla-get-description ts)" "(vla-get-flowdirection ts)" "(vla-get-horzcellmargin ts)" "(vla-get-vertcellmargin ts)" "(vla-get-titlesuppressed ts)" "(vla-get-headersuppressed ts)" "(vla-gettextheight ts acdatarow)" "(vla-gettextheight ts actitlerow)" "(vla-gettextstyle ts acdatarow)" "(vla-getalignment ts actitlerow)" "(vla-getbackgroundcolornone ts actitlerow)"
  "(setq tn (vla-addobject (vla-item (vla-get-dictionaries tb-doc) \"ACAD_TABLESTYLE\") \"MINE\" \"AcDbTableStyle\"))" "(vla-settextheight tn acdatarow 2.0)" "(vla-settextheight tn (+ actitlerow acheaderrow) 3.0)" "(vla-gettextheight tn acdatarow)" "(vla-gettextheight tn acheaderrow)" "(vla-setalignment tn acdatarow acmiddleleft)" "(vla-put-horzcellmargin tn 0.5)" "(vla-put-vertcellmargin tn 0.5)" "(vla-put-titlesuppressed tn :vlax-true)"
  "(tb-new 1500.0)" "(vla-put-stylename ta \"MINE\")" "(vla-get-stylename ta)" "(vla-getcelltextheight ta 2 0)" "(vla-getcellalignment ta 2 0)" "(vla-get-titlesuppressed ta)" "(vla-getrowheight ta 2)" "(vla-setrowheight ta 2 1.0)" "(vla-getrowheight ta 2)" "(vla-getrowheight ta 0)"))
(tb-show "style" te)
(dr-out "end")
