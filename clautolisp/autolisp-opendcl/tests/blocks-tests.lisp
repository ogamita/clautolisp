;;;; blocks-tests.lisp -- what a block is made of, the view of a block and the list
;;;; of the blocks: their functions, what the renderer is told, and the same with
;;;; clautolisp-gui-qt.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

;;; Scenes

(defun drawing-with (blocks &optional (layers '()))
  "A drawing. BLOCKS is ((NAME BASE ENTITY...)...), an entity its groups without
the first pair of parentheses of 0; a NIL name is the model space. LAYERS is
((NAME . GROUPS)...)."
  (let ((drawing (clautolisp.drawing:make-drawing)))
    (loop for (name . groups) in layers
          do (clautolisp.drawing:add-table-record
              drawing (clautolisp.drawing:make-symbol-table-record
                       :kind :layer :name name :data groups)))
    (loop for (name base . entities) in blocks
          do (when name
               (clautolisp.drawing:add-block
                drawing name `((0 . "BLOCK") (2 . ,name) (70 . 0) (10 ,@base))))
             (dolist (entity entities)
               (clautolisp.drawing:add-entity
                drawing (cons (cons 0 (first entity)) (rest entity))
                :block name)))
    drawing))

(defun thousandths (x) (/ (round x 1/1000) 1000))

(defun scene-items-in (drawing name)
  "The items of the block NAME of DRAWING, in the space of the block, to the nearest
thousandth."
  (let* ((scene (clautolisp.autolisp-opendcl::scene-of drawing name))
         (centre (clautolisp.autolisp-opendcl::scene-centre scene))
         (step (clautolisp.autolisp-opendcl::scene-step scene)))
    (labels ((vector-in (point) (mapcar (lambda (x) (* x step)) point))
             (place (point)
               (mapcar (lambda (x c) (thousandths (+ x c))) (vector-in point) centre)))
      (loop for item in (clautolisp.autolisp-opendcl::scene-items scene)
            collect (if (eq (first item) :text)
                        (destructuring-bind (kind colour text origin along up) item
                          (list kind colour text (place origin)
                                (mapcar #'thousandths (vector-in along))
                                (mapcar #'thousandths (vector-in up))))
                        (clautolisp.autolisp-opendcl::map-item-points #'place
                                                                      item))))))

(defun items-of (&rest entities)
  (scene-items-in (drawing-with (list (list* nil nil entities))) "*Model_Space"))

(test lines-and-curves-are-chains
  (is (equal '((:line 1 (0 0 0) (2 1 0)) (:line 7 (5 5 5)))
             (items-of '("LINE" (62 . 1) (10 0d0 0d0 0d0) (11 2d0 1d0 0d0))
                       '("POINT" (10 5d0 5d0 5d0)))))
  (flet ((chain (entity) (cddr (first (items-of entity)))))
    (let ((circle (chain '("CIRCLE" (10 1d0 2d0 3d0) (40 . 2d0)))))
      (is (= 73 (length circle)))
      (is (equal '(3 2 3) (first circle)))
      (is (equal '(1 4 3) (nth 18 circle)))
      (is (equal '(3 2 3) (first (last circle)))))
    ;; seen from below
    (is (equal '(-3 2 -3)
               (first (chain '("CIRCLE" (10 1d0 2d0 3d0) (40 . 2d0)
                               (210 0d0 0d0 -1d0))))))
    (let ((arc (chain `("ARC" (10 0d0 0d0 0d0) (40 . 1d0) (50 . ,(* 3/2 pi))
                              (51 . ,(/ pi 2))))))
      (is (equal '((0 -1 0) (1 0 0) (0 1 0))
                 (list (first arc) (nth 18 arc) (first (last arc))))))
    (let ((ellipse (chain `("ELLIPSE" (10 0d0 0d0 0d0) (11 0d0 4d0 0d0)
                                      (40 . 0.5d0) (41 . 0d0) (42 . ,pi)))))
      (is (equal '((0 4 0) (-2 0 0) (0 -4 0))
                 (list (first ellipse) (nth 18 ellipse) (first (last ellipse))))))
    ;; the second segment is half a circle, below the chord
    (let ((polyline (chain '("LWPOLYLINE" (90 . 3) (70 . 1) (38 . 1d0)
                             (10 0d0 2d0) (10 0d0 0d0) (42 . 1d0) (10 2d0 0d0)))))
      (is (equal '((0 2 1) (0 0 1)) (subseq polyline 0 2)))
      (is (find '(1 -1 1) polyline :test #'equal))
      (is (equal '((2 0 1) (0 2 1)) (last polyline 2))))
    (let ((spline (chain '("SPLINE" (71 . 2) (40 . 0d0) (40 . 0d0) (40 . 0d0)
                           (40 . 1d0) (40 . 1d0) (40 . 1d0)
                           (10 0d0 0d0 0d0) (10 1d0 2d0 0d0) (10 2d0 0d0 0d0)))))
      (is (equal '((0 0 0) (1 1 0) (2 0 0))
                 (list (first spline) (nth 4 spline) (first (last spline))))))))

(test areas-and-faces-are-kept
  (is (equal '((:fill 7 ((0 0 0) (1 0 0) (1 1 0) (0 1 0))))
             (items-of '("SOLID" (10 0d0 0d0 0d0) (11 1d0 0d0 0d0)
                         (12 0d0 1d0 0d0) (13 1d0 1d0 0d0)))))
  ;; a width makes areas
  (is (equal '((:fill 7 ((4 1 0) (0 1 0) (0 -1 0) (4 -1 0))))
             (items-of '("LWPOLYLINE" (90 . 2) (70 . 0) (43 . 2d0)
                         (10 0d0 0d0) (10 4d0 0d0)))))
  (is (equal '((:face 7 5 (0 0 0) (1 0 0) (1 1 1)))
             (items-of '("3DFACE" (10 0d0 0d0 0d0) (11 1d0 0d0 0d0)
                         (12 1d0 1d0 1d0) (13 1d0 1d0 1d0) (70 . 9)))))
  ;; a mesh of two by two, and a polyface whose second edge is hidden
  (flet ((vertex (flags x y z &rest more)
           `("VERTEX" (10 ,x ,y ,z) (70 . ,flags) ,@more)))
    (is (equal '((:face 7 0 (0 0 0) (0 1 0) (1 1 0) (1 0 0))
                 (:face 3 2 (0 0 5) (1 0 5) (1 1 5)))
               (items-of '("POLYLINE" (70 . 16) (71 . 2) (72 . 2))
                         (vertex 64 0d0 0d0 0d0) (vertex 64 0d0 1d0 0d0)
                         (vertex 64 1d0 0d0 0d0) (vertex 64 1d0 1d0 0d0)
                         '("SEQEND")
                         '("POLYLINE" (62 . 3) (70 . 64) (71 . 3) (72 . 1))
                         (vertex 192 0d0 0d0 5d0) (vertex 192 1d0 0d0 5d0)
                         (vertex 192 1d0 1d0 5d0)
                         (vertex 128 0d0 0d0 0d0 '(71 . 1) '(72 . -2) '(73 . 3))
                         '("SEQEND"))))))

(defun hatch-square (&rest pattern)
  "The hatch of a square of 10 with a square of 2 in its middle."
  `("HATCH" (62 . 2) (10 0d0 0d0 0d0) (2 . "P") (70 . ,(if pattern 0 1)) (71 . 0)
            (91 . 2)
            (92 . 3) (72 . 0) (73 . 1) (93 . 4)
            (10 0d0 0d0) (10 10d0 0d0) (10 10d0 10d0) (10 0d0 10d0) (97 . 0)
            (92 . 0) (93 . 4)
            (72 . 1) (10 4d0 4d0) (11 6d0 4d0) (72 . 1) (10 6d0 4d0) (11 6d0 6d0)
            (72 . 1) (10 6d0 6d0) (11 4d0 6d0) (72 . 1) (10 4d0 6d0) (11 4d0 4d0)
            (97 . 0) (75 . 1) (76 . 1) ,@pattern (98 . 1) (10 1d0 1d0)))

(test hatches-fill-what-is-between-their-boundaries
  (destructuring-bind ((kind colour outer inner)) (items-of (hatch-square))
    (is (eq :fill kind))
    (is (eql 2 colour))
    (is (equal '(0 0 0) (first outer)))
    (is (null (set-exclusive-or '((4 4 0) (6 4 0) (6 6 0) (4 6 0)) inner
                                :test #'equal))))
  ;; horizontal lines 5 apart
  (is (equal '((:line 2 (0 0 0) (10 0 0)) (:line 2 (0 5 0) (4 5 0))
               (:line 2 (6 5 0) (10 5 0)))
             (items-of (hatch-square '(52 . 0d0) '(41 . 1d0) '(77 . 0) '(78 . 1)
                                     '(53 . 0d0) '(43 . 0d0) '(44 . 0d0)
                                     '(45 . 0d0) '(46 . 5d0) '(79 . 0)))))
  ;; dashes of 3, gaps of 2, a dot in the middle of the gap
  (is (equal '((:line 2 (0 3 0) (2 3 0)) (:line 2 (3 3 0)) (:line 2 (4 3 0) (7 3 0))
               (:line 2 (8 3 0)) (:line 2 (9 3 0) (10 3 0)))
             (items-of (hatch-square '(78 . 1) '(53 . 0d0) '(43 . -1d0) '(44 . 3d0)
                                     '(45 . 0d0) '(46 . 50d0) '(79 . 4)
                                     '(49 . 3d0) '(49 . -1d0) '(49 . 0d0)
                                     '(49 . -1d0))))))

(test texts-have-a-place-a-length-and-a-height
  (let ((length (thousandths
                 (nth-value 4 (clautolisp.autolisp-runtime:text-ink-box "Ab" 2d0)))))
    (is (equal `((:text 7 "Ab" (1 1 0) (,length 0 0) (0 2 0)))
               (items-of '("TEXT" (1 . "Ab") (10 1d0 1d0 0d0) (40 . 2d0)))))
    ;; to the right, at the top, upwards
    (is (equal `((:text 7 "Ab" (3 ,(- 1 length) 0) (0 ,length 0) (-2 0 0)))
               (items-of `("TEXT" (1 . "Ab") (10 9d0 9d0 0d0) (11 1d0 1d0 0d0)
                                  (40 . 2d0) (50 . ,(/ pi 2)) (72 . 2) (73 . 3)))))
    ;; between two points
    (is (equal '((:text 7 "Ab" (0 0 0) (8 0 0) (0 2 0)))
               (items-of '("TEXT" (1 . "Ab") (10 0d0 0d0 0d0) (11 8d0 0d0 0d0)
                           (40 . 2d0) (72 . 5))))))
  (is (equal (format nil "~C5 50% 3~C A" (code-char 8960) (code-char 176))
             (third (first (items-of '("TEXT" (1 . "%%c5 50%%% 3%%d \\U+0041")
                                       (10 0d0 0d0 0d0) (40 . 1d0)))))))
  (is (equal '("Bold a/b" "{x} y" "" "end")
             (clautolisp.autolisp-opendcl::paragraph-lines
              "{\\fArial|b1;Bold} \\H2.5x;\\Sa^b;\\P\\{x\\}\\~y\\P\\Pen\\Ld\\l")))
  ;; the middle of both lines is at the point, the empty text is not shown
  (let ((items (items-of '("MTEXT" (3 . "one") (1 . "\\Ptwo") (10 0d0 0d0 0d0)
                           (40 . 3d0) (41 . 0d0) (71 . 5))
                         '("TEXT" (1 . " ") (10 100d0 0d0 0d0) (40 . 1d0)))))
    (is (equal '("one" "two") (mapcar #'third items)))
    (is (equal '(1 -4) (mapcar (lambda (item) (second (fourth item))) items)))
    (dolist (item items)
      (is (< (abs (+ (first (fourth item)) (/ (first (fifth item)) 2))) 1/500))))
  (is (equal '("one two" "three four")
             (clautolisp.autolisp-opendcl::wrapped-lines "one two three four" 1d0
                                                         8d0))))

(test insertions-give-their-place-their-size-and-their-colour
  (let ((drawing (drawing-with
                  '(("PART" (1d0 0d0 0d0)
                     ("LINE" (8 . "0") (10 1d0 0d0 0d0) (11 2d0 0d0 0d0))
                     ("LINE" (8 . "0") (62 . 0) (10 1d0 0d0 0d0) (11 1d0 1d0 0d0))
                     ("LINE" (8 . "GREEN") (10 1d0 0d0 0d0) (11 1d0 0d0 1d0))
                     ("LINE" (8 . "OFF") (10 1d0 0d0 0d0) (11 1d0 0d0 9d0))
                     ("LINE" (60 . 1) (10 1d0 0d0 0d0) (11 1d0 0d0 9d0))
                     ("ATTDEF" (1 . "x") (2 . "TAG") (10 1d0 0d0 0d0) (40 . 1d0))
                     ("INSERT" (2 . "part") (10 0d0 0d0 0d0)))
                    ("OUTER" (0d0 0d0 0d0)
                     ("INSERT" (2 . "part") (8 . "BLUE") (62 . 6) (10 10d0 0d0 0d0)
                      (41 . 2d0) (42 . 3d0) (43 . 4d0)
                      (50 . 1.5707963267948966d0))
                     ("INSERT" (2 . "PART") (8 . "BLUE") (10 0d0 0d0 0d0) (70 . 2)
                      (71 . 2) (44 . 5d0) (45 . 7d0))))
                  '(("0" (62 . 7)) ("green" (62 . 3)) ("BLUE" (62 . 5))
                    ("OFF" (62 . -1))))))
    (is (equal '((:line 7 (1 0 0) (2 0 0)) (:line 7 (1 0 0) (1 1 0))
                 (:line 3 (1 0 0) (1 0 1)))
               (butlast (scene-items-in drawing "part"))))
    (is (equal "TAG" (third (first (last (scene-items-in drawing "PART"))))))
    (let ((items (scene-items-in drawing "OUTER")))
      (is (equal '((:line 5 (10 0 0) (10 2 0)) (:line 6 (10 0 0) (7 0 0))
                   (:line 3 (10 0 0) (10 0 4)))
                 (subseq items 0 3)))
      (is (= 15 (length items)))
      (is (equal '(:line 5 (5 7 0) (5 8 0)) (nth 13 items))))
    (is (null (scene-items-in drawing "none")))))

(test large-scenes-are-cut
  (let ((clautolisp.autolisp-opendcl::*largest-scene* 5)
        (line '("LINE" (10 0d0 0d0 0d0) (11 1d0 0d0 0d0))))
    (let ((*standard-output* (make-string-output-stream)))
      (is (= 2 (length (items-of line line line line))))
      (is (search "too large" (get-output-stream-string *standard-output*))))))

;;; The functions

(defun blocks-project ()
  "Main has a view, View, and a list, List."
  (project
   (list
    (form 0 "main" "" -1
          (list
           (control 1 1 (list (name-property "Main")
                              (integer-property "Width" 300)
                              (integer-property "Height" 200)
                              (event "Initialize" "c:Main#OnInitialize")))
           (list-control 22 2 "View"
                         (text-property "BlockName" "square")
                         (integer-property "InterfaceMode" 1)
                         (integer-property "RenderMode" 2)
                         (event "Clicked" "c:Main/View#OnClicked")
                         (placed 10 10 101 101))
           (list-control 27 3 "List"
                         (integer-property "Sorting" 2)
                         (integer-property "BlockListStyle" 0)
                         (flag-property "MultipleSelection" nil)
                         (event "Clicked" "c:Main/List#OnClicked")
                         (event "DblClicked" "c:Main/List#OnDblClicked")
                         (placed 120 10 150 150)))))
   '()))

(defparameter *make-blocks*
  "(foreach b '((\"Square\" 1.0) (\"BIG\" 2.0) (\"alpha\" 1.0))
     (entmake (list '(0 . \"BLOCK\") (cons 2 (car b)) '(70 . 0) '(10 0.0 0.0 0.0)))
     (entmake (list '(0 . \"LINE\") '(8 . \"0\") '(62 . 1) '(10 0.0 0.0 0.0)
                    (list 11 (cadr b) (cadr b) 0.0)))
     (entmake '((0 . \"ENDBLK\"))))
   (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 30.0 10.0 0.0)))")

(defun call-with-block-file (function)
  "Call FUNCTION with the name of a drawing that has the blocks IN-FILE and *U1 and
a line in its model space."
  (let ((drawing (drawing-with
                  '((nil nil ("LINE" (8 . "0") (10 0d0 0d0 0d0) (11 4d0 2d0 0d0)))
                    ("IN-FILE" (0d0 0d0 0d0)
                     ("LINE" (8 . "0") (10 0d0 0d0 0d0) (11 1d0 0d0 0d0)))
                    ("*U1" (0d0 0d0 0d0)
                     ("LINE" (8 . "0") (10 0d0 0d0 0d0) (11 1d0 0d0 0d0)))))))
    (loop for (name . point) in '(("EXTMIN" 0d0 0d0 0d0) ("EXTMAX" 4d0 2d0 0d0))
          do (clautolisp.drawing:ensure-drawing-variable
              drawing name :kind :point :value point))
    (uiop:with-temporary-file (:pathname file :type "dxf")
      (clautolisp.drawing:write-drawing drawing file :format :dxf-ascii)
      (funcall function (substitute #\/ #\\ (uiop:native-namestring
                                              (truename file)))))))

(defun blocks-value (program file &optional (messages '()))
  "The value of PROGRAM, where v is the view, l the list and f is FILE."
  (let ((*drawing-p* t))
    (value-in-form (format nil "~A (setq v Demo/Main/View l Demo/Main/List f ~S)
                                (dcl-BlockList-Reset l) ~A"
                           *make-blocks* file program)
                   messages (blocks-project))))

(defun scene-sizes (sent)
  "The sizes of the scenes the view was sent."
  (mapcar (lambda (scene) (mapcar #'thousandths (second scene)))
          (sent-to sent 2 "Scene")))

(test blocks-are-displayed
  (call-with-block-file
   (lambda (file)
     (flet ((shown (program &optional (messages '()))
              (multiple-value-bind (value sent) (blocks-value program file messages)
                (list value (first (last (scene-sizes sent)))
                      (first (last (sent-to sent 2 "View")))))))
       (is (equal '((t "square") (1 1 0) (0d0 0d0 1d0 0d0 nil nil))
                  (shown "(list (dcl-BlockView-DisplayBlock v \"square\")
                                (dcl-Control-GetBlockName v))")))
       ;; an unknown block leaves what is shown
       (is (equal '((t nil) (2 2 0) (-1d0 -1d0 1d0 0.5d0 t nil))
                  (shown "(list (dcl-BlockView-DisplayBlockToScale v \"BIG\" 6 0.5)
                                (dcl-BlockView-DisplayBlock v \"none\"))")))
       (is (equal '(t (1 1 0) (1d0 2d0 0d0 3d0 nil nil))
                  (shown "(dcl-BlockView-DisplayBlock v \"alpha\" 1.0 2.0 3.0)")))
       (is (equal '(t (1 1 0) (1d0 2d0 3d0 4d0 nil nil))
                  (shown "(dcl-BlockView-DisplayBlock v \"alpha\" 1.0 2.0 3.0 4.0)")))
       ;; the property does it too
       (is (equal '(2 2 0) (second (shown "(dcl-Control-SetBlockName v \"BIG\")"))))
       (is (equal '((t nil (4d0 2d0) t) (4 2 0) (0d0 0d0 1d0 0d0 nil t))
                  (shown "(list (dcl_BlockView_LoadDwg v f)
                                ;; that is for blocks of the current drawing
                                (dcl-BlockView-DisplayBlock v \"in-file\")
                                (progn (dcl-BlockView-DisplayDwg v f)
                                       (dcl-BlockView-GetDwgSize v))
                                (dcl-BlockView-DisplayDwg v f))")))
       (is (equal '((t t nil ("*Model_Space" "*Paper_Space" "*U1" "IN-FILE")) (1 0 0)
                    (0d0 0d0 1d0 0d0 nil nil))
                  (shown "(list (dcl-BlockView-PreLoadDwg v f)
                                (dcl-BlockView-DisplayBlock v \"in-file\")
                                (dcl-BlockView-DisplayBlock v \"\")
                                (progn (dcl-BlockView-PreLoadDwg v f)
                                       (dcl-BlockView-DisplayBlock v \"in-file\")
                                       (vl-remove-if '(lambda (x) (wcmatch x \"`*Paper_Space?\"))
                                         (dcl-BlockView-GetBlockList v))))")))
       (is (equal '((t nil) nil nil)
                  (shown "(list (dcl-BlockView-Clear v)
                                (dcl-BlockView-PreLoadDwg v \"no-such.dwg\"))")))
       (is (equal '(t t t t)
                  (first (shown "(list (dcl-BlockView-DisplayPaperSpace v)
                                       (dcl-BlockView-Zoom v 2)
                                       (dcl-BlockView-SetHighlight v 1)
                                       (dcl-BlockView-RemoveHighlight v))"
                                '((:reply 1 (:ok t)))))))))))

(test a-block-is-shown-again-after-a-change
  (multiple-value-bind (value sent)
      (blocks-value
       "(dcl-BlockView-DisplayBlock v \"square\" 6)
        (dcl-BlockView-Zoom v 1.5)
        (setq e (tblobjname \"BLOCK\" \"square\") e (entnext e) d (entget e))
        (entmod (subst '(11 3.0 1.0 0.0) (assoc 11 d) d))
        (dcl-BlockView-RefreshBlock v)"
       "" '((:reply 1 (:ok t))))
    (is (eq t value))
    (is (equal '((1 1 0) (3 1 0)) (scene-sizes sent)))
    ;; from where it is seen does not change
    (is (= 1 (length (sent-to sent 2 "View"))))))

(test the-arguments-of-views-are-checked
  (dolist (arguments '("" "\"square\" 10" "\"square\" 1 2.0 3" "\"square\" 1.0"
                       "\"square\" 1.0 2.0" "\"square\" \"x\""))
    (is (eq t (blocks-value (format nil "(vl-catch-all-error-p
                                           (vl-catch-all-apply 'eval
                                             '((dcl-BlockView-DisplayBlock v ~A))))"
                                    arguments)
                            ""))
        "~S" arguments)))

(test blocks-are-listed
  (call-with-block-file
   (lambda (file)
     (multiple-value-bind (value sent)
         (blocks-value
          "(defun all () (mapcar '(lambda (i) (dcl-BlockList-GetItemText l i)) '(0 1 2)))
           (list (dcl-BlockList-GetCount l)
                 (all)
                 (dcl-BlockList-GetCurSel l)
                 (dcl-BlockList-SetCurSel l 1)
                 (dcl-BlockList-GetCurSel l)
                 (dcl-BlockList-GetSelectedItems l)
                 (dcl-BlockList-SortTextItems l nil)
                 (all)
                 (dcl-BlockList-GetSelectedNths l)
                 (dcl-BlockList-Reset l)
                 (dcl-BlockList-GetSelectedItems l)
                 (dcl-BlockList-GetSelCount l)
                 (dcl-BlockList-GetFileName l)
                 (dcl-BlockList-LoadDwg l f)
                 (all)
                 (dcl-BlockList-GetFileName l)
                 (dcl-BlockList-GetSelCount l)
                 (dcl-BlockList-SetCurSel l 0)
                 (dcl-BlockList-SetCurSel l -1)
                 (dcl-BlockList-GetCurSel l)
                 (dcl-BlockList-GetSelCount l)
                 (dcl-BlockList-LoadDwg l \"no-such.dwg\")
                 (dcl-BlockList-GetFileName l)
                 (dcl-BlockList-GetCount l)
                 (dcl-BlockList-Arrange l 2))"
          file '((:reply 1 (:ok t))))
       (is (equal (list 3 '("alpha" "BIG" "Square") -1 t 1 '("BIG") t
                        '("alpha" "Square" "BIG") '(2) t '("BIG") 1 nil
                        t '("IN-FILE" "" "") file 0 t t 0 0 nil nil 1 t)
                  value))
       (is (equal '((("IN-FILE" 0))) (first (last (sent-to sent 3 "Rows")))))
       (is (equal '((1 0 0)) (mapcar (lambda (scene)
                                       (mapcar #'thousandths (second scene)))
                                     (first (last (sent-to sent 3
                                                           "BlockScenes"))))))))))

(test block-controls-work-without-a-drawing
  (is (equal '(0 nil nil nil t)
             (value-in-form
              "(setq v Demo/Main/View l Demo/Main/List)
               (list (dcl-BlockList-GetCount l) (dcl-BlockView-GetBlockList v)
                     (dcl-BlockView-GetDwgSize v)
                     (dcl-BlockView-DisplayBlock v \"square\")
                     (dcl-BlockView-RefreshBlock v))"
              '() (blocks-project)))))

;;; With the real renderer

(test the-qt-renderer-shows-blocks
  (let ((*drawing-p* t))
    (call-with-user
     '((:cell "Main" "List" 1 0) (:cell "Main" "List" 2 0 :double)
       (:click "Main" "View") (:close "Main"))
     (lambda ()
       (is (string=
            ""
            (with-output-to-string (*standard-output*)
              (evaluate
               (format nil "~A (setq trace nil)
                 (defun note (x) (setq trace (append trace (list x))))
                 (defun c:Main#OnInitialize (/)
                   (note (dcl-BlockView-DisplayBlock Demo/Main/View \"BIG\" 9 2.0))
                   (note (dcl-BlockView-Zoom Demo/Main/View 0.5))
                   (note (dcl-BlockView-SetHighlight Demo/Main/View 1)))
                 (defun c:Main/List#OnClicked (row /)
                   (note row)
                   (note (dcl-BlockList-GetSelectedItems Demo/Main/List)))
                 (defun c:Main/List#OnDblClicked (row /)
                   (note (dcl-BlockView-DisplayBlock Demo/Main/View
                           (dcl-BlockList-GetItemText Demo/Main/List row))))
                 (defun c:Main/View#OnClicked (/)
                   (note (dcl-Control-GetBlockName Demo/Main/View)))
                 (dcl-Form-Show Demo/Main)"
                       *make-blocks*)))))
       (is (equal '(t t t 1 ("BIG") t "Square") (evaluate "trace"))))
     (blocks-project))))
