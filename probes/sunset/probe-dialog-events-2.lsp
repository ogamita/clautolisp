;; probe-dialog-events-2.lsp -- clicks in the lists, the slider and the edit box of a dialog: mouse.ahk, run by ahk.exe (any interpreter of AutoHotkey v2
;; scripts), both beside the file of the results, presses them in the dialog of this probe alone (2027-01-02)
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
(ms-out (strcat "window " (if (vl-catch-all-error-p (setq ms-h (vl-catch-all-apply 'vla-get-hwnd (list ms-doc)))) "E" "a number")))
(defun ms-ask (msa-lines / msa-f) (setq msa-f (open (strcat ms-dir "/ask.new") "w")) (foreach msa-l msa-lines (write-line msa-l msa-f)) (close msa-f) (vl-file-rename (strcat ms-dir "/ask.new") (strcat ms-dir "/ask.txt")))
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
  " errtile; ok_cancel; }" "inner : dialog { label = \"CLAL inner\"; : text { value = \"inside\"; } ok_cancel; }") (write-line ms-l ms-f))
(close ms-f)
(setq ms-n 0 ms-v25 (= "BricsCAD" (getvar "PRODUCT")) ms-list (if ms-v25 "GridWindow" "ListBox"))
(defun ms-on (mso-o mso-f mso-x mso-y) (strcat mso-o " 1 " mso-f " " (itoa mso-x) " " (itoa mso-y)))
(defun ms-say (mss-form / mss-r) (setq mss-r (vl-catch-all-apply 'eval (list mss-form)))
  (ms-out (strcat (itoa (setq ms-n (1+ ms-n))) " " (vl-prin1-to-string mss-form) " -> " (if (vl-catch-all-error-p mss-r) "E" (ms-p mss-r)))))
(setq ms-id (vl-catch-all-apply 'load_dialog (list ms-dcl)))
(ms-out (strcat "load_dialog -> " (if (and (numberp ms-id) (< 0 ms-id)) "a number" "nothing")))
(defun ms-new () (setq ms-open (vl-catch-all-apply 'new_dialog (list "clal" ms-id))) (if (vl-catch-all-error-p ms-open) (setq ms-open nil)) ms-open)
;; the events
(defun ms-try (mst-name mst-lines mst-set / mst-r)
  (setq ms-log nil)
  (if (ms-new)
    (progn (foreach ms-x mst-set (eval ms-x))
      (ms-ask (append '("wait 900") mst-lines '("guard 4000")))
      (setq mst-r (vl-catch-all-apply 'start_dialog nil))
      (ms-out (strcat (itoa (setq ms-n (1+ ms-n))) " " mst-name " -> " (if (vl-catch-all-error-p mst-r) "E" (ms-p mst-r)) " " (ms-p (reverse ms-log)))))
    (ms-out (strcat mst-name " -> no dialog"))) (vl-cmdf "_.DELAY" 400))
(defun ms-note ( / ) (setq ms-log (cons (list $key $value $reason) ms-log)))
(if (numberp ms-h)
  (progn
    (startapp (strcat "\"" ms-dir "/ahk.exe\" /ErrorStdOut \"" ms-dir "/mouse.ahk\" \"" ms-dir "\" " (itoa (fix ms-h))))
    (setq ms-i 0) (while (and (< ms-i 20) (not (findfile (strcat ms-dir "/mouse.log")))) (setq ms-i (1+ ms-i)) (vl-cmdf "_.DELAY" 500))
    (ms-out (strcat "driver " (if (findfile (strcat ms-dir "/mouse.log")) "runs" "does not run")))
    (if (findfile (strcat ms-dir "/mouse.log"))
      (progn
        (ms-try "a click in the list" (list "dialog 1" (ms-on "on" ms-list 20 30) "wait 500" "press 1 OK") '((action_tile "lb" "(ms-note)") (action_tile "accept" "(ms-note) (done_dialog 1)")))
        (ms-try "two clicks in the list" (list (ms-on "on" ms-list 20 10) "wait 500" (ms-on "on" ms-list 20 30) "wait 500" "press 1 OK") '((action_tile "lb" "(ms-note)") (action_tile "accept" "(ms-note) (done_dialog 1)")))
        (ms-try "a double click in the list" (list (ms-on "twice" ms-list 20 30) "wait 500" "press 1 OK") '((action_tile "lb" "(ms-note)") (action_tile "accept" "(ms-note) (done_dialog 1)")))
        (ms-try "a click on the slider, right" (list (ms-on "on" "ScrollBar" 250 10) "wait 500" "press 1 OK") '((action_tile "sl" "(ms-note)") (action_tile "accept" "(ms-note) (done_dialog 1)")))
        (ms-try "a click on its arrow" (list (ms-on "on" "ScrollBar" 5 10) "wait 500" "press 1 OK") '((action_tile "sl" "(ms-note)") (action_tile "accept" "(ms-note) (done_dialog 1)")))
        (ms-try "text put in the edit box" (list "text 1 changed" "wait 300" "press 1 OK") '((action_tile "ed" "(ms-note)") (action_tile "accept" "(ms-note) (done_dialog 1)")))
        (ms-try "a key in the edit box, TAB" (list "on 1 Edit 5 5" "wait 200" "dchar 1 88" "wait 200" "dkey 1 9" "wait 500" "press 1 OK") '((action_tile "ed" "(ms-note)") (action_tile "accept" "(ms-note) (done_dialog 1)")))
        (ms-try "a key in the edit box, RETURN" (list "on 1 Edit 5 5" "wait 200" "dchar 1 88" "wait 200" "dkey 1 13" "wait 500" "press 1 OK") '((action_tile "ed" "(ms-note)") (action_tile "accept" "(ms-note) (done_dialog 1)")))
        (ms-try "a click on the image button" (list (if ms-v25 "on 1 panel 400 400" "on 1 adesk_img0000 20 10") "wait 500" "press 1 OK") '((action_tile "ib" "(ms-note)") (action_tile "accept" "(ms-note) (done_dialog 1)")))
        (ms-try "done_dialog within an action" (list "press 1 Push" "wait 500") '((action_tile "bt" "(setq ms-where (done_dialog 7)) (ms-note)")))
        (ms-try "get_tile within an action" (list "press 1 Toggle" "wait 500" "press 1 OK") '((action_tile "tg" "(setq ms-log (cons (list (get_tile \"tg\") (get_tile \"rr\")) ms-log))")))
        (ms-try "a dialog in an action" (list "press 1 Push" "wait 1500" "press 1 Cancel" "press 1 Annuler" "wait 900" "press 1 OK") '((action_tile "bt" "(ms-note) (setq ms-log (cons (new_dialog \"inner\" ms-id) ms-log)) (setq ms-log (cons (start_dialog) ms-log))"))))))
  nil)
(if (numberp ms-id) (ms-say '(unload_dialog ms-id)))
(close (open (strcat ms-dir "/mouse-end.txt") "w"))
(foreach ms-v ms-old (setvar (car ms-v) (cdr ms-v)))
(ms-out "END")
(princ)
