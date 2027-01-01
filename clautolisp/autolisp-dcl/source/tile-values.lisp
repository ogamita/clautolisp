(in-package #:clautolisp.autolisp-dcl)

;;;; What each kind of tile takes as its value, and gives back.
;;;;
;;;; Measured in an open dialog on AutoCAD 2022 and BricsCAD V25, 2027-01-01 and -02:
;;;; probes/sunset/probe-dialogs.lsp and probe-dialog-events.lsp.

(defvar *dcl-bricscad-p* (constantly nil)
  "A function: whether the dialect is one of BricsCAD. The functions of AutoLISP set it.")

(defun %dcl-bricscad-p () (and (funcall *dcl-bricscad-p*) t))

(defun %tile-key (tile) (or (dcl-tile-key tile) (tile-attribute tile "key")))

(defun %radio-cluster-p (tile)
  (and (member (dcl-tile-type tile) '(:radio-row :radio-column :boxed-radio-row :boxed-radio-column)) t))

(defun %radio-buttons (cluster)
  "The radio buttons in CLUSTER."
  (labels ((walk (tile)
             (if (eq :radio-button (dcl-tile-type tile)) (list tile) (mapcan #'walk (dcl-tile-children tile)))))
    (mapcan #'walk (dcl-tile-children cluster))))

(defun %cluster-of (dialog tile)
  "The radio cluster that holds the radio button TILE, or NIL."
  (labels ((walk (place)
             (or (some #'walk (dcl-tile-children place))
                 (and (%radio-cluster-p place) (member tile (%radio-buttons place)) place))))
    (walk (dcl-dialog-tile dialog))))

(defun %tile-items (dialog tile)
  "The items of a list: those of START_LIST, else those of its attribute."
  (multiple-value-bind (items found)
      (gethash (concatenate 'string (or (%tile-key tile) "") ":items") (dcl-dialog-state dialog))
    (if found
        items
        (let ((text (tile-attribute tile "list")))
          (and (stringp text) (string/= text "")
               (loop with start = 0
                     for end = (position #\Newline text :start start)
                     collect (subseq text start end)
                     while end do (setf start (1+ end))))))))

(defun %leading-integer (text) (values (parse-integer text :junk-allowed t)))

(defun %words (text)
  (loop with start = 0
        for from = (position #\Space text :start start :test-not #'char=)
        while from
        collect (let ((to (or (position #\Space text :start from) (length text)))) (setf start to) (subseq text from to))))

(defun dcl-accepted-value (dialog tile value)
  "The value that TILE has when the text VALUE is put in it, or NIL when it keeps its own."
  (case (dcl-tile-type tile)
    (:toggle
     (let ((number (or (%leading-integer value) 0)))
       (cond ((zerop number) "0") ((%dcl-bricscad-p) "1") (t (princ-to-string number)))))
    (:popup-list
     (let ((number (or (%leading-integer value)
                       ;; what is no number is the first item on AutoCAD
                       (and (string/= value "") (not (%dcl-bricscad-p)) 0))))
       (and number (< -1 number (length (%tile-items dialog tile))) (princ-to-string number))))
    (:list-box
     (if (string= value "")
         ""
         (let ((numbers (remove-if-not (lambda (number) (and number (< -1 number (length (%tile-items dialog tile)))))
                                       (mapcar #'%leading-integer (%words value)))))
           (and numbers (format nil "~{~D~^ ~}" numbers)))))
    ((:radio-row :radio-column :boxed-radio-row :boxed-radio-column)
     (and (find value (%radio-buttons tile) :key #'%tile-key :test #'equal) value))
    (:radio-button (if (eql 0 (or (%leading-integer value) 0)) "0" "1"))
    (:slider
     (flet ((limit (name default)
              (let ((limit (tile-attribute tile name))) (if (realp limit) (truncate limit) default))))
       (princ-to-string (max (limit "min_value" 0) (min (limit "max_value" 10000) (or (%leading-integer value) 0))))))
    ;; what is pressed has no value of its own
    ((:button :image-button) nil)
    (t value)))

(defun %put-tile-value (dialog tile value)
  "Put the accepted VALUE in TILE; the buttons of a radio cluster follow each other."
  (let ((state (dcl-dialog-state dialog)))
    (flet ((choose (cluster button)
             (dolist (other (%radio-buttons cluster))
               (when (%tile-key other) (setf (gethash (%tile-key other) state) (if (eq other button) "1" "0"))))
             (when (%tile-key cluster) (setf (gethash (%tile-key cluster) state) (%tile-key button)))))
      (cond ((%radio-cluster-p tile) (choose tile (find value (%radio-buttons tile) :key #'%tile-key :test #'equal)))
            ((and (eq :radio-button (dcl-tile-type tile)) (string= value "1") (%cluster-of dialog tile))
             (choose (%cluster-of dialog tile) tile))
            (t (setf (gethash (%tile-key tile) state) value))))))

(defun %first-values (dialog)
  "The values of the tiles that no attribute gives: the button that is chosen in a radio cluster, 0 for the others and
for a toggle."
  (let ((state (dcl-dialog-state dialog)))
    (labels ((walk (tile)
               (let ((key (%tile-key tile)))
                 (when (and key (member (dcl-tile-type tile) '(:toggle :radio-button)) (equal "" (gethash key state)))
                   (setf (gethash key state) "0"))
                 (mapc #'walk (dcl-tile-children tile))
                 (when (%radio-cluster-p tile)
                   (let ((chosen (or (and key (find (gethash key state) (%radio-buttons tile) :key #'%tile-key :test #'equal))
                                     (find "1" (%radio-buttons tile) :key (lambda (button) (gethash (%tile-key button) state)) :test #'equal))))
                     (when (and chosen (%tile-key chosen)) (%put-tile-value dialog chosen "1")))))))
      (walk (dcl-dialog-tile dialog)))))

(defun dcl-tile-answer (dialog tile)
  "What GET_TILE gives for TILE: NIL on AutoCAD for an image and what is pressed, 1 on BricsCAD."
  (if (member (dcl-tile-type tile) '(:button :image :image-button))
      (if (%dcl-bricscad-p) "1" nil)
      (gethash (%tile-key tile) (dcl-dialog-state dialog) "")))

(defun %merged-items (items operation index new)
  "The items of a list after START_LIST with OPERATION and INDEX, and NEW from ADD_LIST."
  (case operation
    (1 (loop with items = (copy-list items)
             for item in new for place from index
             when (< -1 place (length items)) do (setf (nth place items) item)
             finally (return items)))
    (2 (append items new))
    (t new)))
