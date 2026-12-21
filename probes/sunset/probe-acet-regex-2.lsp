;;;; probe-acet-regex-2.lsp -- deferred-acet-regex, round 2: ACET-STR-FIND /
;;;; ACET-STR-REPLACE with their REGEX flag, in GUI AutoCAD 2022 and GUI BricsCAD
;;;; V25.2 (2026-12-18/20). Results: results/acet-regex-2-*.txt. On AutoCAD a
;;;; replacement whose pattern can match the empty string, and a** / a*+, HANG
;;;; the product: round 3 skips them there. okw-result-file names the output.
;; Express Tools regex, round 2: the ambiguous cases (AutoCAD's small engine).
(setq g-f (open okw-result-file "w"))
(defun g-out (name val) (prin1 (list name val) g-f) (write-line "" g-f))
(defun f (p s) (vl-catch-all-apply 'acet-str-find (list p s nil T)))
(defun rp (p n s) (vl-catch-all-apply 'acet-str-replace (list p n s nil T)))
(defun sh (v) (if (vl-catch-all-error-p v) (list 'ERR (vl-catch-all-error-message v)) v))
(foreach c '(
  ("q-literal" "a?c" "xa?cx") ("q-wild" "a?c" "xabcx") ("q-wild2" "a?c" "xacx")
  ("star-backtrack" "a*a" "baaa") ("star-start" "*a" "b*a") ("star-after-class" "[0-9]*x" "ab12x") ("plus-backtrack" "a+ab" "xaaab")
  ("dot-star-end" "a.*" "xab") ("dot-newline" "a.b" "a\nb") ("esc-star" "a\\*b" "xa*b") ("esc-plus" "a\\+b" "xa+b") ("esc-bracket" "\\[a" "x[a")
  ("esc-backslash" "a\\\\b" "xa\\b") ("esc-n" "a\\nb" "xa\nb") ("esc-other" "\\q" "xqx") ("esc-dollar" "a\\$" "xa$x") ("esc-caret" "\\^a" "x^a")
  ("class-close-first" "[]a]" "x]") ("class-dash-end" "[a-]" "x-") ("class-dash-start" "[-a]" "x-") ("class-esc-close" "[\\]]" "x]")
  ("class-two-ranges" "[a-cx-z]" "mmy") ("class-neg-range" "[^0-9]+" "12ab3") ("caret-mid" "a^b" "xa^b") ("dollar-mid" "a$b" "xa$b")
  ("paren-literal" "(ab)" "x(ab)") ("pipe-literal" "a|b" "xa|b") ("brace-literal" "a{2}" "xa{2}") ("unclosed-class" "[ab" "x[ab")
  ("plus-start" "+a" "b+a") ("double-star" "a**" "xaa") ("star-plus" "a*+" "xaa+")
  ("case-class" "[A-C]" "xb")
  ("wc-hash" "#" "ab3") ("wc-at" "@" "12a") ("wc-comma" "x,b" "ab") ("wc-tilde" "~a" "ab") ("wc-qmark" "?" "ab")
  ("wc-qmark-sub" "b?" "abc") ("wc-backquote" "`#" "a#b") ("wc-star-sub" "b*" "abc") ("wc-dot-punct" "a.c" "xa-cx")
  ("wc-tilde-class" "[~a]" "ab") ("wc-whole-vs-sub" "bc" "abcd")
  )
  (g-out (strcat "find " (car c)) (sh (f (cadr c) (caddr c)))))
(g-out "find case-class-ic" (sh (vl-catch-all-apply 'acet-str-find (list "[A-C]" "xb" T T))))
(foreach c '(
  ("all-matches" "a" "x" "banana") ("star-matches" "an*" "X" "banana") ("dot-star" "a.*" "X" "xabab") ("anchor-end" "a$" "X" "aaa")
  ("dollar-literal" "b" "$$" "abc") ("backslash-in-repl" "b" "\\1" "abc")
  ("dot" "a." "X" "a1a2") ("star-nonempty" "a*" "X" "caab") ("dollar-anchor" "b$" "X" "abb") ("pipe" "a|b" "X" "a|bab")
  ("esc-dot" "\\." "X" "a.b") ("hash" "#" "X" "a1b2") ("at" "@" "X" "1a2b") ("qmark" "?" "X" "ab") ("plus-lit" "+" "X" "a+b")
  ("class-neg" "[^0-9]" "X" "a1b") ("tilde-class" "[~0-9]" "X" "a1b") ("ic-class" "[A-C]" "X" "abd")
  )
  (g-out (strcat "replace " (car c)) (sh (rp (nth 1 c) (nth 2 c) (nth 3 c)))))
(g-out "DONE" T)
(close g-f)
(princ)
