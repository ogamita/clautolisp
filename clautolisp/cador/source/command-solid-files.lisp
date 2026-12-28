;;;; command-solid-files.lisp -- STLOUT, ACISOUT and ACISIN: solids in the files of other programs.
;;;; Measured 2026-12-26: AutoCAD 2022 in its core console (probes/sunset/solid-files-*.scr), BricsCAD V25.2 and V27.1
;;;; (probes/sunset/probe-solid-files.lsp).

(in-package #:clautolisp.cador)

(defun %file-with-type (path type)
  "The pathname of PATH, with TYPE when it has none."
  (let ((file (uiop:parse-native-namestring path)))
    (if (pathname-type file) file (uiop:parse-native-namestring (format nil "~A.~A" path type)))))

(defun %write-octets (path octets)
  (with-open-file (out path :direction :output :if-exists :supersede :element-type '(unsigned-byte 8))
    (write-sequence octets out)))

(defun %write-crlf-lines (path lines)
  "LINES, of ASCII letters, in the file PATH as the products end them on Windows."
  (%write-octets path (map 'vector (lambda (char) (let ((code (char-code char))) (if (< code 128) code 63)))
                           (with-output-to-string (out)
                             (dolist (line lines) (write-string line out) (write-char (code-char 13) out) (write-char (code-char 10) out))))))

;;; --- STLOUT -------------------------------------------------------------------------------------------------------

(defun %stl-number (number)
  "NUMBER as an STL file has it, 3.0000000e+00."
  (let ((exact (abs (rational number))))
    (if (zerop exact)
        "0.0000000e+00"
        (let* ((exponent (let ((guess (floor (log (abs (float number 1d0)) 10d0))))
                           (loop while (<= (expt 10 (1+ guess)) exact) do (incf guess))
                           (loop while (< exact (expt 10 guess)) do (decf guess))
                           guess))
               (digits (round (* exact (expt 10 (- 7 exponent))))))
          (when (= digits 100000000) (setf digits 10000000) (incf exponent))
          (multiple-value-bind (one rest) (floor digits 10000000)
            (format nil "~:[~;-~]~D.~7,'0De~:[+~;-~]~2,'0D" (minusp number) one rest (minusp exponent) (abs exponent)))))))

(defun %triangle-normal (triangle)
  (destructuring-bind (a b c) triangle
    (let ((normal (%cross-product (%v- b a) (%v- c a)))) (if (< (%vlen normal) 1d-300) '(0.0d0 0.0d0 0.0d0) (%vunit normal)))))

(defun %stl-lines (triangles name)
  "The lines of a text; the numbers of BricsCAD have six decimals."
  (flet ((triple (point) (format nil "~{~A~^ ~}" (mapcar (if (%bricscad-p) (lambda (number) (%fixed-text number 6)) #'%stl-number) point))))
    (append (list (format nil "solid ~A" name))
            (loop for triangle in triangles
                  collect (format nil "   facet normal ~A" (triple (%triangle-normal triangle)))
                  collect "      outer loop"
                  append (loop for point in triangle collect (format nil "         vertex ~A" (triple point)))
                  collect "      endloop"
                  collect "   endfacet")
            (list (format nil "endsolid ~A" name)))))

(defun %stl-octets (triangles name)
  "A binary STL file: 80 bytes of text, how many triangles, and for each its normal, its corners and 2 bytes."
  (let ((octets (make-array (+ 84 (* 50 (length triangles))) :element-type '(unsigned-byte 8) :initial-element 0)) (at 0))
    (labels ((word (value count) (dotimes (i count) (setf (aref octets at) (ldb (byte 8 (* 8 i)) value)) (incf at)))
             (triple (point) (dolist (number point) (word (%single-bits number) 4))))
      (loop for char across (format nil "~A solid" name) for i from 0 do (setf (aref octets i) (char-code char)))
      (setf at 80)
      (word (length triangles) 4)
      (dolist (triangle triangles octets) (triple (%triangle-normal triangle)) (mapc #'triple triangle) (word 0 2)))))

(defun %single-bits (number)
  "The bits of NUMBER as a float of 4 bytes, rounded to the even one."
  (let ((exact (abs (rational number))) (sign (if (minusp number) (ash 1 31) 0)))
    (if (< exact (expt 2 -149))
        sign
        (let* ((exponent (max -126 (let ((guess (- (integer-length (numerator exact)) (integer-length (denominator exact)))))
                                     (if (< exact (expt 2 guess)) (1- guess) guess))))
               (whole (round (* exact (expt 2 (- 23 exponent))))))
          (when (= whole (ash 1 24)) (setf whole (ash 1 23)) (incf exponent))
          (cond ((< 127 exponent) (logior sign (ash 255 23)))
                ((< whole (ash 1 23)) (logior sign whole))
                (t (logior sign (ash (+ exponent 127) 23) (logand whole (1- (ash 1 23))))))))))

(defun %in-the-positive-part (triangles)
  "TRIANGLES moved so that no coordinate is 0 or less: STL was meant so. The least is then 0.000001, or 0.01 on BricsCAD."
  (let ((moves (loop for axis below 3
                     collect (let ((low (loop for triangle in triangles minimize (loop for point in triangle minimize (nth axis point)))))
                               (if (<= low 0) (- (if (%bricscad-p) 1d-2 1d-6) low) 0.0d0)))))
    (if (every #'zerop moves)
        triangles
        (loop for triangle in triangles collect (loop for point in triangle collect (%v+ point moves))))))

(defun %cmd-stlout (host tokens)
  "STLOUT: solids, whether the file is binary, and its name; BricsCAD asks for the smoothness before the name."
  (multiple-value-bind (entities rest) (%command-selection host tokens :groups :single)
    (let ((solids (remove-if-not #'%solid-p entities)))
      (cond
        ((%input-ended-early-p) rest)
        ((null solids)
         (%command-notice host "STLOUT: no solids selected.")
         (%note-refused-input "objects that are no solids, for STLOUT")
         rest)
        (t
         (%report-edit-option "STLOUT after the question for a binary file" "it asks for the name of the file"
                              "it asks for the smoothness, then for the name")
         (with-solid-input (rest)
           (let* ((binary (not (option "n" "no")))
                  (fineness (progn
                              (when binary (unless (option "y" "yes") (when (equal "" (first rest)) (pop rest))))
                              (%stl-fineness host rest)))
                  (rest-of-smoothness (when (%bricscad-p) (unless (%note-input-end (first rest)) (%smoothness-token-p (first rest)))))
                  (name (progn (when rest-of-smoothness (pop rest)) (first rest))))
             (cond
               ((%note-input-end name) (stop))
               ((not (%file-answer-p name)) (%note-refused-input "~A, for the file of STLOUT" name) (stop)))
             (pop rest)
             (unless (%input-ended-early-p)
               (let ((triangles '()) (left-out 0))
                 (dolist (solid solids)
                   (let ((mesh (ignore-errors
                                (let ((faces (%solid-faces (entity-handle-data solid) t))) (and faces (%solid-mesh faces fineness))))))
                     (if mesh (setf triangles (append triangles mesh)) (incf left-out))))
                 (when (plusp left-out)
                   (%command-notice host "STLOUT: ~D solid~:P with a surface that clautolisp does not know left out." left-out))
                 (when triangles
                   (let ((triangles (%in-the-positive-part triangles)) (path (%file-with-type name "stl"))
                         (product (if (%bricscad-p) "ODA StlExport" "AutoCAD")))
                     (if binary
                         (%write-octets path (%stl-octets triangles product))
                         (%write-crlf-lines path (%stl-lines triangles product))))))))))))))

(defun %smoothness-token-p (token)
  (or (equal "" token) (%command-option-p token "l" "low") (%command-option-p token "m" "medium") (%command-option-p token "h" "high")
      (%command-option-p token "d" "default")))

(defun %stl-fineness (host tokens)
  "FACETRES, or what the answer that is first in TOKENS stands for on BricsCAD."
  (let ((token (first tokens)))
    (cond ((or (not (%bricscad-p)) (null tokens)) (%num (%sysvar-value host "FACETRES" 0.5d0)))
          ((%command-option-p token "l" "low") 0.5d0)
          ((%command-option-p token "m" "medium") 2.0d0)
          ((%command-option-p token "h" "high") 10.0d0)
          (t (%num (%sysvar-value host "FACETRES" 0.5d0))))))

;;; --- ACISOUT and ACISIN -------------------------------------------------------------------------------------------

(defun %file-date (&optional (time (get-universal-time)))
  "TIME as ACIS writes it: Sat Dec 26 11:35:41 2026."
  (multiple-value-bind (second minute hour date month year day) (decode-universal-time time)
    (format nil "~A ~A ~2,'0D ~2,'0D:~2,'0D:~2,'0D ~D" (nth day '("Mon" "Tue" "Wed" "Thu" "Fri" "Sat" "Sun"))
            (nth (1- month) '("Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep" "Oct" "Nov" "Dec")) date hour minute second year)))

(defun %bodies-of-entities (entities)
  "The ACIS data, lists of lines, of those of ENTITIES that have some."
  (loop for entity in entities
        for data = (entity-handle-data entity)
        when (and (clautolisp.drawing:acis-entity-p data) (clautolisp.drawing:acis-lines data))
          collect (clautolisp.drawing:acis-lines data)))

(defun %write-bodies (host bodies path)
  "Write BODIES to the ACIS file PATH, but those with data that clautolisp does not know. NIL when none is left."
  (let* ((known (remove-if-not (lambda (lines) (ignore-errors (clautolisp.drawing:acis-file-lines (list lines) 25.4d0 "" ""))) bodies))
         (left-out (- (length bodies) (length known))))
    (when (plusp left-out)
      (%command-notice host "~D object~:P with data that clautolisp does not know left out of ~A." left-out path))
    (when known
      (%write-crlf-lines path (clautolisp.drawing:acis-file-lines known 25.4d0 (if (%bricscad-p) "BricsCAD" "Autodesk AutoCAD")
                                                                  (%file-date)))
      t)))

(defun %write-acis-file (host entities path) (%write-bodies host (%bodies-of-entities entities) path))

(defun %cmd-acisout (host tokens)
  "ACISOUT: solids, regions and bodies, and the name of the file. The unit is always written as 25.4 mm."
  (multiple-value-bind (entities rest) (%command-selection host tokens :groups :single)
    (let ((bodies (%bodies-of-entities entities))
          (name (first rest)))
      (cond ((%input-ended-early-p))
            ((null bodies) (%command-notice host "No solids, regions or ShapeManager bodies selected."))
            ((%note-input-end name))
            ((not (%file-answer-p name)) (%note-refused-input "~A, for the file of ACISOUT" name))
            (t (pop rest)
               (%report-edit-option "ACISOUT and the name of a file" "it writes the file" "it opens a dialog")
               (unless (%input-ended-early-p) (%write-bodies host bodies (%file-with-type name "sat")))))
      rest)))

(defun %type-of-body (lines)
  "The type of the entity that the body of LINES is: a region when its faces are flat and have two sides."
  (let* ((records (clautolisp.drawing:acis-typed-records lines)) (faces (remove "face" records :key #'first :test-not #'equal)))
    (flet ((two-sided-p (face) (find-if (lambda (field) (and (stringp (cdr field)) (eql 0 (search "double" (cdr field))))) (rest face))))
      (cond ((or (null faces) (notany #'two-sided-p faces)) (values "3DSOLID" records))
            ((and (every #'two-sided-p faces)
                  (loop for (name) in records never (member name '("cone-surface" "sphere-surface" "torus-surface") :test #'equal)))
             (values "REGION" records))
            (t (values "BODY" records))))))

(defun %cmd-acisin (host tokens)
  "ACISIN: a file, whose bodies become solids and regions; nothing is scaled."
  (let ((name (first tokens)))
    (cond ((%note-input-end name))
          ((not (%file-answer-p name)) (%note-refused-input "~A, for the file of ACISIN" name))
          (t (pop tokens)
             (%report-edit-option "ACISIN and the name of a file" "it reads the file" "it opens a dialog")
             (unless (%input-ended-early-p)
               (let* ((path (probe-file (%file-with-type name "sat")))
                      (bodies (and path (ignore-errors
                                         (clautolisp.drawing:acis-bodies-of-file
                                          (mapcar (lambda (line) (string-right-trim (string (code-char 13)) line))
                                                  (uiop:read-file-lines path :external-format :latin-1)))))))
                 (cond ((null path) (%command-notice host "~S: cannot find the file." name))
                       ((null bodies) (%command-notice host "~S is no ACIS file, or has no bodies." name)))
                 (dolist (body bodies)
                   (multiple-value-bind (type records) (%type-of-body body)
                     (if (null records)
                         (%command-notice host "ACISIN: a body with data that clautolisp does not know left out.")
                         (%command-entity
                          host
                          (append (list (cons 0 type) (cons 100 "AcDbEntity") (cons 8 (%current-layer-name host)) (cons 100 "AcDbModelerGeometry") (cons 70 1))
                                  (clautolisp.drawing:acis-groups (if (%bricscad-p) body (clautolisp.drawing:acis-lines-as-now body)))
                                  (list (cons 290 1) (cons 2 (%region-guid)))
                                  (when (string= type "3DSOLID")
                                    (cons (cons 100 "AcDb3dSolid") (unless (%bricscad-p) (list (cons 350 "0")))))))))))))))
  tokens)

(define-cador-command "STLOUT" '%cmd-stlout)
(define-cador-command "ACISOUT" '%cmd-acisout)
(define-cador-command "ACISIN" '%cmd-acisin)
