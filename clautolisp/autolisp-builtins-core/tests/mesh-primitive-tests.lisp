;;;; mesh-primitive-tests.lisp -- MESH, MESHSMOOTH, MESHSMOOTHMORE, MESHSMOOTHLESS and MESHREFINE, and EXPLODE and CONVTOSOLID of a MESH.
;;;; What is expected are the results of AutoCAD 2022 and BricsCAD V25 (probes/sunset/results/mesh-*).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter *mesh-prelude*
  "(vl-load-com) (setvar \"DIMZIN\" 0) (setq p0 '(1.0 2.0 3.0) q0 '(5.0 8.0 3.0))
 (defun divide (names values) (mapcar 'setvar (mapcar '(lambda (n) (strcat \"DIVMESH\" n)) names) values))
 (defun parts (/ d n k pts fs)
   (setq d (entget (entlast)))
   (while (and d (not (equal '(100 . \"AcDbSubDMesh\") (car d)))) (setq d (cdr d)))
   (setq pts (mapcar 'cdr (vl-remove-if-not '(lambda (g) (= 10 (car g))) d)) n (cdr (assoc 93 d)) d (cdr (member (assoc 93 d) d)))
   (while (> n 0) (setq k (cdar d) d (cdr d) n (- n k 1) f nil) (repeat k (setq f (cons (cdar d) f) d (cdr d))) (setq fs (cons (reverse f) fs)))
   (list pts (reverse fs)))
 (defun mesh (toks) (command \"_.MESH\") (foreach k toks (command k)) (parts))
 (defun mk (pts fs level creases)
   (entmakex (append (list '(0 . \"MESH\") '(100 . \"AcDbEntity\") '(100 . \"AcDbSubDMesh\") '(71 . 2) '(72 . 0) (cons 91 level) (cons 92 (length pts)))
     (mapcar '(lambda (p) (cons 10 p)) pts) (list (cons 93 (apply '+ (mapcar '(lambda (f) (1+ (length f))) fs))))
     (apply 'append (mapcar '(lambda (f) (cons (cons 90 (length f)) (mapcar '(lambda (n) (cons 90 n)) f))) fs))
     (list (cons 94 (length creases))) (apply 'append (mapcar '(lambda (e) (list (cons 90 (car e)) (cons 90 (cadr e)))) creases))
     (list (cons 95 (length creases))) (mapcar '(lambda (e) (cons 140 (caddr e))) creases) (list '(90 . 0)))))
 (setq cube '((0.0 0.0 0.0) (4.0 0.0 0.0) (4.0 4.0 0.0) (0.0 4.0 0.0) (0.0 0.0 4.0) (4.0 0.0 4.0) (4.0 4.0 4.0) (0.0 4.0 4.0))
       sides '((3 2 1 0) (4 5 6 7) (0 1 5 4) (1 2 6 5) (2 3 7 6) (3 0 4 7)))
 (defun level () (cdr (assoc 91 (entget (entlast)))))
 (defun pick (l at) (mapcar '(lambda (n) (nth n l)) at)) ")

(defun %meshes-give (dialect tolerance &rest cases)
  "Each case is a source and what it gives, numbers within TOLERANCE."
  (labels ((same-p (one other)
             (cond ((and (numberp one) (numberp other)) (< (abs (- one other)) tolerance))
                   ((and (consp one) (consp other)) (and (same-p (car one) (car other)) (same-p (cdr one) (cdr other))))
                   ((and (stringp one) (stringp other)) (string= one other))
                   (t (eq one other)))))
    (let* ((*read-default-float-format* 'double-float)
           (text (%dialect-print dialect (format nil "~A (list ~{(progn ~A)~})" *mesh-prelude* (mapcar #'first cases)))))
      (loop for got in (read-from-string text) for (source expected) in cases
            do (is (same-p got expected) "~A: ~S, not ~S" source got expected)))))

(test meshes-of-primitives
  ;; probe-mesh-primitives.lsp and -2.lsp, probe-mesh-objects-4.lsp and -5.lsp: the points with some numbers, and some sides
  (%meshes-give
   :autocad-2022 2d-4
   '("(setq m (mesh (list \"_B\" p0 q0 \"6\"))) (list (length (car m)) (length (cadr m)) (pick (car m) '(0 1 32 40 55)) (pick (cadr m) '(0 9 53)))"
     (56 54 ((1.0 2.0 9.0) (1.0 2.0 3.0) (2.3333 8.0 5.0) (5.0 4.0 5.0) (5.0 8.0 7.0)) ((0 8 10 2) (3 11 9 1) (4 6 53 47))))
   '("(setq m (mesh (list \"_B\" q0 p0 \"-6\"))) (pick (cadr m) '(0))" ((2 10 8 0)))
   '("(setq m (mesh (list \"_W\" p0 q0 \"6\"))) (list (length (car m)) (pick (car m) '(4 28 40 42 43 81)) (pick (cadr m) '(0 9 18 30 40 50 60 70 80 89)))"
     (82 ((2.3333 2.0 7.0) (2.0 2.0 3.0) (2.3333 2.0 5.0) (1.4444 8.0 7.6667) (1.4444 2.0 7.6667) (1.8889 2.0 5.6667))
      ((0 4 5 1) (16 20 21 17) (16 17 29 28) (44 48 41) (57 53 40) (12 8 51 55) (3 7 46 42) (55 51 53 57) (42 46 48 44) (78 42 44 80))))
   '("(divide '(\"CONEAXIS\" \"CONEBASE\" \"CONEHEIGHT\" \"CYLAXIS\" \"CYLBASE\" \"CYLHEIGHT\") '(5 2 3 5 3 2)) (setq m (mesh (list \"_C\" p0 \"4\" \"_T\" \"2\" \"6\")))
        (list (length (car m)) (pick (car m) '(1 6 21 25 26 31)) (pick (cadr m) '(0 15 20 25 30 34)))"
     (32 ((2.2361 5.8042 3.0) (2.0301 5.1702 5.0) (1.618 3.9021 3.0) (1.0 2.0 3.0) (2.0 2.0 9.0) (1.0 2.0 9.0))
      ((6 5 0 1) (25 21 20) (1 0 20 21) (31 26 27) (15 16 27 26) (19 15 26 30))))
   '("(setq m (mesh (list \"_CY\" p0 \"4\" \"6\"))) (list (length (car m)) (pick (car m) '(15 20 26 31)) (pick (cadr m) '(10 15 25 30 35)))"
     (37 ((2.3333 2.0 3.0) (3.6667 2.0 3.0) (2.3333 2.0 9.0) (3.6667 2.0 9.0)) ((25 16 15) (21 20 15 16) (36 26 27) (31 32 27 26) (10 11 32 31))))
   '("(divide '(\"CYLAXIS\" \"CYLBASE\" \"CYLHEIGHT\") '(4 1 1)) (pick (car (mesh (list \"_CY\" p0 \"4\" \"_A\" '(3.0 5.0 9.0)))) '(0 1))"
     ((4.3282 -0.2188 3.0) (2.9018 4.8527 0.9397)))
   '("(pick (car (mesh (list \"_CY\" \"_E\" '(0.0 0.0 0.0) '(6.0 8.0 0.0) \"2\" \"6\"))) '(0 1))" ((4.2 5.6 0.0) (-1.0 7.0 0.0)))
   '("(pick (car (mesh (list \"_CY\" \"_E\" '(0.0 0.0 0.0) '(8.0 0.0 0.0) '(4.0 2.0 0.0) \"_A\" '(8.0 5.0 6.0)))) '(0 1))" ((3.1457 -1.0679 1.4594) (7.1235 -2.4988 0.0)))
   '("(divide '(\"PYRBASE\" \"PYRHEIGHT\" \"PYRLENGTH\") '(2 3 2)) (setq m (mesh (list \"_P\" p0 \"4\" \"6\")))
        (list (length (car m)) (pick (car m) '(0 1 8 24 32 33)) (pick (cadr m) '(0 16 24 32)))"
     (34 ((5.0 6.0 3.0) (1.0 6.0 3.0) (3.6667 4.6667 5.0) (3.0 4.0 3.0) (1.0 2.0 3.0) (1.0 2.0 9.0)) ((9 8 0 1) (32 25 24) (1 0 24 25) (33 16 17))))
   '("(setq m (mesh (list \"_S\" p0 \"4\"))) (list (length (car m)) (pick (car m) '(0 1 60 61)) (pick (cadr m) '(0 12 71)))"
     (62 ((3.0 2.0 -0.4641) (2.7321 3.0 -0.4641) (1.0 2.0 -1.0) (1.0 2.0 7.0)) ((60 1 0) (13 12 0 1) (59 48 61))))
   '("(setq m (mesh (list \"_T\" p0 \"4\" \"1\"))) (list (length (car m)) (pick (car m) '(0 1 8)) (pick (cadr m) '(0 7 63)))"
     (64 ((6.0 2.0 3.0) (5.7071 2.0 3.7071) (4.5355 5.5355 3.0)) ((8 9 1 0) (15 8 0 7) (7 0 56 63))))
   '("(mesh (list \"_SE\" \"_S\" \"1\" \"_B\" p0 q0 \"6\")) (setq a (level)) (mesh (list \"\" p0 q0 \"\")) (list a (level) (cdr (assoc 10 (entget (entlast)))))"
     (1 1 (1.0 2.0 9.0))))
  ;; RETURN is no radius for the tube, and 0 no height: both are asked for again
  (%meshes-give
   :autocad-2022 2d-3
   '("(divide '(\"TORUSPATH\" \"TORUSSECTION\" \"BOXLENGTH\" \"BOXWIDTH\" \"BOXHEIGHT\") '(4 3 1 1 1)) (command \"_.TORUS\" p0 \"4\" \"0.5\")
        (list (pick (car (mesh (list \"_T\" p0 \"3\" \"\" \"1\"))) '(0 1 4)) (pick (car (mesh (list \"_B\" p0 q0 \"0\" \"3\"))) '(0 3)))"
     (((5.0 2.0 3.0) (3.5 2.0 3.866) (1.0 4.5 3.866)) ((1.0 2.0 6.0) (1.0 8.0 3.0))))))

(test levels-of-meshes
  ;; probe-mesh-smoothing.lsp and -2.lsp
  (%meshes-give
   :autocad-2022 2d-4
   '("(mk cube sides 0 nil) (repeat 5 (command \"_.MESHSMOOTHMORE\" (entlast) \"\")) (setq a (level)) (repeat 2 (command \"_.MESHSMOOTHLESS\" (entlast) \"\"))
        (list a (level))" (4 2))
   '("(mk '((0.0 0.0 0.0) (4.0 0.0 0.0) (4.0 4.0 1.0) (0.0 4.0 0.0)) '((0 1 2 3)) 3 nil) (command \"_.MESHREFINE\" (entlast) \"\") (setq m (parts))
        (list (level) (length (car m)) (pick (car m) '(9 11 18)) (pick (cadr m) '(0 1 4 12)))"
     (0 81 ((0.5 0.0 0.0) (1.5 0.0 0.0) (0.0 0.5 0.0)) ((0 9 45 18) (18 45 48 19) (9 10 46 45) (11 4 12 47))))
   ;; a crease for always, one of 1 that goes, and parts of one
   '("(mk cube sides 1 '((4 5 -1.0) (5 6 -1.0) (6 7 -1.0) (4 7 -1.0))) (command \"_.MESHREFINE\" (entlast) \"\") (pick (car (parts)) '(0 4 12))"
     ((0.8889 0.8889 0.8889) (0.5 0.5 4.0) (2.0 0.0 4.0)))
   '("(mk cube sides 1 '((4 5 0.75) (5 6 0.75) (6 7 0.75) (4 7 0.75))) (command \"_.MESHREFINE\" (entlast) \"\") (pick (car (parts)) '(4 12))"
     ((0.5972 0.5972 3.7778) (2.0 0.2 3.8)))
   '("(divide '(\"BOXLENGTH\" \"BOXWIDTH\" \"BOXHEIGHT\") '(2 1 1)) (command \"_.BOX\" p0 q0 \"6\") (command \"_.ROTATE\" (entlast) \"\" p0 \"30\") (command \"_.MESHSMOOTH\" (entlast) \"\")
        (setq m (parts)) (list (level) (length (car m)) (pick (car m) '(0 2 4 11)) (pick (cadr m) '(0 9)))"
     (1 12 ((1.0 2.0 9.0) (-2.0 7.1962 9.0) (2.7321 3.0 9.0) (1.4641 9.1962 3.0)) ((0 4 6 2) (0 2 3 1))))))

(test meshes-in-several-calls
  ;; MESHSMOOTHMORE and the others wait for a selection, and go on after one without a mesh. A wedge that becomes a mesh
  (%meshes-give
   :autocad-2022 2d-3
   '("(mk cube sides 0 nil) (setq m (entlast)) (command \"_.LINE\" p0 q0 \"\") (setq l (entlast)) (defun busy () (logand 3 (getvar \"CMDACTIVE\")))
        (command \"_.MESHSMOOTHMORE\") (setq r (list (busy))) (command m) (setq r (cons (busy) r)) (command \"\") (list (reverse (cons (busy) r)) (cdr (assoc 91 (entget m))))"
     ((1 1 0) 1))
   '("(command \"_.MESHSMOOTHMORE\" l \"\") (setq r (list (busy))) (command m \"\") (list (car r) (busy) (cdr (assoc 91 (entget m))))" (1 0 2))
   '("(divide '(\"WEDGELENGTH\" \"WEDGEWIDTH\" \"WEDGEHEIGHT\" \"WEDGESLOPE\" \"WEDGEBASE\") '(1 1 1 1 1)) (command \"_.WEDGE\" p0 q0 \"6\") (command \"_.MESHSMOOTH\" (entlast) \"\") (pick (car (parts)) '(0 2 4 6))"
     ((1.0 2.0 9.0) (5.0 2.0 3.0) (1.0 2.0 3.0) (2.3333 2.0 5.0)))))

(test meshes-that-become-others
  ;; probe-mesh-objects-5.lsp
  (let ((source "(entmakex '((0 . \"POINT\") (10 0.0 0.0 0.0))) (setq mark (entlast)) (mk '((0.0 0.0 0.0) (4.0 0.0 0.0) (6.0 3.0 0.0) (4.0 6.0 0.0) (0.0 6.0 0.0) (-2.0 3.0 0.0)) '((0 1 2 3 4 5)) 0 nil)
     (command \"_.EXPLODE\" (entlast)) (setq l nil e mark) (while (setq e (entnext e)) (if (entget e) (setq l (cons (mapcar '(lambda (c) (cdr (assoc c (entget e)))) '(10 12 70)) l)))) (reverse l)")
        (solid "(setvar \"SMOOTHMESHCONVERT\" 2) (mk cube sides ~D nil) (command \"_.CONVTOSOLID\" (entlast) \"\") (list (cdr (assoc 0 (entget (entlast)))) (vla-get-volume (vlax-ename->vla-object (entlast))))"))
    (%meshes-give :autocad-2022 2d-4
                  (list source '(((0.0 0.0 0.0) (-2.0 3.0 0.0) 0) ((6.0 3.0 0.0) (4.0 0.0 0.0) 0) ((-2.0 3.0 0.0) (0.0 6.0 0.0) 0) ((4.0 6.0 0.0) (6.0 3.0 0.0) 0)))
                  (list (format nil solid 0) '("3DSOLID" 64.0)))
    (%meshes-give :bricscad-v25 2d-4
                  (list source '(((0.0 0.0 0.0) (6.0 3.0 0.0) 12) ((0.0 0.0 0.0) (4.0 6.0 0.0) 13) ((0.0 0.0 0.0) (0.0 6.0 0.0) 13) ((0.0 0.0 0.0) (-2.0 3.0 0.0) 1)))
                  '("(mk '((0.0 0.0 0.0) (4.0 0.0 0.0) (4.0 4.0 0.0) (0.0 4.0 0.0) (0.0 0.0 4.0) (4.0 0.0 4.0) (4.0 4.0 4.0) (0.0 4.0 4.0) (2.0 0.0 4.0) (2.0 4.0 4.0))
                          '((3 2 1 0) (4 8 9 7) (8 5 6 9) (0 1 5 8 4) (1 2 6 5) (2 3 7 9 6) (3 0 4 7)) 1 nil) (command \"_.CONVTOSOLID\" (entlast) \"\")
                      (vla-get-volume (vlax-ename->vla-object (entlast)))" 30.0741))))
