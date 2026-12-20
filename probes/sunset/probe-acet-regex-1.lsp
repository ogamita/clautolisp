;;;; probe-acet-regex-1.lsp -- deferred-acet-regex, round 1: ACET-STR-FIND /
;;;; ACET-STR-REPLACE with their REGEX flag, in GUI AutoCAD 2022 and GUI BricsCAD
;;;; V25.2 (2026-12-18/20). Results: results/acet-regex-1-*.txt. On AutoCAD a
;;;; replacement whose pattern can match the empty string, and a** / a*+, HANG
;;;; the product: round 3 skips them there. okw-result-file names the output.
;; Express Tools regex syntax: acet-str-find / acet-str-replace with REGEX T.
(setq g-f (open okw-result-file "w"))
(defun g-out (name val) (prin1 (list name val) g-f) (write-line "" g-f))
(defun g-try (name text / r)
  (setq r (vl-catch-all-apply '(lambda () (eval (read text)))))
  (g-out name (if (vl-catch-all-error-p r) (list 'ERROR (vl-catch-all-error-message r)) r)))
(defun f (p s) (vl-catch-all-apply 'acet-str-find (list p s nil T)))
(defun fi (p s) (vl-catch-all-apply 'acet-str-find (list p s T T)))
(defun rp (p n s) (vl-catch-all-apply 'acet-str-replace (list p n s nil T)))
(defun rpi (p n s) (vl-catch-all-apply 'acet-str-replace (list p n s T T)))
(defun sh (v) (if (vl-catch-all-error-p v) (list 'ERR (vl-catch-all-error-message v)) v))
(foreach c '(
  ("dot" "a.c" "xxabcx") ("star" "ab*c" "xac") ("plus" "ab+c" "xac") ("qmark" "ab?c" "xac")
  ("brace-n" "a{2}" "baaa") ("brace-nm" "a{2,3}b" "aaab") ("brace-n-" "a{2,}" "xaaaa")
  ("class" "[0-9]+" "ab12c") ("negclass" "[^a-c]" "abcd") ("class-range-letters" "[x-z]" "abyz")
  ("digit" "\\d+" "ab12") ("nondigit" "\\D" "12a3") ("word" "\\w+" "  ab_1 ") ("space" "\\s" "ab c") ("nonspace" "\\S" "  x")
  ("anchor-start" "^ab" "abab") ("anchor-start-miss" "^b" "abab") ("anchor-end" "b$" "abab") ("alt" "cat|dog" "a dog")
  ("group" "(ab)+" "xababx") ("wordb" "\\bcat\\b" "concat cat") ("lookahead" "a(?=b)" "acab") ("nongreedy" "a.*?b" "xaxbxb")
  ("escape-dot" "a\\.c" "abc a.c") ("backref" "(a)\\1" "xaab") ("posix" "[[:digit:]]" "ab3") ("hex" "\\x41" "zAz") ("tab" "\\t" "a\tb")
  ("case-default" "B" "abc") ("star-greedy-len" "a.*b" "xaxbxb") ("empty-match" "x*" "abc") ("lit-brace" "{" "a{b")
  ("unicode-class" "[é]" "café") ("caret-in-class" "[\\^]" "a^b") ("nul" "" "abc")
  )
  (g-out (strcat "find " (car c)) (list (sh (f (cadr c) (caddr c))) (sh (fi (cadr c) (caddr c))))))
(foreach c '(
  ("simple" "[0-9]" "#" "a1b22") ("plus" "[0-9]+" "#" "a1b22") ("dollar1" "(a)(b)" "$2$1" "xabx") ("backslash1" "(a)(b)" "\\2\\1" "xabx")
  ("dollar0" "b" "[$0]" "abc") ("amp" "b" "[&]" "abc") ("dollar-amp" "b" "[$&]" "abc") ("ignorecase" "B" "x" "abBc")
  ("anchor" "^a" "x" "aaa") ("empty" "x*" "-" "ab") ("nongreedy" "a.*?b" "X" "aXbaYb") ("literal-dollar" "b" "$$" "abc")
  )
  (g-out (strcat "replace " (car c)) (list (sh (rp (nth 1 c) (nth 2 c) (nth 3 c))) (sh (rpi (nth 1 c) (nth 2 c) (nth 3 c))))))
(g-out "DONE" T)
(close g-f)
(princ)
