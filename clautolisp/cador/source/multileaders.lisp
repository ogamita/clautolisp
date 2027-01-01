;;;; multileaders.lisp -- MULTILEADER: what makes one, where its text goes, what it is made of.
;;;;
;;;; Its groups have parts: those of the entity, CONTEXT_DATA{ ... } with the sizes and the text, in it LEADER{ ... } for
;;;; each landing, and in that LEADER_LINE{ ... } for each line. A code means another thing in each. Measured on BricsCAD
;;;; V25, V26 (macOS), V27 and AutoCAD 2022: probes/sunset/probe-multileader.lsp and -2.lsp.

(in-package #:clautolisp.cador)

;;; --- The parts of the groups ----------------------------------------------------------------------------------------

(defstruct (leader-row (:conc-name row-))
  "The group PAIR in the SECTION :ENTITY, :CONTEXT, :LEADER or :LINE; LEADER and LINE are the numbers of the last ones."
  section leader line pair)

(defun %row-code (row) (let ((pair (row-pair row))) (and (consp pair) (car pair))))
(defun %row-value (row) (cdr (row-pair row)))

(defun %leader-rows (data)
  "The groups DATA of a MULTILEADER, or of a context of one, by their parts. The groups that begin or end a part are in
the one outside."
  (let ((section :entity) (leader -1) (line -1))
    (loop for pair in data
          for code = (and (consp pair) (car pair))
          for value = (and (consp pair) (cdr pair))
          collect (case code
                    ((301 303 305)
                     (setf section (case code (305 :leader) (303 :context) (t :entity)))
                     (make-leader-row :section section :leader leader :line line :pair pair))
                    (t (prog1 (make-leader-row :section section :leader leader :line line :pair pair)
                         (cond ((and (eql code 300) (equal value "CONTEXT_DATA{")) (setf section :context))
                               ((and (eql code 302) (equal value "LEADER{")) (setf section :leader) (incf leader))
                               ((and (eql code 304) (eq section :leader)) (setf section :line) (incf line)))))))))

(defun %row (data section code)
  (find-if (lambda (row) (and (eq section (row-section row)) (eql code (%row-code row)))) (%leader-rows data)))

(defun %part-group (data section code &optional default)
  "The value of the first group CODE in SECTION."
  (let ((row (%row data section code))) (if row (%row-value row) default)))

(defun %map-parts (function data)
  "DATA with the values that FUNCTION gives for (SECTION CODE VALUE), or the same one where it gives NIL."
  (loop for row in (%leader-rows data)
        for new = (and (%row-code row) (funcall function (row-section row) (%row-code row) (%row-value row)))
        collect (if new (cons (%row-code row) new) (row-pair row))))

(defun %put-leader-part (data section code value &key before)
  "DATA with VALUE in the first group CODE in SECTION; without one, it is put there before the first group BEFORE."
  (let ((row (%row data section code)))
    (cond (row (substitute (cons code value) (row-pair row) data :test #'eq :count 1))
          (before
           (let ((next (row-pair (%row data section before))))
             (loop for pair in data when (eq pair next) collect (cons code value) collect pair)))
          (t data))))

(defun %put-leader-parts (data &rest parts)
  "Each of the PARTS is (SECTION CODE VALUE)."
  (loop for (section code value) in parts do (setf data (%put-leader-part data section code value)))
  data)

;;; --- The text and the landing ---------------------------------------------------------------------------------------

(defparameter *own-values* '(:arrowhead #x100 :justified #x4000 :scale #x1000000)
  "Bits of the group 90 that say what is not as in the style.")

(defun %own-value (data bits)
  "DATA, with the BITS that say that its own values count."
  (%put-leader-part data :entity 90 (logior bits (%part-group data :entity 90 0))))

(defun %up-from (normal along) (%cross-product (%3d normal) along))

(defun %last-line-height (text height width)
  "The height of the last line of TEXT, the depth of its letters with it."
  (handler-case
      (let ((runs (car (last (%mtext-runs text height)))))
        (when (plusp width) (setf runs (car (last (%wrapped-line runs height width)))))
        (multiple-value-bind (ink low high size) (%mtext-line-box runs height)
          (declare (ignore ink high))
          (- size low)))
    (unknown-mtext-code () height)))

(defun %text-measures (data)
  "(values WIDTH HEIGHT LAST-HEIGHT) of the text of the MULTILEADER DATA; the last is that of its last line."
  (let* ((text (%com-string (%part-group data :context 304 ""))) (height (%num (%part-group data :context 41 1.0d0)))
         (box (%num (%part-group data :context 43 0.0d0))))
    (if (string= text "")
        (values 0.0d0 height height)
        (multiple-value-bind (width tall) (%mtext-extents text height box)
          (values (or width 0.0d0) (or tall height) (%last-line-height text height box))))))

(defun %landing-length (data)
  "The length of the horizontal piece between the line and the text, shown or not."
  ;; attached at the top or the bottom, there is none
  (if (eql 1 (%part-group data :entity 271 0)) 0.0d0 (%num (%part-group data :leader 40 0.0d0))))

(defun %landing-shown-p (data)
  "Whether the landing of DATA is drawn; otherwise, and for a curve, the line goes to its far end."
  (and (eql 1 (%part-group data :entity 291 1)) (eql 1 (%part-group data :entity 290 1))
       (not (eql 2 (%part-group data :entity 170 1)))))

(defun %attachment-drop (type height last size)
  "How far the landing is below the top of a text HEIGHT high, LAST the height of its last line, SIZE that of its letters,
by the TYPE of its attachment, the code in the groups 173 and 95 (probe-multileader-3.lsp). The products take the last
line for the first one."
  (case type
    (0 0.0d0)
    (1 (/ last 2))
    (2 (/ height 2))
    (3 (- height (/ last 2)))
    (6 (max last (* 1.2d0 size)))
    ((7 8) last)
    (t height)))

(defun %rightward-p (direction along)
  "Whether a landing that goes in DIRECTION has the text to its right: an upright one has on BricsCAD, not on AutoCAD."
  (let ((run (%dot-product direction along)))
    (if (%bricscad-p) (>= run -1d-9) (> run 1d-9))))

(defun %landing-moves-p ()
  "BricsCAD V25 and V26 move the landing to the middle of the first line of several, or the text; V27 and AutoCAD do not."
  (and (%bricscad-p) (< (or (%current-dialect-version) 26) 27)))

(defun %leader-text-near (data direction)
  "(values TOP-LEFT NEAR): the upper left corner of the text of DATA, and the point at the side of a landing in DIRECTION,
the gap away from the text, at the height of the landing."
  (let* ((along (%3d (%part-group data :context 13 '(1 0 0)))) (gap (%num (%part-group data :context 145 0.0d0)))
         (up (%up-from (%part-group data :context 11 '(0 0 1)) along)) (rightward (%rightward-p direction along))
         (column (mod (1- (%part-group data :context 171 1)) 3)))
    (multiple-value-bind (width tall last) (%text-measures data)
      (let* ((left (%v- (%3d (%part-group data :context 12 '(0 0 0))) (%v* (* width (/ column 2)) along)))
             (height (%num (%part-group data :context 41 1.0d0)))
             (drop (%attachment-drop (%part-group data :entity (if rightward 173 95) 1) tall
                                     (if (and (%landing-moves-p) (search "\\P" (%com-string (%part-group data :context 304 ""))))
                                         height
                                         last)
                                     height)))
        (values left (%v- (if rightward (%v- left (%v* gap along)) (%v+ left (%v* (+ width gap) along)))
                          (%v* drop up)))))))

(defun %with-laid-out-text (data)
  "The MULTILEADER DATA with its text, or its block, at the end of the landing."
  (case (funcall '%leader-content data)
    (:block (return-from %with-laid-out-text
              (funcall '%with-laid-out-block (clautolisp.autolisp-runtime:current-evaluation-host) data :base (not (%bricscad-p)))))
    ((nil) (return-from %with-laid-out-text data))
    (t (when (eql 1 (%part-group data :entity 271 0))
         (return-from %with-laid-out-text (funcall '%with-landing-over-text data)))))
  (let* ((text (%com-string (%part-group data :context 304 "")))
         (landing (%3d (%part-group data :leader 10 '(0 0 0)))) (direction (%3d (%part-group data :leader 11 '(1 0 0))))
         (along (%3d (%part-group data :context 13 '(1 0 0))))
         (up (%up-from (%part-group data :context 11 '(0 0 1)) along))
         (rightward (%rightward-p direction along)) (gap (%num (%part-group data :context 145 0.0d0)))
         (height (%num (%part-group data :context 41 1.0d0)))
         (near (%v+ (%v+ landing (%v* (%landing-length data) direction)) (%v* (if rightward gap (- gap)) along)))
         (column (mod (1- (%part-group data :context 171 1)) 3)))
    (if (and (string= text "") (%bricscad-p))
        (let ((at (%v+ near (%v* (if rightward (/ height 2) height) up))))
          (%put-leader-parts data (list :context 10 at) (list :context 12 (copy-list at))))
        (multiple-value-bind (width tall last) (%text-measures data)
          (let* ((type (%part-group data :entity (if rightward 173 95) 1))
                 (moves (and (eql type 1) (%landing-moves-p) (search "\\P" text)))
                 (up-by (if moves (%v* (/ (- last height) 2) up) '(0.0d0 0.0d0 0.0d0)))
                 (drop (%attachment-drop type tall (if (and moves (not rightward)) height last) height))
                 (left (if rightward near (%v- near (%v* width along)))))
            (cond ((not moves))
                  (rightward (setf data (%put-leader-part data :leader 10 (%v+ landing up-by))))
                  (t (return-from %with-laid-out-text
                       (%put-leader-parts data
                                          (list :context 12 (%v+ (%v+ left (%v* drop up)) (%v* (* width (/ column 2)) along)))
                                          (list :context 10 (%v- (%v- left (%v* gap along)) up-by))))))
            (let ((place (%v+ (%v+ left (%v* drop up)) (%v* (* width (/ column 2)) along)))
                  ;; the base point is at the height of the attachment for lines from the left, whatever side they are at
                  (below (if (and (%bricscad-p) (not rightward))
                             (- drop (%attachment-drop (%part-group data :entity 173 1) tall last height))
                             0.0d0)))
              (%put-leader-parts data
                                 (list :context 12 place)
                                 (list :context 10 (%v+ (%v- left (%v* gap along)) (%v* below up))))))))))

(defun %with-text-angle (data)
  "The MULTILEADER DATA with the angle of its text in the group 42, as AutoCAD keeps it."
  (let* ((axes (%plane-axes (%3d (%part-group data :context 11 '(0 0 1))))) (along (%3d (%part-group data :context 13 '(1 0 0)))))
    (%put-leader-part data :context 42 (mod (atan (%dot-product along (second axes)) (%dot-product along (first axes))) (* 2 pi)))))

(defun %with-landing-at-text (data)
  "The MULTILEADER DATA after ENTMOD: on BricsCAD the landing follows the text, on AutoCAD both stay."
  (if (%bricscad-p)
      (let ((code (%part-group data :entity 173))) (when code (setf data (%put-leader-part data :context 174 code))))
      (setf data (%with-text-angle data)))
  (let ((text (%com-string (%part-group data :context 304 ""))) (leader (%row data :leader 10)))
    (if (or (string= text "") (null leader) (not (%bricscad-p)) (not (eql 1 (%part-group data :entity 173 1))))
        data
        (let ((direction (%3d (%part-group data :leader 11 '(1 0 0)))))
          (%put-leader-part data :leader 10 (%v- (nth-value 1 (%leader-text-near data direction))
                                                 (%v* (%landing-length data) direction)))))))

(defun %times-in-size (data ratio)
  "The sizes of the MULTILEADER DATA, or of its context, RATIO times as large, and its text at the end of the landing."
  (funcall
   (if (eq :block (funcall '%leader-content data))
       (lambda (data) (funcall '%block-times-in-size (clautolisp.autolisp-runtime:current-evaluation-host) data ratio))
       #'%with-laid-out-text)
   (%map-parts (lambda (section code value)
                 (and (or (and (eq section :context) (member code '(40 41 43 140 145)))
                          (and (eq section :leader) (eql code 40)))
                      (realp value)
                      (* ratio (%num value))))
               ;; BricsCAD V25 has the scale in both lengths of the landing
               (if (and (%bricscad-p) (< (or (%current-dialect-version) 26) 26))
                   (%put-leader-part data :entity 41 (* ratio (%num (%part-group data :entity 41 0.0d0))))
                   data))))

(defun %with-leader-text (data text)
  "The MULTILEADER DATA with TEXT, a Lisp string."
  (setf data (%put-leader-part data :context 304 text))
  (cond ((not (%bricscad-p))
         ;; AutoCAD 2022: it has its own colour, by layer. (There the first one of a session kept its colour by block.)
         (setf data (%own-value (%put-leader-parts data (list :context 90 -1073741824) (list :entity 92 -1073741824))
                                #x48400)))
        ((string/= text "")
         (let ((style (%part-group data :entity 343)) (justified (eql 3 (%part-group data :context 171))))
           (when style (setf data (%put-leader-part data :context 340 style :before 12)))
           (setf data (%own-value (%put-leader-part data :context 141 1.5d0)
                                  (logior #x40400 (if justified (getf *own-values* :justified) 0))))
           (when justified (setf data (%put-leader-part data :entity 175 2))))))
  (%with-laid-out-text data))

;;; --- A new one ------------------------------------------------------------------------------------------------------

(defun %leader-style-handle (host name)
  "The handle of the MLEADERSTYLE NAME, or NIL."
  (let* ((root (entity-handle-id (%ensure-root-dictionary host)))
         (styles (and root (%dictionary-entry host root "ACAD_MLEADERSTYLE"))))
    (%dictionary-entry host styles name)))

(defun %leader-style-name (host handle)
  (let ((style (and (stringp handle) (cador-find-entity-by-handle host handle))))
    (or (and style (%com-string (%entity-group-value style 3))) "Standard")))

(defun %leader-style-of (data)
  "The handle of the style of the MULTILEADER DATA."
  (%part-group data :entity 340))

(defun %annotative-leader-style-p (host handle)
  "Whether the MLEADERSTYLE HANDLE is annotative, on BricsCAD."
  (let ((style (and (%bricscad-p) handle (cador-find-entity-by-handle host handle))))
    (and style (eql 1 (%entity-group-value style 296)))))

(defun %line-look (index type color weight)
  "The groups after the points of a line of a multileader; AutoCAD has its linetype and its arrowhead there, none."
  (let ((none (if (%bricscad-p) '() (list "0"))))
    (append (list (cons 91 index) (cons 170 type) (cons 92 color)) (mapcar (lambda (handle) (cons 340 handle)) none)
            (list (cons 171 weight) (cons 40 0.0d0)) (mapcar (lambda (handle) (cons 341 handle)) none) (list (cons 93 0)))))

(defun %multileader-groups (host points text &key command own (first-point (first points)))
  "The groups of a MULTILEADER of the current style through POINTS, the arrowhead first and the landing last, with TEXT.
COMMAND: as MLEADER makes it, not AddMLeader; FIRST-POINT is then the first one that was given, and OWN are the groups
that its options put in place of those of the style."
  (let* ((handle (%leader-style-handle host (or (%sysvar-value host "CMLEADERSTYLE" nil) "Standard")))
         (object (and handle (cador-find-entity-by-handle host handle))) (style (and object (append own (entity-handle-data object))))
         (landing (car (last points))) (run (- (first landing) (first (car (last points 2)))))
         ;; AutoCAD 2022 puts the text at the right, wherever the line comes from
         (bricscad (%bricscad-p)) (rightward (or (not (or bricscad command)) (>= run 0)))
         (justified (if command (minusp run) (and bricscad (<= run 0))))
         (standard-text (let ((record (cador-find-table-record host :style "Standard"))) (and record (symbol-table-record-id record))))
         (by-block (let ((record (cador-find-table-record host :ltype "ByBlock"))) (and record (symbol-table-record-id record))))
         (none (list 0.0d0 0.0d0 0.0d0)))
    (labels ((own (code default) (let ((value (%group style code))) (if (null value) default value)))
             (real (code default) (%num (own code default))))
      (let* ((current (and (%annotative-leader-style-p host handle) (%current-annotation-scale host)))
             (own-scale (let ((scale (real 142 1.0d0))) (if (plusp scale) scale 1.0d0)))
             ;; BricsCAD V26, probe-annotative-objects-5.lsp: at the annotation scale MLEADER keeps the height of the
             ;; text, AddMLeader the length of the landing
             (scale (if current (* 1.0d0 (%scale-units host current)) own-scale))
             ;; so does AutoCAD for the scale of the style
             (text-scale (if (and current command) 1 scale))
             (landing-scale (if (and (or current (not bricscad)) (not command)) 1 scale))
             (arrow (real 44 4.0d0)) (height (real 45 4.0d0)) (gap (real 42 2.0d0)) (dog (real 43 8.0d0))
             (way (list (if rightward 1.0d0 -1.0d0) 0.0d0 0.0d0)) (content (own 170 2))
             ;; a landing that is not drawn ends at the last point (probe-multileader-6.lsp)
             (landing (if (and (eql 1 (own 290 1)) (eql 1 (own 291 1)) (not (eql 2 (own 173 1))))
                          landing
                          ;; the command of AutoCAD goes to the left for both sides
                          (%v- (%3d landing) (%v* (* landing-scale dog) (if (and command (not bricscad)) '(1.0d0 0.0d0 0.0d0) way)))))
             (data
               (append
                (%entity-head host "MULTILEADER" "AcDbMLeader")
                (list (cons 270 2) (cons 300 "CONTEXT_DATA{") (cons 40 scale) (cons 10 (copy-list none))
                      (cons 41 (* text-scale height)) (cons 140 (* scale arrow)) (cons 145 (* scale gap))
                      (cons 174 (own 174 1)) (cons 175 (own 178 1)) (cons 176 (if justified 2 0)) (cons 177 0)
                      (cons 290 1) (cons 304 "") (cons 11 (list 0.0d0 0.0d0 1.0d0)))
                (let ((name (or (own 342 nil) standard-text))) (and name (not bricscad) (list (cons 340 name))))
                (list (cons 12 (copy-list none))
                      (cons 13 (list 1.0d0 0.0d0 0.0d0)) (cons 42 0.0d0) (cons 43 0.0d0) (cons 44 0.0d0) (cons 45 1.0d0)
                      (cons 170 1) (cons 90 (own 93 -1056964608)) (cons 171 (if justified 3 1))
                      (cons 172 (if (and bricscad command) 1 5))
                      (cons 91 (if (and bricscad command) -939524096 -1073741824)) (cons 141 0.0d0)
                      (cons 92 (if (and bricscad (not command)) 16777216 0)) (cons 291 0) (cons 292 0) (cons 173 0) (cons 293 0)
                      (cons 142 0.0d0) (cons 143 0.0d0) (cons 294 0) (cons 295 0) (cons 296 0)
                      (cons 110 (copy-list (if (and command (not bricscad)) (%3d first-point) none)))
                      (cons 111 (list 1.0d0 0.0d0 0.0d0)) (cons 112 (list 0.0d0 1.0d0 0.0d0))
                      (cons 297 0) (cons 302 "LEADER{") (cons 290 1) (cons 291 1) (cons 10 (copy-list landing))
                      (cons 11 way) (cons 90 0) (cons 40 (* landing-scale dog))
                      (cons 304 "LEADER_LINE{"))
                (loop for point in (butlast points) collect (cons 10 (copy-list point)))
                (%line-look 0 1 (own 91 -1056964608) (own 92 -2))
                (list (cons 305 "}") (cons 271 (own 271 0)) (cons 303 "}")
                      (cons 272 (own 272 9)) (cons 273 (own 273 9)) (cons 301 "}"))
                (and handle (list (cons 340 handle)))
                (list (cons 90 0) (cons 170 (own 173 1)) (cons 91 (own 91 -1056964608)))
                (let ((ltype (or (own 340 nil) by-block))) (and ltype (list (cons 341 ltype))))
                (list (cons 171 (own 92 -2)) (cons 290 (own 290 1)) (cons 291 (own 291 1)) (cons 41 dog) (cons 42 arrow)
                      (cons 172 (own 170 2)))
                (let ((name (or (own 342 nil) standard-text))) (and name (list (cons 343 name))))
                (list (cons 173 (own 174 1)) (cons 95 (own 178 1)) (cons 174 (own 175 1)) (cons 175 0)
                      (cons 92 (own 93 -1056964608)) (cons 292 (own 292 0)) (cons 93 (own 94 -1056964608))
                      (cons 10 (list 1.0d0 1.0d0 1.0d0)) (cons 43 0.0d0) (cons 176 0) (cons 293 0) (cons 294 0)
                      (cons 178 0) (cons 179 1) (cons 45 own-scale) (cons 271 (own 271 0)) (cons 272 (own 272 9))
                      (cons 273 (own 273 9)) (cons 295 0)))))
        (cond (command (%with-command-text data text))
              ((and bricscad (not (eql content 2)))
               (%automation-error "AddMLeader: the style ~A has no text for its content" (%leader-style-name host handle)))
              (bricscad (%with-leader-text data text))
              ;; what it shows is at the origin until something changes
              ((eql content 0) (funcall '%put-leader-content data (list (cons 290 0) (cons 296 0))))
              ((and (eql content 1) (funcall '%with-block-of-style host data style)))
              (t (let ((data (%put-leader-part data :context 304 (%com-string (own 300 "")))))
                   (%put-leader-part data :context 10
                                     (list (- (* scale gap)) (/ (nth-value 2 (%text-measures data)) -2) 0.0d0)))))))))

(defun %with-command-text (data text)
  "The new MULTILEADER DATA of the command MLEADER with TEXT, perhaps empty."
  (let* ((bricscad (%bricscad-p)) (color (%part-group data :entity 92)) (left (eql 3 (%part-group data :context 171)))
         (new (%with-leader-text data (if (string= text "") "x" text))))
    (when (string= text "")
      (let* ((size (%num (%part-group data :context 41 1.0d0))) (gap (%num (%part-group data :context 145 0.0d0)))
             (way (if left -1.0d0 1.0d0)) (end (funcall '%leader-landing-end data))
             ;; V27 puts it half the height of a line farther up at the left
             (up (if (and bricscad left) (/ size 2) 0.0d0)) (near (%v+ end (list (* way gap) 0.0d0 0.0d0))))
        (setf new (%put-leader-parts new (list :context 304 "") (list :context 12 (%v+ near (list 0.0d0 (+ up (/ size 2)) 0.0d0)))
                                     (list :context 10 (%v+ near (list (- gap) up 0.0d0)))))))
    (if bricscad
        (%own-value new (getf *own-values* :justified))
        ;; AutoCAD 2022: the text by layer, the multileader as it was
        (%put-leader-parts new (list :entity 92 color) (list :entity 90 #x44400) (list :entity 175 (if left 2 0))
                           (list :entity 179 (if left 3 1))))))

(defun %add-mleader (host owner points index)
  "AddMLeader(Points, LeaderLineIndex): the index of the line is 0, whatever is given."
  (declare (ignore owner index))
  (%multileader-groups host (%points-argument points "AddMLeader") ""))

;;; --- What it is made of ---------------------------------------------------------------------------------------------

(defun %leader-chains (data)
  "(LANDING DIRECTION . LINES) of each leader of DATA; each line is the list of its points, without the landing."
  (let ((chains '()))
    (dolist (row (%leader-rows data))
      (let ((leader (row-leader row)) (line (row-line row)))
        (when (and (member (row-section row) '(:leader :line)) (>= leader 0))
          (let ((chain (or (assoc leader chains) (first (push (list leader nil nil) chains)))))
            (case (row-section row)
              (:leader (case (%row-code row)
                         (10 (unless (second chain) (setf (second chain) (%3d (%row-value row)))))
                         ;; AutoCAD does not show a leader that is not there yet
                         (290 (when (and (eql 0 (%row-value row)) (not (%bricscad-p))) (setf (second chain) :absent)))
                         (11 (setf (third chain) (%3d (%row-value row))))))
              (:line (let ((points (or (assoc line (cdddr chain))
                                       (let ((new (list line))) (setf (cdddr chain) (append (cdddr chain) (list new))) new))))
                       (when (eql 10 (%row-code row))
                         (setf (cdr points) (append (cdr points) (list (%3d (%row-value row)))))))))))))
    (loop for (nil landing direction . lines) in (reverse chains)
          when (consp landing) collect (list* landing (or direction '(1.0d0 0.0d0 0.0d0)) (mapcar #'cdr lines)))))

(defun %leader-text-box (data)
  "The corners of the text of DATA, from the upper left one to the right, or NIL without a text."
  (unless (string= "" (%com-string (%part-group data :context 304 "")))
    (multiple-value-bind (width height) (%text-measures data)
      (let* ((along (%3d (%part-group data :context 13 '(1 0 0))))
             (down (%v* -1 (%up-from (%part-group data :context 11 '(0 0 1)) along)))
             (column (mod (1- (%part-group data :context 171 1)) 3))
             (left (%v- (%3d (%part-group data :context 12 '(0 0 0))) (%v* (* width (/ column 2)) along)))
             (right (%v+ left (%v* width along))))
        (list left right (%v+ right (%v* height down)) (%v+ left (%v* height down)))))))

(defun %wider-box (box gap &optional (above gap))
  "The corners BOX, GAP farther to the sides and ABOVE farther up and down."
  (destructuring-bind (a b c d) box
    (let* ((x (%v- b a)) (y (%v- d a))
           (x (if (zerop (%vlen x)) '(0.0d0 0.0d0 0.0d0) (%v* (/ gap (%vlen x)) x)))
           (y (if (zerop (%vlen y)) '(0.0d0 0.0d0 0.0d0) (%v* (/ above (%vlen y)) y))))
      (list (%v- (%v- a x) y) (%v- (%v+ b x) y) (%v+ (%v+ c x) y) (%v+ (%v- d x) y)))))

(defun %leader-arrowhead (host data)
  "The block of the arrowhead of the MULTILEADER DATA, or \"\" for the filled one."
  (or (%record-name-of-handle host :block-record (%part-group data :entity 342)) ""))

(defun %arrowhead-groups (arrowhead tip way size normal)
  "The groups of the ARROWHEAD, a block or \"\" for the filled one, at TIP; the line goes WAY from there."
  (if (string= arrowhead "")
      (let ((base (%v+ tip (%v* size way))) (side (%v* (/ size 6) (%cross-product normal way))))
        (list (cons 0 "SOLID") (cons 100 "AcDbTrace") (cons 10 (%v- base side))
              (cons 11 (copy-list tip)) (cons 12 (%v+ base side)) (cons 13 (%v+ base side))))
      (list (cons 0 "INSERT") (cons 100 "AcDbBlockReference") (cons 2 arrowhead)
            (cons 10 (copy-list tip)) (cons 41 size) (cons 42 size) (cons 43 size)
            (cons 50 (mod (atan (- (second way)) (- (first way))) (* 2 pi))))))

(defun %run-of-leader (points &optional (own '(6 . "ByBlock")))
  "The LINE or the POLYLINE through POINTS, as lists of groups; OWN is the group that says what it has by block."
  (let ((look (list own (cons 370 -2))) (zero (list 0.0d0 0.0d0 0.0d0)))
    (if (cddr points)
        (append (list (append (list (cons 0 "POLYLINE")) look
                              (list (cons 100 "AcDb2dPolyline") (cons 66 1) (cons 10 zero) (cons 70 0))))
                (loop for point in points
                      collect (append (list (cons 0 "VERTEX")) look
                                      (list (cons 100 "AcDbVertex") (cons 100 "AcDb2dVertex") (cons 10 (copy-list point))
                                            (cons 40 0.0d0) (cons 41 0.0d0) (cons 42 0.0d0) (cons 70 0))))
                (list (append (list (cons 0 "SEQEND")) look)))
        (list (append (list (cons 0 "LINE")) look
                      (list (cons 100 "AcDbLine") (cons 10 (copy-list (first points)))
                            (cons 11 (copy-list (second points)))))))))

(defun %curve-of-leader (points direction normal)
  "The SPLINE of a curved line through POINTS, which leaves the first one toward the second, and comes in DIRECTION."
  (let ((bricscad (%bricscad-p)) (start (%vunit (%v- (second points) (first points)))))
    (multiple-value-bind (knots controls) (%fit-spline points :start-tangent start :end-tangent direction)
      (append (list (cons 0 "SPLINE") (cons 6 "ByBlock") (cons 370 -2) (cons 100 "AcDbSpline")
                    (cons 210 (copy-list normal)) (cons 70 (if bricscad 8 1064)) (cons 71 3)
                    (cons 72 (length knots)) (cons 73 (length controls)) (cons 74 (if bricscad 0 (length points)))
                    (cons 42 0.0d0) (cons 43 0.0d0))
              (and (not bricscad) (list (cons 44 0.0d0) (cons 12 start) (cons 13 (copy-list direction))))
              (map 'list (lambda (knot) (cons 40 (%num knot))) knots)
              (loop for point in controls collect (cons 10 (mapcar #'%num point)))
              (and (not bricscad) (loop for point in points collect (cons 11 (mapcar #'%num point))))))))

(defun %multileader-parts (host data)
  "The groups of the entities that the MULTILEADER DATA shows, in the order of EXPLODE."
  (let* ((text (%com-string (%part-group data :context 304 ""))) (box (%leader-text-box data))
         (gap (%num (%part-group data :context 145 0.0d0))) (size (%num (%part-group data :context 140 0.0d0)))
         (type (%part-group data :entity 170 1)) (length (%landing-length data)) (shown (%landing-shown-p data)) (arrowhead (%leader-arrowhead host data))
         (normal (%3d (%part-group data :context 11 '(0 0 1)))) (parts '()) (bricscad (%bricscad-p)))
    (labels ((add (groups) (push groups parts))
             (add-all (lists) (dolist (groups lists) (push groups parts)))
             (add-run (points &optional (own '(6 . "ByBlock")))
               ;; AutoCAD makes a LWPOLYLINE of any number of points
               (let ((flat (and (not bricscad) (funcall '%flat-polyline points normal))))
                 (if flat
                     (add (list* (first flat) own (cons 370 -2) (rest flat)))
                     (add-all (%run-of-leader points own))))))
      (when (eq :block (funcall '%leader-content data)) (add-all (funcall '%leader-insert-parts host data)))
      (when (eq :text (funcall '%leader-content data))
        (multiple-value-bind (width height) (%text-measures data)
          ;; also an empty one
          (when (and bricscad (null box)) (setf height 0.0d0))
          (add (list (cons 0 "MTEXT") (cons 100 "AcDbMText") (cons 10 (%3d (%part-group data :context 12 '(0 0 0))))
                     (cons 40 (%num (%part-group data :context 41))) (cons 41 (%num (%part-group data :context 43 0.0d0)))
                     (cons 46 0.0d0) (cons 71 (%part-group data :context 171 1)) (cons 72 (%part-group data :context 172 5))
                     (cons 1 text)
                     (cons 7 (or (%record-name-of-handle host :style (%part-group data :context 340)) "Standard"))
                     (cons 210 (copy-list normal)) (cons 11 (%3d (%part-group data :context 13 '(1 0 0))))
                     (cons 42 width) (cons 43 height) (cons 50 0.0d0)
                     (cons 73 (%part-group data :context 170 1)) (cons 44 (%num (%part-group data :context 45 1.0d0))))))
        (when (and box bricscad (eql 1 (%part-group data :entity 292)))
          (let ((run (%run-of-leader (%wider-box box gap) '(62 . 0))))
            (add-all (cons (%put-group (first run) 70 1) (rest run))))))
      (unless (eql type 0)
        (loop for (landing direction . lines) in (%leader-chains data)
              for end = (%v+ landing (%v* length direction))
              do (when (and (not bricscad) (plusp length) shown) (add-all (%run-of-leader (list landing end))))
                 (dolist (line lines)
                   (when line
                     (let* ((points (append line (list (if shown landing end)))) (tip (first points))
                            (way (%v- (second points) tip)) (reach (%vlen way)) (head nil))
                       ;; an arrowhead that takes more than half of the first piece is left out
                       (when (and (plusp size) (plusp reach) (<= (* 2 size) reach) (string-not-equal arrowhead "_None"))
                         (let* ((way (%v* (/ reach) way)) (base (%v+ tip (%v* size way))))
                           (setf head (%arrowhead-groups arrowhead tip way size normal))
                           (when bricscad (add head))
                           (unless (member arrowhead *flat-arrowheads* :test #'string-equal)
                             (setf points (cons base (rest points))))))
                       (cond ((eql type 2) (add (%curve-of-leader points direction normal)))
                             (bricscad (add-all (%run-of-leader points)))
                             (t (add-run points)))
                       (when (and head (not bricscad)) (add head)))))
                 (when (and bricscad (plusp length) shown)
                   (add-all (%run-of-leader (list landing end))))))
      (when (and box (not bricscad) (eql 1 (%part-group data :entity 292)))
        (let ((corners (%wider-box box gap))) (add-run (append corners (list (first corners))) '(62 . 0)))))
    (funcall '%in-line-color (nreverse parts) data)))

(defun %multileader-points (host data)
  "The points of the bounding box of the MULTILEADER DATA: the gap at the sides of its text is in it."
  (append (loop with length = (if (and (%bricscad-p) (eql 1 (%part-group data :entity 271 0)))
                                  ;; the landing that is not shown
                                  (%num (%part-group data :leader 40 0.0d0))
                                  (%landing-length data))
                with curved = (and (%bricscad-p) (eql 2 (%part-group data :entity 170 1)))
                for (landing direction . lines) in (%leader-chains data)
                append (list* (if curved (%v+ landing (%v* length direction)) landing) (%v+ landing (%v* length direction)) (apply #'append lines)))
          (loop for part in (%multileader-parts host data)
                when (equal "SOLID" (%group part 0))
                  append (loop for (code . value) in part when (member code '(10 12)) collect (%3d value)))
          (case (funcall '%leader-content data)
            (:block (funcall '%leader-block-corners host data))
            (:text (%leader-text-points data))
            (t (list (%3d (%part-group data :context 10 '(0 0 0))))))))

(defun %leader-text-points (data)
  "The points of the box of the text of DATA, with the gap at its sides, also where an empty one is."
  (let* ((gap (%num (%part-group data :context 145 0.0d0))) (at (%part-group data :context 12)) (box (%leader-text-box data)))
    (cond ((and box (eql 1 (%part-group data :entity 271 0)))
           ;; attached at the top or the bottom: the gap at the sides, and below it
           (append (%wider-box box gap 0.0d0)
                   (if (%bricscad-p) (last (%wider-box box gap) 2) (list (%3d (%part-group data :context 10 (first box)))))))
          (box (%wider-box box gap 0.0d0))
          (at (let* ((at (%3d at)) (axis (%3d (%part-group data :context 13 '(1 0 0)))) (along (%v* gap axis))
                     (down (%v* (- (%num (%part-group data :context 41 1.0d0)))
                                (%up-from (%part-group data :context 11 '(0 0 1)) axis)))
                     (sides (list (%v+ at along) (%v- at along))))
                (append sides (mapcar (lambda (side) (%v+ side down)) sides)))))))

(defun %leader-content-box (host data)
  "The corners of the text of DATA, or of the box around its block, or NIL."
  (if (eq :block (funcall '%leader-content data))
      (let ((corners (funcall '%leader-block-corners host data)))
        (and corners
             (flet ((least (key) (reduce #'min corners :key key)) (most (key) (reduce #'max corners :key key)))
               (list (list (least #'first) (most #'second) 0.0d0) (list (most #'first) (most #'second) 0.0d0)
                     (list (most #'first) (least #'second) 0.0d0) (list (least #'first) (least #'second) 0.0d0)))))
      (%leader-text-box data)))

(defun %multileader-outline (host data)
  "The lines and the box of the text, or of the block, of the MULTILEADER DATA, as segments seen from above."
  (append (loop for (landing direction . lines) in (%leader-chains data)
                for end = (%v+ landing (%v* (%landing-length data) direction)) for shown = (%landing-shown-p data)
                append (loop for line in lines append (%chain->segments (mapcar #'%xy (append line (list (if shown landing end))))))
                when shown append (%chain->segments (mapcar #'%xy (list landing end))))
          (let ((box (%leader-content-box host data)))
            (and box (%chain->segments (mapcar #'%xy (append box (list (first box)))))))))

(defun %multileader-meets-rect-p (host entity rect)
  "Crossing selection: a line of the MULTILEADER ENTITY meets RECT, or RECT is in its text."
  (let* ((data (entity-handle-data entity)) (box (%leader-content-box host data)))
    (or (loop for ((ax ay) (bx by)) in (%multileader-outline host data)
              thereis (%ss-segment-meets-rect-p ax ay bx by rect))
        (and box (%in-polygon-p (list (first rect) (second rect)) (mapcar #'%xy box))))))

(defun %explode-multileader (host entity)
  "Put the parts of the MULTILEADER ENTITY in its place."
  (let ((data (entity-handle-data entity)) (block (entity-handle-block entity)))
    (dolist (part (%multileader-parts host data))
      (%host-add-entity host (append (list (first part) (cons 100 "AcDbEntity") (cons 8 (%group data 8 "0")))
                                     (let ((color (%group data 62))) (and color (list (cons 62 color))))
                                     (rest part))
                        'command block))
    (%erase-entity-and-run host entity)))

;;; --- Moves, and annotation scales -----------------------------------------------------------------------------------

(defun %moved-multileader (data motion mirror-text)
  "The text stays readable, in the mirrored place; a block is mirrored."
  (if (eq :block (funcall '%leader-content data))
      (funcall '%moved-leader-block data motion)
      (%moved-text-leader data motion mirror-text)))

(defun %moved-text-leader (data motion mirror-text)
  (let* ((scale (motion-scale motion)) (height (nth-value 1 (%text-measures data)))
         (attachment (%part-group data :context 171 1))
         (text (%moved-mtext (list (cons 0 "MTEXT") (cons 10 (%3d (%part-group data :context 12 '(0 0 0))))
                                   (cons 71 attachment) (cons 210 (%3d (%part-group data :context 11 '(0 0 1))))
                                   (cons 11 (%3d (%part-group data :context 13 '(1 0 0)))))
                             motion mirror-text))
         (new (%group text 71)) (along (%3d (%group text 11))) (normal (%3d (%group text 210 '(0 0 1))))
         (up (%up-from normal along)) (at (%3d (%group text 10)))
         (upside-down (/= (floor (1- attachment) 3) (floor (1- new) 3))))
    ;; the upper side stays the attached one
    (when upside-down
      (setf new (+ 1 (mod (1- new) 3) (* 3 (floor (1- attachment) 3)))
            at (%v+ at (%v* (* scale height (- 1 (floor (1- attachment) 3))) up))))
    (setf data (%map-parts
                (lambda (section code value)
                  (ecase section
                    (:context (case code
                                ((10 110) (%move-point motion (%3d value)))
                                (11 (copy-list normal))
                                (12 at)
                                ((13 111) (copy-list along))
                                (112 (%tidy up))
                                (171 new)
                                (176 (if (/= new attachment) (mod (1- new) 3) value))
                                ((41 43 140 145) (* scale (%num value)))))
                    (:leader (case code
                               (10 (%move-point motion (%3d value)))
                               (11 (%tidy (%vunit (%move-vector motion (%3d value)))))
                               (40 (* scale (%num value)))))
                    (:line (and (eql code 10) (%move-point motion (%3d value))))
                    (:entity (and (eql code 175) (/= new attachment) (mod (1- new) 3)))))
                data))
    (unless (%bricscad-p) (setf data (%with-text-angle data)))
    (if (= 1 scale) data (%own-value data (getf *own-values* :scale)))))

(defun %leader-context (data)
  "The groups of the CONTEXT_DATA of the MULTILEADER DATA, a copy."
  (let ((from (rest (member '(300 . "CONTEXT_DATA{") data :test #'equal))))
    (copy-tree (ldiff from (member 301 from :key (lambda (pair) (and (consp pair) (car pair))))))))

(defun %with-leader-context (data context)
  "The MULTILEADER DATA with the groups CONTEXT in its CONTEXT_DATA."
  (let* ((start (member '(300 . "CONTEXT_DATA{") data :test #'equal))
         (end (member 301 (rest start) :key (lambda (pair) (and (consp pair) (car pair))))))
    (append (ldiff data start) (list (first start)) (copy-tree context) end)))

(defun %mark-annotative-leader (data scales-p)
  (let ((data (%put-leader-part data :entity 293 (if scales-p 1 0))))
    (if scales-p (%own-value data #x102A0) data)))

;;; --- The properties -------------------------------------------------------------------------------------------------

(define-entity-property "TextString" (:multileader)
  ;; AutoCAD refuses to read and to write it without a text; BricsCAD takes the block away, and shows no text
  :get (if (and (not (%bricscad-p)) (not (eq :text (funcall '%leader-content data))))
           (%refuse-value name "a multileader without a text")
           (%al-string (%part-group data :context 304 "")))
  :put (if (not (eq :text (funcall '%leader-content data)))
           (if (%bricscad-p)
               (funcall '%put-leader-content (%put-leader-part data :entity 172 2) (list (cons 290 0) (cons 296 0)))
               (%refuse-value name value))
           (let* ((new (%with-leader-text data (%string-value value name)))
              (shown (%shown-context (%annotation-contexts host data) (%current-annotation-scale host))))
         (when shown (%put-context host shown new))
         new)))

(define-entity-property "StyleName" (:multileader)
  :get (%al-string (%leader-style-name host (%part-group data :entity 340)))
  ;; the entity keeps what it has
  :put (%put-leader-part data :entity 340 (or (%leader-style-handle host (%string-value value name)) (%refuse-value name value))))

(define-entity-property "ScaleFactor" (:multileader)
  :get (%num (%part-group data :entity 45 1.0d0))
  :put (let* ((new (%real-value value name :above 0)) (old (%num (%part-group data :entity 45 1.0d0))))
         (%own-value (%put-leader-part (%times-in-size data (/ new old)) :entity 45 new) (getf *own-values* :scale))))

(define-entity-property "LeaderCount" (:multileader) :get (length (%leaders-of data)))
(defun %put-leader-arrowhead (data handle)
  (let ((data (if (equal handle "0")
                  (remove (row-pair (or (%row data :entity 342) (make-leader-row))) data :test #'eq)
                  (%put-leader-part data :entity 342 handle :before 42))))
    (%own-value data (getf *own-values* :arrowhead))))

(define-entity-property "ArrowheadType" (:multileader)
  :get (or (position (%leader-arrowhead host data) *arrowheads* :key #'first :test #'string-equal) +user-arrowhead+)
  :put (let ((type (%integer-value value name 0)))
         (when (>= type (length *arrowheads*)) (%refuse-value name value))
         (%put-leader-arrowhead data (%arrowhead-handle host (first (nth type *arrowheads*))))))

(define-entity-property "ArrowheadBlock" (:multileader)
  :get (%al-string (%shown-block-name (%leader-arrowhead host data)))
  :put (%put-leader-arrowhead data (or (%arrowhead-handle host (%string-value value name)) (%refuse-value name value))))

(defun %leader-size (data section code)
  "The size CODE without the scale of the MULTILEADER."
  (/ (%num (%part-group data section code 0.0d0)) (%num (%part-group data :context 40 1.0d0))))

(defun %put-leader-size (data section code value)
  (%put-leader-part data section code (* value (%num (%part-group data :context 40 1.0d0)))))

;; BricsCAD V26 on macOS has none of these, but the ArrowheadSize it does not take
(define-entity-property "ArrowheadSize" (:multileader)
  :get (%leader-size data :context 140)
  :put (let ((size (%real-value value name :from 0)))
         (%own-value (%put-leader-size (%put-leader-part data :entity 42 size) :context 140 size) #x200)))
(define-entity-property "TextHeight" (:multileader)
  :get (%leader-size data :context 41)
  :put (%with-laid-out-text
        (%own-value (%put-leader-size data :context 41 (%real-value value name :above 0)) #x10000)))
(define-entity-property "LandingGap" (:multileader)
  :get (%leader-size data :context 145)
  :put (%with-laid-out-text (%own-value (%put-leader-size data :context 145 (%real-value value name :from 0)) #x20)))
(define-entity-property "DoglegLength" (:multileader)
  :get (%num (%part-group data :entity 41 0.0d0))
  :put (let* ((length (%real-value value name :from 0))
              (new (%with-laid-out-text
                    (%own-value (%put-leader-size (%put-leader-part data :entity 41 length) :leader 40 length) #x80))))
         (if (eq :block (funcall '%leader-content new))
             (%put-leader-part new :context 10 (funcall '%leader-landing-end new))
             new)))
(define-entity-property "TextWidth" (:multileader)
  :get (%num (%part-group data :context 43 0.0d0))
  :put (%with-laid-out-text (%put-leader-part data :context 43 (%real-value value name :from 0))))

(defun %put-leader-flag (data code bits value)
  (%own-value (%put-leader-part data :entity code (if value 1 0)) bits))

(define-entity-property "Doglegged" (:multileader)
  :get (eql 1 (%part-group data :entity 291 1))
  :put (%put-leader-flag data 291 #x40 value))
(define-entity-property "TextFrameDisplay" (:multileader)
  :get (eql 1 (%part-group data :entity 292 0))
  :put (%put-leader-flag data 292 #x20000 value))
(define-entity-property "TextBackgroundFill" (:multileader)
  :get (eql 1 (%part-group data :context 292 0))
  :put (let ((new (%put-leader-part data :context 292 (if value 1 0))))
         (cond ((%bricscad-p) new)
               (value (%put-leader-parts new '(:context 91 -1027028792) '(:context 141 1.5d0) '(:context 291 1)))
               (t (%put-leader-part new :context 291 0)))))
(define-entity-property "LeaderType" (:multileader)
  :get (%part-group data :entity 170 1)
  :put (%own-value (%put-leader-part data :entity 170 (%integer-value value name 0 2)) #x1))
(define-entity-property "TextJustify" (:multileader)
  :get (%part-group data :context 171 1)
  :put (let* ((new (%integer-value value name 1 9)) (column (mod (1- new) 3))
              (data (%put-leader-parts data (list :context 171 new) (list :context 176 column))))
         (%with-laid-out-text
          (if (%bricscad-p)
              (%own-value (%put-leader-part data :entity 175 column) #x4000)
              (%own-value (%put-leader-part data :entity 179 new) #x4004000)))))
(define-entity-property "TextStyleName" (:multileader)
  :get (%al-string (or (%record-name-of-handle host :style (%part-group data :entity 343)) "Standard"))
  :put (let ((record (cador-find-table-record host :style (%string-value value name))))
         (unless record (%refuse-value name value))
         (%own-value (%put-leader-parts data (list :entity 343 (symbol-table-record-id record))
                                 (list :context 340 (symbol-table-record-id record)))
                     #x800)))

(defparameter *attachment-codes* '(0 1 7 6 2 3 4 5 8)
  "The groups 173 and 95 for the TextLeftAttachmentType and TextRightAttachmentType 0 to 8.")

(defun %attachment-type (code) (or (position code *attachment-codes*) 0))

(defun %with-left-attachment (data code)
  "The MULTILEADER DATA with its text attached at its left side as CODE says; 8 underlines its first line."
  (let* ((text (%com-string (%part-group data :context 304 ""))) (direction (%3d (%part-group data :leader 11 '(1 0 0))))
         (along (%3d (%part-group data :context 13 '(1 0 0)))) (up (%up-from (%part-group data :context 11 '(0 0 1)) along))
         (rise (lambda (data)
                 (multiple-value-bind (width tall last) (%text-measures data)
                   (declare (ignore width))
                   (%attachment-drop (%part-group data :entity 173 1) tall last (%num (%part-group data :context 41 1.0d0))))))
         (new (%own-value (%put-leader-parts data (list :context 174 code) (list :entity 173 code)) #x1000)))
    (when (and (eql code 8) (string/= text "") (not (eql 0 (search "\\L" text))))
      (setf new (%put-leader-part new :context 304 (concatenate 'string "\\L" text))))
    (if (and (%bricscad-p) (string/= text "") (%row data :leader 10) (not (%rightward-p direction along)))
        ;; the base point stays; the text and the landing at its other side follow
        (let ((new (%put-leader-part new :context 12
                                     (%v+ (%3d (%part-group data :context 12 '(0 0 0)))
                                          (%v* (- (funcall rise new) (funcall rise data)) up)))))
          (%put-leader-part new :leader 10 (%v- (nth-value 1 (%leader-text-near new direction))
                                                (%v* (%landing-length new) direction))))
        (%with-laid-out-text new))))

(define-entity-property "TextLeftAttachmentType" (:multileader)
  :get (%attachment-type (%part-group data :entity 173 1))
  :put (%with-left-attachment data (nth (%integer-value value name 0 8) *attachment-codes*)))
(define-entity-property "TextRightAttachmentType" (:multileader)
  :get (%attachment-type (%part-group data :entity 95 1))
  :put (let ((code (nth (%integer-value value name 0 8) *attachment-codes*)))
         (%with-laid-out-text
          (%own-value (%put-leader-parts data (list :context 175 code) (list :entity 95 code)) #x2000000))))

(define-entity-property "TextRotation" (:multileader)
  :get (%num (%part-group data :context 42 0.0d0))
  :put (let* ((new (%real-value value name)) (turn (- new (%num (%part-group data :context 42 0.0d0))))
              (normal (%3d (%part-group data :context 11 '(0 0 1)))))
         (flet ((turned (vector)
                  (let ((vector (%3d vector)))
                    (%tidy (%v+ (%v* (cos turn) vector) (%v* (sin turn) (%cross-product normal vector)))))))
           (if (and (eql 1 (%part-group data :entity 271 0)) (eq :text (funcall '%leader-content data)))
               ;; attached at the top or the bottom, the text turns around the end of the line
               (let* ((pivot (%3d (%part-group data :leader 10 '(0 0 0))))
                      (new (%map-parts (lambda (section code value)
                                         (when (eq section :context)
                                           (case code
                                             (42 new)
                                             (12 (%v+ pivot (turned (%v- (%3d value) pivot))))
                                             ((13 111 112) (turned value)))))
                                       data)))
                 (if (%bricscad-p) (%put-leader-part new :leader 40 0.0d0) new))
               (%with-laid-out-text
                (%map-parts (lambda (section code value)
                              (case section
                                (:context (case code (42 new) ((13 111 112) (turned value))))
                                (:leader (and (eql code 11) (turned value)))))
                            data))))))

(define-entity-property "LeaderLineWeight" (:multileader)
  :get (%part-group data :entity 171 -2)
  :put (%own-value (%put-leader-part data :entity 171 (%integer-value value name)) #x8))
(define-entity-property "LeaderLinetype" (:multileader)
  ;; BricsCAD V25 and V27 give no name for ByBlock, and change nothing
  :get (let ((ltype (or (funcall '%linetype-of-handle host (%part-group data :entity 341)) "ByBlock")))
         (%al-string (if (and (%bricscad-p) (string-equal ltype "ByBlock")) "" ltype)))
  :put (unless (%bricscad-p)
         (let ((record (cador-find-table-record host :ltype (%string-value value name))))
           (unless record (%refuse-value name value))
           (%own-value (%put-leader-part data :entity 341 (symbol-table-record-id record)) #x4))))
(define-entity-property "TextDirection" (:multileader)
  :get (%part-group data :context 172 5)
  :put (let ((direction (%integer-value value name)))
         (if (<= 1 direction 5) (%put-leader-part data :context 172 direction) (%refuse-unless-bricscad name value))))
(define-entity-property "TextLineSpacingStyle" (:multileader)
  :get (%part-group data :context 170 1) :put (%put-leader-part data :context 170 (%integer-value value name 1 2)))
(define-entity-property "TextLineSpacingFactor" (:multileader)
  :get (%num (%part-group data :context 45 1.0d0))
  :put (%put-leader-part data :context 45 (%real-value value name :from 1/4 :to 4)))
(define-entity-property "TextLineSpacingDistance" (:multileader)
  :get (if (%bricscad-p)
           (%automation-error "Automation Error E_NOTIMPL; [IAcadMLeader] function [TEXTLINESPACINGDISTANCE] not implemented yet")
           (* 5/3 (%num (%part-group data :context 45 1.0d0)) (%num (%part-group data :context 41 1.0d0))))
  :put (if (%bricscad-p)
           (%automation-error "Automation Error E_NOTIMPL; [IAcadMLeader] function [TEXTLINESPACINGDISTANCE] not implemented yet")
           (%put-leader-part data :context 45 (%real-value (/ (%real-value value name) (* 5/3 (%num (%part-group data :context 41 1.0d0))))
                                                           name :from 1/4 :to 4))))

;;; --- The leaders and their lines ------------------------------------------------------------------------------------

(defun %leader-pieces (data code begin end index-code)
  "((INDEX . GROUPS) ...) of the parts of DATA from (CODE . BEGIN) to the group END; the GROUPS are those of DATA itself."
  (loop for tail on data
        when (equal (first tail) (cons code begin))
          collect (let* ((after (rest (member end tail :key #'car))) (groups (ldiff tail after)))
                    (cons (or (cdr (assoc index-code groups)) 0) groups))))

(defun %leaders-of (data) (%leader-pieces data 302 "LEADER{" 303 90))
(defun %lines-of (data) (%leader-pieces data 304 "LEADER_LINE{" 305 91))

(defun %bad-leader-index (method)
  (declare (ignorable method))
  (if (%bricscad-p)
      (%automation-error "Automation Error 8020001c; [IAcadMLeader] Error accessing [~:@(~A~)] method. ErrIndex=0;~%Invalid index"
                         method)
      (%automation-error "AutoCAD.Application: Invalid index")))

(defun %piece-of (pieces index method)
  "The groups of the piece INDEX, a number of AutoLISP."
  (or (rest (assoc (%integer-value index method) pieces)) (%bad-leader-index method)))

(defun %leader-with-line (data line)
  "(INDEX . GROUPS) of the leader that has the groups LINE."
  (find-if (lambda (leader) (member (first line) (rest leader) :test #'eq)) (%leaders-of data)))

(defun %without-piece (data piece)
  (let ((from (member (first piece) data :test #'eq))) (append (ldiff data from) (nthcdr (length piece) from))))

(defun %with-in-piece (data piece code value)
  "DATA with VALUE in the first group CODE of PIECE."
  (substitute (cons code value) (assoc code piece) data :test #'eq :count 1))

(defun %leader-index-method (host entity line)
  (declare (ignore host))
  (let ((data (entity-handle-data entity)))
    (first (%leader-with-line data (%piece-of (%lines-of data) line "GetLeaderIndex")))))

(defun %leader-line-indexes (host entity leader)
  (declare (ignore host))
  (%wrap-com-point (mapcar #'first (%lines-of (%piece-of (%leaders-of (entity-handle-data entity)) leader "GetLeaderLineIndexes")))
                   :long))

(defun %points-of-line (data line)
  "The points of the groups LINE, and the landing."
  (append (loop for (code . value) in line when (eql code 10) collect (%3d value))
          (list (%3d (cdr (assoc 10 (rest (%leader-with-line data line))))))))

(defun %leader-line-vertices (host entity line)
  (declare (ignore host))
  (let ((data (entity-handle-data entity)))
    (%wrap-com-point (mapcan #'copy-list (%points-of-line data (%piece-of (%lines-of data) line "GetLeaderLineVertices"))))))

(defun %leader-vertex-count (host entity line)
  (declare (ignore host))
  (let ((data (entity-handle-data entity))) (length (%points-of-line data (%piece-of (%lines-of data) line "GetVertexCount")))))

(defun %dogleg-direction (host entity leader)
  (declare (ignore host))
  (%wrap-com-point (copy-list (%3d (cdr (assoc 11 (%piece-of (%leaders-of (entity-handle-data entity)) leader
                                                             "GetDoglegDirection")))))))

(defun %landing-direction (data direction)
  "DIRECTION for a landing of the multileader of DATA: on AutoCAD in its plane, and not nothing."
  (unless (%bricscad-p)
    (let ((normal (%vunit (%3d (%part-group data :context 11 '(0 0 1))))))
      (setf direction (%v- direction (%v* (%dot-product direction normal) normal)))
      (when (< (%vlen direction) 1d-9) (%invalid-argument "SetDoglegDirection" "direction"))))
  (if (< (%vlen direction) 1d-12) direction (%vunit direction)))

(defun %set-dogleg-direction (host entity leader direction)
  "The landing goes to the side of the text that DIRECTION asks for."
  (declare (ignore host))
  (let* ((data (entity-handle-data entity)) (piece (%piece-of (%leaders-of data) leader "SetDoglegDirection"))
         (direction (%landing-direction data (%3d (%unwrap-com-point direction "SetDoglegDirection"))))
         (near (nth-value 1 (%leader-text-near data direction))) (length (%landing-length data)))
    (%change-entity entity (%with-in-piece (%with-in-piece data piece 11 direction) piece 10
                                           (%v- near (%v* length direction))))))

(defun %set-leader-line (data line points)
  "DATA with the line of the groups LINE through POINTS, the last one the landing."
  (let* ((landing (car (last points))) (leader (rest (%leader-with-line data line)))
         (data (%with-in-piece data leader 10 landing))
         (from (member (first line) data :test #'eq)))
    (%with-laid-out-text
     (append (ldiff data from) (list (first line)) (mapcar (lambda (point) (cons 10 (copy-list point))) (butlast points))
             (remove 10 (subseq from 1 (length line)) :key #'car) (nthcdr (length line) from)))))

(defun %set-leader-line-vertices (host entity line points)
  (declare (ignore host))
  (let* ((data (entity-handle-data entity)) (piece (%piece-of (%lines-of data) line "SetLeaderLineVertices")))
    (%change-entity entity (%set-leader-line data piece (%points-argument points "SetLeaderLineVertices" :minimum 1)))))

(defun %with-new-line (data leader points)
  "(values DATA INDEX) with a line through POINTS, without the landing, in the leader of the groups LEADER."
  (let* ((index (1+ (reduce #'max (mapcar #'first (%lines-of data)) :initial-value -1)))
         ;; after the last line, or after the length of the landing
         (place (1+ (position (or (find 305 leader :key #'car :from-end t) (assoc 40 leader)) data :test #'eq))))
    (values (append (subseq data 0 place)
                    (list (cons 304 "LEADER_LINE{"))
                    (mapcar (lambda (point) (cons 10 (copy-list point))) points)
                    (%line-look index 1 (%part-group data :entity 91 -1056964608) -2)
                    (list (cons 305 "}"))
                    (nthcdr place data))
            index)))

(defun %with-new-leader (data there landing direction)
  "(values DATA INDEX) with a leader without lines after the last one; THERE is its group 290."
  (let* ((leaders (%leaders-of data)) (index (1+ (reduce #'max (mapcar #'first leaders))))
         (place (1+ (position (car (last (car (last leaders)))) data :test #'eq))))
    (values (append (subseq data 0 place)
                    (list (cons 302 "LEADER{") (cons 290 there) (cons 291 1) (cons 10 (copy-list landing))
                          (cons 11 (copy-list direction)) (cons 90 index)
                          (cons 40 (%num (%part-group data :leader 40 0.0d0))) (cons 271 0) (cons 303 "}"))
                    (nthcdr place data))
            index)))

(defun %add-leader-line (host entity leader points)
  "AddLeaderLine: the index of the new line. On AutoCAD it goes through all the POINTS to the landing, or, as the first
one of its leader, has the last of them for the landing. On BricsCAD the first point becomes the landing, and the line
has no others (probe-multileader-3.lsp)."
  (declare (ignore host))
  (let* ((data (entity-handle-data entity)) (piece (%piece-of (%leaders-of data) leader "AddLeaderLine"))
         (points (%points-argument points "AddLeaderLine" :minimum (if (%bricscad-p) 1 2)))
         (first-one (and (not (%bricscad-p)) (null (%lines-of piece)))))
    (multiple-value-bind (new index)
        (%with-new-line data piece (cond ((%bricscad-p) '()) (first-one (butlast points)) (t points)))
      (when first-one (setf new (%with-in-piece new piece 290 1)))
      (when (or first-one (%bricscad-p))
        (setf new (%with-in-piece new piece 10 (copy-list (if first-one (car (last points)) (first points))))))
      (%change-entity entity (if (%bricscad-p) (%with-laid-out-text new) new))
      index)))

(defun %with-text-at-leader (data index)
  "DATA with its text at the leader INDEX, and the landings of the others at the text, as AutoCAD does."
  (let ((alone data))
    (dolist (leader (%leaders-of data))
      (unless (eql (first leader) index) (setf alone (%without-piece alone (rest leader)))))
    (setf alone (%with-laid-out-text alone)
          data (%put-leader-parts data (list :context 10 (%part-group alone :context 10)) (list :context 12 (%part-group alone :context 12))))
    (dolist (leader (%leaders-of data) data)
      (unless (or (eql (first leader) index) (not (eql 1 (cdr (assoc 290 (rest leader))))))
        (let ((direction (%3d (cdr (assoc 11 (rest leader))))))
          (setf data (%with-in-piece data (rest leader) 10
                                     (%v- (nth-value 1 (%leader-text-near data direction))
                                          (%v* (%landing-length data) direction)))))))))

(defun %add-leader-line-ex (host entity points)
  "AddLeaderLineEx: the index of a new line, which begins at the first of POINTS, in the leader at that side of the text.
Without one, it is made: its landing is the last point, on BricsCAD the end of its horizontal piece at the text."
  (declare (ignore host))
  (let* ((data (entity-handle-data entity)) (points (%points-argument points "AddLeaderLineEx"))
         (along (%3d (%part-group data :context 13 '(1 0 0))))
         (middle (%v+ (%leader-text-near data along)
                      (%v* (/ (%text-measures data) 2) along)))
         (direction (if (minusp (%dot-product (%v- (first points) middle) along)) along (%v* -1 along)))
         (leader (find-if (lambda (leader)
                            (and (%lines-of (rest leader))
                                 (plusp (%dot-product (%3d (cdr (assoc 11 (rest leader)))) direction))))
                          (%leaders-of data)))
         (made nil))
    (unless leader
      (let ((landing (if (%bricscad-p)
                         (%v- (nth-value 1 (%leader-text-near data direction)) (%v* (%landing-length data) direction))
                         (car (last points)))))
        (setf data (%with-new-leader data 1 landing (%tidy direction)) leader (car (last (%leaders-of data)))
              made leader)))
    (multiple-value-bind (new index) (%with-new-line data (rest leader) (butlast points))
      (%change-entity entity (if (and made (not (%bricscad-p))) (%with-text-at-leader new (first made)) new))
      index)))

(defun %add-empty-leader (host entity)
  "AddLeader: AutoCAD makes a leader without lines, BricsCAD changes nothing."
  (declare (ignore host))
  (let ((data (entity-handle-data entity)))
    (if (or (%bricscad-p) (null (%leaders-of data)))
        (length (%leaders-of data))
        (multiple-value-bind (new index) (%with-new-leader data 0 '(0.0d0 0.0d0 0.0d0) '(1.0d0 0.0d0 0.0d0))
          (%change-entity entity new)
          index))))

(defun %without-leader (data leader)
  "DATA without the leader of the groups LEADER; the text goes to the first one left."
  (let ((new (%without-piece data leader)))
    (if (eql 1 (%part-group new :leader 290)) (%with-laid-out-text new) new)))

(defun %remove-leader (host entity leader)
  (declare (ignore host))
  (let ((data (entity-handle-data entity)))
    (%change-entity entity (%without-leader data (%piece-of (%leaders-of data) leader "RemoveLeader")))))

(defun %remove-leader-line (host entity line)
  "RemoveLeaderLine: a leader goes with its last line."
  (declare (ignore host))
  ;; a line that is not there is no error, but of a number below 0 on AutoCAD
  (let ((index (%com-plain line)))
    (when (and (integerp index) (or (%bricscad-p) (<= 0 index)) (null (assoc index (%lines-of (entity-handle-data entity)))))
      (return-from %remove-leader-line nil)))
  (let* ((data (entity-handle-data entity)) (piece (%piece-of (%lines-of data) line "RemoveLeaderLine"))
         (leader (rest (%leader-with-line data piece))))
    (%change-entity entity (if (rest (%lines-of leader)) (%without-piece data piece) (%without-leader data leader)))))
