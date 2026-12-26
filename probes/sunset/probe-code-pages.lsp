;; probe-code-pages.lsp -- the files of make-code-page-files.py, opened and saved in three versions: what DWGCODEPAGE is, and
;; whether each save went. The texts of the w-*.dxf are to be compared then (make-code-page-files.py read).
(setq okw-file (open okw-result-file "w"))
(close okw-file)
(vl-load-com)
(defun say (x / f) (setq f (open okw-result-file "a")) (write-line (vl-prin1-to-string x) f) (close f))
(setq od-dir (vl-filename-directory okw-result-file) od-docs (vla-get-documents (vlax-get-acad-object)))
(defun od-try (od-fn / od-r) (setq od-r (vl-catch-all-apply od-fn)) (if (vl-catch-all-error-p od-r) (list 'err (vl-catch-all-error-message od-r)) od-r))
(defun od-one (od-file / od-d od-r)
  (setq od-r (od-try (function (lambda () (setq od-d (vla-open od-docs (strcat od-dir "/" od-file ".dxf"))) T))))
  (if (/= T od-r) (say (list od-file od-r))
    (progn (say (list od-file (od-try (function (lambda () (vlax-variant-value (vla-getvariable od-d "DWGCODEPAGE")))))
        (od-try (function (lambda () (vla-saveas od-d (strcat od-dir "/w-" od-file "-10.dxf") 49) T)))
        (od-try (function (lambda () (vla-saveas od-d (strcat od-dir "/w-" od-file "-04.dxf") 25) T)))
        (od-try (function (lambda () (vla-saveas od-d (strcat od-dir "/w-" od-file "-12.dxf") 1) T)))))
      (od-try (function (lambda () (vla-close od-d :vlax-false)))))))
(foreach od-name '("n88595" "nansi1250" "nansi1251" "nansi1252" "nansi1253" "nansi1254" "nansi1255" "nansi1256"
                  "nansi1257" "nansi1258" "nansi1361" "nansi874" "nansi932" "nansi936" "nansi949" "nansi950" "nascii"
                  "nbig5" "ndos437" "ndos850" "ndos852" "ndos855" "ndos857" "ndos864" "ndos866" "ndos932" "ndos949"
                  "nfoo" "ngb2312" "niso88591" "niso88595" "njohab" "nksc5601" "nlow1251" "nmacintosh" "nmacroman"
                  "nnone" "nutf8" "oansi1251" "oansi1252" "oansi932" "odos437" "odos850" "onone")
  (od-one od-name))
(say "END")
