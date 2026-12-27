;;;; tests/list/subst.lsp -- SUBST

(deftest "subst-replaces-occurrence"
  '((operator . "SUBST") (area . "list") (profile . strict))
  '(subst 'X 'b '(a b c))
  '(a X c))

(deftest "subst-no-match-returns-input"
  '((operator . "SUBST") (area . "list") (profile . strict))
  '(subst 'X 'z '(a b c))
  '(a b c))

(deftest "subst-replaces-all-equal-occurrences"
  '((operator . "SUBST") (area . "list") (profile . strict))
  '(subst 'X 'b '(a b c b d))
  '(a X c X d))

(deftest "subst-empty-list"
  '((operator . "SUBST") (area . "list") (profile . strict))
  '(subst 'X 'a nil)
  nil)

;; The elements of the list only, on AutoCAD 2022 and on BricsCAD V25 / V27
;; (measured 2026-12-23).
(deftest "subst-leaves-sublists-alone"
  '((operator . "SUBST") (area . "list") (profile . strict))
  '(subst 'X 'b '(a (b) b))
  '(a (b) X))
