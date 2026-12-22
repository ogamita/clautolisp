(in-package #:clautolisp.drawing.tests)

(in-suite drawing-suite)

;;;; insertion-tests.lisp -- a drawing copied into another one, as a block.

(defun groups-of (entity code)
  "The values of the groups CODE of ENTITY."
  (loop for pair in (entity-dxf entity)
        when (eql (car pair) code) collect (cdr pair)))

(defun types-in (drawing block)
  (mapcar (lambda (entity) (first (groups-of entity 0))) (block-entities drawing block)))

(defun line (&rest more)
  (list* (cons 0 "LINE") (cons 8 "0") (list 10 0d0 0d0 0d0) (list 11 1d0 0d0 0d0) more))

(defun source-drawing ()
  "A drawing with a layer, a style, a block with a line, an anonymous one, a polyline,
an image and its definition, and a line in the paper space."
  (let ((d (make-drawing :handle-seed 256)))
    (flet ((record (kind name &rest data)
             (symbol-table-record-id
              (add-table-record d (make-symbol-table-record
                                   :kind kind :name name
                                   :data (cons (cons 2 name) data))))))
      (let* ((model (record :block-record "*Model_Space"))
             (style (record :style "Mine" (cons 3 "mine.ttf"))))
        (record :layer "Walls" (cons 62 1))
        (record :layer "Doors" (cons 62 2))
        (record :layer "Other|Layer" (cons 62 3))
        (record :dimstyle "Dims" (cons 105 "FFFF") (cons 340 style))
        (dolist (name '("Bolt" "*U1"))
          (record :block-record name)
          (add-block d name (list (cons 0 "BLOCK") (cons 5 "F0") (cons 2 name)
                                  (cons 70 0) (list 10 1d0 0d0 0d0))))
        (add-entity d (line) :block "Bolt")
        (add-entity d (line) :block "*U1")
        (add-entity d (list (cons 0 "INSERT") (cons 8 "Doors") (cons 2 "*U1")
                            (cons 330 model) (list 10 2d0 0d0 0d0)))
        (let ((polyline (add-entity d (list (cons 0 "POLYLINE") (cons 8 "Walls")
                                            (cons 66 1) (cons 330 model)))))
          (dolist (type '("VERTEX" "SEQEND"))
            (add-entity d (list (cons 0 type) (cons 8 "Walls")
                                (cons 330 (entity-handle-id polyline))
                                (list 10 3d0 0d0 0d0)))))
        (add-entity d (list (cons 0 "POLYLINE") (cons 8 "0") (cons 66 1) (cons 67 1)))
        (add-entity d (list (cons 0 "VERTEX") (cons 8 "0") (list 10 0d0 0d0 0d0)))
        (add-entity d (list (cons 0 "SEQEND") (cons 8 "0")))
        (let ((folder (entity-handle-id (add-entity d (list (cons 0 "DICTIONARY"))
                                                    :object-p t)))
              (definition (entity-handle-id
                           (add-entity d (list (cons 0 "IMAGEDEF") (cons 1 "a.png"))
                                       :object-p t))))
          (dictionary-add-entry d (entity-handle-id (ensure-root-dictionary d))
                                "ACAD_IMAGE_DICT" folder)
          (dictionary-add-entry d folder "A" definition)
          (add-entity d (list (cons 0 "IMAGE") (cons 8 "0")
                              (cons 102 "{ACAD_REACTORS") (cons 330 "ABCDEF") (cons 102 "}")
                              (cons 340 definition) (cons 360 "ABCDEF"))))
        (add-entity d (line (list -3 (list "APP" (cons 1000 "text")
                                           (cons 1005 (drawing-last-handle d))))))
        (ensure-drawing-variable d "INSBASE" :kind :point :value '(5d0 6d0 0d0))))
    d))

(defun drawing-last-handle (drawing)
  (first (drawing-creation-order drawing)))

(defun drawing-with-handles ()
  "A drawing whose handles are those of the source too."
  (let ((d (make-drawing)))
    (loop repeat 300 do (add-entity d (line)))
    d))

(test an-inserted-drawing-is-a-block
  (let* ((source (source-drawing))
         (target (drawing-with-handles))
         (count (drawing-entity-count source))
         (header (insert-drawing target source "Part")))
    (is (equal "Part" (cdr (assoc 2 header))))
    (is (equal '(5d0 6d0 0d0) (cdr (assoc 10 header))))
    (is (eql 0 (cdr (assoc 70 header))))
    (is (find-table-record target :block-record "part"))
    (is (eql 0 (block-units target "Part")))
    ;; what is in the paper space is not there
    (is (equal '("INSERT" "POLYLINE" "VERTEX" "SEQEND" "IMAGE" "LINE")
               (types-in target "Part")))
    ;; the source has not changed
    (is (= count (drawing-entity-count source)))
    (is (null (find-block source "Part")))
    ;; each handle is that of one thing
    (let ((handles '()))
      (map-entities (lambda (entity) (push (entity-handle-id entity) handles)) target)
      (dolist (kind '(:layer :style :dimstyle :block-record))
        (map-table-records (lambda (record) (push (symbol-table-record-id record) handles))
                           target kind))
      (map-blocks (lambda (name header)
                    (declare (ignore name))
                    (push (cdr (assoc 5 header)) handles))
                  target)
      (is (= (length handles) (length (remove-duplicates handles :test #'equal))))
      (is (every (lambda (handle) (< (handle->integer handle)
                                     (drawing-handle-seed target)))
                 handles)))))

(test the-tables-come-with-an-inserted-drawing
  (let ((source (source-drawing))
        (target (drawing-with-handles)))
    (add-table-record target (make-symbol-table-record :kind :layer :name "WALLS"
                                                       :data '((2 . "WALLS") (62 . 7))))
    (insert-drawing target source "Part")
    ;; that of the target counts
    (is (equal "WALLS" (first (groups-of (second (block-entities target "Part")) 8))))
    (is (eql 7 (cdr (assoc 62 (table-record-dxf
                               (find-table-record target :layer "Walls"))))))
    (is (eql 2 (cdr (assoc 62 (table-record-dxf
                               (find-table-record target :layer "Doors"))))))
    (is (null (find-table-record target :layer "Other|Layer")))
    (let ((style (find-table-record target :style "Mine"))
          (dims (table-record-dxf (find-table-record target :dimstyle "Dims"))))
      (is (equal (symbol-table-record-id style) (cdr (assoc 340 dims))))
      (is (null (assoc 105 dims))))
    ;; blocks: used or not
    (is (equal '("LINE") (types-in target "Bolt")))
    (is (equal '(1d0 0d0 0d0) (cdr (assoc 10 (find-block target "Bolt")))))))

(test the-pointers-of-an-inserted-drawing
  (let ((source (source-drawing))
        (target (drawing-with-handles)))
    ;; an anonymous block of another drawing is another block
    (add-block target "*U1" (list (cons 0 "BLOCK") (cons 5 "9000") (cons 2 "*U1")))
    (insert-drawing target source "Part")
    (destructuring-bind (insert polyline vertex end image line)
        (block-entities target "Part")
      (declare (ignore end))
      (let ((record (symbol-table-record-id
                     (find-table-record target :block-record "Part"))))
        (is (equal (list record) (groups-of insert 330)))
        (is (equal (list record) (groups-of polyline 330))))
      (is (equal '("*U2") (groups-of insert 2)))
      (is (equal '("LINE") (types-in target "*U2")))
      (is (equal (list (entity-handle-id polyline)) (groups-of vertex 330)))
      (is (null (groups-of image 102)))
      (is (null (groups-of image 330)))
      (is (null (groups-of image 360)))
      (let ((definition (find-entity target (first (groups-of image 340)))))
        (is (equal '("a.png") (groups-of definition 1)))
        (is (equal (list (cons "A" (entity-handle-id definition)))
                   (dictionary-object-entries
                    target
                    (dictionary-member-handle
                     target (drawing-root-dictionary-handle target)
                     "ACAD_IMAGE_DICT")))))
      (is (equal (entity-handle-id image)
                 (cdr (third (first (first (groups-of line -3))))))
          "~S" (groups-of line -3)))))

(test an-inserted-drawing-replaces-a-block
  (let ((target (drawing-with-handles))
        (source (source-drawing)))
    (insert-drawing target source "Part")
    (let ((record (symbol-table-record-id (find-table-record target :block-record "Part")))
          (new (make-drawing)))
      (add-entity new (list (cons 0 "ATTDEF") (cons 8 "0") (cons 2 "TAG")))
      (insert-drawing target new "PART")
      (is (equal '("ATTDEF") (types-in target "Part")))
      (is (equal record (symbol-table-record-id
                         (find-table-record target :block-record "Part"))))
      (is (eql 2 (cdr (assoc 70 (find-block target "Part")))))
      (is (equal '(0d0 0d0 0d0) (cdr (assoc 10 (find-block target "Part")))))
      ;; what it brought stays
      (is (find-block target "Bolt")))
    ;; the image has the definition that was there
    (insert-drawing target source "Again")
    (let ((definitions 0))
      (map-entities (lambda (entity)
                      (when (equal '("IMAGEDEF") (groups-of entity 0)) (incf definitions)))
                    target)
      (is (= 1 definitions)))))

(test a-block-cannot-be-in-itself
  (let ((source (source-drawing))
        (target (make-drawing)))
    (add-entity source (list (cons 0 "INSERT") (cons 8 "0") (cons 2 "BOLT")))
    (signals drawing-error (insert-drawing target source "Bolt"))
    (signals drawing-error (insert-drawing target source ""))
    (signals drawing-error (insert-drawing target source "*Model_Space"))
    (is (= 0 (drawing-entity-count target)))
    (is (null (find-block target "Bolt"))))
  ;; nor in one that the target has
  (let ((source (make-drawing))
        (target (make-drawing)))
    (add-entity source (list (cons 0 "INSERT") (cons 8 "0") (cons 2 "Outer")))
    (dolist (names '(("Outer" "Middle") ("Middle" "Inner")))
      (destructuring-bind (name used) names
        (add-block target name (list (cons 0 "BLOCK") (cons 2 name)))
        (add-entity target (list (cons 0 "INSERT") (cons 8 "0") (cons 2 used))
                    :block name)))
    (signals drawing-error (insert-drawing target source "Inner"))
    (is (null (find-block target "Inner")))
    (finishes (insert-drawing target source "Other"))))

(test an-inserted-drawing-can-be-written
  (let ((target (make-drawing :version :ac1027)))
    (insert-drawing target (source-drawing) "Part")
    (add-entity target (list (cons 0 "INSERT") (cons 8 "0") (cons 2 "Part")
                             (list 10 0d0 0d0 0d0)))
    (let* ((text (with-output-to-string (out) (dxf-write-drawing-to-stream target out)))
           (read (with-input-from-string (in text) (dxf-read-drawing-from-stream in))))
      (is (equal (types-in target "Part") (types-in read "Part")))
      ;; and inserted again, as read from a file
      (let ((other (make-drawing)))
        (insert-drawing other read "Whole")
        (is (equal '("INSERT") (types-in other "Whole")))
        (is (equal (types-in target "Part") (types-in other "Part")))))))

(test the-table-of-a-file-has-block-records
  (let ((d (make-drawing))
        (header (list (cons 0 "BLOCK") (cons 2 "Made") (cons 70 2) (list 10 1d0 0d0 0d0))))
    (add-table-record d (make-symbol-table-record :kind :block-record :name "Made"
                                                  :data header))
    (add-block d "Made" header)
    (let* ((text (with-output-to-string (out) (dxf-write-drawing-to-stream d out)))
           (read (with-input-from-string (in text) (dxf-read-drawing-from-stream in)))
           (record (table-record-dxf (find-table-record read :block-record "Made"))))
      (is (equal "BLOCK_RECORD" (cdr (assoc 0 record))))
      (is (eql 0 (cdr (assoc 70 record))))
      (is (null (assoc 10 record)))
      (is (eql 2 (cdr (assoc 70 (find-block read "Made"))))))))
