;;;; plot-activex.lisp -- The plot settings of the layouts, and the object Plot, through ActiveX.
;;;;
;;;; AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-plot-activex.lsp and the three that follow it. What PlotToFile does was
;;;; not measured: it writes the files that -PLOT writes.

(in-package #:clautolisp.cador)

;;; --- The settings in the object LAYOUT -----------------------------------------------------------------------------------------

;;; What the settings belong to, the RECORD of the functions here, is the name of a layout or the object PLOTSETTINGS of a page setup.

(defun %plot-group (host record code)
  "The group CODE of the plot settings, the first part of a LAYOUT."
  (let ((entity (%layout-entity host record)))
    (%group (ldiff (entity-handle-data entity) (%layout-groups entity)) code)))

(defun %put-plot-groups (host record &rest codes-and-values)
  (let* ((entity (%layout-entity host record)) (data (entity-handle-data entity)) (rest (%layout-groups entity)))
    (setf (entity-handle-data entity) (append (apply #'%put-groups (ldiff data rest) codes-and-values) rest))))

(defun %plot-flag (host record bit) (logtest bit (or (%plot-group host record 70) 0)))

(defun %put-plot-flag (host record bit on)
  (let ((flags (or (%plot-group host record 70) 0)))
    (%put-plot-groups host record 70 (if on (logior flags bit) (logandc2 flags bit)))))

(defun %model-layout-p (record)
  "Whether the settings RECORD are for the model."
  (if (entity-handle-p record) (logtest 1024 (%group (entity-handle-data record) 70 0)) (string-equal "Model" record)))

(defun %layout-of-settings (host record)
  "The layout RECORD; for a page setup one that has its settings: the model, or the paper layout that was current last."
  (cond ((stringp record) (%find-layout host record))
        ((%model-layout-p record) (%layout "Model" record (layout-block (%find-layout host "Model")) 0))
        (t (%layout "" record "*Paper_Space" 1))))

(defun %reckon-plot (host record)
  "The scale that fits, and the origin that centres, for the settings that the layout RECORD has now."
  (flet ((size (code) (%num (or (%plot-group host record code) 0))))
    (let ((fits (and (%plot-flag host record 16) (eql 0 (%plot-group host record 75)))) (centred (%plot-flag host record 4)))
      (when (and (or fits centred) (plusp (size 44)) (plusp (size 45)) (/= 5 (or (%plot-group host record 74) 0)))
        (let* ((plot (%plot-of-layout host (%layout-of-settings host record))) (turned (oddp (or (%plot-group host record 73) 0)))
               (paper (make-paper :width (size 44) :height (size 45) :margins (list (size 40) (size 41)))))
          (setf (plot-paper plot) paper (plot-landscape plot) (%landscape-p paper turned))
          (multiple-value-bind (across up scale box wide tall) (%fitted-plot host plot)
            (declare (ignore box))
            (when (and fits (plusp scale))
              (let ((ratio (/ scale (if (plot-inches plot) 25.4d0 1.0d0))))
                (%put-plot-groups host record 142 1.0d0 143 (/ ratio) 147 ratio)))
            (when centred
              ;; along the sides of the paper, not of the drawing
              (let ((x (/ (- across (* scale wide)) 2)) (y (/ (- up (* scale tall)) 2)))
                (%put-plot-groups host record 46 (if turned y x) 47 (if turned x y))))))))))

(defun %take-paper (host record name paper)
  "Give the layout RECORD the PAPER, by its NAME."
  (let ((unit (%paper-unit paper)) (side (%num (first (paper-margins paper)))) (end (%num (second (paper-margins paper)))))
    (%put-plot-groups host record 4 name 40 side 41 end 42 side 43 end
                      44 (* unit (%num (paper-width paper))) 45 (* unit (%num (paper-height paper))))))

(defun %plot-state (host key) (values (gethash key (cador-live-collection-ids host))))

(defun (setf %plot-state) (value host key) (setf (gethash key (cador-live-collection-ids host)) value))

(defun %last-paper-key (record)
  "The key of the last paper given to RECORD with a plotter."
  (format nil "PLOT-PAPER:~A" (if (entity-handle-p record) (entity-handle-id record) (string-upcase record))))

;;; The object LAYOUT itself.

(define-table-property "ObjectName" "AutoCAD.Layout" :get (progn (%layout-entity host record) (%al-string "AcDbLayout")))

(define-table-property "Handle" "AutoCAD.Layout" :get (%al-string (princ-to-string (entity-handle-id (%layout-entity host record)))))

;;; --- The plotter and the paper --------------------------------------------------------------------------------------------------

(defun %plotter-names () (cons "None" (%pdf-plotters)))

(defun %no-plotter-p (device) (or (null device) (string= "" device) (string-equal device "none_device") (string-equal device "None")))

(defun %papers-of-plotter (device) (if (%no-plotter-p device) (%papers-without-plotter) (%all-papers)))

(defun %paper-by-kept-name (name papers)
  "The paper of PAPERS with the NAME that is kept; BricsCAD takes the one that is shown as well."
  (or (find name papers :key #'%kept-paper-name :test #'string-equal)
      (let ((paper (find name papers :key #'paper-name :test #'string-equal)))
        (when paper
          (%report-layout-divergence "CanonicalMediaName" (format nil "~S, the name that is shown" name) "it is refused" "it is taken")
          (and (%bricscad-p) paper)))))

(define-table-property "ConfigName" "AutoCAD.Layout"
  :get (let ((device (or (%com-string (%plot-group host record 2)) "")))
         (%al-string (if (%no-plotter-p device) "None" device)))
  :put (let* ((device (%string-value value name)) (before (or (%com-string (%plot-group host record 2)) ""))
              (paper (or (%com-string (%plot-group host record 4)) "")) (papers (%papers-of-plotter device)))
         (unless (member device (%plotter-names) :test #'string-equal) (%refuse-value name value))
         (%put-plot-groups host record 2 (if (%no-plotter-p device) "none_device" device))
         (unless (and (find paper papers :key #'%kept-paper-name :test #'string-equal)
                      (or (%no-plotter-p device) (not (%no-plotter-p before))))
           (let ((first (cond ((%no-plotter-p device) (%named-paper "Letter" 8.5d0 11 t '(6.35d0 6.35d0)))
                              ;; BricsCAD goes back to the last one given with it
                              ((%bricscad-p) (or (%find-paper (or (%plot-state host (%last-paper-key record)) "") papers) (first papers)))
                              (t (%find-paper "ANSI A (11.00 x 8.50 Inches)" papers)))))
             (%take-paper host record (%kept-paper-name first) first)
             (unless (%bricscad-p)
               (%put-plot-groups host record 72 (if (%metric-drawing-p host) 1 0))
               ;; a layout that had no paper is turned
               (when (string= "" paper) (%put-plot-groups host record 73 1)))))
         (%reckon-plot host record)))

(define-table-property "CanonicalMediaName" "AutoCAD.Layout"
  :get (%al-string (or (%com-string (%plot-group host record 4)) ""))
  :put (let* ((given (%string-value value name))
              (paper (%paper-by-kept-name given (%papers-of-plotter (%com-string (%plot-group host record 2))))))
         (unless paper (%refuse-value name value))
         (%take-paper host record given paper)
         (unless (%no-plotter-p (%com-string (%plot-group host record 2))) (setf (%plot-state host (%last-paper-key record)) given))
         (%reckon-plot host record)))

;;; --- The other properties ---------------------------------------------------------------------------------------------------------

(define-table-property "PaperUnits" "AutoCAD.Layout"
  :get (or (%plot-group host record 72) 0)
  :put (progn (%put-plot-groups host record 72 (%integer-value value name 0 1))
              ;; AutoCAD leaves the scale that fits as it was
              (when (%bricscad-p) (%reckon-plot host record))))

(define-table-property "PlotRotation" "AutoCAD.Layout"
  :get (or (%plot-group host record 73) 0)
  :put (progn (%put-plot-groups host record 73 (%integer-value value name 0 3)) (%reckon-plot host record)))

(define-table-property "PlotType" "AutoCAD.Layout"
  :get (or (%plot-group host record 74) 0)
  :put (let ((type (%integer-value value name 0 5)))
         (when (case type
                 (2 (not (%model-layout-p record)))
                 (3 (string= "" (or (%com-string (%plot-group host record 6)) "")))
                 ;; a window that was never given
                 (4 (loop for code in '(48 49 140 141) always (zerop (%num (or (%plot-group host record code) 0)))))
                 (5 (%model-layout-p record)))
           (%refuse-value name value))
         (%put-plot-groups host record 74 type)
         (%reckon-plot host record)))

(define-table-property "ViewToPlot" "AutoCAD.Layout"
  :get (%al-string (or (%com-string (%plot-group host record 6)) ""))
  :put (let* ((view (%string-value value name)) (there (cador-find-table-record host :view view)))
         (unless there
           (%report-layout-divergence name (format nil "~S, no view of the drawing" view) "an error" "nothing changes")
           (unless (%bricscad-p) (%refuse-value name value)))
         (when there (%put-plot-groups host record 6 view) (%reckon-plot host record))))

(define-table-property "StyleSheet" "AutoCAD.Layout"
  :get (%al-string (or (%com-string (%plot-group host record 7)) ""))
  ;; which tables are installed is not known here: only the kind is looked at
  :put (let ((table (%string-value value name)))
         (unless (or (string= "" table)
                     (let ((kind (if (eql 0 (%sysvar-value host "PSTYLEMODE" 1)) ".stb" ".ctb")) (length (length table)))
                       (and (< 4 length) (string-equal kind (subseq table (- length 4))))))
           (%refuse-value name value))
         (%put-plot-groups host record 7 table)))

(defun %scale-terms (standard)
  "The two numbers of the scale STANDARD, not 0: AutoCAD writes 1:0.5 for 2:1."
  (destructuring-bind (paper drawing) (rest (assoc standard *plot-scales*))
    (if (and (> paper drawing) (not (%bricscad-p))) (list 1.0d0 (/ (%num drawing) paper)) (list (%num paper) (%num drawing)))))

(defun %take-standard-scale (host record)
  "The numbers of the scale of the group 75."
  (let ((standard (or (%plot-group host record 75) 0)))
    (if (eql 0 standard)
        ;; 1:1 where there is nothing to fit: a layout plotted as such, or no paper (probe-page-setups.lsp)
        (progn (%put-plot-groups host record 142 1.0d0 143 1.0d0 147 1.0d0)
               (%reckon-plot host record))
        (destructuring-bind (paper drawing) (%scale-terms standard)
          (%put-plot-groups host record 142 paper 143 drawing 147 (/ paper drawing))
          (%reckon-plot host record)))))

(define-table-property "StandardScale" "AutoCAD.Layout"
  :get (or (%plot-group host record 75) 0)
  :put (let ((standard (%integer-value value name 0 33)))
         (when (member standard '(19 33))
           (%report-layout-divergence name (format nil "~D, the scale ~A" standard (if (eql 19 standard) "1:5" "1000:1")) "an error"
                                      "it is taken")
           (unless (%bricscad-p) (%refuse-value name value)))
         (%put-plot-groups host record 75 standard)
         (%put-plot-flag host record 16 t)
         (%take-standard-scale host record)))

(define-table-property "UseStandardScale" "AutoCAD.Layout"
  :get (%plot-flag host record 16)
  :put (progn (%put-plot-flag host record 16 value)
              (when value
                (if (and (%bricscad-p) (not (eql 0 (%plot-group host record 75))))
                    (let ((terms (mapcar #'%num (list (%plot-group host record 142) (%plot-group host record 143)))))
                      (unless (equal terms (%scale-terms (%plot-group host record 75)))
                        (%report-layout-divergence name "true, after another scale" "the standard scale is taken again"
                                                   "GetCustomScale still gives the other one")))
                    (%take-standard-scale host record)))))

(define-table-property "CenterPlot" "AutoCAD.Layout"
  :get (%plot-flag host record 4)
  :put (progn (when (and value (eql 5 (%plot-group host record 74)))
                (%report-layout-divergence name "true, for a plot of the layout" "an error" "it is kept")
                (unless (%bricscad-p) (%refuse-value name value)))
              (%put-plot-flag host record 4 value)
              (%reckon-plot host record)))

(define-table-property "PlotOrigin" "AutoCAD.Layout"
  :get (%wrap-com-point (list (%num (or (%plot-group host record 46) 0)) (%num (or (%plot-group host record 47) 0))))
  :put (let ((numbers (%two-numbers value name)))
         (when (%plot-flag host record 4)
           (%report-layout-divergence name "given while CenterPlot is true" "CenterPlot gets false" "CenterPlot stays true")
           (unless (%bricscad-p) (%put-plot-flag host record 4 nil)))
         (%put-plot-groups host record 46 (first numbers) 47 (second numbers))))

(defun %two-numbers (value name)
  "The first two numbers of VALUE; AutoCAD wants no third one."
  (let ((numbers (%com-list value)))
    ;; probe-odd-method-arguments-13.lsp and -14.lsp, 2027-01-01
    (when (and (string= name "SetWindowToPlot") (or (realp (%com-plain value)) (and numbers (null (rest numbers)))))
      (clautolisp.autolisp-runtime:report-vendor-crash name "what is no array of two numbers" :bricscad "BricsCAD ends" :signal-p nil))
    (unless (and (every #'realp numbers) (if (%bricscad-p) (<= 2 (length numbers)) (= 2 (length numbers)))) (%refuse-value name value))
    (list (%num (first numbers)) (%num (second numbers)))))

(macrolet ((flags (&rest rows)
             `(progn ,@(loop for (name bit) in rows
                             collect `(define-table-property ,name "AutoCAD.Layout"
                                        :get (%plot-flag host record ,bit)
                                        :put (%put-plot-flag host record ,bit value))))))
  (flags ("PlotViewportBorders" 1) ("ShowPlotStyles" 2) ("PlotHidden" 8) ("PlotWithPlotStyles" 32) ("ScaleLineweights" 64)
         ("PlotWithLineweights" 128) ("PlotViewportsFirst" 512)))

;;; --- The methods of a layout ---------------------------------------------------------------------------------------------------------

(defun %string-array (strings)
  "STRINGS as an array of strings in a VARIANT."
  (let ((array clautolisp.autolisp-runtime:*com-array-wrap-hook*) (variant clautolisp.autolisp-runtime:*com-variant-wrap-hook*)
        (strings (mapcar #'%al-string strings)))
    (if (and array variant) (funcall variant :array (funcall array :string strings)) strings)))

(defun %number-array (numbers)
  "NUMBERS as an array of reals, in no VARIANT."
  (let ((array clautolisp.autolisp-runtime:*com-array-wrap-hook*)) (if array (funcall array :double numbers) numbers)))

(defun %put-custom-scale (host record paper drawing)
  (let ((paper (funcall '%method-number paper)) (drawing (funcall '%method-number drawing)))
    (unless (and (realp paper) (realp drawing)) (%refuse-value "SetCustomScale" (list paper drawing)))
    (if (and (plusp paper) (plusp drawing))
        (progn (%put-plot-groups host record 142 (%num paper) 143 (%num drawing))
               (%put-plot-flag host record 16 nil)
               (%reckon-plot host record))
        (progn (%report-layout-divergence "SetCustomScale" "a number that is not positive" "an error" "nothing changes")
               (unless (%bricscad-p)
                 ;; refused, but it is another scale already
                 (%put-plot-flag host record 16 nil)
                 (%refuse-value "SetCustomScale" (list paper drawing)))))
    nil))

(defun %put-plot-window (host record low high)
  (let ((low (%two-numbers low "SetWindowToPlot")) (high (%two-numbers high "SetWindowToPlot")))
    (when (or (> (first low) (first high)) (> (second low) (second high)))
      (%report-layout-divergence "SetWindowToPlot" "corners in another order" "they stay as given" "the lower left one comes first"))
    (when (%bricscad-p) (psetf low (mapcar #'min low high) high (mapcar #'max low high)))
    (%put-plot-groups host record 48 (first low) 49 (second low) 140 (first high) 141 (second high))
    (when (eql 4 (%plot-group host record 74)) (%reckon-plot host record))
    nil))

(defun %shown-paper-name (host record name)
  "GetLocaleMediaName."
  (let* ((name (if (stringp (%com-plain name))
                   (%string-value name "GetLocaleMediaName")
                   (%string-value (%al-string (%info-text name)) "GetLocaleMediaName")))
         (paper (find name (%papers-of-plotter (%com-string (%plot-group host record 2))) :key #'%kept-paper-name :test #'string-equal)))
    (unless paper
      (%report-layout-divergence "GetLocaleMediaName" (format nil "~S, no name of a paper" name) "an error" "an empty text")
      (unless (%bricscad-p) (%refuse-value "GetLocaleMediaName" name)))
    (%al-string (if paper (paper-name paper) ""))))

(defparameter *plot-setting-groups*
  '(1 2 4 6 7 40 41 42 43 44 45 46 47 48 49 140 141 142 143 147 148 149 70 72 73 74 75 76 77 78)
  "The groups of the plot settings, beginning with the name of the page setup.")

(defun %settings-of-object (host object)
  "The plot settings of OBJECT: the name of a layout, the entity of a page setup, or NIL."
  (cond ((equal "AutoCAD.Layout" (cador-com-object-progid object)) (%table-object-name object))
        ((eq :plotsettings (cador-com-object-collection-kind object))
         (or (%resolve-backing-entity host object) (%automation-error "Automation Error. The object was erased.")))))

(defun %copy-plot-settings (host record from)
  "CopyFrom."
  (let ((from (resolve-vla-object host from 'vlax-invoke-method)))
    (let ((other (or (%settings-of-object host from) (%automation-error "Automation Error. CopyFrom wants a layout or a page setup."))))
      (unless (eq (%model-layout-p other) (%model-layout-p record))
        (%report-layout-divergence "CopyFrom" "settings of the model for a layout, or the other way round" "an error" "they are copied")
        (unless (%bricscad-p) (%automation-error "Automation Error. CopyFrom: the settings of the model are not for a layout.")))
      (let* ((entity (%layout-entity host record)) (rest (%layout-groups entity)) (data (entity-handle-data entity))
             (source (%layout-entity host other)) (settings (ldiff (entity-handle-data source) (%layout-groups source))))
        (setf (entity-handle-data entity)
              (append (loop with own = (ldiff data rest)
                            for (code . given) in (remove-if-not (lambda (pair) (member (car pair) *plot-setting-groups*)) settings)
                            for value = (if (and (eql code 70) (stringp record))
                                            ;; a layout stays what it is
                                            (logior (logandc2 given 1024) (if (%model-layout-p record) 1024 0))
                                            given)
                            do (setf own (%put-group own code value))
                            finally (return own))
                      rest)))
      nil)))

(defparameter *layout-methods*
  (flet ((reals (host record codes) (mapcar (lambda (code) (%num (or (%plot-group host record code) 0))) codes)))
    (list
     (list "GetPaperSize" 0 (lambda (host record) (reals host record '(44 45))))
     (list "GetPaperMargins" 0 (lambda (host record)
                                 (list (%number-array (reals host record '(40 41))) (%number-array (reals host record '(42 43))))))
     (list "GetCustomScale" 0 (lambda (host record) (reals host record '(142 143))))
     (list "SetCustomScale" 2 #'%put-custom-scale)
     (list "GetWindowToPlot" 0 (lambda (host record)
                                 (list (%number-array (reals host record '(48 49))) (%number-array (reals host record '(140 141))))))
     (list "SetWindowToPlot" 2 #'%put-plot-window)
     (list "GetPlotDeviceNames" 0 (lambda (host record) (declare (ignore host record)) (%string-array (%plotter-names))))
     (list "GetPlotStyleTableNames" 0
           (lambda (host record)
             (declare (ignore host record))
             (%string-array (if (%bricscad-p)
                                '("default.ctb" "default.stb" "displaycolors.ctb" "displaycolors-darkbg.ctb" "monochrome.ctb"
                                  "monochrome.stb")
                                '("acad.stb" "Autodesk-Color.stb" "Autodesk-MONO.stb" "monochrome.stb" "acad.ctb"
                                  "DWF Virtual Pens.ctb" "Fill Patterns.ctb" "Grayscale.ctb" "monochrome.ctb" "Screening 100%.ctb"
                                  "Screening 25%.ctb" "Screening 50%.ctb" "Screening 75%.ctb")))))
     (list "GetCanonicalMediaNames" 0
           (lambda (host record)
             (%string-array (mapcar #'%kept-paper-name (%papers-of-plotter (%com-string (%plot-group host record 2)))))))
     (list "GetLocaleMediaName" 1 #'%shown-paper-name)
     (list "RefreshPlotDeviceInfo" 0 (constantly nil))
     (list "CopyFrom" 1 #'%copy-plot-settings)))
  "(METHOD ARGUMENTS FUNCTION) of the plot settings; the function gets the host, the name of the layout and the arguments.")

;;; --- The page setups -------------------------------------------------------------------------------------------------------------------

(dolist (name '("ConfigName" "CanonicalMediaName" "PaperUnits" "PlotRotation" "PlotType" "ViewToPlot" "StyleSheet" "StandardScale"
                "UseStandardScale" "CenterPlot" "PlotOrigin" "PlotViewportBorders" "ShowPlotStyles" "PlotHidden" "PlotWithPlotStyles"
                "ScaleLineweights" "PlotWithLineweights" "PlotViewportsFirst"))
  ;; as those of a layout
  (destructuring-bind (get put) (gethash (cons "AutoCAD.Layout" name) *table-properties*)
    (%register-entity-property name '(:plotsettings)
                               (lambda (host entity data) (declare (ignore data)) (funcall get host nil entity))
                               (lambda (host entity data value)
                                 (declare (ignore data))
                                 (funcall put host nil entity value)
                                 (entity-handle-data entity)))))

(define-entity-property "ModelType" (:plotsettings) :get (%model-layout-p entity))

(define-entity-property "Name" (:plotsettings)
  :get (%al-string (or (%com-string (%group data 1)) ""))
  :put (let ((new (%string-value value name)))
         (multiple-value-bind (owner key) (%owning-dictionary host (entity-handle-id entity))
           (cond ((and owner (string-not-equal key new) (assoc new (%dictionary-entries host owner) :test #'string-equal))
                  ;; nothing changes, and there is no error
                  data)
                 (t (when owner (%rename-dictionary-entry host owner key new))
                    (%put-group data 1 new))))))

(defun %plot-configurations-add (host object args)
  "PlotConfigurations.Add(Name [, ModelType])."
  (let* ((name (%require-com-string-argument args "Add")) (dictionary (%object-handle-of-kind object))
         (present (cdr (assoc name (%dictionary-entries host dictionary) :test #'string-equal)))
         (model (if (rest args) (%com-boolean-in (second args) "Add") (%bricscad-p))))
    (when (and (null (rest args)) (not present))
      (%report-layout-divergence "Add" "a page setup without its ModelType" "it is for the layouts" "it is for the model"))
    (when present
      (%report-layout-divergence "Add" "the name of a page setup there is" "that page setup" "a new one in its place")
      (when (%bricscad-p) (%erase-dictionary-object host present)))
    (%add-dictionary-object
     host dictionary name
     (append (list (cons 0 "PLOTSETTINGS") (cons 100 "AcDbPlotSettings") (cons 1 name) (cons 2 "none_device") (cons 4 "") (cons 6 ""))
             (loop for code in '(40 41 42 43 44 45 46 47 48 49 140 141) collect (cons code 0.0d0))
             (list (cons 142 1.0d0) (cons 143 1.0d0) (cons 70 (if model 1712 688)) (cons 72 (if (and (%metric-drawing-p host) (not (%bricscad-p))) 1 0)) (cons 73 0))
             ;; the model on AutoCAD: what is displayed, and it fits
             (if (and model (not (%bricscad-p))) (list (cons 74 0) (cons 7 "") (cons 75 0)) (list (cons 74 5) (cons 7 "") (cons 75 16)))
             (list (cons 147 1.0d0) (cons 76 0) (cons 77 2) (cons 78 300) (cons 148 0.0d0) (cons 149 0.0d0))))))

;;; --- The object Plot --------------------------------------------------------------------------------------------------------------------

(define-table-property "NumberOfCopies" "AutoCAD.Plot"
  :get (or (%plot-state host "PLOT-COPIES") 1)
  :put (setf (%plot-state host "PLOT-COPIES") (%integer-value value name 1)))

(define-table-property "QuietErrorMode" "AutoCAD.Plot"
  :get (%plot-state host "PLOT-QUIET")
  :put (setf (%plot-state host "PLOT-QUIET") value))

(define-table-property "BatchPlotProgress" "AutoCAD.Plot"
  :get (%plot-state host "PLOT-BATCH")
  :put (setf (%plot-state host "PLOT-BATCH") value))

(defun %plot-layouts (host args)
  "SetLayoutsToPlot: for the next plot only. A name that no layout has is not refused."
  (setf (%plot-state host "PLOT-LAYOUTS")
        (loop for item in (and (first args) (%com-list (first args)))
              for name = (%com-plain item)
              when (stringp name) collect name))
  nil)

(defun %plot-file-of-layout (host plot file several)
  "The file for PLOT when PlotToFile gets FILE: of SEVERAL layouts each has the name of the drawing and its own, in the directory of FILE."
  (let ((own (%plot-file-name host plot)))
    (cond ((null file) own)
          (several (namestring (merge-pathnames (make-pathname :name (pathname-name own) :type "pdf" :version nil)
                                                (uiop:pathname-directory-pathname file))))
          ((pathname-type (pathname file)) file)
          (t (concatenate 'string file ".pdf")))))

(defun %plot-by-program (host method file device)
  "Plot the active layout, or those of SetLayoutsToPlot, on DEVICE or their own plotter. Return whether the files were written."
  (let* ((current (%current-layout-name host))
         (layouts (or (loop for name in (shiftf (%plot-state host "PLOT-LAYOUTS") nil)
                            for layout = (%find-layout host name)
                            when layout collect layout)
                      (list (%find-layout host current)))))
    (when (and device (not (member device (%pdf-plotters) :test #'string-equal))) (%refuse-value method device))
    (unwind-protect
         (let ((written t))
           (dolist (layout layouts (%vlax-boolean written))
             (let ((plot (%plot-of-layout host (%make-layout-current host (layout-name layout)))))
               (when device (setf (plot-device plot) device))
               (when (string= "" (plot-device plot))
                 (%automation-error "Automation Error. ~A: the layout ~A has no plotter that is known here." method (layout-name layout)))
               (setf (plot-file plot) (%plot-file-of-layout host plot file (rest layouts)))
               (handler-case (%write-plot host plot)
                 (file-error () (%say "The file ~A can't be written." (plot-file plot)) (setf written nil))))))
      (unless (string-equal current (%current-layout-name host)) (%make-layout-current host current)))))

(defparameter *plot-methods*
  (list
   (list "SetLayoutsToPlot" 0 1 (lambda (host &rest args) (%plot-layouts host args)))
   (list "PlotToFile" 1 2 (lambda (host file &optional device)
                            (%plot-by-program host "PlotToFile" (%string-value file "PlotToFile")
                                              (and device (%string-value device "PlotToFile")))))
   ;; a plotter of PDF files writes the file that -PLOT proposes
   (list "PlotToDevice" 0 1 (lambda (host &optional device)
                              (%plot-by-program host "PlotToDevice" nil (and device (%string-value device "PlotToDevice")))))
   (list "StartBatchMode" 1 1 (lambda (host count) (declare (ignore host)) (%integer-value count "StartBatchMode" 0) nil))
   (list "DisplayPlotPreview" 1 1 (lambda (host mode) (declare (ignore mode)) (signal-unavailable-in-headless host 'display-plot-preview))))
  "(METHOD LEAST MOST FUNCTION) of the object Plot.")

(defun %plotting-method (object name)
  "The function (HOST OBJECT ARGS) of the method NAME of a layout or of the object Plot, or NIL."
  (flet ((checked (least most call)
           (lambda (host object args)
             (unless (<= least (length args) most) (%automation-error "Automation Error. ~A: wrong number of arguments." name))
             (funcall call host object args))))
    (let ((progid (cador-com-object-progid object)))
      (cond ((or (equal progid "AutoCAD.Layout") (eq :plotsettings (cador-com-object-collection-kind object)))
             (let ((row (assoc name *layout-methods* :test #'string-equal)))
               (when row
                 (checked (second row) (second row)
                          (lambda (host object args)
                            (prog1 (apply (third row) host (%settings-of-object host object) args)
                              (when (member name '("SetCustomScale" "SetWindowToPlot" "CopyFrom") :test #'string-equal)
                                (clautolisp.drawing:note-drawing-modified (cador-active-drawing host)))))))))
            ((equal progid "AutoCAD.Plot")
             (let ((row (assoc name *plot-methods* :test #'string-equal)))
               (when row
                 (checked (second row) (third row) (lambda (host object args) (declare (ignore object)) (apply (fourth row) host args))))))))))
