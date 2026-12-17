;; probe-shown-symbol-names.lsp -- every predefined symbol whose shown name
;; (vl-symbol-name) is not upper case, one per line, after (vl-load-com).
;; Run on AutoCAD 2022 accoreconsole 2026-12-17 (autocad-symbol-case-preserved);
;; its output is autocad-2022-shown-symbol-names.txt, sorted.
(setq sr-f (open okw-result-file "w"))
(vl-load-com)
(setq sc-all (atoms-family 1))
(write-line (strcat "TOTAL " (itoa (length sc-all))) sr-f)
(setq sc-n 0)
(foreach a sc-all
  (setq sc-shown (vl-symbol-name (read a)))
  (if (/= sc-shown (strcase sc-shown))
    (progn (setq sc-n (1+ sc-n)) (write-line sc-shown sr-f))))
(write-line (strcat "MIXED " (itoa sc-n)) sr-f)
(write-line "SC3-DONE" sr-f)
(close sr-f)
