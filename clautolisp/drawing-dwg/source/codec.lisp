(in-package #:clautolisp.drawing.dwg)

;;;; The :dwg codec (Phase 17e).
;;;;
;;;; DWG <-> drawing via libredwg + the Phase-17c DXF codec as the
;;;; in-process interchange. Registered with clautolisp.drawing on load.

;;; LibreDWG 0.15 does not give the last group of a MESH, the number of the overrides of its sides.
(defun %complete-meshes (drawing)
  (map-entities (lambda (entity)
                  (let* ((data (entity-handle-data entity)) (creases (position 95 data :key #'car :from-end t)))
                    (when (and (equal "MESH" (cdr (assoc 0 data))) creases)
                      (let ((end (or (position 140 data :key #'car :from-end t) creases)))
                        (unless (eql 90 (car (nth (1+ end) data)))
                          (setf (entity-handle-data entity) (append (subseq data 0 (1+ end)) (list (cons 90 0)) (nthcdr (1+ end) data))))))))
                drawing))

(defun dwg-read-drawing (source)
  "Read the DWG file SOURCE into a DRAWING: libredwg converts it to DXF
in a temp file, which the DXF codec parses. DRAWING-FORMAT is set to
:dwg."
  (ensure-shim-loaded)
  (uiop:with-temporary-file (:pathname dxf :type "dxf")
    (let ((rc (%dwg-to-dxf (uiop:native-namestring (truename source))
                           (uiop:native-namestring dxf))))
      (when (>= rc +dwg-err-critical+)
        (error 'drawing-error
               :format-control "libredwg failed to read ~S: ~A (code ~D)"
               :format-arguments (list source (dwg-error-text rc) rc)))
      (let ((drawing (let ((*dxf-carets* :lines)) (dxf-read-drawing dxf))))
        (%complete-meshes drawing)
        (setf (drawing-format drawing) :dwg
              (drawing-path drawing) (or (ignore-errors (truename source))
                                         (pathname source)))
        drawing))))

;;; LibreDWG 0.15 takes a section plane of a DXF file without its name and its settings and puts its back points over its
;;; line, and has no writer of its settings: AutoCAD would get something else. They stay out, which is said. The content of a
;;; table, which it does not read either, is in the table already, and AutoCAD makes such an object again when it saves.
;;;
;;; It knows some kinds of the objects by which AutoCAD keeps things associated (parametric constraints, associative arrays,
;;; dimensions of a surface): of a network that has lost some, AutoCAD refuses the whole file (2026-12-27). So all stay out;
;;; the entities themselves are there. The DIMASSOC of an ordinary dimension is no part of it.

(defparameter *types-without-dwg*
  '("SECTIONOBJECT" "SECTION_MANAGER" "SECTION_SETTINGS" "TABLECONTENT" "TABLEGEOMETRY" "ACDBASSOC*" "ACDBPERSSUBENTMANAGER")
  "The types that LibreDWG does not bring from a DXF file to a DWG file; a * at the end stands for all that begin so.")

(defun %say-what-is-lost (drawing)
  (let ((planes 0) (actions 0) (surfaces 0) (values 0))
    (map-entities (lambda (entity)
                    (let ((type (cdr (assoc 0 (entity-handle-data entity)))))
                      (cond ((equalp "SECTIONOBJECT" type) (incf planes))
                            ((equalp "VLO-VL" type) (incf values))
                            ((member type *surfaces-without-dwg* :test #'equalp) (incf surfaces))
                            ;; not the networks and the dependencies that serve them
                            ((and (stringp type) (type-listed-p type '("ACDBASSOC*")) (search "ACTIONBODY" (string-upcase type)))
                             (incf actions)))))
                  drawing)
    (when (plusp planes)
      (format *error-output* "~&; warning: the DWG file is written without ~D section plane~:P: LibreDWG cannot write ~:*~[~;it~:;them~]; a DXF file has ~:*~[~;it~:;them~].~%"
              planes))
    (when (plusp values)
      (format *error-output* "~&; warning: the DWG file is written without ~D value~:P of VLAX-LDATA-PUT: LibreDWG cannot write ~:*~[~;it~:;them~]; a DXF file has ~:*~[~;it~:;them~].~%"
              values))
    (when (plusp surfaces)
      (format *error-output* "~&; warning: ~D surface~:P ~:*~[~;is a body~:;are bodies~] in the DWG file: LibreDWG cannot write ~:*~[~;it as a surface~:;them as surfaces~]; a DXF file has ~:*~[~;it~:;them~].~%"
              surfaces))
    (when (plusp actions)
      (format *error-output* "~&; warning: the DWG file is written without ~D associative action~:P (constraints, associative arrays, dimensions of surfaces): LibreDWG cannot write ~:*~[~;it~:;them~]; the entities are there, and a DXF file has ~:*~[~;it~:;them~].~%"
              actions))))

(defun dwg-write-drawing (drawing destination &key version)
  "Write DRAWING to the DWG file DESTINATION: the DXF codec emits a temp DXF
which libredwg converts to DWG. VERSION (a $ACADVER keyword such as :ac1032)
is stamped into the temp DXF's $ACADVER; libredwg's DXF importer reads it and
its DWG writer emits that version. NIL uses the drawing's own version.

The DWG version thus follows the DXF $ACADVER through libredwg — the shim
(clal_dxf_to_dwg) takes no explicit version argument. If a build of libredwg
does not honour $ACADVER on conversion, the DWG version falls back to
libredwg's default; the requested version is still recorded on the drawing."
  (ensure-shim-loaded)
  (%say-what-is-lost drawing)
  ;; libredwg's dwg_write_file errors (IOERROR) if the target already
  ;; exists; WRITE-DRAWING's contract is to overwrite, so clear it.
  (when (probe-file destination)
    (delete-file destination))
  (uiop:with-temporary-file (:pathname dxf :type "dxf")
    (let ((*dxf-carets* :lines) (*dxf-defaults-written* t) (*dxf-types-left-out* *types-without-dwg*)
          (*dxf-surfaces-as-bodies* t))
      (dxf-write-drawing drawing dxf :version (or version (drawing-version drawing))))
    (let ((rc (%dxf-to-dwg (uiop:native-namestring dxf)
                           (uiop:native-namestring destination))))
      (when (>= rc +dwg-err-critical+)
        (error 'drawing-error
               :format-control "libredwg failed to write ~S from the DXF this ~
drawing produced: ~A (code ~D)"
               :format-arguments (list destination (dwg-error-text rc) rc)))
      drawing)))

(register-drawing-codec :dwg
                        :reader #'dwg-read-drawing
                        :writer #'dwg-write-drawing)
