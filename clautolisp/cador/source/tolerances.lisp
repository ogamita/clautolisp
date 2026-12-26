;;;; tolerances.lisp -- what a TOLERANCE shows: its frames, the letters and the signs in them.
;;;;
;;;; Its text has a row on each line and %%v between two cells; {\Fgdt;x} is the sign that the font gdt.shx has for the
;;;; letter x. A row is twice as high as the letters; a cell is as wide as what is in it and once the height. Measured on
;;;; AutoCAD 2022, BricsCAD V27 and V25 (probe-tolerance-picture.lsp) and in a PDF file of AutoCAD, 2026-12-26.

(in-package #:clautolisp.cador)

(defparameter *tolerance-signs*
  ;; by letter the width, and the strokes: points, or a circle or an arc (centre radius from to), for letters one unit high
  '((#\a 1.5 ((1.5 0) (0 0) (1.5 0.85)))
    (#\b 2.0 ((0 -0.25) (2 -0.25)) ((1 -0.25) (1 1.25)))
    (#\c 2.0714 ((0 0) (1.5 0) (2.0714 1) (0.5714 1) (0 0)))
    (#\d 2.0 (:arc (1 0) 1 0 180) ((0 0) (2 0)))
    (#\e 1.5 (:circle (0.75 0.5) 0.75))
    (#\f 1.4524 ((0 -0.25) (0.866 1.25)) ((0.5864 -0.25) (1.4524 1.25)))
    (#\g 2.0 ((0 -0.25) (0.866 1.25)) ((1.134 -0.25) (2 1.25)) (:circle (1 0.5) 0.5))
    (#\h 1.4881 ((0 -0.25) (0.93 0.68) (0.714 0.9) (1.4881 1.25) (1.146 0.47) (0.93 0.68)))
    (#\i 1.5 ((0 0.5) (1.5 0.5)) ((0.45 1) (1.05 1)) ((0.45 0) (1.05 0)))
    (#\j 1.5 ((0 0.5) (1.5 0.5)) ((0.75 -0.25) (0.75 1.25)) (:circle (0.75 0.5) 0.5))
    (#\k 2.0 (:arc (1 0) 1 0 180))
    (#\l 1.5 (:circle (0.75 0.5) 0.75) ((0.5 0.9) (0.5 0.1) (0.96 0.1)))
    (#\m 1.5 (:circle (0.75 0.5) 0.75) ((0.45 0.1) (0.45 0.9) (0.75 0.1) (1.05 0.9) (1.05 0.1)))
    (#\n 1.0 (:circle (0.5 0.5) 0.5) ((0.07 -0.25) (0.93 1.25)))
    (#\o 1.0 ((0 0) (1 0) (1 1) (0 1) (0 0)))
    (#\p 1.5 (:circle (0.75 0.5) 0.75) ((0.5 0.1) (0.5 0.9) (0.83 0.9)) (:arc (0.83 0.69) 0.21 -90 90)
     ((0.83 0.48) (0.5 0.48)))
    (#\q 0.5 ((0.17 1) (0.17 0) (0.5 0)) (:arc (0.17 0.67) 0.17 0 180) ((0 0.67) (0 0.33)) (:arc (0.17 0.33) 0.17 180 360))
    (#\r 1.5 (:circle (0.75 0.5) 0.75) (:circle (0.75 0.5) 0.5))
    (#\s 1.5 (:circle (0.75 0.5) 0.75) (:arc (0.75 0.7) 0.2 30 270) (:arc (0.75 0.3) 0.2 210 450))
    (#\t 2.5833 ((0 -0.25) (0.93 0.68) (0.714 0.9) (1.4881 1.25) (1.146 0.47) (0.93 0.68))
     ((1.0952 -0.25) (2.0252 0.68) (1.8092 0.9) (2.5833 1.25) (2.2412 0.47) (2.0252 0.68)) ((0 -0.25) (1.0952 -0.25)))
    (#\u 2.0 ((0 0.5) (2 0.5)))
    (#\v 2.0 ((0 1) (0 0) (2 0) (2 1)))
    (#\w 2.0 ((0 1) (1 0) (2 1)))
    (#\x 1.0 ((0 1) (1 1)) ((0.5 1) (0.5 0)) ((0.15 0.6) (0.5 0) (0.85 0.6)))
    (#\y 4.75 ((0 0.5) (4.75 0.5)) ((0.5 -0.5) (0.5 1.5) (4.25 0.5) (0.5 -0.5)))
    (#\z 3.75 ((0 0) (3.75 0) (0 1) (0 0)))))

(defun %split-at (separator string)
  (loop with start = 0
        for end = (search separator string :start2 start)
        collect (subseq string start end)
        while end do (setf start (+ end (length separator)))))

(defun %tolerance-runs (cell)
  "The signs, characters, and the strings of the text CELL. Braces and other codes of fonts have no picture."
  (let ((runs '()) (letters '()) (signs nil) (i 0) (outside '()))
    (flet ((end-letters ()
             (when letters (push (coerce (nreverse letters) 'string) runs) (setf letters '()))))
      (loop while (< i (length cell))
            do (let ((char (char cell i)))
                 (cond ((char= char #\{) (push signs outside))
                       ((char= char #\}) (setf signs (pop outside)))
                       ((and (char= char #\\) (< (1+ i) (length cell)) (char-equal #\F (char cell (1+ i))) (position #\; cell :start i))
                        (let ((end (position #\; cell :start i)))
                          (setf signs (eql 0 (search "gdt" (string-downcase (subseq cell (+ i 2) end)))) i end)))
                       ((and signs (assoc char *tolerance-signs*)) (end-letters) (push char runs))
                       (t (push char letters))))
               (incf i))
      (end-letters))
    (nreverse runs)))

(defun %tolerance-cell (runs height factor)
  "What RUNS show: its width, and by run where it begins, from the first ink. AutoCAD leaves some room before a sign too."
  (let ((pen 0.0d0) (first nil) (last 0.0d0) (places '()) (bricscad (%bricscad-p)))
    (dolist (run runs)
      (if (characterp run)
          (let* ((width (* height (second (assoc run *tolerance-signs*)))) (room (* height (if (char= run #\n) 0.083d0 0.095d0))))
            (unless bricscad (incf pen room))
            (push (cons run pen) places)
            (unless first (setf first pen))
            (setf last (+ pen width))
            (setf pen (+ last (if bricscad (* height 0.095d0) room))))
          (multiple-value-bind (x0 y0 x1 y1 advance)
              (clautolisp.autolisp-runtime:text-ink-box (%without-percent-codes run) height :width-factor factor :bricscad t)
            (declare (ignore y0 y1))
            (push (cons run pen) places)
            (unless first (setf first (+ pen (max 0.0d0 x0))))
            (setf last (+ pen x1))
            (incf pen advance))))
    (let ((first (or first 0.0d0)))
      (values (- last first) (loop for (run . x) in (nreverse places) collect (cons run (- x first)))))))

(defun %tolerance-size (host data)
  "The height of the letters of the TOLERANCE DATA, and the record of their style."
  (let* ((scale (%num (or (%dimension-value host data "DIMSCALE") 1))) (height (%num (or (%dimension-value host data "DIMTXT") 0.18d0)))
         (name (%com-string (%dimension-text-style host data))))
    (values (* height (if (plusp scale) scale 1.0d0))
            (or (cador-find-table-record host :style name) (cador-find-table-record host :style "Standard")))))

(defun %tolerance-rows (host data)
  "The rows of the TOLERANCE DATA that show something: for each its number, its width, and for each cell where it begins,
its width, and its runs with their places. A cell :BELOW has the sign of the cell under it too, and that one is :ABOVE."
  (multiple-value-bind (height style) (%tolerance-size host data)
    (let* ((factor (%num (or (and style (%group (symbol-table-record-data style) 41)) 1)))
           (texts (%split-at (string #\Newline) (remove #\Return (or (%com-string (%group data 1)) ""))))
           (rows (loop for text in texts
                       collect (remove nil (mapcar #'%tolerance-runs (%split-at "%%v" (%lower-separators text))))))
           (shared (let ((above (first (first rows))) (under (first (second rows))))
                     (and above (equal above under) (null (rest above)) (characterp (first above))))))
      (if (every #'null rows)
          ;; an empty one has the box of one row, in BricsCAD with an empty cell
          (list (list 0 (if (%bricscad-p) height 0.0d0) '()))
          (loop for row in rows for number from 0
                when row
                  collect (let ((x 0.0d0) (cells '()))
                            (loop for runs in row for first = t then nil
                                  do (multiple-value-bind (width places) (%tolerance-cell runs height factor)
                                       (push (list x (+ width height) places
                                                   (and first shared (case number (0 :below) (1 :above))))
                                             cells)
                                       (incf x (+ width height))))
                            (list number x (nreverse cells))))))))

(defun %lower-separators (text)
  "TEXT with %%v for %%V."
  (loop for at = (search "%%V" text)
        while at do (setf text (concatenate 'string (subseq text 0 at) "%%v" (subseq text (+ at 3)))))
  text)

(defun %tolerance-frame-function (data)
  "The point of the world for one of the frames of the TOLERANCE DATA: X from its left side, Y from the middle of its first
row; the axes of its plane; and its angle in it."
  (let* ((normal (%vunit (%3d (%group data 210 '(0 0 1))))) (axes (%plane-axes normal)) (at (%3d (%group data 10 '(0 0 0))))
         (u (%vunit (%3d (%group data 11 '(1 0 0))))) (v (%cross-product normal u)))
    (values (lambda (x y) (%v+ at (%v+ (%v* x u) (%v* y v)))) axes
            (atan (%dot-product u (second axes)) (%dot-product u (first axes))))))

(defun %tolerance-lines (host data)
  "The lines of the frames, each two points of the world."
  (let ((height (%tolerance-size host data)) (at (%tolerance-frame-function data)) (lines '()) (ends nil))
    (flet ((line (x0 y0 x1 y1) (push (list (funcall at x0 y0) (funcall at x1 y1)) lines)))
      (loop for (number width cells) in (%tolerance-rows host data)
            for middle = (- (* 2 height number)) for top = (+ middle height) for low = (- middle height)
            do (when cells
                 (let ((start (if (eq :above (fourth (first cells))) (second (first cells)) 0.0d0)))
                   ;; two rows have one line between them
                   (if (and ends (= (first ends) top))
                       (when (> width (second ends)) (line (second ends) top width top))
                       (line start top width top))
                   (line (if (eq :below (fourth (first cells))) (second (first cells)) 0.0d0) low width low))
                 (line 0.0d0 low 0.0d0 top)
                 (dolist (cell cells) (line (+ (first cell) (second cell)) low (+ (first cell) (second cell)) top))
                 (setf ends (list low width)))))
    (nreverse lines)))

(defun %tolerance-points (host data)
  "The corners of the rows of the TOLERANCE DATA."
  (let ((height (%tolerance-size host data)) (at (%tolerance-frame-function data)))
    (loop for (number width) in (%tolerance-rows host data)
          for middle = (- (* 2 height number))
          append (loop for (x y) in (list (list 0 -1) (list width -1) (list 0 1) (list width 1))
                       collect (funcall at x (+ middle (* y height)))))))

(defun %tolerance-outline (host data)
  (loop for (a b) in (%tolerance-lines host data) collect (list (%xy a) (%xy b))))

(defun %tolerance-parts (host data)
  "The groups of the lines, circles, arcs and texts that the TOLERANCE DATA shows."
  (multiple-value-bind (height style) (%tolerance-size host data)
    (multiple-value-bind (at axes turn) (%tolerance-frame-function data)
      (let ((parts '()) (normal (third axes)))
        (labels ((look (variable)
                   (let ((color (%dimension-value host data variable)))
                     (and (integerp color) (/= 0 color) (list (cons 62 color)))))
                 (part (type look &rest groups) (push (cons (cons 0 type) (append look groups)) parts))
                 (line (look from to) (part "LINE" look (cons 10 from) (cons 11 to)))
                 (in-plane (x y) (%world->plane axes (funcall at x y)))
                 (sign (letter x y look)
                   (dolist (stroke (cddr (assoc letter *tolerance-signs*)))
                     (flet ((px (p) (+ x (* height (first p)))) (py (p) (+ y (* height (second p)))))
                       (case (first stroke)
                         (:circle (destructuring-bind (centre radius) (rest stroke)
                                    (part "CIRCLE" look (cons 10 (in-plane (px centre) (py centre)))
                                          (cons 40 (* height radius)) (cons 210 (copy-list normal)))))
                         (:arc (destructuring-bind (centre radius from to) (rest stroke)
                                 (flet ((angle (degrees) (mod (+ turn (* pi (/ degrees 180))) (* 2 pi))))
                                   (part "ARC" look (cons 10 (in-plane (px centre) (py centre))) (cons 40 (* height radius))
                                         (cons 50 (angle from)) (cons 51 (angle to)) (cons 210 (copy-list normal))))))
                         (t (loop for (a b) on stroke while b
                                  do (line look (funcall at (px a) (py a)) (funcall at (px b) (py b))))))))))
          (loop for (a b) in (%tolerance-lines host data) do (line (look "DIMCLRD") a b))
          (loop with look = (look "DIMCLRT")
                for (number nil cells) in (%tolerance-rows host data)
                for low = (- (* -2 height number) (/ height 2))
                do (loop for (x nil places share) in cells
                         unless (eq share :above)
                           do (loop for (run . place) in places
                                    for left = (+ x (/ height 2) place) for y = (if (eq share :below) (- low height) low)
                                    do (if (characterp run)
                                           (sign run left y look)
                                           (part "TEXT" look (cons 10 (in-plane left y)) (cons 40 height) (cons 1 run)
                                                 (cons 50 turn)
                                                 (cons 41 (%num (or (and style (%group (symbol-table-record-data style) 41)) 1)))
                                                 (cons 7 (if style (symbol-table-record-name style) "Standard"))
                                                 (cons 210 (copy-list normal)))))))
          (nreverse parts))))))
