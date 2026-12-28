(in-package #:clautolisp.alv)

(defun check-rule (id positive negative unknown)
  (dolist (dialect '("strict" "bricscad-v26"))
    (dolist (source (list positive negative unknown))
      (let* ((a (analyze-string source :dialect dialect :advanced t))
             (hit (find id (analysis-diagnostics a) :test #'equal :key #'finding-id)))
        (unless (if (equal positive source) (and hit (finding-span hit)) (null hit))
          (error "Unexpected ~A for ~A under ~A" id source dialect))))))

(defun option-advice (text &optional (dialect "autocad-2022"))
  (loop for f in (analysis-diagnostics
                  (analyze-string text :dialect dialect
                                  :migration '(:portability t :option-locale "fr_FR")))
        when (equal (finding-id f) "ALV-CMD-002")
          collect (getf (first (finding-suggestions f)) :expression)))

(defun command-hit (id source &optional (dialect "autocad-2022"))
  (find id (analysis-diagnostics (analyze-string source :dialect dialect :advanced t))
        :key #'finding-id :test #'equal))

(defun drawing-hit (id source facts &optional (target "bricscad-v26"))
  (find id (analysis-diagnostics
            (analyze-string source :dialect target :advanced (list :command-facts facts)))
        :key #'finding-id :test #'equal))

(defun portable-hit (id source facts target)
  (find id (analysis-diagnostics
            (analyze-string source :dialect target
                            :migration (profile-migration "portability" (list :command-facts facts))))
        :key #'finding-id :test #'equal))

(defun check-command-requirement (id source facts target profile)
  (let ((check (if (eq profile :portability) #'portable-hit #'drawing-hit)))
    (assert (funcall check id source facts target))
    (assert (not (funcall check id "(command \"_.HELP\")" facts target)))
    (loop for (key) on facts by #'cddr
          for partial = (copy-list facts)
          do (remf partial key)
             (assert (not (funcall check id source partial target)))
             (dolist (alternate (getf *command-fact-domains* key))
               (unless (equal alternate (getf facts key))
                 (setf (getf partial key) alternate)
                 (assert (not (funcall check id source partial target))))))
    (let ((*print-case* :downcase))
      (assert (parse-policy (format nil "(alv-policy :schema 1 :command-facts ~S)" facts))))))

(defun phase-three-tests ()
  (check-rule "ALV-TYPE-001" "(sqrt \"x\")" "(sqrt 4)" "(sqrt x)")
  (check-rule "ALV-TYPE-002" "(strlen nil)" "(strlen \"s\")" "(strlen x)")
  (check-rule "ALV-TYPE-003" "(setq n (- 2 2)) (/ 1 n)" "(/ 1 4)" "(/ x y)")
  (check-rule "ALV-RES-001" "(setq f (open \"x\" \"r\")) (princ 1)"
              "(setq f (open \"x\" \"r\")) (if f (close f))" "(setq f (get-file))")
  (check-rule "ALV-RES-102" "(setq f (open \"x\" \"r\")) (close f) (close f)"
              "(setq f (open \"x\" \"r\")) (close f)" "(close f)")
  (check-rule "ALV-CAD-001" "(setvar \"CMDECHO\" 0)"
              "(setq old (getvar \"CMDECHO\")) (setvar \"CMDECHO\" 0) (setvar \"CMDECHO\" old)"
              "(setvar name 0)")
  (check-rule "ALV-CMD-005" "(command-s \"_.LINE\" '(1 2))"
              "(command-s \"_.LINE\" '(1 2) '(3 4) \"\")" "(command-s cmd)")
  (check-rule "ALV-CAD-003" "(defun *error* (e) (command \"_.UNDO\"))"
              "(defun *error* (e) (princ e))" "(defun h (e) (command name))")
  (check-rule "ALV-CAD-007"
              "(defun cb (r x) (getpoint)) (vlr-command-reactor nil '((:vlr-commandended . cb)))"
              "(defun cb (r x) (princ x)) (vlr-command-reactor nil '((:vlr-commandended . cb)))"
              "(defun cb (r x) (getpoint)) (vlr-command-reactor nil callbacks)")
  (assert (eq :warning (finding-severity (first (analysis-diagnostics
           (analyze-string "(/ 1 (getint))" :advanced t))))))
  (assert (null (analysis-diagnostics (analyze-string "(if nil (/ 1 0))" :advanced t))))
  (let* ((opts '(:max-forms 1 :max-cyclomatic 1 :max-depth 1 :min-clone-forms 2))
         (a (analyze-string "(defun a (x) (if x (car x))) (defun b (x) (if x (car x)))"
                            :advanced opts)))
    (assert (= 2 (length (analysis-metrics a))))
    (dolist (id '("ALV-MET-001" "ALV-MET-002" "ALV-MET-003" "ALV-MET-004"))
      (assert (find id (analysis-diagnostics a) :test #'equal :key #'finding-id))
      (dolist (text '("(defun f (x) (car x))" "(defun f () '(if x (car x)))"))
        (assert (not (find id (analysis-diagnostics (analyze-string text :advanced opts))
                           :test #'equal :key #'finding-id))))))
  (check-rule "ALV-MET-111" "(defun f () (foreach x a (foreach y b y)))"
              "(defun f () (foreach x a x))" "'(foreach x a (foreach y b y))")
  (let* ((root (asdf:system-relative-pathname "autolisp-validation" "tests/project/sample.alpm"))
         (opts '(:infer-dependencies t :forbidden-edges (("b.lsp" "a.lsp"))))
         (a (analyze-files (list root) :advanced opts)))
    (assert (equal "HELPER" (getf (first (analysis-dependencies a)) :via)))
    (assert (find "ALV-PROJ-005" (analysis-diagnostics a) :key #'finding-id :test #'equal))
    (assert (not (find "ALV-PROJ-005" (analysis-diagnostics (analyze-files (list root) :advanced t))
                       :key #'finding-id :test #'equal)))
    (assert (null (analysis-dependencies (analyze-string "(unknown)" :advanced opts)))))
  (let* ((cache (make-parse-cache :capacity 2))
         (policy (parse-policy "(alv-policy :schema 1 :checks ((\"PROJECT-CAR\" :error (:all (:call \"car\") (:not (:caller \"safe\"))) \"No CAR\")))")))
    (dolist (dialect '("strict" "clautolisp"))
      (analyze-string "(car nil)" :dialect dialect :cache cache)
      (let ((a (analyze-string "(car nil)" :advanced policy :dialect dialect :cache cache)))
        (assert (equal "PROJECT-CAR" (finding-id (first (analysis-diagnostics a)))))))
    (assert (= 2 (parse-cache-hits cache) (parse-cache-misses cache)))
    (dolist (s '("'(car nil)" "(defun safe () (car nil)) (safe)" "(missing)"))
      (assert (null (analysis-diagnostics (analyze-string s :cache cache :advanced policy)))))
    (assert (= 5 (parse-cache-misses cache)))
    (assert (= 2 (exit-status (analyze-string "(car nil)" :advanced (list* :max-check-steps 1 policy)))))
    (assert (= 2 (exit-status (analyze-string "(car nil)" :advanced '(:max-visits 1)))))
    (assert (= 2 (exit-status (analyze-string "(car nil)" :advanced '(:max-effect-steps 1))))))
  (dolist (bad '("(alv-policy :schema 1 :max-visits 0)"
                 "(alv-policy :schema 1 :checks ((\"PROJECT-X\" :info (:eval \"test\") \"unsafe\")))"))
    (assert (handler-case (progn (parse-policy bad) nil) (error () t))))
  (let* ((file (asdf:system-relative-pathname "autolisp-validation" "tests/bench/good/app.alpm"))
         (a (analyze-files (list file) :advanced t)))
    (assert (equal '("core.lsp" "app.lsp") (mapcar #'file-namestring (analysis-units a)))))
  (dolist (body '("(cond (f (while line (setq line (read-line f))) (close f)) (t nil))"
                  "(while (setq line (read-line f)) (setq text line)) (close f)"))
    (let ((a (analyze-string (concatenate 'string "(setq f (open \"x\" \"r\")) " body) :advanced t)))
      (assert (not (find "ALV-RES-001" (analysis-diagnostics a) :key #'finding-id :test #'equal)))))
  (format t "ALV phase 3 tests passed.~%")
  (let* ((m (list :host "cador" :version "2.6.218" :platform "macos"
                  :assume (append *command-assumptions* *erase-assumptions*) :live-points '("E")))
         (trace '("_.ORTHO" "_ON"))
         (erase '("_.ERASE" (:entity "E") "")))
    (flet ((prove (tokens &optional (policy m) (target "clautolisp") (ignored t))
             (migration-proof policy target :command tokens ignored)))
      (assert (equal (getf (prove erase) :expression) "(entdel E)"))
      (assert (prove trace))
      (dolist (fact (getf m :assume))
        (assert (not (prove erase (list* :assume (remove fact (getf m :assume)) m)))))
      (dolist (override '((:host "acad") (:platform "windows") (:version "2.6")
                          (:preferred-apis ("activex")) (:live-points nil)))
        (assert (not (prove erase (append override m)))))
      (assert (not (prove trace m "strict")))
      (assert (not (prove trace m "clautolisp" nil)))
      (dolist (bad '(("_.ORTHO") ("ORTHO" "_ON") ("_.ORTHO" "ON") ("_.LINE" "_ON")
                     ("_.ERASE" "E" "") ("_.ERASE" (:entity "E")) ("_.GRID" "_ON" "")))
        (assert (not (prove bad))))))
  (let ((policy (list :host "cador" :version "2.6.218" :platform "macos"
                      :assume (append *command-assumptions* *erase-assumptions*)
                      :live-points '("E"))))
    (flet ((advice (source)
             (loop for f in (analysis-diagnostics
                             (analyze-string source :dialect "clautolisp"
                                             :migration (list :migration policy)))
                   when (finding-suggestions f)
                     collect (getf (first (finding-suggestions f)) :expression))))
      (assert (equal (advice "(progn (command-s \"_.LIMITS\" \"_OFF\") nil)")
                     '("(setvar \"LIMCHECK\" 0)")))
      (assert (equal (advice "(setq cmd (strcat \"_.\" \"SNAP\") opt \"_ON\") (command cmd opt) nil")
                     '("(setvar \"SNAPMODE\" 1)")))
      (assert (equal (advice "(command \"_.ERASE\" e \"\") (command \"_.ERASE\" e \"\") nil")
                     '("(entdel E)")))
      (dolist (bad '("(command \"_.ORTHO\" \"_ON\")"
                     "(setq r (command \"_.ORTHO\" \"_ON\")) nil"
                     "(command \"_.ORTHO\") (command \"_ON\")"
                     "(command-s \"_.ORTHO\") (command-s \"_ON\") nil"
                     "(command \"_.ORTHO\" pause) nil"
                     "(command cmd \"_ON\") nil"
                     "(command \"_.GRID\" (setq opt \"_ON\")) nil"
                     "(setq setvar nil) (command \"_.GRID\" \"_ON\") nil"
                     "(defun command (a b) nil) (command \"_.GRID\" \"_ON\") nil"
                     "(setq e nil) (command \"_.ERASE\" e \"\") nil"
                     "(entdel e) (command \"_.ERASE\" e \"\") nil"
                     "(command \"_.ERASE\" other \"\") nil"
                     "(command \"_.LINE\" p q r \"\") nil"
                     "(command \"_.CIRCLE\" p \"_D\" 5) nil"
                     "(command \"_.LAYER\" \"_M\" \"L\" \"\") nil"
                     "(command \"_.SETVAR\" \"ANGBASE\" 90) nil"
                     "(command \"_.EXPLODE\" e \"\") nil"
                     "(command \"_.UNDO\" 1) nil"
                     "(command \"_.STRETCH\" ss \"\" p q) nil"
                     "(setvar \"ORTHOMODE\" 1) nil"))
        (assert (null (advice bad))))))

  (let ((checked 0))
    ;; Exercise every product/local pair, including identities and names
    ;; which map differently on the other product.
    (maphash
     (lambda (local rows)
       (loop for (product expected) in rows
             for dialect = (ecase product (:autocad :autocad-2022) (:bricscad :bricscad-v25))
             do (incf checked)
                (assert (equal expected (international-command (string-downcase local) dialect)))))
     *command-name-index*)
    (assert (> checked 2500)))
  (flet ((advice (source &optional (dialect "strict"))
           (loop for f in (analysis-diagnostics
                           (analyze-string source :dialect dialect :migration '(:portability t)))
                 when (equal (finding-id f) "ALV-CMD-001")
                   collect (getf (first (finding-suggestions f)) :expression))))
    (assert (equal (advice "(command \"LIGNE\")") '("\"_LINE\"")))
    (assert (equal (advice "(command-s \"-calque\")") '("\"_-LAYER\"")))
    (assert (equal (advice "(vl-cmdf \".cercle\")") '("\"._CIRCLE\"")))
    (assert (equal (advice "(defun c:test () (command \"LIGNE\"))") '("\"_LINE\"")))
    (assert (equal (advice "(setq cmd \"LIGNE\") (command cmd)") '("\"_LINE\"")))
    (assert (equal (advice "(command \"rotation3d\")" "autocad-2022") '("\"_3DROTATE\"")))
    (assert (equal (advice "(command \"rotation3d\")" "bricscad-v25") '("\"_ROTATE3D\"")))
    (assert (equal (advice "(command \"Étirer\")" "bricscad-v26") '("\"_STRETCH\"")))
    (dolist (source '("(command \"ROTATION3D\")" "(command \"_LINE\")" "(command \"_.LINE\")"
                      "(command \"._LINE\")" "(command \"_TEXT\" p 1 0 \"LIGNE\")"
                      "(command \"MY-CUSTOM-COMMAND\")" "(command unknown)" "'(command \"LIGNE\")"
                      "(defun command (x) x) (command \"LIGNE\")"
                      "(defun f (command) (command \"LIGNE\"))" "(princ \"LIGNE\")"))
      (assert (null (advice source)))))

  (let ((acad (resolve-reader-dialect "autocad-2022"))
        (brics (resolve-reader-dialect "bricscad-v27"))
        (zoom '("SCALE" "WINDOW" "EXTENTS" "ALL" "CENTER")))
    (flet ((lookup (token &optional (dialect acad) (locale "fr_FR"))
             (resolve-option dialect locale "_ZOOM" token zoom)))
      (assert (equal "SCALE" (lookup "E")))
      (assert (equal "EXTENTS" (lookup "ET")))
      (assert (equal "EXTENTS" (lookup "étendue" brics)))
      (assert (equal "WINDOW" (lookup "fenetre")))
      (assert (equal "WINDOW" (lookup "Fenster" acad "de_DE")))
      (assert (not (lookup "F" acad "de_DE")))
      (assert (not (lookup "_E")))
      (assert (not (lookup "abc")))
      (assert (not (resolve-option acad "fr_FR" "_ZOOM" "Tout" '("WINDOW"))))
      (assert (not (resolve-option acad "fr_FR" "_LINE" "Tout" zoom))))
    (assert (handler-case (progn (parse-policy "(alv-policy :schema 1 :option-locale nil)") nil)
              (error () t))))
  (assert (equal (option-advice "(command \"_.ZOOM\" \"E\")") '("\"_SCALE\"")))
  (assert (equal (option-advice "(command \"_ZOOM\" \"ET\")" "bricscad-v27") '("\"_EXTENTS\"")))
  (assert (equal (option-advice "(command-s \"-calque\" \"co\" 1 \"Bleu\" \"\")")
                 '("\"_COLOR\"")))
  (assert (equal (option-advice "(vl-cmdf \"_DECALER\" \"Calque\")") nil))
  (assert (equal (option-advice "(vl-cmdf \"DECALER\" \"Calque\")") '("\"_LAYER\"")))
  (assert (equal (option-advice "(setq cmd \"_ZOOM\" opt \"Tout\") (command cmd opt)")
                 '("\"_ALL\"")))
  (assert (equal (option-advice "(command \"_-COLOR\" \"Rouge\")" "bricscad-v25")
                 '("\"_RED\"")))
  (dolist (text '("(command \"_ZOOM\" \"_E\")" "(command \"_ZOOM\" pause)"
                  "(command \"_ZOOM\" \"Diamètre\")" "(command \"_CIRCLE\" \"Diamètre\")"
                  "(command \"_LINE\" \"Clore\")" "(command \"_OFFSET\" \"Source\")"
                  "(command \"_TEXT\" p 2 0 \"Tout\")" "(command \"_-LAYER\" \"_New\" \"Couleur\" \"\")"
                  "(command other \"Tout\")" "(command \"_ZOOM\" (getstring))"
                  "(defun command (x y) nil) (command \"_ZOOM\" \"Tout\")"))
    (assert (null (option-advice text))))

  (assert (equal (option-advice "(command \"_CIRCLE\" '(1 2) \"Diamètre\" 10)")
                 '("\"_DIAMETER\"")))
  (assert (equal (option-advice "(command \"_LINE\" \"0,0\" \"1,0\" \"1,1\" \"Fermer\")"
                                "bricscad-v27") '("\"_CLOSE\"")))
  (assert (equal (option-advice "(command \"_PLINE\" '(0 0) \"_A\" \"Centre\")"
                                "bricscad-v27") '("\"_CENTER\"")))
  (assert (equal (option-advice "(command \"_TEXT\" \"_J\" \"HG\" p 2 0 \"Centre\")")
                 '("\"_TL\"")))
  (assert (equal (option-advice "(command-s \"_UNDO\" \"Contrôle\" \"Tout\")")
                 '("\"_CONTROL\"" "\"_ALL\"")))
  (assert (equal (option-advice "(command \"_OFFSET\" \"Calque\" \"Courant\")")
                 '("\"_LAYER\"" "\"_CURRENT\"")))
  (assert (equal (option-advice "(vl-cmdf \"_-LAYER\" \"_New\" \"Couleur\" \"CO\" 1 \"Geler\" \"Verrouiller\" \"CO\" \"\")")
                 '("\"_COLOR\"" "\"_LOCK\"")))
  (assert (equal (option-advice "(command \"_-LAYER\" \"CO\" \"Rouge\" \"Rouge\" \"\")"
                                "bricscad-v27") '("\"_COLOR\"" "\"_RED\"")))
  (assert (equal (option-advice "(command \"_CHPROP\" \"TOUT\" \"\" \"CO\" 1 \"\")")
                 '("\"_ALL\"" "\"_COLOR\"")))
  (assert (equal (option-advice "(command \"_ROTATE\" \"_ALL\" \"\" '(0 0) \"Copier\")")
                 '("\"_COPY\"")))
  (dolist (text '("(command \"_CIRCLE\" pause \"Diamètre\")"
                  "(command \"_CIRCLE\" pt \"Diamètre\")"
                  "(command \"_LINE\" \"0,0\" \"Clore\")"
                  "(command \"_TEXT\" \"_Style\" \"Centre\" \"HG\")"
                  "(command \"_-LAYER\" \"_Rename\" \"CO\" \"Geler\" \"\")"
                  "(command \"_-LAYER\" \"_New\" name \"CO\" 1 \"abc\" \"\")"
                  "(command \"_CHPROP\" pause \"\" \"CO\" 1 \"\")"
                  "(command \"_ZOOM\" \"_Window\" \"Tout\" \"ET\")"))
    (assert (null (option-advice text))))

  (assert (equal (option-advice "(command \"_ZOOM\") (command \"ET\")") '("\"_EXTENTS\"")))
  (assert (null (option-advice "(command-s \"_ZOOM\") (command-s \"ET\")")))
  (assert (null (option-advice "(vl-cmdf \"_ZOOM\") (vl-cmdf \"ET\")")))
  (assert (equal (option-advice "(command \"_-HATCH\" \"Propriétés des hachures\")"
                                "bricscad-v27") '("\"_P\"")))
  (assert (null (option-advice "(command \"_-HATCH\" \"Propriétés des hachures\")"
                               "bricscad-v25")))
  (assert (null (option-advice "(command \"_-LAYER\" \"_NEW\" \"Nouveau calque\" \"\")"
                               "bricscad-v27")))
  (assert (null (option-advice "(command \"_-VPORTS\" \"2\")" "bricscad-v27")))
  (dolist (row '(("autocad-2022" "NONDEF" "REDEF" "fr_FR")
                 ("bricscad-v25-fr" "NONDEF" "REDEF" "fr_FR")
                 ("bricscad-v26-macos" "NONDEF" "REDEF" "fr_FR")
                 ("bricscad-v27-en" "UNDEFINE" "REDEFINE" "en_US")))
    (destructuring-bind (host disable restore locale) row
      (let ((archive (uiop:read-file-string
                      (asdf:system-relative-pathname
                       "autolisp-validation"
                       (format nil "../probes/sunset/results/more-commands-17-~A.txt" host))
                      :external-format :utf-8))
            (dialect (cond ((search "autocad" host) :autocad-2022)
                           ((search "v25" host) :bricscad-v25)
                           ((search "v26" host) :bricscad-v26)
                           (t :bricscad-v27))))
        (loop for token in (list disable restore) for name in '("UNDEFINE" "REDEFINE")
              do (assert (search (format nil "NAME ~A ~S" name token) archive))
                 (assert (equal name (command-identity token dialect locale)))))))
  (loop for (token name dot) in '(("._line" "LINE" t) ("_.-LAYER" "-LAYER" t)
                                   ("_LINE" "LINE" nil) (".ligne" "LINE" t)
                                   ("anneau" "DONUT" nil) ("DONUT" nil nil)
                                   ("__LINE" nil nil) ("L" nil nil))
        do (assert (equal (list name dot)
                          (multiple-value-bind (key forced)
                              (command-identity token :bricscad-v26 "fr_FR")
                            (list key forced)))))
  (flet ((policy (rows)
           (parse-policy (format nil "(alv-policy :schema 1 :command-identity-contract (:name \"office\" :locale \"fr_FR\" :commands (~A)))" rows))))
    (assert (policy "(\"LINE\" :native :unknown)"))
    (dolist (bad '("(\"XNONESUCH\" :native :native)" "(\"LINE\" :unknown :native)"
                   "(\"LINE\" :native :native) (\"LINE\" :native :unknown)" ""))
      (assert (null (ignore-errors (policy bad))))))
  ;; Mirror Sunset 17 (bare English target in French) and 18 (_DONUT).
  (let ((settings '(:portability t :command-identity-contract
                    (:name "sunset" :locale "fr_FR" :commands (("DONUT" :native :native))))))
    (flet ((archive (n)
             (uiop:read-file-string
              (asdf:system-relative-pathname
               "autolisp-validation"
               (format nil "../probes/sunset/results/more-commands-~D-bricscad-v26-macos.txt" n))
              :external-format :utf-8))
           (run (text)
             (analyze-string text :dialect "bricscad-v26" :migration settings))
           (hits (a)
             (loop for f in (analysis-diagnostics a)
                   when (equal "ALV-CMD-003" (finding-id f))
                     collect (getf (finding-data f) :line))))
      (assert (search "after UNDEFINE made" (archive 17)))
      (assert (search "UNDEFINE => (\"ANNEAU\" NOTHING MADE)" (archive 18)))
      (assert (search "REDEFINE => (\"ANNEAU\" MADE)" (archive 18)))
      (assert (null (hits (run "(command \"_.UNDEFINE\" \"DONUT\") (command \"_DONUT\")"))))
      (let ((a (run "(command \"_.UNDEFINE\" \"_DONUT\")
(command \"_DONUT\" 1.0 2.0 '(0.0 0.0) \"\")
(command \"_.DONUT\" 1.0 2.0 '(0.0 0.0) \"\")
(command \"_.REDEFINE\" \"_DONUT\")
(command \"_DONUT\" 1.0 2.0 '(0.0 0.0) \"\")")))
        (assert (equal '(2) (hits a)))
        (assert (null (analysis-gaps a))))
      (assert (equal '(3) (hits (run "(command \".NONDEF\")
(command \"ANNEAU\")
(command \"ANNEAU\")
(command \".REDEF\" \"ANNEAU\")
(command \"_DONUT\")"))))
      (assert (equal '(1) (hits (run "(progn (vl-cmdf \"._UNDEFINE\" \"_DONUT\") (command-s \"_DONUT\"))"))))
      (assert (null (hits (run "(command \"_DONUT\")"))))
      (dolist (source '("(command \"_.UNDEFINE\" target) (command \"_DONUT\")"
                        "(if x (command \"_.UNDEFINE\" \"_DONUT\")) (command \"_DONUT\")"
                        "(command \"_UNDEFINE\" \"_DONUT\") (command \"_DONUT\")"))
        (let ((a (run source)))
          (assert (analysis-gaps a))
          (assert (null (hits a)))))))
  (dolist (dialect '("autocad-2022" "autocad-2026"))
    (dolist (source '("(command-s \"_LINE\" pause \"\")"
                      "(setq p pause) (command-s \"_LINE\" p \"\")"
                      "(command-s \"_LINE\" \"\\\\\" \"\")"))
      (assert (command-hit "ALV-CMD-004" source dialect)))
    (dolist (source '("(command-s \"_LINE\" '(0 0) '(1 1) \"\") ; pause"
                      "(command-s \"_LINE\" \"PAUSE\" \"\")"
                      "(command \"_LINE\" pause \"\")"
                      "(setq pause 42) (command-s \"_LINE\" pause \"\")"
                      "(defun f (pause) (command-s \"_LINE\" pause \"\"))"))
      (assert (not (command-hit "ALV-CMD-004" source dialect)))))
  (assert (not (command-hit "ALV-CMD-004" "(command-s \"_LINE\" pause \"\")" "bricscad-v26")))
  (let ((log (uiop:read-file-string
              (asdf:system-relative-pathname
               "autolisp-validation" "../probes/sunset/results/unknown-command-autocad-2022-accoreconsole.txt")
              :external-format :utf-8)))
    (assert (search (format nil "command-s _LINE~CVALUE nil~CCMDACTIVE 0" #\Tab #\Tab) log)))
  (dolist (text '("(command-s \"_.LINE\") (command-s '(1 2) \"\")"
                  "(command-s \"._line\" \"0,0\" '(1 2 3))"
                  "(command-s \".LIGNE\" '(0 0))"))
    (assert (command-hit "ALV-CMD-005" text)))
  (dolist (text '("(command-s \"_LINE\" '(0 0) '(1 1) \"\")"
                  "(command-s \"_LINE\" '(a b))" "(command-s \"_LINE\" p)"
                  "(command \"_LINE\" '(0 0))" "(command-s \"__LINE\")"))
    (assert (not (command-hit "ALV-CMD-005" text))))
  (dolist (driver '("command-s" "vl-cmdf"))
    (assert (command-hit "ALV-CMD-006"
                         (format nil "(~A \"_LINE\" '(0 0) '(1 1) \"\" \"_ERASE\" (entlast) \"\")" driver))))
  (dolist (text '("(command \"_POINT\" '(0 0) (entlast))"
                  "(vl-cmdf \"_POINT\" '(0 0)) (entlast)"
                  "(vl-cmdf \"_POINT\" (entlast))"
                  "(vl-cmdf cmd '(0 0) (entlast))"
                  "(defun f (entlast) (vl-cmdf \"_POINT\" '(0 0) (entlast)))"))
    (assert (not (command-hit "ALV-CMD-006" text))))
  (loop for dialect in '("autocad-2022" "bricscad-v25")
        for host in '("autocad-2022-accoreconsole" "bricscad-v25.2-windows")
        for archive = (uiop:read-file-string
                       (asdf:system-relative-pathname
                        "autolisp-validation"
                        (format nil "../probes/sunset/results/unknown-command-~A.txt" host))
                       :external-format :utf-8)
        do (assert (search (format nil "vl-cmdf NOSUCHCMD~CVALUE T" #\Tab) archive))
           (assert (search (format nil "command-s _LINE~CVALUE nil" #\Tab) archive))
           (dolist (text '("(if (vl-cmdf \"NOSUCHCMD\") 1)"
                           "(while (not (command \"_POINT\" '(0 0))) 1)"
                           "(cond ((command-s \"_LINE\" '(0 0) '(1 1) \"\") 1))"))
             (assert (command-hit "ALV-CMD-007" text dialect)))
           (dolist (text '("(vl-cmdf \"_POINT\" '(0 0)) (if (entlast) 1)"
                           "(defun f (command) (if (command \"_LINE\") 1))"
                           "(if (quote (command \"_LINE\")) 1)"))
             (assert (not (command-hit "ALV-CMD-007" text dialect)))))
  (assert (command-hit "ALV-CMD-008" "(command \"_TEXT\" '(0 0) \"utiliser un Style défini\")" "bricscad-v27"))
  (dolist (dialect '("bricscad-v27" "clautolisp"))
    (assert (command-hit "ALV-CMD-008" "(command \"_.TEXT\" '(0 0) \"_Style\")" dialect))
    (dolist (source '("(command \"_TEXT\" \"_STYLE\" \"foo\" '(1 1) 0 \"_STYLE\")"
                      "(command-s \"_TEXT\" '(0 0) 2 0 \"_JUSTIFY\")"
                      "(vl-cmdf \"_TEXT\" p \"_STYLE\")"))
      (assert (not (command-hit "ALV-CMD-008" source dialect)))))
  (flet ((type-hit (text mode)
           (find "ALV-CMD-009"
                 (analysis-diagnostics
                  (analyze-string text :dialect "clautolisp"
                                  :advanced (list :text-style-height mode)))
                 :key #'finding-id :test #'equal)))
    (let ((text "(command \"_.TEXT\" '(0 0) 2 0 \"label\")"))
      (assert (type-hit text :fixed))
      (assert (not (type-hit text :variable)))
      (assert (not (type-hit text nil))))
    (assert (type-hit "(command-s \"_TEXT\" '(0 0) 2 0 42)" :variable))
    (assert (not (type-hit "(command \"_TEXT\" '(0 0) 0 \"42\")" :fixed)))
    (assert (parse-policy "(alv-policy :schema 1 :text-style-height :fixed)"))
    (assert (null (ignore-errors (parse-policy "(alv-policy :schema 1 :text-style-height 2)")))))
  (dolist (text '("(command \"_.ORTHO\" \"_On\" \"\")"
                  "(vl-cmdf \"_LINE\" '(0 0) '(1 1) \"\" '(2 2))"
                  "(command-s \"_CIRCLE\" '(0 0) 3 2)" "(command \"_.POINT\" '(0 0) \"\")"))
    (assert (command-hit "ALV-CMD-010" text)))
  (dolist (text '("(command \"_POINT\" '(0 0) \"_POINT\" '(1 1))"
                  "(command \"_LINE\" '(0 0) '(1 1) \"\")" "(command \"_ORTHO\" mode \"\")"
                  "(command \"_CIRCLE\" '(0 0) -1 \"\")"))
    (assert (not (command-hit "ALV-CMD-010" text))))
  (loop for dialect in '("autocad-2022" "bricscad-v26")
        for host in '("autocad-2022-accoreconsole" "bricscad-v26-macos")
        for outcome in '("ERROR" "VALUE NIL")
        for source = "(command-s \"_LINE\" '(0 0) nil)"
        do (assert (search (format nil "CASE 395 ~A => (~A" source outcome)
                           (uiop:read-file-string
                            (asdf:system-relative-pathname
                             "autolisp-validation"
                             (format nil "../probes/error-processing/results/raw/catalogue-~A.txt" host))
                            :external-format :utf-8)))
           (assert (command-hit "ALV-CMD-011" source dialect))
           (assert (command-hit "ALV-CMD-011" "(command \"_LINE\" '(0 0) \"\")" dialect))
           (dolist (text '("(command nil)" "(command \"_LINE\" \"\" '(1 1) \"\")"
                           "(command \"_LINE\" '(0 0) '(1 1) \"\")" "(command \"_LINE\" p \"\")"))
             (assert (not (command-hit "ALV-CMD-011" text dialect)))))
  (loop for dialect in '("autocad-2022" "bricscad-v25" "bricscad-v26" "bricscad-v27")
        for host in '("autocad-2022" "bricscad-v25-fr" "bricscad-v26-macos-fr" "bricscad-v27-en")
        for archive = (uiop:read-file-string
                       (asdf:system-relative-pathname
                        "autolisp-validation" (format nil "../probes/sunset/results/command-over-calls-~A.txt" host))
                       :external-format :utf-8)
        do (assert (search "(\"_.LINE\" (0.0 0.0) (1.0 0.0)) -> 1 \"LINE\"" archive))
           (assert (command-hit "ALV-CMD-012"
                                "(command \"_.LINE\" '(0 0)) (command '(1 0)) (command \"_.CIRCLE\")" dialect))
           (dolist (end '("(command)" "(command \"\")" "(command p)" "(command \"_Close\")"))
             (assert (not (command-hit "ALV-CMD-012"
                                       (format nil "(command \"_.PLINE\") ~A (command \"_.LINE\")" end)
                                       dialect)))))
  (flet ((opaque (text)
           (find "ALV-CMD-013" (analysis-diagnostics
                                (analyze-string text :advanced '(:assurance t)))
                 :test #'equal :key #'finding-id)))
    (assert (opaque "(vl-cmdf cmd p)"))
    (assert (opaque "(command \"_POINT\" (getpoint))"))
    (assert (not (opaque "(command \"_POINT\" '(0 0))")))
    (assert (not (opaque "(setq cmd \"_POINT\") (command cmd '(0 0))")))
    (assert (not (opaque "(command \"_ORTHO\" (if flag \"_ON\" \"_OFF\"))")))
    (assert (not (command-hit "ALV-CMD-013" "(command cmd)"))))
  (dolist (dialect '("autocad-2022" "bricscad-v26" "clautolisp"))
    (assert (command-hit "ALV-CMD-014" "(defun c:draw (p / tmp) p)" dialect))
    (dolist (source '("(defun c:pticmd (/ s) (princ))" "(defun c:ptiend () (princ))"
                      "(defun draw (p) p)" "'(defun c:draw (p) p)" "(defun c:bad (x x) x)"))
      (assert (not (command-hit "ALV-CMD-014" source dialect)))))
  (assert (not (command-hit "ALV-CMD-014" "(defun c:draw (p) p)" "strict")))
  ;; Verify every published dialect/build combination independently of the
  ;; generated inventory. A successful driver result alone is insufficient.
  (assert (= 4 (rule-revision "ALV-CMD-015")))
  (loop for (dialect host version platform) in *migration-targets*
        for policy = (list :host host :version version :platform platform
                           :assume (append *command-assumptions* *erase-assumptions*
                                           '("no-preselection"))
                           :live-points '("E"))
        do (dolist (driver '(:command :command-s :vl-cmdf))
             (let* ((tokens '("_.ERASE" (:entity "E") ""))
                    (proof (migration-proof policy dialect driver tokens t)))
               (assert (equal "(entdel E)" (getf proof :expression)))
               (assert (null (migration-proof policy dialect driver tokens nil)))
               (assert (null (migration-proof policy dialect driver '("_.ERASE" "_ALL" "") t)))
               (assert (null (migration-proof (list* :version "unknown" policy)
                                              dialect driver tokens t))))
             (dolist (name '("_.GRID" "_.SNAP" "_.LIMITS" "_.ORTHO"))
               (let ((proof (migration-proof policy dialect driver (list name "_ON") t)))
                 (if (and (equal dialect "bricscad-v27") (equal name "_.ORTHO"))
                     (assert (null proof))
                     (assert (equal '("setvar") (getf proof :apis))))))))
  (loop for dialect in '("bricscad-v25" "bricscad-v26" "bricscad-v27")
        for host in '("bricscad-v25-fr" "bricscad-v26-macos-fr" "bricscad-v27-en")
        for log = (uiop:read-file-string
                   (asdf:system-relative-pathname
                    "autolisp-validation" (format nil "../probes/sunset/results/layer-command-~A.txt" host))
                   :external-format :utf-8)
        for text = "(command \"_.-LAYER\" \"_F\" \"x36\" \"\")"
        do (assert (search "freeze the current => 0 x1 ((2 . \"X36\") (70 . 0)" log))
           (assert (drawing-hit "ALV-CMD-016" text '(:current-layer "X36") dialect))
           (assert (not (drawing-hit "ALV-CMD-016" text nil dialect)))
           (assert (not (drawing-hit "ALV-CMD-016"
                                     (concatenate 'string "(setvar \"CLAYER\" \"Y36\") " text)
                                     '(:current-layer "X36") dialect))))
  (assert (command-hit "ALV-CMD-016" "(setvar \"CLAYER\" \"A\") (command \"_-LAYER\" \"_Freeze\" \"A\" \"\")" "bricscad-v26"))
  (assert (parse-policy "(alv-policy :schema 1 :command-facts (:current-layer \"A\"))"))
  (let ((text "(command \"_.-SCALELISTEDIT\" \"_D\" \"1:2\" \"_E\")"))
    (dolist (facts '((:current-scale "1:2") (:referenced-scales ("1:2"))))
      (assert (drawing-hit "ALV-CMD-017" text facts)))
    (assert (not (drawing-hit "ALV-CMD-017" text nil)))
    (assert (not (drawing-hit "ALV-CMD-017" text '(:current-scale "1:3"))))
    (assert (drawing-hit "ALV-CMD-017" (concatenate 'string "(setvar \"CANNOSCALE\" \"1:2\")" text) nil))
    (assert (drawing-hit "ALV-CMD-017" "(command \"_-SCALELISTEDIT\" \"_DELETE\" \"1:1\")" nil)))
  (assert (search "SCALE Delete, current => (\"1:2\" 23)"
                  (uiop:read-file-string
                   (asdf:system-relative-pathname
                    "autolisp-validation" "../probes/sunset/results/more-commands-18-bricscad-v26-macos.txt")
                   :external-format :utf-8)))
  (loop for (command wrong right) in '(("_ALIGNSPACE" "model" "paper")
                                           ("_VPSYNC" "viewport" "paper")
                                           ("PLACERVUE" "model" "paper")
                                           ("_DMTHREAD" "paper" "model")
                                           ("_SOLPROF" "model" "viewport"))
        for text = (format nil "(command ~S)" command)
        do (assert (drawing-hit "ALV-CMD-018" text (list :space wrong) "bricscad-v25"))
           (assert (not (drawing-hit "ALV-CMD-018" text (list :space right) "bricscad-v25")))
           (assert (not (drawing-hit "ALV-CMD-018" text nil "bricscad-v25"))))
  (assert (not (drawing-hit "ALV-CMD-018" "(command \"_ALIGNSPACE\")"
                            '(:space "model") "autocad-2022")))
  (let ((facts '(:minsert-entities ("array"))))
    (assert (drawing-hit "ALV-CMD-019" "(command \"_.EXPLODE\" array \"\")" facts "autocad-2022"))
    (dolist (text '("(command \"_EXPLODE\" ordinary)" "(command \"_EXPLODE\" array other \"\")"
                    "(setq array ordinary) (command \"_EXPLODE\" array)"))
      (assert (not (drawing-hit "ALV-CMD-019" text facts "autocad-2022"))))
    (assert (not (drawing-hit "ALV-CMD-019" "(command \"_EXPLODE\" array)" nil "autocad-2022"))))
  (let ((facts '(:cador-build "2.6.279" :required-effects ("BIMCLASSIFY" "LINE")))
        (text "(command \"_BIMCLASSIFY\" e \"\")"))
    (assert (eq :error (finding-severity (drawing-hit "ALV-CMD-020" text facts "clautolisp"))))
    (assert (not (drawing-hit "ALV-CMD-020" text facts "bricscad-v26")))
    (assert (not (drawing-hit "ALV-CMD-020" text '(:cador-build "2.6.279") "clautolisp")))
    (assert (not (drawing-hit "ALV-CMD-020" text (list* :cador-build "other" facts) "clautolisp")))
    (assert (not (drawing-hit "ALV-CMD-020" "(command \"_LINE\")" facts "clautolisp")))
    (assert (= 1271 (loop for kind being the hash-values of *cador-effects*
                          count (equal kind "not-implemented")))))
  (let ((count 0))
    (maphash
     (lambda (name kind)
       (when (equal kind "model-no-op")
         (incf count)
         (let ((text (format nil "(command ~S)" (concatenate 'string "_." name)))
               (facts (list :cador-build "2.6.279" :required-effects (list name))))
           (assert (drawing-hit "ALV-CMD-021" text facts "clautolisp"))
           (assert (not (drawing-hit "ALV-CMD-020" text facts "clautolisp")))
           (assert (not (drawing-hit "ALV-CMD-021" text facts "autocad-2022")))
           (assert (not (drawing-hit "ALV-CMD-021" text nil "clautolisp"))))))
     *cador-effects*)
    (assert (= count 17)))
  (flet ((insert-hit (text interface &optional (target "autocad-2026"))
           (find "ALV-CMD-022" (analysis-diagnostics
                                (analyze-string text :dialect target
                                                :migration (list :portability t :insert-interface interface)))
                 :test #'equal :key #'finding-id)))
    (let ((text "(command \"_.INSERT\" \"part\" '(0 0) 1 1 0)"))
      (assert (insert-hit text "blocks-palette"))
      (assert (not (insert-hit text "console")))
      (assert (not (insert-hit text nil)))
      (assert (not (insert-hit text "blocks-palette" "autocad-2022"))))
    (assert (not (insert-hit "(command \"_-INSERT\" \"part\" '(0 0))" "blocks-palette"))))
  (flet ((height (text style dialect)
           (find "ALV-CMD-023"
                 (analysis-diagnostics
                  (analyze-string text :dialect dialect
                                       :advanced (list :text-style-height style)))
                 :test #'equal :key #'finding-id)))
    (dolist (dialect '("autocad-2022" "bricscad-v26"))
      (let ((text "(command \"_.TEXT\" '(0 0) 2 0 \"label\")"))
        (assert (height text :fixed dialect))
        (assert (not (height text :variable dialect)))
        (assert (not (height text nil dialect)))
        (assert (not (height "(command \"_TEXT\" '(0 0) 0 \"label\")" :fixed dialect))))))
  (let ((text "(command \"_.QSAVE\")"))
    (dolist (drawing '("unnamed" "read-only"))
      (assert (drawing-hit "ALV-CMD-024" text (list :drawing drawing :interaction "batch"))))
    (dolist (facts '(nil (:drawing "unnamed") (:drawing "read-only" :interaction "interactive")
                    (:drawing "writable" :interaction "batch")))
      (assert (not (drawing-hit "ALV-CMD-024" text facts))))
    (assert (not (ignore-errors
                   (parse-policy "(alv-policy :schema 1 :command-facts (:drawing \"other\"))")))))
  (flet ((switch (cmd edition intent)
           (let ((policy (list :command-facts (list :edition edition :save-intent intent))))
             (find "ALV-CMD-025"
                   (analysis-diagnostics
                    (analyze-string (format nil "(command ~S \"copy.dwg\")" cmd)
                                    :dialect "autocad-2022"
                                    :migration (profile-migration "portability" policy)))
                   :key #'finding-id :test #'equal))))
    (assert (switch "_.SAVE" "full" "switch"))
    (assert (not (switch "_SAVEAS" "full" "switch")))
    (assert (not (switch "_SAVE" "full" "copy")))
    (assert (not (switch "_SAVE" nil "switch")))
    (assert (not (switch "_SAVE" "lt" "switch"))))
  (let ((text "(command \"_BEDIT\" \"part\")"))
    (assert (drawing-hit "ALV-CMD-026" text '(:blockeditlock 1)))
    (assert (not (drawing-hit "ALV-CMD-026" text nil)))
    (assert (not (drawing-hit "ALV-CMD-026" text '(:blockeditlock 0))))
    (assert (command-hit "ALV-CMD-026" (concatenate 'string "(setvar \"BLOCKEDITLOCK\" 1)" text)))
    (assert (not (drawing-hit "ALV-CMD-026" (concatenate 'string "(setvar \"BLOCKEDITLOCK\" flag)" text)
                              '(:blockeditlock 1)))))
  (assert (parse-policy "(alv-policy :schema 1 :command-facts (:blockeditlock 1))"))
  (let ((text "(command \"_.COPY\" c \"\" '(0 0) '(1 0))"))
    (assert (drawing-hit "ALV-CMD-027" text '(:copymode 0 :terminal "required")))
    (assert (drawing-hit "ALV-CMD-027" "(command \"_.COPY\" c \"\" \"_M\" '(0 0) '(1 0))"
                         '(:terminal "required") "autocad-2022"))
    (assert (not (drawing-hit "ALV-CMD-027" "(command \"_.COPY\" c \"\" \"_M\" '(0 0) '(1 0) \"\")"
                              '(:terminal "required"))))
    (dolist (facts '((:terminal "required") (:terminal "required" :copymode 1) (:copymode 0)))
      (assert (not (drawing-hit "ALV-CMD-027" text facts)))))
  (let ((facts '(:selection-scope "subset")) (source "(command \"_.BIMCLASSIFY\" \"\")"))
    (assert (drawing-hit "ALV-CMD-028" source facts "bricscad-v26"))
    (assert (not (drawing-hit "ALV-CMD-028" "(command \"_BIMCLASSIFY\" ss \"\")" facts "bricscad-v26")))
    (assert (not (drawing-hit "ALV-CMD-028" source nil "bricscad-v26")))
    (assert (parse-policy "(alv-policy :schema 1 :command-facts (:selection-scope \"subset\"))")))
  (let ((facts '(:array-result "associative")) (source "(command \"_.ARRAYCLASSIC\")"))
    (assert (drawing-hit "ALV-CMD-029" source facts "autocad-2022"))
    (assert (not (drawing-hit "ALV-CMD-029" "(command \"_ARRAY\")" facts "autocad-2022")))
    (assert (not (drawing-hit "ALV-CMD-029" source nil "autocad-2022")))
    (assert (parse-policy "(alv-policy :schema 1 :command-facts (:array-result \"associative\"))")))
  (let ((facts '(:line-result "polyline")) (source "(command \"_LINE\" '(0 0) '(1 1) '(1 2) \"\")"))
    (assert (drawing-hit "ALV-CMD-030" source facts "bricscad-v26"))
    (assert (not (drawing-hit "ALV-CMD-030" "(command \"_PLINE\" '(0 0) '(1 1) '(1 2) \"\")" facts "bricscad-v26")))
    (assert (not (drawing-hit "ALV-CMD-030" source nil "bricscad-v26")))
    (assert (parse-policy "(alv-policy :schema 1 :command-facts (:line-result \"polyline\"))")))
  (let ((text "(command \"_.PLOT\")"))
    (dolist (platform '("macos" "linux"))
      (assert (portable-hit "ALV-CMD-031" text (list :platform platform :plot-output "printer") "bricscad-v26")))
    (dolist (facts '(nil (:platform "windows" :plot-output "printer") (:platform "linux" :plot-output "pdf")))
      (assert (not (portable-hit "ALV-CMD-031" text facts "bricscad-v26")))))
  (check-command-requirement "ALV-CMD-032" "(command \"_.DIMCONTINUE\")"
                             '(:dimension-mode "inherit" :starting-style "different" :dimension-requirement "current") "autocad-2022" :advanced)
  (check-command-requirement "ALV-CMD-033" "(command \"_.DIMCENTER\" p)"
                             '(:center-update "automatic") "autocad-2022" :advanced)
  (check-command-requirement "ALV-CMD-034" "(command \"_.DIMDISASSOCIATE\" e \"\")"
                             '(:dimension-selection "contains-locked" :disassociation "all") "autocad-2022" :advanced)
  (check-command-requirement "ALV-CMD-035" "(command \"_.DIMREASSOC\" e \"\")"
                             '(:dimension-result "geometry-link") "bricscad-v25" :advanced)
  (check-command-requirement "ALV-CMD-036" "(command \"_REGENAUTO\" \"_ON\")"
                             '(:regeneration-change "required") "autocad-2026" :portability)
  (check-command-requirement "ALV-CMD-037" "(command \"_.REGEN\")"
                             '(:viewport-count "multiple" :regeneration-scope "all") "autocad-2022" :advanced)
  (let* ((text (default-config-text)) (policy (parse-policy text)))
    (loop for (key value) on *analysis-limits* by #'cddr
          do (assert (eql value (getf policy key))))
    (dolist (id (configurable-rules)) (assert (search id text)))
    (assert (null (getf policy :command-facts)))
    (assert (null (getf policy :rules)))
    (assert (equal text (default-config-text))))
  (let ((text "(command \"._solid\" \"0,0\" \"1,0\" \"0,1\" \"0,1\" \"\")")
        (facts '(:fillmode 0 :solid-display "filled")))
    (assert (drawing-hit "ALV-CMD-038" text facts))
    (assert (not (drawing-hit "ALV-CMD-038" text '(:fillmode 0 :solid-display "geometry"))))
    (assert (not (drawing-hit "ALV-CMD-038" text '(:solid-display "filled"))))
    (assert (not (drawing-hit "ALV-CMD-038" "(command \"_SOLID\" p)" facts)))
    (assert (not (drawing-hit "ALV-CMD-038" (concatenate 'string "(setvar \"FILLMODE\" 1)" text) facts)))
    (assert (drawing-hit "ALV-CMD-038" (concatenate 'string "(setvar \"FILLMODE\" 0)" text)
                         '(:solid-display "filled"))))
  (let ((text "(command \"_.TEXTFIT\" label '(1 2))")
        (facts '(:textfit "single-line" :mtext-entities ("LABEL"))))
    (let ((hit (drawing-hit "ALV-CMD-039" text facts)))
      (assert (and hit (= 22 (getf (finding-data hit) :column)))))
    (assert (not (drawing-hit "ALV-CMD-039" text facts "strict")))
    (dolist (other '(nil (:textfit "single-line") (:mtext-entities ("label"))
                     (:textfit "multiline" :mtext-entities ("label"))))
      (assert (not (drawing-hit "ALV-CMD-039" text other))))
    (dolist (source '("(command \"_TEXTFIT\" ordinary '(0 0))"
                      "(setq label ordinary) (command \"_TEXTFIT\" label '(0 0))"
                      "(command \"_TEXTFIT\" \"label\" '(0 0))"))
      (assert (not (drawing-hit "ALV-CMD-039" source facts))))
    (assert (parse-policy "(alv-policy :schema 1 :command-facts (:mtext-entities (\"label\") :textfit \"single-line\"))")))
  (let ((facts '(:text-container "block" :ordering-scope "external")))
    (assert (drawing-hit "ALV-CMD-040" "(command \"_.TEXTTOFRONT\" \"_ALL\")" facts "autocad-2022"))
    (dolist (input '("\"_Dimensions\"" "option" "\"_Leaders\""))
      (assert (not (drawing-hit "ALV-CMD-040" (format nil "(command \"_.TEXTTOFRONT\" ~A)" input)
                                facts "autocad-2022")))))
  (check-command-requirement "ALV-CMD-040" "(command \"_.TEXTTOFRONT\" \"_Text\")"
                             '(:text-container "block" :ordering-scope "external") "autocad-2022" :advanced)
  (check-command-requirement "ALV-CMD-041" "(command \"_.HATCHGENERATEBOUNDARY\" e \"\")"
                             '(:hatch-edit "planned" :boundary-update "automatic") "autocad-2022" :advanced)
  (check-command-requirement "ALV-CMD-042" "(command \"_.HATCHTOBACK\")"
                             '(:selection-scope "subset" :other-hatches "present") "autocad-2022" :advanced)
  (check-command-requirement "ALV-CMD-043" "(command \"_.ANNORESET\" e \"\")"
                             '(:scale-positions "independent" :offset-intent "preserve") "autocad-2022" :advanced)
  (check-command-requirement "ALV-CMD-044" "(command \"_.ANNOUPDATE\" e \"\")"
                             '(:annotation-style "non-annotative" :alternate-scales "present" :scale-intent "preserve") "autocad-2022" :advanced)
  (let ((facts '(:dimension-length "different" :dimension-use "drawing-distance"))
        (add "(command \"_.DIMJOGLINE\" dim '(3 4))"))
    (assert (drawing-hit "ALV-CMD-045" add facts "autocad-2022"))
    (assert (not (drawing-hit "ALV-CMD-045" add facts "bricscad-v25")))
    (dolist (input '("\"_Remove\" dim" "dim" "dim unknown"))
      (assert (not (drawing-hit "ALV-CMD-045" (format nil "(command \"_.DIMJOGLINE\" ~A)" input)
                                facts "autocad-2022")))))
  (check-command-requirement "ALV-CMD-045" "(command \"_.DIMJOGLINE\" dim \"\")"
                             '(:dimension-length "different" :dimension-use "drawing-distance") "autocad-2026" :advanced)
  (let ((facts '(:solid-result "3d" :solid-display "filled" :fillmode 0))
        (quad "(command \"_SOLID\" '(0 0) '(2 0) '(0 2) '(2 2) \"\")"))
    (assert (drawing-hit "ALV-CMD-046" quad facts))
    (assert (drawing-hit "ALV-CMD-038" quad facts))
    (assert (not (drawing-hit "ALV-CMD-046" "(command \"_SOLID\" '(0 0) '(2 0) p \"\" \"\")" facts))))
  (check-command-requirement "ALV-CMD-046" "(command \"_.SOLID\" '(0 0) '(1 0) '(0 1) \"\" \"\")"
                             '(:solid-result "3d") "autocad-2022" :advanced)
  (let ((source "(setvar \"CHAMFERA\" 1.0) (setvar \"chamferb\" 2) ")
        (facts '(:chamfer-method "distances" :chammode 1)))
    (flet ((hit (middle &optional (policy facts) (picks "a b"))
             (drawing-hit "ALV-CMD-047" (format nil "~A~A(command \"_.CHAMFER\" ~A)" source middle picks)
                          policy "autocad-2022")))
      (assert (hit ""))
      (assert (hit "(setvar \"CHAMMODE\" 1)" '(:chamfer-method "distances")))
      (assert (not (hit "" '(:chammode 1))))
      (assert (not (hit "" '(:chamfer-method "distances"))))
      (assert (not (hit "" facts "\"_D\" 1 2")))
      (dolist (change '("(setvar \"CHAMMODE\" 0)" "(setvar \"CHAMMODE\" mode)"
                        "(setvar \"CHAMFERA\" n)" "(setvar \"CHAMFERC\" 1.0)"))
        (assert (not (hit change))))))
  (let ((facts '(:trimmode 1 :edge-operation "successful" :edge-use "untrimmed-originals")))
    (flet ((hit (text &optional (policy facts))
             (drawing-hit "ALV-CMD-048" text policy "autocad-2022")))
      (let ((direct "(command \"_.FILLET\" a b)"))
        (assert (hit direct))
        (assert (not (hit direct (cddr facts))))
        (assert (not (hit direct '(:trimmode 1 :edge-use "untrimmed-originals"))))
        (assert (not (hit direct '(:trimmode 1 :edge-operation "successful" :edge-use "independent-copy"))))
        (assert (not (hit (concatenate 'string "(setvar \"TRIMMODE\" 0)" direct)))))
      (assert (hit "(command \"_.CHAMFER\" '(8 0) '(0 8))"))
      (assert (hit "(setvar \"TRIMMODE\" 0)(command \"_.FILLET\" \"_T\" \"_T\" a b)"))
      (assert (not (hit "(command \"_.FILLET\" \"_T\" \"_N\" a b)")))
      (assert (not (hit "(command \"_.CHAMFER\" \"_D\" 1.0 2.0)")))))
  (let ((facts '(:trimextendmode 1 :first-selection "boundaries")))
    (flet ((hit (input &optional (policy facts))
             (drawing-hit "ALV-CMD-049" (format nil "(command ~A)" input) policy)))
      (assert (hit "\"_.TRIM\" edge \"\" obj \"\""))
      (assert (hit "\"_.EXTEND\" e1 e2 \"\" '(1 0) \"\""))
      (assert (hit "\"_.TRIM\" \"_Mode\" \"_Quick\" edge \"\"" (cddr facts)))
      (assert (not (hit "\"_.TRIM\" edge \"\" obj \"\"" (cddr facts))))
      (assert (not (hit "\"_.TRIM\" obj \"\"" '(:trimextendmode 1 :first-selection "objects"))))
      (dolist (input '("\"_.TRIM\" \"_T\" edge \"\" obj \"\"" "\"_.TRIM\" edge"
                       "\"_.EXTEND\" \"_Mode\" \"_Standard\" edge \"\" obj \"\""))
        (assert (not (hit input))))
      (assert (not (drawing-hit "ALV-CMD-049" "(setvar \"TRIMEXTENDMODE\" 0)(command \"_.TRIM\" e \"\" o \"\")" facts)))))
  (let ((facts '(:offseterase 1 :offset-use "live" :offset-operation "successful")))
    (flet ((hit (input suffix &optional (policy facts))
             (drawing-hit "ALV-CMD-050" (format nil "(command \"_.OFFSET\" ~A 2.0 e '(5 5) \"\") ~A" input suffix)
                          policy "autocad-2022")))
      (assert (hit "" "(entget e)"))
      (assert (hit "\"_E\" \"_Y\"" "(setq a e)(setq e other)(entget a)" (cddr facts)))
      (assert (not (hit "\"_Erase\" \"_No\"" "(entget e)")))
      (assert (not (hit "" "(entget e)" (cddr facts))))
      (assert (not (hit "" "(entget e)" '(:offseterase 1 :offset-use "live"))))
      (assert (not (hit "" "(entget e)" '(:offseterase 1 :offset-operation "successful" :offset-use "test-erasure"))))
      (dolist (suffix '("(entget other)" "(setq e other)(entget e)" "(restore-drawing)(entget e)" ""))
        (assert (not (hit "" suffix))))))
  (let ((facts '(:peditaccept 1 :line-entities ("edge") :arc-entities ("curve"))))
    (flet ((hit (input &optional (prefix ""))
             (drawing-hit "ALV-CMD-051" (format nil "~A(command \"_.PEDIT\" ~A \"\")" prefix input) facts)))
      (assert (hit "edge \"_Y\" \"_W\" 0.5"))
      (assert (hit "\"_M\" other curve \"\" \"_Yes\""))
      (assert (not (hit "edge \"_W\" 0.5")))
      (assert (not (hit "other \"_Y\"")))
      (assert (not (hit "edge \"_Y\"" "(setvar \"PEDITACCEPT\" 0)")))
      (assert (not (hit "edge \"_Y\"" "(setq edge other)"))))
    (assert (parse-policy "(alv-policy :schema 1 :command-facts (:peditaccept 1 :line-entities (\"edge\")))")))
  (let ((facts '(:distinct-polylines ("P" "Q"))))
    (assert (drawing-hit "ALV-CMD-052" "(command \"_.CHAMFER\" p q)" facts))
    (dolist (input '("p P" "p line" "\"_Polyline\" p" "p"))
      (assert (not (drawing-hit "ALV-CMD-052" (format nil "(command \"_.CHAMFER\" ~A)" input) facts))))
    (assert (not (drawing-hit "ALV-CMD-052" "(setq q p)(command \"_.CHAMFER\" p q)" facts)))
    (assert (not (drawing-hit "ALV-CMD-052" "(command \"_.CHAMFER\" p q)" nil)))
    (assert (parse-policy "(alv-policy :schema 1 :command-facts (:distinct-polylines (\"p\" \"q\")))")))
  (let ((facts '(:closed-entities ("ring"))) (source "(command \"_.BREAKATPOINT\" ring '(0 2))"))
    (assert (drawing-hit "ALV-CMD-053" source facts "autocad-2022"))
    (assert (not (drawing-hit "ALV-CMD-053" source facts "bricscad-v26")))
    (assert (not (drawing-hit "ALV-CMD-053" source nil "autocad-2022")))
    (assert (not (drawing-hit "ALV-CMD-053" "(command \"_.BREAKATPOINT\" line '(0 2))" facts "autocad-2022")))
    (assert (not (drawing-hit "ALV-CMD-053" (concatenate 'string "(setq ring line)" source) facts "autocad-2022")))
    (assert (parse-policy "(alv-policy :schema 1 :command-facts (:closed-entities (\"ring\")))")))
  (let ((facts '(:line-segment ("Edge" 0 0 10 0) :break-position "literal")))
    (flet ((hit (input &optional (policy facts))
             (drawing-hit "ALV-CMD-054" (format nil "(command ~A)" input) policy "autocad-2022")))
      (assert (hit "\"_.BREAK\" edge \"_F\" '(2 0) '(6.0 1.0)"))
      (assert (hit "\"_.BREAKATPOINT\" edge '(3 4)"))
      (assert (not (hit "\"_.BREAKATPOINT\" edge '(3 4)" (cddr facts))))
      (assert (not (hit "\"_.BREAKATPOINT\" edge '(3 4)" '(:line-segment ("edge" 0 0 10 0) :break-position "projected"))))
      (dolist (input '("\"_.BREAKATPOINT\" other '(3 4)" "\"_.BREAK\" edge '(3 0) '(5 0)"
                       "\"_.BREAKATPOINT\" edge pt" "\"_.BREAKATPOINT\" edge '(11 2)"))
        (assert (not (hit input)))))
    (assert (not (drawing-hit "ALV-CMD-054" "(setq edge other)(command \"_.BREAK\" edge '(3 2) '(6 0))" facts)))
    (assert (parse-policy "(alv-policy :schema 1 :command-facts (:line-segment (\"edge\" 0 0 10 0)))")))
  (let ((facts '(:line-entities ("edge") :stretch-intent "fixed-endpoint")))
    (flet ((hit (input &optional (policy facts))
             (drawing-hit "ALV-CMD-055" (format nil "(command \"_.STRETCH\" ~A)" input) policy)))
      (assert (hit "edge \"\" '(0 0) '(5 0)"))
      (assert (hit "edge \"\" \"_D\" '(-5 0)"))
      (assert (hit "edge \"\" '(0 2) \"\""))
      (assert (not (hit "edge \"\" '(0 0) '(5 0)" (cddr facts))))
      (assert (not (hit "edge \"\" '(0 0) '(5 0)" '(:line-entities ("edge") :stretch-intent "move"))))
      (dolist (input '("\"_C\" '(9 -1) '(11 7) \"\" '(0 0) '(5 0)" "edge \"\" '(1 1) '(1 1)"
                       "edge \"\" base next" "other \"\" '(0 0) '(1 0)"))
        (assert (not (hit input))))))
  (let ((facts '(:join-geometry "noncoplanar" :join-operation "successful" :join-consumer "lwpolyline"))
        (source "(command \"_.JOIN\" a b \"\")"))
    (assert (drawing-hit "ALV-CMD-056" source facts))
    (dolist (kind '("overlapping-lines" "concentric-arc-chain"))
      (assert (drawing-hit "ALV-CMD-056" source (list* :join-geometry kind (cddr facts)) "autocad-2022")))
    (assert (not (drawing-hit "ALV-CMD-056" source (cddr facts))))
    (assert (not (drawing-hit "ALV-CMD-056" source (list* :join-geometry "coplanar" (cddr facts)))))
    (assert (not (drawing-hit "ALV-CMD-056" source (list* :join-consumer "inspect" facts))))
    (dolist (input '("a a \"\"" "a b" "a \"_Close\" \"\""))
      (assert (not (drawing-hit "ALV-CMD-056" (format nil "(command \"_.JOIN\" ~A)" input) facts)))))
  (let ((facts '(:separate-loops ("a" "B") :region-use "entire-result" :region-operation "successful")))
    (flet ((hit (picks suffix &optional (policy facts))
             (drawing-hit "ALV-CMD-057" (format nil "(command \"_.REGION\" ~A \"\") ~A" picks suffix) policy)))
      (assert (hit "a b" "(setq r (entlast))"))
      (assert (not (hit "a b" "(entlast)" (cddr facts))))
      (assert (not (hit "a b" "(entlast)" (list* :region-use "enumerate" facts))))
      (assert (not (hit "a b" "(command \"_.REGEN\")(entlast)")))
      (assert (not (hit "a b" "")))
      (dolist (input '("a" "a A" "a other"))
        (assert (not (hit input "(entlast)"))))))
  (let ((facts '(:union-use "single-solid" :solid-entities ("a" "b")
                 :region-entities ("r") :surface-entities ("s"))))
    (flet ((hit (input &optional (policy facts))
             (drawing-hit "ALV-CMD-058" (format nil "(command \"_.UNION\" ~A \"\")" input) policy)))
      (assert (hit "a b r"))
      (assert (hit "s a"))
      (assert (not (hit "a b")))
      (assert (not (hit "a other")))
      (assert (not (hit "a r" (cddr facts))))
      (assert (not (hit "a r" (list* :union-use "separate-results" (cddr facts)))))
      (assert (not (hit "a r" (list* :region-entities '("a" "r") facts))))))
  (let ((facts '(:edition "lite" :solid-entities ("body") :region-entities ("a" "b"))))
    (flet ((hit (input &optional (policy facts) (target "bricscad-v26"))
             (portable-hit "ALV-CMD-059" (format nil "(command ~A)" input) policy target)))
      (dolist (input '("\"_.UNION\" a body \"\"" "\"_.INTERSECT\" body a \"\""
                       "\"_.SUBTRACT\" a \"\" body \"\"" "\"_.SUBTRACT\" body \"\" a \"\""))
        (assert (eq :error (finding-severity (hit input))))
        (assert (not (hit input (cddr facts))))
        (assert (not (hit input (list* :edition "full" (cddr facts)))))
        (assert (not (hit input facts "autocad-2022"))))
      (assert (not (hit "\"_.UNION\" a b \"\"")))
      (assert (not (hit "\"_.SUBTRACT\" a \"\" other \"\"")))
      (assert (not (portable-hit "ALV-CMD-059" "(setq body a)(command \"_.UNION\" body b \"\")"
                                 facts "bricscad-v25"))))
    (assert (parse-policy "(alv-policy :schema 1 :command-facts (:edition \"lite\" :solid-entities (\"body\")))")))
  (let ((facts '(:minuends ("a") :subtrahends ("B" "c"))))
    (flet ((hit (input &optional (policy facts))
             (drawing-hit "ALV-CMD-060" (format nil "(command \"_.SUBTRACT\" ~A)" input) policy)))
      (assert (hit "b \"\" a \"\""))
      (assert (hit "b c \"\" a \"\""))
      (assert (not (hit "b \"\" a \"\"" (cddr facts))))
      (dolist (input '("a \"\" b \"\"" "b other \"\" a \"\"" "b \"\" a" "b a \"\""))
        (assert (not (hit input))))
      (assert (not (drawing-hit "ALV-CMD-060" "(setq b other)(command \"_.SUBTRACT\" b \"\" a \"\")" facts)))))
  (let ((source "(command \"_.INTERSECT\" a b \"\")")
        (facts '(:disjoint-solids ("a" "B") :intersection-operation "successful" :intersection-use "originals")))
    (assert (drawing-hit "ALV-CMD-061" source facts "autocad-2022"))
    (assert (drawing-hit "ALV-CMD-061" source facts "bricscad-v27"))
    (assert (not (drawing-hit "ALV-CMD-061" source (cddr facts))))
    (assert (not (drawing-hit "ALV-CMD-061" source (list* :intersection-use "copies" facts))))
    (assert (not (drawing-hit "ALV-CMD-061" source (list* :intersection-operation "failed" facts))))
    (assert (not (drawing-hit "ALV-CMD-061" "(command \"_.INTERSECT\" a a \"\")" facts))))
  (let ((facts '(:interference-use "solid")))
    (flet ((hit (input &optional (policy facts))
             (drawing-hit "ALV-CMD-062" (format nil "(command \"_.-INTERFERE\" ~A)" input) policy "autocad-2022")))
      (assert (hit "a \"\" b \"\" \"_N\" \"\""))
      (assert (hit "a b \"\" \"\" \"_No\""))
      (assert (not (hit "a \"\" b \"\" \"_N\"" nil)))
      (dolist (input '("a \"\" b \"\" \"_Y\" \"\"" "a \"\" b \"\" answer" "a \"\" \"_N\"" "a \"\" a \"\" \"_N\""))
        (assert (not (hit input)))))
    (assert (drawing-hit "ALV-CMD-062" "(command \"_.INTERFERE\")" (list* :interference-creation "disabled" facts)))
    (assert (not (drawing-hit "ALV-CMD-062" "(command \"_.INTERFERE\")" facts))))
  (let ((bad "(command \"_.3DMESH\" 1 2)"))
    (assert (eq :error (finding-severity (drawing-hit "ALV-CMD-063" bad nil "autocad-2022"))))
    (assert (drawing-hit "ALV-CMD-063" "(setq n 257)(command \"_.3DMESH\" 2 n)" nil "clautolisp"))
    (assert (drawing-hit "ALV-CMD-063" "(command \"_.3DMESH\" 2 0)" nil))
    (assert (not (drawing-hit "ALV-CMD-063" bad nil "strict")))
    (dolist (input '("2 2 '(0 0) '(0 1) '(1 0) '(1 1)" "2 256" "m 2" "2 n"))
      (assert (not (drawing-hit "ALV-CMD-063" (format nil "(command \"_.3DMESH\" ~A)" input) nil)))))
  (let ((five "'(0 0) '(0 1) '(0 2) '(1 0) '(1 1)"))
    (flet ((hit (size extra &optional (policy '(:terminal "required")) (driver "command"))
             (drawing-hit "ALV-CMD-064" (format nil "(~A \"_.3DMESH\" ~A ~A ~A)" driver size five extra) policy)))
      (assert (eq :error (finding-severity (hit "2 3" ""))))
      (assert (hit "2 3" "" nil "command-s"))
      (assert (hit "2 2" ""))
      (assert (not (hit "2 3" "'(1 2)")))
      (assert (not (hit "2 3" "" nil)))
      (assert (not (hit "2 3" "p")))
      (assert (not (hit "m 3" "")))
      (assert (not (hit "1 3" "")))))
  (let ((facts '(:loft-sections ("A" "b"))))
    (flet ((hit (input &optional (policy facts) (target "autocad-2022"))
             (drawing-hit "ALV-CMD-065" (format nil "(command ~A)" input) policy target)))
      (assert (eq :error (finding-severity (hit "\"_.LOFT\" a \"\" \"\""))))
      (assert (hit "\"_.LOFT\" \"_Mode\" \"_Solid\" b \"\"" facts "bricscad-v25"))
      (assert (hit "\"LISSAGE\" a \"\""))
      (assert (not (hit "\"_.LOFT\" a \"\"" nil)))
      (assert (not (hit "\"_.LOFT\" a \"\"" facts "strict")))
      (dolist (input '("\"_.LOFT\" a b \"\" \"\"" "\"_.LOFT\" a" "\"_.LOFT\" ss \"\""))
        (assert (not (hit input))))
      (assert (not (drawing-hit "ALV-CMD-065" "(setq a ss)(command \"_.LOFT\" a \"\")" facts))))
    (assert (parse-policy "(alv-policy :schema 1 :command-facts (:loft-sections (\"a\")))")))
  (let ((facts '(:open-profiles ("EDGE") :profile-result "solid")))
    (flet ((hit (input &optional (policy facts) (target "autocad-2022"))
             (drawing-hit "ALV-CMD-066" (format nil "(command ~A)" input) policy target)))
      (dolist (input '("\"_.SWEEP\" edge \"\" path" "\"_.REVOLVE\" edge \"\" \"_X\" 360"
                       "\"_.EXTRUDE\" closed edge \"\" 5" "\"_.PRESSPULL\" edge 5 \"\""))
        (assert (hit input))
        (assert (not (hit input (cddr facts))))
        (assert (not (hit input '(:open-profiles ("edge") :profile-result "surface")))))
      (assert (hit "\"_.EXTRUDE\" edge \"\" 5" facts "bricscad-v26"))
      (assert (not (hit "\"_.PRESSPULL\" edge 5" facts "bricscad-v26")))
      (assert (not (hit "\"_.SWEEP\" closed \"\" edge")))
      (assert (not (hit "\"_.EXTRUDE\" closed \"\" \"_Path\" edge")))))
  (let ((facts '(:gapped-enclosure ("top" "side" "base")))
        (source "(command \"_.SURFSCULPT\" side BASE top \"\")"))
    (assert (drawing-hit "ALV-CMD-067" source facts "autocad-2022"))
    (assert (not (drawing-hit "ALV-CMD-067" source nil "autocad-2022")))
    (assert (not (drawing-hit "ALV-CMD-067" source facts "bricscad-v25")))
    (dolist (input '("side base top cap \"\"" "top side \"\"" "top side base"))
      (assert (not (drawing-hit "ALV-CMD-067" (format nil "(command \"SCULPTSURF\" ~A)" input)
                                facts "autocad-2022"))))
    (assert (not (drawing-hit "ALV-CMD-067" (concatenate 'string "(setq top repaired)" source) facts "autocad-2022")))
    (assert (parse-policy "(alv-policy :schema 1 :command-facts (:gapped-enclosure (\"top\" \"base\")))")))
  (let ((facts '(:auto-trimmed ("edge" "sheet") :untrim-use "restore")))
    (flet ((hit (input &optional (policy facts))
             (drawing-hit "ALV-CMD-068" (format nil "(command \"_.SURFUNTRIM\" ~A \"\")" input) policy "autocad-2022")))
      (assert (hit "edge"))
      (assert (hit "\"_SUR\" sheet"))
      (assert (not (hit "other")))
      (assert (not (hit "edge" (cddr facts))))
      (assert (not (hit "edge" '(:auto-trimmed ("edge") :untrim-use "inspect"))))
      (assert (not (hit "other \"\" edge"))))
    (assert (not (drawing-hit "ALV-CMD-068" "(command \"_.SURFUNTRIM\" edge \"\")" facts "bricscad-v26")))
    (assert (parse-policy "(alv-policy :schema 1 :command-facts (:auto-trimmed (\"edge\") :untrim-use \"restore\"))")))
  :done)
