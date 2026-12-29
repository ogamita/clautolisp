;;;; command-visual-style.lisp -- VSCURRENT, SHADEMODE and -SHADEMODE: the visual style of the viewport; DRAGMODE.
;;;; Measured 2026-12-26 in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-hyperlinks-and-shades.lsp. The viewport
;;;; *Active keeps the style (348) and how it is rendered (281).

(in-package #:clautolisp.cador)

(defparameter *visual-style-options*
  '(("2dWireframe" "2" "2dwireframe") ("Wireframe" "w" "wireframe") ("Hidden" "h" "hidden") ("Realistic" "r" "realistic")
    ("Conceptual" "c" "conceptual") ("Shaded" "s" "shaded") ("Shaded with edges" "e" "shaded with edges" "edges")
    ("Shades of Gray" "g" "shades of gray" "gray" "grey") ("Sketchy" "sk" "sketchy") ("X-Ray" "x" "x-ray" "xray"))
  "(STYLE . the words of VSCURRENT).")

(defparameter *shade-options*
  '(("2dWireframe" "2" "2dwireframe" "2d") ("Wireframe" "3" "3dwireframe" "3d") ("Hidden" "h" "hidden") ("Flat" "f" "flat")
    ("Gouraud" "g" "gouraud") ("FlatWithEdges" "l" "flat+edges") ("GouraudWithEdges" "o" "gouraud+edges"))
  "(STYLE . the words of -SHADEMODE).")

(defun %render-mode (type)
  "The group 281 for a visual style whose group 70 is TYPE."
  (case type
    (4 0) (5 1) (6 2) (0 3) ((2 8 27) 4) (1 5)
    (24 (if (%command-bricscad-p) 6 2))
    (t 6)))

(defun %styles-of-view (host) (%dictionary-entries host (%named-object-handle host "ACAD_VISUALSTYLE")))

(defun %inner-style-p (host name)
  "Whether NAME is a style that AutoCAD keeps for itself (291 is 1), such as Flat: it finds none of that name."
  (let* ((entry (assoc name (%styles-of-view host) :test #'string-equal))
         (style (and entry (safe-find-entity (cador-active-drawing host) (cdr entry)))))
    (when (and style (eql 1 (%entity-group-value style 291)))
      (%report-edit-option (format nil "the visual style ~A" name) "no such style" "the view gets it")
      (not (%command-bricscad-p)))))

(defun %mode-of-style (host style)
  "The group 281 for the entity STYLE. One that was saved, of the type 10, is rendered as the style that it is a copy of."
  (flet ((content (entity)
           (let ((data (member 177 (entity-handle-data entity) :key #'car))) (remove 5 data :key #'car))))
    (let ((type (%group (entity-handle-data style) 70 6)))
      (when (eql 10 type)
        (loop with content = (content style)
              for (nil . handle) in (%styles-of-view host)
              for other = (safe-find-entity (cador-active-drawing host) handle)
              when (and other (not (eql 10 (%entity-group-value other 70))) (equalp content (content other)))
                do (setf type (%entity-group-value other 70)) (loop-finish)))
      (%render-mode type))))

(defun %show-in-style (host name)
  "Give the current viewport of the tab Model the visual style NAME. NIL when there is none of that name."
  (let* ((entry (assoc name (%styles-of-view host) :test #'string-equal))
         (style (and entry (safe-find-entity (cador-active-drawing host) (cdr entry))))
         (record (cador-find-table-record host :vport "*Active")))
    (when style
      (cond ((or (null record) (not (eql 1 (%sysvar-value host "TILEMODE" 1))))
             (%command-notice host "visual styles are kept for the viewports of the tab Model only"))
            (t (setf (symbol-table-record-data record)
                     (%put-group (%put-group (symbol-table-record-data record) 281
                                             (%mode-of-style host style))
                                 348 (cdr entry)))))
      t)))

(defun %style-word (token options)
  (car (find-if (lambda (option) (apply #'%command-option-p token (rest option))) options)))

(defun %cmd-vscurrent (host tokens &optional (options *visual-style-options*))
  "VSCURRENT: one of the styles, or Other and its name; ? lists them. RETURN keeps the style."
  (with-answers (tokens)
    (let ((style (answer (lambda (token) (or (%style-word token options)
                                             (and (%command-option-p token "o" "other") :other))))))
      (cond ((null style))
            ((eq :other style)
             ;; RETURN asks again
             (loop
               (let ((shown (answer (lambda (token)
                                      (cond ((equal token "?")
                                             (loop for (name) in (%styles-of-view host) do (%say "~A" name))
                                             nil)
                                            (t (and (%plain-string-token token) (not (%inner-style-p host token))
                                                    (%show-in-style host token))))))))
                 (when (or shown (null tokens) (%note-input-end (first tokens))) (return)))))
            (t (%show-in-style host style)))))
  tokens)

(defun %cmd-shademode (host tokens)
  "SHADEMODE: the words of VSCURRENT, and those of -SHADEMODE that are not among them."
  (%cmd-vscurrent host tokens (append *visual-style-options* *shade-options*)))

(defun %cmd-dash-shademode (host tokens)
  "-SHADEMODE: 2D wireframe, 3D wireframe, Hidden, Flat, Gouraud, fLat+edges or gOuraud+edges."
  (with-answers (tokens)
    (let ((style (answer (lambda (token) (%style-word token *shade-options*)))))
      (when style (%show-in-style host style))))
  tokens)

(defun %cmd-dragmode (host tokens)
  "DRAGMODE: ON, OFF or Auto."
  (with-answers (tokens)
    (let ((mode (answer (lambda (token) (cond ((%command-option-p token "on") 1) ((%command-option-p token "off") 0)
                                              ((%command-option-p token "a" "auto") 2))))))
      (when mode (cador-set-sysvar host "DRAGMODE" mode))))
  tokens)

(define-cador-command "VSCURRENT" '%cmd-vscurrent)
(define-cador-command "SHADEMODE" '%cmd-shademode)
(define-cador-command "-SHADEMODE" '%cmd-dash-shademode)
(define-cador-command "DRAGMODE" '%cmd-dragmode)
