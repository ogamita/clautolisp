;;;; probe-more-commands-20.lsp -- SCRIPT: expressions as answers, texts with spaces, a LISP command, nested, RSCRIPT. (2026-12-25)
;;;; CMDACTIVE has the bit 4 while a script runs: only 1 and 2 say that a command is open.
(vl-load-com)
(close (open okw-result-file "w"))
(defun mc-out (s / o) (setq o (open okw-result-file "a")) (write-line s o) (close o))
(defun mc-str (x) (vl-prin1-to-string x))
(mc-out (strcat "product " (mc-str (getvar "PRODUCT")) " " (mc-str (getvar "ACADVER"))))
(defun mc-atom (x) (cond ((= 'REAL (type x)) (/ (fix (+ (* 1000.0 x) (if (< x 0) -0.5 0.5))) 1000.0)) ((= 'ENAME (type x)) (if (cdr (assoc 0 (entget x))) (strcat "<" (cdr (assoc 0 (entget x))) ">") "<?>")) ((= 'PICKSET (type x)) (list 'set (sslength x))) (t x)))
(defun mc-rnd (x) (cond ((null x) nil) ((atom x) (mc-atom x)) (t (cons (mc-rnd (car x)) (mc-rnd (cdr x))))))
(defun mc-skip (l / in r) (foreach g l (cond ((and (= 102 (car g)) (/= "}" (cdr g))) (setq in T)) ((= 102 (car g)) (setq in nil)) (in nil) ((member (car g) '(-1 -2 5 330 340 100 67 410)) nil) (T (setq r (cons g r))))) (reverse r))
(defun mc-new (m / n l) (setq n (entnext m)) (while n (setq l (cons (mc-skip (entget n)) l)) (setq n (entnext n))) (reverse l))
(defun mc-show (name l) (mc-out (strcat name " => " (itoa (length l)))) (foreach x l (mc-out (strcat "   " (mc-str (mc-rnd x))))))
(defun mc-on () (/= 0 (logand 3 (getvar "CMDACTIVE"))))
(defun mc-has (n) (getcname (strcat "_" n)))
(defun mc-step (l / k) (setq mc-n nil) (command (car l)) (setq k 1) (foreach x (cdr l) (if (mc-on) (progn (command x) (setq k (1+ k))))) (setq mc-n (list k 'of (length l) (if (mc-on) 'open 'ended) (getvar "CMDNAMES"))) (while (mc-on) (command)))
(defun mc-run (name l show / m) (mc-out (strcat "? " name)) (if (mc-has (vl-string-left-trim "_." (car l))) (progn (setq m (entmakex '((0 . "POINT") (10 -500.0 -500.0 0.0)))) (mc-step l) (mc-out (strcat name " inputs " (mc-str mc-n))) (if show (mc-out (strcat name " => " (mc-str (mc-rnd (eval show))))) (mc-show name (mc-new m)))) (mc-out (strcat name " is not there"))))
(setq mc-os (getvar "OSMODE")) (setvar "OSMODE" 0)
(defun mc-ln (a b) (entmakex (list '(0 . "LINE") (cons 10 a) (cons 11 b))))
(defun at-def (p g v l) (entmakex (append (list '(0 . "ATTDEF") (cons 10 p) '(40 . 1.0) (cons 1 v) (cons 3 g) (cons 2 g) '(70 . 0)) l)))
(defun wr-scr (name l / f o) (setq f (strcat (getvar "TEMPPREFIX") name) o (open f "w")) (foreach x l (write-line x o)) (close o) f)
(defun en-t () (cdr (assoc 0 (entget (entlast)))))
(defun sc-n (/ e n) (setq n 0 e (entnext)) (while e (setq n (1+ n) e (entnext e))) n)
(defun c:MCX (/ s p) (setq s (getstring "x") p (getpoint "p")) (mc-out (strcat "MCX " (mc-str s) " " (mc-str p))) (princ))
(defun c:MCY (/ s) (setq s (getstring T "x")) (mc-out (strcat "MCY " (mc-str s))) (princ))
(setq mc-k 0)
(setq f2 (wr-scr "mc20b.scr" '("(setq mc-k (1+ mc-k))" "(mc-out (strcat \"second script, run \" (itoa mc-k)))" "(if (< mc-k 3) (command \"_.RSCRIPT\"))" "(mc-out (strcat \"second script, end \" (itoa mc-k)))")))
(setq f1 (wr-scr "mc20a.scr" (list
 "(mc-out (strcat \"answers by expressions\"))"
 "_.LINE" "(list 0 0)" "(list 5 0)" "" "(mc-out (strcat \"  1 \" (en-t) \" \" (mc-str (cdr (assoc 11 (entget (entlast)))))))"
 "_.CIRCLE (list 1 1) (+ 1 2)" "(mc-out (strcat \"  2 \" (en-t) \" \" (mc-str (cdr (assoc 40 (entget (entlast)))))))"
 "_.-TEXT 0,0 1 0 hello big world" "(mc-out (strcat \"  3 \" (en-t) \" \" (mc-str (cdr (assoc 1 (entget (entlast)))))))"
 "MCX" "abc" "7,8" "(mc-out \"  4\")"
 "MCX def 9,10" "(mc-out \"  5\")"
 "MCY" "two words" "(mc-out \"  6\")"
 "_.POINT 3,3 ; not a comment?" "(mc-out (strcat \"  7 \" (en-t) \" \" (mc-str (getvar \"CMDNAMES\"))))"
 "(setq a 5" "      b 6)" "(mc-out (strcat \"  8 \" (mc-str (list a b))))"
 "(mc-out \"  10 before\") (mc-out \"  10 second on the line\")"
 "(mc-out \"nested\")" "_.SCRIPT" f2 "(mc-out \"after the nested one\")")))
(mc-out "before SCRIPT")
(command "_.SCRIPT" f1)
(mc-out (strcat "after SCRIPT, CMDACTIVE " (itoa (getvar "CMDACTIVE"))))
(setvar "OSMODE" mc-os)
(mc-out "end")
