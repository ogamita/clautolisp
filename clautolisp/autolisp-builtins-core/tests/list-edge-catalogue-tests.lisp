(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; deferred-error-catalogue-lists, items 3 and 4 (error-processing
;;;; catalogue, AutoCAD 2022 / BricsCAD V25 / V26, 2026-11-03):
;;;; - (append '(1) 2) signals on both products (case 159);
;;;; - (apply '+ '(1 . 2)) and (foreach x '(1 . 2) x) signalled with the
;;;;   HOST Lisp's message (cases 172, 196): AutoLISP errors now, under
;;;;   every dialect (BricsCAD's values wait for the section 7 rules).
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

(test apply-on-a-dotted-argument-list-is-an-autolisp-error
  (dolist (dialect +list-edge-dialects+)
    (let ((message (%edge-error-message dialect "(apply '+ '(1 . 2))")))
      (is (and message (search "APPLY expects a proper list of arguments, got (1 . 2)." message))
          "~S: ~S" dialect message)
      (is (not (and message (search "VALUES-LIST" message))) "~S host message" dialect))
    (is (eql 3 (%edge-run dialect "(apply '+ '(1 2))")) "~S proper" dialect)
    (is (eql 0 (%edge-run dialect "(apply '+ nil)")) "~S nil" dialect)))

(test foreach-on-a-dotted-list-is-an-autolisp-error
  (dolist (dialect +list-edge-dialects+)
    (let ((message (%edge-error-message dialect "(foreach x '(1 . 2) x)")))
      (is (and message (search "FOREACH list argument must evaluate to a proper list" message))
          "~S: ~S" dialect message)
      (is (not (and message (search "is not of type" message))) "~S host message" dialect))
    (is (eql 2 (%edge-run dialect "(foreach x '(1 2) x)")) "~S proper" dialect)))
