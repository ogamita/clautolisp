;;;; view-variables.lisp -- the variables of the view as a program gets them, from GETVAR and from Document.GetVariable.

(in-package #:clautolisp.autolisp-host)

(defun view-variable-in-ucs (host name value)
  "VALUE of the system variable NAME of HOST as the products give it: VIEWDIR, TARGET and VIEWCTR are in the current UCS, and
VIEWCTR is on AutoCAD the point of its XY plane that is seen in the middle of the screen (AutoCAD 2022, BricsCAD V25 and V27:
probes/sunset/probe-ucs-command.lsp, probe-trans-and-views.lsp and -2.lsp)."
  (if (and (consp value)
           (member name '("VIEWDIR" "TARGET" "VIEWCTR") :test #'string-equal)
           (eql 0 (host-getvar host "WORLDUCS")))
      (let* ((x (%cg-v (host-getvar host "UCSXDIR"))) (y (%cg-v (host-getvar host "UCSYDIR")))
             (z (list (- (* (second x) (third y)) (* (third x) (second y)))
                      (- (* (third x) (first y)) (* (first x) (third y)))
                      (- (* (first x) (second y)) (* (second x) (first y))))))
        (flet ((turned (vector) (list (%cg-dot vector x) (%cg-dot vector y) (%cg-dot vector z))))
          (if (string-equal name "VIEWDIR")
              (turned (%cg-v value))
              (let ((point (turned (%cg- (%cg-v value) (%cg-v (host-getvar host "UCSORG"))))))
                (if (and (string-equal name "VIEWCTR") (eq :autocad (current-curve-product)))
                    (let ((direction (turned (%cg-v (host-getvar host "VIEWDIR")))))
                      (if (< (abs (third direction)) 1d-9)
                          point
                          (%cg- point (%cg* direction (/ (third point) (third direction))))))
                    point)))))
      value))
