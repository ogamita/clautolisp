;;;; command-measure.lisp -- MEASUREGEOM, and the commands that only show or hide something on a screen.
;;;; Measured 2026-12-26 in the core console of AutoCAD 2022: probes/sunset/measuregeom-1.scr to -9.scr.

(in-package #:clautolisp.cador)

;;; --- MEASUREGEOM --------------------------------------------------------------------------------------------------

(defun %measured-radius (host tokens)
  (multiple-value-bind (entity point rest) (%take-pick host tokens)
    (declare (ignore point))
    (cond ((and entity (member (entity-handle-kind entity) '(:arc :circle)))
           (let ((radius (%num (%group (entity-handle-data entity) 40 0))))
             (%say "Radius = ~A" (%length-named host radius))
             (%say "Diameter = ~A" (%length-named host (* 2 radius)))
             rest))
          (t (%note-refused-input "~A, for the arc or circle of MEASUREGEOM" (first tokens)) tokens))))

(defun %measured-angle (host tokens)
  "An arc; a circle and a second point; two lines, whose angle is that between the parts that were picked; or RETURN, a vertex and
two points."
  (labels ((stop (token) (%note-refused-input "~A, for the angle of MEASUREGEOM" token) (return-from %measured-angle tokens))
           (say (angle) (%say "Angle = ~A~A" (%listed-angle angle host) (if (eql 0 (%sysvar-value host "AUNITS" 0)) (string (code-char 176)) "")))
           (between (a b) (let ((c (/ (%dot-product a b) (max 1d-300 (* (%vlen a) (%vlen b)))))) (acos (max -1.0d0 (min 1.0d0 c)))))
           (point ()
             (let ((point (%command-token-point (first tokens)))) (if point (progn (pop tokens) point) (stop (first tokens)))))
           (ends (entity) (let ((data (entity-handle-data entity))) (list (%3d (%group data 10)) (%3d (%group data 11))))))
    (if (equal "" (first tokens))
        (progn (pop tokens) (let* ((vertex (point)) (from (point)) (to (point))) (say (between (%v- from vertex) (%v- to vertex)))))
        (multiple-value-bind (entity at rest) (%take-pick host tokens)
          (case (and entity (entity-handle-kind entity))
            (:arc (setf tokens rest)
             (let ((data (entity-handle-data entity))) (say (mod (- (%group data 51 0) (%group data 50 0)) +turn+))))
            (:circle (setf tokens rest)
             (let ((centre (%3d (%group (entity-handle-data entity) 10)))) (say (between (%v- (%3d (or at centre)) centre) (%v- (point) centre)))))
            (:line (setf tokens rest)
             (multiple-value-bind (other there rest) (%take-pick host tokens)
               (unless (and other (eq :line (entity-handle-kind other))) (stop (first tokens)))
               (setf tokens rest)
               (destructuring-bind ((a b) (c d)) (list (ends entity) (ends other))
                 (let* ((u (%v- b a)) (v (%v- d c)) (cross (%cross-product u v)))
                   (if (< (%vlen cross) (* 1d-12 (%vlen u) (%vlen v)))
                       (say 0.0d0)
                       ;; from where they meet towards the picks
                       (let ((meet (%v+ a (%v* (/ (%dot-product (%cross-product (%v- c a) v) cross) (%dot-product cross cross)) u))))
                         (flet ((way (way pick) (if (and pick (minusp (%dot-product way (%v- (%3d pick) meet)))) (%v* -1 way) way)))
                           (let ((angle (between (way u at) (way v there))))
                             (say (if (and at there) angle (min angle (- +half-turn+ angle)))))))))))) 
            (t (stop (first tokens))))))
    tokens))

(defun %measured-volume (host tokens)
  "An Object, a solid or a closed curve with a height, or the points of a base and its height."
  (labels ((stop (token) (%note-refused-input "~A, for the volume of MEASUREGEOM" token) (return-from %measured-volume tokens))
           (say (volume) (%say "Volume = ~A" (%length-named host volume)))
           (height (base)
             (let* ((token (first tokens)) (point (%command-token-point token))
                    (height (or (%command-token-number token) (and point base (%vlen (%v- point base))))))
               (if height (progn (pop tokens) (abs height)) (stop token)))))
    (cond
      ((or (equal "" (first tokens)) (%command-option-p (first tokens) "o" "object"))
       (pop tokens)
       (let ((entity (first (%command-selection host (list (first tokens) "") :groups nil))))
         (cond ((null entity) (stop (first tokens)))
               ((%solid-p entity)
                (pop tokens)
                (say (snumbers-volume (%solid-numbers host (entity-handle-data entity)))))
               (t (let ((area (%area-of-entity host entity)))
                    (unless area (stop (first tokens)))
                    (pop tokens)
                    (say (* area (height nil))))))))
      ((%command-token-point (first tokens))
       (multiple-value-bind (points rest) (%take-points tokens)
         (setf tokens rest)
         (if (rest (rest points))
             (let ((height (height (first (last points))))) (say (* (%area-of-points points) height)))
             (stop (first tokens)))))
      (t (stop (first tokens))))
    tokens))

(defun %cmd-measuregeom (host tokens)
  "MEASUREGEOM of AutoCAD: Distance, Radius, Angle, ARea and Volume, one after the other until eXit. Distances and areas are in the
system variables of DIST and AREA."
  (let ((kind "D"))
    (loop
      (let ((token (first tokens)))
        (cond ((or (null tokens) (%note-input-end token)) (return tokens))
              ((%command-option-p token "x" "exit") (pop tokens) (return tokens))
              ((equal token "") (pop tokens))
              ((%command-option-p token "d" "distance") (setf kind "D") (pop tokens))
              ((%command-option-p token "ar" "area") (setf kind "AR") (pop tokens))
              ((%command-option-p token "r" "radius") (setf kind "R") (pop tokens))
              ((%command-option-p token "a" "angle") (setf kind "A") (pop tokens))
              ((%command-option-p token "v" "volume") (setf kind "V") (pop tokens))
              (t (%note-refused-input "~A, for MEASUREGEOM" token) (return tokens)))
        (when (or (null tokens) (%note-input-end (first tokens))) (return tokens))
        (let ((before tokens))
          (cond ((string= kind "D") (setf tokens (%cmd-dist host tokens)))
                (t (setf *command-keeps-point* nil)
                   (setf tokens (cond ((string= kind "AR") (%cmd-area host (if (equal "" (first tokens)) (cons "_O" (rest tokens)) tokens)))
                                      ((string= kind "R") (%measured-radius host tokens))
                                      ((string= kind "A") (%measured-angle host tokens))
                                      (t (%measured-volume host tokens))))))
          ;; what was refused stays first
          (when (eq before tokens) (return tokens)))))))

;;; --- what is on the screen only -----------------------------------------------------------------------------------

(defun %cmd-screen-noop (host tokens)
  "A command that shows, hides or draws again something on the screen and asks for nothing."
  (declare (ignore host))
  tokens)

(defun %cmd-logfileon (host tokens)
  "LOGFILEON: LOGFILEMODE 1, as its documentation says."
  (host-setvar host "LOGFILEMODE" 1) tokens)
(defun %cmd-logfileoff (host tokens) "LOGFILEOFF: LOGFILEMODE 0." (host-setvar host "LOGFILEMODE" 0) tokens)

(define-cador-command "LOGFILEON" '%cmd-logfileon)
(define-cador-command "LOGFILEOFF" '%cmd-logfileoff)
(define-cador-command "MEASUREGEOM" '%cmd-measuregeom)
(define-cador-command '("HIDE" "CLEANSCREENON" "CLEANSCREENOFF" "COMMANDLINE" "COMMANDLINEHIDE" "PROPERTIESCLOSE" "RIBBON" "RIBBONCLOSE"
                        "TOOLPALETTES" "TOOLPALETTESCLOSE" "SHEETSETHIDE" "MATBROWSEROPEN" "MATBROWSERCLOSE" "QCCLOSE"
                        "DRAWINGRECOVERYHIDE" "GOTOSTART")
  '%cmd-screen-noop)
