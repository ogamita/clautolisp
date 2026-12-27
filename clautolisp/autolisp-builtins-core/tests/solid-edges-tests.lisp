;;;; solid-edges-tests.lisp -- edges and faces of solids (probe-solid-edges and -2, 2026-12-27).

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
(command \"_.ZOOM\" \"_W\" '(-5.0 -15.0 0.0) '(35.0 25.0 0.0))
"
  "DO runs a command on a solid and gives CMDACTIVE and what is there: volume or area, and the box.")

(defun %solid-edges-give (cases)
  "Each case: a source, the value on AutoCAD, and that on BricsCAD where it is another one; :OTHER: that product is not followed or lacks it."
  (loop for (source autocad bricscad) in cases
        do (loop for (dialect value) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,(or bricscad autocad)))
                 for result = (unless (eq :other value) (%dialect-print dialect (concatenate 'string +solid-edges+ "(progn " source ")")))
                 unless (eq :other value) do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test an-edge-of-a-solid-is-rounded
  ;; FILLET: the edges that go on smoothly come too, and three edges of a corner leave a part of a ball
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
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\")")
     ("(progn (hole) (do (list \"_.FILLET\" '(12.0 5.0 5.0) 1.0 \"\")))"
      "(0 \"3DSOLID 934.17 0,0,0 20,10,5\")")
     ("(progn (box) (command \"_.FILLET\" '(20.0 0.0 2.5) 2.0 \"\") (do (list \"_.FILLET\" '(10.0 0.0 5.0) 1.0 \"\")))"
      "(0 \"3DSOLID 989.53 0,0,0 20,10,5\")")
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
      "(0 \"3DSOLID 971.33 0,0,0 20,10,5\")")
     ("(progn (new) (command \"_.CYLINDER\" '(0.0 0.0 0.0) 5.0 8.0) (do (list \"_.CHAMFER\" '(5.0 0.0 8.0) \"\" 1.0 1.0 '(5.0 0.0 8.0) \"\")))"
      "(0 \"3DSOLID 613.66 -5,-5,0 5,5,8\")"))))

(test the-commands-of-edges
  ;; FILLETEDGE and CHAMFEREDGE, which BricsCAD does not have, and OFFSETEDGE
  (%solid-edges-give
   '(("(progn (box) (do (list \"_.FILLETEDGE\" \"_R\" 1.0 '(10.0 0.0 5.0) '(20.0 0.0 2.5) '(20.0 5.0 5.0) \"\" \"\")))"
      "(0 \"3DSOLID 992.66 0,0,0 20,10,5\")" :other)
     ("(progn (box) (do (list \"_.FILLETEDGE\" \"_R\" 1.0 '(10.0 0.0 5.0) \"\" \"_R\" 2.0 \"\")))"
      "(0 \"3DSOLID 982.83 0,0,0 20,10,5\")" :other)
     ("(progn (box) (do (list \"_.FILLETEDGE\" \"_R\" 1.0 \"_L\" '(10.0 0.0 5.0) \"_N\" \"_A\" \"\" \"\")))"
      "(0 \"3DSOLID 989.65 0,0,0 20,10,5\")" :other)
     ("(progn (box) (do (list \"_.CHAMFEREDGE\" \"_D\" 1.0 2.0 '(10.0 0.0 5.0) \"\" \"\")))"
      "(0 \"3DSOLID 980.00 0,0,0 20,10,5\")" :other)
     ("(progn (box) (do (list \"_.OFFSETEDGE\" '(10.0 5.0 5.0) \"_D\" 1.0 '(10.0 5.0 5.0) \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\" \"LWPOLYLINE 144.00 1,1,5 19,9,5\")" :other)
     ("(progn (box) (do (list \"_.OFFSETEDGE\" '(10.0 5.0 5.0) \"_C\" \"_R\" \"_D\" 1.0 '(-5.0 5.0 5.0) \"\")))"
      "(0 \"3DSOLID 1000.00 0,0,0 20,10,5\" \"LWPOLYLINE 263.14 -1,-1,5 21,11,5\")" :other)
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
      "(0 \"3DSOLID 1022.04 0,0,0 20.88,10,5\")")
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
