;;;; mleader-style.lisp -- the ActiveX properties of the multileader styles, the objects of the dictionary ACAD_MLEADERSTYLE.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27.1: probes/sunset/probe-mleaderstyle.lsp.

(in-package #:clautolisp.cador)

(defun %put-group-after (data code value before)
  "DATA with VALUE in its group CODE, put after the group BEFORE when there is none."
  (let ((place (and (not (%group data code)) (member before data :key (lambda (pair) (and (consp pair) (car pair)))))))
    (if place
        (append (ldiff data (rest place)) (list (cons code value)) (rest place))
        (%put-group data code value))))

(defun %style-changed (data overwrite)
  "DATA after a change: AutoCAD notes in the group 295 whether it is one that the multileaders of the style follow."
  (if (or (null data) (%bricscad-p)) data (%put-group data 295 (if overwrite 1 0))))

(defun %color-of-packed (host packed)
  "A new AcCmColor of the PACKED value of a group: its method in the high byte."
  (let ((color (%make-accmcolor host)))
    (case (ldb (byte 8 24) packed)
      (#.+color-method-by-rgb+
       (%accmcolor-set-rgb color (ldb (byte 8 16) packed) (ldb (byte 8 8) packed) (ldb (byte 8 0) packed)))
      (#.+color-method-by-layer+ (%accmcolor-set-index color 256))
      (#.+color-method-by-block+ (%accmcolor-set-index color 0))
      (t (%accmcolor-set-index color (min 255 (ldb (byte 16 0) packed)))))
    color))

(defun %packed-of-index (host index)
  (gethash "EntityColor" (cador-com-object-properties (%accmcolor-set-index (%make-accmcolor host) index))))

(defun %style-record-name (host data code table)
  "The name of the record of TABLE in the group CODE; NIL when there is none."
  (%record-name-of-handle host table (%group data code)))

(defun %style-record-handle (host table value name)
  (let ((record (cador-find-table-record host table (%string-value value name))))
    (if record (symbol-table-record-id record) (%refuse-value name value))))

(defun %angle-constraint (data code) (round (* 12 (%num (%group data code 0.0d0))) pi))

(defun %put-angle-constraint (data code value name)
  "A number of steps of 15 degrees to 180; BricsCAD takes another one for none."
  (let ((steps (%integer-value value name)))
    (unless (<= 0 steps 12) (if (%bricscad-p) (setf steps 0) (%refuse-value name value)))
    (%put-group data code (/ (* steps pi) 12))))

(defun %put-style-attachment (data code value name)
  (let ((type (%integer-value value name)))
    (unless (<= 0 type 8) (if (%bricscad-p) (setf type 0) (%refuse-value name value)))
    (%put-group data code (nth type *attachment-codes*))))

(macrolet
    ((style-properties (&rest rows)
       ;; (NAME OVERWRITE KIND . MORE)
       `(progn
          ,@(loop
              for (name overwrite kind . more) in rows
              for (code default) = more
              collect
              (multiple-value-bind (get put)
                  (ecase kind
                    (:real (values `(%num (%group data ,code ,default)) `(%put-group data ,code (%real-value value name))))
                    (:integer (values `(%group data ,code ,default) `(%put-group data ,code (%integer-value value name))))
                    ;; BricsCAD reads these as 16 bits without a sign
                    (:unsigned (values `(let ((number (%group data ,code ,default))) (if (%bricscad-p) (ldb (byte 16 0) number) number))
                                       `(%put-group data ,code (%integer-value value name))))
                    (:flag (values `(eql 1 (%group data ,code ,default)) `(%put-group data ,code (if value 1 0))))
                    (:string (values `(%al-string (or (%com-string (%group data ,code)) ""))
                                     `(%put-group data ,code (%string-value value name))))
                    (:color (values `(com-object->vla (%color-of-packed host (%group data ,code ,default)))
                                    `(%put-group data ,code (gethash "EntityColor" (%color-properties host value name)))))
                    (:angle (values `(%angle-constraint data ,code) `(%put-angle-constraint data ,code value name)))
                    (:side (values `(%attachment-type (%group data ,code 1)) `(%put-style-attachment data ,code value name)))
                    ;; at the top and at the bottom: at the centre, or that with a line
                    (:end (values `(max 0 (- (%group data ,code 9) 9))
                                  `(%put-group data ,code (+ 9 (%integer-value value name 0 1))))))
                `(define-entity-property ,name (:mleaderstyle) :get ,get :put (%style-changed ,put ,overwrite)))))))
  (style-properties
   ("AlignSpace" nil :real 46 5.0d0) ("ArrowSize" t :real 44 0.18d0) ("BlockConnectionType" t :unsigned 177 0) ("BlockRotation" t :real 141 0.0d0)
   ("BreakSize" t :real 143 0.125d0) ("ContentType" t :unsigned 170 2) ("Description" t :string 3) ("DoglegLength" t :real 43 2.0d0)
   ("DrawLeaderOrderType" nil :integer 172 0) ("DrawMLeaderOrderType" nil :integer 171 1) ("LandingGap" t :real 42 0.4d0)
   ("LeaderLineType" t :integer 173 1) ("LeaderLineWeight" t :integer 92 -2) ("ScaleFactor" t :real 142 1.0d0)
   ("FirstSegmentAngleConstraint" nil :angle 40) ("SecondSegmentAngleConstraint" nil :angle 41)
   ("TextAlignmentType" t :integer 176 0) ("TextAngleType" t :integer 175 1) ("TextAttachmentDirection" t :integer 271 0)
   ("TextTopAttachmentType" t :end 273) ("TextBottomAttachmentType" t :end 272)
   ("TextLeftAttachmentType" t :side 174) ("TextRightAttachmentType" t :side 178) ("TextHeight" t :real 45 0.2d0)
   ("EnableBlockRotation" t :flag 294 1) ("EnableBlockScale" t :flag 293 1) ("EnableDogleg" t :flag 291 1) ("EnableFrameText" t :flag 292 0)
   ("EnableLanding" t :flag 290 1) ("Annotative" t :flag 296 0)
   ("BlockColor" t :color 94 -1056964608) ("LeaderLineColor" t :color 91 -1056964608)))

(define-entity-property "OverwritePropChanged" (:mleaderstyle)
  :get (and (not (%bricscad-p)) (eql 1 (%group data 295 0))))

(define-entity-property "TextColor" (:mleaderstyle)
  ;; an AcCmColor in AutoCAD, the number of a colour in BricsCAD
  :get (let ((color (%color-of-packed host (%group data 93 -1056964608))))
         (if (%bricscad-p) (gethash "ColorIndex" (cador-com-object-properties color)) (com-object->vla color)))
  :put (%style-changed
        (%put-group data 93 (if (%bricscad-p)
                                (%packed-of-index host (%integer-value value name 0 256))
                                (gethash "EntityColor" (%color-properties host value name))))
        t))

(define-entity-property "BlockScale" (:mleaderstyle)
  :get (%num (%group data 47 1.0d0))
  :put (let ((scale (%real-value value name))) (%style-changed (%put-groups data 47 scale 49 scale 140 scale) t)))

(define-entity-property "MaxLeaderSegmentsPoints" (:mleaderstyle)
  :get (%group data 90 2)
  :put (let ((points (%integer-value value name)))
         ;; one point makes no leader; 0 for any number
         (when (and (not (%bricscad-p)) (or (minusp points) (= points 1))) (%refuse-value name value))
         (%style-changed (%put-group data 90 points) nil)))

(define-entity-property "TextString" (:mleaderstyle)
  :get (%al-string (or (%com-string (%group data 300)) ""))
  :put (if (%bricscad-p)
           (%automation-error "Automation Error. [TEXTSTRING] cannot be set")
           (%style-changed (%put-group data 300 (%string-value value name)) nil)))

;;; Records: the arrowhead, the block, the linetype and the text style.

(define-entity-property "ArrowSymbol" (:mleaderstyle)
  :get (%al-string (or (%style-record-name host data 341 :block-record) ""))
  :put (%style-changed (%put-group-after data 341 (%style-record-handle host :block-record value name) 3) t))

(define-entity-property "Block" (:mleaderstyle)
  :get (let ((block (%style-record-name host data 343 :block-record))) (if (or block (not (%bricscad-p))) (%al-string (or block "")) nil))
  :put (%style-changed (%put-group-after data 343 (%style-record-handle host :block-record value name) 46) t))

(defun %no-record-of-style (name) (%automation-error "Automation Error. Null object ID: ~A" name))

(define-entity-property "LeaderLineTypeId" (:mleaderstyle)
  :get (%al-string (or (%linetype-of-handle host (%group data 340)) (%no-record-of-style name)))
  :put (%style-changed (%put-group-after data 340 (%style-record-handle host :ltype value name) 91) t))

(define-entity-property "TextStyle" (:mleaderstyle)
  :get (%al-string (or (%style-record-name host data 342 :style) (%no-record-of-style name)))
  :put (%style-changed (%put-group-after data 342 (%style-record-handle host :style value name) 300) t))

;;; The name is the key of the style in its dictionary.

(define-entity-property "Name" (:mleaderstyle)
  :get (%al-string (or (nth-value 1 (%owning-dictionary host (entity-handle-id entity))) ""))
  :put (let ((new (%string-value value name)))
         (multiple-value-bind (dictionary old) (%owning-dictionary host (entity-handle-id entity))
           (cond ((null dictionary) nil)
                 ((string= new "") (%refuse-value name value))
                 ;; AutoCAD says nothing of a name that another style has
                 ((and (not (string-equal new old)) (assoc new (%dictionary-entries host dictionary) :test #'string-equal))
                  (when (%bricscad-p) (%refuse-value name value)))
                 (t (%rename-dictionary-entry host dictionary old new)
                    (%style-changed (entity-handle-data entity) nil))))))

(define-entity-property "BitFlags" (:mleaderstyle)
  ;; no group holds them: for the session
  :get (gethash (concatenate 'string "BITFLAGS:" (entity-handle-id entity)) (cador-live-collection-ids host) 0)
  :put (progn (setf (gethash (concatenate 'string "BITFLAGS:" (entity-handle-id entity)) (cador-live-collection-ids host))
                    (%integer-value value name))
              nil))

(defun %mleader-style-dxf (host)
  "The groups of a new MLEADERSTYLE of Dictionary.AddObject: AutoCAD's own values, or those of Standard in BricsCAD."
  (let ((standard (let ((handle (and (%bricscad-p) (%leader-style-handle host "Standard")))) (and handle (cador-find-entity-by-handle host handle)))))
    (append
     (list (cons 0 "MLEADERSTYLE") (cons 330 "0"))
     (if standard
         (%put-groups (member 100 (entity-handle-data standard) :key (lambda (pair) (and (consp pair) (car pair)))) 3 "" 178 6 295 0)
         (%put-xdata host
                     (%put-groups
                      (loop for part in (rest (assoc "MLEADERSTYLE" *autocad-whole-objects* :test #'string=))
                            collect (if (stringp part) (cons 100 part) (cons (car part) (cdr part))))
                      295 0)
                     "ACAD_MLEADERVER" (list (cons 1070 2)))))))
