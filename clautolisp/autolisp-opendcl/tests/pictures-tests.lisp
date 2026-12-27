;;;; pictures-tests.lisp -- picture boxes, and combo boxes with images: what the
;;;; renderer is told, and the same with clautolisp-gui-qt.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun integers-property (name &rest values)
  (property (property-number name) 12 (u 4 (length values))
            (mapcar (lambda (value) (u 4 (ldb (byte 32 0) value))) values)))

(defun pictures-project ()
  "Main has a picture box, Pic; one that cannot be seen, Hidden; a combo box with
images, Icons; one where the user can type too, Edit; a splitter, Split. The
picture 100 is 32 by 16."
  (project
   (list
    (form 0 "main" "" -1
          (list
           (control 1 1 (list (name-property "Main")
                              (integer-property "Width" 300)
                              (integer-property "Height" 200)
                              (event "Initialize" "c:Main#OnInitialize")))
           (list-control 13 2 "Pic"
                         (integer-property "Picture" 100)
                         (flag-property "AutoSize" nil)
                         (event "Paint" "c:Main/Pic#OnPaint")
                         (event "MouseDown" "c:Main/Pic#OnMouseDown")
                         (placed 10 10 50 50))
           (list-control 13 3 "Hidden"
                         (integer-property "Picture" -1)
                         (flag-property "Visible" nil)
                         (placed 70 10 50 50))
           (control 32 4 (list* (name-property "Icons")
                                (integer-property "ComboBoxStyle" 2)
                                (texts-property "List" "one" "Two" "three")
                                (integers-property "ListImages" 1 -1)
                                (text-property "Text" "two")
                                (event "SelChanged" "c:Main/Icons#OnSelChanged")
                                (placed 10 70 100 22))
                    :images (images 3 16 15 :mask t))
           (list-control 32 5 "Edit"
                         (integer-property "ComboBoxStyle" 0)
                         (text-property "Text" "")
                         (placed 120 70 100 22))
           (list-control 34 6 "Split"
                         (integer-property "ClosestInside" 20)
                         (integer-property "ClosestOutside" 20)
                         (event "SplitterMoved" "c:Main/Split#OnSplitterMoved")
                         (placed 230 0 6 200)))))
   (list (list (u 4 8) (u 4 100) (u 2 3) (images 1 32 16 :mask t)))))

(defmacro icons-give (value program)
  `(is (equal ',value (value-in-form ,program '() (pictures-project)))))

(test items-have-images
  (icons-give (("one" 1 1 0) ("Two" -1 -1 0) nil nil 1 "Two"
               3 4 ("x" 2 0 8) ("one" 1 1 0) ("w" 0 0 0) 2 nil)
              "(setq c Demo/Main/Icons)
               (list (dcl-ImageComboBox-GetItem c 0)
                     (dcl-ImageComboBox-GetItem c 1)
                     (dcl-ImageComboBox-GetItem c 3)
                     (dcl-ImageComboBox-GetItem c -1)
                     (dcl-ImageComboBox-GetCurSel c)
                     (dcl-Control-GetText c)
                     (dcl-ImageComboBox-AddString c \"x\" 2 0 8)
                     (dcl-ImageComboBox-GetCount c)
                     (dcl-ImageComboBox-GetItem c 3)
                     (progn (dcl-ImageComboBox-AddString c \"w\" 0 0 0 0)
                            (dcl-ImageComboBox-GetItem c 1))
                     (dcl-ImageComboBox-GetItem c 0)
                     ;; what is selected is where it went
                     (dcl-ImageComboBox-GetCurSel c)
                     (dcl-ImageComboBox-AddString c \"no\" 0 0 0 9))")
  (icons-give (t nil ("deux" 5 5 0) 7 "deux" t "" -1 0 "one" t 0)
              "(setq c Demo/Main/Icons)
               (list (dcl-ImageComboBox-SetItemData c 1 7)
                     (dcl-ImageComboBox-SetItem c 9 \"no\" 1)
                     (progn (dcl-ImageComboBox-SetItem c 1 \"deux\" 5)
                            (dcl-ImageComboBox-GetItem c 1))
                     (dcl-ImageComboBox-GetItemData c 1)
                     (dcl-ImageComboBox-GetEBText c)
                     (dcl-ImageComboBox-DeleteString c 1)
                     (dcl-Control-GetText c)
                     (dcl-ImageComboBox-FindString c \"\")
                     (dcl-ImageComboBox-SelectString c \"O\")
                     (dcl_ImageComboBox_GetLBText c 0)
                     (dcl-ImageComboBox-Clear c)
                     (dcl-ImageComboBox-GetCount c))"))

(test what-is-added-to-items-with-images-does-not-outlive-the-form
  (call-with-opendcl
   '((:form-closed 1 2 (0 0)) (:form-closed 2 2 (0 0)))
   (lambda ()
     (evaluate "(dcl-Project-Load project) (setq counts nil)
                (defun c:Main#OnInitialize (/)
                  (dcl-ImageComboBox-AddString Demo/Main/Edit \"a\" 0)
                  (setq counts (cons (list (dcl-ImageComboBox-GetCount Demo/Main/Edit)
                                           (dcl-Control-GetList Demo/Main/Icons))
                                     counts))
                  ;; this makes the List again from the items
                  (dcl-ImageComboBox-DeleteItem Demo/Main/Icons 0))
                (dcl-Form-Show Demo/Main) (dcl-Form-Show Demo/Main)")
     (is (equal '((1 ("Two" "three")) (1 ("one" "Two" "three")))
                (evaluate "counts"))))
   (pictures-project)))

(test the-renderer-gets-the-images-after-the-items
  (multiple-value-bind (value sent)
      (value-in-form "(dcl-ImageComboBox-AddString Demo/Main/Edit \"a\" 0 1 2)
                      (dcl-ImageComboBox-SetCurSel Demo/Main/Edit 0)"
                     '() (pictures-project))
    (is (eq t value))
    (flet ((names (control)
             (loop for message in sent
                   when (and (eq (first message) :property-set)
                             (eql (third message) control))
                     collect (last message 2))))
      (is (equal '(("List" ("one" "Two" "three"))
                   ("ItemImages" ((1 1 0) (-1 -1 0) (-1 -1 0)))
                   ("Selection" (1)))
                 (remove "Text" (names 4) :key #'first :test #'equal)))
      (is (equal '("a") (first (sent-to sent 5 "List"))))
      (is (equal '((0 1 2)) (first (sent-to sent 5 "ItemImages"))))
      (is (equal '(0) (first (sent-to sent 5 "Selection")))))))

;;; Picture boxes

(defun drawings-of (program)
  "What the handler of Paint draws, and its value, when it is PROGRAM; p is the
picture box."
  (call-with-opendcl
   '((:event 1 2 "Paint" (nil)) (:form-closed 1 2 (0 0)))
   (lambda ()
     (evaluate (format nil "(dcl-Project-Load project)
                            (defun c:Main/Pic#OnPaint (focus /)
                              (setq p Demo/Main/Pic result (progn ~A)))
                            (dcl-Form-Show Demo/Main)" program))
     (values (loop for (name nil nil drawings) in (renderer-messages)
                   when (eq name :draw) append drawings)
             (evaluate "result")))
   (pictures-project)))

(defmacro draws (drawings program)
  `(is (equal ',drawings (drawings-of ,program))))

(test drawings-are-sent
  (draws ((:line 0 1 2 3 1) (:line 4 5 6 7 (255 0 9)) (:line 0 0 1 1 (1 2 3)))
         "(dcl-PictureBox-DrawLine p '((0 1 2.0 3 1) (4 5 6 7 (255 0 9)) (0 0 1 1 1 2 3)))")
  (draws ((:arc 5 6 7 1 2 3 4 256) (:circle 1 2 3 4 -16) (:edge 1 2 3 4 5)
          (:focus-rect 1 2 3 4) (:hatch 1 2 3 4 5 6) (:rect 1 2 3 4 5)
          (:solid-rect 1 2 3 4 5) (:solid-rect 1 2 3 4 5))
         "(dcl-PictureBox-DrawArc p '((5 6 7 1 2 3 4 256)))
          (dcl-PictureBox-DrawCircle p '((1 2 3 4 -16)))
          (dcl-PictureBox-DrawEdge p '((1 2 3 4 5)))
          (dcl-PictureBox-DrawFocusRect p '((1 2 3 4)))
          (dcl-PictureBox-DrawHatchRect p '((1 2 3 4 5 6)))
          (dcl-PictureBox-DrawRect p '((1 2 3 4 5)))
          (dcl-PictureBox-DrawSolidRect p '((1 2 3 4 5)))
          (dcl_PictureBox_DrawFillRect p '((1 2 3 4 5)))")
  (draws ((:text 1 2 3 nil "a" "TL" nil) (:text 1 2 3 4 "b" "BR" t)
          (:text 1 2 3 nil "c" "TC" nil)
          (:wrapped-text 1 2 30 4 -24 "d" "R"))
         "(dcl-PictureBox-DrawText p
            '((1 2 3 \"a\" 0) (1 2 3 4 \"b\" 5 T) (1 2 3 \"c\" \"tc\" nil)))
          (dcl-PictureBox-DrawWrappedText p '((1 2 30 4 -24 \"d\" 2)))")
  (draws ((:picture 1 2 100 t nil) (:picture 1 2 100 nil nil)
          (:picture 1 2 100 t t))
         "(dcl-PictureBox-PaintPicture p
            '((1 2 100) (1 2 100 nil) (1 2 100 T T)))")
  ;; points come in any way
  (draws ((:point 1 2 3) (:point 4 5 6) (:point 7 8 9) (:point 1 1 1)
          (:point 0 0 (1 2 3)))
         "(dcl-PictureBox-DrawPoint p 1 2 3)
          (dcl-PictureBox-DrawPoint p '(4 5 6))
          (dcl-PictureBox-DrawPoint p '((7 8 9) (1 1 1)))
          (dcl-PictureBox-DrawPoint p 0 0 '(1 2 3))")
  (draws ((:store) (:refresh))
         "(dcl-PictureBox-StoreImage p) (dcl-PictureBox-Refresh p)"))

(test drawing-nothing-is-no-error
  (multiple-value-bind (drawings value)
      (drawings-of "(list (dcl-PictureBox-DrawLine p nil)
                          (dcl-PictureBox-DrawPoint p nil)
                          (dcl-PictureBox-DrawLine Demo/Main/Hidden '((1 2 3 4 5))))")
    (is (null drawings))
    (is (equal '(t t nil) value)))
  ;; the form is not on the screen yet
  (icons-give (nil t t)
              "(list (dcl-PictureBox-DrawLine Demo/Main/Pic '((1 2 3 4 5)))
                     (dcl-PictureBox-Refresh Demo/Main/Pic)
                     (dcl-PictureBox-StoreImage Demo/Main/Pic))"))

(test clearing-comes-before-what-is-drawn-next
  (call-with-opendcl
   '((:event 1 2 "Paint" (nil)) (:form-closed 1 2 (0 0)))
   (lambda ()
     (evaluate "(dcl-Project-Load project)
                (defun c:Main/Pic#OnPaint (focus /)
                  (dcl-PictureBox-Clear Demo/Main/Pic)
                  (dcl-PictureBox-DrawPoint Demo/Main/Pic 1 2 3)
                  (setq picture (dcl-Control-GetPicture Demo/Main/Pic)))
                (dcl-Form-Show Demo/Main)")
     (is (eql -1 (evaluate "picture")))
     (is (equal '((:property-set 1 2 "Picture" -1) (:draw 1 2 ((:point 1 2 3))))
                (rest (member :form-show (renderer-messages) :key #'first)))))
   (pictures-project)))

(test wrong-drawings-are-autolisp-errors
  (loop for (program part)
          in '(("DrawLine p 3" "argument 1: a list of lists")
               ("DrawLine p '(3)" "item 1: a list is expected")
               ("DrawLine p '((1 . 2))" "item 1: a list is expected")
               ("DrawLine p '(1 . 2)" "a list of lists")
               ("DrawLine p '((1 2 3 4 5) (1 2 3 \"x\" 5))"
                "DrawLine, item 2: argument 3: an integer is expected")
               ("DrawLine p '((1 2 3 4))" "item 1: too few")
               ("DrawLine p '((1 2 3 4 5 6 7 8))" "item 1: too many")
               ("DrawLine p '((1 2 3 4 (1 2)))" "three numbers")
               ("DrawLine p '((1 2 3 4 (1 2 256)))" "three numbers")
               ("DrawLine p '((1.5 2 3 4 5))" "an integer")
               ("DrawText p '((1 2 3 \"a\" 6))" "from 0 to 5")
               ("DrawWrappedText p '((1 2 3 4 \"a\" 3))" "from 0 to 2")
               ("DrawPoint p 1 2" "too few")
               ("DrawLine Demo/Main/Icons nil" "is not a picture box"))
        for message = (nth-value
                       1 (drawings-of
                          (format nil "(vl-catch-all-error-message
                                         (vl-catch-all-apply
                                          '(lambda () (dcl-PictureBox-~A))))"
                                  program)))
        do (is (search part message) "~A: ~S" program message)))

;;; With the real renderer

(test the-qt-renderer-draws-and-measures
  (call-with-user
   '((:drag "Main" "Pic" 5 6 7 8) (:select "Main" "Icons" 2)
     (:drag "Main" "Split" 3 50 -7 50) (:key "Main" :enter))
   (lambda ()
     (let ((said
             (with-output-to-string (*standard-output*)
               (evaluate
                "(setq trace nil painted 0)
                 (defun note (x) (setq trace (append trace (list x))))
                 (defun c:Main#OnInitialize (/)
                   (note (dcl-Control-GetWidth Demo/Main/Pic))
                   (dcl-Control-SetAutoSize Demo/Main/Pic T))
                 (defun c:Main/Pic#OnPaint (focus / size)
                   (setq painted (1+ painted))
                   (dcl-PictureBox-DrawText Demo/Main/Pic '((1 1 1 \"abc\" 0)))
                   (dcl-PictureBox-PaintPicture Demo/Main/Pic '((0 0 100 T T)))
                   (setq size (dcl-PictureBox-GetTextExtent Demo/Main/Pic \"abc\")
                         empty (dcl-PictureBox-GetTextExtent Demo/Main/Pic \"\")
                         loaded (dcl-PictureBox-LoadPictureFile Demo/Main/Hidden
                                                                \"no-such.png\"))
                   (if (and (< 3 (car size)) (< 3 (cadr size))) (setq wide T)))
                 (defun c:Main/Pic#OnMouseDown (button flags x y /)
                   (note (list button flags x y
                               (dcl-Control-GetWidth Demo/Main/Pic)
                               (dcl-Control-GetHeight Demo/Main/Pic))))
                 (defun c:Main/Icons#OnSelChanged (index text /)
                   (note (list index text)))
                 (defun c:Main/Split#OnSplitterMoved (x y width height /)
                   (setq moved (list x y width height)))
                 (dcl-Form-Show Demo/Main)"))))
       ;; the renderer has refused nothing
       (is (string= "" said)))
     (is (equal '(50 (1 1 5 6 32 16) (2 "three")) (evaluate "trace")))
     (is (equal '(t nil t 0) (evaluate "(list wide loaded (< 0 painted) (car empty))")))
     (is (equal '((220 0 6 200) 220)
                (evaluate "(list moved (dcl-Control-GetLeft \"Demo\" \"Main\" \"Split\"))"))))
   (pictures-project)))

(test the-qt-renderer-loads-a-picture-file
  (uiop:with-temporary-file (:pathname file :stream out :type "bmp"
                             :element-type '(unsigned-byte 8))
    (write-sequence (octets (bitmap 9 7)) out)
    (close out)
    (call-with-user
     '((:key "Main" :enter))
     (lambda ()
       (evaluate (format nil "(defun c:Main#OnInitialize (/)
                                (setq loaded (dcl-PictureBox-LoadPictureFile
                                               Demo/Main/Pic ~S T)))
                              (dcl-Form-Show Demo/Main)"
                         (substitute #\/ #\\ (uiop:native-namestring file))))
       (is (eq t (evaluate "loaded"))))
     (pictures-project))))
