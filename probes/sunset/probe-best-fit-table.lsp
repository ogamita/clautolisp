;;;; probe-best-fit-table.lsp -- the whole best-fit table of windows-1252: for each
;;;; code from 256 to 65535 but the surrogates, (ascii (chr CODE)) when it is not
;;;; CODE, as lines "CODE FIT". At LISPSYS 0, on BricsCAD for Windows
;;;; (deferred-dialect-warning-rules-section-7, A.1 and A.3). (2026-12-23)
(setq bf-file (open okw-result-file "w"))
(write-line (strcat "product " (vl-princ-to-string (getvar "PRODUCT")) " " (vl-princ-to-string (getvar "_VERNUM")) " LISPSYS " (vl-princ-to-string (getvar "LISPSYS")) " LOCALE " (vl-princ-to-string (getvar "LOCALE"))) bf-file)
(setq bf-code 256 bf-count 0)
(while (< bf-code 65536)
  (if (= bf-code 55296) (setq bf-code 57344))
  (setq bf-fit (ascii (chr bf-code)))
  (if (/= bf-fit bf-code)
    (progn (setq bf-count (1+ bf-count))
           (write-line (strcat (itoa bf-code) " " (itoa bf-fit)) bf-file)))
  (setq bf-code (1+ bf-code)))
(write-line (strcat "end " (itoa bf-count)) bf-file)
(close bf-file)
