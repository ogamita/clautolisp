;;;; surface-modelling-tests.lisp -- SURFOFFSET, SURFTRIM, SURFSCULPT and SURFPATCH. The areas, volumes and numbers of edges are those of
;;;; AutoCAD 2022: probes/sunset/probe-surface-commands.lsp and probe-surface-commands-2.lsp.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter *modelling-prelude*
  "(defun plane (x y x2 y2) (command \"_.PLANESURF\" (list x y 0.0) (list x2 y2 0.0)) (entlast))
   (defun lift (e z) (command \"_.MOVE\" e \"\" '(0.0 0.0 0.0) (list 0.0 0.0 z)) e)
   (defun sheet (z) (lift (plane -5.0 -5.0 20.0 20.0) z))
   (defun ci (x y r) (entmake (list '(0 . \"CIRCLE\") (list 10 x y 0.0) (cons 40 r))) (entlast))
   (defun ring (/ e) (setq e (pl 1 '((10 0.0 0.0) (10 10.0 0.0) (10 10.0 6.0) (10 0.0 6.0)))) (command \"_.EXTRUDE\" \"_MO\" \"_SU\" e \"\" 8.0) (command \"_.EXTRUDE\" \"_MO\" \"_SO\") (command) (made e))
   (defun funnel () (about (ln '(4.0 0.0 0.0) '(2.0 8.0 0.0)) 360.0))
   (defun off (e by) (command \"_.SURFOFFSET\" e \"\" by))
   (defun gone (e) (if (entget e) (entdel e))) ")

(defun %modelling-gives (&rest cases)
  "Each of CASES is (SOURCE WHAT): what is there afterwards on AutoCAD, ((KIND SIZE EDGES) ...)."
  (loop for (source what) in cases do (%sheets-as :autocad-2022 (concatenate 'string *modelling-prelude* source) what)))

(test offsets-of-surfaces
  (let ((round '("EXTRUDEDSURFACE" 100.531d0 4)))
    (%modelling-gives
     '("(off (setq s (plane 0.0 0.0 10.0 6.0)) 1.0)" (("PLANESURFACE" 60d0 4) ("SURFACE" 60d0 4)))
     '("(off (setq s (wall)) 1.0) (gone s)" (("SURFACE" 80d0 4)))
     '("(off (setq s (angle1)) 1.0) (gone s)" (("SURFACE" 144d0 7)))
     `("(off (half) 1.0)" (,round ("SURFACE" 125.664d0 4)))
     '("(off (setq s (turned)) 1.0) (gone s)" (("SURFACE" 75.3982d0 4)))
     '("(off (setq s (funnel)) 1.0) (gone s)" (("SURFACE" 105.172d0 2)))
     '("(off (setq s (bowl)) 1.0) (gone s)" (("SURFACE" 113.097d0 2)))
     '("(off (setq s (swept)) 1.0) (gone s)" (("SURFACE" 44.5664d0 8)))
     `("(off (half) -1.0)" (,round ("SURFACE" 75.3982d0 4)))
     `("(command \"_.SURFOFFSET\" (half) \"\" \"_F\" 1.0)" (,round ("SURFACE" 75.3982d0 4)))
     `("(command \"_.SURFOFFSET\" (half) \"\" \"_B\" 1.0)" (,round ("SURFACE" 125.664d0 4) ("SURFACE" 75.3982d0 4)))
     ;; the solid takes the place of the surface
     '("(command \"_.SURFOFFSET\" (half) \"\" \"_S\" 1.0)" (("3DSOLID" 113.097d0 12)))
     '("(command \"_.SURFOFFSET\" (angle1) \"\" \"_S\" 1.0)" (("3DSOLID" 136d0 18)))
     ;; RETURN is the last distance with its sign; one that gave nothing is forgotten
     `("(off (setq s (half)) 1.0) (gone (entlast)) (off s -4.5) (off s \"\")" (,round ("SURFACE" 125.664d0 4)))
     `("(off (setq s (half)) -1.0) (gone (entlast)) (off s \"\")" (,round ("SURFACE" 75.3982d0 4)))
     ;; it does not take 0, and asks again
     `("(off (setq s (half)) 1.0) (gone (entlast)) (command \"_.SURFOFFSET\" s \"\" 0.0 \"\")" (,round ("SURFACE" 125.664d0 4)))
     '("(command \"_.REGION\" (pl 1 '((10 0.0 0.0) (10 10.0 0.0) (10 10.0 6.0) (10 0.0 6.0))) \"\") (off (entlast) 1.0)"
       (("REGION" 60d0 4) ("SURFACE" 60d0 4))))
    ;; it is in front, on both sides of the corner: the box of the offset of an angle
    (is (equal "(\"0.000\" \"-1.000\" \"0.000\" \"11.000\" \"6.000\" \"8.000\")"
               (%activex-print :autocad-2022 (concatenate 'string *sheet-prelude* *modelling-prelude* "(off (angle1) 1.0) (corners (entlast))"))))))

(test areas-of-surfaces-trimmed
  (flet ((trim (setup cut picks what &key (options "") (sheet "(plane 0.0 0.0 10.0 6.0)") (more "(setq d c)"))
           ;; what cuts stays: it is taken away before the look
           (%modelling-gives (list (format nil "(setq s ~A h (cdr (assoc 5 (entget s)))) ~A (setq c ~A) ~A (command \"_.SURFTRIM\" ~A s \"\" c d \"\" ~A \"\")
                                                (if (not (equal h (cdr (assoc 5 (entget s))))) (exit)) (gone c) (gone d)"
                                           sheet setup cut more options picks)
                                   what))))
    (trim "" "(ln '(4.0 -1.0 0.0) '(4.0 9.0 0.0))" "'(2.0 3.0 0.0)" '(("PLANESURFACE" 36d0 4)))
    ;; what is above goes down on it
    (trim "" "(ln '(4.0 -1.0 5.0) '(4.0 9.0 5.0))" "'(8.0 3.0 0.0)" '(("PLANESURFACE" 24d0 4)))
    (trim "" "(ci 5.0 3.0 2.0)" "'(5.0 3.0 0.0)" '(("PLANESURFACE" 47.4336d0 5)))
    (trim "" "(ci 5.0 3.0 2.0)" "'(1.0 1.0 0.0)" '(("PLANESURFACE" 12.5664d0 1)))
    (trim "" "(wall)" "'(5.0 1.0 0.0)" '(("PLANESURFACE" 30d0 4)))
    ;; a line that is too short goes on, unless Extend is No, which is remembered
    (trim "" "(ln '(4.0 1.0 0.0) '(4.0 5.0 0.0))" "'(2.0 3.0 0.0)" '(("PLANESURFACE" 36d0 4)))
    (trim "" "(ln '(4.0 1.0 0.0) '(4.0 5.0 0.0))" "'(2.0 3.0 0.0)" '(("PLANESURFACE" 60d0 4)) :options "\"_E\" \"_N\"")
    ;; several areas, those between two lines or in the corner of an arc, a polyline
    (flet ((two (picks what) (trim "" "(ln '(3.0 -1.0 0.0) '(3.0 9.0 0.0))" picks what :more "(setq d (ln '(7.0 -1.0 0.0) '(7.0 9.0 0.0)))")))
      (two "'(5.0 3.0 0.0)" '(("PLANESURFACE" 36d0 8)))
      (two "'(1.0 3.0 0.0) '(9.0 3.0 0.0)" '(("PLANESURFACE" 24d0 4)))
      ;; the last one stays
      (two "'(1.0 3.0 0.0) '(9.0 3.0 0.0) '(5.0 3.0 0.0)" '(("PLANESURFACE" 24d0 4)))
      (two "'(1.0 3.0 0.0) \"_U\" '(9.0 3.0 0.0)" '(("PLANESURFACE" 42d0 4)))
      (two "'(30.0 3.0 0.0) '(9.0 3.0 0.0)" '(("PLANESURFACE" 42d0 4))))
    (trim "" "(ln '(3.0 -1.0 0.0) '(3.0 9.0 0.0))" "'(1.0 1.0 0.0)" '(("PLANESURFACE" 54d0 6)) :more "(setq d (ln '(-1.0 2.0 0.0) '(12.0 2.0 0.0)))")
    (trim "" "(pl 0 '((10 3.0 1.0) (10 3.0 3.0) (10 8.0 3.0)))" "'(8.0 1.0 0.0)" '(("PLANESURFACE" 39d0 6)))
    (trim "" "(arc '(5.0 0.0 0.0) 3.0 1.0 2.0)" "'(5.0 1.0 0.0)" '(("PLANESURFACE" 45.8628d0 6)))
    (trim "" "(sheet 3.0)" "'(5.0 0.0 5.0)" '(("EXTRUDEDSURFACE" 48d0 7)) :sheet "(angle1)")
    (trim "" "(ln '(4.0 -1.0 0.0) '(4.0 9.0 0.0))" "'(2.0 3.0 0.0)" '(("REGION" 36d0 4))
          :sheet "(progn (command \"_.REGION\" (pl 1 '((10 0.0 0.0) (10 10.0 0.0) (10 10.0 6.0) (10 0.0 6.0))) \"\") (entlast))")
    ;; the projections; None cuts too
    (dolist (project '("_N" "_U" "_A"))
      (trim "" "(ln '(4.0 -1.0 5.0) '(4.0 9.0 5.0))" "'(2.0 3.0 0.0)" '(("PLANESURFACE" 36d0 4)) :options (format nil "\"_PRO\" \"~A\"" project)))
    (let ((lean "(command \"_.VPOINT\" '(1.0 -1.0 1.0)) (command \"_.ZOOM\" \"_W\" '(-40.0 -40.0 0.0) '(40.0 40.0 0.0))"))
      (trim lean "(ln '(4.0 -1.0 5.0) '(4.0 9.0 5.0))" "'(2.0 3.0 0.0)" '(("PLANESURFACE" 60d0 4)))
      ;; a flat curve goes at a right angle to its plane, not with the view
      (trim lean "(progn (entmake '((0 . \"CIRCLE\") (10 5.0 3.0 5.0) (40 . 2.0))) (entlast))" "'(5.0 3.0 0.0)" '(("PLANESURFACE" 47.4336d0 5)))
      (trim lean "(ln '(4.0 -1.0 1.0) '(4.0 9.0 1.0))" "'(0.5 3.0 0.0)" '(("PLANESURFACE" 42d0 4)) :options "\"_PRO\" \"_V\"")
      (trim lean "(sheet 3.0)" "'(1.0 0.0 1.0)" '(("EXTRUDEDSURFACE" 62.8319d0 4)) :sheet "(half)"))
    ;; seen from above, the upper part is the one that is picked
    (trim "" "(sheet 3.0)" "'(5.0 4.0 1.0)" '(("EXTRUDEDSURFACE" 37.6991d0 4)) :sheet "(half)")))

(test solids-of-what-surfaces-enclose
  (%modelling-gives
   '("(command \"_.SURFSCULPT\" (ring) (sheet 1.0) (sheet 5.0) \"\")" (("3DSOLID" 240d0 12)))
   '("(command \"_.SURFSCULPT\" (ring) (plane 0.0 0.0 10.0 6.0) (lift (plane 0.0 0.0 10.0 6.0) 8.0) \"\")" (("3DSOLID" 480d0 12)))
   ;; it is open: nothing changes
   '("(command \"_.SURFSCULPT\" (ring) (sheet 1.0) \"\")" (("EXTRUDEDSURFACE" 256d0 12) ("PLANESURFACE" 625d0 4)))
   '("(command \"_.SURFSCULPT\" (box 0.0 0.0 0.0 4.0 4.0 4.0) \"\")" (("3DSOLID" 64d0 12)))
   '("(command \"_.SURFSCULPT\" (half) (plane 0.0 0.0 10.0 6.0) (lift (plane 0.0 0.0 10.0 6.0) 8.0) (wall) \"\")" (("3DSOLID" 29.0119d0 6)))
   ;; what is apart from each other is one solid; what is in another one is lost
   '("(command \"_.SURFSCULPT\" (box 0.0 0.0 0.0 4.0 4.0 4.0) (box 10.0 2.0 2.0 4.0 4.0 4.0) \"\")" (("3DSOLID" 128d0 24)))
   '("(command \"_.SURFSCULPT\" (box 0.0 0.0 0.0 4.0 4.0 4.0) (box 1.0 1.0 1.0 2.0 2.0 2.0) \"\")" (("3DSOLID" 64d0 12)))
   '("(command \"_.SURFSCULPT\" (box 0.0 0.0 0.0 4.0 4.0 4.0) (box 2.0 2.0 2.0 4.0 4.0 4.0) \"\")" (("3DSOLID" 120d0 30)))
   ;; no walls inside
   '("(command \"_.SURFSCULPT\" (ring) (sheet 1.0) (sheet 5.0) (sheet 7.0) \"\")" (("3DSOLID" 360d0 12)))
   '("(command \"_.SURFSCULPT\" (box 0.0 0.0 0.0 10.0 6.0 5.0) (sheet 2.0) \"\")" (("3DSOLID" 300d0 12)))))

(test patches-of-flat-curves
  (%modelling-gives
   '("(command \"_.SURFPATCH\" \"_CU\" (setq c (ci 5.0 3.0 2.0)) \"\" \"\") (gone c)" (("SURFACE" 12.5664d0 1)))
   '("(command \"_.SURFPATCH\" \"_CU\" (setq c (pl 1 '((10 0.0 0.0) (10 10.0 0.0) (10 10.0 6.0)))) \"\" \"\") (gone c)" (("SURFACE" 30d0 3)))
   '("(command \"_.SURFPATCH\" \"_CU\" (setq a (ln '(0.0 0.0 0.0) '(6.0 0.0 0.0))) (setq b (ln '(6.0 0.0 0.0) '(6.0 4.0 0.0))) (setq c (ln '(6.0 4.0 0.0) '(0.0 0.0 0.0))) \"\" \"\")
      (mapcar 'gone (list a b c))" (("SURFACE" 12d0 3)))
   ;; one outline only, and a closed one
   '("(command \"_.SURFPATCH\" \"_CU\" (setq a (ci 5.0 3.0 2.0)) (setq b (ci 5.0 3.0 1.0)) \"\") (while (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command)) (mapcar 'gone (list a b))" ())
   '("(command \"_.SURFPATCH\" \"_CU\" (setq a (arc '(5.0 0.0 0.0) 4.0 0.0 pi)) \"\") (while (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command)) (gone a)" ())))

(test the-perimeter-of-a-surface-is-the-length-of-its-edges
  ;; an edge between two faces counts once; the three products agree
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (loop for (source length) in '(("(table)" "32.000") ("(wall)" "36.000") ("(angle1)" "56.000") ("(half)" "41.133") ("(turned)" "41.133")
                                   ("(box 0.0 0.0 0.0 4.0 4.0 4.0)" "0.000"))
          do (is (string-equal (format nil "~S" length)
                               (%activex-print dialect (format nil "~A (setq e ~A) (command \"_.AREA\" \"_O\" e) (rtos (getvar \"PERIMETER\") 2 3)" *sheet-prelude* source)))
                 "~A of ~A" dialect source))))
