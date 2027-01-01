;; probe-linetype-files-2.lsp -- more about files of linetypes: blanks, letters, turned texts, several names, Create, and the lengths of
;; the dashes of the linetypes of the products (numbers only) (2027-01-01)
(vl-load-com)
(close (open okw-result-file "w"))
(defun lf-out (lfo-s / lfo-f) (setq lfo-f (open okw-result-file "a")) (write-line lfo-s lfo-f) (close lfo-f))
(defun lf-p (lfp-x / lfp-s) (cond ((null lfp-x) "nil") ((= 'REAL (type lfp-x)) (rtos lfp-x 2 6)) ((= 'ENAME (type lfp-x)) (strcat "<" (lf-p (cdr (assoc 2 (entget lfp-x)))) "|" (lf-p (cdr (assoc 3 (entget lfp-x)))) ">"))
  ((= 'LIST (type lfp-x)) (setq lfp-s "(") (while (and lfp-x (listp lfp-x)) (setq lfp-s (strcat lfp-s (lf-p (car lfp-x)) " ") lfp-x (cdr lfp-x)))
    (if lfp-x (strcat lfp-s ". " (lf-p lfp-x) ")") (strcat lfp-s ")")))
  (T (vl-prin1-to-string lfp-x))))
(setvar "CMDECHO" 0) (setvar "OSMODE" 0) (setvar "DIMZIN" 0) (setvar "EXPERT" 0)
(lf-out (strcat "product " (vl-prin1-to-string (getvar "PRODUCT"))))
(setq lf-doc (vla-get-activedocument (vlax-get-acad-object)) lf-lts (vla-get-linetypes lf-doc) lf-n 0)
(setq lf-file (vl-filename-mktemp "lfone" nil ".lin") lf-two (vl-filename-mktemp "lftwo" nil ".lin"))
(defun lf-write (lfw-n lfw-l / lfw-f) (setq lfw-f (open lfw-n "w")) (foreach lfw-x lfw-l (write-line lfw-x lfw-f)) (close lfw-f))
(lf-write lf-file '("*LA,blank after the A"
  "A, 1,-1"
  "*LB,blank before a comma"
  "A,1 ,-1"
  "*LC,blanks at the end"
  "A,1,-1  "
  "*LD,small letter"
  "a,1,-1"
  "*LE,blank before the A"
  " A,1,-1"
  "*LF ,blank after the name"
  "A,1,-1"
  "*LG, blanks around the text "
  "A,1,-1"
  "*LH,tab"
  "A,1,\t-1"
  "*LI,upright"
  "A,.5,-.2,[\"GO\",Standard,S=.1,U=0.0,X=-0.1,Y=-.05],-.25"
  "*LJ,upright 45"
  "A,.5,-.2,[\"GO\",Standard,S=.1,U=45,X=-0.1,Y=-.05],-.25"
  "*LK,degrees"
  "A,.5,-.2,[\"GO\",Standard,S=.1,R=30d],-.25"
  "*LL,radians"
  "A,.5,-.2,[\"GO\",Standard,S=.1,R=1r],-.25"
  "*LM,grads"
  "A,.5,-.2,[\"GO\",Standard,S=.1,A=100g],-.25"
  "*LN,no scale"
  "A,.5,-.2,[\"GO\",Standard],-.25"
  "*LO,small letters"
  "A,.5,-.2,[\"GO\",standard,s=.1,r=20,x=1,y=2],-.25"
  "*LP,blanks inside"
  "A,.5,-.2,[\"GO\", Standard, S=.1],-.25"
  "*LQ,comma in the text"
  "A,.5,-.2,[\"G,O\",Standard,S=.1],-.25"
  "*LR,text last"
  "A,.5,-.2,[\"GO\",Standard,S=.1]"
  "*LS,text first"
  "A,[\"GO\",Standard,S=.1],.5,-.2"
  "*LT,shape"
  "A,.25,-.1,[132,ltypeshp.shx,x=-.1,s=.1],-.1,1"
  "*LU,shape by name"
  "A,.25,-.1,[BOX,ltypeshp.shx,x=-.1,s=.1],-.1,1"
  "*LV,dash and dot"
  "A,1,0"
  "*LW,dot and gap and dash"
  "A,0,-1,1"
  "*LX,ends with a dash"
  "A,1,-1,1"
  "*LY,two gaps"
  "A,1,-1,-1"
  "*LZ,no commas"
  "A 1 -1"
  "*L1,comma at the end"
  "A,1,-1,"
  "*L2"
  "A,1,-1"
  "*L3,fraction"
  "A,1/2,-1"
  "*L4,exponent"
  "A,1e0,-1"
  "; a comment between"
  ""
  "*L5,unit"
  "A,1\",-1"
  "*L6/B,name with a slash"
  "A,1,-1"
  "*L7 C,name with a blank"
  "A,1,-1"
  "*l8,small name"
  "A,1,-1"
  "*L9,before a comment"
  "A,1,-1"
  "*LQ1,comment inside"
  "; here it is"
  "A,1,-1"
  "*LQ2,empty line inside"
  ""
  "A,1,-1"))
(defun lf-show (lfs-n / lfs-e)
  (setq lfs-e (tblobjname "LTYPE" lfs-n))
  (if lfs-e (lf-p (mapcar '(lambda (lfs-g) (if (= 340 (car lfs-g)) (cons 340 (cdr lfs-g)) lfs-g)) (vl-remove-if '(lambda (lfs-g) (member (car lfs-g) '(-1 0 5 100 102 330 360))) (entget lfs-e)))) "none"))
(defun lf-try (lft-w lft-f lft-n / lft-r)
  (setq lf-n (1+ lf-n) lft-r (vl-catch-all-apply 'eval (list lft-f)))
  (lf-out (strcat (itoa lf-n) " " lft-w " -> " (if (vl-catch-all-error-p lft-r) "ERROR" (lf-p (if (= 'VLA-OBJECT (type lft-r)) "<object>" lft-r))) " : " (lf-show lft-n))))
(foreach lf-x '("LA" "LB" "LC" "LD" "LE" "LF" "LG" "LH" "LI" "LJ" "LK" "LL" "LM" "LN" "LO" "LP" "LQ" "LR" "LS" "LT" "LU" "LV" "LW" "LX" "LY" "LZ" "L1" "L2" "L3" "L4" "L5" "L6/B" "L7 C" "l8" "L9" "LQ1" "LQ2")
  (lf-try (strcat "Load " lf-x) '(vla-load lf-lts lf-x lf-file) lf-x))
(lf-try "Load LF with a blank" '(vla-load lf-lts "LF " lf-file) "LF ")
; several of which one is there
(defun lf-gone () (foreach lf-x '("MA" "MB" "MC" "MD") (vl-catch-all-apply '(lambda () (vla-delete (vla-item lf-lts lf-x))))))
(defun lf-all (lfa-w) (lf-out (strcat "  " lfa-w " " (apply 'strcat (mapcar '(lambda (lf-x) (if (tblsearch "LTYPE" lf-x) (strcat lf-x "=" (lf-p (cdr (assoc 40 (tblsearch "LTYPE" lf-x)))) " ") "")) '("MA" "MB" "MC" "MD"))))))
(lf-write lf-two '("*MA,a" "A,1,-1" "*MB,b" "A,2,-2" "*MC,bad" "D,3,-3" "*MD,d" "A,4,-4"))
(lf-try "Load M*" '(vla-load lf-lts "M*" lf-two) "MA") (lf-all "M*")
(lf-gone) (vl-catch-all-apply 'vla-load (list lf-lts "MB" lf-two))
(lf-try "Load M* with MB there" '(vla-load lf-lts "M*" lf-two) "MA") (lf-all "MB there")
(lf-gone) (lf-try "Load MA,MD" '(vla-load lf-lts "MA,MD" lf-two) "MA") (lf-all "MA,MD")
(lf-gone) (lf-try "Load M?" '(vla-load lf-lts "M?" lf-two) "MA") (lf-all "M?")
(lf-gone) (lf-try "Load [no name]" '(vla-load lf-lts "" lf-two) "MA") (lf-all "none")
(lf-gone) (lf-try "Load M[AD]" '(vla-load lf-lts "M[AD]" lf-two) "MA") (lf-all "M[AD]")
(lf-try "Load Continuous" '(vla-load lf-lts "Continuous" lf-two) "Continuous")
(lf-try "Load ByLayer" '(vla-load lf-lts "ByLayer" lf-two) "ByLayer")
(lf-try "Load integer" '(vla-load lf-lts 5 lf-two) "MA")
(defun lf-cmd (lfc-w lfc-l lfc-n / lfc-x lfc-s)
  (setq lfc-s "") (setvar "CMDECHO" 1) (command "_.-LINETYPE")
  (foreach lfc-x lfc-l (if (> (getvar "CMDACTIVE") 0) (command lfc-x)) (setq lfc-s (strcat lfc-s "[" (vl-string-trim "\n " (getvar "LASTPROMPT")) "]")))
  (repeat 3 (if (> (getvar "CMDACTIVE") 0) (command))) (setvar "CMDECHO" 0)
  (lf-out (strcat (itoa (setq lf-n (1+ lf-n))) " " lfc-w " -> " (getvar "CELTYPE") " : " (lf-show lfc-n) (if lf-prompts (strcat " " lfc-s) ""))))
(setq lf-prompts T lf-vendor (= "BricsCAD" (getvar "PRODUCT")) lf-fd (getvar "FILEDIA")) (setvar "FILEDIA" 0)
(setq lf-three (vl-filename-mktemp "lfthree" nil ".lin") lf-four (vl-filename-mktemp "lffour" nil ".lin"))
(lf-write lf-three '("*NA,there already" "A,1,-1"))
(lf-gone)
(lf-cmd "command Load bad MC" (list "_L" "MC" lf-two "") "MC")
(lf-cmd "command Load M*" (list "_L" "M*" lf-two "") "MD") (lf-all "command M*")
(lf-cmd "command Load M* again" (list "_L" "MA,MB" lf-two "_N" "_Y" "") "MB")
(lf-cmd "command Load unknown" (list "_L" "MQ" lf-two "") "MQ")
(lf-cmd "command Load no type" (list "_L" "MA" (substr lf-two 1 (- (strlen lf-two) 4)) "_Y" "") "MA")
(lf-cmd "command Create" (list "_C" "NB" lf-three "my text" "1,-1,0,-1" "") "NB")
(lf-cmd "command Create again" (list "_C" "NB" lf-three "other" "2,-2" "") "NB")
(lf-cmd "command Create in a new file" (list "_C" "NC" lf-four "new file" "3,-3" "") "NC")
(defun lf-cat (lfk-n / lfk-f lfk-x) (if (setq lfk-f (open lfk-n "r")) (progn (while (setq lfk-x (read-line lfk-f)) (lf-out (strcat "  | " lfk-x))) (close lfk-f)) (lf-out "  | no file")))
(lf-cat lf-three) (lf-cat lf-four)
(setvar "FILEDIA" lf-fd)
; the linetypes of the products
(defun lf-names (lfn-p / lfn-f lfn-x lfn-r lfn-i)
  (if (setq lfn-f (open lfn-p "r"))
    (progn (while (setq lfn-x (read-line lfn-f))
        (if (= "*" (substr lfn-x 1 1)) (progn (setq lfn-i (vl-string-search "," lfn-x)) (setq lfn-r (cons (if lfn-i (substr lfn-x 2 (1- lfn-i)) (substr lfn-x 2)) lfn-r)))))
      (close lfn-f) (reverse lfn-r))))
(defun lf-dashes (lfd-n / lfd-e) (setq lfd-e (tblobjname "LTYPE" lfd-n))
  (if lfd-e (lf-p (mapcar '(lambda (lfd-g) (if (= 340 (car lfd-g)) (cdr lfd-g) (if (= 49 (car lfd-g)) (cdr lfd-g) lfd-g))) (vl-remove-if-not '(lambda (lfd-g) (member (car lfd-g) '(49 75 340 46 50 44 45 9))) (entget lfd-e)))) "none"))
(foreach lf-name (if lf-vendor '("default.lin" "iso.lin") '("acad.lin" "acadiso.lin"))
  (setq lf-path (findfile lf-name)) (lf-out (strcat "FILE " lf-name " " (if lf-path "there" "none")))
  (if lf-path (foreach lf-x (lf-names lf-path)
    (vl-catch-all-apply '(lambda () (vla-load lf-lts lf-x lf-path)))
    (lf-out (strcat "  " lf-x " " (lf-dashes lf-x)))
    (vl-catch-all-apply '(lambda () (vla-delete (vla-item lf-lts lf-x)))))))
(foreach lf-x (list lf-file lf-two lf-three lf-four) (vl-catch-all-apply 'vl-file-delete (list lf-x)))
(lf-out "END")
(princ)
