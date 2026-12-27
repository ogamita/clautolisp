;;;; probe-dwg-of-ours.lsp -- do the DWG files that clautolisp writes open? The files lie beside the results: v14... were written
;;;; with LibreDWG 0.14, v15... with 0.15 (2026-12-26). They hold a line, a circle, a text, an mtext, a polyline, an insert and a
;;;; dimension: 7 objects.
(vl-load-com)
(close (open okw-result-file "w"))
(defun dw-out (dw-s / dw-f) (setq dw-f (open okw-result-file "a")) (write-line dw-s dw-f) (close dw-f))
(setq dw-dir (vl-filename-directory okw-result-file) dw-docs (vla-get-documents (vlax-get-acad-object)))
(foreach dw-x '("14" "15")
  (foreach dw-v '("r2000" "r2004" "r2007" "r2010" "r2013" "r2018")
    (setq dw-n (strcat "v" dw-x dw-v))
    (dw-out (strcat "? " dw-n))
    (setq dw-d (vl-catch-all-apply 'vla-open (list dw-docs (strcat dw-dir "/" dw-n ".dwg") :vlax-true)))
    (if (vl-catch-all-error-p dw-d)
      (dw-out (strcat dw-n " REFUSED " (vl-catch-all-error-message dw-d)))
      (progn
        (setq dw-l nil)
        (vl-catch-all-apply '(lambda () (vlax-for dw-o (vla-get-modelspace dw-d) (setq dw-l (cons (vla-get-objectname dw-o) dw-l)))))
        (dw-out (strcat dw-n " opened " (itoa (length dw-l)) " " (vl-princ-to-string (reverse dw-l))))
        (vl-catch-all-apply 'vla-close (list dw-d :vlax-false))))))
(dw-out "END")
