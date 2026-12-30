;;;; dimension-layout.lisp -- where the lines, the arrowheads and the text of a dimension are.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1:
;;;; probes/sunset/probe-dimension-points.lsp, -points-2.lsp, -points-3.lsp and -points-4.lsp.
;;;;
;;;; The two products draw the same picture, but not in the same order, and a line may go the
;;;; other way: the entities of the block are in the order of the product.

(in-package #:clautolisp.cador)

(defstruct (dimension-look (:conc-name look-))
  "What the block of a dimension draws: PARTS, in their order, each of them
  (:LINE P Q [:EXTENSION]), (:ARC CENTER RADIUS START STOP [:TEXT]) with the color of the text,
  (:ARROW TIP DIRECTION BLOCK SIDE), SIDE being the first corner of the filled one, or (:TEXT).
TEXT is centered at AT, along ANGLE; PLACE is where the entity says it is. POINTS are the
points of the definition, drawn on the layer Defpoints."
  (parts '()) (text "") (at (list 0.0d0 0.0d0 0.0d0)) (place nil) (angle 0.0d0) (points '()))

;;; --- Directions ----------------------------------------------------------------------------

(defun %flat (point) (list (first point) (second point)))

(defun %spatial (point &optional (z 0.0d0)) (list (first point) (second point) z))

(defun %direction (angle) (list (cos angle) (sin angle)))

(defun %left-of (direction) (list (- (second direction)) (first direction)))

(defun %angle-of (vector) (mod (atan (second vector) (first vector)) (* 2 pi)))

(defun %readable-angle (angle)
  "ANGLE, or the opposite one, so that a text is not upside down."
  (let ((a (mod angle pi))) (if (> a (+ (/ pi 2) 1d-9)) (+ a pi) a)))

(defun %along (point distance direction) (%v+ point (%v* distance direction)))

(defun %rightward (direction)
  "The way the hook of a horizontal text goes from a line in DIRECTION: 1 or -1."
  (if (< (first direction) -1d-9) -1 1))

;;; --- The settings a layout needs --------------------------------------------------------------

(defstruct (dimension-measures (:conc-name m-))
  "The sizes of a dimension that is drawn: ARROW, GAP, the WIDTH and the HEIGHT of the text; RISE, how much higher a
text over the line is than its gap wants."
  arrow gap width height (rise 0.0d0))

(defun %setting-on-p (host variable) (eql 1 (%dimension-setting host variable 0)))

(defun %measures (host text)
  (multiple-value-bind (width height) (%dimension-text-extents host text)
    (let ((inspection (funcall '%inspection-now)) (gap (%dimension-gap host)))
      (make-dimension-measures :arrow (%dimension-variable host "DIMASZ" 2.5d0) :gap gap
                               :width (if inspection (funcall '%inspected-width host inspection width height) width)
                               :height height
                               :rise (if (and inspection (funcall '%framed-p inspection)) gap 0.0d0)))))

(defun %over-line-p (host)
  "True when DIMTAD puts the text over its line, and not in it."
  (not (or (eql 0 (%dimension-setting host "DIMTAD" 1))
           (%text-turn))))

(defun %text-turn ()
  "The angle a text was turned to, group 53, or NIL. Such a text is in the line, never over it."
  (let ((turn (%num (or (and *dimension-data* (%group *dimension-data* 53)) 0))))
    (if (zerop turn) nil turn)))

(defun %horizontal-text-p (host outside)
  (%setting-on-p host (if outside "DIMTOH" "DIMTIH")))

(defun %slanted-p (angle) (> (abs (sin angle)) 1d-9))

(defun %text-room (m angle)
  "The length of a line at ANGLE to a horizontal text that the text and its two gaps take."
  (+ (* (m-width m) (abs (cos angle))) (* (m-height m) (abs (sin angle))) (* 2 (m-gap m))))

(defun %half-opening (m angle)
  "How far from the middle of a text the line at ANGLE to it, which it interrupts, is left out."
  (let ((across (abs (sin angle))) (along (abs (cos angle))))
    (min (if (< along 1d-9) most-positive-double-float (/ (+ (/ (m-width m) 2) (m-gap m)) along))
         (if (< across 1d-9) most-positive-double-float (/ (+ (/ (m-height m) 2) (m-gap m)) across)))))

(defun %half-room (m angle)
  "Half of what a text and its gaps take on a line at ANGLE."
  (let ((turn (%text-turn)))
    (if turn (%half-opening m (- angle turn)) (+ (/ (m-width m) 2) (m-gap m)))))

(defun %arrow-part (tip direction block along)
  "An arrowhead at TIP. The filled one starts at its corner at the left of ALONG in AutoCAD, at
the right of its own DIRECTION in BricsCAD."
  (list :arrow tip direction block
        (cond ((%bricscad-p) -1)
              ((minusp (%dot-product (%left-of direction) (%left-of along))) -1)
              (t 1))))

(defun %fitting (host text-fits arrows-fit both-fit arrows-first)
  "(values TEXT-INSIDE ARROWS-INSIDE) by DIMATFIT and DIMTIX; ARROWS-FIRST is what the best fit
keeps inside when the text and the arrowheads fit, but not together."
  (cond (both-fit (values t t))
        ((%setting-on-p host "DIMTIX") (values t nil))
        (t (case (%dimension-setting host "DIMATFIT" 3)
             (0 (values nil nil))
             (1 (values text-fits nil))
             (2 (values nil arrows-fit))
             (t (cond ((and arrows-fit (or arrows-first (not text-fits))) (values nil t))
                      (text-fits (values t nil))
                      (t (values nil nil))))))))

(defvar *command-place-p* nil
  "True while a command makes a dimension: the place of its text is a pick, not a group.")

(defun %placed-text ()
  "Where the text of the entity that is drawn again was put by hand, or NIL."
  (and *dimension-data* (logtest 128 (%group *dimension-data* 70 0))
       (%3d (%group *dimension-data* 11))))

(defun %line-part (p q &rest more)
  "The line from P to Q, or nothing when it has no length."
  (if (< (%vlen (%v- p q)) 1d-10) '() (list (list* :line p q more))))

;;; --- Between two points -------------------------------------------------------------------------

(defun %linear-ends (m end from toward horizontal over arrows-inside)
  "(values LINE HOOK CENTER) of a text after the END of a line that goes TOWARD, or after its
arrowhead, which ends at FROM: the points of the line to the text, those of the hook of a
HORIZONTAL text, the middle of the text."
  (let* ((arrow (m-arrow m)) (gap (m-gap m)) (width (m-width m)) (half (%half-room m (%angle-of toward)))
         (start (if arrows-inside end from))
         (corner (%along start arrow toward))
         (side (list (%num (%rightward toward)) 0.0d0)))
    (cond ((and horizontal over)
           (values (list start corner) (list corner (%along corner (+ gap width) side))
                   (%along corner (+ gap (/ width 2)) side)))
          (horizontal
           (values (list start corner) (list corner (%along corner arrow side))
                   (%along corner (+ arrow gap (/ width 2)) side)))
          (t (values (list start (if over (%along corner (+ (* 2 gap) width) toward) corner))
                     nil (%along corner half toward))))))

(defun %linear-look (host from to angle line-point text)
  "(values LOOK END) of a dimension between FROM and TO, its line at ANGLE through LINE-POINT;
END is where the line meets the extension of TO."
  (let* ((placed (%placed-text))
         ;; DIMTMOVE 0: the line follows the text
         (line-point (if (and placed (eql 0 (%dimension-setting host "DIMTMOVE" 0)))
                         placed line-point))
         (m (%measures host text)) (arrow (m-arrow m)) (gap (m-gap m))
         (u (%direction angle)) (n (%left-of u))
         (height (%dot-product (%flat line-point) n))
         ;; how far the extension lines go sideways: group 52 is their angle, 0 for upright ones
         (oblique (%num (or (%group *dimension-data* 52) 0)))
         (slant (if (< (abs (sin oblique)) 1d-9) 0.0d0 (/ (cos oblique) (sin oblique))))
         ;; what they leave out and what they go beyond is measured across the line
         (longer (if (< (abs (sin oblique)) 1d-9) 1 (/ (abs (sin oblique)))))
         (beyond (* longer (%dimension-variable host "DIMEXE" 1.25d0)))
         (one (%arrowhead host "DIMBLK1")) (two (%arrowhead host "DIMBLK2"))
         (arrow-1 (%arrowhead-length host one)) (arrow-2 (%arrowhead-length host two))
         (turn (%text-turn)) (half-room (%half-room m angle))
         (reading (%readable-angle angle)) (slanted (and (not turn) (%slanted-p angle))))
    (flet ((foot (p)
             (let ((up (%dot-product p n)))
               (%v+ (%v* (+ (%dot-product p u) (* slant (- height up))) u) (%v* height n))))
           (away (p foot) (let ((v (%v- foot p))) (if (< (%vlen v) 1d-10) n (%vunit v)))))
      (let* ((a (foot (%flat from))) (b (foot (%flat to))) (length (%vlen (%v- b a)))
             (toward (if (< length 1d-10) u (%vunit (%v- b a))))
             (horizontal (and slanted (%horizontal-text-p host nil)))
             (over-p (%over-line-p host)) (over (and over-p (not horizontal)))
             (room (if horizontal (%text-room m angle) (* 2 half-room)))
             (needed (+ arrow-1 arrow-2 (* 2 gap)))
             (justification (%dimension-setting host "DIMJUST" 0))
             (first-end (%along a arrow-1 toward)) (second-end (%along b (- arrow-2) toward))
             (past (+ gap half-room))
             (middle (case (if (and (member justification '(1 2))
                                    ;; AutoCAD: not past the middle
                                    (> (if (%bricscad-p) (+ (m-width m) (* 2 gap)) (* 2 past))
                                       (- length arrow-1 arrow-2)))
                               ;; no room to go to a side
                               0
                               justification)
                       (1 (%along first-end past toward))
                       (2 (%along second-end (- past) toward))
                       (t (%v* 0.5d0 (%v+ first-end second-end)))))
             (text-angle (or turn reading)) (above over) (opened nil)
             (extensions '()) (outer '()) (inner '()) (text-line '()) (hook '())
             (backwards (and (not placed) (not (%bricscad-p)) (eql justification 1)))
             (left-p (eql justification 1)))
        (flet ((extension (p foot)
                 (unless (< (%vlen (%v- foot p)) 1d-10)
                   (let ((d (away p foot)))
                     (list :line (%along p (* longer (%dimension-variable host "DIMEXO" 0.625d0)) d)
                           (%along foot beyond d) :extension)))))
          (setf extensions
                (remove nil (list (unless (%setting-on-p host "DIMSE1") (extension (%flat from) a))
                                  (unless (%setting-on-p host "DIMSE2") (extension (%flat to) b))))))
        (multiple-value-bind (text-inside arrows-inside)
            (if (or placed (member justification '(3 4)))
                (values t (<= needed length))
                (%fitting host (<= room length) (<= needed length)
                          (if over
                              (and (<= room length) (<= needed length))
                              (<= (+ room needed) length))
                          ;; the larger of the two stays between the points, as if the text were not turned
                          (or over (<= (+ (m-width m) (* 2 gap)) needed))))
          (cond
            (placed
             (if (not (eql 0 (%dimension-setting host "DIMTMOVE" 0)))
                 (setf middle (%flat placed) above nil)
                 (let* ((s (%dot-product (%v- (%flat placed) a) toward))
                        (reach (if over half-room (- half-room))))
                   ;; BricsCAD: past the arrows, when they are outside
                   (when (and (%bricscad-p) (not arrows-inside) (not (<= 0 s length)))
                     (let* ((least (+ (* 2 arrow) gap (/ (m-width m) 2)))
                            (new (if (minusp s) (min s (- least)) (max s (+ length least)))))
                       (setf placed (%along placed (- new s) (append toward (list 0.0d0)))
                             s new)))
                   (setf middle (%along a s toward))
                   (cond ((minusp s)
                          (setf backwards t
                                text-line (%line-part a (%along a (- s reach) toward))))
                         ((> s length)
                          (setf text-line (%line-part b (%along a (+ s reach) toward))))
                         ;; a turned text that is partly past an end: the line goes on under it
                         ((and turn (or (< s half-room) (> (+ s half-room) length)))
                          (setf arrows-inside nil inner (list (list :line a b))))
                         (t (setf opened (not over)))))))
            ;; along the extension line
            ((member justification '(3 4))
             (destructuring-bind (p foot) (if (eql justification 3)
                                              (list (%flat from) a)
                                              (list (%flat to) b))
               (let ((d (away p foot)))
                 (setf text-angle (%readable-angle (%angle-of d)) above over-p horizontal nil
                       middle (%along foot (+ beyond gap (/ (m-width m) 2)) d)))))
            (text-inside (setf opened (not over)))
            (t (setf horizontal (and slanted (%horizontal-text-p host t))
                     above over-p)
               (multiple-value-bind (line hook-line center)
                   (if left-p
                       (%linear-ends m a (%along a (- arrow-1) toward) (%v* -1 toward) horizontal over-p arrows-inside)
                       (%linear-ends m b (%along b arrow-2 toward) toward horizontal over-p arrows-inside))
                 (setf text-line (list (list* :line line)) middle center
                       hook (and hook-line (list (list* :line hook-line)))))))
          (when horizontal (setf text-angle 0.0d0))
          (let* ((hidden-1 (%setting-on-p host "DIMSD1")) (hidden-2 (%setting-on-p host "DIMSD2"))
                 (start (cond (hidden-1 middle) (arrows-inside first-end) (t a)))
                 (stop (cond (hidden-2 middle) (arrows-inside second-end) (t b)))
                 (half (%half-opening m (- angle text-angle))))
            (when (and (null inner) (or arrows-inside (%setting-on-p host "DIMTOFL")))
              (setf inner
                    (if (and opened (not hidden-1) (not hidden-2))
                        (let ((first (when (plusp (%dot-product (%v- (%along middle (- half) toward) start) toward))
                                       (%line-part start (%along middle (- half) toward))))
                              (second (when (plusp (%dot-product (%v- stop (%along middle half toward)) toward))
                                        (%line-part stop (%along middle half toward)))))
                          ;; AutoCAD draws that at the side of the text last
                          (if (and (eql 1 justification) (not (%bricscad-p)))
                              (append second first)
                              (append first second)))
                        (if (and backwards (not (%bricscad-p)))
                            (%line-part stop start)
                            (%line-part start stop)))))
            (unless arrows-inside
              (setf outer (list (list :line (%along a (- arrow-1) toward)
                                      (%along a (- (+ arrow-1 arrow)) toward))
                                (list :line (%along b arrow-2 toward)
                                      (%along b (+ arrow-2 arrow) toward))))
              (when text-line
                (unless placed
                  (if left-p
                      (setf (first outer) (first text-line))
                      (setf (second outer) (first text-line)))
                  (setf text-line '()))))
            (let ((over-text (if above
                                 (+ gap (m-rise m) (/ (m-height m) 2))
                                 0.0d0)))
              (values
               (make-dimension-look
                :parts
                (append
                 extensions
                 (cond ((not (%bricscad-p))
                        (if arrows-inside
                            (append inner text-line hook)
                            (append outer hook inner text-line)))
                       (arrows-inside (append text-line hook inner))
                       (text-inside (append text-line inner outer))
                       (hook (append hook inner outer))
                       (t (append (rest outer) inner (list (first outer)))))
                 (let ((arrows
                         (list (unless hidden-1
                                 (%arrow-part a (%v* (if arrows-inside -1 1) toward) one
                                              (%direction reading)))
                               (unless hidden-2
                                 (%arrow-part b (%v* (if arrows-inside 1 -1) toward) two
                                              (%direction reading))))))
                   (remove nil (if (and backwards (not (%bricscad-p))) (reverse arrows) arrows)))
                 (list '(:text)))
                :text text :angle text-angle
                :place (and placed (%spatial placed))
                :at (%spatial (%along middle over-text (%left-of (%direction text-angle)))))
               (%spatial b)))))))))

;;; --- A radius, a diameter -----------------------------------------------------------------------

(defconstant +hook-angle+ (* pi 15/180)
  "A leader at less than this from the horizontal has no hook.")

(defun %center-marks (host center)
  "The mark at the center of a circle: DIMCEN on each side."
  (let ((size (abs (%dimension-variable host "DIMCEN" 2.5d0))))
    (when (plusp size)
      (destructuring-bind (x y) center
        (list (list :line (list (- x size) y) (list (+ x size) y))
              (list :line (list x (- y size)) (list x (+ y size))))))))

(defvar *arc-to-chord* nil
  "(CENTER RADIUS FROM TO) of the arc that a new radius or diameter draws, from the arc it measures to a
chord point that is not on it.")

(defun %inner-round-look (host center chord far-chord text place)
  "The look of a radius or a diameter whose TEXT is in the circle, at PLACE: the arrowhead is in it too,
and the line ends with the text."
  (let* ((m (%measures host text)) (gap (m-gap m)) (half (+ gap (/ (m-width m) 2)))
         (radius (%vlen (%v- chord center))) (out (%vunit (%v- chord center)))
         ;; the text leaves room for two arrowheads; that of a radius, if it is then before the center,
         ;; or for a command
         (limit (- radius (* 2 (m-arrow m)) half))
         (at (let ((at (%dot-product (%v- (%flat place) center) out)))
               (if (or far-chord (>= limit half) *command-place-p*) (min at limit) at)))
         (corner (%along center at out)) (turn (%text-turn))
         ;; a turned text is after a hook, toward the center
         (side (list (if (minusp (first out)) 1.0d0 -1.0d0) 0.0d0))
         (over (%over-line-p host))
         (reading (if (and (%slanted-p (%angle-of out)) (%horizontal-text-p host nil))
                      0.0d0
                      (%readable-angle (%angle-of out))))
         (above (if over (+ gap (m-rise m) (/ (m-height m) 2)) 0.0d0))
         (block (%arrowhead host "DIMBLK2")))
    (make-dimension-look
     :parts (append (let ((arrow-end (%along chord (- (%arrowhead-length host block)) out))
                          (text-end (%along corner (if over (- half) half) out)))
                      (cond (turn (list (list :line (%along corner (m-arrow m) side) corner)
                                        (list :line corner arrow-end)))
                            ;; an arrowhead that goes over the center has the line in it
                            ((%bricscad-p)
                             (%line-part (if (and *command-place-p* (> (m-arrow m) radius)) chord arrow-end) text-end))
                            (t (%line-part text-end arrow-end))))
                    (list '(:text)
                          (%arrow-part chord out block (%direction (%readable-angle (%angle-of out)))))
                    (when *arc-to-chord* (list (list* :arc *arc-to-chord*))))
     :text text :angle (or turn reading) :place (unless turn (%spatial corner))
     :at (%spatial (if turn
                       (%along corner (+ (m-arrow m) half) side)
                       (%along corner above (%left-of (%direction reading))))))))

(defun %round-look (host center chord far-chord leader text)
  "(values LOOK PLACED) of a radius, or of a diameter from FAR-CHORD: a line out of the circle at
CHORD, to the TEXT at LEADER from it, or after two arrowheads and a gap when that is nearer."
  (let ((place (%placed-text)) (way (%v- chord center)))
    (if (and place (plusp (%vlen way))
             (< (+ 1d-9 (%dot-product (%v- (%flat place) center) way)) (%dot-product way way)))
        (values (%inner-round-look host center chord far-chord text place) t)
        (%outer-round-look host center chord far-chord leader text))))

(defun %outer-round-look (host center chord far-chord leader text)
  (let* ((m (%measures host text)) (arrow (m-arrow m)) (gap (m-gap m)) (width (m-width m))
         (radius (%vlen (%v- chord center)))
         ;; a leader of less than nothing: BricsCAD takes its length, AutoCAD draws it into the circle (probe-odd-method-arguments.lsp,
         ;; 2026-12-30; the place of the text and the flags alone are measured)
         (backwards (and (minusp leader) (not (%bricscad-p)))) (leader (abs leader))
         (out (%v* (if backwards -1 1) (if (plusp radius) (%vunit (%v- chord center)) (list 1.0d0 0.0d0))))
         (level (< (abs (second out)) (sin +hook-angle+)))
         (turn (%text-turn))
         (horizontal (or turn (and (%slanted-p (%angle-of out)) (%horizontal-text-p host t))))
         (hooked (or horizontal (and (%horizontal-text-p host t) (%bricscad-p))))
         (over (%over-line-p host)) (by-hand (%placed-text))
         (half (+ gap (/ width 2)))
         (side (list (if (or (minusp (first out))
                             (and (%bricscad-p) (< (first out) 1d-9)))
                         -1.0d0 1.0d0)
                     0.0d0))
         ;; from the corner of the hook to the middle of the text
         (hook (cond ((and turn (not (%bricscad-p))) (+ arrow half))
                     ((or level over turn) half)
                     (t (+ arrow half))))
         (least (if hooked (* 2 arrow) (+ (* 2 arrow) half)))
         ;; a text on the radius was put there before it had a hook: its place is the corner
         (at-corner (and by-hand
                         (< (abs (%dot-product (%left-of out) (%v- (%flat by-hand) chord))) 1d-6)))
         ;; BricsCAD: a leader that is not level is longer
         (leader (cond ((and by-hand hooked (not level) (not at-corner))
                        (%vlen (%v- (%along (%flat by-hand) (- hook) side) chord)))
                       (by-hand (%vlen (%v- (%flat by-hand) chord)))
                       ((and (%bricscad-p) (not level) (plusp leader))
                        (+ leader (* half (abs (first out)))))
                       (t leader)))
         ;; a radius of AutoCAD is as if there were no leader when it is too short
         (placed (and (plusp leader)
                      (or by-hand far-chord backwards (%bricscad-p) (> leader (+ (* 2 arrow) half)))))
         (reach (if placed (max leader least) least))
         (corner (%along chord reach out))
         ;; the commands of AutoCAD: a text that has no room at the pick is not one that was placed
         (pushed (and *command-place-p* by-hand (not (%bricscad-p)) (< (+ leader 1d-9) least)))
         (reading (if horizontal 0.0d0 (%readable-angle (%angle-of out))))
         (above (if over (+ gap (m-rise m) (/ (m-height m) 2)) 0.0d0))
         (block (%arrowhead host "DIMBLK2"))
         (base (%along chord (%arrowhead-length host block) out))
         (middle corner) (place corner) (end corner) (hook-line '()))
    (cond (hooked
           (setf middle (%along corner hook side)
                 place (if level corner middle))
           (cond (over (setf hook-line (%line-part (%along corner (+ gap width) side) corner)))
                 ;; that of BricsCAD has no length
                 (turn (setf hook-line (list (list :line (if (%bricscad-p) corner (%along corner arrow side))
                                                   corner))
                             place middle))
                 ((not level) (setf hook-line (%line-part (%along corner arrow side) corner)))
                 ;; BricsCAD: a level leader without a place of its own has its hook
                 ((not (or placed (%slanted-p (%angle-of out))))
                  (setf middle (%along corner (+ arrow half) side) place middle
                        hook-line (%line-part (%along corner arrow side) corner)))))
          (over (setf end (%along corner half out)))
          (t (setf end (%along corner (- half) out))))
    (let* ((at (%along middle above (%left-of (%direction reading))))
           (inside (%setting-on-p host "DIMTOFL"))
           (along (%direction (%readable-angle (%angle-of out)))))
      (values
       (make-dimension-look
        :parts
        (append hook-line
                (if (or (not (%bricscad-p)) (if hooked (and placed (not level)) (and over (not placed))))
                    (%line-part end base)
                    (%line-part base end))
                (when (and far-chord inside)
                  (list (list :line (%along far-chord (- arrow) out)
                              (%along far-chord (* -2 arrow) out))))
                (list '(:text))
                (when inside (%line-part (or far-chord center) chord))
                (when (and far-chord inside)
                  (list (%arrow-part far-chord out (%arrowhead host "DIMBLK1") along)))
                (list (%arrow-part chord (%v* -1 out) block along))
                (unless inside (%center-marks host center))
                (when *arc-to-chord* (list (list* :arc *arc-to-chord*))))
        :text text :angle reading :at (%spatial (if (and by-hand (not at-corner))
                                                    (%v+ at (%v- (%flat by-hand) place))
                                                    at))
        :place (cond ((and by-hand (not at-corner)) (%spatial by-hand))
                     (pushed nil)
                     ((or placed (and hooked over)
                          ;; ENTMAKE on AutoCAD: also for a leader that is too short
                          (and (not (%bricscad-p)) (plusp leader)
                               (plusp (%num (%group *dimension-data* 40 0)))))
                      (%spatial place))))
       (and placed (not pushed))))))

;;; --- A radius with a jog ------------------------------------------------------------------
;;;
;;; The dimension line starts at the override center, parallel to the radius of the chord
;;; point, crosses to that radius at the jog, and goes on it to the chord point.

(defconstant +smallest-jog-angle+ 0.08726d0 "5 degrees, but for what is lost in writing it.")
(defconstant +largest-jog-angle+ 1.5709d0 "90 degrees.")

(defun %jog-place (jog middle out override radius away)
  "How far on the line through MIDDLE, along OUT, the jog is that is asked for at JOG; OVERRIDE
is how far the override center is, along OUT and from the line, RADIUS how far the chord point.
BricsCAD draws the jog through the point: AWAY, times how far that is from the line, is what
the jog moves back by. AutoCAD turns the point onto the line, about the one as far before the
override center as the line is from it; a jog that would not be between the override center
and the chord point goes in the middle."
  (let ((along (%dot-product (%v- jog middle) out)))
    (if (%bricscad-p)
        (- along (%dot-product (%v- jog middle) away))
        (destructuring-bind (override gap) override
          (let* ((base (- override gap))
                 (place (+ base (%vlen (%v- jog (%v+ middle (%v* base out)))))))
            (if (or (< along base) (> place radius)) (/ (+ override radius) 2) place))))))

(defun %jogged-look (host center chord override jog angle text)
  "(values LOOK JOG) for the points in the plane of the dimension; JOG is where it is."
  (let* ((m (%measures host text)) (radius (%vlen (%v- chord center)))
         (out (if (plusp radius) (%vunit (%v- chord center)) (list 1.0d0 0.0d0)))
         (arm (%v- override center))
         (across (%v- arm (%v* (%dot-product arm out) out)))
         (middle (%v+ center (%v* 0.5d0 across)))
         (place (%jog-place jog middle out
                            (list (%dot-product arm out) (/ (%vlen across) 2)) radius
                            (%v* (/ (tan angle)) (%vunit across))))
         (half (/ (%vlen across) 2 (tan angle)))
         (far (%v+ (%v+ center across) (%v* (+ place half) out)))
         (near (%along center (- place half) out))
         (arrow (m-arrow m))
         (back (- radius arrow)) (reading (%readable-angle (%angle-of out)))
         (horizontal (and (%slanted-p reading) (%horizontal-text-p host nil)))
         (over (and (%over-line-p host) (not horizontal)))
         (text-angle (if horizontal 0.0d0 reading))
         ;; AutoCAD: beyond the chord when there is no room
         (placed (and (or (%bricscad-p) *command-place-p*) (%placed-text)))
         (beyond (and (not (%bricscad-p)) (not placed) (<= (- back (- place half)) arrow)))
         (at (cond (beyond (+ radius arrow (m-gap m) (/ (m-width m) 2)))
                   ((and placed (not (%bricscad-p))) (%dot-product (%v- (%flat placed) center) out))
                   (t (/ (+ (- place half) back) 2))))
         (opening (%half-opening m (- reading text-angle)))
         (end (%along center back out)))
    (flet ((piece (p q) (if (%bricscad-p) (%line-part p q) (%line-part q p))))
      (values
       (make-dimension-look
        :parts (append (%line-part override far)
                       (piece near far)
                       (if (or over beyond (<= (- at opening) (- place half)))
                           (%line-part near end)
                           (append (piece near (%along center (- at opening) out))
                                   (piece (%along center (+ at opening) out) end)))
                       (list (%arrow-part chord out (%arrowhead host "DIMBLK2") (%direction reading))
                             '(:text)))
        :text text :angle text-angle
        ;; BricsCAD, and DIMJOGGED: the point on the line, and the text over it
        :place placed
        :at (or (and placed (%spatial (%along (%flat placed) (if over (+ (m-gap m) (m-rise m) (/ (m-height m) 2)) 0.0d0)
                                              (%left-of (%direction reading)))))
                (%placed-text)
                (%spatial (%along (%along center at out)
                                  (if over (+ (m-gap m) (m-rise m) (/ (m-height m) 2)) 0.0d0)
                                  (%left-of (%direction reading))))))
       (%spatial (if (%bricscad-p) jog (%v+ middle (%v* place out))))))))

;;; --- Angles ----------------------------------------------------------------------------

(defun %arc-of-chord (chord radius)
  "The angle of the arc of RADIUS under CHORD."
  (* 2 (asin (min 1.0d0 (/ chord 2 radius)))))

(defun %arc-symbol-p (host arc)
  (and arc (eql 0 (%dimension-setting host "DIMARCSYM" 0))))

(defvar *drawn-dimension-block* nil
  "The block of the dimension that is drawn again in another one, or NIL.")

(defun %arc-symbol-before-p (host)
  "Whether the symbol of a length of arc is before the text, and not over it: in AutoCAD; in BricsCAD when a command
made the dimension, or the text is turned. A dimension that is drawn again keeps the half circle that is in its block
(V25, V26 and V27: probe-dimension-text-places.lsp)."
  (or (not (%bricscad-p)) (%text-turn) *command-place-p*
      (let ((block (or *drawn-dimension-block* (and *dimension-data* (%group *dimension-data* 2)))))
        (and (stringp block) (cador-find-table-record host :block-record block)
             (some (lambda (part)
                     (and (eq :arc (entity-handle-kind part))
                          (let ((angle (- (%num (%entity-group-value part 51)) (%num (%entity-group-value part 50)))))
                            (< (abs (- pi (mod angle (* 2 pi)))) 1d-6))
                          (eq part (find :arc (reverse (funcall '%dimension-block-entities host block))
                                         :key #'entity-handle-kind))))
                   (funcall '%dimension-block-entities host block))))))

(defun %arc-symbol (m at angle before)
  "The symbol of a length of arc: BEFORE the text or over it."
  (let ((height (m-height m)) (along (%direction angle)) (at (%flat at)))
    (flet ((arc (x y radius from to)
             (list :arc (%v+ at (%v+ (%v* x along) (%v* y (%left-of along)))) radius
                   (mod (+ angle from) (* 2 pi)) (mod (+ angle to) (* 2 pi)) :text)))
      (if (not before)
          ;; through 3/4 of the height on each side, at 0.8 of it, and 1.1 in the middle
          (let* ((radius (* 1.0875d0 height)) (half (asin (/ 0.75d0 1.0875d0))))
            (arc 0.0d0 (* 0.0125d0 height) radius (- (/ pi 2) half) (+ (/ pi 2) half)))
          (arc (- (+ (/ (m-width m) 2) height)) (* -0.4d0 height) (* 0.8d0 height) 0.0d0 pi)))))

(defun %opening-of-arc (center radius middle text-angle half-width before low high way limit)
  "How far from the angle MIDDLE, WAY 1 or -1, the arc is in the box of a text at TEXT-ANGLE, BEFORE which
there is something more."
  (let* ((at (%along center radius (%direction middle)))
         (along (%direction text-angle)) (up (%left-of along)))
    (flet ((inside (turn)
             (let ((v (%v- (%along center radius (%direction (+ middle (* way turn)))) at)))
               (and (<= (- (+ half-width before)) (%dot-product v along) half-width)
                    (<= (- low) (%dot-product v up) high)))))
      (let ((in 0.0d0) (out limit))
        (if (inside limit)
            limit
            (loop repeat 50
                  do (let ((half (/ (+ in out) 2))) (if (inside half) (setf in half) (setf out half)))
                  finally (return in)))))))

(defun %angular-look (host center extensions start sweep radius text arc)
  "(values LOOK TEXT-INSIDE) of an angle, or of a length of ARC, from START for SWEEP at RADIUS from
CENTER."
  (let* ((m (%measures host text)) (arrow (m-arrow m)) (gap (m-gap m))
         (width (m-width m)) (height (m-height m))
         (symbol (%arc-symbol-p host arc)) (turn (%text-turn))
         (before (and symbol (%arc-symbol-before-p host)))
         (stop (+ start sweep)) (middle (+ start (/ sweep 2)))
         (reading (%readable-angle (- middle (/ pi 2))))
         (one (%arrowhead host "DIMBLK1")) (two (%arrowhead host "DIMBLK2"))
         (step-1 (%arc-of-chord (%arrowhead-length host one) radius))
         (step-2 (%arc-of-chord (%arrowhead-length host two) radius))
         (tail (%arc-of-chord arrow radius))
         (chord (* 2 radius (sin (/ (min sweep pi) 2))))
         (between (if (%bricscad-p) (* radius sweep) chord))
         (horizontal (and (%slanted-p reading) (%horizontal-text-p host nil)))
         (over-p (%over-line-p host)) (over (and over-p (not horizontal)))
         (box (make-dimension-measures
               :arrow arrow :gap gap
               :width (if (and symbol (or turn (not (%bricscad-p)))) (+ width (* 1.8d0 height)) width)
               :height (if (and symbol (not before)) (* 1.3d0 height) height)))
         (room (+ (if horizontal (%text-room box reading) (+ (m-width box) (* 2 gap)))
                  ;; the text that is outside does not count the symbol
                  (if (and before (%bricscad-p) (not turn)) (* 1.8d0 height) 0.0d0)))
         (arrows (+ (%arrowhead-length host one) (%arrowhead-length host two)))
         (by-hand (%placed-text))
         (text-angle (cond (turn) (horizontal 0.0d0) (t reading)))
         (tail-arc '()) (text-line '()) (outer '()) (inner '()) at)
    (flet ((at (angle) (%along center radius (%direction angle)))
           (arc (from to) (list :arc center radius (mod from (* 2 pi)) (mod to (* 2 pi))))
           (above (point angle)
             (%along point (+ gap (m-rise m) (/ height 2)) (%left-of (%direction angle)))))
      (multiple-value-bind (text-inside arrows-inside)
          (if by-hand
              (values t (<= arrows between))
              (%fitting host (<= room chord) (<= arrows between)
                        ;; between the arrowheads
                        (let ((left (- sweep step-1 step-2)))
                          (and (plusp left) (<= room (* 2 radius (sin (/ (min left pi) 2))))))
                        ;; the larger of the two stays
                        (and (<= room arrows) (<= (* 3/2 arrows) (* radius sweep)))))
        (cond
          (text-inside
           (setf at (cond (by-hand (%flat by-hand))
                          (over (above (at middle) reading))
                          (t (at middle)))))
          (t
           ;; on a line that leaves the arc before its start
           (let* ((from (- start (cond (arrows-inside tail)
                                       ((and (%bricscad-p) (<= (* 2 arrow) (* 2 radius))) (* 2 tail))
                                       ((%bricscad-p) (* 2 tail))
                                       (t (%arc-of-chord (* 2 arrow) radius)))))
                  (point (at from)) (way (list (sin from) (- (cos from))))
                  (outside (%horizontal-text-p host t))
                  (right (list 1.0d0 0.0d0))
                  (symbol-room (if (and symbol (not (%bricscad-p))) (* 1.8d0 height) 0.0d0)))
             (when (or arrows-inside (not (%bricscad-p))) (setf tail-arc (list (arc from start))))
             (cond
               (outside
                (setf text-angle 0.0d0)
                (if over-p
                    (setf at (above (%along point (+ gap symbol-room (/ width 2)) right) 0.0d0)
                          text-line (%line-part point (%along point (+ gap symbol-room width) right)))
                    (setf at (%along point (+ arrow gap symbol-room (/ width 2)) right)
                          text-line (%line-part point (%along point arrow right)))))
               (t
                (setf text-angle (or turn (%angle-of way)) at (%along point
                                                                    ;; in AutoCAD the symbol is not counted for a command
                                                                    (%half-room (if (and symbol *command-place-p* (not turn)) m box)
                                                                                (%angle-of way))
                                                                    way))
                (when over-p
                  (setf at (above at text-angle)
                        text-line (%line-part point (%along point (+ width (* 2 gap)) way)))))))))
        (cond
          (arrows-inside
           (let ((from (+ start step-1)) (to (- stop step-2)))
             (setf inner
                   (if (or over (not text-inside) by-hand)
                       (list (arc from to))
                       (flet ((opening (way limit)
                                (%opening-of-arc center radius middle text-angle
                                                 (+ (/ width 2) gap)
                                                 (if (and before (or turn (%bricscad-p))) (* 1.8d0 height) 0.0d0)
                                                 (+ (/ height 2) gap)
                                                 (+ gap (if (and symbol (not before))
                                                            (* 0.8d0 height)
                                                            (/ height 2)))
                                                 way limit)))
                         (let ((before (- middle (opening -1 (- middle from))))
                               (after (+ middle (opening 1 (- to middle)))))
                           (append (when (< from before) (list (arc from before)))
                                   (when (< after to) (list (arc after to))))))))))
          (t (setf outer (list (arc (- start (* 2 tail)) (- start tail))
                               (arc (+ stop tail) (+ stop (* 2 tail)))))
             (when (%setting-on-p host "DIMTOFL") (setf inner (list (arc start stop))))))
        (flet ((arrow (angle turn block)
                 (let ((direction (%vunit (%v- (at angle) (at (+ angle turn))))))
                   (%arrow-part (at angle) direction block direction))))
          (values (make-dimension-look
           :parts (append
                   (if (%bricscad-p)
                       (append text-line extensions tail-arc)
                       (append extensions tail-arc text-line))
                   outer inner
                   (list (arrow start (if arrows-inside step-1 (- step-1)) one)
                         (arrow stop (if arrows-inside (- step-2) step-2) two)
                         '(:text))
                   (when symbol (list (%arc-symbol m at text-angle before))))
           :text text :angle text-angle :at (%spatial at))
                  text-inside))))))

;;; --- A coordinate ----------------------------------------------------------------------------

(defun %ordinate-look (host point end x-axis text)
  "A line from POINT to END, with two corners when they are not in front of each other; it goes
on under a text that is over it."
  (let* ((m (%measures host text)) (arrow (m-arrow m)) (gap (m-gap m)) (width (m-width m))
         (over (%over-line-p host)) (angle (if x-axis (/ pi 2) 0.0d0))
         (along (if x-axis #'second #'first)) (across (if x-axis #'first #'second))
         (way (if (plusp (- (funcall along end) (funcall along point))) 1 -1)))
    (flet ((at (along across) (if x-axis (list across along) (list along across))))
      (let* ((s0 (funcall along point)) (s1 (funcall along end))
             (c0 (funcall across point)) (c1 (funcall across end))
             (start (at (+ s0 (* way (%dimension-variable host "DIMEXO" 0.625d0))) c0))
             (stop (at (+ s1 (* way (if over (+ gap width) 0.0d0))) c1))
             (first-corner (let ((a (- s1 (* 4 way arrow))) (b (+ s0 (* 2 way arrow))))
                             (at (if (plusp (* way (- a b))) a b) c0)))
             (second-corner (at (- s1 (* 2 way arrow)) c1)))
        (make-dimension-look
         :parts (append (if (< (abs (- c0 c1)) 1d-9)
                            (list (list :line start stop))
                            (list (list :line start first-corner)
                                  (list :line first-corner second-corner)
                                  (list :line second-corner stop)))
                        (list '(:text)))
         :text text :angle (or (%text-turn) angle)
         :at (or (%placed-text)
                 (%spatial (%along (at (+ s1 (* way (%half-room m angle))) c1)
                                   (if over (+ gap (m-rise m) (/ (m-height m) 2)) 0.0d0)
                                   (%left-of (%direction angle))))))))))
