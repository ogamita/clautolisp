(:opendcl-hello 1)
(:project-load "Layers" (:project :name "Layers" :version 16 :forms (
 (:form :type :modal :name "Main" :id "m" :parent nil :tab-index -1
  :properties (("Width" 300) ("Height" 200)) :events (("OK" "c:ok") ("Cancel" "c:no"))
  :controls (
   (:control :type :grid :id 1 :name "Grid"
    :properties (("Left" 10) ("Top" 10) ("Width" 280) ("Height" 150) ("ColumnHeader" t) ("RowHeight" 24))
    :events (("EndLabelEdit" "c:e"))))))))
(:form-open 1 "Layers" 0 nil)
(:property-set 1 1 "Rows" ((("Ice" 27 -1 nil -1 (1 nil t)) "a") (("Dark" 27 -1 nil -1 (3 t nil)) "b") (("True" 27 -1 nil -1 ((10 200 220) nil nil)) "c") (("none" 27) "d") (("odd" 27 -1 nil -1 (1 2)) "e")))
(:property-set 1 1 "Columns" (("Layer" 0 -1 -1) ("Other" 0 80 -1)))
(:form-show 1)
(:cell "Main" "Grid" 0 0)
(:reply 1 (:ok (("0" -1 (7 nil nil)) ("Dark" -1 (3 t nil)) ("Ice" -1 (1 nil t)) ("bare" -1))))
(:select "Main" "Grid" 1)
(:property-set 1 1 "Cells" ((0 0 ("Dark" 27 -1 nil -1 (3 t nil)))))
(:request 1 :call 1 1 "Grid-GetColumnWidth" (0))
(:quit)
