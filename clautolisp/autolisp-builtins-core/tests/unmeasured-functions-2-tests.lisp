;;;; More functions that no probe had called before: a part of the answers of AutoCAD 2022 and BricsCAD V25, 2027-01-01:
;;;; probe-unmeasured-functions-2.lsp

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(test more-functions-that-no-probe-had-called
  (let ((program "(acet-ui-progress-done)
(defun uf-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(defun uf-p (ufp-x / ufp-s) (cond ((null ufp-x) \"nil\") ((= 'REAL (type ufp-x)) (rtos ufp-x 2 4)) ((= 'ENAME (type ufp-x)) \"<ename>\") ((= 'VLA-OBJECT (type ufp-x)) \"<object>\")
  ((member (type ufp-x) '(SUBR USUBR EXRXSUBR)) \"<function>\")
  ((= 'LIST (type ufp-x)) (setq ufp-s \"(\") (while (and ufp-x (listp ufp-x)) (setq ufp-s (strcat ufp-s (uf-p (car ufp-x)) \" \") ufp-x (cdr ufp-x))) (if ufp-x (strcat ufp-s \". \" (uf-p ufp-x) \")\") (strcat ufp-s \")\")))
  (T (vl-prin1-to-string ufp-x))))
(defun uf-try (uft-form / uft-r) (setq uft-r (vl-catch-all-apply 'eval (list uft-form))) (if (vl-catch-all-error-p uft-r) \"E\" (uf-p uft-r)))
(setq uf-n 0)
(defun uf-do (ufd-form) (uf-out (strcat (itoa (setq uf-n (1+ uf-n))) \" \" (uf-p ufd-form) \" -> \" (uf-try ufd-form))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
(defun uf-there (uft-n) (if (car (atoms-family 1 (list uft-n))) T nil))
(defun uf-all (ufa-f ufa-l) (foreach uf-a ufa-l (uf-do (cons ufa-f uf-a))))
(defun uf-set (ufs-o) (if (= 'PICKSET (type ufs-o)) (strcat \"<set of \" (itoa (sslength ufs-o)) \">\") (uf-p ufs-o)))
(command \"_.LINE\" '(0.0 0.0 0.0) '(5.0 0.0 0.0) \"\") (setq uf-e (entlast))
(foreach uf-f '(acet-sys-control-down acet-sys-shift-down acet-sys-lmouse-down acet-sys-mmouse-down acet-sys-rmouse-down) (uf-all uf-f '(nil (1))))
(uf-all 'acet-sys-keystate '((16) (17) (0) (-1) (300) (16.0) (\"a\") (nil) nil))
(uf-all 'acet-filename-associated-app '((\"no-such-file.zzzq\") (\"\") (5) (nil) nil))
(uf-all 'acet-reg-get '((\"HKEY_CURRENT_USER\\\\Software\\\\NoSuchKeyUF\" \"x\") (\"HKEY_CURRENT_USER\\\\Software\\\\NoSuchKeyUF\") (\"NoSuchRoot\\\\x\" \"y\") (\"\" \"\") (5 \"x\") (nil nil) nil))
(setq uf-l '(a b c d e f g h i))
(foreach uf-f '(vle-nth0 vle-nth1 vle-nth2 vle-nth3 vle-nth4 vle-nth5 vle-nth6 vle-nth7 vle-nth8 vle-nth9) (uf-all uf-f '((uf-l) ('(a . b)) ('(a b . c)) (nil) (5) nil)))
(uf-all 'vl-arx-import '(('no-such-function-uf) (\"no-such-app.arx\") (nil) (5) nil))
(setq uf-p1 '(0.0 0.0 0.0) uf-p2 '(1.0 0.0 0.0) uf-p3 '(1.0 1.0 0.0))
(uf-all 'acet-temp-segment '((uf-p1 uf-p2 uf-p3 1) (uf-p1 uf-p2 uf-p3 0) (uf-p1 uf-p2 uf-p3 nil) (uf-p1 uf-p2 uf-p3) (uf-p1 uf-p2) (5 uf-p2 uf-p3 1) (nil nil nil 1) nil))
(uf-all 'acet-clear-temp-graphics '(nil (1)))
(uf-all 'acet-blink-and-show-object '(((list uf-e 1)) ((list uf-e)) (uf-e) (nil) nil))
(uf-all 'acet-geom-image-bounds '((uf-e) (nil) (5) nil))
(uf-all 'grclear '(nil (1)))
(uf-all 'grarc '((uf-p1 1.0 0.0 1.0) (uf-p1 1.0 0.0 1.0 1) (uf-p1 0.0 0.0 1.0 1) (uf-p1 -1.0 0.0 1.0 1) (uf-p1 1 0 1 1) (uf-p1 1.0 0.0 1.0 1 1) (uf-p1 1.0 0.0) (5 1.0 0.0 1.0 1) (uf-p1 \"a\" 0.0 1.0 1) (nil 1.0 0.0 1.0 1) (uf-p1 1.0 0.0 1.0 nil) (uf-p1 1.0 0.0 1.0 300)))
(uf-all 'grfill '(((list uf-p1 uf-p2 uf-p3) 1) ((list uf-p1 uf-p2) 1) ((list uf-p1) 1) (nil 1) ((list uf-p1 uf-p2 uf-p3)) ((list uf-p1 uf-p2 uf-p3) nil) ((list uf-p1 uf-p2 uf-p3) 300) ((list uf-p1 uf-p2 uf-p3) \"a\") (5 1) ((list 1 2 3) 1)))
(uf-do '(redraw))
(uf-all 'acet-ui-progress '((5)))
(uf-all 'acet-ui-progress-init '((\"UF\" 10) (\"\" 0) (nil 10) (\"UF\" -1) (\"UF\" 2.5) (\"UF\" \"a\") (\"UF\") (5 10) nil))
(uf-all 'acet-ui-progress-safe '((1) (5.5) (-3) (99) (\"UF\") (nil) nil))
(uf-all 'acet-ui-progress '((3) (-4) (\"UF\" 20) (\"UF\") (nil) nil))
(uf-all 'acet-ui-progress-done '(nil (1)))
(uf-all 'acet-ui-progress-done '(nil))
(uf-all 'acet-ui-status '((\"text\" \"title\") (\"text\") (5) (nil) nil))
(uf-do '(acet-ui-status))
(uf-all 'acet-spinner '(nil nil (1)))
(uf-all 'acet-acad-refresh '(nil (1)))"))
    (%more-group-values-give :autocad-2022 program "\"1 (ACET-SYS-CONTROL-DOWN ) -> nil\" \"2 (ACET-SYS-CONTROL-DOWN 1 ) -> E\" \"3 (ACET-SYS-SHIFT-DOWN ) -> nil\"
\"4 (ACET-SYS-SHIFT-DOWN 1 ) -> E\" \"5 (ACET-SYS-LMOUSE-DOWN ) -> nil\" \"6 (ACET-SYS-LMOUSE-DOWN 1 ) -> E\"
\"8 (ACET-SYS-MMOUSE-DOWN 1 ) -> E\" \"10 (ACET-SYS-RMOUSE-DOWN 1 ) -> E\" \"11 (ACET-SYS-KEYSTATE 16 ) -> 0\"
\"12 (ACET-SYS-KEYSTATE 17 ) -> 0\" \"13 (ACET-SYS-KEYSTATE 0 ) -> 0\" \"14 (ACET-SYS-KEYSTATE -1 ) -> 0\"
\"15 (ACET-SYS-KEYSTATE 300 ) -> 0\" \"16 (ACET-SYS-KEYSTATE 16.0000 ) -> E\" \"17 (ACET-SYS-KEYSTATE \\\"a\\\" ) -> E\"
\"18 (ACET-SYS-KEYSTATE nil ) -> E\" \"19 (ACET-SYS-KEYSTATE ) -> E\"
\"20 (ACET-FILENAME-ASSOCIATED-APP \\\"no-such-file.zzzq\\\" ) -> nil\" \"21 (ACET-FILENAME-ASSOCIATED-APP \\\"\\\" ) -> nil\"
\"22 (ACET-FILENAME-ASSOCIATED-APP 5 ) -> E\" \"23 (ACET-FILENAME-ASSOCIATED-APP nil ) -> E\"
\"24 (ACET-FILENAME-ASSOCIATED-APP ) -> E\"
\"25 (ACET-REG-GET \\\"HKEY_CURRENT_USER\\\\\\\\Software\\\\\\\\NoSuchKeyUF\\\" \\\"x\\\" ) -> nil\"
\"26 (ACET-REG-GET \\\"HKEY_CURRENT_USER\\\\\\\\Software\\\\\\\\NoSuchKeyUF\\\" ) -> nil\"
\"27 (ACET-REG-GET \\\"NoSuchRoot\\\\\\\\x\\\" \\\"y\\\" ) -> nil\" \"28 (ACET-REG-GET \\\"\\\" \\\"\\\" ) -> E\"
\"29 (ACET-REG-GET 5 \\\"x\\\" ) -> E\" \"30 (ACET-REG-GET nil nil ) -> E\" \"31 (ACET-REG-GET ) -> E\"
\"35 (VLE-NTH0 nil ) -> E\" \"36 (VLE-NTH0 5 ) -> E\" \"37 (VLE-NTH0 ) -> E\" \"41 (VLE-NTH1 nil ) -> E\"
\"42 (VLE-NTH1 5 ) -> E\" \"43 (VLE-NTH1 ) -> E\" \"47 (VLE-NTH2 nil ) -> E\" \"48 (VLE-NTH2 5 ) -> E\"
\"49 (VLE-NTH2 ) -> E\" \"53 (VLE-NTH3 nil ) -> E\" \"54 (VLE-NTH3 5 ) -> E\" \"55 (VLE-NTH3 ) -> E\"
\"56 (VLE-NTH4 UF-L ) -> E\" \"59 (VLE-NTH4 nil ) -> E\" \"60 (VLE-NTH4 5 ) -> E\" \"61 (VLE-NTH4 ) -> E\"
\"65 (VLE-NTH5 nil ) -> E\" \"66 (VLE-NTH5 5 ) -> E\" \"67 (VLE-NTH5 ) -> E\" \"71 (VLE-NTH6 nil ) -> E\"
\"72 (VLE-NTH6 5 ) -> E\" \"73 (VLE-NTH6 ) -> E\" \"77 (VLE-NTH7 nil ) -> E\" \"78 (VLE-NTH7 5 ) -> E\"
\"79 (VLE-NTH7 ) -> E\" \"83 (VLE-NTH8 nil ) -> E\" \"84 (VLE-NTH8 5 ) -> E\" \"85 (VLE-NTH8 ) -> E\"
\"89 (VLE-NTH9 nil ) -> E\" \"90 (VLE-NTH9 5 ) -> E\" \"91 (VLE-NTH9 ) -> E\"
\"92 (VL-ARX-IMPORT (QUOTE NO-SUCH-FUNCTION-UF ) ) -> nil\" \"93 (VL-ARX-IMPORT \\\"no-such-app.arx\\\" ) -> E\"
\"94 (VL-ARX-IMPORT nil ) -> E\" \"95 (VL-ARX-IMPORT 5 ) -> E\" \"96 (VL-ARX-IMPORT ) -> nil\"
\"97 (ACET-TEMP-SEGMENT UF-P1 UF-P2 UF-P3 1 ) -> ((0.0000 0.0000 0.0000 ) (1.0000 0.0000 0.0000 ) (1.0000 1.0000 0.0000 ) )\"
\"98 (ACET-TEMP-SEGMENT UF-P1 UF-P2 UF-P3 0 ) -> ((0.0000 0.0000 0.0000 ) (1.0000 0.0000 0.0000 ) (1.0000 1.0000 0.0000 ) )\"
\"99 (ACET-TEMP-SEGMENT UF-P1 UF-P2 UF-P3 nil ) -> E\" \"100 (ACET-TEMP-SEGMENT UF-P1 UF-P2 UF-P3 ) -> E\"
\"101 (ACET-TEMP-SEGMENT UF-P1 UF-P2 ) -> E\" \"102 (ACET-TEMP-SEGMENT 5 UF-P2 UF-P3 1 ) -> E\"
\"103 (ACET-TEMP-SEGMENT nil nil nil 1 ) -> nil\" \"104 (ACET-TEMP-SEGMENT ) -> E\" \"106 (ACET-CLEAR-TEMP-GRAPHICS 1 ) -> E\"
\"107 (ACET-BLINK-AND-SHOW-OBJECT (LIST UF-E 1 ) ) -> nil\" \"108 (ACET-BLINK-AND-SHOW-OBJECT (LIST UF-E ) ) -> nil\"
\"109 (ACET-BLINK-AND-SHOW-OBJECT UF-E ) -> E\" \"110 (ACET-BLINK-AND-SHOW-OBJECT nil ) -> E\"
\"111 (ACET-BLINK-AND-SHOW-OBJECT ) -> E\" \"112 (ACET-GEOM-IMAGE-BOUNDS UF-E ) -> E\"
\"113 (ACET-GEOM-IMAGE-BOUNDS nil ) -> E\" \"114 (ACET-GEOM-IMAGE-BOUNDS 5 ) -> E\" \"115 (ACET-GEOM-IMAGE-BOUNDS ) -> E\"
\"116 (GRCLEAR ) -> nil\" \"117 (GRCLEAR 1 ) -> E\" \"118 (GRARC UF-P1 1.0000 0.0000 1.0000 ) -> E\"
\"124 (GRARC UF-P1 1.0000 0.0000 ) -> E\" \"125 (GRARC 5 1.0000 0.0000 1.0000 1 ) -> E\"
\"126 (GRARC UF-P1 \\\"a\\\" 0.0000 1.0000 1 ) -> E\" \"127 (GRARC nil 1.0000 0.0000 1.0000 1 ) -> E\"
\"128 (GRARC UF-P1 1.0000 0.0000 1.0000 nil ) -> E\" \"131 (GRFILL (LIST UF-P1 UF-P2 ) 1 ) -> E\"
\"132 (GRFILL (LIST UF-P1 ) 1 ) -> E\" \"133 (GRFILL nil 1 ) -> E\" \"134 (GRFILL (LIST UF-P1 UF-P2 UF-P3 ) ) -> E\"
\"135 (GRFILL (LIST UF-P1 UF-P2 UF-P3 ) nil ) -> E\" \"138 (GRFILL 5 1 ) -> E\" \"140 (REDRAW ) -> nil\"
\"141 (ACET-UI-PROGRESS 5 ) -> T\" \"142 (ACET-UI-PROGRESS-INIT \\\"UF\\\" 10 ) -> T\"
\"143 (ACET-UI-PROGRESS-INIT \\\"\\\" 0 ) -> T\" \"144 (ACET-UI-PROGRESS-INIT nil 10 ) -> E\"
\"145 (ACET-UI-PROGRESS-INIT \\\"UF\\\" -1 ) -> T\" \"146 (ACET-UI-PROGRESS-INIT \\\"UF\\\" 2.5000 ) -> T\"
\"147 (ACET-UI-PROGRESS-INIT \\\"UF\\\" \\\"a\\\" ) -> E\" \"148 (ACET-UI-PROGRESS-INIT \\\"UF\\\" ) -> E\"
\"149 (ACET-UI-PROGRESS-INIT 5 10 ) -> E\" \"150 (ACET-UI-PROGRESS-INIT ) -> E\" \"151 (ACET-UI-PROGRESS-SAFE 1 ) -> 3277\"
\"152 (ACET-UI-PROGRESS-SAFE 5.5000 ) -> 18022\" \"153 (ACET-UI-PROGRESS-SAFE -3 ) -> -9830\"
\"154 (ACET-UI-PROGRESS-SAFE 99 ) -> \\\"\\\\nacet-ui-progress was not initialized properly.\\\"\"
\"155 (ACET-UI-PROGRESS-SAFE \\\"UF\\\" ) -> E\" \"156 (ACET-UI-PROGRESS-SAFE nil ) -> E\"
\"157 (ACET-UI-PROGRESS-SAFE ) -> E\" \"158 (ACET-UI-PROGRESS 3 ) -> 3\" \"159 (ACET-UI-PROGRESS -4 ) -> -4\"
\"160 (ACET-UI-PROGRESS \\\"UF\\\" 20 ) -> T\" \"161 (ACET-UI-PROGRESS \\\"UF\\\" ) -> T\"
\"162 (ACET-UI-PROGRESS nil ) -> E\" \"163 (ACET-UI-PROGRESS ) -> nil\" \"164 (ACET-UI-PROGRESS-DONE ) -> nil\"
\"165 (ACET-UI-PROGRESS-DONE 1 ) -> E\" \"166 (ACET-UI-PROGRESS-DONE ) -> nil\"
\"167 (ACET-UI-STATUS \\\"text\\\" \\\"title\\\" ) -> nil\" \"168 (ACET-UI-STATUS \\\"text\\\" ) -> nil\"
\"169 (ACET-UI-STATUS 5 ) -> E\" \"170 (ACET-UI-STATUS nil ) -> E\" \"171 (ACET-UI-STATUS ) -> nil\"
\"172 (ACET-UI-STATUS ) -> nil\" \"175 (ACET-SPINNER 1 ) -> E\" \"176 (ACET-ACAD-REFRESH ) -> nil\"
\"177 (ACET-ACAD-REFRESH 1 ) -> E\"")
    (%more-group-values-give :bricscad-v25 program "\"1 (ACET-SYS-CONTROL-DOWN ) -> nil\" \"2 (ACET-SYS-CONTROL-DOWN 1 ) -> E\" \"3 (ACET-SYS-SHIFT-DOWN ) -> nil\"
\"4 (ACET-SYS-SHIFT-DOWN 1 ) -> E\" \"5 (ACET-SYS-LMOUSE-DOWN ) -> nil\" \"6 (ACET-SYS-LMOUSE-DOWN 1 ) -> E\"
\"7 (ACET-SYS-MMOUSE-DOWN ) -> nil\" \"8 (ACET-SYS-MMOUSE-DOWN 1 ) -> E\" \"9 (ACET-SYS-RMOUSE-DOWN ) -> nil\"
\"10 (ACET-SYS-RMOUSE-DOWN 1 ) -> E\" \"11 (ACET-SYS-KEYSTATE 16 ) -> 0\" \"12 (ACET-SYS-KEYSTATE 17 ) -> 0\"
\"13 (ACET-SYS-KEYSTATE 0 ) -> 0\" \"14 (ACET-SYS-KEYSTATE -1 ) -> E\" \"15 (ACET-SYS-KEYSTATE 300 ) -> E\"
\"16 (ACET-SYS-KEYSTATE 16.0000 ) -> E\" \"17 (ACET-SYS-KEYSTATE \\\"a\\\" ) -> E\" \"18 (ACET-SYS-KEYSTATE nil ) -> E\"
\"19 (ACET-SYS-KEYSTATE ) -> E\" \"22 (ACET-FILENAME-ASSOCIATED-APP 5 ) -> E\" \"24 (ACET-FILENAME-ASSOCIATED-APP ) -> E\"
\"25 (ACET-REG-GET \\\"HKEY_CURRENT_USER\\\\\\\\Software\\\\\\\\NoSuchKeyUF\\\" \\\"x\\\" ) -> nil\"
\"26 (ACET-REG-GET \\\"HKEY_CURRENT_USER\\\\\\\\Software\\\\\\\\NoSuchKeyUF\\\" ) -> nil\"
\"27 (ACET-REG-GET \\\"NoSuchRoot\\\\\\\\x\\\" \\\"y\\\" ) -> nil\" \"28 (ACET-REG-GET \\\"\\\" \\\"\\\" ) -> nil\"
\"29 (ACET-REG-GET 5 \\\"x\\\" ) -> E\" \"30 (ACET-REG-GET nil nil ) -> E\" \"31 (ACET-REG-GET ) -> E\"
\"32 (VLE-NTH0 UF-L ) -> A\" \"33 (VLE-NTH0 (QUOTE (A . B) ) ) -> A\" \"34 (VLE-NTH0 (QUOTE (A B . C) ) ) -> A\"
\"35 (VLE-NTH0 nil ) -> E\" \"36 (VLE-NTH0 5 ) -> E\" \"37 (VLE-NTH0 ) -> E\" \"38 (VLE-NTH1 UF-L ) -> B\"
\"39 (VLE-NTH1 (QUOTE (A . B) ) ) -> nil\" \"40 (VLE-NTH1 (QUOTE (A B . C) ) ) -> B\" \"41 (VLE-NTH1 nil ) -> E\"
\"42 (VLE-NTH1 5 ) -> E\" \"43 (VLE-NTH1 ) -> E\" \"44 (VLE-NTH2 UF-L ) -> C\" \"45 (VLE-NTH2 (QUOTE (A . B) ) ) -> nil\"
\"46 (VLE-NTH2 (QUOTE (A B . C) ) ) -> nil\" \"47 (VLE-NTH2 nil ) -> E\" \"48 (VLE-NTH2 5 ) -> E\" \"49 (VLE-NTH2 ) -> E\"
\"50 (VLE-NTH3 UF-L ) -> D\" \"51 (VLE-NTH3 (QUOTE (A . B) ) ) -> nil\" \"52 (VLE-NTH3 (QUOTE (A B . C) ) ) -> nil\"
\"53 (VLE-NTH3 nil ) -> E\" \"54 (VLE-NTH3 5 ) -> E\" \"55 (VLE-NTH3 ) -> E\" \"56 (VLE-NTH4 UF-L ) -> E\"
\"57 (VLE-NTH4 (QUOTE (A . B) ) ) -> nil\" \"58 (VLE-NTH4 (QUOTE (A B . C) ) ) -> nil\" \"59 (VLE-NTH4 nil ) -> E\"
\"60 (VLE-NTH4 5 ) -> E\" \"61 (VLE-NTH4 ) -> E\" \"62 (VLE-NTH5 UF-L ) -> F\" \"63 (VLE-NTH5 (QUOTE (A . B) ) ) -> nil\"
\"64 (VLE-NTH5 (QUOTE (A B . C) ) ) -> nil\" \"65 (VLE-NTH5 nil ) -> E\" \"66 (VLE-NTH5 5 ) -> E\" \"67 (VLE-NTH5 ) -> E\"
\"68 (VLE-NTH6 UF-L ) -> G\" \"69 (VLE-NTH6 (QUOTE (A . B) ) ) -> nil\" \"70 (VLE-NTH6 (QUOTE (A B . C) ) ) -> nil\"
\"71 (VLE-NTH6 nil ) -> E\" \"72 (VLE-NTH6 5 ) -> E\" \"73 (VLE-NTH6 ) -> E\" \"74 (VLE-NTH7 UF-L ) -> H\"
\"75 (VLE-NTH7 (QUOTE (A . B) ) ) -> nil\" \"76 (VLE-NTH7 (QUOTE (A B . C) ) ) -> nil\" \"77 (VLE-NTH7 nil ) -> E\"
\"78 (VLE-NTH7 5 ) -> E\" \"79 (VLE-NTH7 ) -> E\" \"80 (VLE-NTH8 UF-L ) -> I\" \"81 (VLE-NTH8 (QUOTE (A . B) ) ) -> nil\"
\"82 (VLE-NTH8 (QUOTE (A B . C) ) ) -> nil\" \"83 (VLE-NTH8 nil ) -> E\" \"84 (VLE-NTH8 5 ) -> E\" \"85 (VLE-NTH8 ) -> E\"
\"86 (VLE-NTH9 UF-L ) -> nil\" \"87 (VLE-NTH9 (QUOTE (A . B) ) ) -> nil\" \"88 (VLE-NTH9 (QUOTE (A B . C) ) ) -> nil\"
\"89 (VLE-NTH9 nil ) -> E\" \"90 (VLE-NTH9 5 ) -> E\" \"91 (VLE-NTH9 ) -> E\"
\"92 (VL-ARX-IMPORT (QUOTE NO-SUCH-FUNCTION-UF ) ) -> nil\" \"93 (VL-ARX-IMPORT \\\"no-such-app.arx\\\" ) -> nil\"
\"94 (VL-ARX-IMPORT nil ) -> nil\" \"95 (VL-ARX-IMPORT 5 ) -> nil\" \"96 (VL-ARX-IMPORT ) -> nil\"
\"99 (ACET-TEMP-SEGMENT UF-P1 UF-P2 UF-P3 nil ) -> E\" \"100 (ACET-TEMP-SEGMENT UF-P1 UF-P2 UF-P3 ) -> E\"
\"101 (ACET-TEMP-SEGMENT UF-P1 UF-P2 ) -> E\" \"102 (ACET-TEMP-SEGMENT 5 UF-P2 UF-P3 1 ) -> E\"
\"104 (ACET-TEMP-SEGMENT ) -> E\" \"106 (ACET-CLEAR-TEMP-GRAPHICS 1 ) -> E\" \"109 (ACET-BLINK-AND-SHOW-OBJECT UF-E ) -> E\"
\"110 (ACET-BLINK-AND-SHOW-OBJECT nil ) -> nil\" \"111 (ACET-BLINK-AND-SHOW-OBJECT ) -> E\"
\"112 (ACET-GEOM-IMAGE-BOUNDS UF-E ) -> E\" \"113 (ACET-GEOM-IMAGE-BOUNDS nil ) -> E\"
\"114 (ACET-GEOM-IMAGE-BOUNDS 5 ) -> E\" \"115 (ACET-GEOM-IMAGE-BOUNDS ) -> E\" \"116 (GRCLEAR ) -> nil\"
\"117 (GRCLEAR 1 ) -> E\" \"118 (GRARC UF-P1 1.0000 0.0000 1.0000 ) -> E\"
\"119 (GRARC UF-P1 1.0000 0.0000 1.0000 1 ) -> nil\" \"120 (GRARC UF-P1 0.0000 0.0000 1.0000 1 ) -> nil\"
\"121 (GRARC UF-P1 -1.0000 0.0000 1.0000 1 ) -> nil\" \"122 (GRARC UF-P1 1 0 1 1 ) -> nil\"
\"123 (GRARC UF-P1 1.0000 0.0000 1.0000 1 1 ) -> nil\" \"124 (GRARC UF-P1 1.0000 0.0000 ) -> E\"
\"125 (GRARC 5 1.0000 0.0000 1.0000 1 ) -> E\" \"126 (GRARC UF-P1 \\\"a\\\" 0.0000 1.0000 1 ) -> E\"
\"127 (GRARC nil 1.0000 0.0000 1.0000 1 ) -> E\" \"128 (GRARC UF-P1 1.0000 0.0000 1.0000 nil ) -> E\"
\"129 (GRARC UF-P1 1.0000 0.0000 1.0000 300 ) -> nil\" \"130 (GRFILL (LIST UF-P1 UF-P2 UF-P3 ) 1 ) -> nil\"
\"131 (GRFILL (LIST UF-P1 UF-P2 ) 1 ) -> E\" \"132 (GRFILL (LIST UF-P1 ) 1 ) -> E\" \"133 (GRFILL nil 1 ) -> E\"
\"134 (GRFILL (LIST UF-P1 UF-P2 UF-P3 ) ) -> E\" \"135 (GRFILL (LIST UF-P1 UF-P2 UF-P3 ) nil ) -> E\"")))
