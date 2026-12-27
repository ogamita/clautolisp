(in-package #:clautolisp.drawing)

;;;; DXF files of the formats before that of 2018: what is newer than the format is left out, or written as it was then.
;;;; AutoCAD refuses a whole file for one group that the format did not have. Measured: files of 2018 with 13,000 objects that
;;;; AutoCAD 2022 saved as 2010, 2007, 2004 and 2000, compared object by object.

(defvar *dxf-output-version* nil
  "The DXF $ACADVER version (a keyword such as :ac1032 for DWG 2018) the
writer emits. Bound by DXF-WRITE-DRAWING / -BINARY-DRAWING from their VERSION
argument; NIL falls back to the drawing's own version, then the R2013 default.")

(defparameter *dimension-types* '("DIMENSION" "ARC_DIMENSION" "LARGE_RADIAL_DIMENSION"))

(defparameter *groups-since*
  `(("AC1027" ("MLEADERSTYLE") "AcDbMLeaderStyle" 298)
    ("AC1032" ("ACDBDETAILVIEWSTYLE" "ACDBSECTIONVIEWSTYLE") "AcDbModelDocViewStyle" 90 300)
    ("AC1027" ("LAYER") "AcDbLayerTableRecord" 348)
    ("AC1021" ("LAYER") "AcDbLayerTableRecord" 347)
    ("AC1024" ,*dimension-types* "AcDbDimension" 280)
    ("AC1024" ("MLEADERSTYLE") "AcDbMLeaderStyle" 179 271 272 273)
    ("AC1024" ("MULTILEADER") "AcDbMLeader" 270 271 272 273)
    ("AC1024" ("WIPEOUT") "AcDbWipeout" 290)
    ("AC1021" ,*dimension-types* "AcDbDimension" 73 74 75)
    ("AC1021" ("ATTDEF") "AcDbAttributeDefinition" 280)
    ("AC1021" ("ATTRIB") "AcDbAttribute" 280)
    ("AC1021" ("BLOCK_RECORD") "AcDbBlockTableRecord" 280 281)
    ("AC1021" ("MATERIAL") "AcDbMaterial" 94)
    ("AC1021" ("MTEXT") "AcDbMText" 46)
    ("AC1021" ("TABLESTYLE") "AcDbTableStyle" 1 90 91)
    ("AC1021" ("VIEWPORT") "AcDbViewport" 61 63 141 142 282 292 348 421)
    ("AC1021" ("VPORT") "AcDbViewportTableRecord" 60 61 63 141 142 282 292 348 421)
    ("AC1018" ("HATCH") "AcDbHatch" 450 451 452 453 460 461 462 463 421 470)
    ("AC1018" ("LAYOUT" "PLOTSETTINGS") "AcDbPlotSettings" 76 77 78)
    ("AC1018" ("ACDBDETAILVIEWSTYLE") "AcDbDetailViewStyle" 62)
    ("AC1018" ("ACDBSECTIONVIEWSTYLE") "AcDbSectionViewStyle" 62)
    ("AC1018" ("VIEWPORT") "AcDbViewport" 170)
    ("AC1018" ("LAYER") "AcDbLayerTableRecord" 420 430 440)
    ("AC1018" t "AcDbEntity" 420 430 440))
  "(FORMAT TYPES SUBCLASS CODE ...): the groups that the objects of TYPES have in the part SUBCLASS since FORMAT.")

(defun %newer-groups (type format)
  "((SUBCLASS CODE ...) ...): the groups of an object of TYPE that a file of FORMAT does not have."
  (loop for (since types subclass . codes) in *groups-since*
        when (and (string< format since) (or (eq types t) (member type types :test #'string-equal)))
          collect (cons subclass codes)))

(defun %without-newer-groups (data type format)
  "The groups DATA of an object of TYPE without those that FORMAT does not have. Extended data stay."
  (let ((newer (%newer-groups type format)))
    (if (null newer)
        data
        (let ((part nil) (extended nil))
          (remove-if (lambda (pair)
                       (when (consp pair)
                         (case (car pair)
                           (100 (setf part (cdr pair)) nil)
                           (1001 (setf extended t) nil)
                           (t (and (not extended) (stringp part)
                                   (loop for (subclass . codes) in newer
                                           thereis (and (member (car pair) codes) (string-equal part subclass))))))))
                     data)))))

;;; Before 2010 the size of the picture of a proxy was a group 92, now 160.

(defun %picture-size (data old new)
  "DATA with the size of the picture, a group OLD, in a group NEW."
  (let* ((part (member '(100 . "AcDbEntity") data :test #'equal))
         (end (member 100 (rest part) :key (lambda (pair) (and (consp pair) (car pair)))))
         (size (find old (ldiff part end) :key (lambda (pair) (and (consp pair) (car pair))))))
    (if size (substitute (cons new (cdr size)) size data :test #'eq :count 1) data)))

;;; A table and a table style have their version, the first 280, since 2010. (A later 280 says whether the title is suppressed.)

(defun %without-version (data subclass)
  (let ((part (member (cons 100 subclass) data :test #'equal)))
    (if (and part (consp (second part)) (eql 280 (car (second part))))
        (append (ldiff data (rest part)) (cddr part))
        data)))

;;; Since 2018 the columns of an MTEXT are in an object inside it.

(defun %mtext-without-columns (data)
  (let ((columns (member 101 data :key (lambda (pair) (and (consp pair) (car pair))))))
    (if columns
        (append (ldiff data columns) (member 1001 columns :key (lambda (pair) (and (consp pair) (car pair)))))
        data)))

;;; A value was some groups between a 93 and "ACVALUE_END" since 2007; before, only its kind, 90, and itself.

(defun %old-value (groups)
  "The groups of a value, those from its 93 to the one before its 304, as before 2007."
  (let ((value (remove-if (lambda (pair) (member (car pair) '(93 94 300 302 304))) groups)))
    (if (equal value '((90 . 0))) '((90 . 0) (91 . 0)) value)))

(defun %value-end (groups)
  "The rest of GROUPS after the end of the value they begin with."
  (rest (member "ACVALUE_END" groups :key #'cdr :test #'equal)))

(defun %old-field (data)
  "The groups DATA of a FIELD as before 2007: a group 4 after the count of its objects, and the short values."
  (let ((result '()) (rest data) (named nil))
    (loop while rest
          do (let ((pair (first rest)))
               (if (and named (eql 93 (car pair)))
                   ;; the value after a name
                   (let ((end (%value-end rest)))
                     (setf result (revappend (%old-value (ldiff rest end)) result) rest end named nil))
                   (progn (pop rest)
                          (push pair result)
                          (setf named (member (car pair) '(6 7)))
                          (when (and (eql 97 (car pair)) (not (assoc 4 data))) (push (cons 4 "") result))))))
    (nreverse result)))

;;; An edge of a hatch that is a spline has the number of its fit points, a 97, with them and its tangents, since 2010. The
;;; paths too end with a 97, the number of the objects they come from.

(defun %converted-spline-edges (data convert)
  "The groups DATA of a HATCH with what follows each edge that is a spline, from its first 97 on, changed by CONVERT, a function
of these groups."
  (let ((result '()) (rest data) (spline nil) (path nil))
    (loop while rest
          do (let ((pair (first rest)))
               (cond ((not (consp pair)))
                     ((eql 92 (car pair)) (setf path (not (logtest 2 (cdr pair))) spline nil))
                     ((and path (eql 72 (car pair))) (setf spline (eql 4 (cdr pair))))
                     ((eql 75 (car pair)) (setf path nil spline nil)))
               ;; what is after the last of its points
               (if (and spline (consp pair) (member (car pair) '(10 42)) (not (member (car (second rest)) '(10 42))))
                   (setf result (cons pair result) rest (funcall convert (rest rest)) spline nil)
                   (progn (push pair result) (pop rest)))))
    (nreverse result)))

(defun %without-fit-points (groups)
  "GROUPS, those after the points of a spline edge, without its fit points."
  (if (eql 97 (car (first groups)))
      (member-if-not (lambda (pair) (member (car pair) '(11 12 13))) (rest groups))
      groups))

(defun %with-fit-points (groups)
  "GROUPS, those after the points of a spline edge, with the number of its fit points when it has none."
  (if (and (eql 97 (car (first groups))) (member (car (second groups)) '(97 11 12 13 72)))
      groups
      (cons (cons 97 0) groups)))

;;; The last 295 of a multileader is there since 2013; its context has another.

(defun %multileader-without-direction (data)
  (let* ((context (member '(301 . "}") data :test #'equal))
         (last (member 295 context :key (lambda (pair) (and (consp pair) (car pair))))))
    (if last (append (ldiff data last) (rest last)) data)))

;;; A cell of a table had a 177, its own settings in 16 bits, where it has a 91 since 2007; its text came before them.

(defun %cells-of (data)
  "The groups DATA of a table before its first cell, and the list of the groups of its cells, each from its 171 on."
  (let ((first (member 171 (member '(100 . "AcDbTable") data :test #'equal) :key #'car)) (cells '()) (end nil))
    (loop for (pair . more) on first
          until (or (member (car pair) '(-3 1001)) (and (eql 100 (car pair)) (setf end (cons pair more))))
          do (if (eql 171 (car pair)) (push (list pair) cells) (push pair (first cells)))
          finally (when (and pair (member (car pair) '(-3 1001))) (setf end (cons pair more))))
    (values (ldiff data first) (nreverse (mapcar #'reverse cells)) end)))

(defun %cell-content-text (value)
  "The text of the groups VALUE of a cell since 2007."
  (format nil "~{~A~}" (loop for (code . text) in value when (and (member code '(302 303)) (stringp text)) collect text)))

(defun %text-chunks (text)
  "TEXT in groups 2 of 250 characters and, the last part, 1."
  (loop for (part . more) on (mtext-parts text) collect (cons (if more 2 1) part)))

(defun %old-cell (cell)
  (let* ((value (member 301 cell :key #'car))
         (look (ldiff cell value))
         (field (find 344 cell :key #'car))
         (flags (logand #xffff (or (cdr (find 91 look :key #'car)) 0)))
         (place (member 145 look :key #'car)))
    (append (loop for pair in (ldiff look (rest place))
                  collect (if (eql 91 (car pair)) (cons 177 (if (< flags #x8000) flags (- flags #x10000))) pair))
            (cond (field (list field))
                  ((eql 2 (cdr (assoc 171 look))) nil)
                  (t (%text-chunks (%cell-content-text value))))
            (remove-if (lambda (pair) (member (car pair) '(92 344))) (rest place)))))

(defun %new-cell (cell)
  "The groups CELL of a file before 2007 as since then."
  (let* ((place (member 145 cell :key #'car))
         (field (find 344 cell :key #'car))
         (block (eql 2 (cdr (assoc 171 cell))))
         (texts (and (not block) (remove-if-not (lambda (pair) (member (car pair) '(1 2))) (rest place))))
         (text (format nil "~{~A~}" (mapcar #'cdr texts)))
         (own (or (cdr (find 177 cell :key #'car)) 0))
         (kind (if (or field block (string/= "" text)) 4 0)))
    (append (loop for pair in (ldiff cell (rest place))
                  collect (if (eql 177 (car pair))
                              (cons 91 (logior (logand #xffff own) (if (string= "" text) 0 262144)
                                               ;; that the lines below and to the left are shown or hidden has bits beyond the 16: set
                                               ;; with those of their colour and width
                                               (if (logtest #x1100 own) #x10000 0) (if (logtest #x2200 own) #x20000 0)))
                              pair))
            (remove-if (lambda (pair) (or (eql 344 (car pair)) (member pair texts :test #'eq))) (rest place))
            (list (cons 92 0))
            (when field (list field))
            (list (cons 301 "CELL_VALUE") (cons 93 (cond ((or field block) 1) ((zerop kind) 7) (t 6))) (cons 90 kind))
            (when (and (eql kind 4) (not field) (not block)) (list (cons 1 text)))
            (list (cons 94 0) (cons 300 "") (cons 302 text) (cons 304 "ACVALUE_END")))))

(defun %converted-cells (data convert)
  (multiple-value-bind (head cells end) (%cells-of data)
    (append head (loop for cell in cells append (funcall convert cell)) end)))

(defun %new-field (data)
  "The groups DATA of a FIELD of a file before 2007 as since then."
  (let ((named nil) (value nil) (result '()))
    (flet ((close-value ()
             (when value
               (let* ((value (shiftf value nil)) (kind (cdr (first (last value)))) (own (rest (reverse value))))
                 (setf result (revappend (append (list (cons 93 0) (cons 90 kind))
                                                 (if (eql kind 0) nil own)
                                                 (list (cons 94 0) (cons 300 "") (cons 302 "") (cons 304 "ACVALUE_END")))
                                         result))))))
      (dolist (pair data)
        (cond ((and named (eql 90 (car pair))) (setf value (list pair) named nil))
              ((and value (not (member (car pair) '(6 7 301 -3 1001)))) (push pair value))
              (t (close-value)
                 (setf named (member (car pair) '(6 7)))
                 (push pair result))))
      (close-value))
    (nreverse result)))

(defparameter *visual-style-codes*
  '(71 72 73 90 40 41 63 74 91 64 65 75 175 42 92 66 43 76 77 78 67 79 170 171 290 93 44 173)
  "The codes that the values of a visual style had before 2013, in the order of the values.")

(defparameter *later-visual-style-values*
  '((290 . 0) (290 . 1) (290 . 1) (290 . 0) (290 . 0) (290 . 0) (290 . 0) (290 . 0) (290 . 0) (90 . 50) (40 . 0.0d0) (40 . 1.0d0) (90 . 0)
    (62 . 18) (90 . 50) (90 . 3) (62 . 5) (420 . 255) (290 . 0) (90 . 50) (90 . 50) (90 . 50) (290 . 0) (90 . 50) (62 . 256) (40 . 1.0d0)
    (90 . 2) (1 . "strokes_ogs.tif") (290 . 0) (40 . 1.0d0) (40 . 1.0d0))
  "The values that a visual style has since 2013 after those of *VISUAL-STYLE-CODES*, as AutoCAD 2022 gives them to an old one.")

(defun %visual-style-as-now (data)
  "The groups DATA of a VISUALSTYLE as since 2013 when they are of an older file."
  (let ((values (member 71 data :key #'car)) (result '()))
    (if (or (null values) (not (member 173 values :key #'car)))
        data
        (flet ((put (code value flag) (push (cons code value) result) (push (cons 176 flag) result)))
          (loop for code in *visual-style-codes*
                for place = (member code values :key #'car)
                for value = (or (cdr (first place)) 0)
                for color = (and (<= 63 code 67) (eql (+ code 358) (car (second place))) (cdr (second place)))
                for flag = (or (cdr (assoc 176 (subseq place 0 (min (length place) 3)))) 1)
                do (cond ((member code '(40 41)) (put 40 (abs value) flag))
                         ((<= 63 code 67)
                          (push (cons 62 value) result)
                          (when color (push (cons 420 color) result))
                          (push (cons 176 flag) result))
                         (t (put (case code (290 290) ((42 43 44) 40) (t 90)) value flag))))
          (loop for ((code . value) . more) on *later-visual-style-values*
                do (push (cons code value) result)
                   (unless (eql 420 (car (first more)))
                     ;; the colour 256 and the number after it are not its own
                     (push (cons 176 (if (or (eql value 256) (and (eql 40 code) (eql 90 (car (first more))) (eql 2 (cdr (first more))))) 0 1)) result)))
          (append (remove-if (lambda (pair) (member (car pair) '(177 291))) (ldiff data values))
                  (list (cons 177 3) (cons 291 (or (cdr (assoc 291 data)) 0)) (cons 70 58))
                  (nreverse result)
                  (member-if (lambda (pair) (member (car pair) '(-3 1001))) values))))))

(defun %old-visual-style (data format)
  "The groups DATA of a VISUALSTYLE as before 2013: each value has a code of its own, and there are fewer. Before 2010 the
opacity and the shininess are negative when the style does not use them, which its group 90 says with the bits 1 and 2."
  (let* ((count (member 70 (rest (member 70 data :key #'car)) :key #'car))
         (head (ldiff data count))
         (extended (member 1001 count :key #'car))
         (flags (string<= "AC1024" format))
         (values '())
         (used 0))
    (if (or (null count) (not (assoc 177 head)))
        data
        (progn
          ;; each value with its colour and its flag
          (dolist (pair (ldiff (rest count) extended))
            (case (car pair)
              (176 (when values (push pair (rest (last (first values))))))
              (420 (when values (setf (first values) (append (first values) (list pair)))))
              (t (push (list pair) values))))
          (setf values (nreverse values)
                used (or (cdr (first (nth (position 90 *visual-style-codes*) values))) 0))
          (append (if flags
                      (substitute '(177 . 2) 177 head :test #'eql :key #'car)
                      (remove-if (lambda (pair) (member (car pair) '(177 291))) head))
                  (loop for code in *visual-style-codes*
                        for value in values
                        for number = (cdr (first value))
                        append (cons (cons code (if (and (member code '(40 41)) (not flags) (not (logtest used (- code 39))))
                                                        (- (abs number))
                                                        number))
                                     (loop for (own . setting) in (rest value)
                                           if (eql 420 own) collect (cons (+ code 358) setting) ; 63 -> 421 ... 67 -> 425
                                             else if flags collect (cons own setting)))
                        when (and (eql code 41) (not flags)) append '((62 . 5))
                        when (and (eql code 290) (not flags)) append '((174 . 0)))
                  (unless flags (list (cons 291 (or (cdr (assoc 291 head)) 0)) (cons 45 0.0d0)))
                  extended)))))

;;; The version of a proxy is in two groups, 71 and 97, since 2018, before in one, 95; the size of its strings and of its data, in
;;; bits, in 162 and 161 since 2010, before in 96 and 93. Before 2007 the strings came after the data, in the same bits: they, their
;;; number in 16 bits, the lower byte first, and a last bit that says that there are some. (AutoCAD 2022, 2026-12-26.)

(defun %hex-of-groups (groups)
  "The bytes, a vector, of the strings of digits in GROUPS."
  (let* ((texts (mapcar #'cdr groups)) (bytes (make-array (floor (reduce #'+ texts :key #'length) 2) :element-type '(unsigned-byte 8)))
         (at 0) (high nil))
    (dolist (text texts bytes)
      (loop for char across text
            for digit = (or (digit-char-p char 16) 0)
            do (if high
                   (setf (aref bytes at) (+ (* 16 high) digit) at (1+ at) high nil)
                   (setf high digit))))))

(defun %groups-of-hex (code bytes)
  "BYTES as strings of digits in groups CODE, 127 bytes each."
  (let ((digits "0123456789ABCDEF"))
    (loop for from from 0 below (length bytes) by 127
          collect (let* ((to (min (length bytes) (+ from 127))) (text (make-string (* 2 (- to from)))))
                    (loop for at from from below to for place from 0 by 2 for byte = (aref bytes at)
                          do (setf (char text place) (char digits (ash byte -4)) (char text (1+ place)) (char digits (logand byte 15))))
                    (cons code text)))))

(defun %bit-at (bytes at)
  (if (< at (* 8 (length bytes))) (ldb (byte 1 (- 7 (mod at 8))) (aref bytes (floor at 8))) 0))

(defun %bits-of (bytes from count)
  "COUNT bits of BYTES from the bit FROM on, as bytes."
  (let ((result (make-array (ceiling count 8) :element-type '(unsigned-byte 8) :initial-element 0)))
    (if (zerop (mod from 8))
        (replace result bytes :start2 (min (length bytes) (floor from 8)))
        (dotimes (i count) (setf (ldb (byte 1 (- 7 (mod i 8))) (aref result (floor i 8))) (%bit-at bytes (+ from i)))))
    (unless (zerop (mod count 8))
      (setf (ldb (byte (- 8 (mod count 8)) 0) (aref result (1- (length result)))) 0))
    result))

(defun %joined-bits (&rest parts)
  "(values BYTES COUNT) of PARTS, each (BYTES COUNT)."
  (let* ((count (reduce #'+ parts :key #'second))
         (result (make-array (ceiling count 8) :element-type '(unsigned-byte 8) :initial-element 0)) (at 0))
    (loop for (bytes size) in parts
          do (if (zerop (mod at 8))
                 (replace result (%bits-of bytes 0 size) :start1 (floor at 8))
                 (dotimes (i size) (setf (ldb (byte 1 (- 7 (mod (+ at i) 8))) (aref result (floor (+ at i) 8))) (%bit-at bytes i))))
             (incf at size))
    (values result count)))

(defun %word-bytes (word) (vector (logand 255 word) (ash word -8)))

(defun %proxy-bits (data strings)
  "(values BYTES COUNT) of a proxy before 2007 with DATA and STRINGS, each (BYTES COUNT)."
  (let ((size (second strings)))
    (cond ((zerop size) (%joined-bits data (list #(0) 1)))
          ((< size #x8000) (%joined-bits data strings (list (%word-bytes size) 16) (list #(128) 1)))
          (t (%joined-bits data strings (list (%word-bytes (ash size -15)) 16)
                           (list (%word-bytes (logior #x8000 (logand #x7fff size))) 16) (list #(128) 1))))))

(defun %proxy-parts (bytes count)
  "The data and the strings, each (BYTES COUNT), of the COUNT bits BYTES of a proxy before 2007."
  (flet ((word (at) (let ((bytes (%bits-of bytes at 16))) (+ (aref bytes 0) (* 256 (aref bytes 1))))))
    (if (or (< count 17) (zerop (%bit-at bytes (1- count))))
        (list (list (%bits-of bytes 0 (max 0 (1- count))) (max 0 (1- count))) (list #() 0))
        (let* ((end (- count 17)) (size (word end)))
          (when (logtest #x8000 size) (setf end (- end 16) size (logior (logand #x7fff size) (ash (if (minusp end) 0 (word end)) 15))))
          (let ((start (max 0 (- end size))))
            (list (list (%bits-of bytes 0 start) start) (list (%bits-of bytes start (- end start)) (- end start))))))))

(defun %proxy-class (data)
  "The groups of the proxy itself in DATA, and those after them, or NIL."
  (let* ((part (find-if (lambda (rest) (member (first rest) '((100 . "AcDbProxyObject") (100 . "AcDbProxyEntity")) :test #'equal))
                        (loop for rest on data collect rest)))
         (end (member-if (lambda (pair) (member (car pair) '(100 -3 1001))) (rest part))))
    (when part (values (ldiff (rest part) end) end))))

(defun %own-group (code groups) (cdr (assoc code groups)))

(defun %proxy-with (data groups version sizes)
  "DATA, that of a proxy whose own groups are GROUPS, with the groups VERSION for its version and SIZES for its data."
  (let ((end (nth-value 1 (%proxy-class data))))
    (append (ldiff data (nthcdr (- (length data) (length groups) (length end)) data))
            (loop for pair in groups
                  if (and (member (car pair) '(71 95)) version) append (shiftf version nil)
                    else if (and (member (car pair) '(162 161 96 93 311 310)) sizes) append (shiftf sizes nil)
                      else unless (member (car pair) '(71 95 97 162 161 96 93 311 310)) collect pair)
            (unless (assoc 94 groups) (list (cons 94 0)))
            end)))

(defun %proxy-streams (groups)
  "The data and the strings, each (BYTES COUNT), of the proxy with the groups GROUPS of any format; NIL when it has none."
  (flet ((bytes (code) (%hex-of-groups (remove code groups :key #'car :test-not #'eql))))
    (let ((data (or (%own-group 161 groups) (%own-group 93 groups))) (strings (or (%own-group 162 groups) (%own-group 96 groups))))
      (cond ((null data) nil)
            (strings (list (list (bytes 310) data) (list (bytes 311) strings)))
            (t (%proxy-parts (bytes 310) data))))))

(defun %proxy-as-now (data)
  (let* ((groups (%proxy-class data)) (version (%own-group 95 groups)))
    (if (null version)
        data
        (destructuring-bind (&optional own strings) (%proxy-streams groups)
          (%proxy-with data groups (list (cons 71 (logand #xffff version)) (cons 97 (ash version -16)))
                       (when own
                         (append (list (cons 162 (second strings))) (%groups-of-hex 311 (first strings))
                                 (list (cons 161 (second own))) (%groups-of-hex 310 (first own)))))))))

(defun %old-proxy (data format)
  (let* ((groups (%proxy-class data)) (low (%own-group 71 groups)))
    (if (null low)
        data
        (destructuring-bind (&optional own strings) (%proxy-streams groups)
          (%proxy-with data groups (list (cons 95 (+ low (ash (or (%own-group 97 groups) 0) 16))))
                       (cond ((null own) nil)
                             ((string< format "AC1021")
                              (multiple-value-bind (bytes count) (%proxy-bits own strings) (cons (cons 93 count) (%groups-of-hex 310 bytes))))
                             (t (let ((old (string< format "AC1024")))
                                  (append (list (cons (if old 96 162) (second strings))) (%groups-of-hex 311 (first strings))
                                          (list (cons (if old 93 161) (second own))) (%groups-of-hex 310 (first own)))))))))))

;;; What a table has beside its cells since 2007, and the styles of its cells, are objects that AutoCAD leaves out of an older
;;; file, with the XRECORDs that own them.

(defvar *dxf-left-out* nil "The objects that the file being written does not have: a hash table by handle, or NIL.")

;;; The converter that makes a DWG file of a DXF one does not know every type.

(defvar *dxf-types-left-out* '()
  "The types whose objects the file being written shall not have; one with a * at its end stands for all that begin so.")

(defun type-listed-p (type types)
  "True when TYPE is one of TYPES, where a name with a * at its end stands for all that begin so."
  (and (stringp type)
       (some (lambda (name)
               (let ((end (1- (length name))))
                 (if (char= #\* (char name end))
                     (and (<= end (length type)) (string-equal name type :end1 end :end2 end))
                     (string-equal name type))))
             types)))

(defun left-out-p (handle) (and *dxf-left-out* (stringp handle) (gethash handle *dxf-left-out*)))

(defun left-out-objects (drawing format)
  "The objects of DRAWING that a file of FORMAT does not have, a hash table by handle; NIL when there is none."
  (let ((oldp (and (string<= "AC1015" format) (string< format "AC1021"))) (types *dxf-types-left-out*))
    (when oldp (setf types (append '("TABLECONTENT" "TABLEGEOMETRY" "CELLSTYLEMAP") types)))
    (let ((table (make-hash-table :test #'equalp)))
      (flet ((note (test)
               (map-entities (lambda (entity)
                               (let ((data (entity-handle-data entity)))
                                 (when (funcall test (cdr (assoc 0 data)) data) (setf (gethash (entity-handle-id entity) table) t))))
                             drawing)))
        (when types
          (note (lambda (type data) (declare (ignore data)) (type-listed-p type types))))
        (unless (zerop (hash-table-count table))
          ;; and the data that tell AutoCAD where such an object is
          (let ((*dxf-left-out* table))
            (note (lambda (type data)
                    (and (equalp type "XRECORD") (some (lambda (pair) (and (consp pair) (eql 360 (car pair)) (left-out-p (cdr pair)))) data)))))
          table)))))

(defun %without-left-out (data)
  "The groups DATA of an object without its pointers to objects that the file does not have: a dictionary loses the entry,
another object has the null pointer, and no such reactor."
  (flet ((lost-p (pair) (and (consp pair) (member (car pair) '(330 340 350 360)) (left-out-p (cdr pair)))))
    (cond ((or (null *dxf-left-out*) (notany #'lost-p data)) data)
          ((string-equal "DICTIONARY" (cdr (assoc 0 data)))
           (loop for rest on data
                 unless (or (lost-p (first rest)) (and (eql 3 (car (first rest))) (lost-p (second rest)))) collect (first rest)))
          (t (let* ((start (position '(102 . "{ACAD_REACTORS") data :test #'equalp))
                    (end (and start (position '(102 . "}") data :test #'equalp :start start)))
                    (reactors (and end (remove-if #'lost-p (subseq data (1+ start) end)))))
               (mapcar (lambda (pair) (if (lost-p pair) (cons (car pair) "0") pair))
                       (cond ((null end) data)
                             (reactors (append (subseq data 0 (1+ start)) reactors (nthcdr end data)))
                             (t (append (subseq data 0 start) (nthcdr (1+ end) data))))))))))

;;; A data table is named otherwise in a file of the format 2000, in its class, its type and its marker. (AutoCAD 2022, 2026-12-26.)

(defun data-table-for-format (data format)
  "The groups DATA of a data table or of its class with the names that a file of FORMAT has."
  (let ((old (string< format "AC1018")))
    (loop for (code . value) in data
          collect (cons code (cond ((and (eql code 0) (member value '("DATATABLE" "ACDBDATATABLE") :test #'equal))
                                    (if old "ACDBDATATABLE" "DATATABLE"))
                                   ((and (eql code 1) (member value '("DATATABLE" "ACDBDATATABLE") :test #'equal))
                                    (if old "ACDBDATATABLE" "DATATABLE"))
                                   ((and (eql code 100) (equalp value "AcDbDataTable"))
                                    (if old "ACDBDATATABLE" "AcDbDataTable"))
                                   (t value))))))

(defun groups-as-now (data)
  "The groups DATA of an object of a file in the form that they have in a file of 2018."
  (let ((type (cdr (assoc 0 data))) (data (%picture-size data 92 160)))
    (cond ((member type '("ACAD_PROXY_OBJECT" "ACAD_PROXY_ENTITY") :test #'equal) (%proxy-as-now data))
          ((equal type "ACDBDATATABLE") (data-table-for-format data "AC1032"))
          ((equal type "VISUALSTYLE") (%visual-style-as-now (%without-version-note data)))
          ((member type '("LIGHT" "SUN" "ACSH_SWEEP_CLASS" "ACSH_EXTRUSION_CLASS" "EXTRUDEDSURFACE" "REVOLVEDSURFACE" "SWEPTSURFACE") :test #'equal) (%without-version-note data))
          ((equal type "HATCH") (%converted-spline-edges data #'%with-fit-points))
          ((and (equal type "ACAD_TABLE") (not (find "CELL_VALUE" data :key #'cdr :test #'equal)))
           (%converted-cells data #'%new-cell))
          ((and (equal type "FIELD") (not (find "ACVALUE_END" data :key #'cdr :test #'equal)))
           (%new-field data))
          (t data))))

;;; Before 2018 a visual style, a light and a sun say in their extended data which version of the object they are, before 2010 a
;;; multileader and its style do, and before 2007 a sweep or an extrusion in the history of a solid, but no other step of one.
;;; Without these notes AutoCAD reads the DWG file of the formats 2000 and 2004 as if the objects were older ones, and refuses it.
;;; (AutoCAD 2022, 2026-12-27.)

(defparameter *version-notes*
  '(("VISUALSTYLE" "AC1032" "ACAD" (1000 . "AcDbSavedByObjectVersion") (1070 . 0))
    ("LIGHT" "AC1032" "ACAD" (1000 . "AcDbSavedByObjectVersion") (1070 . 0))
    ("SUN" "AC1032" "ACAD" (1000 . "AcDbSavedByObjectVersion") (1070 . 0))
    ("EXTRUDEDSURFACE" "AC1021" "ACAD" (1000 . "AcDbSavedByObjectVersion") (1070 . 0))
    ("REVOLVEDSURFACE" "AC1021" "ACAD" (1000 . "AcDbSavedByObjectVersion") (1070 . 0))
    ("SWEPTSURFACE" "AC1021" "ACAD" (1000 . "AcDbSavedByObjectVersion") (1070 . 0))
    ("ACSH_SWEEP_CLASS" "AC1021" "ACAD" (1000 . "AcDbSavedByObjectVersion") (1070 . 0))
    ("ACSH_EXTRUSION_CLASS" "AC1021" "ACAD" (1000 . "AcDbSavedByObjectVersion") (1070 . 0))
    ("MLEADERSTYLE" "AC1024" "ACAD_MLEADERVER" (1070 . 2))
    ("MULTILEADER" "AC1024" "ACAD_MLEADERVER" (1070 . 2)))
  "(TYPE FORMAT APPLICATION . VALUES): the extended data of the objects of TYPE in the files older than FORMAT.")

(defun %with-version-note (data format)
  "The groups DATA of an object as in a file of FORMAT, with the note of its version."
  (destructuring-bind (&optional type newer application &rest values) (assoc (cdr (assoc 0 data)) *version-notes* :test #'equalp)
    (let ((extended (assoc -3 data)))
      (cond ((or (null type) (string<= newer format)
                 (assoc application (rest extended) :test #'equalp)
                 (find-if (lambda (pair) (and (consp pair) (eql 1001 (car pair)) (equalp application (cdr pair)))) data))
             data)
            (extended (substitute (append extended (list (cons application values))) extended data :test #'eq))
            (t (append data (list (cons 1001 application)) values))))))

(defun %without-version-note (data)
  "The groups DATA of an object of a file, without the note that a file of 2018 does not have."
  (let ((note (search '((1001 . "ACAD") (1000 . "AcDbSavedByObjectVersion")) data :test #'equal)) (extended (assoc -3 data)))
    (cond (note (append (subseq data 0 note) (nthcdr (+ 3 note) data)))
          (extended
           (let ((left (remove-if (lambda (entry) (equal '(1000 . "AcDbSavedByObjectVersion") (second entry))) (rest extended))))
             (if left (substitute (cons -3 left) extended data :test #'eq) (remove extended data :test #'eq))))
          (t data))))

(defun version-note-applications (drawing format)
  "The applications of the notes that a file of FORMAT needs and DRAWING has not registered."
  (when (string<= "AC1015" format)
    (loop with needed = '()
          for (type newer application) in *version-notes*
          when (and (string< format newer) (not (member application needed :test #'equal)) (not (find-table-record drawing :appid application))
                    (block found
                      (map-entities (lambda (entity) (when (equalp type (cdr (assoc 0 (entity-handle-data entity)))) (return-from found t))) drawing)
                      nil))
            do (push application needed)
          finally (return (nreverse needed)))))

(defun groups-for-format (data format)
  "The groups DATA of an entity, an object or a record, as in a file of 2018, for a file of FORMAT, \"AC1015\" to \"AC1032\"."
  (let ((type (cdr (assoc 0 data))))
    (when (member type '("DATATABLE" "ACDBDATATABLE") :test #'equal)
      (setf data (data-table-for-format data format)))
    (if (or (not (stringp type)) (string<= "AC1032" format) (string< format "AC1015"))
        (%without-left-out data)
        (flet ((before (version) (string< format version)))
          (let ((data (%without-left-out (%without-newer-groups data type format))))
            (when (before "AC1024") (setf data (%picture-size data 160 92)))
            (cond ((member type '("ACAD_PROXY_OBJECT" "ACAD_PROXY_ENTITY") :test #'string-equal) (setf data (%old-proxy data format)))
                  ((string-equal type "HATCH")
                   (when (before "AC1024") (setf data (%converted-spline-edges data #'%without-fit-points))))
                  ((string-equal type "MULTILEADER") (when (before "AC1027") (setf data (%multileader-without-direction data))))
                  ((string-equal type "MTEXT") (setf data (%mtext-without-columns data)))
                  ((string-equal type "VISUALSTYLE") (when (before "AC1027") (setf data (%old-visual-style data format))))
                  ((string-equal type "TABLESTYLE") (when (before "AC1024") (setf data (%without-version data "AcDbTableStyle"))))
                  ((string-equal type "ACAD_TABLE")
                   (when (before "AC1024") (setf data (%without-version data "AcDbTable")))
                   (when (before "AC1021") (setf data (%converted-cells data #'%old-cell))))
                  ((string-equal type "FIELD") (when (before "AC1021") (setf data (%old-field data)))))
            (%with-version-note data format))))))
