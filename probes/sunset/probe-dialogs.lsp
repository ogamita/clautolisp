;; probe-dialogs.lsp -- the functions of dialogs between NEW_DIALOG and START_DIALOG, with odd arguments too (2027-01-02)
(vl-load-com)
(close (open okw-result-file "w"))
(defun ms-out (mso-s / mso-f) (setq mso-f (open okw-result-file "a")) (write-line mso-s mso-f) (close mso-f))
(defun ms-p (msp-x / msp-s) (cond ((null msp-x) "nil") ((= 'REAL (type msp-x)) (rtos msp-x 2 2)) ((= 'ENAME (type msp-x)) (strcat "<" (cdr (assoc 0 (entget msp-x))) ">")) ((= 'PICKSET (type msp-x)) (strcat "<set of " (itoa (sslength msp-x)) ">"))
  ((= 'LIST (type msp-x)) (setq msp-s "(") (while (and msp-x (listp msp-x)) (setq msp-s (strcat msp-s (ms-p (car msp-x)) " ") msp-x (cdr msp-x))) (if msp-x (strcat msp-s ". " (ms-p msp-x) ")") (strcat msp-s ")")))
  (T (vl-prin1-to-string msp-x))))
(setq ms-app (vlax-get-acad-object) ms-doc (vla-get-activedocument ms-app)
      ms-dir (vl-string-right-trim "/\\" (vl-filename-directory okw-result-file)))
(setq ms-old (mapcar '(lambda (ms-v) (cons ms-v (getvar ms-v))) '("OSMODE" "CMDECHO" "DIMZIN")))
(setvar "CMDECHO" 0) (setvar "OSMODE" 0) (setvar "DIMZIN" 0)
(ms-out (strcat "product " (vl-prin1-to-string (getvar "PRODUCT"))))
;; the dialog
(setq ms-dcl (strcat ms-dir "/clal.dcl") ms-f (open ms-dcl "w"))
(foreach ms-l '("clal : dialog { label = \"CLAL probe\"; value = \"\"; initial_focus = \"ed\";"
  " : edit_box { key = \"ed\"; label = \"Edit\"; value = \"one\"; edit_limit = 10; edit_width = 12; }"
  " : toggle { key = \"tg\"; label = \"Toggle\"; value = \"1\"; }"
  " : popup_list { key = \"pl\"; label = \"Popup\"; list = \"p0\\np1\\np2\"; value = \"1\"; }"
  " : list_box { key = \"lb\"; label = \"List\"; list = \"l0\\nl1\\nl2\"; height = 5; multiple_select = true; }"
  " : radio_row { key = \"rr\"; : radio_button { key = \"r1\"; label = \"R1\"; value = \"1\"; } : radio_button { key = \"r2\"; label = \"R2\"; } }"
  " : slider { key = \"sl\"; min_value = 0; max_value = 100; value = \"40\"; small_increment = 1; big_increment = 10; }"
  " : image { key = \"im\"; width = 10; aspect_ratio = 0.5; color = 1; }"
  " : image_button { key = \"ib\"; width = 10; aspect_ratio = 0.5; color = 2; }"
  " : text { key = \"tx\"; label = \"Text\"; value = \"val\"; width = 20; }"
  " : button { key = \"bt\"; label = \"Push\"; }"
  " errtile; ok_cancel; }") (write-line ms-l ms-f))
(close ms-f)
(setq ms-n 0)
(defun ms-say (mss-form / mss-r) (setq mss-r (vl-catch-all-apply 'eval (list mss-form)))
  (ms-out (strcat (itoa (setq ms-n (1+ ms-n))) " " (vl-prin1-to-string mss-form) " -> " (if (vl-catch-all-error-p mss-r) "E" (ms-p mss-r)))))
(setq ms-id (vl-catch-all-apply 'load_dialog (list ms-dcl)))
(ms-out (strcat "load_dialog -> " (if (and (numberp ms-id) (< 0 ms-id)) "a number" "nothing")))
(defun ms-new () (setq ms-open (vl-catch-all-apply 'new_dialog (list "clal" ms-id))) (if (vl-catch-all-error-p ms-open) (setq ms-open nil)) ms-open)
(setq ms-keys '("ed" "tg" "pl" "lb" "rr" "r1" "r2" "sl" "im" "ib" "tx" "bt" "error" "accept" "cancel" "none" ""))
(setq ms-before (quote (progn
  (foreach ms-k ms-keys (ms-say (list 'get_tile ms-k)))
  (foreach ms-k ms-keys (foreach ms-a '("value" "label" "key" "nosuch") (ms-say (list 'get_attr ms-k ms-a))))
  (foreach ms-x '(("ed" "two") ("ed" "a text of more than ten") ("ed" 5) ("ed" 2.5) ("ed" nil) ("tg" "0") ("tg" "1") ("tg" "5") ("tg" "a") ("tg" 1) ("pl" "2") ("pl" "9") ("pl" "-1") ("pl" "") ("pl" "a") ("lb" "0 2") ("lb" "") ("lb" "1") ("lb" "7")
      ("rr" "r2") ("rr" "none") ("r1" "1") ("r2" "1") ("r2" "0") ("sl" "55") ("sl" "500") ("sl" "-5") ("sl" "a") ("tx" "other") ("tx" "") ("bt" "x") ("error" "told") ("none" "x") ("" "x") (5 "x"))
    (ms-say (cons 'set_tile ms-x)) (if (= 'STR (type (car ms-x))) (ms-say (list 'get_tile (car ms-x)))))
  (foreach ms-x '(("ed" 1) ("ed" 0) ("ed" 2) ("ed" 3) ("im" 4) ("ed" 5) ("ed" 9) ("ed" -1) ("ed" 1.5) ("ed" "1") ("ed" nil) ("none" 1)) (ms-say (cons 'mode_tile ms-x)))
  (ms-say '(set_tile "pl" "0"))
  (foreach ms-x '(("pl") ("pl" 2) ("pl" 1 1) ("pl" 3) ("none") ("ed") ("pl" 1 99))
    (ms-say (cons 'start_list ms-x)) (ms-say '(add_list "n1")) (ms-say '(add_list 5)) (ms-say '(end_list)) (ms-say '(get_tile "pl")) (ms-say '(progn (set_tile "pl" "4") (get_tile "pl"))))
  (ms-say '(add_list "late")) (ms-say '(end_list))
  (foreach ms-x '(("bt" "(setq a 1)") ("none" "(setq a 1)") ("bt" 5) ("bt" nil) ("bt" "") ("bt" "(")) (ms-say (cons 'action_tile ms-x)))
  (foreach ms-x '(("bt" "data") ("none" "data") ("bt" 5) ("bt" nil)) (ms-say (cons 'client_data_tile ms-x)))
  (ms-say '(< 0 (dimx_tile "im"))) (ms-say '(< 0 (dimy_tile "im"))) (ms-say '(dimx_tile "none")) (ms-say '(< 0 (dimx_tile "ed")))
  (foreach ms-k '("im" "ib" "ed" "none") (ms-say (list 'start_image ms-k)) (ms-say '(fill_image 0 0 5 5 1)) (ms-say '(vector_image 0 0 5 5 2)) (ms-say '(fill_image 0 0 5 5 999)) (ms-say '(end_image)))
  (ms-say '(fill_image 0 0 5 5 1)) (ms-say '(vector_image 0 0 5 5 2)) (ms-say '(end_image)) (ms-say '(slide_image 0 0 5 5 "no-such")))))
(ms-out (strcat "new_dialog -> " (ms-p (ms-new))))
(if ms-open (progn (eval ms-before) (ms-say '(done_dialog)) (ms-say '(term_dialog))))
(if (numberp ms-id) (ms-say '(unload_dialog ms-id)))
(foreach ms-v ms-old (setvar (car ms-v) (cdr ms-v)))
(ms-out "END")
(princ)
