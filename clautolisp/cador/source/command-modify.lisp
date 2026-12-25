(in-package #:clautolisp.cador)

;;;; Modify / property commands of the command engine (alref Phase 4 S2).
;;;;
;;;; Built against probes/sources/probe-commands.lsp: AutoCAD 2022 (job
;;;; 16914186872) and BricsCAD V26 (job 16914186873) agree on SCALE,
;;;; ALIGN, CHPROP, CHANGE and EXPLODE; for STRETCH, LENGTHEN, MATCHPROP,
;;;; SETBYLAYER and CONVERTPOLY the BricsCAD result is the reference (the
;;;; headless AutoCAD run lost those cases -- see the probe).

(defvar *current-command-host* nil
  "The host a property change runs on (CHPROP / CHANGE create a missing layer).")

;;; --- Group editing that keeps the vendors' group order ---------------

(defparameter *property-codes* '(62 6 370 48 39 440)
  "Property groups, in the order the vendors list them right after the
layer (8): colour 62 first (measured: CIRCLE 8=0 62=1 10= ...).")

(defun %entity-remove-group (entity code)
  (setf (entity-handle-data entity)
        (remove-if (lambda (pair) (and (consp pair) (group-code-equal-p (car pair) code)))
                   (entity-handle-data entity))))

(defun %entity-set-property (entity code value)
  "Set property group CODE, inserting it after the layer (and any earlier
property group) when absent."
  (if (assoc code (entity-handle-data entity) :test #'group-code-equal-p)
      (%entity-set-group entity code value)
      (let* ((data (entity-handle-data entity))
             (anchors (cons 8 (loop for c in *property-codes*
                                    until (eql c code) collect c)))
             (pos (loop for i from 0 for pair in data
                        when (and (consp pair)
                                  (member (car pair) anchors :test #'group-code-equal-p))
                          maximize (1+ i))))
        (setf (entity-handle-data entity)
              (append (subseq data 0 (or pos (length data)))
                      (list (cons code value))
                      (subseq data (or pos (length data))))))))

(defun %color-token-value (token)
  "A CHPROP / CHANGE colour answer: :BYLAYER, 0 (ByBlock) or 1..255."
  (let ((name (string-upcase (%value-word token))))
    (cond ((string= name "BYLAYER") :bylayer)
          ((string= name "BYBLOCK") 0)
          (t (let ((n (%command-token-number token)))
               (if n
                   (and (<= 0 n 256) (round n))
                   (%layer-color-number token)))))))

(defun %lineweight-token-value (token)
  "The group 370 that TOKEN means, millimeters or a word, or NIL. BricsCAD takes no Default (V25 and V27), and a French
one ByLayer and ByBlock only after a _ (V25)."
  (let ((n (%command-token-number token)) (bricscad (%command-bricscad-p)))
    (if n
        (round (* 100 n))
        (let ((name (if (and bricscad *command-in-words* (string/= "" token) (char/= #\_ (char token 0))) "" (%value-word token))))
          (cond ((string-equal name "BYLAYER") -1)
                ((string-equal name "BYBLOCK") -2)
                ((and (string-equal name "DEFAULT") (not bricscad)) -3))))))

(defun %linetype-token-p (host token)
  "Whether TOKEN names a linetype that is there, or that the file of linetypes has."
  (or (member (%value-word token) '("BYLAYER" "BYBLOCK") :test #'string-equal)
      (null host)
      (cador-find-table-record host :ltype token)
      (%linetype-of-file-p token)))

(defun %apply-property (entity option value)
  "Apply one CHPROP / CHANGE property OPTION (keyword) with VALUE."
  (ecase option
    (:color (let ((c (%color-token-value value)))
              (cond ((or (eq c :bylayer) (eql c 256)) (%entity-remove-group entity 62))
                    (c (%entity-set-property entity 62 c)))))
    (:layer (%entity-set-group entity 8 value))
    (:ltype (let ((name (%value-word value)))
              (if (string-equal name "BYLAYER")
                  (%entity-remove-group entity 6)
                  (%entity-set-property entity 6 (if (string-equal name "BYBLOCK") "ByBlock" value)))))
    (:ltscale (let ((n (%command-token-number value)))
                (when n (%entity-set-property entity 48 n))))
    (:thickness (let ((n (%command-token-number value)))
                  (when n (%entity-set-property entity 39 n))))
    (:lweight (let ((weight (%lineweight-token-value value)))
                (cond ((eql weight -1) (%entity-remove-group entity 370))
                      (weight (%entity-set-property entity 370 weight)))))
    ;; Yes gives the current scale; an INSERT is as its block is
    (:annotative (let ((host *current-command-host*))
                   (when (and host (funcall '%context-class (entity-handle-data entity)) (not (eq :insert (entity-handle-kind entity))))
                     (let ((ename (handle->ename host (entity-handle-id entity)))
                           (contexts (funcall '%annotation-contexts host (entity-handle-data entity))))
                       (cond ((and (%command-option-p value "y" "yes") (null contexts))
                              (clautolisp.autolisp-host:host-annotate-object host ename '()))
                             ((and (%command-option-p value "n" "no") contexts)
                              (clautolisp.autolisp-host:host-reset-annotations host ename)))))))))

(defun %property-option (token)
  (cond ((%command-option-p token "c" "color" "colour") :color)
        ((%command-option-p token "la" "layer") :layer)
        ((%command-option-p token "lt" "ltype" "linetype") :ltype)
        ((%command-option-p token "s" "lts" "ltscale") :ltscale)
        ((%command-option-p token "t" "thickness") :thickness)
        ((%command-option-p token "lw" "lweight" "lineweight") :lweight)
        ((%command-option-p token "a" "annotative") :annotative)))

(defun %property-value-p (option value)
  "Whether the property that the token OPTION names can have VALUE."
  (case (%property-option option)
    (:color (%color-token-value value))
    (:ltype (%linetype-token-p *current-command-host* value))
    (:lweight (%lineweight-token-value value))
    (t t)))

(defun %take-property-changes (entities tokens)
  "Consume 'option value' pairs until RETURN, then apply them to ENTITIES. Nothing changes before the
RETURN of a command that is open (AutoCAD 2022, BricsCAD V25 and V27)."
  (let ((changes '()))
    (loop
      (let ((token (first tokens)))
        (cond ((null tokens) (return))
              ((%note-input-end token) (return-from %take-property-changes tokens))
              ((equal token "") (pop tokens) (return))
              ((and (stringp token) (%property-option token))
               (cond ((%note-input-end (second tokens)) (return-from %take-property-changes tokens))
                     ;; a colour that is none ends the command on BricsCAD, any other value is asked again
                     ((and (%command-bricscad-p) (stringp (second tokens)) (string/= "" (second tokens))
                           (eq :color (%property-option token)) (null (%color-token-value (second tokens))))
                      (%note-refused-input "~A, for a colour" (second tokens))
                      (setf tokens (cddr tokens))
                      (return))
                     ((and (stringp (second tokens)) (string/= "" (second tokens))
                           (not (%property-value-p token (second tokens))))
                      (%note-refused-input "~A, for a property" (second tokens))
                      (setf tokens (cons token (cddr tokens))))
                     ((stringp (second tokens))
                      (push (cons (%property-option token) (second tokens)) changes)
                      (setf tokens (cddr tokens)))
                     (t (return))))
              ;; a word that is no property is asked again
              ((and (stringp token) (not (%explicit-command-token-p token)))
               (%note-refused-input "~A, for a property" token)
               (pop tokens))
              (t (return)))))
    (loop for (option . value) in (nreverse changes)
          do (when (eq option :layer) (%ensure-layer-exists *current-command-host* value))
             (when (and (eq option :ltype) *current-command-host* (%linetype-of-file-p value))
               (%ensure-linetype *current-command-host* value))
             (dolist (entity entities)
               (%apply-property entity option value)
               (%note-entity-modified entity))))
  tokens)

(defun %ensure-layer-exists (host name)
  (when (and host (stringp name)) (ignore-errors (%ensure-layer host name))))

;;; --- CHPROP: selection, then property / value pairs until RETURN ------
(defun %cmd-chprop (host tokens)
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (let ((*current-command-host* host))
      (%take-property-changes entities rest))))

;;; --- CHANGE: selection, then a change point (or _Properties) ---------
;;; Measured: a LINE's endpoint NEAREST the change point moves to it
;;; ((0,0)-(2,0), change point (3,3) -> (0,0)-(3,3)); a circle takes the
;;; distance from its centre as its radius.
(defun %cmd-change (host tokens)
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (cond
      ((%command-option-p (first rest) "p" "properties")
       (let ((*current-command-host* host))
         (%take-property-changes entities (rest rest))))
      ((%command-token-point (first rest))
       (let ((pt (%command-token-point (pop rest))))
         (dolist (e entities)
           (when (member (entity-handle-kind e) '(:line :circle)) (%note-entity-modified e))
           (case (entity-handle-kind e)
             (:line (let* ((a (%entity-group-value e 10)) (b (%entity-group-value e 11)))
                      (if (<= (%vlen (%v- (%xy pt) (%xy a))) (%vlen (%v- (%xy pt) (%xy b))))
                          (%entity-set-group e 10 pt)
                          (%entity-set-group e 11 pt))))
             (:circle (%entity-set-group e 40 (%vlen (%v- (%xy pt)
                                                          (%xy (%entity-group-value e 10))))))))
         rest))
      (t rest))))

;;; --- SCALE: selection, base point, factor ----------------------------
(defun %entity-scale (host entity base k)
  (%move-entity host entity (%scaling base (%num k))))

;;; --- ALIGN: selection, source/destination pairs, RETURN, scale? -------
;;; Two pairs, no scaling: s1 goes to d1, the s1->s2 direction turns onto
;;; d1->d2 (measured: (0,0)-(2,0) aligned (0,0)->(1,1), (2,0)->(1,3) gives
;;; (1,1)-(1,3) on both vendors).
;;; --- EXPLODE: polylines into their LINE / ARC spans; the rest is in explode.lisp ---
(defun %span-entity-data (entity p q bulge z)
  "The LINE or ARC a polyline span P->Q with BULGE becomes, with ENTITY's
layer and property groups."
  (let ((props (loop for code in (cons 8 *property-codes*)
                     for v = (%entity-group-value entity code)
                     ;; a thickness of 0 is not written
                     when (and v (not (and (eql code 39) (zerop v)))) collect (cons code v))))
    (if (< (abs bulge) 1d-12)
        (append (list (cons 0 "LINE")) props
                (list (cons 10 (list (first p) (second p) z))
                      (cons 11 (list (first q) (second q) z))))
        (let* ((sweep (* 4 (atan bulge)))
               (chord (%vlen (%v- q p)))
               (r (abs (/ chord (* 2 (sin (/ sweep 2))))))
               (mid (%v* 0.5d0 (%v+ p q)))
               (dir (%vunit (%v- q p)))
               (normal (list (- (second dir)) (first dir)))
               (h (* (/ chord (* 2 (sin (/ sweep 2)))) (cos (/ sweep 2))))
               (c (%v+ mid (%v* h normal)))
               (ap (atan (- (second p) (second c)) (- (first p) (first c))))
               (aq (atan (- (second q) (second c)) (- (first q) (first c))))
               (norm (lambda (a) (cond ((< -1d-12 a 0) 0.0d0) ((minusp a) (+ a (* 2 pi))) (t a)))))
          (append (list (cons 0 "ARC")) props
                  (list (cons 10 (list (first c) (second c) z)) (cons 40 r)
                        ;; An ARC runs counter-clockwise: a clockwise span
                        ;; (negative bulge) is the arc from Q to P.
                        (cons 50 (funcall norm (if (plusp bulge) ap aq)))
                        (cons 51 (funcall norm (if (plusp bulge) aq ap)))))))))

(defun %explode-lwpolyline (host entity)
  (let ((pairs '()) (closed (logtest 1 (or (%entity-group-value entity 70) 0)))
        (z (%num (or (%entity-group-value entity 38) 0.0d0))))
    (dolist (pair (entity-handle-data entity))
      (when (consp pair)
        (cond ((group-code-equal-p (car pair) 10) (push (cons (%xy (cdr pair)) 0.0d0) pairs))
              ((and pairs (group-code-equal-p (car pair) 42))
               (setf (cdr (first pairs)) (%num (cdr pair)))))))
    (setf pairs (nreverse pairs))
    (let ((spans (if closed (append pairs (list (first pairs))) pairs)))
      (loop for ((p . b) (q . nil)) on spans while q
            do (%command-entity host (%span-entity-data entity p q b z))))
    (%erase-entity-and-run host entity)))

(defun %cmd-explode (host tokens)
  "EXPLODE: an object selection."
  (funcall '%explode-selection host tokens))

;;; --- STRETCH: crossing window(s), RETURN, base point, second point ----
;;; Measured on BricsCAD: (0,0)-(4,0), crossing (3,-1)-(5,1), (4,0)->(6,1)
;;; moves the end INSIDE the window to (6,1); the other end stays. An
;;; object wholly inside moves whole. (A headless AutoCAD selects nothing
;;; by window -- it has no view.)
(defun %cmd-stretch (host tokens)
  (let ((windows '()) (entities '()))
    (loop
      (let ((token (first tokens)))
        (cond ((null tokens) (return))
              ((equal token "") (pop tokens) (return))
              ((and (%command-option-p token "c" "crossing")
                    (%command-token-point (second tokens))
                    (%command-token-point (third tokens)))
               (let ((p1 (%command-token-point (second tokens)))
                     (p2 (%command-token-point (third tokens))))
                 (push (list p1 p2) windows)
                 (dolist (e (%window-selection host p1 p2 t)) (pushnew e entities))
                 (setf tokens (cdddr tokens))))
              (t (multiple-value-bind (more rest) (%command-selection host (list token))
                   (unless more (return))
                   (dolist (e more) (pushnew e entities))
                   (setf tokens (append rest (rest tokens))))))))
    (multiple-value-bind (d rest) (%take-displacement tokens)
      (setf tokens rest)
      (when d
        (progn
          (flet ((inside-p (p)
                   (some (lambda (w) (multiple-value-bind (x0 y0 x1 y1)
                                         (%rect-corners (first w) (second w))
                                       (%point-in-rect-p (%xy p) x0 y0 x1 y1)))
                         windows))
                 (moved (p) (if (cddr p)
                                (list (+ (first p) (first d)) (+ (second p) (second d))
                                      (+ (third p) (or (third d) 0.0d0)))
                                (list (+ (first p) (first d)) (+ (second p) (second d))))))
            (dolist (e entities)
              (if (and windows
                       (some (lambda (w) (%outline-in-window-p (%entity-outline host e)
                                                               (first w) (second w)))
                             windows))
                  (%entity-translate host e (first d) (second d) (or (third d) 0.0d0))
                  (case (entity-handle-kind e)
                    ((:line :lwpolyline :solid :trace)
                     (dolist (pair (entity-handle-data e))
                       (when (and (consp pair)
                                  (member (car pair) '(10 11 12 13) :test #'group-code-equal-p)
                                  (inside-p (cdr pair)))
                         (setf (cdr pair) (moved (cdr pair)))
                         (%note-entity-modified e))))
                    (t (when (inside-p (%entity-group-value e 10))
                         (%entity-translate host e (first d) (second d)
                                            (or (third d) 0.0d0))))))))))
      tokens)))

;;; --- LENGTHEN: _DElta / _Total / _Percent, then picks until RETURN ----
;;; Measured on BricsCAD: _DE 1, pick (4,0) on (0,0)-(4,0) -> (0,0)-(5,0):
;;; the end NEAREST the pick moves along the line.
;;; --- MATCHPROP: source object, destination objects until RETURN -------
;;; Measured on BricsCAD: the destination takes the source's colour (and
;;; layer, linetype ... ); a property the source has BYLAYER is removed.
(defun %cmd-matchprop (host tokens)
  (multiple-value-bind (sources rest) (%command-selection host (list (first tokens)) :groups nil)
    (declare (ignore rest))
    (let ((source (first sources)))
      (unless source (return-from %cmd-matchprop tokens))
      (multiple-value-bind (targets rest) (%command-selection host (rest tokens))
        (dolist (e targets)
          (unless (eq e source)
            (%entity-set-group e 8 (%entity-group-value source 8))
            (dolist (code *property-codes*)
              (let ((v (%entity-group-value source code)))
                (if v (%entity-set-property e code v) (%entity-remove-group e code))))))
        rest))))

;;; --- SETBYLAYER: selection, RETURN, then the two yes/no questions -----
;;; Measured on BricsCAD: a colour override is removed (ByLayer).
(defun %cmd-setbylayer (host tokens)
  (multiple-value-bind (entities rest) (%command-selection host tokens)
    (loop repeat 2 while (%command-option-p (first rest) "y" "yes" "n" "no") do (pop rest))
    (dolist (e entities)
      (dolist (code '(62 6 370 440)) (%entity-remove-group e code)))
    rest))

;;; --- CONVERTPOLY: _Heavy / _Light, selection --------------------------
;;; Measured on BricsCAD: an LWPOLYLINE becomes a POLYLINE (70 = 0, closed
;;; bit kept) with one VERTEX (70 = 0) per vertex and a SEQEND.
(defun %cmd-convertpoly (host tokens)
  (let ((heavy (%command-option-p (first tokens) "h" "heavy")))
    (unless (or heavy (%command-option-p (first tokens) "l" "light"))
      (return-from %cmd-convertpoly tokens))
    (pop tokens)
    (multiple-value-bind (entities rest) (%command-selection host tokens)
      (when heavy
        (dolist (e entities)
          (when (eq (entity-handle-kind e) :lwpolyline)
            (let ((layer (%entity-group-value e 8))
                  (z (%num (or (%entity-group-value e 38) 0.0d0)))
                  (closed (logtest 1 (or (%entity-group-value e 70) 0)))
                  (vertices '()))
              (dolist (pair (entity-handle-data e))
                (when (consp pair)
                  (cond ((group-code-equal-p (car pair) 10)
                         (push (list (%xy (cdr pair)) 0.0d0) vertices))
                        ((and vertices (group-code-equal-p (car pair) 42))
                         (setf (second (first vertices)) (%num (cdr pair)))))))
              (%command-entity host (list (cons 0 "POLYLINE") (cons 8 layer) (cons 66 1)
                                          (cons 10 (list 0.0d0 0.0d0 z))
                                          (cons 70 (if closed 1 0))))
              (dolist (v (nreverse vertices))
                (%command-entity host (append (list (cons 0 "VERTEX") (cons 8 layer)
                                                    (cons 10 (append (first v) (list z))))
                                              (unless (zerop (second v))
                                                (list (cons 42 (second v))))
                                              (list (cons 70 0)))))
              (%command-entity host (list (cons 0 "SEQEND") (cons 8 layer)))
              (%erase-entity-and-run host e)))))
      rest)))

(define-cador-command "CHPROP"      '%cmd-chprop)
(define-cador-command "CHANGE"      '%cmd-change)
(define-cador-command "EXPLODE"     '%cmd-explode)
(define-cador-command "STRETCH"     '%cmd-stretch)
(define-cador-command "MATCHPROP"   '%cmd-matchprop)
(define-cador-command "SETBYLAYER"  '%cmd-setbylayer)
(define-cador-command "CONVERTPOLY" '%cmd-convertpoly)
