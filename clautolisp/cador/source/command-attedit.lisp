;;;; command-attedit.lisp -- -ATTEDIT, which only AutoCAD has.
;;;;
;;;; Measured on AutoCAD 2022, 2026-12-25: probes/sunset/probe-attedit.lsp.

(in-package #:clautolisp.cador)

(defun %attribute-corners (attribute)
  "(values LOW HIGH) of the box of ATTRIBUTE in the plane of the axes, or NIL for one without ink."
  (let ((corners (%text-corners attribute)))
    (when corners
      (values (reduce (lambda (a b) (mapcar #'min a b)) corners) (reduce (lambda (a b) (mapcar #'max a b)) corners)))))

(defun %attributes-in-window (attributes from to crossing)
  "Those of ATTRIBUTES whose box is within the corners FROM and TO; with CROSSING, or only meets them."
  (let ((low (mapcar #'min from to)) (high (mapcar #'max from to)))
    (remove-if-not (lambda (attribute)
                     (multiple-value-bind (its-low its-high) (%attribute-corners attribute)
                       (and its-low
                            (loop for i below 2 for a = (elt low i) for b = (elt high i) for c = (elt its-low i) for d = (elt its-high i)
                                  always (if crossing (and (<= a d) (<= c b)) (<= a c d b))))))
                   attributes)))

(defun %take-attributes (host attributes tokens)
  "(values SELECTED REST): the one step of the selection of ATTRIBUTES at the start of TOKENS: a window, a point on one, or
what selects their inserts."
  (let* ((window (%command-option-p (first tokens) "w" "window")) (crossing (%command-option-p (first tokens) "c" "crossing"))
         (from (and (or window crossing) (%command-token-point (second tokens)))) (to (and from (%command-token-point (third tokens))))
         (point (%command-token-point (first tokens))))
    (cond (to (values (%attributes-in-window attributes from to crossing) (cdddr tokens)))
          (point (values (let ((there (%attributes-in-window attributes point point t))) (and there (list (first there)))) (rest tokens)))
          (t (multiple-value-bind (inserts rest) (%command-selection host tokens :groups nil :single t)
               (values (loop for insert in inserts
                             append (loop for handle in (%entity-subentity-handles host insert)
                                          for part = (find handle attributes :key #'entity-handle-id :test #'equal) when part collect part))
                       rest))))))

(defun %attributes-of-space (host)
  "((ATTRIBUTE . NAME-OF-THE-BLOCK) …) of the inserts of the current space, those of the newest one last."
  (let ((found '()))
    (dolist (entity (%selectable-entities host) (nreverse found))
      (when (and (eq :insert (entity-handle-kind entity)) (%in-active-space-p host entity))
        (dolist (handle (%entity-subentity-handles host entity))
          (let ((part (cador-find-entity-by-handle host handle)))
            (when (and part (eq :attrib (entity-handle-kind part)))
              (push (cons part (%com-string (%entity-group-value entity 2))) found))))))))

(defun %string-replaced (string old new &key first-only)
  "(values STRING CHANGED): every OLD in STRING, or the first with FIRST-ONLY, replaced by NEW; NEW before it all when OLD is empty."
  (if (string= old "")
      (values (concatenate 'string new string) t)
      (let ((changed nil))
        (values (with-output-to-string (out)
                  (loop with start = 0 for at = (and (not (and first-only changed)) (search old string :start2 start))
                        do (write-string string out :start start :end at)
                           (unless at (return))
                           (write-string new out)
                           (setf changed t start (+ at (length old)))))
                changed))))

(defun %change-attribute (attribute &rest codes-and-values)
  "Give ATTRIBUTE the values of its groups, and put it where its justification has it then."
  (let ((data (entity-handle-data attribute)))
    (loop for (code value) on codes-and-values by #'cddr do (setf data (%put-group data code value)))
    (%change-entity attribute (%normalise-text-alignment data))))

(defun %attribute-value (attribute) (or (%com-string (%entity-group-value attribute 1)) ""))

(defun %attedit-attribute (host attribute tokens)
  "The options for ATTRIBUTE until Next; the rest of TOKENS."
  (with-answers (tokens)
    (flet ((options (&rest names) (lambda (token) (loop for (key . words) in names when (apply #'%command-option-p token words) return key)))
           (positive (token) (let ((n (%command-token-number token))) (and n (plusp n) n))))
      (loop
        (case (answer (options '(:value "v" "value") '(:position "p" "position") '(:height "h" "height") '(:angle "a" "angle")
                               '(:style "s" "style") '(:layer "l" "layer") '(:color "c" "color") '(:next "n" "next")))
          (:value (if (eq :change (answer (options '(:change "c" "change") '(:replace "r" "replace"))))
                      (let* ((old (or (answer #'%answer-text) "")) (new (or (answer #'%answer-text) "")))
                        (unless (%input-ended-early-p)
                          (%change-attribute attribute 1 (values (%string-replaced (%attribute-value attribute) old new :first-only t)))))
                      (let ((new (or (answer #'%answer-text) "")))
                        (unless (%input-ended-early-p) (%change-attribute attribute 1 new)))))
          (:position (let ((point (answer #'%command-token-point)))
                       (when point
                         (%change-attribute attribute (if (%justified-text-p attribute) 11 10) point))))
          (:height (let ((height (answer #'positive))) (when height (%change-attribute attribute 40 height))))
          (:angle (let ((angle (answer #'%angle-answer))) (when angle (%change-attribute attribute 50 angle))))
          (:style (let ((style (answer (lambda (token) (and (%text-token token) (cador-find-table-record host :style token))))))
                    (when style (%change-attribute attribute 7 (symbol-table-record-name style)))))
          (:layer (let ((layer (answer (lambda (token) (and (%text-token token) (cador-find-table-record host :layer token))))))
                    (when layer (%entity-set-group attribute 8 (symbol-table-record-name layer)))))
          (:color (let ((color (answer (lambda (token) (and (%color-token-value token) token)))))
                    (when color (%apply-property attribute :color color))))
          (t (return)))
        (when (%input-ended-early-p) (return)))))
  tokens)

(defun %justified-text-p (entity)
  (or (/= 0 (or (%entity-group-value entity 72) 0)) (/= 0 (or (%entity-group-value entity 74) 0))))

(defun %cmd-attedit (host tokens)
  "-ATTEDIT: one at a time or all; for all, whether only those in the view; the patterns of the names of the blocks, of the
tags and of the values; the attributes, unless all are taken; then the string to change and the new one, or the options for
each."
  (with-answers (tokens)
    (flet ((yes-or-no (default)
             (case (answer (lambda (token) (cond ((%command-option-p token "y" "yes") :yes) ((%command-option-p token "n" "no") :no))))
               (:yes t) (:no nil) (t default)))
           (pattern () (or (answer #'%answer-text) "*")))
      (let* ((singly (yes-or-no t)) (visible (or singly (yes-or-no t))) (block (pattern)) (tag (pattern)) (value (pattern))
             (attributes (loop for (attribute . name) in (%attributes-of-space host)
                               when (and (simple-wildcard-match-p (string-upcase name) (string-upcase block))
                                         (simple-wildcard-match-p (string-upcase (%com-string (%entity-group-value attribute 2))) (string-upcase tag))
                                         ;; a backslash is the empty value
                                         (if (string= value "\\")
                                             (string= "" (%attribute-value attribute))
                                             (simple-wildcard-match-p (%attribute-value attribute) value)))
                                 collect attribute)))
        (when (and visible (not (%input-ended-early-p)))
          (multiple-value-setq (attributes tokens) (%take-attributes host attributes tokens)))
        (cond ((or (%input-ended-early-p) (null attributes)))
              (singly (dolist (attribute attributes)
                        (setf tokens (%attedit-attribute host attribute tokens))))
              (t (let* ((old (or (answer #'%answer-text) "")) (new (or (answer #'%answer-text) "")))
                   (unless (%input-ended-early-p)
                     (dolist (attribute attributes)
                       (multiple-value-bind (string changed) (%string-replaced (%attribute-value attribute) old new)
                         (when changed (%change-attribute attribute 1 string)))))))))))
  tokens)

(define-cador-command "-ATTEDIT" '%cmd-attedit)
