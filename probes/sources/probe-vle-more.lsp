;;; probe-vle-more.lsp -- the BricsCAD predefined operators clautolisp lacked
;;; (deferred-bricscad-predefined-operators-missing, 2026-12-10).
;;;
;;; Measures the undocumented ones (vle-set-cassoc, vle-find, vle-remove-idx,
;;; vle-replace, vle-entgetold, vle-getboundingbox, vl-ucs-*), the binary
;;; read / write family's round trip and end of file, and vl-sysvar-*.
;;;
;;; Optional: set PM-FILE to an open write stream and PM-TMP to a scratch
;;; file path before loading; each line also goes to the command line.

(if (not (boundp 'pm-file)) (setq pm-file nil))
(if (not (boundp 'pm-tmp)) (setq pm-tmp nil))

(defun pm-emit (line)
  (if pm-file (write-line line pm-file))
  (princ line) (terpri))

(defun pm-show (v)
  (if (vl-catch-all-error-p v)
      (strcat "ERROR: " (vl-catch-all-error-message v))
      (strcat (vl-prin1-to-string v) " [" (vl-prin1-to-string (type v)) "]")))

(defun pm-case (label text)
  (pm-emit (strcat "PROBE-VLEMORE " label " | " text " => "
                   (pm-show (vl-catch-all-apply 'eval (list (read text)))))))

(pm-emit (strcat "PROBE-VLEMORE BEGIN " (getvar "ACADVER") " " (vl-prin1-to-string (getvar "_VERNUM"))))

;; --- arity: what each answers to no argument and to too many ------------
(foreach name '("vle-cassoc" "vle-get-cassoc" "vle-set-cassoc" "vle-get-cadrassoc"
                "vle-get-cdrassoc" "vle-entgetold" "vle-find" "vle-getboundingbox"
                "vle-remove-idx" "vle-replace" "vl-sysvar-list" "vl-sysvar-p"
                "vl-sysvar-read-only-p" "vl-ucs-entity" "vl-ucs-previous" "vl-ucs-view"
                "vl-ucs-world")
  (pm-case (strcat "type " name) (strcat "(type " name ")"))
  (pm-case (strcat "arity0 " name) (strcat "(" name ")"))
  (pm-case (strcat "arity5 " name) (strcat "(" name " 1 2 3 4 5)")))

;; --- the cassoc family ---------------------------------------------------
(setq pm-al '((1 . "a") (2 . "b") (11 (1 2 3)) (2 . "dup")))
(pm-case "cassoc" "(vle-cassoc 2 pm-al)")
(pm-case "get-cassoc" "(vle-get-cassoc 2 pm-al)")
(pm-case "get-cdrassoc" "(vle-get-cdrassoc 11 pm-al)")
(pm-case "get-cadrassoc" "(vle-get-cadrassoc 11 pm-al)")
(pm-case "cassoc-missing" "(vle-cassoc 9 pm-al)")
(pm-case "set-cassoc 3" "(vle-set-cassoc 2 pm-al \"z\")")
(pm-case "set-cassoc 3b" "(vle-set-cassoc pm-al 2 \"z\")")
(pm-case "set-cassoc 3c" "(vle-set-cassoc 2 \"z\" pm-al)")
(pm-case "set-cassoc missing" "(vle-set-cassoc 9 pm-al \"z\")")
(pm-case "set-cassoc list" "(vle-set-cassoc 11 pm-al '(4 5 6))")
(pm-case "after set-cassoc, pm-al unchanged?" "pm-al")

;; --- vle-find / vle-remove-idx / vle-replace ------------------------------
(foreach text '("(vle-find \"b\" '(\"a\" \"b\" \"c\"))" "(vle-find '(\"a\" \"b\" \"c\") \"b\")"
                "(vle-find 2 '(1 2 3 2))" "(vle-find '(1 2 3 2) 2)" "(vle-find 9 '(1 2 3))"
                "(vle-find \"lo\" \"hello\")" "(vle-find \"hello\" \"lo\")"
                "(vle-find 'b '(a b c))" "(vle-find 2 '(1 2 3) 0)"
                "(vle-remove-idx '(a b c d) 1)" "(vle-remove-idx 1 '(a b c d))"
                "(vle-remove-idx '(a b c d) 0)" "(vle-remove-idx '(a b c d) 9)"
                "(vle-remove-idx '(a b c d) -1)" "(vle-remove-idx '(a b c d) '(1 2))"
                "(vle-replace '(a b c b) 'b 'x)" "(vle-replace 'b 'x '(a b c b))"
                "(vle-replace '(a b c b) 'x 'b)" "(vle-replace \"hello\" \"l\" \"L\")"
                "(vle-replace '(1 2 3) 1 9)" "(vle-replace '(a (b) c) '(b) 'x)")
  (pm-case "list-fn" text))

;; --- entities: vle-entgetold, vle-getboundingbox --------------------------
(setq pm-line (entmakex '((0 . "LINE") (8 . "0") (10 1.0 2.0 0.0) (11 11.0 7.0 0.0))))
(setq pm-circle (entmakex '((0 . "CIRCLE") (8 . "0") (10 5.0 5.0 0.0) (40 . 2.0))))
(pm-case "entgetold line" "(vle-entgetold pm-line)")
(pm-case "entgetold = entget" "(equal (vle-entgetold pm-line) (entget pm-line))")
(pm-case "entgetold apps" "(vle-entgetold pm-line '(\"*\"))")
(pm-case "bbox line" "(vle-getboundingbox pm-line)")
(pm-case "bbox circle" "(vle-getboundingbox pm-circle)")
(pm-case "bbox vla" "(vle-getboundingbox (vlax-ename->vla-object pm-circle))")
(pm-case "geomextents circle" "(vle-getgeomextents pm-circle)")
(pm-case "bbox nil" "(vle-getboundingbox nil)")

;; --- vl-sysvar-* ---------------------------------------------------------
(foreach text '("(vl-sysvar-p \"OSMODE\")" "(vl-sysvar-p \"osmode\")" "(vl-sysvar-p 'osmode)"
                "(vl-sysvar-p \"NOSUCHVAR\")" "(vl-sysvar-p 42)"
                "(vl-sysvar-read-only-p \"ACADVER\")" "(vl-sysvar-read-only-p \"OSMODE\")"
                "(vl-sysvar-read-only-p \"NOSUCHVAR\")" "(vl-sysvar-read-only-p 'dwgname)"
                "(type (vl-sysvar-list))" "(length (vl-sysvar-list))"
                "(car (vl-sysvar-list))" "(if (member \"OSMODE\" (vl-sysvar-list)) T)"
                "(if (member \"USERI1\" (vl-sysvar-list)) T)"
                "(equal (vl-sysvar-list) (acad_strlsort (vl-sysvar-list)))")
  (pm-case "sysvar" text))

;; --- vl-ucs-*: what each returns and does to the UCS ------------------------
(defun pm-ucs () (list (getvar "UCSORG") (getvar "UCSXDIR") (getvar "UCSYDIR") (getvar "WORLDUCS")))
(pm-case "ucs at start" "(pm-ucs)")
(pm-case "ucs-world" "(list (vl-ucs-world) (pm-ucs))")
(command "_.UCS" "_O" "3,4,0")
(command "_.UCS" "_Z" "30")
(pm-case "ucs after UCS O 3,4 Z 30" "(pm-ucs)")
(pm-case "ucs-previous" "(list (vl-ucs-previous) (pm-ucs))")
(pm-case "ucs-previous again" "(list (vl-ucs-previous) (pm-ucs))")
(pm-case "ucs-world 2" "(list (vl-ucs-world) (pm-ucs))")
(pm-case "ucs-view" "(list (vl-ucs-view) (pm-ucs))")
(pm-case "ucs-world 3" "(list (vl-ucs-world) (pm-ucs))")
(setq pm-tilted (entmakex '((0 . "CIRCLE") (8 . "0") (10 0.0 0.0 0.0) (40 . 1.0) (210 0.0 1.0 0.0))))
(pm-case "ucs-entity line" "(list (vl-ucs-entity pm-line) (pm-ucs))")
(pm-case "ucs-entity tilted circle" "(list (vl-ucs-entity pm-tilted) (pm-ucs))")
(pm-case "ucs-entity nil" "(list (vl-ucs-entity nil) (pm-ucs))")
(pm-case "ucs-entity vla" "(list (vl-ucs-entity (vlax-ename->vla-object pm-circle)) (pm-ucs))")
(pm-case "ucs-world end" "(list (vl-ucs-world) (pm-ucs))")

;; --- binary read / write --------------------------------------------------
(if pm-tmp
  (progn
    (setq pm-f (open pm-tmp "wb"))
    (pm-emit (strcat "PROBE-VLEMORE open wb => " (vl-prin1-to-string (type pm-f))))
    (foreach text '("(vle-write-int8 pm-f -1)" "(vle-write-uint8 pm-f 255)"
                    "(vle-write-int16 pm-f -2)" "(vle-write-int16-be pm-f 258)"
                    "(vle-write-uint16 pm-f 65535)" "(vle-write-int32 pm-f -3)"
                    "(vle-write-int32-be pm-f 16909060)" "(vle-write-uint32 pm-f 4294967295)"
                    "(vle-write-int64 pm-f -4)" "(vle-write-uint64-be pm-f 1)"
                    "(vle-write-float pm-f 1.5)" "(vle-write-double pm-f -2.25)"
                    "(vle-write-double-be pm-f 0.1)" "(vle-write-string pm-f \"abc\" 0)"
                    "(vle-write-string pm-f \"hello\" 3)" "(vle-write-string pm-f \"x\" 4)"
                    "(vle-write-int8 pm-f 300)" "(vle-write-uint8 pm-f -1)"
                    "(vle-write-int8 pm-f 1.0)" "(vle-write-float pm-f 7)")
      (pm-case "write" text))
    (close pm-f)
    (setq pm-f (open pm-tmp "rb"))
    (foreach text '("(vle-read-int8 pm-f)" "(vle-read-uint8 pm-f)" "(vle-read-int16 pm-f)"
                    "(vle-read-int16-be pm-f)" "(vle-read-uint16 pm-f)" "(vle-read-int32 pm-f)"
                    "(vle-read-int32-be pm-f)" "(vle-read-uint32 pm-f)" "(vle-read-int64 pm-f)"
                    "(vle-read-uint64-be pm-f)" "(vle-read-float pm-f)" "(vle-read-double pm-f)"
                    "(vle-read-double-be pm-f)" "(vle-read-string pm-f 0)"
                    "(vle-read-string pm-f 3)" "(vle-read-string pm-f 4)"
                    "(vle-read-uint8 pm-f)" "(vle-read-uint8 pm-f)" "(vle-read-uint8 pm-f)"
                    "(vle-read-uint8 pm-f)" "(vle-read-int8 pm-f)" "(vle-read-int32 pm-f)"
                    "(vle-read-string pm-f 0)" "(vle-read-string pm-f 2)" "(read-char pm-f)")
      (pm-case "read" text))
    (close pm-f)
    ;; Text functions on a binary handle, and binary ones on a text handle.
    (setq pm-f (open pm-tmp "w")) (write-line "AB" pm-f) (close pm-f)
    (setq pm-f (open pm-tmp "r"))
    (pm-case "binary on text handle" "(vle-read-uint8 pm-f)")
    (close pm-f)
    (setq pm-f (open pm-tmp "rb"))
    (pm-case "read-line on rb" "(read-line pm-f)")
    (pm-case "read-char on rb" "(read-char pm-f)")
    (close pm-f)
    (setq pm-f (open pm-tmp "ab"))
    (pm-emit (strcat "PROBE-VLEMORE open ab => " (vl-prin1-to-string (type pm-f))))
    (if pm-f (progn (vle-write-uint8 pm-f 67) (close pm-f)))
    (setq pm-f (open pm-tmp "rb"))
    (pm-case "after ab" "(list (vle-read-string pm-f 0))")
    (close pm-f)
    (pm-case "write on closed" "(vle-write-int8 pm-f 1)")
    (pm-case "read on nil" "(vle-read-int8 nil)")))
(pm-emit "PROBE-VLEMORE END")
