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
    ))

(defun command-effect-p (target name group)
  (loop for (kind family . names) in *command-effect-groups*
        thereis (and (eq group kind) (target-matches-p target family)
                     (member name names :test #'equal))))

(defun check-command-effect (target name args facts issue)
  (cond
    ((and (member (getf facts :panel-use) '("model" "completion") :test #'equal)
          (equal "visibility" (getf facts :panel-action))
          (command-effect-p target name :panel))
     (funcall issue "ALV-CMD-531" (first args)
              (format nil "~A only changes panel visibility here. Invoke and verify the required operation separately" name)
              :warning))
    ;; End of command effect checks.
    ))
