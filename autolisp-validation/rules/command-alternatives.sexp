;; Operation inventory. Target evidence is separate.
(:alv-command-alternatives :schema 2 :entries (
  (:id "ERASE-SINGLE" :command "ERASE" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("ENTITY" "END")
   :apis ("entdel") :status :candidate
   :match "Single known live deletable main entity, completed noninteractive selection trace" :obligations "Entity liveness and eligibility; selection and document identity; command termination; no distinct undo/reactor/return requirement"
   :suggestion "Consider ENTDEL for the entity. Check result; ENTDEL can also restore a deleted entity." :references ("AutoLISP Spec / Command Entry: ERASE; Function Entry: ENTDEL"))
  (:id "LINE-SEGMENT" :command "LINE" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("POINT" "POINT" "END")
   :apis ("entmake") :status :candidate
   :match "Exactly one line segment with known endpoints and terminal trace" :obligations "Coordinate frame and point dimensionality; snap and current entity properties; layer/space; result and effects"
   :suggestion "Consider constructing one LINE DXF definition with ENTMAKE after frame conversion." :references ("AutoLISP Spec / Command Entry: LINE; Function Entry: ENTMAKE"))
  (:id "CIRCLE-CENTER-RADIUS" :command "CIRCLE" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("CENTER" "RADIUS")
   :apis ("entmake") :status :candidate
   :match "Known center/radius form, not diameter or tangent prompt" :obligations "Positive radius; plane and OCS; current layer/properties; snap; result and effects"
   :suggestion "Consider ENTMAKE with a CIRCLE definition in its required coordinate frame." :references ("AutoLISP Spec / Command Entry: CIRCLE; Function Entry: ENTMAKE"))
  (:id "ORTHO-EXPLICIT" :command "ORTHO" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("ON-OFF")
   :apis ("setvar") :status :candidate
   :match "Explicit on or off state rather than toggle" :obligations "Known existing mode and requested state; target system variable writable; undo and return differences irrelevant or handled"
   :suggestion "Consider (setvar \"ORTHOMODE\" 1) or 0 as appropriate." :references ("AutoLISP Spec / Command Entry: ORTHO; Function Entry: SETVAR; System Variable Entry: ORTHOMODE"))
  (:id "LAYER-SET-CURRENT" :command "LAYER" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("SET" "LAYER" "END")
   :apis ("setvar") :status :candidate
   :match "Only set-current operation on an existing eligible layer" :obligations "Known layer existence and admissible state; no creation or other option; current document; case and naming; result"
   :suggestion "Consider SETVAR CLAYER, not a replacement for other LAYER operations." :references ("AutoLISP Spec / Command Entry: LAYER; Function Entry: SETVAR; System Variable Entry: CLAYER"))
  (:id "REDRAW-CURRENT" :command "REDRAW" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("NONE")
   :apis ("redraw") :status :candidate
   :match "Refresh current viewport only" :obligations "Known target viewport context and intended redraw rather than regeneration; result and effects"
   :suggestion "Consider the zero-argument REDRAW function." :references ("AutoLISP Spec / Command Entry: REDRAW; Function Entry: REDRAW"))
  (:id "SETVAR-EXPLICIT" :command "SETVAR" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("SYSVAR" "VALUE")
   :apis ("setvar") :status :candidate
   :match "Known variable and explicit value, no query or interactive path" :obligations "Writable variable; normalize units from command to Lisp contract, especially angles; return and side effects"
   :suggestion "Consider SETVAR with a value converted to the Lisp contract." :references ("AutoLISP Spec / Command Entry: SETVAR; Function Entry: SETVAR"))
  (:id "LINE-SEGMENT-ACTIVEX" :command "LINE" :drivers (:command :command-s :vl-cmdf) :family :activex
   :trace ("POINT" "POINT" "END")
   :apis ("vla-AddLine") :status :candidate
   :match "Exactly one known segment in a known document/space" :obligations "Host method availability; WCS conversion; property defaults; object return/owner; lifecycle and effects"
   :suggestion "Consider AddLine on the explicitly chosen space object; verify host/platform method contract." :references ("AutoLISP Spec / Command Entry: LINE; ActiveX method contract to verify"))
  (:id "CIRCLE-ACTIVEX" :command "CIRCLE" :drivers (:command :command-s :vl-cmdf) :family :activex
   :trace ("CENTER" "RADIUS")
   :apis ("vla-AddCircle") :status :candidate
   :match "Known center/radius form in compatible plane" :obligations "Host and target support; plane and coordinate conversion; object ownership, properties, and failure handling"
   :suggestion "Consider AddCircle on the intended space object." :references ("AutoLISP Spec / Command Entry: CIRCLE; ActiveX method contract to verify"))
  (:id "ZOOM-EXTENTS" :command "ZOOM" :drivers (:command :command-s :vl-cmdf) :family :activex
   :trace ("EXTENTS")
   :apis ("vla-ZoomExtents") :status :candidate
   :match "Known extents option and visible active document" :obligations "Application and viewport availability; target-defined effect; cannot treat view manipulation as geometry selection"
   :suggestion "Consider ZoomExtents only if view effect is actually intended." :references ("AutoLISP Spec / Command Entry: ZOOM; ActiveX method contract to verify"))
  (:id "QSAVE-CURRENT" :command "QSAVE" :drivers (:command :command-s :vl-cmdf) :family :activex
   :trace ("NONE")
   :apis ("vla-Save") :status :candidate
   :match "Known already named current document, no prompts" :obligations "Document identity, writable path, save format and event behavior, dirty state; no SAVEAS prompt"
   :suggestion "Consider Save on explicitly selected document; do not assume same prompt behavior for unnamed drawing." :references ("AutoLISP Spec / Command Entry: QSAVE; ActiveX method contract to verify"))
  (:id "EXPLODE-OBJECT" :command "EXPLODE" :drivers (:command :command-s :vl-cmdf) :family :activex
   :trace ("ENTITY" "END")
   :apis ("vla-Explode" "vla-Delete") :status :candidate
   :match "Known explodable object and intended removal of source" :obligations "Class eligibility, output identity, object ownership/properties, event and undo behavior, deletion only after verified success"
   :suggestion "Review Explode result and original object lifetime; do not unconditionally delete." :references ("AutoLISP Spec / Command Entry: EXPLODE; ActiveX method contract to verify"))
  (:id "UNDO-ACTUAL" :command "UNDO" :drivers (:command :command-s :vl-cmdf) :family :none
   :trace ("COUNT")
   :apis () :status :no-direct-alternative
   :match "Undo an earlier drawing change" :obligations "Undo marks do not undo; no direct replacement established"
   :suggestion "Keep command or redesign transaction semantics; no direct-API warning." :references ("AutoLISP Spec / Command Entry: UNDO"))
  (:id "STRETCH-SELECTION" :command "STRETCH" :drivers (:command :command-s :vl-cmdf) :family :none
   :trace ("CROSSING" "END" "BASE" "POINT")
   :apis () :status :no-direct-alternative
   :match "Crossing-selection stretch with dependent geometry" :obligations "No general simple equivalent established; requires geometry-specific reconstruction"
   :suggestion "Retain command or design and test a geometry algorithm; no direct-API warning." :references ("AutoLISP Spec / Command Entry: STRETCH"))
  (:id "GRID-EXPLICIT" :command "GRID" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("ON-OFF")
   :apis ("setvar") :status :candidate
   :match "Switch the grid display without changing spacing" :obligations "GRIDMODE writable in the active viewport"
   :suggestion "Review setvar only after target and effect checks." :references ("AutoLISP Spec / Command Entry: GRID"))
  (:id "SNAP-EXPLICIT" :command "SNAP" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("ON-OFF")
   :apis ("setvar") :status :candidate
   :match "Toggle snapping with an explicit state" :obligations "SNAPMODE writable and no SNAPUNIT change"
   :suggestion "Review setvar only after target and effect checks." :references ("AutoLISP Spec / Command Entry: SNAP"))
  (:id "LIMITS-CHECK" :command "LIMITS" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("ON-OFF")
   :apis ("setvar") :status :candidate
   :match "Change limit checking only" :obligations "LIMCHECK writable and bounds unchanged"
   :suggestion "Review setvar only after target and effect checks." :references ("AutoLISP Spec / Command Entry: LIMITS"))
  (:id "LIMITS-BOUNDS" :command "LIMITS" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("POINT" "POINT")
   :apis ("setvar") :status :candidate
   :match "Supply both limit corners" :obligations "LIMMIN and LIMMAX frame, ordering and partial failure"
   :suggestion "Review setvar only after target and effect checks." :references ("AutoLISP Spec / Command Entry: LIMITS"))
  (:id "SETVAR-ORTHOMODE" :command "SETVAR" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("ORTHOMODE" "BIT")
   :apis ("setvar") :status :candidate
   :match "Write an explicit integer zero or one" :obligations "Writable ORTHOMODE and unchanged drawing identity"
   :suggestion "Review setvar only after target and effect checks." :references ("AutoLISP Spec / Command Entry: SETVAR"))
  (:id "SETVAR-ANGLE" :command "SETVAR" :drivers (:command :command-s :vl-cmdf) :family :none
   :trace ("ANGBASE" "ANGLE")
   :apis () :status :no-direct-alternative
   :match "Set angle base through a command prompt" :obligations "Command and API angle units may differ"
   :suggestion "Keep the command for this trace." :references ("AutoLISP Spec / Command Entry: SETVAR"))
  (:id "LAYER-MAKE" :command "LAYER" :drivers (:command :command-s :vl-cmdf) :family :none
   :trace ("MAKE" "LAYER" "END")
   :apis () :status :no-direct-alternative
   :match "Create and select a layer" :obligations "CLAYER alone cannot create a missing layer"
   :suggestion "Keep the command for this trace." :references ("AutoLISP Spec / Command Entry: LAYER"))
  (:id "LAYER-COLOR" :command "LAYER" :drivers (:command :command-s :vl-cmdf) :family :activex
   :trace ("COLOR" "COLOR-NUMBER" "LAYER" "END")
   :apis ("vla-put-Color") :status :candidate
   :match "Change one layer color" :obligations "Resolve layer identity, ACI encoding and property events"
   :suggestion "Review vla-put-Color only after target and effect checks." :references ("AutoLISP Spec / Command Entry: LAYER"))
  (:id "CIRCLE-DIAMETER" :command "CIRCLE" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("CENTER" "DIAMETER" "LENGTH")
   :apis ("entmake") :status :candidate
   :match "Circle specified by diameter" :obligations "Convert positive diameter to radius and preserve plane and snaps"
   :suggestion "Review entmake only after target and effect checks." :references ("AutoLISP Spec / Command Entry: CIRCLE"))
  (:id "CIRCLE-TANGENT" :command "CIRCLE" :drivers (:command :command-s :vl-cmdf) :family :none
   :trace ("TTR" "PICK" "PICK" "RADIUS")
   :apis () :status :no-direct-alternative
   :match "Construct a tangent circle" :obligations "Tangency solution depends on pick points and geometry"
   :suggestion "Keep the command for this trace." :references ("AutoLISP Spec / Command Entry: CIRCLE"))
  (:id "LINE-CHAIN" :command "LINE" :drivers (:command :command-s :vl-cmdf) :family :none
   :trace ("POINT" "POINT" "POINT" "END")
   :apis () :status :no-direct-alternative
   :match "Several connected line segments" :obligations "One LINE entity cannot represent the whole chain"
   :suggestion "Keep the command for this trace." :references ("AutoLISP Spec / Command Entry: LINE"))
  (:id "ERASE-ALL" :command "ERASE" :drivers (:command :command-s :vl-cmdf) :family :none
   :trace ("ALL" "END")
   :apis () :status :no-direct-alternative
   :match "Select every eligible entity" :obligations "ENTDEL alone does not reproduce selection filters"
   :suggestion "Keep the command for this trace." :references ("AutoLISP Spec / Command Entry: ERASE"))
  (:id "ZOOM-WINDOW" :command "ZOOM" :drivers (:command :command-s :vl-cmdf) :family :activex
   :trace ("WINDOW" "POINT" "POINT")
   :apis ("vla-ZoomWindow") :status :candidate
   :match "Zoom to an explicit window" :obligations "Active viewport and WCS conversion on a COM host"
   :suggestion "Review vla-ZoomWindow only after target and effect checks." :references ("AutoLISP Spec / Command Entry: ZOOM"))
  (:id "ZOOM-PREVIOUS" :command "ZOOM" :drivers (:command :command-s :vl-cmdf) :family :activex
   :trace ("PREVIOUS")
   :apis ("vla-ZoomPrevious") :status :candidate
   :match "Restore previous view" :obligations "Known view stack and active document"
   :suggestion "Review vla-ZoomPrevious only after target and effect checks." :references ("AutoLISP Spec / Command Entry: ZOOM"))
  (:id "MOVE-SINGLE" :command "MOVE" :drivers (:command :command-s :vl-cmdf) :family :activex
   :trace ("ENTITY" "END" "POINT" "POINT")
   :apis ("vla-Move") :status :candidate
   :match "Translate a single object" :obligations "Transform base and destination to WCS and preserve dependencies"
   :suggestion "Review vla-Move only after target and effect checks." :references ("AutoLISP Spec / Command Entry: MOVE"))
  (:id "COPY-SINGLE" :command "COPY" :drivers (:command :command-s :vl-cmdf) :family :activex
   :trace ("ENTITY" "END" "POINT" "POINT" "END")
   :apis ("vla-Copy" "vla-Move") :status :candidate
   :match "Copy then displace one entity" :obligations "Single copy mode, ownership, undo grouping and displacement"
   :suggestion "Review vla-Copy vla-Move only after target and effect checks." :references ("AutoLISP Spec / Command Entry: COPY"))
  (:id "ROTATE-SINGLE" :command "ROTATE" :drivers (:command :command-s :vl-cmdf) :family :activex
   :trace ("ENTITY" "END" "POINT" "ANGLE")
   :apis ("vla-Rotate") :status :candidate
   :match "Rotate one object by a supplied angle" :obligations "Plane, base point, angular units and direction"
   :suggestion "Review vla-Rotate only after target and effect checks." :references ("AutoLISP Spec / Command Entry: ROTATE"))
  (:id "POINT-SINGLE" :command "POINT" :drivers (:command :command-s :vl-cmdf) :family :autolisp
   :trace ("POINT")
   :apis ("entmake") :status :candidate
   :match "Create one point" :obligations "Current entity defaults, coordinate system and snap state"
   :suggestion "Review entmake only after target and effect checks." :references ("AutoLISP Spec / Command Entry: POINT"))
  (:id "REGEN-ACTIVE" :command "REGEN" :drivers (:command :command-s :vl-cmdf) :family :activex
   :trace ("NONE")
   :apis ("vla-Regen") :status :candidate
   :match "Regenerate the current viewport" :obligations "Active document, viewport scope and COM availability"
   :suggestion "Review vla-Regen only after target and effect checks." :references ("AutoLISP Spec / Command Entry: REGEN"))
  (:id "PURGE-ALL" :command "PURGE" :drivers (:command :command-s :vl-cmdf) :family :activex
   :trace ("ALL" "WILDCARD" "NO")
   :apis ("vla-PurgeAll") :status :candidate
   :match "Purge unused definitions" :obligations "Nested purge passes, confirmation and exclusions"
   :suggestion "Review vla-PurgeAll only after target and effect checks." :references ("AutoLISP Spec / Command Entry: PURGE"))
))
