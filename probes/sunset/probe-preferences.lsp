;;;; probe-preferences.lsp -- the values of the Preferences objects next to the system variables that may hold the same, and what setting the preferences of the drawing does to these. The profile is only read. A string with a colon, a slash or a backslash is not written, only its length. For AutoCAD and BricsCAD. (2026-12-27)
(vl-load-com)
(close (open okw-result-file "w"))
(defun dv-out (dv-s / dv-f) (setq dv-f (open okw-result-file "a")) (write-line dv-s dv-f) (close dv-f))
(defun dv-text (dv-v / dv-k)
  (if (= (type dv-v) 'VARIANT) (setq dv-k (strcat "variant " (itoa (vlax-variant-type dv-v)) " ") dv-v (vl-catch-all-apply '(lambda () (vlax-variant-value (vlax-variant-change-type dv-v vlax-vbDouble)))) dv-v (if (vl-catch-all-error-p dv-v) (vl-catch-all-error-message dv-v) dv-v)) (setq dv-k ""))
  (strcat dv-k
    (cond ((= (type dv-v) 'STR) (if (or (wcmatch dv-v "*[:/\\\\]*") (> (strlen dv-v) 40)) (strcat "a string of " (itoa (strlen dv-v))) (vl-prin1-to-string dv-v)))
          ((= (type dv-v) 'VLA-OBJECT) "an object")
          (T (vl-prin1-to-string dv-v)))))
(defun dv-value (dv-o dv-n / dv-r)
  (setq dv-r (vl-catch-all-apply 'vlax-get-property (list dv-o dv-n)))
  (if (vl-catch-all-error-p dv-r) (strcat "error: " (vl-catch-all-error-message dv-r)) (dv-text dv-r)))
(defun dv-read (dv-title dv-get dv-names / dv-o)
  (setq dv-o (vl-catch-all-apply dv-get))
  (if (= (type dv-o) 'VLA-OBJECT)
    (foreach dv-n dv-names (dv-out (strcat dv-title " " dv-n " " (vl-princ-to-string ((lambda (dv-q) (if (vl-catch-all-error-p dv-q) (strcat "failed: " (vl-catch-all-error-message dv-q)) dv-q)) (vl-catch-all-apply 'dv-value (list dv-o dv-n)))))))
    (dv-out (strcat dv-title " none"))))
(setq dv-doc (vla-get-activedocument (vlax-get-acad-object)) dv-pf (vla-get-preferences (vlax-get-acad-object)))
(dv-read "Display" '(lambda () (vla-get-display dv-pf))
  '("AUTOTRACKINGVECCOLOR" "CURSORSIZE" "DISPLAYLAYOUTTABS" "DISPLAYSCREENMENU" "DISPLAYSCROLLBARS" "DOCKEDVISIBLELINES"
    "GRAPHICSWINLAYOUTBACKGRNDCOLOR" "GRAPHICSWINMODELBACKGRNDCOLOR" "HISTORYLINES" "IMAGEFRAMEHIGHLIGHT" "LAYOUTCREATEVIEWPORT"
    "LAYOUTCROSSHAIRCOLOR" "LAYOUTDISPLAYMARGINS" "LAYOUTDISPLAYPAPER" "LAYOUTDISPLAYPAPERSHADOW" "LAYOUTSHOWPLOTSETUP"
    "MAXAUTOCADWINDOW" "MODELCROSSHAIRCOLOR" "SHOWRASTERIMAGE" "TEXTFONT" "TEXTFONTSIZE" "TEXTFONTSTYLE" "TEXTWINBACKGRNDCOLOR"
    "TEXTWINTEXTCOLOR" "TRUECOLORIMAGES" "XREFFADEINTENSITY"))
(dv-read "Drafting" '(lambda () (vla-get-drafting dv-pf))
  '("ALIGNMENTPOINTACQUISITION" "AUTOSNAPAPERTURE" "AUTOSNAPAPERTURESIZE" "AUTOSNAPMAGNET" "AUTOSNAPMARKER" "AUTOSNAPMARKERCOLOR"
    "AUTOSNAPMARKERSIZE" "AUTOSNAPTOOLTIP" "AUTOTRACKTOOLTIP" "FULLSCREENTRACKINGVECTOR" "POLARTRACKINGVECTOR"))
(dv-read "Files" '(lambda () (vla-get-files dv-pf))
  '("ACTIVEINVPROJECT" "ALTFONTFILE" "ALTTABLETMENUFILE" "AUTOSAVEPATH" "COLORBOOKPATH" "CONFIGFILE" "CUSTOMDICTIONARY"
    "CUSTOMICONPATH" "DEFAULTINTERNETURL" "DRIVERSPATH" "ENTERPRISEMENUFILE" "FONTFILEMAP" "HELPFILEPATH" "LOGFILEPATH"
    "MAINDICTIONARY" "MENUFILE" "PAGESETUPOVERRIDESTEMPLATEFILE" "PLOTLOGFILEPATH" "POSTSCRIPTPROLOGFILE" "PRINTERCONFIGPATH"
    "PRINTERDESCPATH" "PRINTERSTYLESHEETPATH" "PRINTFILE" "PRINTSPOOLERPATH" "PRINTSPOOLEXECUTABLE" "QNEWTEMPLATEFILE"
    "SUPPORTPATH" "TEMPFILEPATH" "TEMPLATEDWGPATH" "TEMPXREFPATH" "TEXTEDITOR" "TEXTUREMAPPATH" "TOOLPALETTEPATH" "WORKSPACEPATH"))
(dv-read "OpenSave" '(lambda () (vla-get-opensave dv-pf))
  '("AUTOAUDIT" "AUTOSAVEINTERVAL" "CREATEBACKUP" "DEMANDLOADARXAPP" "FULLCRCVALIDATION" "INCREMENTALSAVEPERCENT" "LOGFILEON"
    "MRUNUMBER" "PROXYIMAGE" "SAVEASTYPE" "SAVEPREVIEWTHUMBNAIL" "SHOWPROXYDIALOGBOX" "TEMPFILEEXTENSION" "XREFDEMANDLOAD"))
(dv-read "Output" '(lambda () (vla-get-output dv-pf))
  '("AUTOMATICPLOTLOG" "CONTINUOUSPLOTLOG" "DEFAULTOUTPUTDEVICE" "DEFAULTPLOTSTYLEFORLAYER" "DEFAULTPLOTSTYLEFOROBJECTS"
    "DEFAULTPLOTSTYLETABLE" "DEFAULTPLOTTOFILEPATH" "OLEQUALITY" "PLOTLEGACY" "PLOTPOLICY" "PRINTERPAPERSIZEALERT"
    "PRINTERSPOOLALERT" "USELASTPLOTSETTINGS"))
(dv-read "Profiles" '(lambda () (vla-get-profiles dv-pf))
  '("ACTIVEPROFILE"))
(dv-read "Selection" '(lambda () (vla-get-selection dv-pf))
  '("DISPLAYGRIPS" "DISPLAYGRIPSWITHINBLOCKS" "GRIPCOLORSELECTED" "GRIPCOLORUNSELECTED" "GRIPSIZE" "PICKADD" "PICKAUTO" "PICKBOXSIZE"
    "PICKDRAG" "PICKFIRST" "PICKGROUP"))
(dv-read "System" '(lambda () (vla-get-system dv-pf))
  '("BEEPONERROR" "DISPLAYOLESCALE" "ENABLESTARTUPDIALOG" "LOADACADLSPINALLDOCUMENTS" "SHOWWARNINGMESSAGES" "SINGLEDOCUMENTMODE"
    "STORESQLINDEX" "TABLESREADONLY"))
(dv-read "User" '(lambda () (vla-get-user dv-pf))
  '("ADCINSERTUNITSDEFAULTSOURCE" "ADCINSERTUNITSDEFAULTTARGET" "HYPERLINKDISPLAYCURSOR" "KEYBOARDACCELERATOR" "KEYBOARDPRIORITY"
    "SCMCOMMANDMODE" "SCMDEFAULTMODE" "SCMEDITMODE" "SCMTIMEMODE" "SCMTIMEVALUE" "SHORTCUTMENUDISPLAY"))
(setq dv-db '("ALLOWLONGSYMBOLNAMES" "CONTOURLINESPERSURFACE" "DISPLAYSILHOUETTE" "LINEWEIGHT" "LINEWEIGHTDISPLAY" "MAXACTIVEVIEWPORTS"
  "OBJECTSORTBYPLOTTING" "OBJECTSORTBYPSOUTPUT" "OBJECTSORTBYREDRAWS" "OBJECTSORTBYREGENS" "OBJECTSORTBYSELECTION"
  "OBJECTSORTBYSNAP" "OLELAUNCH" "RENDERSMOOTHNESS" "SEGMENTPERPOLYLINE" "SOLIDFILL" "TEXTFRAMEDISPLAY" "XREFEDIT"
  "XREFLAYERVISIBILITY"))
(defun dv-sysvars ( / dv-l)
  (foreach dv-v '("EXTNAMES" "ISOLINES" "DISPSILH" "CELWEIGHT" "LWDISPLAY" "MAXACTVP" "SORTENTS" "OLESTARTUP" "FACETRES" "SPLINESEGS" "FILLMODE" "QTEXTMODE" "XEDIT" "VISRETAIN" "LWDEFAULT")
    (setq dv-l (cons (cons dv-v (getvar dv-v)) dv-l)))
  (reverse dv-l))
(setq dv-dp (vl-catch-all-apply 'vla-get-preferences (list dv-doc)))
(if (= (type dv-dp) 'VLA-OBJECT)
  (progn
    (foreach dv-p (dv-sysvars) (dv-out (strcat "drawing " (car dv-p) " " (vl-prin1-to-string (cdr dv-p)))))
    (foreach dv-n dv-db
      (setq dv-old (vl-catch-all-apply 'vlax-get-property (list dv-dp dv-n)))
      (if (vl-catch-all-error-p dv-old) (dv-out (strcat "Database " dv-n " error: " (vl-catch-all-error-message dv-old)))
        (progn
          (setq dv-was (dv-sysvars)
                dv-new (cond ((= dv-old :vlax-true) :vlax-false) ((= dv-old :vlax-false) :vlax-true) ((= dv-n "LINEWEIGHT") 50) ((= (type dv-old) 'REAL) 2.0) ((= dv-old 2) 3) (T 2))
                dv-r (vl-catch-all-apply 'vlax-put-property (list dv-dp dv-n dv-new))
                dv-s (strcat "Database " dv-n " " (dv-text dv-old) ", set to " (dv-text dv-new) (if (vl-catch-all-error-p dv-r) (strcat " error: " (vl-catch-all-error-message dv-r)) "") " gives " (dv-value dv-dp dv-n)))
          (mapcar '(lambda (dv-a dv-b) (if (/= (cdr dv-a) (cdr dv-b)) (setq dv-s (strcat dv-s " " (car dv-a) " " (vl-prin1-to-string (cdr dv-a)) " -> " (vl-prin1-to-string (cdr dv-b)))))) dv-was (dv-sysvars))
          (dv-out dv-s)
          (vl-catch-all-apply 'vlax-put-property (list dv-dp dv-n dv-old))))))
  (dv-out "Database none"))
(foreach dv-v '("CURSORSIZE" "SCREENMENU" "WINDOWSTATE" "TRACKPATH" "APBOX" "APERTURE" "AUTOSNAP" "SAVETIME" "ISAVEBAK" "ISAVEPERCENT" "DEMANDLOAD" "FULLCRC" "LOGFILEMODE" "PROXYSHOW" "PROXYNOTICE" "RASTERPREVIEW" "THUMBSAVE" "XLOADCTL" "XFADECTL"
                "OLEQUALITY" "PSTYLEPOLICY" "PLOTLEGACY" "PAPERUPDATE" "GRIPS" "GRIPBLOCK" "GRIPCOLOR" "GRIPHOT" "GRIPSIZE" "PICKADD" "PICKAUTO" "PICKBOX" "PICKDRAG" "PICKFIRST" "PICKSTYLE" "STARTUP" "ACADLSPASDOC" "SDI" "STARTUPTODAY"
                "INSUNITSDEFSOURCE" "INSUNITSDEFTARGET" "SHORTCUTMENU" "SHORTCUTMENUDURATION" "LAYOUTTAB" "IMAGEHLT" "LAYOUTCREATEVIEWPORT" "SAVEFILEPATH" "TEXTED" "MTEXTED" "FONTALT" "FONTMAP" "DCTMAIN" "DCTCUST" "INETLOCATION" "TEMPPREFIX" "XLOADPATH" "CPROFILE"
                "HPQUICKPREVIEW" "IMAGEFRAME" "DISPLAYSCREENMENU" "TRACKINGVECTOR" "PLOTROTMODE" "OLEHIDE" "BEEPONERROR" "DBLCLKEDIT" "HYPERLINKOPTIONS" "SAVEFIDELITY" "LAYOUTREGENCTL" "WSCURRENT" "PEDITACCEPT" "PUBLISHALLSHEETS" "MAXSORT" "MENUNAME" "PLOTTRANSPARENCYOVERRIDE" "RTDISPLAY" "BKGCOLOR" "BKGCOLORPS" "SCROLLBARS" "CROSSHAIRCOLOR" "TXTFONT")
  (dv-out (strcat "sysvar " dv-v " " (dv-text (getvar dv-v)))))
(dv-out "end")
