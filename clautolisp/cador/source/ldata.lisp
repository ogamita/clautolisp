(in-package #:clautolisp.cador)

;;;; ldata.lisp -- VLAX-LDATA-PUT, -GET, -DELETE and -LIST: Lisp values kept in the drawing.
;;;; (probes/sunset/probe-ldata-on-entities.lsp, probe-ldata-objects.lsp, -2, AutoCAD 2022 and BricsCAD V25, 2026-12-29)
;;;;
;;;; A value is an object VLO-VL in a dictionary: the one of the name given, in the dictionary of names, or the
;;;; extension dictionary of the entity or record given. Its groups:
;;;;   90 -64512, 91 the length of the text, 92 the number of the values that follow, 40 and 340 these: reals, and
;;;;   entities or objects; 300 the text, where (&VLO-R . n), (&VLO-E . n), (&VLO-A . n) stand for them.
;;;; AutoCAD counts the values of all kinds together and gives equal ones one place; BricsCAD writes the reals first and
;;;; counts them and the entities apart. Both forms are read. A value without a text (a variant, an array, a
;;;; selection set) has only (91 . 0), and lasts as long as the session.

(defun %report-dictionary (operator given autocad bricscad)
  (clautolisp.autolisp-runtime:report-vendor-divergence "dictionary-entry" operator given autocad bricscad))

(defun %ldata-refusal (operator given autocad bricscad)
  (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
   :invalid-ldata-dictionary "~A"
   (if (%bricscad-p)
       (format nil "bad argument type <~A> ; expected <STRING> at [~(~A~)]" bricscad operator)
       (format nil "~A: ~A, got ~A." operator autocad given))))

(defun %printed-value (value)
  (if value
      (or (cador-string-value (funcall clautolisp.autolisp-runtime:*autolisp-value-printer* value)) "")
      (if (%bricscad-p) "NIL" "nil")))

(defun %ldata-dictionary (host place operator make)
  "The handle of the dictionary with the values of PLACE, a name, an entity name or an object; when MAKE is true, it is
made if need be. The second value is the name, NIL for an entity."
  (let ((name (cador-string-value place)) (drawing (cador-active-drawing host)))
    (cond
      ((stringp name)
       (let* ((root (entity-handle-id (%ensure-root-dictionary host)))
              (present (clautolisp.drawing:dictionary-member-handle drawing root name))
              (live (and present (safe-find-entity drawing present))))
         (cond
           ((and live (clautolisp.drawing:find-dictionary drawing present)) (values present name))
           ((not make) nil)
           ((%refused-record-name-p name)
            (%report-dictionary operator "a name that a dictionary may not have" "an error" "the value, not kept")
            (unless (%bricscad-p)
              (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
               :invalid-ldata-dictionary "~A: cannot make a dictionary: ~S." operator name))
            nil)
           (t
            (when live
              (%report-dictionary operator "a name that is taken by another object" "the value, not kept"
                                  "a dictionary in place of the object")
              (unless (%bricscad-p) (return-from %ldata-dictionary nil))
              (setf (clautolisp.drawing:entity-deleted-status drawing present) t))
            (when present (clautolisp.drawing:dictionary-remove-entry drawing root name))
            (let ((handle (entity-handle-id (clautolisp.drawing:add-entity drawing (%dictionary-dxf) :object-p t))))
              (clautolisp.drawing:dictionary-add-entry drawing root name handle)
              (values handle name))))))
      ((typep place 'clautolisp.autolisp-runtime:autolisp-ename)
       (let* ((handle (ename->handle place operator host))
              (entity (safe-find-entity drawing handle)))
         (cond ((and entity make) (%ensure-entity-dictionary host entity))
               (entity (%entity-extension-dictionary host entity))
               (t (%ldata-of-object host (%handle->vla host handle) operator make)))))
      ((typep place 'clautolisp.autolisp-runtime:autolisp-vla-object)
       (%ldata-of-object host place operator make))
      (t (%ldata-refusal operator (%printed-value place) "an entity or an object is wanted" (%printed-value place))))))

(defun %ldata-of-object (host vla operator make)
  "The handle of the extension dictionary of the object VLA."
  (let ((object (and vla (resolve-vla-object host vla operator))))
    (cond ((not (and object (%object-handle host object)))
           (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
            :invalid-ldata-dictionary "~A: the object has no extension dictionary." operator))
          (make (let ((dictionary (%get-extension-dictionary host object)))
                  (%object-handle host (resolve-vla-object host dictionary operator))))
          (t (%object-extension-dictionary host object)))))

(defun %ldata-key (key operator)
  "The text of KEY: a string, or a symbol, which BricsCAD refuses."
  (let ((text (cador-string-value key)))
    (cond ((stringp text) text)
          ((and key (typep key 'clautolisp.autolisp-runtime:autolisp-symbol))
           (%report-dictionary operator "a symbol as key" "its name" "an error")
           (if (%bricscad-p)
               (%ldata-refusal operator nil nil (%printed-value key))
               (clautolisp.autolisp-runtime:autolisp-symbol-name key)))
          (t (%ldata-refusal operator (%printed-value key) "a string is wanted as key" (%printed-value key))))))

(defun %ldata-object-p (entity)
  (and entity (equalp "VLO-VL" (%group (entity-handle-data entity) 0 nil))))

(defun %ldata-entries (host dictionary)
  "The (KEY . ENTITY) of the values in DICTIONARY, a handle or NIL: in the order in which they were made on BricsCAD,
from the last key to the first on AutoCAD."
  (let* ((drawing (cador-active-drawing host))
         (entries (and dictionary
                       (loop for (key . handle) in (clautolisp.drawing:dictionary-entries-as-made drawing dictionary)
                             for entity = (safe-find-entity drawing handle)
                             when (%ldata-object-p entity) collect (cons key entity)))))
    (if (%bricscad-p) entries (reverse (stable-sort entries #'string-lessp :key #'car)))))

;;; --- The text of a value -------------------------------------------------------------

(defun %ldata-groups (host value)
  "(values GROUPS WHOLE): the groups after 90 that hold VALUE; WHOLE is NIL when a part of it has no text."
  (let ((reals '()) (objects '()) (shared '()) (bricscad (%bricscad-p)))
    (labels ((place (kind item)
               ;; the number of ITEM, (CODE . DATUM)
               (if bricscad
                   (flet ((put (list) (values (append list (list item)) (length list))))
                     (multiple-value-bind (list number) (put (if (eql 40 (car item)) reals objects))
                       (if (eql 40 (car item)) (setf reals list) (setf objects list))
                       number))
                   (let ((mark (cons kind item)))
                     (or (position mark shared :test #'equal)
                         (progn (setf shared (append shared (list mark))) (1- (length shared)))))))
             (stand-in (name number)
               (cons (clautolisp.autolisp-runtime:intern-autolisp-symbol name) number))
             (text-of (value)
               (cond
                 ((consp value) (cons (text-of (car value)) (text-of (cdr value))))
                 ((floatp value) (stand-in "&VLO-R" (place :real (cons 40 value))))
                 ((typep value 'clautolisp.autolisp-runtime:autolisp-ename)
                  (stand-in "&VLO-E" (place :name (cons 340 (ename->handle value 'vlax-ldata-put host)))))
                 ((typep value 'clautolisp.autolisp-runtime:autolisp-vla-object)
                  (let ((handle (ignore-errors (%object-handle host (resolve-vla-object host value 'vlax-ldata-put)))))
                    (if handle
                        (stand-in "&VLO-A" (place :object (cons 340 handle)))
                        (return-from %ldata-groups (values (list (cons 91 0)) nil)))))
                 ((or (null value) (integerp value)
                      (typep value 'clautolisp.autolisp-runtime:autolisp-string)
                      (typep value 'clautolisp.autolisp-runtime:autolisp-symbol))
                  value)
                 (t (return-from %ldata-groups (values (list (cons 91 0)) nil))))))
      (let ((text (%printed-value (text-of value)))
            (items (if bricscad (append reals objects) (mapcar #'cdr shared))))
        (values (append (list (cons 91 (length text)) (cons 92 (length items))) items (list (cons 300 text)))
                t)))))

(defun %ldata-value (host entity default)
  "The value that the object ENTITY holds, DEFAULT when it has none."
  (let* ((data (entity-handle-data entity))
         (items (loop for pair in (rest (member '(100 . "vlo_VL") data :test #'equalp))
                      when (and (consp pair) (member (car pair) '(40 340))) collect pair))
         (text (format nil "~{~A~}" (loop for pair in data
                                          when (and (consp pair) (eql 300 (car pair)))
                                            collect (or (cador-string-value (cdr pair)) ""))))
         (form (and (string/= text "")
                    (handler-case (clautolisp.autolisp-runtime:autolisp-read-from-string text :extended-string-escapes-p t)
                      (error () (return-from %ldata-value nil)))))
         (apart nil))
    (labels ((stand-in (value)
               ;; the kind that VALUE, a pair, stands for
               (and (typep (car value) 'clautolisp.autolisp-runtime:autolisp-symbol)
                    (integerp (cdr value))
                    (cdr (assoc (clautolisp.autolisp-runtime:autolisp-symbol-name (car value))
                                '(("&VLO-R" . 40) ("&VLO-E" . 340) ("&VLO-A" . 341)) :test #'string-equal))))
             (firsts (value)
               ;; the kinds of group with a stand-in of the number 0
               (cond ((atom value) '())
                     ((stand-in value) (and (eql 0 (cdr value)) (list (min 340 (stand-in value)))))
                     (t (union (firsts (car value)) (firsts (cdr value))))))
             (whole (value)
               (cond
                 ((atom value) value)
                 ((stand-in value)
                  (let* ((kind (stand-in value)) (code (min 340 kind))
                         (item (and (<= 0 (cdr value))
                                    (nth (cdr value) (if apart (remove code items :key #'car :test-not #'eql) items)))))
                    (cond ((null item) nil)
                          ((eql 40 code) (coerce (cdr item) 'double-float))
                          ((eql 340 kind) (handle->ename host (cdr item)))
                          (t (%handle->vla host (cdr item))))))
                 (t (cons (whole (car value)) (whole (cdr value)))))))
      (multiple-value-bind (kept there) (gethash (entity-handle-id entity) (cador-ldata-store host))
        (cond (there kept)
              ((string= text "") default)
              (t (setf apart (rest (firsts form)))
                 (whole form)))))))

;;; --- The functions -------------------------------------------------------------------

(defmethod host-vlax-ldata-put ((host cador) dictionary key value private)
  (declare (ignore private))
  (let* ((operator "VLAX-LDATA-PUT")
         (key (%ldata-key key operator))
         (drawing (cador-active-drawing host))
         (keptp (cond ((string= key "") nil)
                      ((%refused-record-name-p key)
                       (%report-dictionary operator "a key that a dictionary may not have" "the value, not kept" "the value, kept")
                       (%bricscad-p))
                      (t t)))
         (place (%ldata-dictionary host dictionary operator t)))
    (when (and place keptp)
      (multiple-value-bind (groups wholep) (%ldata-groups host value)
        (let* ((present (clautolisp.drawing:dictionary-member-handle drawing place key))
               (entity (and present (safe-find-entity drawing present)))
               (body (list* (cons 100 "vlo_VL") (cons 90 -64512) groups)))
          (cond
            ((and (%ldata-object-p entity) (%bricscad-p))
             (setf (entity-handle-data entity)
                   (append (ldiff (entity-handle-data entity)
                                  (member '(100 . "vlo_VL") (entity-handle-data entity) :test #'equalp))
                           body))
             (%note-entity-modified entity))
            (t
             (when present
               (when entity (setf (clautolisp.drawing:entity-deleted-status drawing present) t))
               (clautolisp.drawing:dictionary-remove-entry drawing place key))
             (setf entity (clautolisp.drawing:add-entity drawing (list* (cons 0 "VLO-VL") (cons 330 place) body)
                                                         :object-p t))
             (clautolisp.drawing:dictionary-add-entry drawing place key (entity-handle-id entity))))
          (if wholep
              (remhash (entity-handle-id entity) (cador-ldata-store host))
              (setf (gethash (entity-handle-id entity) (cador-ldata-store host)) value)))))
    value))

(defmethod host-vlax-ldata-get ((host cador) dictionary key default private)
  (declare (ignore private))
  (let* ((operator "VLAX-LDATA-GET")
         (key (%ldata-key key operator))
         (entry (assoc key (%ldata-entries host (%ldata-dictionary host dictionary operator nil)) :test #'string-equal)))
    (if entry (%ldata-value host (cdr entry) default) default)))

(defmethod host-vlax-ldata-delete ((host cador) dictionary key private)
  (declare (ignore private))
  (let* ((operator "VLAX-LDATA-DELETE")
         (key (%ldata-key key operator))
         (drawing (cador-active-drawing host)))
    (multiple-value-bind (place name) (%ldata-dictionary host dictionary operator nil)
      (let ((entry (assoc key (%ldata-entries host place) :test #'string-equal)))
        (when entry
          (clautolisp.drawing:dictionary-remove-entry drawing place key)
          (setf (clautolisp.drawing:entity-deleted-status drawing (entity-handle-id (cdr entry))) t)
          (remhash (entity-handle-id (cdr entry)) (cador-ldata-store host))
          ;; BricsCAD erases the dictionary of a name with its last value
          (when (and name (%bricscad-p) (null (%dictionary-entries host place)))
            (%erase-dictionary-object host place))
          t)))))

(defmethod host-vlax-ldata-list ((host cador) dictionary private)
  (declare (ignore private))
  (loop for (key . entity) in (%ldata-entries host (%ldata-dictionary host dictionary "VLAX-LDATA-LIST" nil))
        collect (cons key (%ldata-value host entity nil))))
