;;;; plot-styles-tests.lisp -- the plot style tables (.ctb, .stb) in the PDF files of -PLOT.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun plot-table-file (styles &key named (scale "1.0") (apply "FALSE"))
  "The octets of a plot style table of STYLES, lists (NAME TEXT...), such as (\"Color_1\" \"screen=50\")."
  (let* ((text (format nil "description=\"~%aci_table_available=~A~%scale_factor=~A~%apply_factor=~A~%aci_table{~% 0=\"Color_1~%}~%~
                            plot_style{~%~{~A~}}~%custom_lineweight_table{~% 0=0.0~% 1=0.05~% 2=2.5~%}~%~C"
                       (if named "FALSE" "TRUE") scale apply
                       (loop for (name . lines) in styles for i from 0
                             collect (format nil " ~D{~%  name=\"~A~%~{  ~A~%~} }~%" i name lines))
                       (code-char 0)))
         (packed (clautolisp.autolisp-opendcl::zlib-compress (octets-of-text text))))
    (flet ((number (n) (loop for i below 4 collect (ldb (byte 8 (* 8 i)) n))))
      (coerce (append (coerce (octets-of-text (format nil "PIAFILEVERSION_2.0,CTBVER1,compress~C~Cpmzlibcodec" #\Return #\Newline)) 'list)
                      (number 0) (number (length text)) (number (length packed)) (coerce packed 'list))
              '(simple-array (unsigned-byte 8) (*))))))

(defun octets-of-text (text)
  (map '(simple-array (unsigned-byte 8) (*)) #'char-code text))

(defun plotted-with-styles (octets entities &optional (type "ctb"))
  "The PDF file, as characters, of a plot with the table that OCTETS are. ENTITIES is AutoLISP source that draws."
  (uiop:with-temporary-file (:pathname plot :type "pdf")
    (uiop:with-temporary-file (:pathname table :type type)
      (with-open-file (out table :direction :output :if-exists :supersede :element-type '(unsigned-byte 8))
        (write-sequence octets out))
      (let ((*drawing-p* t))
        (flet ((name (path) (substitute #\/ #\\ (uiop:native-namestring path))))
          (with-opendcl (:none)
            (evaluate
             (format nil "(progn (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0)
  (defun lin (c y / ) (entmake (list '(0 . \"LINE\") (cons 62 c) (list 10 10.0 y 0.0) (list 11 60.0 y 0.0))))
  (defun box (c / ) (entmake (list '(0 . \"SOLID\") (cons 62 c) '(10 10.0 50.0 0.0) '(11 40.0 50.0 0.0) '(12 10.0 80.0 0.0) '(13 40.0 80.0 0.0))))
  ~A
  (command \"_.-PLOT\" \"_Y\" \"Model\" \"DWG To PDF.pc3\" \"ISO full bleed A4 (210.00 x 297.00 MM)\" \"_M\" \"_P\" \"_N\"
           \"_W\" \"0,0\" \"200,280\" \"1:1\" \"0,0\" \"_Y\" ~S \"_Y\" \"_A\" ~S \"_N\" \"_Y\"))"
                     entities (name table) (name plot)))))))
    (with-open-file (in plot :element-type '(unsigned-byte 8))
      (let ((octets (make-array (file-length in) :element-type '(unsigned-byte 8))))
        (read-sequence octets in)
        (map 'string #'code-char octets)))))

(test plot-style-tables-give-colours-and-weights
  ;; as AutoCAD 2022: probes/sunset/plot-styles-1.scr, -3.scr and -4.scr
  (let ((octets (plot-table-file '(("Color_1" "color=-1" "screen=50")
                                   ("Color_2" "color=-1023396940" "color_policy=5")
                                   ("Color_3" "color=-1023396940" "color_policy=1")
                                   ("Color_4" "color=-1" "color_policy=3")
                                   ("Color_5" "color=-1" "lineweight=3")))))
    (flet ((plotted (color) (plotted-with-styles octets (format nil "(lin ~D 20.0)" color))))
      (is (search "1 0.5 0.5 RG" (plotted 1)) "half of the ink")
      ;; the table's own colour, then the entity's, as the policy says
      (is (search "0 0.2 0.706 RG" (plotted 2)))
      (is (search "0 1 0 RG" (plotted 3)))
      (is (search "0.701 0.701 0.701 RG" (plotted 4)) "grey")
      ;; 2.5 mm
      (is (search "7.087 w" (plotted 5)))
      ;; 12 is lighter than on the screen, 7 is black
      (is (search "0.867 0 0 RG" (plotted 12)))
      ;; a true colour is not of the table
      (is (search "1 0 0 RG" (plotted-with-styles octets "(entmake '((0 . \"LINE\") (62 . 1) (420 . 16711680) (10 10.0 20.0 0.0) (11 60.0 20.0 0.0)))"))))))

(test plot-style-tables-give-line-patterns
  ;; as AutoCAD 2022: probes/sunset/plot-styles-2.scr
  (flet ((plotted (&rest arguments) (plotted-with-styles (apply #'plot-table-file arguments) "(lin 1 20.0)")))
    ;; 0.15 and 0.1 inches; doubled by the scale of the table
    (is (search "[10.8 7.2] 0 d" (plotted '(("Color_1" "color=-1" "linetype=1" "adaptive_linetype=FALSE")))))
    (is (search "[21.6 14.4] 0 d" (plotted '(("Color_1" "color=-1" "linetype=1" "adaptive_linetype=FALSE")) :scale "2.0" :apply "TRUE")))
    (is (search "[10.8 7.2] 0 d" (plotted '(("Color_1" "color=-1" "linetype=1" "adaptive_linetype=FALSE")) :scale "2.0")))
    ;; eight whole patterns in 141.732 points, half a dash at each end
    (is (search "[10.63 7.087] 5.315 d" (plotted '(("Color_1" "color=-1" "linetype=1" "adaptive_linetype=TRUE")))))))

(defun count-of (what text)
  (loop for at = (search what text) then (search what text :start2 (1+ at)) while at count t))

(test plot-style-tables-give-fill-patterns
  ;; as AutoCAD 2022: probes/sunset/plot-styles-4.scr
  (flet ((clips (fill)
           ;; the first clip is that of the page
           (let ((file (plotted-with-styles (plot-table-file (list (list "Color_1" "color=-1" (format nil "fill_style=~D" fill))))
                                            "(box 1)")))
             (+ (count-of "W n" file) (count-of "W* n" file)))))
    (is (= 1 (clips 73)) "filled")
    (loop for fill from 65 to 72 do (is (= 2 (clips fill)) "~D" fill))))

(test plot-styles-with-names
  (let ((octets (plot-table-file '(("Normal" "color=-1") ("Pale" "color=-1" "screen=50")) :named t)))
    (is (search "1 0 0 RG" (plotted-with-styles octets "(lin 1 20.0)" "stb")))
    ;; the style of the entity
    (is (search "1 0.5 0.5 RG" (plotted-with-styles octets "(setq d (cdr (assoc -1 (dictsearch (namedobjdict) \"ACAD_PLOTSTYLENAME\"))))
  (setq p (dictadd d \"Pale\" (entmakex '((0 . \"ACDBPLACEHOLDER\")))))
  (entmake (list '(0 . \"LINE\") '(62 . 1) (cons 390 p) '(10 10.0 20.0 0.0) '(11 60.0 20.0 0.0)))" "stb")))
    (is (equal '("Normal" "Pale")
               (mapcar #'car (clautolisp.cador::style-table-by-name
                              (clautolisp.cador::%plot-table-of-text (clautolisp.cador::%plot-table-text octets))))))))

(test a-damaged-plot-style-table-is-as-none
  (let ((octets (plot-table-file '(("Color_1" "color=-1" "screen=50")))))
    (is (search "1 0.5 0.5 RG" (plotted-with-styles octets "(lin 1 20.0)")))
    (dolist (length (list 0 10 40 70 (floor (length octets) 2)))
      (is (search "1 0 0 RG" (plotted-with-styles (subseq octets 0 length) "(lin 1 20.0)")) "~D" length))))
