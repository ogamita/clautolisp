(in-package #:clautolisp.cador.tests)

(in-suite cador-suite)

;;; --- Layer records: default groups, ENTMOD, -LAYER states ------------
;;;
;;; layer-zero-record-missing-groups and layer-record-entmod-and-layer-lock
;;; (measured 2026-12-09 on AutoCAD 2022, BricsCAD V25 and V26): (tblsearch
;;; "LAYER" "0") carries 70 / 62 / 6; ENTMOD of a LAYER record changes it;
;;; -LAYER _LOck sets bit 4 of group 70.

(defun %lr-group (mock name code)
  (let ((value (cdr (assoc code (host-tblsearch mock "LAYER" name)))))
    (if (typep value 'clautolisp.autolisp-runtime:autolisp-string)
        (autolisp-string-value value)
        value)))

(defun %lr-command (mock &rest tokens)
  (clautolisp.autolisp-host:host-command mock tokens))

(test layer-zero-record-has-the-vendor-groups
  (let ((mock (make-cador)))
    (is (eql 0 (%lr-group mock "0" 70)))
    (is (eql 7 (%lr-group mock "0" 62)))
    (is (equal "Continuous" (%lr-group mock "0" 6)))
    ;; ai_utils' ai_entity_locked: (logand 4 (cdr (assoc 70 (tblsearch ...)))).
    (is (zerop (logand 4 (%lr-group mock "0" 70))))))

(test default-records-carry-their-flags
  (let ((mock (make-cador)))
    (dolist (entry '(("LTYPE" "Continuous") ("STYLE" "Standard") ("APPID" "ACAD")
                     ("DIMSTYLE" "Standard") ("VPORT" "*Active")))
      (is (eql 0 (cdr (assoc 70 (host-tblsearch mock (first entry) (second entry)))))
          "~A ~A" (first entry) (second entry)))
    (is (equal "Solid line"
               (autolisp-string-value
                (cdr (assoc 3 (host-tblsearch mock "LTYPE" "Continuous"))))))))

(test entmod-of-a-layer-record-changes-the-table
  (let ((mock (make-cador)))
    (%lr-command mock "_.-LAYER" "_New" "L" "")
    (let* ((ename (host-tblobjname mock "LAYER" "L"))
           (data (host-entget mock ename))
           (data (substitute (cons 70 4) (assoc 70 data) data))
           (data (substitute (cons 62 3) (assoc 62 data) data))
           (result (host-entmod mock data)))
      (is (consp result))
      (is (eql 4 (%lr-group mock "L" 70)))
      (is (eql 3 (%lr-group mock "L" 62)))
      (is (equal "L" (%lr-group mock "L" 2))))))

(test layer-command-state-options-set-the-flags
  (let ((mock (make-cador)))
    (%lr-command mock "_.-LAYER" "_New" "L,M" "")
    (%lr-command mock "_.-LAYER" "_LOck" "L" "")
    (is (eql 4 (%lr-group mock "L" 70)))
    (is (eql 0 (%lr-group mock "M" 70)))
    (%lr-command mock "_.-LAYER" "_Freeze" "L" "")
    (is (eql 5 (%lr-group mock "L" 70)))
    (%lr-command mock "_.-LAYER" "_Unlock" "L" "_Thaw" "L" "")
    (is (eql 0 (%lr-group mock "L" 70)))
    (%lr-command mock "_.-LAYER" "_Color" "1" "M" "")
    (is (eql 1 (%lr-group mock "M" 62)))
    (%lr-command mock "_.-LAYER" "_OFF" "M" "")
    (is (eql -1 (%lr-group mock "M" 62)))
    (%lr-command mock "_.-LAYER" "_ON" "M" "")
    (is (eql 1 (%lr-group mock "M" 62)))))
