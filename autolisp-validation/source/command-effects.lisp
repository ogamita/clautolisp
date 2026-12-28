(in-package #:clautolisp.alv)

;; Command families from the registry references and the vendor columns
;; of spec-command-contracts-0.14.87. Names have already passed GETCNAME.
(defparameter *command-effect-groups*
  '(
    (:panel :autocad "ADCCLOSE" "ADCENTER" "BAUTHORPALETTE" "BAUTHORPALETTECLOSE" "COMMANDMACROS"
      "COMMANDMACROSCLOSE" "MARKUPCLOSE" "COUNTLIST" "COUNTLISTCLOSE" "LAYERCLOSE" "LAYERPALETTE"
      "ASSISTANTCLOSE" "ASSISTANTOPEN" "MATEDITORCLOSE" "MATEDITOROPEN" "RPREFCLOSE"
      "PERFANALYZERCLOSE" "TRACEPALETTECLOSE" "TRACEPALETTEOPEN")
    (:panel :bricscad-v25 "LIBRARYPANELCLOSE" "LIBRARYPANELOPEN" "LAYERSPANELCLOSE"
      "LAYERSPANELOPEN" "REPORTPANELCLOSE" "REPORTPANELOPEN" "CONTENTBROWSERCLOSE"
      "CONTENTBROWSEROPEN" "VISIBILITYSTATESPANELCLOSE" "VISIBILITYSTATESPANELOPEN")
    (:panel :native "RIBBON" "RIBBONCLOSE" "PROPERTIESCLOSE" "QCCLOSE" "MATBROWSERCLOSE"
      "MATBROWSEROPEN")
    (:presentation :autocad "-VPOINT" "NAVBAR" "NAVSWHEEL" "NAVVCUBE" "TASKBAR" "TRAYSETTINGS")
    (:presentation :bricscad-v25 "DDVPOINT" "LOOKFROM" "NAVIGATE" "RTLOOK" "RTROT" "RTROTCTR"
      "WCASCADE" "WHTILE" "WIARRANGE" "WNEXT" "WPREV" "WVTILE" "SCROLLBAR" "STATBAR")
    (:presentation :native "REDRAW" "REDRAWALL" "UCSICON" "SYSWINDOWS")
    (:dialog :bricscad-v25 "DDEMODES" "DDGRIPS" "DDPTYPE" "DDSETVAR" "SETTINGS" "SETTINGSSEARCH"
      "TCASE")
    (:dialog :native "DSETTINGS" "OPTIONS" "SYSVDLG" "TABLESTYLE" "MLSTYLE" "QUICKCALC" "FIND"
      "SPELL" "TOLERANCE" "SECURITYOPTIONS")
    (:inquiry :autocad "ACADINFO" "TREESTAT")
    (:inquiry :bricscad-v25 "COMMANDS" "DATE" "REDSDKINFO" "-XLIST")
    (:inquiry :native "ID" "QUICKCALC" "STATUS" "TIME" "XLIST" "VPSCALE")
    (:snap :bricscad-v25 "ENDPOINT" "MIDPOINT" "NEAREST" "NODE" "PARALLEL" "PERPENDICULAR" "TANGENT"
      "ZCENTER" "ZINTERSECTION" "ZKNOT" "ZMIDPOINT" "ZNEAREST" "ZPERPENDICULAR" "ZVERTEX")
    (:export :autocad "JPGOUT" "TIFOUT")
    (:export :bricscad-v25 "PNGOUT" "SCREENSHOT" "TIFFOUT" "VMLOUT" "MSLIDE")
    (:export :native "WMFOUT")
    (:resource :autocad "ADCNAVIGATE" "APPSTORE" "DOWNLOADMANAGER")
    (:resource :bricscad-v25 "FILES" "SUPPORTFOLDER" "TEMPLATEFOLDER" "EXPLORER" "EXPFOLDERS"
      "EXPIMAGES" "EXPPDFS")
    (:selection :bricscad-v25 "AI_DESELECT" "AI_SELALL" "DDSELECT" "FASTSEL" "SELGRIPS"
      "TSPACEINVADERS")
    (:selection :autocad "FILTER")
    (:selection :native "FS" "GETSEL" "QSELECT" "SSX")
    ))

(defun command-effect-p (target name group)
  (loop for (kind family . names) in *command-effect-groups*
        thereis (and (eq group kind) (target-matches-p target family)
                     (member name names :test #'equal))))

(defun unsupported-dialog-input (name inputs)
  (cond ((equal name "SETTINGSSEARCH") (second inputs))
        ((equal name "TCASE")
         (let ((end (member "" inputs :key #'string-literal :test #'equal)))
           (when (and end (not (eq end inputs))) (second end))))
        ((equal name "TOLERANCE")
         (if (edge-input-p (first inputs)) (second inputs) (first inputs)))
        (t (first inputs))))

(defun check-command-effect (analysis target name args facts issue)
  (cond
    ((and (member (getf facts :panel-use) '("model" "completion") :test #'equal)
          (equal "visibility" (getf facts :panel-action))
          (command-effect-p target name :panel))
     (funcall issue "ALV-CMD-531" (first args)
              (format nil "~A only changes panel visibility here. Invoke and verify the required operation separately" name)
              :warning))
    ((and (equal "geometry" (getf facts :view-use))
          (command-effect-p target name :presentation))
     (funcall issue "ALV-CMD-532" (first args)
              (format nil "~A affects the display or workspace. Apply an explicit edit to change model geometry" name)
              :warning))
    ((and (equal "batch" (getf facts :interaction))
          (equal "dialog" (getf facts :dialog-interface))
          (command-effect-p target name :dialog))
     (let ((token (unsupported-dialog-input name (rest args))))
       (when token
         (funcall issue "ALV-CMD-533" token
                  (format nil "~A requires interaction here. Use a verified command-line interface for unattended input" name)
                  :warning))))
    ((and (member (getf facts :inquiry-use) '("typed" "model") :test #'equal)
          (command-effect-p target name :inquiry)
          (or (not (equal name "TIME")) (null (rest args))
              (reference-choice analysis name (second args) '(("DISPLAY" "_D" "_DISPLAY")))))
     (funcall issue "ALV-CMD-534" (first args)
              (if (equal "typed" (getf facts :inquiry-use))
                  "The command return does not contain typed report data. Read the value through a verified API"
                  "This inquiry does not edit model geometry. Invoke the required edit and check its result")
              :warning))
    ((and (equal "geometry" (getf facts :snap-result))
          (getf facts :snap-context) (command-effect-p target name :snap))
     (funcall issue "ALV-CMD-535" (first args)
              (format nil "~A ~A. Use the acquired point in an explicit construction command"
                      name (if (equal "active" (getf facts :snap-context))
                               "overrides snapping for the current operation"
                               "changes the running snap setting"))
              :warning))
    ((and (equal "model" (getf facts :export-use))
          (getf facts :export-scope) (command-effect-p target name :export))
     (funcall issue "ALV-CMD-536" (first args)
              (format nil "~A exports a representation of ~A. Save a native drawing and verify its completeness and editability"
                      name (if (equal "visible" (getf facts :export-scope))
                               "the visible view" "selected objects"))
              :warning))
    ((and (equal "browse" (getf facts :resource-action))
          (member (getf facts :resource-use) '("import" "attach") :test #'equal)
          (command-effect-p target name :resource))
     (funcall issue "ALV-CMD-537" (first args)
              (format nil "~A only opens a resource browser here. Resolve the file, ~A it explicitly and verify the result"
                      name (getf facts :resource-use))
              :warning))
    ((and (equal "selection" (getf facts :helper-effect))
          (command-effect-p target name :selection))
     (let ((use (getf facts :selection-use))
           (required (getf facts :required-selection))
           (effective (getf facts :effective-selection :unknown)))
       (cond
         ((equal use "edit")
          (funcall issue "ALV-CMD-538" (first args)
                   (format nil "~A only affects selection here. Apply an explicit edit to the intended entities" name)
                   :warning))
         ((and (equal use "selection") (listp effective)
               (not (subsetp required effective :test #'equal)))
          (funcall issue "ALV-CMD-538" (first args)
                   (format nil "~A omits required entities. Verify the active space and selection filter" name)
                   :warning)))))
    ;; End of command effect checks.
    ))
