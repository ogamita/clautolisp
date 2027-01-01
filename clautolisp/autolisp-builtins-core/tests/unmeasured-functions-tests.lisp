;;;; Functions that no probe had called before: a part of the answers of AutoCAD 2022 and BricsCAD V25, 2027-01-01:
;;;; probe-unmeasured-functions.lsp

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(test functions-that-no-probe-had-called
  (let ((program "(repeat 20 (vl-catch-all-apply (quote *pop-error-mode*) nil)) (vl-bt-off)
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
(foreach uf-f '(graphscr textscr textpage)
  (foreach uf-a '(nil (1) (nil) (\"a\")) (uf-do (cons uf-f uf-a))))
(uf-do '(graphscr))
(foreach uf-a '((\"\") (\"abc\") (5) (nil) (abc) (\"a\" \"b\") nil ((\"a\"))) (uf-do (cons 'prompt uf-a)))
(foreach uf-f '(vl-hidepromptmenu vl-showpromptmenu) (foreach uf-a '(nil (1) (nil) (\"a\")) (uf-do (cons uf-f uf-a))))
(uf-do '(vl-hidepromptmenu))
(foreach uf-a '(nil (nil) (T) (1) (0) (\"a\") (nil nil)) (uf-do (cons 'acdimenableupdate uf-a)))
(uf-do '(acdimenableupdate T))
(foreach uf-f '(vl-bt-on vl-bt-off vl-load-reactors vl-init) (foreach uf-a '(nil (1) (nil)) (uf-do (cons uf-f uf-a))))
(foreach uf-a '(nil (T) (nil) (1)) (uf-do (cons 'vlisp-optimizer uf-a)))
(uf-do '(vl-bt-off))
(foreach uf-a '(nil (nil) (\"a\") (\"a\" \"b\") (5)) (uf-do (cons 'vlisp-import-exsubrs uf-a)))
(foreach uf-a '((0) nil (1) (2) (-1) (0.0) (\"0\") (nil) (0 1) (1 5) (1 (1.0 0.0 0.0))) (uf-do (cons 'tablet uf-a)))
(command \"_.-VIEW\" \"_S\" \"UF-VIEW\")
(setq uf-v (tblsearch \"VIEW\" \"UF-VIEW\"))
(uf-out (strcat \"view -> \" (if uf-v \"there\" \"not there\")))
(foreach uf-a '((uf-v) (uf-v 1) (uf-v 2) (uf-v -1) (uf-v 0) (uf-v 99) (uf-v 2.4) (uf-v \"2\") (uf-v nil) (nil) (5) (\"UF-VIEW\") ('((0 . \"VIEW\"))) ('((0 . \"LINE\") (2 . \"x\"))) nil)
  (uf-out (strcat (itoa (setq uf-n (1+ uf-n))) \" setview \" (uf-p uf-a) \" -> \" (progn (setq uf-r (vl-catch-all-apply 'eval (list (cons 'setview uf-a)))) (cond ((vl-catch-all-error-p uf-r) \"E\") ((equal uf-r uf-v) \"the view\") (T (uf-p uf-r)))))))
(setq uf-file (vl-filename-mktemp \"uf\" nil \".lsp\") uf-f (open uf-file \"w\")) (write-line \"(setq uf-loaded (if uf-loaded (1+ uf-loaded) 1))\" uf-f) (write-line \"'uf-value\" uf-f) (close uf-f)
(setq uf-loaded nil)
(uf-out (strcat \"vl-load-all of a file -> \" (uf-try '(vl-load-all uf-file)) \" loaded \" (uf-p uf-loaded)))
(uf-out (strcat \"vl-load-all again -> \" (uf-try '(vl-load-all uf-file)) \" loaded \" (uf-p uf-loaded)))
(foreach uf-a '((\"no-such-file-uf.lsp\") (\"\") (5) (nil) nil) (uf-do (cons 'vl-load-all uf-a)))
(vl-file-delete uf-file)
(setq uf-later nil)
(foreach uf-a '((\"(setq uf-later 1)\") (\"\") (5) (nil) nil) (uf-do (cons 'vlax-queueexpr uf-a)))
(uf-out (strcat \"later -> \" (uf-p uf-later)))
(foreach uf-f '(*push-error-using-command* *push-error-using-stack*)
  (uf-do (list uf-f)) (uf-do (list uf-f 1)) (uf-do '(*pop-error-mode*)) (uf-do '(*pop-error-mode*)))
(uf-do '(*pop-error-mode* 1))
(repeat 3 (uf-try '(*pop-error-mode*)))"))
    (%more-group-values-give :autocad-2022 program "\"1 (GRAPHSCR ) -> nil\" \"2 (GRAPHSCR 1 ) -> E\" \"3 (GRAPHSCR nil ) -> E\" \"4 (GRAPHSCR \\\"a\\\" ) -> E\"
\"5 (TEXTSCR ) -> nil\" \"6 (TEXTSCR 1 ) -> E\" \"7 (TEXTSCR nil ) -> E\" \"8 (TEXTSCR \\\"a\\\" ) -> E\"
\"9 (TEXTPAGE ) -> nil\" \"10 (TEXTPAGE 1 ) -> E\" \"11 (TEXTPAGE nil ) -> E\" \"12 (TEXTPAGE \\\"a\\\" ) -> E\"
\"13 (GRAPHSCR ) -> nil\" \"14 (PROMPT \\\"\\\" ) -> nil\" \"15 (PROMPT \\\"abc\\\" ) -> nil\" \"16 (PROMPT 5 ) -> E\"
\"17 (PROMPT nil ) -> E\" \"18 (PROMPT ABC ) -> E\" \"19 (PROMPT \\\"a\\\" \\\"b\\\" ) -> E\" \"20 (PROMPT ) -> E\"
\"21 (PROMPT (\\\"a\\\" ) ) -> E\" \"23 (VL-HIDEPROMPTMENU 1 ) -> E\" \"24 (VL-HIDEPROMPTMENU nil ) -> E\"
\"25 (VL-HIDEPROMPTMENU \\\"a\\\" ) -> E\" \"26 (VL-SHOWPROMPTMENU ) -> E\" \"27 (VL-SHOWPROMPTMENU 1 ) -> E\"
\"28 (VL-SHOWPROMPTMENU nil ) -> E\" \"39 (VL-BT-ON ) -> T\" \"40 (VL-BT-ON 1 ) -> E\" \"41 (VL-BT-ON nil ) -> E\"
\"42 (VL-BT-OFF ) -> T\" \"43 (VL-BT-OFF 1 ) -> E\" \"44 (VL-BT-OFF nil ) -> E\" \"46 (VL-LOAD-REACTORS 1 ) -> E\"
\"47 (VL-LOAD-REACTORS nil ) -> E\" \"51 (VLISP-OPTIMIZER ) -> E\" \"55 (VL-BT-OFF ) -> nil\"
\"56 (VLISP-IMPORT-EXSUBRS ) -> nil\" \"57 (VLISP-IMPORT-EXSUBRS nil ) -> nil\"
\"58 (VLISP-IMPORT-EXSUBRS \\\"a\\\" ) -> \\\"a\\\"\" \"59 (VLISP-IMPORT-EXSUBRS \\\"a\\\" \\\"b\\\" ) -> \\\"a\\\"\"
\"60 (VLISP-IMPORT-EXSUBRS 5 ) -> 5\" \"61 (TABLET 0 ) -> nil\" \"62 (TABLET ) -> E\" \"63 (TABLET 1 ) -> E\"
\"64 (TABLET 2 ) -> E\" \"65 (TABLET -1 ) -> E\" \"66 (TABLET 0.0000 ) -> E\" \"67 (TABLET \\\"0\\\" ) -> E\"
\"68 (TABLET nil ) -> E\" \"69 (TABLET 0 1 ) -> E\" \"70 (TABLET 1 5 ) -> E\" \"71 (TABLET 1 (1.0000 0.0000 0.0000 ) ) -> E\"
\"view -> there\" \"72 setview (UF-V ) -> the view\" \"73 setview (UF-V 1 ) -> nil\" \"74 setview (UF-V 2 ) -> the view\"
\"75 setview (UF-V -1 ) -> nil\" \"76 setview (UF-V 0 ) -> the view\" \"77 setview (UF-V 99 ) -> nil\"
\"78 setview (UF-V 2.4000 ) -> E\" \"79 setview (UF-V \\\"2\\\" ) -> E\" \"80 setview (UF-V nil ) -> the view\"
\"81 setview (nil ) -> E\" \"82 setview (5 ) -> E\" \"83 setview (\\\"UF-VIEW\\\" ) -> E\"
\"84 setview ((QUOTE ((0 . \\\"VIEW\\\") ) ) ) -> ((0 . \\\"VIEW\\\") )\"
\"85 setview ((QUOTE ((0 . \\\"LINE\\\") (2 . \\\"x\\\") ) ) ) -> ((0 . \\\"LINE\\\") (2 . \\\"x\\\") )\"
\"86 setview nil -> E\" \"vl-load-all of a file -> T loaded 1\" \"vl-load-all again -> T loaded 2\"
\"87 (VL-LOAD-ALL \\\"no-such-file-uf.lsp\\\" ) -> E\" \"88 (VL-LOAD-ALL \\\"\\\" ) -> E\" \"89 (VL-LOAD-ALL 5 ) -> E\"
\"90 (VL-LOAD-ALL nil ) -> E\" \"91 (VL-LOAD-ALL ) -> E\" \"92 (vlax-queueexpr \\\"(setq uf-later 1)\\\" ) -> nil\"
\"93 (vlax-queueexpr \\\"\\\" ) -> nil\" \"94 (vlax-queueexpr 5 ) -> E\" \"95 (vlax-queueexpr nil ) -> E\"
\"96 (vlax-queueexpr ) -> E\" \"later -> nil\" \"97 (*PUSH-ERROR-USING-COMMAND* ) -> T\"
\"98 (*PUSH-ERROR-USING-COMMAND* 1 ) -> E\" \"99 (*POP-ERROR-MODE* ) -> T\" \"100 (*POP-ERROR-MODE* ) -> E\"
\"101 (*PUSH-ERROR-USING-STACK* ) -> T\" \"102 (*PUSH-ERROR-USING-STACK* 1 ) -> E\" \"103 (*POP-ERROR-MODE* ) -> T\"
\"104 (*POP-ERROR-MODE* ) -> E\" \"105 (*POP-ERROR-MODE* 1 ) -> E\"")
    (%more-group-values-give :bricscad-v25 program "\"1 (GRAPHSCR ) -> nil\" \"2 (GRAPHSCR 1 ) -> E\" \"3 (GRAPHSCR nil ) -> E\" \"4 (GRAPHSCR \\\"a\\\" ) -> E\"
\"5 (TEXTSCR ) -> nil\" \"6 (TEXTSCR 1 ) -> E\" \"7 (TEXTSCR nil ) -> E\" \"8 (TEXTSCR \\\"a\\\" ) -> E\"
\"9 (TEXTPAGE ) -> nil\" \"10 (TEXTPAGE 1 ) -> E\" \"11 (TEXTPAGE nil ) -> E\" \"12 (TEXTPAGE \\\"a\\\" ) -> E\"
\"13 (GRAPHSCR ) -> nil\" \"14 (PROMPT \\\"\\\" ) -> nil\" \"15 (PROMPT \\\"abc\\\" ) -> nil\" \"16 (PROMPT 5 ) -> E\"
\"17 (PROMPT nil ) -> E\" \"18 (PROMPT ABC ) -> E\" \"19 (PROMPT \\\"a\\\" \\\"b\\\" ) -> E\" \"20 (PROMPT ) -> E\"
\"21 (PROMPT (\\\"a\\\" ) ) -> E\" \"22 (VL-HIDEPROMPTMENU ) -> nil\" \"23 (VL-HIDEPROMPTMENU 1 ) -> E\"
\"24 (VL-HIDEPROMPTMENU nil ) -> E\" \"25 (VL-HIDEPROMPTMENU \\\"a\\\" ) -> E\" \"26 (VL-SHOWPROMPTMENU ) -> E\"
\"27 (VL-SHOWPROMPTMENU 1 ) -> E\" \"28 (VL-SHOWPROMPTMENU nil ) -> E\" \"29 (VL-SHOWPROMPTMENU \\\"a\\\" ) -> nil\"
\"30 (VL-HIDEPROMPTMENU ) -> nil\" \"31 (ACDIMENABLEUPDATE ) -> nil\" \"32 (ACDIMENABLEUPDATE nil ) -> nil\"
\"33 (ACDIMENABLEUPDATE T ) -> nil\" \"34 (ACDIMENABLEUPDATE 1 ) -> nil\" \"35 (ACDIMENABLEUPDATE 0 ) -> nil\"
\"36 (ACDIMENABLEUPDATE \\\"a\\\" ) -> nil\" \"37 (ACDIMENABLEUPDATE nil nil ) -> nil\" \"38 (ACDIMENABLEUPDATE T ) -> nil\"
\"39 (VL-BT-ON ) -> T\" \"40 (VL-BT-ON 1 ) -> E\" \"41 (VL-BT-ON nil ) -> E\" \"42 (VL-BT-OFF ) -> T\"
\"43 (VL-BT-OFF 1 ) -> E\" \"44 (VL-BT-OFF nil ) -> E\" \"45 (VL-LOAD-REACTORS ) -> T\" \"46 (VL-LOAD-REACTORS 1 ) -> E\"
\"47 (VL-LOAD-REACTORS nil ) -> E\" \"49 (VL-INIT 1 ) -> E\" \"50 (VL-INIT nil ) -> E\" \"51 (VLISP-OPTIMIZER ) -> E\"
\"52 (VLISP-OPTIMIZER T ) -> T\" \"53 (VLISP-OPTIMIZER nil ) -> nil\" \"54 (VLISP-OPTIMIZER 1 ) -> T\"
\"55 (VL-BT-OFF ) -> T\" \"56 (VLISP-IMPORT-EXSUBRS ) -> nil\" \"57 (VLISP-IMPORT-EXSUBRS nil ) -> nil\"
\"58 (VLISP-IMPORT-EXSUBRS \\\"a\\\" ) -> \\\"a\\\"\" \"59 (VLISP-IMPORT-EXSUBRS \\\"a\\\" \\\"b\\\" ) -> \\\"a\\\"\"
\"60 (VLISP-IMPORT-EXSUBRS 5 ) -> 5\"
\"61 (TABLET 0 ) -> ((0.0000 0.0000 0.0000 ) (0.0000 0.0000 0.0000 ) (0.0000 0.0000 0.0000 ) (0.0000 0.0000 0.0000 ) )\"
\"62 (TABLET ) -> E\" \"63 (TABLET 1 ) -> nil\"
\"64 (TABLET 2 ) -> ((0.0000 0.0000 0.0000 ) (0.0000 0.0000 0.0000 ) (0.0000 0.0000 0.0000 ) (0.0000 0.0000 0.0000 ) )\"
\"65 (TABLET -1 ) -> ((0.0000 0.0000 0.0000 ) (0.0000 0.0000 0.0000 ) (0.0000 0.0000 0.0000 ) (0.0000 0.0000 0.0000 ) )\"
\"66 (TABLET 0.0000 ) -> nil\" \"67 (TABLET \\\"0\\\" ) -> nil\" \"68 (TABLET nil ) -> nil\"
\"69 (TABLET 0 1 ) -> ((0.0000 0.0000 0.0000 ) (0.0000 0.0000 0.0000 ) (0.0000 0.0000 0.0000 ) (0.0000 0.0000 0.0000 ) )\"
\"70 (TABLET 1 5 ) -> nil\" \"71 (TABLET 1 (1.0000 0.0000 0.0000 ) ) -> E\" \"view -> there\"
\"72 setview (UF-V ) -> the view\" \"73 setview (UF-V 1 ) -> nil\" \"74 setview (UF-V 2 ) -> the view\"
\"75 setview (UF-V -1 ) -> nil\" \"76 setview (UF-V 0 ) -> the view\" \"77 setview (UF-V 99 ) -> nil\"
\"78 setview (UF-V 2.4000 ) -> the view\" \"79 setview (UF-V \\\"2\\\" ) -> E\" \"80 setview (UF-V nil ) -> E\"
\"81 setview (nil ) -> nil\" \"82 setview (5 ) -> nil\" \"83 setview (\\\"UF-VIEW\\\" ) -> nil\"
\"84 setview ((QUOTE ((0 . \\\"VIEW\\\") ) ) ) -> nil\"
\"85 setview ((QUOTE ((0 . \\\"LINE\\\") (2 . \\\"x\\\") ) ) ) -> nil\" \"86 setview nil -> E\"
\"vl-load-all of a file -> T loaded 1\" \"vl-load-all again -> T loaded 2\"
\"87 (VL-LOAD-ALL \\\"no-such-file-uf.lsp\\\" ) -> E\" \"88 (VL-LOAD-ALL \\\"\\\" ) -> E\" \"89 (VL-LOAD-ALL 5 ) -> E\"
\"90 (VL-LOAD-ALL nil ) -> E\" \"91 (VL-LOAD-ALL ) -> E\" \"92 (VLAX-QUEUEEXPR \\\"(setq uf-later 1)\\\" ) -> nil\"
\"93 (VLAX-QUEUEEXPR \\\"\\\" ) -> nil\" \"94 (VLAX-QUEUEEXPR 5 ) -> E\" \"95 (VLAX-QUEUEEXPR nil ) -> E\"
\"96 (VLAX-QUEUEEXPR ) -> E\" \"later -> nil\" \"97 (*PUSH-ERROR-USING-COMMAND* ) -> T\"
\"98 (*PUSH-ERROR-USING-COMMAND* 1 ) -> E\" \"99 (*POP-ERROR-MODE* ) -> T\" \"100 (*POP-ERROR-MODE* ) -> T\"
\"101 (*PUSH-ERROR-USING-STACK* ) -> T\" \"102 (*PUSH-ERROR-USING-STACK* 1 ) -> E\" \"103 (*POP-ERROR-MODE* ) -> T\"
\"104 (*POP-ERROR-MODE* ) -> T\" \"105 (*POP-ERROR-MODE* 1 ) -> E\"")))
