;;;; underlay-tests.lisp -- PDF underlays: -PDFATTACH, PDFCLIP, PDFADJUST, their ActiveX members and ENTMAKE. The values are those of
;;;; AutoCAD 2022 and BricsCAD V25 (probe-underlays.lsp, -2, -3 and -4, 2026-12-29).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter *three-sheets*
  "%PDF-1.4
1 0 obj
<< /Type /Catalog /Pages 2 0 R >>
endobj
2 0 obj
<< /Type /Pages /Kids [3 0 R 5 0 R 7 0 R] /Count 3 >>
endobj
3 0 obj
<< /Type /Page /Parent 2 0 R /MediaBox [0 0 288 144] /Resources << >> >>
endobj
5 0 obj
<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Rotate 90 /Resources << >> >>
endobj
7 0 obj
<< /Type /Page /Parent 2 0 R /MediaBox [0 0 360 360.0] /CropBox [36 72 324 288] /Resources << >> >>
endobj
trailer
<< /Size 9 /Root 1 0 R >>
startxref
0
%%EOF
"
  "Three pages: 4 x 2 inches; 595 x 842 points, turned by 90 degrees; 5 x 5 inches, of which 4 x 3 show.")

(defparameter +underlays+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"INSUNITS\" 0)
(defun ro (x) (cond ((= 'real (type x)) (/ (fix (+ (* 10000.0 x) (if (< x 0) -0.5 0.5))) 10000.0)) ((and (listp x) (vl-list-length x)) (mapcar 'ro x))
  ((listp x) (cons (ro (car x)) (ro (cdr x)))) (T x)))
(defun g (k) (ro (cdr (assoc k (entget e)))))
(defun gs () (mapcar 'g '(10 41 42 43 50 280 281 282)))
(defun edge () (ro (mapcar '(lambda (p) (list (cadr p) (caddr p))) (vl-remove-if-not '(lambda (p) (= 11 (car p))) (entget e)))))
(defun at (pg pt sc an) (command \"_.-PDFATTACH\" pdf pg pt sc an) (setq e (entlast)))
(defun fl () (cons (g 280) (edge)))
(defun n () (setq q (ssget \"_X\" '((0 . \"PDF*\")))) (if q (sslength q) 0))
(defun ob () (vlax-ename->vla-object e))
(defun bx (/ p q) (vla-getboundingbox (ob) 'p 'q) (ro (list (vlax-safearray->list p) (vlax-safearray->list q))))
(defun pt (x y) (list (+ 10.0 (* 2.0 x)) (+ 20.0 (* 2.0 y)) 0.0))
")

(defun %underlays-give (cases)
  "CASES: (SOURCE VALUE-OF-AUTOCAD [VALUE-OF-BRICSCAD]); one value is that of both."
  (uiop:with-temporary-file (:pathname file :stream out :type "pdf" :direction :output)
    (write-string *three-sheets* out)
    :close-stream
    (loop for (source autocad bricscad) in cases
          do (loop for (dialect value) in (list (list :autocad-2022 autocad) (list :bricscad-v25 (or bricscad autocad)))
                   for result = (%activex-print dialect (format nil "~A(setq pdf \"~A\")~%~A" +underlays+ (%lisp-path file) source))
                   do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value)))))

(test pdf-files-attached
  (%underlays-give
   '(("(at \"1\" '(1.0 2.0 0.0) \"2\" \"30\") (cons (g 0) (gs))"
      "(\"PDFUNDERLAY\" (1.0 2.0 0.0) 2.0 2.0 2.0 0.5236 11 100 0)" "(\"PDFREFERENCE\" (1.0 2.0 0.0) 2.0 2.0 1.0 0.5236 10 100 0)")
     ;; the rotation: that of the last one on AutoCAD
     ("(at \"1\" '(1.0 2.0 0.0) \"2\" \"30\") (at \"2\" '(0.0 0.0 0.0) \"\" \"\") (gs)"
      "((0.0 0.0 0.0) 1.0 1.0 1.0 0.5236 11 100 0)" "((0.0 0.0 0.0) 1.0 1.0 1.0 0.0 10 100 0)")
     ;; the units: BricsCAD only
     ("(setvar \"INSUNITS\" 4) (at \"1\" '(0.0 0.0 0.0) \"2\" \"0\") (g 41)" "2.0" "50.8")
     ("(setvar \"INSUNITS\" 6) (at \"1\" '(0.0 0.0 0.0) \"2\" \"0\") (g 41)" "2.0" "0.0508")
     ;; what cannot be: asked again on AutoCAD
     ("(at \"4\" \"1\" '(0.0 0.0 0.0) \"1\") (if (= 1 (logand 1 (getvar \"CMDACTIVE\"))) (command \"0\")) (n)" "1" "0")
     ("(command \"_.-PDFATTACH\" (strcat pdf \"x.pdf\") pdf \"1\" '(0.0 0.0 0.0) \"1\" \"0\") (n)" "1" "0")
     ("(command \"_.-PDFATTACH\" pdf \"?\" \"\" \"1\" '(0.0 0.0 0.0) \"1\" \"0\") (n)" "1" "0")
     ("(command \"_.-PDFATTACH\" pdf \"1\" '(0.0 0.0 0.0) \"0\" \"-1\" \"1\" \"0\") (setq e (entlast)) (list (g 41) (g 50))" "(1.0 0.0)" "(-1.0 0.0175)")
     ;; X, then Y; a unit
     ("(command \"_.-PDFATTACH\" pdf \"1\" '(0.0 0.0 0.0) \"_X\" \"2\" \"3\" \"0\") (while (/= 0 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (setq e (entlast)) (list (g 41) (g 42) (g 50))"
      "(2.0 2.0 0.0524)" "(2.0 3.0 0.0)")
     ("(command \"_.-PDFATTACH\" pdf \"1\" '(0.0 0.0 0.0) \"_U\" \"_MM\" \"1\" \"0\") (setq e (entlast)) (g 41)" "1.0")
     ;; in a UCS the angle is from the x axis of the plane
     ("(command \"_.UCS\" \"_Z\" 90.0) (at \"1\" '(1.0 2.0 0.0) \"1\" \"10\") (list (g 10) (g 50) (g 210))" "((-2.0 1.0 0.0) 0.1745 (0.0 0.0 1.0))")
     ("(command \"_.UCS\" \"_X\" 90.0) (at \"1\" '(1.0 2.0 0.0) \"1\" \"10\") (list (g 10) (g 50) (g 210))" "((1.0 2.0 0.0) 0.1745 (0.0 -1.0 0.0))"))))

(test definitions-of-pdf-underlays
  (%underlays-give
   '(;; one for a page, however often it is attached; it knows its underlays
     ("(repeat 2 (at \"1\" '(0.0 0.0 0.0) \"1\" \"0\")) (at \"3\" '(0.0 0.0 0.0) \"1\" \"0\")
       (setq d (vl-remove-if-not '(lambda (g) (= 3 (car g))) (dictsearch (namedobjdict) \"ACAD_PDFDEFINITIONS\")))
       (list (mapcar '(lambda (g) (substr (cdr g) (- (strlen (cdr g)) 3))) d) (= (vl-filename-base pdf) (substr (cdar d) 1 (- (strlen (cdar d)) 4))))"
      "((\" - 1\" \" - 3\") T)")
     ("(at \"1\" '(0.0 0.0 0.0) \"1\" \"0\") (command \"_.COPY\" e \"\" '(0.0 0.0 0.0) '(9.0 0.0 0.0)) (if (/= 0 (getvar \"CMDACTIVE\")) (command \"\"))
       (setq d (entget (g 340))) (list (cdr (assoc 0 d)) (cdr (assoc 2 d)) (length (vl-remove-if-not '(lambda (g) (= 330 (car g))) d)))"
      "(\"PDFDEFINITION\" \"1\" 4)"))))

(test pdf-underlays-changed
  (%underlays-give
   (loop for (command autocad)
           in '(("\"_.MOVE\" e \"\" '(0.0 0.0 0.0) '(100.0 0.0 0.0)" "((110.0 20.0 0.0) 2.0 2.0 0.5236)")
                ("\"_.ROTATE\" e \"\" '(0.0 0.0 0.0) 45.0" "((-7.0711 21.2132 0.0) 2.0 2.0 1.309)")
                ("\"_.SCALE\" e \"\" '(0.0 0.0 0.0) 3.0" "((30.0 60.0 0.0) 6.0 6.0 0.5236)")
                ("\"_.MIRROR\" e \"\" '(0.0 0.0 0.0) '(0.0 100.0 0.0) \"_Y\"" "((-10.0 20.0 0.0) -2.0 2.0 5.7596)")
                ("\"_.STRETCH\" \"_C\" '(12.0 22.0 0.0) '(9.0 19.0 0.0) \"\" '(0.0 0.0 0.0) '(1.0 0.0 0.0)" "((11.0 20.0 0.0) 2.0 2.0 0.5236)")
                ("\"_.EXPLODE\" e" "((10.0 20.0 0.0) 2.0 2.0 0.5236)"))
         collect (list (format nil "(at \"1\" '(10.0 20.0 0.0) \"2\" \"30\") (command ~A) (setq e (ssname (ssget \"_X\" '((0 . \"PDF*\"))) 0)) (mapcar 'g '(10 41 42 50))" command)
                       autocad))))

(test pdf-underlays-adjusted
  (%underlays-give
   (loop for (answers autocad bricscad)
           in '(("(ad \"_F\" \"30\") (ad \"_C\" \"50\") (ad \"_M\" \"_Y\")" "(15 50 30)" "(14 50 30)")
                ;; beyond 100; and RETURN: the last ones
                ("(ad \"_F\" \"101\") (command \"55\")" "(11 100 55)" "(10 100 55)")
                ("(ad \"\" \"\")" "(11 100 25)" "(10 100 25)")
                ("(ad \"_C\" \"\")" "(11 75 0)" "(10 75 0)")
                ("(ad \"_C\" \"40\") (at \"1\" '(0.0 0.0 0.0) \"2\" \"0\") (ad \"\" \"\")" "(11 40 0)" "(10 40 0)")
                ("(ad \"_M\" \"_Y\") (ad \"_M\" \"\")" "(15 100 0)" "(14 100 0)")
                ;; other objects are left out
                ("(setq u e) (command \"_.LINE\" '(0.0 0.0 0.0) '(5.0 0.0 0.0) \"\") (command \"_.PDFADJUST\" (entlast) u \"\" \"_F\" \"44\") (setq e u)" "(11 100 44)" "(10 100 44)"))
         collect (list (format nil "(defun ad (a b) (command \"_.PDFADJUST\" e \"\" a b)) (at \"1\" '(10.0 20.0 0.0) \"2\" \"0\") ~A (cdddr (cddr (gs)))" answers)
                       autocad bricscad))))

(test pdf-underlays-clipped
  (%underlays-give
   (loop for (answers autocad bricscad)
           in '(("(cl \"_N\" \"_R\" (pt 1 0.5) (pt 3 1.5))" "(11 (1.0 1.5) (3.0 0.5))" "(11 (1.0 0.5) (3.0 1.5))")
                ("(cl \"\" \"\" (pt 3 1.5) (pt 1 0.5))" "(11 (1.0 1.5) (3.0 0.5))" "(11 (3.0 1.5) (1.0 0.5))")
                ;; RETURN is no corner
                ("(cl \"\" \"\" \"\" (pt 1 0.5)) (command (pt 3 1.5))" "(11 (1.0 1.5) (3.0 0.5))" "(11 (1.0 0.5) (3.0 1.5))")
                ;; not beyond the sheet
                ("(cl \"_N\" \"_R\" (pt -1 0.5) (pt 9 1.5))" "(11 (0.0 1.5) (4.0 0.5))" "(11 (0.0 0.5) (4.0 1.5))")
                ("(cl \"_N\" \"_P\" (pt 1 0.5) (pt 3 0.5)) (command (pt 2 5) \"\")" "(11 (1.0 0.5) (3.0 0.5) (2.0 2.0))" "(11 (1.0 0.5) (3.0 0.5) (2.0 2.0) (1.0 0.5))")
                ("(cl \"_N\" \"_P\" (pt 1 0.5) (pt 3 0.5)) (command (pt 2 1.5) \"_C\")" "(11 (1.0 0.5) (3.0 0.5) (2.0 1.5))" "(10)")
                ("(r) (cl \"_OFF\" nil nil nil)" "(10 (1.0 1.5) (3.0 0.5))" "(10 (1.0 0.5) (3.0 1.5))")
                ("(r) (cl \"_OFF\" nil nil nil) (cl \"_ON\" nil nil nil)" "(11 (1.0 1.5) (3.0 0.5))" "(11 (1.0 0.5) (3.0 1.5))")
                ("(r) (cl \"_D\" nil nil nil)" "(10)")
                ("(cl \"_ON\" nil nil nil)" "(11)")
                ;; the old one stays
                ("(r) (cl \"_N\" \"_N\" nil nil)" "(11 (1.0 1.5) (3.0 0.5))" "(11 (1.0 0.5) (3.0 1.5))")
                ("(r) (cl \"_N\" \"_Y\" \"_R\" (pt 0 0)) (command (pt 1 1))" "(11 (0.0 1.0) (1.0 0.0))" "(11 (0.0 0.0) (1.0 1.0))")
                ;; what is outside
                ("(cl \"_N\" \"_I\" \"_R\" (pt 1 0.5)) (command (pt 3 1.5))" "(27 (1.0 1.5) (3.0 0.5))" "(11 (1.0 0.5) (3.0 1.5))"))
         collect (list (format nil "(defun cl (a b c d) (command \"_.PDFCLIP\" e a) (foreach k (list b c d) (if k (command k)))) (defun r () (cl \"_N\" \"_R\" (pt 1 0.5) (pt 3 1.5)))
(at \"1\" '(10.0 20.0 0.0) \"2\" \"0\") ~A (while (/= 0 (logand 1 (getvar \"CMDACTIVE\"))) (command)) (fl)" answers)
                       autocad bricscad))))

(test clip-goes-on-with-a-pdf-underlay
  (%underlays-give '(("(at \"1\" '(10.0 20.0 0.0) \"2\" \"0\") (command \"_.CLIP\" e \"_ON\") (g 280)" "11"))))

(test pdf-underlays-as-objects
  (%underlays-give
   '(("(at \"1\" '(10.0 20.0 0.0) \"2\" \"0\") (bx)" "((10.0 20.0 0.0) (18.0 24.0 0.0))")
     ("(at \"2\" '(10.0 20.0 0.0) \"2\" \"0\") (bx)" "((10.0 20.0 0.0) (33.3889 36.5278 0.0))")
     ("(at \"3\" '(10.0 20.0 0.0) \"2\" \"0\") (bx)" "((10.0 20.0 0.0) (18.0 26.0 0.0))")
     ("(at \"1\" '(10.0 20.0 0.0) \"2\" \"30\") (setq o (ob)) (ro (list (vla-get-objectname o) (vla-get-width o) (vla-get-height o) (vla-get-rotation o) (vla-get-scalefactor o) (vla-get-itemname o)))"
      "(\"AcDbPdfReference\" 8.9282 7.4641 0.5236 2.0 \"1\")" "(\"AcDbPdfReference\" 8.0 4.0 0.5236 2.0 \"1\")")
     ("(at \"1\" '(10.0 20.0 0.0) \"2\" \"0\") (setq o (ob)) (list (vlax-get o 'fade) (vlax-get o 'contrast) (vlax-get o 'monochrome) (vlax-get o 'adjustforbackground) (vlax-get o 'clippingenabled) (vlax-get o 'underlayvisibility))"
      "(0 100 0 -1 1 1)" "(0 100 0 -1 0 -1)")
     ("(at \"1\" '(10.0 20.0 0.0) \"2\" \"0\") (setq o (ob)) (vlax-put o 'fade 40) (vlax-put o 'contrast 60) (vlax-put o 'monochrome -1) (vlax-put o 'underlayvisibility 0) (vlax-put o 'clippingenabled 0) (vlax-put o 'scalefactor 3.0) (gs)"
      "((10.0 20.0 0.0) 3.0 3.0 3.0 0.0 12 60 40)")
     ("(at \"1\" '(10.0 20.0 0.0) \"2\" \"0.5\") (setq o (ob)) (vlax-put o 'rotation 0.5) (vlax-put o 'itemname \"2\") (vlax-put o 'width 5.0) (g 41)" "0.3515" "0.4276")
     ;; 1 for true, too
     ("(at \"1\" '(10.0 20.0 0.0) \"2\" \"0\") (vlax-put (ob) 'clippingenabled 0) (vlax-put (ob) 'clippingenabled 1) (g 280)" "11")
     ;; what AutoCAD refuses
     ("(at \"1\" '(10.0 20.0 0.0) \"2\" \"0\") (mapcar '(lambda (p) (vl-catch-all-error-p (vl-catch-all-apply 'vlax-put (cons (ob) p)))) '((fade 101) (contrast -1) (scalefactor 0.0) (itemname \"7\") (file \"none.pdf\")))"
      "(T T T T T)" "(NIL NIL NIL NIL NIL)")
     ("(at \"1\" '(10.0 20.0 0.0) \"2\" \"0\") (vlax-invoke (ob) 'clipboundary '(12.0 21.0 16.0 23.0)) (edge)" "((12.0 23.0) (16.0 21.0))" "((12.0 21.0) (16.0 23.0))"))))

(test entmake-of-pdf-underlays
  (%underlays-give
   '(("(at \"1\" '(10.0 20.0 0.0) \"2\" \"0\") (setq r (entmake (list '(0 . \"PDFUNDERLAY\") '(100 . \"AcDbEntity\") '(100 . \"AcDbUnderlayReference\") (cons 340 (g 340)) '(10 1.0 2.0 0.0) '(11 1.0 0.5 0.0) '(11 3.0 1.5 0.0))) e (entlast))
        (if r (cons (gs) (edge)))" "(((1.0 2.0 0.0) 1.0 1.0 1.0 0.0 11 100 0) (1.0 1.5) (3.0 0.5))" "nil")
     ("(at \"1\" '(10.0 20.0 0.0) \"2\" \"0\") (setq r (entmake (list '(0 . \"PDFREFERENCE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbUnderlayReference\") (cons 340 (g 340)) '(10 1.0 2.0 0.0) '(41 . 3.0))) e (entlast))
        (if r (list (gs) (g 340)))" "nil" "(((0.0 0.0 0.0) 1.0 1.0 1.0 0.0 11 100 0) NIL)")
     ("(entmake '((0 . \"PDFUNDERLAY\") (100 . \"AcDbEntity\") (100 . \"AcDbUnderlayReference\") (10 1.0 2.0 0.0)))" "nil"))))
