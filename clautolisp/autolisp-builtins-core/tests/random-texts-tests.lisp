(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; Errors within DIESEL, blanks in angles and names of tokens, and DIESEL strings taken at random, with the answers of AutoCAD 2022
;;;; and BricsCAD V25, 2026-12-29: probe-diesel-errors.lsp and probe-random-texts.lsp

(defun %random-texts-give (dialect setup calls answers)
  "CALLS one after the other, after SETUP; ANSWERS are their texts, nil where clautolisp does not follow the product."
  (let ((got (%dialect-print
              dialect
              (format nil "(progn (vl-load-com) ~A (setq rf-wrong nil rf-answers '(~A))
(foreach rf-x '(~A) (setq rf-1r (vl-catch-all-apply 'eval (list rf-x)) rf-1r (if (vl-catch-all-error-p rf-1r) \"ERROR\" (strcase (rf-p rf-1r))))
 (if (and (car rf-answers) (/= rf-1r (car rf-answers))) (setq rf-wrong (cons (list rf-x rf-1r (car rf-answers)) rf-wrong))) (setq rf-answers (cdr rf-answers)))
 rf-wrong)" setup answers calls))))
    (is (string-equal "nil" got) "~A: ~A" dialect got)))

(test diesel-errors
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 8)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)

")
        (calls "(angtof \"45 d30'\" 0) (angtof \"45 d30'\" 1) (angtof \"45 d30'\" 2) (angtof \"45 d30'\" 3) (angtof \"45 d30'\" 4)
(angtof \"45d 30'15\\\"\" 0) (angtof \"45d 30'15\\\"\" 1) (angtof \"45d 30'15\\\"\" 2) (angtof \"45d 30'15\\\"\" 3) (angtof \"45d 30'15\\\"\" 4)
(angtof \"45d30' 15\\\"\" 0) (angtof \"45d30' 15\\\"\" 1) (angtof \"45d30' 15\\\"\" 2) (angtof \"45d30' 15\\\"\" 3) (angtof \"45d30' 15\\\"\" 4)
(angtof \"45d 30' 15\\\"\" 0) (angtof \"45d 30' 15\\\"\" 1) (angtof \"45d 30' 15\\\"\" 2) (angtof \"45d 30' 15\\\"\" 3)
(angtof \"45d 30' 15\\\"\" 4) (angtof \"45d30 '\" 0) (angtof \"45d30 '\" 1) (angtof \"45d30 '\" 2) (angtof \"45d30 '\" 3)
(angtof \"45d30 '\" 4) (angtof \" 45d30'\" 0) (angtof \" 45d30'\" 1) (angtof \" 45d30'\" 2) (angtof \" 45d30'\" 3) (angtof \" 45d30'\" 4)
(angtof \"45d30' \" 0) (angtof \"45d30' \" 1) (angtof \"45d30' \" 2) (angtof \"45d30' \" 3) (angtof \"45d30' \" 4)
(angtof \"45d 30 ' 15 \\\"\" 0) (angtof \"45d 30 ' 15 \\\"\" 1) (angtof \"45d 30 ' 15 \\\"\" 2) (angtof \"45d 30 ' 15 \\\"\" 3)
(angtof \"45d 30 ' 15 \\\"\" 4) (angtof \"N 45d 30' E\" 0) (angtof \"N 45d 30' E\" 1) (angtof \"N 45d 30' E\" 2) (angtof \"N 45d 30' E\" 3)
(angtof \"N 45d 30' E\" 4) (angtof \"N 45d30' 15\\\" E\" 0) (angtof \"N 45d30' 15\\\" E\" 1) (angtof \"N 45d30' 15\\\" E\" 2)
(angtof \"N 45d30' 15\\\" E\" 3) (angtof \"N 45d30' 15\\\" E\" 4) (angtof \"N 45d 30' 15\\\" E\" 0) (angtof \"N 45d 30' 15\\\" E\" 1)
(angtof \"N 45d 30' 15\\\" E\" 2) (angtof \"N 45d 30' 15\\\" E\" 3) (angtof \"N 45d 30' 15\\\" E\" 4) (angtof \"N 45 d E\" 0)
(angtof \"N 45 d E\" 1) (angtof \"N 45 d E\" 2) (angtof \"N 45 d E\" 3) (angtof \"N 45 d E\" 4) (angtof \"N  45d  E\" 0)
(angtof \"N  45d  E\" 1) (angtof \"N  45d  E\" 2) (angtof \"N  45d  E\" 3) (angtof \"N  45d  E\" 4) (angtof \"N45dE\" 0)
(angtof \"N45dE\" 1) (angtof \"N45dE\" 2) (angtof \"N45dE\" 3) (angtof \"N45dE\" 4) (angtof \"45 d\" 0) (angtof \"45 d\" 1)
(angtof \"45 d\" 2) (angtof \"45 d\" 3) (angtof \"45 d\" 4) (angtof \"45d  30'\" 0) (angtof \"45d  30'\" 1) (angtof \"45d  30'\" 2)
(angtof \"45d  30'\" 3) (angtof \"45d  30'\" 4) (angtof \"45d\\t30'\" 0) (angtof \"45d\\t30'\" 1) (angtof \"45d\\t30'\" 2)
(angtof \"45d\\t30'\" 3) (angtof \"45d\\t30'\" 4) (angtof \"45\\td\" 0) (angtof \"45\\td\" 1) (angtof \"45\\td\" 2) (angtof \"45\\td\" 3)
(angtof \"45\\td\" 4) (angtof \"45 g\" 0) (angtof \"45 g\" 1) (angtof \"45 g\" 2) (angtof \"45 g\" 3) (angtof \"45 g\" 4) (angtof \"45g \" 0)
(angtof \"45g \" 1) (angtof \"45g \" 2) (angtof \"45g \" 3) (angtof \"45g \" 4) (angtof \"1.5 r\" 0) (angtof \"1.5 r\" 1) (angtof \"1.5 r\" 2)
(angtof \"1.5 r\" 3) (angtof \"1.5 r\" 4) (angtof \"1.5r \" 0) (angtof \"1.5r \" 1) (angtof \"1.5r \" 2) (angtof \"1.5r \" 3)
(angtof \"1.5r \" 4) (angtof \"45d -30'\" 0) (angtof \"45d -30'\" 1) (angtof \"45d -30'\" 2) (angtof \"45d -30'\" 3) (angtof \"45d -30'\" 4)
(angtof \"45d-30'\" 0) (angtof \"45d-30'\" 1) (angtof \"45d-30'\" 2) (angtof \"45d-30'\" 3) (angtof \"45d-30'\" 4) (angtof \"- 45d\" 0)
(angtof \"- 45d\" 1) (angtof \"- 45d\" 2) (angtof \"- 45d\" 3) (angtof \"- 45d\" 4) (angtof \"-45d 30'\" 0) (angtof \"-45d 30'\" 1)
(angtof \"-45d 30'\" 2) (angtof \"-45d 30'\" 3) (angtof \"-45d 30'\" 4) (angtof \"+45d 30'\" 0) (angtof \"+45d 30'\" 1)
(angtof \"+45d 30'\" 2) (angtof \"+45d 30'\" 3) (angtof \"+45d 30'\" 4) (angtof \"45 30\" 0) (angtof \"45 30\" 1) (angtof \"45 30\" 2)
(angtof \"45 30\" 3) (angtof \"45 30\" 4) (angtof \"45d 30\" 0) (angtof \"45d 30\" 1) (angtof \"45d 30\" 2) (angtof \"45d 30\" 3)
(angtof \"45d 30\" 4) (angtof \"45d 30' 15\" 0) (angtof \"45d 30' 15\" 1) (angtof \"45d 30' 15\" 2) (angtof \"45d 30' 15\" 3)
(angtof \"45d 30' 15\" 4) (angtof \"45d30\" 0) (angtof \"45d30\" 1) (angtof \"45d30\" 2) (angtof \"45d30\" 3) (angtof \"45d30\" 4)
(angtof \"45d30'15\" 0) (angtof \"45d30'15\" 1) (angtof \"45d30'15\" 2) (angtof \"45d30'15\" 3) (angtof \"45d30'15\" 4)
(angtof \"45d30.5'\" 0) (angtof \"45d30.5'\" 1) (angtof \"45d30.5'\" 2) (angtof \"45d30.5'\" 3) (angtof \"45d30.5'\" 4)
(angtof \"45d 30.5'\" 0) (angtof \"45d 30.5'\" 1) (angtof \"45d 30.5'\" 2) (angtof \"45d 30.5'\" 3) (angtof \"45d 30.5'\" 4)
(angtof \"45d 30'15.5\\\"\" 0) (angtof \"45d 30'15.5\\\"\" 1) (angtof \"45d 30'15.5\\\"\" 2) (angtof \"45d 30'15.5\\\"\" 3)
(angtof \"45d 30'15.5\\\"\" 4) (angtof \"45' 30\\\"\" 0) (angtof \"45' 30\\\"\" 1) (angtof \"45' 30\\\"\" 2) (angtof \"45' 30\\\"\" 3)
(angtof \"45' 30\\\"\" 4) (angtof \"45'30\\\"\" 0) (angtof \"45'30\\\"\" 1) (angtof \"45'30\\\"\" 2) (angtof \"45'30\\\"\" 3) (angtof \"45'30\\\"\" 4)
(angtof \"45 '\" 0) (angtof \"45 '\" 1) (angtof \"45 '\" 2) (angtof \"45 '\" 3) (angtof \"45 '\" 4) (angtof \"30\\\" \" 0) (angtof \"30\\\" \" 1)
(angtof \"30\\\" \" 2) (angtof \"30\\\" \" 3) (angtof \"30\\\" \" 4) (angtof \"S 45d 10' O\" 0) (angtof \"S 45d 10' O\" 1)
(angtof \"S 45d 10' O\" 2) (angtof \"S 45d 10' O\" 3) (angtof \"S 45d 10' O\" 4) (angtof \"s 45d e\" 0) (angtof \"s 45d e\" 1)
(angtof \"s 45d e\" 2) (angtof \"s 45d e\" 3) (angtof \"s 45d e\" 4) (angtof \"N 90d 0' E\" 0) (angtof \"N 90d 0' E\" 1)
(angtof \"N 90d 0' E\" 2) (angtof \"N 90d 0' E\" 3) (angtof \"N 90d 0' E\" 4) (menucmd \"M=$(if,1,ok,$(+,a))\")
(menucmd \"M=$(if,0,$(+,a),ok)\") (menucmd \"M=$(if,1,ok,$(nosuch))\") (menucmd \"M=$(if,0,$(nosuch),ok)\")
(menucmd \"M=$(if,1,$(+,a),ok)\") (menucmd \"M=$(if,$(+,a),1,2)\") (menucmd \"M=$(eq,$(nosuch),a)\")
(menucmd \"M=$(strlen,$(nosuch,1))\") (menucmd \"M=$(strlen,$(getvar,foo))\") (menucmd \"M=$(strlen,x$(+,a)y)\")
(menucmd \"M=$(eval,\\\"$(+,a)\\\")\") (menucmd \"M=$(eval,\\\"$(+,1,2)\\\")\") (menucmd \"M=$(strlen,$(eval,\\\"$(+,a)\\\"))\")
(menucmd \"M=x$(+,a)y\") (menucmd \"M=$(+,a)$(+,1,2)\") (menucmd \"M=$(substr,abc,0)\") (menucmd \"M=$(substr,abc,-1)\")
(menucmd \"M=$(substr,abc,-246)\") (menucmd \"M=$(substr,abc,0,2)\") (menucmd \"M=$(substr,abc,-1,2)\")
(menucmd \"M=$(substr,abc,1,0)\") (menucmd \"M=$(substr,abc,1,-1)\") (menucmd \"M=$(substr,abc,1.9)\") (menucmd \"M=$(substr,abc,0.9)\")
(menucmd \"M=$(substr,abc,4)\") (menucmd \"M=$(substr,abc,9)\") (menucmd \"M=$(substr,,1)\") (menucmd \"M=$(substr,abc,2,99)\")
(menucmd \"M=$(index,9,a)\") (menucmd \"M=$(index,-1,\\\"a,b\\\")\") (menucmd \"M=$(index,1,\\\"a,b\\\")\") (menucmd \"M=$(index,0,)\")
(menucmd \"M=$(index,1.9,\\\"a,b,c\\\")\") (menucmd \"M=$(nth,-1,a,b)\") (menucmd \"M=$(nth,1.9,a,b,c)\") (menucmd \"M=$(nth,3,a,b,c)\")
(menucmd \"M=$(nth,x,a,b,c)\") (menucmd \"M=$(nth,$(+,a),a,b,c)\") (menucmd \"M=$(nth,\\\"$(\\\",a,b,c)\")
(menucmd \"M=$(index,x,\\\"a,b\\\")\") (menucmd \"M=$(getvar,)\") (menucmd \"M=$(getvar)\") (menucmd \"M=$(getvar,osmode,1)\")
(menucmd \"M=$(getvar, osmode)\") (menucmd \"M=$(getvar,osmode )\") (menucmd \"M=$(getvar,OSMODE)\") (menucmd \"M=$(getvar,ltscale)\")
(menucmd \"M=$(getvar,lastpoint)\") (menucmd \"M=$(getvar,clayer)\") (menucmd \"M=$(getvar,insbase)\") (menucmd \"M=$(getvar,dimpost)\")
(menucmd \"M=$(getvar,errno)\") (menucmd \"M=$(getenv,nosuchthing)\") (menucmd \"M=$(getenv)\") (menucmd \"M=$(getenv,)\")
(menucmd \"M=$(strlen,$(getenv,nosuchthing))\") (menucmd \"M=$(edtime,0)\") (menucmd \"M=$(edtime,abc,YY)\")
(menucmd \"M=$(edtime,2461404.5,YYYY-MO-DD HH:MM:SS)\") (menucmd \"M=$(edtime,2461404.75,\\\"D/M/YY H:MM am/pm\\\")\")
(menucmd \"M=$(edtime,-5,YYYY)\") (menucmd \"M=$(edtime,1,YYYY)\") (menucmd \"M=$(edtime,2461404.5,)\") (menucmd \"M=$(eq,a,A)\")
(menucmd \"M=$(eq,1,1.0)\") (menucmd \"M=$(=,1,1.0)\") (menucmd \"M=$(eq,,)\") (menucmd \"M=$(eq,a)\") (menucmd \"M=$(upper)\")
(menucmd \"M=$(upper,a,b)\") (menucmd \"M=$(upper,ete)\") (menucmd \"M=$(fix,-1.9)\") (menucmd \"M=$(fix,1e20)\") (menucmd \"M=$(fix,)\")
(menucmd \"M=$(fix, 3 )\") (menucmd \"M=$(+)\") (menucmd \"M=$(+,)\") (menucmd \"M=$(+,1)\") (menucmd \"M=$(-,1)\") (menucmd \"M=$(-)\")
(menucmd \"M=$(*,3)\") (menucmd \"M=$(/,3)\") (menucmd \"M=$(/,1,3,2)\") (menucmd \"M=$(+,1,2,3,4,5,6,7,8,9)\")
(menucmd \"M=$(+,1,2,3,4,5,6,7,8,9,10)\") (menucmd \"M=$(and,7)\") (menucmd \"M=$(or,7)\") (menucmd \"M=$(and,1.9,3)\")
(menucmd \"M=$(or,-1,1)\") (menucmd \"M=$(xor,5,1,2)\") (menucmd \"M=$(and,a,1)\") (menucmd \"M=$(if)\") (menucmd \"M=$(if,1)\")
(menucmd \"M=$(if,,a,b)\") (menucmd \"M=$(if,2,a)\") (menucmd \"M=$(if,0,a)\") (menucmd \"M=$(if,0.4,a,b)\")
(menucmd \"M=$(if,-0.4,a,b)\") (menucmd \"M=$(if,a,a,b)\") (menucmd \"M=$(rtos)\") (menucmd \"M=$(rtos,)\")
(menucmd \"M=$(rtos,1.5,2,3,4)\") (menucmd \"M=$(rtos,1.5,9,3)\") (menucmd \"M=$(rtos,1.5,0,3)\") (menucmd \"M=$(rtos,1.5,2,-1)\")
(menucmd \"M=$(rtos,1.5,2,20)\") (menucmd \"M=$(rtos,15.5,4,3)\") (menucmd \"M=$(angtos,1,9,2)\") (menucmd \"M=$(angtos,1,0,2,3)\")
(menucmd \"M=$(angtos,1,0,-1)\") (menucmd \"M=$(angtos,1,2)\") (menucmd \"M=$(strlen)\") (menucmd \"M=$(strlen,)\")
(menucmd \"M=$(strlen,a,b)\") (menucmd \"M=$(strlen, a )\") (menucmd \"M=$(eval)\") (menucmd \"M=$(eval,)\") (menucmd \"M=$(eval,a,b)\")
(menucmd \"M=$(EVAL,a)\") (menucmd \"M=$( +,1,2)\") (menucmd \"M=$(+ ,1,2)\") (menucmd \"M=$()\") (menucmd \"M=$\") (menucmd \"M=$$\")
(menucmd \"M=$(\") (menucmd \"M=$(+,1,2\") (menucmd \"M=$(+,1,2))\") (menucmd \"M=a,b\") (menucmd \"M=\\\"a\\\"\") (menucmd \"M=\\\"\\\"\\\"\\\"\")
(menucmd \"M=$(+,\\\"1\\\",2)\") (menucmd \"M=$(+,1 ,2)\") (menucmd \"M=$(+,.5,1)\") (menucmd \"M=$(+,5.,1)\") (menucmd \"M=$(+,1e2,1)\")
(menucmd \"M=$(+,+5,1)\") (menucmd \"M=$(+,1d,1)\") (menucmd \"M=$(/,1,3)\") (menucmd \"M=$(/,2,3)\") (menucmd \"M=$(/,1e10,3)\")
(menucmd \"M=$(/,1,3e10)\") (menucmd \"M=$(*,1e10,1e10)\") (menucmd \"M=$(*,99999999,99999999)\") (menucmd \"M=$(+,2147483647,1)\")
(menucmd \"M=$(-,-2147483648,1)\") (menucmd \"M=$(+,0.1,0.2)\") (menucmd \"M=$(/,100,3)\") (menucmd \"M=$(/,1,7,1000)\")
(menucmd \"M=$(linelen)\") (menucmd \"M=$(getvar,date,1)\") (menucmd \"\") (menucmd \"M\") (menucmd \"N=$(+,1,2)\") (menucmd nil)
(menucmd 5) (read \".\") (read \"..\") (read \".a\") (read \"a.\") (read \"1.\") (read \"1.a\") (read \"-\") (read \"+\") (read \"+-\")
(read \"-a\") (read \"1+\") (read \"1-\") (read \"1/2\") (read \"1e\") (read \"1e5\") (read \"1e+\") (read \"1e-\") (read \"1e+5\") (read \"1E5\")
(read \"-.5\") (read \".5\") (read \"+.5\") (read \"5.e2\") (read \"'\") (read \"''\") (read \"'.\") (read \"(\") (read \")\") (read \"(.)\")
(read \"( . a)\") (read \"(a .)\") (read \"(a . b)\") (read \"(a . b c)\") (read \"(a.b)\") (read \"(a .b)\") (read \"(1 .5)\")
(read \"(1 . 5)\") (read \"\\\"\") (read \"\\\"a\") (read \"a\\\"b\\\"\") (read \";a\") (read \"a;b\") (read \"#\") (read \"#a\") (read \"|\")
(read \"|a|\") (read \"\\\\\") (read \"\\\\a\") (read \"1\\\\2\") (read \"a'b\") (read \"1'2\") (read \",\") (read \"`a\") (read \"@a\") (read \"{a}\")
(read \"[a]\") (read \"a,b\") (read \"0x10\") (read \"1_000\") (read \"--1\") (read \"+1\") (read \"-1\") (read \"1a\") (read \"12ab3\")"))
    (%random-texts-give :autocad-2022 setup calls
                    "\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0.79419753\" \"0.79419753\" \"0.79419753\" \"0.79419753\" \"0.79419753\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0.79412481\" \"0.79412481\" \"0.79412481\"
\"0.79412481\" \"0.79412481\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0.77667152\" \"0.77667152\" \"0.77667152\" \"0.77667152\" \"0.77667152\"
\"0.77659880\" \"0.77659880\" \"0.77659880\" \"0.77659880\" \"0.77659880\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0.78539816\" \"0.78539816\" \"0.78539816\" \"0.78539816\" \"0.78539816\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"0.79412481\" \"0.79412481\" \"0.79412481\" \"0.79412481\" \"0.79412481\" \"0.79412481\" \"0.79412481\" \"0.79412481\" \"0.79412481\"
\"0.79412481\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0.70685835\" \"0.70685835\" \"0.70685835\" \"0.70685835\"
\"0.70685835\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"1.50000000\" \"1.50000000\" \"1.50000000\" \"1.50000000\" \"1.50000000\" \"0.77667152\"
\"0.77667152\" \"0.77667152\" \"0.77667152\" \"0.77667152\" \"0.77667152\" \"0.77667152\" \"0.77667152\" \"0.77667152\" \"0.77667152\"
\"5.49778714\" \"5.49778714\" \"5.49778714\" \"5.49778714\" \"5.49778714\" \"5.48906050\" \"5.48906050\" \"5.48906050\" \"5.48906050\"
\"5.48906050\" \"0.79412481\" \"0.79412481\" \"0.79412481\" \"0.79412481\" \"0.79412481\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0.79427025\" \"0.79427025\"
\"0.79427025\" \"0.79427025\" \"0.79427025\" \"0.79427025\" \"0.79427025\" \"0.79427025\" \"0.79427025\" \"0.79427025\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"0.01323541\" \"0.01323541\" \"0.01323541\" \"0.01323541\" \"0.01323541\" \"0.01323541\" \"0.01323541\" \"0.01323541\" \"0.01323541\"
\"0.01323541\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0.00014544\" \"0.00014544\" \"0.00014544\" \"0.00014544\" \"0.00014544\" nil nil nil nil nil
\"5.49778714\" \"5.49778714\" \"5.49778714\" \"5.49778714\" \"5.49778714\" \"0.00000000\" \"0.00000000\" \"0.00000000\" \"0.00000000\"
\"0.00000000\" \"\\\"OK\\\"\" \"\\\"OK\\\"\" \"\\\"OK\\\"\" \"\\\"OK\\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\"0\\\"\" \"\\\"13\\\"\" \"\\\"14\\\"\" \"\\\"11\\\"\"
\"\\\"  $(+,??)  \\\"\" \"\\\"3\\\"\" \"\\\"11\\\"\" \"\\\"X $(+,??) Y\\\"\" \"\\\" $(+,??) 3\\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"ABC\\\"\"
\"\\\"\\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"BC\\\"\" \"\\\"\\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\"B\\\"\" \"\\\"\\\"\" \"\\\"B\\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\"B\\\"\"
\"\\\" $(NTH,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\" $(GETVAR,??) \\\"\"
\"\\\" $(GETVAR,??) \\\"\" \"\\\"0\\\"\" \"\\\"0\\\"\" \"\\\" $(GETVAR,??) \\\"\" \"\\\"0\\\"\" \"\\\"1\\\"\" \"\\\"0,0,0\\\"\" \"\\\"0\\\"\" \"\\\"0,0,0\\\"\" \"\\\"\\\"\" \"\\\"0\\\"\" \"\\\"\\\"\"
\"\\\" $(GETENV,??) \\\"\" \"\\\"\\\"\" \"\\\"0\\\"\" nil nil nil nil nil nil nil \"\\\"0\\\"\" \"\\\"0\\\"\" \"\\\"1\\\"\" \"\\\"1\\\"\" \"\\\" $(EQ,??) \\\"\" \"\\\"\\\"\" \"\\\"A\\\"\"
\"\\\"ETE\\\"\" \"\\\"-1\\\"\" \"\\\"-2147483648\\\"\" \"\\\" $(FIX,??) \\\"\" \"\\\"3\\\"\" \"\\\"0\\\"\" \"\\\" $(+,??) \\\"\" \"\\\"1\\\"\" \"\\\"1\\\"\" \"\\\"0\\\"\" \"\\\"3\\\"\" \"\\\"3\\\"\"
\"\\\"0.16666667\\\"\" \"\\\"45\\\"\" \"NIL\" \"\\\"7\\\"\" \"\\\"7\\\"\" \"\\\"1\\\"\" \"\\\"-1\\\"\" \"\\\"6\\\"\" \"\\\" $(AND,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(IF,??) \\\"\"
\"\\\" $(IF,??) \\\"\" \"\\\"A\\\"\" \"\\\"\\\"\" \"\\\"B\\\"\" \"\\\"B\\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\"1.500\\\"\"
\"\\\"1 1/2\\\\\\\"\\\"\" nil \"\\\"2\\\"\" \"\\\"1.500000000000000\\\"\" \"\\\"1'-3 1/2\\\\\\\"\\\"\" \"\\\"\\\"\" \"\\\"57.30\\\"\" \"\\\"57\\\"\" \"\\\"64G\\\"\"
\"\\\" $(STRLEN,??) \\\"\" \"\\\"0\\\"\" \"\\\"1\\\"\" \"\\\"3\\\"\" \"\\\" $(EVAL,??) \\\"\" \"\\\"\\\"\" \"\\\" $(EVAL,??) \\\"\" \"\\\"A\\\"\" \"\\\" $( +)?? \\\"\"
\"\\\" $(+ )?? \\\"\" \"\\\" $()?? \\\"\" \"\\\"$\\\"\" \"\\\"$$\\\"\" \"NIL\" \"NIL\" \"\\\"3)\\\"\" \"\\\"A,B\\\"\" \"\\\"A\\\"\" \"\\\"\\\\\\\"\\\"\" \"\\\"3\\\"\" \"\\\"3\\\"\" \"\\\"1.5\\\"\"
\"\\\"6\\\"\" \"\\\"101\\\"\" \"\\\"6\\\"\" \"\\\"2\\\"\" \"\\\"0.33333333\\\"\" \"\\\"0.66666667\\\"\" nil \"\\\"0\\\"\" \"\\\"1.00000000E+20\\\"\" nil \"\\\"2147483648\\\"\"
\"\\\"-2147483649\\\"\" \"\\\"0.3\\\"\" \"\\\"33.33333333\\\"\" \"\\\"0.00014286\\\"\" \"\\\"240\\\"\" nil \"NIL\" \"NIL\" \"NIL\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"A\" \"1.00000000\" \"1\" \"-\" \"+\" \"+-\" \"-A\" \"1+\" \"1-\" \"1/2\" \"1E\" \"100000.00000000\" \"1E+\" \"1E-\" \"100000.00000000\"
\"100000.00000000\" \"-\" \"ERROR\" \"+\" \"500.00000000\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\" \"(A . B)\"
\"ERROR\" \"(A )\" \"ERROR\" \"ERROR\" \"(1 . 5)\" \"ERROR\" \"ERROR\" \"A\" \"NIL\" \"A\" \"#\" \"#A\" \"|\" \"|A|\" \"\\\\\\\\\" \"\\\\\\\\A\" \"1\\\\\\\\2\" \"A\" \"1\" \",\"
\"`A\" \"@A\" \"{A}\" \"[A]\" \"A,B\" \"0X10\" \"1_000\" \"--1\" \"1\" \"-1\" \"1A\" \"12AB3\"")
    (%random-texts-give :bricscad-v25 setup calls
                    "\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0.79412481\" \"0.79412481\" \"0.79412481\" \"0.79412481\" \"0.79412481\" \"0.79412481\" \"0.79412481\" \"0.79412481\"
\"0.79412481\" \"0.79412481\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0.78539816\" \"0.78539816\" \"0.78539816\"
\"0.78539816\" \"0.78539816\" \"0.78539816\" \"0.78539816\" \"0.78539816\" \"0.78539816\" \"0.78539816\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0.70685835\" \"0.70685835\" \"0.70685835\" \"0.70685835\" \"0.70685835\"
\"0.70685835\" \"0.70685835\" \"0.70685835\" \"0.70685835\" \"0.70685835\" \"1.50000000\" \"1.50000000\" \"1.50000000\" \"1.50000000\"
\"1.50000000\" \"1.50000000\" \"1.50000000\" \"1.50000000\" \"1.50000000\" \"1.50000000\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"5.49778714\" \"5.49778714\" \"5.49778714\" \"5.49778714\" \"5.49778714\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" nil \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0.79427025\" \"0.79427025\" \"0.79427025\" \"0.79427025\" \"0.79427025\" \"NIL\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0.01323541\" \"0.01323541\" \"0.01323541\" \"0.01323541\"
\"0.01323541\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"0.00014544\" \"0.00014544\" \"0.00014544\" \"0.00014544\" \"0.00014544\" \"NIL\" \"NIL\" \"NIL\"
\"NIL\" \"NIL\" \"5.49778714\" \"5.49778714\" \"5.49778714\" \"5.49778714\" \"5.49778714\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"NIL\" \"\\\"OK\\\"\" \"\\\"OK\\\"\"
\"\\\"OK\\\"\" \"\\\"OK\\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(EQ,??) \\\"\" \"\\\" $(STRLEN,??) \\\"\" \"\\\" $(STRLEN,??) \\\"\"
\"\\\" $(STRLEN,??) \\\"\" \"\\\" $(EVAL,??) \\\"\" \"\\\"3\\\"\" \"\\\" $(STRLEN,??) \\\"\" \"\\\"X $(+,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"\\\"\"
\"\\\"\\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"ABC\\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"\\\"\" \"\\\"BC\\\"\" \"\\\"\\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\"B\\\"\" \"\\\"\\\"\" \"\\\"B\\\"\"
\"\\\" $(NTH,??) \\\"\" \"\\\"B\\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(INDEX,??) \\\"\"
\"\\\" $(GETVAR,??) \\\"\" \"\\\" $(GETVAR,??) \\\"\" \"\\\" $(GETVAR,??) \\\"\" \"\\\"0\\\"\" \"\\\"0\\\"\" \"\\\"0\\\"\" \"\\\"1\\\"\" \"\\\"0,0,0\\\"\" \"\\\"0\\\"\" \"\\\"0,0,0\\\"\"
\"\\\"\\\"\" \"\\\"0\\\"\" \"\\\"\\\"\" \"\\\" $(GETENV,??) \\\"\" \"\\\"\\\"\" \"\\\"0\\\"\" nil nil nil nil nil nil nil \"\\\"0\\\"\" \"\\\"0\\\"\" \"\\\"1\\\"\" \"\\\"1\\\"\"
\"\\\" $(EQ,??) \\\"\" \"\\\" $(UPPER,??) \\\"\" \"\\\" $(UPPER,??) \\\"\" \"\\\"ETE\\\"\" \"\\\"-1\\\"\" \"\\\"-2147483648\\\"\" \"\\\" $(FIX,??) \\\"\" \"\\\"3\\\"\" \"\\\"0\\\"\"
\"\\\" $(+,??) \\\"\" \"\\\"1\\\"\" \"\\\"1\\\"\" \"\\\"0\\\"\" \"\\\"3\\\"\" \"\\\"3\\\"\" \"\\\"0.166666666667\\\"\" \"\\\"45\\\"\" \"\\\"$?\\\"\" \"\\\"7\\\"\" \"\\\"7\\\"\" \"\\\"1\\\"\" \"\\\"-1\\\"\"
\"\\\"6\\\"\" \"\\\" $(AND,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\"A\\\"\" \"\\\"\\\"\" \"\\\"B\\\"\" \"\\\"B\\\"\" \"\\\" $(IF,??) \\\"\"
\"\\\" $(RTOS,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\"1.500\\\"\" \"\\\"1.500\\\"\" \"\\\"1.500\\\"\" \"\\\"2\\\"\" \"\\\"1.500000000000000\\\"\" \"\\\"1'-3 1/2\\\\\\\"\\\"\"
\"\\\"57.30\\\"\" nil \"\\\"57\\\"\" nil \"\\\" $(STRLEN,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(STRLEN,??) \\\"\" \"\\\"3\\\"\" \"\\\" $(EVAL,??) \\\"\" \"\\\"\\\"\"
\"\\\" $(EVAL,??) \\\"\" \"\\\"A\\\"\" \"\\\" $( +)?? \\\"\" \"\\\" $(+ )?? \\\"\" \"\\\" $()?? \\\"\" \"\\\"$\\\"\" \"\\\"$$\\\"\" \"\\\"$?\\\"\" \"\\\"$?\\\"\" \"\\\"3)\\\"\" \"\\\"A,B\\\"\"
\"\\\"A\\\"\" \"\\\"\\\\\\\"\\\"\" \"\\\"3\\\"\" \"\\\"3\\\"\" \"\\\"1.5\\\"\" \"\\\"6\\\"\" \"\\\"101\\\"\" \"\\\"6\\\"\" \"\\\"2\\\"\" \"\\\"0.333333333333\\\"\" \"\\\"0.666666666667\\\"\"
\"\\\"3333333333.333333492279\\\"\" \"\\\"0.000000000033\\\"\" \"\\\"100000000000000000000\\\"\" \"\\\"9999999800000000\\\"\" \"\\\"2147483648\\\"\"
\"\\\"-2147483649\\\"\" \"\\\"0.3\\\"\" \"\\\"33.333333333333\\\"\" \"\\\"0.000142857143\\\"\" \"\\\" $(LINELEN)?? \\\"\" nil \"NIL\" \"NIL\" \"NIL\" \"ERROR\"
\"ERROR\" nil \"ERROR\" \"ERROR\" \"A.\" \"1.00000000\" \"1.A\" \"-\" \"+\" \"+-\" \"-A\" \"1+\" \"1-\" \"1/2\" \"1E\" \"100000.00000000\" \"1E+\" \"1E-\"
\"100000.00000000\" \"100000.00000000\" \"-.5\" \"ERROR\" \"+.5\" \"500.00000000\" \"ERROR\" \"ERROR\" nil \"ERROR\" \"ERROR\" \"ERROR\" \"ERROR\"
\"ERROR\" \"(A . B)\" \"ERROR\" \"(A.B )\" \"ERROR\" \"ERROR\" \"(1 . 5)\" \"ERROR\" \"ERROR\" \"A\" \"NIL\" \"A\" \"#\" \"#A\" \"|\" \"|A|\" \"\\\\\\\\\" \"\\\\\\\\A\"
\"1\\\\\\\\2\" \"A\" \"1\" \",\" \"`A\" \"@A\" \"{A}\" \"[A]\" \"A,B\" \"0X10\" \"1_000\" \"--1\" \"1\" \"-1\" \"1A\" \"12AB3\"")))

(test random-diesel-texts
  (let ((setup "(defun rf-p (rfp-x) (cond ((null rfp-x) \"nil\") ((= 'LIST (type rfp-x)) (rf-l rfp-x \"(\")) ((= 'ENAME (type rfp-x)) \"<ename>\") ((= 'VLA-OBJECT (type rfp-x)) (rf-v rfp-x))
  ((= 'variant (type rfp-x)) (strcat \"<v\" (itoa (vlax-variant-type rfp-x)) \" \" (rf-p (vlax-variant-value rfp-x)) \">\")) ((= 'safearray (type rfp-x)) (strcat \"<a \" (rf-p (vl-catch-all-apply 'vlax-safearray->list (cons rfp-x nil))) \">\"))
  ((vl-catch-all-error-p rfp-x) \"err\") ((= 'REAL (type rfp-x)) (rtos rfp-x 2 8)) (T (vl-prin1-to-string rfp-x))))
(defun rf-v (rfv-x / rfv-n) (setq rfv-n (vl-catch-all-apply 'vlax-get-property (list rfv-x 'ObjectName))) (if (vl-catch-all-error-p rfv-n) \"<vla>\" (strcat \"<\" rfv-n \">\")))
(defun rf-l (rfl-x rfl-s) (while (= 'LIST (type rfl-x)) (if rfl-x (setq rfl-s (strcat rfl-s (rf-p (car rfl-x)) \" \") rfl-x (cdr rfl-x)) (setq rfl-x 'rf-end))) (if (= rfl-x 'rf-end) (strcat rfl-s \")\") (if rfl-x (strcat rfl-s \". \" (rf-p rfl-x) \")\") (strcat rfl-s \")\"))))
(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0) (setvar \"DIMZIN\" 0)

")
        (calls "(menucmd \"M=\") (menucmd \"M=$(xor,$(rtos,$(if,abc,a b,abc),$(if,abc,$(getvar,osmode),abc),a b),$(getvar,cmdecho))\")
(menucmd \"M=$(substr,$(rtos,$(rtos,a b),abc,$(getvar,osmode)),$(eval,$(substr,$(getvar,osmode),$(getvar,osmode),-106)),abc)\")
(menucmd \"M=$(getvar,osmode)\") (menucmd \"M=$(angtos,a b)\")
(menucmd \"M=$(substr,$(upper,$(*,16,1.5)),$(index,$(and,12,6),$(getvar,osmode)))\") (menucmd \"M=$(eval,abc)\")
(menucmd \"M=$(rtos,a b,$(angtos,$(=,$(getvar,osmode),$(getvar,osmode)),$(angtos,a b,abc,),),$(strlen,$(getvar,osmode)))\")
(menucmd \"M=$(<=,$(+,$(eval,abc),$(/,$(getvar,osmode),abc),25.8812),$(=,abc,$(=,11,$(getvar,osmode))))\") (menucmd \"M=-21.5\")
(menucmd \"M=$(<=,$(if,$(xor,$(getvar,osmode),abc),$(+,,18),$(or,a b,18)),$(=,5.313e-02,abc))\")
(menucmd \"M=$(+,$(rtos,$(xor,abc,$(getvar,osmode))),abc)\")
(menucmd \"M=$(substr,$(+,$(getvar,osmode),$(getvar,osmode)),$(+,$(strlen,abc),$(or,997.7048,a b),a b),$(rtos,$(+,$(getvar,osmode),-5.743e+13,36.4),9,abc))\")
(menucmd \"M=$(if,a b,$(>,-792.7,))\") (menucmd \"M=$(nosuch,$(nth,17,$(>,abc,a b),abc))\") (menucmd \"M=a b\")
(menucmd \"M=$(rtos,$(nth,$(+,3,$(getvar,osmode),12),,$(nosuch,abc)),,$(<,abc,$(*,abc,abc)))\")
(menucmd \"M=$(eval,$(if,$(+,-0.00001,a b),$(nosuch,a b)))\") (menucmd \"M=13\")
(menucmd \"M=$(substr,$(-,,-1526.5418),$(substr,a b,),$(getvar,osmode))\")
(menucmd \"M=$(and,$(angtos,$(xor,a b,),0.05,$(!=,,2.638e-12)),18)\") (menucmd \"M=$(eval,$(<=,$(rtos,5),a b))\")
(menucmd \"M=$(upper,$(angtos,121,$(substr,-162,abc),abc))\")
(menucmd \"M=$(if,$(!=,1388.5,$(index,0,638.5988)),$(angtos,$(+,abc,10,121),17,))\")
(menucmd \"M=$(+,$(=,$(or,,a b),$(eq,a b,5)),$(or,$(>,a b,13),$(>=,$(getvar,osmode),a b)),$(rtos,$(getvar,cmdecho),1,a b))\")
(menucmd \"M=$(angtos,$(!=,$(substr,,17,$(getvar,osmode)),5),$(/,$(substr,a b,1710.042),$(rtos,1)),$(>=,$(!=,$(getvar,osmode),2),$(strlen,)))\")
(menucmd \"M=$(+,,$(nosuch,$(eq,18.712,0)))\") (menucmd \"M=abc\") (menucmd \"M=$(<,$(getvar,cmdecho),16)\")
(menucmd \"M=$(nosuch,$(rtos,a b))\") (menucmd \"M=$(fix,19)\") (menucmd \"M=$(if,a b,16)\") (menucmd \"M=$(upper,$(getvar,osmode))\")
(menucmd \"M=18\") (menucmd \"M=$(>=,$(or,$(index,a b,a b),$(rtos,abc,a b,8)),$(rtos,7))\")
(menucmd \"M=$(and,$(xor,5,$(angtos,1.490e+07,8,-5.008e+05)),abc)\") (menucmd \"M=673.3\")
(menucmd \"M=$(!=,$(getvar,osmode),$(if,$(nth,$(getvar,osmode),$(getvar,osmode),abc),$(or,a b,17)))\") (menucmd \"M=$(eval,a b)\")
(menucmd \"M=$(index,$(substr,$(eq,12,12),$(+,$(getvar,osmode),$(getvar,osmode)),$(getvar,nosuchvar)),abc)\")
(menucmd \"M=$(*,$(getvar,dimzin),)\") (menucmd \"M=$(angtos,$(-,$(getvar,osmode),$(if,4,)),,$(*,12,$(strlen,16)))\")
(menucmd \"M=16\") (menucmd \"M=$(=,$(<=,$(strlen,4.751e+13),$(*,abc,a b)),291)\") (menucmd \"M=$(eval,$(upper,$(+,,abc,abc)))\")
(menucmd \"M=$(index,,$(substr,$(upper,$(getvar,osmode)),$(upper,)))\")
(menucmd \"M=$(eq,$(!=,4.410e+16,),$(>=,$(if,a b,$(getvar,osmode),5.9999999),))\") (menucmd \"M=16.4\") (menucmd \"M=$(upper,abc)\")
(menucmd \"M=$(xor,$(+,6.337e+17,18),a b)\") (menucmd \"M=$(if,$(upper,$(getvar,nosuchvar)),$(-,$(angtos,14),$(fix,)),3.14159265)\")
(menucmd \"M=$(<=,-0.00001,16)\") (menucmd \"M=$(xor,$(=,$(eq,a b,$(getvar,osmode)),$(getvar,osmode)),1)\")
(menucmd \"M=$(xor,16,$(getvar,cmdecho))\") (menucmd \"M=$(strlen,$(angtos,$(+,-5.0150,abc,abc)))\")
(menucmd \"M=$(or,$(getvar,osmode),$(substr,$(angtos,,,0.125),$(rtos,,,-28.2)))\") (menucmd \"M=$(upper,$(if,4,$(<=,,abc)))\")
(menucmd \"M=15\") (menucmd \"M=$(>,$(substr,$(index,16,706.0183),11),$(*,$(=,,14.4),$(eval,a b)))\")
(menucmd \"M=$(eval,$(+,$(getvar,osmode),$(getvar,osmode),))\") (menucmd \"M=263\")
(menucmd \"M=$(+,abc,$(/,$(<=,$(getvar,osmode),0.5),a b),abc)\")
(menucmd \"M=$(<,$(nth,$(and,$(getvar,osmode),a b),$(eq,$(getvar,osmode),-49.53),$(upper,8)),$(substr,$(<,1229.085,a b),$(eval,abc),$(fix,a b)))\")
(menucmd \"M=$(*,$(getvar,osmode),$(rtos,$(/,,abc)))\")
(menucmd \"M=$(+,$(!=,$(angtos,abc,12,abc),$(getvar,osmode)),$(if,$(nth,,,0),$(strlen,$(getvar,osmode))))\")
(menucmd \"M=$(rtos,$(index,$(angtos,a b),69))\")
(menucmd \"M=$(eq,$(rtos,$(+,7,)),$(rtos,$(>=,11,35.112703),$(strlen,abc),$(-,$(getvar,osmode),abc)))\")
(menucmd \"M=$(*,$(=,$(!=,a b,a b),$(*,-488.4,)),abc)\") (menucmd \"M=$(eq,$(eval,),a b)\")
(menucmd \"M=$(substr,$(>,$(getvar,nosuchvar),$(eq,-10.67694,abc)),$(rtos,$(strlen,258),$(substr,,abc,9),$(+,10,abc,$(getvar,osmode))),$(if,$(or,95.7,$(getvar,osmode)),abc,))\")
(menucmd \"M=$(*,$(substr,$(rtos,,a b,a b),$(if,abc,36.11)),$(getvar,nosuchvar))\")
(menucmd \"M=$(angtos,$(nth,37.1,a b,$(<,abc,a b)))\") (menucmd \"M=$(upper,$(=,$(getvar,nosuchvar),$(getvar,osmode)))\")
(menucmd \"M=$(!=,5.9999999,$(<,$(fix,-884.994),$(>=,a b,)))\")
(menucmd \"M=$(xor,$(*,$(getvar,osmode),$(or,10,a b)),$(<,$(if,a b,8),$(*,1.5,-408.8446)))\") (menucmd \"M=8.572e+12\")
(menucmd \"M=$(index,$(rtos,1,,abc),$(upper,$(<,0.125,)))\") (menucmd \"M=$(=,$(index,29.57,0.05),a b)\")
(menucmd \"M=$(strlen,abc)\") (menucmd \"M=-8.423e-08\") (menucmd \"M=$(rtos,$(strlen,13))\")
(menucmd \"M=$(+,$(nth,3,$(upper,abc),$(nosuch,abc)),$(angtos,abc,$(angtos,$(getvar,osmode),a b,3),),6)\")
(menucmd \"M=$(-,$(fix,$(fix,a b)),$(-,$(substr,17,19,a b),$(rtos,$(getvar,osmode),,a b)))\")
(menucmd \"M=$(xor,19,$(getvar,osmode))\")
(menucmd \"M=$(rtos,$(and,$(eval,),$(xor,14,abc)),$(<,$(+,a b,,-26.68),$(eval,abc)),$(/,$(<,$(getvar,osmode),a b),$(+,,$(getvar,osmode))))\")
(menucmd \"M=$(if,$(+,$(getvar,osmode),$(substr,a b,$(getvar,osmode),)),$(if,$(strlen,14),a b),1.5)\") (menucmd \"M=5.349e-11\")
(menucmd \"M=12\")
(menucmd \"M=$(angtos,$(xor,,$(eq,,1)),$(if,$(xor,,),$(/,a b,$(getvar,osmode)),$(if,$(getvar,osmode),295)),$(*,abc,a b))\")
(menucmd \"M=144.0\") (menucmd \"M=$(upper,$(>,a b,a b))\") (menucmd \"M=5\") (menucmd \"M=$(eq,$(upper,16),$(getvar,dimzin))\")
(menucmd \"M=$(<,$(!=,$(nosuch,7),$(upper,17)),$(angtos,$(strlen,18),16,$(/,4,)))\")
(menucmd \"M=$(strlen,$(!=,$(getvar,osmode),abc))\") (menucmd \"M=$(and,a b,16.320)\")
(menucmd \"M=$(nth,$(strlen,$(fix,a b)),abc,abc)\")
(menucmd \"M=$(and,$(>=,$(xor,,$(getvar,osmode)),$(if,-47.938,6.283185307)),$(!=,$(<=,abc,abc),12))\")
(menucmd \"M=$(index,12,a b)\") (menucmd \"M=$(index,$(angtos,$(!=,$(getvar,osmode),abc)),$(and,$(eval,),2))\")
(menucmd \"M=969.1068\") (menucmd \"M=10.9\") (menucmd \"M=$(index,a b,a b)\") (menucmd \"M=$(eq,8,$(>,$(=,0,233),abc))\")
(menucmd \"M=$(*,,$(or,$(+,,14),$(+,a b,0.99999,abc)))\")
(menucmd \"M=$(>,$(<=,$(or,,abc),$(eval,1308.128)),$(strlen,$(*,a b,558.1150)))\")
(menucmd \"M=$(index,$(eq,$(!=,14,a b),$(fix,$(getvar,osmode))),$(>,$(getvar,nosuchvar),$(substr,$(getvar,osmode),0.15)))\")
(menucmd \"M=$(>,a b,$(<,$(getvar,osmode),$(angtos,,$(getvar,osmode),14.7)))\") (menucmd \"M=$(getvar,cmdecho)\")
(menucmd \"M=$(angtos,14)\") (menucmd \"M=$(+,abc,a b)\") (menucmd \"M=$(nosuch,$(*,4,$(<,abc,-273)))\") (menucmd \"M=$(>=,abc,)\")
(menucmd \"M=$(substr,$(nosuch,$(substr,abc,1595.132,$(getvar,osmode))),$(rtos,$(<=,$(getvar,osmode),),$(eq,,7),$(getvar,dimzin)))\")
(menucmd \"M=-456.2803\") (menucmd \"M=$(<,$(strlen,$(and,$(getvar,osmode),a b)),$(nth,$(=,16,a b),$(rtos,abc),$(<=,12.0,2)))\")
(menucmd \"M=$(and,$(if,$(or,a b,$(getvar,osmode)),abc),$(-,$(angtos,abc),$(and,-493.5279,abc)))\")
(menucmd \"M=$(if,$(/,abc,$(or,abc,-53)),$(nosuch,$(<,,a b)),$(/,$(/,abc,abc),$(/,$(getvar,osmode),a b)))\")
(menucmd \"M=$(nosuch,$(-,$(!=,$(getvar,osmode),4.846e+09),$(=,14,$(getvar,osmode))))\")
(menucmd \"M=$(eval,$(!=,$(/,$(getvar,osmode),abc),$(nth,12,2,$(getvar,osmode))))\")
(menucmd \"M=$(>=,5,$(+,$(angtos,a b),$(strlen,17)))\") (menucmd \"M=$(*,a b,$(nth,$(-,abc,5),$(getvar,osmode),abc))\")
(menucmd \"M=$(angtos,$(if,5.9999999,$(<=,1663.5,)))\") (menucmd \"M=$(substr,4,$(+,$(nosuch,a b),$(<=,5,)))\")
(menucmd \"M=-1870.2\") (menucmd \"M=$(>,$(getvar,osmode),$(fix,$(if,a b,abc,-5.577e+05)))\")
(menucmd \"M=$(rtos,$(strlen,$(getvar,dimzin)))\") (menucmd \"M=$(eq,$(*,6,$(getvar,osmode)),$(getvar,dimzin))\")
(menucmd \"M=$(if,$(or,abc,$(getvar,osmode)),$(if,$(angtos,-47.5783,44.59,38.628),$(strlen,abc)),$(<,$(or,1.5,-15.8),$(getvar,osmode)))\")
(menucmd \"M=$(rtos,9)\")
(menucmd \"M=$(xor,$(!=,$(rtos,2),$(nth,abc,abc,a b)),$(nth,$(fix,$(getvar,osmode)),$(>=,17,$(getvar,osmode)),$(nth,-1879.744,,abc)))\")
(menucmd \"M=$(or,-159,$(!=,$(+,$(getvar,osmode),),$(substr,151,3.808e-04,0)))\") (menucmd \"M=$(eq,a b,abc)\")
(menucmd \"M=$(substr,$(xor,$(>=,-12.880760,11.999),$(upper,abc)),5,0.05)\") (menucmd \"M=-1651.4215\")
(menucmd \"M=$(upper,$(fix,$(angtos,$(getvar,osmode))))\") (menucmd \"M=$(angtos,$(angtos,-276))\")
(menucmd \"M=$(or,$(substr,$(xor,$(getvar,osmode),15),abc,),$(strlen,$(nth,,177.1,140.0)))\")
(menucmd \"M=$(xor,$(getvar,osmode),-258)\")
(menucmd \"M=$(+,$(eq,$(+,a b,),a b),$(>,$(index,3,a b),$(eval,$(getvar,osmode))),$(+,$(+,6,abc),$(nth,a b,a b,$(getvar,osmode))))\")
(menucmd \"M=$(>,$(eval,$(+,abc,$(getvar,osmode))),$(!=,-8.616e+10,))\") (menucmd \"M=2.5\")
(menucmd \"M=$(-,$(/,$(+,$(getvar,osmode),abc),abc),$(getvar,osmode))\") (menucmd \"M=$(nth,abc,$(>=,14,$(>,,abc)),254)\")
(menucmd \"M=-947.8\")
(menucmd \"M=$(nth,$(<,$(substr,a b,$(getvar,osmode),),$(fix,abc)),-287,$(substr,a b,$(rtos,$(getvar,osmode),abc,$(getvar,osmode))))\")
(menucmd \"M=3\") (menucmd \"M=$(nosuch,$(!=,,))\") (menucmd \"M=17\") (menucmd \"M=$(and,,$(getvar,osmode))\")
(menucmd \"M=$(eq,$(nosuch,$(strlen,a b)),$(<=,$(upper,a b),$(xor,19.512,a b)))\")
(menucmd \"M=$(<,$(-,$(<,$(getvar,osmode),7),$(*,a b,a b)),4)\")
(menucmd \"M=$(*,$(substr,$(angtos,60,863.505,-42.274),$(eq,,5)),$(/,$(strlen,2),$(-,-59,)))\")
(menucmd \"M=$(if,$(xor,$(>,$(getvar,osmode),a b),$(=,,)),$(fix,$(rtos,abc,1,3)))\")
(menucmd \"M=$(strlen,$(if,$(eval,a b),$(rtos,10)))\") (menucmd \"M=0.15\") (menucmd \"M=-20.600\") (menucmd \"M=-42.75\")
(menucmd \"M=$(getvar,nosuchvar)\") (menucmd \"M=$(xor,$(getvar,osmode),$(strlen,$(getvar,osmode)))\")
(menucmd \"M=$(>,5.9999999,$(index,$(getvar,osmode),$(nth,abc,a b,8)))\")
(menucmd \"M=$(substr,$(=,,$(substr,a b,$(getvar,osmode))),abc,a b)\") (menucmd \"M=$(rtos,16)\")
(menucmd \"M=$(*,$(index,$(xor,-28.5891,901.3509),$(substr,a b,$(getvar,osmode),128)),14)\") (menucmd \"M=4\")
(menucmd \"M=$(/,$(getvar,osmode),12)\") (menucmd \"M=$(strlen,$(nth,$(substr,-129,$(getvar,osmode),abc),$(<,abc,),abc))\")
(menucmd \"M=$(nosuch,$(=,$(xor,a b,15),abc))\") (menucmd \"M=$(*,$(nth,,$(+,$(getvar,osmode),abc,4.926e+07),$(and,,)),)\")
(menucmd \"M=2\") (menucmd \"M=$(angtos,-224.3074,$(getvar,osmode),$(+,$(index,0.99999,abc),$(and,abc,6.283185307)))\")
(menucmd \"M=$(!=,abc,a b)\") (menucmd \"M=$(-,$(getvar,nosuchvar),2)\") (menucmd \"M=$(<=,$(upper,$(getvar,osmode)),11.999)\")
(menucmd \"M=-230\") (menucmd \"M=0.125\") (menucmd \"M=$(index,$(if,$(getvar,osmode),,$(nosuch,)),$(getvar,osmode))\")
(menucmd \"M=$(+,$(index,$(substr,$(getvar,osmode),a b),13),$(if,$(eq,-7.00,abc),$(xor,$(getvar,osmode),$(getvar,osmode)),$(getvar,osmode)),$(+,a b,$(index,abc,a b),$(if,a b,abc,3)))\")
(menucmd \"M=14\")
(menucmd \"M=$(angtos,$(+,$(index,a b,19),$(angtos,a b,2,a b)),$(or,$(angtos,),$(fix,$(getvar,osmode))),$(substr,12,$(>,7.5338,-1596.259),$(if,abc,,$(getvar,osmode))))\")
(menucmd \"M=$(eval,$(upper,$(!=,$(getvar,osmode),a b)))\") (menucmd \"M=$(index,$(getvar,osmode),$(<=,-25.81,abc))\")
(menucmd \"M=63\") (menucmd \"M=-36.936\") (menucmd \"M=$(upper,$(index,a b,$(>=,13,12)))\")
(menucmd \"M=$(if,$(if,abc,7,$(if,-299,9,$(getvar,osmode))),$(eval,$(strlen,a b)),$(>,$(xor,12,a b),5))\")
(menucmd \"M=$(substr,$(!=,$(eq,abc,abc),$(nosuch,15)),$(nth,,$(or,$(getvar,osmode),a b),abc),$(+,$(+,-3.213e-10,6),$(strlen,6)))\")
(menucmd \"M=$(upper,$(rtos,$(and,$(getvar,osmode),$(getvar,osmode))))\")
(menucmd \"M=$(+,$(nth,$(eval,6.411e+15),$(getvar,osmode),$(xor,16,38)),$(eval,$(eq,,)))\") (menucmd \"M=$(index,a b,-1098.1)\")
(menucmd \"M=$(angtos,$(getvar,osmode),$(/,$(rtos,),$(fix,$(getvar,osmode))),$(xor,$(getvar,osmode),$(and,a b,abc)))\")
(menucmd \"M=$(eval,$(<,a b,a b))\") (menucmd \"M=$(eq,$(-,$(*,a b,2.381e+08),9),$(getvar,osmode))\") (menucmd \"M=$(rtos,abc)\")
(menucmd \"M=$(eq,$(+,a b,$(angtos,a b,0,a b),),$(and,$(xor,16,$(getvar,osmode)),))\")
(menucmd \"M=$(xor,$(getvar,osmode),$(if,$(*,16,$(getvar,osmode)),1915.791))\")
(menucmd \"M=$(fix,$(=,$(nth,abc,131.445,$(getvar,osmode)),$(getvar,dimzin)))\")
(menucmd \"M=$(<,$(if,$(nth,a b,3,),$(strlen,5)),$(*,$(nosuch,7),$(if,a b,a b,0)))\")
(menucmd \"M=$(index,$(or,$(strlen,abc),17),a b)\")
(menucmd \"M=$(upper,$(rtos,$(+,,a b,abc),,$(substr,$(getvar,osmode),42.4,12)))\")
(menucmd \"M=$(angtos,$(angtos,$(-,,$(getvar,osmode)),$(!=,,abc),$(strlen,$(getvar,osmode))),$(angtos,abc,$(if,,abc),$(rtos,abc,-0.00001,)),$(eq,6,$(if,$(getvar,osmode),-8.268e+16)))\")
(menucmd \"M=$(rtos,$(xor,16,-35.5150))\") (menucmd \"M=$(!=,$(index,$(getvar,osmode),$(rtos,19,,2)),$(fix,$(index,a b,abc)))\")
(menucmd \"M=8\") (menucmd \"M=$(substr,$(or,a b,$(>=,abc,)),a b,$(rtos,$(and,$(getvar,osmode),a b)))\") (menucmd \"M=44\")
(menucmd \"M=$(/,$(/,a b,$(=,abc,1.5)),$(nth,,$(and,,a b),$(nth,a b,,abc)))\") (menucmd \"M=$(rtos,19)\")
(menucmd \"M=$(xor,$(upper,$(rtos,a b)),$(+,$(upper,9),$(getvar,osmode),$(+,,30.168)))\")
(menucmd \"M=$(or,$(!=,$(rtos,5.9999999,4,a b),$(substr,-5.931e-06,a b,$(getvar,osmode))),$(angtos,$(index,2,)))\")
(menucmd \"M=$(upper,$(!=,$(+,137,a b,abc),$(+,$(getvar,osmode),a b,abc)))\")
(menucmd \"M=$(>,$(>,$(substr,abc,abc),$(rtos,-34.3,abc,-5.818)),a b)\")
(menucmd \"M=$(/,$(>=,$(nosuch,abc),$(index,,abc)),$(rtos,$(!=,a b,)))\")
(menucmd \"M=$(>=,$(getvar,nosuchvar),$(!=,$(>=,a b,12),abc))\")
(menucmd \"M=$(>,$(=,$(rtos,$(getvar,osmode)),$(<,a b,0.15)),a b)\") (menucmd \"M=$(<=,,$(>=,$(getvar,osmode),0.99999))\")
(menucmd \"M=$(-,,$(<,$(substr,abc,$(getvar,osmode)),16))\") (menucmd \"M=$(nth,$(and,a b,$(or,$(getvar,osmode),abc)),a b,a b)\")
(menucmd \"M=$(>,,$(getvar,osmode))\") (menucmd \"M=$(angtos,)\")
(menucmd \"M=$(if,$(=,$(>=,abc,1270.9),$(substr,11.999,$(getvar,osmode))),,$(rtos,abc))\")
(menucmd \"M=$(>=,$(nth,$(or,abc,abc),$(angtos,5),$(rtos,)),a b)\") (menucmd \"M=-245\")
(menucmd \"M=$(+,abc,$(nosuch,$(getvar,osmode)),$(rtos,-205,$(getvar,osmode),$(upper,)))\")
(menucmd \"M=$(if,$(rtos,$(eq,9,),$(>=,8.360e+03,),$(rtos,abc,,0.99999)),$(>,$(substr,40,abc,abc),$(>,-834.4,abc)))\")
(menucmd \"M=$(if,23.354723,$(angtos,abc))\")
(menucmd \"M=$(or,$(or,$(if,$(getvar,osmode),0.05),$(substr,,3,abc)),$(if,$(if,,$(getvar,osmode)),$(substr,11,,-1791.321),))\")
(menucmd \"M=$(index,6.283185307,a b)\") (menucmd \"M=$(upper,$(xor,$(/,abc,-41.739),$(nth,$(getvar,osmode),abc,)))\")
(menucmd \"M=$(xor,$(rtos,$(xor,-766.9,$(getvar,osmode)),a b,$(if,15,12)),$(+,-38.197134,))\")
(menucmd \"M=$(if,$(substr,2.5,16,$(angtos,13)),)\")
(menucmd \"M=$(rtos,$(+,$(upper,abc),$(nosuch,a b),a b),$(xor,$(/,a b,abc),$(substr,$(getvar,osmode),a b,abc)),abc)\")
(menucmd \"M=428.5664\") (menucmd \"M=$(nth,abc,$(getvar,osmode),$(>,0,$(<=,abc,$(getvar,osmode))))\")
(menucmd \"M=$(<,18,$(>=,9,$(-,$(getvar,osmode),abc)))\") (menucmd \"M=$(rtos,)\") (menucmd \"M=$(!=,$(angtos,),a b)\")
(menucmd \"M=219\")
(menucmd \"M=$(if,$(=,$(!=,$(getvar,osmode),-996.7),$(eq,abc,$(getvar,osmode))),$(angtos,4.841e-11,4.867e-12,$(*,abc,a b)),$(-,$(eq,-44,abc),))\")
(menucmd \"M=$(+,,$(eval,$(*,$(getvar,osmode),$(getvar,osmode))))\")
(menucmd \"M=$(strlen,$(substr,1,$(eval,-139.6144),$(rtos,a b)))\")
(menucmd \"M=$(*,-195,$(nth,$(index,$(getvar,osmode),),$(upper,),$(strlen,-227)))\")
(menucmd \"M=$(substr,$(substr,$(getvar,dimzin),$(rtos,a b),a b),$(fix,$(eq,10,abc)))\")
(menucmd \"M=$(strlen,$(substr,$(strlen,a b),-246))\") (menucmd \"M=$(xor,abc,$(angtos,$(xor,36.8664,$(getvar,osmode))))\")
(menucmd \"M=$(nth,$(strlen,$(/,,a b)),abc,$(eval,$(substr,15,4)))\") (menucmd \"M=39.55\")
(menucmd \"M=$(if,10.467594,$(if,$(rtos,a b,10,),abc))\") (menucmd \"M=-42.10134\") (menucmd \"M=7\")
(menucmd \"M=$(+,a b,$(getvar,osmode))\") (menucmd \"M=-6.044e+08\") (menucmd \"M=$(and,abc,$(strlen,$(<=,-87,$(getvar,osmode))))\")
(menucmd \"M=$(substr,a b,$(!=,$(eval,),0.5),5)\") (menucmd \"M=$(+,$(xor,$(-,6,abc),31.91554),0.15,$(getvar,osmode))\")
(menucmd \"M=$(eq,$(/,,12),$(substr,7,14,$(*,$(getvar,osmode),)))\")
(menucmd \"M=$(+,,$(xor,$(substr,abc,),$(if,$(getvar,osmode),,10)),6)\")
(menucmd \"M=$(or,$(angtos,$(fix,$(getvar,osmode)),$(substr,$(getvar,osmode),9,abc),abc),$(fix,$(nosuch,)))\")
(menucmd \"M=$(eq,,$(eval,$(eq,abc,12)))\")
(menucmd \"M=$(substr,$(<,$(index,abc,abc),$(*,abc,)),$(substr,73,$(if,9,$(getvar,osmode)),$(and,,abc)))\")
(menucmd \"M=$(-,a b,a b)\")
(menucmd \"M=$(index,$(xor,$(getvar,osmode),$(if,2,-0.00001,a b)),$(!=,$(if,$(getvar,osmode),abc,5),706.8))\")
(menucmd \"M=$(+,$(getvar,osmode),$(eq,abc,$(eval,a b)),$(>=,$(substr,$(getvar,osmode),abc),abc))\")
(menucmd \"M=$(<=,$(!=,$(!=,44.021193,$(getvar,osmode)),$(+,8,abc)),$(eq,$(nth,2,abc,2),))\")
(menucmd \"M=$(angtos,$(angtos,$(<,0.05,2)),0.5,$(+,$(substr,a b,a b,165),$(-,241,3)))\") (menucmd \"M=$(<=,16,$(getvar,osmode))\")
(menucmd \"M=$(angtos,31,$(*,abc,9),16)\")
(menucmd \"M=$(=,,$(angtos,$(/,$(getvar,osmode),4),$(angtos,,$(getvar,osmode),19),$(*,,abc)))\")
(menucmd \"M=$(-,$(<,abc,$(>=,$(getvar,osmode),)),$(strlen,$(nosuch,5)))\")
(menucmd \"M=$(+,58,$(upper,19),$(index,$(+,171.307,2,$(getvar,osmode)),$(angtos,abc,1.5707963,)))\")
(menucmd \"M=$(rtos,$(=,$(rtos,),$(and,9,)),$(=,$(*,abc,$(getvar,osmode)),$(+,4,-152,a b)),$(getvar,osmode))\")
(menucmd \"M=$(strlen,)\") (menucmd \"M=-39.57\") (menucmd \"M=$(<,1,$(getvar,osmode))\")
(menucmd \"M=$(=,$(fix,$(getvar,nosuchvar)),$(getvar,nosuchvar))\")
(menucmd \"M=$(<=,$(getvar,osmode),$(nth,$(angtos,a b,$(getvar,osmode),1957.1),$(angtos,a b),$(or,144.0,-69)))\")
(menucmd \"M=$(<=,$(getvar,osmode),$(getvar,cmdecho))\")
(menucmd \"M=$(eval,$(substr,$(<,,$(getvar,osmode)),-17.103,$(xor,abc,11.999)))\") (menucmd \"M=$(if,a b,$(eval,$(>,,)))\")
(menucmd \"M=$(/,$(eq,$(substr,$(getvar,osmode),),$(substr,a b,$(getvar,osmode))),$(getvar,osmode))\")
(menucmd \"M=$(angtos,abc,abc,$(getvar,osmode))\") (menucmd \"M=-4.166e-01\")
(menucmd \"M=$(rtos,abc,$(angtos,8,$(if,$(getvar,osmode),0,),$(rtos,a b)),abc)\")
(menucmd \"M=$(rtos,$(-,$(xor,7.263e+11,3),-163),$(<,$(rtos,8.911,11.999,),$(xor,a b,$(getvar,osmode))),$(>,$(or,,$(getvar,osmode)),$(getvar,osmode)))\")
(menucmd \"M=$(angtos,$(or,$(angtos,4.866968),1728.1294))\") (menucmd \"M=$(+,16,-4.9)\")
(menucmd \"M=$(eq,abc,$(if,$(getvar,osmode),$(getvar,dimzin),$(getvar,osmode)))\") (menucmd \"M=$(strlen,$(nth,a b,a b,18))\")
(menucmd \"M=$(*,$(fix,$(if,abc,18)),$(-,,a b))\") (menucmd \"M=$(strlen,$(nth,$(upper,10),$(getvar,osmode),a b))\")
(menucmd \"M=$(upper,$(<,$(+,2,abc,),$(>=,18,)))\")
(menucmd \"M=$(rtos,,$(index,$(xor,1718.8825,15),$(rtos,$(getvar,osmode))),$(upper,12))\")
(menucmd \"M=$(!=,$(getvar,osmode),$(>,1771.9865,$(xor,20.521627,$(getvar,osmode))))\")
(menucmd \"M=$(nth,abc,$(nth,$(-,abc,17),abc,$(/,37.0,abc)),$(/,$(+,,),$(rtos,abc)))\") (menucmd \"M=12.394\")
(menucmd \"M=$(+,$(substr,,$(>=,,)),$(eq,$(index,,),$(>,a b,-267)))\")
(menucmd \"M=$(or,$(or,$(=,abc,220),abc),$(angtos,$(upper,)))\") (menucmd \"M=$(fix,$(strlen,$(rtos,$(getvar,osmode))))\")
(menucmd \"M=$(fix,$(!=,$(eval,1471.7486),$(nosuch,a b)))\") (menucmd \"M=$(upper,a b)\")
(menucmd \"M=$(*,$(strlen,$(angtos,-295,$(getvar,osmode),a b)),2)\")
(menucmd \"M=$(nth,$(fix,$(rtos,a b,$(getvar,osmode),-1.5707963)),18,$(<=,$(getvar,osmode),-49.44))\")
(menucmd \"M=$(or,$(nth,16,abc,$(angtos,$(getvar,osmode),7,abc)),$(+,$(+,abc,a b,3),$(/,a b,-3.365e+10)))\")
(menucmd \"M=$(or,$(+,$(rtos,4,a b,abc),$(<,141,abc)),$(strlen,$(rtos,a b,12,)))\")
(menucmd \"M=$(substr,701.3972,abc,$(*,$(=,359.99999,$(getvar,osmode)),$(<=,abc,$(getvar,osmode))))\")
(menucmd \"M=$(index,$(rtos,$(rtos,,,a b),$(getvar,dimzin),$(=,-23.1599,$(getvar,osmode))),$(=,$(+,,17),a b))\")
(menucmd \"M=$(or,$(eval,$(*,$(getvar,osmode),-1.5707963)),)\") (menucmd \"M=$(*,,$(rtos,$(substr,3,)))\")
(menucmd \"M=$(substr,$(>=,$(nosuch,-144),a b),$(rtos,$(<,,-468.693),$(angtos,abc,abc,3),abc))\")
(menucmd \"M=$(<=,$(angtos,$(and,14,3)),$(fix,$(angtos,a b)))\") (menucmd \"M=$(*,$(fix,$(fix,18)),-39.5676)\")
(menucmd \"M=$(rtos,$(nosuch,$(strlen,-173)),,$(substr,15,$(+,0.125,abc)))\") (menucmd \"M=$(<=,a b,-38.27)\")
(menucmd \"M=$(nth,$(+,1199.00,$(if,8,abc),$(xor,a b,abc)),12,$(*,$(*,52,-7.8032),$(nth,8,$(getvar,osmode),$(getvar,osmode))))\")
(menucmd \"M=$(if,$(*,$(getvar,osmode),$(xor,abc,5.955e+07)),$(<,,$(upper,0.15)))\")
(menucmd \"M=$(>=,$(!=,$(index,a b,0.99999),a b),$(angtos,,$(nth,11,14,$(getvar,osmode)),$(<=,12,$(getvar,osmode))))\")
(menucmd \"M=$(index,$(angtos,$(and,,abc),$(fix,12),$(substr,abc,,abc)),$(getvar,osmode))\")
(menucmd \"M=$(/,-44.513,$(>,$(if,1.5,288),0.99999))\") (menucmd \"M=$(/,-125,)\") (menucmd \"M=34\")
(menucmd \"M=$(>=,$(rtos,$(substr,$(getvar,osmode),abc),a b,$(angtos,-32.1,,abc)),$(getvar,cmdecho))\")
(menucmd \"M=$(eq,$(getvar,cmdecho),)\") (menucmd \"M=$(!=,7.990e+04,$(-,$(!=,abc,),abc))\")
(menucmd \"M=$(-,abc,$(/,$(and,a b,18),$(fix,a b)))\")
(menucmd \"M=$(angtos,$(eq,$(angtos,),$(+,a b,a b)),$(fix,$(xor,a b,19)),$(-,$(substr,abc,),abc))\")
(menucmd \"M=$(/,$(+,$(and,a b,),abc,$(!=,,a b)),$(getvar,osmode))\")
(menucmd \"M=$(rtos,$(!=,$(index,a b,a b),$(xor,$(getvar,osmode),a b)),$(xor,$(eq,7.204e+15,-299),),$(rtos,$(if,abc,)))\")
(menucmd \"M=$(=,$(/,a b,$(*,-1.8,$(getvar,osmode))),a b)\") (menucmd \"M=$(rtos,abc,,$(<,$(eq,5,-25.037788),a b))\")
(menucmd \"M=$(eval,$(!=,$(upper,abc),144.0))\")
(menucmd \"M=$(rtos,$(getvar,osmode),$(and,$(rtos,5.60),$(getvar,nosuchvar)),abc)\") (menucmd \"M=$(rtos,$(upper,$(fix,abc)))\")
(menucmd \"M=$(<,14,$(fix,3.14159265))\")
(menucmd \"M=$(rtos,$(>=,$(substr,a b,a b),-267),$(and,$(=,$(getvar,osmode),a b),$(eval,a b)),$(or,$(<,-2.143e+15,a b),$(if,,abc,-4.290e+05)))\")
(menucmd \"M=$(+,4,$(nosuch,$(nosuch,)),$(=,$(+,-86,a b,),$(nosuch,)))\") (menucmd \"M=$(<=,$(getvar,dimzin),$(eval,abc))\")
(menucmd \"M=$(nosuch,$(!=,$(*,-161.31,),abc))\")
(menucmd \"M=$(nth,$(rtos,$(rtos,171.4589,1445.9,$(getvar,osmode)),$(*,8,150),$(rtos,6)),abc,16)\")
(menucmd \"M=$(/,$(<,268,$(+,,$(getvar,osmode))),$(=,$(substr,12,46.61081),4.282e-08))\")
(menucmd \"M=$(substr,,$(!=,2,$(getvar,osmode)))\") (menucmd \"M=$(and,$(and,$(fix,),$(-,$(getvar,osmode),1766.1323)),)\")
(menucmd \"M=$(<,$(if,abc,$(angtos,875.96)),$(/,a b,$(angtos,abc)))\") (menucmd \"M=$(eq,$(eval,$(if,1.5,11.999)),a b)\")
(menucmd \"M=$(rtos,7,39.9360,$(fix,$(substr,abc,)))\")
(menucmd \"M=$(>=,$(/,$(or,a b,-24.20),),$(<,22.26583,$(getvar,nosuchvar)))\")
(menucmd \"M=$(+,a b,$(if,$(getvar,cmdecho),$(index,abc,$(getvar,osmode)),$(index,abc,5)),$(nth,a b,$(/,6,-94),$(+,abc,1951.47)))\")
(menucmd \"M=-1416.05\") (menucmd \"M=$(xor,$(if,$(if,abc,),abc),a b)\")
(menucmd \"M=$(!=,$(=,$(rtos,2,-1466.0374,12),$(if,,48.211,)),$(nosuch,$(*,a b,a b)))\")
(menucmd \"M=$(=,$(nosuch,$(strlen,abc)),$(=,$(or,abc,6),$(getvar,osmode)))\")"))
    (%random-texts-give :autocad-2022 setup calls
                    "\"\\\"\\\"\" \"\\\" $(XOR,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"ABC\\\"\" \"\\\" $(RTOS,??) \\\"\"
\"\\\" $(<=,??) \\\"\" \"\\\"-21.5\\\"\" \"\\\" $(<=,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(NOSUCH)?? \\\"\"
\"\\\"A B\\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\"  $(IF,??)  \\\"\" \"\\\"13\\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\" $(AND,??) \\\"\" \"\\\"  $(<=,??)  \\\"\"
\"\\\" $(ANGTOS,??) \\\"\" nil \"\\\" $(+,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\"ABC\\\"\" \"\\\"1\\\"\" \"\\\" $(NOSUCH)?? \\\"\" \"\\\"19\\\"\"
\"\\\" $(IF,??) \\\"\" \"\\\"0\\\"\" \"\\\"18\\\"\" \"\\\" $(>=,??) \\\"\" \"\\\" $(AND,??) \\\"\" \"\\\"673.3\\\"\" \"\\\" $(!=,??) \\\"\" \"\\\"A B\\\"\" \"\\\" $(INDEX,??) \\\"\"
\"\\\" $(*,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\"16\\\"\" \"\\\" $(=,??) \\\"\" \"\\\"  $(+,??)  \\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\"0\\\"\" \"\\\"16.4\\\"\" \"\\\"ABC\\\"\"
\"\\\" $(XOR,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\"1\\\"\" \"\\\"0\\\"\" \"\\\"16\\\"\" \"\\\"14\\\"\" \"\\\" $(OR,??) \\\"\" \"\\\" $(<=,??) \\\"\" \"\\\"15\\\"\" \"\\\" $(>,??) \\\"\"
\"\\\"  $(+,??)  \\\"\" \"\\\"263\\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(<,??) \\\"\" \"\\\" $(*,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\"1\\\"\"
\"\\\" $(*,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\" $(*,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(=,??) \\\"\" \"\\\" $(!=,??) \\\"\"
\"\\\" $(XOR,??) \\\"\" \"\\\"8.572E+12\\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\" $(=,??) \\\"\" \"\\\"3\\\"\" \"\\\"-8.423E-08\\\"\" \"\\\"2.0000\\\"\" \"\\\" $(+,??) \\\"\"
\"\\\" $(-,??) \\\"\" \"\\\"19\\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\"5.349E-11\\\"\" \"\\\"12\\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\"144.0\\\"\"
\"\\\" $(>,??) \\\"\" \"\\\"5\\\"\" \"\\\"0\\\"\" \"\\\" $(<,??) \\\"\" \"\\\"10\\\"\" \"\\\" $(AND,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(AND,??) \\\"\" \"\\\"\\\"\"
\"\\\" $(INDEX,??) \\\"\" \"\\\"969.1068\\\"\" \"\\\"10.9\\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(*,??) \\\"\" \"\\\" $(>,??) \\\"\" \"\\\" $(>\\\"\"
\"\\\" $(>,??) \\\"\" \"\\\"0\\\"\" \"\\\"82\\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(NOSUCH)?? \\\"\" \"\\\" $(>=,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"-456.2803\\\"\"
\"\\\" $(<,??) \\\"\" \"\\\" $(AND,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(NOSUCH)?? \\\"\" \"\\\"  $(!=,??)  \\\"\" \"\\\" $(>=,??) \\\"\" \"\\\" $(*,??) \\\"\"
\"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"-1870.2\\\"\" \"\\\" $(>,??) \\\"\" \"\\\"1.0000\\\"\" \"\\\"1\\\"\" \"\\\" $(IF,??) \\\"\" \"\\\"9.0000\\\"\"
\"\\\" $(XOR,??) \\\"\" \"\\\" $(OR,??) \\\"\" \"\\\"0\\\"\" \"\\\"\\\"\" \"\\\"-1651.4215\\\"\" \"\\\"0\\\"\" \"\\\"50\\\"\" \"\\\" $(OR,??) \\\"\" \"\\\"-258\\\"\" \"\\\" $(+,??) \\\"\"
\"\\\" $(>,??) \\\"\" \"\\\"2.5\\\"\" \"\\\" $(-,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\"-947.8\\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\"3\\\"\" \"\\\" $(NOSUCH)?? \\\"\" \"\\\"17\\\"\"
\"\\\" $(AND,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(<,??) \\\"\" \"\\\" $(*,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\"10\\\"\" \"\\\"0.15\\\"\" \"\\\"-20.600\\\"\" \"\\\"-42.75\\\"\"
\"\\\" $(GETVAR,??) \\\"\" \"\\\"1\\\"\" \"\\\" $(>,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"16.0000\\\"\" \"\\\" $(*,??) \\\"\" \"\\\"4\\\"\" \"\\\"0\\\"\" \"\\\"11\\\"\"
\"\\\" $(NOSUCH)?? \\\"\" \"\\\" $(*,??) \\\"\" \"\\\"2\\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(!=,??) \\\"\" \"\\\" $(-,??) \\\"\" \"\\\"1\\\"\" \"\\\"-230\\\"\" \"\\\"0.125\\\"\"
\"\\\" $(INDEX,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\"14\\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\"  $(!=,??)  \\\"\" \"\\\" $(<=\\\"\" \"\\\"63\\\"\" \"\\\"-36.936\\\"\"
\"\\\" $(INDEX,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"0.0000\\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\"
\"\\\"  $(<,??)  \\\"\" \"\\\"0\\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(XOR,??) \\\"\" \"\\\" $(FIX,??) \\\"\" \"\\\" $(<,??) \\\"\" \"\\\"\\\"\"
\"\\\" $(RTOS,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\"-51.0000\\\"\" \"\\\" $(!=,??) \\\"\" \"\\\"8\\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"44\\\"\" \"\\\" $(/,??) \\\"\"
\"\\\"19.0000\\\"\" \"\\\" $(XOR,??) \\\"\" \"\\\" $(OR,??) \\\"\" \"\\\" $(!=,??) \\\"\" \"\\\" $(>,??) \\\"\" \"\\\" $(/,??) \\\"\" \"\\\" $(>=,??) \\\"\"
\"\\\" $(>,??) \\\"\" \"\\\" $(<=,??) \\\"\" \"\\\" $(-,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(>,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(IF,??) \\\"\"
\"\\\" $(>=,??) \\\"\" \"\\\"-245\\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(OR,??) \\\"\" \"\\\"\\\"\" \"\\\" $(XOR,??) \\\"\"
\"\\\" $(XOR,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\"428.5664\\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(<,??) \\\"\" \"\\\" $(RTOS,??) \\\"\"
\"\\\" $(!=,??) \\\"\" \"\\\"219\\\"\" \"\\\" $(-,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\"14\\\"\" \"\\\" $(*,??) \\\"\" \"\\\"\\\"\" \"\\\"0\\\"\" \"\\\" $(XOR,??) \\\"\"
\"\\\" $(NTH,??) \\\"\" \"\\\"39.55\\\"\" \"\\\" $(IF,??) \\\"\" \"\\\"-42.10134\\\"\" \"\\\"7\\\"\" \"\\\" $(+,??) \\\"\" \"\\\"-6.044E+08\\\"\" \"\\\" $(AND,??) \\\"\"
\"\\\" $(SUBSTR,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(OR,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\" $(-,??) \\\"\"
\"\\\"1\\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(<=,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(=,??) \\\"\" \"\\\" $(-,??) \\\"\"
\"\\\" $(+,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\"0\\\"\" \"\\\"-39.57\\\"\" \"\\\"0\\\"\" \"\\\" $(=,??) \\\"\" \"\\\" $(<=,??) \\\"\" \"\\\"1\\\"\" \"\\\"  $(SUBSTR,??)  \\\"\"
\"\\\" $(IF,??) \\\"\" \"\\\" $(/,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\"-4.166E-01\\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\"153\\\"\"
\"\\\"11.1\\\"\" \"\\\"0\\\"\" \"\\\"11\\\"\" \"\\\" $(*,??) \\\"\" \"\\\"11\\\"\" \"\\\" $(<,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\"1\\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\"12.394\\\"\"
\"\\\" $(+,??) \\\"\" \"\\\" $(OR,??) \\\"\" \"\\\"6\\\"\" \"\\\" $(FIX,??) \\\"\" \"\\\"A B\\\"\" \"\\\"28\\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(OR,??) \\\"\"
\"\\\" $(OR,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\" $(OR,??) \\\"\" \"\\\" $(*,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\" $(<=,??) \\\"\"
\"\\\"-712.2168\\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(<=,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(>=,??) \\\"\" \"\\\" $(INDEX,??) \\\"\"
\"\\\"-44.513\\\"\" \"\\\" $(/,??) \\\"\" \"\\\"34\\\"\" \"\\\" $(>=,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(!=,??) \\\"\" \"\\\" $(-,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\"
\"\\\" $(/,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(=,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\"  $(!=,??)  \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(RTOS,??) \\\"\"
\"\\\"0\\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(<=,??) \\\"\" \"\\\" $(NOSUCH)?? \\\"\" nil \"\\\" $(/,??) \\\"\" \"\\\"\\\"\" \"\\\" $(AND,??) \\\"\"
\"\\\" $(<,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(>=,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\"-1416.05\\\"\" \"\\\" $(XOR,??) \\\"\" \"\\\" $(!=,??) \\\"\"
\"\\\" $(=,??) \\\"\"")
    (%random-texts-give :bricscad-v25 setup calls
                    "\"\\\"\\\"\" \"\\\" $(XOR,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"ABC\\\"\" \"\\\" $(RTOS,??) \\\"\"
\"\\\" $(<=,??) \\\"\" \"\\\"-21.5\\\"\" \"\\\" $(<=,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(NOSUCH)?? \\\"\"
\"\\\"A B\\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(EVAL,??) \\\"\" \"\\\"13\\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\" $(AND,??) \\\"\" \"\\\" $(EVAL,??) \\\"\"
\"\\\" $(UPPER,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\"ABC\\\"\" \"\\\"1\\\"\" \"\\\" $(NOSUCH)?? \\\"\"
\"\\\"19\\\"\" \"\\\" $(IF,??) \\\"\" \"\\\"0\\\"\" \"\\\"18\\\"\" \"\\\" $(>=,??) \\\"\" \"\\\" $(AND,??) \\\"\" \"\\\"673.3\\\"\" \"\\\" $(!=,??) \\\"\" \"\\\"A B\\\"\"
\"\\\" $(INDEX,??) \\\"\" \"\\\" $(*,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\"16\\\"\" \"\\\" $(=,??) \\\"\" \"\\\" $(EVAL,??) \\\"\" \"\\\" $(INDEX,??) \\\"\"
\"\\\" $(EQ,??) \\\"\" \"\\\"16.4\\\"\" \"\\\"ABC\\\"\" \"\\\" $(XOR,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\"1\\\"\" \"\\\"0\\\"\" \"\\\"16\\\"\" \"\\\" $(STRLEN,??) \\\"\"
\"\\\" $(OR,??) \\\"\" \"\\\" $(UPPER,??) \\\"\" \"\\\"15\\\"\" \"\\\" $(>,??) \\\"\" \"\\\" $(EVAL,??) \\\"\" \"\\\"263\\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(<,??) \\\"\"
\"\\\" $(*,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(EQ,??) \\\"\" \"\\\" $(*,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\" $(*,??) \\\"\"
\"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(UPPER,??) \\\"\" \"\\\" $(!=,??) \\\"\" \"\\\" $(XOR,??) \\\"\" \"\\\"8.572E+12\\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\" $(=,??) \\\"\"
\"\\\"3\\\"\" \"\\\"-8.423E-08\\\"\" \"\\\"2.0000\\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(-,??) \\\"\" \"\\\"19\\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(IF,??) \\\"\"
\"\\\"5.349E-11\\\"\" \"\\\"12\\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\"144.0\\\"\" \"\\\" $(UPPER,??) \\\"\" \"\\\"5\\\"\" \"\\\"0\\\"\" \"\\\" $(<,??) \\\"\"
\"\\\" $(STRLEN,??) \\\"\" \"\\\" $(AND,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(AND,??) \\\"\" \"\\\"\\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\"969.1068\\\"\" \"\\\"10.9\\\"\"
\"\\\" $(INDEX,??) \\\"\" \"\\\" $(EQ,??) \\\"\" \"\\\" $(*,??) \\\"\" \"\\\" $(>,??) \\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\" $(>,??) \\\"\" \"\\\"0\\\"\" nil
\"\\\" $(+,??) \\\"\" \"\\\" $(NOSUCH)?? \\\"\" \"\\\" $(>=,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"-456.2803\\\"\" \"\\\" $(<,??) \\\"\" \"\\\" $(AND,??) \\\"\"
\"\\\" $(IF,??) \\\"\" \"\\\" $(NOSUCH)?? \\\"\" \"\\\" $(EVAL,??) \\\"\" \"\\\" $(>=,??) \\\"\" \"\\\" $(*,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\"
\"\\\" $(SUBSTR,??) \\\"\" \"\\\"-1870.2\\\"\" \"\\\" $(>,??) \\\"\" \"\\\"1.0000\\\"\" \"\\\"1\\\"\" \"\\\" $(IF,??) \\\"\" \"\\\"9.0000\\\"\" \"\\\" $(XOR,??) \\\"\"
\"\\\" $(OR,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"-1651.4215\\\"\" \"\\\"0\\\"\" nil \"\\\" $(OR,??) \\\"\" \"\\\"-258\\\"\" \"\\\" $(+,??) \\\"\"
\"\\\" $(>,??) \\\"\" \"\\\"2.5\\\"\" \"\\\" $(-,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\"-947.8\\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\"3\\\"\" \"\\\" $(NOSUCH)?? \\\"\" \"\\\"17\\\"\"
\"\\\" $(AND,??) \\\"\" \"\\\" $(EQ,??) \\\"\" \"\\\" $(<,??) \\\"\" \"\\\" $(*,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(STRLEN,??) \\\"\" \"\\\"0.15\\\"\"
\"\\\"-20.600\\\"\" \"\\\"-42.75\\\"\" \"\\\" $(GETVAR,??) \\\"\" \"\\\"1\\\"\" \"\\\" $(>,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"16.0000\\\"\" \"\\\" $(*,??) \\\"\"
\"\\\"4\\\"\" \"\\\"0\\\"\" \"\\\" $(STRLEN,??) \\\"\" \"\\\" $(NOSUCH)?? \\\"\" \"\\\" $(*,??) \\\"\" \"\\\"2\\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(!=,??) \\\"\"
\"\\\" $(-,??) \\\"\" \"\\\"1\\\"\" \"\\\"-230\\\"\" \"\\\"0.125\\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\"14\\\"\" \"\\\" $(ANGTOS,??) \\\"\"
\"\\\" $(EVAL,??) \\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\"63\\\"\" \"\\\"-36.936\\\"\" \"\\\" $(UPPER,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\"
\"\\\"0.0000\\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(EVAL,??) \\\"\" \"\\\" $(EQ,??) \\\"\" \"\\\" $(RTOS,??) \\\"\"
\"\\\" $(EQ,??) \\\"\" \"\\\" $(XOR,??) \\\"\" \"\\\" $(FIX,??) \\\"\" \"\\\" $(<,??) \\\"\" \"\\\"\\\"\" \"\\\" $(UPPER,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\"
\"\\\"-51.0000\\\"\" \"\\\" $(!=,??) \\\"\" \"\\\"8\\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"44\\\"\" \"\\\" $(/,??) \\\"\" \"\\\"19.0000\\\"\" \"\\\" $(XOR,??) \\\"\"
\"\\\" $(OR,??) \\\"\" \"\\\" $(UPPER,??) \\\"\" \"\\\" $(>,??) \\\"\" \"\\\" $(/,??) \\\"\" \"\\\" $(>=,??) \\\"\" \"\\\" $(>,??) \\\"\" \"\\\" $(<=,??) \\\"\"
\"\\\" $(-,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(>,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(>=,??) \\\"\" \"\\\"-245\\\"\"
\"\\\" $(+,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(OR,??) \\\"\" \"\\\"\\\"\" \"\\\" $(UPPER,??) \\\"\" \"\\\" $(XOR,??) \\\"\" \"\\\" $(IF,??) \\\"\"
\"\\\" $(RTOS,??) \\\"\" \"\\\"428.5664\\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(<,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(!=,??) \\\"\" \"\\\"219\\\"\"
\"\\\" $(IF,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(STRLEN,??) \\\"\" \"\\\" $(*,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(XOR,??) \\\"\"
\"\\\" $(NTH,??) \\\"\" \"\\\"39.55\\\"\" \"\\\" $(IF,??) \\\"\" \"\\\"-42.10134\\\"\" \"\\\"7\\\"\" \"\\\" $(+,??) \\\"\" \"\\\"-6.044E+08\\\"\" \"\\\" $(AND,??) \\\"\"
\"\\\" $(SUBSTR,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(EQ,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(OR,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(SUBSTR,??) \\\"\"
\"\\\" $(-,??) \\\"\" \"\\\"1\\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(<=,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(=,??) \\\"\"
\"\\\" $(-,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\"0\\\"\" \"\\\"-39.57\\\"\" \"\\\"0\\\"\" \"\\\" $(=,??) \\\"\" \"\\\" $(<=,??) \\\"\" \"\\\"1\\\"\"
\"\\\" $(EVAL,??) \\\"\" \"\\\" $(IF,??) \\\"\" \"\\\" $(/,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\"-4.166E-01\\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(RTOS,??) \\\"\"
nil \"\\\"11.1\\\"\" \"\\\"0\\\"\" \"\\\" $(STRLEN,??) \\\"\" \"\\\" $(*,??) \\\"\" \"\\\" $(STRLEN,??) \\\"\" \"\\\" $(UPPER,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\"1\\\"\"
\"\\\" $(NTH,??) \\\"\" \"\\\"12.394\\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(OR,??) \\\"\" \"\\\"6\\\"\" \"\\\" $(FIX,??) \\\"\" \"\\\"A B\\\"\" \"\\\" $(*,??) \\\"\"
\"\\\" $(NTH,??) \\\"\" \"\\\" $(OR,??) \\\"\" \"\\\" $(OR,??) \\\"\" \"\\\" $(SUBSTR,??) \\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\" $(OR,??) \\\"\" \"\\\" $(*,??) \\\"\"
\"\\\" $(SUBSTR,??) \\\"\" \"\\\" $(<=,??) \\\"\" \"\\\"-712.2168\\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(<=,??) \\\"\" \"\\\" $(NTH,??) \\\"\" \"\\\" $(IF,??) \\\"\"
\"\\\" $(>=,??) \\\"\" \"\\\" $(INDEX,??) \\\"\" \"\\\"-44.513\\\"\" \"\\\" $(/,??) \\\"\" \"\\\"34\\\"\" \"\\\" $(>=,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(!=,??) \\\"\"
\"\\\" $(-,??) \\\"\" \"\\\" $(ANGTOS,??) \\\"\" \"\\\" $(/,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(=,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(EVAL,??) \\\"\"
\"\\\" $(RTOS,??) \\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(+,??) \\\"\" \"\\\" $(<=,??) \\\"\" \"\\\" $(NOSUCH)?? \\\"\"
\"\\\" $(NTH,??) \\\"\" \"\\\" $(/,??) \\\"\" \"\\\"\\\"\" \"\\\" $(AND,??) \\\"\" \"\\\" $(<,??) \\\"\" \"\\\"0\\\"\" \"\\\" $(RTOS,??) \\\"\" \"\\\" $(>=,??) \\\"\"
\"\\\" $(+,??) \\\"\" \"\\\"-1416.05\\\"\" \"\\\" $(XOR,??) \\\"\" \"\\\" $(!=,??) \\\"\" \"\\\" $(=,??) \\\"\"")))
