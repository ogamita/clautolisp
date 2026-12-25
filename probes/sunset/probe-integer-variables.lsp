;;;; probe-integer-variables.lsp -- the values that SETVAR takes for the integer variables that are saved in the drawing
;;;; and whose range is not documented. Each one gets its value back; none is saved elsewhere.
(vl-load-com)
(close (open okw-result-file "w"))
(defun dr-out (s / o) (setq o (open okw-result-file "a")) (write-line s o) (close o))
(defun dr-str (x) (vl-prin1-to-string x))
(dr-out (strcat "product " (dr-str (getvar "PRODUCT")) " " (dr-str (getvar "ACADVER"))))
(setvar "CMDECHO" 0)
(defun iv-try (name / old r taken other)
  (setq old (getvar name))
  (if (/= (type old) 'INT) (dr-out (strcat name " " (dr-str old) " no integer"))
    (progn
      (foreach n '(-32768 -101 -100 -91 -90 -10 -9 -8 -7 -6 -5 -4 -3 -2 -1 0 1 2 3 4 5 6 7 8 9 10 11 12 15 16 17 20 21 24 25 30 31 32 33 50 51 63 64 65 90 91 100 101 127 128 200 201 255 256 257 500 501 511 512 1000 1001 1023 1024 5000 5001 10000 10001 32766 32767)
        (setq r (vl-catch-all-apply 'setvar (list name n)))
        (if (not (vl-catch-all-error-p r))
          (progn (setq taken (cons n taken)) (if (not (equal n (getvar name))) (setq other (cons (list n (getvar name)) other))))))
      (setq r (vl-catch-all-apply 'setvar (list name old)))
      (dr-out (strcat name " " (itoa old) " takes " (dr-str (reverse taken)) (if other (strcat " reads " (dr-str (reverse other))) "") (if (equal old (getvar name)) "" " NOT BACK"))))))
(foreach iv-name '("3DDWFPREC" "ANGDIR" "ANNOALLVISIBLE" "ANNOMONITOR" "ANNOTATIVEDWG" "ATTMODE" "AUNITS" "AUPREC" "CAMERADISPLAY"
    "CETRANSPARENCY" "DEFAULTLIGHTING" "DEFAULTLIGHTINGTYPE" "DIMALT" "DIMALTTZ" "DIMASO" "DIMFIT" "DIMFXLON"
    "DIMLIM" "DIMSAH" "DIMSD1" "DIMSD2" "DIMSE1" "DIMSE2" "DIMSHO" "DIMSOXD" "DIMTIH" "DIMTIX" "DIMTOFL"
    "DIMTOH" "DIMTOL" "DIMTXTDIRECTION" "DIMUPT" "DISPSILH" "EXTNAMES" "FILLMODE" "GRIDMODE" "INTERSECTIONDISPLAY"
    "LIGHTGLYPHDISPLAY" "LIGHTSINBLOCKS" "LIMCHECK" "LWDISPLAY" "MAXACTVP" "MIRRHATCH" "MIRRTEXT" "ORTHOMODE"
    "PELLIPSE" "PLINEGEN" "PROXYGRAPHICS" "QTEXTMODE" "REALWORLDSCALE" "REGENMODE" "SHOWHIST" "SKPOLY" "SNAPMODE"
    "SOLIDHIST" "SPLFRAME" "SUNSTATUS" "SURFTAB1" "SURFTAB2" "SURFU" "SURFV" "TREEDEPTH" "UCSFOLLOW" "UNITMODE"
    "UPDATETHUMBNAIL" "VIEWUPDATEAUTO" "VSACURVATURETYPE" "VSAZEBRADIRECTION" "VSAZEBRASIZE" "VSAZEBRATYPE"
    "VSBACKGROUNDS" "VSEDGEJITTER" "VSEDGELEX" "VSEDGES" "VSEDGESMOOTH" "VSFACECOLORMODE" "VSFACEHIGHLIGHT"
    "VSFACEOPACITY" "VSFACESTYLE" "VSHALOGAP" "VSINTERSECTIONCOLOR" "VSINTERSECTIONEDGES" "VSINTERSECTIONLTYPE"
    "VSISOONTOP" "VSLIGHTINGQUALITY" "VSMATERIALMODE" "VSOCCLUDEDEDGES" "VSOCCLUDEDLTYPE" "VSSHADOWS" "VSSILHEDGES"
    "VSSILHWIDTH")
  (iv-try iv-name))
(dr-out "end")
