;;;; command-viewport-size.lisp -- VPMAX and VPMIN.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-sheet-commands.lsp (2026-12-27).
;;;;
;;;; A viewport that is maximized fills the window: its groups 10, 40 and 41 are the place of the window on the sheet, 12 and 45
;;;; change so that everything stays where it was, at the same scale. VPMIN brings the old groups back.

(in-package #:clautolisp.cador)

(defun %window-on-sheet (host)
  "The centre, the width and the height of the window on the sheet that is seen: AutoCAD sees its height in it, BricsCAD its width."
  (let ((sheet (find-if #'%sheet-p (%sheet-viewports host))))
    (when sheet
      (let ((height (%num (%entity-group-value sheet 45))) (width (%num (%entity-group-value sheet 40))))
        (if (%bricscad-p)
            (values (%3d (%entity-group-value sheet 10)) width (/ width *zoom-aspect*))
            (values (%3d (%entity-group-value sheet 12)) (* height *zoom-aspect*) height))))))

(defun %restore-maximized-viewport (host)
  "Give the viewport that VPMAX made larger its old size. (values DONE FROM-SHEET)."
  (destructuring-bind (&optional viewport groups from-sheet)
      (shiftf (doc-session-maximized-viewport (cador-document-session host)) nil)
    (when viewport
      (loop for (code . value) in groups do (%entity-set-group viewport code value))
      (%note-entity-modified viewport)
      (values t from-sheet))))

(defun %cmd-vpmax (host tokens)
  "VPMAX: the viewport that is current; on the sheet the only one, or the one that is picked."
  (cond ((eql 1 (cador-tilemode host))
         (%note-refused-input "VPMAX in the model")
         tokens)
        ((doc-session-maximized-viewport (cador-document-session host)) tokens)
        (t
         (let* ((from-sheet (not (%in-model-space-p host)))
                (shown (remove-if #'%sheet-p (%shown-viewports host)))
                (viewport (if from-sheet
                              (multiple-value-bind (picked point rest) (%take-pick host tokens)
                                (declare (ignore point))
                                (cond (picked (setf tokens rest) (find picked shown))
                                      ((null (rest shown)) (first shown))))
                              (first shown))))
           (if (null viewport)
               (%note-refused-input "VPMAX without a viewport that is on")
               (multiple-value-bind (centre width height) (%window-on-sheet host)
                 (when centre
                   (let* ((codes '(10 40 41 12 45)) (old (loop for code in codes collect (cons code (%entity-group-value viewport code))))
                          (scale (/ (%num (%group old 41)) (%num (%group old 45)))))
                     (setf (doc-session-maximized-viewport (cador-document-session host)) (list viewport old from-sheet))
                     (loop for code in codes
                           for value in (list centre width height
                                              (%v+ (%3d (%group old 12)) (%v* (/ scale) (%v- centre (%3d (%group old 10)))))
                                              (/ height scale))
                           do (%entity-set-group viewport code value))
                     (%make-viewport-current host viewport)
                     (%note-entity-modified viewport)))))
           tokens))))

(defun %cmd-vpmin (host tokens)
  "VPMIN: back to the old size, and to the sheet: on BricsCAD only if VPMAX came from there."
  (multiple-value-bind (done from-sheet) (%restore-maximized-viewport host)
    (cond ((not done) (%note-refused-input "VPMIN without a viewport that is maximized"))
          ((or from-sheet (not (%command-bricscad-p))) (%go-to-sheet host))))
  tokens)

(define-cador-command "VPMAX" '%cmd-vpmax)
(define-cador-command "VPMIN" '%cmd-vpmin)
