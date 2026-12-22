(in-package #:clautolisp.autolisp-opendcl)

;;;; pictures.lisp -- the functions of picture boxes.
;;;;
;;;; The renderer has the pictures and draws. A drawing is not a property: it is
;;;; sent as it is made, and lasts until the picture box is painted again. A
;;;; function that draws does nothing, and returns nil, when the box cannot be
;;;; seen, as in the handler of Initialize.

(defparameter *drawings*
  '(("DrawLine" :line :integer :integer :integer :integer :colour)
    ;; centre, radius, a point in the direction of the start, one in that of the end
    ("DrawArc" :arc :integer :integer :integer :integer :integer :integer
     :integer :colour)
    ;; a corner, width, height
    ("DrawCircle" :circle :integer :integer :integer :integer :colour)
    ("DrawEdge" :edge :integer :integer :integer :integer :integer)
    ("DrawFocusRect" :focus-rect :integer :integer :integer :integer)
    ("DrawHatchRect" :hatch :integer :integer :integer :integer :colour :integer)
    ("DrawRect" :rect :integer :integer :integer :integer :colour)
    ("DrawSolidRect" :solid-rect :integer :integer :integer :integer :colour)
    ("DrawText" :text :integer :integer :colour :background :string
     (:side "TL" "TC" "TR" "BL" "BC" "BR") :flag)
    ("DrawWrappedText" :wrapped-text :integer :integer :integer :colour
     :background :string (:side "L" "C" "R"))
    ("PaintPicture" :picture :integer :integer :integer :enabled :flag))
  "For each function, what the renderer calls the drawing and the kinds of the
numbers and strings that make one.")

(defun whole-number (value)
  "The integer that VALUE, a number, is; NIL when it is not one."
  (cond ((integerp value) value)
        ((and (floatp value) (< (abs value) 1d9))
         (let ((integer (round value)))
           (and (< (abs (- value integer)) 1d-8) integer)))))

(defun take-whole-number ()
  (need-argument)
  (prog1 (or (whole-number (first *arguments*))
             (argument-error "an integer is expected"))
    (pop *arguments*)))

(defun red-green-blue-p (values)
  (and (= (length values) 3)
       (every (lambda (value)
                (let ((number (whole-number value)))
                  (and number (<= 0 number 255))))
              values)))

(defun take-colour ()
  "A colour: a number, or three for red, green and blue, in a list or not."
  (need-argument)
  (let ((next (first *arguments*)))
    (cond ((consp next)
           (unless (and (proper-list-p next) (red-green-blue-p next))
             (argument-error "three numbers from 0 to 255 are expected"))
           (pop *arguments*)
           (mapcar #'whole-number next))
          ((and (<= 3 (length *arguments*))
                (red-green-blue-p (subseq *arguments* 0 3)))
           (list (take-whole-number) (take-whole-number) (take-whole-number)))
          (t (take-whole-number)))))

(defun take-part (kind)
  "What a drawing has at a place for KIND: see *DRAWINGS*."
  (case kind
    (:integer (take-whole-number))
    (:colour (take-colour))
    ;; none is white, whatever the documentation says
    (:background (if (and *arguments* (not (string-next-p))) (take-colour) nil))
    (:string (take-string))
    (:slide (take-slide))
    (:flag (take-optional-flag nil))
    (:enabled (take-optional-flag t))
    (t (destructuring-bind (&rest sides) (rest kind)
         (if (string-next-p)
             (let ((side (string-upcase (take-string))))
               (or (find side sides :test #'string=) (first sides)))
             (let ((number (take-whole-number)))
               (or (and (<= 0 number) (nth number sides))
                   (argument-error "a number from 0 to ~D is expected"
                                   (1- (length sides))))))))))

(defun take-drawing (name kinds)
  "One drawing: NAME, then what KINDS says."
  (cons name (loop for kind in kinds collect (take-part kind))))

(defun proper-list-p (value)
  (and (listp value) (null (cdr (last value)))))

(defun take-drawings (name kinds)
  "The drawings in a list, the last argument."
  (need-argument)
  (unless (proper-list-p (first *arguments*))
    (argument-error "a list of lists is expected"))
  (let ((drawings (pop *arguments*)))
    (no-more-arguments)
    (loop for drawing in drawings
          for number from 1
          collect (let ((*function-name* (format nil "~A, item ~D"
                                                 *function-name* number)))
                    (unless (proper-list-p drawing)
                      (signal-autolisp-runtime-error
                       :type-error "~A: a list is expected" *function-name*))
                    (let ((*arguments* drawing)
                          (*argument-count* (length drawing)))
                      (prog1 (take-drawing name kinds)
                        (no-more-arguments)))))))

(defun take-picture-box ()
  (take-list-control :picture-box))

(defun visible-p (control)
  "Whether the user can see CONTROL, as far as clautolisp knows."
  (let ((visible (assoc "Visible" (control-properties control)
                        :test #'string-equal)))
    (and (form-shown (control-form control))
         (or (null visible) (cdr visible)))))

(defun draw (control drawings)
  "Have the renderer make DRAWINGS in CONTROL."
  (or (null drawings)
      (with-renderer-errors
        (send-changes)
        (wire-send *channel* (list :draw (form-number (control-form control))
                                   (control-id control) drawings))
        t)))

(loop for (function name . kinds) in *drawings*
      do (let ((name name) (kinds kinds))
           (set-opendcl-function
            (concatenate 'string "PictureBox-" function)
            (lambda ()
              (let ((control (take-picture-box)))
                (when (visible-p control)
                  (true-value (draw control (take-drawings name kinds)))))))))

;; Points also come one by one, or as the numbers of one.
(define-opendcl-function "PictureBox-DrawPoint"
  (let ((control (take-picture-box))
        (kinds '(:integer :integer :colour)))
    (when (visible-p control)
      (need-argument)
      (when (and (consp (first *arguments*))
                 (not (consp (first (first *arguments*)))))
        (setf *arguments* (append (first *arguments*) (rest *arguments*))))
      (true-value
       (draw control
             (if (listp (first *arguments*))
                 (take-drawings :point kinds)
                 (prog1 (list (take-drawing :point kinds))
                   (no-more-arguments))))))))

(defun support-file (name)
  "The path of the file NAME, sought as LOAD does; NIL when there is none."
  (let ((file (and (string/= name "")
                   (resolve-load-pathname (substitute #\/ #\\ name)))))
    (and file (uiop:native-namestring (truename file)))))

(define-opendcl-function "PictureBox-Clear"
  (let ((control (take-picture-box)))
    (no-more-arguments)
    (put-value control "Picture" -1)
    (autolisp-true-symbol)))

(define-opendcl-function "PictureBox-Refresh"
  (let ((control (take-picture-box)))
    (no-more-arguments)
    (true-value (or (not (visible-p control)) (draw control '((:refresh)))))))

(define-opendcl-function "PictureBox-StoreImage"
  (let ((control (take-picture-box)))
    (no-more-arguments)
    (true-value (or (not (visible-p control)) (draw control '((:store)))))))

(define-asking-function :picture-box "GetTextExtent" (list (take-string)))

(define-asking-function :picture-box "LoadPictureFile"
  (let* ((name (take-string))
         (stretch (take-optional-flag nil)))
    (list (or (support-file name) name) stretch)))
