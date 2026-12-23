(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; deferred-error-catalogue-lists, items 3 and 4 (error-processing
;;;; catalogue, AutoCAD 2022 / BricsCAD V25 / V26, 2026-11-03):
;;;; - (append '(1) 2) signals on both products (case 159);
;;;; - each dialect's answer for dotted lists, atoms and reals as indexes:
;;;;   probes/sunset/probe-catalogue-gaps-5.lsp (2026-12-23), AutoCAD 2022,
;;;;   BricsCAD V25 / V27; the results are in probes/sunset/results/.
;;;; Uses %EDGE-RUN (numeric-edge-catalogue-tests.lisp).

(defparameter +list-edge-dialects+ '(:strict :autocad-2022 :bricscad-v25 :bricscad-v27))

(defun %edge-error-message (dialect source)
  (let ((result (%edge-run dialect source)))
    (and (consp result) (eq :error (first result)) (second result))))

(test append-refuses-a-last-argument-that-is-not-a-list
  (dolist (dialect +list-edge-dialects+)
    (let ((message (%edge-error-message dialect "(append '(1) 2)")))
      (is (and message (search "APPEND expects a list, got 2." message))
          "~S: ~S" dialect message))
    ;; a list, nil, and no argument at all are unchanged
    (is (equal '(1 2 3) (%edge-run dialect "(append '(1) '(2 3))")) "~S lists" dialect)
    (is (equal '(1) (%edge-run dialect "(append '(1) nil)")) "~S nil" dialect)
    (is (null (%edge-run dialect "(append)")) "~S none" dialect)))

(defvar *edge-runner* '%edge-run
  "What %EDGE-ROWS runs a source with: called with the dialect and the source.")

(defun %edge-value-p (expected result)
  "Whether RESULT is the EXPECTED value of a row: :ERROR for an error, T for the
symbol T."
  (case expected
    (:error (and (consp result) (eq :error (first result))))
    ((t) (eq result (clautolisp.autolisp-runtime:intern-autolisp-symbol "T")))
    (t (equal expected result))))

(defun %reported-p (result)
  "Whether RESULT is the error that --strict signals for a dialect warning."
  (and (consp result) (eq :error (first result))
       (stringp (second result))
       (plusp (length (second result)))
       (char= #\[ (char (second result) 0))))

(defun %edge-rows (rows)
  "Each of ROWS is (SOURCE OTHERS AUTOCAD BRICSCAD): the value of SOURCE under
strict with its warnings, AutoCAD 2022, BricsCAD V25 / V27; :ERROR for an error, T
for the symbol T. And strict itself signals [TAG] where the products differ, and
only there -- or prints it, for the tags that stay warnings
(deferred-dialect-warning-rules-section-7)."
  (loop for (source . expected) in rows
        do (loop for dialect in +list-edge-dialects+
                 for value in (list (first expected) (second expected)
                                    (third expected) (third expected))
                 for result = (let ((*strict-warns* t))
                                (funcall *edge-runner* dialect source))
                 do (is (%edge-value-p value result)
                        "~S ~A: ~S instead of ~S" dialect source result value))
           (let* ((log (make-string-output-stream))
                  (strict (let ((*strict-warns* nil) (*edge-log* log))
                            (funcall *edge-runner* :strict source)))
                  (printed (get-output-stream-string log))
                  (reported (or (%reported-p strict)
                                (search "[host-answer]" printed)
                                (search "[result-order]" printed)
                                (search "[vl-exit-message]" printed))))
             (if (equal (second expected) (third expected))
                 (is (not reported) "~A: reported, the products agreeing: ~S ~A"
                     source strict printed)
                 (is (not (null reported)) "~A: not reported: ~S ~A" source strict printed)))))

(test dotted-lists-and-atoms-per-dialect
  (%edge-rows
   '(("(last '(1 2 . 3))"                  :error :error 2)
     ("(last 1)"                           :error :error :error)
     ("(append '(1 . 2) '(3))"             :error :error (1 3))
     ("(append '(1 . 2) '(3 . 4))"         :error :error (1 3 . 4))
     ("(append '(1 . 2) '(3 . 4) '(5))"    :error :error (1 3 5))
     ("(append '(1 . 2) nil)"              :error :error (1 . 2))
     ("(append nil '(1 . 2) nil)"          :error :error (1))
     ("(append '(1 . 2) '(3) nil)"         :error :error (1 3))
     ("(append '(1) '(3 . 4))"             (1 3 . 4) :error (1 3 . 4))
     ("(append '(1 . 2))"                  (1 . 2) :error (1 . 2))
     ("(append nil 5 nil)"                 :error :error :error)
     ("(apply '+ '(1 2 . 3))"              :error :error 3)
     ("(apply 'list '(1 2 . 3))"           :error :error (1 2))
     ("(apply 'list 1)"                    :error :error :error)
     ("(apply '+ nil)"                     0 0 0))))

(test subst-replaces-the-elements-of-the-list-only
  (%edge-rows
   '(("(subst 1 2 '(2 (2) 3))"             (1 (2) 3) (1 (2) 3) (1 (2) 3))
     ("(subst 1 '(2) '(1 2))"              (1 2) (1 2) (1 2))
     ("(subst 1 '(2) '(1 (2)))"            (1 1) (1 1) (1 1))
     ("(subst 1 2 nil)"                    nil nil nil)
     ("(subst 1 2 3)"                      3 :error 3)
     ("(subst 1 2 2)"                      2 :error 2)
     ("(subst 1 2 '(3 . 2))"               (3 . 2) :error (3))
     ("(subst 1 2 '(2 . 3))"               (1 . 3) :error (1)))))

(test nth-walks-no-further-than-its-index
  (%edge-rows
   '(("(nth 0 '(1 . 2))"                   1 1 1)
     ("(nth 5 '(1 2))"                     nil nil nil)
     ("(nth 0 nil)"                        :error :error :error)
     ("(nth 1 nil)"                        :error :error :error)
     ("(nth 0 1)"                          :error :error :error)
     ("(nth 1 '(1 . 2))"                   :error :error :error)
     ("(nth 1.9 '(1 2))"                   :error :error 2)
     ("(nth -0.5 '(1 2))"                  :error :error 1)
     ("(nth -1.5 '(1 2))"                  :error :error :error)
     ("(nth 2.0 '(1 2))"                   :error :error nil))))

(test foreach-on-what-is-not-a-proper-list
  (%edge-rows
   '(("(foreach x 1 7)"                    :error :error 1)
     ("(foreach x 1)"                      :error :error 1)
     ("(foreach x nil 7)"                  nil nil nil)
     ("(foreach x '(1 . 2) x)"             :error :error 1)
     ("(foreach x '(1 2 . 3) 7)"           :error :error 7)
     ("(foreach x '(1 2) x)"               2 2 2)
     ;; the elements before the tail are walked before the error
     ("(progn (setq seen nil) (vl-catch-all-apply '(lambda () (foreach x '(1 2 . 3) (setq seen (cons x seen)))) nil) seen)"
      (2 1) (2 1) (2 1))
     ;; and the variable is given back its value
     ("(progn (setq x 9) (vl-catch-all-apply '(lambda () (foreach x '(1 . 2) x)) nil) x)"
      9 9 9))))
