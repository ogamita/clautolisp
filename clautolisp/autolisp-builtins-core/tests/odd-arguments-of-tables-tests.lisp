(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; Arguments out of range or of another type given to the methods of the utility object, tables, hatches, layouts and layers: a part of
;;;; the answers of AutoCAD 2022 and BricsCAD V25, 2027-01-01: probe-odd-method-arguments-5.lsp, probe-odd-method-arguments-6.lsp

(test odd-arguments-of-utility-and-tables
  (let ((program "(defun om-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(defun om-p (omp-x / omp-s) (cond ((null omp-x) \"nil\") ((= 'REAL (type omp-x)) (rtos omp-x 2 5))
  ((= 'VARIANT (type omp-x)) (setq omp-s (vl-catch-all-apply 'vlax-variant-value (list omp-x))) (if (vl-catch-all-error-p omp-s) \"<variant>\" (om-p omp-s)))
  ((= 'SAFEARRAY (type omp-x)) (setq omp-s (vl-catch-all-apply 'vlax-safearray->list (list omp-x))) (if (vl-catch-all-error-p omp-s) \"<empty>\" (om-p omp-s)))
  ((= 'VLA-OBJECT (type omp-x)) (om-show omp-x))
  ((= 'LIST (type omp-x)) (setq omp-s \"(\") (while (and omp-x (listp omp-x)) (setq omp-s (strcat omp-s (om-p (car omp-x)) \" \") omp-x (cdr omp-x)))
    (if omp-x (strcat omp-s \". \" (om-p omp-x) \")\") (strcat omp-s \")\")))
  (T (vl-prin1-to-string omp-x))))
(defun om-show (oms-o / oms-e oms-l)
  (setq oms-e (vl-catch-all-apply 'vlax-vla-object->ename (list oms-o)))
  (if (or (null oms-e) (vl-catch-all-error-p oms-e) (null (setq oms-l (entget oms-e)))) \"<gone>\"
    (om-p (cons (cdr (assoc 0 oms-l)) (vl-remove-if-not '(lambda (oms-g) (member (car oms-g) '(1 2 10  11 12 13 14 40 41 42 43 50 51 70 71 72 73 74 210))) (if (= \"HATCH\" (cdr (assoc 0 oms-l))) nil oms-l))))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq om-doc (vla-get-activedocument (vlax-get-acad-object)) om-ms (vla-get-modelspace om-doc))
(defun om-pt (oma-x oma-y oma-z) (vlax-3d-point (list oma-x oma-y oma-z)))
(defun om-da (oma-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length oma-l)))) oma-l))
(entmake '((0 . \"BLOCK\") (2 . \"OM-B\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (8 . \"0\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\")))
(setq om-real (list 5 0 -1 -1.5 0.0 1.0e10 \"3\" \"a\" nil :vlax-true)
      om-angle (list 7 -1.5 100.0 \"a\" nil)
      om-int (list -1 0 1 2 1.4 2.6 \"3\" \"a\" nil)
      om-text (list \"\" \"no such\" 5 nil)
      om-point (list (om-pt 7.0 8.0 9.0) (om-pt 0.0 0.0 0.0) (om-pt 1.0 2.0 0.0) (om-da '(1.0 2.0)) (om-da '(1.0 2.0 3.0 4.0)) 5.0 \"a\" '(7.0 8.0 9.0) nil)
      om-array (list (om-da '(1.0 2.0)) (om-da '(1.0 2.0 3.0)) (om-da '(1.0 2.0 3.0 4.0)) (om-da '(0.0 0.0 0.0 4.0 3.0 0.0)) (om-da '(1.0 1.0 0.0 1.0 1.0 0.0 1.0 1.0 0.0)) 5 \"a\" nil))
(setq om-p0 (om-pt 1.0 2.0 0.0) om-p1 (om-pt 5.0 2.0 0.0) om-p2 (om-pt 3.0 6.0 0.0))
(defun om-kind (omk-k) (cond ((= omk-k 'p) om-point) ((= omk-k 'r) om-real) ((= omk-k 'a) om-angle) ((= omk-k 'i) om-int) ((= omk-k 's) om-text) ((= omk-k 'v) om-array)))
(defun om-nth-put (omn-l omn-i omn-v / omn-k) (setq omn-k -1) (mapcar '(lambda (omn-x) (setq omn-k (1+ omn-k)) (if (= omn-k omn-i) omn-v omn-x)) omn-l))
(setq om-dic (vla-get-dictionaries om-doc))
(defun om-line () (vla-addline om-ms (om-pt 1.0 2.0 0.0) (om-pt 5.0 2.0 0.0)))
(defun om-lw () (vla-addlightweightpolyline om-ms (om-da '(0.0 0.0 4.0 0.0 4.0 3.0))))
(defun om-3d () (vla-add3dpoly om-ms (om-da '(0.0 0.0 0.0 4.0 0.0 1.0 4.0 3.0 2.0))))
(defun om-sp () (vla-addspline om-ms (om-da '(0.0 0.0 0.0 4.0 0.0 0.0 4.0 3.0 0.0 8.0 3.0 0.0)) (om-pt 1.0 0.0 0.0) (om-pt 1.0 0.0 0.0)))
(defun om-nurb (/ omu-e) (setq omu-e (entmakex '((0 . \"SPLINE\") (100 . \"AcDbEntity\") (8 . \"0\") (100 . \"AcDbSpline\") (210 0.0 0.0 1.0) (70 . 8) (71 . 3) (72 . 8) (73 . 4) (74 . 0) (42 . 1.0e-7) (43 . 1.0e-7) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 0.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (40 . 1.0) (10 0.0 0.0 0.0) (10 1.0 2.0 0.0) (10 3.0 2.0 0.0) (10 4.0 0.0 0.0)))) (vlax-ename->vla-object omu-e))
(setq om-k 0)
(defun om-dict () (setq om-k (1+ om-k)) (vla-add om-dic (strcat \"OM-D\" (itoa om-k))))
(defun om-xrec (/ omx-d) (setq omx-d (om-dict)) (vla-addxrecord omx-d \"X1\"))
(defun om-dict2 (/ omx-d) (setq omx-d (om-dict)) (vla-addxrecord omx-d \"X1\") (vla-addxrecord omx-d \"X2\") omx-d)
(defun om-group (/ omg-g) (setq om-k (1+ om-k) omg-g (vla-add (vla-get-groups om-doc) (strcat \"OM-G\" (itoa om-k)))) (vlax-invoke omg-g 'appenditems (list (om-line) (om-line))) omg-g)
(defun om-index (/ ) (list -1 0 1 2 3 9 1.4 \"1\" \"a\" nil))
(defun om-answer (oma-r) (cond ((vl-catch-all-error-p oma-r) \"ERROR\") ((= 'VLA-OBJECT (type oma-r)) (strcat \"<\" (om-p (vl-catch-all-apply 'vlax-get (list oma-r 'objectname))) \">\")) (T (om-p oma-r))))
(defun om-values (omk-k) (cond ((= omk-k 'n) (om-index)) ((= omk-k 'j) (list -1 0 1 2 3 4 5 7 1.4 \"1\" \"a\" nil)) ((= omk-k 'm) (list -1 0 2 9 1.4 \"1\" \"a\" nil))
  ((= omk-k 'b) (list :vlax-true 1 0 \"a\" nil)) (T (om-kind omk-k))))
(defun om-table () (vla-addtable om-ms om-p0 4 3 50.0 100.0))
(defun om-hatch () (vla-addhatch om-ms 1 \"ANSI31\" :vlax-false))
(defun om-state (oms-w oms-o)
  (cond ((= oms-w \"tb\") (strcat \" : \" (om-p (list (vl-catch-all-apply 'vla-get-rows (list oms-o)) (vl-catch-all-apply 'vla-get-columns (list oms-o)) (vl-catch-all-apply 'vla-get-height (list oms-o)) (vl-catch-all-apply 'vla-get-width (list oms-o))))))
        ((= oms-w \"ha\") (strcat \" : \" (om-p (list (vla-get-patternname oms-o) (vla-get-patterntype oms-o)))))
        ((= oms-w \"st\") (strcat \" : \" (om-p (cdr (assoc 3 (tblsearch \"STYLE\" \"OM-ST\"))))))
        (T \"\")))
(setq om-st (vla-add (vla-get-textstyles om-doc) \"OM-ST\"))
(setq om-cases (list
 (list \"ut\" \"PolarPoint\" '(p a r) (list om-p0 0.5 2.0))
 (list \"ut\" \"AngleFromXAxis\" '(p p) (list om-p0 om-p1))
 (list \"ut\" \"AngleToReal\" '(s j) (list \"45.5\" 0))
 (list \"ut\" \"DistanceToReal\" '(s j) (list \"12.5\" 2))
 (list \"ut\" \"RealToString\" '(r j n) (list 12.3456 2 3))
 (list \"ut\" \"AngleToString\" '(a j n) (list 0.75 0 3))
 (list \"tb\" \"SetText\" '(m m s) (list 1 1 \"t\"))
 (list \"tb\" \"GetText\" '(m m) (list 1 1))
 (list \"tb\" \"SetRowHeight\" '(m r) (list 1 60.0))
 (list \"tb\" \"SetColumnWidth\" '(m r) (list 1 120.0))
 (list \"tb\" \"GetRowHeight\" '(m) (list 1))
 (list \"tb\" \"GetColumnWidth\" '(m) (list 1))
 (list \"tb\" \"InsertRows\" '(m r m) (list 1 60.0 1))
 (list \"tb\" \"InsertColumns\" '(m r m) (list 1 120.0 1))
 (list \"tb\" \"DeleteRows\" '(m m) (list 1 1))
 (list \"tb\" \"DeleteColumns\" '(m m) (list 1 1))
 (list \"tb\" \"SetCellAlignment\" '(m m m) (list 1 1 5))
 (list \"tb\" \"GetCellAlignment\" '(m m) (list 1 1))
 (list \"tb\" \"SetTextHeight\" '(j r) (list 1 0.5))
 (list \"tb\" \"GetTextHeight\" '(j) (list 1))
 (list \"tb\" \"SetCellTextHeight\" '(m m r) (list 1 1 0.5))
 (list \"tb\" \"GetCellTextHeight\" '(m m) (list 1 1))
 (list \"ha\" \"SetPattern\" '(j s) (list 1 \"ANSI31\"))
 (list \"lt\" \"Load\" '(s s) (list \"DASHED\" \"acad.lin\"))
 (list \"la\" \"Add\" '(s) (list \"OM-Y\"))
 (list \"vw\" \"Add\" '(s) (list \"OM-V\"))
 (list \"st\" \"SetFont\" '(s b b i i) (list \"Arial\" :vlax-false :vlax-false 0 34))
 (list \"bk\" \"AddCustomObject\" '(s) (list \"AcDbNone\"))
 (list \"ut\" \"TranslateCoordinates\" '(p i i i) (list om-p0 0 1 0))))
(foreach om-m om-cases
 (setq om-i 0)
 (foreach om-c (caddr om-m)
  (foreach om-v (om-values om-c)
   (setq om-w (car om-m) om-o (cond ((= om-w \"ut\") (vla-get-utility om-doc)) ((= om-w \"tb\") (om-table)) ((= om-w \"ha\") (om-hatch)) ((= om-w \"lt\") (vla-get-linetypes om-doc))
      ((= om-w \"la\") (vla-get-layouts om-doc)) ((= om-w \"vw\") (vla-get-views om-doc)) ((= om-w \"st\") om-st) (T om-ms))
         om-r (vl-catch-all-apply 'vlax-invoke-method (cons om-o (cons (cadr om-m) (om-nth-put (cadddr om-m) om-i om-v)))))
   (om-out (strcat om-w \".\" (cadr om-m) \" \" (itoa om-i) \" \" (om-p om-v) \" -> \" (om-answer om-r) (om-state om-w om-o)))
   (if (and (= om-w \"la\") (not (vl-catch-all-error-p om-r))) (vl-catch-all-apply 'vla-delete (list om-r)))
   (if (member om-w '(\"tb\" \"ha\")) (vl-catch-all-apply 'vla-delete (list om-o))))
  (setq om-i (1+ om-i))))"))
    (%more-group-values-give :autocad-2022 program "\"ut.PolarPoint 1 -1.50000 -> (1.14147 0.00501 0.00000 )\" \"ut.PolarPoint 2 -1 -> (0.12242 1.52057 0.00000 )\"
\"ut.PolarPoint 2 \\\"3\\\" -> (3.63275 3.43828 0.00000 )\" \"ut.PolarPoint 2 :vlax-true -> (0.12242 1.52057 0.00000 )\"
\"ut.AngleFromXAxis 1 (1.00000 2.00000 0.00000 ) -> 0.00000\" \"ut.AngleToReal 1 1 -> 0.79412\"
\"ut.AngleToReal 1 4 -> 0.79412\" \"ut.AngleToReal 1 1.40000 -> 0.79412\" \"ut.DistanceToReal 0 5 -> 5.00000\"
\"ut.DistanceToReal 1 3 -> 12.50000\" \"ut.RealToString 0 0 -> \\\"0.000\\\"\" \"ut.RealToString 0 0.00000 -> \\\"0.000\\\"\"
\"ut.RealToString 1 3 -> \\\"1'-0.346\\\\\\\"\\\"\" \"ut.RealToString 2 0 -> \\\"12\\\"\"
\"ut.RealToString 2 3 -> \\\"12.346\\\"\" \"ut.RealToString 2 \\\"1\\\" -> \\\"12.3\\\"\"
\"ut.AngleToString 0 7 -> \\\"41.070\\\"\" \"ut.AngleToString 1 0 -> \\\"42.972\\\"\"
\"ut.AngleToString 1 3 -> \\\"0.750r\\\"\" \"ut.AngleToString 2 0 -> \\\"43\\\"\" \"ut.AngleToString 2 3 -> \\\"42.972\\\"\"
\"ut.AngleToString 2 \\\"1\\\" -> \\\"43.0\\\"\" \"tb.SetText 1 0 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetText 1 1.40000 -> nil : (4 3 200.00000 300.00000 )\" \"tb.SetText 2 5 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.GetText 0 0 -> \\\"\\\" : (4 3 200.00000 300.00000 )\" \"tb.GetText 0 1.40000 -> \\\"\\\" : (4 3 200.00000 300.00000 )\"
\"tb.GetText 1 2 -> \\\"\\\" : (4 3 200.00000 300.00000 )\"
\"tb.GetText 1 \\\"1\\\" -> \\\"\\\" : (4 3 200.00000 300.00000 )\"
\"tb.GetRowHeight 0 -1 -> 0.00000 : (4 3 200.00000 300.00000 )\"
\"tb.GetRowHeight 0 9 -> 0.00000 : (4 3 200.00000 300.00000 )\"
\"tb.GetColumnWidth 0 0 -> 100.00000 : (4 3 200.00000 300.00000 )\"
\"tb.GetColumnWidth 0 1.40000 -> 100.00000 : (4 3 200.00000 300.00000 )\"
\"tb.InsertRows 0 2 -> nil : (5 3 260.00000 300.00000 )\" \"tb.InsertRows 0 \\\"1\\\" -> nil : (5 3 260.00000 300.00000 )\"
\"tb.InsertRows 2 2 -> nil : (6 3 320.00000 300.00000 )\" \"tb.InsertRows 2 \\\"1\\\" -> nil : (5 3 260.00000 300.00000 )\"
\"tb.InsertColumns 0 -1 -> nil : (4 4 200.00000 420.00000 )\" \"tb.InsertColumns 0 9 -> nil : (4 4 200.00000 420.00000 )\"
\"tb.InsertColumns 2 9 -> nil : (4 12 200.00000 1380.00000 )\" \"tb.DeleteRows 0 0 -> nil : (3 3 150.00000 300.00000 )\"
\"tb.DeleteRows 0 1.40000 -> nil : (3 3 150.00000 300.00000 )\" \"tb.DeleteRows 1 9 -> nil : (1 3 50.00000 300.00000 )\"
\"tb.DeleteColumns 0 0 -> nil : (4 2 200.00000 200.00000 )\"
\"tb.DeleteColumns 0 1.40000 -> nil : (4 2 200.00000 200.00000 )\"
\"tb.DeleteColumns 1 9 -> nil : (4 1 200.00000 100.00000 )\" \"tb.SetCellAlignment 0 0 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellAlignment 0 1.40000 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellAlignment 1 2 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellAlignment 1 \\\"1\\\" -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellAlignment 2 9 -> nil : (4 3 200.00000 300.00000 )\" \"tb.GetCellAlignment 0 0 -> 5 : (4 3 200.00000 300.00000 )\"
\"tb.GetCellAlignment 0 1.40000 -> 5 : (4 3 200.00000 300.00000 )\"
\"tb.GetCellAlignment 1 2 -> 5 : (4 3 200.00000 300.00000 )\"
\"tb.GetCellAlignment 1 \\\"1\\\" -> 5 : (4 3 200.00000 300.00000 )\"
\"tb.SetTextHeight 0 -1 -> nil : (4 3 200.00000 300.00000 )\" \"tb.SetTextHeight 0 2 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetTextHeight 0 5 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetTextHeight 0 \\\"1\\\" -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetTextHeight 1 5 -> nil : (4 3 200.00000 300.00000 )\" \"tb.GetTextHeight 0 -1 -> 0.18000 : (4 3 200.00000 300.00000 )\"
\"tb.GetTextHeight 0 5 -> 0.18000 : (4 3 200.00000 300.00000 )\"
\"tb.SetCellTextHeight 0 2 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellTextHeight 0 \\\"1\\\" -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellTextHeight 1 -1 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.GetCellTextHeight 0 9 -> 0.18000 : (4 3 200.00000 300.00000 )\"
\"tb.GetCellTextHeight 1 9 -> 0.18000 : (4 3 200.00000 300.00000 )\" \"ha.SetPattern 0 2 -> nil : (\\\"ANSI31\\\" 1 )\"
\"ha.SetPattern 0 \\\"1\\\" -> nil : (\\\"ANSI31\\\" 1 )\" \"la.Add 0 5 -> <\\\"AcDbLayout\\\">\"
\"vw.Add 0 \\\"no such\\\" -> <\\\"AcDbViewTableRecord\\\">\" \"st.SetFont 0 \\\"\\\" -> nil : \\\"\\\"\"
\"st.SetFont 1 0 -> nil : \\\"arial.ttf\\\"\" \"st.SetFont 2 :vlax-true -> nil : \\\"ariali.ttf\\\"\"
\"st.SetFont 3 0 -> nil : \\\"arial.ttf\\\"\" \"st.SetFont 3 1.40000 -> nil : \\\"arial.ttf\\\"\"
\"st.SetFont 4 0 -> nil : \\\"arial.ttf\\\"\" \"st.SetFont 4 1.40000 -> nil : \\\"arial.ttf\\\"\"
\"ut.TranslateCoordinates 0 (0.00000 0.00000 0.00000 ) -> (0.00000 0.00000 0.00000 )\"
\"ut.TranslateCoordinates 1 1 -> (1.00000 2.00000 0.00000 )\" \"ut.TranslateCoordinates 2 1 -> (1.00000 2.00000 0.00000 )\"
\"ut.TranslateCoordinates 2 2.60000 -> (1.00000 2.00000 0.00000 )\"
\"ut.TranslateCoordinates 3 1 -> (1.00000 2.00000 0.00000 )\"
\"ut.TranslateCoordinates 3 2.60000 -> (1.00000 2.00000 0.00000 )\"")
    (%more-group-values-give :bricscad-v25 program "\"ut.PolarPoint 0 (1.00000 2.00000 ) -> (2.75517 2.95885 0.00000 )\"
\"ut.PolarPoint 1 -1.50000 -> (1.14147 0.00501 0.00000 )\" \"ut.PolarPoint 2 -1 -> (0.12242 1.52057 0.00000 )\"
\"ut.PolarPoint 2 \\\"3\\\" -> (3.63275 3.43828 0.00000 )\" \"ut.PolarPoint 2 :VLAX-TRUE -> (0.12242 1.52057 0.00000 )\"
\"ut.AngleFromXAxis 0 (1.00000 2.00000 ) -> 0.00000\" \"ut.AngleFromXAxis 1 (1.00000 2.00000 0.00000 ) -> 0.00000\"
\"ut.AngleToReal 1 1 -> 0.79412\" \"ut.AngleToReal 1 4 -> 0.79412\" \"ut.AngleToReal 1 1.40000 -> 0.79412\"
\"ut.DistanceToReal 0 5 -> 5.00000\" \"ut.DistanceToReal 1 0 -> 12.50000\" \"ut.DistanceToReal 1 3 -> 12.50000\"
\"ut.DistanceToReal 1 7 -> 12.50000\" \"ut.RealToString 0 0 -> \\\"0.000\\\"\" \"ut.RealToString 0 0.00000 -> \\\"0.000\\\"\"
\"ut.RealToString 1 0 -> \\\"12.346\\\"\" \"ut.RealToString 1 3 -> \\\"1'-0.346\\\\\\\"\\\"\"
\"ut.RealToString 1 7 -> \\\"12 3/8\\\"\" \"ut.RealToString 2 0 -> \\\"12\\\"\" \"ut.RealToString 2 3 -> \\\"12.346\\\"\"
\"ut.RealToString 2 \\\"1\\\" -> \\\"12.3\\\"\" \"ut.AngleToString 0 7 -> \\\"41.070\\\"\"
\"ut.AngleToString 1 0 -> \\\"42.972\\\"\" \"ut.AngleToString 1 3 -> \\\"0.750r\\\"\"
\"ut.AngleToString 1 7 -> \\\"N 47d1'41\\\\\\\" E\\\"\" \"ut.AngleToString 2 1 -> \\\"43.0\\\"\"
\"ut.AngleToString 2 9 -> \\\"42.971834635\\\"\" \"tb.SetText 0 0 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetText 0 1.40000 -> nil : (4 3 200.00000 300.00000 )\" \"tb.SetText 1 2 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetText 1 \\\"1\\\" -> nil : (4 3 200.00000 300.00000 )\" \"tb.SetText 2 \\\"\\\" -> nil : (4 3 200.00000 300.00000 )\"
\"tb.GetText 0 2 -> \\\"\\\" : (4 3 200.00000 300.00000 )\"
\"tb.GetText 0 \\\"1\\\" -> \\\"\\\" : (4 3 200.00000 300.00000 )\"
\"tb.GetText 1 -1 -> \\\"\\\" : (4 3 200.00000 300.00000 )\" \"tb.GetText 1 9 -> \\\"\\\" : (4 3 200.00000 300.00000 )\"
\"tb.SetRowHeight 0 0 -> nil : (4 3 210.00000 300.00000 )\" \"tb.SetRowHeight 0 1.40000 -> nil : (4 3 210.00000 300.00000 )\"
\"tb.SetColumnWidth 0 0 -> nil : (4 3 200.00000 320.00000 )\"
\"tb.SetColumnWidth 0 1.40000 -> nil : (4 3 200.00000 320.00000 )\"
\"tb.GetRowHeight 0 0 -> 50.00000 : (4 3 200.00000 300.00000 )\"
\"tb.GetRowHeight 0 1.40000 -> 50.00000 : (4 3 200.00000 300.00000 )\"
\"tb.GetColumnWidth 0 2 -> 100.00000 : (4 3 200.00000 300.00000 )\"
\"tb.GetColumnWidth 0 \\\"1\\\" -> 100.00000 : (4 3 200.00000 300.00000 )\"
\"tb.InsertRows 0 -1 -> nil : (5 3 260.00000 300.00000 )\" \"tb.InsertRows 0 9 -> nil : (5 3 260.00000 300.00000 )\"
\"tb.InsertRows 2 9 -> nil : (13 3 740.00000 300.00000 )\" \"tb.InsertColumns 0 0 -> nil : (4 4 200.00000 420.00000 )\"
\"tb.InsertColumns 0 1.40000 -> nil : (4 4 200.00000 420.00000 )\"
\"tb.InsertColumns 2 1.40000 -> nil : (4 4 200.00000 420.00000 )\" \"tb.DeleteRows 0 2 -> nil : (3 3 150.00000 300.00000 )\"
\"tb.DeleteRows 0 \\\"1\\\" -> nil : (3 3 150.00000 300.00000 )\" \"tb.DeleteRows 1 -1 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.DeleteRows 1 9 -> nil : (1 3 50.00000 300.00000 )\" \"tb.DeleteColumns 0 0 -> nil : (4 2 200.00000 200.00000 )\"
\"tb.DeleteColumns 0 1.40000 -> nil : (4 2 200.00000 200.00000 )\"
\"tb.DeleteColumns 1 2 -> nil : (4 1 200.00000 100.00000 )\"
\"tb.DeleteColumns 1 \\\"1\\\" -> nil : (4 2 200.00000 200.00000 )\"
\"tb.SetCellAlignment 0 -1 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellAlignment 1 0 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellAlignment 1 1.40000 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellAlignment 2 2 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellAlignment 2 \\\"1\\\" -> nil : (4 3 200.00000 300.00000 )\"
\"tb.GetCellAlignment 0 -1 -> 1 : (4 3 200.00000 300.00000 )\" \"tb.GetCellAlignment 1 0 -> 5 : (4 3 200.00000 300.00000 )\"
\"tb.GetCellAlignment 1 1.40000 -> 5 : (4 3 200.00000 300.00000 )\"
\"tb.SetTextHeight 0 1 -> nil : (4 3 200.00000 300.00000 )\" \"tb.SetTextHeight 0 4 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetTextHeight 0 1.40000 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetTextHeight 1 \\\"3\\\" -> nil : (4 3 200.00000 300.00000 )\"
\"tb.GetTextHeight 0 3 -> 0.00000 : (4 3 200.00000 300.00000 )\"
\"tb.SetCellTextHeight 0 0 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellTextHeight 0 1.40000 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellTextHeight 1 2 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellTextHeight 1 \\\"1\\\" -> nil : (4 3 200.00000 300.00000 )\"
\"tb.SetCellTextHeight 2 5 -> nil : (4 3 200.00000 300.00000 )\"
\"tb.GetCellTextHeight 0 -1 -> 0.18000 : (4 3 200.00000 300.00000 )\"
\"ha.SetPattern 0 \\\"1\\\" -> nil : (\\\"ANSI31\\\" 1 )\" \"vw.Add 0 5 -> <\\\"AcDbViewTableRecord\\\">\"
\"st.SetFont 0 \\\"no such\\\" -> nil : \\\"\\\"\" \"st.SetFont 1 :VLAX-TRUE -> nil : \\\"arial.ttf\\\"\"
\"st.SetFont 2 1 -> nil : \\\"arial.ttf\\\"\" \"st.SetFont 3 1 -> nil : \\\"arial.ttf\\\"\"
\"st.SetFont 3 2.60000 -> nil : \\\"arial.ttf\\\"\" \"st.SetFont 4 1 -> nil : \\\"arial.ttf\\\"\"
\"st.SetFont 4 2.60000 -> nil : \\\"arial.ttf\\\"\"
\"ut.TranslateCoordinates 0 (1.00000 2.00000 0.00000 ) -> (1.00000 2.00000 0.00000 )\"")))

(test rows-of-a-table-by-column-minus-one
  (let ((program "(defun tc-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(defun tc-p (tcp-x) (cond ((vl-catch-all-error-p tcp-x) \"E\") ((= 'REAL (type tcp-x)) (rtos tcp-x 2 2)) (T (vl-prin1-to-string tcp-x))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq tc-ms (vla-get-modelspace (vla-get-activedocument (vlax-get-acad-object))) tc-n 0)
(defun tc-all (tca-t tca-m / tca-r tca-c tca-s)
  (setq tca-s \"\" tca-r 0)
  (repeat (vla-get-rows tca-t) (setq tca-c 0) (repeat (vla-get-columns tca-t) (setq tca-s (strcat tca-s (tc-p (vl-catch-all-apply 'vlax-invoke-method (list tca-t tca-m tca-r tca-c))) \" \") tca-c (1+ tca-c))) (setq tca-s (strcat tca-s \"/ \") tca-r (1+ tca-r)))
  tca-s)
(foreach tc-c (list
  (list \"SetCellAlignment\" 9 \"GetCellAlignment\") (list \"SetCellTextHeight\" 1.5 \"GetCellTextHeight\"))
 (foreach tc-w '((-1 1) (1 -1) (-1 -1) (2 -1) (0 -1) (1 1) (9 1) (1 9) (-2 1) (1 -2))
  (setq tc-t (vla-addtable tc-ms (vlax-3d-point '(0.0 0.0 0.0)) 4 3 50.0 100.0)
        tc-r (vl-catch-all-apply 'vlax-invoke-method (list tc-t (car tc-c) (car tc-w) (cadr tc-w) (cadr tc-c))))
  (tc-out (strcat (itoa (setq tc-n (1+ tc-n))) \" \" (car tc-c) \" \" (vl-prin1-to-string tc-w) \" -> \" (tc-p tc-r) \" : \" (tc-p (vl-catch-all-apply 'vlax-invoke-method (list tc-t (caddr tc-c) (car tc-w) (cadr tc-w)))) \" : \" (tc-all tc-t (caddr tc-c))))
  (vla-delete tc-t)))
(foreach tc-w '(0 1 2 3 4 5 6 7 8 -1)
  (setq tc-t (vla-addtable tc-ms (vlax-3d-point '(0.0 0.0 0.0)) 4 3 50.0 100.0) tc-r (vl-catch-all-apply 'vlax-invoke-method (list tc-t \"SetTextHeight\" tc-w 1.5)))
  (tc-out (strcat (itoa (setq tc-n (1+ tc-n))) \" SetTextHeight \" (itoa tc-w) \" -> \" (tc-p tc-r) \" : \" (tc-p (vl-catch-all-apply 'vlax-invoke-method (list tc-t \"GetTextHeight\" tc-w))) \" : \" (tc-all tc-t \"GetCellTextHeight\")))
  (setq tc-r (vl-catch-all-apply 'vlax-invoke-method (list tc-t \"SetAlignment\" tc-w 9)))
  (tc-out (strcat (itoa (setq tc-n (1+ tc-n))) \" SetAlignment \" (itoa tc-w) \" -> \" (tc-p tc-r) \" : \" (tc-p (vl-catch-all-apply 'vlax-invoke-method (list tc-t \"GetAlignment\" tc-w))) \" : \" (tc-all tc-t \"GetCellAlignment\")))
  (vla-delete tc-t))
(foreach tc-w '((0 1) (0 3) (0 4) (0 9) (1 3) (1 9) (3 1) (3 2) (4 1) (0 0) (1 0) (-1 1))
 (foreach tc-m '(\"DeleteRows\" \"DeleteColumns\")
  (setq tc-t (vla-addtable tc-ms (vlax-3d-point '(0.0 0.0 0.0)) 4 4 50.0 100.0) tc-r (vl-catch-all-apply 'vlax-invoke-method (list tc-t tc-m (car tc-w) (cadr tc-w))))
  (tc-out (strcat (itoa (setq tc-n (1+ tc-n))) \" \" tc-m \" \" (vl-prin1-to-string tc-w) \" -> \" (tc-p tc-r) \" : \" (tc-p (vl-catch-all-apply 'vla-get-rows (list tc-t))) \" \" (tc-p (vl-catch-all-apply 'vla-get-columns (list tc-t)))))
  (vl-catch-all-apply 'vla-delete (list tc-t))))"))
    (%more-group-values-give :autocad-2022 program "\"2 SetCellAlignment (1 -1) -> nil : 9 : 5 5 5 / 9 9 9 / 2 2 2 / 2 2 2 / \"
\"4 SetCellAlignment (2 -1) -> nil : 9 : 5 5 5 / 5 5 5 / 9 9 9 / 2 2 2 / \"
\"5 SetCellAlignment (0 -1) -> nil : 9 : 9 9 9 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"6 SetCellAlignment (1 1) -> nil : 9 : 5 5 5 / 5 9 5 / 2 2 2 / 2 2 2 / \"
\"7 SetCellAlignment (9 1) -> E : 1 : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"8 SetCellAlignment (1 9) -> E : 1 : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"10 SetCellAlignment (1 -2) -> nil : 9 : 5 5 5 / 9 9 9 / 2 2 2 / 2 2 2 / \"
\"22 SetAlignment 0 -> E : 1 : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"24 SetAlignment 1 -> nil : 9 : 5 5 5 / 5 5 5 / 9 9 9 / 9 9 9 / \"
\"26 SetAlignment 2 -> nil : 9 : 9 9 9 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"28 SetAlignment 3 -> E : 1 : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"30 SetAlignment 4 -> nil : 9 : 5 5 5 / 9 9 9 / 2 2 2 / 2 2 2 / \"
\"32 SetAlignment 5 -> E : 1 : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"34 SetAlignment 6 -> E : 1 : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"35 SetTextHeight 7 -> nil : 0.18 : 1.50 1.50 1.50 / 1.50 1.50 1.50 / 1.50 1.50 1.50 / 1.50 1.50 1.50 / \"
\"36 SetAlignment 7 -> E : 1 : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"38 SetAlignment 8 -> E : 1 : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"39 SetTextHeight -1 -> nil : 0.18 : 1.50 1.50 1.50 / 1.50 1.50 1.50 / 1.50 1.50 1.50 / 1.50 1.50 1.50 / \"
\"40 SetAlignment -1 -> E : 1 : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \" \"41 DeleteRows (0 1) -> nil : 3 4\"
\"42 DeleteColumns (0 1) -> nil : 4 3\" \"43 DeleteRows (0 3) -> nil : 1 4\" \"44 DeleteColumns (0 3) -> nil : 4 1\"
\"45 DeleteRows (0 4) -> E : 4 4\" \"46 DeleteColumns (0 4) -> E : 4 4\" \"47 DeleteRows (0 9) -> nil : 0 4\"
\"48 DeleteColumns (0 9) -> nil : 4 0\" \"49 DeleteRows (1 3) -> nil : 1 4\" \"50 DeleteColumns (1 3) -> nil : 4 1\"
\"51 DeleteRows (1 9) -> nil : 1 4\" \"52 DeleteColumns (1 9) -> nil : 4 1\" \"53 DeleteRows (3 1) -> nil : 3 4\"
\"54 DeleteColumns (3 1) -> nil : 4 3\" \"55 DeleteRows (3 2) -> nil : 3 4\" \"56 DeleteColumns (3 2) -> nil : 4 3\"
\"57 DeleteRows (4 1) -> E : 4 4\" \"58 DeleteColumns (4 1) -> E : 4 4\" \"59 DeleteRows (0 0) -> E : 4 4\"
\"60 DeleteColumns (0 0) -> E : 4 4\" \"61 DeleteRows (1 0) -> E : 4 4\" \"62 DeleteColumns (1 0) -> E : 4 4\"
\"63 DeleteRows (-1 1) -> E : 4 4\" \"64 DeleteColumns (-1 1) -> E : 4 4\"")
    (%more-group-values-give :bricscad-v25 program "\"2 SetCellAlignment (1 -1) -> nil : 9 : 5 5 5 / 9 9 9 / 2 2 2 / 2 2 2 / \"
\"4 SetCellAlignment (2 -1) -> nil : 9 : 5 5 5 / 5 5 5 / 9 9 9 / 2 2 2 / \"
\"5 SetCellAlignment (0 -1) -> nil : 9 : 9 9 9 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"6 SetCellAlignment (1 1) -> nil : 9 : 5 5 5 / 5 9 5 / 2 2 2 / 2 2 2 / \"
\"7 SetCellAlignment (9 1) -> E : E : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"8 SetCellAlignment (1 9) -> E : E : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"9 SetCellAlignment (-2 1) -> E : E : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"10 SetCellAlignment (1 -2) -> E : E : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"22 SetAlignment 0 -> nil : 1 : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"24 SetAlignment 1 -> nil : 9 : 5 5 5 / 5 5 5 / 9 9 9 / 9 9 9 / \"
\"26 SetAlignment 2 -> nil : 9 : 9 9 9 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"28 SetAlignment 3 -> nil : 1 : 9 9 9 / 5 5 5 / 9 9 9 / 9 9 9 / \"
\"30 SetAlignment 4 -> nil : 9 : 5 5 5 / 9 9 9 / 2 2 2 / 2 2 2 / \"
\"32 SetAlignment 5 -> nil : E : 5 5 5 / 9 9 9 / 9 9 9 / 9 9 9 / \"
\"34 SetAlignment 6 -> nil : E : 9 9 9 / 9 9 9 / 2 2 2 / 2 2 2 / \"
\"35 SetTextHeight 7 -> nil : 0.00 : 1.50 1.50 1.50 / 1.50 1.50 1.50 / 1.50 1.50 1.50 / 1.50 1.50 1.50 / \"
\"36 SetAlignment 7 -> nil : E : 9 9 9 / 9 9 9 / 9 9 9 / 9 9 9 / \"
\"38 SetAlignment 8 -> E : E : 5 5 5 / 5 5 5 / 2 2 2 / 2 2 2 / \"
\"39 SetTextHeight -1 -> nil : 0.00 : 1.50 1.50 1.50 / 1.50 1.50 1.50 / 1.50 1.50 1.50 / 1.50 1.50 1.50 / \"
\"40 SetAlignment -1 -> nil : 1 : 9 9 9 / 9 9 9 / 9 9 9 / 9 9 9 / \" \"41 DeleteRows (0 1) -> nil : 3 4\"
\"42 DeleteColumns (0 1) -> nil : 4 3\" \"43 DeleteRows (0 3) -> nil : 1 4\" \"44 DeleteColumns (0 3) -> nil : 4 1\"
\"45 DeleteRows (0 4) -> E : 4 4\" \"46 DeleteColumns (0 4) -> E : 4 4\" \"47 DeleteRows (0 9) -> E : 4 4\"
\"48 DeleteColumns (0 9) -> E : 4 4\" \"49 DeleteRows (1 3) -> nil : 1 4\" \"50 DeleteColumns (1 3) -> nil : 4 1\"
\"51 DeleteRows (1 9) -> nil : 1 4\" \"52 DeleteColumns (1 9) -> nil : 4 1\" \"53 DeleteRows (3 1) -> nil : 3 4\"
\"54 DeleteColumns (3 1) -> nil : 4 3\" \"55 DeleteRows (3 2) -> nil : 3 4\" \"56 DeleteColumns (3 2) -> nil : 4 3\"
\"57 DeleteRows (4 1) -> E : 4 4\" \"58 DeleteColumns (4 1) -> E : 4 4\" \"59 DeleteRows (0 0) -> nil : 4 4\"
\"60 DeleteColumns (0 0) -> nil : 4 4\" \"61 DeleteRows (1 0) -> nil : 4 4\" \"62 DeleteColumns (1 0) -> nil : 4 4\"
\"63 DeleteRows (-1 1) -> E : 4 4\" \"64 DeleteColumns (-1 1) -> E : 4 4\"")))
