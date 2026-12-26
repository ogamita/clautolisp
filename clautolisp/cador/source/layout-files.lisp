(in-package #:clautolisp.cador)

;;;; layout-files.lisp -- the options Template and SAveas of -LAYOUT: layouts that come from a drawing file and
;;;; go to one.
;;;; Measured on 2026-12-24 in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-layout-template.lsp.

(defun %call-in-drawing (host drawing function)
  "What FUNCTION returns while DRAWING, which is no open document, is the one that HOST works on."
  (let ((current (cador-active-drawing host)) (cell (%cador-extension-dictionary-cell host))
        (names (cador-ename-cache host)) (names-of (cador-ename-cache-drawing host)))
    ;; the entity names given for the current drawing stay the same objects
    (unwind-protect (progn (setf (cador-active-drawing host) drawing
                                 (cador-ename-cache host) (make-hash-table :test #'equal))
                           (funcall function))
      (setf (cador-active-drawing host) current
            (cador-ename-cache host) names
            (cador-ename-cache-drawing host) names-of
            (%cador-extension-dictionary-cell host) cell))))

(defun %copy-block-contents (host name source source-name &key everything)
  "Copy what is in the block SOURCE-NAME of the drawing SOURCE into the block NAME of the current one."
  (clautolisp.drawing:insert-block-contents (cador-active-drawing host) name source source-name
                                            :everything everything)
  (dolist (handle (%block-entity-handles host name))
    (let ((entity (cador-find-entity-by-handle host handle)))
      (setf (entity-handle-data entity) (%without-space-groups (entity-handle-data entity))))))

(defun %layout-body (entity name order)
  "The settings of the LAYOUT object ENTITY for one of another drawing, with NAME and the tab ORDER, without what
leads to an object."
  (let ((settings (member '(100 . "AcDbPlotSettings") (entity-handle-data entity) :test #'equal))
        (own (%layout-groups entity)))
    (flet ((copy (pairs)
             (loop for pair in pairs
                   unless (and (consp pair) (integerp (car pair)) (<= 320 (car pair) 369)) collect (copy-tree pair))))
      (append (copy (ldiff settings own))
              (loop for pair in (copy own)
                    collect (case (car pair) (1 (cons 1 name)) (71 (cons 71 order)) (t pair)))))))

(defun %never-shown (host block-name)
  "Take the numbers from the viewports in the block BLOCK-NAME: its layout was not current yet."
  (dolist (entity (%sheet-viewports host block-name))
    (%entity-set-group entity 68 0)
    (%entity-set-group entity 69 0)))

(defun %imported-layout-name (host name)
  "The name that the layout NAME of a file gets: Layout<n>-NAME when there is one, where n is how many there are
on AutoCAD, and one more on BricsCAD."
  (cond ((%find-layout host name)
         (%report-layout-divergence "COMMAND" "the option Template of -LAYOUT and a name that is taken"
                                    "the new name has the number of layouts" "it has one more")
         (loop for n from (+ (length (%paper-layouts host)) (if (%command-bricscad-p) 1 0))
               for new = (format nil "Layout~D-~A" n name)
               unless (%find-layout host new) return new))
        (t name)))

(defun %import-layout (host source layout)
  "Make a layout as LAYOUT, which is in the drawing SOURCE, with what is in it. Return its name."
  (let* ((name (%imported-layout-name host (layout-name layout)))
         (new (%make-layout host name))
         (entity (layout-entity new)))
    (when (layout-entity layout)
      (let ((data (entity-handle-data entity)))
        (setf (entity-handle-data entity)
              (append (ldiff data (member '(100 . "AcDbPlotSettings") data :test #'equal))
                      (%layout-body (layout-entity layout) name (layout-order new))
                      (list (assoc 330 (rest (%layout-groups entity))))))))
    (%copy-block-contents host (layout-block new) source (layout-block layout))
    ;; BricsCAD leaves them the numbers of the file
    (unless (%command-bricscad-p) (%never-shown host (layout-block new)))
    name))

(defun %drawing-in-file (name)
  "The drawing in the file NAME, a template when it has no extension, or NIL."
  (let* ((name (substitute #\/ #\\ name))
         (path (%find-support-file (if (%drawing-type (%file-base name))
                                       (list name)
                                       (list (concatenate 'string name ".dwt") name)))))
    (and path (ignore-errors (clautolisp.drawing:read-drawing path)))))

(defun %layouts-in-file (host source)
  "The paper layouts of the drawing SOURCE, in the order of their tabs."
  (%call-in-drawing host source (lambda () (%paper-layouts host t))))

(defun %save-layout (host layout path)
  "Write a drawing to PATH that has only LAYOUT, as its *Paper_Space, and what that needs."
  (let ((current (cador-active-drawing host))
        (new (cador-prepare-document-drawing host (make-drawing :name (file-namestring path)))))
    (%call-in-drawing
     host new
     (lambda ()
       ;; the layouts that a new drawing has
       (dolist (other (%layouts host))
         (when (layout-entity other) (%erase-dictionary-object host (entity-handle-id (layout-entity other))))
         (unless (member (layout-block other) '("*Model_Space" "*Paper_Space") :test #'equalp)
           (remhash (layout-block other) (cador-table host :block-record))
           (remhash (layout-block other) (drawing-blocks new))))
       (%add-layout-object host "Model" (%new-layout-body host "Model" 0) "*Model_Space")
       (%add-layout-object host (layout-name layout)
                           (if (layout-entity layout)
                               (%layout-body (layout-entity layout) (layout-name layout) 1)
                               (%new-layout-body host (layout-name layout) 1))
                           "*Paper_Space")
       (%copy-block-contents host "*Paper_Space" current (layout-block layout))))
    (cador-save-drawing host new path)))

(defun %every-layout-p (name)
  "Whether NAME stands for all the layouts of a file: * does, on AutoCAD."
  (when (equal name "*")
    (%report-layout-divergence "COMMAND" "the option Template of -LAYOUT and *" "every layout of the file" "refused")
    (not (%command-bricscad-p))))

(defun %layout-template (host tokens)
  "The option Template of -LAYOUT: a file, then the names of its layouts, with commas, or * for all of them."
  (let* ((file (and (%text-token (first tokens)) (%answer-text (pop tokens))))
         (source (and file (%drawing-in-file file))))
    (cond ((null file) nil)
          ((null source) (%note-refused-input "~A, for the file of a layout" file))
          (t
           (let ((there (%layouts-in-file host source)))
             (flet ((wanted (answer)
                      (loop for name in (uiop:split-string answer :separator ",")
                            for part = (string-trim " " name)
                            append (if (%every-layout-p part)
                                       there
                                       (let ((layout (find part there :key #'layout-name :test #'string-equal)))
                                         (and layout (list layout)))))))
               ;; AutoCAD asks again for a name that is not there
               (loop
                 (let* ((answer (and (%text-token (first tokens)) (%answer-text (pop tokens))))
                        (layouts (and answer (wanted answer))))
                   (dolist (layout layouts) (%import-layout host source layout))
                   (when (or layouts (null answer)) (return))
                   (%note-refused-input "~A, no layout of the file" answer)
                   (when (%command-bricscad-p) (return))))))))
    tokens))

(defun %layout-saveas (host layout tokens)
  "The option SAveas of -LAYOUT, once LAYOUT is known: the file, a template when it does not say."
  (let ((file (and (%text-token (first tokens)) (%answer-text (pop tokens)))))
    (when (and file (plusp (length file)))
      (%save-layout host layout (if (%drawing-type (%file-base (substitute #\/ #\\ file)))
                                    file
                                    (concatenate 'string file ".dwt"))))
    tokens))
