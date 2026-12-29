;;;; pdf-pages-tests.lisp -- the sizes of the pages of PDF files, whose objects are packed since PDF 1.5.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun pages-of-pdf-text (&rest parts)
  "What cador reads of the pages of the file of the PARTS, strings and vectors of octets."
  (uiop:with-temporary-file (:pathname file :type "pdf")
    (with-open-file (out file :direction :output :if-exists :supersede :element-type '(unsigned-byte 8))
      (dolist (part parts) (write-sequence (if (stringp part) (octets-of-text part) part) out)))
    (loop for (width height) in (clautolisp.cador::%pdf-pages file) collect (list (round (* 72 width)) (round (* 72 height))))))

(test pages-of-pdf-files
  (let* ((catalogue "<< /Type /Catalog /Pages 2 0 R >>")
         (tree "<< /Type /Pages /Count 2 /MediaBox [0 0 200 100] /Kids [3 0 R 4 0 R] >>")
         (one "<</Type/Page/Parent 2 0 R>>") (two "<</Type/Page/Parent 2 0 R/Rotate 270/MediaBox[10 -20 310.0 380]>>")
         (objects (list catalogue tree one two)))
    ;; as they are, with a comment and a string that look like something else, and an older page that counts no more
    (is (equal '((200 100) (400 300))
               (pages-of-pdf-text (format nil "%PDF-1.4~%4 0 obj << /Type /Page /MediaBox [0 0 5 5] >> endobj~%% >> ( no end~%9 0 obj << /Title (a \\) >> 3 0 obj) >> endobj~%")
                                  (format nil "~{~D 0 obj~%~A~%endobj~%~}trailer << /Root 1 0 R >>~%" (loop for object in objects for n from 1 append (list n object))))))
    ;; within an object stream
    (let* ((places (loop with place = 0 for object in objects for n from 1 append (list n place) do (incf place (1+ (length object)))))
           (index (format nil "~{~D ~}" places)) (text (format nil "~A~{~A ~}" index objects))
           (packed (clautolisp.autolisp-opendcl::zlib-compress (octets-of-text text))))
      (is (equal '((200 100) (400 300))
                 (pages-of-pdf-text (format nil "%PDF-1.5~%7 0 obj~%<< /Type /ObjStm /N 4 /First ~D /Filter /FlateDecode /Length ~D >>~%stream~%" (length index) (length packed))
                                    packed (format nil "~%endstream~%endobj~%8 0 obj << /Type /XRef /Root 1 0 R >> endobj~%"))))))
  (is (null (pages-of-pdf-text "no PDF file")))
  (is (null (pages-of-pdf-text (format nil "%PDF-1.4~%1 0 obj << /Type /Catalog")))))
