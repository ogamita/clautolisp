(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

;;;; Keyboard command aliases: the specified tables
;;;; (autolisp-spec/documentation/aliases.sexp, spec: Commands, Keyboard
;;;; command aliases; cadtui-locale-probe-pgp-aliases).

(defun %alias (alias product locale &optional version)
  (cdr (assoc alias (clautolisp.cador::cador-command-alias-table product locale version)
              :test #'string=)))

(test command-alias-table-follows-locale-and-product
  ;; measured: AutoCAD 2022 fr-FR (Windows), AutoCAD 2026 / 2027 for Mac
  ;; (8 languages), BricsCAD V25 / V27 fr_FR and V27 en_US default.pgp
  (is (equal "LIGNE"    (%alias "L" :autocad "fr_FR")))
  (is (equal "LIGNE"    (%alias "L" :bricscad "fr_FR")))
  (is (equal "LINE"     (%alias "L" :bricscad "en_US")))
  (is (equal "LINE"     (%alias "L" :autocad "en_US")))
  (is (equal "LINIE"    (%alias "L" :autocad "de_DE")))
  (is (equal "-LAYER"   (%alias "-LA" :bricscad "en_US")))
  ;; acad.pgp defines CL twice: the later definition wins
  (is (equal "TRAITAXE" (%alias "CL" :autocad "fr_FR" 2022)))
  (is (equal "COMMANDLINE" (%alias "CL" :autocad "en_US")))
  (is (equal "COULEUR"  (%alias "CL" :bricscad "fr_FR")))
  (is (equal "CENTERLINE" (%alias "CL" :bricscad "en_US")))
  ;; an alias may be _-prefixed: AutoCAD 2022's French acad.pgp has _BMAKE
  (is (equal "BLOC" (%alias "_BMAKE" :autocad "fr_FR" 2022)))
  ;; external commands (DEL,DEL,8,...) are not aliases
  (is (null (%alias "DEL" :autocad "fr_FR")))
  (is (null (%alias "DEL" :bricscad "en_US"))))

(test command-alias-table-follows-the-dialect-version
  ;; the greatest version not above the one asked; the last without one
  (is (equal "TRAITAXE" (%alias "CL" :autocad "fr_FR" 2022)))
  (is (equal "TRAITAXE" (%alias "CL" :autocad "fr_FR" 2025)))
  (is (equal "COULEUR"  (%alias "CL" :autocad "fr_FR" 2026)))
  (is (null  (%alias "DETECTION" :autocad "fr_FR" 2026)))
  (is (equal "DETECTERBLOC" (%alias "DETECTION" :autocad "fr_FR" 2027)))
  (is (equal "DETECTERBLOC" (%alias "DETECTION" :autocad "fr_FR" 2030)))
  (is (equal "DETECTERBLOC" (%alias "DETECTION" :autocad "fr_FR")))
  ;; below every version: the first one
  (is (equal "TRAITAXE" (%alias "CL" :autocad "fr_FR" 2018)))
  ;; BricsCAD: VU is VUES on V25, VUE from V27; V26 takes V25's
  (is (equal "VUES" (%alias "VU" :bricscad "fr_FR" 25)))
  (is (equal "VUES" (%alias "VU" :bricscad "fr_FR" 26)))
  (is (equal "VUE"  (%alias "VU" :bricscad "fr_FR" 27)))
  (is (equal "VUE"  (%alias "VU" :bricscad "fr_FR"))))

(test command-alias-table-falls-back
  ;; a language finds its first locale; an unknown locale or none, en_US
  (is (equal "LIGNE" (%alias "L" :autocad "fr")))
  (is (equal "LINE"  (%alias "L" :autocad "pt_BR")))
  (is (equal "LINE"  (%alias "L" :autocad nil)))
  ;; de_DE has no BricsCAD table: AutoCAD's latest, whatever the version
  (is (equal (clautolisp.cador::cador-command-alias-table :autocad "de_DE")
             (clautolisp.cador::cador-command-alias-table :bricscad "de_DE" 25))))

(test command-alias-tables-are-well-formed
  (loop for (locale . products) in clautolisp.cador::*command-alias-tables*
        do (is (stringp locale))
           (loop for (product . versions) in products
                 for numbers = (mapcar #'car versions)
                 do (is (member product '(:autocad :bricscad)))
                    (is (and (every #'integerp numbers)
                             (equal numbers (sort (copy-list numbers) #'<)))
                        "~A ~A versions ~S" locale product numbers)
                    (loop for (version . table) in versions
                          do (is (plusp (length table)) "~A ~A ~A empty" locale product version)
                             (is (= (length table)
                                    (length (remove-duplicates table :key #'car :test #'string=)))
                                 "~A ~A ~A has a duplicate alias" locale product version)
                             (loop for (alias . command) in table
                                   do (is (and (stringp alias) (plusp (length alias))
                                               (string= alias (string-upcase alias)))
                                          "~A ~A ~A alias ~S" locale product version alias)
                                      (is (and (stringp command) (plusp (length command))
                                               (string= command (string-upcase command)))
                                          "~A ~A ~A command ~S" locale product version command))))))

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
