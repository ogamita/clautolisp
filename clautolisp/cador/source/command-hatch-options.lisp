;;;; command-hatch-options.lisp -- -HATCH with its options: the pattern, also one of lines given by angle and spacing, the
;;;; objects, a boundary drawn for the hatch, and the advanced options, draw order, origin, colours, layer and
;;;; transparency. Measured on 2026-12-26 in the console of AutoCAD 2022 (probes/sunset/hatch-options.scr).
;;;;
;;;; BricsCAD V25 and V27 have other words for some options, and other marks on the hatch (probe-hatch-options.lsp, -2, -3).
;;;;
;;;; What an option says is kept in the variables HP..., where the next hatch finds it; only the boundary set, the
;;;; objects, the direction of the ray and an origin that is not stored are for one command.

(in-package #:clautolisp.cador)

;;; --- The pattern --------------------------------------------------------------------------------------------------

(defparameter *gradient-answers*
  '("GR_LINEAR" "GR_CYLIN" "GR_INVCYL" "GR_SPHER" "GR_HEMISP" "GR_CURVED" "GR_INVSPH" "GR_INVHEM" "GR_INVCUR")
  "What -HATCH calls the gradients 1 to 9 of GFNAME; the names in English from the documentation.")

(defparameter *french-gradient-answers*
  '("GR_LINEAIRE" "GR_CYLIN" "GR_CYLINV" "GR_SPHER" "GR_HEMISP" "GR_COURBE" "GR_SPHINV" "GR_HEMINV" "GR_CURINV"))

(defparameter *gradients-of-gfname*
  '("LINEAR" "CYLINDER" "INVCYLINDER" "SPHERICAL" "HEMISPHERICAL" "CURVED" "INVSPHERICAL" "INVHEMISPHERICAL" "INVCURVED")
  "The gradients 1 to 9 of GFNAME as a hatch has them.")

(defun %old-bricscad-hatch-p ()
  "BricsCAD before V27: -HATCH has no colours there; the kept style and origin have an effect, and so has all that was said."
  (and (%command-bricscad-p) (< (or (%current-dialect-version) 27) 27)))

(defun %take-gradient-pattern (host tokens)
  "After Gradient: a name, then its angle and whether it is centred; or Single or Two colours, which end the pattern."
  (with-answers (tokens)
    (let ((way (answer (lambda (token)
                         (cond ((%command-option-p token "s" "onecolor") :one)
                               ((%command-option-p token "t" "twocolors") :two)
                               (t (let ((place (if (%command-bricscad-p)
                                                   (position token *gradients-of-gfname* :test #'string-equal)
                                                   (or (position token *gradient-answers* :test #'string-equal)
                                                       (position token *french-gradient-answers* :test #'string-equal)))))
                                    (and place (1+ place)))))))))
      (case way
        (:one (setf tokens (%take-hatch-color host tokens "GFCLR1"))
         (%set-hatch-variable host "GFCLRSTATE" 1)
         (let ((shade (answer (lambda (token)
                                (let ((number (%command-token-number token))) (and number (<= 0 number 1) number))))))
           (when shade
             (%set-hatch-variable host "GFCLRLUM" (%num shade))
             (when (%command-bricscad-p)
               (let ((rgb (%shaded-color (nth-value 1 (%gradient-color-groups host "GFCLR1" "5")) (%num shade))))
                 (%set-hatch-variable host "GFCLR2" (format nil "RGB:~D,~D,~D" (ldb (byte 8 16) rgb) (ldb (byte 8 8) rgb)
                                                            (ldb (byte 8 0) rgb))))))))
        (:two (setf tokens (%take-hatch-color host (%take-hatch-color host tokens "GFCLR1") "GFCLR2"))
         (%set-hatch-variable host "GFCLRSTATE" 0)
         (%set-hatch-variable host "GFCLRLUM" 1.0d0))
        (t (when way
             (%report-edit-option "the name of a gradient in -HATCH" "it is GR_LINEAR, GR_SPHER, GR_INVCYL..."
                                  "it is LINEAR, SPHERICAL, INVCYLINDER...")
             (%set-hatch-variable host "GFNAME" way))
         (let ((angle (answer #'%command-token-number)))
           (when angle (%set-hatch-variable host "GFANG" (* (%num angle) (/ pi 180)))))
         (let ((centred (answer #'%yes-or-no)))
           (when centred (%set-hatch-variable host "GFSHIFT" (if (eq :yes centred) 0 1))))))))
  tokens)

(defun %shaded-color (rgb lightness)
  "The colour RGB with another LIGHTNESS, 0 is black and 1 white; its hue in whole degrees."
  (let* ((parts (list (/ (ldb (byte 8 16) rgb) 255) (/ (ldb (byte 8 8) rgb) 255) (/ (ldb (byte 8 0) rgb) 255)))
         (high (reduce #'max parts)) (low (reduce #'min parts)) (range (- high low)) (light (/ (+ high low) 2))
         (saturation (if (zerop range) 0 (/ range (- 1 (abs (- (* 2 light) 1))))))
         (hue (destructuring-bind (red green blue) parts
                (round (* 60 (cond ((zerop range) 0)
                                   ((= high red) (mod (/ (- green blue) range) 6))
                                   ((= high green) (+ 2 (/ (- blue red) range)))
                                   (t (+ 4 (/ (- red green) range))))))))
         (lightness (if (%command-bricscad-p) (rational (coerce lightness 'single-float)) (rationalize lightness))) (chroma (* saturation (- 1 (abs (- (* 2 lightness) 1)))))
         (middle (* chroma (- 1 (abs (- (mod (/ hue 60) 2) 1))))) (base (- lightness (/ chroma 2))))
    (reduce (lambda (color part) (+ (* 256 color) (floor (+ 1/2 (* 255 (+ base part))))))
            (ecase (floor (mod hue 360) 60)
              (0 (list chroma middle 0)) (1 (list middle chroma 0)) (2 (list 0 chroma middle))
              (3 (list 0 middle chroma)) (4 (list middle 0 chroma)) (5 (list chroma 0 middle)))
            :initial-value 0)))

(defun %gradient-color-groups (host variable default)
  "(values INDEX RGB) of the colour that VARIABLE names."
  (let* ((groups (or (%color-text-groups (%getvar-string host variable default)) (%color-text-groups default)))
         (index (cdr (assoc 62 groups))))
    (values index (or (cdr (assoc 420 groups))
                      (reduce (lambda (color part) (+ (* 256 color) part)) (%color-index-rgb index))))))

(defun %gradient-of-command (host)
  "The groups from 450 on of a gradient as the variables GF... say."
  (let ((one (eql 1 (%sysvar-value host "GFCLRSTATE" 0))) (light (%num (%sysvar-value host "GFCLRLUM" 1.0d0))))
    (multiple-value-bind (from from-rgb) (%gradient-color-groups host "GFCLR1" "5")
      (multiple-value-bind (to to-rgb) (%gradient-color-groups host "GFCLR2" (if (%command-bricscad-p) "7" "2"))
        (when one
          (setf to-rgb (%shaded-color from-rgb light)
                to (clautolisp.autolisp-runtime:aci-nearest-index
                    (ldb (byte 8 16) to-rgb) (ldb (byte 8 8) to-rgb) (ldb (byte 8 0) to-rgb))))
        (flet ((color (index rgb variable)
                 ;; BricsCAD gives the numbers of a true colour only
                 (cons (cons 63 index)
                       (and (or (not (%command-bricscad-p))
                                (assoc 420 (%color-text-groups (%getvar-string host variable "")))
                                (and one (string= variable "GFCLR2")))
                            (list (cons 421 rgb))))))
          `((450 . 1) (451 . 0) ,(cons 460 (%num (%sysvar-value host "GFANG" 0.0d0)))
            (461 . ,(if (eql 1 (%sysvar-value host "GFSHIFT" 0)) 1.0d0 0.0d0)) (452 . ,(if one 1 0))
            (462 . ,(if (or one (not (%command-bricscad-p))) light 0.0d0)) (453 . 2)
            (463 . 0.0d0) ,@(color from from-rgb "GFCLR1") (463 . 1.0d0) ,@(color to to-rgb "GFCLR2")
            (470 . ,(or (nth (1- (%sysvar-value host "GFNAME" 1)) *gradients-of-gfname*) "LINEAR"))))))))

(defun %put-gradient-indexes (host data)
  "The extended data in which AutoCAD keeps the colours of the palette among those of gradients, in every hatch."
  (loop for (variable default application) in '(("GFCLR1" "5" "GradientColor1ACI") ("GFCLR2" "2" "GradientColor2ACI"))
        for index = (ignore-errors (parse-integer (%getvar-string host variable default)))
        when (and index (or (string= variable "GFCLR1") (eql 0 (%sysvar-value host "GFCLRSTATE" 0))))
          do (setf data (%put-xdata host data application (list (cons 1070 index)))))
  data)

(defun %take-pattern (host tokens)
  "After _Properties: a pattern name, then (not for SOLID) its scale and
angle (degrees); RETURN keeps the current value. Returns (values NAME
SCALE ANGLE-RADIANS REMAINING)."
  (multiple-value-bind (name scale angle) (%hatch-settings host)
    (let ((token (pop tokens)))
      (cond ((%command-option-p token "s" "solid")
             (setf name "SOLID")
             (when (and (stringp token) (%string-prefix-p "_" token))
               (%report-edit-option "_S for the pattern of -HATCH" "it is named _SOLID" "it is named SOLID")
               (unless (%command-bricscad-p) (setf name "_SOLID"))))
            ((%command-option-p token "g" "gradient")
             (return-from %take-pattern (values :gradient scale angle (%take-gradient-pattern host tokens))))
            ((%command-option-p token "u" "userdefined")
             (setf name (cond ((%command-bricscad-p) "_USER")
                              ((and (stringp token) (%string-prefix-p "_" token)) "_U")
                              (t "U")))
             (with-answers (tokens)
               (let ((new (answer #'%command-token-number))) (when new (setf angle (* (%num new) (/ pi 180)))))
               (let ((new (answer #'%positive-answer))) (when new (%set-hatch-variable host "HPSPACE" (%num new))))
               (let ((new (answer #'%yes-or-no)))
                 (when new (%set-hatch-variable host "HPDOUBLE" (if (eq :yes new) 1 0)))))
             (return-from %take-pattern (values name scale angle tokens)))
            ((and (stringp token) (string/= token "")) (setf name (string-upcase token)))))
    (unless (or (%solid-pattern-p name) (%user-pattern-p name))
      (let ((s (%command-token-number (first tokens))))
        (when (or s (equal (first tokens) "")) (pop tokens))
        (when s (setf scale (%num s))))
      (let ((a (%command-token-number (first tokens))))
        (when (or a (equal (first tokens) "")) (pop tokens))
        (when a (setf angle (* (%num a) (/ pi 180))))))
    (values name scale angle tokens)))

;;; --- The answers --------------------------------------------------------------------------------------------------

(defstruct (hatching (:conc-name hg-))
  "OBJECTS were selected, AREAS are lists of loops around points with one of the POINTS for each, SET are the entities
that may bound them or NIL for all, RAY is the way to look for the boundary when islands are left out, ORIGIN that of
this hatch alone. TEMPORARY are the boundaries drawn for it that are not kept: it is not associative then. LAYER and
TRANSPARENCY tell whether they were given."
  objects areas points set (ray :nearest) origin temporary layer transparency)

(defun %take-last-boundary-away (hatching)
  "Undo: the area of the last point goes; what was selected stays, as measured on BricsCAD."
  (dolist (loop (pop (hg-areas hatching)))
    (unless (area-loop-text loop) (pop (hg-points hatching)))))

(defun %say-yes-or-no (host tokens variable)
  "Set VARIABLE to 1 or 0 by the first of TOKENS; the rest of them."
  (with-answers (tokens)
    (let ((new (answer #'%yes-or-no)))
      (when new (%set-hatch-variable host variable (if (eq :yes new) 1 0)))))
  tokens)

(defun %ray-token (token)
  (cond ((%command-option-p token "n" "nearest") :nearest)
        ((%command-option-p token "a" "angle") :angle)
        (t (cdr (assoc (string-left-trim "_" token) '(("+X" . (1 0)) ("-X" . (-1 0)) ("+Y" . (0 1)) ("-Y" . (0 -1)))
                       :test #'string-equal)))))

(defun %note-hatch-style (host style)
  "The STYLE of islands is kept, but by V27, which has it for one command."
  (if (and (%command-bricscad-p) (not (%old-bricscad-hatch-p)))
      (setf *hatch-style* style)
      (%set-hatch-variable host "HPISLANDDETECTION" style)))

(defun %take-advanced-hatch-options (host tokens hatching)
  "Read the advanced options until a RETURN; the rest of TOKENS."
  (with-answers (tokens)
    (loop
      (let ((token (first tokens)))
        (cond ((or (null tokens) (%note-input-end token)) (return tokens))
              ((equal "" token) (return (rest tokens)))
              ((%command-option-p token "b" "boundary" "boundaryset")
               (pop tokens)
               (let ((new (answer (lambda (token)
                                    (cond ((%command-option-p token "n" "new") :new)
                                          ((%command-option-p token "e" "everything") :all))))))
                 (setf (hg-set hatching)
                       (when (eq :new new)
                         (multiple-value-bind (entities rest) (%command-selection host tokens)
                           (setf tokens rest)
                           (remove-if-not (lambda (entity) (member entity entities))
                                          (reverse (%selectable-entities host))))))))
              ((%command-option-p token "r" "retain" "retainboundary")
               (setf tokens (%say-yes-or-no host (rest tokens) "HPBOUNDRETAIN")))
              ((%command-option-p token "i" "island" "islanddetection")
               (if (%command-bricscad-p)
                   ;; there, No is the style Ignore
                   (progn (pop tokens)
                          (case (answer #'%yes-or-no)
                            (:no (answer #'%ray-token) (%note-hatch-style host 2))
                            (:yes (when (eql 2 (%hatch-style host)) (%note-hatch-style host 0)))))
                   (setf tokens (%say-yes-or-no host (rest tokens) "HPISLANDDETECTIONMODE")))
               (when (and (not (%command-bricscad-p)) (eql 0 (%sysvar-value host "HPISLANDDETECTIONMODE" 1)))
                 (let ((ray (answer #'%ray-token)))
                   (when (eq :angle ray)
                     (let ((angle (* (or (answer #'%command-token-number) 0) (/ pi 180))))
                       (setf ray (list (cos angle) (sin angle)))))
                   (when ray (setf (hg-ray hatching) ray)))))
              ((%command-option-p token "s" "style")
               (pop tokens)
               (let ((style (answer (lambda (token)
                                      (cond ((%command-option-p token "n" "normal") 0)
                                            ((%command-option-p token "o" "outer") 1)
                                            ((%command-option-p token "i" "ignore") 2))))))
                 (when style (%note-hatch-style host style))))
              ((%command-option-p token "a" "associativity")
               (setf tokens (%say-yes-or-no host (rest tokens) "HPASSOC")))
              ((%command-option-p token "g" "gaptolerance")
               (pop tokens)
               (let ((gap (answer (lambda (token)
                                    (let ((number (%command-token-number token))) (and number (<= 0 number 5000) number))))))
                 (when gap (%set-hatch-variable host "HPGAPTOL" (%num gap)))))
              ((%command-option-p token "h" "separate" "separatehatches")
               (setf tokens (%say-yes-or-no host (rest tokens) "HPSEPARATE")))
              ((%command-bricscad-p) (pop tokens))
              (t (return tokens)))))))

(defun %take-hatch-order (host tokens)
  (with-answers (tokens)
    ;; BricsCAD asks until it is told one
    (when (%command-bricscad-p)
      (setf tokens (member-if (lambda (token)
                                (or (equal "" token) (%note-input-end token)
                                    (some (lambda (word) (%command-option-p token word)) '("n" "b" "f" "h" "d"))))
                              tokens)))
    (let ((order (answer (lambda (token)
                           (cond ((%command-option-p token "n" "donotassign") 0)
                                 ((%command-option-p token "b" "back") 1)
                                 ((%command-option-p token "f" "front") 2)
                                 ((%command-option-p token "h" "behindboundary") 3)
                                 ((%command-option-p token "d" "infrontofboundary") 4))))))
      (when order (%set-hatch-variable host "HPDRAWORDER" order))))
  tokens)

(defun %take-hatch-origin (host tokens hatching)
  "The current origin, a new one, or a corner of what is hatched, which stays for the next hatches."
  (when (%command-bricscad-p)
    ;; a point and nothing else, which stays; it is asked until it is given
    (loop
      (let* ((token (pop tokens)) (point (and token (%into-ucs (%command-token-point token)))))
        (cond (point
               (%report-edit-option "the origin of -HATCH" "Set new origin comes before the point"
                                    "the point follows Origin at once and is kept")
               (let ((new (%xy point)))
                 (unless (every #'= new (%xy (%sysvar-value host "HPORIGIN" '(0.0d0 0.0d0)))) (setf (hg-origin hatching) new))
                 (%set-hatch-variable host "HPORIGIN" new))
               (return))
              ((or (null token) (equal "" token)) (return)))))
    (return-from %take-hatch-origin tokens))
  (with-answers (tokens)
    (let ((way (answer (lambda (token)
                         (cond ((%command-option-p token "u" "usecurrent") :current)
                               ((%command-option-p token "s" "setnew") :new)
                               ((%command-option-p token "d" "default") :extents))))))
      (when way
        (%report-edit-option "the origin of -HATCH" "Set new origin comes before the point"
                             "the point follows Origin at once and is kept"))
      (case way
        (:current (%set-hatch-variable host "HPORIGINMODE" 0))
        (:new (let ((point (%into-ucs (%command-token-point (first tokens)))))
                (when point
                  (pop tokens)
                  (%set-hatch-variable host "HPORIGINMODE" 0)
                  (if (eq :yes (answer #'%yes-or-no))
                      (%set-hatch-variable host "HPORIGIN" (%xy point))
                      (setf (hg-origin hatching) (%xy point))))))
        (:extents (let ((corner (answer (lambda (token)
                                          (cond ((%command-option-p token "l" "left") 1)
                                                ((%command-option-p token "r" "right") 2)
                                                ((%command-option-p token "i" "topright") 3)
                                                ((%command-option-p token "e" "topleft") 4)
                                                ((%command-option-p token "c" "center") 5))))))
                    (%set-hatch-variable host "HPORIGINMODE" (or corner 1))
                    (when (eq :yes (answer #'%yes-or-no)) (setf (hg-origin hatching) :store)))))))
  tokens)

(defun %take-hatch-color (host tokens variable)
  "A colour of the palette, a true one or one of a book, \".\" for none of its own."
  (with-answers (tokens)
    (let ((color (cond ((%command-option-p (first tokens) "t" "truecolor")
                        (pop tokens)
                        (let ((true (answer (lambda (token) (and (%layer-true-color-number token) token)))))
                          (and true (concatenate 'string "RGB:" true))))
                       ((%command-option-p (first tokens) "co" "colorbook")
                        (pop tokens)
                        (let ((book (answer #'%answer-text)) (name (answer #'%answer-text)))
                          (and name (format nil "~A$~A" book name))))
                       (t (answer (lambda (token)
                                    (let ((word (string-upcase (%value-word token))) (*command-in-words* nil))
                                      (if (member word '("." "NONE") :test #'string=)
                                          (if (and (%command-bricscad-p) (string= variable "HPBACKGROUNDCOLOR")) "NONE" ".")
                                          (%cecolor-value word)))))))))
      (when color (%set-hatch-variable host variable color))))
  tokens)

(defun %take-hatch-layer (host tokens)
  (with-answers (tokens)
    (let ((layer (answer (lambda (token)
                           (cond ((string= "." token) ".")
                                 ((cador-find-table-record host :layer token) token))))))
      (when layer (%set-hatch-variable host "HPLAYER" layer))))
  tokens)

(defun %take-hatch-transparency (host tokens)
  (with-answers (tokens)
    (let ((new (answer (lambda (token)
                         (let ((number (%command-token-number token)) (word (string-upcase (%value-word token))))
                           (cond (number (and (<= 0 number 90) (princ-to-string (round number))))
                                 ((member word '("." "BYLAYER" "BYBLOCK") :test #'string=) word)))))))
      (when new (%set-hatch-variable host "HPTRANSPARENCY" new))))
  tokens)

;;; --- The boundaries -----------------------------------------------------------------------------------------------

(defun %first-loop-on-ray (loops point ray)
  "(values LOOP SIDE), the one of LOOPS and its span that are met first from POINT in the direction RAY, or in one of the
four of the axes."
  (let ((best nil) (found nil) (met nil))
    (dolist (way (if (eq ray :nearest) '((-1 0) (0 -1) (1 0) (0 1)) (list ray)) (values found met))
      (let ((span (list nil point (%v+ point (%v* 1d6 way)) 0.0d0)))
        (dolist (loop loops)
          (dolist (side (%loop-spans loop))
            (dolist (meeting (%spans-meet span side))
              (let ((distance (%distance-2d point meeting)))
                (when (or (null best) (< distance (- best 1d-9))) (setf best distance found loop met side))))))))))

(defun %loop-from (loop point)
  "LOOP begun at its corner POINT."
  (let* ((edges (area-loop-edges loop))
         (at (position-if (lambda (edge) (< (%distance-2d (area-edge-from edge) point) 1d-9)) edges)))
    (when at (setf (area-loop-edges loop) (append (nthcdr at edges) (subseq edges 0 at))))
    loop))

(defun %hatch-area (host point hatching)
  "The loops around POINT, the outer one alone when islands are not looked for: then the first curve on the way of the
ray must be on that one, which begins where the side met ends."
  (let ((loops (let ((*area-entities* (hg-set hatching))) (%area-loops host point))))
    (cond ((/= 0 (%sysvar-value host "HPISLANDDETECTIONMODE" 1)) (append loops (%text-loops host loops)))
          (loops (multiple-value-bind (loop side) (%first-loop-on-ray loops point (hg-ray hatching))
                   (when (eq loop (first loops)) (list (%loop-from loop (third side)))))))))

(defun %take-boundaries-away (host tokens hatching)
  "The objects whose loops go, or with Add come back; the rest of TOKENS. An area loses a loop only when that is picked:
the name of an object says nothing to it, as measured on AutoCAD."
  (let ((picked '()) (away t) (objects (hg-objects hatching)) (areas (hg-areas hatching)) (gone '()))
    (loop
      (let ((token (first tokens)))
        (cond ((or (null tokens) (%note-input-end token)) (return))
              ((equal "" token) (pop tokens) (return))
              ((%command-option-p token "a" "addboundaries") (pop tokens) (setf away nil))
              ((%command-option-p token "r" "removeboundaries") (pop tokens) (setf away t))
              (t (multiple-value-bind (entities rest) (%command-selection host (list token ""))
                   (declare (ignore rest))
                   (when (%command-token-point token) (setf picked (append entities picked)))
                   (pop tokens)
                   (setf gone (if away (append entities gone) (set-difference gone entities))))))))
    (flet ((gone-p (loop) (intersection picked (intersection gone (area-loop-sources loop)))))
      (setf (hg-objects hatching) (remove-if (lambda (object) (member object gone)) objects)
            (hg-areas hatching) (loop for loops in areas for left = (remove-if #'gone-p loops) when left collect left)))
    tokens))

(defun %boundary-loop-spans (loop)
  (if (area-loop-p loop) (%loop-spans loop) (%edge-spans-of (object-loop-edges loop))))

(defun %separate-parts (parts)
  "PARTS, lists of loops, in the hatches that they make when each area has its own: those inside another go with it."
  (let* ((outlines (mapcar (lambda (part) (%boundary-loop-spans (first part))) parts))
         (holders (loop for outline in outlines
                        collect (loop for other in outlines for index from 0
                                      when (and (not (eq other outline))
                                                (%inside-loops-p (list other) (second (first outline))))
                                        return index))))
    (loop for part in parts for holder in holders for index from 0
          unless holder
            collect (cons part (loop for inner in parts for its-holder in holders
                                     when (and its-holder
                                               (eql index (loop with at = its-holder for next = (nth at holders)
                                                                repeat (length parts)
                                                                while next do (setf at next) finally (return at))))
                                       collect inner)))))

;;; --- The hatch ----------------------------------------------------------------------------------------------------

(defun %hatch-corner (loops mode)
  "The corner 1 to 4, from the lower left one, or the middle 5 of what LOOPS take."
  (let ((boxes (loop for loop in loops append (mapcar #'%span-box (%exact-spans loop)))))
    (let ((left (reduce #'min boxes :key #'first)) (low (reduce #'min boxes :key #'second))
          (right (reduce #'max boxes :key #'third)) (high (reduce #'max boxes :key #'fourth)))
      (case mode
        (1 (list left low)) (2 (list right low)) (3 (list right high)) (4 (list left high))
        (t (list (/ (+ left right) 2) (/ (+ low high) 2)))))))

(defun %exact-spans (loop)
  "The sides of LOOP in short lines, so that their boxes are no larger than they are."
  (if (area-loop-p loop)
      (loop for (nil from to bulge) in (%loop-spans loop) append (%edge-spans-of (list (list from to bulge))))
      (%boundary-loop-spans loop)))

(defun %with-pattern-origin (data origin)
  "DATA with the lines of its pattern moved to ORIGIN."
  (let ((in-pattern nil))
    (loop for pair in data for code = (%code pair)
          when (eql 53 code) do (setf in-pattern t)
            collect (cond ((and in-pattern (eql 43 code)) (cons 43 (+ (cdr pair) (%num (first origin)))))
                          ((and in-pattern (eql 44 code)) (setf in-pattern nil)
                           (cons 44 (+ (cdr pair) (%num (second origin)))))
                          (t pair)))))

(defun %hatch-variable-text (host name)
  "The text of the variable NAME, or NIL when it says that the current value is used."
  (let ((text (%getvar-string host name ".")))
    (unless (member text '("" "." "use current" "none") :test #'string-equal) text)))

(defun %with-hatch-look (host data)
  "DATA with the layer, the colour and the transparency that the variables of hatches say."
  (let ((layer (%hatch-variable-text host "HPLAYER")) (color (%hatch-variable-text host "HPCOLOR"))
        (transparency (%hatch-variable-text host "HPTRANSPARENCY")))
    (loop for pair in data
          if (eql 8 (%code pair))
            collect (if (and layer (cador-find-table-record host :layer layer)) (cons 8 layer) pair)
            and append (and color (or (%color-text-groups color) (list (cons 62 256))))
            and append (cond ((null transparency) '())
                             ((string-equal "BYLAYER" transparency) (if (%command-bricscad-p) '() (list (cons 440 0))))
                             ((string-equal "BYBLOCK" transparency) (list (cons 440 +transparency-by-block+)))
                             (t (let ((percent (ignore-errors (parse-integer transparency))))
                                  (and percent (list (cons 440 (%transparency-group percent)))))))
          else collect pair)))

(defun %background-pairs (color)
  "The extended data of the COLOR behind the lines of a hatch: C2 before a true one, C3 before an index."
  (let* ((groups (and color (%color-text-groups color))) (true (cdr (assoc 420 groups))) (index (cdr (assoc 62 groups)))
         (number (cond (true (logior #xC2000000 true)) (index (logior #xC3000000 index))
                       ;; none, as BricsCAD writes it
                       ((%command-bricscad-p) #xC8000000))))
    (and number (list (cons 1071 (- number #x100000000)) (cons 1000 "") (cons 1000 "")))))

(defun %put-hatches-in-order (host hatches sources)
  "Draw HATCHES, those of one command, where HPDRAWORDER says: SOURCES are the objects around them."
  (let* ((mode (%sysvar-value host "HPDRAWORDER" 3))
         (where (case mode (1 :back) (2 :front) (3 (and sources :under)) (4 (and sources :above)))))
    (when where
      (let* ((block (if (%in-model-space-p host) "*Model_Space" "*Paper_Space")) (order (%drawn-order host block))
             (new (%move-in-order order hatches where sources)))
        (unless (every #'eq order new) (%set-drawn-order host block new))))))

(defun %boundary-kept (host loops)
  "Draw a polyline around each of LOOPS, the last one first on AutoCAD; ((LOOP . POLYLINE) ...)."
  (loop for loop in (if (%command-bricscad-p) loops (reverse loops))
        for pairs = (if (area-loop-p loop)
                        (and (%area-loop-polyline-p loop) (%area-loop-pairs loop))
                        (and (object-loop-closed loop) (notany #'fourth (object-loop-edges loop))
                             (loop for (from nil bulge) in (object-loop-edges loop) collect (cons from bulge))))
        when pairs
          collect (progn (%command-entity host (%polyline-from-pairs host pairs)) (cons loop (%entlast-entity host)))))

(defun %settle-hatch-origin (host loops hatching)
  "Find the origin of the hatches of LOOPS, one for all of them, and store it when that was asked."
  (let* ((mode (%sysvar-value host "HPORIGINMODE" 0)) (given (hg-origin hatching))
         (origin (cond ((consp given) given)
                       ((and (integerp mode) (<= 1 mode 5)) (%hatch-corner loops mode))
                       ;; V27 keeps the origin and does nothing with it
                       ((and (%command-bricscad-p) (not (%old-bricscad-hatch-p))) (list 0.0d0 0.0d0))
                       (t (%xy (%sysvar-value host "HPORIGIN" '(0.0d0 0.0d0)))))))
    (when (eq :store given)
      (%set-hatch-variable host "HPORIGIN" origin) (%set-hatch-variable host "HPORIGINMODE" 0))
    (setf (hg-origin hatching) origin)))

(defun %hatch-out-of-ucs (host data)
  "DATA of a hatch in the UCS, in the world. The angle that was given stays; those of the lines are in the first turn on
AutoCAD, a turn less than nothing on BricsCAD when they have changed (probe-hatches-in-a-ucs.lsp)."
  (loop for pair in (%moved-groups host data (%frame-motion *command-ucs*))
        for old in data
        collect (case (%code pair)
                  (52 (cons 52 (cdr old)))
                  (53 (let ((angle (%num (cdr pair))))
                        (cond ((= angle (%num (cdr old))) old)
                              (t (let ((angle (mod angle (* 2 pi))))
                                   (cons 53 (if (%command-bricscad-p) (- angle (* 2 pi)) angle)))))))
                  (t pair))))

(defun %make-hatch (host loops points hatching name scale angle)
  "Hatch the area of LOOPS, in which POINTS were given; the hatch."
  (let* ((associative (and (null (hg-temporary hatching)) (eql 1 (%sysvar-value host "HPASSOC" 1))))
         (kept (and (eql 1 (%sysvar-value host "HPBOUNDRETAIN" 0)) (let ((*command-draws* t)) (%boundary-kept host loops))))
         (gradient (eq :gradient name)) (origin (hg-origin hatching)))
    ;; it belongs to the polylines that are kept
    (when associative
      (loop for (loop . polyline) in kept
            do (if (area-loop-p loop)
                   (setf (area-loop-sources loop) (list polyline))
                   (setf (object-loop-sources loop) (list polyline)))))
    (let ((data (%with-pattern-origin
                 (%with-hatch-look host (%hatch-data host loops (if gradient "SOLID" name) scale angle associative points))
                 origin))
          (background (%hatch-variable-text host "HPBACKGROUNDCOLOR")))
      (when gradient
        ;; it is a solid hatch of an odd name
        (setf data (append (loop for pair in (ldiff data (member 450 data :key #'%code))
                                 collect (if (and (eql 2 (%code pair)) (not (%command-bricscad-p)))
                                             (cons 2 "SOLID,_O")
                                             pair))
                           (%gradient-of-command host))))
      (cond ((%command-bricscad-p)
             (loop for (application pairs)
                     in (funcall (if (%old-bricscad-hatch-p) #'reverse #'identity)
                                 `(("ACAD" ((1010 . ,(%xyz (%xy (%sysvar-value host "HPORIGIN" '(0.0d0 0.0d0)))))))
                                   ("HATCHBACKGROUNDCOLOR" ,(%background-pairs background))))
                   do (setf data (%put-xdata host data application pairs))))
            ((and background (not gradient) (not (%solid-pattern-p name)))
             (setf data (%put-xdata host data "HATCHBACKGROUNDCOLOR" (%background-pairs background)))))
      (when (eql 1 (%sysvar-value host "HPANNOTATIVE" 0))
        (setf data (%put-xdata host data "AcadAnnotative" (%annotative-mark t))))
      (unless (%command-bricscad-p)
        (setf data (%put-gradient-indexes host data)
              data (%put-xdata host data "ACAD" (list (cons 1010 (%xyz origin))))))
      (multiple-value-bind (hatch ename) (%command-entity host (if *command-ucs* (%hatch-out-of-ucs host data) data))
        (when hatch
          (%associate host hatch)
          (when (eql 1 (%sysvar-value host "HPANNOTATIVE" 0))
            (clautolisp.autolisp-host:host-annotate-object host ename nil))
          hatch)))))

(defun %loop-objects (loop) (if (area-loop-p loop) (area-loop-sources loop) (object-loop-sources loop)))

(defun %draw-hatch-boundary (host tokens hatching)
  "draW boundary: whether it is kept, and the points of a polyline, as often as wanted."
  (when (or (null tokens) (%note-input-end (first tokens))) (return-from %draw-hatch-boundary tokens))
  (let ((retained (%yes-answer-p (pop tokens))))
    ;; as measured, that stays: the next hatches are not associative either
    (unless retained (%set-hatch-variable host "HPASSOC" 0))
    (loop
      (cond ((or (null tokens) (%note-input-end (first tokens))) (return))
            ((%command-token-point (first tokens))
             (let ((before (host-entlast host)))
               (setf tokens (%cmd-pline host tokens))
               (let ((entity (%entlast-entity host)))
                 (unless (or (equal before (host-entlast host)) (null entity))
                   (unless retained (push entity (hg-temporary hatching)))
                   (when (%closed-boundary-p entity) (push entity (hg-objects hatching)))))))
            (t (when (equal (first tokens) "") (pop tokens)) (return))))
    tokens))

(defun %cmd-hatch (host tokens &optional gradient)
  "HATCH / -HATCH: internal points and options until a RETURN. With GRADIENT it begins with that of the variables GF..."
  (multiple-value-bind (name scale angle) (%hatch-settings host)
    (when gradient (setf name :gradient))
    (let ((hatching (make-hatching)) (*hatch-style* nil)
          (*seen-in-frame* (and *command-ucs* (cons (%frame-inverse *command-ucs*) (make-hash-table :test #'eq)))) (retained (%sysvar-value host "HPBOUNDRETAIN" 0)))
      (loop
        (let ((token (first tokens)))
          (cond ((null tokens) (return))
                ((equal token "") (pop tokens) (return))
                ((%command-token-point token)
                 (pop tokens)
                 (let* ((point (%xy (%into-ucs (%command-token-point token)))) (loops (%hatch-area host point hatching)))
                   (when loops
                     (push loops (hg-areas hatching))
                     ;; one point for each loop, but for those around texts
                     (dolist (loop loops) (unless (area-loop-text loop) (push point (hg-points hatching)))))))
                ((%command-option-p token "p" "properties")
                 (multiple-value-setq (name scale angle tokens) (%take-pattern host (rest tokens)))
                 ;; they stay, also when no hatch is made
                 (unless (eq :gradient name) (%set-hatch-settings host name scale angle)))
                ((%command-option-p token "s" "select" "selectobjects")
                 (multiple-value-bind (entities rest) (%command-selection host (rest tokens))
                   (setf tokens rest)
                   (dolist (e entities) (pushnew e (hg-objects hatching)))))
                ((%command-option-p token "w" "draw" "drawboundary")
                 (%report-edit-option "draW boundary of -HATCH" "the boundary is drawn with the options of PLINE"
                                      "there is no such option")
                 (setf tokens (if (%command-bricscad-p) (rest tokens) (%draw-hatch-boundary host (rest tokens) hatching))))
                ((and (%command-bricscad-p) (%command-option-p token "u" "undo"))
                 (pop tokens) (%take-last-boundary-away hatching))
                ((if (%command-bricscad-p)
                     (%command-option-p token "r" "removeboundaries")
                     (%command-option-p token "b" "removeboundaries"))
                 (pop tokens)
                 (%report-edit-option "remove boundaries of -HATCH" "the option is _B" "the option is _R")
                 (if (or (hg-objects hatching) (hg-areas hatching))
                     (setf tokens (%take-boundaries-away host tokens hatching))
                     (%say "No boundary has been created, or there is none to remove.")))
                ((%command-option-p token "an" "annotative")
                 (setf tokens (%say-yes-or-no host (rest tokens) "HPANNOTATIVE")))
                ((%command-option-p token "a" "advanced")
                 (setf tokens (%take-advanced-hatch-options host (rest tokens) hatching)))
                ((or (%command-option-p token "dr" "draworder") (and (%command-bricscad-p) (%command-option-p token "d" "draworder")))
                 (setf tokens (%take-hatch-order host (rest tokens))))
                ((%command-option-p token "o" "origin") (setf tokens (%take-hatch-origin host (rest tokens) hatching)))
                ((and (not (%old-bricscad-hatch-p)) (%command-option-p token "co" "hatchcolor"))
                 (setf tokens (%take-hatch-color host (%take-hatch-color host (rest tokens) "HPCOLOR") "HPBACKGROUNDCOLOR")))
                ((or (%command-option-p token "la" "layer") (and (%command-bricscad-p) (%command-option-p token "l" "layer")))
                 (setf tokens (%take-hatch-layer host (rest tokens)) (hg-layer hatching) t))
                ((%command-option-p token "t" "transparency") (setf tokens (%take-hatch-transparency host (rest tokens)) (hg-transparency hatching) t))
                ;; BricsCAD asks again
                ((%command-bricscad-p) (pop tokens))
                (t (return)))))
      (let* ((loops (funcall '%loops-with-depths (%object-loops host (reverse (hg-objects hatching)))))
             (areas (reverse (hg-areas hatching))) (points (reverse (hg-points hatching)))
             (parts (append (mapcar #'list loops) areas)))
        (when parts (%settle-hatch-origin host (append loops (apply #'append areas)) hatching))
        (let ((hatches
                (flet ((made (loops points) (%make-hatch host loops points hatching name scale angle)))
                  (cond ((null parts) '())
                        ((and (eql 1 (%sysvar-value host "HPSEPARATE" 0)) (rest parts))
                         (loop with outer = (remove-if #'area-loop-text (apply #'append areas))
                               for hatch in (%separate-parts parts) for loops = (apply #'append hatch)
                               do (dolist (part (rest hatch))
                                    ;; an area inside another is not at the outside
                                    (when (area-loop-p (first part)) (setf (area-loop-depth (first part)) 2)))
                               collect (made loops (loop for loop in loops
                                                         for at = (and (area-loop-p loop) (null (area-loop-text loop))
                                                                       (position loop outer))
                                                         for point = (and at (nth at points))
                                                         when point collect point))))
                        (t (list (made (append loops (apply #'append areas)) points)))))))
          (%put-hatches-in-order host (remove nil hatches)
                                 (loop for part in parts append (loop for loop in part append (%loop-objects loop)))))
        (when (and parts (not (eq :gradient name))) (%set-hatch-settings host name scale angle)))
      (dolist (entity (hg-temporary hatching)) (%entity-delete host entity))
      (when (%old-bricscad-hatch-p) (%set-hatch-variable host "HPBOUNDRETAIN" retained))
      (when (and (%command-bricscad-p) (not (%old-bricscad-hatch-p)))
        ;; for this command alone
        (when (hg-layer hatching) (%set-hatch-variable host "HPLAYER" "."))
        (when (hg-transparency hatching) (%set-hatch-variable host "HPTRANSPARENCY" ".")))))
  tokens)

(define-cador-command '("HATCH" "-HATCH" "BHATCH" "-BHATCH") '%cmd-hatch)

(defun %cmd-gradient (host tokens) (%cmd-hatch host tokens t))
(define-cador-command "-GRADIENT" '%cmd-gradient)
