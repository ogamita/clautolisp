;;;; command-export.lisp -- -EXPORT: the model or the layouts of the drawing as a PDF file.
;;;;
;;;; Only AutoCAD has it. Measured in the core console of AutoCAD 2022: probes/sunset/export-*.scr.

(in-package #:clautolisp.cador)

(defparameter *export-formats* '((:pdf "pdf") (:dwf "dwf") (:dwfx "dwfx")) "In the order of EXPORTEPLOTFORMAT, with the ends of the files.")

(defparameter *export-areas* '(:display :extents :window) "In the order of EXPORTMODELSPACE.")

(defun %exported-paper (kind)
  (%paper-named (format nil "ANSI ~AA (8.50 x 11.00 Inches)" kind)))

(defun %plot-for-export (host layout)
  "How -EXPORT plots LAYOUT without questions: as the layout says; one that has no plotter of PDF files gets that of the
command, with its first paper."
  (let ((plot (%plot-of-layout host layout)))
    (when (string= "" (plot-device plot))
      (let ((turned (%turned-p (plot-paper plot) (plot-landscape plot))))
        (setf (plot-device plot) (first (%pdf-plotters))
              (plot-paper plot) (%exported-paper (if (string-equal "Model" (layout-name layout)) "" "full bleed "))
              (plot-landscape plot) (%landscape-p (plot-paper plot) turned))))
    plot))

(defun %exported-layouts (host)
  "The layouts of paper that were shown already, in the order of their tabs."
  (remove-if (lambda (layout) (or (string-equal "Model" (layout-name layout)) (null (%sheet-viewports host (layout-block layout)))))
             (%layouts host)))

(defun %ask-export-details (host plot ask)
  "The questions about the page. The paper that is proposed is not that of the layout."
  (flet ((ask (default reader) (funcall ask default reader))
         (yes-or-no (token) (cond ((%command-option-p token "y" "yes") :yes) ((%command-option-p token "n" "no") :no))))
    (let ((turned (%turned-p (plot-paper plot) (plot-landscape plot)))
          (length (if (plot-inches plot) 25.4d0 1.0d0)))
      (setf (plot-paper plot) (ask (%exported-paper "")
                                   (lambda (token)
                                     (cond ((equal "?" token)
                                            (%say "Available media sizes:")
                                            (dolist (paper (%all-papers) :again) (%say "  ~S" (paper-name paper))))
                                           (t (and (stringp token) (%paper-named token :asked t))))))
            (plot-landscape plot) (%landscape-p (plot-paper plot) turned)
            (plot-inches plot) (eq :inches (ask (if (%metric-drawing-p host) :mm :inches)
                                                (lambda (token) (cond ((%command-option-p token "i" "inches") :inches)
                                                                      ((%command-option-p token "m" "millimeters") :mm))))))
      ;; the place on the paper stays
      (when (consp (plot-offset plot))
        (setf (plot-offset plot) (mapcar (lambda (number) (/ (* length number) (if (plot-inches plot) 25.4d0 1.0d0))) (plot-offset plot)))))
    (setf (plot-landscape plot) (eq :landscape (ask (if (plot-landscape plot) :landscape :portrait)
                                                    (lambda (token) (cond ((%command-option-p token "p" "portrait") :portrait)
                                                                          ((%command-option-p token "l" "landscape") :landscape))))))
    (let ((ratio (ask (plot-ratio plot)
                      (lambda (token)
                        (let ((pair (%number-pair token "=:")) (number (%command-token-number token)))
                          (cond ((%command-option-p token "f" "fit") :fit)
                                ((and pair (plusp (first pair)) (plusp (second pair))) (/ (first pair) (second pair)))
                                ((and number (plusp number)) (%num number))))))))
      (setf (plot-ratio plot) ratio))
    (setf (plot-styles plot) (eq :yes (ask (if (plot-styles plot) :yes :no) #'yes-or-no))
          (plot-table plot) (ask (plot-table plot)
                                 (lambda (token)
                                   (cond ((equal "." token) "")
                                         ((and (stringp token) (member (pathname-type (pathname token)) '("ctb" "stb") :test #'equalp))
                                          token))))
          (plot-weights plot) (eq :yes (ask (if (plot-weights plot) :yes :no) #'yes-or-no)))))

(defun %cmd-export (host tokens)
  "-EXPORT. An answer that a question does not take ends the command."
  (let* ((model (string-equal "Model" (%current-layout-name host))) (layout (%find-layout host (%current-layout-name host)))
         (format nil) (area nil) (detailed nil) (plot nil))
    (labels ((ask (default reader)
               "The next answer as READER gives it; DEFAULT for RETURN. A READER that gives :AGAIN asks again, one that gives NIL refuses."
               (loop
                 (when (or (null tokens) (%note-input-end (first tokens))) (return-from %cmd-export tokens))
                 (let* ((token (pop tokens)) (value (if (equal "" token) default (funcall reader token))))
                   (cond ((null value) (%note-refused-input "the answer ~S, for -EXPORT" token) (return-from %cmd-export tokens))
                         ((not (eq :again value)) (return value))))))
             (listed (variable values)
               (or (nth (%sysvar-value host variable 0) values) (first values)))
             (corner () (ask nil (lambda (token) (let ((point (%command-token-point token))) (and point (%xy point))))))
             (file-named (token)
               (let ((end (second (assoc format *export-formats*))))
                 (if (equalp end (pathname-type (pathname token))) token (concatenate 'string token "." end)))))
      (setf format (ask (listed "EXPORTEPLOTFORMAT" (mapcar #'first *export-formats*))
                        (lambda (token) (cond ((%command-option-p token "p" "pdf") :pdf) ((%command-option-p token "d" "dwf") :dwf)
                                              ((%command-option-p token "x" "dwfx") :dwfx))))
            area (if model
                     (ask (listed "EXPORTMODELSPACE" *export-areas*)
                          (lambda (token) (cond ((%command-option-p token "d" "display") :display) ((%command-option-p token "e" "extents") :extents)
                                                ((%command-option-p token "w" "window") :window))))
                     ;; RETURN is the current one, even when all of them are proposed
                     (ask :current
                          (lambda (token) (cond ((%command-option-p token "c" "current" "current layout") :current)
                                                ((%command-option-p token "a" "all" "all layouts") :all)))))
            plot (%plot-for-export host layout))
      (when model
        (setf (plot-area plot) area)
        (when (eq :window area) (setf (plot-box plot) (list (corner) (corner)))))
      (unless (eq :all area)
        ;; whatever is not Yes is No
        (setf detailed (eq :yes (ask :no (lambda (token) (if (%command-option-p token "y" "yes") :yes :no)))))
        (when detailed (%ask-export-details host plot #'ask)))
      (let* ((own (make-pathname :type (second (assoc format *export-formats*)) :defaults (%plot-file-name host plot)))
             (file (file-named (ask (namestring own)
                                    (lambda (token)
                                      (cond ((not (%file-answer-p token)) nil)
                                            ((probe-file (uiop:pathname-directory-pathname (merge-pathnames token (uiop:getcwd)))) token)
                                            (t :again))))))
             (go (or (not (probe-file file))
                     (eq :yes (ask :no (lambda (token) (if (%command-option-p token "y" "yes") :yes :no)))))))
        (when (%input-ended-early-p) (return-from %cmd-export tokens))
        (cador-set-sysvar host "EXPORTEPLOTFORMAT" (position format *export-formats* :key #'first))
        (if model
            (cador-set-sysvar host "EXPORTMODELSPACE" (position area *export-areas*))
            (cador-set-sysvar host "EXPORTPAPERSPACE" (if (eq :all area) 1 0)))
        (cador-set-sysvar host "EXPORTPAGESETUP" (if detailed 1 0))
        (cond ((not go))
              ((not (eq :pdf format)) (%say "Files of the format ~A are not written here: ~A." (string-upcase (second (assoc format *export-formats*))) file))
              (t (setf (plot-file plot) file)
                 (%write-export host plot (and (eq :all area) (%exported-layouts host)))))))
    tokens))

(defun %write-export (host plot layouts)
  "Write the file of PLOT; with LAYOUTS a page for each of them, the last of which stays the current one."
  (let ((pages '()) (cmdecho (%cador-cmdecho-on-p host)))
    (flet ((add (plot)
             (multiple-value-bind (page width height) (%plotted-page host plot)
               (push page pages)
               (when cmdecho (%say "Effective plotting area:  ~A wide by ~A high" (%fixed-text width 2) (%fixed-text height 2))))))
      (if layouts
          (dolist (layout layouts) (add (%plot-for-export host (%make-layout-current host (layout-name layout)))))
          (add plot)))
    (handler-case (%write-pdf (plot-file plot) (layout-name (plot-layout plot)) (nreverse pages))
      (file-error () (%say "The file ~A can't be written." (plot-file plot))))))

(define-cador-command "-EXPORT" '%cmd-export)
