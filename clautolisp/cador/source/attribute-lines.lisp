;;;; -*- mode:lisp; coding:utf-8 -*-
;;;;
;;;; Attributes of several lines: an ATTDEF or an ATTRIB with the groups of an MTEXT after (101 . "Embedded Object")
;;;; (probes/sunset/probe-entity-members.lsp and -2).

(in-package #:clautolisp.cador)

(defun %attribute-sections (data)
  "(values HEAD LINES) of the ATTDEF or ATTRIB DATA: LINES, the groups of its MTEXT, are NIL when it has one line."
  (multiple-value-bind (own lines) (clautolisp.drawing:attribute-parts data)
    (values own (rest (member 101 lines :key #'car)))))

(defun %attribute-with-lines (head lines)
  "The groups of an attribute from those of its HEAD and of its LINES."
  (clautolisp.drawing:joined-attribute head (cons (cons 101 "Embedded Object") lines)))

(defun %entmade-attribute (data)
  "The groups DATA of an attribute for ENTMAKE: AutoCAD does not take the lines, and puts the tag of a definition in capitals
(probe-attribute-tags.lsp)."
  (let ((tag (and (string-equal "ATTDEF" (%group data 0 "")) (%group (clautolisp.drawing:attribute-parts data) 2 nil))))
    (when (and (stringp tag) (string/= tag (string-upcase tag)))
      (funcall '%report-entity-group "ATTDEF" "a tag with small letters" "the tag is put in capitals" "it stays as it is")
      (when (eq :autocad (%current-product)) (setf data (%put-group data 2 (string-upcase tag))))))
  (multiple-value-bind (own lines) (clautolisp.drawing:attribute-parts data)
    (cond ((null lines) data)
          (t (funcall '%report-entity-group (%group data 0) "the groups of several lines" "it has one line" "it has the lines")
             (if (eq :autocad (%current-product)) own data)))))

(defun %lines-of-attribute (entity &optional value-p)
  "The MTEXT that the attribute ENTITY shows, an entity that is not in the drawing, or NIL. A definition shows its tag, or
with VALUE-P its value."
  (let* ((data (entity-handle-data entity)) (lines (nth-value 1 (%attribute-sections data))))
    (when lines
      (when (and (not value-p) (eq :attdef (entity-handle-kind entity)) (not (%constant-attdef-p entity)))
        (setf lines (%put-group lines 1 (%group data 2 ""))))
      (make-entity-handle :id "0" :kind :mtext
                          :data (append (list (cons 0 "MTEXT") (cons 8 (%group data 8 "0"))) (copy-tree lines))))))

(defun %corners-of-lines (entity)
  "The corners of the attribute ENTITY of several lines in its plane."
  (let ((axes (%plane-axes (%3d (or (%entity-group-value entity 210) '(0 0 1))))))
    (mapcar (lambda (corner) (%world->plane axes corner))
            (%mtext-corners (%lines-of-attribute entity) :as-ink t))))

(defun %moved-attribute (data motion mirror-text)
  (multiple-value-bind (head lines) (%attribute-sections data)
    (let ((head (%moved-text head motion mirror-text)))
      (if lines
          (let ((lines (%moved-mtext lines motion mirror-text)))
            ;; both parts begin at the same place
            (%attribute-with-lines
             (%put-group head 11 (%world->plane (%plane-axes (%3d (%group lines 210 '(0 0 1)))) (%3d (%group lines 10))))
             lines))
          head))))

(defun %attribute-text (data)
  "What the attribute DATA says: its lines, or its text."
  (multiple-value-bind (head lines) (%attribute-sections data) (or (%com-string (%group (or lines head) 1)) "")))

(defun %with-attribute-text (data text &optional lines-only)
  "The attribute DATA with TEXT as its value. When it has lines AutoCAD changes only them, BricsCAD does it with LINES-ONLY."
  (multiple-value-bind (head lines) (%attribute-sections data)
    (if lines
        (%attribute-with-lines (if (or lines-only (not (%bricscad-p))) head (%put-group head 1 text))
                               (%measured-mtext (%put-group lines 1 text)))
        (%put-group head 1 text))))

(defun %split-attribute (data)
  "The attribute DATA of one line, with the groups of several."
  (let* ((definition (equalp "ATTDEF" (%group data 0))) (height (%num (%group data 40 2.5d0)))
         (angle (%num (%group data 50 0.0d0))) (along (list (cos angle) (sin angle) 0.0d0))
         (up (list (- (sin angle)) (cos angle) 0.0d0)) (across (%group data 72 0)) (level (%group data 74 0))
         (justified (or (/= 0 across) (/= 0 level))) (first-point (%3d (%group data 10 '(0 0 0))))
         ;; BricsCAD takes the tag of a definition, and begins at the left whatever the alignment
         (text (or (%com-string (%group data (if (and definition (%bricscad-p)) 2 1))) ""))
         (column (if (%bricscad-p) 0 (case across ((1 4) 1) (2 2) (t 0))))
         (normal (%3d (%group data 210 '(0 0 1)))) (axes (%plane-axes normal))
         (lines (%measured-mtext
                 (list (cons 10 nil) (cons 40 height) (cons 41 0.0d0) (cons 46 0.0d0) (cons 71 (1+ column))
                       (cons 72 (if (%bricscad-p) 1 5)) (cons 1 text) (cons 7 (%group data 7 "Standard")) (cons 210 normal)
                       (cons 11 (%tidy (%plane->world axes along))) (cons 42 0.0d0) (cons 43 0.0d0) (cons 50 angle)
                       (cons 73 1) (cons 44 1.0d0))))
         (tall (%group lines 43))
         (place (if (and justified (not (%bricscad-p)))
                    (%v+ (%3d (%group data 11 first-point))
                         (%v* (cond ((or (= across 4) (= level 2)) (/ tall 2)) ((= level 3) 0) ((= level 1) tall) (t height)) up))
                    (%v+ first-point (%v* height up))))
         (start (%v+ place (%v+ (%v* (- height) up) (%v* (%dot-product (%v- first-point place) along) along)))))
    (%attribute-with-lines
     (%put-groups data 10 start 11 place 72 column 74 3)
     (append (%put-group lines 10 (%plane->world axes place)) (when (%bricscad-p) (list (cons 75 0)))))))

(defun %joined-attribute (data)
  "The attribute DATA of several lines, with one again: it keeps the text and its place."
  (multiple-value-bind (head lines) (%attribute-sections data) (%put-group head 1 (%group lines 1 ""))))

(defun %with-lines-of-definition (data attdef text ip xs ys zs rot base)
  "DATA, the groups that %ATTRIB-FROM-ATTDEF made from ATTDEF at this placement, with TEXT, or that of the definition, as
their value, and the lines of the definition."
  (let ((lines (nth-value 1 (%attribute-sections (entity-handle-data attdef)))))
    (if (null lines)
        (if text (%put-group data 1 text) data)
        (let* ((text (or text (%group lines 1 "")))
               ;; BricsCAD: the attribute has the lines without their formats, in both its texts
               (text (if (%bricscad-p) (clautolisp.drawing:plain-mtext text :newline "\\P" :space "\\~") text)) (direction (%3d (%group lines 11 '(1 0 0)))) (c (cos rot)) (s (sin rot))
               (place (%3d (%group lines 10))))
          (%attribute-with-lines
           (%put-group data 1 (if (%bricscad-p) text (clautolisp.drawing:plain-mtext text)))
           (%measured-mtext
            (%put-groups (copy-tree lines)
                         10 (%transform-block-point (if base (mapcar #'- place base) place) ip xs ys zs rot)
                         40 (* (%num ys) (%num (%group lines 40 2.5d0))) 41 (* (%num xs) (%num (%group lines 41 0.0d0)))
                         1 text 50 (+ rot (%num (%group lines 50 0.0d0)))
                         11 (%tidy (list (- (* c (first direction)) (* s (second direction)))
                                         (+ (* s (first direction)) (* c (second direction))) (third direction))))))))))

(defun %attribute-of-definition (attdef text insert base)
  "The groups of the attribute that ATTDEF makes, with TEXT, in the reference whose groups are INSERT."
  (let ((placement (append (loop for code in '(10 41 42 43 50) collect (%group insert code)) (list base))))
    (apply #'%with-lines-of-definition (apply #'%attrib-from-attdef attdef placement) attdef text placement)))

;;; --- The properties --------------------------------------------------------------------------------------------------

(defmacro define-lines-property (name &key get (default nil) put)
  "A property of the MTEXT, whose groups are LINES; one line has the DEFAULT, and does not change."
  `(define-entity-property ,name (:attdef :attrib)
     :get (let ((lines (nth-value 1 (%attribute-sections data)))) (if lines ,get ,default))
     :put (multiple-value-bind (head lines) (%attribute-sections data)
            (when lines (%attribute-with-lines head (%measured-mtext ,put))))))

(define-entity-property "MTextAttribute" (:attdef :attrib)
  :get (and (nth-value 1 (%attribute-sections data)) t)
  :put (let ((now (nth-value 1 (%attribute-sections data))))
         (cond ((and value (not now)) (%split-attribute data))
               ((and now (not value)) (%joined-attribute data)))))

(define-entity-property "TextString" (:attdef :attrib)
  :get (%al-string (%attribute-text data))
  :put (%with-attribute-text data (%string-value value name)))

(define-entity-property "MTextAttributeContent" (:attdef :attrib)
  :get (%al-string (if (or (%bricscad-p) (nth-value 1 (%attribute-sections data))) (%attribute-text data) ""))
  ;; AutoCAD does not take it in an attribute of a reference, whose TextString is the way
  :put (when (and (nth-value 1 (%attribute-sections data)) (or (%bricscad-p) (eq :attdef (entity-handle-kind entity))))
         (%with-attribute-text data (%string-value value name) t)))

(define-lines-property "MTextBoundaryWidth"
  :get (%num (%group lines 41 0.0d0)) :default 0.0d0
  :put (let ((width (%real-value value name)))
         (when (and (minusp width) (not (%bricscad-p))) (%refuse-value name value))
         (%put-group lines 41 (max 0.0d0 width))))

(define-lines-property "MTextDrawingDirection"
  :get (%group lines 72 5) :default (if (%bricscad-p) 1 5)
  :put (let ((direction (%integer-value value name)))
         (if (member direction '(1 3 5)) (%put-group lines 72 direction) (%refuse-value name value))))
