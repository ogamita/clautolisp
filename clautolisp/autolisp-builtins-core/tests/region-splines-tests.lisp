;;;; region-splines-tests.lisp -- Regions with splines as edges. The numbers are those of AutoCAD 2022:
;;;; probes/sunset/probe-region-splines.lsp and -2.lsp.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter *spline-region-prelude*
  "(vl-load-com) (setvar \"OSMODE\" 0) (setvar \"CMDECHO\" 0) (setvar \"DIMZIN\" 0) (setvar \"LUNITS\" 2) (command \"_.ZOOM\" \"_W\" '(-20.0 -20.0) '(60.0 60.0))
   (defun sp (l w / n k i) (setq n (length l) k '(0.0 0.0 0.0 0.0) i 1)
     (repeat (- n 4) (setq k (cons (float i) k) i (1+ i))) (repeat 4 (setq k (cons (float i) k)))
     (entmake (append (list '(0 . \"SPLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbSpline\") '(210 0.0 0.0 1.0) (cons 70 (+ 8 (if (equal (car l) (last l)) 1 0) (if w 4 0))) '(71 . 3) (cons 72 (+ n 4)) (cons 73 n) '(74 . 0))
       (mapcar '(lambda (x) (cons 40 x)) (reverse k)) (if w (mapcar '(lambda (x) (cons 41 x)) w)) (mapcar '(lambda (x) (cons 10 x)) l))) (entlast))
   (setq leaf '((0.0 0.0 0.0) (4.0 -2.0 0.0) (9.0 0.0 0.0) (10.0 5.0 0.0) (5.0 8.0 0.0) (0.0 5.0 0.0) (0.0 0.0 0.0))
         hill '((0.0 0.0 0.0) (2.0 5.0 0.0) (6.0 6.0 0.0) (9.0 4.0 0.0) (10.0 0.0 0.0)))
   (defun ln (a b) (entmake (list '(0 . \"LINE\") (cons 10 a) (cons 11 b))) (entlast))
   (defun ci (x y r) (entmake (list '(0 . \"CIRCLE\") (list 10 x y 0.0) (cons 40 r))) (entlast))
   (defun bx (x y x2 y2) (entmake (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") '(90 . 4) '(70 . 1) (list 10 x y) (list 10 x2 y) (list 10 x2 y2) (list 10 x y2))) (entlast))
   (defun rg (l) (apply 'command (append (list \"_.REGION\") l (list \"\"))) (entlast))
   (defun all (/ e l) (setq e (entnext)) (while e (setq l (cons e l) e (entnext e))) (reverse l))
   (defun kind (e) (cdr (assoc 0 (entget e))))
   (defun long (e) (vlax-curve-getdistatparam e (vlax-curve-getendparam e)))
   (defun points (e) (length (vl-remove-if-not '(lambda (x) (= 10 (car x))) (entget e))))
   (defun show () (mapcar '(lambda (e / o) (setq o (vlax-ename->vla-object e))
      (cond ((= \"REGION\" (kind e)) (list (kind e) (rtos (vla-get-area o) 2 4) (rtos (vla-get-perimeter o) 2 4)))
            ((wcmatch (kind e) \"*SURFACE\") (command \"_.AREA\" \"_O\" e) (list (kind e) (rtos (getvar \"AREA\") 2 4) (rtos (getvar \"PERIMETER\") 2 4)))
            (T (list (kind e) (rtos (long e) 2 4) (points e))))) (all)))
   (defun pieces () (foreach e (all) (if (= \"REGION\" (kind e)) (command \"_.EXPLODE\" e \"\"))) (show)) ")

(defun %spline-regions-as (dialect source expected)
  "What there is after SOURCE: ((KIND NUMBER NUMBER) ...) in any order, a region or a surface with its area and perimeter, a curve with its
length and the number of its points."
  (let* ((*read-eval* nil) (*read-default-float-format* 'double-float)
         (text (%activex-print dialect (concatenate 'string *spline-region-prelude* source)))
         (got (let ((read (read-from-string text))) (if (listp read) (copy-list read) '()))))
    (flet ((value (x) (if (stringp x) (read-from-string x) x)))
      (is (and (= (length got) (length expected))
               (loop for (kind a b) in expected
                     for found = (find-if (lambda (entry)
                                            (and (string= kind (first entry)) (< (abs (- a (value (second entry)))) (* 1d-3 a)) (< (abs (- b (value (third entry)))) (* 1d-3 b))))
                                          got)
                     always (and found (setf got (remove found got :count 1 :test #'eq) found t))))
          "~A: ~A~%gives ~A, not ~S" dialect source text expected))))

(defun %spline-regions-give (dialects &rest cases)
  (dolist (dialect dialects) (loop for (source expected) in cases do (%spline-regions-as dialect source expected))))

(test regions-of-splines
  (%spline-regions-give '(:autocad-2022)
   '("(rg (list (sp leaf nil))) (show)" (("REGION" 57.6235d0 27.5128d0)))
   ;; the pieces are the splines that were there
   '("(rg (list (sp leaf nil))) (pieces)" (("SPLINE" 27.513d0 7)))
   '("(rg (list (sp leaf '(1.0 2.0 1.0 0.5 1.0 3.0 1.0)))) (show)" (("REGION" 58.7845d0 27.6188d0)))
   '("(rg (list (sp leaf '(1.0 2.0 1.0 0.5 1.0 3.0 1.0)))) (pieces)" (("SPLINE" 27.6222d0 7)))
   '("(rg (list (sp hill nil) (ln '(0.0 0.0 0.0) '(10.0 0.0 0.0)))) (show)" (("REGION" 38.475d0 25.7059d0)))
   '("(rg (list (sp hill nil) (ln '(0.0 0.0 0.0) '(0.0 -3.0 0.0)) (ln '(0.0 -3.0 0.0) '(10.0 -3.0 0.0)) (ln '(10.0 -3.0 0.0) '(10.0 0.0 0.0)))) (pieces)"
     (("LINE" 3d0 1) ("LINE" 3d0 1) ("LINE" 10d0 1) ("SPLINE" 15.7061d0 5)))
   '("(rg (list (sp hill nil) (sp (mapcar '(lambda (p) (list (car p) (* -0.5 (cadr p)) 0.0)) hill) nil))) (show)" (("REGION" 57.7122d0 27.6072d0)))
   '("(rg (list (sp (mapcar '(lambda (p) (list (car p) (* 0.6 (cadr p)) (* 0.8 (cadr p)))) leaf) nil))) (show)" (("REGION" 57.6235d0 27.5128d0)))
   ;; no region: open, crossing itself, not in a plane
   '("(rg (list (sp hill nil))) (show)" (("SPLINE" 15.7061d0 5)))
   '("(rg (list (sp '((0.0 0.0 0.0) (10.0 8.0 0.0) (10.0 -4.0 0.0) (0.0 8.0 0.0) (0.0 0.0 0.0)) nil))) (show)" (("SPLINE" 23.7428d0 5)))
   '("(rg (list (sp '((0.0 0.0 0.0) (4.0 -2.0 1.0) (9.0 0.0 0.0) (10.0 5.0 3.0) (0.0 5.0 0.0) (0.0 0.0 0.0)) nil))) (show)" (("SPLINE" 24.0088d0 6)))
   '("(setq a (sp leaf nil)) (setvar \"DELOBJ\" 0) (rg (list a)) (show)" (("SPLINE" 27.513d0 7) ("REGION" 57.6235d0 27.5128d0)))))

(test regions-of-splines-put-together
  (flet ((case-of (command other what)
           (list (format nil "(setq a (rg (list (sp leaf nil))) b (rg (list ~A))) (command ~S a ~A b \"\") (pieces)" other command (if (string= command "_.SUBTRACT") "\"\"" "")) what)))
    (%spline-regions-give '(:autocad-2022)
     (case-of "_.UNION" "(bx 5.0 -5.0 20.0 3.0)" '(("LINE" 10.6808d0 1) ("LINE" 15d0 1) ("LINE" 3.9265d0 1) ("LINE" 8d0 1) ("SPLINE" 15.948d0 6) ("SPLINE" 5.192d0 4)))
     (case-of "_.UNION" "(ci 5.0 8.0 3.0)" '(("ARC" 13.3324d0 1) ("SPLINE" 15.5418d0 6) ("SPLINE" 6.9946d0 4)))
     (case-of "_.SUBTRACT" "(bx 5.0 -5.0 20.0 3.0)" '(("LINE" 4.0735d0 1) ("LINE" 4.3192d0 1) ("SPLINE" 15.948d0 6) ("SPLINE" 5.192d0 4)))
     (case-of "_.SUBTRACT" "(ci 5.0 3.0 1.0)" '(("CIRCLE" 6.2832d0 1) ("SPLINE" 27.513d0 7)))
     (case-of "_.INTERSECT" "(ci 5.0 8.0 3.0)" '(("ARC" 5.5172d0 1) ("SPLINE" 4.9765d0 5)))
     (case-of "_.INTERSECT" "(sp (mapcar '(lambda (p) (list (+ 5.0 (car p)) (+ 2.0 (cadr p)) 0.0)) leaf) nil)"
              '(("SPLINE" 3.6339d0 4) ("SPLINE" 4.9103d0 4) ("SPLINE" 7.6308d0 5)))
     '("(setq a (rg (list (sp leaf nil))) b (rg (list (ci 5.0 8.0 3.0)))) (command \"_.SUBTRACT\" a \"\" b \"\") (show)" (("REGION" 51.7257d0 28.0535d0)))
     '("(setq a (rg (list (sp leaf nil))) b (rg (list (sp (mapcar '(lambda (p) (list (+ 5.0 (car p)) (+ 2.0 (cadr p)) 0.0)) leaf) nil)))) (command \"_.UNION\" a b \"\") (show)"
       (("REGION" 96.6926d0 38.8507d0))))))

(test smooth-splines-stay-cut-where-they-begin
  (flet ((case-of (command y radius what)
           (list (format nil "(setq a (rg (list (sp '((5.0 0.0 0.0) (10.0 0.0 0.0) (12.0 5.0 0.0) (5.0 9.0 0.0) (-2.0 5.0 0.0) (0.0 0.0 0.0) (5.0 0.0 0.0)) nil)))
                                    b (rg (list (ci 5.0 ~A ~A)))) (command ~S a ~A b \"\") (pieces)" y radius command (if (string= command "_.SUBTRACT") "\"\"" "")) what)))
    (%spline-regions-give '(:autocad-2022)
     (case-of "_.UNION" "7.5" "2.0" '(("ARC" 6.5895d0 1) ("SPLINE" 12.8867d0 5) ("SPLINE" 12.8867d0 5)))
     (case-of "_.SUBTRACT" "7.5" "2.0" '(("ARC" 5.9769d0 1) ("SPLINE" 12.8867d0 5) ("SPLINE" 12.8867d0 5)))
     (case-of "_.UNION" "0.0" "1.0" '(("ARC" 3.2141d0 1) ("SPLINE" 27.8287d0 7)))
     (case-of "_.SUBTRACT" "0.0" "1.0" '(("ARC" 3.0691d0 1) ("SPLINE" 27.8287d0 7))))
    ;; BricsCAD V25 goes on there, with 9 points; here 10
    (%spline-regions-give '(:bricscad-v25)
     (case-of "_.UNION" "7.5" "2.0" '(("ARC" 6.5895d0 1) ("SPLINE" 25.7735d0 10)))
     (case-of "_.SUBTRACT" "0.0" "1.0" '(("ARC" 3.0691d0 1) ("SPLINE" 27.8287d0 7))))))

(test surfaces-and-boundaries-of-splines
  (%spline-regions-give '(:autocad-2022)
   '("(command \"_.CONVTOSURFACE\" (rg (list (sp leaf nil))) \"\") (show)" (("PLANESURFACE" 57.6235d0 27.5128d0)))
   '("(command \"_.SCALE\" (rg (list (sp leaf nil))) \"\" '(0.0 0.0 0.0) 2.0) (show)" (("REGION" 230.494d0 55.0256d0)))
   '("(sp leaf nil) (command \"_.-BOUNDARY\" '(5.0 3.0 0.0) \"\" \"_Y\") (show)" (("SPLINE" 27.513d0 7) ("REGION" 57.6235d0 27.5128d0)))
   '("(sp leaf nil) (ci 5.0 3.0 1.0) (command \"_.-BOUNDARY\" '(5.0 5.0 0.0) \"\" \"_Y\") (show)"
     (("SPLINE" 27.513d0 7) ("CIRCLE" 6.2832d0 1) ("REGION" 57.6235d0 27.5128d0) ("REGION" 3.1416d0 6.2832d0)))
   '("(sp leaf nil) (ci 5.0 3.0 1.0) (command \"_.-BOUNDARY\" '(5.0 5.0 0.0) \"\" \"_N\") (show)" (("SPLINE" 27.513d0 7) ("CIRCLE" 6.2832d0 1)))
   '("(sp leaf nil) (ln '(-5.0 3.0 0.0) '(15.0 3.0 0.0)) (command \"_.-BOUNDARY\" '(5.0 1.0 0.0) \"\" \"_Y\") (show)"
     (("SPLINE" 27.513d0 7) ("LINE" 20d0 1) ("REGION" 31.4562d0 23.535d0)))
   '("(command \"_.PLANESURF\" \"_O\" (sp leaf nil) \"\") (show)" (("SPLINE" 27.513d0 7) ("PLANESURFACE" 57.6235d0 27.5128d0)))
   '("(command \"_.SURFPATCH\" \"_CU\" (sp leaf nil) \"\" \"\") (show)" (("SPLINE" 27.513d0 7) ("SURFACE" 57.6235d0 27.5128d0)))))
