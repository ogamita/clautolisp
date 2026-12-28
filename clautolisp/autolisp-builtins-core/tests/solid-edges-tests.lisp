;;;; solid-edges-tests.lisp -- edges and faces of solids (probe-solid-edges, -2, -3 and -4, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +solid-edges+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(defun all (/ e l) (setq e (entnext)) (while e (setq l (cons e l) e (entnext e))) (reverse l))
(defun new () (foreach e (all) (if (entget e) (entdel e))))
(defun box () (new) (command \"_.BOX\" '(0.0 0.0 0.0) '(20.0 10.0 5.0)))
(defun hole ( / b) (box) (setq b (entlast)) (command \"_.CYLINDER\" '(10.0 5.0 0.0) 2.0 5.0) (command \"_.SUBTRACT\" b \"\" (entlast) \"\"))
(defun ends (s) (while (wcmatch s \"*.*0\") (setq s (substr s 1 (1- (strlen s))))) (if (wcmatch s \"*`.\") (substr s 1 (1- (strlen s))) s))
(defun one (x) (ends (rtos (if (< (abs x) 0.004) 0.0 x) 2 2)))
(defun at (p) (strcat (one (car p)) \",\" (one (cadr p)) \",\" (one (caddr p))))
(defun what (e / o a b) (setq o (vlax-ename->vla-object e)) (vla-getboundingbox o 'a 'b)
  (strcat (cdr (assoc 0 (entget e))) \" \" (cond ((vlax-property-available-p o 'Volume) (rtos (vla-get-volume o) 2 2)) ((vlax-property-available-p o 'Area) (rtos (vla-get-area o) 2 2)) (T \"-\"))
    \" \" (at (vlax-safearray->list a)) \" \" (at (vlax-safearray->list b))))
(defun do (l) (apply 'command l) (cons (logand 3 (getvar \"CMDACTIVE\")) (mapcar 'what (all))))
(defun mid ( / o) (setq o (vlax-ename->vla-object (entlast))) (vlax-safearray->list (vlax-variant-value (vla-get-centroid o))))
(defun base (l) (do l) (mapcar '(lambda (x) (rtos x 2 3)) (mid)))
(defun wedge () (new) (command \"_.WEDGE\" '(0.0 0.0 0.0) '(20.0 10.0 5.0)))
(defun bow () (box) (command \"_.FILLET\" '(20.0 0.0 2.5) 2.0 \"\"))
(defun boxes (l / m n) (new) (foreach n l (command \"_.BOX\" (list (* 10.0 n) 0.0 0.0) (list (+ n (* 10.0 n)) 1.0 1.0)) (setq m (cons (entlast) m)))
  (command \"_.UNION\") (foreach n (reverse m) (command n)) (command \"\") (command \"_.SOLIDEDIT\" \"_B\" \"_P\" (last m) \"\" \"\") (mapcar '(lambda (e) (one (vla-get-volume (vlax-ename->vla-object e)))) (all)))
(command \"_.ZOOM\" \"_W\" '(-5.0 -15.0 0.0) '(35.0 25.0 0.0))
"
  "DO runs a command on a solid and gives CMDACTIVE and what is there: volume or area, and the box; BASE where the middle is then.")

(defun %solid-edges-give (cases)
  "Each case: a source, the value on AutoCAD, and that on BricsCAD where it is another one; :OTHER: that product is not followed or lacks it."
  (loop for (source autocad bricscad) in cases
        do (loop for (dialect value) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,(or bricscad autocad)))
                 for result = (unless (eq :other value) (%dialect-print dialect (concatenate 'string +solid-edges+ "(progn " source ")")))
                 unless (eq :other value) do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test an-edge-of-a-solid-is-rounded
  ;; FILLET: three edges of a corner leave a part of a ball
  (%solid-edges-give
   '(("(progn (box) (do (list \"_.FILLET\" '(10.0 0.0 5.0) 1.0 \"\")))"
      "(0 \"3DSOLID 995.71 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.FILLET\" '(20.0 0.0 2.5) 2.0 \"\")))"
      "(0 \"3DSOLID 995.71 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.FILLET\" '(10.0 0.0 5.0) 1.0 '(20.0 0.0 2.5) \"\")))"
      "(0 \"3DSOLID 994.73 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.FILLET\" '(10.0 0.0 5.0) 1.0 '(20.0 0.0 2.5) '(20.0 5.0 5.0) \"\")))"
      "(0 \"3DSOLID 992.66 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.FILLET\" '(10.0 0.0 5.0) 6.0 \"\")))"
      "(0 \"3DSOLID 854.44 0,0,0 20,10,5\")")
     ("(progn (hole) (do (list \"_.FILLET\" '(12.0 5.0 5.0) 1.0 \"\")))"
      "(0 \"3DSOLID 934.17 0,0,0 20,10,5\")")
     ;; it goes on smoothly into the round one: the tool goes straight on and meets it in a curve
     ("(progn (box) (command \"_.FILLET\" '(20.0 0.0 2.5) 2.0 \"\") (do (list \"_.FILLET\" '(10.0 0.0 5.0) 1.0 \"\")))"
      "(0 \"3DSOLID 991.67 0,0,0 20,10,5\")")
     ("(progn (box) (command \"_.BOX\" '(0.0 0.0 5.0) '(10.0 10.0 9.0)) (command \"_.UNION\" \"_ALL\" \"\") (do (list \"_.FILLET\" '(10.0 5.0 5.0) 1.0 \"\")))"
      "(0 \"3DSOLID 1402.15 0,0,0 20,10,9\")")
     ("(progn (new) (command \"_.CYLINDER\" '(0.0 0.0 0.0) 5.0 8.0) (do (list \"_.FILLET\" '(5.0 0.0 8.0) 1.0 \"\")))"
      "(0 \"3DSOLID 621.88 -5,-5,0 5,5,8\")"))))

(test an-edge-of-a-solid-is-cut-off
  ;; CHAMFER: the base side is one of the two, Next the other one
  (%solid-edges-give
   '(("(progn (box) (do (list \"_.CHAMFER\" '(10.0 0.0 5.0) \"\" 1.0 2.0 '(10.0 0.0 5.0) \"\")))"
      "(0 \"3DSOLID 980.00 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.CHAMFER\" '(10.0 0.0 5.0) \"_N\" \"\" 1.0 2.0 '(10.0 0.0 5.0) \"\")))"
      "(0 \"3DSOLID 980.00 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.CHAMFER\" '(10.0 0.0 5.0) \"\" 1.0 1.0 \"_L\" '(10.0 0.0 5.0) \"\")))"
      "(0 \"3DSOLID 976.33 0,0,0 20,10,5\")")
     ("(progn (new) (command \"_.CYLINDER\" '(0.0 0.0 0.0) 5.0 8.0) (do (list \"_.CHAMFER\" '(5.0 0.0 8.0) \"\" 1.0 1.0 '(5.0 0.0 8.0) \"\")))"
      "(0 \"3DSOLID 613.66 -5,-5,0 5,5,8\")"))))

(test a-ball-larger-than-a-side
  ;; A ball larger than a side rolls on the far edge of that side
  (%solid-edges-give
   '(("(progn (box) (do (list \"_.FILLET\" '(10.0 0.0 5.0) 8.0 \"\")))"
      "(0 \"3DSOLID 795.19 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.FILLET\" '(10.0 0.0 5.0) 11.0 \"\")))"
      "(0 \"3DSOLID 727.45 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.FILLET\" '(20.0 0.0 2.5) 12.0 \"\")))"
      "(0 \"3DSOLID 854.44 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.CHAMFER\" '(10.0 0.0 5.0) \"\" 1.0 6.0 '(10.0 0.0 5.0) \"\")))"
      "(0 \"3DSOLID 940.00 0,0,0 20,10,5\")"))))

(test beside-a-bow
  ;; An edge that ends at a rounded one: the tool goes straight on; Chain takes both
  (%solid-edges-give
   '(("(progn (bow) (do (list \"_.CHAMFER\" '(10.0 0.0 5.0) \"\" 1.0 1.0 '(10.0 0.0 5.0) \"\")))"
      "(0 \"3DSOLID 986.20 0,0,0 20,10,5\")")
     ("(progn (bow) (do (list \"_.CHAMFER\" '(10.0 0.0 5.0) \"_N\" \"\" 1.0 1.0 \"_L\" '(10.0 0.0 5.0) \"\")))"
      "(0 \"3DSOLID 967.40 0,0,0 20,10,5\")")
     ("(progn (bow) (do (list \"_.FILLET\" '(10.0 0.0 5.0) 1.0 \"_C\" '(10.0 0.0 5.0) \"\")))"
      "(0 \"3DSOLID 989.53 0,0,0 20,10,5\")")
     ("(progn (bow) (do (list \"_.FILLET\" '(19.4142 0.5858 5.0) 1.0 \"\")))"
      "(0 \"3DSOLID 995.71 0,0,0 20,10,5\")"
      "(0 \"3DSOLID 989.53 0,0,0 20,10,5\")"))))

(test the-first-side-of-an-edge
  ;; The side that has the first distance
  (%solid-edges-give
   '(("(progn (box) (base (list \"_.CHAMFER\" '(10.0 0.0 5.0) \"\" 1.0 2.0 '(10.0 0.0 5.0) \"\")))"
      "(\"10.000\" \"5.088\" \"2.456\")")
     ("(progn (box) (base (list \"_.CHAMFER\" '(20.0 0.0 2.5) \"\" 1.0 2.0 '(20.0 0.0 2.5) \"\")))"
      "(\"9.953\" \"5.023\" \"2.500\")")
     ("(progn (box) (base (list \"_.CHAMFER\" '(0.0 0.0 2.5) \"\" 1.0 2.0 '(0.0 0.0 2.5) \"\")))"
      "(\"10.047\" \"5.023\" \"2.500\")")
     ("(progn (box) (base (list \"_.CHAMFER\" '(0.0 10.0 2.5) \"\" 1.0 2.0 '(0.0 10.0 2.5) \"\")))"
      "(\"10.049\" \"4.978\" \"2.500\")")
     ("(progn (box) (base (list \"_.CHAMFER\" '(0.0 5.0 0.0) \"\" 1.0 2.0 '(0.0 5.0 0.0) \"\")))"
      "(\"10.094\" \"5.000\" \"2.522\")")
     ("(progn (hole) (base (list \"_.CHAMFER\" '(10.0 0.0 5.0) \"\" 1.0 2.0 '(10.0 0.0 5.0) \"\")))"
      "(\"10.000\" \"5.094\" \"2.453\")")
     ("(progn (hole) (base (list \"_.CHAMFER\" '(12.0 5.0 5.0) \"\" 1.0 2.0 '(12.0 5.0 5.0) \"\")))"
      "(\"10.000\" \"5.000\" \"2.470\")")
     ("(progn (wedge) (base (list \"_.CHAMFER\" '(0.0 5.0 5.0) \"\" 1.0 2.0 '(0.0 5.0 5.0) \"\")))"
      "(\"6.786\" \"5.000\" \"1.611\")")
     ("(progn (wedge) (base (list \"_.CHAMFER\" '(10.0 0.0 0.0) \"\" 1.0 2.0 '(10.0 0.0 0.0) \"\")))"
      "(\"6.562\" \"5.168\" \"1.719\")"
      "(\"6.591\" \"5.167\" \"1.704\")")
     ("(progn (wedge) (base (list \"_.CHAMFER\" '(10.0 10.0 0.0) \"\" 1.0 2.0 '(10.0 10.0 0.0) \"\")))"
      "(\"6.591\" \"4.833\" \"1.704\")"))))

(test sides-taken-away
  ;; SOLIDEDIT Face Delete of rounded and cut-off edges: the sides around meet again
  (%solid-edges-give
   '(("(progn (box) (command \"_.CHAMFER\" '(10.0 0.0 5.0) \"\" 1.0 1.0 '(10.0 0.0 5.0) \"\") (do (list \"_.SOLIDEDIT\" \"_F\" \"_D\" '(10.0 0.5 4.5) \"\" \"\" \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\")")
     ("(progn (bow) (do (list \"_.SOLIDEDIT\" \"_F\" \"_D\" '(19.4142 0.5858 2.0) \"\" \"\" \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\")")
     ("(progn (box) (command \"_.FILLET\" '(10.0 0.0 5.0) 1.0 \"\") (do (list \"_.SOLIDEDIT\" \"_F\" \"_D\" '(10.0 0.2929 4.7071) \"\" \"\" \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\")")
     ("(progn (new) (command \"_.CYLINDER\" '(0.0 0.0 0.0) 5.0 8.0) (command \"_.FILLET\" '(5.0 0.0 8.0) 1.0 \"\") (do (list \"_.SOLIDEDIT\" \"_F\" \"_D\" '(4.7071 0.0 7.7071) \"\" \"\" \"\")))"
      "(0 \"3DSOLID 628.32 -5,-5,0 5,5,8\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_D\" '(10.0 5.0 5.0) \"\" \"\" \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\")")
     ("(progn (wedge) (do (list \"_.SOLIDEDIT\" \"_F\" \"_D\" '(8.0 5.0 3.0) \"\" \"\" \"\")))"
      "(0 \"3DSOLID 500.00 0,0,0 20,10,5\")"))))

(test which-part-keeps-the-name
  ;; SOLIDEDIT Separate: the last but one keeps it on AutoCAD, the first on BricsCAD
  (%solid-edges-give
   '(("(boxes '(1 2))"
      "(\"1\" \"2\")")
     ("(boxes '(2 1))"
      "(\"2\" \"1\")")
     ("(boxes '(1 2 3))"
      "(\"2\" \"1\" \"3\")"
      "(\"1\" \"3\" \"2\")")
     ("(boxes '(2 3 1))"
      "(\"3\" \"2\" \"1\")"
      "(\"2\" \"1\" \"3\")")
     ("(boxes '(1 2 3 4))"
      "(\"3\" \"1\" \"2\" \"4\")"
      "(\"1\" \"4\" \"2\" \"3\")")
     ("(boxes '(4 2 1 3))"
      "(\"1\" \"4\" \"2\" \"3\")"
      "(\"4\" \"3\" \"2\" \"1\")"))))

(test picks-with-a-name
  ;; A pick (ENAME POINT) finds the edge on BricsCAD only, as the first pick; Loop and the axes are of AutoCAD
  (%solid-edges-give
   '(("(progn (box) (do (list \"_.FILLET\" (list (entlast) '(10.0 0.0 5.0)) 1.0 \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\")"
      "(0 \"3DSOLID 995.71 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.FILLET\" '(10.0 0.0 5.0) 1.0 (list (entlast) '(20.0 0.0 2.5)))))"
      "(1 \"3DSOLID 1000.00 0,0,0 20,10,5\")"
      "(0 \"3DSOLID 995.71 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_O\" (list (entlast) '(10.0 5.0 5.0)) \"\" 1.0 \"\" \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.FILLET\" '(10.0 0.0 5.0) 1.0 \"_L\" '(10.0 0.0 5.0) \"_A\" \"\")))"
      "(0 \"3DSOLID 989.65 0,0,0 20,10,5\")"
      "(0 \"3DSOLID 995.71 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_R\" '(10.0 5.0 5.0) \"\" \"_Y\" '(20.0 0.0 0.0) '(20.0 10.0 0.0) 10.0 \"\" \"\")))"
      "(1 \"3DSOLID 1000.00 0,0,0 20,10,5\")"
      "(0 \"3DSOLID 1368.08 0,0,0 20,10,8.6\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_R\" '(10.0 5.0 5.0) \"\" '(20.0 0.0 0.0) '(20.0 10.0 0.0) 10.0 \"\" \"\")))"
      "(0 \"3DSOLID 1368.08 0,0,0 20,10,8.6\")"))))

(test the-commands-of-edges
  ;; FILLETEDGE and CHAMFEREDGE, which BricsCAD does not have, and OFFSETEDGE
  (%solid-edges-give
   '(("(progn (box) (do (list \"_.FILLETEDGE\" \"_R\" 1.0 '(10.0 0.0 5.0) '(20.0 0.0 2.5) '(20.0 5.0 5.0) \"\" \"\")))"
      "(0 \"3DSOLID 992.66 0,0,0 20,10,5\")" :other)
     ("(progn (box) (do (list \"_.FILLETEDGE\" \"_R\" 1.0 '(10.0 0.0 5.0) \"\" \"_R\" 2.0 \"\")))"
      "(0 \"3DSOLID 982.83 0,0,0 20,10,5\")" :other)
     ("(progn (box) (do (list \"_.FILLETEDGE\" \"_R\" 1.0 \"_L\" '(10.0 0.0 5.0) \"_N\" \"_A\" \"\" \"\")))"
      "(0 \"3DSOLID 987.51 0,0,0 20,10,5\")" :other)
     ("(progn (box) (do (list \"_.CHAMFEREDGE\" \"_D\" 1.0 2.0 '(10.0 0.0 5.0) \"\" \"\")))"
      "(0 \"3DSOLID 980.00 0,0,0 20,10,5\")" :other)
     ("(progn (box) (do (list \"_.OFFSETEDGE\" '(10.0 5.0 5.0) \"_D\" 1.0 '(10.0 5.0 5.0) \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\" \"LWPOLYLINE 144.00 1,1,5 19,9,5\")" :other)
     ("(progn (box) (do (list \"_.OFFSETEDGE\" '(10.0 5.0 5.0) \"_C\" \"_R\" \"_D\" 1.0 '(-5.0 5.0 5.0) \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\" \"LWPOLYLINE 263.14 -1,-1,5 21,11,5\")" :other)
     ("(progn (box) (do (list \"_.OFFSETEDGE\" '(10.0 5.0 5.0) \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\")" :other)
     ("(progn (box) (do (list \"_.OFFSETEDGE\" '(10.0 5.0 5.0) '(10.0 2.0 5.0) \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\" \"LWPOLYLINE 96.00 2,2,5 18,8,5\")" :other))))

(test faces-of-a-solid
  ;; SOLIDEDIT Face
  (%solid-edges-give
   '(("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_E\" '(10.0 5.0 5.0) \"\" 3.0 0.0 \"\" \"\")))"
      "(0 \"3DSOLID 1600.00 0,0,0 20,10,8\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_E\" '(10.0 5.0 5.0) \"\" 3.0 10.0 \"\" \"\")))"
      "(0 \"3DSOLID 1553.51 0,0,0 20,10,8\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_E\" '(10.0 5.0 5.0) \"\" -2.0 0.0 \"\" \"\")))"
      "(0 \"3DSOLID 600.00 0,0,0 20,10,3\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_M\" '(10.0 5.0 5.0) \"\" '(0.0 0.0 0.0) '(0.0 0.0 2.0) \"\" \"\")))"
      "(0 \"3DSOLID 1400.00 0,0,0 20,10,7\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_O\" '(10.0 5.0 5.0) \"\" 1.5 \"\" \"\")))"
      "(0 \"3DSOLID 1300.00 0,0,0 20,10,6.5\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_O\" '(10.0 5.0 5.0) \"\" -6.0 \"\" \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_T\" '(10.0 5.0 5.0) \"\" '(10.0 5.0 5.0) '(10.0 9.0 5.0) 10.0 \"\" \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5.88\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_R\" '(20.0 5.0 2.5) \"\" \"_Y\" '(20.0 0.0 0.0) 10.0 \"\" \"\")))"
      "(0 \"3DSOLID 1022.04 0,0,0 20.88,10,5\")"
      "(1 \"3DSOLID 1000.00 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_C\" '(10.0 5.0 5.0) \"\" '(0.0 0.0 0.0) '(0.0 0.0 9.0) \"\" \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\" \"REGION 200.00 0,0,14 20,10,14\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_F\" \"_O\" '(10.0 5.0 5.0) \"\" 1.5 \"_U\" \"\" \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\")")
     ("(progn (hole) (do (list \"_.SOLIDEDIT\" \"_F\" \"_O\" '(12.0 5.0 2.0) \"\" 1.0 \"\" \"\")))"
      "(0 \"3DSOLID 984.29 0,0,0 20,10,5\")")
     ("(progn (hole) (do (list \"_.SOLIDEDIT\" \"_F\" \"_M\" '(12.0 5.0 2.0) \"\" '(0.0 0.0 0.0) '(3.0 0.0 0.0) \"\" \"\")))"
      "(0 \"3DSOLID 937.17 0,0,0 20,10,5\")")
     ("(progn (hole) (do (list \"_.SOLIDEDIT\" \"_F\" \"_D\" '(12.0 5.0 2.0) \"\" \"\" \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\")"))))

(test edges-and-the-body-of-a-solid
  ;; SOLIDEDIT Edge and Body
  (%solid-edges-give
   '(("(progn (box) (do (list \"_.SOLIDEDIT\" \"_E\" \"_C\" '(10.0 0.0 5.0) \"\" '(0.0 0.0 0.0) '(0.0 0.0 9.0) \"\" \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\" \"LINE - 0,0,14 20,0,14\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_B\" \"_S\" (entlast) \"\" 1.0 \"\" \"\")))"
      "(0 \"3DSOLID 568.00 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_B\" \"_S\" (entlast) \"\" -1.0 \"\" \"\")))"
      "(0 \"3DSOLID 848.00 -1,-1,-1 21,11,6\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_B\" \"_S\" (entlast) '(10.0 5.0 5.0) \"\" 1.0 \"\" \"\")))"
      "(0 \"3DSOLID 424.00 0,0,0 20,10,5\")")
     ("(progn (box) (do (list \"_.SOLIDEDIT\" \"_B\" \"_S\" (entlast) \"\" 3.0 \"\" \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\")")
     ("(progn (new) (command \"_.SPHERE\" '(0.0 0.0 0.0) 5.0) (do (list \"_.SOLIDEDIT\" \"_B\" \"_S\" (entlast) \"\" 1.0 \"\" \"\")))"
      "(0 \"3DSOLID 255.52 -5,-5,-5 5,5,5\")")
     ("(progn (box) (command \"_.BOX\" '(30.0 0.0 0.0) '(35.0 5.0 5.0)) (command \"_.UNION\" \"_ALL\" \"\") (length (do (list \"_.SOLIDEDIT\" \"_B\" \"_P\" (entlast) \"\" \"\"))))"
      "3"))))
