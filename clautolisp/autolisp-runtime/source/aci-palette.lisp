;;;; -*- mode:lisp; coding:utf-8 -*-
;;;;
;;;; The AutoCAD Color Index palette: ACI 0..255 -> (R G B). Shared by
;;;; VLE-ACI2RGB / VLE-RGB2ACI (autolisp-builtins-core) and the cador COM
;;;; AcCmColor object (com-document-views-layer-truecolor), which sit in
;;;; layers that do not see each other.

(in-package #:clautolisp.autolisp-runtime)

(defparameter *aci-base-palette*
  ;; (INDEX R G B)
  '((0   0   0   0)      ; ByBlock — black on paint
    (1   255 0   0)      ; red
    (2   255 255 0)      ; yellow
    (3   0   255 0)      ; green
    (4   0   255 255)    ; cyan
    (5   0   0   255)    ; blue
    (6   255 0   255)    ; magenta
    (7   255 255 255)    ; white (or black on a white background)
    (8   128 128 128)    ; dark grey
    (9   192 192 192)    ; light grey
    (250 51  51  51)     ; grey ramp
    (251 91  91  91)
    (252 132 132 132)
    (253 173 173 173)
    (254 214 214 214)
    (255 255 255 255))
  "Well-defined entries of the AutoCAD ACI palette. Indices 10-249
are the algorithmic hue ring and are not yet covered — see
deferred-spec-research.issue § VLE-ACI2RGB.")

(defun aci-hue-ring-rgb (index)
  "The (R G B) of ACI INDEX in 10..249: the AutoCAD hue ring. INDEX - 10
splits into 24 hues 15 degrees apart (red at 0) and 10 shades: shade pairs
have the value 1, 0.8, 0.6, 0.5, 0.3; the even shade is fully saturated,
the odd shade half-saturated (each channel V * (1 + c) / 2 for a hue
channel c in 0..1). Channels are V * 255 * c, floored.
;;; Vendor: BricsCAD V26 (probe-vle.lsp, B2 2026-10-24): 10 -> (255 0 0),
;;;   150 -> (0 127 255), 249 -> (76 38 47); the vle-extension.lsp
;;;   documentation: 128 -> (0 76 57). All four fall out of this scheme."
  (multiple-value-bind (hue shade) (floor (- index 10) 10)
    (let* ((value (aref #(1 1 4/5 4/5 3/5 3/5 1/2 1/2 3/10 3/10) shade))
           (pastel (oddp shade))
           (degrees (* 15 hue)))
      (flet ((channel (offset)
               ;; Hue channel strength in 0..1 for the channel whose
               ;; full-strength sector is centred on OFFSET degrees.
               (let* ((d (mod (- degrees offset) 360))
                      (d (if (> d 180) (- 360 d) d)))
                 (cond ((<= d 60) 1)
                       ((>= d 120) 0)
                       (t (/ (- 120 d) 60))))))
        (mapcar (lambda (c)
                  (floor (* 255 value (if pastel (/ (1+ c) 2) c))))
                (list (channel 0) (channel 120) (channel 240)))))))

(defun aci-palette-lookup (index)
  "Return the (R G B) triple for ACI INDEX (0..255), or NIL out of range."
  (let ((row (assoc index *aci-base-palette*)))
    (cond (row (rest row))
          ((<= 10 index 249) (aci-hue-ring-rgb index))
          (t nil))))

(defun aci-nearest-index (r g b)
  "The ACI (1..255) whose palette RGB is nearest (R G B) in Euclidean
distance. 1..255 in order, strict <: the lowest index wins a tie, so
pure red is 1, not 10."
  (let ((best-idx 7)
        (best-d2 nil))
    (loop for idx from 1 to 255
          for (rr gg bb) = (aci-palette-lookup idx)
          for d2 = (+ (expt (- r rr) 2) (expt (- g gg) 2) (expt (- b bb) 2))
          when (or (null best-d2) (< d2 best-d2))
            do (setf best-d2 d2 best-idx idx))
    best-idx))
