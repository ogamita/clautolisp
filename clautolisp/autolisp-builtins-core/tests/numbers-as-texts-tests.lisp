(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; The texts of RTOS and ANGTOS, those that ANGTOF and DISTOF read, and the units of CVUNIT. Measured on AutoCAD 2022
;;;; and BricsCAD V25, 2026-12-29: probe-numbers-as-texts.lsp, probe-numbers-as-texts-2.lsp, probe-cvunit.lsp

(defun %number-texts (setup cases)
  "Each of CASES is (EXPRESSION AUTOCAD BRICSCAD), evaluated after SETUP with the variables of the units at 0."
  (loop for (expression autocad bricscad) in cases
        do (loop for (dialect value) in `((:autocad-2022 ,autocad) (:bricscad-v25 ,(or bricscad autocad)))
                 for got = (%dialect-print dialect
                                           (format nil "(progn (vl-load-com) (foreach v '(\"DIMZIN\" \"UNITMODE\" \"ANGDIR\") (setvar v 0)) ~
                                                        (setvar \"ANGBASE\" 0.0) ~A ~A)" setup expression))
                 do (is (string-equal value got) "~A ~A GIVES ~A" dialect expression got))))

(test halves-in-the-texts-of-lengths
  (%number-texts
   "(defun tie (n p) (list (rtos n 1 p) (rtos (- n) 1 p) (rtos n 2 p) (rtos (- n) 2 p) (rtos n 3 p) (rtos (- n) 3 p) (rtos n 4 p) (rtos (- n) 4 p) (rtos n 5 p) (rtos (- n) 5 p)))"
   '(("(tie 1.005 2)"
      "(\"1.01E+00\" \"-1.01E+00\" \"1.01\" \"-1.01\" \"1.01\\\"\" \"-1.01\\\"\" \"1\\\"\" \"-1\\\"\" \"1\" \"-1\")"
      "(\"1.00E+00\" \"-1.00E+00\" \"1.01\" \"-1.01\" \"1.00\\\"\" \"-1.00\\\"\" \"1\\\"\" \"-1\\\"\" \"1\" \"-1\")")
     ("(tie 2.675 2)"
      "(\"2.68E+00\" \"-2.68E+00\" \"2.68\" \"-2.68\" \"2.68\\\"\" \"-2.68\\\"\" \"2 3/4\\\"\" \"-2 3/4\\\"\" \"2 3/4\" \"-2 3/4\")"
      "(\"2.67E+00\" \"-2.67E+00\" \"2.68\" \"-2.68\" \"2.68\\\"\" \"-2.68\\\"\" \"2 3/4\\\"\" \"-2 3/4\\\"\" \"2 3/4\" \"-2 3/4\")")
     ("(tie 4.35 1)"
      "(\"4.4E+00\" \"-4.4E+00\" \"4.4\" \"-4.4\" \"4.4\\\"\" \"-4.4\\\"\" \"4 1/2\\\"\" \"-4 1/2\\\"\" \"4 1/2\" \"-4 1/2\")"
      "(\"4.3E+00\" \"-4.3E+00\" \"4.4\" \"-4.4\" \"4.4\\\"\" \"-4.4\\\"\" \"4 1/2\\\"\" \"-4 1/2\\\"\" \"4 1/2\" \"-4 1/2\")")
     ("(tie 0.285 2)"
      "(\"2.85E-01\" \"-2.85E-01\" \"0.29\" \"-0.29\" \"0.29\\\"\" \"-0.29\\\"\" \"1/4\\\"\" \"-1/4\\\"\" \"1/4\" \"-1/4\")"
      "(\"2.85E-01\" \"-2.85E-01\" \"0.29\" \"-0.29\" \"0.28\\\"\" \"-0.28\\\"\" \"1/4\\\"\" \"-1/4\\\"\" \"1/4\" \"-1/4\")")
     ("(tie 123456789.125 2)"
      "(\"1.23E+08\" \"-1.23E+08\" \"123456789.13\" \"-123456789.13\" \"10288065'-9.13\\\"\" \"-10288065'-9.13\\\"\" \"10288065'-9 1/4\\\"\" \"-10288065'-9 1/4\\\"\" \"123456789 1/4\" \"-123456789 1/4\")"
      "(\"1.23E+08\" \"-1.23E+08\" \"123456789.12\" \"-123456789.12\" \"10288065'-9.13\\\"\" \"-10288065'-9.13\\\"\" \"10288065'-9 1/4\\\"\" \"-10288065'-9 1/4\\\"\" \"123456789 1/4\" \"-123456789 1/4\")")
     ("(tie 123456789.005 2)"
      "(\"1.23E+08\" \"-1.23E+08\" \"123456789.01\" \"-123456789.01\" \"10288065'-9.00\\\"\" \"-10288065'-9.00\\\"\" \"10288065'-9\\\"\" \"-10288065'-9\\\"\" \"123456789\" \"-123456789\")"
      "(\"1.23E+08\" \"-1.23E+08\" \"123456789.00\" \"-123456789.00\" \"10288065'-9.01\\\"\" \"-10288065'-9.01\\\"\" \"10288065'-9\\\"\" \"-10288065'-9\\\"\" \"123456789\" \"-123456789\")")
     ("(tie 1234.565 2)"
      "(\"1.23E+03\" \"-1.23E+03\" \"1234.57\" \"-1234.57\" \"102'-10.57\\\"\" \"-102'-10.57\\\"\" \"102'-10 1/2\\\"\" \"-102'-10 1/2\\\"\" \"1234 1/2\" \"-1234 1/2\")"))))

(test lengths-too-large-for-feet
  (%number-texts
   "(defun large (n p) (list (rtos n 1 p) (rtos n 2 p) (rtos n 3 p) (rtos n 4 p) (rtos n 5 p)))"
   '(("(large 1.0e12 0)"
      "(\"1E+12\" \"1000000000000\" \"1E+12\" \"1E+12\" \"1E+12\")")
     ("(large 1.0e12 2)"
      "(\"1.00E+12\" \"1000000000000.00\" \"1.00E+12\" \"1.00E+12\" \"1.00E+12\")")
     ("(large 2147483647.0 0)"
      "(\"2E+09\" \"2147483647\" \"178956970'-7\\\"\" \"178956970'-7\\\"\" \"2147483647\")")
     ("(large 2147483647.0 2)"
      "(\"2.15E+09\" \"2147483647.00\" \"178956970'-7.00\\\"\" \"178956970'-7\\\"\" \"2147483647\")"))))

(test bearings-and-their-quadrants
  (%number-texts
   "(defun bearing (d / l) (foreach u (quote (0 1)) (setvar \"UNITMODE\" u) (foreach p (quote (0 1 3 5)) (setq l (cons (angtos (* pi (/ d 180.0)) 4 p) l)))) (reverse l))"
   '(("(bearing 0)"
      "(\"N 90d E\" \"E\" \"E\" \"E\" \"N90dE\" \"E\" \"E\" \"E\")"
      "(\"N 90d E\" \"E\" \"E\" \"E\" \"N 90d E\" \"E\" \"E\" \"E\")")
     ("(bearing 45)"
      "(\"N 45d E\" \"N 45d0' E\" \"N 45d0'0\\\" E\" \"N 45d0'0.0\\\" E\" \"N45dE\" \"N45d0'E\" \"N45d0'0\\\"E\" \"N45d0'0.0\\\"E\")")
     ("(bearing 89.9)"
      "(\"N 0d E\" \"N 0d6' E\" \"N 0d6'0\\\" E\" \"N 0d6'0.0\\\" E\" \"N0dE\" \"N0d6'E\" \"N0d6'0\\\"E\" \"N0d6'0.0\\\"E\")"
      "(\"N 0d E\" \"N 0d6' E\" \"N 0d6'0\\\" E\" \"N 0d6'0.0\\\" E\" \"N 0d E\" \"N0d6'E\" \"N0d6'0\\\"E\" \"N0d6'0.0\\\"E\")")
     ("(bearing 270)"
      "(\"S 0d E\" \"S\" \"S\" \"S\" \"S0dE\" \"S\" \"S\" \"S\")"
      "(\"S 0d E\" \"S\" \"S\" \"S\" \"S 0d E\" \"S\" \"S\" \"S\")")
     ("(bearing 270.1)"
      "(\"S 0d E\" \"S 0d6' E\" \"S 0d6'0\\\" E\" \"S 0d6'0.0\\\" E\" \"S0dE\" \"S0d6'E\" \"S0d6'0\\\"E\" \"S0d6'0.0\\\"E\")"
      "(\"S 0d E\" \"S 0d6' E\" \"S 0d6'0\\\" E\" \"S 0d6'0.0\\\" E\" \"S 0d E\" \"S0d6'E\" \"S0d6'0\\\"E\" \"S0d6'0.0\\\"E\")")
     ("(bearing 315)"
      "(\"S 45d E\" \"S 45d0' E\" \"S 45d0'0\\\" E\" \"S 45d0'0.0\\\" E\" \"S45dE\" \"S45d0'E\" \"S45d0'0\\\"E\" \"S45d0'0.0\\\"E\")")
     ("(bearing 359.9)"
      "(\"S 90d E\" \"S 89d54' E\" \"S 89d54'0\\\" E\" \"S 89d54'0.0\\\" E\" \"S90dE\" \"S89d54'E\" \"S89d54'0\\\"E\" \"S89d54'0.0\\\"E\")"
      "(\"N 90d E\" \"S 89d54' E\" \"S 89d54'0\\\" E\" \"S 89d54'0.0\\\" E\" \"N 90d E\" \"S89d54'E\" \"S89d54'0\\\"E\" \"S89d54'0.0\\\"E\")")
     ("(bearing 360)"
      "(\"N 90d E\" \"E\" \"E\" \"E\" \"N90dE\" \"E\" \"E\" \"E\")"
      "(\"N 90d E\" \"E\" \"E\" \"E\" \"N 90d E\" \"E\" \"E\" \"E\")")
     ("(bearing 44.5)"
      "(\"N 46d E\" \"N 45d30' E\" \"N 45d30'0\\\" E\" \"N 45d30'0.0\\\" E\" \"N46dE\" \"N45d30'E\" \"N45d30'0\\\"E\" \"N45d30'0.0\\\"E\")"
      "(\"N 45d E\" \"N 45d30' E\" \"N 45d30'0\\\" E\" \"N 45d30'0.0\\\" E\" \"N45dE\" \"N45d30'E\" \"N45d30'0\\\"E\" \"N45d30'0.0\\\"E\")")
     ("(bearing 314.5)"
      "(\"S 44d E\" \"S 44d30' E\" \"S 44d30'0\\\" E\" \"S 44d30'0.0\\\" E\" \"S44dE\" \"S44d30'E\" \"S44d30'0\\\"E\" \"S44d30'0.0\\\"E\")"))))

(test texts-of-angles
  (%number-texts
   "(defun angles (b d s / x) (setvar \"ANGBASE\" b) (setvar \"ANGDIR\" d) (mapcar (quote (lambda (m) (if (setq x (angtof s m)) (fix (* 1e6 x))))) (quote (0 1 2 3 4))))"
   '(("(angles 0.0 0 \"<<45d30'\")"
      "(794124 794124 794124 794124 794124)"
      "(nil nil nil nil nil)")
     ("(angles 0.0 0 \"<<50g\")"
      "(872664 872664 872664 872664 872664)"
      "(nil nil nil nil nil)")
     ("(angles 0.0 0 \"<<<50\")"
      "(872664 872664 785398 6017702 872664)"
      "(nil nil nil nil nil)")
     ("(angles 0.0 0 \"<<N45dE\")"
      "(nil nil nil nil nil)")
     ("(angles 0.0 0 \"<N45dE\")"
      "(785398 785398 785398 785398 785398)"
      "(nil nil nil nil nil)")
     ("(angles 0.0 0 \"+45d\")"
      "(785398 785398 785398 785398 785398)")
     ("(angles 0.0 0 \"45d30\")"
      "(nil nil nil nil nil)")
     ("(angles 0.0 0 \"45d-30'\")"
      "(776671 776671 776671 776671 776671)"
      "(nil nil nil nil nil)")
     ("(angles 0.0 0 \"-45d-30'\")"
      "(5506513 5506513 5506513 5506513 5506513)"
      "(nil nil nil nil nil)")
     ("(angles 0.0 0 \"N45E\")"
      "(785398 785398 863937 nil 785398)"
      "(785398 785398 785398 785398 785398)")
     ("(angles 0.0 0 \"N0.5E\")"
      "(1562069 1562069 1562942 1070796 1562069)"
      "(1562069 1562069 1562069 1562069 1562069)")
     ("(angles 0.0 0 \"--45\")"
      "(785398 785398 706858 1017702 785398)")
     ("(angles 0.0 0 \"N45 dE\")"
      "(nil nil nil nil nil)")
     ("(angles 1.0 0 \"45\")"
      "(1785398 1785398 1706858 2017702 1785398)")
     ("(angles 1.0 0 \"<45\")"
      "(1785398 1785398 1706858 2017702 1785398)"
      "(nil nil nil nil nil)")
     ("(angles 1.0 0 \"<<45\")"
      "(785398 785398 785398 785398 785398)"
      "(nil nil nil nil nil)")
     ("(angles 1.0 0 \"<<<45\")"
      "(785398 785398 706858 1017702 785398)"
      "(nil nil nil nil nil)")
     ("(angles 1.0 0 \"<<45d30'\")"
      "(794124 794124 794124 794124 794124)"
      "(nil nil nil nil nil)")
     ("(angles 1.0 0 \"<<50g\")"
      "(872664 872664 872664 872664 872664)"
      "(nil nil nil nil nil)")
     ("(angles 1.0 0 \"<<<50\")"
      "(872664 872664 785398 6017702 872664)"
      "(nil nil nil nil nil)")
     ("(angles 1.0 0 \"<<N45dE\")"
      "(nil nil nil nil nil)")
     ("(angles 1.0 0 \"<N45dE\")"
      "(1785398 1785398 1785398 1785398 1785398)"
      "(nil nil nil nil nil)")
     ("(angles 1.0 0 \"+45d\")"
      "(1785398 1785398 1785398 1785398 1785398)")
     ("(angles 1.0 0 \"45d30\")"
      "(nil nil nil nil nil)")
     ("(angles 1.0 0 \"45d-30'\")"
      "(1776671 1776671 1776671 1776671 1776671)"
      "(nil nil nil nil nil)")
     ("(angles 1.0 0 \"-45d-30'\")"
      "(223328 223328 223328 223328 223328)"
      "(nil nil nil nil nil)")
     ("(angles 1.0 0 \"N45E\")"
      "(1785398 1785398 1863937 nil 1785398)"
      "(1785398 1785398 1785398 1785398 1785398)")
     ("(angles 1.0 0 \"N0.5E\")"
      "(2562069 2562069 2562942 2070796 2562069)"
      "(2562069 2562069 2562069 2562069 2562069)")
     ("(angles 1.0 0 \"--45\")"
      "(1785398 1785398 1706858 2017702 1785398)")
     ("(angles 1.0 0 \"N45 dE\")"
      "(nil nil nil nil nil)")
     ("(angles 1.0 1 \"45\")"
      "(214601 214601 293141 6265482 214601)")
     ("(angles 1.0 1 \"<45\")"
      "(214601 214601 293141 6265482 214601)"
      "(nil nil nil nil nil)")
     ("(angles 1.0 1 \"<<45\")"
      "(785398 785398 785398 785398 785398)"
      "(nil nil nil nil nil)")
     ("(angles 1.0 1 \"<<<45\")"
      "(785398 785398 706858 1017702 785398)"
      "(nil nil nil nil nil)"))))

(test texts-of-lengths
  (%number-texts
   "(defun lengths (s / x) (mapcar (quote (lambda (m) (if (setq x (distof s m)) (fix (* 1e6 x))))) (quote (1 2 3 4 5))))"
   '(("(lengths \"1e\")"
      "(1000000 1000000 1000000 1000000 1000000)")
     ("(lengths \"1e+'\")"
      "(nil nil 12000000 12000000 nil)"
      "(12000000 12000000 12000000 12000000 12000000)")
     ("(lengths \"1'1e1\\\"\")"
      "(nil nil 22000000 22000000 nil)"
      "(22000000 22000000 22000000 22000000 22000000)")
     ("(lengths \"1' 6\\\"\")"
      "(nil nil 18000000 18000000 nil)"
      "(18000000 18000000 18000000 18000000 18000000)")
     ("(lengths \"1.5'\")"
      "(nil nil 18000000 18000000 nil)"
      "(18000000 18000000 18000000 18000000 18000000)")
     ("(lengths \"1.5'0\")"
      "(nil nil nil nil nil)"
      "(18000000 18000000 18000000 18000000 18000000)")
     ("(lengths \"1.0'6\\\"\")"
      "(nil nil nil nil nil)"
      "(18000000 18000000 18000000 18000000 18000000)")
     ("(lengths \"1'12\\\"\")"
      "(nil nil nil nil nil)")
     ("(lengths \"1'11 7/8\\\"\")"
      "(nil nil 23875000 23875000 nil)"
      "(23875000 23875000 23875000 23875000 23875000)")
     ("(lengths \"1'11 9/8\\\"\")"
      "(nil nil nil nil nil)")
     ("(lengths \"13\\\"\")"
      "(nil nil 13000000 13000000 nil)"
      "(13000000 13000000 13000000 13000000 13000000)")
     ("(lengths \"9/8\")"
      "(1125000 1125000 1125000 1125000 1125000)")
     ("(lengths \"1 9/8\")"
      "(nil nil nil nil nil)")
     ("(lengths \"1 0/8\")"
      "(1000000 1000000 1000000 1000000 1000000)")
     ("(lengths \"1.5 1/2\")"
      "(nil nil nil nil nil)"
      "(2000000 2000000 2000000 2000000 2000000)")
     ("(lengths \"1- 1/2\")"
      "(nil nil nil nil nil)")
     ("(lengths \"1 -1/2\")"
      "(nil nil nil nil nil)")
     ("(lengths \"1/2'\")"
      "(nil nil 6000000 6000000 nil)"
      "(nil nil nil nil nil)")
     ("(lengths \"1 1/2'\")"
      "(nil nil 18000000 18000000 nil)"
      "(nil nil nil nil nil)")
     ("(lengths \"1 \\\"\")"
      "(nil nil nil nil nil)")
     ("(lengths \"-0'6\\\"\")"
      "(nil nil -6000000 -6000000 nil)"
      "(-6000000 -6000000 -6000000 -6000000 -6000000)")
     ("(lengths \"+1'6\\\"\")"
      "(nil nil 18000000 18000000 nil)"
      "(18000000 18000000 18000000 18000000 18000000)")
     ("(lengths \"1e2 1/2\")"
      "(nil nil nil nil nil)"
      "(100500000 100500000 100500000 100500000 100500000)"))))

(test lengths-with-large-and-small-exponents
  (%number-texts
   ""
   '(("(rtos 1.0e200 1 2)"
      "\"1.00E+99\""
      "\"1.00E+200\"")
     ("(rtos 1.0e98 1 2)"
      "\"1.00E+98\"")
     ("(rtos -0.001 2 2)"
      "\"0.00\""))))

(test the-form-that-can-be-typed
  (%number-texts
   "(setvar \"UNITMODE\" 1)"
   '(("(rtos 15.5 3 2)"
      "\"1'3.50\\\"\""
      "\"1'-3.50\\\"\"")
     ("(rtos 15.5 4 2)"
      "\"1'3-1/2\\\"\""
      "\"1'-3 1/2\\\"\"")
     ("(rtos 15.5 5 2)"
      "\"15-1/2\""
      "\"15 1/2\""))))

(test unitmode-through-activex-and-diesel
  (%number-texts
   "(setq ut (vla-get-utility (vla-get-activedocument (vlax-get-acad-object)))) (setvar \"UNITMODE\" 1)"
   '(("(mapcar (quote (lambda (m) (vla-realtostring ut 15.5 m 2))) (quote (3 4 5)))"
      "(\"1'3.50\\\"\" \"1'3-1/2\\\"\" \"15-1/2\")")
     ("(menucmd \"M=$(rtos,15.5,4,2)\")"
      "\"1'3-1/2\\\"\""))))

(test angles-from-angbase-in-the-direction-of-angdir
  (%number-texts
   "(defun turned (b d z / l) (setvar \"ANGBASE\" b) (setvar \"ANGDIR\" d) (setvar \"DIMZIN\" z) (foreach m (quote (0 1 2 3 4)) (setq l (cons (angtos 0.5 m 2) l))) (reverse l))"
   '(("(turned 0.0 0 0)"
      "(\"28.65\" \"28d39'\" \"31.83g\" \"0.50r\" \"N 61d21' E\")")
     ("(turned 1.0 0 0)"
      "(\"331.35\" \"331d21'\" \"368.17g\" \"5.78r\" \"S 61d21' E\")")
     ("(turned 1.0 1 0)"
      "(\"28.65\" \"28d39'\" \"31.83g\" \"0.50r\" \"N 61d21' E\")")
     ("(turned 0.0 0 2)"
      "(\"28.65\" \"28d39'\" \"31.83g\" \"0.50r\" \"N 61d21' E\")"
      "(\"28.65\" \"28d39'\" \"31.83g\" \"0.5r\" \"N 61d21' E\")"))))

(test angles-through-activex-and-diesel
  (%number-texts
   "(setq ut (vla-get-utility (vla-get-activedocument (vlax-get-acad-object)))) (setvar \"ANGBASE\" 1.0)"
   '(("(mapcar (quote (lambda (m) (vla-angletostring ut 0.5 m 2))) (quote (0 1 2 3 4)))"
      "(\"331.35\" \"331d21'\" \"368.17g\" \"5.78r\" \"S 61d21' E\")")
     ("(menucmd \"M=$(angtos,0.5,0,2)\")"
      "\"331.35\""
      "\"28.65\"")
     ("(fix (* 1e6 (vla-angletoreal ut \"-30\" 2)))"
      "528761")
     ("(fix (* 1e6 (vla-angletoreal ut \"N45dE\" 4)))"
      "1785398"))))

(test a-nil-is-no-omitted-mode
  (%number-texts
   "(defun fails (f a) (vl-catch-all-error-p (vl-catch-all-apply f a)))"
   '(("(list (fails (quote rtos) (list 1.5 nil)) (fails (quote rtos) (list 1.5 2 nil)) (fails (quote angtos) (list 1.5 nil)) (fails (quote angtof) (list \"45\" nil)) (fails (quote distof) (list \"45\" nil)) (fails (quote rtos) (list 1.5)))"
      "(T T T T T nil)"))))

(test units-as-in-acad-unt
  (flet ((gives (expected expression &optional (dialect :autocad-2022))
           (let ((got (%ee expression dialect)))
             (is (if expected (and got (< (abs (- got expected)) (* 1d-9 (abs expected)))) (null got))
                 "~A GIVES ~A" expression got))))
    (loop for (expected from to)
            in '((3.280839895013123d0 "ft^-1" "meter^-1") (3.280839895013123d0 "1/ft" "1/meter") (0.3048d0 "ft^0.5" "meter^0.5")
                 (8.630974841241599d-3 "sq sq ft" "meter^4") (1d0 "cu ft" "sq ft*ft") (24d0 "2 ft" "inch") (1d0 "12*inch" "ft")
                 (0.4470400d0 "miles/hour" "meter/second") (1d0 "kilogram*meter/second^2" "newton") (1d0 "joule/second" "watt")
                 (4839.999997129624d0 "acre" "sq yard") (1.745329251994329d-2 "degree" "radian") (3.6967162d-6 "dram" "meter^3")
                 (25.4d0 " INCH" "Mm ") (3.1536d7 "year" "second") (nil "ft^2^2" "meter^4") (nil "(ft)" "meter") (nil "ft-lb" "joule")
                 (nil "/second" "hertz") (nil "inch" "sq ft") (nil "deg" "radian") (nil "minute" "degree") (nil "" "mm"))
          do (gives expected (format nil "(cvunit 1.0 ~S ~S)" from to)))
    ;; names of clautolisp's own
    (gives 57.29577951308232d0 "(cvunit 1.0 \"rad\" \"deg\")" :clautolisp)))
