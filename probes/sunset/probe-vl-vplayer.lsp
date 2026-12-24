;;;; probe-vl-vplayer.lsp -- VL-VPLAYER-GET-... and VL-VPLAYER-SET-... of BricsCAD (AutoCAD has none of them)
(vl-load-com)
(close (open okw-result-file "w"))
(defun vq-out (s / o) (setq o (open okw-result-file "a")) (write-line s o) (close o))
(defun vq-str (x) (vl-prin1-to-string x))
(vq-out (strcat "product " (vq-str (getvar "PRODUCT")) " " (vq-str (getvar "ACADVER"))))
(setvar "CMDECHO" 0) (setvar "OSMODE" 0)
(defun vq-names (x) (cond ((= 'ENAME (type x)) (cond ((= x vq-v1) 'V1) ((= x vq-v2) 'V2) ((= x vq-e1) 'E1) (t 'ENAME))) ((and (listp x) x) (cons (vq-names (car x)) (vq-names (cdr x)))) (t x)))
(defun vq-try (vq-x / vq-r) (setq vq-r (vl-catch-all-apply 'eval (list vq-x))) (if (vl-catch-all-error-p vq-r) (list 'error (vl-catch-all-error-message vq-r)) (vq-names vq-r)))
(defun vq (vq-x) (vq-out (strcat (vq-str vq-x) " => " (vq-str (vq-try vq-x)))))
;; the overrides of a layer as they are in its extension dictionary
(defun vq-ov (n / x r d) (setq x (cdr (assoc 360 (entget (tblobjname "LAYER" n))))) (if x (foreach p (entget x) (if (= 3 (car p)) (progn (setq d (dictsearch x (cdr p))) (setq r (cons (cons (substr (cdr p) 17 5) (vl-remove nil (mapcar '(lambda (g) (cond ((= 335 (car g)) (cdr (assoc 69 (entget (cdr g))))) ((= 343 (car g)) (cdr (assoc 2 (entget (cdr g))))) ((member (car g) '(420 91 440)) (cdr g)))) (cdr (member (assoc 280 d) d))))) r)))))) (reverse r))
(defun vq-all (l v) (list (vl-vplayer-get-color l v) (vl-vplayer-get-linetype l v) (vl-vplayer-get-lineweight l v) (vl-vplayer-get-transparency l v)))
(defun vq-tr (n) (cdr (assoc -3 (entget (tblobjname "LAYER" n) '("AcCmTransparency")))))
(if (= "BricsCAD" (getvar "PRODUCT")) (progn
(command "_.-LAYER" "_N" "L1,L2,L3,L4,L5" "_C" "3" "L2" "_LW" "0.5" "L2" "_TR" "40" "L2" "_C" "_T" "10,20,30" "L3" "")
(entmake '((0 . "LTYPE") (100 . "AcDbSymbolTableRecord") (100 . "AcDbLinetypeTableRecord") (2 . "VQDASH") (70 . 0) (3 . "- -") (72 . 65) (73 . 2) (40 . 0.75) (49 . 0.5) (74 . 0) (49 . -0.25) (74 . 0)))
(setvar "CTAB" (car (layoutlist)))
(command "_.MVIEW" '(1.0 1.0) '(5.0 4.0)) (setq vq-v1 (entlast))
(command "_.MVIEW" '(6.0 1.0) '(9.0 4.0)) (setq vq-v2 (entlast))
(setq vq-e1 (tblobjname "LAYER" "L1") vq-n1 (cdr (assoc 69 (entget vq-v1))) vq-n2 (cdr (assoc 69 (entget vq-v2))))
(foreach vq-x '(
 (list vq-n1 vq-n2)
 ;; the values of the layers
 (vq-all "L1" vq-v1) (vq-all "L2" vq-v1) (vq-all "L3" vq-v1) (vq-all "l2" vq-n2) (vq-all vq-e1 vq-n1) (vq-tr "L2")
 (vq-all "L1" 1) (vq-ov "L1")
 ;; the colours
 (vl-vplayer-set-color "L1" vq-v1 1) (vl-vplayer-get-color "L1" vq-v1) (vl-vplayer-get-color "L1" vq-v2) (vq-ov "L1")
 (vl-vplayer-set-color vq-e1 vq-n2 5) (vq-ov "L1")
 (vl-vplayer-set-truecolor "L1" vq-v1 660510) (vl-vplayer-get-color "L1" vq-v1) (vq-ov "L1")
 (vl-vplayer-set-color "L1" vq-v1 nil) (vl-vplayer-get-color "L1" vq-v1) (vq-ov "L1")
 (vl-vplayer-set-color "L1" vq-v1 nil) (vl-vplayer-set-truecolor "L1" vq-n2 nil) (vl-vplayer-get-color "L1" vq-n2) (vq-ov "L1")
 (vl-vplayer-set-truecolor "L1" vq-n2 16777215) (vl-vplayer-get-color "L1" vq-n2) (vl-vplayer-set-color "L1" vq-n2 nil) (vq-ov "L1")
 ;; the colour that the layer has
 (vl-vplayer-set-color "L1" vq-v1 7) (vl-vplayer-get-color "L1" vq-v1) (vq-ov "L1") (vl-vplayer-set-truecolor "L3" vq-v1 660510) (vl-vplayer-get-color "L3" vq-v1) (vq-ov "L3")
 ;; not to be sent: (vl-vplayer-set-color "L4" vq-v1 0) stops BricsCAD V25 and V27; so no value out of range here
 ;; the linetypes
 (vl-vplayer-set-linetype "L1" vq-v1 "VQDASH") (vl-vplayer-get-linetype "L1" vq-v1) (vq-ov "L1") (vl-vplayer-set-linetype "L1" vq-v2 (tblobjname "LTYPE" "VQDASH")) (vl-vplayer-get-linetype "L1" vq-v2) (vl-vplayer-set-linetype "L1" vq-v1 "NOSUCH") (vl-vplayer-get-linetype "L1" vq-v1) (vl-vplayer-set-linetype "L1" vq-v1 "vqdash") (vl-vplayer-set-linetype "L1" vq-v1 "ByLayer") (vl-vplayer-get-linetype "L1" vq-v1) (vl-vplayer-set-linetype "L1" vq-v1 "Continuous") (vl-vplayer-get-linetype "L1" vq-v1) (vq-ov "L1") (vl-vplayer-set-linetype "L1" vq-v1 nil) (vl-vplayer-set-linetype "L1" vq-v2 nil) (vq-ov "L1")
 ;; the line weights
 (vl-vplayer-set-lineweight "L1" vq-v1 50) (vl-vplayer-get-lineweight "L1" vq-v1) (vq-ov "L1") (vl-vplayer-set-lineweight "L1" vq-v1 -1) (vl-vplayer-get-lineweight "L1" vq-v1) (vl-vplayer-set-lineweight "L1" vq-v1 -3) (vl-vplayer-get-lineweight "L1" vq-v1) (vq-ov "L1") (vl-vplayer-set-lineweight "L1" vq-v1 0.5) (vl-vplayer-get-lineweight "L1" vq-v1) (vl-vplayer-set-lineweight "L1" vq-v1 nil) (vq-ov "L1") (vl-vplayer-get-lineweight "L2" vq-v1)
 ;; the transparencies
 (vl-vplayer-set-transparency "L1" vq-v1 100) (vl-vplayer-get-transparency "L1" vq-v1) (vq-ov "L1") (vl-vplayer-set-transparency "L1" vq-v1 0.25) (vl-vplayer-get-transparency "L1" vq-v1) (vq-ov "L1") (vl-vplayer-set-transparency "L1" vq-v1 0) (vl-vplayer-get-transparency "L1" vq-v1) (vq-ov "L1") (vl-vplayer-set-transparency "L1" vq-v1 255) (vl-vplayer-get-transparency "L1" vq-v1) (vq-ov "L1") (vl-vplayer-set-transparency "L1" vq-v1 1.0) (vl-vplayer-get-transparency "L1" vq-v1) (vl-vplayer-set-transparency "L1" vq-v1 0.0) (vl-vplayer-get-transparency "L1" vq-v1) (vl-vplayer-set-transparency "L1" vq-v1 1) (vl-vplayer-get-transparency "L1" vq-v1) (vq-ov "L1") (vl-vplayer-set-transparency "L1" vq-v1 nil) (vq-ov "L1") (vl-vplayer-get-transparency "L2" vq-v1)
 ;; lists of layers and of viewports
 (vl-vplayer-set-color (list "L4" "L5") (list vq-v1 vq-n2) 2) (vq-ov "L4") (vq-ov "L5") (vl-vplayer-set-color (list vq-e1 "NOSUCH") vq-v1 4) (vq-ov "L1") (vl-vplayer-set-color (list "NOSUCH" "L2") vq-v1 4) (vq-ov "L2") (vl-vplayer-set-color "L2" (list 77 vq-v1) 6) (vq-ov "L2") (vl-vplayer-set-color "L4,L5" vq-v1 1) (vl-vplayer-set-color "*" vq-v1 1) (vq-ov "L5")
 (vl-vplayer-set-color '() vq-v1 1) (vl-vplayer-set-color "L5" '() 1) (vq-ov "L5")
 ;; the sheet
 (vl-vplayer-set-color "L5" 1 1) (vl-vplayer-get-color "L5" 1) (vq-ov "L5")
 ;; what is not there, and what is no argument
 (vl-vplayer-get-color "NOSUCH" vq-v1) (vl-vplayer-get-color "L1" 77) (vl-vplayer-get-color "L1" vq-e1) (vl-vplayer-get-color vq-v1 vq-v1) (vl-vplayer-get-color 1 vq-v1) (vl-vplayer-get-color "L1" "2") (vl-vplayer-get-color "L1") (vl-vplayer-get-color "L1" nil) (vl-vplayer-get-color nil vq-v1) (vl-vplayer-get-color "L1" vq-v1 1) (vl-vplayer-get-color (list "L1") vq-v1) (vl-vplayer-get-color "L1" (list vq-v1))
 (vl-vplayer-get-linetype "NOSUCH" vq-v1) (vl-vplayer-get-linetype "L1" 77) (vl-vplayer-get-lineweight "NOSUCH" vq-v1) (vl-vplayer-get-lineweight "L1" 77) (vl-vplayer-get-transparency "NOSUCH" vq-v1) (vl-vplayer-get-transparency "L1" 77)
 (vl-vplayer-set-color "NOSUCH" vq-v1 1) (vl-vplayer-set-color "L1" 77 1) (vl-vplayer-set-color "L1" vq-e1 1) (vl-vplayer-set-color 1 vq-v1 1) (vl-vplayer-set-color "L1" vq-v1) (vl-vplayer-set-color nil vq-v1 1) (vl-vplayer-set-color "L1" nil 1) (vl-vplayer-set-linetype "L1" vq-v1 1) (vl-vplayer-set-lineweight "L1" vq-v1 "1") (vl-vplayer-set-transparency "L1" vq-v1 "1") (vl-vplayer-set-truecolor "L1" vq-v1 "1") (vq-ov "L1")
 ;; in the Model tab, for the viewports of the layout
 (setvar "TILEMODE" 1) (vl-vplayer-get-color "L4" vq-v1) (vl-vplayer-get-color "L4" vq-n1) (vl-vplayer-get-color "L4" 1) (vl-vplayer-set-color "L3" vq-v1 1) (vl-vplayer-set-color "L3" vq-n2 1) (vq-ov "L3")
 ) (vq vq-x))))
(vq-out "END")
