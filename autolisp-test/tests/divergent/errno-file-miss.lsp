;;; ERRNO after OPEN / FINDFILE of a missing file.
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
