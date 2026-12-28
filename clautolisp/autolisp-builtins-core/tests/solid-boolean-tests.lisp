;;;; solid-boolean-tests.lisp -- UNION, SUBTRACT, INTERSECT of solids, SLICE, SECTION, -INTERFERE and the methods Boolean,
;;;; SliceSolid, SectionSolid and CheckInterference.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter *boolean-prelude*
  "(setq so nil) (setvar \"OSMODE\" 0) (setvar \"CMDECHO\" 0) (setvar \"DIMZIN\" 0) (setvar \"LUNITS\" 2)
   (defun f (l) (mapcar 'float l))
   (defun en () (setq so (append so (list (entlast)))))
   (defun s (i) (nth (1- i) so))
   (defun bx (a b c x y z) (command \"_.BOX\" (f (list a b c)) (f (list x y z))) (en))
   (defun cy (x y z r h) (command \"_.CYLINDER\" (f (list x y z)) (float r) (float h)) (en))
   (defun cx (x y z r h) (command \"_.CYLINDER\" (f (list x y z)) (float r) \"_A\" (f (list (+ x h) y z))) (en))
   (defun co (x y z r h) (command \"_.CONE\" (f (list x y z)) (float r) (float h)) (en))
   (defun sp (x y z r) (command \"_.SPHERE\" (f (list x y z)) (float r)) (en))
   (defun tr (x y z r q) (command \"_.TORUS\" (f (list x y z)) (float r) (float q)) (en))
   (defun un () (command \"_.UNION\" (s 1) (s 2) \"\"))
   (defun su () (command \"_.SUBTRACT\" (s 1) \"\" (s 2) \"\"))
   (defun ic () (command \"_.INTERSECT\" (s 1) (s 2) \"\"))
   (defun num (x) (rtos x 2 3))
   (defun sz (e / o) (setq o (vlax-ename->vla-object e))
     (num (if (= \"3DSOLID\" (cdr (assoc 0 (entget e)))) (vla-get-volume o) (vla-get-area o))))
   (defun place (e / i r) (setq i 0) (foreach x so (setq i (1+ i)) (if (eq x e) (setq r i))) r)
   (defun all (/ e r) (setq e (entnext)) (while e (setq r (cons (list (place e) (sz e)) r) e (entnext e))) (reverse r))
   (defun layer (e) (cdr (assoc 8 (entget e))))
   (defun lay (e n) (entmake (list '(0 . \"LAYER\") '(100 . \"AcDbSymbolTableRecord\") '(100 . \"AcDbLayerTableRecord\") (cons 2 n) '(70 . 0) '(62 . 7) '(6 . \"Continuous\")))
     (entmod (subst (cons 8 n) (assoc 8 (entget e)) (entget e)))) ")

(defun %booleans (dialect source) (%activex-print dialect (concatenate 'string *boolean-prelude* source)))

(defun %volume (number) (format nil "~,3F" number))

(test solids-together-have-the-right-volume
  (loop for (volume source)
          in `((1875 "(bx 0 0 0 10 10 10) (bx 5 5 5 15 15 15) (un)") (125 "(bx 0 0 0 10 10 10) (bx 5 5 5 15 15 15) (ic)")
               (875 "(bx 0 0 0 10 10 10) (bx 5 5 5 15 15 15) (su)")
               ;; a side in common, one inside the other, two that touch along an edge
               (1500 "(bx 0 0 0 10 10 10) (bx 10 0 0 20 10 5) (un)") (992 "(bx 0 0 0 10 10 10) (bx 2 2 2 4 4 4) (su)")
               (2000 "(bx 0 0 0 10 10 10) (bx 10 10 0 20 20 10) (un)")
               (,(- 1000 (* 40 pi)) "(bx 0 0 0 10 10 10) (cy 5 5 -1 2 12) (su)") (,(+ 1000 (* 20 pi)) "(bx 0 0 0 10 10 10) (cy 5 5 10 2 5) (un)")
               ;; it touches two sides
               (,(- 1000 (* 40 pi)) "(bx 0 0 0 10 10 10) (cy 2 2 -1 2 12) (su)")
               (,(- 1000 (* 125/6 pi)) "(bx 0 0 0 10 10 10) (sp 0 0 0 5) (su)") (,(+ 1000 (* 18 pi)) "(bx 0 0 0 10 10 10) (sp 5 5 10 3) (un)")
               ;; a sphere through both poles, and one that keeps them both
               (,(* 250/3 pi) "(sp 0 0 0 5) (bx 0 -9 -9 9 9 9) (su)") (,(- (* 500/3 pi) (* 104/3 pi)) "(sp 0 0 0 5) (sp 6 0 0 5) (su)")
               (,(* 256/3 pi) "(sp 0 0 0 5) (cy 0 0 -6 3 12) (su)") (,(- 1000 (* 105/4 pi)) "(bx 0 0 0 10 10 10) (co 5 5 5 3 10) (su)")
               (128/3 "(cy 0 0 -5 2 10) (cx -5 0 0 2 10) (ic)") (,(- (* 80 pi) 128/3) "(cy 0 0 -5 2 10) (cx -5 0 0 2 10) (un)")
               (,(* 160 pi) "(cy 0 0 0 5 10) (cy 0 0 -1 3 12) (su)")
               (,(- 16000 (* 24 pi pi)) "(bx -20 -20 0 20 20 10) (tr 0 0 0 6 2) (su)") (,(* 24 pi pi) "(tr 0 0 0 6 2) (bx 0 -20 -20 20 20 20) (ic)"))
        do (is (equal (format nil "((1 ~S))" (%volume volume)) (%booleans :bricscad-v27 (concatenate 'string source " (all)"))) "~A" source)))

(test solids-together-stay-solids
  ;; closed on all sides, and the same after a step more
  (uiop:with-temporary-file (:pathname file :type "stl")
    (loop for source in '("(bx 0 0 0 10 10 10) (cy 2 2 -1 2 12) (su)" "(sp 0 0 0 5) (sp 6 0 0 5) (un)" "(bx 0 0 0 10 10 10) (sp 5 5 5 3) (su)"
                          "(bx 0 0 0 10 10 10) (sp 0 0 0 5) (su)"
                          ;; half a ball with a notch: whole circles between two sides
                          "(sp 0 0 0 5) (command \"_.SLICE\" (s 1) \"\" \"_ZX\" '(0.0 0.0 0.0) '(0.0 9.0 0.0)) (bx 1 1 1 9 9 9) (su) (bx -1 1 -1 1 9 1) (command \"_.SUBTRACT\" (s 1) \"\" (s 3) \"\")"
                          "(cy 0 0 -5 2 10) (cx -5 0 0 2 10) (un)" "(tr 0 0 0 6 2) (bx 0 -20 -20 20 20 20) (ic)"
                          "(bx 0 0 0 10 10 10) (bx 5 5 5 15 15 15) (un) (sp 5 5 5 4) (command \"_.SUBTRACT\" (s 1) \"\" (s 3) \"\")")
          do (is (equal "0" (%booleans :autocad-2022 (format nil "~A (command \"_.MOVE\" (s 1) \"\" '(0.0 0.0 0.0) '(50.0 50.0 50.0)) (command \"_.STLOUT\" (s 1) \"\" \"_N\" ~S) (getvar \"CMDACTIVE\")" source (%lisp-path file)))))
             (let ((triangles (%stl-triangles file)))
               (is (< 11 (length triangles)) "~A" source)
               (is (zerop (%open-sides triangles)) "~A is open" source)))))

(test booleans-keep-the-first-solid
  (flet ((both (source autocad &optional (bricscad autocad))
           (is (equal autocad (%booleans :autocad-2022 source)) "~A" source)
           (is (string-equal bricscad (%booleans :bricscad-v27 source)) "~A" source)))
    (let ((two "(bx 0 0 0 10 10 10) (bx 5 5 5 15 15 15) (lay (s 1) \"A1\") (lay (s 2) \"B1\") "))
      (flet ((of-two (more &rest results) (apply #'both (concatenate 'string two more) results)))
        (of-two "(command \"_.UNION\" (s 2) (s 1) \"\") (list (all) (layer (s 2)))" "(((2 \"1875.000\")) \"B1\")")
        (of-two "(command \"_.INTERSECT\" (s 2) (s 1) \"\") (list (all) (layer (s 2)))" "(((2 \"125.000\")) \"B1\")")
        (of-two "(command \"_.SUBTRACT\" (s 1) \"\" (s 1) \"\") (all)" "((1 \"1000.000\") (2 \"1000.000\"))")
        ;; BricsCAD leaves the solids that one subtracts from apart
        (of-two "(bx 4 4 4 11 6 6) (command \"_.SUBTRACT\" (s 1) (s 2) \"\" (s 3) \"\") (all)" "((1 \"1850.000\"))" "((1 \"976.000\") (2 \"994.000\"))")
        (of-two "(vla-boolean (vlax-ename->vla-object (s 1)) 2 (vlax-ename->vla-object (s 2))) (all)" "((1 \"875.000\"))")
        ;; its own colour goes, the rest stays
        (of-two "(vla-put-color (vlax-ename->vla-object (s 1)) 3) (vla-put-lineweight (vlax-ename->vla-object (s 1)) 50) (un) (list (assoc 62 (entget (s 1))) (assoc 370 (entget (s 1))))"
                "(nil (370 . 50))")))
    ;; nothing is left
    (both "(bx 0 0 0 10 10 10) (bx 20 0 0 30 10 10) (ic) (all)" "nil")
    (both "(bx 0 0 0 10 10 10) (bx -1 -1 -1 20 20 20) (su) (all)" "nil")
    (both "(bx 0 0 0 10 10 10) (command \"_.UNION\" (s 1) \"\") (all)" "((1 \"1000.000\"))")
    ;; regions and solids, each kind for itself
    (let ((mixed "(bx 0 0 0 10 10 10) (bx 5 5 5 15 15 15) (foreach x '(5.0 7.0) (command \"_.CIRCLE\" (list x 5.0 0.0) 3.0) (command \"_.REGION\" (entlast) \"\") (en)) "))
      (both (concatenate 'string mixed "(command \"_.UNION\" (s 1) (s 2) (s 3) (s 4) \"\") (all)") "((1 \"1875.000\") (3 \"40.048\"))")
      (both (concatenate 'string mixed "(command \"_.INTERSECT\" (s 1) (s 2) (s 3) (s 4) \"\") (all)") "((1 \"125.000\") (3 \"16.500\"))"
            "((1 \"1000.000\") (2 \"1000.000\") (3 \"28.274\") (4 \"28.274\"))"))))

(test solids-that-only-touch-stay
  ;; a ball that touches the side of a cylinder from the inside
  (let ((source "(cy 0 0 -5 2 10) (command \"_.SPHERE\" '(1.0 0.0 0.0) 1.0) (en) (su) "))
    (is (equal "((1 \"125.664\") (2 \"4.189\"))" (%booleans :autocad-2022 (concatenate 'string source "(all)"))))
    (let ((text (%console-lines :autocad-2022 (concatenate 'string "(vl-load-com) " *boolean-prelude* source))))
      (is (search "clautolisp cannot follow" (format nil "~{~A~%~}" (if (listp text) text (list text))))))))

(test slice-cuts-solids
  (flet ((cuts (input autocad)
           (let ((source (format nil "(bx 0 0 0 10 8 6) (vla-put-color (vlax-ename->vla-object (s 1)) 3) (command \"_.SLICE\" (s 1) \"\" ~A) (list (getvar \"CMDACTIVE\") (all) (cdr (assoc 62 (entget (entlast)))))" input)))
             (is (equal (format nil "(0 ~A 3)" autocad) (%booleans :autocad-2022 source)) "~A" input)
             (is (string-equal (format nil "(0 ~A 3)" autocad) (%booleans :bricscad-v27 source)) "~A" input))))
    (cuts "\"_XY\" '(20.0 20.0 2.0) \"_B\"" "((1 \"320.000\") (nil \"160.000\"))")
    (cuts "\"_XY\" '(20.0 20.0 2.0) \"\"" "((1 \"320.000\") (nil \"160.000\"))")
    (cuts "\"_XY\" '(20.0 20.0 2.0) '(20.0 20.0 -5.0)" "((1 \"160.000\"))")
    (cuts "\"_YZ\" '(4.0 20.0 0.0) \"_B\"" "((1 \"288.000\") (nil \"192.000\"))")
    (cuts "\"_ZX\" '(20.0 3.0 0.0) \"_B\"" "((1 \"300.000\") (nil \"180.000\"))")
    (cuts "\"_Z\" '(4.0 4.0 3.0) '(5.0 4.0 4.0) \"_B\"" "((1 \"288.000\") (nil \"192.000\"))")
    (cuts "\"_V\" '(4.0 4.0 3.0) \"_B\"" "((1 \"240.000\") (nil \"240.000\"))")
    (cuts "\"_3\" '(-5.0 -5.0 -1.0) '(20.0 -5.0 9.0) '(-5.0 20.0 -1.0) '(20.0 20.0 0.0)" "((1 \"240.000\"))")
    (cuts "'(1.0 -4.0 0.0) '(9.0 12.0 0.0) '(0.0 20.0 0.0)" "((1 \"240.000\"))")
    ;; a plane beside it
    (cuts "\"_XY\" '(20.0 20.0 20.0) \"_B\"" "((1 \"480.000\"))")
    (cuts "\"_XY\" \"\" \"_B\"" "((1 \"480.000\"))")))

(test section-draws-regions
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (is (string-equal "((1 \"480.000\") (nil \"86.163\"))"
                      (%booleans dialect "(bx 0 0 0 10 8 6) (command \"_.SECTION\" (s 1) \"\" '(-5.0 -5.0 -1.0) '(20.0 -5.0 9.0) '(-5.0 20.0 -1.0)) (all)")))
    (is (string-equal "((1 \"480.000\"))" (%booleans dialect "(bx 0 0 0 10 8 6) (command \"_.SECTION\" (s 1) \"\" \"_XY\" '(20.0 20.0 20.0)) (all)")))
    (is (string-equal "(\"REGION\" \"78.540\")" (%booleans dialect "(sp 0 0 0 5) (command \"_.SECTION\" (s 1) \"\" \"_XY\" '(20.0 20.0 0.0)) (list (cdr (assoc 0 (entget (entlast)))) (sz (entlast)))")))))

(test interfere-draws-what-two-solids-have-in-common
  (let ((source "(bx 0 0 0 10 10 10) (bx 5 5 5 15 15 15) (lay (s 1) \"A1\") (setvar \"CLAYER\" \"A1\") "))
    (flet ((both (more autocad &optional (bricscad autocad))
             (is (equal autocad (%booleans :autocad-2022 (concatenate 'string source more))) "~A" more)
             (is (string-equal bricscad (%booleans :bricscad-v27 (concatenate 'string source more))) "~A" more)))
      (both "(command \"_.-INTERFERE\" (s 1) \"\" (s 2) \"\" \"_Y\") (list (all) (layer (entlast)))"
            "(((1 \"1000.000\") (2 \"1000.000\") (nil \"125.000\")) \"A1\")" "(((1 \"1000.000\") (2 \"1000.000\") (nil \"125.000\")) \"Interferences\")")
      (both "(command \"_.-INTERFERE\" (s 1) (s 2) \"\" \"\" \"_Y\") (length (all))" "3")
      (both "(command \"_.-INTERFERE\" (s 1) \"\" (s 2) \"\" \"_N\") (length (all))" "2"))))

(test methods-cut-solids
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (flet ((given (result source) (is (string-equal result (%booleans dialect source)) "~A ~A" dialect source)))
      (let ((points "(vlax-3d-point '(0.0 0.0 1.0)) (vlax-3d-point '(10.0 0.0 5.0)) (vlax-3d-point '(0.0 8.0 1.0))"))
        ;; the solid is what is under the plane, the new one what is above it
        (given "(\"4.278\" \"1.722\")"
               (format nil "(bx 0 0 0 10 8 6) (setq o (vlax-ename->vla-object (s 1)) n (vla-slicesolid o ~A :vlax-true)) (mapcar '(lambda (x) (num (caddr (vlax-get x 'Centroid)))) (list n o))" points))
        (given "(nil ((1 \"240.000\")))" (format nil "(bx 0 0 0 10 8 6) (list (vla-slicesolid (vlax-ename->vla-object (s 1)) ~A :vlax-false) (all))" points))
        (given "(\"86.163\" \"-0.928\")"
               (format nil "(bx 0 0 0 10 8 6) (setq n (vla-sectionsolid (vlax-ename->vla-object (s 1)) ~A)) (list (num (vla-get-area n)) (num (caddr (vlax-get n 'Normal))))" points)))
      (given "(\"125.000\" :vlax-true)" "(bx 0 0 0 10 10 10) (bx 5 5 5 15 15 15) (setq i nil o (vla-checkinterference (vlax-ename->vla-object (s 1)) (vlax-ename->vla-object (s 2)) :vlax-true 'i)) (list (num (vla-get-volume o)) i)")
      (given "(nil :vlax-false)" "(bx 0 0 0 10 10 10) (bx 15 5 5 25 15 15) (setq i nil o (vla-checkinterference (vlax-ename->vla-object (s 1)) (vlax-ename->vla-object (s 2)) :vlax-true 'i)) (list o i)"))))

(test solids-with-voids-and-lumps-are-read-again
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (dolist (source '(("992.000" "(bx 0 0 0 10 10 10) (bx 2 2 2 4 4 4) (su)") ("2000.000" "(bx 0 0 0 10 10 10) (bx 20 0 0 30 10 10) (un)")))
      (uiop:with-temporary-file (:pathname file :type "dxf")
        (is (string-equal (format nil "~S" (first source))
                          (%booleans dialect (format nil "~A (command \"_.DXFOUT\" ~S \"_V\" \"2018\" \"16\") (command \"_.ERASE\" \"_ALL\" \"\") (setq d (vla-open (vla-get-documents (vlax-get-acad-object)) ~S)) (setq r nil) (vlax-for x (vla-get-modelspace d) (setq r (num (vla-get-volume x)))) r"
                                                     (second source) (%lisp-path file) (%lisp-path file)))))))))

(test slice-and-section-work-in-the-ucs
  (is (equal "((1 \"300.000\") (nil \"180.000\"))"
             (%booleans :autocad-2022 "(bx 0 0 0 10 8 6) (command \"_.UCS\" \"_3\" '(0.0 3.0 0.0) '(1.0 3.0 0.0) '(0.0 3.0 -1.0)) (command \"_.SLICE\" (s 1) \"\" \"_XY\" '(0.0 0.0 0.0) \"_B\") (command \"_.UCS\" \"_W\") (all)"))))
