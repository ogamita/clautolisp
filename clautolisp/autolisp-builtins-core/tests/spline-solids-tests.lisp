;;;; spline-solids-tests.lisp -- Solids and surfaces whose sides are splines. The numbers are those of AutoCAD 2022, but for what is said
;;;; to be BricsCAD V25's: probes/sunset/probe-spline-solids.lsp, probe-spline-surfaces.lsp and probe-spline-seams.lsp.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter *spline-solid-prelude*
  "(setq smooth '((5.0 0.0 0.0) (10.0 0.0 0.0) (12.0 5.0 0.0) (5.0 9.0 0.0) (-2.0 5.0 0.0) (0.0 0.0 0.0) (5.0 0.0 0.0)))
   (defun run (l) (apply 'command l) (repeat 6 (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))) (entlast))
   (defun dome () (rg (list (sp hill nil) (ln '(0.0 0.0 0.0) '(10.0 0.0 0.0)))))
   (defun ex (e h) (run (list \"_.EXTRUDE\" e \"\" h)))
   (defun cube (a b) (run (list \"_.BOX\" a b)))
   (defun less (a b) (run (list \"_.SUBTRACT\" a \"\" b \"\")))
   (defun turned (e a) (run (list \"_.REVOLVE\" e \"\" '(-15.0 0.0 0.0) '(-15.0 10.0 0.0) a)))
   (defun ball () (run (list \"_.REVOLVE\" (dome) \"\" '(0.0 0.0 0.0) '(10.0 0.0 0.0) 360.0)))
   (defun slice (e plane p) (run (list \"_.SLICE\" e \"\" plane p \"_B\")))
   (defun is-form (e) (wcmatch (kind e) \"3DSOLID,*SURFACE,REGION\"))
   (defun tell (e) (command \"_.AREA\" \"_O\" e)
     (if (= \"3DSOLID\" (kind e)) (list \"3DSOLID\" (rtos (vla-get-volume (vlax-ename->vla-object e)) 2 4) (rtos (getvar \"AREA\") 2 4))
       (list (kind e) (rtos (getvar \"AREA\") 2 4) (rtos (getvar \"PERIMETER\") 2 4))))
   (defun solids () (mapcar 'tell (vl-remove-if-not 'is-form (all))))
   (defun apart () (foreach e (all) (if (is-form e) (command \"_.EXPLODE\" e \"\"))) (solids))
   (defun surf (l) (run (append (list (car l) \"_MO\" \"_SU\") (cdr l)))) ")

(defun %spline-solids-give (dialects &rest cases)
  (dolist (dialect dialects) (loop for (source expected) in cases do (%spline-regions-as dialect (concatenate 'string *spline-solid-prelude* source) expected))))

(test solids-of-splines
  (%spline-solids-give '(:autocad-2022)
   '("(ex (sp leaf nil) 5.0) (solids)" (("3DSOLID" 288.118d0 252.811d0)))
   '("(ex (sp leaf nil) 5.0) (apart)" (("REGION" 57.6235d0 27.5128d0) ("REGION" 57.6235d0 27.5128d0) ("SURFACE" 137.564d0 55.0256d0)))
   '("(ex (sp smooth nil) 5.0) (apart)" (("REGION" 67.2058d0 29.829d0) ("REGION" 67.2058d0 29.829d0) ("SURFACE" 149.145d0 59.658d0)))
   '("(ex (sp leaf '(1.0 2.0 1.0 0.5 1.0 3.0 1.0)) 5.0) (solids)" (("3DSOLID" 293.922d0 255.644d0)))
   '("(ex (rg (list (sp leaf nil))) 5.0) (solids)" (("3DSOLID" 288.118d0 252.811d0)))
   '("(ex (dome) 5.0) (solids)" (("3DSOLID" 192.375d0 205.48d0)))
   '("(ex (dome) -5.0) (solids)" (("3DSOLID" 192.375d0 205.48d0)))
   '("(run (list \"_.EXTRUDE\" (dome) \"\" \"_D\" '(0.0 0.0 0.0) '(2.0 1.0 5.0))) (solids)" (("3DSOLID" 192.375d0 210.293d0)))
   '("(turned (sp leaf nil) 360.0) (solids)" (("3DSOLID" 7117.27d0 3388.41d0)))
   '("(turned (sp leaf nil) 90.0) (solids)" (("3DSOLID" 1779.32d0 962.35d0)))
   '("(ball) (solids)" (("3DSOLID" 534.982d0 320.717d0)))
   '("(run (list \"_.SWEEP\" (rg (list (sp leaf nil))) \"\" (ln '(30.0 0.0 0.0) '(30.0 0.0 9.0)))) (solids)" (("3DSOLID" 518.612d0 362.862d0))))
  ;; the length of the edges of a side has the line where it begins on BricsCAD, and a solid of one side falls apart into the lines there
  (%spline-solids-give '(:bricscad-v25)
   '("(ex (sp leaf nil) 5.0) (apart)" (("REGION" 57.6235d0 27.5128d0) ("REGION" 57.6235d0 27.5128d0) ("SURFACE" 137.558d0 60.0256d0)))
   '("(ball) (apart) (mapcar '(lambda (e) (list (kind e) (rtos (long e) 2 4) 1)) (all))" (("SPLINE" 15.7061d0 1) ("SPLINE" 15.7061d0 1)))
   '("(turned (sp leaf nil) 360.0) (apart) (mapcar '(lambda (e) (list (kind e) (rtos (long e) 2 2) 1)) (all))"
     (("CIRCLE" 94.25d0 1) ("CIRCLE" 94.25d0 1) ("SPLINE" 27.51d0 1) ("SPLINE" 27.51d0 1)))))

(test surfaces-of-splines
  (%spline-solids-give '(:autocad-2022)
   '("(surf (list \"_.EXTRUDE\" (sp hill nil) \"\" 5.0)) (solids)" (("EXTRUDEDSURFACE" 78.5296d0 41.4119d0)))
   '("(surf (list \"_.EXTRUDE\" (sp leaf nil) \"\" 5.0)) (solids)" (("EXTRUDEDSURFACE" 137.564d0 55.0256d0)))
   '("(surf (list \"_.REVOLVE\" (sp hill nil) \"\" '(-15.0 0.0 0.0) '(-15.0 10.0 0.0) 90.0)) (solids)" (("REVOLVEDSURFACE" 496.573d0 94.2437d0)))
   '("(surf (list \"_.REVOLVE\" (sp hill nil) \"\" '(-15.0 0.0 0.0) '(-15.0 10.0 0.0) 360.0)) (solids)" (("REVOLVEDSURFACE" 1986.29d0 251.327d0)))
   '("(surf (list \"_.REVOLVE\" (sp leaf nil) \"\" '(-15.0 0.0 0.0) '(-15.0 10.0 0.0) 90.0)) (solids)" (("REVOLVEDSURFACE" 847.103d0 55.0256d0)))
   '("(surf (list \"_.SWEEP\" (sp hill nil) \"\" (ln '(30.0 0.0 0.0) '(30.0 0.0 9.0)))) (solids)" (("SWEPTSURFACE" 141.353d0 49.4119d0))))
  (%spline-solids-give '(:bricscad-v25)
   '("(surf (list \"_.EXTRUDE\" (sp leaf nil) \"\" 5.0)) (solids)" (("EXTRUDEDSURFACE" 137.558d0 60.0256d0)))
   '("(surf (list \"_.REVOLVE\" (sp hill nil) \"\" '(-15.0 0.0 0.0) '(-15.0 10.0 0.0) 360.0)) (solids)" (("REVOLVEDSURFACE" 1986.2657d0 267.0333d0)))))

(test the-spline-that-a-surface-keeps
  (flet ((hex (dialect source)
           (%activex-print dialect (concatenate 'string *spline-region-prelude* *spline-solid-prelude* source
                                                "(setq l (entget (entlast)) l (member '(90 . 36) l)) (list (cdr (cadr l)) (cdr (caddr l)) (cdr (assoc 46 (cdr (cdr (cdr (member '(46 . 1.0) l))))))
                                                   (mapcar 'rtos (mapcar 'cdr (vl-remove-if-not '(lambda (x) (= 46 (car x))) l))))"))))
    ;; as the products have it, to the last bit
    (is (search "40643D0304AEB13740597089F1777BAFB3BEF9B67A84A0AAA4000000000000004000000000000000100000000000000004000000000000000102A000000000000001000000000000001440800000000000018400000000000000610200000000000008900000000000000104080000000000002440ACCC"
                (hex :autocad-2022 "(surf (list \"_.EXTRUDE\" (sp hill nil) \"\" 5.0))")))
    (is (search "40643D0302457DE4D796BBD1F0915F7935E5AEF47C84A0AAA4000000000000004000000000000000100000000000000004000000000000000102A000000000000001000000000000001440800000000000018400000000000000610200000000000008900000000000000104080000000000002440A0"
                (hex :bricscad-v25 "(surf (list \"_.EXTRUDE\" (sp hill nil) \"\" 5.0))")))
    ;; the middle of a closed one: of 20 places, the end being one of them when there is a corner
    (is (search "\"5.3332\"" (hex :autocad-2022 "(surf (list \"_.EXTRUDE\" (sp leaf nil) \"\" 5.0))")))
    (is (search "\"4.1250\"" (hex :autocad-2022 "(surf (list \"_.EXTRUDE\" (sp smooth nil) \"\" 5.0))")))))

(test solids-of-splines-put-together
  (%spline-solids-give '(:autocad-2022)
   '("(less (ex (sp smooth nil) 5.0) (cube '(5.0 -5.0 -1.0) '(20.0 20.0 9.0))) (solids)" (("3DSOLID" 168.014d0 180.111d0)))
   '("(run (list \"_.UNION\" (ex (sp smooth nil) 5.0) (cube '(5.0 2.0 0.0) '(20.0 4.0 5.0)) \"\")) (solids)" (("3DSOLID" 431.69d0 418.42d0)))
   ;; where the profile begins, on a smooth place and at a corner
   '("(less (ex (sp smooth nil) 5.0) (cube '(4.0 -1.0 1.0) '(6.0 1.0 3.0))) (solids)" (("3DSOLID" 332.075d0 291.36d0)))
   '("(less (ex (sp smooth nil) 5.0) (cube '(4.0 -1.0 -1.0) '(6.0 1.0 9.0))) (solids)" (("3DSOLID" 326.146d0 289.232d0)))
   '("(less (ex (sp leaf nil) 5.0) (cube '(-1.0 -1.0 1.0) '(1.0 1.0 3.0))) (solids)" (("3DSOLID" 285.673d0 255.89d0)))
   '("(run (list \"_.UNION\" (ex (sp smooth nil) 5.0) (cube '(4.5 -2.0 1.5) '(5.5 2.0 4.5)) \"\")) (solids)" (("3DSOLID" 342.036d0 299.614d0)))
   '("(setq c (run (list \"_.CYLINDER\" '(5.0 4.0 2.5) 1.0 \"_A\" '(5.0 -10.0 2.5)))) (less (ex (sp smooth nil) 5.0) c) (solids)" (("3DSOLID" 323.489d0 308.574d0)))))

(test solids-of-splines-sliced
  (%spline-solids-give '(:autocad-2022)
   '("(slice (ex (sp smooth nil) 5.0) \"_XY\" '(50.0 50.0 2.0)) (solids)" (("3DSOLID" 201.617d0 223.904d0) ("3DSOLID" 134.413d0 194.075d0)))
   '("(slice (ex (sp smooth nil) 5.0) \"_YZ\" '(7.0 50.0 50.0)) (solids)" (("3DSOLID" 243.102d0 227.951d0) ("3DSOLID" 92.9255d0 127.451d0)))
   '("(run (list \"_.SLICE\" (ex (sp smooth nil) 5.0) \"\" \"_3\" '(0.0 50.0 1.0) '(10.0 50.0 4.0) '(0.0 60.0 1.0) \"_B\")) (solids)"
     (("3DSOLID" 168.015d0 211.94d0) ("3DSOLID" 168.012d0 211.939d0)))
   '("(slice (turned (sp leaf nil) 360.0) \"_XY\" '(50.0 50.0 0.0)) (solids)" (("3DSOLID" 3558.64d0 1809.46d0) ("3DSOLID" 3558.64d0 1809.46d0)))
   '("(slice (turned (sp leaf nil) 360.0) \"_ZX\" '(50.0 3.0 50.0)) (solids)" (("3DSOLID" 3295.29d0 2739.51d0) ("3DSOLID" 3821.89d0 2877.91d0)))
   '("(slice (turned (sp leaf nil) 90.0) \"_ZX\" '(50.0 3.0 50.0)) (solids)" (("3DSOLID" 823.831d0 737.217d0) ("3DSOLID" 955.487d0 782.394d0)))
   '("(slice (ball) \"_YZ\" '(3.0 0.0 0.0)) (solids)" (("3DSOLID" 446.916d0 302.053d0) ("3DSOLID" 88.1178d0 152.6d0)))
   '("(slice (ball) \"_XY\" '(0.0 0.0 0.0)) (solids)" (("3DSOLID" 267.49d0 237.306d0) ("3DSOLID" 267.491d0 237.306d0)))
   '("(slice (ball) \"_XY\" '(0.0 0.0 1.0)) (solids)" (("3DSOLID" 191.79d0 202.38d0) ("3DSOLID" 343.187d0 265.122d0)))))

(test solids-of-splines-in-a-file
  ;; both forms of the text: before R2007 it has the net of the whole surface
  (dolist (version '("2000" "2018"))
    (%spline-solids-give '(:autocad-2022)
     (list (format nil "(less (ex (sp leaf nil) 5.0) (cube '(-1.0 -1.0 1.0) '(1.0 1.0 3.0))) (turned (sp leaf nil) 90.0) (slice (ball) \"_YZ\" '(3.0 0.0 0.0))
        (setq f (strcat (vl-filename-mktemp \"spsol\") \".dxf\")) (command \"_.DXFOUT\" f \"_V\" ~S 16) (foreach e (all) (entdel e)) (command \"_.DXFIN\" f) (vl-file-delete f) (solids)" version)
           '(("3DSOLID" 285.673d0 255.89d0) ("3DSOLID" 1779.32d0 962.35d0) ("3DSOLID" 446.916d0 302.053d0) ("3DSOLID" 88.1178d0 152.6d0))))))

(defun %last-body-lines (source)
  "The lines of the text of the last entity that SOURCE makes under BricsCAD V25, as ENTGET has them there."
  (let ((*read-eval* nil))
    (clautolisp.drawing::acis-lines
     (read-from-string (%activex-print :bricscad-v25 (concatenate 'string *spline-region-prelude* *spline-solid-prelude* source
                                                                  "(setq r nil) (foreach x (entget (entlast)) (if (member (car x) '(1 3)) (setq r (cons x r)))) (reverse r)"))))))

(defun %pcurves-of (source)
  "The (DEGREE CLOSURE KNOTS CONTROLS) of the edges in the parameters of the spline surfaces, as they go into the file of the last entity."
  (loop for record in (clautolisp.drawing::%with-pcurves (clautolisp.drawing::acis-typed-records (%last-body-lines source)))
        when (equal "pcurve" (first record)) collect (butlast (cdr (seventh record)))))

(test the-edges-in-the-parameters-of-a-spline-surface
  ;; AREA of AutoCAD fails on a solid of a file that has none: probes/sunset/probe-spline-solids-files.lsp has what it writes itself
  (flet ((gives (source expected)
           ;; an edge may go the other way, so not the knots
           (let ((got (mapcar (lambda (one) (list (first one) (second one) (fourth one))) (%pcurves-of source))))
             (flet ((same (a b)
                      (labels ((flat (x) (cond ((null x) '()) ((consp x) (append (flat (first x)) (flat (rest x)))) (t (list x)))))
                        (let ((a (flat a)) (b (flat b))) (and (= (length a) (length b)) (every (lambda (x y) (< (abs (- x y)) 1d-6)) a b))))))
               (is (and (= (length got) (length expected)) (loop for one in expected always (find one got :test #'same))) "~A gives ~S" source got)))))
    (gives "(ex (sp leaf nil) 5.0)"
           '((1 1 ((0 0) (4 0))) (1 0 ((4 0) (4 5))) (1 0 ((0 5) (0 0))) (1 1 ((4 5) (0 5)))))
    (gives "(ex (sp smooth nil) 5.0)"
           '((1 2 ((0 0) (4 0))) (1 0 ((4 0) (4 5))) (1 0 ((0 5) (0 0))) (1 2 ((4 5) (0 5))))))
  ;; a side that goes all the way around, with a hole: its line of beginning is there twice, at both ends of the turn
  (let ((lines (remove 1 (%pcurves-of "(run (list \"_.SLICE\" (ball) \"\" \"_XY\" '(0.0 0.0 1.0) '(0.0 0.0 -9.0)))") :key #'first :test-not #'eql)))
    (is (= 2 (length lines)))
    (is (equal '(0 6283) (sort (loop for (nil nil nil ((nil v))) in lines collect (round (* 1000 v))) #'<)))))

(test the-text-of-bricscad-in-an-older-file
  ;; AutoCAD 2022 refuses that of version 7 when it has a spline surface, and takes it otherwise
  (flet ((versions (lines)
           (loop for format in '("AC1015" "AC1018" "AC1021" "AC1024") collect (parse-integer (first (clautolisp.drawing::acis-lines-for-format lines format)) :junk-allowed t))))
    (is (equal '(400 20800 21200 21500) (versions (%last-body-lines "(ex (sp leaf nil) 5.0)"))))
    (is (equal '(400 700 700 700) (versions (%last-body-lines "(cube '(0.0 0.0 0.0) '(1.0 2.0 3.0))"))))))

;;; The numbers are those of probes/sunset/probe-spline-solids-edited.lsp, -2 and -3.
(defparameter *spline-edit-prelude*
  "(defun solid (e) (run (list \"_.EXTRUDE\" \"_MO\" \"_SO\" e \"\" 5.0)))
   (defun hills () (surf (list \"_.EXTRUDE\" (sp hill nil) \"\" 5.0)))
   (defun lifted (l k) (sp (mapcar '(lambda (p) (list (* k (car p)) (* k (cadr p)) 5.0)) l) nil))
   (defun flat () (bx -5.0 -5.0 15.0 15.0) (rg (list (entlast))) (run (list \"_.CONVTOSURFACE\" (entlast) \"\"))) ")

(defun %spline-edits-give (dialects &rest cases)
  (apply #'%spline-solids-give dialects (loop for (source expected) in cases collect (list (concatenate 'string *spline-edit-prelude* source) expected))))

(test solids-of-splines-with-other-sides
  (%spline-edits-give '(:autocad-2022)
   '("(solid (sp leaf nil)) (run (list \"_.SOLIDEDIT\" \"_F\" \"_E\" '(5.0 3.0 5.0) \"\" 2.0 0.0 \"\" \"\")) (solids)" (("3DSOLID" 403.365d0 307.837d0)))
   '("(solid (sp leaf nil)) (run (list \"_.SOLIDEDIT\" \"_F\" \"_O\" '(5.0 3.0 5.0) \"\" 2.0 \"\" \"\")) (solids)" (("3DSOLID" 403.371d0 307.839d0)))
   '("(run (list \"_.SOLIDEDIT\" \"_B\" \"_S\" (solid (sp smooth nil)) \"\" 0.5 \"\" \"\")) (solids)" (("3DSOLID" 123.73d0 496.45d0)))
   ;; both leave it as it is
   '("(run (list \"_.FILLETEDGE\" \"_R\" 0.5 (list (solid (sp smooth nil)) '(5.0 0.0 5.0)) \"\" \"\")) (solids)" (("3DSOLID" 336.028d0 283.556d0)))
   '("(run (list \"_.LOFT\" \"_MO\" \"_SO\" (sp leaf nil) (lifted leaf 1.0) \"\" \"\")) (solids)" (("3DSOLID" 288.118d0 252.811d0))))
  (%spline-edits-give '(:bricscad-v25)
   '("(solid (sp leaf nil)) (run (list \"_.SOLIDEDIT\" \"_F\" \"_O\" '(5.0 3.0 5.0) \"\" 2.0 \"\" \"\")) (solids)" (("3DSOLID" 403.3673d0 307.8759d0)))
   ;; the offset of an outline with a corner is cut where it crosses itself
   '("(run (list \"_.SOLIDEDIT\" \"_B\" \"_S\" (solid (sp leaf nil)) \"\" 0.5 \"\" \"\")) (solids)" (("3DSOLID" 109.4179d0 439.4141d0)))
   '("(setq s (cube '(-2.0 -2.0 -3.0) '(11.0 9.0 0.0))) (run (list \"_.IMPRINT\" s (sp leaf nil) \"_Y\" \"\")) (apart)"
     (("REGION" 143d0 48d0) ("REGION" 33d0 28d0) ("REGION" 33d0 28d0) ("REGION" 39d0 32d0) ("REGION" 39d0 32d0) ("REGION" 57.6474d0 27.5128d0) ("REGION" 85.3526d0 75.5128d0)))
   '("(run (list \"_.LOFT\" \"_MO\" \"_SO\" (sp leaf nil) (lifted leaf 1.0) \"\" \"\")) (solids)" (("3DSOLID" 288.1191d0 252.8527d0)))))

(test surfaces-of-splines-changed
  (%spline-edits-give '(:autocad-2022)
   '("(run (list \"_.CONVTOSURFACE\" (solid (sp leaf nil)) \"\")) (solids)" (("SURFACE" 252.811d0 55.0256d0)))
   '("(run (list \"_.THICKEN\" (hills) \"\" 1.0)) (solids)" (("3DSOLID" 72.2394d0 183.375d0)))
   '("(run (list \"_.SURFOFFSET\" (hills) \"\" 1.0)) (solids)" (("EXTRUDEDSURFACE" 78.5296d0 41.4119d0) ("SURFACE" 65.9491d0 36.3803d0)))
   '("(run (list \"_.SURFOFFSET\" (hills) \"\" -1.0)) (solids)" (("EXTRUDEDSURFACE" 78.5296d0 41.4119d0) ("SURFACE" 91.1102d0 46.4434d0)))
   '("(setq f (flat)) (run (list \"_.SURFTRIM\" f \"\" (sp leaf nil) \"\" '(5.0 3.0 0.0) \"\")) (solids)" (("PLANESURFACE" 342.369d0 107.513d0)))
   '("(setq f (flat)) (run (list \"_.SURFTRIM\" f \"\" (sp leaf nil) \"\" '(-3.0 -3.0 0.0) \"\")) (solids)" (("PLANESURFACE" 57.6255d0 27.513d0)))
   ;; an open one goes on straight at its ends
   '("(setq f (flat)) (run (list \"_.SURFTRIM\" f \"\" (sp '((3.0 0.0 0.0) (8.0 2.0 0.0) (2.0 4.0 0.0) (4.0 9.0 0.0)) nil) \"\" '(-3.0 3.0 0.0) \"\")) (solids)"
     (("PLANESURFACE" 243.65d0 75.8455d0)))
   '("(run (list \"_.THICKEN\" (surf (list \"_.REVOLVE\" (sp hill nil) \"\" '(-15.0 0.0 0.0) '(-15.0 5.0 0.0) 90.0)) \"\" 1.0)) (solids)"
     (("3DSOLID" 536.978d0 1170.82d0)))))

;;; The numbers are those of probes/sunset/probe-spline-ruled.lsp, -2 and probe-taper-of-open-curves.lsp.
(defparameter *spline-ruled-prelude*
  "(setq drop '((1.0 1.0 0.0) (6.0 0.0 0.0) (9.0 4.0 0.0) (7.0 7.0 0.0) (6.0 9.0 0.0) (3.0 7.0 0.0) (0.0 6.0 0.0) (1.0 1.0 0.0)))
   (defun taper (e a) (run (list \"_.EXTRUDE\" \"_MO\" \"_SO\" e \"\" \"_T\" a 3.0)))
   (defun loft (a b) (run (list \"_.LOFT\" \"_MO\" \"_SO\" a b \"\" \"\")))
   (defun disc (z) (entmake (list '(0 . \"CIRCLE\") (list 10 5.0 4.0 z) '(40 . 3.0))) (entlast))
   (defun half () (entmake '((0 . \"ARC\") (10 5.0 0.0 0.0) (40 . 5.0) (50 . 0.0) (51 . 3.141592653589793)))
     (rg (list (entlast) (ln '(0.0 0.0 0.0) '(10.0 0.0 0.0)))))
   (defun again (v / f) (setq f (strcat (vl-filename-mktemp \"spsol\") \".dxf\")) (command \"_.DXFOUT\" f \"_V\" v 16)
     (foreach e (all) (entdel e)) (command \"_.DXFIN\" f) (vl-file-delete f)) ")

(defun %spline-ruled-give (dialects &rest cases)
  (apply #'%spline-edits-give dialects (loop for (source expected) in cases collect (list (concatenate 'string *spline-ruled-prelude* source) expected))))

(test outlines-with-splines-that-get-smaller-or-larger
  (%spline-ruled-give '(:autocad-2022 :bricscad-v25)
   '("(taper (sp smooth nil) 3.0) (solids)" (("3DSOLID" 194.66d0 217.925d0)))
   '("(taper (sp smooth nil) -3.0) (solids)" (("3DSOLID" 208.729d0 230.273d0)))
   '("(taper (sp leaf nil) 3.0) (solids)" (("3DSOLID" 166.462d0 192.139d0)))
   '("(taper (sp leaf nil) -3.0) (solids)" (("3DSOLID" 179.431d0 203.786d0)))
   '("(taper (dome) 3.0) (solids)" (("3DSOLID" 109.462d0 148.332d0)))
   '("(taper (dome) -3.0) (solids)" (("3DSOLID" 121.587d0 160.211d0)))
   ;; where a line meets an arc
   '("(taper (half) 5.0) (solids)" (("3DSOLID" 107.936d0 146.621d0)))
   '("(taper (half) -5.0) (solids)" (("3DSOLID" 128.176d0 165.76d0)))))

(test lofts-between-splines
  (%spline-ruled-give '(:autocad-2022 :bricscad-v25)
   '("(loft (sp leaf nil) (lifted leaf 0.5)) (solids)" (("3DSOLID" 168.069d0 188.71d0)))
   '("(loft (sp smooth nil) (lifted smooth 0.5)) (solids)" (("3DSOLID" 196.016d0 214.306d0)))
   '("(loft (disc 0.0) (lifted leaf 1.0)) (solids)" (("3DSOLID" 207.343d0 206.392d0)))
   '("(loft (sp leaf nil) (lifted drop 1.0)) (solids)" (("3DSOLID" 243.168d0 232.37d0)))
   '("(loft (sp leaf nil) (lifted leaf 1.0)) (solids)" (("3DSOLID" 288.118d0 252.811d0))))
  ;; a curve with a corner and one without are not paired alike
  (%spline-ruled-give '(:autocad-2022)
   '("(loft (sp smooth nil) (lifted leaf 1.0)) (solids)" (("3DSOLID" 312.027d0 270.267d0)))
   '("(loft (sp smooth nil) (disc 5.0)) (solids)" (("3DSOLID" 231.131d0 223.434d0))))
  (%spline-ruled-give '(:bricscad-v25)
   '("(loft (sp smooth nil) (lifted leaf 1.0)) (solids)" (("3DSOLID" 303.5004d0 268.3673d0)))))

(test ruled-solids-in-a-file
  (dolist (version '("2000" "2007" "2010" "2018"))
    (%spline-ruled-give '(:autocad-2022)
     (list (format nil "(taper (sp leaf nil) 3.0) (taper (half) -5.0) (loft (sp smooth nil) (lifted leaf 1.0)) (again ~S)
                        (foreach e (all) (run (list \"_.ROTATE\" e \"\" '(3.0 2.0) 30.0))) (again ~S) (solids)" version version)
           '(("3DSOLID" 166.462d0 192.139d0) ("3DSOLID" 128.176d0 165.76d0) ("3DSOLID" 312.027d0 270.267d0))))))

(test the-side-of-a-taper-of-an-open-curve
  (flet ((gives (dialect source expected)
           (%spline-ruled-give (list dialect)
             (list (concatenate 'string
                                "(defun pl (l n) (entmake (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length l)) '(70 . 0) (cons 210 n))
                                   (mapcar '(lambda (p) (cons 10 p)) l))) (entlast))
                                 (defun sheet (e a) (run (list \"_.EXTRUDE\" \"_MO\" \"_SU\" e \"\" \"_T\" a 3.0))) " source "(solids)")
                   expected))))
    (let ((left "(sheet (pl '((0.0 0.0) (4.0 0.0) (4.0 3.0)) '(0.0 0.0 1.0)) 5.0)") (right "(sheet (pl '((0.0 0.0) (0.0 3.0) (4.0 3.0)) '(0.0 0.0 1.0)) 5.0)")
          (within '(("EXTRUDEDSURFACE" 20.2898d0 22.5209d0))) (without '(("EXTRUDEDSURFACE" 21.8706d0 23.5707d0))))
      ;; AutoCAD goes to the side that the curve bends to, BricsCAD to its left
      (gives :autocad-2022 left within) (gives :autocad-2022 right within) (gives :bricscad-v25 left within) (gives :bricscad-v25 right without)
      (gives :autocad-2022 "(sheet (sp hill nil) 5.0)" '(("EXTRUDEDSURFACE" 46.3034d0 36.7747d0)))
      (gives :bricscad-v25 "(sheet (sp hill nil) 5.0)" '(("EXTRUDEDSURFACE" 48.2917d0 38.0951d0)))
      ;; it turns more to the left, but the area is at its right
      (let ((bent "(sheet (pl '((0.0 0.0) (1.0 3.0) (9.0 3.0) (10.0 0.0) (10.5 0.5) (10.4 1.0) (10.1 1.1)) '(0.0 0.0 1.0)) 5.0)"))
        (gives :autocad-2022 bent '(("EXTRUDEDSURFACE" 48.7763d0 53.5228d0))) (gives :bricscad-v25 bent '(("EXTRUDEDSURFACE" 46.7339d0 52.1664d0))))
      ;; a spline that crosses its chord goes to its left, either way along
      (dolist (dialect '(:autocad-2022 :bricscad-v25))
        (gives dialect "(sheet (sp '((0.0 0.0 0.0) (3.0 3.0 0.0) (6.0 -3.0 0.0) (12.0 4.0 0.0)) nil) 5.0)" '(("EXTRUDEDSURFACE" 40.5967d0 32.9844d0)))
        (gives dialect "(sheet (sp '((12.0 4.0 0.0) (6.0 -3.0 0.0) (3.0 3.0 0.0) (0.0 0.0 0.0)) nil) 5.0)" '(("EXTRUDEDSURFACE" 40.6574d0 33.0247d0)))))))

(test which-way-the-height-of-extrude-goes
  ;; the lowest and the highest z: a curve drawn upside down goes up from the current plane on AutoCAD, a region along its own normal
  (flet ((gives (dialect ucs region expected)
           (let ((text (%activex-print dialect
                         (concatenate 'string *spline-region-prelude* *spline-solid-prelude* ucs
                                      "(entmake '((0 . \"CIRCLE\") (10 5.0 0.0 0.0) (40 . 2.0) (210 0.0 0.0 -1.0)))"
                                      (if region "(rg (list (entlast)))" "")
                                      "(ex (entlast) 3.0) (vla-getboundingbox (vlax-ename->vla-object (entlast)) 'lo 'hi)
                                       (mapcar '(lambda (p) (fix (+ 0.5 (caddr (vlax-safearray->list p))))) (list lo hi))"))))
             (is (string-equal expected text) "~A ~A ~A gives ~A" dialect ucs region text))))
    (gives :autocad-2022 "" nil "(0 3)") (gives :autocad-2022 "" t "(-2 0)") (gives :bricscad-v25 "" nil "(-2 0)")
    (gives :autocad-2022 "(command \"_.UCS\" \"_X\" 180.0)" nil "(-2 0)")))

(test ruled-solids-changed
  ;; probes/sunset/probe-spline-ruled-cut.lsp
  (%spline-ruled-give '(:autocad-2022)
   '("(slice (taper (sp leaf nil) 3.0) \"_XY\" '(50.0 50.0 1.0)) (solids)" (("3DSOLID" 56.9055d0 141.1977d0) ("3DSOLID" 109.556d0 163.3253d0)))
   '("(slice (taper (sp leaf nil) 3.0) \"_YZ\" '(5.0 50.0 50.0)) (solids)" (("3DSOLID" 75.4437d0 111.3337d0) ("3DSOLID" 91.0179d0 126.9996d0)))
   ;; through the place where the outline begins
   '("(slice (taper (sp smooth nil) 3.0) \"_YZ\" '(5.0 50.0 50.0)) (solids)" (("3DSOLID" 97.3298d0 131.4908d0) ("3DSOLID" 97.3298d0 131.4908d0)))
   '("(run (list \"_.SLICE\" (taper (dome) 3.0) \"\" \"_3\" '(0.0 50.0 0.5) '(10.0 50.0 2.5) '(0.0 60.0 0.5) \"_B\")) (solids)" (("3DSOLID" 52.4492d0 108.7329d0) ("3DSOLID" 57.013d0 113.9897d0)))
   '("(slice (loft (sp smooth nil) (disc 5.0)) \"_YZ\" '(3.0 50.0 50.0)) (solids)" (("3DSOLID" 49.3051d0 94.1678d0) ("3DSOLID" 181.8262d0 188.927d0)))
   '("(less (taper (sp leaf nil) 3.0) (cube '(4.0 -9.0 1.0) '(5.5 3.0 2.0))) (solids)" (("3DSOLID" 160.4502d0 212.0966d0)))
   '("(run (list \"_.UNION\" (loft (sp leaf nil) (lifted leaf 0.5)) (cube '(3.0 1.0 1.0) '(20.0 2.0 2.0)) \"\")) (solids)" (("3DSOLID" 180.4522d0 237.9316d0)))
   '("(run (list \"_.INTERSECT\" (taper (dome) 3.0) (cube '(-9.0 -9.0 0.5) '(6.0 3.0 2.0)) \"\")) (solids)" (("3DSOLID" 22.9605d0 55.4474d0)))
   '("(setq c (run (list \"_.CYLINDER\" '(6.0 1.5 1.5) 0.5 \"_A\" '(6.0 -20.0 1.5)))) (less (taper (sp smooth nil) 3.0) c) (solids)" (("3DSOLID" 193.5741d0 222.2549d0)))))
