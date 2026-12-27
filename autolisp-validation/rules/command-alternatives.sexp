;; Independent seed hypotheses; not verified equivalent rewrites.
(:alv-command-alternatives :schema 1 :entries (
  (:id "ERASE-SINGLE" :command "ERASE" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :apis ("entdel") :status :candidate
   :match "Single known live deletable main entity, completed noninteractive selection trace" :obligations "Entity liveness and eligibility; selection and document identity; command termination; no distinct undo/reactor/return requirement"
   :suggestion "Consider ENTDEL for the entity. Check result; ENTDEL can also restore a deleted entity." :references ("AutoLISP Spec / Command Entry: ERASE; Function Entry: ENTDEL"))
  (:id "LINE-SEGMENT" :command "LINE" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :apis ("entmake") :status :candidate
   :match "Exactly one line segment with known endpoints and terminal trace" :obligations "Coordinate frame and point dimensionality; snap and current entity properties; layer/space; result and effects"
   :suggestion "Consider constructing one LINE DXF definition with ENTMAKE after frame conversion." :references ("AutoLISP Spec / Command Entry: LINE; Function Entry: ENTMAKE"))
  (:id "CIRCLE-CENTER-RADIUS" :command "CIRCLE" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :apis ("entmake") :status :candidate
   :match "Known center/radius form, not diameter or tangent prompt" :obligations "Positive radius; plane and OCS; current layer/properties; snap; result and effects"
   :suggestion "Consider ENTMAKE with a CIRCLE definition in its required coordinate frame." :references ("AutoLISP Spec / Command Entry: CIRCLE; Function Entry: ENTMAKE"))
  (:id "ORTHO-EXPLICIT" :command "ORTHO" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :apis ("setvar") :status :candidate
   :match "Explicit on or off state rather than toggle" :obligations "Known existing mode and requested state; target system variable writable; undo and return differences irrelevant or handled"
   :suggestion "Consider (setvar \"ORTHOMODE\" 1) or 0 as appropriate." :references ("AutoLISP Spec / Command Entry: ORTHO; Function Entry: SETVAR; System Variable Entry: ORTHOMODE"))
  (:id "LAYER-SET-CURRENT" :command "LAYER" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :apis ("setvar") :status :candidate
   :match "Only set-current operation on an existing eligible layer" :obligations "Known layer existence and admissible state; no creation or other option; current document; case and naming; result"
   :suggestion "Consider SETVAR CLAYER, not a replacement for other LAYER operations." :references ("AutoLISP Spec / Command Entry: LAYER; Function Entry: SETVAR; System Variable Entry: CLAYER"))
  (:id "REDRAW-CURRENT" :command "REDRAW" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :apis ("redraw") :status :candidate
   :match "Refresh current viewport only" :obligations "Known target viewport context and intended redraw rather than regeneration; result and effects"
   :suggestion "Consider the zero-argument REDRAW function." :references ("AutoLISP Spec / Command Entry: REDRAW; Function Entry: REDRAW"))
  (:id "SETVAR-EXPLICIT" :command "SETVAR" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :apis ("setvar") :status :candidate
   :match "Known variable and explicit value, no query or interactive path" :obligations "Writable variable; normalize units from command to Lisp contract, especially angles; return and side effects"
   :suggestion "Consider SETVAR with a value converted to the Lisp contract." :references ("AutoLISP Spec / Command Entry: SETVAR; Function Entry: SETVAR"))
  (:id "LINE-SEGMENT-ACTIVEX" :command "LINE" :drivers (:command :command-s :vl-cmdf) :family :activex
   :apis ("vla-AddLine") :status :candidate
   :match "Exactly one known segment in a known document/space" :obligations "Host method availability; WCS conversion; property defaults; object return/owner; lifecycle and effects"
   :suggestion "Consider AddLine on the explicitly chosen space object; verify host/platform method contract." :references ("AutoLISP Spec / Command Entry: LINE; ActiveX method contract to verify"))
  (:id "CIRCLE-ACTIVEX" :command "CIRCLE" :drivers (:command :command-s :vl-cmdf) :family :activex
   :apis ("vla-AddCircle") :status :candidate
   :match "Known center/radius form in compatible plane" :obligations "Host and target support; plane and coordinate conversion; object ownership, properties, and failure handling"
   :suggestion "Consider AddCircle on the intended space object." :references ("AutoLISP Spec / Command Entry: CIRCLE; ActiveX method contract to verify"))
  (:id "ZOOM-EXTENTS" :command "ZOOM" :drivers (:command :command-s :vl-cmdf) :family :activex
   :apis ("vla-ZoomExtents") :status :candidate
   :match "Known extents option and visible active document" :obligations "Application and viewport availability; target-defined effect; cannot treat view manipulation as geometry selection"
   :suggestion "Consider ZoomExtents only if view effect is actually intended." :references ("AutoLISP Spec / Command Entry: ZOOM; ActiveX method contract to verify"))
  (:id "QSAVE-CURRENT" :command "QSAVE" :drivers (:command :command-s :vl-cmdf) :family :activex
   :apis ("vla-Save") :status :candidate
   :match "Known already named current document, no prompts" :obligations "Document identity, writable path, save format and event behavior, dirty state; no SAVEAS prompt"
   :suggestion "Consider Save on explicitly selected document; do not assume same prompt behavior for unnamed drawing." :references ("AutoLISP Spec / Command Entry: QSAVE; ActiveX method contract to verify"))
  (:id "EXPLODE-OBJECT" :command "EXPLODE" :drivers (:command :command-s :vl-cmdf) :family :activex
   :apis ("vla-Explode" "vla-Delete") :status :candidate
   :match "Known explodable object and intended removal of source" :obligations "Class eligibility, output identity, object ownership/properties, event and undo behavior, deletion only after verified success"
   :suggestion "Review Explode result and original object lifetime; do not unconditionally delete." :references ("AutoLISP Spec / Command Entry: EXPLODE; ActiveX method contract to verify"))
  (:id "UNDO-ACTUAL" :command "UNDO" :drivers (:command :command-s :vl-cmdf) :family :none
   :apis () :status :no-direct-alternative
   :match "Undo an earlier drawing change" :obligations "Undo marks do not undo; no direct replacement established"
   :suggestion "Keep command or redesign transaction semantics; no direct-API warning." :references ("AutoLISP Spec / Command Entry: UNDO"))
  (:id "STRETCH-SELECTION" :command "STRETCH" :drivers (:command :command-s :vl-cmdf) :family :none
   :apis () :status :no-direct-alternative
   :match "Crossing-selection stretch with dependent geometry" :obligations "No general simple equivalent established; requires geometry-specific reconstruction"
   :suggestion "Retain command or design and test a geometry algorithm; no direct-API warning." :references ("AutoLISP Spec / Command Entry: STRETCH"))
))
