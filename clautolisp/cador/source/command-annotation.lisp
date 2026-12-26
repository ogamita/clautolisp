;;;; command-annotation.lisp -- ANNOUPDATE and ANNORESET.
;;;; Measured 2026-12-26 with texts in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-annoupdate.lsp. The other kinds of
;;;; objects follow the same rules here, which is not measured.

(in-package #:clautolisp.cador)

(defun %annotative-by-style-p (host data)
  "Whether the style of the entity of the groups DATA, or its block, is annotative."
  (let ((type (string-upcase (%data-type-string data))))
    (flet ((record-p (kind code) (%annotative-record-p host kind (%com-string (%group data code "Standard")))))
      (cond ((string= type "INSERT") (record-p :block-record 2))
            ((or (%dimension-type-p type) (member type '("LEADER" "TOLERANCE") :test #'string=)) (record-p :dimstyle 3))
            ((member type '("TEXT" "MTEXT" "ATTDEF") :test #'string=) (record-p :style 7))))))

(defun %height-of-style (host data annotative)
  "The height that the style of the text of the groups DATA gives it, or NIL. AutoCAD takes that of an annotative style as the
height on paper, BricsCAD as the one in the drawing."
  (when (member (string-upcase (%data-type-string data)) '("TEXT" "MTEXT" "ATTDEF") :test #'string=)
    (let* ((record (cador-find-table-record host :style (%com-string (%group data 7 "Standard"))))
           (height (%num (or (and record (%group (symbol-table-record-data record) 40)) 0))))
      (when (plusp height)
        (if (and annotative (not (%command-bricscad-p)))
            (* height (%scale-units host (%current-annotation-scale host)))
            height)))))

(defun %update-annotation (host entity)
  (let* ((data (entity-handle-data entity)) (contexts (%annotation-contexts host data)) (annotative (%annotative-by-style-p host data))
         (height (%height-of-style host data annotative)) (ename (handle->ename host (entity-handle-id entity))))
    (when (and contexts (not annotative) (member (string-upcase (%data-type-string data)) '("TEXT" "MTEXT" "ATTDEF") :test #'string=))
      (clautolisp.autolisp-host:host-deannotate-object host ename :all))
    (when (and height (/= height (%num (%group (entity-handle-data entity) 40 0))))
      (%entity-set-group entity 40 height))
    (when (and annotative (null contexts))
      (clautolisp.autolisp-host:host-annotate-object host ename '()))
    (%note-entity-modified entity)))

(defun %cmd-annoupdate (host tokens)
  "ANNOUPDATE: objects take the height of their style, and are annotative as it is."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (dolist (entity entities)
      (when (%context-class (entity-handle-data entity)) (%update-annotation host entity)))
    rest))

(defun %reset-annotation (host entity)
  "At every scale ENTITY goes where it is at the one that shows."
  (let* ((data (entity-handle-data entity)) (contexts (%annotation-contexts host data))
         (shown (and contexts (%keep-shown-context host entity contexts (%current-annotation-scale host)))))
    (when (and shown (member (string-upcase (%data-type-string data)) '("TEXT" "MTEXT" "ATTDEF" "INSERT" "TOLERANCE") :test #'string=))
      (dolist (context contexts)
        (unless (eq context shown)
          (let ((units (%scale-units host (context-scale context))))
            (%put-context host context
                          (%enlarged-groups host data (/ units (%scale-units host (context-scale shown))) units)))))
      (%note-entity-modified entity))))

(defun %cmd-annoreset (host tokens)
  "ANNORESET: the places that objects have at the other scales are forgotten."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (dolist (entity entities)
      (when (%context-class (entity-handle-data entity)) (%reset-annotation host entity)))
    rest))

(define-cador-command "ANNOUPDATE" '%cmd-annoupdate)
(define-cador-command "ANNORESET" '%cmd-annoreset)
