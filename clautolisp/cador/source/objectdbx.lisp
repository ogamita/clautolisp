(in-package #:clautolisp.cador)

;;;; ObjectDBX: AxDbDocument side documents (drawing-database-api, Phase 17g).
;;;;
;;;; (vla-getinterfaceobject (vlax-get-acad-object) "ObjectDBX.AxDbDocument.24")
;;;; is how an AutoLISP program opens ANOTHER drawing without making it a
;;;; document: it walks the side drawing through ActiveX (ModelSpace, Layers,
;;;; Blocks ...), may build and SaveAs it, then releases it.
;;;;
;;;; Measured 2026-12-21 in GUI AutoCAD 2022 (fr) and GUI BricsCAD V25.2
;;;; (fr_FR), probes/sunset/probe-objectdbx.lsp, results/objectdbx-*.txt:
;;;;   - AutoCAD takes only ObjectDBX.AxDbDocument.24 (its own release);
;;;;     BricsCAD also ObjectDBX.AxDbDocument and .25;
;;;;   - a new one: Name "", an empty ModelSpace, the layer "0";
;;;;   - AddLine, Layers.Add, Layer, ObjectName, Handle work in it; SaveAs
;;;;     writes it and sets Name to the path given; FullName is "not
;;;;     available"; Open reads a drawing (Name the path), a missing file is an
;;;;     Automation error;
;;;;   - it is not a document: Documents.Count and ActiveDocument do not
;;;;     change, (ssget "_X") of the active drawing does not see its entities;
;;;;   - but VLAX-VLA-OBJECT->ENAME of one of its entities gives an ename that
;;;;     ENTGET reads (both products) -- unlike an ename of another OPEN
;;;;     document, which is a cross-document dereference.
;;;;
;;;; A side document is a cador document in every respect -- a drawing and a
;;;; document session of its own, so its COM objects switch to it through
;;;; CALL-WITH-CADOR-DOCUMENT like any other document's -- held in
;;;; CADOR-SIDE-DOCUMENTS instead of CADOR-DOCUMENTS, which is what keeps it
;;;; out of Documents, the document list and activation.

(defparameter +dbx-progid-base+ "ObjectDBX.AxDbDocument")

(defun %dbx-release-number (host)
  "The ObjectDBX release suffix of the dialect's AutoCAD: 24 for AutoCAD
2021-2024, 25 from 2025 (Autodesk's R24 / R25 database releases); NIL when
the dialect names no version."
  (declare (ignore host))
  (let* ((dialect (ignore-errors (clautolisp.autolisp-runtime:current-evaluation-dialect)))
         (version (and dialect (ignore-errors (clautolisp.autolisp-reader:autolisp-dialect-version dialect)))))
    (and (integerp version) (>= version 2000)
         (if (>= version 2025) 25 24))))

(defparameter +accmcolor-progid-base+ "AutoCAD.AcCmColor")

(defun %dbx-progid-p (host progid)
  "True when PROGID names an AxDbDocument for the dialect's product."
  (%release-progid-p host progid +dbx-progid-base+))

(defun %release-progid-p (host progid base)
  "True when PROGID is BASE for a release the dialect's product takes: BricsCAD
takes the bare name and any release suffix (.24, .25 measured); AutoCAD only
its own release's (.24 on 2022; the bare name and .25 refused)."
  (let* ((progid (string-trim " " progid))
         (base-length (length base)))
    (and (>= (length progid) base-length)
         (string-equal base progid :end2 base-length)
         (let ((suffix (subseq progid base-length)))
           (if (eq :bricscad (%current-product))
               (or (string= suffix "")
                   (and (> (length suffix) 1) (char= #\. (char suffix 0))
                        (every #'digit-char-p (subseq suffix 1))))
               (and (> (length suffix) 1) (char= #\. (char suffix 0))
                    (every #'digit-char-p (subseq suffix 1))
                    (let ((release (%dbx-release-number host)))
                      (or (null release)
                          (= release (parse-integer suffix :start 1))))))))))

(defun %automation-error (control &rest arguments)
  (apply #'clautolisp.autolisp-runtime:signal-autolisp-runtime-error
         :automation-error control arguments))

(defun %side-document-key-of-drawing (host drawing)
  (and drawing (car (rassoc drawing (cador-side-documents host)))))

(defun %new-side-document (host)
  "Register a fresh empty side drawing; return its KEY."
  (let ((key (format nil "*DBX-~D*" (incf (cador-side-document-counter host)))))
    (push (cons key (cador-prepare-document-drawing
                     host (cador-make-new-drawing host :name "")))
          (cador-side-documents host))
    key))

(defun %dbx-object (object)
  (string-equal (cador-com-object-progid object) +dbx-progid-base+))

(defun %bind-dbx-collections (host object)
  "Point OBJECT's collection properties at its own drawing's live objects."
  (call-with-cador-document
   host (cador-com-object-document-key object)
   (lambda ()
     (let ((props (cador-com-object-properties object)))
       (setf (gethash "Blocks" props) (com-object->vla (%blocks-collection host))
             (gethash "Layers" props) (com-object->vla (%layers-collection host))
             (gethash "Linetypes" props) (com-object->vla (%linetypes-collection host))
             (gethash "TextStyles" props) (com-object->vla (%textstyles-collection host))
             (gethash "Views" props) (com-object->vla (%views-collection host))
             (gethash "ModelSpace" props) (com-object->vla (%block-object host "*Model_Space"))
             (gethash "PaperSpace" props) (com-object->vla (%block-object host "*Paper_Space"))
             (gethash "Layouts" props) (com-object->vla (%layouts-collection host)))))))

(defun %dbx-open (host object args)
  "AxDbDocument.Open(Name [, Password]): read the drawing at NAME into this
side document, in place of what it held."
  (let* ((path (%require-com-string-argument args "Open"))
         (key (cador-com-object-document-key object))
         (cell (assoc key (cador-side-documents host) :test #'equal))
         (drawing (and (probe-file path)
                       (ignore-errors (clautolisp.drawing:read-drawing path)))))
    (unless drawing
      (if (eq :bricscad (%current-product))
          (%automation-error "Automation Error E_FAIL; [IAxDbDocument] function [OPEN] unspecified failure")
          (%automation-error "Automation Error. Description was not provided.")))
    (setf (cdr cell) (cador-prepare-document-drawing host drawing))
    ;; a new drawing: the old session's object and ename caches go with it
    (remhash key (cador-document-sessions host))
    (setf (gethash "Name" (cador-com-object-properties object)) (%al-string path))
    (%bind-dbx-collections host object)
    nil))

(defun %dbx-save-as (host object args)
  "AxDbDocument.SaveAs(FileName, Type): write the side drawing; Name becomes it."
  (when (rest args)
    ;; probe-side-drawings-4.lsp, -5: ac2010_dwg and acR12_dxf
    (clautolisp.autolisp-runtime:report-vendor-crash "SaveAs" "an ObjectDBX drawing and a type" :autocad "AutoCAD 2022 hangs"))
  (let* ((path (%require-com-string-argument args "SaveAs"))
         (drawing (cdr (assoc (cador-com-object-document-key object)
                              (cador-side-documents host) :test #'equal))))
    (handler-case (apply #'cador-save-drawing host drawing path (%save-as-type args path))
      (error (condition)
        (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
         :com-save-failed "SaveAs could not write ~A: ~A." path condition)))
    (setf (gethash "Name" (cador-com-object-properties object)) (%al-string path))
    nil))

(defun cador-get-interface-object (host object args)
  "Application.GetInterfaceObject(ProgID): an AxDbDocument for the dialect's
ObjectDBX ProgIDs, an AcCmColor for its AutoCAD.AcCmColor ones; any other ProgID
is an Automation error."
  (declare (ignore object))
  (let ((progid (%require-com-string-argument args "GetInterfaceObject")))
    (when (%release-progid-p host progid +accmcolor-progid-base+)
      ;; a new one is ByLayer (BricsCAD V25 / V27, probe-activex-step1b.lsp)
      (let ((color (%make-accmcolor host)))
        (%accmcolor-set-index color 256)
        (return-from cador-get-interface-object (com-object->vla color))))
    (unless (%dbx-progid-p host progid)
      (if (eq :bricscad (%current-product))
          (%automation-error "Automation Error E_FAIL; [IAcadApplication] function [GETINTERFACEOBJECT] unspecified failure")
          (%automation-error "Automation Error. Problem in loading application")))
    (%side-document-vla host (%new-side-document host) "")))

(defun %side-document-vla (host key name)
  "A new AxDbDocument for the side document KEY, whose Name is NAME."
  (let* ((dbx (make-cador-com-object :progid +dbx-progid-base+ :document-key key))
         (props (cador-com-object-properties dbx))
         (methods (cador-com-object-methods dbx)))
    (%register-cador-com-object host dbx)
    (setf (gethash "Name" props) (%al-string name)
          (gethash "Application" props) (%application-vla host)
          (gethash "Open" methods) #'%dbx-open
          (gethash "SaveAs" methods) #'%dbx-save-as
          (gethash "Save" methods) '%dbx-save
          (gethash "DxfOut" methods) '%dbx-dxf-out
          (gethash "DxfIn" methods) '%dbx-dxf-in)
    ;; AutoCAD 2022: an error, probe-side-drawings-3.lsp
    (when (eq :autocad (%current-product)) (remhash "Application" props))
    (%bind-dbx-collections host dbx)
    (com-object->vla dbx)))

;;; The insert reactor's events. Measured 2026-12-23 on BricsCAD V25.2 / V27.1
;;; (probe-activex-step1b.lsp): only the insertion of a FILE gives them, by
;;; INSERT or InsertBlock, not that of a block the drawing has.

(defun %call-with-insert-events (host source path block-name function)
  "Call FUNCTION, which defines BLOCK-NAME from the drawing SOURCE read from PATH,
between beginInsert, with (DATABASE BLOCK-NAME SOURCE-DATABASE), and otherInsert and
endInsert. The source's object lives only until the last event."
  (let ((document (ignore-errors (current-document))))
    (if (not (and document (%reactors-listen-p document :insert)))
        (funcall function)
        (let* ((key (format nil "*INSERT-~D*" (incf (cador-side-document-counter host))))
               (database (%database-argument host document t))
               (side nil))
          (push (cons key source) (cador-side-documents host))
          (unwind-protect
               (progn
                 (setf side (%side-document-vla host key (namestring path)))
                 (%signal-reaction :insert :vlr-begininsert database
                                   (%al-string block-name) side)
                 (multiple-value-prog1 (funcall function)
                   (%signal-reaction :insert :vlr-otherinsert database side)
                   (%signal-reaction :insert :vlr-endinsert database)))
            (when side
              (setf (cador-com-object-released-p
                     (resolve-vla-object host side 'insert)) t))
            (setf (cador-side-documents host)
                  (remove key (cador-side-documents host) :key #'car :test #'equal))
            (remhash key (cador-document-sessions host)))))))

;;; ENTGET reads a side document's entity through its ename (both products).
(defmethod host-entget :around ((host cador) ename &optional applist)
  (declare (ignore applist))
  (let ((key (and (typep ename 'clautolisp.autolisp-runtime:autolisp-ename)
                  (%side-document-key-of-drawing
                   host (clautolisp.autolisp-runtime:autolisp-ename-document ename)))))
    (if key
        (call-with-cador-document host key #'call-next-method)
        (call-next-method))))

;;; Releasing the AxDbDocument drops its side drawing.
(defmethod host-vlax-release-object :after ((host cador) vla)
  (let ((object (ignore-errors
                 (gethash (clautolisp.autolisp-runtime:autolisp-vla-object-value vla)
                          (cador-com-objects host)))))
    (when (and object (%dbx-object object))
      (let ((key (cador-com-object-document-key object)))
        (setf (cador-side-documents host)
              (remove key (cador-side-documents host) :key #'car :test #'equal))
        (remhash key (cador-document-sessions host))))))

;;; VLAX-VLA-OBJECT->ENAME of a side document's entity names it IN that
;;; drawing (the ename's document), so ENTGET above can read it.
(defmethod host-vlax-vla-object->ename :around ((host cador) vla)
  (let* ((object (ignore-errors
                  (gethash (clautolisp.autolisp-runtime:autolisp-vla-object-value vla)
                           (cador-com-objects host))))
         (key (and object (cador-com-object-document-key object))))
    (if (and key (assoc key (cador-side-documents host) :test #'equal))
        (call-with-cador-document host key #'call-next-method)
        (call-next-method))))
