;;;; slides-tests.lisp -- slide views and hatch patterns: what the renderer is
;;;; told, and the same with clautolisp-gui-qt.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun slides-project ()
  "Main has a slide view, Slide, and a hatch pattern, Hatch."
  (project
   (list
    (form 0 "main" "" -1
          (list
           (control 1 1 (list (name-property "Main")
                              (integer-property "Width" 300)
                              (integer-property "Height" 200)
                              (event "Initialize" "c:Main#OnInitialize")))
           (list-control 23 2 "Slide"
                         (event "Clicked" "c:Main/Slide#OnClicked")
                         (event "MouseUp" "c:Main/Slide#OnMouseUp")
                         (placed 10 10 54 54))
           (list-control 35 3 "Hatch"
                         ;; 5.0
                         (property (property-number "HatchScale") 3
                                   (u 8 #x4014000000000000))
                         (event "Clicked" "c:Main/Hatch#OnClicked")
                         (placed 80 10 54 54)))))
   '()))

(defmacro slides-give (value program &rest messages)
  "PROGRAM has VALUE and sends MESSAGES about the two controls."
  `(multiple-value-bind (value sent)
       (value-in-form ,program
                      ;; to each function that asks
                      ',(loop with number = 0
                              for (first) in messages
                              when (stringp first)
                                collect `(:reply ,(incf number) (:ok t)))
                      (slides-project))
     (is (equal ',value value))
     (is (equal ',messages
                (loop for message in sent
                      when (eq (first message) :draw)
                        append (fourth message)
                      when (and (eq (first message) :request)
                                (eq (third message) :call))
                        collect (nthcdr 5 message))))))

(test slide-views-draw
  (slides-give
   (t t t t t t t t)
   "(setq s Demo/Main/Slide)
    (list (dcl-SlideView-VectorImage s '((0 1 2 3 4) (5 6 7 8 (9 10 11))))
          (dcl-SlideView-FillImage s '((1 2 3 4 5)))
          (dcl-SlideView-SlideImage s '((1 2 3 4 \"no-such.sld\")
                                        (5 6 7 8 \"no-such.slb\" \"One\")))
          (dcl-SlideView-SetHighlight s 1)
          (dcl-SlideView-SetHighlight s 1 2 3)
          (dcl-SlideView-RemoveHighlight s)
          (dcl-SlideView-EndImage s)
          (dcl-SlideView-VectorImage s nil))"
   (:line 0 1 2 3 4) (:line 5 6 7 8 (9 10 11))
   (:solid-rect 1 2 3 4 5)
   (:slide 1 2 3 4 "no-such.sld" "") (:slide 5 6 7 8 "no-such.slb" "One")
   (:highlight 1) (:highlight (1 2 3)) (:highlight)))

(defun call-with-pattern-file (function &rest lines)
  "Call FUNCTION with a name under which a file .pat with LINES is found."
  (uiop:with-temporary-file (:pathname file :stream out :type "pat")
    (dolist (line lines) (write-line line out))
    (close out)
    (funcall function file)))

(test pattern-files-are-read
  (call-with-pattern-file
   (lambda (file)
     (flet ((pattern (name)
              (clautolisp.autolisp-opendcl::read-pattern name file)))
       (is (equal '((45d0 0d0 0.5d0 -0.25d0 3.175d0)
                    (0d0 1d0 2d0 3d0 4d0 1.5d0 -0.5d0 0d0 -1d-3))
                  (pattern "bricks")))
       (is (equal '() (pattern "Empty")))
       (is (equal '((90d0 0d0 0d0 0d0 1d0)) (pattern "LAST")))
       (is (eq :unknown (pattern "BRICK")))))
   ";; a comment" "*Empty" "*BRICKS, Some bricks, they say"
   "45, 0,.5, -.25,3.175 ; the first" "" "nonsense"
   "0,1.,2,3,4,1.5,-.5,0,-1e-3" "*last,x" "90,0,0,0,1"))

(test pattern-numbers
  (loop for (text number) in '(("1" 1d0) ("+2.50" 2.5d0) ("-.125" -0.125d0)
                               ("1e2" 100d0) ("" nil) ("." nil) ("-" nil)
                               ("1x" nil) ("1e" nil) ("1e999" nil) ("#.1" nil))
        do (is (eql number (clautolisp.autolisp-opendcl::pattern-number text))
               "~S" text)))

(test hatch-patterns-are-sent
  ;; those that clautolisp has, in millimetres or in inches
  (let ((*drawing-p* t))
    (slides-give (t t t)
                 "(setq h Demo/Main/Hatch)
                  (setvar \"MEASUREMENT\" 1)
                  (list (dcl-Hatch-SetPattern h \"ansi31\")
                        (dcl-Hatch-SetPattern h \"Solid\")
                        (dcl-Hatch-Clear h))"
                 ("Hatch-SetPattern" (nil ((45d0 0d0 0d0 0d0 3.175d0))))
                 ("Hatch-SetPattern" (t nil))
                 ("Hatch-SetPattern" (nil nil)))
    (slides-give t
                 "(setvar \"MEASUREMENT\" 0)
                  (dcl-Hatch-SetPattern Demo/Main/Hatch \"ANSI31\")"
                 ("Hatch-SetPattern" (nil ((45d0 0d0 0d0 0d0 3.175d0)))))))

(test an-unknown-pattern-is-said
  (let ((said (with-output-to-string (*standard-output*)
                (slides-give t "(dcl-Hatch-SetPattern Demo/Main/Hatch \"no-such\")"
                             ("Hatch-SetPattern" (nil nil))))))
    (is (search "no-such is not known" said))))

;;; The function slide_image of DCL

(test the-slides-of-dcl-are-sought
  (uiop:with-temporary-file (:pathname file :type "sld")
    (flet ((path (text)
             (clautolisp.autolisp-builtins-core::%slide-path text)))
      (let* ((name (uiop:native-namestring (truename file)))
             (bare (subseq name 0 (- (length name) 4))))
        (is (string= name (path name)))
        (is (string= name (path bare)))
        (is (string= (concatenate 'string name "(One)")
                     (path (concatenate 'string name "(One)"))))
        ;; not there: as it was written
        (dolist (text (list "" ")" "(x)" "no-such" "no-such.sld" "no-such(One)"
                            (concatenate 'string bare "(One)")))
          (is (string= text (path text))))))))

;;; With the real renderer

(defun slide ()
  "A slide of 100 by 100 with a square, red."
  (flet ((words (&rest numbers) (mapcar (lambda (number) (u 2 number)) numbers)))
    (octets (map 'list #'char-code (format nil "AutoCAD Slide~C~C~C~C"
                                           (code-char 13) (code-char 10)
                                           (code-char 26) (code-char 0)))
            86 2 (words 100 100) (u 4 10000000) (words 2 #x1234)
            (words #xFF01 10 10 90 10 90 10 90 90 90 90 10 90 10 90 10 10
                   #xFC00))))

(test the-qt-renderer-shows-slides-and-patterns
  (uiop:with-temporary-file (:pathname file :stream out :type "sld"
                             :element-type '(unsigned-byte 8))
    (write-sequence (slide) out)
    (close out)
    (let ((*drawing-p* t))
      (call-with-user
       ;; the border takes a pixel
       '((:drag "Main" "Slide" 5 6 7 8) (:click "Main" "Hatch") (:close "Main"))
       (lambda ()
         (is (string=
              ""
              (with-output-to-string (*standard-output*)
                (evaluate
                 (format nil "(setq trace nil s ~S)
                   (defun note (x) (setq trace (append trace (list x))))
                   (defun c:Main#OnInitialize (/ v)
                     (setq v Demo/Main/Slide)
                     (note (dcl-SlideView-Load v \"no-such.sld\"))
                     (note (dcl-SlideView-Load v s \"in a library\"))
                     (note (dcl-SlideView-Load v s))
                     (dcl-SlideView-SlideImage v (list (list 0 0 9 9 s)))
                     (dcl-SlideView-FillImage v '((0 0 9 9 1)))
                     (dcl-SlideView-VectorImage v '((0 0 9 9 (1 2 3))))
                     (dcl-SlideView-SetHighlight v 1)
                     (dcl-SlideView-RemoveHighlight v)
                     (note (dcl-SlideView-Clear v))
                     (note (dcl-Control-GetHatchScale Demo/Main/Hatch))
                     (dcl-Control-SetHatchScale Demo/Main/Hatch 2.5)
                     (note (dcl-Hatch-SetPattern Demo/Main/Hatch \"ANSI37\")))
                   (defun c:Main/Slide#OnMouseUp (button flags x y /)
                     (note (list button flags x y)))
                   (defun c:Main/Slide#OnClicked (/) (note \"slide\"))
                   (defun c:Main/Hatch#OnClicked (/) (note \"hatch\"))
                   (dcl-Form-Show Demo/Main)"
                         (substitute #\/ #\\ (uiop:native-namestring file)))))))
         (is (equal '(nil nil t t 5d0 t (1 0 6 7) "slide" "hatch")
                    (evaluate "trace"))))
       (slides-project)))))
