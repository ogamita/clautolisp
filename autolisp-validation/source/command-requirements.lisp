(in-package #:clautolisp.alv)

;; Each row joins a command trace with explicit facts about the target,
;; selection and intended result. The first value in each domain is the
;; conflicting one. Omitted facts and alternative values cannot prove it.
(defparameter *command-requirements*
  '(
    ("ALV-CMD-032" :advanced :native ("DIMCONTINUE" "DIMBASELINE") :command
     ((:dimension-mode "inherit" "current")
      (:starting-style "different" "same")
      (:dimension-requirement "current" "inherited"))
     "Continued dimensions inherit a different style or layer from the starting dimension" :warning)
    ("ALV-CMD-033" :advanced :native ("DIMCENTER") :operand
     ((:center-update "automatic" "manual"))
     "DIMCENTER creates a non-associative mark. Use CENTERMARK for automatic updates" :warning)
    ("ALV-CMD-034" :advanced :native ("DIMDISASSOCIATE") :selection
     ((:dimension-selection "contains-locked" "unlocked")
      (:disassociation "all" "eligible"))
     "Locked dimensions remain associated. Verify every selected dimension" :warning)
    ("ALV-CMD-035" :advanced :bricscad-v25 ("DIMREASSOC") :selection
     ((:dimension-result "geometry-link" "original-text"))
     "DIMREASSOC restores text values. Use DIMREASSOCIATE to link dimensions to geometry" :warning)
    ("ALV-CMD-036" :portability :autocad-2026 ("REGENAUTO") :operand
     ((:regeneration-change "required" "optional"))
     "REGENAUTO is obsolete on AutoCAD. Verify the supported regeneration controls" :warning)
    ("ALV-CMD-037" :advanced :native ("REGEN") :command
     ((:viewport-count "multiple" "single")
      (:regeneration-scope "all" "current"))
     "REGEN updates the active viewport. Use REGENALL for every viewport" :warning)
    ("ALV-CMD-040" :advanced :native ("TEXTTOFRONT") :front-text
     ((:text-container "block" "direct")
      (:ordering-scope "external" "internal"))
     "TEXTTOFRONT cannot move nested text independently of its block. Reorder the container for external draw order" :warning)
    ("ALV-CMD-041" :advanced :native ("HATCHGENERATEBOUNDARY") :selection
     ((:hatch-edit "planned" "none")
      (:boundary-update "automatic" "recompute" "static"))
     "HATCHGENERATEBOUNDARY creates a non-associative polyline. Regenerate it after modifying the hatch" :warning)
    ("ALV-CMD-042" :advanced :native ("HATCHTOBACK") :command
     ((:selection-scope "subset" "drawing")
      (:other-hatches "present" "absent"))
     "HATCHTOBACK moves all hatches. Use DRAWORDER for the authorized subset" :warning)
    ("ALV-CMD-043" :advanced :native ("ANNORESET") :selection
     ((:scale-positions "independent" "aligned")
      (:offset-intent "preserve" "synchronize"))
     "ANNORESET aligns alternate representations with the current scale and discards individual offsets" :warning)
    ("ALV-CMD-044" :advanced :native ("ANNOUPDATE") :selection
     ((:annotation-style "non-annotative" "annotative")
      (:alternate-scales "present" "absent")
      (:scale-intent "preserve" "discard"))
     "ANNOUPDATE removes alternate representations when the new style is non-annotative. Keep an annotative style to preserve them" :warning)
    ("ALV-CMD-045" :advanced :autocad ("DIMJOGLINE") :add-jog
     ((:dimension-length "different" "equal")
      (:dimension-use "drawing-distance" "actual-size"))
     "A jogged dimension gives the actual size. Measure the drawing geometry directly for drawing distance" :warning)
    ("ALV-CMD-046" :advanced :native ("SOLID") :solid-strip
     ((:solid-result "3d" "planar"))
     "SOLID creates a planar filled polygon. Use a 3D solid construction for a consumer requiring 3DSOLID" :warning)
    ;; End of command requirements.
    ))

(defun command-fact-domains ()
  (let ((domains (copy-list
                  '(:fillmode (0 1) :blockeditlock (0 1) :copymode (0 1)
                    :solid-display ("filled" "geometry")
                    :textfit ("single-line" "multiline")
                    :chammode (0 1)
                    :chamfer-method ("distances" "angle")
                    :trimmode (0 1)
                    :edge-operation ("successful" "failed")
                    :edge-use ("untrimmed-originals" "independent-copy" "modified")
                    :trimextendmode (0 1)
                    :first-selection ("boundaries" "objects")
                    :offseterase (0 1)
                    :offset-use ("live" "test-erasure")
                    :offset-operation ("successful" "failed")
                    :peditaccept (0 1)
                    :break-position ("literal" "projected")
                    :stretch-intent ("fixed-endpoint" "move")
                    :join-geometry ("noncoplanar" "overlapping-lines" "concentric-arc-chain" "coplanar")
                    :join-operation ("successful" "failed")
                    :join-consumer ("lwpolyline" "inspect")
                    :region-operation ("successful" "failed")
                    :region-use ("entire-result" "enumerate")
                    :union-use ("single-solid" "separate-results")
                    :intersection-operation ("successful" "failed")
                    :intersection-use ("originals" "copies" "result")
                    :interference-use ("solid" "highlight")
                    :interference-creation ("disabled" "enabled")
                    :profile-result ("solid" "surface")
                    :untrim-use ("restore" "inspect")
                    :surfaceassociativity (0 1)
                    :surface-update ("automatic" "rebuild")
                    :extrusion-mode ("auto" "independent")
                    :parent-contact ("intersects" "touches" "none")
                    :parent-use ("unchanged" "modify")
                    :extrudeinside (0 1 2) :extrudeoutside (0 1 2)
                    :similar-match ("color" "layer" "linetype" "linetype-scale" "lineweight" "plot-style" "style" "name" "filtered")
                    :count-state ("active" "inactive")
                    :prior-hidden ("isolation" "independent" "none")
                    :visibility-use ("preserve" "restore-all")
                    :layer-edit ("changed" "unchanged")
                    :layer-restore ("original" "isolation-only")
                    :unused-names ("nested" "flat")
                    :purge-use ("complete" "one-level")
                    :ucs-axes ("rotated" "world")
                    :export-axes ("original" "transformed")
                    :clip-use ("source-removal" "display")
                    :protected-difference ("color" "layer" "linetype" "scale" "weight" "thickness" "transparency" "plot-style" "material")
                    :overkill-ignore ("none" "all" "color" "layer" "linetype" "scale" "weight" "thickness" "transparency" "plot-style" "material")
                    :explode-use ("primitives" "eligible-only")
                    :recovery-use ("repair" "validate")
                    :acis-units ("mm" "cm" "m" "km" "inch" "foot" "yard" "mile" "micron")
                    :drawing-units ("mm" "cm" "m" "km" "inch" "foot" "yard" "mile" "micron")
                    :acis-scale ("automatic" "explicit" "raw")
                    :acis-export ("all" "eligible-only")
                    :dgn-delivery ("references" "parent")
                    :dgnimportmode (0 1 2)
                    :import-destination ("current" "new" "acquired")
                    :transmittal-use ("zip" "report")
                    :transmittal-default ("report" "package")
                    :drawing ("unnamed" "read-only" "writable")
                    :interaction ("interactive" "batch")
                    :edition ("full" "lt" "lite")
                    :save-intent ("switch" "copy")
                    :terminal ("required" "open")
                    :selection-scope ("subset" "drawing")
                    :array-result ("associative" "copies")
                    :line-result ("polyline" "segments")
                    :platform ("macos" "linux" "windows")
                    :plot-output ("printer" "pdf")
                    :insert-interface ("blocks-palette" "console")
                    :space ("model" "paper" "viewport")))))
    (loop for (id profile targets names inputs facts message severity) in *command-requirements*
          do (assert (and (stringp id) (member profile '(:advanced :portability))
                          targets names inputs facts (stringp message)
                          (member severity '(:warning :error))))
             (loop for (key . values) in facts
                   do (dolist (value values)
                        (pushnew value (getf domains key) :test #'equal))))
    domains))

(defparameter *command-fact-domains* (command-fact-domains))

(defun target-matches-p (target family)
  (case family
    (:native (member target '(:autocad-2022 :autocad-2026 :bricscad-v25 :bricscad-v26 :bricscad-v27)))
    (:autocad (member target '(:autocad-2022 :autocad-2026)))
    (:bricscad (member target '(:bricscad-v25 :bricscad-v26 :bricscad-v27)))
    (otherwise (eq target family))))

(defun solid-trace-p (points)
  ;; Enter after three vertices repeats the third. The final Enter
  ;; terminates the strip in both the triangular and quadrilateral cases.
  (and (= 5 (length points))
       (every #'protocol-point-p (subseq points 0 3))
       (or (protocol-point-p (fourth points)) (equal "" (string-literal (fourth points))))
       (equal "" (string-literal (fifth points)))))

(defun required-inputs-p (inputs args)
  (case inputs
    (:front-text (member (string-literal (first args)) '("_Text" "_All") :test #'equalp))
    (:add-jog (and (= 2 (length args)) (required-inputs-p :selection args)
                   (or (equal "" (string-literal (second args))) (protocol-point-p (second args)))))
    (:solid-strip (solid-trace-p args))
    (:command t)
    (:operand (and args (not (named-p (first args) "NIL"))
                   (not (equal "" (string-literal (first args))))))
    (:selection (and (name-of (first args)) (not (named-p (first args) "NIL"))))
    (otherwise nil)))

(defun check-command-requirements (profile target name args facts issue)
  (when (and facts name)
    (loop for (id scope family commands inputs conditions message severity) in *command-requirements*
          when (and (eq profile scope) (target-matches-p target family)
                    (member name commands :test #'equal)
                    (required-inputs-p inputs (rest args))
                    (loop for (key conflict) in conditions
                          always (equal (getf facts key) conflict)))
            do (funcall issue id (first args) message severity))))
