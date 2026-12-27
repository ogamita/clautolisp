;;;; dview-tests.lisp -- DVIEW, and the view of a layout's viewport (probe-dview and -2, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +dview+
  "(vl-load-com) (setvar \"OSMODE\" 0)
(defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (mapcar 'rd x)) (T x)))
(defun seen () (mapcar '(lambda (n) (rd (getvar n))) '(\"VIEWDIR\" \"VIEWTWIST\" \"TARGET\" \"VIEWCTR\")))
(defun start () (command \"_.PLAN\" \"_W\") (command \"_.ZOOM\" \"_W\" '(0.0 0.0 0.0) '(20.0 10.0 0.0)))
(defun dv (l) (start) (apply 'command (append '(\"_.DVIEW\" \"_ALL\" \"\") l)) (seen))
(defun g (e c) (rd (cdr (assoc c (entget e)))))
(entmake '((0 . \"LINE\") (10 2.0 2.0 0.0) (11 8.0 6.0 3.0)))
"
  "SEEN is the view, (DV options) what DVIEW makes of the same one, (G entity code) a group.")

(defun %dview-gives (cases)
  (loop for (source autocad bricscad) in cases
        do (loop for (dialect value) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,(or bricscad autocad)))
                 for result = (string-upcase (%dialect-print dialect (concatenate 'string +dview+ source)))
                 do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test dview-turns-and-moves-the-view
  (%dview-gives
   '(("(dv '(\"_TW\" 30.0 \"\"))" "((0.0 0.0 1.0) 0.524 (10.0 5.0 1.5) (10.0 5.0 0.0))" "((0.0 0.0 1.0) 0.524 (-1.16 5.67 0.0) (10.0 5.0 0.0))")
     ("(dv '(\"_TW\" 30.0 \"_TW\" 10.0 \"_U\" \"_X\"))" "((0.0 0.0 1.0) 0.524 (10.0 5.0 1.5) (10.0 5.0 0.0))"
      "((0.0 0.0 1.0) 0.524 (-1.16 5.67 0.0) (10.0 5.0 0.0))")
     ("(dv '(\"_CA\" 30.0 60.0 \"\"))" "((0.433 0.75 0.5) 0.0 (10.0 5.0 1.5) (8.701 2.75 0.0))"
      "((0.433 0.75 0.5) 0.0 (20.473 2.273 -4.98) (10.0 5.0 0.0))")
     ("(dv '(\"_TA\" 30.0 60.0 \"\"))" "((-0.433 -0.75 -0.5) 0.0 (10.433 5.75 3.0) (7.835 1.25 0.0))"
      "((-0.433 -0.75 -0.5) 0.0 (2.777 11.624 -3.681) (10.0 5.0 0.0))")
     ("(dv '(\"_TW\" 30.0 \"_PO\" (5.0 5.0 0.0) (10.0 5.0 10.0) \"\"))" "((5.0 0.0 10.0) 0.0 (5.0 5.0 0.0) (5.0 5.0 0.0))"
      "((5.0 0.0 10.0) 0.0 (9.472 -5.0 -2.236) (5.0 5.0 0.0))")
     ("(dv '(\"_PA\" (0.0 0.0) (3.0 1.0) \"\"))" "((0.0 0.0 1.0) 0.0 (7.0 4.0 1.5) (7.0 4.0 0.0))" "((0.0 0.0 1.0) 0.0 (0.0 0.0 0.0) (7.0 4.0 0.0))")
     ("(progn (dv '(\"_Z\" 2.0 \"\")) (setq a (getvar \"VIEWSIZE\")) (start) (rd (/ (getvar \"VIEWSIZE\") a)))" "2.0")
     ;; the film has a diagonal of 42 mm: here 21
     ("(progn (dv '(\"_D\" 25.0 \"\")) (list (rd (getvar \"VIEWDIR\")) (getvar \"VIEWMODE\") (rd (/ (getvar \"VIEWSIZE\") 21.0))))"
      "((0.0 0.0 25.0) 1 0.6)")
     ("(progn (dv '(\"_D\" 25.0 \"_O\" \"\")) (getvar \"VIEWMODE\"))" "0")
     ("(progn (dv '(\"_CL\" \"_F\" 3.0 \"_CL\" \"_B\" -2.0 \"\")) (list (getvar \"VIEWMODE\") (getvar \"FRONTZ\") (getvar \"BACKZ\")))"
      "(22 3.0 -2.0)" "(6 3.0 -2.0)")
     ("(progn (start) (command \"_.PAN\" '(0.0 0.0) '(3.0 1.0)) (rd (getvar \"VIEWCTR\")))" "(7.0 4.0 0.0)"))))

(test dview-in-the-viewport-of-a-layout
  (let ((layout "(progn (setvar \"TILEMODE\" 0) (command \"_.PSPACE\") (command \"_.MVIEW\" '(1.0 1.0) '(9.0 5.0)) (setq v (entlast)) (command \"_.MSPACE\") (setvar \"CVPORT\" (cdr (assoc 69 (entget v)))) "))
    (%dview-gives
     `((,(concatenate 'string layout "(list (dv '(\"_TW\" 30.0 \"\")) (g v 12) (g v 17) (g v 51)))")
         "(((0.0 0.0 1.0) 0.524 (10.0 5.0 1.5) (10.0 5.0 0.0)) (0.0 0.0 0.0) (10.0 5.0 1.5) 0.524)"
         "(((0.0 0.0 1.0) 0.524 (0.0 0.0 0.0) (10.0 5.0 0.0)) (6.16 9.33 0.0) (0.0 0.0 0.0) 0.524)")
        (,(concatenate 'string layout "(dv '(\"_PO\" (5.0 5.0 0.0) (10.0 5.0 10.0) \"\")) (list (g v 12) (g v 16) (g v 17)))")
         "((0.0 0.0 0.0) (5.0 0.0 10.0) (5.0 5.0 0.0))" "((5.0 -4.472 0.0) (5.0 0.0 10.0) (1.0 0.0 2.0))")
        ;; the sheet and the model keep their own; the zoom goes on in the view that is turned
        (,(concatenate 'string layout "(dv '(\"_TW\" 30.0 \"\")) (command \"_.ZOOM\" \"_C\" '(3.0 4.0) 6.0) (setq r (list (rd (getvar \"VIEWCTR\")) (rd (getvar \"VIEWTWIST\")) (rd (g v 45)))) (command \"_.PSPACE\") (setq r (cons (getvar \"VIEWTWIST\") r)) (setvar \"TILEMODE\" 1) (cons (getvar \"VIEWTWIST\") r))")
         "(0.0 0.0 (3.0 4.0 0.0) 0.524 6.0)")))))

(test a-turned-view-is-saved
  ;; group 12 of the record *Active is a place on the screen; VIEWCTR of the opened drawing is the point again
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (uiop:with-temporary-file (:pathname file :type "dxf")
      (is (equal "T" (%dialect-print dialect (format nil "(progn ~A (setq b (dv '(\"_CA\" 30.0 60.0 \"_TW\" 20.0 \"\"))) (command \"_.DXFOUT\" ~S \"_V\" \"2018\" \"16\") (setq docs (vla-get-documents (vlax-get-acad-object)) d (vla-open docs ~:*~S)) (equal b (mapcar '(lambda (n / v) (setq v (vla-getvariable d n)) (if (= 'variant (type v)) (setq v (vlax-variant-value v))) (rd (if (= 'safearray (type v)) (vlax-safearray->list v) v))) '(\"VIEWDIR\" \"VIEWTWIST\" \"TARGET\" \"VIEWCTR\")) 0.002))"
                                                     +dview+ (%lisp-path file))))
          "~A" dialect))))

;;; probe-trans-and-views.lsp and -2.lsp, AutoCAD 2022, BricsCAD V25 and V27, 2026-12-27.

(defparameter +in-viewport+
  "(progn (setvar \"TILEMODE\" 0) (command \"_.PSPACE\") (command \"_.MVIEW\" '(1.0 1.0) '(9.0 5.0)) (setq v (entlast)) (command \"_.MSPACE\") (setvar \"CVPORT\" (cdr (assoc 69 (entget v)))) (start) "
  "The start of a program in a viewport 8 by 4 of the sheet that shows 20 by 10 at 10,5.")

(test trans-through-a-viewport-of-the-sheet
  (flet ((in (source) (concatenate 'string +in-viewport+ source)))
    (%dview-gives
     `((,(in "(list (rd (trans '(1.0 2.0 3.0) 2 3)) (rd (trans '(1.0 2.0 3.0) 3 2)) (rd (trans '(1.0 2.0 3.0) 2 3 T))))")
         "((1.4 1.8 1.2) (0.0 2.5 7.5) (0.4 0.8 1.2))")
       (,(in "(list (rd (trans '(1.0 2.0 3.0) 0 3)) (rd (trans '(1.0 2.0 3.0) 3 0)) (trans '(1.0 2.0 3.0) 3 3)))")
         "((1.0 2.0 3.0) NIL (1.0 2.0 3.0))" "((1.4 1.8 1.2) (0.0 2.5 7.5) (1.0 2.0 3.0))")
       ;; turned
       (,(in "(dv '(\"_TW\" 30.0 \"\")) (list (rd (trans '(1.0 2.0 3.0) 2 3)) (rd (trans '(1.0 2.0 3.0) 3 2)) (rd (trans '(1.0 2.0 3.0) 0 3))))")
         "((5.4 3.8 1.2) (-10.0 -2.5 7.5) (-6.294 -7.098 1.5))" "((2.936 0.068 1.2) (-3.84 6.83 7.5) (2.482 0.161 1.2))")
       ;; on the sheet: BricsCAD takes 2 for the world there
       (,(in "(dv '(\"_TW\" 30.0 \"\")) (command \"_.PSPACE\") (list (rd (trans '(1.0 2.0 3.0) 2 3)) (rd (trans '(1.0 2.0 3.0) 0 3))))")
         "((5.4 3.8 1.2) (1.0 2.0 3.0))" "((2.482 0.161 1.2) (2.482 0.161 1.2))")
       ;; the Model tab, in a view that is turned
       ("(progn (dv '(\"_PO\" (5.0 5.0 0.0) (10.0 5.0 10.0) \"\")) (list (rd (trans '(1.0 2.0 3.0) 0 3)) (rd (trans '(1.0 2.0 3.0) 3 0)) (rd (trans '(1.0 2.0 3.0) 2 3))))"
        "((-3.0 4.919 0.894) NIL NIL)" "((1.0 2.0 3.0) (1.0 2.0 3.0) (9.025 -4.0 1.342))")))))

(test a-new-viewport-has-the-view-of-the-model
  (%dview-gives
   '(("(progn (entdel (entlast)) (entmake '((0 . \"LINE\") (10 2.0 2.0 0.0) (11 8.0 6.0 0.0))) (dv '(\"_PO\" (5.0 5.0 0.0) (10.0 5.0 10.0) \"_TW\" 20.0 \"\")) (setvar \"TILEMODE\" 0) (command \"_.PSPACE\") (command \"_.MVIEW\" '(1.0 1.0) '(9.0 5.0)) (setq v (entlast)) (list (g v 12) (g v 16) (g v 17) (g v 51)))"
      "((-0.94 -0.342 0.0) (5.0 0.0 10.0) (5.0 5.0 0.0) 0.349)" "((5.288 -2.834 0.0) (5.0 0.0 10.0) (1.0 0.0 2.0) 0.349)"))))

(test the-view-in-a-ucs
  ;; through GETVAR and through ActiveX
  (%dview-gives
   '(("(progn (dv '(\"_PO\" (5.0 5.0 0.0) (10.0 5.0 10.0) \"\")) (command \"_.UCS\" \"_O\" '(3.0 2.0 1.0)) (command \"_.UCS\" \"_Z\" 20.0) (list (rd (getvar \"VIEWDIR\")) (rd (getvar \"VIEWCTR\")) (rd (vlax-safearray->list (vlax-variant-value (vla-getvariable (vla-get-activedocument (vlax-get-acad-object)) \"VIEWCTR\"))))))"
      "((4.698 -1.71 10.0) (3.375 1.964 0.0) (3.375 1.964 0.0))" "((4.698 -1.71 10.0) (2.905 2.135 -1.0) (2.905 2.135 -1.0))"))))
