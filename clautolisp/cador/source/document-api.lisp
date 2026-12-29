(in-package #:clautolisp.cador)

;;;; Session and document management (HAL D1 Group 1) — cador-2 slice 1.
;;;;
;;;; The host now holds a SET of open documents, each carrying its own
;;;; CLAUTOLISP.DRAWING:DRAWING database, and a pointer (ACTIVE-DRAWING /
;;;; ACTIVE-DOCUMENT-KEY) to the current one. Every existing entity / table /
;;;; sysvar operation still goes through ACTIVE-DRAWING (the delegation shims
;;;; in model.lisp), so single-document behaviour is byte-for-byte unchanged:
;;;; a fresh cador has exactly one document, always current.
;;;;
;;;; What this slice adds is the registry and the D1 Group-1 generics to
;;;; open / close / enumerate / switch documents. It deliberately does NOT
;;;; yet migrate the per-document *session* state (picksets, ldata, iterators)
;;;; nor make cross-document handle dereference signal (C5): those, and the
;;;; runtime document-namespace <-> host-document link and the cooperative
;;;; scheduler, are the next increments (see cador-2-multidocument-runtime).
;;;; Handle identity is already per-drawing: ENAME-CACHE-DRAWING clears the
;;;; ename cache when ACTIVE-DRAWING changes, so a handle interned in one
;;;; document never aliases an entity in another; an entget of an unknown
;;;; handle in the current drawing returns nil, as it does today.

(defun %cador-fresh-document-key (host base)
  "A document KEY (string) derived from BASE, unique within HOST's DOCUMENTS.
Collisions get a <N> suffix so opening two \"Drawing.dwg\" yields distinct
keys."
  (let ((base (if (and (stringp base) (plusp (length base))) base "Drawing.dwg")))
    (if (assoc base (cador-documents host) :test #'string=)
        (loop :for i :from 2
              :for k := (format nil "~A<~D>" base i)
              :unless (assoc k (cador-documents host) :test #'string=)
                :return k)
        base)))

(defun %cador-next-drawing-name (host)
  "The next untitled drawing name, numbered for the session as AutoCAD does:
Drawing2.dwg, Drawing3.dwg ... (Drawing1.dwg is the startup drawing)."
  (format nil "Drawing~D.dwg" (incf (cador-untitled-counter host))))

(defmethod initialize-instance :after ((host cador) &key)
  "Seed the document registry with the initial ACTIVE-DRAWING as the first,
current document, so DOCUMENTS is never empty and HOST-CURRENT-DOCUMENT has an
answer from the start."
  (let* ((drawing (cador-active-drawing host))
         (key (%cador-fresh-document-key host (drawing-name drawing))))
    (setf (cador-documents host) (list (cons key drawing))
          (cador-active-document-key host) key)))

(defvar *drawing-has-dimension-styles-p* nil
  "True while a drawing that has dimension styles is made ready: it is given no other, for a file may have no
Standard.")

(setf clautolisp.drawing:*read-as-autocad-p* (lambda () (eq :autocad (funcall '%current-product))))

(defun %put-code-page (drawing active)
  "Give DRAWING, opened or made while ACTIVE is current, its own DWGCODEPAGE: the page of its file, as BricsCAD V27 keeps
it, while AutoCAD 2022 takes the one of the system (probe-code-pages, 2026-12-26)."
  (let* ((variables (clautolisp.drawing:drawing-header-variables drawing))
         (cell (gethash "DWGCODEPAGE" variables))
         (page (clautolisp.drawing:drawing-codepage drawing)))
    (when (and (eq :autocad (funcall '%current-product)) (plusp (length page)))
      (setf page "ANSI_1252" (clautolisp.drawing:drawing-codepage drawing) page))
    (when cell
      (let ((own (copy-structure cell)))
        (cond ((plusp (length page)) (setf (sysvar-cell-value own) page))
              ;; a new drawing takes nothing from a file opened before it
              ((and active (not (eq active drawing)) (plusp (length (clautolisp.drawing:drawing-codepage active))))
               (setf (sysvar-cell-value own) "ANSI_1252")))
        (setf (gethash "DWGCODEPAGE" variables) own)))))

(defun cador-prepare-document-drawing (host drawing)
  "Make DRAWING ready to be an open document of HOST, as the startup drawing
is (MAKE-CADOR): the default symbol tables where it has none, a full header
-- the catalogue with the template / locale values -- for the variables SAVED
IN THE DRAWING, with a file's own header values kept on top; and, for every
other variable (registry / preference / session: the application's), the
SAME cell as the current document's, so a SETVAR of OSMODE is seen by every
drawing (D2 §I.6). A drawing made by NEW used to have an empty header: every
GETVAR answered nil there. Returns DRAWING."
  (let ((file-cells (make-hash-table :test #'equalp))
        (shared (cador-sysvars host))
        (active (cador-active-drawing host))
        (*drawing-has-dimension-styles-p*
          (let ((styles (gethash :dimstyle (clautolisp.drawing:drawing-tables drawing))))
            (and styles (plusp (hash-table-count styles))))))
    (maphash (lambda (name cell) (setf (gethash name file-cells) cell))
             (clautolisp.drawing:drawing-header-variables drawing))
    (unwind-protect
         (progn
           (setf (cador-active-drawing host) drawing)
           (populate-default-tables host)
           (populate-default-sysvars host)
           (maphash (lambda (name cell)
                      (when (drawing-saved-sysvar-p name)
                        (let ((fresh (gethash name (cador-sysvars host))))
                          (if fresh
                              (setf (sysvar-cell-value fresh) (sysvar-cell-value cell))
                              (setf (gethash name (cador-sysvars host)) cell)))))
                    file-cells)
           ;; the current one, when the file does not say which
           (let ((styles (gethash :dimstyle (cador-tables host))) (cell (gethash "DIMSTYLE" (cador-sysvars host))))
             (when (and cell *drawing-has-dimension-styles-p* (not (gethash (sysvar-cell-value cell) styles)))
               (ensure-default-table-record host :dimstyle (sysvar-cell-value cell))))
           (funcall 'cador-load-active-vport host)
           (funcall '%load-sheet-ucs host file-cells)
           (funcall '%load-dictionary-variables host drawing)
           (funcall '%name-underlays drawing))
      (setf (cador-active-drawing host) active))
    (unless (eq shared (clautolisp.drawing:drawing-header-variables drawing))
      (maphash (lambda (name cell)
                 (unless (drawing-saved-sysvar-p name)
                   (setf (gethash name (clautolisp.drawing:drawing-header-variables drawing))
                         cell)))
               shared))
    (%put-code-page drawing active)
    ;; Preparing is not modifying.
    (setf (clautolisp.drawing:drawing-dbmod drawing) 0)
    drawing))

(defun %ensure-default-objects (host drawing)
  "Give DRAWING, open in HOST but maybe not the active one, its root dictionary, and that
of its variables their values."
  (let ((active (cador-active-drawing host))
        (cell (%cador-extension-dictionary-cell host)))
    (unwind-protect
         (progn (setf (cador-active-drawing host) drawing)
                (funcall '%ensure-root-dictionary host)
                (funcall '%store-dictionary-variables host drawing))
      (unless (eq active drawing)
        (setf (cador-active-drawing host) active)
        (setf (%cador-extension-dictionary-cell host) cell)))))

(defun cador-save-drawing (host drawing path &key format version)
  "Write DRAWING to PATH -- FORMAT / VERSION, then the drawing's own, the
path's extension, and as a last resort the dialect's default (SAVEFORMAT /
CLAUTOLISPDEFAULTDRAWINGFORMAT) -- and name it after the file, as AutoCAD's
DWGNAME then reports. Clears DBMOD (WRITE-DRAWING). Returns PATH."
  ;; the name of a drawing's file asks for a drawing, whatever file DRAWING was in before: a DXF text in a .dwg can't be opened
  (when (and (null format)
             (eq :dwg (clautolisp.drawing:probe-drawing-format path))
             (clautolisp.drawing:find-drawing-codec :dwg))
    (setf format :dwg))
  (let ((changed-p (plusp (clautolisp.drawing:drawing-dbmod drawing))))
    ;; the viewport sysvars go into the VPORT *Active record, as both CADs
    ;; write them (viewports.lisp)
    (when (eq drawing (cador-active-drawing host))
      (funcall '%store-ucss host)
      (funcall 'cador-sync-active-vport host))
    ;; and a file has the objects that every drawing has
    (%ensure-default-objects host drawing)
    (funcall '%put-extents host drawing changed-p))
  (multiple-value-bind (container default-version) (cador-default-drawing-format
                                               host :quietly (or format (clautolisp.drawing:drawing-format drawing)
                                                                 (clautolisp.drawing:probe-drawing-format path)))
    (let ((clautolisp.drawing:*default-drawing-format* container)
          (clautolisp.drawing:*default-drawing-version* default-version))
      (funcall '%call-with-save-events
               host drawing path
               (lambda ()
                 (funcall '%call-without-loaded-contents
                          host drawing
                          (lambda ()
                            ;; a block that -BEDIT opened is not in the place of the drawing in the file
                            (funcall '%call-outside-block-editor host drawing
                                     (lambda ()
                                       (clautolisp.drawing:write-drawing drawing path
                                                                         :format format :version version)))))))))
  (setf (clautolisp.drawing:drawing-name drawing) (file-namestring path))
  path)

(defun cador-close-document (host key &key save file)
  "Close open document KEY -- after saving it when SAVE (to FILE, or its own
file) -- making the next open drawing current and dropping the document's
LISP namespace; a session keeps a drawing, so the last one is replaced by a
fresh untitled one. Returns KEY."
  (let ((drawing (cdr (assoc key (cador-documents host) :test #'equal))))
    (when (and drawing save)
      (let ((path (or file (let ((p (clautolisp.drawing:drawing-path drawing)))
                             (and p (namestring p))))))
        (when path (cador-save-drawing host drawing path))))
    (when drawing
      (when (null (cdr (cador-documents host)))
        (host-open-document host))
      (host-close-document host key)
      (remhash key (cador-document-com-ids host))
      (remhash key (cador-document-sessions host))
      (clautolisp.autolisp-host:note-host-document-closed host key)
      (when (fboundp '%notify-ui) (funcall '%notify-ui host :document-closed key)))
    key))

(defmethod host-open-document ((host cador) &optional name)
  "Open a new empty drawing named NAME (default \"Drawing.dwg\"), register it,
and return its KEY. Does not change the current document."
  (let* ((dname (or name (%cador-next-drawing-name host)))
         (key (%cador-fresh-document-key host dname))
         ;; Empty unless CLAUTOLISPNEWDRAWINGTEMPLATE names a readable drawing
         ;; (pjb, 2026-09-26: the template is a sysvar, not a built-in change of
         ;; what `new document' means). CADOR-MAKE-NEW-DRAWING is the single
         ;; place that choice is made.
         (drawing (cador-prepare-document-drawing
                   host (cador-make-new-drawing host :name dname))))
    (setf (cador-documents host)
          (append (cador-documents host) (list (cons key drawing))))
    key))

(defmethod host-open-startup-drawing ((host cador) path)
  "Read the drawing at PATH (DXF or DWG, sniffed) and make it the only open
document, current, in place of the untitled startup drawing: what a vendor
does with the drawing named on its command line. Signals when PATH cannot be
read. Returns the document KEY (the file's name)."
  (unless (probe-file path)
    (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
     :file-not-found "no drawing file ~A." path))
  (let ((drawing (clautolisp.drawing:read-drawing path))
        (key (file-namestring path)))
    (cador-prepare-document-drawing host drawing)
    (funcall '%load-references-of host drawing)
    (setf (cador-documents host) (list (cons key drawing))
          (cador-active-drawing host) drawing
          (cador-active-document-key host) key)
    key))

(defmethod host-open-document-from-file ((host cador) path &key format read-only)
  "Read the drawing at PATH into a new open document -- prepared as every
document is (default tables, full header) -- and return its KEY, the file's
name made unique; the current document does not change. READ-ONLY marks it
read-only. An unreadable file signals BACKEND-ERROR."
  (let* ((drawing (handler-case (clautolisp.drawing:read-drawing path :format format)
                    (error (condition)
                      (clautolisp.autolisp-host:signal-backend-error
                       host 'open-document-from-file condition))))
         (key (%cador-fresh-document-key host (file-namestring path))))
    (cador-prepare-document-drawing host drawing)
    (funcall '%load-references-of host drawing)
    (setf (cador-documents host)
          (append (cador-documents host) (list (cons key drawing))))
    (when read-only
      (setf (doc-session-read-only (cador-document-session host key)) t))
    (when (fboundp '%notify-ui) (funcall '%notify-ui host :document-opened key))
    key))

(defmethod host-document-of ((host cador) handle)
  "The KEY of the open document HANDLE belongs to: an entity name's drawing,
a COM object's document; NIL otherwise (or when that document is closed)."
  (typecase handle
    (clautolisp.autolisp-runtime:autolisp-ename
     (let ((drawing (clautolisp.autolisp-runtime:autolisp-ename-document handle)))
       (and drawing (car (rassoc drawing (cador-documents host))))))
    (cador-com-object
     (let ((key (cador-com-object-document-key handle)))
       (and key (assoc key (cador-documents host) :test #'string=) key)))
    (clautolisp.autolisp-runtime:autolisp-vla-object
     (let ((object (gethash (clautolisp.autolisp-runtime:autolisp-vla-object-value handle)
                            (cador-com-objects host))))
       (and object (host-document-of host object))))
    (t nil)))

(defmethod host-lock-document ((host cador) key)
  "Take document KEY's lock (they nest); the token is (KEY . DEPTH)."
  (unless (assoc key (cador-documents host) :test #'equal)
    (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
     :no-such-document "cador has no open document with key ~S." key))
  (cons key (incf (doc-session-lock-count (cador-document-session host key)))))

(defmethod host-unlock-document ((host cador) key token)
  (declare (ignore token))
  (let ((session (cador-document-session host key)))
    (if (plusp (doc-session-lock-count session))
        (progn (decf (doc-session-lock-count session)) t)
        (clautolisp.autolisp-host:signal-backend-error
         host 'unlock-document
         (format nil "the lock of document ~A is not held (unbalanced unlock)" key)))))

(defun cador-document-locked-p (host key)
  (plusp (doc-session-lock-count (cador-document-session host key))))

(defun %application-context-p ()
  "True when no AutoLISP evaluation is in progress: the caller is Lisp code
driving the host (a tool, a UI), the products' application context. AutoLISP
itself runs in document context and has no lock to take."
  (null (clautolisp.autolisp-runtime:current-autolisp-call-stack)))

(defun %check-document-lock (host key)
  "The checked no-op of D1 §10: modifying document KEY, which is not the
current one, from application context without holding its lock signals
:DOCUMENT-NOT-LOCKED."
  (when (and (%application-context-p) (not (cador-document-locked-p host key)))
    (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
     :document-not-locked
     "Document ~A is not the current one and its lock is not held: take it with HOST-LOCK-DOCUMENT before modifying it."
     key)))

(defmethod host-sysvar-scope ((host cador) name)
  "The scope tier of NAME: its cell's, else the inventory's."
  (let ((cell (ignore-errors (cador-sysvar host name))))
    (or (and cell (sysvar-cell-scope cell))
        (sysvar-scope-tier name))))

(defmethod host-activate-document ((host cador) key)
  "Make KEY the current document: point ACTIVE-DRAWING at its drawing. Signals
:no-such-document if KEY is not open."
  (let ((cell (assoc key (cador-documents host) :test #'string=)))
    (unless cell
      (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
       :no-such-document "cador has no open document with key ~S." key))
    (setf (cador-active-drawing host) (cdr cell)
          (cador-active-document-key host) key)
    ;; A UI over cador (cadtui) mirrors which drawing is current.
    (when (and (boundp '*cador-command-ui-hook*) (symbol-value '*cador-command-ui-hook*))
      (funcall (symbol-value '*cador-command-ui-hook*) host :document-activated key))
    key))

(defmethod host-current-document ((host cador))
  "The KEY of the current document."
  (cador-active-document-key host))

(defmethod host-document-list ((host cador))
  "The open document KEYs, in the order they were opened."
  (mapcar #'car (cador-documents host)))

(defmethod host-close-document ((host cador) key &key save file)
  "Close the document KEY. Returns T when a document was closed, NIL when KEY
was unknown. Refuses (signals :cannot-close-last-document) to close the only
open document — a cador must always have a current drawing. Closing the
current document activates the first remaining one."
  ;; SAVE (D1 §3): write the drawing first -- to FILE, or its own file.
  (when save
    (let* ((drawing (cdr (assoc key (cador-documents host) :test #'string=)))
           (path (and drawing
                      (or file (let ((p (clautolisp.drawing:drawing-path drawing)))
                                 (and p (namestring p)))))))
      (when path (cador-save-drawing host drawing path))))
  (let ((cell (assoc key (cador-documents host) :test #'string=)))
    (cond
      ((null cell) nil)
      ((null (cdr (cador-documents host)))
       (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
        :cannot-close-last-document
        "cador refuses to close the only open document ~S." key))
      (t
       ;; command-log.lisp: a closed document's log is closed with it.
       (when (fboundp 'cador-close-command-log)
         (funcall 'cador-close-command-log host key))
       (let ((was-current (string= key (or (cador-active-document-key host) ""))))
         (setf (cador-documents host) (remove cell (cador-documents host)))
         (when was-current
           (host-activate-document host (car (first (cador-documents host))))))
       t))))
