(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

;;;; Keyboard command aliases: the specified tables
;;;; (autolisp-spec/documentation/aliases.sexp, spec: Commands, Keyboard
;;;; command aliases; cadtui-locale-probe-pgp-aliases).

(defun %alias (alias product locale)
  (cdr (assoc alias (clautolisp.cador::cador-command-alias-table product locale)
              :test #'string=)))

(test command-alias-table-follows-locale-and-product
  ;; measured: AutoCAD 2022 fr-FR acad.pgp, BricsCAD V27 fr_FR / en_US default.pgp
  (is (equal "LIGNE"    (%alias "L" :autocad "fr_FR")))
  (is (equal "LIGNE"    (%alias "L" :bricscad "fr_FR")))
  (is (equal "LINE"     (%alias "L" :bricscad "en_US")))
  (is (equal "-LAYER"   (%alias "-LA" :bricscad "en_US")))
  ;; AutoCAD's acad.pgp defines CL twice: the later definition wins
  (is (equal "TRAITAXE" (%alias "CL" :autocad "fr_FR")))
  (is (equal "COULEUR"  (%alias "CL" :bricscad "fr_FR")))
  (is (equal "CENTERLINE" (%alias "CL" :bricscad "en_US")))
  ;; an alias may be _-prefixed: AutoCAD 2022's French acad.pgp has _BMAKE
  (is (equal "BLOC" (%alias "_BMAKE" :autocad "fr_FR")))
  ;; external commands (DEL,DEL,8,...) are not aliases
  (is (null (%alias "DEL" :autocad "fr_FR")))
  (is (null (%alias "DEL" :bricscad "en_US"))))

(test command-alias-table-falls-back
  ;; a language finds its first locale; an unknown locale or none, en_US
  (is (equal "LIGNE" (%alias "L" :autocad "fr")))
  (is (equal "LINE"  (%alias "L" :autocad "de_DE")))
  (is (equal "LINE"  (%alias "L" :autocad nil)))
  ;; en_US has no AutoCAD table yet: BricsCAD's
  (is (eq (clautolisp.cador::cador-command-alias-table :bricscad "en_US")
          (clautolisp.cador::cador-command-alias-table :autocad "en_US"))))

(test command-alias-tables-are-well-formed
  (loop for (locale . products) in clautolisp.cador::*command-alias-tables*
        do (is (stringp locale))
           (loop for (product . table) in products
                 do (is (member product '(:autocad :bricscad)))
                    (is (plusp (length table)) "~A ~A empty" locale product)
                    (is (= (length table)
                           (length (remove-duplicates table :key #'car :test #'string=)))
                        "~A ~A has a duplicate alias" locale product)
                    (loop for (alias . command) in table
                          do (is (and (stringp alias) (plusp (length alias))
                                      (string= alias (string-upcase alias)))
                                 "~A ~A alias ~S" locale product alias)
                             (is (and (stringp command) (plusp (length command))
                                      (string= command (string-upcase command)))
                                 "~A ~A command ~S" locale product command)))))

(test command-alias-data-is-the-specification-s
  ;; cador/data/aliases.sexp is a copy of the normative file; both are
  ;; written by scripts/pgp-to-aliases-sexp.py. Checked when the spec is
  ;; there (a source checkout).
  (let ((ours (asdf:system-relative-pathname "clautolisp" "cador/data/aliases.sexp"))
        (spec (asdf:system-relative-pathname
               "clautolisp" "../autolisp-spec/documentation/aliases.sexp")))
    (if (probe-file spec)
        (is (string= (uiop:read-file-string ours :external-format :utf-8)
                     (uiop:read-file-string spec :external-format :utf-8))
            "cador/data/aliases.sexp differs from the spec's: re-run scripts/pgp-to-aliases-sexp.py")
        (pass "no spec tree"))))

(test cador-session-command-aliases-install-and-restore
  (let ((host (clautolisp.cador:make-cador)))
    (is (eq :specified (clautolisp.cador::cador-session-command-aliases host)))
    (is (plusp (length (clautolisp.autolisp-host:host-command-aliases host))))
    (setf (clautolisp.autolisp-host:host-command-aliases host) '(("ZZ" . "ZOOM")))
    (is (equal '(("ZZ" . "ZOOM")) (clautolisp.autolisp-host:host-command-aliases host)))
    (setf (clautolisp.autolisp-host:host-command-aliases host) nil)
    (is (null (clautolisp.autolisp-host:host-command-aliases host)))
    (setf (clautolisp.autolisp-host:host-command-aliases host) :specified)
    (is (plusp (length (clautolisp.autolisp-host:host-command-aliases host))))))
