(in-package #:clautolisp.autolisp-reader.tests)

(in-suite autolisp-reader-suite)

(defun %literal-under (dialect-name text)
  (let ((token (first (read-result-objects
                       (tokenize-string
                        text :options (reader-options-from-dialect
                                       (find-autolisp-dialect dialect-name)))))))
    (values (token-kind token) (token-value token))))

(test integer-literal-width-follows-the-dialect
  "BricsCAD x64 reads integer literals up to 2^63-1 (V25 / V26, probe-int64);
AutoCAD and the portable dialects keep 32 bits (deferred-bricscad-64-bit-integers)."
  (is (= 64 (clautolisp.autolisp-reader:autolisp-dialect-integer-bits (find-autolisp-dialect :bricscad-v25))))
  (is (= 64 (clautolisp.autolisp-reader:autolisp-dialect-integer-bits (find-autolisp-dialect :bricscad-v26))))
  (is (= 32 (clautolisp.autolisp-reader:autolisp-dialect-integer-bits (find-autolisp-dialect :autocad-2026))))
  (is (= 32 (clautolisp.autolisp-reader:autolisp-dialect-integer-bits (find-autolisp-dialect :strict))))
  (dolist (dialect '(:bricscad-v25 :bricscad-v26))
    (multiple-value-bind (kind value) (%literal-under dialect "4294967296")
      (is (eq :integer kind))
      (is (eql 4294967296 value)))
    (multiple-value-bind (kind value) (%literal-under dialect "9223372036854775807")
      (is (eq :integer kind))
      (is (eql 9223372036854775807 value)))
    (is (eq :real (%literal-under dialect "9223372036854775808")))
    (is (eq :real (%literal-under dialect "-9223372036854775808"))
        "-2^63 reads as a real on BricsCAD too: the sign is not part of the range check")
    (is (eq :real (%literal-under dialect "99999999999999999999"))))
  (is (eq :real (%literal-under :autocad-2026 "4294967296")))
  (is (eq :real (%literal-under :autocad-2026 "2147483648"))))

(test integer-overflow-warning
  (let* ((result (tokenize-string "2147483648"
                                  :warn-on-integer-overflow-p t))
         (token (first (read-result-objects result)))
         (diagnostics (read-result-diagnostics result)))
    (is (eq :real (token-kind token)))
    (is (typep token 'token))
    (is (= 1 (length diagnostics)))
    (is (eq :warning (diagnostic-severity (first diagnostics))))
    (is (eq :integer-overflow-read-as-real
            (diagnostic-code (first diagnostics))))))
