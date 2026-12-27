(in-package #:clautolisp.autolisp-builtins-core.tests)

;;;; What every object of the drawing has in ActiveX, the SortentsTable and the Preferences: probe-members-of-objects,
;;;; probe-common-members, probe-sortents-table, probe-preferences (2026-12-27).

(in-suite autolisp-builtins-core-suite)

(defun %members-give (dialect expected source)
  (is (equal expected (%activex-print dialect source)) "~A: ~A" dialect source))

(test symbol-tables-and-records-are-objects
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%members-give dialect "(T T T)"
                   "(mapcar '(lambda (o) (equal (vla-get-handle o) (vla-get-handle (vla-handletoobject doc (vla-get-handle o))))) (list (vla-get-layers doc) (vla-item (vla-get-layers doc) \"0\") (vla-get-layouts doc)))")
    ;; the owner of a record is its table, that of a table the drawing
    (%members-give dialect "(T 0)"
                   "(setq ls (vla-get-layers doc)) (list (= (vla-get-ownerid (vla-item ls \"0\")) (vla-get-objectid ls)) (vla-get-ownerid ls))")
    (%members-give dialect "(\"LAYER\" \"TABLE\")"
                   "(setq ls (vla-get-layers doc)) (mapcar '(lambda (o) (cdr (assoc 0 (entget (vlax-vla-object->ename o))))) (list (vla-item ls \"0\") ls))")
    ;; the dictionary of the layouts owns them, whatever their reactors
    (%members-give dialect "T"
                   "(setq ls (vla-get-layouts doc)) (= (vla-get-ownerid (vla-item ls \"Model\")) (vla-get-objectid ls))")))

(test extended-data-of-a-record
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%members-give dialect "((1001 1000) (\"DV_APP\" \"text\") \"text\")"
                   "(setq l (vla-add (vla-get-layers doc) \"DVL\") ty (vlax-make-safearray vlax-vbInteger '(0 . 1)) va (vlax-make-safearray vlax-vbVariant '(0 . 1))) (vlax-safearray-fill ty '(1001 1000)) (vlax-safearray-fill va '(\"DV_APP\" \"text\")) (vla-setxdata l ty va) (vla-getxdata l \"DV_APP\" 'a 'b) (list (vlax-safearray->list a) (mapcar 'vlax-variant-value (vlax-safearray->list b)) (cdr (assoc 1000 (cdr (assoc \"DV_APP\" (cdr (assoc -3 (entget (tblobjname \"LAYER\" \"DVL\") '(\"DV_APP\")))))))))")))

(test records-can-be-erased
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%members-give dialect (if (eq dialect :bricscad-v27) "(NIL NIL)" "(nil nil)")
                   "(vla-erase (vla-add (vla-get-layers doc) \"DVL\")) (vla-delete (vla-add (vla-get-dimstyles doc) \"DVD\")) (list (tblsearch \"LAYER\" \"DVL\") (tblsearch \"DIMSTYLE\" \"DVD\"))")
    (%members-give dialect "ERR" "(vla-delete (vla-item (vla-get-linetypes doc) \"Continuous\"))")))

(test objects-of-a-dictionary-are-not-graphical
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (is (string-equal "(nil nil nil T T)"
                      (%activex-print dialect "(setq d (vla-get-dictionaries doc)) (list (vlax-property-available-p d 'Layer) (vlax-property-available-p d 'Visible) (vlax-method-applicable-p d 'Move) (vlax-method-applicable-p d 'GetXData) (vlax-property-available-p d 'Handle))")))
    ;; what the products only read
    (is (string-equal "(nil nil nil T)"
                      (%activex-print dialect "(list (vlax-property-available-p doc 'Layers T) (vlax-property-available-p tss 'Handle T) (vlax-property-available-p (vla-item tss 0) 'Name T) (vlax-property-available-p doc 'ActiveLayer T))")))))

(defparameter +sort-table-prelude+
  "(foreach x '(0.0 1.0 2.0 3.0) (vla-addpoint ms (vlax-3d-point x 0.0 0.0)))
   (setq objects (list (vla-item ms 0) (vla-item ms 1) (vla-item ms 2) (vla-item ms 3)))
   (setq st (vla-addobject (vla-getextensiondictionary ms) \"ACAD_SORTENTS\" \"AcDbSortentsTable\"))
   (defun some (l / a) (setq a (vlax-make-safearray vlax-vbObject (cons 0 (1- (length l))))) (vlax-safearray-fill a (mapcar '(lambda (i) (nth i objects)) l)) a)
   (defun numbers (a) (mapcar '(lambda (o) (vl-position (vla-get-handle o) (mapcar 'vla-get-handle objects))) (vlax-safearray->list a)))
   (defun order (honor / a) (vla-getfulldraworder st 'a honor) (numbers a)) "
  "Four points and the SortentsTable of model space; (order HONOR) is their order.")

(test sortents-table-methods
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (flet ((gives (expected source)
             (%members-give dialect expected (concatenate 'string +sort-table-prelude+ source))))
      (gives "\"AcDbSortentsTable\"" "(vla-get-objectname st)")
      (gives "(0 1 2 3)" "(order :vlax-true)")
      (gives "(2 3 0 1)" "(vla-movetotop st (some '(1 0))) (order :vlax-true)")
      (gives "(1 3 0 2)" "(vla-movetobottom st (some '(3 1))) (order :vlax-true)")
      (gives "(1 2 0 3)" "(vla-moveabove st (some '(0)) (nth 2 objects)) (order :vlax-true)")
      (gives "(0 3 1 2)" "(vla-movebelow st (some '(3)) (nth 1 objects)) (order :vlax-true)")
      (gives "(2 1 0 3)" "(vla-swaporder st (nth 0 objects) (nth 2 objects)) (order :vlax-true)")
      (gives "(3 1 2 0)" "(vla-setrelativedraworder st (some '(3 0))) (order :vlax-true)")
      (gives "\"*Model_Space\"" "(vla-get-name (vla-block st))")
      (gives "ERR" "(vla-movetotop st (nth 0 objects))"))))

(test preferences-of-the-drawing-are-system-variables
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%members-give dialect "(2 7 0 95)"
                   "(setq p (vla-get-preferences doc)) (vla-put-contourlinespersurface p 7) (vla-put-solidfill p :vlax-false) (vla-put-objectsortbyplotting p :vlax-false) (list (progn (setvar \"SPLINESEGS\" 2) (vla-get-segmentperpolyline p)) (getvar \"ISOLINES\") (getvar \"FILLMODE\") (getvar \"SORTENTS\"))"))
  ;; BricsCAD does not know the other bits of SORTENTS there
  (%members-give :autocad-2022 "(:vlax-true :vlax-false 111)"
                 "(setq p (vla-get-preferences doc) old (vla-get-objectsortbyregens p)) (vla-put-objectsortbyregens p :vlax-false) (list old (vla-get-objectsortbyregens p) (getvar \"SORTENTS\"))")
  (%members-give :bricscad-v27 "(:VLAX-FALSE 127)"
                 "(setq p (vla-get-preferences doc)) (vla-put-objectsortbyregens p :vlax-true) (list (vla-get-objectsortbyregens p) (getvar \"SORTENTS\"))"))

(test preferences-of-the-application
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (is (string-equal "(30 7 nil :vlax-true 0)"
                      (%activex-print dialect "(setq p (vla-get-preferences (vlax-get-acad-object))) (vla-put-autosaveinterval (vla-get-opensave p) 30) (setvar \"PICKBOX\" 7) (vla-put-autosnapmarker (vla-get-drafting p) :vlax-false) (vla-put-truecolorimages (vla-get-display p) :vlax-true) (list (getvar \"SAVETIME\") (vla-get-pickboxsize (vla-get-selection p)) (= 1 (logand 1 (getvar \"AUTOSNAP\"))) (vla-get-truecolorimages (vla-get-display p)) (progn (vla-put-singledocumentmode (vla-get-system p) :vlax-false) (getvar \"SDI\")))")))
    ;; a colour is a VARIANT, and is kept
    (%members-give dialect "(19 255)"
                   "(setq d (vla-get-display (vla-get-preferences (vlax-get-acad-object)))) (vla-put-graphicswinmodelbackgrndcolor d 255) (setq v (vla-get-graphicswinmodelbackgrndcolor d)) (list (vlax-variant-type v) (vlax-variant-value v))")
    (%members-give dialect "ERR" "(vla-put-textfontsize (vla-get-display (vla-get-preferences (vlax-get-acad-object))) \"ten\")"))
  (%members-give :autocad-2022 "\"Consolas\"" "(vla-get-textfont (vla-get-display (vla-get-preferences (vlax-get-acad-object))))")
  (%members-give :bricscad-v27 "ERR" "(vla-get-textfont (vla-get-display (vla-get-preferences (vlax-get-acad-object))))"))
