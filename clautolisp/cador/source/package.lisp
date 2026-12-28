(defpackage #:clautolisp.cador
  (:use #:cl)
  (:import-from #:clautolisp.drawing
                ;; Phase 17a: the drawing value object and its data
                ;; carriers now live in clautolisp.drawing. cador
                ;; holds a drawing and re-exports these so code/tests
                ;; that imported the carriers from this package before
                ;; the extraction keep resolving to the same symbols.
                #:drawing
                #:make-drawing
                #:make-drawing-from-template
                #:drawing-p
                #:drawing-name
                #:drawing-path
                #:drawing-format
                #:drawing-version
                #:drawing-codepage
                #:drawing-entities
                #:drawing-creation-order
                #:drawing-handle-seed
                #:drawing-tables
                #:drawing-named-object-dictionary
                #:drawing-header-variables
                #:drawing-classes
                #:drawing-blocks
                #:entity-handle
                #:make-entity-handle
                #:entity-handle-id
                #:entity-handle-kind
                #:entity-handle-block
                #:entity-handle-layer
                #:entity-handle-data
                #:entity-handle-p
                #:entity-handle-deleted-p
                #:symbol-table-record
                #:make-symbol-table-record
                #:symbol-table-record-id
                #:symbol-table-record-kind
                #:symbol-table-record-name
                #:symbol-table-record-data
                #:dictionary
                #:make-dictionary
                #:dictionary-id
                #:dictionary-entries
                #:sysvar-cell
                #:make-sysvar-cell
                #:sysvar-cell-scope
                #:copy-sysvar-cell
                #:sysvar-cell-name
                #:sysvar-cell-kind
                #:sysvar-cell-value
                #:sysvar-cell-read-only-p
                #:sysvar-cell-host-derived-p)
  (:import-from #:clautolisp.autolisp-host
                #:host
                #:host-name
                #:signal-host-not-supported
                #:signal-unavailable-in-headless
                ;; HAL generic-function names — needed by entity-api.lisp
                ;; (and the upcoming Phase-11 selection / sysvar files)
                ;; so that defmethod attaches a method to the *host*
                ;; package's generic, not a new same-named symbol.
                #:host-open-document
                #:host-close-document
                #:host-activate-document
                #:host-current-document
                #:host-document-list
                #:host-open-startup-drawing
                #:host-viewports
                #:host-sheet-view
                #:view-variable-in-ucs
                #:host-open-document-from-file
                #:host-document-of
                #:host-sysvar-scope
                #:host-lock-document
                #:host-unlock-document
                #:host-entget
                #:host-entmod
                #:host-entmake
                #:host-entmakex
                #:host-entdel
                #:host-entupd
                #:host-entlast
                #:host-entnext
                #:host-handent
                #:host-ssget
                #:host-entsel
                #:host-nentsel
                #:host-nentselp
                #:host-ssadd
                #:host-ssdel
                #:host-forget-previous-selection
                #:host-set-dbmod
                #:host-ssname
                #:host-sslength
                #:host-ssmemb
                #:host-ssgetfirst
                #:host-sssetfirst
                #:host-tblsearch
                #:host-tblnext
                #:host-tblobjname
                #:host-namedobjdict
                #:host-dictsearch
                #:host-dictnext
                #:host-dictadd
                #:host-dictremove
                #:host-dictrename
                #:host-dictobjname
                #:host-regapp
                #:host-getcname
                #:host-command-aliases
                #:host-option-keywords
                #:*ucs-previous-stacks*
                #:push-previous-ucs
                #:pop-previous-ucs
                #:host-getvar
                #:host-setvar
                #:host-set-derived-sysvar
                #:host-define-sysvar
                #:host-undefine-sysvar
                #:host-snapshot-sysvars
                #:host-restore-sysvars
                #:host-sysvar-names
                #:host-sysvar-access
                #:host-registry-read #:host-registry-write
                #:host-registry-delete #:host-registry-descendents
                #:host-cfg-read #:host-cfg-write
                #:host-command
                #:host-command-log
                #:host-prompt
                #:host-initget
                #:host-getstring
                #:host-getint
                #:host-getreal
                #:host-getpoint
                #:host-getcorner
                #:host-getdist
                #:host-getangle
                #:host-getorient
                #:host-getkword
                #:host-grdraw
                #:host-grtext
                #:host-grvecs
                #:host-grclear
                #:host-grread
                #:host-osnap
                #:host-international-snaps
                #:host-redraw
                #:host-vlax-create-object
                #:host-vlax-get-object
                #:host-vlax-release-object
                #:host-vlax-get-property
                #:host-vlax-put-property
                #:host-vlax-invoke-method
                #:host-vlax-property-available-p
                #:host-vlax-property-read-only-p
                #:host-vlax-method-applicable-p
                #:host-vlax-get-acad-object
                #:host-vlax-ename->vla-object
                #:host-vlax-vla-object->ename
                #:host-vlax-erased-p
                #:host-vlax-describe-object
                #:host-vlax-ldata-put
                #:host-vlax-ldata-get
                #:host-vlax-ldata-delete
                #:host-vlax-ldata-list
                #:host-vlax-add-cmd
                #:host-vlax-remove-cmd
                #:host-vlax-queueexpr
                #:host-vlax-collection-items)
  (:export
   #:cador-close-document
   #:*cador-command-ui-hook*
   #:cador-command-names
   #:define-cador-command
   ;; Class hierarchy
   #:cador
   #:make-cador
   #:*cador-registry-path*
   ;; Drawing value object (re-exported from clautolisp.drawing) +
   ;; the host's active-drawing accessor.
   #:drawing
   #:make-drawing
   #:drawing-p
   #:drawing-name
   #:drawing-path
   #:drawing-format
   #:drawing-version
   #:drawing-codepage
   #:drawing-entities
   #:drawing-creation-order
   #:drawing-handle-seed
   #:drawing-tables
   #:drawing-named-object-dictionary
   #:drawing-header-variables
   #:drawing-classes
   #:cador-active-drawing
   ;; Document registry (cador-2 slice 1)
   #:cador-documents
   #:cador-active-document-key
   #:cador-exit-hook
   ;; Data structures
   #:entity-handle
   #:make-entity-handle
   #:entity-handle-id
   #:entity-handle-kind
   #:entity-handle-block
   #:entity-handle-layer
   #:entity-handle-data
   #:entity-handle-deleted-p
   #:pickset
   #:make-pickset
   #:pickset-id
   #:pickset-members
   #:symbol-table-record
   #:make-symbol-table-record
   #:symbol-table-record-id
   #:symbol-table-record-kind
   #:symbol-table-record-name
   #:symbol-table-record-data
   #:dictionary
   #:make-dictionary
   #:dictionary-id
   #:dictionary-entries
   #:sysvar-cell
   #:make-sysvar-cell
   #:sysvar-cell-name
   #:sysvar-cell-kind
   #:sysvar-cell-value
   #:sysvar-cell-read-only-p
   #:sysvar-cell-host-derived-p
   ;; Generated full catalogue (1836 entries from
   ;; autolisp-spec/documentation/system-variables-inventory.sexp).
   #:*full-sysvar-catalogue*
   ;; cador accessors
   #:cador-entities
   #:cador-picksets
   #:cador-vla-objects
   #:cador-tables
   ;; Blocks from drawing files (insert-file)
   #:cador-find-drawing-file
   #:cador-define-block-from-file
   #:cador-define-external-reference
   #:cador-insert-block
   #:cador-named-object-dictionary
   #:cador-sysvars
   #:cador-prompt-stream
   #:cador-prompt-output
   #:cador-command-log
   #:cador-display-log
   #:cador-pickfirst
   ;; Pre-population helpers
   #:populate-default-tables
   #:populate-default-sysvars
   ;; Snapshot / restore
   #:cador-snapshot
   #:cador-restore
   ;; Per-table accessors
   #:cador-table
   #:cador-find-table-record
   #:cador-add-table-record
   ;; Sysvar API
   #:cador-sysvar
   #:cador-set-sysvar
   #:cador-remove-sysvar
   ;; clautolisp default drawing format (CLAUTOLISPDEFAULTDRAWINGFORMAT)
   #:cador-default-drawing-format
   #:+default-drawing-format-sysvar+
   ;; clautolisp new-drawing template (CLAUTOLISPNEWDRAWINGTEMPLATE, resolved
   ;; against BricsCAD's TEMPLATEPATH when relative)
   #:cador-new-drawing-template
   #:cador-make-new-drawing
   #:+new-drawing-template-sysvar+
   #:+templatepath-sysvar+
   #:*clautolisp-extension-sysvar-names*
   ;; BricsCAD-dialect sysvar overlay
   #:*bricscad-absent-sysvars*
   #:*bricscad-factory-defaults*
   #:apply-bricscad-dialect-sysvars
   ;; command-log.lisp: the per-drawing command-history log
   #:apply-command-log-preferences
   #:command-log-state-directory
   #:command-log-output
   #:command-log-input-line
   #:command-log-name
   #:cador-open-command-log
   #:cador-close-command-log
   #:*command-log-channel-active*
   ;; Entity-allocation helpers (Phase 10)
   #:cador-creation-order
   #:cador-next-handle-counter
   #:cador-allocate-handle
   #:cador-find-entity-by-handle
   ;; Prompt / interaction helpers (Phase 12)
   #:cador-pending-initget
   #:cador-tblnext-iterators
   #:initget-state
   #:initget-bits
   #:initget-keywords
   ;; The pictures of the plots: a system with decoders sets them
   #:*picture-reader*
   #:*octets-packer*
   #:*octets-unpacker*
   ;; COM bridge (Phase 13)
   #:cador-com-object
   #:make-cador-com-object
   #:cador-com-object-id
   #:cador-com-object-progid
   #:cador-com-object-properties
   #:cador-com-object-methods
   #:cador-com-object-released-p
   #:cador-com-object-collection-p
   #:cador-com-object-collection-members
   #:cador-com-object-collection-kind
   #:cador-com-objects
   #:cador-next-com-counter
   #:cador-allocate-com-id
   #:cador-find-com-object
   #:*com-progids*
   #:register-com-progid
   #:populate-default-com-progids
   ;; cadgui port (qt6-gui epic): the cador-side GUI support API consumed by
   ;; the cadgui system -- command-name / known-command predicates, per-document
   ;; pick state, pick-first selection, entity grip geometry, the prompt
   ;; projection flag, the scene display list, and read-prompt-line.
   #:cador-command-name
   #:cador-known-command-p
   #:cador-last-pick
   #:clear-cador-last-pick
   #:cador-pick-first-entity
   #:set-cador-pick-tolerance
   #:entity-grip-points
   #:cador-dynamic-parameter-grips
   #:cador-dynamic-discrete-grips
   #:grip-at-point
   #:*cador-ui-projection*
   #:read-prompt-line
   #:cador-entity-scene-item
   #:cador-scene-display-list
   #:cador-scene-extents
   #:cador-scene-snap-points
   #:cador-scene-entity-kinds
   #:cador-scene-entity-z-values
   #:cador-scene-entity-hatch-patterns))
