;;;; picks-of-solids-tests.lisp -- picks, windows and object snaps of solids, regions and faces (probe-picks-of-solids.lsp, 2026-12-28).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +solid-picks+
  "(defun reg () (entmake '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 5.0))) (command \"_.REGION\" (entlast) \"\"))
(defun cyl () (command \"_.CYLINDER\" o 5.0 4.0))
(defun con () (command \"_.CONE\" o 5.0 4.0))
(defun bal () (command \"_.SPHERE\" o 5.0))
(defun cub () (command \"_.BOX\" '(-5.0 -5.0 0.0) '(5.0 5.0 4.0)))
(defun fac () (entmake '((0 . \"3DFACE\") (10 -5.0 -5.0 0.0) (11 5.0 -5.0 0.0) (12 5.0 5.0 0.0) (13 -5.0 5.0 0.0))))
(defun z () (command \"_.ZOOM\" \"_W\" '(-20.0 -12.0 0.0) '(20.0 12.0 0.0)))
(defun n (s) (if s (sslength s) 0))
(defun wins () (z) (mapcar '(lambda (w) (n (ssget (car w) (cadr w) (caddr w))))
  '((\"_C\" (4.2 4.2) (4.9 4.9)) (\"_C\" (1.0 1.2) (2.0 1.7)) (\"_C\" (-0.4 -0.4) (0.4 0.4)) (\"_C\" (4.0 1.3) (6.0 1.8)) (\"_W\" (-6.0 -6.0) (6.0 6.0)) (\"_W\" (-4.9 -6.0) (6.0 6.0)) (\"_C\" (-0.3 -4.5) (0.3 -3.0)) (\"_C\" (5.2 -1.0) (6.0 1.0)))))
(defun pts () (z) (mapcar '(lambda (p) (n (ssget p))) '((5.0 0.0) (3.5355339 3.5355339) (5.0 5.0) (1.5 1.3) (0.0 0.0) (5.0 2.0))))
(defun os (p how) (z) (ro (osnap p how)))
"
  "WINS: how many objects eight windows find. PTS: six points.")

(defun %solid-picks-give (cases dialects)
  (%direct-gives (loop for (source value) in cases collect (list (concatenate 'string +solid-picks+ source) value)) dialects))

(test windows-and-picks-go-by-the-edges-of-solids
  (%solid-picks-give
   '(("(cyl) (list (wins) (pts))" "((0 0 0 1 1 0 0 0) (1 1 0 0 0 0))")
     ("(cub) (list (wins) (pts))" "((0 0 0 1 1 0 0 0) (1 0 1 0 0 1))")
     ("(bal) (list (wins) (pts))" "((0 0 1 1 1 0 1 0) (1 1 0 0 1 0))")
     ("(con) (list (wins) (pts))" "((0 0 1 1 1 0 1 0) (1 1 0 0 1 0))")
     ("(reg) (list (wins) (pts))" "((0 0 0 1 1 0 0 0) (1 1 0 0 0 0))")
     ("(fac) (list (wins) (pts))" "((0 0 0 1 1 0 0 0) (1 0 1 0 0 1))"))
   '(:autocad-2022 :bricscad-v27)))

(test object-snaps-find-the-edges-of-solids
  (%solid-picks-give
   '(("(cyl) (list (os '(4.9 0.1 0.0) \"_cen\") (os '(4.9 0.1 0.0) \"_qua\") (os '(3.6 3.6 0.0) \"_nea\") (null (os '(4.9 0.1 0.0) \"_end\")) (null (os '(1.5 1.3 0.0) \"_cen\")))"
      "((0.0 0.0 0.0) (5.0 0.0 0.0) (3.54 3.54 0.0) T T)")
     ("(cub) (list (os '(4.95 4.95 0.0) \"_mid\") (null (os '(4.95 4.95 0.0) \"_int\")) (null (os '(4.95 4.95 0.0) \"_cen\")))" "((5.0 5.0 2.0) T T)")
     ("(bal) (list (os '(4.9 0.1 0.0) \"_cen\") (null (os '(4.9 0.1 0.0) \"_nea\")))" "((0.0 0.0 0.0) T)")
     ("(reg) (setvar \"LASTPOINT\" '(5.0 5.0 0.0)) (list (os '(4.9 0.1 0.0) \"_cen\") (os '(4.9 0.1 0.0) \"_per\") (os '(4.9 0.1 0.0) \"_tan\") (os '(3.6 3.6 0.0) \"_tan\"))"
      "((0.0 0.0 0.0) (3.54 3.54 0.0) (5.0 0.0 0.0) (0.0 5.0 0.0))")
     ("(fac) (setvar \"LASTPOINT\" '(5.0 5.0 0.0)) (list (os '(4.9 0.1 0.0) \"_end\") (os '(4.9 0.1 0.0) \"_mid\") (os '(4.9 0.1 0.0) \"_nea\") (os '(4.9 0.1 0.0) \"_per\") (os '(4.95 4.95 0.0) \"_int\"))"
      "((5.0 5.0 0.0) (5.0 0.0 0.0) (5.0 0.1 0.0) (5.0 5.0 0.0) (5.0 5.0 0.0))")
     ;; seen from a side
     ("(cub) (command \"_.VPOINT\" '(1.0 -1.0 1.0)) (list (os '(5.0 -5.0 4.0) \"_end\") (os '(5.0 -5.0 0.0) \"_end\") (os '(5.0 0.0 4.0) \"_mid\") (os '(5.0 -5.0 2.0) \"_mid\") (os '(-5.0 5.0 0.0) \"_end\"))"
      "((5.0 -5.0 4.0) (5.0 -5.0 0.0) (5.0 0.0 4.0) (5.0 -5.0 2.0) (-5.0 5.0 0.0))")
     ("(cub) (command \"_.VPOINT\" '(1.0 -1.0 1.0)) (z) (mapcar '(lambda (p) (n (ssget p))) '((5.0 5.0 4.0) (0.0 -5.0 4.0) (5.0 -5.0 2.0) (0.0 0.0 4.0) (5.0 1.0 2.0)))"
      "(1 1 1 0 0)")
     ;; a plain circle, from a point above its plane
     ("(entmake '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 5.0))) (setvar \"LASTPOINT\" '(5.0 5.0 4.0)) (list (os '(4.9 0.1 0.0) \"_per\") (os '(4.9 0.1 0.0) \"_tan\"))"
      "((3.54 3.54 0.0) (5.0 0.0 0.0))"))
   '(:autocad-2022 :bricscad-v27))
  ;; which of two that look the same
  (%solid-picks-give '(("(cub) (list (os '(4.9 0.1 0.0) \"_end\") (os '(4.9 0.1 0.0) \"_mid\"))" "((5.0 5.0 0.0) (5.0 0.0 0.0))")) '(:autocad-2022))
  (%solid-picks-give '(("(cub) (list (os '(4.9 0.1 0.0) \"_end\") (os '(4.9 0.1 0.0) \"_mid\"))" "((5.0 5.0 4.0) (5.0 0.0 4.0))")) '(:bricscad-v27)))
