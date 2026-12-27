;;;; command-zoom.lisp -- the commands ZOOM and -PAN, in the model, on a sheet and in a viewport of it.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-zoom.lsp and probe-zoom-2.lsp.

(in-package #:clautolisp.cador)

(defun %zoom-factor (token)
  "(values FACTOR KIND) of the scale TOKEN: KIND is NIL for \"2\", :VIEW for \"2x\" and :PAPER for \"2xp\". A
fraction like \"1/50xp\" is one."
  (when (stringp token)
    (let* ((kind (cond ((and (< 2 (length token)) (string-equal "xp" token :start2 (- (length token) 2))) :paper)
                       ((and (< 1 (length token)) (string-equal "x" token :start2 (1- (length token)))) :view)))
           (number (subseq token 0 (- (length token) (case kind (:paper 2) (:view 1) (t 0)))))
           (slash (position #\/ number))
           (over (if slash (%command-token-number (subseq number 0 slash)) (%command-token-number number)))
           (under (if slash (%command-token-number (subseq number (1+ slash))) 1)))
      (when (and over under (plusp over) (plusp under))
        (values (/ over under) kind)))))

(defun %limits-height (host)
  (abs (- (second (host-getvar host "LIMMAX")) (second (host-getvar host "LIMMIN")))))

(defun %scaled-view-height (host factor kind)
  "The height of the view at the scale FACTOR."
  (let ((viewport (%current-view-viewport host)))
    (%num (/ (cond ((and viewport (eq kind :paper)) (%num (%entity-group-value viewport 41)))
                   (kind (nth-value 1 (%view host)))
                   (t (%limits-height host)))
             factor))))

(defun %zoom-to-boxes (host points)
  "Show the box of POINTS and the margin the product leaves."
  (when points
    (flet ((corner (least) (list (reduce least points :key #'first) (reduce least points :key #'second))))
      (%zoom-box host (corner #'min) (corner #'max) (%zoom-margin host)))))

(defun %cmd-zoom (host tokens)
  "ZOOM: two corners, a scale, All, Center, Extents, Left, Previous, Scale, Window and Object, which is OBject
on BricsCAD: there O is Out, In is the other way, and Right is there too. The view of a locked viewport stays."
  (let* ((option (%international-word (pop tokens)))
         (locked (let ((viewport (%current-view-viewport host)))
                   (and viewport (logtest #x4000 (or (%entity-group-value viewport 90) 0)))))
         (bricscad (%command-bricscad-p)))
    (labels ((named (name &optional (least 1))
               ;; the option NAME, of which LEAST letters are enough
               (when (stringp option)
                 (let ((given (string-left-trim "_" option)))
                   (and (<= least (length given) (length name))
                        (string-equal given name :end2 (length given))
                        (%command-option-p option given)))))
             (only-bricscad (name) (%report-zoom-divergence name "it is refused" "it changes the view"))
             (corner (side)
               ;; Left and Right: the lower left corner of the view, or the upper right one, and its height
               (let* ((point (%command-token-point (pop tokens))) (height (%command-token-number (pop tokens))))
                 (if (and point height (plusp height))
                     (show (list (+ (first point) (* side 1/2 height (%window-aspect host)))
                                 (+ (second point) (* side 1/2 height)))
                           height)
                     (%note-refused-input "the corner and the height of ZOOM"))))
             (show (centre height) (unless locked (%set-view host centre height)))
             (boxes (points) (unless locked (%zoom-to-boxes host points)))
             (window (a b)
               (cond ((and a b (not (equal (subseq a 0 2) (subseq b 0 2))))
                      (unless locked (%zoom-box host a b 1)))
                     (t (%note-refused-input "the window of ZOOM"))))
             (scale (token)
               (multiple-value-bind (factor kind) (%zoom-factor token)
                 (if factor
                     (show (%view host) (%scaled-view-height host factor kind))
                     (%note-refused-input "~A, for a scale of ZOOM" token))))
             (times (factor) (show (%view host) (* factor (nth-value 1 (%view host))))))
      (cond
        ((or (null option) (%note-input-end option)) nil)
        ;; that would follow the mouse
        ((equal option "") nil)
        ((%command-token-point option)
         (window (%command-token-point option) (%command-token-point (pop tokens))))
        ((named "window")
         (let ((a (%command-token-point (pop tokens)))) (window a (%command-token-point (pop tokens)))))
        ((named "extents") (boxes (%extents-or-limits host)))
        ((named "all")
         (boxes (list* (host-getvar host "LIMMIN") (host-getvar host "LIMMAX") (%extents-corners host))))
        ((named "previous") (unless locked (%zoom-previous host)))
        ((named "scale") (scale (pop tokens)))
        ((named "center")
         (let ((centre (%command-token-point (pop tokens))) (size (pop tokens)))
           (setf *command-keeps-point* :centre)
           (cond ((null centre) (%note-refused-input "the centre of ZOOM"))
                 ((or (null size) (equal size "")) (show centre (nth-value 1 (%view host))))
                 (t (multiple-value-bind (number kind) (%zoom-factor size)
                      (cond ((null number) (%note-refused-input "~A, for the height of ZOOM" size))
                            (kind (show centre (%scaled-view-height host number kind)))
                            (t (show centre number))))))))
        ((named "object" (if bricscad 2 1))
         (multiple-value-bind (entities rest) (%command-selection host tokens)
           (setf tokens rest)
           (boxes (loop for entity in entities append (ignore-errors (%entity-bounding-box host entity))))))
        ((and bricscad (named "out"))
         (if (= 1 (length (string-left-trim "_" option)))
             (%report-zoom-divergence "O" "Object: what is selected fills the view"
                                      "Out: the view is twice as high; OB is Object")
             (only-bricscad "Out"))
         (times 2))
        ((named "left") (corner 1))
        ((named "in") (only-bricscad "In") (if bricscad (times 1/2) (scale option)))
        ((named "right") (only-bricscad "Right") (if bricscad (corner -1) (scale option)))
        ((named "out") (only-bricscad "Out") (scale option))
        (t (scale option)))
      tokens)))

(defun %report-zoom-divergence (option autocad bricscad)
  (clautolisp.autolisp-runtime:report-vendor-divergence
   "zoom-option" "COMMAND" (format nil "the option ~A of ZOOM" option) autocad bricscad))

(defun %cmd-pan (host tokens)
  "-PAN: the first point goes to the second one; alone, it is the displacement on AutoCAD."
  (let ((from (%command-token-point (first tokens))))
    (when from
      (let* ((second (second tokens)) (to (%command-token-point second)))
        (setf tokens (cddr tokens))
        (multiple-value-bind (centre height) (%view host)
          (cond (to (%set-view host (%v+ (%3d centre) (%v- (%3d from) (%3d to))) height))
                ((not (%command-bricscad-p)) (%set-view host (%v- (%3d centre) (%3d from)) height))))))
    tokens))

(define-cador-command "ZOOM" '%cmd-zoom)
(define-cador-command '("-PAN" "PAN") '%cmd-pan)
