;;;; pdf-file.lisp -- of a PDF file, what an underlay needs: its pages and their sizes.
;;;;
;;;; The objects are found by reading the file through, not by its cross-reference table, which many files have wrong. Those that are
;;;; within an object stream need *OCTETS-UNPACKER*.

(in-package #:clautolisp.cador)

(defstruct (pdf-file (:conc-name pdf-))
  "OBJECTS: number -> the place behind its obj, or (OCTETS . PLACE) in an object stream."
  octets (objects (make-hash-table)) unpacked)

(defparameter *pdf-blanks* '(0 9 10 12 13 32))
(defparameter *pdf-delimiters* (map 'list #'char-code "()<>[]{}/%"))

(defun %pdf-digit-p (octet) (<= 48 octet 57))

(defun %pdf-skip (octets at)
  "The place of the next token from AT on."
  (loop while (< at (length octets))
        do (let ((octet (aref octets at)))
             (cond ((member octet *pdf-blanks*) (incf at))
                   ((= octet 37) (setf at (or (position-if (lambda (o) (or (= o 10) (= o 13))) octets :start at) (length octets))))
                   (t (return)))))
  at)

(defun %pdf-value (octets at)
  "(values VALUE NEXT) of the object that starts at AT: a number, a string for a name with its slash or a word, (:LIST ...), (:DICTIONARY
(NAME . VALUE) ...), (:REFERENCE NUMBER) or :TEXT. An error behind the end."
  (setf at (%pdf-skip octets at))
  (let ((octet (aref octets at)))
    (flet ((mark-p (at char) (and (< at (length octets)) (= (char-code char) (aref octets at)))))
      (case (code-char octet)
        (#\< (cond ((mark-p (1+ at) #\<)
                    (let ((entries '()))
                      (setf at (+ at 2))
                      (loop
                        (setf at (%pdf-skip octets at))
                        (when (mark-p at #\>) (return (values (cons :dictionary (nreverse entries)) (+ at 2))))
                        (multiple-value-bind (name next) (%pdf-value octets at)
                          (multiple-value-bind (value next) (%pdf-value octets next)
                            (push (cons name value) entries)
                            (setf at next))))))
                   (t (values :text (1+ (position 62 octets :start at))))))
        (#\[ (let ((values '()))
               (incf at)
               (loop
                 (setf at (%pdf-skip octets at))
                 (when (mark-p at #\]) (return (values (cons :list (nreverse values)) (1+ at))))
                 (multiple-value-bind (value next) (%pdf-value octets at) (push value values) (setf at next)))))
        (#\( (let ((depth 0))
               (loop
                 (case (code-char (aref octets at))
                   (#\\ (incf at))
                   (#\( (incf depth))
                   (#\) (when (zerop (decf depth)) (return (values :text (1+ at))))))
                 (incf at))))
        (t
         (let* ((end (or (position-if (lambda (o) (or (member o *pdf-blanks*) (member o *pdf-delimiters*))) octets :start (1+ at))
                         (length octets)))
                (word (map 'string #'code-char (subseq octets at end))))
           (cond ((every #'digit-char-p word)
                  ;; perhaps "12 0 R"
                  (let* ((second (%pdf-skip octets end)) (after (position-if-not #'%pdf-digit-p octets :start second))
                         (third (and after (< second after) (%pdf-skip octets after))))
                    (if (and third (mark-p third #\R))
                        (values (list :reference (parse-integer word)) (1+ third))
                        (values (parse-integer word) end))))
                 ((every (lambda (c) (find c "0123456789+-.")) word)
                  (values (%pdf-real word) end))
                 (t (values word end)))))))))

(defun %pdf-real (word)
  (let* ((minus (find #\- word)) (digits (remove-if (lambda (c) (find c "+-")) word)) (dot (or (position #\. digits) (length digits)))
         (whole (or (parse-integer digits :end dot :junk-allowed t) 0))
         (part (subseq digits (min (length digits) (1+ dot))))
         (value (+ whole (if (and (string/= part "") (every #'digit-char-p part)) (/ (parse-integer part) (expt 10 (length part))) 0))))
    (if minus (- value) value)))

(defun %pdf-entry (dictionary name)
  (and (consp dictionary) (eq :dictionary (first dictionary)) (cdr (assoc name (rest dictionary) :test #'equal))))

(defun %index-pdf-objects (pdf)
  "Note where each \"12 0 obj\" is; the last one with a number counts."
  (let ((octets (pdf-octets pdf)) (at 0))
    (declare (type (simple-array (unsigned-byte 8) (*)) octets) (type (or null fixnum) at))
    (loop
      ;; "obj": SEARCH would take seconds for a large file
      (setf at (loop for i of-type fixnum from at below (- (length octets) 2)
                     when (and (= 111 (aref octets i)) (= 98 (aref octets (1+ i))) (= 106 (aref octets (+ i 2)))) return i))
      (unless at (return))
      (flet ((number-before (end)
               ;; (values NUMBER ITS-START) of the digits before the blanks before END
               (let* ((last (position-if-not (lambda (o) (member o *pdf-blanks*)) octets :end end :from-end t))
                      (start (and last (%pdf-digit-p (aref octets last))
                                  (1+ (or (position-if-not #'%pdf-digit-p octets :end last :from-end t) -1)))))
                 (and start (< (- last start) 10)
                      (values (loop with n = 0 for i from start to last do (setf n (+ (* 10 n) (- (aref octets i) 48))) finally (return n))
                              start)))))
        (multiple-value-bind (generation start) (number-before at)
          (when generation
            (let ((number (number-before start)))
              (when number (setf (gethash number (pdf-objects pdf)) (+ at 3)))))))
      (incf at 3))
    pdf))

(defun %unpack-pdf-objects (pdf)
  "Note the objects that are within the object streams of PDF, those that it has not outside of them."
  (setf (pdf-unpacked pdf) t)
  (let ((octets (pdf-octets pdf)) (found (make-hash-table)))
    (when *octets-unpacker*
      (dolist (at (loop for place being the hash-values of (pdf-objects pdf) when (integerp place) collect place))
        (ignore-errors
         (multiple-value-bind (dictionary next) (%pdf-value octets at)
           (when (and (equal "/ObjStm" (%pdf-entry dictionary "/Type")) (equal "/FlateDecode" (%pdf-filter dictionary)))
             (let* ((word (+ 6 (search (map 'vector #'char-code "stream") octets :start2 next)))
                    (start (1+ (position 10 octets :start word)))
                    (inside (funcall *octets-unpacker* octets start 20000000 t))
                    (first (%pdf-resolved pdf (%pdf-entry dictionary "/First"))) (place 0))
               (loop repeat (%pdf-resolved pdf (%pdf-entry dictionary "/N"))
                     do (multiple-value-bind (number next) (%pdf-value inside place)
                          (multiple-value-bind (offset next) (%pdf-value inside next)
                            ;; that of the stream that stands last
                            (when (< (car (gethash number found '(-1))) at)
                              (setf (gethash number found) (list at inside (+ first offset))))
                            (setf place next)))))))))
      (maphash (lambda (number entry)
                 (unless (gethash number (pdf-objects pdf)) (setf (gethash number (pdf-objects pdf)) (cons (second entry) (third entry)))))
               found))))

(defun %pdf-filter (dictionary)
  (let ((filter (%pdf-entry dictionary "/Filter")))
    (if (and (consp filter) (eq :list (first filter)) (null (cddr filter))) (second filter) filter)))

(defun %pdf-resolved (pdf value &optional (depth 0))
  "VALUE, or for a reference the object that it means; NIL without one."
  (if (and (consp value) (eq :reference (first value)) (< depth 20))
      (let ((place (or (gethash (second value) (pdf-objects pdf))
                       (progn (unless (pdf-unpacked pdf) (%unpack-pdf-objects pdf)) (gethash (second value) (pdf-objects pdf))))))
        (and place
             (%pdf-resolved pdf (if (consp place) (%pdf-value (car place) (cdr place)) (%pdf-value (pdf-octets pdf) place)) (1+ depth))))
      value))

(defun %pdf-root (pdf)
  "The catalogue that the last /Root that can be read means."
  (loop with octets = (pdf-octets pdf) with mark = (map 'vector #'char-code "/Root") with end = (length octets)
        for at = (search mark octets :end2 end :from-end t)
        while at
        do (let ((catalogue (ignore-errors (%pdf-resolved pdf (%pdf-value octets (+ at 5))))))
             (when (%pdf-entry catalogue "/Pages") (return catalogue)))
           (setf end at)))

(defun %pdf-page-size (pdf box crop turn)
  "(WIDTH HEIGHT) in inches of a page: what both boxes have, turned by TURN degrees."
  (flet ((box (value)
           (let ((numbers (mapcar (lambda (n) (%pdf-resolved pdf n)) (rest (%pdf-resolved pdf value)))))
             (and (= 4 (length numbers)) (every #'realp numbers)
                  (destructuring-bind (a b c d) numbers (list (min a c) (min b d) (max a c) (max b d)))))))
    (let* ((media (or (box box) '(0 0 612 792))) (crop (or (box crop) media)))
      (destructuring-bind (a b c d) (list (max (first media) (first crop)) (max (second media) (second crop))
                                          (min (third media) (third crop)) (min (fourth media) (fourth crop)))
        (let ((size (if (and (< a c) (< b d)) (list (- c a) (- d b)) (list (- (third media) (first media)) (- (fourth media) (second media))))))
          (mapcar (lambda (n) (/ (%num n) 72)) (if (oddp (round (if (realp turn) turn 0) 90)) (reverse size) size)))))))

(defun %pdf-pages (path)
  "The (WIDTH HEIGHT) in inches of the pages of the PDF file PATH, in their order; NIL when it cannot be read."
  (ignore-errors
   (let* ((octets (with-open-file (in path :element-type '(unsigned-byte 8))
                    (let ((octets (make-array (file-length in) :element-type '(unsigned-byte 8)))) (read-sequence octets in) octets)))
          (pages '()) (seen (make-hash-table :test 'equal)))
     (when (search (map 'vector #'char-code "%PDF-") octets :end2 (min 1100 (length octets)))
       (let ((pdf (%index-pdf-objects (make-pdf-file :octets octets))))
         (labels ((walk (reference box crop turn depth)
                    (unless (or (gethash reference seen) (< 60 depth))
                      (setf (gethash reference seen) t)
                      (let ((node (%pdf-resolved pdf reference)))
                        (flet ((own (name inherited) (or (%pdf-entry node name) inherited)))
                          (let ((box (own "/MediaBox" box)) (crop (own "/CropBox" crop)) (turn (own "/Rotate" turn))
                                (kids (%pdf-resolved pdf (%pdf-entry node "/Kids"))))
                            (cond (kids (dolist (kid (rest kids)) (walk kid box crop turn (1+ depth))))
                                  ((%pdf-entry node "/Type")
                                   (push (%pdf-page-size pdf box crop (%pdf-resolved pdf turn)) pages)))))))))
           (walk (%pdf-entry (%pdf-root pdf) "/Pages") nil nil nil 0))
         (nreverse pages))))))

(defvar *pdf-pages-read* '()
  "((PATH DATE . PAGES) ...) of the files that were read last.")

(defun %pages-of-pdf (path)
  "What %PDF-PAGES gives for the file PATH, read again only when it has changed."
  (let* ((date (ignore-errors (file-write-date path))) (name (namestring path)) (entry (assoc name *pdf-pages-read* :test #'equal)))
    (cond ((null date) nil)
          ((and entry (eql date (second entry))) (cddr entry))
          (t (let* ((pages (%pdf-pages path)) (others (remove name *pdf-pages-read* :key #'first :test #'equal)))
               (setf *pdf-pages-read* (cons (list* name date pages) (subseq others 0 (min 15 (length others)))))
               pages)))))
