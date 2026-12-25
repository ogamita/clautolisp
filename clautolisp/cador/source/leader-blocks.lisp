;;;; leader-blocks.lisp -- multileaders whose content is a block, or none; attached at the top or the bottom; the colour of
;;;; their lines. Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-multileader-4.lsp and -5.lsp.
;;;;
;;;; The CONTEXT_DATA has, in place of the groups of the text: 341 the block, 14 its normal, 15 its place, 16 its scales, 46 its
;;;; angle, 93 its colour and 47 sixteen times, the rows of a matrix. The groups of the entity name the block (344), its
;;;; scales (10) and, for each attribute, the ATTDEF (330) and the text (302).

(in-package #:clautolisp.cador)

(defun %leader-content (data)
  "What the MULTILEADER DATA shows: :BLOCK, :TEXT, or NIL for nothing."
  (cond ((eql 1 (%part-group data :context 296 0)) :block)
        ((eql 1 (%part-group data :context 290 1)) :text)))

(defun %content-tails (data)
  "The tails of DATA that begin with the content of its context and with what follows it."
  (let ((start (member (row-pair (%row data :context 290)) data :test #'eq)))
    (values start (member (row-pair (%row data :context 110)) start :test #'eq))))

(defun %put-leader-content (data groups)
  "The MULTILEADER DATA with GROUPS in place of the text or the block of its context."
  (multiple-value-bind (start end) (%content-tails data)
    (append (ldiff data start) groups end)))

;;; --- The block ------------------------------------------------------------------------------------------------------

(defun %leader-block-name (host data)
  (or (%record-name-of-handle host :block-record (%part-group data :context 341)) ""))

(defun %leader-block-scale (data) (%num (first (%part-group data :context 16 '(1.0d0)))))

(defun %leader-block-axes (data)
  "(values ALONG UP) of the block of DATA."
  (let* ((axes (%plane-axes (%3d (%part-group data :context 14 '(0 0 1))))) (angle (%num (%part-group data :context 46 0.0d0)))
         (c (cos angle)) (s (sin angle)))
    (values (%tidy (%v+ (%v* c (first axes)) (%v* s (second axes))))
            (%tidy (%v- (%v* c (second axes)) (%v* s (first axes)))))))

(defun %block-base (host name)
  (let ((record (cador-find-table-record host :block-record name)))
    (%3d (or (and record (%group (%record-table-data host record) 10)) '(0 0 0)))))

(defun %block-sides (host name)
  "(LEFT RIGHT LOW HIGH) of what is in the block NAME, from its base point."
  (let* ((box (with-block-boxes () (%block-box host name))) (base (%block-base host name))
         (corners (and (consp box) (mapcar (lambda (corner) (%v- corner base)) (%box-corners box)))))
    (if corners
        (let ((xs (mapcar #'first corners)) (ys (mapcar #'second corners)))
          (list (reduce #'min xs) (reduce #'max xs) (reduce #'min ys) (reduce #'max ys)))
        (list 0.0d0 0.0d0 0.0d0 0.0d0))))

(defun %block-reach (host name rightward &optional (height 0.0d0))
  "Where the horizontal line HEIGHT above the base point of the block NAME first meets it, coming from the left, or from
the right unless RIGHTWARD; a line in the block that lies on it does not count."
  (destructuring-bind (left right low high) (%block-sides host name)
    (declare (ignore low high))
    (let* ((base (%block-base host name))
           (line (%iw-line-curve (%v+ base (list (- left 1.0d0) height 0.0d0)) (%v+ base (list (+ right 1.0d0) height 0.0d0)) 0d0 1d0))
           (places (loop for handle in (%block-entity-handles host name)
                         for entity = (cador-find-entity-by-handle host handle)
                         append (loop for curve in (and entity (ignore-errors (entity-intersection-curves host entity nil)))
                                      append (loop for point in (%iw-pair-points line curve :autocad)
                                                   when (and (%iw-key line point) (%iw-key curve point))
                                                     collect (- (first point) (first base)))))))
      (cond ((null places) (if rightward left right))
            (rightward (reduce #'min places))
            (t (reduce #'max places))))))

(defun %leader-landing-end (data)
  (%v+ (%3d (%part-group data :leader 10 '(0 0 0)))
       (%v* (%landing-length data) (%3d (%part-group data :leader 11 '(1 0 0))))))

(defun %block-offset (host data)
  "From the end of the landing to the place of the block of DATA. It hangs with the middle of its side there or, with
BlockConnectionType 1, at the height of its base point."
  (multiple-value-bind (along up) (%leader-block-axes data)
    (let* ((name (%leader-block-name host data)) (scale (%leader-block-scale data))
           (rightward (%rightward-p (%3d (%part-group data :leader 11 '(1 0 0))) along)))
      (if (eql 1 (%part-group data :context 177 0))
          (%v* (- (* scale (%block-reach host name rightward))) along)
          (destructuring-bind (left right low high) (%block-sides host name)
            (declare (ignore right))
            (%v+ (%v* (* scale (cond ((not (%bricscad-p)) (- (%block-reach host name rightward (/ (+ low high) 2))))
                                     (rightward (- left))
                                     ;; it takes the left side for the right one
                                     (t left)))
                      along)
                 (%v* (* scale (/ (+ low high) -2)) up)))))))

(defun %put-block-matrix (host data)
  "DATA with the place of its block in the matrix 47: on AutoCAD that of the origin of the block, on BricsCAD of its base."
  (let* ((index -1) (base (%block-base host (%leader-block-name host data)))
         (from (if (%bricscad-p)
                   '(0 0 0)
                   (%v* (%leader-block-scale data)
                        (multiple-value-bind (along up) (%leader-block-axes data)
                          (%v+ (%v* (first base) along) (%v* (second base) up))))))
         (place (%v- (%3d (%part-group data :context 15 '(0 0 0))) from)))
    (%map-parts (lambda (section code value)
                  (declare (ignore value))
                  (when (and (eq section :context) (eql code 47))
                    (multiple-value-bind (row column) (floor (incf index) 4)
                      (and (< row 3) (= column 3) (nth row place)))))
                data)))

(defun %put-block-scales (data ratio)
  "DATA with its block RATIO times as large; the place in the matrix stays."
  (let ((index -1))
    (%map-parts (lambda (section code value)
                  (when (eq section :context)
                    (case code
                      (16 (mapcar (lambda (scale) (* ratio (%num scale))) value))
                      (47 (multiple-value-bind (row column) (floor (incf index) 4)
                            (and (< row 3) (< column 3) (* ratio (%num value))))))))
                data)))

(defun %with-laid-out-block (host data &key (base t) (matrix (%bricscad-p)))
  "The MULTILEADER DATA with its block at the end of the landing; BASE: the base point of its context follows, MATRIX: its
matrix too."
  (let* ((end (%leader-landing-end data)) (data (%put-leader-part data :context 15 (%v+ end (%block-offset host data)))))
    (when base (setf data (%put-leader-part data :context 10 (copy-list end))))
    (if matrix (%put-block-matrix host data) data)))

(defun %with-landing-at-block (host data)
  "The MULTILEADER DATA with its landing where its block wants it."
  (%put-leader-part data :leader 10
                    (%v- (%v- (%3d (%part-group data :context 15 '(0 0 0))) (%block-offset host data))
                         (%v* (%landing-length data) (%3d (%part-group data :leader 11 '(1 0 0)))))))

(defun %block-times-in-size (host data ratio)
  "The MULTILEADER DATA, whose other sizes are RATIO times as large, with its block so."
  (let ((data (%put-block-scales data ratio)))
    ;; on BricsCAD the block stays where it is
    (if (%bricscad-p) (%with-landing-at-block host data) (%with-laid-out-block host data))))

(defun %leader-attribute-groups (host name)
  "The groups of the entity for the attributes of the block NAME."
  (loop for attdef in (%block-attdefs host name)
        for index from 1
        append (list (cons 330 (entity-handle-id attdef)) (cons 177 index) (cons 44 0.0d0)
                     (cons 302 (or (%com-string (%entity-group-value attdef 1)) "")))))

(defun %attribute-tails (data)
  "The tails of DATA that begin with the groups of its attributes and with what follows them."
  (values (rest (member (row-pair (%row data :entity 293)) data :test #'eq))
          (member (row-pair (%row data :entity 294)) data :test #'eq)))

(defun %with-leader-block (host data name)
  "The MULTILEADER DATA with the block NAME for its content, or NIL when there is none."
  (let* ((record (cador-find-table-record host :block-record name)) (handle (and record (symbol-table-record-id record)))
         (scale (* (%num (%part-group data :context 40 1.0d0)) (%num (first (%part-group data :entity 10 '(1.0d0))))))
         (bricscad (%bricscad-p)) (new (not (eq :block (%leader-content data)))))
    (when handle
      (multiple-value-bind (from to) (%attribute-tails data)
        (setf data (append (ldiff data from) (%leader-attribute-groups host name) to)))
      (setf data (%own-value (%put-leader-part (%put-leader-part data :entity 172 1) :entity 344 handle :before 93) #x80400))
      (if new
          (let ((end (%v+ (%leader-landing-end data)
                          (%v* (%num (%part-group data :context 145 0.0d0)) (%3d (%part-group data :leader 11 '(1 0 0)))))))
            (setf data (%put-leader-content
                        data
                        (append (list (cons 290 0) (cons 296 1) (cons 341 handle)
                                      (cons 14 (%3d (%part-group data :context 11 '(0 0 1)))) (cons 15 (copy-list end))
                                      (cons 16 (list scale scale scale)) (cons 46 0.0d0) (cons 93 (if bricscad -1056964608 -1073741824)))
                                (loop for row below 4
                                      append (loop for column below 4
                                                   collect (cons 47 (cond ((= row column 3) 1.0d0) ((= row column) scale)
                                                                          ((and (= column 3) (< row 3)) (%num (nth row end)))
                                                                          (t 0.0d0)))))))))
          (setf data (%put-leader-part data :context 341 handle)))
      (%with-laid-out-block host data :base (not bricscad) :matrix (or new bricscad)))))

(defun %with-block-of-style (host data style)
  "The new MULTILEADER DATA with the block of its STYLE, as AddMLeader of AutoCAD makes it (probe-multileader-6.lsp): at the
origin, with empty attributes; or NIL when there is none."
  (let* ((handle (%group style 343)) (name (%record-name-of-handle host :block-record handle)))
    (flet ((real (code default) (%num (or (%group style code) default))))
      (when name
        (let* ((sizes (list (real 47 1.0d0) (real 49 1.0d0) (real 140 1.0d0))) (angle (real 141 0.0d0))
               (scales (%v* (%num (%part-group data :context 40 1.0d0)) sizes)) (connection (or (%group style 177) 0))
               (c (cos angle)) (s (sin angle)))
          (multiple-value-bind (from to) (%attribute-tails data)
            (setf data (append (ldiff data from)
                               (mapcar (lambda (pair) (if (eql 302 (car pair)) (cons 302 "") pair)) (%leader-attribute-groups host name))
                               to)))
          (setf data (%put-leader-parts (%put-leader-part data :entity 344 handle :before 93)
                                        (list :entity 10 sizes) (list :entity 43 angle) (list :entity 176 connection)
                                        (list :context 177 connection)))
          (setf data (%put-leader-content
                      data
                      (append (list (cons 290 0) (cons 296 1) (cons 341 handle) (cons 14 (list 0.0d0 0.0d0 1.0d0))
                                    (cons 15 (list 0.0d0 0.0d0 0.0d0)) (cons 16 scales) (cons 46 angle)
                                    (cons 93 -1073741824))
                              (loop for row in (list (list (* c (first scales)) (- (* s (second scales))) 0.0d0 0.0d0)
                                                     (list (* s (first scales)) (* c (second scales)) 0.0d0 0.0d0)
                                                     (list 0.0d0 0.0d0 (third scales) 0.0d0) (list 0.0d0 0.0d0 0.0d0 1.0d0))
                                    append (loop for number in row collect (cons 47 number))))))
          (setf data (%put-block-matrix host data))
          (destructuring-bind (left right low high) (%block-sides host name)
            (declare (ignore right))
            (%put-leader-part data :context 10
                              (list (* (first scales) left)
                                    (if (eql 1 connection) 0.0d0 (* (second scales) (/ (+ low high) 2)))
                                    0.0d0))))))))

(defun %leader-insert (host data)
  "The groups of the block of the MULTILEADER DATA, as an INSERT."
  (let ((scales (%part-group data :context 16 '(1.0d0 1.0d0 1.0d0))) (normal (%3d (%part-group data :context 14 '(0 0 1)))))
    (append (list (cons 0 "INSERT") (cons 100 "AcDbBlockReference"))
            (and (%leader-attributes data) (list (cons 66 1)))
            (list (cons 2 (%leader-block-name host data))
                  (cons 10 (%world->plane (%plane-axes normal) (%3d (%part-group data :context 15 '(0 0 0)))))
                  (cons 41 (%num (first scales))) (cons 42 (%num (second scales))) (cons 43 (%num (third scales)))
                  (cons 50 (%num (%part-group data :context 46 0.0d0))) (cons 70 0) (cons 71 0) (cons 44 0.0d0) (cons 45 0.0d0)
                  (cons 210 normal)))))

(defun %leader-attributes (data)
  "(HANDLE . PAIR) of each attribute of DATA: the ATTDEF, and the group of its text."
  (multiple-value-bind (from to) (%attribute-tails data)
    (loop with handle = nil
          for pair in (ldiff from to)
          when (eql 330 (car pair)) do (setf handle (cdr pair))
          when (and handle (eql 302 (car pair))) collect (cons (shiftf handle nil) pair))))

(defun %leader-insert-parts (host data)
  "The groups of the INSERT of the MULTILEADER DATA, and of its attributes."
  (let* ((color (%part-group data :entity 93 -1056964608))
         (color (and (/= color -1056964608) (cons 62 (funcall '%color-of-raw color))))
         (insert (append (%leader-insert host data) (and color (list color))))
         (attributes (%leader-attributes data)) (base (%block-base host (%group insert 2))))
    (cons insert
          (and attributes
               (append (loop for (handle . text) in attributes
                             for attdef = (cador-find-entity-by-handle host handle)
                             when attdef
                               collect (append (%put-group
                                                (remove 8 (%attrib-from-attdef attdef (%group insert 10) (%group insert 41)
                                                                               (%group insert 42) (%group insert 43)
                                                                               (%group insert 50) base)
                                                        :key #'car)
                                                1 (cdr text))
                                               ;; AutoCAD: as transparent as the block
                                               (and (not (%bricscad-p)) (list (cons 440 #x1000000)))))
                       (list (list* (cons 0 "SEQEND") (and color (list color)))))))))

(defun %leader-block-corners (host data)
  "The corners of the box of the block of the MULTILEADER DATA."
  (let* ((insert (%leader-insert host data)) (box (with-block-boxes () (%block-box host (%group insert 2)))))
    (and (consp box)
         (let ((motion (%insert-motion host insert))) (mapcar (lambda (corner) (%move-point motion corner)) (%box-corners box))))))

(defun %moved-leader-block (data motion)
  "The MULTILEADER DATA, whose content is a block, moved by MOTION."
  (let* ((host (clautolisp.autolisp-runtime:current-evaluation-host)) (scale (motion-scale motion)) (index -1)
         (insert (%moved-insert (%leader-insert host data) motion))
         (normal (%3d (%group insert 210 '(0 0 1)))) (axes (%plane-axes normal))
         (place (%plane->world axes (%3d (%group insert 10)))) (angle (%num (%group insert 50 0.0d0)))
         (scales (loop for code in '(41 42 43) collect (%num (%group insert code 1.0d0))))
         (columns (list (%v* (first scales) (%v+ (%v* (cos angle) (first axes)) (%v* (sin angle) (second axes))))
                        (%v* (second scales) (%v- (%v* (cos angle) (second axes)) (%v* (sin angle) (first axes))))
                        (%v* (third scales) normal) place))
         (along (%3d (%part-group data :context 111 '(1 0 0))))          (mirrored (motion-mirrored motion))
         (new (%map-parts
               (lambda (section code value)
                 (case section
                   (:context
                    (case code
                      (14 normal) (15 place) (16 scales) (46 angle) (110 (%move-point motion (%3d value)))
                      ;; a mirror leaves the axes
                      ((111 112) (and (not mirrored) (%tidy (%vunit (%move-vector motion (%3d value))))))
                      ((41 140 145) (* scale (%num value)))
                      (47 (multiple-value-bind (row column) (floor (incf index) 4)
                            (and (< row 3) (%num (nth row (nth column columns))))))))
                   (:leader
                    (case code
                      (10 (%move-point motion (%3d value)))
                      (11 (%tidy (%vunit (%move-vector motion (%3d value)))))
                      (40 (* scale (%num value)))))
                   (:line (and (eql code 10) (%move-point motion (%3d value))))))
               data))
         (turned (and mirrored
                      (minusp (%dot-product (%3d (%part-group data :leader 11 along)) (%3d (%part-group new :leader 11 along)))))))
    (when turned (setf new (%put-leader-part new :entity 294 1)))
    (when (or turned (and mirrored (%bricscad-p)))
      (setf new (%own-value (%put-leader-part new :context 176 2) (getf *own-values* :justified))))
    (unless (= 1 scale) (setf new (%own-value new (getf *own-values* :scale))))
    (when (and (%bricscad-p) (/= 1 scale) (< (or (%current-dialect-version) 26) 26))
      (setf new (%put-leader-part new :entity 41 (* scale (%num (%part-group new :entity 41 0.0d0))))))
    (%put-leader-part new :context 10
                      (if turned
                          (%v- place (%v* (%num (%part-group new :context 145 0.0d0)) along))
                          (%leader-landing-end new)))))

;;; --- AutoCAD's own blocks -------------------------------------------------------------------------------------------

(defparameter *callout-blocks*
  '(("_DetailCallout" ((0 . "CIRCLE") (10 0.0d0 0.0d0 0.0d0) (40 . 8.0d0)) ((0 . "LINE") (10 8.0d0 0.0d0 0.0d0) (11 -8.0d0 0.0d0 0.0d0))
     (:attribute 1.0d0 "VIEWNUMBER" "Enter view number") (:attribute -6.0d0 "SHEETNUMBER" "Enter sheet number"))
    ("_TagSlot" ((0 . "ARC") (10 -4.0d0 0.0d0 0.0d0) (40 . 4.0d0) (50 . 1.5707963267948966d0) (51 . 4.71238898038469d0))
     ((0 . "ARC") (10 4.0d0 0.0d0 0.0d0) (40 . 4.0d0) (50 . 4.71238898038469d0) (51 . 1.5707963267948966d0))
     ((0 . "LINE") (10 -4.0d0 4.0d0 0.0d0) (11 4.0d0 4.0d0 0.0d0)) ((0 . "LINE") (10 -4.0d0 -4.0d0 0.0d0) (11 4.0d0 -4.0d0 0.0d0))
     (:attribute -1.5d0 "TAGNUMBER" "Enter tag number"))
    ("_TagCircle" ((0 . "CIRCLE") (10 0.0d0 0.0d0 0.0d0) (40 . 4.0d0)) (:attribute -1.5d0 "TAGNUMBER" "Enter tag number"))
    ("_TagBox" (:polygon (-4.0d0 4.0d0) (4.0d0 4.0d0) (4.0d0 -4.0d0) (-4.0d0 -4.0d0)) (:attribute -1.5d0 "TAGNUMBER" "Enter tag number"))
    ("_TagHexagon" (:polygon (-4.618802153517007d0 0.0d0) (-2.309401076758503d0 4.0d0) (2.309401076758503d0 4.0d0)
                    (4.618802153517007d0 0.0d0) (2.309401076758503d0 -4.0d0) (-2.309401076758503d0 -4.0d0))
     (:attribute -1.5d0 "TAGNUMBER" "Enter tag number"))
    ("_TagTriangle" (:polygon (-6.928203230275509d0 -4.0d0) (0.0d0 8.0d0) (6.928203230275509d0 -4.0d0))
     (:attribute -1.5d0 "TAGNUMBER" "Enter tag number")))
  "What the ContentBlockType 0 to 5 are made of (probe-multileader-5.lsp); the tags are in the language of AutoCAD, here in
English.")

(defun %callout-entity (part)
  "The groups of PART, a row of *CALLOUT-BLOCKS*."
  (let ((head (list (cons 8 "0") (cons 62 0))) (look (list (cons 6 "ByBlock") (cons 370 -2))))
    (case (first part)
      (:attribute
       (destructuring-bind (y tag prompt) (rest part)
         (%normalise-text-alignment
          (append (list (cons 0 "ATTDEF")) head
                  (list (cons 10 (list 0.0d0 y 0.0d0)) (cons 40 3.0d0) (cons 1 tag) (cons 7 "Standard") (cons 72 1)
                        (cons 11 (list 0.0d0 y 0.0d0)) (cons 3 prompt) (cons 2 tag) (cons 70 0))))))
      (:polygon
       (append (list (cons 0 "LWPOLYLINE") (cons 100 "AcDbEntity")) head (list (first look) (cons 100 "AcDbPolyline"))
               (list (cons 90 (length (rest part))) (cons 70 1) (cons 43 0.0d0))
               (loop for point in (rest part) collect (cons 10 (copy-list point)))))
      (t (append (list (first part)) head look (copy-tree (rest part)))))))

(defun %callout-block (host type)
  "The name of the block of the ContentBlockType TYPE, which is made when the drawing has none."
  (destructuring-bind (name . parts) (nth type *callout-blocks*)
    (unless (cador-find-table-record host :block-record name)
      (%new-dimension-block host name)
      (dolist (part parts) (%host-add-entity host (%callout-entity part) 'command name)))
    name))

(define-entity-property "ContentBlockType" (:multileader)
  ;; 6 is for a block of one's own, and for none
  :get (or (and (not (%bricscad-p))
                (position (or (%record-name-of-handle host :block-record (%part-group data :entity 344)) "") *callout-blocks*
                          :key #'first :test #'string-equal))
           6)
  :put (let ((type (%integer-value value name 0 5)))
         (if (%bricscad-p)
             (%automation-error "Automation Error 8020007a; [IAcadMLeader] Error accessing [CONTENTBLOCKTYPE] property. ErrIndex=0;~%No Database")
             (%with-leader-block host data (%callout-block host type)))))

(define-entity-property "ContentType" (:multileader)
  :get (%part-group data :entity 172 2)
  :put (let ((type (%integer-value value name 0 2)))
         (cond ((eql type (%part-group data :entity 172 2)) data)
               ((%bricscad-p) (%put-leader-content (%put-leader-part data :entity 172 type) (list (cons 290 0) (cons 296 0))))
               ;; AutoCAD goes on showing what is there
               (t (%put-leader-part data :entity 172 type)))))

(define-entity-property "ContentBlockName" (:multileader)
  :get (%al-string (or (%record-name-of-handle host :block-record (%part-group data :entity 344)) ""))
  :put (or (%with-leader-block host data (%string-value value name)) (%refuse-value name value)))

(define-entity-property "BlockScale" (:multileader)
  :get (%num (first (%part-group data :entity 10 '(1.0d0))))
  :put (let* ((new (%real-value value name :above 0)) (old (%num (first (%part-group data :entity 10 '(1.0d0)))))
              (data (%own-value (%put-leader-part data :entity 10 (list new new new)) #x200000)))
         (if (eq :block (%leader-content data))
             (%with-laid-out-block host (%put-block-scales data (/ new old)) :base (not (%bricscad-p)) :matrix t)
             data)))

(define-entity-property "BlockConnectionType" (:multileader)
  ;; BricsCAD leaves the group of the entity as it was
  :get (%part-group data (if (%bricscad-p) :context :entity) (if (%bricscad-p) 177 176) 0)
  :put (let* ((type (%integer-value value name 0 1)) (bricscad (%bricscad-p))
              (new (%own-value (%put-leader-part data :context 177 type) #x800000)))
         (unless bricscad (setf new (%put-leader-part new :entity 176 type)))
         (cond ((or (not (eq :block (%leader-content data))) (eql type (%part-group data :context 177 0))) new)
               ((and bricscad (eql type 1))
                ;; the block goes over by its side, then the landing goes to it
                (destructuring-bind (left right low high) (%block-sides host (%leader-block-name host data))
                  (multiple-value-bind (along up) (%leader-block-axes data)
                    (let* ((scale (%leader-block-scale data))
                           (side (if (%rightward-p (%3d (%part-group data :leader 11 '(1 0 0))) along) left right)))
                      (%put-block-matrix
                       host
                       (%with-landing-at-block
                        host
                        (%put-leader-part new :context 15
                                          (%v+ (%3d (%part-group data :context 15))
                                               (%v+ (%v* (* scale side) along) (%v* (* scale (/ (+ low high) 2)) up))))))))))
               (t (%with-laid-out-block host new :base (not bricscad))))))

(defun %leader-attribute-pair (host entity id method)
  "The group of the text of the attribute that the ATTDEF of the object id ID makes in the MULTILEADER ENTITY."
  (declare (ignore host))
  (clautolisp.autolisp-runtime:report-vendor-divergence
   "host-answer" method "the object id of an ATTDEF" "an error on AutoCAD 2022: the key is not found" "the text of the attribute")
  (or (cdr (assoc (format nil "~X" (%com-integer-argument id method)) (%leader-attributes (entity-handle-data entity))
                  :test #'equal))
      (%automation-error "~A: no attribute has the object id ~A." method id)))

(defun %leader-attribute-value (host entity id)
  (%al-string (cdr (%leader-attribute-pair host entity id "GetBlockAttributeValue"))))

(defun %set-leader-attribute-value (host entity id text)
  (let ((pair (%leader-attribute-pair host entity id "SetBlockAttributeValue")))
    (%change-entity entity (substitute (cons 302 (%require-com-string-argument (list text) "SetBlockAttributeValue"))
                                       pair (entity-handle-data entity) :test #'eq :count 1))))

;;; --- Attached at the top or the bottom ------------------------------------------------------------------------------

(defun %vertical-leader-p (data) (eql 1 (%part-group data :entity 271 0)))

(defun %with-landing-over-text (data)
  "The MULTILEADER DATA, attached at the top or the bottom, with its landing in the middle of that side of its text, the gap
away: at the top for a line that comes from above, whose text then hangs at its right side."
  (multiple-value-bind (width tall) (%text-measures data)
    (let* ((along (%3d (%part-group data :context 13 '(1 0 0)))) (up (%up-from (%part-group data :context 11 '(0 0 1)) along))
           (gap (%num (%part-group data :context 145 0.0d0))) (column (mod (1- (%part-group data :context 171 1)) 3))
           (left (%v- (%3d (%part-group data :context 12 '(0 0 0))) (%v* (* width (/ column 2)) along)))
           (middle (%v+ left (%v* (/ width 2) along))) (below (%v- middle (%v* (+ tall gap) up)))
           (tip (%3d (%part-group data :line 10 '(0 0 0))))
           (above-p (plusp (%dot-product (%v- tip (%v- middle (%v* (/ tall 2) up))) up))))
      (when above-p
        (setf data (%put-leader-parts data (list :context 176 2) (list :context 171 (+ 3 (* 3 (floor (1- (%part-group data :context 171 1)) 3))))
                                      (list :context 12 (%v+ left (%v* width along))) (list :leader 11 (%v* -1 along))))
        (unless (%bricscad-p) (setf data (%put-leader-part data :leader 90 1))))
      (when (and (%bricscad-p) (not above-p)) (setf data (%put-leader-part data :leader 11 along)))
      (%put-leader-parts data (list :leader 10 (if above-p (%v+ middle (%v* gap up)) (copy-list below))) (list :context 10 below)))))

(define-entity-property "TextAttachmentDirection" (:multileader)
  :get (%part-group data :entity 271 0)
  :put (let* ((type (%integer-value value name 0 1)) (new (%put-leader-parts data (list :leader 271 type) (list :entity 271 type)))
              (direction (%3d (%part-group data :leader 11 '(1 0 0)))))
         (cond ((or (eql type (%part-group data :entity 271 0)) (not (eq :text (%leader-content data)))) new)
               ((eql type 1) (%with-landing-over-text new))
               (t (let* ((near (nth-value 1 (%leader-text-near new direction)))
                         (new (%put-leader-part new :leader 10 (%v- near (%v* (%landing-length new) direction)))))
                    (if (%bricscad-p)
                        new
                        (%put-leader-part new :context 10
                                          (%v- near (%v* 0.0d0 direction)))))))))

(defun %put-vertical-attachment (data code bits value name)
  "The group CODE: 9 in the middle, 10 with a line over or under the text. AutoCAD refuses other values than 0 and 1."
  (let ((type (if (%bricscad-p) (if (eql 0 (%integer-value value name)) 0 1) (%integer-value value name 0 1))))
    (%own-value (%put-leader-parts data (list :context code (+ 9 type)) (list :entity code (+ 9 type))) bits)))

(define-entity-property "TextTopAttachmentType" (:multileader)
  :get (max 0 (- (%part-group data :entity 273 9) 9))
  :put (%put-vertical-attachment data 273 #x10000000 value name))
(define-entity-property "TextBottomAttachmentType" (:multileader)
  :get (max 0 (- (%part-group data :entity 272 9) 9))
  :put (%put-vertical-attachment data 272 #x20000000 value name))

;;; --- The colour of the lines ----------------------------------------------------------------------------------------

(defun %raw-color (index rgb)
  "The number of 32 bits, with a sign, for the colour INDEX or the true colour RGB."
  (let ((number (cond (rgb (logior #xC2000000 rgb)) ((eql index 256) #xC0000000) ((eql index 0) #xC1000000)
                      (t (logior #xC3000000 index)))))
    (- number (ash 1 32))))

(defun %color-of-raw (number)
  "(values INDEX RGB) of the NUMBER of %RAW-COLOR."
  (let ((value (ldb (byte 24 0) number)))
    (case (ldb (byte 8 24) number)
      (#xC0 256) (#xC1 0) (#xC2 (values 7 value)) (t (ldb (byte 8 0) value)))))

(define-entity-property "LeaderLineColor" (:multileader)
  :get (multiple-value-bind (index rgb) (%color-of-raw (%part-group data :entity 91 -1056964608))
         (com-object->vla (%color-of host index rgb)))
  :put (let ((color (%color-properties host value name)))
         (%own-value (%put-leader-part data :entity 91 (%raw-color (gethash "ColorIndex" color) (%color-rgb color))) #x2)))

(defun %in-line-color (parts data)
  "The lists of groups PARTS, the lines of the MULTILEADER DATA in their colour."
  (multiple-value-bind (index rgb) (%color-of-raw (%part-group data :entity 91 -1056964608))
    (if (and (eql index 0) (not rgb))
        parts
        (loop for part in parts
              for own = (member '(6 . "ByBlock") part :test #'equal)
              for color = (append (and (/= index 256) (list (cons 62 index))) (and rgb (list (cons 420 rgb))))
              collect (cond ((null own) part)
                            ((%bricscad-p) (append (ldiff part (rest own)) color (rest own)))
                            (t (append (ldiff part own) color own)))))))
