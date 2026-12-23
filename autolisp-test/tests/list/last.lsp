;;;; tests/list/last.lsp -- LAST

(deftest "last-of-three-list"
  '((operator . "LAST") (area . "list") (profile . strict))
  '(last '(1 2 3))
  3)

(deftest "last-of-singleton"
  '((operator . "LAST") (area . "list") (profile . strict))
  '(last '(only))
  'only)

(deftest "last-of-nested"
  '((operator . "LAST") (area . "list") (profile . strict))
  '(last '((a b) (c d)))
  '(c d))

(deftest "last-of-empty-is-nil"
  '((operator . "LAST") (area . "list") (profile . strict))
  '(last nil)
  nil)

;; Measured on AutoCAD 2022 and on BricsCAD V25 / V27, 2026-12-23.
(deftest-error "autocad-last-of-a-dotted-list-signals-error"
  '((operator . "LAST") (area . "list") (profile . autocad))
  '(last '(a b . c))
  'any)

(deftest "bricscad-last-of-a-dotted-list-is-before-the-tail"
  '((operator . "LAST") (area . "list") (profile . bricscad))
  '(last '(a b . c))
  'b)
