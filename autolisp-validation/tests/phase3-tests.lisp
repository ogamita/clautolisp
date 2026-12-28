(in-package #:clautolisp.alv)

(defun check-rule (id positive negative unknown)
  (dolist (dialect '("strict" "bricscad-v26"))
    (dolist (source (list positive negative unknown))
      (let* ((a (analyze-string source :dialect dialect :advanced t))
             (hit (find id (analysis-diagnostics a) :test #'equal :key #'finding-id)))
        (unless (if (equal positive source) (and hit (finding-span hit)) (null hit))
          (error "Unexpected ~A for ~A under ~A" id source dialect))))))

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
  :done)
