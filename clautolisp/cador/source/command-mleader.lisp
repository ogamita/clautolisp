;;;; cador MLEADER command -- the AcDbMLeader multileader, phase 6 of
;;;; cador-dimension-leader-suite.issue.
;;;;
;;;; Built to the BricsCAD V26 native reference captured in the issue: a
;;;; MULTILEADER whose AcDbMLeader subclass carries a nested CONTEXT_DATA{ ...
;;;; LEADER{ ... LEADER_LINE{ ... } } } block holding the DRAWN representation in
;;;; world coordinates. The geometry is:
;;;;   arrowhead at the LEADER_LINE's first group-10 vertex
;;;;     -> the LEADER's group-10 landing point
;;;;     -> a dogleg (landing segment) along the LEADER's group-11 direction, of
;;;;        length (property group 41), ending at CONTEXT_DATA's group-10 content
;;;;        base, where the MTEXT content (group 304) sits (group 12 = text pos).
;;;; The scene renderer (scene-view.lisp) expands this into the leader polyline,
;;;; the dogleg, an arrowhead at the first vertex and a text placeholder box -- the
;;;; "one entity, N strokes" decoupling the dimensions and LEADER already use.
;;;;
;;;; cador uses its own DIM* sysvars (DIMTXT*DIMSCALE text height, DIMASZ*DIMSCALE
;;;; arrowhead) for the geometry, consistent with the rest of the suite, rather
;;;; than reading the MLEADERSTYLE object. The object-reference handles BricsCAD
;;;; writes (340 leader style, 341 leader ltype, 343 text style) are emitted as the
;;;; null handle "0" here: cador does not resolve the MLEADERSTYLE/STYLE records to
;;;; handles yet, and a reader falls back to defaults. (SPEC: refine to the real
;;;; handles once cador exposes them.)

(in-package #:clautolisp.cador)

;;; --- MLEADER geometry helpers -----------------------------------------------

(defun %mleader-text-height (host) (%dim-text-height host))
(defun %mleader-arrow-size (host) (%dim-arrow-size host))
(defun %mleader-dogleg-length (host) (* 2.0d0 (%mleader-text-height host)))

;;; --- the MULTILEADER / AcDbMLeader entity -----------------------------------

(defun %make-mleader-entity (host arrow landing text)
  "Create a MULTILEADER (AcDbMLeader) whose single straight leader runs from the
2D ARROW point to the 2D LANDING point, then a horizontal dogleg to the content
base, with the MTEXT string TEXT at the content base. Returns the ename.
Mirrors the BricsCAD V26 CONTEXT_DATA layout (see the file header)."
  (let* ((layer (%current-layer-name host))
         (h (%mleader-text-height host))
         (asz (%mleader-arrow-size host))
         (dl (%mleader-dogleg-length host))
         (lx (first landing)) (ly (second landing))
         (cx (+ lx dl)) (cy ly)                 ; content base = landing + dogleg (1,0)
         (tx (+ cx (* 0.5d0 h))) (ty (+ cy (* 0.5d0 h))))  ; text position
    (%command-entity
     host
     (list
      (cons 0 "MULTILEADER") (cons 100 "AcDbEntity") (cons 8 layer)
      (cons 100 "AcDbMLeader")
      (cons 270 2)                                   ; context version
      (cons 300 "CONTEXT_DATA{")
      (cons 40 1.0d0)                                ; content scale
      (cons 10 (list cx cy 0.0d0))                   ; content base point
      (cons 41 h)                                    ; text height
      (cons 140 asz)                                 ; arrowhead size
      (cons 145 (* 0.5d0 h))                         ; landing gap
      (cons 174 1) (cons 175 1) (cons 176 0) (cons 177 0)
      (cons 290 1)                                   ; has text content
      (cons 304 text)                                ; the MTEXT string
      (cons 11 (list 0.0d0 0.0d0 1.0d0))             ; text normal
      (cons 340 "0")                                 ; text style handle (null -> default)
      (cons 12 (list tx ty 0.0d0))                   ; text location
      (cons 13 (list 1.0d0 0.0d0 0.0d0))             ; text direction
      (cons 42 0.0d0) (cons 43 0.0d0) (cons 44 0.0d0) (cons 45 1.0d0)
      (cons 170 1) (cons 90 -1056964608) (cons 171 1) (cons 172 5)
      (cons 91 -1073741824) (cons 141 (* 0.5d0 h)) (cons 92 16777216)
      (cons 291 0) (cons 292 0) (cons 173 0) (cons 293 0)
      (cons 142 0.0d0) (cons 143 0.0d0) (cons 294 0) (cons 295 0) (cons 296 0)
      (cons 110 (list 0.0d0 0.0d0 0.0d0))            ; block/landing base
      (cons 111 (list 1.0d0 0.0d0 0.0d0))
      (cons 112 (list 0.0d0 1.0d0 0.0d0))
      (cons 297 0)
      (cons 302 "LEADER{")
      (cons 290 1) (cons 291 1)
      (cons 10 (list lx ly 0.0d0))                   ; landing point
      (cons 11 (list 1.0d0 0.0d0 0.0d0))             ; dogleg direction
      (cons 90 0) (cons 40 dl)                        ; dogleg length
      (cons 304 "LEADER_LINE{")
      (cons 10 (list (first arrow) (second arrow) 0.0d0))  ; the leader vertex (arrowhead)
      (cons 91 0) (cons 92 -1056964608)
      (cons 305 "}")                                  ; end LEADER_LINE
      (cons 271 0)
      (cons 303 "}")                                  ; end LEADER
      (cons 272 9) (cons 273 9)
      (cons 301 "}")                                  ; end CONTEXT_DATA
      (cons 340 "0")                                  ; leader style handle (null)
      (cons 90 263168)                                ; property override flags
      (cons 170 1) (cons 91 -1056964608) (cons 341 "0") (cons 171 -2)
      (cons 290 1) (cons 291 1)                       ; enable landing / dogleg
      (cons 41 dl) (cons 42 asz) (cons 172 2)         ; dogleg len, arrow size, content=MTEXT
      (cons 343 "0") (cons 173 1) (cons 95 1) (cons 174 1) (cons 175 0)
      (cons 92 -1056964608) (cons 292 0) (cons 93 -1056964608)
      (cons 10 (list 1.0d0 1.0d0 1.0d0))             ; block content scale
      (cons 43 0.0d0) (cons 176 0) (cons 293 0) (cons 294 0)
      (cons 178 0) (cons 179 1) (cons 45 1.0d0)
      (cons 271 0) (cons 272 9) (cons 273 9) (cons 295 0)))))

;;; --- the MLEADER command ----------------------------------------------------

(defun %cmd-mleader (host tokens)
  "MLEADER: the arrowhead point, the landing point, then the annotation text ->
a MULTILEADER with a straight leader, a horizontal dogleg and MTEXT content. A
pragmatic subset of the vendor MLEADER (no in-place editor or options)."
  (let ((arrow (%command-token-point (first tokens))))
    (unless arrow (return-from %cmd-mleader tokens))
    (pop tokens)
    (let ((landing (%command-token-point (first tokens))))
      (unless landing (return-from %cmd-mleader tokens))
      (pop tokens)
      (let ((text (if tokens (prog1 (first tokens) (pop tokens)) "")))
        (%make-mleader-entity host (%xy arrow) (%xy landing) text))))
  tokens)

(define-cador-command "MLEADER" '%cmd-mleader)
