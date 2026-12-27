;;;; command-xopen.lisp -- XOPEN: open an external reference's drawing for editing.
;;;;
;;;; The vendors open the selected xref's drawing in a new window/tab. cador owns
;;;; the documents (a UI layered over it renders a window per document), so the
;;;; faithful core behaviour is to open the referenced file as a new document and
;;;; make it current -- exactly what the OPEN command does (command-file.lisp,
;;;; host-open-document-from-file). Nested-xref selection (AutoCAD's "which to
;;;; open" dialog) is the GUI's; headless, the selected reference opens.

(in-package #:clautolisp.cador)

(defun %xopen-names (host tokens)
  "(values NAMES REMAINING): the loaded-xref block names XOPEN should open, and
the tokens left. A leading token that NAMES a loaded external reference is taken
directly -- a clautolisp convenience for scripting, since the vendors select the
reference graphically; otherwise the selected INSERTs that reference an external
block give their block names (duplicates removed, first kept)."
  (let ((first (first tokens)))
    (if (and (stringp first) (plusp (length first)) (%external-reference-p host first))
        (values (list first) (rest tokens))
        (multiple-value-bind (entities rest) (%command-selection host tokens)
          (values (remove-duplicates
                   (loop for insert in (%of-kind :insert entities)
                         for name = (%group (entity-handle-data insert) 2)
                         when (and (stringp name) (%external-reference-p host name))
                           collect name)
                   :test #'string-equal :from-end t)
                  rest)))))

(defun %cmd-xopen (host tokens)
  "XOPEN: open the drawing(s) referenced by the selected xref(s) as new documents
-- the last opened made current -- as the vendors open a reference in its own
window for editing. Selects xref INSERTs, or takes a loaded reference's name
directly (a clautolisp scripting convenience). A selection with no external
reference, or a reference whose file cannot be found or opened, prints a
'; cador:' notice and opens nothing; never an AutoLISP error (the spec's
implementation-defined no-op channel)."
  (multiple-value-bind (names tokens) (%xopen-names host tokens)
    (if (null names)
        (%command-notice host "XOPEN: no external reference selected")
        (let ((opened nil))
          (dolist (name names)
            (let ((path (%reference-file host (or (%block-header-group host name 1) ""))))
              (cond
                ((null path)
                 (%command-notice host "XOPEN: the drawing of ~A was not found" name))
                (t
                 (let ((key (ignore-errors
                             (host-open-document-from-file host (namestring path)))))
                   (if key
                       (setf opened key)
                       (%command-notice host "XOPEN: ~A could not be opened" name)))))))
          (when opened
            (clautolisp.autolisp-host:request-host-document-activation host opened))))
    tokens))

(define-cador-command "XOPEN" '%cmd-xopen)
