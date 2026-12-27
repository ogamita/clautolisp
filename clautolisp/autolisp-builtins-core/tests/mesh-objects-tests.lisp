;;;; mesh-objects-tests.lisp -- 3D, AI_BOX and the like, and -BLOCKREPLACE (probe-mesh-objects.lsp, -2 and -3, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +mesh-objects+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0) (setvar \"CLAYER\" \"0\")
(defun all (/ e l) (setq e (entnext)) (while e (setq l (cons e l) e (entnext e))) (reverse l))
(defun ends (s) (while (wcmatch s \"*.*0\") (setq s (substr s 1 (1- (strlen s))))) (if (wcmatch s \"*`.\") (substr s 1 (1- (strlen s))) s))
(defun one (x) (ends (rtos (if (< (abs x) 0.004) 0.0 x) 2 2)))
(defun at (p) (strcat (one (car p)) \",\" (one (cadr p)) \",\" (one (caddr p))))
(defun tell (d) (cond ((/= \"VERTEX\" (cdr (assoc 0 d))) (apply 'strcat (mapcar '(lambda (k) (strcat (itoa (cdr (assoc k d))) \" \")) '(70 71 72))))
  ((= 128 (cdr (assoc 70 d))) (apply 'strcat (cons \"/\" (mapcar '(lambda (k) (if (assoc k d) (strcat (itoa (cdr (assoc k d))) \".\") \"\")) '(71 72 73 74)))))
  (T (strcat \" \" (at (cdr (assoc 10 d)))))))
(defun mesh (l) (foreach e (all) (entdel e)) (apply 'command l) (cons (logand 3 (getvar \"CMDACTIVE\")) (mapcar 'tell (vl-remove-if '(lambda (d) (= \"SEQEND\" (cdr (assoc 0 d)))) (mapcar 'entget (all))))))
(defun short (l) (if (cdr l) (list (car l) (cadr l) (apply 'strcat (cddr l))) l))
(setq p '(1.0 2.0 3.0) a '(0.0 0.0 0.0) b '(4.0 0.0 0.0) c '(4.0 4.0 0.0) d '(0.0 4.0 0.0))
(defun block (n) (entmake (list '(0 . \"BLOCK\") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (entmake '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 1.0))) (entmake '((0 . \"ENDBLK\"))))
(defun in (n x) (entmake (list '(0 . \"INSERT\") (cons 2 n) (list 10 x 0.0 0.0))))
(defun swap (l) (foreach n '(\"BRA\" \"BRB\" \"BRC\") (block n)) (in \"BRA\" 10.0) (in \"BRA\" 20.0) (in \"BRB\" 30.0)
  (entmake '((0 . \"BLOCK\") (2 . \"BRD\") (70 . 0) (10 0.0 0.0 0.0))) (in \"BRA\" 5.0) (entmake '((0 . \"ENDBLK\")))
  (apply 'command (cons \"_.-BLOCKREPLACE\" l))
  (list (logand 3 (getvar \"CMDACTIVE\")) (mapcar '(lambda (e) (cdr (assoc 2 (entget e)))) (all)) (cdr (assoc 2 (entget (cdr (assoc -2 (tblsearch \"BLOCK\" \"BRD\")))))) (not (not (tblsearch \"BLOCK\" \"BRA\")))))
"
  "MESH runs a command and gives CMDACTIVE, the groups 70 to 72 of the mesh, its vertices and its faces; SHORT joins them. SWAP runs
-BLOCKREPLACE and gives CMDACTIVE, the names of the inserts, the one in the block BRD, and whether BRA is still there.")

(defun %mesh-objects-give (cases)
  (loop for (source value) in cases
        do (loop for dialect in '(:bricscad-v25 :bricscad-v27)
                 for result = (%dialect-print dialect (concatenate 'string +mesh-objects+ "(progn " source ")"))
                 do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test boxes-wedges-and-pyramids-are-meshes
  ;; a size has to be greater than 0; RETURN is no turn
  (%mesh-objects-give
   '(("(short (mesh (list \"_.AI_BOX\" p \"4\" \"5\" \"6\" \"0\")))"
      "(0 \"64 8 6 \" \" 1,2,3 5,2,3 5,7,3 1,7,3 1,2,9 5,2,9 5,7,9 1,7,9/1.4.3.2./5.6.7.8./1.2.6.5./4.8.7.3./1.5.8.4./2.3.7.6.\")")
     ("(short (mesh (list \"_.AI_BOX\" p \"4\" \"_C\" \"30\")))"
      "(0 \"64 8 6 \" \" 1,2,3 4.46,4,3 2.46,7.46,3 -1,5.46,3 1,2,7 4.46,4,7 2.46,7.46,7 -1,5.46,7/1.4.3.2./5.6.7.8./1.2.6.5./4.8.7.3./1.5.8.4./2.3.7.6.\")")
     ("(short (mesh (list \"_.AI_BOX\" p \"-4\" \"0\" \"4\" \"5\" \"6\" \"\")))"
      "(0 \"64 8 6 \" \" 1,2,3 5,2,3 5,7,3 1,7,3 1,2,9 5,2,9 5,7,9 1,7,9/1.4.3.2./5.6.7.8./1.2.6.5./4.8.7.3./1.5.8.4./2.3.7.6.\")")
     ("(short (mesh (list \"_.AI_BOX\" p \"4\" \"5\" \"6\" '(2.0 3.0 3.0))))"
      "(0 \"64 8 6 \" \" 1,2,3 3.83,4.83,3 0.29,8.36,3 -2.54,5.54,3 1,2,9 3.83,4.83,9 0.29,8.36,9 -2.54,5.54,9/1.4.3.2./5.6.7.8./1.2.6.5./4.8.7.3./1.5.8.4./2.3.7.6.\")")
     ("(progn (setvar \"ANGBASE\" 1.0) (setvar \"ANGDIR\" 1) (short (mesh (list \"_.AI_BOX\" p \"4\" \"5\" \"6\" \"30\"))))"
      "(0 \"64 8 6 \" \" 1,2,3 4.46,0,3 6.96,4.33,3 3.5,6.33,3 1,2,9 4.46,0,9 6.96,4.33,9 3.5,6.33,9/1.4.3.2./5.6.7.8./1.2.6.5./4.8.7.3./1.5.8.4./2.3.7.6.\")")
     ("(short (mesh (list \"_.AI_WEDGE\" p \"4\" \"5\" \"6\" \"0\")))"
      "(0 \"64 6 5 \" \" 1,2,3 5,2,3 5,7,3 1,7,3 1,2,9 1,7,9/1.4.3.2./5.2.3.6./1.5.6.4./1.2.5./4.6.3.\")")
     ("(short (mesh (list \"_.AI_PYRAMID\" a b c d '(2.0 2.0 5.0))))"
      "(0 \"64 5 6 \" \" 0,0,0 4,0,0 4,4,0 0,4,0 2,2,5/1.4.-3./3.2.-1./1.2.5./2.3.5./3.4.5./4.1.5.\")")
     ("(short (mesh (list \"_.AI_PYRAMID\" a a b c \"_T\" '(2.0 2.0 5.0))))"
      "(0 \"64 4 4 \" \" 0,0,0 4,0,0 4,4,0 2,2,5/1.3.2./1.2.4./2.3.4./3.1.4.\")")
     ("(short (mesh (list \"_.AI_PYRAMID\" a b c \"_T\" \"_T\" '(1.0 1.0 5.0) '(3.0 1.0 5.0) '(3.0 3.0 5.0))))"
      "(0 \"64 6 8 \" \" 0,0,0 4,0,0 4,4,0 1,1,5 3,1,5 3,3,5/1.3.2./4.5.6./1.2.-5./5.4.-1./2.3.-6./6.5.-2./3.1.-4./4.6.-3.\")")
     ("(short (mesh (list \"_.AI_PYRAMID\" a b c d \"_R\" '(1.0 2.0 5.0) '(3.0 2.0 5.0))))"
      "(0 \"64 6 8 \" \" 0,0,0 4,0,0 4,4,0 0,4,0 1,2,5 3,2,5/1.4.-3./3.2.-1./1.2.-6./6.5.-1./2.3.6./3.4.-5./5.6.-3./4.1.5.\")")
     ("(short (mesh (list \"_.AI_PYRAMID\" a b c d \"_T\" '(1.0 1.0 5.0) '(3.0 1.0 5.0) '(3.0 3.0 5.0) '(1.0 3.0 5.0))))"
      "(0 \"64 8 12 \" \" 0,0,0 4,0,0 4,4,0 0,4,0 1,1,5 3,1,5 3,3,5 1,3,5/1.4.-3./3.2.-1./5.6.-7./7.8.-5./1.2.-6./6.5.-1./4.8.-7./7.3.-4./1.5.-8./8.4.-1./2.3.-7./7.6.-2.\")"))))

(test cones-and-cylinders-are-meshes
  ;; an ellipse begins at the end of its first axis; 0 is no radius of a base
  (%mesh-objects-give
   '(("(short (mesh (list \"_.AI_CONE\" p \"4\" \"2\" \"5\" \"4\")))"
      "(0 \"48 2 4 \" \" 5,2,3 1,6,3 -3,2,3 1,-2,3 3,2,8 1,4,8 -1,2,8 1,0,8\")")
     ("(short (mesh (list \"_.AI_CONE\" p \"4\" \"\" \"5\" \"3\")))"
      "(0 \"48 2 3 \" \" 5,2,3 -1,5.46,3 -1,-1.46,3 1,2,8 1,2,8 1,2,8\")")
     ("(short (mesh (list \"_.AI_CONE\" p \"_D\" \"4\" \"_D\" \"2\" \"5\" \"2\" \"3\")))"
      "(0 \"48 2 3 \" \" 3,2,3 0,3.73,3 0,0.27,3 2,2,8 0.5,2.87,8 0.5,1.13,8\")")
     ("(short (mesh (list \"_.AI_CONE\" \"_E\" \"_C\" p '(5.0 2.0 3.0) '(1.0 4.0 3.0) \"_A\" '(4.0 0.0 9.0) \"4\")))"
      "(0 \"48 2 4 \" \" 5,2,3 1,4,3 -3,2,3 1,0,3 4,0,9 4,0,9 4,0,9 4,0,9\")")
     ("(short (mesh (list \"_.AI_CYLINDER\" p \"0\" \"4\" \"-1\" \"5\" \"4\")))"
      "(0 \"48 2 4 \" \" 5,2,3 1,6,3 -3,2,3 1,-2,3 5,2,8 1,6,8 -3,2,8 1,-2,8\")")
     ("(short (mesh (list \"_.AI_CYLINDER\" \"_E\" a '(8.0 0.0 0.0) \"2\" \"5\" \"4\")))"
      "(0 \"48 2 4 \" \" 0,0,0 4,-2,0 8,0,0 4,2,0 0,0,5 4,-2,5 8,0,5 4,2,5\")")
     ("(short (mesh (list \"_.AI_CYLINDER\" \"_E\" \"_C\" p '(5.0 2.0 3.0) '(1.0 4.0 3.0) \"_C\" '(3.0 3.0 9.0) \"4\")))"
      "(0 \"48 2 4 \" \" 5,2,3 1,4,3 -3,2,3 1,0,3 7,3,9 3,5,9 -1,3,9 3,1,9\")")
     ("(cadr (mesh (list \"_.AI_CONE\" p 4 1 5 \"\")))"
      "\"48 2 16 \""))))

(test spheres-dishes-domes-and-tori-are-meshes
  ;; a torus whose body is too thick is asked for again
  (%mesh-objects-give
   '(("(short (mesh (list \"_.AI_SPHERE\" p \"4\" \"1\" \"3\" \"3\")))"
      "(0 \"17 3 4 \" \" 1,2,7 -2.46,2,5 -2.46,2,1 1,2,-1 1,2,7 2.73,-1,5 2.73,-1,1 1,2,-1 1,2,7 2.73,5,5 2.73,5,1 1,2,-1\")")
     ("(short (mesh (list \"_.AI_DISH\" p \"4\" \"3\" \"2\")))"
      "(0 \"17 3 3 \" \" 1,2,-1 -1.83,2,0.17 -3,2,3 1,2,-1 2.41,-0.45,0.17 3,-1.46,3 1,2,-1 2.41,4.45,0.17 3,5.46,3\")")
     ("(short (mesh (list \"_.AI_DOME\" p \"_D\" \"8\" \"3\" \"2\")))"
      "(0 \"17 3 3 \" \" 1,2,7 -1.83,2,5.83 -3,2,3 1,2,7 2.41,-0.45,5.83 3,-1.46,3 1,2,7 2.41,4.45,5.83 3,5.46,3\")")
     ("(short (mesh (list \"_.AI_TORUS\" p \"10\" \"2\" \"3\" \"3\")))"
      "(0 \"49 3 3 \" \" 11,2,3 8,2,4.73 8,2,1.27 -4,-6.66,3 -2.5,-4.06,4.73 -2.5,-4.06,1.27 -4,10.66,3 -2.5,8.06,4.73 -2.5,8.06,1.27\")")
     ("(short (mesh (list \"_.AI_TORUS\" p \"10\" \"6\" \"10\" \"5\" \"3\" \"3\")))"
      "(0 \"49 3 3 \" \" 11,2,3 3.5,2,7.33 3.5,2,-1.33 -4,-6.66,3 -0.25,-0.17,7.33 -0.25,-0.17,-1.33 -4,10.66,3 -0.25,4.17,7.33 -0.25,4.17,-1.33\")")
     ("(short (mesh (list \"_.AI_TORUS\" \"\" \"4\" \"1\" \"2\" \"3\")))"
      "(0 \"49 2 3 \" \" 4,0,0 2.5,0,0.87 2.5,0,-0.87 -4,0,0 -2.5,0,0.87 -2.5,0,-0.87\")")
     ("(mapcar '(lambda (n) (cadr (mesh (list n p 4 \"\" \"\")))) '(\"_.AI_SPHERE\" \"_.AI_DISH\" \"_.AI_DOME\" \"_.DISH\" \"_.DOME\"))"
      "(\"17 16 17 \" \"17 16 9 \" \"17 16 9 \" \"17 16 9 \" \"17 16 9 \")")
     ("(cadr (mesh (list \"_.AI_TORUS\" p 4 1 \"\" \"\")))"
      "\"49 16 16 \""))))

(test 3d-asks-for-the-object-first
  ;; the corners of Mesh are taken in the world
  (%mesh-objects-give
   '(("(short (mesh (list \"_.3D\" \"_X\" \"_B\" p \"4\" \"5\" \"6\" \"0\")))"
      "(0 \"64 8 6 \" \" 1,2,3 5,2,3 5,7,3 1,7,3 1,2,9 5,2,9 5,7,9 1,7,9/1.4.3.2./5.6.7.8./1.2.6.5./4.8.7.3./1.5.8.4./2.3.7.6.\")")
     ("(mapcar '(lambda (l) (cadr (mesh (cons \"_.3D\" l)))) (list (list \"_C\" p 4 2 5 8) (list \"_L\" p 4 5 8) (list \"_DI\" p 4 8 3) (list \"_DO\" p 4 8 3) (list \"_S\" p 4 8 6) (list \"_T\" p 10 2 6 5) (list \"_W\" p 4 5 6 0) (list \"_P\" a b c d '(2.0 2.0 5.0))))"
      "(\"48 2 8 \" \"48 2 8 \" \"17 8 4 \" \"17 8 4 \" \"17 8 7 \" \"49 6 5 \" \"64 6 5 \" \"64 5 6 \")")
     ("(short (mesh (list \"_.3D\" \"_M\" a b c d \"1\" \"257\" \"2\" \"3\")))"
      "(0 \"16 2 3 \" \" 0,0,0 2,0,0 4,0,0 0,4,0 2,4,0 4,4,0\")")
     ("(progn (command \"_.UCS\" \"_3\" '(1.0 0.0 0.0) '(1.0 1.0 0.0) '(1.0 0.0 1.0)) (list (short (mesh (list \"_.3D\" \"_M\" a b c d \"2\" \"2\"))) (short (mesh (list \"_.AI_SPHERE\" p \"4\" \"2\" \"2\"))) (short (mesh (list \"_.AI_PYRAMID\" a b c d '(2.0 2.0 5.0))))))"
      "((0 \"16 2 2 \" \" 0,0,0 4,0,0 0,4,0 4,4,0\") (0 \"17 2 3 \" \" 8,1,2 4,-3,2 0,1,2 8,1,2 4,5,2 0,1,2\") (0 \"64 5 6 \" \" 1,0,0 1,4,0 1,4,4 1,0,4 6,2,2/1.4.-3./3.2.-1./1.2.5./2.3.5./3.4.5./4.1.5.\"))")
     ("(progn (setvar \"ELEVATION\" 7.0) (setvar \"THICKNESS\" 2.0) (list (short (mesh (list \"_.AI_CYLINDER\" '(1.0 2.0) \"4\" \"5\" \"3\"))) (assoc 39 (entget (entnext)))))"
      "((0 \"48 2 3 \" \" 5,2,7 -1,5.46,7 -1,-1.46,7 5,2,12 -1,5.46,12 -1,-1.46,12\") NIL)"))))

(test blocks-are-replaced
  ;; also in blocks; what is not used then is purged after RETURN
  (%mesh-objects-give
   '(("(swap (list \"BRA\" \"BRB\" \"_N\"))"
      "(0 (\"BRB\" \"BRB\" \"BRB\") \"BRB\" T)")
     ("(swap (list \"bra\" \"brb\" \"\"))"
      "(0 (\"BRB\" \"BRB\" \"BRB\") \"BRB\" NIL)")
     ("(swap (list \"NOTHERE\" \"BRA\" \"BRA\" \"BRC\" \"_Y\"))"
      "(0 (\"BRC\" \"BRC\" \"BRB\") \"BRC\" NIL)")
     ("(swap (list \"BRA\" \"BRD\" \"BRB\" \"_N\"))"
      "(0 (\"BRB\" \"BRB\" \"BRB\") \"BRB\" T)")
     ("(swap (list \"BRC\" \"BRB\" \"_Y\"))"
      "(0 (\"BRA\" \"BRA\" \"BRB\") \"BRA\" T)")
     ("(swap (list \"*\" \"_N\" \"=\" '(11.0 0.0 0.0) \"=\" '(31.0 0.0 0.0) \"_N\"))"
      "(0 (\"BRB\" \"BRB\" \"BRB\") \"BRB\" T)")
     ("(swap (list \"*\" \"_S\" '(11.0 0.0 0.0) \"\" \"BRC\" \"_Y\"))"
      "(0 (\"BRC\" \"BRA\" \"BRB\") \"BRA\" T)")
     ("(swap (list \"\"))"
      "(0 (\"BRA\" \"BRA\" \"BRB\") \"BRA\" T)"))))

(test autocad-does-not-have-the-mesh-objects
  (is (equal "(0)" (%dialect-print :autocad-2022 (concatenate 'string +mesh-objects+ "(mesh (list \"_.AI_BOX\" p 4 5 6 0))")))))
