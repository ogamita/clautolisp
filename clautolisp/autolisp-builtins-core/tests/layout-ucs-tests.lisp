;;;; layout-ucs-tests.lisp -- the UCS of the model, of the sheets and of the viewports (probe-ucs-of-layouts and -2, 2026-12-27).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +layout-ucs+
  "(vl-load-com) (setvar \"OSMODE\" 0) (setvar \"CMDECHO\" 0)
(defun rd (x) (cond ((numberp x) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((listp x) (mapcar 'rd x)) (T x)))
(defun now () (list (getvar \"UCSNAME\") (getvar \"WORLDUCS\") (rd (getvar \"UCSORG\")) (rd (getvar \"UCSXDIR\")) (rd (getvar \"ELEVATION\"))))
(defun ucs (l) (apply 'command (cons \"_.UCS\" l)))
(defun sheet (n) (setvar \"CTAB\" (nth n (layoutlist))) (command \"_.PSPACE\"))
(ucs '(\"_3\" (1.0 2.0 3.0) (1.0 3.0 3.0) (0.0 2.0 3.0)))
(ucs '(\"_NA\" \"_S\" \"MU\"))
(setvar \"ELEVATION\" 7.0)
"
  "The model has the UCS MU and the elevation 7; NOW is what there is where one is, (SHEET n) goes to a sheet.")

(defun %layout-ucs-gives (cases)
  (loop for (source autocad bricscad) in cases
        do (loop for (dialect value) in `((:autocad-2022 ,autocad) (:bricscad-v27 ,(or bricscad autocad)))
                 for result = (%dialect-print dialect (concatenate 'string +layout-ucs+ source))
                 do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test each-sheet-has-its-own-ucs
  (%layout-ucs-gives
   '(("(progn (sheet 0) (now))" "(\"\" 1 (0.0 0.0 0.0) (1.0 0.0 0.0) 0.0)")
     ("(progn (sheet 0) (ucs '(\"_O\" (10.0 20.0 0.0))) (setvar \"ELEVATION\" 5.0) (setq a (now)) (sheet 1) (setq b (now)) (ucs '(\"_O\" (3.0 0.0 0.0))) (sheet 0) (list a b (equal a (now)) (progn (setvar \"TILEMODE\" 1) (now))))"
      "((\"\" 0 (10.0 20.0 0.0) (1.0 0.0 0.0) 5.0) (\"\" 1 (0.0 0.0 0.0) (1.0 0.0 0.0) 0.0) T (\"MU\" 0 (1.0 2.0 3.0) (0.0 1.0 0.0) 7.0))"
      "((\"*NO NAME*\" 0 (10.0 20.0 0.0) (1.0 0.0 0.0) 5.0) (\"\" 1 (0.0 0.0 0.0) (1.0 0.0 0.0) 0.0) T (\"MU\" 0 (1.0 2.0 3.0) (0.0 1.0 0.0) 7.0))")
     ;; a viewport begins with that of the model, and keeps its own
     ("(progn (sheet 0) (command \"_.MSPACE\") (setq a (now)) (ucs '(\"_O\" (100.0 0.0 0.0))) (setq b (getvar \"UCSORG\")) (command \"_.PSPACE\") (setq c (getvar \"WORLDUCS\")) (setvar \"TILEMODE\" 1) (setq d (now)) (setvar \"TILEMODE\" 0) (command \"_.MSPACE\") (list a (rd b) c (equal a d) (rd (getvar \"UCSORG\"))))"
      "((\"MU\" 0 (1.0 2.0 3.0) (0.0 1.0 0.0) 7.0) (1.0 102.0 3.0) 1 T (1.0 102.0 3.0))")
     ;; points go by the UCS that is current
     ("(progn (sheet 0) (command \"_.LINE\" '(1.0 0.0 0.0) '(2.0 0.0 0.0) \"\") (setq a (cdr (assoc 11 (entget (entlast))))) (setvar \"TILEMODE\" 1) (command \"_.LINE\" '(1.0 0.0 0.0) '(2.0 0.0 0.0) \"\") (rd (list a (cdr (assoc 11 (entget (entlast)))))))"
      "((2.0 0.0 0.0) (1.0 4.0 3.0))"))))

(test ucs-previous-and-world
  (%layout-ucs-gives
   '(;; the model and the viewports go back in one history, a sheet in its own
     ("(progn (ucs '(\"_O\" (1.0 0.0 0.0))) (sheet 0) (ucs '(\"_O\" (10.0 0.0 0.0))) (ucs '(\"_O\" (10.0 0.0 0.0))) (sheet 1) (ucs '(\"_O\" (0.0 20.0 0.0))) (ucs '(\"_P\")) (setq a (getvar \"UCSORG\")) (sheet 0) (command \"_.MSPACE\") (ucs '(\"_P\")) (setq b (now)) (command \"_.PSPACE\") (ucs '(\"_P\")) (list a b (getvar \"UCSORG\")))"
      "((0.0 0.0 0.0) (\"MU\" 0 (1.0 2.0 3.0) (0.0 1.0 0.0) 7.0) (10.0 0.0 0.0))")
     ("(progn (ucs '(\"_W\")) (setq a (getvar \"ELEVATION\")) (ucs '(\"_P\")) (list a (now)))" "(0.0 (\"MU\" 0 (1.0 2.0 3.0) (0.0 1.0 0.0) 0.0))")
     ;; the elevation of a UCS made the ActiveUCS: 0, that of its record
     ("(progn (setq d (vla-get-activedocument (vlax-get-acad-object))) (vla-put-activeucs d (vla-item (vla-get-usercoordinatesystems d) \"MU\")) (getvar \"ELEVATION\"))"
      "0.0" "7.0"))))

(test a-file-has-the-ucs-of-the-model-and-of-the-sheet
  ;; saved on the sheet, the drawing opens there with the UCS of the sheet, and has that of the model when one goes there
  (loop for (dialect name) in '((:autocad-2022 "") (:bricscad-v27 "*NO NAME*"))
        do (uiop:with-temporary-file (:pathname file :type "dxf")
             (is (equal (format nil "((0 0 (10.0 20.0 0.0) ~S 5.0) (1 0 (1.0 2.0 3.0) \"MU\" 7.0))" name)
                        (%dialect-print dialect (format nil "~A (sheet 0) (ucs '(\"_O\" (10.0 20.0 0.0))) (setvar \"ELEVATION\" 5.0) (command \"_.DXFOUT\" ~S \"_V\" \"2018\" \"16\")
(setq d (vla-open (vla-get-documents (vlax-get-acad-object)) ~S))
(defun v (n / x) (setq x (vlax-variant-value (vla-getvariable d n))) (rd (if (= 'safearray (type x)) (vlax-safearray->list x) x)))
(defun all () (list (fix (v \"TILEMODE\")) (fix (v \"WORLDUCS\")) (v \"UCSORG\") (v \"UCSNAME\") (v \"ELEVATION\")))
(progn (setq a (all)) (vla-setvariable d \"TILEMODE\" 1) (setq a (list a (all))) (vla-close d :vlax-false) a)"
                                                        +layout-ucs+ (%lisp-path file) (%lisp-path file))))
                 "~A" dialect)
             (let ((lines (mapcar (lambda (line) (string-trim " " line)) (uiop:read-file-lines file :external-format :latin-1))))
               (flet ((after (name count) (loop for line in (rest (member name lines :test #'equal)) for k below count when (oddp k) collect line)))
                 (is (equal '("MU") (after "$UCSNAME" 2)) "~A" dialect)
                 (is (equal '("") (after "$PUCSNAME" 2)) "~A" dialect)
                 (is (equal '(10 20 0) (mapcar (lambda (line) (parse-integer line :junk-allowed t)) (after "$PUCSORG" 6))) "~A" dialect))))))
