(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; Files of linetypes: what is taken and refused in them by Linetypes.Load and -LINETYPE, and the dashes of the usual linetypes when there
;;;; is no file: answers of AutoCAD 2022 and BricsCAD V25, 2027-01-01: probe-linetype-files.lsp, -2, -3 and -4.

(test linetypes-of-a-file
  (let ((program "(defun lf-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(defun lf-p (lfp-x / lfp-s) (cond ((null lfp-x) \"nil\") ((= 'REAL (type lfp-x)) (rtos lfp-x 2 6)) ((= 'ENAME (type lfp-x)) (strcat \"<\" (lf-p (cdr (assoc 2 (entget lfp-x)))) \"|\" (lf-p (cdr (assoc 3 (entget lfp-x)))) \">\"))
  ((= 'LIST (type lfp-x)) (setq lfp-s \"(\") (while (and lfp-x (listp lfp-x)) (setq lfp-s (strcat lfp-s (lf-p (car lfp-x)) \" \") lfp-x (cdr lfp-x)))
    (if lfp-x (strcat lfp-s \". \" (lf-p lfp-x) \")\") (strcat lfp-s \")\")))
  (T (vl-prin1-to-string lfp-x))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0) (setvar \"EXPERT\" 0)
(setq lf-doc (vla-get-activedocument (vlax-get-acad-object)) lf-lts (vla-get-linetypes lf-doc) lf-n 0)
(setq lf-file (vl-filename-mktemp \"lfone\" nil \".lin\") lf-two (vl-filename-mktemp \"lftwo\" nil \".lin\"))
(defun lf-write (lfw-n lfw-l / lfw-f) (setq lfw-f (open lfw-n \"w\")) (foreach lfw-x lfw-l (write-line lfw-x lfw-f)) (close lfw-f))
(lf-write lf-file '(\";; a comment\" \"*LFA,Text of A _ _ _\" \"A,.5,-.25\" \"\" \"*LFB,with , a comma\" \"A, 1.0 , -0.25 , 0 , -.25\" \"*LFC\" \"A,1,-1\" \"*LFD , spaces around \" \"a,1,-1\"
  \"*LFE,starts with a gap\" \"A,-.5,.5\" \"*LFF,no alignment\" \"1,-1\" \"*LFG,another letter\" \"D,1,-1\" \"*LFH,one dash\" \"A,1\" \"*LFI,a dot first\" \"A,0,-.25\"
  \"*LFJ,twelve\" \"A,1,-1,2,-1,3,-1,4,-1,5,-1,6,-1\" \"*LFK,thirteen\" \"A,1,-1,2,-1,3,-1,4,-1,5,-1,6,-1,7\" \"*LFL,text\" \"A,.5,-.2,[\\\"GAS\\\",STANDARD,S=.1,R=0.0,X=-0.1,Y=-.05],-.25\"
  \"*LFM,text turned\" \"A,.5,-.2,[\\\"GO\\\",Standard,S=.1,A=90,X=-0.1,Y=-.05],-.25\" \"*LFN,text upright\" \"A,.5,-.2,[\\\"GO\\\",Standard,S=.1,U=10d,X=-0.1,Y=-.05],-.25\"
  \"*LFO,style that is not there\" \"A,.5,-.2,[\\\"GO\\\",NOSTYLE,S=.1],-.25\" \"*LFP,shape of a file that is not there\" \"A,.5,-.2,[BOX,nofile.shx,S=.1],-.25\"
  \"*LFQ,not a number\" \"A,1,x,2\" \"*LFR,two lines\" \"A,1,\" \"-1\" \"*LFS,comment after\" \"A,1,-1 ; comment\" \"*LFT,all dashes\" \"A,1,2,3\" \"*LFU,empty item\" \"A,1,,-1\" \"*LFV,no pattern\" \"*LFW,after it\" \"A,2,-2\"
  \"*LFX,a long description that goes on and on, over more than forty-seven characters, to see where it is cut\" \"A,1,-1\" \"*lfa,the same name again\" \"A,9,-9\" \"*LFY,two texts\" \"A,1,-.2,[\\\"A\\\",Standard,S=.1],-.2,[\\\"B\\\",Standard,S=.2,R=45,X=.1],-.2\"
  \"*LFZ,big\" \"A,1e2,-1E1\" \"*LF1,plus\" \"A,+1,-1\" \"*LF2,only gaps\" \"A,-1,-1\" \"*LF3,zeros\" \"A,0,0\" \"* LF4,a space before\" \"A,1,-1\" \"*LF5,name last without an end of line\" \"A,1,-1\"))
(defun lf-show (lfs-n / lfs-e)
  (setq lfs-e (tblobjname \"LTYPE\" lfs-n))
  (if lfs-e (lf-p (mapcar '(lambda (lfs-g) (if (= 340 (car lfs-g)) (cons 340 (cdr lfs-g)) lfs-g)) (vl-remove-if '(lambda (lfs-g) (member (car lfs-g) '(-1 0 5 100 102 330 360))) (entget lfs-e)))) \"none\"))
(defun lf-try (lft-w lft-f lft-n / lft-r)
  (setq lf-n (1+ lf-n) lft-r (vl-catch-all-apply 'eval (list lft-f)))
  (lf-out (strcat (itoa lf-n) \" -> \" (if (vl-catch-all-error-p lft-r) \"ERROR\" (lf-p (if (= 'VLA-OBJECT (type lft-r)) \"<object>\" lft-r))) \" : \" (lf-show lft-n))))
(foreach lf-x '(\"LFA\" \"LFB\" \"LFC\" \"LFD\" \"LFE\" \"LFF\" \"LFG\" \"LFH\" \"LFI\" \"LFJ\" \"LFK\" \"LFL\" \"LFM\" \"LFN\" \"LFO\" \"LFP\" \"LFQ\" \"LFR\" \"LFS\" \"LFT\" \"LFU\" \"LFV\" \"LFW\" \"LFX\" \"LFY\" \"LFZ\" \"LF1\" \"LF2\" \"LF3\" \"LF4\" \"LF5\" \"NOTTHERE\")
  (lf-try (strcat \"Load \" lf-x) '(vla-load lf-lts lf-x lf-file) lf-x))
(lf-try \"Load lfb again\" '(vla-load lf-lts \"lfb\" lf-file) \"LFB\")
(lf-try \"Load no file\" '(vla-load lf-lts \"LFQQ\" \"nosuchfile.lin\") \"LFQQ\")
(lf-try \"Load no type\" '(vla-load lf-lts \"LFQQ\" (substr lf-file 1 (- (strlen lf-file) 4))) \"LFQQ\")
(lf-try \"Add\" '(vla-add lf-lts \"LFNEW\") \"LFNEW\")
(lf-write lf-two '(\"*LGA,first\" \"A,1,-1\" \"*LGB,second\" \"A,2,-2\" \"*LHC,third\" \"A,3,-3\" \"*LFA,changed\" \"A,4,-4\" \"*LGD,bad\" \"A,x\"))
(lf-try \"Load LG*\" '(vla-load lf-lts \"LG*\" lf-two) \"LGA\")
(lf-out (strcat \"  LGB \" (lf-show \"LGB\") \" LHC \" (lf-show \"LHC\")))
(lf-try \"Load *\" '(vla-load lf-lts \"*\" lf-two) \"LHC\")
(lf-try \"Load two names\" '(vla-load lf-lts \"LGA,LHC\" lf-two) \"LHC\")
(defun lf-cmd (lfc-w lfc-l lfc-n / lfc-x lfc-s)
  (setq lfc-s \"\") (setvar \"CMDECHO\" 1) (command \"_.-LINETYPE\")
  (foreach lfc-x lfc-l (if (> (getvar \"CMDACTIVE\") 0) (command lfc-x)) (setq lfc-s (strcat lfc-s \"[\" (vl-string-trim \"\\n \" (getvar \"LASTPROMPT\")) \"]\")))
  (repeat 3 (if (> (getvar \"CMDACTIVE\") 0) (command))) (setvar \"CMDECHO\" 0)
  (lf-out (strcat (itoa (setq lf-n (1+ lf-n))) \" -> \" (getvar \"CELTYPE\") \" : \" (lf-show lfc-n) (if lf-prompts (strcat \" \" lfc-s) \"\"))))
(setq lf-prompts nil)
(foreach lf-x '(\"LGA\" \"LGB\" \"LHC\" \"LGD\") (vl-catch-all-apply '(lambda () (vla-delete (vla-item lf-lts lf-x)))))
(lf-cmd \"command Load LGA\" (list \"_L\" \"LGA\" lf-two \"\") \"LGA\")
(lf-cmd \"command Load LG*\" (list \"_L\" \"LG*\" lf-two \"\") \"LGB\")
(lf-cmd \"command Load two\" (list \"_L\" \"LGB,LHC\" lf-two \"\") \"LHC\")
(lf-cmd \"command Load LFA again Yes\" (list \"_L\" \"LFA\" lf-two \"_Y\" \"\") \"LFA\")
(lf-cmd \"command Load LFA again No\" (list \"_L\" \"LFA\" lf-file \"_N\" \"\") \"LFA\")
(lf-cmd \"command Set LGA\" (list \"_S\" \"LGA\" \"\") \"LGA\")
(lf-cmd \"command Set lgb\" (list \"_S\" \"lgb\" \"\") \"LGB\")
(lf-cmd \"command Set bylayer\" (list \"_S\" \"bylayer\" \"\") \"LGB\")
(lf-cmd \"command Set nosuch\" (list \"_S\" \"NOSUCH\" \"_BYLAYER\" \"\") \"NOSUCH\")
(entmake '((0 . \"LAYER\") (100 . \"AcDbSymbolTableRecord\") (100 . \"AcDbLayerTableRecord\") (2 . \"LF-LAY\") (70 . 0) (62 . 3) (6 . \"Continuous\")))
(command \"_.-LAYER\" \"_L\" \"LGA\" \"LF-LAY\" \"\") (repeat 3 (if (> (getvar \"CMDACTIVE\") 0) (command)))
(lf-out (strcat \"layer -> \" (cdr (assoc 6 (tblsearch \"LAYER\" \"LF-LAY\")))))
(setq lf-three (vl-filename-mktemp \"lfthree\" nil \".lin\"))
(lf-write lf-three '(\"*LKA,there already\" \"A,1,-1\"))
(lf-cmd \"command Create\" (list \"_C\" \"LKB\" lf-three \"my text\" \"1,-1,0,-1\" \"\") \"LKB\")
(lf-cmd \"command Create A\" (list \"_C\" \"LKC\" lf-three \"\" \"A,2,-2\" \"\") \"LKC\")
(setq lf-f (open lf-three \"r\")) (while (setq lf-x (read-line lf-f)) (lf-out (strcat \"  | \" lf-x))) (close lf-f)
(foreach lf-x (list lf-file lf-two lf-three) (vl-catch-all-apply 'vl-file-delete (list lf-x)))"))
    (%more-group-values-give :autocad-2022 program "\"1 -> ERROR : ((2 . \\\"LFA\\\") (70 . 0) (3 . \\\"Text of A _ _ _\\\") (72 . 65) (73 . 2) (40 . 0.750000) (49 . 0.500000) (74 . 0) (49 . -0.250000) (74 . 0) )\"
\"2 -> ERROR : none\"
\"3 -> nil : ((2 . \\\"LFC\\\") (70 . 0) (3 . \\\"\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"4 -> ERROR : none\" \"5 -> ERROR : none\" \"6 -> ERROR : none\" \"7 -> ERROR : none\" \"8 -> ERROR : none\"
\"9 -> nil : ((2 . \\\"LFI\\\") (70 . 0) (3 . \\\"a dot first\\\") (72 . 65) (73 . 2) (40 . 0.250000) (49 . 0.000000) (74 . 0) (49 . -0.250000) (74 . 0) )\"
\"10 -> nil : ((2 . \\\"LFJ\\\") (70 . 0) (3 . \\\"twelve\\\") (72 . 65) (73 . 12) (40 . 27.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 2.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 3.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 4.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 5.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 6.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"11 -> ERROR : none\"
\"12 -> nil : ((2 . \\\"LFL\\\") (70 . 0) (3 . \\\"text\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.000000) (44 . -0.100000) (45 . -0.050000) (9 . \\\"GAS\\\") (49 . -0.250000) (74 . 0) )\"
\"13 -> nil : ((2 . \\\"LFM\\\") (70 . 0) (3 . \\\"text turned\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 3) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 1.570796) (44 . -0.100000) (45 . -0.050000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"14 -> ERROR : none\" \"15 -> ERROR : none\" \"16 -> ERROR : none\" \"17 -> ERROR : none\"
\"18 -> nil : ((2 . \\\"LFR\\\") (70 . 0) (3 . \\\"two lines\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"19 -> nil : ((2 . \\\"LFS\\\") (70 . 0) (3 . \\\"comment after\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"20 -> nil : ((2 . \\\"LFT\\\") (70 . 0) (3 . \\\"all dashes\\\") (72 . 65) (73 . 3) (40 . 6.000000) (49 . 1.000000) (74 . 0) (49 . 2.000000) (74 . 0) (49 . 3.000000) (74 . 0) )\"
\"21 -> ERROR : none\" \"22 -> ERROR : none\"
\"23 -> nil : ((2 . \\\"LFW\\\") (70 . 0) (3 . \\\"after it\\\") (72 . 65) (73 . 2) (40 . 4.000000) (49 . 2.000000) (74 . 0) (49 . -2.000000) (74 . 0) )\"
\"24 -> nil : ((2 . \\\"LFX\\\") (70 . 0) (3 . \\\"a long description that goes on and on, over mo\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"25 -> nil : ((2 . \\\"LFY\\\") (70 . 0) (3 . \\\"two texts\\\") (72 . 65) (73 . 4) (40 . 1.600000) (49 . 1.000000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.000000) (44 . 0.000000) (45 . 0.000000) (9 . \\\"A\\\") (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.200000) (50 . 0.785398) (44 . 0.100000) (45 . 0.000000) (9 . \\\"B\\\") (49 . -0.200000) (74 . 0) )\"
\"26 -> nil : ((2 . \\\"LFZ\\\") (70 . 0) (3 . \\\"big\\\") (72 . 65) (73 . 2) (40 . 110.000000) (49 . 100.000000) (74 . 0) (49 . -10.000000) (74 . 0) )\"
\"27 -> nil : ((2 . \\\"LF1\\\") (70 . 0) (3 . \\\"plus\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"28 -> ERROR : none\" \"29 -> ERROR : none\" \"30 -> ERROR : none\"
\"31 -> nil : ((2 . \\\"LF5\\\") (70 . 0) (3 . \\\"name last without an end of line\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"32 -> ERROR : none\" \"33 -> ERROR : none\" \"34 -> ERROR : none\" \"35 -> ERROR : none\"
\"36 -> \\\"<object>\\\" : ((2 . \\\"LFNEW\\\") (70 . 0) (3 . \\\"\\\") (72 . 65) (73 . 0) (40 . 0.000000) )\"
\"37 -> ERROR : ((2 . \\\"LGA\\\") (70 . 0) (3 . \\\"first\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"38 -> ERROR : ((2 . \\\"LHC\\\") (70 . 0) (3 . \\\"third\\\") (72 . 65) (73 . 2) (40 . 6.000000) (49 . 3.000000) (74 . 0) (49 . -3.000000) (74 . 0) )\"
\"39 -> ERROR : ((2 . \\\"LHC\\\") (70 . 0) (3 . \\\"third\\\") (72 . 65) (73 . 2) (40 . 6.000000) (49 . 3.000000) (74 . 0) (49 . -3.000000) (74 . 0) )\"
\"40 -> ByLayer : ((2 . \\\"LGA\\\") (70 . 0) (3 . \\\"first\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"41 -> ByLayer : ((2 . \\\"LGB\\\") (70 . 0) (3 . \\\"second\\\") (72 . 65) (73 . 2) (40 . 4.000000) (49 . 2.000000) (74 . 0) (49 . -2.000000) (74 . 0) )\"
\"42 -> ByLayer : ((2 . \\\"LHC\\\") (70 . 0) (3 . \\\"third\\\") (72 . 65) (73 . 2) (40 . 6.000000) (49 . 3.000000) (74 . 0) (49 . -3.000000) (74 . 0) )\"
\"43 -> ByLayer : ((2 . \\\"LFA\\\") (70 . 0) (3 . \\\"changed\\\") (72 . 65) (73 . 2) (40 . 8.000000) (49 . 4.000000) (74 . 0) (49 . -4.000000) (74 . 0) )\"
\"44 -> ByLayer : ((2 . \\\"LFA\\\") (70 . 0) (3 . \\\"the same name again\\\") (72 . 65) (73 . 2) (40 . 18.000000) (49 . 9.000000) (74 . 0) (49 . -9.000000) (74 . 0) )\"
\"45 -> LGA : ((2 . \\\"LGA\\\") (70 . 0) (3 . \\\"first\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"46 -> LGB : ((2 . \\\"LGB\\\") (70 . 0) (3 . \\\"second\\\") (72 . 65) (73 . 2) (40 . 4.000000) (49 . 2.000000) (74 . 0) (49 . -2.000000) (74 . 0) )\"
\"47 -> ByLayer : ((2 . \\\"LGB\\\") (70 . 0) (3 . \\\"second\\\") (72 . 65) (73 . 2) (40 . 4.000000) (49 . 2.000000) (74 . 0) (49 . -2.000000) (74 . 0) )\"")
    (%more-group-values-give :bricscad-v25 program "\"1 -> ERROR : ((2 . \\\"LFA\\\") (70 . 0) (3 . \\\"Text of A _ _ _\\\") (72 . 65) (73 . 2) (40 . 0.750000) (49 . 0.500000) (74 . 0) (49 . -0.250000) (74 . 0) )\"
\"2 -> nil : ((2 . \\\"LFB\\\") (70 . 0) (3 . \\\"with , a comma\\\") (72 . 65) (73 . 4) (40 . 1.500000) (49 . 1.000000) (74 . 0) (49 . -0.250000) (74 . 0) (49 . 0.000000) (74 . 0) (49 . -0.250000) (74 . 0) )\"
\"3 -> nil : ((2 . \\\"LFC\\\") (70 . 0) (3 . \\\"\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"4 -> ERROR : none\"
\"5 -> nil : ((2 . \\\"LFE\\\") (70 . 0) (3 . \\\"starts with a gap\\\") (72 . 65) (73 . 2) (40 . 1.000000) (49 . -0.500000) (74 . 0) (49 . 0.500000) (74 . 0) )\"
\"6 -> ERROR : none\" \"7 -> ERROR : none\"
\"8 -> nil : ((2 . \\\"LFH\\\") (70 . 0) (3 . \\\"one dash\\\") (72 . 65) (73 . 1) (40 . 1.000000) (49 . 1.000000) (74 . 0) )\"
\"9 -> nil : ((2 . \\\"LFI\\\") (70 . 0) (3 . \\\"a dot first\\\") (72 . 65) (73 . 2) (40 . 0.250000) (49 . 0.000000) (74 . 0) (49 . -0.250000) (74 . 0) )\"
\"10 -> nil : ((2 . \\\"LFJ\\\") (70 . 0) (3 . \\\"twelve\\\") (72 . 65) (73 . 12) (40 . 27.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 2.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 3.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 4.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 5.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 6.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"11 -> nil : ((2 . \\\"LFK\\\") (70 . 0) (3 . \\\"thirteen\\\") (72 . 65) (73 . 12) (40 . 34.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 2.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 3.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 4.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 5.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 6.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"12 -> nil : ((2 . \\\"LFL\\\") (70 . 0) (3 . \\\"text\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.000000) (44 . -0.100000) (45 . -0.050000) (9 . \\\"GAS\\\") (49 . -0.250000) (74 . 0) )\"
\"13 -> nil : ((2 . \\\"LFM\\\") (70 . 0) (3 . \\\"text turned\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 3) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 1.570796) (44 . -0.100000) (45 . -0.050000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"14 -> nil : ((2 . \\\"LFN\\\") (70 . 0) (3 . \\\"text upright\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 10) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.174533) (44 . -0.100000) (45 . -0.050000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"15 -> ERROR : none\" \"16 -> ERROR : none\"
\"17 -> nil : ((2 . \\\"LFQ\\\") (70 . 0) (3 . \\\"not a number\\\") (72 . 65) (73 . 3) (40 . 3.000000) (49 . 1.000000) (74 . 0) (49 . 0.000000) (74 . 0) (49 . 2.000000) (74 . 0) )\"
\"18 -> nil : ((2 . \\\"LFR\\\") (70 . 0) (3 . \\\"two lines\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"19 -> nil : ((2 . \\\"LFS\\\") (70 . 0) (3 . \\\"comment after\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"20 -> nil : ((2 . \\\"LFT\\\") (70 . 0) (3 . \\\"all dashes\\\") (72 . 65) (73 . 3) (40 . 6.000000) (49 . 1.000000) (74 . 0) (49 . 2.000000) (74 . 0) (49 . 3.000000) (74 . 0) )\"
\"21 -> nil : ((2 . \\\"LFU\\\") (70 . 0) (3 . \\\"empty item\\\") (72 . 65) (73 . 3) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . 0.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"22 -> ERROR : none\"
\"23 -> nil : ((2 . \\\"LFW\\\") (70 . 0) (3 . \\\"after it\\\") (72 . 65) (73 . 2) (40 . 4.000000) (49 . 2.000000) (74 . 0) (49 . -2.000000) (74 . 0) )\"
\"24 -> nil : ((2 . \\\"LFX\\\") (70 . 0) (3 . \\\"a long description that goes on and on, over mo\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"25 -> nil : ((2 . \\\"LFY\\\") (70 . 0) (3 . \\\"two texts\\\") (72 . 65) (73 . 4) (40 . 1.600000) (49 . 1.000000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.000000) (44 . 0.000000) (45 . 0.000000) (9 . \\\"A\\\") (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.200000) (50 . 0.785398) (44 . 0.100000) (45 . 0.000000) (9 . \\\"B\\\") (49 . -0.200000) (74 . 0) )\"
\"26 -> nil : ((2 . \\\"LFZ\\\") (70 . 0) (3 . \\\"big\\\") (72 . 65) (73 . 2) (40 . 110.000000) (49 . 100.000000) (74 . 0) (49 . -10.000000) (74 . 0) )\"
\"27 -> nil : ((2 . \\\"LF1\\\") (70 . 0) (3 . \\\"plus\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"28 -> nil : ((2 . \\\"LF2\\\") (70 . 0) (3 . \\\"only gaps\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . -1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"29 -> nil : ((2 . \\\"LF3\\\") (70 . 0) (3 . \\\"zeros\\\") (72 . 65) (73 . 2) (40 . 0.000000) (49 . 0.000000) (74 . 0) (49 . 0.000000) (74 . 0) )\"
\"30 -> ERROR : none\"
\"31 -> nil : ((2 . \\\"LF5\\\") (70 . 0) (3 . \\\"name last without an end of line\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"32 -> ERROR : none\"
\"33 -> ERROR : ((2 . \\\"LFB\\\") (70 . 0) (3 . \\\"with , a comma\\\") (72 . 65) (73 . 4) (40 . 1.500000) (49 . 1.000000) (74 . 0) (49 . -0.250000) (74 . 0) (49 . 0.000000) (74 . 0) (49 . -0.250000) (74 . 0) )\"
\"34 -> ERROR : none\" \"35 -> ERROR : none\"
\"36 -> \\\"<object>\\\" : ((2 . \\\"LFNEW\\\") (70 . 0) (3 . \\\"\\\") (72 . 65) (73 . 0) (40 . 0.000000) )\"
\"37 -> nil : ((2 . \\\"LGA\\\") (70 . 0) (3 . \\\"first\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"38 -> ERROR : none\" \"39 -> ERROR : none\"
\"40 -> ByLayer : ((2 . \\\"LGA\\\") (70 . 0) (3 . \\\"first\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"41 -> ByLayer : ((2 . \\\"LGB\\\") (70 . 0) (3 . \\\"second\\\") (72 . 65) (73 . 2) (40 . 4.000000) (49 . 2.000000) (74 . 0) (49 . -2.000000) (74 . 0) )\"
\"42 -> ByLayer : ((2 . \\\"LHC\\\") (70 . 0) (3 . \\\"third\\\") (72 . 65) (73 . 2) (40 . 6.000000) (49 . 3.000000) (74 . 0) (49 . -3.000000) (74 . 0) )\"
\"43 -> ByLayer : ((2 . \\\"LFA\\\") (70 . 0) (3 . \\\"changed\\\") (72 . 65) (73 . 2) (40 . 8.000000) (49 . 4.000000) (74 . 0) (49 . -4.000000) (74 . 0) )\"
\"44 -> ByLayer : ((2 . \\\"lfa\\\") (70 . 0) (3 . \\\"the same name again\\\") (72 . 65) (73 . 2) (40 . 18.000000) (49 . 9.000000) (74 . 0) (49 . -9.000000) (74 . 0) )\"
\"45 -> LGA : ((2 . \\\"LGA\\\") (70 . 0) (3 . \\\"first\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"46 -> LGB : ((2 . \\\"LGB\\\") (70 . 0) (3 . \\\"second\\\") (72 . 65) (73 . 2) (40 . 4.000000) (49 . 2.000000) (74 . 0) (49 . -2.000000) (74 . 0) )\"
\"47 -> ByLayer : ((2 . \\\"LGB\\\") (70 . 0) (3 . \\\"second\\\") (72 . 65) (73 . 2) (40 . 4.000000) (49 . 2.000000) (74 . 0) (49 . -2.000000) (74 . 0) )\"
\"48 -> ByLayer : none\" \"layer -> LGA\" \"49 -> ByLayer : none\" \"50 -> ByLayer : none\"")))

(test odd-linetypes-of-a-file
  (let ((program "(defun lf-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(vl-load-com)
(defun lf-p (lfp-x / lfp-s) (cond ((null lfp-x) \"nil\") ((= 'REAL (type lfp-x)) (rtos lfp-x 2 6)) ((= 'ENAME (type lfp-x)) (strcat \"<\" (lf-p (cdr (assoc 2 (entget lfp-x)))) \"|\" (lf-p (cdr (assoc 3 (entget lfp-x)))) \">\"))
  ((= 'LIST (type lfp-x)) (setq lfp-s \"(\") (while (and lfp-x (listp lfp-x)) (setq lfp-s (strcat lfp-s (lf-p (car lfp-x)) \" \") lfp-x (cdr lfp-x)))
    (if lfp-x (strcat lfp-s \". \" (lf-p lfp-x) \")\") (strcat lfp-s \")\")))
  (T (vl-prin1-to-string lfp-x))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0) (setvar \"EXPERT\" 0)
(setq lf-doc (vla-get-activedocument (vlax-get-acad-object)) lf-lts (vla-get-linetypes lf-doc) lf-n 0)
(setq lf-file (vl-filename-mktemp \"lfone\" nil \".lin\") lf-two (vl-filename-mktemp \"lftwo\" nil \".lin\"))
(defun lf-write (lfw-n lfw-l / lfw-f) (setq lfw-f (open lfw-n \"w\")) (foreach lfw-x lfw-l (write-line lfw-x lfw-f)) (close lfw-f))
(lf-write lf-file '(\"*LA,blank after the A\"
  \"A, 1,-1\"
  \"*LB,blank before a comma\"
  \"A,1 ,-1\"
  \"*LC,blanks at the end\"
  \"A,1,-1  \"
  \"*LD,small letter\"
  \"a,1,-1\"
  \"*LE,blank before the A\"
  \" A,1,-1\"
  \"*LF ,blank after the name\"
  \"A,1,-1\"
  \"*LG, blanks around the text \"
  \"A,1,-1\"
  \"*LH,tab\"
  \"A,1,\\t-1\"
  \"*LI,upright\"
  \"A,.5,-.2,[\\\"GO\\\",Standard,S=.1,U=0.0,X=-0.1,Y=-.05],-.25\"
  \"*LJ,upright 45\"
  \"A,.5,-.2,[\\\"GO\\\",Standard,S=.1,U=45,X=-0.1,Y=-.05],-.25\"
  \"*LK,degrees\"
  \"A,.5,-.2,[\\\"GO\\\",Standard,S=.1,R=30d],-.25\"
  \"*LL,radians\"
  \"A,.5,-.2,[\\\"GO\\\",Standard,S=.1,R=1r],-.25\"
  \"*LM,grads\"
  \"A,.5,-.2,[\\\"GO\\\",Standard,S=.1,A=100g],-.25\"
  \"*LN,no scale\"
  \"A,.5,-.2,[\\\"GO\\\",Standard],-.25\"
  \"*LO,small letters\"
  \"A,.5,-.2,[\\\"GO\\\",standard,s=.1,r=20,x=1,y=2],-.25\"
  \"*LP,blanks inside\"
  \"A,.5,-.2,[\\\"GO\\\", Standard, S=.1],-.25\"
  \"*LQ,comma in the text\"
  \"A,.5,-.2,[\\\"G,O\\\",Standard,S=.1],-.25\"
  \"*LR,text last\"
  \"A,.5,-.2,[\\\"GO\\\",Standard,S=.1]\"
  \"*LS,text first\"
  \"A,[\\\"GO\\\",Standard,S=.1],.5,-.2\"
  \"*LT,shape\"
  \"A,.25,-.1,[132,ltypeshp.shx,x=-.1,s=.1],-.1,1\"
  \"*LU,shape by name\"
  \"A,.25,-.1,[BOX,ltypeshp.shx,x=-.1,s=.1],-.1,1\"
  \"*LV,dash and dot\"
  \"A,1,0\"
  \"*LW,dot and gap and dash\"
  \"A,0,-1,1\"
  \"*LX,ends with a dash\"
  \"A,1,-1,1\"
  \"*LY,two gaps\"
  \"A,1,-1,-1\"
  \"*LZ,no commas\"
  \"A 1 -1\"
  \"*L1,comma at the end\"
  \"A,1,-1,\"
  \"*L2\"
  \"A,1,-1\"
  \"*L3,fraction\"
  \"A,1/2,-1\"
  \"*L4,exponent\"
  \"A,1e0,-1\"
  \"; a comment between\"
  \"\"
  \"*L5,unit\"
  \"A,1\\\",-1\"
  \"*L6/B,name with a slash\"
  \"A,1,-1\"
  \"*L7 C,name with a blank\"
  \"A,1,-1\"
  \"*l8,small name\"
  \"A,1,-1\"
  \"*L9,before a comment\"
  \"A,1,-1\"
  \"*LQ1,comment inside\"
  \"; here it is\"
  \"A,1,-1\"
  \"*LQ2,empty line inside\"
  \"\"
  \"A,1,-1\"))
(defun lf-show (lfs-n / lfs-e)
  (setq lfs-e (tblobjname \"LTYPE\" lfs-n))
  (if lfs-e (lf-p (mapcar '(lambda (lfs-g) (if (= 340 (car lfs-g)) (cons 340 (cdr lfs-g)) lfs-g)) (vl-remove-if '(lambda (lfs-g) (member (car lfs-g) '(-1 0 5 100 102 330 360))) (entget lfs-e)))) \"none\"))
(defun lf-try (lft-w lft-f lft-n / lft-r)
  (setq lf-n (1+ lf-n) lft-r (vl-catch-all-apply 'eval (list lft-f)))
  (lf-out (strcat (itoa lf-n) \" -> \" (if (vl-catch-all-error-p lft-r) \"ERROR\" (lf-p (if (= 'VLA-OBJECT (type lft-r)) \"<object>\" lft-r))) \" : \" (lf-show lft-n))))
(foreach lf-x '(\"LA\" \"LB\" \"LC\" \"LD\" \"LE\" \"LF\" \"LG\" \"LH\" \"LI\" \"LJ\" \"LK\" \"LL\" \"LM\" \"LN\" \"LO\" \"LP\" \"LQ\" \"LR\" \"LS\" \"LT\" \"LU\" \"LV\" \"LW\" \"LX\" \"LY\" \"LZ\" \"L1\" \"L2\" \"L3\" \"L4\" \"L5\" \"L6/B\" \"L7 C\" \"l8\" \"L9\" \"LQ1\" \"LQ2\")
  (lf-try (strcat \"Load \" lf-x) '(vla-load lf-lts lf-x lf-file) lf-x))
(lf-try \"Load LF with a blank\" '(vla-load lf-lts \"LF \" lf-file) \"LF \")
(defun lf-gone () (foreach lf-x '(\"MA\" \"MB\" \"MC\" \"MD\") (vl-catch-all-apply '(lambda () (vla-delete (vla-item lf-lts lf-x))))))
(defun lf-all (lfa-w) (lf-out (strcat \"  \" lfa-w \" \" (apply 'strcat (mapcar '(lambda (lf-x) (if (tblsearch \"LTYPE\" lf-x) (strcat lf-x \"=\" (lf-p (cdr (assoc 40 (tblsearch \"LTYPE\" lf-x)))) \" \") \"\")) '(\"MA\" \"MB\" \"MC\" \"MD\"))))))
(lf-write lf-two '(\"*MA,a\" \"A,1,-1\" \"*MB,b\" \"A,2,-2\" \"*MC,bad\" \"D,3,-3\" \"*MD,d\" \"A,4,-4\"))
(lf-try \"Load M*\" '(vla-load lf-lts \"M*\" lf-two) \"MA\") (lf-all \"M*\")
(lf-gone) (vl-catch-all-apply 'vla-load (list lf-lts \"MB\" lf-two))
(lf-try \"Load M* with MB there\" '(vla-load lf-lts \"M*\" lf-two) \"MA\") (lf-all \"MB there\")
(lf-gone) (lf-try \"Load MA,MD\" '(vla-load lf-lts \"MA,MD\" lf-two) \"MA\") (lf-all \"MA,MD\")
(lf-gone) (lf-try \"Load M?\" '(vla-load lf-lts \"M?\" lf-two) \"MA\") (lf-all \"M?\")
(lf-gone) (lf-try \"Load [no name]\" '(vla-load lf-lts \"\" lf-two) \"MA\") (lf-all \"none\")
(lf-gone) (lf-try \"Load M[AD]\" '(vla-load lf-lts \"M[AD]\" lf-two) \"MA\") (lf-all \"M[AD]\")
(lf-try \"Load Continuous\" '(vla-load lf-lts \"Continuous\" lf-two) \"Continuous\")
(lf-try \"Load ByLayer\" '(vla-load lf-lts \"ByLayer\" lf-two) \"ByLayer\")
(lf-try \"Load integer\" '(vla-load lf-lts 5 lf-two) \"MA\")
(defun lf-cmd (lfc-w lfc-l lfc-n / lfc-x lfc-s)
  (setq lfc-s \"\") (setvar \"CMDECHO\" 1) (command \"_.-LINETYPE\")
  (foreach lfc-x lfc-l (if (> (getvar \"CMDACTIVE\") 0) (command lfc-x)) (setq lfc-s (strcat lfc-s \"[\" (vl-string-trim \"\\n \" (getvar \"LASTPROMPT\")) \"]\")))
  (repeat 3 (if (> (getvar \"CMDACTIVE\") 0) (command))) (setvar \"CMDECHO\" 0)
  (lf-out (strcat (itoa (setq lf-n (1+ lf-n))) \" -> \" (getvar \"CELTYPE\") \" : \" (lf-show lfc-n) (if lf-prompts (strcat \" \" lfc-s) \"\"))))
(setq lf-prompts nil lf-vendor (= \"BricsCAD\" (getvar \"PRODUCT\")) lf-fd (getvar \"FILEDIA\")) (setvar \"FILEDIA\" 0)
(setq lf-three (vl-filename-mktemp \"lfthree\" nil \".lin\") lf-four (vl-filename-mktemp \"lffour\" nil \".lin\"))
(lf-write lf-three '(\"*NA,there already\" \"A,1,-1\"))
(lf-gone)
(lf-cmd \"command Load bad MC\" (list \"_L\" \"MC\" lf-two \"\") \"MC\")
(lf-cmd \"command Load M*\" (list \"_L\" \"M*\" lf-two \"\") \"MD\") (lf-all \"command M*\")
(lf-cmd \"command Load M* again\" (list \"_L\" \"MA,MB\" lf-two \"_N\" \"_Y\" \"\") \"MB\")
(lf-cmd \"command Load unknown\" (list \"_L\" \"MQ\" lf-two \"\") \"MQ\")
(lf-cmd \"command Load no type\" (list \"_L\" \"MA\" (substr lf-two 1 (- (strlen lf-two) 4)) \"_Y\" \"\") \"MA\")
(lf-cmd \"command Create\" (list \"_C\" \"NB\" lf-three \"my text\" \"1,-1,0,-1\" \"\") \"NB\")
(lf-cmd \"command Create again\" (list \"_C\" \"NB\" lf-three \"other\" \"2,-2\" \"\") \"NB\")
(lf-cmd \"command Create in a new file\" (list \"_C\" \"NC\" lf-four \"new file\" \"3,-3\" \"\") \"NC\")
(defun lf-cat (lfk-n / lfk-f lfk-x) (if (setq lfk-f (open lfk-n \"r\")) (progn (while (setq lfk-x (read-line lfk-f)) (lf-out (strcat \"  | \" lfk-x))) (close lfk-f)) (lf-out \"  | no file\")))
(lf-cat lf-three) (lf-cat lf-four)
(setvar \"FILEDIA\" lf-fd)
(foreach lf-x (list lf-file lf-two lf-three lf-four) (vl-catch-all-apply 'vl-file-delete (list lf-x)))"))
    (%more-group-values-give :autocad-2022 program "\"1 -> nil : ((2 . \\\"LA\\\") (70 . 0) (3 . \\\"blank after the A\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"2 -> ERROR : none\"
\"3 -> nil : ((2 . \\\"LC\\\") (70 . 0) (3 . \\\"blanks at the end\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"4 -> nil : ((2 . \\\"LD\\\") (70 . 0) (3 . \\\"small letter\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"5 -> nil : ((2 . \\\"LE\\\") (70 . 0) (3 . \\\"blank before the A\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"6 -> ERROR : none\"
\"7 -> nil : ((2 . \\\"LG\\\") (70 . 0) (3 . \\\" blanks around the text\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"8 -> nil : ((2 . \\\"LH\\\") (70 . 0) (3 . \\\"tab\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"9 -> nil : ((2 . \\\"LI\\\") (70 . 0) (3 . \\\"upright\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 10) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.000000) (44 . -0.100000) (45 . -0.050000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"10 -> nil : ((2 . \\\"LJ\\\") (70 . 0) (3 . \\\"upright 45\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 10) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.785398) (44 . -0.100000) (45 . -0.050000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"11 -> ERROR : none\" \"12 -> ERROR : none\" \"13 -> ERROR : none\"
\"14 -> nil : ((2 . \\\"LN\\\") (70 . 0) (3 . \\\"no scale\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 1.000000) (50 . 0.000000) (44 . 0.000000) (45 . 0.000000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"15 -> nil : ((2 . \\\"LO\\\") (70 . 0) (3 . \\\"small letters\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.349066) (44 . 1.000000) (45 . 2.000000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"16 -> ERROR : none\"
\"17 -> nil : ((2 . \\\"LQ\\\") (70 . 0) (3 . \\\"comma in the text\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.000000) (44 . 0.000000) (45 . 0.000000) (9 . \\\"G,O\\\") (49 . -0.250000) (74 . 0) )\"
\"18 -> nil : ((2 . \\\"LR\\\") (70 . 0) (3 . \\\"text last\\\") (72 . 65) (73 . 2) (40 . 0.700000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.000000) (44 . 0.000000) (45 . 0.000000) (9 . \\\"GO\\\") )\"
\"19 -> ERROR : none\" \"20 -> ERROR : none\"
\"21 -> nil : ((2 . \\\"LU\\\") (70 . 0) (3 . \\\"shape by name\\\") (72 . 65) (73 . 4) (40 . 1.450000) (49 . 0.250000) (74 . 0) (49 . -0.100000) (74 . 4) (75 . 132) (340 . <\\\"\\\"|\\\"ltypeshp.shx\\\">) (46 . 0.100000) (50 . 0.000000) (44 . -0.100000) (45 . 0.000000) (49 . -0.100000) (74 . 0) (49 . 1.000000) (74 . 0) )\"
\"22 -> nil : ((2 . \\\"LV\\\") (70 . 0) (3 . \\\"dash and dot\\\") (72 . 65) (73 . 2) (40 . 1.000000) (49 . 1.000000) (74 . 0) (49 . 0.000000) (74 . 0) )\"
\"23 -> nil : ((2 . \\\"LW\\\") (70 . 0) (3 . \\\"dot and gap and dash\\\") (72 . 65) (73 . 3) (40 . 2.000000) (49 . 0.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 1.000000) (74 . 0) )\"
\"24 -> nil : ((2 . \\\"LX\\\") (70 . 0) (3 . \\\"ends with a dash\\\") (72 . 65) (73 . 3) (40 . 3.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 1.000000) (74 . 0) )\"
\"25 -> nil : ((2 . \\\"LY\\\") (70 . 0) (3 . \\\"two gaps\\\") (72 . 65) (73 . 3) (40 . 3.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"26 -> ERROR : none\" \"27 -> ERROR : none\"
\"28 -> nil : ((2 . \\\"L2\\\") (70 . 0) (3 . \\\"\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"29 -> ERROR : none\"
\"30 -> nil : ((2 . \\\"L4\\\") (70 . 0) (3 . \\\"exponent\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"31 -> ERROR : none\" \"32 -> ERROR : none\"
\"33 -> nil : ((2 . \\\"L7 C\\\") (70 . 0) (3 . \\\"name with a blank\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"34 -> nil : ((2 . \\\"l8\\\") (70 . 0) (3 . \\\"small name\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"35 -> nil : ((2 . \\\"L9\\\") (70 . 0) (3 . \\\"before a comment\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"36 -> nil : ((2 . \\\"LQ1\\\") (70 . 0) (3 . \\\"comment inside\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"37 -> nil : ((2 . \\\"LQ2\\\") (70 . 0) (3 . \\\"empty line inside\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"38 -> ERROR : none\"
\"39 -> ERROR : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"40 -> ERROR : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"41 -> nil : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"42 -> ERROR : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"43 -> ERROR : none\"
\"44 -> nil : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"45 -> ERROR : ((2 . \\\"Continuous\\\") (70 . 0) (3 . \\\"Solid line\\\") (72 . 65) (73 . 0) (40 . 0.000000) )\"
\"46 -> ERROR : ((2 . \\\"ByLayer\\\") (70 . 0) (3 . \\\"\\\") (72 . 65) (73 . 0) (40 . 0.000000) )\"
\"47 -> ERROR : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"48 -> ByLayer : none\" \"49 -> ByLayer : none\"
\"50 -> ByLayer : ((2 . \\\"MB\\\") (70 . 0) (3 . \\\"b\\\") (72 . 65) (73 . 2) (40 . 4.000000) (49 . 2.000000) (74 . 0) (49 . -2.000000) (74 . 0) )\"
\"51 -> ByLayer : none\"
\"52 -> ByLayer : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"53 -> ByLayer : none\"")
    (%more-group-values-give :bricscad-v25 program "\"1 -> nil : ((2 . \\\"LA\\\") (70 . 0) (3 . \\\"blank after the A\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"2 -> nil : ((2 . \\\"LB\\\") (70 . 0) (3 . \\\"blank before a comma\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"3 -> nil : ((2 . \\\"LC\\\") (70 . 0) (3 . \\\"blanks at the end\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"4 -> nil : ((2 . \\\"LD\\\") (70 . 0) (3 . \\\"small letter\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"5 -> nil : ((2 . \\\"LE\\\") (70 . 0) (3 . \\\"blank before the A\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"6 -> ERROR : none\"
\"7 -> nil : ((2 . \\\"LG\\\") (70 . 0) (3 . \\\" blanks around the text \\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"8 -> nil : ((2 . \\\"LH\\\") (70 . 0) (3 . \\\"tab\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"9 -> nil : ((2 . \\\"LI\\\") (70 . 0) (3 . \\\"upright\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 10) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.000000) (44 . -0.100000) (45 . -0.050000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"10 -> nil : ((2 . \\\"LJ\\\") (70 . 0) (3 . \\\"upright 45\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 10) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.785398) (44 . -0.100000) (45 . -0.050000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"11 -> nil : ((2 . \\\"LK\\\") (70 . 0) (3 . \\\"degrees\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.523599) (44 . 0.000000) (45 . 0.000000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"12 -> nil : ((2 . \\\"LL\\\") (70 . 0) (3 . \\\"radians\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.017453) (44 . 0.000000) (45 . 0.000000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"13 -> nil : ((2 . \\\"LM\\\") (70 . 0) (3 . \\\"grads\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 3) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 1.745329) (44 . 0.000000) (45 . 0.000000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"14 -> nil : ((2 . \\\"LN\\\") (70 . 0) (3 . \\\"no scale\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 1.000000) (50 . 0.000000) (44 . 0.000000) (45 . 0.000000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"15 -> nil : ((2 . \\\"LO\\\") (70 . 0) (3 . \\\"small letters\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.349066) (44 . 1.000000) (45 . 2.000000) (9 . \\\"GO\\\") (49 . -0.250000) (74 . 0) )\"
\"16 -> ERROR : none\"
\"17 -> nil : ((2 . \\\"LQ\\\") (70 . 0) (3 . \\\"comma in the text\\\") (72 . 65) (73 . 3) (40 . 0.950000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.000000) (44 . 0.000000) (45 . 0.000000) (9 . \\\"G,O\\\") (49 . -0.250000) (74 . 0) )\"
\"18 -> nil : ((2 . \\\"LR\\\") (70 . 0) (3 . \\\"text last\\\") (72 . 65) (73 . 2) (40 . 0.700000) (49 . 0.500000) (74 . 0) (49 . -0.200000) (74 . 2) (75 . 0) (340 . <\\\"Standard\\\"|\\\"txt\\\">) (46 . 0.100000) (50 . 0.000000) (44 . 0.000000) (45 . 0.000000) (9 . \\\"GO\\\") )\"
\"19 -> ERROR : none\" \"20 -> ERROR : none\"
\"21 -> nil : ((2 . \\\"LU\\\") (70 . 0) (3 . \\\"shape by name\\\") (72 . 65) (73 . 4) (40 . 1.450000) (49 . 0.250000) (74 . 0) (49 . -0.100000) (74 . 4) (75 . 132) (340 . <\\\"\\\"|\\\"ltypeshp.shx\\\">) (46 . 0.100000) (50 . 0.000000) (44 . -0.100000) (45 . 0.000000) (49 . -0.100000) (74 . 0) (49 . 1.000000) (74 . 0) )\"
\"22 -> nil : ((2 . \\\"LV\\\") (70 . 0) (3 . \\\"dash and dot\\\") (72 . 65) (73 . 2) (40 . 1.000000) (49 . 1.000000) (74 . 0) (49 . 0.000000) (74 . 0) )\"
\"23 -> nil : ((2 . \\\"LW\\\") (70 . 0) (3 . \\\"dot and gap and dash\\\") (72 . 65) (73 . 3) (40 . 2.000000) (49 . 0.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 1.000000) (74 . 0) )\"
\"24 -> nil : ((2 . \\\"LX\\\") (70 . 0) (3 . \\\"ends with a dash\\\") (72 . 65) (73 . 3) (40 . 3.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 1.000000) (74 . 0) )\"
\"25 -> nil : ((2 . \\\"LY\\\") (70 . 0) (3 . \\\"two gaps\\\") (72 . 65) (73 . 3) (40 . 3.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"26 -> ERROR : none\"
\"27 -> nil : ((2 . \\\"L1\\\") (70 . 0) (3 . \\\"comma at the end\\\") (72 . 65) (73 . 3) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) (49 . 0.000000) (74 . 0) )\"
\"28 -> nil : ((2 . \\\"L2\\\") (70 . 0) (3 . \\\"\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"29 -> nil : ((2 . \\\"L3\\\") (70 . 0) (3 . \\\"fraction\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"30 -> nil : ((2 . \\\"L4\\\") (70 . 0) (3 . \\\"exponent\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"31 -> nil : ((2 . \\\"L5\\\") (70 . 0) (3 . \\\"unit\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"32 -> ERROR : none\"
\"33 -> nil : ((2 . \\\"L7 C\\\") (70 . 0) (3 . \\\"name with a blank\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"34 -> nil : ((2 . \\\"l8\\\") (70 . 0) (3 . \\\"small name\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"35 -> nil : ((2 . \\\"L9\\\") (70 . 0) (3 . \\\"before a comment\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"36 -> ERROR : none\"
\"37 -> nil : ((2 . \\\"LQ2\\\") (70 . 0) (3 . \\\"empty line inside\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"38 -> ERROR : none\"
\"39 -> ERROR : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"40 -> ERROR : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"41 -> nil : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"42 -> ERROR : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"43 -> ERROR : none\"
\"44 -> nil : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"45 -> ERROR : ((2 . \\\"Continuous\\\") (70 . 0) (3 . \\\"Solid line\\\") (72 . 65) (73 . 0) (40 . 0.000000) )\"
\"46 -> ERROR : ((2 . \\\"ByLayer\\\") (70 . 0) (3 . \\\"\\\") (72 . 65) (73 . 0) (40 . 0.000000) )\"
\"47 -> ERROR : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"48 -> ByLayer : none\"
\"49 -> ByLayer : ((2 . \\\"MD\\\") (70 . 0) (3 . \\\"d\\\") (72 . 65) (73 . 2) (40 . 8.000000) (49 . 4.000000) (74 . 0) (49 . -4.000000) (74 . 0) )\"
\"50 -> ByLayer : ((2 . \\\"MB\\\") (70 . 0) (3 . \\\"b\\\") (72 . 65) (73 . 2) (40 . 4.000000) (49 . 2.000000) (74 . 0) (49 . -2.000000) (74 . 0) )\"
\"51 -> ByLayer : none\"
\"52 -> ByLayer : ((2 . \\\"MA\\\") (70 . 0) (3 . \\\"a\\\") (72 . 65) (73 . 2) (40 . 2.000000) (49 . 1.000000) (74 . 0) (49 . -1.000000) (74 . 0) )\"
\"53 -> ByLayer : none\" \"54 -> ByLayer : none\" \"55 -> ByLayer : none\"")))

(defun %usual-linetypes-have (file expected)
  "EXPECTED: NAME (DASH ...) ..., as measured; each is loaded from FILE, which is not there, with the dialect of its product."
  (let ((print (%dialect-print (if (member file '("acad.lin" "acadiso.lin") :test #'string=) :autocad-2022 :bricscad-v25)
                 (format nil "(vl-load-com) (setq lts (vla-get-linetypes (vla-get-activedocument (vlax-get-acad-object)))) (setvar \"DIMZIN\" 8) (apply 'strcat (mapcar '(lambda (n) (if (not (tblsearch \"LTYPE\" n)) (vla-load lts n ~S)) (strcat n (apply 'strcat (mapcar '(lambda (g) (if (= 49 (car g)) (strcat \" \" (rtos (cdr g) 2 6)) \"\")) (tblsearch \"LTYPE\" n))) \"/\")) '(~{~S~^ ~})))"
                         file (loop for (name) in expected collect name)))))
    (loop for (name dashes) in expected
          for text = (format nil "~A~{ ~A~}/" name dashes)
          do (is (eql t (and (search text print) t)) "~A, ~A: expected ~A" file name text))))

(test the-usual-linetypes-have-their-dashes
  (%usual-linetypes-have "acad.lin"
    '(("BORDURE" ("0.5" "-0.25" "0.5" "-0.25" "0" "-0.25")) ("BORDURE2" ("0.25" "-0.125" "0.25" "-0.125" "0" "-0.125"))
      ("BORDUREX2" ("1" "-0.5" "1" "-0.5" "0" "-0.5")) ("AXES" ("1.25" "-0.25" "0.25" "-0.25"))
      ("CENTER2" ("0.75" "-0.125" "0.125" "-0.125")) ("AXESX2" ("2.5" "-0.5" "0.5" "-0.5")) ("TIRETPT" ("0.5" "-0.25" "0" "-0.25"))
      ("TIRETPT2" ("0.25" "-0.125" "0" "-0.125")) ("TIRETPTX2" ("1" "-0.5" "0" "-0.5")) ("INTERROMPU" ("0.5" "-0.25"))
      ("INTERROMPU2" ("0.25" "-0.125")) ("INTERROMPUX2" ("1" "-0.5")) ("DIVISE" ("0.5" "-0.25" "0" "-0.25" "0" "-0.25"))
      ("DIVISE2" ("0.25" "-0.125" "0" "-0.125" "0" "-0.125")) ("DIVISEX2" ("1" "-0.5" "0" "-0.5" "0" "-0.5"))
      ("POINTILLE" ("0" "-0.25")) ("POINTILLE2" ("0" "-0.125")) ("POINTILLEX2" ("0" "-0.5")) ("CACHE" ("0.25" "-0.125"))
      ("CACHE2" ("0.125" "-0.0625")) ("CACHEX2" ("0.5" "-0.25")) ("FANTOME" ("1.25" "-0.25" "0.25" "-0.25" "0.25" "-0.25"))
      ("FANTOME2" ("0.625" "-0.125" "0.125" "-0.125" "0.125" "-0.125")) ("FANTOMEX2" ("2.5" "-0.5" "0.5" "-0.5" "0.5" "-0.5"))
      ("ACAD_ISO02W100" ("12" "-3")) ("ACAD_ISO03W100" ("12" "-18")) ("ACAD_ISO04W100" ("24" "-3" "0" "-3"))
      ("ACAD_ISO05W100" ("24" "-3" "0" "-3" "0" "-3")) ("ACAD_ISO06W100" ("24" "-3" "0" "-3" "0" "-3" "0" "-3"))
      ("ACAD_ISO07W100" ("0" "-3")) ("ACAD_ISO08W100" ("24" "-3" "6" "-3")) ("ACAD_ISO09W100" ("24" "-3" "6" "-3" "6" "-3"))
      ("ACAD_ISO10W100" ("12" "-3" "0" "-3")) ("ACAD_ISO11W100" ("12" "-3" "12" "-3" "0" "-3"))
      ("ACAD_ISO12W100" ("12" "-3" "0" "-3" "0" "-3")) ("ACAD_ISO13W100" ("12" "-3" "12" "-3" "0" "-3" "0" "-3"))
      ("ACAD_ISO14W100" ("12" "-3" "0" "-3" "0" "-3" "0" "-3")) ("ACAD_ISO15W100" ("12" "-3" "12" "-3" "0" "-3" "0" "-3" "0" "-3"))))
  (%usual-linetypes-have "acadiso.lin"
    '(("BORDURE" ("12.7" "-6.35" "12.7" "-6.35" "0" "-6.35")) ("BORDURE2" ("6.35" "-3.175" "6.35" "-3.175" "0" "-3.175"))
      ("BORDUREX2" ("25.4" "-12.7" "25.4" "-12.7" "0" "-12.7")) ("AXES" ("31.75" "-6.35" "6.35" "-6.35"))
      ("CENTER2" ("19.05" "-3.175" "3.175" "-3.175")) ("AXESX2" ("63.5" "-12.7" "12.7" "-12.7"))
      ("TIRETPT" ("12.7" "-6.35" "0" "-6.35")) ("TIRETPT2" ("6.35" "-3.175" "0" "-3.175"))
      ("TIRETPTX2" ("25.4" "-12.7" "0" "-12.7")) ("INTERROMPU" ("12.7" "-6.35")) ("INTERROMPU2" ("6.35" "-3.175"))
      ("INTERROMPUX2" ("25.4" "-12.7")) ("DIVISE" ("12.7" "-6.35" "0" "-6.35" "0" "-6.35"))
      ("DIVISE2" ("6.35" "-3.175" "0" "-3.175" "0" "-3.175")) ("DIVISEX2" ("25.4" "-12.7" "0" "-12.7" "0" "-12.7"))
      ("POINTILLE" ("0" "-6.35")) ("POINTILLE2" ("0" "-3.175")) ("POINTILLEX2" ("0" "-12.7")) ("CACHE" ("6.35" "-3.175"))
      ("CACHE2" ("3.175" "-1.5875")) ("CACHEX2" ("12.7" "-6.35")) ("FANTOME" ("31.75" "-6.35" "6.35" "-6.35" "6.35" "-6.35"))
      ("FANTOME2" ("15.875" "-3.175" "3.175" "-3.175" "3.175" "-3.175"))
      ("FANTOMEX2" ("63.5" "-12.7" "12.7" "-12.7" "12.7" "-12.7")) ("ACAD_ISO02W100" ("12" "-3")) ("ACAD_ISO03W100" ("12" "-18"))
      ("ACAD_ISO04W100" ("24" "-3" "0" "-3")) ("ACAD_ISO05W100" ("24" "-3" "0" "-3" "0" "-3"))
      ("ACAD_ISO06W100" ("24" "-3" "0" "-3" "0" "-3" "0" "-3")) ("ACAD_ISO07W100" ("0" "-3"))
      ("ACAD_ISO08W100" ("24" "-3" "6" "-3")) ("ACAD_ISO09W100" ("24" "-3" "6" "-3" "6" "-3"))
      ("ACAD_ISO10W100" ("12" "-3" "0" "-3")) ("ACAD_ISO11W100" ("12" "-3" "12" "-3" "0" "-3"))
      ("ACAD_ISO12W100" ("12" "-3" "0" "-3" "0" "-3")) ("ACAD_ISO13W100" ("12" "-3" "12" "-3" "0" "-3" "0" "-3"))
      ("ACAD_ISO14W100" ("12" "-3" "0" "-3" "0" "-3" "0" "-3")) ("ACAD_ISO15W100" ("12" "-3" "12" "-3" "0" "-3" "0" "-3" "0" "-3"))))
  (%usual-linetypes-have "default.lin"
    '(("BORDER" ("0.5" "-0.25" "0.5" "-0.25" "0" "-0.25")) ("BORDER2" ("0.25" "-0.125" "0.25" "-0.125" "0" "-0.125"))
      ("BORDERX2" ("1" "-0.5" "1" "-0.5" "0" "-0.5")) ("CENTER" ("1.25" "-0.25" "0.25" "-0.25"))
      ("CENTER2" ("0.75" "-0.125" "0.125" "-0.125")) ("CENTERX2" ("2.5" "-0.5" "0.5" "-0.5"))
      ("DASHDOT" ("0.5" "-0.25" "0" "-0.25")) ("DASHDOT2" ("0.25" "-0.125" "0" "-0.125")) ("DASHDOTX2" ("1" "-0.5" "0" "-0.5"))
      ("DASHED" ("0.5" "-0.25")) ("DASHED2" ("0.25" "-0.125")) ("DASHEDX2" ("1" "-0.5"))
      ("DIVIDE" ("0.5" "-0.25" "0" "-0.25" "0" "-0.25")) ("DIVIDE2" ("0.25" "-0.125" "0" "-0.125" "0" "-0.125"))
      ("DIVIDEX2" ("1" "-0.5" "0" "-0.5" "0" "-0.5")) ("DOT" ("0" "-0.25")) ("DOT2" ("0" "-0.125")) ("DOTX2" ("0" "-0.5"))
      ("HIDDEN" ("0.25" "-0.125")) ("HIDDEN2" ("0.125" "-0.0625")) ("HIDDENX2" ("0.5" "-0.25"))
      ("PHANTOM" ("1.25" "-0.25" "0.25" "-0.25" "0.25" "-0.25")) ("PHANTOM2" ("0.625" "-0.125" "0.125" "-0.125" "0.125" "-0.125"))
      ("PHANTOMX2" ("2.5" "-0.5" "0.5" "-0.5" "0.5" "-0.5"))))
  (%usual-linetypes-have "iso.lin"
    '(("BORDER" ("12.7" "-6.35" "12.7" "-6.35" "0" "-6.35")) ("BORDER2" ("6.35" "-3.175" "6.35" "-3.175" "0" "-3.175"))
      ("BORDERX2" ("25.4" "-12.7" "25.4" "-12.7" "0" "-12.7")) ("CENTER" ("31.75" "-6.35" "6.35" "-6.35"))
      ("CENTER2" ("19.05" "-3.175" "3.175" "-3.175")) ("CENTERX2" ("63.5" "-12.7" "12.7" "-12.7"))
      ("DASHDOT" ("12.7" "-6.35" "0" "-6.35")) ("DASHDOT2" ("6.35" "-3.175" "0" "-3.175"))
      ("DASHDOTX2" ("25.4" "-12.7" "0" "-12.7")) ("DASHED" ("12.7" "-6.35")) ("DASHED2" ("6.35" "-3.175"))
      ("DASHEDX2" ("25.4" "-12.7")) ("DOT" ("0" "-6.35")) ("DOT2" ("0" "-3.175")) ("DOTX2" ("0" "-12.7"))
      ("HIDDEN" ("6.35" "-3.175")) ("HIDDEN2" ("3.175" "-1.5875")) ("HIDDENX2" ("12.7" "-6.35"))
      ("PHANTOM" ("31.75" "-6.35" "6.35" "-6.35" "6.35" "-6.35")) ("PHANTOM2" ("15.875" "-3.175" "3.175" "-3.175" "3.175" "-3.175"))
      ("PHANTOMX2" ("63.5" "-12.7" "12.7" "-12.7" "12.7" "-12.7")) ("ISO02W100" ("12" "-3")) ("ISO03W100" ("12" "-18"))
      ("ISO04W100" ("24" "-3" "0.5" "-3")) ("ISO05W100" ("24" "-3" "0.5" "-3" "0.5" "-3"))
      ("ISO06W100" ("24" "-3" "0.5" "-3" "0.5" "-3" "0.5" "-3")) ("ISO07W100" ("0.5" "-3")) ("ISO08W100" ("24" "-3" "6" "-3"))
      ("ISO09W100" ("24" "-3" "6" "-3" "6" "-3")) ("ISO10W100" ("12" "-3" "0.5" "-3"))
      ("ISO11W100" ("12" "-3" "12" "-3" "0.5" "-3")) ("ISO12W100" ("12" "-3" "0.5" "-3" "0.5" "-3"))
      ("ISO13W100" ("12" "-3" "12" "-3" "0.5" "-3" "0.5" "-3")) ("ISO14W100" ("12" "-3" "0.5" "-3" "0.5" "-3" "0.5" "-3"))
      ("ISO15W100" ("12" "-3" "12" "-3" "0.5" "-3" "0.5" "-3" "0.5" "-3")))))

(test linetypes-are-loaded-by-commands
  ;; the units of the drawing tell which of the usual files
  (loop for (units expected) in '((0 "(1.25 -0.25 0.25 -0.25)") (1 "(31.75 -6.35 6.35 -6.35)"))
        for program = (format nil "(setvar \"MEASUREMENT\" ~D) (defun ds (n) (mapcar 'cdr (vl-remove-if-not '(lambda (g) (= 49 (car g))) (tblsearch \"LTYPE\" n))))" units)
        do (is (equal expected (%dialect-print :autocad-2022 (format nil "~A (command \"_.-LINETYPE\" \"_L\" \"CENTER\" \"\" \"\") (ds \"CENTER\")" program))))
           (is (equal expected (%dialect-print :autocad-2022 (format nil "~A (command \"_.-LAYER\" \"_L\" \"AXES\" \"0\" \"\") (ds \"AXES\")" program))))
           ;; BricsCAD's Set loads it
           (is (equal expected (%dialect-print :bricscad-v25 (format nil "~A (command \"_.-LINETYPE\" \"_S\" \"CENTER\" \"\") (ds \"CENTER\")" program)))))
  ;; not AutoCAD's
  (is (string-equal "ByLayer" (string-trim "\"" (%dialect-print :autocad-2022 "(command \"_.-LINETYPE\" \"_S\" \"CENTER\" \"ByLayer\" \"\") (getvar \"CELTYPE\")"))))
  ;; a name that is not known, in a usual file that is not there
  (is (equal "(0 \"\")" (%dialect-print :lax "(vl-load-com) (vla-load (vla-get-linetypes (vla-get-activedocument (vlax-get-acad-object))) \"OURS\" \"acad.lin\") (setq r (tblsearch \"LTYPE\" \"OURS\")) (list (cdr (assoc 73 r)) (cdr (assoc 3 r)))"))))

(test the-turn-of-a-text-in-a-linetype-is-in-degrees-in-dxf-files
  (uiop:with-temporary-file (:pathname lin :type "lin")
    (uiop:with-temporary-file (:pathname dxf :type "dxf")
      (with-open-file (out lin :direction :output :if-exists :supersede)
        (format out "*TA,turned~%A,.5,-.2,[\"GO\",Standard,S=.1,R=20],-.2,[\"GO\",Standard,S=.1,R=180],-.25~%"))
      (%dialect-print :bricscad-v25
        (format nil "(vl-load-com) (vla-load (vla-get-linetypes (vla-get-activedocument (vlax-get-acad-object))) \"TA\" ~S) (command \"_.DXFOUT\" ~S \"\")"
                (%lisp-path lin) (%lisp-path dxf)))
      (let ((record (gethash "TA" (gethash :ltype (clautolisp.drawing:drawing-tables (clautolisp.drawing:read-drawing dxf))))))
        (is (equal '(0.349066d0 3.141593d0)
                   (loop for (code . value) in (clautolisp.drawing:symbol-table-record-data record)
                         when (eql 50 code) collect (/ (fround (* value 1d6)) 1d6)))))
      (let ((text (uiop:read-file-string dxf)))
        (is (eql t (and (search "20.0" text) t)))
        (is (eql t (and (search "180.0" text) t)))))))
