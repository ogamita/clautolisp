(in-package #:clautolisp.alv)

;; A command's table combines several prompts. The caller must supply
;; the international choices at the current prompt, never the whole table.
(defparameter *option-index*
  (let ((index (make-hash-table :test 'equal))
        (path (asdf:system-relative-pathname "clautolisp" "cador/data/option-keywords.sexp")))
    (with-open-file (in path :external-format :utf-8)
      (with-standard-io-syntax
        (let ((*read-eval* nil))
          (loop for (locale . products) in (read in)
                do (setf (gethash locale index) t)
                   (loop for (product . commands) in products
                         do (loop for (command . versions) in commands
                                  do (setf (gethash (list locale product command) index)
                                           versions)))))))
    index))

(defun option-rows (locale product version command)
  ;; Like Cador's version tables, identical subsequent entries are omitted.
  ;; Do not extrapolate a later measurement backwards.
  (loop with result = nil for (since . rows) in (gethash (list locale product command) *option-index*)
        while (<= since version) do (setf result rows)
        finally (return result)))

(defun option-fold (text)
  (map 'string (lambda (c)
                 (let ((i (position c "ÀÂÄÁÃÇÉÈÊËÎÏÍÔÖÓÕÙÛÜÚÑ")))
                   (if i (char "AAAAACEEEEIIIOOOOUUUUN" i) c)))
       (string-upcase text)))

(defun option-label (text)
  (string-trim " .…" (subseq text 0 (position #\( text))))

(defun option-short-form (text)
  ;; Only measured prompt capitals (or an explicit key in parentheses)
  ;; identify a shortcut. Descriptions such as (nx/nxp) are not keys.
  (let* ((bare (option-label text))
         (caps (remove-if-not (lambda (c) (or (upper-case-p c) (digit-char-p c))) bare))
         (open (position #\( text))
         (key (and open (string-trim "()" (subseq text open)))))
    (cond ((plusp (length caps)) caps)
          ((and key (plusp (length key)) (every #'alphanumericp key)) key))))

(defun option-matches (word local source)
  (or (equal word (option-fold (option-label local)))
      (and (eq source :measured)
           (let ((short (option-short-form local)))
             (and short (equal word (option-fold short)))))))

;; Prompt captions can include explanatory text. Only these known
;; captions have a corresponding input token in the supported grammars.
(defparameter *option-labels*
  '(("SELECT ALL ENTITIES" . "ALL") ("PREVIOUS SELECTION" . "PREVIOUS")
    ("LAST ENTITY IN DRAWING" . "LAST") ("INSIDE WINDOW" . "WINDOW")
    ("CROSSING WINDOW" . "CROSSING") ("WINDOW POLYGON" . "WPOLYGON")
    ("CROSSING POLYGON" . "CPOLYGON") ("DRAW ARCS" . "ARC") ("DRAW LINES" . "LINE")
    ("USE DEFINED STYLE" . "STYLE") ("JUSTIFICATION OPTIONS" . "JUSTIFY")
    ("GRID ON" . "ON") ("GRID OFF" . "OFF") ("SNAP ON" . "ON") ("SNAP OFF" . "OFF")
    ("TURN LIMITS ON" . "ON") ("TURN LIMITS OFF" . "OFF")
    ("TURN LAYER ON" . "ON") ("TURN LAYER OFF" . "OFF")
    ("NEW LAYER" . "NEW") ("MAKE NEW CURRENT LAYER" . "MAKE")
    ("SET LAYER AS CURRENT" . "SET") ("THROUGH POINT" . "THROUGH")
    ("2 POINT" . "2P") ("3 POINT" . "3P") ("TANGENT-TANGENT-RADIUS" . "TTR")
    ("TANGENT-TANGENT-TANGENT" . "TTT") ("BACK TO MARK" . "BACK")
    ("BEGIN SET" . "BEGIN") ("END SET" . "END") ("SNAP STYLE" . "STYLE")))

(defun option-candidates (rows word choices)
  (loop for (english local source) in rows
        for raw = (string-upcase (option-label english))
        for label = (or (cdr (assoc raw *option-labels* :test #'equal)) raw)
        for choice = (member label choices :test #'equal)
        when (and choice (option-matches word local source))
          collect (list label source)))

(defun resolve-option (dialect locale command token choices)
  "Return a unique international label and evidence, or no replacement."
  (when (and (stringp token) (plusp (length token)) (not (find (char token 0) "_\\")))
    (let* ((product (clautolisp.autolisp-reader:autolisp-dialect-product dialect))
           (version (clautolisp.autolisp-reader:autolisp-dialect-version dialect))
           (word (option-fold token))
           (targets (if (member product '(:autocad :bricscad))
                        (list (list product version))
                        '((:autocad 2022) (:bricscad 27))))
           (hits (loop for (vendor release) in targets
                       append (option-candidates (option-rows locale vendor release command)
                                                 word choices)))
           (measured (remove-if-not (lambda (hit) (eq :measured (second hit))) hits))
           (names (remove-duplicates (mapcar #'first hits) :test #'equal)))
      (cond ((rest names) (values nil :ambiguous))
            (names (values (first names) (if measured :measured :documented)))))))

;; Unlike the merged dictionaries, these particular rows describe only
;; the first prompt. Both sides preserve the capitals of the actual UI.
(defparameter *first-prompt-file* "probe-results/optkw/fr_FR/bricscad-v27-windows-paired.sexp")

(defparameter *first-prompts*
  (with-open-file (in (merge-pathnames *first-prompt-file*
                                      (uiop:pathname-parent-directory-pathname
                                       (asdf:system-source-directory "autolisp-validation")))
                      :external-format :utf-8)
    (with-standard-io-syntax
      (let* ((*read-eval* nil) (data (read in)))
        (assert (equal (subseq data 0 3) '(:bricscad 27 "fr_FR")))
        (cdddr data)))))

(defun first-prompt-choice (command text)
  ;; Descriptions of punctuation, numeric choices and help are not
  ;; translatable keywords. For a phrase use only its measured key.
  (let* ((word (option-fold text))
         (matches
           (loop for (english . local) in (cdr (assoc command *first-prompts* :test #'equal))
                 for bare = (option-label english)
                 for answer = (if (every #'alphanumericp bare)
                                  (string-upcase bare) (option-short-form english))
                 when (and answer (some #'alpha-char-p answer)
                           (not (find #\? english))
                           (or (equal word (option-fold local))
                               (option-matches word local :measured)))
                   collect answer))
         (unique (remove-duplicates matches :test #'equal)))
    (if (rest unique) (values nil :ambiguous)
        (when unique (values (first unique) :paired)))))

(defun prompt-choice (dialect locale command dictionary token choices first-p)
  (multiple-value-bind (choice evidence) (resolve-option dialect locale dictionary token choices)
    (if (and first-p (not evidence) (stringp token) (plusp (length token))
             (not (uiop:string-prefix-p "_" token))
             (eq :bricscad-v27 (clautolisp.autolisp-reader:autolisp-dialect-name dialect))
             (equal locale "fr_FR"))
        (first-prompt-choice command token)
        (values choice evidence))))
