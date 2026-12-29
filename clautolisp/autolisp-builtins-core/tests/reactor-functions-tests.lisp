(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; Making, asking and changing reactors, with the answers of AutoCAD 2022 and BricsCAD V25, 2026-12-29:
;;;; probe-reactor-functions.lsp and -2.lsp

(defun %reactors-give (dialect setup calls answers)
  "CALLS one after the other, after SETUP; ANSWERS are their texts, nil where clautolisp does not follow the product."
  (let ((got (%dialect-print
              dialect
              (format nil "(progn (vl-load-com) ~A (setq rf-wrong nil rf-answers '(~A))
(foreach rf-x '(~A) (setq rf-1r (vl-catch-all-apply 'eval (list rf-x)) rf-1r (if (vl-catch-all-error-p rf-1r) \"ERROR\" (strcase (rf-p rf-1r))))
 (if (and (car rf-answers) (/= rf-1r (car rf-answers))) (setq rf-wrong (cons (list rf-x rf-1r (car rf-answers)) rf-wrong))) (setq rf-answers (cdr rf-answers)))
(vlr-remove-all) rf-wrong)" setup answers calls))))
    (is (string-equal "nil" got) "~A: ~A" dialect got)))

(test reactors-made-and-changed
  (let ((setup "(defun rf-a (rfa-x) (cons rfa-x nil))
(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((rf-r-p rfp-x) (strcat \"<\" (vl-prin1-to-string (vl-catch-all-apply 'vlr-type (rf-a rfp-x))) \">\")) (T (vl-prin1-to-string rfp-x))))
(defun rf-r-p (rfr-x) (wcmatch (strcase (vl-prin1-to-string (type rfr-x))) \"*VLR*\"))
(defun rf-v (rfv-x) (cond ((equal rfv-x v1) \"V1\") ((equal rfv-x v2) \"V2\") ((equal rfv-x v3) \"V3\") (T \"V?\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(defun rf-cb (rfc-r rfc-a) nil) (defun rf-cc (rfc-r rfc-a) nil) (defun rf-co (rfc-o rfc-r rfc-a) nil)
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0)
(vl-catch-all-apply 'vlr-remove-all nil)
(setq v1 (vlax-ename->vla-object (progn (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (entlast)))
      v2 (vlax-ename->vla-object (progn (entmake '((0 . \"LINE\") (10 0.0 1.0 0.0) (11 1.0 1.0 0.0))) (entlast)))
      v3 (vlax-ename->vla-object (progn (entmake '((0 . \"LINE\") (10 0.0 2.0 0.0) (11 1.0 2.0 0.0))) (entlast))) e1 (entlast))
")
        (calls "(vlr-types) (vlr-types 1) (vlr-reactors) (vlr-reactors :vlr-command-reactor) (vlr-reactors :vlr-foo) (vlr-reactors 1)
(vlr-reactors nil) (vlr-reactors \"a\") (setq r1 (vlr-command-reactor nil '((:vlr-commandwillstart . rf-cb)))) (type r1)
(vlr-type r1) (vlr-data r1) (vlr-reactions r1) (vlr-added-p r1) (vlr-notification r1) (vlr-owners r1) (vlr-pers-p r1)
(vlr-document r1) (vlr-object-released-p r1)
(setq r2 (vlr-command-reactor \"data\" '((:vlr-commandended . rf-cb) (:vlr-commandcancelled . rf-cc)))) (vlr-data r2)
(vlr-reactions r2) (equal r1 r1) (eq r1 r2) (vlr-reactors :vlr-command-reactor) (vlr-reactors)
(vlr-reactors :vlr-command-reactor :vlr-object-reactor) (setq r3 (vlr-command-reactor nil nil)) (vlr-reactions r3)
(setq r4 (vlr-command-reactor)) (setq r4 (vlr-command-reactor nil)) (setq r4 (vlr-command-reactor nil '((:vlr-foo . rf-cb))))
(setq r4 (vlr-command-reactor nil '((:vlr-commandended . rf-nosuch)))) (vlr-reactions r4)
(setq r4 (vlr-command-reactor nil '((:vlr-commandended . \"rf-cb\"))))
(setq r4 (vlr-command-reactor nil '((:vlr-commandended . 5)))) (setq r4 (vlr-command-reactor nil '((:vlr-commandended . nil))))
(setq r4 (vlr-command-reactor nil '((:vlr-commandended rf-cb)))) (setq r4 (vlr-command-reactor nil '(rf-cb)))
(setq r4 (vlr-command-reactor nil 'rf-cb)) (setq r4 (vlr-command-reactor nil \"a\"))
(setq r4 (vlr-command-reactor nil '((:vlr-modified . rf-co))))
(setq r4 (vlr-command-reactor nil '((:vlr-commandended . rf-cb) (:vlr-commandended . rf-cc)))) (vlr-reactions r4)
(setq r4 (vlr-command-reactor nil '((:vlr-commandended . rf-cb)) 5)) (length (vlr-reactors))
(length (cdr (assoc :vlr-command-reactor (vlr-reactors)))) (length (cdar (vlr-reactors :vlr-command-reactor)))
(vlr-data-set r1 5) (vlr-data r1) (vlr-data-set r1 nil) (vlr-data r1) (vlr-data-set r1 '(1 \"a\" b)) (vlr-data r1)
(vlr-data-set r1 r2) (vlr-data r1) (vlr-data-set r1) (vlr-data-set) (vlr-data-set 5 5) (vlr-data-set nil 5) (vlr-data 5)
(vlr-data nil) (vlr-data \"a\") (vlr-data v1) (vlr-data) (vlr-data r1 r2) (vlr-reaction-set r1 :vlr-commandended 'rf-cc)
(vlr-reactions r1) (vlr-reaction-set r1 :vlr-commandended 'rf-cb) (vlr-reactions r1) (vlr-reaction-set r1 :vlr-commandended nil)
(vlr-reactions r1) (vlr-reaction-set r1 :vlr-foo 'rf-cb) (vlr-reaction-set r1 \"a\" 'rf-cb)
(vlr-reaction-set r1 :vlr-modified 'rf-cb) (vlr-reaction-set r1 :vlr-commandfailed \"rf-cb\")
(vlr-reaction-set r1 :vlr-commandfailed 5) (vlr-reaction-set r1 :vlr-commandfailed 'rf-nosuch) (vlr-reactions r1)
(vlr-reaction-set 5 :vlr-commandended 'rf-cb) (vlr-reaction-set r1 :vlr-commandended) (vlr-reaction-set nil nil nil)
(vlr-reaction-set r1 :vlr-commandwillstart nil) (vlr-reaction-set r1 :vlr-commandfailed nil) (vlr-reactions r1)
(vlr-reactions 5) (vlr-reactions nil) (vlr-reactions) (vlr-remove r1) (vlr-added-p r1) (vlr-remove r1) (vlr-data r1)
(vlr-type r1) (vlr-reactions r1) (length (cdar (vlr-reactors :vlr-command-reactor))) (vlr-add r1) (vlr-added-p r1) (vlr-add r1)
(length (cdar (vlr-reactors :vlr-command-reactor))) (vlr-remove 5) (vlr-remove nil) (vlr-remove) (vlr-add 5) (vlr-add nil)
(vlr-add) (vlr-added-p 5) (vlr-added-p nil) (vlr-added-p) (vlr-type 5) (vlr-type nil) (vlr-type \"a\") (vlr-notification r1)
(vlr-set-notification r1 'all-documents) (vlr-notification r1) (vlr-set-notification r1 'active-document-only)
(vlr-notification r1) (vlr-set-notification r1 'foo) (vlr-set-notification r1 nil) (vlr-set-notification r1 \"all-documents\")
(vlr-notification r1) (vlr-set-notification 5 'all-documents) (vlr-set-notification r1) (vlr-notification 5)
(vlr-notification nil) (setq o1 (vlr-object-reactor (list v1) \"own\" '((:vlr-modified . rf-co)))) (vlr-type o1) (vlr-owners o1)
(vlr-data o1) (vlr-reactions o1) (vlr-notification o1) (vlr-owner-add o1 v2) (vlr-owners o1) (vlr-owner-add o1 v2)
(vlr-owners o1) (vlr-owner-remove o1 v1) (vlr-owners o1) (vlr-owner-remove o1 v1) (vlr-owner-remove o1 v3) (vlr-owner-add o1 e1)
(vlr-owner-add o1 5) (vlr-owner-add o1 nil) (vlr-owner-remove o1 nil) (vlr-owner-remove o1 5) (vlr-owner-add o1)
(vlr-owner-add 5 v1) (vlr-owner-add r1 v1) (vlr-owners r1) (vlr-owner-remove r1 v1) (vlr-owners 5) (vlr-owners nil)
(vlr-owner-remove o1 v2) (vlr-owners o1) (vlr-added-p o1) (vlr-owner-add o1 v3) (vlr-owners o1)
(setq o2 (vlr-object-reactor nil nil '((:vlr-modified . rf-co)))) (vlr-owners o2) (vlr-added-p o2)
(setq o3 (vlr-object-reactor v1 nil '((:vlr-modified . rf-co))))
(setq o3 (vlr-object-reactor (list e1) nil '((:vlr-modified . rf-co))))
(setq o3 (vlr-object-reactor (list v1 v1) nil '((:vlr-modified . rf-co)))) (vlr-owners o3)
(setq o3 (vlr-object-reactor (list v1 5) nil '((:vlr-modified . rf-co)))) (setq o3 (vlr-object-reactor (list v1)))
(setq o3 (vlr-object-reactor (list v1) nil)) (setq o3 (vlr-object-reactor))
(setq o3 (vlr-object-reactor (list v1) nil '((:vlr-commandended . rf-cb))))
(setq o3 (vlr-object-reactor (list v1 v2 v3) nil '((:vlr-erased . rf-co) (:vlr-copied . rf-co)))) (vlr-owners o3)
(vlr-reactions o3) (vlr-remove o3) (vlr-owners o3) (vlr-added-p o3) (vlr-add o3) (vlr-owners o3) (vlr-pers-p o1) (vlr-pers o1)
(vlr-pers-p o1) (vlr-pers o1) (length (vlr-pers-list)) (vlr-pers-list o1) (vlr-pers-list 5) (vlr-pers-release o1)
(vlr-pers-p o1) (vlr-pers-release o1) (vlr-pers-list) (vlr-pers 5) (vlr-pers nil) (vlr-pers-p 5) (vlr-pers-p nil)
(vlr-pers-release 5) (vlr-pers r1) (vlr-pers-p r1) (vlr-pers-release r1) (vlr-current-reaction-name)
(vlr-current-reaction-name 5) (vlr-reaction-name) (vlr-reaction-names) (vlr-reaction-names :vlr-command-reactor)
(vlr-reaction-names :vlr-foo) (vlr-reaction-names 5) (vlr-reaction-names nil) (vlr-reaction-names r1) (vlr-remove-all 5)
(vlr-remove-all :vlr-foo) (vlr-remove-all \"a\") (vlr-remove-all :vlr-mouse-reactor) (vlr-remove-all :vlr-object-reactor)
(vlr-reactors :vlr-object-reactor) (vlr-added-p o1) (vlr-owners o1) (length (vlr-reactors))
(vlr-remove-all :vlr-command-reactor) (vlr-reactors) (vlr-remove-all) (vlr-remove-all nil) (vlr-add o1) (vlr-reactors)
(vlr-remove o1)"))
    (%reactors-give :autocad-2022 setup calls
                    "\"(:VLR-LINKER-REACTOR :VLR-EDITOR-REACTOR :VLR-ACDB-REACTOR :VLR-DOCMANAGER-REACTOR :VLR-COMMAND-REACTOR :VLR-LISP-REACTOR :VLR-DXF-REACTOR :VLR-DWG-REACTOR :VLR-INSERT-REACTOR :VLR-WBLOCK-REACTOR :VLR-SYSVAR-REACTOR :VLR-DEEPCLONE-REACTOR :VLR-XREF-REACTOR :VLR-UNDO-REACTOR :VLR-WINDOW-REACTOR :VLR-TOOLBAR-REACTOR :VLR-MOUSE-REACTOR :VLR-MISCELLANEOUS-REACTOR :VLR-OBJECT-REACTOR )\"
\"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"<:VLR-COMMAND-REACTOR>\" \"VLR-COMMAND-REACTOR\" \":VLR-COMMAND-REACTOR\" \"NIL\"
\"((:VLR-COMMANDWILLSTART . RF-CB) )\" \"T\" \"ACTIVE-DOCUMENT-ONLY\" \"ERROR\" \"NIL\" \"V?\" \"ERROR\" \"<:VLR-COMMAND-REACTOR>\" \"\\\"DATA\\\"\"
\"((:VLR-COMMANDCANCELLED . RF-CC) (:VLR-COMMANDENDED . RF-CB) )\" \"T\" \"NIL\"
\"((:VLR-COMMAND-REACTOR <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> ) )\"
\"((:VLR-COMMAND-REACTOR <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> ) )\"
\"((:VLR-COMMAND-REACTOR <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> ) )\" \"<:VLR-COMMAND-REACTOR>\" \"NIL\"
\"<:VLR-COMMAND-REACTOR>\" \"<:VLR-COMMAND-REACTOR>\" \"ERROR\" \"<:VLR-COMMAND-REACTOR>\" \"((:VLR-COMMANDENDED . RF-NOSUCH) )\"
\"<:VLR-COMMAND-REACTOR>\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"<:VLR-COMMAND-REACTOR>\"
\"((:VLR-COMMANDENDED . RF-CC) )\" \"ERROR\" \"1\" \"8\" \"8\" \"5\" \"5\" \"NIL\" \"NIL\" \"(1 \\\"A\\\" B )\" \"(1 \\\"A\\\" B )\" \"<:VLR-COMMAND-REACTOR>\"
\"<:VLR-COMMAND-REACTOR>\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"\\\"RF-CC\\\"\"
\"((:VLR-COMMANDENDED . RF-CC) (:VLR-COMMANDWILLSTART . RF-CB) )\" \"\\\"RF-CB\\\"\"
\"((:VLR-COMMANDENDED . RF-CB) (:VLR-COMMANDWILLSTART . RF-CB) )\" \"ERROR\"
\"((:VLR-COMMANDENDED . RF-CB) (:VLR-COMMANDWILLSTART . RF-CB) )\" \"ERROR\" \"ERROR\" \"ERROR\" \"\\\"RF-CB\\\"\" \"ERROR\" \"\\\"RF-NOSUCH\\\"\"
\"((:VLR-COMMANDFAILED . RF-NOSUCH) (:VLR-COMMANDENDED . RF-CB) (:VLR-COMMANDWILLSTART . RF-CB) )\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"((:VLR-COMMANDFAILED . RF-NOSUCH) (:VLR-COMMANDENDED . RF-CB) (:VLR-COMMANDWILLSTART . RF-CB) )\" \"ERROR\"
\"ERROR\" \"ERROR\" \"<:VLR-COMMAND-REACTOR>\" \"NIL\" \"NIL\" \"<:VLR-COMMAND-REACTOR>\" \":VLR-COMMAND-REACTOR\"
\"((:VLR-COMMANDFAILED . RF-NOSUCH) (:VLR-COMMANDENDED . RF-CB) (:VLR-COMMANDWILLSTART . RF-CB) )\" \"7\" \"<:VLR-COMMAND-REACTOR>\"
\"T\" \"NIL\" \"8\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ACTIVE-DOCUMENT-ONLY\" \"<:VLR-COMMAND-REACTOR>\" \"ALL-DOCUMENTS\" \"<:VLR-COMMAND-REACTOR>\" \"ACTIVE-DOCUMENT-ONLY\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ACTIVE-DOCUMENT-ONLY\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"<:VLR-OBJECT-REACTOR>\" \":VLR-OBJECT-REACTOR\" \"(V1 )\" \"\\\"OWN\\\"\"
\"((:VLR-MODIFIED . RF-CO) )\" \"ACTIVE-DOCUMENT-ONLY\" \"V2\" \"(V2 V1 )\" \"V2\" \"(V2 V1 )\" \"V1\" \"(V2 V1 )\" \"V1\" \"V3\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"V2\" \"(V2 V1 )\" \"T\" \"V3\" \"(V3 V2 V1 )\"
\"<:VLR-OBJECT-REACTOR>\" \"NIL\" \"T\" \"ERROR\" \"ERROR\" \"<:VLR-OBJECT-REACTOR>\" \"(V1 )\" \"ERROR\" \"<:VLR-OBJECT-REACTOR>\"
\"<:VLR-OBJECT-REACTOR>\" \"<:VLR-OBJECT-REACTOR>\" \"ERROR\" \"<:VLR-OBJECT-REACTOR>\" \"(V3 V2 V1 )\"
\"((:VLR-COPIED . RF-CO) (:VLR-ERASED . RF-CO) )\" \"<:VLR-OBJECT-REACTOR>\" \"(V3 V2 V1 )\" \"NIL\" \"<:VLR-OBJECT-REACTOR>\"
\"(V3 V2 V1 )\" \"NIL\" \"<:VLR-OBJECT-REACTOR>\" \"<:VLR-OBJECT-REACTOR>\" \"<:VLR-OBJECT-REACTOR>\" \"1\" \"(<:VLR-OBJECT-REACTOR> )\"
\"ERROR\" \"<:VLR-OBJECT-REACTOR>\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"<:VLR-COMMAND-REACTOR>\"
\"<:VLR-COMMAND-REACTOR>\" \"<:VLR-COMMAND-REACTOR>\" \"NIL\" \"ERROR\" nil \"ERROR\"
\"(:VLR-UNKNOWNCOMMAND :VLR-COMMANDWILLSTART :VLR-COMMANDENDED :VLR-COMMANDCANCELLED :VLR-COMMANDFAILED )\" \"ERROR\" \"ERROR\"
\"ERROR\" \"(:VLR-UNKNOWNCOMMAND :VLR-COMMANDWILLSTART :VLR-COMMANDENDED :VLR-COMMANDCANCELLED :VLR-COMMANDFAILED )\" \"ERROR\"
\"ERROR\" \"ERROR\" \"NIL\" nil \"NIL\" \"NIL\" \"(V3 V2 V1 )\" \"1\"
\"((:VLR-COMMAND-REACTOR <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> ) )\"
\"NIL\" \"NIL\" \"ERROR\" \"<:VLR-OBJECT-REACTOR>\" \"((:VLR-OBJECT-REACTOR <:VLR-OBJECT-REACTOR> ) )\" \"<:VLR-OBJECT-REACTOR>\"")
    (%reactors-give :bricscad-v25 setup calls
                    "\"(:VLR-EDITOR-REACTOR :VLR-COMMAND-REACTOR :VLR-MOUSE-REACTOR :VLR-LISP-REACTOR :VLR-DWG-REACTOR :VLR-DXF-REACTOR :VLR-MISCELLANEOUS-REACTOR :VLR-DEEPCLONE-REACTOR :VLR-SYSVAR-REACTOR :VLR-WINDOW-REACTOR :VLR-TOOLBAR-REACTOR :VLR-INSERT-REACTOR :VLR-WBLOCK-REACTOR :VLR-UNDO-REACTOR :VLR-DOCMANAGER-REACTOR :VLR-LINKER-REACTOR :VLR-XREF-REACTOR :VLR-OBJECT-REACTOR :VLR-ACDB-REACTOR )\"
\"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"<:VLR-COMMAND-REACTOR>\" \"VLR-COMMAND-REACTOR\" \":VLR-COMMAND-REACTOR\" \"NIL\"
\"((:VLR-COMMANDWILLSTART . RF-CB) )\" \"T\" \"ACTIVE-DOCUMENT-ONLY\" \"ERROR\" \"NIL\" \"V?\" \"ERROR\" \"<:VLR-COMMAND-REACTOR>\" \"\\\"DATA\\\"\"
\"((:VLR-COMMANDCANCELLED . RF-CC) (:VLR-COMMANDENDED . RF-CB) )\" \"T\" \"NIL\"
\"((:VLR-COMMAND-REACTOR <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> ) )\"
\"((:VLR-COMMAND-REACTOR <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> ) )\"
\"((:VLR-COMMAND-REACTOR <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> ) )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\"
\"<:VLR-COMMAND-REACTOR>\" \"((:VLR-COMMANDENDED . RF-NOSUCH) )\" \"<:VLR-COMMAND-REACTOR>\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\"
\"NIL\" \"<:VLR-COMMAND-REACTOR>\" \"((:VLR-COMMANDENDED . RF-CC) (:VLR-COMMANDENDED . RF-CB) )\" \"ERROR\" \"1\" \"5\" \"5\" \"5\" \"5\" \"NIL\"
\"NIL\" \"(1 \\\"A\\\" B )\" \"(1 \\\"A\\\" B )\" \"<:VLR-COMMAND-REACTOR>\" \"<:VLR-COMMAND-REACTOR>\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"RF-CC\" \"((:VLR-COMMANDWILLSTART . RF-CB) (:VLR-COMMANDENDED . RF-CC) )\" \"RF-CB\"
\"((:VLR-COMMANDWILLSTART . RF-CB) (:VLR-COMMANDENDED . RF-CB) )\" \"ERROR\"
\"((:VLR-COMMANDWILLSTART . RF-CB) (:VLR-COMMANDENDED . RF-CB) )\" \"ERROR\" \"ERROR\" \"ERROR\" \"RF-CB\" \"ERROR\" \"RF-NOSUCH\"
\"((:VLR-COMMANDWILLSTART . RF-CB) (:VLR-COMMANDENDED . RF-CB) (:VLR-COMMANDFAILED . RF-NOSUCH) )\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"((:VLR-COMMANDWILLSTART . RF-CB) (:VLR-COMMANDENDED . RF-CB) (:VLR-COMMANDFAILED . RF-NOSUCH) )\" \"ERROR\"
\"ERROR\" \"ERROR\" \"<:VLR-COMMAND-REACTOR>\" \"NIL\" \"NIL\" \"<:VLR-COMMAND-REACTOR>\" \":VLR-COMMAND-REACTOR\"
\"((:VLR-COMMANDWILLSTART . RF-CB) (:VLR-COMMANDENDED . RF-CB) (:VLR-COMMANDFAILED . RF-NOSUCH) )\" \"4\" \"<:VLR-COMMAND-REACTOR>\"
\"T\" \"NIL\" \"5\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ACTIVE-DOCUMENT-ONLY\" \"<:VLR-COMMAND-REACTOR>\" \"ALL-DOCUMENTS\" \"<:VLR-COMMAND-REACTOR>\" \"ACTIVE-DOCUMENT-ONLY\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ACTIVE-DOCUMENT-ONLY\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"<:VLR-OBJECT-REACTOR>\" \":VLR-OBJECT-REACTOR\" \"(V1 )\" \"\\\"OWN\\\"\"
\"((:VLR-MODIFIED . RF-CO) )\" \"ACTIVE-DOCUMENT-ONLY\" \"V2\" \"(V1 V2 )\" \"V2\" \"(V1 V2 )\" \"V1\" \"(V2 )\" \"V1\" \"V3\" \"ERROR\" \"ERROR\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"V2\" \"NIL\" \"T\" \"V3\" \"(V3 )\"
\"<:VLR-OBJECT-REACTOR>\" \"NIL\" \"T\" \"ERROR\" \"ERROR\" \"<:VLR-OBJECT-REACTOR>\" \"(V1 )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\"
\"<:VLR-OBJECT-REACTOR>\" \"(V1 V2 V3 )\" \"((:VLR-COPIED . RF-CO) (:VLR-ERASED . RF-CO) )\" \"<:VLR-OBJECT-REACTOR>\" \"(V1 V2 V3 )\"
\"NIL\" \"<:VLR-OBJECT-REACTOR>\" \"(V1 V2 V3 )\" \"NIL\" \"<:VLR-OBJECT-REACTOR>\" \"<:VLR-OBJECT-REACTOR>\" \"<:VLR-OBJECT-REACTOR>\" \"1\"
\"(<:VLR-OBJECT-REACTOR> )\" \"ERROR\" \"<:VLR-OBJECT-REACTOR>\" \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"<:VLR-COMMAND-REACTOR>\" \"<:VLR-COMMAND-REACTOR>\" \"<:VLR-COMMAND-REACTOR>\" \"NIL\" \"ERROR\" nil \"ERROR\"
\"(:VLR-COMMANDFAILED :VLR-COMMANDCANCELLED :VLR-COMMANDENDED :VLR-COMMANDWILLSTART :VLR-UNKNOWNCOMMAND )\" \"ERROR\" \"ERROR\"
\"ERROR\" \"(:VLR-COMMANDFAILED :VLR-COMMANDCANCELLED :VLR-COMMANDENDED :VLR-COMMANDWILLSTART :VLR-UNKNOWNCOMMAND )\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"((:VLR-OBJECT-REACTOR <:VLR-OBJECT-REACTOR> <:VLR-OBJECT-REACTOR> <:VLR-OBJECT-REACTOR> <:VLR-OBJECT-REACTOR> ) )\"
\"NIL\" \"NIL\" \"(V3 )\" \"1\"
\"((:VLR-COMMAND-REACTOR <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> <:VLR-COMMAND-REACTOR> ) )\"
\"NIL\" \"NIL\" \"NIL\" \"<:VLR-OBJECT-REACTOR>\" \"((:VLR-OBJECT-REACTOR <:VLR-OBJECT-REACTOR> ) )\" \"<:VLR-OBJECT-REACTOR>\"")))

(test reactors-in-order-and-called
  (let ((setup "(defun rf-a (rfa-x) (cons rfa-x nil))
(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((rf-r-p rfp-x) (strcat \"<\" (vl-prin1-to-string (vl-catch-all-apply 'vlr-data (rf-a rfp-x))) \">\")) (T (vl-prin1-to-string rfp-x))))
(defun rf-r-p (rfr-x) (wcmatch (strcase (vl-prin1-to-string (type rfr-x))) \"*VLR*\"))
(defun rf-v (rfv-x) (cond ((equal rfv-x v1) \"V1\") ((equal rfv-x v2) \"V2\") ((equal rfv-x v3) \"V3\") (T \"V?\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setq rf-log nil)
(defun rf-cb (rfc-r rfc-a) (setq rf-log (cons (list 'b (vlr-data rfc-r)) rf-log))) (defun rf-cc (rfc-r rfc-a) (setq rf-log (cons (list 'c (vlr-data rfc-r)) rf-log)))
(defun rf-co (rfc-o rfc-r rfc-a) (setq rf-log (cons (list 'o (vlr-data rfc-r) rfc-o) rf-log)))
(defun rf-cmd () (setq rf-log nil) (command \"_.POINT\" \"50,50\") (reverse rf-log))
(defun rf-col (rfk-v rfk-c) (setq rf-log nil) (vla-put-color rfk-v rfk-c) (reverse rf-log))
(defun rf-names (rfm-x) (if (= 'LIST (type rfm-x)) (mapcar '(lambda (rfm-y) (mapcar '(lambda (rfm-z) (if (rf-r-p rfm-z) (vlr-data rfm-z) rfm-z)) rfm-y)) rfm-x) rfm-x))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0)
(vl-catch-all-apply 'vlr-remove-all nil)
(setq v1 (vlax-ename->vla-object (progn (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 0.0 0.0))) (entlast)))
      v2 (vlax-ename->vla-object (progn (entmake '((0 . \"LINE\") (10 0.0 1.0 0.0) (11 1.0 1.0 0.0))) (entlast)))
      v3 (vlax-ename->vla-object (progn (entmake '((0 . \"LINE\") (10 0.0 2.0 0.0) (11 1.0 2.0 0.0))) (entlast))) e1 (entlast))
")
        (calls "(vlr-reaction-names :vlr-object-reactor) (setq o1 (vlr-object-reactor (list v1 v2) \"o1\" '((:vlr-modified . rf-co))))
(rf-col v1 1) (rf-col v2 1) (rf-col v3 1) (vlr-owner-remove o1 v1) (vlr-owners o1) (rf-col v1 2) (rf-col v2 2)
(vlr-owner-add o1 v3) (vlr-owners o1) (rf-col v3 2) (vlr-owner-add o1 v1) (vlr-owners o1) (rf-col v1 3) (vlr-remove o1)
(rf-col v2 3) (vlr-add o1) (rf-col v2 4) (rf-col v1 4) (vlr-owners o1) (vlr-owner-remove o1 v2) (vlr-owner-remove o1 v3)
(vlr-owner-remove o1 v1) (vlr-owners o1) (rf-col v1 5) (rf-col v2 5) (vlr-remove o1) (vlr-owner-add o1 v2) (vlr-owners o1)
(rf-col v2 6) (vlr-add o1) (rf-col v2 7) (vlr-remove o1)
(setq o2 (vlr-object-reactor (list v1 v2 v3) \"o2\" '((:vlr-modified . rf-co) (:vlr-erased . rf-co))))
(progn (setq rf-log nil) (vla-delete v3) (reverse rf-log)) (length (vlr-owners o2)) (vlr-owner-add o2 v3)
(length (vlr-owners o2)) (vlr-owner-remove o2 v3) (length (vlr-owners o2)) (rf-col v1 8) (vlr-remove o2) (setq v3 nil)
(setq r1 (vlr-command-reactor \"r1\" '((:vlr-commandwillstart . rf-cb))))
(setq r2 (vlr-command-reactor \"r2\" '((:vlr-commandwillstart . rf-cb))))
(setq r3 (vlr-command-reactor \"r3\" '((:vlr-commandwillstart . rf-cb)))) (vlr-reactors) (rf-cmd) (vlr-remove r2) (vlr-reactors)
(vlr-add r2) (vlr-reactors) (rf-cmd) (vlr-remove r1) (vlr-add r1) (vlr-reactors) (rf-cmd)
(setq l1 (vlr-lisp-reactor \"l1\" '((:vlr-lispended . rf-cb))))
(setq m1 (vlr-mouse-reactor \"m1\" '((:vlr-beginrightclick . rf-cb))))
(setq w1 (vlr-dwg-reactor \"w1\" '((:vlr-beginsave . rf-cb))))
(setq e1 (vlr-editor-reactor \"e1\" '((:vlr-commandwillstart . rf-cb))))
(setq d1 (vlr-docmanager-reactor \"d1\" '((:vlr-documentcreated . rf-cb))))
(setq s1 (vlr-sysvar-reactor \"s1\" '((:vlr-sysvarchanged . rf-cb)))) (vlr-add o1) (vlr-reactors)
(vlr-reactors :vlr-command-reactor :vlr-mouse-reactor) (vlr-reactors :vlr-mouse-reactor :vlr-command-reactor)
(vlr-reactors :vlr-mouse-reactor :vlr-mouse-reactor) (vlr-reactors :vlr-mouse-reactor 5) (vlr-reactors '(:vlr-mouse-reactor))
(vlr-reactors 'vlr-mouse-reactor) (vlr-reactors m1) (vlr-reactors nil :vlr-mouse-reactor) (rf-cmd)
(progn (setq rf-log nil) (setvar \"LTSCALE\" 1.5) (setvar \"LTSCALE\" 1.0) (reverse rf-log)) (vlr-remove-all :vlr-lisp-reactor)
(vlr-added-p l1) (vlr-remove-all 'vlr-mouse-reactor) (vlr-remove-all m1) (vlr-remove-all :vlr-mouse-reactor :vlr-dwg-reactor)
(vlr-remove-all) (vlr-reactors) (rf-cmd)
(setq r4 (vlr-command-reactor \"r4\" '((:vlr-commandwillstart . rf-cb) (:vlr-commandwillstart . rf-cc)))) (vlr-reactions r4)
(rf-cmd) (vlr-reaction-set r4 :vlr-commandwillstart 'rf-cc) (vlr-reactions r4) (rf-cmd) (vlr-remove r4)
(setq r5 (vlr-command-reactor \"r5\" '((:vlr-commandwillstart . \"rf-cb\")))) (vlr-reactions r5) (rf-cmd) (vlr-remove r5)
(setq r5 (vlr-command-reactor \"r5\" (list (cons :vlr-commandwillstart rf-cb)))) (type (cdar (vlr-reactions r5))) (rf-cmd)
(vlr-remove r5) (setq r5 (vlr-command-reactor \"r5\" '((:vlr-commandwillstart . (lambda (ra rb) (rf-cb ra rb)))))) (rf-cmd)
(vlr-remove r5)
(setq r5 (vlr-command-reactor \"r5\" (list (cons :vlr-commandwillstart (function (lambda (ra rb) (rf-cb ra rb))))))) (rf-cmd)
(vlr-remove r5) (setq r5 (vlr-command-reactor \"r5\" (list (cons :vlr-commandwillstart princ)))) (type (cdar (vlr-reactions r5)))
(vlr-remove r5) (setq r5 (vlr-command-reactor \"r5\" '((:vlr-commandwillstart . car)))) (vlr-reactions r5) (vlr-remove r5)
(setq r6 (vlr-command-reactor \"r6\" '((:vlr-commandwillstart . rf-cb) (:vlr-commandended . rf-cb) (:vlr-commandfailed . rf-cb))))
(vlr-reactions r6) (vlr-reaction-set r6 :vlr-commandended 'rf-cc) (vlr-reactions r6)
(vlr-reaction-set r6 :vlr-commandcancelled 'rf-cc) (vlr-reactions r6) (vlr-reaction-set r6 :vlr-commandended rf-cb)
(type (cdr (assoc :vlr-commandended (vlr-reactions r6)))) (vlr-reaction-set r6 :vlr-commandended '(lambda (ra rb) nil))
(vlr-reactions r6) (vlr-reaction-set r6 'vlr-commandended 'rf-cb) (vlr-reaction-set r6 \":vlr-commandended\" 'rf-cb)
(vlr-remove r6) (vlr-reaction-set r6 :vlr-commandended 'rf-cb) (vlr-reactions r6)
(setq r7 (vlr-command-reactor \"r7\" '((\":vlr-commandwillstart\" . rf-cb))))
(setq r7 (vlr-command-reactor \"r7\" '((vlr-commandwillstart . rf-cb))))
(setq r7 (vlr-command-reactor \"r7\" '((:vlr-commandwillstart . rf-cb) (:vlr-foo . rf-cb)))) (vlr-reactions r7)
(setq r7 (vlr-command-reactor \"r7\" '((:vlr-commandwillstart . rf-cb) 5)))
(setq r7 (vlr-command-reactor \"r7\" '((:vlr-commandwillstart . rf-cb) . 5))) (setq r7 (vlr-command-reactor \"r7\" 5))
(setq r7 (vlr-command-reactor \"r7\" '((5 . rf-cb)))) (setq r7 (vlr-command-reactor \"r7\" '(nil))) (vlr-reactors) (vlr-remove-all)
(vlr-set-notification r6 'all-documents) (vlr-notification r6) (vlr-set-notification r6 \"ALL-DOCUMENTS\")
(vlr-set-notification r6 :all-documents) (vlr-data-set r6 \"x\") (vlr-data r6)
(equal (vlr-document r6) (vla-get-activedocument (vlax-get-acad-object))) (vlr-document 5) (vlr-document) (vlr-trace-reaction)
(vlr-trace-reaction r6 1) (type vlr-trace-reaction) (type vlr-beep-reaction) (vlr-pers o1) (vlr-pers r6) (vlr-pers r5)
(vlr-pers-list) (vlr-pers-list r6) (vlr-pers-list o1) (vlr-pers-list r1) (vlr-pers-list nil) (vlr-pers-list \"a\")
(vlr-added-p o1) (vlr-pers-release o1) (vlr-pers-release r6) (vlr-pers-release r5) (vlr-pers-list) (type r1)
(vl-symbolp :vlr-command-reactor) (vlax-object-released-p r1) (= r1 r1) (equal r1 r2) (listp r1) (atom r1)
(eq (car (vlr-remove r1)) r1)"))
    (%reactors-give :autocad-2022 setup calls
                    "\"(:VLR-CANCELLED :VLR-COPIED :VLR-ERASED :VLR-UNERASED :VLR-GOODBYE :VLR-OPENEDFORMODIFY :VLR-MODIFIED :VLR-SUBOBJMODIFIED :VLR-MODIFYUNDONE :VLR-MODIFIEDXDATA :VLR-UNAPPENDED :VLR-REAPPENDED :VLR-OBJECTCLOSED )\"
\"<\\\"O1\\\">\" \"((O \\\"O1\\\" V1 ) )\" \"((O \\\"O1\\\" V2 ) )\" \"NIL\" \"V1\" \"(V2 V1 )\" \"((O \\\"O1\\\" V1 ) )\" \"((O \\\"O1\\\" V2 ) )\" \"V3\"
\"(V3 V2 V1 )\" \"((O \\\"O1\\\" V3 ) )\" \"V1\" \"(V3 V2 V1 )\" \"((O \\\"O1\\\" V1 ) )\" \"<\\\"O1\\\">\" \"NIL\" \"<\\\"O1\\\">\" \"((O \\\"O1\\\" V2 ) )\"
\"((O \\\"O1\\\" V1 ) )\" \"(V3 V2 V1 )\" \"V2\" \"V3\" \"V1\" \"(V3 V2 V1 )\" \"((O \\\"O1\\\" V1 ) )\" \"((O \\\"O1\\\" V2 ) )\" \"<\\\"O1\\\">\" \"V2\"
\"(V3 V2 V1 )\" \"NIL\" \"<\\\"O1\\\">\" \"((O \\\"O1\\\" V2 ) )\" \"<\\\"O1\\\">\" \"<\\\"O2\\\">\" \"((O \\\"O2\\\" V3 ) (O \\\"O2\\\" V3 ) )\" \"3\" \"V3\" \"3\" \"V3\"
\"3\" \"((O \\\"O2\\\" V1 ) )\" \"<\\\"O2\\\">\" \"NIL\" \"<\\\"R1\\\">\" \"<\\\"R2\\\">\" \"<\\\"R3\\\">\"
\"((:VLR-COMMAND-REACTOR <\\\"R3\\\"> <\\\"R2\\\"> <\\\"R1\\\"> ) )\" \"((B \\\"R1\\\" ) (B \\\"R2\\\" ) (B \\\"R3\\\" ) )\" \"<\\\"R2\\\">\"
\"((:VLR-COMMAND-REACTOR <\\\"R3\\\"> <\\\"R1\\\"> ) )\" \"<\\\"R2\\\">\" \"((:VLR-COMMAND-REACTOR <\\\"R2\\\"> <\\\"R3\\\"> <\\\"R1\\\"> ) )\"
\"((B \\\"R1\\\" ) (B \\\"R3\\\" ) (B \\\"R2\\\" ) )\" \"<\\\"R1\\\">\" \"<\\\"R1\\\">\" \"((:VLR-COMMAND-REACTOR <\\\"R1\\\"> <\\\"R2\\\"> <\\\"R3\\\"> ) )\"
\"((B \\\"R3\\\" ) (B \\\"R2\\\" ) (B \\\"R1\\\" ) )\" \"<\\\"L1\\\">\" \"<\\\"M1\\\">\" \"<\\\"W1\\\">\" \"<\\\"E1\\\">\" \"<\\\"D1\\\">\" \"<\\\"S1\\\">\" \"<\\\"O1\\\">\"
\"((:VLR-OBJECT-REACTOR <\\\"O1\\\"> ) (:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) (:VLR-SYSVAR-REACTOR <\\\"S1\\\"> ) (:VLR-DWG-REACTOR <\\\"W1\\\"> ) (:VLR-LISP-REACTOR <\\\"L1\\\"> ) (:VLR-COMMAND-REACTOR <\\\"R1\\\"> <\\\"R2\\\"> <\\\"R3\\\"> ) (:VLR-DOCMANAGER-REACTOR <\\\"D1\\\"> ) (:VLR-EDITOR-REACTOR <\\\"E1\\\"> ) )\"
\"((:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) (:VLR-COMMAND-REACTOR <\\\"R1\\\"> <\\\"R2\\\"> <\\\"R3\\\"> ) )\"
\"((:VLR-COMMAND-REACTOR <\\\"R1\\\"> <\\\"R2\\\"> <\\\"R3\\\"> ) (:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) )\"
\"((:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) (:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) )\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"((B \\\"R3\\\" ) (B \\\"R2\\\" ) (B \\\"R1\\\" ) (B \\\"E1\\\" ) )\" \"((B \\\"S1\\\" ) (B \\\"S1\\\" ) )\" \"((:VLR-LISP-REACTOR <\\\"L1\\\"> ) )\" \"NIL\"
\"ERROR\" \"ERROR\" \"((:VLR-DWG-REACTOR <\\\"W1\\\"> ) (:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) )\"
\"((:VLR-OBJECT-REACTOR <\\\"O1\\\"> ) (:VLR-SYSVAR-REACTOR <\\\"S1\\\"> ) (:VLR-COMMAND-REACTOR <\\\"R1\\\"> <\\\"R2\\\"> <\\\"R3\\\"> ) (:VLR-DOCMANAGER-REACTOR <\\\"D1\\\"> ) (:VLR-EDITOR-REACTOR <\\\"E1\\\"> ) )\"
\"NIL\" \"NIL\" \"<\\\"R4\\\">\" \"((:VLR-COMMANDWILLSTART . RF-CC) )\" \"((C \\\"R4\\\" ) )\" \"\\\"RF-CC\\\"\" \"((:VLR-COMMANDWILLSTART . RF-CC) )\"
\"((C \\\"R4\\\" ) )\" \"<\\\"R4\\\">\" \"<\\\"R5\\\">\" \"((:VLR-COMMANDWILLSTART . RF-CB) )\" \"((B \\\"R5\\\" ) )\" \"<\\\"R5\\\">\" \"ERROR\" \"SYM\" \"NIL\"
\"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"SYM\" \"NIL\" \"<\\\"R5\\\">\" \"((:VLR-COMMANDWILLSTART . CAR) )\" \"<\\\"R5\\\">\"
\"<\\\"R6\\\">\" \"((:VLR-COMMANDFAILED . RF-CB) (:VLR-COMMANDENDED . RF-CB) (:VLR-COMMANDWILLSTART . RF-CB) )\" \"\\\"RF-CC\\\"\"
\"((:VLR-COMMANDFAILED . RF-CB) (:VLR-COMMANDENDED . RF-CC) (:VLR-COMMANDWILLSTART . RF-CB) )\" \"\\\"RF-CC\\\"\"
\"((:VLR-COMMANDCANCELLED . RF-CC) (:VLR-COMMANDFAILED . RF-CB) (:VLR-COMMANDENDED . RF-CC) (:VLR-COMMANDWILLSTART . RF-CB) )\"
\"ERROR\" \"SYM\" \"ERROR\"
\"((:VLR-COMMANDCANCELLED . RF-CC) (:VLR-COMMANDFAILED . RF-CB) (:VLR-COMMANDENDED . RF-CC) (:VLR-COMMANDWILLSTART . RF-CB) )\"
\"ERROR\" \"ERROR\" \"<\\\"R6\\\">\" \"\\\"RF-CB\\\"\"
\"((:VLR-COMMANDCANCELLED . RF-CC) (:VLR-COMMANDFAILED . RF-CB) (:VLR-COMMANDENDED . RF-CB) (:VLR-COMMANDWILLSTART . RF-CB) )\"
\"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"\\\"X\\\"\"
\"\\\"X\\\"\" \"T\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"SUBR\" \"SUBR\" \"<\\\"O1\\\">\" \"<\\\"X\\\">\" \"<\\\"R5\\\">\" \"(<\\\"R5\\\"> <\\\"X\\\"> <\\\"O1\\\"> )\"
\"(<\\\"R5\\\"> <\\\"X\\\"> <\\\"O1\\\"> )\" \"(<\\\"R5\\\"> <\\\"X\\\"> <\\\"O1\\\"> )\" \"(<\\\"R5\\\"> <\\\"X\\\"> <\\\"O1\\\"> )\" \"(<\\\"R5\\\"> <\\\"X\\\"> <\\\"O1\\\"> )\"
\"ERROR\" \"NIL\" \"<\\\"O1\\\">\" \"<\\\"X\\\">\" \"<\\\"R5\\\">\" \"NIL\" \"VLR-COMMAND-REACTOR\" \"T\" \"ERROR\" \"T\" \"NIL\" \"NIL\" \"T\" \"NIL\"")
    (%reactors-give :bricscad-v25 setup calls
                    "\"(:VLR-SUBOBJMODIFIED :VLR-COPIED :VLR-OBJECTCLOSED :VLR-REAPPENDED :VLR-UNAPPENDED :VLR-MODIFIEDXDATA :VLR-MODIFYUNDONE :VLR-MODIFIED :VLR-OPENEDFORMODIFY :VLR-GOODBYE :VLR-UNERASED :VLR-ERASED :VLR-CANCELLED )\"
\"<\\\"O1\\\">\" \"((O \\\"O1\\\" V1 ) )\" \"((O \\\"O1\\\" V2 ) )\" \"NIL\" \"V1\" \"(V2 )\" \"NIL\" \"((O \\\"O1\\\" V2 ) )\" \"V3\" \"(V2 V3 )\"
\"((O \\\"O1\\\" V3 ) )\" \"V1\" \"(V2 V3 V1 )\" \"((O \\\"O1\\\" V1 ) )\" \"<\\\"O1\\\">\" \"NIL\" \"<\\\"O1\\\">\" \"((O \\\"O1\\\" V2 ) )\" \"((O \\\"O1\\\" V1 ) )\"
\"(V2 V3 V1 )\" \"V2\" \"V3\" \"V1\" \"NIL\" \"NIL\" \"NIL\" \"<\\\"O1\\\">\" \"V2\" \"(V2 )\" \"NIL\" \"<\\\"O1\\\">\" \"((O \\\"O1\\\" V2 ) )\" \"<\\\"O1\\\">\"
\"<\\\"O2\\\">\" \"((O \\\"O2\\\" V3 ) (O \\\"O2\\\" V3 ) )\" \"3\" \"V3\" \"3\" \"NIL\" \"2\" \"((O \\\"O2\\\" V1 ) )\" \"<\\\"O2\\\">\" \"NIL\" \"<\\\"R1\\\">\" \"<\\\"R2\\\">\"
\"<\\\"R3\\\">\" \"((:VLR-COMMAND-REACTOR <\\\"R1\\\"> <\\\"R2\\\"> <\\\"R3\\\"> ) )\" nil \"<\\\"R2\\\">\" \"((:VLR-COMMAND-REACTOR <\\\"R1\\\"> <\\\"R3\\\"> ) )\"
\"<\\\"R2\\\">\" \"((:VLR-COMMAND-REACTOR <\\\"R1\\\"> <\\\"R3\\\"> <\\\"R2\\\"> ) )\" nil \"<\\\"R1\\\">\" \"<\\\"R1\\\">\"
\"((:VLR-COMMAND-REACTOR <\\\"R3\\\"> <\\\"R2\\\"> <\\\"R1\\\"> ) )\" nil \"<\\\"L1\\\">\" \"<\\\"M1\\\">\" \"<\\\"W1\\\">\" \"<\\\"E1\\\">\" \"<\\\"D1\\\">\" \"<\\\"S1\\\">\"
\"<\\\"O1\\\">\"
\"((:VLR-OBJECT-REACTOR <\\\"O1\\\"> ) (:VLR-DOCMANAGER-REACTOR <\\\"D1\\\"> ) (:VLR-SYSVAR-REACTOR <\\\"S1\\\"> ) (:VLR-DWG-REACTOR <\\\"W1\\\"> ) (:VLR-LISP-REACTOR <\\\"L1\\\"> ) (:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) (:VLR-COMMAND-REACTOR <\\\"R3\\\"> <\\\"R2\\\"> <\\\"R1\\\"> ) (:VLR-EDITOR-REACTOR <\\\"E1\\\"> ) )\"
\"((:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) (:VLR-COMMAND-REACTOR <\\\"R3\\\"> <\\\"R2\\\"> <\\\"R1\\\"> ) )\"
\"((:VLR-COMMAND-REACTOR <\\\"R3\\\"> <\\\"R2\\\"> <\\\"R1\\\"> ) (:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) )\"
\"((:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) (:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) )\" \"((:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) )\" \"NIL\" \"NIL\" \"NIL\"
\"((:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) )\" nil \"((B \\\"S1\\\" ) (B \\\"S1\\\" ) )\" \"((:VLR-LISP-REACTOR <\\\"L1\\\"> ) )\" \"NIL\" \"NIL\" \"NIL\"
\"((:VLR-DWG-REACTOR <\\\"W1\\\"> ) (:VLR-MOUSE-REACTOR <\\\"M1\\\"> ) )\"
\"((:VLR-OBJECT-REACTOR <\\\"O1\\\"> ) (:VLR-DOCMANAGER-REACTOR <\\\"D1\\\"> ) (:VLR-SYSVAR-REACTOR <\\\"S1\\\"> ) (:VLR-COMMAND-REACTOR <\\\"R3\\\"> <\\\"R2\\\"> <\\\"R1\\\"> ) (:VLR-EDITOR-REACTOR <\\\"E1\\\"> ) )\"
\"NIL\" \"NIL\" \"<\\\"R4\\\">\" \"((:VLR-COMMANDWILLSTART . RF-CC) (:VLR-COMMANDWILLSTART . RF-CB) )\" \"((B \\\"R4\\\" ) )\" \"RF-CC\"
\"((:VLR-COMMANDWILLSTART . RF-CC) )\" \"((C \\\"R4\\\" ) )\" \"<\\\"R4\\\">\" \"<\\\"R5\\\">\" \"((:VLR-COMMANDWILLSTART . RF-CB) )\" \"NIL\"
\"<\\\"R5\\\">\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"NIL\" \"ERROR\" \"NIL\" \"ERROR\" \"ERROR\" \"<\\\"R5\\\">\"
\"((:VLR-COMMANDWILLSTART . CAR) )\" \"<\\\"R5\\\">\" \"<\\\"R6\\\">\"
\"((:VLR-COMMANDFAILED . RF-CB) (:VLR-COMMANDENDED . RF-CB) (:VLR-COMMANDWILLSTART . RF-CB) )\" \"RF-CC\"
\"((:VLR-COMMANDWILLSTART . RF-CB) (:VLR-COMMANDFAILED . RF-CB) (:VLR-COMMANDENDED . RF-CC) )\" \"RF-CC\"
\"((:VLR-COMMANDENDED . RF-CC) (:VLR-COMMANDFAILED . RF-CB) (:VLR-COMMANDWILLSTART . RF-CB) (:VLR-COMMANDCANCELLED . RF-CC) )\"
\"RF-CC\" \"SYM\" \"ERROR\"
\"((:VLR-COMMANDCANCELLED . RF-CC) (:VLR-COMMANDWILLSTART . RF-CB) (:VLR-COMMANDFAILED . RF-CB) (:VLR-COMMANDENDED . RF-CC) )\"
\"ERROR\" \"ERROR\" \"<\\\"R6\\\">\" \"RF-CB\"
\"((:VLR-COMMANDFAILED . RF-CB) (:VLR-COMMANDWILLSTART . RF-CB) (:VLR-COMMANDCANCELLED . RF-CC) (:VLR-COMMANDENDED . RF-CB) )\"
\"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"<\\\"R6\\\">\" \"ALL-DOCUMENTS\" \"ERROR\" \"ERROR\" \"\\\"X\\\"\"
\"\\\"X\\\"\" \"T\" \"ERROR\" \"ERROR\" nil nil \"SUBR\" \"SUBR\" \"<\\\"O1\\\">\" \"<\\\"X\\\">\" \"<\\\"R5\\\">\" \"NIL\" \"(<\\\"X\\\"> )\" \"(<\\\"O1\\\"> )\" \"NIL\" \"NIL\"
\"ERROR\" \"NIL\" \"<\\\"O1\\\">\" \"<\\\"X\\\">\" \"<\\\"R5\\\">\" \"NIL\" \"VLR-COMMAND-REACTOR\" \"T\" \"ERROR\" \"T\" \"NIL\" \"NIL\" \"T\" \"NIL\"")))

(test a-reactor-prints-its-type
  "Its slots lead to its document, and back: the message of an error with a reactor in it filled the memory."
  (is (string-equal "#<VLR-Command-Reactor>"
                    (princ-to-string (clautolisp.autolisp-runtime:make-reactor :kind :command)))))

(test an-owner-is-removed-where-no-product-is-followed
  (is (string-equal "0"
                    (%dialect-print :lax "(progn (vl-load-com) (entmake (list (cons 0 \"POINT\") (list 10 1.0 1.0 0.0)))
(setq v (vlax-ename->vla-object (entlast)) r (vlr-object-reactor (list v) nil nil)) (vlr-owner-remove r v) (length (vlr-owners r)))"))))
