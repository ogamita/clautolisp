(in-package #:clautolisp.cador)

;;;; Default symbol-table records and sysvar cells installed in a
;;;; freshly-constructed cador.
;;;;
;;;; The defaults track the conservative subset called out in the
;;;; implementation roadmap. They are deliberately small: real-world
;;;; AutoCAD has many hundreds of sysvars; we ship the ones that
;;;; published AutoLISP corpora actually consult.

;;; --- Symbol-table defaults --------------------------------------

(defparameter *default-table-records*
  ;; (table-kind . list-of-record-names)
  '((:block-record . ("*Model_Space" "*Paper_Space"))
    (:layer        . ("0"))
    (:ltype        . ("BYBLOCK" "BYLAYER" "Continuous"))
    (:style        . ("Standard"))
    (:dimstyle     . ("Standard"))
    (:vport        . ("*Active"))
    (:ucs          . ())
    (:view         . ())
    (:appid        . ("ACAD"))))

(defun populate-default-tables (host)
  "Pre-populate HOST with the standard empty AutoCAD symbol
tables so tblsearch / tblnext have a sensible baseline."
  (dolist (entry *default-table-records*)
    (destructuring-bind (kind . names) entry
      ;; Make the (possibly empty) table exist.
      (ensure-default-table-record host kind nil)
      (dolist (name names)
        ;; FILL A GAP, never overwrite. A drawing created from the DXF
        ;; template already carries these records WITH their handles and
        ;; subclass markers, and replacing them with the bare pair below
        ;; is what would lose the structure a DWG write needs
        ;; (dwg-round-trip-loses-entities). The bare record remains the
        ;; right thing when nothing supplied one.
        (ensure-default-table-record host kind name))))
  host)

(defparameter *default-record-groups*
  ;; ((KIND NAME) . GROUPS): the groups after (0 . TYPE) (2 . NAME) that
  ;; TBLSEARCH shows for the records of a new drawing.
  ;; Measured 2026-12-09 (layer-zero-record-missing-groups): (tblsearch
  ;; "LAYER" "0") is ((0 . "LAYER") (2 . "0") (70 . 0) (62 . 7) (6 .
  ;; "Continuous")) on AutoCAD 2022, BricsCAD V25 and V26. The others are
  ;; the classic DXF groups of those records (the values a new AutoCAD
  ;; drawing carries), not yet measured through TBLSEARCH.
  '(((:layer "0") (70 . 0) (62 . 7) (6 . "Continuous"))
    ((:ltype "BYBLOCK") (70 . 0) (3 . "") (72 . 65) (73 . 0) (40 . 0.0d0))
    ((:ltype "BYLAYER") (70 . 0) (3 . "") (72 . 65) (73 . 0) (40 . 0.0d0))
    ((:ltype "Continuous") (70 . 0) (3 . "Solid line") (72 . 65) (73 . 0) (40 . 0.0d0))
    ((:style "Standard") (70 . 0) (40 . 0.0d0) (41 . 1.0d0) (50 . 0.0d0) (71 . 0)
     (42 . 0.2d0) (3 . "txt") (4 . ""))
    ((:dimstyle "Standard") (70 . 0))
    ((:vport "*Active") (70 . 0))
    ((:appid "ACAD") (70 . 0)))
  "The groups of the default symbol-table records, beyond their type and name.")

(defun ensure-default-table-record (host kind name)
  "Install the NAME record in HOST's KIND table unless one is there, with
the groups a new drawing's record has (*DEFAULT-RECORD-GROUPS*)."
  (let ((per-kind (or (gethash kind (cador-tables host))
                      (setf (gethash kind (cador-tables host))
                            (make-hash-table :test #'equalp)))))
    (unless (or (null name) (string= name "") (gethash name per-kind))
      (let ((record (make-symbol-table-record
                     :kind kind :name name
                     :data (list* (cons 0 (substitute #\_ #\- (string-upcase (symbol-name kind))))
                                  (cons 2 name)
                                  (copy-tree
                                   (cdr (assoc (list kind name) *default-record-groups*
                                               :test #'equal)))))))
        (clautolisp.drawing:ensure-record-handle (cador-active-drawing host) record)
        (setf (gethash name per-kind) record)))))

;;; --- Sysvar defaults --------------------------------------------

(defparameter *default-sysvars*
  ;; (NAME KIND DEFAULT-VALUE READ-ONLY-P)
  '(("CMDECHO" :integer 1 nil)
    ("CECOLOR" :string  "BYLAYER" nil)
    ("CLAYER"  :string  "0" nil)
    ("ANGBASE" :real    0.0d0 nil)
    ("ANGDIR"  :integer 0 nil)
    ("AUNITS"  :integer 0 nil)
    ("OSMODE"  :integer 0 nil)
    ;; User-extensible scratch slots traditionally available on
    ;; every AutoLISP host. Useful for tests as well.
    ("USERR1" :real 0.0d0 nil) ("USERR2" :real 0.0d0 nil)
    ("USERR3" :real 0.0d0 nil) ("USERR4" :real 0.0d0 nil)
    ("USERR5" :real 0.0d0 nil)
    ("USERI1" :integer 0 nil) ("USERI2" :integer 0 nil)
    ("USERI3" :integer 0 nil) ("USERI4" :integer 0 nil)
    ("USERI5" :integer 0 nil)
    ("USERS1" :string "" nil) ("USERS2" :string "" nil)
    ("USERS3" :string "" nil) ("USERS4" :string "" nil)
    ("USERS5" :string "" nil)
    ;; A handful of read-only conveniences used by typical
    ;; programs; the values are mockup and may diverge from any
    ;; specific real-host build.
    ("DWGNAME" :string "Drawing.dwg" t)
    ("DWGPREFIX" :string "" t)
    ("PLATFORM"  :string "Mock CAD" t)
    ("LISPSYS"   :integer 1 nil)))

;;; --- default drawing write format (container + version) --------
;;;
;;; The file format a drawing is written in when nothing else determines one
;;; (SaveAs to a path whose extension names no known drawing type, or a fresh
;;; drawing never read from disk) has two axes: the CONTAINER (ASCII DXF,
;;; binary DXF, or DWG) and the VERSION (DWG 2018 down to R9). Two system
;;; variables select it, and cador consults whichever suits the active dialect:
;;;
;;;   SAVEFORMAT — a *BricsCAD* system variable (integer 1..30, default 1 =
;;;   DWG 2018), already in the vendor catalogue. AutoCAD has NO counterpart —
;;;   its default save format lives in the Options dialog, not a sysvar — so
;;;   under a BricsCAD dialect SAVEFORMAT is the authoritative knob.
;;;
;;;   CLAUTOLISPDEFAULTDRAWINGFORMAT — a clautolisp extension system variable
;;;   (string, default "DXF"; e.g. "DWG", "DWG-2013", "DXFB-2000"). It is the
;;;   cross-dialect knob (and the only one AutoCAD-emulation runs have, since
;;;   AutoCAD offers no sysvar), seeded from the environment variable of the
;;;   same name. Shared by cador and cadtui.
;;;
;;; A recognised destination extension or a drawing that already knows its own
;;; format still wins over both. The VERSION axis is honoured: the DXF writer
;;; emits the requested $ACADVER (R9..R2018, via *dxf-output-version* /
;;; %dxf-acadver-string in drawing/dxf.lisp), and the DWG writer follows it
;;; through the temp DXF (lossy on rich drawings, as DWG<->DXF conversion is).
;;; See issues/closed/drawing-codec-version-output.issue (done in 2.2.120).

(defparameter +default-drawing-format-sysvar+ "CLAUTOLISPDEFAULTDRAWINGFORMAT"
  "Name of the clautolisp default-drawing-format system / environment
variable.")

(defparameter +saveformat-sysvar+ "SAVEFORMAT"
  "Name of BricsCAD's save-format system variable, honoured under a BricsCAD
dialect.")

;;; The TEMPLATE of a new drawing (pjb, 2026-09-26: "il doit y avoir une sysvar
;;; pour specifier un template non?"). A sysvar is the right shape: a new
;;; document's structure becomes an explicit, per-session, scriptable choice
;;; instead of a silent change to what `new document' means.
;;;
;;;   CLAUTOLISPNEWDRAWINGTEMPLATE — a clautolisp extension system variable
;;;   (string, default ""), seeded from the environment variable of the same
;;;   name, exactly like CLAUTOLISPDEFAULTDRAWINGFORMAT above. Empty means what
;;;   clautolisp has always done: a new document is EMPTY. Set to a .dxf/.dwg
;;;   file and a new document is created from that drawing's structure --
;;;   header, symbol tables, block definitions -- which is what makes a DWG
;;;   saved from a fresh session keep its entities (libredwg needs an owner
;;;   record to resolve; see dwg-round-trip-loses-entities).
;;;
;;;   TEMPLATEPATH — a *BricsCAD* system variable (string, the Templates
;;;   FOLDER), already in the vendor catalogue. A relative
;;;   CLAUTOLISPNEWDRAWINGTEMPLATE is resolved against it, so a script can name
;;;   just `empty.dwt' the way it would in BricsCAD.
;;;
;;; NOT DONE HERE, deliberately: AutoCAD's own knob for this is (from memory)
;;; QNEWTEMPLATE, and it is in NEITHER the specification NOR
;;; system-variables-inventory.sexp, which was generated from help.autodesk.com
;;; 2026. Adding a vendor sysvar to the normative spec on a recollection is
;;; exactly what AGENTS.md forbids; the question is filed for pjb in
;;; deferred-spec-research.issue. If it is confirmed, accepting QNEWTEMPLATE as
;;; a second spelling here is a two-line change.

;;; +NEW-DRAWING-TEMPLATE-SYSVAR+ and +TEMPLATEPATH-SYSVAR+ are defined in
;;; model.lisp, which loads FIRST and needs them for the startup document's
;;; initform. One definition, in the earliest file that needs it, rather than
;;; the same name written twice (AGENTS.md: never scatter name tables).

;;; CLAUTOLISPENCODINGREPLACEMENTOUT -- what a write puts in place of a character
;;; its encoding cannot hold (encoding-replacement-character-option, pjb
;;; 2026-11-04: "an option for replacement-characters, with a
;;; clautolisp-specific sysvar / envvar"). A string: one character, or
;;; "error", "low-byte", "best-fit", "escape"; "" (the default) leaves it to
;;; the -Ereplacement-out globals, then the dialect. Seeded from the environment
;;; variable of the same name; read by the write builtins at each write.

(defun %encoding-replacement-initial-value ()
  "The initial CLAUTOLISPENCODINGREPLACEMENTOUT value: the environment variable
of the same name when it names a policy, otherwise \"\" (a bad value is
dropped here rather than failing every later write)."
  (let* ((env (uiop:getenv clautolisp.autolisp-runtime:+encoding-replacement-sysvar+))
         (text (and env (string-trim '(#\Space #\Tab) env))))
    (if (and text
             (plusp (length text))
             (not (eq :invalid (clautolisp.autolisp-runtime:parse-encoding-replacement text))))
        (if (= 1 (length text)) text (string-downcase text))
        "")))

;;; CLAUTOLISPENCODINGREPLACEMENTIN -- what a read makes of bytes its encoding
;;; cannot decode (-Ereplacement-in, pjb 2026-12-03). A string: one character,
;;; "error" or "low-byte"; "" (the default) leaves it to the -Ereplacement-in
;;; global, then error. Seeded from the environment variable of the same name;
;;; read by LOAD and OPEN at each read.

(defun %encoding-replacement-in-initial-value ()
  "The initial CLAUTOLISPENCODINGREPLACEMENTIN value: the environment variable
of the same name when it names an input policy, otherwise \"\"."
  (let* ((env (uiop:getenv clautolisp.autolisp-runtime:+encoding-replacement-in-sysvar+))
         (text (and env (string-trim '(#\Space #\Tab) env))))
    (if (and text
             (plusp (length text))
             (not (eq :invalid (clautolisp.autolisp-runtime:parse-encoding-replacement-in text))))
        (if (= 1 (length text)) text (string-downcase text))
        "")))

(defparameter *clautolisp-extension-sysvar-names*
  (list +default-drawing-format-sysvar+
        +new-drawing-template-sysvar+
        clautolisp.autolisp-runtime:+encoding-replacement-sysvar+
        clautolisp.autolisp-runtime:+encoding-replacement-in-sysvar+)
  "The clautolisp-specific system variables with no vendor counterpart, which
INSTALL-CLAUTOLISP-EXTENSION-SYSVARS adds on top of whichever vendor catalogue
was loaded (SAVEFORMAT is NOT here — it is a BricsCAD sysvar already in the
catalogue). Their count is why a populated host carries
(length *full-sysvar-catalogue*) + (length *clautolisp-extension-sysvar-names*)
sysvar cells.")

(defparameter *drawing-format-container-values*
  ;; Longest keys first so DXFB is matched before DXF as a prefix.
  '(("DXFB" . :dxf-binary)
    ("BDXF" . :dxf-binary)
    ("DWG"  . :dwg)
    ("DXF"  . :dxf-ascii))
  "CLAUTOLISPDEFAULTDRAWINGFORMAT container tokens -> clautolisp.drawing codec
keyword. DXF is ASCII DXF; DXFB / BDXF are binary DXF.")

(defparameter *drawing-format-version-labels*
  '(("2018" . :ac1032) ("2013" . :ac1027) ("2010" . :ac1024)
    ("2007" . :ac1021) ("2004" . :ac1018) ("2000" . :ac1015)
    ("R14"  . :ac1014) ("R13"  . :ac1012) ("R12"  . :ac1009)
    ("R11"  . :ac1009) ("R10"  . :ac1006) ("R9"   . :ac1004))
  "Version labels a CLAUTOLISPDEFAULTDRAWINGFORMAT value may carry, mapped to
the DXF $ACADVER keyword the drawing model uses.")

(defparameter *saveformat-decode*
  ;; BricsCAD SAVEFORMAT integer -> (CONTAINER VERSION). Value 1 is the
  ;; default (DWG 2018). Table per
  ;; https://help.bricsys.com/en-us/document/system-variable-reference/s/saveformat-system-variable
  '((1  :dwg :ac1032) (2  :dxf-ascii :ac1032) (3  :dxf-binary :ac1032)
    (4  :dwg :ac1027) (5  :dxf-ascii :ac1027) (6  :dxf-binary :ac1027)
    (7  :dwg :ac1024) (8  :dxf-ascii :ac1024) (9  :dxf-binary :ac1024)
    (10 :dwg :ac1021) (11 :dxf-ascii :ac1021) (12 :dxf-binary :ac1021)
    (13 :dwg :ac1018) (14 :dxf-ascii :ac1018) (15 :dxf-binary :ac1018)
    (16 :dwg :ac1015) (17 :dxf-ascii :ac1015) (18 :dxf-binary :ac1015)
    (19 :dwg :ac1014) (20 :dxf-ascii :ac1014) (21 :dxf-binary :ac1014)
    (22 :dwg :ac1012) (23 :dxf-ascii :ac1012) (24 :dxf-binary :ac1012)
    (25 :dwg :ac1009) (26 :dxf-ascii :ac1009) (27 :dxf-binary :ac1009)
    (28 :dxf-ascii :ac1006) (29 :dxf-binary :ac1006)
    (30 :dxf-ascii :ac1004))
  "BricsCAD SAVEFORMAT integer decode: (INT CONTAINER VERSION).")

(defun %string-prefix-p (prefix string)
  (and (<= (length prefix) (length string))
       (string= prefix string :end2 (length prefix))))

(defun %parse-drawing-format-spec (raw)
  "Parse a CLAUTOLISPDEFAULTDRAWINGFORMAT string into (values CONTAINER
VERSION): a container token (DXF / DXFB / DWG) optionally followed by a
version label (\"DWG-2013\", \"DXF2000\"), case- and separator-insensitive.
CONTAINER is NIL when RAW names no known container."
  (when (stringp raw)
    (let* ((s (string-upcase (string-trim '(#\Space #\Tab #\-) raw)))
           (entry (find-if (lambda (e) (%string-prefix-p (car e) s))
                           *drawing-format-container-values*)))
      (if (null entry)
          (values nil nil)
          (let* ((rest (string-trim '(#\Space #\Tab #\- #\_)
                                    (subseq s (length (car entry)))))
                 (version (and (plusp (length rest))
                               (cdr (assoc rest *drawing-format-version-labels*
                                           :test #'string=)))))
            (values (cdr entry) version))))))

(defun %decode-saveformat (value)
  "Decode a BricsCAD SAVEFORMAT integer VALUE into (values CONTAINER VERSION),
or (values NIL NIL) when it is not an integer in the documented 1..30 range."
  (let ((row (and (integerp value) (assoc value *saveformat-decode*))))
    (if row (values (second row) (third row)) (values nil nil))))

(defun %bricscad-dialect-p (dialect-name)
  "True when DIALECT-NAME (a keyword like :bricscad-v26) is a BricsCAD dialect."
  (let ((name (and (symbolp dialect-name) (symbol-name dialect-name))))
    (and name (search "BRICSCAD" name) t)))

;;; VENDOR FIRST, clautolisp as the fallback (pjb, 2026-09-28,
;;; clal-drawing-sysvars-silent-out-of-dialect): under a vendor dialect the
;;; vendor's own system variable decides when it has one -- BricsCAD's BASEFILE
;;; for the template, SAVEFORMAT for the format -- and the clautolisp one is
;;; used otherwise, WITH a `[clautolisp-sysvar]' notice, because a program
;;; relying on it gets something else on the product. AutoCAD has no system
;;; variable for either (both are Options settings; neither is in the 2026
;;; reference), so under an AutoCAD dialect the clautolisp ones decide, with the
;;; notice. --dialect clautolisp and --lax are silent (the emitter's rule).

(defparameter +basefile-sysvar+ "BASEFILE"
  "Name of BricsCAD's default-template-file system variable, which decides the
template of a new document under a BricsCAD dialect.")

(defun %current-dialect-name ()
  (ignore-errors (clautolisp.autolisp-runtime:current-evaluation-dialect-name)))

(defun %clautolisp-sysvar-vendor-note (name dialect-name)
  "What the vendor of DIALECT-NAME uses instead of the clautolisp system
variable NAME, as a phrase for the notice, or NIL."
  (cond
    ((%bricscad-dialect-p dialect-name)
     (cond ((string= name +new-drawing-template-sysvar+) "BricsCAD's own is BASEFILE")
           ((string= name +default-drawing-format-sysvar+) "BricsCAD's own is SAVEFORMAT")))
    ((and (symbolp dialect-name) (search "AUTOCAD" (symbol-name dialect-name)))
     "AutoCAD has no system variable for it")))

(defun warn-clautolisp-sysvar-use (name)
  "Emit the `[clautolisp-sysvar]' notice for the clautolisp system variable
NAME under the current dialect (silent under clautolisp / lax, once per run)."
  (clautolisp.autolisp-runtime:emit-clautolisp-sysvar-warning
   name (%clautolisp-sysvar-vendor-note name (%current-dialect-name))))

(defun %default-drawing-format-initial-value ()
  "The initial CLAUTOLISPDEFAULTDRAWINGFORMAT value: the environment variable
of the same name when it names a known container, otherwise \"DXF\"."
  (let ((env (uiop:getenv +default-drawing-format-sysvar+)))
    (if (and env (nth-value 0 (%parse-drawing-format-spec env)))
        (string-upcase (string-trim '(#\Space #\Tab) env))
        "DXF")))

(defun %new-drawing-template-initial-value ()
  "The initial CLAUTOLISPNEWDRAWINGTEMPLATE value: the environment variable of
the same name, or \"\" — and \"\" means a new document is EMPTY, which is what
clautolisp has always done. The file is NOT probed here: a session may set the
sysvar later, and a value that turns out to be unreadable is reported when a
document is actually created, not at start-up."
  (let ((env (uiop:getenv +new-drawing-template-sysvar+)))
    (if (and env (plusp (length (string-trim '(#\Space #\Tab) env))))
        (string-trim '(#\Space #\Tab) env)
        "")))

(defun install-clautolisp-extension-sysvars (host)
  "Install the clautolisp-specific system variables that have no vendor
counterpart, on top of whichever vendor catalogue was loaded:
CLAUTOLISPDEFAULTDRAWINGFORMAT, CLAUTOLISPNEWDRAWINGTEMPLATE,
CLAUTOLISPENCODINGREPLACEMENTOUT and CLAUTOLISPENCODINGREPLACEMENTIN. Returns
HOST."
  (setf (gethash +default-drawing-format-sysvar+ (cador-sysvars host))
        (make-sysvar-cell :name +default-drawing-format-sysvar+
                          :kind :string
                          :value (%default-drawing-format-initial-value)
                          :read-only-p nil
                          :host-derived-p nil
                          :scope :not-saved))
  (setf (gethash +new-drawing-template-sysvar+ (cador-sysvars host))
        (make-sysvar-cell :name +new-drawing-template-sysvar+
                          :kind :string
                          :value (%new-drawing-template-initial-value)
                          :read-only-p nil
                          :host-derived-p nil
                          :scope :not-saved))
  (setf (gethash clautolisp.autolisp-runtime:+encoding-replacement-sysvar+ (cador-sysvars host))
        (make-sysvar-cell :name clautolisp.autolisp-runtime:+encoding-replacement-sysvar+
                          :kind :string
                          :value (%encoding-replacement-initial-value)
                          :read-only-p nil
                          :host-derived-p nil
                          :scope :not-saved))
  (setf (gethash clautolisp.autolisp-runtime:+encoding-replacement-in-sysvar+ (cador-sysvars host))
        (make-sysvar-cell :name clautolisp.autolisp-runtime:+encoding-replacement-in-sysvar+
                          :kind :string
                          :value (%encoding-replacement-in-initial-value)
                          :read-only-p nil
                          :host-derived-p nil
                          :scope :not-saved))
  host)

(defun %sysvar-string (host name)
  "HOST's NAME sysvar as a trimmed string, or NIL when absent or empty."
  (let* ((cell (cador-sysvar host name))
         (value (and cell (sysvar-cell-value cell)))
         (text (and (stringp value) (string-trim '(#\Space #\Tab) value))))
    (and text (plusp (length text)) text)))

(defun cador-new-drawing-template (host)
  "The USER's template choice for a NEW document, as a pathname, or NIL when none
is set. NIL no longer means a bare empty shell: CADOR-MAKE-NEW-DRAWING then
seeds the bundled standard template instead (clautolisp 2.5.141), so the default
new document is still empty of entities yet DWG-faithful.

Under a BricsCAD dialect BricsCAD's own BASEFILE names the drawing when it is
set; otherwise -- and under every other dialect -- CLAUTOLISPNEWDRAWINGTEMPLATE
does, with a `[clautolisp-sysvar]' notice outside --dialect clautolisp / --lax.
A RELATIVE name is resolved against BricsCAD's TEMPLATEPATH (the Templates
folder) when that is set, then against the current directory. Returns NIL when the sysvar is empty, and also
when it names something unreadable -- with a warning on *error-output* rather
than an error, following the project's out-of-reach-resource style: a new
document is still created, empty, and the session says why it is not what was
asked for. A silent empty document would be the worst of the three."
  (let* ((basefile (and (%bricscad-dialect-p (%current-dialect-name))
                        (%sysvar-string host +basefile-sysvar+)))
         (name (or basefile (%sysvar-string host +new-drawing-template-sysvar+))))
    ;; The clautolisp variable decided: say so, unless the dialect is ours.
    ;; This is the document machinery's OWN read of the template sysvar, not a
    ;; user source construct, so the notice stays advisory even under --strict
    ;; (whose default portability-warning mode is :error since the section-7
    ;; rework): it prints but can never abort creating the new document.
    (when (and name (not basefile))
      (let ((clautolisp.autolisp-runtime:*portability-advisory-only* t))
        (warn-clautolisp-sysvar-use +new-drawing-template-sysvar+)))
    (when name
      (let* ((folder (%sysvar-string host +templatepath-sysvar+))
             (candidates
               (remove nil
                       (list (ignore-errors
                              (if folder
                                  (merge-pathnames
                                   name (uiop:ensure-directory-pathname folder))
                                  nil))
                             (ignore-errors (pathname name)))))
             (found (find-if (lambda (candidate)
                               (ignore-errors (probe-file candidate)))
                             candidates)))
        (or found
            (progn
              (format *error-output*
                      "~&clautolisp: ~A names ~S, which cannot be read~@[ ~
(also tried it under TEMPLATEPATH ~S)~]; the new document is empty.~%"
                      (if basefile +basefile-sysvar+ +new-drawing-template-sysvar+)
                      name folder)
              nil))))))

(defun cador-make-new-drawing (host &key (name "Drawing.dwg"))
  "A drawing for a NEW document of HOST: from CLAUTOLISPNEWDRAWINGTEMPLATE when
that names a readable drawing, else from the bundled standard template. Either
way MAKE-DRAWING-FROM-TEMPLATE is used, so the new document starts empty (no
entities) yet carries a real drawing's structure -- the standard symbol tables
and the model / paper space block definitions a DWG round trip needs
(dwg-round-trip-loses-entities). The bare MAKE-DRAWING shell, which clautolisp
historically started with, silently lost every entity on a DWG save; it remains
only MAKE-DRAWING-FROM-TEMPLATE's own last-resort fallback when no template at
all can be read. This is the one place the choice is made, so both creation
sites agree."
  (let ((template (ignore-errors (cador-new-drawing-template host))))
    (if template
        (clautolisp.drawing:make-drawing-from-template :name name
                                                       :template template)
        (clautolisp.drawing:make-drawing-from-template :name name))))

(defun cador-default-drawing-format (host)
  "Return (values CONTAINER VERSION) — the clautolisp.drawing codec keyword and
the DXF $ACADVER version keyword (or NIL for the codec's newest) HOST writes a
drawing in when nothing else determines the format. The source is
dialect-dependent: under a BricsCAD dialect the vendor SAVEFORMAT integer
(default 1 = DWG 2018); otherwise the CLAUTOLISPDEFAULTDRAWINGFORMAT string
(default \"DXF\", version unspecified = codec newest)."
  (let ((dialect (ignore-errors
                   (clautolisp.autolisp-runtime:current-evaluation-dialect-name))))
    (if (%bricscad-dialect-p dialect)
        (multiple-value-bind (container version)
            (%decode-saveformat (let ((cell (cador-sysvar host +saveformat-sysvar+)))
                                  (and cell (sysvar-cell-value cell))))
          (if container
              (values container version)
              (values :dwg :ac1032)))       ; BricsCAD SAVEFORMAT default
        (multiple-value-bind (container version)
            (%parse-drawing-format-spec
             (let ((cell (cador-sysvar host +default-drawing-format-sysvar+)))
               (and cell (sysvar-cell-value cell))))
          ;; No vendor variable outside BricsCAD: the clautolisp one decides,
          ;; with the notice (silent under clautolisp / lax). This is the save
          ;; machinery's OWN read of the default, not a user source construct, so
          ;; it stays advisory even under --strict (whose default mode is :error):
          ;; the notice prints but can never abort the save.
          (let ((clautolisp.autolisp-runtime:*portability-advisory-only* t))
            (warn-clautolisp-sysvar-use +default-drawing-format-sysvar+))
          (values (or container :dxf-ascii) version)))))

(defun locale-measurement ()
  "MEASUREMENT for a fresh drawing from the locale (pjb 2026-10-04): 0
(imperial) when the effective locale is en_US, 1 (metric) otherwise. The
locale is the first non-empty of LC_ALL, LC_NUMERIC and LANG -- the POSIX
order of precedence; with none set (C / POSIX, or a Windows session) it is
metric."
  (let ((locale (loop for var in '("LC_ALL" "LC_NUMERIC" "LANG")
                      for value = (uiop:getenv var)
                      when (and value (string/= value "")) return value)))
    (if (and locale (>= (length locale) 5) (string= "en_US" locale :end2 5))
        0
        1)))

(defun populate-default-sysvars (host &key (catalogue :full))
  "Pre-populate HOST's sysvar table.

CATALOGUE selects the table installed:

  :FULL (default) installs the 1836-entry catalogue generated from
    autolisp-spec/documentation/system-variables-inventory.sexp
    (see sysvar-catalogue.lisp). This mirrors what AutoCAD 2026 ENU
    and BricsCAD V25 document and is what production callers want.

  :SEED installs only the small *DEFAULT-SYSVARS* list above (the
    legacy ~30-entry stand-in). Useful for low-overhead test
    fixtures that need a deterministic, hand-curated subset.

In both modes the entries are five-tuples
  (NAME KIND DEFAULT READ-ONLY-P [HOST-DERIVED-P])
with HOST-DERIVED-P defaulting to NIL for the :SEED list."
  (let ((table (cador-sysvars host))
        (entries (ecase catalogue
                   (:full *full-sysvar-catalogue*)
                   (:seed *default-sysvars*))))
    (dolist (spec entries)
      ;; Tolerate both the 4-tuple (legacy) and 5-tuple (full) shapes.
      (let* ((name        (first spec))
             (kind        (second spec))
             (default     (third spec))
             (read-only-p (fourth spec))
             (host-derived-p (and (cdr (cdddr spec)) (fifth spec))))
        ;; FILL A GAP, never overwrite. A drawing created from the DXF
        ;; template already carries the ~251 header variables the file names,
        ;; WITH their real structural values (HANDSEED, DWGCODEPAGE, the
        ;; GUIDs, the extents); clobbering those with a catalogue stand-in is
        ;; what would corrupt a DWG write. The catalogue's job here is to add
        ;; the vars the template does NOT carry (USERS1..5 and the rest of the
        ;; 1836), so the host offers the whole surface. For a bare drawing the
        ;; header is empty, so this fills it wholesale, exactly as before.
        (unless (gethash name table)
          (setf (gethash name table)
                (make-sysvar-cell :name name
                                  :kind kind
                                  :value default
                                  :read-only-p read-only-p
                                  :host-derived-p host-derived-p
                                  :scope (sysvar-scope-tier name))))))
    ;; The catalogue can only stand in (a zero of the right type) for the
    ;; drawing-dependent cells; a fresh drawing holds its template's
    ;; values, which the vendor documentation states for both templates
    ;; (template-defaults.lisp, generated from the inventory).
    (when (eq catalogue :full)
      ;; MEASUREMENT (and MEASUREINIT, the setting that seeds it) follow the
      ;; locale: imperial under en_US, metric anywhere else -- and so does
      ;; the template: acad.dwt's values, or acadiso.dwt's (DIMASZ 2.5,
      ;; LIMMAX 420,297, DIMSTYLE ISO-25, ...) where the documentation
      ;; states a metric one. A drawing read from a file or a template
      ;; keeps its own header values.
      (let ((measurement (locale-measurement)))
        (dolist (defaults (if (eql measurement 1)
                              (list *imperial-template-defaults* *metric-template-defaults*)
                              (list *imperial-template-defaults*)))
          (loop for (name . value) in defaults
                for cell = (gethash name table)
                when cell do (setf (sysvar-cell-value cell) value)))
        (dolist (name '("MEASUREMENT" "MEASUREINIT"))
          (let ((cell (gethash name table)))
            (when cell (setf (sysvar-cell-value cell) measurement))))
        ;; The current dimension style names a record of the DIMSTYLE table
        ;; (when the host has tables at all).
        (let ((cell (gethash "DIMSTYLE" table)))
          (when (and cell (gethash :dimstyle (cador-tables host)))
            (ensure-default-table-record host :dimstyle (sysvar-cell-value cell)))))
      ;; A fresh drawing is created now: TDCREATE = TDUPDATE = this instant
      ;; as a Julian date (measured on BricsCAD); a drawing read from a file
      ;; keeps its header's.
      (let ((now (compute-clock-sysvar "DATE")))
        (dolist (name '("TDCREATE" "TDUPDATE"))
          (let ((cell (gethash name table)))
            (when cell (setf (sysvar-cell-value cell) now))))))
    ;; Surface/storage split: bring the colour / char sysvars (and the
    ;; purely numeric mismatches) to their catalogue surface kind, now that
    ;; both the template header and the catalogue gap-fill have run
    ;; (deferred-cador-colour-sysvar-string-surface). Called by symbol: it
    ;; lives in sysvar-api.lisp, loaded after this file.
    (funcall 'reconcile-sysvar-surface-kinds host)
    ;; The clautolisp extension sysvars sit on top of either catalogue.
    (install-clautolisp-extension-sysvars host)))

;;; --- Convenience accessors -------------------------------------

(defun cador-table (host kind)
  "Return the per-kind symbol-table hash-table for HOST, creating
it on first reference."
  (let ((tables (cador-tables host)))
    (or (gethash kind tables)
        (setf (gethash kind tables)
              (make-hash-table :test #'equalp)))))

(defun cador-find-table-record (host kind name)
  (gethash name (cador-table host kind)))

(defun cador-add-table-record (host record)
  (let ((per-kind (cador-table host (symbol-table-record-kind record))))
    (clautolisp.drawing:ensure-record-handle
     (cador-active-drawing host) record
     (gethash (symbol-table-record-name record) per-kind))
    (setf (gethash (symbol-table-record-name record) per-kind) record)
    record))

(defun cador-rename-table-record (host kind old new)
  "Rename the KIND symbol-table record named OLD to NEW: re-key the per-kind
table and rewrite the record's own group-2 name. Returns the record on
success, or NIL when OLD is absent or NEW is already taken (names are matched
case-insensitively, as symbol-table keys are EQUALP). This re-keys the TABLE
only; the RENAME command updates the drawing's references to the name."
  (let ((table (cador-table host kind)))
    (let ((record (gethash old table)))
      (when (and record (not (gethash new table)))
        (remhash old table)
        (setf (symbol-table-record-name record) new)
        (let ((pair (find-if (lambda (p) (and (consp p) (eql (car p) 2)))
                             (symbol-table-record-data record))))
          (when pair (setf (cdr pair) new)))
        (setf (gethash new table) record)
        record))))

(defun cador-remove-table-record (host kind name)
  "Remove the KIND symbol-table record named NAME. Returns T when one was
removed, NIL when absent. Re-keys nothing else; the PURGE command decides
which records are safe to remove."
  (let ((table (cador-table host kind)))
    (when (gethash name table)
      (remhash name table)
      t)))

(defun cador-sysvar (host name)
  (gethash name (cador-sysvars host)))

(defun cador-set-sysvar (host name value)
  (let ((cell (cador-sysvar host name)))
    (when cell
      ;; :SYSVAR-READ-ONLY, as HOST-SETVAR says it: a read-only variable is a
      ;; wrong argument, not a missing host capability (D1 §15, D2 §II.15 --
      ;; this used to raise :host-not-supported, a mis-grade).
      (when (sysvar-cell-read-only-p cell)
        (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
         :sysvar-read-only
         "Sysvar ~A is read-only."
         name))
      (setf (sysvar-cell-value cell) value)
      value)))

(defun cador-copy-sysvar-table (table)
  "An independent copy of a sysvar TABLE: a fresh hash-table holding
fresh cells. Sharing a cell would make a `snapshot' a live view, and the
whole point of one is that restoring it undoes every intervening
define / undefine / setvar."
  (let ((copy (make-hash-table :test #'equalp :size (hash-table-count table))))
    (maphash (lambda (name cell)
               (setf (gethash name copy) (copy-sysvar-cell cell)))
             table)
    copy))

(defun cador-remove-sysvar (host name)
  "Drop the sysvar cell NAME from HOST. After this, getvar returns nil
\(unknown name) and setvar signals unknown-sysvar — the behaviour of a
real CAD for a variable it does not define. Returns T when a cell was
removed, nil when NAME was already absent."
  (remhash name (cador-sysvars host)))
