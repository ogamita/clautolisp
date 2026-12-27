(in-package #:clautolisp.cador.tests)

;;;; insert-file-tests.lisp -- blocks from drawing files, external references.

(in-suite cador-suite)

(defun %if-write-part (path &rest entities)
  "Write to PATH a drawing with a line on the layer Walls, an attribute definition, and
ENTITIES. Its base point is 1,1."
  (let ((drawing (clautolisp.drawing:make-drawing)))
    (dolist (entity (list* '((0 . "LINE") (8 . "Walls") (10 1d0 1d0 0d0) (11 4d0 1d0 0d0))
                           '((0 . "ATTDEF") (8 . "0") (10 2d0 3d0 0d0) (40 . 1d0)
                             (1 . "first") (3 . "What?") (2 . "TAG") (70 . 0))
                           entities))
      (clautolisp.drawing:add-entity drawing (copy-tree entity)))
    (clautolisp.drawing:add-table-record
     drawing (clautolisp.drawing:make-symbol-table-record
              :kind :layer :name "Walls" :data '((0 . "LAYER") (2 . "Walls") (70 . 0) (62 . 3))))
    (clautolisp.drawing:ensure-drawing-variable drawing "INSBASE" :kind :point
                                                                  :value '(1d0 1d0 0d0))
    (clautolisp.drawing:write-drawing drawing path :format :dxf-ascii)))

(defmacro %with-part ((directory path) &body body)
  "BODY with the drawing file PATH, part.v1.dxf, alone in DIRECTORY."
  `(let* ((,directory (%log-temp-directory))
          (,path (concatenate 'string ,directory "part.v1.dxf")))
     (unwind-protect
          (progn (ensure-directories-exist ,directory)
                 (%if-write-part ,path)
                 ,@body)
       (uiop:delete-directory-tree (uiop:ensure-directory-pathname ,directory)
                                   :validate t :if-does-not-exist :ignore))))

(defun %if-entities (mock kind)
  "The groups of the entities KIND of MOCK, oldest first."
  (let ((entities '()))
    (clautolisp.drawing:map-entities
     (lambda (entity)
       (when (eq kind (clautolisp.drawing:entity-kind entity))
         (push (clautolisp.drawing:entity-dxf entity) entities)))
     (cador-active-drawing mock))
    (nreverse entities)))

(defun %if-insert (mock code)
  "The group CODE of the last INSERT of MOCK."
  (%ct-group (first (last (%if-entities mock :insert))) code))

(defun %if-block-entities (mock name)
  (clautolisp.drawing:block-entities (cador-active-drawing mock) name))

(defun %if-block-types (mock name)
  (mapcar #'clautolisp.drawing:entity-kind (%if-block-entities mock name)))

(defun %if-command (mock &rest tokens)
  (clautolisp.autolisp-host:host-command mock tokens))

(test insert-reads-a-drawing-file
  (%with-part (directory path)
    ;; the path; as Windows writes it; with another name
    (loop for (answer name)
            in (list (list path "part.v1")
                     (list (substitute #\\ #\/ path) "part.v1")
                     (list (concatenate 'string "Mine=" path) "Mine"))
          for mock = (%ct-run (list "_.-INSERT" answer "5,5" "2" "2" "0" ""))
          for table = (host-tblsearch mock "BLOCK" name)
          do (is (equal name (%if-insert mock 2)) "~A" answer)
             (is (%ct-near '(5d0 5d0) (%if-insert mock 10)))
             (is (equal '(:line :attdef) (%if-block-types mock name)))
             (is (cador-find-table-record mock :layer "Walls"))
             ;; its base point is the origin of the block
             (is (equal "BLOCK" (autolisp-string-value (%ct-group table 0))))
             (is (eql 2 (%ct-group table 70)))
             (is (%ct-near '(0d0 0d0) (%ct-group table 10)))
             (is (%ct-near '(3d0 0d0) (%ct-group (clautolisp.drawing:entity-dxf
                                                  (first (%if-block-entities mock name)))
                                                 11))))))

(test insert-finds-a-file-in-the-support-path
  (%with-part (directory path)
    (let ((saved (clautolisp.autolisp-runtime:autolisp-support-paths)))
      (unwind-protect
           (progn
             (clautolisp.autolisp-runtime:set-autolisp-support-paths (list directory))
             (let ((mock (%ct-run '("_.-INSERT" "part.v1.dxf" "5,5" "" "" "" ""))))
               (is (equal "part.v1" (%if-insert mock 2)))
               (is (equal '(:line :attdef) (%if-block-types mock "part.v1"))))
             ;; without an extension, only a DWG
             (is (null (%if-block-types (%ct-run '("_.-INSERT" "part.v1" "5,5" "" "" ""))
                                        "part.v1"))))
        (clautolisp.autolisp-runtime:set-autolisp-support-paths saved)))))

(test insert-reads-a-file-again-when-asked
  (%with-part (directory path)
    (let ((mock (%ct-run (list "_.-INSERT" path "5,5" "" "" "" ""))))
      (%if-write-part path '((0 . "POINT") (8 . "0") (10 0d0 0d0 0d0)))
      ;; the block that is there
      (%if-command mock "_.-INSERT" path "6,5" "" "" "" "")
      (is (equal '(:line :attdef) (%if-block-types mock "part.v1")))
      (is (= 2 (length (%if-entities mock :insert))))
      ;; NAME= and a cancelled insertion: the block alone
      (%if-command mock "_.-INSERT" (concatenate 'string "part.v1=" path))
      (is (equal '(:line :attdef :point) (%if-block-types mock "part.v1")))
      (is (= 2 (length (%if-entities mock :insert)))))))

(test insert-asks-for-the-attributes
  (%with-part (directory path)
    (loop for (answers text lines)
            in '((("typed") "typed" 1) (("") "first" 1) (() "first" 1)
                 (("typed" "_.LINE" "0,0" "1,0" "") "typed" 2))
          for mock = (%ct-run (list* "_.-INSERT" path "5,5" "2" "2" "0" answers))
          for (attribute . more) = (%if-entities mock :attrib)
          do (is (null more))
             (is (= lines (length (%if-entities mock :line)))) ; one is in the block
             (is (equal text (%ct-group attribute 1)))
             ;; twice (1 2), from (5 5)
             (is (%ct-near '(7d0 9d0) (%ct-group attribute 10))))))

(test insert-converts-the-units
  (%with-part (directory path)
    (let ((drawing (clautolisp.drawing:read-drawing path)))
      (clautolisp.drawing:ensure-drawing-variable drawing "INSUNITS" :kind :integer)
      (clautolisp.drawing:set-drawing-variable drawing "INSUNITS" 4 :force t)
      (clautolisp.drawing:write-drawing drawing path :format :dxf-ascii))
    ;; 0.001 and 0.0393701: AutoCAD 2022, 2026-12-22
    (loop for (units factor) in '((6 1d-3) (1 0.0393700787d0) (4 1d0))
          for mock = (make-cador)
          do (cador-set-sysvar mock "INSUNITS" units)
             (%if-command mock "_.-INSERT" path "5,5" "2" "3" "0" "")
             (is (%ct-near (* 2 factor) (%if-insert mock 41)))
             (is (%ct-near (* 3 factor) (%if-insert mock 42)))
             ;; the block knows its units
             (%if-command mock "_.-INSERT" "part.v1" "6,5" "" "" "0" "")
             (is (%ct-near factor (%if-insert mock 41))))))

(test insert-says-that-a-file-is-missing
  (let ((mock (%ct-run '("_.-INSERT" "/no/such/part" "5,5" "" "" "" ""))))
    (is (null (%ct-types mock)))
    (is (search "/no/such/part" (get-output-stream-string (cador-prompt-output mock)))))
  ;; a file that is not a drawing
  (%with-part (directory path)
    (with-open-file (out path :direction :output :if-exists :supersede)
      (write-line "nothing" out))
    (is (null (%ct-types (%ct-run (list "_.-INSERT" path "5,5" "" "" "" "")))))))

(defun %if-space (mock)
  (host-vlax-get-property mock (%tv-active-document mock) "ModelSpace"))

(test insertblock-takes-a-drawing-file
  (%with-part (directory path)
    (let* ((mock (make-cador))
           (insert (host-vlax-invoke-method mock (%if-space mock) "InsertBlock"
                                            (list '(10d0 20d0 0d0) path 1d0 1d0 1d0 0d0)))
           (attribute (first (host-vlax-invoke-method mock insert "GetAttributes" '()))))
      (is (equal "part.v1"
                 (autolisp-string-value (host-vlax-get-property mock insert "Name"))))
      (is (equal "first" (autolisp-string-value
                          (host-vlax-get-property mock attribute "TextString"))))
      ;; from the base point of the block
      (is (%ct-near '(11d0 22d0 0d0)
                    (host-vlax-get-property mock attribute "InsertionPoint"))))
    (fiveam:signals autolisp-runtime-error
      (host-vlax-invoke-method (make-cador) (%if-space (make-cador)) "InsertBlock"
                               (list '(0d0 0d0 0d0) "/no/such.dwg" 1d0 1d0 1d0 0d0)))))

(test a-reference-is-in-a-file-by-its-path-alone
  ;; what it loaded is not written; it is loaded again when the file is opened
  (%with-part (directory path)
    (let ((mock (make-cador)) (file (concatenate 'string directory "whole.dxf")))
      (host-vlax-invoke-method mock (%if-space mock) "AttachExternalReference"
                               (list path "Other" '(0d0 0d0 0d0) 1d0 1d0 1d0 0d0 nil))
      (flet ((inside (drawing) (length (clautolisp.drawing:block-entities drawing "Other"))))
        (let ((count (inside (cador-active-drawing mock))))
          (is (plusp count))
          (clautolisp.cador::cador-save-drawing mock (cador-active-drawing mock) file :format :dxf-ascii)
          (is (eql count (inside (cador-active-drawing mock))))
          (is (eql 0 (inside (clautolisp.drawing:read-drawing file))))
          (let ((other (make-cador)))
            (clautolisp.autolisp-host:host-open-startup-drawing other file)
            (is (eql count (inside (cador-active-drawing other))))))))))

(test an-external-reference-is-attached
  (%with-part (directory path)
    (let* ((mock (make-cador))
           (space (%if-space mock)))
      (flet ((attach (name overlay)
               (host-vlax-invoke-method
                mock space "AttachExternalReference"
                (list path name '(1d0 2d0 0d0) 1d0 1d0 1d0 0.5d0 overlay))))
        (is (equal "Other" (autolisp-string-value
                            (host-vlax-get-property mock (attach "Other" nil) "Name"))))
        (attach "Other" nil)
        (attach "Over" -1))
      (is (= 3 (length (%if-entities mock :insert))))
      (let* ((drawing (cador-active-drawing mock))
             (header (clautolisp.drawing:find-block drawing "Other")))
        (is (eql 36 (%ct-group header 70)))
        (is (equal '(1d0 1d0 0d0) (%ct-group header 10)))
        (is (equal path (%ct-group header 1)))
        (is (eql 44 (%ct-group (clautolisp.drawing:find-block drawing "Over") 70)))
        ;; and is one in a file
        (let ((file (concatenate 'string directory "whole.dxf")))
          (clautolisp.drawing:write-drawing drawing file :format :dxf-ascii)
          (let ((read (clautolisp.drawing:find-block
                       (clautolisp.drawing:read-drawing file) "Other")))
            (is (logtest 4 (%ct-group read 70)))
            (is (equal path (%ct-group read 1))))))
      ;; the name of a block that is something else
      (%if-command mock "_.-INSERT" path "5,5" "" "" "" "")
      (fiveam:signals autolisp-runtime-error
        (host-vlax-invoke-method mock space "AttachExternalReference"
                                 (list path "" '(0d0 0d0 0d0) 1d0 1d0 1d0 0d0 nil))))))

;;; XOPEN: open the referenced drawing of an xref as a new document.

(test xopen-opens-the-referenced-drawing-of-an-xref
  (%with-part (directory path)
    (let* ((mock (%ct-run (list "_.-XREF" "_A" path "5,5" "" "" "" "")))
           (name (first (clautolisp.cador::%reference-names mock)))
           (before (length (cador-documents mock))))
      ;; the reference attached and is an external reference
      (is (stringp name))
      (is (clautolisp.cador::%external-reference-p mock name))
      ;; XOPEN it (by name -- the clautolisp scripting convenience)
      (%if-command mock "XOPEN" name)
      ;; a new document opened
      (is (= (1+ before) (length (cador-documents mock))))
      ;; and it is the referenced drawing: its LINE is there
      (let ((opened (cdr (first (last (cador-documents mock)))))
            (kinds '()))
        (clautolisp.drawing:map-entities
         (lambda (e) (push (clautolisp.drawing:entity-kind e) kinds))
         opened)
        (is (member :line kinds))))))

(test xopen-of-a-non-reference-opens-nothing-without-error
  ;; A name that is not a loaded reference opens no document and raises no
  ;; AutoLISP error (a "; cador:" notice, the spec's no-op channel).
  (let* ((mock (make-cador))
         (before (length (cador-documents mock))))
    (%if-command mock "XOPEN" "no-such-xref")
    (is (= before (length (cador-documents mock))))))

;;; Resolution and notification of missing external-reference files.

(test an-external-reference-reports-its-resolution-status
  ;; -XREF ? derives its status (no new state): Loaded when read in and inserted,
  ;; Unloaded when the user unloaded it but the file is still there, Not Found
  ;; when the file cannot be resolved.
  (%with-part (directory path)
    (let* ((mock (%ct-run (list "_.-XREF" "_A" path "5,5" "" "" "" "")))
           (name (first (clautolisp.cador::%reference-names mock))))
      (is (stringp name))
      ;; attached and inserted
      (is (string= "Loaded" (clautolisp.cador::%reference-status mock name)))
      ;; the user unloads it, but the file is still there
      (%if-command mock "_.-XREF" "_U" name)
      (is (string= "Unloaded" (clautolisp.cador::%reference-status mock name)))
      ;; the file disappears, and reload cannot find it
      (delete-file path)
      (%if-command mock "_.-XREF" "_R" name)
      (is (string= "Not Found" (clautolisp.cador::%reference-status mock name))))))

(test a-missing-xref-file-is-reported-and-listed-as-not-found
  ;; Reload of a vanished file prints a resolution notice and keeps the reference,
  ;; which -XREF ? then lists in its Status column as Not Found.
  (%with-part (directory path)
    (let* ((mock (%ct-run (list "_.-XREF" "_A" path "5,5" "" "" "" "")))
           (name (first (clautolisp.cador::%reference-names mock))))
      ;; drain the attach echo, then make the file vanish and reload
      (get-output-stream-string (cador-prompt-output mock))
      (delete-file path)
      (%if-command mock "_.-XREF" "_R" name)
      (is (search "cannot find the external reference file"
                  (get-output-stream-string (cador-prompt-output mock))))
      ;; -XREF ? still lists the reference, with the Status column, Not Found
      (%if-command mock "_.-XREF" "?" "*")
      (let ((listing (get-output-stream-string (cador-prompt-output mock))))
        (is (search "Status" listing))
        (is (search "Not Found" listing))))))

(defun %if-build-parent-referencing (parent-path child-path)
  "Write to PARENT-PATH a drawing that externally references the part at CHILD-PATH,
so attaching PARENT-PATH brings the child in as a nested reference."
  (let ((builder (make-cador)))
    (%if-command builder "_.-XREF" "_A" child-path "0,0" "" "" "" "")
    (clautolisp.cador::cador-save-drawing builder (cador-active-drawing builder)
                                          parent-path :format :dxf-ascii)))

(test a-nested-reference-is-orphaned-when-its-parent-cannot-be-resolved
  ;; -XREF ? reports a nested reference whose parent reference is Not Found as
  ;; Orphaned and keeps it listed (the parent is recorded at splice time, so the
  ;; status survives the parent becoming unresolvable). It is Loaded again once the
  ;; parent is restored.
  (let* ((directory (%log-temp-directory))
         (bpath (concatenate 'string directory "b.dxf"))
         (apath (concatenate 'string directory "a.dxf")))
    (unwind-protect
         (progn
           (ensure-directories-exist directory)
           (%if-write-part bpath)
           (%if-build-parent-referencing apath bpath)
           ;; attach A, which brings B in as a nested reference
           (let ((mock (%ct-run (list "_.-XREF" "_A" apath "0,0" "" "" "" ""))))
             (is (string= "Loaded" (clautolisp.cador::%reference-status mock "a")))
             (is (string= "Loaded" (clautolisp.cador::%reference-status mock "b")))
             (is (not (clautolisp.cador::%nested-reference-p mock "a")))
             (is (clautolisp.cador::%nested-reference-p mock "b"))
             ;; A's file vanishes; reload cannot resolve it
             (delete-file apath)
             (%if-command mock "_.-XREF" "_R" "a")
             (is (string= "Not Found" (clautolisp.cador::%reference-status mock "a")))
             ;; B survives, Orphaned, and -XREF ? lists it so
             (is (member "b" (clautolisp.cador::%reference-names mock) :test #'string-equal))
             (is (string= "Orphaned" (clautolisp.cador::%reference-status mock "b")))
             (get-output-stream-string (cador-prompt-output mock))
             (%if-command mock "_.-XREF" "?" "*")
             (let ((listing (get-output-stream-string (cador-prompt-output mock))))
               (is (search "Orphaned" listing)))
             ;; the parent is restored: B is Loaded again, no longer Orphaned
             (%if-build-parent-referencing apath bpath)
             (%if-command mock "_.-XREF" "_R" "a")
             (is (string= "Loaded" (clautolisp.cador::%reference-status mock "a")))
             (is (string= "Loaded" (clautolisp.cador::%reference-status mock "b")))))
      (uiop:delete-directory-tree (uiop:ensure-directory-pathname directory)
                                  :validate t :if-does-not-exist :ignore))))
