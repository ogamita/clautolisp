(in-package #:clautolisp.cador)

;;;; ENTMAKE of hatches. AutoCAD reads their groups one after the other, as those of a DXF file:
;;;; a group that lacks or comes in another place, and nothing is made. BricsCAD finds the groups
;;;; before and after the boundaries by their codes, fills in those that lack, and counts the
;;;; boundaries itself. Measured 2026-12-24 in AutoCAD 2022, BricsCAD V25.2 and V27.1
;;;; (probes/sunset/probe-entmake-hatch.lsp, -2.lsp and -3.lsp).

(defvar *hatch-groups* '()
  "What %ENTMADE-HATCH has not read yet.")

(defvar *hatch-in-order-p* t
  "Whether each group must be there, in its place, as on AutoCAD.")

(defun %next-hatch-code () (car (first *hatch-groups*)))

(defun %take-hatch-group (code)
  "The next group, which must be CODE, as the products write it."
  (unless (eql code (%next-hatch-code)) (throw 'hatch-refused nil))
  (let ((value (cdr (pop *hatch-groups*))))
    (cons code (cond ((consp value) (list (%num (first value)) (%num (second value)) 0.0d0))
                     ((member code '(40 41 42 43 44 45 46 47 49 50 51 52 53 460 461 462 463))
                      (%num value))
                     (t value)))))

(defun %take-hatch-groups (&rest codes) (mapcar #'%take-hatch-group codes))

(defun %take-hatch-run (count &rest codes)
  "The groups CODES, COUNT times."
  (unless (typep count '(integer 0)) (throw 'hatch-refused nil))
  (loop repeat count append (apply #'%take-hatch-groups codes)))

(defun %skip-hatch-groups (code)
  (setf *hatch-groups* (member code *hatch-groups* :key #'car)))

;;; --- The boundaries -----------------------------------------------------------------------

(defun %take-hatch-polyline ()
  (let ((head (loop for code in '(72 73 93)
                    while (or *hatch-in-order-p* (eql code (%next-hatch-code)))
                    collect (%take-hatch-group code))))
    (if (< (length head) 3)
        ;; BricsCAD: a boundary without points
        (progn (%skip-hatch-groups 97)
               (list (cons 72 (%group head 72 0)) (cons 73 (%group head 73 1)) (cons 93 0)))
        (let ((points (apply #'%take-hatch-run (%group head 93)
                             (if (eql 0 (%group head 72)) '(10) '(10 42)))))
          ;; the bulges are written when there is one
          (unless (find-if (lambda (pair) (and (eql 42 (car pair)) (/= 0 (cdr pair)))) points)
            (setf head (%put-group head 72 0)
                  points (remove 42 points :key #'car)))
          (unless *hatch-in-order-p* (%skip-hatch-groups 97))
          (append head points)))))

(defun %take-hatch-spline ()
  (let* ((head (%take-hatch-groups 94 73 74 95 96))
         (body (append (%take-hatch-run (%group head 95) 40)
                       (apply #'%take-hatch-run (%group head 96)
                              (if (eql 0 (%group head 73)) '(10) '(10 42)))))
         (fit (%take-hatch-group 97)))
    (append head body (list fit)
            (unless (eql 0 (cdr fit))
              (append (%take-hatch-run (cdr fit) 11) (%take-hatch-groups 12 13))))))

(defun %take-hatch-edge ()
  (let ((type (%take-hatch-group 72)))
    (cons type (case (cdr type)
                 (1 (%take-hatch-groups 10 11))
                 (2 (%take-hatch-groups 10 40 50 51 73))
                 (3 (%take-hatch-groups 10 11 40 50 51 73))
                 (4 (%take-hatch-spline))
                 (t (throw 'hatch-refused nil))))))

(defun %take-hatch-edges ()
  (if (and (not *hatch-in-order-p*)
           (let ((boundary (ldiff *hatch-groups* (member 97 *hatch-groups* :key #'car))))
             (not (and (find 93 boundary :key #'car) (find 72 boundary :key #'car)))))
      ;; BricsCAD: a boundary without edges
      (progn (%skip-hatch-groups 97) (list (cons 93 0)))
      (let ((count (%take-hatch-group 93)))
        (cons count (loop repeat (cdr count) append (%take-hatch-edge))))))

(defun %take-hatch-boundary ()
  (let* ((kind (%take-hatch-group 92))
         (path (if (logtest 2 (cdr kind)) (%take-hatch-polyline) (%take-hatch-edges)))
         (sources (%take-hatch-group 97)))
    (append (list kind) path (list sources) (%take-hatch-run (cdr sources) 330))))

;;; --- The pattern ----------------------------------------------------------------------------

(defun %take-pattern-line ()
  (let ((head (%take-hatch-groups 53 43 44 45 46 79)))
    (append head (%take-hatch-run (%group head 79) 49))))

(defun %user-pattern-lines (angle spacing double)
  "The lines of a user pattern (76 0), which AutoCAD makes from its angle and spacing."
  (cddddr (%hatch-pattern-groups (if (eql 0 double) '((0 0 0 0 1)) '((0 0 0 0 1) (90 0 0 0 1)))
                                 spacing angle)))

(defun %hatch-pattern (host name given type)
  "The groups from 52 on of the pattern NAME, of which GIVEN are those of the data and TYPE the
kind (76): those of its definition, when it is known."
  (let ((angle (%num (%group given 52 0.0d0))) (scale (%num (%group given 41 1.0d0)))
        (double (%group given 77 0)) (known (%hatch-pattern-lines host name))
        (lines (member 53 given :key #'car)))
    (cond ((and (eql type 0) *hatch-in-order-p*)
           (setf lines (%user-pattern-lines angle scale double)))
          ((and (listp known) (or *hatch-in-order-p* (eql type 1)))
           (setf lines (cddddr (%hatch-pattern-groups known scale angle)))))
    (append (list (cons 52 angle) (cons 41 scale) (cons 77 double)
                  (cons 78 (count 53 lines :key #'car)))
            lines)))

;;; --- What follows the boundaries ----------------------------------------------------------------

(defparameter *no-gradient*
  '((450 . 0) (451 . 0) (460 . 0.0d0) (461 . 0.0d0) (452 . 0) (462 . 0.0d0) (453 . 0) (470 . ""))
  "What AutoCAD writes after a solid hatch.")

(defun %take-gradient ()
  "The groups of the gradient, or NIL."
  (when (eql 450 (%next-hatch-code))
    (let ((head (%take-hatch-groups 450 451 460 461 452 462 453)))
      (append head
              (loop repeat (%group head 453)
                    append (%take-hatch-groups 463)
                    append (loop while (member (%next-hatch-code) '(62 63 420 421))
                                 collect (pop *hatch-groups*)))
              (list (let ((name (%com-string (cdr (%take-hatch-group 470)))))
                      (cons 470 (if *hatch-in-order-p* (string-upcase name) name))))))))

(defun %take-hatch-seeds ()
  (let ((count (%take-hatch-group 98)))
    (cons count (%take-hatch-run (cdr count) 10))))

(defun %take-hatch-tail-in-order (solid derived)
  "As a list: the groups 75 and 76, those of the pattern, the pixel size, the seeds, the gradient."
  (list (%take-hatch-groups 75 76)
        (unless solid
          (let ((head (%take-hatch-groups 52 41 77 78)))
            (append head (loop repeat (%group head 78) append (%take-pattern-line)))))
        (when derived (%take-hatch-groups 47))
        (%take-hatch-seeds)
        (%take-gradient)))

(defun %take-hatch-tail-by-code (derived)
  "As %TAKE-HATCH-TAIL-IN-ORDER, from the groups in any order."
  (let ((groups *hatch-groups*))
    (flet ((given (code default) (cons code (%group groups code default))))
      (list (list (given 75 0) (given 76 0))
            (append (list (given 52 0.0d0) (given 41 1.0d0) (given 77 0))
                    (let ((lines (member 78 groups :key #'car)))
                      (setf *hatch-groups* (if lines (rest lines) (member 53 groups :key #'car)))
                      (loop for count from 0
                            while (if lines
                                      (< count (cdr (first lines)))
                                      (eql 53 (%next-hatch-code)))
                            append (or (catch 'hatch-refused (%take-pattern-line))
                                       ;; what follows a broken line is not read
                                       (progn (setf groups '()) (loop-finish))))))
            (when derived (list (cons 47 (%num (%group groups 47 0.0d0)))))
            (progn (setf *hatch-groups* (member 98 groups :key #'car))
                   (if *hatch-groups* (%take-hatch-seeds) (list (cons 98 0))))
            (progn (%skip-hatch-groups 450)
                   (let ((gradient (catch 'hatch-refused (%take-gradient))))
                     (unless (eql 0 (%group gradient 450)) gradient)))))))

;;; --- The hatch ----------------------------------------------------------------------------------

(defun %split-hatch-groups (data)
  "(values HEAD OWN XDATA), as %SPLIT-COMMON-GROUPS; the 330 after a 97 are of the boundaries."
  (multiple-value-bind (head own xdata)
      (let ((sources nil))
        (%split-common-groups
         (loop for pair in data
               when (eql 97 (car pair)) do (setf sources t)
               collect (if (and sources (eql 330 (car pair))) (cons :source (cdr pair)) pair))))
    (values head (loop for pair in own collect (if (eq :source (car pair)) (cons 330 (cdr pair)) pair))
            xdata)))

(defun %hatch-origin (value) (list 0.0d0 0.0d0 (%num (or (third value) 0.0d0))))

(defun %read-hatch-in-order (groups)
  "(values HEADER BOUNDARIES TAIL)."
  (let* ((*hatch-groups* groups)
         (header (flet ((take (code reader)
                          (let ((value (cdr (first *hatch-groups*))))
                            (%take-hatch-group code)
                            (cons code (funcall reader value)))))
                   (list* (take 10 #'%hatch-origin) (take 210 #'%3d)
                          (%take-hatch-groups 2 70 71 91))))
         (boundaries (loop repeat (%group header 91) collect (%take-hatch-boundary)))
         (tail (%take-hatch-tail-in-order
                (eql 1 (%group header 70))
                (some (lambda (loop) (logtest 4 (cdr (first loop)))) boundaries))))
    (when *hatch-groups* (throw 'hatch-refused nil))
    (values header boundaries tail)))

(defun %read-hatch-by-code (groups)
  (let* ((start (position 92 groups :key #'car))
         (*hatch-groups* (and start (nthcdr start groups)))
         (head (subseq groups 0 start))
         (solid (eql 1 (%group head 70)))
         (header (list (cons 10 (%hatch-origin (%group head 10)))
                       (cons 210 (%vunit (%3d (%group head 210 '(0.0d0 0.0d0 1.0d0)))))
                       (cons 2 (%group head 2 (if solid "SOLID" "")))
                       (cons 71 (%group head 71 1))))
         (boundaries (loop while (eql 92 (%next-hatch-code)) collect (%take-hatch-boundary))))
    (unless start
      (setf *hatch-groups* (member-if (lambda (code) (member code '(75 76 98))) groups :key #'car)))
    (values header boundaries
            (%take-hatch-tail-by-code
             (some (lambda (loop) (logtest 4 (cdr (first loop)))) boundaries)))))

(defun %hatch-as-written (host groups in-order)
  "The groups of the class of a hatch of the data GROUPS, or NIL when they make none."
  (catch 'hatch-refused
    (let ((*hatch-in-order-p* in-order))
      (multiple-value-bind (header boundaries tail)
          (if in-order (%read-hatch-in-order groups) (%read-hatch-by-code groups))
        (destructuring-bind (style pattern pixel seeds gradient) tail
          (let* ((given (%com-string (%group header 2)))
                 ;; the name that ENTGET gives for a gradient under AutoCAD
                 (given (if (string-equal given "SOLID,_O") "SOLID" given))
                 (solid (string-equal given "SOLID"))
                 (name (if (or solid in-order) (string-upcase given) given))
                 (type (%group style 76))
                 (gradient (and solid gradient))
                 (empty (some (lambda (loop) (eql 0 (%group loop 93))) boundaries)))
            (append
             (list (assoc 10 header) (assoc 210 header)
                   (cons 2 (if (and in-order gradient (eql 1 (%group gradient 450)))
                               (concatenate 'string name ",_O")
                               name))
                   (cons 70 (if solid 1 0)) (assoc 71 header) (cons 91 (length boundaries)))
             (apply #'append boundaries)
             (if (and in-order (or solid (listp (%hatch-pattern-lines host name)))
                      (not (eql type 0)))
                 (%put-group style 76 1)
                 style)
             (unless solid (%hatch-pattern host name pattern (if (and empty (not in-order)) nil type)))
             pixel seeds
             (cond (gradient) ((and solid in-order) (copy-alist *no-gradient*))))))))))

(defun %entmade-hatch (host data)
  "The groups DATA of an ENTMAKE of a HATCH as the product writes them, or NIL."
  (multiple-value-bind (head own xdata) (%split-hatch-groups data)
    (let ((strict (%hatch-as-written host own t))
          (loose (%hatch-as-written host own nil)))
      (when (and loose (not strict) (%data-has-code-p own 91))
        (clautolisp.autolisp-runtime:report-vendor-divergence
         "entity-group" nil "for a HATCH groups that lack or are not in their order"
         "nil, nothing made" "accepted"))
      (let ((groups (if (eq (%current-product) :autocad) strict loose)))
        (if groups
            (append head (list (cons 100 "AcDbHatch")) groups xdata)
            (%refused-by-autocad 1050))))))

(defun %entmodded-hatch (host entity data)
  "The groups DATA of an ENTMOD of the hatch ENTITY: read as those of an ENTMAKE when they have the
boundaries; the common groups that are not given stay. NIL when the product changes nothing."
  (if (not (%data-has-code-p data 91))
      ;; without the marker AcDbEntity AutoCAD reads nothing
      (if (%marked-p data "AcDbEntity")
          (%entmod-merged-groups entity data)
          (progn (%report-entity-group "HATCH" "groups without the marker AcDbEntity"
                                       "nothing changed" "the groups changed")
                 (if (eq (%current-product) :autocad)
                     (entity-handle-data entity)
                     (%entmod-merged-groups entity data))))
      (let ((groups (%last-common-groups
                     (%entmade-hatch host (remove-if (lambda (pair) (member (car pair) '(-1 5))) data)))))
        (when groups
          (append (list (first groups))
                  (loop for pair in (entity-handle-data entity)
                        when (and (consp pair) (member (car pair) +entity-common-groups+)
                                  (not (%data-has-code-p groups (car pair))))
                          collect pair)
                  (rest groups))))))
