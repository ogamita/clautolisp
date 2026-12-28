;;;; sheet-boolean-tests.lisp -- Surfaces cut, joined, made thick, and cutting solids. The areas, volumes and numbers of edges are those of
;;;; AutoCAD 2022 and BricsCAD V27: probes/sunset/probe-surfaces-cut.lsp and probe-surfaces-front.lsp.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter *sheet-prelude*
  "(vl-load-com) (setvar \"OSMODE\" 0) (setvar \"CMDECHO\" 0) (command \"_.ZOOM\" \"_W\" '(-20.0 -20.0) '(60.0 60.0))
   (defun new (last / e r) (setq e (if last (entnext last) (entnext))) (while e (setq r (cons e r) e (entnext e))) (reverse r))
   (defun kind (e) (cdr (assoc 0 (entget e))))
   (defun ln (a b) (entmake (list '(0 . \"LINE\") (cons 10 a) (cons 11 b))) (entlast))
   (defun arc (c r a b) (entmake (list '(0 . \"ARC\") (cons 10 c) (cons 40 r) (cons 50 a) (cons 51 b))) (entlast))
   (defun pl (z l) (entmake (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\")
      (cons 90 (length (vl-remove-if '(lambda (x) (= 42 (car x))) l))) (cons 70 z)) l)) (entlast))
   (defun made (e) (if (and (entget e) (not (eq e (entlast)))) (entdel e)) (entlast))
   (defun up (e h) (command \"_.EXTRUDE\" e \"\" h) (made e))
   (defun about (e a) (command \"_.REVOLVE\" e \"\" '(0.0 0.0 0.0) '(0.0 8.0 0.0) a) (made e))
   (defun flat (x y x2 y2 / e) (setq e (pl 1 (list (list 10 x y) (list 10 x2 y) (list 10 x2 y2) (list 10 x y2)))) (command \"_.REGION\" e \"\") (setq e (entlast)) (command \"_.CONVTOSURFACE\" e \"\") (made e))
   (defun table () (flat 0.0 0.0 10.0 6.0))
   (defun wall () (up (ln '(0.0 3.0 0.0) '(10.0 3.0 0.0)) 8.0))
   (defun angle1 () (up (pl 0 '((10 0.0 0.0) (10 10.0 0.0) (10 10.0 6.0))) 8.0))
   (defun half () (up (arc '(5.0 0.0 0.0) 4.0 0.0 pi) 8.0))
   (defun turned () (about (ln '(4.0 0.0 0.0) '(4.0 8.0 0.0)) 180.0))
   (defun bowl () (about (arc '(0.0 0.0 0.0) 5.0 0.0 (/ pi 2.0)) 180.0))
   (defun swept (/ e p) (setq p (pl 0 '((10 0.0 0.0) (10 10.0 0.0) (42 . 0.414213562373095) (10 14.0 4.0) (10 14.0 10.0))) e (ln '(-1.0 -20.0 0.0) '(1.0 -20.0 0.0)))
      (command \"_.SWEEP\" e \"\" p) (setq s (entlast)) (if (entget e) (entdel e)) (if (entget p) (entdel p)) s)
   (defun box (x y z l w h) (command \"_.BOX\" (list x y z) (list (+ x l) (+ y w) z) h) (entlast))
   (defun block1 () (box 2.0 -1.0 -1.0 6.0 5.0 4.0))
   (defun post (x y r) (command \"_.CYLINDER\" (list x y -5.0) r 20.0) (entlast))
   (defun less (a b) (command \"_.SUBTRACT\" a \"\" b \"\"))
   (defun size (e) (cond ((= \"3DSOLID\" (kind e)) (vla-get-volume (vlax-ename->vla-object e)))
                         ((member (kind e) '(\"LINE\" \"ARC\")) (vlax-curve-getdistatparam e (vlax-curve-getendparam e)))
                         (t (command \"_.AREA\" \"_O\" e) (getvar \"AREA\"))))
   (defun edges (e / last l) (if (member (kind e) '(\"LINE\" \"ARC\")) 0
      (progn (setq last (entlast)) (command \"_.XEDGES\" e \"\") (setq l (new last)) (foreach x l (entdel x)) (length l))))
   (defun show () (mapcar '(lambda (e) (list (kind e) (rtos (size e) 2 5) (edges e))) (new nil)))
   (defun corners (e / a b) (vla-getboundingbox (vlax-ename->vla-object e) 'a 'b) (mapcar '(lambda (v) (rtos (+ v 1.0e-9) 2 3)) (append (vlax-safearray->list a) (vlax-safearray->list b))))
   (setvar \"DIMZIN\" 0) (setvar \"LUNITS\" 2) ")

(defun %sheets-as (dialect source expected)
  (let* ((*read-eval* nil) (*read-default-float-format* 'double-float)
         (text (%activex-print dialect (concatenate 'string *sheet-prelude* source " (show)")))
         (got (let ((read (read-from-string text))) (if (listp read) read '()))))
    (is (and (= (length got) (length expected))
             (loop for (kind size edges) in got for (kind* size* edges*) in expected
                   always (and (string= kind kind*) (= edges edges*) (< (abs (- (read-from-string size) size*)) (* 2d-3 size*)))))
        "~A: ~A~%gives ~A, not ~S" dialect source text expected)))

(defun %sheets-give (&rest cases)
  "Each of CASES is (SOURCE AUTOCAD [BRICSCAD]): what is left, ((KIND SIZE EDGES) ...). :NONE for BricsCAD: it was not measured."
  (loop for (source autocad bricscad) in cases
        do (%sheets-as :autocad-2022 source autocad)
           (unless (eq bricscad :none) (%sheets-as :bricscad-v27 source (or bricscad autocad)))))

(test surfaces-less-a-solid-and-in-it
  (%sheets-give
   '("(less (table) (block1))" (("SURFACE" 36d0 8)))
   '("(command \"_.INTERSECT\" (table) (block1) \"\")" (("SURFACE" 24d0 4)))
   '("(command \"_.UNION\" (table) (block1) \"\")" (("PLANESURFACE" 60d0 4) ("3DSOLID" 120d0 12)))
   '("(less (angle1) (block1))" (("SURFACE" 110d0 11)))
   '("(less (half) (block1))" (("SURFACE" 80.1775d0 8)))
   '("(command \"_.INTERSECT\" (half) (block1) \"\")" (("SURFACE" 20.3535d0 4)))
   '("(less (turned) (block1))" (("SURFACE" 96.4881d0 6)))
   '("(command \"_.INTERSECT\" (turned) (block1) \"\")" (("SURFACE" 4.04288d0 4)))
   '("(less (bowl) (block1))" (("SURFACE" 73.8576d0 4)))
   '("(less (swept) (block1))" (("SURFACE" 32.5664d0 12)))
   '("(less (table) (post 5.0 3.0 1.0))" (("SURFACE" 56.8584d0 5)))
   ;; what is on a side of the solid is in it
   '("(less (table) (box 2.0 -1.0 0.0 6.0 5.0 4.0))" (("SURFACE" 36d0 8)))
   ;; nothing in common, all of it taken off
   '("(command \"_.INTERSECT\" (table) (box 20.0 20.0 0.0 2.0 2.0 2.0) \"\")" (("PLANESURFACE" 60d0 4) ("3DSOLID" 8d0 12)))
   ;; (BricsCAD V25 and V27 leave an empty solid there)
   '("(less (table) (box -5.0 -5.0 -5.0 30.0 30.0 30.0))" (("PLANESURFACE" 60d0 4) ("3DSOLID" 27000d0 12)) :none)
   '("(less (box 2.0 -1.0 -1.0 6.0 5.0 4.0) (table))" (("3DSOLID" 120d0 12) ("PLANESURFACE" 60d0 4)) :none)))

(test surfaces-with-each-other
  (%sheets-give
   '("(command \"_.INTERSECT\" (table) (wall) \"\")" (("LINE" 10d0 0)))
   '("(command \"_.INTERSECT\" (half) (wall) \"\")" (("LINE" 8d0 0) ("LINE" 8d0 0)))
   '("(command \"_.INTERSECT\" (half) (table) \"\")" (("ARC" 12.5664d0 0)))
   '("(command \"_.INTERSECT\" (table) (flat 5.0 3.0 15.0 12.0) \"\")" (("PLANESURFACE" 15d0 4)) (("SURFACE" 15d0 4)))
   ;; BricsCAD V25 and V27 hang with these in a script
   '("(command \"_.UNION\" (table) (wall) \"\")" (("SURFACE" 140d0 10)) :none)
   '("(command \"_.UNION\" (half) (wall) \"\")" (("SURFACE" 180.531d0 18)) :none)
   '("(command \"_.UNION\" (half) (table) \"\")" (("SURFACE" 160.531d0 10)) :none)
   '("(less (wall) (table))" (("SURFACE" 80d0 4)) :none)
   '("(command \"_.UNION\" (table) (flat 5.0 3.0 15.0 12.0) \"\")" (("PLANESURFACE" 135d0 8)) :none)
   '("(less (table) (flat 5.0 3.0 15.0 12.0))" (("PLANESURFACE" 45d0 6)) :none)
   '("(command \"_.UNION\" (table) (flat 20.0 20.0 25.0 25.0) \"\")" (("PLANESURFACE" 85d0 8)) :none)
   ;; one that ends in the other
   '("(command \"_.UNION\" (table) (up (ln '(3.0 3.0 -2.0) '(6.0 3.0 -2.0)) 5.0) \"\")" (("SURFACE" 75d0 11)) :none)
   '("(command \"_.UNION\" (table) (wall) (half) \"\")" (("SURFACE" 240.531d0 26)) :none)
   '("(setq a (table) b (wall)) (command \"_.SUBTRACT\" a b \"\" (block1) \"\")" (("SURFACE" 98d0 20)) :none)))

(test surfaces-cut-by-slice
  (flet ((both (made) (format nil "(command \"_.SLICE\" (~A) \"\" \"_YZ\" '(3.0 50.0 50.0) \"_B\")" made)))
    (loop for (made . parts) in '(("wall" ("SURFACE" 56d0 4) ("SURFACE" 24d0 4)) ("angle1" ("SURFACE" 104d0 7) ("SURFACE" 24d0 4))
                                  ("half" ("SURFACE" 67.0206d0 4) ("SURFACE" 33.5103d0 4)) ("turned" ("SURFACE" 23.1275d0 4) ("SURFACE" 77.4035d0 4))
                                  ("bowl" ("SURFACE" 15.708d0 3) ("SURFACE" 62.8319d0 3)) ("swept" ("SURFACE" 38.5664d0 8) ("SURFACE" 6d0 4)))
          do (%sheets-give (list (both made) parts (reverse parts))))
    ;; the flat one stays itself, on the side of the normal
    (%sheets-give (list (both "table") '(("PLANESURFACE" 42d0 4) ("SURFACE" 18d0 4)))
                  '("(command \"_.SLICE\" (table) \"\" \"_YZ\" '(33.0 50.0 50.0) \"_B\")" (("PLANESURFACE" 60d0 4))))))

(test solids-cut-by-a-surface
  (let ((made "(setq a (box 3.0 -2.0 2.0 4.0 10.0 3.0) b (half)) "))
    (flet ((after (more) (concatenate 'string made more)))
      (%sheets-give
       (list (after "(command \"_.SLICE\" a \"\" \"_S\" b \"_B\")") '(("3DSOLID" 69.9173d0 12) ("EXTRUDEDSURFACE" 100.531d0 4) ("3DSOLID" 50.0827d0 12)))
       (list (after "(command \"_.SLICE\" a \"\" \"_S\" b a \"\")") '(("3DSOLID" 69.9173d0 12) ("EXTRUDEDSURFACE" 100.531d0 4)) :none)
       (list "(setq a (box 0.0 0.0 -2.0 10.0 6.0 5.0) b (flat -5.0 -5.0 20.0 20.0)) (command \"_.SLICE\" a \"\" \"_S\" b \"_B\")"
             '(("3DSOLID" 120d0 12) ("PLANESURFACE" 625d0 4) ("3DSOLID" 180d0 12)))
       ;; it goes on beside the surface: not cut
       (list "(setq a (box 3.0 -2.0 2.0 4.0 10.0 30.0) b (half)) (command \"_.SLICE\" a \"\" \"_S\" b \"_B\")"
             '(("3DSOLID" 1200d0 12) ("EXTRUDEDSURFACE" 100.531d0 4)))
       (list "(setq a (table) b (wall)) (command \"_.SLICE\" a \"\" \"_S\" b \"_B\")"
             '(("PLANESURFACE" 30d0 4) ("EXTRUDEDSURFACE" 80d0 4) ("SURFACE" 30d0 4)) :none)))))

(test round-surfaces-made-thick
  (loop for (made by volume edges) in '(("half" 0.5 53.4071d0 12) ("half" -0.5 47.1239d0 12) ("turned" 0.5 47.1239d0 12) ("turned" -0.5 53.4071d0 12)
                                        ("bowl" 0.5 43.3278d0 6) ("bowl" -0.5 35.4738d0 6) ("swept" 0.5 22.2832d0 24) ("angle1" 0.5 66d0 18) ("angle1" -0.5 62d0 18))
        do (%sheets-give (list (format nil "(command \"_.THICKEN\" (~A) \"\" ~F)" made by) (list (list "3DSOLID" volume edges)) :none)))
  (%sheets-give '("(less (table) (post 5.0 3.0 1.0)) (command \"_.THICKEN\" (entlast) \"\" 0.5)" (("3DSOLID" 28.4292d0 14)) :none)))

(test the-front-of-a-surface
  (loop for (source . corners)
          in '(("(about (ln '(4.0 0.0 0.0) '(2.0 8.0 0.0)) 180.0)" "-4.000" "-0.121" "-4.000" "4.000" "8.000" "0.000")
               ("(about (ln '(2.0 8.0 0.0) '(4.0 0.0 0.0)) 180.0)" "-4.485" "0.000" "-4.485" "4.485" "8.121" "0.000")
               ("(about (ln '(4.0 0.0 0.0) '(4.0 8.0 0.0)) -90.0)" "0.000" "0.000" "0.000" "4.500" "8.000" "4.500")
               ("(about (pl 0 '((10 2.0 6.0) (42 . -0.414213562373095) (10 4.0 4.0) (10 4.0 0.0))) 180.0)" "-4.500" "0.000" "-4.500" "4.500" "6.500" "0.000")
               ;; the arc is around a point beyond the axis
               ("(about (pl 0 '((10 4.0 0.0) (42 . 0.3) (10 4.0 6.0))) 180.0)" "-5.400" "-0.275" "-5.400" "5.400" "6.275" "0.000")
               ("(up (ln '(0.0 0.0 0.0) '(8.0 0.0 0.0)) -5.0)" "0.000" "0.000" "-5.000" "8.000" "0.500" "0.000")
               ("(up (pl 0 '((10 2.0 6.0) (42 . -0.414213562373095) (10 4.0 4.0) (10 4.0 0.0))) 5.0)" "2.000" "0.000" "0.000" "4.500" "6.500" "5.000")
               ("(swept)" "0.000" "-1.000" "0.000" "15.000" "10.000" "0.500"))
        do (is (equal corners
                      (read-from-string (%activex-print :autocad-2022 (format nil "~A (command \"_.THICKEN\" ~A \"\" 0.5) (corners (entlast))" *sheet-prelude* source))))
               "~A" source)))

(test a-cut-surface-keeps-its-layer
  (flet ((layers (source)
           (%activex-print :autocad-2022 (format nil "~A (defun mark (e) (entmod (append (subst '(8 . \"A\") (assoc 8 (entget e)) (entget e)) '((62 . 1)))) e) ~A
              (mapcar '(lambda (e) (list (cdr (assoc 8 (entget e))) (cdr (assoc 62 (entget e))))) (new nil))" *sheet-prelude* source))))
    (is (equal "((\"A\" 1) (\"A\" 1))" (layers "(command \"_.SLICE\" (mark (table)) \"\" \"_YZ\" '(3.0 50.0 50.0) \"_B\")")))
    (is (equal "((\"0\" nil))" (layers "(less (mark (table)) (block1))")))))
