;;;; clip-attach-tests.lisp -- CLIP, -ATTACH, and INSERTALIGNED and DMREVOLVE of BricsCAD (probe-more-commands-35.lsp to -37.lsp,
;;;; 2026-12-28).

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(defparameter +aligned+
  "(setvar \"CMDECHO\" 0) (setvar \"OSMODE\" 0)
(defun ro (x) (cond ((= 'real (type x)) (/ (fix (+ (* 100.0 x) (if (< x 0) -0.5 0.5))) 100.0)) ((listp x) (mapcar 'ro x)) (T x)))
(defun li (a b c d) (entmakex (list '(0 . \"LINE\") (list 10 a b 0.0) (list 11 c d 0.0))))
(entmake '((0 . \"BLOCK\") (2 . \"BA\") (70 . 0) (10 0.0 0.0 0.0))) (entmake '((0 . \"LINE\") (10 0.0 0.0 0.0) (11 1.0 1.0 0.0))) (entmake '((0 . \"ENDBLK\")))
(defun ins (e) (mapcar '(lambda (k) (ro (cdr (assoc k (entget e))))) '(10 41 42 43 50)))
(defun all (/ q i l) (setq q (ssget \"_X\" '((0 . \"INSERT\"))) i 0) (if q (repeat (sslength q) (setq l (cons (ins (ssname q i)) l) i (1+ i)))) (reverse l))
")

(test insertaligned
  (loop for (source value)
          in '(;; along a line, open to the side of the point
               ("(li 0.0 0.0 10.0 5.0) (command \"_.INSERTALIGNED\" \"BA\" '(2.0 1.0 0.0) '(2.0 5.0 0.0)) (all)" "(((2.0 1.0 0.0) 1.0 1.0 1.0 0.46))")
               ("(li 0.0 0.0 10.0 5.0) (command \"_.INSERTALIGNED\" \"BA\" '(2.0 1.0 0.0) '(2.0 -5.0 0.0)) (all)" "(((2.0 1.0 0.0) -1.0 -1.0 1.0 0.46))")
               ("(li 0.0 0.0 10.0 5.0) (command \"_.INSERTALIGNED\" \"BA\" '(2.0 1.0 0.0) '(9.0 1.0 0.0)) (all)" "(((2.0 1.0 0.0) 1.0 -1.0 1.0 0.46))")
               ("(li 10.0 5.0 0.0 0.0) (command \"_.INSERTALIGNED\" \"BA\" '(2.0 1.0 0.0) '(-5.0 1.0 0.0)) (all)" "(((2.0 1.0 0.0) -1.0 1.0 1.0 0.46))")
               ("(li 3.0 8.0 3.0 0.0) (command \"_.INSERTALIGNED\" \"BA\" '(3.0 2.0 0.0) '(0.0 5.0 0.0)) (all)" "(((3.0 2.0 0.0) 1.0 1.0 1.0 1.57))")
               ("(entmake '((0 . \"CIRCLE\") (10 0.0 0.0 0.0) (40 . 5.0))) (command \"_.INSERTALIGNED\" \"BA\" '(3.0 4.0 0.0) '(9.0 9.0 0.0)) (all)" "(((3.0 4.0 0.0) 1.0 1.0 1.0 5.64))")
               ;; on nothing; with scales
               ("(command \"_.INSERTALIGNED\" \"BA\" '(2.0 20.0 0.0) '(4.0 2.0 0.0)) (all)" "(((2.0 20.0 0.0) 1.0 -1.0 1.0 0.0))")
               ("(command \"_.INSERTALIGNED\" \"BA\" \"_X\" 2.0 '(2.0 1.0 0.0) \"\") (all)" "(((2.0 1.0 0.0) 2.0 1.0 1.0 0.0))")
               ("(li 0.0 0.0 10.0 5.0) (command \"_.INSERTALIGNED\" \"BA\" \"_S\" 2.0 '(2.0 1.0 0.0) '(2.0 5.0 0.0)) (all)" "(((2.0 1.0 0.0) 2.0 2.0 2.0 0.46))")
               ;; several: those away from a curve as the one before
               ("(li 0.0 0.0 10.0 5.0) (command \"_.INSERTALIGNED\" \"BA\" \"_M\" '(2.0 1.0 0.0) '(2.0 5.0 0.0) '(4.0 2.0 0.0) '(2.0 -5.0 0.0) \"\") (list (logand 3 (getvar \"CMDACTIVE\")) (mapcar 'last (all)) (length (all)))"
                "(0 (0.46 0.46 0.46) 3)")
               ;; RETURN is refused for a point, and on a curve for the side
               ("(li 0.0 0.0 10.0 5.0) (command \"_.INSERTALIGNED\" \"BA\" \"\" '(2.0 1.0 0.0) \"\") (list (logand 3 (getvar \"CMDACTIVE\")) (progn (command) (length (all))))" "(1 0)"))
        do (loop for dialect in '(:bricscad-v25 :bricscad-v27)
                 for result = (%dialect-print dialect (concatenate 'string +aligned+ source))
                 do (is (equal value result) "~A under ~A: ~A, not ~A" source dialect result value))))

(test dmrevolve-takes-an-object-for-the-axis
  (%direct-gives
   '(;; the side that is picked goes down, the line up, from whichever end
     ("(setq a (sq)) (command \"_.DMREVOLVE\" a \"\" '(0.0 1.5 0.0) 90.0) (cdr (vb))" "((0.0 0.0 0.0) (4.0 3.0 4.0))")
     ("(li 0.0 -9.0 0.0 -5.0) (setq a (sq)) (command \"_.DMREVOLVE\" a \"\" '(0.0 -8.0 0.0) 90.0) (cdr (vb))" "((0.0 0.0 -4.0) (4.0 3.0 0.0))")
     ("(li 0.0 -9.0 0.0 -5.0) (setq a (sq)) (command \"_.DMREVOLVE\" a \"\" '(0.0 -5.5 0.0) 90.0) (cdr (vb))" "((0.0 0.0 -4.0) (4.0 3.0 0.0))")
     ("(setq a (sq)) (command \"_.DMREVOLVE\" a \"\" \"_Y\" 90.0) (cdr (vb))" "((0.0 0.0 -4.0) (4.0 3.0 0.0))")
     ("(setq a (sq)) (command \"_.DMREVOLVE\" a \"\" \"_2\" '(0.0 -5.0 0.0) '(0.0 -4.0 0.0) 90.0) (cdr (vb))" "((0.0 0.0 -4.0) (4.0 3.0 0.0))")
     ;; points on nothing
     ("(setq a (sq)) (command \"_.DMREVOLVE\" a \"\" '(0.0 -5.0 0.0) '(0.0 -4.0 0.0) 90.0) (command) (cdr (assoc 0 (entget (entlast))))" "\"LWPOLYLINE\""))
   '(:bricscad-v25 :bricscad-v27)))

(test dmrevolve-and-insertaligned-are-of-bricscad
  (dolist (name '("DMREVOLVE" "INSERTALIGNED"))
    (is (equal "nil" (%dialect-print :autocad-2022 (format nil "(getcname \"~A\")" name))))))

(test clip-goes-on-as-the-command-of-the-object
  (flet ((gives (preamble pairs directory)
           (loop for (clip own dialects) in pairs
                 do (dolist (dialect dialects)
                      (flet ((result (source) (%activex-print dialect (concatenate 'string +property-objects+
                                                                                   (%image-source (concatenate 'string preamble source) dialect directory)))))
                        (let ((got (result clip)))
                          (is (not (member got '("" "nil" "ERR") :test #'string-equal)) "~A: ~A" dialect got)
                          (is (equal (result own) got) "~A: ~A, and ~A" dialect clip own)))))))
    (%call-with-image-files
     (lambda (directory)
       ;; a line is refused, and another object asked for
       (gives +image-preamble+
              '(("(setq l (entmakex '((0 . \"LINE\") (10 0.0 -9.0 0.0) (11 1.0 -9.0 0.0)))) (command \"_.CLIP\" l i \"_N\" \"_R\" '(1.0 2.0) '(1.05 2.04)) (sel i '(70 280 71 91 14))"
                 "(command \"_.IMAGECLIP\" i \"_N\" \"_R\" '(1.0 2.0) '(1.05 2.04)) (sel i '(70 280 71 91 14))" (:autocad-2022 :bricscad-v27)))
              directory)
       (gives +clip-preamble+
              '(("(command \"_.CLIP\" b \"_N\" \"_R\" '(9.0 4.0) '(6.0 1.0)) (fi b)" "(command \"_.XCLIP\" b \"\" \"_N\" \"_R\" '(9.0 4.0) '(6.0 1.0)) (fi b)" (:bricscad-v27))
                ("(command \"_.CLIP\" b b \"\" \"_N\" \"_R\" '(9.0 4.0) '(6.0 1.0)) (fi b)" "(command \"_.XCLIP\" b \"\" \"_N\" \"_R\" '(9.0 4.0) '(6.0 1.0)) (fi b)" (:autocad-2022)))
              directory)))))

(test attach-by-the-type-of-the-file
  (%call-with-image-files
   (lambda (directory)
     (flet ((result (dialect source)
              (%activex-print dialect (concatenate 'string +property-objects+
                                                   (%image-source (concatenate 'string +image-preamble+ source) dialect directory)))))
       (dolist (dialect '(:autocad-2022 :bricscad-v27))
         (is (equal (result dialect "(at fa '(9.0 0.0) 2.0 30.0) (im)")
                    (result dialect "(command \"_.-ATTACH\" fa '(9.0 0.0) 2.0 30.0) (setq i (entlast)) (im)")))
         ;; a drawing: Overlay, RETURN; nothing without a point
         (let ((make "(setq f (vl-filename-mktemp \"clat\" nil \".dxf\") nm (vl-filename-base f)) (command \"_.DXFOUT\" f \"\") (while (/= 0 (logand 3 (getvar \"CMDACTIVE\"))) (command \"\")) "))
           (is (equal "(44 (1.0 1.0 0.0))"
                      (result dialect (concatenate 'string make "(command \"_.-ATTACH\" f \"_O\" '(1.0 1.0 0.0) 1.0 1.0 0.0) (setq r (list (logand 44 (cdr (assoc 70 (tblsearch \"BLOCK\" nm)))) (cdr (assoc 10 (entget (entlast)))))) (vl-file-delete f) r"))))
           (is (equal "36"
                      (result dialect (concatenate 'string make "(command \"_.-ATTACH\" f \"\" '(1.0 1.0 0.0) 1.0 1.0 0.0) (setq r (logand 44 (cdr (assoc 70 (tblsearch \"BLOCK\" nm))))) (vl-file-delete f) r"))))
           (is (string-equal "nil"
                      (result dialect (concatenate 'string make "(command \"_.-ATTACH\" f \"_A\") (command) (vl-file-delete f) (tblsearch \"BLOCK\" nm)"))))))
       ;; a file that is not there: AutoCAD asks again
       (is (equal "1" (result :autocad-2022 "(command \"_.-ATTACH\" \"nothere.png\") (logand 1 (getvar \"CMDACTIVE\"))")))
       (is (equal "0" (result :bricscad-v27 "(command \"_.-ATTACH\" \"nothere.png\") (logand 1 (getvar \"CMDACTIVE\"))")))
       ;; RETURN for the point of an image is 0,0 on AutoCAD alone
       (is (equal "2" (result :autocad-2022 "(command \"_.-ATTACH\" fa \"\" \"\" \"\") (nb)")))
       (is (equal "1" (result :bricscad-v27 "(command \"_.-ATTACH\" fa \"\" \"\" \"\") (command) (nb)")))))))
