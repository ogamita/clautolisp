(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

;;;; What a DXF header has no place for: deferred-dxf-variable-dictionary-sysvars.

(test the-text-of-a-dictionary-variable
  (loop for (name value text)
          in '(("LAYEREVAL" 1 "1") ("ANNOMONITOR" -1 "-1") ("CENTEREXE" 3.75d0 "3.750000")
               ("VSACURVATURELOW" -0.75d0 "-0.750000") ("HPORIGIN" (1d0 2d0) "1.000000;2.000000")
               ("HPLAYER" "Walls" "Walls")
               ("CETRANSPARENCY" -1 "0") ("CETRANSPARENCY" -2 "16777216")
               ("CETRANSPARENCY" 0 "33554687") ("CETRANSPARENCY" 20 "33554636")
               ("CETRANSPARENCY" 45 "33554572") ("CETRANSPARENCY" 90 "33554457"))
        do (is (equal text (clautolisp.cador::%dictionary-variable-text name value)))
           (is (equalp value (clautolisp.cador::%dictionary-variable-value name text value))))
  ;; not of its type
  (is (null (clautolisp.cador::%dictionary-variable-value "CENTEREXE" "#.(quit)" 1d0)))
  (is (null (clautolisp.cador::%dictionary-variable-value "LAYEREVAL" "x" 1)))
  (is (null (clautolisp.cador::%dictionary-variable-value "HPORIGIN" "1.0;" '(1d0 2d0)))))

(test variables-of-the-dictionary-survive-a-file
  (let* ((mock (make-cador)) (drawing (cador-active-drawing mock))
         (values '(("MSLTSCALE" . 0) ("LAYEREVAL" . 2) ("CENTEREXE" . 7.25d0)
                   ;; and those of the VPORT record
                   ("SNAPANG" . 0.25d0) ("SNAPMODE" . 1) ("GRIDUNIT" . (5d0 7d0))
                   ("VIEWSIZE" . 40d0)
                   ("HPLAYER" . "0") ("HPORIGIN" . (1d0 2d0)) ("CETRANSPARENCY" . 45) ("TEXTJUSTIFY" . "Center"))))
    (flet ((value (name) (sysvar-cell-value (cador-sysvar mock name)))
           (dictionary-text (drawing name)
             (let ((entity (clautolisp.cador::%dictionary-variable-entity drawing name)))
               (and entity (cdr (assoc 1 (clautolisp.drawing:entity-handle-data entity)))))))
      (loop for (name . value) in values
            do (setf (sysvar-cell-value (cador-sysvar mock name)) value))
      (uiop:with-temporary-file (:pathname path :type "dxf")
        (clautolisp.cador::cador-save-drawing mock drawing (namestring path))
        (is (equal "0" (dictionary-text drawing "MSLTSCALE")))
        (is (equal "7.250000" (dictionary-text drawing "CENTEREXE")))
        ;; one that has the value of a new drawing is not added
        (is (null (dictionary-text drawing "RENDERLEVEL")))
        (let ((other (clautolisp.cador::cador-prepare-document-drawing
                      mock (clautolisp.drawing:read-drawing path))))
          (setf (cador-active-drawing mock) other)
          (loop for (name . expected) in values
                do (is (if (floatp expected)
                           (< (abs (- expected (value name))) 1d-9)
                           (equalp expected (value name)))
                       "~A ~S" name (value name)))
          (is (equal "Standard" (value "CTABLESTYLE")))
          ;; set back to what a new drawing has, it is not left as it was
          (setf (sysvar-cell-value (cador-sysvar mock "MSLTSCALE")) 1)
          (clautolisp.cador::cador-save-drawing mock other (namestring path))
          (is (equal "1" (dictionary-text (clautolisp.drawing:read-drawing path)
                                          "MSLTSCALE"))))))))
