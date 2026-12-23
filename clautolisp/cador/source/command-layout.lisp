(in-package #:clautolisp.cador)

;;;; LAYOUT / -LAYOUT -- the paper-space layout table commands.
;;;;
;;;; deferred-cadgui-layouts-plotting item 2, on the live layout table (model.lisp
;;;; %layout-records and the document-session LAYOUTS slot). LAYOUT manages the table and
;;;; the paper-space block records together, one option per invocation:
;;;;   ?                    list the layouts (via (layoutlist); no console surface here)
;;;;   New <name>           add a paper layout (a fresh *Paper_Space<n> block + a record)
;;;;   Set <name>           make a layout current (CTAB)
;;;;   Rename <old> <new>   rename a layout (not Model, not onto an existing name)
;;;;   Delete <name>        remove a layout (not Model) and its paper-space block
;;;;
;;;; Deferred (see the issue): Copy, Template / SAveas (file I/O), and the per-layout
;;;; ACAD_LAYOUT dictionary object for a NEW layout (so its BLOCK_RECORD 340 resolves on
;;;; entget). The default Model / Layout1 keep their default-objects.lisp dictionary
;;;; entries; a new layout's 340 is simply absent until that dictionary work lands.

(defun %layout-ensure-table (host)
  "Promote the (possibly default) layout records into the document-session slot so later
mutations persist. Returns the records now in the slot."
  (unless (cador-layouts host)
    (setf (cador-layouts host) (%default-layout-records)))
  (cador-layouts host))

(defun %layout-ctab (host)
  "The current layout name (the CTAB system variable), defaulting to \"Model\"."
  (let ((cell (ignore-errors (cador-sysvar host "CTAB"))))
    (or (and cell (stringp (sysvar-cell-value cell)) (sysvar-cell-value cell))
        "Model")))

(defun %layout-create-paper-block (host block-name)
  "Create an empty paper-space BLOCK record named BLOCK-NAME (a LAYOUT's owner), unless it
already exists."
  (unless (cador-find-table-record host :block-record block-name)
    (let ((drawing (cador-active-drawing host))
          (header (list (cons 0 "BLOCK") (cons 2 block-name) (cons 70 0)
                        (cons 10 (list 0.0d0 0.0d0 0.0d0)))))
      (cador-add-table-record host (make-symbol-table-record
                                    :kind :block-record :name block-name :data header))
      (clautolisp.drawing:add-block drawing block-name header))))

(defun %layout-new (host name)
  "Add a paper layout named NAME: allocate a fresh *Paper_Space<n> block and append a layout
record at the last tab order. Returns NAME, or NIL when NAME is empty or already a layout."
  (when (and (stringp name) (plusp (length name))
             (not (%layout-record-for-name host name)))
    (%layout-ensure-table host)
    (let ((block (%next-paper-space-block-name host))
          (tab (%next-layout-tab-order host)))
      (%layout-create-paper-block host block)
      (setf (cador-layouts host)
            (append (cador-layouts host)
                    (list (list :name name :tab-order tab :block block))))
      name)))

(defun %layout-rename (host old new)
  "Rename layout OLD to NEW. Refuses Model, an empty NEW, or a NEW that already names a
layout. Keeps CTAB in step. Returns NEW or NIL."
  (when (and (stringp new) (plusp (length new))
             (not (string-equal old "Model")))
    (%layout-ensure-table host)
    (let ((record (%layout-record-for-name host old)))
      (when (and record (not (%layout-record-for-name host new)))
        (setf (getf record :name) new)
        (when (string-equal (%layout-ctab host) old) (cador-set-sysvar host "CTAB" new))
        new))))

(defun %layout-delete (host name)
  "Delete layout NAME and its paper-space block. Refuses Model and the unknown. If the
current layout was deleted, CTAB falls back to Model. Returns NAME or NIL."
  (when (and (stringp name) (not (string-equal name "Model")))
    (%layout-ensure-table host)
    (let ((record (%layout-record-for-name host name)))
      (when record
        (let ((block (getf record :block)))
          (setf (cador-layouts host) (remove record (cador-layouts host)))
          (when (and (stringp block) (not (string-equal block "*Model_Space")))
            (cador-remove-table-record host :block-record block)
            (remhash block (clautolisp.drawing:drawing-blocks (cador-active-drawing host))))
          (when (string-equal (%layout-ctab host) name) (cador-set-sysvar host "CTAB" "Model"))
          name)))))

(defun %layout-set (host name)
  "Make layout NAME current (set CTAB). Returns NAME, or NIL when NAME is not a layout."
  (let ((record (%layout-record-for-name host name)))
    (when record
      (cador-set-sysvar host "CTAB" (getf record :name))
      name)))

(defun %cmd-layout (host tokens)
  "LAYOUT / -LAYOUT: manage the drawing's paper-space layouts (the layout table). One option
per invocation: ? / List, New, Set, Rename, Delete; Copy / Template / SAveas are accepted
but deferred (their tokens are consumed). Returns the unconsumed tokens."
  (let ((token (first tokens)))
    (cond
      ((null tokens))
      ((%command-option-p token "?" "l" "list")
       (pop tokens))
      ((%command-option-p token "n" "new")
       (pop tokens)
       (when (%plain-string-token (first tokens)) (%layout-new host (pop tokens))))
      ((%command-option-p token "s" "set")
       (pop tokens)
       (when (%plain-string-token (first tokens)) (%layout-set host (pop tokens))))
      ((%command-option-p token "r" "rename")
       (pop tokens)
       (let ((old (and (%plain-string-token (first tokens)) (pop tokens)))
             (new (and (%plain-string-token (first tokens)) (pop tokens))))
         (when (and old new) (%layout-rename host old new))))
      ((%command-option-p token "d" "delete")
       (pop tokens)
       (when (%plain-string-token (first tokens)) (%layout-delete host (pop tokens))))
      ((%command-option-p token "c" "copy" "t" "template" "sa" "saveas")
       (pop tokens)
       (when (%plain-string-token (first tokens)) (pop tokens))))
    tokens))

(define-cador-command '("LAYOUT" "-LAYOUT") '%cmd-layout)
