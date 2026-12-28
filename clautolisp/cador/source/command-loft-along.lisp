;;;; command-loft-along.lisp -- the sides that LOFT makes along a path, along guides, and to a point.
;;;;
;;;; Measured on 2026-12-28 on AutoCAD 2022, whose files say it all, and BricsCAD V25: probes/sunset/probe-loft-along-and-to-points.lsp and -2.

(in-package #:clautolisp.cador)

(defun %mix (weights terms)
  "The sum of the lists of numbers TERMS, each as often as WEIGHTS say."
  (reduce (lambda (one other) (mapcar #'+ one other)) (loop for weight in weights for term in terms collect (mapcar (lambda (x) (* weight x)) term))))

(defun %cubic-weights (x)
  "How much of the point and of the way at the beginning, and of those at the end, a cubic has at X; and as a second value how fast these change."
  (let* ((x2 (* x x)) (x3 (* x2 x)))
    (values (list (+ (* 2 x3) (* -3 x2) 1) (+ x3 (* -2 x2) x) (- (* 3 x2) (* 2 x3)) (- x3 x2))
            (list (* 6 (- x2 x)) (+ (* 3 x2) (* -4 x) 1) (* 6 (- x x2)) (- (* 3 x2) (* 2 x))))))

(defun %interval-with (places at)
  "The number of the one of PLACES, a list, that the piece with AT begins at."
  (max 0 (min (- (length places) 2) (1- (or (position-if (lambda (place) (< at place)) places) (length places))))))

;;; --- along a path ---------------------------------------------------------------------------------------------------------

;;; Measured: each section is where the path goes through its plane, and need be neither square to it nor around it. Its places are taken as they
;;; are seen from the path there, go over to those of the next section by the parameter of the path, and are carried back. AutoCAD 2022: between
;;; two sections evenly; through more of them along polynomials of the fifth degree, whose way at a section is that from the one before it to the
;;; one after it, and at the ends that to the next one. BricsCAD V25: along the cubics whose second derivative goes on at the sections and is
;;; none at the ends; and between two sections at the ends of a line that does not stand on them around their middles, slowly at first and at last.

(defun %section-weights (places kind)
  "A function from a place to (values WEIGHTS RATES): how much of each of the sections at PLACES there is there, and how fast that changes. KIND is
:EVEN, :SLOW, :FIFTH or :CUBIC."
  (let* ((count (length places)) (units (loop for i below count collect (loop for k below count collect (if (= i k) 1.0d0 0.0d0))))
         (sizes (loop for (from to) on places while to collect (- to from)))
         (chords (loop for (one other) on units for size in sizes collect (%mix (list (/ -1 size) (/ size)) (list one other))))
         (none (make-list count :initial-element 0.0d0)) (ways '()) (bends '()))
    (ecase kind
      ((:even :slow))
      (:fifth
       (flet ((ends (inner) (append (list (first chords)) inner (last chords))))
         (setf ways (ends (loop for (one other) on units for (nil nil next) on units for (before after) on sizes while after
                                do (progn other) collect (%mix (list (/ -1 (+ before after)) (/ (+ before after))) (list one next))))
               bends (append (list none)
                             (loop for (one other) on chords for (before after) on sizes while after
                                   collect (%mix (list (/ -1 (+ before after)) (/ (+ before after))) (list one other)))
                             (list none)))))
      (:cubic
       ;; the second derivatives, from one end to the other and back
       (let ((rows '()) (seconds (list none)))
         (loop for (one other) on chords for (before after) on sizes while after
               do (destructuring-bind (&optional (share 0.0d0) (right none)) (first rows)
                    (let ((size (- (* 2 (+ before after)) (* before share))))
                      (push (list (/ after size) (%mix (list (/ 6 size) (/ -6 size) (/ (- before) size)) (list other one right))) rows))))
         (loop for (share right) in rows do (push (%mix (list 1 (- share)) (list right (first seconds))) seconds))
         (push none seconds)
         (setf ways (append (loop for chord in chords for size in sizes for (one other) on seconds
                                  collect (%mix (list 1 (* size -1/3) (* size -1/6)) (list chord one other)))
                            (let ((size (first (last sizes)))) (list (%mix (list 1 (* size 1/6)) (list (first (last chords)) (first (last seconds 2)))))))))))
    (lambda (at)
      (let* ((i (%interval-with places at)) (size (nth i sizes)) (x (/ (- at (nth i places)) size)) (one (nth i units)) (other (nth (1+ i) units)))
        (flet ((sum (weights terms) (%mix weights terms)))
          (ecase kind
            (:even (values (sum (list (- 1 x) x) (list one other)) (nth i chords)))
            ((:slow :cubic)
             (multiple-value-bind (weights rates) (%cubic-weights x)
               (let ((from (if ways (nth i ways) none)) (to (if ways (nth (1+ i) ways) none)))
                 (destructuring-bind (a b c d) weights
                   (destructuring-bind (da db dc dd) rates
                     (values (sum (list a (* size b) c (* size d)) (list one from other to))
                             (sum (list (/ da size) db (/ dc size) dd) (list one from other to))))))))
            (:fifth
             (let ((terms (list one (nth i ways) (nth i bends) (nth (1+ i) bends) (nth (1+ i) ways) other)) (powers (loop for k to 5 collect (expt x k))) (scales (list 1 size (* size size) (* size size) size 1)))
               (flet ((value (factors) (loop for factor in factors for power in powers sum (* factor power)))
                      (rate (factors) (loop for factor in (rest factors) for power in powers for k from 1 sum (* k factor power))))
                 (let ((factors '((1 0 0 -10 15 -6) (0 1 0 -6 8 -3) (0 0 1/2 -3/2 3/2 -1/2) (0 0 0 1/2 -1 1/2) (0 0 0 -4 7 -3) (0 0 0 10 -15 6))))
                   (values (sum (mapcar (lambda (own scale) (* scale (value own))) factors scales) terms)
                           (sum (mapcar (lambda (own scale) (* scale (/ size) (rate own))) factors scales) terms))))))))))))

(defun %weighted-curve (weights curves) (apply #'%curve-sum (mapcar #'list weights curves)))

(defun %place-through-plane (edge point normal)
  "The part of the way of EDGE where it goes through the plane through POINT with NORMAL, the nearest one to POINT; or NIL."
  (let ((found '()) (count 256))
    (flet ((height (part) (%dot-product normal (%v- (%redge-at edge part) point))))
      (loop for i to count for part = (/ i (float count 1.0d0)) for before = nil then height for height = (height part)
            do (cond ((< (abs height) 1d-8) (push part found))
                     ((and before (<= 1d-8 (abs before)) (minusp (* before height)))
                      (let ((low (- part (/ 1.0d0 count))) (high part) (sign (signum before)))
                        (loop repeat 60 do (let ((middle (/ (+ low high) 2))) (if (plusp (* sign (height middle))) (setf low middle) (setf high middle))))
                        (push (/ (+ low high) 2) found)))))
      (when found (reduce (lambda (one other) (if (< (%vlen (%v- (%redge-at edge other) point)) (%vlen (%v- (%redge-at edge one) point))) other one)) (nreverse found))))))

(defun %loops-in-step (loops normals ways)
  "The chains of edges, in step with each other, of sections with the LOOPS, which go to the left about WAYS when they are closed; a line or another open
curve has no normal among NORMALS. Or NIL."
  (if (first normals)
      (%smooth-chains loops normals ways)
      (%chains-in-step (loop with before = nil for loop in loops collect (setf before (if before (%chain-in-step loop before) loop))) nil)))

(defun %by-the-slower (chain)
  "The edges of CHAIN, the pieces of one closed curve, as curves that go along it, where two of them meet, as fast as on the slower one."
  (let ((lengths (mapcar #'%redge-length chain)))
    (loop for edge in chain for length in lengths for before = (first (last lengths)) then own for own = length for (nil next) on lengths
          collect (let ((length length) (edge edge) (one (min length before)) (other (min length (or next (first lengths)))))
                    (flet ((node (at)
                             (multiple-value-bind (weights rates) (%cubic-weights at)
                               (let* ((terms (list 0 one length other)) (part (/ (reduce #'+ (mapcar #'* weights terms)) length)) (rate (/ (reduce #'+ (mapcar #'* rates terms)) length)))
                                 (values (%redge-at edge part) (%v* rate (%redge-way edge part)))))))
                      (let ((*nearness-of-nodes* 1d-6)) (%curve-redge (%scurve-of-nodes (%nodes-along #'node (list 0.0d0 0.5d0 1.0d0))))))))))

(defun %caps-of-chains (chains ups &key (low t) (high t))
  "The ends of a solid, the top one first, with the CHAINS and their normals UPS along the way."
  (append (when high (list (%plane-face (redge-from (first (first (last chains)))) (first (last ups)) (list (first (last chains))))))
          (when low (list (%plane-face (redge-from (first (first chains))) (%v* -1 (first ups)) (list (%reversed-loop (first chains))))))))

(defun %faces-along-path (edge loops normals planes &key caps)
  "The sides through the sections with LOOPS, NORMALS and PLANES (POINT NORMAL) along the path EDGE, after the ends when CAPS; or NIL and why not."
  (let ((stations (loop for (point normal) in planes collect (if normal (%place-through-plane edge point normal) (%nearest-part edge point)))))
    (when (some #'null stations) (return-from %faces-along-path (values nil :beside)))
    (when (apply #'> stations) (setf edge (%reversed-redge edge) stations (mapcar (lambda (part) (- 1 part)) stations)))
    (unless (apply #'< stations) (return-from %faces-along-path (values nil :beside)))
    (let* ((stations (mapcar (lambda (part) (float part 1.0d0)) stations)) (motion (%path-motion edge)) (first (first stations)) (last (first (last stations))) (whole (- last first))
           (two (null (rest (rest stations)))) (ahead (%redge-direction edge 0)) (bricscad (%command-bricscad-p))
           ;; from section to section, but not straight through their middles
           (aside (and two (%straight-p edge) (< first 1d-7) (< (- 1 last) 1d-7)
                       (not (loop for loop in loops for normal in normals for end in (list (redge-from edge) (redge-to edge))
                                  always (and (< (%vlen (%v- (%middle-of-outline loop) end)) 1d-7)
                                              (or (null normal) (< (%vlen (%cross-product (%redge-direction edge 0) normal)) 1d-7)))))))
           (weights (%section-weights stations (cond ((not two) (if bricscad :cubic :fifth)) ((and bricscad aside) :slow) (t :even))))
           (frames (loop for part in stations
                         collect (multiple-value-bind (point way turned) (funcall motion part)
                                   (declare (ignore way))
                                   (list point turned (mapcar turned '((1.0d0 0.0d0 0.0d0) (0.0d0 1.0d0 0.0d0) (0.0d0 0.0d0 1.0d0))))))))
      (flet ((seen (loop frame)
               (destructuring-bind (point turned axes) frame
                 (declare (ignore turned))
                 (flet ((back (v) (mapcar (lambda (axis) (%dot-product axis v)) axes)))
                   (loop for one in loop collect (%mapped-redge one (lambda (p) (back (%v- p point))) #'back)))))
             (carried (chain frame)
               (destructuring-bind (point turned axes) frame
                 (declare (ignore axes))
                 (loop for one in chain collect (%mapped-redge one (lambda (p) (%v+ point (funcall turned p))) turned)))))
        (when aside (%report-lofted "LOFT with a line beside the sections as the path" "a section changes evenly into the next one" "it changes slowly at both ends"))
        (unless two (%report-lofted "LOFT with a path through more than two sections" "the sides go along polynomials of the fifth degree" "they go along cubics with an even second derivative"))
        (multiple-value-bind (chains ups)
            (%loops-in-step (mapcar #'seen loops frames)
                            (loop for normal in normals for (nil nil axes) in frames collect (and normal (mapcar (lambda (axis) (%dot-product axis normal)) axes)))
                            (make-list (length loops) :initial-element ahead))
          (unless chains (return-from %faces-along-path (values nil :smooth)))
          ;; measured: on AutoCAD a circle that is cut opposite to corners is as fast there as on the slower side
          (unless bricscad
            (setf chains (loop for loop in loops for chain in chains collect (if (and (rest chain) (null (rest loop)) (%whole-redge-p (first loop))) (%by-the-slower chain) chain))))
          (let* ((sets (apply #'mapcar (lambda (&rest edges) (%all-in-step (mapcar #'%curve-of-edge edges))) chains))
                 (spots (loop for curves in sets
                              append (loop for i below 4 collect (loop for curve in curves collect (values (%scurve-values curve (* i 1/4 (%scurve-total curve))))))))
                 (size (loop for spot in spots maximize (loop for vector in spot maximize (%vlen vector))))
                 (places
                   (%places-between
                    (remove-duplicates (sort (append (copy-list stations)
                                                     (when (redge-curve edge)
                                                       (let ((knots (scurve-places (redge-curve edge))) (total (%scurve-total (redge-curve edge))))
                                                         (when (< (length knots) 64) (loop for knot across knots for part = (/ knot total) when (< first part last) collect part)))))
                                             #'<)
                                       :test (lambda (one other) (< (abs (- one other)) 1d-9)))
                    (lambda (part)
                      (multiple-value-bind (point way turned turning) (funcall motion part)
                        (multiple-value-bind (shares rates) (funcall weights part)
                          (loop for spot in spots for vector = (%mix shares spot)
                                collect (list (%v+ point (funcall turned vector)) (%v+ way (%v+ (funcall turning vector) (funcall turned (%mix rates spot)))))))))
                    (* 4d-6 (+ size (%vlen (%v- (%redge-at edge last) (%redge-at edge first)))))))
                 (faces (loop for curves in sets
                              collect (loop for part in places
                                            for (curve ways)
                                              = (multiple-value-bind (point way turned turning) (funcall motion part)
                                                  (multiple-value-bind (shares rates) (funcall weights part)
                                                    (let ((near (%weighted-curve shares curves)) (changing (%weighted-curve rates curves)))
                                                      (flet ((both (a b) (%v* whole (%v+ (funcall turning a) (funcall turned b)))))
                                                        (list (%scurve-mapped near (lambda (p) (%v+ point (funcall turned p))) turned)
                                                              (make-space-curve :places (scurve-places near) :closed (scurve-closed near)
                                                                                :points (map 'simple-vector (lambda (a b) (%v+ (%v* whole way) (both a b))) (scurve-points near) (scurve-points changing))
                                                                                :ways (map 'simple-vector #'both (scurve-ways near) (scurve-ways changing))))))))
                                            collect curve into all collect ways into fast
                                            finally (return (%lofted-face (mapcar (lambda (part) (/ (- part first) whole)) places) all fast 1)))))
                 (chains (mapcar #'carried chains frames)) (ups (and ups (loop for up in ups for (nil turned) in frames collect (funcall turned up)))))
            (append (when caps (%caps-of-chains chains ups)) (%rails-sides faces chains (and (first normals) t)))))))))

;;; --- along guides ---------------------------------------------------------------------------------------------------------

;;; Measured: between two sections a place goes along a cubic, with ways at the sections that are those of the guides at the guides; what a guide
;;; is away from its own cubic is added. One guide moves the whole section. AutoCAD 2022: on an outline without corners the guides are at
;;; even steps of the parameter, as fast there as on the slower side, and what they move goes over from one to the next along cubics, whose slope at
;;; one is half of the way between its neighbours. Everywhere else, and on BricsCAD V25 always, it goes over evenly with the length.

(defun %guide-on-chain (guide chain)
  "(PART NUMBER PLACE): where the edge GUIDE is on CHAIN, which has it on its edge NUMBER at PLACE; or NIL."
  (labels ((on (part)
             ;; (FAR NUMBER PLACE)
             (let ((point (%redge-at guide part)) (best nil))
               (loop for edge in chain for number from 0
                     do (multiple-value-bind (place far) (%nearest-part edge point) (when (or (null best) (< far (- (first best) 1d-12))) (setf best (list far number place)))))
               best))
           (good (part) (let ((found (on part))) (when (< (first found) 1d-6) (cons part (rest found))))))
    (or (good 0.0d0) (good 1.0d0)
        (let* ((count 64) (far (loop for i to count collect (first (on (/ i (float count 1.0d0)))))) (best (position (reduce #'min far) far))
               (low (/ (max 0 (1- best)) (float count 1.0d0))) (high (/ (min count (1+ best)) (float count 1.0d0))) (share (/ (- (sqrt 5.0d0) 1) 2)))
          (loop repeat 70
                do (let ((a (- high (* share (- high low)))) (b (+ low (* share (- high low))))) (if (< (first (on a)) (first (on b))) (setf high b) (setf low a))))
          (good (/ (+ low high) 2))))))

(defun %guided-places (guides found)
  "The places of the sections, from 0 to 1, and for each of GUIDES a function from a place to (values POINT WAY). FOUND has for each guide its part at each
section."
  (declare (ignorable guides))
  (let* ((shares (loop for parts in found collect (let ((from (first parts)) (to (first (last parts)))) (mapcar (lambda (part) (/ (- part from) (- to from))) parts))))
         (places (apply #'mapcar (lambda (&rest own) (/ (reduce #'+ own) (length own))) shares)))
    (values places
            (loop for guide in guides for parts in found
                  collect (let* ((guide guide) (parts parts) (sizes (loop for (a b) on places while b collect (- b a)))
                                 (chords (loop for (a b) on parts while b for size in sizes collect (/ (- b a) size)))
                                 (inner (loop for (one other) on chords while other for (before after) on sizes collect (/ (+ (* after one) (* before other)) (+ before after))))
                                 (slopes (if inner
                                             (append (list (- (* 2 (first chords)) (first inner))) inner (list (- (* 2 (first (last chords))) (first (last inner)))))
                                             (list (first chords) (first chords)))))
                            (lambda (at)
                              (let* ((i (%interval-with places at)) (size (nth i sizes)) (x (/ (- at (nth i places)) size)) (terms (list (nth i parts) (* size (nth i slopes)) (nth (1+ i) parts) (* size (nth (1+ i) slopes)))))
                                (multiple-value-bind (weights rates) (%cubic-weights x)
                                  (let ((part (max 0 (min 1 (reduce #'+ (mapcar #'* weights terms))))) (rate (/ (reduce #'+ (mapcar #'* rates terms)) size)))
                                    (values (%redge-at guide part) (%v* rate (%redge-way guide part))))))))))))

(defun %chord-ways (places curves)
  "The ways of the rails at PLACES along CURVES: from the one before to the one after, and at the ends to the next one."
  (append (loop for (one nil next) on (cons nil curves) for (from nil to) on (cons nil places) while next
                for before = (or one (first curves)) for low = (or from (first places))
                collect (let ((size (- to low))) (%curve-sum (list (/ -1 size) before) (list (/ size) next))))
          (destructuring-bind ((one other) (from to)) (list (last curves 2) (last places 2)) (list (%curve-sum (list (/ -1 (- to from)) one) (list (/ (- to from)) other))))))

(defun %arcs-between (chains spots)
  "The CHAINS, each one closed curve, cut at the places SPOTS of the guides on them, beginning at the first one."
  (loop for (edge) in chains for places in spots
        collect (let* ((from (first places)) (stops (append (list 0.0d0) (mapcar (lambda (place) (mod (- place from) 1)) (rest places)) (list 1.0d0))) (conic (redge-centre edge))
                       (edge (if conic edge (%curve-redge (%scurve-twice (%curve-of-edge edge))))) (scale (if conic 1 1/2)))
                  (unless (apply #'< stops) (return nil))
                  (loop for (a b) on stops while b collect (%redge-part edge (* scale (+ from a)) (* scale (+ from b)))))))

(defun %round-guided (chains spots)
  "The CHAINS, each one closed curve, as curves whose parameter goes from 0 to 1 and that have the guides at even steps, beginning at the first one; SPOTS
has for each chain the places of the guides on it. NIL when they do not follow one another in the same order."
  (let ((count (length (first spots))))
    (loop for (edge) in chains for places in spots
          collect (let* ((from (first places)) (later (mapcar (lambda (place) (mod (- place from) 1)) (rest places))) (stops (append (list 0.0d0) later (list 1.0d0))))
                    (unless (apply #'< stops) (return nil))
                    (if (= 1 count)
                        (let* ((curve (%curve-of-edge edge)) (total (%scurve-total curve)))
                          (if (or (< from 1d-9) (< (- 1 from) 1d-9))
                              curve
                              (let ((part (%scurve-part curve (* from total) (* (1+ from) total)))) (setf (scurve-closed part) t) part)))
                        (let* ((arcs (first (%arcs-between (list (list edge)) (list places)))) (rates (mapcar (lambda (arc) (* count (%redge-length arc))) arcs)) (ends (min (first rates) (first (last rates)))))
                          (%one-by-length arcs (loop for i to count collect (/ i (float count 1.0d0)))
                                          (append (list ends) (loop for (a b) on rates while b collect (min a b)) (list ends)))))))))

(defun %scurve-twice (curve)
  "The closed CURVE gone along twice, for parts of it over its beginning."
  (let* ((total (%scurve-total curve)) (count (1- (length (scurve-places curve)))))
    (flet ((node (i place) (list place (svref (scurve-points curve) i) (svref (scurve-ways curve) i))))
      (%scurve-of-nodes (append (loop for i below count collect (node i (svref (scurve-places curve) i)))
                                (loop for i to count collect (node i (+ total (svref (scurve-places curve) i)))))))))

(defun %step-weights (count)
  "A function from the number of one of COUNT guides at even steps around, and a place from 0 to 1, to how much of it there is there and how fast that
changes, along cubics."
  (lambda (number at)
    (let* ((m (min (1- count) (floor (* count at)))) (x (- (* count at) m)))
      (flet ((is (i) (if (= number (mod i count)) 1.0d0 0.0d0)))
        (cond ((= 1 count) (values 1.0d0 0.0d0))
              (t (multiple-value-bind (weights rates) (%cubic-weights x)
                   (let ((terms (list (is m) (/ (- (is (1+ m)) (is (1- m))) 2) (is (1+ m)) (/ (- (is (+ m 2)) (is m)) 2))))
                     (values (reduce #'+ (mapcar #'* weights terms)) (* count (reduce #'+ (mapcar #'* rates terms))))))))))))

(defun %corner-weights (chain corners closed)
  "For each corner of CHAIN, one more than edges, how much of each guide there is; the guides are at CORNERS, numbers, or one of them anywhere."
  (let* ((lengths (mapcar #'%redge-length chain)) (count (length chain)) (at (append (list 0.0d0) (loop with sum = 0.0d0 for length in lengths collect (incf sum length)))) (whole (first (last at))))
    (loop for corner to count
          collect (if (null (rest corners))
                      (list 1.0d0)
                      (let* ((place (nth corner at)) (order (sort (loop for own in corners for i from 0 collect (cons (nth own at) i)) #'< :key #'car))
                             (before (find-if (lambda (one) (<= (car one) place)) order :from-end t)) (after (find-if (lambda (one) (<= place (car one))) order)))
                        (when closed
                          (unless before (let ((last (first (last order)))) (setf before (cons (- (car last) whole) (cdr last)))))
                          (unless after (setf after (cons (+ whole (car (first order))) (cdr (first order))))))
                        (let* ((before (or before after)) (after (or after before)) (share (if (< (- (car after) (car before)) 1d-12) 0.0d0 (/ (- place (car before)) (- (car after) (car before))))))
                          (loop for i below (length corners) collect (+ (if (= i (cdr before)) (- 1 share) 0.0d0) (if (= i (cdr after)) share 0.0d0)))))))))

(defun %faces-along-guides (guides loops normals &key caps)
  "The sides through the sections with LOOPS and NORMALS along the edges GUIDES, after the ends when CAPS; or NIL and why not."
  (let* ((closed (and (first normals) t)) (bricscad (%command-bricscad-p)) (middles (mapcar #'%middle-of-outline loops)))
    (multiple-value-bind (chains ups)
        (%loops-in-step loops normals (loop for tail on middles for (one other) = tail for last = nil then way for way = (if other (%v- other one) last) collect way))
      (unless chains (return-from %faces-along-guides (values nil :smooth)))
      (when (and closed (every #'%rounded-p chains)) (setf chains (mapcar #'%rounded-as-one chains)))
      (let* ((round (and closed (every (lambda (chain) (and (null (rest chain)) (%smooth-end-p (%curve-of-edge (first chain))))) chains)))
             ;; for each guide, for each section (PART NUMBER PLACE)
             (found (loop for guide in guides collect (loop for chain in chains collect (or (%guide-on-chain guide chain) (return-from %faces-along-guides (values nil :guide)))))))
        (loop for own on found for guide on guides
              do (when (apply #'> (mapcar #'first (first own)))
                   (setf (first own) (loop for (part . more) in (first own) collect (cons (- 1 part) more)) guides (substitute (%reversed-redge (first guide)) (first guide) guides)))
                 (unless (apply #'< (mapcar #'first (first own))) (return-from %faces-along-guides (values nil :guide))))
        ;; how AutoCAD bends the sides between an outline of lines and another one is not known
        (when (and closed (not round) (notevery (lambda (chain) (every #'%straight-p chain)) chains) (not (%all-moved-p chains))) (return-from %faces-along-guides (values nil :bent)))
        (let ((corners nil) (count (length guides)))
          (cond (round
                 ;; by where they are on the first section
                 (let ((order (sort (loop for i below count collect i) #'< :key (lambda (i) (mod (third (first (nth i found))) 1)))))
                   (setf found (mapcar (lambda (i) (nth i found)) order) guides (mapcar (lambda (i) (nth i guides)) order)))
                 (when (and bricscad (rest guides))
                   (setf round nil corners (loop for i below count collect i)
                         chains (or (%arcs-between chains (loop for i below (length chains) collect (loop for own in found collect (third (nth i own))))) (return-from %faces-along-guides (values nil :guide)))))
                 (when round
                  (let ((curves (or (%round-guided chains (loop for i below (length chains) collect (loop for own in found collect (third (nth i own))))) (return-from %faces-along-guides (values nil :guide)))))
                   (setf chains (loop for curve in curves collect (list (%curve-redge curve)))))))
                ((rest guides)
                 (setf corners
                       (loop for own in found
                             collect (let ((numbers (loop for (nil number place) in own
                                                          collect (cond ((< place 1d-6) number) ((< (- 1 place) 1d-6) (if (and closed (= (1+ number) (length (first chains)))) 0 (1+ number)))
                                                                        (t (return-from %faces-along-guides (values nil :corner)))))))
                                       (unless (every (lambda (number) (= number (first numbers))) numbers) (return-from %faces-along-guides (values nil :guide)))
                                       (first numbers))))
                 (unless (= count (length (remove-duplicates corners))) (return-from %faces-along-guides (values nil :guide)))))
          (when (and closed (rest guides) (%whole-outline-p (first loops)))
            (%report-lofted "LOFT with several guides" "what the guides move goes over from one to the next along cubics" "it goes over evenly"))
          (multiple-value-bind (places rails) (%guided-places guides (mapcar (lambda (own) (mapcar #'first own)) found))
            (let* ((sizes (loop for (a b) on places while b collect (- b a)))
                   (known (loop for rail in rails collect (loop for place in places collect (multiple-value-list (funcall rail place)))))
                   (sets (apply #'mapcar (lambda (&rest edges) (%all-in-step (mapcar #'%curve-of-edge edges))) chains))
                   (steps (%step-weights count))
                   (tables (unless round (loop for chain in chains collect (%corner-weights chain (or corners '(0)) closed))))
                   (mean (unless round (apply #'mapcar (lambda (&rest own) (apply #'mapcar (lambda (&rest x) (/ (reduce #'+ x) (length x))) own)) tables)))
                   (all (%places-between (remove-duplicates (sort (append (copy-list places) (loop for guide in guides for rail in rails append (%knots-of-guide guide rail places))) #'<)
                                                            :test (lambda (one other) (< (abs (- one other)) 1d-9)))
                                         (lambda (at) (loop for rail in rails collect (multiple-value-list (funcall rail at))))
                                         1d-7))
                   (faces
                     (loop for curves in sets for number from 0
                           collect
                           (let* ((base (first curves)) (total (%scurve-total base)) (nodes (coerce (scurve-places base) 'list)) (ways (%chord-ways places curves)))
                             (labels ((share (table guide at)
                                        ;; how much of GUIDE there is at the node AT, and how fast that changes
                                        (if round
                                            (multiple-value-bind (weight rate) (funcall steps guide (/ at total)) (values weight (/ rate total)))
                                            (let ((from (nth guide (nth number table))) (to (nth guide (nth (1+ number) table)))) (values (+ from (* (/ at total) (- to from))) (/ (- to from) total)))))
                                      (field (vectors table)
                                        ;; the curve of VECTORS, one for each guide
                                        (let ((points '()) (rates '()))
                                          (dolist (at nodes)
                                            (let ((point '(0.0d0 0.0d0 0.0d0)) (rate '(0.0d0 0.0d0 0.0d0)))
                                              (loop for vector in vectors for guide from 0
                                                    do (multiple-value-bind (weight way) (share table guide at) (setf point (%v+ point (%v* weight vector)) rate (%v+ rate (%v* way vector)))))
                                              (push point points) (push rate rates)))
                                          (make-space-curve :places (scurve-places base) :closed (scurve-closed base) :points (coerce (nreverse points) 'simple-vector) :ways (coerce (nreverse rates) 'simple-vector))))
                                      (spot (guide section)
                                        ;; the node of the guide on this edge, for its own way
                                        (declare (ignore section))
                                        (* total (/ guide (float count 1.0d0))))
                                      (between-guides (curve)
                                        ;; CURVE goes over from one guide to the next along cubics
                                        (let ((ends (loop for i to count collect (multiple-value-list (%scurve-values curve (if (and (= i count)) 0.0d0 (spot i 0))))))
                                              (size (/ total count)))
                                          (loop for at in nodes
                                                for m = (min (1- count) (floor (* count at) total)) for x = (- (/ (* count at) total) m)
                                                for terms = (destructuring-bind ((p v) (q w)) (list (nth m ends) (nth (1+ m) ends)) (list p (%v* size v) q (%v* size w)))
                                                collect (multiple-value-bind (weights rates) (%cubic-weights x)
                                                          (list at (%mix weights terms) (%v* (/ size) (%mix rates terms))))
                                                  into all
                                                finally (return (%scurve-of-nodes all :closed (scurve-closed curve)))))))
                               (let* ((own (loop for way in ways for i from 0 for table = (if round nil (nth i tables))
                                                 collect
                                                 (let ((offsets (loop for ends in known for guide from 0
                                                                      collect (%v- (second (nth i ends))
                                                                                   (if round
                                                                                       (values (%scurve-values way (spot guide i)))
                                                                                       (%chord-at sets places i (if corners (nth guide corners) nil) (nth i (nth guide found))))))))
                                                   (%curve-sum (list 1 (if round (between-guides way) way)) (list 1 (field offsets table))))))
                                      (rows (loop for at in all
                                                  collect
                                                  (let* ((i (%interval-with places at)) (size (nth i sizes)) (x (/ (- at (nth i places)) size)))
                                                    (multiple-value-bind (weights rates) (%cubic-weights x)
                                                      (destructuring-bind (a b c d) weights
                                                        (destructuring-bind (da db dc dd) rates
                                                          (let ((away '()) (away-ways '()))
                                                            (loop for rail in rails for ends in known
                                                                  do (destructuring-bind ((p v) (q w)) (list (nth i ends) (nth (1+ i) ends))
                                                                       (multiple-value-bind (point way) (funcall rail at)
                                                                         (push (%v- point (%mix (list a (* size b) c (* size d)) (list p v q w))) away)
                                                                         (push (%v- way (%mix (list (/ da size) db (/ dc size) dd) (list p v q w))) away-ways))))
                                                            (let ((s (nth i curves)) (e (nth (1+ i) curves)) (v (nth i own)) (w (nth (1+ i) own)))
                                                              (list at
                                                                    (%curve-sum (list a s) (list (* size b) v) (list c e) (list (* size d) w) (list 1 (field (nreverse away) mean)))
                                                                    (%curve-sum (list (/ da size) s) (list db v) (list (/ dc size) e) (list dd w) (list 1 (field (nreverse away-ways) mean)))))))))))))
                                 (%lofted-face (mapcar #'first rows) (mapcar #'second rows) (mapcar #'third rows) 1)))))))
              (append (when caps (%caps-of-chains chains ups)) (%rails-sides faces chains closed)))))))))

(defun %whole-outline-p (loop) (or (%whole-redge-p (first loop)) (%rounded-p loop)))

(defun %all-moved-p (chains)
  "Whether the edges of CHAINS, in step with each other, are the same ones moved."
  (loop for (one other) on chains while other
        always (let ((move (%v- (redge-from (first other)) (redge-from (first one)))))
                 (loop for a in one for b in other always (loop for i to 4 always (< (%vlen (%v- (%v- (%redge-at b (/ i 4)) (%redge-at a (/ i 4))) move)) 1d-7))))))

(defun %knots-of-guide (guide rail places)
  "Those of PLACES between the first and the last one where the curve GUIDE has its nodes, which RAIL goes along."
  (let ((curve (redge-curve guide)))
    (when (and curve (< 2 (length (scurve-places curve)) 64))
      (loop for point across (scurve-points curve)
            append (let ((best nil) (least 1d-7))
                     ;; the way between two places is short enough to see one
                     (loop for i from 1 below 64
                           do (let ((low (/ (1- i) 64.0d0)) (high (/ (1+ i) 64.0d0)))
                                (flet ((far (at) (%vlen (%v- (values (funcall rail at)) point))))
                                  (when (<= (far (/ i 64.0d0)) (min (far low) (far high)))
                                    (loop repeat 50 do (let ((a (+ low (* 0.4d0 (- high low)))) (b (+ low (* 0.6d0 (- high low))))) (if (< (far a) (far b)) (setf high b) (setf low a))))
                                    (let ((far (far low))) (when (< far least) (setf least far best low)))))))
                     (and best (notany (lambda (place) (< (abs (- place best)) 1d-6)) places) (list best)))))))

(defun %chord-at (sets places section corner found)
  "The way of the places through the SECTION, seen from the sections beside, at CORNER or where a guide was FOUND."
  (destructuring-bind (number place) (if corner (if (< corner (length sets)) (list corner 0) (list (1- corner) 1)) (rest found))
    (let ((way (nth section (%chord-ways places (nth number sets))))) (values (%scurve-values way (* place (%scurve-total way)))))))

;;; --- to a point -----------------------------------------------------------------------------------------------------------

;;; Measured on AutoCAD 2022, BricsCAD V25 has none: the sides arrive at the point level with the section next to it, as fast as the way to it is
;;; long beside its height; those of an outline without corners half as fast as the way to its middle is long. When the point is above a corner of a single outline, the sides are flat.

(defun %faces-to-points (loops normals first last &key caps)
  "The sides through the sections with LOOPS and NORMALS, from the point FIRST and to the point LAST, one of which may be NIL; after the ends when CAPS."
  (flet ((all (items one other) (append (when first (list one)) items (when last (list other)))))
    (let* ((middles (all (mapcar #'%middle-of-outline loops) first last)) (own (if first (rest middles) middles)) (single (null (rest loops)))
           (ways (loop for tail on own repeat (length loops)
                       collect (if (rest tail) (%v- (second tail) (first tail)) (%v- (first tail) (nth (- (length middles) 2) middles))))))
      (when (loop for way in ways for normal in normals thereis (< (abs (%dot-product (%vunit way) normal)) 1d-9)) (return-from %faces-to-points (values nil :ruled)))
      (multiple-value-bind (chains ups measured) (%smooth-chains loops normals ways)
        (unless chains (return-from %faces-to-points (values nil :smooth)))
        (when (and single (%rounded-p (first chains))) (setf chains (list (%rounded-as-one (first chains)))))
        (let* ((round (every (lambda (chain) (and (null (rest chain)) (%whole-redge-p (first chain)) (%smooth-end-p (%curve-of-edge (first chain))))) chains))
               (whole (%whole-redge-p (first (first chains)))) (count (length (first chains))))
          (flet ((level (vector up) (%v- vector (%v* (%dot-product vector up) up)))
                 (tip (point)
                   (when point
                     (make-list count :initial-element
                                (if whole
                                    (%curve-redge (%scurve-of-nodes (list (list 0 point '(0.0d0 0.0d0 0.0d0)) (list 1 point '(0.0d0 0.0d0 0.0d0))) :closed t))
                                    (%line-redge point point))))))
            (let ((point (or first last)) (chain (first chains)))
              (when (and single (not whole) (every #'%straight-p chain) (some (lambda (edge) (< (%vlen (level (%v- (redge-from edge) point) (first ups))) 1d-7)) chain))
                (return-from %faces-to-points
                  (append (when caps (if first (%caps-of-chains chains ups :low nil) (%caps-of-chains chains ups :high nil)))
                          (loop for edge in chain
                                for normal = (%cross-product (%v- (redge-to edge) (redge-from edge)) (%v- point (redge-from edge)))
                                collect (%plane-face (redge-from edge) (%v* (if first -1 1) (%vunit normal))
                                                     (list (let ((loop (list edge (%line-redge (redge-to edge) point) (%line-redge point (redge-from edge))))) (if first (%reversed-loop loop) loop)))))))))
            (let* ((rows (all chains (tip first) (tip last))) (places (or (%smooth-places (all (or measured chains) (tip first) (tip last))) (return-from %faces-to-points (values nil :smooth))))
                   (sizes (loop for (a b) on places while b collect (- b a))) (middle (%middle-of-outline (if first (first chains) (first (last chains)))))
                   (sides (apply #'mapcar
                                 (lambda (&rest edges)
                                   (let* ((curves (%all-in-step (mapcar #'%curve-of-edge edges))) (ways (%parabola-ways places curves)))
                                     (flet ((chord (one other size) (%curve-sum (list (/ -1 size) one) (list (/ size) other)))
                                            (arriving (curve point up sign)
                                              ;; from CURVE to POINT, or half of the way to its middle
                                              (%scurve-mapped curve (lambda (p) (%v* sign (if round (%v* 1/2 (level (%v- middle p) up)) (level (%v- point p) up))))
                                                              (lambda (v) (%v* (* -1 sign (if round 1/2 1)) (level v up))))))
                                       (when first
                                         (let* ((chord (chord (first curves) (second curves) (first sizes))) (way (arriving (second curves) first (first ups) -1)))
                                           (setf ways (cons way (if (and single (not last)) (list (%curve-sum (list 2 chord) (list -1 way))) (rest ways))))))
                                       ;; measured: from a point to a point, only the first one is arrived at level
                                       (when (and last (not first))
                                         (let* ((chord (chord (first (last curves 2)) (first (last curves)) (first (last sizes)))) (way (arriving (first (last curves 2)) last (first (last ups)) 1)))
                                           (setf ways (append (if single (list (%curve-sum (list 2 chord) (list -1 way))) (butlast ways)) (list way)))))
                                       (list curves ways))))
                                 rows)))
              (append (when caps (%caps-of-chains chains ups :low (not first) :high (not last))) 
                      ;; from a point to a point: two pieces, which go on into each other
                      (loop for (from to) in (if (and first last) (list '(0 1) (list 1 (1- (length places)))) (list (list 0 (1- (length places)))))
                            append (let* ((low (nth from places)) (size (- (nth to places) low)))
                                     (flet ((part (list) (subseq list from (1+ to))))
                                       (%rails-sides (loop for (curves ways) in sides
                                                           collect (%lofted-face (mapcar (lambda (place) (/ (- place low) size)) (part places)) (part curves)
                                                                                 (mapcar (lambda (way) (%curve-sum (list size way))) (part ways)) 1))
                                                     (part rows) t :first (and first (= from 0)) :last (and last (= to (1- (length places))))))))))))))))
