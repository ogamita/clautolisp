;; probe-real-variables-2.lsp -- the limits of the real variables that refuse some values (probe-real-variables.lsp), by bisection, and
;; the ERRNO of a refusal. Each one gets its value back. (2026-12-27)
(vl-load-com)
(close (open okw-result-file "w"))
(defun dr-out (s / o) (setq o (open okw-result-file "a")) (write-line s o) (close o))
(defun dr-str (x) (vl-prin1-to-string x))
(dr-out (strcat "product " (dr-str (getvar "PRODUCT")) " " (dr-str (getvar "ACADVER"))))
(setvar "CMDECHO" 0)
(setq rv-values (list -1e20 -1000.0 -361.0 -360.0 -180.0 -91.0 -90.0 -10.0 -1.0 -0.01 -1e-6 0.0 1e-6 1e-5 0.01 0.5 1.0 1.01 2.0 10.0 11.0 90.0 91.0 100.0 101.0 180.0 181.0 360.0 361.0 1000.0 100001.0 1e10 1e20))
(defun rv-ok (name x) (not (vl-catch-all-error-p (vl-catch-all-apply 'setvar (list name x)))))
;; LIMIT: bisects between REFUSED and TAKEN
(defun rv-limit (name refused taken / middle)
  (repeat 60 (setq middle (/ (+ refused taken) 2.0)) (if (rv-ok name middle) (setq taken middle) (setq refused middle)))
  (strcat (rtos taken 1 12) (if (rv-ok name (float (fix taken))) "" "")))
(defun rv-try (name / old last last-ok ok line at-zero e)
  (setq old (vl-catch-all-apply 'getvar (list name)))
  (if (= (type old) 'REAL)
    (progn (setq line name last nil)
      (foreach n rv-values
        (setq ok (rv-ok name n))
        (if (and last (/= (if ok 1 0) (if last-ok 1 0)))
          (setq line (strcat line (if ok " from " " to ") (if ok (rv-limit name last n) (rv-limit name n last)))))
        (setq last n last-ok ok))
      (foreach n (list 0.0 1.0 90.0 180.0 10.0) (setq line (strcat line (if (rv-ok name n) " +" " -") (rtos n 2 0))))
      (setvar "ERRNO" 7) (setq line (strcat line " errno -1e20 " (if (rv-ok name -1e20) "taken " "refused ") (itoa (getvar "ERRNO"))))
      (setvar "ERRNO" 7) (setq e (vl-catch-all-apply 'setvar (list name "x")))
      (setq line (strcat line " string " (if (vl-catch-all-error-p e) "refused " "taken ") (itoa (getvar "ERRNO"))))
      (vl-catch-all-apply 'setvar (list name old))
      (dr-out (strcat line (if (equal old (getvar name) 1e-9) "" " NOT BACK"))))))
(foreach rv-name '("CELTSCALE" "CENTERLTSCALE" "CHAMFERA" "CHAMFERB" "CHAMFERC" "CIRCLERAD" "DIMALTF" "DIMALTRND" "DIMASZ" "DIMDLE"
    "DIMDLI" "DIMEXE" "DIMEXO" "DIMJOGANG" "DIMLFAC" "DIMRND" "DIMSCALE" "DIMTFAC" "DIMTSZ" "DIMTXT" "DONUTID" "DONUTOD"
    "EXPVALUE" "EXPWHITEBALANCE" "FACETRES" "FILLETRAD" "GFCLRLUM" "HPSCALE" "HPSPACE" "LATITUDE" "LENSLENGTH"
    "LOFTANG1" "LOFTANG2" "LOFTMAG1" "LOFTMAG2" "LONGITUDE" "LTSCALE" "MLEADERSCALE" "MSOLESCALE" "PLINEWID"
    "PSOLHEIGHT" "PSOLWIDTH" "PSVPSCALE" "SKTOLERANCE" "STEPSIZE" "STEPSPERSEC" "TEXTSIZE" "TRACEWID" "TSPACEFAC"
    "VSADRAFTANGLEHIGH" "AMSYMSCALE" "CIRCULARARROWLEADERROTATION" "CVANGLESAMPLINGINTERVAL" "FILLETWELDINGMAXGAPRATIO"
    "FILLETWELDINGZSIZE" "SKETCHINC" "SMCONVERTMAXIMALBEVELANGLE" "SMCONVERTMINIMALBEVELANGLE"
    "SMCONVERTWRONGFEATURETHICKNESSDEVIATIONVALUE" "SMDEFAULTBENDLINEEXTENTVALUE" "SMDEFAULTBENDRADIUSVALUE"
    "SMDEFAULTBENDRELIEFWIDTHVALUE" "SMDEFAULTCORNERRELIEFDIAMETERVALUE" "SMDEFAULTFLANGESPLITEXTENSIONVALUE"
    "SMDEFAULTFLANGESPLITGAPVALUE" "SMDEFAULTGUSSETDEPTHVALUE" "SMDEFAULTGUSSETFILLETRADIUSVALUE"
    "SMDEFAULTGUSSETWIDTHVALUE" "SMDEFAULTHEMRELATIVEBENDDEDUCTION" "SMDEFAULTJOGANGLEVALUE" "SMDEFAULTJOGHEIGHTVALUE"
    "SMDEFAULTJOGRADIUSVALUE" "SMDEFAULTJUNCTIONGAPVALUE" "SMDEFAULTKFACTOR" "SMDEFAULTRELIEFEXTENSIONVALUE"
    "SMDEFAULTRIBFILLETRADIUSVALUE" "SMDEFAULTRIBPROFILERADIUSVALUE" "SMDEFAULTRIBROUNDRADIUSVALUE"
    "SMDEFAULTSHARPBENDRADIUSLIMITRATIO" "SMDEFAULTTABCHAMFERDISTANCEVALUE" "SMDEFAULTTABCLEARANCEVALUE"
    "SMDEFAULTTABDISTANCEVALUE" "SMDEFAULTTABFILLETRADIUSVALUE" "SMDEFAULTTABHEIGHTVALUE" "SMDEFAULTTABLENGTHVALUE")
  (rv-try rv-name))
;; what is kept of a value
(foreach rv-name '("EXPVALUE" "SNAPANG" "TEXTSIZE")
  (setq rv-old (getvar rv-name))
  (if (= (type rv-old) 'REAL) (progn
    (foreach n '(-7.0 -6.0 -0.3 0.04 0.06 0.24 0.26 0.5 1.24 1.26 6.0 6.2831853 6.4 7.0 -2.0) (if (rv-ok rv-name n) (dr-out (strcat rv-name " " (rtos n 2 8) " reads " (rtos (getvar rv-name) 2 10)))))
    (vl-catch-all-apply 'setvar (list rv-name rv-old)))))
(dr-out "END")
