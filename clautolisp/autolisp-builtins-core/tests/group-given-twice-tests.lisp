;;;; group-given-twice-tests.lisp -- ENTMOD and ENTMAKEX with a group twice (probe-entmod-group-twice and -2, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +group-given-twice+
  "(setvar \"CMDECHO\" 0)
(setq line '((0 . \"LINE\") (100 . \"AcDbEntity\") (8 . \"GA\") (100 . \"AcDbLine\") (39 . 1.0) (10 0.0 0.0 0.0) (11 10.0 0.0 0.0) (210 0.0 0.0 1.0))
      circle '((0 . \"CIRCLE\") (100 . \"AcDbEntity\") (8 . \"GA\") (100 . \"AcDbCircle\") (10 0.0 0.0 0.0) (40 . 2.0))
      text '((0 . \"TEXT\") (100 . \"AcDbEntity\") (8 . \"GA\") (100 . \"AcDbText\") (10 0.0 0.0 0.0) (40 . 2.0) (1 . \"one\"))
      point '((0 . \"POINT\") (100 . \"AcDbEntity\") (8 . \"GA\") (100 . \"AcDbPoint\") (10 0.0 0.0 0.0) (39 . 1.0) (50 . 0.0))
      ellipse '((0 . \"ELLIPSE\") (100 . \"AcDbEntity\") (8 . \"GA\") (100 . \"AcDbEllipse\") (10 0.0 0.0 0.0) (11 5.0 0.0 0.0) (40 . 0.5) (41 . 0.0) (42 . 6.0))
      face '((0 . \"3DFACE\") (100 . \"AcDbEntity\") (8 . \"GA\") (100 . \"AcDbFace\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (12 1.0 1.0 0.0) (13 0.0 1.0 0.0) (70 . 0))
      pline '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (8 . \"GA\") (100 . \"AcDbPolyline\") (90 . 3) (70 . 0) (43 . 0.0) (38 . 0.0) (39 . 0.0) (10 0.0 0.0) (10 10.0 0.0) (10 10.0 10.0)))
(setq insert '((0 . \"INSERT\") (100 . \"AcDbEntity\") (8 . \"GA\") (100 . \"AcDbBlockReference\") (2 . \"GX\") (10 0.0 0.0 0.0) (41 . 1.0) (42 . 1.0) (43 . 1.0) (50 . 0.0))
      attdef '((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (8 . \"GA\") (100 . \"AcDbText\") (10 0.0 0.0 0.0) (40 . 2.0) (1 . \"one\") (100 . \"AcDbAttributeDefinition\") (3 . \"ask\") (2 . \"TAG\") (70 . 0))
      solid '((0 . \"SOLID\") (100 . \"AcDbEntity\") (8 . \"GA\") (100 . \"AcDbTrace\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0) (12 0.0 1.0 0.0) (13 1.0 1.0 0.0) (39 . 1.0))
      leader '((0 . \"LEADER\") (100 . \"AcDbEntity\") (8 . \"GA\") (100 . \"AcDbLeader\") (3 . \"Standard\") (71 . 1) (72 . 0) (73 . 3) (74 . 0) (75 . 0) (40 . 1.0) (41 . 1.0) (76 . 2) (10 0.0 0.0 0.0) (10 5.0 5.0 0.0))
      dim '((0 . \"DIMENSION\") (100 . \"AcDbEntity\") (8 . \"GA\") (100 . \"AcDbDimension\") (10 10.0 5.0 0.0) (70 . 33) (1 . \"one\") (100 . \"AcDbAlignedDimension\") (13 0.0 0.0 0.0) (14 10.0 0.0 0.0))
      bare '((0 . \"LWPOLYLINE\") (100 . \"AcDbEntity\") (8 . \"GA\") (100 . \"AcDbPolyline\") (90 . 2) (70 . 0)))
(foreach b '(\"GX\" \"GY\") (entmake (list '(0 . \"BLOCK\") '(100 . \"AcDbEntity\") '(100 . \"AcDbBlockBegin\") (cons 2 b) '(70 . 0) '(10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (entmake '((0 . \"ENDBLK\"))))
(defun mod (d more / e r) (setq e (entmakex d) r (entmod (append (entget e) more))) (list (if r T) (told e (mapcar 'car more)) (if (entmakex (append d more)) T)))
(defun widths (l) (told (entmakex (append bare l)) '(43 40 41)))
(defun told (e codes / l) (foreach p (entget e) (if (member (car p) codes) (setq l (cons p l)))) (reverse l))
(defun both (d more / e c a) (setq c (mapcar 'car more) e (entmakex d)) (entmod (append (entget e) more)) (setq a (told e c)) (list a (equal a (told (entmakex (append d more)) c))))
"
  "BOTH gives the groups after ENTMOD, and whether ENTMAKEX makes the same; MOD whether both take them.")

(defun %group-given-twice-gives (cases)
  "Each case: a source, the value on AutoCAD, and that on BricsCAD where it is another one; :OTHER: that product is not followed or lacks it."
  (loop for (source autocad bricscad) in cases
        do (loop for (dialect value) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,(or bricscad autocad)))
                 for result = (unless (eq :other value) (%dialect-print dialect (concatenate 'string +group-given-twice+ "(progn " source ")")))
                 unless (eq :other value) do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test a-group-given-twice-is-the-last-one
  ;; ENTMOD of what ENTGET gives with a group added, and whether ENTMAKEX does the same
  (%group-given-twice-gives
   '(("(both line '((8 . \"GB\") (62 . 4)))"
      "(((8 . \"GB\") (62 . 4)) T)")
     ("(both line '((39 . 4.0)))"
      "(((39 . 4.0)) T)")
     ("(both line '((10 1.0 2.0 3.0) (11 20.0 2.0 3.0)))"
      "(((10 1.0 2.0 3.0) (11 20.0 2.0 3.0)) T)")
     ("(both circle '((40 . 5.0) (39 . 4.0)))"
      "(((39 . 4.0) (40 . 5.0)) T)")
     ("(both text '((1 . \"two\") (40 . 3.0) (50 . 1.0) (41 . 0.5)))"
      "(((40 . 3.0) (1 . \"two\") (50 . 1.0) (41 . 0.5)) T)")
     ("(both point '((10 1.0 1.0 0.0) (39 . 2.0) (50 . 1.0)))"
      "(((10 1.0 1.0 0.0) (39 . 2.0) (50 . 1.0)) T)")
     ("(both ellipse '((40 . 0.25) (41 . 1.0)))"
      "(((40 . 0.25) (41 . 1.0)) T)")
     ("(both face '((13 0.0 5.0 0.0) (70 . 1)))"
      "(((13 0.0 5.0 0.0) (70 . 1)) T)"))))

(test a-group-given-twice-to-a-polyline
  ;; its own groups are the last ones given, a bulge is that of the last point, and a point is one more point
  (%group-given-twice-gives
   '(("(both pline '((39 . 4.0) (38 . 2.0)))"
      "(((38 . 2.0) (39 . 4.0)) T)")
     ("(both pline '((43 . 1.0) (70 . 1)))"
      "(((70 . 1) (43 . 1.0)) T)")
     ("(both pline '((8 . \"GB\")))"
      "(((8 . \"GB\")) T)")
     ("(both pline '((210 0.0 1.0 0.0)))"
      "(((210 0.0 1.0 0.0)) T)")
     ("(car (both pline '((42 . 1.0))))"
      "((42 . 0.0) (42 . 0.0) (42 . 1.0))")
     ("(car (both pline '((10 20.0 20.0))))"
      "((10 0.0 0.0) (10 10.0 0.0) (10 10.0 10.0) (10 20.0 20.0))")
     ("(car (both pline '((40 . 1.5))))"
      "((40 . 0.0) (40 . 0.0) (40 . 0.0))")
     ("(both pline '((90 . 2)))"
      :other
      "(((90 . 3)) T)"))))

(test a-group-given-twice-to-other-entities
  ;; inserts, definitions of attributes, solids, leaders, dimensions
  (%group-given-twice-gives
   '(("(both insert '((41 . 2.0) (42 . 3.0) (43 . 4.0)))"
      "(((41 . 2.0) (42 . 3.0) (43 . 4.0)) T)")
     ("(both insert '((10 5.0 5.0 0.0) (50 . 1.0)))"
      "(((10 5.0 5.0 0.0) (50 . 1.0)) T)")
     ("(both insert '((2 . \"GY\") (8 . \"GB\")))"
      "(((8 . \"GB\") (2 . \"GY\")) T)")
     ("(both attdef '((2 . \"TOG\") (3 . \"tell\") (70 . 1)))"
      "(((3 . \"tell\") (2 . \"TOG\") (70 . 1)) T)")
     ("(both solid '((13 5.0 5.0 0.0) (39 . 2.0)))"
      "(((13 5.0 5.0 0.0) (39 . 2.0)) T)")
     ("(both leader '((71 . 0) (72 . 1)))"
      "(((71 . 0) (72 . 1)) T)"))))

(test a-group-behind-the-marker-of-another-class
  ;; AutoCAD refuses it, BricsCAD leaves it out
  (%group-given-twice-gives
   '(("(mod attdef '((1 . \"two\") (40 . 3.0)))"
      "(nil ((40 . 2.0) (1 . \"one\")) nil)"
      "(T ((40 . 2.0) (1 . \"one\")) T)")
     ("(mod dim '((1 . \"two\")))"
      "(nil ((1 . \"one\")) nil)"
      "(T ((1 . \"one\")) T)")
     ("(mod dim '((14 20.0 0.0 0.0)))"
      "(T ((14 20.0 0.0 0.0)) T)"))))

(test the-width-of-all-the-points
  ;; is that of each, whatever they say
  (%group-given-twice-gives
   '(("(widths '((43 . 3.0) (10 0.0 0.0) (40 . 1.0) (41 . 2.0) (10 9.0 0.0) (40 . 2.0) (41 . 1.0)))"
      "((43 . 3.0) (40 . 3.0) (41 . 3.0) (40 . 3.0) (41 . 3.0))")
     ("(widths '((10 0.0 0.0) (40 . 1.0) (41 . 2.0) (10 9.0 0.0) (40 . 2.0) (41 . 1.0)))"
      "((40 . 1.0) (41 . 2.0) (40 . 2.0) (41 . 1.0))")
     ("(widths '((10 0.0 0.0) (40 . 1.0) (41 . 2.0) (10 9.0 0.0) (40 . 2.0) (41 . 1.0) (43 . 3.0)))"
      "((43 . 3.0) (40 . 3.0) (41 . 3.0) (40 . 3.0) (41 . 3.0))" :other))))
