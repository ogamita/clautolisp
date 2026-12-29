(defpackage #:clautolisp.autolisp-host
  (:use #:cl)
  (:import-from #:clautolisp.autolisp-runtime
                #:signal-autolisp-runtime-error)
  (:export
   ;; Protocol class hierarchy
   #:host
   #:nihil
   #:make-nihil
   #:*nihil*
   #:host-name
   ;; Predicates / introspection
   #:hostp
   ;; The canonical raisers of the host condition taxonomy (D1 §15)
   #:signal-host-not-supported
   #:signal-unavailable-in-headless
   #:signal-not-yet-implemented
   #:signal-backend-error
   ;; --- Session and document management (D1 Group 1) -------------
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
   ;; --- Entity API (autolisp-spec ch.16) -------------------------
   #:host-entget
   #:host-entmod
   #:host-entmake
   #:host-entmakex
   #:host-entdel
   #:host-entity-erased-p
   #:host-object-properties
   #:host-object-property
   #:host-put-object-property
   #:host-layout-viewport
   #:host-viewport-layer-property
   #:host-layer-state
   #:host-put-viewport-layer-property
   #:host-entupd
   #:host-entlast
   #:host-entnext
   #:host-handent
   ;; --- Selection-set API ----------------------------------------
   #:host-ssget
   #:host-entsel
   #:host-nentsel
   #:host-nentselp
   #:host-ssadd
   #:host-ssdel
   #:host-forget-previous-selection
   #:host-set-dbmod
   #:host-ssname
   #:host-ssnamex
   #:host-sslength
   #:host-ssmemb
   #:host-ssgetfirst
   #:host-sssetfirst
   ;; --- Symbol tables --------------------------------------------
   #:host-tblsearch
   #:host-tblnext
   #:host-tblobjname
   #:host-table-records
   #:host-local-undo
   #:host-annotation-scales
   #:host-add-annotation-scale
   #:host-remove-annotation-scale
   #:host-object-annotation-scales
   #:host-annotate-object
   #:host-deannotate-object
   #:host-reset-annotations
   #:host-project-to-entity
   #:host-boundary-polyline
   #:host-subentities-at
   ;; --- Dictionaries ---------------------------------------------
   #:host-namedobjdict
   #:host-dictsearch
   #:host-dictnext
   #:host-dictadd
   #:host-dictremove
   #:host-dictrename
   #:host-dictobjname
   #:host-regapp
   ;; --- System variables -----------------------------------------
   #:host-getcname
   #:host-command-aliases
   #:host-initcommandversion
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
   #:host-layout-names
   #:link-runtime-session-to-host
   #:request-host-document-activation
   #:note-host-document-closed
   #:host-registry-read #:host-registry-write
   #:host-registry-delete #:host-registry-descendents
   #:host-cfg-read #:host-cfg-write #:*session-cfg*
   ;; --- Command dispatch -----------------------------------------
   #:host-command
   #:host-command-log
   ;; --- Interactive prompts (autolisp-spec ch.18) ---------------
   #:host-prompt
   #:host-initget
   #:host-getstring
   #:host-open-prompt
   #:host-typed-input-ended
   #:host-command-input-kind
   #:host-getint
   #:host-getreal
   #:host-getpoint
   #:host-getcorner
   #:host-getdist
   #:host-getangle
   #:host-getorient
   #:host-getkword
   ;; --- Graphics -------------------------------------------------
   #:host-grdraw
   #:host-grtext
   #:host-grvecs
   #:host-grclear
   #:host-grread
   #:host-osnap
   #:host-international-snaps
   #:host-redraw
   ;; --- COM / Visual LISP COM bridge (Phase 13) -----------------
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
   #:host-vlax-collection-items
   ;; --- Curve geometry (curve-geometry.lisp) -----------------------
   #:*curve-point-tolerance*
   #:*curve-param-tolerance*
   #:current-curve-product
   #:parse-curve-dxf
   #:host-curve-descriptor
   #:make-curve-segment
   #:curve-type
   #:curve-length
   #:curve-total-angle
   #:curve-start-param
   #:curve-end-param
   #:curve-start-point
   #:curve-end-point
   #:curve-point-at-param
   #:curve-dist-at-param
   #:curve-param-at-dist
   #:curve-point-at-dist
   #:curve-param-at-point
   #:curve-dist-at-point
   #:curve-closest-point
   #:curve-first-deriv
   #:curve-second-deriv
   #:curve-closed-p
   #:curve-periodic-p
   #:curve-planar-p
   #:curve-closest-point-seen
   ;; smooth-curves.lisp
   #:de-boor
   #:ellipse-curve
   #:spline-curve
   #:curve-pieces
   #:*linear-text-function*
   #:*angular-text-function*
   #:linear-text
   #:angular-text
   #:curve-area-of-sides
   #:curve-area
   #:curve-enclosed-area))
