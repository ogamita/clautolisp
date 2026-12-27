;;;; viewport-members.lisp -- the ActiveX members of a viewport of a layout that show the grid, the snap, a visual style or a
;;;; view. Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-viewport-members.lsp, -2.lsp and -3.lsp.

(in-package #:clautolisp.cador)

;;; --- What a viewport of a layout has besides ------------------------------------------------------------------------------

(defun %viewport-distances (code method)
  "(values GETTER SETTER): the methods of the two distances of the snap (14) or of the grid (15)."
  (values
   (lambda (host entity)
     (declare (ignore host))
     (let ((pair (%group (entity-handle-data entity) code '(0 0)))) (list (%num (first pair)) (%num (second pair)))))
   (lambda (host entity x y)
     (declare (ignore host))
     (let* ((x (%real-value x method)) (y (%real-value y method)) (data (entity-handle-data entity))
            (grid (eql code 15)) (refused (some (if grid #'minusp (lambda (distance) (<= distance 0))) (list x y))))
       (when refused
         (%report-member (format nil "~A of ~:[no distance~;a negative distance~]" method grid) "an error"
                         (if grid "it is taken" "nothing is done"))
         (unless (%bricscad-p) (%invalid-argument method "distance")))
       (if (and refused (not grid)) nil (%change-entity entity (%put-group data code (list x y 0.0d0))))))))

(defun %viewport-shows-numbers-p ()
  "BricsCAD V25 gives 0 for every visual style, and leaves how it is rendered."
  (not (and (%bricscad-p) (< (or (%current-dialect-version) 27) 27))))

(defun %numbered-visual-styles (host)
  "The entries (NAME . HANDLE) of the visual styles that the property VisualStyle numbers from 1: those that are no parts of
others; on BricsCAD V25 all of them."
  (sort (loop for (name . handle) in (%styles-of-view host)
              for style = (safe-find-entity (cador-active-drawing host) handle)
              when (and style (or (not (%viewport-shows-numbers-p)) (not (eql 1 (%group (entity-handle-data style) 291 0))))) collect (cons name handle))
        #'string-lessp :key #'car))

(define-entity-property "VisualStyle" (:viewport)
  :get (let ((handle (%group data 348)))
         (cond ((not (%viewport-shows-numbers-p)) 0)
               (handle (1+ (or (position (princ-to-string handle) (%numbered-visual-styles host) :key #'cdr :test #'equalp) -1)))
               (t 1)))
  :put (let* ((number (%integer-value value name)) (styles (%numbered-visual-styles host)))
         (when (or (> number (length styles)) (and (minusp number) (not (%bricscad-p)))) (%refuse-value name value))
         (and (plusp number)
              (let* ((handle (cdr (nth (1- number) styles))) (style (safe-find-entity (cador-active-drawing host) handle)))
                (%put-group (if (%viewport-shows-numbers-p)
                                (%put-group data 281 (%render-mode (%group (entity-handle-data style) 70 6)))
                                data)
                            348 handle)))))

(multiple-value-bind (get-grid set-grid) (%viewport-distances 15 "SetGridSpacing")
  (multiple-value-bind (get-snap set-snap) (%viewport-distances 14 "SetSnapSpacing")
    (setf *entity-part-methods*
          (append (list (list "GetGridSpacing" 0 get-grid :viewport) (list "SetGridSpacing" 2 set-grid :viewport)
                        (list "GetSnapSpacing" 0 get-snap :viewport) (list "SetSnapSpacing" 2 set-snap :viewport))
                  *entity-part-methods*))))

(define-entity-property "LabelBlockId" (:viewport)
  :get (progn (%report-member "LabelBlockId of a viewport" "an error" "0")
              (if (%bricscad-p) 0 (%automation-error "Automation Error. ~A: the viewport has no label" name)))
  :put (let ((id (%integer-value value name)))
         (when (eql 0 id) (clautolisp.autolisp-runtime:report-vendor-crash name "the number 0" :autocad "AutoCAD hangs"))
         (unless (and (eql 0 id) (%bricscad-p)) (%automation-error "Automation Error. ~A: Invalid object id ~D" name id))
         nil))

;;; --- What one product alone has -------------------------------------------------------------------------------------------

(defun %only-on-bricscad (name)
  (%report-member (format nil "~A of a viewport" name) "an error: not implemented" "the group 1")
  (unless (%bricscad-p) (%automation-error "Automation Error. ~A: not implemented yet" name)))

(defun %only-on-autocad (name)
  (%report-member (format nil "~A of a viewport" name) "it is there" "an error: not implemented")
  (when (%bricscad-p) (%automation-error "Automation Error E_NOTIMPL; [IAcadPViewport] function [~:@(~A~)] not implemented yet" name)))

(define-entity-property "LayerPropertyOverrides" (:viewport)
  :get (progn (%only-on-autocad name) (%vlax-boolean (%overrides-in-viewport-p host (entity-handle-id entity)))))

;; The view of the model that a sheet set gives to a viewport: clautolisp has no sheet sets.
(define-entity-property "ModelView" (:viewport)
  :get (progn (%only-on-autocad name) nil)
  :put (progn (%only-on-autocad name) (%refuse-value name value)))

(defun %sheet-view-key (entity) (concatenate 'string "SHEETVIEW:" (entity-handle-id entity)))

(defun %sheet-view (host entity)
  "The name of the view that SheetView of the viewport ENTITY was given, for the session."
  (let ((name (gethash (%sheet-view-key entity) (cador-live-collection-ids host))))
    (and name (cador-find-table-record host :view name) name)))

(define-entity-property "SheetView" (:viewport)
  :get (progn (%only-on-autocad name) (let ((view (%sheet-view host entity))) (and view (%record-vla host :view view))))
  :put (let ((view (progn (%only-on-autocad name) (resolve-vla-object host value 'vlax-put-property))))
         (unless (eq :view (%object-table-kind view)) (%refuse-value name value))
         (setf (gethash (%sheet-view-key entity) (cador-live-collection-ids host)) (%table-object-name view))
         nil))

(define-entity-property "HasSheetView" (:viewport)
  :get (progn (%only-on-autocad name) (%vlax-boolean (%sheet-view host entity))))

(push (list "SyncModelView" 0
            (lambda (host entity)
              (declare (ignore host entity))
              (%only-on-autocad "SyncModelView")
              (%automation-error "Automation Error. SyncModelView: the viewport has no view of the model"))
            :viewport)
      *entity-part-methods*)
