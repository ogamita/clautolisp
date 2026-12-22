;;;; insertions-tests.lisp -- dcl-InsertBlock and dcl-AttachXref.

(in-package #:clautolisp.autolisp-opendcl.tests)

(in-suite autolisp-opendcl-suite)

(defun with-part (program &rest more)
  "The value of PROGRAM, as a string, with the variable f the path of the drawing
part.v1.dxf, which has a line and two attribute definitions, the second one constant."
  (let ((directory (uiop:ensure-directory-pathname
                    (merge-pathnames (format nil "opendcl-insert-~36R/"
                                             (random (expt 36 8) (make-random-state t)))
                                     (uiop:temporary-directory))))
        (drawing (clautolisp.drawing:make-drawing))
        (*drawing-p* t))
    (dolist (entity '(((0 . "LINE") (8 . "0") (10 0d0 0d0 0d0) (11 4d0 1d0 0d0))
                      ((0 . "ATTDEF") (8 . "0") (10 2d0 3d0 0d0) (40 . 1d0)
                       (1 . "first") (2 . "TAG") (70 . 0))
                      ((0 . "ATTDEF") (8 . "0") (10 2d0 4d0 0d0) (40 . 1d0)
                       (1 . "always") (2 . "CONST") (70 . 2))))
      (clautolisp.drawing:add-entity drawing (copy-tree entity)))
    (unwind-protect
         (let ((file (merge-pathnames "part.v1.dxf" directory)))
           (ensure-directories-exist file)
           (clautolisp.drawing:write-drawing drawing file :format :dxf-ascii)
           (apply #'asked
                  (format nil "(progn (setq f ~S)
                                 (defun g (c / e) (setq e (entget (entlast)))
                                                  (cdr (assoc c e)))
                                 (defun kinds (/ e r)
                                   (while (setq e (if e (entnext e) (entnext)))
                                     (setq r (cons (cdr (assoc 0 (entget e))) r)))
                                   (reverse r))
                                 (vl-prin1-to-string (progn ~A)))"
                          (uiop:native-namestring file) program)
                  more))
      (uiop:delete-directory-tree directory :validate t :if-does-not-exist :ignore))))

(defun part-is (expected program)
  (let ((value (with-part program)))
    (is (equal expected (if (stringp value) value (clautolisp.autolisp-runtime:autolisp-string-value value)))
        "~A: ~S" program value)))

(test a-drawing-is-inserted
  ;; its name is that of the file up to the first point
  (part-is "(T (\"INSERT\" \"ATTRIB\" \"SEQEND\") \"part\" (0.0 0.0 0.0) 0.0)"
           "(list (dcl-InsertBlock f) (kinds)
                  (cdr (assoc 2 (entget (entnext))))
                  (cdr (assoc 10 (entget (entnext))))
                  (cdr (assoc 50 (entget (entnext)))))")
  (part-is "(T \"Mine\" (1.0 2.0 0.0) 0.5 1.0 \"\" (3.0 5.0 0.0) T nil)"
           "(progn (setq r (dcl-InsertBlock f '(1 2) 0.0 \"Mine\"))
                   (setq a (entget (entnext (entnext))))
                   (entmod (subst '(50 . 0.5) (assoc 50 (entget (entnext)))
                                  (entget (entnext))))
                   (setq e (entget (entnext)))
                   (list r (cdr (assoc 2 e)) (cdr (assoc 10 e)) (cdr (assoc 50 e))
                         (cdr (assoc 41 e)) (cdr (assoc 1 a)) (cdr (assoc 10 a))
                         (and (tblsearch \"BLOCK\" \"Mine\") t)
                         (tblsearch \"BLOCK\" \"part\")))")
  (part-is "(T 1.5 \"part\")"
           "(progn (setq r (dcl-Insert f '(1.0 2.0 3.0) 1.5 nil))
                   (list r (cdr (assoc 50 (entget (entnext))))
                           (cdr (assoc 2 (entget (entnext))))))"))

(test a-drawing-that-cannot-be-inserted
  (part-is "(nil nil)" "(list (dcl-InsertBlock \"/no/such.dwg\") (kinds))")
  (dolist (arguments '("" "\"\"" "f 1.0" "f '(1 2) \"A\"" "f '(1 2 3) 1.0 \"A\" 2" "12"))
    (fiveam:signals clautolisp.autolisp-runtime:autolisp-runtime-error
      (with-part (format nil "(dcl-InsertBlock ~A)" arguments)))))

(test a-drawing-is-attached
  (part-is "(T \"INSERT\" \"part\" (0.0 0.0 0.0) 0.0 T T)"
           "(progn (setq r (dcl-AttachXref f) b (tblsearch \"BLOCK\" \"part\"))
                   (list r (g 0) (g 2) (g 10) (g 50) (= 4 (logand 4 (cdr (assoc 70 b))))
                         (= f (cdr (assoc 1 b)))))")
  (part-is "(T \"X\" (1.0 2.0 0.0) 0.5)"
           "(list (dcl-LoadXref f \"X\" '(1 2 0) 0.5) (g 2) (g 10) (g 50))")
  (part-is "(nil nil)" "(list (dcl-AttachXref \"/no/such.dwg\") (kinds))"))
