(in-package #:clautolisp.autolisp-opendcl.tests)

;;;; project-writer.lisp -- make the .odcl files the tests read. The samples
;;;; that come with OpenDCL are under its own licence and stay out of here.
;;;; Everything returns a list of octets, or a tree of such lists.

(defun u (size value)
  (loop for i below size collect (ldb (byte 8 (* 8 i)) value)))

(defun octets (&rest tree)
  "The octets in TREE, in order, as a vector."
  (let ((result '()))
    (labels ((walk (node)
               (cond ((null node))
                     ((integerp node) (push node result))
                     ((consp node) (walk (car node)) (walk (cdr node)))
                     (t (map nil #'walk node)))))
      (walk tree))
    (coerce (nreverse result) '(simple-array (unsigned-byte 8) (*)))))

(defun size-prefix (length)
  (cond ((< length #xFF) (u 1 length))
        ((< length #xFFFE) (list #xFF (u 2 length)))
        (t (list #xFF (u 2 #xFFFF) (u 4 length)))))

(defun narrow (text)
  "TEXT, all of it under 256, one octet a character."
  (list (size-prefix (length text)) (map 'list #'char-code text)))

(defun wide (text)
  "TEXT in UTF-16."
  (let ((units (loop for character across text
                     for code = (char-code character)
                     if (< code #x10000)
                       collect code
                     else
                       collect (+ #xD800 (ash (- code #x10000) -10))
                       and collect (+ #xDC00 (ldb (byte 10 0) code)))))
    (list #xFF #xFE #xFF (size-prefix (length units))
          (mapcar (lambda (unit) (u 2 unit)) units))))

(defun property (id type &rest value)
  (list 8 (u 2 id) (u 4 type) (u 4 0) 0 value))

(defun control (type id properties &key (version 12) images active-x)
  (list version
        (when (< version 12) (wide ""))
        (u 4 type) (u 4 id)
        (if images (list 1 (u 4 3) 0 images) 0)
        (when (>= version 12) (if active-x (list 1 active-x) 0))
        (u 2 (length properties)) properties))

(defun form (type id parent tab-index controls &key (version 10))
  (list version (u 4 type) (wide id) (wide parent) (u 2 tab-index)
        (wide "studio-id") (u 2 (length controls)) controls))

(defun project (forms pictures
                &key (version 16) (password "") (lisp-file "") (name "Demo"))
  (octets version (wide password) (wide lisp-file) (wide name)
          (u 4 (length forms)) (u 4 0) forms
          (u 4 (length pictures)) pictures))

(defun bitmap (width height)
  "A 1-bit bitmap file, all zeros."
  (list #x42 #x4D (u 4 0) (u 4 0) (u 4 62)
        (u 4 40) (u 4 width) (u 4 height) (u 2 1) (u 2 1) (u 4 0) (u 4 0)
        (u 4 0) (u 4 0) (u 4 0) (u 4 0)
        (u 4 0) (u 4 #xFFFFFF)
        (make-list (* 4 height (ceiling width 32)) :initial-element 0)))

(defun images (count width height &key mask more-overlays)
  (list #x49 #x4C (u 2 #x101) (u 2 count) (u 2 count) (u 2 4)
        (u 2 width) (u 2 height) (u 4 #xFFFFFFFF)
        (u 2 (logior (if mask 1 0) (if more-overlays #x1000 0)))
        (make-list 8 :initial-element 0)
        (bitmap (* count width) height)
        (when mask (bitmap (* count width) height))
        (when more-overlays (make-list 22 :initial-element 7))))

(defun big-endian (size value)
  (reverse (u size value)))

(defun zlib-stored (octets)
  "OCTETS as a zlib stream that does not compress them."
  (list #x78 #x01
        (loop with end = (length octets)
              for start = 0 then next
              for next = (min end (+ start #xFFFF))
              for length = (- next start)
              collect (list (if (= next end) 1 0)
                            (u 2 length) (u 2 (logxor length #xFFFF))
                            (subseq octets start next))
              until (= next end))
        (big-endian 4 (clautolisp.autolisp-opendcl::adler32 octets))))

(defun odcl-file (octets &key (flags 3) (size (length octets))
                              (packed (octets (zlib-stored octets))))
  "The .odcl file of the archive OCTETS."
  (octets #x61 #x6B #x7A flags (u 4 size)
          (u 4 (clautolisp.autolisp-opendcl::adler32 packed))
          (if (= flags 3)
              (map 'vector (lambda (octet) (logxor octet #x7E)) packed)
              packed)))
