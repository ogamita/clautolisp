(:opendcl-hello 1)
(:project-load "Tabs" (:project :name "Tabs" :version 16 :forms (
 (:form :type :modeless :name "Main" :id "m" :parent nil :tab-index -1
  :properties (("Width" 300) ("Height" 200) ("AllowResizing" nil))
  :events nil
  :controls (
   (:control :type :tab-strip :id 1 :name "Strip" :properties (("TabCaptionList" ("One" "Two")) ("Left" 10) ("Top" 10) ("Width" 280) ("Height" 180)) :events (("Changed" "c:tab")))))
 (:form :type :tab-page :name nil :id "m" :parent "m" :tab-index 0
  :properties nil :events nil
  :controls (
   (:control :type :text-button :id 1 :name "First" :properties (("Caption" "1") ("Left" 5) ("Top" 5) ("Width" 50) ("Height" 25)) :events (("Clicked" "c:first")))))
 (:form :type :tab-page :name nil :id "m" :parent "m" :tab-index 1
  :properties nil :events nil
  :controls (
   (:control :type :text-button :id 1 :name "Second" :properties (("Caption" "2") ("Left" 5) ("Top" 5) ("Width" 50) ("Height" 25)) :events (("Clicked" "c:second")))
   (:control :type :text-box :id 2 :name "Notes" :properties (("Text" "a") ("FilterStyle" 8) ("Left" 5) ("Top" 40) ("Width" 100) ("Height" 60)) :events nil)
   (:control :type :text-box :id 3 :name "Count" :properties (("Text" "") ("FilterStyle" 2) ("ReturnAsTab" t) ("Left" 5) ("Top" 110) ("Width" 100) ("Height" 20)) :events (("ReturnPressed" "c:return"))))))))
(:form-open 1 "Tabs" 0 (3 4))
(:form-open 2 "Tabs" 1 nil)
(:form-open 3 "Tabs" 2 nil)
(:property-set 3 1 "Caption" "Two")
(:form-show 1)
(:click "Main" "First")
(:tab "Main" "Strip" 1)
(:click "Main" "Second")
(:type "Main" "Notes" "x\ny")
(:type "Main" "Count" "-1a2")
(:key "Main" :enter)
(:key "Main" :escape)
