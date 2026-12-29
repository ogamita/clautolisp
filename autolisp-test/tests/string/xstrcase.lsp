;;;; tests/string/xstrcase.lsp -- XSTRCASE

(deftest "xstrcase-upper"
  '((operator . "XSTRCASE") (area . "string") (profile . strict))
  '(xstrcase "abc") "ABC")

;; No second argument, on AutoCAD 2022 as on BricsCAD V25 (probe-split-file-names.lsp).
(deftest-error "xstrcase-lower-flag"
  '((operator . "XSTRCASE") (area . "string") (profile . strict))
  '(xstrcase "ABC" T)
  'any)

(deftest "xstrcase-empty"
  '((operator . "XSTRCASE") (area . "string") (profile . strict))
  '(xstrcase "") "")
