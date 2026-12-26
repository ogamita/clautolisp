;;;; solid-file-tests.lisp -- STLOUT, ACISOUT, ACISIN and MEASUREGEOM.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter *stl-solids*
  ;; how many triangles AutoCAD 2022 writes: probes/sunset/solid-files-*.scr
  '((12 0.5 "_.BOX" (1.0 1.0 1.0) (3.0 4.0 5.0))
    (148 0.5 "_.CYLINDER" (10.0 10.0 1.0) 3.0 6.0) (300 2.0 "_.CYLINDER" (10.0 10.0 1.0) 3.0 6.0)
    (92 0.1 "_.CYLINDER" (10.0 10.0 1.0) 3.0 6.0) (104 0.25 "_.CYLINDER" (10.0 10.0 1.0) 3.0 6.0)
    (212 1.0 "_.CYLINDER" (10.0 10.0 1.0) 3.0 6.0) (424 4.0 "_.CYLINDER" (10.0 10.0 1.0) 3.0 6.0)
    (92 0.5 "_.CYLINDER" (500.0 500.0 1.0) 0.3 6.0) (108 0.5 "_.CYLINDER" (500.0 500.0 1.0) 1.0 6.0)
    (164 0.5 "_.CYLINDER" (500.0 500.0 1.0) 100.0 6.0) (164 0.5 "_.CYLINDER" (500.0 500.0 1.0) 3.0 0.5)
    (74 0.5 "_.CONE" (10.0 10.0 1.0) 3.0 6.0) (120 0.5 "_.CONE" (500.0 500.0 1.0) 3.0 "_T" 1.0 6.0)
    (130 0.5 "_.CONE" (500.0 500.0 1.0) 30.0 "_T" 10.0 6.0)
    (1368 0.5 "_.SPHERE" (500.0 500.0 200.0) 3.0) (528 0.1 "_.SPHERE" (500.0 500.0 200.0) 3.0)
    (2016 0.5 "_.TORUS" (500.0 500.0 200.0) 8.0 2.0)))

(defun %stl-triangles (file)
  "The triangles of the STL FILE of text, each a list of three corners as they are written."
  (let ((corners (loop for line in (uiop:read-file-lines file)
                       for at = (search "vertex " line)
                       when at collect (string-right-trim (string (code-char 13)) (subseq line (+ at 7))))))
    (loop for (a b c) on corners by #'cdddr collect (list a b c))))

(defun %open-sides (triangles)
  "How many sides of TRIANGLES have no other one that goes the other way."
  (let ((sides (make-hash-table :test #'equal)))
    (loop for (a b c) in triangles
          do (loop for (from to) in (list (list a b) (list b c) (list c a)) do (incf (gethash (cons from to) sides 0))))
    (loop for (from . to) being the hash-keys of sides using (hash-value count)
          count (/= count (gethash (cons to from) sides 0)))))

(defun %lisp-path (file) (substitute #\/ #\\ (uiop:native-namestring file)))

(test stl-files-have-the-triangles-of-autocad
  (uiop:with-temporary-file (:pathname file :type "stl")
    (loop for (count fineness command . input) in *stl-solids*
          do (is (equal "0" (%activex-print :autocad-2022
                                            (format nil "(setvar \"OSMODE\" 0) (setvar \"FACETRES\" ~F) (command ~S~{ ~A~}) (command \"_.STLOUT\" (entlast) \"\" \"_N\" ~S) (getvar \"CMDACTIVE\")"
                                                    fineness command
                                                    (mapcar (lambda (part) (if (consp part) (format nil "'(~{~F~^ ~})" part) (format nil "~S" part))) input)
                                                    (%lisp-path file)))))
             (let ((triangles (%stl-triangles file)))
               (is (= count (length triangles)) "~A ~A ~A: ~D" command input fineness (length triangles))
               (is (zerop (%open-sides triangles)) "~A ~A is open" command input)))))

(test stl-files-of-trimmed-solids-are-closed
  (uiop:with-temporary-file (:pathname file :type "stl")
    (flet ((closed (name source)
             (%activex-print :autocad-2022 (format nil "(setvar \"OSMODE\" 0) (setvar \"FACETRES\" 0.5) ~A (command \"_.STLOUT\" (entlast) \"\" \"_N\" ~S)" source (%lisp-path file)))
             (let ((triangles (%stl-triangles file)))
               (is (< 4 (length triangles)) "~A" name)
               (is (zerop (%open-sides triangles)) "~A" name))
             (with-open-file (out file :direction :output :if-exists :supersede) (terpri out))))
      (let ((outline "(command \"_.PLINE\" '(130.0 100.0) '(140.0 100.0) \"_A\" '(140.0 120.0) \"_L\" '(130.0 120.0) \"_C\")"))
        (closed "with holes" "(command \"_.CIRCLE\" '(0.0 0.0) 10.0) (setq a (entlast)) (command \"_.REGION\" a \"\") (setq a (entlast)) (command \"_.CIRCLE\" '(2.0 0.0) 3.0) (command \"_.REGION\" (entlast) \"\") (setq b (entlast)) (command \"_.CIRCLE\" '(-5.0 1.0) 2.0) (command \"_.REGION\" (entlast) \"\") (command \"_.SUBTRACT\" a \"\" b (entlast) \"\") (command \"_.EXTRUDE\" a \"\" 5.0)")
        (closed "tapered" (concatenate 'string outline " (command \"_.EXTRUDE\" (entlast) \"\" \"_T\" 5.0 5.0)"))
        (closed "around" (concatenate 'string outline " (command \"_.REVOLVE\" (entlast) \"\" '(125.0 90.0) '(125.0 130.0) 360.0)"))
        (closed "a part of a turn" (concatenate 'string outline " (command \"_.REVOLVE\" (entlast) \"\" '(125.0 90.0) '(125.0 130.0) 100.0)"))
        (closed "a part of a sphere" "(command \"_.PLINE\" '(0.0 -5.0) \"_A\" '(0.0 5.0) \"_L\" \"_C\") (command \"_.REVOLVE\" (entlast) \"\" '(0.0 0.0) '(0.0 1.0) 100.0)")
        (closed "a part of a ring" "(command \"_.CIRCLE\" '(10.0 0.0) 2.0) (command \"_.REVOLVE\" (entlast) \"\" '(0.0 0.0) '(0.0 1.0) 100.0)")
        (closed "the top on the axis" "(command \"_.PLINE\" '(0.0 0.0) '(5.0 0.0) '(0.0 8.0) \"_C\") (command \"_.REVOLVE\" (entlast) \"\" '(0.0 0.0) '(0.0 1.0) 90.0)")))))

(test stl-files-have-no-coordinate-below-zero
  ;; probes/sunset/solid-files-7.scr and -8.scr: only the axis that needs it is moved, also from 0.
  (uiop:with-temporary-file (:pathname file :type "stl")
    (flet ((low (source)
             (%activex-print :autocad-2022 (format nil "(setvar \"OSMODE\" 0) ~A (command \"_.STLOUT\" (ssget \"_X\") \"\" \"_N\" ~S)" source (%lisp-path file)))
             (loop for axis below 3
                   collect (first (sort (loop for triangle in (%stl-triangles file)
                                              append (loop for corner in triangle collect (nth axis (uiop:split-string corner :separator " "))))
                                        #'< :key (lambda (text) (let ((*read-default-float-format* 'double-float)) (let ((*read-eval* nil)) (read-from-string text)))))))))
      (is (equal '("1.0000000e-06" "2.0000000e+00" "3.0000000e+00") (low "(command \"_.BOX\" '(-1.0 2.0 3.0) '(3.0 4.0 5.0))")))
      (is (equal '("1.0000000e-06" "2.0000000e+00" "3.0000000e+00") (low "(command \"_.BOX\" '(0.0 2.0 3.0) '(3.0 4.0 5.0))")))
      (is (equal '("1.0000000e+00" "2.0000000e+00" "3.0000000e+00") (low "(command \"_.BOX\" '(1.0 2.0 3.0) '(3.0 4.0 5.0))"))))))

(test stl-files-of-bricscad
  ;; probe-solid-files.lsp on V25 and V27: another name, six decimals, a question more, and the size of the files.
  (uiop:with-temporary-file (:pathname file :type "stl")
    (loop for (size smoothness command) in '((2715 "_L" "(command \"_.BOX\" '(1.0 1.0 1.0) '(3.0 4.0 5.0))")
                                             (2715 "_L" "(command \"_.BOX\" '(-1.0 -1.0 -1.0) '(3.0 4.0 5.0))")
                                             (33467 "_L" "(command \"_.CYLINDER\" '(10.0 10.0 1.0) 3.0 6.0)")
                                             (67791 "_M" "(command \"_.CYLINDER\" '(10.0 10.0 1.0) 3.0 6.0)")
                                             (152667 "_H" "(command \"_.CYLINDER\" '(10.0 10.0 1.0) 3.0 6.0)")
                                             (33467 "" "(command \"_.CYLINDER\" '(10.0 10.0 1.0) 3.0 6.0)")
                                             (640425 "_L" "(command \"_.SPHERE\" '(10.0 10.0 10.0) 3.0)"))
          do (%activex-print :bricscad-v27 (format nil "(setvar \"OSMODE\" 0) (setvar \"FACETRES\" 0.5) ~A (command \"_.STLOUT\" (entlast) \"\" \"_N\" ~S ~S)" command smoothness (%lisp-path file)))
             (let ((lines (mapcar (lambda (line) (string-right-trim (string (code-char 13)) line)) (uiop:read-file-lines file)))
                   (made (with-open-file (in file) (file-length in))))
               (is (equal "solid ODA StlExport" (first lines)))
               ;; the sign of a zero, and where a circle begins, are not followed
               (is (< (abs (- size made)) (* 0.005 size)) "~A ~A: ~D" command smoothness made)
               (is (zerop (%open-sides (%stl-triangles file))))))))

(test binary-stl-files
  (uiop:with-temporary-file (:pathname file :type "stl")
    (%activex-print :autocad-2022 (format nil "(setvar \"OSMODE\" 0) (command \"_.BOX\" '(1.0 1.0 1.0) '(3.0 4.0 5.0)) (command \"_.STLOUT\" (entlast) \"\" \"_Y\" ~S)" (%lisp-path file)))
    (with-open-file (in file :element-type '(unsigned-byte 8))
      (let ((octets (make-array (file-length in) :element-type '(unsigned-byte 8))))
        (read-sequence octets in)
        (is (= 684 (length octets)))
        (is (equalp "AutoCAD solid" (map 'string #'code-char (subseq octets 0 13))))
        (is (equalp #(12 0 0 0) (subseq octets 80 84)))
        (is (equalp #(0 0 0 0) (subseq octets 84 88))))))
  (is (= #x40490fdb (clautolisp.cador::%single-bits pi)))
  (is (= #xbf800000 (clautolisp.cador::%single-bits -1.0d0)))
  (is (= 0 (clautolisp.cador::%single-bits 0.0d0))))

(test acis-files-go-out-and-in
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (uiop:with-temporary-file (:pathname file :type "sat")
      (is (equal "(2 (\"3DSOLID\" \"REGION\") 24.0 28.2743)"
                 (%activex-print dialect
                                 (format nil "(setvar \"OSMODE\" 0) (command \"_.BOX\" '(1.0 1.0 1.0) '(3.0 4.0 5.0)) (command \"_.CIRCLE\" '(50.0 50.0) 3.0) (command \"_.REGION\" (entlast) \"\") (command \"_.ACISOUT\" (ssget \"_X\") \"\" ~S) (command \"_.ERASE\" (ssget \"_X\") \"\") (command \"_.ACISIN\" ~:*~S)
 (setq a (ssget \"_X\" '((0 . \"3DSOLID\"))) b (ssget \"_X\" '((0 . \"REGION\")))) (list (sslength (ssget \"_X\")) (list (cdr (assoc 0 (entget (ssname a 0)))) (cdr (assoc 0 (entget (ssname b 0))))) (vla-get-volume (vlax-ename->vla-object (ssname a 0))) (atof (rtos (vla-get-area (vlax-ename->vla-object (ssname b 0))) 2 4)))"
                                         (%lisp-path file))))
          "~A" dialect)
      (let ((lines (uiop:read-file-lines file)))
        ;; the bodies are first, and there is no line for the end
        (is (eql 0 (search "700 " (first lines))))
        (is (eql 0 (search "25.39999999999999858 " (third lines))))
        (is (eql 0 (search "body " (fourth lines))))
        (is (eql 0 (search "body " (fifth lines))))
        (is (null (search "End-of" (first (last lines)))))))))

(test measuregeom
  ;; probes/sunset/measuregeom-1.scr to -9.scr
  (flet ((vars (expected input)
           (is (equal expected (%activex-print :autocad-2022
                                               (format nil "(setvar \"OSMODE\" 0) (setvar \"LASTPOINT\" '(0.0 0.0 0.0)) ~A (list (getvar \"CMDACTIVE\") (getvar \"DISTANCE\") (getvar \"AREA\") (getvar \"PERIMETER\") (getvar \"LASTPOINT\"))"
                                                       input)))
               "~A" input)))
    (vars "(0 5.38516 0.0 0.0 (1.0 1.0 0.0))" "(command \"_.MEASUREGEOM\" \"_D\" '(1.0 1.0 0.0) '(4.0 5.0 2.0) \"_X\")")
    (vars "(0 14.0 0.0 0.0 (9.0 9.0 0.0))" "(command \"_.MEASUREGEOM\" \"_D\" '(1.0 1.0 0.0) \"_M\" '(4.0 5.0 0.0) '(4.0 9.0 0.0) '(9.0 9.0 0.0) \"\" \"_X\")")
    (vars "(0 0.0 30.0 27.6619 (10.0 6.0 0.0))" "(command \"_.MEASUREGEOM\" \"_AR\" '(0.0 0.0 0.0) '(10.0 0.0 0.0) '(10.0 6.0 0.0) \"\" \"_X\")")
    (vars "(0 0.0 28.2743 18.8496 (50.0 50.0 0.0))" "(command \"_.CIRCLE\" '(50.0 50.0 0.0) 3.0) (command \"_.MEASUREGEOM\" \"_AR\" \"_O\" (entlast) \"_X\")")
    (vars "(0 0.0 29.5 3.41421 (2.0 2.0 0.0))" "(command \"_.MEASUREGEOM\" \"_AR\" \"_A\" '(0.0 0.0 0.0) '(10.0 0.0 0.0) '(10.0 6.0 0.0) \"\" \"_S\" '(1.0 1.0 0.0) '(2.0 1.0 0.0) '(2.0 2.0 0.0) \"\" \"\" \"_X\")"))
  (flet ((said (expected input)
           (let ((lines (%console-lines :autocad-2022 (format nil "(setvar \"OSMODE\" 0) (setvar \"LUNITS\" 2) (setvar \"LUPREC\" 4) ~A" input))))
             (is (find expected lines :test (lambda (text line) (search text line))) "~A: ~S" expected lines))))
    (said "Volume = 380.6573" "(command \"_.MEASUREGEOM\" \"_V\" '(0.0 0.0 0.0) '(10.0 0.0 0.0) '(10.0 6.0 0.0) \"\" '(0.0 0.0 5.0) \"_X\")")
    (said "Volume = 24.0000" "(command \"_.BOX\" '(0.0 0.0 0.0) '(2.0 3.0 4.0)) (command \"_.MEASUREGEOM\" \"_V\" \"_O\" (entlast) \"_X\")")
    (said "Diameter = 6.0000" "(command \"_.CIRCLE\" '(50.0 50.0 0.0) 3.0) (command \"_.MEASUREGEOM\" \"_R\" (list (entlast) '(53.0 50.0 0.0)) \"_X\")")
    (said "Angle = 45" "(command \"_.LINE\" '(0.0 0.0 0.0) '(10.0 0.0 0.0) \"\") (setq a (entlast)) (command \"_.LINE\" '(0.0 0.0 0.0) '(5.0 5.0 0.0) \"\") (command \"_.MEASUREGEOM\" \"_A\" (list a '(7.0 0.0 0.0)) (list (entlast) '(4.0 4.0 0.0)) \"_X\")")
    (said "Angle = 180" "(command \"_.ARC\" '(50.0 50.0 0.0) '(53.0 53.0 0.0) '(56.0 50.0 0.0)) (command \"_.MEASUREGEOM\" \"_A\" (list (entlast) '(53.0 53.0 0.0)) \"_X\")")
    (said "Angle = 90" "(command \"_.MEASUREGEOM\" \"_A\" \"\" '(0.0 0.0 0.0) '(5.0 0.0 0.0) '(0.0 5.0 0.0) \"_X\")")))

(test commands-of-the-screen-take-no-input
  (is (equal "(0 \"CIRCLE\")" (%activex-print :bricscad-v27 "(command \"_.RIBBONCLOSE\") (command \"_.HIDE\") (command \"_.COMMANDLINEHIDE\" \"_.CIRCLE\" '(1.0 1.0) 2.0) (list (getvar \"CMDACTIVE\") (cdr (assoc 0 (entget (entlast)))))"))))
