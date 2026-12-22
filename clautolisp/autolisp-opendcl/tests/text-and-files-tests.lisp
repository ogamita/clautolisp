;;;; text-and-files-tests.lisp -- text boxes, binary files and image lists.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

;;; Binary files

(defun binary-file (program)
  "What PROGRAM returns, where file is the name of an empty file."
  (call-with-file "bin" '()
                  (lambda (name)
                    (call-with-opendcl
                     :none (lambda ()
                           (evaluate (format nil "(progn (setq file ~S) ~A)" name program)))))))

(test binary-files-give-back-what-was-written
  (is (equal '(t t t t
               (1 -40000 1.5d0 "hé€" nil t) 0 ((1d0 2d0) (1d0 2d0 3d0) (1 (2 "b") (nil))) 0
               nil 1 nil 1 t)
             (binary-file
              "(setq f (dcl-BinFile-Open file \"w\"))
               (setq r (list (= (type f) 'ENAME)
                             (dcl-BinFile-Write f 1 -40000 1.5 \"hé€\" nil T)
                             (dcl-BinFile-Write f '(1.0 2.0) '(1.0 2.0 3.0) '(1 (2 \"b\") (nil)))
                             (dcl-BinFile-Close f))
                     f (dcl-BinFile-Open file \"R\"))
               (append r (list (dcl-BinFile-Read f T) (dcl-BinFile-Check f)
                               (dcl-BinFile-Read f T) (dcl-BinFile-Check f)
                               (dcl-BinFile-Read f T) (dcl-BinFile-Check f)
                               (dcl-BinFile-Read f nil) (dcl-BinFile-Check f)
                               (dcl-BinFile-Close f)))")))
  ;; all at once, and with the old names; a pair stays one
  (is (equal '((0 . "LINE") ((1 . 2) (1 2 . 3)) "end")
             (binary-file
              "(setq f (dcl_OpenBin file \"w\"))
               (dcl_WriteBin f '(0 . \"LINE\") '((1 . 2) (1 2 . 3)))
               (dcl_WriteBin f)
               (dcl_WriteBin f \"end\")
               (dcl_CloseBin f)
               (setq f (dcl_OpenBin file \"r\") r (dcl_ReadBin f nil))
               (dcl_CloseBin f)
               r"))))

(defun read-binary (octets)
  "What two calls to dcl-BinFile-Read make of OCTETS, and the state between them."
  (call-with-file "bin" (octets octets)
                  (lambda (name)
                    (call-with-opendcl
                     :none (lambda ()
                           (evaluate (format nil "(progn (setq f (dcl-BinFile-Open ~S \"r\"))
                                (list (dcl-BinFile-Read f nil) (dcl-BinFile-Check f)))" name)))))))

(test binary-files-have-the-format-of-opendcl
  (flet ((type (number) (u 2 (ldb (byte 16 0) number))))
    (is (equal '((7 "ab" (3 (1 . 2)) (0d0 0d0)) 1)
               (read-binary (list (type 5003) (u 2 7) (type 5005) (wide "ab")
                                  (type 5000) (type -6001)
                                  (type 5016) (type 5010) (u 4 3)
                                  (type 5016) (type 5003) (u 2 1) (type 5003) (u 2 2) (type 5018)
                                  (type 5017)
                                  (type 5002) (make-list 16 :initial-element 0)
                                  (type -6002)))))
    ;; the dot between the two
    (is (equal '(((1 . 2)) 1)
               (read-binary (list (type 5016) (type 5003) (u 2 1) (type 5018)
                                  (type 5003) (u 2 2) (type 5017) (type -6002)))))
    ;; one that its program has not closed, one that is something else
    (is (equal '(nil 1) (read-binary (list (type 5003) (u 2 7) (type -6001)))))
    (is (equal '(nil -1) (read-binary (list (type 12345)))))))

(test binary-files-are-refused
  (is (equal '(nil nil) (binary-file "(list (dcl-BinFile-Open \"/none/none.bin\" \"r\")
                                            (dcl-BinFile-Open \"/none/none.bin\" \"w\"))")))
  (dolist (program '("(dcl-BinFile-Open file \"a\")"
                     "(dcl-BinFile-Read (dcl-BinFile-Open file \"w\") T)"
                     "(dcl-BinFile-Write (dcl-BinFile-Open file \"r\") 1)"
                     "(dcl-BinFile-Write (dcl-BinFile-Open file \"w\") 'a)"
                     "(dcl-BinFile-Check nil)"
                     "(dcl-BinFile-Check Demo/Main)"
                     "(progn (setq f (dcl-BinFile-Open file \"r\")) (dcl-BinFile-Close f)
                             (dcl-BinFile-Check f))"))
    (fiveam:signals clautolisp.autolisp-runtime:autolisp-runtime-error
      (binary-file program))))

(test a-file-is-not-written-in-a-missing-folder
  ;; one that could be made
  (let* ((name (format nil "opendcl-missing-~36R" (random (expt 36 8)
                                                          (make-random-state t))))
         (folder (uiop:ensure-directory-pathname
                  (merge-pathnames name (uiop:temporary-directory)))))
    (is (null (clautolisp.autolisp-opendcl::write-octets
               (uiop:native-namestring (merge-pathnames "a.bin" folder)) #(1 2))))
    (is (null (uiop:directory-exists-p folder)))))

;;; Image lists

(defun two-trees-project ()
  "Two trees: One has two white images of 2 by 2, that nothing hides; Two has none."
  (flet ((tree (id name &rest options)
           (apply #'control 16 id
                  (list (name-property name)
                        (property (property-number "ImageList") 9 (u 2 -1)))
                  options)))
    (project (list (form 1 "main" "" -1
                         (list (control 1 1 (list (name-property "Main")))
                               (tree 2 "One" :images (images 2 2 2))
                               (tree 3 "Two"))))
             '())))

(defun colour-bitmap (width height &rest colours)
  "A .bmp file of 24 bits; each of COLOURS, from the upper left, is (BLUE GREEN RED)."
  (octets #x42 #x4D (u 4 0) (u 4 0) (u 4 54)
          (u 4 40) (u 4 width) (u 4 (- height)) (u 2 1) (u 2 24) (make-list 24 :initial-element 0)
          (loop for row = colours then (nthcdr width row)
                repeat height
                collect (subseq row 0 width)
                collect (make-list (mod (- (* 3 width)) 4) :initial-element 0))))

(defun with-image-file (octets program &optional (function #'evaluate))
  "What FUNCTION returns for PROGRAM, where new is the name of a file with OCTETS, and
one and two are the image lists."
  (call-with-file
   "img" octets
   (lambda (name)
     (call-with-opendcl
      :none
      (lambda ()
        (evaluate "(dcl-Project-Load project)
                   (setq one (dcl-Control-GetImageList \"Demo\" \"Main\" \"One\")
                         two (dcl-Control-GetProperty \"Demo\" \"Main\" \"Two\" \"ImageList\"))")
        (evaluate (format nil "(setq new ~S)" name))
        (funcall function program))
      (two-trees-project)))))

(defun image-list-of-control (name)
  "The pixels of each image of the control NAME, as lists."
  (let ((control (clautolisp.autolisp-opendcl::find-control
                  (clautolisp.autolisp-opendcl::find-form "Demo" "Main") name)))
    (mapcar (lambda (pixels)
              (coerce (clautolisp.autolisp-opendcl::pixels-octets pixels) 'list))
            (clautolisp.autolisp-opendcl::image-list-parts
             (clautolisp.autolisp-opendcl::images-present-value
              (clautolisp.autolisp-opendcl::image-list-of control))))))

(defparameter *some-colours*
  (let ((red '(0 0 255)) (grey '(192 192 192))) (list red grey grey red)))

(test image-lists-change
  (let ((image '(0 0 255 255 192 192 192 0 192 192 192 0 0 0 255 255))
        (black '(0 0 0 255 0 0 0 255 0 0 0 255 0 0 0 255)))
    (with-image-file (apply #'colour-bitmap 2 2 *some-colours*)
      ""
      (lambda (program)
        (declare (ignore program))
        (is (equal '(2 (2 2) 0 (-1 -1) 0 (-1 -1))
                   (evaluate "(list (dcl-ImageList-GetCount one) (dcl-ImageList-GetSize one)
                                    (dcl-ImageList-GetCount two) (dcl-ImageList-GetSize two)
                                    (dcl-ImageList-GetCount nil) (dcl-ImageList-GetSize nil))")))
        ;; added at the end, in place of another, taken away
        (is (equal '(2 3 0 4) (evaluate "(list (dcl-ImageList-SetAt one -1 new)
                                             (dcl-ImageList-SetAt one 3 new)
                                             (dcl-ImageList-SetAt one 0 new 2 2)
                                             (dcl-ImageList-GetCount one))")))
        (is (equal (list image black image image) (image-list-of-control "One")))
        (is (equal '(1 nil nil nil nil 3)
                   (evaluate "(list (dcl-ImageList-SetAt one 1 nil)
                                    (dcl-ImageList-SetAt one 9 nil) (dcl-ImageList-SetAt one -1 nil)
                                    (dcl-ImageList-SetAt one 9 new)
                                    (dcl-ImageList-SetAt one 0 new 16 16)
                                    (dcl-ImageList-GetCount one))")))
        (is (equal (list image image image) (image-list-of-control "One")))
        ;; the first one gives the size, or the program does; the next ones take it
        (is (equal '(0 (4 2)) (evaluate "(list (dcl-ImageList-SetAt two 0 new 4 2)
                                             (dcl-ImageList-GetSize two))")))
        (is (equal '((0 0 255 255 0 0 255 255 192 192 192 0 192 192 192 0
                      192 192 192 0 192 192 192 0 0 0 255 255 0 0 255 255))
                   (image-list-of-control "Two")))
        (is (equal '(0 0 (-1 -1)) (evaluate "(list (dcl-ImageList-SetAt two 0 nil)
                                             (dcl-ImageList-GetCount two)
                                             (dcl-ImageList-GetSize two))")))
        ;; one list for both
        (is (equal '(t t 3 4)
                   (evaluate "(list (dcl-Control-SetImageList \"Demo\" \"Main\" \"Two\" one)
                                    (equal one (dcl-Control-GetImageList \"Demo\" \"Main\" \"Two\"))
                                    (dcl-ImageList-SetAt one -1 new)
                                    (dcl-ImageList-GetCount
                                      (dcl-Control-GetImageList \"Demo\" \"Main\" \"Two\")))")))
        (dolist (program '("(dcl-ImageList-SetAt nil 0 new)" "(dcl-ImageList-GetCount \"a\")"
                           "(dcl-ImageList-GetCount Demo/Main)"
                           "(dcl-Control-SetImageList \"Demo\" \"Main\" \"Two\" nil)"
                           "(dcl-Control-GetCaption one)"))
          (fiveam:signals clautolisp.autolisp-runtime:autolisp-runtime-error
            (evaluate program)))
        ;; no file, no list
        (is (null (evaluate "(dcl-ImageList-SetAt one 0 \"/none.bmp\")")))
        (evaluate "(dcl-Project-Unload \"Demo\" T)")
        (fiveam:signals clautolisp.autolisp-runtime:autolisp-runtime-error
          (evaluate "(dcl-ImageList-GetCount one)"))))))

(test changed-image-lists-are-saved
  (multiple-value-bind (value image)
      (with-image-file (apply #'colour-bitmap 2 2 *some-colours*)
        "(list (dcl-ImageList-SetAt one 1 nil) (dcl-ImageList-SetAt two 0 new)
               (dcl-Project-Export \"Demo\"))"
        (lambda (program) (values (evaluate program) (image-list-of-control "Two"))))
    (is (equal '(1 0) (subseq value 0 2)))
    (let* ((tree (parse-opendcl-project
                  (clautolisp.autolisp-opendcl::project-text-octets (third value))))
           (controls (getf (rest (first (getf (rest tree) :forms))) :controls))
           (lists (mapcar (lambda (control) (getf (rest control) :image-list)) controls)))
      (is (equal '((1 2 2) (1 2 2))
                 (loop for list in lists
                       collect (loop for key in '(:count :width :height)
                                     collect (getf (rest list) key)))))
      (is (equal image
                 (mapcar (lambda (pixels)
                           (coerce (clautolisp.autolisp-opendcl::pixels-octets pixels) 'list))
                         (clautolisp.autolisp-opendcl::image-list-parts (second lists))))))))

(test bitmaps-of-16-bits-are-read
  (is (equal '(255 0 0 255 0 255 0 255 0 0 132 255 255 255 255 255)
             (coerce (clautolisp.autolisp-opendcl::pixels-octets
                      (clautolisp.autolisp-opendcl::dib-pixels
                       (octets (u 4 40) (u 4 2) (u 4 -2) (u 2 1) (u 2 16)
                               (make-list 24 :initial-element 0)
                               (u 2 #x1F) (u 2 #x3E0) (u 2 #x4000) (u 2 #x7FFF))
                       0))
                     'list))))

;;; GIF

(defun gif (width height blocks &key (flags 0) hidden)
  "A GIF of four colours, whose BLOCKS are those of its image."
  (octets (map 'list #'char-code "GIF89a") (u 2 width) (u 2 height) #x81 0 0
          '(0 0 0 255 0 0 0 255 0 0 0 255)
          '(#x21 #xFE 2 65 66 0)
          (when hidden (list #x21 #xF9 4 1 0 0 hidden 0))
          #x2C (u 2 0) (u 2 0) (u 2 width) (u 2 height) flags
          2 blocks 0 #x3B))

(defun gif-colours (octets)
  "The colour of each pixel, a letter, or NIL for those that are not seen."
  (loop with pixels = (clautolisp.autolisp-opendcl::pixels-octets
                       (clautolisp.autolisp-opendcl::gif-pixels octets))
        for i from 0 below (length pixels) by 4
        collect (and (plusp (aref pixels (+ i 3)))
                     (cond ((plusp (aref pixels i)) 'b)
                           ((plusp (aref pixels (+ i 1))) 'g)
                           ((plusp (aref pixels (+ i 2))) 'r)
                           (t 'k)))))

(defun packed (&rest codes)
  "The octets of CODES, each a list of a number and its bits, as one block."
  (let ((bits 0) (size 0))
    (loop for (code width) in codes
          do (setf bits (logior bits (ash code size)))
             (incf size width))
    (list (ceiling size 8) (u (ceiling size 8) bits))))

(test gif-files-are-read
  ;; clear, 1, the code being made, then the last one before
  (let ((ones (packed '(4 3) '(1 3) '(6 3) '(1 3) '(5 3))))
    (is (equal '(r r r r) (gif-colours (gif 2 2 ones))))
    (is (equal '(nil nil nil nil) (gif-colours (gif 2 2 ones :hidden 1)))))
  (let ((rows (packed '(4 3) '(0 3) '(1 3) '(2 3) '(3 4) '(5 4))))
    (is (equal '(k r g b) (gif-colours (gif 1 4 rows))))
    ;; the rows 0, 2, 1, 3 of four
    (is (equal '(k g r b) (gif-colours (gif 1 4 rows :flags #x40)))))
  (dolist (blocks (list (packed '(4 3) '(1 3)) (packed '(4 3) '(7 3)) (packed '(6 3)) '(9 1)))
    (fiveam:signals clautolisp.autolisp-opendcl::image-file-error
      (gif-colours (gif 2 2 blocks)))))

;;; With a renderer

(test changed-image-lists-are-shown
  (call-with-file
   "img" (apply #'colour-bitmap 2 2 *some-colours*)
   (lambda (name)
     (call-with-opendcl
      '((:opendcl-hello 1 (:modal :modeless)) (:reply 1 (:ok (1 2 3 4))))
      (lambda ()
        (evaluate (format nil "(progn (setq new ~S) (dcl-Project-Load project)
                                      (setq two (dcl-Control-GetImageList \"Demo\" \"Main\" \"Two\"))
                                      (dcl-ImageList-SetAt two 0 new) (dcl-ImageList-SetAt two 1 new)
                                      (dcl-Form-Show Demo/Main)
                                      (dcl-ImageList-SetAt two 1 nil) (dcl-ImageList-SetAt two 0 nil)
                                      (dcl-Control-SetProperty Demo/Main/Two \"ImageList\"
                                        (dcl-Control-GetImageList Demo/Main/One))
                                      (dcl-Control-GetPos Demo/Main))"
                          name))
        ;; the list as it is when something else is sent
        (is (equal '((3 2) (3 2))
                   (loop for message in (renderer-messages)
                         when (and (eq (first message) :property-set)
                                   (equal (fourth message) "ImageList"))
                           collect (list (third message)
                                         (getf (rest (fifth message)) :count))))))
      (project (list (form 1 "main" "" -1
                           (list (control 1 1 (list (name-property "Main")))
                                 (control 16 2 (list (name-property "One")
                                                     (property (property-number "ImageList") 9
                                                               (u 2 -1)))
                                          :images (images 2 2 2))
                                 (control 16 3 (list (name-property "Two")
                                                     (property (property-number "ImageList") 9
                                                               (u 2 -1)))))))
               '())))))

(test text-boxes-have-functions
  (call-with-user
   '((:click "Main" "Go"))
   (lambda ()
     (evaluate "(defun c:Main/Go#OnClicked (/ b)
                  (setq b Demo/Main/Name)
                  (dcl-Control-SetText b \"some text\")
                  (setq r (list (dcl-TextBox-GetModify b)
                                (dcl-TextBox-SetSel b 0 4) (dcl-TextBox-GetSel b)
                                (dcl-TextBox-ReplaceSel b \"more\")
                                (dcl-TextBox-IsModified b)
                                (dcl-TextBox-GetLineCount b) (dcl-TextBox-GetLine b 0)
                                (dcl-TextBox-GetLineLength b 0)
                                (dcl-TextBox-GetFirstVisibleLine b) (dcl-TextBox-LineScroll b 1)
                                (dcl-TextBox-SetTabStops b 8)
                                (dcl-TextBox-SetFilter b \"01\") (dcl-TextBox-GetFilter b)
                                (dcl-Control-GetText b)
                                (dcl-TextBox-Undo b) (dcl-TextBox-SetSel b -1 0 T)
                                (dcl-Control-GetText b)))
                  (dcl-Form-Close Demo/Main 7))
                (dcl-Form-Show Demo/Main)")
     (is (equal '(nil t (4 0) t t 1 "more text" 9 0 t nil t "01" "more text" t t "some text")
                (evaluate "r"))))))
