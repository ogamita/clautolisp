;;;; project-reader-tests.lisp -- the .odcl reader: envelope, records, and
;;;; what it says of files it cannot read.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun demo-forms ()
  (list
   (form 0 "form-one" "" -1
         (list
          (control 1 1 (list (property 1 2 (wide "Main"))
                             (property 6 2 (wide (format nil "~C~C"
                                                         (code-char #xE9)
                                                         (code-char #x1F600))))
                             (property 12 6 (wide "c:Main#OnClicked"))))
          (control 3 2 (list (property 1 2 (narrow "OkButton"))
                             (property 6 2 (narrow "E&xit"))
                             (property 12 6 (narrow ""))))))
   (form 4 "form-two" "form-one" 3
         (list (control 1 1 (list (property 1 2 (wide "Page")))))
         :version 9)))

(defun parse (octets &rest arguments)
  (parse-opendcl-project (apply #'odcl-file octets arguments)))

(defun properties-read (&rest properties)
  "The (name . value) pairs read for one control that has PROPERTIES."
  (let ((tree (parse (project (list (form 0 "f" "" -1
                                          (list (control 1 1 properties))))
                              '()))))
    (getf (rest (first (getf (rest tree) :forms))) :properties)))

(defun error-code (function)
  "The code of the OPENDCL-PROJECT-ERROR FUNCTION signals, or what it returned."
  (handler-case (funcall function)
    (opendcl-project-error (condition)
      (opendcl-project-error-code condition))))

(test a-project-becomes-a-tree
  (let ((caption (coerce (list (code-char #xE9) (code-char #x1F600)) 'string)))
    (is (equal
         `(:project
           :name "Demo" :version 16 :lisp-file nil :protected nil
           :forms
           ((:form :type :modal :name "Main" :id "form-one" :parent nil
                   :tab-index -1 :properties (("Caption" . ,caption))
                   :events (("Clicked" . "c:Main#OnClicked"))
                   :controls ((:control :type :text-button :id 2
                                        :name "OkButton"
                                        :properties (("Caption" . "E&xit"))
                                        :events ())))
            (:form :type :tab-page :name "Page" :id "form-two"
                   :parent "form-one" :tab-index 3 :properties () :events ()
                   :controls ()))
           :pictures ())
         (parse (project (demo-forms) '()))))))

(test a-project-is-read-from-its-file
  (uiop:with-temporary-file (:pathname pathname :stream out
                             :element-type '(unsigned-byte 8) :type "odcl")
    (write-sequence (odcl-file (project (demo-forms) '() :name "On disk")) out)
    (close out)
    (is (equal "On disk"
               (getf (rest (read-opendcl-project pathname)) :name)))))

(test a-password-is-noted-and-not-shown
  (let ((tree (parse (project '() '() :password "hunter2" :lisp-file "a.lsp"))))
    (is (eq t (getf (rest tree) :protected)))
    (is (equal "a.lsp" (getf (rest tree) :lisp-file)))
    (is (not (search "hunter2" (prin1-to-string tree))))))

(test every-type-of-property-value-is-read
  (is (equal '(("Caption" . -5)) (properties-read (property 6 1 (u 4 -5)))))
  (is (equal '(("Caption" . 1.5d0))
             (properties-read (property 6 3 (u 8 #x3FF8000000000000)))))
  (is (equal '(("Caption" . -0.1d0))
             (properties-read (property 6 3 (u 8 #xBFB999999999999A)))))
  (is (equal '(("Caption" . t) ("Caption" . nil))
             (properties-read (property 6 4 (u 4 1)) (property 6 4 (u 4 0)))))
  (is (equal '(("Caption" . 7) ("Caption" . 100))
             (properties-read (property 6 5 (u 4 7)) (property 6 7 (u 4 100)))))
  (is (equal '(("Caption" . nil) ("Caption" . -1))
             (properties-read (property 6 8) (property 6 9 (u 2 -1)))))
  (is (equal '(("Caption" . #x8000000F))
             (properties-read (property 6 10 (u 4 #x8000000F)))))
  (is (equal '(("Caption" "a" "b") ("Caption" 1 -2))
             (properties-read
              (property 6 11 (u 4 2) (wide "a") (narrow "b"))
              (property 6 12 (u 4 2) (u 4 1) (u 4 -2)))))
  (is (equal '(("Caption" ("a") ()) ("Caption" (3)))
             (properties-read
              (property 6 19 (u 4 2) (u 4 1) (wide "a") (u 4 0))
              (property 6 20 (u 4 1) (u 4 1) (u 4 3))))))

(test a-property-without-a-public-name-keeps-its-number
  (is (equal "#9999" (opendcl-property-name 9999)))
  (is (equal '(("#9999" . 1)) (properties-read (property 9999 1 (u 4 1))))))

(test texts-of-every-length-are-read
  (dolist (length '(0 1 254 255 256 65533 65534 65535 70000))
    (let ((text (make-string length :initial-element #\a)))
      (is (equal `(("Caption" . ,text) ("Caption" . ,text))
                 (properties-read (property 6 2 (narrow text))
                                  (property 6 2 (wide text))))
          "a text of ~D characters" length))))

(test images-and-pictures-are-read
  (let* ((tree (parse
                (project
                 (list (form 6 "f" "" -1
                             (list (control 1 1 '())
                                   (control 26 2 '()
                                            :images (images 3 16 15 :mask t
                                                            :more-overlays t)))))
                 (list (list (u 4 8) (u 4 100) (u 2 3) (images 1 32 32))
                       (list (u 4 8) (u 4 101) (u 2 1) (u 2 9)
                             (make-list 16 :initial-element 1)
                             #x6C #x74 0 0 (u 4 3) 10 20 30)))))
         (form (first (getf (rest tree) :forms)))
         (list-view (first (getf (rest form) :controls)))
         (images (rest (getf (rest list-view) :image-list)))
         (pictures (getf (rest tree) :pictures)))
    (is (eq :palette (getf (rest form) :type)))
    (is (eq :list-view (getf (rest list-view) :type)))
    (is (equal '(3 16 15) (list (getf images :count) (getf images :width)
                                (getf images :height))))
    (is (equalp (octets (bitmap 48 15)) (getf images :image)))
    (is (equalp (octets (bitmap 48 15)) (getf images :mask)))
    (is (equal '((100 :icon) (101 :bitmap))
               (loop for (nil . picture) in pictures
                     collect (list (getf picture :id) (getf picture :type)))))
    (is (null (getf (rest (getf (rest (first pictures)) :image-list)) :mask)))
    (is (equalp #(10 20 30) (getf (rest (second pictures)) :data)))))

(test an-activex-control-is-read
  (let* ((member (list 2 (u 4 5) (wide "Value") (wide "") (u 2 3) 0 0
                       (make-list 16 :initial-element 0)
                       (u 2 1) (u 2 1) (u 4 0)
                       (wide "one") (u 2 3) (u 4 1)
                       (u 2 3) (wide "index") (make-list 16 :initial-element 0)))
         (tree (parse
                (project
                 (list (form 1 "f" "" -1
                             (list (control 1 1 '())
                                   (control
                                    29 2
                                    (list (property 200 14 (wide "Value")
                                                    2 1 member 0 0 0 0 0))
                                    :active-x
                                    (list (u 4 1)
                                          (loop for i from 1 to 16 collect i)
                                          (wide "Some.Control") (wide "key")
                                          1 (u 4 2) 8 9)))))
                 '())))
         (form (first (getf (rest tree) :forms)))
         (control (rest (first (getf (rest form) :controls))))
         (active-x (getf control :active-x)))
    (is (equal '(("Value" "Value")) (getf control :properties)))
    (is (equal "04030201-0605-0807-090a-0b0c0d0e0f10"
               (getf active-x :class-id)))
    (is (equal "Some.Control" (getf active-x :program-id)))
    (is (equalp #(8 9) (getf active-x :state)))))

(test an-unscrambled-project-is-read
  (is (equal "Demo" (getf (rest (parse (project '() '()) :flags 1)) :name))))

;;; The two kinds of compressed blocks, made with zlib.

(defparameter *fixed-block*
  '#(120 1 75 206 73 44 45 201 207 201 44 46 80 40 74 77 76 41 86 240 47 72
    205 115 113 246 81 40 40 202 207 74 77 46 41 214 83 72 30 90 74 0 228 113
    76 201))

(defparameter *dynamic-block*
  '#(120 218 37 80 187 1 68 49 8 234 157 194 213 192 111 178 255 0 71 222 165
    160 144 32 32 13 125 129 27 70 94 179 59 32 124 32 76 196 157 157 131 134
    120 198 230 250 180 45 11 193 50 48 82 243 43 122 129 92 1 166 44 252 41
    1 241 155 1 84 53 102 142 143 193 99 153 27 158 86 216 130 76 234 116 135
    220 209 113 178 216 172 142 212 28 233 148 7 247 233 121 8 65 16 112 205
    162 158 99 122 156 222 231 186 138 122 125 141 56 111 243 115 255 126 74
    123 65 79 213 177 183 7 97 202 74 190 100 84 48 53 13 134 251 226 22 254
    79 73 220 111 169 96 207 100 43 193 190 34 239 36 125 108 240 3 148 0 106
    81))

(defparameter *dynamic-text*
  '#(98 10 97 102 106 97 97 106 99 10 98 98 106 10 10 106 103 97 98 97 32 103
    97 97 98 97 100 97 99 106 103 104 103 105 97 102 97 97 97 106 98 99 104
    100 104 32 103 102 10 104 98 101 97 99 98 101 10 97 98 99 100 97 97 106
    106 97 102 97 104 97 97 100 104 104 97 97 97 103 101 10 99 32 98 97 100
    97 97 97 10 97 98 104 100 99 97 97 101 101 102 97 103 103 105 32 103 10
    97 32 99 104 98 100 104 99 32 100 10 101 97 104 101 97 103 97 97 101 105
    102 102 99 106 97 97 97 102 99 105 100 101 98 102 98 101 102 99 100 103
    97 97 97 100 32 98 99 98 101 98 104 97 97 101 101 98 105 98 97 101 98 105
    99 98 97 97 32 98 101 98 99 101 97 102 97 104 100 32 99 105 102 104 100
    104 104 97 104 97 98 97 106 32 104 10 98 97 105 32 100 10 101 98 97 100
    97 98 97 97 32 98 104 97 97 106 97 98 32 100 98 97 32 10 104 97 97 101 97
    99 10 106 97 102 98 98 97 10 97 98 98 99 97 97 106 103 97 99 98 99 32 32
    104 97 106 101 97 97 97 97 97 97 97 106 97 97 32 32 106 101 98 101 97 102
    103 103 100 102 99 98 101 104 97 97 10 97 103 97 98 97 102 105 10 103 97))

(defun inflate-text (stream size)
  (map 'string #'code-char
       (clautolisp.autolisp-opendcl::zlib-uncompress (octets stream) 0 size)))

(test compressed-blocks-are-read
  (is (equal (with-output-to-string (out)
               (loop repeat 6
                     do (write-string "clautolisp reads OpenDCL projects. "
                                      out)))
             (inflate-text *fixed-block* 210)))
  (is (equalp *dynamic-text*
              (map 'vector #'char-code (inflate-text *dynamic-block* 300)))))

(test a-stream-never-gives-more-than-announced
  (is (eq :corrupt (error-code (lambda () (inflate-text *fixed-block* 209)))))
  (is (eq :corrupt (error-code (lambda () (inflate-text *fixed-block* 211))))))

;;; Files that cannot be read

(test what-is-wrong-with-a-file-is-said
  (let* ((archive (project (demo-forms) '()))
         (file (odcl-file archive)))
    (flet ((code (octets)
             (error-code (lambda () (parse-opendcl-project octets)))))
      (is (eq :not-a-project (code (octets))))
      (is (eq :not-a-project (code (octets 1 2 3 4))))
      (is (eq :unsupported-format
              (code (map 'vector #'char-code "OpenDCL Project ..."))))
      (is (eq :unsupported-format (code (odcl-file archive :flags 9))))
      (is (eq :truncated (code (subseq file 0 8))))
      (is (eq :truncated (code (subseq file 0 (- (length file) 1)))))
      (is (eq :truncated (code (odcl-file (subseq archive 0 100)))))
      (is (eq :corrupt (code (odcl-file archive :size 10))))
      (is (eq :corrupt (code (odcl-file (octets archive 0)))))
      (let ((damaged (copy-seq file)))
        (setf (aref damaged 60) (logxor 1 (aref damaged 60)))
        (is (eq :corrupt (code damaged)))))))

(test an-unknown-version-is-named
  (handler-case (progn (parse (project '() '() :version 14))
                       (is (not "reached")))
    (opendcl-project-error (condition)
      (is (eq :unsupported-version (opendcl-project-error-code condition)))
      (is (eql 0 (opendcl-project-error-position condition)))
      (is (search "a file of version 14"
                  (opendcl-project-error-message condition))))))

(test an-old-activex-control-is-refused
  (is (eq :unsupported-version
          (error-code
           (lambda ()
             (parse (project (list (form 0 "f" "" -1
                                         (list (control 29 2 '() :version 11))))
                             '())))))))

(test damage-only-ever-gives-the-reader-s-own-error
  ;; Any octet of the archive may be anything: the reader answers a tree or an
  ;; OPENDCL-PROJECT-ERROR, and no other error gets out.
  (let ((archive (project (demo-forms)
                          (list (list (u 4 8) (u 4 100) (u 2 3)
                                      (images 1 8 8 :mask t)))))
        (escaped '()))
    (loop for i below (length archive)
          do (dolist (octet '(0 1 #x7F #x80 #xFF))
               (let ((damaged (copy-seq archive)))
                 (setf (aref damaged i) octet)
                 (handler-case (parse damaged)
                   (opendcl-project-error ())
                   (error (condition)
                     (push (list i octet (type-of condition)) escaped))))))
    (is (null escaped) "~S" escaped)))
