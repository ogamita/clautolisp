;;;; tests/list/nth.lsp -- NTH

(deftest "nth-zero-first-element"
  '((operator . "NTH") (area . "list") (profile . strict))
  '(nth 0 '(a b c))
  'a)

(deftest "nth-one-second-element"
  '((operator . "NTH") (area . "list") (profile . strict))
  '(nth 1 '(a b c))
  'b)

(deftest "nth-two-third-element"
  '((operator . "NTH") (area . "list") (profile . strict))
  '(nth 2 '(a b c))
  'c)

(deftest "nth-out-of-bounds-returns-nil"
  '((operator . "NTH") (area . "list") (profile . strict))
  '(nth 10 '(a b c))
  nil)

;; An error on AutoCAD 2022 and on BricsCAD V25 / V27 (measured 2026-12-23).
(deftest-error "nth-of-the-empty-list-signals-error"
  '((operator . "NTH") (area . "list") (profile . strict))
  '(nth 0 nil)
  'argument)
