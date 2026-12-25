;;;; multileaders.lisp -- MULTILEADER: what makes one, where its text goes, what it is made of.
;;;;
;;;; Its groups have parts: those of the entity, CONTEXT_DATA{ ... } with the sizes and the text, in it LEADER{ ... } for
;;;; each landing, and in that LEADER_LINE{ ... } for each line. A code means another thing in each. Measured on BricsCAD
;;;; V26 (macOS): probes/sunset/probe-multileader.lsp and -2.lsp. Not measured on AutoCAD.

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

(defun %last-line (text)
  (let ((at (search "\\P" text :from-end t))) (if at (subseq text (+ 2 at)) text)))

(defun %text-measures (data)
  "(values WIDTH HEIGHT LAST-HEIGHT) of the text of the MULTILEADER DATA; the last is that of its last line."
  (let* ((text (%com-string (%part-group data :context 304 ""))) (height (%num (%part-group data :context 41 1.0d0)))
         (box (%num (%part-group data :context 43 0.0d0))))
    (multiple-value-bind (width tall) (%mtext-extents text height box)
      (values (or width 0.0d0) (or tall height)
              (or (nth-value 1 (%mtext-extents (%last-line text) height)) height)))))

(defun %landing-length (data)
  "The length of the horizontal piece between the line and the text."
  (if (and (eql 1 (%part-group data :entity 291 1)) (eql 1 (%part-group data :entity 290 1)))
      (%num (%part-group data :leader 40 0.0d0))
      0.0d0))

(defun %attachment-drop (type height first last)
  "How far the landing is below the top of a text HEIGHT high, FIRST and LAST the heights of these lines, by the TYPE of
its attachment. Measured for 1, the middle of the first line; the others are from the documentation."
  (case type
    (0 0.0d0)
    (1 (/ first 2))
    (2 (/ height 2))
    (3 (- height (/ last 2)))
    ((6 7) first)
    (t height)))

(defun %with-laid-out-text (data)
  "The MULTILEADER DATA with its text at the end of the landing. BricsCAD takes the last line for the first one, and
then moves the landing to the middle of the first."
  (let* ((text (%com-string (%part-group data :context 304 ""))) (empty (string= text ""))
         (landing (%3d (%part-group data :leader 10 '(0 0 0)))) (direction (%3d (%part-group data :leader 11 '(1 0 0))))
         (along (%3d (%part-group data :context 13 '(1 0 0))))
         (up (%up-from (%part-group data :context 11 '(0 0 1)) along))
         (rightward (>= (%dot-product direction along) 0)) (gap (%num (%part-group data :context 145 0.0d0)))
         (height (%num (%part-group data :context 41 1.0d0)))
         (end (%v+ landing (%v* (%landing-length data) direction)))
         (near (%v+ end (%v* gap direction))) (column (mod (1- (%part-group data :context 171 1)) 3)))
    (if empty
        (let ((at (%v+ near (%v* (if (or rightward (not (%bricscad-p))) (/ height 2) height) up))))
          (%put-leader-parts data (list :context 10 at) (list :context 12 (copy-list at))))
        (multiple-value-bind (width tall last) (%text-measures data)
          (let* ((lines (search "\\P" text)) (type (%part-group data :entity (if rightward 173 95) 1))
                 (first (cond ((and (%bricscad-p) (or rightward (not lines))) last) (t height)))
                 (drop (%attachment-drop type tall first last))
                 (left (if rightward near (%v- near (%v* width along))))
                 (top (%v+ left (%v* drop up))))
            (when (and lines rightward (%bricscad-p) (eql type 1))
              (setf data (%put-leader-part data :leader 10 (%v+ landing (%v* (/ (- last height) 2) up)))))
            (%put-leader-parts data
                        (list :context 12 (%v+ top (%v* (* width (/ column 2)) along)))
                        (list :context 10 (%v+ (%v- left (%v* gap along))
                                               (%v* (if (eql type 1) (- drop (/ (if (%bricscad-p) last height) 2)) 0) up)))))))))

(defun %with-landing-at-text (data)
  "The MULTILEADER DATA after ENTMOD: the landing follows the text."
  (let* ((text (%com-string (%part-group data :context 304 ""))) (leader (%row data :leader 10)))
    (if (or (string= text "") (null leader) (not (eql 1 (%part-group data :entity 173 1))))
        data
        (multiple-value-bind (width tall last) (%text-measures data)
          (declare (ignore tall))
          (let* ((along (%3d (%part-group data :context 13 '(1 0 0))))
                 (up (%up-from (%part-group data :context 11 '(0 0 1)) along))
                 (direction (%3d (%part-group data :leader 11 '(1 0 0)))) (rightward (>= (%dot-product direction along) 0))
                 (column (mod (1- (%part-group data :context 171 1)) 3))
                 (left (%v- (%3d (%part-group data :context 12 '(0 0 0))) (%v* (* width (/ column 2)) along)))
                 (near (if rightward left (%v+ left (%v* width along))))
                 (first (if (search "\\P" text) (%num (%part-group data :context 41 1.0d0)) last)))
            (%put-leader-part data :leader 10
                       (%v- near (%v+ (%v* (+ (%num (%part-group data :context 145 0.0d0)) (%landing-length data)) direction)
                                      (%v* (/ first 2) up)))))))))

(defun %times-in-size (data ratio)
  "The sizes of the MULTILEADER DATA, or of its context, RATIO times as large, and its text at the end of the landing."
  (%with-laid-out-text
   (%map-parts (lambda (section code value)
                 (and (or (and (eq section :context) (member code '(40 41 43 140 145)))
                          (and (eq section :leader) (eql code 40)))
                      (realp value)
                      (* ratio (%num value))))
               data)))

(defun %with-leader-text (data text)
  "The MULTILEADER DATA with TEXT, a Lisp string."
  (setf data (%put-leader-part data :context 304 text))
  (unless (string= text "")
    (let ((style (%part-group data :entity 343)) (justified (eql 3 (%part-group data :context 171))))
      (when style (setf data (%put-leader-part data :context 340 style :before 12)))
      (setf data (%own-value (%put-leader-part data :context 141 1.5d0)
                             (logior #x40400 (if justified (getf *own-values* :justified) 0))))
      (when justified (setf data (%put-leader-part data :entity 175 2)))))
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

(defun %multileader-groups (host points text &key command)
  "The groups of a MULTILEADER of the current style through POINTS, the arrowhead first and the landing last, with TEXT.
COMMAND: as MLEADER makes it, not AddMLeader."
  (let* ((handle (%leader-style-handle host (or (%sysvar-value host "CMLEADERSTYLE" nil) "Standard")))
         (object (and handle (cador-find-entity-by-handle host handle))) (style (and object (entity-handle-data object)))
         (landing (car (last points))) (run (- (first landing) (first (car (last points 2)))))
         (rightward (>= run 0)) (justified (<= run 0))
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
             (text-scale (if (and current command) 1 scale)) (landing-scale (if (and current (not command)) 1 scale))
             (arrow (real 44 4.0d0)) (height (real 45 4.0d0)) (gap (real 42 2.0d0)) (dog (real 43 8.0d0))
             (data
               (append
                (%entity-head host "MULTILEADER" "AcDbMLeader")
                (list (cons 270 2) (cons 300 "CONTEXT_DATA{") (cons 40 scale) (cons 10 (copy-list none))
                      (cons 41 (* text-scale height)) (cons 140 (* scale arrow)) (cons 145 (* scale gap))
                      (cons 174 (own 174 1)) (cons 175 (own 178 1)) (cons 176 (if justified 2 0)) (cons 177 0)
                      (cons 290 1) (cons 304 "") (cons 11 (list 0.0d0 0.0d0 1.0d0)) (cons 12 (copy-list none))
                      (cons 13 (list 1.0d0 0.0d0 0.0d0)) (cons 42 0.0d0) (cons 43 0.0d0) (cons 44 0.0d0) (cons 45 1.0d0)
                      (cons 170 1) (cons 90 (own 93 -1056964608)) (cons 171 (if justified 3 1))
                      (cons 172 (if command 1 5)) (cons 91 (if command -939524096 -1073741824)) (cons 141 0.0d0)
                      (cons 92 (if command 0 16777216)) (cons 291 0) (cons 292 0) (cons 173 0) (cons 293 0)
                      (cons 142 0.0d0) (cons 143 0.0d0) (cons 294 0) (cons 295 0) (cons 296 0)
                      (cons 110 (copy-list none)) (cons 111 (list 1.0d0 0.0d0 0.0d0)) (cons 112 (list 0.0d0 1.0d0 0.0d0))
                      (cons 297 0) (cons 302 "LEADER{") (cons 290 1) (cons 291 1) (cons 10 (copy-list landing))
                      (cons 11 (list (if rightward 1.0d0 -1.0d0) 0.0d0 0.0d0)) (cons 90 0) (cons 40 (* landing-scale dog))
                      (cons 304 "LEADER_LINE{"))
                (loop for point in (butlast points) collect (cons 10 (copy-list point)))
                (list (cons 91 0) (cons 170 (own 173 1)) (cons 92 (own 91 -1056964608)) (cons 171 (own 92 -2))
                      (cons 40 0.0d0) (cons 93 0) (cons 305 "}") (cons 271 (own 271 0)) (cons 303 "}")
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
        (setf data (%with-leader-text data text))
        (if command (%own-value data (getf *own-values* :justified)) data)))))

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
                         (10 (setf (second chain) (%3d (%row-value row))))
                         (11 (setf (third chain) (%3d (%row-value row))))))
              (:line (let ((points (or (assoc line (cdddr chain))
                                       (let ((new (list line))) (setf (cdddr chain) (append (cdddr chain) (list new))) new))))
                       (when (eql 10 (%row-code row))
                         (setf (cdr points) (append (cdr points) (list (%3d (%row-value row)))))))))))))
    (loop for (nil landing direction . lines) in (reverse chains)
          when landing collect (list* landing (or direction '(1.0d0 0.0d0 0.0d0)) (mapcar #'cdr lines)))))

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

(defun %multileader-parts (host data)
  "The groups of the entities that the MULTILEADER DATA shows, in the order of EXPLODE. SPEC-UNCERTAIN: a curved line
through more than two points is straight here."
  (let* ((text (%com-string (%part-group data :context 304 ""))) (box (%leader-text-box data))
         (gap (%num (%part-group data :context 145 0.0d0))) (size (%num (%part-group data :context 140 0.0d0)))
         (type (%part-group data :entity 170 1)) (length (%landing-length data)) (arrowhead (%leader-arrowhead host data))
         (normal (%3d (%part-group data :context 11 '(0 0 1)))) (parts '()))
    (flet ((add (groups) (push groups parts))
           (add-all (lists) (dolist (groups lists) (push groups parts))))
      (when box
        (multiple-value-bind (width height) (%text-measures data)
          (add (list (cons 0 "MTEXT") (cons 100 "AcDbMText") (cons 10 (%3d (%part-group data :context 12)))
                     (cons 40 (%num (%part-group data :context 41))) (cons 41 (%num (%part-group data :context 43 0.0d0)))
                     (cons 46 0.0d0) (cons 71 (%part-group data :context 171 1)) (cons 72 (%part-group data :context 172 5))
                     (cons 1 text)
                     (cons 7 (or (%record-name-of-handle host :style (%part-group data :context 340)) "Standard"))
                     (cons 210 (copy-list normal)) (cons 11 (%3d (%part-group data :context 13 '(1 0 0))))
                     (cons 42 width) (cons 43 height) (cons 50 0.0d0)
                     (cons 73 (%part-group data :context 170 1)) (cons 44 (%num (%part-group data :context 45 1.0d0))))))
        (when (eql 1 (%part-group data :entity 292))
          (let ((run (%run-of-leader (%wider-box box gap) '(62 . 0))))
            (add-all (cons (%put-group (first run) 70 1) (rest run))))))
      (unless (eql type 0)
        (loop for (landing direction . lines) in (%leader-chains data)
              for end = (%v+ landing (%v* length direction))
              do (dolist (line lines)
                   (when line
                     (let* ((curved (eql type 2)) (points (append line (list (if curved end landing)))) (tip (first points))
                            (way (%v- (second points) tip)) (reach (%vlen way)))
                       ;; an arrowhead that takes more than half of the first piece is left out
                       (when (and (plusp size) (plusp reach) (<= (* 2 size) reach) (string-not-equal arrowhead "_None"))
                         (let* ((way (%v* (/ reach) way)) (base (%v+ tip (%v* size way))))
                           (add (%arrowhead-groups arrowhead tip way size normal))
                           (unless (member arrowhead *flat-arrowheads* :test #'string-equal)
                             (setf points (cons base (rest points))))))
                       (if (and curved (null (cddr points)))
                           (let* ((from (first points)) (third (/ (%vlen (%v- end from)) 3)))
                             (add (list* (cons 0 "SPLINE") (cons 6 "ByBlock") (cons 370 -2) (cons 100 "AcDbSpline")
                                         (cons 210 (copy-list normal)) (cons 70 8) (cons 71 3) (cons 72 8) (cons 73 4)
                                         (cons 74 0) (cons 42 0.0d0) (cons 43 0.0d0)
                                         (append (loop for knot in (list 0 0 0 0 1 1 1 1)
                                                       collect (cons 40 (* 3.0d0 third knot)))
                                                 (loop for point in (list from (%v+ from (%v* 1/3 (%v- end from)))
                                                                          (%v- end (%v* third direction)) end)
                                                       collect (cons 10 (mapcar #'%num point)))))))
                           (add-all (%run-of-leader points))))))
                 (when (and (plusp length) (/= 2 type))
                   (add-all (%run-of-leader (list landing end)))))))
    (nreverse parts)))

(defun %multileader-points (data)
  "The points of the bounding box of the MULTILEADER DATA: the gap at the sides of its text is in it."
  (append (loop for (landing direction . lines) in (%leader-chains data)
                append (list* landing (%v+ landing (%v* (%landing-length data) direction)) (apply #'append lines)))
          (let* ((gap (%num (%part-group data :context 145 0.0d0))) (at (%part-group data :context 12))
                 (box (or (%leader-text-box data) (and at (make-list 4 :initial-element (%3d at))))))
            (cond ((null box) '())
                  ((%leader-text-box data) (%wider-box box gap (if (eql 1 (%part-group data :entity 292)) gap 0.0d0)))
                  (t (let ((along (%v* gap (%3d (%part-group data :context 13 '(1 0 0))))))
                       (list (%v+ (first box) along) (%v- (first box) along))))))))

(defun %multileader-outline (host data)
  "The lines and the box of the text of the MULTILEADER DATA, as segments seen from above."
  (declare (ignore host))
  (append (loop for (landing direction . lines) in (%leader-chains data)
                append (loop for line in lines append (%chain->segments (mapcar #'%xy (append line (list landing)))))
                append (%chain->segments (mapcar #'%xy (list landing (%v+ landing (%v* (%landing-length data) direction))))))
          (let ((box (%leader-text-box data)))
            (and box (%chain->segments (mapcar #'%xy (append box (list (first box)))))))))

(defun %multileader-meets-rect-p (host entity rect)
  "Crossing selection: a line of the MULTILEADER ENTITY meets RECT, or RECT is in its text."
  (let* ((data (entity-handle-data entity)) (box (%leader-text-box data)))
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
  "The text stays readable, in the mirrored place."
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

;;; --- The command MLEADER --------------------------------------------------------------------------------------------

(defun %cmd-mleader (host tokens)
  "MLEADER: the arrowhead, the landing, and one line of text; or the option leader Landing first."
  (let ((points '()) (landing-first nil) (text nil))
    (loop until (rest points)
          do (let ((token (first tokens)))
               (when (or (null tokens) (%note-input-end token)) (return-from %cmd-mleader tokens))
               (pop tokens)
               (cond ((%command-token-point token) (push (%command-token-point token) points))
                     ((equal token "") (return-from %cmd-mleader tokens))
                     ((%command-option-p token "l" "landing") (setf landing-first t))
                     ((%command-option-p token "h" "arrowhead") (setf landing-first nil))
                     (t (%note-refused-input "~A, an option of MLEADER that is not made" token)
                        (return-from %cmd-mleader '())))))
    (let ((token (first tokens)))
      (when (and tokens (or (%line-token token) (not (%note-input-end token))))
        (pop tokens)
        (setf text (%text-token token))))
    (when (and text (string/= text ""))
      (%command-entity host (%multileader-groups host (mapcar (lambda (point) (mapcar #'%num (%3d point)))
                                                              (if landing-first points (reverse points)))
                                                 text :command t)))
    tokens))

(define-cador-command "MLEADER" '%cmd-mleader)

;;; --- The properties -------------------------------------------------------------------------------------------------

(define-entity-property "TextString" (:multileader)
  :get (%al-string (%part-group data :context 304 ""))
  :put (let* ((new (%with-leader-text data (%string-value value name)))
              (shown (%shown-context (%annotation-contexts host data) (%current-annotation-scale host))))
         (when shown (%put-context host shown new))
         new))

(define-entity-property "StyleName" (:multileader)
  :get (%al-string (%leader-style-name host (%part-group data :entity 340))))

(define-entity-property "ScaleFactor" (:multileader)
  :get (%num (%part-group data :entity 45 1.0d0))
  :put (let* ((new (%real-value value name :above 0)) (old (%num (%part-group data :entity 45 1.0d0))))
         (%own-value (%put-leader-part (%times-in-size data (/ new old)) :entity 45 new) (getf *own-values* :scale))))

(define-entity-property "LeaderCount" (:multileader) :get (length (%leader-chains data)))
(define-entity-property "ContentType" (:multileader) :get (%part-group data :entity 172 2))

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

;; from the documentation of AutoCAD: BricsCAD V26 on macOS has none of these, but the ArrowheadSize it does not take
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
  :put (let ((length (%real-value value name :from 0)))
         (%with-laid-out-text
          (%own-value (%put-leader-size (%put-leader-part data :entity 41 length) :leader 40 length) #x80))))
(define-entity-property "TextWidth" (:multileader)
  :get (%num (%part-group data :context 43 0.0d0))
  :put (%with-laid-out-text (%put-leader-part data :context 43 (%real-value value name :from 0))))

(defun %put-leader-flag (data code bits value)
  (%own-value (%put-leader-part data :entity code (if value 1 0)) bits))

(define-entity-property "Doglegged" (:multileader)
  :get (eql 1 (%part-group data :entity 291 1))
  :put (%with-laid-out-text (%put-leader-flag data 291 #x40 value)))
(define-entity-property "TextFrameDisplay" (:multileader)
  :get (eql 1 (%part-group data :entity 292 0))
  :put (%put-leader-flag data 292 #x20000 value))
(define-entity-property "TextBackgroundFill" (:multileader)
  :get (eql 1 (%part-group data :context 291 0))
  :put (%put-leader-part data :context 291 (if value 1 0)))
(define-entity-property "LeaderType" (:multileader)
  :get (%part-group data :entity 170 1)
  :put (%own-value (%put-leader-part data :entity 170 (%integer-value value name 0 2)) #x1))
(define-entity-property "TextJustify" (:multileader)
  :get (%part-group data :context 171 1)
  :put (%with-laid-out-text (%own-value (%put-leader-part data :context 171 (%integer-value value name 1 9)) #x4000)))
(define-entity-property "TextStyleName" (:multileader)
  :get (%al-string (or (%record-name-of-handle host :style (%part-group data :entity 343)) "Standard"))
  :put (let ((record (cador-find-table-record host :style (%string-value value name))))
         (unless record (%refuse-value name value))
         (%own-value (%put-leader-parts data (list :entity 343 (symbol-table-record-id record))
                                 (list :context 340 (symbol-table-record-id record)))
                     #x800)))
