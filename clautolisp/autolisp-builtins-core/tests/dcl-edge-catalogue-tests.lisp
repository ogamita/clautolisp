(in-package #:clautolisp.autolisp-builtins-core.tests)

(in-suite autolisp-builtins-core-suite)

;;;; deferred-error-catalogue-system, the DCL rows (cases 473-485 of the
;;;; error-processing catalogue, AutoCAD 2022 / BricsCAD V25 / V26,
;;;; 2026-11-03; the in-dialog rows measured on BricsCAD V25 and V27 fr_FR,
;;;; 2026-12-13): with no active dialog every tile function answers nil
;;;; (done_dialog the point (0 0), get_attr ""), and so does one naming a
;;;; key the dialog has no tile for. The same under every dialect: the
;;;; products agree. Uses %EDGE-RUN (numeric-edge-catalogue-tests.lisp).

(defparameter +dcl-edge-dialects+ '(:strict :autocad-2022 :bricscad-v25 :bricscad-v27))

(defmacro with-fresh-dcl-state (() &body body)
  "Run BODY with no DCL source loaded and no dialog active."
  `(let ((clautolisp.autolisp-dcl::*loaded-sources* (make-hash-table :test #'eql))
         (clautolisp.autolisp-dcl::*active-dialogs* (make-hash-table :test #'eql))
         (clautolisp.autolisp-dcl::*current-dialog-id* nil)
         (clautolisp.autolisp-dcl::*current-list-operation* nil)
         (clautolisp.autolisp-dcl::*current-image-operation* nil))
     ,@body))

(defun %dcl-edge (dialect source)
  (with-fresh-dcl-state ()
    (let ((value (let ((*standard-output* (make-broadcast-stream)))
                   (%edge-run dialect source))))
      (if (typep value 'clautolisp.autolisp-runtime:autolisp-string)
          (clautolisp.autolisp-runtime:autolisp-string-value value)
          value))))

(test dcl-tile-functions-answer-nil-with-no-active-dialog
  (dolist (dialect +dcl-edge-dialects+)
    (dolist (source '("(set_tile \"x\" \"y\")" "(set_tile 1 \"y\")"
                      "(get_tile \"x\")" "(get_tile 1)"
                      "(start_list \"x\")" "(start_list 1)"
                      "(add_list \"x\")" "(end_list)"
                      "(mode_tile \"x\" 1)" "(mode_tile \"x\" \"a\")"
                      "(action_tile \"x\" \"(princ)\")"
                      "(client_data_tile \"x\" \"d\")"
                      "(start_image \"x\")" "(end_image)"
                      "(unload_dialog 99999)" "(term_dialog)"
                      "(new_dialog \"pcat_nope\" 1)" "(new_dialog \"pcat_nope\" 99999)"))
      (is (null (%dcl-edge dialect source)) "~S ~A: ~S" dialect source
          (%dcl-edge dialect source)))
    (is (equal '(0 0) (%dcl-edge dialect "(done_dialog)")) "~S done_dialog" dialect)
    (is (equal '(0 0) (%dcl-edge dialect "(done_dialog 5)")) "~S done_dialog 5" dialect)
    (is (equal "" (%dcl-edge dialect "(get_attr \"x\" \"y\")")) "~S get_attr" dialect)
    (is (eql 0 (%dcl-edge dialect "(dimx_tile \"x\")")) "~S dimx_tile" dialect)))

(test dcl-tile-functions-inside-a-dialog
  "Between new_dialog and start_dialog (no start_dialog: nothing is shown)."
  (let* ((dir (uiop:ensure-directory-pathname
               (merge-pathnames (format nil "clautolisp-dcl-edge-~36R/" (random (expt 36 8)))
                                (uiop:temporary-directory))))
         (dcl (merge-pathnames "dcp.dcl" dir)))
    (ensure-directories-exist dir)
    (unwind-protect
         (progn
           (with-open-file (out dcl :direction :output :if-exists :supersede
                                    :external-format :utf-8)
             (write-line "dcp : dialog { label = \"P\"; : edit_box { key = \"e\"; label = \"E\"; value = \"v0\"; edit_width = 7; } : list_box { key = \"l\"; } ok_only; }" out))
           (dolist (dialect +dcl-edge-dialects+)
             (flet ((in-dialog (expression)
                      (%dcl-edge dialect
                                 (format nil "(progn (setq id (load_dialog ~S)) (new_dialog \"dcp\" id) ~A)"
                                         (namestring dcl) expression))))
               (is (null (%dcl-edge dialect (format nil "(progn (setq id (load_dialog ~S)) (new_dialog \"nosuch\" id))"
                                                     (namestring dcl))))
                   "~S new_dialog of an unknown dialog" dialect)
               (is (eq t (let ((v (%dcl-edge dialect (format nil "(progn (setq id (load_dialog ~S)) (new_dialog \"dcp\" id))"
                                                              (namestring dcl)))))
                           (and v (not (consp v)))))
                   "~S new_dialog" dialect)
               (is (equal "v0" (in-dialog "(get_tile \"e\")")) "~S get_tile" dialect)
               (is (null (in-dialog "(get_tile \"nokey\")")) "~S get_tile nokey" dialect)
               (is (null (in-dialog "(set_tile \"nokey\" \"z\")")) "~S set_tile nokey" dialect)
               (is (equal "v1" (in-dialog "(set_tile \"e\" \"v1\")")) "~S set_tile" dialect)
               (is (equal "E" (in-dialog "(get_attr \"e\" \"label\")")) "~S get_attr label" dialect)
               (is (equal "v0" (in-dialog "(progn (set_tile \"e\" \"v1\") (get_attr \"e\" \"value\"))"))
                   "~S get_attr value is the source's" dialect)
               (is (equal "7" (in-dialog "(get_attr \"e\" \"edit_width\")")) "~S get_attr number" dialect)
               (is (equal "" (in-dialog "(get_attr \"e\" \"nosuch\")")) "~S get_attr nosuch" dialect)
               (is (equal "" (in-dialog "(get_attr \"nokey\" \"label\")")) "~S get_attr nokey" dialect)
               (is (null (in-dialog "(add_list \"a\")")) "~S add_list outside a batch" dialect)
               (is (equal "l" (in-dialog "(start_list \"l\")")) "~S start_list" dialect)
               (is (equal "a" (in-dialog "(progn (start_list \"l\") (add_list \"a\"))")) "~S add_list" dialect)
               (is (null (in-dialog "(start_list \"nokey\")")) "~S start_list nokey" dialect)
               (is (null (in-dialog "(mode_tile \"e\" 1)")) "~S mode_tile" dialect)
               (is (eq t (let ((v (in-dialog "(action_tile \"e\" \"(princ)\")")))
                           (and v (not (consp v)))))
                   "~S action_tile" dialect)
               (is (null (%dcl-edge dialect (format nil "(progn (setq id (load_dialog ~S)) (unload_dialog id) (new_dialog \"dcp\" id))"
                                                     (namestring dcl))))
                   "~S new_dialog after unload_dialog" dialect))))
      (ignore-errors (delete-file dcl))
      (ignore-errors (uiop:delete-empty-directory dir)))))
