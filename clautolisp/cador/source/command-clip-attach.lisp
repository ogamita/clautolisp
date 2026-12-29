;;;; command-clip-attach.lisp -- CLIP and -ATTACH, which go on as the command for the kind of the object or of the file; INSERTALIGNED of
;;;; BricsCAD, and its DMREVOLVE.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-more-commands-35.lsp and -36.lsp.

(in-package #:clautolisp.cador)

;;; --- CLIP -----------------------------------------------------------------------------------------------------------

(defun %cmd-clip (host tokens)
  "CLIP: one object, asked for until there is one that can be clipped or RETURN; then what XCLIP, IMAGECLIP, PDFCLIP or VPCLIP asks."
  (loop
    (when (or (null tokens) (%note-input-end (first tokens))) (return '()))
    (when (equal "" (first tokens)) (return (rest tokens)))
    (multiple-value-bind (entity point rest) (%take-pick host tokens)
      (declare (ignore point))
      (let ((kind (and entity (entity-handle-kind entity))))
        (cond ((eq :image kind) (return (funcall '%cmd-imageclip host tokens)))
              ((and entity (%underlay-p entity)) (return (%cmd-pdfclip host tokens)))
              ((and entity (or (eq :viewport kind) (%viewport-of-boundary host entity))) (return (funcall '%cmd-vpclip host tokens)))
              ((eq :insert kind)
               (%report-edit-option "CLIP of a block insert" "XCLIP starts, which asks for its objects" "XCLIP goes on with this insert")
               (return (funcall '%cmd-xclip host (if (%command-bricscad-p) (list* (first tokens) "" rest) rest))))
              (t (when entity (%note-refused-input "an object that cannot be clipped, for CLIP"))
                 (pop tokens)))))))

(define-cador-command "CLIP" '%cmd-clip)

;;; --- -ATTACH -------------------------------------------------------------------------------------------------------

(defparameter *image-file-types*
  '("png" "jpg" "jpeg" "jpe" "jfif" "bmp" "dib" "rle" "tif" "tiff" "gif" "pcx" "tga" "pct" "pict" "ecw" "sid" "jp2" "j2k" "cal" "rst")
  "The types of the files that -ATTACH takes for images.")

(defun %cmd-attach (host tokens)
  "-ATTACH: a file. A drawing, a DXF file too, as for -XREF: Attachment, which RETURN means, or Overlay, then the point, the scales and the rotation; an image: the
point, the scale and the rotation. AutoCAD asks for the file again when it cannot be attached, but not after RETURN."
  (loop
    (let ((path (and tokens (not (%note-input-end (first tokens))) (%text-token (first tokens)) (pop tokens))))
      (when (or (null path) (string= path "")) (return tokens))
      (let* ((name (%file-base (substitute #\/ #\\ path))) (dot (position #\. name :from-end t))
             (type (and dot (string-downcase (subseq name (1+ dot))))))
        (flet ((drop-returns ()
                 ;; there is no default for the point
                 (loop while (equal "" (first tokens)) do (pop tokens)))
               (point-there-p ()
                 ;; without one nothing is attached, not even the definition
                 (some #'%command-token-point (remove-if-not #'stringp tokens))))
          (cond ((not (%image-file host path)) (%note-refused-input "~A, for -ATTACH: there is no such file" path))
                ((member type '("dwg" "dxf") :test #'equal)
                 (let ((overlay (%command-option-p (first tokens) "o" "overlay")))
                   (when (or overlay (equal "" (first tokens)) (%command-option-p (first tokens) "a" "attachment" "attach"))
                     (pop tokens))
                   (drop-returns)
                   (return (if (point-there-p) (%xref-attach host (cons path tokens) overlay) '()))))
                ((member type *image-file-types* :test #'equal)
                 (when (equal "" (first tokens))
                   (%report-edit-option "RETURN for the point of an image" "the image is at 0,0" "the point is asked for again")
                   (when (%command-bricscad-p) (drop-returns)))
                 (return (if (or (equal "" (first tokens)) (point-there-p)) (%attach-image host (cons path tokens) nil) '())))
                (t (%note-refused-input "~A, for -ATTACH: files of this type are not attached" path))))
        (when (%command-bricscad-p) (return tokens))))))

(define-cador-command "-ATTACH" '%cmd-attach)

;;; --- INSERTALIGNED -------------------------------------------------------------------------------------------------

(defun %aligned-place (host point)
  "(values PLACE ANGLE FOUND): the nearest point of the curve that POINT is on, and its direction there, from -90 degrees, which is
excluded, to 90. Without a curve POINT, the direction X of the UCS, and NIL."
  (let* ((entity (let ((*pick-tolerance* (max *pick-tolerance* (%snap-aperture host)))) (%pick-entity host point)))
         (at (and entity (first (ignore-errors (%snap-points host entity :nea (%3d point) nil)))))
         (way (and at (ignore-errors (%direction-of-pick host entity at)))))
    (flet ((angle (way) (atan (second way) (first way))))
      (if (and way (< 1d-12 (%vlen (%xy way))))
          (let ((angle (angle way)))
            (values at
                    (cond ((< (/ pi 2) (- angle 1d-9)) (- angle pi))
                          ((<= angle (+ (/ pi -2) 1d-9)) (+ angle pi))
                          (t angle))
                    t))
          (values (%3d point) (angle (second (%ucs-frame host))) nil)))))

(defun %cmd-insertaligned (host tokens)
  "INSERTALIGNED: the name of a block or a file, RETURN for the last one; Scale, X, Y, Z or Multiple; the point, on a curve that the block
is turned along; and a point that tells the side: the block is mirrored in X or in Y, or in both, so that it opens towards it. Multiple goes
on with points until RETURN."
  (let* ((answer (%plain-string-token (first tokens)))
         (name (if (equal "" answer) (princ-to-string (%sysvar-value host "INSNAME" "")) answer))
         (scales (list 1.0d0 1.0d0 1.0d0)) (multiple nil) (*command-ucs* nil))
    (when (or (null name) (string= name "") (%command-option-p name "?")) (return-from %cmd-insertaligned (rest tokens)))
    (setf name (%insert-command-block host name))
    (unless name (return-from %cmd-insertaligned '()))
    (let ((*answers* (rest tokens)) (factor (%insertion-factor host name)) (signs (list -1 -1)))
      (labels ((place (at angle)
                 (%place-block host name at (* factor (first scales) (first signs)) (* factor (second scales) (second signs))
                               (* factor (third scales)) (if (minusp angle) (+ angle (* 2 pi)) angle)
                               :layer (%current-layer-name host)))
               (scale () (loop (let ((number (%answer '(:number)))) (when (and number (/= 0 number)) (return number)))))
               (side (at angle found)
                 ;; the signs for a point; without a curve RETURN is no mirror
                 (let ((to (if found (%answer-point) (%answer '(:point)))))
                   (if (null to)
                       (setf signs (list 1 1))
                       (let ((way (%v- (%3d to) at)) (c (cos angle)) (s (sin angle)))
                         (setf signs (list (if (< 1d-9 (+ (* c (first way)) (* s (second way)))) 1 -1)
                                           (if (< 1d-9 (- (* c (second way)) (* s (first way)))) 1 -1))))))))
        (catch 'no-more-answers
          (let ((point nil))
            (loop until point
                  do (multiple-value-bind (answer key)
                         (%answer '(:point) '(:s "s" "scale") '(:x "x") '(:y "y") '(:z "z") '(:m "m" "multiple"))
                       (case key
                         (:s (setf scales (make-list 3 :initial-element (scale))))
                         (:x (setf (first scales) (scale)))
                         (:y (setf (second scales) (scale)))
                         (:z (setf (third scales) (scale)))
                         (:m (setf multiple t))
                         (t (setf point answer)))))
            (multiple-value-bind (at angle found) (%aligned-place host point)
              (side at angle found)
              (place at angle)
              (loop while multiple
                    do (let ((next (%answer '(:point))))
                         (unless next (return))
                         ;; away from a curve the block stays turned as the one before
                         (multiple-value-bind (there way found) (%aligned-place host next)
                           (when found (setf angle way))
                           (place there angle)))))))
        *answers*))))

(define-cador-command "INSERTALIGNED" '%cmd-insertaligned)

;;; --- DMREVOLVE -----------------------------------------------------------------------------------------------------

(defun %cmd-dmrevolve (host tokens)
  "DMREVOLVE: REVOLVE, with an object for the axis, or Xaxis, Yaxis, Zaxis, or 2Points, which RETURN means."
  (let ((*axis-is-picked* t)) (%cmd-revolve host tokens)))

(define-cador-command "DMREVOLVE" '%cmd-dmrevolve)
