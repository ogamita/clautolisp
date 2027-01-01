(defpackage #:clautolisp.drawing
  (:use #:cl)
  (:documentation "Phase 17a — the drawing value object.

A DRAWING is a first-class, backend-independent Common-Lisp value
holding the persistent contents of a CAD drawing database: its
entities (keyed by hex handle), block / symbol tables, named-object
dictionary, header (drawing-resident system) variables, the handle
allocator, the DXF/DWG class table, and file provenance.

This package speaks *pure* Common-Lisp values only. The AutoLISP
wrapper types (autolisp-ename, autolisp-string, …) are not visible
here; wrapping/unwrapping is the host adapter's job
(clautolisp.cador and, later, the LiveHost). cador
holds one or more of these drawings and delegates its entity /
table / sysvar surface to the active one.

The data-carrier structs (ENTITY-HANDLE, SYMBOL-TABLE-RECORD,
DICTIONARY, SYSVAR-CELL) live here and are re-exported by cador
for backward compatibility with code and tests that imported them
from the cador package before the Phase-17a extraction.")
  (:export
   ;; The drawing value object.
   #:drawing
   #:make-drawing
   #:make-drawing-from-template
   #:drawing-template-path
   #:drawing-p
   #:drawing-name
   #:drawing-path
   #:drawing-dbmod
   #:note-drawing-modified
   #:drawing-format
   #:drawing-version
   #:drawing-codepage
   #:drawing-entities
   #:drawing-creation-order
   #:drawing-handle-seed
   #:drawing-tables
   #:drawing-named-object-dictionary
   #:drawing-root-dictionary-handle
   #:drawing-header-variables
   #:drawing-classes
   #:drawing-properties
   #:drawing-custom-properties
   #:drawing-property
   #:*dxf-carets*
   #:*dxf-defaults-written*
   #:*dxf-types-left-out*
   #:*dxf-surfaces-as-bodies* #:*surfaces-without-dwg*
   #:type-listed-p
   ;; Data carrier: entity.
   #:entity-handle
   #:make-entity-handle
   #:entity-handle-id
   #:entity-handle-kind
   #:entity-handle-block
   #:entity-handle-layer
   #:entity-handle-data
   #:entity-handle-deleted-p
   #:entity-handle-object-p
   ;; Data carrier: symbol-table record.
   #:symbol-table-record
   #:make-symbol-table-record
   #:symbol-table-record-id
   #:symbol-table-record-kind
   #:symbol-table-record-name
   #:symbol-table-record-data
   ;; Data carrier: dictionary.
   #:dictionary
   #:make-dictionary
   #:dictionary-id
   #:dictionary-entries
   ;; Data carrier: sysvar / header-variable cell.
   #:sysvar-cell
   #:make-sysvar-cell
   #:sysvar-cell-scope
   #:*drawing-modification-hook*
   #:*drawing-modification-count*
   #:copy-sysvar-cell
   #:sysvar-cell-name
   #:sysvar-cell-kind
   #:sysvar-cell-value
   #:sysvar-cell-read-only-p
   #:sysvar-cell-host-derived-p
   ;; Carrier predicates.
   #:entity-handle-p
   #:symbol-table-record-p
   #:dictionary-p
   #:sysvar-cell-p
   ;; Conditions (Phase 17b).
   #:drawing-error
   #:drawing-library-unavailable
   #:drawing-read-error
   #:drawing-write-error
   #:drawing-format-error
   #:drawing-error-drawing
   #:drawing-error-handle
   #:drawing-error-format-control
   #:drawing-error-format-arguments
   #:drawing-error-source
   #:drawing-error-source-format
   #:drawing-error-cause
   #:drawing-error-destination
   #:drawing-error-target-format
   #:drawing-error-bad-format
   #:drawing-error-location
   ;; Construction.
   #:copy-drawing
   #:restore-drawing
   ;; What changed between two moments, to be made again.
   #:mark-drawing
   #:marked-entity-data
   #:drawing-changes
   #:drawing-change
   #:change-what
   #:change-key
   #:change-value
   #:change-gone
   #:change-object
   #:make-change-again
   #:order-new-entities
   #:*handle-source*
   #:*handle-log*
   ;; Handle normalisation.
   #:handle->integer
   #:handle->string
   #:*release-12-drawing*
   #:*read-as-autocad-p*
   ;; Persistence.
   #:register-drawing-codec
   #:find-drawing-codec
   #:probe-drawing-format
   #:*default-drawing-format*
   #:*default-drawing-version*
   #:read-drawing
   #:write-drawing
   #:*drawing-codecs*
   ;; DXF codec (Phase 17c).
   #:dxf-read-drawing
   #:dxf-write-drawing
   #:dxf-write-binary-drawing
   #:dxf-read-drawing-from-stream
   #:dxf-write-drawing-to-stream
   #:dxf-read-binary-drawing-from-stream
   #:dxf-write-binary-drawing-to-stream
   #:dxf-binary-file-p
   #:dxf-code-type
   #:dxf-binary-value-kind
   #:double->bits
   ;; ACIS data (acis.lisp)
   #:acis-entity-p
   #:acis-turned-line
   #:acis-plain-p
   #:acis-plain-lines
   #:acis-lines
   #:acis-groups
   #:acis-sheet-tokens
   #:with-acis-lines
   ;; the text of an MTEXT
   #:mtext-parts
   #:with-one-text
   #:with-text-parts
   #:acis-number-text
   #:acis-typed-records
   #:acis-spline-function
   #:acis-transform
   #:acis-with-transform
   #:acis-bytes
   #:acis-lines-of-bytes
   #:acis-file-lines
   #:acis-bodies-of-file
   #:acis-lines-as-now
   #:bits->double
   ;; Entity introspection.
   #:find-entity
   #:map-entities
   #:do-entities
   #:drawing-entity-count
   #:entity-dxf
   #:entity-kind
   #:entity-handle-string
   #:entity-handle-integer
   ;; Symbol-table introspection.
   #:drawing-table
   #:map-table-records
   #:find-table-record
   #:find-table-record-by-handle
   #:table-record-dxf
   ;; Block definitions.
   #:drawing-blocks
   #:add-block
   #:find-block
   #:map-blocks
   #:block-entities
   #:insert-drawing
   #:insert-block-contents
   #:copy-into-drawing
   #:*inserting-reference*
   #:block-units
   #:layout-block-name-p
   ;; Non-graphical objects (xrecords etc.).
   #:drawing-objects
   #:add-object
   #:find-object
   #:map-objects
   ;; Dictionary introspection / mutation.
   #:drawing-dictionary
   #:dictionary-get
   #:map-dictionary
   #:dictionary-put
   #:dictionary-remove
   ;; Named-object-dictionary tree, xrecords, appid (dictionary.lisp).
   #:graphical-entity-p
   #:dictionary-entity-p
   #:ensure-root-dictionary
   #:find-dictionary
   #:dictionary-object-entries
   #:dictionary-entries-as-made
   #:dictionary-data-sorted
   #:dictionary-member-handle
   #:dictionary-add-entry
   #:dictionary-remove-entry
   #:dictionary-rename-entry
   #:appid-registered-p
   #:register-appid
   ;; Header-variable introspection.
   #:drawing-variable
   #:drawing-variable-cell
   #:map-variables
   ;; Mutation.
   #:allocate-handle
   #:add-entity
   #:modify-entity
   #:entity-deleted-status
   #:set-entity-deleted-status
   #:togglef
   #:set-drawing-variable
   #:ensure-drawing-variable
   #:add-table-record
   #:ensure-record-handle #:key-of-record
   #:remove-table-record
   ;; Entity-family registry + ENTMAKE/ENTMAKEX validation.
   #:entity-family
   #:entity-family-p
   #:entity-family-name
   #:entity-family-kind
   #:entity-family-required
   #:entity-family-subclasses
   #:entity-family-defaults
   #:entity-family-graphical-p
   #:entity-family-complex-p
   #:entity-family-subentity-p
   #:entity-family-since-r13-p
   #:register-entity-family
   #:find-entity-family
   #:attribute-parts #:joined-attribute #:plain-mtext
   #:entity-family-names
   #:validate-entity-dxf
   ;; Divergence D1: R13+ subclass-marker contract (pure inspection).
   #:entity-family-expected-markers
   #:dimension-class-markers
   #:entity-dxf-missing-markers))
