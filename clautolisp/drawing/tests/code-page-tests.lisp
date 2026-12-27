(in-package #:clautolisp.drawing.tests)

(in-suite drawing-suite)

;;;; The texts of DXF files before release 2007 (probe-code-pages, 2026-12-26).

(defun %bytes-of-file (file)
  (with-open-file (s file :element-type '(unsigned-byte 8))
    (let ((bytes (make-array (file-length s) :element-type '(unsigned-byte 8)))) (read-sequence bytes s) bytes)))

(defun %only-text (drawing)
  (let ((found nil))
    (do-entities (entity drawing) (setf found (cdr (assoc 1 (clautolisp.drawing:entity-handle-data entity)))))
    found))

(defun %text-of-old-file (page bytes &key (version "AC1015") binary)
  "The TEXT, whose bytes are BYTES, a string, that a file of VERSION in PAGE has, and the page of the drawing. With BINARY, of
that file written again in the binary form."
  (uiop:with-temporary-file (:pathname file :type "dxf")
    (with-open-file (s file :direction :output :if-exists :supersede :external-format :iso-8859-1)
      (format s "0~%SECTION~%2~%HEADER~%9~%$ACADVER~%1~%~A~%" version)
      (when page (format s "9~%$DWGCODEPAGE~%3~%~A~%" page))
      (format s "0~%ENDSEC~%0~%SECTION~%2~%ENTITIES~%0~%TEXT~%5~%1F0~%8~%0~%10~%0.0~%20~%0.0~%40~%1.0~%1~%~A~%0~%ENDSEC~%0~%EOF~%"
              bytes))
    (let ((drawing (read-drawing file)))
      (when binary
        (write-drawing drawing file :format :dxf-binary :version (intern version :keyword))
        (setf drawing (read-drawing file)))
      (values (%only-text drawing) (drawing-codepage drawing) drawing))))

(defun %codes (&rest codes) (map 'string #'code-char codes))

(test an-old-dxf-file-is-read-in-its-page
  (loop for (page bytes text) in `(("ANSI_1251" ,(%codes #xC6 #xE9 #x80) ,(%codes #x416 #x439 #x402))
                                   ("ansi_1251" ,(%codes #xC6) ,(%codes #x416))
                                   ("ANSI_1250" ,(%codes #xC8 #xE9) ,(%codes #x10C #xE9))
                                   ("ANSI_1252" ,(%codes #x80 #xE9) ,(%codes #x20AC #xE9))
                                   ("DOS850" ,(%codes #x82 #x8A) ,(%codes #xE9 #xE8))
                                   ;; the second byte is a backslash
                                   ("ANSI_932" ,(%codes #x93 #xFA #x83 #x5C #xB1 65) ,(%codes #x65E5 #x30BD #xFF71 65))
                                   ("ANSI_936" ,(%codes #xD6 #xD0) ,(%codes #x4E2D))
                                   ("ANSI_949" ,(%codes #xC7 #xD1) ,(%codes #xD55C))
                                   ("ANSI_950" ,(%codes #xA5 #x5C) ,(%codes #x529F))
                                   ;; two bytes that are no character
                                   ("ANSI_932" ,(%codes 65 #xFC #xFC 66) "A\\M+1FCFCB")
                                   ;; BricsCAD's only
                                   ("ISO8859-5" ,(%codes #xD0) ,(%codes #x430))
                                   ("MAC-ROMAN" ,(%codes #x8E #xBD) ,(%codes #xE9 #x2126))
                                   ("GB2312" ,(%codes #xD6 #xD0) ,(%codes #x4E2D))
                                   ;; no page, or one that says nothing
                                   (nil ,(%codes #x80 #xE9) ,(%codes #x20AC #xE9))
                                   ("FOO" ,(%codes #x80) ,(%codes #x20AC))
                                   ("ANSI_1251" "\\U+20AC\\M+193FA\\M+2D6D0\\M+3A4A4\\M+4B0A1\\M+5B0A1"
                                                ,(%codes #x20AC #x65E5 #x7B22 #x3134 #xC330 #x554A))
                                   ;; what is no such thing stays
                                   ("ANSI_1252" "\\U+12\\M+9ABCD\\M+1" "\\U+12\\M+9ABCD\\M+1")
                                   ("ANSI_1252" "\\U+D83D\\U+DE00" ,(%codes #x1F600))
                                   ("ANSI_1252" "\\U+D83Dx" ,(%codes #xFFFD 120)))
        do (is (equal text (%text-of-old-file page bytes)) "~A ~S" page bytes)
           (is (equal text (%text-of-old-file page bytes :version "AC1009")))
           (is (equal text (%text-of-old-file page bytes :binary t))))
  (let ((clautolisp.drawing:*read-as-autocad-p* (constantly t)))
    ;; the escapes are read in newer files too
    (is (equal (%codes 97 #x416) (%text-of-old-file "ANSI_1252" "a\\U+0416" :version "AC1024")))
    (is (equal (%codes 97 #x416) (%text-of-old-file "ANSI_1252" "a\\U+0416" :version "AC1024" :binary t)))
    (is (equal (%codes #xD0) (%text-of-old-file "ISO8859-5" (%codes #xD0))))
    (is (equal "ANSI_1252" (nth-value 1 (%text-of-old-file "ISO8859-5" "a")))))
  (is (equal "a\\U+0416" (%text-of-old-file "ANSI_1252" "a\\U+0416" :version "AC1024")))
  (is (equal "a\\U+0416" (%text-of-old-file "ANSI_1252" "a\\U+0416" :version "AC1024" :binary t)))
  (is (equal "ANSI_1251" (nth-value 1 (%text-of-old-file "ansi_1251" "a"))))
  (is (equal "ANSI_1252" (nth-value 1 (%text-of-old-file "FOO" "a")))))

(test an-old-dxf-file-is-written-in-the-page-of-the-drawing
  (loop for (page bytes) in `(("ANSI_1251" ,(%codes #xC6 #xE9 #x98)) ("ANSI_932" ,(%codes #x93 #xFA #x83 #x5C))
                              ("ANSI_950" ,(%codes #xA4 #x51)) ("ANSI_1252" ,(%codes #x80 #xE9)))
        do (uiop:with-temporary-file (:pathname file :type "dxf")
             (write-drawing (nth-value 2 (%text-of-old-file page (concatenate 'string bytes "\\U+0E20"))) file
                            :format :dxf-ascii :version :ac1018)
             (let ((written (%bytes-of-file file)))
               (is (search (map 'vector #'char-code (concatenate 'string bytes "\\U+0E20")) written) "~A" page)
               (is (search (map 'vector #'char-code page) written)))
             ;; and in UTF-8 in a newer one
             (write-drawing (nth-value 2 (%text-of-old-file page bytes)) file :format :dxf-ascii :version :ac1024)
             (is (equal (%text-of-old-file page bytes)
                        (%only-text (read-drawing file))))))
  ;; a character of no page, beyond the 16 bits, goes in two halves
  (is (equal "\\U+D83D\\U+DE00" (clautolisp.drawing::encode-code-page (%codes #x1F600) (clautolisp.drawing::code-page-named "")))))
