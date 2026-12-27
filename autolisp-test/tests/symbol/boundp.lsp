;;;; tests/symbol/boundp.lsp -- BOUNDP

(deftest "boundp-after-setq-true"
  '((operator . "BOUNDP") (area . "symbol") (profile . strict))
  '(progn (setq bp-existing 1) (boundp 'bp-existing))
  T)

(deftest "boundp-of-undefined-symbol"
  '((operator . "BOUNDP") (area . "symbol") (profile . strict))
  '(boundp 'bp-completely-undefined-symbol-xyz)
  nil)

;; nil on AutoCAD 2022 and on BricsCAD V25 / V26 (error catalogue, case 214).
(deftest "boundp-of-nil"
  '((operator . "BOUNDP") (area . "symbol") (profile . strict))
  '(boundp 'nil)
  nil)

(deftest "boundp-of-T"
  '((operator . "BOUNDP") (area . "symbol") (profile . strict))
  '(boundp 'T)
  T)
