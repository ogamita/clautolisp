(:opendcl-hello 1)
(:project-load "Rows" (:project :name "Rows" :version 16 :forms (
 (:form :type :modal :name "Main" :id "m" :parent nil :tab-index -1
  :properties (("Width" 460) ("Height" 330)) :events (("OK" "c:ok") ("Cancel" "c:no"))
  :controls (
   (:control :type :tab-strip :id 1 :name "Rows"
    :properties (("Left" 10) ("Top" 10) ("Width" 200) ("Height" 130) ("TabCaptionList" ("One" "Two" "Three" "Four" "Five")) ("MinTabWidth" 80) ("TabFixedWidth" t) ("MultiRow" t) ("TabStyle" 0))
    :events (("Changed" "c:x")))
   (:control :type :tab-strip :id 2 :name "Buttons"
    :properties (("Left" 230) ("Top" 10) ("Width" 200) ("Height" 130) ("TabCaptionList" ("One" "Two" "Three" "Four" "Five")) ("MinTabWidth" 80) ("TabFixedWidth" t) ("MultiRow" t) ("TabStyle" 1))
    :events (("Changed" "c:x")))
   (:control :type :tab-strip :id 3 :name "One"
    :properties (("Left" 10) ("Top" 150) ("Width" 200) ("Height" 130) ("TabCaptionList" ("One" "Two" "Three" "Four" "Five")) ("MinTabWidth" 80) ("TabFixedWidth" t) ("MultiRow" nil) ("TabStyle" 1))
    :events (("Changed" "c:x")))
   (:control :type :combo-box :id 4 :name "Layer"
    :properties (("Left" 230) ("Top" 150) ("Width" 200) ("Height" 22) ("ComboBoxStyle" 13) ("List" ("0" "Frozen" "Off" "True")))
    :events (("SelChanged" "c:x"))))))))
(:form-open 1 "Rows" 0 nil)
(:property-set 1 4 "LayerStates" ((7 nil nil) (1 nil t) (3 t nil) ((10 200 220) nil nil)))
(:form-show 1)
(:request 1 :call 1 1 "TabStrip-GetRowCount" nil)
(:tab "Main" "Rows" 4)
(:tab "Main" "Rows" 1)
(:request 2 :call 1 1 "TabStrip-HideTab" (4))
(:request 3 :call 1 1 "TabStrip-GetRowCount" nil)
(:property-set 1 1 "MultiRow" nil)
(:request 4 :call 1 1 "TabStrip-GetRowCount" nil)
(:request 5 :call 1 2 "TabStrip-GetRowCount" nil)
(:tab "Main" "Buttons" 3)
(:property-set 1 2 "TabFixedWidth" nil)
(:property-set 1 2 "MinTabWidth" 100)
(:request 6 :call 1 2 "TabStrip-GetRowCount" nil)
(:request 7 :call 1 3 "TabStrip-GetRowCount" nil)
(:tab "Main" "One" 1)
(:select "Main" "Layer" 2)
(:form-close 1 1)
(:quit)
