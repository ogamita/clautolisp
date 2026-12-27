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

;;; probe-mleaderstyle, probe-dimension-members, probe-record-members (2026-12-27)

(defparameter *mleader-style-source*
  "(setq s (vla-item (vla-item (vla-get-dictionaries doc) \"ACAD_MLEADERSTYLE\") \"Standard\") e (vlax-vla-object->ename s)) (defun g (c) (cdr (assoc c (entget e)))) (defun try (n v) (if (vl-catch-all-error-p (vl-catch-all-apply 'vlax-put-property (list s n v))) 'ERR (vlax-get-property s n))) ")

(defun %style-gives (dialect expected source)
  (%members-give dialect expected (concatenate 'string *mleader-style-source* source)))

(test members-of-a-multileader-style
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%style-gives dialect "(\"AcDbMLeaderStyle\" \"Standard\" 2 1 \"\" \"ByBlock\" \"Standard\")"
                  "(list (vla-get-objectname s) (vla-get-name s) (vla-get-contenttype s) (vla-get-leaderlinetype s) (vla-get-arrowsymbol s) (vla-get-leaderlinetypeid s) (vla-get-textstyle s))")
    (%style-gives dialect "(3.0 3.0 6 2 2.0 2.0 2.0)"
                  "(list (try \"ArrowSize\" 3.0) (g 44) (progn (try \"TextLeftAttachmentType\" 3) (g 174)) (progn (try \"TextRightAttachmentType\" 4) (g 178)) (progn (try \"BlockScale\" 2.0) (g 47)) (g 49) (g 140))")
    (%style-gives dialect "(ERR \"Standard\" 6 T)"
                  "(list (try \"TextStyle\" \"nothere\") (vla-get-textstyle s) (try \"FirstSegmentAngleConstraint\" 6) (equal (g 40) (/ pi 2) 1e-6))"))
  ;; the products differ
  (%style-gives :autocad-2022 "(ERR ERR ERR 0 1 0 \"words\")"
                "(list (try \"FirstSegmentAngleConstraint\" 13) (try \"TextLeftAttachmentType\" 9) (try \"MaxLeaderSegmentsPoints\" 1) (try \"TextAttachmentDirection\" 0) (progn (try \"ArrowSize\" 2.0) (g 295)) (progn (try \"DrawLeaderOrderType\" 1) (g 295)) (try \"TextString\" \"words\"))")
  (%style-gives :bricscad-v27 "(0 0 1 ERR 0 ERR)"
                "(list (try \"FirstSegmentAngleConstraint\" 13) (try \"TextLeftAttachmentType\" 9) (try \"MaxLeaderSegmentsPoints\" 1) (try \"TextAttachmentDirection\" 0) (progn (try \"ArrowSize\" 2.0) (g 295)) (try \"TextString\" \"words\"))"))

(test colours-and-name-of-a-multileader-style
  (%style-gives :autocad-2022 "(0 -1023410175 1 193)"
                "(setq c (vla-get-textcolor s) i (vla-get-colorindex c) m (vla-get-colormethod c)) (vla-put-colorindex c 1) (vla-put-textcolor s c) (list i (g 93) (vla-get-colorindex (vla-get-textcolor s)) m)")
  (%style-gives :bricscad-v27 "(0 3 -1023410173)" "(setq i (vla-get-textcolor s)) (vla-put-textcolor s 3) (list i (vla-get-textcolor s) (g 93))")
  (%members-give :autocad-2022 "(\"AcDbMLeaderStyle\" 0.18 7 \"N\" \"M\")"
                 "(setq d (vla-item (vla-get-dictionaries doc) \"ACAD_MLEADERSTYLE\") n (vla-addobject d \"N\" \"AcDbMLeaderStyle\")) (list (vla-get-objectname n) (vla-get-arrowsize n) (cdr (assoc 174 (entget (vlax-vla-object->ename n)))) (vla-get-name n) (progn (vla-put-name n \"M\") (vla-getname d n)))"))

(test properties-of-angles-and-lengths
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (is (string-equal "(nil nil nil T T T nil T)"
                      (%activex-print dialect "(defun p (x y) (vlax-3d-point (list x y 0.0))) (setq a (vla-adddimangular ms (p 0. 0.) (p 4. 0.) (p 0. 3.) (p 2. 2.)) o (vla-adddimordinate ms (p 1. 1.) (p 3. 2.) 1)) (append (mapcar '(lambda (n) (vlax-property-available-p a n)) '(AltUnits UnitsFormat LinearScaleFactor TextPrefix AngleFormat DimLineInside)) (list (vlax-property-available-p o 'Fit) (vlax-property-available-p o 'ExtLineFixedLen)))"))
        "~A" dialect)
    (%members-give dialect "((4.0 0.0 0.0) (0.0 1.0 0.0) 175 1)"
                   "(defun p (x y) (vlax-3d-point (list x y 0.0))) (setq a (vla-adddimangular ms (p 0. 0.) (p 4. 0.) (p 0. 3.) (p 2. 2.))) (vla-put-extline2startpoint a (p 0. 1.)) (vla-put-dimlineinside a :vlax-true) (setq x (cdr (assoc \"ACAD\" (cdr (assoc -3 (entget (vlax-vla-object->ename a) '(\"ACAD\")))))) x (member '(1070 . 175) x)) (list (vlax-safearray->list (vlax-variant-value (vla-get-extline1endpoint a))) (cdr (assoc 15 (entget (vlax-vla-object->ename a)))) (cdar x) (cdadr x))"))
  (is (string-equal "(T 100.0 T)" (%activex-print :autocad-2022 "(defun p (x y) (vlax-3d-point (list x y 0.0))) (setq a (vla-adddimaligned ms (p 0. 0.) (p 4. 0.) (p 2. 1.))) (list (vlax-property-available-p a 'SubUnitsFactor) (vla-get-subunitsfactor a) (vl-catch-all-error-p (vl-catch-all-apply 'vla-get-dimconstrname (list a))))")))
  (is (string-equal "nil" (%activex-print :bricscad-v27 "(defun p (x y) (vlax-3d-point (list x y 0.0))) (vlax-property-available-p (vla-adddimaligned ms (p 0. 0.) (p 4. 0.) (p 2. 1.)) 'SubUnitsFactor)"))))

(test points-of-the-length-of-an-arc
  ;; the arc of the dimension keeps its radius and passes at a third of the angle, or at two
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%members-give dialect "(\"3.5355 6.1237\" \"0.50\" T 2)"
                   "(mapcar 'setvar '(\"DIMZIN\" \"DIMTXT\" \"DIMASZ\" \"DIMGAP\" \"DIMTAD\" \"DIMTIH\" \"DIMTOH\" \"DIMTOFL\" \"DIMDEC\") '(0 0.18 0.18 0.09 0 1 1 0 4)) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun p (x y) (vlax-3d-point (list x y 0.0))) (setq a (vla-adddimarc ms (p 0. 0.) (p 4. 0.) (p 0. 4.) (p 4. 4.))) (vla-put-symbolposition a 0) (vla-put-arcpoint a (p 5. 5.)) (setq q (vlax-safearray->list (vlax-variant-value (vla-get-arcpoint a)))) (vla-put-arcstartparam a 0.5) (vla-put-hasleader a :vlax-true) (list (strcat (rtos (car q) 2 4) \" \" (rtos (cadr q) 2 4)) (rtos (vla-get-arcstartparam a) 2 2) (= :vlax-true (vla-get-hasleader a)) (progn (vla-put-symbolposition a 2) (vla-get-symbolposition a)))"))
  (%members-give :autocad-2022 "\"2.2897 1.6280\""
                 "(mapcar 'setvar '(\"DIMZIN\" \"DIMTXT\" \"DIMASZ\" \"DIMGAP\" \"DIMTAD\" \"DIMTIH\" \"DIMTOH\" \"DIMTOFL\" \"DIMDEC\") '(0 0.18 0.18 0.09 0 1 1 0 4)) (command \"_.-DIMSTYLE\" \"_S\" (getvar \"DIMSTYLE\") \"_Y\") (defun p (x y) (vlax-3d-point (list x y 0.0))) (setq a (vla-adddimangular ms (p 0. 0.) (p 4. 0.) (p 0. 3.) (p 2. 2.))) (vla-put-extline1startpoint a (p 1. 0.)) (vla-put-extline1endpoint a (p 5. 1.)) (setq q (cdr (assoc 16 (entget (vlax-vla-object->ename a))))) (strcat (rtos (car q) 2 4) \" \" (rtos (cadr q) 2 4))"))

(defparameter *font-source*
  "(setq s (vla-add (vla-get-textstyles doc) \"DVT\")) (vla-put-fontfile s \"txt.shx\") (defun font () (vla-getfont s 'a 'b 'c 'd 'e) (list a (= b :vlax-true) (= c :vlax-true) d e)) ")

(test font-of-a-text-style
  (flet ((gives (dialect expected source) (is (string-equal expected (%activex-print dialect (concatenate 'string *font-source* source))) "~A ~A" dialect source)))
    (gives :autocad-2022 "((\"\" nil nil 1 0) (\"Arial\" T nil 0 34) \"arialbd.ttf\")"
           "(list (font) (progn (vla-setfont s \"Arial\" :vlax-true :vlax-false 0 34) (font)) (vla-get-fontfile s))")
    (gives :bricscad-v27 "((\"\" nil nil 0 0) (\"Arial\" T nil 0 34) \"arial.ttf\")"
           "(list (font) (progn (vla-setfont s \"Arial\" :vlax-true :vlax-false 0 34) (font)) (vla-get-fontfile s))")
    (gives :autocad-2022 "T" "(vl-catch-all-error-p (vl-catch-all-apply 'vla-setfont (list s \"nothere\" :vlax-false :vlax-false 0 0)))")
    (gives :bricscad-v27 "(\"nothere\" \"\")" "(vla-setfont s \"nothere\" :vlax-false :vlax-false 0 0) (list (car (font)) (vla-get-fontfile s))")
    ;; another file ends it
    (gives :autocad-2022 "\"\"" "(vla-setfont s \"Arial\" :vlax-true :vlax-false 0 34) (vla-put-fontfile s \"txt.shx\") (car (font))")))

(test copy-from-of-a-dimension-style
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%members-give dialect "(7.5 3.25 1 ERR)"
                   "(defun p (x y) (vlax-3d-point (list x y 0.0))) (defun g (c) (cdr (assoc c (entget (tblobjname \"DIMSTYLE\" \"DVD\"))))) (setvar \"DIMASZ\" 7.5) (setq s (vla-add (vla-get-dimstyles doc) \"DVD\") a (vla-adddimaligned ms (p 0. 0.) (p 4. 0.) (p 2. 1.))) (vla-put-arrowheadsize a 3.25) (vla-put-textcolor a 1) (vla-copyfrom s doc) (list (g 41) (progn (vla-copyfrom s a) (g 41)) (g 178) (if (vl-catch-all-error-p (vl-catch-all-apply 'vla-copyfrom (list s nil))) 'ERR))"))
  ;; another style ends BricsCAD (dialect-warning-rules-tests)
  (%members-give :autocad-2022 "nil" "(setvar \"DIMCLRT\" 3) (setq s (vla-add (vla-get-dimstyles doc) \"DVD\")) (vla-copyfrom s doc) (vla-copyfrom s (vla-item (vla-get-dimstyles doc) \"Standard\")) (if (member '(178 . 3) (entget (tblobjname \"DIMSTYLE\" \"DVD\"))) T)"))

(test replace-in-a-dictionary
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%members-give dialect "(T T 3)"
                   "(setq d (vla-add (vla-get-dictionaries doc) \"DVX\") x (vla-addxrecord d \"A\") h (vla-get-handle x) y (vla-addxrecord d \"B\")) (vla-replace d \"A\" y) (list (equal (vla-get-handle (vla-item d \"A\")) (vla-get-handle y)) (vl-catch-all-error-p (vl-catch-all-apply 'vla-handletoobject (list doc h))) (progn (vla-replace d \"C\" y) (vla-get-count d)))")))

(test members-of-a-viewport-of-the-model
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%members-give dialect "(500 (1.0 2.0) 30.0 5.0 30.0 2.0 3.0 77.0 99.0)"
                   "(setq v (vla-add (vla-get-viewports doc) \"DVP\")) (defun q (x y / r) (setq r (vlax-make-safearray vlax-vbDouble '(0 . 1))) (vlax-safearray-fill r (list x y)) (vlax-make-variant r)) (vla-put-arcsmoothness v 500) (vla-put-snapbasepoint v (q 1. 2.)) (vla-put-width v 30.0) (setq w (vla-get-width v)) (vla-put-height v 5.0) (vla-setgridspacing v 2.0 3.0) (vla-getgridspacing v 'gx 'gy) (setq r (list (vla-get-arcsmoothness v) (vlax-safearray->list (vlax-variant-value (vla-get-snapbasepoint v))) w (vla-get-height v) (vla-get-width v) gx gy) s (vla-add (vla-get-views doc) \"DVV\")) (vla-put-height s 77.0) (vla-put-width s 99.0) (vla-setview v s) (append r (list (vla-get-height v) (vla-get-width v)))")
    (%members-give dialect "(\"sheets\" 0)" "(setq s (vla-add (vla-get-views doc) \"DVV\")) (vla-put-categoryname s \"sheets\") (list (vla-get-categoryname s) (vla-get-layoutid s))"))
  (%members-give :autocad-2022 "ERR" "(vla-put-arcsmoothness (vla-add (vla-get-viewports doc) \"DVP\") 0)"))

(defparameter *spline-source*
  "(defun reals (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length l)))) l))) (setq s (vla-addspline ms (reals '(0. 0. 0. 1. 2. 0. 3. 2. 0. 4. 0. 0.)) (vlax-3d-point '(1. 1. 0.)) (vlax-3d-point '(1. -1. 0.)))) (defun g (c / r) (foreach q (entget (vlax-vla-object->ename s)) (if (= c (car q)) (setq r (cons (cdr q) r)))) (reverse r)) (defun pt (p) (strcat (rtos (car p) 2 3) \" \" (rtos (cadr p) 2 3))) (setvar \"DIMZIN\" 0) (defun bad (f l) (if (vl-catch-all-error-p (vl-catch-all-apply f l)) 'err)) ")

(test spline-closed-and-raised
  ;; probes/sunset/probe-entity-members.lsp and -2
  (flet ((gives (dialect expected source) (is (string-equal expected (%activex-print dialect (concatenate 'string *spline-source* source))) "~A ~A" dialect source)))
    ;; through its fit points, and open again
    (gives :autocad-2022 "(\"-0.259 0.607\" 7 3115 5 (6 1064 4 \"0.191 0.809\"))"
           "(vla-put-closed2 s :vlax-true) (list (pt (nth 1 (g 10))) (length (g 10)) (car (g 70)) (vla-get-numberoffitpoints s) (progn (vla-put-closed2 s :vlax-false) (list (length (g 10)) (car (g 70)) (length (g 11)) (pt (nth 1 (g 10))))))")
    ;; by its control points
    (gives :autocad-2022 "((\"3.587 0.755\" \"3.649 0.351\") 9 2059 (:vlax-true 6) (6 8 \"0.527 0.527\" \"3.473 0.527\"))"
           "(vla-purgefitdata s) (vla-put-closed2 s :vlax-true) (list (list (pt (car (g 10))) (pt (cadr (g 10)))) (length (g 10)) (car (g 70)) (list (vla-get-isperiodic s) (vla-get-numberofcontrolpoints s)) (progn (vla-put-closed2 s :vlax-false) (list (length (g 10)) (car (g 70)) (pt (nth 1 (g 10))) (pt (nth 4 (g 10))))))")
    (gives :autocad-2022 "(\"0.395 0.395\" \"0.671 2.199\" 9 14 4 err err)"
           "(vla-elevateorder s 5) (list (pt (nth 1 (g 10))) (pt (nth 3 (g 10))) (length (g 10)) (length (g 40)) (vla-get-degree2 s) (bad 'vla-elevateorder (list s 4)) (bad 'vla-elevateorder (list s 27)))")
    (gives :autocad-2022 "(4 4 4)" "(mapcar '(lambda (n) (vla-put-degree2 s n) (vla-get-degree2 s)) '(4 2 11))")
    ;; weights
    (gives :autocad-2022 "(err err (1.0 2.0 3.0 1.0 1.0 1.0) \"1.750\" \"0.452 0.452\")"
           "(list (bad 'vla-put-weights (list s (reals '(1. 1. 1. 1. 1. 1.)))) (progn (vla-setweight s 1 2.0) (bad 'vla-put-weights (list s (reals '(1. 2.))))) (progn (vla-put-weights s (reals '(1. 2. 3. 1. 1. 1.))) (vlax-safearray->list (vlax-variant-value (vla-get-weights s)))) (progn (vla-put-weights s (reals '(1. 2. 1. 1. 1. 1.))) (vla-elevateorder s 5) (rtos (nth 1 (g 41)) 2 3)) \"0.452 0.452\")")
    ;; made by its control points, and by points again
    (gives :autocad-2022 "(1 0 1288 4 15)"
           "(vla-put-splinemethod s 1) (list (vla-get-splinemethod s) (progn (vla-put-splinemethod s 0) (vla-get-splinemethod s)) (car (g 70)) (vla-get-numberoffitpoints s) (vla-get-knotparameterization s))")
    (gives :bricscad-v27 "(err err err err 0)"
           "(list (bad 'vla-get-closed2 (list s)) (bad 'vla-put-degree2 (list s 4)) (bad 'vla-elevateorder (list s 5)) (progn (vla-purgefitdata s) (bad 'vla-purgefitdata (list s))) (vla-get-numberoffitpoints s))")))

(test members-of-hatches-references-and-meshes
  (flet ((gives (dialect expected source) (is (string-equal expected (%activex-print dialect source)) "~A ~A" dialect source)))
    (let ((hatch "(defun objs (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbobject (cons 0 (1- (length l)))) l))) (setq c (vla-addcircle ms (vlax-3d-point '(0. 0. 0.)) 5.0) k (vla-addcircle ms (vlax-3d-point '(0. 0. 0.)) 2.0) h (vla-addhatch ms 1 \"SOLID\" :vlax-true)) (vla-appendouterloop h (objs (list c))) (vla-appendinnerloop h (objs (list k))) (defun at (i / lo) (vla-getloopat h i 'lo) (mapcar 'vla-get-radius (vlax-safearray->list lo))) (list (at 0) (at 1) (vl-catch-all-error-p (vl-catch-all-apply 'at '(2))))")
          (block "(setq b (vla-add (vla-get-blocks doc) (vlax-3d-point '(0. 0. 0.)) \"DVB\")) (vla-addline b (vlax-3d-point '(0. 0. 0.)) (vlax-3d-point '(1. 1. 0.))) (setq i (vla-insertblock ms (vlax-3d-point '(4. 0. 0.)) \"DVB\" 1. 1. 1. 0.)) (vla-resetblock i) (vla-converttostaticblock i \"DVS\") (list (vla-get-name i) (vla-get-count (vla-item (vla-get-blocks doc) \"DVS\")) (vla-get-count b) (progn (vla-converttoanonymousblock i) (substr (vla-get-name i) 1 2)) (vl-catch-all-error-p (vl-catch-all-apply 'vla-converttostaticblock (list i \"DVB\"))))")
          (mesh "(defun reals (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length l)))) l))) (setq m (vla-add3dmesh ms 2 2 (reals '(0. 0. 0. 0. 1. 0. 1. 0. 0. 1. 1. 0.)))) (list (vl-catch-all-error-p (vl-catch-all-apply 'vla-appendvertex (list m (reals '(5. 5. 5.))))) (progn (vla-appendvertex m (reals '(2. 0. 0. 2. 1. 0.))) (list (vla-get-mvertexcount m) (length (vlax-safearray->list (vlax-variant-value (vla-get-coordinates m)))))))"))
      (dolist (dialect '(:autocad-2022 :bricscad-v27)) (gives dialect "((5.0) (2.0) T)" hatch))
      (gives :autocad-2022 "(\"DVS\" 1 1 \"*U\" T)" block)
      (gives :bricscad-v27 "(\"DVS\" 1 1 \"*U\" nil)" block)
      (gives :autocad-2022 "(T (3 18))" mesh)
      (gives :bricscad-v27 "(nil (2 12))" mesh))))

(test position-and-history-of-a-solid
  (flet ((gives (dialect expected source) (is (string-equal expected (%activex-print dialect source)) "~A ~A" dialect source)))
    (let ((source "(setq b (vla-addbox ms (vlax-3d-point '(6. 0. 0.)) 2. 3. 4.)) (vla-put-history b :vlax-true) (list (vla-get-history b) (vla-get-showhistory b) (if (vl-catch-all-error-p (vl-catch-all-apply 'vla-put-position (list b (vlax-3d-point '(7. 1. 0.))))) 'err (mapcar '(lambda (x) (atof (rtos x 2 3))) (vlax-safearray->list (vlax-variant-value (vla-get-centroid b))))))"))
      (gives :autocad-2022 "(:vlax-true :vlax-false err)" source)
      (gives :bricscad-v27 "(:vlax-true :vlax-false (7.0 1.0 2.0))" source))))

(test names-of-a-colour-and-of-a-multileader
  (flet ((gives (dialect expected source) (is (string-equal expected (%activex-print dialect source)) "~A ~A" dialect source)))
    (dolist (dialect '(:autocad-2022 :bricscad-v27))
      (gives dialect "(\"MyBook$MyColour\" 660510 \"MyBook\" \"MyColour\" T nil)"
             "(setq l (vla-addline ms (vlax-3d-point '(0. 0. 0.)) (vlax-3d-point '(1. 1. 0.))) c (vla-get-truecolor l)) (vla-setrgb c 10 20 30) (vla-setnames c \"MyColour\" \"MyBook\") (vla-put-truecolor l c) (setq e (entget (vlax-vla-object->ename l)) d (vla-get-truecolor l)) (list (cdr (assoc 430 e)) (cdr (assoc 420 e)) (vla-get-bookname d) (vla-get-colorname d) (vl-catch-all-error-p (vl-catch-all-apply 'vla-setcolorbookcolor (list c \"NoBook\" \"None\"))) (vla-delete c))"))
    (let ((leader "(defun reals (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length l)))) l))) (defun try (f v) (if (vl-catch-all-error-p (vl-catch-all-apply f (list m v))) 'err 'ok)) (setq m (vla-addmleader ms (reals '(0. 0. 0. 5. 5. 0.)) 0)) (vla-put-textstring m \"note\") (vla-put-textheight m 4.0) (vla-put-textlinespacingstyle m 2) (list (try 'vla-put-leaderlinetype \"Continuous\") (vla-get-leaderlinetype m) (try 'vla-put-leaderlinetype \"nothere\") (try 'vla-put-stylename \"Standard\") (try 'vla-put-stylename \"nothere\") (try 'vla-put-textdirection 9) (progn (vla-put-textdirection m 1) (vla-get-textdirection m)) (vla-get-textlinespacingstyle m) (try 'vla-put-textlinespacingfactor 9.0) (try 'vla-put-textlinespacingdistance 6.0) (vla-get-textlinespacingfactor m))"))
      (gives :autocad-2022 "(ok \"Continuous\" err ok err err 1 2 err ok 0.9)" leader)
      (gives :bricscad-v27 "(ok \"\" ok ok err ok 1 2 err err 1.0)" leader))))

(defparameter *attribute-lines-source*
  "(setq b (vla-add (vla-get-blocks doc) (vlax-3d-point '(1. 0. 0.)) \"DVL\") d (vla-addattribute b 2.5 0 \"Prompt\" (vlax-3d-point '(3. 4. 0.)) \"TAG\" \"val\")) (defun gr (o / r in) (foreach p (entget (vlax-vla-object->ename o)) (if (= (car p) 101) (setq in T)) (if (member (car p) (if in '(101 1 10 40 71 72) '(1 10 11 74))) (setq r (cons (if (listp (cdr p)) (cons (car p) (mapcar '(lambda (x) (atof (rtos x 2 3))) (cdr p))) p) r)))) (reverse r)) (vla-put-mtextattribute d :vlax-true) (defun bad (f l) (if (vl-catch-all-error-p (vl-catch-all-apply f l)) 'err 'ok)) ")

(test attributes-of-several-lines
  ;; probes/sunset/probe-entity-members.lsp and -2, probe-attribute-lines-file.lsp
  (flet ((gives (dialect expected source) (is (string-equal expected (%activex-print dialect (concatenate 'string *attribute-lines-source* source))) "~A ~A" dialect source)))
    (gives :autocad-2022 "((10 3.0 4.0 0.0) (1 . \"val\") (11 3.0 6.5 0.0) (74 . 3) (11 3.0 6.5 0.0) (101 . \"Embedded Object\") (10 3.0 6.5 0.0) (40 . 2.5) (71 . 1) (72 . 5) (1 . \"val\"))" "(gr d)")
    (gives :bricscad-v27 "((10 3.0 4.0 0.0) (1 . \"val\") (11 3.0 6.5 0.0) (74 . 3) (101 . \"Embedded Object\") (10 3.0 6.5 0.0) (40 . 2.5) (71 . 1) (72 . 1) (1 . \"TAG\"))" "(gr d)")
    ;; the width and the direction, and one line again
    (gives :autocad-2022 "(12.5 err 12.5 3 err :vlax-false 0.0 5)"
           "(vla-put-mtextboundarywidth d 12.5) (list (vla-get-mtextboundarywidth d) (bad 'vla-put-mtextboundarywidth (list d -1.0)) (vla-get-mtextboundarywidth d) (progn (vla-put-mtextdrawingdirection d 3) (vla-get-mtextdrawingdirection d)) (bad 'vla-put-mtextdrawingdirection (list d 9)) (progn (vla-put-mtextattribute d :vlax-false) (vla-get-mtextattribute d)) (vla-get-mtextboundarywidth d) (vla-get-mtextdrawingdirection d))")
    (gives :bricscad-v27 "(ok 0.0 1)" "(list (bad 'vla-put-mtextboundarywidth (list d -1.0)) (vla-get-mtextboundarywidth d) (vla-get-mtextdrawingdirection d))")
    ;; an attribute made from it has the lines at its place, from the base point of the block, and goes with its reference; a common group is not one of the lines
    (let ((source "(vla-put-textstring d \"a\\\\P{\\\\C1;b}\") (vla-put-color d 1) (setq i (vla-insertblock ms (vlax-3d-point '(10. 0. 0.)) \"DVL\" 2. 2. 2. (/ pi 2)) a (car (vlax-safearray->list (vlax-variant-value (vla-getattributes i))))) (vla-move i (vlax-3d-point '(0. 0. 0.)) (vlax-3d-point '(100. 0. 0.))) (vla-put-color a 3) (list (gr a) (cdr (assoc 62 (entget (vlax-vla-object->ename a)))) (vla-get-textstring a) (progn (command \"_.ATTSYNC\" \"_Name\" \"DVL\") (cdr (assoc 1 (cdr (member '(101 . \"Embedded Object\") (entget (entnext (vlax-vla-object->ename i))))))))) "))
      (gives :autocad-2022 "(((10 102.0 4.0 0.0) (1 . \"a b\") (11 97.0 4.0 0.0) (74 . 3) (11 97.0 4.0 0.0) (101 . \"Embedded Object\") (10 97.0 4.0 0.0) (40 . 5.0) (71 . 1) (72 . 5) (1 . \"a\\\\P{\\\\C1;b}\")) 3 \"a\\\\P{\\\\C1;b}\" \"a\\\\P{\\\\C1;b}\")" source)
      (gives :bricscad-v27 "(((10 102.0 4.0 0.0) (1 . \"a\\\\Pb\") (11 97.0 4.0 0.0) (74 . 3) (101 . \"Embedded Object\") (10 97.0 4.0 0.0) (40 . 5.0) (71 . 1) (72 . 1) (1 . \"a\\\\Pb\")) 3 \"a\\\\Pb\" \"a\\\\Pb\")" source))
    ;; ENTMAKE: AutoCAD does not take the lines
    (let ((source "(setq l '((0 . \"ATTDEF\") (100 . \"AcDbEntity\") (100 . \"AcDbText\") (10 3.0 4.0 0.0) (40 . 2.5) (1 . \"u\") (72 . 0) (11 3.0 6.5 0.0) (100 . \"AcDbAttributeDefinition\") (3 . \"P\") (2 . \"MADE\") (70 . 0) (74 . 3) (101 . \"Embedded Object\") (10 3.0 6.5 0.0) (40 . 2.5) (71 . 1) (72 . 5) (1 . \"u\\\\Pv\") (7 . \"Standard\") (11 1.0 0.0 0.0))) (list (if (entmake l) T) (vla-get-mtextattribute (vlax-ename->vla-object (entlast))))"))
      (gives :autocad-2022 "(T :vlax-false)" source)
      (gives :bricscad-v27 "(T :vlax-true)" source))))

(defparameter *members-prelude*
  "(setq app (vlax-get-acad-object)) (defun bad (f a / r) (setq r (vl-catch-all-apply f a)) (if (vl-catch-all-error-p r) 'err (if r r 'ok))) ")

(test the-windows-and-the-menus-of-the-application
  ;; probes/sunset/probe-application-members.lsp
  (flet ((gives (dialect expected source)
           (is (string-equal expected (%activex-print dialect (concatenate 'string *members-prelude* source))) "~A: ~A" dialect source)))
    (dolist (dialect '(:autocad-2022 :bricscad-v27))
      (gives dialect "(INT INT INT INT INT 3)"
             "(list (type (vla-get-height app)) (type (vla-get-windowleft app)) (type (vla-get-localeid app)) (type (vla-get-hwnd app)) (type (vla-get-width doc)) (vla-get-windowstate doc))")
      (gives dialect "(20 err err 3)"
             "(setq w (vla-get-width doc)) (vla-put-width doc (- w 20)) (list (- w (vla-get-width doc)) (bad 'vla-put-windowstate (list doc 7)) (bad 'vlax-put-property (list app 'HWND 5)) (vla-get-windowstate doc))")
      (gives dialect "(T T nil nil)"
             "(mapcar '(lambda (n) (vlax-property-available-p app n T)) '(\"Height\" \"WindowState\" \"LocaleId\" \"MenuBar\"))")
      (gives dialect ":vlax-false" "(vla-get-statusid app (vla-get-activeviewport doc))")
      (gives dialect "(0 0 0 err)"
             "(setq g (vla-item (vla-get-menugroups app) 0)) (list (vla-get-type g) (vla-get-count (vla-get-menus g)) (vla-get-count (vla-get-menubar app)) (bad 'vla-item (list (vla-get-menugroups app) \"NOTHERE\")))")
      (gives dialect "(\"\" :vlax-false \"\" nil)"
             "(setq u (vla-get-utility doc)) (list (vla-getinput u) (vla-isremotefile u \"C:/a.dwg\" 'r) r (vla-sendmodelessoperationstart u \"A\"))")
      (gives dialect "(safearray T \"C:/p\")"
             "(setq p (vla-get-preferences app) f (vla-get-files p)) (vla-getallprofilenames (vla-get-profiles p) 'r) (vla-setprojectfilepath f \"One\" \"C:/p\") (list (type r) (= (car (vlax-safearray->list r)) (vla-get-activeprofile (vla-get-profiles p))) (vla-getprojectfilepath f \"ONE\"))"))
    (let ((source "(list (bad 'vla-put-width (list doc -5)) (bad 'vla-loadarx (list app \"nothere.arx\")) (bad 'vla-deleteprofile (list (vla-get-profiles (vla-get-preferences app)) \"No\")) (bad 'vla-getprojectfilepath (list (vla-get-files (vla-get-preferences app)) \"No\")))"))
      (gives :autocad-2022 "(err err err err)" source)
      (gives :bricscad-v27 "(ok ok ok \"\")" source))))

(test the-usage-of-layers
  ;; Used stays what it was when GenerateUsageData was called
  (let ((source "(setq ls (vla-get-layers doc) l (vla-add ls \"L\") c (vla-addcircle ms (vlax-3d-point '(0 0 0)) 1.0)) (defun u () (mapcar 'vla-get-used (list l (vla-item ls \"0\")))) (setq a (u)) (vla-put-layer c \"L\") (setq b (u)) (vla-generateusagedata ls) (setq d (u)) (vla-put-layer c \"0\") (list a b d (u) (progn (vla-generateusagedata ls) (u)))"))
    (%members-give :autocad-2022 "((:vlax-false :vlax-true) (:vlax-false :vlax-true) (:vlax-true :vlax-true) (:vlax-true :vlax-true) (:vlax-false :vlax-true))" source)
    (%members-give :bricscad-v27 "((:VLAX-TRUE :VLAX-TRUE) (:VLAX-TRUE :VLAX-TRUE) (:VLAX-TRUE :VLAX-TRUE) (:VLAX-TRUE :VLAX-TRUE) (:VLAX-FALSE :VLAX-TRUE))" source)))

(defparameter *files-prelude*
  "(setq base (vl-filename-mktemp \"dvm\") c (vla-addcircle ms (vlax-3d-point '(5 5 0)) 2.0) l (vla-addline ms (vlax-3d-point '(0 0 0)) (vlax-3d-point '(9 9 0))) s (vla-add (vla-get-selectionsets doc) \"S\") s0 (vla-add (vla-get-selectionsets doc) \"S0\") a (vlax-make-safearray vlax-vbobject '(0 . 0))) (vlax-safearray-put-element a 0 c) (vla-additems s a) (defun is (x) (if (findfile (strcat base x)) (progn (vl-file-delete (strcat base x)) T))) (defun kinds (e / r) (while (setq e (entnext e)) (setq r (cons (list (cdr (assoc 0 (entget e))) (cdr (assoc 10 (entget e))) (cdr (assoc 40 (entget e)))) r))) (reverse r)) ")

(test the-files-of-a-document
  ;; probes/sunset/probe-application-members-2.lsp
  (flet ((gives (dialect expected source)
           (is (string-equal expected (%activex-print dialect (concatenate 'string *members-prelude* *files-prelude* source))) "~A: ~A" dialect source)))
    (dolist (dialect '(:autocad-2022 :bricscad-v27))
      ;; Wblock takes the set, erases nothing, and writes again
      (gives dialect "(ok ok 1 2 (\"CIRCLE\" (5.0 5.0 0.0)) T)"
             "(setq f (strcat base \".dxf\") r (bad 'vla-wblock (list doc f s)) q (bad 'vla-wblock (list doc f s)) n (vla-get-count ms) i (vla-insertblock ms (vlax-3d-point '(0 0 0)) f 1.0 1.0 1.0 0.0) e (entget (cdr (assoc -2 (tblsearch \"BLOCK\" (vla-get-name i)))))) (list r q (vla-get-count s) n (list (cdr (assoc 0 e)) (cdr (assoc 10 e))) (is \".dxf\"))")
      ;; Export: the name always gets the extension, and the drawing keeps its own
      (gives dialect "(ok T T err err err nil)"
             "(setq n (vla-get-name doc) r (bad 'vla-export (list doc base \"DXF\" s0))) (list r (= n (vla-get-name doc)) (is \".dxf\") (bad 'vla-export (list doc base \"XYZ\" s)) (bad 'vla-export (list doc base \"DWG\" s)) (bad 'vla-import (list doc (strcat base \".dxf\") (vlax-3d-point '(0 0 0)) 1.0)) (is \".dxf\"))"))
    (let ((source "(setq e (entlast)) (vla-export doc base \"dxf\" s) (list (bad 'vla-import (list doc (strcat base \".dxf\") (vlax-3d-point '(7 0 0)) 3.0)) (kinds e) (is \".dxf\"))"))
      (gives :autocad-2022 "(err nil T)" source)
      (gives :bricscad-v27 "(ok ((\"CIRCLE\" (22.0 15.0 0.0) 6.0) (\"LINE\" (7.0 0.0 0.0) nil)) T)" source))
    (let ((source "(list (bad 'vla-wblock (list doc (strcat base \".dxf\") s0)) (is \".dxf\") (bad 'vla-wblock (list doc (strcat base \"/no/a.dxf\") s)))"))
      (gives :autocad-2022 "(ok nil ok)" source)
      (gives :bricscad-v27 "(err nil err)" source))
    ;; a shape file, then that of a font
    (let ((source "(defun wr (x h / f) (setq f (open (strcat base x) \"w\")) (write-line h f) (close f) (strcat base x)) (setq one (wr \".shx\" \"AutoCAD-86 shapes V1.0\") two (wr \"f.shx\" \"AutoCAD-86 unifont 1.0\") r (list (bad 'vla-loadshapefile (list doc one)) (bad 'vla-loadshapefile (list doc one)) (bad 'vla-loadshapefile (list doc two)) (bad 'vla-loadshapefile (list doc \"nothere.shx\")) (vla-get-count tss))) (is \".shx\") (is \"f.shx\") (append r (list (cdr (assoc 70 (tblsearch \"STYLE\" \"\")))))"))
      (gives :autocad-2022 "(ok ok err err 2 1)" source)
      (gives :bricscad-v27 "(ok err ok ok 2 1)" source))))

(test the-transactions-of-bricscad
  (let ((source "(setq c (vla-addcircle ms (vlax-3d-point '(0 0 0)) 1.0)) (vla-starttransaction doc) (setq n (vla-get-numtransactions doc)) (vla-addpoint ms (vlax-3d-point '(1 1 0))) (vla-put-color c 1) (vla-aborttransaction doc) (setq a (list n (vla-get-count ms) (vla-get-color c))) (vla-starttransaction doc) (vla-addpoint ms (vlax-3d-point '(1 1 0))) (vla-endtransaction doc) (append a (list (vla-get-count ms) (vla-get-numtransactions doc) (vla-endtransaction doc) (vla-aborttransaction doc) (vla-get-count ms)))"))
    (%members-give :bricscad-v27 "(1 1 256 2 0 NIL NIL 2)" source)
    (is (search "ERR" (string-upcase (%activex-print :autocad-2022 source))))))

(test the-references-of-a-block-on-bricscad
  (let ((source "(setq b (vla-add (vla-get-blocks doc) (vlax-3d-point '(0 0 0)) \"B\")) (vla-insertblock ms (vlax-3d-point '(1 0 0)) \"B\" 1.0 1.0 1.0 0.0) (list (length (vla-getreferences b)) (vla-get-isdependent b) (vla-get-isresolved b) (vla-get-isunloaded b) (vla-get-isfromoverlayreference b))"))
    (%members-give :bricscad-v27 "(1 :VLAX-FALSE :VLAX-FALSE :VLAX-FALSE :VLAX-FALSE)" source)
    (is (search "ERR" (string-upcase (%activex-print :autocad-2022 source))))))

(defparameter *cells-prelude*
  "(setq o1 0 o2 0 o3 0 o4 0 o5 nil ta (vla-addtable ms (vlax-3d-point '(0 0 0)) 4 3 9.0 30.0)) (vla-settext ta 2 1 \"data\") (setq red (vla-get-truecolor (vlax-ename->vla-object (entmakex '((0 . \"POINT\") (10 0.0 0.0 0.0) (62 . 1)))))) (defun own (n / i r) (setq i -1) (foreach g (entget (vlax-vla-object->ename ta)) (cond ((= 171 (car g)) (setq i (1+ i))) ((and (= i n) (member (car g) '(64 140 170))) (setq r (cons g r))))) (reverse r)) ")

(defun %cells-give (dialect expected source)
  (is (string-equal expected (%activex-print dialect (concatenate 'string *members-prelude* *cells-prelude* source))) "~A: ~A" dialect source))

(test the-overrides-of-a-cell
  ;; probes/sunset/probe-table-members.lsp and -2.lsp
  (let ((source "(vla-setcontentcolor2 ta 2 1 0 red) (vla-settextheight2 ta 2 1 0 6.0) (setq x (list (own 7) (vla-getoverride ta 2 1 0) (vla-gettextheight2 ta 2 1 0) (vlax-safearray->list (vla-getcellstyleoverrides ta 2 1)))) (vla-removealloverrides ta 2 1) (append x (list (own 7) (vla-getoverride ta 2 1 0)))"))
    (%cells-give :autocad-2022 "(((64 . 1) (140 . 6.0)) 163 6.0 (133 135 148) nil 3)" source)
    (%cells-give :bricscad-v27 "(((64 . 1) (140 . 6.0)) 160 6.0 (133 135) nil 0)" source))
  ;; SetOverride 32: the colour of the cell becomes its own
  (let ((source "(vla-setoverride ta 3 1 0 32) (list (vla-getoverride ta 3 1 0) (own 10))"))
    (%cells-give :autocad-2022 "(32 ((64 . 0)))" source)
    (%cells-give :bricscad-v27 "(32 nil)" source))
  (let ((source "(vla-settextheight ta acDataRow 5.0) (vlax-safearray->list (vla-get-tablestyleoverrides ta))"))
    (%cells-give :autocad-2022 "(23)" source)))

(test the-groups-of-the-lines-of-a-table
  ;; probes/sunset/probe-table-own-groups.lsp and probe-table-cell-groups.lsp
  (let ((source "(vla-setgridlineweight ta acHorzTop acDataRow 30) (vla-setgridcolor ta acVertLeft acTitleRow red) (vla-setgridvisibility ta acHorzTop acHeaderRow :vlax-false) (setq o6 nil) (foreach g (entget (vlax-vla-object->ename ta)) (cond ((= 94 (car g)) (setq o6 (list g))) ((= 141 (car g)) (setq o7 (if o7 o7 (reverse o6)))) (o6 (setq o6 (cons g o6))))) o7"))
    ;; the line between two kinds of rows is one, and the left ones have the code 63
    (%cells-give :autocad-2022 "((94 . 8) (95 . 20736) (96 . 68) (274 . 30) (276 . 30) (286 . 1) (63 . 1) (284 . 1) (276 . 30))" source))
  (let ((source "(vla-setcellgridlineweight ta 3 2 acRightMask 50) (vla-setcellgridcolor ta 3 2 acRightMask red) (vla-setcellgridcolor ta 2 2 acBottomMask red) (vla-setcelltextheight ta 3 2 3.5) (setq o6 -1) (foreach g (entget (vlax-vla-object->ename ta)) (cond ((= 171 (car g)) (setq o6 (1+ o6))) ((and (= o6 11) (member (car g) '(172 178 140 275 65 279 69))) (setq o7 (cons g o7))))) (reverse o7)"))
    (%cells-give :autocad-2022 "((172 . 3) (178 . 0) (140 . 3.5) (275 . 50) (65 . 1) (279 . -2) (69 . 1))" source)
    ;; BricsCAD has the colours before the lineweights, and the line above from the other cell
    (%cells-give :bricscad-v27 "((172 . 3) (178 . 1) (140 . 3.5) (65 . 1) (275 . 50))" source)))

(test the-lines-and-the-margins-of-a-cell
  (let ((source "(defun s () (list (vla-getgridvisibility2 ta 2 1 acHorzTop) (vla-getgridlineweight2 ta 2 1 acHorzTop) (vla-getgridlinestyle ta 2 1 acHorzTop) (vla-getgriddoublelinespacing ta 2 1 acHorzTop))) (setq x (s)) (vla-setgridlineweight2 ta 2 1 acHorzTop 50) (vla-setgridvisibility2 ta 2 1 acHorzTop :vlax-false) (vla-setgridlinestyle ta 2 1 acHorzTop acGridLineStyleDouble) (vla-setgriddoublelinespacing ta 2 1 acHorzTop 0.5) (list x (s))"))
    ;; AutoCAD tells the contrary of the visibility, and the lineweight for the space
    (%cells-give :autocad-2022 "((:vlax-false -2 1 -2.0) (:vlax-true 50 2 50.0))" source)
    (%cells-give :bricscad-v27 "((:vlax-true -2 1 0.045) (:vlax-false 50 2 0.5))" source))
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%cells-give dialect "(T 3.0 T err)"
                 "(setq m (vla-getmargin ta 2 1 acCellMarginLeft)) (vla-setmargin ta 2 1 acCellMarginLeft 3.0) (list (= m (vla-get-horzcellmargin ta)) (vla-getmargin ta 2 1 acCellMarginLeft) (= m (vla-getmargin ta 2 1 acCellMarginRight)) (bad 'vla-getmargin (list ta 2 1 3)))")
    (%cells-give dialect "(T T)"
                 "(defun id (n) (vla-get-objectid (vla-item (vla-get-linetypes doc) n))) (setq x (= (id \"ByBlock\") (vla-getgridlinetype ta 2 1 acHorzTop))) (vla-setgridlinetype ta 2 1 acHorzTop (id \"Continuous\")) (list x (= (id \"Continuous\") (vla-getgridlinetype ta 2 1 acHorzTop)))"))
  (%cells-give :autocad-2022 "(1 0)" "(vla-setcontentcolor2 ta 2 1 0 red) (vla-setgridcolor2 ta 2 1 acHorzTop red) (list (vla-get-colorindex (vla-getcontentcolor2 ta 2 1 0)) (vla-get-colorindex (vla-getgridcolor2 ta 2 1 acHorzTop)))"))

(test the-data-types-of-cells-and-rows
  (let ((source "(list (bad 'vla-getdatatype2 (list ta 2 1 0 'o1 'o2)) o1 o2 (progn (vla-setdatatype2 ta 2 0 0 acDouble acUnitDistance) (bad 'vla-getdatatype2 (list ta 2 0 0 'o1 'o2))) o1 o2 (bad 'vla-setdatatype (list ta acDataRow acLong acUnitless)) (bad 'vla-getdatatype (list ta acDataRow 'o1 'o2)) o1 (bad 'vla-setformat (list ta acDataRow \"%lu2\")) (bad 'vla-getformat (list ta acDataRow)))"))
    (%cells-give :autocad-2022 "(ok 4 0 ok 2 1 ok ok 1 ok \"%lu2\")" source)
    (%cells-give :bricscad-v27 "(err 0 0 err 0 0 err err 0 err err)" source))
  (let ((source "(vla-setcellvaluefromtext ta 2 0 \"12.5\" acParseOptionNone) (setq x (vla-gettext ta 2 0)) (list x (bad 'vla-resetcellvalue (list ta 2 0)) (vla-gettext ta 2 0) (bad 'vla-setvalue (list ta 2 2 0 7)))"))
    (%cells-give :autocad-2022 "(\"12.5\" ok \"\" ok)" source)
    (%cells-give :bricscad-v27 "(\"12.5\" err \"12.5\" err)" source)))

(test the-contents-and-the-state-of-a-cell
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%cells-give dialect "(1 \"data\" \"second\" \"second\" \"data\" \"\")"
                 "(setq n (vla-createcontent ta 2 1 1)) (vla-settextstring ta 2 1 1 \"second\") (setq x (list n (vla-gettext ta 2 1) (vla-gettextstring ta 2 1 1))) (vla-movecontent ta 2 1 0 1) (setq x (append x (list (vla-gettext ta 2 1) (vla-gettextstring ta 2 1 1)))) (vla-deletecontent ta 2 1) (append x (list (vla-gettext ta 2 1)))")
    (%cells-give dialect "(1 :vlax-false err err \"data\" ok)"
                 "(vla-setcellstate ta 2 1 acCellStateContentLocked) (setq x (list (vla-getcellstate ta 2 1) (vla-iscontenteditable ta 2 1) (bad 'vla-settext (list ta 2 1 \"x\")) (bad 'vla-setcellvalue (list ta 2 1 \"x\")) (vla-gettext ta 2 1))) (vla-setcellstate ta 2 1 0) (append x (list (bad 'vla-settext (list ta 2 1 \"x\"))))")
    ;; what is noted of a cell or a column follows it
    (%cells-give dialect "(\"_HEADER\" \"\" 2.0 \"Three\" 4 \"more\" 1 \"\")"
                 "(vla-settext ta 3 2 \"t\") (vla-setcellstyle ta 3 2 \"_HEADER\") (vla-setmargin ta 3 2 acCellMarginTop 2.0) (vla-setcolumnname ta 2 \"Three\") (vla-setcontentlayout ta 3 2 4) (vla-createcontent ta 3 2 1) (vla-settextstring ta 3 2 1 \"more\") (vla-insertrows ta 2 9.0 1) (vla-insertcolumns ta 0 30.0 1) (setq x (list (vla-getcellstyle ta 4 3) (vla-getcellstyle ta 3 2) (vla-getmargin ta 4 3 acCellMarginTop) (vla-getcolumnname ta 3) (vla-getcontentlayout ta 4 3) (vla-gettextstring ta 4 3 1))) (vla-deleterows ta 4 1) (vla-insertrows ta 4 9.0 1) (append x (list (vla-getcontentlayout ta 4 3) (vla-getcellstyle ta 4 3)))"))
  (let ((source "(list (bad 'vla-setcustomdata (list ta 2 1 \"Key\" \"v\")) (bad 'vla-getcustomdata (list ta 2 1 \"Key\" 'o5)) o5 (bad 'vla-getcustomdata (list ta 2 1 \"No\" 'o5)))"))
    (%cells-give :autocad-2022 "(ok ok \"v\" err)" source)
    (%cells-give :bricscad-v27 "(err err nil err)" source)))

(test the-region-that-is-selected-in-a-table
  (let ((source "(setq x (list (vla-get-hassubselection ta) (bad 'vla-getsubselection (list ta 'o1 'o2 'o3 'o4)) o1)) (vla-setsubselection ta 1 2 0 1) (vla-getsubselection ta 'o1 'o2 'o3 'o4) (setq x (append x (list (vla-get-hassubselection ta) o1 o2 o3 o4))) (vla-clearsubselection ta) (append x (list (vla-get-hassubselection ta)))"))
    (%cells-give :autocad-2022 "(:vlax-false err 0 :vlax-true 1 2 0 1 :vlax-false)" source)
    (%cells-give :bricscad-v27 "(:vlax-false ok -1 :vlax-true 1 2 0 1 :vlax-false)" source))
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%cells-give dialect "((1 3 1 2) (2 2 1 1) :vlax-false)"
                 "(defun pt (x y) (vlax-3d-point (list x y 0.0))) (defun sel (p q k) (vla-selectsubregion ta p q (vlax-3d-point '(0 0 1)) (vlax-3d-point '(1 0 0)) k :vlax-false 'o1 'o2 'o3 'o4) (list o1 o2 o3 o4)) (list (sel (pt 35.0 -12.0) (pt 80.0 -30.0) 2) (sel (pt 20.0 -12.0) (pt 80.0 -30.0) 1) (vla-get-hassubselection ta))")))

(test the-cell-styles-of-a-table-style
  (let ((new "(setq ts (vla-addobject (vla-item (vla-get-dictionaries doc) \"ACAD_TABLESTYLE\") \"DVT\" \"AcDbTableStyle\")) "))
    (flet ((gives (dialect expected source) (%cells-give dialect expected (concatenate 'string new source))))
      (dolist (dialect '(:autocad-2022 :bricscad-v27))
        ;; ENTGET of a new style, and those that every style has
        (gives dialect "(\"\" (2 5 5) 3)"
               "(setq g (entget (vlax-vla-object->ename ts))) (list (cdr (assoc 3 g)) (mapcar 'cdr (vl-remove-if-not '(lambda (p) (= 170 (car p))) g)) (vla-get-numcellstyles ts))")
        (gives dialect "(ok err ok 5 \"Mine (2)\" \"Other\" 2 1 1 5 :vlax-false :vlax-true)"
               "(list (bad 'vla-createcellstyle (list ts \"Mine\")) (bad 'vla-createcellstyle (list ts \"Mine\")) (bad 'vla-createcellstylefromstyle (list ts \"Yours\" \"_TITLE\")) (vla-get-numcellstyles ts) (vla-getuniquecellstylename ts \"Mine\") (vla-getuniquecellstylename ts \"Other\") (vla-getcellclass ts \"Mine\") (vla-getcellclass ts \"Yours\") (vla-getalignment2 ts \"Mine\") (vla-getalignment2 ts \"Yours\") (vla-getismergeallenabled ts \"Mine\") (vla-getismergeallenabled ts \"Yours\"))")
        (gives dialect "(9 7.0 1.0 \"%lu2\" 1 50 :vlax-false -2)"
               "(vla-createcellstyle ts \"M\") (vla-setalignment2 ts \"M\" 9) (vla-settextheight2 ts \"M\" 7.0) (vla-setrotation ts \"M\" 1.0) (vla-setformat2 ts \"M\" \"%lu2\") (vla-getformat2 ts \"M\" 'o5) (vla-setcolor2 ts \"M\" red) (vla-setgridlineweight2 ts \"M\" acHorzTop 50) (vla-setgridvisibility2 ts \"M\" acHorzTop :vlax-false) (list (vla-getalignment2 ts \"M\") (vla-gettextheight2 ts \"M\") (vla-getrotation ts \"M\") o5 (vla-get-colorindex (vla-getcolor2 ts \"M\")) (vla-getgridlineweight2 ts \"M\" acHorzTop) (vla-getgridvisibility2 ts \"M\" acHorzTop) (vla-getgridlineweight2 ts \"M\" acVertLeft))")
        ;; those of the rows are the same as by their types
        (gives dialect "3.0" "(vla-settextheight2 ts \"_DATA\" 3.0) (vla-gettextheight ts acDataRow)")
        (gives dialect "(ok err ok err err 4)"
               "(vla-createcellstyle ts \"A\") (vla-createcellstyle ts \"B\") (list (bad 'vla-renamecellstyle (list ts \"A\" \"C\")) (bad 'vla-renamecellstyle (list ts \"_DATA\" \"D\")) (bad 'vla-deletecellstyle (list ts \"B\")) (bad 'vla-deletecellstyle (list ts \"_DATA\")) (bad 'vla-deletecellstyle (list ts \"No\")) (vla-get-numcellstyles ts))")
        ;; a cell with a cell style, which then goes
        (gives dialect "(\"Big\" 8.0 ((170 . 1) (64 . 1) (140 . 8.0)) \"\")"
               "(vla-createcellstyle ts \"Big\") (vla-settextheight2 ts \"Big\" 8.0) (vla-setcolor2 ts \"Big\" red) (vla-put-stylename ta \"DVT\") (vla-setcellstyle ta 3 1 \"Big\") (setq x (list (vla-getcellstyle ta 3 1) (vla-getcelltextheight ta 3 1) (own 10))) (vla-deletecellstyle ts \"Big\") (append x (list (vla-getcellstyle ta 3 1)))"))
      (gives :autocad-2022 "(err 0 ok 2)" "(list (bad 'vla-getcellstyles (list ts 'o5)) (vla-get-templateid ts) (progn (vla-setdatatype2 ts \"_DATA\" 2 1) (bad 'vla-getdatatype2 (list ts \"_DATA\" 'o1 'o2))) o1)")
      (gives :bricscad-v27 "((\"_DATA\" \"_TITLE\" \"_HEADER\") err err)" "(vla-getcellstyles ts 'o5) (list (vlax-safearray->list o5) (bad 'vla-get-templateid (list ts)) (bad 'vla-getdatatype2 (list ts \"_DATA\" 'o1 'o2)))"))))

;;; probes/sunset/probe-last-members.lsp and -2.lsp

(test what-a-table-says-of-its-breaks
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%cells-give dialect "((:vlax-false :vlax-true) (:vlax-false :vlax-true) (:vlax-false :vlax-true) (:vlax-false :vlax-true) (:vlax-false :vlax-true))"
                 "(mapcar '(lambda (n / x) (setq x (vlax-get-property ta n)) (vlax-put-property ta n :vlax-true) (list x (vlax-get-property ta n))) '(AllowManualHeights AllowManualPositions RepeatTopLabels RepeatBottomLabels BreaksEnabled))")
    (%cells-give dialect "(1 4 20.0 20.0 -1.0 err 20.0)"
                 "(setq x (vla-get-tablebreakflowdirection ta)) (vla-put-tablebreakflowdirection ta 4) (vla-put-tablebreakheight ta 20.0) (setq x (list x (vla-get-tablebreakflowdirection ta) (vla-get-tablebreakheight ta) (vla-getbreakheight ta 0))) (vla-put-tablebreakheight ta -1.0) (vla-put-breakspacing ta 20.0) (append x (list (vla-get-tablebreakheight ta) (bad 'vla-put-breakspacing (list ta -1.0)) (vla-get-breakspacing ta)))"))
  (%cells-give :autocad-2022 "T" "(= (vla-get-height ta) (vla-get-tablebreakheight ta))")
  (%cells-give :bricscad-v27 "0.0" "(vla-get-tablebreakheight ta)"))

(test the-cell-of-a-table-at-a-point
  (flet ((source (y outside)
           (format nil "(list (bad 'vla-select (list ta (vlax-3d-point '(35.0 ~F 0.0)) (vlax-3d-point '(0 0 1)) (vlax-3d-point '(1 0 0)) 1.0 1.0 ~A 'o1 'o2)) o1 o2)" y outside)))
    (dolist (dialect '(:autocad-2022 :bricscad-v27))
      (%cells-give dialect "(ok 1 1)" (source -12.0 ":vlax-false"))
      ;; the title is one cell
      (%cells-give dialect "(ok 0 0)" (source 12.0 ":vlax-true")))
    (%cells-give :autocad-2022 "(err 0 0)" (source 12.0 ":vlax-false"))
    (%cells-give :bricscad-v27 "(ok -1 -1)" (source 12.0 ":vlax-false"))))

(test the-name-and-the-formats-of-a-table-style
  (flet ((gives (dialect expected source)
           (%cells-give dialect expected
                        (concatenate 'string "(setq td (vla-item (vla-get-dictionaries doc) \"ACAD_TABLESTYLE\") ts (vla-addobject td \"DVT\" \"AcDbTableStyle\")) " source))))
    (dolist (dialect '(:autocad-2022 :bricscad-v27))
      (gives dialect "(\"DVU\" err T err 0 6)"
             "(vla-put-name ts \"DVU\") (setq x (list (vla-get-name ts) (bad 'vla-item (list td \"DVT\")) (= (vla-get-handle ts) (vla-get-handle (vla-item td \"DVU\"))) (bad 'vla-put-name (list ts \"\")) (vla-get-bitflags ts))) (vla-put-bitflags ts 6) (append x (list (vla-get-bitflags ts)))")
      ;; the format of the rows is that of their cell style
      (gives dialect "(\"\" \"%lu2\" \"%lu2\" \"\")"
             "(setq x (vla-getformat ts acDataRow)) (vla-setformat ts acDataRow \"%lu2\") (vla-getformat2 ts \"_DATA\" 'o5) (list x (vla-getformat ts acDataRow) o5 (vla-getformat ts acTitleRow))")
      (gives dialect "(nil T nil T)"
             "(list (vlax-method-applicable-p ts 'GetContentColor) (vlax-method-applicable-p ts 'GetColor) (vlax-method-applicable-p ta 'GetColor) (vlax-method-applicable-p ta 'GetContentColor))"))
    (gives :autocad-2022 "ok" "(bad 'vla-put-name (list ts \"Standard\"))")
    (gives :bricscad-v27 "err" "(bad 'vla-put-name (list ts \"Standard\"))")
    (gives :bricscad-v27 "(ok err)" "(list (bad 'vla-setdatatype (list ts acDataRow acLong acUnitless)) (bad 'vla-getdatatype (list ts acDataRow 'o1 'o2)))")))

(test the-members-that-an-object-does-not-have
  (flet ((gives (dialect expected source)
           (is (string-equal expected (%activex-print dialect (concatenate 'string *members-prelude* source))) "~A: ~A" dialect source)))
    (dolist (dialect '(:autocad-2022 :bricscad-v27))
      (gives dialect "(nil T err)"
             "(setq p (vla-addpoint ms (vlax-3d-point '(1 2 0)))) (list (vlax-property-available-p p 'InsertionPoint) (vlax-property-available-p p 'Coordinates) (bad 'vla-get-insertionpoint (list p)))")
      (gives dialect "(nil nil T T)"
             "(command \"_.3DPOLY\" '(0 0 0) '(1 0 0) '(1 1 1) \"\") (setq p (vlax-ename->vla-object (entlast))) (mapcar '(lambda (n) (vlax-property-available-p p n)) '(Area Thickness Length Closed))")
      (gives dialect "(nil nil T)"
             "(list (vlax-method-applicable-p ms 'AddPViewport) (vlax-method-applicable-p (vla-add (vla-get-blocks doc) (vlax-3d-point '(0 0 0)) \"B\") 'AddPViewport) (vlax-method-applicable-p (vla-get-paperspace doc) 'AddPViewport))")
      ;; reading the viewports of the model does not keep one from being added to a layout
      (gives dialect "\"AcDbViewport\""
             "(vlax-for v (vla-get-viewports doc) (vla-get-name v)) (vla-get-objectname (vla-addpviewport (vla-get-paperspace doc) (vlax-3d-point '(5 5 0)) 4.0 3.0))")
      (gives dialect "(T T T)"
             "(mapcar '(lambda (o) (= (vla-get-name app) (vla-get-name o))) (list (vla-get-application app) (vla-get-parent (vla-get-menubar app)) (vla-get-application (vla-get-menugroups app))))"))
    (gives :autocad-2022 "nil" "(vlax-method-applicable-p (vla-addtable ms (vlax-3d-point '(0 0 0)) 4 3 9.0 30.0) 'GetFieldId32)")
    (gives :bricscad-v27 "(T 0)" "(setq ta (vla-addtable ms (vlax-3d-point '(0 0 0)) 4 3 9.0 30.0)) (list (vlax-method-applicable-p ta 'GetFieldId32) (vlax-invoke-method ta 'GetFieldId32 2 1))")))

(test the-field-of-a-cell-in-another-cell
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%cells-give dialect "(T T T nil err)"
                 "(vla-settext ta 2 1 \"%<\\\\AcExpr (1+2)>%\") (setq id (vla-getfieldid ta 2 1)) (vla-setfieldid ta 3 1 id) (list (= id (vla-getfieldid ta 3 1)) (/= 0 id) (= (vla-gettext ta 3 1) (vla-gettext ta 2 1)) (= \"\" (vla-gettext ta 3 1)) (bad 'vla-setfieldid (list ta 3 2 (vla-get-objectid ta))))"))
  (%cells-give :bricscad-v27 "(\"\" 0)" "(vla-setfieldid ta 2 1 0) (list (vla-gettext ta 2 1) (vla-getfieldid ta 2 1))"))

;;; probes/sunset/probe-viewport-members.lsp, -2.lsp and -3.lsp

(test the-grid-and-the-style-of-a-viewport-of-a-layout
  (flet ((gives (dialect expected source)
           (is (string-equal expected (%activex-print dialect (concatenate 'string *members-prelude* "(setq o1 nil o2 nil vp (vla-addpviewport (vla-get-paperspace doc) (vlax-3d-point '(5 5 0)) 4.0 3.0)) (defun g (c) (cdr (assoc c (entget (vlax-vla-object->ename vp))))) " source)))
               "~A: ~A" dialect source)))
    (dolist (dialect '(:autocad-2022 :bricscad-v27))
      (gives dialect "(10.0 10.0 2.0 3.0 (2.0 3.0 0.0) 4.0 5.0 (4.0 5.0 0.0))"
             "(vla-getgridspacing vp 'o1 'o2) (setq x (list o1 o2)) (vla-setgridspacing vp 2.0 3.0) (vla-getgridspacing vp 'o1 'o2) (setq x (append x (list o1 o2 (g 15)))) (vla-setsnapspacing vp 4 5) (vla-getsnapspacing vp 'o1 'o2) (append x (list o1 o2 (g 14)))")
      (gives dialect "(7.0 8.0 0.0)"
             "(vla-put-snapbasepoint vp (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble '(0 . 1)) '(7.0 8.0)))) (g 13)"))
    (gives :bricscad-v27 "(\"\" \"mono.ctb\" \"mono.ctb\")"
           "(setq x (vla-get-stylesheet vp)) (vla-put-stylesheet vp \"mono.ctb\") (list x (vla-get-stylesheet vp) (g 1))")
    (let ((source "(setq w (vla-add (vla-get-views doc) \"W\") x (list (bad 'vla-get-stylesheet (list vp)) (bad 'vla-get-modelview (list vp)) (bad 'vla-syncmodelview (list vp)) (bad 'vla-put-sheetview (list vp w)))) (append x (list (bad 'vla-get-hassheetview (list vp)) (bad 'vla-get-layerpropertyoverrides (list vp))))"))
      (gives :autocad-2022 "(err ok err ok :vlax-true :vlax-false)" source)
      (gives :bricscad-v27 "(\"\" err err err err err)" source))
    (gives :autocad-2022 "(:vlax-false nil \"W\" :vlax-true nil)"
           "(setq w (vla-add (vla-get-views doc) \"W\") x (list (vla-get-hassheetview vp) (vla-get-sheetview vp))) (vla-put-sheetview vp w) (setq x (append x (list (vla-get-name (vla-get-sheetview vp)) (vla-get-hassheetview vp)))) (vla-delete w) (append x (list (vla-get-sheetview vp)))")
    (let ((source "(list (bad 'vla-setgridspacing (list vp -1.0 3.0)) (bad 'vla-setsnapspacing (list vp 0.0 3.0)) (g 14) (bad 'vla-put-snapbasepoint (list vp (vlax-3d-point '(1 2 0)))))"))
      (gives :autocad-2022 "(err err (10.0 10.0 0.0) err)" source)
      (gives :bricscad-v27 "(ok ok (10.0 10.0 0.0) ok)" source))
    (gives :autocad-2022 "(1 3 2 \"Hidden\" err 3)"
           "(setq x (vla-get-visualstyle vp)) (vla-put-visualstyle vp 3) (list x (vla-get-visualstyle vp) (g 281) (cdr (assoc 2 (entget (g 348)))) (bad 'vla-put-visualstyle (list vp -1)) (vla-get-visualstyle vp))")
    (gives :bricscad-v27 "(1 3 2 \"Hidden\" err 3)"
           "(setq x (vla-get-visualstyle vp)) (vla-put-visualstyle vp 3) (list x (vla-get-visualstyle vp) (g 281) (cdr (assoc 2 (entget (g 348)))) (bad 'vla-put-visualstyle (list vp 99)) (vla-get-visualstyle vp))")
    ;; V25 always answers 0
    (gives :bricscad-v25 "(0 0 0)" "(setq x (vla-get-visualstyle vp)) (vla-put-visualstyle vp 3) (list x (vla-get-visualstyle vp) (g 281))")))

(test the-parts-of-a-viewport
  (flet ((gives (dialect expected source)
           (is (string-equal expected
                             (%activex-print dialect (concatenate 'string *members-prelude* "(setq vps (vla-get-viewports doc) vp (vla-add vps \"DV\")) (defun corner (v) (vlax-safearray->list (vlax-variant-value (vla-get-lowerleftcorner v)))) " source)))
               "~A: ~A" dialect source)))
    (gives :autocad-2022 "((0.0 0.5) 1 (0.0 0.5) ((0.0 0.5) (0.5 0.0) (0.0 0.0)) err)"
           "(vla-split vp acViewport3Above) (setq x (corner vp) y (length (vports))) (vla-put-activeviewport doc vp) (list x y (corner (vla-item vps \"*Active\")) (mapcar 'cadr (vports)) (bad 'vla-split (list vp 9)))")
    (gives :autocad-2022 "((0.5 0.0) (0.5 0.5))"
           "(vla-split vp acViewport2Vertical) (setq x (corner vp)) (vla-split vp acViewport4) (list x (progn (vla-split (vla-get-activeviewport doc) acViewport4) (corner (vla-get-activeviewport doc))))")
    (gives :bricscad-v27 "(err (0.0 0.0))" "(list (bad 'vla-split (list vp acViewport4)) (corner vp))")))

;;; probes/sunset/probe-sections.lsp to -8.lsp

(defparameter *sections-prelude*
  "(defun p (x y) (vlax-3d-point (list x y 0.0))) (defun sec (x1 x2 y) (vla-addsection ms (p x1 y) (p x2 y) (vlax-3d-point '(0.0 0.0 1.0)))) (defun pts (l) (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length l)))) l))) (defun all (o c) (vl-remove nil (mapcar '(lambda (x) (if (= c (car x)) (cdr x))) (entget (vlax-vla-object->ename o))))) (defun nums (v) (vlax-safearray->list (vlax-variant-value v))) ")

(defun %sections-give (dialect expected source)
  (is (string-equal expected (%activex-print dialect (concatenate 'string *members-prelude* *sections-prelude* source))) "~A: ~A" dialect source))

(test the-names-of-sections
  (let ((source "(setq s1 (sec 0.0 8.0 0.0) s2 (sec 0.0 9.0 5.0) x (mapcar 'vla-get-name (list s1 s2))) (vla-delete s1) (setq s3 (sec 0.0 9.0 9.0)) (list x (vla-get-name s3) (bad 'vla-put-name (list s3 (vla-get-name s2))) (bad 'vla-put-name (list s3 \"\")) (progn (vla-put-name s3 \"C\") (vla-get-name s3)))"))
    (%sections-give :autocad-2022 "((\"Section Plane (1)\" \"Section Plane (2)\") \"Section Plane (1)\" err err \"C\")" source)
    (%sections-give :bricscad-v27 "((\"\" \" (2)\") \"\" ok ok \"C\")" source)))

(test the-points-of-a-section
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%sections-give dialect "(\"AcDbSection\" 1 2 (0.0 0.0 0.0 8.0 0.0 0.0))"
                    "(setq s (sec 0.0 8.0 0.0)) (list (vla-get-objectname s) (vla-get-state s) (vla-get-numvertices s) (nums (vla-get-vertices s)))")
    ;; the step of a jog is a quarter of the line; with 10 the least of the two
    (%sections-give dialect "((0.0 0.0 0.0 2.0 0.0 0.0 2.0 2.0 0.0 8.0 2.0 0.0) (0.0 50.0 0.0 50.0 50.0 0.0 50.0 75.0 0.0 100.0 75.0 0.0))"
                    "(setq s (sec 0.0 8.0 0.0) r (sec 0.0 100.0 50.0)) (vla-createjog s (p 2.0 0.0)) (vla-createjog r (p 50.0 50.0)) (list (nums (vla-get-vertices s)) (nums (vla-get-vertices r)))")
    ;; four points are the line and the corners behind it
    (%sections-give dialect "(4 2 ((0.0 150.0 0.0) (20.0 150.0 0.0)) ((20.0 190.0 0.0) (0.0 190.0 0.0)))"
                    "(setq s (sec 0.0 10.0 150.0)) (vla-put-state s acSectionStateBoundary) (vla-put-vertices s (pts '(0.0 150.0 0.0 20.0 150.0 0.0 20.0 190.0 0.0 0.0 190.0 0.0))) (list (vla-get-numvertices s) (vla-get-state s) (all s 11) (all s 12))"))
  (let ((source "(setq s (sec -20.0 20.0 0.0)) (list (bad 'vla-hittest (list s (p 5.0 0.0) 'o1 'o2 'o3 'o4)) o1 o2)"))
    (%sections-give :autocad-2022 "(ok :vlax-true 0)" source)))

(test a-slice-is-a-state-of-autocad
  (let ((source "(setq s (sec 0.0 100.0 0.0)) (list (bad 'vlax-put-property (list s 'State2 2)) (bad 'vlax-get-property (list s 'SliceDepth)) (progn (setq c (vla-copy s)) (bad 'vlax-get-property (list c 'State2))) (bad 'vlax-get-property (list c 'SliceDepth)))"))
    (%sections-give :autocad-2022 "(ok 4.0 2 4.0)" source)
    (%sections-give :bricscad-v27 "(err err err err)" source)))

(test the-colour-of-a-section-and-that-of-its-indicator
  ;; the second is after the marker of its class
  (let ((source "(setq s (sec 0.0 100.0 0.0) x (all s 62)) (vla-put-color s 3) (list x (all s 62))"))
    (%sections-give :autocad-2022 "((9) (3 9))" source)
    (%sections-give :bricscad-v27 "(nil (3 9))" source)))

(test the-geometry-of-a-section
  ;; a box of 10 cut in its middle: the outline of the cut, its hatch, and the back of the box, whose edges lie on the outline
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%sections-give dialect "(ok (4 1 -1) \"AcDbLine\" \"AcDbHatch\" 100.0)"
                    "(setq o (vla-addbox ms (p 0.0 0.0) 10.0 10.0 10.0) s (sec -20.0 20.0 0.0) o1 nil o2 nil o3 nil o4 nil o5 nil q (bad 'vla-generatesectiongeometry (list s o 'o1 'o2 'o3 'o4 'o5)) l (vlax-safearray->list o1) h (vlax-safearray->list o2)) (list q (list (length l) (length h) (vlax-safearray-get-u-bound o5 1)) (vla-get-objectname (car l)) (vla-get-objectname (car h)) (vla-get-area (car h)))")
    ;; a line has none
    (%sections-give dialect "err"
                    "(setq s (sec -20.0 20.0 0.0)) (bad 'vla-generatesectiongeometry (list s (vla-addline ms (p 0.0 -9.0) (p 0.0 9.0)) 'o1 'o2 'o3 'o4 'o5))")))

(test the-settings-of-a-section
  (dolist (dialect '(:autocad-2022 :bricscad-v27))
    (%sections-give dialect "(\"AcDbSectionSettings\" \"ANSI31\" 2.0 T)"
                    "(setq s (sec -20.0 20.0 0.0) st (vla-get-settings s) ty (vla-getsectiontypesettings st 4)) (vla-put-intersectionfillhatchpatternname ty \"ANSI31\") (vla-put-intersectionfillhatchscale ty 2.0) (setq ty (vla-getsectiontypesettings st 4) c (vla-copy s)) (list (vla-get-objectname st) (vla-get-intersectionfillhatchpatternname ty) (vla-get-intersectionfillhatchscale ty) (/= (vla-get-handle (vla-get-settings c)) (vla-get-handle st)))")))

(test the-manager-of-the-sections
  (let ((source "(setq s (sec 0.0 8.0 0.0) r (sec 0.0 9.0 5.0) m (vla-get-sectionmanager doc) x (vla-get-count m) n (bad '(lambda (i) (vla-get-name (vla-item m i))) '(1))) (vla-put-livesectionenabled r :vlax-true) (setq y (= (vla-get-handle (vla-getlivesection m)) (vla-get-handle r))) (vla-delete s) (list x n y)"))
    (%sections-give :autocad-2022 "(2 \"Section Plane (2)\" T)" source)
    (%sections-give :bricscad-v27 "(2 err T)" source)))
