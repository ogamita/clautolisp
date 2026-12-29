;;;; dictionary-functions-tests.lisp -- the functions of dictionaries, and VLAX-LDATA (probe-dictionary-functions.lsp, -2,
;;;; probe-ldata-on-entities.lsp, probe-ldata-objects.lsp, -2: AutoCAD 2022 and BricsCAD V25, 2026-12-29).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +dictionaries+
  "(vl-load-com) (setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setq nod (namedobjdict) doc (vla-get-activedocument (vlax-get-acad-object)))
(defun nm (nm-x) (cond ((= 'ename (type nm-x)) (strcat \"<\" (if (entget nm-x) (cdr (assoc 0 (entget nm-x))) \"erased\") \">\")) ((= 'vla-object (type nm-x)) \"<object>\") ((atom nm-x) nm-x) (T (cons (nm (car nm-x)) (nm (cdr nm-x))))))
(defun xr (xr-v) (entmakex (list '(0 . \"XRECORD\") '(100 . \"AcDbXrecord\") (cons 1 xr-v))))
(defun dc () (entmakex '((0 . \"DICTIONARY\") (100 . \"AcDbDictionary\"))))
(defun keys (ky-d / ky-l) (foreach p (entget ky-d) (if (= 3 (car p)) (setq ky-l (cons (cdr p) ky-l)))) (reverse ky-l))
(defun walk (wk-d / wk-l wk-e) (setq wk-e (dictnext wk-d T)) (while wk-e (setq wk-l (cons (cdr (assoc 1 wk-e)) wk-l) wk-e (dictnext wk-d))) (reverse wk-l))
(defun try (f / r) (setvar \"ERRNO\" 0) (setq r (vl-catch-all-apply f)) (if (vl-catch-all-error-p r) 'err (nm r)))
(defun no (f / r) (setq r (try f)) (list r (getvar \"ERRNO\")))
(defun obj (ob-k) (cdr (member '(100 . \"vlo_VL\") (nm (dictsearch (cdr (assoc -1 (dictsearch nod \"CLV\"))) ob-k)))))
(defun ld (ld-v) (vlax-ldata-put \"CLV\" \"k\" ld-v) (list (cdr (obj \"k\")) (nm (vlax-ldata-get \"CLV\" \"k\"))))
(entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (setq a (entlast))
(entmake '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 1.0))) (setq b (entlast))
(setq d (dictadd nod \"CLU\" (dc))) (foreach k '(\"m\" \"B\" \"z\") (dictadd d k (xr k)))
")

(defun %dictionaries-give (&rest cases)
  "CASES are (DIALECTS SOURCE VALUE)."
  (loop for (dialects source value) in cases
        do (loop for dialect in dialects
                 for result = (%dialect-print dialect (concatenate 'string "(progn " +dictionaries+ source ")"))
                 do (is (string-equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test keys-of-dictionaries
  (%dictionaries-give
   '((:autocad-2022 :bricscad-v25) "(mapcar '(lambda (k) (dictadd d k (xr \"n\"))) (list \"\" \" x\" \"x \" \"a<b\" \"a\\tb\" \"a|b\" \"M\"))"
     "(NIL NIL NIL NIL NIL NIL NIL)")
   '((:autocad-2022 :bricscad-v25) "(mapcar '(lambda (k) (dictrename d \"z\" k)) (list \"\" \" x\" \"a<b\" \"a|b\" \"M\"))"
     "(NIL NIL NIL NIL NIL)")
   '((:autocad-2022 :bricscad-v25) "(list (nm (dictadd d \"*q\" (xr \"n\"))) (keys d) (dictrename d \"z\" \"*q\") (keys d) (nm (dictadd d \"*\" (xr \"n\"))) (keys d) (dictrename d \"*A1\" \"named\") (keys d))"
     "(\"<XRECORD>\" (\"*A1\" \"B\" \"m\" \"z\") \"*q\" (\"*A1\" \"*A2\" \"B\" \"m\") \"<XRECORD>\" (\"*A1\" \"*A2\" \"*A3\" \"B\" \"m\") \"named\" (\"*A2\" \"*A3\" \"B\" \"m\" \"named\"))")
   '((:autocad-2022) "(list (dictrename d \"z\" \"z\") (dictrename d \"z\" \"Z\") (keys d))"
     "(NIL NIL (\"B\" \"m\" \"z\"))")
   '((:bricscad-v25) "(list (dictrename d \"z\" \"z\") (dictrename d \"z\" \"Z\") (keys d))"
     "(\"z\" \"Z\" (\"B\" \"m\" \"Z\"))")))

(test dictadd-of-other-objects
  (%dictionaries-give
   '((:autocad-2022) "(list (nm (dictadd d \"line\" a)) (keys d))"
     "(NIL (\"B\" \"m\" \"z\"))")
   '((:bricscad-v25) "(list (nm (dictadd d \"line\" a)) (keys d))"
     "(\"<LINE>\" (\"B\" \"line\" \"m\" \"z\"))")
   '((:autocad-2022 :bricscad-v25) "(setq x (xr \"n\")) (list (nm (dictadd d \"k1\" x)) (nm (dictadd d \"k2\" x)) (keys d) (null (entdel (setq y (xr \"o\")))) (dictadd d \"k3\" y))"
     "(\"<XRECORD>\" \"<XRECORD>\" (\"B\" \"k1\" \"k2\" \"m\" \"z\") NIL NIL)")))

(test errno-of-the-functions-of-dictionaries
  (%dictionaries-give
   '((:autocad-2022) "(setq x (xr \"n\") y (xr \"o\")) (entdel y) (list (no '(lambda () (dictadd d \"m\" x))) (no '(lambda () (dictadd d \"a<b\" x))) (no '(lambda () (dictadd a \"k\" x))) (no '(lambda () (dictadd d \"k\" y))) (no '(lambda () (dictsearch d \"none\"))) (no '(lambda () (dictremove d \"none\"))) (no '(lambda () (dictremove a \"k\"))) (no '(lambda () (dictrename d \"none\" \"k\"))) (no '(lambda () (dictrename d \"m\" \"B\"))) (no '(lambda () (dictrename d \"m\" \"a<b\"))) (no '(lambda () (dictnext a))))"
     "((NIL 1023) (NIL 1033) (NIL 1046) (NIL 1080) (NIL 19) (NIL 19) (NIL 19) (NIL 1022) (NIL 1023) (NIL 1033) (NIL 19))")
   '((:bricscad-v25) "(setq x (xr \"n\") y (xr \"o\")) (entdel y) (list (no '(lambda () (dictadd d \"m\" x))) (no '(lambda () (dictadd d \"a<b\" x))) (no '(lambda () (dictadd a \"k\" x))) (no '(lambda () (dictadd d \"k\" y))) (no '(lambda () (dictsearch d \"none\"))) (no '(lambda () (dictremove d \"none\"))) (no '(lambda () (dictremove a \"k\"))) (no '(lambda () (dictrename d \"none\" \"k\"))) (no '(lambda () (dictrename d \"m\" \"B\"))) (no '(lambda () (dictrename d \"m\" \"a<b\"))) (no '(lambda () (dictnext a))))"
     "((NIL 0) (NIL 0) (NIL 0) (NIL 0) (NIL 0) (NIL 0) (NIL 0) (NIL 0) (NIL 0) (NIL 0) (NIL 0))")))

(test dictnext-goes-by-key-or-in-the-order-of-making
  (%dictionaries-give
   '((:autocad-2022) "(list (walk d) (progn (dictnext d T) (dictnext d) (dictadd d \"aa\" (xr \"aa\")) (dictadd d \"n\" (xr \"n\")) (cdr (assoc 1 (dictnext d)))))"
     "((\"B\" \"m\" \"z\") \"n\")")
   '((:bricscad-v25) "(list (walk d) (progn (dictnext d T) (dictnext d) (dictadd d \"aa\" (xr \"aa\")) (dictadd d \"n\" (xr \"n\")) (cdr (assoc 1 (dictnext d)))) (cdr (assoc 1 (dictnext d))))"
     "((\"m\" \"B\" \"z\") \"z\" \"aa\")")
   '((:autocad-2022) "(setq x1 (xr \"one\") x2 (xr \"two\") x3 (xr \"three\") e (dictadd nod \"CLW\" (dc))) (dictadd e \"b\" x3) (dictadd e \"c\" x1) (dictadd e \"a\" x2) (list (walk e) (progn (dictrename e \"b\" \"z\") (walk e)) (progn (dictremove e \"z\") (dictadd e \"aa\" x3) (walk e)) (progn (dictremove e \"c\") (dictadd e \"x\" (xr \"four\")) (walk e)))"
     "((\"two\" \"three\" \"one\") (\"two\" \"one\" \"three\") (\"two\" \"three\" \"one\") (\"two\" \"three\" \"four\"))")
   '((:bricscad-v25) "(setq x1 (xr \"one\") x2 (xr \"two\") x3 (xr \"three\") e (dictadd nod \"CLW\" (dc))) (dictadd e \"b\" x3) (dictadd e \"c\" x1) (dictadd e \"a\" x2) (list (walk e) (progn (dictrename e \"b\" \"z\") (walk e)) (progn (dictremove e \"z\") (dictadd e \"aa\" x3) (walk e)) (progn (dictremove e \"c\") (dictadd e \"x\" (xr \"four\")) (walk e)))"
     "((\"three\" \"one\" \"two\") (\"three\" \"one\" \"two\") (\"one\" \"two\" \"three\") (\"two\" \"three\" \"four\"))")
   '((:autocad-2022) "(dictsearch d \"B\" T) (list (cdr (assoc 1 (dictnext d))) (cdr (assoc 1 (dictnext d))) (dictnext d))"
     "(\"m\" \"z\" NIL)")
   '((:bricscad-v25) "(dictsearch d \"B\" T) (list (cdr (assoc 1 (dictnext d))) (dictnext d))"
     "(\"z\" NIL)")))

(test entdel-of-the-members-of-a-dictionary
  (%dictionaries-give
   '((:autocad-2022 :bricscad-v25) "(setq x (dictadd d \"mem\" (xr \"mem\"))) (list (keys d) (nm (entdel x)) (keys d) (nm (entdel x)) (keys d) (null (entget x)))"
     "((\"B\" \"m\" \"mem\" \"z\") \"<erased>\" (\"B\" \"m\" \"z\") \"<XRECORD>\" (\"B\" \"m\" \"z\") NIL)")
   '((:autocad-2022 :bricscad-v25) "(setq x (dictremove d \"B\")) (list (nm x) (keys d) (nm (dictadd d \"B2\" x)) (keys d))"
     "(\"<XRECORD>\" (\"m\" \"z\") \"<XRECORD>\" (\"B2\" \"m\" \"z\"))")
   '((:autocad-2022) "(setq y (cdr (assoc -1 (dictsearch d \"m\")))) (list (nm (entdel d)) (null (entget d)) (null (entget y)) (null (dictsearch nod \"CLU\")) (nm (entdel d)) (null (entget y)) (null (dictsearch nod \"CLU\")))"
     "(\"<erased>\" T T T \"<DICTIONARY>\" T T)")
   '((:bricscad-v25) "(setq y (cdr (assoc -1 (dictsearch d \"m\")))) (list (entdel d) (null (entget d)) (null (entget y)) (null (dictsearch nod \"CLU\")))"
     "(NIL NIL NIL NIL)")
   '((:autocad-2022) "(list (entdel nod) (null (entget nod)) (nm (dictremove nod \"ACAD_GROUP\")) (null (dictsearch nod \"ACAD_GROUP\")))"
     "(NIL NIL \"<DICTIONARY>\" NIL)")
   '((:bricscad-v25) "(list (nm (dictremove nod \"ACAD_GROUP\")) (null (dictsearch nod \"ACAD_GROUP\")) (assoc 280 (entget nod)))"
     "(\"<DICTIONARY>\" T NIL)")))

(test ldata-of-names-and-entities
  (%dictionaries-give
   '((:autocad-2022) "(list (vlax-ldata-put a \"k\" 7) (vlax-ldata-put a \"K2\" '(1 . \"b\")) (vlax-ldata-list a) (vlax-ldata-get (vlax-ename->vla-object a) \"K\") (vlax-ldata-get a \"zz\") (vlax-ldata-get a \"zz\" 3))"
     "(7 (1 . \"b\") ((\"K2\" 1 . \"b\") (\"k\" . 7)) 7 NIL 3)")
   '((:bricscad-v25) "(list (vlax-ldata-put a \"k\" 7) (vlax-ldata-put a \"K2\" '(1 . \"b\")) (vlax-ldata-list a) (vlax-ldata-get (vlax-ename->vla-object a) \"K\") (vlax-ldata-get a \"zz\") (vlax-ldata-get a \"zz\" 3))"
     "(7 (1 . \"b\") ((\"k\" . 7) (\"K2\" 1 . \"b\")) 7 NIL 3)")
   '((:autocad-2022 :bricscad-v25) "(vlax-ldata-put a \"k\" 7) (setq h (cdr (assoc 360 (entget a)))) (list (nm h) (keys h) (mapcar 'car (dictsearch h \"k\")) (vlax-ldata-get h \"k\") (vlax-ldata-delete a \"k\") (vlax-ldata-list a) (null (assoc 360 (entget a))))"
     "(\"<DICTIONARY>\" (\"k\") (-1 0 5 102 330 102 330 100 90 91 92 300) NIL T NIL NIL)")
   '((:autocad-2022 :bricscad-v25) "(vlax-ldata-put \"CLL\" \"k\" 7) (vlax-ldata-put \"CLL\" \"A\" \"txt\") (list (vlax-ldata-list \"CLL\") (keys (cdr (assoc -1 (dictsearch nod \"CLL\")))) (vlax-ldata-get \"cll\" \"K\") (vlax-ldata-delete \"CLL\" \"k\") (vlax-ldata-delete \"CLL\" \"k\") (vlax-ldata-delete \"CLL\" \"A\") (vlax-ldata-list \"CLL\"))"
     "(((\"k\" . 7) (\"A\" . \"txt\")) (\"A\" \"k\") 7 T NIL T NIL)")
   '((:autocad-2022) "(vlax-ldata-put \"CLL\" \"k\" 7) (vlax-ldata-delete \"CLL\" \"k\") (null (dictsearch nod \"CLL\"))"
     "NIL")
   '((:bricscad-v25) "(vlax-ldata-put \"CLL\" \"k\" 7) (vlax-ldata-delete \"CLL\" \"k\") (null (dictsearch nod \"CLL\"))"
     "T")
   '((:autocad-2022 :bricscad-v25) "(list (vlax-ldata-get \"CLN\" \"k\") (vlax-ldata-list \"CLN\") (vlax-ldata-delete \"CLN\" \"k\") (null (dictsearch nod \"CLN\")))"
     "(NIL NIL NIL T)")
   '((:autocad-2022 :bricscad-v25) "(setq la (tblobjname \"LAYER\" \"0\")) (list (vlax-ldata-put la \"k\" 1) (vlax-ldata-list la) (vlax-ldata-put nod \"k\" 2) (vlax-ldata-get nod \"k\") (null (dictsearch nod \"k\")) (null (assoc 360 (entget nod))))"
     "(1 ((\"k\" . 1)) 2 2 T NIL)")
   '((:autocad-2022 :bricscad-v25) "(list (vlax-ldata-put \"CLU\" \"k\" 1) (vlax-ldata-list \"CLU\") (vlax-ldata-get \"CLU\" \"m\") (keys d))"
     "(1 ((\"k\" . 1)) NIL (\"B\" \"k\" \"m\" \"z\"))")
   '((:autocad-2022 :bricscad-v25) "(list (vlax-ldata-put \"CLP\" \"k\" 1 T) (vlax-ldata-get \"CLP\" \"k\") (vlax-ldata-get \"CLP\" \"k\" nil T))"
     "(1 1 1)")))

(test ldata-of-odd-keys-and-names
  (%dictionaries-give
   '((:autocad-2022 :bricscad-v25) "(list (vlax-ldata-put \"CLV\" \"\" 1) (vlax-ldata-get \"CLV\" \"\" 'no))"
     "(1 NO)")
   '((:autocad-2022) "(list (vlax-ldata-put \"CLV\" \"a*b\" 1) (vlax-ldata-get \"CLV\" \"a*b\") (try '(lambda () (vlax-ldata-put \"CLV\" 'k 1))) (keys (cdr (assoc -1 (dictsearch nod \"CLV\")))) (try '(lambda () (vlax-ldata-put \"\" \"k\" 1))) (try '(lambda () (vlax-ldata-put 5 \"k\" 1))) (try '(lambda () (vlax-ldata-get nil \"k\"))))"
     "(1 NIL 1 (\"K\") ERR ERR ERR)")
   '((:bricscad-v25) "(list (vlax-ldata-put \"CLV\" \"a*b\" 1) (vlax-ldata-get \"CLV\" \"a*b\") (try '(lambda () (vlax-ldata-put \"CLV\" 'k 1))) (try '(lambda () (vlax-ldata-put \"\" \"k\" 1))) (try '(lambda () (vlax-ldata-put 5 \"k\" 1))) (try '(lambda () (vlax-ldata-get nil \"k\"))))"
     "(1 1 ERR 1 ERR ERR)")
   '((:autocad-2022) "(dictadd nod \"CX\" (xr \"m\")) (list (vlax-ldata-put \"CX\" \"k\" 1) (cdr (assoc 0 (dictsearch nod \"CX\"))) (vlax-ldata-list \"CX\"))"
     "(1 \"XRECORD\" NIL)")
   '((:bricscad-v25) "(dictadd nod \"CX\" (xr \"m\")) (list (vlax-ldata-put \"CX\" \"k\" 1) (cdr (assoc 0 (dictsearch nod \"CX\"))) (vlax-ldata-list \"CX\"))"
     "(1 \"DICTIONARY\" ((\"k\" . 1)))")))

(test ldata-as-objects
  (%dictionaries-give
   '((:autocad-2022 :bricscad-v25) "(mapcar 'ld (list 1.5 \"a\\\"b\\\\c\\nd\" T 'abc -7))"
     "((((91 . 12) (92 . 1) (40 . 1.5) (300 . \"(&VLO-R . 0)\")) 1.5) (((91 . 12) (92 . 0) (300 . \"\\\"a\\\\\\\"b\\\\\\\\c\\\\nd\\\"\")) \"a\\\"b\\\\c\\nd\") (((91 . 1) (92 . 0) (300 . \"T\")) T) (((91 . 3) (92 . 0) (300 . \"ABC\")) ABC) (((91 . 2) (92 . 0) (300 . \"-7\")) -7))")
   '((:autocad-2022) "(ld '(1 2.5 \"x\" (3 . 4) nil T sym))"
     "(((91 . 38) (92 . 1) (40 . 2.5) (300 . \"(1 (&VLO-R . 0) \\\"x\\\" (3 . 4) nil T SYM)\")) (1 2.5 \"x\" (3 . 4) nil T SYM))")
   '((:bricscad-v25) "(ld '(1 2.5 \"x\" (3 . 4) nil T sym))"
     "(((91 . 38) (92 . 1) (40 . 2.5) (300 . \"(1 (&VLO-R . 0) \\\"x\\\" (3 . 4) NIL T SYM)\")) (1 2.5 \"x\" (3 . 4) nil T SYM))")
   '((:bricscad-v25) "(ld (list 1.5 a 2.5 b 1.5 a))"
     "(((91 . 79) (92 . 6) (40 . 1.5) (40 . 2.5) (40 . 1.5) (340 . \"<LINE>\") (340 . \"<CIRCLE>\") (340 . \"<LINE>\") (300 . \"((&VLO-R . 0) (&VLO-E . 0) (&VLO-R . 1) (&VLO-E . 1) (&VLO-R . 2) (&VLO-E . 2))\")) (1.5 \"<LINE>\" 2.5 \"<CIRCLE>\" 1.5 \"<LINE>\"))")
   '((:autocad-2022) "(setq l (ld (list 1.5 a 2.5 b 1.5 a))) (list (assoc 92 (car l)) (assoc 300 (car l)) (cadr l))"
     "((92 . 4) (300 . \"((&VLO-R . 0) (&VLO-E . 1) (&VLO-R . 2) (&VLO-E . 3) (&VLO-R . 0) (&VLO-E . 1))\") (1.5 \"<LINE>\" 2.5 \"<CIRCLE>\" 1.5 \"<LINE>\"))")
   '((:bricscad-v25) "(ld (list (vlax-ename->vla-object a) a (vlax-ename->vla-object b)))"
     "(((91 . 40) (92 . 3) (340 . \"<LINE>\") (340 . \"<LINE>\") (340 . \"<CIRCLE>\") (300 . \"((&VLO-A . 0) (&VLO-E . 1) (&VLO-A . 2))\")) (\"<object>\" \"<LINE>\" \"<object>\"))")
   '((:autocad-2022 :bricscad-v25) "(ld '((1.0 (2.0 \"a\")) (3 . 4.0) (nil . 5))) (vlax-ldata-get \"CLV\" \"k\")"
     "((1.0 (2.0 \"a\")) (3 . 4.0) (NIL . 5))")
   '((:autocad-2022 :bricscad-v25) "(defun mk (g) (dictremove (cdr (assoc -1 (dictsearch nod \"CLV\"))) \"made\") (dictadd (cdr (assoc -1 (dictsearch nod \"CLV\"))) \"made\" (entmakex (append '((0 . \"VLO-VL\") (100 . \"vlo_VL\") (90 . -64512)) g))) (nm (vlax-ldata-get \"CLV\" \"made\" 'other))) (ld 1) (list (mk '((91 . 27) (92 . 2) (40 . 1.0) (40 . 2.0) (300 . \"((&VLO-R . 0) (&VLO-R . 1))\"))) (mk '((91 . 0))) (mk '((91 . 14) (92 . 0) (300 . \"(1 \\\"a\\\" b)\"))) (mk (list '(91 . 27) '(92 . 2) '(40 . 1.0) (cons 340 b) '(300 . \"((&VLO-R . 0) (&VLO-E . 1))\"))) (mk (list '(91 . 27) '(92 . 2) '(40 . 1.0) (cons 340 b) '(300 . \"((&VLO-R . 0) (&VLO-E . 0))\"))))"
     "((1.0 2.0) OTHER (1 \"a\" B) (1.0 \"<CIRCLE>\") (1.0 \"<CIRCLE>\"))")
   '((:autocad-2022 :bricscad-v25) "(vlax-ldata-put \"CLV\" \"v\" (vlax-make-variant 3 vlax-vbinteger)) (vlax-variant-value (vlax-ldata-get \"CLV\" \"v\"))"
     "3")))


(test dictionaries-changed-while-a-command-is-open
  (dolist (dialect '(:autocad-2022 :bricscad-v25))
    (is (string-equal "(5 \"XRECORD\")"
                      (%dialect-print dialect "(progn (vl-load-com) (command \"_.LINE\" '(0.0 0.0) '(1.0 0.0)) (vlax-ldata-put \"OCD\" \"k\" 5) (dictadd (namedobjdict) \"X\" (entmakex '((0 . \"XRECORD\") (100 . \"AcDbXrecord\") (1 . \"a\")))) (command '(2.0 0.0)) (command \"\") (list (vlax-ldata-get \"OCD\" \"k\") (cdr (assoc 0 (dictsearch (namedobjdict) \"X\")))))"))
        "~A" dialect)))

(test ldata-is-kept-in-a-file
  (let ((context (%md-context)))
    (uiop:with-temporary-file (:pathname file :type "dxf")
      (%md-turn context (format nil "(progn (vl-load-com) (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (vlax-ldata-put \"CLV\" \"k\" (list 1.5 (entlast) \"x\" nil 2.5)) (vlax-ldata-put (entlast) \"on\" 2.5) (setq docs (vla-get-documents (vlax-get-acad-object))) (command \"_.DXFOUT\" ~S \"16\") (vla-open docs ~:*~S))"
                                (%lisp-path file)))
      ;; in the drawing that was opened
      (is (null (%md-turn context "docs")))
      (is (equal "((1.5 \"LINE\" \"x\" nil 2.5) ((\"on\" . 2.5)))"
                 (autolisp-string-value
                  (%md-turn context "(progn (setq l (vlax-ldata-get \"CLV\" \"k\")) (vl-prin1-to-string (list (list (car l) (cdr (assoc 0 (entget (cadr l)))) (caddr l) (cadddr l) (nth 4 l)) (vlax-ldata-list (entlast)))))")))))))
