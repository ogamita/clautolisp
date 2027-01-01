;;;; Arguments out of range or of another type given to the methods of tables: a part of the answers of AutoCAD 2022 and
;;;; BricsCAD V25, 2027-01-01: probe-odd-method-arguments-10.lsp, -11.lsp and -12.lsp

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(test odd-arguments-of-cells-read
  (let ((program "(defun oq-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(defun oq-p (oqp-x / oqp-s) (cond ((null oqp-x) \"nil\") ((= 'REAL (type oqp-x)) (rtos oqp-x 2 4))
  ((= 'VARIANT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-variant-value (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<variant>\" (strcat \"v\" (oq-p oqp-s))))
  ((= 'SAFEARRAY (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-safearray->list (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<empty>\" (oq-p oqp-s)))
  ((= 'VLA-OBJECT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vla-get-objectname (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<object>\" (strcat \"<\" oqp-s \">\")))
  ((= 'ENAME (type oqp-x)) \"<ename>\")
  ((= 'LIST (type oqp-x)) (setq oqp-s \"(\") (while (and oqp-x (listp oqp-x)) (setq oqp-s (strcat oqp-s (oq-p (car oqp-x)) \" \") oqp-x (cdr oqp-x)))
    (if oqp-x (strcat oqp-s \". \" (oq-p oqp-x) \")\") (strcat oqp-s \")\")))
  (T (vl-prin1-to-string oqp-x))))
(defun oq-try (oqt-form / oqt-r) (setq oqt-r (vl-catch-all-apply 'eval (list oqt-form))) (if (vl-catch-all-error-p oqt-r) \"E\" (oq-p oqt-r)))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq oq-doc (vla-get-activedocument (vlax-get-acad-object)) oq-ms (vla-get-modelspace oq-doc) oq-n 0)
(defun oq-pt (oqa-x oqa-y oqa-z) (vlax-3d-point (list oqa-x oqa-y oqa-z)))
(defun oq-da (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-oa (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbobject (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-sq (oqa-x oqa-d / oqa-p) (setq oqa-p (vla-addlightweightpolyline oq-ms (oq-da (list oqa-x oqa-x (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d) (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d))))) (vla-put-closed oqa-p :vlax-true) oqa-p)
(setq oq-index (list -1 0 1 2 99 0.4 0.6 1.4 \"0\" \"1\" \"a\" \"\" nil T :vlax-true)
      oq-sgn (list -1 0 1 2 3 4 5 1.4 \"1\" \"a\" nil :vlax-true)
      oq-bool (list :vlax-true :vlax-false 1 0 -1 5 2.5 0.4 \"true\" \"a\" nil T)
      oq-point (list (oq-pt 7.0 8.0 9.0) (oq-pt 0.0 0.0 0.0) (oq-da '(1.0 2.0)) (oq-da '(1.0 2.0 3.0 4.0)) 5.0 \"a\" '(7.0 8.0 9.0) nil)
      oq-num (list 5 0 -1 -1.5 0.0 2.5 \"3\" \"a\" nil :vlax-true))
(defun oq-run (oqr-make oqr-method oqr-args oqr-place oqr-values oqr-look / oqr-v oqr-a oqr-r oqr-i)
  (foreach oqr-v oqr-values
    (setq oq-made nil oqr-r (vl-catch-all-apply 'eval (list oqr-make)))
    (if (vl-catch-all-error-p oqr-r) (oq-out (strcat \"not made: \" oqr-method))
      (progn
        (setq oqr-i -1 oqr-a (mapcar '(lambda (oqr-x) (setq oqr-i (1+ oqr-i)) (if (= oqr-i oqr-place) oqr-v (eval oqr-x))) oqr-args)
              oqr-r (vl-catch-all-apply 'vlax-invoke-method (cons oq-o (cons oqr-method oqr-a))))
        (oq-out (strcat (itoa (setq oq-n (1+ oq-n))) \" \" oqr-method \" \" (itoa oqr-place) \" \" (oq-p oqr-v) \" -> \" (if (vl-catch-all-error-p oqr-r) \"E\" (oq-p oqr-r)) \" : \" (oq-try oqr-look)))))
    (foreach oqr-x (append oq-made (if (= \"AddRegion\" oqr-method) nil (list oq-o))) (vl-catch-all-apply 'vla-delete (list oqr-x)))))
(setq oq-table '(setq oq-o (vla-addtable oq-ms (oq-pt 0.0 0.0 0.0) 4 3 50.0 100.0))
      oq-cell (list -1 0 2 3 4 1.4 \"1\" \"a\" nil :vlax-true)
      oq-text (list \"abc\" \"\" 5 2.5 nil :vlax-true))
(defun oq-get (oqg-m oqg-a / oqg-r) (setq oqg-r (vl-catch-all-apply 'vlax-invoke-method (cons oq-o (cons oqg-m oqg-a)))) (if (vl-catch-all-error-p oqg-r) \"E\" oqg-r))
(defun oq-merged ( / oqm-r oqm-c oqm-s) (setq oqm-s \"\" oqm-r 0) (repeat (vla-get-rows oq-o) (setq oqm-c 0) (repeat (vla-get-columns oq-o) (setq oqm-s (strcat oqm-s (oq-p (oq-get \"IsMergedCell\" (list oqm-r oqm-c 'oq-a 'oq-b 'oq-c 'oq-d))) \" \") oqm-c (1+ oqm-c))) (setq oqm-s (strcat oqm-s \"/\") oqm-r (1+ oqm-r))) (vl-string-translate \":VLAXTRUEFS-\" \"            \" oqm-s))
(defun oq-count ( / oqm-r oqm-c oqm-n) (setq oqm-n 0 oqm-r 0) (repeat (vla-get-rows oq-o) (setq oqm-c 0) (repeat (vla-get-columns oq-o) (if (= :vlax-true (oq-get \"IsMergedCell\" (list oqm-r oqm-c 'oq-a 'oq-b 'oq-c 'oq-d))) (setq oqm-n (1+ oqm-n))) (setq oqm-c (1+ oqm-c))) (setq oqm-r (1+ oqm-r))) (list (vla-get-rows oq-o) (vla-get-columns oq-o) oqm-n))
(foreach oq-k '(0 1 2 3) (oq-run oq-table \"MergeCells\" '(1 2 1 2) oq-k oq-cell '(oq-count)))
(setq oq-made-one (append oq-table '(oq-x (vla-mergecells oq-o 1 2 1 2))))
(foreach oq-k '(0 2) (oq-run oq-made-one \"UnmergeCells\" '(1 2 1 2) oq-k oq-cell '(oq-count)))
(foreach oq-m '(\"GetTextRotation\" \"GetAutoScale\" \"GetCellType\" \"GetCellState\" \"GetCellValue\" \"GetCellStyle\" \"GetCellFormat\" \"GetText\" \"GetAttachmentPoint\" \"GetBlockScale\" \"GetBlockRotation\" \"IsContentEditable\" \"IsFormatEditable\")
 (oq-run oq-table oq-m '(1 1) 0 oq-cell nil) (oq-run oq-table oq-m '(1 1) 1 (list -1 3 1.4 \"1\" \"a\") nil))
(foreach oq-m '(\"GetRowType\" \"GetMinimumRowHeight\" \"GetMinimumColumnWidth\" \"GetColumnName\" \"GetBreakHeight\") (oq-run oq-table oq-m '(1) 0 oq-cell nil))"))
    (%more-group-values-give :autocad-2022 program "\"3 MergeCells 0 2 -> nil : (4 3 5 )\" \"6 MergeCells 0 1.4000 -> nil : (4 3 7 )\" \"9 MergeCells 0 nil -> E : (4 3 3 )\"
\"12 MergeCells 1 0 -> E : (4 3 3 )\" \"15 MergeCells 1 4 -> E : (4 3 3 )\" \"18 MergeCells 1 \\\"a\\\" -> E : (4 3 3 )\"
\"21 MergeCells 2 -1 -> E : (4 3 3 )\" \"24 MergeCells 2 3 -> E : (4 3 3 )\" \"27 MergeCells 2 \\\"1\\\" -> nil : (4 3 7 )\"
\"30 MergeCells 2 :vlax-true -> E : (4 3 3 )\" \"33 MergeCells 3 2 -> nil : (4 3 7 )\"
\"36 MergeCells 3 1.4000 -> nil : (4 3 5 )\" \"39 MergeCells 3 nil -> E : (4 3 3 )\" \"42 UnmergeCells 0 0 -> nil : (4 3 0 )\"
\"45 UnmergeCells 0 4 -> nil : (4 3 3 )\" \"48 UnmergeCells 0 \\\"a\\\" -> E : (4 3 7 )\"
\"51 UnmergeCells 2 -1 -> E : (4 3 7 )\" \"54 UnmergeCells 2 3 -> nil : (4 3 3 )\"
\"57 UnmergeCells 2 \\\"1\\\" -> nil : (4 3 3 )\" \"60 UnmergeCells 2 :vlax-true -> E : (4 3 7 )\"
\"63 GetTextRotation 0 2 -> 0 : nil\" \"66 GetTextRotation 0 1.4000 -> 0 : nil\" \"69 GetTextRotation 0 nil -> E : nil\"
\"72 GetTextRotation 1 3 -> -1 : nil\" \"75 GetTextRotation 1 \\\"a\\\" -> E : nil\"
\"78 GetAutoScale 0 2 -> :vlax-false : nil\" \"81 GetAutoScale 0 1.4000 -> :vlax-false : nil\"
\"84 GetAutoScale 0 nil -> E : nil\" \"87 GetAutoScale 1 3 -> :vlax-false : nil\" \"90 GetAutoScale 1 \\\"a\\\" -> E : nil\"
\"93 GetCellType 0 2 -> 1 : nil\" \"96 GetCellType 0 1.4000 -> 1 : nil\" \"99 GetCellType 0 nil -> E : nil\"
\"102 GetCellType 1 3 -> 0 : nil\" \"105 GetCellType 1 \\\"a\\\" -> E : nil\" \"108 GetCellState 0 2 -> 0 : nil\"
\"111 GetCellState 0 1.4000 -> 0 : nil\" \"114 GetCellState 0 nil -> E : nil\" \"117 GetCellState 1 3 -> 0 : nil\"
\"120 GetCellState 1 \\\"a\\\" -> E : nil\" \"123 GetCellValue 0 2 -> vnil : nil\" \"126 GetCellValue 0 1.4000 -> vnil : nil\"
\"129 GetCellValue 0 nil -> E : nil\" \"132 GetCellValue 1 3 -> vnil : nil\" \"135 GetCellValue 1 \\\"a\\\" -> E : nil\"
\"138 GetCellStyle 0 2 -> \\\"\\\" : nil\" \"141 GetCellStyle 0 1.4000 -> \\\"\\\" : nil\"
\"144 GetCellStyle 0 nil -> E : nil\" \"147 GetCellStyle 1 3 -> \\\"\\\" : nil\" \"150 GetCellStyle 1 \\\"a\\\" -> E : nil\"
\"153 GetCellFormat 0 2 -> \\\"\\\" : nil\" \"156 GetCellFormat 0 1.4000 -> \\\"\\\" : nil\"
\"159 GetCellFormat 0 nil -> E : nil\" \"162 GetCellFormat 1 3 -> \\\"\\\" : nil\"
\"165 GetCellFormat 1 \\\"a\\\" -> E : nil\" \"168 GetText 0 2 -> \\\"\\\" : nil\" \"171 GetText 0 1.4000 -> \\\"\\\" : nil\"
\"174 GetText 0 nil -> E : nil\" \"177 GetText 1 3 -> \\\"\\\" : nil\" \"180 GetText 1 \\\"a\\\" -> E : nil\"
\"183 GetAttachmentPoint 0 2 -> v(0.0000 0.0000 0.0000 ) : nil\"
\"186 GetAttachmentPoint 0 1.4000 -> v(0.0000 0.0000 0.0000 ) : nil\" \"189 GetAttachmentPoint 0 nil -> E : nil\"
\"192 GetAttachmentPoint 1 3 -> v(0.0000 0.0000 0.0000 ) : nil\" \"195 GetAttachmentPoint 1 \\\"a\\\" -> E : nil\"
\"198 GetBlockScale 0 2 -> 1.0000 : nil\" \"201 GetBlockScale 0 1.4000 -> 1.0000 : nil\"
\"204 GetBlockScale 0 nil -> E : nil\" \"207 GetBlockScale 1 3 -> 1.0000 : nil\" \"210 GetBlockScale 1 \\\"a\\\" -> E : nil\"
\"213 GetBlockRotation 0 2 -> 0.0000 : nil\" \"216 GetBlockRotation 0 1.4000 -> 0.0000 : nil\"
\"219 GetBlockRotation 0 nil -> E : nil\" \"222 GetBlockRotation 1 3 -> 0.0000 : nil\"
\"225 GetBlockRotation 1 \\\"a\\\" -> E : nil\" \"228 IsContentEditable 0 2 -> :vlax-true : nil\"
\"231 IsContentEditable 0 1.4000 -> :vlax-true : nil\" \"234 IsContentEditable 0 nil -> E : nil\"
\"237 IsContentEditable 1 3 -> :vlax-false : nil\" \"240 IsContentEditable 1 \\\"a\\\" -> E : nil\"
\"243 IsFormatEditable 0 2 -> :vlax-true : nil\" \"246 IsFormatEditable 0 1.4000 -> :vlax-true : nil\"
\"249 IsFormatEditable 0 nil -> E : nil\" \"252 IsFormatEditable 1 3 -> :vlax-false : nil\"
\"255 IsFormatEditable 1 \\\"a\\\" -> E : nil\" \"258 GetRowType 0 2 -> 1 : nil\" \"261 GetRowType 0 1.4000 -> 4 : nil\"
\"264 GetRowType 0 nil -> E : nil\" \"270 GetMinimumRowHeight 0 4 -> 0.3600 : nil\"
\"275 GetMinimumRowHeight 0 :vlax-true -> 0.3600 : nil\" \"283 GetMinimumColumnWidth 0 \\\"a\\\" -> E : nil\"
\"287 GetColumnName 0 0 -> \\\"\\\" : nil\" \"290 GetColumnName 0 4 -> \\\"\\\" : nil\"
\"293 GetColumnName 0 \\\"a\\\" -> E : nil\"")
    (%more-group-values-give :bricscad-v25 program "\"3 MergeCells 0 2 -> nil : (4 3 5 )\" \"6 MergeCells 0 1.4000 -> nil : (4 3 7 )\" \"9 MergeCells 0 nil -> E : (4 3 3 )\"
\"12 MergeCells 1 0 -> E : (4 3 3 )\" \"15 MergeCells 1 4 -> E : (4 3 3 )\" \"18 MergeCells 1 \\\"a\\\" -> E : (4 3 3 )\"
\"21 MergeCells 2 -1 -> E : (4 3 3 )\" \"24 MergeCells 2 3 -> E : (4 3 3 )\" \"27 MergeCells 2 \\\"1\\\" -> nil : (4 3 7 )\"
\"30 MergeCells 2 :VLAX-TRUE -> E : (4 3 3 )\" \"33 MergeCells 3 2 -> nil : (4 3 7 )\"
\"36 MergeCells 3 1.4000 -> nil : (4 3 5 )\" \"39 MergeCells 3 nil -> E : (4 3 3 )\" \"42 UnmergeCells 0 0 -> nil : (4 3 0 )\"
\"45 UnmergeCells 0 4 -> E : (4 3 7 )\" \"48 UnmergeCells 0 \\\"a\\\" -> E : (4 3 7 )\"
\"51 UnmergeCells 2 -1 -> E : (4 3 7 )\" \"54 UnmergeCells 2 3 -> E : (4 3 7 )\"
\"57 UnmergeCells 2 \\\"1\\\" -> nil : (4 3 3 )\" \"60 UnmergeCells 2 :VLAX-TRUE -> E : (4 3 7 )\"
\"63 GetTextRotation 0 2 -> 0 : nil\" \"66 GetTextRotation 0 1.4000 -> 0 : nil\" \"69 GetTextRotation 0 nil -> E : nil\"
\"72 GetTextRotation 1 3 -> E : nil\" \"75 GetTextRotation 1 \\\"a\\\" -> E : nil\"
\"78 GetAutoScale 0 2 -> :VLAX-FALSE : nil\" \"81 GetAutoScale 0 1.4000 -> :VLAX-FALSE : nil\"
\"84 GetAutoScale 0 nil -> E : nil\" \"87 GetAutoScale 1 3 -> :VLAX-FALSE : nil\" \"90 GetAutoScale 1 \\\"a\\\" -> E : nil\"
\"93 GetCellType 0 2 -> 1 : nil\" \"96 GetCellType 0 1.4000 -> 1 : nil\" \"99 GetCellType 0 nil -> E : nil\"
\"102 GetCellType 1 3 -> E : nil\" \"105 GetCellType 1 \\\"a\\\" -> E : nil\" \"108 GetCellState 0 2 -> 0 : nil\"
\"111 GetCellState 0 1.4000 -> 0 : nil\" \"114 GetCellState 0 nil -> E : nil\" \"117 GetCellState 1 3 -> 0 : nil\"
\"120 GetCellState 1 \\\"a\\\" -> E : nil\" \"123 GetCellValue 0 2 -> vnil : nil\" \"126 GetCellValue 0 1.4000 -> vnil : nil\"
\"129 GetCellValue 0 nil -> E : nil\" \"132 GetCellValue 1 3 -> vnil : nil\" \"135 GetCellValue 1 \\\"a\\\" -> E : nil\"
\"138 GetCellStyle 0 2 -> \\\"\\\" : nil\" \"141 GetCellStyle 0 1.4000 -> \\\"\\\" : nil\"
\"144 GetCellStyle 0 nil -> E : nil\" \"147 GetCellStyle 1 3 -> \\\"\\\" : nil\" \"150 GetCellStyle 1 \\\"a\\\" -> E : nil\"
\"153 GetCellFormat 0 2 -> \\\"\\\" : nil\" \"156 GetCellFormat 0 1.4000 -> \\\"\\\" : nil\"
\"159 GetCellFormat 0 nil -> E : nil\" \"162 GetCellFormat 1 3 -> \\\"\\\" : nil\"
\"165 GetCellFormat 1 \\\"a\\\" -> E : nil\" \"168 GetText 0 2 -> \\\"\\\" : nil\" \"171 GetText 0 1.4000 -> \\\"\\\" : nil\"
\"174 GetText 0 nil -> E : nil\" \"177 GetText 1 3 -> \\\"\\\" : nil\" \"180 GetText 1 \\\"a\\\" -> E : nil\"
\"185 GetAttachmentPoint 0 4 -> E : nil\" \"188 GetAttachmentPoint 0 \\\"a\\\" -> E : nil\"
\"191 GetAttachmentPoint 1 -1 -> E : nil\" \"194 GetAttachmentPoint 1 \\\"1\\\" -> v(150.0000 -75.0000 0.0000 ) : nil\"
\"197 GetBlockScale 0 0 -> 1.0000 : nil\" \"200 GetBlockScale 0 4 -> E : nil\" \"203 GetBlockScale 0 \\\"a\\\" -> E : nil\"
\"206 GetBlockScale 1 -1 -> 1.0000 : nil\" \"209 GetBlockScale 1 \\\"1\\\" -> 1.0000 : nil\"
\"212 GetBlockRotation 0 0 -> 0.0000 : nil\" \"215 GetBlockRotation 0 4 -> E : nil\"
\"218 GetBlockRotation 0 \\\"a\\\" -> E : nil\" \"221 GetBlockRotation 1 -1 -> 0.0000 : nil\"
\"224 GetBlockRotation 1 \\\"1\\\" -> 0.0000 : nil\" \"227 IsContentEditable 0 0 -> :VLAX-TRUE : nil\"
\"230 IsContentEditable 0 4 -> :VLAX-FALSE : nil\" \"233 IsContentEditable 0 \\\"a\\\" -> E : nil\"
\"236 IsContentEditable 1 -1 -> :VLAX-FALSE : nil\" \"239 IsContentEditable 1 \\\"1\\\" -> :VLAX-TRUE : nil\"
\"242 IsFormatEditable 0 0 -> :VLAX-TRUE : nil\" \"245 IsFormatEditable 0 4 -> :VLAX-FALSE : nil\"
\"248 IsFormatEditable 0 \\\"a\\\" -> E : nil\" \"251 IsFormatEditable 1 -1 -> :VLAX-FALSE : nil\"
\"254 IsFormatEditable 1 \\\"1\\\" -> :VLAX-TRUE : nil\" \"257 GetRowType 0 0 -> 2 : nil\" \"260 GetRowType 0 4 -> 1 : nil\"
\"263 GetRowType 0 \\\"a\\\" -> E : nil\" \"273 GetMinimumRowHeight 0 \\\"a\\\" -> E : nil\"
\"284 GetMinimumColumnWidth 0 nil -> E : nil\" \"288 GetColumnName 0 2 -> \\\"\\\" : nil\"
\"291 GetColumnName 0 1.4000 -> \\\"\\\" : nil\" \"294 GetColumnName 0 nil -> E : nil\"")))

(test odd-arguments-of-cells-written
  (let ((program "(defun oq-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(defun oq-p (oqp-x / oqp-s) (cond ((null oqp-x) \"nil\") ((= 'REAL (type oqp-x)) (rtos oqp-x 2 4))
  ((= 'VARIANT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-variant-value (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<variant>\" (strcat \"v\" (oq-p oqp-s))))
  ((= 'SAFEARRAY (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-safearray->list (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<empty>\" (oq-p oqp-s)))
  ((= 'VLA-OBJECT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vla-get-objectname (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<object>\" (strcat \"<\" oqp-s \">\")))
  ((= 'ENAME (type oqp-x)) \"<ename>\")
  ((= 'LIST (type oqp-x)) (setq oqp-s \"(\") (while (and oqp-x (listp oqp-x)) (setq oqp-s (strcat oqp-s (oq-p (car oqp-x)) \" \") oqp-x (cdr oqp-x)))
    (if oqp-x (strcat oqp-s \". \" (oq-p oqp-x) \")\") (strcat oqp-s \")\")))
  (T (vl-prin1-to-string oqp-x))))
(defun oq-try (oqt-form / oqt-r) (setq oqt-r (vl-catch-all-apply 'eval (list oqt-form))) (if (vl-catch-all-error-p oqt-r) \"E\" (oq-p oqt-r)))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq oq-doc (vla-get-activedocument (vlax-get-acad-object)) oq-ms (vla-get-modelspace oq-doc) oq-n 0)
(defun oq-pt (oqa-x oqa-y oqa-z) (vlax-3d-point (list oqa-x oqa-y oqa-z)))
(defun oq-da (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-oa (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbobject (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-sq (oqa-x oqa-d / oqa-p) (setq oqa-p (vla-addlightweightpolyline oq-ms (oq-da (list oqa-x oqa-x (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d) (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d))))) (vla-put-closed oqa-p :vlax-true) oqa-p)
(setq oq-index (list -1 0 1 2 99 0.4 0.6 1.4 \"0\" \"1\" \"a\" \"\" nil T :vlax-true)
      oq-sgn (list -1 0 1 2 3 4 5 1.4 \"1\" \"a\" nil :vlax-true)
      oq-bool (list :vlax-true :vlax-false 1 0 -1 5 2.5 0.4 \"true\" \"a\" nil T)
      oq-point (list (oq-pt 7.0 8.0 9.0) (oq-pt 0.0 0.0 0.0) (oq-da '(1.0 2.0)) (oq-da '(1.0 2.0 3.0 4.0)) 5.0 \"a\" '(7.0 8.0 9.0) nil)
      oq-num (list 5 0 -1 -1.5 0.0 2.5 \"3\" \"a\" nil :vlax-true))
(defun oq-run (oqr-make oqr-method oqr-args oqr-place oqr-values oqr-look / oqr-v oqr-a oqr-r oqr-i)
  (foreach oqr-v oqr-values
    (setq oq-made nil oqr-r (vl-catch-all-apply 'eval (list oqr-make)))
    (if (vl-catch-all-error-p oqr-r) (oq-out (strcat \"not made: \" oqr-method))
      (progn
        (setq oqr-i -1 oqr-a (mapcar '(lambda (oqr-x) (setq oqr-i (1+ oqr-i)) (if (= oqr-i oqr-place) oqr-v (eval oqr-x))) oqr-args)
              oqr-r (vl-catch-all-apply 'vlax-invoke-method (cons oq-o (cons oqr-method oqr-a))))
        (oq-out (strcat (itoa (setq oq-n (1+ oq-n))) \" \" oqr-method \" \" (itoa oqr-place) \" \" (oq-p oqr-v) \" -> \" (if (vl-catch-all-error-p oqr-r) \"E\" (oq-p oqr-r)) \" : \" (oq-try oqr-look)))))
    (foreach oqr-x (append oq-made (if (= \"AddRegion\" oqr-method) nil (list oq-o))) (vl-catch-all-apply 'vla-delete (list oqr-x)))))
(setq oq-table '(setq oq-o (vla-addtable oq-ms (oq-pt 0.0 0.0 0.0) 4 3 50.0 100.0))
      oq-cell (list -1 0 2 3 4 1.4 \"1\" \"a\" nil :vlax-true)
      oq-text (list \"abc\" \"\" 5 2.5 nil :vlax-true))
(defun oq-get (oqg-m oqg-a / oqg-r) (setq oqg-r (vl-catch-all-apply 'vlax-invoke-method (cons oq-o (cons oqg-m oqg-a)))) (if (vl-catch-all-error-p oqg-r) \"E\" oqg-r))
(defun oq-merged ( / oqm-r oqm-c oqm-s) (setq oqm-s \"\" oqm-r 0) (repeat (vla-get-rows oq-o) (setq oqm-c 0) (repeat (vla-get-columns oq-o) (setq oqm-s (strcat oqm-s (oq-p (oq-get \"IsMergedCell\" (list oqm-r oqm-c 'oq-a 'oq-b 'oq-c 'oq-d))) \" \") oqm-c (1+ oqm-c))) (setq oqm-s (strcat oqm-s \"/\") oqm-r (1+ oqm-r))) (vl-string-translate \":VLAXTRUEFS-\" \"            \" oqm-s))
(defun oq-count ( / oqm-r oqm-c oqm-n) (setq oqm-n 0 oqm-r 0) (repeat (vla-get-rows oq-o) (setq oqm-c 0) (repeat (vla-get-columns oq-o) (if (= :vlax-true (oq-get \"IsMergedCell\" (list oqm-r oqm-c 'oq-a 'oq-b 'oq-c 'oq-d))) (setq oqm-n (1+ oqm-n))) (setq oqm-c (1+ oqm-c))) (setq oqm-r (1+ oqm-r))) (list (vla-get-rows oq-o) (vla-get-columns oq-o) oqm-n))
(oq-run oq-table \"SetTextRotation\" '(1 1 0) 2 (append oq-sgn (list 99)) '(oq-get \"GetTextRotation\" '(1 1)))
(oq-run oq-table \"SetTextRotation\" '(1 1 1) 1 oq-cell '(list (oq-get \"GetTextRotation\" '(1 0)) (oq-get \"GetTextRotation\" '(1 1)) (oq-get \"GetTextRotation\" '(1 2))))
(oq-run oq-table \"SetAutoScale\" '(1 1 :vlax-true) 2 oq-bool '(oq-get \"GetAutoScale\" '(1 1)))
(oq-run oq-table \"SetCellState\" '(1 1 1) 2 (append oq-sgn (list 6 8 99)) '(oq-get \"GetCellState\" '(1 1)))
(oq-run oq-table \"SetCellState\" '(1 1 1) 1 oq-cell '(list (oq-get \"GetCellState\" '(1 0)) (oq-get \"GetCellState\" '(1 1)) (oq-get \"GetCellState\" '(1 2))))
(oq-run oq-table \"SetCellType\" '(1 1 1) 2 (append oq-sgn (list 99)) '(oq-get \"GetCellType\" '(1 1)))
(oq-run oq-table \"SetCellStyle\" '(1 1 \"_DATA\") 2 (append oq-text (list \"_TITLE\" \"NO-STYLE\")) '(oq-get \"GetCellStyle\" '(1 1)))
(oq-run oq-table \"SetCellStyle\" '(1 1 \"_TITLE\") 0 oq-cell '(oq-get \"GetCellStyle\" '(1 1)))
(oq-run oq-table \"SetCellValue\" '(1 1 5) 2 (append oq-text (list (oq-pt 1.0 2.0 3.0))) '(list (oq-get \"GetCellValue\" '(1 1)) (oq-get \"GetText\" '(1 1))))
(oq-run oq-table \"SetText\" '(1 1 \"x\") 0 oq-cell '(oq-get \"GetText\" '(1 1)))
(oq-run oq-table \"SetCellFormat\" '(1 1 \"%lu2\") 2 oq-text '(oq-get \"GetCellFormat\" '(1 1)))
(oq-run oq-table \"SetCellDataType\" '(1 1 2 1) 2 (append oq-sgn (list 8 16 99)) '(progn (oq-get \"GetCellDataType\" '(1 1 oq-a oq-b)) (list oq-a oq-b)))
(oq-run oq-table \"SetCellDataType\" '(1 1 2 1) 3 (append oq-sgn (list 8 16 99)) '(progn (oq-get \"GetCellDataType\" '(1 1 oq-a oq-b)) (list oq-a oq-b)))
(oq-run oq-table \"SetColumnName\" '(1 \"N\") 0 oq-cell '(oq-get \"GetColumnName\" '(1)))
(oq-run oq-table \"SetColumnName\" '(1 \"N\") 1 oq-text '(oq-get \"GetColumnName\" '(1)))
(oq-run oq-table \"SetBackgroundColorNone\" '(1 :vlax-false) 1 oq-bool '(oq-get \"GetBackgroundColorNone\" '(1)))
(oq-run oq-table \"SetCellBackgroundColorNone\" '(1 1 :vlax-false) 2 oq-bool '(oq-get \"GetCellBackgroundColorNone\" '(1 1)))
(oq-run oq-table \"SetGridVisibility\" '(1 1 :vlax-false) 0 oq-sgn '(oq-get \"GetGridVisibility\" '(1 1)))
(oq-run oq-table \"SetGridVisibility\" '(1 1 :vlax-false) 1 oq-sgn '(oq-get \"GetGridVisibility\" '(1 1)))
(oq-run oq-table \"SetSubSelection\" '(1 2 0 1) 0 oq-cell '(progn (oq-get \"GetSubSelection\" '(oq-a oq-b oq-c oq-d)) (list oq-a oq-b oq-c oq-d)))
(oq-run oq-table \"InsertRowsAndInherit\" '(1 1 1) 0 oq-cell '(oq-count))
(oq-run oq-table \"InsertRowsAndInherit\" '(1 1 1) 1 oq-cell '(oq-count))
(oq-run oq-table \"InsertRowsAndInherit\" '(1 1 1) 2 oq-cell '(oq-count))
(oq-run oq-table \"InsertColumnsAndInherit\" '(1 1 1) 0 oq-cell '(oq-count))
(oq-run oq-table \"DeleteCellContent\" '(1 1) 0 oq-cell '(oq-count))
(oq-out \"before the break heights\")
(oq-run oq-table \"GetBreakHeight\" '(0) 0 (list 0 \"0\") nil)
(oq-run oq-table \"SetBreakHeight\" '(0 30.0) 1 oq-num '(oq-get \"GetBreakHeight\" '(0)))"))
    (%more-group-values-give :autocad-2022 program "\"3 SetTextRotation 2 1 -> nil : 1\" \"6 SetTextRotation 2 4 -> E : 0\" \"9 SetTextRotation 2 \\\"1\\\" -> nil : 1\"
\"12 SetTextRotation 2 :vlax-true -> E : 0\" \"15 SetTextRotation 1 0 -> nil : (1 0 0 )\"
\"18 SetTextRotation 1 4 -> E : (0 0 0 )\" \"21 SetTextRotation 1 \\\"a\\\" -> E : (0 0 0 )\"
\"24 SetAutoScale 2 :vlax-true -> nil : :vlax-true\" \"27 SetAutoScale 2 0 -> nil : :vlax-false\"
\"30 SetAutoScale 2 2.5000 -> nil : :vlax-true\" \"33 SetAutoScale 2 \\\"a\\\" -> E : :vlax-false\"
\"36 SetCellState 2 -1 -> nil : -5\" \"39 SetCellState 2 2 -> nil : 2\" \"42 SetCellState 2 5 -> nil : 1\"
\"45 SetCellState 2 \\\"a\\\" -> E : 0\" \"48 SetCellState 2 6 -> nil : 2\" \"51 SetCellState 1 -1 -> E : (0 0 0 )\"
\"54 SetCellState 1 3 -> E : (0 0 0 )\" \"57 SetCellState 1 \\\"1\\\" -> nil : (0 1 0 )\"
\"60 SetCellState 1 :vlax-true -> E : (0 0 0 )\" \"63 SetCellType 2 1 -> nil : 1\" \"66 SetCellType 2 4 -> E : 1\"
\"69 SetCellType 2 \\\"1\\\" -> nil : 1\" \"72 SetCellType 2 :vlax-true -> E : 1\"
\"75 SetCellStyle 2 \\\"\\\" -> nil : \\\"\\\"\" \"78 SetCellStyle 2 nil -> E : \\\"\\\"\"
\"81 SetCellStyle 2 \\\"NO-STYLE\\\" -> E : \\\"\\\"\" \"84 SetCellStyle 0 2 -> nil : \\\"\\\"\"
\"87 SetCellStyle 0 1.4000 -> nil : \\\"_TITLE\\\"\" \"90 SetCellStyle 0 nil -> E : \\\"\\\"\"
\"94 SetCellValue 2 5 -> nil : (v5 \\\"5\\\" )\" \"97 SetCellValue 2 :vlax-true -> nil : (v1 \\\"1\\\" )\"
\"101 SetText 0 2 -> nil : \\\"\\\"\" \"104 SetText 0 1.4000 -> nil : \\\"x\\\"\" \"107 SetText 0 nil -> E : \\\"\\\"\"
\"110 SetCellFormat 2 \\\"\\\" -> nil : \\\"\\\"\" \"113 SetCellFormat 2 nil -> E : \\\"\\\"\"
\"116 SetCellDataType 2 0 -> nil : (512 0 )\" \"119 SetCellDataType 2 3 -> nil : (3 0 )\"
\"122 SetCellDataType 2 1.4000 -> nil : (1 1 )\" \"125 SetCellDataType 2 nil -> E : (512 0 )\"
\"128 SetCellDataType 2 16 -> nil : (16 0 )\" \"131 SetCellDataType 3 0 -> nil : (2 0 )\"
\"134 SetCellDataType 3 3 -> nil : (2 3 )\" \"137 SetCellDataType 3 1.4000 -> nil : (2 1 )\"
\"140 SetCellDataType 3 nil -> E : (512 0 )\" \"143 SetCellDataType 3 16 -> nil : (2 16 )\"
\"146 SetColumnName 0 0 -> nil : \\\"\\\"\" \"149 SetColumnName 0 4 -> E : \\\"\\\"\"
\"152 SetColumnName 0 \\\"a\\\" -> E : \\\"\\\"\" \"155 SetColumnName 1 \\\"abc\\\" -> nil : \\\"abc\\\"\"
\"159 SetColumnName 1 nil -> E : \\\"\\\"\" \"162 SetBackgroundColorNone 1 :vlax-false -> nil : :vlax-false\"
\"165 SetBackgroundColorNone 1 -1 -> nil : :vlax-true\" \"168 SetBackgroundColorNone 1 0.4000 -> nil : :vlax-true\"
\"171 SetBackgroundColorNone 1 nil -> E : :vlax-true\" \"174 SetCellBackgroundColorNone 2 :vlax-false -> nil : :vlax-false\"
\"177 SetCellBackgroundColorNone 2 -1 -> nil : :vlax-true\" \"180 SetCellBackgroundColorNone 2 0.4000 -> nil : :vlax-true\"
\"183 SetCellBackgroundColorNone 2 nil -> E : :vlax-true\" \"186 SetGridVisibility 0 0 -> E : :vlax-true\"
\"189 SetGridVisibility 0 3 -> nil : :vlax-false\" \"192 SetGridVisibility 0 1.4000 -> nil : :vlax-false\"
\"195 SetGridVisibility 0 nil -> E : :vlax-true\" \"198 SetGridVisibility 1 0 -> E : :vlax-true\"
\"201 SetGridVisibility 1 3 -> nil : :vlax-false\" \"204 SetGridVisibility 1 1.4000 -> nil : :vlax-false\"
\"207 SetGridVisibility 1 nil -> E : :vlax-true\" \"210 SetSubSelection 0 0 -> nil : (0 2 0 2 )\"
\"213 SetSubSelection 0 4 -> nil : (2 4 0 1 )\" \"216 SetSubSelection 0 \\\"a\\\" -> E : (1 2 0 1 )\"
\"219 InsertRowsAndInherit 0 -1 -> nil : (5 3 3 )\" \"222 InsertRowsAndInherit 0 3 -> nil : (5 3 3 )\"
\"225 InsertRowsAndInherit 0 \\\"1\\\" -> nil : (5 3 3 )\" \"228 InsertRowsAndInherit 0 :vlax-true -> nil : (5 3 3 )\"
\"231 InsertRowsAndInherit 1 2 -> nil : (5 3 3 )\" \"234 InsertRowsAndInherit 1 1.4000 -> nil : (5 3 3 )\"
\"237 InsertRowsAndInherit 1 nil -> E : (4 3 3 )\" \"240 InsertRowsAndInherit 2 0 -> E : (4 3 3 )\"
\"243 InsertRowsAndInherit 2 4 -> nil : (8 3 3 )\" \"246 InsertRowsAndInherit 2 \\\"a\\\" -> E : (4 3 3 )\"
\"249 InsertColumnsAndInherit 0 -1 -> nil : (4 4 4 )\" \"252 InsertColumnsAndInherit 0 3 -> nil : (4 4 4 )\"
\"255 InsertColumnsAndInherit 0 \\\"1\\\" -> nil : (4 4 4 )\" \"258 InsertColumnsAndInherit 0 :vlax-true -> nil : (4 4 4 )\"
\"261 DeleteCellContent 0 2 -> nil : (4 3 3 )\" \"264 DeleteCellContent 0 1.4000 -> nil : (4 3 3 )\"
\"267 DeleteCellContent 0 nil -> E : (4 3 3 )\" \"270 GetBreakHeight 0 \\\"0\\\" -> 0.0000 : nil\"
\"273 SetBreakHeight 1 -1 -> nil : -1.0000\" \"276 SetBreakHeight 1 2.5000 -> nil : 2.5000\"
\"279 SetBreakHeight 1 nil -> E : 0.0000\"")
    (%more-group-values-give :bricscad-v25 program "\"3 SetTextRotation 2 1 -> nil : 1\" \"6 SetTextRotation 2 4 -> E : 0\" \"9 SetTextRotation 2 \\\"1\\\" -> nil : 1\"
\"12 SetTextRotation 2 :VLAX-TRUE -> nil : 0\" \"15 SetTextRotation 1 0 -> nil : (1 0 0 )\"
\"18 SetTextRotation 1 4 -> E : (0 0 0 )\" \"21 SetTextRotation 1 \\\"a\\\" -> E : (0 0 0 )\"
\"24 SetAutoScale 2 :VLAX-TRUE -> nil : :VLAX-TRUE\" \"27 SetAutoScale 2 0 -> nil : :VLAX-FALSE\"
\"30 SetAutoScale 2 2.5000 -> nil : :VLAX-TRUE\" \"33 SetAutoScale 2 \\\"a\\\" -> E : :VLAX-FALSE\"
\"36 SetCellState 2 -1 -> nil : -5\" \"39 SetCellState 2 2 -> nil : 2\" \"42 SetCellState 2 5 -> nil : 1\"
\"45 SetCellState 2 \\\"a\\\" -> E : 0\" \"48 SetCellState 2 6 -> nil : 2\" \"51 SetCellState 1 -1 -> E : (0 0 0 )\"
\"54 SetCellState 1 3 -> E : (0 0 0 )\" \"57 SetCellState 1 \\\"1\\\" -> nil : (0 1 0 )\"
\"60 SetCellState 1 :VLAX-TRUE -> E : (0 0 0 )\" \"63 SetCellType 2 1 -> nil : 1\" \"66 SetCellType 2 4 -> E : 1\"
\"69 SetCellType 2 \\\"1\\\" -> nil : 1\" \"72 SetCellType 2 :VLAX-TRUE -> nil : 1\"
\"75 SetCellStyle 2 \\\"\\\" -> nil : \\\"\\\"\" \"78 SetCellStyle 2 nil -> E : \\\"\\\"\"
\"81 SetCellStyle 2 \\\"NO-STYLE\\\" -> nil : \\\"\\\"\" \"84 SetCellStyle 0 2 -> nil : \\\"\\\"\"
\"87 SetCellStyle 0 1.4000 -> nil : \\\"_TITLE\\\"\" \"90 SetCellStyle 0 nil -> E : \\\"\\\"\"
\"93 SetCellValue 2 \\\"\\\" -> nil : (v\\\"\\\" \\\"\\\" )\" \"96 SetCellValue 2 nil -> E : (vnil \\\"\\\" )\"
\"100 SetText 0 0 -> nil : \\\"\\\"\" \"103 SetText 0 4 -> E : \\\"\\\"\" \"106 SetText 0 \\\"a\\\" -> E : \\\"\\\"\"
\"109 SetCellFormat 2 \\\"abc\\\" -> nil : \\\"abc\\\"\" \"113 SetCellFormat 2 nil -> E : \\\"\\\"\"
\"146 SetColumnName 0 0 -> nil : \\\"\\\"\" \"149 SetColumnName 0 4 -> nil : \\\"\\\"\"
\"152 SetColumnName 0 \\\"a\\\" -> E : \\\"\\\"\" \"155 SetColumnName 1 \\\"abc\\\" -> nil : \\\"abc\\\"\"
\"159 SetColumnName 1 nil -> E : \\\"\\\"\" \"162 SetBackgroundColorNone 1 :VLAX-FALSE -> nil : :VLAX-TRUE\"
\"165 SetBackgroundColorNone 1 -1 -> nil : :VLAX-TRUE\" \"168 SetBackgroundColorNone 1 0.4000 -> nil : :VLAX-TRUE\"
\"171 SetBackgroundColorNone 1 nil -> E : :VLAX-TRUE\" \"174 SetCellBackgroundColorNone 2 :VLAX-FALSE -> nil : :VLAX-FALSE\"
\"177 SetCellBackgroundColorNone 2 -1 -> nil : :VLAX-TRUE\" \"180 SetCellBackgroundColorNone 2 0.4000 -> nil : :VLAX-TRUE\"
\"183 SetCellBackgroundColorNone 2 nil -> E : :VLAX-TRUE\" \"186 SetGridVisibility 0 0 -> nil : :VLAX-FALSE\"
\"189 SetGridVisibility 0 3 -> nil : :VLAX-TRUE\" \"192 SetGridVisibility 0 1.4000 -> nil : :VLAX-TRUE\"
\"195 SetGridVisibility 0 nil -> E : :VLAX-FALSE\" \"198 SetGridVisibility 1 0 -> nil : :VLAX-FALSE\"
\"201 SetGridVisibility 1 3 -> nil : :VLAX-TRUE\" \"204 SetGridVisibility 1 1.4000 -> nil : :VLAX-TRUE\"
\"207 SetGridVisibility 1 nil -> E : :VLAX-FALSE\" \"210 SetSubSelection 0 0 -> nil : (0 2 0 2 )\"
\"213 SetSubSelection 0 4 -> nil : (2 4 0 1 )\" \"216 SetSubSelection 0 \\\"a\\\" -> E : (-1 -1 -1 -1 )\"
\"219 InsertRowsAndInherit 0 -1 -> nil : (5 3 3 )\" \"222 InsertRowsAndInherit 0 3 -> nil : (5 3 3 )\"
\"225 InsertRowsAndInherit 0 \\\"1\\\" -> nil : (5 3 3 )\" \"228 InsertRowsAndInherit 0 :VLAX-TRUE -> nil : (5 3 3 )\"
\"231 InsertRowsAndInherit 1 2 -> nil : (5 3 3 )\" \"234 InsertRowsAndInherit 1 1.4000 -> nil : (5 3 3 )\"
\"237 InsertRowsAndInherit 1 nil -> E : (4 3 3 )\" \"240 InsertRowsAndInherit 2 0 -> E : (4 3 3 )\"
\"243 InsertRowsAndInherit 2 4 -> nil : (8 3 3 )\" \"246 InsertRowsAndInherit 2 \\\"a\\\" -> E : (4 3 3 )\"
\"249 InsertColumnsAndInherit 0 -1 -> nil : (4 4 3 )\" \"252 InsertColumnsAndInherit 0 3 -> nil : (4 4 3 )\"
\"255 InsertColumnsAndInherit 0 \\\"1\\\" -> nil : (4 4 4 )\" \"258 InsertColumnsAndInherit 0 :VLAX-TRUE -> nil : (4 4 3 )\"
\"261 DeleteCellContent 0 2 -> nil : (4 3 3 )\" \"264 DeleteCellContent 0 1.4000 -> nil : (4 3 3 )\"
\"267 DeleteCellContent 0 nil -> E : (4 3 3 )\" \"271 SetBreakHeight 1 5 -> nil : 5.0000\"
\"274 SetBreakHeight 1 -1.5000 -> nil : -1.5000\" \"277 SetBreakHeight 1 \\\"3\\\" -> nil : 3.0000\"
\"280 SetBreakHeight 1 :VLAX-TRUE -> nil : -1.0000\"")))

(test odd-arguments-of-contents-and-lines
  (let ((program "(defun oq-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(defun oq-p (oqp-x / oqp-s) (cond ((null oqp-x) \"nil\") ((= 'REAL (type oqp-x)) (rtos oqp-x 2 4))
  ((= 'VARIANT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-variant-value (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<variant>\" (strcat \"v\" (oq-p oqp-s))))
  ((= 'SAFEARRAY (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vlax-safearray->list (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<empty>\" (oq-p oqp-s)))
  ((= 'VLA-OBJECT (type oqp-x)) (setq oqp-s (vl-catch-all-apply 'vla-get-objectname (list oqp-x))) (if (vl-catch-all-error-p oqp-s) \"<object>\" (strcat \"<\" oqp-s \">\")))
  ((= 'ENAME (type oqp-x)) \"<ename>\")
  ((= 'LIST (type oqp-x)) (setq oqp-s \"(\") (while (and oqp-x (listp oqp-x)) (setq oqp-s (strcat oqp-s (oq-p (car oqp-x)) \" \") oqp-x (cdr oqp-x)))
    (if oqp-x (strcat oqp-s \". \" (oq-p oqp-x) \")\") (strcat oqp-s \")\")))
  (T (vl-prin1-to-string oqp-x))))
(defun oq-try (oqt-form / oqt-r) (setq oqt-r (vl-catch-all-apply 'eval (list oqt-form))) (if (vl-catch-all-error-p oqt-r) \"E\" (oq-p oqt-r)))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(setq oq-doc (vla-get-activedocument (vlax-get-acad-object)) oq-ms (vla-get-modelspace oq-doc) oq-n 0)
(defun oq-pt (oqa-x oqa-y oqa-z) (vlax-3d-point (list oqa-x oqa-y oqa-z)))
(defun oq-da (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbdouble (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-oa (oqa-l) (vlax-safearray-fill (vlax-make-safearray vlax-vbobject (cons 0 (1- (length oqa-l)))) oqa-l))
(defun oq-sq (oqa-x oqa-d / oqa-p) (setq oqa-p (vla-addlightweightpolyline oq-ms (oq-da (list oqa-x oqa-x (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d) (+ oqa-x oqa-d) oqa-x (+ oqa-x oqa-d))))) (vla-put-closed oqa-p :vlax-true) oqa-p)
(setq oq-index (list -1 0 1 2 99 0.4 0.6 1.4 \"0\" \"1\" \"a\" \"\" nil T :vlax-true)
      oq-sgn (list -1 0 1 2 3 4 5 1.4 \"1\" \"a\" nil :vlax-true)
      oq-bool (list :vlax-true :vlax-false 1 0 -1 5 2.5 0.4 \"true\" \"a\" nil T)
      oq-point (list (oq-pt 7.0 8.0 9.0) (oq-pt 0.0 0.0 0.0) (oq-da '(1.0 2.0)) (oq-da '(1.0 2.0 3.0 4.0)) 5.0 \"a\" '(7.0 8.0 9.0) nil)
      oq-num (list 5 0 -1 -1.5 0.0 2.5 \"3\" \"a\" nil :vlax-true))
(defun oq-run (oqr-make oqr-method oqr-args oqr-place oqr-values oqr-look / oqr-v oqr-a oqr-r oqr-i)
  (foreach oqr-v oqr-values
    (setq oq-made nil oqr-r (vl-catch-all-apply 'eval (list oqr-make)))
    (if (vl-catch-all-error-p oqr-r) (oq-out (strcat \"not made: \" oqr-method))
      (progn
        (setq oqr-i -1 oqr-a (mapcar '(lambda (oqr-x) (setq oqr-i (1+ oqr-i)) (if (= oqr-i oqr-place) oqr-v (eval oqr-x))) oqr-args)
              oqr-r (vl-catch-all-apply 'vlax-invoke-method (cons oq-o (cons oqr-method oqr-a))))
        (oq-out (strcat (itoa (setq oq-n (1+ oq-n))) \" \" oqr-method \" \" (itoa oqr-place) \" \" (oq-p oqr-v) \" -> \" (if (vl-catch-all-error-p oqr-r) \"E\" (oq-p oqr-r)) \" : \" (oq-try oqr-look)))))
    (foreach oqr-x (append oq-made (if (= \"AddRegion\" oqr-method) nil (list oq-o))) (vl-catch-all-apply 'vla-delete (list oqr-x)))))
(setq oq-table '(setq oq-o (vla-addtable oq-ms (oq-pt 0.0 0.0 0.0) 4 3 50.0 100.0))
      oq-cell (list -1 0 2 3 4 1.4 \"1\" \"a\" nil :vlax-true)
      oq-text (list \"abc\" \"\" 5 2.5 nil :vlax-true))
(defun oq-get (oqg-m oqg-a / oqg-r) (setq oqg-r (vl-catch-all-apply 'vlax-invoke-method (cons oq-o (cons oqg-m oqg-a)))) (if (vl-catch-all-error-p oqg-r) \"E\" oqg-r))
(defun oq-merged ( / oqm-r oqm-c oqm-s) (setq oqm-s \"\" oqm-r 0) (repeat (vla-get-rows oq-o) (setq oqm-c 0) (repeat (vla-get-columns oq-o) (setq oqm-s (strcat oqm-s (oq-p (oq-get \"IsMergedCell\" (list oqm-r oqm-c 'oq-a 'oq-b 'oq-c 'oq-d))) \" \") oqm-c (1+ oqm-c))) (setq oqm-s (strcat oqm-s \"/\") oqm-r (1+ oqm-r))) (vl-string-translate \":VLAXTRUEFS-\" \"            \" oqm-s))
(defun oq-count ( / oqm-r oqm-c oqm-n) (setq oqm-n 0 oqm-r 0) (repeat (vla-get-rows oq-o) (setq oqm-c 0) (repeat (vla-get-columns oq-o) (if (= :vlax-true (oq-get \"IsMergedCell\" (list oqm-r oqm-c 'oq-a 'oq-b 'oq-c 'oq-d))) (setq oqm-n (1+ oqm-n))) (setq oqm-c (1+ oqm-c))) (setq oqm-r (1+ oqm-r))) (list (vla-get-rows oq-o) (vla-get-columns oq-o) oqm-n))
(setq oq-c9 (list -1 0 1 2 1.4 \"0\" \"a\" nil :vlax-true)
      oq-edge (list -1 0 1 2 3 4 8 16 32 63 64 1.4 \"1\" \"a\" nil :vlax-true))
(foreach oq-m '(\"GetTextString\" \"GetHasFormula\" \"GetFormula\" \"GetAutoScale2\" \"GetFieldId2\" \"GetDataFormat\" \"GetTextHeight2\" \"GetRotation\" \"GetScale\")
 (oq-run oq-table oq-m '(1 1 0) 0 oq-cell nil) (oq-run oq-table oq-m '(1 1 0) 2 oq-c9 nil))
(foreach oq-m '(\"GetContentLayout\" \"GetCellBackgroundColorNone\" \"GetCellAlignment\" \"GetCellTextHeight\" \"GetCellTextStyle\" \"IsMergeAllEnabled\" \"IsEmpty\" \"GetFieldId\")
 (oq-run oq-table oq-m '(1 1) 0 oq-cell nil) (oq-run oq-table oq-m '(1 1) 1 (list -1 3 1.4 \"1\" \"a\") nil))
(foreach oq-m '(\"GetGridLineWeight2\" \"GetGridVisibility2\" \"GetGridLineStyle\" \"GetGridDoubleLineSpacing\" \"GetMargin\" \"GetOverride\" \"GetCellGridVisibility\" \"GetCellGridLineWeight\")
 (oq-run oq-table oq-m '(1 1 1) 0 oq-cell nil) (oq-run oq-table oq-m '(1 1 1) 2 oq-edge nil))
(oq-run oq-table \"SetTextString\" '(1 1 0 \"x\") 2 oq-c9 '(oq-get \"GetText\" '(1 1)))
(oq-run oq-table \"SetTextString\" '(1 1 0 \"x\") 3 oq-text '(oq-get \"GetText\" '(1 1)))
(oq-run oq-table \"SetTextString\" '(1 1 0 \"x\") 0 oq-cell '(oq-get \"GetText\" '(1 1)))
(oq-run oq-table \"SetCellValueFromText\" '(1 1 \"12\" 0) 2 oq-text '(oq-get \"GetText\" '(1 1)))
(oq-run oq-table \"SetCellValueFromText\" '(1 1 \"12\" 0) 3 oq-sgn '(oq-get \"GetText\" '(1 1)))
(oq-run oq-table \"SetFormula\" '(1 1 0 \"=1+2\") 2 oq-c9 '(oq-get \"GetText\" '(1 1)))
(oq-run oq-table \"CreateContent\" '(1 1 0) 0 oq-cell nil)
(oq-run oq-table \"CreateContent\" '(1 1 0) 2 oq-c9 nil)
(oq-run oq-table \"MoveContent\" '(1 1 0 0) 2 oq-c9 nil)
(oq-run oq-table \"SetAutoScale2\" '(1 1 0 :vlax-true) 3 oq-bool '(oq-get \"GetAutoScale2\" '(1 1 0)))
(oq-run oq-table \"SetContentLayout\" '(1 1 1) 2 (append oq-sgn (list 99)) '(oq-get \"GetContentLayout\" '(1 1)))
(oq-run oq-table \"SetContentLayout\" '(1 1 1) 0 oq-cell '(oq-get \"GetContentLayout\" '(1 1)))
(oq-run oq-table \"SetMargin\" '(1 1 1 0.5) 2 oq-edge '(list (oq-get \"GetMargin\" '(1 1 1)) (oq-get \"GetMargin\" '(1 1 2)) (oq-get \"GetMargin\" '(1 1 4)) (oq-get \"GetMargin\" '(1 1 8))))
(oq-run oq-table \"SetMargin\" '(1 1 1 0.5) 3 oq-num '(oq-get \"GetMargin\" '(1 1 1)))
(oq-run oq-table \"SetGridLineWeight2\" '(1 1 1 50) 2 oq-edge '(oq-get \"GetGridLineWeight2\" '(1 1 1)))
(oq-run oq-table \"SetGridLineWeight2\" '(1 1 1 50) 3 (list -3 -2 -1 0 9 10 25 211 212 50.4 \"50\" \"a\" nil) '(oq-get \"GetGridLineWeight2\" '(1 1 1)))
(oq-run oq-table \"SetGridVisibility2\" '(1 1 1 :vlax-false) 3 oq-bool '(oq-get \"GetGridVisibility2\" '(1 1 1)))
(oq-run oq-table \"SetGridLineStyle\" '(1 1 1 2) 3 (append oq-sgn (list 99)) '(oq-get \"GetGridLineStyle\" '(1 1 1)))
(oq-run oq-table \"SetGridDoubleLineSpacing\" '(1 1 1 0.5) 3 oq-num '(oq-get \"GetGridDoubleLineSpacing\" '(1 1 1)))
(oq-run oq-table \"SetOverride\" '(1 1 0 1) 2 oq-c9 '(oq-get \"GetOverride\" '(1 1 0)))
(oq-run oq-table \"SetOverride\" '(1 1 0 1) 3 (append oq-sgn (list 99)) '(oq-get \"GetOverride\" '(1 1 0)))
(oq-run oq-table \"EnableMergeAll\" '(1 1 :vlax-true) 2 oq-bool '(oq-get \"IsMergeAllEnabled\" '(1 1)))
(oq-run oq-table \"SetCellTextHeight\" '(1 1 0.5) 2 oq-num '(oq-get \"GetCellTextHeight\" '(1 1)))
(oq-run oq-table \"SetTextHeight2\" '(1 1 0 0.5) 3 oq-num '(oq-get \"GetCellTextHeight\" '(1 1)))
(oq-run oq-table \"SetTextHeight2\" '(1 1 0 0.5) 2 oq-c9 '(oq-get \"GetCellTextHeight\" '(1 1)))
(oq-run oq-table \"SetCellTextStyle\" '(1 1 \"Standard\") 2 (append oq-text (list \"STANDARD\" \"NO-STYLE\")) '(oq-get \"GetCellTextStyle\" '(1 1)))
(oq-run oq-table \"RemoveAllOverrides\" '(1 1) 0 oq-cell '(oq-count))
(oq-run oq-table \"ClearTableStyleOverrides\" '(0) 0 oq-sgn '(oq-count))
(oq-run oq-table \"RecomputeTableBlock\" '(:vlax-true) 0 oq-bool '(oq-count))"))
    (%more-group-values-give :autocad-2022 program "\"3 GetTextString 0 2 -> \\\"\\\" : nil\" \"6 GetTextString 0 1.4000 -> \\\"\\\" : nil\" \"9 GetTextString 0 nil -> E : nil\"
\"12 GetTextString 2 0 -> \\\"\\\" : nil\" \"15 GetTextString 2 1.4000 -> \\\"\\\" : nil\"
\"18 GetTextString 2 nil -> E : nil\" \"21 GetHasFormula 0 0 -> :vlax-false : nil\"
\"24 GetHasFormula 0 4 -> :vlax-false : nil\" \"27 GetHasFormula 0 \\\"a\\\" -> E : nil\"
\"30 GetHasFormula 2 -1 -> :vlax-false : nil\" \"33 GetHasFormula 2 2 -> :vlax-false : nil\"
\"36 GetHasFormula 2 \\\"a\\\" -> E : nil\" \"39 GetFormula 0 -1 -> \\\"\\\" : nil\" \"42 GetFormula 0 3 -> \\\"\\\" : nil\"
\"45 GetFormula 0 \\\"1\\\" -> \\\"\\\" : nil\" \"48 GetFormula 0 :vlax-true -> \\\"\\\" : nil\"
\"51 GetFormula 2 1 -> \\\"\\\" : nil\" \"54 GetFormula 2 \\\"0\\\" -> \\\"\\\" : nil\"
\"57 GetFormula 2 :vlax-true -> \\\"\\\" : nil\" \"60 GetAutoScale2 0 2 -> :vlax-false : nil\"
\"63 GetAutoScale2 0 1.4000 -> :vlax-false : nil\" \"66 GetAutoScale2 0 nil -> E : nil\"
\"69 GetAutoScale2 2 0 -> :vlax-false : nil\" \"72 GetAutoScale2 2 1.4000 -> :vlax-false : nil\"
\"75 GetAutoScale2 2 nil -> E : nil\" \"78 GetFieldId2 0 0 -> 0 : nil\" \"81 GetFieldId2 0 4 -> 0 : nil\"
\"84 GetFieldId2 0 \\\"a\\\" -> E : nil\" \"87 GetFieldId2 2 -1 -> 0 : nil\" \"90 GetFieldId2 2 2 -> 0 : nil\"
\"93 GetFieldId2 2 \\\"a\\\" -> E : nil\" \"96 GetDataFormat 0 -1 -> \\\"\\\" : nil\"
\"99 GetDataFormat 0 3 -> \\\"\\\" : nil\" \"102 GetDataFormat 0 \\\"1\\\" -> \\\"\\\" : nil\"
\"105 GetDataFormat 0 :vlax-true -> \\\"\\\" : nil\" \"108 GetDataFormat 2 1 -> \\\"\\\" : nil\"
\"111 GetDataFormat 2 \\\"0\\\" -> \\\"\\\" : nil\" \"114 GetDataFormat 2 :vlax-true -> \\\"\\\" : nil\"
\"122 GetTextHeight2 0 \\\"a\\\" -> E : nil\" \"131 GetTextHeight2 2 \\\"a\\\" -> E : nil\"
\"135 GetRotation 0 0 -> 0.0000 : nil\" \"138 GetRotation 0 4 -> 0.0000 : nil\" \"141 GetRotation 0 \\\"a\\\" -> E : nil\"
\"144 GetRotation 2 -1 -> 0.0000 : nil\" \"147 GetRotation 2 2 -> 0.0000 : nil\" \"150 GetRotation 2 \\\"a\\\" -> E : nil\"
\"153 GetScale 0 -1 -> 1.0000 : nil\" \"156 GetScale 0 3 -> 1.0000 : nil\" \"159 GetScale 0 \\\"1\\\" -> 1.0000 : nil\"
\"162 GetScale 0 :vlax-true -> 1.0000 : nil\" \"165 GetScale 2 1 -> 1.0000 : nil\"
\"168 GetScale 2 \\\"0\\\" -> 1.0000 : nil\" \"171 GetScale 2 :vlax-true -> 1.0000 : nil\"
\"174 GetContentLayout 0 2 -> 1 : nil\" \"177 GetContentLayout 0 1.4000 -> 1 : nil\" \"180 GetContentLayout 0 nil -> E : nil\"
\"183 GetContentLayout 1 3 -> 1 : nil\" \"186 GetContentLayout 1 \\\"a\\\" -> E : nil\"
\"189 GetCellBackgroundColorNone 0 2 -> :vlax-true : nil\" \"192 GetCellBackgroundColorNone 0 1.4000 -> :vlax-true : nil\"
\"195 GetCellBackgroundColorNone 0 nil -> E : nil\" \"198 GetCellBackgroundColorNone 1 3 -> :vlax-true : nil\"
\"201 GetCellBackgroundColorNone 1 \\\"a\\\" -> E : nil\" \"204 GetCellAlignment 0 2 -> 2 : nil\"
\"207 GetCellAlignment 0 1.4000 -> 5 : nil\" \"210 GetCellAlignment 0 nil -> E : nil\" \"213 GetCellAlignment 1 3 -> 1 : nil\"
\"216 GetCellAlignment 1 \\\"a\\\" -> E : nil\" \"224 GetCellTextHeight 0 \\\"a\\\" -> E : nil\"
\"228 GetCellTextHeight 1 3 -> 0.1800 : nil\" \"233 GetCellTextStyle 0 0 -> \\\"Standard\\\" : nil\"
\"236 GetCellTextStyle 0 4 -> \\\"\\\" : nil\" \"239 GetCellTextStyle 0 \\\"a\\\" -> E : nil\"
\"242 GetCellTextStyle 1 -1 -> \\\"Standard\\\" : nil\" \"245 GetCellTextStyle 1 \\\"1\\\" -> \\\"Standard\\\" : nil\"
\"248 IsMergeAllEnabled 0 0 -> :vlax-true : nil\" \"251 IsMergeAllEnabled 0 4 -> :vlax-false : nil\"
\"254 IsMergeAllEnabled 0 \\\"a\\\" -> E : nil\" \"257 IsMergeAllEnabled 1 -1 -> :vlax-false : nil\"
\"260 IsMergeAllEnabled 1 \\\"1\\\" -> :vlax-false : nil\" \"263 IsEmpty 0 0 -> :vlax-true : nil\"
\"266 IsEmpty 0 4 -> :vlax-true : nil\" \"269 IsEmpty 0 \\\"a\\\" -> E : nil\" \"272 IsEmpty 1 -1 -> :vlax-true : nil\"
\"275 IsEmpty 1 \\\"1\\\" -> :vlax-true : nil\" \"278 GetFieldId 0 0 -> 0 : nil\" \"281 GetFieldId 0 4 -> 0 : nil\"
\"284 GetFieldId 0 \\\"a\\\" -> E : nil\" \"287 GetFieldId 1 -1 -> 0 : nil\" \"290 GetFieldId 1 \\\"1\\\" -> 0 : nil\"
\"293 GetGridLineWeight2 0 0 -> -2 : nil\" \"296 GetGridLineWeight2 0 4 -> -2 : nil\"
\"299 GetGridLineWeight2 0 \\\"a\\\" -> E : nil\" \"302 GetGridLineWeight2 2 -1 -> E : nil\"
\"305 GetGridLineWeight2 2 2 -> -2 : nil\" \"308 GetGridLineWeight2 2 8 -> -2 : nil\"
\"311 GetGridLineWeight2 2 63 -> E : nil\" \"314 GetGridLineWeight2 2 \\\"1\\\" -> -2 : nil\"
\"317 GetGridLineWeight2 2 :vlax-true -> E : nil\" \"320 GetGridVisibility2 0 2 -> :vlax-false : nil\"
\"323 GetGridVisibility2 0 1.4000 -> :vlax-false : nil\" \"326 GetGridVisibility2 0 nil -> E : nil\"
\"329 GetGridVisibility2 2 0 -> E : nil\" \"332 GetGridVisibility2 2 3 -> E : nil\"
\"335 GetGridVisibility2 2 16 -> :vlax-false : nil\" \"338 GetGridVisibility2 2 64 -> E : nil\"
\"341 GetGridVisibility2 2 \\\"a\\\" -> E : nil\" \"344 GetGridLineStyle 0 -1 -> 1 : nil\"
\"347 GetGridLineStyle 0 3 -> 1 : nil\" \"350 GetGridLineStyle 0 \\\"1\\\" -> 1 : nil\"
\"353 GetGridLineStyle 0 :vlax-true -> 1 : nil\" \"356 GetGridLineStyle 2 1 -> 1 : nil\"
\"359 GetGridLineStyle 2 4 -> 1 : nil\" \"362 GetGridLineStyle 2 32 -> 1 : nil\" \"365 GetGridLineStyle 2 1.4000 -> 1 : nil\"
\"368 GetGridLineStyle 2 nil -> E : nil\" \"371 GetGridDoubleLineSpacing 0 0 -> -2.0000 : nil\"
\"374 GetGridDoubleLineSpacing 0 4 -> -2.0000 : nil\" \"377 GetGridDoubleLineSpacing 0 \\\"a\\\" -> E : nil\"
\"380 GetGridDoubleLineSpacing 2 -1 -> E : nil\" \"383 GetGridDoubleLineSpacing 2 2 -> -2.0000 : nil\"
\"386 GetGridDoubleLineSpacing 2 8 -> -2.0000 : nil\" \"389 GetGridDoubleLineSpacing 2 63 -> E : nil\"
\"392 GetGridDoubleLineSpacing 2 \\\"1\\\" -> -2.0000 : nil\" \"395 GetGridDoubleLineSpacing 2 :vlax-true -> E : nil\"
\"403 GetMargin 0 \\\"a\\\" -> E : nil\" \"419 GetMargin 2 \\\"a\\\" -> E : nil\" \"423 GetOverride 0 0 -> 0 : nil\"
\"426 GetOverride 0 4 -> 0 : nil\" \"429 GetOverride 0 \\\"a\\\" -> E : nil\" \"432 GetOverride 2 -1 -> 0 : nil\"
\"435 GetOverride 2 2 -> 0 : nil\" \"438 GetOverride 2 8 -> 0 : nil\" \"441 GetOverride 2 63 -> 0 : nil\"
\"444 GetOverride 2 \\\"1\\\" -> 0 : nil\" \"447 GetOverride 2 :vlax-true -> 0 : nil\"
\"450 GetCellGridVisibility 0 2 -> :vlax-true : nil\" \"453 GetCellGridVisibility 0 1.4000 -> :vlax-true : nil\"
\"456 GetCellGridVisibility 0 nil -> E : nil\" \"459 GetCellGridVisibility 2 0 -> :vlax-true : nil\"
\"462 GetCellGridVisibility 2 3 -> :vlax-true : nil\" \"465 GetCellGridVisibility 2 16 -> :vlax-true : nil\"
\"468 GetCellGridVisibility 2 64 -> :vlax-true : nil\" \"471 GetCellGridVisibility 2 \\\"a\\\" -> E : nil\"
\"474 GetCellGridLineWeight 0 -1 -> -2 : nil\" \"477 GetCellGridLineWeight 0 3 -> -2 : nil\"
\"480 GetCellGridLineWeight 0 \\\"1\\\" -> -2 : nil\" \"483 GetCellGridLineWeight 0 :vlax-true -> -2 : nil\"
\"486 GetCellGridLineWeight 2 1 -> -2 : nil\" \"489 GetCellGridLineWeight 2 4 -> -2 : nil\"
\"492 GetCellGridLineWeight 2 32 -> -2 : nil\" \"495 GetCellGridLineWeight 2 1.4000 -> -2 : nil\"
\"498 GetCellGridLineWeight 2 nil -> E : nil\" \"501 SetTextString 2 0 -> nil : \\\"x\\\"\"
\"504 SetTextString 2 1.4000 -> nil : \\\"x\\\"\" \"507 SetTextString 2 nil -> E : \\\"\\\"\"
\"510 SetTextString 3 \\\"\\\" -> nil : \\\"\\\"\" \"514 SetTextString 3 :vlax-true -> nil : \\\"-1\\\"\"
\"517 SetTextString 0 2 -> nil : \\\"\\\"\" \"520 SetTextString 0 1.4000 -> nil : \\\"x\\\"\"
\"523 SetTextString 0 nil -> E : \\\"\\\"\" \"526 SetCellValueFromText 2 \\\"\\\" -> nil : \\\"\\\"\"
\"530 SetCellValueFromText 2 :vlax-true -> nil : \\\"-1\\\"\" \"533 SetCellValueFromText 3 1 -> nil : \\\"12\\\"\"
\"536 SetCellValueFromText 3 4 -> nil : \\\"12\\\"\" \"539 SetCellValueFromText 3 \\\"1\\\" -> nil : \\\"12\\\"\"
\"542 SetCellValueFromText 3 :vlax-true -> nil : \\\"12\\\"\" \"552 CreateContent 0 -1 -> -1 : nil\"
\"555 CreateContent 0 3 -> 0 : nil\" \"558 CreateContent 0 \\\"1\\\" -> 0 : nil\"
\"561 CreateContent 0 :vlax-true -> -1 : nil\" \"564 CreateContent 2 1 -> 0 : nil\"
\"567 CreateContent 2 \\\"0\\\" -> 0 : nil\" \"570 CreateContent 2 :vlax-true -> 0 : nil\" \"573 MoveContent 2 1 -> E : nil\"
\"576 MoveContent 2 \\\"0\\\" -> E : nil\" \"579 MoveContent 2 :vlax-true -> E : nil\"
\"582 SetAutoScale2 3 1 -> nil : :vlax-false\" \"585 SetAutoScale2 3 5 -> nil : :vlax-false\"
\"588 SetAutoScale2 3 \\\"true\\\" -> nil : :vlax-false\" \"591 SetAutoScale2 3 T -> nil : :vlax-false\"
\"594 SetContentLayout 2 1 -> nil : 1\" \"597 SetContentLayout 2 4 -> nil : 4\"
\"600 SetContentLayout 2 \\\"1\\\" -> nil : 1\" \"603 SetContentLayout 2 :vlax-true -> nil : -1\"
\"606 SetContentLayout 0 0 -> nil : 1\" \"609 SetContentLayout 0 4 -> E : 1\" \"612 SetContentLayout 0 \\\"a\\\" -> E : 1\"
\"615 SetMargin 2 -1 -> nil : (0.5000 0.5000 0.5000 0.5000 )\" \"631 SetMargin 3 5 -> nil : 5.0000\"
\"634 SetMargin 3 -1.5000 -> nil : -1.5000\" \"637 SetMargin 3 \\\"3\\\" -> nil : 3.0000\"
\"642 SetGridLineWeight2 2 0 -> nil : -2\" \"645 SetGridLineWeight2 2 3 -> nil : 50\"
\"648 SetGridLineWeight2 2 16 -> nil : -2\" \"651 SetGridLineWeight2 2 64 -> nil : -2\"
\"654 SetGridLineWeight2 2 \\\"a\\\" -> E : -2\" \"657 SetGridLineWeight2 3 -3 -> nil : -3\"
\"660 SetGridLineWeight2 3 0 -> nil : 0\" \"663 SetGridLineWeight2 3 25 -> nil : 25\"
\"666 SetGridLineWeight2 3 50.4000 -> nil : 50\" \"669 SetGridLineWeight2 3 nil -> E : -2\"
\"672 SetGridVisibility2 3 1 -> nil : :vlax-false\" \"675 SetGridVisibility2 3 5 -> nil : :vlax-false\"
\"678 SetGridVisibility2 3 \\\"true\\\" -> nil : :vlax-false\" \"681 SetGridVisibility2 3 T -> nil : :vlax-false\"
\"684 SetGridLineStyle 3 1 -> nil : 1\" \"687 SetGridLineStyle 3 4 -> nil : 4\"
\"690 SetGridLineStyle 3 \\\"1\\\" -> nil : 1\" \"693 SetGridLineStyle 3 :vlax-true -> nil : -1\"
\"696 SetGridDoubleLineSpacing 3 0 -> nil : -2.0000\" \"699 SetGridDoubleLineSpacing 3 0.0000 -> nil : -2.0000\"
\"702 SetGridDoubleLineSpacing 3 \\\"a\\\" -> E : -2.0000\" \"706 SetOverride 2 0 -> nil : 1\"
\"709 SetOverride 2 1.4000 -> nil : 1\" \"712 SetOverride 2 nil -> E : 0\" \"716 SetOverride 3 1 -> nil : 1\"
\"719 SetOverride 3 4 -> nil : 4\" \"722 SetOverride 3 \\\"1\\\" -> nil : 1\" \"725 SetOverride 3 :vlax-true -> nil : -1\"
\"728 EnableMergeAll 2 :vlax-false -> nil : :vlax-false\" \"731 EnableMergeAll 2 -1 -> nil : :vlax-true\"
\"734 EnableMergeAll 2 0.4000 -> nil : :vlax-true\" \"737 EnableMergeAll 2 nil -> E : :vlax-false\"
\"744 SetCellTextHeight 2 2.5000 -> nil : 2.5000\" \"754 SetTextHeight2 3 2.5000 -> nil : 2.5000\"
\"760 SetTextHeight2 2 0 -> nil : 0.5000\" \"763 SetTextHeight2 2 1.4000 -> nil : 0.5000\"
\"768 SetCellTextStyle 2 \\\"abc\\\" -> E : \\\"Standard\\\"\" \"771 SetCellTextStyle 2 2.5000 -> E : \\\"Standard\\\"\"
\"774 SetCellTextStyle 2 \\\"STANDARD\\\" -> nil : \\\"Standard\\\"\" \"777 RemoveAllOverrides 0 0 -> nil : (4 3 3 )\"
\"780 RemoveAllOverrides 0 4 -> E : (4 3 3 )\" \"783 RemoveAllOverrides 0 \\\"a\\\" -> E : (4 3 3 )\"
\"786 ClearTableStyleOverrides 0 -1 -> nil : (4 3 3 )\" \"789 ClearTableStyleOverrides 0 2 -> nil : (4 3 3 )\"
\"792 ClearTableStyleOverrides 0 5 -> nil : (4 3 3 )\" \"795 ClearTableStyleOverrides 0 \\\"a\\\" -> E : (4 3 3 )\"
\"798 RecomputeTableBlock 0 :vlax-true -> nil : (4 3 3 )\" \"801 RecomputeTableBlock 0 0 -> nil : (4 3 3 )\"
\"804 RecomputeTableBlock 0 2.5000 -> nil : (4 3 3 )\" \"807 RecomputeTableBlock 0 \\\"a\\\" -> E : (4 3 3 )\"")
    (%more-group-values-give :bricscad-v25 program "\"3 GetTextString 0 2 -> \\\"\\\" : nil\" \"6 GetTextString 0 1.4000 -> \\\"\\\" : nil\" \"9 GetTextString 0 nil -> E : nil\"
\"12 GetTextString 2 0 -> \\\"\\\" : nil\" \"15 GetTextString 2 1.4000 -> \\\"\\\" : nil\"
\"18 GetTextString 2 nil -> E : nil\" \"21 GetHasFormula 0 0 -> :VLAX-FALSE : nil\"
\"24 GetHasFormula 0 4 -> :VLAX-FALSE : nil\" \"27 GetHasFormula 0 \\\"a\\\" -> E : nil\"
\"30 GetHasFormula 2 -1 -> :VLAX-FALSE : nil\" \"33 GetHasFormula 2 2 -> :VLAX-FALSE : nil\"
\"36 GetHasFormula 2 \\\"a\\\" -> E : nil\" \"39 GetFormula 0 -1 -> E : nil\" \"42 GetFormula 0 3 -> E : nil\"
\"45 GetFormula 0 \\\"1\\\" -> E : nil\" \"48 GetFormula 0 :VLAX-TRUE -> E : nil\" \"51 GetFormula 2 1 -> E : nil\"
\"54 GetFormula 2 \\\"0\\\" -> E : nil\" \"57 GetFormula 2 :VLAX-TRUE -> E : nil\"
\"60 GetAutoScale2 0 2 -> :VLAX-FALSE : nil\" \"63 GetAutoScale2 0 1.4000 -> :VLAX-FALSE : nil\"
\"66 GetAutoScale2 0 nil -> E : nil\" \"69 GetAutoScale2 2 0 -> :VLAX-FALSE : nil\"
\"72 GetAutoScale2 2 1.4000 -> :VLAX-FALSE : nil\" \"75 GetAutoScale2 2 nil -> E : nil\" \"78 GetFieldId2 0 0 -> 0 : nil\"
\"81 GetFieldId2 0 4 -> 0 : nil\" \"84 GetFieldId2 0 \\\"a\\\" -> E : nil\" \"87 GetFieldId2 2 -1 -> 0 : nil\"
\"90 GetFieldId2 2 2 -> 0 : nil\" \"93 GetFieldId2 2 \\\"a\\\" -> E : nil\" \"96 GetDataFormat 0 -1 -> \\\"\\\" : nil\"
\"99 GetDataFormat 0 3 -> \\\"\\\" : nil\" \"102 GetDataFormat 0 \\\"1\\\" -> \\\"\\\" : nil\"
\"105 GetDataFormat 0 :VLAX-TRUE -> \\\"\\\" : nil\" \"108 GetDataFormat 2 1 -> \\\"\\\" : nil\"
\"111 GetDataFormat 2 \\\"0\\\" -> \\\"\\\" : nil\" \"114 GetDataFormat 2 :VLAX-TRUE -> \\\"\\\" : nil\"
\"122 GetTextHeight2 0 \\\"a\\\" -> E : nil\" \"131 GetTextHeight2 2 \\\"a\\\" -> E : nil\"
\"135 GetRotation 0 0 -> 0.0000 : nil\" \"138 GetRotation 0 4 -> E : nil\" \"141 GetRotation 0 \\\"a\\\" -> E : nil\"
\"144 GetRotation 2 -1 -> 0.0000 : nil\" \"147 GetRotation 2 2 -> 0.0000 : nil\" \"150 GetRotation 2 \\\"a\\\" -> E : nil\"
\"153 GetScale 0 -1 -> 1.0000 : nil\" \"156 GetScale 0 3 -> 1.0000 : nil\" \"159 GetScale 0 \\\"1\\\" -> 1.0000 : nil\"
\"162 GetScale 0 :VLAX-TRUE -> 1.0000 : nil\" \"165 GetScale 2 1 -> 1.0000 : nil\"
\"168 GetScale 2 \\\"0\\\" -> 1.0000 : nil\" \"171 GetScale 2 :VLAX-TRUE -> 1.0000 : nil\"
\"174 GetContentLayout 0 2 -> 1 : nil\" \"177 GetContentLayout 0 1.4000 -> 1 : nil\" \"180 GetContentLayout 0 nil -> E : nil\"
\"183 GetContentLayout 1 3 -> 1 : nil\" \"186 GetContentLayout 1 \\\"a\\\" -> E : nil\"
\"189 GetCellBackgroundColorNone 0 2 -> :VLAX-TRUE : nil\" \"192 GetCellBackgroundColorNone 0 1.4000 -> :VLAX-TRUE : nil\"
\"195 GetCellBackgroundColorNone 0 nil -> E : nil\" \"198 GetCellBackgroundColorNone 1 3 -> E : nil\"
\"201 GetCellBackgroundColorNone 1 \\\"a\\\" -> E : nil\" \"204 GetCellAlignment 0 2 -> 2 : nil\"
\"207 GetCellAlignment 0 1.4000 -> 5 : nil\" \"210 GetCellAlignment 0 nil -> E : nil\" \"213 GetCellAlignment 1 3 -> E : nil\"
\"216 GetCellAlignment 1 \\\"a\\\" -> E : nil\" \"224 GetCellTextHeight 0 \\\"a\\\" -> E : nil\"
\"228 GetCellTextHeight 1 3 -> E : nil\" \"233 GetCellTextStyle 0 0 -> \\\"Standard\\\" : nil\"
\"236 GetCellTextStyle 0 4 -> \\\"\\\" : nil\" \"239 GetCellTextStyle 0 \\\"a\\\" -> E : nil\"
\"242 GetCellTextStyle 1 -1 -> \\\"Standard\\\" : nil\" \"245 GetCellTextStyle 1 \\\"1\\\" -> \\\"Standard\\\" : nil\"
\"248 IsMergeAllEnabled 0 0 -> E : nil\" \"251 IsMergeAllEnabled 0 4 -> E : nil\"
\"254 IsMergeAllEnabled 0 \\\"a\\\" -> E : nil\" \"257 IsMergeAllEnabled 1 -1 -> E : nil\"
\"260 IsMergeAllEnabled 1 \\\"1\\\" -> E : nil\" \"263 IsEmpty 0 0 -> :VLAX-TRUE : nil\" \"266 IsEmpty 0 4 -> E : nil\"
\"269 IsEmpty 0 \\\"a\\\" -> E : nil\" \"272 IsEmpty 1 -1 -> E : nil\" \"275 IsEmpty 1 \\\"1\\\" -> :VLAX-TRUE : nil\"
\"278 GetFieldId 0 0 -> 0 : nil\" \"281 GetFieldId 0 4 -> 0 : nil\" \"284 GetFieldId 0 \\\"a\\\" -> E : nil\"
\"287 GetFieldId 1 -1 -> 0 : nil\" \"290 GetFieldId 1 \\\"1\\\" -> 0 : nil\" \"293 GetGridLineWeight2 0 0 -> -2 : nil\"
\"296 GetGridLineWeight2 0 4 -> E : nil\" \"299 GetGridLineWeight2 0 \\\"a\\\" -> E : nil\"
\"302 GetGridLineWeight2 2 -1 -> E : nil\" \"305 GetGridLineWeight2 2 2 -> -2 : nil\"
\"308 GetGridLineWeight2 2 8 -> -2 : nil\" \"311 GetGridLineWeight2 2 63 -> E : nil\"
\"314 GetGridLineWeight2 2 \\\"1\\\" -> -2 : nil\" \"317 GetGridLineWeight2 2 :VLAX-TRUE -> E : nil\"
\"320 GetGridVisibility2 0 2 -> :VLAX-TRUE : nil\" \"323 GetGridVisibility2 0 1.4000 -> :VLAX-TRUE : nil\"
\"326 GetGridVisibility2 0 nil -> E : nil\" \"329 GetGridVisibility2 2 0 -> E : nil\"
\"332 GetGridVisibility2 2 3 -> E : nil\" \"335 GetGridVisibility2 2 16 -> :VLAX-TRUE : nil\"
\"338 GetGridVisibility2 2 64 -> E : nil\" \"341 GetGridVisibility2 2 \\\"a\\\" -> E : nil\"
\"344 GetGridLineStyle 0 -1 -> 1 : nil\" \"347 GetGridLineStyle 0 3 -> 1 : nil\"
\"350 GetGridLineStyle 0 \\\"1\\\" -> 1 : nil\" \"353 GetGridLineStyle 0 :VLAX-TRUE -> 1 : nil\"
\"356 GetGridLineStyle 2 1 -> 1 : nil\" \"359 GetGridLineStyle 2 4 -> 1 : nil\" \"362 GetGridLineStyle 2 32 -> 1 : nil\"
\"365 GetGridLineStyle 2 1.4000 -> 1 : nil\" \"368 GetGridLineStyle 2 nil -> E : nil\"
\"371 GetGridDoubleLineSpacing 0 0 -> 0.0450 : nil\" \"374 GetGridDoubleLineSpacing 0 4 -> E : nil\"
\"377 GetGridDoubleLineSpacing 0 \\\"a\\\" -> E : nil\" \"380 GetGridDoubleLineSpacing 2 -1 -> E : nil\"
\"383 GetGridDoubleLineSpacing 2 2 -> 0.0450 : nil\" \"386 GetGridDoubleLineSpacing 2 8 -> 0.0450 : nil\"
\"389 GetGridDoubleLineSpacing 2 63 -> E : nil\" \"392 GetGridDoubleLineSpacing 2 \\\"1\\\" -> 0.0450 : nil\"
\"395 GetGridDoubleLineSpacing 2 :VLAX-TRUE -> E : nil\" \"404 GetMargin 0 nil -> E : nil\"
\"410 GetMargin 2 3 -> 0.0000 : nil\" \"419 GetMargin 2 \\\"a\\\" -> E : nil\" \"422 GetOverride 0 -1 -> 0 : nil\"
\"425 GetOverride 0 3 -> 0 : nil\" \"428 GetOverride 0 \\\"1\\\" -> 0 : nil\" \"431 GetOverride 0 :VLAX-TRUE -> 0 : nil\"
\"434 GetOverride 2 1 -> 0 : nil\" \"437 GetOverride 2 4 -> 0 : nil\" \"440 GetOverride 2 32 -> 0 : nil\"
\"443 GetOverride 2 1.4000 -> 0 : nil\" \"446 GetOverride 2 nil -> E : nil\"
\"449 GetCellGridVisibility 0 0 -> :VLAX-FALSE : nil\" \"452 GetCellGridVisibility 0 4 -> E : nil\"
\"455 GetCellGridVisibility 0 \\\"a\\\" -> E : nil\" \"458 GetCellGridVisibility 2 -1 -> E : nil\"
\"461 GetCellGridVisibility 2 2 -> :VLAX-FALSE : nil\" \"464 GetCellGridVisibility 2 8 -> :VLAX-FALSE : nil\"
\"467 GetCellGridVisibility 2 63 -> E : nil\" \"470 GetCellGridVisibility 2 \\\"1\\\" -> :VLAX-FALSE : nil\"
\"473 GetCellGridVisibility 2 :VLAX-TRUE -> E : nil\" \"476 GetCellGridLineWeight 0 2 -> -2 : nil\"
\"479 GetCellGridLineWeight 0 1.4000 -> -2 : nil\" \"482 GetCellGridLineWeight 0 nil -> E : nil\"
\"485 GetCellGridLineWeight 2 0 -> E : nil\" \"488 GetCellGridLineWeight 2 3 -> E : nil\"
\"491 GetCellGridLineWeight 2 16 -> E : nil\" \"494 GetCellGridLineWeight 2 64 -> E : nil\"
\"497 GetCellGridLineWeight 2 \\\"a\\\" -> E : nil\" \"500 SetTextString 2 -1 -> nil : \\\"x\\\"\"
\"503 SetTextString 2 2 -> nil : \\\"x\\\"\" \"506 SetTextString 2 \\\"a\\\" -> E : \\\"\\\"\"
\"509 SetTextString 3 \\\"abc\\\" -> nil : \\\"abc\\\"\" \"513 SetTextString 3 nil -> E : \\\"\\\"\"
\"516 SetTextString 0 0 -> nil : \\\"\\\"\" \"519 SetTextString 0 4 -> E : \\\"\\\"\"
\"522 SetTextString 0 \\\"a\\\" -> E : \\\"\\\"\" \"525 SetCellValueFromText 2 \\\"abc\\\" -> nil : \\\"abc\\\"\"
\"529 SetCellValueFromText 2 nil -> E : \\\"\\\"\" \"532 SetCellValueFromText 3 0 -> nil : \\\"12\\\"\"
\"535 SetCellValueFromText 3 3 -> nil : \\\"12\\\"\" \"538 SetCellValueFromText 3 1.4000 -> nil : \\\"12\\\"\"
\"541 SetCellValueFromText 3 nil -> E : \\\"\\\"\" \"544 SetFormula 2 0 -> nil : \\\"3\\\"\"
\"547 SetFormula 2 1.4000 -> nil : \\\"3\\\"\" \"550 SetFormula 2 nil -> E : \\\"\\\"\" \"553 CreateContent 0 0 -> 0 : nil\"
\"556 CreateContent 0 4 -> E : nil\" \"559 CreateContent 0 \\\"a\\\" -> E : nil\" \"562 CreateContent 2 -1 -> 0 : nil\"
\"565 CreateContent 2 2 -> 0 : nil\" \"568 CreateContent 2 \\\"a\\\" -> E : nil\" \"571 MoveContent 2 -1 -> E : nil\"
\"574 MoveContent 2 2 -> E : nil\" \"577 MoveContent 2 \\\"a\\\" -> E : nil\"
\"580 SetAutoScale2 3 :VLAX-TRUE -> nil : :VLAX-TRUE\" \"583 SetAutoScale2 3 0 -> nil : :VLAX-FALSE\"
\"586 SetAutoScale2 3 2.5000 -> nil : :VLAX-TRUE\" \"589 SetAutoScale2 3 \\\"a\\\" -> E : :VLAX-FALSE\"
\"592 SetContentLayout 2 -1 -> nil : -1\" \"595 SetContentLayout 2 2 -> nil : 2\" \"598 SetContentLayout 2 5 -> nil : 5\"
\"601 SetContentLayout 2 \\\"a\\\" -> E : 1\" \"604 SetContentLayout 2 99 -> nil : 99\"
\"607 SetContentLayout 0 2 -> nil : 1\" \"610 SetContentLayout 0 1.4000 -> nil : 1\" \"613 SetContentLayout 0 nil -> E : 1\"
\"624 SetMargin 2 63 -> nil : (0.5000 0.5000 0.5000 0.5000 )\" \"632 SetMargin 3 0 -> nil : 0.0000\"
\"635 SetMargin 3 0.0000 -> nil : 0.0000\" \"640 SetMargin 3 :VLAX-TRUE -> nil : -1.0000\"
\"643 SetGridLineWeight2 2 1 -> nil : 50\" \"646 SetGridLineWeight2 2 4 -> nil : -2\"
\"649 SetGridLineWeight2 2 32 -> nil : -2\" \"652 SetGridLineWeight2 2 1.4000 -> nil : 50\"
\"655 SetGridLineWeight2 2 nil -> E : -2\" \"658 SetGridLineWeight2 3 -2 -> nil : -2\"
\"661 SetGridLineWeight2 3 9 -> nil : 9\" \"664 SetGridLineWeight2 3 211 -> nil : 211\"
\"667 SetGridLineWeight2 3 \\\"50\\\" -> nil : 50\" \"670 SetGridVisibility2 3 :VLAX-TRUE -> nil : :VLAX-TRUE\"
\"673 SetGridVisibility2 3 0 -> nil : :VLAX-FALSE\" \"676 SetGridVisibility2 3 2.5000 -> nil : :VLAX-TRUE\"
\"679 SetGridVisibility2 3 \\\"a\\\" -> E : :VLAX-TRUE\" \"682 SetGridLineStyle 3 -1 -> nil : -1\"
\"685 SetGridLineStyle 3 2 -> nil : 2\" \"688 SetGridLineStyle 3 5 -> nil : 5\" \"691 SetGridLineStyle 3 \\\"a\\\" -> E : 1\"
\"694 SetGridLineStyle 3 99 -> nil : 99\" \"697 SetGridDoubleLineSpacing 3 -1 -> nil : -1.0000\"
\"700 SetGridDoubleLineSpacing 3 2.5000 -> nil : 2.5000\" \"703 SetGridDoubleLineSpacing 3 nil -> E : 0.0450\"
\"706 SetOverride 2 0 -> nil : 1\" \"709 SetOverride 2 1.4000 -> nil : 1\" \"712 SetOverride 2 nil -> E : 0\"
\"715 SetOverride 3 0 -> nil : 0\" \"718 SetOverride 3 3 -> nil : 3\" \"721 SetOverride 3 1.4000 -> nil : 1\"
\"724 SetOverride 3 nil -> E : 0\" \"727 EnableMergeAll 2 :VLAX-TRUE -> E : \\\"E\\\"\"
\"730 EnableMergeAll 2 0 -> E : \\\"E\\\"\" \"733 EnableMergeAll 2 2.5000 -> E : \\\"E\\\"\"
\"736 EnableMergeAll 2 \\\"a\\\" -> E : \\\"E\\\"\" \"739 SetCellTextHeight 2 5 -> nil : 5.0000\"
\"749 SetTextHeight2 3 5 -> nil : 5.0000\" \"759 SetTextHeight2 2 -1 -> nil : 0.5000\"
\"767 SetTextHeight2 2 :VLAX-TRUE -> nil : 0.5000\" \"770 SetCellTextStyle 2 5 -> E : \\\"Standard\\\"\"
\"773 SetCellTextStyle 2 :VLAX-TRUE -> E : \\\"Standard\\\"\" \"776 RemoveAllOverrides 0 -1 -> nil : (4 3 3 )\"
\"779 RemoveAllOverrides 0 3 -> nil : (4 3 3 )\" \"782 RemoveAllOverrides 0 \\\"1\\\" -> nil : (4 3 3 )\"
\"785 RemoveAllOverrides 0 :VLAX-TRUE -> nil : (4 3 3 )\" \"788 ClearTableStyleOverrides 0 1 -> nil : (4 3 3 )\"
\"791 ClearTableStyleOverrides 0 4 -> nil : (4 3 3 )\" \"794 ClearTableStyleOverrides 0 \\\"1\\\" -> nil : (4 3 3 )\"
\"797 ClearTableStyleOverrides 0 :VLAX-TRUE -> nil : (4 3 3 )\" \"800 RecomputeTableBlock 0 1 -> nil : (4 3 3 )\"
\"803 RecomputeTableBlock 0 5 -> nil : (4 3 3 )\" \"806 RecomputeTableBlock 0 \\\"true\\\" -> nil : (4 3 3 )\"
\"809 RecomputeTableBlock 0 T -> nil : (4 3 3 )\"")))

(test the-clock-and-the-sleep-of-each-product
  "DATE and CDATE change once in a second on AutoCAD; what the functions that sleep take (probe-sleep-functions.lsp, 2027-01-01)."
  (let ((rest "(progn (setq d (getvar \"DATE\") s (* 86400.0 (- d (fix d)))) (< (abs (- s (fix (+ s 0.5)))) 0.0005))"))
    (is (string-equal "T" (%dialect-print :autocad-2022 rest)))
    ;; one of ten instants at least is not a whole second
    (is (string-equal "T" (%dialect-print :bricscad-v25 (format nil "(progn (setq n 0) (repeat 10 (acet-sys-sleep 7) (if (not ~A) (setq n (1+ n)))) (< 0 n))" rest)))))
  (let ((program "(mapcar '(lambda (x) (if (vl-catch-all-error-p (vl-catch-all-apply 'acet-sys-sleep (list x))) \"E\" \"ok\")) '(1 1.5 -1 \"1\"))"))
    (is (string= "(\"ok\" \"E\" \"ok\" \"E\")" (%dialect-print :autocad-2022 program)))
    (is (string= "(\"ok\" \"ok\" \"E\" \"E\")" (%dialect-print :bricscad-v25 program))))
  (is (string-equal "T" (%dialect-print :bricscad-v25 "(vl-catch-all-error-p (vl-catch-all-apply 'sleep '(-1)))"))))
