;;;; command-hyperlink.lisp -- -HYPERLINK: links of objects, and areas that are links.
;;;; Measured 2026-12-26 in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-hyperlinks-and-shades.lsp and
;;;; probe-hyperlink-command.lsp. The links are the extended data PE_URL (entity-properties.lisp).

(in-package #:clautolisp.cador)

(defun %links-of (entity)
  (%read-hyperlinks (%application-xdata (entity-handle-data entity) "PE_URL")))

(defun %link-pairs (url description place)
  "The groups of PE_URL as the command writes them. AutoCAD leaves out what is empty at the end."
  (if (%command-bricscad-p)
      (%hyperlink-pairs (list (list url description place)))
      `((1000 . ,url) (1002 . "{")
        ,@(unless (and (string= "" description) (string= "" place)) (list (cons 1000 description)))
        ,@(unless (string= "" place) (list (cons 1000 place)))
        (1002 . "{") (1071 . 0) (1002 . "}") (1002 . "}"))))

(defun %put-link (host entity pairs)
  (setf (entity-handle-data entity) (%put-xdata host (entity-handle-data entity) "PE_URL" pairs))
  (%note-entity-modified entity))

(defun %area-link (host from to)
  "The area between the corners FROM and TO: a closed 3D polyline on the red layer URLLAYER."
  (unless (cador-find-table-record host :layer "URLLAYER")
    (%ensure-layer host "URLLAYER")
    (let ((record (cador-find-table-record host :layer "URLLAYER")))
      (setf (symbol-table-record-data record) (%put-group (symbol-table-record-data record) 62 1))))
  (let ((layer (cons 8 "URLLAYER")) (z (third from)))
    (prog1 (%command-entity host (list (cons 0 "POLYLINE") layer (cons 66 1) (cons 10 (list 0.0d0 0.0d0 0.0d0)) (cons 70 9)))
      (loop for (x y) in (list from (list (first from) (second to)) to (list (first to) (second from)))
            do (%command-entity host (list (cons 0 "VERTEX") layer (cons 10 (list x y z)) (cons 70 32))))
      (%command-entity host (list (cons 0 "SEQEND") layer)))))

(defun %remove-links (host tokens)
  "Remove: a selection; AutoCAD then asks for the number of the link that goes, or * for all."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let* ((linked (remove-if-not #'%links-of entities))
           (links (remove-duplicates (mapcan (lambda (one) (copy-list (%links-of one))) linked) :test #'equal :from-end t)))
      (flet ((drop (gone)
               (dolist (entity linked)
                 (let ((left (set-difference (%links-of entity) gone :test #'equal)))
                   (cond ((= (length left) (length (%links-of entity))))
                         ;; an area is nothing without its link
                         ((and (null left) (eq :polyline (entity-handle-kind entity))
                               (string-equal "URLLAYER" (%group (entity-handle-data entity) 8 "0")))
                          (%erase-entity-and-run host entity))
                         (t (%put-link host entity (and left (%hyperlink-pairs left)))))))))
        (cond ((null linked))
              ((%command-bricscad-p) (drop links))
              (t (loop for (url) in links for n from 1 do (%say "~D. ~A" n url))
                 (with-answers (tokens)
                   (let ((which (answer (lambda (token)
                                          (if (equal token "*")
                                              :all
                                              (let ((n (%whole-answer token))) (and n (<= 1 n (length links)) n)))))))
                     (cond ((%input-ended-early-p))
                           ((eq :all which) (drop links))
                           (which (drop (list (nth (1- which) links)))))))))))
    tokens))

(defun %cmd-hyperlink (host tokens)
  "-HYPERLINK: Remove or Insert; for AutoCAD, Area or Object; the objects, or two corners; the address, the place in it, and a
description. BricsCAD asks before it replaces a link."
  (with-answers (tokens)
    (let ((way (answer (lambda (token) (cond ((%command-option-p token "r" "remove") :remove)
                                             ((%command-option-p token "i" "insert") :insert)))))
          (bricscad (%command-bricscad-p)) (area nil) (entities '()) (replace nil))
      (when (%input-ended-early-p) (return-from %cmd-hyperlink tokens))
      (when (eq :remove way) (return-from %cmd-hyperlink (%remove-links host tokens)))
      (unless bricscad
        (setf area (eq :area (answer (lambda (token) (cond ((%command-option-p token "a" "area") :area)
                                                           ((%command-option-p token "o" "object") :object))))))
        (when (%input-ended-early-p) (return-from %cmd-hyperlink tokens)))
      (when (and bricscad (or (%command-option-p (first tokens) "a" "area") (%command-option-p (first tokens) "o" "object")))
        (%report-edit-option "Area or Object to -HYPERLINK" "asks for it" "does not have them"))
      (if area
          (let* ((from (answer #'%command-token-point)) (to (and from (answer #'%command-token-point))))
            (unless to (return-from %cmd-hyperlink tokens))
            (setf area (list (%3d from) (%3d to))))
          (multiple-value-setq (entities tokens) (%command-selection host tokens)))
      (when (and (null area) (null entities)) (return-from %cmd-hyperlink tokens))
      (when (setf replace (some #'%links-of entities))
        (%report-edit-option "-HYPERLINK of an object that has a link" "it is replaced" "Overwrite is asked first"))
      (when (and bricscad replace)
        (when (eq :no (answer (lambda (token) (cond ((%command-option-p token "y" "yes") :yes)
                                                    ((%command-option-p token "n" "no") :no)))))
          (return-from %cmd-hyperlink tokens)))
      (let* ((url (or (answer #'%plain-string-token) ""))
             (place (if (%input-ended-early-p) "" (or (answer #'%plain-string-token) "")))
             (description (if (%input-ended-early-p) "" (or (answer #'%plain-string-token) ""))))
        (unless (or (%input-ended-early-p) (and (string= "" url) (not (and bricscad replace))))
          (when area (setf entities (list (%area-link host (first area) (second area)))))
          (dolist (entity entities)
            (%put-link host entity (%link-pairs url (if (string= "" url) "" description) (if (string= "" url) "" place))))))))
  tokens)

(define-cador-command "-HYPERLINK" '%cmd-hyperlink)
