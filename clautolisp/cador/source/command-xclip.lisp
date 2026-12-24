;;;; command-xclip.lisp -- XCLIP: the boundary of an insert or of an external reference.
;;;; Measured on 2026-12-24 in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-image-and-clip.lsp and -2.
;;;;
;;;; The boundary is a SPATIAL_FILTER, the entry SPATIAL of ACAD_FILTER in the extension dictionary of the insert.
;;;; Its points are in the plane that its second matrix leads to; the first one leads from the world to the block.

(in-package #:clautolisp.cador)

(defun %inverse-motion (motion)
  "The motion back, or NIL when MOTION makes a volume flat."
  (destructuring-bind (a b c) (motion-linear motion)
    (let* ((bc (%cross-product b c)) (volume (%dot-product a bc)))
      (unless (< (abs volume) 1d-200)
        (make-motion :linear (mapcar (lambda (x y z) (list (/ x volume) (/ y volume) (/ z volume)))
                                     bc (%cross-product c a) (%cross-product a b))
                     :base (motion-target motion) :target (motion-base motion))))))

(defun %motion-groups (motion)
  "MOTION as twelve groups 40, three rows of four."
  (loop for row in (motion-linear motion)
        for shift in (%move-point motion (list 0.0d0 0.0d0 0.0d0))
        append (loop for number in (append row (list shift)) collect (cons 40 (+ 0.0d0 number)))))

(defun %filter-dictionary (host insert)
  "(values FILTERS EXTENSION): the handles of the dictionary ACAD_FILTER of INSERT and of the one it is in, or NIL."
  (let ((extension (%entity-extension-dictionary host insert)))
    (values (and extension (cdr (assoc "ACAD_FILTER" (%dictionary-entries host extension) :test #'string-equal)))
            extension)))

(defun %spatial-filter (host insert)
  "The SPATIAL_FILTER of INSERT, or NIL."
  (let* ((filters (%filter-dictionary host insert))
         (handle (and filters (cdr (assoc "SPATIAL" (%dictionary-entries host filters) :test #'string-equal)))))
    (and handle (safe-find-entity (cador-active-drawing host) handle))))

(defun %remove-spatial-filter (host insert)
  "Take the boundary from INSERT. AutoCAD leaves the extension dictionary, BricsCAD takes an empty one away."
  (let ((drawing (cador-active-drawing host)) (filter (%spatial-filter host insert)))
    (when filter
      (multiple-value-bind (filters extension) (%filter-dictionary host insert)
        (flet ((erase (handle) (setf (entity-handle-deleted-p (safe-find-entity drawing handle)) t)))
          (erase (entity-handle-id filter))
          (clautolisp.drawing:dictionary-remove-entry drawing filters "SPATIAL")
          (unless (%dictionary-entries host filters)
            (erase filters)
            (clautolisp.drawing:dictionary-remove-entry drawing extension "ACAD_FILTER"))
          (unless (%dictionary-entries host extension)
            (%report-edit-option "XCLIP Delete" "the extension dictionary stays, empty" "it goes")
            (when (%command-bricscad-p)
              (%forget-extension-dictionary host extension)
              (erase extension))))))))

(defun %add-spatial-filter (host insert points inverted)
  "Give INSERT the boundary POINTS of the world, two corners or a polygon, in the plane of the UCS. When INVERTED
what is outside of it shows."
  (let ((back (%inverse-motion (%insert-motion host (entity-handle-data insert)))))
    (if (null back)
        (%note-refused-input "an insert with a scale of 0, for XCLIP")
        (let* ((into (if *command-ucs* (%frame-inverse *command-ucs*) (make-motion :linear *identity-rows*)))
               (points (mapcar (lambda (point) (%move-point into (%3d point))) points)))
          (when (null (nthcdr 2 points))
            (setf points (list (apply #'mapcar #'min points) (apply #'mapcar #'max points))))
          (let ((extension (%ensure-entity-dictionary host insert)))
            (unless (%filter-dictionary host insert)
              (%add-dictionary-object host extension "ACAD_FILTER"
                                      (list (cons 0 "DICTIONARY") (cons 330 extension) (cons 100 "AcDbDictionary")
                                            (cons 280 1) (cons 281 1))))
            (let ((filters (%filter-dictionary host insert)))
              (%add-dictionary-object
               host filters "SPATIAL"
               (append (list (cons 0 "SPATIAL_FILTER") (cons 330 filters) (cons 100 "AcDbFilter")
                             (cons 100 "AcDbSpatialFilter") (cons 70 (length points)))
                       (loop for (x y) in points collect (list 10 x y 0.0d0))
                       (list (cons 210 (if *command-ucs*
                                           (%cross-product (second *command-ucs*) (third *command-ucs*))
                                           (list 0.0d0 0.0d0 1.0d0)))
                             (cons 11 (if *command-ucs* (%3d (first *command-ucs*)) (list 0.0d0 0.0d0 0.0d0)))
                             (cons 71 1) (cons 72 0) (cons 73 0))
                       (%motion-groups back) (%motion-groups into) (list (cons 290 (if inverted 1 0))))))
            (%note-entity-modified insert))))))

(defun %filter-outline (host filter)
  "Make the closed polyline of the boundary FILTER."
  (let* ((data (entity-handle-data filter)) (axes (%plane-axes (%3d (%group data 210 '(0 0 1)))))
         (numbers (loop for (code . value) in (remove-if-not #'consp data) when (eql code 40) collect (%num value)))
         (rows (loop for tail on (last numbers 12) by (lambda (list) (nthcdr 4 list)) collect (subseq tail 0 4)))
         (plane (make-motion :linear (mapcar (lambda (row) (subseq row 0 3)) rows)
                             :target (mapcar #'fourth rows)))
         (world (%inverse-motion plane)) (points (%group-points data 10)))
    (when (= 2 (length points))
      (destructuring-bind ((x y &rest a) (u v &rest b)) points
        (declare (ignore a b))
        (setf points (list (list x y) (list u y) (list u v) (list x v)))))
    (let ((flat (loop for point in points
                      for at = (%move-point world (%3d point))
                      collect (mapcar (lambda (axis) (%dot-product axis at)) axes))))
      (%command-entity host (append (%lwpolyline-data host flat :closed t)
                                    (list (cons 210 (third axes))))))))

(defun %cmd-xclip (host tokens)
  "XCLIP: inserts; ON, OFF, Clipdepth, Delete, generate Polyline, and New, which RETURN means, with a boundary."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((inserts (%of-kind :insert entities)))
      (when (and inserts tokens (not (%note-input-end (first tokens))))
        (let* ((option (pop tokens)) (filters (remove nil (mapcar (lambda (e) (%spatial-filter host e)) inserts))))
          (flet ((is (&rest names) (apply #'%command-option-p option names))
                 (turn (value)
                   (dolist (filter filters)
                     (%entity-set-group filter 71 value)
                     (%note-entity-modified filter))))
            (cond
              ((is "on") (turn 1))
              ((is "off") (turn 0))
              ((is "d" "delete") (dolist (insert inserts) (%remove-spatial-filter host insert)))
              ((is "p" "polyline") (dolist (filter filters) (%filter-outline host filter)))
              ((is "c" "clipdepth")
               ;; the front and the back; neither product keeps anything of them for a view from above
               (loop repeat 2
                     while (and tokens (not (%note-input-end (first tokens))))
                     do (pop tokens)))
              ((or (equal option "") (is "n" "new"))
               (let ((goes t))
                 (when filters (multiple-value-setq (goes tokens) (%old-boundary-goes-p tokens)))
                 (when goes
                   (multiple-value-bind (points kind inverted rest) (%take-clip-boundary host tokens)
                     (declare (ignore kind))
                     (setf tokens rest)
                     (when points
                       (dolist (insert inserts)
                         (%remove-spatial-filter host insert)
                         (%add-spatial-filter host insert points inverted)))))))))))
      tokens)))

(define-cador-command "XCLIP" '%cmd-xclip)
