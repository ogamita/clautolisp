;;;; saved-projects-tests.lisp -- projects the program has changed and saves, and
;;;; the pictures it gives them.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun noise (count)
  "COUNT octets that do not compress, always the same."
  (loop with x = 12345
        repeat count
        do (setf x (mod (+ (* x 1103515245) 12345) (ash 1 31)))
        collect (ldb (byte 8 16) x)))

(test what-is-compressed-is-found-again
  (dolist (octets (list '() '(7) '(1 2) '(1 2 3)
                        (make-list 1000 :initial-element 0)
                        (loop for i below 70000 collect (mod (* i i) 251))
                        (noise 5000)
                        (append (noise 40000) (noise 40000)) ; too far to copy
                        (append (noise 600) (noise 600))))
    (let* ((octets (octets octets))
           (packed (clautolisp.autolisp-opendcl::zlib-compress octets)))
      (is (equalp octets (clautolisp.autolisp-opendcl::zlib-uncompress
                          packed 0 (length octets))))
      (is (< (length packed) (+ 20 (floor (* 9 (length octets)) 8))))))
  (is (> 40 (length (clautolisp.autolisp-opendcl::zlib-compress
                     (octets (make-list 1000 :initial-element 0)))))))

(test values-are-written-as-they-are-read
  (loop for (type value) in `((1 -5) (5 3) (7 100) (2 "") (2 "h\"é€") (2 ,(string (code-char #x1F600)))
                              (2 ,(make-string 300 :initial-element #\a))
                              (2 ,(make-string 70000 :initial-element #\b))
                              (3 0d0) (3 -1.5d0) (3 3.14d0) (3 5d-324) (3 1d300)
                              (4 t) (4 nil) (9 -1) (10 #xFFFFFFFF) (10 5)
                              (11 ("a" "" "b")) (12 (1 -2)) (19 (("a") ())) (20 ((1) (2 3))))
        for octets = (clautolisp.autolisp-opendcl::value-octets type value)
        for tree = (parse (project (list (form 0 "main" "" -1
                                               (list (control 1 1 (list (property 50 type octets))))))
                                   '()))
        for form = (first (getf (rest tree) :forms))
        do (is (equal value (cdr (first (getf (rest form) :properties)))) "~S ~S" type value))
  (is (null (clautolisp.autolisp-opendcl::value-octets 1 "a")))
  (is (null (clautolisp.autolisp-opendcl::value-octets 1 (ash 1 40))))
  (is (null (clautolisp.autolisp-opendcl::value-octets 18 '("a")))))

(defun rich-project (&rest options)
  (flet ((picture (id type &rest data) (list (u 4 8) (u 4 id) (u 2 type) data)))
    (apply #'project
           (list (form 1 "main" "" -1
                       (list (control 1 1 (list (name-property "Main")
                                                (text-property "TitleBarText" "Hello")
                                                (integer-property "Width" 300)
                                                (integer-property "Height" 200)))
                             (control 13 2 (list* (name-property "Box")
                                                  (picture-property "Picture" 103)
                                                  (placed 0 0 50 50)))
                             (control 6 3 (list* (name-property "Line")
                                                 (text-property "Text" "one")
                                                 (placed 0 60 50 20)))))
                 (form 1 "other" "" -1
                       (list (control 1 1 (list (name-property "Other")
                                                (text-property "TitleBarText" "Hello"))))))
           (list (picture 101 3 (images 1 16 16))
                 (picture 103 1 (make-list 18 :initial-element 0)
                          (u 4 #x746C) (u 4 (length (octets (bitmap 9 5)))) (bitmap 9 5)))
           options)))

(defun picture-property (name id)
  (property (property-number name) 7 (u 4 id)))

(defun call-with-file (type octets function)
  "Call FUNCTION with the name of a file that holds OCTETS, if any."
  (uiop:with-temporary-file (:pathname file :type type)
    (when octets
      (with-open-file (out file :direction :output :if-exists :supersede
                                :element-type '(unsigned-byte 8))
        (write-sequence octets out)))
    (funcall function (uiop:native-namestring file))))

(defun octets-of-file (file)
  (clautolisp.autolisp-opendcl::file-octets (uiop:parse-native-namestring file)))

(defun after-saving (program &rest options)
  "The value of PROGRAM, where file is the name of a file; the tree of the project it
has put there, and its octets."
  (call-with-file
   (getf options :type "odcl") nil
   (lambda (file)
     (call-with-opendcl
      :none
      (lambda ()
        (evaluate (format nil "(dcl-Project-Load project) (setq file ~S)" file))
        (let ((value (let ((*standard-output* (make-broadcast-stream)))
                       (evaluate program))))
          (multiple-value-bind (tree octets)
              (ignore-errors
               (clautolisp.autolisp-opendcl::read-project-file
                (uiop:parse-native-namestring file)))
            (values value tree octets))))
      (apply #'rich-project (uiop:remove-plist-key :type options))))))

(test a-project-is-saved-as-it-is-now
  ;; unchanged: the same file
  (multiple-value-bind (value tree octets)
      (after-saving "(dcl-Project-SaveAs \"Demo\" file)")
    (declare (ignore tree))
    (is (eq t value))
    (is (equalp (odcl-file (rich-project)) octets)))
  (multiple-value-bind (value tree octets)
      (after-saving "(progn (dcl-Control-SetText \"Demo\" \"Main\" \"Line\" \"twenty two\")
                            (dcl-Control-SetTitleBarText \"Demo\" \"Other\" \"é\")
                            (dcl-Control-SetWidth \"Demo\" \"Main\" 400)
                            (dcl-Project-SaveAs \"Demo\" file))")
    (is (eq t value))
    (is (not (equalp (odcl-file (rich-project)) octets)))
    ;; nothing else has changed
    (let ((expected (clautolisp.autolisp-opendcl:parse-opendcl-project
                     (odcl-file (rich-project)))))
      (labels ((form (n) (rest (nth n (getf (rest expected) :forms))))
               (put (properties name value)
                 (setf (cdr (assoc name properties :test #'string=)) value)))
        (put (getf (form 0) :properties) "Width" 400)
        (put (getf (form 1) :properties) "TitleBarText" "é")
        (put (getf (rest (second (getf (form 0) :controls))) :properties)
             "Text" "twenty two"))
      (is (equalp expected tree)))))

(test a-project-is-saved-as-lisp
  (multiple-value-bind (value tree octets)
      (after-saving "(progn (dcl-Control-SetText \"Demo\" \"Main\" \"Line\" \"x\")
                            (dcl-Project-SaveAs \"Demo\" file))"
                    :type "odcl.lsp")
    (declare (ignore octets))
    (is (eq t value))
    (is (equal "Demo" (getf (rest tree) :name))))
  (call-with-file
   "lsp" nil
   (lambda (file)
     (call-with-opendcl
      :none
      (lambda ()
        (evaluate (format nil "(dcl-Project-Load project) (setq file ~S)
                               (dcl-Project-SaveAs \"Demo\" file)" file))
        (let ((lines (uiop:split-string (map 'string #'code-char (octets-of-file file))
                                        :separator '(#\Newline))))
          (is (uiop:string-prefix-p "'(\"" (first lines)))
          (is (every (lambda (line) (and (= 76 (count-if #'clautolisp-digit-p line))
                                         (char= #\Return (char line (1- (length line))))))
                     (butlast lines)))
          (is (uiop:string-suffix-p (first (last lines)) "\")")))
        ;; it is AutoLISP, which gives the project
        (is (equal "New" (evaluate "(dcl-Project-Import (load file) \"\" \"New\")"))))
      (rich-project)))))

(defun clautolisp-digit-p (character)
  (find character clautolisp.autolisp-opendcl::*base64-digits*))

(test a-project-is-exported-as-it-is-now
  (is (equal '("Copy" "two" "one")
             (after-saving "(progn
                (setq before (dcl-Project-Export \"Demo\"))
                (dcl-Control-SetText \"Demo\" \"Main\" \"Line\" \"two\")
                (list (dcl-Project-Import (dcl-Project-Export \"Demo\") \"\" \"Copy\")
                      (dcl-Control-GetText \"Copy\" \"Main\" \"Line\")
                      (progn (dcl-Project-Import before \"\" \"Copy\")
                             (dcl-Control-GetText \"Copy\" \"Main\" \"Line\"))))")))
  ;; with its new password and its new key
  (multiple-value-bind (value tree)
      (after-saving "(progn (dcl-Project-Import (dcl-Project-Export \"Demo\") \"pw\" \"Copy\")
                            (dcl-Project-SaveAs \"Copy\" file \"pw\"))")
    (is (eq t value))
    (is (equal '("Copy" t) (list (getf (rest tree) :name) (getf (rest tree) :protected))))))

(test the-password-of-a-file-is-checked
  (is (equal '(nil nil t 2)
             (after-saving "(list (dcl-Project-SaveAs \"Demo\" file)
                                  (dcl-Project-SaveAs \"Demo\" file \"Secret\")
                                  (dcl-Project-SaveAs \"Demo\" file \"secret\")
                                  (length (dcl-Project-GetForms \"Demo\" \"secret\")))"
                           :password "secret")))
  (is (null (after-saving "(dcl-Project-SaveAs \"Demo\" (strcat file \"/no/such\"))"))))

;;; Pictures

(defvar *interlace* 0)

(defun png (width height depth kind rows &rest chunks)
  "A PNG file. ROWS are lists of octets, each with its filter."
  (flet ((chunk (type data)
           (let ((data (octets data)))
             (list (big-endian 4 (length data)) (map 'list #'char-code type) data
                   (u 4 0)))))
    (octets #x89 #x50 #x4E #x47 13 10 26 10
            (chunk "IHDR" (list (big-endian 4 width) (big-endian 4 height) depth kind 0 0
                                *interlace*))
            (loop for (type data) in chunks collect (chunk type data))
            (chunk "IDAT" (zlib-stored (octets rows)))
            (chunk "IEND" '()))))

(defun pixel-list (octets)
  "The pixels of a PNG, (BLUE GREEN RED ALPHA) each."
  (let ((all (clautolisp.autolisp-opendcl::pixels-octets
              (clautolisp.autolisp-opendcl::png-pixels octets))))
    (loop for i from 0 below (length all) by 4
          collect (coerce (subseq all i (+ i 4)) 'list))))

(test interlaced-png-files-are-read
  ;; 3 by 3: the passes 1, 4, 5, 6 and 7, each with filters of its own
  (let ((*interlace* 1))
    (is (equal '(1 2 3 4 5 6 7 8 9)
               (mapcar #'first
                       (pixel-list (png 3 3 8 0 '((0 1) (2 3) (1 7 2) (0 2) (2 6)
                                                  (0 4 5 6)))))))
    ;; less than an octet for each pixel, and a single pixel
    (is (equal '(255 0 0 255 255 0)
               (mapcar #'first
                       (pixel-list (png 3 2 1 0 '((0 #x80) (0 0) (0 0) (0 #b11000000)))))))
    (is (equal '((3 2 1 4)) (pixel-list (png 1 1 8 6 '((0 1 2 3 4))))))
    (is (eq :refused (handler-case (pixel-list (png 3 3 8 0 '((0 1) (0 3))))
                       (clautolisp.autolisp-opendcl::image-file-error () :refused))))))

(test png-files-are-read
  ;; the filters
  (is (equal '((3 2 1 255) (6 4 2 255) (3 2 1 255) (6 4 2 255) (4 3 2 255) (7 5 3 255)
               (5 4 3 255) (10 7 5 255) (6 5 4 255) (11 8 6 255))
             (pixel-list (png 2 5 8 2 '((1 1 2 3 1 2 3) (2 0 0 0 0 0 0) (4 1 1 1 1 1 1)
                                        (3 2 3 3 2 3 4) (2 1 1 1 1 1 1))))))
  (is (equal '((9 9 9 128)) (pixel-list (png 1 1 8 4 '((0 9 128))))))
  (is (equal '((3 2 1 4)) (pixel-list (png 1 1 8 6 '((0 1 2 3 4))))))
  (is (equal '((3 2 1 4)) (pixel-list (png 1 1 16 6 '((0 1 9 2 9 3 9 4 9))))))
  (is (equal '((255 255 255 255) (0 0 0 0) (255 255 255 255))
             (pixel-list (png 3 1 1 0 '((0 #b10100000)) '("tRNS" (0 0))))))
  (is (equal '((85 85 85 255) (170 170 170 255)) (pixel-list (png 2 1 2 0 '((0 #b01100000))))))
  (is (equal '((6 5 4 255) (3 2 1 7))
             (pixel-list (png 2 1 4 3 '((0 #x10)) '("PLTE" (1 2 3 4 5 6)) '("tRNS" (7))))))
  (dolist (bad (list (subseq (png 1 1 8 0 '((0 9))) 0 40)
                     (png 1 1 8 5 '((0 9))) (png 1 1 8 3 '((0 9)))
                     (png 1 1 8 3 '((0 9)) '("PLTE" (1 2 3)))
                     (png 9 9 8 0 '((0 9))) (png 1 1 8 0 '((8 9)))
                     (png 0 1 8 0 '((0 9)))))
    (is (eq :refused (handler-case (pixel-list bad)
                       (clautolisp.autolisp-opendcl::image-file-error () :refused))))))

(defun icon (&rest images)
  "An .ico file with images of 1, 24 or 32 bits: (WIDTH DEPTH ROWS MASK)."
  (let ((position (+ 6 (* 16 (length images)))) (entries '()) (parts '()))
    (loop for (width depth rows mask) in images
          for part = (octets (u 4 40) (u 4 width) (u 4 (* 2 width)) (u 2 1) (u 2 depth)
                             (make-list 24 :initial-element 0)
                             (when (= depth 1) '(0 0 0 0 1 2 3 0))
                             rows mask)
          do (push (list width width 0 0 (u 2 1) (u 2 depth) (u 4 (length part))
                         (u 4 position))
                   entries)
             (push part parts)
             (incf position (length part)))
    (octets 0 0 1 0 (u 2 (length images)) (nreverse entries) (nreverse parts))))

(defun icon-pixel-list (octets)
  (coerce (clautolisp.autolisp-opendcl::pixels-octets
           (clautolisp.autolisp-opendcl::icon-pixels octets))
          'list))

(test icons-are-read-and-written
  (let ((two-colours '(2 1 ((#b01000000 0 0 0) (#b10000000 0 0 0))
                       ((#b10000000 0 0 0) (0 0 0 0))))
        (full '(2 32 (1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16) (0 0 0 0 0 0 0 0)))
        (large '(40 1 nil nil)))
    (is (equal '(1 2 3 255 0 0 0 255 0 0 0 0 1 2 3 255) (icon-pixel-list (icon two-colours))))
    ;; the one with the most colours
    (is (equal '(9 10 11 12 13 14 15 16 1 2 3 4 5 6 7 8)
               (icon-pixel-list (icon two-colours full))))
    ;; the one nearest to 32, which is cut short
    (fiveam:signals clautolisp.autolisp-opendcl::image-file-error
      (icon-pixel-list (icon full large)))
    ;; through an image list and back
    (dolist (one (list two-colours full))
      (let* ((pixels (clautolisp.autolisp-opendcl::icon-pixels (icon one)))
             (list (clautolisp.autolisp-opendcl::pixels-image-list pixels)))
        (is (equalp (clautolisp.autolisp-opendcl::pixels-octets pixels)
                    (clautolisp.autolisp-opendcl::pixels-octets
                     (clautolisp.autolisp-opendcl::icon-pixels
                      (clautolisp.autolisp-opendcl::icon-file list)))))))))

(test the-sizes-of-pictures-are-known
  (flet ((size (&rest octets)
           (clautolisp.autolisp-opendcl::image-size (octets octets))))
    (is (equal '(9 5) (size (bitmap 9 5))))
    (is (equal '(300 2) (size (map 'list #'char-code "GIF89a") (u 2 300) (u 2 2))))
    (is (equal '(300 2) (size #xFF #xD8 #xFF #xE0 0 4 1 2 #xFF #xC0 0 11 8 0 2 1 44 0)))
    (is (null (size #xFF #xD8 #xFF #xE0 0 4 1 2)))
    (is (null (size (map 'list #'char-code "hello"))))))

(defun after-set-picture (octets program)
  "PROGRAM's value, once a file holds OCTETS, whose name is new; what was saved in
file."
  (call-with-file "img" octets
                  (lambda (name)
                    (after-saving (format nil "(progn (setq new ~S) ~A)" name program)))))

(test pictures-are-added-replaced-and-deleted
  (flet ((pictures (tree)
           (loop for picture in (getf (rest tree) :pictures)
                 collect (list (getf (rest picture) :id) (getf (rest picture) :type)
                               (clautolisp.autolisp-opendcl::picture-size picture)))))
    (multiple-value-bind (value tree)
        (after-set-picture (octets (bitmap 3 4))
                           "(list (dcl-Project-SetPicture \"Demo\" 103 new)
                                  (dcl-Project-SetPicture \"Demo\" 7 new)
                                  (dcl-Project-SetPicture \"Demo\" 101 nil)
                                  (dcl-Project-SetPicture \"Demo\" 55 nil)
                                  (dcl-Project-GetPictures \"Demo\")
                                  (dcl-Project-GetPictureSize \"Demo\" 103)
                                  (dcl-Control-GetPicture \"Demo\" \"Main\" \"Box\")
                                  (dcl-Project-SaveAs \"Demo\" file))")
      (is (equal '(t t t t (7 103) (3 4) 103 t) value))
      (is (equal '((7 :bitmap (3 4)) (103 :bitmap (3 4))) (pictures tree)))
      (is (equalp (octets (bitmap 3 4))
                  (getf (rest (first (getf (rest tree) :pictures))) :data))))
    ;; what showed it shows nothing
    (is (equal '(t -1) (after-set-picture
                        nil "(list (dcl-Project-SetPicture \"Demo\" 103 nil)
                                   (dcl-Control-GetPicture \"Demo\" \"Main\" \"Box\"))")))
    ;; a PNG is a bitmap then, an icon an image list, which can be taken out again
    (multiple-value-bind (value tree)
        (after-set-picture (png 2 1 8 6 '((0 1 2 3 255 1 2 3 0)))
                           "(progn (dcl-Project-SetPicture \"Demo\" 9 new)
                                   (dcl-Project-SaveAs \"Demo\" file))")
      (is (eq t value))
      (is (equal '(9 :bitmap (2 1)) (first (pictures tree))))
      (is (equalp #(3 2 1 #xC0 #xC0 #xC0 0 0)
                  (subseq (getf (rest (first (getf (rest tree) :pictures))) :data) 54))))
    (let ((icon (icon '(2 32 (1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16) (0 0 0 0 0 0 0 0)))))
      (multiple-value-bind (value tree)
          (after-set-picture icon "(progn (dcl-Project-SetPicture \"Demo\" 9 new)
                                          (dcl-Project-SaveAs \"Demo\" file))")
        (is (eq t value))
        (is (equal '((9 :icon (2 2)) (101 :icon (16 16)) (103 :bitmap (9 5)))
                   (pictures tree))))
      (is (equal '(t t t (2 2))
                 (after-set-picture icon "(list (dcl-Project-SetPicture \"Demo\" 9 new)
                                                (dcl-Project-ExportPicture \"Demo\" 9 new)
                                                (dcl-Project-SetPicture \"Demo\" 10 new)
                                                (dcl-Project-GetPictureSize \"Demo\" 10))"))))
    ;; no picture: the old one stays
    (is (equal '(nil nil (9 5))
               (after-set-picture (octets (map 'list #'char-code "hello"))
                                  "(list (dcl-Project-SetPicture \"Demo\" 103 new)
                                         (dcl-Project-SetPicture \"Demo\" 103 \"/no/such.bmp\")
                                         (dcl-Project-GetPictureSize \"Demo\" 103))")))))

(test the-renderer-gets-the-new-picture
  (call-with-file
   "bmp" (octets (bitmap 3 4))
   (lambda (name)
     (let ((sent nil))
       (call-with-opendcl
        '((:event 1 2 "Clicked" ()))
        (lambda ()
          (evaluate (format nil "(dcl-Project-Load project) (dcl-Form-Show Demo/Main)
                                 (dcl-Project-SetPicture \"Demo\" 103 ~S)
                                 (dcl-Project-SetPicture \"Demo\" 103 nil)" name))
          (setf sent (renderer-messages)))
        (rich-project))
       (let ((sets (remove-if-not (lambda (message)
                                    (or (eq (first message) :picture-set)
                                        (and (eq (first message) :property-set)
                                             (equal (fourth message) "Picture"))))
                                  sent)))
         (is (equal '((:picture-set "Demo" 103) (:property-set 1 2 "Picture" 103)
                      (:picture-set "Demo" 103 nil) (:property-set 1 2 "Picture" -1))
                    (cons (subseq (first sets) 0 3) (rest sets)))))))))

(test projects-are-described
  (call-with-opendcl
   :none
   (lambda ()
     (evaluate "(dcl-Project-Load project)")
     (flet ((lines (program)
              (uiop:split-string
               (string-right-trim '(#\Newline)
                                  (with-output-to-string (*standard-output*)
                                    (assert (eq t (evaluate program)))))
               :separator '(#\Newline))))
       (is (equal '("Demo: Project, version 16 of the format, 2 forms, 2 pictures")
                  (lines "(dcl-Project-Dump \"Demo\")")))
       (let ((lines (lines "(dcl-Project-Dump \"Demo\" T)")))
         (is (member "Demo/Main/Line: TextBox, number 3" lines :test #'string=))
         (is (member "  Text = \"one\"" lines :test #'string=))
         (is (find "Demo/Other: " lines :test #'uiop:string-prefix-p)))))
   (rich-project)))
