;;;; mesh-edit-tests.lisp -- MESHCREASE, MESHUNCREASE, MESHCAP, MESHCOLLAPSE, MESHEXTRUDE, MESHMERGE, MESHSPIN and MESHSPLIT.
;;;; What is expected are the results of AutoCAD 2022 (probes/sunset/results/mesh-editing*).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defun %mesh-edits-give (&rest cases)
  "Each case is a source, in which (G LEVEL CREASES) makes a flat mesh of 3 x 3 squares and (ED COMMAND TOKENS) edits it, and what it gives."
  (apply #'%meshes-give :autocad-2022 2d-4
         (loop for (source expected) in cases
               collect (list (format nil "(setq gp nil gf nil)
 (foreach y '(0.0 4.0 8.0 12.0) (foreach x '(0.0 4.0 8.0 12.0) (setq gp (append gp (list (list x y 0.0))))))
 (foreach r '(0 1 2) (foreach c '(0 1 2) (setq n (+ c (* 4 r)) gf (append gf (list (list n (1+ n) (+ n 5) (+ n 4)))))))
 (setq f1 '(2.0 2.0 0.0) f2 '(6.0 2.0 0.0) f3 '(10.0 2.0 0.0) f5 '(6.0 6.0 0.0) ro '((0.0 0.0 0.0) (4.0 0.0 2.0) (8.0 0.0 0.0) (12.0 0.0 0.0) (0.0 4.0 0.0) (4.0 4.0 2.0) (8.0 4.0 0.0) (12.0 4.0 0.0)))
 (defun clean (/ e) (while (setq e (entlast)) (entdel e)))
 (defun g (level creases) (clean) (clean) (mk gp gf level creases))
 (defun ed (name toks) (command name) (foreach k toks (command k)) (repeat 3 (if (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command))) (parts))
 (defun from (l n) (repeat n (setq l (cdr l))) l)
 (defun creased (/ d l r) (setq d (member (assoc 94 (entget (entlast))) (entget (entlast)))) (repeat (cdar d) (setq l (cons (list (cdadr d) (cdaddr d)) l) d (cddr d)))
   (setq d (vl-remove-if-not '(lambda (p) (= 140 (car p))) d) l (reverse l)) (foreach p d (if (/= 0.0 (cdr p)) (setq r (cons (append (car l) (list (cdr p))) r))) (setq l (cdr l))) (reverse r))
 ~A" source)
                             expected))))

(test sides-of-meshes-extruded
  (%mesh-edits-give
   '("(g 0 nil) (setq m (ed \"_.MESHEXTRUDE\" (list f5 f2 \"\" \"3\"))) (list (from (car m) 16) (from (cadr m) 9) (nth 1 (cadr m)))"
     (((4.0 0.0 3.0) (8.0 0.0 3.0) (4.0 4.0 3.0) (8.0 4.0 3.0) (4.0 8.0 3.0) (8.0 8.0 3.0))
      ((1 16 18 5) (2 17 16 1) (6 19 17 2) (5 18 20 9) (10 21 19 6) (9 20 21 10)) (16 17 19 18)))
   ;; each for itself, and together again
   '("(g 0 nil) (setq m (ed \"_.MESHEXTRUDE\" (list \"_S\" \"_N\" f5 f2 \"\" \"3\"))) (g 0 nil) (list (pick (car m) '(16 17 18 19 20)) (from (cadr m) 9)
        (length (car (ed \"_.MESHEXTRUDE\" (list \"_S\" \"_Y\" f5 f2 \"\" \"3\")))))"
     (((4.0 0.0 3.0) (8.0 0.0 3.0) (8.0 4.0 3.0) (4.0 4.0 3.0) (4.0 4.0 3.0))
      ((16 19 5 1) (17 16 1 2) (18 17 2 6) (19 18 6 5) (20 23 9 5) (21 20 5 6) (22 21 6 10) (23 22 10 9)) 22))
   ;; two that meet in a corner only stay as they are; RETURN is the last height
   '("(g 0 nil) (setq a (length (car (ed \"_.MESHEXTRUDE\" (list f5 f1 \"\" \"3\"))))) (list a (nth 16 (car (ed \"_.MESHEXTRUDE\" (list f5 \"\" \"\")))))" (16 (4.0 4.0 3.0)))
   '("(g 0 nil) (from (car (ed \"_.MESHEXTRUDE\" (list f5 f2 \"\" \"_T\" \"20\" \"2\"))) 16)"
     ((4.7279 0.7279 2.0) (7.2721 0.7279 2.0) (4.7279 4.0 2.0) (7.2721 4.0 2.0) (4.7279 7.2721 2.0) (7.2721 7.2721 2.0)))
   '("(g 0 nil) (nth 17 (car (ed \"_.MESHEXTRUDE\" (list f5 \"\" \"_D\" '(0.0 0.0 0.0) '(1.0 1.0 3.0)))))" (9.0 5.0 3.0))
   '("(clean) (setq l (entmakex '((0 . \"LINE\") (10 14.0 0.0 0.0) (11 15.0 0.0 3.0)))) (mk gp gf 0 nil) (from (car (ed \"_.MESHEXTRUDE\" (list f5 \"\" \"_P\" l))) 16)"
     ((5.2 4.0 3.6) (8.8 4.0 2.4) (5.2 8.0 3.6) (8.8 8.0 2.4)))
   ;; sides that lean
   '("(clean) (mk ro '((0 1 5 4) (1 2 6 5) (2 3 7 6)) 0 nil) (setq m (ed \"_.MESHEXTRUDE\" (list f1 f2 \"\" \"3\"))) (list (pick (car m) '(8 9 10)) (from (cadr m) 3))"
     (((-1.3416 0.0 2.6833) (4.0 0.0 5.3541) (9.3416 0.0 2.6833)) ((1 9 8 0) (4 11 12 5) (0 8 11 4) (2 10 9 1) (6 13 10 2) (5 12 13 6))))
   '("(clean) (mk ro '((0 1 5 4) (1 2 6 5) (2 3 7 6)) 0 nil) (pick (car (ed \"_.MESHEXTRUDE\" (list f2 f3 \"\" \"_T\" \"10\" \"3\"))) '(8 9 10))"
     ((5.8148 0.529 4.4467) (8.7082 0.529 3.0) (11.471 0.529 3.0)))))

(test edges-of-meshes-creased
  (%mesh-edits-give
   '("(g 1 nil) (ed \"_.MESHCREASE\" (list '(2.0 4.0 0.0) \"\" \"2\")) (creased)" ((4 5 2.0)))
   '("(g 1 nil) (ed \"_.MESHCREASE\" (list f5 \"\" \"_A\")) (setq a (creased)) (ed \"_.MESHUNCREASE\" (list '(6.0 4.0 0.0) \"\")) (list a (creased))"
     (((5 6 -1.0) (5 9 -1.0) (6 10 -1.0) (9 10 -1.0)) ((5 9 -1.0) (6 10 -1.0) (9 10 -1.0))))
   '("(g 0 nil) (ed \"_.MESHCREASE\" (list '(4.0 4.0 0.0) \"\" \"1\")) (length (creased))" 4)
   '("(g 0 nil) (ed \"_.MESHCREASE\" (list \"_W\" '(3.5 3.5 0.0) '(8.5 8.5 0.0) \"\" \"3\")) (setq a (length (creased))) (g 0 nil)
        (ed \"_.MESHCREASE\" (list \"_C\" '(4.5 4.5 0.0) '(7.5 8.5 0.0) \"\" \"3\")) (list a (creased))" (12 ((9 10 3.0))))
   ;; where a smooth mesh shows its edge
   '("(clean) (mk cube sides 2 nil) (ed \"_.MESHCREASE\" (list '(2.0 0.0 0.0) \"\")) (setq a (creased)) (ed \"_.MESHCREASE\" (list '(2.0 2.0 0.0) \"\" \"2\")) (list a (length (creased)))"
     (nil 4))))

(test sides-of-meshes-put-together-and-cut
  (%mesh-edits-give
   '("(g 0 nil) (last (cadr (ed \"_.MESHMERGE\" (list f5 f2 \"\"))))" (5 1 2 6 10 9))
   '("(g 0 nil) (last (cadr (ed \"_.MESHMERGE\" (list f1 f2 f3 \"\"))))" (2 3 7 6 5 4 0 1))
   '("(g 0 nil) (last (cadr (ed \"_.MESHMERGE\" (list f5 f2 f1 \"\"))))" (6 10 9 5 4 0 1 2))
   ;; the point in the middle goes
   '("(g 0 nil) (setq m (ed \"_.MESHMERGE\" (list f1 f2 f5 '(2.0 6.0 0.0) \"\"))) (list (length (car m)) (cadr m))"
     (15 ((2 3 6 5) (5 6 10 9) (7 8 12 11) (8 9 13 12) (9 10 14 13) (5 9 8 7 4 0 1 2))))
   '("(g 0 nil) (length (cadr (ed \"_.MESHMERGE\" (list f1 f3 \"\"))))" 9)
   '("(g 0 '((5 6 3.0) (1 5 2.0) (6 10 1.0) (9 10 -1.0))) (setq m (ed \"_.MESHSPLIT\" (list f5 '(5.0 4.0 0.0) '(6.0 8.0 0.0)))) (list (from (car m) 16) (pick (cadr m) '(1 6 8 9)) (length (creased)))"
     (((5.0 4.0 0.0) (6.0 8.0 0.0)) ((1 2 6 16 5) (9 17 10 14 13) (16 17 9 5) (17 16 6 10)) 6))
   '("(g 0 nil) (setq a (from (cadr (ed \"_.MESHSPLIT\" (list f5 \"_V\" '(4.0 4.0 0.0) '(8.0 8.0 0.0)))) 8)) (g 0 nil)
        (list a (from (cadr (ed \"_.MESHSPLIT\" (list f5 '(5.0 4.0 0.0) \"_V\" '(8.0 8.0 0.0)))) 8))" (((5 10 9) (10 5 6)) ((16 10 9 5) (10 16 6))))
   '("(g 0 nil) (length (cadr (ed \"_.MESHSPLIT\" (list f5 '(5.0 4.0 0.0) '(7.0 4.0 0.0)))))" 9)))

(test parts-of-meshes-collapsed-turned-and-capped
  (%mesh-edits-give
   '("(g 0 nil) (setq m (ed \"_.MESHCOLLAPSE\" (list f5))) (list (length (car m)) (nth 5 (car m)) (cadr m))"
     (13 (6.0 6.0 0.0) ((0 1 5 4) (1 2 5) (2 3 6 5) (4 5 7) (5 6 8) (7 5 10 9) (5 11 10) (5 8 12 11))))
   '("(g 0 '((5 6 3.0) (1 5 2.0) (6 10 1.0) (9 10 -1.0))) (setq m (ed \"_.MESHCOLLAPSE\" (list '(6.0 4.0 0.0)))) (list (nth 5 (car m)) (pick (cadr m) '(1 3 4)) (creased))"
     ((6.0 4.0 0.0) ((1 2 5) (4 5 8 7) (5 9 8)) ((1 5 2.0) (8 9 -1.0))))
   ;; not beside a triangle; a triangle itself does go, and the points without a side
   '("(setq l '((0 1 5 4) (1 2 5) (4 5 9 8))) (clean) (mk gp l 0 nil) (setq a (cadr (ed \"_.MESHCOLLAPSE\" (list '(4.0 2.0 0.0))))) (list a (ed \"_.MESHCOLLAPSE\" (list '(5.0 1.0 0.0))))"
     (((0 1 5 4) (1 2 5) (4 5 9 8)) (((0.0 0.0 0.0) (5.3333 1.3333 0.0) (0.0 4.0 0.0) (0.0 8.0 0.0) (4.0 8.0 0.0)) ((0 1 2) (2 1 4 3)))))
   '("(setq p '((0.0 0.0 0.0) (6.0 0.0 0.0) (6.0 6.0 0.0) (0.0 6.0 0.0) (12.0 0.0 0.0)) l '((0 1 2) (0 2 3) (1 4 2))) (clean) (mk p l 0 '((0 2 2.0) (0 1 1.0)))
        (setq a (cadr (ed \"_.MESHSPIN\" (list '(4.0 1.0 0.0) '(2.0 5.0 0.0)))) b (creased)) (clean) (mk p l 0 nil) (list a b (cadr (ed \"_.MESHSPIN\" (list '(4.0 1.0 0.0) '(8.0 1.0 0.0)))))"
     (((2 3 1) (0 1 3) (1 4 2)) ((0 1 1.0)) ((1 4 0) (0 2 3) (2 0 4))))
   '("(setq rf (vl-remove '(5 6 10 9) gf)) (defun cap (l) (clean) (mk gp rf 0 nil) (from (cadr (ed \"_.MESHCAP\" l)) 8))
        (setq a1 '(6.0 4.0 0.0) a2 '(8.0 6.0 0.0) a3 '(6.0 8.0 0.0) a4 '(4.0 6.0 0.0))
        (list (cap (list a1 a2 a3 a4 \"\")) (cap (list a3 a2 a1 \"\")) (cap (list a2 a3 a4 \"\")) (cap (list a1 a2 \"\")) (cap (list a1 a3 \"\")) (cap (list a1 \"\"))
              (cap (list \"_CH\" a1 \"\")) (cap (list \"_CH\" '(2.0 0.0 0.0) \"\")))"
     (((10 9 5 6)) ((5 6 10 9)) ((6 10 9 5)) ((5 6 10)) nil nil ((10 9 5 6)) ((3 2 1 0))))))

(test meshes-as-objects
  ;; measured in GUI AutoCAD 2022 and BricsCAD V25, 2026-12-29: probes/sunset/probe-mesh-members.lsp and probe-mesh-members-2.lsp
  (flet ((gives (dialect source expected)
           (let ((printed (%dialect-print dialect (format nil "(progn ~A
 (defun try (f / r) (setq r (vl-catch-all-apply f)) (if (vl-catch-all-error-p r) 'err r))
 (defun flat (v) (mapcar '(lambda (x) (/ (fix (+ 0.5 (* 10000.0 x))) 10000.0)) (vlax-safearray->list (vlax-variant-value v))))
 (defun arr (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray 5 (cons 0 (1- (length l)))) l)))
 (defun new (level) (setq m (mk cube sides level '((4 5 2.0))) ob (vlax-ename->vla-object m)))
 (defun zs () (mapcar 'cadddr (vl-remove-if-not '(lambda (g) (= 10 (car g))) (entget m))))
 ~A)" *mesh-prelude* source))))
             (is (equal expected printed) "~A: ~A gives ~A" dialect source printed))))
    (dolist (dialect '(:autocad-2022 :bricscad-v25))
      (gives dialect "(new 1) (list (vla-get-objectname ob) (vlax-get-property ob 'EntityName))" "(\"AcDbSubDMesh\" \"AcDbSubDMesh\")"))
    (gives :autocad-2022 "(new 1) (list (vla-get-smoothness ob) (vla-get-vertexcount ob) (vla-get-facecount ob) (vla-get-entitytype ob))" "(1 8 6 49)")
    (gives :autocad-2022 "(new 0) (mapcar '(lambda (v) (list (try '(lambda () (vla-put-smoothness ob v))) (vla-get-smoothness ob))) '(2 4 5 -1 1.0 \"2\"))"
           "((nil 2) (nil 4) (ERR 4) (ERR 0) (nil 1) (nil 2))")
    ;; the points as they show
    (gives :autocad-2022 "(new 1) (list (flat (vla-get-coordinate ob 6)) (flat (vla-get-coordinate ob 8)) (try '(lambda () (vla-put-coordinate ob 6 (arr '(5.0 5.0 5.0))))) (zs))"
           "((3.1111 3.1111 3.1111) (2.0 3.5 0.5) ERR (0.0 0.0 0.0 0.0 4.0 4.0 4.0 4.0))")
    (gives :autocad-2022 "(new 2) (list (length (flat (vla-get-coordinates ob))) (flat (vla-get-coordinate ob 26)) (flat (vla-get-coordinate ob 97)) (try '(lambda () (vla-get-coordinate ob 98))))"
           "(294 (1.3958 3.1979 0.8021) (0.4722 2.6528 2.6528) ERR)")
    ;; fewer points than there are: the first ones
    (gives :autocad-2022 "(new 0) (vla-put-coordinate ob 6 (arr '(5.0 5.0 5.0))) (vla-put-coordinates ob (arr '(0.0 0.0 1.0 4.0 0.0 1.0))) (zs)" "(1.0 1.0 0.0 0.0 4.0 4.0 5.0 4.0)")
    (gives :autocad-2022 "(new 0) (mapcar '(lambda (p) (getpropertyvalue m p)) '(\"NumberOfFaces\" \"NumberOfVertices\" \"NumberOfEdges\" \"Watertight\"))" "(6 8 12 1)")
    (gives :bricscad-v25 "(new 0) (mapcar '(lambda (p) (vlax-property-available-p ob p)) '(\"Smoothness\" \"VertexCount\" \"FaceCount\" \"Coordinates\" \"Coordinate\"))"
           "(NIL NIL NIL NIL NIL)")))
