;;;; probe-dwg-of-ours-2.lsp -- do the DWG files that clautolisp 2.6.229 writes open? The files lie beside the results. r... hold a
;;;; line, a text, a box, a sphere, a cylinder, a circle, two dimensions, an mtext, a polyline, a hatch, an ellipse, a spline, a region,
;;;; a table, a multileader, an insert with an attribute and a point: 18 objects; nt... lack the table and nm... the multileader.
(vl-load-com)
(close (open okw-result-file "w"))
(defun dw-out (dw-s / dw-f) (setq dw-f (open okw-result-file "a")) (write-line dw-s dw-f) (close dw-f))
(setq dw-dir (vl-filename-directory okw-result-file) dw-docs (vla-get-documents (vlax-get-acad-object)))
(foreach dw-x '("r" "nt" "nm")
  (foreach dw-v '("2000" "2004" "2007" "2010")
    (setq dw-n (strcat dw-x dw-v))
    (dw-out (strcat "? " dw-n))
    (setq dw-d (vl-catch-all-apply 'vla-open (list dw-docs (strcat dw-dir "/" dw-n ".dwg") :vlax-true)))
    (if (vl-catch-all-error-p dw-d)
      (dw-out (strcat dw-n " REFUSED " (vl-catch-all-error-message dw-d)))
      (progn
        (setq dw-l nil)
        (vl-catch-all-apply '(lambda () (vlax-for dw-o (vla-get-modelspace dw-d) (setq dw-l (cons (vla-get-objectname dw-o) dw-l)))))
        (dw-out (strcat dw-n " opened " (itoa (length dw-l)) " " (vl-princ-to-string (reverse dw-l))))
        (setq dw-l nil)
        (vl-catch-all-apply '(lambda () (vlax-for dw-o (vla-get-modelspace dw-d)
          (if (= "AcDb3dSolid" (vla-get-objectname dw-o)) (setq dw-l (cons (rtos (vla-get-volume dw-o) 2 3) dw-l))))))
        (dw-out (strcat dw-n " volumes " (vl-princ-to-string (reverse dw-l))))
        (vl-catch-all-apply 'vla-close (list dw-d :vlax-false))))))
(dw-out "END")
