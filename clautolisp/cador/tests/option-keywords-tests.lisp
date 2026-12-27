(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

;;;; Command option keywords: the specified tables
;;;; (autolisp-spec/documentation/option-keywords.sexp, spec: Commands,
;;;; Command option keywords; cadtui-locale-option-keywords).

(defun %optkw-entry (command keyword product locale &optional version)
  (find keyword (clautolisp.cador::cador-option-keyword-table product locale command version)
        :key #'first :test #'string-equal))

(defun %optkw (command keyword product locale &optional version)
  (second (%optkw-entry command keyword product locale version)))

(test option-keyword-table-holds-the-measured-prompts
  ;; measured: AutoCAD 2022 fr-FR and BricsCAD V25 fr_FR (Windows)
  (is (equal "aNnuler" (%optkw "_CHAMFER" "Undo" :autocad "fr_FR" 2022)))
  (is (equal "Ecart"   (%optkw "_CHAMFER" "Distance" :autocad "fr_FR" 2022)))
  (is (equal "Par"     (%optkw "_OFFSET" "Through" :autocad "fr_FR" 2022)))
  (is (equal "ETendu"  (%optkw "_ZOOM" "Extents" :autocad "fr_FR" 2022)))
  (is (equal "étendu (ET)" (%optkw "_ZOOM" "Extents" :bricscad "fr_FR" 25)))
  (is (eq :measured (third (%optkw-entry "_CHAMFER" "Undo" :autocad "fr_FR" 2022))))
  ;; the command name may be given bare, in any case
  (is (equal "Par" (%optkw "offset" "through" :autocad "fr_FR" 2022)))
  (is (equal "Par" (%optkw "._OFFSET" "Through" :autocad "fr_FR" 2022))))

(test option-keyword-table-holds-the-v27-measured-pairs
  ;; measured: BricsCAD V27.1.07 en_US against V27.1.05 fr_FR (Windows),
  ;; paired by position (probe-results/optkw/fr_FR/bricscad-v27-windows-paired.sexp)
  ;; V27 changed V25's spelling; V25 keeps its own
  (is (equal "étendue (ET)" (%optkw "_ZOOM" "Extents" :bricscad "fr_FR" 27)))
  (is (equal "étendu (ET)" (%optkw "_ZOOM" "Extents" :bricscad "fr_FR" 25)))
  (is (eq :measured (third (%optkw-entry "_ZOOM" "Extents" :bricscad "fr_FR" 27))))
  ;; an existing international spelling is kept: "In", not "zoom In"
  (is (equal "zoom Avant" (%optkw "_ZOOM" "In" :bricscad "fr_FR" 27)))
  ;; the "(?)" option, measured in English: at V27 and, the French text
  ;; being V25's, at V25 too
  (dolist (version '(25 27))
    (is (equal "sélectionner les options (?)"
               (%optkw "_TRIM" "selection options (?)" :bricscad "fr_FR" version))
        "TRIM ~A" version))
  (is (equal "sélectionner les options (?)"
             (%optkw "_MOVE" "selection options (?)" :bricscad "fr_FR" 27)))
  ;; the selection modes "?" lists, under the pseudo command _SELECT
  (is (equal "Dans la Fenêtre" (%optkw "_SELECT" "inside Window" :bricscad "fr_FR" 27)))
  ;; measured at a deeper prompt (2026-12-22)
  (is (equal "Dégradé" (%optkw "_-HATCH" "Gradient" :bricscad "fr_FR" 27)))
  (is (eq :measured (third (%optkw-entry "_-HATCH" "Gradient" :bricscad "fr_FR" 27))))
  ;; a documented keyword no measured prompt shows stays
  (is (eq :documented (third (%optkw-entry "_-HATCH" "Nested" :bricscad "fr_FR" 27)))))

(test option-keyword-table-holds-the-documented-keywords
  ;; read off the vendors' command references, paired by option id
  (is (equal "Grenzen" (%optkw "_ZOOM" "Extents" :autocad "de_DE" 2026)))
  (is (equal "通過点(T)" (%optkw "_OFFSET" "Through" :autocad "ja_JP" 2026)))
  (is (equal "Радиус" (%optkw "_CIRCLE" "Radius" :autocad "ru_RU")))
  (is (equal "Quitter" (%optkw "_OFFSET" "Exit" :autocad "fr_FR" 2022)))
  (is (equal "Deux côtés" (%optkw "_OFFSET" "Both Sides" :bricscad "fr_FR" 25)))
  ;; Bricsys's ZOOM page lists its options without ids: paired by position
  (is (equal "Grenzen" (%optkw "_ZOOM" "Extents" :bricscad "de_DE" 27)))
  (is (eq :documented (third (%optkw-entry "_LAYISO" "Off" :autocad "fr_FR" 2022))))
  ;; a heading that is a prompt, not a keyword, is not kept
  (is (null (%optkw-entry "_OFFSET" "Enter offset distance" :bricscad "fr_FR" 25)))
  ;; an identity keyword is not listed: Multiple is Multiple in French
  (is (null (%optkw-entry "_OFFSET" "Multiple" :bricscad "fr_FR" 25))))

(test option-keyword-table-follows-the-dialect-version
  ;; below every version: the first (2021's reference, documented);
  ;; 2022: the measured prompt; none asked: the last
  (is (equal "Annuler" (%optkw "_CHAMFER" "Undo" :autocad "fr_FR" 2018)))
  (is (equal "aNnuler" (%optkw "_CHAMFER" "Undo" :autocad "fr_FR" 2022)))
  (is (equal "aNnuler" (%optkw "_CHAMFER" "Undo" :autocad "fr_FR")))
  ;; a measurement holds at later versions while the reference does not
  ;; change the option
  (is (equal "aNnuler" (%optkw "_CHAMFER" "Undo" :autocad "fr_FR" 2026)))
  (is (equal "mUltiple" (%optkw "_CHAMFER" "Multiple" :autocad "fr_FR" 2026)))
  ;; the deeper prompts too (2026-12-22)
  (is (equal "annUler" (%optkw "_OFFSET" "Undo" :autocad "fr_FR" 2022)))
  (is (equal "annUler" (%optkw "_OFFSET" "Undo" :autocad "fr_FR" 2026))))

(test option-keyword-table-has-no-translation-to-offer
  ;; en_US, an unknown locale, an unknown command: no entry (identity)
  (is (null (clautolisp.cador::cador-option-keyword-table :autocad "en_US" "_OFFSET")))
  (is (null (clautolisp.cador::cador-option-keyword-table :autocad "xx_XX" "_OFFSET")))
  (is (null (clautolisp.cador::cador-option-keyword-table :autocad nil "_OFFSET")))
  (is (null (clautolisp.cador::cador-option-keyword-table :autocad "fr_FR" "_NOSUCHCOMMAND")))
  ;; a language finds its first locale
  (is (equal "Par" (%optkw "_OFFSET" "Through" :autocad "fr" 2022))))

(test option-keyword-tables-are-well-formed
  (loop for (locale . products) in clautolisp.cador::*option-keyword-tables*
        do (is (stringp locale))
           (loop for (product . commands) in products
                 do (is (member product '(:autocad :bricscad)))
                    (loop for (command . versions) in commands
                          for numbers = (mapcar #'car versions)
                          do (is (and (stringp command) (char= #\_ (char command 0))
                                      (string= command (string-upcase command)))
                                 "~A ~A command ~S" locale product command)
                             (is (and (every #'integerp numbers)
                                      (equal numbers (sort (copy-list numbers) #'<)))
                                 "~A ~A ~A versions ~S" locale product command numbers)
                             (loop for (version . entries) in versions
                                   do (loop for entry in entries
                                            do (is (and (= 3 (length entry))
                                                        (stringp (first entry))
                                                        (plusp (length (first entry)))
                                                        (stringp (second entry))
                                                        (plusp (length (second entry)))
                                                        (member (third entry)
                                                                '(:measured :documented)))
                                                   "~A ~A ~A ~A entry ~S"
                                                   locale product command version entry)))))))

(test option-keyword-data-is-the-specification-s
  ;; cador/data/option-keywords.sexp is a copy of the normative file; both
  ;; are written by scripts/docscan-extract.py.
  (let ((ours (asdf:system-relative-pathname "clautolisp" "cador/data/option-keywords.sexp"))
        (spec (asdf:system-relative-pathname
               "clautolisp" "../autolisp-spec/documentation/option-keywords.sexp")))
    (if (probe-file spec)
        (is (string= (uiop:read-file-string ours :external-format :utf-8)
                     (uiop:read-file-string spec :external-format :utf-8))
            "cador/data/option-keywords.sexp differs from the spec's: re-run scripts/docscan-extract.py")
        (pass "no spec tree"))))
