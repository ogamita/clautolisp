(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; The blackboard, the document's namespace, applications and the environment, with the answers of AutoCAD 2022 and BricsCAD V25, 2026-12-29:
;;;; probe-namespaces.lsp and -2.lsp

(defun %namespaces-give (dialect setup calls answers)
  "CALLS one after the other, after SETUP; ANSWERS are their texts, nil where clautolisp does not follow the product."
  (let ((got (%dialect-print
              dialect
              (format nil "(progn (vl-load-com) ~A (setq rf-wrong nil rf-answers '(~A))
(foreach rf-x '(~A) (setq rf-1r (vl-catch-all-apply 'eval (list rf-x)) rf-1r (if (vl-catch-all-error-p rf-1r) \"ERROR\" (strcase (rf-p rf-1r))))
 (if (and (car rf-answers) (/= rf-1r (car rf-answers))) (setq rf-wrong (cons (list rf-x rf-1r (car rf-answers)) rf-wrong))) (setq rf-answers (cdr rf-answers)))
 rf-wrong)" setup answers calls))))
    (is (string-equal "nil" got) "~A: ~A" dialect got)))

(test names-of-the-namespaces
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 4)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
")
        (calls "(vl-bb-ref 'ns-none) (vl-bb-set 'ns-a 5) (vl-bb-ref 'ns-a) ns-a (progn (setq ns-a 7) (vl-bb-ref 'ns-a))
ns-a (vl-bb-set 'ns-a nil) (vl-bb-ref 'ns-a) (vl-bb-set 'ns-l '(1 \"a\" (2.0 . b))) (vl-bb-ref 'ns-l) (vl-bb-set \"ns-s\" 6)
(vl-bb-ref \"ns-s\") (vl-bb-ref 'ns-s) (vl-bb-set nil 5) (vl-bb-ref nil) (vl-bb-set 5 5) (vl-bb-ref 5) (vl-bb-ref)
(vl-bb-set 'ns-b) (vl-bb-set) (vl-bb-ref 'ns-a 'ns-b) (vl-bb-set 'ns-b 1 2) (vl-bb-set '(a) 1) (vl-bb-ref '(a))
(vl-bb-set 1.5 1) (vl-bb-set \"\" 1) (vl-bb-ref 'pi) (vl-bb-ref 'car) (vl-bb-set 'pi 3) (vl-bb-ref 'pi) pi (vl-bb-set :ns-k 4)
(vl-bb-ref :ns-k) (vl-bb-set 'ns-e (car (list 1 2)))
(progn (setq ns-lst (list 1 2 3)) (vl-bb-set 'ns-m ns-lst) (equal ns-lst (vl-bb-ref 'ns-m))) (eq ns-lst (vl-bb-ref 'ns-m))
(vl-bb-set 'ns-en (car (list nil))) (vl-bb-set 'ns-sym 'abc) (vl-bb-ref 'ns-sym) (type (vl-bb-ref 'ns-sym))
(vl-bb-set 'ns-str \"x\") (type (vl-bb-ref 'ns-str))
(progn (defun ns-f (x) (1+ x)) (vl-bb-set 'ns-f ns-f) (type (vl-bb-ref 'ns-f))) (apply (vl-bb-ref 'ns-f) '(1))
(vl-bb-set 'ns-q (function (lambda (x) x))) (type (vl-bb-ref 'ns-q))
(progn (entmake '((0 . \"POINT\") (10 1.0 1.0 0.0))) (vl-bb-set 'ns-ent (entlast)) (equal (entlast) (vl-bb-ref 'ns-ent)))
(progn (vl-bb-set 'ns-sel (ssget \"_X\")) (type (vl-bb-ref 'ns-sel)))
(progn (vl-bb-set 'ns-vla (vlax-get-acad-object)) (type (vl-bb-ref 'ns-vla)))
(progn (vl-bb-set 'ns-var (vlax-make-variant 5)) (type (vl-bb-ref 'ns-var))) (vl-doc-ref 'ns-none) (vl-doc-set 'ns-d 5)
(vl-doc-ref 'ns-d) ns-d (progn (setq ns-d 8) (vl-doc-ref 'ns-d)) (vl-doc-set 'ns-d nil) ns-d (vl-doc-set \"ns-ds\" 6)
(vl-doc-ref \"ns-ds\") ns-ds (vl-doc-set nil 5) (vl-doc-ref nil) (vl-doc-set 5 5) (vl-doc-ref 5) (vl-doc-ref) (vl-doc-set 'ns-d)
(vl-doc-ref 'ns-d 'ns-d) (vl-doc-set 'ns-d 1 2) (vl-doc-ref 'pi) (type (vl-doc-ref 'car)) (type (vl-doc-ref 'ns-f))
(vl-doc-ref 'T) ((lambda (/ ns-loc) (setq ns-loc 3) (vl-doc-ref 'ns-loc))) ((lambda (/ ns-loc) (vl-doc-set 'ns-loc 4) ns-loc))
ns-loc ((lambda (ns-d) (vl-doc-set 'ns-d 9) (list ns-d (vl-doc-ref 'ns-d))) 1) ns-d
(vl-propagate 'ns-d)
(vl-propagate 'ns-unbound) (vl-propagate \"ns-d\") (vl-propagate nil) (vl-propagate 5) (vl-propagate) (vl-propagate 'ns-d 'ns-a)
(vl-propagate 'ns-f) (vl-propagate '(ns-d)) (vl-bb-ref 'ns-d) (vl-doc-export 'ns-f) (vl-doc-export 'ns-unbound)
(vl-doc-export nil) (vl-doc-export \"ns-f\") (vl-doc-export 5) (vl-doc-export) (vl-doc-export 'ns-f 'ns-f) (vl-doc-import 'ns-f)
(vl-doc-import \"ns-nosuch\") (vl-doc-import \"ns-nosuch\" 'ns-f) (vl-doc-import nil) (vl-doc-import 5) (vl-doc-import)
(vl-list-loaded-vlx) (vl-list-loaded-vlx 1) (vl-list-exported-functions \"nosuch\") (vl-list-exported-functions nil)
(vl-list-exported-functions 5) (vl-list-exported-functions) (vl-unload-vlx \"nosuch\") (vl-unload-vlx nil) (vl-unload-vlx 5)
(vl-unload-vlx) (vl-vlx-loaded-p \"nosuch\") (vl-vlx-loaded-p nil) (vl-vlx-loaded-p 5) (vl-vlx-loaded-p \"\") (vl-vlx-loaded-p)
(vl-acad-defun 'ns-f) (vl-acad-defun 'ns-unbound) (vl-acad-defun nil) (vl-acad-defun \"ns-f\") (vl-acad-defun 5) (vl-acad-defun)
(vl-acad-undefun 'ns-f) (vl-acad-undefun 'ns-f) (vl-acad-undefun 'ns-unbound) (vl-acad-undefun nil) (vl-acad-undefun 5)
(vl-acad-undefun) (ns-f 1) (getenv \"ns-nosuch-variable\") (getenv \"\") (getenv nil) (getenv 5) (getenv 'path) (getenv)
(getenv \"PATH\" \"TEMP\") (type (getenv \"PATH\")) (type (getenv \"path\")) (type (getenv \"TEMP\")) (type (getenv \"ACAD\"))
(type (getenv \"MaxHatch\")) (type (getenv \"maxhatch\")) (type (getenv \"Path \")) (type (getenv \"%TEMP%\"))
(type (getenv \"SystemRoot\")) (= (getenv \"PATH\") (getenv \"Path\")) (vl-registry-read \"HKEY_CURRENT_USER\\\\Software\\\\ClalNoSuch\")
(vl-registry-read \"HKEY_CURRENT_USER\\\\Software\\\\ClalNoSuch\" \"a\")
(type (vl-registry-read \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\" \"SystemRoot\"))
(vl-registry-read \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\")
(type (vl-registry-read \"HKLM\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\" \"SystemRoot\"))
(type (vl-registry-read \"hkey_local_machine\\\\software\\\\microsoft\\\\windows nt\\\\currentversion\" \"systemroot\"))
(type (vl-registry-read \"HKEY_LOCAL_MACHINE/SOFTWARE/Microsoft/Windows NT/CurrentVersion\" \"SystemRoot\"))
(type (vl-registry-read \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\\\\\" \"SystemRoot\"))
(type (vl-registry-read \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\" \"InstallDate\"))
(type (vl-registry-read \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\" \"CurrentMajorVersionNumber\"))
(type (vl-registry-read \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\" \"DigitalProductId\"))
(vl-registry-read \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\" \"NoSuchName\")
(vl-registry-read \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\" nil)
(vl-registry-read \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\" \"\") (vl-registry-read \"\")
(vl-registry-read \"NOSUCH\\\\a\") (vl-registry-read nil) (vl-registry-read 5) (vl-registry-read)
(vl-registry-read \"HKEY_CURRENT_USER\" 5) (vl-registry-read \"HKEY_CURRENT_USER\" \"a\" \"b\")
(vl-registry-descendents \"HKEY_CURRENT_USER\\\\Software\\\\ClalNoSuch\")
(vl-registry-descendents \"HKEY_CURRENT_USER\\\\Software\\\\ClalNoSuch\" \"\")
(listp (vl-registry-descendents \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\"))
(type (car (vl-registry-descendents \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\")))
(type (car (vl-registry-descendents \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\" \"\")))
(= 'STR (type (car (member \"SystemRoot\" (vl-registry-descendents \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\" \"\")))))
(vl-registry-descendents \"HKEY_LOCAL_MACHINE\\\\SOFTWARE\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\" \"Sys*\")
(vl-registry-descendents nil) (vl-registry-descendents 5) (vl-registry-descendents) (vl-registry-descendents \"\")"))
    (%namespaces-give :autocad-2022 setup calls
                    "\"NIL\" \"5\" \"5\" \"NIL\" \"5\" \"7\" \"NIL\" \"NIL\" \"(1 \\\"A\\\" (2.0000 . B) )\" \"(1 \\\"A\\\" (2.0000 . B) )\" \"6\" \"6\" \"6\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"1\" \"NIL\" \"NIL\" \"3\" \"3\" \"3.1416\" \"ERROR\" \"ERROR\" \"1\" \"T\"
\"NIL\" \"NIL\" \"ABC\" \"ABC\" \"SYM\" \"\\\"X\\\"\" \"STR\" \"ERROR\" \"ERROR\" nil nil \"ERROR\" \"ERROR\" \"VLA-OBJECT\" \"ERROR\" \"NIL\" \"5\" \"5\" \"5\" \"8\"
\"NIL\" \"NIL\" \"6\" \"6\" \"6\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"3.1416\" nil nil \"T\" \"3\" \"4\" \"NIL\"
\"(9 9 )\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" nil \"ERROR\" \"NIL\" \"T\" \"T\" \"ERROR\" \"T\" \"ERROR\" \"ERROR\" \"ERROR\"
\"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" nil \"ERROR\" nil \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"ERROR\"
\"ERROR\" \"NIL\" \"ERROR\" nil nil \"ERROR\" nil \"ERROR\" nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil
nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil")
    (%namespaces-give :bricscad-v25 setup calls
                    "\"NIL\" \"5\" \"5\" \"NIL\" \"5\" \"7\" \"NIL\" \"NIL\" \"(1 \\\"A\\\" (2.0000 . B) )\" \"(1 \\\"A\\\" (2.0000 . B) )\" \"6\" \"6\" \"6\" \"5\" \"5\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"3\" \"3\" \"3.1416\" \"4\" \"4\" \"1\" \"T\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"\\\"X\\\"\" \"STR\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"VLA-OBJECT\" \"ERROR\" \"NIL\" \"5\" \"5\" \"5\" \"8\" \"NIL\" \"NIL\"
\"6\" \"6\" \"6\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"3.1416\" \"SUBR\" \"SUBR\" \"T\" \"3\" \"4\" \"NIL\" \"(9 9 )\"
\"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" nil \"ERROR\" \"NIL\" \"T\" \"T\" \"T\" \"T\" \"T\" \"ERROR\" \"ERROR\" \"T\" \"T\" \"T\" \"T\"
\"T\" \"ERROR\" \"NIL\" \"ERROR\" nil nil nil nil \"T\" \"T\" \"T\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"T\" \"T\" \"T\" \"T\" \"NIL\" nil nil
nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil
nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil")))

(test what-goes-on-the-blackboard
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 4)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)
")
        (calls "(progn (entmake '((0 . \"POINT\") (10 1.0 1.0 0.0))) (setq ns-en (entlast) ns-ss (ssget \"_X\")) (type ns-en))
(vl-bb-set 'ns-1 ns-en) (vl-bb-ref 'ns-1) (vl-bb-set 'ns-1 7) (vl-bb-set 'ns-1 ns-en) (vl-bb-ref 'ns-1)
(type (vl-catch-all-apply 'vl-bb-set (list 'ns-2 (list 1 ns-en)))) (type (vl-bb-ref 'ns-2)) (length (vl-bb-ref 'ns-2))
(type (cadr (vl-bb-ref 'ns-2))) (car (vl-bb-ref 'ns-2)) (progn (vl-bb-set 'ns-3 (list 'abc \"a\" nil T)) (vl-bb-ref 'ns-3))
(vl-bb-set 'ns-4 T) (vl-bb-ref 'ns-4) (vl-bb-set 'ns-5 '(a . b)) (vl-bb-ref 'ns-5) (type (car (vl-bb-ref 'ns-5)))
(vl-bb-set 'ns-6 :vlax-true) (vl-bb-ref 'ns-6) (vl-bb-set 'ns-7 'nil) (vl-bb-set 'ns-8 'pi) (vl-bb-ref 'ns-8)
(type (vl-bb-set 'ns-9 (vlax-make-safearray vlax-vbdouble '(0 . 2)))) (type (vl-bb-ref 'ns-9))
(type (vl-bb-set 'ns-10 (list ns-ss))) (type (vl-bb-ref 'ns-10)) (type (car (vl-bb-ref 'ns-10)))
(type (vl-bb-set 'ns-11 (list (vlax-make-variant 5)))) (type (car (vl-bb-ref 'ns-11)))
(type (vl-bb-set 'ns-12 (vlax-ename->vla-object ns-en))) (type (vl-bb-ref 'ns-12))
(equal (vl-bb-ref 'ns-12) (vlax-ename->vla-object ns-en)) (type (vl-bb-set 'ns-13 (list car))) (type (vl-bb-ref 'ns-13))
(progn (setq ns-fi (open okw-result-file \"r\")) (type (vl-bb-set 'ns-14 ns-fi))) (type (vl-bb-ref 'ns-14)) (close ns-fi)
(type (vl-bb-set 'ns-15 (vl-catch-all-apply '/ '(1 0)))) (type (vl-bb-ref 'ns-15)) (vl-bb-set 'ns-16 1.5) (vl-bb-ref 'NS-16)
(vl-bb-ref \"NS-16\") (vl-bb-ref \"Ns-16\") (vl-bb-set \"a b\" 4) (vl-bb-ref \"a b\") (vl-bb-ref \"A B\")
(vl-bb-set 'ns-17 '(lambda (x) x)) (vl-bb-ref 'ns-17) ((eval (vl-bb-ref 'ns-17)) 3)
(progn (defun ns-g (/ ns-v) (setq ns-v 1) (ns-h) ns-v) (defun ns-h () (vl-doc-set 'ns-v 2)) (ns-g))
ns-v (progn (defun ns-g (/ ns-v) (setq ns-v 1) (vl-propagate 'ns-v)) (ns-g)) ns-v (vl-doc-set \"ns b\" 3) (vl-doc-ref \"NS B\")
(vl-doc-set \"\" 1) (vl-doc-ref \"\") (vl-doc-set \"pi\" 3) pi (vl-doc-set 'pi pi) (vl-doc-set :ns-k 4) (vl-doc-ref :ns-k)
:ns-k (vl-doc-set 'ns-w ns-en) (type ns-w) (getenv \"MaxHatch\") (getenv \"MaxArray\") (getenv \"MAXARRAY\")
(getenv \"DefaultFormatForSave\") (getenv \"Measureinit\") (getenv \"InsUnitsDefSource\") (getenv \"CmdLine.ForeColor\")
(getenv \"ShowPaperMargins\") (getenv \"MaxObjectMemory\") (type (getenv \"PrinterConfigDir\")) (type (getenv \"PrinterDescDir\"))
(type (getenv \"PrinterStyleSheetDir\")) (type (getenv \"TempDirectory\")) (type (getenv \"AcadCfg\")) (getenv \"Pi\")
(type (getenv \"tmp\")) (type (getenv \"USERPROFILE\")) (type (getenv \"windir\")) (getenv \"OS\")
(type (getenv \"NUMBER_OF_PROCESSORS\")) (vl-vlx-loaded-p \"acad\") (vl-list-exported-functions '(1))
(type (vl-list-exported-functions \"\")) (vl-acad-defun 'car) (vl-acad-undefun 'car) (vl-acad-undefun \"ns-none\")
(vl-acad-defun '(a)) (progn (defun ns-j () 5) (type (vl-acad-defun 'ns-j))) (= (vl-acad-defun 'ns-j) (vl-acad-defun 'ns-j))
(type (vl-acad-undefun 'ns-j)) (ns-j) (vl-acad-undefun 'ns-j)"))
    (%namespaces-give :autocad-2022 setup calls
                    "\"ENAME\" \"ERROR\" \"NIL\" \"7\" \"ERROR\" \"7\" \"VL-CATCH-ALL-APPLY-ERROR\" \"NIL\" \"0\" \"NIL\" \"NIL\" \"(ABC \\\"A\\\" NIL T )\" \"T\" \"T\" \"(A . B)\"
\"(A . B)\" \"SYM\" \":VLAX-TRUE\" \":VLAX-TRUE\" \"NIL\" \"PI\" \"PI\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"VLA-OBJECT\"
\"VLA-OBJECT\" \"T\" \"ERROR\" \"NIL\" nil \"NIL\" nil \"VL-CATCH-ALL-APPLY-ERROR\" \"VL-CATCH-ALL-APPLY-ERROR\" \"1.5000\" \"1.5000\" \"1.5000\"
\"1.5000\" \"4\" \"4\" \"4\" \"(LAMBDA (X ) X )\" \"(LAMBDA (X ) X )\" \"3\" \"2\" \"NIL\" \"1\" \"NIL\" \"3\" \"3\" \"1\" \"1\" \"3\" \"3\" \"3\" \"ERROR\" nil nil
nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil \"STR\" nil \"\\\"WINDOWS_NT\\\"\" nil \"NIL\" \"ERROR\" \"ERROR\" nil
nil \"NIL\" \"ERROR\" \"INT\"")
    (%namespaces-give :bricscad-v25 setup calls
                    "\"ENAME\" \"ERROR\" \"NIL\" \"7\" \"ERROR\" \"7\" \"VL-CATCH-ALL-APPLY-ERROR\" \"NIL\" \"0\" \"NIL\" \"NIL\" \"(ABC \\\"A\\\" NIL T )\" \"T\" \"T\" \"(A . B)\"
\"(A . B)\" \"SYM\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"VLA-OBJECT\" \"VLA-OBJECT\" \"T\"
\"LIST\" \"LIST\" nil \"NIL\" nil \"NIL\" \"NIL\" \"1.5000\" \"1.5000\" \"1.5000\" \"1.5000\" \"4\" \"4\" \"4\" \"(LAMBDA (X ) X )\" \"(LAMBDA (X ) X )\"
\"3\" \"2\" \"NIL\" \"1\" \"NIL\" \"3\" \"3\" \"1\" \"1\" \"3\" \"3\" \"3\" \"ERROR\" nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil
nil nil nil \"STR\" nil \"\\\"WINDOWS_NT\\\"\" nil \"NIL\" nil nil \"T\" \"T\" \"T\" \"NIL\" \"SYM\"")))

(test the-environment-of-windows
  "In either case, and with a folder for temporary files, wherever clautolisp runs."
  (is (string-equal "(STR STR STR T nil nil)"
                    (%dialect-print :autocad-2022 "(list (type (getenv \"Path\")) (type (getenv \"TEMP\")) (type (getenv \"userprofile\")) (= (getenv \"PATH\") (getenv \"path\")) (getenv \"\") (getenv \"ns-nosuch-variable\"))"))))

(test root-keys-of-the-registry
  "AutoCAD takes only their full names in capitals."
  (dolist (key '("HKCU" "hkey_current_user" "HKEY_CURRENT_USER/Software" ""))
    (let ((source (format nil "(vl-catch-all-error-p (vl-catch-all-apply 'vl-registry-read '(\"~A\")))" key)))
      (is (string-equal "T" (%dialect-print :autocad-2022 source)) "~A" key)
      (is (string-equal "nil" (%dialect-print :bricscad-v25 source)) "~A" key))))
