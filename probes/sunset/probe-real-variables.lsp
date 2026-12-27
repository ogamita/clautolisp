;; probe-real-variables.lsp -- the values that SETVAR takes for the real variables that are saved in the drawing or for the session.
;; Each one gets its value back; none is saved elsewhere. (2026-12-27)
(vl-load-com)
(close (open okw-result-file "w"))
(defun dr-out (s / o) (setq o (open okw-result-file "a")) (write-line s o) (close o))
(defun dr-str (x) (vl-prin1-to-string x))
(dr-out (strcat "product " (dr-str (getvar "PRODUCT")) " " (dr-str (getvar "ACADVER"))))
(setvar "CMDECHO" 0)
(setq rv-values (list -1e20 -1000.0 -361.0 -360.0 -180.0 -91.0 -90.0 -10.0 -1.0 -0.01 -1e-10 0.0 1e-10 1e-5 0.01 0.5 1.0 1.01 2.0 10.0 11.0 90.0 91.0 100.0 101.0 180.0 181.0 360.0 361.0 1000.0 100001.0 1e10 1e20))
(defun rv-try (name / old r taken other refused)
  (setq old (vl-catch-all-apply 'getvar (list name)))
  (if (/= (type old) 'REAL) (dr-out (strcat name " " (dr-str (if (vl-catch-all-error-p old) "error" old)) " no real"))
    (progn
      (foreach n rv-values
        (setq r (vl-catch-all-apply 'setvar (list name n)))
        (if (vl-catch-all-error-p r) (setq refused (cons n refused))
          (progn (setq taken (cons n taken)) (if (not (equal n (getvar name) (* 1e-9 (abs n)))) (setq other (cons (list n (getvar name)) other))))))
      (setq r (vl-catch-all-apply 'setvar (list name old)))
      (dr-out (strcat name " " (rtos old 2 6) (if refused (strcat " refuses " (dr-str (reverse refused))) " takes all") (if other (strcat " reads " (dr-str (reverse other))) "")
        (if (equal old (getvar name) 1e-9) "" " NOT BACK"))))))
(foreach rv-name '("AMSYMSCALE" "ANGBASE" "BACKZ" "BOLTINGASMDEFAULTLENGTHINCREMENT" "CAMERAHEIGHT" "CANNOSCALEVALUE" "CELTSCALE"
    "CENTEREXE" "CENTERLTSCALE" "CHAMFERA" "CHAMFERB" "CHAMFERC" "CHAMFERD" "CIRCLERAD" "CIRCULARARROWHEADLENGTH"
    "CIRCULARARROWHEADWIDTH" "CIRCULARARROWLEADERRADIUS" "CIRCULARARROWLEADERROTATION" "CIRCULARARROWTHICKNESS"
    "CMLSCALE" "CVANGLESAMPLINGINTERVAL" "CVARCTESSELLATIONGRADING" "CVARCTESSELLATIONSURFACE"
    "CVARCTESSELLATIONTEMPLATEELEMENT" "CVLENGTHSAMPLINGINTERVAL" "DEFAULTSPACEHEIGHT" "DIMALTF" "DIMALTRND" "DIMASZ"
    "DIMCEN" "DIMDLE" "DIMDLI" "DIMEXE" "DIMEXO" "DIMFXL" "DIMGAP" "DIMJOGANG" "DIMLFAC" "DIMRND" "DIMSCALE" "DIMTFAC"
    "DIMTM" "DIMTP" "DIMTSZ" "DIMTVP" "DIMTXT" "DONUTID" "DONUTOD" "ELEVATION" "EXPVALUE" "EXPWHITEBALANCE" "FACETRES"
    "FILLETRAD" "FILLETWELDINGMAXGAPRATIO" "FILLETWELDINGZSIZE" "FITTINGRADIUSVALUE" "FRONTZ" "GFANG" "GFCLRLUM" "HPANG"
    "HPSCALE" "HPSPACE" "INTERIORELEVATIONMINLENGTH" "INTERIORELEVATIONOFFSET" "LASTANGLE" "LATITUDE" "LENSLENGTH"
    "LINEARARROWHEADLENGTH" "LINEARARROWHEADWIDTH" "LINEARARROWTHICKNESS" "LOFTANG1" "LOFTANG2" "LOFTMAG1" "LOFTMAG2"
    "LONGITUDE" "LTSCALE" "MLEADERSCALE" "MSOLESCALE" "NORTHDIRECTION" "OFFSETDIST" "PDSIZE" "PLINEWID" "PSOLHEIGHT"
    "PSOLWIDTH" "PSVPSCALE" "REDUCELENGTHVALUE" "SECTIONOFFSETINC" "SECTIONRESULTINTERVAL" "SECTIONTHICKNESSINC"
    "SKETCHINC" "SKTOLERANCE" "SMCONVERTMAXIMALBEVELANGLE" "SMCONVERTMINIMALBEVELANGLE"
    "SMCONVERTWRONGFEATURETHICKNESSDEVIATIONVALUE" "SMDEFAULTBENDLINEEXTENTVALUE" "SMDEFAULTBENDRADIUSVALUE"
    "SMDEFAULTBENDRELIEFWIDTHVALUE" "SMDEFAULTCORNERRELIEFDIAMETERVALUE" "SMDEFAULTFLANGESPLITEXTENSIONVALUE"
    "SMDEFAULTFLANGESPLITGAPVALUE" "SMDEFAULTGUSSETDEPTHVALUE" "SMDEFAULTGUSSETFILLETRADIUSVALUE"
    "SMDEFAULTGUSSETWIDTHVALUE" "SMDEFAULTHEMRELATIVEBENDDEDUCTION" "SMDEFAULTJOGANGLEVALUE" "SMDEFAULTJOGHEIGHTVALUE"
    "SMDEFAULTJOGRADIUSVALUE" "SMDEFAULTJUNCTIONGAPVALUE" "SMDEFAULTKFACTOR" "SMDEFAULTRELIEFEXTENSIONVALUE"
    "SMDEFAULTRIBFILLETRADIUSVALUE" "SMDEFAULTRIBPROFILERADIUSVALUE" "SMDEFAULTRIBROUNDRADIUSVALUE"
    "SMDEFAULTSHARPBENDRADIUSLIMITRATIO" "SMDEFAULTTABCHAMFERDISTANCEVALUE" "SMDEFAULTTABCLEARANCEVALUE"
    "SMDEFAULTTABDISTANCEVALUE" "SMDEFAULTTABFILLETRADIUSVALUE" "SMDEFAULTTABHEIGHTVALUE" "SMDEFAULTTABLENGTHVALUE"
    "SMDEFAULTTHICKNESS" "SMEXPORTOSMAPPROXIMATIONACCURACY" "SMEXPORTOSMMINIMALEDGELENGTH" "SMHEMCREATECLOSEDHEMGAP"
    "SNAPANG" "STEPSIZE" "STEPSPERSEC" "TANGENTLENGTHVALUE" "TEETANGENTLENGTHVALUE" "TEXTANGLE" "TEXTSIZE" "THICKNESS"
    "TRACEWID" "TSPACEFAC" "USERR1" "USERR2" "USERR3" "USERR4" "USERR5" "VIEWSIZE" "VIEWTWIST" "VSACURVATUREHIGH"
    "VSACURVATURELOW" "VSADRAFTANGLEHIGH")
  (rv-try rv-name))
;; the prompts of the variables as commands
(foreach rv-name '("LTSCALE" "CELTSCALE" "THICKNESS" "PDSIZE" "FILLETRAD")
  (setq rv-old (getvar rv-name))
  (foreach rv-value '(0.0 -1.0)
    (vl-catch-all-apply 'setvar (list rv-name 0.25))
    (vl-catch-all-apply (function (lambda () (command (strcat "_." rv-name) rv-value))))
    (dr-out (strcat "command " rv-name " " (dr-str rv-value) " CMDACTIVE " (itoa (logand 3 (getvar "CMDACTIVE"))) " value " (dr-str (getvar rv-name))))
    (repeat 5 (if (/= 0 (logand 3 (getvar "CMDACTIVE"))) (command))))
  (vl-catch-all-apply 'setvar (list rv-name rv-old)))
(dr-out "END")
