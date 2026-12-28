;;;; solid-seams.lisp -- the line where the side of a solid begins, when the side has a closed profile or goes all around.
;;;; Measured on AutoCAD 2022: probes/sunset/probe-spline-seams.lsp.
;;;;
;;;; Inside, such a side is around like a cylinder. In a file it is cut along that line: a loop goes along it both ways, also between the
;;;; holes that are on it, and a side of which only a part around the line is left falls into two faces there. Where the line comes to
;;;; an edge the edge has a corner.

(in-package #:clautolisp.cador)

(defun %seams-of-face (face)
  "The seams that FACE has: :PROFILE, where its closed profile begins, and :TURN, where one that is turned all around does."
  (let ((loops (remove-if #'%point-loop-p (sface-loops face))) (closed (%ring-profile-p face)))
    (when (and (sface-profile face) loops)
      (append (when closed (list :profile))
              (when (and (eq :turned (sface-kind face))
                         (or (some (lambda (loop) (/= 0 (%loop-turns face loop))) loops)
                             ;; both poles are in it, and only holes around neither
                             (unless closed
                               (multiple-value-bind (low high) (%face-limits face)
                                 (and low high (%inside-face-p face (values (%face-point face 0.0d0 low))) (%inside-face-p face (values (%face-point face 0.0d0 high))))))))
                (list :turn))))))

(defun %inside-face-p (face point)
  "Whether POINT is in FACE and on none of its edges."
  (multiple-value-bind (inside distance) (%in-face-p face point) (and inside (or (null distance) (< (* 10 +region-gap+) distance)))))

(defun %seam-places (face seam loops)
  "((ALONG . POINT) ...): where the edges of LOOPS go over SEAM of FACE, by the other coordinate there."
  (let ((found '()) (turned (eq :turned (sface-kind face))))
    (labels ((places (point) (multiple-value-bind (u v) (%face-place face point) (if (and (eq seam :profile) turned) (values v u) (values u v))))
             (off (point) (let ((x (mod (places point) +turn+))) (if (< +half-turn+ x) (- x +turn+) x)))
             (note (point)
               (let ((along (nth-value 1 (places point))))
                 (unless (find-if (lambda (known) (< (%vlen (%v- (cdr known) point)) (* 10 +region-gap+))) found) (push (cons along point) found))))
             (on-it-p (point off) (< (* (abs off) (%vlen (%v- point (sface-centre face)))) 1d-6)))
      (dolist (loop loops)
        (dolist (edge loop)
          (let* ((count (if (%straight-p edge) 8 64)) (last-point (redge-from edge)) (last (off last-point)) (last-part 0))
            (when (on-it-p last-point last) (note last-point))
            (loop for i from 1 to count
                  do (let* ((part (/ i count)) (point (%redge-at edge part)) (here (off point)))
                       (when (and (not (on-it-p point here)) (not (on-it-p last-point last)) (not (eq (minusp here) (minusp last))) (< (abs (- here last)) +half-turn+))
                         (let ((low last-part) (high part))
                           (loop repeat 50 for middle = (/ (+ low high) 2.0d0) do (if (eq (minusp (off (%redge-at edge middle))) (minusp last)) (setf low middle) (setf high middle)))
                           (note (%redge-at edge high))))
                       ;; an edge may go along it: then only where it comes to it and leaves it
                       (cond ((and (on-it-p point here) (not (on-it-p last-point last))) (note point))
                             ((and (on-it-p last-point last) (not (on-it-p point here))) (note last-point)))
                       (setf last-point point last here last-part part)))))))
    (sort found #'< :key #'car)))

(defun %seam-edges (face seam places)
  "The parts of SEAM in FACE between the PLACES, %SEAM-PLACES; a whole circle when nothing goes over it."
  (let ((turned (eq :turned (sface-kind face))) (places (mapcar #'car places)))
    (flet ((point (along) (values (if (and (eq seam :profile) turned) (%face-point face along 0.0d0) (%face-point face 0.0d0 along))))
           (part (from to) (cond ((eq seam :turn) (%profile-part face from to))
                                 (turned (%place-circle face 0.0d0 from to))
                                 ((eq :lofted (sface-kind face)) (funcall '%straightened (funcall '%lofted-line face 0.0d0 from to)))
                                 (t (%line-redge (values (%face-point face 0.0d0 from)) (values (%face-point face 0.0d0 to)))))))
      (cond ((and (eq seam :profile) turned)
             (if (null places)
                 (when (%inside-face-p face (point 0.0d0)) (list (part 0.0d0 +turn+)))
                 (setf places (append places (list (+ (first places) +turn+))))))
            ((and (eq seam :turn) (%ring-profile-p face))
             ;; 0 is the end of the profile too
             (when (some (lambda (place) (or (< place 1d-6) (< (- +turn+ 1d-6) place))) places)
               (setf places (append (list 0.0d0) (remove-if (lambda (place) (or (< place 1d-6) (< (- +turn+ 1d-6) place))) places) (list +turn+)))))
            ((eq seam :turn)
             (multiple-value-bind (low high) (%face-limits face)
               (when (and low (%inside-face-p face (point low))) (push low places))
               (when (and high (%inside-face-p face (point high))) (setf places (append places (list high)))))))
      (unless (and (null places) (eq seam :profile) turned (not (%inside-face-p face (point 0.0d0))))
        (or (loop for (from to) on places while to
                  when (and (< 1d-9 (- to from)) (%inside-face-p face (point (/ (+ from to) 2)))) collect (part from to))
            (when (and (null places) (eq seam :profile) turned) (list (part 0.0d0 +turn+))))))))

(defun %loops-with-seams (pieces normal)
  "The loops that PIECES make on a surface, the face at their left, where one may come to a corner again and go along a piece both ways;
NORMAL as in %IN-LOOPS-P. NIL when they do not close."
  (let ((left (copy-list pieces)) (loops '()))
    (flet ((near (p q) (< (%vlen (%v- p q)) (* 100 +region-gap+))))
      (loop while left
            do (let* ((first (first left)) (chain (list (pop left))))
                 (loop
                   (let* ((last (first chain)) (end (redge-to last)) (ways (remove-if-not (lambda (piece) (near end (redge-from piece))) (if (near end (redge-from first)) (cons first left) left)))
                          (next (if (rest ways)
                                    (let* ((up (funcall normal end)) (length (* 1d-3 (reduce #'min (mapcar #'%redge-length (cons last ways))))) (back (%coming-from last length)))
                                      ;; the first one from the way back, turning to the right; the way back itself comes last
                                      (first (sort (mapcar (lambda (piece) (let ((angle (- +turn+ (%turned-by back (%leaving piece length) up)))) (cons (if (< angle 1d-6) +turn+ angle) piece))) ways)
                                                   #'< :key #'car)))
                                    (cons 0 (first ways)))))
                     (cond ((null (cdr next)) (return-from %loops-with-seams nil))
                           ((eq (cdr next) first) (push (nreverse chain) loops) (return)))
                     (setf left (remove (cdr next) left :test #'eq))
                     (push (cdr next) chain))))))
    (nreverse loops)))

(defun %faces-with-seams (faces)
  "FACES as a file has them, with the lines where their profiles begin."
  (if (notany #'sface-profile faces)
      faces
      (let ((points (loop for face in faces append (loop for seam in (%seams-of-face face) append (mapcar #'cdr (%seam-places face seam (remove-if #'%point-loop-p (sface-loops face))))))))
        (labels ((with-corners (face)
                   (let ((new (copy-solid-face face)))
                     (setf (sface-loops new)
                           (loop for loop in (sface-loops face)
                                 collect (if (%point-loop-p loop)
                                             loop
                                             (loop for edge in loop
                                                   append (let ((here (remove-if-not (lambda (point) (< (nth-value 1 (%nearest-part edge point)) +region-gap+)) points)))
                                                            (if here (%redge-pieces edge here) (list edge)))))))
                     new))
                 (cut (face seam)
                   (let* ((loops (remove-if #'%point-loop-p (sface-loops face))) (seams (%seam-edges face seam (%seam-places face seam loops))))
                     (if (null seams)
                         (list face)
                         (let ((chains (%loops-with-seams (append (reduce #'append loops) seams (mapcar #'%reversed-redge seams)) (lambda (place) (%surface-normal face place)))))
                           (cond ((null chains) (list face))
                                 ((rest chains) (%faces-on-surface face chains))
                                 (t (let ((new (copy-solid-face face))) (setf (sface-loops new) chains) (list new)))))))))
          (let ((faces (mapcar #'with-corners faces)))
            (loop for face in faces
                  append (cond ((and (sface-profile face) (null (sface-loops face)))
                                (let ((new (copy-solid-face face))) (setf (sface-loops new) (nth-value 1 (%face-seams face))) (list new)))
                               (t (let ((parts (list face)))
                                    (dolist (seam (%seams-of-face face) parts)
                                      (setf parts (loop for part in parts append (cut part seam)))))))))))))
