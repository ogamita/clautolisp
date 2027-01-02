;;;; What the functions of dialogs answer in an open dialog, and what its buttons do: the answers of AutoCAD 2022 and
;;;; BricsCAD V25, 2027-01-02: probe-dialogs.lsp and probe-dialog-events.lsp.

(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

(test the-functions-of-dialogs-in-a-dialog
  (let ((program "(defun ms-p (msp-x / msp-s) (cond ((null msp-x) \"nil\") ((= 'REAL (type msp-x)) (rtos msp-x 2 2)) ((= 'ENAME (type msp-x)) (strcat \"<\" (cdr (assoc 0 (entget msp-x))) \">\")) ((= 'PICKSET (type msp-x)) (strcat \"<set of \" (itoa (sslength msp-x)) \">\"))
  ((= 'LIST (type msp-x)) (setq msp-s \"(\") (while (and msp-x (listp msp-x)) (setq msp-s (strcat msp-s (ms-p (car msp-x)) \" \") msp-x (cdr msp-x))) (if msp-x (strcat msp-s \". \" (ms-p msp-x) \")\") (strcat msp-s \")\")))
  (T (vl-prin1-to-string msp-x))))
(setvar \"DIMZIN\" 0)
(defun ms-out (og-s) (if (vl-string-search \" -> \" og-s) (og-out og-s)))
(setq ms-dcl (vl-filename-mktemp \"clal\" nil \".dcl\") ms-f (open ms-dcl \"w\"))
(foreach ms-l '(\"clal : dialog { label = \\\"CLAL probe\\\"; value = \\\"\\\"; initial_focus = \\\"ed\\\";\"
  \" : edit_box { key = \\\"ed\\\"; label = \\\"Edit\\\"; value = \\\"one\\\"; edit_limit = 10; edit_width = 12; }\"
  \" : toggle { key = \\\"tg\\\"; label = \\\"Toggle\\\"; value = \\\"1\\\"; }\"
  \" : popup_list { key = \\\"pl\\\"; label = \\\"Popup\\\"; list = \\\"p0\\\\np1\\\\np2\\\"; value = \\\"1\\\"; }\"
  \" : list_box { key = \\\"lb\\\"; label = \\\"List\\\"; list = \\\"l0\\\\nl1\\\\nl2\\\"; height = 5; multiple_select = true; }\"
  \" : radio_row { key = \\\"rr\\\"; : radio_button { key = \\\"r1\\\"; label = \\\"R1\\\"; value = \\\"1\\\"; } : radio_button { key = \\\"r2\\\"; label = \\\"R2\\\"; } }\"
  \" : slider { key = \\\"sl\\\"; min_value = 0; max_value = 100; value = \\\"40\\\"; small_increment = 1; big_increment = 10; }\"
  \" : image { key = \\\"im\\\"; width = 10; aspect_ratio = 0.5; color = 1; }\"
  \" : image_button { key = \\\"ib\\\"; width = 10; aspect_ratio = 0.5; color = 2; }\"
  \" : text { key = \\\"tx\\\"; label = \\\"Text\\\"; value = \\\"val\\\"; width = 20; }\"
  \" : button { key = \\\"bt\\\"; label = \\\"Push\\\"; }\"
  \" errtile; ok_cancel; }\") (write-line ms-l ms-f))
(close ms-f)
(setq ms-n 0)
(defun ms-say (mss-form / mss-r) (setq mss-r (vl-catch-all-apply 'eval (list mss-form)))
  (ms-out (strcat (itoa (setq ms-n (1+ ms-n))) \" \" (vl-prin1-to-string mss-form) \" -> \" (if (vl-catch-all-error-p mss-r) \"E\" (ms-p mss-r)))))
(setq ms-id (vl-catch-all-apply 'load_dialog (list ms-dcl)))
(ms-out (strcat \"load_dialog -> \" (if (and (numberp ms-id) (< 0 ms-id)) \"a number\" \"nothing\")))
(defun ms-new () (setq ms-open (vl-catch-all-apply 'new_dialog (list \"clal\" ms-id))) (if (vl-catch-all-error-p ms-open) (setq ms-open nil)) ms-open)
(setq ms-keys '(\"ed\" \"tg\" \"pl\" \"lb\" \"rr\" \"r1\" \"r2\" \"sl\" \"im\" \"ib\" \"tx\" \"bt\" \"error\" \"accept\" \"cancel\" \"none\" \"\"))
(setq ms-before (quote (progn
  (foreach ms-k ms-keys (ms-say (list 'get_tile ms-k)))
  (foreach ms-k ms-keys (foreach ms-a '(\"value\" \"label\" \"key\" \"nosuch\") (ms-say (list 'get_attr ms-k ms-a))))
  (foreach ms-x '((\"ed\" \"two\") (\"ed\" \"a text of more than ten\") (\"ed\" 5) (\"ed\" 2.5) (\"ed\" nil) (\"tg\" \"0\") (\"tg\" \"1\") (\"tg\" \"5\") (\"tg\" \"a\") (\"tg\" 1) (\"pl\" \"2\") (\"pl\" \"9\") (\"pl\" \"-1\") (\"pl\" \"\") (\"pl\" \"a\") (\"lb\" \"0 2\") (\"lb\" \"\") (\"lb\" \"1\") (\"lb\" \"7\")
      (\"rr\" \"r2\") (\"rr\" \"none\") (\"r1\" \"1\") (\"r2\" \"1\") (\"r2\" \"0\") (\"sl\" \"55\") (\"sl\" \"500\") (\"sl\" \"-5\") (\"sl\" \"a\") (\"tx\" \"other\") (\"tx\" \"\") (\"bt\" \"x\") (\"error\" \"told\") (\"none\" \"x\") (\"\" \"x\") (5 \"x\"))
    (ms-say (cons 'set_tile ms-x)) (if (= 'STR (type (car ms-x))) (ms-say (list 'get_tile (car ms-x)))))
  (foreach ms-x '((\"ed\" 1) (\"ed\" 0) (\"ed\" 2) (\"ed\" 3) (\"im\" 4) (\"ed\" 5) (\"ed\" 9) (\"ed\" -1) (\"ed\" 1.5) (\"ed\" \"1\") (\"ed\" nil) (\"none\" 1)) (ms-say (cons 'mode_tile ms-x)))
  (ms-say '(set_tile \"pl\" \"0\"))
  (foreach ms-x '((\"pl\") (\"pl\" 2) (\"pl\" 1 1) (\"pl\" 3) (\"none\") (\"ed\") (\"pl\" 1 99))
    (ms-say (cons 'start_list ms-x)) (ms-say '(add_list \"n1\")) (ms-say '(add_list 5)) (ms-say '(end_list)) (ms-say '(get_tile \"pl\")) (ms-say '(progn (set_tile \"pl\" \"4\") (get_tile \"pl\"))))
  (ms-say '(add_list \"late\")) (ms-say '(end_list))
  (foreach ms-x '((\"bt\" \"(setq a 1)\") (\"none\" \"(setq a 1)\") (\"bt\" 5) (\"bt\" nil) (\"bt\" \"\") (\"bt\" \"(\")) (ms-say (cons 'action_tile ms-x)))
  (foreach ms-x '((\"bt\" \"data\") (\"none\" \"data\") (\"bt\" 5) (\"bt\" nil)) (ms-say (cons 'client_data_tile ms-x)))
  (ms-say '(< 0 (dimx_tile \"im\"))) (ms-say '(< 0 (dimy_tile \"im\"))) (ms-say '(dimx_tile \"none\")) (ms-say '(< 0 (dimx_tile \"ed\")))
  (foreach ms-k '(\"im\" \"ib\" \"ed\" \"none\") (ms-say (list 'start_image ms-k)) (ms-say '(fill_image 0 0 5 5 1)) (ms-say '(vector_image 0 0 5 5 2)) (ms-say '(fill_image 0 0 5 5 999)) (ms-say '(end_image)))
  (ms-say '(fill_image 0 0 5 5 1)) (ms-say '(vector_image 0 0 5 5 2)) (ms-say '(end_image)) (ms-say '(slide_image 0 0 5 5 \"no-such\")))))
(ms-out (strcat \"new_dialog -> \" (ms-p (ms-new))))
(if ms-open (progn (eval ms-before) (ms-say '(done_dialog)) (ms-say '(term_dialog))))
(if (numberp ms-id) (ms-say '(unload_dialog ms-id)))
(vl-file-delete ms-dcl)"))
    (%more-group-values-give :autocad-2022 program "\"load_dialog -> a number\" \"new_dialog -> T\" \"1 (GET_TILE \\\"ed\\\") -> \\\"one\\\"\"
\"2 (GET_TILE \\\"tg\\\") -> \\\"1\\\"\" \"3 (GET_TILE \\\"pl\\\") -> \\\"1\\\"\" \"4 (GET_TILE \\\"lb\\\") -> \\\"\\\"\"
\"5 (GET_TILE \\\"rr\\\") -> \\\"r1\\\"\" \"6 (GET_TILE \\\"r1\\\") -> \\\"1\\\"\" \"7 (GET_TILE \\\"r2\\\") -> \\\"0\\\"\"
\"8 (GET_TILE \\\"sl\\\") -> \\\"40\\\"\" \"9 (GET_TILE \\\"im\\\") -> nil\" \"10 (GET_TILE \\\"ib\\\") -> nil\"
\"11 (GET_TILE \\\"tx\\\") -> \\\"val\\\"\" \"12 (GET_TILE \\\"bt\\\") -> nil\" \"13 (GET_TILE \\\"error\\\") -> \\\"\\\"\"
\"14 (GET_TILE \\\"accept\\\") -> nil\" \"15 (GET_TILE \\\"cancel\\\") -> nil\" \"16 (GET_TILE \\\"none\\\") -> nil\"
\"17 (GET_TILE \\\"\\\") -> nil\" \"18 (GET_ATTR \\\"ed\\\" \\\"value\\\") -> \\\"one\\\"\"
\"19 (GET_ATTR \\\"ed\\\" \\\"label\\\") -> \\\"Edit\\\"\" \"20 (GET_ATTR \\\"ed\\\" \\\"key\\\") -> \\\"ed\\\"\"
\"21 (GET_ATTR \\\"ed\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"22 (GET_ATTR \\\"tg\\\" \\\"value\\\") -> \\\"1\\\"\"
\"23 (GET_ATTR \\\"tg\\\" \\\"label\\\") -> \\\"Toggle\\\"\" \"24 (GET_ATTR \\\"tg\\\" \\\"key\\\") -> \\\"tg\\\"\"
\"25 (GET_ATTR \\\"tg\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"26 (GET_ATTR \\\"pl\\\" \\\"value\\\") -> \\\"1\\\"\"
\"27 (GET_ATTR \\\"pl\\\" \\\"label\\\") -> \\\"Popup\\\"\" \"28 (GET_ATTR \\\"pl\\\" \\\"key\\\") -> \\\"pl\\\"\"
\"29 (GET_ATTR \\\"pl\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"30 (GET_ATTR \\\"lb\\\" \\\"value\\\") -> \\\"\\\"\"
\"31 (GET_ATTR \\\"lb\\\" \\\"label\\\") -> \\\"List\\\"\" \"32 (GET_ATTR \\\"lb\\\" \\\"key\\\") -> \\\"lb\\\"\"
\"33 (GET_ATTR \\\"lb\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"34 (GET_ATTR \\\"rr\\\" \\\"value\\\") -> \\\"\\\"\"
\"35 (GET_ATTR \\\"rr\\\" \\\"label\\\") -> \\\"\\\"\" \"36 (GET_ATTR \\\"rr\\\" \\\"key\\\") -> \\\"rr\\\"\"
\"37 (GET_ATTR \\\"rr\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"38 (GET_ATTR \\\"r1\\\" \\\"value\\\") -> \\\"1\\\"\"
\"39 (GET_ATTR \\\"r1\\\" \\\"label\\\") -> \\\"R1\\\"\" \"40 (GET_ATTR \\\"r1\\\" \\\"key\\\") -> \\\"r1\\\"\"
\"41 (GET_ATTR \\\"r1\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"42 (GET_ATTR \\\"r2\\\" \\\"value\\\") -> \\\"\\\"\"
\"43 (GET_ATTR \\\"r2\\\" \\\"label\\\") -> \\\"R2\\\"\" \"44 (GET_ATTR \\\"r2\\\" \\\"key\\\") -> \\\"r2\\\"\"
\"45 (GET_ATTR \\\"r2\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"46 (GET_ATTR \\\"sl\\\" \\\"value\\\") -> \\\"40\\\"\"
\"47 (GET_ATTR \\\"sl\\\" \\\"label\\\") -> \\\"\\\"\" \"48 (GET_ATTR \\\"sl\\\" \\\"key\\\") -> \\\"sl\\\"\"
\"49 (GET_ATTR \\\"sl\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"50 (GET_ATTR \\\"im\\\" \\\"value\\\") -> \\\"\\\"\"
\"51 (GET_ATTR \\\"im\\\" \\\"label\\\") -> \\\"\\\"\" \"52 (GET_ATTR \\\"im\\\" \\\"key\\\") -> \\\"im\\\"\"
\"53 (GET_ATTR \\\"im\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"54 (GET_ATTR \\\"ib\\\" \\\"value\\\") -> \\\"\\\"\"
\"55 (GET_ATTR \\\"ib\\\" \\\"label\\\") -> \\\"\\\"\" \"56 (GET_ATTR \\\"ib\\\" \\\"key\\\") -> \\\"ib\\\"\"
\"57 (GET_ATTR \\\"ib\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"58 (GET_ATTR \\\"tx\\\" \\\"value\\\") -> \\\"val\\\"\"
\"59 (GET_ATTR \\\"tx\\\" \\\"label\\\") -> \\\"Text\\\"\" \"60 (GET_ATTR \\\"tx\\\" \\\"key\\\") -> \\\"tx\\\"\"
\"61 (GET_ATTR \\\"tx\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"62 (GET_ATTR \\\"bt\\\" \\\"value\\\") -> \\\"\\\"\"
\"63 (GET_ATTR \\\"bt\\\" \\\"label\\\") -> \\\"Push\\\"\" \"64 (GET_ATTR \\\"bt\\\" \\\"key\\\") -> \\\"bt\\\"\"
\"65 (GET_ATTR \\\"bt\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"66 (GET_ATTR \\\"error\\\" \\\"value\\\") -> \\\"\\\"\"
\"67 (GET_ATTR \\\"error\\\" \\\"label\\\") -> \\\"\\\"\" \"68 (GET_ATTR \\\"error\\\" \\\"key\\\") -> \\\"error\\\"\"
\"69 (GET_ATTR \\\"error\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"70 (GET_ATTR \\\"accept\\\" \\\"value\\\") -> \\\"\\\"\"
\"72 (GET_ATTR \\\"accept\\\" \\\"key\\\") -> \\\"accept\\\"\" \"73 (GET_ATTR \\\"accept\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"74 (GET_ATTR \\\"cancel\\\" \\\"value\\\") -> \\\"\\\"\" \"76 (GET_ATTR \\\"cancel\\\" \\\"key\\\") -> \\\"cancel\\\"\"
\"77 (GET_ATTR \\\"cancel\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"78 (GET_ATTR \\\"none\\\" \\\"value\\\") -> \\\"\\\"\"
\"79 (GET_ATTR \\\"none\\\" \\\"label\\\") -> \\\"\\\"\" \"80 (GET_ATTR \\\"none\\\" \\\"key\\\") -> \\\"\\\"\"
\"81 (GET_ATTR \\\"none\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"82 (GET_ATTR \\\"\\\" \\\"value\\\") -> \\\"\\\"\"
\"83 (GET_ATTR \\\"\\\" \\\"label\\\") -> \\\"\\\"\" \"84 (GET_ATTR \\\"\\\" \\\"key\\\") -> \\\"\\\"\"
\"85 (GET_ATTR \\\"\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"86 (SET_TILE \\\"ed\\\" \\\"two\\\") -> \\\"two\\\"\"
\"87 (GET_TILE \\\"ed\\\") -> \\\"two\\\"\"
\"88 (SET_TILE \\\"ed\\\" \\\"a text of more than ten\\\") -> \\\"a text of more than ten\\\"\"
\"89 (GET_TILE \\\"ed\\\") -> \\\"a text of more than ten\\\"\" \"90 (SET_TILE \\\"ed\\\" 5) -> E\"
\"91 (GET_TILE \\\"ed\\\") -> \\\"a text of more than ten\\\"\" \"92 (SET_TILE \\\"ed\\\" 2.5) -> E\"
\"93 (GET_TILE \\\"ed\\\") -> \\\"a text of more than ten\\\"\" \"94 (SET_TILE \\\"ed\\\" nil) -> E\"
\"95 (GET_TILE \\\"ed\\\") -> \\\"a text of more than ten\\\"\" \"96 (SET_TILE \\\"tg\\\" \\\"0\\\") -> \\\"0\\\"\"
\"97 (GET_TILE \\\"tg\\\") -> \\\"0\\\"\" \"98 (SET_TILE \\\"tg\\\" \\\"1\\\") -> \\\"1\\\"\"
\"99 (GET_TILE \\\"tg\\\") -> \\\"1\\\"\" \"100 (SET_TILE \\\"tg\\\" \\\"5\\\") -> \\\"5\\\"\"
\"101 (GET_TILE \\\"tg\\\") -> \\\"5\\\"\" \"102 (SET_TILE \\\"tg\\\" \\\"a\\\") -> \\\"a\\\"\"
\"103 (GET_TILE \\\"tg\\\") -> \\\"0\\\"\" \"104 (SET_TILE \\\"tg\\\" 1) -> E\" \"105 (GET_TILE \\\"tg\\\") -> \\\"0\\\"\"
\"106 (SET_TILE \\\"pl\\\" \\\"2\\\") -> \\\"2\\\"\" \"107 (GET_TILE \\\"pl\\\") -> \\\"2\\\"\"
\"108 (SET_TILE \\\"pl\\\" \\\"9\\\") -> \\\"9\\\"\" \"109 (GET_TILE \\\"pl\\\") -> \\\"2\\\"\"
\"110 (SET_TILE \\\"pl\\\" \\\"-1\\\") -> \\\"-1\\\"\" \"111 (GET_TILE \\\"pl\\\") -> \\\"2\\\"\"
\"112 (SET_TILE \\\"pl\\\" \\\"\\\") -> \\\"\\\"\" \"113 (GET_TILE \\\"pl\\\") -> \\\"2\\\"\"
\"114 (SET_TILE \\\"pl\\\" \\\"a\\\") -> \\\"a\\\"\" \"115 (GET_TILE \\\"pl\\\") -> \\\"0\\\"\"
\"116 (SET_TILE \\\"lb\\\" \\\"0 2\\\") -> \\\"0 2\\\"\" \"117 (GET_TILE \\\"lb\\\") -> \\\"0 2\\\"\"
\"118 (SET_TILE \\\"lb\\\" \\\"\\\") -> \\\"\\\"\" \"119 (GET_TILE \\\"lb\\\") -> \\\"\\\"\"
\"120 (SET_TILE \\\"lb\\\" \\\"1\\\") -> \\\"1\\\"\" \"121 (GET_TILE \\\"lb\\\") -> \\\"1\\\"\"
\"122 (SET_TILE \\\"lb\\\" \\\"7\\\") -> \\\"7\\\"\" \"123 (GET_TILE \\\"lb\\\") -> \\\"1\\\"\"
\"124 (SET_TILE \\\"rr\\\" \\\"r2\\\") -> \\\"r2\\\"\" \"125 (GET_TILE \\\"rr\\\") -> \\\"r2\\\"\"
\"126 (SET_TILE \\\"rr\\\" \\\"none\\\") -> nil\" \"127 (GET_TILE \\\"rr\\\") -> \\\"r2\\\"\"
\"128 (SET_TILE \\\"r1\\\" \\\"1\\\") -> \\\"1\\\"\" \"129 (GET_TILE \\\"r1\\\") -> \\\"1\\\"\"
\"130 (SET_TILE \\\"r2\\\" \\\"1\\\") -> \\\"1\\\"\" \"131 (GET_TILE \\\"r2\\\") -> \\\"1\\\"\"
\"132 (SET_TILE \\\"r2\\\" \\\"0\\\") -> \\\"0\\\"\" \"133 (GET_TILE \\\"r2\\\") -> \\\"0\\\"\"
\"134 (SET_TILE \\\"sl\\\" \\\"55\\\") -> \\\"55\\\"\" \"135 (GET_TILE \\\"sl\\\") -> \\\"55\\\"\"
\"136 (SET_TILE \\\"sl\\\" \\\"500\\\") -> \\\"500\\\"\" \"137 (GET_TILE \\\"sl\\\") -> \\\"100\\\"\"
\"138 (SET_TILE \\\"sl\\\" \\\"-5\\\") -> \\\"-5\\\"\" \"139 (GET_TILE \\\"sl\\\") -> \\\"0\\\"\"
\"140 (SET_TILE \\\"sl\\\" \\\"a\\\") -> \\\"a\\\"\" \"141 (GET_TILE \\\"sl\\\") -> \\\"0\\\"\"
\"142 (SET_TILE \\\"tx\\\" \\\"other\\\") -> \\\"other\\\"\" \"143 (GET_TILE \\\"tx\\\") -> \\\"other\\\"\"
\"144 (SET_TILE \\\"tx\\\" \\\"\\\") -> \\\"\\\"\" \"145 (GET_TILE \\\"tx\\\") -> \\\"\\\"\"
\"146 (SET_TILE \\\"bt\\\" \\\"x\\\") -> \\\"x\\\"\" \"147 (GET_TILE \\\"bt\\\") -> nil\"
\"148 (SET_TILE \\\"error\\\" \\\"told\\\") -> \\\"told\\\"\" \"149 (GET_TILE \\\"error\\\") -> \\\"told\\\"\"
\"150 (SET_TILE \\\"none\\\" \\\"x\\\") -> nil\" \"151 (GET_TILE \\\"none\\\") -> nil\"
\"152 (SET_TILE \\\"\\\" \\\"x\\\") -> nil\" \"153 (GET_TILE \\\"\\\") -> nil\" \"154 (SET_TILE 5 \\\"x\\\") -> E\"
\"155 (MODE_TILE \\\"ed\\\" 1) -> nil\" \"156 (MODE_TILE \\\"ed\\\" 0) -> nil\" \"157 (MODE_TILE \\\"ed\\\" 2) -> nil\"
\"158 (MODE_TILE \\\"ed\\\" 3) -> nil\" \"159 (MODE_TILE \\\"im\\\" 4) -> nil\" \"160 (MODE_TILE \\\"ed\\\" 5) -> nil\"
\"161 (MODE_TILE \\\"ed\\\" 9) -> nil\" \"162 (MODE_TILE \\\"ed\\\" -1) -> nil\" \"163 (MODE_TILE \\\"ed\\\" 1.5) -> E\"
\"164 (MODE_TILE \\\"ed\\\" \\\"1\\\") -> E\" \"165 (MODE_TILE \\\"ed\\\" nil) -> E\"
\"166 (MODE_TILE \\\"none\\\" 1) -> nil\" \"167 (SET_TILE \\\"pl\\\" \\\"0\\\") -> \\\"0\\\"\"
\"168 (START_LIST \\\"pl\\\") -> \\\"pl\\\"\" \"169 (ADD_LIST \\\"n1\\\") -> \\\"n1\\\"\" \"170 (ADD_LIST 5) -> E\"
\"171 (END_LIST) -> nil\" \"172 (GET_TILE \\\"pl\\\") -> \\\"\\\"\"
\"173 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"\\\"\"
\"174 (START_LIST \\\"pl\\\" 2) -> \\\"pl\\\"\" \"175 (ADD_LIST \\\"n1\\\") -> \\\"n1\\\"\" \"176 (ADD_LIST 5) -> E\"
\"177 (END_LIST) -> nil\" \"178 (GET_TILE \\\"pl\\\") -> \\\"\\\"\"
\"179 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"\\\"\"
\"180 (START_LIST \\\"pl\\\" 1 1) -> \\\"pl\\\"\" \"181 (ADD_LIST \\\"n1\\\") -> \\\"n1\\\"\" \"182 (ADD_LIST 5) -> E\"
\"183 (END_LIST) -> nil\" \"184 (GET_TILE \\\"pl\\\") -> \\\"\\\"\"
\"185 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"\\\"\"
\"186 (START_LIST \\\"pl\\\" 3) -> \\\"pl\\\"\" \"187 (ADD_LIST \\\"n1\\\") -> \\\"n1\\\"\" \"188 (ADD_LIST 5) -> E\"
\"189 (END_LIST) -> nil\" \"190 (GET_TILE \\\"pl\\\") -> \\\"\\\"\"
\"191 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"\\\"\" \"192 (START_LIST \\\"none\\\") -> nil\"
\"193 (ADD_LIST \\\"n1\\\") -> nil\" \"194 (ADD_LIST 5) -> E\" \"195 (END_LIST) -> nil\"
\"196 (GET_TILE \\\"pl\\\") -> \\\"\\\"\" \"197 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"\\\"\"
\"198 (START_LIST \\\"ed\\\") -> \\\"ed\\\"\" \"199 (ADD_LIST \\\"n1\\\") -> \\\"n1\\\"\" \"200 (ADD_LIST 5) -> E\"
\"201 (END_LIST) -> nil\" \"202 (GET_TILE \\\"pl\\\") -> \\\"\\\"\"
\"203 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"\\\"\"
\"204 (START_LIST \\\"pl\\\" 1 99) -> \\\"pl\\\"\" \"205 (ADD_LIST \\\"n1\\\") -> \\\"n1\\\"\" \"206 (ADD_LIST 5) -> E\"
\"207 (END_LIST) -> nil\" \"208 (GET_TILE \\\"pl\\\") -> \\\"\\\"\"
\"209 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"\\\"\" \"210 (ADD_LIST \\\"late\\\") -> nil\"
\"211 (END_LIST) -> nil\" \"212 (ACTION_TILE \\\"bt\\\" \\\"(setq a 1)\\\") -> T\"
\"213 (ACTION_TILE \\\"none\\\" \\\"(setq a 1)\\\") -> T\" \"214 (ACTION_TILE \\\"bt\\\" 5) -> E\"
\"215 (ACTION_TILE \\\"bt\\\" nil) -> E\" \"216 (ACTION_TILE \\\"bt\\\" \\\"\\\") -> T\"
\"217 (ACTION_TILE \\\"bt\\\" \\\"(\\\") -> T\" \"218 (CLIENT_DATA_TILE \\\"bt\\\" \\\"data\\\") -> \\\"data\\\"\"
\"219 (CLIENT_DATA_TILE \\\"none\\\" \\\"data\\\") -> nil\" \"220 (CLIENT_DATA_TILE \\\"bt\\\" 5) -> E\"
\"221 (CLIENT_DATA_TILE \\\"bt\\\" nil) -> E\" \"222 (< 0 (DIMX_TILE \\\"im\\\")) -> T\"
\"223 (< 0 (DIMY_TILE \\\"im\\\")) -> T\" \"224 (DIMX_TILE \\\"none\\\") -> 0\" \"225 (< 0 (DIMX_TILE \\\"ed\\\")) -> T\"
\"226 (START_IMAGE \\\"im\\\") -> \\\"im\\\"\" \"227 (FILL_IMAGE 0 0 5 5 1) -> 1\" \"228 (VECTOR_IMAGE 0 0 5 5 2) -> 2\"
\"229 (FILL_IMAGE 0 0 5 5 999) -> 999\" \"230 (END_IMAGE) -> nil\" \"231 (START_IMAGE \\\"ib\\\") -> \\\"ib\\\"\"
\"232 (FILL_IMAGE 0 0 5 5 1) -> 1\" \"233 (VECTOR_IMAGE 0 0 5 5 2) -> 2\" \"234 (FILL_IMAGE 0 0 5 5 999) -> 999\"
\"235 (END_IMAGE) -> nil\" \"236 (START_IMAGE \\\"ed\\\") -> \\\"ed\\\"\" \"237 (FILL_IMAGE 0 0 5 5 1) -> 1\"
\"238 (VECTOR_IMAGE 0 0 5 5 2) -> 2\" \"239 (FILL_IMAGE 0 0 5 5 999) -> 999\" \"240 (END_IMAGE) -> nil\"
\"241 (START_IMAGE \\\"none\\\") -> \\\"none\\\"\" \"242 (FILL_IMAGE 0 0 5 5 1) -> 1\" \"243 (VECTOR_IMAGE 0 0 5 5 2) -> 2\"
\"244 (FILL_IMAGE 0 0 5 5 999) -> 999\" \"245 (END_IMAGE) -> nil\" \"246 (FILL_IMAGE 0 0 5 5 1) -> 1\"
\"247 (VECTOR_IMAGE 0 0 5 5 2) -> 2\" \"248 (END_IMAGE) -> nil\"
\"249 (SLIDE_IMAGE 0 0 5 5 \\\"no-such\\\") -> \\\"no-such\\\"\" \"250 (DONE_DIALOG) -> (0 0 )\" \"251 (TERM_DIALOG) -> nil\"
\"252 (UNLOAD_DIALOG MS-ID) -> nil\"")
    (%more-group-values-give :bricscad-v25 program "\"load_dialog -> a number\" \"new_dialog -> T\" \"1 (GET_TILE \\\"ed\\\") -> \\\"one\\\"\"
\"2 (GET_TILE \\\"tg\\\") -> \\\"1\\\"\" \"3 (GET_TILE \\\"pl\\\") -> \\\"1\\\"\" \"4 (GET_TILE \\\"lb\\\") -> \\\"\\\"\"
\"5 (GET_TILE \\\"rr\\\") -> \\\"r1\\\"\" \"6 (GET_TILE \\\"r1\\\") -> \\\"1\\\"\" \"7 (GET_TILE \\\"r2\\\") -> \\\"0\\\"\"
\"8 (GET_TILE \\\"sl\\\") -> \\\"40\\\"\" \"9 (GET_TILE \\\"im\\\") -> \\\"1\\\"\" \"10 (GET_TILE \\\"ib\\\") -> \\\"1\\\"\"
\"11 (GET_TILE \\\"tx\\\") -> \\\"val\\\"\" \"12 (GET_TILE \\\"bt\\\") -> \\\"1\\\"\"
\"13 (GET_TILE \\\"error\\\") -> \\\"\\\"\" \"14 (GET_TILE \\\"accept\\\") -> \\\"1\\\"\"
\"15 (GET_TILE \\\"cancel\\\") -> \\\"1\\\"\" \"16 (GET_TILE \\\"none\\\") -> nil\" \"17 (GET_TILE \\\"\\\") -> nil\"
\"18 (GET_ATTR \\\"ed\\\" \\\"value\\\") -> \\\"one\\\"\" \"19 (GET_ATTR \\\"ed\\\" \\\"label\\\") -> \\\"Edit\\\"\"
\"20 (GET_ATTR \\\"ed\\\" \\\"key\\\") -> \\\"ed\\\"\" \"21 (GET_ATTR \\\"ed\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"22 (GET_ATTR \\\"tg\\\" \\\"value\\\") -> \\\"1\\\"\" \"23 (GET_ATTR \\\"tg\\\" \\\"label\\\") -> \\\"Toggle\\\"\"
\"24 (GET_ATTR \\\"tg\\\" \\\"key\\\") -> \\\"tg\\\"\" \"25 (GET_ATTR \\\"tg\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"26 (GET_ATTR \\\"pl\\\" \\\"value\\\") -> \\\"1\\\"\" \"27 (GET_ATTR \\\"pl\\\" \\\"label\\\") -> \\\"Popup\\\"\"
\"28 (GET_ATTR \\\"pl\\\" \\\"key\\\") -> \\\"pl\\\"\" \"29 (GET_ATTR \\\"pl\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"30 (GET_ATTR \\\"lb\\\" \\\"value\\\") -> \\\"\\\"\" \"31 (GET_ATTR \\\"lb\\\" \\\"label\\\") -> \\\"List\\\"\"
\"32 (GET_ATTR \\\"lb\\\" \\\"key\\\") -> \\\"lb\\\"\" \"33 (GET_ATTR \\\"lb\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"34 (GET_ATTR \\\"rr\\\" \\\"value\\\") -> \\\"\\\"\" \"35 (GET_ATTR \\\"rr\\\" \\\"label\\\") -> \\\"\\\"\"
\"36 (GET_ATTR \\\"rr\\\" \\\"key\\\") -> \\\"rr\\\"\" \"37 (GET_ATTR \\\"rr\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"38 (GET_ATTR \\\"r1\\\" \\\"value\\\") -> \\\"1\\\"\" \"39 (GET_ATTR \\\"r1\\\" \\\"label\\\") -> \\\"R1\\\"\"
\"40 (GET_ATTR \\\"r1\\\" \\\"key\\\") -> \\\"r1\\\"\" \"41 (GET_ATTR \\\"r1\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"42 (GET_ATTR \\\"r2\\\" \\\"value\\\") -> \\\"\\\"\" \"43 (GET_ATTR \\\"r2\\\" \\\"label\\\") -> \\\"R2\\\"\"
\"44 (GET_ATTR \\\"r2\\\" \\\"key\\\") -> \\\"r2\\\"\" \"45 (GET_ATTR \\\"r2\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"46 (GET_ATTR \\\"sl\\\" \\\"value\\\") -> \\\"40\\\"\" \"47 (GET_ATTR \\\"sl\\\" \\\"label\\\") -> \\\"\\\"\"
\"48 (GET_ATTR \\\"sl\\\" \\\"key\\\") -> \\\"sl\\\"\" \"49 (GET_ATTR \\\"sl\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"50 (GET_ATTR \\\"im\\\" \\\"value\\\") -> \\\"\\\"\" \"51 (GET_ATTR \\\"im\\\" \\\"label\\\") -> \\\"\\\"\"
\"52 (GET_ATTR \\\"im\\\" \\\"key\\\") -> \\\"im\\\"\" \"53 (GET_ATTR \\\"im\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"54 (GET_ATTR \\\"ib\\\" \\\"value\\\") -> \\\"\\\"\" \"55 (GET_ATTR \\\"ib\\\" \\\"label\\\") -> \\\"\\\"\"
\"56 (GET_ATTR \\\"ib\\\" \\\"key\\\") -> \\\"ib\\\"\" \"57 (GET_ATTR \\\"ib\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"58 (GET_ATTR \\\"tx\\\" \\\"value\\\") -> \\\"val\\\"\" \"59 (GET_ATTR \\\"tx\\\" \\\"label\\\") -> \\\"Text\\\"\"
\"60 (GET_ATTR \\\"tx\\\" \\\"key\\\") -> \\\"tx\\\"\" \"61 (GET_ATTR \\\"tx\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"62 (GET_ATTR \\\"bt\\\" \\\"value\\\") -> \\\"\\\"\" \"63 (GET_ATTR \\\"bt\\\" \\\"label\\\") -> \\\"Push\\\"\"
\"64 (GET_ATTR \\\"bt\\\" \\\"key\\\") -> \\\"bt\\\"\" \"65 (GET_ATTR \\\"bt\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"66 (GET_ATTR \\\"error\\\" \\\"value\\\") -> \\\"\\\"\" \"67 (GET_ATTR \\\"error\\\" \\\"label\\\") -> \\\"\\\"\"
\"68 (GET_ATTR \\\"error\\\" \\\"key\\\") -> \\\"error\\\"\" \"69 (GET_ATTR \\\"error\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"70 (GET_ATTR \\\"accept\\\" \\\"value\\\") -> \\\"\\\"\" \"72 (GET_ATTR \\\"accept\\\" \\\"key\\\") -> \\\"accept\\\"\"
\"73 (GET_ATTR \\\"accept\\\" \\\"nosuch\\\") -> \\\"\\\"\" \"74 (GET_ATTR \\\"cancel\\\" \\\"value\\\") -> \\\"\\\"\"
\"76 (GET_ATTR \\\"cancel\\\" \\\"key\\\") -> \\\"cancel\\\"\" \"77 (GET_ATTR \\\"cancel\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"78 (GET_ATTR \\\"none\\\" \\\"value\\\") -> \\\"\\\"\" \"79 (GET_ATTR \\\"none\\\" \\\"label\\\") -> \\\"\\\"\"
\"80 (GET_ATTR \\\"none\\\" \\\"key\\\") -> \\\"\\\"\" \"81 (GET_ATTR \\\"none\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"82 (GET_ATTR \\\"\\\" \\\"value\\\") -> \\\"\\\"\" \"83 (GET_ATTR \\\"\\\" \\\"label\\\") -> \\\"\\\"\"
\"84 (GET_ATTR \\\"\\\" \\\"key\\\") -> \\\"\\\"\" \"85 (GET_ATTR \\\"\\\" \\\"nosuch\\\") -> \\\"\\\"\"
\"86 (SET_TILE \\\"ed\\\" \\\"two\\\") -> \\\"two\\\"\" \"87 (GET_TILE \\\"ed\\\") -> \\\"two\\\"\"
\"88 (SET_TILE \\\"ed\\\" \\\"a text of more than ten\\\") -> \\\"a text of more than ten\\\"\"
\"89 (GET_TILE \\\"ed\\\") -> \\\"a text of more than ten\\\"\" \"90 (SET_TILE \\\"ed\\\" 5) -> 5\"
\"91 (GET_TILE \\\"ed\\\") -> \\\"5\\\"\" \"92 (SET_TILE \\\"ed\\\" 2.5) -> 2.50\" \"93 (GET_TILE \\\"ed\\\") -> \\\"2.5\\\"\"
\"94 (SET_TILE \\\"ed\\\" NIL) -> E\" \"95 (GET_TILE \\\"ed\\\") -> \\\"2.5\\\"\"
\"96 (SET_TILE \\\"tg\\\" \\\"0\\\") -> \\\"0\\\"\" \"97 (GET_TILE \\\"tg\\\") -> \\\"0\\\"\"
\"98 (SET_TILE \\\"tg\\\" \\\"1\\\") -> \\\"1\\\"\" \"99 (GET_TILE \\\"tg\\\") -> \\\"1\\\"\"
\"100 (SET_TILE \\\"tg\\\" \\\"5\\\") -> \\\"5\\\"\" \"101 (GET_TILE \\\"tg\\\") -> \\\"1\\\"\"
\"102 (SET_TILE \\\"tg\\\" \\\"a\\\") -> \\\"a\\\"\" \"103 (GET_TILE \\\"tg\\\") -> \\\"0\\\"\"
\"104 (SET_TILE \\\"tg\\\" 1) -> 1\" \"105 (GET_TILE \\\"tg\\\") -> \\\"1\\\"\"
\"106 (SET_TILE \\\"pl\\\" \\\"2\\\") -> \\\"2\\\"\" \"107 (GET_TILE \\\"pl\\\") -> \\\"2\\\"\"
\"108 (SET_TILE \\\"pl\\\" \\\"9\\\") -> \\\"9\\\"\" \"109 (GET_TILE \\\"pl\\\") -> \\\"2\\\"\"
\"110 (SET_TILE \\\"pl\\\" \\\"-1\\\") -> \\\"-1\\\"\" \"111 (GET_TILE \\\"pl\\\") -> \\\"2\\\"\"
\"112 (SET_TILE \\\"pl\\\" \\\"\\\") -> \\\"\\\"\" \"113 (GET_TILE \\\"pl\\\") -> \\\"2\\\"\"
\"114 (SET_TILE \\\"pl\\\" \\\"a\\\") -> \\\"a\\\"\" \"115 (GET_TILE \\\"pl\\\") -> \\\"2\\\"\"
\"116 (SET_TILE \\\"lb\\\" \\\"0 2\\\") -> \\\"0 2\\\"\" \"117 (GET_TILE \\\"lb\\\") -> \\\"0 2\\\"\"
\"118 (SET_TILE \\\"lb\\\" \\\"\\\") -> \\\"\\\"\" \"119 (GET_TILE \\\"lb\\\") -> \\\"\\\"\"
\"120 (SET_TILE \\\"lb\\\" \\\"1\\\") -> \\\"1\\\"\" \"121 (GET_TILE \\\"lb\\\") -> \\\"1\\\"\"
\"122 (SET_TILE \\\"lb\\\" \\\"7\\\") -> \\\"7\\\"\" \"123 (GET_TILE \\\"lb\\\") -> \\\"1\\\"\"
\"124 (SET_TILE \\\"rr\\\" \\\"r2\\\") -> \\\"r2\\\"\" \"125 (GET_TILE \\\"rr\\\") -> \\\"r2\\\"\"
\"126 (SET_TILE \\\"rr\\\" \\\"none\\\") -> \\\"none\\\"\" \"127 (GET_TILE \\\"rr\\\") -> \\\"r2\\\"\"
\"128 (SET_TILE \\\"r1\\\" \\\"1\\\") -> \\\"1\\\"\" \"129 (GET_TILE \\\"r1\\\") -> \\\"1\\\"\"
\"130 (SET_TILE \\\"r2\\\" \\\"1\\\") -> \\\"1\\\"\" \"131 (GET_TILE \\\"r2\\\") -> \\\"1\\\"\"
\"132 (SET_TILE \\\"r2\\\" \\\"0\\\") -> \\\"0\\\"\" \"133 (GET_TILE \\\"r2\\\") -> \\\"0\\\"\"
\"134 (SET_TILE \\\"sl\\\" \\\"55\\\") -> \\\"55\\\"\" \"135 (GET_TILE \\\"sl\\\") -> \\\"55\\\"\"
\"136 (SET_TILE \\\"sl\\\" \\\"500\\\") -> \\\"500\\\"\" \"137 (GET_TILE \\\"sl\\\") -> \\\"100\\\"\"
\"138 (SET_TILE \\\"sl\\\" \\\"-5\\\") -> \\\"-5\\\"\" \"139 (GET_TILE \\\"sl\\\") -> \\\"0\\\"\"
\"140 (SET_TILE \\\"sl\\\" \\\"a\\\") -> \\\"a\\\"\" \"141 (GET_TILE \\\"sl\\\") -> \\\"0\\\"\"
\"142 (SET_TILE \\\"tx\\\" \\\"other\\\") -> \\\"other\\\"\" \"143 (GET_TILE \\\"tx\\\") -> \\\"other\\\"\"
\"144 (SET_TILE \\\"tx\\\" \\\"\\\") -> \\\"\\\"\" \"145 (GET_TILE \\\"tx\\\") -> \\\"\\\"\"
\"146 (SET_TILE \\\"bt\\\" \\\"x\\\") -> nil\" \"147 (GET_TILE \\\"bt\\\") -> \\\"1\\\"\"
\"148 (SET_TILE \\\"error\\\" \\\"told\\\") -> \\\"told\\\"\" \"149 (GET_TILE \\\"error\\\") -> \\\"told\\\"\"
\"150 (SET_TILE \\\"none\\\" \\\"x\\\") -> nil\" \"151 (GET_TILE \\\"none\\\") -> nil\"
\"152 (SET_TILE \\\"\\\" \\\"x\\\") -> nil\" \"153 (GET_TILE \\\"\\\") -> nil\" \"154 (SET_TILE 5 \\\"x\\\") -> E\"
\"155 (MODE_TILE \\\"ed\\\" 1) -> nil\" \"156 (MODE_TILE \\\"ed\\\" 0) -> nil\" \"157 (MODE_TILE \\\"ed\\\" 2) -> nil\"
\"158 (MODE_TILE \\\"ed\\\" 3) -> nil\" \"159 (MODE_TILE \\\"im\\\" 4) -> nil\" \"160 (MODE_TILE \\\"ed\\\" 5) -> nil\"
\"161 (MODE_TILE \\\"ed\\\" 9) -> nil\" \"162 (MODE_TILE \\\"ed\\\" -1) -> nil\" \"163 (MODE_TILE \\\"ed\\\" 1.5) -> nil\"
\"164 (MODE_TILE \\\"ed\\\" \\\"1\\\") -> E\" \"165 (MODE_TILE \\\"ed\\\" NIL) -> E\"
\"166 (MODE_TILE \\\"none\\\" 1) -> nil\" \"167 (SET_TILE \\\"pl\\\" \\\"0\\\") -> \\\"0\\\"\"
\"168 (START_LIST \\\"pl\\\") -> \\\"pl\\\"\" \"169 (ADD_LIST \\\"n1\\\") -> \\\"n1\\\"\" \"170 (ADD_LIST 5) -> E\"
\"171 (END_LIST) -> nil\" \"172 (GET_TILE \\\"pl\\\") -> \\\"\\\"\"
\"173 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"\\\"\"
\"174 (START_LIST \\\"pl\\\" 2) -> \\\"pl\\\"\" \"175 (ADD_LIST \\\"n1\\\") -> \\\"n1\\\"\" \"176 (ADD_LIST 5) -> E\"
\"177 (END_LIST) -> nil\" \"178 (GET_TILE \\\"pl\\\") -> \\\"1\\\"\"
\"179 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"1\\\"\"
\"180 (START_LIST \\\"pl\\\" 1 1) -> \\\"pl\\\"\" \"181 (ADD_LIST \\\"n1\\\") -> \\\"n1\\\"\" \"182 (ADD_LIST 5) -> E\"
\"183 (END_LIST) -> nil\" \"184 (GET_TILE \\\"pl\\\") -> \\\"1\\\"\"
\"185 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"1\\\"\"
\"186 (START_LIST \\\"pl\\\" 3) -> \\\"pl\\\"\" \"187 (ADD_LIST \\\"n1\\\") -> \\\"n1\\\"\" \"188 (ADD_LIST 5) -> E\"
\"189 (END_LIST) -> nil\" \"190 (GET_TILE \\\"pl\\\") -> \\\"\\\"\"
\"191 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"\\\"\" \"192 (START_LIST \\\"none\\\") -> nil\"
\"193 (ADD_LIST \\\"n1\\\") -> nil\" \"194 (ADD_LIST 5) -> E\" \"195 (END_LIST) -> nil\"
\"196 (GET_TILE \\\"pl\\\") -> \\\"\\\"\" \"197 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"\\\"\"
\"198 (START_LIST \\\"ed\\\") -> nil\" \"199 (ADD_LIST \\\"n1\\\") -> nil\" \"200 (ADD_LIST 5) -> E\"
\"201 (END_LIST) -> nil\" \"202 (GET_TILE \\\"pl\\\") -> \\\"\\\"\"
\"203 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"\\\"\"
\"204 (START_LIST \\\"pl\\\" 1 99) -> \\\"pl\\\"\" \"205 (ADD_LIST \\\"n1\\\") -> \\\"n1\\\"\" \"206 (ADD_LIST 5) -> E\"
\"207 (END_LIST) -> nil\" \"208 (GET_TILE \\\"pl\\\") -> \\\"\\\"\"
\"209 (PROGN (SET_TILE \\\"pl\\\" \\\"4\\\") (GET_TILE \\\"pl\\\")) -> \\\"\\\"\" \"210 (ADD_LIST \\\"late\\\") -> nil\"
\"211 (END_LIST) -> nil\" \"212 (ACTION_TILE \\\"bt\\\" \\\"(setq a 1)\\\") -> T\"
\"213 (ACTION_TILE \\\"none\\\" \\\"(setq a 1)\\\") -> T\" \"214 (ACTION_TILE \\\"bt\\\" 5) -> E\"
\"215 (ACTION_TILE \\\"bt\\\" NIL) -> E\" \"216 (ACTION_TILE \\\"bt\\\" \\\"\\\") -> T\"
\"217 (ACTION_TILE \\\"bt\\\" \\\"(\\\") -> T\" \"218 (CLIENT_DATA_TILE \\\"bt\\\" \\\"data\\\") -> nil\"
\"219 (CLIENT_DATA_TILE \\\"none\\\" \\\"data\\\") -> nil\" \"220 (CLIENT_DATA_TILE \\\"bt\\\" 5) -> E\"
\"221 (CLIENT_DATA_TILE \\\"bt\\\" NIL) -> E\" \"222 (< 0 (DIMX_TILE \\\"im\\\")) -> T\"
\"223 (< 0 (DIMY_TILE \\\"im\\\")) -> T\" \"224 (DIMX_TILE \\\"none\\\") -> 0\" \"225 (< 0 (DIMX_TILE \\\"ed\\\")) -> T\"
\"226 (START_IMAGE \\\"im\\\") -> \\\"im\\\"\" \"227 (FILL_IMAGE 0 0 5 5 1) -> 1\" \"228 (VECTOR_IMAGE 0 0 5 5 2) -> 2\"
\"229 (FILL_IMAGE 0 0 5 5 999) -> 999\" \"230 (END_IMAGE) -> nil\" \"231 (START_IMAGE \\\"ib\\\") -> \\\"ib\\\"\"
\"232 (FILL_IMAGE 0 0 5 5 1) -> 1\" \"233 (VECTOR_IMAGE 0 0 5 5 2) -> 2\" \"234 (FILL_IMAGE 0 0 5 5 999) -> 999\"
\"235 (END_IMAGE) -> nil\" \"236 (START_IMAGE \\\"ed\\\") -> nil\" \"237 (FILL_IMAGE 0 0 5 5 1) -> nil\"
\"238 (VECTOR_IMAGE 0 0 5 5 2) -> nil\" \"239 (FILL_IMAGE 0 0 5 5 999) -> nil\" \"240 (END_IMAGE) -> nil\"
\"241 (START_IMAGE \\\"none\\\") -> nil\" \"242 (FILL_IMAGE 0 0 5 5 1) -> nil\" \"243 (VECTOR_IMAGE 0 0 5 5 2) -> nil\"
\"244 (FILL_IMAGE 0 0 5 5 999) -> nil\" \"245 (END_IMAGE) -> nil\" \"246 (FILL_IMAGE 0 0 5 5 1) -> nil\"
\"247 (VECTOR_IMAGE 0 0 5 5 2) -> nil\" \"248 (END_IMAGE) -> nil\" \"249 (SLIDE_IMAGE 0 0 5 5 \\\"no-such\\\") -> nil\"
\"251 (TERM_DIALOG) -> nil\" \"252 (UNLOAD_DIALOG MS-ID) -> nil\"")))

(defun %pressed-in-a-dialog (dialect keys actions)
  "What START_DIALOG gives when KEYS, ((KEY VALUE)...), are pressed in a dialog with ACTIONS, and what these noted."
  (uiop:with-temporary-file (:stream out :pathname path :type "dcl")
    (write-string "clal : dialog { : toggle { key = \"tg\"; value = \"1\"; } : button { key = \"bt\"; }
 : radio_row { key = \"rr\"; : radio_button { key = \"r1\"; value = \"1\"; } : radio_button { key = \"r2\"; } } ok_cancel; }
inner : dialog { : text { value = \"inside\"; } cancel_button; }" out)
    (finish-output out)
    (let ((clautolisp.autolisp-dcl::*dcl-renderer*
            (clautolisp.autolisp-dcl:make-dcl-renderer
             :run-fn (lambda (dialog)
                       (loop for (key value) in (and (clautolisp.autolisp-dcl::dcl-runtime-find-tile dialog "bt") keys)
                             until (clautolisp.autolisp-dcl:dcl-dialog-finished-p dialog)
                             do (clautolisp.autolisp-dcl:dcl-runtime-fire-action dialog key value :reason-selected))
                       (if (clautolisp.autolisp-dcl:dcl-dialog-finished-p dialog) (clautolisp.autolisp-dcl:dcl-dialog-status dialog) 0)))))
      (values (%dialect-print dialect (format nil "(progn (setq notes nil) (defun note () (setq notes (cons (list $key $value $reason) notes)))
(setq id (load_dialog ~S)) (new_dialog \"clal\" id) ~A (setq r (start_dialog)) (unload_dialog id) (cons r (reverse notes)))"
                                              (%lisp-path path) actions))))))

(test a-dialog-opened-by-an-action
  ;; the outer dialog is the current one again when the inner one has ended
  (dolist (dialect '(:autocad-2022 :bricscad-v25))
    (is (string= "(7 (\"bt\" \"1\" 1) (T 0) (\"tg\" \"0\" 1))"
                 (%pressed-in-a-dialog dialect '(("bt" "1") ("tg" "0"))
                                       "(action_tile \"tg\" \"(note) (done_dialog 7)\")
 (action_tile \"bt\" \"(note) (setq notes (cons (list (new_dialog \\\"inner\\\" id) (start_dialog)) notes))\")")))))

(test the-actions-of-the-tiles-of-a-dialog
  (is (string= "(5 (\"bt\" \"1\" 1))"
               (%pressed-in-a-dialog :autocad-2022 '(("bt" "1")) "(action_tile \"bt\" \"(note) (done_dialog 5)\")")))
  (is (string= "(1 (\"tg\" \"0\" 1) (\"accept\" \"1\" 1))"
               (%pressed-in-a-dialog :bricscad-v25 '(("tg" "0") ("accept" "1"))
                                     "(action_tile \"tg\" \"(note)\") (action_tile \"accept\" \"(note) (done_dialog 1)\")")))
  ;; a radio button and its cluster
  (let ((both "(action_tile \"rr\" \"(note)\") (action_tile \"r2\" \"(note)\") (action_tile \"accept\" \"(done_dialog 1)\")"))
    (is (string= "(1 (\"r2\" \"1\" 1))" (%pressed-in-a-dialog :autocad-2022 '(("r2" "1") ("accept" "1")) both)))
    (is (string= "(1 (\"rr\" \"r2\" 1) (\"r2\" \"1\" 1))" (%pressed-in-a-dialog :bricscad-v25 '(("r2" "1") ("accept" "1")) both)))))
