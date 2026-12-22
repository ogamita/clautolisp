;;; ERRNO after OPEN / FINDFILE of a missing file, and HANDENT of an
;;; unknown handle.
;;;
;;; BricsCAD V25.2 fr_FR and V27.1 en_US Windows leave ERRNO alone (0 after
;;; (setvar "ERRNO" 0)): errno-eol-probe.lsp section G, 2026-12-14. The
;;; strict twins are tests/sysvar/coupling-errno.lsp
;;; sysvar-errno-{open,findfile}-miss-sets-22.

(deftest "bricscad-errno-open-miss-leaves-errno"
  '((operator . "ERRNO") (area . "sysvar") (profile . bricscad)
    (authority . tested-bricscad))
  '(progn (setvar "ERRNO" 0)
          (open "/no/such/file" "r")
          (getvar "ERRNO"))
  0)

(deftest "bricscad-errno-findfile-miss-leaves-errno"
  '((operator . "ERRNO") (area . "sysvar") (profile . bricscad)
    (authority . tested-bricscad))
  '(progn (setvar "ERRNO" 0)
          (findfile "/no/such/path/anywhere/at/all")
          (getvar "ERRNO"))
  0)

;; AutoCAD 2022 sets 13 here (sysvar-errno-handent-bad-handle-sets-13);
;; BricsCAD V25 and V27 leave ERRNO (measured 2026-12-22).
(deftest "bricscad-errno-handent-miss-leaves-errno"
  '((operator . "ERRNO") (area . "sysvar") (profile . bricscad)
    (authority . tested-bricscad))
  '(progn (setvar "ERRNO" 0)
          (handent "ZZZZ")
          (getvar "ERRNO"))
  0)
