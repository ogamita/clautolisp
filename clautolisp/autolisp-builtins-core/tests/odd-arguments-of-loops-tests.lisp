(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; Arguments out of range or of another type given to the methods of hatches, faces, groups, selection sets, solids, multileaders,
;;;; to SetXData and others: a part of the answers of AutoCAD 2022 and BricsCAD V25, 2027-01-01: probe-odd-method-arguments-7.lsp, -8 and -9

(test odd-arguments-of-loops-faces-groups-and-solids
  (let ((program "(defun oq-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(defun oq-p (oqp-x / oqp-s) (cond ((null oqp-x) \"nil\") ((= 'REAL (type oqp-x)) (rtos oqp-x 2 4))
  ((= 'VARIANT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-variant-value (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<variant>\" (strcat \"v\" (oq-p oqp-s))))
  ((= 'SAFEARRAY (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-safearray->list (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<empty>\" (oq-p oqp-s)))
  ((= 'VLA-OBJECT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vla-get-objectname (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<object>\" (strcat \"<\" oqp-s \">\")))
  ((= 'ENAME (type oqp-x)) \"<ename>\")
  ((= 'LIST (type oqp-x)) (setq oqp-s \"(\") (while (and oqp-x (listp oqp-x)) (setq oqp-s (strcat oqp-s (oq-p (car oqp-x)) \" \") oqp-x (cdr oqp-x)))
    (if oqp-x (strcat oqp-s \". \" (oq-p oqp-x) \")\") (strcat oqp-s \")\")))
  (T (vl-prin1-to-string oqp-x))))
(defun oq-try (oqt-form / oqt-r) (setq oqt-r (vl-catch-all-apply 'eval (list oqt-form))) (if (vl-catch-all-error-p oqt-r) \"E\" (oq-p oqt-r)))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq oq-doc (vla-get-activedocument (vlax-get-acad-object)) oq-ms (vla-get-modelspace oq-doc) oq-n 0)
(defun oq-pt (oqa-x oqa-y oqa-z) (vlax-3d-point (list oqa-x oqa-y oqa-z)))
(defun oq-da (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-oa (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbobject (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-sq (oqa-x oqa-d / oqa-p) (setq oqa-p (vla-addlightweightpolyline oq-ms (oq-da (list oqa-x oqa-x (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d) (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d))))) (vla-put-closed oqa-p :vlax-true) oqa-p)
(setq oq-index (list -1 0 1 2 99 0.4 0.6 1.4 \"0\" \"1\" \"a\" \"\" nil T :vlax-true)
      oq-sgn (list -1 0 1 2 3 4 5 1.4 \"1\" \"a\" nil :vlax-true)
      oq-bool (list :vlax-true :vlax-false 1 0 -1 5 2.5 0.4 \"true\" \"a\" nil T)
      oq-point (list (oq-pt 7.0 8.0 9.0) (oq-pt 0.0 0.0 0.0) (oq-da '(1.0 2.0)) (oq-da '(1.0 2.0 3.0 4.0)) 5.0 \"a\" '(7.0 8.0 9.0) nil)
      oq-num (list 5 0 -1 -1.5 0.0 2.5 \"3\" \"a\" nil :vlax-true))
(defun oq-run (oqr-make oqr-method oqr-args oqr-place oqr-values oqr-look / oqr-v oqr-a oqr-r oqr-i)
  (foreach oqr-v oqr-values
    (setq oq-made nil oqr-r (vl-catch-all-apply 'eval (list oqr-make)))
    (if (vl-catch-all-error-p oqr-r) (oq-out (strcat \"not made: \" oqr-method))
      (progn
        (setq oqr-i -1 oqr-a (mapcar '(lambda (oqr-x) (setq oqr-i (1+ oqr-i)) (if (= oqr-i oqr-place) oqr-v (eval oqr-x))) oqr-args)
              oqr-r (vl-catch-all-apply 'vlax-invoke-method (cons oq-o (cons oqr-method oqr-a))))
        (oq-out (strcat (itoa (setq oq-n (1+ oq-n))) \" \" oqr-method \" \" (itoa oqr-place) \" \" (oq-p oqr-v) \" -> \" (if (vl-catch-all-error-p oqr-r) \"E\" (oq-p oqr-r)) \" : \" (oq-try oqr-look)))))
    (foreach oqr-x (append oq-made (if (= \"AddRegion\" oqr-method) nil (list oq-o))) (vl-catch-all-apply 'vla-delete (list oqr-x)))))
(setq oq-hatch '(progn (setq oq-l1 (oq-sq 0.0 10.0) oq-l2 (oq-sq 2.0 4.0) oq-l3 (oq-sq 7.0 2.0) oq-o (vla-addhatch oq-ms 1 \"ANSI31\" :vlax-false 0) oq-made (list oq-l1 oq-l2 oq-l3)) (vla-appendouterloop oq-o (oq-oa (list oq-l1))) (vla-appendinnerloop oq-o (oq-oa (list oq-l2))) (vla-evaluate oq-o))
      oq-seen '(list (vla-get-numberofloops oq-o) (rtos (vla-get-area oq-o) 2 3)))
(if (= \"BricsCAD\" (getvar \"PRODUCT\")) (oq-run oq-hatch \"GetLoopAt\" (quote (0 (quote oq-x))) 0 oq-index (quote (progn oq-x))) (setq oq-n 15))
(oq-run oq-hatch \"InsertLoopAt\" '(1 1 (oq-oa (list oq-l3))) 0 oq-index oq-seen)
(oq-run oq-hatch \"AppendInnerLoop\" '(nil) 0 (list nil 5 \"a\" (oq-da '(1.0 2.0))) oq-seen)
(oq-run oq-hatch \"AppendOuterLoop\" '(nil) 0 (list nil 5 \"a\" (oq-da '(1.0 2.0))) oq-seen)
(setq oq-face '(setq oq-o (vla-add3dface oq-ms (oq-pt 0.0 0.0 0.0) (oq-pt 4.0 0.0 0.0) (oq-pt 4.0 3.0 0.0) (oq-pt 0.0 3.0 0.0)))
      oq-seen '(cdr (assoc 70 (entget (vlax-vla-object->ename oq-o)))))
(oq-run oq-face \"SetInvisibleEdge\" '(1 :vlax-true) 0 (append oq-index (list 3 4)) oq-seen)
(oq-run oq-face \"SetInvisibleEdge\" '(1 :vlax-true) 1 oq-bool oq-seen)
(oq-run oq-face \"GetInvisibleEdge\" '(1) 0 (append oq-index (list 3 4)) oq-seen)
(setq oq-group '(setq oq-l1 (vla-addline oq-ms (oq-pt 0.0 0.0 0.0) (oq-pt 1.0 0.0 0.0)) oq-l2 (vla-addline oq-ms (oq-pt 0.0 1.0 0.0) (oq-pt 1.0 1.0 0.0)) oq-made (list oq-l1 oq-l2) oq-o (vla-add (vla-get-groups oq-doc) \"OQ-G\"))
      oq-seen '(vla-get-count oq-o))
(oq-run oq-group \"AppendItems\" '(nil) 0 (list nil 5 \"a\" (oq-da '(1.0 2.0))) oq-seen)
(oq-run (append oq-group '(oq-x (vla-appenditems oq-o (oq-oa (list oq-l1 oq-l2))))) \"RemoveItems\" '(nil) 0 (list nil 5 \"a\" (oq-da '(1.0 2.0))) oq-seen)
(oq-run (append oq-group '(oq-x (vla-appenditems oq-o (oq-oa (list oq-l1 oq-l2))))) \"Item\" '(0) 0 oq-index oq-seen)
(oq-run oq-group \"Highlight\" '(:vlax-false) 0 oq-bool oq-seen)
(setq oq-set '(progn (vl-catch-all-apply '(lambda () (vla-delete (vla-item (vla-get-selectionsets oq-doc) \"OQ-S\")))) (setq oq-l1 (vla-addline oq-ms (oq-pt 0.0 0.0 0.0) (oq-pt 1.0 0.0 0.0)) oq-l2 (vla-addline oq-ms (oq-pt 0.0 1.0 0.0) (oq-pt 1.0 1.0 0.0)) oq-made (list oq-l1 oq-l2) oq-o (vla-add (vla-get-selectionsets oq-doc) \"OQ-S\")) (vla-additems oq-o (oq-oa (list oq-l1 oq-l2))))
      oq-seen '(vla-get-count oq-o))
(oq-run oq-set \"Item\" '(0) 0 oq-index oq-seen)
(oq-run oq-set \"Highlight\" '(:vlax-false) 0 oq-bool oq-seen)
(oq-run oq-set \"AddItems\" '(nil) 0 (list nil 5 \"a\" (oq-da '(1.0 2.0))) oq-seen)
(oq-run oq-set \"RemoveItems\" '(nil) 0 (list nil 5 \"a\" (oq-da '(1.0 2.0))) oq-seen)
(oq-run oq-set \"Select\" '(5) 0 (list 5 5.4 \"5\" \"a\" nil -1 99) oq-seen)
(setq oq-box '(setq oq-o (vla-addbox oq-ms (oq-pt 5.0 5.0 5.0) 10.0 10.0 10.0) oq-l1 (vla-addbox oq-ms (oq-pt 10.0 5.0 5.0) 10.0 10.0 10.0) oq-made (list oq-l1))
      oq-seen '(rtos (vla-get-volume oq-o) 2 3))
(oq-run oq-box \"Boolean\" '(0 oq-l1) 0 oq-sgn oq-seen)
(oq-run oq-box \"Boolean\" '(0 oq-l1) 1 (list nil 5 \"a\") oq-seen)
(oq-run oq-box \"CheckInterference\" '(oq-l1 :vlax-true 'oq-x) 1 oq-bool oq-seen)
(setq oq-slab '(setq oq-o (vla-addbox oq-ms (oq-pt 5.0 5.0 5.0) 10.0 10.0 10.0)))
(oq-run oq-slab \"SliceSolid\" '((oq-pt 3.0 0.0 0.0) (oq-pt 3.0 1.0 0.0) (oq-pt 3.0 0.0 1.0) :vlax-false) 3 oq-bool oq-seen)
(oq-run oq-slab \"SliceSolid\" '((oq-pt 3.0 0.0 0.0) (oq-pt 3.0 1.0 0.0) (oq-pt 3.0 0.0 1.0) :vlax-false) 2 (append oq-point (list (oq-pt 3.0 2.0 0.0) (oq-pt 3.0 0.0 0.0))) oq-seen)
(oq-run oq-slab \"SectionSolid\" '((oq-pt 3.0 0.0 0.0) (oq-pt 3.0 1.0 0.0) (oq-pt 3.0 0.0 1.0)) 2 (append oq-point (list (oq-pt 3.0 2.0 0.0) (oq-pt 3.0 0.0 0.0))) oq-seen)
(setq oq-region '(setq oq-l1 (oq-sq 0.0 10.0) oq-l2 (oq-sq 5.0 10.0) oq-x (vlax-safearray->list (vlax-variant-value (vla-addregion oq-ms (oq-oa (list oq-l1 oq-l2))))) oq-o (car oq-x) oq-made (list oq-l1 oq-l2 (cadr oq-x)))
      oq-seen '(rtos (vla-get-area oq-o) 2 3))
(oq-run oq-region \"Boolean\" '(0 (cadr oq-x)) 0 oq-sgn oq-seen)
(if (= \"BricsCAD\" (getvar \"PRODUCT\"))
 (oq-run '(setq oq-o oq-ms) \"AddRegion\" '(nil) 0 (list nil 5 \"a\" (oq-da '(1.0 2.0))) nil)
 (setq oq-n (+ 4 oq-n)))
(setq oq-seen '(list (vla-get-numberofloops oq-o) (rtos (vla-get-area oq-o) 2 3)))
(oq-run oq-hatch \"InsertLoopAt\" '(1 1 (oq-oa (list oq-l3))) 1 (list 0 1 0.4 0.6 1.4 \"0\" \"1\" \"a\" nil T :vlax-true -1 16 17) oq-seen)"))
    (%more-group-values-give :autocad-2022 program "\"17 InsertLoopAt 0 0 -> nil : (3 \\\"80.000\\\" )\" \"19 InsertLoopAt 0 2 -> nil : (3 \\\"80.000\\\" )\"
\"21 InsertLoopAt 0 0.4000 -> nil : (3 \\\"80.000\\\" )\" \"23 InsertLoopAt 0 1.4000 -> nil : (3 \\\"80.000\\\" )\"
\"25 InsertLoopAt 0 \\\"1\\\" -> nil : (3 \\\"80.000\\\" )\" \"27 InsertLoopAt 0 \\\"\\\" -> E : (2 \\\"84.000\\\" )\"
\"29 InsertLoopAt 0 T -> nil : (2 \\\"84.000\\\" )\" \"31 AppendInnerLoop 0 nil -> E : (2 \\\"84.000\\\" )\"
\"33 AppendInnerLoop 0 \\\"a\\\" -> E : (2 \\\"84.000\\\" )\" \"35 AppendOuterLoop 0 nil -> E : (2 \\\"84.000\\\" )\"
\"37 AppendOuterLoop 0 \\\"a\\\" -> E : (2 \\\"84.000\\\" )\" \"39 SetInvisibleEdge 0 -1 -> E : 0\"
\"41 SetInvisibleEdge 0 1 -> nil : 0\" \"43 SetInvisibleEdge 0 99 -> E : 0\" \"45 SetInvisibleEdge 0 0.6000 -> nil : 0\"
\"47 SetInvisibleEdge 0 \\\"0\\\" -> nil : 0\" \"49 SetInvisibleEdge 0 \\\"a\\\" -> E : 0\"
\"51 SetInvisibleEdge 0 nil -> E : 0\" \"53 SetInvisibleEdge 0 :vlax-true -> E : 0\" \"55 SetInvisibleEdge 0 4 -> E : 0\"
\"57 SetInvisibleEdge 1 :vlax-false -> nil : 2\" \"59 SetInvisibleEdge 1 0 -> nil : 2\" \"61 SetInvisibleEdge 1 5 -> nil : 0\"
\"63 SetInvisibleEdge 1 0.4000 -> nil : 0\" \"65 SetInvisibleEdge 1 \\\"a\\\" -> E : 0\"
\"67 SetInvisibleEdge 1 T -> nil : 0\" \"69 GetInvisibleEdge 0 0 -> :vlax-true : 0\"
\"71 GetInvisibleEdge 0 2 -> :vlax-true : 0\" \"73 GetInvisibleEdge 0 0.4000 -> :vlax-true : 0\"
\"75 GetInvisibleEdge 0 1.4000 -> :vlax-true : 0\" \"77 GetInvisibleEdge 0 \\\"1\\\" -> :vlax-true : 0\"
\"79 GetInvisibleEdge 0 \\\"\\\" -> E : 0\" \"81 GetInvisibleEdge 0 T -> E : 0\" \"83 GetInvisibleEdge 0 3 -> :vlax-true : 0\"
\"85 AppendItems 0 nil -> E : 0\" \"87 AppendItems 0 \\\"a\\\" -> E : 0\" \"89 RemoveItems 0 nil -> E : 2\"
\"91 RemoveItems 0 \\\"a\\\" -> E : 2\" \"93 Item 0 -1 -> E : 2\" \"95 Item 0 1 -> <AcDbLine> : 2\" \"97 Item 0 99 -> E : 2\"
\"99 Item 0 0.6000 -> <AcDbLine> : 2\" \"101 Item 0 \\\"0\\\" -> <AcDbLine> : 2\" \"103 Item 0 \\\"a\\\" -> E : 2\"
\"105 Item 0 nil -> E : 2\" \"107 Item 0 :vlax-true -> E : 2\" \"109 Highlight 0 :vlax-false -> nil : 0\"
\"111 Highlight 0 0 -> nil : 0\" \"113 Highlight 0 5 -> nil : 0\" \"115 Highlight 0 0.4000 -> nil : 0\"
\"117 Highlight 0 \\\"a\\\" -> E : 0\" \"119 Highlight 0 T -> nil : 0\" \"121 Item 0 0 -> <AcDbLine> : 2\"
\"123 Item 0 2 -> E : 2\" \"125 Item 0 0.4000 -> <AcDbLine> : 2\" \"127 Item 0 1.4000 -> <AcDbLine> : 2\"
\"129 Item 0 \\\"1\\\" -> <AcDbLine> : 2\" \"131 Item 0 \\\"\\\" -> E : 2\" \"133 Item 0 T -> E : 2\"
\"135 Highlight 0 :vlax-true -> nil : 2\" \"137 Highlight 0 1 -> nil : 2\" \"139 Highlight 0 -1 -> nil : 2\"
\"141 Highlight 0 2.5000 -> nil : 2\" \"143 Highlight 0 \\\"true\\\" -> nil : 2\" \"145 Highlight 0 nil -> E : 2\"
\"147 AddItems 0 nil -> E : 2\" \"149 AddItems 0 \\\"a\\\" -> E : 2\" \"151 RemoveItems 0 nil -> E : 2\"
\"153 RemoveItems 0 \\\"a\\\" -> E : 2\" \"155 Select 0 5 -> nil : 2\" \"157 Select 0 \\\"5\\\" -> nil : 2\"
\"159 Select 0 nil -> E : 2\" \"161 Select 0 99 -> E : 2\" \"163 Boolean 0 0 -> nil : \\\"1500.000\\\"\"
\"165 Boolean 0 2 -> nil : \\\"500.000\\\"\" \"167 Boolean 0 4 -> E : \\\"1000.000\\\"\"
\"169 Boolean 0 1.4000 -> nil : \\\"500.000\\\"\" \"171 Boolean 0 \\\"a\\\" -> E : \\\"1000.000\\\"\"
\"173 Boolean 0 :vlax-true -> E : \\\"1000.000\\\"\" \"175 Boolean 1 5 -> E : \\\"1000.000\\\"\"
\"177 CheckInterference 1 :vlax-true -> <AcDb3dSolid> : \\\"1000.000\\\"\"
\"179 CheckInterference 1 1 -> <AcDb3dSolid> : \\\"1000.000\\\"\"
\"181 CheckInterference 1 -1 -> <AcDb3dSolid> : \\\"1000.000\\\"\"
\"183 CheckInterference 1 2.5000 -> <AcDb3dSolid> : \\\"1000.000\\\"\"
\"185 CheckInterference 1 \\\"true\\\" -> <AcDb3dSolid> : \\\"1000.000\\\"\"
\"187 CheckInterference 1 nil -> E : \\\"1000.000\\\"\" \"189 SliceSolid 3 :vlax-true -> <AcDb3dSolid> : \\\"300.000\\\"\"
\"191 SliceSolid 3 1 -> <AcDb3dSolid> : \\\"300.000\\\"\" \"193 SliceSolid 3 -1 -> <AcDb3dSolid> : \\\"300.000\\\"\"
\"195 SliceSolid 3 2.5000 -> <AcDb3dSolid> : \\\"300.000\\\"\"
\"197 SliceSolid 3 \\\"true\\\" -> <AcDb3dSolid> : \\\"300.000\\\"\" \"199 SliceSolid 3 nil -> E : \\\"1000.000\\\"\"
\"201 SliceSolid 2 v(7.0000 8.0000 9.0000 ) -> nil : \\\"522.222\\\"\"
\"203 SliceSolid 2 (1.0000 2.0000 ) -> E : \\\"1000.000\\\"\" \"205 SliceSolid 2 5.0000 -> E : \\\"1000.000\\\"\"
\"207 SliceSolid 2 (7.0000 8.0000 9.0000 ) -> E : \\\"1000.000\\\"\"
\"209 SliceSolid 2 v(3.0000 2.0000 0.0000 ) -> nil : \\\"1000.000\\\"\"
\"211 SectionSolid 2 v(7.0000 8.0000 9.0000 ) -> <AcDbRegion> : \\\"1000.000\\\"\"
\"213 SectionSolid 2 (1.0000 2.0000 ) -> E : \\\"1000.000\\\"\" \"215 SectionSolid 2 5.0000 -> E : \\\"1000.000\\\"\"
\"217 SectionSolid 2 (7.0000 8.0000 9.0000 ) -> E : \\\"1000.000\\\"\"
\"219 SectionSolid 2 v(3.0000 2.0000 0.0000 ) -> E : \\\"1000.000\\\"\" \"221 Boolean 0 -1 -> E : \\\"100.000\\\"\"
\"223 Boolean 0 1 -> nil : \\\"25.000\\\"\" \"225 Boolean 0 3 -> E : \\\"100.000\\\"\"
\"227 Boolean 0 5 -> E : \\\"100.000\\\"\" \"229 Boolean 0 \\\"1\\\" -> nil : \\\"25.000\\\"\"
\"231 Boolean 0 nil -> E : \\\"100.000\\\"\" \"237 InsertLoopAt 1 0 -> nil : (3 \\\"80.000\\\" )\"
\"239 InsertLoopAt 1 0.4000 -> nil : (3 \\\"80.000\\\" )\" \"241 InsertLoopAt 1 1.4000 -> nil : (3 \\\"80.000\\\" )\"
\"243 InsertLoopAt 1 \\\"1\\\" -> nil : (3 \\\"80.000\\\" )\" \"245 InsertLoopAt 1 nil -> E : (2 \\\"84.000\\\" )\"
\"247 InsertLoopAt 1 :vlax-true -> E : (2 \\\"84.000\\\" )\"")
    (%more-group-values-give :bricscad-v25 program "\"2 GetLoopAt 0 0 -> nil : nil\" \"4 GetLoopAt 0 2 -> E : nil\" \"6 GetLoopAt 0 0.4000 -> nil : nil\"
\"8 GetLoopAt 0 1.4000 -> nil : nil\" \"10 GetLoopAt 0 \\\"1\\\" -> nil : nil\" \"12 GetLoopAt 0 \\\"\\\" -> E : nil\"
\"14 GetLoopAt 0 T -> nil : nil\" \"16 InsertLoopAt 0 -1 -> E : (2 \\\"84.000\\\" )\"
\"18 InsertLoopAt 0 1 -> nil : (3 \\\"80.000\\\" )\" \"20 InsertLoopAt 0 99 -> E : (2 \\\"84.000\\\" )\"
\"22 InsertLoopAt 0 0.6000 -> nil : (3 \\\"80.000\\\" )\" \"24 InsertLoopAt 0 \\\"0\\\" -> nil : (3 \\\"80.000\\\" )\"
\"26 InsertLoopAt 0 \\\"a\\\" -> E : (2 \\\"84.000\\\" )\" \"28 InsertLoopAt 0 nil -> E : (2 \\\"84.000\\\" )\"
\"30 InsertLoopAt 0 :VLAX-TRUE -> E : (2 \\\"84.000\\\" )\" \"32 AppendInnerLoop 0 5 -> E : (2 \\\"84.000\\\" )\"
\"34 AppendInnerLoop 0 (1.0000 2.0000 ) -> E : (2 \\\"84.000\\\" )\" \"36 AppendOuterLoop 0 5 -> E : (2 \\\"84.000\\\" )\"
\"38 AppendOuterLoop 0 (1.0000 2.0000 ) -> E : (2 \\\"84.000\\\" )\" \"40 SetInvisibleEdge 0 0 -> nil : 1\"
\"42 SetInvisibleEdge 0 2 -> nil : 4\" \"44 SetInvisibleEdge 0 0.4000 -> nil : 1\" \"46 SetInvisibleEdge 0 1.4000 -> nil : 2\"
\"48 SetInvisibleEdge 0 \\\"1\\\" -> nil : 2\" \"50 SetInvisibleEdge 0 \\\"\\\" -> E : 0\"
\"52 SetInvisibleEdge 0 T -> E : 0\" \"54 SetInvisibleEdge 0 3 -> nil : 8\" \"56 SetInvisibleEdge 1 :VLAX-TRUE -> nil : 2\"
\"58 SetInvisibleEdge 1 1 -> nil : 2\" \"60 SetInvisibleEdge 1 -1 -> nil : 2\" \"62 SetInvisibleEdge 1 2.5000 -> nil : 2\"
\"64 SetInvisibleEdge 1 \\\"true\\\" -> nil : 2\" \"66 SetInvisibleEdge 1 nil -> E : 0\" \"68 GetInvisibleEdge 0 -1 -> E : 0\"
\"70 GetInvisibleEdge 0 1 -> :VLAX-FALSE : 0\" \"72 GetInvisibleEdge 0 99 -> E : 0\"
\"74 GetInvisibleEdge 0 0.6000 -> :VLAX-FALSE : 0\" \"76 GetInvisibleEdge 0 \\\"0\\\" -> :VLAX-FALSE : 0\"
\"78 GetInvisibleEdge 0 \\\"a\\\" -> E : 0\" \"80 GetInvisibleEdge 0 nil -> E : 0\"
\"82 GetInvisibleEdge 0 :VLAX-TRUE -> E : 0\" \"84 GetInvisibleEdge 0 4 -> E : 0\" \"86 AppendItems 0 5 -> E : 0\"
\"88 AppendItems 0 (1.0000 2.0000 ) -> nil : 0\" \"90 RemoveItems 0 5 -> E : 2\"
\"92 RemoveItems 0 (1.0000 2.0000 ) -> nil : 2\" \"95 Item 0 1 -> <AcDbLine> : 2\" \"97 Item 0 99 -> E : 2\"
\"99 Item 0 0.6000 -> <AcDbLine> : 2\" \"101 Item 0 \\\"0\\\" -> <AcDbLine> : 2\" \"103 Item 0 \\\"a\\\" -> E : 2\"
\"105 Item 0 nil -> E : 2\" \"107 Item 0 :VLAX-TRUE -> E : 2\" \"109 Highlight 0 :VLAX-FALSE -> nil : 0\"
\"111 Highlight 0 0 -> nil : 0\" \"113 Highlight 0 5 -> nil : 0\" \"115 Highlight 0 0.4000 -> nil : 0\"
\"117 Highlight 0 \\\"a\\\" -> E : 0\" \"119 Highlight 0 T -> nil : 0\" \"121 Item 0 0 -> <AcDbLine> : 2\"
\"123 Item 0 2 -> E : 2\" \"125 Item 0 0.4000 -> <AcDbLine> : 2\" \"127 Item 0 1.4000 -> <AcDbLine> : 2\"
\"129 Item 0 \\\"1\\\" -> <AcDbLine> : 2\" \"131 Item 0 \\\"\\\" -> E : 2\" \"133 Item 0 T -> E : 2\"
\"135 Highlight 0 :VLAX-TRUE -> nil : 2\" \"137 Highlight 0 1 -> nil : 2\" \"139 Highlight 0 -1 -> nil : 2\"
\"141 Highlight 0 2.5000 -> nil : 2\" \"143 Highlight 0 \\\"true\\\" -> nil : 2\" \"145 Highlight 0 nil -> nil : 2\"
\"147 AddItems 0 nil -> E : 2\" \"149 AddItems 0 \\\"a\\\" -> E : 2\" \"151 RemoveItems 0 nil -> E : 2\"
\"153 RemoveItems 0 \\\"a\\\" -> E : 2\" \"155 Select 0 5 -> nil : 2\" \"157 Select 0 \\\"5\\\" -> nil : 2\"
\"159 Select 0 nil -> E : 2\" \"161 Select 0 99 -> E : 2\" \"163 Boolean 0 0 -> nil : \\\"1500.000\\\"\"
\"165 Boolean 0 2 -> nil : \\\"500.000\\\"\" \"167 Boolean 0 4 -> E : \\\"1000.000\\\"\"
\"169 Boolean 0 1.4000 -> nil : \\\"500.000\\\"\" \"171 Boolean 0 \\\"a\\\" -> E : \\\"1000.000\\\"\"
\"173 Boolean 0 :VLAX-TRUE -> E : \\\"1000.000\\\"\" \"175 Boolean 1 5 -> E : \\\"1000.000\\\"\"
\"177 CheckInterference 1 :VLAX-TRUE -> <AcDb3dSolid> : \\\"1000.000\\\"\"
\"179 CheckInterference 1 1 -> nil : \\\"1000.000\\\"\" \"181 CheckInterference 1 -1 -> nil : \\\"1000.000\\\"\"
\"183 CheckInterference 1 2.5000 -> nil : \\\"1000.000\\\"\"
\"185 CheckInterference 1 \\\"true\\\" -> nil : \\\"1000.000\\\"\" \"187 CheckInterference 1 nil -> nil : \\\"1000.000\\\"\"
\"189 SliceSolid 3 :VLAX-TRUE -> <AcDb3dSolid> : \\\"300.000\\\"\" \"191 SliceSolid 3 1 -> nil : \\\"300.000\\\"\"
\"193 SliceSolid 3 -1 -> nil : \\\"300.000\\\"\" \"195 SliceSolid 3 2.5000 -> nil : \\\"300.000\\\"\"
\"197 SliceSolid 3 \\\"true\\\" -> nil : \\\"300.000\\\"\" \"199 SliceSolid 3 nil -> nil : \\\"300.000\\\"\"
\"201 SliceSolid 2 v(7.0000 8.0000 9.0000 ) -> nil : \\\"522.222\\\"\"
\"203 SliceSolid 2 (1.0000 2.0000 ) -> nil : \\\"1000.000\\\"\" \"205 SliceSolid 2 5.0000 -> E : \\\"1000.000\\\"\"
\"207 SliceSolid 2 (7.0000 8.0000 9.0000 ) -> nil : \\\"522.222\\\"\"
\"209 SliceSolid 2 v(3.0000 2.0000 0.0000 ) -> nil : \\\"1000.000\\\"\"
\"211 SectionSolid 2 v(7.0000 8.0000 9.0000 ) -> <AcDbRegion> : \\\"1000.000\\\"\"
\"213 SectionSolid 2 (1.0000 2.0000 ) -> <AcDbRegion> : \\\"1000.000\\\"\"
\"215 SectionSolid 2 5.0000 -> E : \\\"1000.000\\\"\"
\"217 SectionSolid 2 (7.0000 8.0000 9.0000 ) -> <AcDbRegion> : \\\"1000.000\\\"\"
\"219 SectionSolid 2 v(3.0000 2.0000 0.0000 ) -> nil : \\\"1000.000\\\"\" \"221 Boolean 0 -1 -> E : \\\"100.000\\\"\"
\"223 Boolean 0 1 -> nil : \\\"25.000\\\"\" \"225 Boolean 0 3 -> E : \\\"100.000\\\"\"
\"227 Boolean 0 5 -> E : \\\"100.000\\\"\" \"229 Boolean 0 \\\"1\\\" -> nil : \\\"25.000\\\"\"
\"231 Boolean 0 nil -> E : \\\"100.000\\\"\" \"234 AddRegion 0 5 -> E : nil\" \"236 AddRegion 0 (1.0000 2.0000 ) -> E : nil\"
\"238 InsertLoopAt 1 1 -> nil : (3 \\\"80.000\\\" )\" \"240 InsertLoopAt 1 0.6000 -> nil : (3 \\\"80.000\\\" )\"
\"242 InsertLoopAt 1 \\\"0\\\" -> nil : (3 \\\"80.000\\\" )\" \"244 InsertLoopAt 1 \\\"a\\\" -> E : (2 \\\"84.000\\\" )\"
\"246 InsertLoopAt 1 T -> E : (2 \\\"84.000\\\" )\" \"249 InsertLoopAt 1 16 -> nil : (3 \\\"80.000\\\" )\"")))

(test odd-arguments-of-multileaders
  (let ((program "(defun oq-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(defun oq-p (oqp-x / oqp-s) (cond ((null oqp-x) \"nil\") ((= 'REAL (type oqp-x)) (rtos oqp-x 2 4))
  ((= 'VARIANT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-variant-value (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<variant>\" (strcat \"v\" (oq-p oqp-s))))
  ((= 'SAFEARRAY (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-safearray->list (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<empty>\" (oq-p oqp-s)))
  ((= 'VLA-OBJECT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vla-get-objectname (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<object>\" (strcat \"<\" oqp-s \">\")))
  ((= 'ENAME (type oqp-x)) \"<ename>\")
  ((= 'LIST (type oqp-x)) (setq oqp-s \"(\") (while (and oqp-x (listp oqp-x)) (setq oqp-s (strcat oqp-s (oq-p (car oqp-x)) \" \") oqp-x (cdr oqp-x)))
    (if oqp-x (strcat oqp-s \". \" (oq-p oqp-x) \")\") (strcat oqp-s \")\")))
  (T (vl-prin1-to-string oqp-x))))
(defun oq-try (oqt-form / oqt-r) (setq oqt-r (vl-catch-all-apply 'eval (list oqt-form))) (if (vl-catch-all-error-p oqt-r) \"E\" (oq-p oqt-r)))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq oq-doc (vla-get-activedocument (vlax-get-acad-object)) oq-ms (vla-get-modelspace oq-doc) oq-n 0)
(defun oq-pt (oqa-x oqa-y oqa-z) (vlax-3d-point (list oqa-x oqa-y oqa-z)))
(defun oq-da (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-oa (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbobject (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-sq (oqa-x oqa-d / oqa-p) (setq oqa-p (vla-addlightweightpolyline oq-ms (oq-da (list oqa-x oqa-x (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d) (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d))))) (vla-put-closed oqa-p :vlax-true) oqa-p)
(setq oq-index (list -1 0 1 2 99 0.4 0.6 1.4 \"0\" \"1\" \"a\" \"\" nil T :vlax-true)
      oq-sgn (list -1 0 1 2 3 4 5 1.4 \"1\" \"a\" nil :vlax-true)
      oq-bool (list :vlax-true :vlax-false 1 0 -1 5 2.5 0.4 \"true\" \"a\" nil T)
      oq-point (list (oq-pt 7.0 8.0 9.0) (oq-pt 0.0 0.0 0.0) (oq-da '(1.0 2.0)) (oq-da '(1.0 2.0 3.0 4.0)) 5.0 \"a\" '(7.0 8.0 9.0) nil)
      oq-num (list 5 0 -1 -1.5 0.0 2.5 \"3\" \"a\" nil :vlax-true))
(defun oq-run (oqr-make oqr-method oqr-args oqr-place oqr-values oqr-look / oqr-v oqr-a oqr-r oqr-i)
  (foreach oqr-v oqr-values
    (setq oq-made nil oqr-r (vl-catch-all-apply 'eval (list oqr-make)))
    (if (vl-catch-all-error-p oqr-r) (oq-out (strcat \"not made: \" oqr-method))
      (progn
        (setq oqr-i -1 oqr-a (mapcar '(lambda (oqr-x) (setq oqr-i (1+ oqr-i)) (if (= oqr-i oqr-place) oqr-v (eval oqr-x))) oqr-args)
              oqr-r (vl-catch-all-apply 'vlax-invoke-method (cons oq-o (cons oqr-method oqr-a))))
        (oq-out (strcat (itoa (setq oq-n (1+ oq-n))) \" \" oqr-method \" \" (itoa oqr-place) \" \" (oq-p oqr-v) \" -> \" (if (vl-catch-all-error-p oqr-r) \"E\" (oq-p oqr-r)) \" : \" (oq-try oqr-look)))))
    (foreach oqr-x (append oq-made (if (member oqr-method '(\"AddMLeader\" \"Add\" \"SetGridSpacing\" \"SetSnapSpacing\")) nil (list oq-o))) (vl-catch-all-apply 'vla-delete (list oqr-x)))))
(setq oq-bad (if (= \"BricsCAD\" (getvar \"PRODUCT\")) (list 5 \"a\" nil) nil)) ; anything but an array there hangs AutoCAD 2022
(setq oq-ml '(setq oq-o (vla-addmleader oq-ms (oq-da '(0.0 0.0 0.0 5.0 5.0 0.0)) 0)) oq-seen '(list (vla-get-leadercount oq-o) (vl-catch-all-apply '(lambda () (vlax-safearray->list (vlax-variant-value (vla-getleaderlineindexes oq-o 0)))))))
(oq-run '(setq oq-o oq-ms) \"AddMLeader\" '((oq-da '(0.0 0.0 0.0 5.0 5.0 0.0)) 0) 0 (list (oq-da '(0.0 0.0 0.0)) (oq-da '(1.0 2.0)) (oq-da '(1.0 2.0 3.0 4.0)) 5 \"a\") nil)
(oq-run oq-ml \"GetLeaderLineIndexes\" '(0) 0 oq-index oq-seen)
(oq-run oq-ml \"GetLeaderLineVertices\" '(0) 0 oq-index oq-seen)
(oq-run oq-ml \"GetLeaderIndex\" '(0) 0 oq-index oq-seen)
(oq-run oq-ml \"GetDoglegDirection\" '(0) 0 oq-index oq-seen)
(oq-run oq-ml \"GetVertexCount\" '(0) 0 oq-index oq-seen)
(oq-run oq-ml \"SetDoglegDirection\" '(0 (oq-pt 1.0 0.0 0.0)) 0 oq-index '(vlax-invoke-method oq-o \"GetDoglegDirection\" 0))
(oq-run oq-ml \"SetDoglegDirection\" '(0 (oq-pt 1.0 0.0 0.0)) 1 (cons (oq-pt 7.0 8.0 9.0) (cons (oq-pt 0.0 0.0 0.0) oq-bad)) '(vlax-invoke-method oq-o \"GetDoglegDirection\" 0))"))
    (%more-group-values-give :autocad-2022 program "\"2 AddMLeader 0 (1.0000 2.0000 ) -> E : nil\" \"4 AddMLeader 0 5 -> E : nil\"
\"6 GetLeaderLineIndexes 0 -1 -> E : (1 (0 ) )\" \"8 GetLeaderLineIndexes 0 1 -> E : (1 (0 ) )\"
\"10 GetLeaderLineIndexes 0 99 -> E : (1 (0 ) )\" \"12 GetLeaderLineIndexes 0 0.6000 -> E : (1 (0 ) )\"
\"14 GetLeaderLineIndexes 0 \\\"0\\\" -> v(0 ) : (1 (0 ) )\" \"16 GetLeaderLineIndexes 0 \\\"a\\\" -> E : (1 (0 ) )\"
\"18 GetLeaderLineIndexes 0 nil -> E : (1 (0 ) )\" \"20 GetLeaderLineIndexes 0 :vlax-true -> E : (1 (0 ) )\"
\"22 GetLeaderLineVertices 0 0 -> v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 ) : (1 (0 ) )\"
\"24 GetLeaderLineVertices 0 2 -> E : (1 (0 ) )\"
\"26 GetLeaderLineVertices 0 0.4000 -> v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 ) : (1 (0 ) )\"
\"28 GetLeaderLineVertices 0 1.4000 -> E : (1 (0 ) )\" \"30 GetLeaderLineVertices 0 \\\"1\\\" -> E : (1 (0 ) )\"
\"32 GetLeaderLineVertices 0 \\\"\\\" -> E : (1 (0 ) )\" \"34 GetLeaderLineVertices 0 T -> E : (1 (0 ) )\"
\"36 GetLeaderIndex 0 -1 -> E : (1 (0 ) )\" \"38 GetLeaderIndex 0 1 -> E : (1 (0 ) )\"
\"40 GetLeaderIndex 0 99 -> E : (1 (0 ) )\" \"42 GetLeaderIndex 0 0.6000 -> E : (1 (0 ) )\"
\"44 GetLeaderIndex 0 \\\"0\\\" -> 0 : (1 (0 ) )\" \"46 GetLeaderIndex 0 \\\"a\\\" -> E : (1 (0 ) )\"
\"48 GetLeaderIndex 0 nil -> E : (1 (0 ) )\" \"50 GetLeaderIndex 0 :vlax-true -> E : (1 (0 ) )\"
\"52 GetDoglegDirection 0 0 -> v(1.0000 0.0000 0.0000 ) : (1 (0 ) )\" \"54 GetDoglegDirection 0 2 -> E : (1 (0 ) )\"
\"56 GetDoglegDirection 0 0.4000 -> v(1.0000 0.0000 0.0000 ) : (1 (0 ) )\" \"58 GetDoglegDirection 0 1.4000 -> E : (1 (0 ) )\"
\"60 GetDoglegDirection 0 \\\"1\\\" -> E : (1 (0 ) )\" \"62 GetDoglegDirection 0 \\\"\\\" -> E : (1 (0 ) )\"
\"64 GetDoglegDirection 0 T -> E : (1 (0 ) )\" \"66 GetVertexCount 0 -1 -> E : (1 (0 ) )\"
\"68 GetVertexCount 0 1 -> E : (1 (0 ) )\" \"70 GetVertexCount 0 99 -> E : (1 (0 ) )\"
\"72 GetVertexCount 0 0.6000 -> E : (1 (0 ) )\" \"74 GetVertexCount 0 \\\"0\\\" -> 2 : (1 (0 ) )\"
\"76 GetVertexCount 0 \\\"a\\\" -> E : (1 (0 ) )\" \"78 GetVertexCount 0 nil -> E : (1 (0 ) )\"
\"80 GetVertexCount 0 :vlax-true -> E : (1 (0 ) )\" \"82 SetDoglegDirection 0 0 -> nil : v(1.0000 0.0000 0.0000 )\"
\"84 SetDoglegDirection 0 2 -> E : v(1.0000 0.0000 0.0000 )\"
\"86 SetDoglegDirection 0 0.4000 -> nil : v(1.0000 0.0000 0.0000 )\"
\"88 SetDoglegDirection 0 1.4000 -> E : v(1.0000 0.0000 0.0000 )\"
\"90 SetDoglegDirection 0 \\\"1\\\" -> E : v(1.0000 0.0000 0.0000 )\"
\"92 SetDoglegDirection 0 \\\"\\\" -> E : v(1.0000 0.0000 0.0000 )\"
\"94 SetDoglegDirection 0 T -> E : v(1.0000 0.0000 0.0000 )\"
\"96 SetDoglegDirection 1 v(7.0000 8.0000 9.0000 ) -> nil : v(0.6585 0.7526 0.0000 )\"")
    (%more-group-values-give :bricscad-v25 program "\"3 AddMLeader 0 (1.0000 2.0000 3.0000 4.0000 ) -> E : nil\" \"5 AddMLeader 0 \\\"a\\\" -> E : nil\"
\"7 GetLeaderLineIndexes 0 0 -> v(0 ) : (1 (0 ) )\" \"9 GetLeaderLineIndexes 0 2 -> E : (1 (0 ) )\"
\"11 GetLeaderLineIndexes 0 0.4000 -> v(0 ) : (1 (0 ) )\" \"13 GetLeaderLineIndexes 0 1.4000 -> E : (1 (0 ) )\"
\"15 GetLeaderLineIndexes 0 \\\"1\\\" -> E : (1 (0 ) )\" \"17 GetLeaderLineIndexes 0 \\\"\\\" -> E : (1 (0 ) )\"
\"19 GetLeaderLineIndexes 0 T -> E : (1 (0 ) )\" \"21 GetLeaderLineVertices 0 -1 -> E : (1 (0 ) )\"
\"23 GetLeaderLineVertices 0 1 -> E : (1 (0 ) )\" \"25 GetLeaderLineVertices 0 99 -> E : (1 (0 ) )\"
\"27 GetLeaderLineVertices 0 0.6000 -> E : (1 (0 ) )\"
\"29 GetLeaderLineVertices 0 \\\"0\\\" -> v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 ) : (1 (0 ) )\"
\"31 GetLeaderLineVertices 0 \\\"a\\\" -> E : (1 (0 ) )\" \"33 GetLeaderLineVertices 0 nil -> E : (1 (0 ) )\"
\"35 GetLeaderLineVertices 0 :VLAX-TRUE -> E : (1 (0 ) )\" \"37 GetLeaderIndex 0 0 -> 0 : (1 (0 ) )\"
\"39 GetLeaderIndex 0 2 -> E : (1 (0 ) )\" \"41 GetLeaderIndex 0 0.4000 -> 0 : (1 (0 ) )\"
\"43 GetLeaderIndex 0 1.4000 -> E : (1 (0 ) )\" \"45 GetLeaderIndex 0 \\\"1\\\" -> E : (1 (0 ) )\"
\"47 GetLeaderIndex 0 \\\"\\\" -> E : (1 (0 ) )\" \"49 GetLeaderIndex 0 T -> E : (1 (0 ) )\"
\"51 GetDoglegDirection 0 -1 -> E : (1 (0 ) )\" \"53 GetDoglegDirection 0 1 -> E : (1 (0 ) )\"
\"55 GetDoglegDirection 0 99 -> E : (1 (0 ) )\" \"57 GetDoglegDirection 0 0.6000 -> E : (1 (0 ) )\"
\"59 GetDoglegDirection 0 \\\"0\\\" -> v(1.0000 0.0000 0.0000 ) : (1 (0 ) )\"
\"61 GetDoglegDirection 0 \\\"a\\\" -> E : (1 (0 ) )\" \"63 GetDoglegDirection 0 nil -> E : (1 (0 ) )\"
\"65 GetDoglegDirection 0 :VLAX-TRUE -> E : (1 (0 ) )\" \"71 GetVertexCount 0 0.4000 -> 2 : (1 (0 ) )\"
\"76 GetVertexCount 0 \\\"a\\\" -> E : (1 (0 ) )\" \"78 GetVertexCount 0 nil -> E : (1 (0 ) )\"
\"82 SetDoglegDirection 0 0 -> nil : v(1.0000 0.0000 0.0000 )\" \"84 SetDoglegDirection 0 2 -> E : v(1.0000 0.0000 0.0000 )\"
\"86 SetDoglegDirection 0 0.4000 -> nil : v(1.0000 0.0000 0.0000 )\"
\"88 SetDoglegDirection 0 1.4000 -> E : v(1.0000 0.0000 0.0000 )\"
\"90 SetDoglegDirection 0 \\\"1\\\" -> E : v(1.0000 0.0000 0.0000 )\"
\"92 SetDoglegDirection 0 \\\"\\\" -> E : v(1.0000 0.0000 0.0000 )\"
\"94 SetDoglegDirection 0 T -> E : v(1.0000 0.0000 0.0000 )\"
\"96 SetDoglegDirection 1 v(7.0000 8.0000 9.0000 ) -> nil : v(0.5026 0.5744 0.6462 )\"
\"98 SetDoglegDirection 1 5 -> E : v(1.0000 0.0000 0.0000 )\" \"100 SetDoglegDirection 1 nil -> E : v(1.0000 0.0000 0.0000 )\"")))

(test odd-values-in-setxdata-and-others
  (let ((program "(defun oq-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(defun oq-p (oqp-x / oqp-s) (cond ((null oqp-x) \"nil\") ((= 'REAL (type oqp-x)) (rtos oqp-x 2 4))
  ((= 'VARIANT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-variant-value (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<variant>\" (strcat \"v\" (oq-p oqp-s))))
  ((= 'SAFEARRAY (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-safearray->list (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<empty>\" (oq-p oqp-s)))
  ((= 'VLA-OBJECT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vla-get-objectname (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<object>\" (strcat \"<\" oqp-s \">\")))
  ((= 'ENAME (type oqp-x)) \"<ename>\")
  ((= 'LIST (type oqp-x)) (setq oqp-s \"(\") (while (and oqp-x (listp oqp-x)) (setq oqp-s (strcat oqp-s (oq-p (car oqp-x)) \" \") oqp-x (cdr oqp-x)))
    (if oqp-x (strcat oqp-s \". \" (oq-p oqp-x) \")\") (strcat oqp-s \")\")))
  (T (vl-prin1-to-string oqp-x))))
(defun oq-try (oqt-form / oqt-r) (setq oqt-r (vl-catch-all-apply 'eval (list oqt-form))) (if (vl-catch-all-error-p oqt-r) \"E\" (oq-p oqt-r)))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq oq-doc (vla-get-activedocument (vlax-get-acad-object)) oq-ms (vla-get-modelspace oq-doc) oq-n 0)
(defun oq-pt (oqa-x oqa-y oqa-z) (vlax-3d-point (list oqa-x oqa-y oqa-z)))
(defun oq-da (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-oa (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbobject (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-sq (oqa-x oqa-d / oqa-p) (setq oqa-p (vla-addlightweightpolyline oq-ms (oq-da (list oqa-x oqa-x (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d) (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d))))) (vla-put-closed oqa-p :vlax-true) oqa-p)
(setq oq-index (list -1 0 1 2 99 0.4 0.6 1.4 \"0\" \"1\" \"a\" \"\" nil T :vlax-true)
      oq-sgn (list -1 0 1 2 3 4 5 1.4 \"1\" \"a\" nil :vlax-true)
      oq-bool (list :vlax-true :vlax-false 1 0 -1 5 2.5 0.4 \"true\" \"a\" nil T)
      oq-point (list (oq-pt 7.0 8.0 9.0) (oq-pt 0.0 0.0 0.0) (oq-da '(1.0 2.0)) (oq-da '(1.0 2.0 3.0 4.0)) 5.0 \"a\" '(7.0 8.0 9.0) nil)
      oq-num (list 5 0 -1 -1.5 0.0 2.5 \"3\" \"a\" nil :vlax-true))
(defun oq-run (oqr-make oqr-method oqr-args oqr-place oqr-values oqr-look / oqr-v oqr-a oqr-r oqr-i)
  (foreach oqr-v oqr-values
    (setq oq-made nil oqr-r (vl-catch-all-apply 'eval (list oqr-make)))
    (if (vl-catch-all-error-p oqr-r) (oq-out (strcat \"not made: \" oqr-method))
      (progn
        (setq oqr-i -1 oqr-a (mapcar '(lambda (oqr-x) (setq oqr-i (1+ oqr-i)) (if (= oqr-i oqr-place) oqr-v (eval oqr-x))) oqr-args)
              oqr-r (vl-catch-all-apply 'vlax-invoke-method (cons oq-o (cons oqr-method oqr-a))))
        (oq-out (strcat (itoa (setq oq-n (1+ oq-n))) \" \" oqr-method \" \" (itoa oqr-place) \" \" (oq-p oqr-v) \" -> \" (if (vl-catch-all-error-p oqr-r) \"E\" (oq-p oqr-r)) \" : \" (oq-try oqr-look)))))
    (foreach oqr-x (append oq-made (if (member oqr-method '(\"AddMLeader\" \"Add\" \"SetGridSpacing\" \"SetSnapSpacing\")) nil (list oq-o))) (vl-catch-all-apply 'vla-delete (list oqr-x)))))
(setq oq-bad (if (= \"BricsCAD\" (getvar \"PRODUCT\")) (list 5 \"a\" nil) nil)) ; anything but an array there hangs AutoCAD 2022
(setq oq-ml '(setq oq-o (vla-addmleader oq-ms (oq-da '(0.0 0.0 0.0 5.0 5.0 0.0)) 0)) oq-seen '(list (vla-get-leadercount oq-o) (vl-catch-all-apply '(lambda () (vlax-safearray->list (vlax-variant-value (vla-getleaderlineindexes oq-o 0)))))))
(oq-run oq-ml \"AddLeaderLine\" '(0 (oq-da '(1.0 9.0 0.0 5.0 5.0 0.0))) 0 oq-index oq-seen)
(oq-run oq-ml \"AddLeaderLine\" '(0 (oq-da '(1.0 9.0 0.0 5.0 5.0 0.0))) 1 (cons (oq-da '(1.0 9.0 0.0)) oq-bad) oq-seen) (if (null oq-bad) (setq oq-n (+ 3 oq-n)))
(oq-run oq-ml \"SetLeaderLineVertices\" '(0 (oq-da '(1.0 9.0 0.0 5.0 5.0 0.0))) 0 oq-index '(vlax-invoke-method oq-o \"GetLeaderLineVertices\" 0))
(oq-run oq-ml \"SetLeaderLineVertices\" '(0 (oq-da '(1.0 9.0 0.0 5.0 5.0 0.0))) 1 (cons (oq-da '(1.0 9.0 0.0)) oq-bad) '(vlax-invoke-method oq-o \"GetLeaderLineVertices\" 0)) (if (null oq-bad) (setq oq-n (+ 3 oq-n)))
(oq-run oq-ml \"RemoveLeaderLine\" '(0) 0 oq-index oq-seen)
(oq-run oq-ml \"RemoveLeader\" '(0) 0 oq-index oq-seen)
(regapp \"OQ-APP\")
(defun oq-ia (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbinteger (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-va (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbvariant (cons 0 (1- (length oqa-l)))) oqa-l))
(setq oq-line '(setq oq-o (vla-addline oq-ms (oq-pt 0.0 0.0 0.0) (oq-pt 1.0 0.0 0.0))) oq-seen '(cdadr (assoc -3 (entget (vlax-vla-object->ename oq-o) '(\"*\")))))
(foreach oq-d (list '((1001 1000) (\"OQ-APP\" \"abc\")) '((1001 1000) (\"OQ-APP\" 5)) '((1001 1000) (\"OQ-APP\" 5.5)) '((1001 1070) (\"OQ-APP\" 7)) '((1001 1070) (\"OQ-APP\" 7.6)) '((1001 1070) (\"OQ-APP\" \"7\")) '((1001 1070) (\"OQ-APP\" 70000))
    '((1001 1071) (\"OQ-APP\" 70000)) '((1001 1040) (\"OQ-APP\" 2)) '((1001 1040) (\"OQ-APP\" \"2.5\")) '((1001 1003) (\"OQ-APP\" \"0\")) '((1001 1003) (\"OQ-APP\" \"NO-LAYER\")) '((1001 1005) (\"OQ-APP\" \"0\")) '((1001 1005) (\"OQ-APP\" \"xyz\"))
    '((1001 1002 1000 1002) (\"OQ-APP\" \"{\" \"in\" \"}\")) '((1001 1002 1000) (\"OQ-APP\" \"{\" \"in\")) '((1001 1002) (\"OQ-APP\" \"x\")) '((1001 1000) (\"OQ-NONE\" \"abc\")) '((1000 1001) (\"abc\" \"OQ-APP\")) '((1001) (\"OQ-APP\")) '((1001 1000) (\"OQ-APP\" \"\")) '((1001 40) (\"OQ-APP\" 2.0)) '((1001 1000 1001 1000) (\"OQ-APP\" \"one\" \"ACAD\" \"two\")))
  (oq-run oq-line \"SetXData\" (list (list 'oq-ia (list 'quote (car oq-d))) 5) 1 (list (oq-va (cadr oq-d))) oq-seen))
(oq-run oq-line \"SetXData\" '((oq-ia '(1001 1000)) 5) 1 (list (oq-va '(\"OQ-APP\")) (oq-va '(\"OQ-APP\" \"a\" \"b\"))) oq-seen)
(oq-run '(setq oq-o (vla-get-usercoordinatesystems oq-doc) oq-x nil) \"Add\" '((oq-pt 0.0 0.0 0.0) (oq-pt 1.0 0.0 0.0) (oq-pt 0.0 1.0 0.0) \"OQ-U\") 1 (append oq-point (list (oq-pt 5.0 0.0 0.0) (oq-pt 1.0 1.0 0.0) (oq-pt 0.0 2.0 0.0))) '(progn (setq oq-x (vla-item oq-o \"OQ-U\") oq-y (list (vla-get-xvector oq-x) (vla-get-yvector oq-x))) (vla-delete oq-x) oq-y))
(oq-run '(setq oq-o (vla-get-usercoordinatesystems oq-doc) oq-x nil) \"Add\" '((oq-pt 0.0 0.0 0.0) (oq-pt 1.0 0.0 0.0) (oq-pt 0.0 1.0 0.0) \"OQ-U\") 3 (list \"OQ-U\" \"\" \"a|b\" 5 nil \" x \") '(vla-get-count oq-o))
(oq-run '(setq oq-o (vla-get-views oq-doc)) \"Add\" '(\"OQ-W\") 0 (list \"OQ-W\" \"\" \"a|b\" 5 nil \" y \") '(vla-get-count oq-o))
(setq oq-port '(setq oq-o (vla-get-activeviewport oq-doc)) oq-seen '(list (vla-get-gridon oq-o) (vla-get-snapon oq-o)))
(oq-run oq-port \"SetGridSpacing\" '(2.0 3.0) 0 oq-num '(progn (vla-getgridspacing oq-o 'oq-x 'oq-y) (list oq-x oq-y)))
(oq-run oq-port \"SetSnapSpacing\" '(2.0 3.0) 1 oq-num '(progn (vla-getsnapspacing oq-o 'oq-x 'oq-y) (list oq-x oq-y)))"))
    (%more-group-values-give :autocad-2022 program "\"2 AddLeaderLine 0 0 -> 1 : (1 (0 1 ) )\" \"4 AddLeaderLine 0 2 -> E : (1 (0 ) )\"
\"6 AddLeaderLine 0 0.4000 -> 1 : (1 (0 1 ) )\" \"8 AddLeaderLine 0 1.4000 -> E : (1 (0 ) )\"
\"10 AddLeaderLine 0 \\\"1\\\" -> E : (1 (0 ) )\" \"12 AddLeaderLine 0 \\\"\\\" -> E : (1 (0 ) )\"
\"14 AddLeaderLine 0 T -> E : (1 (0 ) )\" \"16 AddLeaderLine 1 (1.0000 9.0000 0.0000 ) -> E : (1 (0 ) )\"
\"21 SetLeaderLineVertices 0 0 -> nil : v(1.0000 9.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"23 SetLeaderLineVertices 0 2 -> E : v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"25 SetLeaderLineVertices 0 0.4000 -> nil : v(1.0000 9.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"27 SetLeaderLineVertices 0 1.4000 -> E : v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"29 SetLeaderLineVertices 0 \\\"1\\\" -> E : v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"31 SetLeaderLineVertices 0 \\\"\\\" -> E : v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"33 SetLeaderLineVertices 0 T -> E : v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"35 SetLeaderLineVertices 1 (1.0000 9.0000 0.0000 ) -> nil : v(1.0000 9.0000 0.0000 )\"
\"41 RemoveLeaderLine 0 1 -> nil : (1 (0 ) )\" \"43 RemoveLeaderLine 0 99 -> nil : (1 (0 ) )\"
\"46 RemoveLeaderLine 0 1.4000 -> nil : (1 (0 ) )\" \"49 RemoveLeaderLine 0 \\\"a\\\" -> E : (1 (0 ) )\"
\"51 RemoveLeaderLine 0 nil -> E : (1 (0 ) )\" \"53 RemoveLeaderLine 0 :vlax-true -> E : (1 (0 ) )\"
\"56 RemoveLeader 0 1 -> E : (1 (0 ) )\" \"58 RemoveLeader 0 99 -> E : (1 (0 ) )\"
\"61 RemoveLeader 0 1.4000 -> E : (1 (0 ) )\" \"64 RemoveLeader 0 \\\"a\\\" -> E : (1 (0 ) )\"
\"66 RemoveLeader 0 nil -> E : (1 (0 ) )\" \"68 RemoveLeader 0 :vlax-true -> E : (1 (0 ) )\"
\"70 SetXData 1 (v\\\"OQ-APP\\\" v5 ) -> nil : ((1000 . \\\"5\\\") )\"
\"73 SetXData 1 (v\\\"OQ-APP\\\" v7.6000 ) -> nil : ((1070 . 8) )\" \"75 SetXData 1 (v\\\"OQ-APP\\\" v70000 ) -> E : nil\"
\"77 SetXData 1 (v\\\"OQ-APP\\\" v2 ) -> nil : ((1040 . 2.0000) )\"
\"80 SetXData 1 (v\\\"OQ-APP\\\" v\\\"NO-LAYER\\\" ) -> E : nil\"
\"82 SetXData 1 (v\\\"OQ-APP\\\" v\\\"xyz\\\" ) -> nil : ((1005 . \\\"0\\\") )\"
\"84 SetXData 1 (v\\\"OQ-APP\\\" v\\\"{\\\" v\\\"in\\\" ) -> nil : ((1002 . \\\"{\\\") (1000 . \\\"in\\\") )\"
\"86 SetXData 1 (v\\\"OQ-NONE\\\" v\\\"abc\\\" ) -> nil : ((1000 . \\\"abc\\\") )\"
\"88 SetXData 1 (v\\\"OQ-APP\\\" ) -> nil : nil\" \"90 SetXData 1 (v\\\"OQ-APP\\\" v2.0000 ) -> E : nil\"
\"92 SetXData 1 (v\\\"OQ-APP\\\" ) -> nil : nil\" \"94 Add 1 v(7.0000 8.0000 9.0000 ) -> E : E\"
\"96 Add 1 (1.0000 2.0000 ) -> E : E\" \"98 Add 1 5.0000 -> E : E\" \"100 Add 1 (7.0000 8.0000 9.0000 ) -> E : E\"
\"102 Add 1 v(5.0000 0.0000 0.0000 ) -> <AcDbUCSTableRecord> : (v(1.0000 0.0000 0.0000 ) v(0.0000 1.0000 0.0000 ) )\"
\"104 Add 1 v(0.0000 2.0000 0.0000 ) -> E : E\" \"106 Add 3 \\\"\\\" -> E : 1\" \"108 Add 3 5 -> <AcDbUCSTableRecord> : 3\"
\"110 Add 3 \\\" x \\\" -> E : 3\" \"112 Add 0 \\\"\\\" -> E : 1\" \"114 Add 0 5 -> <AcDbViewTableRecord> : 3\"
\"116 Add 0 \\\" y \\\" -> E : 3\" \"118 SetGridSpacing 0 0 -> nil : (0.0000 3.0000 )\"
\"120 SetGridSpacing 0 -1.5000 -> nil : (-1.5000 3.0000 )\" \"122 SetGridSpacing 0 2.5000 -> nil : (2.5000 3.0000 )\"
\"124 SetGridSpacing 0 \\\"a\\\" -> E : (3.0000 3.0000 )\" \"126 SetGridSpacing 0 :vlax-true -> nil : (-1.0000 3.0000 )\"
\"128 SetSnapSpacing 1 0 -> nil : (2.0000 0.0000 )\" \"130 SetSnapSpacing 1 -1.5000 -> nil : (2.0000 -1.5000 )\"
\"132 SetSnapSpacing 1 2.5000 -> nil : (2.0000 2.5000 )\" \"134 SetSnapSpacing 1 \\\"a\\\" -> E : (2.0000 3.0000 )\"
\"136 SetSnapSpacing 1 :vlax-true -> nil : (2.0000 -1.0000 )\"")
    (%more-group-values-give :bricscad-v25 program "\"6 AddLeaderLine 0 0.4000 -> 1 : (1 (0 1 ) )\" \"11 AddLeaderLine 0 \\\"a\\\" -> E : (1 (0 ) )\"
\"13 AddLeaderLine 0 nil -> E : (1 (0 ) )\" \"17 AddLeaderLine 1 5 -> E : (1 (0 ) )\"
\"19 AddLeaderLine 1 nil -> E : (1 (0 ) )\"
\"21 SetLeaderLineVertices 0 0 -> nil : v(1.0000 9.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"23 SetLeaderLineVertices 0 2 -> E : v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"25 SetLeaderLineVertices 0 0.4000 -> nil : v(1.0000 9.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"27 SetLeaderLineVertices 0 1.4000 -> E : v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"29 SetLeaderLineVertices 0 \\\"1\\\" -> E : v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"31 SetLeaderLineVertices 0 \\\"\\\" -> E : v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"33 SetLeaderLineVertices 0 T -> E : v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"35 SetLeaderLineVertices 1 (1.0000 9.0000 0.0000 ) -> nil : v(1.0000 9.0000 0.0000 )\"
\"37 SetLeaderLineVertices 1 \\\"a\\\" -> E : v(0.0000 0.0000 0.0000 5.0000 5.0000 0.0000 )\"
\"39 RemoveLeaderLine 0 -1 -> nil : (1 (0 ) )\" \"42 RemoveLeaderLine 0 2 -> nil : (1 (0 ) )\"
\"45 RemoveLeaderLine 0 0.6000 -> nil : (1 (0 ) )\" \"48 RemoveLeaderLine 0 \\\"1\\\" -> nil : (1 (0 ) )\"
\"50 RemoveLeaderLine 0 \\\"\\\" -> E : (1 (0 ) )\" \"52 RemoveLeaderLine 0 T -> nil : (1 (0 ) )\"
\"54 RemoveLeader 0 -1 -> E : (1 (0 ) )\" \"57 RemoveLeader 0 2 -> E : (1 (0 ) )\"
\"60 RemoveLeader 0 0.6000 -> E : (1 (0 ) )\" \"63 RemoveLeader 0 \\\"1\\\" -> E : (1 (0 ) )\"
\"65 RemoveLeader 0 \\\"\\\" -> E : (1 (0 ) )\" \"67 RemoveLeader 0 T -> E : (1 (0 ) )\"
\"69 SetXData 1 (v\\\"OQ-APP\\\" v\\\"abc\\\" ) -> nil : ((1000 . \\\"abc\\\") )\"
\"71 SetXData 1 (v\\\"OQ-APP\\\" v5.5000 ) -> nil : ((1000 . \\\"\\\") )\"
\"73 SetXData 1 (v\\\"OQ-APP\\\" v7.6000 ) -> nil : ((1070 . 7) )\"
\"75 SetXData 1 (v\\\"OQ-APP\\\" v70000 ) -> nil : ((1070 . 4464) )\"
\"77 SetXData 1 (v\\\"OQ-APP\\\" v2 ) -> nil : ((1040 . 2.0000) )\"
\"79 SetXData 1 (v\\\"OQ-APP\\\" v\\\"0\\\" ) -> nil : ((1003 . \\\"0\\\") )\"
\"81 SetXData 1 (v\\\"OQ-APP\\\" v\\\"0\\\" ) -> nil : ((1005 . \\\"0\\\") )\"
\"83 SetXData 1 (v\\\"OQ-APP\\\" v\\\"{\\\" v\\\"in\\\" v\\\"}\\\" ) -> nil : ((1002 . \\\"{\\\") (1000 . \\\"in\\\") (1002 . \\\"}\\\") )\"
\"85 SetXData 1 (v\\\"OQ-APP\\\" v\\\"x\\\" ) -> nil : ((1002 . \\\"{\\\") )\"
\"87 SetXData 1 (v\\\"abc\\\" v\\\"OQ-APP\\\" ) -> E : nil\"
\"89 SetXData 1 (v\\\"OQ-APP\\\" v\\\"\\\" ) -> nil : ((1000 . \\\"\\\") )\"
\"91 SetXData 1 (v\\\"OQ-APP\\\" v\\\"one\\\" v\\\"ACAD\\\" v\\\"two\\\" ) -> nil : ((1000 . \\\"one\\\") )\"
\"93 SetXData 1 (v\\\"OQ-APP\\\" v\\\"a\\\" v\\\"b\\\" ) -> E : nil\"
\"96 Add 1 (1.0000 2.0000 ) -> <AcDbUCSTableRecord> : (v(0.4472 0.8944 0.0000 ) v(0.0000 1.0000 0.0000 ) )\"
\"98 Add 1 5.0000 -> E : E\" \"100 Add 1 (7.0000 8.0000 9.0000 ) -> E : E\"
\"102 Add 1 v(5.0000 0.0000 0.0000 ) -> <AcDbUCSTableRecord> : (v(1.0000 0.0000 0.0000 ) v(0.0000 1.0000 0.0000 ) )\"
\"104 Add 1 v(0.0000 2.0000 0.0000 ) -> <AcDbUCSTableRecord> : (v(0.0000 1.0000 0.0000 ) v(0.0000 1.0000 0.0000 ) )\"
\"106 Add 3 \\\"\\\" -> E : 1\" \"108 Add 3 5 -> <AcDbUCSTableRecord> : 3\" \"110 Add 3 \\\" x \\\" -> E : 3\"
\"112 Add 0 \\\"\\\" -> E : 1\" \"114 Add 0 5 -> <AcDbViewTableRecord> : 3\" \"116 Add 0 \\\" y \\\" -> E : 3\"
\"118 SetGridSpacing 0 0 -> nil : (0.0000 3.0000 )\" \"120 SetGridSpacing 0 -1.5000 -> nil : (-1.5000 3.0000 )\"
\"122 SetGridSpacing 0 2.5000 -> nil : (2.5000 3.0000 )\" \"124 SetGridSpacing 0 \\\"a\\\" -> E : (3.0000 3.0000 )\"
\"126 SetGridSpacing 0 :VLAX-TRUE -> nil : (-1.0000 3.0000 )\" \"128 SetSnapSpacing 1 0 -> nil : (2.0000 0.0000 )\"
\"130 SetSnapSpacing 1 -1.5000 -> nil : (2.0000 -1.5000 )\" \"132 SetSnapSpacing 1 2.5000 -> nil : (2.0000 2.5000 )\"
\"134 SetSnapSpacing 1 \\\"a\\\" -> E : (2.0000 3.0000 )\" \"136 SetSnapSpacing 1 :VLAX-TRUE -> nil : (2.0000 -1.0000 )\"")))
