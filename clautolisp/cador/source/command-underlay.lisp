;;;; command-underlay.lisp -- PDF files as underlays: -PDFATTACH, PDFCLIP and PDFADJUST, their ActiveX members and ENTMAKE.
;;;; Measured on 2026-12-29 in AutoCAD 2022 and BricsCAD V25: probes/sunset/probe-underlays.lsp, -2, -3 and -4.
;;;;
;;;; A PDFUNDERLAY, which BricsCAD calls a PDFREFERENCE, has in 340 its PDFDEFINITION: the path of the file and the page. The dictionary
;;;; ACAD_PDFDEFINITIONS has that as "FILE - PAGE". A unit of the sheet is an inch of the page; the boundary (11) is in these units. The
;;;; bits of 280: 1 clipped, 2 shown, 4 monochrome, 8 adjusted to the background, 16 what is outside of the boundary shows.

(in-package #:clautolisp.cador)

(defparameter *underlay-dictionary* "ACAD_PDFDEFINITIONS")

(defun %underlay-p (entity) (member (entity-handle-kind entity) '(:pdfunderlay :pdfreference)))

(defun %underlay-type () (if (%bricscad-p) "PDFREFERENCE" "PDFUNDERLAY"))

(defun %name-underlays (drawing &optional (type (%underlay-type)))
  "Give the underlays of a DRAWING that was read the TYPE that the product of the dialect has for them."
  (clautolisp.drawing:map-entities
   (lambda (entity)
     (when (and (%underlay-p entity) (not (equal type (%entity-group-value entity 0))))
       (setf (entity-handle-data entity) (substitute-if (cons 0 type) (lambda (pair) (eql 0 (car pair))) (entity-handle-data entity) :count 1)
             (entity-handle-kind entity) (intern type :keyword))))
   drawing))

(defun %underlay-definition (host entity)
  (let ((handle (%entity-group-value entity 340)))
    (and handle (safe-find-entity (cador-active-drawing host) (princ-to-string handle)))))

(defun %page-number (text)
  (let ((text (string-trim " " text))) (and (string/= "" text) (every #'digit-char-p text) (parse-integer text))))

(defun %underlay-size (host entity)
  "(WIDTH HEIGHT) of the page of ENTITY in inches, or NIL when the file or the page is not there."
  (let* ((definition (%underlay-definition host entity)) (path (%com-string (and definition (%entity-group-value definition 1))))
         (number (%page-number (or (%com-string (and definition (%entity-group-value definition 2))) "")))
         (file (and path (%image-file host path))))
    (and file number (plusp number) (nth (1- number) (%pages-of-pdf file)))))

(defun %underlay-boundary (data)
  "The points of the boundary, in the units of the sheet; a rectangle has two."
  (loop for pair in data when (and (consp pair) (eql 11 (car pair))) collect (%3d (cdr pair))))

(defun %underlay-corners (host entity)
  "The corners of what ENTITY shows, in the coordinates of its plane; its place alone when the page is not known."
  (let* ((data (entity-handle-data entity)) (size (%underlay-size host entity)) (flags (or (%group data 280) 0))
         (boundary (and (= 1 (logand 17 flags)) (%underlay-boundary data)))
         (at (%3d (%group data 10))) (angle (%num (%group data 50 0.0d0))) (c (cos angle)) (s (sin angle))
         (u (%num (%group data 41 1.0d0))) (v (%num (%group data 42 1.0d0))))
    (flet ((rectangle (a b) (list a (list (first b) (second a)) b (list (first a) (second b)))))
      (loop for (x y) in (cond ((nthcdr 2 boundary) boundary)
                               ((rest boundary) (rectangle (first boundary) (second boundary)))
                               (size (rectangle '(0 0) size))
                               (t '((0 0))))
            collect (%v+ at (list (- (* c u x) (* s v y)) (+ (* s u x) (* c v y)) 0.0d0))))))

(defun %points-on-sheet (entity points)
  "POINTS of the world in the units of the sheet of ENTITY."
  (let* ((data (entity-handle-data entity)) (axes (%plane-axes (%vunit (%3d (%group data 210 '(0 0 1))))))
         (at (%3d (%group data 10))) (angle (%num (%group data 50 0.0d0))) (c (cos angle)) (s (sin angle))
         (u (%num (%group data 41 1.0d0))) (v (%num (%group data 42 1.0d0))))
    (loop for point in points
          for (x y) = (%v- (%world->plane axes (%3d point)) at)
          collect (%tidy (list (/ (+ (* c x) (* s y)) u) (/ (- (* c y) (* s x)) v) 0.0d0)))))

;;; --- Definitions ----------------------------------------------------------------------------------------------------------------

(defun %underlay-definitions (host &optional make)
  "The (NAME . HANDLE) of the definitions; with MAKE their dictionary is made. The second value is its handle."
  (let* ((there (%named-object-handle host *underlay-dictionary*)) (there (and there (%live-handle-p host there) there)))
    (when (and make (null there))
      (%add-dictionary-object host (entity-handle-id (%ensure-root-dictionary host)) *underlay-dictionary* (%dictionary-dxf))
      (setf there (%named-object-handle host *underlay-dictionary*)))
    (values (and there (%dictionary-entries host there)) there)))

(defun %define-underlay (host path file page)
  "The handle of the definition of the PAGE, a string, of the PDF FILE that PATH means: the one there is, or a new one."
  (let* ((full (uiop:native-namestring file)) (given (if (or (find #\/ path) (find #\\ path)) path full))
         (kept (%path-as-kept host given)) (base (pathname-name file)) (drawing (cador-active-drawing host)))
    (multiple-value-bind (entries dictionary) (%underlay-definitions host t)
      (flet ((name (base) (format nil "~A - ~A" base page))
             (file-of (entry)
               (let ((path (%com-string (%entity-group-value (safe-find-entity drawing (cdr entry)) 1)))) (and path (%image-file host path)))))
        (let* ((name (name base)) (there (assoc name entries :test #'string-equal)))
          (when (and there (not (equal (file-of there) file)))
            (%report-edit-option "a PDF file with the name of another one" "it gets a name of its own, NAME_1"
                                 "the definition takes the new path, for the underlays that are there too")
            (unless (%command-bricscad-p)
              (loop for n from 1
                    do (setf name (name (format nil "~A_~D" base n)) there (assoc name entries :test #'string-equal))
                    until (or (null there) (equal (file-of there) file)))))
          (cond (there
                 (when (%command-bricscad-p) (%entity-set-group (safe-find-entity drawing (cdr there)) 1 kept))
                 (cdr there))
                (t (%add-dictionary-object host dictionary name
                                           (list (cons 0 "PDFDEFINITION") (cons 330 dictionary) (cons 100 "AcDbUnderlayDefinition")
                                                 (cons 1 kept) (cons 2 page)))
                   (let ((handle (cdr (assoc name (%underlay-definitions host) :test #'string-equal))))
                     (%put-reactors (safe-find-entity drawing handle) (list dictionary))
                     handle))))))))

(defun %note-new-underlay (host entity)
  "The new ENTITY is one of the reactors of its definition."
  (let ((definition (%underlay-definition host entity)))
    (when definition
      (%put-reactors definition (adjoin (entity-handle-id entity) (%reactors-of definition) :test #'equalp)))))

;;; --- -PDFATTACH -----------------------------------------------------------------------------------------------------------------

(defun %answer-line (host)
  "The next answer as a text; without one the command ends."
  (declare (ignore host))
  (let ((token (first *answers*)))
    (when (or (null token) (%note-input-end token)) (setf *answers* '()) (throw 'no-more-answers nil))
    (pop *answers*)
    (or (%text-token token) "")))

(defun %answer-pdf-file (host)
  "(values PATH FILE PAGES). AutoCAD asks again for a file that cannot be read."
  (loop
    (let* ((path (%answer-line host)) (path (if (find #\. (%file-base (substitute #\/ #\\ path))) path (concatenate 'string path ".pdf")))
           (file (and (string/= path ".pdf") (%image-file host path))) (pages (and file (%pages-of-pdf file))))
      (when pages (return (values path file pages)))
      (%command-notice host "~A, for -PDFATTACH: ~A" path (if file "it is no PDF file that can be read" "there is no such file"))
      (when (%command-bricscad-p) (throw 'no-more-answers nil)))))

(defun %answer-page (host pages)
  "The number of one of the PAGES, a string. RETURN is the first one. AutoCAD asks again for one that is not there."
  (loop
    (let* ((text (%answer-line host)) (number (if (string= text "") 1 (%page-number text))))
      (cond ((and number (<= 1 number (length pages))) (return (princ-to-string number)))
            ((%command-bricscad-p) (throw 'no-more-answers nil))
            ;; the list of the pages: which of them is asked
            ((string= text "?") (%answer-line host))))))

(defun %answer-underlay-scale (host)
  "The scales along x and y."
  (loop
    (multiple-value-bind (number key)
        (if (%command-bricscad-p) (%answer '(:number) '(:xy "x")) (%answer '(:number) '(:unit "u" "unit")))
      (flet ((good-p (number) (if (%command-bricscad-p) (/= 0 number) (plusp number))))
        (case key
          (:xy (flet ((next (default) (loop for number = (or (%answer '(:number)) default) when (good-p number) return number)))
                 (let ((x (next 1.0d0))) (return (values x (next x))))))
          ;; measured: the unit changes what AutoCAD says of the size, not the scale
          (:unit (%answer-line host))
          (t (let ((number (or number 1.0d0))) (when (good-p number) (return (values number number))))))))))

(defun %inches-in-units (host)
  "How many units of the drawing an inch is, for BricsCAD; 1 when the drawing has none."
  (let ((metres (and (not (eql 0 (%sysvar-value host "INSUNITS" 0))) (%metres-of-units host (%sysvar-value host "INSUNITS" 0)))))
    (if metres (/ 0.0254d0 metres) 1.0d0)))

(defun %add-underlay (host handle point x y rotation)
  "An underlay of the definition HANDLE at POINT of the world. ROTATION, in degrees, is from the x axis of the plane: also in a UCS that is turned
about its z axis, as on both products."
  (let* ((normal (%tidy (%command-direction (list 0.0d0 0.0d0 1.0d0)))) (unit (if (%command-bricscad-p) (%inches-in-units host) 1.0d0))
         (x (* x unit)) (y (* y unit)))
    (when (/= 1 (%inches-in-units host))
      (%report-edit-option "the scale of a PDF underlay" "a unit of the drawing for an inch of the sheet"
                           "an inch in the units of the drawing (INSUNITS)"))
    (let ((entity (%command-entity host
                                   (list (cons 0 (%underlay-type)) (cons 100 "AcDbEntity") (cons 8 (%current-layer-name host))
                                         (cons 100 "AcDbUnderlayReference") (cons 340 handle)
                                         (cons 10 (%tidy (%world->plane (%plane-axes normal) (%3d point))))
                                         (cons 41 (%num x)) (cons 42 (%num y)) (cons 43 (if (%command-bricscad-p) 1.0d0 (%num x)))
                                         (cons 50 (mod (%angle-from-degrees rotation) (* 2 pi))) (cons 210 normal)
                                         (cons 280 (if (%command-bricscad-p) 10 11)) (cons 281 100) (cons 282 0)))))
      (when entity (%note-new-underlay host entity))
      entity)))

(defun %cmd-pdfattach (host tokens)
  "-PDFATTACH: a file, a page, a point, a scale and a rotation. RETURN for the rotation is on AutoCAD the last one."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (multiple-value-bind (path file pages) (%answer-pdf-file host)
        (let ((page (%answer-page host pages)) (point (%answer-point)))
          (multiple-value-bind (x y) (%answer-underlay-scale host)
            (let ((rotation (or (%answer '(:number))
                                (if (%command-bricscad-p) 0.0d0 (getf (cador-edit-choices host) :underlay-rotation 0.0d0)))))
              (%add-underlay host (%define-underlay host path file page) point x y rotation)
              (setf (getf (cador-edit-choices host) :underlay-rotation) rotation))))))
    *answers*))

;;; --- PDFADJUST ------------------------------------------------------------------------------------------------------------------

(defun %underlay-or-why (entity) (if (%underlay-p entity) t (values nil "it is no PDF underlay")))

(defun %put-underlay-flag (entity bit on)
  (%entity-set-group entity 280 (if on (logior bit (or (%entity-group-value entity 280) 0)) (logandc2 (or (%entity-group-value entity 280) 0) bit))))

(defun %cmd-pdfadjust (host tokens)
  "PDFADJUST: underlays; Fade, Contrast or Monochrome, RETURN being the last one, and a number up to 100 or Yes or No."
  (let ((*answers* tokens))
    (catch 'no-more-answers
      (let* ((underlays (%answer-some-entities host "PDFADJUST" #'%underlay-or-why))
             (option (or (nth-value 1 (%answer '() '(:fade "f" "fade") '(:contrast "c" "contrast") '(:monochrome "m" "monochrome")))
                         (getf (cador-edit-choices host) :underlay-option :fade))))
        (if (eq :monochrome option)
            (let ((on (%answer-yes-p (logtest 4 (or (%entity-group-value (first underlays) 280) 0)))))
              (dolist (underlay underlays) (%put-underlay-flag underlay 4 on)))
            (let* ((key (if (eq :fade option) :underlay-fade :underlay-contrast))
                   (value (loop for number = (or (%answer '(:number)) (getf (cador-edit-choices host) key (if (eq :fade option) 25 75)))
                                when (<= 0 number 100) return (round number))))
              (dolist (underlay underlays) (%entity-set-group underlay (if (eq :fade option) 282 281) value))
              (setf (getf (cador-edit-choices host) key) value)))
        (setf (getf (cador-edit-choices host) :underlay-option) option)
        (dolist (underlay underlays) (%note-entity-modified underlay))))
    *answers*))

;;; --- PDFCLIP --------------------------------------------------------------------------------------------------------------------

(defun %put-underlay-boundary (entity points)
  "Give ENTITY the boundary POINTS, in the units of the sheet, or none."
  (let* ((data (remove-if (lambda (pair) (and (consp pair) (eql 11 (car pair)))) (entity-handle-data entity)))
         (last (member 282 data :key (lambda (pair) (and (consp pair) (car pair))))))
    (setf (entity-handle-data entity)
          (append (ldiff data (rest last)) (loop for point in points collect (cons 11 (%3d point))) (rest last)))))

(defun %upright-rectangle (points)
  "The two POINTS as AutoCAD keeps a rectangle: the upper left corner, then the lower right one."
  (destructuring-bind ((a b &rest r) (c d &rest s)) points
    (declare (ignore r s))
    (list (list (min a c) (max b d) 0.0d0) (list (max a c) (min b d) 0.0d0))))

(defun %clip-underlay (host entity)
  "New of PDFCLIP: a boundary for ENTITY, within the sheet."
  (when (and (%underlay-boundary (entity-handle-data entity)) (not (%answer-yes-p t))) (return-from %clip-underlay nil))
  ;; there the old one is gone now
  (when (%command-bricscad-p) (%put-underlay-boundary entity '()) (%put-underlay-flag entity 1 nil) (%note-entity-modified entity))
  (when (%command-bricscad-p)
    (loop while (or (%command-option-p (first *answers*) "s" "select") (%command-option-p (first *answers*) "i" "invert"))
          do (%report-edit-option "Select and Invert for a boundary" "they are there" "they are not taken")
             (pop *answers*)))
  ;; RETURN is no corner of a rectangle: the corner is asked for again
  (when (or (equal "" (first *answers*)) (%command-option-p (first *answers*) "r" "rectangular"))
    (setf *answers* (cons (first *answers*) (member "" (rest *answers*) :test-not #'equal))))
  (multiple-value-bind (points kind inverted rest) (%take-clip-boundary host *answers*)
    (setf *answers* rest)
    (when (and (eq kind :polygon) (%command-option-p (first *answers*) "c" "close"))
      (%report-edit-option "Close for the boundary of a PDF underlay" "the boundary is closed" "it is not taken, there is no boundary")
      (pop *answers*)
      (when (%command-bricscad-p) (setf points '())))
    (when points
      (let* ((size (%underlay-size host entity))
             (points (loop for (x y) in (%points-on-sheet entity points)
                           collect (if size (list (max 0.0d0 (min x (%num (first size)))) (max 0.0d0 (min y (%num (second size)))) 0.0d0)
                                       (list x y 0.0d0)))))
        (%report-edit-option "a boundary for a PDF underlay" "a rectangle begins with its upper left corner, a polygon is not closed"
                             "a rectangle is as it was given, a polygon ends with its first point again")
        (cond ((eq kind :rectangle) (unless (%command-bricscad-p) (setf points (%upright-rectangle points))))
              ((%command-bricscad-p) (setf points (append points (list (copy-list (first points)))))))
        (%put-underlay-boundary entity points)
        (%put-underlay-flag entity 1 t)
        (%put-underlay-flag entity 16 inverted)
        (%note-entity-modified entity)))))

(defun %cmd-pdfclip (host tokens)
  "PDFCLIP: an underlay, asked for until there is one; ON, OFF, Delete, or New, which RETURN means, with a boundary."
  (let ((*answers* tokens) (entity nil))
    (catch 'no-more-answers
      (loop
        (when (or (null *answers*) (%note-input-end (first *answers*))) (setf *answers* '()) (throw 'no-more-answers nil))
        (when (equal "" (first *answers*)) (pop *answers*) (throw 'no-more-answers nil))
        (multiple-value-bind (picked rest) (%take-picked-entity host *answers*)
          (setf *answers* (if (eq rest :none) (rest *answers*) rest) entity picked))
        (when (and entity (%underlay-p entity)) (return))
        (%command-notice host "PDFCLIP: this is no PDF underlay"))
      (let ((option (nth-value 1 (%answer '() '(:on "on") '(:off "off") '(:delete "d" "delete") '(:new "n" "new")))))
        (case option
          ((:on :off) (%put-underlay-flag entity 1 (eq :on option)) (%note-entity-modified entity))
          (:delete (%put-underlay-boundary entity '()) (%put-underlay-flag entity 1 nil) (%note-entity-modified entity))
          (t (%clip-underlay host entity)))))
    *answers*))

(define-cador-command "-PDFATTACH" '%cmd-pdfattach)
(define-cador-command "PDFADJUST" '%cmd-pdfadjust)
(define-cador-command "PDFCLIP" '%cmd-pdfclip)

;;; --- ENTMAKE --------------------------------------------------------------------------------------------------------------------

(defun %entmade-underlay (host data)
  "AutoCAD wants the marker of the class and the definition, and does not know the type of BricsCAD. BricsCAD does not know the other one,
and makes one without a definition at 0,0, whatever the groups say."
  (declare (ignore host))
  (let ((type (string-upcase (%data-type-string data))))
    (%report-entity-group type "any groups" (if (equal type "PDFUNDERLAY") "it is made" "nil, nothing made")
                          (if (equal type "PDFUNDERLAY") "nil, nothing made" "it is made, without its groups"))
    (when (and (%current-product) (not (equal type (%underlay-type))))
      (return-from %entmade-underlay (%refused-entity :unknown-type)))
    (multiple-value-bind (head own xdata) (%split-common-groups data)
      (when (and (eq :autocad (%current-product))
                 (or (not (%data-has-code-p own 340)) (not (member '(100 . "AcDbUnderlayReference") data :test #'equalp))))
        (return-from %entmade-underlay (%refused-entity :missing-group)))
      (let* ((own (if (eq :bricscad (%current-product)) '() own)) (points (%group-points own 11)))
        (when (and (= 2 (length points)) (not (%bricscad-p))) (setf points (%upright-rectangle points)))
        (append head (list (cons 100 "AcDbUnderlayReference"))
                (when (%data-has-code-p own 340) (list (cons 340 (%group own 340))))
                (loop for (code . default) in '((10 0.0d0 0.0d0 0.0d0) (41 . 1.0d0) (42 . 1.0d0) (43 . 1.0d0) (50 . 0.0d0) (210 0.0d0 0.0d0 1.0d0)
                                                (280 . 11) (281 . 100) (282 . 0))
                      collect (%given-or own code default))
                (loop for point in points collect (cons 11 (%3d point)))
                xdata)))))

;;; --- ActiveX --------------------------------------------------------------------------------------------------------------------

(defun %underlay-text (host entity code)
  (let ((definition (%underlay-definition host entity))) (or (%com-string (and definition (%entity-group-value definition code))) "")))

(define-entity-property "File" (:pdfunderlay :pdfreference)
  :get (%al-string (%underlay-text host entity 1))
  :put (let* ((path (%string-value value name)) (file (%image-file host path)))
         (%report-member "File of a PDF underlay with a file that is not there" "an error" "it is kept")
         (unless (or (%bricscad-p) (and file (%pages-of-pdf file))) (%automation-error "Automation Error. File error: ~A" path))
         (%entity-set-group (%underlay-definition host entity) 1 path)
         nil))

(define-entity-property "ItemName" (:pdfunderlay :pdfreference)
  :get (%al-string (%underlay-text host entity 2))
  :put (let* ((page (%string-value value name)) (number (%page-number page)) (file (%image-file host (%underlay-text host entity 1))))
         (%report-member "ItemName of a PDF underlay with a page that is not there" "an error" "it is kept")
         (unless (or (%bricscad-p) (and file number (<= 1 number (length (%pages-of-pdf file)))))
           (%automation-error "Automation Error. File error: page ~A" page))
         (%entity-set-group (%underlay-definition host entity) 2 page)
         nil))

(define-entity-property "UnderlayName" (:pdfunderlay :pdfreference)
  :get (let ((definition (%underlay-definition host entity)))
         (%report-member "UnderlayName of a PDF underlay" "the name in the dictionary" "the path of the file")
         (%al-string (if (%bricscad-p)
                         (%underlay-text host entity 1)
                         (or (and definition (car (rassoc (entity-handle-id definition) (%underlay-definitions host) :test #'equalp))) ""))))
  :put (let ((new (%string-value value name)) (definition (%underlay-definition host entity)))
         (when (and definition (not (%bricscad-p)))
           (multiple-value-bind (entries dictionary) (%underlay-definitions host)
             (let ((old (car (rassoc (entity-handle-id definition) entries :test #'equalp))))
               (when (or (string= new "") (null old) (and (not (string-equal new old)) (assoc new entries :test #'string-equal)))
                 (%refuse-value name value))
               (unless (string= new old)
                 (clautolisp.drawing:dictionary-rename-entry (cador-active-drawing host) dictionary old new)))))
         nil))

(define-entity-property "Position" (:pdfunderlay :pdfreference)
  :get (%point-variant (%plane->world (%plane-axes (%vunit (%3d (%group data 210 '(0 0 1))))) (%3d (%group data 10))))
  :put (%put-group data 10 (%world->plane (%plane-axes (%vunit (%3d (%group data 210 '(0 0 1))))) (%point-value value name))))

(define-entity-property "Rotation" (:pdfunderlay :pdfreference)
  :get (%num (%group data 50 0.0d0)) :put (%put-group data 50 (mod (%real-value value name) (* 2 pi))))

(defun %put-underlay-scale (data scale) (%put-groups data 41 (%num scale) 42 (%num scale) 43 (%num scale)))

(define-entity-property "ScaleFactor" (:pdfunderlay :pdfreference)
  :get (%num (%group data 41 1.0d0))
  :put (let ((scale (%real-value value name)))
         (when (and (zerop scale) (not (%bricscad-p))) (%refuse-value name value))
         (%put-underlay-scale data scale)))

(defun %underlay-extent (host entity code)
  "How wide, with CODE 41, or high, with 42, ENTITY is when its scale is 1: on AutoCAD as it stands turned, on BricsCAD the sheet."
  (let ((size (%underlay-size host entity)) (angle (%num (%entity-group-value entity 50))))
    (unless size (%automation-error "Automation Error. File error: ~A" (%underlay-text host entity 1)))
    (%report-member "Width or Height of a PDF underlay that is turned" "that of the box around it" "that of the sheet")
    (destructuring-bind (width height) (if (eql code 41) size (reverse size))
      (%num (if (%bricscad-p) width (+ (* width (abs (cos angle))) (* height (abs (sin angle)))))))))

(define-entity-property "Width" (:pdfunderlay :pdfreference)
  :get (* (abs (%num (%group data 41 1.0d0))) (%underlay-extent host entity 41))
  :put (%put-underlay-scale data (/ (%real-value value name :above 0) (%underlay-extent host entity 41))))
(define-entity-property "Height" (:pdfunderlay :pdfreference)
  :get (* (abs (%num (%group data 42 1.0d0))) (%underlay-extent host entity 42))
  :put (%put-underlay-scale data (/ (%real-value value name :above 0) (%underlay-extent host entity 42))))

(macrolet ((levels (&rest names-and-codes)
             `(progn ,@(loop for (name code default) in names-and-codes
                             collect `(define-entity-property ,name (:pdfunderlay :pdfreference)
                                        :get (or (%group data ,code) ,default)
                                        ;; BricsCAD keeps any number
                                        :put (%put-group data ,code (if (%bricscad-p) (%integer-value value name) (%integer-value value name 0 100)))))))
           (flags (&rest names-and-bits)
             `(progn ,@(loop for (name bit number-p) in names-and-bits
                             collect `(define-entity-property ,name (:pdfunderlay :pdfreference)
                                        ;; measured: some are numbers on AutoCAD, 1 or 0
                                        :get ,(if number-p
                                                  `(if (%bricscad-p) (%flag-value data 280 ,bit) (list :number (if (%flag-value data 280 ,bit) 1 0)))
                                                  `(%flag-value data 280 ,bit))
                                        :put (%put-flag data 280 ,bit (if (integerp value) (/= 0 value) value)))))))
  (levels ("Fade" 282 0) ("Contrast" 281 100))
  (flags ("ClippingEnabled" 1 t) ("UnderlayVisibility" 2 t) ("Monochrome" 4) ("AdjustForBackground" 8)))

(define-entity-property "UnderlayLayerOverrideApplied" (:pdfunderlay :pdfreference)
  ;; an underlay has no layers of its own here
  :get 0 :put (progn (%integer-value value name) nil))

(defun %underlay-clip-boundary (host entity points)
  "ClipBoundary(PointsArray): x and y of the points, in the units of the sheet, and nothing else."
  (declare (ignore host))
  (let* ((numbers (%unwrap-com-point points "ClipBoundary")) (points (loop for (x y) on numbers by #'cddr collect (list x (or y 0.0d0) 0.0d0))))
    (unless (and (evenp (length numbers)) (rest points)) (%invalid-argument "ClipBoundary" "points"))
    (%put-underlay-boundary entity (if (and (= 2 (length points)) (not (%bricscad-p))) (%upright-rectangle points) points))
    (%note-entity-modified entity)
    nil))
