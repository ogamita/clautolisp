;;;; command-mleader.lisp -- MLEADER with its options, and the commands that add leaders to multileaders, remove them,
;;;; align multileaders and collect them.
;;;; Measured on AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-multileader-7.lsp, -8.lsp and -9.lsp. BricsCAD
;;;; stops at Content first, and when a leader is added to a multileader with a block; its MLEADERALIGN moves nothing when a
;;;; program runs it. Here these do what they do on AutoCAD.

(in-package #:clautolisp.cador)

;;; --- MLEADER --------------------------------------------------------------------------------------------------------

(defstruct (mleader-options (:conc-name mlo-))
  "What the options of MLEADER chose: the type of the line (170), the landing (T, NIL or a length), the content (:TEXT,
:BLOCK or NIL) and its block, the number of points and the steps of the angles of the first two segments."
  type (landing t) (content :text) block (points 2) first-angle second-angle)

(defun %current-leader-style (host)
  "The groups of the style of new multileaders."
  (let ((object (cador-find-entity-by-handle host (%leader-style-handle host (or (%sysvar-value host "CMLEADERSTYLE" nil) "Standard")))))
    (and object (entity-handle-data object))))

(defun %options-of-style (host)
  (let* ((style (%current-leader-style host)) (points (%group style 90 2)))
    (make-mleader-options
     :content (case (%group style 170 2) (0 nil) (1 :block) (t :text))
     :block (%record-name-of-handle host :block-record (%group style 343))
     :points (if (and (integerp points) (< points 2)) most-positive-fixnum points))))

(defun %positive-answer (token) (let ((number (%command-token-number token))) (and number (plusp number) number)))

(defun %take-mleader-options (host tokens options)
  "The rest of TOKENS after the options of MLEADER up to eXit options, which change OPTIONS."
  (with-answers (tokens)
    (loop
      (let ((token (first tokens)))
        (cond ((or (null tokens) (%note-input-end token)) (return))
              ((or (equal token "") (%command-option-p token "x" "exit")) (pop tokens) (return))
              ((%command-option-p token "l" "leader" "type")
               (pop tokens)
               (let ((type (answer (lambda (token)
                                     (cond ((%command-option-p token "s" "straight") 1)
                                           ((%command-option-p token "p" "spline") 2)
                                           ((%command-option-p token "n" "none") 0))))))
                 (when type (setf (mlo-type options) type))))
              ((%command-option-p token "a" "landing")
               (pop tokens)
               (case (answer (lambda (token)
                               (cond ((%command-option-p token "y" "yes") :yes) ((%command-option-p token "n" "no") :no))))
                 (:no (setf (mlo-landing options) nil))
                 (:yes (setf (mlo-landing options) (or (answer #'%positive-answer) t)))))
              ((%command-option-p token "c" "content")
               (pop tokens)
               (case (answer (lambda (token)
                               (cond ((%command-option-p token "b" "block") :block) ((%command-option-p token "m" "mtext") :text)
                                     ((%command-option-p token "n" "none") :none))))
                 (:none (setf (mlo-content options) nil))
                 (:text (setf (mlo-content options) :text))
                 (:block (let ((name (answer (lambda (token)
                                               (let ((name (%plain-string-token token)))
                                                 (and name (cador-find-table-record host :block-record name) name))))))
                           (when name (setf (mlo-content options) :block (mlo-block options) name))))))
              ((%command-option-p token "m" "maxpoints")
               (pop tokens)
               (let ((count (answer (lambda (token)
                                      (let ((number (%command-token-number token))) (and number (>= number 2) (round number)))))))
                 (when count (setf (mlo-points options) count))))
              ((or (%command-option-p token "f" "first") (%command-option-p token "s" "second"))
               (let* ((firstp (%command-option-p (pop tokens) "f" "first"))
                      ;; AutoCAD asks again after 0, which takes the constraint away on BricsCAD
                      (angle (answer (if (%command-bricscad-p) #'%command-token-number #'%positive-answer)))
                      (step (and angle (plusp angle) (* angle (/ pi 180)))))
                 (if firstp (setf (mlo-first-angle options) step) (setf (mlo-second-angle options) step))))
              (t (%note-refused-input "~A, an option of MLEADER that is not there" token) (pop tokens))))))
  tokens)

(defun %at-angle-steps (from to step)
  "The point TO seen from FROM along the nearest multiple of the angle STEP, or TO without one."
  (if (null step)
      to
      (let* ((way (%v- to from)) (angle (* step (floor (+ 1/2 1d-9 (/ (atan (second way) (first way)) step)))))
             (along (list (cos angle) (sin angle) 0.0d0)))
        (%v+ from (%v* (%dot-product way along) along)))))

(defun %own-leader-style (options)
  "The groups that OPTIONS put before those of the style."
  (append (and (mlo-type options) (list (cons 173 (mlo-type options))))
          (and (null (mlo-landing options)) (not (%bricscad-p)) (list (cons 291 0)))
          (and (realp (mlo-landing options)) (list (cons 43 (%num (mlo-landing options)))))))

(defun %own-leader-bits (data options)
  "DATA with the bits, and the group 291, of what OPTIONS chose."
  (when (mlo-type options) (setf data (%own-value data #x1)))
  (when (and (eql 0 (mlo-type options)) (not (%bricscad-p)))
    (setf data (%put-leader-part data :entity 90 (logandc2 (%part-group data :entity 90 0) #x4000))))
  (cond ((null (mlo-landing options)) (setf data (%own-value (%put-leader-part data :entity 291 0) #x40)))
        ((realp (mlo-landing options)) (setf data (%own-value data #xC0))))
  data)

(defun %attribute-answers (host name tokens)
  "(values TEXTS TOKENS): the values of the attributes of the block NAME that MLEADER asks for, or NIL for the default."
  (let ((ask (not (eql 0 (%sysvar-value host "ATTREQ" 1)))))
    (values (loop for attdef in (%block-attdefs host name)
                  for flags = (or (%entity-group-value attdef 70) 0)
                  collect (and ask (not (logtest 10 flags)) (%line-token (first tokens))
                               (let ((answer (pop tokens))) (and (string/= answer "") answer))))
            tokens)))

(defun %with-attribute-texts (data texts)
  (let ((places (mapcar #'cdr (%leader-attributes data))))
    (mapcar (lambda (pair)
              (let ((index (position pair places :test #'eq)))
                (if (and index (nth index texts)) (cons 302 (nth index texts)) pair)))
            data)))

(defun %with-content-at (host data point)
  "The MULTILEADER DATA with its block at POINT, and the landing at its side."
  (let ((data (%with-landing-at-block host (%put-leader-part data :context 15 (%3d point)))))
    (if (%bricscad-p) data (%with-base-at-block host data))))

(defun %with-base-at-block (host data)
  "DATA with the base point of its context in the middle of the left side of its block."
  (%put-leader-part data :context 10
                    (%v- (%3d (%part-group data :context 15 '(0 0 0)))
                         (let ((data (%put-leader-part data :leader 11 '(1.0d0 0.0d0 0.0d0)))) (%block-offset host data)))))

(defun %without-content (data)
  (%put-leader-part (%put-leader-content data (list (cons 290 0) (cons 296 0))) :entity 172 0))

(defun %cmd-mleader (host tokens)
  "MLEADER: the arrowhead, the landing, and the text, in one answer; the landing or the content first; and Options. Which
one comes first is kept for the next time."
  (let ((options (%options-of-style host)) (order (cador-leader-order host)) (points '()) (corners '()) (text nil) (texts '()))
    (labels ((want (&optional count)
               "Take points until there are COUNT, or as many as the options say, or an empty answer after two; NIL when the
input ends."
               (loop
                 (when (>= (length points) (or count (mlo-points options))) (return t))
                 (let ((token (first tokens)))
                   (cond ((or (null tokens) (%note-input-end token)) (return nil))
                         ((%command-token-point token)
                          (let ((point (mapcar #'%num (%3d (%command-token-point (pop tokens))))))
                            (setf points
                                  (append points
                                          (list (case (length points)
                                                  (1 (%at-angle-steps (first points) point (mlo-first-angle options)))
                                                  (2 (%at-angle-steps (second points) point (mlo-second-angle options)))
                                                  (t point)))))))
                         ((and (equal token "") (rest points)) (pop tokens) (return t))
                         ((equal token "") (return nil))
                         (points (%note-refused-input "~A, a point of MLEADER" token) (pop tokens))
                         ((%command-option-p token "o" "options")
                          (pop tokens)
                          (setf tokens (%take-mleader-options host tokens options))
                          (when (corners-first-p) (return :corners)))
                         ((%command-option-p token "l" "landing") (pop tokens) (setf order :landing))
                         ((%command-option-p token "h" "arrowhead") (pop tokens) (setf order :arrowhead))
                         ((%command-option-p token "c" "content")
                          (pop tokens)
                          (setf order :content)
                          (when (corners-first-p) (return :corners)))
                         (t (%note-refused-input "~A, an option of MLEADER that is not there" token) (pop tokens))))))
             (corners-first-p ()
               ;; AutoCAD asks for the place of the text of a multileader without lines too
               (and (eq :text (mlo-content options))
                    (or (eq order :content) (and (eql 0 (mlo-type options)) (not (%command-bricscad-p))))))
             (take-text ()
               (let ((token (first tokens)))
                 (when (and tokens (or (%line-token token) (not (%note-input-end token))))
                   (pop tokens)
                   (setf text (or (%text-token token) "")))))
             (made (points &optional (given (first points)))
               (%own-leader-bits (%multileader-groups host points (if (eq :text (mlo-content options)) (or text "") "")
                                                      :command t :own (%own-leader-style options) :first-point given)
                                 options))
             (add (data)
               (unless (%input-ended-early-p) (setf (cador-leader-order host) order))
               (%command-entity host data)
               tokens))
      (when (eq :corners (or (and (corners-first-p) (null (%option-first-p tokens)) :corners) (want)))
        ;; the two corners of the text, the text, and the arrowhead
        (when (eq order :content)
          (%report-edit-option "MLEADER with Content first" "takes the corners of the text, the text and the arrowhead" "stops the program"))
        (setf points '())
        (unless (and (want 1) (let ((first (first points))) (setf points '()) (push first corners))
                     (want 1) (push (first points) corners))
          (return-from %cmd-mleader tokens))
        (take-text)
        (unless text (return-from %cmd-mleader tokens))
        (setf points '())
        (let ((tip (and (not (eql 0 (mlo-type options))) (want 1) (first points))))
          (unless (or tip (eql 0 (mlo-type options))) (return-from %cmd-mleader tokens))
          (return-from %cmd-mleader (add (%text-between-corners (made (list (or tip (first corners)) (second corners)) (second corners))
                                                                corners tip)))))
      (unless (rest points) (return-from %cmd-mleader tokens))
      (let ((given (first points)) (points (if (eq order :arrowhead) points (reverse points))))
        (case (mlo-content options)
          (:text (take-text) (add (made points given)))
          (:block
           (multiple-value-setq (texts tokens) (%attribute-answers host (mlo-block options) tokens))
           (let* ((bricscad (%bricscad-p))
                  (data (made points given))
                  ;; BricsCAD puts it at the right in every case
                  (data (if bricscad (%put-leader-parts data '(:leader 11 (1.0d0 0.0d0 0.0d0)) '(:context 176 0)) data))
                  (data (%put-leader-parts data '(:entity 175 0) '(:entity 179 1)
                                           (list :context 176 0)))
                  (data (or (%with-leader-block host data (mlo-block options)) (return-from %cmd-mleader tokens)))
                  (data (cond ((not (eq order :arrowhead)) (%with-content-at host data (car (last points))))
                              (bricscad data)
                              (t (%with-base-at-block host data))))
                  (data (%put-block-matrix host data)))
             (when bricscad (setf data (%put-leader-part data :context 10 (%v- (car (last points)) (first points)))))
             (add (%own-leader-bits (%put-leader-part (%with-attribute-texts data texts) :entity 90 (if bricscad #x684400 #x680400))
                                    options))))
          (t
           (let ((data (made points given)))
             (add (%own-leader-bits
                   (if (%bricscad-p)
                       ;; it has an empty text, at the right
                       (let ((data (%put-leader-parts data '(:leader 11 (1.0d0 0.0d0 0.0d0)) '(:context 176 0) '(:context 171 1)
                                                      '(:entity 175 0))))
                         (let ((end (%leader-landing-end data)))
                           (%put-leader-parts data (list :entity 90 #x4400) (list :context 10 end)
                                              (list :context 12
                                                    (%v+ end (list (%num (%part-group data :context 145 0.0d0))
                                                                   (/ (%num (%part-group data :context 41 1.0d0)) 2) 0.0d0))))))
                       (%put-leader-parts (%without-content data) (list :entity 90 #x400) (list :entity 175 0) (list :entity 179 1)
                                          (list :context 10 (copy-list given)) (list :context 176 0)))
                   options)))))))))

(defun %option-first-p (tokens)
  "Whether MLEADER is given an option before any point."
  (and (stringp (first tokens)) (not (%command-token-point (first tokens)))))

(defun %text-between-corners (data corners tip)
  "The MULTILEADER DATA with its text between two CORNERS and its line from TIP, or none."
  (let* ((left (min (first (first corners)) (first (second corners)))) (right (max (first (first corners)) (first (second corners))))
         (low (min (second (first corners)) (second (second corners)))) (high (max (second (first corners)) (second (second corners))))
         (data (%put-leader-parts data (list :context 43 (- right left)) (list :context 44 (- high low))))
         (width (%text-measures data))
         (from-right (and tip (> (first tip) (+ left (/ width 2))))) (direction (list (if from-right -1.0d0 1.0d0) 0.0d0 0.0d0))
         (column (if from-right 2 0))
         (data (%put-leader-parts data (list :context 12 (list (+ left (if from-right width 0.0d0)) high 0.0d0))
                                  (list :context 171 (1+ column)) (list :context 176 column) (list :entity 175 column)
                                  '(:entity 179 1) (list :leader 11 direction))))
    (multiple-value-bind (corner near) (%leader-text-near data direction)
      (declare (ignore corner))
      (let ((data (%put-leader-parts data (list :leader 10 (%v- near (%v* (%landing-length data) direction)))
                                     (list :context 10 (nth-value 1 (%leader-text-near data '(1.0d0 0.0d0 0.0d0)))))))
        (if tip data (%without-piece data (rest (first (%leaders-of data)))))))))

(define-cador-command "MLEADER" '%cmd-mleader)

;;; --- Leaders added and removed --------------------------------------------------------------------------------------

(defun %multileader-entity-p (entity)
  (and entity (equalp "MULTILEADER" (%entity-group-value entity 0))))

(defun %take-multileader (host tokens)
  "(values ENTITY PICK TOKENS) of the first multileader that TOKENS pick, or NIL."
  (loop
    (when (or (null tokens) (%note-input-end (first tokens)) (equal (first tokens) "")) (return (values nil nil tokens)))
    (multiple-value-bind (entity pick rest) (%take-pick host tokens)
      (when (%multileader-entity-p entity) (return (values entity pick rest)))
      (%note-refused-input "~A, not a multileader" (first tokens))
      (pop tokens))))

(defun %leader-content-middle (host data)
  "The first coordinate of the middle of what DATA shows."
  (let ((box (%leader-content-box host data)))
    (if box
        (/ (+ (reduce #'min box :key #'first) (reduce #'max box :key #'first)) 2)
        (first (%leader-landing-end data)))))

(defun %landing-for (host data direction)
  "Where a leader in DIRECTION has its landing at the text or the block of DATA."
  (case (%leader-content data)
    (:block (%part-group (%with-landing-at-block host (%put-leader-part data :leader 11 direction)) :leader 10))
    (:text (%v- (nth-value 1 (%leader-text-near data direction)) (%v* (%landing-length data) direction)))
    (t (%3d (%part-group data :leader 10 '(0 0 0))))))

(defun %with-line-from (host data tip)
  "The MULTILEADER DATA with a line more, from TIP to the leader at that side, which is made when there is none."
  (let* ((direction (list (if (> (first tip) (%leader-content-middle host data)) -1.0d0 1.0d0) 0.0d0 0.0d0))
         (side (lambda (leader)
                 (and (%lines-of (rest leader))
                      (plusp (%dot-product (%3d (cdr (assoc 11 (rest leader)))) direction)))))
         (leader (find-if side (%leaders-of data))))
    (unless leader
      (setf data (%with-new-leader data 1 (%landing-for host data direction) direction)
            leader (car (last (%leaders-of data)))))
    (values (%with-new-line data (rest leader) (list tip)))))

(defun %without-line-near (data point)
  "The MULTILEADER DATA without the line that passes nearest to POINT; a leader goes with its last line."
  (let ((best nil) (least nil))
    (dolist (leader (%leaders-of data))
      (dolist (line (%lines-of (rest leader)))
        (let* ((landing (%3d (cdr (assoc 10 (rest leader)))))
               (points (append (loop for (code . value) in (rest line) when (eql code 10) collect (%3d value)) (list landing)))
               (distance (loop for (a b) on points while b minimize (%point-segment-distance (%xy point) (%xy a) (%xy b)))))
          (when (or (null least) (< distance least)) (setf least distance best (cons leader line))))))
    (cond ((null best) data)
          ((rest (%lines-of (rest (car best)))) (%without-piece data (rest (cdr best))))
          (t (%without-leader data (rest (car best)))))))

(defun %edit-leaders (host tokens removing)
  "Points until RETURN, each the arrowhead of a new line of a multileader, or REMOVING, on a line that goes away. The options
Add and Remove change from one to the other."
  (multiple-value-bind (entity pick tokens) (%take-multileader host tokens)
    (declare (ignore pick))
    (when entity
      (loop
        (let* ((token (first tokens)) (point (and tokens (%command-token-point token))))
          (cond ((or (null tokens) (%note-input-end token)) (return))
                ((equal token "") (pop tokens) (return))
                (point (pop tokens)
                       (when (and (not removing) (eq :block (%leader-content (entity-handle-data entity))))
                         (%report-edit-option "a leader added to a multileader with a block" "adds it" "stops the program"))
                       (let ((data (entity-handle-data entity)) (point (mapcar #'%num (%3d point))))
                         (%change-entity entity (if removing (%without-line-near data point) (%with-line-from host data point)))))
                ((%command-option-p token "r" "remove") (pop tokens) (setf removing t))
                ((%command-option-p token "a" "add") (pop tokens) (setf removing nil))
                (t (%note-refused-input "~A, a point of a leader" token) (pop tokens))))))
    tokens))

(define-cador-command "AIMLEADEREDITADD" (lambda (host tokens) (%edit-leaders host tokens nil)))
(define-cador-command "AIMLEADEREDITREMOVE" (lambda (host tokens) (%edit-leaders host tokens t)))
(define-cador-command "MLEADEREDIT" (lambda (host tokens) (%edit-leaders host tokens nil)))

;;; --- MLEADERALIGN ---------------------------------------------------------------------------------------------------

(defun %with-content-moved (data by)
  "The MULTILEADER DATA with its content and its landings BY away; the arrowheads stay."
  (%map-parts (lambda (section code value)
                (case section
                  (:context (and (member code '(10 12 15)) (%v+ (%3d value) by)))
                  (:leader (and (eql code 10) (%v+ (%3d value) by)))))
              data))

(defun %cmd-mleaderalign (host tokens)
  "MLEADERALIGN: the multileaders, the one that stays, and a direction from the end of its landing: the ends of the
others go straight to that line, with the spacing they have."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((entities (remove-if-not #'%multileader-entity-p entities)))
      (when entities
        (multiple-value-bind (base pick rest) (%take-multileader host tokens)
          (declare (ignore pick))
          (setf tokens rest)
          (when base
            (let* ((from (%leader-landing-end (entity-handle-data base)))
                   (to (with-answers (tokens) (answer #'%command-token-point))))
              (when (and to (plusp (%vlen (%v- (%3d to) from))))
                (%report-edit-option "MLEADERALIGN in a program" "aligns the multileaders" "moves nothing")
                (let ((along (%vunit (%v- (%3d to) from))))
                  (dolist (entity entities)
                    (unless (eq entity base)
                      (let* ((data (entity-handle-data entity)) (end (%leader-landing-end data))
                             (by (%v- (%v+ from (%v* (%dot-product (%v- end from) along) along)) end))
                             (data (%with-content-moved data by)))
                        (%change-entity entity (if (eq :block (%leader-content data)) (%put-block-matrix host data) data)))))))))))
      tokens)))

(define-cador-command "MLEADERALIGN" '%cmd-mleaderalign)

;;; --- MLEADERCOLLECT -------------------------------------------------------------------------------------------------

(defun %block-box-of-leader (host data)
  "(LEFT RIGHT LOW HIGH) of the block of the MULTILEADER DATA, from its place."
  (let ((corners (%leader-block-corners host data)) (at (%3d (%part-group data :context 15 '(0 0 0)))))
    (flet ((side (choice key) (- (reduce choice (or corners (list at)) :key key) (funcall key at))))
      (list (side #'min #'first) (side #'max #'first) (side #'min #'second) (side #'max #'second)))))

(defun %cmd-mleadercollect (host tokens)
  "MLEADERCOLLECT: multileaders with blocks, whose blocks go in a row or a column from the upper left corner that is
given. The one selected last keeps its line: that of a row is at its end nearest to the arrowhead, that of a column at the
last one. The arrangement is kept for the next time."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (let ((entities (remove-if-not (lambda (entity)
                                     (and (%multileader-entity-p entity) (eq :block (%leader-content (entity-handle-data entity)))))
                                   entities))
          (order (cador-leader-arrangement host)) (corner nil))
      (when entities
        (with-answers (tokens)
          (setf corner (loop for token = (answer (lambda (token)
                                                   (cond ((%command-token-point token))
                                                         ((%command-option-p token "v" "vertical") :vertical)
                                                         ((%command-option-p token "h" "horizontal") :horizontal)
                                                         ((%command-option-p token "w" "wrap") :wrap))))
                             while (keywordp token)
                             do (setf order token)
                                (when (eq token :wrap)
                                  ;; the width, or the number of blocks of a row
                                  (setf order (if (%command-option-p (first tokens) "n" "number")
                                                  (progn (pop tokens) (list :number (or (answer #'%positive-answer) 1)))
                                                  (list :width (or (answer #'%positive-answer) 0)))))
                             finally (return token))))
        (when corner (%collect-leaders host entities (%3d corner) order))
        (when (and corner (not (%input-ended-early-p))) (setf (cador-leader-arrangement host) order)))
      tokens)))

(defun %collect-leaders (host entities corner order)
  (let* ((lead (car (last entities))) (lead-data (entity-handle-data lead)) (leader (rest (first (%leaders-of lead-data))))
         (tip (%3d (or (cdr (assoc 10 (rest (first (%lines-of leader))))) (%part-group lead-data :line 10 '(0 0 0)))))
         (x (first corner)) (y (second corner)) (row-height 0) (in-row 0) (places '()))
    (dolist (entity entities)
      (destructuring-bind (left right low high) (%block-box-of-leader host (entity-handle-data entity))
        (let ((width (- right left)) (height (- high low)))
          (when (and (consp order) (plusp in-row)
                     (if (eq :number (first order)) (>= in-row (second order)) (> (- (+ x width) (first corner)) (second order))))
            (setf x (first corner) y (- y row-height) row-height 0 in-row 0))
          (push (list entity (list (- x left) (- y high) 0.0d0) x (+ x width)) places)
          (incf in-row)
          (if (eq order :vertical)
              (decf y height)
              (setf x (+ x width) row-height (max row-height height))))))
    (setf places (nreverse places))
    (let* ((middle (/ (+ (reduce #'min places :key #'third) (reduce #'max places :key #'fourth)) 2))
           (rightward (<= (first tip) middle)) (direction (list (if rightward 1.0d0 -1.0d0) 0.0d0 0.0d0))
           (holder (if (and (not (eq order :vertical)) rightward) (first (first places)) (first (car (last places))))))
      (loop for (entity place) in places
            for data = (%put-leader-part (entity-handle-data entity) :context 15 place)
            for leaders = (%leaders-of data)
            do (setf data (%with-base-at-block host data))
               (dolist (other (if (eq entity holder) (rest leaders) leaders))
                 (setf data (%without-piece data (rest other))))
               (when (eq entity holder)
                 (let ((points (loop for (code . value) in (rest (first (%lines-of leader))) when (eql code 10) collect value)))
                   (dolist (line (rest (%lines-of data))) (setf data (%without-piece data (rest line))))
                   (setf data (%with-line-points data points))
                   (setf data (%with-landing-at-block host (%put-leader-part data :leader 11 direction)))))
               (%change-entity entity (%put-block-matrix host data))))))

(defun %with-line-points (data points)
  "The MULTILEADER DATA with POINTS for those of its first line."
  (let* ((line (rest (first (%lines-of data)))) (old (remove 10 line :key #'car :test-not #'eql)))
    (if (null old)
        data
        (loop for pair in data
              if (eq pair (first old)) append (mapcar (lambda (point) (cons 10 (copy-list point))) points)
              else unless (member pair old :test #'eq) collect pair))))

(define-cador-command "MLEADERCOLLECT" '%cmd-mleadercollect)
