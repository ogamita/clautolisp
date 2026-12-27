;;; probe-regions-3.lsp -- regions: clockwise outlines, MIRROR, other planes, holes that touch, results that are empty, curves at one place.
(setq okw-file (open okw-result-file "w"))
(close okw-file)
(vl-load-com)
(setvar "CMDECHO" 0)
(setvar "OSMODE" 0)
(defun say (x / f) (setq f (open okw-result-file "a")) (write-line (vl-prin1-to-string x) f) (close f))
(defun opn () (/= 0 (logand 3 (getvar "CMDACTIVE"))))
(defun feed (l / n) (setq n 1) (command (car l)) (setq l (cdr l)) (while (and l (opn)) (command (car l)) (setq l (cdr l) n (1+ n))) (say (list 'took n 'open (opn) 'left (length l))) (if (opn) (command)))
(defun knd (e / d) (if (and e (setq d (entget e))) (cdr (assoc 0 d)) 'gone))
(defun cln (p) (cond ((atom p) p) ((and (atom (cdr p)) (= 'ENAME (type (cdr p)))) (cons (car p) (knd (cdr p)))) ((= 5 (car p)) (cons 5 "H")) (T p)))
(defun cir (x y r) (entmakex (list '(0 . "CIRCLE") (list 10 x y 0.0) (cons 40 r))))
(defun lin (a b) (entmakex (list '(0 . "LINE") (cons 10 a) (cons 11 b))))
(defun arc (x y r a b) (entmakex (list '(0 . "ARC") (list 10 x y 0.0) (cons 40 r) (cons 50 a) (cons 51 b))))
(defun plr (cl l) (entmakex (append (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") '(100 . "AcDbPolyline") (cons 90 (length l)) (cons 70 cl)) (apply 'append (mapcar (function (lambda (q) (list (list 10 (car q) (cadr q)) (cons 42 (caddr q))))) l)))))
(command "_.ZOOM" "_W" '(-50.0 -50.0) '(500.0 400.0))
(defun try (n f / r) (setq r (vl-catch-all-apply f)) (say (list n (cond ((vl-catch-all-error-p r) (list 'err (vl-catch-all-error-message r))) ((= 'VARIANT (type r)) (setq r (vlax-variant-value r)) (if (= 'SAFEARRAY (type r)) (vlax-safearray->list r) r)) ((= 'SAFEARRAY (type r)) (vlax-safearray->list r)) (T r)))))
;; all of an entity
(defun full (n e) (if (and e (entget e)) (foreach g (entget e) (say (list n (cln g)))) (say (list n 'gone))))
;; its numbers
(defun nums (n e / o)
  (if (and e (= "REGION" (knd e))) (progn (setq o (vlax-ename->vla-object e))
    (try (list n 'area) (function (lambda () (vla-get-area o))))
    (try (list n 'perimeter) (function (lambda () (vla-get-perimeter o))))
    (try (list n 'centroid) (function (lambda () (vla-get-centroid o))))
    (try (list n 'inertia) (function (lambda () (vla-get-momentofinertia o))))
    (try (list n 'product) (function (lambda () (vla-get-productofinertia o))))
    (try (list n 'moments) (function (lambda () (vla-get-principalmoments o))))
    (try (list n 'directions) (function (lambda () (vla-get-principaldirections o))))
    (try (list n 'gyration) (function (lambda () (vla-get-radiiofgyration o))))
    (try (list n 'normal) (function (lambda () (vla-get-normal o))))
    (try (list n 'box) (function (lambda () (setq bx-a nil bx-b nil) (vla-getboundingbox o 'bx-a 'bx-b) (append (vlax-safearray->list bx-a) (vlax-safearray->list bx-b))))))
    (say (list n (if e (knd e) nil)))))
;; what a command makes
(defun new (n l / m r) (setq m (entlast)) (feed l) (setq r nil) (while (setq m (entnext m)) (setq r (cons m r))) (say (list n (mapcar 'knd r))) (reverse r))
(defun reg (e / m) (setq m (entlast)) (command "_.REGION" e "") (setq m (entlast)) (if (= "REGION" (knd m)) m nil))
(defun rect (x y w h) (plr 1 (list (list x y 0.0) (list (+ x w) y 0.0) (list (+ x w) (+ y h) 0.0) (list x (+ y h) 0.0))))
(defun area (e) (if (and e (= "REGION" (knd e))) (vla-get-area (vlax-ename->vla-object e)) (if e (knd e) nil)))
(defun part (e / d) (setq d (if e (entget e))) (cons (cdr (assoc 0 d)) (mapcar (function (lambda (k) (assoc k d))) '(8 62 10 11 40 41 42 50 51 210))))
;; UNION
(defun brief (n e) (if (= "REGION" (knd e)) (progn (say (list n 'sat (vl-remove-if-not (function (lambda (p) (member (car p) '(1 3 8 62)))) (entget e)))) (nums n e)) (say (list n 'gone))))
(defun two (n w a b / m r) (setq m (entlast)) (feed (append (list w a) (if (= w "_.SUBTRACT") (list "")) (list b ""))) (setq r nil) (while (setq m (entnext m)) (setq r (cons (knd m) r))) (say (list n (area a) (area b) r)) (if (= "REGION" (knd a)) (brief n a)))
;; the outline goes the other way
(setq r (reg (plr 1 '((0.0 0.0 0.0) (0.0 20.0 0.0) (40.0 20.0 0.0) (40.0 0.0 0.0))))) (brief 'clockwise r)
;; mirrored
(command "_.MIRROR" r "" '(0.0 30.0 0.0) '(10.0 30.0 0.0) "_Y") (brief 'mirrored r)
(setq r (reg (cir 100.0 0.0 10.0))) (command "_.MIRROR" r "" '(120.0 0.0 0.0) '(120.0 10.0 0.0) "_N") (brief 'mirror-copy (entlast))
;; circles with the normal down
(entmake '((0 . "CIRCLE") (10 -150.0 0.0 0.0) (40 . 10.0) (210 0.0 0.0 -1.0))) (setq r (reg (entlast))) (brief 'down r)
(setq q (reg (cir 155.0 0.0 10.0))) (two 'up-and-down "_.UNION" q r)
;; at a height, and of two heights
(setq a (reg (entmakex '((0 . "CIRCLE") (10 200.0 0.0 5.0) (40 . 10.0))))) (brief 'high a)
(setq b (reg (cir 205.0 0.0 10.0))) (two 'two-heights "_.UNION" a b)
;; circles that cross
(two 'circles-union "_.UNION" (reg (cir 250.0 0.0 10.0)) (reg (cir 260.0 0.0 10.0)))
(two 'circles-intersect "_.INTERSECT" (reg (cir 300.0 0.0 10.0)) (reg (cir 310.0 0.0 10.0)))
(two 'circles-subtract "_.SUBTRACT" (reg (cir 350.0 0.0 10.0)) (reg (cir 360.0 0.0 10.0)))
;; a side in common, a corner in common, a touching hole
(two 'side "_.UNION" (reg (rect 0.0 100.0 10.0 10.0)) (reg (rect 10.0 103.0 10.0 4.0)))
(two 'corner "_.UNION" (reg (rect 50.0 100.0 10.0 10.0)) (reg (rect 60.0 110.0 10.0 10.0)))
(two 'touching-hole "_.SUBTRACT" (reg (rect 100.0 100.0 20.0 20.0)) (reg (cir 110.0 105.0 5.0)))
(two 'inside-union "_.UNION" (reg (rect 150.0 100.0 20.0 20.0)) (reg (cir 160.0 110.0 5.0)))
(two 'ellipse "_.SUBTRACT" (reg (rect 200.0 100.0 20.0 20.0)) (reg (entmakex '((0 . "ELLIPSE") (100 . "AcDbEntity") (100 . "AcDbEllipse") (10 220.0 110.0 0.0) (11 10.0 0.0 0.0) (210 0.0 0.0 1.0) (40 . 0.5) (41 . 0.0) (42 . 6.283185307179586)))))
;; two holes
(setq a (reg (rect 250.0 100.0 40.0 20.0))) (feed (list "_.SUBTRACT" a "" (reg (cir 260.0 110.0 5.0)) (reg (cir 280.0 110.0 5.0)) "")) (brief 'two-holes a)
;; layers and colours
(command "_.-LAYER" "_M" "RA" "_M" "RB" "_S" "0" "")
(setq a (reg (rect 0.0 200.0 10.0 10.0)) b (reg (rect 5.0 205.0 10.0 10.0)))
(entmod (append (subst '(8 . "RA") '(8 . "0") (entget a)) nil)) (entmod (subst '(8 . "RB") '(8 . "0") (entget b)))
(two 'layers "_.UNION" b a)
;; other objects among them
(setq a (reg (rect 50.0 200.0 10.0 10.0)) b (cir 60.0 205.0 4.0)) (feed (list "_.UNION" a b "")) (say (list 'with-circle (area a) (knd b)))
;; made of an arc and a line, on the layer of its objects
(setq a (entmakex '((0 . "ARC") (8 . "RA") (10 120.0 200.0 0.0) (40 . 10.0) (50 . 0.0) (51 . 3.141592653589793))) b (entmakex '((0 . "LINE") (8 . "RB") (62 . 1) (10 110.0 200.0 0.0) (11 130.0 200.0 0.0))))
(setq m (entlast)) (command "_.REGION" a b "") (brief 'arc-and-line (entlast))
;; nothing left
(two 'nothing-left "_.SUBTRACT" (reg (rect 0.0 300.0 10.0 10.0)) (reg (rect -5.0 295.0 30.0 30.0)))
(two 'nothing-common "_.INTERSECT" (reg (rect 50.0 300.0 10.0 10.0)) (reg (rect 80.0 300.0 10.0 10.0)))
(setq a (reg (cir 150.0 300.0 5.0))) (try 'scaled-to-nothing (function (lambda () (vla-scaleentity (vlax-ename->vla-object a) (vlax-3d-point 0.0 0.0 0.0) 2.0) (vla-get-area (vlax-ename->vla-object a)))))
(say 'end)
