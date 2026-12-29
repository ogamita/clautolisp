;;;; command-snaps.lisp -- the words of the object snaps in the input of COMMAND: _non, _end, _mid ... before a point,
;;;; _from with a base point and an offset, _m2p with two points, the filters .x, .xy ...
;;;; Measured: probes/sunset/probe-object-snaps.lsp.
;;;;
;;;; %WITHOUT-SNAP-WORDS puts the point that they mean in their place, before the command reads its tokens.

(in-package #:clautolisp.cador)

(defparameter *snap-words*
  '(("ENDPOINT" . :end) ("MIDPOINT" . :mid) ("CENTER" . :cen) ("GCENTER" . :gcen) ("NODE" . :nod) ("QUADRANT" . :qua)
    ("INTERSECTION" . :int) ("INSERTION" . :ins) ("PERPENDICULAR" . :per) ("TANGENT" . :tan) ("NEAREST" . :nea)
    ("NONE" . :non) ("APPINT" . :int) ("APPARENT" . :int) ("EXTENSION" . :other) ("PARALLEL" . :other) ("QUICK" . :other))
  "The object snaps; at least three letters of a word are given.")

(defparameter *commands-with-names*
  '("INSERT" "-INSERT" "MINSERT" "BLOCK" "-BLOCK" "-BEDIT" "WBLOCK" "-WBLOCK" "VIEW" "-VIEW" "TEXT" "-TEXT" "DTEXT" "MTEXT" "-MTEXT"
    "ATTDEF" "-ATTDEF" "SHAPE" "INSERTALIGNED" "-XREF" "-ATTACH" "-PDFATTACH" "-IMAGE" "-LAYER" "LAYER" "LEADER" "QLEADER" "MLEADER" "TOLERANCE" "-TABLE" "-HYPERLINK")
  "The commands that read a name or a text: only a word after a _ is a snap there.")

(defparameter *commands-without-snaps*
  '("UNDO" "OSNAP" "-OSNAP" "-3DOSNAP" "-VIEW" "VIEW" "JUSTIFYTEXT" "SETVAR" "-LAYER" "LAYER" "LAYERSTATE" "-STYLE" "STYLE" "-LINETYPE"
    "LINETYPE" "-GROUP" "GROUP" "-PURGE" "PURGE" "-RENAME" "RENAME" "-DIMSTYLE" "DIMSTYLE" "-UNITS" "UNITS" "-COLOR" "COLOR"
    "-OVERKILL" "-ATTEDIT" "-ATTEXT" "ATTEXT" "-SCALELISTEDIT" "-LAYOUT" "LAYOUT" "-PLOT" "-EXPORT" "SAVEAS" "DXFOUT" "DXFIN" "SCRIPT")
  "The commands that ask for no point, or in which such a word is an option or a name.")

(defun %english-snap-p (token)
  "Whether TOKEN is the English word of a snap that the session's language calls otherwise."
  (let ((word (string-upcase token)))
    (and (<= 3 (length word))
         (some (lambda (row)
                 (and (third row)
                      (some (lambda (form) (eql (length word) (mismatch word form))) (first row))))
               (%words-of-command "-OSNAP")))))

(defun %international-snaps (token)
  "TOKEN with each of its words, separated by commas, that names a snap in the language of the session in the international
one, after a _: EXT is EXTremite under fr_FR. An English word that the language calls otherwise becomes empty."
  (format nil "~{~A~^,~}"
          (loop for word in (%split-string-on #\, token)
                for international = (if (< 2 (length word)) (%international-word word "-OSNAP") word)
                collect (if (and (eq international word) (%english-snap-p word)) "" international))))

(defun %snap-word (token name)
  "The snaps that TOKEN names to the command NAME, a list of keywords (:FROM and :BETWEEN too), or NIL."
  (when (and (stringp token) (<= 2 (length token)) (not (%numeric-token-p token))
             (not (member name *commands-without-snaps* :test #'string-equal)))
    (when (and *command-in-words* (not (member name *commands-with-names* :test #'string-equal)))
      (setf token (%international-snaps token)))
    (let ((plain (string-upcase (string-left-trim "_" token))) (marked (char= #\_ (char token 0))))
      (when (or marked (not (member name *commands-with-names* :test #'string-equal)))
        (cond
          ((string= plain "FROM") '(:from))
          ((member plain '("M2P" "MTP") :test #'string=) '(:between))
          (t (let ((modes (loop for word in (%split-string-on #\, plain)
                                for word1 = (string-left-trim "_" word)
                                for row = (and (<= 3 (length word1))
                                               (find word1 *snap-words* :key #'car
                                                                        :test (lambda (word known) (eql 0 (search word known)))))
                                collect (cdr row))))
               (and modes (notany #'null modes)
                    ;; the name of a command
                    (string/= plain "INSERT")
                    modes))))))))

(defun %snap-is-option-p (token name before)
  "Whether TOKEN, after the token BEFORE, is an option of the command NAME though it is a snap elsewhere. Where a point can
be given both products take a snap first: _cen and _center in ARC, _mid in TEXT. After Justify AutoCAD asks for a word."
  (and (stringp token)
       (let ((word (string-left-trim "_" token)))
         (flet ((command-p (&rest names) (member name names :test #'string-equal))
                (word-p (&rest options)
                  (and (<= 3 (length word))
                       (some (lambda (option) (eql 0 (search word option :test #'char-equal))) options)))
                (after-word-p ()
                  (and (stringp before) (find-if #'alpha-char-p before) (not (%token-coordinates before)))))
           (cond ((command-p "LENGTHEN") (and (or (null before) (after-word-p)) (word-p "PERCENT")))
                 ;; its word Center, unless a point is asked for
                 ((command-p "DIM" "DIM1")
                  (and (word-p "CENTER")
                       (not (if (stringp before)
                                (or (after-word-p) (%token-coordinates before))
                                (numberp (ignore-errors (first before)))))))
                 ;; the answers of their options
                 ((command-p "TRIM" "EXTEND" "BLEND" "LEADER" "QLEADER" "MLEADER")
                  (and (after-word-p) (word-p "NONE" "QUICK" "TANGENT")))
                 ((command-p "TEXT" "-TEXT" "DTEXT" "ATTDEF" "-ATTDEF" "MTEXT" "-MTEXT")
                  (and (stringp before) (word-p "CENTER" "MIDDLE")
                       (let ((before (string-left-trim "_" before)))
                         (and (plusp (length before)) (eql 0 (search before "JUSTIFY" :test #'char-equal))))
                       (progn (%report-drawing-option "a justification that begins like an object snap"
                                                      "it is the justification" "it is the object snap")
                              (not (%command-bricscad-p))))))))))

(defun %coordinate-filter (token)
  "The axes of a filter such as .xy, a list of 0, 1 and 2, or NIL."
  (when (stringp token)
    (let ((word (string-left-trim "_" token)))
      (and (<= 2 (length word) 3) (char= #\. (char word 0))
           (let ((axes (map 'list (lambda (letter) (position letter "xyz" :test #'char-equal)) (subseq word 1))))
             (and (notany #'null axes) axes))))))

;;; --- The points of an object --------------------------------------------------------------------------------------------

(defun %snap-aperture (host)
  "How far from the point an object can be: 10 pixels of a window of some 500."
  (multiple-value-bind (centre height) (%view host)
    (declare (ignore centre))
    (/ (* height (max 1 (%num (%sysvar-value host "APERTURE" 10)))) 500)))

(defun %snap-curve (host entity)
  "The curve model of ENTITY, one of the drawing or what an insert shows, or NIL."
  (if (eq :polyline (entity-handle-kind entity))
      (%curve-of host entity)
      (clautolisp.autolisp-host:parse-curve-dxf (entity-handle-data entity))))

(defun %snap-pieces (host entity)
  "The curves of ENTITY, each side of a polyline one of its own: (START MIDDLE END), in the world; with a thickness, those at its
other side and the lines between, too."
  (let* ((pieces (%plain-snap-pieces host entity)) (data (entity-handle-data entity)) (thickness (%num (%group data 39 0))))
    (if (or (zerop thickness) (not (member (entity-handle-kind entity) '(:line :circle :arc :lwpolyline :polyline))))
        pieces
        (let ((up (%v* thickness (%vunit (%3d (%group data 210 '(0 0 1)))))))
          (append pieces
                  (loop for piece in pieces collect (loop for point in piece collect (%v+ point up)))
                  (loop for point in (remove-duplicates (loop for (from nil to) in pieces collect from collect to) :test #'equal)
                        collect (list point (%v+ point (%v* 0.5d0 up)) (%v+ point up))))))))

(defun %plain-snap-pieces (host entity)
  (let ((curve (ignore-errors (%snap-curve host entity)))
        (axes (and (member (entity-handle-kind entity) '(:arc :lwpolyline :polyline))
                   (%plane-axes (%vunit (%3d (%group (entity-handle-data entity) 210 '(0 0 1))))))))
    (when curve
      (flet ((there (point) (if axes (%plane->world axes (%3d point)) (%3d point))))
        (flet ((at (param) (there (clautolisp.autolisp-host:curve-point-at-param curve param))))
          (case (entity-handle-kind entity)
            ((:xline :ray) nil)
            ((:lwpolyline :polyline :leader)
             (loop for param from 0 below (floor (+ (clautolisp.autolisp-host:curve-end-param curve) 1d-9))
                   collect (list (at param) (at (+ param 0.5d0)) (at (1+ param)))))
            (t (list (list (at (clautolisp.autolisp-host:curve-start-param curve))
                           (there (clautolisp.autolisp-host:curve-point-at-dist
                                   curve (/ (clautolisp.autolisp-host:curve-length curve) 2)))
                           (at (clautolisp.autolisp-host:curve-end-param curve)))))))))))

(defvar *sight* '(0.0d0 0.0d0 1.0d0) "The direction of the view while an object snap looks for its point.")

(defun %apart (one other)
  "How far ONE point is from the OTHER as the view shows them."
  (let ((way (%v- (%3d one) (%3d other)))) (%vlen (%v- way (%v* (%dot-product way *sight*) *sight*)))))

(defun %distance-to-piece (point piece)
  "How near POINT is to the PIECE, taken for the arc through its three points or for a chord."
  (destructuring-bind (a m b) piece
    (flet ((to (from to) (nth-value 1 (%nearest-part (%line-redge from to) (%3d point) *sight*))))
      (min (to a m) (to m b)))))

(defun %nearest-of (point points)
  "The one of POINTS that is nearest to POINT, as the view shows them; the first of those that look the same."
  (let ((best nil) (least nil))
    (dolist (one points best)
      (let ((distance (%apart one point)))
        (when (or (null least) (< distance (- least 1d-10))) (setf best one least distance))))))

(defun %perpendicular-point (host entity from point tangent)
  "The point of ENTITY where the line from FROM meets it at a right angle, or touches it when TANGENT; that near POINT."
  (let ((kind (entity-handle-kind entity)) (data (entity-handle-data entity)))
    (case kind
      ((:circle :arc)
       ;; in the plane of the circle, wherever FROM is: AutoCAD 2022, BricsCAD V25 and V27
       (let* ((axis (%vunit (%3d (%group data 210 '(0 0 1))))) (centre (%plane->world (%plane-axes axis) (%3d (%group data 10))))
              (radius (%num (%group data 40))) (out (%v- from centre)) (way (%v- out (%v* (%dot-product out axis) axis)))
              (distance (%vlen way)))
         (cond ((< distance 1d-12) nil)
               ((not tangent)
                (%nearest-of point (list (%v+ centre (%v* (/ radius distance) way)) (%v- centre (%v* (/ radius distance) way)))))
               ((< distance radius) nil)
               (t (let* ((x (%vunit way)) (y (%cross-product axis x)) (turn (acos (/ radius distance))))
                    (%nearest-of point (loop for side in '(1 -1)
                                             collect (%v+ centre (%v+ (%v* (* radius (cos turn)) x)
                                                                      (%v* (* side radius (sin turn)) y))))))))))
      (t (unless tangent
           (let ((curve (ignore-errors (%snap-curve host entity)))
                 (piece (%nearest-piece point (%snap-pieces host entity))))
             (cond ((and piece (member kind '(:line :lwpolyline :polyline)))
                    (destructuring-bind (a m b) piece
                      (declare (ignore m))
                      (let* ((way (%v- b a)) (size (%dot-product way way)))
                        (and (plusp size) (%v+ a (%v* (/ (%dot-product way (%v- from a)) size) way))))))
                   (curve (%3d (clautolisp.autolisp-host:curve-closest-point curve from))))))))))

(defun %nearest-piece (point pieces)
  (let ((best nil) (least nil))
    (dolist (piece pieces best)
      (let ((distance (%distance-to-piece point piece)))
        (when (or (null least) (< distance least)) (setf best piece least distance))))))

(defun %snap-points (host entity mode point from)
  "The points of ENTITY that the snap MODE gives near POINT, in the world."
  (let ((kind (entity-handle-kind entity)) (data (entity-handle-data entity)))
    (flet ((piece () (%nearest-piece point (%snap-pieces host entity)))
           (in-world (point) (%plane->world (%plane-axes (%vunit (%3d (%group data 210 '(0 0 1))))) (%3d point))))
      (case mode
        (:end (unless (member kind '(:circle :ellipse :xline))
                (let ((piece (piece))) (if piece (list (first piece) (third piece))
                                           (and (eq kind :ray) (list (%3d (%group data 10))))))))
        (:mid (unless (eq kind :circle)
                ;; of the sides that are as near, as at a corner, and with a thickness of all those around, the nearest middle
                (let* ((pieces (%snap-pieces host entity)) (distances (loop for piece in pieces collect (%distance-to-piece point piece)))
                       (reach (cond ((null pieces) 0) ((zerop (%num (%group data 39 0))) (+ 1d-9 (reduce #'min distances))) (t (%snap-aperture host)))))
                  (loop for piece in pieces for distance in distances when (<= distance reach) collect (second piece)))))
        (:cen (case kind
                ((:circle :arc) (list (in-world (%group data 10))))
                (:ellipse (list (%3d (%group data 10))))
                (:lwpolyline (%arc-side-centre data point))))
        (:nod (case kind (:point (list (%3d (%group data 10))))))
        (:ins (case kind
                ((:text :attrib :attdef)
                 (list (in-world (if (and (eql 0 (%group data 72 0)) (eql 0 (%group data (if (eq kind :text) 73 74) 0)))
                                     (%group data 10)
                                     (%group data 11)))))
                (:insert (list (in-world (%group data 10))))
                (:mtext (list (%3d (%group data 10))))))
        (:qua (case kind
                ((:circle :arc)
                 (let ((radius (%num (%group data 40))) (centre (%3d (%group data 10))))
                   (loop for (x y) in '((1 0) (0 1) (-1 0) (0 -1)) for angle in (list 0 (/ pi 2) pi (* 3/2 pi))
                         when (or (eq kind :circle)
                                  (<= (mod (- angle (%num (%group data 50))) (* 2 pi))
                                      (+ 1d-9 (mod (- (%num (%group data 51)) (%num (%group data 50))) (* 2 pi)))))
                           collect (in-world (%v+ centre (list (* radius x) (* radius y) 0.0d0))))))
                (:ellipse
                 (let* ((major (%3d (%group data 11))) (centre (%3d (%group data 10)))
                        (minor (%v* (%num (%group data 40)) (%cross-product (%vunit (%3d (%group data 210 '(0 0 1)))) major))))
                   (list (%v+ centre major) (%v- centre major) (%v+ centre minor) (%v- centre minor))))))
        (:nea (if (eq kind :point) (list (%3d (%group data 10))) (let ((curve (ignore-errors (%snap-curve host entity))))
                (cond ((funcall '%screen-place host) (list (funcall '%nearest-as-seen host entity point)))
                      (curve (list (%3d (clautolisp.autolisp-host:curve-closest-point curve point))))))))
        ((:per :tan)
         (and from (let ((at (%perpendicular-point host entity from point (eq mode :tan)))) (and at (list at)))))))))

(defun %arc-side-centre (data point)
  "The centre of the side of an LWPOLYLINE near POINT, when it is an arc."
  (let ((corners (%lwpolyline-corners data)) (best nil) (least nil))
    (loop for ((from nil nil bulge) . more) on corners
          for to = (or (first (first more)) (and (logtest 1 (%group data 70 0)) (first (first corners))))
          when (and to (/= 0 bulge))
            do (multiple-value-bind (centre radius) (%bulge-arc from to bulge)
                 (let ((distance (abs (- (%vlen (%v- (%xy point) (%xy centre))) radius))))
                   (when (or (null least) (< distance least)) (setf best centre least distance)))))
    (and best (list best))))

(defun %snap-objects (host point)
  "The objects near POINT, for an insert those that it shows, too."
  (let ((aperture (%snap-aperture host)) (near '()))
    (flet ((near-p (entity)
             (let ((distance (ignore-errors (%entity-point-distance host entity (%3d point)))))
               (and distance (<= distance aperture)))))
      (dolist (entity (%selectable-entities host) (nreverse near))
        (when (and (%in-active-space-p host entity) (not (funcall '%sheet-viewport-p entity)))
          (case (entity-handle-kind entity)
            (:insert (let ((found (remove-if-not #'near-p (ignore-errors (let ((*insert-parts* :curves)) (%insert-edges host entity))))))
                       (when (or found (near-p entity)) (setf near (append found (cons entity near))))))
            ((:mline) (when (near-p entity) (setf near (append (ignore-errors (%mline-lines entity)) near))))
            (t (when (near-p entity) (push entity near)))))))))

;;; What a dimension is tied to comes from here (dimension-associations.lisp).

(defvar *snapped-points* '()
  "What the object snaps in the input of the running command found: (POINT MODE ENTITY OTHER FROM), in the world.")

(defun %newer-p (entity other)
  "Whether ENTITY was made after OTHER; a line that an MLINE or an insert shows is no object by itself."
  (flet ((number (entity) (let ((id (entity-handle-id entity))) (and (stringp id) (parse-integer id :radix 16 :junk-allowed t)))))
    (let ((a (number entity)) (b (number other))) (and a b (> a b)))))

(defun %snapped-point (host point modes from)
  "The point that the snaps MODES give near POINT, both in the world, or NIL when nothing is there; and (MODE ENTITY OTHER),
OTHER for a crossing."
  (let ((aperture (%snap-aperture host)) (near (%snap-objects host point)) (points '()) (found '()) (*sight* (%view-way host)))
    (dolist (mode modes)
      (if (eq mode :int)
          (loop for (one . others) on near
                ;; the corners of a face are such points, those of a solid are not
                when (eq :3dface (entity-handle-kind one))
                  do (dolist (edge (%edges-to-snap one))
                       (when (<= (%apart (redge-from edge) point) aperture)
                         (push (redge-from edge) points)
                         (push (list (redge-from edge) mode one nil) found)))
                do (dolist (other others)
                     (dolist (at (ignore-errors (%snap-crossings host one other)))
                       (when (<= (%apart at point) aperture)
                         (push at points)
                         (push (list at mode one other) found)))))
          (dolist (entity near)
            (let ((there (ignore-errors (if (%with-sides-p entity)
                                          (%snap-points-of-sides host entity mode point from)
                                          (%snap-points host entity mode point from)))))
              (dolist (at there) (push (list at mode entity nil) found))
              (setf points (append there points))))))
    (let ((best (%nearest-of point points)))
      ;; of several ends at the same place, the one of the newest object
      (values best
              (when best
                (let ((what (rest (assoc best found :test #'eq))))
                  (dolist (one found what)
                    (destructuring-bind (at mode entity other) one
                      (when (and (null other) (null (third what)) (eq mode (first what))
                                 (< (%vlen (%v- at best)) 1d-9) (%newer-p entity (second what)))
                        (setf what (rest one)))))))))))

(defun %snap-crossings (host one other)
  "Where the curves ONE and OTHER meet; the corners of a polyline are such points too."
  (loop for (x y z) on (entity-intersect-with host one other 0) by #'cdddr collect (list x y z)))

(defun %shape-near (host point)
  "What is nearest to POINT, a line or a circle as FILLET has them, or NIL."
  (let ((best nil) (least nil))
    (dolist (entity (%snap-objects host point) best)
      (flet ((take (distance shape)
               (when (and shape (or (null least) (< distance least))) (setf best shape least distance))))
        (if (eq :circle (entity-handle-kind entity))
            (take (%entity-point-distance host entity (%xy point)) (%shape-of entity))
            (let ((piece (%nearest-piece point (%snap-pieces host entity))))
              (when (and piece (member (entity-handle-kind entity) '(:line :arc :lwpolyline :polyline))
                         ;; nothing touches what does not lie flat
                         (every (lambda (end) (< (abs (- (third (%3d end)) (third (%3d (first piece))))) 1d-9)) piece))
                (destructuring-bind (a m b) (mapcar #'%xy piece)
                  (let ((way (%v- b a)))
                    (take (%distance-to-piece point piece)
                          (if (< (%point-segment-distance m a b) (* 1d-9 (+ 1 (%vlen way))))
                              (list :line a (%vunit way))
                              (multiple-value-bind (centre radius) (%circumscribe a m b)
                                (and centre (list :circle (%xy centre) radius))))))))))))))

;;; --- The tokens ---------------------------------------------------------------------------------------------------------

(defun %coordinate-text (value)
  "VALUE with all its digits, as a token has them."
  (let ((*read-default-float-format* 'double-float)) (prin1-to-string (coerce value 'double-float))))

(defun %waits-for-point-p (tokens name)
  "Whether TOKENS, after a snap, are at most other ones and points: the rest of the point comes with the next call."
  (every (lambda (token) (or (%snap-word token name) (%coordinate-filter token)
                             (and (stringp token) (%token-coordinates token))))
         tokens))

(defun %without-snap-words (host name tokens)
  "(values NEW PLACES REFUSED): the TOKENS of the command NAME with a point for each snap and what it needs. PLACES has for
each of NEW the tokens from which it comes on, REFUSED a (PLACE . SNAP) for each snap that found nothing."
  (let* ((new '()) (places '()) (refused '()) (before nil)
         (frame (or *command-ucs* '((0.0d0 0.0d0 0.0d0) (1.0d0 0.0d0 0.0d0) (0.0d0 1.0d0 0.0d0))))
         ;; in the UCS, as all the points here
         (last (and *command-last-point*
                    (if *command-draws*
                        (%3d *command-last-point*)
                        (%move-point (%frame-inverse frame) (%3d *command-last-point*))))))
    (labels ((given (token from)
               ;; the point of TOKEN, an @ from FROM, without the notes that reading it for the command leaves
               (and (stringp token)
                    (let ((*command-points* nil) (*command-draws* t) (*command-last-point* from)
                          (*command-start-point* nil) (*command-run* nil))
                      (%command-token-point token))))
             (snap (modes point)
               ;; the point there, or NIL
               (let ((modes (remove :non modes)))
                 (if (or (null modes) (equal modes '(:other)))
                     point
                     (multiple-value-bind (at what)
                         (%snapped-point host (%move-point (%frame-motion frame) point) modes
                                         ;; the other point of a circle or an arc is no end of a line
                                         (and last (not (member name '("CIRCLE" "ARC") :test #'string-equal))
                                              (%move-point (%frame-motion frame) last)))
                       (cond (at (push (append (list (%3d at)) what (list (and last (%move-point (%frame-motion frame) last))))
                                       *snapped-points*)
                                 (%move-point (%frame-inverse frame) at))
                             ;; for the command to find
                             ((intersection modes '(:tan :per)) point))))))
             (read-point (tokens from)
               ;; (values KIND POINT REST): KIND is :POINT, :NOTHING where a snap found none, or NIL when TOKENS are no point
               (let* ((token (first tokens)) (modes (%snap-word token name)) (axes (%coordinate-filter token)))
                 (flet ((two (function)
                          (multiple-value-bind (kind a rest) (read-point (rest tokens) from)
                            (if (not (eq :point kind))
                                (values kind a rest)
                                (multiple-value-bind (kind b rest) (read-point rest a)
                                  (if (eq :point kind) (values kind (funcall function a b) rest) (values kind b rest)))))))
                   (cond
                     ((null tokens) nil)
                     ((equal modes '(:from))
                      (two (lambda (base point) (declare (ignore base)) point)))
                     ((equal modes '(:between)) (two (lambda (a b) (%v* 1/2 (%v+ a b)))))
                     (axes (two (lambda (a b) (loop for i below 3 collect (nth i (if (member i axes) a b))))))
                     ;; the last one counts
                     ((and modes (let ((next (%snap-word (second tokens) name))) (and next (not (intersection next '(:from :between))))))
                      (read-point (rest tokens) from))
                     (modes
                      (multiple-value-bind (kind point rest) (read-point (rest tokens) from)
                        (if (not (eq :point kind))
                            (values kind point rest)
                            (let ((at (snap modes point)))
                              (if at (values :point at rest) (values :nothing (first modes) rest))))))
                     (t (let ((point (given token from))) (and point (values :point point (rest tokens)))))))))
             (keep (token place) (push token new) (push place places)))
      (loop while tokens
            do (let* ((token (first tokens)) (axes (%coordinate-filter token))
                      (modes (and (not (%snap-is-option-p token name before)) (%snap-word token name))))
                 (if (not (or modes axes))
                     (let ((point (given token last)))
                       (when point (setf last point))
                       (keep token tokens)
                       (pop tokens))
                     (multiple-value-bind (kind point rest) (read-point tokens last)
                       (case kind
                         (:point
                          ;; none before a point: that one as it is given, an @ too
                          (keep (if (and (equal modes '(:non)) (given (second tokens) last))
                                    (second tokens)
                                    (format nil "~{~A~^,~}" (mapcar #'%coordinate-text point)))
                                tokens)
                          (setf last point tokens rest))
                         (:nothing (push (cons tokens point) refused) (setf tokens rest))
                         (t (if (%waits-for-point-p (rest tokens) name)
                                (setf tokens '())
                                (progn (keep token tokens) (pop tokens)))))))
                 (setf before token))))
    (values (nreverse new) (nreverse places) (nreverse refused))))

(defun %call-without-snap-words (host name tokens function)
  "Call FUNCTION with the TOKENS of the command NAME in which the snaps are points. What it leaves, in those that were given."
  (let ((*snapped-points* '()))
   (multiple-value-bind (new places refused) (%without-snap-words host name tokens)
    (let* ((left (length (funcall function new))) (count (length new))
           (rest (cond ((zerop left) '()) ((<= count left) tokens) (t (nth (- count left) places)))))
      (loop for (place . mode) in refused
            when (< (length rest) (length place))
              do (%command-notice host "~A: no such point near for the object snap ~(~A~)" name mode))
      rest))))

;;; --- OSNAP --------------------------------------------------------------------------------------------------------------

(defmethod host-international-snaps ((host cador) modes)
  (if (%command-in-words host "-OSNAP") (%international-snaps modes) modes))

(defmethod host-osnap ((host cador) point modes)
  (let* ((words (%split-string-on #\, modes))
         (modes (loop for word in words append (%snap-word (format nil "_~A" (string-left-trim "_. " word)) ""))))
    (cond ((member :non modes) point)
          (t (let* ((frame (%ucs-frame host)) (motion (%frame-motion frame))
                    (at (%snapped-point host (%move-point motion (%3d point)) modes (%3d (%last-point host)))))
               (and at (%move-point (%frame-inverse frame) at)))))))
