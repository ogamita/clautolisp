;;;; command-text-cloud.lisp -- TXT2MTXT, REVCLOUD, COPYTOLAYER and -COPYTOLAYER.
;;;;
;;;; Measured on BricsCAD V26 (macOS), 2026-12-25: probes/sunset/probe-more-commands-8.lsp, -9.lsp and -10.lsp. TXT2MTXT on
;;;; AutoCAD 2022: probe-txt2mtxt-autocad.lsp; the others are not measured there, and what its documentation says otherwise is
;;;; done with its dialects, where noted.

(in-package #:clautolisp.cador)

;;; --- TXT2MTXT --------------------------------------------------------------------------------------------------------

(defstruct (source-text (:conc-name st-)) data along down)

(defun %st-group (text code default) (let ((value (%group (st-data text) code default))) (or value default)))

(defun %st-mtext-p (text) (equalp "MTEXT" (%data-type-string (st-data text))))

(defun %mtext-contents (data)
  (format nil "~{~A~}" (loop for code in '(3 1)
                             append (loop for pair in data when (eql code (car pair)) collect (%com-string (cdr pair))))))

(defun %mtext-number (number decimals)
  "NUMBER with at most DECIMALS, as in the codes of an MTEXT."
  (let* ((digits (format nil "~,vF" decimals number)) (digits (string-right-trim "." (string-right-trim "0" digits))))
    (cond ((string= digits "") "0") ((char= #\. (char digits 0)) (concatenate 'string "0" digits)) (t digits))))

(defun %text-as-mtext (string)
  "The STRING of a TEXT in an MTEXT: without braces, with its backslashes doubled."
  (with-output-to-string (out)
    (loop for char across string
          do (case char ((#\{ #\})) (#\\ (write-string "\\\\" out)) (t (write-char char out))))))

(defun %text-style-group (host name code default)
  (let ((record (cador-find-table-record host :style name)))
    (or (and record (%group (symbol-table-record-data record) code)) default)))

(defun %text-look-codes (host text first)
  "The codes that make the MTEXT, which looks as the text FIRST, look as TEXT there."
  (let* ((alone (%st-mtext-p text)) (style (%com-string (%st-group text 7 "Standard"))) (color (%st-group text 62 256)) (true-color (%st-group text 420 nil))
         (height (%st-group text 40 1.0d0)) (angle (%st-group text 51 0.0d0)) (width (%st-group text 41 1.0d0)))
    (with-output-to-string (out)
      (unless (and (eql color (%st-group first 62 256)) (eql true-color (%st-group first 420 nil)))
        (if true-color (format out "\\c~D;" true-color) (format out "\\C~D;" color)))
      (unless (string-equal style (%com-string (%st-group first 7 "Standard")))
        (format out "\\F~A;" (pathname-name (%com-string (%text-style-group host style 3 "txt")))))
      (unless (= height (%st-group first 40 1.0d0)) (format out "\\H~A;" (%mtext-number height 8)))
      ;; an MTEXT has neither, and its 41 is the width of its box
      (unless (or alone (= angle (%text-style-group host style 50 0.0d0)))
        (format out "\\Q~A;" (%mtext-number (/ (* 180 angle) pi) 5)))
      (unless (or alone (= width (%text-style-group host style 41 1.0d0)))
        (format out "\\W~A;" (%mtext-number width 8))))))

(defun %joined-texts (host texts)
  "The contents of the MTEXT for the sorted TEXTS: a space between those on a line, a new line otherwise; the look of one
that is not the last is in braces with it."
  (with-output-to-string (out)
    (loop for (text next) on texts
          for codes = (%text-look-codes host text (first texts))
          for string = (if (%st-mtext-p text) (%mtext-contents (st-data text)) (%text-as-mtext (%com-string (%st-group text 1 ""))))
          do (format out (if (and next (string/= "" codes)) "{~A~A}" "~A~A") codes string)
             (when next
               (write-string (if (> 1d-6 (abs (- (st-down text) (st-down next)))) " " "\\P") out)))))

(defun %shown-text (string)
  "STRING without the codes for lines under, over and through it, and with the characters the others stand for."
  (let ((string (%without-percent-codes string)))
    (with-output-to-string (out)
      (loop with i = 0 while (< i (length string))
            do (if (and (< (+ i 2) (length string)) (string= "%%" string :start2 i :end2 (+ i 2))
                        (find (char-downcase (char string (+ i 2))) "uok"))
                   (incf i 3)
                   (progn (write-char (char string i) out) (incf i)))))))

(defun %slant-of-letter (letter height slant side)
  "By how much a slant with the tangent SLANT moves the SIDE of the ink of LETTER, :LEFT or :RIGHT."
  (multiple-value-bind (left low right high)
      (clautolisp.autolisp-runtime:text-ink-box (string letter) height :bricscad t)
    (declare (ignore left right))
    (* slant (if (eq (plusp slant) (eq side :left)) low high))))

(defun %text-corner (host data attachment)
  "Where the MTEXT of the TEXT DATA has its point ATTACHMENT, 1, 2 or 3, in the plane of the text: by the ink of the text,
and at its height over the base line. The way from the text height down to the ink stays upright when the text is turned,
as BricsCAD V26 does it."
  (let* ((style (%com-string (%group data 7 "Standard"))) (font (%com-string (%text-style-group host style 3 "")))
         (shown (%shown-text (%com-string (%group data 1 ""))))
         (height (%num (%group data 40 1.0d0))) (slant (tan (%num (%group data 51 0.0d0))))
         (way (%direction (%num (%group data 50 0.0d0)))) (point (%3d (%group data 10 '(0 0 0)))))
    (multiple-value-bind (left low right high)
        (clautolisp.autolisp-runtime:text-ink-box shown height
                                                  :width-factor (%group data 41 1.0d0) :bricscad (%command-bricscad-p))
      (declare (ignore low))
      (when (string/= "" shown)
        (incf left (%slant-of-letter (char shown 0) height slant :left))
        (incf right (%slant-of-letter (char shown (1- (length shown))) height slant :right)))
      ;; the letters of an SHX font begin where the text does
      (when (and (string-not-equal "Standard" style) (member (pathname-type font) '(nil "shx") :test #'equalp))
        (setf left 0.0d0 high height))
      (let ((aside (+ (* (first way) (case attachment (1 left) (2 (/ (+ left right) 2)) (t right)))
                      (* (second way) (- height high)))))
        (list (+ (first point) (* aside (first way)) (- (* height (second way))))
              (+ (second point) (* aside (second way)) (* height (first way)))
              (third point))))))

(defun %sorted-texts (texts)
  "The data TEXTS as SOURCE-TEXTs from the top down, and from left to right on a line, as the first of TEXTS is turned."
  (let* ((way (if (equalp "MTEXT" (%data-type-string (first texts)))
                  (%text-direction-of (first texts))
                  (%direction (%num (%group (first texts) 50 0.0d0)))))
         (up (list (- (second way)) (first way))))
    (stable-sort (loop for data in texts for (x y) = (%group data 10 '(0 0 0))
                       collect (make-source-text
                                :data data
                                :along (+ (* x (first way)) (* y (second way)))
                                ;; an MTEXT is over its point by nothing, a TEXT by its height
                                :down (- (if (equalp "MTEXT" (%data-type-string data)) (%num (%group data 40 1.0d0)) 0)
                                         (+ (* x (first up)) (* y (second up))))))
                 (lambda (one other)
                   (if (> 1d-6 (abs (- (st-down one) (st-down other))))
                       (< (st-along one) (st-along other))
                       (< (st-down one) (st-down other)))))))

(defun %mtext-of-texts (host texts)
  "The groups of the MTEXT that takes the place of the TEXTs and MTEXTs with the data TEXTS. An MTEXT that is the first
keeps its own groups but for the contents."
  (let* ((sorted (%sorted-texts texts)) (first (first sorted)) (contents (%joined-texts host sorted)))
    (if (%st-mtext-p first)
        (append (loop for pair in (st-data first)
                      for code = (and (consp pair) (car pair))
                      until (and (integerp code) (<= 1000 code))
                      unless (member code '(-1 -2 5 330 102 360 1 3 42 43)) collect pair)
                (list (cons 1 contents)))
        (let* ((normal (%3d (%st-group first 210 '(0 0 1)))) (axes (%plane-axes normal))
               (attachment (case (%st-group first 72 0) ((1 4) 2) (2 3) (t 1))))
          (append (list (cons 0 "MTEXT") (cons 100 "AcDbEntity") (cons 100 "AcDbMText") (cons 8 (%st-group first 8 "0")))
                  (loop for code in '(6 62 420 370 440 48) for pair = (assoc code (st-data first)) when pair collect pair)
                  (list (cons 10 (%plane->world axes (%text-corner host (st-data first) attachment)))
                        (cons 40 (%num (%st-group first 40 1.0d0))) (cons 41 0.0d0) (cons 71 attachment) (cons 72 1)
                        (cons 1 contents) (cons 7 (%st-group first 7 "Standard")) (cons 210 normal)
                        (cons 11 (%tidy (%plane->world axes (%spatial (%direction (%num (%st-group first 50 0.0d0)))))))
                        (cons 73 (if (%command-bricscad-p) 2 1)) (cons 44 1.0d0)))))))

;;; AutoCAD 2022 makes one paragraph of the texts, words that wrap at the width of what was selected, and says how a text
;;; looks where that changes, without braces (probes/sunset/probe-txt2mtxt-autocad.lsp).

(defun %autocad-text-as-mtext (string)
  "The STRING of a TEXT as AutoCAD writes it in an MTEXT: its braces and backslashes behind a backslash, %%u, %%o and %%k
as the codes of the MTEXT."
  (let ((on '()) (i 0))
    (with-output-to-string (out)
      (loop while (< i (length string))
            do (let* ((char (char string i))
                      (code (and (char= char #\%) (< (+ i 2) (length string)) (char= #\% (char string (1+ i)))
                                 (assoc (char string (+ i 2)) '((#\u . #\l) (#\o . #\o) (#\k . #\k)) :test #'char-equal))))
                 (cond (code
                        (let ((letter (cdr code)))
                          (format out "\\~A" (if (member letter on) letter (char-upcase letter)))
                          (setf on (if (member letter on) (remove letter on) (cons letter on))))
                        (incf i 3))
                       (t (when (find char "{}\\") (write-char #\\ out)) (write-char char out) (incf i))))))))

(defun %autocad-contents (string)
  "The contents STRING of an MTEXT with its paragraphs joined."
  (with-output-to-string (out)
    (loop with i = 0 while (< i (length string))
          do (let ((code (and (char= #\\ (char string i)) (< (1+ i) (length string)) (char string (1+ i)))))
               (cond ((eql code #\P) (write-char #\Space out) (incf i 2))
                     (code (write-string string out :start i :end (+ i 2)) (incf i 2))
                     (t (write-char (char string i) out) (incf i)))))))

(defun %st-width (host text)
  "The width factor of TEXT; that of its style when it is an MTEXT, whose 41 is the width of its box."
  (let ((of-style (%num (%text-style-group host (%com-string (%st-group text 7 "Standard")) 41 1.0d0))))
    (if (%st-mtext-p text) of-style (%num (%st-group text 41 of-style)))))

(defun %autocad-font-code (host style)
  "The font in STYLE for \\F; without a type AutoCAD gives no name."
  (let ((font (%com-string (%text-style-group host style 3 "")))) (if (pathname-type font) font "")))

(defun %autocad-joined-texts (host texts)
  "The contents of AutoCAD's MTEXT for the sorted TEXTS."
  (let* ((first (first texts)) (height (%num (%st-group first 40 1.0d0))) (color (list (%st-group first 62 256) (%st-group first 420 nil)))
         (style (%com-string (%st-group first 7 "Standard"))) (width (%num (%text-style-group host style 41 1.0d0))) (sentence nil))
    (with-output-to-string (out)
      (dolist (text texts)
        (let ((its-height (%num (%st-group text 40 1.0d0))) (its-color (list (%st-group text 62 256) (%st-group text 420 nil)))
              (its-style (%com-string (%st-group text 7 "Standard"))) (its-width (%st-width host text))
              (string (if (%st-mtext-p text)
                          (%autocad-contents (%mtext-contents (st-data text)))
                          (%autocad-text-as-mtext (%com-string (%st-group text 1 ""))))))
          (unless (eq text first) (write-string (if sentence "  " " ") out))
          (unless (= height its-height) (format out "\\H~,4F;" (setf height its-height)))
          (unless (equal color its-color)
            (setf color its-color)
            (let ((true-color (second color)))
              (if true-color
                  (let ((red (ldb (byte 8 16) true-color)) (green (ldb (byte 8 8) true-color)) (blue (ldb (byte 8 0) true-color)))
                    (format out "\\C~D;\\c~D;" (clautolisp.autolisp-runtime:aci-nearest-index red green blue)
                            (logior (ash blue 16) (ash green 8) red)))
                  (format out "\\C~D;" (first color)))))
          (unless (string-equal style its-style)
            (format out "\\F~A;" (%autocad-font-code host (setf style its-style))))
          (unless (= width its-width) (format out "\\W~,4F;" (setf width its-width)))
          (write-string string out)
          (setf sentence (and (plusp (length string)) (char= #\. (char string (1- (length string)))))))))))

(defun %lines-of-texts (texts)
  "The sorted TEXTS line by line: one less than half its height lower than the one before is on the same line."
  (let ((lines '()))
    (dolist (text texts)
      (let ((last (first (first lines))))
        (if (and last (> (/ (%num (%st-group text 40 1.0d0)) 2) (- (st-down text) (st-down last))))
            (push text (first lines))
            (push (list text) lines))))
    (loop for line in (reverse lines) collect (stable-sort (reverse line) #'< :key #'st-along))))

(defun %box-of-text (host text)
  "(values WIDTH LOW HIGH SLANTED) of TEXT, by the advances of its letters; an MTEXT is as wide as its widest paragraph.
SLANTED is what its slant adds to the width."
  (let ((height (%num (%st-group text 40 1.0d0))) (factor (%st-width host text)) (slant (tan (%num (%st-group text 51 0.0d0))))
        (width 0.0d0) (low 0.0d0) (high 0.0d0))
    (flet ((box (string)
             (multiple-value-bind (x0 y0 x1 y1 advance)
                 (clautolisp.autolisp-runtime:text-ink-box string height :width-factor factor)
               (declare (ignore x0 x1))
               (setf low (min low y0) high (max high y1))
               advance)))
      (if (%st-mtext-p text)
          (loop for runs in (handler-case (%mtext-runs (%mtext-contents (st-data text)) height) (unknown-mtext-code () '()))
                do (setf width (max width (loop for run in runs unless (third run) sum (box (second run))))))
          (setf width (box (%shown-text (%com-string (%st-group text 1 "")))))))
    (values width low high (if (%st-mtext-p text) 0.0d0 (* slant high)))))

(defun %width-of-texts (host texts way)
  "How wide AutoCAD makes the MTEXT of the sorted TEXTS: the box around them all along the axes, seen along the direction
WAY of the text, and half a percent."
  (let ((points '()))
    (dolist (text texts)
      (multiple-value-bind (width low high slanted) (%box-of-text host text)
        (let ((its-way (%direction (if (%st-mtext-p text) 0.0d0 (%num (%st-group text 50 0.0d0)))))
              (at (%group (st-data text) 10 '(0 0 0))))
          (dolist (x (list 0.0d0 (+ width slanted)))
            (dolist (y (list low high))
              (push (list (+ (first at) (- (* x (first its-way)) (* y (second its-way))))
                          (+ (second at) (* x (second its-way)) (* y (first its-way))))
                    points))))))
    (flet ((extent (key) (- (reduce #'max points :key key) (reduce #'min points :key key))))
      (* 1.005d0 (+ (abs (* (extent #'first) (first way))) (abs (* (extent #'second) (second way))))))))

(defun %autocad-line-spacing (lines)
  "The factor of the line spacing of the MTEXT for LINES: that of the texts when they all have one height and one distance."
  (let* ((texts (mapcar #'first lines)) (height (%num (%st-group (first texts) 40 1.0d0)))
         (steps (loop for (one next) on texts while next collect (- (st-down next) (st-down one))))
         (factor (if steps (/ (first steps) (* 5/3 height)) 1.0d0)))
    (if (and (<= 1/4 factor 4)
             (every (lambda (step) (> 1d-6 (abs (- step (first steps))))) steps)
             (notany #'%st-mtext-p texts)
             (every (lambda (text) (= height (%st-group text 40 1.0d0))) (apply #'append lines)))
        factor 1.0d0)))

(defun %autocad-text-corner (host data attachment)
  "Where AutoCAD's MTEXT of the TEXT DATA has its point ATTACHMENT, 1, 2 or 3, in the plane of the text: at its height, by
the ink of the string as it is written, whatever the width factor and the slant."
  (let* ((style (%com-string (%group data 7 "Standard"))) (font (%com-string (%text-style-group host style 3 "")))
         (height (%num (%group data 40 1.0d0))) (way (%direction (%num (%group data 50 0.0d0)))) (point (%3d (%group data 10 '(0 0 0)))))
    (multiple-value-bind (left low right high)
        (clautolisp.autolisp-runtime:text-ink-box (%com-string (%group data 1 "")) height)
      (declare (ignore low high))
      (when (and (string-not-equal "Standard" style) (member (pathname-type font) '(nil "shx") :test #'equalp)) (setf left 0.0d0))
      (let ((aside (case attachment (1 left) (2 (/ (+ left right) 2)) (t right))))
        (list (- (+ (first point) (* aside (first way))) (* height (second way)))
              (+ (second point) (* aside (second way)) (* height (first way)))
              (third point))))))

(defun %autocad-mtext-of-texts (host texts)
  "The groups of the MTEXT that AutoCAD puts in the place of the TEXTs and MTEXTs with the data TEXTS."
  (let* ((lines (%lines-of-texts (%sorted-texts texts))) (sorted (apply #'append lines)) (first (first sorted)) (data (st-data first))
         (height (%num (%st-group first 40 1.0d0))) (normal (%3d (%st-group first 210 '(0 0 1)))) (axes (%plane-axes normal))
         (mtext (%st-mtext-p first)) (place (%st-group first 71 1))
         (attachment (if mtext (1+ (mod (1- place) 3)) (case (%st-group first 72 0) ((1 4) 2) (2 3) (t 1))))
         (way (if mtext (%text-direction-of data) (%direction (%num (%st-group first 50 0.0d0)))))
         (width (%width-of-texts host sorted way))
         (corner (if mtext
                     ;; what is over the point of an MTEXT with a point at its middle or its foot
                     (let* ((tall (or (nth-value 1 (%mtext-extents (%mtext-contents data) height (%num (%st-group first 41 0.0d0)))) 0))
                            (over (* tall (floor (1- place) 3) 1/2)) (point (%3d (%st-group first 10 '(0 0 0)))))
                       (list (- (first point) (* over (second way))) (+ (second point) (* over (first way))) (third point)))
                     (%plane->world axes (%autocad-text-corner host data attachment)))))
    (append (list (cons 0 "MTEXT") (cons 100 "AcDbEntity") (cons 100 "AcDbMText") (cons 8 (%st-group first 8 "0")))
            (loop for code in '(6 62 420 370 440 48) for pair = (assoc code data) when pair collect pair)
            (list (cons 10 corner) (cons 40 height) (cons 41 width) (cons 71 attachment) (cons 72 5)
                  (cons 1 (%autocad-joined-texts host sorted)) (cons 7 (%st-group first 7 "Standard")) (cons 210 normal)
                  (cons 11 (%tidy (if mtext (%spatial way) (%plane->world axes (%spatial way)))))
                  (cons 73 1) (cons 44 (%autocad-line-spacing lines))))))

(defun %cmd-txt2mtxt (host tokens)
  "TXT2MTXT: the TEXTs and MTEXTs selected become one MTEXT, from the top down."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (let ((texts (remove-if-not (lambda (entity) (member (entity-handle-kind entity) '(:text :mtext))) entities)))
      (when (and texts (not (%input-ended-early-p)))
        (let ((data (funcall (if (%command-bricscad-p) #'%mtext-of-texts #'%autocad-mtext-of-texts) host (mapcar #'entity-handle-data texts)))
              (*command-draws* nil))
          (dolist (text texts) (%erase-entity-and-run host text))
          (%command-entity host data))))
    rest))

;;; --- REVCLOUD --------------------------------------------------------------------------------------------------------

(defparameter *cloud-bulge* (tan (/ (* 110 pi) 720)) "Of each arc of a cloud, which turns by 110 degrees.")

(defun %cloud-steps (host)
  "A function that gives the length of the next arc. Between two different lengths the products choose at random; here the
lengths vary too, but are the same each time."
  (let* ((approximate (%num (%sysvar-value host "REVCLOUDAPPROXARCLEN" 0)))
         (least (%num (%sysvar-value host "REVCLOUDMINARCLENGTH" 0.5d0)))
         (most (max least (%num (%sysvar-value host "REVCLOUDMAXARCLENGTH" 0.5d0))))
         (part 0.0d0))
    (when (and (not (%command-bricscad-p)) (plusp approximate))
      (setf least approximate most approximate))
    (lambda ()
      (setf part (mod (+ part 0.6180339887498949d0) 1))
      (max 1d-6 (+ least (* part (- most least)))))))

(defun %cloud-distances (host length closed)
  "Where the arcs of a cloud along a path of LENGTH begin, and the end of one that is not CLOSED."
  (let ((step (%cloud-steps host)) (at 0.0d0))
    ;; no more arcs than anybody would draw
    (when (< 100000 (/ length (funcall step))) (setf step (constantly (/ length 100000))))
    (append (loop while (< at (- length (* 1d-9 length))) collect at do (incf at (funcall step)))
            (unless closed (list length)))))

(defun %point-along (corners distance)
  "The point at DISTANCE along the path through CORNERS."
  (loop for (from to) on corners while to
        for length = (%vlen (%v- to from))
        do (if (<= distance length)
               (return (if (zerop length) from (%v+ from (%v* (/ distance length) (%v- to from)))))
               (decf distance length))
        finally (return (first (last corners)))))

(defun %draw-cloud (host points closed bulge &key (normal '(0 0 1)) elevation)
  (%command-entity host
    (append (%pline-data host (loop for point in points collect (make-pline-vertex :point (%3d point) :bulge bulge)) closed elevation)
            (unless (equal '(0 0 1) normal) (list (cons 210 (%3d normal)))))))

(defun %cloud-of-corners (host corners closed bulge)
  "The cloud along the straight sides between CORNERS, counterclockwise when CLOSED."
  (let* ((path (if closed (append corners (list (first corners))) corners))
         (length (loop for (from to) on path while to sum (%vlen (%v- to from)))))
    (when (plusp length)
      (%draw-cloud host (loop for at in (%cloud-distances host length closed) collect (%point-along path at)) closed bulge))))

(defun %turn-of-points (points)
  "Positive for POINTS that go counterclockwise."
  (loop for ((x1 y1) (x2 y2)) on (append points (list (first points)))
        while x2 sum (- (* x1 y2) (* x2 y1))))

(defun %cloud-of-entity (host entity reversed)
  "The cloud along ENTITY, which it takes the place of unless DELOBJ is 0."
  (let ((curve (%curve-of host entity)))
    (when curve
      (let* ((length (clautolisp.autolisp-host:curve-length curve)) (closed (clautolisp.autolisp-host:curve-closed-p curve))
             (normal (%3d (or (%entity-group-value entity 210) '(0 0 1)))) (axes (%plane-axes normal))
             (points (loop for at in (%cloud-distances host length closed)
                           collect (%world->plane axes
                                                  (%3d (cond ((zerop at) (clautolisp.autolisp-host:curve-start-point curve))
                                                             ((= at length) (clautolisp.autolisp-host:curve-end-point curve))
                                                             (t (clautolisp.autolisp-host:curve-point-at-dist curve at)))))))
             (outwards (if (and closed (minusp (%turn-of-points points))) (- *cloud-bulge*) *cloud-bulge*))
             (*command-draws* nil))
        (unless (eql 0 (%sysvar-value host "DELOBJ" 3)) (%erase-entity-and-run host entity))
        (%draw-cloud host points closed (if reversed (- outwards) outwards)
                     :normal (if (equal normal '(0.0d0 0.0d0 1.0d0)) '(0 0 1) normal) :elevation (third (first points)))))))

(defun %cmd-revcloud (host tokens)
  "REVCLOUD: Arc length and Style, which stay for the next one; then a rectangle, a polygon, a path or an object."
  (labels ((option (&rest names) (when (apply #'%command-option-p (first tokens) names) (pop tokens) t))
           (number () (when (%command-token-number (first tokens)) (%command-token-number (pop tokens))))
           (mode (value) (cador-set-sysvar host "REVCLOUDCREATEMODE" value))
           (arc-lengths ()
             ;; AutoCAD 2021 and later ask one length, BricsCAD the least and the greatest one
             (%report-edit-option "Arc length of REVCLOUD" "it asks one length" "it asks the least and the greatest length")
             (if (%command-bricscad-p)
                 (let* ((least (number)) (most (and least (number))))
                   (when (and most (< 0 least) (<= least most))
                     (cador-set-sysvar host "REVCLOUDMINARCLENGTH" least)
                     (cador-set-sysvar host "REVCLOUDMAXARCLENGTH" most)))
                 (let ((length (number)))
                   (when (and length (plusp length)) (cador-set-sysvar host "REVCLOUDAPPROXARCLEN" length)))))
           (reversed-p () (cond ((option "y" "yes") t) ((or (option "n" "no") (equal (first tokens) "")) nil)))
           (points ()
             (let ((points '()))
               (loop
                 (cond ((%command-token-point (first tokens)) (push (%command-token-point (pop tokens)) points))
                       ((and points (option "u" "undo")) (pop points))
                       ((equal (first tokens) "") (pop tokens) (return))
                       (t (return))))
               (reverse points)))
           (rectangle ()
             (let ((from (%command-token-point (first tokens))) (to (%command-token-point (second tokens))))
               (when (and from to)
                 (setf tokens (cddr tokens))
                 (destructuring-bind (x1 y1 &rest height) from
                   (let* ((x2 (first to)) (y2 (second to)) (one (list* x2 y1 height)) (other (list* x1 y2 height)))
                     (%cloud-of-corners host (append (list from)
                                                     (if (plusp (* (- x2 x1) (- y2 y1)))
                                                         (list one (list* x2 y2 height) other)
                                                         (list other (list* x2 y2 height) one)))
                                        t *cloud-bulge*))))))
           (polygon ()
             (let ((points (points)))
               (when (rest points)
                 (%cloud-of-corners host points t (if (minusp (%turn-of-points points)) (- *cloud-bulge*) *cloud-bulge*)))))
           (freehand ()
             (let ((points (points)))
               (when (rest points) (%cloud-of-corners host points nil (if (reversed-p) (- *cloud-bulge*) *cloud-bulge*)))))
           (object ()
             ;; the point of a pick is wanted in the world
             (multiple-value-bind (entity rest) (let ((*command-draws* nil)) (%take-picked-entity host tokens))
               (unless (eq rest :none)
                 (setf tokens rest)
                 (when entity (let ((reversed (reversed-p))) (%cloud-of-entity host entity reversed)))))))
    (loop
      (cond ((option "a" "arc") (arc-lengths))
            ((option "s" "style")
             (cond ((option "n" "normal") (cador-set-sysvar host "REVCLOUDARCSTYLE" 0))
                   ((option "c" "calligraphy") (cador-set-sysvar host "REVCLOUDARCSTYLE" 1))))
            ((option "r" "rectangular") (mode 1) (rectangle) (return))
            ((option "p" "polygonal") (mode 2) (polygon) (return))
            ((option "f" "freehand") (mode 0) (return (when (%command-token-point (first tokens)) (freehand))))
            ((option "o" "object" "e" "entity") (object) (return))
            ((%command-token-point (first tokens))
             (case (%sysvar-value host "REVCLOUDCREATEMODE" 1) (0 (freehand)) (2 (polygon)) (t (rectangle)))
             (return))
            ((equal (first tokens) "") (pop tokens) (return))
            (t (return))))
    tokens))

;;; --- COPYTOLAYER, -COPYTOLAYER ---------------------------------------------------------------------------------------

(defun %copy-to-layer (host entities layer tokens)
  "Copy ENTITIES to LAYER; the TOKENS give a base point and a second one, a displacement, or RETURN for the same place."
  (let* ((base (%command-token-point (first tokens))) (way (list 0.0d0 0.0d0 0.0d0)))
    (cond ((or base (%command-option-p (first tokens) "d" "displacement"))
           (multiple-value-bind (vector rest) (%take-displacement tokens)
             (unless vector (return-from %copy-to-layer rest))
             (setf way vector tokens rest)))
          ((or (equal (first tokens) "") (%command-option-p (first tokens) "x" "exit")) (pop tokens))
          (t (return-from %copy-to-layer tokens)))
    (dolist (entity entities)
      (%put-on-layer host (%copy-moved host entity (apply #'%translation way) :in-command t) layer))
    tokens))

(defun %cmd-copytolayer (host tokens)
  "COPYTOLAYER: a selection, an object on the layer wanted, and where to. Name opens a dialog, and ends the command here."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (if entities
        (multiple-value-bind (picked after) (%take-picked-entity host rest)
          (cond ((eq after :none) rest)
                (picked (%copy-to-layer host entities (%entity-layer-name picked) after))
                (t after)))
        rest)))

(defun %cmd-copytolayer-by-name (host tokens)
  "-COPYTOLAYER (documented; V26 stopped at the name when it was probed): a selection, the name of the layer or = and an object on it, and where to."
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (cond ((null entities) rest)
          ((equal (first rest) "=")
           (multiple-value-bind (picked after) (%take-picked-entity host (rest rest))
             (if (and picked (not (eq after :none))) (%copy-to-layer host entities (%entity-layer-name picked) after) rest)))
          ((and (%plain-string-token (first rest)) (string/= "" (first rest)))
           (let ((name (first rest)))
             (%ensure-layer host name)
             (%copy-to-layer host entities (symbol-table-record-name (cador-find-table-record host :layer name)) (rest rest))))
          (t rest))))

(define-cador-command "TXT2MTXT" '%cmd-txt2mtxt)
(define-cador-command "REVCLOUD" '%cmd-revcloud)
(define-cador-command "COPYTOLAYER" '%cmd-copytolayer)
(define-cador-command "-COPYTOLAYER" '%cmd-copytolayer-by-name)
