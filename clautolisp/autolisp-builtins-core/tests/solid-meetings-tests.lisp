;;;; solid-meetings-tests.lisp -- Solids whose sides meet in other curves than lines, circles and ellipses. The volumes, areas and
;;;; numbers of edges and parts are those of AutoCAD 2022 and BricsCAD V27: probes/sunset/probe-solid-curved-meetings.lsp.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter *meeting-prelude*
  "(setvar \"OSMODE\" 0) (setvar \"CMDECHO\" 0) (setvar \"DIMZIN\" 0) (setvar \"LUNITS\" 2) (command \"_.ZOOM\" \"_W\" '(-20.0 -20.0) '(60.0 60.0))
   (defun new (last / e r) (setq e (if last (entnext last) (entnext))) (while e (setq r (cons e r) e (entnext e))) (reverse r))
   (defun kind (e) (cdr (assoc 0 (entget e))))
   (defun size (e / o) (setq o (vlax-ename->vla-object e)) (if (= \"REGION\" (kind e)) (vla-get-area o) (vla-get-volume o)))
   (defun edges (e / last l) (setq last (entlast)) (command \"_.XEDGES\" e \"\") (setq l (new last)) (foreach x l (entdel x)) (length l))
   (defun parts (e / last l) (setq last (entlast)) (vla-copy (vlax-ename->vla-object e)) (command \"_.EXPLODE\" (entlast) \"\") (setq l (new last)) (foreach x l (entdel x)) (length l))
   (defun show (/ l) (setq l (vl-remove-if-not '(lambda (e) (member (kind e) '(\"3DSOLID\" \"REGION\"))) (new nil)))
     (mapcar '(lambda (e) (list (rtos (size e) 2 6) (edges e) (parts e))) l))
   (defun cyl (r h) (command \"_.CYLINDER\" (list 0.0 50.0 (- 50.0 (/ h 2.0))) r h) (entlast))
   (defun across (r h y z) (command \"_.CYLINDER\" (list (/ h -2.0) (+ 50.0 y) (+ 50.0 z)) r \"_A\" (list (/ h 2.0) (+ 50.0 y) (+ 50.0 z))) (entlast))
   (defun ball (r x y z) (command \"_.SPHERE\" (list x (+ 50.0 y) (+ 50.0 z)) r) (entlast))
   (defun ring (a b) (command \"_.TORUS\" '(0.0 50.0 50.0) a b) (entlast))
   (defun cone (r h) (command \"_.CONE\" '(0.0 50.0 45.0) r h) (entlast))
   (defun together (op a b) (if (= op \"_.SUBTRACT\") (command op a \"\" b \"\") (command op a b \"\")))
   (defun pl (z l) (entmake (append (list '(0 . \"LWPOLYLINE\") '(100 . \"AcDbEntity\") '(100 . \"AcDbPolyline\") (cons 90 (length (vl-remove-if '(lambda (x) (= 42 (car x))) l))) (cons 70 z)) l)) (entlast)) ")

(defun %meetings (dialect source)
  "The ((SIZE EDGES PARTS) ...) that SOURCE leaves under DIALECT."
  (let ((*read-eval* nil) (text (%activex-print dialect (concatenate 'string *meeting-prelude* source " (show)"))))
    (mapcar (lambda (row) (cons (let ((*read-default-float-format* 'double-float)) (read-from-string (first row))) (rest row))) (let ((read (read-from-string text))) (if (listp read) read '())))))

(defun %meet-as (dialect source expected tolerance)
  (let ((got (%meetings dialect source)))
    (is (and (= (length got) (length expected))
             (loop for (size edges parts) in got for (size* edges* parts*) in expected
                   always (and (< (abs (- size size*)) (* tolerance size*)) (or (null edges*) (= edges edges*)) (or (null parts*) (= parts parts*)))))
        "~A: ~A~%gives ~S, not ~S" dialect source got expected)))

(defun %meetings-as (source autocad &optional (bricscad autocad))
  (%meet-as :autocad-2022 source autocad 1d-3)
  (%meet-as :bricscad-v27 source bricscad 6d-3))

(test cylinders-that-cross
  (%meetings-as "(together \"_.UNION\" (cyl 5.0 20.0) (across 3.0 24.0 0.0 0.0))" '((1979.91d0 6 7)))
  (%meetings-as "(together \"_.SUBTRACT\" (cyl 5.0 20.0) (across 3.0 24.0 0.0 0.0))" '((1301.33d0 4 4)))
  (%meetings-as "(together \"_.INTERSECT\" (cyl 5.0 20.0) (across 3.0 24.0 0.0 0.0))" '((269.367d0 2 3))))

(test other-round-sides-that-cross
  (%meetings-as "(together \"_.UNION\" (cone 5.0 10.0) (across 1.0 20.0 0.0 -2.0))" '((302.873d0 5 6)) '((302.862d0 nil 6)))
  (%meetings-as "(together \"_.INTERSECT\" (cone 5.0 10.0) (ball 2.0 3.0 0.0 -1.0))" '((14.8609d0 1 2)))
  (%meetings-as "(together \"_.SUBTRACT\" (ring 6.0 2.0) (ball 2.5 6.0 0.0 1.0))" '((431.972d0 1 2)))
  ;; the ring between the two cuts, although the shorter way from the one to the other goes through the gap
  (%meetings-as "(command \"_.SLICE\" (ring 6.0 2.0) \"\" \"_3\" '(3.0 50.0 50.0) '(3.0 55.0 50.0) '(3.0 50.0 55.0) \"_B\")" '((157.435d0 2 3) (316.301d0 2 3))))

(test cuts-of-cones-and-rings
  (%meetings-as "(command \"_.SLICE\" (cone 5.0 10.0) \"\" \"_3\" '(2.0 50.0 50.0) '(2.0 55.0 50.0) '(2.0 50.0 55.0) \"_B\")" '((43.8619d0 3 3) (217.938d0 3 3)) '((43.8637d0 nil 3) (217.932d0 nil 3)))
  ;; as steep as the side: a parabola
  (%meetings-as "(setq e (cone 5.0 10.0)) (command \"_.SECTION\" e \"\" \"_3\" '(0.0 50.0 51.0) '(0.0 55.0 51.0) '(-20.0 50.0 91.0)) (entdel e)" '((47.7028d0 2 2))))

(test a-curve-of-a-solid-as-an-entity
  (flet ((flags (dialect source)
           (%activex-print dialect (concatenate 'string *meeting-prelude* source " (setq e (entlast)) (command \"_.XEDGES\" e \"\")
             (setq r nil) (foreach x (new e) (if (= \"SPLINE\" (kind x)) (setq r (mapcar '(lambda (c) (cdr (assoc c (entget x)))) '(70 71))))) r"))))
    (loop for (source autocad bricscad) in '(("(together \"_.INTERSECT\" (cyl 5.0 20.0) (across 3.0 24.0 0.0 0.0))" "(3 3)" "(5 3)")
                                             ("(command \"_.SLICE\" (cone 5.0 10.0) \"\" \"_3\" '(2.0 50.0 50.0) '(2.0 55.0 50.0) '(2.0 50.0 55.0) '(20.0 50.0 50.0))" "(12 2)" "(12 2)")
                                             ("(command \"_.SLICE\" (ring 6.0 2.0) \"\" \"_3\" '(5.0 50.0 50.0) '(5.0 55.0 50.0) '(5.0 50.0 55.0) '(20.0 50.0 50.0))" "(11 3)" "(13 3)"))
          do (is (equal autocad (flags :autocad-2022 source))) (is (equal bricscad (flags :bricscad-v27 source))))))

(test solids-with-curves-go-on
  ;; what has such an edge is cut and joined again, and is read from the files of all versions
  (%meetings-as "(setq a (cyl 5.0 20.0)) (command \"_.UNION\" a (across 3.0 24.0 0.0 0.0) \"\") (command \"_.SLICE\" a \"\" \"_3\" '(50.0 50.0 51.0) '(55.0 50.0 51.0) '(50.0 55.0 51.0) \"_B\")"
                '((825.442d0 13 7) (1154.57d0 13 7)))
  (loop for version in '("_2000" "_2007" "_2013")
        do (%meet-as :autocad-2022
                     (format nil "(command \"_.SUBTRACT\" (cyl 5.0 20.0) \"\" (across 3.0 24.0 0.0 0.0) \"\") (setq f (vl-filename-mktemp \"meet\" nil \".dxf\")) (command \"_.DXFOUT\" f \"_V\" ~S \"16\") (entdel (entlast)) (command \"_.DXFIN\" f) (vl-file-delete f)" version)
                     '((1301.33d0 4 4)) 1d-3)))

(test sweeps-with-a-corner-at-an-arc
  (flet ((swept (outline path autocad bricscad)
           (%meetings-as (format nil "(setvar \"DELOBJ\" 0) (setq a ~A b (pl 0 '~A)) (command \"_.SWEEP\" a \"\" b)"
                                 (if (eq :circle outline) "(progn (entmake (list '(0 . \"CIRCLE\") '(10 -10.0 -10.0 0.0) '(40 . 1.0))) (entlast))"
                                     "(pl 1 '((10 -10.0 -10.0) (10 -8.0 -10.0) (10 -8.0 -7.0) (10 -10.0 -7.0)))")
                                 path)
                         autocad bricscad)))
    ;; BricsCAD makes splines of the sides, so that its edges and parts are others
    (let ((path "((10 20.0 0.0) (10 30.0 0.0) (42 . 0.5) (10 30.0 10.0))"))
      (swept :circle path '((67.8294d0 6 5)) '((67.8252d0 nil nil)))
      (swept :rectangle path '((128.747d0 21 9)) '((129.544d0 nil nil))))
    (swept :circle "((10 20.0 0.0) (42 . -0.5) (10 30.0 0.0) (10 40.0 0.0))" '((67.833d0 6 5)) '((67.8276d0 nil nil)))
    (swept :circle "((10 20.0 0.0) (42 . 0.3) (10 30.0 0.0) (42 . 0.3) (10 40.0 0.0))" '((66.5518d0 6 6)) '((66.5407d0 nil nil)))
    (swept :rectangle "((10 20.0 0.0) (42 . 0.5) (10 30.0 0.0) (42 . -0.5) (10 30.0 10.0))" '((138.455d0 24 10)) '((139.088d0 nil nil)))
    (swept :circle "((10 20.0 0.0) (10 30.0 0.0) (42 . 0.7) (10 30.0 10.0) (10 20.0 10.0))" '((103.672d0 10 7)) '((103.670d0 nil nil)))))

(test curves-of-files-are-made-exact
  ;; the products keep some 30 nodes on such a curve, up to 1e-5 beside its surfaces: it is made exact before it is cut
  (flet ((cylinder (centre axis major radius height)
           (clautolisp.cador::%extruded-faces
            (clautolisp.cador::make-region-face :normal axis
                                                :loops (list (list (clautolisp.cador::%conic-redge centre (clautolisp.cador::%v* radius major) 1.0d0 axis 0.0d0 clautolisp.cador::+turn+))))
            (clautolisp.cador::%v* height axis)))
         (volume (faces) (clautolisp.cador::snumbers-volume (clautolisp.cador::%numbers-of-solid faces)))
         (coarse (curve)
           ;; the same nodes from either end, as both faces have the curve
           (let* ((nodes (clautolisp.cador::%scurve-nodes curve)) (last (1- (length nodes))))
             (clautolisp.cador::%scurve-of-nodes (loop for node in nodes for i from 0 when (zerop (mod (min i (- last i)) 8)) collect node)
                                                 :closed (clautolisp.cador::scurve-closed curve) :carrier (clautolisp.cador::scurve-carrier curve)))))
    (let ((faces (clautolisp.cador::%combined-solids (cylinder '(0.0d0 0.0d0 -10.0d0) '(0.0d0 0.0d0 1.0d0) '(1.0d0 0.0d0 0.0d0) 5.0d0 20.0d0)
                                                     (cylinder '(-12.0d0 0.0d0 0.0d0) '(1.0d0 0.0d0 0.0d0) '(0.0d0 1.0d0 0.0d0) 3.0d0 24.0d0) :subtract)))
      (is (< (abs (- 1301.4279d0 (volume faces))) 1d-2))
      (dolist (face faces)
        (dolist (loop (clautolisp.cador::sface-loops face))
          (dolist (edge loop)
            (when (clautolisp.cador::redge-curve edge) (setf (clautolisp.cador::redge-curve edge) (coarse (clautolisp.cador::redge-curve edge)))))))
      (let ((above (clautolisp.cador::%solid-beside-plane faces '(0.0d0 0.0d0 0.5d0) '(0.0d0 0.0d0 1.0d0))))
        (is (= 5 (length above)))
        (is (< (abs (- 639.4189d0 (if above (volume above) 0))) 1d-2))))))
