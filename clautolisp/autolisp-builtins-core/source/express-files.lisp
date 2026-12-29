(in-package #:clautolisp.autolisp-builtins-core)

;;;; The functions of the Express Tools on files (ACET-FILE-..., ACET-INI-...) and the DOS_ functions. They do what
;;;; BricsCAD V26 (macOS) does, measured 2026-12-25: probes/sunset/probe-express-files.lsp, -2.lsp and probe-dos-functions.lsp.

(defvar *express-backups* '() "The copies ACET-FILE-BACKUP made.")

(defun %express-path (name operator &optional (leaf :must-exist))
  (resolve-open-pathname (%express-text name operator) operator leaf))

(defun %express-file-p (path) (and (not (wild-pathname-p path)) (present-file path) (not (uiop:directory-exists-p path)) t))

(defun %express-directory-p (name operator)
  (let ((text (%express-text name operator)))
    (and (string/= text "") (uiop:directory-exists-p (resolve-open-pathname (ensure-directory-string text) operator)))))

(defun %express-same-file-p (one other)
  (let ((one (probe-file one)) (other (and (not (wild-pathname-p other)) (probe-file other))))
    (and one other (equal (uiop:native-namestring one) (uiop:native-namestring other)))))

(defun %express-root-p (directory)
  "Whether DIRECTORY, which is there, is the root of a disk, also when it is written with .. or is a link to it."
  (null (rest (pathname-directory (truename directory)))))

(defun %express-copy (from to)
  "Copy the file FROM over TO; whether it could be done. A file is not copied over itself."
  (handler-case
      (unless (%express-same-file-p from to)
        (with-open-file (input from :element-type '(unsigned-byte 8))
          (with-open-file (output to :element-type '(unsigned-byte 8) :direction :output :if-exists :supersede)
            (copy-stream-contents input output)))
        t)
    (error () nil)))

(defun %express-delete (path)
  (and (%express-file-p path) (handler-case (progn (delete-file path) t) (error () nil))))

(defun %express-join (directory name)
  (if (or (string= directory "") (%express-separator-p (char directory (1- (length directory)))))
      (concatenate 'string directory name)
      (concatenate 'string directory "/" name)))

(defun %express-files-in (directory pattern operator)
  "The names of the files in DIRECTORY, a string, that PATTERN takes."
  (sort (mapcar #'autolisp-string-value
                (collect-directory-entries (resolve-directory-pathname directory operator) :files (normalized-directory-pattern pattern)))
        #'string<))

(defun %express-windows-attributes (line)
  "The number of the attributes in LINE, what attrib writes of a file: 1 read only, 2 hidden, 4 system, 32 archive; 128, none."
  (let* ((end (or (search "\\\\" line) (let ((colon (position #\: line))) (and colon (max 0 (1- colon)))) (length line)))
         (marks (subseq line 0 end))
         (number (loop for (mark . bit) in '((#\R . 1) (#\H . 2) (#\S . 4) (#\A . 32)) when (find mark marks) sum bit)))
    (if (zerop number) 128 number)))

(defun %express-file-attributes (path)
  "The attributes of the file or directory PATH: on Windows its own, elsewhere the mode, as on BricsCAD V26 (macOS)."
  (cond ((not (uiop:os-windows-p)) (%express-file-mode path))
        ((uiop:directory-exists-p path) 16)
        (t (%express-windows-attributes
            (or (ignore-errors (uiop:run-program (list "attrib" (uiop:native-namestring path)) :output :string)) "")))))

(defun %express-file-mode (path)
  "The mode of the file or directory PATH, with its kind, as stat(2) gives it."
  (or #+sbcl (ignore-errors (sb-posix:stat-mode (sb-posix:stat (string-right-trim "/" (uiop:native-namestring path)))))
      #+ccl (ignore-errors (nth-value 1 (ccl::%stat (string-right-trim "/" (uiop:native-namestring path)))))
      (if (uiop:directory-exists-p path) #o40755 #o100644)))

(defun %express-set-read-only (path read-only)
  (let ((name (uiop:native-namestring path)))
    (ignore-errors
     (uiop:run-program (if (uiop:os-windows-p)
                           (list "attrib" (if read-only "+R" "-R") name)
                           (list "chmod" (if read-only "a-w" "u+w") name))
                       :ignore-error-status t))))

(defun %express-find (name)
  "NAME where it is, or its last part in the support directories."
  (flet ((find-name (name) (and (string/= name "") (builtin-findfile (make-autolisp-string name)))))
    (or (find-name name) (find-name (subseq name (%express-cut name))))))

(defun %express-find-with-types (name types)
  (if (position #\. name :start (%express-cut name))
      (%express-find name)
      (some (lambda (type) (%express-find (concatenate 'string name type))) types)))

;;; The files of settings: [SECTION], KEY=VALUE

(defun %express-lines (name)
  "The lines of the file NAME."
  (let ((file (builtin-open name (make-autolisp-string "r"))))
    (when file
      (unwind-protect (loop for line = (builtin-read-line file) while line collect (autolisp-string-value line))
        (builtin-close file)))))

(defun %express-write-lines (name lines)
  (let ((file (builtin-open name (make-autolisp-string "w"))))
    (when file
      (unwind-protect (dolist (line lines t) (builtin-write-line (make-autolisp-string line) file))
        (builtin-close file)))))

(defun %express-blank-trim (text) (string-trim '(#\Space #\Tab #\Return) text))

(defun %express-section-name (line)
  (let ((line (%express-blank-trim line)))
    (and (< 1 (length line)) (char= #\[ (char line 0)) (char= #\] (char line (1- (length line))))
         (%express-blank-trim (subseq line 1 (1- (length line)))))))

(defun %express-autocad-does-p (operator given autocad bricscad)
  "Report that the products do OPERATOR, given GIVEN, otherwise; true when it is to be done as on AutoCAD."
  (%divergence "express-function" operator given autocad bricscad)
  (not (%bricscad-product-p)))

(defun %express-setting (line)
  "(values KEY VALUE) of LINE, or nil."
  (let ((at (position #\= line)))
    (and at (plusp (length line)) (not (find (char (%express-blank-trim line) 0) ";#"))
         (values (%express-blank-trim (subseq line 0 at)) (%express-blank-trim (subseq line (1+ at)))))))

(defun %express-section-bounds (lines section)
  "(values HEAD END) of SECTION in LINES."
  (let ((head (position-if (lambda (line) (let ((name (%express-section-name line))) (and name (string-equal name section)))) lines)))
    (and head (values head (or (position-if #'%express-section-name lines :start (1+ head)) (length lines))))))

(defun %express-setting-head (line operator)
  "LINE up to its =: AutoCAD leaves the blanks before it, BricsCAD does not."
  (let* ((raw (subseq line 0 (position #\= line))) (name (%express-blank-trim raw)))
    (if (and (string/= raw name) (%express-autocad-does-p operator "a key with blanks around it" "leaves them" "takes them away"))
        raw
        name)))

(defun %express-change-settings (lines section key value operator)
  "LINES with VALUE for KEY; without KEY when VALUE is nil, and without SECTION when KEY is nil too."
  (multiple-value-bind (head end) (%express-section-bounds lines section)
    (if (null head)
        (if value (append lines (list (format nil "[~A]" section) (format nil "~A=~A" key value))) lines)
        (let ((at (and key (position-if (lambda (line) (let ((name (%express-setting line))) (and name (string-equal name key))))
                                        lines :start head :end end))))
          (flet ((with (from to &rest new) (append (subseq lines 0 from) new (nthcdr to lines))))
            (cond ((null key) (with head end))
                  ((and at value) (with at (1+ at) (format nil "~A=~A" (%express-setting-head (nth at lines) operator) value)))
                  (at (with at (1+ at)))
                  ((null value) lines)
                  ;; after the last line of the section that is not empty
                  (t (let ((last (1+ (position "" lines :end end :from-end t :test-not #'string= :key #'%express-blank-trim))))
                       (with last last (format nil "~A=~A" key value))))))))))

(%define-express-functions
 (("ACET-FILE-COPY") (from to &optional force)
  ;; not over a file, unless FORCE
  (let ((from (%express-path from operator)) (target (%express-path to operator :as-written)))
    (%express-truth (and (%express-file-p from) (not (%express-directory-p to operator))
                         (or force (not (%express-file-p target)))
                         (%express-copy from target)))))
 (("ACET-FILE-MOVE") (from to)
  (let ((from (%express-path from operator)) (target (%express-path to operator :as-written)))
    (%express-truth (and (%express-file-p from) (not (%express-directory-p to operator))
                         ;; over a file that is there: not on V25 and V27, which are of Windows
                         (or (not (%express-file-p target)) (%express-same-file-p from target)
                             (%express-autocad-does-p operator "the name of a file that is there" "takes its place" "leaves both (V25, V27)")
                             (eql 26 (%express-bricscad-version)))
                         (or (%express-same-file-p from target)
                             (progn (%express-delete target)
                                    (handler-case (progn (%rename-file-as from target) t) (error () nil))))))))
 (("ACET-FILE-REMOVE") (name &optional force)
  ;; one file: a pattern names none on BricsCAD V26
  (declare (ignore force))
  (let ((gone (%express-delete (%express-path name operator))))
    (if (%express-autocad-does-p operator "a file" "gives how many files went" "gives T or nil")
        (if gone 1 0)
        (%express-truth gone))))
 (("ACET-FILE-MKDIR") (name)
  ;; in a directory that is there
  (let* ((text (string-right-trim "/\\" (%express-text name operator))) (parent (subseq text 0 (%express-cut text))))
    (and (or (string= parent "") (%express-directory-p (make-autolisp-string parent) operator))
         (%make-folders (make-autolisp-string text) operator))))
 (("ACET-FILE-RMDIR") (name)
  ;; only an empty one
  (let ((directory (%express-directory-p name operator)))
    (%express-truth (and directory (null (uiop:directory-files directory)) (null (uiop:subdirectories directory))
                         (handler-case (progn (uiop:delete-empty-directory directory) t) (error () nil))))))
 (("ACET-FILE-CHDIR") (name)
  (let ((directory (%express-directory-p name operator)))
    (when directory
      (set-autolisp-current-directory (namestring directory))
      (if (%express-autocad-does-p operator "a directory" "gives its name" "gives T")
          (make-autolisp-string (string-right-trim "/\\" (uiop:native-namestring directory)))
          (autolisp-true)))))
 (("ACET-FILE-DIR") (pattern &optional (attributes 0) directory)
  ;; the files alone, with their directory
  (require-int32 attributes operator)
  (let* ((pattern (%express-text pattern operator)) (cut (%express-cut pattern))
         (place (cond (directory (%express-text directory operator)) ((zerop cut) (autolisp-current-directory)) (t ""))))
    ;; a directory in the pattern: nothing on BricsCAD V26
    (unless (and (plusp cut) (not (%express-autocad-does-p operator "a directory in the pattern" "gives the files there" "gives nil")))
      (let ((place (if (zerop cut) place (%express-join place (subseq pattern 0 cut)))))
        (flet ((full (names) (mapcar (lambda (name) (make-autolisp-string (%express-join place name))) names)))
          (cond ((/= 16 attributes) (full (%express-files-in place (subseq pattern cut) operator)))
                ;; 16: the directories
                ((%express-autocad-does-p operator "the attribute 16" "gives the directories" "gives nil (V25, V27)")
                 (full (loop for name in (builtin-vl-directory-files (make-autolisp-string place)
                                                                     (make-autolisp-string (subseq pattern cut)) -1)
                             for text = (autolisp-string-value name)
                             unless (member text '("." "..") :test #'string=) collect text)))
                ((eql 26 (%express-bricscad-version)) (full (%express-files-in place (subseq pattern cut) operator)))))))))
 (("ACET-FILE-ATTR") (name &optional (attributes nil set-p))
  ;; to set: 1, it cannot be written
  (let* ((path (or (%express-directory-p name operator) (%express-path name operator))))
    (cond ((not (or (%express-file-p path) (uiop:directory-exists-p path)))
           (unless (and set-p (%express-autocad-does-p operator "attributes for a file that is not there" "gives nil" "gives -1"))
             -1))
          (set-p (%express-set-read-only path (logtest 1 (require-int32 attributes operator))) attributes)
          (t (%express-file-attributes path)))))
 (("ACET-FILE-BACKUP") (name)
  ;; a.txt: a_bak.txt, a_bak1.txt on AutoCAD
  (let* ((text (%express-text name operator)) (dot (or (position #\. text :from-end t :start (%express-cut text)) (length text)))
         (mark (if (%express-autocad-does-p operator "the file x.txt" "makes x_bak1.txt" "makes x_bak.txt") "_bak1" "_bak"))
         (to (make-autolisp-string (concatenate 'string (subseq text 0 dot) mark (subseq text dot))))
         (from (%express-path name operator)) (target (%express-path to operator :as-written)))
    (when (and (%express-file-p from) (%express-copy from target)) (pushnew target *express-backups* :test #'equal))
    nil))
 (("ACET-FILE-BACKUP-DELETE") ()
  (mapc #'%express-delete *express-backups*)
  (setf *express-backups* '())
  (autolisp-true))
 (("ACET-FILE-FIND") (name) (%express-find (%express-text name operator)))
 (("ACET-FILE-FIND-IMAGE") (name)
  (%express-find-with-types (%express-text name operator) '(".bmp" ".gif" ".jpg" ".png" ".tif")))
 (("ACET-FILE-FIND-FONT") (name)
  (let* ((name (%express-text name operator)) (types '(".shx" ".ttf"))
         (fonts (autolisp-string-value (builtin-acet-get-winfont-path))))
    (or (%express-find-with-types name types)
        (%express-find-with-types (%express-join fonts (subseq name (%express-cut name))) types))))
 (("ACET-FILE-FIND-ON-PATH") (name path)
  (let ((name (%express-text name operator)))
    (loop for directory in (uiop:split-string (%express-text path operator) :separator ";")
          for full = (make-autolisp-string (%express-join directory name))
          when (and (string/= directory "") (string/= name "") (%express-file-p (%express-path full operator))) return full)))
 (("ACET-FILE-OPEN") (name mode)
  (builtin-open name (make-autolisp-string (remove #\b (string-downcase (%express-text mode operator))))))
 (("ACET-INI-GET") (file &optional section key default)
  ;; a value; the keys of a section; the sections; no DEFAULT for a file that is not there
  (let* ((there (%express-file-p (%express-path file operator))) (lines (and there (%express-lines file))))
    (if (null section)
        (loop for line in lines for name = (%express-section-name line) when name collect (make-autolisp-string name))
        (multiple-value-bind (head end) (%express-section-bounds lines (%express-text section operator))
          (let ((settings (and head (loop for line in (subseq lines (1+ head) end)
                                          for (name value) = (multiple-value-list (%express-setting line))
                                          when name collect (cons name value)))))
            (if key
                (let ((value (cdr (assoc (%express-text key operator) settings :test #'string-equal))))
                  (if value
                      (make-autolisp-string
                       (if (and (< 1 (length value)) (char= #\" (char value 0) (char value (1- (length value))))
                                (%express-autocad-does-p operator "a value in quotes" "takes them away" "leaves them"))
                           (string-trim "\"" value)
                           value))
                      (and there default)))
                (mapcar (lambda (setting) (make-autolisp-string (car setting))) settings)))))))
 (("ACET-INI-SET") (file section &optional (key nil key-p) (value nil value-p))
  ;; without VALUE the key goes, without KEY the section; on BricsCAD the file has to be there
  (let ((section (%express-text section operator)) (key (and key-p (%express-text key operator)))
        (value (and value-p (%express-text value operator))))
    (let ((there (%express-file-p (%express-path file operator))))
      (%express-truth (and (or there (%express-autocad-does-p operator "a file that is not there" "makes it" "gives nil"))
                           (%express-write-lines file (%express-change-settings (and there (%express-lines file))
                                                                                section key value operator))))))))

;;; DOS_...

(defun %express-byte (value operator)
  (let ((value (require-int32 value operator)))
    (if (<= 0 value 255) value
        (signal-builtin-argument-error :invalid-number-argument operator "~A expects a number from 0 to 255, got ~S." operator value))))

;; whole numbers all the way: the hue goes round in 240, 40 for a sixth of it

(defun %express-hls (red green blue)
  "Hue, luminance and saturation from 0 to 240."
  (let* ((most (max red green blue)) (least (min red green blue)) (range (- most least)) (sum (+ most least))
         (luminance (floor (+ (* sum 240) 255) 510)))
    (if (zerop range)
        (list 0 luminance 0)
        (flet ((away (part) (floor (+ (* (- most part) 40) (floor range 2)) range)))
          (let ((whole (if (<= luminance 120) sum (- 510 sum))))
            (list (mod (cond ((= red most) (- (away blue) (away green)))
                             ((= green most) (+ 80 (- (away red) (away blue))))
                             (t (+ 160 (- (away green) (away red)))))
                       240)
                  luminance
                  (floor (+ (* range 240) (floor whole 2)) whole)))))))

(defun %express-rgb (hue luminance saturation)
  (let* ((high (if (<= luminance 120)
                   (floor (+ (* luminance (+ 240 saturation)) 120) 240)
                   (- (+ luminance saturation) (floor (+ (* luminance saturation) 120) 240))))
         (low (- (* 2 luminance) high)))
    (flet ((part (hue)
             (let* ((hue (mod hue 240))
                    (value (cond ((< hue 40) (+ low (floor (+ (* (- high low) hue) 20) 40)))
                                 ((< hue 120) high)
                                 ((< hue 160) (+ low (floor (+ (* (- high low) (- 160 hue)) 20) 40)))
                                 (t low))))
               (max 0 (min 255 (floor (+ (* value 255) 120) 240))))))
      (list (part (+ hue 80)) (part hue) (part (- hue 80))))))

(defun %express-trimmer (function string characters operator)
  (make-autolisp-string
   (funcall function (if characters (%express-text characters operator) '(#\Space #\Tab #\Newline #\Return)) (%express-text string operator))))

(defun %express-folder (name operator)
  "NAME with a separator at its end."
  (make-autolisp-string (%express-join (%express-text name operator) "")))

(defun %express-folders (directory name)
  (cons (make-autolisp-string name)
        (loop for sub in (sort (uiop:subdirectories directory) #'string< :key #'namestring)
              append (%express-folders sub (concatenate 'string name (first (last (pathname-directory sub))) "/")))))

(%define-express-functions
 ;; colours
 (("DOS_ACITORGB") (color)
  (let ((color (require-int32 color operator)))
    (cond ((<= 1 color 255) (builtin-vle-aci2rgb color))
          ((= 256 color) (list 0 0 0))
          (t (signal-builtin-argument-error :invalid-number-argument operator "~A expects a colour from 1 to 256, got ~S." operator color)))))
 (("DOS_RGBTOACI") (rgb &rest more) (apply #'builtin-vle-rgb2aci (require-int32 rgb operator) more))
 (("DOS_RGBTOHLS") (red &optional (green nil green-p) blue)
  ;; alone: red in the low byte
  (if green-p
      (%express-hls (%express-byte red operator) (%express-byte green operator) (%express-byte blue operator))
      (let ((rgb (require-int32 red operator))) (%express-hls (ldb (byte 8 0) rgb) (ldb (byte 8 8) rgb) (ldb (byte 8 16) rgb)))))
 (("DOS_HLSTORGB") (hue luminance saturation)
  (%express-rgb (%express-byte hue operator) (%express-byte luminance operator) (%express-byte saturation operator)))
 ;; strings
 (("DOS_STRTOKENS") (string splitters &optional (compact nil compact-p))
  ;; the last one stays even when it is empty
  (declare (ignore compact))
  (let* ((splitters (%express-text splitters operator))
         (tokens (or (uiop:split-string (%express-text string operator) :separator (coerce splitters 'list)) (list ""))))
    (loop for (token . rest) on tokens
          when (or (null rest) (not compact-p) (string/= token "")) collect (make-autolisp-string token))))
 (("DOS_STRTRIM") (string &optional characters) (%express-trimmer #'string-trim string characters operator))
 (("DOS_STRTRIMLEFT") (string &optional characters) (%express-trimmer #'string-left-trim string characters operator))
 (("DOS_STRTRIMRIGHT") (string &optional characters) (%express-trimmer #'string-right-trim string characters operator))
 (("DOS_GUIDGEN") ()
  (let ((n (random (ash 1 128) (make-random-state t))))
    (setf (ldb (byte 4 76) n) 4 (ldb (byte 2 62) n) 2)
    (let ((text (format nil "~:@(~32,'0X~)" n)))
      (make-autolisp-string (format nil "~A-~A-~A-~A-~A" (subseq text 0 8) (subseq text 8 12) (subseq text 12 16) (subseq text 16 20) (subseq text 20))))))
 ;; directories and files
 (("DOS_DIRP") (name) (%express-truth (%express-directory-p name operator)))
 (("DOS_MKDIR") (name)
  ;; with those above it
  (let ((name (%express-folder name operator)))
    (and (or (%express-directory-p name operator) (%make-folders name operator t)) name)))
 (("DOS_DELTREE") (name)
  (let ((name (%express-folder name operator)) (directory (%express-directory-p name operator)))
    (and directory (not (%express-root-p directory))
         (handler-case (progn (uiop:delete-directory-tree directory :validate t) t) (error () nil))
         (not (uiop:directory-exists-p directory))
         name)))
 (("DOS_DIRTREE") (&optional name)
  (let* ((name (%express-folder (or name (make-autolisp-string (autolisp-current-directory))) operator))
         (directory (%express-directory-p name operator)))
    (and directory (%express-folders directory (autolisp-string-value name)))))
 (("DOS_DIR") (&optional pattern (order 0))
  ;; 1, 2: by name; 3, 4: by date; 5, 6: by size; even: the last first
  (let* ((pattern (if pattern (%express-text pattern operator) "")) (cut (%express-cut pattern))
         (place (if (zerop cut) (autolisp-current-directory) (subseq pattern 0 cut)))
         (names (unless (and (plusp cut) (= cut (length pattern)) (not (eql 26 (%express-bricscad-version)))) ; V25, V27: nil
                  (%express-files-in place (if (= cut (length pattern)) "*" (subseq pattern cut)) operator))))
    (flet ((by (function before)
             (setf names (stable-sort names before
                                      :key (lambda (name)
                                             (or (funcall function (%express-path (make-autolisp-string (%express-join place name)) operator)) 0))))))
      (case (require-int32 order operator)
        (2 (setf names (reverse names)))
        (3 (by #'file-write-date #'<))
        (4 (by #'file-write-date #'>))
        (5 (by #'%express-size #'<))
        (6 (by #'%express-size #'>)))
      (mapcar #'make-autolisp-string names))))
 (("DOS_COPY") (from to)
  ;; over what is there; a pattern, or several files, into a directory, which is made
  (let* ((from (%express-text from operator)) (cut (%express-cut from)) (name (subseq from cut)) (target (%express-text to operator))
         (folder-p (or (%express-directory-p to operator) (and (string/= target "") (= (%express-cut target) (length target)))))
         (names (if (find-if (lambda (c) (find c "*?")) name)
                    (%express-files-in (if (zerop cut) (autolisp-current-directory) (subseq from 0 cut)) name operator)
                    (list name))))
    (flet ((copy (name target)
             (let ((source (%express-path (make-autolisp-string (concatenate 'string (subseq from 0 cut) name)) operator)))
               (and (%express-file-p source)
                    (let ((path (%express-path (make-autolisp-string target) operator :as-written)))
                      (ensure-directories-exist path)
                      (%express-copy source path))))))
      (%express-truth (and names
                           (if folder-p
                               (every (lambda (name) (copy name (%express-join target name))) names)
                               (and (null (rest names)) (copy (first names) target))))))))
 (("DOS_FILEEX") (name)
  ;; directory, name, size, the three times in seconds since 1970, and 1 when it cannot be written
  (let* ((text (%express-text name operator)) (path (%express-path name operator)) (cut (%express-cut text)))
    (when (%express-file-p path)
      (let ((date (float (- (or (file-write-date path) 0) 2208988800) 1d0)))
        (list (make-autolisp-string (subseq text 0 cut)) (make-autolisp-string (subseq text cut)) (float (%express-size path) 1d0)
              ;; Common Lisp only knows when it was written
              date date date (if (if (uiop:os-windows-p) (logtest 1 (%express-file-attributes path)) (not (logtest #o200 (%express-file-mode path)))) 1 0)))))))

(defun %express-size (path) (with-open-file (file path :element-type '(unsigned-byte 8)) (file-length file)))
