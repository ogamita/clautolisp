;;;; The independent tui-core module (TUI module spec §10) lives in its own
;;;; standalone .asd. Load it here at read time so that every dependent naming
;;;; "tui-core" (the umbrella clautolisp system, the ncurses UI, the curses /
;;;; charms backends) resolves it — in every context that loads clautolisp.asd,
;;;; with no source-registry configuration required.
(asdf:load-asd (merge-pathnames "autolisp-debug-ui-tui/tui-core.asd"
                                (or *load-truename* *default-pathname-defaults*)))

(asdf:defsystem "clautolisp"
  :description "Aggregate clautolisp implementation systems."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-reader"
               "clautolisp/autolisp-source-map"
               "clautolisp/autolisp-runtime"
               "clautolisp/drawing"
               "clautolisp/autolisp-host"
               "clautolisp/cador"
               "clautolisp/cadtui"
               "clautolisp/autolisp-builtins-core"
               "clautolisp/autolisp-cli"
               "clautolisp/autolisp-dcl"
               "clautolisp/autolisp-opendcl"
               "clautolisp/autolisp-file-compat"
               "clautolisp/autolisp-init-files"
               "clautolisp/autolisp-debug"
               "clautolisp/autolisp-inspect"
               "clautolisp/autolisp-sedit"
               "clautolisp/autolisp-interactor"
               "clautolisp/autolisp-debug-ui"
               "clautolisp/autolisp-debug-ui-dumb"
               "tui-core"
               "clautolisp/autolisp-debug-ui-ncurses")
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-reader"
  :description "AutoLISP reader subsystem for clautolisp."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("uiop"
               ;; Source of truth for the single-octet code-page tables
               ;; the built-in codec falls back to when the host CL ships
               ;; no codec of its own (cp1252-codec-host-independent).
               "babel"
               "trivial-gray-streams")
  :serial t
  :components
  ((:file "autolisp-reader/source/package")
   (:file "autolisp-reader/source/model")
   (:file "autolisp-reader/source/dialect")
   (:file "autolisp-reader/source/external-format")
   (:file "autolisp-reader/source/input")
   (:file "autolisp-reader/source/tokenizer")
   (:file "autolisp-reader/source/parser")
   (:file "autolisp-reader/source/api"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-reader/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-source-map"
  :description "Source-position map carrying reader positions into the runtime (debugger §3)."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-reader")
  :serial t
  :components
  ((:file "autolisp-source-map/source/package")
   (:file "autolisp-source-map/source/source-map"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-source-map/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/configuration"
  :description "Where clautolisp's configuration files live (XDG resolution)."
  :author "Claude"
  :license "AGPL-3.0"
  :depends-on ("uiop")
  :serial t
  :components
  ((:file "configuration/source/package")
   (:file "configuration/source/xdg"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/configuration/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-compiler"
  :description "AutoLISP-to-Common-Lisp transpiler (compiler.issue, Tier 2)."
  :author "Claude"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-runtime")
  :serial t
  :components
  ((:file "autolisp-compiler/source/package")
   (:file "autolisp-compiler/source/transpile")
   (:file "autolisp-compiler/source/compile-function")
   (:file "autolisp-compiler/source/compile-file"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-compiler/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-runtime"
  :description "Core AutoLISP runtime object model for clautolisp."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-reader" "clautolisp/autolisp-source-map" "uiop"
               "bordeaux-threads")
  :serial t
  :components
  ((:file "autolisp-runtime/source/package")
   (:file "autolisp-runtime/source/pathname-mapping")
   (:file "autolisp-runtime/source/model")
   (:file "autolisp-runtime/source/terminal-color")
   (:file "autolisp-runtime/source/aci-palette")
   (:file "autolisp-runtime/source/portability")
   (:file "autolisp-runtime/source/text-metrics")
   (:file "autolisp-runtime/source/autocad-symbol-names")
   (:file "autolisp-runtime/source/operator-availability")
   (:file "autolisp-runtime/source/operator-versions")
   (:file "autolisp-runtime/source/wildcards")
   (:file "autolisp-runtime/source/api")
   (:file "autolisp-runtime/source/scheduler")
   (:file "autolisp-runtime/source/ontology"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-runtime/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-host"
  :description "Host Abstraction Layer (HAL) and NullHost backend for clautolisp."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-runtime")
  :serial t
  :components
  ((:file "autolisp-host/source/package")
   (:file "autolisp-host/source/protocol")
   (:file "autolisp-host/source/nihil")
   ;; analytic curve model shared by vlax-curve-* and the cador ActiveX
   ;; geometric properties (cador-curve-length-and-sampling.issue)
   (:file "autolisp-host/source/curve-geometry")
   (:file "autolisp-host/source/smooth-curves")
   (:file "autolisp-host/source/enclosed-area")
   (:file "autolisp-host/source/view-variables"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-host/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/drawing"
  :description "The drawing value object: a first-class, backend-independent CAD drawing database (Phase 17a)."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-runtime")
  :serial t
  :components
  ((:static-file "drawing/template/empty-drawing.dxf")
   (:file "drawing/source/package")
   (:file "drawing/source/model")
   (:file "drawing/source/conditions")
   (:file "drawing/source/code-page-tables")
   (:file "drawing/source/code-pages")
   (:file "drawing/source/api")
   (:file "drawing/source/changes")
   (:file "drawing/source/entity-families")
   (:file "drawing/source/dictionary")
   (:file "drawing/source/insertion")
   (:file "drawing/source/persistence")
   (:file "drawing/source/dxf-layout")
   (:file "drawing/source/dxf-old-formats")
   (:file "drawing/source/dxf")
   (:file "drawing/source/acis")
   (:file "drawing/source/dxf-release-12"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/drawing/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/drawing-dwg"
  :description "DWG codec backed by the vendored libredwg via a CFFI'd C shim (Phase 17e). Optional: NOT part of the core clautolisp aggregate; requires the libredwg shim built (make build-libredwg) and CFFI."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/drawing" "cffi" "uiop")
  :serial t
  :components
  ((:file "drawing-dwg/source/package")
   (:file "drawing-dwg/source/bindings")
   (:file "drawing-dwg/source/codec"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/drawing-dwg/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/drawing-dwg/tests"
  :description "Tests for the clautolisp DWG codec (libredwg)."
  :author "Codex"
  :license "AGPL-3.0"
  ;; cador: the default objects the CADs listed for their own templates, which
  ;; a vendor .dwt read here is checked against (dwg-reads-vendor-templates)
  :depends-on ("clautolisp/drawing-dwg" "clautolisp/cador" "fiveam")
  :serial t
  :components
  ((:file "drawing-dwg/tests/package")
   (:file "drawing-dwg/tests/test-harness")
   (:file "drawing-dwg/tests/dwg-tests")
   (:file "drawing-dwg/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.drawing.dwg.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/cador"
  :description "In-memory deterministic CAD-database backend (cador) for clautolisp."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-host" "clautolisp/autolisp-runtime"
               "clautolisp/drawing" "cffi" "babel")
  :serial t
  :components
  ((:file "cador/source/package")
   (:file "cador/source/model")
   (:file "cador/source/document-api")
   (:file "cador/source/sysvar-catalogue")
   (:file "cador/source/sysvar-validation-data")
   (:file "cador/source/template-defaults")
   (:file "cador/source/sysvar-scopes")
   (:file "cador/source/sysvars")
   (:file "cador/source/api")
   (:file "cador/source/entity-api")
   (:file "cador/source/selection-api")
   (:file "cador/source/default-objects")
   (:file "cador/source/dictionary-api")
   (:file "cador/source/layouts")
   (:file "cador/source/dictionary-variables")
   (:file "cador/source/table-api")
   (:file "cador/source/bounding-box")
   (:file "cador/source/sysvar-api")
   (:file "cador/source/registry-native")
   (:file "cador/source/registry-api")
   (:file "cador/source/bricscad-sysvar-overrides")
   (:file "cador/source/command-log")
   (:file "cador/source/prompt-api")
   ;; embedded at compile time by the next source
   (:static-file "cador/data/cad-commands.sexp")
   (:file "cador/source/command-api")
   (:file "cador/source/insert-file")
   (:file "cador/source/command-geometry")
   (:file "cador/source/intersect")
   (:file "cador/source/command-draw")
   (:file "cador/source/command-modify")
   (:file "cador/source/command-array")
   (:file "cador/source/command-edit")
   (:file "cador/source/command-hatch")
   (:file "cador/source/command-builtins")
   (:file "cador/source/command-file")
   (:file "cador/source/undo")
   (:file "cador/source/viewports")
   (:file "cador/source/getcname")
   ;; the data files the next sources embed at compile time: a change
   ;; to one recompiles them
   (:static-file "cador/data/aliases.sexp")
   (:file "cador/source/command-aliases")
   (:static-file "cador/data/option-keywords.sexp")
   (:file "cador/source/option-keywords")
   (:file "cador/source/com-progids")
   (:file "cador/source/vlax-api")
   ;; Document.TextStyles (activex-emulation-1)
   (:file "cador/source/text-styles")
   ;; GETPROPERTYVALUE ... (activex-emulation-1)
   (:file "cador/source/object-properties")
   ;; The services of Application and Document (activex-emulation-2).
   (:file "cador/source/document-services")
   (:file "cador/source/document-collections")
   (:file "cador/source/mtext-layout")
   (:file "cador/source/entity-creation")
   (:file "cador/source/dimension-layout")
   (:file "cador/source/dimension-creation")
   (:file "cador/source/entity-transform")
   (:file "cador/source/entity-methods")
   (:file "cador/source/ldata")
   (:file "cador/source/entity-properties")
   (:file "cador/source/entity-fits")
   (:file "cador/source/dimension-properties")
   (:file "cador/source/entity-part-methods")
   (:file "cador/source/spline-changes")
   (:file "cador/source/attribute-lines")
   (:file "cador/source/entmake-annotation")
   (:file "cador/source/entmake-hatch")
   (:file "cador/source/entmake-objects")
   (:file "cador/source/entmake-solids")
   (:file "cador/source/command-pedit")
   (:file "cador/source/current-properties")
   (:file "cador/source/command-ucs")
   (:file "cador/source/command-last-point")
   (:file "cador/source/typed-input")
   (:file "cador/source/command-group")
   (:file "cador/source/record-properties")
   (:file "cador/source/command-layer")
   (:file "cador/source/record-rename")
   (:file "cador/source/command-settings")
   (:file "cador/source/command-dimension")
   (:file "cador/source/command-dim-mode")
   (:file "cador/source/command-leader")
   (:file "cador/source/command-quick-dimension")
   (:file "cador/source/command-layer-tools")
   (:file "cador/source/command-viewport-layers")
   (:file "cador/source/bricscad-functions")
   (:file "cador/source/annotative-objects")
   (:file "cador/source/multileaders")
   (:file "cador/source/mleader-style")
   (:file "cador/source/leader-blocks")
   (:file "cador/source/tables")
   (:file "cador/source/table-contents")
   (:file "cador/source/fields")
   (:file "cador/source/explode")
   (:file "cador/source/command-more")
   (:file "cador/source/command-draw-order")
   (:file "cador/source/sortents-table")
   (:file "cador/source/common-members")
   (:file "cador/source/preferences")
   (:file "cador/source/record-members")
   (:file "cador/source/external-references")
   (:file "cador/source/command-view")
   (:file "cador/source/layout-viewports")
   (:file "cador/source/layout-ucs")
   (:file "cador/source/command-dview")
   (:file "cador/source/command-viewport-size")
   (:file "cador/source/viewport-clip")
   (:file "cador/source/layout-files")
   (:file "cador/source/command-zoom")
   (:file "cador/source/command-inquiry")
   (:file "cador/source/command-draw-options")
   (:file "cador/source/command-edit-options")
   (:file "cador/source/command-fillet")
   (:file "cador/source/command-trim")
   (:file "cador/source/command-trim-curves")
   (:file "cador/source/command-trim-hatch")
   (:file "cador/source/explode-hatch")
   (:file "cador/source/command-meshes")
   (:file "cador/source/command-hide-export")
   (:file "cador/source/command-text-cloud")
   (:file "cador/source/plot-page")
   (:file "cador/source/plot-pictures")
   (:file "cador/source/plot-styles")
   (:file "cador/source/pdf-file")
   (:file "cador/source/command-plot")
   (:file "cador/source/command-export")
   (:file "cador/source/plot-activex")
   (:file "cador/source/command-spacing-similar")
   (:file "cador/source/command-names-scales")
   (:file "cador/source/command-script")
   (:file "cador/source/dimension-breaks")
   (:file "cador/source/dimension-marks")
   (:file "cador/source/command-stretch")
   (:file "cador/source/command-overkill")
   (:file "cador/source/command-attext")
   (:file "cador/source/command-attedit")
   (:file "cador/source/command-blend")
   (:file "cador/source/command-mledit")
   (:file "cador/source/command-mleader")
   (:file "cador/source/command-mtext")
   (:file "cador/source/command-clipboard")
   (:file "cador/source/command-list")
   (:file "cador/source/command-reports")
   (:file "cador/source/command-snaps")
   (:file "cador/source/layer-states")
   (:file "cador/source/area-around")
   (:file "cador/source/hatch-association")
   (:file "cador/source/command-hatch-options")
   (:file "cador/source/subentities")
   (:file "cador/source/selection-methods")
   (:file "cador/source/command-pedit-options")
   (:file "cador/source/command-convert")
   (:file "cador/source/command-image")
   (:file "cador/source/raster-images")
   (:file "cador/source/command-xclip")
   (:file "cador/source/plot-gradients")
   (:file "cador/source/command-table")
   (:file "cador/source/command-refedit")
   (:file "cador/source/command-hyperlink")
   (:file "cador/source/command-visual-style")
   (:file "cador/source/command-mirror3d")
   (:file "cador/source/command-annotation")
   (:file "cador/source/command-block-editor")
   (:file "cador/source/center-marks")
   (:file "cador/source/associative-arrays")
   (:file "cador/source/dimension-associations")
   (:file "cador/source/space-curves")
   (:file "cador/source/regions")
   (:file "cador/source/solids")
   (:file "cador/source/lofted-faces")
   (:file "cador/source/entity-members")
   (:file "cador/source/solid-booleans")
   (:file "cador/source/solid-meetings")
   (:file "cador/source/lofted-meetings")
   (:file "cador/source/solid-seams")
   (:file "cador/source/farther-faces")
   (:file "cador/source/sheet-booleans")
   (:file "cador/source/solid-commands")
   (:file "cador/source/command-solid-booleans")
   (:file "cador/source/swept-along-curves")
   (:file "cador/source/command-solid-paths")
   (:file "cador/source/solid-mesh")
   (:file "cador/source/command-solid-files")
   (:file "cador/source/application-members")
   (:file "cador/source/table-members")
   (:file "cador/source/table-arguments")
   (:file "cador/source/viewport-members")
   (:file "cador/source/section-objects")
   (:file "cador/source/command-section-plane")
   (:file "cador/source/command-hatch-edges")
   (:file "cador/source/command-mesh-objects")
   (:file "cador/source/command-entity-data")
   (:file "cador/source/command-loft")
   (:file "cador/source/command-loft-along")
   (:file "cador/source/command-surfaces")
   (:file "cador/source/command-sheet-booleans")
   (:file "cador/source/command-swept-surfaces")
   (:file "cador/source/solid-edges")
   (:file "cador/source/command-solid-edges")
   (:file "cador/source/command-fit")
   (:file "cador/source/command-map-trim")
   (:file "cador/source/command-direct-modelling")
   (:file "cador/source/command-presspull")
   (:file "cador/source/command-surface-modelling")
   (:file "cador/source/command-imprint")
   (:file "cador/source/command-project-geometry")
   (:file "cador/source/command-mesh-primitives")
   (:file "cador/source/command-mesh-edits")
   (:file "cador/source/command-underlay")
   (:file "cador/source/command-visual-styles")
   (:file "cador/source/command-align-space")
   (:file "cador/source/command-block-to-xref")
   (:file "cador/source/solid-profiles")
   (:file "cador/source/command-solid-profiles")
   (:file "cador/source/command-clip-attach")
   (:file "cador/source/command-connect")
   (:file "cador/source/command-solid-stretch")
   (:file "cador/source/command-solid-twist")
   (:file "cador/source/solid-picks")
   (:file "cador/source/view-picks")
   (:file "cador/source/command-planes")
   (:file "cador/source/section-settings")
   (:file "cador/source/section-geometry")
   (:file "cador/source/command-measure")
   (:file "cador/source/drawn-extents")
   (:file "cador/source/tolerances")
   (:file "cador/source/release-12")
   ;; ObjectDBX side documents (drawing-database-api 17g)
   (:file "cador/source/objectdbx")
   (:file "cador/source/side-drawings")
   (:file "cador/source/linetype-files"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/cador/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/cadtui"
  :description "Textual UI-tree host presenting CAD objects and the CAD
application for headless interactive/scriptable testing (generalises cador)."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-runtime" "clautolisp/autolisp-dcl"
               "clautolisp/autolisp-interactor" "clautolisp/drawing")
  :serial t
  :components
  ((:file "cadtui/source/package")
   (:file "cadtui/source/model")
   (:file "cadtui/source/dump")
   (:file "cadtui/source/builders")
   (:file "cadtui/source/menu-band")
   (:file "cadtui/source/address")
   (:file "cadtui/source/classify")
   (:file "cadtui/source/parser")
   (:file "cadtui/source/dcl-bridge")
   (:file "cadtui/source/console-runtime")
   (:file "cadtui/source/cad-view")
   (:file "cadtui/source/locale")
   (:file "cadtui/source/dispatch")
   (:file "cadtui/source/console-interactor")
   (:file "cadtui/source/render"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/cadtui/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-dcl"
  :description "Dialog Control Language (DCL) implementation for clautolisp."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-runtime" "tui-core")
  :serial t
  :components
  ((:file "autolisp-dcl/source/package")
   (:file "autolisp-dcl/source/model")
   (:file "autolisp-dcl/source/parser")
   (:file "autolisp-dcl/source/tile-values")
   (:file "autolisp-dcl/source/runtime")
   (:file "autolisp-dcl/source/sexp-wire")
   (:file "autolisp-dcl/source/subprocess-renderer")
   (:file "autolisp-dcl/source/terminal")
   (:file "autolisp-dcl/source/ncurses-renderer"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-dcl/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-opendcl"
  :description "OpenDCL for clautolisp: project files, protocol with renderers."
  :author "Claude"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-runtime" "clautolisp/autolisp-dcl"
               ;; the command OPENDCL; how LOAD finds a file
               "clautolisp/cador" "clautolisp/autolisp-builtins-core"
               "babel")
  :serial t
  :components
  ((:file "autolisp-opendcl/source/package")
   (:file "autolisp-opendcl/source/property-names")
   (:file "autolisp-opendcl/source/inflate")
   (:file "autolisp-opendcl/source/deflate")
   (:file "autolisp-opendcl/source/project-reader")
   (:file "autolisp-opendcl/source/image-files")
   (:file "autolisp-opendcl/source/jpeg")
   (:file "autolisp-opendcl/source/tiff")
   (:file "autolisp-opendcl/source/plot-pictures")
   (:file "autolisp-opendcl/source/wire")
   (:file "autolisp-opendcl/source/runtime")
   (:file "autolisp-opendcl/source/list-controls")
   (:file "autolisp-opendcl/source/cad-combos")
   (:file "autolisp-opendcl/source/image-combos")
   (:file "autolisp-opendcl/source/pictures")
   (:file "autolisp-opendcl/source/slides")
   (:file "autolisp-opendcl/source/hatch")
   (:file "autolisp-opendcl/source/drawing-files")
   (:file "autolisp-opendcl/source/pages")
   (:file "autolisp-opendcl/source/file-dialogs")
   (:file "autolisp-opendcl/source/drag-and-drop")
   (:file "autolisp-opendcl/source/list-views")
   (:file "autolisp-opendcl/source/block-lines")
   (:file "autolisp-opendcl/source/blocks")
   (:file "autolisp-opendcl/source/grids")
   (:file "autolisp-opendcl/source/trees")
   (:file "autolisp-opendcl/source/values")
   (:file "autolisp-opendcl/source/choices")
   (:file "autolisp-opendcl/source/forms")
   (:file "autolisp-opendcl/source/text-boxes")
   (:file "autolisp-opendcl/source/general-functions")
   (:file "autolisp-opendcl/source/insertions")
   (:file "autolisp-opendcl/source/project-writer")
   (:file "autolisp-opendcl/source/projects")
   (:file "autolisp-opendcl/source/image-lists")
   (:file "autolisp-opendcl/source/binary-files"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-opendcl/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-builtins-core"
  :description "Initial core builtin registry for clautolisp."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/configuration" "clautolisp/autolisp-runtime"
               "clautolisp/autolisp-host"
               "clautolisp/autolisp-dcl"
               "clautolisp/autolisp-sedit"
               ;; clal-sedit recalls a file-loaded function's source by its
               ;; recorded position (POSITION-OF); sedit-bugs-and-design.issue.
               "clautolisp/autolisp-source-map"
               ;; the regular expressions of ACET-STR-FIND / -REPLACE
               ;; (acet-regex.lisp parses the products' syntax and hands
               ;; cl-ppcre a parse tree; deferred-acet-regex)
               "cl-ppcre"
               "uiop")
  :serial t
  :components
  ((:file "autolisp-builtins-core/source/package")
   (:file "autolisp-builtins-core/source/secureload")
   (:file "autolisp-builtins-core/source/acet-regex")
   ;; the measured ActiveX constant table (generated from probe-activex-
   ;; constants runs; cador-activex-enumeration-constants-unbound).
   (:file "autolisp-builtins-core/source/activex-constants-table")
   (:file "autolisp-builtins-core/source/api")
   (:file "autolisp-builtins-core/source/vle-entities")
   (:file "autolisp-builtins-core/source/layer-states")
   (:file "autolisp-builtins-core/source/express-tools")
   (:file "autolisp-builtins-core/source/express-drawing")
   (:file "autolisp-builtins-core/source/express-files")
   (:file "autolisp-builtins-core/source/express-programs")
   (:file "autolisp-builtins-core/source/express-system")
   ;; what AutoCAD gives otherwise; after the functions it chooses from
   (:file "autolisp-builtins-core/source/express-autocad")
   (:file "autolisp-builtins-core/source/express-screen")
   (:file "autolisp-builtins-core/source/user-dialogs")
   (:file "autolisp-builtins-core/source/utility-object")
   (:file "autolisp-builtins-core/source/com-servers")
   (:file "autolisp-builtins-core/source/diesel")
   (:file "autolisp-builtins-core/source/entity-group-values")
   ;; the source-file editing module (sedit-bugs-and-design.issue) — after api,
   ;; it uses the AutoLISP printer defined there.
   (:file "autolisp-builtins-core/source/source-file"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-builtins-core/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-file-compat"
  :description "Compatibility-audit harness for AutoLISP file and stream behavior."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-runtime"
               "clautolisp/autolisp-builtins-core"
               "uiop")
  :serial t
  :components
  ((:file "autolisp-file-compat/source/package")
   (:file "autolisp-file-compat/source/model")
   (:file "autolisp-file-compat/source/api"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-file-compat/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/sysexits"
  :description "The process exit statuses (sysexits.h) shared by clautolisp, read-autolisp and alfe."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :components
  ((:file "autolisp-cli/source/sysexits")))

(asdf:defsystem "clautolisp/read-autolisp"
  :description "Command-line reader validation tool for AutoLISP source."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-reader" "clautolisp/sysexits" "uiop")
  :serial t
  :components
  ((:file "autolisp-reader/tools/read-autolisp/source/package")
   (:file "autolisp-reader/tools/read-autolisp/source/version")
   (:file "autolisp-reader/tools/read-autolisp/source/main")))

(asdf:defsystem "clautolisp/autolisp-cli"
  :description "Shared CLI option parser + *AUTOLISP-…* variable installer for clautolisp and alfe."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/sysexits"
               "clautolisp/autolisp-runtime"
               "clautolisp/autolisp-host"
               ;; for APPLY-DIALECT-TRUST-SYSVAR-DEFAULTS, the launch-time
               ;; dialect-dependent SECURELOAD / TRUSTEDPATHS overlay.
               "clautolisp/autolisp-builtins-core"
               ;; for APPLY-BRICSCAD-DIALECT-SYSVARS, the launch-time
               ;; bricscad-dialect sysvar overlay (drops the AutoCAD-only
               ;; catalogue entries BricsCAD does not define).
               "clautolisp/cador"
               ;; terminal.lisp: the Windows console code page (-Eterminal).
               "cffi"
               ;; parent-watch.lisp: the thread of --exit-with-parent.
               "bordeaux-threads")
  :serial t
  :components
  ((:file "autolisp-cli/source/package")
   (:file "autolisp-cli/source/conditions")
   (:file "autolisp-cli/source/encoding")
   (:file "autolisp-cli/source/options")
   (:file "autolisp-cli/source/spec")
   (:file "autolisp-cli/source/parser")
   (:file "autolisp-cli/source/environment")
   (:file "autolisp-cli/source/debugger")
   (:file "autolisp-cli/source/interrupt")
   (:file "autolisp-cli/source/parent-watch")
   (:file "autolisp-cli/source/terminal")
   (:file "autolisp-cli/source/transmit")
   (:file "autolisp-cli/source/engine"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-cli/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-cli/tests"
  :description "FiveAM tests for the shared CLI layer (launch-time host
identity / TEMPPREFIX stamping, option value parsers)."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-cli"
               "clautolisp/cador"
               "fiveam")
  :serial t
  :components
  ((:file "autolisp-cli/tests/package")
   (:file "autolisp-cli/tests/test-harness")
   (:file "autolisp-cli/tests/cli-launch-tests")
   (:file "autolisp-cli/tests/environment-tests")
   (:file "autolisp-cli/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.autolisp-cli.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/clautolisp-tool"
  :description "Standalone AutoLISP evaluator built on top of the clautolisp runtime."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-reader"
               "clautolisp/autolisp-runtime"
               "clautolisp/autolisp-host"
               "clautolisp/cador"
               "clautolisp/cadtui"
               "clautolisp/autolisp-builtins-core"
               "clautolisp/autolisp-cli"
               "clautolisp/autolisp-dcl"
               "clautolisp/autolisp-init-files"
               ;; The AutoLISP-to-CL compiler (compiler.issue). It has to be
               ;; listed HERE, and nowhere lower: the runtime and the builtins
               ;; reach the compiler only through hooks
               ;; (*COMPILE-USUBR-HOOK* and friends), which is what keeps them
               ;; from depending on it -- so nothing below pulls it in, and
               ;; the program that assembles them has to. Without this line
               ;; the shipped executable had no compiler at all: every hook
               ;; stayed NIL, which the runtime reads as "interpret", so
               ;; every SPEED level behaved like SPEED 0 and nothing warned
               ;; -- while the test systems, which depend on the compiler
               ;; directly as a test of it must, all passed.
               "clautolisp/autolisp-compiler"
               ;; The DWG codec (clautolisp-distributed-native-libraries-not-
               ;; loaded). It has to be listed HERE, for the same reason as
               ;; the compiler above: nothing below depends on it, so the
               ;; program that assembles them has to, and without this line
               ;; the shipped executable had the drawing CORE but not the code
               ;; that REGISTERS the :DWG reader/writer -- so a complete
               ;; installation, native libraries and all, still answered "no
               ;; writer codec registered for format :DWG". The NATIVE library
               ;; stays lazily loaded (ensure-shim-loaded defers
               ;; cffi:load-foreign-library to the first conversion), so
               ;; baking the Lisp side in costs nothing at startup and a
               ;; binaries-only install still runs -- it reports a missing
               ;; native library when a DWG operation is actually attempted.
               "clautolisp/drawing-dwg"
               ;; The command OPENDCL and the dcl-* functions: listed here for
               ;; the same reason, nothing below depends on them.
               "clautolisp/autolisp-opendcl"
               ;; REPL comma-commands (interactors): ,date ,uptime ,help ,quit
               "clautolisp/autolisp-interactor"
               ;; the *AUTOLISP* REPL interactor + lisp window template now live
               ;; in this library; the tool installs its rich per-turn hooks.
               "clautolisp/autolisp-repl"
               ;; aldo debugger: the run loop can start a debug session under
               ;; --debugger-ui / --on-error debug (debugger §10).
               "clautolisp/autolisp-debug"
               "clautolisp/autolisp-inspect"
               "clautolisp/autolisp-debug-ui"
               "clautolisp/autolisp-debug-ui-dumb"
               "clautolisp/autolisp-debug-ui-ncurses"
               ;; aldb (Emacs) RPC shim — registers the :aldb / :emacs UIs so
               ;; --aldb-stdio drives the debugger over the process stdin/stdout.
               "clautolisp/autolisp-debug-ui-emacs"
               ;; aldb TCP listener (--aldb-listen, debugger §10): the run loop
               ;; opens a socket and drives the emacs-ui over the accepted
               ;; connection. NB new quicklisp dep — bake into the Dockerfile +
               ;; CI pre-warm/setup-lisp loaders (clautolisp-quicklisp-ci-deps).
               "usocket"
               ;; dribble tee/echo streams (dribble.issue)
               "trivial-gray-streams"
               ;; the aldo companion thread runs beside the REPL (the lisp
               ;; environment's debugger runs on its own thread).
               "bordeaux-threads"
               "uiop")
  :serial t
  :components
  ((:file "tools/clautolisp/source/package")
   (:file "tools/clautolisp/source/version")
   (:file "tools/clautolisp/source/dribble")
   ;; the sleeping-aldo interactor: a subset of aldo's breakpoint commands
   ;; usable from the Lisp REPL when the full debugger is not active
   ;; (aldo-command-from-repl.issue); repl-loop pushes it below *AUTOLISP*.
   (:file "tools/clautolisp/source/sleeping-aldo")
   (:file "tools/clautolisp/source/main")))

(asdf:defsystem "clautolisp/clautolisp-tool/tests"
  :description "FiveAM tests for the clautolisp tool (dribble streams and logic)."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  ;; usocket + bordeaux-threads: the aldb live-socket integration test drives a
  ;; real listener over a client socket in a second thread (both reach here
  ;; transitively via clautolisp-tool; named explicitly for the socket test).
  :depends-on ("clautolisp/clautolisp-tool" "fiveam" "usocket" "bordeaux-threads")
  :serial t
  :components
  ((:file "tools/clautolisp/tests/package")
   (:file "tools/clautolisp/tests/dribble-tests")
   (:file "tools/clautolisp/tests/debugger-options-tests")
   (:file "tools/clautolisp/tests/interrupt-tests")
   (:file "tools/clautolisp/tests/optimize-option-tests")
   (:file "tools/clautolisp/tests/environment-option-tests")
   (:file "tools/clautolisp/tests/dwg-option-tests")
   (:file "tools/clautolisp/tests/exit-status-tests")
   (:file "tools/clautolisp/tests/encoding-option-tests")
   (:file "tools/clautolisp/tests/transmit-tests")
   (:file "tools/clautolisp/tests/aldo-conf-tests")
   (:file "tools/clautolisp/tests/debugger-ui-switch-tests")
   (:file "tools/clautolisp/tests/aldb-socket-tests")
   (:file "tools/clautolisp/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.tools.clautolisp.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/run-file-compat"
  :description "Command-line compatibility runner for file scenarios."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-file-compat" "uiop")
  :serial t
  :components
  ((:file "autolisp-file-compat/tools/run-file-compat/source/package")
   (:file "autolisp-file-compat/tools/run-file-compat/source/main")))

(asdf:defsystem "clautolisp/autolisp-reader/tests"
  :description "Tests for the clautolisp AutoLISP reader subsystem."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-reader" "fiveam")
  :serial t
  :components
  ((:file "autolisp-reader/tests/package")
   (:file "autolisp-reader/tests/test-harness")
   (:file "autolisp-reader/tests/tokenizer-tests")
   (:file "autolisp-reader/tests/parser-tests")
   (:file "autolisp-reader/tests/dialect-tests")
   (:file "autolisp-reader/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.autolisp-reader.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-host/tests"
  :description "Tests for the clautolisp Host Abstraction Layer."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-host" "fiveam")
  :serial t
  :components
  ((:file "autolisp-host/tests/package")
   (:file "autolisp-host/tests/test-harness")
   (:file "autolisp-host/tests/nihil-tests")
   (:file "autolisp-host/tests/host-error-tests")
   (:file "autolisp-host/tests/curve-geometry-tests")
   (:file "autolisp-host/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.autolisp-host.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/drawing/tests"
  :description "Tests for the clautolisp drawing CL API (Phase 17b)."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/drawing" "fiveam")
  :serial t
  :components
  ((:file "drawing/tests/package")
   (:file "drawing/tests/test-harness")
   (:file "drawing/tests/api-tests")
   (:file "drawing/tests/entity-families-tests")
   (:file "drawing/tests/dictionary-tests")
   (:file "drawing/tests/insertion-tests")
   (:file "drawing/tests/acis-tests")
   (:file "drawing/tests/code-page-tests")
   (:file "drawing/tests/dxf-old-format-tests")
   (:file "drawing/tests/persistence-tests")
   (:file "drawing/tests/dxf-tests")
   (:file "drawing/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.drawing.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/cador/tests"
  :description "Tests for the clautolisp cador data carriers."
  :author "Codex"
  :license "AGPL-3.0"
  ;; autolisp-builtins-core: registry-native-tests checks the builtins'
  ;; conversion of native registry values
  ;; (cador-tests-reference-builtins-core-without-depending-on-it.issue).
  :depends-on ("clautolisp/cador" "clautolisp/autolisp-builtins-core" "fiveam")
  :serial t
  :components
  ((:file "cador/tests/package")
   (:file "cador/tests/test-harness")
   (:file "cador/tests/model-tests")
   (:file "cador/tests/document-tests")
   (:file "cador/tests/entity-api-tests")
   (:file "cador/tests/selection-tests")
   (:file "cador/tests/dictionary-api-tests")
   (:file "cador/tests/dictionary-variables-tests")
   (:file "cador/tests/prompt-tests")
   (:file "cador/tests/command-tests")
   (:file "cador/tests/vlax-tests")
   (:file "cador/tests/setvar-validation-tests")
   (:file "cador/tests/pointer-dialect-tests")
   (:file "cador/tests/getcname-tests")
   (:file "cador/tests/command-aliases-tests")
   (:file "cador/tests/option-keywords-tests")
   (:file "cador/tests/entity-defaults-tests")
   (:file "cador/tests/xrecord-payload-tests")
   (:file "cador/tests/intersect-tests")
   (:file "cador/tests/reactor-tests")
   (:file "cador/tests/sysvar-catalogue-tests")
   (:file "cador/tests/registry-native-tests")
   (:file "cador/tests/command-log-tests")
   (:file "cador/tests/undo-tests")
   (:file "cador/tests/insert-file-tests")
   (:file "cador/tests/layer-record-tests")
   (:file "cador/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.cador.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/cadtui/tests"
  :description "Tests for the cadtui UI-tree host."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/cadtui" "fiveam" "bordeaux-threads")
  :serial t
  :components
  ((:file "cadtui/tests/package")
   (:file "cadtui/tests/test-harness")
   (:file "cadtui/tests/model-tests")
   (:file "cadtui/tests/dump-tests")
   (:file "cadtui/tests/address-tests")
   (:file "cadtui/tests/classify-tests")
   (:file "cadtui/tests/parser-tests")
   (:file "cadtui/tests/dispatch-tests")
   (:file "cadtui/tests/dcl-tests")
   (:file "cadtui/tests/console-tests")
   (:file "cadtui/tests/cad-view-tests")
   (:file "cadtui/tests/menu-band-tests")
   (:file "cadtui/tests/locale-tests")
   (:file "cadtui/tests/render-tests")
   (:file "cadtui/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.cadtui.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-dcl/tests"
  :description "Tests for the clautolisp DCL subsystem."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-dcl" "fiveam")
  :serial t
  :components
  ((:file "autolisp-dcl/tests/package")
   (:file "autolisp-dcl/tests/test-harness")
   (:file "autolisp-dcl/tests/parser-tests")
   (:file "autolisp-dcl/tests/runtime-tests")
   (:file "autolisp-dcl/tests/sexp-wire-tests")
   (:file "autolisp-dcl/tests/subprocess-renderer-tests")
   (:file "autolisp-dcl/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.autolisp-dcl.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-opendcl/tests"
  :description "Tests for the clautolisp OpenDCL subsystem."
  :author "Claude"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-opendcl" "fiveam")
  :serial t
  :components
  ((:file "autolisp-opendcl/tests/package")
   (:file "autolisp-opendcl/tests/test-harness")
   (:file "autolisp-opendcl/tests/project-writer")
   (:file "autolisp-opendcl/tests/project-reader-tests")
   (:file "autolisp-opendcl/tests/wire-tests")
   (:file "autolisp-opendcl/tests/runtime-tests")
   (:file "autolisp-opendcl/tests/renderer-tests")
   (:file "autolisp-opendcl/tests/list-controls-tests")
   (:file "autolisp-opendcl/tests/pictures-tests")
   (:file "autolisp-opendcl/tests/list-views-tests")
   (:file "autolisp-opendcl/tests/grids-tests")
   (:file "autolisp-opendcl/tests/trees-tests")
   (:file "autolisp-opendcl/tests/values-tests")
   (:file "autolisp-opendcl/tests/choices-tests")
   (:file "autolisp-opendcl/tests/forms-tests")
   (:file "autolisp-opendcl/tests/projects-tests")
   (:file "autolisp-opendcl/tests/saved-projects-tests")
   (:file "autolisp-opendcl/tests/text-and-files-tests")
   (:file "autolisp-opendcl/tests/general-functions-tests")
   (:file "autolisp-opendcl/tests/coverage-tests")
   (:file "autolisp-opendcl/tests/insertions-tests")
   (:file "autolisp-opendcl/tests/slides-tests")
   (:file "autolisp-opendcl/tests/plot-pictures-tests")
   (:file "autolisp-opendcl/tests/plot-styles-tests")
   (:file "autolisp-opendcl/tests/pdf-pages-tests")
   (:file "autolisp-opendcl/tests/drawing-files-tests")
   (:file "autolisp-opendcl/tests/pages-tests")
   (:file "autolisp-opendcl/tests/file-dialogs-tests")
   (:file "autolisp-opendcl/tests/drag-and-drop-tests")
   (:file "autolisp-opendcl/tests/blocks-tests"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.autolisp-opendcl.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/configuration/tests"
  :description "Tests for the configuration-file resolution module."
  :author "Claude"
  :license "AGPL-3.0"
  ;; Depends on the debug UI on purpose: the property under test is that
  ;; the UI re-exports THIS module's symbols rather than defining its own.
  :depends-on ("clautolisp/configuration" "clautolisp/autolisp-debug-ui" "fiveam")
  :serial t
  :components
  ((:file "configuration/tests/package")
   (:file "configuration/tests/test-harness")
   (:file "configuration/tests/xdg-tests")
   (:file "configuration/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.configuration.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-compiler/tests"
  :description "Tests for the AutoLISP-to-Common-Lisp transpiler."
  :author "Claude"
  :license "AGPL-3.0"
  ;; The debug system is a TEST-only dependency, and only for the
  ;; instrumented transpiler variant: producing an instrumented body is
  ;; the debugger's job, so testing that the compiler translates one
  ;; requires the debugger to weave it first. The compiler itself does
  ;; NOT depend on the debugger -- they meet in the runtime, through
  ;; *COMPILED-POLL-HOOK*.
  :depends-on ("clautolisp/autolisp-compiler" "clautolisp/autolisp-builtins-core"
               "clautolisp/autolisp-debug" "fiveam")
  :serial t
  :components
  ((:file "autolisp-compiler/tests/package")
   (:file "autolisp-compiler/tests/test-harness")
   (:file "autolisp-compiler/tests/equivalence-tests")
   (:file "autolisp-compiler/tests/function-body-tests")
   (:file "autolisp-compiler/tests/open-coded-tests")
   (:file "autolisp-compiler/tests/instrumented-tests")
   (:file "autolisp-compiler/tests/lexical-locals-tests")
   (:file "autolisp-compiler/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.autolisp-compiler.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-runtime/tests"
  :description "Tests for the clautolisp AutoLISP runtime object model."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-runtime" "fiveam")
  :serial t
  :components
  ((:file "autolisp-runtime/tests/package")
   (:file "autolisp-runtime/tests/test-harness")
   (:file "autolisp-runtime/tests/model-tests")
   (:file "autolisp-runtime/tests/scheduler-tests")
   (:file "autolisp-runtime/tests/multidocument-conformance-tests")
   (:file "autolisp-runtime/tests/evaluator-tests")
   (:file "autolisp-runtime/tests/ontology-tests")
   (:file "autolisp-runtime/tests/pathname-mapping-tests")
   (:file "autolisp-runtime/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.autolisp-runtime.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-builtins-core/tests"
  :description "Tests for the initial clautolisp core builtins."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-builtins-core"
               "clautolisp/cador"
               ;; builtin-hooks-isolation-tests drives the cador suite's
               ;; own environment (install-core-builtins-leaks-com-hooks-
               ;; across-suites).
               "clautolisp/cador/tests"
               "clautolisp/cadtui"
               "fiveam")
  :serial t
  :components
  ((:file "autolisp-builtins-core/tests/package")
   (:file "autolisp-builtins-core/tests/test-harness")
   (:file "autolisp-builtins-core/tests/builtin-tests")
   (:file "autolisp-builtins-core/tests/drawing-data-tests")
   (:file "autolisp-builtins-core/tests/errno-coupling-tests")
   (:file "autolisp-builtins-core/tests/exit-status-tests")
   (:file "autolisp-builtins-core/tests/vendor-operator-tests")
   (:file "autolisp-builtins-core/tests/solid-file-tests")
   (:file "autolisp-builtins-core/tests/dimension-mark-tests")
   (:file "autolisp-builtins-core/tests/stretch-tests")
   (:file "autolisp-builtins-core/tests/overkill-tests")
   (:file "autolisp-builtins-core/tests/hatch-option-tests")
   (:file "autolisp-builtins-core/tests/solid-boolean-tests")
   (:file "autolisp-builtins-core/tests/solid-meetings-tests")
   (:file "autolisp-builtins-core/tests/sheet-boolean-tests")
   (:file "autolisp-builtins-core/tests/surface-modelling-tests")
   (:file "autolisp-builtins-core/tests/region-splines-tests")
   (:file "autolisp-builtins-core/tests/spline-solids-tests")
   (:file "autolisp-builtins-core/tests/solid-path-tests")
   (:file "autolisp-builtins-core/tests/syntax-error-tests")
   (:file "autolisp-builtins-core/tests/common-lisp-of-bricscad-tests")
   (:file "autolisp-builtins-core/tests/dview-tests")
   (:file "autolisp-builtins-core/tests/layout-ucs-tests")
   (:file "autolisp-builtins-core/tests/associative-arrays-tests")
   (:file "autolisp-builtins-core/tests/section-commands-tests")
   (:file "autolisp-builtins-core/tests/hatch-edges-commands-tests")
   (:file "autolisp-builtins-core/tests/hatches-in-a-ucs-tests")
   (:file "autolisp-builtins-core/tests/surface-commands-tests")
   (:file "autolisp-builtins-core/tests/group-given-twice-tests")
   (:file "autolisp-builtins-core/tests/solid-edges-tests")
   (:file "autolisp-builtins-core/tests/mesh-objects-tests")
   (:file "autolisp-builtins-core/tests/entity-data-tests")
   (:file "autolisp-builtins-core/tests/loft-tests")
   (:file "autolisp-builtins-core/tests/loft-along-tests")
   (:file "autolisp-builtins-core/tests/fit-tests")
   (:file "autolisp-builtins-core/tests/map-trim-tests")
   (:file "autolisp-builtins-core/tests/direct-modelling-tests")
   (:file "autolisp-builtins-core/tests/imprint-tests")
   (:file "autolisp-builtins-core/tests/project-geometry-tests")
   (:file "autolisp-builtins-core/tests/sweep-along-curve-tests")
   (:file "autolisp-builtins-core/tests/swept-surfaces-tests")
   (:file "autolisp-builtins-core/tests/solid-profiles-tests")
   (:file "autolisp-builtins-core/tests/clip-attach-tests")
   (:file "autolisp-builtins-core/tests/underlay-tests")
   (:file "autolisp-builtins-core/tests/export-tests")
   (:file "autolisp-builtins-core/tests/visual-styles-tests")
   (:file "autolisp-builtins-core/tests/align-space-tests")
   (:file "autolisp-builtins-core/tests/block-to-xref-tests")
   (:file "autolisp-builtins-core/tests/names-and-patterns-tests")
   (:file "autolisp-builtins-core/tests/record-names-tests")
   (:file "autolisp-builtins-core/tests/valid-names-tests")
   (:file "autolisp-builtins-core/tests/dictionary-functions-tests")
   (:file "autolisp-builtins-core/tests/quote-and-unicode-tests")
   (:file "autolisp-builtins-core/tests/equality-tests")
   (:file "autolisp-builtins-core/tests/numbers-as-texts-tests")
   (:file "autolisp-builtins-core/tests/odd-arguments-tests")
   (:file "autolisp-builtins-core/tests/file-functions-tests")
   (:file "autolisp-builtins-core/tests/evaluation-tests")
   (:file "autolisp-builtins-core/tests/selection-tests")
   (:file "autolisp-builtins-core/tests/automation-values-tests")
   (:file "autolisp-builtins-core/tests/curve-tests")
   (:file "autolisp-builtins-core/tests/reactor-functions-tests")
   (:file "autolisp-builtins-core/tests/members-by-name-tests")
   (:file "autolisp-builtins-core/tests/namespaces-tests")
   (:file "autolisp-builtins-core/tests/added-functions-tests")
   (:file "autolisp-builtins-core/tests/seldom-used-functions-tests")
   (:file "autolisp-builtins-core/tests/binary-files-tests")
   (:file "autolisp-builtins-core/tests/random-calls-tests")
   (:file "autolisp-builtins-core/tests/random-texts-tests")
   (:file "autolisp-builtins-core/tests/odd-group-values-tests")
   (:file "autolisp-builtins-core/tests/more-group-values-tests")
   (:file "autolisp-builtins-core/tests/odd-record-values-tests")
   (:file "autolisp-builtins-core/tests/odd-property-values-tests")
   (:file "autolisp-builtins-core/tests/odd-method-arguments-tests")
   (:file "autolisp-builtins-core/tests/objects-of-records-tests")
   (:file "autolisp-builtins-core/tests/idioms-tests")
   (:file "autolisp-builtins-core/tests/side-drawings-tests")
   (:file "autolisp-builtins-core/tests/odd-values-in-parts-tests")
   (:file "autolisp-builtins-core/tests/odd-arguments-of-parts-tests")
   (:file "autolisp-builtins-core/tests/random-filters-tests")
   (:file "autolisp-builtins-core/tests/odd-arguments-of-tables-tests")
   (:file "autolisp-builtins-core/tests/linetype-files-tests")
   (:file "autolisp-builtins-core/tests/odd-arguments-of-loops-tests")
   (:file "autolisp-builtins-core/tests/odd-arguments-of-cells-tests")
   (:file "autolisp-builtins-core/tests/odd-arguments-of-properties-tests")
   (:file "autolisp-builtins-core/tests/unmeasured-functions-tests")
   (:file "autolisp-builtins-core/tests/unmeasured-functions-2-tests")
   (:file "autolisp-builtins-core/tests/picked-by-hand-tests")
   (:file "autolisp-builtins-core/tests/dialog-answers-tests")
   (:file "autolisp-builtins-core/tests/user-dialogs-tests")
   (:file "autolisp-builtins-core/tests/connect-tests")
   (:file "autolisp-builtins-core/tests/solid-stretch-tests")
   (:file "autolisp-builtins-core/tests/mesh-primitive-tests")
   (:file "autolisp-builtins-core/tests/mesh-edit-tests")
   (:file "autolisp-builtins-core/tests/picks-of-solids-tests")
   (:file "autolisp-builtins-core/tests/picks-in-views-tests")
   (:file "autolisp-builtins-core/tests/edits-in-views-tests")
   (:file "autolisp-builtins-core/tests/edits-in-planes-tests")
   (:file "autolisp-builtins-core/tests/planes-more-commands-tests")
   (:file "autolisp-builtins-core/tests/real-variables-tests")
   (:file "autolisp-builtins-core/tests/sheet-commands-tests")
   (:file "autolisp-builtins-core/tests/common-members-tests")
   (:file "autolisp-builtins-core/tests/express-tools-tests")
   (:file "autolisp-builtins-core/tests/com-server-tests")
   (:file "autolisp-builtins-core/tests/dialect-warning-rules-tests")
   (:file "autolisp-builtins-core/tests/type-of-function-tests")
   (:file "autolisp-builtins-core/tests/numeric-edge-catalogue-tests")
   (:file "autolisp-builtins-core/tests/list-edge-catalogue-tests")
   (:file "autolisp-builtins-core/tests/entity-edge-catalogue-tests")
   (:file "autolisp-builtins-core/tests/nan-catalogue-tests")
   (:file "autolisp-builtins-core/tests/dcl-edge-catalogue-tests")
   (:file "autolisp-builtins-core/tests/entmake-order-tests")
   (:file "autolisp-builtins-core/tests/diesel-tests")
   (:file "autolisp-builtins-core/tests/clal-extensions-tests")
   (:file "autolisp-builtins-core/tests/lisp-command-tests")
   (:file "autolisp-builtins-core/tests/operator-version-tests")
   (:file "autolisp-builtins-core/tests/secureload-dialect-tests")
   (:file "autolisp-builtins-core/tests/sysvar-dialect-tracking-tests")
   (:file "autolisp-builtins-core/tests/encoding-roundtrip-tests")
   (:file "autolisp-builtins-core/tests/encoding-replacement-tests")
   (:file "autolisp-builtins-core/tests/line-ending-tests")
   (:file "autolisp-builtins-core/tests/soft-error-tests")
   (:file "autolisp-builtins-core/tests/path-dotdot-tests")
   (:file "autolisp-builtins-core/tests/lone-cr-in-string-tests")
   (:file "autolisp-builtins-core/tests/case-insensitive-paths-tests")
   (:file "autolisp-builtins-core/tests/source-file-tests")
   (:file "autolisp-builtins-core/tests/multidocument-tests")
   (:file "autolisp-builtins-core/tests/clipboard-tests")
   (:file "autolisp-builtins-core/tests/intersectwith-tests")
   (:file "autolisp-builtins-core/tests/builtin-hooks-isolation-tests")
   (:file "autolisp-builtins-core/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.autolisp-builtins-core.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-file-compat/tests"
  :description "Tests for the clautolisp file compatibility harness."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-file-compat" "fiveam")
  :serial t
  :components
  ((:file "autolisp-file-compat/tests/package")
   (:file "autolisp-file-compat/tests/test-harness")
   (:file "autolisp-file-compat/tests/api-tests")
   (:file "autolisp-file-compat/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.autolisp-file-compat.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-init-files"
  :description "User init-file discovery (~/.clautolisp / ~/.alfe / ~/.autolisp + their .config/ siblings) shared by clautolisp and alfe."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("uiop")
  :serial t
  :components
  ((:file "autolisp-init-files/source/package")
   (:file "autolisp-init-files/source/api"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-init-files/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-init-files/tests"
  :description "FiveAM tests for clautolisp.autolisp-init-files."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-init-files" "fiveam")
  :serial t
  :components
  ((:file "autolisp-init-files/tests/package")
   (:file "autolisp-init-files/tests/api-tests")
   (:file "autolisp-init-files/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.autolisp-init-files.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-debug"
  :description "Clautolisp debugger engine: instrumentation, poll points, breakpoints (debugger Phase 1)."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-runtime"
               "clautolisp/autolisp-source-map"
               "bordeaux-threads")
  :serial t
  :components
  ((:file "autolisp-debug/source/package")
   (:file "autolisp-debug/source/metadata")
   (:file "autolisp-debug/source/breakpoints")
   (:file "autolisp-debug/source/virtual-breakpoints")
   (:file "autolisp-debug/source/line-breakpoints")
   (:file "autolisp-debug/source/watch")
   (:file "autolisp-debug/source/jump")
   (:file "autolisp-debug/source/snapshot")
   (:file "autolisp-debug/source/stepping")
   (:file "autolisp-debug/source/poll")
   (:file "autolisp-debug/source/error")
   (:file "autolisp-debug/source/instrument")
   (:file "autolisp-debug/source/session"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-debug/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-inspect"
  :description "AutoLISP value inspector (debugger Part IV): pages, accessors, navigation, path expressions, workspace."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-runtime")
  :serial t
  :components
  ((:file "autolisp-inspect/source/package")
   (:file "autolisp-inspect/source/workspace")
   (:file "autolisp-inspect/source/page")
   (:file "autolisp-inspect/source/session"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-inspect/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-inspect/tests"
  :description "FiveAM tests for the clautolisp inspector."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-inspect" "clautolisp/autolisp-runtime" "fiveam")
  :serial t
  :components
  ((:file "autolisp-inspect/tests/package")
   (:file "autolisp-inspect/tests/inspect-tests")
   (:file "autolisp-inspect/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.inspect.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-sedit"
  :description "sedit — S-expression structural editor core (sedit spec §6): the adorned-tree domain, the Huet zipper, the editing transitions, undo, formatting, the session/storage model, and the SEDIT interactor. No clautolisp dependencies (only UIOP for file I/O and the equally dependency-free interactor framework), so it is reusable outside the debugger."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("uiop" "clautolisp/autolisp-interactor")
  :serial t
  :components
  ((:file "autolisp-sedit/source/package")
   (:file "autolisp-sedit/source/adorn")
   (:file "autolisp-sedit/source/format")
   (:file "autolisp-sedit/source/parse")
   (:file "autolisp-sedit/source/clipboard")
   (:file "autolisp-sedit/source/zipper")
   (:file "autolisp-sedit/source/edit")
   (:file "autolisp-sedit/source/state")
   (:file "autolisp-sedit/source/session")
   (:file "autolisp-sedit/source/modes")
   (:file "autolisp-sedit/source/interactor"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-sedit/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-sedit/tests"
  :description "FiveAM tests for the sedit zipper core (§6.1–§6.3, §6.7 invariants)."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-sedit" "fiveam")
  :serial t
  :components
  ((:file "autolisp-sedit/tests/package")
   (:file "autolisp-sedit/tests/zipper-tests")
   (:file "autolisp-sedit/tests/edit-tests")
   (:file "autolisp-sedit/tests/undo-tests")
   (:file "autolisp-sedit/tests/format-tests")
   (:file "autolisp-sedit/tests/session-tests")
   (:file "autolisp-sedit/tests/modes-tests")
   (:file "autolisp-sedit/tests/clipboard-tests")
   (:file "autolisp-sedit/tests/template-tests")
   (:file "autolisp-sedit/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.sedit.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-interactor"
  :description "The interactor framework (issues/open/interactors.lisp): one command loop for every interaction mode — command dictionaries, the command-line parser, the interactor stack, and INTERACTOR-LOOP. No clautolisp dependencies, so it is reusable outside the debugger."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :serial t
  :components
  ((:file "autolisp-interactor/source/package")
   (:file "autolisp-interactor/source/command")
   (:file "autolisp-interactor/source/parse")
   (:file "autolisp-interactor/source/input")
   (:file "autolisp-interactor/source/interactor")
   (:file "autolisp-interactor/source/template"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-interactor/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-interactor/tests"
  :description "FiveAM tests for the interactor framework."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-interactor" "fiveam")
  :serial t
  :components
  ((:file "autolisp-interactor/tests/package")
   (:file "autolisp-interactor/tests/parse-tests")
   (:file "autolisp-interactor/tests/command-tests")
   (:file "autolisp-interactor/tests/interactor-tests")
   (:file "autolisp-interactor/tests/shell-escape-tests")
   (:file "autolisp-interactor/tests/template-tests")
   (:file "autolisp-interactor/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.interactor.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-repl"
  :description "The AutoLISP REPL interactor (*AUTOLISP*) and the lisp window template, as a library so a Lisp window is instantiable below the tool (windows-and-interactor-templates.issue). Rich per-turn behaviour is injected by the clautolisp tool through hooks."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-runtime" "clautolisp/autolisp-interactor")
  :serial t
  :components
  ((:file "autolisp-repl/source/package")
   (:file "autolisp-repl/source/repl"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-repl/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-repl/tests"
  :description "FiveAM tests for the AutoLISP REPL interactor library."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-repl" "fiveam")
  :serial t
  :components
  ((:file "autolisp-repl/tests/package")
   (:file "autolisp-repl/tests/repl-tests")
   (:file "autolisp-repl/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.repl.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-debug-ui"
  :description "Debugger UI protocol + session lifecycle (debugger §17, §21–§24)."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/configuration" "clautolisp/autolisp-runtime"
               "clautolisp/autolisp-debug"
               "clautolisp/autolisp-inspect"
               "clautolisp/autolisp-interactor"
               "clautolisp/autolisp-source-map")
  :serial t
  :components
  ((:file "autolisp-debug-ui/source/package")
   (:file "autolisp-debug-ui/source/print-syntax")
   (:file "autolisp-debug-ui/source/protocol")
   (:file "autolisp-debug-ui/source/session")
   (:file "autolisp-debug-ui/source/settings")
   (:file "autolisp-debug-ui/source/decorations")
   (:file "autolisp-debug-ui/source/command-table")
   (:file "autolisp-debug-ui/source/config-bridge")
   (:file "autolisp-debug-ui/source/navigator"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-debug-ui-dumb/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-debug-ui-dumb"
  :description "Dumb-terminal debugger UI (debugger §18)."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-debug-ui"
               "clautolisp/autolisp-sedit")
  :serial t
  :components
  ((:file "autolisp-debug-ui-dumb/source/package")
   (:file "autolisp-debug-ui-dumb/source/dumb-ui")
   (:file "autolisp-debug-ui-dumb/source/commands"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-debug-ui-dumb/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-debug-ui-dumb/tests"
  :description "FiveAM tests for the dumb-terminal debugger UI + UI protocol."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-debug-ui-dumb" "fiveam")
  :serial t
  :components
  ((:file "autolisp-debug-ui-dumb/tests/package")
   (:file "autolisp-debug-ui-dumb/tests/dumb-ui-tests")
   (:file "autolisp-debug-ui-dumb/tests/settings-tests")
   (:file "autolisp-debug-ui-dumb/tests/decorations-tests")
   (:file "autolisp-debug-ui-dumb/tests/command-table-tests")
   (:file "autolisp-debug-ui-dumb/tests/config-bridge-tests")
   (:file "autolisp-debug-ui-dumb/tests/pager-tests")
   (:file "autolisp-debug-ui-dumb/tests/navigator-tests")
   (:file "autolisp-debug-ui-dumb/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.ui.dumb.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-source-map/tests"
  :description "FiveAM tests for clautolisp.source."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-source-map" "clautolisp/autolisp-runtime" "fiveam")
  :serial t
  :components
  ((:file "autolisp-source-map/tests/package")
   (:file "autolisp-source-map/tests/source-map-tests")
   (:file "autolisp-source-map/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.source.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-debug/tests"
  :description "FiveAM tests for the clautolisp debugger engine."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-debug"
               "clautolisp/autolisp-source-map"
               "clautolisp/autolisp-runtime"
               "clautolisp/autolisp-builtins-core"
               "fiveam")
  :serial t
  :components
  ((:file "autolisp-debug/tests/package")
   (:file "autolisp-debug/tests/test-harness")
   (:file "autolisp-debug/tests/instrument-tests")
   (:file "autolisp-debug/tests/breakpoint-tests")
   (:file "autolisp-debug/tests/snapshot-tests")
   (:file "autolisp-debug/tests/stepping-tests")
   (:file "autolisp-debug/tests/error-tests")
   (:file "autolisp-debug/tests/session-tests")
   (:file "autolisp-debug/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.debug.tests
                                           :run-all-tests)))

;; The tui-core module lives in its own standalone system (TUI module spec §10);
;; see autolisp-debug-ui-tui/tui-core.asd, loaded at the top of this file so
;; dependents that name "tui-core" resolve without source-registry setup.

(asdf:defsystem "clautolisp/autolisp-debug-ui-ncurses"
  :description "Four-pane ncurses debugger UI on the tui abstraction (debugger §19)."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-debug-ui"
               "tui-core"
               ;; the ncurses UI routes ,<line> minibuffer commands through the
               ;; shared ALDO command vocabulary (dumb UI-RUN-COMMAND with its
               ;; output redirected into a pane); reuse rather than reimplement.
               "clautolisp/autolisp-debug-ui-dumb"
               ;; sedit runs live in a window: instantiate + drive its interactor
               ;; template (windows-and-interactor-templates.issue).
               "clautolisp/autolisp-interactor"
               "clautolisp/autolisp-sedit"
               ;; the repl pane runs a live *AUTOLISP* instance over the shared
               ;; evaluator (the relocated REPL interactor + "lisp" template).
               "clautolisp/autolisp-repl")
  :serial t
  :components
  ((:file "autolisp-debug-ui-ncurses/source/package")
   (:file "autolisp-debug-ui-ncurses/source/layout")
   (:file "autolisp-debug-ui-ncurses/source/ncurses-ui")
   (:file "autolisp-debug-ui-ncurses/source/config-persist"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-debug-ui-ncurses/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-debug-ui-ncurses/tests"
  :description "FiveAM tests for the tui abstraction + ncurses UI (via the mock screen)."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-debug-ui-ncurses" "fiveam")
  :serial t
  :components
  ((:file "autolisp-debug-ui-ncurses/tests/package")
   (:file "autolisp-debug-ui-ncurses/tests/tui-tests")
   (:file "autolisp-debug-ui-ncurses/tests/ncurses-tests")
   (:file "autolisp-debug-ui-ncurses/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.ui.ncurses.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/autolisp-debug-ui-emacs"
  :description "Emacs (aldb) debugger UI: S-expression RPC shim implementing the UI protocol (debugger §20)."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-debug-ui")
  :serial t
  :components
  ((:file "autolisp-debug-ui-emacs/source/package")
   (:file "autolisp-debug-ui-emacs/source/emacs-ui"))
  :in-order-to ((asdf:test-op
                 (asdf:test-op "clautolisp/autolisp-debug-ui-emacs/tests")))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         :success))

(asdf:defsystem "clautolisp/autolisp-debug-ui-emacs/tests"
  :description "FiveAM tests for the Emacs (aldb) RPC shim, over string streams."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-debug-ui-emacs" "fiveam")
  :serial t
  :components
  ((:file "autolisp-debug-ui-emacs/tests/package")
   (:file "autolisp-debug-ui-emacs/tests/emacs-ui-tests")
   (:file "autolisp-debug-ui-emacs/tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :clautolisp.ui.emacs.tests
                                           :run-all-tests)))

(asdf:defsystem "clautolisp/tests"
  :description "Aggregate tests for the clautolisp subproject."
  :author "Codex"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-reader/tests"
               ;; The interactor framework had its own test system and its
               ;; own suite, but was never listed here — so INTERACTOR-SUITE
               ;; had never run in CI (found 2026-08-15 while adding the
               ;; shell-escape tests of bang.issue: the new tests reported
               ;; neither pass nor fail, because nothing invoked them).
               "clautolisp/autolisp-interactor/tests"
               "clautolisp/autolisp-repl/tests"
               "clautolisp/autolisp-source-map/tests"
               "clautolisp/autolisp-runtime/tests"
               "clautolisp/drawing/tests"
               "clautolisp/autolisp-host/tests"
               "clautolisp/cador/tests"
               "clautolisp/cadtui/tests"
               "clautolisp/autolisp-dcl/tests"
               "clautolisp/autolisp-opendcl/tests"
               "clautolisp/autolisp-builtins-core/tests"
               "clautolisp/autolisp-compiler/tests"
               "clautolisp/configuration/tests"
               "clautolisp/autolisp-cli/tests"
               "clautolisp/autolisp-file-compat/tests"
               "clautolisp/autolisp-init-files/tests"
               "clautolisp/autolisp-debug/tests"
               "clautolisp/autolisp-inspect/tests"
               "clautolisp/autolisp-sedit/tests"
               "clautolisp/autolisp-debug-ui-dumb/tests"
               "clautolisp/autolisp-debug-ui-ncurses/tests"
               "clautolisp/autolisp-debug-ui-emacs/tests"
               "clautolisp/clautolisp-tool/tests")
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (progn
                           (uiop:symbol-call :clautolisp.autolisp-reader.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.interactor.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.repl.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.autolisp-runtime.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.drawing.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.autolisp-host.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.cador.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.cadtui.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.autolisp-dcl.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.autolisp-opendcl.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.autolisp-builtins-core.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.autolisp-compiler.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.configuration.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.autolisp-cli.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.autolisp-file-compat.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.autolisp-init-files.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.source.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.debug.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.inspect.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.sedit.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.ui.dumb.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.ui.ncurses.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.ui.emacs.tests
                                             :run-all-tests)
                           (uiop:symbol-call :clautolisp.tools.clautolisp.tests
                                             :run-all-tests))))
