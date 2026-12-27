(in-package #:clautolisp.autolisp-opendcl)

;;;; project-writer.lisp -- the .odcl file of a project the program has changed.
;;;;
;;;; The reader does not keep everything: the Studio writes things that say nothing
;;;; to clautolisp. So the new file is the old one, where only what has changed is
;;;; written again. *PLACES* tells where the reader finds the values.

(defun put-text (buffer text)
  "TEXT in UTF-16, as OpenDCL writes it."
  (let ((units (make-octet-buffer (* 2 (length text)))))
    (loop for character across text
          for code = (char-code character)
          do (cond ((< code #x10000) (put-number units 2 code))
                   (t (decf code #x10000)
                      (put-number units 2 (+ #xD800 (ash code -10)))
                      (put-number units 2 (+ #xDC00 (ldb (byte 10 0) code))))))
    (put-octets buffer #(#xFF #xFE #xFF))
    (let ((length (floor (length units) 2)))
      (cond ((< length #xFF) (put-octet buffer length))
            (t (put-octet buffer #xFF)
               (cond ((< length #xFFFE) (put-number buffer 2 length))
                     (t (put-number buffer 2 #xFFFF)
                        (put-number buffer 4 length))))))
    (put-octets buffer units)))

(defun double-bits (real)
  (multiple-value-bind (mantissa exponent sign)
      (integer-decode-float (coerce real 'double-float))
    (logior (if (minusp sign) (ash 1 63) 0)
            (cond ((zerop mantissa) 0)
                  ((logbitp 52 mantissa)
                   (logior (ash (+ exponent 1075) 52) (ldb (byte 52 0) mantissa)))
                  ;; too small for the usual form
                  (t (ash mantissa (+ exponent 1074)))))))

(defun value-octets (type value)
  "VALUE as a property of type number TYPE holds it, or NIL when it cannot."
  (let ((buffer (make-octet-buffer 64)))
    (labels ((fits (value size)
               (and (integerp value) (<= (- (ash 1 (1- size))) value (1- (ash 1 size)))))
             (put (type value)
               (flet ((put-all (test type)
                        (and (listp value) (every test value)
                             (progn (put-number buffer 4 (length value))
                                    (every (lambda (one) (put type one)) value)))))
                 (case type
                   ((1 5 7 10) (and (fits value 32) (put-number buffer 4 value) t))
                   (2 (and (stringp value) (put-text buffer value) t))
                   (3 (and (realp value) (put-number buffer 8 (double-bits value)) t))
                   (4 (put-number buffer 4 (if value 1 0)) t)
                   (9 (and (fits value 16) (put-number buffer 2 value) t))
                   (11 (put-all #'stringp 2))
                   (12 (put-all #'integerp 1))
                   (19 (put-all #'listp 11))
                   (20 (put-all #'listp 12))
                   (t nil)))))
      (and (put type value) (buffer-octets buffer)))))

(defun put-image-list (buffer image-list)
  (destructuring-bind (&key count width height image mask) (rest image-list)
    (dolist (field (list #x4C49 #x101 count 4 4 width height))
      (put-number buffer 2 field))
    (put-number buffer 4 #xFFFFFFFF)    ; no background
    (put-number buffer 2 (if mask #x21 #x20)) ; 32 bits, masks
    (dotimes (i 4) (put-number buffer 2 #xFFFF)) ; no overlays
    (put-octets buffer image)
    (when mask (put-octets buffer mask))))

(defun image-list-octets (version image-list)
  "IMAGE-LIST, or none when it is NIL, as a control holds it."
  (let ((buffer (make-octet-buffer 256)))
    (put-octet buffer 1)
    (put-number buffer 4 version)
    (put-octet buffer (if image-list 0 1))
    (when image-list (put-image-list buffer image-list))
    (buffer-octets buffer)))

(defun picture-octets (picture)
  "PICTURE, (:picture ...), as a project holds it."
  (destructuring-bind (&key id type data image-list) (rest picture)
    (let ((buffer (make-octet-buffer 256)))
      (put-number buffer 4 8)
      (put-number buffer 4 id)
      (put-number buffer 2 (or (position type #(:none :bitmap :metafile :icon
                                                :enhanced-metafile))
                               0))
      (cond (data
             ;; a VARIANT with an object of the class StdPicture
             (put-number buffer 2 9)
             (put-octets buffer #(#x04 #x52 #xE3 #x0B #x91 #x8F #xCE #x11
                                  #x9D #xE3 #x00 #xAA #x00 #x4B #xB8 #x51))
             (put-number buffer 4 #x746C)
             (put-number buffer 4 (length data))
             (put-octets buffer data))
            (image-list
             (put-image-list buffer image-list)))
      (buffer-octets buffer))))

;;; What to write again

(defun project-places (archive)
  "Where the values of the project in ARCHIVE, a vector of octets, are:
\(KIND START END . MORE) for each, in order. A :VALUE comes before the :CONTROL it is
of, and this one before its :FORM."
  (let ((*places* '()) (*note-places* t))
    (read-project (make-archive archive))
    (nreverse *places*)))

(defun map-values (function places project)
  "Call FUNCTION on each control of PROJECT, and the start, the end, the name and the
type of each property it has in the file."
  (let ((forms (project-forms project)) (values '()))
    (loop for (kind start end . more) in places
          do (case kind
               (:value (push (list* start end more) values))
               (:control
                (destructuring-bind (type id) more
                  (let ((control (if (eq type :form)
                                     (form-itself (first forms))
                                     (find id (rest (form-controls (first forms)))
                                           :key #'control-id))))
                    (when control
                      (loop for (start end name type) in (reverse values)
                            do (funcall function control start end name type))))
                  (setf values '())))
               (:form (pop forms))))))

(defun replaced (octets replacements)
  "OCTETS with others at some places. REPLACEMENTS is ((START END OCTETS)...)."
  (let ((buffer (make-octet-buffer (length octets))) (position 0))
    (loop for (start end new) in (sort (copy-list replacements) #'< :key #'first)
          do (put-octets buffer (subseq octets position start))
             (put-octets buffer new)
             (setf position end))
    (put-octets buffer (subseq octets position))
    (buffer-octets buffer)))

(defun new-pictures (project archive places)
  "The part of the file with the pictures, or NIL when they are the same."
  (when (project-new-pictures project)
    (let* ((buffer (make-octet-buffer))
           (old (loop for (kind start end . more) in places
                      when (eq kind :picture) collect (list (first more) start end)))
           (pictures (sort (copy-list (getf (rest (project-tree project)) :pictures))
                           #'< :key (lambda (picture) (getf (rest picture) :id)))))
      (put-number buffer 4 (length pictures))
      (dolist (picture pictures (buffer-octets buffer))
        (let* ((id (getf (rest picture) :id))
               (place (and (not (member id (project-new-pictures project)))
                           (rest (assoc id old)))))
          (put-octets buffer (if place
                                 (subseq archive (first place) (second place))
                                 (picture-octets picture))))))))

(defun present-project-octets (project)
  "The .odcl file of PROJECT as it is now: that it comes from when nothing has
changed."
  (let* ((archive (unpack-project (project-octets project)))
         (places (project-places archive))
         (replacements '()))
    (flet ((replace-at (start end new)
             (when (and new (mismatch new archive :start2 start :end2 end))
               (push (list start end new) replacements)))
           (text (text)
             (let ((buffer (make-octet-buffer)))
               (put-text buffer text)
               (buffer-octets buffer))))
      (loop for (kind start end) in places
            do (case kind
                 (:password
                  (when (project-password project)
                    (replace-at start end (text (project-password project)))))
                 (:name
                  (unless (equal (project-key project)
                                 (getf (rest (project-tree project)) :name))
                    (replace-at start end (text (project-key project)))))
                 (:pictures
                  (replace-at start end (new-pictures project archive places)))))
      (map-values (lambda (control start end name type)
                    (when (member name (control-changed control) :test #'string-equal)
                      (cond ((consp type)
                             (replace-at start end
                                         (image-list-octets
                                          (second type)
                                          (images-present-value (image-list-of control)))))
                            ((string/= name "ImageList")
                             (replace-at start end
                                         (value-octets type
                                                       (control-value control name)))))))
                  places project))
    (if replacements
        (pack-project (replaced archive replacements))
        (project-octets project))))

(defun pack-project (archive)
  "The reverse of UNPACK-PROJECT."
  (let ((packed (zlib-compress archive))
        (buffer (make-octet-buffer)))
    (put-octets buffer (map 'vector #'char-code "akz"))
    (put-octet buffer 3)
    (put-number buffer 4 (length archive))
    (put-number buffer 4 (adler32 packed))
    (put-octets buffer (map 'octets (lambda (octet) (logxor octet *envelope-mask*))
                            packed))
    (buffer-octets buffer)))

(defun base64-lines (octets &optional (separator (coerce '(#\Return #\Newline) 'string)))
  "OCTETS in base 64, in lines of 76 digits as OpenDCL makes them."
  (let ((text (octets-to-base64 octets)))
    (with-output-to-string (out)
      (loop for start from 0 below (length text) by 76
            do (unless (zerop start) (write-string separator out))
               (write-string text out :start start
                                      :end (min (length text) (+ start 76)))))))
