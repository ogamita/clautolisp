;;; probe-useri.lsp -- what an integer sysvar keeps of a value outside its
;;; range: SETVAR's return, then GETVAR's read-back. Measures USERI1..5
;;; (16-bit shorts in the DXF header) and a few other integer sysvars with
;;; 32- and 64-bit values, for the BricsCAD x64 64-bit-integer model
;;; (deferred-bricscad-64-bit-integers follow-up).
;;; Optional: set PU-FILE to an open write stream before loading.

(if (not (boundp 'pu-file)) (setq pu-file nil))

(defun pu-emit (line)
  (princ line) (terpri)
  (if pu-file (write-line line pu-file))
  nil)

(defun pu-show (v / r)
  (setq r (vl-catch-all-apply 'vl-prin1-to-string (list v)))
  (if (vl-catch-all-error-p r) "UNPRINTABLE" (strcat r " [" (vl-princ-to-string (type v)) "]")))

(defun pu-result (r)
  (if (vl-catch-all-error-p r)
      (strcat "ERROR: " (vl-catch-all-error-message r))
      (pu-show r)))

(defun pu-case (sv text / set got)
  (vl-catch-all-apply 'setvar (list sv 0))
  (setq set (vl-catch-all-apply 'setvar (list sv (eval (read text)))))
  (setq got (vl-catch-all-apply 'getvar (list sv)))
  (pu-emit (strcat "PROBE-USERI " sv " | " text
                   " | set=> " (pu-result set)
                   " | get=> " (pu-result got))))

(pu-emit (strcat "PROBE-USERI ACADVER " (getvar "ACADVER")))

(foreach sv '("USERI1" "USERI5")
  (foreach text '("32767" "32768" "-32768" "-32769" "65535" "65536" "65537"
                  "70000" "(* 65536 32767)" "2147483647" "(+ 2147483647 1)"
                  "(+ 2147483647 2)" "(* 65536 65536)" "(1+ (* 65536 65536))"
                  "(+ (* 65536 65536) 5)" "(- (* 65536 65536) 1)"
                  "(* 3 65536 65536)" "(- -2147483647 2)"
                  "(- (* 65536 65536 -1) 7)" "(* 1073741824 1073741824 4)"
                  "(+ (* 1073741824 1073741824 4) 12345)" "1.0" "40000.7" "1e10")
    (pu-case sv text)))

(foreach sv '("OSMODE" "MAXSORT" "AUNITS")
  (setq pu-old (getvar sv))
  (foreach text '("70000" "(+ 2147483647 1)" "(1+ (* 65536 65536))")
    (pu-case sv text))
  (vl-catch-all-apply 'setvar (list sv pu-old)))

;; Sysvars whose documented default needs more than 16 bits: does SETVAR
;; from Lisp keep 32 bits there, or wrap at 16 like the shorts?
(defun pu-case-keep (sv text / set got)
  (setq set (vl-catch-all-apply 'setvar (list sv (eval (read text)))))
  (setq got (vl-catch-all-apply 'getvar (list sv)))
  (pu-emit (strcat "PROBE-USERI " sv " | " text
                   " | set=> " (pu-result set)
                   " | get=> " (pu-result got))))

(foreach sv '("HPMAXLINES" "HPOBJWARNING" "MAXHATCH" "HPMAXCONTOURPOINTS"
              "TREEMAX" "WARNINGMESSAGES" "DGNIMPORTMAX" "CMPDIFFLIMIT"
              "SMOOTHMESHMAXFACE" "PLINEGCENMAX")
  (setq pu-old (vl-catch-all-apply 'getvar (list sv)))
  (pu-emit (strcat "PROBE-USERI " sv " | default | get=> " (pu-result pu-old)))
  (if (and pu-old (not (vl-catch-all-error-p pu-old)))
      (progn
        (foreach text '("70000" "100001" "2147483647" "(+ 2147483647 1)"
                        "(1+ (* 65536 65536))" "40000.7" "1e10")
          (pu-case-keep sv text))
        (vl-catch-all-apply 'setvar (list sv pu-old))
        (pu-emit (strcat "PROBE-USERI " sv " | restored | get=> "
                         (pu-result (vl-catch-all-apply 'getvar (list sv))))))))

(pu-emit "PROBE-USERI END")
(princ)
