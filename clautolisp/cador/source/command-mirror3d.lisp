;;;; command-mirror3d.lisp -- MIRROR3D: the other side of a plane.
;;;; Measured 2026-12-26 in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-mirror3d.lsp. The plane of an Object is
;;;; that of UCS Object (not measured).

(in-package #:clautolisp.cador)

(defun %mirror-plane-option (token)
  (loop for (option . words) in '((:object "o" "object") (:last "l" "last") (:zaxis "z" "zaxis") (:view "v" "view")
                                  (:xy "xy") (:yz "yz") (:zx "zx") (:three "3" "3points"))
        when (apply #'%command-option-p token words) return option))

(defun %asked-mirror-plane (host tokens)
  "(values PLANE TOKENS): the plane that TOKENS tell, a point and the normal, or NIL."
  (with-answers (tokens)
    (let* ((session (cador-document-session host)) (origin (first (%ucs-frame host)))
           (first (answer (lambda (token) (or (%command-token-point token) (%mirror-plane-option token) (and (equal token "") :three)))))
           (plane
             (flet ((point () (let ((point (answer #'%command-token-point))) (and point (%3d point)))))
               (flet ((through (normal)
                        ;; RETURN: the origin
                        (let ((point (point))) (unless (%input-ended-early-p) (list (or point origin) normal))))
                      (three (a)
                        (let* ((b (and a (point))) (c (and b (point)))) (and c (list a (%cross-product (%v- b a) (%v- c a)))))))
                 (case first
                   ((nil) nil)
                   (:xy (through (%command-direction '(0.0d0 0.0d0 1.0d0))))
                   (:yz (through (%command-direction '(1.0d0 0.0d0 0.0d0))))
                   (:zx (through (%command-direction '(0.0d0 1.0d0 0.0d0))))
                   (:view (through (%command-direction (%3d (%sysvar-value host "VIEWDIR" '(0 0 1))))))
                   (:zaxis (let* ((at (point)) (toward (and at (point)))) (and toward (list at (%v- toward at)))))
                   (:last (or (doc-session-mirror-plane session)
                              (progn (%command-notice host "MIRROR3D: there is no last plane yet") nil)))
                   (:object
                    (multiple-value-bind (entity pick rest) (%take-pick host tokens)
                      (setf tokens rest)
                      (when entity
                        (multiple-value-bind (origin x y) (%ucs-of-entity host entity pick)
                          (and origin (list (%3d origin) (%cross-product (%3d x) (%3d y))))))))
                   (:three (three (point)))
                   (t (three (%3d first))))))))
      (cond ((null plane) (values nil tokens))
            ((< (%vlen (second plane)) 1d-12) (%command-notice host "MIRROR3D: the points are on a line") (values nil tokens))
            (t (setf (doc-session-mirror-plane session) plane) (values plane tokens))))))

(defun %cmd-mirror3d (host tokens)
  "MIRROR3D: a selection, a plane, and whether the originals go."
  (multiple-value-bind (entities tokens) (%command-selection host tokens)
    (multiple-value-bind (plane tokens) (if entities (%asked-mirror-plane host tokens) (values nil tokens))
      (when plane
        (with-answers (tokens)
          (let ((delete (answer (lambda (token) (cond ((%command-option-p token "y" "yes") :yes) ((%command-option-p token "n" "no") :no)))))
                (motion (apply #'%reflection plane))
                (mirror-text (%mirror-text-p host)))
            (unless (%input-ended-early-p)
              (dolist (entity (if (eq :yes delete) entities (funcall '%hatches-first entities)))
                (if (eq :yes delete)
                    (%move-entity host entity motion :mirror-text mirror-text)
                    (%copy-moved host entity motion :mirror-text mirror-text :in-command t)))))))
      tokens)))

(define-cador-command "MIRROR3D" '%cmd-mirror3d)
