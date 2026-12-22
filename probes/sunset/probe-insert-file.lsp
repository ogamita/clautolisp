;;;; probe-insert-file.lsp -- -INSERT with a drawing file, -XREF: names, base point,
;;;; layers and blocks that come along, units, redefinition, refusals. Run 2026-12-22 on
;;;; AutoCAD 2022 accoreconsole (results/insert-file-autocad-2022.txt).
;;;; okw-result-file names the output file; the drawings are made beside it. Each part is
;;;; a script (//s) of its own, in a new drawing: a command that is refused or cancelled
;;;; ends the script. Part 1 makes the drawings; each of the others begins with the
;;;; definitions of the prelude.

;;; Part 1
(defun w (x / f) (setq f (open okw-result-file "a")) (princ (strcat (vl-prin1-to-string x) "\n") f) (close f))
(setvar "CMDECHO" 0)
(setq dir (strcat (vl-filename-directory okw-result-file) "/"))
(defun lay (n c) (entmake (list '(0 . "LAYER") '(100 . "AcDbSymbolTableRecord") '(100 . "AcDbLayerTableRecord") (cons 2 n) '(70 . 0) (cons 62 c) '(6 . "Continuous"))))
(defun ln (l x) (entmake (list '(0 . "LINE") (cons 8 l) (list 10 x 0.0 0.0) (list 11 (+ x 1.0) 0.0 0.0))))
(defun blk (n l) (entmake (list '(0 . "BLOCK") (cons 2 n) '(70 . 0) '(10 0.0 0.0 0.0))) (ln l 0.0) (entmake '((0 . "ENDBLK"))))
(progn (lay "Walls" 1) (lay "Doors" 2) (lay "Unused" 3) (blk "Bolt" "Doors") (blk "Nut" "0"))
(setq an (progn (entmake '((0 . "BLOCK") (2 . "*U") (70 . 1) (10 0.0 0.0 0.0))) (ln "0" 0.0) (entmake '((0 . "ENDBLK")))))
(progn (ln "Walls" 1.0) (entmake '((0 . "INSERT") (8 . "0") (2 . "Bolt") (10 0.0 0.0 0.0))) (entmake (list '(0 . "INSERT") '(8 . "0") (cons 2 an) '(10 0.0 0.0 0.0))))
(w (list "attdef" (entmake '((0 . "ATTDEF") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbText") (10 1.0 2.0 0.0) (40 . 1.0) (1 . "dflt") (100 . "AcDbAttributeDefinition") (3 . "What") (2 . "TAG") (70 . 0)))))
(setvar "INSBASE" '(1.0 1.0 0.0))
(setvar "INSUNITS" 4)
(w (list "anonymous" an))
(command "_.SAVEAS" "2018" (strcat dir "part.v1.dwg"))
(w (list "saved1" (getvar "DWGNAME") (getvar "CMDACTIVE") (findfile (strcat dir "part.v1.dwg"))))
(entmake '((0 . "POINT") (8 . "0") (10 0.0 0.0 0.0)))
(command "_.SAVEAS" "2018" (strcat dir "part2.dwg"))
(w (list "saved2" (getvar "DWGNAME") (getvar "CMDACTIVE")))
(command "_.DXFOUT" (strcat dir "partd.dxf") "16")
(w (list "dxf" (getvar "CMDACTIVE") (findfile (strcat dir "partd.dxf"))))

;;; Prelude of the other parts
(defun w (x / f) (setq f (open okw-result-file "a")) (princ (strcat (vl-prin1-to-string x) "\n") f) (close f))
(setvar "CMDECHO" 0)
(setq dir (strcat (vl-filename-directory okw-result-file) "/"))
(setvar "INSUNITS" 6)
(defun lay (n c) (entmake (list '(0 . "LAYER") '(100 . "AcDbSymbolTableRecord") '(100 . "AcDbLayerTableRecord") (cons 2 n) '(70 . 0) (cons 62 c) '(6 . "Continuous"))))
(progn (lay "WALLS" 5) (entmake '((0 . "BLOCK") (2 . "*U") (70 . 1) (10 0.0 0.0 0.0))) (entmake '((0 . "POINT") (8 . "0") (10 0.0 0.0 0.0))) (setq mine (entmake '((0 . "ENDBLK")))))
(entmake '((0 . "BLOCK") (2 . "Bolt") (70 . 0) (10 0.0 0.0 0.0)))
(entmake '((0 . "CIRCLE") (8 . "0") (10 0.0 0.0 0.0) (40 . 1.0)))
(entmake '((0 . "ENDBLK")))
(defun tbl (n / r x) (while (setq x (tblnext n (null x))) (setq r (cons (list (cdr (assoc 2 x)) (cdr (assoc 70 x)) (cdr (assoc 62 x)) (cdr (assoc 10 x)) (cdr (assoc 1 x))) r))) (reverse r))
(defun inside (n / e r) (if (setq e (tblobjname "BLOCK" n)) (while (setq e (entnext e)) (setq r (cons (list (cdr (assoc 0 (entget e))) (cdr (assoc 8 (entget e))) (cdr (assoc 2 (entget e))) (cdr (assoc 10 (entget e)))) r)))) (reverse r))
(defun ins (/ s i r e) (if (setq s (ssget "_X" '((0 . "INSERT")))) (repeat (setq i (sslength s)) (setq e (entget (ssname s (setq i (1- i)))) r (cons (mapcar '(lambda (c) (cdr (assoc c e))) '(2 8 10 41 42 50 66)) r)))) r)
(defun st (tag) (w (list tag "active" (getvar "CMDACTIVE") "prompt" (getvar "LASTPROMPT") "inserts" (ins))) (w (list tag "blocks" (tbl "BLOCK"))))

;;; Part 20
(command "_.-INSERT" (strcat dir "part.v1.dwg") "5,5" "" "" "")
(w (list "geometry" (inside "part.v1") (entget (tblobjname "BLOCK" "part.v1"))))
(w (list "record" (entget (cdr (assoc 330 (entget (tblobjname "BLOCK" "part.v1")))))))
(setq e (entnext (entlast)))
(w (list "attrib" (entget (entnext (ssname (ssget "_X" (list (cons 0 "INSERT"))) 0)))))

;;; Part 21
(command "_.-INSERT" (strcat dir "part.v1.dwg") "5,5" "" "" "")
(command "_.-INSERT" (strcat "part.v1=" dir "part2.dwg") "6,6" "" "" "")
(st "redefined")
(w (list "contents redefined" (inside "part.v1")))

;;; Part 22
(command "_.-INSERT" (strcat "Mine=" dir "part2.dwg") "6,6" "2" "3" "0")
(st "Mine=")

;;; Part 23
(command "_.-INSERT" (strcat dir "nosuch.dwg"))
(st "missing file")

;;; Part 24
(command "_.-INSERT" (strcat dir "partd.dxf"))
(st "dxf")

;;; Part 25
(command "_.-INSERT" (strcat dir "partd"))
(st "dxf without extension")

;;; Part 26
(command "_.-INSERT" "part2=")
(st "part2= not on the path")

;;; Part 27
(command "_.-INSERT" (strcat "Bolt=" dir "part2.dwg"))
(st "a block in itself")
(w (list "Bolt" (inside "Bolt")))

;;; Part 28
(command "_.-INSERT" (strcat dir "part2.dwg") "0,0" "" "" "")
(command "_.-XREF" "_A" (strcat dir "part2.dwg") "0,0" "" "" "")
(st "xref of the name of a block")

;;; Part 29
(command "_.-XREF" "_A" (strcat dir "part2.dwg") "0,0" "" "" "")
(st "xref")
(w (list "xref groups" (entget (tblobjname "BLOCK" "part2"))))
(w (list "layers" (tbl "LAYER")))

;;; Part 30
(setvar "INSUNITS" 0)
(command "_.-INSERT" (strcat dir "part2.dwg") "0,0" "" "" "")
(st "no units in the target")
(setvar "INSUNITS" 1)
(command "_.-INSERT" "part2" "0,0" "" "" "")
(st "inches")
(w (list (getvar "INSUNITSDEFSOURCE") (getvar "INSUNITSDEFTARGET")))
