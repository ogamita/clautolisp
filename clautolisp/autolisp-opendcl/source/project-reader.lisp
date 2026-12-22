(in-package #:clautolisp.autolisp-opendcl)

;;;; project-reader.lisp -- read an OpenDCL project (.odcl) into a tree.
;;;;
;;;; The format is described in documentation/project-file.org; the tree is
;;;; clautolisp's own:
;;;;
;;;;   (:project :name "Demo" :version 16 :lisp-file nil :protected nil
;;;;             :forms (FORM ...) :pictures (PICTURE ...))
;;;;   FORM:     (:form :type :modal :name "Main" :id "9c8d..." :parent nil
;;;;                    :tab-index -1 :properties (("Width" . 346) ...)
;;;;                    :events (("Initialize" . "c:Demo/Main#OnInitialize"))
;;;;                    :controls (CONTROL ...))
;;;;   CONTROL:  (:control :type :text-button :id 2 :name "OkButton"
;;;;                       :properties (...) :events (...))
;;;;             and :image-list IMAGES, :active-x (...) when it has them
;;;;   PICTURE:  (:picture :id 100 :type :icon :image-list IMAGES)
;;;;             (:picture :id 101 :type :bitmap :data OCTETS)
;;;;   IMAGES:   (:image-list :count 4 :width 16 :height 16
;;;;                          :image BMP-OCTETS :mask BMP-OCTETS)

(defparameter *form-types*
  #(:modal :modeless :control-bar :options-tab :tab-page :file-dialog
    :palette))

(defparameter *control-types*
  #(nil :form :label :text-button :graphic-button :frame :text-box :check-box
    :option-button :combo-box :list-box :scroll-bar :slider :picture-box
    :tab-strip :calendar :tree :rectangle :progress-bar :spin-button
    :hyperlink :angle-slider :block-view :slide-view :html :dwg-preview
    :list-view :block-list :option-list :active-x :dwg-list :animation
    :image-combo-box :grid :splitter :hatch :file-explorer))

(defun type-name (types number)
  "The keyword at NUMBER in TYPES, or NUMBER itself when it has none."
  (or (and (< -1 number (length types)) (aref types number))
      number))

;;; Where the values are, for project-writer.lisp

(defvar *note-places* nil)
(defvar *places* '())

(defun note-place (kind start archive &rest more)
  "What is of KIND has been read, from START to where ARCHIVE is."
  (when *note-places*
    (push (list* kind start (archive-position archive) more) *places*)))

;;; The archive: little-endian numbers and MFC strings, one after the other.

(defstruct (archive (:constructor make-archive (octets)))
  (octets nil :type octets)
  (position 0 :type fixnum))

(defun read-octets (archive count)
  (let* ((start (archive-position archive))
         (end (+ start count)))
    (when (> end (length (archive-octets archive)))
      (project-error :truncated start "The OpenDCL project is cut short."))
    (setf (archive-position archive) end)
    (subseq (archive-octets archive) start end)))

(defun read-unsigned (archive size)
  (loop with octets = (read-octets archive size)
        for i below size
        sum (ash (aref octets i) (* 8 i))))

(defun read-signed (archive size)
  (let ((value (read-unsigned archive size)))
    (if (logbitp (1- (* 8 size)) value)
        (- value (ash 1 (* 8 size)))
        value)))

(defun read-double (archive)
  (let* ((bits (read-unsigned archive 8))
         (sign (if (logbitp 63 bits) -1 1))
         (exponent (ldb (byte 11 52) bits))
         (fraction (ldb (byte 52 0) bits)))
    (cond ((= exponent 2047)
           (project-error :corrupt (- (archive-position archive) 8)
                          "Damaged OpenDCL project: a real that is not finite."))
          ((and (zerop exponent) (zerop fraction)) (if (= sign 1) 0d0 -0d0))
          (t (coerce (* sign
                        (if (zerop exponent)
                            fraction
                            (+ fraction (ash 1 52)))
                        (expt 2 (- (max exponent 1) 1075)))
                     'double-float)))))

(defun read-flag (archive)
  "One octet, 0 or 1. Anything else means that the reader has lost its place."
  (let ((value (read-unsigned archive 1)))
    (case value
      (0 nil)
      (1 t)
      (t (project-error :corrupt (1- (archive-position archive))
                        "Damaged OpenDCL project: ~D where a flag was expected."
                        value)))))

(defun decode-utf-16 (octets)
  (with-output-to-string (out)
    (flet ((unit (i) (logior (aref octets i) (ash (aref octets (1+ i)) 8))))
      (loop with i = 0
            while (< i (length octets))
            do (let ((code (unit i)))
                 (incf i 2)
                 (when (<= #xD800 code #xDFFF)
                   (let ((low (and (< code #xDC00)
                                   (< i (length octets))
                                   (unit i))))
                     (if (and low (<= #xDC00 low #xDFFF))
                         (setf code (+ #x10000
                                       (ash (- code #xD800) 10)
                                       (- low #xDC00))
                               i (+ i 2))
                         (setf code #xFFFD))))
                 (write-char (code-char code) out))))))

(defun read-text (archive)
  "A CString: its length, in one, two or four octets, then its characters.
The mark FF FE FF before the length says that they are UTF-16; without it
they are in the Windows code page, taken as 1252."
  (let ((length (read-unsigned archive 1))
        (widep nil))
    (flet ((longer ()
             (setf length (read-unsigned archive 2))
             (when (= length #xFFFF)
               (setf length (read-unsigned archive 4)))))
      (when (= length #xFF)
        (setf length (read-unsigned archive 2))
        (cond ((= length #xFFFE)
               (setf widep t
                     length (read-unsigned archive 1))
               (when (= length #xFF) (longer)))
              ((= length #xFFFF)
               (setf length (read-unsigned archive 4))))))
    (if widep
        (decode-utf-16 (read-octets archive (* 2 length)))
        (babel:octets-to-string (read-octets archive length)
                                :encoding :cp1252 :errorp nil))))

(defun read-class-id (archive)
  "A CLSID, in its usual spelling."
  (let ((a (read-unsigned archive 4))
        (b (read-unsigned archive 2))
        (c (read-unsigned archive 2))
        (d (read-octets archive 8)))
    (format nil "~(~8,'0X-~4,'0X-~4,'0X-~2,'0X~2,'0X-~{~2,'0X~}~)"
            a b c (aref d 0) (aref d 1) (coerce (subseq d 2) 'list))))

(defun read-version (archive size what supported)
  "The version that starts a record of kind WHAT, one of SUPPORTED."
  (let ((version (read-unsigned archive size)))
    (unless (member version supported)
      (project-error :unsupported-version (- (archive-position archive) size)
                     "This OpenDCL project has a ~A of version ~D; clautolisp ~
                      reads version~P ~{~D~^, ~}. Saving it again with a ~
                      current OpenDCL Studio may help."
                     what version (length supported) supported))
    version))

(defmacro repeating (count form)
  "The list of the values of FORM, evaluated COUNT times."
  `(loop repeat ,count collect ,form))

;;; Images

(defun read-bitmap (archive)
  "A bitmap as a .bmp file holds it, all of its octets."
  (let* ((start (archive-position archive))
         (header (read-octets archive 54)))
    (flet ((field (offset size)
             (loop for i below size
                   sum (ash (aref header (+ offset i)) (* 8 i)))))
      (let* ((width (field 18 4))
             (height (field 22 4))
             (depth (field 28 2))
             (colors (field 46 4)))
        (when (logbitp 31 height)
          (setf height (- (ash 1 32) height)))
        (unless (and (= (field 0 2) #x4D42)
                     (= (field 14 4) 40)
                     (member depth '(1 4 8 16 24 32)))
          (project-error :corrupt start
                         "Damaged OpenDCL project: an image that is not a ~
                          bitmap."))
        (read-octets archive
                     (+ (cond ((<= depth 8)
                               (* 4 (if (zerop colors) (ash 1 depth) colors)))
                              ((= (field 30 4) 3) 12)
                              (t 0))
                        (* 4 (ceiling (* width depth) 32) height)))
        (subseq (archive-octets archive) start (archive-position archive))))))

(defun read-image-list (archive)
  "A Windows image list: a header, one bitmap with all the images and, when
it has one, the bitmap of their masks."
  (let ((start (archive-position archive)))
    (unless (= (read-unsigned archive 2) #x4C49)
      (project-error :corrupt start
                     "Damaged OpenDCL project: an image list was expected."))
    (read-unsigned archive 2)           ; version
    (let ((count (read-unsigned archive 2)))
      (read-octets archive 4)           ; allocated, growth
      (let ((width (read-unsigned archive 2))
            (height (read-unsigned archive 2)))
        (read-octets archive 4)         ; background colour
        (let ((flags (read-unsigned archive 2)))
          (read-octets archive 8)       ; the first 4 overlays
          (let ((image (read-bitmap archive))
                (mask (and (logtest flags 1) (read-bitmap archive))))
            (when (logtest flags #x1000)
              (read-octets archive 22)) ; the 11 other overlays
            (list :image-list :count count :width width :height height
                              :image image :mask mask)))))))

(defun read-picture (archive)
  (read-version archive 4 "picture" '(8))
  (let* ((id (read-unsigned archive 4))
         (type (read-signed archive 2))
         (picture (list :picture :id id
                                 :type (type-name #(:none :bitmap :metafile
                                                    :icon :enhanced-metafile)
                                                  type))))
    (case type
      ((1 2 4)
       ;; A VARIANT holding a picture object: its type, its class, then what
       ;; the object wrote -- "lt", the size, the image file.
       (read-octets archive (+ 2 16))
       (let ((start (archive-position archive)))
         (unless (= (read-unsigned archive 4) #x746C)
           (project-error :corrupt start
                          "Damaged OpenDCL project: a picture was expected.")))
       (append picture
               (list :data (read-octets archive (read-unsigned archive 4)))))
      (3 (append picture (list :image-list (read-image-list archive))))
      (t picture))))

;;; ActiveX: what the Studio noted of a control's interface. Only the names
;;; are kept.

(defun skip-ax-arguments (archive count)
  (loop repeat count
        do (read-unsigned archive 2)
           (read-text archive)
           (read-octets archive 16)))

(defun skip-variant (archive)
  (let* ((start (archive-position archive))
         (type (read-unsigned archive 2)))
    (case type
      ((0 1))
      ((16 17) (read-octets archive 1))
      ((2 11 18) (read-octets archive 2))
      ((3 4 10 19 22 23) (read-octets archive 4))
      ((5 6 7) (read-octets archive 8))
      (8 (read-text archive))
      (t (project-error :corrupt start
                        "Damaged OpenDCL project: a value of unknown type ~D."
                        type)))))

(defun read-ax-property (archive)
  (read-version archive 1 "ActiveX property" '(2))
  (read-octets archive 4)
  (let ((name (read-text archive)))
    (read-text archive)
    (read-octets archive 2)
    (read-flag archive)
    (read-flag archive)
    (read-octets archive 16)
    (let ((values (read-unsigned archive 2))
          (arguments (read-unsigned archive 2)))
      (read-octets archive 4)
      (loop repeat values
            do (read-text archive)
               (skip-variant archive))
      (skip-ax-arguments archive arguments))
    name))

(defun read-ax-event (archive)
  (read-version archive 1 "ActiveX event" '(2))
  (read-octets archive 4)
  (let ((name (read-text archive)))
    (read-text archive)
    (skip-ax-arguments archive (read-unsigned archive 2))
    name))

(defun read-ax-method (archive)
  (read-version archive 1 "ActiveX method" '(3))
  (read-octets archive 4)
  (let ((name (read-text archive)))
    (read-text archive)
    (read-octets archive 2)
    (let ((arguments (read-unsigned archive 2)))
      (read-octets archive 16)
      (skip-ax-arguments archive arguments))
    name))

(defun read-ax-interface (archive)
  "The names of the ActiveX members a property describes."
  (read-version archive 1 "ActiveX interface" '(2))
  (append (loop repeat 4
                when (read-flag archive) collect (read-ax-property archive))
          (when (read-flag archive)
            (list (read-ax-event archive)))
          (when (read-flag archive)
            (repeating (read-unsigned archive 2) (read-ax-method archive)))))

(defun read-ax-stream (archive)
  "The state an ActiveX control saved of itself, or NIL."
  (when (read-flag archive)
    (read-octets archive (read-unsigned archive 4))))

;;; Properties, controls, forms

(defun read-property-value (type archive start texts integers)
  "The value of a property of type number TYPE."
  (case type
    ((-1 8) nil)                                ; none; the Studio's own
    ((1 5 7) (read-signed archive 4))           ; integer, choice, picture
    ((2 6) (read-text archive))                 ; text, event handler
    (3 (read-double archive))
    (4 (not (zerop (read-unsigned archive 4)))) ; boolean
    (9 (read-signed archive 2))                 ; image list
    (10 (read-unsigned archive 4))              ; colour
    (11 (funcall texts))
    (12 (funcall integers))
    ((13 15 17 18) (read-ax-interface archive))
    ((14 16) (cons (read-text archive) (read-ax-interface archive)))
    (19 (repeating (read-unsigned archive 4) (funcall texts)))
    (20 (repeating (read-unsigned archive 4) (funcall integers)))
    (t (project-error :corrupt start
                      "Damaged OpenDCL project: a property of unknown type ~D."
                      type))))

(defun read-property (archive)
  "Return the name, the value and the kind -- :PROPERTY or :EVENT -- of one
property, and as fourth value its number."
  (read-version archive 1 "property" '(8))
  (let* ((id (read-signed archive 2))
         (start (archive-position archive))
         (type (read-signed archive 4)))
    (read-octets archive 4)             ; flags
    (read-flag archive)                 ; hidden in the Studio
    (flet ((texts ()
             (repeating (read-unsigned archive 4) (read-text archive)))
           (integers ()
             (repeating (read-unsigned archive 4) (read-signed archive 4))))
      (let* ((name (opendcl-property-name id))
             (place (archive-position archive))
             (value (read-property-value type archive start #'texts #'integers)))
        (note-place :value place archive name type)
        (when (member type '(14 16))
          (setf name (first value)
                value (rest value)))
        (values name value (if (member type '(6 16)) :event :property) id)))))

(defun read-control (archive)
  (let* ((version (read-version archive 1 "control" '(11 12)))
         (ax-name (when (< version 12) (read-text archive)))
         (type (read-signed archive 4))
         (id (read-signed archive 4))
         (start (archive-position archive))
         (images-version (if (< version 12) 2 3))
         (images (when (read-flag archive)
                   (setf images-version
                         (read-version archive 4 "image list" '(2 3)))
                   (unless (read-flag archive) ; the null list
                     (read-image-list archive))))
         (noted (note-place :value start archive "ImageList"
                            (list :images images-version)))
         (active-x
           (cond
             ((and (>= version 12) (read-flag archive))
              (read-version archive 4 "ActiveX control" '(1))
              (let ((class-id (read-class-id archive))
                    (program-id (read-text archive)))
                (read-text archive)     ; licence key
                (list :class-id class-id :program-id program-id
                      :state (read-ax-stream archive))))
             ((and (< version 12) (= type 29))
              ;; Stored in another way then, of which there is no example.
              (project-error :unsupported-version (archive-position archive)
                             "This OpenDCL project has an ActiveX control (~A) ~
                              saved by an old OpenDCL Studio. Save it again ~
                              with a current one." ax-name))))
         (name nil)
         (properties '())
         (events '()))
    (declare (ignore noted))
    (loop repeat (read-unsigned archive 2)
          do (multiple-value-bind (property value kind number)
                 (read-property archive)
               (cond ((eql number 1) (setf name value))
                     ((eq kind :property)
                      (push (cons property value) properties))
                     ;; an event nobody handles has an empty handler
                     ((not (equal value ""))
                      (push (cons property value) events)))))
    (note-place :control 0 archive (type-name *control-types* type) id)
    (append (list :control :type (type-name *control-types* type)
                           :id id :name name
                           :properties (nreverse properties)
                           :events (nreverse events))
            (when images (list :image-list images))
            (when active-x (list :active-x active-x)))))

(defun text-or-nil (text)
  (if (equal text "") nil text))

(defun read-form (archive)
  "A form. Its own properties are stored as those of a first control, of type
:FORM; the tree gives them to the form."
  (read-version archive 1 "form" '(9 10))
  (let* ((type (read-signed archive 4))
         (id (read-text archive))
         (parent (text-or-nil (read-text archive)))
         (tab-index (read-signed archive 2)))
    (read-text archive)                 ; a second identifier, for the Studio
    (let* ((controls (repeating (read-unsigned archive 2)
                                (read-control archive)))
           (own (find :form controls :key (lambda (c) (getf (rest c) :type))))
           (own-parts (rest own)))
      (note-place :form 0 archive)
      (list :form :type (type-name *form-types* type)
                  :name (getf own-parts :name)
                  :id id :parent parent :tab-index tab-index
                  :properties (getf own-parts :properties)
                  :events (getf own-parts :events)
                  :controls (remove own controls)))))

(defun read-project (archive)
  (let* ((version (read-version archive 1 "file" '(15 16)))
         (password (prog1 (read-text archive) (note-place :password 1 archive)))
         (lisp-file (text-or-nil (read-text archive)))
         (name-start (archive-position archive))
         (name (prog1 (read-text archive) (note-place :name name-start archive)))
         (form-count (read-unsigned archive 4)))
    (read-octets archive 4)             ; the oldest AutoCAD it is meant for
    (let* ((forms (repeating form-count (read-form archive)))
           (pictures-start (archive-position archive))
           (pictures (repeating (read-unsigned archive 4)
                                (let ((start (archive-position archive)))
                                  (let ((picture (read-picture archive)))
                                    (note-place :picture start archive
                                                (getf (rest picture) :id))
                                    picture)))))
      (note-place :pictures pictures-start archive)
      (unless (= (archive-position archive) (length (archive-octets archive)))
        (project-error :corrupt (archive-position archive)
                       "Damaged OpenDCL project: something follows its end."))
      (list :project :name name :version version :lisp-file lisp-file
                     :protected (not (equal password ""))
                     :forms forms :pictures pictures))))

;;; The envelope

(defparameter *envelope-mask*
  (reduce #'logxor (map 'list #'char-code "ObjectDCL"))
  "What each octet of the packed project is XORed with.")

(defun begins-with-p (octets text)
  (and (>= (length octets) (length text))
       (loop for character across text
             for octet across octets
             always (= octet (char-code character)))))

(defun unpack-project (octets)
  "The archive in the envelope: \"akz\", an octet of flags, the size of the
archive, the checksum of its packed form, then the packed form."
  (declare (type octets octets))
  (unless (begins-with-p octets "akz")
    (if (or (begins-with-p octets "OpenDCL Project")
            (begins-with-p octets "ObjectDCL Project"))
        (project-error :unsupported-format 0
                       "This OpenDCL project is in the old text form, which ~
                        clautolisp does not read. Save it again with OpenDCL ~
                        Studio.")
        (project-error :not-a-project 0 "This is not an OpenDCL project.")))
  (when (< (length octets) 12)
    (project-error :truncated (length octets) "The .odcl file is cut short."))
  (flet ((field (offset)
           (loop for i below 4
                 sum (ash (aref octets (+ offset i)) (* 8 i)))))
    (let ((flags (aref octets 3))
          (packed (copy-seq octets)))
      (case flags
        (1)
        (3 (loop for i from 12 below (length packed)
                 do (setf (aref packed i)
                          (logxor (aref packed i) *envelope-mask*))))
        (t (project-error :unsupported-format 3
                          "This OpenDCL project is packed in an unknown way ~
                           (~D)." flags)))
      ;; Unpack first: a cut file is then reported as cut, not as damaged.
      (prog1 (zlib-uncompress packed 12 (field 4))
        (unless (= (field 8) (adler32 packed :start 12))
          (project-error :corrupt 8
                         "Damaged .odcl file: its checksum is wrong."))))))

(defun file-octets (pathname)
  (with-open-file (in pathname :element-type 'octet)
    (let ((octets (make-array (file-length in) :element-type 'octet)))
      (read-sequence octets in)
      octets)))

(defun parse-opendcl-project (octets)
  "The tree of the OpenDCL project whose .odcl file holds OCTETS.
Signals an OPENDCL-PROJECT-ERROR when it is not one, or cannot be read."
  (read-project (make-archive (unpack-project (coerce octets 'octets)))))

(defun read-opendcl-project (pathname)
  "The tree of the OpenDCL project in the .odcl file PATHNAME.
Signals an OPENDCL-PROJECT-ERROR when it is not one, or cannot be read."
  (parse-opendcl-project (file-octets pathname)))
