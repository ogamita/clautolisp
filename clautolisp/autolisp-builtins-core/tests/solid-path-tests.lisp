;;;; solid-path-tests.lisp -- Solids along a path: SWEEP, the option Path of EXTRUDE, AddExtrudedSolidAlongPath, POLYSOLID.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter *path-prelude*
  "(setvar \"OSMODE\" 0) (setvar \"CMDECHO\" 0) (setvar \"DIMZIN\" 0) (setvar \"LUNITS\" 2) (setvar \"DELOBJ\" 3)
   (setvar \"PSOLWIDTH\" 2.0) (setvar \"PSOLHEIGHT\" 5.0)
   (defun f (l) (mapcar 'float l))
   (defun li (a b) (entmake (list '(0 . \"LINE\") (cons 10 (f a)) (cons 11 (f b)))) (entlast))
   (defun ci (c r / m) (entmake (list '(0 . \"CIRCLE\") (cons 10 (f c)) (cons 40 (float r)))) (entlast))
   (defun pl (z l) (entmake (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length (vl-remove-if '(lambda (x) (= 42 (car x))) l))) (cons 70 z)) l)) (entlast))
   (defun re (x y w h) (pl 1 (mapcar '(lambda (p) (cons 10 (f p))) (list (list x y) (list (+ x w) y) (list (+ x w) (+ y h)) (list x (+ y h))))))
   (defun po (z l / e) (entmake (list '(0 . \"POLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDb3dPolyline\") '(66 . 1) '(10 0.0 0.0 0.0) (cons 70 (+ 8 z))))
     (foreach p l (entmake (list '(0 . \"VERTEX\") '(100 . \"AcDbEntity\") '(100 . \"AcDbVertex\") '(100 . \"AcDb3dPolylineVertex\") (cons 10 (f p)) '(70 . 32)))) (entmake '((0 . \"SEQEND\"))) (setq e (entlast)))
   (defun num (x) (rtos x 2 3))
   (defun box (e / lo hi) (vla-getboundingbox (vlax-ename->vla-object e) 'lo 'hi)
     (mapcar '(lambda (v) (mapcar 'num (vlax-safearray->list v))) (list lo hi)))
   (defun vol (e) (num (vla-get-volume (vlax-ename->vla-object e))))
   (defun solids (/ e r) (setq e (entnext)) (while e (if (= \"3DSOLID\" (cdr (assoc 0 (entget e)))) (setq r (cons e r))) (setq e (entnext e))) (reverse r))
   (defun vols () (mapcar 'vol (solids)))
   (defun kinds (/ e r) (setq e (entnext)) (while e (setq r (cons (cdr (assoc 0 (entget e))) r) e (entnext e))) (reverse r))
   (defun ex (a b) (command \"_.EXTRUDE\" a \"\" \"_P\" b))
   (defun sw (a b) (command \"_.SWEEP\" a \"\" b)) ")

(defun %along-path (dialect source) (%activex-print dialect (concatenate 'string *path-prelude* source)))

(defun %along-paths (source autocad &optional (bricscad autocad))
  (is (equal autocad (%along-path :autocad-2022 source)) "AutoCAD: ~A" source)
  (is (string-equal bricscad (%along-path :bricscad-v27 source)) "BricsCAD: ~A" source))

(test walls-of-polysolid
  ;; one side; the path in the middle, at the left or at the right edge
  (loop for (side low high) in '(("_C" "-1.000" "1.000") ("_L" "-2.000" "0.000") ("_R" "0.000" "2.000"))
        do (%along-paths (format nil "(command \"_.POLYSOLID\" \"_J\" ~S '(0.0 0.0) '(10.0 0.0) \"\") (if (/= 0 (getvar \"CMDACTIVE\")) (command \"\")) (list (vols) (box (entlast)))" side)
                         (format nil "((\"100.000\") ((\"0.000\" ~S \"0.000\") (\"10.000\" ~S \"5.000\")))" low high)))
  ;; a corner: one solid on AutoCAD, one of each side on BricsCAD
  (%along-paths "(command \"_.POLYSOLID\" '(0.0 0.0) '(10.0 0.0) '(10.0 10.0) \"\") (if (/= 0 (getvar \"CMDACTIVE\")) (command \"\")) (vols)"
                "(\"200.000\")" "(\"100.000\" \"100.000\")")
  ;; sides in line are one, a side that crosses is not taken
  (%along-paths "(command \"_.POLYSOLID\" '(0.0 0.0) '(4.0 0.0) '(10.0 0.0) \"\") (if (/= 0 (getvar \"CMDACTIVE\")) (command \"\")) (vols)" "(\"100.000\")")
  (%along-paths "(command \"_.POLYSOLID\" '(0.0 0.0) '(10.0 0.0) \"\") (if (/= 0 (getvar \"CMDACTIVE\")) (command 7.0)) (list (vols) (num (getvar \"PSOLHEIGHT\")))"
                "((\"100.000\") \"5.000\")" "((\"140.000\") \"7.000\")")
  (%along-paths "(command \"_.POLYSOLID\" \"_H\" 3.0 \"_W\" 1.0 '(0.0 0.0) '(10.0 0.0) \"\") (if (/= 0 (getvar \"CMDACTIVE\")) (command \"\")) (list (vols) (num (getvar \"PSOLHEIGHT\")) (num (getvar \"PSOLWIDTH\")))"
                "((\"30.000\") \"3.000\" \"1.000\")"))

(test polysolid-of-an-object
  (let ((end " (if (/= 0 (getvar \"CMDACTIVE\")) (command \"\")) (list (kinds) (vols))"))
    (flet ((both (source autocad &optional (bricscad autocad)) (%along-paths (concatenate 'string source end) autocad bricscad)))
      (both "(setq e (ci '(0 0 0) 5)) (command \"_.POLYSOLID\" \"\" e)" (format nil "((\"3DSOLID\") (\"~,3F\"))" (* 100 pi)))
      (both "(setq e (li '(0 0 0) '(10 0 0))) (setvar \"DELOBJ\" 0) (command \"_.POLYSOLID\" \"\" e)" "((\"LINE\" \"3DSOLID\") (\"100.000\"))")
      ;; the walls of a square ring
      (both "(setq e (re 0 0 10 10)) (command \"_.POLYSOLID\" \"\" e)" "((\"3DSOLID\") (\"400.000\"))"
            "((\"3DSOLID\" \"3DSOLID\" \"3DSOLID\" \"3DSOLID\") (\"100.000\" \"100.000\" \"100.000\" \"100.000\"))")
      ;; one that is too wide for its arc makes none and stays
      (both "(setq e (ci '(0 0 0) 0.5)) (command \"_.POLYSOLID\" \"\" e)" "((\"CIRCLE\") nil)"))))

(test extrude-along-a-path
  ;; the outline stays where it is and the path comes to it
  (%along-paths "(ex (re 0 0 4 6) (po 0 '((50 0 0) (50 0 10) (60 0 20)))) (length (solids))" "1")
  (%along-paths "(ex (re 0 0 4 6) (li '(2 3 0) '(2 3 10))) (list (vols) (box (entlast)))" "((\"240.000\") ((\"0.000\" \"0.000\" \"0.000\") (\"4.000\" \"6.000\" \"10.000\")))")
  ;; around a corner, and taken from its other end
  (dolist (points '("(0 0 0) (0 0 20) (20 0 20)" "(20 0 20) (0 0 20) (0 0 0)"))
    (%along-paths (format nil "(ex (ci '(0 0 0) 2) (po 0 '(~A))) (vols)" points) (format nil "(\"~,3F\")" (* 160 pi))))
  (%along-paths "(ex (ci '(0 0 0) 1) (progn (entmake '((0 . \"CIRCLE\") (10 10.0 0.0 0.0) (40 . 10.0) (210 0.0 -1.0 0.0))) (entlast))) (list (vols) (box (entlast)))"
                (format nil "((\"~,3F\") ((\"-1.000\" \"-1.000\" \"-11.000\") (\"21.000\" \"1.000\" \"11.000\")))" (* 20 pi pi)))
  ;; a path in the plane of the outline makes nothing, and all stays
  (%along-paths "(ex (re 0 0 4 6) (li '(0 0 0) '(10 0 0))) (kinds)" "(\"LWPOLYLINE\" \"LINE\")")
  ;; the path goes on AutoCAD, as DELOBJ says
  (%along-paths "(setvar \"DELOBJ\" 1) (ex (re 0 0 4 6) (li '(2 3 0) '(2 3 10))) (kinds)" "(\"LINE\" \"3DSOLID\")")
  (%along-paths "(ex (re 0 0 4 6) (li '(2 3 0) '(2 3 10))) (kinds)" "(\"3DSOLID\")"))

(test the-method-extrudes-along-a-path
  (%along-paths "(setq r (vla-addregion ms (vlax-safearray-fill (vlax-make-safearray 9 '(0 . 0)) (list (vlax-ename->vla-object (re 0 0 4 6))))) r (vlax-safearray-get-element (vlax-variant-value r) 0)
                 o (vla-addextrudedsolidalongpath ms r (vlax-ename->vla-object (li '(2 3 0) '(2 3 10))))) (list (vols) (length (kinds)))"
                "((\"240.000\") 4)"))

(test sweep-puts-the-outline-on-the-path
  (%along-paths "(sw (ci '(50 0 0) 2) (li '(0 0 0) '(10 0 0))) (list (vols) (box (entlast)) (kinds))"
                (format nil "((\"~,3F\") ((\"0.000\" \"-2.000\" \"-2.000\") (\"10.000\" \"2.000\" \"2.000\")) (\"3DSOLID\"))" (* 40 pi)))
  ;; the outline is turned: its x to the left of the path here; its centre is no centroid on AutoCAD
  (%along-paths "(sw (re 50 0 4 8) (li '(0 0 0) '(10 0 0))) (box (entlast))"
                "((\"0.000\" \"-1.895\" \"-3.789\") (\"10.000\" \"2.105\" \"4.211\"))" "((\"0.000\" \"-2.000\" \"-4.000\") (\"10.000\" \"2.000\" \"4.000\"))")
  ;; the middle of an L on AutoCAD: the mean of twenty points along it
  (%along-paths "(sw (pl 1 '((10 50.0 0.0) (10 56.0 0.0) (10 56.0 1.0) (10 51.0 1.0) (10 51.0 4.0) (10 50.0 4.0))) (li '(0 0 0) '(0 10 0))) (box (entlast))"
                "((\"-2.132\" \"0.000\" \"-2.816\") (\"3.868\" \"10.000\" \"1.184\"))" "((\"-3.833\" \"0.000\" \"-1.167\") (\"2.167\" \"10.000\" \"2.833\"))")
  (%along-paths "(command \"_.SWEEP\" (re 50 0 4 8) \"\" \"_B\" '(50.0 0.0 0.0) (li '(0 0 0) '(0 0 10))) (box (entlast))"
                "((\"0.000\" \"0.000\" \"0.000\") (\"4.000\" \"8.000\" \"10.000\"))")
  ;; not turned
  (%along-paths "(command \"_.SWEEP\" (re 0 0 4 4) \"\" \"_A\" \"_N\" (li '(2 2 0) '(12 2 10))) (list (vols) (box (entlast)))"
                "((\"160.000\") ((\"0.000\" \"0.000\" \"0.000\") (\"14.000\" \"4.000\" \"10.000\")))")
  ;; a pipe with a corner, and a ring
  (%along-paths "(sw (ci '(50 0 0) 1) (po 0 '((0 0 0) (10 0 0) (10 10 0)))) (vols)" (format nil "(\"~,3F\")" (* 20 pi)))
  (%along-paths "(sw (ci '(50 0 0) 1) (ci '(0 0 0) 10)) (vols)" (format nil "(\"~,3F\")" (* 20 pi pi)))
  ;; what is not supported leaves all as it is
  (%along-paths "(command \"_.SWEEP\" (ci '(50 0 0) 1) \"\" \"_T\" \"_B\" (li '(0 0 0) '(10 0 0))) (command) (kinds)" "(\"CIRCLE\" \"LINE\")"))

(test solids-along-paths-are-closed
  (uiop:with-temporary-file (:pathname file :type "stl")
    (dolist (source '("(sw (ci '(50 0 0) 1) (po 0 '((0 0 0) (10 0 0) (10 10 0) (10 10 10))))"
                      "(sw (re 50 0 2 1) (po 1 '((0 0 0) (10 0 0) (10 10 0) (0 10 0))))"
                      "(ex (re 0 0 4 6) (po 0 '((2 3 0) (2 3 10) (12 3 20))))"
                      "(command \"_.POLYSOLID\" \"\" (pl 0 '((10 0.0 0.0) (10 10.0 0.0) (42 . 1.0) (10 10.0 12.0) (10 0.0 12.0))) \"\")"))
      (dolist (dialect '(:autocad-2022 :bricscad-v27))
        (%along-path dialect (format nil "~A (setq e (last (solids))) (command \"_.MOVE\" e \"\" '(0.0 0.0 0.0) '(50.0 50.0 50.0)) (command \"_.STLOUT\" e \"\" \"_N\" ~S)" source (%lisp-path file)))
        (let ((triangles (%stl-triangles file)))
          (is (< 11 (length triangles)) "~A ~A" dialect source)
          (is (zerop (%open-sides triangles)) "~A ~A is open" dialect source))))))

(test solids-along-paths-warn-where-the-products-differ
  (flet ((warned (source) (search "[solid]" (princ-to-string (nth-value 1 (%rules-run :autocad-2022 (concatenate 'string "(vl-load-com) " *path-prelude* source)))))))
    (is (warned "(sw (re 50 0 4 8) (li '(0 0 0) '(10 0 0)))"))
    (is (not (warned "(sw (ci '(50 0 0) 2) (li '(0 0 0) '(10 0 0)))")))
    (is (warned "(command \"_.POLYSOLID\" '(0.0 0.0) '(10.0 0.0) '(10.0 10.0) \"\")"))
    (is (not (warned "(command \"_.POLYSOLID\" '(0.0 0.0) '(10.0 0.0) \"\")")))))
