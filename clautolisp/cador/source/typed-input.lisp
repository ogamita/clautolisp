;;;; typed-input.lisp -- what GETINT, GETREAL, GETPOINT, GETCORNER, GETDIST, GETANGLE, GETORIENT, GETKWORD
;;;; and ENTSEL take of what is typed, with the bits and keywords of INITGET.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-typed-input.lsp and -2.lsp.
;;;;
;;;; %ASK reads lines until one is good: a value of the type asked for, a keyword, RETURN where it is
;;;; allowed, or anything with the bit 128. The end of the input is NIL.

(in-package #:clautolisp.cador)

(defun %report-typed-input (given autocad bricscad)
  (clautolisp.autolisp-runtime:report-vendor-divergence "typed-input" "INITGET" given autocad bricscad))

;;; --- Numbers -----------------------------------------------------------------------------------------

(defun %split-number (text)
  "(values NUMBER REST): the decimal number at the start of TEXT, NIL when there is none."
  (let ((i 0) (n (length text)) (digits 0))
    (flet ((digits () (loop while (and (< i n) (digit-char-p (char text i))) do (incf i) count t))
           (at-p (characters) (and (< i n) (find (char text i) characters))))
      (when (at-p "+-") (incf i))
      (incf digits (digits))
      (when (at-p ".") (incf i) (incf digits (digits)))
      (when (plusp digits)
        (let ((mantissa i))
          ;; an exponent has digits: 1e2, not the e of a word
          (when (at-p "eE")
            (incf i)
            (when (at-p "+-") (incf i))
            (when (zerop (digits)) (setf i mantissa))))
        (let ((value (ignore-errors
                      (let ((*read-eval* nil) (*read-base* 10) (*read-default-float-format* 'double-float))
                        (read-from-string (string-left-trim "+" (subseq text 0 i)))))))
          (when (realp value) (values (coerce value 'double-float) (subseq text i))))))))

(defun %typed-number (host text &optional (units '(3 4)))
  "The number TEXT: decimal, with a fraction, or in feet and inches; AutoCAD takes these when LUNITS is in UNITS."
  (if (find-if (lambda (c) (find c "'\"/")) text)
      (let ((feet (find-if (lambda (c) (find c "'\"")) text)))
        (when (and feet (not (member (%sysvar-value host "LUNITS" 2) units)))
          (%report-typed-input "feet and inches, for a real or while LUNITS is neither 3 nor 4" "refuses them" "takes them")
          (unless (%bricscad-p) (return-from %typed-number nil)))
        (clautolisp.autolisp-runtime:parse-autolisp-distance text 4 :bricscad (%bricscad-p)))
      (%split-number* text)))

(defun %split-number* (text)
  "The decimal number TEXT, or NIL."
  (multiple-value-bind (number rest) (%split-number text) (and number (string= rest "") number)))

(defun %typed-integer (text)
  "The integer TEXT, of 16 bits."
  (let ((value (ignore-errors (parse-integer text))))
    (and value (<= -32768 value 32767) value)))

;;; --- Angles ------------------------------------------------------------------------------------------

(defun %degrees (number) (* number (/ pi 180)))

(defun %degrees-minutes-seconds (text)
  "1d30'36\", in degrees, or NIL."
  (let* ((negative (and (plusp (length text)) (char= #\- (char text 0)))) (total 0) (rest (if negative (subseq text 1) text)))
    (loop for (mark . size) in '((#\d . 1) (#\' . 60) (#\" . 3600))
          until (string= rest "")
          do (multiple-value-bind (number after) (%split-number rest)
               (unless number (return-from %degrees-minutes-seconds nil))
               (when (and (plusp (length after)) (char-equal mark (char after 0)))
                 (incf total (/ number size))
                 (setf rest (subseq after 1)))))
    (and (string= rest "") (if negative (- total) total))))

(defun %surveyor-angle (host text)
  "N, E, N45E, N45d30'E: the angle from the east, or NIL. AutoCAD has the number in the current units."
  (let ((n (length text)))
    (flet ((side (c) (cdr (assoc c '((#\E . 0) (#\N . 90) (#\W . 180) (#\S . 270)) :test #'char-equal))))
      (cond ((= n 1) (let ((angle (side (char text 0)))) (and angle (%degrees angle))))
            ((and (< 2 n) (find (char text 0) "NnSs") (find (char text (1- n)) "EeWw"))
             (let* ((middle (string-trim " " (subseq text 1 (1- n))))
                    (number (%split-number* middle))
                    (units (%sysvar-value host "AUNITS" 0))
                    (angle (cond ((null number) (%degrees-minutes-seconds middle))
                                 ((not (member units '(2 3))) number)
                                 (t (%report-typed-input "an angle of a surveyor while AUNITS is 2 or 3"
                                                         "reads its number in grads or radians" "in degrees")
                                    (cond ((%bricscad-p) number)
                                          ((eql units 2) (* number 9/10))
                                          (t (/ number (/ pi 180)))))))
                    (from (side (char text 0))))
               (when (and angle (<= 0 angle 90))
                 ;; from the north toward the east is clockwise, from the south counterclockwise
                 (%degrees (if (eq (char-equal #\N (char text 0)) (char-equal #\E (char text (1- n))))
                               (- from angle)
                               (+ from angle))))))))))

(defun %typed-angle (host text)
  "The angle TEXT, in radians, in the current units when it has none. It goes from ANGBASE in the direction
of ANGDIR; those of a surveyor too."
  (let ((text (string-left-trim "<" text)))
    (or (%surveyor-angle host text)
         (multiple-value-bind (number rest) (%split-number text)
           (cond
             ((and number (string= rest ""))
              (case (%sysvar-value host "AUNITS" 0)
                (2 (* number (/ pi 200)))
                (3 number)
                (t (%degrees number))))
             ((and number (string-equal rest "r")) number)
             ((and number (string-equal rest "g")) (* number (/ pi 200)))
             ((let ((degrees (%degrees-minutes-seconds text))) (and degrees (%degrees degrees))))
             ;; 45 deg, 2/3 pi rd: ours
             ((find-if #'alpha-char-p text) (parse-angle text)))))))

(defun %angle-base (host) (%num (%sysvar-value host "ANGBASE" 0)))
(defun %angle-sign (host) (if (eql 1 (%sysvar-value host "ANGDIR" 0)) -1 1))

(defun %whole-turn (angle)
  "ANGLE from 0 to 2 pi."
  (let ((turn (mod angle (* 2 pi)))) (if (or (zerop turn) (< (- (* 2 pi) turn) 1d-12)) 0.0d0 (coerce turn 'double-float))))

;;; --- Points ------------------------------------------------------------------------------------------

(defun %typed-coordinates (host text)
  "(X Y [Z]) of the TEXT x,y[,z] or x y [z], distance<angle[,z] or distance<angle<angle, or NIL."
  (flet ((numbers (text)
           (let ((numbers (mapcar (lambda (text) (%typed-number host text)) (%split-string-on #\, text)))) (and (every #'identity numbers) numbers)))
         (direction (text)
           (let ((angle (%typed-angle host text)))
             (and angle (+ (%angle-base host) (* (%angle-sign host) angle))))))
    (if (find #\< text)
        (destructuring-bind (distance angle &optional up &rest more) (%split-string-on #\< text)
          (let* ((comma (and (not up) (position #\, angle)))
                 (height (and comma (%typed-number host (subseq angle (1+ comma)))))
                 (distance (%typed-number host distance))
                 (angle (direction (subseq angle 0 comma)))
                 (up (and up (or (%typed-number host up) (return-from %typed-coordinates nil)))))
            (when (and distance angle (null more) (or height (not comma)))
              (let ((flat (if up (* distance (cos (%degrees up))) distance)))
                (append (list (* flat (cos angle)) (* flat (sin angle)))
                        (cond (up (list (* distance (sin (%degrees up))))) (height (list height))))))))
        ;; between blanks: as clautolisp has always taken them
        (let ((numbers (numbers (if (find #\, text)
                                    (remove #\Space text)
                                    (format nil "~{~A~^,~}" (remove "" (%split-string-on #\Space (substitute #\Space #\Tab text))
                                                                    :test #'string=))))))
          (and (<= 2 (length numbers) 3) numbers)))))

(defun %typed-elevation (host)
  "The Z of distance<angle and of *x,y without one: BricsCAD takes the current elevation for these too."
  (let ((elevation (%num (%sysvar-value host "ELEVATION" 0))))
    (unless (zerop elevation)
      (%report-typed-input "distance<angle or *x,y while ELEVATION is not 0" "has the Z 0" "has the elevation for its Z"))
    (if (%bricscad-p) elevation 0.0d0)))

(defun %typed-point (host text &optional from)
  "The point TEXT in the current UCS, or NIL; a relative one goes FROM a point, or from LASTPOINT."
  (let* ((mark (and (plusp (length text)) (find (char text 0) "@*")))
         (world (and (< 1 (length text)) (string= "@*" text :end2 2)))
         (given (if (string= text "@") (list 0 0)
                    (%typed-coordinates host (subseq text (cond (world 2) (mark 1) (t 0)))))))
    (when (and given world)
      (%report-typed-input "@*x,y" "goes from the last point along the world" "refuses it"))
    (when (and given (not (and world (%bricscad-p))))
      (destructuring-bind (x y &optional z) given
        (mapcar (lambda (c) (coerce c 'double-float))
                (case mark
                  (#\@ (%v+ (%3d (or from (%last-point host))) (if world
                                       (%move-vector (%frame-inverse (%ucs-frame host)) (list x y (or z 0)))
                                       (list x y (or z 0)))))
                  (#\* (%move-point (%frame-inverse (%ucs-frame host)) (list x y (or z (%typed-elevation host)))))
                  (t (list x y (or z (if (find #\< text) (%typed-elevation host) (%num (%sysvar-value host "ELEVATION" 0))))))))))))

(defun %outside-limits-p (host point)
  (and (eql 1 (%sysvar-value host "LIMCHECK" 0))
       (let ((low (%sysvar-value host "LIMMIN" nil)) (high (%sysvar-value host "LIMMAX" nil))
             (point (%move-point (%frame-motion (%ucs-frame host)) point)))
         (and low high
              (not (and (<= (first low) (first point) (first high)) (<= (second low) (second point) (second high))))))))

;;; --- Keywords ----------------------------------------------------------------------------------------

(defun %keyword-lists (words)
  "(values TYPED GIVEN) of the WORDS of INITGET: \"Rouge Vert _Red Green\" gives Red for Rouge."
  (let ((mark (position-if (lambda (word) (and (< 1 (length word)) (char= #\_ (char word 0)))) words)))
    (if (and mark (plusp mark))
        (values (subseq words 0 mark) (mapcar (lambda (word) (string-left-trim "_" word)) (nthcdr mark words)))
        (let ((words (mapcar (lambda (word) (string-left-trim "_" word)) words))) (values words words)))))

(defun %keyword-parts (keyword)
  "(values WORD SHORT EXACT) of a KEYWORD: how it is written, and what is enough of it: what comes after a comma
(FOOBAR,FO), or all up to the end of its capitals (LT for LType, eX for eXit). EXACT when SHORT goes over a small
letter: between it and WORD nothing is taken, but on AutoCAD."
  (let* ((comma (position #\, keyword)) (word (subseq keyword 0 comma)) (given (and comma (subseq keyword (1+ comma)))))
    (if (and given (or (%bricscad-p) (%abbreviates-p given word)))
        (values word given (and (%abbreviates-p given word)
                                (some #'lower-case-p (subseq word 0 (length given)))))
        (let* ((capital (position-if #'upper-case-p word))
               (start (or capital 0))
               (end (or (and capital (position-if-not #'upper-case-p word :start start)) (if capital (length word) 1))))
          ;; A1 for A100
          (when (and capital (< end (length word)) (digit-char-p (char word end))) (incf end))
          (values word (subseq word 0 end) (some #'lower-case-p (subseq word 0 end)))))))

(defun %abbreviates-p (input word)
  (and (<= 1 (length input) (length word)) (string-equal input word :end2 (length input))))

(defun %capitals-of (word)
  "X of eXit, or NIL when WORD starts with them."
  (let ((start (position-if #'upper-case-p word)))
    (when (and start (some #'alpha-char-p (subseq word 0 start)))
      (subseq word start (position-if-not #'upper-case-p word :start start)))))

(defun %keyword-input-matches-p (input keyword)
  "Whether INPUT is KEYWORD or enough of it."
  (multiple-value-bind (word short exact) (%keyword-parts keyword)
    (or (string-equal input word)
        (string-equal input short)
        (equalp input (%capitals-of word))
        (and (or (not exact) (not (%bricscad-p)))
             (%abbreviates-p short input)
             (%abbreviates-p input word)))))

(defun %keyword-beginning-p (input keyword)
  "Whether INPUT, less than enough, begins KEYWORD: BricsCAD wants a beginning of what is enough."
  (multiple-value-bind (word short) (%keyword-parts keyword)
    (and (not (%capitals-of word))
         (or (%abbreviates-p input short) (and (or (not (%bricscad-p)) (not (find #\, keyword))) (%abbreviates-p input word))))))

(defun %typed-keyword (input words)
  "The keyword of WORDS that INPUT is, as the products give it, or NIL."
  (multiple-value-bind (typed given) (%keyword-lists words)
    (let* ((global (and (plusp (length input)) (char= #\_ (char input 0))))
           (input (if global (subseq input 1) input))
           (among (if global given typed)))
      (flet ((answers (test)
               (loop for word in among
                     for answer in given
                     when (funcall test input word) collect (subseq answer 0 (position #\, answer)))))
        (when (plusp (length input))
          (or (first (answers #'%keyword-input-matches-p))
              ;; less is enough for the only one that begins so, but not in BricsCAD V25
              (let ((others (answers #'%keyword-beginning-p)))
                (and others (null (rest others))
                     (not (and (%bricscad-p) (< (or (%current-dialect-version) 27) 26)))
                     (first others)))))))))

;;; --- Asking ------------------------------------------------------------------------------------------

(defun %refuse-input (host wanted keywords)
  (cador-write-prompt host (format nil "~%Requires ~A~:[~; or an option keyword~].~%" wanted keywords)))

(defun %ask (host prompt wanted reader &key check (bits nil bits-p) keywords (return-errno 0))
  "Ask with PROMPT until the line typed is good. READER gives the value of a line, or NIL; CHECK, of the
value and the bits of INITGET, says whether it is allowed. WANTED names what is asked for."
  (multiple-value-bind (bits keywords) (if bits-p (values bits keywords) (cador-take-initget host))
    (progn
      (flet ((text (string) (clautolisp.autolisp-runtime:make-autolisp-string string)))
        (loop
          (when prompt (host-prompt host prompt))
          (let ((line (read-prompt-line host)))
            (when (eq line :eof) (return nil))
            (let ((input (string-trim '(#\Space #\Tab #\Return) line)))
              (if (string= input "")
                  (cond ((not (logtest 1 bits))
                         (clautolisp.autolisp-runtime:set-autolisp-errno return-errno)
                         (return nil))
                        ((logtest 128 bits) (return (text ""))))
                  (let* ((value (funcall reader input))
                         (keyword (and (null value) (%typed-keyword input keywords))))
                    (cond (keyword (return (text keyword)))
                          ((and value (or (null check) (funcall check value bits))) (return value))
                          ((and (null value) (logtest 128 bits)) (return (text input)))))))
            (%refuse-input host wanted keywords)))))))

(defun %number-allowed-p (value bits)
  "The bits 2, not zero, and 4, not negative."
  (not (or (and (logtest 2 bits) (zerop value)) (and (logtest 4 bits) (minusp value)))))

(defmethod host-getint ((host cador) prompt &key controls)
  (declare (ignore controls))
  (%ask host prompt "an integer between -32768 and 32767" #'%typed-integer :check #'%number-allowed-p))

(defmethod host-getreal ((host cador) prompt &key controls)
  (declare (ignore controls))
  (%ask host prompt "a number" (lambda (text) (%typed-number host text nil)) :check #'%number-allowed-p))

(defmethod host-getpoint ((host cador) prompt &key base controls)
  (declare (ignore controls))
  (%ask host prompt "a point" (lambda (text) (%typed-point host text base))
        :check (lambda (point bits) (or (logtest 8 bits) (not (%outside-limits-p host point))))))

(defmethod host-getcorner ((host cador) prompt &key base controls)
  (host-getpoint host prompt :base base :controls controls))

(defun %ask-way (host prompt base wanted typed way check)
  "A distance or an angle: TYPED gives that of a text; or two points, or one seen from BASE: WAY gives that
from one to the other."
  (multiple-value-bind (bits keywords) (cador-take-initget host)
    (flet ((ask (prompt from)
             (%ask host prompt wanted
                   (lambda (text)
                     (or (funcall typed text)
                         (let ((point (%typed-point host text from)))
                           (cond ((null point) nil)
                                 ;; with the bit 64 AutoCAD wants points without Z
                                 ((and (logtest 64 bits) (< 1 (count #\, text)) (%no-z-p)) nil)
                                 (from (funcall way (%3d from) point bits))
                                 (t (cons :point point))))))
                   :check (lambda (value bits) (or (consp value) (funcall check value bits)))
                   :bits bits :keywords keywords)))
      (let ((answer (ask prompt base)))
        (if (and (consp answer) (eq :point (car answer)))
            (ask "Specify second point: " (rest answer))
            answer)))))

(defun %no-z-p ()
  (%report-typed-input "a point with a Z for GETDIST, with the bit 64" "refuses it" "leaves the Z out")
  (not (%bricscad-p)))

(defmethod host-getdist ((host cador) prompt &key base controls)
  (declare (ignore controls))
  (%ask-way host prompt base "a distance or two points" (lambda (text) (%typed-number host text))
            (lambda (from to bits) (let ((way (%v- to from))) (%vlen (if (logtest 64 bits) (%flat way) way))))
            #'%number-allowed-p))

(defun %ask-angle (host prompt base orient)
  "GETANGLE, whose 0 is at ANGBASE, or with ORIENT GETORIENT, whose 0 is at the east. Both answer
counterclockwise."
  (let ((zero (%angle-base host)) (sign (%angle-sign host)))
    (%ask-way host prompt base "an angle or two points"
              (lambda (text)
                (let ((typed (%typed-angle host text)))
                  (cond ((null typed) nil)
                        (orient (%whole-turn (+ zero (* sign typed))))
                        ;; BricsCAD turns by a whole one for 0 when ANGDIR is 1
                        ((and (minusp sign) (zerop typed) (%bricscad-p)) (* 2 pi))
                        (t (%whole-turn (* sign typed))))))
              (lambda (from to bits)
                (declare (ignore bits))
                (%whole-turn (- (%point-angle from to) (if orient 0 zero))))
              (lambda (value bits) (not (and (logtest 2 bits) (zerop value)))))))

(defmethod host-getangle ((host cador) prompt &key base controls)
  (declare (ignore controls))
  (%ask-angle host prompt base nil))

(defmethod host-getorient ((host cador) prompt &key base controls)
  (declare (ignore controls))
  (%ask-angle host prompt base t))

(defmethod host-getkword ((host cador) prompt &key controls)
  (declare (ignore controls))
  (%ask host prompt "a keyword" (constantly nil)))

;;; --- ENTSEL, NENTSEL, NENTSELP ------------------------------------------------------------------------

(defun %world-point (host point)
  (%move-point (%frame-motion (%ucs-frame host)) (%3d point)))

(defun %nothing-there ()
  (clautolisp.autolisp-runtime:set-autolisp-errno 7)
  nil)

(defun %ask-pick (host prompt answer)
  "What ANSWER gives for an entity and the point where it was picked: from the input a LISP command was given by
COMMAND (an (ename point) pick, an ename, or a point on an object), else from a typed point. NIL with ERRNO 7 when
there is nothing at the point, and 52 for RETURN; or a keyword."
  (let ((token (first (cador-pending-input host))))
    (if (and token (not (stringp token)))
        (multiple-value-bind (entity point rest) (%take-pick host (cador-pending-input host))
          (cador-take-initget host)
          (when prompt (host-prompt host prompt))
          (cond (entity (setf (cador-pending-input host) rest)
                        (funcall answer entity (if point (%3d point) (list 0.0d0 0.0d0 0.0d0))))
                (t (pop (cador-pending-input host)) (%nothing-there))))
        (let ((point (%ask host prompt "one object" (lambda (text) (%typed-point host text)) :return-errno 52)))
          (if (consp point)
              (let ((entity (%pick-entity host (%world-point host point))))
                (cond (entity (when (%bricscad-p) (host-set-derived-sysvar host "LASTPOINT" (copy-list point)))
                              (funcall answer entity point))
                      (t (%nothing-there))))
              point)))))

;;; SSGET without a mode, or with the options S, E and L alone: the objects are asked for. Picks, windows and RETURN with the
;;; mouse give the same on AutoCAD 2022 and BricsCAD V25 (probe-mouse.lsp, 2027-01-01).

(defun %by-hand-options (mode)
  "The options of MODE, such as (S) for _:S, when it has no method and no others than S, E and L; NIL for others."
  (let ((text (and mode (string-left-trim "_.+" mode))))
    (when (and text (< 1 (length text)) (char= #\: (char text 0)))
      (let ((options (mapcar #'string-upcase (remove "" (uiop:split-string (string-right-trim "." text) :separator ":") :test #'string=))))
        (and options (every (lambda (option) (member option '("S" "E" "L") :test #'string=)) options) options)))))

(defun %ssget-by-hand (host filter options)
  "The set of what the answers select: points, two corners for a window when nothing is at the first one, the options of a
selection, until RETURN. With the option S the first step ends it."
  (let ((single (member "S" options :test #'string=)) (tokens '()) (points 0)
        (*command-points* (make-hash-table :test #'equal)))
    (flet ((found ()
             (remove-if-not (lambda (entity)
                              (and (or (null filter) (entity-matches-filter-p entity filter))
                                   (not (and (member "L" options :test #'string=) (funcall '%on-locked-layer-p host entity)))))
                            (%command-selection host (append tokens (list "")) :by-hand t :single (and single t)))))
      (loop
        (cador-write-prompt host (format nil "~%Select objects: "))
        (let* ((line (read-prompt-line host)) (text (if (stringp line) (string-trim '(#\Space #\Tab #\Return) line) line)))
          (cond ((not (stringp text))
                 ;; no input at all
                 (when (null tokens) (signal-unavailable-in-headless host 'ssget))
                 (return))
                ((string= text "") (return)))
          (let ((point (%typed-point host text)))
            ;; a point goes by a name, as in COMMAND
            (when point
              (setf text (format nil "the point ~D" (incf points))
                    (gethash text *command-points*) (%world-point host point)))
            (setf tokens (append tokens (list text))))
          (when (and single (or (found) (< 1 points))) (return))))
      (let ((members (and tokens (found))))
        (when members
          (cador-write-prompt host (format nil "~D found~%" (length members)))
          (let ((set (make-pickset :members members)))
            (cador-register-pickset host set)
            (pickset->ap set)))))))

(defmethod host-entsel ((host cador) prompt)
  "Pick one object: (ENAME POINT)."
  (%ask-pick host prompt (lambda (entity point) (list (handle->ename host (entity-handle-id entity)) point))))

(defun %nested-answer (host entity point rows)
  "(ENAME POINT) of what NENTSEL finds of ENTITY at POINT, and for a part of a block the matrix from the block
to the world and the inserts that hold it, the innermost first. ROWS: as four rows of four."
  (multiple-value-bind (distance part containers affine) (%nested-part host entity (%world-point host point))
    (declare (ignore distance))
    (flet ((name (entity) (handle->ename host (entity-handle-id entity))))
      (list* (name (or part entity)) point
             (when containers
               (destructuring-bind (linear . shift) affine
                 (list (if rows
                           (append (mapcar (lambda (row x) (append (copy-list row) (list x))) linear shift)
                                   (list (list 0.0d0 0.0d0 0.0d0 1.0d0)))
                           (append (apply #'mapcar #'list linear) (list (copy-list shift))))
                       (mapcar #'name containers))))))))

(defmethod host-nentsel ((host cador) prompt)
  (%ask-pick host prompt (lambda (entity point) (%nested-answer host entity point nil))))

(defmethod host-nentselp ((host cador) prompt point)
  (if (null point)
      (%ask-pick host prompt (lambda (entity point) (%nested-answer host entity point t)))
      (let* ((point (%3d point)) (entity (%pick-entity host (%world-point host point))))
        (cond (entity (%nested-answer host entity point t))
              ;; BricsCAD leaves ERRNO
              ((not (%bricscad-p)) (%nothing-there))))))
