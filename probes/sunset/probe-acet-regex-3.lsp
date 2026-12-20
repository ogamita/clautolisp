;;;; probe-acet-regex-3.lsp -- deferred-acet-regex, round 3: ACET-STR-FIND /
;;;; ACET-STR-REPLACE with their REGEX flag, in GUI AutoCAD 2022 and GUI BricsCAD
;;;; V25.2 (2026-12-18/20). Results: results/acet-regex-3-*.txt. On AutoCAD a
;;;; replacement whose pattern can match the empty string, and a** / a*+, HANG
;;;; the product: round 3 skips them there. okw-result-file names the output.
;; Express Tools regex, round 3: what round 2 did not reach (AutoCAD hung on
;; "a**"), without the patterns that hang AutoCAD (a** / a*+ / an empty match
;; in a replace), plus BricsCAD's * and ~ in its wildcard engine.
(setq g-f (open okw-result-file "w"))
(defun g-out (name val) (prin1 (list name val) g-f) (write-line "" g-f))
(defun f (p s ic) (vl-catch-all-apply 'acet-str-find (list p s ic T)))
(defun rp (p n s ic) (vl-catch-all-apply 'acet-str-replace (list p n s ic T)))
(defun sh (v) (if (vl-catch-all-error-p v) (list 'ERR (vl-catch-all-error-message v)) v))
(setq g-acad (wcmatch (strcase (getvar "PROGRAM")) "ACAD*"))
(g-out "program" (getvar "PROGRAM"))
(foreach c '(
  ("case-class" "[A-C]" "xb" nil) ("case-class-ic" "[A-C]" "xb" T) ("case-dot-ic" "A.C" "xabc" T)
  ("wc-hash" "#" "ab3" nil) ("wc-at" "@" "12a" nil) ("wc-comma" "x,b" "ab" nil) ("wc-tilde" "~a" "ab" nil) ("wc-tilde2" "~a" "aab" nil)
  ("wc-tilde3" "x~a" "xbxa" nil) ("wc-qmark" "?" "ab" nil) ("wc-qmark-sub" "b?" "abc" nil) ("wc-backquote" "`#" "a#b" nil)
  ("wc-star-sub" "b*" "abc" nil) ("wc-star-end" "ab*" "xab" nil) ("wc-star-two" "a**" "xabc" nil) ("wc-dot-punct" "a.c" "xa-cx" nil)
  ("wc-tilde-class" "[~a]" "ab" nil) ("wc-whole-vs-sub" "bc" "abcd" nil) ("star-only" "*" "ab" nil) ("plus-greedy" "a+" "baa" nil)
  ("dollar-end" "c$" "abc" nil) ("caret-start" "^a" "ab" nil) ("both-anchors" "^ab$" "ab" nil) ("both-anchors-miss" "^a$" "ab" nil)
  )
  (if (or (not g-acad) (not (member (car c) '("wc-star-two")))) 
    (g-out (strcat "find " (car c)) (sh (f (nth 1 c) (nth 2 c) (nth 3 c))))))
(foreach c '(
  ("all-matches" "a" "x" "banana") ("plus-matches" "an+" "X" "bannana") ("dot-star" "a.*" "X" "xabab") ("anchor-end" "a$" "X" "aaa")
  ("dollar-literal" "b" "$$" "abc") ("backslash-in-repl" "b" "\\1" "abc") ("dot" "a." "X" "a1a2") ("pipe" "a|b" "X" "a|bab")
  ("esc-dot" "\\." "X" "a.b") ("hash" "#" "X" "a1b2") ("at" "@" "X" "1a2b") ("qmark" "?" "X" "ab") ("plus-lit" "+" "X" "a+b")
  ("class-neg" "[^0-9]" "X" "a1b") ("tilde-class" "[~0-9]" "X" "a1b") ("ic-class" "[A-C]" "X" "abd")
  ("star-one-or-opt" "b*" "X" "ab") ("star-one-or-opt2" "ab*" "X" "abab")
  )
  ;; skip for AutoCAD the replacements whose pattern can match empty
  (if (or (not g-acad) (not (member (car c) '("star-one-or-opt" "star-one-or-opt2"))))
    (g-out (strcat "replace " (car c)) (sh (rp (nth 1 c) (nth 2 c) (nth 3 c) nil)))))
(g-out "replace ic-class-ic" (sh (rp "[A-C]" "X" "abd" T)))
(g-out "DONE" T)
(close g-f)
(princ)
