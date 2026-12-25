(in-package #:clautolisp.autolisp-builtins-core)

;;;; LAYERSTATE-... of AutoCAD, most of which BricsCAD V26 has too, and VL-LAYERSTATES-... of BricsCAD. Measured on BricsCAD
;;;; V26 (macOS), 2026-12-25: probes/sunset/probe-layer-states.lsp, -2.lsp and -3.lsp; AutoCAD's from its documentation.

(defun %layer-state-string (object operator-name)
  (autolisp-string-value (require-string object operator-name)))

(defun %layer-state (operation &rest arguments)
  (apply #'clautolisp.autolisp-host:host-layer-state (current-evaluation-host) operation arguments))

(defun %layer-state-truth (value) (and value (autolisp-true)))

(defun %layer-state-viewport (object operator-name)
  "OBJECT, a viewport or nil."
  (when object
    (unless (typep object 'autolisp-ename)
      (signal-builtin-argument-error :invalid-ename operator-name "~A expects a viewport, got ~S." operator-name object))
    object))

(defun %layer-state-integer (object operator-name) (and object (require-int32 object operator-name)))

(defmacro %define-layer-state-functions (&rest definitions)
  "((NAMES LAMBDA-LIST BODY...) ...): BODY for each of the operators NAMES, whose name is OPERATOR in it."
  `(progn
     ,@(loop for (names lambda-list . body) in definitions
             append (loop for name in names
                          collect `(defun ,(intern (concatenate 'string "BUILTIN-" name)) ,lambda-list
                                     (let ((operator ,name)) (declare (ignorable operator)) ,@body))))))

(%define-layer-state-functions
 (("VL-LAYERSTATES-LIST") () (mapcar #'make-autolisp-string (%layer-state :names nil)))
 (("LAYERSTATE-GETNAMES") (&optional hidden references)
  ;; no state of a reference is here
  (declare (ignore references))
  (mapcar #'make-autolisp-string (%layer-state :names (and hidden t))))
 (("VL-LAYERSTATES-HAS" "LAYERSTATE-HAS") (name)
  (%layer-state-truth (%layer-state :has (%layer-state-string name operator))))
 (("VL-LAYERSTATES-DELETE" "LAYERSTATE-DELETE") (name)
  (%layer-state-truth (%layer-state :delete (%layer-state-string name operator))))
 (("VL-LAYERSTATES-RENAME" "LAYERSTATE-RENAME") (name new)
  (%layer-state-truth (%layer-state :rename (%layer-state-string name operator) (%layer-state-string new operator))))
 ;; one that is there stays
 (("VL-LAYERSTATES-SAVE") (name &optional mask viewport)
  (%layer-state-truth (%layer-state :save (%layer-state-string name operator) (%layer-state-integer mask operator)
                                    (%layer-state-viewport viewport operator) nil)))
 ;; one that is there is replaced
 (("LAYERSTATE-SAVE") (name mask viewport)
  (let ((name (%layer-state-string name operator)) (viewport (%layer-state-viewport viewport operator)))
    (when (null mask) (%divergence "layer-state" operator "nil for the mask" "nothing is saved" "everything is saved"))
    (when (or mask (%bricscad-product-p))
      (%layer-state-truth (%layer-state :save name (%layer-state-integer mask operator) viewport t)))))
 ;; the mask of the state itself does not count
 (("VL-LAYERSTATES-RESTORE") (name &optional mask viewport flags)
  (%layer-state-truth (%layer-state :restore (%layer-state-string name operator) (%layer-state-integer mask operator)
                                    (%layer-state-viewport viewport operator) (%layer-state-integer flags operator))))
 (("LAYERSTATE-RESTORE") (name &optional viewport flags)
  (%layer-state-truth (%layer-state :restore-as-saved (%layer-state-string name operator)
                                    (%layer-state-viewport viewport operator) (%layer-state-integer flags operator))))
 (("VL-LAYERSTATES-GETPROPERTYMASK") (name) (%layer-state :mask (%layer-state-string name operator)))
 (("VL-LAYERSTATES-SETPROPERTYMASK") (name mask)
  (%layer-state-truth (%layer-state :put-mask (%layer-state-string name operator) (require-int32 mask operator))))
 (("VL-LAYERSTATES-GETDESCRIPTION") (name)
  (let ((text (%layer-state :description (%layer-state-string name operator)))) (and text (make-autolisp-string text))))
 (("VL-LAYERSTATES-SETDESCRIPTION") (name text)
  (%layer-state-truth (%layer-state :put-description (%layer-state-string name operator) (%layer-state-string text operator))))
 (("LAYERSTATE-GETLASTRESTORED") () (let ((name (%layer-state :last))) (and name (make-autolisp-string name))))
 (("LAYERSTATE-GETLAYERS") (name) (mapcar #'make-autolisp-string (%layer-state :layers (%layer-state-string name operator))))
 (("LAYERSTATE-REMOVELAYERS") (name layer &rest layers)
  (let ((name (%layer-state-string name operator)) (listp (and (consp layer) (null layers))))
    (if listp
        (%divergence "layer-state" operator "the layers in a list" "it is an error" "they are taken out")
        (%divergence "layer-state" operator "the layers as strings" "they are taken out" "it is an error"))
    (if (%bricscad-product-p)
        (unless listp
          (signal-builtin-argument-error :invalid-list-argument operator "~A expects a list of layers, got ~S." operator layer))
        (when listp (require-string layer operator)))
    (%layer-state-truth
     (%layer-state :remove-layers name
                   (mapcar (lambda (layer) (%layer-state-string layer operator)) (if listp layer (cons layer layers)))))))
 (("LAYERSTATE-ADDLAYERS") (name &rest layers)
  (%layer-state-truth
   (%layer-state :add-layers (%layer-state-string name operator)
                 (mapcar (lambda (layer)
                           (destructuring-bind (&optional name flags color ltype weight style)
                               (require-proper-list layer operator)
                             (list (%layer-state-string name operator) (%layer-state-integer flags operator)
                                   (and (consp color) (cons (car color) (%vplayer-text (cdr color))))
                                   (and ltype (%layer-state-string ltype operator)) (%layer-state-integer weight operator)
                                   (and style (%layer-state-string style operator)))))
                         layers))))
 (("LAYERSTATE-COMPARE") (name) (mapcar #'make-autolisp-string (%layer-state :compare (%layer-state-string name operator))))
 (("LAYERSTATE-EXPORT") (name path)
  (%layer-state-truth (%layer-state :export (%layer-state-string name operator) (%layer-state-string path operator))))
 (("LAYERSTATE-IMPORT") (path)
  (let ((done (%layer-state :import (%layer-state-string path operator))))
    (when (eq :no-file done)
      (%divergence "layer-state" operator "a file that cannot be read" "nil" "it is an error")
      (when (%bricscad-product-p)
        (signal-builtin-argument-error :invalid-string-argument operator "~A cannot read the file ~A."
                                       operator (autolisp-string-value path))))
    (%layer-state-truth (eq t done))))
 ;; the documentation has the file first; AutoCAD 2022 has it last (probe-autocad-leftovers.lsp)
 (("LAYERSTATE-IMPORTFROMDB") (first second)
  (%divergence "layer-state" operator "a drawing and the name of a state" "the name is first; a file that is not there is an error"
               "it is always an error; the file is first here")
  (let* ((file (if (%bricscad-product-p) first second)) (name (if (%bricscad-product-p) second first))
         (done (%layer-state :import-from-drawing (%layer-state-string file operator) (%layer-state-string name operator))))
    (when (and (eq :no-file done) (not (%bricscad-product-p)))
      (signal-builtin-argument-error :invalid-string-argument operator "~A cannot read the file ~A." operator (autolisp-string-value file)))
    (%layer-state-truth (eq t done)))))
