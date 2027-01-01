(in-package #:clautolisp.autolisp-builtins-core)

;; SB-POSIX is a contrib package: it does not exist until required.
;; BUILTIN-GETPID below reads `sb-posix:getpid`, so the package must
;; exist at compile time (the reader interns the symbol) — load it
;; here, before any later form references it, rather than relying on
;; some other system having required it incidentally first.
(eval-when (:compile-toplevel :load-toplevel :execute)
  #+sbcl (require :sb-posix))

(defparameter *core-builtin-names*
  '("TYPE" "NULL" "NOT" "ATOM" "VL-SYMBOLP" "VL-SYMBOL-NAME" "VL-SYMBOL-VALUE"
    "VL-BB-REF" "VL-BB-SET" "VL-PROPAGATE" "VL-DOC-REF" "VL-DOC-SET"
    "VL-DOC-EXPORT" "VL-DOC-IMPORT"
    "MAPCAR" "VL-EVERY" "VL-MEMBER-IF" "VL-MEMBER-IF-NOT" "VL-REMOVE-IF"
    "VL-REMOVE-IF-NOT" "VL-SOME"
    "+" "-" "*" "/" "1+" "1-" "MAX" "MIN" "REM" "GCD" "LCM" "~" "LOGAND"
    "LOGIOR" "LSH" "STRCAT" "STRLEN" "SUBSTR" "ASCII" "CHR" "ATOI" "ATOF"
    "READ" "LOAD" "AUTOLOAD" "OPEN" "CLOSE" "READ-LINE" "READ-CHAR" "WRITE-LINE" "WRITE-CHAR"
    "FINDFILE" "FINDTRUSTEDFILE" "VL-DIRECTORY-FILES" "VL-FILE-DIRECTORY-P"
    "VL-FILENAME-BASE" "VL-FILENAME-DIRECTORY" "VL-FILENAME-EXTENSION"
    "VL-FILE-DELETE" "VL-FILE-RENAME" "VL-FILE-SIZE" "VL-FILE-SYSTIME"
    "VL-FILE-COPY" "VL-FILENAME-MKTEMP" "VL-MKDIR"
    "PRIN1" "PRINC" "PRINT" "TERPRI" "PROMPT" "EXIT" "QUIT"
    "VL-PRIN1-TO-STRING" "VL-PRINC-TO-STRING"
    "VL-CATCH-ALL-APPLY" "VL-CATCH-ALL-ERROR-P" "VL-CATCH-ALL-ERROR-MESSAGE"
    "VL-EXIT-WITH-ERROR" "VL-EXIT-WITH-VALUE"
    "DEFUN-Q-LIST-REF" "DEFUN-Q-LIST-SET"
    "BOUNDP" "CAR" "CDR" "CONS" "LIST" "APPEND" "ASSOC" "LENGTH" "NTH"
    "REVERSE" "LAST" "MEMBER" "SUBST" "LISTP" "VL-CONSP" "VL-LIST*"
    "NUMBERP" "=" "/=" "<" "<=" ">" ">=" "ABS" "FIX" "FLOAT" "ZEROP"
    "MINUSP"
    ;; --- M2 (missing-functions.issue) ---
    "GETENV" "SETENV" "GETPID" "SLEEP" "GC" "STARTAPP"
    "VL-GETCURRENTDIR" "VL-SETCURRENTDIR" "VL-GETSTARTUPDIR"
    "VL-RMDIR" "FNSPLITL" "DOS_CLIPBOARD" "DOC_CLIPBOARD"
    "VER" "LISP$VERSION" "MEM" "ALLOC" "HELP"
    "TRANS" "TEXTBOX"
    "GRAPHSCR" "TEXTSCR" "TEXTPAGE" "REDRAW" "SETVIEW"
    "TABLET" "MENUCMD" "MENUGROUP" "SHOWHTMLMODALWINDOW"
    "*PUSH-ERROR-USING-COMMAND*" "*PUSH-ERROR-USING-STACK*" "*POP-ERROR-MODE*"
    ;; --- M3a VLE-* list/predicate/number helpers ---
    "VLE-NTH0" "VLE-NTH1" "VLE-NTH2" "VLE-NTH3" "VLE-NTH4"
    "VLE-NTH5" "VLE-NTH6" "VLE-NTH7" "VLE-NTH8" "VLE-NTH9"
    "VLE-PUT-NTH" "VLE-SUBST-NTH" "VLE-REMOVE-NTH"
    "VLE-REMOVE-ALL" "VLE-REMOVE-FIRST" "VLE-REMOVE-LAST"
    "VLE-LIST-SPLIT" "VLE-SUBLIST"
    "VLE-LIST-DIFF" "VLE-LIST-INTERSECT" "VLE-LIST-SUBTRACT" "VLE-LIST-UNION"
    "VLE-CDRASSOC" "VLE-CADRASSOC" "VLE-SET-CDRASSOC" "VLE-LIST-MASSOC"
    "VLE-APPEND" "VLE-MEMBER" "VLE-SEARCH"
    "VLE-INTEGERP" "VLE-REALP" "VLE-NUMBERP" "VLE-STRINGP"
    "VLE-POINTP" "VLE-ENAMEP" "VLE-PICKSETP"
    "VLE-VARIANTP" "VLE-SAFEARRAYP" "VLE-VLAOBJECTP"
    "VLE-CEILING" "VLE-FLOOR" "VLE-ROUND" "VLE-ROUNDTO"
    "VLE-ATOI32" "VLE-ITOA32" "VLE-INT64TO32" "VLE-TAN"
    ;; --- M3b VLE-VECTOR-* math ---
    "VLE-VECTOR-GET" "VLE-VECTOR-ADD" "VLE-VECTOR-SUB"
    "VLE-VECTOR-NEGATE" "VLE-VECTOR-SCALE" "VLE-VECTOR-MIDPOINT"
    "VLE-VECTOR-NORMALISE" "VLE-VECTOR-DOTPRODUCT"
    "VLE-VECTOR-CROSSPRODUCT" "VLE-VECTOR-ANGLETO"
    "VLE-VECTOR-ANGLETOREF" "VLE-VECTOR-LENGTH"
    "VLE-VECTOR-LENGTH2D" "VLE-VECTOR-LENGTH2DXZ" "VLE-VECTOR-LENGTH2DYZ"
    "VLE-VECTOR-ISUNITLENGTH" "VLE-VECTOR-ISEQUAL"
    "VLE-VECTOR-ISZEROLENGTH" "VLE-VECTOR-ISPARALLEL"
    "VLE-VECTOR-ISCODIRECTIONAL" "VLE-VECTOR-ISPERPENDICULAR"
    "VLE-VECTOR-ISXAXIS" "VLE-VECTOR-ISYAXIS" "VLE-VECTOR-ISZAXIS"
    "VLE-VECTOR-GETPERPVECTOR" "VLE-VECTOR-GETUCS"
    "VLE-VECTOR-TO2D" "VLE-VECTOR-TO3D"
    "VLE-VECTOR-GETTOLERANCE" "VLE-VECTOR-SETTOLERANCE"
    ;; --- M3c VLE-* string/file/color/misc ---
    "VLE-STRING-REPLACE" "VLE-STRING-SPLIT"
    "VLE-FILE->LIST" "VLE-FILEP" "VLE-FILE-ENCODING"
    "VLE-ACI2RGB" "VLE-RGB2ACI"
    "VLE-STARTAPP" "VLE-PING-ALIVE"
    "VLE-OPTIMISER" "VLE-OPTIMIZER" "VLE-FASTCOM"
    ;; --- M3d VLE-* CAD / COM / UI stubs ---
    "VLE-ALERT" "VLE-COLLECTION->LIST" "VLE-COMPILE-SHAPE"
    "VLE-CURVE-GETPERIMETER" "VLE-DICTIONARY-LIST"
    "VLE-DICTOBJNAME" "VLE-DICTSEARCH"
    "VLE-DISPLAYPAUSE" "VLE-DISPLAYUPDATE" "VLE-EDITTEXTINPLACE"
    "VLE-ENABLESERVERBUSY" "VLE-ENAME-VALID"
    "VLE-END-TRANSACTION" "VLE-START-TRANSACTION"
    "VLE-ENTGET" "VLE-ENTGET-M" "VLE-ENTGET-MASSOC"
    "VLE-ENTMOD" "VLE-ENTMOD-M"
    "VLE-GETGEOMEXTENTS"
    "VLE-HIDEPROMPTMENU" "VLE-SHOWPROMPTMENU"
    "VLE-IS-CURVE" "VLE-LICENSELEVEL"
    "VLE-LISPINSTALL" "VLE-LISPVERSION"
    "VLE-SAFEARRAY->LIST" "VLE-SELECTIONSET->LIST"
    "VLE-SUNID" "VLE-FILENAME" "VLE-TABLE-LIST" "VLE-TABLE-LIST-ALL" "VLE-TBLSEARCH"
    ;; --- M4 VLISP-* IDE stubs ---
    "VLISP-COMPILE" "VLISP-EXPORT-SYMBOL" "VLISP-IMPORT-SYMBOL"
    "VLISP-IMPORT-EXSUBRS" "VLISP-OPTIMIZER"
    ;; --- M5 core/misc rest ---
    "VL-INIT" "VL-LOAD-COM" "VL-LOAD-REACTORS" "VL-LOAD-ALL"
    "VL-ENABLE-USER-CANCEL" "LAYOUTLIST" "ACDIMENABLEUPDATE" "VPORTS"
    "VL-REGISTRY-READ" "VL-REGISTRY-WRITE" "VL-REGISTRY-DELETE"
    "VL-REGISTRY-DESCENDENTS"
    "GETCFG" "SETCFG"
    "ADS" "INITDIA" "INSPECTOR" "DLG-SYSVARS" "EXPAND"
    "LISP$INSTALL" "LISP$ENABLEFASTCOM" "BPOLY"
    "BCAD$LICENSELEVELS"
    "VMON" "_VLAX-SAFEARRAY-MODE"
    "LISTALLPROPERTIES" "DUMPALLPROPERTIES"
    "ISPROPERTYREADONLY" "ISPROPERTYVALID"
    "GETPROPERTYVALUE" "SETPROPERTYVALUE"
    "VL-LIST-LOADED-LISP" "VL-LIST-LOADED-VLX" "VL-VLX-LOADED-P"
    "VL-UNLOAD-VLX" "VL-LIST-EXPORTED-FUNCTIONS"
    "VL-VBALOAD" "VL-VBARUN" "VL-CMDF" "COMMAND" "COMMAND-S"
    "VL-ACAD-DEFUN" "VL-ACAD-UNDEFUN" "VL-GET-RESOURCE"
    "VL-GETGEOMEXTENTS" "VL-HIDEPROMPTMENU" "VL-SHOWPROMPTMENU"
    "VL-LOCAL-UNDO-CLEAR" "VL-LOCAL-UNDO-POP" "VL-LOCAL-UNDO-PUSH"
    "VL-LOCAL-UNDO-RESET" "VL-LOCAL-UNDO-STEPS"
    "VL-ANNOTATIVE-ADDSCALE" "VL-ANNOTATIVE-GET"
    "VL-ANNOTATIVE-GETSCALES" "VL-ANNOTATIVE-REMOVE"
    "VL-ANNOTATIVE-REMOVESCALE" "VL-ANNOTATIVE-RESET"
    "VL-ANNOTATIVE-SCALELIST" "VL-ANNOTATIVE-SET"
    "VL-ANNOTATIVE-SETSCALES" "VL-ANNOTATIVE-SUPPORTED"
    "VL-SUBENT-ATPOINT" "VL-SUBENT-SELECT" "VL-SUBENT-SSADD"
    "VL-SUBENT-SSDEL" "VL-SUBENT-SSMEMB"
    "VL-VPLAYER-GET-COLOR" "VL-VPLAYER-GET-LINETYPE"
    "VL-VPLAYER-GET-LINEWEIGHT" "VL-VPLAYER-GET-TRANSPARENCY"
    "VL-VPLAYER-SET-COLOR" "VL-VPLAYER-SET-LINETYPE"
    "VL-VPLAYER-SET-LINEWEIGHT" "VL-VPLAYER-SET-TRANSPARENCY"
    "VL-VPLAYER-SET-TRUECOLOR"
    "VL-VECTOR-PROJECT-POINTTOENTITY"))

(defun %syntax-error-message (builtin-name condition)
  "What BUILTIN-NAME says of CONDITION, a syntax error of the reader: first the words of AutoCAD in English, then the place."
  (let ((diagnostic (first (simple-condition-format-arguments condition))))
    (format nil "~A: ~A (~A)" builtin-name
            (case (clautolisp.autolisp-reader:diagnostic-code diagnostic)
              (:unexpected-eof "malformed list on input")
              (:unexpected-right-paren "extra right paren on input")
              (:unterminated-string "malformed string on input")
              (:dotted-tail-extra "extra cdrs in dotted pair on input")
              (:misplaced-dot "misplaced dot on input")
              (t "syntax error"))
            diagnostic)))

(defun make-builtin-runtime-error (code builtin-name condition)
  (error (clautolisp.autolisp-runtime:autolisp-runtime-error-class-for-code code)
         :code code
         :message (if (typep condition 'clautolisp.autolisp-reader:syntax-error)
                      (%syntax-error-message builtin-name condition)
                      (format nil
                              "AutoLISP builtin ~A signaled an error: ~A"
                              builtin-name
                              condition))
         :details (list :builtin builtin-name
                        :condition condition)
         :call-stack (current-autolisp-call-stack)))

(defun %format-error-message (control-string arguments)
  "CONTROL-STRING applied to ARGUMENTS, reals printed as AutoLISP writes them:
1.5, not the host's 1.5d0 (AutoLISP reals are double floats, which ~S
otherwise marks with a d0 under the default *READ-DEFAULT-FLOAT-FORMAT*)."
  (let ((*read-default-float-format* 'double-float))
    (apply #'format nil control-string arguments)))

(defun signal-builtin-argument-error (code builtin-name control-string &rest arguments)
  (error (clautolisp.autolisp-runtime:autolisp-runtime-error-class-for-code code)
         :code code
         :message (%format-error-message control-string arguments)
         :details (list* :builtin builtin-name arguments)
         :call-stack (current-autolisp-call-stack)))

(defun signal-builtin-host-error (code builtin-name control-string &rest arguments)
  (error (clautolisp.autolisp-runtime:autolisp-runtime-error-class-for-code code)
         :code code
         :message (%format-error-message control-string arguments)
         :details (list* :builtin builtin-name arguments)
         :call-stack (current-autolisp-call-stack)))

(defun %function-lambda-list (function)
  "FUNCTION's lambda list when the host can tell, else :UNKNOWN."
  (handler-case
      (progn
        #+sbcl (sb-kernel:%fun-lambda-list function)
        #+ccl (multiple-value-bind (arglist known) (ccl:arglist function)
                (if known arglist :unknown))
        #-(or sbcl ccl) :unknown)
    (error () :unknown)))

(defun builtin-arity (function)
  "(values MIN MAX) arguments FUNCTION accepts, MAX NIL when unbounded;
(values NIL NIL) when its lambda list is not known."
  (let ((lambda-list (%function-lambda-list function)))
    (if (or (eq lambda-list :unknown) (not (listp lambda-list)))
        (values nil nil)
        (let ((min 0) (max 0) (state :required))
          (dolist (item lambda-list (values min max))
            (case item
              (&optional (setf state :optional))
              ((&rest &body &key) (return (values min nil)))
              (&aux (return (values min max)))
              (t (when (member item lambda-list-keywords)
                   (return (values nil nil)))
                 (ecase state
                   (:required (incf min) (incf max))
                   (:optional (incf max))))))))))

(defun signal-builtin-arity-error (builtin-name count min max)
  ;; AutoCAD and BricsCAD say "too few arguments" / "too many arguments";
  ;; the host's own "invalid number of arguments: 3" leaked through the
  ;; generic wrapper before (encoding-utf-8-bom-name-and-cl-error-leaks).
  (error (clautolisp.autolisp-runtime:autolisp-runtime-error-class-for-code
          :wrong-number-of-arguments)
         :code :wrong-number-of-arguments
         :message (format nil "~A arguments: ~A expects ~A, got ~D"
                          (if (< count min) "too few" "too many")
                          builtin-name
                          (cond ((null max) (format nil "at least ~D" min))
                                ((= min max) (format nil "~D" min))
                                (t (format nil "~D to ~D" min max)))
                          count)
         :details (list :builtin builtin-name count)
         :call-stack (current-autolisp-call-stack)))

(defun signal-builtin-source-error (builtin-name condition code)
  "Re-signal the reader CONDITION (a source file LOAD cannot read) as an
AutoLISP error naming the file, in the engine's words, not the host's."
  (error (clautolisp.autolisp-runtime:autolisp-runtime-error-class-for-code code)
         :code code
         :message (format nil "~A: ~A" builtin-name condition)
         :details (list :builtin builtin-name :condition condition)
         :call-stack (current-autolisp-call-stack)))

;;; Soft errors inside *ERROR* (bricscad-error-handler-soft-errors). While the
;;; *ERROR* handler of a top-level error runs -- and in what it calls, even
;;; under VL-CATCH-ALL-APPLY -- BricsCAD lets a builtin that rejects its
;;; arguments return nil, and the handler goes on: argument types of STRCAT,
;;; STRLEN, STRCASE, SUBSTR, ATOI, ITOA, ASCII, VL-STRING-TRIM, NTH, LENGTH,
;;; LAST, ASSOC, MEMBER, ABS, SIN, FIX, + - * / <, ENTGET, OPEN, RTOS, an
;;; unknown SETVAR name. Still fatal there: CAR / CADR (the C..R family),
;;; division by zero, SQRT of a negative number, an undefined function,
;;; (error ...). V25.2 fr_FR and V27.1 en_US Windows, identical (soft-lines /
;;; soft-lines2 probes, 2026-12-14). Argument-count errors are unmeasured and
;;; stay fatal.

(defun %c-r-builtin-name-p (name)
  "True for CAR, CDR and the C[AD]+R compositions."
  (and (<= 3 (length name) 6)
       (char-equal (char name 0) #\C)
       (char-equal (char name (1- (length name))) #\R)
       (every (lambda (c) (member c '(#\A #\D #\a #\d)))
              (subseq name 1 (1- (length name))))))

(defun %soft-error-in-error-handler-p (builtin-name condition arguments)
  (and clautolisp.autolisp-runtime:*autolisp-in-error-handler*
       (%bricscad-product-p)
       (not (%c-r-builtin-name-p builtin-name))
       (not (member (autolisp-runtime-error-code condition)
                    '(:division-by-zero :user-error)))
       (not (and (member builtin-name '("SQRT" "LOG") :test #'string-equal)
                 (realp (first arguments))))))

(defun wrap-builtin-function (builtin-name function)
  (multiple-value-bind (min max) (builtin-arity function)
    (lambda (&rest arguments)
      (when min
        (let ((count (length arguments)))
          (when (or (< count min) (and max (> count max)))
            (signal-builtin-arity-error builtin-name count min max))))
      (handler-case
          (apply function arguments)
        (autolisp-runtime-error (condition)
          (if (%soft-error-in-error-handler-p builtin-name condition arguments)
              nil
              (error condition)))
        (clautolisp.autolisp-reader:source-decoding-error (condition)
          (signal-builtin-source-error builtin-name condition :source-decoding-error))
        (clautolisp.autolisp-reader:protected-lisp-source (condition)
          (signal-builtin-source-error builtin-name condition :protected-lisp-file))
        (file-error (condition)
          (make-builtin-runtime-error :builtin-file-error builtin-name condition))
        (error (condition)
          (make-builtin-runtime-error :builtin-error builtin-name condition))))))

;;; --- ERRNO helpers ------------------------------------------------
;;;
;;; AutoLISP system variable ~ERRNO~ (autolisp-spec §16) is set by a
;;; documented subset of builtins on failure: entget, entmake,
;;; entmod, entsel, findfile, load, nentsel, open, read-line, ssget,
;;; ssname, tablet, write-line, xdsize. Codes are enumerated in
;;; Autodesk's AutoLISP "Error Codes Reference" -- the 86-row table
;;; first published as
;;; help.autodesk.com/cloudhelp/2015/ENU/AutoCAD-AutoLISP/files/
;;; GUID-97327347-2A13-4CBC-BDBF-979C7F1CABD5.htm and unchanged in
;;; later releases. Phase-3-followup wiring (this work) threads the
;;; matching SET-AUTOLISP-ERRNO calls through every failure site.
;;;
;;; SUCCESS-on-set-errno-0 is per Autodesk's documented behaviour
;;; ("ERRNO is reset on a successful AutoLISP call"). We don't
;;; reset ERRNO on the entry path -- AutoCAD's own note that ERRNO
;;; "is not always cleared to zero" means callers must inspect it
;;; immediately after a documented failure, before any subsequent
;;; call (including the inspect itself) has a chance to reset it.
;;;
;;; Common codes (excerpt; see Source Notes above):
;;;
;;;     0   No error / success
;;;     1   Invalid symbol-table name
;;;     2   Invalid entity or selection-set name
;;;     4   Invalid selection set
;;;     7   Object selection: pick failed
;;;    13   Invalid handle
;;;    17   Invalid use of deleted entity
;;;    18   Invalid table name
;;;    22   Value out of range
;;;    31   Attempt to modify deleted entity
;;;    36   Bad entity type
;;;    50   Improper location of APPID field
;;;    51   Exceeded maximum XDATA size
;;;    52   Entity selection: null response
;;;    68   Digitizer is not a tablet
;;;    69   Tablet is not calibrated
;;;    70   Invalid tablet arguments
;;;    73   Cannot open executable file

(declaim (inline errno-and-return))
(defun errno-and-return (code value)
  "Set ERRNO to CODE and return VALUE. Used at builtin failure /
success sites to record the documented AutoLISP error code without
disrupting the value-returning shape of the call site.

A CODE of NIL leaves ERRNO as it was. A success (CODE 0) under a
BricsCAD dialect leaves it too:
BricsCAD does not clear it. On V25.2 an ERRNO of 20 survived successful
ENTMAKE, ENTMAKEX, TBLSEARCH, OPEN and WRITE-LINE calls, and on V27.1 the 1
of a refused ENTMAKE survived the WRITE-LINE after it (sr-probe.lsp section
F, 2026-12-14). AutoCAD 2022 resets it only in some builtins -- TBLSEARCH,
TBLNEXT, REGAPP, ENTMAKE, ENTMOD, SSGET -- and keeps it through a successful
OPEN, FINDFILE, READ-LINE, WRITE-LINE, ENTGET, ENTDEL, ENTUPD, HANDENT and
TBLOBJNAME (errkeep-probe / errkeep2-probe, 2026-12-21): those pass %KEPT-SUCCESS-ERRNO (NIL under a vendor dialect, 0 otherwise)."
  (unless (or (null code)
              (and (eql code 0) (%bricscad-product-p)))
    (set-autolisp-errno code))
  value)

(defun %file-miss-errno ()
  "The ERRNO OPEN and FINDFILE leave when the file is not there: 22 (the
documented \"file not found\") under clautolisp / strict / lax, NIL (ERRNO
untouched, see ERRNO-AND-RETURN) under a vendor dialect: BricsCAD left it 0
on V25.2 and V27.1 Windows (errno-eol-probe.lsp G10 / G11, 2026-12-14), and
AutoCAD 2022 and BricsCAD V27 kept a 47 through the miss (ee5-probe,
2026-12-21)."
  (unless (%vendor-product) 22))

;;; --- open-coding: which builtins the compiler may inline ------------
;;;
;;; The compiler is allowed to emit an inline fast path for a handful of
;;; operators, because calling them through the full protocol costs far
;;; more than the operation itself: an argument list, a call-stack entry,
;;; two HANDLER-CASEs and two APPLYs to add two integers.
;;;
;;; What makes that safe is that the inline code is a FAST PATH, not a
;;; second implementation. It handles one narrow, exactly-stated case and
;;; hands EVERY other case -- other types, out-of-range results, wrong
;;; argument counts, and so every error and every message -- to the very
;;; builtin named here. There is one implementation of `+'; there is also
;;; a shortcut for adding two small integers.
;;;
;;; And the tag identifies the IMPLEMENTATION, not the name. `+' can be
;;; redefined with DEFUN, assigned with SETQ, or shadowed by a `/'-local
;;; -- all three work, all three were checked -- and in each case the call
;;; site resolves a different, untagged object and calls it normally.
;;;
;;; The table holds SYMBOLS and the tagger compares against the current
;;; FDEFINITION, so a build that puts some other function behind the name
;;; simply gets no tag: a missing tag costs a call, a wrong tag would cost
;;; correctness.

(defparameter *open-coded-core-builtins*
  '(("+"     :add          builtin-+)
    ("-"     :subtract     builtin--)
    ("*"     :multiply     builtin-*)
    ("1+"    :add1         builtin-1+)
    ("1-"    :sub1         builtin-1-)
    ("<"     :less         builtin-<)
    (">"     :greater      builtin->)
    ("<="    :not-greater  builtin-<=)
    (">="    :not-less     builtin->=)
    ("CAR"   :car          builtin-car)
    ("CDR"   :cdr          builtin-cdr)
    ("NULL"  :null         autolisp-null)
    ("NOT"   :not          autolisp-not)
    ("ATOM"  :atom         autolisp-atom)
    ("LISTP" :listp        autolisp-listp)
    ("ZEROP" :zerop        builtin-zerop)
    ("EQ"    :eq           builtin-eq)
    ("CONS"  :cons         builtin-cons)
    ("LIST"  :list         builtin-list)
    ("="     :numeric-equal    builtin-=)
    ("/="    :numeric-distinct builtin-/=))
  "(NAME TAG IMPLEMENTATION) for the builtins the compiler may open-code.
The compiler's side of this table is *OPEN-CODED-OPERATORS* in the
transpiler; the two are joined by the TAG, so neither can open-code
something the other did not agree to.")

(defun %open-code-tag-for (name function)
  "The open-coding tag for the core builtin NAME, but only when FUNCTION
really is the implementation this file names for it. NIL otherwise."
  (let ((entry (assoc name *open-coded-core-builtins* :test #'string=)))
    (and entry
         (fboundp (third entry))
         (eq function (fdefinition (third entry)))
         (second entry))))

;;; --- lexically safe builtins (lexical-locals-escape-analysis) ------------
;;;
;;; A LEXICAL FORK keeps a function's locals in Common Lisp variables, and
;;; calls these builtins without first pushing the locals into a frame -- so
;;; each one here must be unable to see a local: it never calls back into
;;; AutoLISP (no EVAL, no function argument, no *error*, no hook that could
;;; run user code) and never reads or writes a variable BY NAME (no SET,
;;; BOUNDP, VL-SYMBOL-VALUE). Anything not listed is still callable from a
;;; lexical fork; it is called with the locals materialised.
;;;
;;; AUDITED 2026-09-28 by the transitive call closure of each implementation
;;; through builtins-core and the runtime: nothing reaches AUTOLISP-EVAL,
;;; CALL-AUTOLISP-FUNCTION*, LOOKUP-/SET-VARIABLE, LOOKUP-FUNCTION,
;;; AUTOLISP-BOUNDP or LOAD. The only FUNCALL/APPLY met are host arithmetic,
;;; CONCATENATE, FORMAT for error messages, and AUTOLISP-RUNTIME-ERROR's
;;; *DEBUG-ERROR-SNAPSHOT-HOOK*, which copies the debugger's shadow stack and
;;; is NIL outside a debug session (where no lexical fork runs anyway).
;;;
;;; Like *OPEN-CODED-CORE-BUILTINS*, keyed by IMPLEMENTATION: a build that puts
;;; another function behind a name gets no flag. A missing flag costs a
;;; materialisation; a wrong one would cost correctness. Adding a name means
;;; auditing its implementation the same way, not trusting its name.

(defparameter *lexically-safe-core-builtins*
  '(("+" builtin-+) ("-" builtin--) ("*" builtin-*) ("/" builtin-/)
    ("1+" builtin-1+) ("1-" builtin-1-)
    ("<" builtin-<) (">" builtin->) ("<=" builtin-<=) (">=" builtin->=)
    ("=" builtin-=) ("/=" builtin-/=)
    ("CAR" builtin-car) ("CDR" builtin-cdr)
    ("CADR" builtin-cadr) ("CDDR" builtin-cddr) ("CAAR" builtin-caar) ("CDAR" builtin-cdar)
    ("NULL" autolisp-null) ("NOT" autolisp-not) ("ATOM" autolisp-atom)
    ("LISTP" autolisp-listp) ("ZEROP" builtin-zerop) ("MINUSP" builtin-minusp)
    ("NUMBERP" builtin-numberp) ("EQ" builtin-eq) ("EQUAL" builtin-equal)
    ("CONS" builtin-cons) ("LIST" builtin-list) ("APPEND" builtin-append)
    ("LENGTH" builtin-length) ("REVERSE" builtin-reverse) ("NTH" builtin-nth)
    ("LAST" builtin-last) ("ASSOC" builtin-assoc) ("MEMBER" builtin-member)
    ("ABS" builtin-abs) ("MIN" builtin-min) ("MAX" builtin-max) ("REM" builtin-rem)
    ("FIX" builtin-fix) ("FLOAT" builtin-float) ("SQRT" builtin-sqrt) ("EXPT" builtin-expt)
    ("STRCAT" builtin-strcat) ("STRLEN" builtin-strlen) ("SUBSTR" builtin-substr)
    ("ASCII" builtin-ascii) ("CHR" builtin-chr) ("ATOI" builtin-atoi) ("ITOA" builtin-itoa))
  "(NAME IMPLEMENTATION) for the builtins audited lexically safe; see above.")

(defun %lexically-safe-builtin-p (name function)
  "True when FUNCTION really is the audited implementation of NAME."
  (let ((entry (assoc name *lexically-safe-core-builtins* :test #'string=)))
    (and entry
         (fboundp (second entry))
         (eq function (fdefinition (second entry))))))

(defun %mark-subr-availability (subr)
  "Record on SUBR which product, or product version, provides it. Returns SUBR."
  (let* ((name (clautolisp.autolisp-runtime:autolisp-subr-name subr))
         ;; The vendor that alone provides NAME, per the spec: the call site
         ;; warns when it is used out of that vendor's dialect.
         (owner (clautolisp.autolisp-runtime:vendor-only-operator-owner name))
         ;; An operator a product version added or removed
         ;; (operator-versions.lisp).
         (gates (clautolisp.autolisp-runtime:version-gated-operator-gates name)))
    (when owner
      (setf (clautolisp.autolisp-runtime:autolisp-subr-owner subr) owner))
    (when gates
      (setf (clautolisp.autolisp-runtime:autolisp-subr-version-gate subr) gates))
    subr))

(defun make-core-builtin-subr (name function)
  (let ((subr (make-autolisp-subr name (wrap-builtin-function name function))))
    (setf (clautolisp.autolisp-runtime:autolisp-open-code-tag subr)
          (%open-code-tag-for name function))
    (when (%lexically-safe-builtin-p name function)
      (setf (clautolisp.autolisp-runtime:autolisp-subr-lexically-safe subr) t))
    (%mark-subr-availability subr)))

(defun builtin-boundp (object)
  ;; What is no symbol, NIL included, is not bound: nil on AutoCAD 2022 and
  ;; BricsCAD V25 / V26 (catalogue cases 213, 214).
  (and (typep object 'autolisp-symbol)
       (clautolisp.autolisp-runtime:autolisp-boundp object)))

(defun builtin-vl-symbol-value (object)
  ;; (vl-symbol-value nil) is nil on BricsCAD, an error on AutoCAD 2022
  ;; (catalogue case 217).
  (when (null object)
    (%divergence "nil-argument" "VL-SYMBOL-VALUE" "nil" "an error" "nil"))
  (if (and (null object) (%bricscad-product-p))
      nil
      (autolisp-vl-symbol-value object)))

;;; The names of the blackboard and of the document's namespace, and what the blackboard takes. Measured with AutoCAD 2022 and BricsCAD V25:
;;; probe-namespaces.lsp and -2.lsp.

(defun %namespace-divergence (operator given autocad bricscad)
  (%divergence "namespace-answer" operator given autocad bricscad))

(defun %namespace-name (object operator)
  "The symbol that OBJECT, a symbol or a string, names, or an error."
  (cond ((and (typep object 'autolisp-string)
              ;; an empty name does for VL-DOC-REF and VL-DOC-SET
              (or (plusp (length (autolisp-string-value object))) (not (%bricscad-product-p)) (not (search "BB" operator))))
         (intern-autolisp-symbol (string-upcase (autolisp-string-value object))))
        ((and (null object) (string= operator "VL-DOC-REF"))
         (%divergence "nil-argument" operator "nil" "an error" "nil")
         (if (%bricscad-product-p) nil (%refuse-namespace-name object operator)))
        ((and (null object) (search "BB" operator))
         (%divergence "nil-argument" operator "nil" "an error" "taken for a name")
         (if (%bricscad-product-p) (intern-autolisp-symbol "NIL") (%refuse-namespace-name object operator)))
        ((typep object 'autolisp-symbol) object)
        (t (%refuse-namespace-name object operator))))

(defun %refuse-namespace-name (object operator)
  (signal-builtin-argument-error :invalid-symbol-argument operator "~A expects an AutoLISP symbol, got ~S." operator object))

(defun %of-one-document-p (value)
  "True when VALUE is, or a list VALUE holds, what the blackboard does not take: entity names, selection sets, VARIANTs, SAFEARRAYs and files."
  (loop while (consp value)
        when (%of-one-document-p (car value)) do (return-from %of-one-document-p t)
        do (setf value (cdr value)))
  (or (typep value 'autolisp-ename) (typep value 'autolisp-pickset) (typep value 'autolisp-variant) (typep value 'autolisp-safearray)
      (typep value 'autolisp-file)))

(defun %function-object-p (value)
  (or (typep value 'autolisp-subr) (typep value 'autolisp-usubr)))

(defun %holds-function-p (value)
  (loop while (consp value)
        when (%holds-function-p (car value)) do (return-from %holds-function-p t)
        do (setf value (cdr value)))
  (%function-object-p value))

(defun builtin-vl-bb-ref (object)
  (nth-value 0 (blackboard-ref (%namespace-name object "VL-BB-REF"))))

(defun builtin-vl-bb-set (symbol value)
  "Entity names, selection sets, VARIANTs and SAFEARRAYs, in a list too, are errors; VLA-objects are taken. Functions are errors on AutoCAD;
BricsCAD puts nil for one, as for a symbol, a file and an error object, but takes them in a list."
  (let ((name (%namespace-name symbol "VL-BB-SET"))
        (bricscad (%bricscad-product-p)))
    (flet ((refuse (code)
             (signal-builtin-argument-error code "VL-BB-SET" "VL-BB-SET: ~S is not to be put on the blackboard, which all documents share." value)))
      (cond ((or (%function-object-p value) (typep value 'autolisp-file))
             (%namespace-divergence "VL-BB-SET" "a function or a file" "an error" "nil is put there")
             (if bricscad (setf value nil) (refuse :blackboard-function-value)))
            ((or (typep value 'autolisp-catch-all-error)
                 (and value (typep value 'autolisp-symbol) (not (eq value (autolisp-true)))))
             (%namespace-divergence "VL-BB-SET" "a symbol or an error object" "it is put there" "nil is")
             (when bricscad (setf value nil)))
            ((%of-one-document-p value) (refuse :invalid-blackboard-value))
            ((%holds-function-p value)
             (%namespace-divergence "VL-BB-SET" "a list with a function" "an error" "taken")
             (unless bricscad (refuse :blackboard-function-value)))))
    (blackboard-set name value)))

(defun %in-document-namespace-p ()
  "False in a separate-namespace application."
  (let ((context (current-evaluation-context)))
    (eq (clautolisp.autolisp-runtime:evaluation-context-current-namespace context)
        (clautolisp.autolisp-runtime:evaluation-context-current-document context))))

(defun builtin-vl-doc-ref (object)
  "From a program of the document it is the variable as the program sees it, a local one too."
  (let ((name (%namespace-name object "VL-DOC-REF")))
    (cond ((null name) nil)
          ((%in-document-namespace-p) (nth-value 0 (clautolisp.autolisp-runtime:lookup-variable name)))
          (t (nth-value 0 (current-document-namespace-ref name))))))

(defun builtin-vl-doc-set (symbol value)
  "From a program of the document it is SET."
  (when (null symbol) (%refuse-namespace-name symbol "VL-DOC-SET"))
  (let ((name (%namespace-name symbol "VL-DOC-SET")))
    (if (%in-document-namespace-p)
        (clautolisp.autolisp-runtime:set-autolisp-symbol-value name value)
        (current-document-namespace-set name value))
    value))

(defun builtin-vl-propagate (symbol)
  (unless (typep symbol 'autolisp-symbol)
    (signal-builtin-argument-error
     :invalid-symbol-argument
     "VL-PROPAGATE"
     "VL-PROPAGATE expects an AutoLISP symbol, got ~S."
     symbol))
  (if (%in-document-namespace-p)
      ;; the variable as the program sees it, a local one too
      (propagate-variable symbol (current-evaluation-context)
                          (multiple-value-list (clautolisp.autolisp-runtime:lookup-variable symbol)))
      (propagate-variable symbol)))

(defun builtin-vl-doc-export (object)
  "T. A program of the document has no need of it, and nothing is looked up."
  (when (%in-document-namespace-p)
    (unless (or (typep object 'autolisp-string) (and object (typep object 'autolisp-symbol)))
      (%namespace-divergence "VL-DOC-EXPORT" "what is no name" "an error" "T")
      (unless (%bricscad-product-p) (%refuse-namespace-name object "VL-DOC-EXPORT")))
    (return-from builtin-vl-doc-export (autolisp-true)))
  (unless (typep object 'autolisp-symbol)
    (signal-builtin-argument-error
     :invalid-symbol-argument
     "VL-DOC-EXPORT"
     "VL-DOC-EXPORT currently expects an AutoLISP symbol, got ~S."
     object))
  (export-function-to-current-document object))

(defun builtin-vl-doc-import (&optional (object nil object-p) (function nil function-p))
  "From a program of the document: nothing to do for a function; the name of an application that isn't there is an error on AutoCAD."
  (when (%in-document-namespace-p)
    (%namespace-divergence "VL-DOC-IMPORT" "a name, from a program of the document" "nil for a function, else an error" "T")
    (when (%bricscad-product-p)
      (unless object-p (signal-builtin-argument-error :wrong-number-of-arguments "VL-DOC-IMPORT" "VL-DOC-IMPORT needs an argument."))
      (return-from builtin-vl-doc-import (autolisp-true)))
    (when (or (not object-p) (and object (typep object 'autolisp-symbol) (not function-p)))
      (return-from builtin-vl-doc-import nil)))
  (when (and function-p (typep object 'autolisp-string) (not (typep function 'autolisp-symbol)))
    (%refuse-namespace-name function "VL-DOC-IMPORT"))
  (cond
    ((typep object 'autolisp-symbol)
     (import-function-from-current-document object))
    ((typep object 'autolisp-string)
     (import-functions-from-application object))
    (t
     (signal-builtin-argument-error
      :invalid-symbol-argument
      "VL-DOC-IMPORT"
      "VL-DOC-IMPORT currently expects an AutoLISP symbol or application string, got ~S."
      object))))

(defun require-function-definition-list (object operator-name)
  (unless (and (consp object) (listp object))
    (signal-builtin-argument-error
     :invalid-defun-q-definition
     operator-name
     "~A expects a proper list function definition, got ~S."
     operator-name
     object))
  object)

(defun builtin-defun-q-list-ref (object)
  "The list that the symbol OBJECT has as its function; nil for anything else, as on both products."
  (and (typep object 'autolisp-symbol) (autolisp-function-list-definition object)))

(defun builtin-defun-q-list-set (symbol definition)
  (unless (typep symbol 'autolisp-symbol)
    (signal-builtin-argument-error
     :invalid-symbol-argument
     "DEFUN-Q-LIST-SET"
     "DEFUN-Q-LIST-SET expects an AutoLISP symbol, got ~S."
     symbol))
  ;; The list itself becomes SYMBOL's value, a list function, as DEFUN-Q
  ;; makes (defun-q-function-is-a-list; BricsCAD V27 measured: (type dq2)
  ;; => LIST, (dq2 3) => 6).
  ;; nil is taken too, on both products.
  (if (null definition)
      (clautolisp.autolisp-runtime:set-autolisp-symbol-value symbol nil)
      (set-autolisp-symbol-function symbol (require-function-definition-list definition "DEFUN-Q-LIST-SET")))
  symbol)

(defun filename-extension-present-p (string)
  (let* ((normalized (normalize-path-string string))
         (separator (position #\/ normalized :from-end t))
         (leaf (if separator
                   (subseq normalized (1+ separator))
                   normalized)))
    (not (null (position #\. leaf :from-end t)))))

(defun load-candidate-paths (filename)
  (let ((normalized (normalize-path-string filename)))
    (if (filename-extension-present-p normalized)
        (list normalized)
        (mapcar (lambda (extension)
                  (concatenate 'string normalized extension))
                '(".vlx" ".fas" ".lsp")))))

(defun resolve-load-pathname (filename)
  ;; The extension candidates and the support-path walk are unchanged;
  ;; each candidate is simply resolved through the case-folding walk
  ;; first, which is the identity when CLAUTOLISPCASEINSENSITIVEPATHS is
  ;; 0 and, when it is 1, is what lets a corpus written on a
  ;; case-insensitive filesystem load here at all
  ;; (case-insensitive-pathname-resolution.issue).
  (let ((normalized (normalize-path-string filename)))
    (cond
      ((directory-prefix-p normalized)
       (dolist (candidate (load-candidate-paths normalized) nil)
         (let ((resolved (resolve-open-pathname candidate "LOAD")))
           (when (present-file resolved)
             (return resolved)))))
      (t
       (dolist (candidate (load-candidate-paths normalized) nil)
         (let ((direct (present-file (resolve-open-pathname candidate "LOAD"))))
           (when direct
             (return direct)))
         (let ((located (search-path-list-for-file candidate
                                                   (%effective-support-dirs)
                                                   "LOAD")))
           (when located
             (return (pathname located)))))))))

(defun evaluate-load-onfailure (object)
  ;; A function -- an object, or a symbol naming one -- is called, as the
  ;; documentation says; a symbol that names NO function is returned as it
  ;; is: AutoCAD 2022 answered (load "missing" 'sym), SYM undefined, with SYM
  ;; itself (sunset campaign B6), where this used to fail calling it.
  (cond
    ((null object) nil)
    ((or (typep object 'autolisp-subr)
         (typep object 'clautolisp.autolisp-runtime:autolisp-usubr))
     (call-autolisp-function object))
    ((typep object 'autolisp-symbol)
     (let ((fn (ignore-errors (resolve-autolisp-function-designator object))))
       (if fn
           (call-autolisp-function fn)
           object)))
    (t
     object)))

(defun %coerce-encoding-designator (object operator-name)
  "Coerce a string-designator (autolisp-string or autolisp-symbol) to
its underlying CL string for encoding-API consumers. Returns nil
when OBJECT is nil. Signals :invalid-string-argument on anything
else."
  (cond
    ((null object) nil)
    ((typep object 'autolisp-string) (autolisp-string-value object))
    ((typep object 'autolisp-symbol) (autolisp-symbol-name object))
    (t
     (signal-builtin-argument-error
      :invalid-string-argument
      operator-name
      "~A expects a string designator (string or symbol) for the encoding argument, got ~S."
      operator-name
      object))))

(defun %resolve-load-external-format (encoding-string operator-name)
  "Map ENCODING-STRING (a CL string from %COERCE-ENCODING-DESIGNATOR)
to the CL external-format keyword PARSE-LOCALE-ENCODING-STRING
recognises. Unknown but syntactically-plausible names pass through
upcased; a nil ENCODING-STRING returns nil so the load path falls
back to the documented precedence chain. Signals
:invalid-encoding-argument on a value the resolver can't accept."
  (cond
    ((null encoding-string) nil)
    (t
     (let ((kw (clautolisp.autolisp-runtime:parse-locale-encoding-string
                encoding-string)))
       (unless kw
         (signal-builtin-argument-error
          :invalid-encoding-argument
          operator-name
          "~A: encoding ~S is not a recognised encoding name."
          operator-name
          encoding-string))
       kw))))

(defun %dispatch-load-encoding-diagnostic (encoding-string)
  "Report LOAD's positional [encoding] argument, a clautolisp extension, where
the dialect lacks it: [enc-foreign-dialect] under the vendor dialects,
[enc-extension-used] under strict (an error there)."
  (let ((name (clautolisp.autolisp-reader:autolisp-dialect-template-name
               (current-evaluation-dialect))))
    (case name
      ((:strict)
       (clautolisp.autolisp-runtime:signal-encoding-diagnostic
        :enc-extension-used
        "LOAD's positional [encoding] argument (~S) is a clautolisp extension; ~
--strict reports every encoding extension."
        encoding-string))
      ((:autocad-2026 :bricscad-v26)
       (clautolisp.autolisp-runtime:signal-encoding-diagnostic
        :enc-foreign-dialect
        "LOAD's positional [encoding] argument (~S) is a clautolisp ~
extension; --~(~A~) has no per-call encoding control on LOAD."
        encoding-string (if (eq name :autocad-2026) "autocad" "bricscad")))
      (t nil))))

;;; --- SECURELOAD trust gate (Phase 3) -------------------------------
;;;
;;; The behavioural side of the trust model: load / open consult
;;; SECURELOAD + the trusted set (TRUSTEDPATHS u implicit folders u the
;;; trusted init files) and either allow, warn-and-proceed, or block.
;;; The pure decisions live in secureload.lisp; these helpers read the
;;; host sysvars and the runtime init-file set. See
;;; documentation/clautolisp-secureload-trust-model-spec.org.

(defun %secureload-dialect-name ()
  (let ((d (ignore-errors (current-evaluation-dialect))))
    (and d (clautolisp.autolisp-reader:autolisp-dialect-template-name d))))

(defun %sysvar-host (host)
  "HOST, with its sysvar table rebuilt first when the dialect has moved
since the table was built. EVERY sysvar read and write goes through
this, which is what makes `(setq *AUTOLISP-DIALECT* …)' visible to
GETVAR at once instead of at the next launch — the table used to be
frozen to the LAUNCH dialect while everything else followed the
variable (sysvar-table-ignores-runtime-dialect-change.issue).

Cheap on the common path: one EQ inside
ENSURE-SYSVAR-TABLE-MATCHES-DIALECT against the dialect the table
already reflects."
  (when host
    (let ((d (ignore-errors (current-evaluation-dialect))))
      (ensure-sysvar-table-matches-dialect
       host (%secureload-dialect-name)
       (and d (clautolisp.autolisp-reader:autolisp-dialect-name d)))))
  host)

(defun %secureload-trusted-p (abs-namestring host dialect-name)
  "True when ABS-NAMESTRING is a trusted load location for the current
host / dialect."
  (let ((trustedpaths (and host (ignore-errors
                                  (%host-sysvar-string host "TRUSTEDPATHS"))))
        (implicit (and host (eq dialect-name :clautolisp)
                       (ignore-errors
                        (%host-sysvar-string
                         host "CLAUTOLISPIMPLICITLYTRUSTEDFOLDERPATHS")))))
    (secureload-path-trusted-p
     abs-namestring trustedpaths implicit
     (clautolisp.autolisp-runtime:autolisp-trusted-init-files))))

(defun %secureload-trusted-dirs ()
  "The trusted directories for the current host / dialect: the folders
named by TRUSTEDPATHS plus (under clautolisp) the implicit folders.
Used by FINDFILE (union) and FINDTRUSTEDFILE (trusted-only)."
  (let* ((host (ignore-errors (current-evaluation-host)))
         (dialect-name (%secureload-dialect-name))
         (trustedpaths (and host (ignore-errors
                                  (%host-sysvar-string host "TRUSTEDPATHS"))))
         (implicit (and host (eq dialect-name :clautolisp)
                        (ignore-errors
                         (%host-sysvar-string
                          host "CLAUTOLISPIMPLICITLYTRUSTEDFOLDERPATHS")))))
    ;; The sysvar-named dirs, plus the programmatic *AUTOLISP-TRUSTED-PATHS*
    ;; list (set-autolisp-trusted-paths) for callers that configure trust
    ;; in CL rather than via the sysvar.
    (append (trusted-spec-directories trustedpaths implicit)
            (clautolisp.autolisp-runtime:autolisp-trusted-paths))))

(defun %normalize-support-dir (dir)
  "Resolve DIR (possibly relative, '.' or './') to an absolute directory
namestring against the current directory, so a CLAUTOLISPSUPPORTFILE-
SEARCHPATH default of \"./\" behaves exactly like the cwd."
  (let ((p (uiop:ensure-directory-pathname dir))
        (cwd (uiop:ensure-directory-pathname
              (clautolisp.autolisp-runtime:autolisp-current-directory))))
    (namestring (if (uiop:absolute-pathname-p p)
                    p
                    (uiop:merge-pathnames* p cwd)))))

(defun %effective-support-dirs ()
  "The directories a relative LOAD / OPEN / FINDFILE name is searched in.
Always begins with the *AUTOLISP-SUPPORT-PATHS* list (default the cwd);
under the clautolisp dialect the CLAUTOLISPSUPPORTFILESEARCHPATH folders
(TRUSTEDPATHS syntax, default \"./\", normalised to absolute) are
appended AFTER it. So the support paths take precedence over the
clautolisp sysvar, and non-clautolisp dialects are unchanged."
  (let* ((host (ignore-errors (current-evaluation-host)))
         (dialect-name (%secureload-dialect-name))
         (base (clautolisp.autolisp-runtime:autolisp-support-paths))
         (spec (and host (eq dialect-name :clautolisp)
                    (ignore-errors
                     (%host-sysvar-string
                      host "CLAUTOLISPSUPPORTFILESEARCHPATH"))))
         (dirs (and spec (trusted-spec-directories spec))))
    (if dirs
        (remove-duplicates
         (append base (mapcar #'%normalize-support-dir dirs))
         :test #'string= :from-end t)
        base)))

(defun %secureload-guard (abs-namestring builtin-name diagnostic-code)
  "Apply the SECURELOAD gate to ABS-NAMESTRING (already known to be a
gated file). Returns :PROCEED — allow, or warn-and-proceed with a
diagnostic emitted — or :BLOCK, which the caller turns into ERRNO + a
security error. Host-less contexts (no SECURELOAD cell) default to
allow."
  (let* ((host (ignore-errors (current-evaluation-host)))
         (dialect-name (%secureload-dialect-name))
         (secureload (%host-sysvar-integer host "SECURELOAD" 0))
         (trusted-p (%secureload-trusted-p abs-namestring host dialect-name))
         (action (secureload-action secureload trusted-p)))
    (case action
      (:warn
       (clautolisp.autolisp-runtime:signal-secureload-diagnostic
        diagnostic-code
        "~A: ~A is a gated file in an untrusted location (SECURELOAD=~A); ~
on a host with SECURELOAD=2 this would be blocked. Add its folder to ~
TRUSTEDPATHS to trust it."
        builtin-name abs-namestring secureload)
       :proceed)
      (:block :block)
      (otherwise :proceed))))

(defun builtin-load (filename
                     &optional (onfailure nil onfailure-supplied-p)
                               (encoding nil encoding-supplied-p))
  ;; Documented to set ERRNO on failure. Code 73 ("Cannot open
  ;; executable file") matches the failure shape; success resets to 0.
  ;;
  ;; ENCODING is the clautolisp-only third positional argument
  ;; specified in issues/closed/encoding-dispatch.issue. A string
  ;; designator (string or symbol) per the spec's "string-designator"
  ;; type. When supplied, it overrides *AUTOLISP-FILE-ENCODING* for
  ;; this single LOAD call.
  ;;
  ;; Under --strict / --autocad / --bricscad this form is a foreign-
  ;; dialect spelling; the runtime still honours the encoding (so
  ;; user code stays runnable across dialects) but an enc-* diagnostic
  ;; is emitted at this call site via
  ;; %DISPATCH-LOAD-ENCODING-DIAGNOSTIC.
  (let* ((value (autolisp-string-value (require-string filename "LOAD")))
         (resolved (resolve-load-pathname value))
         (encoding-string (and encoding-supplied-p
                               (%coerce-encoding-designator encoding "LOAD")))
         (encoding-kw (and encoding-supplied-p
                           (%resolve-load-external-format encoding-string "LOAD"))))
    (emit-dotdot-path-portability-warning value "LOAD")
    (when encoding-supplied-p
      (%dispatch-load-encoding-diagnostic encoding-string))
    (cond
      ;; A missing file, measured (sunset campaign B6, 2026-11-17): an error
      ;; on all three products, leaving ERRNO 0; AutoCAD returns ONFAILURE
      ;; instead when one is given (a quoted symbol as the symbol), BricsCAD
      ;; ignores ONFAILURE and signals anyway.
      ((null resolved)
       (if (and onfailure-supplied-p (not (%bricscad-product-p)))
           (progn (set-autolisp-errno 0)
                  (evaluate-load-onfailure onfailure))
           (call-with-autolisp-error-handler
            (lambda ()
              (error (clautolisp.autolisp-runtime:autolisp-runtime-error-class-for-code
                      :load-file-not-found)
                     :code :load-file-not-found
                     :errno 0
                     :message (format nil "LOAD could not locate ~A." value)
                     :details (list :builtin "LOAD" value)
                     :call-stack (current-autolisp-call-stack))))))
      ;; A .lap is a host FASL: hand it to the host loader rather than to
      ;; the AutoLISP reader. It must be tried BEFORE the unsupported-type
      ;; branch below, and it is deliberately NOT listed there: .vlx and
      ;; .fas are other vendors' artefacts, which clautolisp genuinely
      ;; cannot read, while .lap is its own.
      ((clautolisp.autolisp-runtime:lap-pathname-p resolved)
       (handler-case (progn
                       ;; SBCL/CCL's LOAD detects a FASL by its header and
                       ;; loads the .lap regardless of extension. ECL's LOAD
                       ;; dispatches purely by extension and would read the
                       ;; .lap (a renamed .fas) as SOURCE -- "invalid character
                       ;; Rubout" on the binary. Load it through a temp copy
                       ;; carrying ECL's own FASL extension (verified: an ECL
                       ;; .fas loads fine under a different .fas name).
                       #+ecl (uiop:with-temporary-file (:pathname %fas :type "fas")
                               (uiop:copy-file resolved %fas)
                               (load %fas))
                       #-ecl (load resolved)
                       (set-autolisp-errno 0)
                       (autolisp-true))
         (error (condition)
           (set-autolisp-errno 73)
           (if onfailure-supplied-p
               (evaluate-load-onfailure onfailure)
               (call-with-autolisp-error-handler
                (lambda ()
                  (signal-builtin-host-error
                   :unloadable-application
                   "LOAD"
                   ;; The likely causes are worth naming: a .lap is a
                   ;; native FASL, so one built by the other host Lisp or
                   ;; by another clautolisp will not load, by design.
                   "LOAD could not load ~A (~A). A .lap is specific to the ~
host Lisp and clautolisp version that built it."
                   (namestring resolved) condition)))))))
      ((member (string-downcase (or (pathname-type resolved) "")) '("vlx" "fas")
               :test #'string=)
       (set-autolisp-errno 73)
       (if onfailure-supplied-p
           (evaluate-load-onfailure onfailure)
           (call-with-autolisp-error-handler
            (lambda ()
              (signal-builtin-host-error
               :unsupported-load-file-type
               "LOAD"
               "LOAD currently supports only source files, got ~A."
               (namestring resolved))))))
      (t
       ;; Bind *AUTOLISP-LOAD-PATHNAME* to the ABSOLUTE pathname of the
       ;; file being loaded, restoring the prior value (or nil at top
       ;; level) on the way out. UNWIND-PROTECT covers both normal and
       ;; non-local exits so a failed load doesn't leave a stale value
       ;; behind. See issues/closed/autolisp-load-pathname.issue.
       (let* ((load-pathname-sym
               (clautolisp.autolisp-runtime:intern-autolisp-symbol
                "*AUTOLISP-LOAD-PATHNAME*"))
              (prior-value
               (multiple-value-bind (v boundp)
                   (clautolisp.autolisp-runtime:lookup-variable
                    load-pathname-sym)
                 (and boundp v)))
              (absolute
               (or (ignore-errors (truename resolved)) resolved))
              (absolute-as-autolisp
               (clautolisp.autolisp-runtime:make-autolisp-string
                (namestring absolute))))
         (if (eq :block (%secureload-guard (namestring absolute)
                                           "LOAD" :sec-untrusted-load))
             ;; SECURELOAD=2 + untrusted: refuse, like the not-found path.
             (progn
               (set-autolisp-errno 73)
               (if onfailure-supplied-p
                   (evaluate-load-onfailure onfailure)
                   (call-with-autolisp-error-handler
                    (lambda ()
                      (signal-builtin-host-error
                       :load-untrusted-file
                       "LOAD"
                       "LOAD blocked: ~A is not in a trusted location ~
(SECURELOAD=2). Add its folder to TRUSTEDPATHS to trust it."
                       (namestring absolute))))))
             (unwind-protect
                  (progn
                    (clautolisp.autolisp-runtime:note-loaded-file (%map-out-safe (namestring absolute)))
                    (clautolisp.autolisp-runtime:set-variable
                     load-pathname-sym absolute-as-autolisp)
                    (let ((result (if encoding-kw
                                      (autolisp-load-file
                                       (namestring resolved)
                                       :external-format encoding-kw)
                                      (autolisp-load-file
                                       (namestring resolved)))))
                      (set-autolisp-errno 0)
                      result))
               (clautolisp.autolisp-runtime:set-variable
                load-pathname-sym prior-value))))))))

(defun %define-autoload (path name)
  "The function NAME loads the file PATH and calls what this defines; one that is there already stays."
  (let ((symbol (intern-autolisp-symbol name)) (stub nil))
    (unless (autolisp-symbol-value-bound-p symbol)
      (setf stub (make-autolisp-subr
                  name
                  (lambda (&rest arguments)
                    (set-autolisp-symbol-function symbol nil)
                    (when (resolve-load-pathname path) (builtin-load (make-autolisp-string path)))
                    (let ((function (autolisp-symbol-value symbol)))
                      (if function
                          (apply #'call-autolisp-function function arguments)
                          (progn
                            (builtin-princ (make-autolisp-string (format nil "~%AUTOLOAD: ~A does not define ~A.~%" path name)))
                            nil))))))
      (set-autolisp-symbol-function symbol stub))))

(defun builtin-autoload (filename function-list)
  ;; the names are those of commands: "ABC" is the function C:ABC (BricsCAD V26: probes/sunset/probe-autoload.lsp)
  (let ((path (autolisp-string-value (require-string filename "AUTOLOAD"))))
    (dolist (name (require-proper-list function-list "AUTOLOAD") nil)
      (%define-autoload path (concatenate 'string "C:" (string-upcase (autolisp-string-value (require-string name "AUTOLOAD"))))))))

(defun %vl-catch-all-apply-documented-arity-required-p ()
  "True under the dialect that asks for the DOCUMENTED contract.

Both engines accept the one-argument form -- measured, see the builtin
below -- so this is not a vendor divergence and the vendor dialects stay
silent about it. But no vendor DOCUMENTS it, and pjb's call (2026-08-17)
is that relying on an undocumented tolerance deserves a warning: what two
engines happen to accept today is not what they promise tomorrow.

--strict is exactly the dialect that means \"the documented portable
subset\", so it is where the warning belongs. --autocad / --bricscad ask
for a specific engine's real behaviour, which is measured and fine;
--clautolisp and --lax silence everything of this kind anyway."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (name (and dialect
                    (clautolisp.autolisp-reader:autolisp-dialect-name dialect))))
    (eq name :strict)))

(defun emit-vl-catch-all-apply-arity-warning ()
  "Report `[vl-catch-all-apply-arity]': (vl-catch-all-apply f) without an
argument list, under --strict. Both engines accept it; neither documents it."
  (clautolisp.autolisp-runtime:report-dialect-warning
   "vl-catch-all-apply-arity" '() :operator "VL-CATCH-ALL-APPLY"))

(defun %function-text (designator)
  (if (typep designator 'autolisp-symbol)
      (autolisp-symbol-name designator)
      (autolisp-string-value (builtin-vl-prin1-to-string designator))))

(defun builtin-vl-catch-all-apply (function-designator
                                   &optional (arg-list nil arg-list-supplied-p))
  ;; The argument list is OPTIONAL because both engines were MEASURED and
  ;; both accept it (vl-catch-all-apply-optional-arglist.issue):
  ;;
  ;;   BricsCAD V26 : established by its own vle-extension.lsp, which the
  ;;                  engine loads at startup and which calls
  ;;                  (vl-catch-all-apply 'vl-load-com).
  ;;   AutoCAD 2022 : probe run 20260817T070448Z on a real accoreconsole
  ;;                  -- (vl-catch-all-apply (lambda () 42)) returned 42,
  ;;                  and calling a function that needs an argument gave
  ;;                  the engine's own "nombre d'arguments insuffisants",
  ;;                  so the missing list is an EMPTY list there too.
  ;;
  ;; So it is NOT a vendor divergence, and the vendor dialects say
  ;; nothing about it. It is an UNDOCUMENTED tolerance, which is a
  ;; different hazard and warned about under --strict alone: two engines
  ;; agreeing today is not a promise (pjb, 2026-08-17).
  (unless arg-list-supplied-p
    (when (%vl-catch-all-apply-documented-arity-required-p)
      (emit-vl-catch-all-apply-arity-warning)))
  (require-proper-list arg-list "VL-CATCH-ALL-APPLY")
  (let* ((function
           ;; An undefined function is an error the catch catches: BricsCAD
           ;; V25.2 / V27.1 returned a catch-all error object for
           ;; (vl-catch-all-apply 'undefined-function nil)
           ;; (errno-eol-probe.lsp G6, 2026-12-14); it used to escape, the
           ;; designator being resolved before the handler was in place.
           (handler-case (%called-function function-designator "VL-CATCH-ALL-APPLY")
             (autolisp-runtime-error (condition)
               ;; AutoCAD 2022 finds the function before it sets the guard: "fonction incorrecte: VLAX-SLEEP" and
               ;; "fonction d'ordre incorrecte: COMMAND" ended alfe's session (autocad-runtime-vlax-sleep-and-rest)
               (%divergence "catch-all-function" "VL-CATCH-ALL-APPLY"
                            (format nil "~A, which it cannot call" (%function-text function-designator))
                            "the error is not caught" "the error is caught")
               (when (%autocad-product-p) (error condition))
               condition)))
         ;; Record this catch on the per-thread catch stack so the
         ;; debugger's snapshot can show it (spec §10.2). The binding pops
         ;; automatically when the apply returns or unwinds. ARG-LIST is
         ;; already the CL list of runtime arguments.
         (clautolisp.autolisp-runtime:*autolisp-catch-stack*
           (cons (clautolisp.autolisp-runtime:make-catch-frame
                  :function (if (typep function 'condition)
                                function-designator
                                function)
                  :arguments arg-list)
                 clautolisp.autolisp-runtime:*autolisp-catch-stack*)))
  (handler-case
      ;; A successful call leaves ERRNO as the called function left it: on
      ;; AutoCAD the 36 / 47 / 8 a failed ENTMAKE / ENTNEXT sets survive the
      ;; VL-CATCH-ALL-APPLY around it (sunset campaign B9, 2026-11-16). This
      ;; used to reset it to 0.
      (if (typep function 'condition)
          (error function)
          (apply #'call-autolisp-function function arg-list))
    (autolisp-termination (condition)
      ;; (exit) and (quit) are catchable by VL-CATCH-ALL-APPLY on
      ;; AutoCAD and BricsCAD: the vendor implementations signal a
      ;; normal error with message "quit / exit abort" that flows
      ;; through ordinary error handlers. Test frameworks (e.g.
      ;; test-unitaire.lsp's t:fail / t:throw / t:run-test path)
      ;; rely on this — wrapping the test in VL-CATCH-ALL-APPLY and
      ;; expecting a thrown (quit) to surface as a catch-all error
      ;; rather than tear down the process.
      ;;
      ;; When no VL-CATCH-ALL-APPLY is on the stack, the condition
      ;; still propagates past the runtime's top-level handler in
      ;; clautolisp/tools/clautolisp/source/main.lisp (and the
      ;; equivalent in alfe), which exits the process cleanly —
      ;; matching the vendor "exits when not trapped" surface.
      (%set-errno-for-caught-error 1)
      (make-autolisp-catch-all-error
       ;; Vendor canonical message ("quit / exit abort") is the same
       ;; regardless of whether the source called (exit) or (quit) —
       ;; the runtime distinguishes them via the :kind slot on the
       ;; underlying condition for code that inspects the catch-all
       ;; error stack via VL-CATCH-ALL-ERROR-STACK.
       "quit / exit abort"
       condition))
    (autolisp-namespace-exit (condition)
      ;; vl-exit-with-error / vl-exit-with-value are documented as
      ;; catchable: they leave the dynamic extent of the apply with
      ;; either a catch-all error (for :error) or a returned value
      ;; (for :value). Other :kind values keep escaping until a
      ;; matching VLX boundary or back out of vl-catch-all-apply.
      (case (clautolisp.autolisp-runtime:autolisp-namespace-exit-kind condition)
        (:error
         (%set-errno-for-caught-error 1)
         (make-autolisp-catch-all-error
          (let ((value (clautolisp.autolisp-runtime:autolisp-namespace-exit-value condition)))
            (cond ((typep value 'clautolisp.autolisp-runtime:autolisp-string)
                   (clautolisp.autolisp-runtime:autolisp-string-value value))
                  ((stringp value) value)
                  (t (princ-to-string value))))
          condition))
        (:value
         (set-autolisp-errno 0)
         (clautolisp.autolisp-runtime:autolisp-namespace-exit-value condition))
        (otherwise
         (error condition))))
    (autolisp-runtime-error (condition)
      ;; Break-on-caught (spec §10.2): off unless the debugger armed the hook.
      (when clautolisp.autolisp-runtime:*autolisp-caught-error-hook*
        (funcall clautolisp.autolisp-runtime:*autolisp-caught-error-hook* condition))
      (%set-errno-for-caught-condition condition)
      (make-autolisp-catch-all-error
       ;; vl-exit-* outside a VLX: no message -- nil on AutoCAD, "" on
       ;; BricsCAD (%VL-EXIT-OUTSIDE-VLX).
       (cond ((eq (autolisp-runtime-error-code condition) :vl-exit-outside-vlx)
              (%divergence "vl-exit-message" "VL-CATCH-ALL-APPLY"
                           "a function that calls VL-EXIT-WITH-ERROR or VL-EXIT-WITH-VALUE outside a VLX"
                           "an error whose message is nil" "one whose message is \"\"")
              (if (%bricscad-product-p) (princ-to-string condition) nil))
             (t (princ-to-string condition)))
       condition))
    (error (condition)
      (%set-errno-for-caught-error 1)
      (make-autolisp-catch-all-error
       (princ-to-string condition)
       condition)))))

(defun builtin-vl-catch-all-error-p (object)
  (if (typep object 'autolisp-catch-all-error)
      (autolisp-true)
      nil))

(defun builtin-vl-catch-all-error-message (object)
  (unless (typep object 'autolisp-catch-all-error)
    (signal-builtin-argument-error
     :invalid-catch-all-object
     "VL-CATCH-ALL-ERROR-MESSAGE"
     "VL-CATCH-ALL-ERROR-MESSAGE expects a catch-all error object, got ~S."
     object))
  (let ((message (autolisp-catch-all-error-message object)))
    (and message (make-autolisp-string message))))

;;; --- clautolisp exit-status channel -------------------------------
;;;
;;; autolisp-set-status / autolisp-status / (quit [status]) — a small
;;; process-exit-status channel that mirrors the alfe CAD bootstrap
;;; `autolisp-set-status`, so a single C:MAIN reports pass/fail
;;; identically under BricsCAD, AutoCAD and clautolisp without engine
;;; branches. See issues/closed/autolisp-set-status-and-quit-status.issue.
;;;
;;; These are clautolisp extensions: silent under --clautolisp / --lax,
;;; and — only when the STATUS argument is actually supplied — flagged
;;; with a non-fatal out-of-dialect WARNING under --strict / --autocad /
;;; --bricscad (dialect problems warn, never error; the call still takes
;;; effect). Zero-arg (quit)/(exit) stay standard and silent.

(defun emit-exit-status-extension-warning (form)
  "Report `[exit-status-extension]' for FORM, a use of the exit-status channel."
  (clautolisp.autolisp-runtime:report-dialect-warning
   "exit-status-extension"
   (list form (clautolisp.autolisp-runtime:current-evaluation-dialect-name))))

(defun require-exit-status (object operator-name)
  "Coerce OBJECT to the integer exit status carried by the channel.
AutoLISP integers pass through; a real is truncated (mirroring sysvar
integer coercion); anything else is rejected."
  (cond
    ((integerp object) object)
    ((numberp object) (truncate object))
    (t
     (signal-builtin-argument-error
      :invalid-integer-argument
      operator-name
      "~A expects an integer status, got ~S."
      operator-name
      object))))

(defun builtin-autolisp-set-status (status)
  "Record STATUS (an integer) as the pending process exit status,
returning it. Mirrors the CAD-side autolisp-set-status (minus the
STATUSFILE write)."
  (emit-exit-status-extension-warning "(autolisp-set-status status)")
  (let ((value (require-exit-status status "AUTOLISP-SET-STATUS")))
    (set-autolisp-exit-status value)
    value))

(defun builtin-autolisp-status ()
  "Return the pending process exit status (0 when never set)."
  (emit-exit-status-extension-warning "(autolisp-status)")
  (autolisp-exit-status))

(defun live-event-policy (variable-name runtime-value allowed)
  "The LIVE policy of the event mirrored by the AutoLISP variable named
VARIABLE-NAME (debugger-public-interface-and-on-error.issue Part B: setting
the variable overrides the CLI option, which only supplies its initial
value): the variable's value when it is bound to a symbol naming one of the
ALLOWED policy keywords, else RUNTIME-VALUE (the CL-side dynamic variable
the CLI option set)."
  (let* ((sym (intern-autolisp-symbol variable-name))
         (value (and (autolisp-symbol-value-bound-p sym)
                     (clautolisp.autolisp-runtime:autolisp-symbol-value sym))))
    (or (and (typep value 'autolisp-symbol)
             (find (autolisp-symbol-name value) allowed
                   :test #'string-equal :key #'symbol-name))
        runtime-value)))

(defun %terminate-with-status (kind operator form status-supplied-p status)
  "Shared body of (exit [status]) / (quit [status]). When STATUS is
supplied it becomes the process exit status (recorded via the same slot
as autolisp-set-status, after the out-of-dialect check); otherwise the
session's already-stored autolisp-status is used. Signals
autolisp-termination carrying the effective status.

The QUIT event honours the *CLAL-ON-QUIT* policy (--on-quit; the AutoLISP
variable overrides the CLI-set default LIVE): under :DEBUG the aldo
debugger is entered HERE, before the stack unwinds — continuing resumes
the quit, aborting cancels it and returns to the toplevel REPL. A no-op
when no debug session is active (the hook declines)."
  (let ((effective
          (if status-supplied-p
              (progn
                (emit-exit-status-extension-warning form)
                (let ((value (require-exit-status status operator)))
                  (set-autolisp-exit-status value)
                  value))
              (autolisp-exit-status))))
    (when (and (eq :debug (live-event-policy
                           "*CLAL-ON-QUIT*"
                           clautolisp.autolisp-runtime:*clal-on-quit*
                           '(:debug :quit)))
               clautolisp.autolisp-runtime:*debug-break-hook*)
      (funcall clautolisp.autolisp-runtime:*debug-break-hook*
               (format nil "(~(~A~)~@[ ~D~]) — continue to quit, abort to cancel"
                       operator (and status-supplied-p effective))))
    (error 'autolisp-termination :kind kind :status effective)))

(defun builtin-exit (&optional (status nil status-supplied-p))
  ;; Inside *ERROR*, BricsCAD's (exit) returns nil and the handler goes on
  ;; (bricscad-error-handler-soft-errors, probes Q2 / R5 / T11 / V19).
  (when (and clautolisp.autolisp-runtime:*autolisp-in-error-handler*
             (%bricscad-product-p))
    (return-from builtin-exit nil))
  (%terminate-with-status :exit "EXIT" "(exit status)" status-supplied-p status))

(defun builtin-quit (&optional (status nil status-supplied-p))
  ;; Inside *ERROR*, BricsCAD's (quit) returns nil and the handler goes on
  ;; (bricscad-error-handler-soft-errors, probes Q2 / R5 / T11 / V19).
  (when (and clautolisp.autolisp-runtime:*autolisp-in-error-handler*
             (%bricscad-product-p))
    (return-from builtin-quit nil))
  (%terminate-with-status :quit "QUIT" "(quit status)" status-supplied-p status))

;;; VL-EXIT-WITH-ERROR / VL-EXIT-WITH-VALUE are documented only for the
;;; *error* handler of a separate-namespace VLX. clautolisp loads no VLX,
;;; so every call is OUTSIDE one -- and there, measured on the four CADs
;;; (control-flow probe, MR !471: AutoCAD 2022 GUI + accoreconsole jobs
;;; 17398575920/21, BricsCAD V25 17398575919, V26 17396028047), BOTH
;;; functions are an error WITHOUT a message, whatever MESSAGE or VALUE was
;;; passed: vl-catch-all-apply makes it a catch-all error whose message is
;;; nil on AutoCAD and "" on BricsCAD (vl-exit-outside-vlx-caught-diverges).
;;; It is raised as an ordinary AutoLISP error, so *error*, --on-error and
;;; the debugger see it (before 2.3.28 it escaped to the host Lisp's
;;; debugger: vl-exit-with-error-leaks-host-condition).

(defun %vl-exit-outside-vlx ()
  (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
   :vl-exit-outside-vlx "~A" ""))

(defun builtin-vl-exit-with-error (message)
  (require-string message "VL-EXIT-WITH-ERROR")
  (%vl-exit-outside-vlx))

(defun builtin-vl-exit-with-value (value)
  (declare (ignore value))
  (%vl-exit-outside-vlx))

;;; APPLY and MAPCAR of 'IF, 'PROGN and the like: AutoCAD 2022 calls them on the values, BricsCAD signals.
;;; 'AND and 'OR are called by both there, but not by VL-CATCH-ALL-APPLY, which refuses 'COMMAND too, nor by
;;; AutoCAD's other VL- functions
;;; (probes/sunset/probe-special-forms-as-functions.lsp and -2.lsp).

(defun %applied-if (test then &optional else)
  (if test then else))

(defun %applied-progn (&rest values)
  (first (last values)))

(defun %applied-repeat (count &rest values)
  (if (and (integerp count) (plusp count)) (first (last values)) nil))

(defun %applied-while (test &rest values)
  ;; AutoCAD would go on for ever
  (declare (ignore values))
  (and test (signal-special-form-applied "WHILE")))

(defun %applied-quote (value)
  (list (intern-autolisp-symbol "QUOTE") value))

(defun %applied-cond (&rest clauses)
  (and clauses (signal-special-form-applied "COND")))

(defun %called-function (designator operator)
  "The function that the operator OPERATOR calls for its argument DESIGNATOR, or an error."
  (let* ((name (and (typep designator 'autolisp-symbol) (autolisp-symbol-name designator)))
         (logical (member name '("AND" "OR") :test #'equal))
         (catching (string= operator "VL-CATCH-ALL-APPLY")))
    (flet ((diverge (autocad bricscad)
             (%divergence "special-form-function" operator (format nil "the special form ~A" name) autocad bricscad)))
      (cond
        ((and catching (or logical (equal name "COMMAND"))) (signal-special-form-applied name))
        ((and logical (not (member operator '("APPLY" "MAPCAR") :test #'string=)))
         (diverge "an error" "it is called")
         (when (%autocad-product-p) (signal-special-form-applied name)))))
    (let ((function (resolve-autolisp-function-designator (check-function-argument-value designator operator))))
      (when (and (not logical) (logical-form-subr-p function))
        (signal-special-form-applied (autolisp-subr-name function)))
      function)))

(defun %applied-function (designator operator)
  "The function that OPERATOR, APPLY or MAPCAR, calls for DESIGNATOR."
  (let* ((name (and (typep designator 'autolisp-symbol) (autolisp-symbol-name designator)))
         (function (cdr (assoc name '(("IF" . %applied-if) ("PROGN" . %applied-progn) ("REPEAT" . %applied-repeat)
                                      ("WHILE" . %applied-while) ("QUOTE" . %applied-quote)
                                      ("COND" . %applied-cond))
                               :test #'equal))))
    (when function
      (%divergence "special-form-function" operator (format nil "the special form ~A" name)
                   "it is called" "an error"))
    (if (and function (not (%bricscad-product-p)))
        (make-core-builtin-subr name function)
        (%called-function designator operator))))

(defun builtin-mapcar (function-designator first-list &rest more-lists)
  ;; AutoCAD does not look at the function when the list is nil: (mapcar 'nosuch nil) is nil (2026-12-29)
  (when (and (null first-list) (null more-lists) (typep function-designator 'autolisp-symbol)
             (null (ignore-errors (%applied-function function-designator "MAPCAR"))))
    (%divergence "nil-argument" "MAPCAR" "a name without a function and nil" "nil" "an error")
    (unless (%bricscad-product-p) (return-from builtin-mapcar nil)))
  (let* ((function (%applied-function function-designator "MAPCAR"))
         (given (cons first-list more-lists))
         (lists (if (%bricscad-product-p)
                    (mapcar (lambda (object)
                              (cond ((or (not (consp object)) (proper-list-p object)) (require-proper-list object "MAPCAR"))
                                    (t (%divergence "improper-list" "MAPCAR" "a dotted list"
                                                    "an error when its end is reached" "its end ignored")
                                       ;; BricsCAD V25 and V27: (90 . 4.0) is the list of 90 (probe-boundaries.lsp)
                                       (%list-of-conses object))))
                            given)
                    given))
         (results '()))
    (flet ((more-p ()
             ;; The lists are looked at in their order before each call; what comes after one that has ended is not
             ;; (AutoCAD 2022: probe-order-of-sorting.lsp, 2026-12-29).
             (loop for tail in lists for list in given
                   do (cond ((consp tail))
                            ((null tail)
                             (when (find-if (lambda (object) (not (listp object))) given)
                               (%divergence "improper-list" "MAPCAR" "what is no list, after one that has ended" "it is passed over"
                                            "an error"))
                             (return nil))
                            (t (when (consp list)
                                 (%divergence "improper-list" "MAPCAR" "a dotted list" "an error when its end is reached"
                                              "its end ignored"))
                               (require-proper-list list "MAPCAR")))
                   finally (return t))))
      (loop while (more-p)
            do (push (apply #'call-autolisp-function
                            function
                            (mapcar #'car lists))
                     results)
               (setf lists (mapcar #'cdr lists))))
    (nreverse results)))

(defun builtin-apply (function-designator argument-list)
  ;; (apply 'function list) — call function with the elements of list
  ;; spread as positional arguments. function-designator is whatever
  ;; resolve-autolisp-function-designator accepts: a subr/usubr, a
  ;; symbol naming a function, or a (lambda ...) / (quote (lambda ...))
  ;; / (function ...) form. nil is permitted in place of an empty
  ;; arg-list.
  (let ((function (%applied-function function-designator "APPLY"))
        (arguments (cond
                     ((null argument-list) '())
                     ((proper-list-p argument-list) argument-list)
                     ((and (consp argument-list)
                           (progn
                             (%divergence "improper-list" "APPLY" "a dotted list of arguments"
                                          "an error" "its end ignored")
                             nil)))
                     ;; A dotted argument list, (apply '+ '(1 . 2)): BricsCAD
                     ;; drops the tail, AutoCAD 2022 signals (catalogue case
                     ;; 172).
                     ((and (consp argument-list) (%bricscad-product-p))
                      (%list-of-conses argument-list))
                     (t
                      (signal-builtin-argument-error
                       :invalid-list-argument
                       "APPLY"
                       "APPLY expects a proper list of arguments, got ~A."
                       (autolisp-string-value (builtin-vl-prin1-to-string argument-list)))))))
    (apply #'call-autolisp-function function arguments)))

(defun builtin-funcall (function-designator &rest arguments)
  "(funcall function argument...), which BricsCAD has without documenting it, and AutoCAD not (probe-all-functions)."
  (apply #'call-autolisp-function (%applied-function function-designator "FUNCALL") arguments))

(defun builtin-eval (form)
  ;; (eval expr) — evaluate the AutoLISP runtime form in the current
  ;; evaluation context. Lets programs evaluate values built at
  ;; runtime (e.g. constructed via list/cons). Routed through the
  ;; compiled-eval model (debugger-public-interface issue): under a debug
  ;; session the form is wrapped + instrumented so it is steppable; outside
  ;; a session this is a plain AUTOLISP-EVAL at full speed.
  (clautolisp.autolisp-runtime:autolisp-compiled-eval form))

(defstruct safearray-data
  (type-tag :variant :type keyword)
  (bounds   '() :type list)
  (storage  nil))

(defun %same-reference-p (a b)
  "Whether A and B are two entity names of one entity, or two references to one ActiveX object."
  (cond ((typep a 'autolisp-ename)
         (and (typep b 'autolisp-ename)
              (equal (autolisp-ename-value a) (autolisp-ename-value b))
              (eq (clautolisp.autolisp-runtime:autolisp-ename-document a)
                  (clautolisp.autolisp-runtime:autolisp-ename-document b))))
        ((typep a 'autolisp-vla-object)
         (and (typep b 'autolisp-vla-object)
              (equal (autolisp-vla-object-value a) (autolisp-vla-object-value b))))))

(defun %equal-arrays-p (a b test)
  "Whether the SAFEARRAYs A and B have the same type and elements that TEST finds equal. AutoCAD does not mind where the
indices begin (probe-equality-of-objects-2.lsp)."
  (let ((one (autolisp-safearray-value a)) (two (autolisp-safearray-value b)))
    (and (typep one 'safearray-data) (typep two 'safearray-data)
         (= (%variant-type-code (safearray-data-type-tag one)) (%variant-type-code (safearray-data-type-tag two)))
         (let ((bounds (safearray-data-bounds one)) (others (safearray-data-bounds two)))
           (or (equal bounds others)
               (and (not (%bricscad-product-p)) (equal (bounds-shape bounds) (bounds-shape others)))))
         (every test (safearray-data-storage one) (safearray-data-storage two)))))

(defun %equal-variants-p (a b test)
  "Whether the VARIANTs A and B have the same type and value. AutoCAD does not look into the arrays of two variants: two
of the same type are equal there."
  (let ((one (autolisp-variant-value a)) (two (autolisp-variant-value b)))
    (and (consp one) (consp two)
         (= (%variant-type-code (car one)) (%variant-type-code (car two)))
         (cond ((and (typep (cdr one) 'autolisp-safearray) (typep (cdr two) 'autolisp-safearray))
                (or (%equal-arrays-p (cdr one) (cdr two) test)
                    (and (eq :autocad (%vendor-product))
                         (= (%variant-type-code (safearray-data-type-tag (autolisp-safearray-value (cdr one))))
                            (%variant-type-code (safearray-data-type-tag (autolisp-safearray-value (cdr two))))))))
               (t (funcall test (cdr one) (cdr two)))))))

(defun %equal-by-parts-p (a b test)
  "Whether A and B, objects of a type that is not compared as numbers are, are EQUAL; TEST compares their parts."
  (cond
    ((eql a b) t)
    ((or (null a) (null b) (numberp a) (numberp b)) nil)
    ((and (consp a) (consp b))
     (loop while (and (consp a) (consp b))
           always (funcall test (pop a) (pop b))
           finally (return (funcall test a b))))
    ((and (typep a 'autolisp-string) (typep b 'autolisp-string))
     (string= (autolisp-string-value a) (autolisp-string-value b)))
    ((and (typep a 'autolisp-symbol) (typep b 'autolisp-symbol))
     (string= (autolisp-symbol-name a) (autolisp-symbol-name b)))
    ((%same-reference-p a b) t)
    ((and (typep a 'autolisp-safearray) (typep b 'autolisp-safearray)) (%equal-arrays-p a b test))
    ((and (typep a 'autolisp-variant) (typep b 'autolisp-variant)) (%equal-variants-p a b test))))

(defun autolisp-equal-p (a b)
  "EQUAL: conses, strings, arrays and variants by content, numbers by value, an integer and a real too; two entity names
of one entity, two references to one ActiveX object (probe-equality-of-objects.lsp, probe-activex-step2a.lsp)."
  (cond ((and (integerp a) (integerp b)) (eql a b))
        ((and (numberp a) (numberp b))
         (if (or (%nan-p a) (%nan-p b)) (eq a b) (= a b)))
        (t (%equal-by-parts-p a b #'autolisp-equal-p))))

(defun autolisp-equal-fuzz-p (a b tolerance &optional strict-bound-p)
  ;; Every NUMERIC LEAF compares within +-TOLERANCE -- recursively, so the
  ;; fuzz reaches the coordinates of a point, the leaves of a nested list,
  ;; and both halves of a dotted pair (equal-list-fuzz.issue). TOLERANCE is
  ;; positive (BUILTIN-EQUAL sees to it). STRICT-BOUND-P: |a-b| must be BELOW
  ;; it (AutoCAD 2022: (equal 1 2 1) and (equal 1.0 1.5 0.5) are nil), not at
  ;; most it (BricsCAD V25: T) -- probe language-parity, 2026-12-11.
  (if (and (numberp a) (numberp b))
      (cond ((or (%nan-p a) (%nan-p b)) (eq a b))
            ((= a b) t)
            (strict-bound-p (< (abs (- a b)) tolerance))
            (t (<= (abs (- a b)) tolerance)))
      (%equal-by-parts-p a b (lambda (one two) (autolisp-equal-fuzz-p one two tolerance strict-bound-p)))))

(defun %equal-and-same-types-p (a b)
  "EQUAL, but an integer is not the real of the same value."
  (if (and (numberp a) (numberp b))
      (and (eq (integerp a) (integerp b)) (autolisp-equal-p a b))
      (%equal-by-parts-p a b #'%equal-and-same-types-p)))

(defun %printed (object)
  (autolisp-string-value (builtin-vl-prin1-to-string object)))

(defun %report-equality (operator a b autocad bricscad)
  (%divergence "equality" operator (format nil "~A and ~A" (%printed a) (%printed b)) autocad bricscad))

(defun %found-equal-p (item element operator strict-product autocad bricscad)
  "Whether ITEM and ELEMENT are EQUAL for OPERATOR, for which STRICT-PRODUCT does not take an integer for a real."
  (and (autolisp-equal-p item element)
       (or (eql item element)
           (%equal-and-same-types-p item element)
           (progn (%report-equality operator item element autocad bricscad)
                  (not (eq strict-product (%vendor-product)))))))

(defun %one-object-p (a b operator)
  "Whether A and B, which are not EQL, are one ActiveX object for OPERATOR, EQ or =: on BricsCAD two references are."
  (when (and (typep a 'autolisp-vla-object) (typep b 'autolisp-vla-object) (%same-reference-p a b))
    (%divergence "equality" operator "two references to one ActiveX object" "nil" "T")
    (%bricscad-product-p)))

(defun builtin-eq (a b)
  ;; Identity, but numbers go by their value, 1 and 1.0 too, strings by
  ;; their characters, and two entity names of one entity are EQ (AutoCAD
  ;; 2022 and BricsCAD V25, probe-equality-of-objects.lsp).
  (if (cond ((and (numberp a) (numberp b)) (autolisp-equal-p a b))
            ((eql a b) t)
            ((and (typep a 'autolisp-string) (typep b 'autolisp-string)) (autolisp-equal-p a b))
            ((typep a 'autolisp-ename) (%same-reference-p a b))
            (t (%one-object-p a b "EQ")))
      (autolisp-true)
      nil))

(defun builtin-equal (a b &optional (fuzz nil fuzz-p))
  ;; AutoLISP allows a third numeric `fuzz` argument that loosens
  ;; numeric comparisons by +-fuzz. Measured on AutoCAD 2022 and BricsCAD
  ;; V25 (probe language-parity, 2026-12-11): a supplied fuzz must be a
  ;; number -- nil, a string or a symbol is a bad-argument error on both --
  ;; a negative fuzz works as its magnitude ((equal 1.0 1.05 -0.1) is T),
  ;; and a 0 fuzz is ordinary equal. AutoCAD's bound is strict, BricsCAD's
  ;; is not (autolisp-equal-fuzz-p).
  (when (and fuzz-p (not (numberp fuzz)))
    (signal-builtin-argument-error
     :invalid-number-argument
     "EQUAL"
     "EQUAL fuzz must be a number, got ~S."
     fuzz))
  (let ((tolerance (if (or (not fuzz-p) (zerop fuzz)) nil (abs fuzz))))
    (cond
      ((null tolerance)
       (if (autolisp-equal-p a b) (autolisp-true) nil))
      (t
       ;; Fuzz applies to numeric leaves at any depth, not just when both
       ;; top-level operands are numbers -- so (equal '(5.0) (list near) 1e-9)
       ;; is T like the scalar case (equal-list-fuzz.issue). A scalar pair is
       ;; just two numeric leaves, so this keeps the old scalar behaviour.
       (if (autolisp-equal-fuzz-p
            a b tolerance
            (ignore-errors
             (clautolisp.autolisp-reader:dialect-feature-for
              (current-evaluation-dialect) :equal-fuzz-strict-bound)))
           (autolisp-true)
           nil)))))

(defun %walked-lists (lists operator)
  "LISTS as VL-EVERY and VL-SOME walk them, or :STRING on BricsCAD, where they answer nil when one is a string."
  (dolist (list lists)
    (unless (typep list 'autolisp-string) (%walked-list list operator)))
  (cond ((every #'listp lists) (copy-list lists))
        (t (%divergence "improper-list" operator "a string for a list" "an error" "nil")
           (unless (%bricscad-product-p) (dolist (list lists) (%walked-list list operator)))
           :string)))

(defun %past-the-ends (tails lists operator)
  "The first of LISTS to end, with its TAIL, checked."
  (loop for tail in tails for list in lists
        unless (consp tail) do (%past-the-end tail list operator) (return)))

(defun builtin-vl-every (function-designator first-list &rest more-lists)
  (let* ((function (%called-function function-designator "VL-EVERY"))
         (all (cons first-list more-lists))
         (lists (%walked-lists all "VL-EVERY")))
    (unless (eq lists :string)
      (loop while (every #'consp lists)
            do (unless (autolisp-true-p (apply #'call-autolisp-function function (mapcar #'car lists)))
                 (return nil))
               (setf lists (mapcar #'cdr lists))
            finally (%past-the-ends lists all "VL-EVERY")
                    (return (autolisp-true))))))

(defun builtin-vl-some (function-designator first-list &rest more-lists)
  (let* ((function (%called-function function-designator "VL-SOME"))
         (all (cons first-list more-lists))
         (lists (%walked-lists all "VL-SOME")))
    (unless (eq lists :string)
      (loop while (every #'consp lists)
            do (let ((result (apply #'call-autolisp-function function (mapcar #'car lists))))
                 (when (autolisp-true-p result) (return result)))
               (setf lists (mapcar #'cdr lists))
            finally (%past-the-ends lists all "VL-SOME")
                    (return nil)))))

(defun %member-if (wanted-p object operator)
  "The part of the list OBJECT that begins with an element for which WANTED-P is true. On BricsCAD, the end of a dotted
list when there is none."
  (let ((tail (%walked-list object operator)))
    (loop while (consp tail)
          do (when (funcall wanted-p (car tail)) (return-from %member-if tail))
             (setf tail (cdr tail)))
    (%past-the-end tail object operator)
    tail))

(defun builtin-vl-member-if (function-designator object)
  (let ((function (%called-function function-designator "VL-MEMBER-IF")))
    (%member-if (lambda (element) (autolisp-true-p (call-autolisp-function function element))) object "VL-MEMBER-IF")))

(defun builtin-vl-member-if-not (function-designator object)
  (let ((function (%called-function function-designator "VL-MEMBER-IF-NOT")))
    (%member-if (lambda (element) (autolisp-false-p (call-autolisp-function function element))) object "VL-MEMBER-IF-NOT")))

(defun builtin-vl-remove-if (function-designator object)
  (let ((function (%called-function function-designator "VL-REMOVE-IF")))
    (%without (lambda (element) (autolisp-true-p (call-autolisp-function function element))) object "VL-REMOVE-IF")))

(defun builtin-vl-remove-if-not (function-designator object)
  (let ((function (%called-function function-designator "VL-REMOVE-IF-NOT")))
    (%without (lambda (element) (autolisp-false-p (call-autolisp-function function element))) object "VL-REMOVE-IF-NOT")))

(defun builtin-car (object)
  (cond
    ((null object) nil)
    ((consp object) (car object))
    (t
     (signal-builtin-argument-error
      :invalid-list-argument
      "CAR"
      "CAR expects a list, got ~S."
      object))))

(defun builtin-cdr (object)
  (cond
    ((null object) nil)
    ((consp object) (cdr object))
    (t
     (signal-builtin-argument-error
      :invalid-list-argument
      "CDR"
      "CDR expects a list or dotted pair, got ~S."
      object))))

;; The CAxR / CDxR / CAxxR / CDxxR family. Each one is a composition
;; of CAR and CDR walked right-to-left over the letters between `c'
;; and the trailing `r'. Each step delegates to builtin-car /
;; builtin-cdr so a non-list argument anywhere along the chain
;; produces the standard "X expects a list" diagnostic with the
;; proper builtin name.

(defmacro define-cxxr (name letters)
  `(defun ,(intern (format nil "BUILTIN-~A" name)) (object)
     (let ((value object))
       ,@(loop for c across (reverse letters)
               collect (case c
                         (#\A `(setf value
                                     (cond
                                       ((null value) nil)
                                       ((consp value) (car value))
                                       (t (signal-builtin-argument-error
                                           :invalid-list-argument
                                           ,name
                                           ,(format nil "~A expects a list, got ~~S." name)
                                           value)))))
                         (#\D `(setf value
                                     (cond
                                       ((null value) nil)
                                       ((consp value) (cdr value))
                                       (t (signal-builtin-argument-error
                                           :invalid-list-argument
                                           ,name
                                           ,(format nil "~A expects a list, got ~~S." name)
                                           value)))))))
       value)))

(define-cxxr "CAAR"  "AA")
(define-cxxr "CADR"  "AD")
(define-cxxr "CDAR"  "DA")
(define-cxxr "CDDR"  "DD")
(define-cxxr "CAAAR" "AAA")
(define-cxxr "CAADR" "AAD")
(define-cxxr "CADAR" "ADA")
(define-cxxr "CADDR" "ADD")
(define-cxxr "CDAAR" "DAA")
(define-cxxr "CDADR" "DAD")
(define-cxxr "CDDAR" "DDA")
(define-cxxr "CDDDR" "DDD")
(define-cxxr "CAAAAR" "AAAA")
(define-cxxr "CAAADR" "AAAD")
(define-cxxr "CAADAR" "AADA")
(define-cxxr "CAADDR" "AADD")
(define-cxxr "CADAAR" "ADAA")
(define-cxxr "CADADR" "ADAD")
(define-cxxr "CADDAR" "ADDA")
(define-cxxr "CADDDR" "ADDD")
(define-cxxr "CDAAAR" "DAAA")
(define-cxxr "CDAADR" "DAAD")
(define-cxxr "CDADAR" "DADA")
(define-cxxr "CDADDR" "DADD")
(define-cxxr "CDDAAR" "DDAA")
(define-cxxr "CDDADR" "DDAD")
(define-cxxr "CDDDAR" "DDDA")
(define-cxxr "CDDDDR" "DDDD")

(defun builtin-cons (first second)
  (cons first second))

(defun builtin-list (&rest objects)
  objects)

(defun proper-list-p (object)
  (loop
    while (consp object)
    do (setf object (cdr object))
    finally (return (null object))))

(defun %list-of-conses (object)
  "The elements of the list OBJECT without the tail of a dotted one."
  (loop while (consp object) collect (pop object)))

(defun %divergence (tag operator given autocad bricscad)
  "Report a call the products answer differently (REPORT-VENDOR-DIVERGENCE)."
  (clautolisp.autolisp-runtime:report-vendor-divergence tag operator given autocad bricscad))

(defun %truncated-index (object operator-name &optional lowest highest)
  "OBJECT, a real, as BricsCAD takes it where an integer is due by CHR, NTH,
SUBSTR, BOOLE, LSH, VL-STRING-ELT, the starts of the VL-STRING- searches, the
modes and precisions of the unit functions: truncated to the integer. Any other object, and any other dialect: OBJECT itself -- AutoCAD
refuses a real. ITOA, LOGAND, ~, GCD, VL-LIST->STRING refuse it on BricsCAD
too (V25 / V27, probe-catalogue-gaps-5.lsp and -6.lsp, 2026-12-23).
Reported [real-for-integer], but for an integer below LOWEST or above HIGHEST,
which BricsCAD refuses as well."
  (if (and (typep object 'double-float)
           (not (%nan-p object))
           (< (abs object) 1d18))
      (let ((integer (values (truncate object))))
        (unless (or (and lowest (< integer lowest)) (and highest (> integer highest)))
          (%divergence "real-for-integer" operator-name
                       (lambda ()
                         (format nil "the real ~A for an integer"
                                 (autolisp-string-value (builtin-vl-prin1-to-string object))))
                       "an error" "the real truncated"))
        (if (%bricscad-product-p) integer object))
      object))

(defun require-proper-list (object operator-name)
  (unless (proper-list-p object)
    (signal-builtin-argument-error
     :invalid-proper-list-argument
     operator-name
     "~A expects a proper list, got ~S."
     operator-name
     object))
  object)

(declaim (inline autolisp-value=))
(defun autolisp-value= (left right)
  (autolisp-equal-p left right))

(defun builtin-append (&rest lists)
  ;; Measured on AutoCAD 2022 and BricsCAD V25 / V27 (catalogue cases 158-160,
  ;; probe-catalogue-gaps-5.lsp): an argument that is no list is an error, the
  ;; last one too. A dotted list is an error on AutoCAD wherever it stands;
  ;; BricsCAD drops its tail but in the last place, (append '(1 . 2) '(3 . 4))
  ;; being (1 3 . 4), and answers the first of two when the second is nil:
  ;; (append '(1 . 2) nil) is (1 . 2), (append nil '(1 . 2) nil) (1).
  ;; The other dialects accept a dotted list in the last place.
  (dolist (list lists)
    (unless (listp list)
      (signal-builtin-argument-error
       :invalid-list-argument
       "APPEND"
       "APPEND expects a list, got ~A."
       (autolisp-string-value (builtin-vl-prin1-to-string list)))))
  (unless (every #'proper-list-p lists)
    (%divergence "improper-list" "APPEND" "a dotted list"
                 "an error" "its end ignored, but in the last place"))
  (case (%vendor-product)
    (:bricscad
     (if (and (= 2 (length lists)) (null (second lists)))
         (first lists)
         (apply #'append (append (mapcar #'%list-of-conses (butlast lists))
                                 (last lists)))))
    (t
     (dolist (list (if (%autocad-dialect-p) lists (butlast lists)))
       (require-proper-list list "APPEND"))
     (apply #'append lists))))

(defun %nearly-the-key-p (key candidate)
  "BricsCAD's ASSOC takes numbers that differ by 1e-10 or less for the same, in lists too; EQUAL and MEMBER do not
(V25, probe-equality-of-objects-2.lsp). KEY and CANDIDATE are not EQUAL."
  (when (and (or (and (numberp key) (numberp candidate) (not (and (integerp key) (integerp candidate))))
                 (and (consp key) (consp candidate))
                 (and (typep key 'autolisp-safearray) (typep candidate 'autolisp-safearray)))
             (autolisp-equal-fuzz-p key candidate 1d-10))
    (%report-equality "ASSOC" key candidate "not the same" "the same")
    (%bricscad-product-p)))

(defun builtin-assoc (key alist)
  (let ((tail (%walked-list alist "ASSOC")))
    (loop while (consp tail)
          do (let ((entry (car tail)))
               (unless (consp entry)
                 (signal-builtin-argument-error
                  :invalid-alist-argument
                  "ASSOC"
                  "ASSOC expects an alist, got entry ~S."
                  entry))
               (when (or (autolisp-value= key (car entry)) (%nearly-the-key-p key (car entry)))
                 (return-from builtin-assoc entry)))
             (setf tail (cdr tail)))
    (%past-the-end tail alist "ASSOC")
    nil))

(defun builtin-length (object)
  (require-proper-list object "LENGTH")
  (length object))

(defun builtin-nth (index object)
  ;; Both products walk the conses up to INDEX and no further, so a dotted
  ;; tail beyond it does not matter: (nth 0 '(1 . 2)) is 1. NIL has no element
  ;; at all: (nth 0 nil) is an error, where (nth 5 '(1 2)) is nil (AutoCAD
  ;; 2022, BricsCAD V25 / V27; catalogue cases 147, 149, 192,
  ;; probe-catalogue-gaps-5.lsp).
  (let ((position (%truncated-index index "NTH" 0)))
    (unless (typep position '(integer 0 2147483647))
      (signal-builtin-argument-error
       :invalid-index-argument
       "NTH"
       "NTH expects a non-negative AutoLISP integer index, got ~S."
       index))
    (unless (consp object)
      (signal-builtin-argument-error
       :invalid-list-argument
       "NTH"
       "NTH expects a list of one element or more, got ~S."
       object))
    (let ((tail object))
      (loop repeat position
            while (consp tail)
            do (setf tail (cdr tail)))
      (cond ((consp tail) (car tail))
            ((null tail) nil)
            (t (require-proper-list object "NTH"))))))

(defun builtin-reverse (object)
  ;; (reverse '(1 . 2)) is an error on AutoCAD and kills BricsCAD (catalogue
  ;; case 157). Under its dialects, when only warnings are asked for
  ;; (--portability-warning-mode warn), the end of the list is ignored.
  (cond ((and (consp object) (not (proper-list-p object)))
         (clautolisp.autolisp-runtime:report-vendor-crash
          "REVERSE" "a dotted list" :bricscad "BricsCAD crashes")
         (unless (%bricscad-product-p)
           (require-proper-list object "REVERSE"))
         (let ((result '()))
           (loop while (consp object) do (push (pop object) result))
           result))
        (t
         (require-proper-list object "REVERSE")
         (reverse object))))

(defun builtin-last (object)
  ;; (last '(1 . 2)) is 1 on BricsCAD, an error on AutoCAD (catalogue case 152).
  (when (and (consp object) (not (proper-list-p object)))
    (%divergence "improper-list" "LAST" "a dotted list" "an error" "its last element"))
  (unless (and (consp object) (%bricscad-product-p))
    (require-proper-list object "LAST"))
  (if (null object)
      nil
      (loop
        while (consp (cdr object))
        do (setf object (cdr object))
        finally (return (car object)))))

(defun builtin-member (item object)
  (let ((tail (%walked-list object "MEMBER")))
    (loop while (consp tail)
          do (when (autolisp-value= item (car tail)) (return-from builtin-member tail))
             (setf tail (cdr tail)))
    (%past-the-end tail object "MEMBER")
    nil))

(defun %replaced-by-subst-p (old element)
  "Whether SUBST replaces ELEMENT, which is OLD or EQUAL to it: BricsCAD does not take 1 for 1.0, nor an array or a variant
for another one."
  (cond ((and (or (typep old 'autolisp-safearray) (typep old 'autolisp-variant)) (not (eq old element)))
         (when (autolisp-equal-p old element)
           (%divergence "equality" "SUBST" "two equal arrays or variants" "the same" "not the same")
           (not (%bricscad-product-p))))
        (t (%found-equal-p old element "SUBST" :bricscad "the same" "not the same"))))

(defun builtin-subst (new old list)
  ;; The elements of LIST only, not those of its sublists, and no tail: on
  ;; AutoCAD 2022 and BricsCAD V25 / V27 (subst 1 2 '(2 (2) 3)) is (1 (2) 3)
  ;; and (subst 1 '(2) '(1 2)) is (1 2) (probe-catalogue-gaps-5.lsp,
  ;; 2026-12-23); this used to walk the whole tree. An atom, or the tail of a
  ;; dotted list, is an error on AutoCAD; BricsCAD answers the atom (catalogue
  ;; case 180) and drops the tail. The other dialects keep both as they are.
  (let ((product (%vendor-product)))
    (labels ((tail-value (tail)
               (when tail
                 (if (consp list)
                     (%divergence "improper-list" "SUBST" "a dotted list"
                                  "an error" "its end dropped")
                     (%divergence "improper-list" "SUBST" "an atom for its list"
                                  "an error" "the atom")))
               (cond ((null tail) nil)
                     ((eq product :autocad)
                      (signal-builtin-argument-error
                       :invalid-list-argument
                       "SUBST"
                       "SUBST expects a proper list, got ~S."
                       list))
                     ((and (eq product :bricscad) (consp list)) nil)
                     (t tail))))
      (let ((elements (loop with tail = list
                            while (consp tail)
                            collect (let ((element (pop tail)))
                                      (if (%replaced-by-subst-p old element) new element))
                              into result
                            finally (return (cons (tail-value tail) result)))))
        (append (rest elements) (first elements))))))

(defun builtin-vl-consp (object)
  (if (consp object)
      (autolisp-true)
      nil))

(defun builtin-vl-list* (&rest arguments)
  (unless arguments
    (signal-builtin-argument-error
     :wrong-number-of-arguments
     "VL-LIST*"
     "VL-LIST* expects at least one argument."))
  (if (null (rest arguments))
      (first arguments)
      (apply #'list* arguments)))

(defun require-string (object operator-name)
  (unless (typep object 'autolisp-string)
    (signal-builtin-argument-error
     :invalid-string-argument
     operator-name
     "~A expects an AutoLISP string, got ~S."
     operator-name
     object))
  object)

(defun require-file (object operator-name)
  (unless (typep object 'autolisp-file)
    (signal-builtin-argument-error
     :invalid-file-argument
     operator-name
     "~A expects an AutoLISP file descriptor, got ~S."
     operator-name
     object))
  object)

(defun require-open-file-stream (file operator-name)
  (let ((stream (autolisp-file-stream (require-file file operator-name))))
    (unless stream
      (signal-builtin-argument-error
       :closed-file-descriptor
       operator-name
       "~A expects an open file descriptor."
       operator-name))
    stream))

(defun absolute-path-string-p (string)
  (or (uiop:absolute-pathname-p (pathname string))
      (and (>= (length string) 2)
           (alpha-char-p (char string 0))
           (char= #\: (char string 1)))
      (and (>= (length string) 2)
           (char= #\\ (char string 0))
           (char= #\\ (char string 1)))))

(defun normalize-path-string (string)
  ;; AutoLISP accepts both slash and backslash delimiters in pathname-oriented APIs.
  (substitute #\/ #\\ string))

(defun ensure-directory-string (string)
  "STRING as a DIRECTORY-form path: separators normalised, and a trailing `/'
appended when the (non-empty) string lacks one, so its last segment parses as
a directory component rather than a file NAME. AutoCAD and BricsCAD treat a
directory named with or without its final separator alike; clautolisp must too
\(cador-vl-directory-files-windows-directory-selector.issue) — the un-suffixed
form otherwise let the last segment be folded/mapped as a filename, so the
directory selector `-1' missed a Windows-mapped path after a legitimate
vl-string-right-trim. Empty string is returned unchanged (a relative default)."
  (let ((s (normalize-path-string string)))
    (if (and (plusp (length s)) (not (char= (char s (1- (length s))) #\/)))
        (concatenate 'string s "/")
        s)))

(defun directory-prefix-p (string)
  (let ((normalized (normalize-path-string string)))
    (or (absolute-path-string-p normalized)
        (position #\/ normalized))))

(defun %map-in-safe (string)
  ;; MAP-IN, but a path the mapping layer can't place (UNMAPPABLE-PATH — e.g.
  ;; a foreign-frame absolute path with no mount entry) must NOT escape a
  ;; file builtin as a raw CL condition. Fall back to the input string: the
  ;; host's open/probe then simply reports not-found, so findfile/open return
  ;; nil and load raises a proper AutoLISP LOAD-FILE-NOT-FOUND — never a raw
  ;; UNMAPPABLE-PATH out of an AutoLISP function. (Surfaced on the MSYS2
  ;; runner: findfile "/no/such/path" leaked UNMAPPABLE-PATH.)
  (handler-case (clautolisp.pathname-mapping:map-in-namestring string)
    (clautolisp.pathname-mapping:unmappable-path () string)))

(defun %map-out-safe (string)
  ;; MAP-OUT with the same unmappable-path fallback as %MAP-IN-SAFE.
  (handler-case (clautolisp.pathname-mapping:map-out-namestring string)
    (clautolisp.pathname-mapping:unmappable-path () string)))

;;; --- Case-insensitive path resolution ------------------------------
;;;
;;; case-insensitive-pathname-resolution.issue. An AutoLISP corpus
;;; written on Windows and macOS has never had its path spellings
;;; checked, because those filesystems are case-insensitive and nothing
;;; there sanctions a mismatch. The same corpus fails on Linux, and the
;;; failure can come from a path nobody wrote as a literal -- in the
;;; incident behind this feature the path was derived from a CLASS NAME,
;;; whose case is a naming convention unrelated to the disk. No code
;;; review would have caught it.
;;;
;;; With CLAUTOLISPCASEINSENSITIVEPATHS at 1, every incoming path is
;;; walked against the filesystem and returned under its REAL name.
;;; Normalising matters as much as finding: what FINDFILE hands back is
;;; stored and reused, so returning the name as written would fail on the
;;; next round.
;;;
;;; Default 0. This widens what a program can reach -- the request's own
;;; "/ETC/PASSWD" example is also its warning -- so switching it on is a
;;; deliberate act by the program or the harness, never the default.

(defvar *path-case-directory-cache* (make-hash-table :test #'equal)
  "Directory listing cache for the case-folding walk, keyed by directory
namestring. Without it, a LOAD loop over a deep tree would re-read every
parent directory for every component. Populated only on a miss -- an
exact match short-circuits and never lists anything, which is the common
case -- and self-healing: %PATH-CASE-MATCH re-reads a directory once
before concluding a component is absent, so a file created earlier in the
same run cannot be hidden by a stale entry.")

(defun clear-path-case-directory-cache ()
  "Forget every cached directory listing. For tests, and for a caller
that has just changed a tree out from under the cache."
  (clrhash *path-case-directory-cache*)
  nil)

(defun %case-insensitive-paths-enabled-p ()
  "True when CLAUTOLISPCASEINSENSITIVEPATHS is non-zero. Reads the sysvar
on every call, so (setvar \"CLAUTOLISPCASEINSENSITIVEPATHS\" 1) takes
effect immediately, as a sysvar should. 0 in a host-less context."
  (plusp (%host-sysvar-integer (ignore-errors (current-evaluation-host))
                               "CLAUTOLISPCASEINSENSITIVEPATHS" 0)))

(defun %path-case-entry-names (directory)
  "The names of the entries directly under DIRECTORY, files and
subdirectories alike. NIL when it cannot be read -- an unreadable
directory makes the walk fail to find, never signal."
  (handler-case
      (append
       (mapcar #'file-namestring (uiop:directory-files directory))
       (mapcar (lambda (sub)
                 (let ((last (car (last (pathname-directory
                                         (uiop:ensure-directory-pathname sub))))))
                   (if (stringp last) last (string last))))
               (uiop:subdirectories directory)))
    (error () nil)))

(defun %path-case-directory-entries (directory &key refresh)
  "%PATH-CASE-ENTRY-NAMES through *PATH-CASE-DIRECTORY-CACHE*."
  (let ((key (namestring (uiop:ensure-directory-pathname directory))))
    (when refresh (remhash key *path-case-directory-cache*))
    (multiple-value-bind (cached hit) (gethash key *path-case-directory-cache*)
      (if hit
          cached
          (setf (gethash key *path-case-directory-cache*)
                (%path-case-entry-names
                 (uiop:ensure-directory-pathname directory)))))))

(defun %signal-ambiguous-path-case (who written directory candidates)
  "Refuse to choose between several entries of DIRECTORY that differ from
the written component only by case.

The request asks for this explicitly, and it is right: on a
case-sensitive filesystem `dial/' and `DIAL/' can coexist, so picking one
silently would be worse than the failure this feature exists to remove --
the program would read a file nobody named. The error NAMES the
candidates, because the only useful thing to say here is which spellings
exist."
  (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
   :ambiguous-path-case
   "~A ~S: ~D entries of ~S differ only by case (~{~S~^, ~}); ~
CLAUTOLISPCASEINSENSITIVEPATHS will not choose between them."
   (or who "path resolution") written (length candidates)
   (namestring directory) candidates))

(defun %path-case-match (directory component who written)
  "The one entry of DIRECTORY equal to COMPONENT ignoring case, or NIL
when there is none. Signals when more than one matches. Never called for
a component that matched exactly -- an exact match wins before any
directory is listed."
  (flet ((matching (entries)
           (remove-if-not (lambda (entry) (string-equal entry component))
                          entries)))
    (let ((found (matching (%path-case-directory-entries directory))))
      (when (null found)
        ;; A miss can be a stale listing -- a file this same run created
        ;; after the directory was cached. Re-read once before concluding.
        (setf found (matching (%path-case-directory-entries directory
                                                            :refresh t))))
      (cond
        ((null found) nil)
        ((null (cdr found)) (first found))
        (t (%signal-ambiguous-path-case who written directory
                                        (sort (copy-list found) #'string<)))))))

(defun %path-case-root-and-components (namestring)
  "Split an absolute normalized NAMESTRING into its root prefix (which is
never folded) and the components to walk."
  (flet ((parts (string)
           (remove "" (uiop:split-string string :separator "/")
                   :test #'string=)))
    (if (and (>= (length namestring) 3)
             (alpha-char-p (char namestring 0))
             (char= #\: (char namestring 1))
             (char= #\/ (char namestring 2)))
        (values (subseq namestring 0 3) (parts (subseq namestring 3)))
        (values "/" (parts namestring)))))

(defun %path-case-exists-p (namestring)
  (or (uiop:file-exists-p namestring)
      (uiop:directory-exists-p (uiop:ensure-directory-pathname namestring))))

(defun %resolve-path-case (namestring who leaf)
  "Walk the absolute NAMESTRING component by component against the
filesystem, returning (VALUES REAL-NAMESTRING FOLDED-P), or (VALUES NIL
NIL) when some component has no match at all.

Per component, in the order the request specifies:
  1. an exact match wins, without listing the directory at all;
  2. otherwise a UNIQUE case-insensitive match is taken;
  3. otherwise the ambiguity is an error naming the candidates.

LEAF says what to do with the LAST component, which is the delicate part:

  :must-exist     resolve it like any other -- the file has to be there.
  :as-written     take it verbatim. This is CREATION: (open \"Rapport.txt\"
                  \"w\") must create Rapport.txt and must NOT fall back
                  onto a pre-existing RAPPORT.TXT, which would overwrite a
                  file the author never named. The DIRECTORIES leading to
                  it are still folded, so creating into DIAL/ when the disk
                  says dial/ works.
  :prefer-existing  fold if it resolves, take it as written if not. This
                  is APPEND, the mixed case the request asks to decide
                  explicitly: \"a\" means add to that file if it is there,
                  create it otherwise, so it reads like a read when the
                  file exists and like a creation when it does not."
  (multiple-value-bind (root components)
      (%path-case-root-and-components namestring)
    (let ((current root)
          (folded nil)
          (count (length components)))
      (loop for component in components
            for index from 1
            for lastp = (= index count)
            do (let ((candidate (concatenate 'string current component)))
                 (cond
                   ((and lastp (eq leaf :as-written))
                    (setf current candidate))
                   ((%path-case-exists-p candidate)
                    (setf current candidate))
                   (t
                    (let ((match (%path-case-match current component who
                                                   namestring)))
                      (cond
                        (match
                         (setf current (concatenate 'string current match)
                               folded t))
                        ((and lastp (eq leaf :prefer-existing))
                         (setf current candidate))
                        (t
                         (return-from %resolve-path-case (values nil nil)))))))
                 (unless lastp
                   (setf current (concatenate 'string current "/")))))
      (values current folded))))

(defun %fold-path-case (namestring who &optional (leaf :must-exist))
  "NAMESTRING resolved against the filesystem without regard to case, or
NAMESTRING itself when the sysvar is off or nothing matches.

Returning the input unchanged on a miss is deliberate: the caller then
fails exactly as it did before, with its own diagnostic. This function
adds a way to succeed; it never changes how things fail.

Emits `[path-case]' when — and only when — a fold actually happened."
  (if (not (%case-insensitive-paths-enabled-p))
      namestring
      (multiple-value-bind (resolved folded)
          (%resolve-path-case namestring who leaf)
        (cond
          ((null resolved) namestring)
          (folded
           (clautolisp.autolisp-runtime:emit-path-case-portability-warning
            namestring resolved (or who "PATH"))
           resolved)
          (t resolved)))))

(defun %fold-pathname-case (pathname who &optional (leaf :must-exist))
  "%FOLD-PATH-CASE over a PATHNAME, returning a pathname. The walk needs
an absolute namestring, so a pathname that is not absolute is handed back
untouched -- every caller here has already merged with the current
directory."
  (if (and (%case-insensitive-paths-enabled-p)
           (uiop:absolute-pathname-p pathname))
      (let* ((directoryp (null (pathname-name pathname)))
             (string (namestring pathname))
             (trimmed (if (and directoryp (> (length string) 1)
                               (char= #\/ (char string (1- (length string)))))
                          (subseq string 0 (1- (length string)))
                          string))
             (folded (%fold-path-case trimmed who leaf)))
        (if (eq folded trimmed)
            pathname
            (if directoryp
                (uiop:ensure-directory-pathname folded)
                (pathname folded))))
      pathname))

(defun resolve-open-pathname (string &optional who (leaf :must-exist))
  ;; MAP-IN the user/run-frame string to the physical string the host CL
  ;; can open (clautolisp-windows-pathname-mapping spec §4.3).  On
  ;; macOS/Linux this is the identity mapping, so NORMALIZED is unchanged.
  ;;
  ;; LEAF is passed through to the case-folding walk: the builtins that
  ;; CREATE through this function (vl-mkdir, the destination of
  ;; vl-file-copy, the new name of vl-file-rename) pass :as-written so the
  ;; name they were given is the name that appears on disk.
  (let ((normalized (%map-in-safe (normalize-path-string string))))
    (%fold-pathname-case
     (if (absolute-path-string-p normalized)
         (pathname normalized)
         (merge-pathnames normalized
                          (pathname (autolisp-current-directory))))
     who leaf)))

(defun resolve-open-search-pathname (string &optional who (leaf :must-exist))
  "Resolve STRING for OPEN. An absolute name is used directly. A relative
name is first searched through the effective support dirs (so OPEN
honours the support search path like LOAD); when no existing file
matches — e.g. creating a new file for write — it falls back to the
current directory. With the default support path (the cwd) this is
identical to a plain cwd merge.

LEAF carries OPEN's mode into the case-folding walk: \"r\" resolves the
leaf, \"w\" takes it as written, \"a\" prefers an existing one. See
%RESOLVE-PATH-CASE.

An absolute name is MAP-IN'd first so OPEN accepts a user/run-frame path
(a /c/… MSYS path on the Windows runner) the same way LOAD and the
vl-file-* builtins do via RESOLVE-OPEN-PATHNAME
(windows-msys-paths-in-autolisp-load.issue). A relative name is left
untouched by MAP-IN (TO-CANONICAL passes relatives through) and still
walks the support search below."
  (let ((normalized (%map-in-safe (normalize-path-string string))))
    (cond
      ((absolute-path-string-p normalized)
       (%fold-pathname-case (pathname normalized) who leaf))
      (t
       (let ((located (search-path-list-for-file normalized
                                                 (%effective-support-dirs)
                                                 who)))
         (if located
             (pathname located)
             (%fold-pathname-case
              (merge-pathnames normalized
                               (pathname (autolisp-current-directory)))
              who leaf)))))))

(defun search-path-list-for-file (filename directories &optional who)
  ;; Each support directory is tried exactly as before; the case-folding
  ;; walk only runs on the ones a strict probe missed, so a corpus whose
  ;; spellings are right pays nothing and the search order is unchanged.
  (let ((normalized (normalize-path-string filename)))
    (unless (directory-prefix-p normalized)
      (dolist (directory directories nil)
        (let* ((base (pathname directory))
               (candidate (merge-pathnames normalized base))
               (located (present-file candidate)))
          (when (and (null located) (%case-insensitive-paths-enabled-p))
            (let ((folded (%fold-pathname-case candidate who :must-exist)))
              (unless (equal folded candidate)
                (setf located (present-file folded)))))
          (when located
            (return (namestring located))))))))

(defun resolve-directory-pathname (directory-string operator-name
                                   &optional (leaf :must-exist))
  ;; LEAF is :as-written for VL-MKDIR: (vl-mkdir "newdir") beside an
  ;; existing NEWDIR must create newdir, not quietly resolve onto the
  ;; other one and report success for a directory it did not make.
  ;;
  ;; MAP-IN the user/run-frame directory so a /c/… MSYS path names the
  ;; same directory the vl-file-* builtins reach through
  ;; RESOLVE-OPEN-PATHNAME (windows-msys-paths-in-autolisp-load.issue); a
  ;; relative name is passed through unchanged by MAP-IN.
  (let ((normalized (%map-in-safe (ensure-directory-string directory-string))))
    (handler-case
        (%fold-pathname-case
         (uiop:ensure-directory-pathname
          (if (absolute-path-string-p normalized)
              (pathname normalized)
              (merge-pathnames normalized
                               (pathname (autolisp-current-directory)))))
         operator-name
         leaf)
      (error ()
        (signal-builtin-argument-error
         :invalid-directory-argument
         operator-name
         "~A expects a valid directory pathname, got ~S."
         operator-name
         directory-string)))))

(defun pathname-entry-name (pathname directoryp)
  (if directoryp
      (let* ((components (pathname-directory (uiop:ensure-directory-pathname pathname)))
             (last-component (car (last components))))
        (etypecase last-component
          (string last-component)
          (symbol (string last-component))))
      (file-namestring pathname)))

(defun wildcard-char= (pattern-char candidate-char)
  (char-equal pattern-char candidate-char))

(defun wildcard-match-p (pattern string)
  (labels ((match (pattern-index string-index)
             (cond
               ((= pattern-index (length pattern))
                (= string-index (length string)))
               ((char= #\* (char pattern pattern-index))
                (or (match (1+ pattern-index) string-index)
                    (and (< string-index (length string))
                         (match pattern-index (1+ string-index)))))
               ((char= #\? (char pattern pattern-index))
                (and (< string-index (length string))
                     (match (1+ pattern-index) (1+ string-index))))
               ((< string-index (length string))
                (and (wildcard-char= (char pattern pattern-index)
                                     (char string string-index))
                     (match (1+ pattern-index) (1+ string-index))))
               (t
                nil))))
    (match 0 0)))

(defun normalized-directory-pattern (pattern)
  (let ((value (normalize-path-string pattern)))
    (if (string= value "*.*")
        "*"
        value)))

(defun directory-selector-kind (directories)
  ;; An omitted / nil selector is 0, files AND directories: the Autodesk
  ;; reference's default, and what AutoCAD 2022, BricsCAD V25 and V26 do
  ;; (error-processing catalogue case 464;
  ;; vl-directory-files-dot-entries-and-default-selector).
  (let ((selector (if (null directories)
                      0
                      (require-int32 directories "VL-DIRECTORY-FILES"))))
    (cond
      ((= selector -1) :directories)
      ((= selector 0) :both)
      ((<= 1 selector 2) :files)
      (t
       (signal-builtin-argument-error
        :invalid-directory-selector
        "VL-DIRECTORY-FILES"
        "VL-DIRECTORY-FILES selector must be -1, 0, 1 or 2, got ~S."
        directories)))))

(defun collect-directory-entries (directory selector pattern)
  ;; "." and ".." are directory entries, listed first and filtered by the
  ;; pattern like any other name ("*" and "*.*" match them, "*.lsp" does
  ;; not), as on AutoCAD 2022, BricsCAD V25 and V26
  ;; (vl-directory-files-dot-entries-and-default-selector). UIOP never
  ;; returns them, so they are added here.
  (let ((results '()))
    (flet ((maybe-add-name (name)
             (when (if (and (string/= "" (string-right-trim "." pattern)) (char= #\. (char pattern (1- (length pattern)))))
                       ;; "*." is every name without an extension
                       (and (or (string= name ".") (string= name "..") (not (find #\. name)))
                            (wildcard-match-p (string-right-trim "." pattern) name))
                       (wildcard-match-p pattern name))
               (push (make-autolisp-string name) results))))
      (when (member selector '(:directories :both))
        (maybe-add-name ".")
        (maybe-add-name ".."))
      (when (member selector '(:files :both))
        (dolist (pathname (uiop:directory-files directory))
          (maybe-add-name (pathname-entry-name pathname nil))))
      (when (member selector '(:directories :both))
        (dolist (pathname (uiop:subdirectories directory))
          (maybe-add-name (pathname-entry-name pathname t)))))
    (nreverse results)))

(defun split-filename-components (filename)
  "The directory of FILENAME, the name in it, and the place in that of the dot before the extension, or nil. The separators
stay as they are. Each product has its own idea of the root and of names of dots (probe-string-functions.lsp,
probe-letter-case.lsp, 2026-12-29)."
  (flet ((separatorp (character) (find character "/\\"))
         (differs (given autocad bricscad)
           (%divergence "string-place" "VL-FILENAME-" given autocad bricscad)))
    (let* ((bricscad-p (%bricscad-product-p))
           (last-separator (position-if #'separatorp filename :from-end t))
           (drive (and (<= 2 (length filename)) (char= #\: (char filename 1)) (alpha-char-p (char filename 0))))
           (start (cond (last-separator (1+ last-separator)) (drive 2) (t 0)))
           (leaf (subseq filename start))
           (short (if last-separator (subseq filename 0 last-separator) (subseq filename 0 start)))
           (long (if last-separator
                     (let ((bare (string-right-trim "/\\" short)))
                       (if (or (string= bare "") (and drive (= 2 (length bare))))
                           (subseq filename 0 (1+ (length bare)))
                           bare))
                     short))
           (dot (position #\. leaf :from-end t))
           (dots-p (and dot (or (= dot 0) (every (lambda (c) (char= c #\.)) leaf)))))
      (values (if bricscad-p short long)
              leaf
              (if (and dots-p (not bricscad-p)) nil dot)
              (lambda (what)
                (ecase what
                  (:directory (unless (string= short long)
                                (differs "a file in the root" "the root with its separator" "without it")))
                  (:name (when dots-p
                           (differs "a name that begins with its last dot" "a name without extension"
                                    "an extension")))))))))

(defun open-direction-and-options (mode)
  "The first letter of MODE, of either case, counts. AutoCAD ignores the rest, and opens nothing for an empty text; for
BricsCAD the rest must be letters of the C runtime (probe-file-functions.lsp, 2026-12-30). NIL when nothing is opened."
  (let ((kind (if (string= mode "") nil (char-downcase (char mode 0)))))
    (cond
      ((null kind)
       (%divergence "file-answer" "OPEN" "an empty mode" "nil" "an error")
       (when (%bricscad-product-p) (%refused-open-mode mode))
       nil)
      ((not (find kind "rwa")) (%refused-open-mode mode))
      ((and (notevery (lambda (c) (find c "+btcnTDRS ")) (subseq mode 1))
            (or (%divergence "file-answer" "OPEN" "a mode such as \"write\"" "its first letter counts" "nil") t)
            (%bricscad-product-p))
       nil)
      (t (ecase kind
           (#\r (values :input nil nil))
           (#\w (values :output :supersede :create))
           (#\a (values :output :append :create)))))))

(defun %refused-open-mode (mode)
  (signal-builtin-argument-error
   :invalid-open-mode "OPEN" "OPEN mode must begin with \"r\", \"w\", or \"a\", got ~S." mode))

(defvar *open-files* '()
  "The files that OPEN has opened and CLOSE has not closed: conses of the name on the disk and the descriptor.")

(defun %open-files ()
  (setf *open-files* (remove-if-not #'autolisp-file-stream *open-files* :key #'cdr)))

(defun %held-open-p (path)
  "True when a program under a dialect of Windows has the file PATH open: Windows does not delete nor rename it."
  (and (%dialect-windows-p (ignore-errors (current-evaluation-dialect)))
       (assoc (namestring path) (%open-files) :test #'string=)))

(defun %write-out-open-files ()
  "What has been written is in the file at once on AutoCAD; on BricsCAD when the file is closed."
  (unless (%bricscad-product-p)
    (loop for (nil . file) in (%open-files)
          for stream = (autolisp-file-stream file)
          do (when (output-stream-p stream) (ignore-errors (finish-output stream))))))

(defun %folder-there-p (path)
  "Whether the folder of the file PATH exists. Asked before a file is made: some Lisps make the folder with it."
  (uiop:directory-exists-p (uiop:pathname-directory-pathname path)))

(defun %pattern-name-p (name)
  "True when NAME holds * or ?, which no file name does: the functions of files answer nil."
  (find-if (lambda (c) (find c "*?")) name
           :start (if (uiop:string-prefix-p "//?/" (normalize-path-string name)) 4 0)))

(defun normalize-encoding-name (name)
  "Map an AutoLISP / Autodesk / BricsCAD encoding name (case-folded
ASCII, with optional dashes / underscores) to a SBCL- and CCL-
compatible :external-format keyword. A line-ending suffix (\"UTF-8-dos\")
makes it (KEYWORD :NEWLINE CONVENTION): deferred-windows-text-files-crlf."
  (multiple-value-bind (base newline)
      (clautolisp.autolisp-runtime:split-line-ending-suffix name)
    (when newline
      (return-from normalize-encoding-name
        (list (normalize-encoding-name base) :newline newline))))
  (let* ((canonical (clautolisp.autolisp-runtime:squeeze-encoding-name name))
         ;; Names the two hosts spell differently (Mac Roman: SBCL has
         ;; MAC-ROMAN and MACINTOSH but not MACROMAN, CCL has all
         ;; three) resolve to the spelling both accept. Without this
         ;; the dash/underscore squeezing above turned every reasonable
         ;; Mac Roman spelling — including the "MAC_ROMAN" that
         ;; BricsCAD/macOS reports as SYSCODEPAGE — into the one
         ;; keyword SBCL lacks. macroman-encoding-name.issue.
         (host-divergent
          (nth-value 1
                     (clautolisp.autolisp-runtime:resolve-encoding-spelling-alias
                      canonical))))
    (cond
      (host-divergent host-divergent)
      ;; Autodesk's documented short names.
      ((string= canonical "UTF8")     :utf-8)
      ((string= canonical "UTF8BOM")  :utf-8)
      ((string= canonical "UTF16")    :utf-16)
      ((string= canonical "UTF16LE")  :utf-16le)
      ((string= canonical "UTF16BE")  :utf-16be)
      ((string= canonical "UTF32")    :utf-32)
      ;; The "ANSI" short name historically meant the legacy host
      ;; code page. Map it to ISO-8859-1 — a strict 1-1 byte coding
      ;; that never fails on Western text. Hosts that need
      ;; Windows-1252 specifically can pass "cp1252" / "WINDOWS-1252"
      ;; explicitly.
      ((string= canonical "ANSI")     :iso-8859-1)
      ((string= canonical "ASCII")    :ascii)
      ((string= canonical "LATIN1")   :iso-8859-1)
      ((or (string= canonical "ISO88591")
           (string= canonical "8859.1"))
       :iso-8859-1)
      ((string= canonical "WINDOWS1252") :cp1252)
      ;; Spec's CP-NNNN registry (encoding-dispatch.issue Phase 9):
      ;; CP-1252 (already above) plus the nine additional spec
      ;; codepages. Strip the optional dash and intern as :cpNNNN
      ;; which both SBCL and CCL accept as a built-in external-format
      ;; (probed live; all ten are available on SBCL 2.6.3+).
      ((and (>= (length canonical) 4)
            (string= "CP" canonical :end2 2)
            (every #'digit-char-p (subseq canonical 2)))
       (intern (concatenate 'string "CP" (subseq canonical 2))
               "KEYWORD"))
      ;; WINDOWS-NNNN → :cpNNNN (clautolisp canonical encoding-alias
      ;; spelling).
      ((and (>= (length canonical) 7)
            (string= "WINDOWS" canonical :end2 7)
            (every #'digit-char-p (subseq canonical 7)))
       (intern (concatenate 'string "CP" (subseq canonical 7))
               "KEYWORD"))
      ;; Anything else: keywordise. SBCL / CCL accept many aliases.
      (t (intern canonical "KEYWORD")))))

(defparameter *cp-nnnn-registry*
  '((:cp1252 . "Western European")
    (:cp1250 . "Central European")
    (:cp1251 . "Cyrillic")
    (:cp1253 . "Greek")
    (:cp1254 . "Turkish")
    (:cp932  . "Japanese (Shift-JIS, DBCS)")
    (:cp936  . "Simplified Chinese (GBK, DBCS)")
    (:cp949  . "Korean (EUC-KR, DBCS)")
    (:cp950  . "Traditional Chinese (Big5, DBCS)"))
  "The ten CP-NNNN code pages the spec's encoding registry promises
to support. Each entry is (CL-KEYWORD . DESCRIPTION). The keyword is
what NORMALIZE-ENCODING-NAME emits and what the underlying CL OPEN
accepts as :external-format. See encoding-dispatch.issue, section
'Code pages: the ANSI row, expanded'.")

(defun %host-cl-supports-encoding-p (keyword)
  "True when clautolisp can open a stream in KEYWORD's external format.

Asks CLAUTOLISP.AUTOLISP-READER:EXTERNAL-FORMAT-AVAILABLE-P, which
answers for the host CL's registry *and* for the built-in single-octet
codec that backs the code pages a host omits. Probing the host directly
— the shape this had before cp1252-codec-host-independent — would fire
ENC-UNSUPPORTED-TARGET on CCL for CP-1252 even though the OPEN right
after it now succeeds, i.e. warn the user off an operation that works.

Used by %CHECK-OPEN-ENCODING-SUPPORTED to surface
ENC-UNSUPPORTED-TARGET when user code requests a CP-NNNN nothing here
can provide — e.g. CP-950, which neither host CL nor babel ships."
  (clautolisp.autolisp-reader:external-format-available-p keyword))

(defun parse-open-external-format (string)
  "Decode the third argument of (open path mode ENCODING). Accepted
forms (autolisp-spec ch. 16, \"OPEN External-Format Argument\"):

  - empty / nil      -> dialect default (resolved by the caller).
  - keyword literal  -> e.g. \":utf-8\" / \":iso-8859-1\".
  - sexp literal     -> a Common-Lisp external-format designator,
                         e.g. \"(:utf-8 :replacement #\\?)\".
  - Autodesk short   -> \"utf8\", \"utf8-bom\", \"ANSI\", \"ASCII\".
  - BricsCAD CCS form -> \"r,ccs=UTF-8\", \"w,ccs=ISO-8859-1\". The
                         leading mode-letter is stripped by the
                         caller; this parser only sees the trailing
                         encoding fragment, so a leading
                         \"ccs=NAME\" (with or without the comma)
                         is also accepted directly.
"
  (cond
    ((or (null string) (zerop (length string)))
     (signal-builtin-argument-error
      :invalid-external-format
      "OPEN"
      "Invalid empty external format."))
    ((or (char= (char string 0) #\:)
         (char= (char string 0) #\())
     (handler-case
         (let ((value (let ((*read-eval* nil)) (read-from-string string))))
           (unless (typep value '(or keyword cons))
             (signal-builtin-argument-error
              :invalid-external-format
              "OPEN"
              "Invalid external format ~S."
              string))
           value)
       (error ()
         (signal-builtin-argument-error
          :invalid-external-format
          "OPEN"
          "Invalid external format ~S."
          string))))
    ;; BricsCAD-style "MODE,ccs=NAME" or bare "ccs=NAME".
    ((let ((eq (position #\= string)))
       (and eq
            (let ((tag (subseq string 0 eq)))
              (or (string-equal tag "ccs")
                  (and (>= (length tag) 4)
                       (string-equal (subseq tag (- (length tag) 4)) ",ccs"))))))
     (let* ((eq (position #\= string))
            (name (subseq string (1+ eq))))
       (normalize-encoding-name name)))
    (t
     (normalize-encoding-name string))))

(defun builtin-numberp (object)
  (if (numberp object)
      (autolisp-true)
      nil))

;;; Integer width (deferred-bricscad-64-bit-integers). AutoCAD's integers
;;; are 32-bit; BricsCAD x64's are 64-bit, and what happens past 64 bits
;;; depends on the operator. Measured on BricsCAD V25 (Windows) and V26
;;; (macOS), identical on every case (probes/sources/probe-int64.lsp,
;;; 2026-12-10); the V27 DevRef reads the same:
;;;   + - 1+ 1- abs  overflow -> a real
;;;   * /            wrap (two's complement, 64-bit)
;;;   rem            through a double: (rem 9223372036854775807 10) = -8
;;;   expt fix       still 32-bit: an integer only within int32, else a real
;;;   atoi           saturates at +/-(2^63-1)
;;;   lsh boole      32-bit: the low 32 bits, the result sign-extended
;;;   logand logior ~ gcd min max itoa  64-bit

(defparameter +int64-min+ (- (ash 1 63)))
(defparameter +int64-max+ (1- (ash 1 63)))

(defun %wrap-signed (value bits)
  "VALUE reduced to a signed BITS-bit integer, two's complement."
  (let ((low (ldb (byte bits 0) value)))
    (if (logbitp (1- bits) low)
        (- low (ash 1 bits))
        low)))

(defun %integer-bits ()
  (current-integer-bits))

(defun %int32-overflow-wraps-p ()
  "True under a dialect whose 32-bit integer arithmetic WRAPS (AutoCAD):
(+ 2147483640 100) is -2147483556, (* 65536 65536) is 0, (expt 2 31) is
-2147483648 on AutoCAD 2022 (probe numeric-edges, 2026-10-24 / 2026-12-11).
Elsewhere at 32 bits (strict, clautolisp) an overflow signals."
  (and (/= 64 (%integer-bits))
       (ignore-errors
        (clautolisp.autolisp-reader:dialect-feature-for
         (current-evaluation-dialect) :int32-overflow-wraps))))

(defun %signal-integer-overflow (value)
  (signal-builtin-argument-error
   :integer-overflow
   "ARITHMETIC"
   "Arithmetic result is outside the AutoLISP 32-bit integer range: ~S."
   value))

(defun %integer-overflow-divergence (&optional operator-name)
  (%divergence "integer-overflow" operator-name "integers whose result needs more than 32 bits"
               "the low 32 bits" "a 64-bit integer, or a real"))

(defun arithmetic-result (value &optional (on-64-bit-overflow :real))
  "VALUE as an AutoLISP number. An integer outside the dialect's width
wraps to 32 bits under AutoCAD (%INT32-OVERFLOW-WRAPS-P) and signals
:integer-overflow under the other 32-bit dialects; under 64 bits
(BricsCAD) it becomes a real (ON-64-BIT-OVERFLOW :real, as + and 1+ do)
or wraps (:wrap, as * does). A result with a real operand is a real,
computed exactly first: (+ 2147483647 1 0.0) is 2147483648.0 on AutoCAD
too -- no wrap of the integer intermediate. An integer beyond 32 bits is
reported [integer-overflow]."
  (when (and (integerp value) (not (typep value '(signed-byte 32))))
    (%integer-overflow-divergence))
  (cond
    ((typep value '(signed-byte 32))
     value)
    ((and (integerp value) (= 64 (%integer-bits)))
     (cond ((typep value '(signed-byte 64)) value)
           ((eq on-64-bit-overflow :wrap) (%wrap-signed value 64))
           (t (%double-or-infinity value))))
    ((and (integerp value) (%int32-overflow-wraps-p))
     (%wrap-signed value 32))
    ((integerp value)
     (%signal-integer-overflow value))
    ((rationalp value)
     (%double-or-infinity value))
    ((floatp value)
     (coerce value 'double-float))
    (t
     value)))

(defun %double-or-infinity (rational)
  "RATIONAL as a double-float; the infinity of its sign beyond the double range
(lot B of deferred-error-catalogue-strings-numbers)."
  (handler-case (coerce rational 'double-float)
    (error () (clautolisp.autolisp-reader:autolisp-infinity (minusp rational)))))

;;; NaN (deferred-error-catalogue-strings-numbers), as BricsCAD V25.2.05 fr_FR
;;; and V27.1.07 en_US answer (identical, 2026-12-13; nan-probe):
;;; - inf - inf, (* inf 0), (/ inf inf) are the NaN (-nan(ind).0);
;;; - arithmetic, SIN, COS, ATAN, EXP, EXPT, FLOAT carry it; ABS makes it
;;;   positive (nan.0); SQRT and LOG refuse it ("bad argument type");
;;; - =, <, <=, >, >=, MINUSP, ZEROP, VL-INFP are nil, /= is T;
;;; - EQUAL and EQ are identity: a NaN is equal to itself, not to another NaN;
;;; - (fix nan) is -9223372036854775808, (rem nan 2) 0.0, (max nan 1) 1 but
;;;   (max 1 nan) the NaN (a candidate replaces the running maximum unless
;;;   the maximum is >= it), MIN likewise;
;;; - (rtos nan 2 2) "NaN", (rtos nan 1 2) "-NaN", (angtos nan) "0";
;;; - (atof "nan") is nan.0, (atof "-nan(ind)") -nan(ind).0.
;;; The host Lisps trap on most NaN operations, so each builtin decides before
;;; calling them.
(defun %nan-p (object)
  (clautolisp.autolisp-reader:autolisp-nan-p object))

(defun %first-nan (objects)
  (find-if #'%nan-p objects))

(defun %overflow-to-infinity (thunk operator operands)
  "Call THUNK; a float overflow in it gives the infinity of the sign the exact
result has (OPERATOR applied to the rational OPERANDS), as the products answer:
(* 1e300 1e300) and (+ 1.7e308 1.7e308) are inf.0, (* -1e300 1e300) -inf.0
(BricsCAD V27, 2026-12-13). Only finite operands can overflow."
  (let ((nan (%first-nan operands)))
    (when nan
      (return-from %overflow-to-infinity nan)))
  (handler-case
      (let ((value (funcall thunk)))
        ;; Where the processor cannot trap (arm64), an invalid operation
        ;; returns ITS NaN, positive there: the products' is negative.
        (if (%nan-p value)
            (clautolisp.autolisp-reader:autolisp-nan)
            value))
    (floating-point-overflow ()
      (clautolisp.autolisp-reader:autolisp-infinity
       (minusp (apply operator (mapcar #'rational operands)))))
    ;; inf - inf, inf * 0, inf / inf: the NaN.
    (floating-point-invalid-operation ()
      (clautolisp.autolisp-reader:autolisp-nan))))

(defun builtin-+ (&rest arguments)
  (when (and arguments (null (rest arguments))
             (%unchecked-only-argument-p (first arguments) "+"))
    (return-from builtin-+ (first arguments)))
  (dolist (argument arguments)
    (require-number argument "+"))
  (arithmetic-result (%overflow-to-infinity (lambda () (apply #'+ arguments))
                                            #'+ arguments)))

(defun builtin-* (&rest arguments)
  (when (and arguments (null (rest arguments))
             (%unchecked-only-argument-p (first arguments) "*"))
    (return-from builtin-* (first arguments)))
  (dolist (argument arguments)
    (require-number argument "*"))
  ;; (*) is 0, not 1: Autodesk documents it, BricsCAD V27 answers it
  ;; (deferred-error-catalogue-strings-numbers, 2026-12-13).
  (if (null arguments)
      0
      ;; BricsCAD: (* 4294967296 4294967296) = 0 -- * wraps where + goes real.
      (arithmetic-result (%overflow-to-infinity (lambda () (apply #'* arguments))
                                                #'* arguments)
                         :wrap)))

;;; BricsCAD answers the only argument of +, *, /, MAX and MIN as it is, whatever
;;; its type -- (max "a") is "a", (+ nil) nil; - checks it. AutoCAD 2022 checks
;;; it everywhere (probe-catalogue-gaps-6.lsp, 2026-12-23).
(defun %unchecked-only-argument-p (object operator-name)
  (and (not (numberp object))
       (progn
         (unless (%nan-p object)
           (%divergence "only-argument" operator-name "one argument that is no number"
                        "an error" "the argument itself"))
         (%bricscad-product-p))))

;;; (-), (/), (max) and (min) with no argument are 0, and (/ x) is x -- not
;;; its reciprocal -- on AutoCAD 2022 and BricsCAD V25 / V26 / V27
;;; (error-processing catalogue cases 30, 31, 46-49, 2026-11-03; edges
;;; again on V27 fr_FR 2026-12-13): deferred-error-catalogue-strings-numbers.

(defun builtin-- (&optional (first-number nil first-number-p) &rest more-numbers)
  (unless first-number-p
    (return-from builtin-- 0))
  (require-number first-number "-")
  (dolist (argument more-numbers)
    (require-number argument "-"))
  (when (and (null more-numbers) (%nan-p first-number))
    (return-from builtin-- first-number))
  (arithmetic-result
   (cond (more-numbers
          (%overflow-to-infinity (lambda () (apply #'- first-number more-numbers))
                                 #'- (cons first-number more-numbers)))
         ;; BricsCAD on Windows negates as 0 - x: (- 0.0) is +0.0 there
         ;; and prints 0.0, while a literal -0.0 and (* -1.0 0.0) print
         ;; -0.0; macOS negates, (- 0.0) is -0.0 (probe-print-nil-zero,
         ;; V25 / V27 Windows, V26 macOS, 2026-12-10).
         ((and (floatp first-number)
               (zerop first-number)
               (%bricscad-product-dialect-p)
               (not (clautolisp.autolisp-reader:dialect-feature-for
                     (current-evaluation-dialect) :unary-minus-negates-zero)))
          (- 0d0 first-number))
         (t (- first-number)))))

(defun builtin-/ (&optional (first-number nil first-number-p) &rest more-numbers)
  ;; AutoLISP `/` follows the per-spec rule (autolisp-spec, chapter 3,
  ;; "Number Tower and Division"): every-argument-integer divisions
  ;; truncate toward zero (BricsCAD V26 probe: (/ 7 2) = 3); any real
  ;; argument promotes the entire chain to real division.
  (unless first-number-p
    (return-from builtin-/ 0))
  (when (and (null more-numbers) (%unchecked-only-argument-p first-number "/"))
    (return-from builtin-/ first-number))
  (require-number first-number "/")
  (dolist (argument more-numbers)
    (require-number argument "/"))
  ;; (/ 0.0 0.0) divides by zero on both products, as (/ 1.0 0.0) does; it was
  ;; the NaN (catalogue case 4).
  (when (and (notany #'%nan-p (cons first-number more-numbers))
             (some #'zerop more-numbers))
    (signal-builtin-host-error :division-by-zero "/" "Division by zero in /."))
  (let ((all-integer (and (integerp first-number)
                          (every #'integerp more-numbers))))
    (handler-case
        (cond
          ((null more-numbers)
           ;; Unary `/` is the number itself on both products, (/ 0)
           ;; included -- not CL's reciprocal.
           (if (%nan-p first-number) first-number (arithmetic-result first-number)))
          (all-integer
           (arithmetic-result
            (reduce (lambda (a b) (truncate a b))
                    more-numbers :initial-value first-number)
            :wrap))
          (t
           (arithmetic-result
            (%overflow-to-infinity (lambda () (apply #'/ first-number more-numbers))
                                   #'/ (cons first-number more-numbers)))))
      (division-by-zero ()
       (signal-builtin-host-error
        :division-by-zero
        "/"
        "Division by zero in /.")))))

(defun builtin-1+ (object)
  (arithmetic-result (1+ (require-number object "1+"))))

(defun builtin-1- (object)
  (arithmetic-result (1- (require-number object "1-"))))

(defun builtin-max (&optional (first-number nil first-number-p) &rest more-numbers)
  (unless first-number-p
    (return-from builtin-max 0))
  (when (and (null more-numbers) (%unchecked-only-argument-p first-number "MAX"))
    (return-from builtin-max first-number))
  (require-number first-number "MAX")
  (dolist (argument more-numbers)
    (require-number argument "MAX"))
  (if (%first-nan (cons first-number more-numbers))
      (%nan-extremum first-number more-numbers #'>=)
      (%extremum (apply #'max first-number more-numbers) (cons first-number more-numbers) "MAX")))

(defun %extremum (value numbers operator)
  "The greatest or least VALUE of NUMBERS. AutoCAD makes it a real when one of them is real, as documented; BricsCAD
gives the number itself, (max 3 2.0) is 3 (probe-number-functions.lsp, 2026-12-29)."
  (cond ((and (integerp value) (some #'floatp numbers))
         (%divergence "number-type" operator "integers and reals" "a real" "the number itself")
         (if (%bricscad-product-p) (arithmetic-result value) (coerce value 'double-float)))
        (t (arithmetic-result value))))

(defun %nan-extremum (first more keeps-p)
  "MAX / MIN over numbers one of which is a NaN, as BricsCAD picks: a
candidate replaces the running value unless (KEEPS-P running candidate) --
false whenever either is a NaN. (max nan 1) is 1, (max 1 nan) the NaN."
  (let ((running first))
    (dolist (candidate more running)
      (unless (and (not (%nan-p running)) (not (%nan-p candidate))
                   (funcall keeps-p running candidate))
        (setf running candidate)))))

(defun builtin-min (&optional (first-number nil first-number-p) &rest more-numbers)
  (unless first-number-p
    (return-from builtin-min 0))
  (when (and (null more-numbers) (%unchecked-only-argument-p first-number "MIN"))
    (return-from builtin-min first-number))
  (require-number first-number "MIN")
  (dolist (argument more-numbers)
    (require-number argument "MIN"))
  (if (%first-nan (cons first-number more-numbers))
      (%nan-extremum first-number more-numbers #'<=)
      (%extremum (apply #'min first-number more-numbers) (cons first-number more-numbers) "MIN")))

(defun require-int32 (object operator-name)
  "OBJECT, when it is an AutoLISP integer of the dialect's width: 32-bit,
or 64-bit under BricsCAD (deferred-bricscad-64-bit-integers). The name is
historical; an operator that works on 32 bits whatever the width (LSH,
BOOLE, the VLE-*32 helpers) reduces the value itself."
  (unless (or (typep object '(signed-byte 32))
              (and (typep object '(signed-byte 64)) (= 64 (%integer-bits))))
    (signal-builtin-argument-error
     :invalid-integer-argument
     operator-name
     "~A expects a ~D-bit AutoLISP integer, got ~S."
     operator-name
     (%integer-bits)
     object))
  object)

(defun %int64-through-double (n)
  "N as BricsCAD's REM sees it: converted to a double, then back to a
64-bit integer the x86-64 way (out of range -> INT64_MIN). Exact below
2^53; (rem 9223372036854775807 10) is -8 on V25 and V26 because the
dividend becomes 2^63, which converts to INT64_MIN."
  (let ((d (coerce n 'double-float)))
    (if (or (>= d 9.223372036854775808d18) (< d -9.223372036854775808d18))
        +int64-min+
        (truncate d))))

(defun %exact-rem (dividend divisor)
  "The remainder of two numbers without the error of their quotient, as the C function fmod gives it."
  (if (and (integerp dividend) (integerp divisor))
      (rem dividend divisor)
      (coerce (rem (rational dividend) (rational divisor)) 'double-float)))

(defun builtin-rem (&rest numbers)
  ;; AutoLISP REM takes integer OR real operands and is variadic, reduced
  ;; left to right ((rem a b c) = (rem (rem a b) c)). The result is real
  ;; when any operand is real (CL REM's float contagion), integer when all
  ;; operands are integers. The remainder follows the dividend's sign
  ;; (truncated division): (rem -7 2) = -1, (rem 7 -2) = 1, as AutoCAD and
  ;; BricsCAD do (probe-numeric-edges, 2026-10-24). This was int-only
  ;; (require-int32 on two operands), which rejected the real operands SCHMS
  ;; arc geometry needs -- rem-real-operands.issue.
  ;; (rem) is 0 and (rem x) is x on AutoCAD 2022, BricsCAD V25 and V27
  ;; (probe-marked-questions.lsp, 2026-12-25).
  (dolist (number numbers)
    (require-number number "REM"))
  ;; (rem nan 2) is 0.0 on BricsCAD V25 / V27.
  (when (and (cdr numbers) (%first-nan numbers))
    (return-from builtin-rem 0.0d0))
  (handler-case
      (cond
        ((null numbers)        (arithmetic-result 0))
        ((null (cdr numbers))  (arithmetic-result (car numbers)))
        ((and (every #'integerp numbers) (= 64 (%integer-bits)))
         (arithmetic-result
          (reduce #'rem (mapcar #'%int64-through-double numbers))))
        ;; exact, however great the quotient (probe-random-calls-2.lsp, 2026-12-29)
        ((notany (lambda (n) (and (floatp n) (clautolisp.autolisp-reader:autolisp-infinity-p n))) numbers)
         (arithmetic-result (reduce #'%exact-rem numbers)))
        (t                     (arithmetic-result (reduce #'rem numbers))))
    (division-by-zero ()
      (signal-builtin-host-error
       :division-by-zero
       "REM"
       "Division by zero in REM."))))

(defun builtin-gcd (&rest arguments)
  ;; Measured (probe numeric-edges, 2026-12-11): fewer than two arguments is
  ;; an arity error on AutoCAD 2022 and BricsCAD V25; a negative operand is
  ;; refused by both ("argument incorrect: -6" / "bad argument type <-6>");
  ;; a zero operand by AutoCAD only -- (gcd 0 5) is 5 on BricsCAD.
  ;; So are more (probe-number-functions.lsp, 2026-12-29).
  (unless (= (length arguments) 2)
    (signal-builtin-argument-error
     :wrong-number-of-arguments
     "GCD"
     "GCD expects two integers, got ~D argument~:P."
     (length arguments)))
  (dolist (argument arguments)
    (require-int32 argument "GCD")
    (when (or (minusp argument)
              (and (zerop argument) (not (%bricscad-product-dialect-p))))
      (signal-builtin-argument-error
       :invalid-integer-argument
       "GCD"
       "GCD expects ~:[positive~;non-negative~] integers, got ~S."
       (%bricscad-product-dialect-p)
       argument)))
  (arithmetic-result (apply #'gcd arguments)))

(defun builtin-lcm (&rest arguments)
  (dolist (argument arguments)
    (require-int32 argument "LCM"))
  (arithmetic-result
   (if arguments
       (apply #'lcm arguments)
       1)))

(defun builtin-~ (object)
  (arithmetic-result (lognot (require-int32 object "~"))))

(defun builtin-logand (&rest integers)
  ;; (logand) is 0 on AutoCAD 2022, as documented, and -1 on BricsCAD V25 and
  ;; V27; (logior) is 0 on both (probe-marked-questions.lsp, 2026-12-25).
  (dolist (argument integers)
    (require-int32 argument "LOGAND"))
  (cond (integers (arithmetic-result (apply #'logand integers)))
        (t (%divergence "only-argument" "LOGAND" "nothing" "0" "-1")
           (if (%bricscad-product-p) -1 0))))

(defun builtin-logior (&rest integers)
  (dolist (argument integers)
    (require-int32 argument "LOGIOR"))
  (arithmetic-result (apply #'logior integers)))

(defun %reduced-on-autocad (function operator arguments none)
  "FUNCTION of two of ARGUMENTS after the other, as EXPT and LSH are on AutoCAD: (expt 2 3 2) is 64. No argument gives
NONE, one itself. BricsCAD refuses other numbers of arguments than two, but for (lsh) and (lsh 5)
(probe-number-functions.lsp, 2026-12-29)."
  (let ((count (length arguments)))
    (dolist (argument arguments) (require-number argument operator))
    (unless (or (= count 2) (and (< count 2) (string= operator "LSH")))
      (%divergence "only-argument" operator (format nil "~D argument~:P" count)
                   "each with the result so far" "an error")
      (when (%bricscad-product-p)
        (signal-builtin-argument-error :wrong-number-of-arguments operator "~A expects two arguments, got ~D."
                                       operator count)))
    (if arguments (reduce function arguments) none)))

(defun builtin-lsh (&rest arguments)
  (if (= 2 (length arguments))
      (%shifted (first arguments) (second arguments))
      (%reduced-on-autocad #'%shifted "LSH" (mapcar (lambda (n) (require-int32 n "LSH")) arguments) 0)))

(defun %shifted (integer count)
  ;; BricsCAD gives the number itself for a shift by 0: (lsh 5.0 0) is 5.0, though (lsh 0.0 0) is 0
  (when (and (floatp integer) (eql count 0) (/= integer 0) (%bricscad-product-p)) (return-from %shifted integer))
  (setf integer (%truncated-index integer "LSH")
        count (%truncated-index count "LSH"))
  (require-int32 integer "LSH")
  (require-int32 count "LSH")
  (if (or (= 64 (%integer-bits)) (%int32-overflow-wraps-p))
      ;; AutoCAD 2022 too: (lsh 1 31) = -2147483648, (lsh 1 32) = 1
      ;; (probe numeric-edges, 2026-12-11).
      ;; BricsCAD (V25 / V26): a 32-bit shift whatever the width -- the low
      ;; 32 bits, the count modulo 32, a logical right shift, the result
      ;; sign-extended: (lsh 1 31) = -2147483648, (lsh 1 32) = 1,
      ;; (lsh -1 -1) = 2147483647, (lsh 4294967296 -1) = 0.
      (let ((bits (ldb (byte 32 0) integer))
            (shift (mod (abs count) 32)))
        (%wrap-signed (if (minusp count)
                          (ash bits (- shift))
                          (ash bits shift))
                      32))
      ;; the products agree, (lsh 1 31) being -2147483648: no divergence
      (let ((result (ash integer count)))
        (if (typep result '(signed-byte 32))
            result
            (%signal-integer-overflow result)))))

(defun builtin-strcat (&rest strings)
  ;; BricsCAD returns a single argument as it is, whatever its type:
  ;; (strcat nil) nil, (strcat 1) 1, (strcat '(1)) (1); with two or more a
  ;; non-string is an error. V25.2 / V27.1 Windows, soft-probe.lsp section S
  ;; (2026-12-14) -- catalogue case 95.
  (when (and strings (null (rest strings))
             (not (typep (first strings) 'autolisp-string)))
    (%divergence "only-argument" "STRCAT" "one argument that is no string"
                 "an error" "the argument itself")
    (when (%bricscad-product-p)
      (return-from builtin-strcat (first strings))))
  (make-autolisp-string
   (apply #'concatenate 'string
          (mapcar (lambda (string)
                    (autolisp-string-value
                     (require-string string "STRCAT")))
                  strings))))

(defun builtin-strlen (&rest strings)
  (let ((total 0))
    (dolist (string strings total)
      (incf total
            (length (autolisp-string-value
                     (require-string string "STRLEN")))))))

(defun builtin-substr (string start &optional length)
  (let* ((value (autolisp-string-value (require-string string "SUBSTR")))
         (length (%truncated-index length "SUBSTR" 0))
         (given start)
         (start (if (and (eql length 0) (numberp start) (< start 1))
                    ;; no character at all: the place does not count on BricsCAD (probe-letter-case.lsp)
                    (progn (%divergence "start-beyond-end" "SUBSTR" "a start before the string and the length 0"
                                        "an error" "an empty string")
                           (if (%bricscad-product-p) 1 start))
                    start))
         (start-value (require-int32 (%truncated-index start "SUBSTR" 1) "SUBSTR")))
    (when (<= start-value 0)
      (signal-builtin-argument-error
       :invalid-substr-start
       "SUBSTR"
       "SUBSTR expects a positive 1-based start index, got ~S."
       given))
    (when (and length (< (require-int32 length "SUBSTR") 0))
      ;; AutoLISP allows length 0 — returns the empty string —
      ;; matching vendor AutoCAD / BricsCAD behaviour. Only a
      ;; strictly negative length is an error. SCHMS+'s PK+PM
      ;; validator and cont_num/schms_separer pass a computed
      ;; length of 0 to substr; see
      ;; issues/closed/strict-dialect-autolisp-divergences.issue §3.
      (signal-builtin-argument-error
       :invalid-substr-length
       "SUBSTR"
       "SUBSTR length must be non-negative, got ~S."
       length))
    (let ((start-index (1- start-value)))
      (if (>= start-index (length value))
          (make-autolisp-string "")
          (let ((end-index (if length
                               (min (length value)
                                    (+ start-index length))
                               (length value))))
            (make-autolisp-string (subseq value start-index end-index)))))))

(defun builtin-vl-symbol-name (object)
  "The name of a symbol; on BricsCAD nil has one too (probe-list-functions.lsp, 2026-12-29)."
  (cond (object (autolisp-vl-symbol-name object))
        (t (%divergence "nil-argument" "VL-SYMBOL-NAME" "nil" "an error" "the name NIL")
           (if (%bricscad-product-p) (make-autolisp-string "NIL") (autolisp-vl-symbol-name object)))))

(defun %without-accent (character)
  "The capital CHARACTER as AutoCAD's STRCASE gives it at LISPSYS 0 (2022, French, probe-letter-case.lsp)."
  (let ((place (position character "ÀÁÂÃÄÅÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜÝŸŠŽ")))
    (if place (char "AAAAAACEEEEIIIINOOOOOUUUUYYSZ" place) character)))

(defun builtin-strcase (string &optional lowercase-p)
  ;; (strcase STR [downcase-flag])
  ;; Default upcases; non-nil flag downcases.
  (let ((value (autolisp-string-value (require-string string "STRCASE"))))
    (make-autolisp-string
     (cond (lowercase-p (string-downcase value))
           ((eq (%character-code-mode) :byte) (map 'string #'%without-accent (string-upcase value)))
           (t (string-upcase value))))))

(defun string-trim-set (string-arg operator-name)
  ;; AutoLISP's vl-string-trim et al. take a string of characters,
  ;; each of which is trimmed. Coerce the AutoLISP string into a
  ;; CL list of host characters.
  (coerce (%string-or-symbol-name string-arg operator-name) 'list))

(defun builtin-vl-string-trim (chars-string source-string)
  (let ((chars (string-trim-set chars-string "VL-STRING-TRIM"))
        (value (%string-or-symbol-name source-string "VL-STRING-TRIM")))
    (make-autolisp-string (string-trim chars value))))

(defun builtin-vl-string-left-trim (chars-string source-string)
  (let ((chars (string-trim-set chars-string "VL-STRING-LEFT-TRIM"))
        (value (%string-or-symbol-name source-string "VL-STRING-LEFT-TRIM")))
    (make-autolisp-string (string-left-trim chars value))))

(defun builtin-vl-string-right-trim (chars-string source-string)
  (let ((chars (string-trim-set chars-string "VL-STRING-RIGHT-TRIM"))
        (value (%string-or-symbol-name source-string "VL-STRING-RIGHT-TRIM")))
    (make-autolisp-string (string-right-trim chars value))))

(defun %string-or-symbol-name (object operator-name)
  "The text of OBJECT, a string -- or, under AutoCAD, a symbol, taken by its
name: (vl-string-search 'b \"ABC\") is 1 there and an error on BricsCAD."
  (when (typep object 'autolisp-symbol)
    (%divergence "non-string-argument" operator-name "a symbol for a string"
                 "the name of the symbol" "an error"))
  (if (and (typep object 'autolisp-symbol) (%autocad-dialect-p))
      (autolisp-symbol-name object)
      (autolisp-string-value (require-string object operator-name))))

(defun %checked-string-start (start string operator-name)
  "The optional START of a search in STRING (a Lisp string), 0 when omitted. A
negative one is an error; one beyond the end of STRING is an error on AutoCAD
only (catalogue cases 109, 110, probe-catalogue-gaps-5.lsp)."
  (let ((position (if start
                      (require-int32 (%truncated-index start operator-name 0) operator-name)
                      0)))
    (when (minusp position)
      (signal-builtin-argument-error
       :invalid-string-position
       operator-name
       "~A start must be non-negative, got ~S."
       operator-name start))
    (when (> position (length string))
      (%divergence "start-beyond-end" operator-name
                   "a start beyond the end of the string"
                   "an error" "nothing found"))
    (when (and (> position (length string)) (%autocad-dialect-p))
      (signal-builtin-argument-error
       :invalid-string-position
       operator-name
       "bad argument value: string position out of range ~D"
       position))
    position))

(defun builtin-vl-string-search (pattern source &optional start)
  ;; (vl-string-search PATTERN STRING [START])
  ;; Returns the 0-based index of the first occurrence of PATTERN in
  ;; STRING at or after START (default 0), or nil if not found.
  (let* ((p (%string-or-symbol-name pattern "VL-STRING-SEARCH"))
         (s (%string-or-symbol-name source "VL-STRING-SEARCH"))
         (s0 (%checked-string-start start s "VL-STRING-SEARCH")))
    (if (and (zerop (length p)) (%bricscad-product-p))
        s0          ; (vl-string-search "" "abc" 4) is 4
        (search p s :start2 (min s0 (length s))))))

(defun builtin-vl-string-position (char-code source &optional start from-right)
  ;; (vl-string-position CODE STRING [START [FROM-END]])
  ;; CODE is an integer character code; returns the 0-based position
  ;; of the first matching character, or nil.
  ;; A code beyond the characters is nowhere; BricsCAD looks at its low 16 bits (probe-random-calls-2.lsp, 2026-12-29).
  (let* ((given (require-int32 char-code "VL-STRING-POSITION"))
         (code (if (%bricscad-product-p) (logand given #xFFFF) given))
         (mode (%character-code-mode))
         (target (and (or (eq mode :byte) (< -1 code char-code-limit)) (%code->character code mode)))
         (s (%string-or-symbol-name source "VL-STRING-POSITION")))
    (unless (= given (logand given #xFFFF))
      (%divergence "string-place" "VL-STRING-POSITION" "a code beyond 65535, or less than 0" "nil" "the place of its low 16 bits"))
    (unless target (return-from builtin-vl-string-position nil))
    (let ((s0 (%checked-string-start start s "VL-STRING-POSITION")))
      ;; the end of the string counts as the character 0 on BricsCAD (probe-letter-case.lsp, 2026-12-29)
      (when (and (eql code 0) (<= s0 (length s)))
        (%divergence "string-place" "VL-STRING-POSITION" "the code 0" "nil" "the length of the string")
        (when (%bricscad-product-p) (return-from builtin-vl-string-position (length s))))
      (if from-right
          (position target s :from-end t :start (min s0 (length s)))
          (position target s :start (min s0 (length s)))))))

(defun builtin-vl-string-translate (from-string to-string source)
  ;; (vl-string-translate FROM TO STRING)
  ;; Replace each character of STRING that occurs in FROM with the
  ;; character at the same position in TO. If TO is shorter than
  ;; FROM, the extra FROM characters stay as they are; of two equal
  ;; characters of FROM AutoCAD 2022 takes the last, BricsCAD V25 / V27 the
  ;; first (probe-catalogue-gaps-7.lsp).
  (let ((from (%string-or-symbol-name from-string "VL-STRING-TRANSLATE"))
        (to (%string-or-symbol-name to-string "VL-STRING-TRANSLATE"))
        (s (%string-or-symbol-name source "VL-STRING-TRANSLATE")))
    (flet ((counterpart (c from-end)
             (let ((at (position c from :from-end from-end)))
               (if (and at (< at (length to))) (char to at) c))))
      (when (find-if (lambda (c) (char/= (counterpart c nil) (counterpart c t))) s)
        (%divergence "repeated-character" "VL-STRING-TRANSLATE"
                     "a character twice in its first string"
                     "the last one counts" "the first one counts")))
    (make-autolisp-string
     (with-output-to-string (out)
       (loop for c across s
             for at = (position c from :from-end (%autocad-dialect-p))
             do (cond
                  ((null at) (write-char c out))
                  ((< at (length to)) (write-char (char to at) out))
                  (t (write-char c out))))))))

(defun builtin-vl-string-split (separator source)
  ;; (vl-string-split SEPARATOR STRING) -> list of strings.
  ;; Splits STRING on each character of SEPARATOR, in the spirit of
  ;; BricsCAD's vl-string-split (and the ad-hoc string-split alias
  ;; used by some scripts). Empty SEPARATOR returns the source as a
  ;; single-element list.
  (let* ((sep (autolisp-string-value
               (require-string separator "VL-STRING-SPLIT")))
         (s (autolisp-string-value (require-string source "VL-STRING-SPLIT")))
         (sep-chars (coerce sep 'list))
         (parts (cond
                  ((null sep-chars) (list s))
                  (t (loop with start = 0
                           with result = '()
                           for i from 0 below (length s)
                           when (member (char s i) sep-chars)
                             do (push (subseq s start i) result)
                                (setf start (1+ i))
                           finally (push (subseq s start) result)
                                   (return (nreverse result)))))))
    (mapcar #'make-autolisp-string parts)))

(defun builtin-vl-string-subst (new-string old-string source &optional start)
  ;; (vl-string-subst NEW OLD STRING [START])
  ;; Replace the FIRST occurrence of OLD with NEW. If OLD does not
  ;; occur, return STRING unchanged.
  ;; BricsCAD looks at NEW only when there is something to replace:
  ;; (vl-string-subst nil "a" "b") is "b" there (catalogue case 111).
  (let* ((old (%string-or-symbol-name old-string "VL-STRING-SUBST"))
         (s (%string-or-symbol-name source "VL-STRING-SUBST"))
         (s0 (%checked-string-start start s "VL-STRING-SUBST")))
    (let* ((hit (search old s :start2 (min s0 (length s))))
           (checked (unless (or hit (typep new-string 'autolisp-string))
                      ;; a symbol: both products answer STRING
                      (unless (typep new-string 'autolisp-symbol)
                        (%divergence "non-string-argument" "VL-STRING-SUBST"
                                     "no string for the new text, and nothing to replace"
                                     "an error" "the string unchanged"))
                      (unless (or (%bricscad-product-p)
                                  (and (typep new-string 'autolisp-symbol)
                                       (%autocad-dialect-p)))
                        (require-string new-string "VL-STRING-SUBST"))))
           (new (and hit (%string-or-symbol-name new-string "VL-STRING-SUBST"))))
      (declare (ignore checked))
      (if hit
          (make-autolisp-string
           (concatenate 'string
                        (subseq s 0 hit)
                        new
                        (subseq s (+ hit (length old)))))
          (make-autolisp-string s)))))

(defun builtin-vl-string-mismatch (a b &optional start-a start-b ignore-case-p)
  "The number of characters that are the same in the strings A from START-A and B from START-B, both from 0. Beyond the end
of a string a start is an error on AutoCAD (probe-string-functions.lsp, probe-letter-case.lsp, 2026-12-29)."
  (let* ((sa (%string-or-symbol-name a "VL-STRING-MISMATCH"))
         (sb (%string-or-symbol-name b "VL-STRING-MISMATCH"))
         (from-a (%checked-string-start start-a sa "VL-STRING-MISMATCH"))
         (from-b (%checked-string-start start-b sb "VL-STRING-MISMATCH")))
    (loop for i from from-a below (length sa)
          for j from from-b below (length sb)
          while (if ignore-case-p (char-equal (char sa i) (char sb j)) (char= (char sa i) (char sb j)))
          count 1)))

(defun builtin-vl-string-elt (string index)
  ;; (vl-string-elt STR I) -> character code at 0-based index.
  (let* ((s (autolisp-string-value (require-string string "VL-STRING-ELT")))
         (i (require-int32 (%truncated-index index "VL-STRING-ELT" 0 (1- (length s)))
                          "VL-STRING-ELT")))
    (when (or (minusp i) (>= i (length s)))
      (signal-builtin-argument-error
       :invalid-string-index
       "VL-STRING-ELT"
       "VL-STRING-ELT index ~S is out of range for a string of length ~A."
       index (length s)))
    (%character->code (char s i) (%character-code-mode))))

(defun builtin-vl-string->list (string)
  (let ((s (%string-or-symbol-name string "VL-STRING->LIST"))
        (mode (%character-code-mode)))
    (loop for c across s collect (%character->code c mode))))

(defun builtin-vl-list->string (codes)
  ;; (vl-list->string LIST-OF-INTS) -> string built from those codes.
  (unless (listp codes)
    (signal-builtin-argument-error
     :invalid-list-argument
     "VL-LIST->STRING"
     "VL-LIST->STRING expects a list of integers, got ~S."
     codes))
  ;; The end of a dotted list: ignored by BricsCAD V25 / V27, an error on AutoCAD.
  (when (cdr (last codes))
    (%divergence "improper-list" "VL-LIST->STRING" "a dotted list" "an error" "its end ignored")
    (if (%bricscad-product-p)
        (setf codes (loop for tail = codes then (cdr tail) while (consp tail)
                          collect (car tail)))
        (require-proper-list codes "VL-LIST->STRING")))
  (make-autolisp-string
   (with-output-to-string (out)
     (let ((mode (%character-code-mode))
           (mask-16-p (ignore-errors
                       (clautolisp.autolisp-reader:dialect-feature-for
                        (current-evaluation-dialect) :list-string-16-bit))))
       (dolist (code codes)
         (%report-character-code code "VL-LIST->STRING" t)
         (let* ((int (let ((int (require-int32 code "VL-LIST->STRING")))
                       ;; BricsCAD Windows: an astral or negative code keeps its
                       ;; low 16 bits ((vl-list->string '(-1)) is U+FFFF, V25.2,
                       ;; ls-probe 2026-12-17).
                       (if (and mask-16-p (or (> int #xFFFF) (minusp int)))
                           (logand int #xFFFF)
                           int)))
                ;; AutoCAD's MBCS engine (LISPSYS 0) refuses a code past a
                ;; byte -- "code caractere de la liste incorrect: 256", 2022
                ;; accoreconsole, ls-probe 2026-12-17 -- where CHR reduces it.
                (character (and (<= 0 int)
                                (or (not (eq mode :byte)) (<= int 255))
                                (%code->character int mode))))
           (unless character
             (signal-builtin-argument-error
              :invalid-character-code
              "VL-LIST->STRING"
              "VL-LIST->STRING element ~S is not a valid character code."
              code))
           (write-char character out)))))))

(defun builtin-ascii (string)
  (let ((value (autolisp-string-value (require-string string "ASCII"))))
    ;; (ascii "") is 0 on AutoCAD 2022 and BricsCAD V25 / V26 / V27
    ;; (catalogue case 99): deferred-error-catalogue-strings-numbers.
    (if (zerop (length value))
        0
        (%character->code (char value 0) (%character-code-mode)))))

;;; --- Character codes under LISPSYS 0 (dialect-platform-version-axis) -------
;;;
;;; AutoCAD 2021 made AutoLISP strings Unicode -- under LISPSYS 1 / 2; LISPSYS
;;; 0 keeps the MBCS engine, whose characters are ANSI-code-page bytes. Measured
;;; on Windows at LISPSYS 0 (probe-triage2, 2026-10-04):
;;;   AutoCAD 2022 (job 16923993438): (chr 8364) -> code 172 (8364 mod 256),
;;;     (ascii (chr 128)) 128, (vl-string->list (chr 8364)) (172);
;;;   BricsCAD V25 Windows (job 16923993442; V26 on Windows is unmeasured --
;;;     the bricscad-v26 dialect assumes the same): (chr 8364) -> code 128 (the
;;;     euro's windows-1252 byte), (ascii (chr 128)) 128;
;;;   BricsCAD V26 macOS (job 16923993439): Unicode, 8364 throughout.
;;; Characters stay Unicode inside clautolisp; what changes is the CODE a
;;; character has and the character a code designates.

(defun %lispsys-value ()
  "The effective LISPSYS, or NIL when the host has none."
  (ignore-errors (host-getvar (%sysvar-host (current-evaluation-host)) "LISPSYS")))

(defun %dialect-windows-p (dialect)
  "True when DIALECT is a Windows one -- its own platform, or the running
system's when it names none."
  (let ((platform (ignore-errors (clautolisp.autolisp-reader:autolisp-dialect-platform dialect))))
    (if platform (eq platform :windows) (uiop:os-windows-p))))

(defun %character-code-mode ()
  "How character codes map under the current dialect: NIL -- Unicode code
points; :BYTE -- AutoCAD's MBCS engine (before 2021, or LISPSYS 0, on
Windows): a code is reduced to a byte, read as windows-1252; :CP1252 --
BricsCAD at LISPSYS 0 on Windows: windows-1252 for the characters it has,
Unicode beyond."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (product (and dialect (ignore-errors (clautolisp.autolisp-reader:autolisp-dialect-product dialect))))
         (version (and dialect (ignore-errors (clautolisp.autolisp-reader:autolisp-dialect-version dialect)))))
    (when (and product (%dialect-windows-p dialect))
      (case product
        (:autocad (when (or (and (integerp version) (< version 2021))
                            (eql 0 (%lispsys-value)))
                    :byte))
        (:bricscad (when (eql 0 (%lispsys-value)) :cp1252))))))

(defun %code->character (code mode)
  "The character CODE (a non-negative integer) designates under MODE, or NIL."
  (multiple-value-bind (decode) (clautolisp.autolisp-reader.internal:single-octet-tables :cp1252)
    (flet ((byte-character (byte) (or (and decode (aref decode byte)) (code-char byte))))
      (case mode
        (:byte (byte-character (logand code 255)))
        (:cp1252 (if (< code 256) (byte-character code) (code-char code)))
        (t (code-char code))))))

(defun %character->code (character mode)
  "The code of CHARACTER under MODE. Under :CP1252 (BricsCAD on Windows) a
character windows-1252 lacks is first best-fitted -- ā and α give 97, as
on V25.2 / V27.1 (sr-probe.lsp section D, 2026-12-14) -- and keeps its
Unicode code when it has no best fit (ж stays 1078)."
  (let ((code (char-code character)))
    (if (member mode '(:byte :cp1252))
        (multiple-value-bind (decode encode)
            (clautolisp.autolisp-reader.internal:single-octet-tables :cp1252)
          (declare (ignore decode))
          (or (and encode (gethash code encode))
              (and (eq mode :cp1252)
                   (let ((base (clautolisp.autolisp-reader.internal::%windows-1252-best-fit
                                character)))
                     (and base encode (gethash (char-code base) encode))))
              (if (eq mode :byte) (logand code 255) code)))
        code)))

(defun int32->character (code operator-name)
  (let ((int32 (require-int32 code operator-name)))
    (when (minusp int32)
      (signal-builtin-argument-error
       :invalid-character-code
       operator-name
       "~A code does not designate a valid character: ~S."
       operator-name
       code))
    (let ((character (%code->character int32 (%character-code-mode))))
      (unless character
        (signal-builtin-argument-error
         :invalid-character-code
         operator-name
         "~A code does not designate a valid character: ~S."
         operator-name
         code))
      character)))

(defun %report-character-code (code operator refused-by-autocad-p)
  "Report [character-code] for CODE, an integer outside 0 to 255 given to
OPERATOR: at LISPSYS 0 on Windows, AutoCAD keeps its low byte -- or signals,
when REFUSED-BY-AUTOCAD-P -- and BricsCAD its low 16 bits, whose best fit in
windows-1252 is what ASCII and VL-STRING->LIST give. Measured on AutoCAD 2022,
BricsCAD V25 / V27 (probe-chr-codes.lsp, 2026-12-23)."
  (when (and (typep code '(signed-byte 32)) (not (<= 0 code 255)))
    (let* ((unit (logand code #xFFFF))
           ;; CCL has no character for a surrogate
           (character (%code->character unit :cp1252))
           (autocad (logand code 255))
           (bricscad (if character (%character->code character :cp1252) unit)))
      ;; (chr 65601) is "A" on both, not on BricsCAD for macOS nor in clautolisp
      (unless (and (= autocad bricscad)
                   (not refused-by-autocad-p)
                   (ignore-errors
                    (clautolisp.autolisp-reader:dialect-feature-for
                     (current-evaluation-dialect) :chr-16-bit)))
        (%divergence "character-code" operator
                     (lambda () (format nil "the code ~D (LISPSYS 0, Windows)" code))
                     (if refused-by-autocad-p
                         "an error"
                         (format nil "a character of code ~D" autocad))
                     (format nil "a character of code ~D" bricscad))))))

(defun builtin-chr (code)
  ;; On Windows both products keep strings as UTF-16 code units and CHR
  ;; keeps the low 16 bits of an astral code: (chr 128512) is U+F600 on
  ;; AutoCAD 2022 and BricsCAD V25 / V27 Windows -- it prints as U+F600 and
  ;; READ of the print is EQUAL to it -- but U+1F600 on BricsCAD V26 macOS
  ;; (probe reader-printer, 2026-11-17 / 2026-12-10).
  ;;
  ;; ls-probe (AutoCAD 2022 accoreconsole at LISPSYS 0, BricsCAD V25.2
  ;; Windows, 2026-12-17; vl-list-string-astral-code-autocad):
  ;; - (chr 0) is "" on both -- (chr 256) and (chr -256), whose code
  ;;   reduces to 0 on AutoCAD, are a one-character string;
  ;; - a negative code: AutoCAD's MBCS engine (LISPSYS 0) keeps its byte,
  ;;   (chr -1) is code 255; BricsCAD Windows its low 16 bits, U+FFFF.
  ;;   Elsewhere (AutoCAD at LISPSYS 1, macOS) not measured: an error.
  ;; (chr 65.5) is "A" on BricsCAD, an error on AutoCAD (catalogue case 104).
  (setf code (%truncated-index code "CHR"))
  (%report-character-code code "CHR" nil)
  (when (eql code 0)
    (return-from builtin-chr (make-autolisp-string "")))
  (when (and (integerp code) (minusp code))
    (cond ((eq (%character-code-mode) :byte)
           (setf code (logand code 255)))
          ((ignore-errors
            (clautolisp.autolisp-reader:dialect-feature-for
             (current-evaluation-dialect) :chr-16-bit))
           (setf code (logand code #xFFFF)))))
  (when (and (integerp code)
             (> code #xFFFF)
             (ignore-errors
              (clautolisp.autolisp-reader:dialect-feature-for
               (current-evaluation-dialect) :chr-16-bit)))
    (setf code (logand code #xFFFF)))
  (make-autolisp-string
   (string (int32->character code "CHR"))))

(defun default-line-ending (&optional (dialect (ignore-errors (current-evaluation-dialect))))
  "The line-ending convention of a text file opened under DIALECT with none
asked for (deferred-windows-text-files-crlf): what the dialect's product does
on its platform -- the C runtime's text mode (:MSVCRT) for AutoCAD and
BricsCAD on Windows, measured on BricsCAD V25.2 / V27.1 (errno-eol-probe.lsp
sections I and J, 2026-12-14) -- and otherwise the platform's own: on Windows
that text mode too (CR LF written; CR LF or a lone LF read as a line end, so
a file with LF line ends, or one appended to with CR LF ones, reads as lines:
deferred-windows-file-compat-read-after-write), :LF elsewhere."
  (let ((windows-p (if dialect (%dialect-windows-p dialect) (uiop:os-windows-p))))
    (if windows-p :msvcrt :lf)))

(defun open-default-external-format (&optional direction)
  "Resolve the default file encoding for `open` when no explicit
per-open encoding argument (or BricsCAD ,ccs= suffix) is supplied.

  0. the `file' situation (-Efile / -Efile-read / -Efile-write): the
     AutoLISP globals *AUTOLISP-FILE-READ-ENCODING* (DIRECTION :input) and
     *AUTOLISP-FILE-WRITE-ENCODING* (otherwise), empty when not given;

Then the precedence mirrors the input/LOAD path (autolisp-runtime
AUTOLISP-LOAD-FILE-IN-CONTEXT) so a value written and read back
under the same encoding round-trips:

  1. the AutoLISP-level *AUTOLISP-FILE-ENCODING* global (settable at
     runtime, also seeded from the CLI -e flag), via
     LOOKUP-AUTOLISP-FILE-ENCODING;
  2. else the active dialect's default file encoding;
  3. else :iso-8859-1 (the historic ANSI/MBCS legacy default) when no
     dialect is in scope.

Before this consulted only tiers 2-3, so OPEN-for-write ignored
*AUTOLISP-FILE-ENCODING* / -e and always wrote ANSI bytes while the
read path honoured them — see open-write-ignores-file-encoding.issue.

Under the AutoCAD dialects, and BricsCAD's on Windows (V25.2 / V27.1, sr-probe.lsp
section D, 2026-12-14) (autocad-open-encoding-lispsys-divergence,
measured on AutoCAD 2022, E1 job 16980926802; Autodesk's OPEN page: with no
encoding argument \"the file is assumed to contain ... MBCS\"):

  - WRITE (DIRECTION not :input): windows-1252 at every LISPSYS level,
    after tier 0 -- LISPSYS governs LOAD and the default READ, not OPEN's
    default write. Only an explicit -Esource / -e (the non-empty
    *AUTOLISP-CAD-LOAD-ENCODING*) keeps tiers 1-3, the user having asked
    for that encoding.
  - READ: tiers 1-3 as above; when they give UTF-8 (LISPSYS 1 / 2) the
    second value is :UNICODE, telling OPEN to decode as AutoCAD does: a BOM
    skipped, UTF-8 when the file is well-formed, windows-1252 otherwise.

Returns (values EXTERNAL-FORMAT READ-POLICY)."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (product (and dialect
                       (ignore-errors
                        (clautolisp.autolisp-reader:autolisp-dialect-product dialect))))
         (autocad-p (eq product :autocad))
         ;; BricsCAD on Windows writes and reads the ANSI code page too:
         ;; V25.2 / V27.1 wrote € as byte 128 and read it back so
         ;; (sr-probe.lsp section D, 2026-12-14; V25 already 2026-11-03).
         ;; Unlike AutoCAD's, its default write still yields to a file
         ;; encoding the user asked for (*AUTOLISP-FILE-ENCODING*, -e).
         (bricscad-windows-p (and (eq product :bricscad)
                                  (ignore-errors (%dialect-windows-p dialect))))
         (ansi-p (or autocad-p bricscad-windows-p))
         (asked (ignore-errors (clautolisp.autolisp-runtime:lookup-autolisp-file-encoding)))
         (situation (clautolisp.autolisp-runtime:lookup-autolisp-encoding-variable
                     (if (eq direction :input)
                         "*AUTOLISP-FILE-READ-ENCODING*"
                         "*AUTOLISP-FILE-WRITE-ENCODING*"))))
    (cond
      (situation situation)
      ((and (or autocad-p (and bricscad-windows-p (not asked)))
            (not (eq direction :input))
            (not (clautolisp.autolisp-runtime:lookup-autolisp-encoding-variable
                  "*AUTOLISP-CAD-LOAD-ENCODING*")))
       :cp1252)
      (t
       (let ((external-format
               (or asked
                   (and dialect
                        (clautolisp.autolisp-reader:autolisp-dialect-default-file-encoding
                         dialect))
                   :iso-8859-1)))
         (values external-format
                 (and ansi-p
                      (eq direction :input)
                      (eq :unicode (clautolisp.autolisp-runtime::%autocad-source-policy
                                    external-format))
                      :unicode)))))))

(defun %split-bricscad-mode-suffix (mode-string)
  "Parse BricsCAD's `,ccs=ENC' mode-suffix syntax from a MODE
argument to OPEN. Returns (values BASE-MODE CCS-ENCODING-STRING)
where:

- BASE-MODE is the mode-string with the `,ccs=' segment stripped
  (e.g. \"r,ccs=UTF-8\" -> \"r\").
- CCS-ENCODING-STRING is the encoding name from the suffix as a
  CL string, or nil when no suffix is present.

The BricsCAD spec accepts only `,ccs=ENC' at the tail (after the
mode letter), not arbitrary parameter ordering, so we look at the
last comma. encoding-dispatch.issue, section 'Per-dialect behavior
/ --bricscad'."
  (let ((comma-pos (position #\, mode-string :from-end t)))
    ;; COND truth-tests only consume the primary value, so a `(values
    ;; ... ...)` inside a cond clause would silently drop the
    ;; secondary value. Use a nested IF that returns the VALUES form
    ;; in tail position from the outer DEFUN so multiple-value-bind
    ;; in the caller sees both values.
    (if comma-pos
        (let ((tail (subseq mode-string (1+ comma-pos))))
          (if (and (>= (length tail) 4)
                   (string-equal "ccs=" tail :end2 4))
              (values (subseq mode-string 0 comma-pos)
                      (subseq tail 4))
              (values mode-string nil)))
        (values mode-string nil))))

(defun %autocad-encoding-literal-p (s)
  "True when S is one of the AutoCAD 2021+ third-argument literals
\"utf8\" or \"utf8-bom\" (case-insensitive). Used by the dispatcher
to route a positional encoding to the AutoCAD native form rather
than the clautolisp form when running under --autocad."
  (and (stringp s)
       (or (string-equal s "utf8")
           (string-equal s "utf8-bom"))))

(defun %autocad-supports-encoding-p (encoding-string)
  "True when AutoCAD can natively express ENCODING-STRING (a
clautolisp-canonical or AutoCAD-literal name). AutoCAD's third-arg
OPEN extension supports UTF-8 only; UTF-16 / UTF-32 are not
expressible. Used by %CHECK-OPEN-ENCODING-SUPPORTED to fire
ENC-UNSUPPORTED-TARGET under --autocad."
  (and (stringp encoding-string)
       (or (string-equal encoding-string "utf8")
           (string-equal encoding-string "utf8-bom")
           (string-equal encoding-string "UTF-8")
           (string-equal encoding-string "UTF-8-BOM")
           (string-equal encoding-string "ANSI")
           (string-equal encoding-string "MBCS")
           (string-equal encoding-string "US-ASCII")
           (string-equal encoding-string "ASCII")
           (and (>= (length encoding-string) 3)
                (string-equal "CP-" encoding-string :end2 3)))))

(defun %check-open-encoding-supported (encoding-string operator-name)
  "Emit ENC-UNSUPPORTED-TARGET when:

- The active dialect's vendor runtime can't natively express
  ENCODING-STRING (e.g. UTF-16 under --autocad: the AutoCAD runtime
  simply does not provide a UTF-16 reader), or
- The host CL implementation does not ship the corresponding
  external-format (e.g. CP-936 on a stripped SBCL build).

Informational — the runtime still attempts the open; downstream
errors are the user's signal that the encoding is actually wrong."
  (when encoding-string
    (let* ((dialect (current-evaluation-dialect))
           (name (clautolisp.autolisp-reader:autolisp-dialect-template-name dialect)))
      ;; Dialect-level check: AutoCAD doesn't express UTF-16 / UTF-32.
      (when (and (eq name :autocad-2026)
                 (not (%autocad-supports-encoding-p encoding-string)))
        (clautolisp.autolisp-runtime:signal-encoding-diagnostic
         :enc-unsupported-target
         "~A: encoding ~S has no AutoCAD-native expression (UTF-16 / UTF-32 are not in scope)."
         operator-name encoding-string))
      ;; Host-CL probe: catches CP-NNNN values the impl doesn't ship.
      (let* ((kw (handler-case
                     (parse-open-external-format encoding-string)
                   (error () nil))))
        (when (and kw
                   (keywordp kw)
                   (not (%host-cl-supports-encoding-p kw)))
          (clautolisp.autolisp-runtime:signal-encoding-diagnostic
           :enc-unsupported-target
           "~A: encoding ~S (~S) is not available on the running CL implementation."
           operator-name encoding-string kw))))))

(defun %check-open-host-dependent-write (encoding-string direction operator-name)
  "Emit ENC-HOST-DEPENDENT (info-level) when ENCODING-STRING resolves
to ANSI in a write context. ANSI's actual byte mapping depends on
the host's SYSCODEPAGE, so writing under ANSI yields output that
varies host-to-host — non-reproducible. Reading is fine; only
write triggers the lint."
  (when (and encoding-string
             (eq direction :output)
             (or (string-equal encoding-string "ANSI")
                 (string-equal encoding-string "MBCS")))
    (clautolisp.autolisp-runtime:signal-encoding-diagnostic
     :enc-host-dependent
     "~A: writing under ~S resolves to the host's SYSCODEPAGE at I/O time; output is not portable across hosts. Use ~S or an explicit CP-NNNN for reproducibility."
     operator-name encoding-string "CP-1252")))

(defun %open-autocad-rejects-encoding-p (dialect)
  "True when DIALECT's AutoCAD has no third argument to OPEN: before 2021
(the argument arrived with the Unicode engine), or on Windows at LISPSYS 0
-- AutoCAD 2022 at LISPSYS 0 answered (open f \"w\" \"utf8\") with \"too
many arguments\" (probe-triage2 job 16923993438, probe-open-encoding MR
!432)."
  (let ((version (ignore-errors (clautolisp.autolisp-reader:autolisp-dialect-version dialect))))
    (or (and (integerp version) (< version 2021))
        (eq (%character-code-mode) :byte))))

(defun %open-encoding-divergence (form value-string dialect)
  "What the vendor of DIALECT does with an OPEN encoding FORM, as measured
(open-third-argument-dialect-divergence.issue): NIL when the call works the
same there, else (values CODE MESSAGE) for the diagnostic. FORM is
:POSITIONAL (the third argument, VALUE-STRING) or :CCS-SUFFIX (the
\",ccs=VALUE-STRING\" mode suffix). Silent under clautolisp and lax (and
any dialect without a product that is not strict)."
  (let* ((name (clautolisp.autolisp-reader:autolisp-dialect-name dialect))
         (product (clautolisp.autolisp-reader:autolisp-dialect-product dialect))
         (platform (clautolisp.autolisp-reader:autolisp-dialect-platform dialect))
         (version (clautolisp.autolisp-reader:autolisp-dialect-version dialect))
         (lispsys (%lispsys-value))
         (autocad-literal-p (%autocad-encoding-literal-p value-string))
         (vendor (case product
                   (:autocad (format nil "AutoCAD~@[ ~D~]" version))
                   (:bricscad (format nil "BricsCAD~@[ V~D~]" version)))))
    (flet ((say (control &rest args)
             (values (if (eq name :strict) :enc-extension-used :enc-foreign-dialect)
                     (apply #'format nil control args))))
      (ecase form
        (:positional
         (case product
           (:autocad
            (cond
              ((and (integerp version) (< version 2021))
               (say "OPEN: ~A has no third (encoding) argument (it arrived in ~
AutoCAD 2021): (open f mode ~S) is \"too many arguments\" there; clautolisp ~
accepts it." vendor value-string))
              ((%open-autocad-rejects-encoding-p dialect)
               (say "OPEN: ~A (LISPSYS ~A) rejects a third argument (too many ~
arguments, measured on AutoCAD 2022); clautolisp accepts ~S." vendor
                    (or lispsys 0) value-string))
              (autocad-literal-p nil)
              (t
               (say "OPEN: ~A documents only \"utf8\" and \"utf8-bom\" as the ~
third argument (LISPSYS 1/2); ~S is a clautolisp encoding name it does not ~
document; clautolisp accepts it." vendor value-string))))
           (:bricscad
            (if autocad-literal-p
                (say "OPEN: ~A accepts ~S as a third argument but it has no ~
effect there (measured: V25 Windows, V26 macOS; no BOM, the file keeps the ~
default encoding); clautolisp honours it." vendor value-string)
                (say "OPEN: ~A rejects ~S as a third argument (bad argument ~
type, measured); clautolisp accepts it." vendor value-string)))
           (t
            (when (eq name :strict)
              (say "OPEN: the third (encoding) argument ~S is not portable: ~
AutoCAD 2022 at LISPSYS 0 rejects it (too many arguments), BricsCAD accepts ~
only \"utf8\" / \"utf8-bom\" and ignores them, any other name is a bad ~
argument type there; clautolisp accepts it." value-string)))))
        (:ccs-suffix
         (case product
           (:autocad
            (say "OPEN: ~A ignores the \",ccs=~A\" mode suffix (measured on ~
AutoCAD 2022: the file is written in its default encoding); clautolisp ~
honours it." vendor value-string))
           (:bricscad
            (cond
              ((not (eq platform :windows))
               (say "OPEN: ~A on ~A ignores the \",ccs=~A\" mode suffix ~
(measured on V26 macOS: always UTF-8); clautolisp honours it."
                    vendor (case platform (:macos "macOS") (:linux "Linux") (t platform))
                    value-string))
              ((member (clautolisp.autolisp-runtime:squeeze-encoding-name value-string)
                       '("UTF8" "UTF16LE") :test #'string=)
               nil)
              (t
               (say "OPEN: ~A on Windows honours \",ccs=UTF-8\" and ~
\",ccs=UTF-16LE\" (measured); \",ccs=~A\" is unmeasured there; clautolisp ~
honours it." vendor value-string))))
           (t
            (when (eq name :strict)
              (say "OPEN: the \",ccs=~A\" mode suffix is not portable: only ~
BricsCAD on Windows honours it; AutoCAD and BricsCAD on macOS ignore it; ~
clautolisp honours it." value-string)))))))))

(defun %dispatch-open-encoding-diagnostic (form value-string)
  "Emit the out-of-dialect diagnostic for an OPEN call using an encoding
FORM -- :POSITIONAL (the third argument; :POSITIONAL-AUTOCAD and
:POSITIONAL-CLAUTOLISP are accepted as synonyms) or :CCS-SUFFIX (the
\",ccs=ENC\" mode suffix) -- when the call would not work the same on the
dialect's vendor (%OPEN-ENCODING-DIVERGENCE, measured). pjb 2026-10-06:
\"open third argument: lenient, but dialect warn when it's used in other
dialects or strict.\" So every dialect but strict honours the form; only this
report varies: [enc-foreign-dialect] under the vendor dialects,
[enc-extension-used] under strict (an error there), nothing under clautolisp
and lax."
  (let ((dialect (ignore-errors (current-evaluation-dialect))))
    (when dialect
      (multiple-value-bind (code message)
          (%open-encoding-divergence
           (if (eq form :ccs-suffix) :ccs-suffix :positional)
           value-string dialect)
        (when code
          (clautolisp.autolisp-runtime:signal-encoding-diagnostic
           code "~A" message))))))

(defun %open-mode-leaf-policy (raw-mode-string)
  "The %RESOLVE-PATH-CASE leaf policy for an OPEN mode string: :must-exist
for read, :as-written for write, :prefer-existing for append. An
unrecognised mode is treated as read, which is the conservative choice --
it never creates under a folded name."
  (let ((c (and (stringp raw-mode-string)
                (plusp (length raw-mode-string))
                (char-downcase (char raw-mode-string 0)))))
    (case c
      (#\w :as-written)
      (#\a :prefer-existing)
      (t    :must-exist))))

(defun %autocad-dialect-p ()
  "True when the current dialect is an AutoCAD one (any version / platform)."
  (eq :autocad (ignore-errors
                (clautolisp.autolisp-reader:autolisp-dialect-product
                 (current-evaluation-dialect)))))

(defun %bricscad-windows-dialect-p ()
  "True when the current dialect is a BricsCAD one on Windows (any version)."
  (let ((dialect (ignore-errors (current-evaluation-dialect))))
    (and dialect
         (eq :bricscad (ignore-errors
                        (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))
         (eq :windows (ignore-errors
                       (clautolisp.autolisp-reader:autolisp-dialect-platform dialect))))))

(defun %open-ccs-writes-bom-p (path mode-string ccs-string encoding-string)
  "Whether this OPEN writes a byte-order mark first: under a Windows BricsCAD
dialect, a \",ccs=UTF-8\" or \",ccs=UTF-16LE\" suffix (and no positional
encoding, which wins over it) on mode \"w\", or on mode \"a\" when the file
is new or empty. BricsCAD V25 on Windows writes the BOM on \"w\" and none on
an append to an existing file (probe-open-encoding, jobs 16968316289 and
17027935338); an \"a\" that creates the file is unmeasured, and writes it as
\"w\" does, since the file it creates is the same."
  (and ccs-string
       (null encoding-string)
       (plusp (length mode-string))
       (member (clautolisp.autolisp-runtime:squeeze-encoding-name ccs-string)
               '("UTF8" "UTF16LE") :test #'string=)
       (%bricscad-windows-dialect-p)
       (case (char-downcase (char mode-string 0))
         (#\w t)
         (#\a (let ((existing (present-file path)))
                (or (null existing)
                    (ignore-errors
                     (with-open-file (in existing :element-type '(unsigned-byte 8))
                       (zerop (file-length in)))))))
         (t nil))))

(defun %open-file-stream (path direction if-exists if-does-not-exist
                          external-format read-policy encoding-string mode-string
                          &optional ccs-string input-replacement)
  "The host stream OPEN hands back, or NIL. Plain
OPEN-WITH-EXTERNAL-FORMAT, except under the AutoCAD dialects where three
measured behaviours of AutoCAD 2022 (LISPSYS 1 / 2; E1 job 16980926802,
autocad-open-encoding-lispsys-divergence) are reproduced:

  - READ-POLICY :UNICODE (a default (open f \"r\") at UTF-8): decode the
    file as AutoCAD does -- a UTF-8 BOM skipped, UTF-8 when well-formed,
    windows-1252 otherwise (AUTOCAD-OPEN-READ-ENCODING);
  - (open f \"r\" \"utf8\"): strict UTF-8 -- a BOM is an ordinary U+FEFF
    character, and the data ends at the first byte that is not UTF-8;
  - (open f \"w\" \"utf8-bom\"): a BOM (EF BB BF) first.

Under the Windows BricsCAD dialects, a \",ccs=UTF-8\" / \",ccs=UTF-16LE\"
mode suffix writes the BOM first on \"w\" (and on an \"a\" that creates the
file), as BricsCAD V25 does: %OPEN-CCS-WRITES-BOM-P. BricsCAD's positional
encoding argument was measured to write none (probe-open-encoding), and the
clautolisp / lax / strict behaviour is unchanged.

INPUT-REPLACEMENT (-Ereplacement-in, already resolved: a character,
:LOW-BYTE, or NIL to signal) applies to the ordinary :INPUT case only."
  (flet ((plain (format &optional input-replacement)
           (clautolisp.autolisp-reader:open-with-external-format
            path
            :direction direction
            :if-exists if-exists
            :if-does-not-exist if-does-not-exist
            :external-format format
            :input-replacement input-replacement)))
    (cond
      ((and (eq read-policy :unicode) (eq direction :input))
       (multiple-value-bind (format skip-bom-p)
           (clautolisp.autolisp-reader.internal:autocad-open-read-encoding path)
         (let ((stream (plain format)))
           (when (and stream skip-bom-p)
             (let ((first (read-char stream nil nil)))
               (when (and first (/= (char-code first) #xFEFF))
                 (unread-char first stream))))
           stream)))
      ((and encoding-string
            (eq direction :input)
            (string-equal encoding-string "utf8")
            (%autocad-dialect-p))
       (let ((stream (plain external-format)))
         (when stream
           (let ((prefix (clautolisp.autolisp-reader.internal:autocad-strict-utf-8-text path)))
             (if prefix
                 (progn (close stream) (make-string-input-stream prefix))
                 stream)))))
      ((and encoding-string
            (eq direction :output)
            (string= mode-string "w")
            (string-equal encoding-string "utf8-bom")
            (%autocad-dialect-p))
       (let ((stream (plain external-format)))
         (when stream
           (write-char (code-char #xFEFF) stream))
         stream))
      ((and (eq direction :output)
            (%open-ccs-writes-bom-p path mode-string ccs-string encoding-string))
       ;; Decided before opening: "a" asks whether the file is new or empty.
       (let ((stream (plain external-format)))
         (when stream
           (write-char (code-char #xFEFF) stream))
         stream))
      ((eq direction :input)
       ;; -Ereplacement-in: only here, where the read would signal; the two
       ;; AutoCAD branches above are measured decodings and never do.
       (handler-bind
           ((clautolisp.autolisp-reader:input-bytes-replaced
              (lambda (condition)
                (clautolisp.autolisp-runtime:emit-encoding-replacement-in-warning
                 "OPEN"
                 (clautolisp.autolisp-reader:input-bytes-replaced-pathname condition)
                 (clautolisp.autolisp-reader:input-bytes-replaced-count condition)
                 (clautolisp.autolisp-reader:input-bytes-replaced-external-format condition)
                 (clautolisp.autolisp-reader:input-bytes-replaced-replacement condition)))))
         (plain external-format input-replacement)))
      (t (plain external-format)))))

(defun builtin-open (filename mode &optional encoding)
  ;; Documented to set ERRNO on failure (autolisp-spec §16 ERRNO
  ;; :coupled). Autodesk's enumerated code-set has no dedicated
  ;; "file not found" / "cannot open" value for OPEN; we use 22
  ;; (Value out of range) as the catch-all "argument rejected by
  ;; the host" code that the AutoLISP corpus already observes.
  ;;
  ;; Three sources of encoding selection, in precedence order:
  ;;   1. The third positional ENCODING argument (clautolisp /
  ;;      AutoCAD form).
  ;;   2. The BricsCAD ,ccs=ENC mode-suffix.
  ;;   3. The dialect default.
  ;; A diagnostic is emitted for each foreign-dialect form via
  ;; %DISPATCH-OPEN-ENCODING-DIAGNOSTIC; the runtime still honours
  ;; the encoding (user code stays runnable across dialects).
  (let* ((path-string (autolisp-string-value (require-string filename "OPEN")))
         (raw-mode-string (autolisp-string-value (require-string mode "OPEN")))
         ;; The mode decides how the case-folding walk treats the LAST
         ;; component: "r" must find an existing file, "w" CREATES and so
         ;; takes the name as written -- (open "Rapport.txt" "w") must not
         ;; land on a pre-existing RAPPORT.TXT and overwrite a file the
         ;; author never named -- and "a" is the mixed case the request
         ;; asked to decide explicitly: append to that file if it is
         ;; there, create it under the given name if it is not.
         (path (resolve-open-search-pathname
                path-string "OPEN" (%open-mode-leaf-policy raw-mode-string)))
         ;; The third argument is ALWAYS taken (pjb 2026-10-06: lenient);
         ;; where the dialect's vendor refuses or ignores it,
         ;; %DISPATCH-OPEN-ENCODING-DIAGNOSTIC below says so.
         (encoding-string (when encoding
                            (autolisp-string-value
                             (require-string encoding "OPEN"))))
         (external-format nil)
         ;; :UNICODE when the default read decodes as AutoCAD at LISPSYS
         ;; 1 / 2 does (OPEN-DEFAULT-EXTERNAL-FORMAT's second value).
         (read-policy nil))
    (emit-dotdot-path-portability-warning path-string "OPEN")
    (multiple-value-bind (mode-string ccs-encoding-string)
        (%split-bricscad-mode-suffix raw-mode-string)
     ;; BricsCAD's binary modes "rb" / "wb" / "ab": one byte per character
     ;; (ISO-8859-1), whatever encoding is asked for (probe-vle-more.lsp).
     (let ((binary-p (%binary-open-mode-p mode-string)))
      (when binary-p
        (setf mode-string (subseq mode-string 0 1)))
      (when ccs-encoding-string
        (%dispatch-open-encoding-diagnostic :ccs-suffix ccs-encoding-string))
      (when encoding-string
        (%dispatch-open-encoding-diagnostic :positional encoding-string))
      ;; ENC-UNSUPPORTED-TARGET — encoding is foreign to the host's
      ;; expressive range (e.g. UTF-16 under --autocad).
      (let ((effective-encoding-string
             (or encoding-string ccs-encoding-string)))
        (when effective-encoding-string
          (%check-open-encoding-supported effective-encoding-string "OPEN")))
      ;; a mode for which nothing is opened, a folder, a pattern: nil
      (when (or (null (open-direction-and-options mode-string))
                (%pattern-name-p path-string)
                (string= path-string "")
                (uiop:directory-exists-p path)
                (not (%folder-there-p path)))
        (return-from builtin-open (errno-and-return (%file-miss-errno) nil)))
      (%write-out-open-files)
      (multiple-value-setq (external-format read-policy)
        (cond
          (binary-p (values :latin-1 nil))
          ;; Positional wins over CCS when both supplied — more
          ;; explicit form. Document for users via the
          ;; foreign-dialect diagnostic the ccs= already emitted.
          (encoding-string
           (parse-open-external-format encoding-string))
          (ccs-encoding-string
           (parse-open-external-format ccs-encoding-string))
          (t (open-default-external-format
              (if (and (plusp (length mode-string))
                       (char-equal #\r (char mode-string 0)))
                  :input
                  :output)))))
      (multiple-value-bind (direction if-exists if-does-not-exist)
          (open-direction-and-options mode-string)
       ;; The line-ending convention: the one the encoding names
       ;; (\"UTF-8-dos\"), else the dialect's on its platform; none for a
       ;; binary mode. Applied over the stream %OPEN-FILE-STREAM opens without
       ;; it (deferred-windows-text-files-crlf).
       (let ((line-ending (and (not binary-p)
                               (or (clautolisp.autolisp-reader.internal:external-format-newline
                                    external-format)
                                   (default-line-ending)))))
        (setf external-format (clautolisp.autolisp-reader.internal:external-format-without-newline
                               external-format))
        ;; ENC-HOST-DEPENDENT — writing under ANSI / MBCS yields
        ;; host-dependent output. Read paths are silent.
        (let ((effective-encoding-string
               (or encoding-string ccs-encoding-string)))
          (when effective-encoding-string
            (%check-open-host-dependent-write
             effective-encoding-string direction "OPEN")))
        ;; SECURELOAD gate: OPEN is not gated by Autodesk, but pjb
        ;; directs clautolisp to gate it for files whose extension is in
        ;; the gated set (a .lsp etc. can be read then evaluated). Only
        ;; gated extensions are affected; ordinary data files are not.
        (when (secureload-gated-extension-p path-string)
          (when (eq :block (%secureload-guard (namestring path)
                                              "OPEN" :sec-untrusted-open))
            (return-from builtin-open
              (call-with-autolisp-error-handler
               (lambda ()
                 (set-autolisp-errno 22)
                 (signal-builtin-host-error
                  :open-untrusted-file
                  "OPEN"
                  "OPEN blocked: ~A is a gated file in an untrusted ~
location (SECURELOAD=2). Add its folder to TRUSTEDPATHS to trust it."
                  path-string))))))
        ;; -Ereplacement-in, resolved OUTSIDE the handler below: a value
        ;; naming no policy is an AutoLISP error naming the variable, not a
        ;; failed OPEN.
        (let ((input-replacement
                (and (eq direction :input)
                     (clautolisp.autolisp-runtime:input-replacement-argument
                      (clautolisp.autolisp-runtime:resolve-encoding-replacement-in)))))
        (handler-case
            (let ((stream (%open-file-stream path direction if-exists if-does-not-exist
                                             external-format read-policy
                                             encoding-string mode-string
                                             ccs-encoding-string input-replacement)))
              (if stream
                  (let ((file (make-autolisp-file
                               (clautolisp.autolisp-reader.internal:wrap-line-ending-stream
                                stream direction line-ending)
                               path-string raw-mode-string external-format)))
                    (%open-files)
                    (push (cons (namestring path) file) *open-files*)
                    (errno-and-return (%kept-success-errno) file))
                  (errno-and-return (%file-miss-errno) nil)))
          (error ()
            (errno-and-return (%file-miss-errno) nil))))))))))

(defun resolve-existing-file (filename support-paths)
  ;; AutoLISP's `findfile` and `findtrustedfile` accept both absolute
  ;; and relative paths. Absolute paths are looked up directly via
  ;; probe-file; relative paths walk the configured support / trusted
  ;; path list.
  ;; What FINDFILE returns is stored by the caller and used again later,
  ;; so the case-folding walk has to NORMALISE, not merely locate: handing
  ;; back the name as written would resolve once and fail on the next
  ;; round (case-insensitive-pathname-resolution.issue). PROBE-FILE
  ;; already returns the real name, so the fold only has to get us to a
  ;; path that probes.
  (let ((normalized (%map-in-safe (normalize-path-string filename))))
    (cond
      ((directory-prefix-p normalized)
       (let* ((path (if (absolute-path-string-p normalized)
                        (pathname normalized)
                        (merge-pathnames normalized
                                         (pathname (autolisp-current-directory)))))
              (located (present-file path)))
         (when (and (null located) (%case-insensitive-paths-enabled-p))
           (let ((folded (%fold-pathname-case path "FINDFILE" :must-exist)))
             (unless (equal folded path)
               (setf located (present-file folded)))))
         (and located (namestring located))))
      (t
       (search-path-list-for-file filename support-paths "FINDFILE")))))

(defun %without-last-separator (located name operator)
  "The path LOCATED for NAME. A folder has no separator at its end; AutoCAD does not find it when NAME has one
(probe-file-functions.lsp, 2026-12-30)."
  (let ((path (and located (if (pathnamep located) (namestring located) located))))
    (cond ((or (null path) (< (length path) 2) (not (find (char path (1- (length path))) "/\\"))
               (find #\: path :start (max 0 (- (length path) 2))))
           located)
          ((and (find (char name (1- (length name))) "/\\")
                (progn (%divergence "file-answer" operator "a folder with a separator at its end" "nil" "the folder")
                       (not (%bricscad-product-p))))
           nil)
          (t (subseq path 0 (1- (length path)))))))

(defun builtin-findfile (filename)
  ;; FINDFILE searches the UNION of the support path and the trusted
  ;; paths, without filtering by trust (secureload trust model spec
  ;; § 'Which functions are gated'). Documented to set ERRNO on failure;
  ;; no dedicated code, so 22 (Value out of range) as for OPEN.
  (let* ((value (autolisp-string-value (require-string filename "FINDFILE")))
         (search-dirs (append (%effective-support-dirs)
                              (%secureload-trusted-dirs)))
         ;; The empty name names nothing: nil on AutoCAD 2022, BricsCAD V25
         ;; and V26 (probe-logfile); resolving it found the current directory.
         (located (%without-last-separator
                   (and (string/= value "") (not (%pattern-name-p value))
                        (resolve-existing-file value search-dirs))
                   value "FINDFILE")))
    (emit-dotdot-path-portability-warning value "FINDFILE")
    (emit-forward-slash-ellipsis-portability-warning value "FINDFILE")
    (if located
        ;; MAP-OUT the physical (build-frame) path back to the user/run
        ;; frame before returning it (spec §4.3).  Identity on Unix.
        (errno-and-return (%kept-success-errno) (make-autolisp-string (%map-out-safe located)))
        (errno-and-return (%file-miss-errno) nil))))

(defun builtin-findtrustedfile (filename)
  ;; FINDTRUSTEDFILE returns a file only when it is in a TRUSTED location
  ;; (TRUSTEDPATHS u the implicit folders) — the trusted-only intersection
  ;; (secureload trust model spec). Same ERRNO contract as FINDFILE.
  (let* ((value (autolisp-string-value (require-string filename "FINDTRUSTEDFILE")))
         (located (%without-last-separator
                   (and (string/= value "") (not (%pattern-name-p value))
                        (resolve-existing-file value (%secureload-trusted-dirs)))
                   value "FINDTRUSTEDFILE")))
    (if located
        (errno-and-return (%kept-success-errno) (make-autolisp-string (%map-out-safe located)))
        (errno-and-return (%file-miss-errno) nil))))

(defun builtin-vl-directory-files (&optional directory pattern (directories nil directories-p))
  ;; BricsCAD takes a folder or a pattern that is no text as left out, but not nil for the third argument
  ;; (probe-file-functions.lsp, 2026-12-30).
  (when (or (and directory (not (typep directory 'autolisp-string)))
            (and pattern (not (typep pattern 'autolisp-string))))
    (%divergence "file-answer" "VL-DIRECTORY-FILES" "a folder or a pattern that is no text" "an error" "as left out")
    (when (%bricscad-product-p)
      (unless (typep directory 'autolisp-string) (setf directory nil))
      (unless (typep pattern 'autolisp-string) (setf pattern nil))))
  (when (and directories-p (null directories))
    (%divergence "file-answer" "VL-DIRECTORY-FILES" "nil for the third argument" "as left out" "an error")
    (when (%bricscad-product-p) (require-int32 directories "VL-DIRECTORY-FILES")))
  (setf directories (%truncated-index directories "VL-DIRECTORY-FILES"))
  (let* ((directory-value (if directory
                              (autolisp-string-value
                               (require-string directory "VL-DIRECTORY-FILES"))
                              (autolisp-current-directory)))
         (pattern-value (if pattern
                            (autolisp-string-value
                             (require-string pattern "VL-DIRECTORY-FILES"))
                            "*.*"))
         (resolved-directory (resolve-directory-pathname directory-value
                                                        "VL-DIRECTORY-FILES"))
         (selector (directory-selector-kind directories)))
    (handler-case
        (if (uiop:directory-exists-p resolved-directory)
            (let ((results (collect-directory-entries
                            resolved-directory
                            selector
                            (normalized-directory-pattern pattern-value))))
              (if results
                  results
                  nil))
            nil)
      (file-error ()
        nil))))

(defun builtin-vl-file-directory-p (filename)
  ;; Resolve the DIRECTORY form (trailing separator ensured) so a directory
  ;; named with OR without its final separator is recognised alike, as AutoCAD
  ;; and BricsCAD do (cador-vl-directory-files-windows-directory-selector).
  ;; A file path with a trailing separator is still not a directory, so
  ;; directory-exists-p correctly returns nil for it.
  (let* ((value (autolisp-string-value
                 (let ((name (require-string filename "VL-FILE-DIRECTORY-P")))
                   (when (or (string= "" (autolisp-string-value name)) (%pattern-name-p (autolisp-string-value name)))
                     (return-from builtin-vl-file-directory-p nil))
                   name)))
         (resolved (resolve-open-pathname (ensure-directory-string value)
                                          "VL-FILE-DIRECTORY-P")))
    (if (uiop:directory-exists-p resolved)
        (autolisp-true)
        nil)))

(defun builtin-vl-filename-base (filename)
  (multiple-value-bind (directory leaf dot-position report)
      (split-filename-components (autolisp-string-value (require-string filename "VL-FILENAME-BASE")))
    (declare (ignore directory))
    (funcall report :name)
    (make-autolisp-string (subseq leaf 0 dot-position))))

(defun builtin-vl-filename-directory (filename)
  (multiple-value-bind (directory leaf dot-position report)
      (split-filename-components (autolisp-string-value (require-string filename "VL-FILENAME-DIRECTORY")))
    (declare (ignore leaf dot-position))
    (funcall report :directory)
    (make-autolisp-string directory)))

(defun builtin-vl-filename-extension (filename)
  (multiple-value-bind (directory leaf dot-position report)
      (split-filename-components (autolisp-string-value (require-string filename "VL-FILENAME-EXTENSION")))
    (declare (ignore directory))
    (funcall report :name)
    (and dot-position (make-autolisp-string (subseq leaf dot-position)))))

(defun builtin-vl-file-delete (filename)
  (let* ((value (autolisp-string-value
                 (require-string filename "VL-FILE-DELETE")))
         (resolved (if (%pattern-name-p value)
                       (return-from builtin-vl-file-delete nil)
                       (resolve-open-pathname value "VL-FILE-DELETE"))))
    (when (%held-open-p resolved) (return-from builtin-vl-file-delete nil))
    (handler-case
        (progn
          (delete-file resolved)
          (autolisp-true))
      (file-error ()
        nil))))

(defun builtin-vl-file-rename (old-filename new-filename)
  (let* ((old-value (autolisp-string-value
                     (require-string old-filename "VL-FILE-RENAME")))
         (new-value (autolisp-string-value
                     (require-string new-filename "VL-FILE-RENAME")))
         (old-path (if (or (%pattern-name-p old-value) (%pattern-name-p new-value))
                       (return-from builtin-vl-file-rename nil)
                       (resolve-open-pathname old-value "VL-FILE-RENAME")))
         ;; The NEW name is taken as written: renaming onto a
         ;; pre-existing entry that differs only by case would clobber a
         ;; file the caller never named.
         (new-path (resolve-open-pathname new-value "VL-FILE-RENAME"
                                          :as-written)))
    (when (%held-open-p old-path) (return-from builtin-vl-file-rename nil))
    ;; the name it has already: T (probe-file-functions.lsp, 2026-12-30)
    (when (and (string/= old-value "") (string= (namestring old-path) (namestring new-path)) (present-file old-path))
      (return-from builtin-vl-file-rename (autolisp-true)))
    (when (and (string/= old-value "") (uiop:directory-exists-p old-path))
      (%divergence "file-answer" "VL-FILE-RENAME" "a folder" "T, it is renamed" "nil")
      (when (%bricscad-product-p) (return-from builtin-vl-file-rename nil)))
    (handler-case
        (if (or (present-file new-path) (not (%folder-there-p new-path)))
            nil
            (progn
              (%rename-file-as old-path new-path)
              (autolisp-true)))
      (file-error ()
        nil))))

(defun %rename-file-as (old new)
  "Rename the file OLD to NEW, which gets no type from OLD when it has none."
  (rename-file old (if (pathname-type new) new (make-pathname :type :unspecific :defaults new))))

(defun builtin-vl-file-size (filename)
  (let* ((value (autolisp-string-value
                 (require-string filename "VL-FILE-SIZE")))
         (resolved (and (string/= value "")
                        (not (%pattern-name-p value))
                        (resolve-open-pathname value "VL-FILE-SIZE"))))
    (%write-out-open-files)
    (cond
      ;; The empty name: nil on AutoCAD 2022, BricsCAD V25 and V26
      ;; (probe-logfile), not the current directory's 0.
      ((null resolved) nil)
      ((uiop:directory-exists-p resolved)
       0)
      ((not (present-file resolved))
       nil)
      (t
       (handler-case
           (with-open-file (stream resolved
                                   :direction :input
                                   :element-type '(unsigned-byte 8))
             (file-length stream))
         (file-error ()
           nil))))))

;;; VL-FILE-SYSTIME day-of-week: only SUNDAY actually diverges.
;;;
;;; Both vendors' reference pages say "Monday is day 1 of day of week,
;;; Tuesday is day 2, and so on" -- and stop there. Neither states what
;;; Sunday is, and not one documented example falls on a Sunday:
;;; Autodesk's is 1998-04-08 (a Wednesday) = 3, the Bricsys page's is
;;; 2019-10-24 (a Thursday) = 4, progeCAD's is 2011-02-25 (a Friday)
;;; = 5. Monday through Saturday are therefore 1..6 on every engine,
;;; and the two runtimes merely complete the documented silence
;;; differently -- probed 2026-08-09, a Sunday:
;;;
;;;   AutoCAD 2022 runtime    Sunday = 0   (C struct tm / POSIX tm_wday)
;;;   BricsCAD V25/V26        Sunday = 7   (ISO-8601 numbering)
;;;
;;; So neither vendor contradicts its own documentation; they resolve a
;;; gap in it, and the divergence is exactly one value wide. clautolisp
;;; keeps the POSIX completion (pjb, 2026-08-09) -- which is also what
;;; AutoCAD's runtime does -- while the bricscad-* dialects reproduce
;;; Sunday=7. See autolisp-spec "Function Entry: VL-FILE-SYSTIME".

(defun %day-of-week-sunday-value (dialect-name)
  "The number DIALECT-NAME's engine uses for Sunday (see the note above)."
  (case (and dialect-name
             (ignore-errors
              (clautolisp.autolisp-reader:autolisp-dialect-template-name dialect-name)))
    ((:bricscad-v26) 7)
    (t 0)))

(defun autolisp-day-of-week (common-lisp-day-of-week &optional dialect-name)
  "Map CL's Monday=0..Sunday=6 onto AutoLISP's day-of-week numbering.

Monday..Saturday are 1..6 in every dialect; only Sunday is dialect
dependent, because only Sunday is left unspecified by the vendor
documentation."
  (let ((iso-day-of-week (1+ common-lisp-day-of-week))) ; Monday=1 .. Sunday=7
    (if (= iso-day-of-week 7)
        (%day-of-week-sunday-value dialect-name)
        iso-day-of-week)))

(defun %file-write-date-milliseconds (pathname)
  "The sub-second part of PATHNAME's modification time, in milliseconds.

A narrow seam for a platform capability Common Lisp does not expose:
CL:FILE-WRITE-DATE is defined in whole seconds, while the filesystems
underneath (APFS, ext4, NTFS, ...) do keep a finer timestamp. Until an
implementation-specific stat is wired in here this reports 0, which the
vendors' own reference examples also show -- the Bricsys page's sample
return ends in 0 -- and which is what pjb licensed for the shape fix.

BricsCAD V25 / V27 always give 0; AutoCAD 2022 gives the real milliseconds of
the file's time (probe-marked-questions.lsp, 2026-12-25), which the Lisp
systems do not tell us: 0 there too."
  (declare (ignore pathname))
  0)

(defun builtin-vl-file-systime (filename)
  ;; Eight elements, not the seven both vendors' pages *state*: every
  ;; probed engine returns a trailing milliseconds field, and the Bricsys
  ;; page's own example (2019 10 4 24 4 1 10 0) shows eight values under
  ;; a seven-element format line. The docs are internally inconsistent;
  ;; the engines agree with each other, so the engines win.
  (let* ((value (autolisp-string-value
                 (require-string filename "VL-FILE-SYSTIME")))
         ;; a folder has none, nor has the empty name (probe-file-functions.lsp, 2026-12-30)
         (resolved (and (string/= value "") (not (%pattern-name-p value))
                        (resolve-open-pathname value "VL-FILE-SYSTIME")))
         (write-date (and resolved
                          (not (uiop:directory-exists-p resolved))
                          (ignore-errors (file-write-date resolved))))
         (dialect-name (ignore-errors
                        (clautolisp.autolisp-reader:autolisp-dialect-template-name
                         (current-evaluation-dialect)))))
    (if write-date
        (multiple-value-bind (second minute hour day month year day-of-week)
            (decode-universal-time write-date)
          (list year month (autolisp-day-of-week day-of-week dialect-name) day
                hour minute second
                (%file-write-date-milliseconds resolved)))
        nil)))

(defun copy-stream-contents (input output)
  (let ((buffer (make-array 4096 :element-type '(unsigned-byte 8)))
        (total 0))
    (loop
      for count = (read-sequence buffer input)
      until (zerop count)
      do (write-sequence buffer output :end count)
         (incf total count))
    total))

(defun builtin-vl-file-copy (source-filename destination-filename &optional append)
  (when (and (typep source-filename 'autolisp-string) (typep destination-filename 'autolisp-string)
             (or (%pattern-name-p (autolisp-string-value source-filename))
                 (%pattern-name-p (autolisp-string-value destination-filename))))
    (return-from builtin-vl-file-copy nil))
  (%write-out-open-files)
  (let* ((source-value (autolisp-string-value
                        (require-string source-filename "VL-FILE-COPY")))
         (destination-value (autolisp-string-value
                             (require-string destination-filename "VL-FILE-COPY")))
         (source-path (resolve-open-pathname source-value "VL-FILE-COPY"))
         ;; Destination as written, for the same reason as VL-FILE-RENAME.
         (destination-path (resolve-open-pathname destination-value
                                                  "VL-FILE-COPY"
                                                  :as-written)))
    (cond
      ((or (uiop:directory-exists-p source-path)
           (not (present-file source-path)))
       nil)
      ((or (uiop:directory-exists-p destination-path) (not (%folder-there-p destination-path)))
       nil)
      ((and (null append) (present-file destination-path))
       nil)
      ((and append (string= (namestring source-path) (namestring destination-path))
            (progn (%divergence "file-answer" "VL-FILE-COPY" "a file to append to itself" "it is doubled" "nil")
                   (%bricscad-product-p)))
       nil)
      (t
       (handler-case
           (with-open-file (input source-path
                                  :direction :input
                                  :element-type '(unsigned-byte 8))
             (with-open-file (output destination-path
                                     :direction :output
                                     :element-type '(unsigned-byte 8)
                                     :if-exists (if append :append :error)
                                     :if-does-not-exist :create)
               (copy-stream-contents input output)))
         (file-error ()
           nil))))))

(defun normalize-mktemp-extension (extension)
  (cond
    ((null extension)
     "")
    ((zerop (length extension))
     "")
    ((char= #\. (char extension 0))
     extension)
    (t
     (concatenate 'string "." extension))))

(defun unique-temp-pathname (directory pattern extension)
  "A name that no file has. A new random state each time: the clock gives the same name to two processes, and to two calls before the
first file is made."
  (loop
    with state = (make-random-state t)
    for suffix = (format nil "~36R" (random (expt 36 8) state))
    for leaf = (format nil "~A~A~A" pattern suffix extension)
    for candidate = (merge-pathnames leaf directory)
    unless (present-file candidate)
      do (return candidate)))

(defun default-mktemp-directory ()
  (namestring (uiop:temporary-directory)))

(defun builtin-vl-filename-mktemp (&optional pattern directory extension)
  (let* ((pattern-value (if pattern
                            (autolisp-string-value
                             (require-string pattern "VL-FILENAME-MKTEMP"))
                            "tmp"))
         (directory-value (if directory
                              (autolisp-string-value
                               (require-string directory "VL-FILENAME-MKTEMP"))
                              (default-mktemp-directory)))
         (extension-value (if extension
                              (autolisp-string-value
                               (require-string extension "VL-FILENAME-MKTEMP"))
                              ""))
         (resolved-directory (resolve-directory-pathname directory-value
                                                        "VL-FILENAME-MKTEMP"))
         (candidate (unique-temp-pathname resolved-directory
                                          pattern-value
                                          (normalize-mktemp-extension
                                           extension-value))))
    (make-autolisp-string (namestring candidate))))

(defun %make-folders (directoryname operator &optional deep-p)
  "Make the folder DIRECTORYNAME, a text, and when DEEP-P those that shall hold it: T, or nil when it exists or cannot be
made."
  (let* ((value (autolisp-string-value (require-string directoryname operator)))
         (resolved (if (or (string= value "") (%pattern-name-p value))
                       (return-from %make-folders nil)
                       (resolve-directory-pathname value operator :as-written))))
    (if (or (uiop:directory-exists-p resolved)
            (not (or deep-p (uiop:directory-exists-p (uiop:pathname-parent-directory-pathname resolved)))))
        nil
        (handler-case
            (progn
              (ensure-directories-exist resolved)
              (if (uiop:directory-exists-p resolved)
                  (autolisp-true)
                  nil))
          (file-error ()
            nil)))))

(defun builtin-vl-mkdir (directoryname)
  "One folder at a time: nil when the one that shall hold it is missing (probe-file-functions.lsp, 2026-12-30)."
  (%make-folders directoryname "VL-MKDIR"))

(defun builtin-close (file)
  (close-autolisp-file (require-file file "CLOSE")))

(defun %read-string-leading-comment-kind (text)
  "NIL, :line, or :block: which kind of comment (if any) is the FIRST
non-blank content TEXT's own tokenizer would see -- i.e. what READ is
about to meet before any real object. Used only to drive READ's
per-dialect comment-handling policy below (issue
read-string-does-not-skip-comments); it does not change how TEXT is
actually parsed when no leading comment is found, or when the policy
below says to skip it and read on. Defensive: any tokenizer error here
is swallowed (returns NIL, meaning \"proceed as usual\") -- a pre-check
must never be the reason a working READ call starts failing."
  (ignore-errors
   (let* ((result (clautolisp.autolisp-reader:tokenize-string
                   text :retain-comments-p t))
          (first-token (first (clautolisp.autolisp-reader:read-result-objects
                               result))))
     (when (and first-token
                (eq (clautolisp.autolisp-reader:token-kind first-token)
                    :comment))
       (let ((lexeme (clautolisp.autolisp-reader:token-lexeme first-token)))
         (if (and (>= (length lexeme) 2) (string= ";|" lexeme :end2 2))
             :block
             :line))))))

(defun %read-leading-comment-behavior ()
  "What READ does with a string whose first non-blank content is a comment:
:NIL (return NIL at once) under BricsCAD V25 and V26, :SKIP (skip it, return
the following object) in every other dialect: AutoCAD 2022 and BricsCAD V27
(27.1.05, 27.1.07) do, for both kinds of comment, and so does clautolisp's own
reader (issues/closed/read-string-does-not-skip-comments.issue)."
  (let ((dialect (ignore-errors (current-evaluation-dialect))))
    (if (and (%bricscad-product-p)
             (not (clautolisp.autolisp-reader:dialect-feature-for
                   dialect :read-skips-leading-comment)))
        :nil
        :skip)))

(defun emit-read-leading-comment-warning (comment-kind behavior)
  "Report `[read-leading-comment]': READ was given a string whose first
non-blank content is a `;' (COMMENT-KIND :LINE) or `;| ... |;' (:BLOCK)
comment. BEHAVIOR is what this call does (:NIL or :SKIP). The vendor matrix is
in issues/closed/read-string-does-not-skip-comments.issue."
  (clautolisp.autolisp-runtime:report-dialect-warning
   "read-leading-comment"
   (list (if (eq comment-kind :block) "block" "line")
         (if (eq behavior :nil) "returns NIL" "skips the comment")
         (clautolisp.autolisp-runtime:current-evaluation-dialect-name))
   :operator "READ"))

(defun %builtin-read-parse (text)
  (handler-case
      (handler-bind ((clautolisp.autolisp-reader:unicode-escape-in-string-literal
                       (lambda (condition) (clautolisp.autolisp-runtime:emit-unicode-escape-in-string-warning condition "READ"))))
        (autolisp-read-from-string text :extended-string-escapes-p (%bricscad-printer-p)))
    (autolisp-runtime-error (condition)
      (error 'autolisp-runtime-error
             :code :invalid-read-syntax
             :message (format nil "READ failed to parse input: ~A" condition)
             :details (list :builtin "READ"
                            :condition condition)
             :call-stack (current-autolisp-call-stack)))
    (error (condition)
      (error 'autolisp-runtime-error
             :code :invalid-read-syntax
             :message (if (typep condition 'clautolisp.autolisp-reader:syntax-error)
                          (%syntax-error-message "READ" condition)
                          (format nil "READ failed to parse input: ~A" condition))
             :details (list :builtin "READ"
                            :condition condition)
             :call-stack (current-autolisp-call-stack)))))

(defun builtin-read (&optional (string nil string-p))
  ;; (read) is nil on both products
  (unless string-p (return-from builtin-read nil))
  (let* ((text (autolisp-string-value (require-string string "READ")))
         (comment-kind (%read-string-leading-comment-kind text))
         (behavior (if comment-kind (%read-leading-comment-behavior) :skip)))
    (when comment-kind
      (emit-read-leading-comment-warning comment-kind behavior))
    (if (eq behavior :nil)
        nil
        (%builtin-read-parse text))))

(defun %text-character (stream mode)
  "The next character of the text file STREAM as the programs of Windows at LISPSYS 0 read it: Ctrl-Z ends the file, and on
AutoCAD (MODE :BYTE) a CR alone ends the line as well (probe-file-functions.lsp, 2026-12-30)."
  (unless (eql (peek-char nil stream nil nil) (code-char 26))
    (let ((character (read-char stream nil nil)))
      (if (and (eq mode :byte) (eql character #\Return)) #\Newline character))))

(defun %text-line (stream mode)
  "The next line of STREAM, as %TEXT-CHARACTER reads it, or nil. BricsCAD drops one CR before the end of the line."
  (let ((first (%text-character stream mode)))
    (when first
      (let ((line (with-output-to-string (out)
                    (loop for character = first then (%text-character stream mode)
                          while (and character (char/= character #\Newline))
                          do (write-char character out)))))
        (if (and (plusp (length line)) (char= #\Return (char line (1- (length line)))))
            (subseq line 0 (1- (length line)))
            line)))))

(defun %text-mode (file)
  "%CHARACTER-CODE-MODE when it changes how FILE is read."
  (and file (not (%binary-file-descriptor-p file)) (%character-code-mode)))

(defun builtin-read-line (&optional (file nil file-p))
  ;; AutoLISP `(read-line [file-desc])`: the file descriptor is
  ;; OPTIONAL — when omitted, input comes from the keyboard buffer
  ;; (here *standard-input*), mirroring `read-char`. Documented to set
  ;; ERRNO on failure. EOF is the canonical failure path; we use 8
  ;; ("End of entity file") which is the nearest documented value in
  ;; the enumerated set. An explicit nil is no file on AutoCAD 2022 and
  ;; BricsCAD V25 / V26: an error, not the keyboard (catalogue case 447).
  (let ((stream (if file-p
                    (require-open-file-stream file "READ-LINE")
                    *standard-input*)))
    (let ((line (if (%text-mode file) (%text-line stream (%text-mode file)) (read-line stream nil nil))))
      ;; An "rb" descriptor reads the bytes as they are: BricsCAD's
      ;; READ-LINE still ends the line at CR LF (probe-vle-more.lsp).
      (when (and line file (%binary-file-descriptor-p file)
                 (plusp (length line))
                 (char= (char line (1- (length line))) #\Return))
        (setf line (subseq line 0 (1- (length line)))))
      ;; BricsCAD on Windows ends the line it returns at its first CR.
      ;; Not at LISPSYS 0 (probe-file-functions.lsp).
      (let ((cr (and line file (position #\Return line))))
        (when (and cr
                   (not (%text-mode file))
                   (ignore-errors
                    (clautolisp.autolisp-reader:dialect-feature-for
                     (current-evaluation-dialect) :read-line-ends-at-cr)))
          (setf line (subseq line 0 cr))))
      (if line
          (errno-and-return (%kept-success-errno) (make-autolisp-string line))
          (errno-and-return 8 nil)))))

(defun builtin-read-char (&optional (file nil file-p))
  ;; An explicit nil is an error, as for READ-LINE (catalogue case 448).
  (if file-p
      (let ((stream (require-open-file-stream file "READ-CHAR")))
        (let ((character (if (%text-mode file)
                             (%text-character stream (%text-mode file))
                             (read-char stream nil nil))))
          (if character
              (%character->code character (%character-code-mode))
              nil)))
      (let ((character (read-char *standard-input* nil nil)))
        (if character
            (%character->code character (%character-code-mode))
            nil))))

;;; --- BricsCAD binary file I/O: VLE-READ-* / VLE-WRITE-* -------------------
;;;
;;; deferred-bricscad-predefined-operators-missing. BricsCAD (V25 and later)
;;; reads and writes binary files through a family of VLE-READ-<type>[-BE] /
;;; VLE-WRITE-<type>[-BE] functions on a descriptor OPEN gave; the types are
;;; int8 uint8 int16 uint16 int32 uint32 int64 uint64 float double, little
;;; endian unless -BE, plus VLE-READ-STRING / VLE-WRITE-STRING. Measured on
;;; BricsCAD V27.1.07 Windows (probes/sources/probe-vle-more.lsp, 2026-12-10):
;;;
;;;   - a write returns its value argument, WRAPPED into the field without
;;;     error ((vle-write-int8 f 300) writes #x2C and returns 300; a negative
;;;     value to an unsigned writer writes its two's complement);
;;;   - the integer writers of 8 and 16 bits refuse a real, those of 32 and 64
;;;     take it (V25, probe-binary-files.lsp); the float writers take an integer;
;;;   - (vle-write-string f s n): n <= 0 writes S and a NUL; 0 < n <= (strlen
;;;     s) writes the first n characters and no NUL; n > (strlen s) is an
;;;     error;
;;;   - (vle-read-string f n): n <= 0 reads up to and past a NUL; n > 0 reads n
;;;     bytes and the string stops at the first NUL among them;
;;;   - at end of file the numeric readers answer NIL and VLE-READ-STRING "";
;;;   - a descriptor is BIVALENT: binary reads work on an "r" descriptor, and
;;;     READ-LINE on an "rb" one (CR LF ends the line).
;;;
;;; clautolisp opens "rb" / "wb" / "ab" as an ISO-8859-1 character stream, so
;;; one character is one byte both ways and the text functions keep working on
;;; a binary descriptor. On a TEXT descriptor the binary functions see the
;;; decoded characters, which are the file's bytes only for ASCII content.

(defun %binary-open-mode-p (mode-string)
  "True when MODE-STRING (the OPEN mode, any ,ccs= suffix removed) is one of
BricsCAD's binary modes \"rb\" \"wb\" \"ab\" (either case)."
  (and (= (length mode-string) 2)
       (member (char-downcase (char mode-string 0)) '(#\r #\w #\a))
       (char-equal (char mode-string 1) #\b)))

(defun %binary-file-descriptor-p (file)
  (let ((mode (clautolisp.autolisp-runtime:autolisp-file-mode file)))
    (and (stringp mode)
         (%binary-open-mode-p (%split-bricscad-mode-suffix mode)))))

(defun %binary-stream (file operator-name)
  "The open host stream of FILE; a closed descriptor or a non-file is a bad
argument, as on BricsCAD (`expected FILE')."
  (require-open-file-stream file operator-name))

(defun %read-octets (stream count)
  "COUNT bytes from STREAM as a list of integers, or NIL when the file ends
first."
  (loop repeat count
        for character = (read-char stream nil nil)
        unless character do (return-from %read-octets nil)
        collect (logand (char-code character) #xFF)))

(defun %write-octets (stream octets)
  (dolist (octet octets)
    (write-char (code-char octet) stream)))

(defun %octets->unsigned (octets big-endian-p)
  (let ((value 0))
    (dolist (octet (if big-endian-p octets (reverse octets)) value)
      (setf value (logior (ash value 8) octet)))))

(defun %unsigned->octets (value size big-endian-p)
  (let ((octets (loop for i below size
                      collect (ldb (byte 8 (* 8 i)) value))))
    (if big-endian-p (nreverse octets) octets)))

(defun %signed-of-width (value bits)
  (let ((v (ldb (byte bits 0) value)))
    (if (logbitp (1- bits) v) (- v (ash 1 bits)) v)))

(defun %odd-ieee-bits (x format)
  "The IEEE 754 bit pattern of X as FORMAT if X is an infinity or a NaN, or too great for FORMAT: then an infinity, as on
BricsCAD V25 (probe-binary-files.lsp, 2026-12-29). NIL for another X."
  (let ((infinity (if (eq format :single) #x7F800000 #x7FF0000000000000))
        (sign (if (eq format :single) (ash 1 31) (ash 1 63)))
        (quiet (if (eq format :single) (ash 1 22) (ash 1 51))))
    (cond ((not (floatp x)) nil)
          ((clautolisp.autolisp-reader:autolisp-nan-p x)
           (logior infinity quiet (if (clautolisp.autolisp-reader:autolisp-nan-negative-p x) sign 0)))
          ((clautolisp.autolisp-reader:autolisp-infinity-p x) (logior infinity (if (plusp x) 0 sign)))
          ;; half a last place beyond the greatest single float
          ((and (eq format :single) (>= (abs (rational x)) (- (expt 2 128) (expt 2 103)))) (logior infinity (if (plusp x) 0 sign))))))

(defun %ieee-bits (x format)
  "The IEEE 754 bit pattern of the real X as FORMAT (:single / :double)."
  (or (%odd-ieee-bits x format) (%finite-ieee-bits x format)))

(defun %finite-ieee-bits (x format)
  (multiple-value-bind (mantissa-bits bias)
      (ecase format (:single (values 23 127)) (:double (values 52 1023)))
    (let* ((x (if (eq format :single)
                  (coerce x 'single-float)
                  (coerce x 'double-float)))
           (sign (if (minusp (float-sign x)) 1 0))
           (exponent-bits (if (eq format :single) 8 11))
           (sign-shift (+ mantissa-bits exponent-bits)))
      (if (zerop x)
          (ash sign sign-shift)
          (multiple-value-bind (mantissa exponent) (integer-decode-float x)
            (if (< mantissa (ash 1 mantissa-bits))
                ;; subnormal: biased exponent 0
                (logior (ash sign sign-shift) mantissa)
                (logior (ash sign sign-shift)
                        (ash (+ exponent mantissa-bits bias) mantissa-bits)
                        (- mantissa (ash 1 mantissa-bits)))))))))

(defun %ieee-value (bits format)
  "The double-float an IEEE 754 FORMAT bit pattern stands for, an infinity or a NaN included."
  (multiple-value-bind (mantissa-bits exponent-bits bias)
      (ecase format (:single (values 23 8 127)) (:double (values 52 11 1023)))
    (let* ((fraction (ldb (byte mantissa-bits 0) bits))
           (exponent (ldb (byte exponent-bits mantissa-bits) bits))
           (negative (logbitp (+ mantissa-bits exponent-bits) bits)))
      (flet ((signed (magnitude) (if negative (- magnitude) magnitude)))
        (cond
          ((< exponent (1- (ash 1 exponent-bits)))
           (signed (if (zerop exponent)
                       (scale-float (coerce fraction 'double-float) (- 1 bias mantissa-bits))
                       (scale-float (coerce (+ fraction (ash 1 mantissa-bits)) 'double-float) (- exponent bias mantissa-bits)))))
          ((zerop fraction) (clautolisp.autolisp-reader:autolisp-infinity negative))
          (t (clautolisp.autolisp-reader:autolisp-nan (not negative))))))))

(defun %vle-read-binary (file type big-endian-p operator-name)
  (let* ((stream (%binary-stream file operator-name))
         (size (ecase type
                 ((:int8 :uint8) 1) ((:int16 :uint16) 2)
                 ((:int32 :uint32 :float) 4) ((:int64 :uint64 :double) 8)))
         (octets (%read-octets stream size)))
    (when octets
      (let ((raw (%octets->unsigned octets big-endian-p)))
        (ecase type
          ((:uint8 :uint16 :uint32) raw)
          ;; AutoLISP integers stop at 64 signed bits: an uint64 above
          ;; INT64_MAX comes back wrapped (SPEC-UNCERTAIN: not measured).
          (:uint64 (%signed-of-width raw 64))
          (:int8 (%signed-of-width raw 8))
          (:int16 (%signed-of-width raw 16))
          (:int32 (%signed-of-width raw 32))
          (:int64 (%signed-of-width raw 64))
          (:float (%ieee-value raw :single))
          (:double (%ieee-value raw :double)))))))

(defun %integer-to-write (value size operator-name)
  "VALUE for a field of SIZE bytes, 4 or 8. A real loses its fraction, and one beyond the signed integers of that size is
written as the least of them, as on BricsCAD V25 (probe-binary-files.lsp)."
  (cond ((not (floatp value)) (require-int32 value operator-name))
        ((or (clautolisp.autolisp-reader:autolisp-nan-p value) (clautolisp.autolisp-reader:autolisp-infinity-p value)
             (not (< (- (1+ (expt 2 (1- (* 8 size))))) (rational value) (expt 2 (1- (* 8 size))))))
         (- (expt 2 (1- (* 8 size)))))
        (t (values (truncate value)))))

(defun %vle-write-binary (file value type big-endian-p operator-name)
  (let ((stream (%binary-stream file operator-name)))
    (multiple-value-bind (bits size)
        (ecase type
          ((:int8 :uint8)   (values (require-int32 value operator-name) 1))
          ((:int16 :uint16) (values (require-int32 value operator-name) 2))
          ((:int32 :uint32) (values (%integer-to-write value 4 operator-name) 4))
          ((:int64 :uint64) (values (%integer-to-write value 8 operator-name) 8))
          (:float  (values (%ieee-bits (require-number value operator-name) :single) 4))
          (:double (values (%ieee-bits (require-number value operator-name) :double) 8)))
      (%write-octets stream (%unsigned->octets (ldb (byte (* 8 size) 0) bits)
                                               size big-endian-p))
      value)))

(defmacro define-vle-binary-io (type)
  (let ((le-read  (intern (format nil "BUILTIN-VLE-READ-~A" type)))
        (be-read  (intern (format nil "BUILTIN-VLE-READ-~A-BE" type)))
        (le-write (intern (format nil "BUILTIN-VLE-WRITE-~A" type)))
        (be-write (intern (format nil "BUILTIN-VLE-WRITE-~A-BE" type)))
        (key (intern (string type) :keyword)))
    `(progn
       (defun ,le-read (file)
         (%vle-read-binary file ,key nil ,(format nil "VLE-READ-~A" type)))
       (defun ,be-read (file)
         (%vle-read-binary file ,key t ,(format nil "VLE-READ-~A-BE" type)))
       (defun ,le-write (file value)
         (%vle-write-binary file value ,key nil ,(format nil "VLE-WRITE-~A" type)))
       (defun ,be-write (file value)
         (%vle-write-binary file value ,key t ,(format nil "VLE-WRITE-~A-BE" type))))))

(define-vle-binary-io "INT8")
(define-vle-binary-io "UINT8")
(define-vle-binary-io "INT16")
(define-vle-binary-io "UINT16")
(define-vle-binary-io "INT32")
(define-vle-binary-io "UINT32")
(define-vle-binary-io "INT64")
(define-vle-binary-io "UINT64")
(define-vle-binary-io "FLOAT")
(define-vle-binary-io "DOUBLE")

(defparameter *vle-binary-io-types*
  '("INT8" "UINT8" "INT16" "UINT16" "INT32" "UINT32" "INT64" "UINT64"
    "FLOAT" "DOUBLE"))

(defun %nuls-in-strings-p ()
  "Whether VLE-READ-STRING with a count keeps the NUL characters: on BricsCAD V25 (probe-binary-files.lsp); on V27 the string
stops at the first (probe-vle-more.lsp). V26 is not measured."
  (and (%bricscad-product-p)
       (< (or (ignore-errors (clautolisp.autolisp-reader:autolisp-dialect-version (current-evaluation-dialect))) 27) 26)))

(defun builtin-vle-read-string (file count)
  "(vle-read-string file n): N <= 0 reads up to and past a NUL; N > 0 reads N
bytes, the string stopping at the first NUL among them, but for BricsCAD V25.
At end of file, \"\"."
  (let ((stream (%binary-stream file "VLE-READ-STRING"))
        (n (require-int32 count "VLE-READ-STRING"))
        (nuls (%nuls-in-strings-p)))
    (make-autolisp-string
     (with-output-to-string (out)
       (if (plusp n)
           (let ((ended nil))
             (loop repeat n
                   for character = (read-char stream nil nil)
                   while character
                   do (cond (ended)
                            ((and (not nuls) (char= character (code-char 0))) (setf ended t))
                            (t (write-char character out)))))
           (loop for character = (read-char stream nil nil)
                 while (and character (char/= character (code-char 0)))
                 do (write-char character out)))))))

(defun builtin-vle-write-string (file string count)
  "(vle-write-string file s n): N <= 0 writes S and a NUL; 0 < N <= (strlen
S) writes S's first N characters; a longer N is an error. Returns S."
  (let* ((stream (%binary-stream file "VLE-WRITE-STRING"))
         (text (autolisp-string-value (require-string string "VLE-WRITE-STRING")))
         (n (require-int32 count "VLE-WRITE-STRING")))
    (when (> n (length text))
      (signal-builtin-argument-error
       :invalid-string-argument "VLE-WRITE-STRING"
       "VLE-WRITE-STRING cannot write ~D characters of the ~D-character string ~S."
       n (length text) text))
    (let ((out (%encodable-output-text (if (plusp n) (subseq text 0 n) text)
                                       stream "VLE-WRITE-STRING" file)))
      (write-string out stream)
      (unless (plusp n) (write-char (code-char 0) stream)))
    string))

;;; --- the encoding replacement (encoding-replacement-character-option) ---
;;;
;;; A character the target encoding cannot hold used to reach the host stream,
;;; where SBCL signalled (the run aborted unless caught) and CCL substituted a
;;; character of its own. Now every write builtin hands its text through
;;; %ENCODABLE-OUTPUT-TEXT first: it finds the encoding(s) the destination
;;; writes in, and when a character does not fit applies the replacement
;;; policy (RESOLVE-ENCODING-REPLACEMENT is the runtime's: option, global,
;;; dialect default). :ERROR signals an ordinary AutoLISP error BEFORE
;;; anything is written -- no half line, no host condition.
;;;
;;; A file OPEN was given an explicit external format carrying its own
;;; :REPLACEMENT -- (open f "w" "(:cp1252 :replacement #\?)") -- is left to
;;; that designator, which keeps its precedence.

(defun %external-format-carries-replacement-p (external-format)
  (and (consp external-format)
       (let ((tail (rest external-format)))
         ;; Our convention is a plist tail (BASE :replacement X ...). ECL's
         ;; STREAM-EXTERNAL-FORMAT instead hands back (ENCODING EOL), e.g.
         ;; (:UTF-8 :LF) -- an odd-length tail GETF errors on under ECL. Only
         ;; read :replacement from a well-formed (even-length) plist tail.
         (and (evenp (length tail))
              (not (null (getf tail :replacement)))))))

(defun %host-stream-external-format (stream)
  "The external format of the host character stream STREAM, normalised to a
keyword or a (KEYWORD . OPTIONS) list, or NIL."
  (let ((format (ignore-errors (stream-external-format stream))))
    #+ccl
    (when (and format (not (or (keywordp format) (consp format))))
      (setf format (ignore-errors
                    (ccl::external-format-character-encoding format))))
    (and (or (keywordp format) (consp format)) format)))

(defun %stream-external-formats (stream &optional (depth 0))
  "The external formats every character written to STREAM ends up encoded
in: through synonym, broadcast, two-way and echo streams to the file and fd
streams underneath. A string stream, or any stream we cannot see into,
contributes none -- there is nothing for us to check."
  (when (< depth 8)
    (typecase stream
      (synonym-stream
       (%stream-external-formats
        (ignore-errors (symbol-value (synonym-stream-symbol stream))) (1+ depth)))
      (broadcast-stream
       (loop for component in (broadcast-stream-streams stream)
             append (%stream-external-formats component (1+ depth))))
      ;; An echo stream is a two-way stream (SBCL) or answers the same
      ;; reader: the output side is what is written.
      (two-way-stream
       (%stream-external-formats (two-way-stream-output-stream stream) (1+ depth)))
      (string-stream nil)
      (clautolisp.autolisp-reader.internal::single-octet-output-stream
       (list (clautolisp.autolisp-reader.internal::single-octet-stream-encoding stream)))
      (clautolisp.autolisp-reader.internal:line-ending-stream
       (%stream-external-formats
        (clautolisp.autolisp-reader.internal:line-ending-stream-inner stream) (1+ depth)))
      (file-stream
       (let ((format (%host-stream-external-format stream)))
         (and format (list format))))
      (t
       #+sbcl
       (when (typep stream 'sb-sys:fd-stream)
         (let ((format (%host-stream-external-format stream)))
           (and format (list format))))
       #-sbcl
       (let ((format (and (ignore-errors (streamp stream))
                          (%host-stream-external-format stream))))
         (and format (list format)))))))

(defun %encoding-replacement-sysvar-value ()
  "The host's CLAUTOLISPENCODINGREPLACEMENTOUT system variable (a string), or NIL
when the host has none (--host nihil)."
  (let ((value (let ((clautolisp.autolisp-runtime:*internal-sysvar-read* t))
                 (ignore-errors
                  (host-getvar (%sysvar-host (current-evaluation-host))
                               clautolisp.autolisp-runtime:+encoding-replacement-sysvar+)))))
    (cond ((typep value 'autolisp-string) (autolisp-string-value value))
          ((stringp value) value))))

(defun %encoding-replacement-in-sysvar-value ()
  "The host's CLAUTOLISPENCODINGREPLACEMENTIN system variable (a string), or
NIL when the host has none (--host nihil)."
  (let ((value (let ((clautolisp.autolisp-runtime:*internal-sysvar-read* t))
                 (ignore-errors
                  (host-getvar (%sysvar-host (current-evaluation-host))
                               clautolisp.autolisp-runtime:+encoding-replacement-in-sysvar+)))))
    (cond ((typep value 'autolisp-string) (autolisp-string-value value))
          ((stringp value) value))))

(setf clautolisp.autolisp-runtime:*encoding-replacement-in-sysvar-reader*
      '%encoding-replacement-in-sysvar-value)

(defun %first-unencodable-format (character formats)
  (find-if-not (lambda (format)
                 (clautolisp.autolisp-reader:character-encodable-p character format))
               formats))

(defun %operator-encoding-replacement (operator-name)
  "The replacement policy the dialect has for OPERATOR-NAME alone, or NIL."
  (let ((feature (cond ((member operator-name '("PRINC" "PRIN1" "PRINT") :test #'equal)
                        :print-encoding-replacement)
                       ((equal operator-name "WRITE-CHAR")
                        :write-char-encoding-replacement))))
    (and feature
         (%vendor-product)
         (ignore-errors
          (clautolisp.autolisp-reader:dialect-feature-for (current-evaluation-dialect)
                                                          feature)))))

(defun %encodable-output-text (text stream operator-name &optional file)
  "TEXT made writable to STREAM (FILE the AutoLISP file object when the
destination is one, else the terminal): TEXT itself when every character fits
the destination's encoding, else TEXT with each misfit replaced as the policy
says -- or an AutoLISP error when the policy is to signal."
  (let ((formats (if file
                     (let ((format (autolisp-file-external-format file)))
                       (cond ((null format) (%stream-external-formats stream))
                             ((%external-format-carries-replacement-p format) nil)
                             (t (list format))))
                     (remove-if #'%external-format-carries-replacement-p
                                (%stream-external-formats stream)))))
    (if (or (null formats)
            (every (lambda (character)
                     (null (%first-unencodable-format character formats)))
                   text))
        text
        (multiple-value-bind (policy source)
            (clautolisp.autolisp-runtime:resolve-encoding-replacement
             (if file :file :terminal)
             :sysvar-value (%encoding-replacement-sysvar-value))
          (when (eq source :dialect)
            (setf policy (or (%operator-encoding-replacement operator-name) policy)))
          (with-output-to-string (out)
            (loop for character across text
                  for misfit = (%first-unencodable-format character formats)
                  do (if (null misfit)
                         (write-char character out)
                         (let ((replacement
                                 (and (not (eq policy :error))
                                      (clautolisp.autolisp-reader:encoding-replacement-text
                                       character misfit policy))))
                           (when (and replacement
                                      (%first-unencodable-format-in-string replacement formats))
                             (setf replacement nil))
                           (unless replacement
                             (%signal-unencodable-character operator-name character misfit policy))
                           (clautolisp.autolisp-runtime:emit-encoding-replacement-warning
                            operator-name character
                            (clautolisp.autolisp-reader:external-format-base misfit)
                            replacement)
                           (write-string replacement out)))))))))

(defun %first-unencodable-format-in-string (string formats)
  (some (lambda (character) (%first-unencodable-format character formats)) string))

(defun %signal-unencodable-character (operator-name character format policy)
  (signal-builtin-host-error
   :unencodable-character
   operator-name
   "~A: the character U+~4,'0X cannot be encoded in ~A~:[~;, nor its replacement ~S~]."
   operator-name (char-code character)
   (string-upcase (princ-to-string (clautolisp.autolisp-reader:external-format-base format)))
   (not (eq policy :error))
   (and (not (eq policy :error))
        (clautolisp.autolisp-runtime:encoding-replacement-policy-name policy))))

(defun %write-output-text (text stream operator-name file)
  "WRITE-STRING TEXT to STREAM after the encoding replacement."
  (write-string (%encodable-output-text text stream operator-name file) stream))

;;; A LF after a CR in a Windows text file. Measured 2026-12-22
;;; (probe-catalogue-gaps-2.lsp), sizes in octets:
;;;                                    AutoCAD 2022   BricsCAD V25 / V27
;;;   (princ "\r\n")                       2              2
;;;   (princ "\r") (princ "\n")            2              3
;;;   (write-char 13) (write-char 10)      3              3
;;;   (write-line "a\r")                   3              3
;;;   (write-line "a\r\nb")                6              7
;;; So WRITE-CHAR always writes CR LF for a LF; on AutoCAD the other printers
;;; complete any CR before, on BricsCAD only one of the same string, and
;;; WRITE-LINE only with the line end it adds.

(defun %cr-lf-token ()
  "The *CR-LF-OUTPUT-TOKEN* of one PRINC / PRIN1 / PRINT / WRITE-LINE call."
  (if (%bricscad-product-p) (list :call) t))

(defun %write-line-text (text stream)
  "WRITE-LINE's output: TEXT, then the line end."
  (let ((token (%cr-lf-token)))
    (if (eq token t)
        (let ((clautolisp.autolisp-reader.internal:*cr-lf-output-token* t))
          (write-line text stream))
        (let ((cr-last (and (plusp (length text))
                            (char= #\Return (char text (1- (length text)))))))
          (write-string (if cr-last (subseq text 0 (1- (length text))) text) stream)
          (let ((clautolisp.autolisp-reader.internal:*cr-lf-output-token* token))
            (when cr-last (write-char #\Return stream))
            (terpri stream))))))

(defun builtin-write-line (string &optional file)
  ;; Documented to set ERRNO on failure. Success path resets to 0.
  ;; We don't currently surface a write-error case here; the host
  ;; CL ~write-line~ either succeeds or signals, which the
  ;; wrap-builtin-function harness converts into a runtime error
  ;; before the user sees nil. A character the encoding cannot hold is
  ;; settled before (%ENCODABLE-OUTPUT-TEXT).
  (let ((value (autolisp-string-value (require-string string "WRITE-LINE"))))
    (if file
        (let ((stream (require-open-file-stream file "WRITE-LINE")))
          (%write-line-text (%encodable-output-text value stream "WRITE-LINE" file) stream)
          (errno-and-return (%kept-success-errno) string))
        (progn
          (write-line (%encodable-output-text value *standard-output* "WRITE-LINE")
                      *standard-output*)
          (errno-and-return (%kept-success-errno) string)))))

(defun builtin-write-char (char-code &optional file)
  ;; At LISPSYS 0 the low byte of the code is written and returned; AutoCAD does not write 0, though it does 256
  ;; (probe-file-functions.lsp, 2026-12-30).
  (let ((mode (%character-code-mode)))
    (when mode
      (when (and (eq mode :byte) (eql char-code 0) file)
        (require-open-file-stream file "WRITE-CHAR")
        (return-from builtin-write-char 0))
      (setf char-code (logand 255 (require-int32 char-code "WRITE-CHAR")))))
  (let ((character (int32->character char-code "WRITE-CHAR")))
    (if file
        (let ((stream (require-open-file-stream file "WRITE-CHAR")))
          (%write-output-text (string character) stream "WRITE-CHAR" file)
          char-code)
        (progn
          (%write-output-text (string character) *standard-output* "WRITE-CHAR" nil)
          char-code))))

;; --- atoi / atof (Phase-5 product-tested model) ----------------------
;;
;; Lex model derived from the BricsCAD V26 product test on 2026-04-26
;; (results captured in autolisp-spec/results/bricscad/macos/
;; 20260426T122808Z/results.sexp):
;;
;; * skip leading whitespace
;; * accept optional `+` or `-`
;; * parse the longest run of decimal digits (atoi) or
;;   `digits ('.' digits?)? (('e'|'E') [+-]? digits)?` (atof)
;; * a trailing non-numeric tail terminates parsing; the value of the
;;   prefix (or 0 / 0.0 if no digits matched) is returned.
;;
;; For atof we deliberately *omit* the C99 hex-float syntax accepted
;; by BricsCAD V26 (e.g. `(atof "0x1p4") -> 16.0`). This is the
;; conservative `clautolisp` choice spelled out in the autolisp-spec
;; entry for ATOF: portable AutoLISP code should not rely on hex-float
;; input. Locale sensitivity is also intentionally absent: the decimal
;; separator is `.` only.

(defun atoi-skip-whitespace (string start)
  (loop while (and (< start (length string))
                   (member (char string start)
                           '(#\Space #\Tab #\Newline #\Return #\Page)
                           :test #'char=))
        do (incf start))
  start)

(defun atoi-scan-sign (string start)
  (cond
    ((>= start (length string)) (values 1 start))
    ((char= (char string start) #\+) (values 1 (1+ start)))
    ((char= (char string start) #\-) (values -1 (1+ start)))
    (t (values 1 start))))

(defun atoi-scan-digits (string start)
  "Returns (values numeric-value end-index) or (values nil start) on no digits."
  (let ((value 0)
        (i start))
    (loop while (and (< i (length string))
                     (digit-char-p (char string i)))
          do (setf value (+ (* value 10) (digit-char-p (char string i))))
             (incf i))
    (if (= i start) (values nil start) (values value i))))

(defun parse-autolisp-integer (string)
  "Parse STRING per the AutoLISP `atoi` lex model. Returns an int32."
  (let* ((start (atoi-skip-whitespace string 0)))
    (multiple-value-bind (sign signed-start) (atoi-scan-sign string start)
      (multiple-value-bind (value end) (atoi-scan-digits string signed-start)
        (declare (ignore end))
        (if (null value)
            0
            (* sign value))))))

(defun parse-autolisp-real (string)
  "Parse STRING per the AutoLISP `atof` lex model. Returns a double-float."
  (let* ((start (atoi-skip-whitespace string 0)))
    (multiple-value-bind (sign signed-start) (atoi-scan-sign string start)
      (multiple-value-bind (int-value int-end)
          (atoi-scan-digits string signed-start)
        ;; Optional fractional part: `.` followed by zero-or-more digits.
        (let* ((have-int int-value)
               (cursor (or int-end signed-start))
               (frac-numerator 0)
               (frac-denom 1)
               (have-frac nil))
          (when (and (< cursor (length string))
                     (char= (char string cursor) #\.))
            (incf cursor)
            (multiple-value-bind (fv fe) (atoi-scan-digits string cursor)
              (when fv
                (setf frac-numerator fv
                      frac-denom (expt 10 (- fe cursor))
                      have-frac t
                      cursor fe))))
          ;; Optional exponent: (e|E) optional sign, digits.
          (let ((exponent 0))
            (when (and (< cursor (length string))
                       (or (char= (char string cursor) #\e)
                           (char= (char string cursor) #\E)))
              (let ((ec (1+ cursor)))
                (multiple-value-bind (esign esigned-start)
                    (atoi-scan-sign string ec)
                  (multiple-value-bind (ev ee)
                      (atoi-scan-digits string esigned-start)
                    (when ev
                      (setf exponent (* esign ev)
                            cursor ee))))))
            (let* ((int-part (or have-int 0)))
              (cond
                ((and (null have-int) (null have-frac))
                 0.0d0)
                (t
                 (let* ((mantissa
                          (+ (coerce int-part 'double-float)
                             (/ (coerce frac-numerator 'double-float)
                                (coerce frac-denom 'double-float))))
                        (signed-mantissa (* sign mantissa))
                        ;; (atof "1e999") is inf.0 on both products
                        ;; (catalogue case 60).
                        (scaled (cond ((zerop exponent) signed-mantissa)
                                      ((zerop mantissa) signed-mantissa)
                                      (t
                                       (handler-case
                                           (* signed-mantissa (expt 10.0d0 exponent))
                                         (floating-point-overflow ()
                                           (if (minusp exponent)
                                               (* sign 0.0d0)
                                               (clautolisp.autolisp-reader:autolisp-infinity
                                                (minusp sign)))))))))
                   scaled))))))))))

(defun builtin-atoi (string)
  ;; The digits saturate at the dialect's width, as C strtol / strtoll do:
  ;; BricsCAD (64-bit) measured (atoi "99999999999999999999") =
  ;; 9223372036854775807 (V25 / V26, probe-int64).
  ;; AutoCAD 2022 saturates at 2147483647, below zero at its opposite,
  ;; -2147483647 (probe-marked-questions.lsp, 2026-12-25).
  (let ((value (parse-autolisp-integer
                (autolisp-string-value (require-string string "ATOI")))))
    (if (= 64 (%integer-bits))
        (max +int64-min+ (min +int64-max+ value))
        (max (- 1 (ash 1 31)) (min (1- (ash 1 31)) value)))))

(defun %atof-hex-float (text)
  "The value of TEXT's leading C99 hexadecimal-floating constant, as C strtod
reads it -- optional white space, optional sign, 0x / 0X, hex digits with an
optional point, an optional binary exponent p[sign]digits -- or NIL when TEXT
does not start with one. ATOF is strtod on both AutoCAD and BricsCAD:
(atof \"0x1p4\") is 16.0 on both (probe numeric-edges, sunset campaign B1,
2026-10-24). Only ATOF takes this syntax, never the reader."
  (let* ((length (length text))
         ;; C isspace: space, and tab through carriage return (9-13).
         (i (or (position-if-not (lambda (c) (let ((code (char-code c)))
                                               (or (= code 32) (<= 9 code 13))))
                                 text)
                length))
         (sign 1))
    (when (and (< i length) (member (char text i) '(#\+ #\-)))
      (when (char= (char text i) #\-) (setf sign -1))
      (incf i))
    (unless (and (< (1+ i) length)
                 (char= (char text i) #\0)
                 (char-equal (char text (1+ i)) #\x))
      (return-from %atof-hex-float nil))
    (incf i 2)
    (let ((mantissa 0) (digits 0) (fraction-digits 0) (seen-point nil))
      (loop while (< i length)
            do (let* ((c (char text i))
                      (d (digit-char-p c 16)))
                 (cond (d (setf mantissa (+ (* 16 mantissa) d))
                          (incf digits)
                          (when seen-point (incf fraction-digits)))
                       ((and (char= c #\.) (not seen-point)) (setf seen-point t))
                       (t (loop-finish))))
               (incf i))
      ;; "0x" with no hex digit is not a hex constant: strtod reads the "0".
      (when (zerop digits)
        (return-from %atof-hex-float nil))
      (let ((exponent 0))
        (when (and (< i length) (char-equal (char text i) #\p))
          (let ((j (1+ i)) (exponent-sign 1) (value 0) (exponent-digits 0))
            (when (and (< j length) (member (char text j) '(#\+ #\-)))
              (when (char= (char text j) #\-) (setf exponent-sign -1))
              (incf j))
            (loop while (and (< j length) (digit-char-p (char text j)))
                  do (setf value (+ (* 10 value) (digit-char-p (char text j))))
                     (incf exponent-digits)
                     (incf j))
            ;; A "p" without digits is not an exponent: strtod stops before it.
            (when (plusp exponent-digits)
              (setf exponent (* exponent-sign value)))))
        (let ((value (* sign mantissa (expt 2 (- exponent (* 4 fraction-digits))))))
          (handler-case (float value 1d0)
            (floating-point-overflow () nil)
            (error () nil)))))))

(defun builtin-atof (string)
  (let ((text (autolisp-string-value (require-string string "ATOF"))))
    (or (%atof-hex-float text)
        (%atof-special-real text)
        (parse-autolisp-real text))))

(defun %atof-special-real (text)
  "The value of an inf / nan spelling at the start of TEXT, as the C runtime's
strtod reads it: (atof \"inf\") is inf.0, (atof \"nan\") nan.0, (atof
\"-nan(ind)\") -nan(ind).0 on BricsCAD V25 / V27; NIL for anything else."
  (let* ((start (atoi-skip-whitespace text 0))
         (sign-char (and (< start (length text)) (char text start)))
         (negative (eql sign-char #\-))
         (body-start (if (member sign-char '(#\- #\+)) (1+ start) start)))
    (flet ((prefix-p (word)
             (let ((end (+ body-start (length word))))
               (and (<= end (length text))
                    (string-equal word text :start2 body-start :end2 end)))))
      (cond ((prefix-p "inf")
             (clautolisp.autolisp-reader:autolisp-infinity negative))
            ((prefix-p "nan")
             (clautolisp.autolisp-reader:autolisp-nan (not negative)))
            (t nil)))))
;; --- end atoi / atof -------------------------------------------------

(defun escape-prin1-string (string)
  "STRING as PRIN1 writes it. Measured on AutoCAD 2022 and BricsCAD V25 /
V26 (probe reader-printer, sunset campaign B3, 2026-10-28): a control
character is escaped -- tab, newline, return and escape by name (\\t \\n \\r
\\e), the others in three octal digits (code 7 is \\007) -- and DEL (127) as
\\177 on AutoCAD, as itself on BricsCAD; READ gives the string back."
  (let ((escape-del-p (not (eq :bricscad
                               (ignore-errors
                                (clautolisp.autolisp-reader:autolisp-dialect-product
                                 (current-evaluation-dialect)))))))
    (with-output-to-string (out)
      (write-char #\" out)
      (loop for character across string
            for index from 0
            for code = (char-code character)
            do (case character
                 ;; the backslash of \U+XXXX is not doubled on AutoCAD
                 (#\\ (write-string (if (and (eq :autocad (%vendor-product))
                                            (clautolisp.autolisp-reader.internal:unicode-escape-at-p string index))
                                       "\\"
                                       "\\\\")
                                   out))
                 (#\" (write-string "\\\"" out))
                 (#\Tab (write-string "\\t" out))
                 (#\Newline (write-string "\\n" out))
                 (#\Return (write-string "\\r" out))
                 (t
                  (cond ((= code 27) (write-string "\\e" out))
                        ((or (< code 32) (and (= code 127) escape-del-p))
                         (format out "\\~3,'0O" code))
                        (t (write-char character out))))))
      (write-char #\" out))))

;;; How BricsCAD prints NIL and a tiny real (bricscad-print-nil-in-list-uppercase,
;;; bricscad-print-negative-zero-in-list; probes/sources/probe-print-nil-zero.lsp,
;;; BricsCAD V26 macOS, V25 and V27 (27.1.05 / 27.1.07) Windows, 2026-12-10):
;;;   - NIL is "NIL" inside a list or a dotted pair, at any depth, through every
;;;     printer, and "NIL" at top level when PRIN1 / PRINC / PRINT write it to a
;;;     stream; VL-PRIN1-TO-STRING / VL-PRINC-TO-STRING of a top-level nil give
;;;     "nil". AutoCAD writes "nil" everywhere: (nil T).
;;;   - a real of magnitude below 1e-13 is "0.0" inside a list or a dotted pair
;;;     -- (list (- 0.0)) is (0.0), (list 5e-14) is (0.0), (list 1e-13) is
;;;     (1e-13) -- and keeps its own spelling at top level: -0.0 is -0.0.
;;;     (- 0.0) is 0.0 on Windows only because its - yields +0.0 there
;;;     (BUILTIN--, feature :unary-minus-negates-zero).
;;; SPEC-UNCERTAIN: PRIN1 / PRINC / PRINT were measured into a file; the
;;;   terminal is taken to print the same.

(defun %bricscad-printer-p ()
  (eq :bricscad (ignore-errors
                 (clautolisp.autolisp-reader:autolisp-dialect-product
                  (current-evaluation-dialect)))))

(defun %bricscad-real-spelling (value in-list-p)
  "BricsCAD's spelling of VALUE when it is not the product's ordinary one,
else NIL (see above)."
  (and in-list-p
       (not (clautolisp.autolisp-reader:autolisp-nan-p value))
       (< (abs value) 1d-13)
       "0.0"))

(defun autolisp-value->string (object princp &optional in-list-p stream-p)
  "OBJECT as PRIN1 (PRINCP false) or PRINC writes it. IN-LIST-P: OBJECT is an
element (or the dotted tail) of a list being printed; STREAM-P: PRIN1 / PRINC
/ PRINT write it to a stream rather than VL-PRIN1-TO-STRING to a string."
  (cond
    ((null object)
     (if (and (or in-list-p stream-p) (%bricscad-printer-p)) "NIL" "nil"))
    ((integerp object)
     (format nil "~D" object))
    ((floatp object)
     ;; AutoLISP reals print without the CL double-float marker
     ;; ("3.14", not "3.14d0"; "1.0e20", not "1.0d20"). Delegate to the
     ;; runtime's single host-independent formatter — princ alone diverges
     ;; between SBCL ("1.0e20") and CCL ("1.0E+20"). See AUTOLISP-FORMAT-REAL.
     ;; spelt as the dialect's product prints it (AUTOLISP-PRINT-REAL).
     (or (and (%bricscad-printer-p) (%bricscad-real-spelling object in-list-p))
         (clautolisp.autolisp-runtime:autolisp-print-real object)))
    ((typep object 'autolisp-string)
     (if princp
         (autolisp-string-value object)
         (escape-prin1-string (autolisp-string-value object))))
    ((typep object 'autolisp-symbol)
     ;; VARIANT / SAFEARRAY print in lower case except under the BricsCAD
     ;; dialects (type-symbols-print-lowercase-on-autocad, measured).
     ;; A backslash in the name is written twice (probe-evaluation-2.lsp).
     (let ((name (clautolisp.autolisp-runtime:autolisp-symbol-print-name object)))
       (if (and (not princp) (find #\\ name))
           (with-output-to-string (out)
             (loop for c across name do (when (char= c #\\) (write-char c out)) (write-char c out)))
           name)))
    ((typep object 'autolisp-subr)
     (format nil "#<SUBR ~A>" (autolisp-subr-name object)))
    ((typep object 'autolisp-usubr)
     (format nil "#<USUBR ~A>" (autolisp-usubr-name object)))
    ((typep object 'autolisp-ename)
     (format nil "<Entity name: ~A>" (autolisp-ename-value object)))
    ((typep object 'autolisp-vla-object)
     (format nil "#<VLA-OBJECT ~A>" (autolisp-vla-object-value object)))
    ;; #<VLR-Command-Reactor> (AutoCAD 2022, PRIN1 and PRINC, 2026-12-18);
    ;; printing the struct recursed without end
    ((typep object 'reactor)
     (format nil "#<~A>" (reactor-type-name (reactor-kind object))))
    ((typep object 'autolisp-safearray)
     (let ((data (autolisp-safearray-value object)))
       (if (typep data 'safearray-data)
           (format nil "#<SAFEARRAY ~S ~S>"
                   (safearray-data-type-tag data)
                   (safearray-data-bounds data))
           (format nil "#<SAFEARRAY>"))))
    ((typep object 'autolisp-variant)
     (let ((pair (autolisp-variant-value object)))
       (if (consp pair)
           ;; the CADs' spelling, whatever the value: #<variant 8 abc>
           (format nil "#<variant ~D ~A>" (builtin-vlax-variant-type object)
                   (cond ((eq :array (car pair)) "...")
                         ((eq :empty (car pair)) "")
                         ((stringp (cdr pair)) (cdr pair))
                         (t (autolisp-value->string (cdr pair) t t))))
           (format nil "#<VARIANT>"))))
    ;; BricsCAD writes 'A and #'A (probe-quote-and-unicode.lsp)
    ((and (consp object) (consp (cdr object)) (null (cddr object))
          (typep (car object) 'autolisp-symbol)
          (member (autolisp-symbol-name (car object)) '("QUOTE" "FUNCTION") :test #'string=)
          (%bricscad-printer-p))
     (concatenate 'string
                  (if (string= "QUOTE" (autolisp-symbol-name (car object))) "'" "#'")
                  (autolisp-value->string (cadr object) princp t)))
    ((consp object)
     (with-output-to-string (out)
       (labels ((emit-tail (tail)
                  (cond
                    ((null tail)
                     nil)
                    ((consp tail)
                     (write-char #\Space out)
                     (write-string (autolisp-value->string (car tail) princp t) out)
                     (emit-tail (cdr tail)))
                    (t
                     (write-string " . " out)
                     (write-string (autolisp-value->string tail princp t) out)))))
         (write-char #\( out)
         (write-string (autolisp-value->string (car object) princp t) out)
         (emit-tail (cdr object))
         (write-char #\) out))))
    (t
     (with-output-to-string (out)
       (write object :stream out :escape (not princp))))))

(defun output-stream-for-file (file operator-name)
  (if file
      (require-open-file-stream file operator-name)
      *standard-output*))

(defun %write-autolisp-text (text file operator-name)
  "Write TEXT where FILE (an AutoLISP file object, or NIL for the terminal)
says, after the encoding replacement. The PRIN1 / PRINC / PRINT path."
  (let ((stream (output-stream-for-file file operator-name))
        (clautolisp.autolisp-reader.internal:*cr-lf-output-token* (%cr-lf-token)))
    (%write-output-text text stream operator-name (and file (require-file file operator-name)))
    stream))

(defun builtin-vl-prin1-to-string (object)
  (make-autolisp-string (autolisp-value->string object nil)))

(defun builtin-vl-princ-to-string (object)
  (make-autolisp-string (autolisp-value->string object t)))

(defun autolisp-void-symbol ()
  "The VOID (null) symbol: the empty-named symbol (PRINC), (PRIN1) and
\(PRINT) return with no argument -- the spec's \"void symbol value\" and the
reason a command function ends in (princ): the console echoes nothing
\(its name is empty), it is a SYM, and it is not nil. Returning nil made
the REPL print nil (princ-without-argument-returns-nil, 2026-10-03)."
  (intern-autolisp-symbol ""))

(defun %no-argument-printer-value (operator)
  "What PRINC / PRIN1 / PRINT return called with no argument. Measured
2026-10-04 (probes/sources/probe-printer.lsp): AutoCAD 2022 returns the void
symbol from all three (job 16921381038); BricsCAD V26 returns nil from PRINC
and PRINT and the STRING \"nil\" from PRIN1 (job 16921381039). The BricsCAD
dialects follow BricsCAD; every other dialect AutoCAD and the spec."
  (if (%bricscad-product-dialect-p)
      (if (eq operator :prin1) (make-autolisp-string "nil") nil)
      (autolisp-void-symbol)))

(defun %check-printer-file-argument (file file-p operator-name)
  "An explicit NIL FILE is documented by both vendors (output to the command
line) and rejected by AutoCAD 2022 (autocad-output-explicit-nil-file-rejected):
under the AutoCAD dialects reproduce that bad-argument error, elsewhere print
to the command line; warn as the dialect asks (`[printer-nil-file]')."
  (when (and file-p (null file)
             (eq :deviant (clautolisp.autolisp-runtime:printer-explicit-nil-file-action
                           operator-name)))
    (require-file file operator-name)))

(defun builtin-prin1 (&optional (object nil object-p) (file nil file-p))
  (unless object-p (return-from builtin-prin1 (%no-argument-printer-value :prin1)))
  (%check-printer-file-argument file file-p "PRIN1")
  (%write-autolisp-text (autolisp-value->string object nil nil t) file "PRIN1")
  object)

(defun builtin-princ (&optional (object nil object-p) (file nil file-p))
  (unless object-p (return-from builtin-princ (%no-argument-printer-value :princ)))
  (%check-printer-file-argument file file-p "PRINC")
  ;; (princ nil) writes "nil" like any other value: the old WHEN only kept
  ;; the no-argument call silent, which now returns above.
  (%write-autolisp-text (autolisp-value->string object t nil t) file "PRINC")
  object)

(defun builtin-print (&optional (object nil object-p) (file nil file-p))
  (unless object-p (return-from builtin-print (%no-argument-printer-value :print)))
  (%check-printer-file-argument file file-p "PRINT")
  ;; AutoLISP `print` is `prin1` with a leading newline AND a trailing
  ;; SPACE (not a trailing newline) — confirmed by the Phase-5 BricsCAD
  ;; V26 product test on 2026-04-26 (autolisp-spec/results/bricscad/
  ;; macos/20260426T122808Z/print-string.txt contains the literal nine
  ;; characters `\n"hello" `). Bricsys's per-symbol page documents the
  ;; framing as "adds a newline \n before expression and adds an extra
  ;; space afterwards".
  (let ((stream (output-stream-for-file file "PRINT"))
        (clautolisp.autolisp-reader.internal:*cr-lf-output-token* (%cr-lf-token)))
    (terpri stream)
    (%write-output-text (autolisp-value->string object nil nil t) stream "PRINT"
                        (and file (require-file file "PRINT")))
    (write-char #\Space stream))
  object)

(defun emit-terpri-file-extension-warning ()
  "Report `[terpri-file-extension]' for (terpri FILE): neither product's TERPRI
takes an argument."
  (clautolisp.autolisp-runtime:report-dialect-warning
   "terpri-file-extension"
   (list (clautolisp.autolisp-runtime:current-evaluation-dialect-name))
   :operator "TERPRI"))

(defun builtin-terpri (&optional (file nil file-supplied-p))
  ;; AutoLISP `terpri` prints a newline. AutoCAD 2026 and BricsCAD V26
  ;; both document it as ZERO-ARITY and command-line-only: AutoCAD says
  ;; "the terpri function is not used for file I/O" (use prin1/princ/
  ;; print), and `(terpri stream)` raises "too few / too many arguments
  ;; at [TERPRI]" in BricsCAD V26 (Phase-5 product test, 2026-04-26).
  ;;
  ;; clautolisp extends `terpri` with an OPTIONAL file handle as a
  ;; convenience (so Common-Lisp-shaped `(terpri f)` code works). The
  ;; extension is silent under --clautolisp / --lax; --autocad /
  ;; --bricscad report it and still write the newline; --strict signals.
  ;; Portable file newlines use `(princ "\n" f)`.
  (when file-supplied-p
    (emit-terpri-file-extension-warning))
  (terpri (output-stream-for-file (and file-supplied-p file) "TERPRI"))
  nil)

(defun builtin-prompt (string)
  (let ((value (autolisp-string-value (require-string string "PROMPT"))))
    (%write-output-text value *standard-output* "PROMPT" nil)
    nil))

(defun comparison-value (object operator-name)
  (cond
    ((numberp object)
     object)
    ((typep object 'autolisp-string)
     (autolisp-string-value object))
    (t
     (signal-builtin-argument-error
      :invalid-comparison-argument
      operator-name
      "~A expects numbers or strings, got ~S."
      operator-name
      object))))

(defun comparison-equal-p (a b)
  ;; AutoLISP `=` accepts arguments of any type, not just the
  ;; numeric/string pair documented in early references — production
  ;; code routinely uses it to compare symbols and lists. Numeric
  ;; pairs compare across int/real (autolisp-spec ch. 5, "Equality
  ;; Predicates"); strings compare by content; everything else must be
  ;; the same object: two entity names of one entity are EQ but not =, on
  ;; both products (probe-equality-of-objects.lsp).
  (cond
    ;; (= nan nan) is nil and (/= nan nan) T on BricsCAD V25 / V27.
    ((or (%nan-p a) (%nan-p b)) nil)
    ((eql a b) t)
    ((and (numberp a) (numberp b)) (= a b))
    ((and (typep a 'autolisp-string) (typep b 'autolisp-string))
     (string= (autolisp-string-value a) (autolisp-string-value b)))
    (t (%one-object-p a b "="))))

(defun builtin-= (&rest arguments)
  (unless arguments
    (signal-builtin-argument-error
     :wrong-number-of-arguments
     "="
     "= expects at least one argument."))
  (let ((first-arg (first arguments)))
    (if (every (lambda (argument)
                 (comparison-equal-p first-arg argument))
               (rest arguments))
        (autolisp-true)
        nil)))

(defun builtin-/= (&rest arguments)
  (unless arguments
    (signal-builtin-argument-error
     :wrong-number-of-arguments
     "/="
     "/= expects at least one argument."))
  ;; `/=` compares ADJACENT pairs, left to right, like < and the other
  ;; relational operators: (/= 1 2 1) is T on AutoCAD 2022 and BricsCAD
  ;; V25/V26 (comparison-operators-vendor-semantics.issue), because 1/2
  ;; and 2/1 both differ -- it is not "all arguments distinct".
  (loop for tail on arguments
        while (rest tail)
        when (comparison-equal-p (first tail) (second tail))
          do (return-from builtin-/= nil))
  (autolisp-true))

(defun require-number (object operator-name)
  (unless (numberp object)
    (signal-builtin-argument-error
     :invalid-number-argument
     operator-name
     "~A expects a number, got ~S."
     operator-name
     object))
  object)

;;; --- < <= > >= -----------------------------------------------------
;;;
;;; The vendor semantics, probed on AutoCAD 2022 and BricsCAD V25 / V26
;;; (autolisp-front-end/tests/scenarios/language/comparison-operators-
;;; probe.lsp; comparison-operators-vendor-semantics.issue), and adopted
;;; by the spec (ch.5, "The Comparison Operators"):
;;;
;;; - numbers order by value across int/real, strings by character code
;;;   (case-sensitive, a prefix first);
;;; - NIL is the SMALLEST value: below every number, string, symbol or
;;;   list, and equal to itself. So (< nil 1) and (> "a" nil) are T, and
;;;   the loop guard (<= 48 (car chars) 57) stops at the end of the list
;;;   because 48 <= nil is false;
;;; - any other pair of non-nil arguments -- a number against a string,
;;;   a symbol, a list, T -- is a type error naming the pair;
;;; - the pairs are compared LEFT TO RIGHT and the chain STOPS at its
;;;   first false pair, so a later incompatible pair is never reached;
;;; - no argument is an error; one argument is T, whatever it is.
;;;
;;; Where the vendors disagree (three probe rows), AutoCAD is normative:
;;;   (>= 'a nil)            AutoCAD T      BricsCAD error
;;;   (> nil 1 "a")          AutoCAD nil    BricsCAD error
;;;   (>= nil 1 "a")         AutoCAD nil    BricsCAD error
;;; i.e. BricsCAD raises the type error of EVERY pair, even past a false
;;; one, and rejects a non-number/non-string left of nil under >= (not
;;; under >). %RESOLVED-COMPARISON-POLICY picks the answer per dialect.

(defun %comparison-pair (left right operator-kind)
  "Compare one adjacent pair for OPERATOR-KIND (:< :<= :> :>=).
Returns :TRUE, :FALSE, or :INCOMPATIBLE (two non-nil arguments that are
not both numbers or both strings)."
  (flet ((verdict (order)
           ;; ORDER is -1, 0 or 1: LEFT below, equal to, or above RIGHT.
           (if (ecase operator-kind
                 (:<  (< order 0))
                 (:<= (<= order 0))
                 (:>  (> order 0))
                 (:>= (>= order 0)))
               :true
               :false)))
    (cond
      ((and (null left) (null right)) (verdict 0))
      ((null left)                    (verdict -1))
      ((null right)                   (verdict 1))
      ((and (numberp left) (numberp right))
       (verdict (cond ((< left right) -1) ((> left right) 1) (t 0))))
      ((and (typep left 'autolisp-string) (typep right 'autolisp-string))
       (let ((a (autolisp-string-value left))
             (b (autolisp-string-value right)))
         (verdict (cond ((string< a b) -1) ((string> a b) 1) (t 0)))))
      (t :incompatible))))

(defun %bricscad-rejects-pair-p (left right operator-kind)
  "True for the pairs BricsCAD rejects although AutoCAD accepts them -- where
nil being the smallest value would make the answer TRUE through equality:
(>= X nil) and its mirror (<= nil X), X neither nil, a number nor a string.
The strict (> X nil) / (< nil X) and the false (<= X nil) / (>= nil X) are
answered (T, T, nil, nil)."
  ;;; Vendor: BricsCAD V25.2 fr_FR, V27.1 en_US and fr_FR (sr-probe.lsp
  ;;; section A, 2026-12-14): a symbol, a list and T are all rejected.
  (flet ((other-p (x)
           (and x (not (numberp x)) (not (typep x 'autolisp-string)))))
    (case operator-kind
      (:>= (and (null right) (other-p left)))
      (:<= (and (null left) (other-p right)))
      (t nil))))

(defun emit-comparison-divergence-warning (operator-name)
  "Report `[comparison-divergence]': AutoCAD answers this comparison, BricsCAD
signals."
  (clautolisp.autolisp-runtime:report-dialect-warning
   "comparison-divergence"
   (list operator-name
         (if (%bricscad-product-p) "signals, as BricsCAD," "follows AutoCAD")
         (clautolisp.autolisp-runtime:current-evaluation-dialect-name))
   :operator operator-name))

(defun signal-comparison-type-error (operator-name left right)
  "The type error of a comparison refusing the pair LEFT RIGHT. Under a
BricsCAD dialect, BricsCAD's text, naming the pair's LEFT argument -- \"bad
argument type <NIL> ; expected <NUMBER> at [<=]\" for (<= nil 'a) (V25 / V27,
sr-probe.lsp section A, 2026-12-14)."
  (if (%bricscad-product-p)
      (signal-builtin-argument-error
       :invalid-comparison-argument
       operator-name
       "bad argument type <~A> ; expected <NUMBER> at [~A]"
       (if (null left) "NIL" (autolisp-string-value (builtin-vl-prin1-to-string left)))
       operator-name)
      (signal-builtin-argument-error
       :invalid-comparison-argument
       operator-name
       "~A: incompatible comparison arguments ~S ~S (expected two numbers or two strings)."
       operator-name
       left
       right)))

(defun relational-order-p (arguments operator-kind operator-name)
  "The value of (OPERATOR-NAME . ARGUMENTS) for < <= > >= (OPERATOR-KIND
:< :<= :> :>=), per the vendor semantics described above."
  (cond
    ((null arguments)
     (signal-builtin-argument-error
      :wrong-number-of-arguments
      operator-name
      "~A expects at least one argument."
      operator-name))
    ((null (rest arguments))
     (autolisp-true))
    ;; Every ordering with a NaN is false (BricsCAD V25 / V27).
    ((and (every #'numberp arguments) (%first-nan arguments))
     nil)
    ;; Two arguments -- the common case -- cannot diverge: no pair lies
    ;; beyond a false one, and only (>= x nil) needs the dialect.
    ((and (null (cddr arguments))
          (not (%bricscad-rejects-pair-p (first arguments) (second arguments)
                                         operator-kind)))
     (ecase (%comparison-pair (first arguments) (second arguments) operator-kind)
       (:true (autolisp-true))
       (:false nil)
       (:incompatible (signal-comparison-type-error
                       operator-name (first arguments) (second arguments)))))
    (t
     (let ((normative :true)          ; AutoCAD: stop at the first false pair
           (normative-pair nil)
           (deviant-pair nil)         ; BricsCAD: the first pair it rejects
           (diverges nil))
       (loop for tail on arguments
             while (rest tail)
             do (let* ((left (first tail))
                       (right (second tail))
                       (outcome (%comparison-pair left right operator-kind))
                       (rejected (or (eq outcome :incompatible)
                                     (%bricscad-rejects-pair-p left right operator-kind))))
                  (when (and rejected (null deviant-pair))
                    (setf deviant-pair (cons left right)))
                  (when (eq normative :true)
                    (case outcome
                      (:false (setf normative :false))
                      (:incompatible (setf normative :incompatible
                                           normative-pair (cons left right)))))))
       ;; The vendors disagree when BricsCAD rejects a pair that AutoCAD
       ;; either never reaches or accepts.
       (setf diverges (and deviant-pair (not (eq normative :incompatible))))
       (when diverges
         (emit-comparison-divergence-warning operator-name))
       (cond
         ((and diverges (%bricscad-product-p))
          (signal-comparison-type-error
           operator-name (car deviant-pair) (cdr deviant-pair)))
         ((eq normative :incompatible)
          (signal-comparison-type-error
           operator-name (car normative-pair) (cdr normative-pair)))
         ((eq normative :true) (autolisp-true))
         (t nil))))))

(defun builtin-< (&rest arguments)
  (relational-order-p arguments :< "<"))

(defun builtin-<= (&rest arguments)
  (relational-order-p arguments :<= "<="))

(defun builtin-> (&rest arguments)
  (relational-order-p arguments :> ">"))

(defun builtin->= (&rest arguments)
  (relational-order-p arguments :>= ">="))

(defun builtin-abs (object)
  ;; (abs most-negative): no integer to hold it -- a real under 64 bits,
  ;; the overflow error under 32.
  (when (%nan-p object)
    (return-from builtin-abs (clautolisp.autolisp-reader:autolisp-nan t)))
  (arithmetic-result (abs (require-number object "ABS"))))

(defun builtin-fix (object)
  ;; (fix inf.0) is inf.0, a REAL (BricsCAD V27, 2026-12-13).
  (when (clautolisp.autolisp-reader:autolisp-infinity-p object)
    (return-from builtin-fix object))
  ;; (fix nan) is -9223372036854775808 on BricsCAD V25 / V27 (x86-64's
  ;; conversion of a NaN); the NaN itself elsewhere, as FIX of an out-of-range
  ;; real is a real.
  (when (%nan-p object)
    (return-from builtin-fix
      (if (= 64 (%integer-bits)) +int64-min+ object)))
  (let* ((number (require-number object "FIX"))
         (value (truncate number)))
    (cond
      ;; the real -2147483648.0 stays one on BricsCAD (2026-12-29)
      ((and (typep value '(signed-byte 32))
            (not (and (= value -2147483648) (floatp number) (= 64 (%integer-bits)))))
       value)
      ((or (= 64 (%integer-bits)) (%int32-overflow-wraps-p))
       ;; AutoCAD 2022 too: (fix 3000000000.0) is 3.0e+09, a REAL (probe
       ;; numeric-edges, 2026-12-11).
       ;; BricsCAD V25 / V26: FIX stays 32-bit -- (fix 1e10) is
       ;; 10000000000.0, the truncated REAL (probe-int64). An integer
       ;; argument is already what FIX returns.
       (if (integerp number) number (coerce value 'double-float)))
      (t
       (signal-builtin-argument-error
        :integer-overflow
        "FIX"
        "FIX result is outside the AutoLISP 32-bit integer range: ~S."
        value)))))

(defun builtin-float (object)
  (if (%nan-p object)
      object
      (coerce (require-number object "FLOAT") 'double-float)))

(defun builtin-zerop (object)
  (if (and (not (%nan-p object)) (zerop (require-number object "ZEROP")))
      (autolisp-true)
      nil))

(defun builtin-minusp (object)
  (if (and (not (%nan-p object)) (minusp (require-number object "MINUSP")))
      (autolisp-true)
      nil))

;;; --- Phase 7: function-coverage round-out ---------------------------
;;;
;;; Pure-language builtins that don't touch the host. Each entry
;;; references the autolisp-spec chapter that defines it.

;;; ERROR — signal a runtime error from user code.
(defun builtin-error (message-or-string &rest details)
  ;; (error MESSAGE)        — common signature, signals a runtime error.
  ;; (error CODE FORMAT...) — Visual LISP variant; we accept it but
  ;; coerce non-symbol first arg into the message.
  (let ((message
         (cond
           ((typep message-or-string 'autolisp-string)
            (autolisp-string-value message-or-string))
           ((stringp message-or-string)
            message-or-string)
           ((typep message-or-string 'autolisp-symbol)
            (autolisp-symbol-name message-or-string))
           (t
            (format nil "~A" message-or-string)))))
    (declare (ignore details))
    ;; BricsCAD V25 / V26 / V27 drop the message: VL-CATCH-ALL-ERROR-MESSAGE
    ;; and *error* both see the bare word "error" (probe-error-handler P12 /
    ;; P12B, error-processing-per-dialect).
    (when (ignore-errors
           (clautolisp.autolisp-reader:dialect-feature-for
            (current-evaluation-dialect) :error-message-lost))
      (clautolisp.autolisp-runtime:emit-error-message-lost-warning message)
      (setf message "error"))
    (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
     :user-error
     "~A"
     message)))

;;; --- Math (autolisp-spec ch.5) -------------------------------------

(defun builtin-sqrt (object)
  (let ((value (coerce (require-number object "SQRT") 'double-float)))
    (when (or (%nan-p value) (minusp value))
      (signal-builtin-argument-error
       :invalid-number-argument
       "SQRT"
       "SQRT expects a non-negative number, got ~S."
       object))
    (sqrt value)))

(defun builtin-exp (object)
  ;; (exp 1000) is inf.0 on both products (catalogue case 17).
  (when (%nan-p object)
    (return-from builtin-exp object))
  (handler-case (exp (coerce (require-number object "EXP") 'double-float))
    (floating-point-overflow ()
      (clautolisp.autolisp-reader:autolisp-infinity nil))))

(defun builtin-log (object)
  (let ((value (coerce (require-number object "LOG") 'double-float)))
    (when (or (%nan-p value) (not (plusp value)))
      (signal-builtin-argument-error
       :invalid-number-argument
       "LOG"
       "LOG expects a positive number, got ~S."
       object))
    (log value)))

(defun builtin-log10 (object)
  (let ((value (coerce (require-number object "LOG10") 'double-float)))
    (when (not (plusp value))
      (signal-builtin-argument-error
       :invalid-number-argument
       "LOG10"
       "LOG10 expects a positive number, got ~S."
       object))
    (log value 10.0d0)))

(defun builtin-sin (object)
  (if (%nan-p object) object (sin (coerce (require-number object "SIN") 'double-float))))

(defun builtin-cos (object)
  (if (%nan-p object) object (cos (coerce (require-number object "COS") 'double-float))))

(defun builtin-tan (object)
  (if (%nan-p object) object (tan (coerce (require-number object "TAN") 'double-float))))

(defun builtin-sinh (object)
  (sinh (coerce (require-number object "SINH") 'double-float)))

(defun builtin-cosh (object)
  (cosh (coerce (require-number object "COSH") 'double-float)))

(defun builtin-tanh (object)
  (tanh (coerce (require-number object "TANH") 'double-float)))

(defun builtin-atanh (object)
  "The infinity of the sign for 1 and -1, the NaN beyond, as BricsCAD V25 (probe-vle-numbers-and-vectors.lsp)."
  (let ((value (coerce (require-number object "ATANH") 'double-float)))
    (cond ((= (abs value) 1d0) (clautolisp.autolisp-reader:autolisp-infinity (minusp value)))
          ((> (abs value) 1d0) (clautolisp.autolisp-reader:autolisp-nan))
          (t (atanh value)))))

(defun builtin-power (base exponent)
  ;; EXPT of BricsCAD with a real answer always: (power 2 -1) is 0.5, where
  ;; (expt 2 -1) is an integer (V25, probe-vle-numbers-and-vectors.lsp).
  (if (and (numberp base) (numberp exponent) (zerop base) (zerop exponent))
      1d0
      (builtin-expt (if (integerp base) (coerce base 'double-float) base) exponent)))

(defun %number-to-test (object operator)
  "OBJECT, a number, an infinity or a NaN; anything else is an error for VL-NANP and VL-INFP on both products
(probe-split-file-names.lsp, 2026-12-29)."
  (if (or (%nan-p object) (clautolisp.autolisp-reader:autolisp-infinity-p object)) object (require-number object operator)))

(defun builtin-vl-nanp (object)
  ;; (vl-nanp OBJ) -> T if OBJ is an IEEE NaN double, nil otherwise.
  (if (%nan-p (%number-to-test object "VL-NANP")) (autolisp-true) nil))

(defun builtin-vl-infp (object)
  ;; (vl-infp OBJ) -> T if OBJ is +/-infinity, nil otherwise.
  (if (clautolisp.autolisp-reader:autolisp-infinity-p (%number-to-test object "VL-INFP")) (autolisp-true) nil))

(defun builtin-asin (object)
  "The NaN outside -1..1, as BricsCAD V25 (probe-vle-numbers-and-vectors.lsp)."
  (let ((value (coerce (require-number object "ASIN") 'double-float)))
    (if (> (abs value) 1d0) (clautolisp.autolisp-reader:autolisp-nan) (asin value))))

(defun builtin-acos (object)
  "The NaN outside -1..1, as BricsCAD V25 (probe-vle-numbers-and-vectors.lsp)."
  (let ((value (coerce (require-number object "ACOS") 'double-float)))
    (if (> (abs value) 1d0) (clautolisp.autolisp-reader:autolisp-nan) (acos value))))

(defun builtin-atan (y &optional (x nil x-p))
  ;; (atan y) -> arctangent in [-pi/2, pi/2].
  ;; (atan y x) -> arctangent of y/x using the signs of both
  ;; arguments to determine the quadrant. Real-valued double-float.
  ;; an explicit nil is an error on both products (2026-12-29)
  (when x-p (require-number x "ATAN"))
  (let ((nan (%first-nan (list y x))))
    (when nan
      (return-from builtin-atan nan)))
  (let ((y-value (coerce (require-number y "ATAN") 'double-float)))
    (if x
        (atan y-value (coerce (require-number x "ATAN") 'double-float))
        (atan y-value))))

(defun %wrapped-power (base power)
  "BASE to the positive integer POWER in 32 bits, for a power that would not fit in memory."
  (let ((result 1) (square (ldb (byte 32 0) base)))
    (loop while (plusp power)
          do (when (oddp power) (setf result (ldb (byte 32 0) (* result square))))
             (setf square (ldb (byte 32 0) (* square square)) power (ash power -1)))
    (%wrap-signed result 32)))

(defun builtin-expt (&rest arguments)
  (if (= 2 (length arguments))
      (%power (first arguments) (second arguments))
      (%reduced-on-autocad #'%power "EXPT" arguments 0)))

(defun %power (base power)
  ;; (expt base power) — real if either arg is real OR the result
  ;; would not be a 32-bit integer. Mirrors AutoLISP's int-vs-real
  ;; promotion contract.
  (require-number base "EXPT")
  (require-number power "EXPT")
  (let ((nan (%first-nan (list base power))))
    (when nan
      (return-from %power nan)))
  ;; A negative base to a non-integer power: an AutoLISP error, as on
  ;; AutoCAD 2022, not the host's complex result (catalogue case 14);
  ;; BricsCAD V25 / V27 answer the NaN.
  (when (and (minusp base)
             (not (integerp power))
             (not (and (floatp power) (= power (ffloor power)))))
    (%divergence "expt-domain" "EXPT" "a negative base and a power that is no integer"
                 "an error" "a NaN"))
  (when (and (integerp base) (= 2 (abs base)) (eql power -1))
    (%divergence "expt-domain" "EXPT" "2 or -2 and the power -1" "0" "1 or -1"))
  (when (and (zerop base) (not (plusp power)))
    (%divergence "expt-domain" "EXPT" "0 and a power that is not positive"
                 "an error" (if (zerop power) "1" "inf.0")))
  (when (and (integerp base) (integerp power) (plusp power) (< 1 (abs base))
             (or (> power 63) (> (abs (expt base power)) 2147483647)))
    (%integer-overflow-divergence "EXPT")
    ;; (expt 2147483647 2147483647) is not computed: beyond 2^1100 every power is as infinite
    (when (> power 1100)
      (if (and (/= 64 (%integer-bits)) (%int32-overflow-wraps-p))
          (return-from %power (%wrapped-power base power))
          (setf power (if (oddp power) 1101 1100)))))
  (when (and (minusp base)
             (not (integerp power))
             (not (and (floatp power) (= power (ffloor power))))
             (%bricscad-product-p))
    (return-from %power (clautolisp.autolisp-reader:autolisp-nan)))
  (when (and (minusp base)
             (not (integerp power))
             (not (and (floatp power) (= power (ffloor power)))))
    (signal-builtin-argument-error
     :invalid-number-argument
     "EXPT"
     "EXPT result is undefined for ~A^~A."
     (autolisp-string-value (builtin-vl-prin1-to-string base))
     (autolisp-string-value (builtin-vl-prin1-to-string power))))
  ;; An integer to a negative integer power is an integer on both products:
  ;; towards zero on AutoCAD, (expt 2 -1) is 0, to the nearest on BricsCAD, 1
  ;; (probe-catalogue-gaps-9.lsp).
  (when (and (integerp base) (integerp power) (minusp power) (not (zerop base))
             (%vendor-product))
    (return-from %power
      (cond ((= 1 (abs base)) (if (evenp power) 1 base))
            ((and (= 2 (abs base)) (= power -1) (%bricscad-product-p)) (signum base))
            (t 0))))
  (when (and (integerp base) (integerp power) (< 1 (abs base)) (< power -1100)) (return-from %power 0d0))
  (when (and (zerop base) (zerop power) (%bricscad-product-p))
    (return-from %power (if (and (integerp base) (integerp power)) 1 1d0)))
  ;; Zero to a negative power, or to zero, is an error on AutoCAD 2022 (cases 12
  ;; and 13); BricsCAD's inf.0 is below.
  (when (and (zerop base) (not (plusp power)) (%autocad-dialect-p))
    (signal-builtin-argument-error
     :invalid-number-argument
     "EXPT"
     "EXPT is not defined for 0 to a power that is not positive."))
  (let ((result (handler-case (expt base power)
                  ;; Out of the double range: inf.0 of the result's sign --
                  ;; (expt 10.0 400) inf.0, and (expt 0 -1) inf.0 too
                  ;; (BricsCAD V27, 2026-12-13).
                  (floating-point-overflow ()
                    (clautolisp.autolisp-reader:autolisp-infinity
                     (and (minusp base) (integerp power) (oddp power))))
                  (division-by-zero ()
                    (clautolisp.autolisp-reader:autolisp-infinity nil))
                  (arithmetic-error ()
                   (signal-builtin-argument-error
                    :invalid-number-argument
                    "EXPT"
                    "EXPT result is undefined for ~S^~S."
                    base power)))))
    (arithmetic-result
     (if (and (integerp base) (integerp power)
              (not (minusp power))
              (integerp result)
              ;; BricsCAD (64-bit): EXPT still promotes past int32 --
              ;; (expt 2 31) is 2147483648.0 on V25 and V26 (probe-int64),
              ;; and by MAGNITUDE: (expt -2 31) is -2147483648.0 too, (expt
              ;; -3 19) the integer -1162261467 (probe numeric-edges,
              ;; 2026-12-11). AutoCAD wraps (arithmetic-result).
              (or (<= (abs result) 2147483647)
                  (/= 64 (%integer-bits))))
         result
         (if (rationalp result) (%double-or-infinity result) (coerce result 'double-float))))))

(defun builtin-mod (a b)
  ;; (mod a b) — modulo. Integers stay integer; mixed-type and real
  ;; promote to real. Division by zero -> error. BricsCAD takes integers only
  ;; (probe-common-lisp-of-bricscad-2, 2026-12-27).
  (when (%bricscad-product-dialect-p)
    (require-int32 a "MOD")
    (require-int32 b "MOD"))
  (require-number a "MOD")
  (require-number b "MOD")
  (when (zerop b)
    (signal-builtin-argument-error
     :division-by-zero
     "MOD"
     "MOD divisor is zero."))
  (cond
    ((and (integerp a) (integerp b))
     (mod a b))
    (t
     (let ((af (coerce a 'double-float))
           (bf (coerce b 'double-float)))
       (- af (* bf (floor af bf)))))))

(defun %one-argument-of-bricscad (operator divisor)
  "FLOOR, CEILING and ROUND take one argument on BricsCAD: (round 2.567 2) and (floor 7 2) are \"too few / too many
arguments\" on V25 and V27 (2026-12-10 and 2026-12-27)."
  (when (and divisor (%bricscad-product-dialect-p))
    (signal-builtin-argument-error :wrong-number-of-arguments operator "~A takes one argument under BricsCAD." operator)))

(defun builtin-floor (object &optional divisor)
  ;; (floor n) or (floor a b) -> integer floor toward -infinity.
  (require-number object "FLOOR")
  (%one-argument-of-bricscad "FLOOR" divisor)
  (when divisor (require-number divisor "FLOOR"))
  (let ((value (if divisor
                   (progn
                     (when (zerop divisor)
                       (signal-builtin-argument-error
                        :division-by-zero "FLOOR" "FLOOR divisor is zero."))
                     (/ object divisor))
                   object)))
    (arithmetic-result (floor value))))

(defun builtin-ceiling (object &optional divisor)
  (require-number object "CEILING")
  (%one-argument-of-bricscad "CEILING" divisor)
  (when divisor (require-number divisor "CEILING"))
  (let ((value (if divisor
                   (progn
                     (when (zerop divisor)
                       (signal-builtin-argument-error
                        :division-by-zero "CEILING" "CEILING divisor is zero."))
                     (/ object divisor))
                   object)))
    (arithmetic-result (ceiling value))))

(defun builtin-round (object &optional divisor)
  ;; AutoLISP `round` rounds to nearest, half-away-from-zero on most
  ;; hosts. CL's `round` is half-to-even; we emulate the AutoLISP
  ;; convention to match deployed behaviour.
  (require-number object "ROUND")
  (%one-argument-of-bricscad "ROUND" divisor)
  (when divisor (require-number divisor "ROUND"))
  (let* ((value (if divisor
                    (progn
                      (when (zerop divisor)
                        (signal-builtin-argument-error
                         :division-by-zero "ROUND" "ROUND divisor is zero."))
                      (/ object divisor))
                    object))
         (sign (if (minusp value) -1 1))
         (mag (abs value))
         (truncated (truncate (+ mag 0.5d0))))
    (arithmetic-result (* sign truncated))))

(defparameter *autolisp-random-state* (make-random-state t))

(defun builtin-random (n)
  ;; (random N) -> integer in [0, N) for positive integer N. Real
  ;; arguments are not common in AutoLISP corpora; we restrict to
  ;; integer for predictability.
  (let ((bound (require-int32 n "RANDOM")))
    (unless (plusp bound)
      (signal-builtin-argument-error
       :invalid-number-argument
       "RANDOM"
       "RANDOM expects a positive integer, got ~S."
       n))
    (random bound *autolisp-random-state*)))

;;; --- Bitwise ---------------------------------------------------------

(defun builtin-logxor (&rest arguments)
  (dolist (argument arguments)
    (require-int32 argument "LOGXOR"))
  (arithmetic-result (apply #'logxor 0 arguments)))

;; (boole OP I1 I2 ...) -- OP is the truth table of a function of two bits:
;; its bit 0 is the result for 1 1 (AND = 1), bit 1 for 1 0, bit 2 for 0 1,
;; bit 3 for 0 0 (NOR = 8); 6 is XOR, 7 IOR. More integers: from left to right.
(defun %boole-of-two (selector a b)
  (logior (if (logbitp 0 selector) (logand a b) 0)
          (if (logbitp 1 selector) (logandc2 a b) 0)
          (if (logbitp 2 selector) (logandc1 a b) 0)
          (if (logbitp 3 selector) (lognor a b) 0)))

(defun builtin-boole (op integer &rest more-integers)
  ;; One integer is the value itself, but 0 under BricsCAD for the operator 0
  ;; (AutoCAD 2022, BricsCAD V25 / V27, probe-catalogue-gaps-6.lsp).
  (let* ((selector (require-int32 (%truncated-index op "BOOLE" 0 15) "BOOLE"))
         (arguments (mapcar (lambda (argument)
                              (require-int32 (%truncated-index argument "BOOLE") "BOOLE"))
                            (cons integer more-integers))))
    ;; BricsCAD (64-bit): BOOLE stays 32-bit -- (boole 6 4294967296 1) is 1
    ;; on V25 and V26 (probe-int64): each operand's low 32 bits.
    (when (= 64 (%integer-bits))
      (setf arguments (mapcar (lambda (n) (%wrap-signed n 32)) arguments)))
    ;; one real is itself on BricsCAD: (boole 5 2.5)
    (when (and (floatp integer) (null more-integers) (<= 1 selector 15) (%bricscad-product-p))
      (return-from builtin-boole integer))
    (unless (<= 0 selector 15)
      (signal-builtin-argument-error
       :unsupported-boole-op
       "BOOLE"
       "BOOLE expects an operator from 0 to 15, got ~S."
       op))
    (when (and (zerop selector) (null more-integers) (not (eql 0 (first arguments))))
      (%divergence "only-argument" "BOOLE" "the operator 0 and one integer"
                   "the integer itself" "0"))
    (arithmetic-result
     (if (and (zerop selector) (%bricscad-product-p))
         0
         (reduce (lambda (a b) (%boole-of-two selector a b)) arguments)))))

;;; --- List (autolisp-spec ch.5/13) -----------------------------------

(defun %past-the-end (tail list operator)
  "TAIL is what is left of LIST when it was walked to its end without an answer: nothing, or the end of a dotted list, an
error on AutoCAD, which BricsCAD does not mind (probe-list-functions.lsp, 2026-12-29)."
  (when tail
    (%divergence "improper-list" operator "a dotted list" "an error when its end is reached" "its end passed over")
    (unless (%bricscad-product-p) (require-proper-list list operator))))

(defun %walked-list (list operator)
  "LIST, or an error when it is an atom."
  (if (listp list) list (require-proper-list list operator)))

(defun %without (removed-p list operator)
  "LIST without the elements for which REMOVED-P is true. BricsCAD makes the end of a dotted list its last element when
something was removed, and gives the list as it is otherwise."
  (let ((tail (%walked-list list operator)) (kept '()) (some nil))
    (loop while (consp tail)
          do (if (funcall removed-p (car tail)) (setf some t) (push (car tail) kept))
             (setf tail (cdr tail)))
    (%past-the-end tail list operator)
    (cond ((null tail) (nreverse kept))
          (some (nreverse (cons tail kept)))
          (t list))))

(defun builtin-vl-list-length (list)
  ;; Return the proper-list length, or nil if list is dotted /
  ;; circular.
  (cond
    ((null list) 0)
    ;; an atom is an error on both products (2026-12-29)
    ((not (listp list)) (require-proper-list list "VL-LIST-LENGTH"))
    (t
     (let ((slow list) (fast list) (count 0))
       (loop
         (cond
           ((null fast) (return count))
           ((not (consp fast)) (return nil))
           (t (incf count) (setf fast (cdr fast))))
         (cond
           ((null fast) (return count))
           ((not (consp fast)) (return nil))
           (t (incf count) (setf fast (cdr fast))))
         (setf slow (cdr slow))
         (when (eq fast slow) (return nil)))))))

(defun builtin-vl-position (item list)
  ;; (vl-position ITEM LIST) -> 0-based index or nil.
  (loop with tail = (%walked-list list "VL-POSITION")
        for index from 0
        while (consp tail)
        do (when (%found-equal-p item (car tail) "VL-POSITION" :autocad "not the same" "the same")
             (return index))
           (setf tail (cdr tail))
        finally (%past-the-end tail list "VL-POSITION")
                (return nil)))

;;; POSITION and REMOVE of BricsCAD are not VL-POSITION and VL-REMOVE: they look for the same thing, as EQ does. Integers
;;; and symbols are found; a string, a real or a list only when it is the very object of the list, not one that is equal
;;; (probe-common-lisp-of-bricscad-2, 2026-12-27).

(defun %same-object-p (a b)
  (or (eq a b) (and (integerp a) (eql a b))))

(defun %require-list-perhaps-dotted (object operator)
  (unless (listp object) (require-proper-list object operator)))

(defun builtin-position (item list)
  "(position item list): the index from 0, or nil."
  (%require-list-perhaps-dotted list "POSITION")
  (loop for cell = list then (cdr cell)
        for index from 0
        while (consp cell)
        when (%same-object-p item (car cell)) return index))

(defun builtin-remove (item list)
  "(remove item list): LIST without ITEM; the end of a dotted list stays."
  (%require-list-perhaps-dotted list "REMOVE")
  (let ((kept '()))
    (loop for cell = list then (cdr cell)
          while (consp cell)
          do (unless (%same-object-p item (car cell)) (push (car cell) kept))
          finally (return (nreconc kept cell)))))

(defun builtin-vl-remove (item list)
  ;; (vl-remove ITEM LIST) -> new list with all elements equal to ITEM removed.
  (%without (lambda (element) (%found-equal-p item element "VL-REMOVE" :autocad "not the same" "the same"))
            list "VL-REMOVE"))

;;; Functions of Common Lisp that BricsCAD V25, V26 and V27 have without documenting them (the same probe). Those that
;;; do not work there -- SETF, SYMBOL-VALUE, always nil -- are not imitated (portability.lisp).

(defun builtin-acons (key value list)
  "(acons key value list) is (cons (cons key value) list)."
  (cons (cons key value) list))

(defun builtin-atan2 (y x)
  "(atan2 y x) is (atan y x)."
  (require-number y "ATAN2")
  (require-number x "ATAN2")
  (builtin-atan y x))

(defun builtin-consp (object)
  (if (consp object) (autolisp-true) nil))

(defun builtin-nconc (&rest lists)
  "(nconc list...): the lists joined into one by changing the end of each. An atom is passed over, but the last is the end."
  (let* ((lists (append (remove-if-not #'consp (butlast lists)) (last lists))))
    (loop for (list next) on lists
          while next
          do (setf (cdr (last list)) next))
    (first (or (remove nil lists) '(nil)))))

(defun builtin-symbolp (object)
  "(symbolp object): nil is a symbol here, unlike for VL-SYMBOLP."
  (if (or (null object) (typep object 'autolisp-symbol)) (autolisp-true) nil))

(defun %require-symbol (object operator)
  (unless (or (null object) (typep object 'autolisp-symbol))
    (signal-builtin-argument-error :invalid-symbol-argument operator "~A expects a symbol, got ~A."
                                   operator (autolisp-string-value (builtin-vl-prin1-to-string object)))))

(defun builtin-symbol-name (object)
  (%require-symbol object "SYMBOL-NAME")
  (if object (autolisp-vl-symbol-name object) (make-autolisp-string "NIL")))

(defun builtin-symbol-function (object)
  "(symbol-function symbol): the function that a call of SYMBOL calls."
  (%require-symbol object "SYMBOL-FUNCTION")
  (resolve-autolisp-function-designator (or object (intern-autolisp-symbol "NIL"))))

(defvar *gensym-number* 99 "The number of the last symbol that GENSYM made: BricsCAD begins with g100.")

(defun builtin-gensym ()
  "(gensym): a new symbol, which READ of its name does not give."
  (clautolisp.autolisp-runtime:make-uninterned-autolisp-symbol (format nil "g~D" (incf *gensym-number*))))

(defun %identical-p (a b)
  "Whether VL-SORT takes A and B for one element: the same object, or the same integer."
  (or (eq a b) (and (integerp a) (eql a b))))

(defun %merge-sorted (items before-p &key dropping)
  "ITEMS sorted by merging, as AutoCAD does. (BEFORE-P A B) is asked. DROPPING, when two lists are merged, an element that
is IDENTICAL to the one it meets is left out, and equal ones keep their order; otherwise equal ones change it."
  (labels ((sorted (items count)
             (if (< count 2)
                 (subseq items 0 count)
                 (let ((half (if dropping (floor count 2) (ceiling count 2))))
                   (if dropping
                       (merged (sorted items half) (sorted (nthcdr half items) (- count half)))
                       ;; VL-SORT-I sorts the second half first (probe-order-of-sorting.lsp)
                       (let ((right (sorted (nthcdr half items) (- count half)))) (merged (sorted items half) right))))))
           (merged (left right)
             (let ((result '()))
               (loop while (and left right)
                     do (cond ((and dropping (%identical-p (first left) (first right))) (pop left))
                              (dropping
                               (push (if (funcall before-p (first right) (first left)) (pop right) (pop left)) result))
                              (t (push (if (funcall before-p (first left) (first right)) (pop left) (pop right)) result))))
               (nreconc result (or left right)))))
    (sorted items (length items))))

(defun %insertion-sorted (items before-p)
  "ITEMS sorted as BricsCAD sorts up to 32: each one is compared to the first, before which it may go, then to those before it
from the last on. (BEFORE-P A B) is asked. More are sorted with equal ones in their order."
  (if (< 32 (length items))
      (stable-sort (copy-list items) before-p)
      (let ((sorted '()))               ; from the last to the first
        (dolist (item items (nreverse sorted))
          (cond ((null sorted) (push item sorted))
                ((funcall before-p item (first (last sorted))) (setf sorted (append sorted (list item))))
                (t (let ((after (loop while (funcall before-p item (first sorted)) collect (pop sorted))))
                     (setf sorted (append after (cons item sorted))))))))))

(defun builtin-vl-sort (list comparator)
  "(vl-sort LIST PREDICATE): the elements sorted, equal ones in their order, a new list. Both products leave out
duplicates: an integer, a symbol or the same object that meets itself. AutoCAD does so while it merges, BricsCAD between
neighbours of the sorted list (probe-vl-sort-duplicates.lsp, probe-vl-sort-calls.lsp). BricsCAD leaves the end of a dotted list out, and does not look
at the predicate of a list of one element, which it gives back as it is, dotted or not."
 (let ((whole list))
  (unless (and (consp list) (proper-list-p list))
    (%past-the-end (cdr (last (%walked-list list "VL-SORT"))) list "VL-SORT")
    (setf list (%list-of-conses list)))
  (when (and list (null (rest list)) (%bricscad-product-p)) (return-from builtin-vl-sort whole))
  (let ((function (%called-function comparator "VL-SORT")))
    (flet ((before-p (a b) (autolisp-true-p (call-autolisp-function function a b))))
      (if (%bricscad-product-p)
          (let ((sorted (%insertion-sorted list #'before-p)))
            (loop for (element . rest) on sorted
                  unless (and rest (%identical-p element (first rest))) collect element))
          (%merge-sorted list #'before-p :dropping t))))))

(defun builtin-vl-sort-i (list comparator)
  "(vl-sort-i LIST PREDICATE): the indices of the elements in their sorted order, all of them. With a predicate such as < the
last of equal ones comes first, on both products; with one such as <=, which is true for an element and itself, their order
stays on AutoCAD and is turned on BricsCAD (probe-order-of-sorting.lsp, 2026-12-29). BricsCAD ignores the end of a dotted
list. Not followed: its order for /= and for a predicate that is always nil, where the elements stay."
  (when (and (consp list) (not (proper-list-p list)))
    (%divergence "improper-list" "VL-SORT-I" "a dotted list" "an error" "its end passed over")
    (when (%bricscad-product-p) (setf list (%list-of-conses list))))
  (require-proper-list list "VL-SORT-I")
  (let ((function (%called-function comparator "VL-SORT-I"))
        (items (loop for x in list for i from 0 collect (cons i x))))
    (flet ((before-p (a b) (autolisp-true-p (call-autolisp-function function (cdr a) (cdr b)))))
      (mapcar #'car
              (if (and (%bricscad-product-p) (rest items) (before-p (first items) (first items)))
                  (if (< 32 (length items))
                      (stable-sort (nreverse items) (lambda (a b) (not (before-p b a))))
                      (%insertion-sorted items #'before-p))
                  (%merge-sorted items #'before-p))))))

(defun builtin-acad-strlsort (list)
  ;; (acad_strlsort LST) — shared AutoLISP string-list sort.
  ;;
  ;; Returns a NEW list holding LST's strings in ascending order,
  ;; leaving LST itself unmodified (VL-SORT-style copy-then-sort).
  ;; The order is that of the language, not of the character codes: see
  ;; %COLLATION-KEY. AutoCAD 2022 fr_FR, BricsCAD V25 fr_FR and V27 en_US /
  ;; fr_FR give the same (probe-marked-questions.lsp, 2026-12-25; sr-probe.lsp
  ;; section C, 2026-12-14). Until 2.6.178 the dialects other than BricsCAD's
  ;; went by the codes, which was a supposition. Duplicate strings are
  ;; preserved: the vendor does not de-duplicate.
  ;;
  ;; Edge cases collapse to the vendor's documented failure mode of
  ;; returning nil (rather than raising), so a defensive caller — e.g.
  ;; the reported VL-SORT comparator — never crashes:
  ;;   - nil / the empty list        -> nil
  ;;   - a non-list atom             -> nil
  ;;   - an improper (dotted) list   -> nil
  ;;   - any non-string element      -> nil
  ;; MAXSORT controls GUI name lists, not this function. AutoCAD 2022
  ;; and BricsCAD V25 both sort 204 strings with MAXSORT=0 (2026-10-16,
  ;; probe-acad-strlsort-maxsort.lsp). Do not impose a synthetic ceiling.
  ;;
  ;; A list of one element that is no string: BricsCAD answers it as it is (probe-list-functions.lsp, 2026-12-29).
  (when (and (consp list) (null (cdr list)) (not (typep (first list) 'autolisp-string)))
    (%divergence "non-string-argument" "ACAD_STRLSORT" "a list of one element that is no string" "nil" "the list")
    (when (%bricscad-product-p) (return-from builtin-acad-strlsort (list (first list)))))
  (when (and (proper-list-p list)
             list
             (every (lambda (x) (typep x 'autolisp-string)) list))
    (mapcar #'cdr
            (stable-sort (mapcar (lambda (s)
                                   (cons (%collation-key (autolisp-string-value s)) s))
                                 list)
                         #'%collation-key< :key #'car))))

(defparameter +collation-symbols+
  (concatenate 'string "'-" " !\"#$%&()*,./:;?@[\\]^_`{|}~" "+<=>")
  "The order that the products' collation gives the ASCII punctuation, before
every digit and letter. Measured whole on AutoCAD 2022, BricsCAD V25 and V27
(probe-marked-questions.lsp, 2026-12-25).")

;;; Not measured: other characters that are no letters or digits, which follow
;;; by code, and accents other than those of windows-1252.
(defun %accent-weight (letter)
  "The weight of the accented lower-case LETTER's accent in the collation."
  (let ((rank (position-if (lambda (letters) (find letter letters))
                           '("áéíóúý" "àèìòù" "âêîôû" "äëïöüÿ"))))
    (if rank (1+ rank) (+ 10 (char-code letter)))))

(defun %collation-key (string)
  "STRING's sort key under the collation of the products, a list (PRIMARY SECONDARY
TERTIARY LENGTH STRING) compared level by level: PRIMARY the characters'
weights -- punctuation (+COLLATION-SYMBOLS+ order) before digits
before letters, a letter weighing as its unaccented lower-case base, the
sharp s as ss; SECONDARY the accents, from the LAST letter to the first (ae àe
aé àé), none before acute, grave, circumflex, diaeresis (e é è ê ë, measured
2026-12-22); TERTIARY lower before
upper case; then the shorter string, then the code points. So a A ä Ä aa
aB Ab b B ... ß ss ... z Z а ж (BricsCAD V25 / V27 Windows)."
  (let ((primary '()) (secondary '()) (tertiary '()))
    (flet ((emit (p s tc)
             (push p primary) (push s secondary) (push tc tertiary)))
      (loop for c across string
            for lower = (char-downcase c)
            do (cond
                 ;; the ligatures weigh as two letters, and come after them
                 ((find lower "æœ")
                  (emit (+ 3000000 (char-code (if (char= lower #\æ) #\a #\o))) 0 0)
                  (emit (+ 3000000 (char-code #\e)) 0 (if (upper-case-p c) 3 2)))
                 ((char= lower (code-char 223)) ; sharp s: ss
                  (let ((s-weight (+ 3000000 (char-code #\s))))
                    (emit s-weight 0 0)
                    (emit s-weight 0 0)))
                 ((alpha-char-p c)
                  (let* ((base (or (clautolisp.autolisp-reader.internal::%best-fit-base-letter c) c))
                         (base-lower (char-downcase base)))
                    (emit (+ 3000000 (char-code base-lower))
                          (if (char= base-lower lower) 0 (%accent-weight lower))
                          (if (upper-case-p c) 1 0))))
                 ((digit-char-p c)
                  (emit (+ 2000000 (digit-char-p c)) 0 0))
                 (t
                  (let ((position (position c +collation-symbols+)))
                    (emit (+ 1000000 (or position (+ 1000 (char-code c)))) 0 0))))))
    ;; SECONDARY stays in reverse: its last accent weighs most
    (list (nreverse primary) secondary (nreverse tertiary)
          (length string) string)))

(defun %collation-key< (a b)
  "True when the key A sorts before the key B (%COLLATION-KEY)."
  (flet ((list< (x y)
           ;; lexicographic, a proper prefix first; :equal when the same
           (loop
             (cond ((and (null x) (null y)) (return :equal))
                   ((null x) (return t))
                   ((null y) (return nil))
                   ((< (car x) (car y)) (return t))
                   ((> (car x) (car y)) (return nil)))
             (pop x) (pop y))))
    (loop for level from 0 below 3
          for verdict = (list< (nth level a) (nth level b))
          unless (eq verdict :equal) do (return verdict)
          finally (return (cond ((/= (fourth a) (fourth b)) (< (fourth a) (fourth b)))
                                (t (and (string< (fifth a) (fifth b)) t)))))))

(defun %require-coordinates (point operator-name)
  "POINT's coordinates, as double-floats, when POINT is a proper list of 2
or 3 numbers; otherwise BricsCAD's error \"bad argument type <P> ; expected
<LIST> at [distance]\" (AutoCAD 2022: \"point 2D/3D\"): NIL, a 1- or
4-coordinate list and a dotted pair are all refused, by DISTANCE (BricsCAD V27
fr_FR, 2026-12-13) as by POLAR (probe-catalogue-gaps-6.lsp, 2026-12-23)."
  (unless (and (proper-list-p point)
               (<= 2 (length point) 3)
               (every #'numberp point))
    (signal-builtin-argument-error
     :invalid-point
     (string-upcase operator-name)
     "bad argument type <~A> ; expected <LIST> at [~A]"
     (if (null point) "NIL" (autolisp-string-value (builtin-vl-prin1-to-string point)))
     operator-name))
  (mapcar (lambda (n) (coerce n 'double-float)) point))

(defun builtin-distance (point-a point-b)
  ;; (distance P1 P2) -> the distance between two 2D or 3D points. When
  ;; EITHER is 2D the distance is 2D -- the other's Z is ignored, not taken
  ;; as 0 -- on AutoCAD 2022 and BricsCAD V25 / V26 / V27 (catalogue case
  ;; 266, (distance '(0 0) '(1 1 1)) = 1.41421):
  ;; deferred-error-catalogue-strings-numbers.
  ;; A coordinate that is a NaN gives the NaN (BricsCAD V25 / V27).
  (let ((a (%require-coordinates point-a "distance"))
        (b (%require-coordinates point-b "distance")))
    (when (and (%autocad-dialect-p) (notany #'%nan-p (append a b))
               (let ((far (max (abs (- (/ (first b) 2) (/ (first a) 2))) (abs (- (/ (second b) 2) (/ (second a) 2))))))
                 (< 1d154 far)))
      ;; AutoCAD refuses a distance that is too large, BricsCAD gives the infinity
      (signal-builtin-argument-error :invalid-point "DISTANCE" "DISTANCE: the points are too far from each other."))
    (%overflow-to-infinity
     (lambda ()
       (let ((dx (- (first b) (first a)))
             (dy (- (second b) (second a)))
             (dz (if (and (third a) (third b))
                     (- (third b) (third a))
                     0d0)))
         (sqrt (+ (* dx dx) (* dy dy) (* dz dz)))))
     (constantly 1)
     (append a b))))

(defun builtin-angle (point-a point-b)
  ;; (angle P1 P2) -> angle in radians from P1 to P2 in the XY plane.
  ;; A point has two or three coordinates: (angle '(1 1 1 1) '(2 2 2 2)) is an error on both products (2026-12-29).
  (destructuring-bind (xa ya &rest za) (%require-coordinates point-a "angle")
    (declare (ignore za))
    (destructuring-bind (xb yb &rest zb) (%require-coordinates point-b "angle")
      (declare (ignore zb))
      (let* ((theta (atan (- yb ya) (- xb xa)))
             (angle (if (minusp theta) (+ theta (* 2 pi)) theta)))
        ;; no full turn on BricsCAD, and 0 for points at one place
        (if (and (%bricscad-product-p)
                 (or (= angle (* 2 pi)) (and (< (abs (- xb xa)) 1d-10) (< (abs (- yb ya)) 1d-10))))
            0d0
            angle)))))

(defun builtin-polar (origin angle distance)
  ;; (polar P A D) -> point at distance D from P at angle A, with as many
  ;; coordinates as P: (polar '(0 0) 0 1) is (1.0 0.0) on AutoCAD 2022 and
  ;; BricsCAD V25 / V27 (probe-catalogue-gaps-6.lsp, 2026-12-23).
  (let ((point (%require-coordinates origin "polar"))
        (a (coerce (require-number angle "POLAR") 'double-float))
        (d (coerce (require-number distance "POLAR") 'double-float)))
    (flet ((moved (coordinate function)
             ;; a NaN angle or distance gives the NaN: BricsCAD V25 / V27
             (%overflow-to-infinity
              (lambda () (+ coordinate (* d (funcall function a))))
              (lambda (coordinate d a)
                (+ coordinate
                   (* d (rational (funcall function (coerce a 'double-float))))))
              (list coordinate d a))))
      (list* (moved (first point) #'cos)
             (moved (second point) #'sin)
             (cddr point)))))

;;; --- String / conversion (autolisp-spec ch.7, 11) ------------------

(defun builtin-itoa (object)
  ;; (itoa INT) -> decimal string.
  (let ((value (require-int32 object "ITOA")))
    (make-autolisp-string (format nil "~D" value))))

(defun %leading-exponent (x)
  "The exponent of the first digit of the positive rational X: 10^e <= X < 10^(e+1), found exactly."
  (let ((e (floor (log (coerce x 'double-float) 10))))
    (loop while (< x (expt 10 e)) do (decf e))
    (loop while (>= x (expt 10 (1+ e))) do (incf e))
    e))

(defun %to-digits (x digits)
  "The non-negative rational X rounded to DIGITS significant digits, halves up."
  (if (zerop x)
      0
      (let ((scale (expt 10 (- digits 1 (%leading-exponent x)))))
        (/ (%round-half-away (* x scale)) scale))))

(defun %decimal-ticks (x places)
  "The real X in units of 10^-PLACES, rounded as RTOS in the decimal mode and ANGTOS do. A half is not
looked for in the exact value of the double: (rtos 1.005 2 2) is \"1.01\" on both products although the
double is a little less. AutoCAD 2022 rounds to 15 digits first; BricsCAD V25 to 16, but from 2^31 units on it
takes the exact value, and of two that are as near the even one (probe-numbers-as-texts-2.lsp, 2026-12-29)."
  (let* ((exact (rational x)) (size (abs exact)) (scale (expt 10 places))
         (ticks (cond ((zerop size) 0)
                      ((%bricscad-product-dialect-p)
                       (if (< (* size scale) (expt 2 31))
                           (%round-half-away (* (%to-digits size 16) scale))
                           (values (round (* size scale)))))
                      ((< (+ places (%leading-exponent size)) 15) (%round-half-away (* (%to-digits size 15) scale)))
                      (t (%round-half-away (* size scale))))))
    (if (minusp exact) (- ticks) ticks)))

(defun %format-decimal-real (n p)
  "Fixed-point (decimal) formatting for RTOS: P places after the point, and no point when P is 0. A value
that rounds to zero has no sign, on both products (probe-numbers-as-texts.lsp, 2026-12-29)."
  (%ticks-text (%decimal-ticks n (max 0 p)) (max 0 p)))

(defun %double-places (x p)
  "P decimals, or as many as the 16 significant digits of a double leave the
non-negative X: AutoCAD 2022 and BricsCAD V25 / V27 print no more in RTOS and
ANGTOS, whatever the precision asked -- (rtos 12345.678901234567 2 20) has 11,
0.000123... 19 (probe-catalogue-gaps-3.lsp and -4.lsp, 2026-12-22). At that
limit AutoCAD's last digit is sometimes one off (57.29577951308233 at 14
decimals, ...232 at 15); this rounds the exact value, as BricsCAD."
  (let ((x (abs (rational x)))
        (p (max 0 p)))
    (if (or (zerop x) (and (<= p 6) (< x (expt 10 9))))
        p
        (max 0 (min p (- 15 (%leading-exponent x)))))))

(defun %past-double-digits-p (n)
  "True when N has more than 16 digits before the point: RTOS then prints it
in the scientific form in every mode, as AutoCAD 2022, BricsCAD V25 and V27 do
from 1.0e16 on; 9.0e15 is \"9000000000000000\". AutoCAD counts the digits after
rounding to 15 of them, so that 9999999999999998.0 is \"1.00E+16\" there
(probe-marked-questions.lsp, 2026-12-25)."
  (let ((size (abs (rational n))))
    (or (>= size (expt 10 16))
        (and (not (%bricscad-product-dialect-p))
             (>= size (- (expt 10 16) 5))))))

(defun %format-scientific-real (n p &optional half-even keep-negative-zero)
  "Scientific (mode 1) formatting for RTOS in AutoCAD style: uppercase E, a signed exponent of two digits
or more, e.g. `(rtos 100.0 1 2)' => \"1.00E+02\".

Computed on the exact rational, not with CL's ~E: ~E printed precision 0 as \"3.E+00\" and chose the exponent
of a zero mantissa differently on CCL and SBCL (ccl-suite-failures.issue). Measured (probes/sources/probe-rtos.lsp,
AutoCAD 2022 + BricsCAD, 2026-10-03): precision 0 has NO decimal point -- (rtos 2.5 1 0) is \"3E+00\", (rtos 0.0 1 0)
\"0E+00\"; a tie rounds AWAY from zero on AutoCAD (\"3E+00\") but to EVEN on BricsCAD (\"2E+00\"), so HALF-EVEN
selects the BricsCAD rule. AutoCAD rounds to 15 digits first, as elsewhere: 1.005 is \"1.01E+00\". No more than
15 decimals (2026-12-22). AutoCAD writes no exponent beyond 99: 1.0e200 is \"1.00E+99\"
(probe-numbers-as-texts-2.lsp, 2026-12-29)."
  (let* ((p (min 15 (max 0 p)))
         (x (abs (rational n)))
         (e 0)
         (ticks 0))
    (unless (zerop x)
      (setf e (%leading-exponent x))
      (let ((scaled (* (if (or half-even (> p 13)) x (%to-digits x 15)) (expt 10 (- p e)))))
        (setf ticks (if half-even (round scaled) (%round-half-away scaled))))
      ;; 9.99 at precision 1 rounds to 10.0: renormalise to 1.0E+(e+1).
      (when (>= ticks (expt 10 (1+ p)))
        (setf ticks (round ticks 10) e (1+ e))))
    (when (> (abs e) 99)
      (%divergence "number-text" "RTOS" "a number of more than 99 powers of ten" "the exponent is 99 at most" "the exponent it has")
      (when (eq (%vendor-product) :autocad) (setf e (if (minusp e) -99 99))))
    (let ((digits (format nil "~v,'0D" (1+ p) ticks)))
      ;; KEEP-NEGATIVE-ZERO: BricsCAD keeps the sign of a negative zero,
      ;; (rtos (- 0.0) 1 2) is \"-0.00E+00\" on V26 macOS (on Windows
      ;; (- 0.0) is +0.0: \"0.00E+00\"); probe-print-nil-zero.lsp, 2026-12-10.
      (format nil "~:[~;-~]~A~:[~*~;.~A~]E~:[+~;-~]~2,'0D"
              (or (and (minusp n) (plusp ticks))
                  (and keep-negative-zero (zerop n)
                       (minusp (float-sign (float n 1d0)))))
              (subseq digits 0 1)
              (plusp p) (subseq digits 1)
              (minusp e) (abs e)))))

(defun %bricscad-product-dialect-p ()
  "True under a dialect of the BricsCAD product (any bricscad-... spelling)."
  (let ((dialect (ignore-errors (current-evaluation-dialect))))
    (and dialect
         (eq :bricscad (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))))

(defun %rtos-units-sysvar (name default)
  "Read an integer linear-units sysvar (LUNITS / LUPREC / DIMZIN)
from the active evaluation host for RTOS, returning DEFAULT in a
host-less context (e.g. a bare unit test) so RTOS keeps its
documented AutoCAD defaults — LUNITS 2, LUPREC 4, DIMZIN 0."
  (%host-sysvar-integer (ignore-errors (current-evaluation-host)) name default))

(defun %apply-dimzin-decimal (s dimzin)
  "Apply DIMZIN decimal zero-suppression to a fixed-point RTOS string S.
For decimal output only two DIMZIN bits are meaningful (the feet/inch
bits 0-3 are architectural):

  - bit 3 (value 8): suppress trailing zeros — \"12.5000\" -> \"12.5\",
    \"12.0000\" -> \"12\" (a now-empty fraction drops its point);
  - bit 2 (value 4): suppress a leading zero in the integer part —
    \"0.5000\" -> \".5000\", \"-0.5000\" -> \"-.5000\".

DIMZIN 0 (the default) leaves S untouched. autolisp-spec rtos Notes;
system-variables.issue 'Coupling'."
  (let ((suppress-trailing (logbitp 3 dimzin))
        (suppress-leading   (logbitp 2 dimzin))
        (result s))
    ;; Trailing zeros only matter when there is a fractional part.
    (when (and suppress-trailing (find #\. result))
      (setf result (string-right-trim "0" result))
      (when (and (plusp (length result))
                 (char= (char result (1- (length result))) #\.))
        (setf result (subseq result 0 (1- (length result))))))
    (when suppress-leading
      (cond
        ((and (>= (length result) 2)
              (char= (char result 0) #\0)
              (char= (char result 1) #\.))
         (setf result (subseq result 1)))
        ((and (>= (length result) 3)
              (char= (char result 0) #\-)
              (char= (char result 1) #\0)
              (char= (char result 2) #\.))
         (setf result (concatenate 'string "-" (subseq result 2))))))
    result))

(defun %round-half-away (x)
  "X rounded to the nearest integer, halves AWAY from zero -- what AutoCAD
and BricsCAD do in RTOS: (rtos 2.5 4 0) is \"3\\\"\" and (rtos -0.5 2 0) is
\"-1\" on both (probe-results 20260831T130043Z / 20260906T190558Z). CL's
ROUND goes to even, which printed 2.5 as 2 and 0.5 as 0."
  (if (minusp x)
      (- (floor (+ (- x) 1/2)))
      (floor (+ x 1/2))))

(defun %inches->whole-fraction (inches p)
  "Split the non-negative real INCHES into whole units and a reduced
fraction NUMER/DENOM whose denominator is 2^max(0,P) — the AutoCAD
LUPREC-as-power-of-two convention for architectural (mode 4) and
fractional (mode 5) RTOS output (LUPREC 4 => 1/16, LUPREC 8 => 1/256).
Rounds to the nearest 1/DENOM, halves away from zero; rounding that lands
on a full unit carries into WHOLE. Returns (values WHOLE NUMER DENOM);
NUMER is 0 when there is no fractional part. The products shift 1 left by P
in 32 bits: P counts modulo 32 ((rtos 5.3 4 33) is 5 1/2\", as 1). At 31 theirs
overflows, a negative fraction on BricsCAD; 2^31 here (2026-12-22)."
  (let* ((pp (mod (max 0 p) 32))
         (denom (expt 2 pp))
         (ticks (%round-half-away (* (rational inches) denom)))
         (whole (floor ticks denom))
         (numer (- ticks (* whole denom))))
    (if (zerop numer)
        (values whole 0 denom)
        (let ((g (gcd numer denom)))
          (values whole (/ numer g) (/ denom g))))))

(defun %feet-and-inches (neg feet inches-text inches-zero-p dimzin &optional joined)
  "Assemble RTOS feet-and-inches output (modes 3 and 4) per DIMZIN's
feet/inch code, (LOGAND DIMZIN 3), as Autodesk documents it:

  0  suppress zero feet and precisely zero inches
  1  include zero feet and precisely zero inches
  2  include zero feet, suppress zero inches
  3  include zero inches, suppress zero feet

All four are measured on AutoCAD 2022 and BricsCAD V25 (probe-numbers-as-texts.lsp, 2026-12-29):
(rtos 0.5 4 2) => 1/2\", (rtos 100 3 2) => 8'-4\", (rtos 0.0 4 2) => 0\" -- when both would go, the inches
stay. NEG adds a leading `-', which a value that rounds to zero does not get. JOINED: no hyphen after the
feet, as AutoCAD writes them while UNITMODE is 1."
  (let* ((code (logand dimzin 3))
         (feet-zero (zerop feet))
         (show-feet (not (and feet-zero (member code '(0 3)))))
         (show-inches (not (and inches-zero-p (member code '(0 2))))))
    (when (and (not show-feet) (not show-inches))
      (setf show-inches t))              ; never an empty string: 0"
    (with-output-to-string (s)
      (when (and neg (not (and feet-zero inches-zero-p)))
        (write-char #\- s))
      (when show-feet
        (format s "~D'" feet)
        (when (and show-inches (not joined)) (write-char #\- s)))
      (when show-inches
        (format s "~A\"" inches-text)))))

(defun %inch-ticks (size p)
  "The SIZE of a length, a non-negative rational, for RTOS in the engineering mode: (values FEET TICKS PLACES),
TICKS the rest of the inches in units of 10^-PLACES. BricsCAD rounds the whole length, in doubles; AutoCAD the
inches that the feet leave (probe-numbers-as-texts-2.lsp, 2026-12-29)."
  (let* ((places (%double-places (mod size 12) p))
         (scale (expt 10 places)))
    (if (%bricscad-product-dialect-p)
        (let ((ticks (if (< (* size scale) (expt 2 53))
                         (floor (+ (* (coerce size 'double-float) (coerce scale 'double-float)) 0.5d0))
                         (%round-half-away (* size scale)))))
          (multiple-value-bind (feet rest) (floor ticks (* 12 scale)) (values feet rest places)))
        (multiple-value-bind (feet inches) (floor size 12)
          (multiple-value-bind (more rest) (floor (%decimal-ticks inches places) (* 12 scale))
            (values (+ feet more) rest places))))))

(defun %format-engineering-real (n p unitmode &optional (dimzin 0))
  "RTOS mode 3 (engineering): feet and decimal inches. N is a length in
inches; P (LUPREC) is the number of decimal places on the inches part.
The inches are rounded BEFORE the feet are split
off, so 11.999 at P 2 carries into 1'-0\". DIMZIN's decimal bits (8:
trailing zeros, 4: a leading zero) apply to the inches, its feet/inch code
to the assembly (%FEET-AND-INCHES). With UNITMODE 1 no hyphen follows the feet.
The inches have at most the 16 digits of a double (%DOUBLE-PLACES).
Measured: (rtos 17.5 3 2) => 1'-5.5\" under DIMZIN 8, 1'-5.50\" under 0."
  (multiple-value-bind (feet ticks places) (%inch-ticks (abs (rational n)) p)
    (%feet-and-inches (minusp n) feet (%apply-dimzin-decimal (%ticks-text ticks places) dimzin) (zerop ticks) dimzin
                      (eql unitmode 1))))

(defun %format-architectural-real (n p unitmode &optional (dimzin 0))
  "RTOS mode 4 (architectural): feet and fractional inches, the fraction
denominator being 2^P (LUPREC). The inches are `W N/D' with a fraction,
`W' without; a zero W before a fraction is dropped when the feet are
(measured: (rtos 0.5 4 2) => 1/2\", (rtos 123456.789 4 2) =>
10288'-0 3/4\"). With UNITMODE 1 it is the form that can be typed, 1'5-1/2\": a hyphen
before the fraction and none after the feet. DIMZIN's feet/inch code
decides the zero feet / zero inches (%FEET-AND-INCHES). Canonical
AutoCAD example: (rtos 17.5 4 2) => \"1'-5 1/2\\\"\"."
  (multiple-value-bind (total numer denom) (%inches->whole-fraction (abs n) p)
    (multiple-value-bind (feet whole) (floor total 12)
      (let* ((sep (if (and unitmode (plusp unitmode)) "-" " "))
             (show-feet (not (and (zerop feet) (member (logand dimzin 3) '(0 3)))))
             (inches-text
               (cond ((zerop numer) (format nil "~D" whole))
                     ((and (zerop whole) (not show-feet)) (format nil "~D/~D" numer denom))
                     (t (format nil "~D~A~D/~D" whole sep numer denom)))))
        (%feet-and-inches (minusp n) feet inches-text
                          (and (zerop whole) (zerop numer)) dimzin (eql unitmode 1))))))

(defun %format-fractional-real (n p unitmode)
  "RTOS mode 5 (fractional): whole units and a reduced fraction with
denominator 2^P (LUPREC); no feet. Rounds halves away from zero (measured:
(rtos 2.5 5 0) => 3, (rtos -0.5 5 0) => -1). UNITMODE 0 uses a space
between the whole part and the fraction; UNITMODE 1 uses a hyphen (input
form). A zero whole part with a fraction prints as just the fraction.
Canonical AutoCAD example: (rtos 17.5 5 2) => \"17 1/2\"."
  (multiple-value-bind (whole numer denom) (%inches->whole-fraction (abs n) p)
    (let ((sep (if (and unitmode (plusp unitmode)) "-" " ")))
      (with-output-to-string (s)
        (when (and (minusp n) (not (and (zerop whole) (zerop numer))))
          (write-char #\- s))
        (cond
          ((zerop numer) (format s "~D" whole))
          ((zerop whole) (format s "~D/~D" numer denom))
          (t (format s "~D~A~D/~D" whole sep numer denom)))))))

(defun %checked-unit-arguments (mode lowest highest precision operator-name)
  "MODE and PRECISION, the explicit arguments of OPERATOR-NAME (\"rtos\",
\"angtos\"; LOWEST to HIGHEST its modes), once checked as the product does.
Measured 2026-12-22 (probe-catalogue-gaps-2.lsp): AutoCAD 2022 refuses a mode
out of range and a negative precision. BricsCAD V25 / V27 take a mode below
LOWEST, and the precision -1, as omitted -- the sysvar's -- and refuse a
precision of -3. The other dialects keep accepting low modes."
  (let ((upper (string-upcase operator-name)))
    (cond ((and mode (> mode highest)) nil) ; an error on both
          ((and mode (< mode lowest))
           (%divergence "unit-mode" upper "a mode below the first one"
                        "an error" "the mode of the drawing"))
          ((eql precision -1)
           (%divergence "unit-mode" upper "the precision -1"
                        "an error" "the precision of the drawing"))
          ((and precision (> precision 32) (string= operator-name "angtos"))
           (%divergence "unit-mode" upper "a precision above 32" "accepted" "an error"))))
  (case (%vendor-product)
    (:autocad
     (when (and mode (not (<= lowest mode highest)))
       (signal-builtin-argument-error
        :invalid-integer-argument (string-upcase operator-name)
        "bad argument value: ~A mode: ~D" operator-name mode))
     (when (and precision (minusp precision))
       (signal-builtin-argument-error
        :invalid-integer-argument (string-upcase operator-name)
        "bad argument value: ~A precision: ~D" operator-name precision))
     (values mode precision))
    (:bricscad
     (%refuse-unit-mode-above mode highest operator-name)
     ;; ANGTOS takes a precision up to 32 there; RTOS any
     (when (and precision (or (< precision -1)
                              (and (> precision 32) (string= operator-name "angtos"))))
       (signal-builtin-argument-error
        :invalid-integer-argument (string-upcase operator-name)
        "bad argument type <~D> ; expected <INTEGER> at [~A]" precision operator-name))
     (values (and mode (>= mode lowest) mode)
             (and precision (>= precision 0) precision)))
    (t (%refuse-unit-mode-above mode highest operator-name)
       (values mode precision))))

(defun %refuse-unit-mode-above (mode highest operator-name)
  "Signal when the explicit MODE is above HIGHEST, the last documented mode
of OPERATOR-NAME: (rtos 1.0 6) and (rtos 1.0 9), (angtos 1.0 5) and
(angtos 1.0 9) are errors on AutoCAD 2022 and BricsCAD V25 / V26 / V27
(catalogue cases 62, 70; edges on V27 fr_FR 2026-12-13), while mode 0 and
negative modes are accepted (deferred-error-catalogue-strings-numbers)."
  (when (and mode (> mode highest))
    (signal-builtin-argument-error
     :invalid-integer-argument
     (string-upcase operator-name)
     "bad argument type <~D> ; expected <INTEGER> at [~A]"
     mode operator-name)))

(defun %required-options (operator-name &rest options)
  "Signal when one of OPTIONS, (VALUE . GIVEN-P), is an explicit nil: both products refuse (rtos 1.5 nil)
and (angtof \"45\" nil), where the argument may only be left out (probe-numbers-as-texts.lsp, 2026-12-29)."
  (loop for (value . given-p) in options
        when (and given-p (null value)) do (require-int32 value operator-name)))

(defun %call-rtos (number &optional (mode nil mode-p) (precision nil precision-p))
  "RTOS as programs call it: what is given is no nil."
  (%required-options "RTOS" (cons mode mode-p) (cons precision precision-p))
  (builtin-rtos number mode precision))

(defun %call-angtos (angle &optional (mode nil mode-p) (precision nil precision-p))
  "ANGTOS as programs call it."
  (%required-options "ANGTOS" (cons mode mode-p) (cons precision precision-p))
  (builtin-angtos angle mode precision))

(defun %call-angtof (string &optional (mode nil mode-p))
  "ANGTOF as programs call it."
  (%required-options "ANGTOF" (cons mode mode-p))
  (builtin-angtof string mode))

(defun %call-distof (string &optional (mode nil mode-p))
  "DISTOF as programs call it."
  (%required-options "DISTOF" (cons mode mode-p))
  (builtin-distof string mode))

(defun builtin-rtos (number &optional mode precision through-host)
  ;; THROUGH-HOST: RealToString and DIESEL's $(rtos), which follow UNITMODE on BricsCAD too.
  ;; (rtos NUMBER [MODE [PRECISION]]) -> string. We honour every
  ;; documented MODE: 1 (scientific), 2 (decimal), 3 (engineering),
  ;; 4 (architectural), 5 (fractional). The PRECISION argument is
  ;; decimal places for modes 1-3 and the power-of-two fraction
  ;; denominator (2^PRECISION) for modes 4-5, per AutoCAD's LUPREC.
  ;;
  ;; When MODE / PRECISION are omitted, RTOS reads the LUNITS /
  ;; LUPREC system variables (autolisp-spec rtos Notes; AutoCAD
  ;; defaults LUNITS 2, LUPREC 4 match the historic hard-coded
  ;; values, so a host that never sets them is unchanged). The
  ;; decimal result (mode 2) is zero-suppressed per DIMZIN. UNITMODE 1
  ;; selects the form that can be typed for modes 3 to 5, on AutoCAD
  ;; only. system-variables.issue 'Coupling'.
  (require-number number "RTOS")
  (setf mode (%truncated-index mode "RTOS" nil 5)
        precision (%truncated-index precision "RTOS" -1))
  (when mode (require-int32 mode "RTOS"))
  (when precision (require-int32 precision "RTOS"))
  (multiple-value-setq (mode precision)
    (%checked-unit-arguments mode 1 5 precision "rtos"))
  ;; (rtos inf.0 2 2) is "Infinity" (BricsCAD V27, 2026-12-13).
  (when (clautolisp.autolisp-reader:autolisp-infinity-p number)
    (%divergence "number-text" "RTOS" "an infinity" "\"0.0000E+99\"" "\"Infinity\"")
    (return-from builtin-rtos
      (make-autolisp-string
       (cond ((%autocad-product-p)      ; probe-order-of-sorting.lsp, 2026-12-29
              (let ((places (max 0 (or precision (%rtos-units-sysvar "LUPREC" 4)))))
                (format nil "0~A~AE+99" (if (zerop places) "" ".") (make-string places :initial-element #\0))))
             ((minusp number) "-Infinity")
             (t "Infinity")))))
  ;; (rtos nan 2 2) is "NaN", (rtos nan 1 2) "-NaN" (the scientific mode
  ;; shows the sign bit) on BricsCAD V25 / V27.
  (when (%nan-p number)
    (return-from builtin-rtos
      (make-autolisp-string
       (if (and (eql (or mode (%rtos-units-sysvar "LUNITS" 2)) 1)
                (clautolisp.autolisp-reader:autolisp-nan-negative-p number))
           "-NaN"
           "NaN"))))
  (let ((m (or mode (%rtos-units-sysvar "LUNITS" 2)))
        (p (or precision (%rtos-units-sysvar "LUPREC" 4)))
        (dimzin (%rtos-units-sysvar "DIMZIN" 0))
        (unitmode (%rtos-units-sysvar "UNITMODE" 0))
        (n (coerce number 'double-float)))
    (let ((text (%length-text n m p dimzin 0)))
      (when (and (eql unitmode 1) (member m '(3 4 5)))
        (let ((typed (%length-text n m p dimzin 1)))
          (unless (string= text typed)
            (unless through-host (%divergence "number-text" "RTOS" "a length while UNITMODE is 1" "the form that can be typed" "the form that is shown"))
            (when (or through-host (not (%bricscad-product-dialect-p))) (setf text typed)))))
      (make-autolisp-string text))))

(defun %length-text (n m p dimzin unitmode)
  "The text of the double N in the mode M of RTOS with the precision P. What does not fit in 32 bits, the feet of
modes 3 and 4 and the whole part of mode 5, has the scientific form (probe-numbers-as-texts-2.lsp, 2026-12-29)."
  (let ((bricscad (%bricscad-product-dialect-p)) (size (abs (rational n))))
    (flet ((scientific () (%format-scientific-real n p bricscad)))
      (cond ((eql m 1) (%format-scientific-real n p bricscad bricscad))
            ((%past-double-digits-p n) (scientific))
            ((member m '(3 4))
             (cond ((>= size (* 12 (expt 2 31))) (scientific))
                   ((eql m 3) (%format-engineering-real n p unitmode dimzin))
                   (t (%format-architectural-real n p unitmode dimzin))))
            ((eql m 5)
             (cond ((< size (expt 2 31)) (%format-fractional-real n p unitmode))
                   ;; not followed: "-2147483648 -1/0" is no number
                   (t (%divergence "number-text" "RTOS" "2147483648 or more in the fractional mode"
                                   "-2147483648 -1/0" "the scientific form")
                      (scientific))))
            (t (%apply-dimzin-decimal (%format-decimal-real n (%double-places n p)) dimzin))))))

(defun %ticks-text (ticks places)
  "Fixed-point text of TICKS units of 10^-PLACES: (%ticks-text 785 3) => \"0.785\"."
  (if (<= places 0)
      (format nil "~D" ticks)
      (multiple-value-bind (int frac) (floor (abs ticks) (expt 10 places))
        (format nil "~:[~;-~]~D.~v,'0D" (minusp ticks) int places frac))))

(defun %angtos-west-letter ()
  "W, or the product language's: a French AutoCAD prints O (Ouest), measured
(probe-results/autocad/ms-windows/20261003T091920Z); BricsCAD's English run
printed W. The language is EDTIME's, the locale (*EDTIME-LANGUAGE*)."
  (if (eq (%edtime-language) :fr) "O" "W"))

(defun %angtos-second-places (surveyor-p)
  "The most decimals ANGTOS prints of a second: 14 on BricsCAD V25 / V27; on
AutoCAD 2022 13 in mode 1, 9 in the surveyor's mode 4 (2026-12-22)."
  (cond ((not (eq (%vendor-product) :autocad)) 14)
        (surveyor-p 9)
        (t 13)))

(defun %angtos-dms-ticks (degrees p &optional (most-places 14))
  "DEGREES (non-negative) rounded at ANGTOS mode-1 precision P: (values
TICKS UNIT-PER-DEGREE SECOND-DECIMALS), the rounding unit being the degree
(P 0), the minute (P 1-2), the second (P 3-4) or a 10^-(P-4) second (P 5+, to 14 decimals; 13 on
AutoCAD 2022: %ANGTOS-SECOND-PLACES)."
  (cond ((<= p 0) (values (%round-half-away (rational degrees)) 1 0))
        ((<= p 2) (values (%round-half-away (* (rational degrees) 60)) 60 0))
        ((<= p 4) (values (%round-half-away (* (rational degrees) 3600)) 3600 0))
        (t (let ((k (min (- p 4) most-places)))
             (values (%round-half-away (* (rational degrees) 3600 (expt 10 k)))
                     (* 3600 (expt 10 k)) k)))))

(defun %angtos-dms-text (ticks unit k)
  "Degrees/minutes/seconds text of TICKS units (see %ANGTOS-DMS-TICKS).
Zero minutes and seconds are kept -- 45d0'0\" -- as measured; the seconds
carry K decimals (45d0'0.00\" at precision 6)."
  (multiple-value-bind (d rest) (floor ticks unit)
    (case unit
      (1 (format nil "~Dd" d))
      (60 (format nil "~Dd~D'" d rest))
      (t (multiple-value-bind (m s-ticks) (floor rest (/ unit 60))
           (format nil "~Dd~D'~A\"" d m (%ticks-text s-ticks k)))))))

(defun %angtos-surveyor (degrees radians p unitmode)
  "ANGTOS mode 4: a bearing, N/S then the angle off that axis then E/W, of DEGREES, from 0 to 360, or RADIANS.
A direction that is a cardinal at precision P > 0 is its letter
alone -- E, N, W -- but at precision 0 the full form stays (N 90d E for 0):
both measured, on AutoCAD and BricsCAD. UNITMODE 1 drops the blanks.
AutoCAD rounds the angle off the axis, found in radians, in the quadrant of the direction: 89.9 is N 0d E and 90 N 0d W.
BricsCAD rounds the direction first: 90.1 and 89.9 are both N 0d E, 359.9 is N 90d E; and it keeps the
blanks in the cardinals of the precision 0 (probe-numbers-as-texts-2.lsp, 2026-12-29)."
  (let ((bricscad (%bricscad-product-dialect-p)) (places (%angtos-second-places t)) (joined (eql unitmode 1)))
    (multiple-value-bind (turned unit k) (%angtos-dms-ticks degrees p places)
      (let* ((from (if bricscad (/ (mod turned (* 360 unit)) unit) degrees))
             (north (if bricscad (or (< from 180) (zerop from)) (< from 180)))
             (east (if bricscad (or (<= from 90) (>= from 270)) (or (< from 90) (>= from 270))))
             (off (if bricscad
                      (abs (- (if north 90 270) from))
                      (rational (/ (* (abs (- radians (* pi (if north 0.5d0 1.5d0)))) 180d0) pi))))
             (ticks (if bricscad (* off unit) (values (%angtos-dms-ticks off p places))))
             (ns (if north "N" "S"))
             (ew (if east "E" (%angtos-west-letter)))
             (cardinal (or (zerop ticks) (= ticks (* 90 unit)))))
        (cond ((and (plusp p) (zerop ticks)) ns)
              ((and (plusp p) cardinal) ew)
              (t (format nil (if (and joined (not (and bricscad cardinal))) "~A~A~A" "~A ~A ~A")
                         ns (%angtos-dms-text ticks unit k) ew)))))))

(defun %angle-in-turns (angle)
  "ANGLE, a great one on AutoCAD without its whole turns, with the error that a count of turns in double precision brings; from
1e16 on it is 0 there (AutoCAD 2022: probe-order-of-sorting.lsp, 2026-12-29)."
  (if (or (< (abs angle) 1d6) (not (%autocad-product-p)))
      angle
      (let ((turns (/ angle (* 2 pi))))
        (if (>= (abs angle) 1d16) 0.0d0 (* 2 pi (- turns (ffloor turns)))))))

(defun builtin-angtos (angle &optional mode precision unturned)
  ;; (angtos ANGLE [MODE [PRECISION]]) -> string. MODE and PRECISION default
  ;; to AUNITS and AUPREC. Modes, measured on AutoCAD 2022 and BricsCAD
  ;; (probe-results 20261003T091920Z / 20261003T092024Z, 80 cases each,
  ;; identical but for the West letter):
  ;;   0 decimal degrees  45        1 deg/min/sec  45d0'0.00"
  ;;   2 grads            50g       3 radians      0.79r
  ;;   4 surveyor         N 45d E   (E / N / W alone when exactly cardinal)
  ;; The angle is taken from ANGBASE, in the direction of ANGDIR, modulo
  ;; 2 pi (probe-numbers-as-texts.lsp, 2026-12-29); UNTURNED, for DIESEL on
  ;; BricsCAD, takes it as it is. DIMZIN's decimal bits apply to modes
  ;; 0, 2, 3 (the run had DIMZIN 8: 45, not 45.00); mode 1 and 4 keep their
  ;; zero minutes and seconds. angtos-modes-wrong: this used to print mode 0
  ;; in RADIANS and fold 1-4 into decimal degrees.
  (require-number angle "ANGTOS")
  (setf mode (%truncated-index mode "ANGTOS" nil 4)
        precision (%truncated-index precision "ANGTOS" -1 32))
  (when mode (require-int32 mode "ANGTOS"))
  (when precision (require-int32 precision "ANGTOS"))
  (multiple-value-setq (mode precision)
    (%checked-unit-arguments mode 0 4 precision "angtos"))
  ;; (angtos nan 0 2) is "0" on BricsCAD V25 / V27.
  (when (%nan-p angle)
    (return-from builtin-angtos (make-autolisp-string "0")))
  (when (and (floatp angle) (clautolisp.autolisp-reader:autolisp-infinity-p angle))
    (%divergence "number-text" "ANGTOS" "an infinity" "the angle 0" "\"NaN\"")
    (when (%bricscad-product-p)
      (return-from builtin-angtos
        (make-autolisp-string (case (or mode (%rtos-units-sysvar "AUNITS" 0)) (2 "NaNg") (3 "NaNr") (4 "W") (t "NaN")))))
    (setf angle 0.0d0))
  (let* ((m (or mode (%rtos-units-sysvar "AUNITS" 0)))
         (p (max 0 (or precision (%rtos-units-sysvar "AUPREC" 0))))
         (dimzin (%rtos-units-sysvar "DIMZIN" 0))
         (unitmode (%rtos-units-sysvar "UNITMODE" 0))
         (angle (coerce angle 'double-float)))
    (multiple-value-bind (base sign) (%angle-origin)
      (make-autolisp-string
       (%angle-text (if unturned angle (%angle-in-turns (* sign (- angle base)))) m p
                    (%angle-zero-code dimzin m) unitmode)))))

(defun %angle-origin ()
  "Where the angles of ANGTOS and ANGTOF are measured from and which way: (values ANGBASE SIGN), SIGN -1 when
ANGDIR says clockwise."
  (let ((base (let ((host (ignore-errors (current-evaluation-host))))
                (and host (ignore-errors (host-getvar (%sysvar-host host) "ANGBASE"))))))
    (values (if (realp base) (coerce base 'double-float) 0d0)
            (if (eql 1 (%rtos-units-sysvar "ANGDIR" 0)) -1 1))))

(defun %angle-zero-code (dimzin mode)
  "DIMZIN for ANGTOS: BricsCAD takes its bits 1 and 2 as well as 4 and 8, for a zero before the point and for those
at the end; AutoCAD only 4 and 8 (probe-numbers-as-texts.lsp, 2026-12-29)."
  (let ((more (logior (if (logbitp 0 dimzin) 4 0) (if (logbitp 1 dimzin) 8 0))))
    (when (and (member mode '(0 2 3)) (plusp (logandc2 more dimzin)))
      (%divergence "number-text" "ANGTOS" (format nil "DIMZIN ~D" dimzin) "every zero is written" "it suppresses zeros"))
    (if (%bricscad-product-dialect-p) (logior dimzin more) dimzin)))

(defun %angle-text (angle m p dimzin unitmode)
  "The text of ANGLE, in radians, in the mode M of ANGTOS with the precision P. What rounds to a whole turn is 0 on
AutoCAD in degrees, 360 on BricsCAD."
  (let* ((two-pi (* 2 (rational pi)))
         (rad (mod (rational (coerce angle 'double-float)) two-pi))
         ;; in doubles, as both products: 2.5 degrees are exactly that, 314.5 a little less
         (degrees (rational (/ (* (coerce rad 'double-float) 180d0) pi)))
         (bricscad (%bricscad-product-dialect-p)))
    (flet ((decimal (x suffix &optional turn)
             (let* ((places (%double-places x p)) (ticks (%decimal-ticks x places)))
               (when (and turn (not bricscad) (= ticks (* turn (expt 10 places)))) (setf ticks 0))
               (concatenate 'string
                            (%apply-dimzin-decimal (%ticks-text ticks places) dimzin)
                            suffix))))
      (case m
        (1 (multiple-value-bind (ticks unit k) (%angtos-dms-ticks degrees p (%angtos-second-places nil))
             (%angtos-dms-text (if (and (not bricscad) (= ticks (* 360 unit))) 0 ticks) unit k)))
        (2 (decimal (* degrees 10/9) "g"))
        (3 (decimal rad "r"))
        (4 (%angtos-surveyor degrees (coerce rad 'double-float) p unitmode))
        (otherwise (decimal degrees "" 360))))))

(defun %listed-length (value mode precision)
  "VALUE as LIST writes it: with the zero feet and inches, and every decimal."
  (let ((n (coerce value 'double-float)))
    (case mode
      (1 (%format-scientific-real n precision))
      (3 (%format-engineering-real n precision 0 1))
      (4 (%format-architectural-real n precision 0 1))
      (5 (%format-fractional-real n precision 0))
      (t nil))))

(setf clautolisp.autolisp-host:*linear-text-function* '%listed-length
      clautolisp.autolisp-host:*angular-text-function* (lambda (angle mode precision) (%angle-text angle mode precision 0 0)))

(defun %split-angle-number (text start)
  "The number of TEXT at START, signs and exponent included: (values NUMBER END WHOLE-P), or NIL. Several signs are
read, --45 is 45."
  (let ((i start) (n (length text)) (sign 1) (value 0) (digits 0) (scale 0) (whole t))
    (flet ((digit () (and (< i n) (digit-char-p (char text i)))))
      (loop while (and (< i n) (find (char text i) "+-"))
            do (when (char= #\- (char text i)) (setf sign (- sign))) (incf i))
      (loop for d = (digit) while d do (setf value (+ (* 10 value) d)) (incf digits) (incf i))
      (when (and (< i n) (char= #\. (char text i)))
        (setf whole nil) (incf i)
        (loop for d = (digit) while d do (setf value (+ (* 10 value) d)) (incf digits) (incf scale) (incf i)))
      (when (plusp digits)
        ;; an exponent: e, a sign, digits
        (let ((j (1+ i)))
          (when (and (< i n) (char-equal #\e (char text i)))
            (let ((negative (and (< j n) (char= #\- (char text j)))) (power 0) (seen nil))
              (when (and (< j n) (find (char text j) "+-")) (incf j))
              (loop while (and (< j n) (digit-char-p (char text j)))
                    do (setf power (+ (* 10 power) (digit-char-p (char text j))) seen t) (incf j))
              (when (and seen (< power 400))
                (setf i j whole nil scale (if negative (+ scale power) (- scale power)))))))
        (values (* sign value (expt 10 (- scale))) i whole)))))

(defun %without-blanks-in-angle (text bearing-p)
  "TEXT, an angle with marks -- in a bearing with BEARING-P --, without the blanks that the product allows: after a sign at
the start on both, on AutoCAD also after a mark, before the last number, 45d30' 15\", on BricsCAD before a mark of degrees
that stands alone, 45 d (probe-diesel-errors.lsp, 2026-12-29)."
  (let* ((start (if (and (plusp (length text)) (find (char text 0) "+-")) 1 0))
         (body (if (plusp start) (string-left-trim " " (subseq text 1)) text))
         (blank (position-if (lambda (c) (find c '(#\Space #\Tab))) body))
         (after (and blank (plusp blank) (position-if-not (lambda (c) (find c '(#\Space #\Tab))) body :start blank)))
         (rest (and after (subseq body after))))
    (flet ((mark-p (c) (find c "dD'\"")))
      (cond ((null after))
            ((and (mark-p (char body (1- blank))) (< 1 (length rest)) (= (1- (length rest)) (or (position-if #'mark-p rest) -1)))
             (%divergence "number-text" "ANGTOF" "a blank after a mark, 45d 30'" "it is read" "nil")
             (unless (%bricscad-product-dialect-p) (setf body (concatenate 'string (subseq body 0 blank) rest))))
            ((and (string-equal rest "d") (not bearing-p) (every (lambda (c) (find c " .0123456789")) (subseq body 0 after)))
             (%divergence "number-text" "ANGTOF" "a blank before a mark, 45 d" "nil" "it is read")
             (when (%bricscad-product-dialect-p) (setf body (concatenate 'string (subseq body 0 blank) rest))))))
    (concatenate 'string (subseq text 0 start) body)))

(defun %degrees-of-marks (text &optional bearing-p &aux (text (%without-blanks-in-angle text bearing-p)))
  "The degrees of TEXT, numbers with the marks d ' and \", in that order and each at most once: 45d30'15.5\", 45', .5d.
Only the last number may have a fraction. NIL for anything else. The later ones may have a sign on AutoCAD:
45d-30' is 44.5, nil on BricsCAD."
  (let ((at 0) (total 0) (sign 1) (last-whole t) (marks '((#\d . 1) (#\' . 60) (#\" . 3600))))
    (loop
      (when (>= at (length text)) (return (and (plusp at) (* sign total))))
      (let ((signed (find (char text at) "+-")) (first (zerop at)))
        (multiple-value-bind (number end whole) (%split-angle-number text at)
          (let ((mark (and number (< end (length text))
                           (member (if (and (%bricscad-product-dialect-p) (char= (code-char 176) (char text end)))
                                       #\d
                                       (char text end))
                                   marks :key #'car :test #'char-equal))))
            (unless (and mark last-whole) (return nil))
            (when (and signed (not first))
              (%divergence "number-text" "ANGTOF" "a sign before the minutes or the seconds" "it is read" "nil")
              (when (%bricscad-product-dialect-p) (return nil)))
            (incf total (/ number (cdr (first mark))))
            (setf last-whole whole at (1+ end) marks (rest mark))
            ;; the minutes of a negative angle go on in its direction, -0d30' too
            (when (and first (oddp (count #\- text :end (position-if (lambda (c) (find c ".0123456789")) text))))
              (setf sign -1 total (- total)))))))))

(defun %angle-of-bearing (text mode)
  "The degrees from the east of the bearing TEXT -- N45d30'E, n 45 e, W --, or NIL. A number without a mark is in
the units of MODE on AutoCAD, in degrees on BricsCAD."
  (let* ((n (length text)) (west (char (%angtos-west-letter) 0)))
    (labels ((west-p (c)
               (or (char-equal c west) (and (char-equal c #\W) (not (eq (%vendor-product) :autocad)))))
             (body-degrees (body)
               (multiple-value-bind (number end) (%split-angle-number body 0)
                 (cond ((or (null number) (< end (length body))) (%degrees-of-marks body t))
                       ((not (member mode '(2 3))) number)
                       (t (%divergence "number-text" "ANGTOF" "a bearing without marks in grads or radians"
                                       "its number is in these units" "it is in degrees")
                          (if (%bricscad-product-dialect-p) number (%mode-degrees number mode)))))))
      (cond ((= n 1)
             (let ((c (char text 0)))
               (cond ((char-equal c #\E) 0) ((char-equal c #\N) 90) ((west-p c) 180) ((char-equal c #\S) 270))))
            ((and (> n 2) (find (char text 0) "NS" :test #'char-equal)
                  (or (char-equal #\E (char text (1- n))) (west-p (char text (1- n)))))
             (let* ((from (if (char= #\Space (char text 1)) 2 1))
                    (to (if (char= #\Space (char text (- n 2))) (- n 2) (1- n)))
                    (off (and (< from to) (body-degrees (subseq text from to))))
                    (north (char-equal #\N (char text 0)))
                    (east (char-equal #\E (char text (1- n)))))
               (when (and off (<= (abs off) 90))
                 (if (eq north east) (- (if north 90 270) off) (+ (if north 90 270) off)))))))))

(defun %mode-degrees (number mode)
  "NUMBER, in the units of the MODE of ANGTOF, in degrees."
  (case mode
    (2 (* number 9/10))
    (3 (* number (/ 180 (rational pi))))
    (t number)))

(defun %degrees-of-text (text mode)
  "The degrees of the angle TEXT, or NIL. Whatever MODE is, a text may have marks of degrees, minutes and seconds,
g for grads, r for radians, or be a bearing: MODE is for a number alone (probe-numbers-as-texts.lsp, 2026-12-29)."
  (or (%angle-of-bearing text mode)
      (multiple-value-bind (number end) (%split-angle-number text 0)
        (let ((rest (if number (subseq text end) "")))
          (when (and (%bricscad-product-dialect-p) (member (string-left-trim " " rest) '("g" "r") :test #'string-equal))
            (setf rest (string-left-trim " " rest)))
          (cond ((null number) nil)
                ((string= rest "") (%mode-degrees number mode))
                ((string-equal rest "g") (%mode-degrees number 2))
                ((string-equal rest "r") (%mode-degrees number 3)))))
      (%degrees-of-marks text)))

(defun %angle-of-text (text mode)
  "The radians of the angle TEXT, from 0 to 2 pi, or NIL: from ANGBASE in the direction of ANGDIR. AutoCAD also
reads < before it, << before degrees and <<< before the units of MODE; the last two are from the east
counterclockwise."
  (let* ((blanks '(#\Space #\Tab #\Newline #\Return))
         ;; a blank before an angle with marks, not before a mere number: nil on AutoCAD
         (refused (and (plusp (length text)) (find (char text 0) blanks) (not (%bricscad-product-dialect-p))
                       (find-if (lambda (c) (find c "dD'\"")) text) (find (char (string-left-trim blanks text) 0) "+-.0123456789")))
         (text (string-trim blanks text))
         (angles (or (position #\< text :test-not #'char=) (length text)))
         (rest (string-left-trim blanks (subseq text angles))))
    (when (plusp angles)
      (%divergence "number-text" "ANGTOF" "an angle after <" "it is read" "nil")
      (when (or (%bricscad-product-dialect-p) (> angles 3)) (return-from %angle-of-text nil)))
    (when refused
      (%divergence "number-text" "ANGTOF" "a blank before an angle with marks" "nil" "it is read")
      (return-from %angle-of-text nil))
    (let ((degrees (if (= angles 2)
                       ;; degrees, whatever follows the number
                       (multiple-value-bind (number end) (%split-angle-number rest 0)
                         (if (and number (or (= end (length rest))
                                             (member (subseq rest end) '("g" "r") :test #'string-equal)))
                             number
                             (%degrees-of-marks rest)))
                       (%degrees-of-text rest mode))))
      (when (and degrees (>= (abs degrees) (expt 2 31)))
        (%divergence "number-text" "ANGTOF" "2147483648 degrees or more" "nil" "the angle")
        (unless (%bricscad-product-dialect-p) (setf degrees nil)))
      (when degrees
        (multiple-value-bind (base sign) (if (> angles 1) (values 0d0 1) (%angle-origin))
          (let* ((two-pi (* 2 pi))
                 (angle (coerce (* (mod degrees 360) (/ (rational pi) 180)) 'double-float))
                 (turned (+ base (* sign angle))))
            (cond ((and (<= 0 turned) (< turned two-pi)) turned)
                  (t (let ((within (coerce (mod (rational turned) (rational two-pi)) 'double-float)))
                       ;; no noise for a whole turn
                       (if (or (< within 1d-14) (< (- two-pi within) 1d-14)) 0d0 within))))))))))

(defun builtin-angtof (string &optional mode)
  ;; (angtof STRING [MODE]) -> radians, or nil. ANGTOS's complement: MODE
  ;; (default AUNITS) is 0 decimal degrees, 1 deg/min/sec, 2 grads, 3 radians,
  ;; 4 surveyor, the units of a number that has none (%DEGREES-OF-TEXT).
  ;; A mode outside 0 to 4 is an error on both products
  ;; (probe-catalogue-gaps-5.lsp).
  (when (and mode (not (<= 0 (require-int32 (%truncated-index mode "ANGTOF" 0 4) "ANGTOF") 4)))
    (signal-builtin-argument-error
     :invalid-integer-argument "ANGTOF"
     "bad argument type <~D> ; expected <INTEGER> at [angtof]" mode))
  (%angle-of-text (autolisp-string-value (require-string string "ANGTOF"))
                  (if mode
                      (require-int32 (%truncated-index mode "ANGTOF" 0 4) "ANGTOF")
                      (%rtos-units-sysvar "AUNITS" 0))))

(defun builtin-distof (string &optional mode)
  ;; (distof STRING [MODE]) -> real, or nil. MODE takes the LUNITS values and
  ;; defaults to LUNITS (autolisp-spec distof Notes): 1-2 decimal / scientific,
  ;; 3 and 4 feet-and-inches (engineering and architectural forms accepted
  ;; alike), 5 fractional. The complement of RTOS: (distof (rtos x m p) m)
  ;; gives x back to the printed precision. system-variables.issue.
  ;;
  ;; AutoCAD reads feet and inches in modes 3 and 4 only, nil in the others;
  ;; BricsCAD in every mode. What texts are read: PARSE-AUTOLISP-DISTANCE.
  ;; clautolisp follows AutoCAD except under a BricsCAD dialect.
  (let* ((text (autolisp-string-value (require-string string "DISTOF")))
         (m (if mode
                (require-int32 (%truncated-index mode "DISTOF") "DISTOF")
                (%rtos-units-sysvar "LUNITS" 2)))
         (bricscad (%bricscad-product-dialect-p))
         (known (<= 1 m 5))
         (number (clautolisp.autolisp-runtime:parse-autolisp-distance text 5 :bricscad bricscad))
         (length (or number (clautolisp.autolisp-runtime:parse-autolisp-distance text 4 :bricscad bricscad))))
    (cond ((and mode (not known))
           (when length
             (%divergence "unit-mode" "DISTOF" "a mode outside 1 to 5"
                          "an error" "the text read all the same")))
          ((and length (not number) (not (member m '(3 4))))
           (%divergence "unit-mode" "DISTOF" "feet or inches and a mode without them"
                        "nil" "the distance"))
          ((not (eql length (clautolisp.autolisp-runtime:parse-autolisp-distance text 4 :bricscad (not bricscad))))
           (flet ((answer (value) (if value (autolisp-string-value (builtin-vl-prin1-to-string value)) "nil")))
             (let ((other (clautolisp.autolisp-runtime:parse-autolisp-distance text 4 :bricscad (not bricscad))))
               (%divergence "number-text" "DISTOF" (format nil "~S" text)
                            (answer (if bricscad other length)) (answer (if bricscad length other)))))))
    ;; An explicit mode outside 1 to 5: AutoCAD refuses it. BricsCAD reads the
    ;; text all the same, and complains of the mode when it cannot: catalogue
    ;; case 67, (distof "1" 9) is 1.0 but (distof "x" 9) an error.
    (when (and mode (not known))
      (cond ((%autocad-dialect-p)
             (signal-builtin-argument-error
              :invalid-integer-argument "DISTOF"
              "bad argument value: distof mode: ~D" mode))
            ((and bricscad (null length))
             (signal-builtin-argument-error
              :invalid-integer-argument "DISTOF"
              "bad argument type <~D> ; expected <INTEGER> at [distof]" mode))))
    (cond ((and bricscad (null length) (%diesel-numeric-text-p (string-trim '(#\Space #\Tab) text)))
           (parse-autolisp-real (string-trim '(#\Space #\Tab) text))) ; 1e400 is Infinity there
          ((or bricscad (member m '(3 4))) length)
          (t number))))

(defun %host-sysvar-integer (host name &optional (default 0))
  "Fetch an integer-valued sysvar from HOST as a CL integer, returning
DEFAULT when HOST is nil, the sysvar is absent or non-integer, or the
host does not support getvar (e.g. a host-less unit-test context).
Companion to %HOST-SYSVAR-STRING."
  (let ((raw (and host (ignore-errors (host-getvar (%sysvar-host host) name)))))
    (if (integerp raw) raw default)))

(defun builtin-snvalid (string &optional (flag nil flag-p))
  "(snvalid name [flag]); AutoCAD leaves ERRNO 1 when the name is not valid."
  (or (if flag-p (%valid-symbol-name-p string flag) (%valid-symbol-name-p string))
      (errno-and-return (if (eq :autocad (%vendor-product)) 1 nil) nil)))

(defun %valid-symbol-name-p (string &optional (flag nil flag-p))
  ;; (snvalid STRING [FLAG]) -> T when STRING is a valid symbol-table
  ;; name, nil otherwise. The rules track the EXTNAMES sysvar (see the
  ;; SNVALID / EXTNAMES entries in the spec, and
  ;; issues/closed/system-variables.issue "Coupling"):
  ;;   EXTNAMES = 1 (default): extended naming — every character is
  ;;     accepted except the reserved set  < > / \ " : ? * | , = ` ;
  ;;     (spaces ARE allowed); FLAG with the 1 bit set additionally
  ;;     permits the vertical bar "|" (xref-dependent names).
  ;;   EXTNAMES = 0: restrictive R14 naming — only A-Z 0-9 $ _ - .
  ;; A name is never valid when empty.
  (let* ((value (autolisp-string-value (require-string string "SNVALID")))
         (extnames (%host-sysvar-integer (ignore-errors (current-evaluation-host))
                                         "EXTNAMES" 1))
         (permit-bar nil))
    ;; The flag is an integer. nil is taken by AutoCAD alone, a real by BricsCAD alone (probe-string-functions.lsp).
    (when flag-p
      (setf flag (%truncated-index flag "SNVALID"))
      (unless flag
        (%divergence "nil-argument" "SNVALID" "nil for the flag" "as without one" "an error"))
      (when (or flag (%bricscad-product-p)) (setf permit-bar (logbitp 0 (require-int32 flag "SNVALID")))))
    (cond
      ((zerop (length value)) nil)
      ;; the bar stands between two names, never at an end
      ((or (char= #\| (char value 0)) (char= #\| (char value (1- (length value))))) nil)
      ((eql extnames 0)
       (if (every (lambda (c) (or (alphanumericp c) (find c "$_-"))) value)
           (autolisp-true)
           nil))
      (t
       (let ((reserved (if permit-bar "<>/\\\":?*,=`;" "<>/\\\":?*|,=`;")))
         ;; nor characters of control, nor a blank at either end (probe-valid-names.lsp)
         (if (or (find-if (lambda (c) (or (< (char-code c) 32) (find c reserved))) value)
                 (char= #\Space (char value 0)) (char= #\Space (char value (1- (length value)))))
             nil
             (autolisp-true)))))))

(defun builtin-xstrcase (string)
  ;; STRCASE in capitals, of one argument only (probe-split-file-names.lsp).
  (builtin-strcase string))

(defun wcmatch-pattern-p (text pattern)
  "WCMATCH of the product of the dialect (autolisp-runtime/source/wildcards.lisp)."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (product (and dialect (ignore-errors (clautolisp.autolisp-reader:autolisp-dialect-product dialect))))
         (matched (wcmatch-p text pattern :product product)))
    (when (and (find #\[ pattern)
               (not (eq (and matched t) (and (wcmatch-p text pattern :product (if (eq :bricscad product) :autocad :bricscad)) t))))
      (%divergence "wildcard-class" "WCMATCH" "brackets that begin with ] or are not closed" "] is one of the characters, an open class matches nothing"
                   "the first ] closes them, an open class ends with the pattern"))
    matched))

(defun builtin-wcmatch (string pattern)
  (let ((s (autolisp-string-value (require-string string "WCMATCH")))
        (p (autolisp-string-value (require-string pattern "WCMATCH"))))
    (if (wcmatch-pattern-p s p) (autolisp-true) nil)))

;;; --- Geometry ------------------------------------------------------

(defun builtin-inters (p1 p2 p3 p4 &optional (within-segments-p nil flag-p))
  ;; (inters P1 P2 P3 P4 [FLAG]) -> point or nil. If FLAG is supplied
  ;; as nil, intersection may lie outside the segments. Default is to
  ;; require that the point lies on both segments. (A BOUNDP of the lexical
  ;; variable kept the flag from ever being seen: catalogue case 273.)
  (require-proper-list p1 "INTERS")
  (require-proper-list p2 "INTERS")
  (require-proper-list p3 "INTERS")
  (require-proper-list p4 "INTERS")
  (let* ((require-within (if flag-p
                             (autolisp-true-p within-segments-p)
                             t))
         (x1 (coerce (require-number (nth 0 p1) "INTERS") 'double-float))
         (y1 (coerce (require-number (nth 1 p1) "INTERS") 'double-float))
         (x2 (coerce (require-number (nth 0 p2) "INTERS") 'double-float))
         (y2 (coerce (require-number (nth 1 p2) "INTERS") 'double-float))
         (x3 (coerce (require-number (nth 0 p3) "INTERS") 'double-float))
         (y3 (coerce (require-number (nth 1 p3) "INTERS") 'double-float))
         (x4 (coerce (require-number (nth 0 p4) "INTERS") 'double-float))
         (y4 (coerce (require-number (nth 1 p4) "INTERS") 'double-float))
         (denom (- (* (- x1 x2) (- y3 y4))
                   (* (- y1 y2) (- x3 x4)))))
    (when (zerop denom) (return-from builtin-inters nil))
    (let* ((t-num (- (* (- x1 x3) (- y3 y4))
                     (* (- y1 y3) (- x3 x4))))
           (u-num (- (* (- x1 x3) (- y1 y2))
                     (* (- y1 y3) (- x1 x2))))
           (tt (/ t-num denom))
           (uu (/ u-num denom))
           (px (+ x1 (* tt (- x2 x1))))
           (py (+ y1 (* tt (- y2 y1)))))
      ;; With a 2D point among the four, on both products, the lines cross in the
      ;; XY plane and the point is 2D; with 3D points only, they must meet in
      ;; space, and the point has their Z (probe-catalogue-gaps-7.lsp).
      (flet ((z (a b at)
               (let ((za (coerce (require-number (third a) "INTERS") 'double-float))
                     (zb (coerce (require-number (third b) "INTERS") 'double-float)))
                 (+ za (* at (- zb za))))))
        (cond
          ((not (or (not require-within)
                    ;; BricsCAD takes a point 1e-10 past an end
                    (flet ((on-p (at xa ya xb yb)
                             (let ((slack (if (%bricscad-product-p) (/ 1d-10 (max 1d-10 (abs (- xb xa)) (abs (- yb ya)))) 0d0)))
                               (<= (- slack) at (+ 1d0 slack)))))
                      (and (on-p tt x1 y1 x2 y2) (on-p uu x3 y3 x4 y4)))))
           nil)
          ((notevery #'cddr (list p1 p2 p3 p4)) (list px py))
          (t (let ((z1 (z p1 p2 tt)) (z2 (z p3 p4 uu)))
               (and (<= (abs (- z1 z2)) (* 1d-8 (max 1d0 (abs z1) (abs z2))))
                    (list px py z1)))))))))

;;; --- Predicate helpers --------------------------------------------

(defun builtin-atoms-family (format-flag &optional symbol-list)
  ;; (atoms-family FORMAT [LIST]) -> list of names of currently-bound
  ;; symbols. FORMAT 0 = symbols, 1 = strings. With LIST, the return
  ;; is restricted to the supplied names; unbound names map to nil.
  ;; 2 gives strings as 1 does, on AutoCAD 2022 and BricsCAD V25 / V26
  ;; (catalogue case 216), so does 3; -1 on BricsCAD alone (probe-evaluation-2.lsp, 2026-12-30).
  (let ((format (let ((flag (require-int32 (%truncated-index format-flag "ATOMS-FAMILY") "ATOMS-FAMILY")))
                  (when (minusp flag)
                    (%divergence "only-argument" "ATOMS-FAMILY" "a format below 0" "an error" "strings"))
                  (if (or (< 1 flag) (and (minusp flag) (%bricscad-product-p))) 1 flag)))
        (filter symbol-list))
    (when filter (require-proper-list filter "ATOMS-FAMILY"))
    (labels ((render (name)
               (cond
                 ((zerop format) (intern-autolisp-symbol name))
                 ((= format 1) (make-autolisp-string name))
                 (t (signal-builtin-argument-error
                     :invalid-number-argument
                     "ATOMS-FAMILY"
                     "ATOMS-FAMILY format flag must be 0 or 1, got ~S."
                     format-flag)))))
      (cond
        (filter
         (mapcar (lambda (sym)
                   (let* ((name (cond
                                  ((typep sym 'autolisp-string)
                                   (autolisp-string-value sym))
                                  (t (signal-builtin-argument-error
                                      :invalid-symbol-argument
                                      "ATOMS-FAMILY"
                                      "ATOMS-FAMILY list element must be a string, got ~S."
                                      sym))))
                          ;; Names given as STRINGS are matched case-insensitively,
                          ;; as AutoCAD and BricsCAD both do: (atoms-family 1
                          ;; '("com_way")) finds a function the reader stored as
                          ;; COM_WAY. The exact name first, so a symbol interned
                          ;; under :preserve still wins over a folded homonym.
                          (resolved (some #'clautolisp.autolisp-runtime:find-autolisp-symbol
                                          (list name (string-upcase name) (string-downcase name)))))
                     (if (and resolved
                              (clautolisp.autolisp-runtime:autolisp-symbol-value-bound-p resolved))
                         (render (autolisp-symbol-name resolved))
                         nil)))
                 filter))
        (t
         (let ((result '()))
           (maphash (lambda (name sym)
                      (when (clautolisp.autolisp-runtime:autolisp-symbol-value-bound-p sym)
                        (push (render name) result)))
                    clautolisp.autolisp-runtime.internal::*autolisp-symbol-table*)
           (nreverse result)))))))

;;; --- Tracing / help (stubs that maintain identity) -----------------

(defun builtin-setfunhelp (function-name &rest texts)
  ;; (setfunhelp "C:NAME" [HELPFILE [TOPIC [COMMAND]]]) -> the name. No help
  ;; is shown here: the arguments are checked, and that is all.
  (cond
    ((typep function-name 'autolisp-symbol) function-name)
    (t
     (let ((name (autolisp-string-value (require-string function-name "SETFUNHELP"))))
       (dolist (text texts) (require-string text "SETFUNHELP"))
       (unless (and (<= 2 (length name)) (string-equal "C:" name :end2 2))
         (%divergence "host-answer" "SETFUNHELP" "a name without C:" "an error" "the name")
         (unless (%bricscad-product-p)
           (signal-builtin-argument-error :invalid-symbol-argument "SETFUNHELP" "SETFUNHELP expects the name of a command, C:..., got ~S." name)))
       function-name))))

(defun builtin-initcommandversion (&optional version)
  "(initcommandversion [version]): the next command asks its questions as its VERSION did. T."
  (unless (or (null version) (integerp version))
    (%divergence "command-version" "INITCOMMANDVERSION" "a version that is no integer" "T" "an error")
    (when (%bricscad-printer-p)
      (signal-builtin-argument-error :invalid-integer-argument "INITCOMMANDVERSION"
                                     "INITCOMMANDVERSION expects an integer, got ~S." version)))
  (host-initcommandversion (current-evaluation-host) (and (integerp version) version))
  (autolisp-true))

;;; --- source-aware-defun-documentation (clautolisp-only) -----------

(defun %resolve-documentation-symbol (arg builtin-name)
  "Coerce ARG (an autolisp-symbol or autolisp-string) to an
autolisp-symbol whose binding cell carries the doc. Used by the
CLAUTOLISP-DOCUMENTATION{,-KIND} builtins."
  (cond
    ((typep arg 'autolisp-symbol) arg)
    ((typep arg 'autolisp-string)
     (intern-autolisp-symbol (autolisp-string-value arg)))
    (t
     (signal-builtin-argument-error
      :invalid-symbol-argument
      builtin-name
      "~A expects a symbol or string, got ~S."
      builtin-name arg))))

(defun builtin-clautolisp-documentation (name)
  ;; (clautolisp-documentation NAME) -> string | nil
  ;; Walks the current dynamic frame chain like value lookup and
  ;; returns the doc-string of the innermost binding for NAME.
  ;; Returns nil when the binding carries no doc OR no binding
  ;; exists. NAME is coerced to its uppercased symbol name.
  (let* ((sym (%resolve-documentation-symbol name "CLAUTOLISP-DOCUMENTATION"))
         (tag (clautolisp.autolisp-runtime:lookup-documentation sym)))
    (and tag (consp tag) (make-autolisp-string (cadr tag)))))

(defun builtin-clautolisp-documentation-kind (name)
  ;; (clautolisp-documentation-kind NAME) -> 'function | 'variable | nil
  ;; Returns the head of the doc-tag from the innermost binding cell.
  ;; Independent of the value's runtime type — reflects the last
  ;; *documented* assignment, not the current value.
  (let* ((sym (%resolve-documentation-symbol name "CLAUTOLISP-DOCUMENTATION-KIND"))
         (tag (clautolisp.autolisp-runtime:lookup-documentation sym)))
    (cond
      ((and (consp tag) (eq (car tag) :function))
       (intern-autolisp-symbol "FUNCTION"))
      ((and (consp tag) (eq (car tag) :variable))
       (intern-autolisp-symbol "VARIABLE"))
      (t nil))))

(defparameter *autolisp-backtrace-enabled-p* nil)

(defun format-call-stack-frame (frame)
  "Pretty-print a single backtrace frame (KIND . PAYLOAD) returned by
clautolisp's runtime call-stack tracker."
  (let ((kind (car frame))
        (payload (cdr frame)))
    (case kind
      (:eval        (format nil "  in EVAL: ~S" payload))
      (:special-op  (format nil "  in SPECIAL: ~S" payload))
      (:subr        (format nil "  in SUBR ~A: args ~S"
                            (car payload) (cdr payload)))
      (:usubr       (format nil "  in USUBR ~A: args ~S"
                            (car payload) (cdr payload)))
      (otherwise    (format nil "  ~A: ~S" kind payload)))))

(defun render-call-stack (stack)
  "Render STACK (most-recent-first) as a multi-line string suitable
for printing or for inclusion in a test report."
  (with-output-to-string (out)
    (format out "AutoLISP backtrace (most recent call first):~%")
    (if (null stack)
        (format out "  <empty>~%")
        (dolist (frame stack)
          (format out "~A~%" (format-call-stack-frame frame))))))

(defun %bricscad-call-stack-lines (stack)
  "The list BricsCAD's VL-BT returns, for STACK, most recent frame first: a
header, a line for each user function from the outermost to the innermost, and
the error (catalogue case 260, V25 / V27)."
  (let ((names (loop for (kind . payload) in (reverse stack)
                     when (and (eq kind :usubr) (car payload))
                       collect (let ((name (car payload)))
                                 (if (typep name 'autolisp-symbol)
                                     (autolisp-symbol-name name)
                                     (princ-to-string name))))))
    (mapcar #'make-autolisp-string
            (append (list (format nil "~%; ----- LISP : Call Stack -----"))
                    (loop for (name . more) on names
                          for depth from 0
                          collect (format nil "[~D]~A~A~:[ <<--~;~]"
                                          depth
                                          (make-string (+ 3 (* 2 depth))
                                                       :initial-element #\.)
                                          name more))
                    (list "error : <unknown>")))))

(defun builtin-vl-bt ()
  "(vl-bt) -- print the AutoLISP call stack at the current evaluation
point, one line per frame, most recent on top, and return nil -- or, under
BricsCAD, the list of lines it returns."
  (let ((stack (clautolisp.autolisp-runtime:current-autolisp-call-stack)))
    (princ (render-call-stack stack))
    (%divergence "host-answer" "VL-BT" "nothing" "nil" "the lines it printed")
    (if (%bricscad-product-p)
        (%bricscad-call-stack-lines stack)
        nil)))

(defun builtin-vl-bt-on ()
  (setf *autolisp-backtrace-enabled-p* t)
  (autolisp-true))

(defun builtin-vl-bt-off ()
  "(vl-bt-off): T; on AutoCAD 2022 nil when it was off already (probe-unmeasured-functions.lsp, 2027-01-01)."
  (let ((before *autolisp-backtrace-enabled-p*))
    (setf *autolisp-backtrace-enabled-p* nil)
    (unless before (%divergence "host-answer" "VL-BT-OFF" "no trace to turn off" "nil" "T"))
    (if (or before (%bricscad-product-p)) (autolisp-true) nil)))

(defun builtin-vl-catch-all-error-stack (object)
  "(vl-catch-all-error-stack OBJECT) — clautolisp extension. Return
the AutoLISP call-stack snapshot captured at the time the catch-all
error was raised. The stack is a list of (KIND . PAYLOAD) frames,
most recent first."
  (unless (typep object 'autolisp-catch-all-error)
    (signal-builtin-argument-error
     :invalid-catch-all-object
     "VL-CATCH-ALL-ERROR-STACK"
     "VL-CATCH-ALL-ERROR-STACK expects a catch-all error object, got ~S."
     object))
  ;; Each frame stays a cons (KIND . PAYLOAD), KIND the symbol :EVAL,
  ;; :SPECIAL-OP, :SUBR or :USUBR, and the name of a called function a string.
  ;; The host's keywords and strings used to leak: TYPE of a KIND was an error,
  ;; which failed 154 tests of the autolisp-test corpus.
  (flet ((name-value (name)
           (if (stringp name) (make-autolisp-string name) name)))
    (loop for (kind . payload)
            in (clautolisp.autolisp-runtime:autolisp-catch-all-error-call-stack object)
          collect (cons (intern-autolisp-symbol (format nil ":~A" kind))
                        (if (and (member kind '(:subr :usubr)) (consp payload))
                            (cons (name-value (car payload)) (cdr payload))
                            payload)))))

;;; --- Phase 10: entity-level builtins -------------------------------
;;;
;;; Each builtin is a thin wrapper around the corresponding HAL
;;; generic function on the active session's host backend
;;; (autolisp-spec ch.16). The current-evaluation-host helper
;;; resolves the backend through the active context; under NullHost
;;; every call signals :host-not-supported, under cador it
;;; reaches the methods in cador/source/entity-api.lisp.

(defun require-ename (object operator-name)
  ;; A bad argument on both products, leaving ERRNO 0 -- (entget nil),
  ;; (entupd nil) measured by the sunset campaign's B9 -- not the 4 the
  ;; :INVALID-* codes map to.
  (unless (typep object 'autolisp-ename)
    (error (clautolisp.autolisp-runtime:autolisp-runtime-error-class-for-code :invalid-ename)
           :code :invalid-ename
           :errno 0
           :message (format nil "~A expects an ENAME, got ~S." operator-name object)
           :details (list :builtin operator-name operator-name object)
           :call-stack (current-autolisp-call-stack)))
  object)

(defun builtin-entget (ename &optional applist)
  ;; Documented to set ERRNO on failure. Code 2 = "Invalid entity
  ;; or selection-set name" covers both the unknown-ename and
  ;; deleted-ename cases when the host returns nil.
  ;;
  ;; The optional APPLIST is the registered-application filter of the
  ;; (entget ename '("APPNAME" ...)) form: when supplied, the matching
  ;; applications' extended data (xdata) is appended to the result as a
  ;; trailing (-3 ...) group. Without it, xdata is suppressed.
  (when applist
    (require-proper-list applist "ENTGET")
    (dolist (name applist) (require-string name "ENTGET")))
  (let ((result (host-entget (current-evaluation-host)
                             (require-ename ename "ENTGET")
                             applist)))
    (if result
        (errno-and-return (%kept-success-errno) result)
        ;; both products leave ERRNO as it is (probe-ldata-objects.lsp)
        (errno-and-return (if (%vendor-product) nil 2) nil))))

(defun builtin-entmod (data)
  ;; Documented to set ERRNO on failure. Code 31 = "Attempt to
  ;; modify deleted entity" / 2 for unknown ename. We use 2 as
  ;; the conservative shared code when the host returns nil.
  ;;
  ;; Data without its (-1 . ename) entry -- or nil -- is not an error on the
  ;; products: ENTMOD returns nil, leaving ERRNO 47 on AutoCAD and 0 on
  ;; BricsCAD, and 0 on both for nil (sunset campaign B9).
  (require-proper-list data "ENTMOD")
  (cond
    ((null data) (errno-and-return 0 nil))
    ((not (find-if (lambda (pair)
                     (and (consp pair) (eql (car pair) -1)
                          (typep (cdr pair) 'autolisp-ename)))
                   data))
     (errno-and-return (if (%bricscad-product-p) 0 47) nil))
    (t
     ;; ENTMOD returns the list it was given, not the entity's stored data:
     ;; (entmod (list (cons -1 e) '(8 . "0"))) is that two-group list on
     ;; BricsCAD V27.1.07 en_US / V27.1.05 fr_FR (2026-12-13), as on AutoCAD
     ;; 2022 and BricsCAD V25 / V26 (error catalogue case 305) -- not the
     ;; stored data with its (5 . handle) group added.
     (let* ((clautolisp.autolisp-runtime:*entmake-failure-reason* nil)
            (result (%to-host #'host-entmod (require-entity-groups data "ENTMOD") nil)))
       (if result
           (errno-and-return 0 data)
           ;; the host's reason, a measured AutoCAD ERRNO, when it has one
           (errno-and-return
            (cond ((and (%bricscad-product-p)
                        ;; -1: the layer name BricsCAD refuses (case 303)
                        (not (eql -1 clautolisp.autolisp-runtime:*entmake-failure-reason*)))
                   0)
                  ((integerp clautolisp.autolisp-runtime:*entmake-failure-reason*)
                   clautolisp.autolisp-runtime:*entmake-failure-reason*)
                  (t 2))
            nil))))))

(defun %bricscad-product-p ()
  "True when the current dialect's product is BricsCAD."
  (eq :bricscad (ignore-errors
                 (clautolisp.autolisp-reader:autolisp-dialect-product
                  (clautolisp.autolisp-runtime:current-evaluation-dialect)))))

(defun %autocad-product-p ()
  "True when the current dialect's product is AutoCAD."
  (eq :autocad (ignore-errors
                 (clautolisp.autolisp-reader:autolisp-dialect-product
                  (clautolisp.autolisp-runtime:current-evaluation-dialect)))))

(defun %vendor-product ()
  "The current dialect's vendor product (:autocad / :bricscad), or NIL for
clautolisp / strict / lax."
  (ignore-errors
   (clautolisp.autolisp-reader:autolisp-dialect-product
    (clautolisp.autolisp-runtime:current-evaluation-dialect))))

(defun %kept-success-errno ()
  "The code ERRNO-AND-RETURN gets for a success that AutoCAD 2022 and
BricsCAD do not reset ERRNO for: NIL (leave it) under a vendor dialect, 0
under clautolisp / strict / lax, which reset it on every success."
  (if (%vendor-product) nil 0))

(defun %set-errno-for-caught-error (code)
  "Set ERRNO to CODE for an error VL-CATCH-ALL-APPLY caught -- except under a
vendor dialect: neither AutoCAD 2022 (errkeep3-probe, 2026-12-21) nor
BricsCAD (errno-eol-probe G, 2026-12-14) sets ERRNO for a caught error. The few
errors that do set it, SETVAR's and AutoCAD's on a table name, carry their
own code (%SET-ERRNO-FOR-CAUGHT-CONDITION)."
  (unless (%vendor-product)
    (set-autolisp-errno-for-error code)))

(defun %set-errno-for-caught-condition (condition)
  "Set ERRNO for the AutoLISP error CONDITION that VL-CATCH-ALL-APPLY caught:
the code the product was measured to leave, when CONDITION carries one, even
under a vendor dialect -- (setvar \"DATE\" 1.0) leaves 20 on both products,
\(setvar \"LUPREC\" 99) 22 on AutoCAD (probe-catalogue-gaps-4.lsp, 2026-12-22)."
  (let ((explicit (clautolisp.autolisp-runtime:autolisp-runtime-error-explicit-errno condition)))
    (if (and explicit (plusp explicit))
        (set-autolisp-errno explicit)
        (%set-errno-for-caught-error (autolisp-runtime-error-errno condition)))))

(defun %entmake-failure-errno ()
  "The ERRNO a refused ENTMAKE / ENTMAKEX leaves, as measured (sunset campaign
B9, probe-entity-access.lsp): AutoCAD 30 for data without a type, 36 for an
unknown type, 47 for a missing required group (a LINE without its points);
BricsCAD 0 for all, except a symbol-table record without a name: 1 (V25 /
V27, sr-probe.lsp section F, 2026-12-14; AutoCAD unmeasured there, taken as
a missing group), and a bare BLOCK_RECORD row with its 70: 510 (V25 / V27,
tr-probe, 2026-12-14). An ENDBLK without its BLOCK leaves 46 on both
(2026-12-22); a BLOCK inside another 0 on AutoCAD, 510 on BricsCAD; one with
an invalid name 1, an empty one 1 and 0. A dialect without a product follows
AutoCAD."
  (let ((reason clautolisp.autolisp-runtime:*entmake-failure-reason*))
    (if (%bricscad-product-p)
        (case reason
          (:table-record-no-name 1)
          ((:block-record-row :nested-block) 510)
          (:no-open-block 46)
          (:invalid-block-name 1)
          (t 0))
        (case reason
          (:no-type 30)
          (:no-open-block 46)
          (:nested-block 0)
          ((:invalid-block-name :no-block-name) 1)
          ((:missing-group :table-record-no-name) 47)
          ;; a measured ERRNO given as the reason itself (cador's AutoCAD
          ;; symbol-table records, entmake-symbol-table-records.issue)
          (t (if (integerp reason) reason 36))))))

;;; entmake-subclass-group-order: the products read a group as belonging to
;;; the subclass whose marker precedes it. When the marker of an ancestor
;;; subclass (AcDbCircle, AcDbText) is followed by the marker of the family's
;;; own subclass (AcDbArc, AcDbAttributeDefinition, AcDbAttribute), a group
;;; the ancestor requires coming after that second marker makes the ENTMAKE
;;; fail -- nil, ERRNO as for any refused data. Groups before any marker,
;;; optional ancestor groups (39, 210, 7, 41, 50, 72, 11, ...), common ones
;;; (8, 62, ...) and data without the ancestor's marker are accepted.
;;; Measured on BricsCAD V27 fr_FR (2026-12-13, three probe rounds) and on
;;; AutoCAD 2022 / BricsCAD V25 / V26 (probe-pending-divergences.lsp,
;;; 2026-11-16): AutoCAD accepts every ARC arrangement and refuses the
;;; attribute ones, BricsCAD refuses both. PRODUCTS NIL: every dialect.

(defparameter +entmake-subclass-order-rules+
  '(("ARC"    "AcDbCircle" "AcDbArc"                 (10 40)   (:bricscad))
    ("ATTDEF" "AcDbText"   "AcDbAttributeDefinition" (10 40 1) nil)
    ("ATTRIB" "AcDbText"   "AcDbAttribute"           (10 40 1) nil))
  "(TYPE ANCESTOR-MARKER FAMILY-MARKER ANCESTOR-REQUIRED-CODES PRODUCTS).")

(defun %without-embedded-object (data)
  "The groups DATA before (101 . \"Embedded Object\"): those behind it, the lines of an attribute, are of no class of the entity."
  (ldiff data (member-if (lambda (pair) (and (consp pair) (eql 101 (car pair)))) data)))

(defun %entmake-subclass-order-refused-p (data)
  "True when DATA (an ENTMAKE list) puts a group its ancestor subclass
requires after the family's own subclass marker, which the products refuse;
BricsCAD ignores it when it was given before too (probe-entmod-group-twice-2.lsp)."
  (flet ((text (value)
           (cond ((typep value 'autolisp-string) (autolisp-string-value value))
                 ((stringp value) value))))
    (let* ((type (loop for pair in data
                       when (and (consp pair) (eql 0 (car pair)))
                         return (text (cdr pair))))
           (rule (and type (assoc type +entmake-subclass-order-rules+
                                  :test #'string-equal))))
      (when rule
        (destructuring-bind (ancestor family-marker required products) (rest rule)
          (progn
            (let ((ancestor-seen nil)
                  (given '())
                  (after-family-marker nil))
              (dolist (pair (%without-embedded-object data) nil)
                (when (consp pair)
                  (let ((code (car pair)))
                    (cond
                      ((eql code 100)
                       (let ((marker (text (cdr pair))))
                         (cond ((and marker (string-equal marker ancestor))
                                (setf ancestor-seen t))
                               ((and marker ancestor-seen
                                     (string-equal marker family-marker))
                                (setf after-family-marker t)))))
                      ((and ancestor-seen (not after-family-marker)) (push code given))
                      ((and after-family-marker (member code required)
                            (not (and (member code given) (%bricscad-product-p))))
                       (when products   ; one of the products only
                         (%divergence "entity-group" "ENTMAKE"
                                      (format nil "for an ~A the group ~D after ~A"
                                              type code family-marker)
                                      "accepted" "nil, nothing made"))
                       (return (or (null products)
                                   (and (member (%vendor-product) products) t)))))))))))))))

(defun %entmake-data-type (data)
  (loop for pair in data
        when (and (consp pair) (eql 0 (car pair)))
          return (let ((v (cdr pair)))
                   (cond ((typep v 'autolisp-string) (autolisp-string-value v))
                         ((stringp v) v)))))

(defun %autocad-attribute-order-errno (data)
  "Under AutoCAD (and the dialects without a product): the ERRNO with which
AutoCAD 2022 refuses this ATTDEF / ATTRIB ordering, or NIL when it accepts
it. Measured 2026-12-21 (accoreconsole, the three rounds of the
entmake-subclass-group-order probe; BricsCAD's own rule is the generic one
above). With the AcDbText marker followed by the family's own marker
\(AcDbAttributeDefinition / AcDbAttribute):
  - a group AcDbText requires (10 40 1) after the family marker: 1048;
  - ATTDEF: 7 41 50 51 210 after the family marker: 1051 (71 72 11 39
    73 74 are accepted there);
  - ATTDEF: 3 2 70 between the two markers: 1051.
ATTDEF with its family marker and no AcDbText marker, or before it: 1206.
Data without markers is accepted."
  (let ((type (%entmake-data-type data)))
    (when (and type (member type '("ATTDEF" "ATTRIB") :test #'string-equal))
      (let* ((attdef (string-equal type "ATTDEF"))
             (family (if attdef "AcDbAttributeDefinition" "AcDbAttribute"))
             (pairs (remove-if-not #'consp (%without-embedded-object data)))
             (marker-position
               (lambda (name)
                 (position-if (lambda (pair)
                                (and (eql 100 (car pair))
                                     (let ((v (cdr pair)))
                                       (string-equal name (if (typep v 'autolisp-string)
                                                              (autolisp-string-value v)
                                                              (princ-to-string v))))))
                              pairs)))
             (text-at (funcall marker-position "AcDbText"))
             (family-at (funcall marker-position family))
             (errno
               (cond
                 ((and attdef family-at (or (null text-at) (< family-at text-at))) 1206)
                 ((and text-at family-at)
                  (loop for pair in pairs
                        for i from 0
                        for code = (car pair)
                        when (and (> i family-at) (member code '(10 40 1)))
                          return 1048
                        when (and attdef (> i family-at) (member code '(7 41 50 51 210)))
                          return 1051
                        when (and attdef (> i text-at) (< i family-at) (member code '(3 2 70)))
                          return 1051)))))
        ;; BricsCAD refuses the first case too (the rule above), not the others.
        (when (member errno '(1051 1206))
          (%divergence "entity-group" "ENTMAKE" "for an ATTDEF groups not in the order of its markers"
                       "nil, nothing made" "accepted"))
        (if (%bricscad-product-p) nil errno)))))

(defun %attribute-refusal-errno (data)
  "AutoCAD refuses an ATTDEF / ATTRIB it cannot make -- a missing 40 or 1 too
-- with ERRNO 1048 (2026-12-21), not the 47 of other families; NIL elsewhere."
  (let ((type (%entmake-data-type data)))
    (and type (member type '("ATTDEF" "ATTRIB") :test #'string-equal)
         (not (%bricscad-product-p))
         ;; an empty layer name and an unknown style have their own
         (not (member clautolisp.autolisp-runtime:*entmake-failure-reason* '(1200 1022)))
         1048)))

(defun %mistyped-group-p (code value)
  "True when VALUE has not the type of the DXF group CODE, for which ENTMAKE
and ENTMOD signal an error on AutoCAD 2022 and BricsCAD V25 / V27: a number or a list for a string,
a string or a list for a number, an atom for a point, or a list that is not of two or three numbers. A real for an
integer, (62 . 1.5), is one on AutoCAD only, but not in the groups 90 to 99. Measured on 1, 2, 6, 7, 8, 10, 39, 40, 62 and 70
(2026-12-22), and on more with probe-odd-group-values.lsp (2026-12-29);
the ranges are DXF's."
  (let ((text-p (or (stringp value) (typep value 'autolisp-string))))
    (cond ((or (<= 0 code 4) (<= 6 code 9)) (or (realp value) (consp value)))
          ((or (<= 10 code 18) (= code 210))
           (or (realp value) text-p
               (and (consp value)
                    (not (and (member (ignore-errors (list-length value)) '(2 3)) (every #'realp value))))))
          ((or (<= 38 code 59) (<= 140 code 149)) (or text-p (consp value)))
          ((or (<= 60 code 79) (<= 90 code 99) (<= 170 code 179) (<= 270 code 299) (<= 370 code 389))
           (or text-p (consp value) (and (floatp value) (not (<= 90 code 99)) (eq (%vendor-product) :autocad)))))))

(defun require-entity-groups (data operator-name)
  ;; A group with no value -- (cons 10 nil), that is (10) -- is an error on
  ;; AutoCAD 2022 ("groupe DXF incorrect: (10)") and BricsCAD V25 / V26 ("bad
  ;; argument type <(10)> ; expected <LIST> at [invalid DXF/XED data]"), not
  ;; an entity made without it (error catalogue case 295,
  ;; deferred-error-catalogue-geometry-entities). (-3) is left alone: an
  ;; extended-data marker, not a group with a missing value.
  (dolist (pair data data)
    (when (and (consp pair) (integerp (car pair)) (floatp (cdr pair))
               (let ((code (car pair)))
                 (or (<= 60 code 79) (<= 170 code 179) (<= 270 code 299) (<= 370 code 389))))
      (%divergence "real-for-integer" operator-name
                   (format nil "a real for the group ~D, an integer" (car pair))
                   "an error" "accepted"))
    (when (and (consp pair) (integerp (car pair))
               (or (and (null (cdr pair)) (/= -3 (car pair)))
                   (and (%vendor-product)
                        (%mistyped-group-p (car pair) (cdr pair)))))
      (signal-builtin-argument-error
       :invalid-list-argument
       operator-name
       "~A: invalid DXF group ~A."
       operator-name
       (autolisp-string-value (builtin-vl-prin1-to-string pair))))))

(defun builtin-entmake (&optional (data nil data-p))
  ;; Documented to set ERRNO on failure. Code 36 = "Bad entity type".
  ;; AutoCAD / BricsCAD return the SUPPLIED entity-definition list on
  ;; success (verbatim, without the injected (-1 . ename) / (5 . handle)
  ;; the host stores) and nil on failure. We echo DATA, keeping ENTMAKE
  ;; conformant; the resolved entity (with defaults + handle + ename) is
  ;; obtained with (entget (entlast)) — or, directly, via ENTMAKEX.
  ;; Exception: completing a block definition — entmake of the closing
  ;; (0 . "ENDBLK") — returns the new block's NAME, not the data echo
  ;; (the vendor block-creation contract); the host signals that case
  ;; by returning the name as a string.
  ;; (entmake) and (entmakex) are nil and do nothing: a block definition left
  ;; open stays open, ENDBLK completes it (AutoCAD 2022, BricsCAD V27,
  ;; probe-block-definition-errors.lsp, 2026-12-22)
  (unless data-p (return-from builtin-entmake nil))
  (setf clautolisp.autolisp-runtime:*entmake-failure-reason* nil)
  (require-proper-list data "ENTMAKE")
  (require-entity-groups data "ENTMAKE")
  (let ((errno (%autocad-attribute-order-errno data)))
    (when errno (return-from builtin-entmake (errno-and-return errno nil))))
  (when (%entmake-subclass-order-refused-p data)
    (return-from builtin-entmake
      (let ((clautolisp.autolisp-runtime:*entmake-failure-reason* nil))
        (errno-and-return (%entmake-failure-errno) nil))))
  (let ((result (%to-host #'host-entmake data t)))
    (cond
      ((typep result 'autolisp-string) (errno-and-return 0 result))
      (result (errno-and-return 0 data))
      (t (errno-and-return (or (%attribute-refusal-errno data) (%entmake-failure-errno)) nil)))))

(defun builtin-entmakex (&optional (data nil data-p))
  ;; Same ERRNO contract as ENTMAKE, but the return value is the new
  ;; entity's ENAME (not the DXF list): the ename feeds straight into
  ;; entget / entmod / entdel. See issues/closed/entmakex-returns-list.
  (unless data-p (return-from builtin-entmakex nil))
  (setf clautolisp.autolisp-runtime:*entmake-failure-reason* nil)
  (require-proper-list data "ENTMAKEX")
  (require-entity-groups data "ENTMAKEX")
  (let ((errno (%autocad-attribute-order-errno data)))
    (when errno (return-from builtin-entmakex (errno-and-return errno nil))))
  (when (%entmake-subclass-order-refused-p data)
    (return-from builtin-entmakex
      (let ((clautolisp.autolisp-runtime:*entmake-failure-reason* nil))
        (errno-and-return (%entmake-failure-errno) nil))))
  (let ((result (%to-host #'host-entmakex data t)))
    (if result
        (errno-and-return 0 result)
        (errno-and-return (or (%attribute-refusal-errno data) (%entmake-failure-errno)) nil))))

;;; What ENTGET shows tells a drawn entity from a record of a table and from an object of a dictionary: ENTUPD, ENTNEXT, REDRAW, SSADD
;;; and its like refuse the latter, with an ERRNO on AutoCAD (probe-selection-functions.lsp, probe-point-functions.lsp).
(defun %undrawn-ename-p (ename)
  "Whether ENAME names a record of a table or an object of a dictionary, and no entity."
  (let ((markers (loop for pair in (ignore-errors (host-entget (current-evaluation-host) ename nil))
                       when (and (consp pair) (eql 100 (car pair)) (typep (cdr pair) 'autolisp-string))
                         collect (autolisp-string-value (cdr pair)))))
    (and markers (notany (lambda (marker) (string-equal "AcDbEntity" marker)) markers))))

(defun %refused-undrawn (errno)
  "NIL, the answer for the name of something that is not drawn; ERRNO is left on AutoCAD."
  (errno-and-return (if (%bricscad-product-p) nil errno) nil))

(defun %part-of-another-p (ename)
  "Whether ENAME names a vertex of a polyline: it goes with the whole."
  (let ((type (cdr (assoc 0 (ignore-errors (host-entget (current-evaluation-host) ename nil))))))
    (and (typep type 'autolisp-string) (string-equal "VERTEX" (autolisp-string-value type)))))

(defun builtin-entdel (ename)
  ;; Not in the canonical ERRNO :coupled list; reset on success only.
  (let ((result (and (not (%part-of-another-p (require-ename ename "ENTDEL")))
                     (host-entdel (current-evaluation-host) ename))))
    (errno-and-return (%kept-success-errno) result)))

(defun builtin-entupd (ename)
  ;; Not in the canonical ERRNO :coupled list; reset on success only.
  (if (%undrawn-ename-p (require-ename ename "ENTUPD"))
      (%refused-undrawn 5)
      (errno-and-return (%kept-success-errno) (host-entupd (current-evaluation-host) ename))))

(defun builtin-entlast ()
  ;; (entlast) of a drawing without entities is nil; AutoCAD 2022 sets ERRNO
  ;; 10 then, from 0 or from 47 (ee4 / ee5 probes, 2026-12-21); BricsCAD V25
  ;; / V27 and clautolisp leave it.
  (let ((result (host-entlast (current-evaluation-host))))
    (if (and (null result) (eq (%vendor-product) :autocad))
        (errno-and-return 10 nil)
        result)))

(defun builtin-entnext (&optional (ename nil ename-p))
  ;; (entnext ENAME) past the last entity is nil on both products, and
  ;; leaves ERRNO 8 on AutoCAD, 0 on BricsCAD (sunset campaign B9). (entnext)
  ;; of a drawing without entities: 8 too on AutoCAD 2022 (ee4 / ee5 probes,
  ;; 2026-12-21); BricsCAD and clautolisp leave ERRNO.
  ;; (entnext nil) -- an argument that is not an ename -- is a bad argument on
  ;; AutoCAD 2022 and BricsCAD V25 / V26 (error catalogue case 288,
  ;; deferred-error-catalogue-geometry-entities), not (entnext).
  (when ename-p
    (require-ename ename "ENTNEXT"))
  (let ((result (host-entnext (current-evaluation-host) ename)))
    (cond ((and ename (null result))
           (errno-and-return (cond ((%bricscad-product-p) 0) ((%undrawn-ename-p ename) 102) (t 8)) nil))
          ((and (null result) (eq (%vendor-product) :autocad))
           (errno-and-return 8 nil))
          (t result))))

(defun builtin-handent (handle-string)
  ;; Documented failure code 13 = "Invalid handle".
  ;; in either case, with spaces and zeros before it, but no space after it (probe-point-functions.lsp)
  (let* ((digits (string-left-trim " " (autolisp-string-value (require-string handle-string "HANDENT"))))
         (result (and (plusp (length digits)) (every (lambda (c) (digit-char-p c 16)) digits)
                      (host-handent (current-evaluation-host)
                                    (let ((kept (string-left-trim "0" (string-upcase digits)))) (if (string= "" kept) "0" kept))))))
    (if result
        (errno-and-return (%kept-success-errno) result)
        ;; 13 on AutoCAD 2022; BricsCAD V25 / V27 leave ERRNO (2026-12-22)
        (errno-and-return (if (%bricscad-product-p) nil 13) nil))))

(defun require-pickset (object operator-name)
  (unless (typep object 'autolisp-pickset)
    (signal-builtin-argument-error
     :invalid-pickset
     operator-name
     "~A expects a PICKSET, got ~S."
     operator-name object))
  object)

;;; --- Phase 11: selection-set builtins -----------------------------

;;; The filter of SSGET is a list of result buffers: each group has the type of its code. Measured with AutoCAD 2022 and BricsCAD V25:
;;; probe-selection-functions.lsp, probe-selection-filters.lsp. BricsCAD passes over some things that AutoCAD refuses.

(defun %group-value-type (code)
  "What the value of the group CODE is in a filter: :STRING, :ENAME, :POINT, :REAL, :INTEGER or NIL when there is no such group."
  (flet ((in (&rest spans) (loop for (low high) in spans thereis (<= low code high))))
    (cond ((in '(-5 -5) '(-2 -1) '(330 369) '(390 399)) :ename)
          ((in '(0 9) '(100 109) '(300 319) '(410 419) '(430 439) '(470 481) '(999 1009)) :string)
          ((in '(10 18) '(110 112) '(210 219) '(1010 1013)) :point)
          ((in '(19 59) '(113 149) '(460 469) '(1014 1059)) :real)
          ((in '(60 99) '(160 179) '(270 299) '(370 389) '(400 409) '(420 429) '(440 459) '(1060 1071)) :integer))))

(defun %relational-operators (text)
  "The operators of TEXT, one or some with commas between; NIL when one is none."
  (let ((operators (uiop:split-string text :separator ",")))
    ;; BricsCAD passes over blanks around one
    (when (and (null (rest operators)) (%bricscad-product-p)) (setf operators (list (string-trim " " text))))
    (and (every (lambda (one) (member one '("=" "!=" "/=" "<>" "<" "<=" ">" ">=" "*" "&" "&=") :test #'string=)) operators)
         operators)))

(defun %bad-filter (what)
  (signal-builtin-argument-error :invalid-ssget-arguments "SSGET" "SSGET: bad filter list: ~S." what))

(defun %passed-over-on-bricscad (pair what &optional (bricscad "the pair is passed over"))
  "AutoCAD's error for the PAIR of a filter; BricsCAD goes on without it."
  (%divergence "selection-filter" "SSGET" what "an error" bricscad)
  (unless (%bricscad-product-p) (%bad-filter pair)))

(defun %check-filter-pair (pair operator)
  "Signals the error for a PAIR whose value is not of the type of its group; OPERATOR is the text of the group -4 before it."
  (unless (and (consp pair) (realp (car pair))) (%bad-filter pair))
  (when (floatp (car pair)) (%passed-over-on-bricscad pair "a real for the group code" "as with the integer"))
  (let* ((code (truncate (car pair))) (value (cdr pair)) (type (%group-value-type code)))
    (flet ((need (test) (unless test (%bad-filter pair))))
      (cond ((= code -4) (need (typep value 'autolisp-string)))
            ((= code -3)
             (need (listp value))
             (dolist (application value)
               (need (and (consp application) (typep (car application) 'autolisp-string)
                          (every #'consp (cdr application))))))
            ((<= 1000 code 1071) (%passed-over-on-bricscad pair "a group of extended data outside of -3" "nothing is found"))
            ((null type)
             (if (minusp code) (%bad-filter pair) (%passed-over-on-bricscad pair "a group code that does not exist")))
            ((eq type :string) (need (typep value 'autolisp-string)))
            ((eq type :ename) (need (typep value 'autolisp-ename)))
            ((eq type :point)
             (need (consp value))
             (let ((count (loop for rest = value then (cdr rest) while (consp rest) do (need (realp (car rest))) count t)))
               (need (<= count 3))
               (when operator (need (and (<= 2 count) (proper-list-p value))))
               (need (and (<= 2 count) (proper-list-p value)))))
            ((consp value) (%bad-filter pair))
            (t (need (realp value))
               (when (and (eq type :integer) (floatp value))
                 (%passed-over-on-bricscad pair "a real for the integer of a group" "it is taken")))))))

(defun %check-filter-point (pair operators)
  "Reports what the products take for different things with a point."
  (let ((normalp (<= 210 (truncate (car pair)) 219)))
    (cond ((and operators (null (rest operators)) (not normalp) (string/= "*" (first operators)))
           (%divergence "selection-filter" "SSGET" "one operator before a point" "it is for the first coordinate"
                        "= and != are for the whole point, nothing is found with the others"))
          ((nthcdr 3 operators)
           (%divergence "selection-filter" "SSGET" "more than three operators before a point" "three count" "nothing is found")))))

(defun %list-of-points-p (filter)
  "Whether each part of FILTER is a list of two or three numbers: BricsCAD takes such a list for points, not for a filter."
  (every (lambda (pair)
           (and (consp pair) (realp (car pair)) (consp (cdr pair)) (realp (cadr pair))
                (or (atom (cddr pair)) (and (realp (caddr pair)) (atom (cdddr pair))))))
         filter))

(defun %refused-operators (type operators normalp)
  "The ERRNO that AutoCAD leaves for the OPERATORS before a group of TYPE, or NIL. Before a number the first counts, * alone may follow it;
a direction, NORMALP, is compared as a whole (probe-selection-filters-3.lsp)."
  (let ((more (some (lambda (one) (string/= "*" one)) (rest operators))))
    (ecase type
      (:integer (and more 67))
      (:real (and (or more (member (first operators) '("&" "&=") :test #'string=)) 66))
      (:point (and normalp (or more (not (member (first operators) '("=" "!=" "/=" "<>" "*") :test #'string=))) 65)))))

(defun %ssget-filter-errno (filter)
  "Checks the FILTER of SSGET: signals what is an error, and gives the ERRNO that AutoCAD leaves for one that it takes for wrong, or NIL when
it is well formed: 56 an operator without its group or a group left open, 57 an operator after an operator, 58 an unknown operator, 59 a closer
without its opener or right after it, 60 another closer than the opener's, 61 a NOT without exactly one operand or an XOR without two, 63 a
handle, 64 an operator before a text, 65 another operator than = and != before a direction, 66 & or more than one operator before a real,
67 more than one before an integer."
  (unless (proper-list-p filter) (%bad-filter filter))
  (when (%list-of-points-p filter)
    (%divergence "selection-filter" "SSGET" "a filter that has nothing but lists of two or three numbers"
                 "it is a filter as any other" "it is taken for points: everything is found")
    (when (%bricscad-product-p) (return-from %ssget-filter-errno :everything)))
  (let ((operator nil))
    (dolist (pair filter)
      (%check-filter-pair pair operator)
      (setf operator (and (= -4 (truncate (car pair))) (%relational-operators (autolisp-string-value (cdr pair)))))))
  (let ((stack '()))                    ; (OPERATOR . OPERAND-COUNT) frames
    (flet ((operand () (when stack (incf (cdr (first stack)))))
           (refuse (errno) (return-from %ssget-filter-errno errno))
           (type-of-pair (pair) (%group-value-type (truncate (car pair)))))
      (loop with pairs = filter
            while pairs
            do (let* ((pair (pop pairs))
                      (text (and (= -4 (truncate (car pair))) (string-upcase (autolisp-string-value (cdr pair)))))
                      (opened (and text (car (member text '("<AND" "<OR" "<XOR" "<NOT") :test #'string=))))
                      (closed (and text (car (member text '("AND>" "OR>" "XOR>" "NOT>") :test #'string=)))))
                 (cond
                   ((null text)
                    (case (type-of-pair pair)
                      (:point (%check-filter-point pair nil))
                      (:string (when (= 5 (truncate (car pair)))
                                 (let ((there (ignore-errors (host-handent (current-evaluation-host)
                                                                           (string-upcase (autolisp-string-value (cdr pair)))))))
                                   (when there
                                     (%divergence "selection-filter" "SSGET" "a handle, group 5" "nothing is found" "the entity is found"))
                                   (when (or (null there) (%autocad-product-p)) (refuse 63))))))
                    (operand))
                   (opened (push (cons (subseq opened 1) 0) stack))
                   (closed
                    (unless (and stack (plusp (cdr (first stack)))) (refuse 59))
                    (destructuring-bind (op . count) (pop stack)
                      (unless (string= op (subseq closed 0 (1- (length closed)))) (refuse 60))
                      (when (and (string= op "NOT") (/= 1 count)) (refuse 61))
                      (when (and (string= op "XOR") (/= 2 count))
                        (if (= 1 count)
                            (refuse 61)
                            (progn (%divergence "selection-filter" "SSGET" "more than two operands of <XOR" "nothing is found"
                                                "those that satisfy an odd number of them")
                                   (unless (%bricscad-product-p) (refuse 61))))))
                    (operand))
                   (t
                    (let ((operators (%relational-operators text)) (next (pop pairs)))
                      (cond ((null operators) (refuse 58))
                            ((null next) (refuse 56))
                            ((= -4 (truncate (car next))) (refuse 57)))
                      (case (type-of-pair next)
                        ((:string :ename) (refuse 64))
                        ((:point :real :integer)
                         (let* ((type (type-of-pair next)) (normalp (<= 210 (truncate (car next)) 219))
                                (errno (%refused-operators type operators normalp)))
                           (when (eq type :point) (%check-filter-point next operators))
                           (cond ((%bricscad-product-p)
                                  (when (and (not (eq type :point)) (or errno (rest operators))) (refuse 66)))
                                 (errno (refuse errno)))
                           (when (and (rest operators) (null errno) (or normalp (not (eq type :point))))
                             (%divergence "selection-filter" "SSGET" "operators * after the one before a number or a direction"
                                          "they change nothing" "nothing is found, or they are for the coordinates"))))))
                    (operand)))))
      (and stack 56))))

(defun builtin-ssget (&rest arguments)
  ;; (ssget)                   -> interactive (host-not-supported)
  ;; (ssget MODE)              -> mode without filter
  ;; (ssget MODE FILTER)       -> mode + filter
  ;; (ssget FILTER)            -> "X" + filter (rare; treated as
  ;;                              "X" / FILTER for convenience)
  ;; Modes are AutoLISP-strings; FILTER is a list of dotted pairs.
  ;;
  ;; Documented ERRNO codes: 56..67 for filter-shape errors. A
  ;; null return because the host found no matching entities is
  ;; not an error and leaves ERRNO alone.
  ;; (ssget "_W" P1 P2 [FILTER]) / (ssget "_C" P1 P2 [FILTER]): a window
  ;; or crossing over the rectangle P1-P2 (ssget-crossing-selection-
  ;; unsupported); the points travel to the host as :POINTS.
  ;; (ssget "_WP" POINTS [FILTER]), "_CP" and "_F": a polygon or a fence;
  ;; (ssget POINT): what is at that point.
  (let* ((host (current-evaluation-host))
         mode filter points)
    (cond
      ((null arguments) nil)
      ((null (rest arguments))
       (let ((only (first arguments)))
         (cond
           ((typep only 'autolisp-string) (setf mode only))
           ((and (consp only) (realp (first only))) (setf points (list only)))
           ((listp only) (setf mode (make-autolisp-string "X")
                              filter only))
           (t (signal-builtin-argument-error
               :invalid-ssget-arguments
               "SSGET"
               "SSGET expects (MODE [FILTER]) or (MODE) or (FILTER), got ~S."
               only)))))
      ((and (typep (first arguments) 'autolisp-string)
            (member (autolisp-string-value (first arguments)) '("W" "_W" "C" "_C")
                    :test #'string-equal))
       (setf mode (first arguments)
             points (list (second arguments) (third arguments))
             filter (fourth arguments)))
      ((and (typep (first arguments) 'autolisp-string)
            (member (string-left-trim "_" (autolisp-string-value (first arguments)))
                    '("WP" "CP" "F") :test #'string-equal)
            (consp (second arguments)))
       (setf mode (first arguments) points (second arguments) filter (third arguments)))
      ((and (consp (first arguments)) (realp (first (first arguments))))
       (setf points (list (first arguments)) filter (second arguments)))
      (t
       (setf mode (first arguments)
             filter (second arguments))))
    ;; A malformed -4 grouping selects nothing on either product: nil,
    ;; with AutoCAD's ERRNO (56-61), BricsCAD's 0 (sunset campaign B9).
    (when (and (typep mode 'autolisp-string) (string-equal "X" (string-left-trim "_." (autolisp-string-value mode)))
               (rest (rest arguments)))
      (%divergence "selection-filter" "SSGET" "something after the filter" "an error" "it is passed over")
      (unless (%bricscad-product-p) (%bad-filter (third arguments))))
    (let ((bad (and (consp filter) (%ssget-filter-errno filter))))
      (when (eq bad :everything) (setf filter nil bad nil))
      (when bad
        (return-from builtin-ssget
          (errno-and-return (if (%bricscad-product-p) 0 bad) nil))))
    (let ((result (if points
                      (host-ssget host filter :mode mode :points points)
                      (host-ssget host filter :mode mode))))
      (if result
          (errno-and-return 0 result)
          result))))

(defun builtin-entsel (&optional prompt)
  "(entsel [prompt]): the picked object as (ENAME POINT), or NIL. A
headless host picks from the input a LISP command was given by COMMAND
(the ENTSEL form, an ename, or a point on an object), or from a typed
point."
  (host-entsel (current-evaluation-host) prompt))

(defun builtin-nentsel (&optional prompt)
  "(nentsel [prompt]): as ENTSEL, but a part of a block, an attribute or a vertex; for a part of a block also the
matrix from the block to the world, four rows of three, and the inserts that hold it."
  (host-nentsel (current-evaluation-host) prompt))

(defun builtin-nentselp (&rest arguments)
  "(nentselp [prompt] [point]): as NENTSEL, at POINT without asking, with a matrix of four rows of four."
  (when (rest (rest arguments))
    (signal-builtin-argument-error :wrong-number-of-arguments "NENTSELP" "NENTSELP takes a prompt and a point."))
  (let ((prompt (find-if (lambda (argument) (typep argument 'autolisp-string)) arguments))
        (point (find-if #'consp arguments)))
    (when (and point (not (and (<= 2 (length point) 3) (every #'realp point))))
      (signal-builtin-argument-error :invalid-point "NENTSELP" "NENTSELP: ~S is no point." point))
    (host-nentselp (current-evaluation-host) prompt point)))

(defun builtin-ssadd (&rest arguments)
  ;; (ssadd)              -> empty pickset
  ;; (ssadd ENAME)        -> singleton pickset
  ;; (ssadd ENAME PICKSET) -> updated pickset
  (let ((host (current-evaluation-host)))
    (case (length arguments)
      (0 (host-ssadd host nil nil))
      (1 (if (%undrawn-ename-p (require-ename (first arguments) "SSADD"))
             (%refused-undrawn 5)
             (host-ssadd host nil (first arguments))))
      (2 (require-pickset (second arguments) "SSADD")
         (if (%undrawn-ename-p (require-ename (first arguments) "SSADD"))
             (%refused-undrawn 5)
             (host-ssadd host (second arguments) (first arguments))))
      (otherwise
       (signal-builtin-argument-error
        :wrong-number-of-arguments
        "SSADD"
        "SSADD expects 0, 1, or 2 arguments, got ~D."
        (length arguments))))))

(defun builtin-ssdel (ename pickset)
  (%drop-subentities ename pickset)
  (require-pickset pickset "SSDEL")
  (or (host-ssdel (current-evaluation-host) pickset (require-ename ename "SSDEL"))
      (if (%undrawn-ename-p ename) (%refused-undrawn 5) nil)))

(defun builtin-ssname (pickset index)
  "(ssname set index): the entity at INDEX, whose fraction does not count, or nil past the end; ERRNO is left as it is then, on both
products (probe-selection-functions.lsp)."
  (require-pickset pickset "SSNAME")
  (require-number index "SSNAME")
  (let ((place (if (floatp index)
                   (if (and (not (%nan-p index)) (< (abs index) 1d18)) (values (truncate index)) most-positive-fixnum)
                   index)))
    (unless (typep place '(signed-byte 32))
      (%divergence "selection-filter" "SSNAME" "an index beyond 32 bits" "an error" "nil")
      (unless (%bricscad-product-p) (require-int32 place "SSNAME")))
    (let ((result (and (typep place '(signed-byte 32)) (host-ssname (current-evaluation-host) pickset place))))
      (if result (errno-and-return 0 result) nil))))

(defun builtin-ssnamex (pickset &optional (index nil index-p))
  "(ssnamex set [index]): how the entities of the set were selected. A real is
truncated; nil is no index on AutoCAD, an error on BricsCAD."
  (let ((pickset (require-pickset pickset "SSNAMEX")))
    (when (and index-p (null index))
      (%divergence "nil-argument" "SSNAMEX" "nil for the index" "every entity" "an error"))
    (unless (and (null index) (not (and index-p (%bricscad-product-p))))
      (require-number index "SSNAMEX"))
    (clautolisp.autolisp-host:host-ssnamex (current-evaluation-host) pickset (and index (truncate index)))))

(defun builtin-sslength (pickset)
  (host-sslength (current-evaluation-host)
                 (require-pickset pickset "SSLENGTH")))

(defun builtin-ssmemb (ename pickset)
  (require-pickset pickset "SSMEMB")
  (or (host-ssmemb (current-evaluation-host) pickset (require-ename ename "SSMEMB"))
      (if (%undrawn-ename-p ename) (%refused-undrawn 5) nil)))

(defun builtin-ssgetfirst ()
  "The list of the gripped set, always nil, and of the implied one; both nil without any, or for an empty set, as on both
products (probe-functions-seldom-used.lsp, 2026-12-29)."
  (let ((set (second (host-ssgetfirst (current-evaluation-host)))))
    (list nil (and set (plusp (host-sslength (current-evaluation-host) set)) set))))

(defun builtin-sssetfirst (&rest sets)
  "Makes the second of SETS the implied selection; the first, for the grips, is not looked at. The answer is the list of what
was given, on both products; BricsCAD takes anything (probe-functions-seldom-used.lsp, 2026-12-29)."
  (let ((pickset (second sets)))
    (when (cddr sets)
      (signal-builtin-argument-error :wrong-number-of-arguments "SSSETFIRST" "too many arguments: SSSETFIRST takes 2"))
    (cond ((or (null pickset) (typep pickset 'autolisp-pickset))
           (when sets (host-sssetfirst (current-evaluation-host) pickset)))
          (t (%divergence "host-answer" "SSSETFIRST" "what is no selection set" "an error" "it is taken")
             (unless (%bricscad-product-p) (require-pickset pickset "SSSETFIRST"))))
    (copy-list sets)))

;;; --- Phase 11: table walkers --------------------------------------

;;; The symbol tables TBLSEARCH / TBLNEXT walk. Another name is an error on
;;; AutoCAD 2022 ("argument(s) incorrects de la fonction de table", ERRNO 19)
;;; and BricsCAD V25 / V26 ("invalid table name"), not nil (error catalogue
;;; cases 322, 325, deferred-error-catalogue-geometry-entities).
(defparameter +symbol-table-names+
  '("LAYER" "LTYPE" "VIEW" "STYLE" "BLOCK" "UCS" "APPID" "DIMSTYLE" "VPORT"))

(defun require-symbol-table-name (kind operator-name)
  (let ((name (autolisp-string-value (require-string kind operator-name))))
    (unless (member name +symbol-table-names+ :test #'string-equal)
      ;; AutoCAD 2022 leaves ERRNO 19 (2026-12-22)
      (if (eq (%vendor-product) :autocad)
          (clautolisp.autolisp-runtime:signal-autolisp-runtime-error-errno
           19 :invalid-table-kind "~A: invalid table name ~S." operator-name name)
          (signal-builtin-argument-error
           :invalid-table-kind
           operator-name
           "~A: invalid table name ~S."
           operator-name name)))
    name))

(defun builtin-tblsearch (kind name &optional next-after)
  ;; Documented to set ERRNO on bad table-name argument. Code 1 =
  ;; "Invalid symbol-table name" (used for the KIND argument); a
  ;; null return because NAME is absent from a valid table is not
  ;; an error and leaves ERRNO alone.
  (declare (ignore next-after))
  (let ((result (host-tblsearch (current-evaluation-host)
                                (require-symbol-table-name kind "TBLSEARCH")
                                (autolisp-string-value (require-string name "TBLSEARCH")))))
    ;; A miss is not an error and leaves ERRNO -- except on AutoCAD 2022,
    ;; where a TBLSEARCH resets it, found or not (errkeep-probe, 2026-12-21).
    (errno-and-return (if (or result (eq (%vendor-product) :autocad)) 0 nil)
                      result)))

(defun builtin-tblnext (kind &optional rewind)
  ;; (tblnext) returning nil at end-of-table is not an error; it resets
  ;; ERRNO on AutoCAD 2022 (errkeep-probe, 2026-12-21).
  (errno-and-return 0
                    (host-tblnext (current-evaluation-host)
                                  (require-symbol-table-name kind "TBLNEXT")
                                  :rewind (autolisp-true-p rewind))))

(defun builtin-tblobjname (kind name)
  ;; Documented failure code 1 (Invalid symbol-table name) covers
  ;; bad KIND; a missing NAME inside a valid table is not an error.
  (let ((result (host-tblobjname (current-evaluation-host)
                                 (autolisp-string-value (require-string kind "TBLOBJNAME"))
                                 (autolisp-string-value (require-string name "TBLOBJNAME")))))
    (if result
        (errno-and-return (%kept-success-errno) result)
        ;; a KIND that is no table: ERRNO 18 on AutoCAD 2022 (2026-12-22)
        (errno-and-return
         (and (eq (%vendor-product) :autocad)
              (not (member (autolisp-string-value kind) +symbol-table-names+
                           :test #'string-equal))
              18)
         nil))))

;;; --- Named-object dictionaries + REGAPP ---------------------------
;;;
;;; Thin wrappers over the HAL. NAMEDOBJDICT returns the root
;;; dictionary's ename; DICTADD/DICTSEARCH/DICTNEXT/DICTREMOVE/
;;; DICTRENAME/DICTOBJNAME operate on a dictionary named by its ename.
;;; A nil host return is the vendor's soft failure (bad dict, absent
;;; key, duplicate key) and returns nil to user code — no CL condition
;;; leaks out. Non-ename / non-string arguments raise a normal AutoLISP
;;; argument error, exactly as the vendor does.

(defun builtin-namedobjdict ()
  (host-namedobjdict (current-evaluation-host)))

(defun builtin-dictsearch (dict-ename name &optional next-after)
  ;; A miss leaves ERRNO 19 on AutoCAD 2022, ERRNO alone on BricsCAD
  ;; (2026-12-22)
  (let ((result (host-dictsearch (current-evaluation-host)
                                 (require-ename dict-ename "DICTSEARCH")
                                 (require-string name "DICTSEARCH")
                                 :next-after (autolisp-true-p next-after))))
    (errno-and-return (and (null result) (eq (%vendor-product) :autocad) 19)
                      result)))

(defun %dictionary-answer (result errno)
  "RESULT of a function of dictionaries, that sets ERRNO on AutoCAD when it is not NIL, and leaves it on BricsCAD."
  (errno-and-return (and (eq (%vendor-product) :autocad) errno) result))

(defun builtin-dictnext (dict-ename &optional rewind)
  (multiple-value-bind (result errno)
      (host-dictnext (current-evaluation-host)
                     (require-ename dict-ename "DICTNEXT")
                     :rewind (autolisp-true-p rewind))
    (%dictionary-answer result errno)))

(defun builtin-dictadd (dict-ename name object-ename)
  (multiple-value-bind (result errno)
      (host-dictadd (current-evaluation-host)
                    (require-ename dict-ename "DICTADD")
                    (require-string name "DICTADD")
                    (require-ename object-ename "DICTADD"))
    (%dictionary-answer result errno)))

(defun builtin-dictremove (dict-ename name)
  (multiple-value-bind (result errno)
      (host-dictremove (current-evaluation-host)
                       (require-ename dict-ename "DICTREMOVE")
                       (require-string name "DICTREMOVE"))
    (%dictionary-answer result errno)))

(defun builtin-dictrename (dict-ename old new)
  (multiple-value-bind (result errno)
      (host-dictrename (current-evaluation-host)
                       (require-ename dict-ename "DICTRENAME")
                       (require-string old "DICTRENAME")
                       (require-string new "DICTRENAME"))
    (%dictionary-answer result errno)))

(defun builtin-dictobjname (dict-ename name)
  (host-dictobjname (current-evaluation-host)
                    (require-ename dict-ename "DICTOBJNAME")
                    (require-string name "DICTOBJNAME")))

(defun builtin-regapp (name)
  ;; (regapp APPNAME) -> APPNAME on success, nil if already registered
  ;; or the name is not a valid symbol-table name. Matches SNVALID's
  ;; name grammar before touching the APPID table.
  (let* ((app (require-string name "REGAPP"))
         (app-string (autolisp-string-value app)))
    ;; AutoCAD 2022 resets ERRNO on a REGAPP that registers the name
    ;; (errkeep-probe), and sets 83 on one whose name is registered already
    ;; (ee4 / ee5 probes, 2026-12-21)
    (if (autolisp-true-p (builtin-snvalid app (if (eq (%vendor-product) :bricscad) 1 0)))
        (let ((result (host-regapp (current-evaluation-host) app-string)))
          (errno-and-return (if (or result (not (eq (%vendor-product) :autocad))) 0 83)
                            result))
        ;; an invalid name: 1 on AutoCAD 2022 (2026-12-22)
        (errno-and-return (if (eq (%vendor-product) :autocad) 1 0) nil))))

;;; --- XDSIZE / XDROOM: extended-data size accounting ---------------
;;;
;;; (xdsize LST) returns the number of bytes the xdata list LST would
;;; occupy once attached to an object; (xdroom ENAME) returns the room
;;; left for xdata on ENAME, i.e. +XDATA-BYTE-BUDGET+ minus the xdata
;;; already attached (autolisp-spec, Function Entries XDROOM / XDSIZE).
;;;
;;; The byte model is MEASURED (probes/sources/probe-xdata.lsp, suites
;;; "xdsize" / "xdroom"; AutoCAD 2022 Windows, BricsCAD V25 Windows,
;;; BricsCAD V26 macOS, 2026-10-23 -- table in issues/open/
;;; xdroom-xdsize-not-implemented.issue, "* Measured (2026-10-23)").
;;; The two products differ, so the dialect's product picks the model
;;; (BricsCAD dialects follow BricsCAD, every other dialect AutoCAD):
;;;
;;; AutoCAD -- one type byte per group + its payload, plus 3 bytes per
;;;   application that carries at least one group (a bare application
;;;   costs 0, whatever its name):
;;;     1000 string 3 + 2 x UTF-16 units, 1002 brace 2, 1003 layer 3,
;;;     1004 binary 2 + bytes, 1005 handle 9, 1010-1013 point 25,
;;;     1040-1042 real 9, 1070 3, 1071 5.
;;;   XDSIZE of an unregistered application or of an unknown group code
;;;   returns NIL (no error). Unbalanced 1002 braces are NOT checked.
;;;   XDROOM = 16383 - XDSIZE of the attached xdata.
;;;
;;; BricsCAD -- strings are counted as wchar_t (W = 2 bytes on Windows,
;;;   4 on macOS / Linux) and ONLY THE FIRST application is sized:
;;;     header W x (len(name) + 1); 1000 / 1002 / 1003 / 1004 / 1005
;;;     W x len(string as given -- 1004 counts its hex digits); points
;;;     25, reals 9, 1070 3, 1071 5; an unknown code costs 0. Neither
;;;     registration nor brace balance is checked.
;;;   XDROOM uses a different count: 16383 - sum over EVERY application
;;;   of (10 + the AutoCAD group costs) -- fitted on the single measured
;;;   payload (1000 "abc" + 1070 + 1040 = 31 used on V25 and V26 alike,
;;;   while XDSIZE of it is 48 / 84).

(defconstant +xdata-byte-budget+ 16383
  "Bytes of xdata one object may carry, all applications together.")

(defun %xdata-fail (errno operator-name control-string &rest arguments)
  "Set ERRNO to ERRNO (48, 49 or 50) and signal an AutoLISP error from
OPERATOR-NAME, with the condition code AUTOLISP-RUNTIME-ERROR-ERRNO maps
back to that same ERRNO."
  (set-autolisp-errno errno)
  (apply #'signal-builtin-argument-error
         (ecase errno
           (48 :xdata-unrecognized-type)
           (49 :xdata-improper-nesting)
           (50 :xdata-improper-appid))
         operator-name control-string arguments))

(defun %xdata-size-model ()
  "The xdata byte model of the current dialect: :AUTOCAD or :BRICSCAD,
and as second value the bytes of one string code unit (2 for AutoCAD
and BricsCAD Windows, 4 for BricsCAD macOS / Linux, whose wchar_t is
32-bit)."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (product (and dialect
                       (ignore-errors
                        (clautolisp.autolisp-reader:autolisp-dialect-product dialect))))
         (platform (and dialect
                        (ignore-errors
                         (clautolisp.autolisp-reader:autolisp-dialect-platform dialect)))))
    (if (eq product :bricscad)
        (values :bricscad (if (member platform '(:macos :linux)) 4 2))
        (values :autocad 2))))

(defun %xdata-string-units (value unit-bytes)
  "The code units of the autolisp-string VALUE: UTF-16 units when
UNIT-BYTES is 2, code points when it is 4. NIL when VALUE is no string."
  (and (typep value 'autolisp-string)
       (let ((s (autolisp-string-value value)))
         (if (= unit-bytes 2)
             (loop for c across s sum (if (> (char-code c) #xFFFF) 2 1))
             (length s)))))

(defun xdata-group-byte-size (code value model &optional (unit-bytes 2))
  "Measured byte cost of the xdata pair (CODE . VALUE) under MODEL
(:AUTOCAD or :BRICSCAD; UNIT-BYTES is the BricsCAD wchar_t size), or
NIL when CODE is not an xdata group code or VALUE has the wrong type."
  (flet ((str-units () (%xdata-string-units value unit-bytes)))
    (case (and (integerp code) code)
      ((1000 1003 1005)                 ; string, layer name, handle
       (let ((n (str-units)))
         (and n (if (eq model :bricscad)
                    (* unit-bytes n)
                    (case code (1000 (+ 3 (* 2 n))) (1003 3) (1005 9))))))
      (1002                             ; control string "{" / "}"
       (and (typep value 'autolisp-string)
            (member (autolisp-string-value value) '("{" "}") :test #'equal)
            (if (eq model :bricscad) unit-bytes 2)))
      (1004                             ; binary chunk, hex digits
       (let ((n (str-units)))
         (and n (if (eq model :bricscad)
                    (* unit-bytes n)
                    (+ 2 (ceiling n 2))))))
      ((1010 1011 1012 1013)            ; points: 3 reals
       (and (proper-list-p value)
            (<= 2 (length value) 3)
            (every #'realp value)
            25))
      ((1040 1041 1042)                 ; real, distance, scale factor
       (and (realp value) 9))
      (1070
       (and (integerp value) (<= -32768 value 32767) 3))
      (1071
       (and (integerp value) (<= (- (expt 2 31)) value (1- (expt 2 31))) 5))
      (t nil))))

(defun %xdata-application-groups (xdata operator-name)
  "The (APPNAME pair ...) groups of XDATA, optionally headed by the -3
sentinel. Signals on an improper list."
  (let ((groups (if (and (consp xdata) (eql (car xdata) -3))
                    (cdr xdata)
                    xdata)))
    (unless (proper-list-p groups)
      (%xdata-fail 49 operator-name "~A: improper xdata list ~S."
                   operator-name xdata))
    groups))

(defun %xdata-application-group-p (group)
  (and (consp group) (proper-list-p group)
       (typep (car group) 'autolisp-string)))

(defun xdata-list-byte-size (xdata operator-name)
  "XDSIZE of XDATA under the current dialect's model. Returns (values
SIZE ERRNO): SIZE is NIL, with ERRNO 48 or 50, where AutoCAD answers NIL
(unknown group code or bad value; unregistered application or malformed
application group)."
  (let ((groups (%xdata-application-groups xdata operator-name)))
    (multiple-value-bind (model unit-bytes) (%xdata-size-model)
      (if (eq model :bricscad)
          ;; BricsCAD: the first application only, nothing validated.
          (let ((group (first groups)))
            (cond ((null group) (values 0 0))
                  ((not (%xdata-application-group-p group))
                   (%xdata-fail 50 operator-name
                                "~A: expected (APPNAME (code . value) ...), got ~S."
                                operator-name group))
                  (t
                   (values
                    (+ (* unit-bytes (1+ (%xdata-string-units (car group) unit-bytes)))
                       (loop for pair in (cdr group)
                             sum (or (and (consp pair)
                                          (xdata-group-byte-size (car pair) (cdr pair)
                                                                 :bricscad unit-bytes))
                                     0)))
                    0))))
          ;; AutoCAD: every application; NIL on invalid content.
          (let ((total 0))
            (dolist (group groups (values total 0))
              (unless (%xdata-application-group-p group)
                (return (values nil 50)))
              (when (null (host-tblsearch (current-evaluation-host) "APPID"
                                          (autolisp-string-value (car group))))
                (return (values nil 50)))
              (when (cdr group)
                (incf total 3)
                (dolist (pair (cdr group))
                  (let ((size (and (consp pair)
                                   (xdata-group-byte-size (car pair) (cdr pair) :autocad))))
                    (unless size
                      (return-from xdata-list-byte-size (values nil 48)))
                    (incf total size))))))))))

(defun xdata-attached-byte-size (xdata)
  "The bytes the xdata XDATA (as read back from an object) takes off the
XDROOM budget under the current dialect's model."
  (let ((bricscad-p (eq (%xdata-size-model) :bricscad)))
    (loop for group in (%xdata-application-groups xdata "XDROOM")
          when (%xdata-application-group-p group)
            sum (let ((groups (loop for pair in (cdr group)
                                    sum (or (and (consp pair)
                                                 (xdata-group-byte-size
                                                  (car pair) (cdr pair) :autocad))
                                            0))))
                  (cond (bricscad-p (+ 10 groups))
                        ((cdr group) (+ 3 groups))
                        (t 0))))))

(defun builtin-xdsize (xdata)
  ;; AutoCAD answers NIL (and sets ERRNO) on invalid content; BricsCAD
  ;; sizes whatever it is given. A non-list argument is an error.
  (unless (listp xdata)
    (%xdata-fail 48 "XDSIZE" "XDSIZE expects an xdata list, got ~S." xdata))
  (when (null xdata)                    ; an error on both products (probe-functions-seldom-used.lsp)
    (signal-builtin-argument-error :invalid-proper-list-argument "XDSIZE" "XDSIZE expects an xdata list, got nil."))
  (when (and (typep (first xdata) 'autolisp-string) (not (%bricscad-product-p)))
    (%xdata-fail 50 "XDSIZE" "XDSIZE expects a list of lists of applications, got ~S." xdata))
  (multiple-value-bind (size errno) (xdata-list-byte-size xdata "XDSIZE")
    (errno-and-return errno size)))

(defun builtin-xdroom (ename)
  ;; The room left for xdata on ENAME: the budget minus the xdata every
  ;; application has attached. nil (ERRNO 2) when ENAME names no live
  ;; object, as ENTGET.
  (let ((data (host-entget (current-evaluation-host)
                           (require-ename ename "XDROOM")
                           (list (make-autolisp-string "*")))))
    (if data
        (let ((cell (find-if (lambda (pair) (and (consp pair) (eql (car pair) -3)))
                             data)))
          (errno-and-return
           0 (- +xdata-byte-budget+
                (if cell (xdata-attached-byte-size (cdr cell)) 0))))
        (errno-and-return 2 nil))))

;;; --- Phase 11: sysvar access --------------------------------------

(defun %dispatch-lispsys-foreign-dialect-diagnostic (operator-name)
  "Emit enc-foreign-dialect when user code touches LISPSYS under a
dialect that does not own it. LISPSYS is AutoCAD's from 2021 and
BricsCAD's from V23 (the :LISPSYS feature row; BricsCAD V26 measured at
0): the vendor dialects that have it are silent. clautolisp warns to flag
non-portable code, but still permits the access — encoding-dispatch.
issue, section 'Per-dialect behavior / --strict / --bricscad /
--clautolisp', and the user's answer to the LISPSYS open question
('warn loudly, do not forbid')."
  (let* ((dialect (current-evaluation-dialect))
         (name (clautolisp.autolisp-reader:autolisp-dialect-template-name dialect)))
    (cond
      ((ignore-errors (clautolisp.autolisp-reader:dialect-feature-for dialect :lispsys))
       nil) ; native; silent.
      ((eq name :strict)
       (clautolisp.autolisp-runtime:signal-encoding-diagnostic
        :enc-extension-used
        "~A on LISPSYS: a vendor sysvar, foreign to --strict."
        operator-name))
      ((eq name :clautolisp)
       (clautolisp.autolisp-runtime:signal-encoding-diagnostic
        :enc-foreign-dialect
        "~A on LISPSYS: a vendor sysvar, foreign to --clautolisp."
        operator-name))
      (t nil))))

(defun %validate-lispsys-value (raw-value)
  "Enforce LISPSYS's documented {0,1,2} domain. RAW-VALUE is the
post-coerce-sysvar-value integer the host would otherwise store.
Out-of-range values emit enc-lispsys-out-of-range; the write itself
still proceeds (the runtime stays a faithful mock of the vendor
behaviour, which silently accepts out-of-range writes on some
builds) so user code stays runnable."
  (when (and (integerp raw-value)
             (not (member raw-value '(0 1 2))))
    (clautolisp.autolisp-runtime:signal-encoding-diagnostic
     :enc-lispsys-out-of-range
     "(setvar \"LISPSYS\" ~A): valid values are 0 (legacy MBCS), 1, or 2 (Unicode)."
     raw-value)))

(defun %lispsys-name-p (string)
  (and (stringp string) (string-equal string "LISPSYS")))

;;; --- CL drop: CLAUTOLISPDROP / CLAL-COMMON-LISP / CLAL-BACK ----------
;;;
;;; A developer escape hatch from AutoLISP into a live Common Lisp REPL
;;; running inside the clautolisp image (cl-debugging.issue). The AutoLISP
;;; symbol CLAL-COMMON-LISP is unbound by default; setting the read/write
;;; sysvar CLAUTOLISPDROP to 1 shadows it with the builtin below (saving,
;;; and on 0 restoring, any user binding). The CL REPL, CLAL-BACK and
;;; *CLAL-ON-ERROR* live in COMMON-LISP-USER, the package the dropped REPL
;;; reads in (the issue's "must be present in COMMON-LISP-USER").

(defvar common-lisp-user::*clal-on-error* :debug
  "Policy for an unhandled Common Lisp error while CLAL-COMMON-LISP evaluates
a form or runs its REPL, including an error converting the result
(cl-debugging.issue): :DEBUG invokes the native CL debugger (the default),
:ERROR signals a catchable AutoLISP error (VL-CATCH-ALL-APPLY sees it),
:IGNORE returns AutoLISP nil, and any other value is returned — converted to
AutoLISP when it is a convertible CL object, or as-is when it is already an
AutoLISP object.")

(defvar %clal-back-tag (list '#:clal-back)
  "Unique CATCH tag that CLAL-BACK throws to, to leave the dropped CL REPL.")

(defun common-lisp-user::clal-back (&optional value)
  "Return from the innermost dropped Common Lisp REPL to AutoLISP, yielding
VALUE (default nil) from the CLAL-COMMON-LISP call (cl-debugging.issue)."
  (throw %clal-back-tag value))

(defun %clal-al->cl (value)
  "Convert an AutoLISP VALUE to a Common Lisp form (cl-debugging.issue):
integers, reals and nil pass through; strings unwrap to CL strings; symbols
are re-read with CL:READ under the current CL *package* / *readtable* (so
'(foo cl:car :kw) can become (CL-USER::FOO CL:CAR :KW)); conses convert car
and cdr recursively; any other AutoLISP object passes through unchanged."
  (typecase value
    (null            nil)
    (real            value)             ; integers and doubles pass through
    (autolisp-string (autolisp-string-value value))
    (autolisp-symbol (values (read-from-string (autolisp-symbol-name value))))
    (cons            (cons (%clal-al->cl (car value))
                           (%clal-al->cl (cdr value))))
    (t               value)))

(defun %clal-cl->al (value &optional (seen (make-hash-table :test 'eq)))
  "Convert a Common Lisp VALUE to an AutoLISP object (cl-debugging.issue): a
CL integer in AutoLISP range passes through (else a CL error); a float is cast
to double-float; a string is wrapped; a keyword becomes an AutoLISP symbol
whose name is the keyword name prefixed by a colon; a cons converts car and
cdr recursively (a cycle is a CL error); any other symbol is PRIN1-TO-STRING'd,
upcased and interned as an AutoLISP symbol (its package qualification thus
follows the current CL *package*); an object already an AutoLISP value is
returned as-is; anything else is a CL error."
  (typecase value
    (null    nil)
    (integer (if (or (typep value '(signed-byte 32))
                     (and (typep value '(signed-byte 64))
                          (= 64 (%integer-bits))))
                 value
                 (error "CLAL-COMMON-LISP: integer ~A is out of the AutoLISP range."
                        value)))
    (float   (coerce value 'double-float))
    (string  (make-autolisp-string value))
    (keyword (intern-autolisp-symbol
              (concatenate 'string ":" (symbol-name value))))
    (cons
     (when (gethash value seen)
       (error "CLAL-COMMON-LISP: cannot convert a circular structure to AutoLISP."))
     (setf (gethash value seen) t)
     (prog1 (cons (%clal-cl->al (car value) seen)
                  (%clal-cl->al (cdr value) seen))
       (remhash value seen)))
    (symbol  (intern-autolisp-symbol (string-upcase (prin1-to-string value))))
    (t       (if (clautolisp.autolisp-runtime:runtime-value-p value)
                 value
                 (error "CLAL-COMMON-LISP: cannot convert ~S to an AutoLISP object."
                        value)))))

(defun %clal-error-action (condition)
  "Apply COMMON-LISP-USER::*CLAL-ON-ERROR* to CONDITION. :DEBUG enters the
native CL debugger in the error's context; :ERROR re-signals as a catchable
AutoLISP error; otherwise the policy value itself is produced as the result —
returned via the caller's DONE block. Meant to run as a HANDLER-BIND handler."
  (let ((policy common-lisp-user::*clal-on-error*))
    (cond
      ((eq policy :debug)  (let ((*debugger-hook* nil)) (invoke-debugger condition)))
      ((eq policy :error)  (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
                            :clal-common-lisp-error "CLAL-COMMON-LISP: ~A" condition))
      (t                   policy))))     ; :IGNORE (nil) or a value; caller returns it

(defun %clal-guarded (thunk)
  "Call THUNK (which returns an AutoLISP value) under *CLAL-ON-ERROR*. On a CL
error the policy decides: :DEBUG debugger, :ERROR AutoLISP error, :IGNORE nil,
otherwise the policy value converted to AutoLISP (as-is if already AutoLISP)."
  (block done
    (handler-bind
        ((error (lambda (condition)
                  (let ((policy (%clal-error-action condition)))
                    ;; Reached only for :IGNORE / value policies (the others
                    ;; transfer control); convert a CL policy value out.
                    (return-from done
                      (cond ((eq policy :ignore) nil)
                            ((clautolisp.autolisp-runtime:runtime-value-p policy) policy)
                            (t (%clal-cl->al policy))))))))
      (funcall thunk))))

(defun %clal-eval-cl (form)
  "Evaluate the CL FORM, returning the list of its CL values, honoring
*CLAL-ON-ERROR* on error. Used by the REPL, which prints the raw CL values."
  (block done
    (handler-bind
        ((error (lambda (condition)
                  (let ((policy (%clal-error-action condition)))
                    (return-from done
                      (if (eq policy :ignore) (list nil) (list policy)))))))
      (multiple-value-list (eval form)))))

(defun %clal-repl ()
  "Run an interactive Common Lisp REPL in COMMON-LISP-USER until (CLAL-BACK) or
end of input, reading from *STANDARD-INPUT* and printing to *STANDARD-OUTPUT*.
Returns the AutoLISP-converted value passed to CLAL-BACK (nil by default)."
  (let ((*package* (find-package '#:common-lisp-user))
        (eof (list '#:eof)))
    (%clal-cl->al
     (catch %clal-back-tag
       (loop
         (fresh-line)
         (write-string "CL-USER> ")
         (finish-output)
         (let ((form (read *standard-input* nil eof)))
           (when (eq form eof) (return nil))
           (with-simple-restart (abort "Return to the CLAL Common Lisp REPL.")
             (dolist (v (%clal-eval-cl form))
               (fresh-line)
               (prin1 v))
             (terpri))))))))

(defun builtin-clal-common-lisp (&optional (arg nil argp))
  "CLAL-COMMON-LISP (cl-debugging.issue): with no argument, run an interactive
Common Lisp REPL in COMMON-LISP-USER (leave it with (CLAL-BACK)); with a string
argument, READ one CL form from it and evaluate it; with any other AutoLISP
argument, structurally convert it to a CL form and evaluate it. The primary
value is converted back to an AutoLISP object. Errors follow *CLAL-ON-ERROR*."
  (cond
    ((not argp) (%clal-repl))
    ((typep arg 'autolisp-string)
     (let ((source (autolisp-string-value arg)))
       (%clal-guarded (lambda ()
                        (%clal-cl->al (eval (values (read-from-string source))))))))
    (t (%clal-guarded (lambda () (%clal-cl->al (eval (%clal-al->cl arg))))))))

(defun common-lisp-user::clal-common-lisp (&optional (form nil formp))
  "From Common Lisp: with no argument run the dropped CL REPL; with a string,
READ then EVAL it; otherwise EVAL FORM. Returns the raw CL value. Companion in
COMMON-LISP-USER to the AutoLISP CLAL-COMMON-LISP builtin (cl-debugging.issue)."
  (cond
    ((not formp)     (%clal-repl))
    ((stringp form)  (eval (values (read-from-string form))))
    (t               (eval form))))

(defvar *clautolisp-drop-active* nil
  "T while CLAUTOLISPDROP has shadowed CLAL-COMMON-LISP with the builtin.")

(defvar *clautolisp-drop-saved-binding* nil
  "The pre-shadow binding of CLAL-COMMON-LISP as (BOUND-P . FUNCTION), or NIL
when nothing is currently shadowed.")

(defun %clautolisp-drop-name-p (string)
  (and (stringp string) (string-equal string "CLAUTOLISPDROP")))

(defun %apply-clautolisp-drop (level)
  "React to a CLAUTOLISPDROP write (cl-debugging.issue): a non-zero LEVEL shadows
the AutoLISP symbol CLAL-COMMON-LISP with the builtin, saving any user binding;
LEVEL 0 restores that saved binding (or unbinds when there was none). Idempotent
— a write that does not change the shadow state is a no-op, so a user binding is
never overwritten by a redundant (setvar \"CLAUTOLISPDROP\" 1)."
  (let ((symbol (intern-autolisp-symbol "CLAL-COMMON-LISP")))
    (cond
      ((and (not (zerop level)) (not *clautolisp-drop-active*))
       ;; Save the raw cell (value view) so a user binding to either a
       ;; value or a function is preserved (Lisp-1: one cell — the issue's
       ;; "to a value or a function").
       (setf *clautolisp-drop-saved-binding*
             (cons (clautolisp.autolisp-runtime:autolisp-symbol-value-bound-p symbol)
                   (clautolisp.autolisp-runtime:autolisp-symbol-value symbol)))
       (set-autolisp-symbol-function
        symbol (make-core-builtin-subr "CLAL-COMMON-LISP" #'builtin-clal-common-lisp))
       (setf *clautolisp-drop-active* t))
      ((and (zerop level) *clautolisp-drop-active*)
       (destructuring-bind (bound-p . saved) *clautolisp-drop-saved-binding*
         (if bound-p
             (clautolisp.autolisp-runtime:set-autolisp-symbol-value symbol saved)
             (clautolisp.autolisp-runtime:autolisp-makunbound symbol)))
       (setf *clautolisp-drop-saved-binding* nil
             *clautolisp-drop-active* nil)))))

(defun builtin-getcname (name)
  "GETCNAME: \"_LINE\" -> the local name, a local name -> \"_LINE\", or nil
when the command is unknown (the host's table, cadtui-locale-probe-getcname).
A non-string is a bad argument, as on both products."
  (let* ((string (autolisp-string-value (require-string name "GETCNAME")))
         (other (host-getcname (current-evaluation-host) string)))
    (and other (make-autolisp-string other))))

;;; --- Keyboard command aliases (spec: Commands, Keyboard command aliases) --
;;;
;;; The aliases of the session (L -> LINE ...) are the host's: the specified
;;; table of its locale and product (autolisp-spec/documentation/aliases.sexp),
;;; or the aliases of a .pgp file CLAL-LOAD-PGP installed. A .pgp line
;;; ALIAS,*COMMAND defines an alias; the other lines (comments, external
;;; commands DEL,DEL,8,prompt,) define none. An alias defined twice takes its
;;; later definition: the products' files put the user's aliases at the end
;;; so that they override the shipped ones.

(defun %pgp-blank-p (char)
  (member char '(#\Space #\Tab #\Return #\Page)))

(defun parse-pgp-text (text)
  "The command aliases the .pgp TEXT defines: (ALIAS . COMMAND) CL strings,
upper case, in the order of their first definition, an alias defined twice
taking its later definition."
  (let ((table '()))
    (with-input-from-string (in text)
      (loop for raw = (read-line in nil nil)
            while raw
            do (let* ((line (string-trim '(#\Space #\Tab #\Return #\Page) raw))
                      (comma (position #\, line)))
                 (when (and comma (plusp comma) (char/= #\; (char line 0)))
                   (let ((alias (string-right-trim '(#\Space #\Tab) (subseq line 0 comma)))
                         (rest (string-left-trim '(#\Space #\Tab) (subseq line (1+ comma)))))
                     (when (and (plusp (length rest))
                                (char= #\* (char rest 0))
                                (notany #'%pgp-blank-p alias))
                       (let ((command (string-trim '(#\Space #\Tab) (subseq rest 1))))
                         (when (and (plusp (length command))
                                    (not (find #\, command))
                                    (notany #'%pgp-blank-p command))
                           (let* ((alias (string-upcase alias))
                                  (command (string-upcase command))
                                  (cell (assoc alias table :test #'string=)))
                             (if cell
                                 (setf (cdr cell) command)
                                 (push (cons alias command) table)))))))))))
    (nreverse table)))

(defun %pgp-file-text (path)
  "The text of the .pgp file PATH: UTF-16 after its BOM, otherwise UTF-8
(BOM or not), a file that is not UTF-8 read in the platform's code page --
MacRoman on macOS (AutoCAD for Mac's French acad.pgp), windows-1252
elsewhere; the platform is the dialect's, else the system's."
  (let ((octets (with-open-file (in path :element-type '(unsigned-byte 8))
                  (let ((buffer (make-array (file-length in)
                                            :element-type '(unsigned-byte 8))))
                    (subseq buffer 0 (read-sequence buffer in))))))
    (flet ((bom-p (a b) (and (>= (length octets) 2)
                             (= a (aref octets 0)) (= b (aref octets 1)))))
      (cond
        ((bom-p #xFF #xFE)
         (babel:octets-to-string octets :start 2 :encoding :utf-16le :errorp nil))
        ((bom-p #xFE #xFF)
         (babel:octets-to-string octets :start 2 :encoding :utf-16be :errorp nil))
        (t
         (clautolisp.autolisp-reader.internal::decode-autocad-source-octets
          octets (list :utf-8-or (if (eq :macos (%pgp-platform)) :mac-roman :cp1252))))))))

(defun %pgp-platform ()
  (or (ignore-errors
       (clautolisp.autolisp-reader:autolisp-dialect-platform (current-evaluation-dialect)))
      (if (uiop:os-macosx-p) :macos :other)))

(defun %resolve-pgp-file (filename operator)
  "The file FILENAME names, found as FINDFILE finds it (the support and
trusted paths), .pgp assumed when it has no extension; NIL when none."
  (let ((value (autolisp-string-value (require-string filename operator))))
    (and (string/= value "")
         (resolve-existing-file
          (if (filename-extension-present-p (normalize-path-string value))
              value
              (concatenate 'string value ".pgp"))
          (append (%effective-support-dirs) (%secureload-trusted-dirs))))))

(defun %read-pgp-aliases (filename operator)
  "(values ALIASES FOUND-P): the aliases of the .pgp file FILENAME names."
  (let ((path (%resolve-pgp-file filename operator)))
    (if path
        (handler-case (values (parse-pgp-text (%pgp-file-text path)) t)
          (file-error () (values nil nil)))
        (values nil nil))))

(defun %autolisp-alias-list (aliases)
  (mapcar (lambda (pair)
            (cons (make-autolisp-string (car pair))
                  (make-autolisp-string (cdr pair))))
          aliases))

(defun builtin-clal-read-pgp (filename)
  "CLAL-READ-PGP: the command aliases the .pgp file FILENAME defines, a list
of (\"ALIAS\" . \"COMMAND\"); nil when there is no such file. The session is
not changed."
  (multiple-value-bind (aliases found-p) (%read-pgp-aliases filename "CLAL-READ-PGP")
    (and found-p (%autolisp-alias-list aliases))))

(defun builtin-clal-load-pgp (&optional filename)
  "CLAL-LOAD-PGP: make the aliases of the .pgp file FILENAME the session's,
as the products' REINIT does with their alias file, and return their number;
nil, the session unchanged, when there is no such file. Without FILENAME
(or nil), the specified table of the session's locale and product is put
back."
  (let ((host (current-evaluation-host)))
    (if (null filename)
        (progn (setf (host-command-aliases host) :specified)
               (length (host-command-aliases host)))
        (multiple-value-bind (aliases found-p)
            (%read-pgp-aliases filename "CLAL-LOAD-PGP")
          (when found-p
            (setf (host-command-aliases host) aliases)
            (length aliases))))))

(defun builtin-clal-command-alias (alias)
  "CLAL-COMMAND-ALIAS: the command the keyboard alias ALIAS stands for in the
session (\"L\" -> \"LINE\", \"LIGNE\" under fr_FR), nil when it is none."
  (let* ((string (autolisp-string-value (require-string alias "CLAL-COMMAND-ALIAS")))
         (command (cdr (assoc (string-trim '(#\Space #\Tab) string)
                              (host-command-aliases (current-evaluation-host))
                              :test #'string-equal))))
    (and command (make-autolisp-string command))))

(defun builtin-clal-command-aliases ()
  "CLAL-COMMAND-ALIASES: the session's keyboard aliases, a list of
(\"ALIAS\" . \"COMMAND\")."
  (%autolisp-alias-list (host-command-aliases (current-evaluation-host))))

;;; Command option keywords (spec: Commands, Command option keywords)

(defun option-keyword-abbreviation (keyword)
  "The abbreviation a prompt offers for its option KEYWORD: the capitals inside
a trailing parenthesis when they are all capitals (\"étendu (ET)\" -> \"ET\"),
else the capital letters of KEYWORD (\"aNnuler\" -> \"N\", \"ANgle\" -> \"AN\");
KEYWORD itself when it has none."
  (let* ((open (position #\( keyword :from-end t))
         (close (and open (position #\) keyword :start open)))
         (inside (and close (subseq keyword (1+ open) close))))
    (if (and inside (plusp (length inside)) (notany #'lower-case-p inside))
        inside
        (let ((caps (remove-if-not #'upper-case-p
                                   (if open (subseq keyword 0 open) keyword))))
          (if (plusp (length caps)) caps keyword)))))

(defun %session-option-keywords (command operator)
  (host-option-keywords (current-evaluation-host)
                        (autolisp-string-value (require-string command operator))))

(defun %bare-keyword (keyword operator)
  (string-trim '(#\Space #\Tab)
               (autolisp-string-value (require-string keyword operator))))

(defun builtin-clal-option-keywords (command)
  "CLAL-OPTION-KEYWORDS: the option keywords of COMMAND (\"_OFFSET\") in the
session, a list of (\"INTERNATIONAL\" . \"LOCAL\"); nil when the session has
no translation for it."
  (mapcar (lambda (entry)
            (cons (make-autolisp-string (first entry))
                  (make-autolisp-string (second entry))))
          (%session-option-keywords command "CLAL-OPTION-KEYWORDS")))

(defun builtin-clal-option-keyword (command keyword)
  "CLAL-OPTION-KEYWORD: the session's local form of COMMAND's international
option KEYWORD (a leading _ is ignored): (clal-option-keyword \"_OFFSET\"
\"Through\") -> \"Par\" under AutoCAD fr_FR; nil when it has none."
  (let* ((entries (%session-option-keywords command "CLAL-OPTION-KEYWORD"))
         (name (string-left-trim "_" (%bare-keyword keyword "CLAL-OPTION-KEYWORD")))
         (entry (find name entries :key #'first :test #'string-equal)))
    (and entry (make-autolisp-string (second entry)))))

(defun builtin-clal-international-option-keyword (command input)
  "CLAL-INTERNATIONAL-OPTION-KEYWORD: the international option keyword of
COMMAND that INPUT stands for in the session: _X names the international
keyword X; otherwise INPUT is a whole local keyword or the abbreviation of a
measured one (\"N\" -> \"Undo\" for AutoCAD fr_FR _CHAMFER). Nil when it is
none."
  (let* ((operator "CLAL-INTERNATIONAL-OPTION-KEYWORD")
         (entries (%session-option-keywords command operator))
         (text (%bare-keyword input operator))
         (entry (if (and (plusp (length text)) (char= #\_ (char text 0)))
                    (find (subseq text 1) entries :key #'first :test #'string-equal)
                    (or (find text entries :key #'second :test #'string-equal)
                        (find-if (lambda (entry)
                                   (and (eq (third entry) :measured)
                                        (string-equal
                                         text
                                         (option-keyword-abbreviation (second entry)))))
                                 entries)))))
    (and entry (make-autolisp-string (first entry)))))

(defun builtin-getvar (name)
  ;; NIL is nil on BricsCAD, an error on AutoCAD 2022, which takes a symbol for
  ;; its name -- "(or stringp symbolp)" -- as the string functions do
  ;; (catalogue cases 335, 336).
  (when (null name)
    (%divergence "nil-argument" "GETVAR" "nil" "an error" "nil")
    (when (%bricscad-product-p)
      (return-from builtin-getvar nil)))
  ;; A symbol is taken by its name, on BricsCAD V25 as well (probe-evaluation-2.lsp, 2026-12-30); so by SETVAR.
  (let ((string (if (typep name 'autolisp-symbol)
                    (autolisp-symbol-name name)
                    (%string-or-symbol-name name "GETVAR"))))
    (when (%lispsys-name-p string)
      ;; Absent under strict: nil, without a diagnostic, so that code guarded
      ;; by (getvar "LISPSYS") takes its portable branch.
      (when (clautolisp.autolisp-runtime:foreign-operators-absent-p)
        (return-from builtin-getvar nil))
      (%dispatch-lispsys-foreign-dialect-diagnostic "GETVAR"))
    (let ((host (%sysvar-host (current-evaluation-host))))
      (view-variable-in-ucs host string (host-getvar host string)))))

(defun lispsys-registry-key (&optional (dialect (ignore-errors (current-evaluation-dialect))))
  "Where LISPSYS is persisted for DIALECT's product, the way the vendor keeps
it in the registry: HKEY_CURRENT_USER\\Software\\clautolisp\\Variables\\<product>
\(AutoCAD / BricsCAD / clautolisp) -- per product, so an AutoCAD dialect's
setting does not leak into a BricsCAD one (spec: clautolisp: LISPSYS,
persisted and read at launch)."
  (let ((product (and dialect (ignore-errors
                               (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))))
    (concatenate 'string "HKEY_CURRENT_USER\\Software\\clautolisp\\Variables\\"
                 (case product (:autocad "AutoCAD") (:bricscad "BricsCAD") (t "clautolisp")))))

(defun %persist-lispsys (value)
  "Save a valid (setvar \"LISPSYS\" n) in the host's registry store: like
AutoCAD's, the value governs the NEXT session (restart-level)."
  (when (member value '(0 1 2))
    (ignore-errors
     (host-registry-write (current-evaluation-host) (lispsys-registry-key) "LISPSYS"
                          (princ-to-string value)))))

(defun builtin-setvar (name value)
  (let ((string (if (and name (typep name 'autolisp-symbol))
                    (autolisp-symbol-name name)
                    (autolisp-string-value (require-string name "SETVAR")))))
    (when (%lispsys-name-p string)
      (when (clautolisp.autolisp-runtime:foreign-operators-absent-p)
        ;; as for any unknown variable
        (clautolisp.autolisp-runtime:signal-autolisp-runtime-error-errno
         0 :unknown-sysvar "There is no system variable named ~A." string))
      (%dispatch-lispsys-foreign-dialect-diagnostic "SETVAR")
      (%validate-lispsys-value value))
    (let ((result (host-setvar (%sysvar-host (current-evaluation-host))
                              string value)))
      (when (%lispsys-name-p string)
        (%persist-lispsys value))
      ;; Remember it, so a dialect that hides this sysvar MASKS the
      ;; setting instead of destroying it (pjb's ruling, recorded in
      ;; secureload.lisp's controller header).
      (note-sysvar-user-value string value)
      (when (%clautolisp-drop-name-p string)
        (%apply-clautolisp-drop
         (%host-sysvar-integer (current-evaluation-host) "CLAUTOLISPDROP" 0)))
      result)))

;;; --- clautolisp extensions (clal-*) -------------------------------
;;;
;;; The CLAL-* prefix marks functions that are NOT documented by
;;; either Autodesk or Bricsys; they are clautolisp-specific helpers
;;; that improve REPL ergonomics without entering the host-namespace
;;; that vendor code might reserve. See autolisp-spec §16 ~clautolisp
;;; Extensions~ for the normative entries.

(defun substring-match-ci-p (needle haystack)
  "True iff NEEDLE occurs in HAYSTACK, case-insensitively."
  (search needle haystack :test #'char-equal))

(defun builtin-clal-sysvar-list ()
  "Return the sorted list of sysvar-name strings known to the host."
  (mapcar #'make-autolisp-string
          (host-sysvar-names (current-evaluation-host))))

(defun builtin-clal-command-log ()
  "Return the host's recorded (command ...) token sequences, oldest
first: a list of token lists, each token an AutoLISP string exactly
as routed to the host command channel (\"\" = RETURN, \"\\\\\" =
PAUSE). Under cador this is the session's full COMMAND record;
backends without a command log raise :host-not-supported."
  (mapcar (lambda (tokens)
            (mapcar #'make-autolisp-string tokens))
          (host-command-log (current-evaluation-host))))

(defun builtin-clal-sysvar-apropos (pattern)
  "Return the subset of (clal-sysvar-list) whose names contain
PATTERN as a case-insensitive substring. PATTERN is an AutoLISP
string; the comparison is case-insensitive so (clal-sysvar-apropos
\"ang\") and (clal-sysvar-apropos \"ANG\") return the same list."
  (let* ((needle (autolisp-string-value (require-string pattern "CLAL-SYSVAR-APROPOS")))
         (all    (host-sysvar-names (current-evaluation-host))))
    (mapcar #'make-autolisp-string
            (remove-if-not (lambda (name)
                             (substring-match-ci-p needle name))
                           all))))

(defun %codepage-canonical-known-p (raw)
  "True when RAW is a codepage / encoding spelling clautolisp can map
to its canonical form (CP-NNNN / Unicode / ANSI). Used to gate
ENC-UNKNOWN-CODEPAGE emission so we don't fire on every pass-through
of an already-known UTF-* / ISO-* / etc. spelling."
  (or (null raw)
      (zerop (length raw))
      (and (>= (length raw) 3) (string-equal "CP-" raw :end2 3))
      (and (>= (length raw) 5) (string-equal "ANSI_" raw :end2 5))
      (and (>= (length raw) 8) (string-equal "WINDOWS-" raw :end2 8))
      (and (>= (length raw) 3)
           (string-equal "CP" raw :end2 2)
           (every #'digit-char-p (subseq raw 2)))
      (string-equal raw "ANSI")
      (clautolisp.autolisp-runtime:resolve-encoding-spelling-alias raw)
      (string-equal raw "MBCS")
      (string-equal raw "US-ASCII")
      (string-equal raw "ASCII")
      (and (>= (length raw) 4) (string-equal "UTF-" raw :end2 4))
      (and (>= (length raw) 4) (string-equal "UTF8" raw :end2 4))
      (and (>= (length raw) 4) (string-equal "ISO-" raw :end2 4))))

(defun %canonical-codepage-string (raw)
  "Map a SYSCODEPAGE / DWGCODEPAGE-form string to the clautolisp
canonical form (`CP-NNNN' / `UTF-8' / `ISO-8859-1' / `US-ASCII' /
`ANSI'). Vendor strings (`ANSI_1252', `WINDOWS-1252', `CP1252')
collapse onto `CP-1252'; encoding names already in canonical form
pass through unchanged; the empty string maps to `ANSI' to
preserve the \"host-dependent\" placeholder semantics.

Emits ENC-UNKNOWN-CODEPAGE for spellings clautolisp does not
recognise (typos, vendor-specific aliases not in the table). The
helper still returns the input string so downstream code keeps
working — the diagnostic is purely informational, matching the
fall-back behaviour the spec mandates.

See issues/closed/encoding-dispatch.issue, section `Code pages: the
ANSI row, expanded'."
  (cond
    ((null raw) "ANSI")
    ((zerop (length raw)) "ANSI")
    ;; Already in clautolisp canonical form.
    ((and (>= (length raw) 3)
          (string-equal "CP-" raw :end2 3))
     raw)
    ;; BricsCAD macOS reports "MAC_ROMAN": the spelling-alias table's
    ;; canonical name ("MAC-ROMAN").
    ((clautolisp.autolisp-runtime:resolve-encoding-spelling-alias raw)
     (values (clautolisp.autolisp-runtime:resolve-encoding-spelling-alias raw)))
    ;; Vendor "ANSI_NNNN" → "CP-NNNN".
    ((and (>= (length raw) 5)
          (string-equal "ANSI_" raw :end2 5))
     (concatenate 'string "CP-" (subseq raw 5)))
    ;; clautolisp canonical encoding name "WINDOWS-NNNN" → "CP-NNNN".
    ((and (>= (length raw) 8)
          (string-equal "WINDOWS-" raw :end2 8))
     (concatenate 'string "CP-" (subseq raw 8)))
    ;; Bare "CPNNNN" (no hyphen) → "CP-NNNN".
    ((and (>= (length raw) 3)
          (string-equal "CP" raw :end2 2)
          (every #'digit-char-p (subseq raw 2)))
     (concatenate 'string "CP-" (subseq raw 2)))
    ;; Unicode / ASCII / other already-canonical names — pass through.
    (t
     (unless (%codepage-canonical-known-p raw)
       (clautolisp.autolisp-runtime:signal-encoding-diagnostic
        :enc-unknown-codepage
        "Codepage ~S is not recognised by clautolisp; falling back to it as-is."
        raw))
     raw)))

(defun %host-sysvar-string (host name)
  "Fetch a string-valued sysvar from HOST and return it as a CL
string (unwrapping the autolisp-string wrapper applied by
present-sysvar-value). Returns nil when the sysvar is absent or
its value is not a string."
  (let ((raw (host-getvar (%sysvar-host host) name)))
    (cond
      ((null raw) nil)
      ((typep raw 'autolisp-string) (autolisp-string-value raw))
      ((stringp raw) raw)
      (t nil))))

(defun builtin-clal-system-codepage ()
  "Wrap (getvar \"SYSCODEPAGE\") and return the canonical clautolisp
codepage spelling (`CP-1252', `UTF-8', `ANSI', …). The raw sysvar
may carry the vendor `ANSI_1252' form on a CAD-process bridge or
the clautolisp `WINDOWS-1252' / `UTF-8' form when the in-process
engine is running; both collapse onto the same canonical answer."
  (let ((host (current-evaluation-host)))
    (make-autolisp-string
     (%canonical-codepage-string (%host-sysvar-string host "SYSCODEPAGE")))))

(defun builtin-clal-drawing-codepage ()
  "Wrap (getvar \"DWGCODEPAGE\") and return the canonical clautolisp
codepage spelling, same vocabulary as CLAL-SYSTEM-CODEPAGE.
Defaults to SYSCODEPAGE when no drawing has been loaded — the
catalogue-time default the launch wiring writes through."
  (let ((host (current-evaluation-host)))
    (make-autolisp-string
     (%canonical-codepage-string (%host-sysvar-string host "DWGCODEPAGE")))))

(defun builtin-clal-codepage-mismatch-p ()
  "Return T when the canonical DWGCODEPAGE differs from the
canonical SYSCODEPAGE, nil otherwise. Cheap defensive check
before loading drawing-authored text: a mismatch means strings
authored under one ANSI codepage may garble when interpreted
under another."
  (let* ((host (current-evaluation-host))
         (sys (%canonical-codepage-string
               (%host-sysvar-string host "SYSCODEPAGE")))
         (dwg (%canonical-codepage-string
               (%host-sysvar-string host "DWGCODEPAGE"))))
    (if (string= sys dwg) nil (autolisp-true))))

;;; --- aldo debugger configuration (CLAL-*-ALDO-CONFIGURATION) -------
;;;
;;; The canonical configuration store is the AutoLISP global variable
;;; *CLAL-ALDO-CONFIGURATION* (command reference §8): an assoc-list of
;;; (KEY . VALUE) read at start-up from $XDG_CONFIG_HOME/clautolisp/aldo.conf
;;; (or searched along $XDG_CONFIG_DIRS), saved only on request. Persistence
;;; lives here, self-contained (the AutoLISP reader/printer + files); the
;;; debugger reads settings from the variable.

(defparameter +clal-aldo-configuration-symbol-name+ "*CLAL-ALDO-CONFIGURATION*")

(defparameter +default-aldo-configuration-source+
  "((navigator . sexp)
    (sedit-on-quit . ask)
    (navigation-history-max . 1000)
    (stack-frames-max . 50)
    (break-on-caught . nil)
    (source-window-height . 24)
    (value-line-width . 72)
    (pager . on)
    (pager-height . 24)
    (theme . unicode)
    (default-user-interface . tui)
    (default-aldb-listening-address . \"127.0.0.1\")
    (default-aldb-listening-port . 4301)
    (decorations
      (current-pp  unicode (9205))
      (current-pp  ascii   \">\")
      (enabled-bp  unicode (9208))
      (enabled-bp  ascii   \"^\")
      (disabled-bp unicode (9199))
      (disabled-bp ascii   \"_\")
      (selection   unicode (12304) (12305))
      (selection   ascii   \"[\" \"]\")))"
  "The default aldo configuration, as AutoLISP source; read into runtime values
by the AutoLISP reader.")

(defun aldo-config-symbol ()
  (intern-autolisp-symbol +clal-aldo-configuration-symbol-name+))

(defun default-aldo-configuration-value ()
  "The default configuration as AutoLISP runtime data."
  (first (clautolisp.autolisp-runtime:read-runtime-from-string
          +default-aldo-configuration-source+ :source-name "aldo-default")))

(defun aldo-configuration-value ()
  "The current value of *CLAL-ALDO-CONFIGURATION*; lazily seeds and returns the
default when the variable is unbound."
  (let ((sym (aldo-config-symbol)))
    (if (autolisp-symbol-value-bound-p sym)
        (autolisp-symbol-value sym)
        (let ((default (default-aldo-configuration-value)))
          (clautolisp.autolisp-runtime:set-variable sym default)
          default))))

;;; Where aldo.conf lives is CLAUTOLISP.CONFIGURATION's answer now.
;;;
;;; It used to be answered here TOO -- a full second implementation, XDG
;;; logic included, agreeing with the debug UI's line for line. Not
;;; carelessness: this system sits BELOW autolisp-debug-ui and cannot
;;; depend on it, so the builtin that needed the path had no access to the
;;; implementation that already existed. The rule moved down to a layer
;;; both can see instead (aldo-config-path-implemented-twice.issue).
(defun load-aldo-configuration-from (path)
  "Read the configuration from PATH (an AutoLISP sexp) and set
*CLAL-ALDO-CONFIGURATION*; return the new value, or nil if PATH is missing."
  (when (and path (present-file path))
    (let ((value (first (clautolisp.autolisp-runtime:read-runtime-from-string
                         (uiop:read-file-string path)
                         :source-name (namestring path)))))
      (clautolisp.autolisp-runtime:set-variable (aldo-config-symbol) value)
      value)))

(defvar *aldo-configuration-writer* nil
  "NIL, or a function of one argument (an output STREAM) writing
*CLAL-ALDO-CONFIGURATION* in the self-documenting form — the header, the
settings actually set, then every other known setting commented out at
its default with the values it accepts.

Why a hook rather than a call. Two commands write the same aldo.conf:
`,settings save' at DBG>, through the debug UI's writer, which has the
defaults and the per-key specs to document from; and
 (clal-save-aldo-configuration) from AutoLISP, here. Calling the first
from the second would be a layering violation — this system does not
depend on clautolisp/autolisp-debug-ui, and the dependency runs the other
way. So the layer that HAS both (the clautolisp tool, at start-up) sets
this, and saving from AutoLISP stops silently stripping the
documentation out of a file the user may be editing by hand
 (clal-save-aldo-configuration-undocumented-file.issue).

NIL keeps the bare sexp, which is what a build without the debugger UI
gets — and it still reads back identically, since the documentation is
comments.")

(defun save-aldo-configuration-to (path)
  "Write *CLAL-ALDO-CONFIGURATION* to PATH as an AutoLISP sexp (UTF-8); return
the path string (an AutoLISP string). PRIN1 semantics (PRINCP nil): the file
must READ back — a princ'd string glyph like ^ or [ is not a string when
re-read (aldo-conf-princ-serialisation bug).

Written in the self-documenting form when *ALDO-CONFIGURATION-WRITER* is
set; both forms read back as the same configuration."
  (ensure-directories-exist path)
  (with-open-file (out path :direction :output :if-exists :supersede
                            :if-does-not-exist :create :external-format :utf-8)
    (if *aldo-configuration-writer*
        (funcall *aldo-configuration-writer* out)
        (progn
          (write-string (autolisp-value->string (aldo-configuration-value) nil) out)
          (terpri out))))
  (make-autolisp-string (namestring path)))

(defun builtin-clal-load-aldo-configuration ()
  "Read *CLAL-ALDO-CONFIGURATION* from the available XDG aldo.conf and set the
variable; return the new value, or nil if no configuration file was found."
  (load-aldo-configuration-from (clautolisp.configuration:config-load-path "aldo")))

(defun builtin-clal-save-aldo-configuration ()
  "Write *CLAL-ALDO-CONFIGURATION* to $XDG_CONFIG_HOME/clautolisp/aldo.conf as
an AutoLISP sexp (UTF-8); return the path string."
  (save-aldo-configuration-to (clautolisp.configuration:config-save-path "aldo")))

(defun builtin-clal-break ()
  "Drop into the aldo debugger at the current poll point when a debug session is
active; a no-op otherwise (debugger command reference §1, programmatic entry).
Returns nil."
  (when clautolisp.autolisp-runtime:*debug-break-hook*
    (funcall clautolisp.autolisp-runtime:*debug-break-hook* nil))
  nil)

(defun builtin-clal-invoke-debugger (&optional message)
  "Like CLAL-BREAK, but show MESSAGE at the stop (debugger command reference §1).
Returns nil."
  (when clautolisp.autolisp-runtime:*debug-break-hook*
    (funcall clautolisp.autolisp-runtime:*debug-break-hook* message))
  nil)

(defun %clal-nav-name-string (value operator)
  "Coerce VALUE (a symbol or string) to a name string for the CLAL-NAV-* builtins."
  (cond
    ((typep value 'autolisp-symbol) (autolisp-symbol-name value))
    ((typep value 'autolisp-string) (autolisp-string-value value))
    (t (signal-builtin-argument-error
        :bad-argument operator "Expected a symbol or string, got ~S." value))))

(defun builtin-clal-nav-function (name)
  "Enter the aldo debugger navigating the source form of the global function
NAME — a symbol or a string (pre-debug navigation, aldo-pre-debug.issue). Lets
you observe a function and set breakpoints before it is ever called; the
function is instrumented on demand. A no-op (returns nil) unless a debug session
is active."
  (let ((string (%clal-nav-name-string name "CLAL-NAV-FUNCTION")))
    (when clautolisp.autolisp-runtime:*debug-nav-hook*
      (funcall clautolisp.autolisp-runtime:*debug-nav-hook* (list :function string))))
  nil)

(defun builtin-clal-nav-file (path &optional line)
  "Enter the aldo debugger navigating the top-level forms of the file PATH (a
string), starting at the form on or containing LINE (an integer) when given
(aldo-pre-debug.issue). A no-op (returns nil) unless a debug session is active."
  (let ((string (%clal-nav-name-string path "CLAL-NAV-FILE"))
        (line-n (cond ((null line) nil)
                      ((integerp line) line)
                      (t (signal-builtin-argument-error
                          :bad-argument "CLAL-NAV-FILE"
                          "LINE must be an integer, got ~S." line)))))
    (when clautolisp.autolisp-runtime:*debug-nav-hook*
      (funcall clautolisp.autolisp-runtime:*debug-nav-hook* (list :file string line-n))))
  nil)

(defun builtin-clal-nav-directory (&optional path)
  "Enter the aldo debugger browsing the directory PATH (a string; the current
directory when omitted), so you can walk the file system and enter files
(aldo-pre-debug.issue). A no-op (returns nil) unless a debug session is active."
  (let ((string (and path (%clal-nav-name-string path "CLAL-NAV-DIRECTORY"))))
    (when clautolisp.autolisp-runtime:*debug-nav-hook*
      (funcall clautolisp.autolisp-runtime:*debug-nav-hook* (list :directory string))))
  nil)

(defun builtin-clal-select-file (path line)
  "Select PATH:LINE as the source the debugger's `ls' command shows
(aldo-pre-debug.issue). Returns nil."
  (let ((string (%clal-nav-name-string path "CLAL-SELECT-FILE"))
        (line-n (if (integerp line) line
                    (signal-builtin-argument-error
                     :bad-argument "CLAL-SELECT-FILE"
                     "LINE must be an integer, got ~S." line))))
    (when clautolisp.autolisp-runtime:*debug-select-file-hook*
      (funcall clautolisp.autolisp-runtime:*debug-select-file-hook* string line-n)))
  nil)

(defun builtin-clal-define-debugger-command (names function &optional doc)
  "Register an AutoLISP debugger command (command reference §8). NAMES is a list
(KEY WORD…) of strings (the key must be the word initials, §0); FUNCTION is the
command body, applied to the command's parsed string arguments at dispatch; DOC
an optional help string. A no-op (returns nil) unless the debugger UI is loaded.
DEPRECATED: the equivalent of (CLAL-DEFINE-COMMAND \"ALDO\" NAMES FUNCTION [DOC])
— use that (interactor-design-revision.issue D7)."
  (when clautolisp.autolisp-runtime:*debug-define-command-hook*
    (funcall clautolisp.autolisp-runtime:*debug-define-command-hook*
             (mapcar (lambda (s) (clautolisp.autolisp-runtime:autolisp-string-value s))
                     names)
             (clautolisp.autolisp-runtime:resolve-autolisp-function-designator function)
             (and doc (clautolisp.autolisp-runtime:autolisp-string-value doc))))
  nil)

(defun %clal-interactor-name-string (name which)
  "Coerce NAME (an AutoLISP string or symbol) to a CL interactor-name string."
  (typecase name
    (clautolisp.autolisp-runtime:autolisp-symbol
     (clautolisp.autolisp-runtime:autolisp-symbol-name name))
    (t (handler-case (clautolisp.autolisp-runtime:autolisp-string-value name)
         (error ()
           (signal-builtin-argument-error
            :bad-argument which
            "INTERACTOR-NAME must be a string or symbol, got ~S." name))))))

(defun builtin-clal-define-command (interactor-name names function &optional doc)
  "Register an AutoLISP user command of the NAMED interactor
(interactor-design-revision.issue D7): (clal-define-command \"NAVI\" '(\"z\"
\"zap\") FUNCTION [DOC]). INTERACTOR-NAME is one of
(clal-list-interactor-names) — commands install whether or not the
interactor is currently active; NAMES is a list (KEY WORD…) of strings (the
key must be the word initials, §0); FUNCTION is the command body, applied to
the command's parsed string arguments at dispatch; DOC an optional help
string. User commands shadow the interactor's system commands (`command
CMD' reaches a shadowed system command). A no-op (returns nil) unless the
debugger UI is loaded."
  (when clautolisp.autolisp-runtime:*define-interactor-command-hook*
    (funcall clautolisp.autolisp-runtime:*define-interactor-command-hook*
             (%clal-interactor-name-string interactor-name "CLAL-DEFINE-COMMAND")
             (mapcar (lambda (s) (clautolisp.autolisp-runtime:autolisp-string-value s))
                     names)
             (clautolisp.autolisp-runtime:resolve-autolisp-function-designator function)
             (and doc (clautolisp.autolisp-runtime:autolisp-string-value doc))))
  nil)

;;; --- user key bindings (ncurses-key-bindings.issue) --------------------

(defun %clal-key-string (key who)
  (clautolisp.autolisp-runtime:autolisp-string-value key))

(defun builtin-clal-binding (key command)
  "Bind KEY (an Emacs-style key-sequence string, e.g. \"C-x C-f\") to COMMAND in
the debugger UI's user keymap (ncurses-key-bindings.issue). COMMAND is a command
name/line STRING (routed through the command table — window, named, and aldo
commands), or an AutoLISP function designator / form run when the key fires (in
the stopped frame). User bindings shadow the built-ins; prefix chains work.
Returns KEY, or nil when the debugger UI is not loaded."
  (when clautolisp.autolisp-runtime:*ui-binding-hook*
    (funcall clautolisp.autolisp-runtime:*ui-binding-hook*
             :bind (%clal-key-string key "CLAL-BINDING") command)
    key))

(defun builtin-clal-remove-binding (key)
  "Remove the user binding at KEY (revert to the built-in, if any). Returns T
when a binding was removed, else nil."
  (and clautolisp.autolisp-runtime:*ui-binding-hook*
       (funcall clautolisp.autolisp-runtime:*ui-binding-hook*
                :unbind (%clal-key-string key "CLAL-REMOVE-BINDING"))
       (clautolisp.autolisp-runtime:intern-autolisp-symbol "T")))

(defun builtin-clal-binding-lookup (key)
  "The command bound to KEY in the user keymap (as originally given to
CLAL-BINDING), or nil."
  (when clautolisp.autolisp-runtime:*ui-binding-hook*
    (funcall clautolisp.autolisp-runtime:*ui-binding-hook*
             :lookup (%clal-key-string key "CLAL-BINDING-LOOKUP"))))

(defun builtin-clal-map-bindings (function)
  "Call FUNCTION with (KEY-STRING COMMAND) for every user binding; returns nil.
A no-op unless the debugger UI is loaded."
  (when clautolisp.autolisp-runtime:*ui-binding-hook*
    (funcall clautolisp.autolisp-runtime:*ui-binding-hook* :map function))
  nil)

(defun builtin-clal-define-ui-command (name function)
  "Register a debugger-UI named command NAME (a string) implemented by the
AutoLISP FUNCTION (applied to the command's argument string), usable from M-x,
`,', and as a CLAL-BINDING target. Returns NAME, or nil when the UI is absent."
  (when clautolisp.autolisp-runtime:*ui-binding-hook*
    (funcall clautolisp.autolisp-runtime:*ui-binding-hook*
             :define-command (%clal-key-string name "CLAL-DEFINE-UI-COMMAND") function)
    name))

;;; --- frames / windows / faces (opaque handles; TUI module spec) --------
;;; These reach the debugger UI's tui-core objects through *ui-object-hook*.
;;; Frames and windows cross into AutoLISP as opaque, type-safe handles
;;; (#<WINDOW "name" …>, (type …) -> WINDOW); faces are named by strings. All
;;; are no-ops (nil) unless a debugger UI is loaded.

(defmacro %define-clal-ui-object-builtin (name op lambda-list)
  "Define BUILTIN-<NAME> forwarding LAMBDA-LIST to *ui-object-hook* under OP."
  `(defun ,(intern (format nil "BUILTIN-~A" name)) ,lambda-list
     (when clautolisp.autolisp-runtime:*ui-object-hook*
       (funcall clautolisp.autolisp-runtime:*ui-object-hook*
                ,op ,@(remove '&optional lambda-list)))))

(%define-clal-ui-object-builtin clal-make-frame     :make-frame     (&optional options))
(%define-clal-ui-object-builtin clal-frame-list     :frame-list     ())
(%define-clal-ui-object-builtin clal-selected-frame :selected-frame ())
(%define-clal-ui-object-builtin clal-select-frame   :select-frame   (frame))
(%define-clal-ui-object-builtin clal-delete-frame   :delete-frame   (frame))
(%define-clal-ui-object-builtin clal-frame-name     :frame-name     (frame))
(%define-clal-ui-object-builtin clal-set-frame-name   :set-frame-name   (frame name))
(%define-clal-ui-object-builtin clal-frame-width      :frame-width      (frame))
(%define-clal-ui-object-builtin clal-frame-height     :frame-height     (frame))
(%define-clal-ui-object-builtin clal-set-frame-width  :set-frame-width  (frame width))
(%define-clal-ui-object-builtin clal-set-frame-height :set-frame-height (frame height))
(%define-clal-ui-object-builtin clal-frame-device     :frame-device     (frame))
(%define-clal-ui-object-builtin clal-frame-minibuffer :frame-minibuffer (frame))
(%define-clal-ui-object-builtin clal-terminal-device-supports-vdt-p :supports-vdt-p ())
(%define-clal-ui-object-builtin clal-make-window     :make-window     (&optional options))
(%define-clal-ui-object-builtin clal-window-list     :window-list     (&optional frame minibufp))
(%define-clal-ui-object-builtin clal-selected-window :selected-window ())
(%define-clal-ui-object-builtin clal-select-window   :select-window   (window))
(%define-clal-ui-object-builtin clal-delete-window   :delete-window   (window))
(%define-clal-ui-object-builtin clal-window-name     :window-name     (window))
(%define-clal-ui-object-builtin clal-set-window-name :set-window-name (window name))
(%define-clal-ui-object-builtin clal-define-face     :define-face
                                (name &optional fg bg bold underline invert))
(%define-clal-ui-object-builtin clal-face-parameters :face-parameters (name))
(%define-clal-ui-object-builtin clal-list-faces      :list-faces      ())
;; window drawing operations (tty-safe; default to the selected window)
(%define-clal-ui-object-builtin clal-clear-window   :clear-window   (&optional window))
(%define-clal-ui-object-builtin clal-move-cursor-to :move-cursor-to (row col &optional window))
(%define-clal-ui-object-builtin clal-window-put     :window-put     (row col string &optional face window))

(defun builtin-clal-call-with-temp-window (options function)
  "Create a temporary window per OPTIONS, apply FUNCTION to its handle, and
delete the window afterwards (even on non-local exit). Returns FUNCTION's value.
A no-op (nil) unless the debugger UI is loaded."
  (when clautolisp.autolisp-runtime:*ui-object-hook*
    (funcall clautolisp.autolisp-runtime:*ui-object-hook*
             :with-temp-window options function)))

(defun %clal-dribble-interactors (interactors)
  "Convert the CLAL-DRIBBLE INTERACTORS argument to what the dribble hook
expects: NIL -> NIL (consult *CLAL-DRIBBLE-INTERACTORS*); the symbol T ->
:ALL (every interactor); a list of strings/symbols -> the CL list of name
strings."
  (cond
    ((null interactors) nil)
    ((and (typep interactors 'clautolisp.autolisp-runtime:autolisp-symbol)
          (string-equal "T" (clautolisp.autolisp-runtime:autolisp-symbol-name
                             interactors)))
     :all)
    ((consp interactors)
     (mapcar (lambda (name)
               (%clal-interactor-name-string name "CLAL-DRIBBLE"))
             interactors))
    (t (signal-builtin-argument-error
        :bad-argument "CLAL-DRIBBLE"
        "INTERACTORS must be nil, T, or a list of interactor names, got ~S."
        interactors))))

(defun builtin-clal-dribble (&optional path interactors)
  "Toggle / redirect the REPL dribble (dribble.issue). Without PATH, starts
dribbling on the default file when off, or stops it when on. With PATH (a
string), closes any active dribble and starts one appending to PATH.
INTERACTORS is nil (consult *CLAL-DRIBBLE-INTERACTORS*), the symbol T (every
interactor), or a list of interactor names/aliases (strings or symbols).
Returns the absolute path of the dribble file just opened, or nil when it
just stopped dribbling. A no-op (returns nil) unless a dribble-capable
front-end (the clautolisp REPL) is attached."
  (when clautolisp.autolisp-runtime:*dribble-hook*
    (let ((result
            (funcall clautolisp.autolisp-runtime:*dribble-hook*
                     (and path
                          (handler-case
                              (clautolisp.autolisp-runtime:autolisp-string-value path)
                            (error ()
                              (signal-builtin-argument-error
                               :bad-argument "CLAL-DRIBBLE"
                               "PATH must be a string, got ~S." path))))
                     (%clal-dribble-interactors interactors))))
      (and result (clautolisp.autolisp-runtime:make-autolisp-string result)))))

(defun builtin-clal-list-interactor-names ()
  "The names of every registered interactor, as a list of strings — e.g.
(\"ALDO\" \"NAVI\" \"LAVI\" \"INSPECT\" \"AUTOLISP\"): the valid first
arguments of CLAL-DEFINE-COMMAND. Nil unless the debugger UI is loaded."
  (when clautolisp.autolisp-runtime:*list-interactor-names-hook*
    (mapcar #'clautolisp.autolisp-runtime:make-autolisp-string
            (funcall clautolisp.autolisp-runtime:*list-interactor-names-hook*))))

;;; --- CLAL-INSPECT (ncurses-misc.issue) --------------------------------

(defun builtin-clal-inspect (object)
  "Open the interactive object inspector on OBJECT -- the one of the debugger's
`i' and the REPL's `,inspect' -- and return OBJECT when the user leaves it.
Only returns OBJECT when no inspector is loaded."
  (when clautolisp.autolisp-runtime:*inspect-hook*
    (funcall clautolisp.autolisp-runtime:*inspect-hook* object))
  object)

;;; --- CLAL-SEDIT + CLAL-CLIPBOARD-* (sedit spec §2, §5.4) -------------
;;;
;;; The AutoLISP surface of the sedit structural editor and its clipboard.
;;; An AutoLISP value is bridged to a sedit adorned tree through its SOURCE
;;; TEXT — AUTOLISP-VALUE->STRING to print it, CLAUTOLISP.SEDIT:PARSE-FORM to
;;; read it as a tree, CLAUTOLISP.SEDIT:UNPARSE + AUTOLISP-READ-FROM-STRING to
;;; get a value back — so sedit stays a self-contained, runtime-free library.

(defun %clal-value->node (value)
  "The sedit adorned tree for an AutoLISP VALUE, via its source text."
  (clautolisp.sedit:parse-form (autolisp-value->string value nil)))

(defun %clal-node->value (node)
  "The AutoLISP value a sedit NODE denotes (read from its source text; never
evaluated), or nil for a null node."
  (and node
       (clautolisp.autolisp-runtime:autolisp-read-from-string (clautolisp.sedit:unparse node))))

(defun %clal-set-autolisp-var (name value)
  "Set the AutoLISP global variable NAME (a string) to VALUE, so AutoLISP code
sees the operation's result (sedit spec §2/§5.4)."
  (clautolisp.autolisp-runtime:set-autolisp-symbol-value
   (clautolisp.autolisp-runtime:intern-autolisp-symbol name) value))

(defun %clal-sedit-target (object)
  "Resolve the CLAL-SEDIT argument OBJECT to what SEDIT-OPEN expects (spec §2):
NIL -> a stand-alone nil; an AutoLISP symbol -> its (recorded) name to recall; an
AutoLISP string -> a file/directory path; any other value -> a sexp to edit."
  (cond
    ((null object) nil)
    ((typep object 'clautolisp.autolisp-runtime:autolisp-symbol)
     (intern (string-upcase (clautolisp.autolisp-runtime:autolisp-symbol-name object)) :keyword))
    ((typep object 'clautolisp.autolisp-runtime:autolisp-string)
     (clautolisp.autolisp-runtime:autolisp-string-value object))
    (t (%clal-value->node object))))

(defun %clal-var-value (name)
  "The value of AutoLISP variable NAME, or nil when it is unbound."
  (let ((sym (clautolisp.autolisp-runtime:intern-autolisp-symbol name)))
    (and (clautolisp.autolisp-runtime:autolisp-symbol-value-bound-p sym)
         (clautolisp.autolisp-runtime:autolisp-symbol-value sym))))

(defun %clal-shift-var-history (base new-value)
  "Shift a three-generation AutoLISP history for BASE (a name stem like
\"*CLAL-FORM\"): BASE-2* <- BASE-1*, BASE-1* <- BASE*, BASE* <- NEW-VALUE, so the
newest value is BASE* and older ones age into the -1/-2 generations (spec §5.6)."
  (%clal-set-autolisp-var (format nil "~A-2*" base) (%clal-var-value (format nil "~A-1*" base)))
  (%clal-set-autolisp-var (format nil "~A-1*" base) (%clal-var-value (format nil "~A*" base)))
  (%clal-set-autolisp-var (format nil "~A*" base) new-value))

(defun %clal-sedit-eval (node)
  "Evaluate NODE's form (spec §5.6) and record the eval history: shift the form
and source-form variables BEFORE evaluating, shift the result variables AFTER, so
=*clal-form*= / =*clal-source-form*= / =*clal-result*= (and their -1/-2
generations) track the last three evaluations. Returns the AutoLISP result."
  (let* ((text (clautolisp.sedit:unparse node))
         (form (clautolisp.autolisp-runtime:autolisp-read-from-string text))
         (source (list (clautolisp.autolisp-runtime:intern-autolisp-symbol "SEXP")
                       form
                       (clautolisp.autolisp-runtime:make-autolisp-string text))))
    (%clal-shift-var-history "*CLAL-FORM" form)          ; forms + source before eval
    (%clal-shift-var-history "*CLAL-SOURCE-FORM" source)
    (let ((result (clautolisp.autolisp-runtime:autolisp-eval
                   form (clautolisp.autolisp-runtime:current-evaluation-context))))
      (%clal-shift-var-history "*CLAL-RESULT" result)     ; results after eval
      result)))

(defun %clal-sedit-eval-hook (node)
  "EVAL / MACROEXPAND callback for sedit: evaluate NODE's form (recording the
§5.6 history) and return the result as a node (so macroexpand can replace the
selection with it)."
  (%clal-value->node (%clal-sedit-eval node)))

(defun %clal-sedit-eval-print-hook (node)
  "EVAL-at-the-prompt callback for sedit: evaluate NODE's form (recording the
§5.6 history) and return its result as a source string to print (or an error)."
  (handler-case
      (format nil "= ~A" (autolisp-value->string (%clal-sedit-eval node) nil))
    (error (e) (format nil "eval error: ~A" e))))

(defun %clal-sedit-load-hook (path)
  "LOAD callback for sedit: evaluate the forms of file PATH into the running
system (installing an edited definition, spec §5.7)."
  (let ((ctx (clautolisp.autolisp-runtime:current-evaluation-context)))
    (dolist (form (clautolisp.autolisp-runtime:read-runtime-from-string (uiop:read-file-string path)))
      (clautolisp.autolisp-runtime:autolisp-eval form ctx))))

(defun %clal-sedit-debug-hook (command)
  "DEBUG/ALDO callback for sedit: run the debugger COMMAND (e.g. \"help\") in the
attached session via *debug-command-hook* (spec §7). When no debugger is
attached, print a note instead of silently doing nothing."
  (if clautolisp.autolisp-runtime:*debug-command-hook*
      (funcall clautolisp.autolisp-runtime:*debug-command-hook* command)
      (progn
        (format *standard-output*
                "~&sedit: no debugger attached — `debug'/`aldo' commands need a ~
                 session (run under --debugger-ui or --on-error debug)~%")
        (finish-output *standard-output*)
        nil)))

;; Install the sedit *window template*'s runtime hooks (windows-and-interactor-
;; templates.issue): the template (autolisp-sedit) is dependency-free and keeps
;; these as NIL specials; this system, which owns the AutoLISP coupling, fills
;; them so a sedit opened in a window evaluates/loads/debugs exactly as
;; (clal-sedit …) does. Same shape as the *default-on-quit-policy* install.
(setf clautolisp.sedit:*sedit-eval-hook*       #'%clal-sedit-eval-hook
      clautolisp.sedit:*sedit-eval-print-hook* #'%clal-sedit-eval-print-hook
      clautolisp.sedit:*sedit-load-hook*       #'%clal-sedit-load-hook
      clautolisp.sedit:*sedit-debug-hook*      #'%clal-sedit-debug-hook)

(defun %clal-sedit-source-file-of (name)
  "The existing source file that defines the function named NAME (a string), or
NIL: the file recorded (POSITION-OF) for the first compound form of the
function's body. A REPL-defined function has none (its position, if any, names
=<repl>=, which is not a real file)."
  (let ((fn (ignore-errors (clautolisp.autolisp-runtime:lookup-function
                            (clautolisp.autolisp-runtime:intern-autolisp-symbol name)))))
    (when (typep fn 'clautolisp.autolisp-runtime:autolisp-usubr)
      (dolist (form (clautolisp.autolisp-runtime:autolisp-usubr-body fn))
        (when (consp form)
          (let ((position (clautolisp.source:position-of form)))
            (when position
              (let ((file (clautolisp.source:source-position-file position)))
                (when (and file (ignore-errors (probe-file file)))
                  (return file))))))))))

(defun %file-lines->string (file)
  "FILE's contents as one string (newline-joined), read like the debugger's
source display (CLAUTOLISP.SOURCE:LINES-OF), or NIL when it cannot be read."
  (let ((lines (ignore-errors (clautolisp.source:lines-of file))))
    (when (and lines (plusp (length lines)))
      (with-output-to-string (out)
        (loop for line across lines do (write-line line out))))))

(defun %clal-sedit-ensure-recorded (object)
  "When OBJECT is a symbol the sedit recording does not know, but which names a
function loaded from a source file, record that file so the name recalls its
REAL source (spec §2.2 \"from a loaded file\"; sedit-bugs-and-design.issue
Bug 3). A no-op otherwise. Returns NIL."
  (when (typep object 'clautolisp.autolisp-runtime:autolisp-symbol)
    (let ((name (clautolisp.autolisp-runtime:autolisp-symbol-name object)))
      (unless (clautolisp.sedit:recorded-definition
               (clautolisp.sedit:sedit-recording) name)
        (let ((file (%clal-sedit-source-file-of name)))
          (when file
            (ignore-errors
             (clautolisp.sedit:record-source
              (%file-lines->string file) (namestring file))))))))
  nil)

(defun %clal-sedit-run (session)
  "Drive SESSION in the SEDIT interactor (design-revision D9) until `q' pops it,
publish its initial / final forms to the AutoLISP variables, and return the
edited object."
  (multiple-value-bind (result directive)
      (clautolisp.sedit:sedit-enter session
                                    :input *standard-input* :output *standard-output*
                                    :eval-hook #'%clal-sedit-eval-hook
                                    :eval-print-hook #'%clal-sedit-eval-print-hook
                                    :load-hook #'%clal-sedit-load-hook
                                    :debug-hook #'%clal-sedit-debug-hook)
    (declare (ignore directive))
    (%clal-set-autolisp-var "*CLAL-SEDIT-INITIAL-FORM*"
                            (%clal-node->value clautolisp.sedit:*clal-sedit-initial-form*))
    (%clal-set-autolisp-var "*CLAL-SEDIT-LAST-RESULT*" (%clal-node->value result))
    (%clal-node->value result)))

(defun %clal-recall-function-form (name)
  "The =(defun NAME lambda-list . body)= form of the currently defined user
function NAME (a string), as an AutoLISP list value, or NIL when NAME is not a
user function — the FUNCTION-type fallback when NAME has no source file."
  (let ((fn (ignore-errors (clautolisp.autolisp-runtime:lookup-function
                            (clautolisp.autolisp-runtime:intern-autolisp-symbol name)))))
    (when (typep fn 'clautolisp.autolisp-runtime:autolisp-usubr)
      (list* (clautolisp.autolisp-runtime:intern-autolisp-symbol "DEFUN")
             (clautolisp.autolisp-runtime:intern-autolisp-symbol name)
             (clautolisp.autolisp-runtime:autolisp-usubr-lambda-list fn)
             (clautolisp.autolisp-runtime:autolisp-usubr-body fn)))))

(defun %clal-sedit-open-file (path &key name line)
  "Open PATH in a sedit session, selecting the top-level form defining NAME or
the item at/after LINE when given (else the file's first form)."
  (let ((session (clautolisp.sedit:sedit-open (namestring path)
                                              :recording (clautolisp.sedit:sedit-recording))))
    (when (or name line) (clautolisp.sedit:sedit-select session :name name :line line))
    session))

(defun %clal-object-session (object)
  "A sedit session editing OBJECT as a stand-alone sexp (type NIL / OBJECT)."
  (clautolisp.sedit:sedit-open (%clal-value->node object)))

(defun %clal-sedit-extended-session (type object)
  "Resolve the extended =(clal-sedit TYPE OBJECT)= call (sedit-bugs-and-design.
issue) to a sedit session. TYPE is an AutoLISP symbol (NIL/OBJECT/FUNCTION/
FILE/DIRECTORY); OBJECT's admissible shapes are per the issue's table."
  (let ((kind (cond ((null type) "OBJECT")
                    ((typep type 'clautolisp.autolisp-runtime:autolisp-symbol)
                     (string-upcase (clautolisp.autolisp-runtime:autolisp-symbol-name type)))
                    (t (princ-to-string type)))))
    (labels ((str (x) (and (typep x 'clautolisp.autolisp-runtime:autolisp-string)
                           (clautolisp.autolisp-runtime:autolisp-string-value x)))
             (sym (x) (and (typep x 'clautolisp.autolisp-runtime:autolisp-symbol)
                           (clautolisp.autolisp-runtime:autolisp-symbol-name x)))
             (open-file-for (fname path)
               "Open PATH selecting function FNAME; error if the file or the
function is missing."
               (unless (present-file path)
                 (signal-builtin-argument-error
                  :bad-argument "CLAL-SEDIT" "no such file ~S." path))
               (let ((session (%clal-sedit-open-file path :name fname)))
                 (unless (clautolisp.sedit:sedit-select session :name fname)
                   (signal-builtin-argument-error
                    :bad-argument "CLAL-SEDIT"
                    "~A is not defined in ~S." (string-upcase fname) path))
                 session)))
      (cond
        ;; NIL / OBJECT: OBJECT is the initial selection, edited as a sexp.
        ((member kind '("OBJECT" "NIL") :test #'string=)
         (%clal-object-session object))
        ;; FUNCTION funcname : file-context when the function has a source file,
        ;; else its (reconstructed) definition.
        ((and (string= kind "FUNCTION") (sym object))
         (let ((file (%clal-sedit-source-file-of (sym object))))
           (if file
               (open-file-for (sym object) file)
               (let ((form (%clal-recall-function-form (sym object))))
                 (if form
                     (%clal-object-session form)
                     (signal-builtin-argument-error
                      :bad-argument "CLAL-SEDIT"
                      "~A is not a user function." (string-upcase (sym object))))))))
        ;; FUNCTION/FILE (file-path funcname) : edit the function in the file.
        ((and (member kind '("FUNCTION" "FILE") :test #'string=)
              (consp object) (str (first object)) (sym (second object)))
         (open-file-for (sym (second object)) (str (first object))))
        ;; FILE (file-path linum) : the comment/form at or after LINE.
        ((and (string= kind "FILE") (consp object)
              (str (first object)) (integerp (second object)))
         (%clal-sedit-open-file (str (first object)) :line (second object)))
        ;; FILE (source-position form) : the form at the recorded position.
        ((and (string= kind "FILE") (consp object)
              (clautolisp.source:source-position-p (first object)))
         (let ((pos (first object)))
           (%clal-sedit-open-file (clautolisp.source:source-position-file pos)
                                  :line (clautolisp.source:source-position-start-line pos))))
        ;; FILE / DIRECTORY <path> : a plain file or directory.
        ((and (member kind '("FILE" "DIRECTORY") :test #'string=) (str object))
         (clautolisp.sedit:sedit-open (str object)
                                      :recording (clautolisp.sedit:sedit-recording)))
        (t
         (signal-builtin-argument-error
          :bad-argument "CLAL-SEDIT"
          "cannot edit ~A ~S with the extended clal-sedit API." kind object))))))

(defun builtin-clal-sedit (&rest args)
  "Edit with the sedit structural editor. Legacy 0/1-argument form (spec §2):
no argument -> a stand-alone form at nil; a symbol -> recall its recorded
definition (REPL recording, or the source file that loaded it); a string -> a
file or directory path; any other value -> edited as a sexp. Extended
2-argument form =(clal-sedit TYPE OBJECT)= (sedit-bugs-and-design.issue): TYPE
is NIL/OBJECT (edit OBJECT as a sexp), FUNCTION (edit a function, in its file
when it has one), FILE (a path, a (path funcname), a (path linum), or a
(source-position form)), or DIRECTORY (a path). Pushes SEDIT over the stack,
drives it to `q', and returns the edited object; sets
CLAUTOLISP.SEDIT:*CLAL-SEDIT-INITIAL-FORM* / *CLAL-SEDIT-LAST-RESULT*."
  (case (length args)
    ((0 1)
     (let ((object (first args)))
       (%clal-sedit-ensure-recorded object)
       (%clal-sedit-run
        (clautolisp.sedit:sedit-open (%clal-sedit-target object)
                                     :recording (clautolisp.sedit:sedit-recording)))))
    (2 (%clal-sedit-run (%clal-sedit-extended-session (first args) (second args))))
    (t (signal-builtin-argument-error
        :bad-argument "CLAL-SEDIT"
        "CLAL-SEDIT takes 0, 1 (object) or 2 (type object) arguments, got ~D."
        (length args)))))

(defun builtin-clal-clipboard-put-text (string)
  "Set the system clipboard to STRING, and record STRING in *clal-clipboard* so
the AutoLISP variable reflects the write — including when the system clipboard is
unavailable or does not persist the value (clipboard-interface.org). Returns T
on success, nil otherwise."
  (let ((text (%clal-nav-name-string string "CLAL-CLIPBOARD-PUT-TEXT")))
    (%clal-set-autolisp-var "*CLAL-CLIPBOARD*"
                            (clautolisp.autolisp-runtime:make-autolisp-string text))
    (if (clautolisp.sedit:clipboard-put-text text)
        (autolisp-true)
        nil)))

(defun builtin-clal-clipboard-get-text ()
  "Return the system clipboard contents as a string, or nil when it is empty or
unreadable."
  (let ((text (clautolisp.sedit:clipboard-get-text)))
    (and text (clautolisp.autolisp-runtime:make-autolisp-string text))))

(defun builtin-clal-clipboard-copy-sexp (value)
  "Copy VALUE to the clipboard (spec §5.4): its source text goes to the system
clipboard, and the AutoLISP variable *clal-clipboard* is set to the adorned
object (SEXP value text). Returns nil."
  (let ((node (%clal-value->node value)))
    (clautolisp.sedit:clipboard-copy-node node)
    (%clal-set-autolisp-var
     "*CLAL-CLIPBOARD*"
     (list (clautolisp.autolisp-runtime:intern-autolisp-symbol "SEXP")
           value
           (clautolisp.autolisp-runtime:make-autolisp-string (clautolisp.sedit:unparse node)))))
  nil)

(defun builtin-clal-clipboard-paste-sexp ()
  "Return the clipboard contents parsed back into an AutoLISP object (never
evaluated — a foreign #.() cannot run): the system clipboard when available, else
the in-process *clipboard* (clipboard-interface.org §Public API). Nil when both
are empty."
  (%clal-node->value (clautolisp.sedit:clipboard-paste-node clautolisp.sedit:*clipboard*)))

;;; --- CLAL-OPTIMIZE / CLAL-OPTIMIZATION -------------------------------
;;;
;;; The optimization qualities (debugger-public-interface issue Part A) gate
;;; how LOAD, EVAL and CLAL-COMPILE build a function's forks. Levels are 0..3.
;;;
;;; WHAT DECIDES IS THE LEVELS, AND FOR THE INSTRUMENTED FORK THEIR RELATIVE
;;; ORDER -- not one boolean per quality:
;;;
;;;   non-instrumented fork   always present; compiled iff SPEED >= 1
;;;   instrumented fork       present iff DEBUG >= SPACE; compiled iff SPEED >= 2
;;;
;;; So SPACE is not a switch of its own: it is what DEBUG is weighed against.
;;; Asking for (DEBUG 3) (SPACE 3) says the two matter equally, and DEBUG >=
;;; SPACE keeps the instrumented fork; (DEBUG 0) (SPACE 3) says size wins and
;;; the fork goes. That is what "the relative quality values stress the
;;; priority of qualities" means in the issue, applied rather than restated.
;;;
;;; The two forks compile at different SPEED levels deliberately. SPEED 1 is
;;; `make my code fast'; SPEED 2 is `and while I am debugging it too', which
;;; is a further step because it costs a second compilation of every function
;;; and buys less (measured: the poll protocol, not interpretation, is what
;;; makes debugging slow).
;;;
;;; SPEED 3 additionally compiles EAGERLY, at definition rather than once a
;;; function is hot. Sooner is the small part; the point is that a whole file
;;; compiled in one unit admits file-wide optimizations that compiling one
;;; function at a time, on the call that happened to make it hot, never can.

(defparameter *clal-optimization-qualities* '(:debug :space :speed)
  "The optimization qualities, in canonical print order.")

(defparameter *clal-optimization*
  (list (cons :debug 3) (cons :space 0) (cons :speed 2))
  "Current optimization qualities as an alist QUALITY -> level (0..3). Read by
LOAD / EVAL / CLAL-COMPILE to choose the fork(s) to build; set by CLAL-OPTIMIZE.

The default reads as: debugging matters most, speed next, size not at all --
which is clautolisp's posture, and is also the setting that reproduces the
behaviour the engine had while SPEED was pinned. DEBUG 3 >= SPACE 0 keeps the
instrumented fork; SPEED 2 compiles both forks once a function is hot. The
issue's example default of (SPEED 0) was written while there was no compiler
to ask for; taking it literally now would ship a compiler that is off unless
asked for, which is a regression dressed as spec-compliance.")

(defun clal-optimization-level (quality)
  "The current level (0..3) of QUALITY (:debug / :space / :speed)."
  (or (cdr (assoc quality *clal-optimization*)) 0))

(defun %clal-quality-keyword (name)
  "Map a quality NAME string (any case) to its keyword, or NIL if unknown."
  (cond ((string-equal name "DEBUG") :debug)
        ((string-equal name "SPACE") :space)
        ((string-equal name "SPEED") :speed)))

(defun %clal-optimization->autolisp ()
  "The current qualities as the AutoLISP list ((DEBUG n) (SPACE n) (SPEED n))."
  (mapcar (lambda (quality)
            (list (intern-autolisp-symbol (string-upcase (symbol-name quality)))
                  (clal-optimization-level quality)))
          *clal-optimization-qualities*))

(defun builtin-clal-optimization ()
  "Return the current optimization qualities as ((DEBUG n) (SPACE n) (SPEED n))
(debugger-public-interface issue Part A)."
  (%clal-optimization->autolisp))

(defun %clal-parse-optimize-element (element)
  "Parse and apply one CLAL-OPTIMIZE specifier — a bare quality symbol (level 3)
or a list (SYMBOL LEVEL). Signals on an unknown quality or an out-of-range level."
  (multiple-value-bind (symbol level)
      (cond
        ((typep element 'autolisp-symbol) (values element 3))
        ((and (consp element) (typep (first element) 'autolisp-symbol))
         (let ((lvl (second element)))
           (unless (typep lvl '(integer 0 3))
             (signal-builtin-argument-error
              :bad-argument "CLAL-OPTIMIZE"
              "Optimization level must be an integer 0..3, got ~S." lvl))
           (values (first element) lvl)))
        (t (signal-builtin-argument-error
            :bad-argument "CLAL-OPTIMIZE"
            "Expected a quality symbol or (SYMBOL LEVEL), got ~S." element)))
    (let ((quality (%clal-quality-keyword (autolisp-symbol-name symbol))))
      (unless quality
        (signal-builtin-argument-error
         :bad-argument "CLAL-OPTIMIZE"
         "Unknown optimization quality ~A (expected DEBUG, SPACE or SPEED)."
         (autolisp-symbol-name symbol)))
      (setf (cdr (assoc quality *clal-optimization*)) level))))

(defun apply-clal-optimization ()
  "Push the current qualities into the runtime's gates.

The single place the algebra above is turned into mechanism, so that
CLAL-OPTIMIZE and start-up cannot disagree about what a given set of levels
means. INSTALL-CORE-BUILTINS calls it too: without that, the runtime's
defaults and *CLAL-OPTIMIZATION*'s would be two independent claims about the
same thing, and reading (clal-optimization) would describe a configuration the
engine was not actually in."
  (setf clautolisp.autolisp-runtime:*debug-instrumentation-enabled*
        (>= (clal-optimization-level :debug)
            (clal-optimization-level :space)))
  (setf clautolisp.autolisp-runtime:*autolisp-speed-level*
        (clal-optimization-level :speed))
  ;; (SPEED 3) (DEBUG 0): as fast as possible, and I will not debug it -- the
  ;; one setting that builds LEXICAL forks (lexical-locals-escape-analysis).
  ;; They cannot change what a program computes, and they never run under a
  ;; debug session, so no semantic quality of its own is needed.
  (setf clautolisp.autolisp-runtime:*autolisp-lexical-locals-enabled*
        (and (>= (clal-optimization-level :speed) 3)
             (zerop (clal-optimization-level :debug))))
  (%clal-optimization->autolisp))

(defun set-clal-optimization-levels (pairs)
  "Set the optimization qualities from PAIRS, a list of (QUALITY . LEVEL)
conses with QUALITY a keyword in *CLAL-OPTIMIZATION-QUALITIES* and LEVEL an
integer 0..3, then push them into the runtime's gates. Qualities absent from
PAIRS keep their current level; PAIRS is applied left to right, so a repeated
quality takes its last value. Returns the new qualities as the AutoLISP list.

This is the entry point the command line uses (--optimize / -O). It exists so
that the CLI does not have to build an AutoLISP list only for CLAL-OPTIMIZE to
take it apart again, and -- more to the point -- so that the CLI and
CLAL-OPTIMIZE end up in APPLY-CLAL-OPTIMIZATION together: the algebra turning
levels into mechanism stays in exactly one place, and a level set from the
command line cannot come to mean something different from the same level set
from AutoLISP."
  ;; Validate EVERY pair before applying ANY of them. A bad pair half-way
  ;; through would otherwise leave the qualities partly changed and partly
  ;; not -- a configuration nobody asked for, and one the caller cannot see
  ;; because it only got the error.
  (dolist (pair pairs)
    (let ((quality (car pair))
          (level   (cdr pair)))
      (unless (member quality *clal-optimization-qualities*)
        (error "Unknown optimization quality ~S (expected one of ~S)."
               quality *clal-optimization-qualities*))
      (unless (typep level '(integer 0 3))
        (error "Optimization level for ~S must be an integer 0..3, got ~S."
               quality level))))
  (dolist (pair pairs)
    (setf (cdr (assoc (car pair) *clal-optimization*)) (cdr pair)))
  (apply-clal-optimization))

(defun builtin-clal-optimize (qualities)
  "Set the optimization qualities (debugger-public-interface issue Part A).
QUALITIES is an AutoLISP list; each element is a bare quality symbol (= level 3)
or (SYMBOL LEVEL). Unmentioned qualities keep their current level. Returns the
new qualities.

SPEED is no longer pinned: the compiler-to-CL it was reserved for exists, and
this is the surface the specification always intended for it."
  (require-proper-list qualities "CLAL-OPTIMIZE")
  (dolist (element qualities)
    (%clal-parse-optimize-element element))
  (apply-clal-optimization)
  (%clal-optimization->autolisp))

(defun %clal-resolve-source (source-file who)
  "Resolve SOURCE-FILE the way LOAD resolves its argument, or NIL."
  (resolve-load-pathname
   (autolisp-string-value (require-string source-file who))))

(defun %clal-compile-to-artefact (sources output who)
  "Compile SOURCES into the artefact OUTPUT. Returns T, or NIL on any
failure, with ERRNO 73 for a source that could not be located -- the same
report LOAD and VLISP-COMPILE make for a file they cannot find."
  (let ((resolved (loop for source in sources
                        for path = (%clal-resolve-source source who)
                        do (unless path
                             (set-autolisp-errno 73)
                             (return nil))
                        collect path)))
    (cond
      ((null resolved) nil)
      ((null clautolisp.autolisp-runtime:*compile-files-to-artefact-hook*)
       ;; An image built without the compiler. Say so, rather than
       ;; returning NIL: a NIL here is documented to mean `a source file
       ;; could not be found', and reusing it for `this build cannot
       ;; compile at all' would send the caller looking for a typo in a
       ;; path that was perfectly correct.
       (signal-builtin-argument-error
        :compiler-not-available who
        "~A needs the clautolisp compiler, which this build does not ~
include." who))
      ((null (funcall clautolisp.autolisp-runtime:*compile-files-to-artefact-hook*
                      resolved output))
       nil)
      (t (autolisp-true)))))

(defun builtin-clal-compile-file (source-file &optional output-file)
  "Compile SOURCE-FILE into a .lap artefact (pjb, 2026-08-27/28).

OUTPUT-FILE defaults to SOURCE-FILE with the type .lap, beside the
source. The artefact is a native host FASL, renamed: it is loadable into
a running image alongside other applications, which is what an AutoLISP
`application\' has to be, and it is therefore specific to the host Lisp
and to this clautolisp -- see clal-compiled-artefact.issue.

This COMPILES; it does not load. That is the same division CL makes
between COMPILE-FILE and LOAD, and the same one VLISP-COMPILE makes.

Unlike the implicit compilation that happens during LOAD, this does NOT
consult SPEED. An explicit request to compile a file to an artefact is
not a hint that the engine may decline -- the qualities govern what the
engine does on its OWN initiative, not what it does when told."
  (let* ((resolved (%clal-resolve-source source-file "CLAL-COMPILE-FILE"))
         (output (cond
                   ((autolisp-false-p output-file)
                    (and resolved
                         (clautolisp.autolisp-runtime:default-lap-pathname
                          resolved)))
                   (t (pathname
                       (autolisp-string-value
                        (require-string output-file "CLAL-COMPILE-FILE")))))))
    (cond
      ((null resolved) (set-autolisp-errno 73) nil)
      (t (%clal-compile-to-artefact (list source-file) output
                                    "CLAL-COMPILE-FILE")))))

(defun builtin-clal-compile-system (output-file source-files)
  "Compile SOURCE-FILES into ONE artefact named OUTPUT-FILE.

The difference from calling CLAL-COMPILE-FILE on each source is that all
of them go through a SINGLE host compilation: literals can be coalesced
across the whole system, and a function defined in a later file and
called from an earlier one resolves without a warning at every forward
reference. A system that did not share one compilation is a loop the
caller could have written, so this one always shares it.

OUTPUT-FILE is required -- there is no sensible default name for an
artefact built from several sources."
  (require-proper-list source-files "CLAL-COMPILE-SYSTEM")
  (when (autolisp-false-p output-file)
    (signal-builtin-argument-error
     :bad-argument "CLAL-COMPILE-SYSTEM"
     "CLAL-COMPILE-SYSTEM needs an output file name."))
  (when (null source-files)
    (signal-builtin-argument-error
     :bad-argument "CLAL-COMPILE-SYSTEM"
     "CLAL-COMPILE-SYSTEM needs at least one source file."))
  (%clal-compile-to-artefact
   source-files
   (pathname (autolisp-string-value
              (require-string output-file "CLAL-COMPILE-SYSTEM")))
   "CLAL-COMPILE-SYSTEM"))

(defun builtin-clal-compile (name lambda-expression)
  "Compile LAMBDA-EXPRESSION — a (LAMBDA lambda-list . body) form — into an
applicable function object, weaving its instrumented fork when the current
CLAL-OPTIMIZATION has DEBUG>0 (debugger-public-interface issue Part A, the
compiled-eval core). NAME is nil (anonymous) or a symbol naming the function.
Returns the function object."
  (unless (and (consp lambda-expression)
               (typep (first lambda-expression) 'autolisp-symbol)
               (string-equal (autolisp-symbol-name (first lambda-expression)) "LAMBDA"))
    (signal-builtin-argument-error
     :bad-argument "CLAL-COMPILE"
     "Expected a (LAMBDA lambda-list . body) form, got ~S." lambda-expression))
  (let* ((name-string
           (cond ((null name) "")
                 ((typep name 'autolisp-symbol) (autolisp-symbol-name name))
                 (t (signal-builtin-argument-error
                     :bad-argument "CLAL-COMPILE"
                     "CLAL-COMPILE name must be nil or a symbol, got ~S." name))))
         (lambda-list (second lambda-expression))
         (body (cddr lambda-expression))
         (usubr (clautolisp.autolisp-runtime:make-autolisp-usubr
                 name-string lambda-list body
                 (clautolisp.autolisp-runtime:current-evaluation-context))))
    (when (plusp (clal-optimization-level :debug))
      ;; Surfaces a weave failure (one warning naming the function) instead of
      ;; silently swallowing it and returning an un-instrumented function.
      (clautolisp.autolisp-runtime:instrument-usubr-if-possible usubr))
    usubr))

(defun set-drawing-codepage (new-codepage-value)
  "Update the host's DWGCODEPAGE sysvar AND emit
ENC-CODEPAGE-MISMATCH when the canonicalised new value differs
from the current SYSCODEPAGE. Intended hook for drawing-load
paths: when the runtime reads a DWG codepage header it calls
through here so user code that loaded a Czech-authored drawing
on a French host sees the diagnostic at load time, not at
text-decode time.

The plain HOST-SET-DERIVED-SYSVAR bypass remains the right entry
point for launch-time DWGCODEPAGE seeding (which always matches
SYSCODEPAGE) — only the drawing-side update routes through here.
NEW-CODEPAGE-VALUE is a CL string."
  (let* ((host (current-evaluation-host))
         (sys-raw (%host-sysvar-string host "SYSCODEPAGE"))
         (sys-canonical (%canonical-codepage-string sys-raw))
         (new-canonical (%canonical-codepage-string new-codepage-value)))
    (unless (string= sys-canonical new-canonical)
      (clautolisp.autolisp-runtime:signal-encoding-diagnostic
       :enc-codepage-mismatch
       "DWGCODEPAGE (~S) differs from SYSCODEPAGE (~S); strings authored under the drawing's codepage may garble when interpreted under the host's."
       new-canonical sys-canonical))
    (clautolisp.autolisp-host:host-set-derived-sysvar
     host "DWGCODEPAGE" new-codepage-value)
    new-canonical))

(defun %sniff-file-bom (path)
  "Read the first four bytes of PATH (silently truncating to fewer
when the file is shorter) and return the canonical clautolisp
encoding name corresponding to the leading byte-order mark, or
nil when no BOM is found. Used by BUILTIN-CLAL-FILE-ENCODING.

Recognised BOMs (encoding-dispatch.issue cross-dialect table):

  FF FE 00 00          -> \"UTF-32-LE\"   (checked before UTF-16 LE)
  00 00 FE FF          -> \"UTF-32-BE\"
  FF FE                -> \"UTF-16-LE\"
  FE FF                -> \"UTF-16-BE\"
  EF BB BF             -> \"UTF-8-BOM\"

Note the UTF-32 LE / UTF-16 LE prefix ambiguity: UTF-32-LE starts
with the same two bytes as UTF-16-LE, distinguished only by the
following 00 00. Test UTF-32 first."
  (handler-case
      (with-open-file (in path :direction :input
                               :element-type '(unsigned-byte 8)
                               :if-does-not-exist nil)
        (when in
          (let ((header (make-array 4 :element-type '(unsigned-byte 8)
                                      :initial-element 0))
                (read-count 0))
            (setf read-count (read-sequence header in))
            (cond
              ;; UTF-32-LE: FF FE 00 00 — checked first because it
              ;; subsumes UTF-16-LE's two-byte prefix.
              ((and (>= read-count 4)
                    (= (aref header 0) #xFF)
                    (= (aref header 1) #xFE)
                    (= (aref header 2) #x00)
                    (= (aref header 3) #x00))
               "UTF-32-LE")
              ;; UTF-32-BE: 00 00 FE FF.
              ((and (>= read-count 4)
                    (= (aref header 0) #x00)
                    (= (aref header 1) #x00)
                    (= (aref header 2) #xFE)
                    (= (aref header 3) #xFF))
               "UTF-32-BE")
              ;; UTF-16-LE: FF FE (after UTF-32-LE eliminated).
              ((and (>= read-count 2)
                    (= (aref header 0) #xFF)
                    (= (aref header 1) #xFE))
               "UTF-16-LE")
              ;; UTF-16-BE: FE FF.
              ((and (>= read-count 2)
                    (= (aref header 0) #xFE)
                    (= (aref header 1) #xFF))
               "UTF-16-BE")
              ;; UTF-8 BOM: EF BB BF.
              ((and (>= read-count 3)
                    (= (aref header 0) #xEF)
                    (= (aref header 1) #xBB)
                    (= (aref header 2) #xBF))
               "UTF-8-BOM")
              (t nil)))))
    (error () nil)))

(defun %coerce-enc-code-designator (value operator-name)
  "Coerce VALUE to one of *ENC-DIAGNOSTIC-CODES*. Accepts an
autolisp-string or autolisp-symbol (string designator); the name
is upcased, ensured to begin with `ENC-', and interned in the
KEYWORD package. Signals :invalid-enc-code-argument for unknown
codes."
  (let* ((raw (cond
                ((typep value 'autolisp-string) (autolisp-string-value value))
                ((typep value 'autolisp-symbol) (autolisp-symbol-name value))
                (t
                 (signal-builtin-argument-error
                  :invalid-string-argument
                  operator-name
                  "~A expects an encoding-diagnostic code as a symbol or string, got ~S."
                  operator-name value))))
         (upcased (string-upcase raw))
         (prefixed (if (and (>= (length upcased) 4)
                            (string= "ENC-" upcased :end2 4))
                       upcased
                       (concatenate 'string "ENC-" upcased)))
         (keyword (intern prefixed "KEYWORD")))
    (unless (member keyword clautolisp.autolisp-runtime:*enc-diagnostic-codes*)
      (signal-builtin-argument-error
       :invalid-enc-code-argument
       operator-name
       "~A: ~S is not a recognised encoding-diagnostic code (expected one of ~{~A~^, ~})."
       operator-name raw
       (mapcar #'symbol-name clautolisp.autolisp-runtime:*enc-diagnostic-codes*)))
    keyword))

(defun %lint-form-name-p (form name)
  "True when FORM is a call to NAME (an upper-case string).
Accepts FORM as a CL cons cell whose CAR is an autolisp-symbol
with SYMBOL-NAME matching NAME case-insensitively."
  (and (consp form)
       (typep (car form) 'autolisp-symbol)
       (string-equal name (autolisp-symbol-name (car form)))))

(defun %lint-string-literal-value (form)
  "Return the underlying CL string when FORM is a literal
autolisp-string; nil otherwise. Used by the linter to read off
encoding-name literals in OPEN / LOAD calls."
  (when (typep form 'autolisp-string)
    (autolisp-string-value form)))

(defun %lint-one-form (form)
  "Inspect a single AutoLISP form for encoding extensions and
emit the matching enc-* diagnostic via SIGNAL-ENCODING-DIAGNOSTIC
(which already respects the dialect / pragma / lax gates). Used
by BUILTIN-CLAL-LINT-ENCODING-EXTENSIONS to walk a form-tree.

Recognised forms:
- (load FILE [ONFAILURE [ENCODING]])
- (open FILE MODE [ENCODING]) — both AutoCAD literal vocab and
  clautolisp's broader set.
- (open FILE MODE,ccs=ENC ...) — BricsCAD form, mode-string contains
  the ,ccs= suffix.
- (getvar \"LISPSYS\") / (setvar \"LISPSYS\" ...) — LISPSYS access."
  (cond
    ;; (load filename [onfailure [encoding]])
    ((and (%lint-form-name-p form "LOAD")
          (>= (length form) 4))
     (let ((encoding (%lint-string-literal-value (fourth form))))
       (when encoding
         (%dispatch-load-encoding-diagnostic encoding))))
    ;; (open filename mode [encoding])
    ((and (%lint-form-name-p form "OPEN")
          (>= (length form) 3))
     (let ((mode (%lint-string-literal-value (third form)))
           (encoding (and (>= (length form) 4)
                          (%lint-string-literal-value (fourth form)))))
       (when mode
         (multiple-value-bind (base ccs) (%split-bricscad-mode-suffix mode)
           (declare (ignore base))
           (when ccs
             (%dispatch-open-encoding-diagnostic :ccs-suffix ccs))))
       (when encoding
         (%dispatch-open-encoding-diagnostic :positional encoding))))
    ;; (getvar "LISPSYS") / (setvar "LISPSYS" ...)
    ((or (%lint-form-name-p form "GETVAR")
         (%lint-form-name-p form "SETVAR"))
     (let ((name (%lint-string-literal-value (second form))))
       (when (%lispsys-name-p name)
         (%dispatch-lispsys-foreign-dialect-diagnostic
          (autolisp-symbol-name (car form))))))))

(defun %lint-form-tree (form)
  "Walk FORM recursively, calling %LINT-ONE-FORM on each cons.
Atoms are skipped."
  (when (consp form)
    (%lint-one-form form)
    (dolist (sub form)
      (%lint-form-tree sub))))

(defun builtin-clal-lint-encoding-extensions (form)
  "Walk FORM (a parsed AutoLISP s-expression) and emit
encoding-dispatch diagnostics for every encoding-extension call
site found, each of them; nothing is evaluated, so --strict prints and does
not signal. The dialect / pragma / --lax gates apply normally; a clean
form-tree emits nothing.

Recognised: (load … encoding), (open … encoding), (open … ',ccs=…'),
(getvar / setvar \"LISPSYS\"). User code can pipe a file's parsed
form-tree through this builtin before evaluation to catch
encoding-extension uses statically.

Returns T (matches the AutoLISP convention that mutators / linters
return T on completion); the diagnostics are the user-visible
output."
  (let ((clautolisp.autolisp-runtime:*dialect-warnings-report-only* t))
    (%lint-form-tree form))
  (autolisp-true))

(defun builtin-clal-suppress-enc-diagnostic (&rest codes)
  "Add each CODE in CODES to the active per-code suppression list.
CODES are string designators (autolisp-string or autolisp-symbol);
each is canonicalised to a :enc-NAME keyword. Subsequent
SIGNAL-ENCODING-DIAGNOSTIC calls with a matching code emit
nothing.

Returns the (possibly truncated) list of currently-suppressed
codes as a list of AutoLISP strings.

Pragma usage at the top of a source file:

  (clal-suppress-enc-diagnostic 'enc-extension-used 'enc-foreign-dialect)

The suppression is dynamically scoped to the running AutoLISP
session — it persists across LOAD / OPEN until the user calls
CLAL-ENABLE-ENC-DIAGNOSTIC."
  (dolist (code codes)
    (let ((keyword (%coerce-enc-code-designator
                    code "CLAL-SUPPRESS-ENC-DIAGNOSTIC")))
      (pushnew keyword clautolisp.autolisp-runtime:*enc-diagnostic-suppress-codes*)))
  (mapcar (lambda (kw)
            (make-autolisp-string (string-downcase (symbol-name kw))))
          clautolisp.autolisp-runtime:*enc-diagnostic-suppress-codes*))

(defun builtin-clal-enable-enc-diagnostic (&rest codes)
  "Undo CLAL-SUPPRESS-ENC-DIAGNOSTIC for each CODE in CODES.
Returns the (possibly empty) list of currently-suppressed codes
as a list of AutoLISP strings. Called with no arguments, removes
EVERY code from the suppression list (re-enable everything)."
  (cond
    ((null codes)
     (setf clautolisp.autolisp-runtime:*enc-diagnostic-suppress-codes* nil))
    (t
     (dolist (code codes)
       (let ((keyword (%coerce-enc-code-designator
                       code "CLAL-ENABLE-ENC-DIAGNOSTIC")))
         (setf clautolisp.autolisp-runtime:*enc-diagnostic-suppress-codes*
               (remove keyword
                       clautolisp.autolisp-runtime:*enc-diagnostic-suppress-codes*))))))
  (mapcar (lambda (kw)
            (make-autolisp-string (string-downcase (symbol-name kw))))
          clautolisp.autolisp-runtime:*enc-diagnostic-suppress-codes*))

(defun builtin-clal-file-encoding (filename)
  "Sniff FILENAME for a byte-order mark and return the canonical
clautolisp encoding name as a string. Mirrors BricsCAD's
VLE-FILE-ENCODING but uses the clautolisp vocabulary (UTF-8-BOM,
UTF-16-LE, UTF-16-BE, UTF-32-LE, UTF-32-BE).

Returns \"ANSI\" when no BOM is detected — the file might be
UTF-8-without-BOM, ANSI, or anything else; without a marker the
encoding is undetermined and falls back to the host code page.
Returns nil-equivalent (\"\" wrapped as autolisp-string is the
caller-visible nil substitute) when the file does not exist or is
unreadable; the runtime's standard file-error handling surfaces
the underlying signal.

The clautolisp-only piece (compared with VLE-FILE-ENCODING) is the
UTF-8-BOM distinction: BricsCAD reports plain \"UTF-8\" for both
the BOM and no-BOM cases. The helper preserves the distinction so
user code can choose between rewriting the BOM and dropping it."
  (let* ((path-string (autolisp-string-value
                       (require-string filename "CLAL-FILE-ENCODING")))
         (resolved (resolve-load-pathname path-string)))
    (cond
      ((null resolved)
       (set-autolisp-errno 73)
       nil)
      (t
       (let ((sniffed (%sniff-file-bom (namestring resolved))))
         (set-autolisp-errno 0)
         (make-autolisp-string (or sniffed "ANSI")))))))

(defun %native-module-extension ()
  "Return the running host OS's native shared-library extension,
leading dot included: \".dll\" on Windows, \".dylib\" on macOS,
\".so\" on Linux and everywhere else. Resolved at RUN time (not
read/build time) so an image built in one environment reports the
extension of the environment it actually runs in."
  (cond
    ((uiop:os-windows-p) ".dll")
    ((uiop:os-macosx-p)  ".dylib")
    (t                   ".so")))

(defun builtin-clal-module-extension (kind)
  "Return, as a string with leading dot, the file extension clautolisp
uses for a packaged-artefact KIND on the current host — so portability
layers query clautolisp instead of hard-coding a guess. KIND is a
string, matched case-insensitively:

  \"compiled-app\"   => \".lap\"  (\"Lisp APplication\" — the clautolisp
                                   analogue of AutoCAD .vlx / BricsCAD
                                   .des; clautolisp owns the name).
  \"native-module\"  => the host OS shared-library extension
                        (\".dll\" Windows / \".dylib\" macOS / \".so\"
                        else). A clautolisp native module is a shared
                        library loaded by the host CL, so the extension
                        is OS-dependent — the .arx / .brx slot.

Signals :invalid-module-kind on any other KIND. See
issues/closed/clautolisp-module-app-extensions.issue."
  (let ((k (string-downcase
            (autolisp-string-value
             (require-string kind "CLAL-MODULE-EXTENSION")))))
    (cond
      ((string= k "compiled-app")  (make-autolisp-string ".lap"))
      ((string= k "native-module") (make-autolisp-string
                                    (%native-module-extension)))
      (t (signal-builtin-argument-error
          :invalid-module-kind "CLAL-MODULE-EXTENSION"
          "CLAL-MODULE-EXTENSION expects \"compiled-app\" or ~
\"native-module\", got ~S."
          k)))))

;;; --- Phase 12: headless interaction channel -----------------------

(defun optional-prompt-string (prompt operator-name)
  (cond
    ((null prompt) nil)
    (t (require-string prompt operator-name))))

(defun builtin-initget (&rest arguments)
  ;; (initget [BITS] [KWORD-STRING])
  ;; BITS is an integer; KWORD-STRING is a space-separated list.
  ;; Accepted argument shapes:
  ;;   (initget)
  ;;   (initget BITS)
  ;;   (initget KWORDS)
  ;;   (initget BITS KWORDS)
  (let ((bits 0)
        (keywords '()))
    (cond
      ((null arguments))
      ((null (rest arguments))
       (let ((only (first arguments)))
         (cond
           ((typep only 'autolisp-string)
            (setf keywords (split-keyword-string only)))
           ((integerp only) (setf bits only)))))
      (t
       (when (integerp (first arguments)) (setf bits (first arguments)))
       (let ((kw (or (second arguments)
                     (and (typep (first arguments) 'autolisp-string)
                          (first arguments)))))
         (when (typep kw 'autolisp-string)
           (setf keywords (split-keyword-string kw))))))
    (host-initget (current-evaluation-host) bits keywords)))

(defun split-keyword-string (autolisp-string-value)
  (let ((value (autolisp-string-value autolisp-string-value)))
    (let ((result '())
          (start 0))
      (loop for i from 0 below (length value)
            for c = (char value i)
            when (or (char= c #\Space) (char= c #\Tab))
              do (when (< start i)
                   (push (subseq value start i) result))
                 (setf start (1+ i)))
      (when (< start (length value))
        (push (subseq value start) result))
      (nreverse result))))

(defun getstring-terminate-at-space (result)
  ;; AutoLISP getstring with a nil CR flag terminates the input at the
  ;; first blank: (getstring) reading "hello world" yields "hello".
  ;; Line-oriented hosts (e.g. the cador) hand back the whole line,
  ;; so we replicate the space-terminates-input semantics here. This is
  ;; a no-op for a live host that already stopped reading at the blank.
  (if (typep result 'autolisp-string)
      (let* ((value (autolisp-string-value result))
             (stop  (position-if (lambda (c) (or (char= c #\Space)
                                                 (char= c #\Tab)))
                                 value)))
        (if stop
            (make-autolisp-string (subseq value 0 stop))
            result))
      result))

(defun builtin-getstring (&optional read-spaces-or-prompt prompt)
  ;; (getstring)                       ; no prompt, spaces terminate input
  ;; (getstring MSG)                   ; MSG is a string prompt, no spaces
  ;; (getstring CR)                    ; CR non-nil flag, no prompt
  ;; (getstring CR MSG)                ; CR flag + prompt string
  ;;
  ;; CR (the "carriage return" flag): when supplied and non-nil the
  ;; response may contain blanks and is only terminated by Enter; when
  ;; nil or omitted a blank terminates the input just like Enter, so the
  ;; returned string cannot contain spaces. See AutoCAD 2026 and
  ;; BricsCAD V22+ getstring references.
  (let* ((first-is-prompt (typep read-spaces-or-prompt 'autolisp-string))
         (read-spaces      (and read-spaces-or-prompt (not first-is-prompt) t))
         (effective-prompt (if first-is-prompt read-spaces-or-prompt prompt))
         (result (host-getstring (current-evaluation-host)
                                 (and effective-prompt
                                      (optional-prompt-string effective-prompt "GETSTRING"))
                                 :controls (list :read-spaces read-spaces))))
    (if read-spaces
        result
        (getstring-terminate-at-space result))))

(defun builtin-getint (&optional prompt)
  (host-getint (current-evaluation-host)
               (and prompt (optional-prompt-string prompt "GETINT"))))

(defun builtin-grread (&optional track allkeys curtype)
  "grread: read a low-level input event
(grread-keyboard-event-is-a-list-not-a-dotted-pair.issue). clautolisp has no
drawing editor, so only the KEYBOARD case is implemented: it reads one
character from the active host's input and returns the documented proper LIST
(2 CHAR-CODE) — a two-element list, never a dotted pair (2 . CHAR-CODE). Every
mouse / point / tablet event code needs a graphical host and is not produced;
a host with no interactive input (batch, or a backend that does not support
grread) returns nil rather than signalling. TRACK/ALLKEYS/CURTYPE are accepted
for call-compatibility and are inert in a terminal."
  (handler-case
      (host-grread (current-evaluation-host) track allkeys curtype)
    (clautolisp.autolisp-runtime:autolisp-runtime-error (e)
      ;; A backend that does not support grread (nihil, or a minimal host)
      ;; means "no interactive graphics input here" -> nil, per the spec's
      ;; no-input-device return; other runtime errors propagate.
      (if (eq (clautolisp.autolisp-runtime:autolisp-runtime-error-code e)
              :host-not-supported)
          nil
          (error e)))))

(defun builtin-getreal (&optional prompt)
  (host-getreal (current-evaluation-host)
                (and prompt (optional-prompt-string prompt "GETREAL"))))

(defun builtin-getpoint (&rest arguments)
  ;; (getpoint [BASE] [PROMPT])
  (let (base prompt)
    (cond
      ((null arguments))
      ((null (rest arguments))
       (let ((only (first arguments)))
         (cond
           ((typep only 'autolisp-string) (setf prompt only))
           ((listp only) (setf base only)))))
      (t (setf base (first arguments) prompt (second arguments))))
    (host-getpoint (current-evaluation-host)
                   (and prompt (optional-prompt-string prompt "GETPOINT"))
                   :base base)))

(defun builtin-getcorner (base &optional prompt)
  (host-getcorner (current-evaluation-host)
                  (and prompt (optional-prompt-string prompt "GETCORNER"))
                  :base base))

(defun builtin-getdist (&rest arguments)
  ;; (getdist [BASE] [PROMPT])
  (let (base prompt)
    (cond
      ((null arguments))
      ((null (rest arguments))
       (let ((only (first arguments)))
         (cond
           ((typep only 'autolisp-string) (setf prompt only))
           ((listp only) (setf base only)))))
      (t (setf base (first arguments) prompt (second arguments))))
    (host-getdist (current-evaluation-host)
                  (and prompt (optional-prompt-string prompt "GETDIST"))
                  :base base)))

(defun builtin-getangle (&rest arguments)
  (let (base prompt)
    (cond
      ((null arguments))
      ((null (rest arguments))
       (let ((only (first arguments)))
         (cond
           ((typep only 'autolisp-string) (setf prompt only))
           ((listp only) (setf base only)))))
      (t (setf base (first arguments) prompt (second arguments))))
    (host-getangle (current-evaluation-host)
                   (and prompt (optional-prompt-string prompt "GETANGLE"))
                   :base base)))

(defun builtin-getorient (&rest arguments)
  (let (base prompt)
    (cond
      ((null arguments))
      ((null (rest arguments))
       (let ((only (first arguments)))
         (cond
           ((typep only 'autolisp-string) (setf prompt only))
           ((listp only) (setf base only)))))
      (t (setf base (first arguments) prompt (second arguments))))
    (host-getorient (current-evaluation-host)
                    (and prompt (optional-prompt-string prompt "GETORIENT"))
                    :base base)))

(defun builtin-getkword (&optional prompt)
  (host-getkword (current-evaluation-host)
                 (and prompt (optional-prompt-string prompt "GETKWORD"))))

;;; --- Phase 13: COM bridge (vlax-* + safearray + variant) ----------

(defun ensure-vlax-string (object operator-name)
  (etypecase object
    (autolisp-string (autolisp-string-value object))
    (string object)))

(defstruct com-server-object
  "An object of the servers of com-servers.lisp, the value of its VLA-object: CLASS says what it
is, DATA what it holds."
  class data (released-p nil))

(defvar *com-server-host*)

(defun %com-server-vla-p (vla)
  (and (typep vla 'autolisp-vla-object)
       (typep (autolisp-vla-object-value vla) 'com-server-object)))

(defun %vla-host (vla)
  "The host that answers for the object VLA: the CAD's, or that of com-servers.lisp."
  (if (%com-server-vla-p vla) *com-server-host* (current-evaluation-host)))

(defun builtin-vlax-create-object (progid)
  "(vlax-create-object prog-id): nil when there is no such server, as measured on AutoCAD 2022
and BricsCAD V25 / V27 on Windows and V26 on macOS (probe-activex-step3a.lsp and -step3b.lsp)."
  (when (null progid)
    (%member-divergence "VLAX-CREATE-OBJECT" "nil" "an error" "nil")
    (when (%bricscad-product-p) (return-from builtin-vlax-create-object nil)))
  (let ((name (require-string progid "VLAX-CREATE-OBJECT")))
    (or (make-com-server (autolisp-string-value name))
        (handler-case (host-vlax-create-object (current-evaluation-host)
                                               (ensure-vlax-string name "VLAX-CREATE-OBJECT"))
          (autolisp-runtime-error (condition)
            (if (eq :unknown-progid (autolisp-runtime-error-code condition))
                nil
                (error condition)))))))

(defun builtin-vlax-get-object (progid)
  (when (null progid)
    (%member-divergence "VLAX-GET-OBJECT" "nil" "an error" "nil")
    (when (%bricscad-product-p) (return-from builtin-vlax-get-object nil)))
  (host-vlax-get-object (current-evaluation-host)
                        (ensure-vlax-string
                         (require-string progid "VLAX-GET-OBJECT")
                         "VLAX-GET-OBJECT")))

(defun builtin-vlax-get-or-create-object (progid)
  (or (builtin-vlax-get-object progid)
      (builtin-vlax-create-object progid)))

(defun builtin-vlax-release-object (vla)
  (host-vlax-release-object (%vla-host vla) vla))

(defun builtin-vlax-object-released-p (vla)
  (cond
    ((typep vla 'autolisp-vla-object)
     (handler-case
         (progn (host-vlax-property-available-p (%vla-host vla) vla "Name")
                nil)
       (autolisp-runtime-error (condition)
         (case (autolisp-runtime-error-code condition)
           ((:released-vla-object :unknown-vla-object)
            (autolisp-true))
           (t (error condition))))))
    (t (signal-builtin-argument-error :invalid-vla-object "VLAX-OBJECT-RELEASED-P" "VLAX-OBJECT-RELEASED-P expects a VLA-OBJECT, got ~S." vla))))

(defun %com-member-name (name)
  (typecase name
    (autolisp-string (autolisp-string-value name))
    (autolisp-symbol (autolisp-symbol-name name))
    (t name)))

(defparameter *indexed-com-properties* '("Coordinate" "StatusId")
  "The properties with an index: the host has them as methods, of the index and, to set the
property, the value.")

(defun %indexed-com-property-p (name)
  (member name *indexed-com-properties* :test #'equalp))

(defun %refuse-com-arguments (name)
  (signal-builtin-argument-error
   :invalid-com-argument "VLAX-GET-PROPERTY" "Wrong number of arguments for the property ~A." name))

(defun builtin-vlax-get-property (vla name &optional (index nil index-p))
  "(vlax-get-property obj property [index]): only Coordinate has an index, and StatusId a viewport."
  (let ((name (%com-member-name name)))
    (when (%com-server-vla-p vla)
      (return-from builtin-vlax-get-property
        (if index-p (com-server-get vla name index) (com-server-get vla name))))
    (unless (eq (and index-p t) (and (%indexed-com-property-p name) t))
      (%refuse-com-arguments name))
    (if index-p
        (host-vlax-invoke-method (current-evaluation-host) vla name (list index))
        (host-vlax-get-property (current-evaluation-host) vla name))))

;;; What is given to a property or a method is converted to its type, as the VARIANTs of Windows are: "6" is 6, 5 the text "5", 2.5 rounded.
;;; Points are another matter: AutoCAD takes only an array of three doubles by VLAX-PUT-PROPERTY, VLAX-INVOKE-METHOD and VLA-..., and only a
;;; list of three reals by VLAX-PUT and VLAX-INVOKE; BricsCAD takes all of these by all of them. Measured with AutoCAD 2022 and BricsCAD V25:
;;; probe-members-by-name.lsp and -2.lsp.

(defun %member-divergence (operator given autocad bricscad)
  (%divergence "member-value" operator given autocad bricscad))

(defun %refuse-member-value (operator name value)
  (signal-builtin-argument-error :invalid-com-argument operator "~A: ~S is no value for ~A." operator value name))

(defun %out-of-variant (value)
  "VALUE, or what it holds when it is a VARIANT."
  (if (typep value 'autolisp-variant) (cdr (variant-pair value "VLAX-VARIANT-VALUE")) value))

(defun %member-kind (value)
  "The kind of the scalar VALUE that a property has now, or NIL."
  (cond ((integerp value) :integer) ((realp value) :real) ((typep value 'autolisp-string) :string) ((%automation-boolean-value value) :boolean)))

(defparameter *choices-in-members*
  '("DrawingDirection" "PrimaryUnitsPrecision" "UnitsFormat" "VerticalTextPosition" "HorizontalTextPosition" "ToleranceDisplay" "Fit"
    "HatchStyle" "Mode" "FieldLength" "ArcSmoothness")
  "Properties of an integer for which BricsCAD rounds a real; for the others it drops the fraction (probe-odd-property-values.lsp, -2).")

(defun %member-value (value kind &optional name)
  "(values VALUE-AS-KIND T), or (values NIL NIL) when it is not to be made one."
  (let* ((held (%out-of-variant value))
         (boolean (%automation-boolean-value held))
         (text (and (typep held 'autolisp-string) (autolisp-string-value held)))
         (number (cond ((realp held) held) (boolean (- boolean)) (text (%automation-text-number text)))))
    (flet ((give (value) (return-from %member-value (values value t))))
      (case kind
        (:integer
         (let ((integer (cond ((null number) nil)
                              ((integerp number) number)
                              ((< 1d18 (abs number)) nil)
                              (text (and (= number (round number)) (round number)))
                              ;; BricsCAD drops the fraction of a real, but not of one in a VARIANT
                              ((and (%bricscad-product-p) (eq held value) (not (member name *choices-in-members* :test #'equalp)))
                               (truncate number))
                              (t (round number)))))
           (when (typep integer '(signed-byte 32)) (give integer))))
        (:real (when number (give (coerce number 'double-float))))
        (:string (cond (text (give held))
                       (boolean (give (make-autolisp-string (cond ((not (%bricscad-product-p)) (if (= 1 boolean) "-1" "0"))
                                                                  ((= 1 boolean) "True")
                                                                  (t "False")))))
                       ((integerp number) (give (make-autolisp-string (format nil "~D" number))))
                       (number (give (make-autolisp-string (%automation-real-text number))))))
        ;; BricsCAD V26 on macOS refuses integers (E_INVALIDARG)
        (:boolean (cond ((and number (not boolean)
                              (eq :macos (clautolisp.autolisp-reader:autolisp-dialect-platform (current-evaluation-dialect))))
                         nil)
                        (number (give (%automation-boolean (/= 0 number))))
                        ((and text (member text '("true" "false") :test #'string-equal)) (give (%automation-boolean (string-equal text "true"))))))))
    (values nil nil)))

(defun %array-numbers (value)
  "The numbers in the list, SAFEARRAY or VARIANT of an array VALUE, or NIL when it holds something else."
  (let* ((held (%out-of-variant value))
         (list (if (typep held 'autolisp-safearray) (ignore-errors (builtin-vlax-safearray->list held)) held)))
    (and (consp list) (null (cdr (last list))) (every #'realp list) list)))

(defun %numbers-for-member (value count operator name plain-p)
  "The array VALUE for the property or the argument NAME, which has COUNT numbers, or any when COUNT is NIL; as it is when it isn't one of numbers.
PLAIN-P for VLAX-PUT and VLAX-INVOKE."
  (let* ((held (%out-of-variant value)) (numbers (%array-numbers value)))
    (unless (and (if plain-p
                     (and numbers (consp value) (every #'floatp value))
                     (and (typep held 'autolisp-safearray)
                          (eql 5 (%variant-type-code (safearray-data-type-tag (safearray-of held operator))))))
                 (or (null count) (= count (length numbers))))
      (%member-divergence operator
                          (if plain-p "what is no list of as many reals as there are coordinates" "what is no array of as many doubles as there are coordinates")
                          "an error" "taken, coordinates that lack are 0")
      (when (%autocad-product-p) (%refuse-member-value operator name value)))
    (if (and numbers count (/= count (length numbers)))
        (loop for i below count collect (coerce (or (nth i numbers) 0) 'double-float))
        value)))

(defparameter *properties-of-any-length* '("Coordinates" "ControlPoints" "FitPoints" "Weights" "Knots")
  "The properties that have as many numbers as they are given.")

(defun %put-member (host vla name value operator &optional plain-p)
  "Give the property NAME of VLA the value VALUE, converted to the type of the one that it has."
  (let ((held (%out-of-variant value)))
    (flet ((now () (%out-of-variant (ignore-errors (host-vlax-get-property host vla name))))
           (put (value) (return-from %put-member (host-vlax-put-property host vla name value))))
      (cond
        ((or (consp held) (typep held 'autolisp-safearray))
         (let ((now (%array-numbers (now))))
           (cond ((null now)
                  (unless plain-p (%refuse-plain-lists operator name (list value)))
                  (put value))
                 ;; measured: an array of VARIANTs is an error on BricsCAD, too
                 ((and (typep held 'autolisp-safearray) (eq :variant (safearray-data-type-tag (safearray-of held operator))))
                  (%refuse-member-value operator name value))
                 (t (put (%numbers-for-member value (cond ((and (= 2 (length now)) (equalp name "Center")) 2)
                                                        ((/= 3 (length now)) nil)
                                                        ((not (member name *properties-of-any-length* :test #'equalp)) 3)
                                                        ;; the only one of a POINT
                                                        ((and (equalp name "Coordinates")
                                                              (equalp "AcDbPoint" (ignore-errors
                                                                                   (autolisp-string-value
                                                                                    (host-vlax-get-property host vla "ObjectName")))))
                                                         3))
                                              operator name plain-p))))))
        ((and (null value) (eq :boolean (%member-kind (now))))
         (%member-divergence operator "nil for a boolean" "an error" ":vlax-false")
         (when (%autocad-product-p) (%refuse-member-value operator name value))
         (put (%automation-boolean nil)))
        ((and plain-p (eql 0 (%automation-boolean-value value)) (eq :boolean (%member-kind (now))))
         (%member-divergence operator ":vlax-false" "true, as every symbol; 0 is false" "false")
         (put (%automation-boolean (%autocad-product-p))))
        (t (handler-case (put value)
             (autolisp-runtime-error (condition)
               (multiple-value-bind (converted there) (%member-value value (%member-kind (now)) name)
                 (if (and there (not (eql converted value)))
                     (put converted)
                     (error condition))))))))))

(defun %refuse-plain-lists (operator name args)
  "No list is made a VARIANT by AutoCAD, but for VLAX-PUT and VLAX-INVOKE."
  (when (some #'consp args)
    (%member-divergence operator "a list" "an error" "an array")
    (when (%autocad-product-p) (%refuse-member-value operator name (find-if #'consp args)))))

(defparameter *method-arguments*
  '(("Move" :point :point) ("Rotate" :point :real) ("Rotate3D" :point :point :real) ("ScaleEntity" :point :real) ("Mirror" :point :point)
    ("Mirror3D" :point :point :point) ("TransformBy" :any) ("Copy") ("Update") ("Highlight" :boolean) ("IntersectWith" :any :integer)
    ("GetBoundingBox" :any :any) ("Offset" :real) ("ArrayPolar" :rounded :real :point)
    ("ArrayRectangular" :rounded :rounded :rounded :real :real :real)
    ("AddLine" :point :point) ("AddCircle" :point :real) ("AddArc" :point :real :real :real) ("AddText" :string :point :real)
    ("AddMText" :point :real :string) ("AddPoint" :point) ("AddRay" :point :point) ("AddXline" :point :point) ("AddEllipse" :point :point :real)
    ("AddLightWeightPolyline" :numbers) ("AddPolyline" :numbers) ("Add3DPoly" :numbers)
    ("AddBox" :point :real :real :real) ("AddWedge" :point :real :real :real) ("AddSphere" :point :real) ("AddCylinder" :point :real :real)
    ("AddCone" :point :real :real) ("AddTorus" :point :real :real) ("AddEllipticalCone" :point :real :real :real)
    ("AddEllipticalCylinder" :point :real :real :real)
    ;; probe-odd-method-arguments.lsp and -2.lsp, 2026-12-30
    ("InsertBlock" :point :string :real :real :real :real &optional :any)
    ("AddMInsertBlock" :point :string :real :real :real :real :integer :integer :real :real &optional :any)
    ("AddSolid" :point :point :point :point) ("Add3DFace" :point :point :point :point) ("AddAttribute" :real :integer :string :point :string :string)
    ("AddTrace" :numbers) ("AddMLine" :numbers) ("AddSpline" :numbers :point :point) ("Add3DMesh" :integer :integer :numbers)
    ("AddTolerance" :string :point :point) ("AddTable" :point :integer :integer :real :real) ("AddHatch" :integer :string :associative &optional :integer)
    ("AddDimAligned" :point :point :point) ("AddDimRotated" :point :point :point :real) ("AddDimRadial" :point :point :real)
    ("AddDimDiametric" :point :point :real) ("AddDimAngular" :point :point :point :point) ("AddDim3PointAngular" :point :point :point :point)
    ("AddDimArc" :point :point :point :point) ("AddDimOrdinate" :point :point :truth) ("AddDimRadialLarge" :point :point :point :point :real)
    ;; probe-odd-method-arguments-4.lsp, 2026-12-31
    ("AddVertex" :integer :numbers) ("SetBulge" :integer :real) ("GetBulge" :integer) ("SetWidth" :integer :real :real)
    ("AppendVertex" :numbers) ("GetFitPoint" :integer) ("SetFitPoint" :integer :point) ("AddFitPoint" :integer :point)
    ("DeleteFitPoint" :integer) ("GetControlPoint" :integer) ("SetControlPoint" :integer :point) ("GetWeight" :integer)
    ("SetWeight" :integer :real) ("Rename" :string :string) ("ElevateOrder" :integer) ("AddXRecord" :string) ("AddObject" :string :string)
    ;; probe-odd-method-arguments-5.lsp, 2027-01-01
    ("PolarPoint" :point :real :real) ("AngleFromXAxis" :point :point) ("AngleToReal" :string :integer) ("DistanceToReal" :string :integer)
    ("RealToString" :real :integer :integer) ("AngleToString" :real :integer :integer)
    ("TranslateCoordinates" :point :integer :integer :integer &optional :point)
    ("SetText" :integer :integer :string) ("GetText" :integer :integer) ("SetRowHeight" :integer :real) ("SetColumnWidth" :integer :real)
    ("GetRowHeight" :integer) ("GetColumnWidth" :integer) ("InsertRows" :integer :real :integer) ("InsertColumns" :integer :real :integer)
    ("DeleteRows" :integer :integer) ("DeleteColumns" :integer :integer) ("SetCellAlignment" :integer :integer :integer)
    ("GetCellAlignment" :integer :integer) ("SetTextHeight" :integer :real) ("GetTextHeight" :integer)
    ("SetCellTextHeight" :integer :integer :real) ("GetCellTextHeight" :integer :integer)
    ("SetPattern" :integer :string) ("Load" :string :string) ("SetFont" :string :boolean :boolean :integer :integer)
    ;; probe-odd-method-arguments-7.lsp, -8 and -9, 2027-01-01
    ("GetLoopAt" :rounded :any) ("InsertLoopAt" :rounded :rounded :any) ("GetInvisibleEdge" :rounded) ("SetInvisibleEdge" :rounded :boolean)
    ("Boolean" :rounded :any) ("CheckInterference" :any :associative :any) ("SliceSolid" :point :point :point :associative)
    ("SectionSolid" :point :point :point) ("GetLeaderIndex" :rounded) ("GetLeaderLineIndexes" :rounded) ("GetLeaderLineVertices" :rounded)
    ("SetLeaderLineVertices" :rounded :numbers) ("GetVertexCount" :rounded) ("GetDoglegDirection" :rounded) ("SetDoglegDirection" :rounded :point)
    ("AddLeaderLine" :rounded :numbers) ("RemoveLeader" :rounded) ("RemoveLeaderLine" :rounded) ("SetGridSpacing" :real :real)
    ("SetSnapSpacing" :real :real)
    ("Item" :index) ("HandleToObject" :string) ("GetVariable" :string) ("SetVariable" :string :any))
  "Method -> the kinds of its arguments, for those that are the same whatever object has the method; what comes after &OPTIONAL can be left out.")

(defun %argument-for-method (value kind operator method plain-p)
  "VALUE as an argument of the KIND; as it is when it is not to be made one: the method refuses it."
  (case kind
    (:any (unless plain-p (%refuse-plain-lists operator method (list value)))
          value)
    (:point (if (listp value) (if (null value) value (%numbers-for-member value 3 operator method plain-p))
                (if (or (typep value 'autolisp-variant) (typep value 'autolisp-safearray))
                    (%numbers-for-member value 3 operator method plain-p)
                    value)))
    (:numbers (if (or (consp value) (typep value 'autolisp-variant) (typep value 'autolisp-safearray))
                  (%numbers-for-member value nil operator method plain-p)
                  value))
    ;; whether a hatch follows its boundary: for BricsCAD only :VLAX-TRUE itself says so (probe-odd-method-arguments-3.lsp, 2026-12-30)
    (:associative (if (%bricscad-product-p)
                      (%automation-boolean (eql 1 (%automation-boolean-value (%out-of-variant value))))
                      (values (%argument-for-method value :boolean operator method plain-p))))
    ;; BricsCAD: a real is rounded here
    (:rounded (let ((held (%out-of-variant value)))
                (%argument-for-method (if (and (floatp held) (< (abs held) 1d9)) (round held) value) :integer operator method plain-p)))
    ;; no text is a truth here
    (:truth (if (typep (%out-of-variant value) 'autolisp-string) value (%argument-for-method value :boolean operator method plain-p)))
    (t (when (and plain-p (typep value 'autolisp-variant))
         (%member-divergence operator "a variant" "an error" "what it holds")
         (when (%autocad-product-p) (%refuse-member-value operator method value)))
       (let ((held (%out-of-variant value)))
         (cond ((and (eq kind :index) (typep held 'autolisp-string)) held)
               ((and (member kind '(:real :integer)) (integerp held)) held)
               (t (multiple-value-bind (converted there) (%member-value value (if (eq kind :index) :integer kind))
                    (if there converted held))))))))

(defun %arguments-for-method (method args operator plain-p)
  "ARGS converted to the types that METHOD has, or an error when it has not as many."
  (let* ((entry (assoc method *method-arguments* :test #'equalp)) (kinds (remove '&optional (rest entry)))
         (least (or (position '&optional (rest entry)) (length kinds))))
    (cond ((and (null entry) (equalp method "Add") (= 1 (length args)) (realp (first args)))
           ;; of a table: the name
           (list (values (%member-value (first args) :string))))
          ((and (null entry) (equalp method "Add") (= 4 (length args)))
           ;; of the coordinate systems: three points and the name
           (dolist (point (butlast args))
             (when (and (%bricscad-product-p) (or (consp point) (< 3 (length (%array-numbers point)))))
               (%refuse-member-value operator method point)))
           (append (loop for point in (butlast args) collect (%argument-for-method point :point operator method plain-p))
                   (list (let ((name (first (last args)))) (if (realp name) (values (%member-value name :string)) name)))))
          ((and (null entry) (equalp method "Add") (= 2 (length args)) (realp (second args)))
           ;; of the blocks: the origin and the name
           (list (first args) (values (%member-value (second args) :string))))
          ((null entry)
           (unless plain-p (%refuse-plain-lists operator method args))
           args)
          ((not (<= least (length args) (length kinds)))
           (signal-builtin-argument-error :invalid-com-argument operator "~A: ~A has ~D argument~:P, not ~D."
                                          operator (first entry) least (length args)))
          (t (let ((args (loop for value in args for kind in kinds collect (%argument-for-method value kind operator method plain-p))))
               (when (and (equalp method "SetVariable") (typep (second args) 'autolisp-string) (typep (first args) 'autolisp-string))
                 (let ((now (ignore-errors (host-getvar (current-evaluation-host) (autolisp-string-value (first args))))))
                   (when (realp now)
                     (%member-divergence operator "a string for a variable that is a number" "an error" "the number")
                     (when (%bricscad-product-p)
                       (setf args (list (first args) (or (%member-value (second args) (%member-kind now)) (second args))))))))
               args)))))

(defun builtin-vlax-put-property (vla name value &optional (indexed nil index-p))
  "(vlax-put-property obj property [index] value), and VLA-PUT-<property>: nil, on
AutoCAD 2022 and BricsCAD V25 / V27 (probe-activex-step1.lsp)."
  (let ((name (%com-member-name name)))
    (when (%com-server-vla-p vla)
      (return-from builtin-vlax-put-property
        (com-server-put vla name (if index-p (list value indexed) (list value)))))
    (unless (eq (and index-p t) (and (%indexed-com-property-p name) t))
      (%refuse-com-arguments name))
    (if index-p
        (host-vlax-invoke-method (current-evaluation-host) vla name (list value indexed))
        (%put-member (current-evaluation-host) vla name value "VLAX-PUT-PROPERTY"))
    nil))

(defparameter *com-output-arguments*
  '(("GetXRecordData" . 2) ("GetCustomByIndex" . 2) ("GetCustomByKey" . 1)
    ("GetEntity" . -2) ("CreateTypedArray" . -1) ("GetXData" . 2) ("GetWidth" . 2)
    ("IsMergedCell" . 4) ("HitTest" . 2) ("GetCellDataType" . 2)
    ("GetPaperSize" . 2) ("GetPaperMargins" . 2) ("GetCustomScale" . 2) ("GetWindowToPlot" . 2)
    ("CheckInterference" . 1) ("GetFullDrawOrder" . -1) ("GetRelativeDrawOrder" . -1)
    ("GetLoopAt" . 1) ("GetFont" . 5) ("GetGridSpacing" . 2) ("GetSnapSpacing" . 2)
    ("GetAllProfileNames" . 1) ("IsRemoteFile" . 1)
    ("GetDataType" . 2) ("GetDataType2" . 2) ("GetFormat2" . 1) ("GetCustomData" . 1) ("GetSubSelection" . 4)
    ("SelectSubRegion" . 4) ("GetCellStyles" . 1) ("GenerateSectionGeometry" . 5))
  "Method -> how many of its last arguments are outputs, or of its first ones when the
number is negative: quoted symbols it sets. The host is called without them and returns the
list of their values; the method returns nil.")

(defun %split-output-arguments (method args)
  "(values INPUTS OUTPUTS) of the arguments ARGS of METHOD, OUTPUTS nil when it has none."
  (let ((count (or (cdr (assoc method *com-output-arguments* :test #'string-equal))
                   ;; Select of a table, not that of a selection set, has a row and a column
                   (and (string-equal method "Select") (= 8 (length args)) 2)
                   0)))
    ;; HitTest(Point, Hit, Segment, Place, SubItem) of a section; that of a table has four arguments
    (when (and (string-equal method "HitTest") (= 5 (length args))) (setf count 4))
    (cond
      ;; CopyObjects(Objects, Owner [, IDPairs]): its value is not lost
      ((and (string-equal method "CopyObjects") (= 3 (length args))
            (typep (third args) 'autolisp-symbol))
       (values (list (first args) (second args) :id-pairs) (list (third args))))
      ((zerop count) (values args nil))
      (t
        (let ((outputs (if (minusp count)
                           (subseq args 0 (min (- count) (length args)))
                           (last args count))))
          (unless (and (= (abs count) (length outputs))
                       (every (lambda (argument) (typep argument 'autolisp-symbol)) outputs))
            (signal-builtin-argument-error
             :invalid-com-argument "VLAX-INVOKE-METHOD"
             "~A needs ~D quoted symbols as its ~:[last~;first~] arguments."
             method (abs count) (minusp count)))
          (values (cond ((plusp count) (butlast args count))
                        ;; the variable holds the objects to put in order
                        ((string-equal method "GetRelativeDrawOrder")
                         (cons (clautolisp.autolisp-runtime:lookup-variable (first args)) (rest args)))
                        (t (nthcdr (- count) args)))
                  outputs))))))

(defun builtin-vlax-invoke-method (vla name &rest args)
  (%invoke-member vla name args "VLAX-INVOKE-METHOD" nil))

(defun %invoke-member (vla name args operator plain-p)
  "The value of the method NAME of VLA with ARGS; PLAIN-P for VLAX-INVOKE."
  (let ((method-name (cond
                       ((typep name 'autolisp-string) (autolisp-string-value name))
                       ((typep name 'autolisp-symbol) (autolisp-symbol-name name))
                       (t name))))
    (unless (%com-server-vla-p vla)
      (setf args (%arguments-for-method method-name args operator plain-p))
      (when (and (equalp method-name "Delete") (null args) (typep vla 'autolisp-vla-object)
                 (ignore-errors (%erased-entity-p (current-evaluation-host) (host-vlax-vla-object->ename (current-evaluation-host) vla))))
        (%member-divergence operator "Delete of an erased object" "an error" "nil")
        (when (%bricscad-product-p) (return-from %invoke-member nil))))
    (if (and (string-equal method-name "GetBoundingBox")
             (= (length args) 2)
             (every (lambda (argument) (typep argument 'autolisp-symbol))
                    args))
        ;; Vendor by-reference contract: (vla-getboundingbox obj 'll 'ur)
        ;; assigns the two quoted OUTPUT symbols bare double SAFEARRAYs
        ;; of the box corners — NOT variants: the canonical consumption
        ;; is (vlax-safearray->list ll) directly — and returns nil. The
        ;; host hands the plain ((minx miny minz) (maxx maxy maxz)) box
        ;; up; the assignment happens here, where the evaluator's
        ;; symbols live.
        (let ((box (host-vlax-invoke-method (%vla-host vla) vla
                                            method-name '())))
          (when plain-p
            (%member-divergence operator "GetBoundingBox" "nil, and leaves the variables as they are" "sets the variables"))
          (when (and (consp box) (not (and plain-p (%autocad-product-p))))
            (clautolisp.autolisp-runtime:set-autolisp-symbol-value
             (first args) (%doubles->safearray (first box)))
            (clautolisp.autolisp-runtime:set-autolisp-symbol-value
             (second args) (%doubles->safearray (second box))))
          nil)
        (multiple-value-bind (inputs outputs) (%split-output-arguments method-name args)
          (let ((result (host-vlax-invoke-method (%vla-host vla) vla
                                                 method-name inputs)))
            (cond (outputs
                   (mapc #'clautolisp.autolisp-runtime:set-autolisp-symbol-value outputs result)
                   ;; what comes after the outputs is the value
                   (nth (length outputs) result))
                  (t result)))))))

(defun %plain-com-value (value)
  "Vendor vlax-invoke / vlax-get data semantics: VARIANTs and
SAFEARRAYs in a result are converted to plain LISP data (nested lists);
every other value passes through."
  (cond
    ((typep value 'autolisp-variant)
     (let ((inner (autolisp-variant-value value)))
       ;; a VARIANT is (KIND . VALUE), or the value alone
       (%plain-com-value (if (and (consp inner) (keywordp (car inner)))
                             (cdr inner)
                             inner))))
    ((typep value 'autolisp-safearray)
     (mapcar #'%plain-com-value
             (coerce (safearray-data-storage
                      (safearray-of value "VLAX-INVOKE"))
                     'list)))
    ;; A VARIANT_BOOL is -1 / 0 as plain data: (vlax-get layer 'LayerOn)
    ;; is -1 on BricsCAD V25 and V26 (probe-triage3).
    ((and (typep value 'autolisp-symbol)
          (string= (autolisp-symbol-name value) ":VLAX-TRUE"))
     -1)
    ((and (typep value 'autolisp-symbol)
          (string= (autolisp-symbol-name value) ":VLAX-FALSE"))
     0)
    (t value)))

(defun builtin-vlax-invoke (vla name &rest args)
  "(vlax-invoke obj method args…) — vlax-invoke-method with the plain
LISP data contract (spec 70000): VARIANT / SAFEARRAY results come back
as nested lists."
  (%plain-com-value (%invoke-member vla name args "VLAX-INVOKE" t)))

(defun builtin-vlax-get (vla name)
  "(vlax-get obj property) — vlax-get-property with the plain LISP data
contract: VARIANT / SAFEARRAY values come back as nested lists."
  (%plain-com-value (builtin-vlax-get-property vla name)))

(defun builtin-vlax-put (vla name value)
  "(vlax-put obj property value) — vlax-put-property accepting plain
LISP data; returns nil (the vendor contract)."
  (let ((name (%com-member-name name)))
    (if (or (%com-server-vla-p vla) (%indexed-com-property-p name))
        (builtin-vlax-put-property vla name value)
        (%put-member (current-evaluation-host) vla name value "VLAX-PUT" t)))
  nil)

(defun builtin-vlax-get-acad-object ()
  "Return the host's top-level application COM object. On the mock host
this is a singleton AutoCAD.Application whose ActiveDocument resolves to
a document object; on a real CAD host it is the live acad app."
  (host-vlax-get-acad-object (current-evaluation-host)))

;;; --- Object-model bridge + introspection (Group B) ---------------

(defun builtin-vlax-ename->vla-object (ename)
  "Entity name -> VLA-object (spec 69468); nil for an erased entity, on AutoCAD
2022 and BricsCAD V25 / V27 (probe-catalogue-gaps-7.lsp)."
  (let ((host (current-evaluation-host)))
    (if (and (typep ename 'autolisp-ename) (%erased-entity-p host ename))
        nil
        (host-vlax-ename->vla-object host ename))))

(defun %erased-entity-p (host ename)
  "True when ENAME names an entity ENTDEL erased, which is no object ENTGET gives
nothing for."
  (and (null (ignore-errors (host-entget host ename nil)))
       (clautolisp.autolisp-host:host-entity-erased-p host ename)))

(defun builtin-vlax-vla-object->ename (vla)
  "VLA-object -> entity name; inverse of the above (spec 69515). NIL for an object that is not in the drawing; what is no object is an
error on AutoCAD, and nil on BricsCAD."
  (unless (typep vla 'autolisp-vla-object)
    (%automation-divergence "VLAX-VLA-OBJECT->ENAME" "what is no VLA-object" "an error" "nil")
    (when (%bricscad-product-p) (return-from builtin-vlax-vla-object->ename nil)))
  (handler-case (let* ((host (current-evaluation-host)) (ename (host-vlax-vla-object->ename host vla)))
                  ;; measured: nil on both products
                  (if (and ename (%erased-entity-p host ename)) nil ename))
    (autolisp-runtime-error (condition)
      (if (and (typep vla 'autolisp-vla-object)
               (not (member (autolisp-runtime-error-code condition) '(:released-vla-object :unknown-vla-object))))
          nil
          (error condition)))))

(defun builtin-vlax-erased-p (vla)
  "Non-nil if the object has been erased/released (spec 71674)."
  ;; An ENAME is taken too, on AutoCAD 2022 and BricsCAD V25 / V27; so is the VLA-object of a table record or a dictionary. For an
  ;; object that is in no drawing AutoCAD signals an error, BricsCAD answers T (probe-arrays-and-variants.lsp).
  (let* ((host (current-evaluation-host))
         (ename (if (typep vla 'autolisp-ename)
                    vla
                    (and (typep vla 'autolisp-vla-object)
                         (ignore-errors (host-vlax-vla-object->ename host vla))))))
    (cond ((if (typep vla 'autolisp-ename)
               (%erased-entity-p host vla)
               (and (host-vlax-erased-p host vla) (not (and ename (ignore-errors (host-entget host ename nil))))))
           (autolisp-true))
          ((or ename (ignore-errors (builtin-vlax-object-released-p vla))) nil)
          (t (%automation-divergence "VLAX-ERASED-P" "an object that is in no drawing" "an error" "T")
             (if (%bricscad-product-p)
                 (autolisp-true)
                 (signal-builtin-argument-error :invalid-vla-object "VLAX-ERASED-P" "VLAX-ERASED-P: ~S is in no drawing." vla))))))

(defun builtin-vlax-typeinfo-available-p (vla)
  "T if TypeLib info exists for the object (spec 72201): the application and an entity have it on both products
(probe-members-by-name.lsp), as every object of theirs. What is no object is an error."
  (host-vlax-describe-object (%vla-host vla) vla)
  (autolisp-true))

(defun builtin-vlax-read-enabled-p (vla)
  "T if the object can be read — i.e. it is not erased/released (spec 70303)."
  (if (host-vlax-erased-p (current-evaluation-host) vla) nil (autolisp-true)))

(defun builtin-vlax-write-enabled-p (object)
  "T if the drawing object can be modified (spec 70839). Accepts a
VLA-object or an ename. Writable = live and not flagged ReadOnly."
  (let* ((host (current-evaluation-host))
         (vla (if (typep object 'autolisp-ename)
                  (host-vlax-ename->vla-object host object)
                  object)))
    (cond
      ((and (host-vlax-erased-p host vla)
            (not (ignore-errors (host-entget host (host-vlax-vla-object->ename host vla) nil))))
       nil)
      ;; ReadOnly is an ActiveX Boolean: :VLAX-TRUE / :VLAX-FALSE.
      ((and (host-vlax-property-available-p host vla "ReadOnly")
            (eql -1 (%plain-com-value (host-vlax-get-property host vla "ReadOnly"))))
       nil)
      (t (autolisp-true)))))

(defvar *imported-prefixes* '()
  "The (METHODS-PREFIX . PROPERTIES-PREFIX), upper case or NIL, of the imports of the
AutoCAD type library in this interpreter: RESOLVE-VLA-ACCESSOR takes a name that begins
with one as it takes VLA-.")

(defun %autocad-type-library-p (path)
  "True when PATH is, by its name, the type library of AutoCAD or BricsCAD, the
only ones clautolisp knows: acax24enu.tlb, acad.tlb, axdb24enu.tlb, BricscadApp.tlb."
  (let ((name (string-downcase (or (pathname-name (pathname path)) ""))))
    (some (lambda (prefix) (%string-prefix-p prefix name))
          '("acax" "acad" "axdb" "bricscad"))))

(defun builtin-vlax-import-type-library (&rest arguments)
  "(vlax-import-type-library :tlb-filename FILE [:methods-prefix M] [:properties-prefix P]
[:constants-prefix C]): define the methods, properties and constants of the type library
FILE with the prefixes. T when done, nil for a library clautolisp does not know or a file
there is not; that last is an error on AutoCAD (2022; nil on BricsCAD V25 / V27,
probe-activex-step1.lsp)."
  (flet ((argument (keyword)
           (loop for (key value) on arguments by #'cddr
                 when (and (typep key 'autolisp-symbol)
                           (string-equal keyword (autolisp-symbol-name key)))
                   return (and value
                               (autolisp-string-value
                                (require-string value "VLAX-IMPORT-TYPE-LIBRARY"))))))
    (let* ((file (or (argument ":TLB-FILENAME")
                     (signal-builtin-argument-error
                      :wrong-number-of-arguments "VLAX-IMPORT-TYPE-LIBRARY"
                      "VLAX-IMPORT-TYPE-LIBRARY needs :tlb-filename.")))
           (found (builtin-findfile (make-autolisp-string file))))
      (cond
        ((and (null found) (%autocad-dialect-p))
         (signal-builtin-argument-error
          :invalid-argument "VLAX-IMPORT-TYPE-LIBRARY"
          "bad argument type: VLA-OBJECT nil"))
        ((or (null found) (not (%autocad-type-library-p file))) nil)
        (t (let ((methods (argument ":METHODS-PREFIX"))
                 (properties (argument ":PROPERTIES-PREFIX"))
                 (constants (argument ":CONSTANTS-PREFIX")))
             (flet ((prefix (string)
                      (and string (plusp (length string)) (string-upcase string))))
               (pushnew (cons (prefix methods) (prefix properties)) *imported-prefixes*
                        :test #'equal)
               (when (prefix constants)
                 (loop for (name value) in (activex-enumeration-constants)
                       do (clautolisp.autolisp-runtime:set-autolisp-symbol-value
                           (intern-autolisp-symbol
                            (concatenate 'string (prefix constants) (string-upcase name)))
                           value)))))
           (autolisp-true))))))

(defun builtin-vlax-dump-object (vla &optional detail)
  "Print an object's properties (and, when DETAIL is non-nil, its
methods) to standard output; returns T (spec 69945)."
  (multiple-value-bind (props methods)
      (host-vlax-describe-object (%vla-host vla) vla)
    (let ((out *standard-output*))
      (format out "; Object properties:~%")
      (dolist (p props)
        (format out ";   ~A~%" (car p)))
      (when detail
        (format out "; Methods supported:~%")
        (dolist (m methods)
          (format out ";   ~A~%" m)))
      (finish-output out))
    (autolisp-true)))

;;; --- LDATA + product-key / command registration (Groups C, D) ----

(defun %al->cl-string (x)
  (cond ((typep x 'autolisp-string) (autolisp-string-value x))
        ((stringp x) x)
        (t x)))

(defun %ldata-storable-p (value)
  "Value categories admissible as ldata (spec 71931): numbers, strings,
lists, enames, VLA-objects, variants, safearrays, T and nil. Functions
(subr / usubr) are not storable."
  (typecase value
    (null t)
    (cons t)
    (number t)
    (autolisp-string t)
    (autolisp-ename t)
    (autolisp-vla-object t)
    (autolisp-variant t)
    (autolisp-safearray t)
    (autolisp-symbol t)
    (t nil)))

(defun builtin-vlax-ldata-put (dict key value &optional private)
  (host-vlax-ldata-put (current-evaluation-host) dict key value private))

(defun builtin-vlax-ldata-get (dict key &optional default private)
  (host-vlax-ldata-get (current-evaluation-host) dict key default private))

(defun builtin-vlax-ldata-delete (dict key &optional private)
  (if (host-vlax-ldata-delete (current-evaluation-host) dict key private)
      (autolisp-true)
      nil))

(defun builtin-vlax-ldata-list (dict &optional private)
  (mapcar (lambda (pair) (cons (make-autolisp-string (car pair)) (cdr pair)))
          (host-vlax-ldata-list (current-evaluation-host) dict private)))

(defun builtin-vlax-ldata-test (value)
  (if (%ldata-storable-p value) (autolisp-true) nil))

(defun builtin-vlax-machine-product-key ()
  "The path of the product in the registry, without a root key: a program puts HKEY_LOCAL_MACHINE or HKEY_CURRENT_USER before
it. The three functions give the same on both products (probe-functions-seldom-used.lsp, 2026-12-29)."
  (make-autolisp-string "Software\\clautolisp\\headless-cad\\R1.7"))

(defun builtin-vlax-user-product-key ()
  (builtin-vlax-machine-product-key))

(defun builtin-vlax-product-key (&rest ignored)
  "Obsolete; BricsCAD minds no arguments."
  (when ignored
    (%divergence "host-answer" "VLAX-PRODUCT-KEY" "an argument" "an error" "it is passed over")
    (unless (%bricscad-product-p)
      (signal-builtin-argument-error :wrong-number-of-arguments "VLAX-PRODUCT-KEY" "too many arguments: VLAX-PRODUCT-KEY takes none")))
  (builtin-vlax-machine-product-key))

(defun %registered-name (name operator)
  "The name of a command to register or to remove: a string, on AutoCAD a symbol, too."
  (cond ((and name (typep name 'autolisp-symbol))
         (%divergence "host-answer" operator "a symbol as the name of the command" "its name counts" "an error")
         (if (%bricscad-product-p) (autolisp-string-value (require-string name operator)) (autolisp-symbol-name name)))
        (t (autolisp-string-value (require-string name operator)))))

(defun builtin-vlax-add-cmd (global-name function &optional local-or-flags flags)
  "Register a command (spec 9703): (global func [local [flags]]) or (global func [flags]). The answer is the global name; nil
on AutoCAD, and nothing registered, for a name that is registered already and for \"\". FUNCTION is a symbol, which need not
have a function yet, or the name of one. Measured with AutoCAD 2022 and BricsCAD V25: probe-lists-of-files-and-settings.lsp,
2026-12-29."
  ;; 3-arg form (global func flags): a bare integer in the third slot is
  ;; command flags, not a local name.
  (let ((local (if (and local-or-flags (null flags) (integerp local-or-flags)) nil local-or-flags))
        (name (%registered-name global-name "VLAX-ADD-CMD")))
    (when (or (null function) (consp function) (numberp function))
      (signal-builtin-argument-error :invalid-function "VLAX-ADD-CMD" "VLAX-ADD-CMD expects a quoted symbol as function, got ~S."
                                     function))
    (when (string= name "")
      (%divergence "host-answer" "VLAX-ADD-CMD" "the name \"\"" "nil" "\"\""))
    (cond ((string/= name "")
           (let ((added (host-vlax-add-cmd (current-evaluation-host) name
                                           (if (typep function 'autolisp-string)
                                               (intern-autolisp-symbol (string-upcase (autolisp-string-value function)))
                                               function)
                                           (and local (%al->cl-string local))
                                           flags)))
             (when added (make-autolisp-string added))))
          ((%bricscad-product-p) (make-autolisp-string ""))
          (t nil))))

(defun builtin-vlax-remove-cmd (global-name)
  "Remove a registered command (spec 72079) by its global name, in either case; T removes the whole group. T if something was
removed, else nil; on BricsCAD V25 always nil (probe-lists-of-files-and-settings.lsp)."
  (let ((name (if (and global-name (typep global-name 'autolisp-symbol) (string= (autolisp-symbol-name global-name) "T"))
                  t
                  (%registered-name global-name "VLAX-REMOVE-CMD"))))
    (when (host-vlax-remove-cmd (current-evaluation-host) name)
      (%divergence "host-answer" "VLAX-REMOVE-CMD" "a registered command" "T" "nil")
      (if (%bricscad-product-p) nil (autolisp-true)))))

(defun builtin-vlax-queueexpr (string)
  "Queue a command / Lisp string for async execution (spec 81387,
BricsCAD); always returns nil."
  (require-string string "VLAX-QUEUEEXPR")
  (host-vlax-queueexpr (current-evaluation-host) (%al->cl-string string)))

;;; --- Collection iteration (vlax-for is a runtime special form) ---

(defun builtin-vlax-map-collection (collection function-designator)
  "Apply FUNCTION-DESIGNATOR to each member of an ActiveX COLLECTION
(spec 71711); side-effecting traversal. Returns the COLLECTION, as AutoCAD
2022 and BricsCAD V25.2 do (measured 2026-12-18; it returned nil)."
  (let* ((fn (resolve-autolisp-function-designator function-designator))
         (items (%collection-items collection "VLAX-MAP-COLLECTION")))
    (unless (eq :none items)
      (dolist (item items)
        (call-autolisp-function fn item)))
    collection))

(defun %collection-items (collection operator)
  "The members of COLLECTION; :NONE for what is no collection on BricsCAD, which gives it back."
  (handler-case (host-vlax-collection-items (%vla-host collection) collection)
    (error (condition)
      (%member-divergence operator "what is no collection" "an error" "what was given")
      ;; VLAX-FOR does so with nil and an ENAME, too
      (if (and (%bricscad-product-p) (or (typep collection 'autolisp-vla-object) (string= operator "VLAX-FOR"))) :none (error condition)))))

;;; --- Curve geometry (Group E: vlax-curve-*) ----------------------
;;;
;;; A vlax-curve-* argument is an entity ENAME or a VLA-object; we
;;; resolve it to the entity (host-entget, plus the VERTEX entities of a
;;; heavy POLYLINE) and compute the requested quantity analytically with
;;; the host layer's curve model (autolisp-host/source/curve-geometry.lisp,
;;; shared with the cador ActiveX properties ArcLength / Length / Area ...).
;;; Parameter conventions are the vendor ones: the distance for a LINE,
;;; the ANGLE in radians for CIRCLE/ARC (an ARC runs from its start angle to
;;; its end angle, raised by 2pi when not above it), vertex-index.fraction
;;; for a polyline (bulge segments are true arcs). `dist' is arc length from
;;; the start; points and vectors are WCS 3D lists; an argument outside the
;;; curve, or an unsupported entity, yields
;;; nil. cador-curve-length-and-sampling.issue.

(defun %curve-ename (curve operator-name)
  (cond
    ((typep curve 'autolisp-ename) curve)
    ((typep curve 'autolisp-vla-object)
     (host-vlax-vla-object->ename (current-evaluation-host) curve))
    (t (signal-builtin-argument-error
        :invalid-curve operator-name
        "~A expects a curve ENAME or VLA-object, got ~S." operator-name curve))))

(defun %curve (curve operator-name)
  "The curve descriptor of the entity behind CURVE, or NIL if the entity is
a curve that is not supported (a LEADER with splines, a mesh). An entity that is
no curve is an error on both products -- AutoCAD 2022's `AcDbCurve 47',
BricsCAD's `Property not available' --, and so is an erased one (`AcDbCurve 48',
catalogue cases 378-384)."
  (let* ((host (current-evaluation-host))
         (ename (%curve-ename curve operator-name))
         (descriptor (and ename
                          (clautolisp.autolisp-host:host-curve-descriptor host ename))))
    (or descriptor
        (let* ((data (and ename (host-entget host ename nil)))
               (type (cdr (assoc 0 data)))
               (name (if (typep type 'autolisp-string)
                         (autolisp-string-value type)
                         type)))
          (cond
            ((and data (member name '("ELLIPSE" "SPLINE" "HELIX" "LEADER" "POLYLINE")
                               :test #'equal))
             nil)
            (t (signal-builtin-argument-error
                :invalid-curve operator-name
                (if data
                    "~A expects a curve, got ~S."
                    "~A expects a curve, got the erased entity ~S.")
                operator-name curve)))))))

;;; OSNAP and GRDRAW: nothing is drawn or picked headless, but their arguments
;;; are checked as both products do (catalogue cases 279, 280, 499).

(defun %require-point (point operator-name)
  (unless (and (consp point) (consp (cdr point))
               (list-length point)
               (<= 2 (length point) 3)
               (every #'realp point))
    (signal-builtin-argument-error
     :invalid-point operator-name
     "~A expects a 2D or 3D point, got ~S." operator-name point))
  point)

(defun builtin-osnap (point mode)
  "(osnap PT MODE): the point that the object snaps MODE give near PT, or NIL. BricsCAD
answers PT itself for a mode string that names no mode."
  (%require-point point "OSNAP")
  (let* ((empty (string= "" (autolisp-string-value (require-string mode "OSNAP"))))
         (mode (host-international-snaps (current-evaluation-host) (autolisp-string-value mode))))
    (unless (or empty (%osnap-modes-p mode))
      (%divergence "unknown-mode" "OSNAP" "a string that names no object snap mode"
                   "nil" "the point"))
    (cond ((or empty (member (string-left-trim "_." (string-trim " " mode)) '("NON" "NONE") :test #'string-equal))
           (%list->al-point (if (cddr point) point (append point (list 0)))))
          ((%osnap-modes-p mode) (%list->al-point (host-osnap (current-evaluation-host) point mode)))
          ((%bricscad-product-p) (%list->al-point (if (cddr point) point (append point (list 0))))))))

(defun %osnap-modes-p (string)
  "True when STRING is a comma-separated list with an object snap mode, each
known by its first three letters or more, with or without an underscore."
  (some (lambda (name)
          (let ((name (string-left-trim "_." (string-trim " " name))))
            (and (>= (length name) 3)
                 (some (lambda (mode)
                         (and (<= (length name) (length mode))
                              (string-equal name mode :end2 (length name))))
                       '("ENDPOINT" "MIDPOINT" "CENTER" "GCENTER" "NODE" "QUADRANT"
                         "INTERSECTION" "INSERTION" "PERPENDICULAR" "TANGENT"
                         "NEAREST" "APPINT" "APPARENT" "EXTENSION" "PARALLEL"
                         "QUICK" "NONE")))))
        (uiop:split-string string :separator ",")))

(defun builtin-grdraw (from to color &optional highlight)
  "(grdraw FROM TO COLOR [HIGHLIGHT]): NIL, nothing being drawn headless."
  (declare (ignore highlight))
  (%require-point from "GRDRAW")
  (%require-point to "GRDRAW")
  (require-number color "GRDRAW")
  nil)

(defun builtin-grvecs (vectors &optional transformation)
  "(grvecs VLIST [TRANS]): NIL, nothing being drawn headless. VLIST must be a
list on both products; AutoCAD refuses one that ends before a second point."
  (declare (ignore transformation))
  (unless (consp vectors)
    (signal-builtin-argument-error
     :invalid-list-argument "GRVECS"
     "GRVECS expects a list of colours and points, got ~S." vectors))
  (when (and (list-length vectors) (oddp (count-if #'consp vectors)))
    (%divergence "improper-list" "GRVECS" "a list that ends before a second point"
                 "an error" "the point ignored"))
  (when (and (%autocad-dialect-p) (list-length vectors)
             (oddp (count-if #'consp vectors)))
    (signal-builtin-argument-error
     :invalid-list-argument "GRVECS"
     "GRVECS expects an end point after ~S." (find-if #'consp vectors :from-end t)))
  nil)

(defun %curve-point-arg (pt operator-name)
  (require-proper-list pt operator-name)
  (unless (and (<= 2 (length pt) 3) (every #'realp pt))
    (signal-builtin-argument-error
     :invalid-point operator-name
     "~A expects a 2D or 3D point, got ~S." operator-name pt))
  pt)

(defvar *curve-axes* nil
  "The axes (X Y Z) of the plane of the curve the operator is about, or NIL when it is that of the world.")

(defun %curve-axes (object curve)
  "The axes of the plane in which the descriptor CURVE of OBJECT gives its points."
  ;; the points of a leader are those of the world
  (when (and (member (clautolisp.autolisp-host:curve-type curve) '(:circle :arc :polyline)) (not (eq :leader (getf curve :subtype))))
    (let ((normal (cdr (assoc 210 (builtin-entget (%curve-ename object "VLAX-CURVE"))))))
      (when (and normal (not (every #'= normal '(0 0 1))))
        (append (%normal-axes normal) (list normal))))))

(defmacro %def-curve-op (name (curve-var &rest extra) &body body)
  "Define a vlax-curve-* builtin whose BODY computes a value from the
parsed descriptor (bound to CURVE-VAR), returning nil when the entity is
not an analytically-supported curve."
  (let ((c (gensym)))
    `(defun ,name (,curve-var ,@extra)
       (let ((,c (%curve ,curve-var ',(let ((string (string name)))
                                        (subseq string (length "BUILTIN-"))))))
         (if (null ,c) nil
             (let ((*curve-axes* (%curve-axes ,curve-var ,c)))
               (%curve-answer ',(subseq (string name) (length "BUILTIN-")) ,c (lambda (,curve-var) ,@body)
                              (list ,@(remove '&optional extra)))))))))

(defun %curve-answer (operator curve function arguments)
  "What FUNCTION gives for CURVE; reported when it gives something else for the other product."
  (let ((answer (funcall function curve)))
    ;; for an ellipse or a spline it would take too long
    (unless (eq :smooth (clautolisp.autolisp-host:curve-type curve))
      (let* ((bricscad (eq :bricscad (getf curve :product)))
             (other (handler-case (funcall function (list* :product (if bricscad :autocad :bricscad) curve))
                      (error () answer))))
        (unless (%same-curve-answer-p answer other)
          (%divergence "curve-answer" operator
                       (format nil "a curve~@[ and ~{~A~^, ~}~]" (mapcar #'%curve-answer-text arguments))
                       (%curve-answer-text (if bricscad other answer)) (%curve-answer-text (if bricscad answer other))))))
    answer))

(defun %same-curve-answer-p (one other)
  (cond ((and (realp one) (realp other)) (<= (abs (- one other)) (* 1d-6 (+ 1 (abs one)))))
        ((and (consp one) (consp other)) (every #'%same-curve-answer-p one other))
        (t (eq (null one) (null other)))))

(defun %curve-answer-text (answer)
  (cond ((null answer) "nil")
        ((realp answer) (string-right-trim "." (string-right-trim "0" (format nil "~,4F" answer))))
        ((consp answer) (format nil "(~{~A~^ ~})" (mapcar #'%curve-answer-text answer)))
        (t "T")))

(defun %list->al-point (p) (and p (mapcar (lambda (x) (coerce x 'double-float)) p)))
(defun %curve-real (x name) (coerce (require-number x name) 'double-float))

(defun %curve-result (point)
  "POINT, or a direction, of the curve in the world."
  (%list->al-point (if (and point *curve-axes*)
                       (destructuring-bind (x y z) *curve-axes* (%ocs->wcs point x y z))
                       point)))

(defun %curve-argument (point name)
  "POINT, or a direction, in the plane of the curve."
  (let ((point (%curve-point-arg point name)))
    (if *curve-axes*
        (mapcar (lambda (axis) (reduce #'+ (mapcar #'* axis (if (cddr point) point (append point (list 0d0)))))) *curve-axes*)
        point)))

(%def-curve-op builtin-vlax-curve-getstartpoint (curve)
  (%curve-result (clautolisp.autolisp-host:curve-start-point curve)))
(%def-curve-op builtin-vlax-curve-getendpoint (curve)
  (%curve-result (clautolisp.autolisp-host:curve-end-point curve)))
(%def-curve-op builtin-vlax-curve-getstartparam (curve)
  (clautolisp.autolisp-host:curve-start-param curve))
(%def-curve-op builtin-vlax-curve-getendparam (curve)
  (clautolisp.autolisp-host:curve-end-param curve))
(%def-curve-op builtin-vlax-curve-getpointatparam (curve p)
  (%curve-result (clautolisp.autolisp-host:curve-point-at-param
                    curve (%curve-real p 'vlax-curve-getpointatparam))))
(%def-curve-op builtin-vlax-curve-getpointatdist (curve d)
  (%curve-result (clautolisp.autolisp-host:curve-point-at-dist
                    curve (%curve-real d 'vlax-curve-getpointatdist))))
(%def-curve-op builtin-vlax-curve-getparamatpoint (curve pt)
  (clautolisp.autolisp-host:curve-param-at-point
   curve (%curve-argument pt 'vlax-curve-getparamatpoint)))
(%def-curve-op builtin-vlax-curve-getdistatparam (curve p)
  (clautolisp.autolisp-host:curve-dist-at-param
   curve (%curve-real p 'vlax-curve-getdistatparam)))
(%def-curve-op builtin-vlax-curve-getdistatpoint (curve pt)
  (clautolisp.autolisp-host:curve-dist-at-point
   curve (%curve-argument pt 'vlax-curve-getdistatpoint)))
(%def-curve-op builtin-vlax-curve-getparamatdist (curve d)
  (clautolisp.autolisp-host:curve-param-at-dist
   curve (%curve-real d 'vlax-curve-getparamatdist)))
(%def-curve-op builtin-vlax-curve-getfirstderiv (curve p)
  (%curve-result (clautolisp.autolisp-host:curve-first-deriv
                    curve (%curve-real p 'vlax-curve-getfirstderiv))))
(%def-curve-op builtin-vlax-curve-getsecondderiv (curve p)
  (%curve-result (clautolisp.autolisp-host:curve-second-deriv
                    curve (%curve-real p 'vlax-curve-getsecondderiv))))
(%def-curve-op builtin-vlax-curve-getclosestpointto (curve pt &optional extend)
  (%curve-result (clautolisp.autolisp-host:curve-closest-point
                    curve (%curve-argument pt 'vlax-curve-getclosestpointto)
                    (and extend t))))
(%def-curve-op builtin-vlax-curve-getclosestpointtoprojection (curve pt normal &optional extend)
  (%curve-result (clautolisp.autolisp-host:curve-closest-point-seen
                  curve (%curve-argument pt 'vlax-curve-getclosestpointtoprojection)
                  (%curve-argument normal 'vlax-curve-getclosestpointtoprojection) (and extend t))))
(%def-curve-op builtin-vlax-curve-getarea (curve)
  (clautolisp.autolisp-host:curve-area curve))
(%def-curve-op builtin-vlax-curve-getperimeter (curve)
  (clautolisp.autolisp-host:curve-length curve))
(%def-curve-op builtin-vlax-curve-isclosed (curve)
  (if (clautolisp.autolisp-host:curve-closed-p curve) (autolisp-true) nil))
(%def-curve-op builtin-vlax-curve-isperiodic (curve)
  (if (clautolisp.autolisp-host:curve-periodic-p curve) (autolisp-true) nil))
(%def-curve-op builtin-vlax-curve-isplanar (curve)
  (if (clautolisp.autolisp-host:curve-planar-p curve) (autolisp-true) nil))

;;; --- Dynamic vla-* accessor façade -------------------------------
;;
;; Visual LISP does not ship fixed vla-get-Foo functions: after
;; (vl-load-com), (vla-get-<Prop> obj), (vla-put-<Prop> obj v) and
;; (vla-<Method> obj args…) are resolved on demand from the ActiveX
;; type library, the name after the prefix naming the property/method.
;; We reproduce that dynamically: an unbound VLA-* operator is
;; synthesized into a subr dispatching to the vlax-* primitives, via the
;; runtime's *RESOLVE-UNBOUND-FUNCTION-HOOK* (install-core-builtins wires
;; RESOLVE-VLA-ACCESSOR into it — the runtime cannot name these builtins
;; directly, being a layer below this one).

(defvar *com-loaded-p* nil
  "True once (vl-load-com) has run in this interpreter. Gates
RESOLVE-VLA-ACCESSOR so vla-* names are undefined beforehand, as in VL.
Reset by INSTALL-CORE-BUILTINS (a fresh builtin world = COM not loaded).")

(defun %string-prefix-p (prefix string)
  (let ((p (length prefix)))
    (and (>= (length string) p)
         (string= prefix string :end2 p))))

(defun resolve-vla-accessor (symbol context)
  "Runtime hook (*RESOLVE-UNBOUND-FUNCTION-HOOK*): when COM is loaded and
SYMBOL names an unbound VLA-GET-<prop> / VLA-PUT-<prop> / VLA-<method>,
return a freshly built subr dispatching to the corresponding vlax-*
primitive; otherwise NIL (fall through to :undefined-function). The
property/method name is the symbol-name suffix, passed verbatim — the
host does the case-insensitive match."
  (declare (ignore context))
  (when *com-loaded-p*
    (let* ((name (autolisp-symbol-name symbol))
           (name (or (%vla-name-of-import name) name)))
      (cond
        ((and (%string-prefix-p "VLA-GET-" name) (> (length name) 8))
         (let ((prop (subseq name 8)))
           (make-core-builtin-subr
            name (lambda (obj &rest index)
                   (apply #'builtin-vlax-get-property obj prop index)))))
        ((and (%string-prefix-p "VLA-PUT-" name) (> (length name) 8))
         (let ((prop (subseq name 8)))
           (make-core-builtin-subr
            name (lambda (obj value &rest indexed)
                   (apply #'builtin-vlax-put-property obj prop value indexed)))))
        ;; Any other VLA-<method> (with a non-empty suffix, and not a
        ;; degenerate empty-property "VLA-GET-"/"VLA-PUT-") is a method
        ;; invocation. Names like VLA-GETBOUNDINGBOX (no hyphen after
        ;; GET) correctly land here, not in the get-property branch.
        ((and (%string-prefix-p "VLA-" name) (> (length name) 4)
              (not (%string-prefix-p "VLA-GET-" name))
              (not (%string-prefix-p "VLA-PUT-" name)))
         (let ((method (subseq name 4)))
           (make-core-builtin-subr
            name (lambda (obj &rest args)
                   (apply #'builtin-vlax-invoke-method obj method args)))))
        (t nil)))))

(defparameter *well-known-activex-methods*
  '("ACTIVATE" "ADD" "ADD3DFACE" "ADD3DPOLY" "ADDARC" "ADDATTRIBUTE" "ADDBOX"
    "ADDCIRCLE" "ADDCONE" "ADDCYLINDER" "ADDDIMALIGNED" "ADDDIMANGULAR"
    "ADDDIMDIAMETRIC" "ADDDIMORDINATE" "ADDDIMRADIAL" "ADDDIMROTATED"
    "ADDELLIPSE" "ADDHATCH" "ADDITEMS" "ADDLEADER" "ADDLIGHTWEIGHTPOLYLINE"
    "ADDLINE" "ADDMLINE" "ADDMTEXT" "ADDOBJECT" "ADDPOINT" "ADDPOLYLINE"
    "ADDRASTER" "ADDRAY" "ADDREGION" "ADDSOLID" "ADDSPHERE" "ADDSPLINE"
    "ADDTABLE" "ADDTEXT" "ADDTOLERANCE" "ADDVERTEX" "ADDXLINE" "ADDXRECORD"
    "APPENDINNERLOOP" "APPENDOUTERLOOP" "ARRAYPOLAR" "ARRAYRECTANGULAR"
    "ATTACHEXTERNALREFERENCE" "AUDITINFO" "BIND" "BOOLEAN" "CLEAR" "CLOSE"
    "CONVERTTOANONYMOUSBLOCK" "CONVERTTOSTATICBLOCK" "COPY" "COPYOBJECTS"
    "DELETE" "DETACH" "ENDUNDOMARK" "ERASE" "EVAL" "EVALUATE" "EXPLODE"
    "EXPORT" "GETATTRIBUTES" "GETBOUNDINGBOX" "GETBULGE"
    "GETCONSTANTATTRIBUTES" "GETDYNAMICBLOCKPROPERTIES"
    "GETEXTENSIONDICTIONARY" "GETFONT" "GETINTERFACEOBJECT" "GETNAME"
    "GETOBJECT" "GETVARIABLE" "GETWIDTH" "GETXDATA" "GETXRECORDDATA"
    "HANDLETOOBJECT" "HIGHLIGHT" "IMPORT" "INSERTBLOCK" "INTERSECTWITH"
    "ITEM" "LISTARX" "LOADARX" "LOADDVB" "MIRROR" "MIRROR3D" "MOVE" "NEW"
    "OBJECTIDTOOBJECT" "OFFSET" "OPEN" "POSTCOMMAND" "PURGEALL" "QUIT"
    "REGEN" "RELOAD" "REMOVE" "REMOVEITEMS" "ROTATE" "ROTATE3D" "RUNMACRO"
    "SAVE" "SAVEAS" "SCALEENTITY" "SELECT" "SELECTATPOINT"
    "SELECTBYPOLYGON" "SELECTONSCREEN" "SENDCOMMAND" "SETBULGE" "SETFONT"
    "SETRGB" "SETVARIABLE" "SETWIDTH" "SETXDATA" "SETXRECORDDATA"
    "STARTUNDOMARK" "TRANSFORMBY" "UNLOAD" "UNLOADARX" "UPDATE" "WBLOCK"
    "ZOOMALL" "ZOOMCENTER" "ZOOMEXTENTS" "ZOOMPICKWINDOW" "ZOOMPREVIOUS"
    "ZOOMSCALED" "ZOOMWINDOW")
  "The AutoCAD ActiveX method names (upper case) a VLA-<method> symbol can
take its value from without being called: the type library defines far
more, but these are the ones AutoLISP code passes around or tests with
BOUNDP. A name outside the list still resolves when CALLED.")

(defun %vla-name-of-import (name)
  "The VLA- name that NAME, a name of an imported type library, stands for, or NIL."
  (loop for (methods . properties) in *imported-prefixes*
        do (flet ((after (prefix)
                    (and prefix (%string-prefix-p prefix name)
                         (subseq name (length prefix)))))
             (let ((property (after properties)) (method (after methods)))
               (cond ((and property (or (%string-prefix-p "GET-" property)
                                        (%string-prefix-p "PUT-" property)))
                      (return (concatenate 'string "VLA-" property)))
                     ((and method
                           (member method *well-known-activex-methods*
                                   :test #'string-equal))
                      (return (concatenate 'string "VLA-" method))))))))

(defun resolve-vla-accessor-value (symbol context)
  "Runtime hook (*RESOLVE-UNBOUND-VARIABLE-HOOK*): the SUBR that is the
value of an unbound VLA-* SYMBOL after (vl-load-com), as on AutoCAD and
BricsCAD where (type vla-get-activedocument) is SUBR
\(vla-accessors-without-symbol-value, measured 2026-12-09). Properties
\(VLA-GET-x / VLA-PUT-x) always resolve; a method only when it is a
well-known ActiveX method, so that an unset user variable such as VLA-OBJ
still reads as nil."
  (when *com-loaded-p*
    (let* ((name (autolisp-symbol-name symbol))
           (name (or (%vla-name-of-import name) name)))
      (when (or (%string-prefix-p "VLA-GET-" name)
                (%string-prefix-p "VLA-PUT-" name)
                (and (%string-prefix-p "VLA-" name)
                     (member (subseq name 4) *well-known-activex-methods*
                             :test #'string-equal)))
        (resolve-vla-accessor symbol context)))))

(defparameter *read-only-com-properties*
  '("Application" "Count" "Database" "Document" "Handle" "HasExtensionDictionary"
    "ObjectID" "ObjectName" "OwnerID")
  "The ActiveX properties no object lets a program set.")

(defun builtin-vlax-property-available-p (vla name &optional check-modify &rest more)
  "(vlax-property-available-p obj property [check-modify]): T when OBJ has the property,
and, with CHECK-MODIFY, when it can be set."
  (when more
    (%member-divergence "VLAX-PROPERTY-AVAILABLE-P" "more than three arguments" "an error" "they are left out")
    (unless (%bricscad-product-p)
      (signal-builtin-argument-error :wrong-number-of-arguments "VLAX-PROPERTY-AVAILABLE-P" "VLAX-PROPERTY-AVAILABLE-P has at most three arguments.")))
  (let ((name (cond
                ((typep name 'autolisp-string) (autolisp-string-value name))
                ((typep name 'autolisp-symbol) (autolisp-symbol-name name))
                (t name))))
    (when (and (null name) (%bricscad-product-p)) (return-from builtin-vlax-property-available-p nil))
    (if (and (host-vlax-property-available-p (%vla-host vla) vla name)
             (not (and check-modify
                       (or (member name *read-only-com-properties* :test #'equalp)
                           (host-vlax-property-read-only-p (%vla-host vla) vla name)))))
        (autolisp-true)
        nil)))

(defun builtin-vlax-method-applicable-p (vla name)
  (when (null name)
    (%member-divergence "VLAX-METHOD-APPLICABLE-P" "nil for the name" "an error" "nil")
    (when (%bricscad-product-p) (return-from builtin-vlax-method-applicable-p nil)))
  (if (host-vlax-method-applicable-p
       (%vla-host vla) vla
       (cond
         ((typep name 'autolisp-string) (autolisp-string-value name))
         ((typep name 'autolisp-symbol) (autolisp-symbol-name name))
         (t name)))
      (autolisp-true)
      nil))

;;; --- SAFEARRAY -----------------------------------------------------
;;
;; SAFEARRAY is a tagged multi-dimensional array with an element-
;; type marker and per-dimension lower/upper bounds. AutoLISP
;; programs use `vlax-make-safearray TYPE BOUNDS...` to allocate,
;; then `vlax-safearray-fill` / `vlax-safearray-put-element` to
;; populate. clautolisp keeps the storage as an internal struct
;; (`safearray-data`) inside the runtime's `autolisp-safearray`
;; wrapper's `value` slot.

(defun safearray-of (object operator-name)
  (unless (typep object 'autolisp-safearray)
    (signal-builtin-argument-error
     :invalid-safearray
     operator-name
     "~A expects a SAFEARRAY, got ~S."
     operator-name object))
  (let ((data (autolisp-safearray-value object)))
    (unless (typep data 'safearray-data)
      (signal-builtin-argument-error
       :invalid-safearray
       operator-name
       "~A: SAFEARRAY storage is not a clautolisp safearray-data, got ~S."
       operator-name data))
    data))

(defun coerce-bounds-spec (raw operator-name)
  "Each dimension is given as (cons LOW HIGH); flatten into a list of
(LOW HIGH) pairs, validating integers and LOW <= HIGH."
  (unless (and raw (listp raw))
    (signal-builtin-argument-error
     :invalid-safearray-bounds
     operator-name
     "~A expects a list of (LOW . HIGH) bound pairs, got ~S."
     operator-name raw))
  (mapcar (lambda (pair)
            (unless (and (consp pair)
                         (integerp (car pair))
                         (integerp (cdr pair))
                         (<= (car pair) (cdr pair)))
              (signal-builtin-argument-error
               :invalid-safearray-bounds
               operator-name
               "~A: each bound must be (LOW . HIGH) integer pair with LOW <= HIGH, got ~S."
               operator-name pair))
            (list (car pair) (cdr pair)))
          raw))

(defun bounds-shape (bounds)
  (mapcar (lambda (pair) (1+ (- (second pair) (first pair)))) bounds))

(defun safearray-flat-index (bounds subscripts operator-name)
  (unless (= (length bounds) (length subscripts))
    (signal-builtin-argument-error
     :invalid-safearray-index
     operator-name
     "~A: ~D subscripts required, got ~D."
     operator-name (length bounds) (length subscripts)))
  (let ((flat 0)
        (stride 1))
    (loop for pair in (reverse bounds)
          for sub in (reverse subscripts)
          for low = (first pair)
          for high = (second pair)
          do (unless (and (integerp sub) (<= low sub high))
               (signal-builtin-argument-error
                :invalid-safearray-index
                operator-name
                "~A: subscript ~S out of bounds [~D..~D]."
                operator-name sub low high))
             (incf flat (* (- sub low) stride))
             (setf stride (* stride (1+ (- high low)))))
    flat))

(defparameter *variant-type-codes*
  '((:empty . 0) (:null . 1) (:short . 2) (:integer . 3) (:long . 3)
    (:single . 4) (:real . 5) (:double . 5) (:currency . 6) (:date . 7)
    (:string . 8) (:object . 9) (:vla-object . 9) (:error . 10)
    (:boolean . 11) (:variant . 12) (:byte . 17) (:signed-byte . 16) (:int64 . 20))
  "Internal VARIANT / SAFEARRAY type tag -> the vlax-vb* type code. An
AutoLISP integer is a vlax-vbLong (3), as the reference documents for
vlax-make-variant's default.")

;;; What a VARIANT or an element of a SAFEARRAY holds is of its type: a number put in an array of doubles is a double, one put in an array of
;;; strings its text. Measured with AutoCAD 2022 and BricsCAD V25: probe-arrays-and-variants.lsp. AutoCAD rounds to integers, a half to the even one,
;;; and refuses what is out of their range; BricsCAD drops the fraction and wraps.

(defun %automation-divergence (operator given autocad bricscad)
  (%divergence "automation-value" operator given autocad bricscad))

(defun %automation-boolean (true-p)
  (intern-autolisp-symbol (if true-p ":VLAX-TRUE" ":VLAX-FALSE")))

(defun %automation-boolean-value (value)
  "1 when VALUE is T or :VLAX-TRUE, 0 when it is :VLAX-FALSE, or NIL."
  (and (typep value 'autolisp-symbol)
       (let ((name (autolisp-symbol-name value)))
         (cond ((or (string-equal name "T") (string-equal name ":VLAX-TRUE")) 1)
               ((string-equal name ":VLAX-FALSE") 0)))))

(defun %automation-real-text (number)
  "The text of the double NUMBER in a VARIANT: 1, 5.5, 1E+20."
  (if (zerop number)
      "0"
      (let* ((*read-default-float-format* 'double-float)
             (written (string-upcase (prin1-to-string (abs number))))
             (e (position-if (lambda (c) (find c "ED")) written))
             (mantissa (subseq written 0 e))
             (point (or (position #\. mantissa) (length mantissa)))
             (digits (remove #\. mantissa))
             (zeros (or (position #\0 digits :test-not #'eql) 0))
             ;; the place of the point after the first digit that is not 0
             (exponent (+ (if e (parse-integer written :start (1+ e)) 0) (- point zeros)))
             (digits (string-right-trim "0" (subseq digits zeros)))
             (count (length digits)))
        (concatenate 'string
                     (if (minusp number) "-" "")
                     (cond ((< 15 exponent) (format nil "~A~:[~;.~]~AE+~2,'0D" (char digits 0) (< 1 count) (subseq digits 1) (1- exponent)))
                           ((<= count exponent) (format nil "~A~A" digits (make-string (- exponent count) :initial-element #\0)))
                           ((plusp exponent) (format nil "~A.~A" (subseq digits 0 exponent) (subseq digits exponent)))
                           ((< -5 exponent) (format nil "0.~A~A" (make-string (- exponent) :initial-element #\0) digits))
                           (t (format nil "~A~:[~;.~]~AE-~2,'0D" (char digits 0) (< 1 count) (subseq digits 1) (- 1 exponent))))))))

(defun %automation-text-number (text)
  "The number that TEXT is, with spaces around it, or NIL."
  (let* ((text (string-trim " " text)) (place 0) (digits 0))
    (labels ((next () (and (< place (length text)) (char text place)))
             (sign () (when (find (next) "+-") (incf place)))
             (run () (loop while (and (next) (digit-char-p (next))) do (incf place) (incf digits))))
      (when (plusp (length text))
        (sign) (run)
        (when (eql #\. (next)) (incf place) (run))
        (when (and (plusp digits) (find (next) "eE"))
          (incf place) (setf digits 0) (sign) (run))
        (and (plusp digits) (= place (length text))
             (builtin-atof (make-autolisp-string text)))))))

(defvar *in-range-only* nil
  "True while VLAX-VARIANT-CHANGE-TYPE converts: there BricsCAD does as AutoCAD.")

(defun %automation-integer (number low high)
  "The real or integer NUMBER as an integer from LOW to HIGH, or NIL when it is none."
  (if (and (%bricscad-product-p) (not *in-range-only*))
      (let ((integer (truncate number)))
        (+ low (mod (- integer low) (1+ (- high low)))))
      (let ((integer (if (integerp number) number (and (< (abs number) 1d18) (round number)))))
        (and integer (<= low integer high) integer))))

(defun %typed-automation-value (value code &optional element-p)
  "(values VALUE-AS-CODE T), or (values NIL NIL) when VALUE is not to be made one of the type CODE; ELEMENT-P when it goes into an array."
  (let ((lenient (and element-p (%bricscad-product-p))) (boolean (%automation-boolean-value value)))
    (flet ((give (value) (return-from %typed-automation-value (values value t)))
           (fail () (return-from %typed-automation-value (values nil nil))))
      (when (and (typep value 'autolisp-variant) (/= code 12))
        (return-from %typed-automation-value
          (%typed-automation-value (cdr (variant-pair value "VLAX-MAKE-VARIANT")) code element-p)))
      (flet ((of-number (integral)
               (let ((number (cond ((realp value) value)
                                   ((null value) 0)
                                   (boolean (- boolean))
                                   ((typep value 'autolisp-string)
                                    (cond (lenient 0) ((%bricscad-product-p) nil) (t (%automation-text-number (autolisp-string-value value)))))
                                   (t (and lenient 0)))))
                 (cond ((or (null number) (and (floatp number) (%nan-p number))) (fail))
                       ((not integral) (give (coerce number 'double-float)))
                       (t (let ((integer (%automation-integer number (first integral) (second integral))))
                            (if integer (give integer) (fail))))))))
        (case code
          ((2 18) (of-number '(-32768 32767)))
          (3 (of-number '(-2147483648 2147483647)))
          (16 (of-number '(-128 127)))
          (17 (of-number '(0 255)))
          (20 (of-number (list (- (expt 2 63)) (1- (expt 2 63)))))
          ((5 6 7) (of-number nil))
          (4 (multiple-value-bind (double there) (let ((all (multiple-value-list (%typed-automation-value value 5 element-p)))) (values-list all))
               (if (and there (< (abs double) 3.4d38))
                   (give (coerce (coerce double 'single-float) 'double-float))
                   (fail))))
          (8 (cond ((typep value 'autolisp-string) (give value))
                   (lenient (fail))
                   ((null value) (give (make-autolisp-string "")))
                   ((integerp value) (give (make-autolisp-string (format nil "~D" value))))
                   ((realp value) (give (make-autolisp-string (%automation-real-text value))))
                   (boolean (give (make-autolisp-string (if (= 1 boolean) "-1" "0"))))
                   (t (fail))))
          (9 (cond ((typep value 'autolisp-vla-object) (give value)) (lenient (give nil)) (t (fail))))
          (11 (cond (boolean (give (%automation-boolean (= 1 boolean))))
                    (lenient (give (%automation-boolean t)))
                    ((null value) (give (%automation-boolean nil)))
                    ((realp value) (give (%automation-boolean (/= 0 value))))
                    ((typep value 'autolisp-string)
                     (let ((number (%automation-text-number (autolisp-string-value value))))
                       (if number (give (%automation-boolean (/= 0 number))) (fail))))
                    (t (fail))))
          (12 (cond ((typep value 'autolisp-variant) (give value))
                    ((%default-variant value element-p) (give (%default-variant value element-p)))
                    ((and lenient (atom value)) (give (make-autolisp-variant :value (cons :empty nil))))
                    (t (fail))))
          (t (fail)))))))

(defun %default-variant (value &optional element-p)
  "The VARIANT that holds VALUE when no type is asked for, or NIL: an integer is a long, but BricsCAD makes it a short in an array."
  (let ((code (cond ((integerp value) (if (and element-p (%bricscad-product-p) (typep value '(signed-byte 16))) 2 3))
                    ((realp value) 5)
                    ((null value) 0)
                    ((typep value 'autolisp-string) 8)
                    ((typep value 'autolisp-vla-object) 9)
                    ((%automation-boolean-value value) 11))))
    (cond ((typep value 'autolisp-safearray) (make-autolisp-variant :value (cons :array value)))
          ((eql code 0) (make-autolisp-variant :value (cons :empty nil)))
          (code (make-autolisp-variant :value (cons (%variant-type-tag code) (%typed-automation-value value code)))))))

(defun %first-element (code)
  "What an array of elements of the type CODE has before something is put in it."
  (case code
    ((4 5 6 7) 0d0)
    ((2 3 16 17 18 20) 0)
    (8 (make-autolisp-string ""))
    (11 (%automation-boolean nil))
    (12 (make-autolisp-variant :value (cons :empty nil)))))

(defun %put-in-array-type (value data operator)
  "VALUE as an element of the array DATA, or an error."
  (let ((code (%variant-type-code (safearray-data-type-tag data))))
    (multiple-value-bind (typed there) (%typed-automation-value value code t)
      (unless there
        (signal-builtin-argument-error :invalid-safearray-element operator "~A: ~S is not to be made an element of the type ~D." operator value code))
      (cond ((and (member code '(2 3)) (realp value) (or (floatp value) (/= typed value)))
             (%automation-divergence operator "a number that is no integer of the type" "rounded, an error out of the range" "truncated and wrapped"))
            ((or (and (member code '(4 5)) (typep value 'autolisp-string)) (and (eql code 11) (or (null value) (eql value 0))))
             (%automation-divergence operator "a string for a number, or 0 or nil for a boolean" "an error, :vlax-false" "0.0, :vlax-true")))
      typed)))

(defun %array-subscripts (subscripts operator)
  "SUBSCRIPTS, with reals truncated on BricsCAD."
  (mapcar (lambda (one) (%truncated-index one operator)) subscripts))

(defun builtin-vlax-make-safearray (type &rest bounds)
  "(vlax-make-safearray type (low . high)...): an array of zeros, empty strings and so on."
  (let ((type (%truncated-index type "VLAX-MAKE-SAFEARRAY")))
    (unless (member type (if (%bricscad-product-p) '(2 3 4 5 8 9 11 12 20) '(2 3 4 5 6 7 8 9 11 12 16 17 20)))
      (signal-builtin-argument-error :invalid-safearray-type "VLAX-MAKE-SAFEARRAY" "VLAX-MAKE-SAFEARRAY: ~S is no type of elements." type))
    (when (and (null bounds) (%bricscad-product-p)) (return-from builtin-vlax-make-safearray nil))
    (let* ((parsed (coerce-bounds-spec
                    (mapcar (lambda (pair)
                              (if (consp pair)
                                  (cons (%truncated-index (car pair) "VLAX-MAKE-SAFEARRAY") (%truncated-index (cdr pair) "VLAX-MAKE-SAFEARRAY"))
                                  pair))
                            bounds)
                    "VLAX-MAKE-SAFEARRAY"))
           (size (reduce #'* (bounds-shape parsed) :initial-value 1))
           (tag (car (find type *variant-type-codes* :key #'cdr))))
      (make-autolisp-safearray
       :value (make-safearray-data :type-tag (or tag type)
                                   :bounds parsed
                                   :storage (map-into (make-array size) (lambda () (%first-element type))))))))

(defun builtin-vlax-safearray-fill (safe values)
  "(vlax-safearray-fill array list): as many elements as ARRAY has, in lists of lists when it has several dimensions."
  (require-proper-list values "VLAX-SAFEARRAY-FILL")
  (let* ((data (safearray-of safe "VLAX-SAFEARRAY-FILL"))
         (elements '()))
    (labels ((take (sizes tree)
               (cond ((null sizes) (push (%put-in-array-type tree data "VLAX-SAFEARRAY-FILL") elements))
                     ((and (proper-list-p tree) (= (first sizes) (length tree)))
                      (dolist (branch tree) (take (rest sizes) branch)))
                     (t (signal-builtin-argument-error
                         :invalid-safearray-element "VLAX-SAFEARRAY-FILL"
                         "VLAX-SAFEARRAY-FILL: ~D elements were expected, got ~S." (first sizes) tree)))))
      (take (bounds-shape (safearray-data-bounds data)) values))
    (replace (safearray-data-storage data) (nreverse elements))
    safe))

(defun builtin-vlax-safearray-put-element (safe &rest indices-and-value)
  (when (< (length indices-and-value) 2)
    (signal-builtin-argument-error
     :wrong-number-of-arguments
     "VLAX-SAFEARRAY-PUT-ELEMENT"
     "VLAX-SAFEARRAY-PUT-ELEMENT expects subscripts followed by a value."))
  (let* ((data (safearray-of safe "VLAX-SAFEARRAY-PUT-ELEMENT"))
         (subscripts (%array-subscripts (butlast indices-and-value) "VLAX-SAFEARRAY-PUT-ELEMENT"))
         (value (car (last indices-and-value)))
         (flat (safearray-flat-index (safearray-data-bounds data)
                                     subscripts
                                     "VLAX-SAFEARRAY-PUT-ELEMENT")))
    (setf (aref (safearray-data-storage data) flat) (%put-in-array-type value data "VLAX-SAFEARRAY-PUT-ELEMENT"))
    value))

(defun builtin-vlax-safearray-get-element (safe &rest indices)
  (let* ((data (safearray-of safe "VLAX-SAFEARRAY-GET-ELEMENT"))
         (flat (safearray-flat-index (safearray-data-bounds data)
                                     (%array-subscripts indices "VLAX-SAFEARRAY-GET-ELEMENT")
                                     "VLAX-SAFEARRAY-GET-ELEMENT")))
    (aref (safearray-data-storage data) flat)))

(defun builtin-vlax-safearray->list (safe)
  "The elements of SAFE as a list. An array with NO element (upper bound
below the lower one -- IntersectWith's result when nothing meets) is an
error on both vendors (measured, intersectwith-probe 2026-10-08): AutoCAD
\"ActiveX Server returned an error: Invalid index\", BricsCAD \"bad argument
type ... expected SAFEARRAY\"."
  (let* ((data (safearray-of safe "VLAX-SAFEARRAY->LIST"))
         (storage (safearray-data-storage data)))
    (when (zerop (length storage))
      (let* ((dialect (ignore-errors (current-evaluation-dialect)))
             (product (and dialect
                           (ignore-errors
                            (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))))
        (if (eq product :bricscad)
            (signal-builtin-argument-error
             :empty-safearray "VLAX-SAFEARRAY->LIST"
             "bad argument type <#<safearray...>> ; expected SAFEARRAY at [vlax-safearray->list]")
            (signal-builtin-argument-error
             :empty-safearray "VLAX-SAFEARRAY->LIST"
             "ActiveX Server returned an error: Invalid index"))))
    ;; nested for several dimensions (BricsCAD V25 / V27, probe-activex-step1b.lsp)
    (if (rest (safearray-data-bounds data))
        (%safearray-nested-value (safearray-data-bounds data) storage)
        (coerce storage 'list))))

(defun builtin-vlax-safearray-type (safe)
  "The element type of SAFE as its vlax-vb* code (spec: Integer type code)."
  (let ((data (safearray-of safe "VLAX-SAFEARRAY-TYPE")))
    (%variant-type-code (safearray-data-type-tag data))))

(defun builtin-vlax-safearray-get-l-bound (safe dim)
  (let* ((data (safearray-of safe "VLAX-SAFEARRAY-GET-L-BOUND"))
         (i (require-int32 (%truncated-index dim "VLAX-SAFEARRAY-GET-L-BOUND") "VLAX-SAFEARRAY-GET-L-BOUND"))
         (pair (nth (if (< 0 i 65536) (1- i) 65536) (safearray-data-bounds data))))
    (cond
      ((null pair)
       (signal-builtin-argument-error
        :invalid-safearray-dimension
        "VLAX-SAFEARRAY-GET-L-BOUND"
        "Dimension ~D is out of range." dim))
      (t (first pair)))))

(defun builtin-vlax-safearray-get-u-bound (safe dim)
  (let* ((data (safearray-of safe "VLAX-SAFEARRAY-GET-U-BOUND"))
         (i (require-int32 (%truncated-index dim "VLAX-SAFEARRAY-GET-U-BOUND") "VLAX-SAFEARRAY-GET-U-BOUND"))
         (pair (nth (if (< 0 i 65536) (1- i) 65536) (safearray-data-bounds data))))
    (cond
      ((null pair)
       (signal-builtin-argument-error
        :invalid-safearray-dimension
        "VLAX-SAFEARRAY-GET-U-BOUND"
        "Dimension ~D is out of range." dim))
      (t (second pair)))))

;;; --- VARIANT -------------------------------------------------------
;;
;; Internal storage: a (cons type-keyword inner-value) pair.
;; Inner-value is of the type that type-keyword names: one of :integer,
;; :real, :string, :array, :short, :boolean and so on; see
;; %TYPED-AUTOMATION-VALUE.

(defun variant-pair (object operator-name)
  (unless (typep object 'autolisp-variant)
    (signal-builtin-argument-error
     :invalid-variant
     operator-name
     "~A expects a VARIANT, got ~S."
     operator-name object))
  (let ((pair (autolisp-variant-value object)))
    (unless (consp pair)
      (signal-builtin-argument-error
       :invalid-variant
       operator-name
       "~A: VARIANT storage is not a (TYPE . VALUE) pair, got ~S."
       operator-name pair))
    pair))

(defun builtin-vlax-make-variant (&optional value (type nil type-p))
  "(vlax-make-variant [value [type]]): VALUE as the type asks for, or as the type that goes with it."
  (flet ((refuse ()
           (signal-builtin-argument-error :invalid-variant-value "VLAX-MAKE-VARIANT" "VLAX-MAKE-VARIANT: ~S is not to be made one of the type ~S."
                                          value type))
         (made (code content) (make-autolisp-variant :value (cons (or (car (find code *variant-type-codes* :key #'cdr)) code) content))))
    (when (and type-p (or (null type) (member type '(-1 12))))
      (%automation-divergence "VLAX-MAKE-VARIANT" "nil, -1 or 12 for the type" "as without a type" "an error")
      (if (%bricscad-product-p) (refuse) (setf type-p nil)))
    (cond ((not type-p)
           (if (typep value 'autolisp-variant)
               (make-autolisp-variant :value (let ((pair (variant-pair value "VLAX-MAKE-VARIANT"))) (cons (car pair) (cdr pair))))
               (or (%default-variant value) (refuse))))
          ((not (integerp type)) (refuse))
          ((<= 8192 type)
           (if (and (typep value 'autolisp-safearray)
                    (= type (+ 8192 (%variant-type-code (safearray-data-type-tag (safearray-of value "VLAX-MAKE-VARIANT"))))))
               (%default-variant value)
               (refuse)))
          ((and (null value) (%bricscad-product-p) (member type '(0 1 2 3 4 5 8 11 17)))
           (when (/= type 0) (%automation-divergence "VLAX-MAKE-VARIANT" "nil with a type" "0, an empty string" "an empty variant"))
           (made 0 nil))
          ((member type '(0 1)) (made type nil))
          ((and (%bricscad-product-p) (typep value 'autolisp-string) (/= type 8)) (refuse))
          (t (multiple-value-bind (content there) (%typed-automation-value value type)
               (if there (made type content) (refuse)))))))

(defun %variant-type-code (tag)
  (if (integerp tag) tag (or (cdr (assoc tag *variant-type-codes*)) 12)))

(defun %variant-type-tag (code)
  "A vlax-vb* integer CODE as the internal tag (an array code as :ARRAY)."
  (cond ((>= code 8192) :array)
        (t (or (car (find code *variant-type-codes* :key #'cdr)) :variant))))

(defun builtin-vlax-variant-type (variant)
  "The variant's vlax-vb* type code (spec: Integer type code): 8192 + the
element type for an array -- 8197 for the array of doubles a point or
IntersectWith returns (measured on AutoCAD and BricsCAD, 2026-10-08)."
  (let* ((pair (variant-pair variant "VLAX-VARIANT-TYPE"))
         (tag (car pair)))
    (if (eq tag :array)
        (+ 8192 (let ((inner (cdr pair)))
                  (if (typep inner 'autolisp-safearray)
                      (%variant-type-code
                       (safearray-data-type-tag (safearray-of inner "VLAX-VARIANT-TYPE")))
                      12)))
        (%variant-type-code tag))))

(defun builtin-vlax-variant-value (variant)
  (cdr (variant-pair variant "VLAX-VARIANT-VALUE")))

(defun builtin-vlax-variant-change-type (variant new-type)
  "(vlax-variant-change-type variant type): a new VARIANT with the value as TYPE; when it is not to be made one, nil on AutoCAD, and a copy
on BricsCAD."
  (let* ((pair (variant-pair variant "VLAX-VARIANT-CHANGE-TYPE"))
         (*in-range-only* t)
         ;; a real is no type on AutoCAD; with one BricsCAD leaves the variant as it was
         (code (if (and (floatp new-type) (%bricscad-product-p)) 12 new-type)))
    (unless (integerp code)
      (signal-builtin-argument-error :invalid-variant-type "VLAX-VARIANT-CHANGE-TYPE" "VLAX-VARIANT-CHANGE-TYPE: ~S is no type." new-type))
    (flet ((made (content) (make-autolisp-variant :value (cons (or (car (find code *variant-type-codes* :key #'cdr)) code) content))))
      (cond ((member code '(0 1)) (made nil))
            ((and (<= 8192 code) (= code (builtin-vlax-variant-type variant))) (make-autolisp-variant :value (cons (car pair) (cdr pair))))
            (t (multiple-value-bind (content there)
                   (if (eql code 12)
                       (values nil nil)
                       ;; a string is read in the same way on both
                       (if (typep (cdr pair) 'autolisp-string)
                           (let ((number (%automation-text-number (autolisp-string-value (cdr pair)))))
                             (cond ((eql code 8) (values (cdr pair) t))
                                   (number (%typed-automation-value number code))
                                   (t (values nil nil))))
                           (%typed-automation-value (cdr pair) code)))
                 (cond (there (made content))
                       (t (%automation-divergence "VLAX-VARIANT-CHANGE-TYPE" "a value that is not to be made one of the type" "nil"
                                                  "the variant as it was")
                          (cond ((not (%bricscad-product-p)) nil)
                                ((or (<= 0 code 20) (<= 8192 code)) (make-autolisp-variant :value (cons (car pair) (cdr pair))))
                                (t (signal-builtin-argument-error :invalid-variant-type "VLAX-VARIANT-CHANGE-TYPE"
                                                                  "VLAX-VARIANT-CHANGE-TYPE: ~S is no type." new-type)))))))))))

;;; --- Points, transform matrices, safearray extras (Group A) -------
;;;
;;; vla-* methods that take points/matrices expect ActiveX VARIANTs
;;; wrapping SAFEARRAYs of doubles. vlax-2d-point / -3d-point / -tmatrix
;;; build those; vlax-safearray-get-dim / -value round out the safearray
;;; introspection surface. (autolisp-spec ch.19; -2d-point / -value are
;;; BricsCAD-only spellings, -value documented identical to ->list.)

(defun %args->coordinate-doubles (args count operator-name)
  "ARGS is either a single point list or COUNT separate numbers. Return
a list of exactly COUNT double-floats; a 2D point handed to the 3D form
is padded with Z = 0.0 (spec 69891-69941)."
  (let ((raw (if (and args (listp (first args)) (or (null (rest args)) (and (first args) (not (%bricscad-product-p)))))
                 (first args)             ; AutoCAD does not look at what follows the list
                 args)))
    (require-proper-list raw operator-name)
    (let ((nums (mapcar (lambda (n) (coerce (require-number n operator-name) 'double-float))
                        raw)))
      (cond
        ((= (length nums) count) nums)
        ((and (= count 3) (= (length nums) 2)) (append nums (list 0.0d0)))
        (t (signal-builtin-argument-error
            :invalid-point operator-name
            "~A expects ~D coordinate(s)~:[~; (or a 2D point)~], got ~D."
            operator-name count (= count 3) (length nums)))))))

(defun %doubles->safearray (doubles)
  (let ((n (length doubles)))
    (make-autolisp-safearray
     :value (make-safearray-data
             :type-tag :double
             :bounds (list (list 0 (1- n)))
             :storage (make-array n :initial-contents doubles)))))

(defun %safearray-variant (safearray)
  (make-autolisp-variant :value (cons :array safearray)))

(defun %as-safearray (object operator-name)
  "Accept a SAFEARRAY, or a VARIANT wrapping one, and return the
autolisp-safearray. vlax-safearray-value / -get-dim take either."
  (cond
    ((typep object 'autolisp-safearray) object)
    ((and (typep object 'autolisp-variant)
          (consp (autolisp-variant-value object))
          (typep (cdr (autolisp-variant-value object)) 'autolisp-safearray))
     (cdr (autolisp-variant-value object)))
    (t (signal-builtin-argument-error
        :invalid-safearray operator-name
        "~A expects a SAFEARRAY (or a VARIANT wrapping one), got ~S."
        operator-name object))))

(defun builtin-vlax-3d-point (&rest args)
  (%safearray-variant (%doubles->safearray
                       (%args->coordinate-doubles args 3 "VLAX-3D-POINT"))))

(defun builtin-vlax-2d-point (&rest args)
  ;; of a point of three coordinates, the first two (BricsCAD V25, which alone has the function)
  (let ((args (if (and args (null (rest args)) (consp (first args)) (proper-list-p (first args)) (= 3 (length (first args)))
                       (every #'numberp (first args)))
                  (list (butlast (first args)))
                  args)))
    (%safearray-variant (%doubles->safearray (%args->coordinate-doubles args 2 "VLAX-2D-POINT")))))

(defun builtin-vlax-tmatrix (rows)
  "(vlax-tmatrix '((..4..)(..4..)(..4..)(..4..))) -> a VARIANT wrapping a
4x4 double SAFEARRAY, as consumed by vla-transformby (spec 72156-72197)."
  (require-proper-list rows "VLAX-TMATRIX")
  (unless (= (length rows) 4)
    (signal-builtin-argument-error
     :invalid-matrix "VLAX-TMATRIX"
     "VLAX-TMATRIX expects four rows, got ~D." (length rows)))
  (let ((storage (make-array 16))
        (i 0))
    (dolist (row rows)
      (require-proper-list row "VLAX-TMATRIX")
      (unless (= (length row) 4)
        (signal-builtin-argument-error
         :invalid-matrix "VLAX-TMATRIX"
         "VLAX-TMATRIX: each row must have 4 numbers, got ~D." (length row)))
      (dolist (n row)
        (setf (aref storage i)
              (coerce (require-number n "VLAX-TMATRIX") 'double-float))
        (incf i)))
    (%safearray-variant
     (make-autolisp-safearray
      :value (make-safearray-data :type-tag :double
                                  :bounds (list (list 0 3) (list 0 3))
                                  :storage storage)))))

(defun builtin-vlax-safearray-get-dim (safe)
  (length (safearray-data-bounds
           (safearray-of (%as-safearray safe "VLAX-SAFEARRAY-GET-DIM")
                         "VLAX-SAFEARRAY-GET-DIM"))))

(defun %safearray-nested-value (bounds storage)
  "Reconstruct nested (row-major) lists from flat STORAGE per BOUNDS."
  (labels ((build (dims offset)
             (if (null dims)
                 (aref storage offset)
                 (let* ((n (first dims))
                        (rest-dims (rest dims))
                        (rest-size (reduce #'* rest-dims :initial-value 1)))
                   (loop for k below n
                         collect (build rest-dims (+ offset (* k rest-size))))))))
    (build (bounds-shape bounds) 0)))

(defun builtin-vlax-safearray-value (safe)
  "Safearray contents as a Lisp list; nested lists for multi-dimensional
arrays. Documented identical to vlax-safearray->list for 1D (spec 81442)."
  (let* ((data (safearray-of (%as-safearray safe "VLAX-SAFEARRAY-VALUE")
                             "VLAX-SAFEARRAY-VALUE"))
         (bounds (safearray-data-bounds data))
         (storage (safearray-data-storage data)))
    (if (<= (length bounds) 1)
        (coerce storage 'list)
        (%safearray-nested-value bounds storage))))

;;; --- Phase 14b: reactor (vlr-*) builtin family ---------------------
;;;
;;; A reactor is a host-side event-callback subscription object.
;;; clautolisp's reactor surface dispatches against the runtime's
;;; per-document and per-application registries; the actual events
;;; are emitted by cador (and, in Phase 16, LiveHost) via the
;;; runtime's signal-document-event / signal-application-event
;;; helpers. Reactors are the AutoLISP-visible piece of the
;;; observer pattern; the host-object ontology + lifecycle is
;;; documented in clautolisp/documentation/design.org and pinned
;;; normatively in autolisp-spec ch.21 ("Host Object Ontology and
;;; Lifecycles").

(defun current-document-or-error (operator-name)
  (let* ((context (clautolisp.autolisp-runtime:current-evaluation-context))
         (document (and context
                        (clautolisp.autolisp-runtime:evaluation-context-current-document
                         context))))
    (unless document
      (signal-builtin-argument-error
       :no-current-document
       operator-name
       "~A: no current document is bound to the evaluation context."
       operator-name))
    document))

(defun current-session-or-error (operator-name)
  (let* ((context (clautolisp.autolisp-runtime:current-evaluation-context))
         (session (and context
                       (clautolisp.autolisp-runtime:evaluation-context-session
                        context))))
    (unless session
      (signal-builtin-argument-error
       :no-current-session
       operator-name
       "~A: no current session is bound to the evaluation context."
       operator-name))
    session))

;; What the functions answer to arguments in and out of the ordinary: probe-reactor-functions.lsp and -2.lsp, AutoCAD 2022 and
;; BricsCAD V25, 2026-12-29.
(defun %reactor-divergence (operator given autocad bricscad)
  (%divergence "reactor-answer" operator given autocad bricscad))

(defun %reactor-text (object)
  "OBJECT, a string or the name of a symbol, or NIL."
  (cond ((typep object 'autolisp-symbol) (autolisp-symbol-name object))
        ((keywordp object) (concatenate 'string ":" (symbol-name object)))
        ((typep object 'autolisp-string) (autolisp-string-value object))))

(defun %reaction-of (kind object)
  "The reaction, a keyword as :VLR-COMMANDENDED, that OBJECT, a symbol as :vlr-commandEnded, names for reactors of KIND, or NIL.
A document reactor, clautolisp's own, takes any."
  (let ((name (and (or (keywordp object) (typep object 'autolisp-symbol)) (%reactor-text object))))
    (when (and name (> (length name) 5) (string-equal ":VLR-" name :end2 5)
               (or (eq kind :document)
                   (member (subseq name 5) (funcall '%reaction-names-of kind) :test #'string-equal)))
      (intern (string-upcase (subseq name 1)) "KEYWORD"))))

(defun %reaction-callback (callback operator)
  "CALLBACK as a reactor keeps it, a symbol, or NIL when it can't be one: a function object and a lambda list are refused by both
products. A string names a function; on BricsCAD it is never called."
  (cond ((null callback) nil)
        ((typep callback 'autolisp-symbol) callback)
        ((typep callback 'autolisp-string)
         (%reactor-divergence operator "the name of a callback as a string" "it is called" "it is never called")
         (if (%bricscad-product-p) callback (%callback-symbol callback)))))

(defun %callback-symbol (callback)
  (if (typep callback 'autolisp-string)
      (intern-autolisp-symbol (string-upcase (autolisp-string-value callback)))
      callback))

(defun %keep-reactions (reactor reactions)
  "REACTIONS, conses (NAME . CALLBACK) in the order of VLR-REACTIONS, are those of REACTOR. Of two for one name the last, which was
given first, is called."
  (let ((table (reactor-callbacks reactor)))
    (clrhash table)
    (loop for (name . callback) in reactions do (setf (gethash name table) callback))
    (setf (reactor-reactions reactor) reactions)))

(defun %with-reaction (reactions name callback)
  "REACTIONS, the latest first, with CALLBACK for NAME, at the place of the one that was there."
  (let ((found (assoc name reactions)))
    (if found (substitute (cons name callback) found reactions) (acons name callback reactions))))

(defun %given-reactions (kind callbacks operator)
  "The reactions of a new reactor of KIND for CALLBACKS, a list of (REACTION . CALLBACK), or :REFUSED when BricsCAD makes no
reactor and gives nil; AutoCAD signals an error for a list that has a wrong element."
  (let ((reactions '()) (first-p t))
    (flet ((refuse (what)
             (%reactor-divergence operator what "an error" "nil, and no reactor")
             (if (%bricscad-product-p)
                 (return-from %given-reactions :refused)
                 (signal-builtin-argument-error :invalid-reactor-callbacks operator "~A: ~A in ~S." operator what callbacks)))
           (invalid ()
             (signal-builtin-argument-error :invalid-reactor-callbacks operator
                                            "~A expects a list of (REACTION . CALLBACK), got ~S." operator callbacks)))
      (loop for rest = callbacks then (rest rest)
            while rest
            do (unless (consp rest) (invalid))
               (let ((entry (first rest)))
                 (unless (consp entry) (if first-p (refuse "an element that is no pair") (invalid)))
                 (let ((name (%reaction-of kind (car entry))))
                   (unless name (refuse "a reaction that reactors of the type don't have"))
                   (let ((callback (%reaction-callback (cdr entry) operator)))
                     (unless callback (refuse "a callback that is no symbol"))
                     (when (assoc name reactions)
                       (%reactor-divergence operator "one reaction twice" "the last callback" "the first callback, and both listed"))
                     (setf reactions (if (%bricscad-product-p)
                                         (acons name callback reactions)
                                         (%with-reaction reactions name callback))
                           first-p nil))))))
    reactions))

(defun %reactor-owner (owner operator)
  "OWNER, or an error: only a VLA-object is one."
  (unless (typep owner 'autolisp-vla-object)
    (signal-builtin-argument-error :invalid-reactor-owners operator "~A expects a VLA-object, got ~S." operator owner))
  owner)

(defun %with-owner (owners owner)
  "OWNERS and OWNER, once: in front on AutoCAD, at the end on BricsCAD."
  (cond ((member owner owners :test #'%same-reference-p) owners)
        ((%bricscad-product-p) (append owners (list owner)))
        (t (cons owner owners))))

(defun %given-owners (owners operator)
  (unless (and (listp owners) (null (cdr (last owners))))
    (signal-builtin-argument-error :invalid-reactor-owners operator "~A expects a list of VLA-objects, got ~S." operator owners))
  (let ((kept '()))
    (dolist (owner owners kept) (setf kept (%with-owner kept (%reactor-owner owner operator))))))

(defun ensure-reactor (object operator-name)
  (unless (typep object 'reactor)
    (signal-builtin-argument-error
     :invalid-reactor
     operator-name
     "~A expects a reactor object, got ~S."
     operator-name object))
  object)

(defun %ensure-object-reactor (object operator)
  (unless (eq :object (reactor-kind (ensure-reactor object operator)))
    (signal-builtin-argument-error :invalid-reactor operator "~A expects an object reactor, got ~S." operator object))
  object)

(defun %reactor-type-symbol-name (kind)
  "The name of KIND's type symbol, as VLR-TYPE and VLR-TYPES give it:
\":VLR-COMMAND-REACTOR\" (printed :VLR-Command-Reactor under the AutoCAD
dialects, which show AutoCAD's own case)."
  (format nil ":VLR-~A-REACTOR" (string-upcase (symbol-name kind))))

(defparameter *vlr-types-order*
  ;; (vlr-types) as each product lists it, measured 2026-12-18 (AutoCAD 2022
  ;; accoreconsole, BricsCAD V25.2): the same 19 types, in two orders; no
  ;; document reactor type on either.
  '((:autocad :linker :editor :acdb :docmanager :command :lisp :dxf :dwg :insert
     :wblock :sysvar :deepclone :xref :undo :window :toolbar :mouse
     :miscellaneous :object)
    (:bricscad :editor :command :mouse :lisp :dwg :dxf :miscellaneous :deepclone
     :sysvar :window :toolbar :insert :wblock :undo :docmanager :linker :xref
     :object :acdb)))

(defun %reactor-kinds ()
  (rest (assoc (if (%bricscad-product-p) :bricscad :autocad) *vlr-types-order*)))

(defun %reactor-kind-of-type (type)
  "The kind of the reactors of TYPE, a symbol as :VLR-Command-Reactor, or NIL."
  (let ((name (and (or (keywordp type) (typep type 'autolisp-symbol)) (%reactor-text type))))
    (and name (find-if (lambda (kind) (string-equal name (%reactor-type-symbol-name kind))) (reactor-type-keywords)))))

(defun install-new-reactor (kind owners data callbacks given-p)
  "A new reactor of KIND, in service, or NIL when BricsCAD makes none for CALLBACKS. BricsCAD demands all arguments, and callbacks."
  (let ((operator (string-upcase (reactor-type-name kind))))
    (unless callbacks
      (%reactor-divergence operator (if given-p "nil for the callbacks" "too few arguments") "a reactor without callbacks" "an error")
      (when (%bricscad-product-p)
        (signal-builtin-argument-error :invalid-reactor-callbacks operator
                                       "bad argument type <NIL> ; expected <LIST> at [~A]" (reactor-type-name kind))))
    (let ((owners (%given-owners owners operator))
          (reactions (%given-reactions kind callbacks operator)))
      (unless (eq :refused reactions)
        (let ((reactor (make-reactor :kind kind :scope (reactor-type-scope kind) :owners owners :data data)))
          (%keep-reactions reactor reactions)
          (%put-reactor-in-service reactor operator))))))

(defun %put-reactor-in-service (reactor operator)
  (setf (reactor-active-p reactor) t)
  (let ((document (or (reactor-document reactor) (current-document-or-error operator))))
    ;; an application's reactor belongs to a document too: it is told of the events of that one unless VLR-SET-NOTIFICATION says otherwise
    (setf (reactor-document reactor) document)
    (ecase (reactor-scope reactor)
      (:document (add-reactor-to-document document reactor))
      (:application (add-reactor-to-session (current-session-or-error operator) reactor))))
  reactor)

(defmacro define-vlr-constructor (name kind requires-owners-p)
  "Generate a vlr-FOO-reactor builtin for KIND.

REQUIRES-OWNERS-P is non-nil for the constructor whose first
argument is the owners list (vlr-object-reactor) and nil for the
ones whose first argument is the data. AutoCAD takes no argument at all."
  `(defun ,name (&optional ,@(if requires-owners-p '(owners) '()) data (callbacks nil given-p))
     (install-new-reactor ,kind ,(if requires-owners-p 'owners nil) data callbacks given-p)))

(define-vlr-constructor builtin-vlr-acdb-reactor          :acdb           nil)
(define-vlr-constructor builtin-vlr-command-reactor       :command        nil)
(define-vlr-constructor builtin-vlr-deepclone-reactor     :deepclone      nil)
(define-vlr-constructor builtin-vlr-document-reactor      :document       nil)
(define-vlr-constructor builtin-vlr-dwg-reactor           :dwg            nil)
(define-vlr-constructor builtin-vlr-dxf-reactor           :dxf            nil)
(define-vlr-constructor builtin-vlr-insert-reactor        :insert         nil)
(define-vlr-constructor builtin-vlr-mouse-reactor         :mouse          nil)
(define-vlr-constructor builtin-vlr-object-reactor        :object         t)
(define-vlr-constructor builtin-vlr-sysvar-reactor        :sysvar         nil)
(define-vlr-constructor builtin-vlr-toolbar-reactor       :toolbar        nil)
(define-vlr-constructor builtin-vlr-undo-reactor          :undo           nil)
(define-vlr-constructor builtin-vlr-wblock-reactor        :wblock         nil)
(define-vlr-constructor builtin-vlr-window-reactor        :window         nil)
(define-vlr-constructor builtin-vlr-xref-reactor          :xref           nil)
(define-vlr-constructor builtin-vlr-docmanager-reactor    :docmanager     nil)
(define-vlr-constructor builtin-vlr-editor-reactor        :editor         nil)
(define-vlr-constructor builtin-vlr-linker-reactor        :linker         nil)
(define-vlr-constructor builtin-vlr-lisp-reactor          :lisp           nil)
(define-vlr-constructor builtin-vlr-miscellaneous-reactor :miscellaneous  nil)

;;; Introspection / mutation -------------------------------------

(defun builtin-vlr-add (reactor)
  "Put REACTOR back in service; nil when it is."
  (unless (reactor-active-p (ensure-reactor reactor "VLR-ADD"))
    (%put-reactor-in-service reactor "VLR-ADD")))

(defun builtin-vlr-remove (reactor)
  "Take REACTOR out of service; nil when it is out."
  (when (reactor-active-p (ensure-reactor reactor "VLR-REMOVE"))
    (ecase (reactor-scope reactor)
      (:document
       (when (reactor-document reactor)
         (remove-reactor-from-document (reactor-document reactor) reactor)))
      (:application
       (remove-reactor-from-session (current-session-or-error "VLR-REMOVE") reactor)))
    (setf (reactor-active-p reactor) nil)
    reactor))

(defun %grouped-reactors (types)
  "The reactors in service of TYPES, kinds, or of all for NIL, as VLR-REACTORS lists them: ((TYPE REACTOR ...) ...), the last type
first; within a type the latest first on AutoCAD, last on BricsCAD."
  (let ((reactors (sort (copy-list (all-session-reactors (current-session-or-error "VLR-REACTORS"))) #'< :key #'reactor-added)))
    (unless (%bricscad-product-p) (setf reactors (nreverse reactors)))
    (loop for kind in (reverse (or types (append (%reactor-kinds) '(:document))))
          for own = (remove kind reactors :key #'reactor-kind :test-not #'eq)
          when own collect (cons (intern-autolisp-symbol (%reactor-type-symbol-name kind)) own))))

(defun %kinds-of-types (types operator)
  "The kinds of TYPES. AutoCAD refuses what is no type, BricsCAD leaves it out."
  (loop for type in types
        for kind = (%reactor-kind-of-type type)
        if kind collect kind
          else do (%reactor-divergence operator "what is no type of reactors" "an error" "it is left out")
                  (unless (%bricscad-product-p)
                    (signal-builtin-argument-error :invalid-reactor-type operator
                                                   "~A expects types of reactors, got ~S." operator type))))

(defun %report-reactor-order (operator groups)
  (when (or (rest groups) (some #'cddr groups))
    (%reactor-divergence operator "several reactors" "the latest of a type first" "the latest of a type last"))
  groups)

(defun builtin-vlr-reactors (&rest types)
  (let ((session (current-session-or-error "VLR-REACTORS")))
    ;; AutoCAD does not look at TYPES when there is no reactor
    (when (all-session-reactors session)
      (let ((kinds (%kinds-of-types types "VLR-REACTORS")))
        (when (or kinds (null types))
          (%report-reactor-order "VLR-REACTORS" (%grouped-reactors kinds)))))))

(defun builtin-vlr-remove-all (&rest types)
  "Take the reactors of TYPES, or all, out of service; the answer lists them as VLR-REACTORS does."
  (let ((kinds (%kinds-of-types types "VLR-REMOVE-ALL")))
    (when (or kinds (null types))
      (let ((groups (%grouped-reactors kinds)))
        (dolist (group groups) (mapc #'builtin-vlr-remove (rest group)))
        (%report-reactor-order "VLR-REMOVE-ALL" groups)))))

(defun builtin-vlr-data (reactor)
  (reactor-data (ensure-reactor reactor "VLR-DATA")))

(defun builtin-vlr-data-set (reactor new-data)
  ;; any object, as the products (2026-12-18)
  (setf (reactor-data (ensure-reactor reactor "VLR-DATA-SET")) new-data))

(defun builtin-vlr-owners (reactor)
  (copy-list (reactor-owners (%ensure-object-reactor reactor "VLR-OWNERS"))))

(defun builtin-vlr-owner-add (reactor owner)
  (%ensure-object-reactor reactor "VLR-OWNER-ADD")
  (%reactor-owner owner "VLR-OWNER-ADD")
  (setf (reactor-owners reactor) (%with-owner (reactor-owners reactor) owner))
  owner)

(defun builtin-vlr-owner-remove (reactor owner)
  "OWNER is no owner of REACTOR any more -- except on AutoCAD 2022, where VLR-OWNERS goes on listing it and its changes go on calling
the callbacks. The answer is OWNER; nil for an erased one on BricsCAD."
  (%ensure-object-reactor reactor "VLR-OWNER-REMOVE")
  (%reactor-owner owner "VLR-OWNER-REMOVE")
  (when (member owner (reactor-owners reactor) :test #'%same-reference-p)
    (%reactor-divergence "VLR-OWNER-REMOVE" "an owner" "it remains one" "it is one no more")
    (unless (%autocad-product-p)
      (setf (reactor-owners reactor) (remove owner (reactor-owners reactor) :test #'%same-reference-p))))
  (if (and (%bricscad-product-p) (ignore-errors (autolisp-true-p (builtin-vlax-erased-p owner)))) nil owner))

(defun %check-notification-in-service (reactor operator)
  (unless (reactor-active-p reactor)
    (%reactor-divergence operator "a reactor that is removed" "an error" "the same as of any other")
    (when (%autocad-product-p)
      (signal-builtin-argument-error :invalid-reactor operator "~A expects a reactor in service, got ~S." operator reactor))))

(defun builtin-vlr-set-notification (reactor mode)
  (let ((new (and (typep mode 'autolisp-symbol)
                  (find (autolisp-symbol-name mode) '(:all-documents :active-document-only) :test #'string-equal))))
    (ensure-reactor reactor "VLR-SET-NOTIFICATION")
    (unless new
      (signal-builtin-argument-error :invalid-notification-mode "VLR-SET-NOTIFICATION"
                                     "VLR-SET-NOTIFICATION expects ALL-DOCUMENTS or ACTIVE-DOCUMENT-ONLY, got ~S." mode))
    (%check-notification-in-service reactor "VLR-SET-NOTIFICATION")
    (setf (reactor-notification reactor) new)
    reactor))

(defun builtin-vlr-notification (reactor)
  (%check-notification-in-service (ensure-reactor reactor "VLR-NOTIFICATION") "VLR-NOTIFICATION")
  (intern-autolisp-symbol (symbol-name (reactor-notification reactor))))

(defun builtin-vlr-document (reactor)
  "The VLA-object of REACTOR's document."
  (let* ((document (or (reactor-document (ensure-reactor reactor "VLR-DOCUMENT")) (current-document-or-error "VLR-DOCUMENT")))
         (host (current-evaluation-host))
         (application (host-vlax-get-acad-object host)))
    (or (unless (eq document (current-document-or-error "VLR-DOCUMENT"))
          (ignore-errors
           (host-vlax-invoke-method host (host-vlax-get-property host application "Documents") "Item"
                                    (list (make-autolisp-string
                                           (clautolisp.autolisp-runtime:document-namespace-name document))))))
        (host-vlax-get-property host application "ActiveDocument"))))

(defun builtin-vlr-current-reaction-name ()
  "The reaction being dispatched, :VLR-commandWillStart ..., inside a reactor
callback; nil outside one (AutoCAD 2022, measured 2026-12-18)."
  (let ((name clautolisp.autolisp-runtime:*current-reaction-name*))
    (and name (intern-autolisp-symbol (concatenate 'string ":" (symbol-name name))))))

(defun builtin-vlr-reactions (reactor)
  "((:VLR-commandWillStart . CB) ...), the reactions as AutoLISP symbols."
  (loop for (name . callback) in (reactor-reactions (ensure-reactor reactor "VLR-REACTIONS"))
        collect (cons (intern-autolisp-symbol (concatenate 'string ":" (symbol-name name))) (%callback-symbol callback))))

(defun builtin-vlr-reaction-set (reactor reaction-name new-callback)
  "The answer is the callback: its name as a string on AutoCAD, the symbol on BricsCAD."
  (let* ((operator "VLR-REACTION-SET")
         (name (%reaction-of (reactor-kind (ensure-reactor reactor operator)) reaction-name))
         (reactions (reactor-reactions reactor)))
    (unless name
      (signal-builtin-argument-error :invalid-reaction-name operator
                                     "~A expects a reaction that reactors of the type have, got ~S." operator reaction-name))
    (let ((callback (or (%reaction-callback new-callback operator)
                        ;; BricsCAD keeps the callback when it is given a function object
                        (when (typep new-callback '(or autolisp-usubr autolisp-subr))
                          (%reactor-divergence operator "a function object" "an error" "the callback remains")
                          (and (%bricscad-product-p) (cdr (assoc name reactions)))))))
      (unless callback
        (signal-builtin-argument-error :invalid-reactor-callbacks operator
                                       "~A expects a symbol that names a function, got ~S." operator new-callback))
      (%reactor-divergence operator "a callback" "its name as a string" "the symbol")
      (%keep-reactions reactor
                       (if (%bricscad-product-p)
                           (append (reverse (remove name reactions :key #'car)) (list (cons name callback)))
                           (%with-reaction reactions name callback)))
      (cond ((%bricscad-product-p) (%callback-symbol callback))
            ((typep new-callback 'autolisp-string) new-callback)
            (t (make-autolisp-string (autolisp-symbol-name callback)))))))

(defun builtin-vlr-added-p (reactor)
  (and (reactor-active-p (ensure-reactor reactor "VLR-ADDED-P")) (autolisp-true)))

(defun builtin-vlr-type (reactor)
  "The reactor's type symbol: :VLR-Command-Reactor ... (measured on both
products, 2026-12-18; it was the bare kind, COMMAND)."
  (intern-autolisp-symbol
   (%reactor-type-symbol-name (reactor-kind (ensure-reactor reactor "VLR-TYPE")))))

(defun builtin-vlr-types ()
  "The 19 reactor type symbols, in the order of the dialect's product
(*VLR-TYPES-ORDER*; AutoCAD's for the non-vendor dialects)."
  (mapcar (lambda (kind) (intern-autolisp-symbol (%reactor-type-symbol-name kind))) (%reactor-kinds)))

(defun builtin-vlr-trace-reaction (&rest arguments)
  "A callback that writes to the trace window of the Visual LISP editor; there is none here."
  (declare (ignore arguments))
  nil)

;;; Persistence --------------------------------------------------

(defun builtin-vlr-pers (reactor)
  (setf (reactor-persistent-p (ensure-reactor reactor "VLR-PERS")) t
        (gethash (reactor-id reactor)
                 (document-namespace-persistent-reactor-index
                  (or (reactor-document reactor) (current-document-or-error "VLR-PERS"))))
        (or (gethash (reactor-id reactor)
                     (document-namespace-persistent-reactor-index
                      (or (reactor-document reactor) (current-document-or-error "VLR-PERS"))))
            (cons (clautolisp.autolisp-runtime:next-reactor-number) reactor)))
  reactor)

(defun builtin-vlr-pers-release (reactor)
  "REACTOR is persistent no more; nil when it was not."
  (when (reactor-persistent-p (ensure-reactor reactor "VLR-PERS-RELEASE"))
    (let ((document (reactor-document reactor)))
      (when document
        (remhash (reactor-id reactor) (document-namespace-persistent-reactor-index document))))
    (setf (reactor-persistent-p reactor) nil)
    reactor))

(defun builtin-vlr-pers-list (&optional reactor)
  "The persistent reactors, the latest first. BricsCAD leaves out those that are removed, and lists only REACTOR when it is given."
  (when reactor
    (ensure-reactor reactor "VLR-PERS-LIST")
    (%reactor-divergence "VLR-PERS-LIST" "a reactor" "all persistent ones" "that one, when it is persistent"))
  (if (and reactor (%bricscad-product-p))
      (and (reactor-persistent-p reactor) (list reactor))
      (let ((all (mapcar #'cdr
                         (sort (loop for entry being the hash-values
                                       of (document-namespace-persistent-reactor-index (current-document-or-error "VLR-PERS-LIST"))
                                     collect entry)
                               #'> :key #'car))))
        (when (notevery #'reactor-active-p all)
          (%reactor-divergence "VLR-PERS-LIST" "a persistent reactor that is removed" "it is listed" "it is not"))
        (if (%bricscad-product-p) (remove-if-not #'reactor-active-p all) all))))

(defun builtin-vlr-pers-p (reactor)
  "REACTOR itself when it is persistent."
  (and (reactor-persistent-p (ensure-reactor reactor "VLR-PERS-P")) reactor))

(defun builtin-vlr-pers-dictname ()
  ;; the entry of the dictionary of the drawing that keeps the reactors
  ;; (probe-functions-seldom-used.lsp, 2026-12-29)
  (%divergence "host-answer" "VLR-PERS-DICTNAME" "nothing" "\"VL-REACTORS\"" "\"_LSP_PERSISTENT_REACTORS_\"")
  (make-autolisp-string (if (%bricscad-product-p) "_LSP_PERSISTENT_REACTORS_" "VL-REACTORS")))

;;; --- Phase 15a: DCL (Dialog Control Language) builtins -----------
;;;
;;; Thin wrappers around the autolisp-dcl runtime. The renderer is
;;; pluggable: by default the Phase-15a terminal renderer is
;;; installed at startup; future GUI backends (Phase 15b+) install
;;; their own via dcl-runtime install-default-renderer.

;;; What the functions answer inside a dialog: probe-dialogs.lsp, AutoCAD 2022 and BricsCAD V25, 2027-01-02.

(setf *dcl-bricscad-p* (lambda () (ignore-errors (%bricscad-product-p))))

(defun builtin-load-dialog (path)
  ;; (load_dialog "acad") loads acad.dcl: the extension is assumed when
  ;; omitted -- documented, and measured on AutoCAD 2022 ((load_dialog
  ;; "acad") -> 1) and BricsCAD V25 / V26 ((load_dialog "image") -> 1).
  ;; It used to try the LOAD extensions (.vlx .fas .lsp) instead
  ;; (load-dialog-default-dcl-extension). AutoCAD 2022 also refuses
  ;; base.dcl, which only holds the definitions every DCL file includes:
  ;; -1 for it, by name or by path, under the AutoCAD dialects.
  (let* ((value (autolisp-string-value (require-string path "LOAD_DIALOG")))
         (value (if (filename-extension-present-p (normalize-path-string value))
                    value
                    (concatenate 'string value ".dcl")))
         (resolved (resolve-load-pathname value)))
    (cond
      ((null resolved) -1)
      ((and (%autocad-dialect-p)
            (string-equal "base" (pathname-name resolved))
            (string-equal "dcl" (pathname-type resolved)))
       -1)
      (t (or (dcl-runtime-load-dialog (namestring resolved)) -1)))))

(defun builtin-unload-dialog (id)
  (dcl-runtime-unload-dialog (require-int32 id "UNLOAD_DIALOG"))
  nil)

(defun builtin-new-dialog (name id &optional action default-point)
  ;; (new_dialog DIALOG-NAME DCL-ID [DEFAULT-ACTION [DEFAULT-POINT]])
  ;; -> t on success, nil otherwise. The dialog created by this
  ;; call becomes the *active* dialog; subsequent set_tile /
  ;; action_tile / etc. target it implicitly.
  ;; A handle no source is loaded under, or a dialog the source does not
  ;; define, is nil (deferred-error-catalogue-system, cases 473 / 474;
  ;; AutoCAD 2022, BricsCAD V25 / V26 / V27).
  (declare (ignore default-point))
  (let ((handle (require-int32 id "NEW_DIALOG"))
        (dialog-name (autolisp-string-value (require-string name "NEW_DIALOG"))))
    (when (dcl-runtime-source-loaded-p handle dialog-name)
      (let ((dialog-id (dcl-runtime-new-dialog handle dialog-name)))
        (when (and action (not (null action)))
          (dcl-runtime-action-tile dialog-id "" action))
        (autolisp-true)))))

(defun builtin-start-dialog ()
  ;; (start_dialog) — no arguments. Drives the renderer's run-fn
  ;; against the currently-active dialog and returns its terminal
  ;; status integer.
  (cond
    ((null (current-dialog-id)) 1)
    (t (dcl-runtime-start-dialog (current-dialog-id)))))

(defun builtin-done-dialog (&optional status)
  ;; (done_dialog [STATUS]) — close the active dialog. With none, the
  ;; products answer the point (0 0) whatever STATUS is (case 477; AutoCAD
  ;; 2022, BricsCAD V25 / V26 / V27).
  (unless (or (null status) (integerp status))
    (%divergence "host-answer" "DONE_DIALOG" "a status that is no integer" "an error" "it is passed over")
    (unless (%bricscad-product-p) (require-int32 status "DONE_DIALOG")))
  (let ((s (cond
             ((null status) 1)
             ((integerp status) status)
             (t 1)))
        (id (current-dialog-id)))
    (cond
      ;; where the dialog was; there is no screen
      (id (dcl-runtime-done-dialog id s) (list 0 0))
      (t (list 0 0)))))

;;; With no active dialog, every tile function answers nil -- before it
;;; looks at its arguments: (set_tile 1 "y") is nil too -- and so does one
;;; naming a key the dialog has no tile for (deferred-error-catalogue-system,
;;; cases 475-483; AutoCAD 2022, BricsCAD V25 / V26 / V27).

(defun %dialog-tile-key (key operator)
  "The id of the active dialog when it has a tile KEY (a string, checked), or
NIL when no dialog is active or it has no such tile."
  (let ((id (current-dialog-id)))
    (when id
      (let ((k (autolisp-string-value (require-string key operator))))
        (and (dcl-runtime-tile-key-p id k) id)))))

(defun builtin-action-tile (key callback)
  ;; (action_tile KEY CALLBACK-STRING) -> t on success, nil with no dialog
  (when (current-dialog-id)
    (require-string callback "ACTION_TILE")
    (dcl-runtime-action-tile
     (current-dialog-id)
     (autolisp-string-value (require-string key "ACTION_TILE"))
     callback)
    (autolisp-true)))

(defun builtin-set-tile (key value)
  ;; (set_tile KEY VALUE) -> VALUE; nil with no dialog or no tile KEY
  (let ((id (%dialog-tile-key key "SET_TILE")))
    (when id
      (when (realp value)
        (%divergence "host-answer" "SET_TILE" "a number" "an error" "its text"))
      (let* ((name (autolisp-string-value key))
             (taken (dcl-runtime-set-tile
                     id name
                     (if (and (realp value) (%bricscad-product-p))
                         (if (integerp value) (princ-to-string value) (string-right-trim "." (string-right-trim "0" (format nil "~F" value))))
                         (autolisp-string-value (require-string value "SET_TILE"))))))
        ;; for a radio cluster AutoCAD gives nil when it has no such button; BricsCAD gives nil for what is only pressed
        (case (dcl-runtime-tile-type id name)
          ((:radio-row :radio-column :boxed-radio-row :boxed-radio-column) (and (or taken (%bricscad-product-p)) value))
          ((:button :image-button) (and (not (%bricscad-product-p)) value))
          (t value))))))

(defun builtin-get-tile (key)
  ;; (get_tile KEY) -> string; nil with no dialog or no tile KEY
  (when (null key)
    (%divergence "host-answer" "GET_TILE" "nil" "an error" "nil")
    (unless (%bricscad-product-p) (require-string key "GET_TILE")))
  (let ((id (%dialog-tile-key key "GET_TILE")))
    (when id
      (let ((value (dcl-runtime-get-tile id (autolisp-string-value key))))
        (and value (make-autolisp-string value))))))

(defun builtin-get-attr (key attribute)
  ;; (get_attr KEY ATTRIBUTE) -> the DCL attribute's text as the source
  ;; gives it, "" when there is no dialog, no tile KEY or no such attribute
  ;; (case 484; BricsCAD V25 / V27 inside a dialog).
  (let ((id (current-dialog-id)))
    (make-autolisp-string
     (or (and id
              (dcl-runtime-tile-attribute-text
               id
               (autolisp-string-value (require-string key "GET_ATTR"))
               (autolisp-string-value (require-string attribute "GET_ATTR"))))
         ""))))

(defun builtin-mode-tile (key mode)
  ;; (mode_tile KEY MODE) -> nil
  (when (current-dialog-id)
    (dcl-runtime-mode-tile
     (current-dialog-id)
     (autolisp-string-value (require-string key "MODE_TILE"))
     (require-int32 (%truncated-index mode "MODE_TILE") "MODE_TILE")))
  nil)

(defun builtin-client-data-tile (key &optional (value nil value-p))
  ;; (client_data_tile KEY [VALUE])
  ;; nil with no dialog (BricsCAD V25 / V27); with one AutoCAD gives the text, BricsCAD nil
  (let ((id (current-dialog-id)))
    (when id
      (let ((k (autolisp-string-value (require-string key "CLIENT_DATA_TILE"))))
        (cond
          ((not value-p) (dcl-runtime-client-data id k))
          (t (require-string value "CLIENT_DATA_TILE")
             (when (%dialog-tile-key key "CLIENT_DATA_TILE")
               (dcl-runtime-set-client-data id k value)
               (if (%bricscad-product-p) nil value))))))))

(defun builtin-dimx-tile (key)
  ;; (dimx_tile KEY) -> integer width. Headless: fixed value; 0 with no
  ;; dialog (BricsCAD V25 / V27).
  (if (%dialog-tile-key key "DIMX_TILE") 100 0))

(defun builtin-dimy-tile (key)
  (if (%dialog-tile-key key "DIMY_TILE") 20 0))

(defun builtin-start-image (key)
  ;; (start_image KEY) — open an image-paint batch on KEY.
  ;; nil with no dialog (BricsCAD V25 / V27)
  (when (current-dialog-id)
    (let* ((k (autolisp-string-value (require-string key "START_IMAGE")))
           (drawn (member (dcl-runtime-tile-type (current-dialog-id) k) '(:image :image-button))))
      (unless drawn
        (%divergence "host-answer" "START_IMAGE" "a tile that is no image" "its key" "nil"))
      (when drawn (dcl-runtime-start-image k))
      (and (or drawn (not (%bricscad-product-p))) (make-autolisp-string k)))))

(defun %drawn-in-dialog (colour result)
  "What FILL_IMAGE and VECTOR_IMAGE give: on AutoCAD the COLOUR also without an image, in a dialog."
  (or result (and (current-dialog-id) (not (%bricscad-product-p)) colour)))

(defun builtin-end-image ()
  (dcl-runtime-end-image)
  nil)

(defun builtin-fill-image (x y width height colour)
  (let ((xi (require-int32 x "FILL_IMAGE"))
        (yi (require-int32 y "FILL_IMAGE"))
        (wi (require-int32 width "FILL_IMAGE"))
        (hi (require-int32 height "FILL_IMAGE"))
        (ci (require-int32 colour "FILL_IMAGE")))
    (%drawn-in-dialog ci (dcl-runtime-image-fill xi yi wi hi ci))))

(defun builtin-vector-image (x1 y1 x2 y2 colour)
  (let ((x1i (require-int32 x1 "VECTOR_IMAGE"))
        (y1i (require-int32 y1 "VECTOR_IMAGE"))
        (x2i (require-int32 x2 "VECTOR_IMAGE"))
        (y2i (require-int32 y2 "VECTOR_IMAGE"))
        (ci  (require-int32 colour "VECTOR_IMAGE")))
    (%drawn-in-dialog ci (dcl-runtime-image-vector x1i y1i x2i y2i ci))))

(defun %slide-path (text)
  "TEXT, a slide file or \"library(slide)\", with the path of the file when it is
on the support path: the renderer may have another current directory. The default
types are .sld and .slb."
  (let* ((open (and (string/= text "")
                    (char= #\) (char text (1- (length text))))
                    (position #\( text :from-end t)))
         (name (subseq text 0 open))
         (file (and (string/= name "")
                    (resolve-load-pathname
                     (if (filename-extension-present-p name)
                         name
                         (concatenate 'string name (if open ".slb" ".sld")))))))
    (cond (file (concatenate 'string (uiop:native-namestring (truename file))
                             (if open (subseq text open) "")))
          ;; a file whose own name ends so
          (open (let ((file (resolve-load-pathname text)))
                  (if file (uiop:native-namestring (truename file)) text)))
          (t text))))

(defun builtin-slide-image (x y width height path)
  (let ((xi (require-int32 x "SLIDE_IMAGE"))
        (yi (require-int32 y "SLIDE_IMAGE"))
        (wi (require-int32 width "SLIDE_IMAGE"))
        (hi (require-int32 height "SLIDE_IMAGE"))
        (p (autolisp-string-value (require-string path "SLIDE_IMAGE"))))
    (dcl-runtime-image-slide xi yi wi hi (%slide-path p))
    (if (and (current-dialog-id) (not (%bricscad-product-p))) path nil)))

(defun builtin-start-list (key &optional (operation 3) (index 0))
  ;; (start_list KEY [OPERATION [INDEX]])
  ;; OPERATION: 1 = change one item at INDEX; 2 = append;
  ;; 3 = clear and replace (default).
  ;; nil with no dialog or no tile KEY (case 479)
  (let ((k (and (%dialog-tile-key key "START_LIST") (autolisp-string-value key)))
        (op (cond ((null operation) 3)
                  ((integerp operation) operation)
                  (t (require-int32 operation "START_LIST"))))
        (idx (cond ((null index) 0)
                   ((integerp index) index)
                   (t (require-int32 index "START_LIST")))))
    (when (and k (not (<= 1 op 3)))
      (clautolisp.autolisp-runtime:report-vendor-crash "START_LIST" (format nil "the operation ~D" op) :autocad "AutoCAD stops"))
    (when k
      (let ((list-p (member (dcl-runtime-tile-type (current-dialog-id) k) '(:popup-list :list-box))))
        (unless list-p (%divergence "host-answer" "START_LIST" "a tile that is no list" "its key" "nil"))
        (when (or list-p (not (%bricscad-product-p)))
          (dcl-runtime-start-list k op idx)
          (make-autolisp-string k))))))

(defun builtin-add-list (text)
  ;; (add_list STRING) -> STRING; nil outside a start_list ... end_list
  ;; batch (case 480)
  (unless (or (typep text 'autolisp-string) (current-dialog-id))
    (%divergence "host-answer" "ADD_LIST" "what is no string" "an error" "nil")
    (when (%bricscad-product-p) (return-from builtin-add-list nil)))
  (let ((s (autolisp-string-value (require-string text "ADD_LIST"))))
    (when (dcl-runtime-list-operation-p)
      (dcl-runtime-add-list s)
      (make-autolisp-string s))))

(defun builtin-end-list ()
  (dcl-runtime-end-list)
  nil)

(defun builtin-term-dialog ()
  ;; Real AutoLISP's term_dialog tears down all active dialogs and
  ;; never errors when there are none. We mark every active dialog
  ;; finished with status 0 (cancel) and let the renderer's run-fn
  ;; close them out.
  (let ((active (symbol-value
                 (find-symbol "*ACTIVE-DIALOGS*"
                              :clautolisp.autolisp-dcl))))
    (when active
      (loop for id being the hash-keys of active
            do (handler-case (dcl-runtime-done-dialog id 0)
                 (error () nil)))))
  nil)

;;; --- M2: Core / Misc native (missing-functions.issue) -------------
;;;
;;; OS / process / filesystem, version / inspection, geometry / math,
;;; CLI no-ops, and *error*-mode helpers. Landed under
;;; missing-functions-plan.md M2; each function is documented in the
;;; AutoLISP Spec under its Function Entry. The CLI no-op group
;;; (GRAPHSCR / TEXTSCR / TEXTPAGE / REDRAW / SETVIEW / TABLET /
;;; MENUCMD / MENUGROUP / SHOWHTMLMODALWINDOW) ships as documented
;;; nil-returning stubs — there's no graphics surface in a headless
;;; engine, but the names must be callable for portable user code
;;; that probes `boundp' or wraps the call in `vl-catch-all-apply'.

(defparameter *autolisp-error-mode-stack* nil
  "Push-down stack of *error* protocol frames, populated by
*PUSH-ERROR-USING-COMMAND* / *PUSH-ERROR-USING-STACK* and
drained by *POP-ERROR-MODE*. Each frame is a keyword keyword:
:COMMAND or :STACK, used by host error-handlers to decide how
to format the *error* output. Sticky across calls — bounded only
by stack discipline in user code, not by session lifetime.")

(defvar *clautolisp-startup-directory*
  (or (ignore-errors (namestring (uiop:getcwd))) "")
  "Directory clautolisp was invoked from, captured the first time
this defvar is evaluated (i.e. at image build / install-core-
builtins, whichever comes first). VL-GETSTARTUPDIR returns this
string; once captured it doesn't track later `chdir' calls. A
defvar so the value survives multiple test-image reloads.")

;;; ---- OS / process / filesystem ----

(defun %windows-environment (name)
  "What Windows has under NAME, for a dialect of Windows on another system: names are the same in either case there, and there is a folder for
temporary files."
  (when (and (plusp (length name)) (%dialect-windows-p (current-evaluation-dialect)))
    (flet ((is (&rest names) (member name names :test #'string-equal))
           (folder (path) (string-right-trim "/" (uiop:native-namestring path))))
      (or (uiop:getenv (string-upcase name))
          (cond ((is "TEMP" "TMP") (folder (uiop:temporary-directory)))
                ((is "USERPROFILE") (folder (user-homedir-pathname)))
                ((is "OS") "Windows_NT"))))))

(defun builtin-getenv (name)
  ;; (getenv "VAR") -> string-or-nil. Reads the process environment
  ;; via uiop:getenv. Per the AutoLISP Spec § GETENV Description,
  ;; "Returns nil if the variable is not defined" — undefined is
  ;; the ONLY nil-returning case. A defined-but-empty variable is
  ;; distinct from undefined on POSIX (and a useful signal for
  ;; flag-style env vars like NO_COLOR), so we preserve the
  ;; distinction: uiop:getenv returns nil for unset → we return
  ;; nil; uiop:getenv returns "" for set-to-empty → we return "".
  ;; "ACAD" is the support path, not the process environment: both
  ;; vendors answer (getenv "ACAD") with Preferences.Files.SupportPath
  ;; (measured equal on BricsCAD V26 macOS and V25 Windows).
  (let* ((var (autolisp-string-value (require-string name "GETENV")))
         (value (if (string-equal var "ACAD")
                    (clautolisp.autolisp-runtime:autolisp-support-path-string)
                    (or (uiop:getenv var)
                        (%windows-environment var)))))
    (if value
        (make-autolisp-string value)
        nil)))

(defun %set-environment-variable (name value)
  "Give the variable NAME of this process the string VALUE. On Windows SBCL's own function writes UTF-8 as if it were in
the code page of Windows: a multiplication sign became two characters; and there an empty variable is none."
  #+(and sbcl win32)
  (sb-alien:alien-funcall
   (sb-alien:extern-alien "SetEnvironmentVariableW"
                          (function sb-alien:int (sb-alien:c-string :external-format :utf-16le)
                                    (sb-alien:c-string :external-format :utf-16le)))
   name (if (string= value "") nil value))
  #-(and sbcl win32)
  (setf (uiop:getenv name) value))

(defun builtin-setenv (name value)
  ;; (setenv "VAR" "VALUE") -> "VALUE". Writes the process
  ;; environment. VALUE nil deletes the
  ;; variable on hosts that support it; otherwise sets it to "".
  ;; Returns the new value (or nil if value was nil).
  (let* ((var (autolisp-string-value (require-string name "SETENV")))
         (new (cond ((null value) "")
                    (t (autolisp-string-value (require-string value "SETENV"))))))
    (if (string-equal var "ACAD")
        ;; The support path (see BUILTIN-GETENV).
        (clautolisp.autolisp-runtime:set-autolisp-support-path-string new)
        (%set-environment-variable var new))
    (if value (make-autolisp-string new) nil)))

(defun builtin-getpid ()
  ;; (getpid) -> integer. Process ID of the running clautolisp.
  ;; UIOP doesn't expose a portable getpid for the CURRENT process
  ;; (only process-info-pid for spawned ones), so we go through
  ;; the implementation primitive directly. Returns 0 if the host
  ;; lacks one.
  (or (ignore-errors
        #+sbcl (sb-posix:getpid)
        #+ccl  (ccl::getpid)
        #+ecl  (si:getpid)
        #-(or sbcl ccl ecl) 0)
      0))

(defun builtin-sleep (milliseconds)
  ;; (sleep N) -> T (BricsCAD V25). AutoLISP SLEEP takes milliseconds; CL's
  ;; sleep takes seconds, so we divide. Negative or zero values
  ;; are documented as "return immediately".
  (let ((ms (require-number milliseconds "SLEEP")))
    (when (and (minusp ms) (%bricscad-product-p))
      (signal-builtin-argument-error :invalid-integer-argument "SLEEP" "SLEEP expects a time of 0 or more, got ~A." ms))
    (when (plusp ms)
      (sleep (/ (coerce ms 'double-float) 1000.0d0)))
    (autolisp-true)))

(defun builtin-gc ()
  ;; (gc) -> nil. Forces a garbage collection. SBCL: `sb-ext:gc`.
  ;; Other impls: best-effort via uiop where available.
  (handler-case
      (progn
        #+sbcl (sb-ext:gc :full t)
        #+ccl  (ccl:gc)
        #-(or sbcl ccl) (values))
    (error () nil))
  nil)

(defun %program-launchable-p (program)
  "True iff PROGRAM (the executable token of an argv) can plausibly be
exec'd: an existing regular file when it names a path (has a directory
separator), or a regular file found on $PATH otherwise. Lets STARTAPP /
VLE-STARTAPP return NIL for a missing binary on every host — SBCL's
launch-program signals ENOENT synchronously (so the handler-case yields
nil), but CCL defers the exec failure to the async child and hands back a
live process object, which would otherwise leak a non-nil PID
(ccl-suite-failures.issue)."
  (labels ((regular-file-p (path)
             (let ((tp (ignore-errors (probe-file path))))
               (and tp (not (uiop:directory-pathname-p tp))))))
    (if (or (find #\/ program) (find #\\ program))
        (regular-file-p program)
        (let ((path (uiop:getenv "PATH"))
              (sep (if (uiop:os-windows-p) #\; #\:)))
          (and path
               (some (lambda (dir)
                       (and (plusp (length dir))
                            (regular-file-p
                             (merge-pathnames program
                                              (uiop:ensure-directory-pathname dir)))))
                     (uiop:split-string path :separator (string sep))))))))

(defun builtin-startapp (command &optional file)
  ;; (startapp "cmd" ["file"]) -> integer-or-nil. Launches an
  ;; external program asynchronously. Autodesk returns the process
  ;; ID on success, nil on failure. We use uiop:launch-program
  ;; for the spawn; the program runs detached.
  ;; NIL starts nothing: nil on BricsCAD (catalogue case 488).
  (when (null command)
    (%divergence "nil-argument" "STARTAPP" "nil" "an error" "nil")
    (when (%bricscad-product-p)
      (return-from builtin-startapp nil)))
  (let* ((cmd (autolisp-string-value (require-string command "STARTAPP")))
         (arg (and file
                   (autolisp-string-value (require-string file "STARTAPP"))))
         (argv (if arg (list cmd arg) cmd)))
    ;; Missing binary -> nil on every host (see %PROGRAM-LAUNCHABLE-P).
    (unless (%program-launchable-p cmd)
      (return-from builtin-startapp nil))
    (handler-case
        (let ((proc (uiop:launch-program argv :output nil :error-output nil)))
          (or (ignore-errors (uiop:process-info-pid proc)) 1))
      (error () nil))))

(defun builtin-vl-getcurrentdir ()
  ;; (vl-getcurrentdir) -> string. Current working directory, without a
  ;; separator at the end but for the root.
  (let* ((folder (namestring (uiop:getcwd))) (end (1- (length folder))))
    (make-autolisp-string (if (and (plusp end) (find (char folder end) "/\\") (char/= #\: (char folder (1- end))))
                              (subseq folder 0 end)
                              folder))))

(defun builtin-vl-setcurrentdir (path)
  ;; (vl-setcurrentdir "/some/path") -> T, or nil if the path doesn't exist or chdir
  ;; fails.
  (let ((target (autolisp-string-value (require-string path "VL-SETCURRENTDIR"))))
    (when (string= target "") (return-from builtin-vl-setcurrentdir nil)) ; CCL would take it for the current folder
    (handler-case
        (let ((resolved (uiop:ensure-directory-pathname
                         (uiop:parse-native-namestring target))))
          (unless (uiop:directory-exists-p resolved)
            (return-from builtin-vl-setcurrentdir nil))
          (uiop:chdir resolved)
          (autolisp-true))
      (error () nil))))

(defun builtin-vl-getstartupdir ()
  ;; (vl-getstartupdir) -> string. The cwd at clautolisp's first
  ;; install of core-builtins (image build time, captured by
  ;; *clautolisp-startup-directory* via defvar).
  (make-autolisp-string *clautolisp-startup-directory*))

(defun builtin-vl-rmdir (path)
  ;; (vl-rmdir "/some/path") -> T-or-nil. Removes an EMPTY
  ;; directory; returns nil on failure (path missing, non-empty,
  ;; permission denied). Autodesk does NOT recurse — we match that
  ;; (use rm -rf at the shell for recursive removal).
  (let ((target (autolisp-string-value (require-string path "VL-RMDIR"))))
    (handler-case
        (let ((resolved (uiop:ensure-directory-pathname
                         (uiop:parse-native-namestring target))))
          (cond
            ((not (uiop:directory-exists-p resolved)) nil)
            (t
             (uiop:delete-empty-directory resolved)
             (autolisp-true))))
      (error () nil))))

(defun %refused-file-name-p (name extension-start)
  "Whether AutoCAD's FNSPLITL finds no file name in NAME, the part after the folder."
  (or (eql 0 extension-start) (string= name "") (string= name "..") (find-if (lambda (c) (find c "*?")) name)))

(defun builtin-fnsplitl (filename)
  "The folder with its last separator, the name, and the extension with its dot, of FILENAME: slashes and backslashes both
separate, and the letter of a drive does; nil for an empty name. AutoCAD wants a name, without * and ?, minds no blanks at
the ends, and writes a folder of a drive its own way (probe-split-file-names.lsp, 2026-12-29)."
  (let* ((given (autolisp-string-value (require-string filename "FNSPLITL")))
         (value (if (%bricscad-product-p) given (string-trim " " given)))
         (drive-p (and (<= 2 (length value)) (char= #\: (char value 1))))
         (slash (position-if (lambda (c) (find c "/\\")) value :from-end t))
         (start (cond (slash (1+ slash)) (drive-p 2) (t 0)))
         (dot (position #\. value :from-end t :start start))
         (folder (subseq value 0 start)))
    (when (and (string/= value "") (%refused-file-name-p (subseq value start) (and dot (- dot start))))
      (%divergence "file-answer" "FNSPLITL" "a folder, or a name such as \"*.dwg\" or \".dwg\"" "nil" "its parts")
      (unless (%bricscad-product-p) (setf value "")))
    (when (and drive-p slash (eq :autocad (%vendor-product)))
      (setf folder (substitute #\\ #\/ (string-upcase folder :end 1))))
    (unless (string= value "")
      (list (make-autolisp-string folder)
            (make-autolisp-string (subseq value start dot))
            (make-autolisp-string (if dot (subseq value dot) ""))))))

(defun doc-clipboard-read-argv ()
  "Per-OS argv that reads the clipboard to stdout. nil on platforms
without a known reader."
  #+darwin                 '("pbpaste")
  #+linux                  '("xclip" "-selection" "clipboard" "-o")
  ;; Windows: PowerShell ships in-box on Windows 10+ (PowerShell 5.1)
  ;; — `Get-Clipboard -Raw' returns the clipboard as a single string
  ;; instead of an array of lines. -NoProfile / -NonInteractive
  ;; suppress per-user profile load + interactive prompts so the call
  ;; is reproducible.
  #+windows                '("powershell" "-NoProfile" "-NonInteractive"
                             "-Command" "Get-Clipboard -Raw")
  #-(or darwin linux windows) nil)

(defun doc-clipboard-write-argv ()
  "Per-OS argv that reads stdin and writes it to the clipboard. nil
on platforms without a known writer."
  #+darwin                 '("pbcopy")
  #+linux                  '("xclip" "-selection" "clipboard")
  ;; Windows: pipe stdin via `$input | Set-Clipboard' so we don't
  ;; have to quote-escape the text on the command line.
  #+windows                '("powershell" "-NoProfile" "-NonInteractive"
                             "-Command" "$input | Set-Clipboard")
  #-(or darwin linux windows) nil)

(defun strip-trailing-newline (string)
  "PowerShell's Get-Clipboard -Raw appends a final CRLF that doesn't
exist on the clipboard itself. Strip up to one trailing CRLF or LF
so round-trip set→get returns the user's exact text."
  (let* ((end (length string))
         (end (if (and (plusp end) (char= (char string (1- end)) #\Newline))
                  (1- end) end))
         (end (if (and (plusp end) (char= (char string (1- end)) #\Return))
                  (1- end) end)))
    (subseq string 0 end)))

(defun builtin-doc-clipboard (&optional value)
  ;; (dos_clipboard)            -> reads clipboard text, returns string or nil
  ;; (dos_clipboard "new text") -> writes, returns "new text"
  ;; BricsCAD's DOSLib has DOS_CLIPBOARD; its reference names the page
  ;; doc_clipboard, a function that no product has (2026-12-27).
  ;; macOS uses pbpaste / pbcopy. Linux uses xclip (X11 selections —
  ;; not installed on stripped-down headless boxes; falls through to
  ;; nil there). Windows uses PowerShell's Get-Clipboard /
  ;; Set-Clipboard, which ships in-box since Windows 10 (PowerShell
  ;; 5.1) and accepts the same stdin-pipe pattern as the Unix tools.
  ;; The trailing newline PowerShell adds to Get-Clipboard -Raw
  ;; output is stripped so a set→get round-trip returns the user's
  ;; exact text.
  (cond
    ((null value)
     ;; Read mode.
     (let ((argv (doc-clipboard-read-argv)))
       (cond
         ((null argv) nil)
         (t (handler-case
                (let ((output (uiop:run-program argv
                                                :output :string
                                                :ignore-error-status t)))
                  (make-autolisp-string (strip-trailing-newline output)))
              (error () nil))))))
    (t
     ;; Write mode.
     (let ((text (autolisp-string-value
                  (require-string value "DOS_CLIPBOARD")))
           (argv (doc-clipboard-write-argv)))
       (cond
         ((null argv) nil)
         (t (handler-case
                (progn
                  (uiop:run-program argv
                                    :input (make-string-input-stream text)
                                    :output nil :error-output nil)
                  (make-autolisp-string text))
              (error () nil))))))))

;;; ---- Version / inspection ----

(defun read-autolisp-version-string ()
  "Return the *AUTOLISP-VERSION* value as a CL string, falling
back to \"0.0.0\" when the global isn't installed (the bare
autolisp-runtime test image, which doesn't load the CLI's
install-transmit-variables step)."
  (multiple-value-bind (value boundp)
      (lookup-variable (intern-autolisp-symbol "*AUTOLISP-VERSION*"))
    (cond
      ((and boundp (typep value 'autolisp-string))
       (autolisp-string-value value))
      (t "0.0.0"))))

(defun builtin-ver ()
  ;; (ver) -> "clautolisp X.Y.Z". The Autodesk page returns a
  ;; vendor-prefixed string; we follow that convention so user
  ;; banner code can dispatch on substring. The vendor prefix is
  ;; the project name as styled everywhere else (binary name,
  ;; package name, docs) — lower-case, not mixed-case.
  (make-autolisp-string
   (format nil "clautolisp ~A" (read-autolisp-version-string))))

(defun builtin-lisp$version ()
  ;; (lisp$version) -> same string as (ver). Legacy Visual LISP
  ;; alias.
  (builtin-ver))

(defun extract-integers-after (text marker max-count)
  "Find MARKER in TEXT; from its end, collect up to MAX-COUNT
non-negative integers as they appear, stopping at the next
newline. Returns the list (in order); shorter than MAX-COUNT if
fewer integers fit on the marker's line, or nil if MARKER is
absent."
  (let ((start (search marker text)))
    (when start
      (let* ((cursor (+ start (length marker)))
             (eol (or (position #\Newline text :start cursor) (length text)))
             (results '()))
        (loop while (and (< cursor eol) (< (length results) max-count))
              do (let ((digit-pos (position-if #'digit-char-p text
                                               :start cursor :end eol)))
                   (cond
                     ((null digit-pos) (loop-finish))
                     (t (multiple-value-bind (n end)
                            (parse-integer text :start digit-pos
                                                :end eol
                                                :junk-allowed t)
                          (cond
                            ((null n) (loop-finish))
                            (t (push n results)
                               (setf cursor (or end eol))))))))
              finally (return (nreverse results)))))))

#+ccl
(defun ccl-room-mem-triple ()
  "Capture CCL's (room) output and parse out (USED FREE RESERVED),
all in bytes. The `Lisp Heap:' line interleaves byte-counts with
the same number expressed in K-bytes — we keep the byte columns
(positions 0, 2, 4 of the six integers on the line). The
`reserved for heap expansion.' line carries a single MB value as
a float; we round it to bytes. Returns NIL on parse failure (so
the caller can fall back to a placeholder triple)."
  (handler-case
      (let* ((text (with-output-to-string (*standard-output*)
                     (ccl::room)))
             (heap-nums (extract-integers-after text "Lisp Heap:" 6))
             (reserved-marker "reserved for heap expansion")
             (reserved-pos (search reserved-marker text)))
        (cond
          ((null heap-nums) nil)
          ((< (length heap-nums) 5) nil)
          (t
           (let* ((total (nth 0 heap-nums))
                  (free  (nth 2 heap-nums))
                  (used  (nth 4 heap-nums))
                  (reserved-bytes
                    (when reserved-pos
                      (let* ((line-start
                               (or (position #\Newline text :end reserved-pos
                                                            :from-end t)
                                   -1))
                             (line (subseq text (1+ line-start) reserved-pos))
                             (mb (with-input-from-string (in line)
                                   (read in nil nil))))
                        (when (realp mb)
                          (round (* mb 1024 1024)))))))
             (declare (ignore total))
             (list used free (or reserved-bytes 0))))))
    (error () nil)))

(defun mem-statistics ()
  "The heap snapshot (MEM) reports, as (USED FREE RESERVED) in bytes:
  - SBCL: the dynamic space's bytes in use and the rest of its size;
  - CCL: the (room) Lisp Heap row's used / free bytes and the MB reserved
    for heap expansion;
  (0 0 0) when the implementation gives nothing."
  (let ((triple
          #+ccl  (ccl-room-mem-triple)
          #+sbcl (let* ((size (or (ignore-errors (sb-ext:dynamic-space-size)) 0))
                        (used (or (ignore-errors (sb-kernel:dynamic-usage)) 0)))
                   (list used (max 0 (- size used)) 0))
          #-(or sbcl ccl) nil))
    (if (and triple (= 3 (length triple)) (every #'integerp triple))
        triple
        (list 0 0 0))))

(defun builtin-mem ()
  ;; (mem) writes a memory report and returns nil -- Autodesk's reference
  ;; ("Always returns nil. The statistics are written to the command
  ;; line") and BricsCAD V25.2 / V27.1 Windows (sr-probe.lsp section B,
  ;; 2026-12-14: (mem) => nil). The report's content is the
  ;; implementation's: clautolisp's heap, in AutoCAD's "; " comment style.
  ;; It used to return a (used free reserved) triple, which no CAD does.
  (destructuring-bind (used free reserved) (mem-statistics)
    (%write-output-text
     (format nil "~&; clautolisp heap: ~:D bytes used, ~:D free~@[, ~:D reserved~]~%"
             used free (and (plusp reserved) reserved))
     *standard-output* "MEM" nil))
  nil)

(defvar *alloc-segment-size* 256
  "What the last ALLOC gave, 256 at first.")

(defun builtin-alloc (size)
  "(alloc N) -> the size set before, 256 at first, on both products; nothing is
allocated. BricsCAD takes 1 for less than 1, AutoCAD the absolute value; a real is
an integer on BricsCAD only (probe-catalogue-gaps-7.lsp)."
  (let ((size (require-int32 (%truncated-index size "ALLOC") "ALLOC")))
    (when (< size 1)
      (%divergence "host-answer" "ALLOC" "less than 1" "the absolute value" "1"))
    (shiftf *alloc-segment-size*
            (if (%bricscad-product-p) (max 1 size) (abs size)))))

(defun builtin-help (&optional topic command-name flags)
  ;; (help [topic [cmd [flags]]]) -> nil. The CAD opens its help
  ;; viewer; in a headless engine we print a one-liner pointing
  ;; the user at the installed Info / man pages and return nil.
  ;;
  ;;; STUB: prints a one-liner pointer instead of opening the
  ;;;   actual viewer / matching node. See
  ;;;   deferred-stubbed-functions.issue § HELP for the
  ;;;   upgrade ladder (exec info, then topic-aware info, then
  ;;;   embedded WebView).
  (declare (ignore topic command-name flags))
  (format t "~&clautolisp: help is in `info clautolisp' or `man clautolisp'.~%")
  nil)

;;; ---- Geometry / math ----

;;; TRANS: the coordinate systems as frames -- (ORIGIN X-AXIS Y-AXIS Z-AXIS),
;;; each a WCS list of doubles -- measured on BricsCAD V25.2 fr_FR and
;;; V27.1.07 en_US Windows (tt-probe.lsp, 2026-12-15; both identical):
;;;
;;;   - 0 is the WCS; 1 the current UCS (UCSORG UCSXDIR UCSYDIR): under a UCS
;;;     moved to (10 0 0) and turned 90 degrees about Z, (trans '(11 2 3) 0 1)
;;;     is (2.0 -1.0 3.0) and (trans '(1 2 3) 1 0) is (8.0 1.0 3.0);
;;;   - 2 the DCS: the WCS in the plan view of a fresh drawing, whatever the
;;;     UCS ((trans '(1 2 3) 1 2) is (8.0 1.0 3.0) there); 3 the PSDCS, the
;;;     identity from model space;
;;;   - an entity name or a 3D extrusion vector: that ECS, by the arbitrary
;;;     axis algorithm -- (trans '(1 2 3) 0 '(1 0 0)) is (2.0 3.0 1.0), and a
;;;     CIRCLE whose 210 is (1 0 0) gives (3.0 1.0 2.0) from its ECS to 0;
;;;   - DISPLACEMENT-P true: a vector, the origins dropped ((trans '(1 2 3)
;;;     0 1 T) is (2.0 -1.0 3.0) under that UCS);
;;;   - another integer (4) answers NIL; a non-integer code (a string) is a
;;;     bad argument; a 2D point gets Z 0, integer coordinates become reals.
;;;
;;; The DCS off the plan view has its origin at TARGET, Z along VIEWDIR, X and Y
;;; the arbitrary axes of VIEWDIR turned by -VIEWTWIST: measured on AutoCAD 2022
;;; and BricsCAD V27 (probe-marked-questions-2.lsp, 2026-12-25), also with a UCS.
;;; The PSDCS is that display on the sheet, scaled as the viewport is: probe-trans-and-views.lsp and -2.lsp (2026-12-27).

(defun %trans-doubles (v)
  (let ((v (mapcar (lambda (c) (coerce c 'double-float)) v)))
    (if (= 2 (length v)) (append v (list 0d0)) v)))

(defun %trans-host-vector (host name default)
  (let ((value (and host (ignore-errors (host-getvar host name)))))
    (if (and (consp value) (<= 2 (length value) 3) (every #'realp value))
        (%trans-doubles value)
        default)))

(defparameter +trans-world-frame+
  '((0d0 0d0 0d0) (1d0 0d0 0d0) (0d0 1d0 0d0) (0d0 0d0 1d0)))

(defun %trans-normal-frame (normal)
  "The ECS frame whose Z axis is NORMAL (the arbitrary axis algorithm); the
WCS for a zero NORMAL."
  (let ((z (%unit (%trans-doubles normal))))
    (if (null z)
        +trans-world-frame+
        (destructuring-bind (x y) (builtin-vle-vector-getucs z)
          (list '(0d0 0d0 0d0) x y z)))))

(defun %trans-ucs-frame (host)
  (let* ((x (%trans-host-vector host "UCSXDIR" '(1d0 0d0 0d0)))
         (y (%trans-host-vector host "UCSYDIR" '(0d0 1d0 0d0))))
    (list (%trans-host-vector host "UCSORG" '(0d0 0d0 0d0))
          x y (%cross x y))))

(defun %trans-view-frame (target direction twist)
  "The frame of a display that looks at TARGET from DIRECTION with TWIST."
  (destructuring-bind (x y z) (rest (%trans-normal-frame direction))
    (let ((target (%trans-doubles target)) (c (cos twist)) (s (- (sin twist))))
      (if (zerop twist)
          (list target x y z)
          (list target
                (mapcar (lambda (a b) (+ (* c a) (* s b))) x y)
                (mapcar (lambda (a b) (- (* c b) (* s a))) x y)
                z)))))

(defun %trans-dcs-frame (host)
  (%trans-view-frame (%trans-host-vector host "TARGET" '(0d0 0d0 0d0))
                     (%trans-host-vector host "VIEWDIR" '(0d0 0d0 1d0))
                     (let ((twist (and host (ignore-errors (host-getvar host "VIEWTWIST")))))
                       (if (realp twist) (coerce twist 'double-float) 0d0))))

(defun %trans-sheet-frames (host)
  "The frame of the display of the viewport of the sheet, and that of the sheet seen through it, with its scale at the
end; NIL without a viewport."
  (let ((view (and host (host-sheet-view host))))
    (when view
      (destructuring-bind (target direction twist place centre scale) view
        (destructuring-bind (origin x y z) (%trans-view-frame target direction twist)
          (values (list origin x y z)
                  ;; the point of the model that is seen at 0,0 of the sheet
                  (let ((across (- (first place) (/ (first centre) scale))) (up (- (second place) (/ (second centre) scale))))
                    (list (mapcar (lambda (o a b) (+ o (* across a) (* up b))) origin x y) x y z scale))))))))

(defun %trans-frame (designator host operator-name role)
  "The frame of the TRANS space DESIGNATOR, or :UNKNOWN for an integer code
that names no space."
  (when (and (floatp designator) (= designator (ftruncate designator)))
    (%divergence "real-for-integer" operator-name "a real for the number of a coordinate system"
                 "an error" "the real truncated"))
  (cond
    ((and (realp designator) (or (integerp designator)
                                 ;; a real is an error on AutoCAD 2022
                                 (and (not (%autocad-dialect-p))
                                      (< (abs designator) 1d9))))
     (case (truncate designator)
       (0 +trans-world-frame+)
       ;; AutoCAD: the display, see BUILTIN-TRANS for the rest; BricsCAD: the sheet through its viewport
       (3 (cond ((%autocad-dialect-p) (%trans-dcs-frame host))
                ((nth-value 1 (%trans-sheet-frames host)))
                (t +trans-world-frame+)))
       (1 (%trans-ucs-frame host))
       (2 (%trans-dcs-frame host))
       (t :unknown)))
    ((typep designator 'autolisp-ename)
     (let ((data (and host (ignore-errors (host-entget host designator nil)))))
       (when (and (null data) host)
         (%divergence "trans-space" operator-name "an erased entity" "nil" "the point"))
       (if (and (null data) host (%autocad-dialect-p))
           :erased
           (%trans-normal-frame (let ((normal (%group data 210)))
                                  (if (and (consp normal) (every #'realp normal))
                                      normal
                                      '(0 0 1)))))))
    ((and (consp designator) (consp (cdr designator)) (list-length designator)
          (<= 2 (length designator) 3) (every #'realp designator))
     (when (every #'zerop designator)
       (%divergence "trans-space" operator-name "a null vector for a coordinate system"
                    "(0.0 0.0 0.0)" "the point"))
     (if (and (every #'zerop designator) (%autocad-dialect-p))
         ;; AutoCAD's answer for a zero vector is (0 0 0)
         '((0d0 0d0 0d0) (0d0 0d0 0d0) (0d0 0d0 0d0) (0d0 0d0 0d0))
         (%trans-normal-frame designator)))
    (t
     (signal-builtin-argument-error
      (if (eq role :from) :invalid-trans-source :invalid-trans-target)
      operator-name
      "TRANS ~A must be an integer (0=WCS, 1=UCS, 2=DCS, 3=PSDCS), an entity name or an extrusion vector, got ~S."
      (if (eq role :from) "FROM" "TO")
      designator))))

(defun builtin-trans (point from to &optional displacement-p)
  ;; (trans POINT FROM TO [DISPLACEMENT-P]): POINT from the FROM space to the
  ;; TO space -- see the measured contract above.
  (require-proper-list point "TRANS")
  (when (nthcdr 3 point)
    (signal-builtin-argument-error :invalid-point "TRANS" "TRANS expects a 2D or 3D point, got ~S." point))
  (dolist (space (list from to))
    (when (and (typep space 'autolisp-ename) (%undrawn-ename-p space)) (return-from builtin-trans (%refused-undrawn 5))))
  (let* ((host (ignore-errors (current-evaluation-host)))
         (from-frame (%trans-frame from host "TRANS" :from))
         (to-frame (%trans-frame to host "TRANS" :to))
         (p (list (coerce (require-number (nth 0 point) "TRANS") 'double-float)
                  (coerce (require-number (nth 1 point) "TRANS") 'double-float)
                  (if (>= (length point) 3)
                      (coerce (require-number (nth 2 point) "TRANS") 'double-float)
                      0d0))))
    (when (and (or (eq from-frame :unknown) (eq to-frame :unknown))
               (not (and (eq from-frame :unknown) (not (eql from 4)))))
      (%divergence "trans-space" "TRANS" "the number of no coordinate system" "the point" "nil"))
    ;; The sheet, 3. AutoCAD goes there only from the display and back, through the viewport; for all else 3 is the display
    ;; to go to, and no place to come from; ERRNO is 16 even when it goes through the viewport. BricsCAD goes to it and back from everywhere.
    (when (and (or (eql 3 from) (eql 3 to)) (not (eql from to)))
      (multiple-value-bind (display sheet) (%trans-sheet-frames host)
        (cond ((and (or (eql 2 from) (eql 2 to)) (or (null display) (eql 1 (ignore-errors (host-getvar host "CVPORT")))))
               (%divergence "trans-space" "TRANS" "2 and 3 outside of a viewport of the sheet"
                            "nil in the Model tab, through the viewport on the sheet" "2 is the world on the sheet, 3 in the Model tab"))
              ((or (eql 2 from) (eql 2 to)))
              ((eql 3 from)
               (%divergence "trans-space" "TRANS" "3 to come from, but to 2" "nil" "the point"))
              ((or display (not (equalp +trans-world-frame+ (%trans-dcs-frame host))))
               (%divergence "trans-space" "TRANS" "3 to go to, but from 2" "the point on the display" "the point on the sheet")))
        (when (%autocad-dialect-p)
          (cond ((and display (eql 2 from)) (errno-and-return 16 nil) (setf from-frame display to-frame sheet))
                ((and display (eql 2 to)) (errno-and-return 16 nil) (setf from-frame sheet to-frame display))
                ((or (eql 3 from) (eql 2 from)) (return-from builtin-trans (errno-and-return 16 nil)))))))
    (if (or (keywordp from-frame) (keywordp to-frame))
        ;; An integer that names no space: nil on BricsCAD, the point itself on
        ;; AutoCAD 2022 (catalogue case 276).
        ;; AutoCAD's nil, ERRNO 16, for the space it comes from; nil too for an
        ;; erased entity (probe-catalogue-gaps-7.lsp).
        (cond ((%bricscad-product-p) nil)
              ((or (eq from-frame :erased) (eq to-frame :erased)) nil)
              ;; from 4, one past the known, AutoCAD gives the point too
              ((and (eq from-frame :unknown) (not (eql from 4))) (errno-and-return 16 nil))
              (t p))
        (destructuring-bind (fo fx fy fz &optional (from-scale 1)) from-frame
          (destructuring-bind (to* tx ty tz &optional (to-scale 1)) to-frame
            (let* ((world (loop for o in fo for x in fx for y in fy for z in fz
                                collect (+ (if displacement-p 0d0 o)
                                           (/ (+ (* (first p) x) (* (second p) y) (* (third p) z)) from-scale))))
                   (relative (if displacement-p
                                 world
                                 (mapcar #'- world to*))))
              (flet ((dot (axis) (+ 0d0 (* to-scale (reduce #'+ (mapcar #'* relative axis))))))
                (list (dot tx) (dot ty) (dot tz)))))))))

(defun builtin-textbox (entity-list)
  ;; (textbox '((1 . "TEXT") (40 . 2.5))) -> ((x0 y0 0) (x1 y1 0)): the ink box
  ;; of the text's glyphs, MEASURED -- the Standard style's metrics, per
  ;; character, from AutoCAD 2022 and BricsCAD (text-metrics.lisp,
  ;; TEXT-INK-BOX), with each vendor's rule for boxes off the baseline and for
  ;; spaces, chosen by the dialect's product. 41 is the width factor. This
  ;; used to be ((0 0 0) (0.6 x height x length, height 0)) for any string.
  (require-proper-list entity-list "TEXTBOX")
  ;; (textbox nil) is an error on AutoCAD 2022 and BricsCAD V25 / V26 (error
  ;; catalogue case 281), not an empty box.
  (when (null entity-list)
    (signal-builtin-argument-error
     :invalid-list-argument
     "TEXTBOX"
     "TEXTBOX expects an entity definition list, got nil."))
  (let ((text (cdr (assoc 1 entity-list))) (type (cdr (assoc 0 entity-list))) (style (cdr (assoc 7 entity-list))))
    (when text (require-string text "TEXTBOX"))
    ;; AutoCAD: nil, ERRNO 36 for the data of another entity, 47 without a text, 28 for a style that is not there
    ;; (probe-point-functions.lsp)
    (flet ((refuse (errno given bricscad)
             (%divergence "only-argument" "TEXTBOX" given "nil" bricscad)
             (when (%autocad-dialect-p) (return-from builtin-textbox (errno-and-return errno nil)))))
      (cond ((and (null text) type) (refuse 36 "the data of an entity without a text" "((0.0 0.0 0.0) (0.0 0.0 0.0))"))
            ;; an empty text with a height has a box
            ((or (null text) (and (string= "" (autolisp-string-value text)) (null (assoc 40 entity-list))))
             (refuse 47 "a list without a text" "((0.0 0.0 0.0) (0.0 0.0 0.0))"))
            ((and (typep style 'autolisp-string)
                  (ignore-errors (host-tblsearch (current-evaluation-host) "STYLE" "Standard"))
                  (not (ignore-errors (host-tblsearch (current-evaluation-host) "STYLE" (autolisp-string-value style)))))
             (refuse 28 "a text style that is not there" "the box in the current style")))))
  (flet ((group (code default)
           (let ((pair (assoc code entity-list)))
             (if (and pair (numberp (cdr pair)))
                 (coerce (cdr pair) 'double-float)
                 default)))
         ;; With no 40 group the height is TEXTSIZE: on BricsCAD V27.1.07
         ;; en_US / V27.1.05 fr_FR (2026-12-13) the box of "a" doubles when
         ;; TEXTSIZE goes from 2.5 to 5.0, and with TEXTSIZE 2.5 it is AutoCAD
         ;; 2022's and BricsCAD V26's value (error catalogue case 282). 1.0
         ;; without a host that answers TEXTSIZE.
         (default-height ()
           (let ((size (ignore-errors (host-getvar (current-evaluation-host) "TEXTSIZE"))))
             (if (and (realp size) (plusp size))
                 (coerce size 'double-float)
                 1.0d0))))
    (let* ((text-pair (assoc 1 entity-list))
           (text (if (and text-pair (typep (cdr text-pair) 'autolisp-string))
                     (autolisp-string-value (cdr text-pair))
                     ""))
           (dialect (ignore-errors (current-evaluation-dialect)))
           (bricscad (and dialect
                          (eq :bricscad (clautolisp.autolisp-reader:autolisp-dialect-product
                                         dialect)))))
      (multiple-value-bind (x0 y0 x1 y1)
          (clautolisp.autolisp-runtime:text-ink-box
           text (let ((height (group 40 0d0))) (if (plusp height) height (default-height))) :width-factor (group 41 1.0d0)
                                           :oblique (group 51 0d0) :bricscad bricscad
                                           :ignore-leading-spaces (not bricscad))
        ;; Justification (72 / 73), rotation (50) and the insertion point
        ;; (10 / 11) leave the box alone.
        (list (list x0 y0 0.0d0)
              (list x1 y1 0.0d0))))))

(defparameter *vle-vector-tolerance* 1.0d-10
  "Tolerance used by VLE-VECTOR-* equality / parallelism /
codirectionality predicates, read and set by VLE-VECTOR-GETTOLERANCE and
VLE-VECTOR-SETTOLERANCE. The variable vle_g_vecTol of BricsCAD holds the
preset and has no effect on them (V25 and V27, probe-documented-variables.lsp).")

(defparameter *vle-vector-equality* 1.0d-12
  "The distance up to which two vectors are equal for VLE-VECTOR-ISEQUAL, -ISCODIRECTIONAL and the axes, which
VLE-VECTOR-SETTOLERANCE sets too (BricsCAD V25, probe-vle-vector-tolerance.lsp, 2026-12-29).")

;;; ---- CLI no-ops (no graphics surface in a headless engine) ----
;;;
;;; All of the following ship as documented no-ops so portable user
;;; code that calls or boundp-checks them keeps running. Upgrade
;;; paths (lynx/w3m for SHOWHTMLMODALWINDOW, TUI for MENUCMD, etc.)
;;; are catalogued in `issues/open/deferred-stubbed-functions.issue'.

;;; STUB: graphics-screen toggle. See deferred-stubbed-functions.issue § Graphics-screen no-ops.
(defun builtin-graphscr ()         nil)
;;; STUB: text-screen toggle. See deferred-stubbed-functions.issue § Graphics-screen no-ops.
(defun builtin-textscr  ()         nil)
;;; STUB: text-page alias. See deferred-stubbed-functions.issue § Graphics-screen no-ops.
(defun builtin-textpage ()         nil)
;;; STUB: redraw display. See deferred-stubbed-functions.issue § Graphics-screen no-ops.
(defun builtin-redraw   (&optional (ename nil ename-p) (mode nil mode-p))
  "(redraw [ename [mode]]): nil, nothing being drawn. The arguments are those that the products take (probe-point-functions.lsp)."
  (when ename-p (require-ename ename "REDRAW"))
  (when mode-p (require-int32 (%truncated-index mode "REDRAW") "REDRAW"))
  (cond ((and ename-p (%undrawn-ename-p ename))
         (%divergence "selection-filter" "REDRAW" "the name of something that is not drawn" "nil" "an error")
         (if (%bricscad-product-p)
             (signal-builtin-argument-error :invalid-ename "REDRAW" "REDRAW: ~S is not drawn." ename)
             (%refused-undrawn 5)))
        (t nil)))
;;; (setview view [vport]) -- probe-viewports (AutoCAD 2022, BricsCAD V25/V26):
;;; returns VIEW (a TBLSEARCH "VIEW" list) when VPORT is absent or names an
;;; existing viewport, nil for a viewport that does not exist; a nil VIEW is
;;; a bad-argument error under AutoCAD ("type d'argument incorrect: lresbp
;;; nil") and plain nil under BricsCAD. Headless: no display to change.
(defun builtin-setview (view &optional (vport nil vport-p))
  ;; probe-unmeasured-functions.lsp, 2027-01-01: the viewport 0 is the current one
  (when (floatp vport)
    (%divergence "real-for-integer" "SETVIEW" "a real for the viewport" "an error" "its integer part")
    (unless (%bricscad-product-p) (require-int32 vport "SETVIEW"))
    (setf vport (truncate vport)))
  (when (and vport-p (null vport) (consp view))
    (%divergence "nil-argument" "SETVIEW" "nil for the viewport" "the current one" "an error"))
  (when (and vport-p (consp view) (if (null vport) (%bricscad-product-p) (not (integerp vport))))
    (signal-builtin-argument-error :invalid-integer-argument "SETVIEW" "SETVIEW expects the number of a viewport, got ~S." vport))
  (when (eql vport 0) (setf vport nil))
  (when (and (consp view) (every #'consp view) (not (and (assoc 2 view) (assoc 10 view))))
    (%divergence "host-answer" "SETVIEW" "a list that is no view" "the list" "nil")
    (when (%bricscad-product-p) (return-from builtin-setview nil)))
  (cond
    ((not (consp view))
     (%divergence "nil-argument" "SETVIEW" "no view" "an error" "nil")
     (if (eq :bricscad (ignore-errors
                        (clautolisp.autolisp-reader:autolisp-dialect-product
                         (current-evaluation-dialect))))
         nil
         (signal-builtin-argument-error
          :bad-argument "SETVIEW" "Expected a view list, got ~S." view)))
    ((and vport
          (not (member vport (clautolisp.autolisp-host:host-viewports (current-evaluation-host))
                       :key #'first :test #'eql)))
     nil)
    (t view)))
;;; STUB: tablet configuration. See deferred-stubbed-functions.issue § TABLET.
;;;
;;; Documented to set ERRNO on failure. Code 68 = "Digitizer is
;;; not a tablet" is the conservative default for any host that
;;; doesn't have a physical digitiser bound. The stubbed nil
;;; return is therefore accompanied by ERRNO=68.
(defun builtin-tablet (code &rest more)
  "(tablet 0), (tablet 1 ROW1 ROW2 ROW3 DIRECTION) without a tablet: nil. BricsCAD V25 gives four points of zeros for an
integer other than 1, and nil for what is none; AutoCAD 2022 refuses anything else (probe-unmeasured-functions.lsp, 2027-01-01)."
  (let ((known (or (and (eql code 0) (null more)) (and (eql code 1) (= 4 (length more))))))
    (unless (and known (eql code 1))
      (%divergence "host-answer" "TABLET" (if known "0, without a tablet" "other arguments than its own")
                   (if known "nil" "an error") "four points of zeros, or nil"))
    (cond ((and (%bricscad-product-p) (integerp code) (/= code 1)) (loop repeat 4 collect (list 0.0d0 0.0d0 0.0d0)))
          ((or known (%bricscad-product-p)) (errno-and-return 68 nil))
          (t (signal-builtin-argument-error :invalid-integer-argument "TABLET"
                                            "TABLET expects 0, or 1 with four points, got ~S." (cons code more))))))
;;; STUB: menu-command accessor. See deferred-stubbed-functions.issue § Menu system stubs.
(defun builtin-menucmd (&optional (request nil request-p))
  ;; (menucmd "M=<DIESEL>") evaluates the DIESEL expression and returns its
  ;; result (diesel.lisp) -- the way AutoLISP programs read EDTIME dates. The
  ;; other menu areas (P, B, A, T, I, G) have no menus to act on: nil, on both
  ;; products too (probe-catalogue-gaps-7.lsp). system-variables.issue.
  ;; An argument that is no string is an error on both (case 496).
  (when request-p
    (require-string request "MENUCMD"))
  (let ((text (and (typep request 'autolisp-string) (autolisp-string-value request))))
    (if (and text (>= (length text) 2) (string-equal "M=" text :end2 2))
        ;; nil for an unclosed $( -- AutoCAD's answer, measured
        (let ((result (diesel-evaluate (subseq text 2))))
          (and result (make-autolisp-string result)))
        (if request-p nil (make-autolisp-string "")))))
;;; STUB: menu-group query. See deferred-stubbed-functions.issue § Menu system stubs.
(defun builtin-menugroup (name)
  "The NAME of a loaded group of menus, or nil. AutoCAD's own group is there under its dialects."
  (require-string name "MENUGROUP")
  (when (string-equal "ACAD" (autolisp-string-value name))
    (%divergence "host-answer" "MENUGROUP" "\"ACAD\"" "the name" "nil")
    (unless (%bricscad-product-p) name)))
;;; STUB: HTML modal dialog. See deferred-stubbed-functions.issue § SHOWHTMLMODALWINDOW.
(defun builtin-showhtmlmodalwindow (&rest _)
  (declare (ignore _))
  nil)

;;; ---- *error* mode helpers ----

(defun builtin-push-error-using-command ()
  ;; (*push-error-using-command*) -> T. Pushes a :COMMAND frame
  ;; onto *autolisp-error-mode-stack*; host *error* handlers can
  ;; consult the top of the stack to format diagnostics using
  ;; (command) output instead of stack traces.
  (push :command *autolisp-error-mode-stack*)
  (autolisp-true))

(defun builtin-push-error-using-stack ()
  ;; (*push-error-using-stack*) -> T. Pushes a :STACK frame —
  ;; the host's *error* should emit a call stack on diagnostic.
  (push :stack *autolisp-error-mode-stack*)
  (autolisp-true))

(defun builtin-pop-error-mode ()
  ;; (*pop-error-mode*) -> T. With nothing pushed an error on AutoCAD
  ;; 2022, T on BricsCAD V25 (probe-unmeasured-functions.lsp, 2027-01-01).
  ;; Pairs with the two *push- variants above.
  (unless *autolisp-error-mode-stack*
    (%divergence "host-answer" "*POP-ERROR-MODE*" "no mode that was pushed" "an error" "T")
    (unless (%bricscad-product-p)
      (signal-builtin-argument-error :invalid-call "*POP-ERROR-MODE*" "*POP-ERROR-MODE*: no mode was pushed.")))
  (pop *autolisp-error-mode-stack*)
  (autolisp-true))

;;; --- end M2 -------------------------------------------------------

;;; --- M3a: VLE-* list/predicate/number helpers ---------------------
;;;
;;; Bricsys' Visual LISP Extensions library — name-prefix VLE-*.
;;; Almost all entries here have a matching Function Entry in
;;; autolisp-spec/documentation/autolisp-visual-lisp-specification-draft.org
;;; (BricsCAD V26 DevRef catalogue page is the upstream). Two
;;; classes of entry:
;;;
;;;   - "BricsCAD VLE Library Function" — full spec with
;;;     description / examples / return values. Reliable.
;;;
;;;   - "BricsCAD Extension Function" — terser one-liner of the
;;;     form "Optimised idiom for ..." with vendor-defined return
;;;     values. We follow the optimisation hint (e.g. VLE-CDRASSOC
;;;     == (cdr (assoc key alist))) and add SPEC-UNCERTAIN markers
;;;     where the exact return shape isn't pinned down.

;;; ---- Nth shortcuts (VLE-NTH0..NTH9, PUT-NTH, SUBST-NTH, REMOVE-NTH)

(defun %vle-elements (list operator)
  "The elements of LIST for the VLE- function OPERATOR, and as a second value the end of a dotted list, which BricsCAD V25
passes over in all of them (probe-vle-lists.lsp, 2026-12-29). An atom is an error."
  (unless (listp list) (require-proper-list list operator))
  (let ((last (last list)))
    (if (cdr last) (values (append (butlast list) (list (car last))) (cdr last)) list)))

(defun require-vle-list (lst operator-name)
  "Signal BricsCAD's VLE argument error unless LST is a non-empty list.
;;; Vendor: BricsCAD V26 and V25: (vle-nth0 nil) is \"bad argument type <NIL>
;;;   ; expected <LIST> at [vle-nth0]\" (vle-extension-documented-examples,
;;;   measured 2026-12-09); the vle-extension.lsp emulation also stops on NIL."
  (unless (consp lst)
    (signal-builtin-argument-error
     :invalid-proper-list-argument
     (string-upcase operator-name)
     "bad argument type <~A> ; expected <LIST> at [~A]"
     (if (null lst) "NIL" (autolisp-string-value (builtin-vl-prin1-to-string lst)))
     operator-name))
  lst)

(defmacro define-vle-nth-shortcut (n)
  "Emit (defun builtin-vle-nthN (lst) (nth N lst)) so VLE-NTH0
through VLE-NTH9 share a single source spec without 10 hand-
written copies. 0-based index; the element at position N or NIL
if shorter. Past the end of a dotted list: an error after a number, NIL after
a symbol (BricsCAD V25, probe-vle-lists.lsp and probe-unmeasured-functions-2.lsp)."
  `(defun ,(intern (format nil "BUILTIN-VLE-NTH~D" n)) (lst)
     (require-vle-list lst ,(format nil "vle-nth~D" n))
     (multiple-value-bind (elements end) (%vle-elements lst ,(format nil "VLE-NTH~D" n))
       (when (and end (not (typep end 'autolisp-symbol)) (>= ,n (length elements))) (require-proper-list lst ,(format nil "VLE-NTH~D" n)))
       (nth ,n elements))))

(define-vle-nth-shortcut 0)
(define-vle-nth-shortcut 1)
(define-vle-nth-shortcut 2)
(define-vle-nth-shortcut 3)
(define-vle-nth-shortcut 4)
(define-vle-nth-shortcut 5)
(define-vle-nth-shortcut 6)
(define-vle-nth-shortcut 7)
(define-vle-nth-shortcut 8)
(define-vle-nth-shortcut 9)

(defun builtin-vle-put-nth (lst idx val)
  ;; (vle-put-nth lst idx val) — replace item at IDX; pad with NIL
  ;; if IDX > length; return lst unchanged if IDX < 0.
  (let ((i (require-int32 idx "VLE-PUT-NTH")) (whole lst) (lst (%vle-elements lst "VLE-PUT-NTH")))
    (cond
      ((minusp i) whole)
      (t (let ((result (copy-list lst)))
           (cond
             ((< i (length result))
              (setf (nth i result) val)
              result)
             (t
              ;; Pad with NIL up to position i, then append val.
              (append result
                      (make-list (- i (length result)) :initial-element nil)
                      (list val)))))))))

(defun builtin-vle-subst-nth (lst idx val)
  ;; (vle-subst-nth lst idx val) — replace item at IDX. An IDX out of
  ;; range gives LST unchanged, without padding or error, as on BricsCAD
  ;; V25 / V27 (probe-marked-questions.lsp, 2026-12-25).
  (let ((i (require-int32 idx "VLE-SUBST-NTH")) (whole lst) (lst (%vle-elements lst "VLE-SUBST-NTH")))
    (cond
      ((or (minusp i) (>= i (length lst))) whole)
      (t (let ((result (copy-list lst)))
           (setf (nth i result) val)
           result)))))

(defun builtin-vle-remove-nth (idx lst)
  ;; (vle-remove-nth idx lst) — return lst without element at IDX.
  ;; Negative or out-of-range IDX returns lst unchanged.
  (let ((i (require-int32 idx "VLE-REMOVE-NTH")) (elements (%vle-elements lst "VLE-REMOVE-NTH")))
    (cond
      ((or (minusp i) (>= i (length elements))) lst)
      (t (append (subseq elements 0 i) (nthcdr (1+ i) lst))))))

;;; ---- List mutators (REMOVE-ALL, REMOVE-FIRST, REMOVE-LAST, LIST-SPLIT, SUBLIST)

(defun builtin-vle-remove-all (item lst)
  ;; (vle-remove-all item lst) -- LST without the elements equal to ITEM, as
  ;; VL-REMOVE: the end of a dotted list becomes an element when something goes.
  (multiple-value-bind (elements end) (%vle-elements lst "VLE-REMOVE-ALL")
    (let ((kept (remove-if (lambda (e) (autolisp-value= e item)) elements)))
      (cond ((null end) kept)
            ((= (length kept) (length elements)) lst)
            (t (append kept (list end)))))))

(defun builtin-vle-remove-first (item lst)
  ;; (vle-remove-first item lst) -- LST without the first element equal to ITEM.
  (let ((place (position-if (lambda (e) (autolisp-value= e item)) (%vle-elements lst "VLE-REMOVE-FIRST"))))
    (if place (append (ldiff lst (nthcdr place lst)) (nthcdr (1+ place) lst)) lst)))

(defun builtin-vle-remove-last (lst)
  ;; (vle-remove-last lst) — drop the last element (CL BUTLAST).
  ;; Spec wording ("Optimised drop-the-last-element on a list")
  ;; says ELEMENT, not "occurrence of item" — VLE-REMOVE-LAST is
  ;; a 1-arg function, not the symmetric counterpart of
  ;; VLE-REMOVE-FIRST.
  (butlast (%vle-elements lst "VLE-REMOVE-LAST")))

(defun builtin-vle-list-split (lst item)
  ;; (vle-list-split lst item) — split LST at ITEM and return the
  ;; 2-list (head tail), where TAIL starts with ITEM.
  ;;; Vendor: BricsCAD V26 / V25 (vle-extension-documented-examples,
  ;;;   2026-12-09; probe-results/bricscad/macos/20261024T201604Z):
  ;;;   (vle-list-split '(1 2 3 4 5) 3) -> ((1 2) (3 4 5)),
  ;;;   (vle-list-split '(a b c) 'a) -> (nil (A B C)); not present ->
  ;;;   ((a b c) nil). The splitter heads the tail.
  (%vle-elements lst "VLE-LIST-SPLIT")
  (let ((tail (loop for tail on lst when (autolisp-value= (car tail) item) return tail)))
    (cond
      ((null lst) nil)
      ((null tail) (list lst nil))   ; not found
      (t (list (ldiff lst tail) tail)))))

(defun builtin-vle-sublist (lst start-idx nritems)
  ;; (vle-sublist lst startidx nritems) — return NRITEMS items
  ;; from LST starting at STARTIDX (0-based). Clamps to list end.
  ;;; Vendor: BricsCAD V26 / V25 and the vle-extension.lsp documentation
  ;;;   (vle-extension-documented-examples, 2026-12-09): a negative STARTIDX
  ;;;   counts as 0 ((vle-sublist '(1 2 3 4 5 6 7) -5 2) -> (1 2)); a
  ;;;   negative NRITEMS takes every item after STARTIDX
  ;;;   ((vle-sublist '(1 2 3 4 5 6 7) 2 -1) -> (3 4 5 6 7)).
  (let* ((lst (%vle-elements lst "VLE-SUBLIST"))
         (s (max 0 (require-int32 start-idx "VLE-SUBLIST")))
         (n (require-int32 nritems   "VLE-SUBLIST"))
         (len (length lst)))
    (cond
      ((or (>= s len) (zerop n)) nil)
      ((minusp n) (subseq lst s))
      (t (subseq lst s (min (+ s n) len))))))

;;; ---- Set-style list ops (LIST-DIFF, LIST-INTERSECT, LIST-SUBTRACT, LIST-UNION)

(defun autolisp-list-equal (a b)
  "Element-equality test matching VL-MEMBER's EQUAL-ish semantics —
the same predicate the set-style VLE-LIST-* operators apply when
deciding membership."
  (autolisp-value= a b))

(defun builtin-vle-list-diff (lst1 lst2)
  ;; (vle-list-diff lst1 lst2) — SYMMETRIC difference. Spec:
  ;; "all items, which are member of either 'lst1' or 'lst2', but
  ;; not member of both lists."
  (setf lst1 (%vle-elements lst1 "VLE-LIST-DIFF") lst2 (%vle-elements lst2 "VLE-LIST-DIFF"))
  (append (remove-if (lambda (x)
                       (some (lambda (y) (autolisp-list-equal x y)) lst2))
                     lst1)
          (remove-if (lambda (x)
                       (some (lambda (y) (autolisp-list-equal x y)) lst1))
                     lst2)))

(defun builtin-vle-list-intersect (lst1 lst2)
  ;; (vle-list-intersect lst1 lst2) — items in both lists, each once,
  ;; in LST1's order.
  ;;; Vendor: BricsCAD V26 / V25: (vle-list-intersect '(1 1 2 3) '(1 3 3))
  ;;;   -> (1 3) (vle-extension-documented-examples, 2026-12-09).
  (setf lst1 (%vle-elements lst1 "VLE-LIST-INTERSECT") lst2 (%vle-elements lst2 "VLE-LIST-INTERSECT"))
  (let ((result '()))
    (dolist (x lst1 (nreverse result))
      (when (and x                      ; nil is never in both, as on BricsCAD V25
                 (some (lambda (y) (autolisp-list-equal x y)) lst2)
                 (notany (lambda (y) (autolisp-list-equal x y)) result))
        (push x result)))))

(defun builtin-vle-list-subtract (lst1 lst2)
  ;; (vle-list-subtract lst1 lst2) — set difference LST1 - LST2.
  (setf lst1 (%vle-elements lst1 "VLE-LIST-SUBTRACT") lst2 (%vle-elements lst2 "VLE-LIST-SUBTRACT"))
  (remove-if (lambda (x)
               (some (lambda (y) (autolisp-list-equal x y)) lst2))
             lst1))

(defun builtin-vle-list-union (lst1 lst2)
  ;; (vle-list-union lst1 lst2) — merge with duplicates removed.
  (setf lst1 (%vle-elements lst1 "VLE-LIST-UNION") lst2 (%vle-elements lst2 "VLE-LIST-UNION"))
  (let ((result '()))
    (dolist (x (append lst1 lst2))
      (unless (some (lambda (y) (autolisp-list-equal x y)) result)
        (push x result)))
    (nreverse result)))

;;; ---- Assoc family (CADRASSOC, CDRASSOC, SET-CDRASSOC, LIST-MASSOC)

(defun %vle-assoc (key alist operator)
  "The first pair of ALIST whose car is equal to KEY; an atom among the elements before it is an error."
  (dolist (pair (%vle-elements alist operator))
    (unless (listp pair) (require-proper-list pair operator))
    (when (and pair (autolisp-value= (car pair) key)) (return pair))))

(defun %vle-key-of (element)
  "The key of an ELEMENT of a list of pairs where atoms are passed over: an atom has the key nil on BricsCAD V25."
  (if (consp element) (car element) nil))

(defun builtin-vle-cdrassoc (key alist)
  ;; (vle-cdrassoc key alist) — optimised (cdr (assoc key alist)).
  (let ((pair (%vle-assoc key alist "VLE-CDRASSOC")))
    (and pair (cdr pair))))

(defun builtin-vle-cadrassoc (key alist)
  ;; (vle-cadrassoc key alist) — optimised (cadr (assoc key alist)).
  (let ((pair (%vle-assoc key alist "VLE-CADRASSOC")))
    (cond
      ((null pair) nil)
      ((consp (cdr pair)) (cadr pair))
      (t nil))))

(defun builtin-vle-set-cdrassoc (key alist val)
  ;; (vle-set-cdrassoc key lst val) -- VAL as the cdr of every pair whose car
  ;; is KEY, in LST itself; an atom in LST counts as a pair with the key nil.
  (%vle-elements alist "VLE-SET-CDRASSOC")
  (loop for tail on alist
        do (let ((pair (car tail)))
             (cond ((not (autolisp-value= (%vle-key-of pair) key)))
                   ((consp pair) (setf (cdr pair) val))
                   (t (setf (car tail) (cons nil val))))))
  alist)

(defun builtin-vle-list-massoc (key alist)
  ;; (vle-list-massoc key alist) -- the cdr of every pair whose car is KEY.
  ;; An empty list is an error (BricsCAD V25, probe-vle-lists.lsp).
  (require-vle-list alist "vle-list-massoc")
  (loop for pair in (%vle-elements alist "VLE-LIST-MASSOC")
        when (autolisp-value= (%vle-key-of pair) key)
          collect (if (consp pair) (cdr pair) nil)))

;;; ---- Other list helpers (APPEND, MEMBER, SEARCH)

(defun builtin-vle-append (lst item)
  ;; (vle-append lst item) — "replacement for (append lst (list item))".
  ;;; Vendor: BricsCAD V26 / V25: (vle-append '(1 2 3) '(4 5 6)) ->
  ;;;   (1 2 3 (4 5 6)) (vle-extension-documented-examples, 2026-12-09).
  (append (%vle-elements lst "VLE-APPEND") (list item)))

(defun builtin-vle-member (item lst)
  ;; (vle-member item lst) — T when LST contains ITEM, else nil.
  ;;; Vendor: BricsCAD V26 returns the boolean T / nil, not the tail --
  ;;;   measured by probe-vle.lsp 2026-10-24 (probe-results/bricscad/macos/
  ;;;   20261024T201604Z). VLE-* is a BricsCAD extension (AutoCAD has no
  ;;;   vle-member), so clautolisp follows BricsCAD. The tail / index is still
  ;;;   available from VLE-SEARCH. vle-extension-vendor-divergences.issue.
  (if (member item (%vle-elements lst "VLE-MEMBER") :test #'autolisp-value=) (autolisp-true) nil))

(defun builtin-vle-search (item lst &optional (as-idx nil as-idx-p))
  ;; (vle-search item lst asIdx) -- the 0-based index of ITEM in LST when ASIDX
  ;; is T, else the list from ITEM on; nil when ITEM isn't there. BricsCAD V25
  ;; wants the third argument; clautolisp's own dialects do without.
  (when (and (not as-idx-p) (%bricscad-product-p))
    (signal-builtin-argument-error :wrong-number-of-arguments "VLE-SEARCH" "too few arguments: VLE-SEARCH takes 3 arguments"))
  (%vle-elements lst "VLE-SEARCH")
  (loop for tail on lst for index from 0
        when (autolisp-value= (car tail) item)
          return (if (eq as-idx (autolisp-true)) index tail)))

;;; ---- Type predicates (5 native + 4 stub)

(defun autolisp-true ()
  "AutoLISP truth: the interned T symbol. The runtime caches it, so this
is a variable read rather than a hash of the name `T' in the symbol
table -- which it was, on every predicate and every relational operator."
  (autolisp-true-symbol))

(defun builtin-vle-integerp (x)
  (if (typep x '(signed-byte 64)) (autolisp-true) nil))

(defun builtin-vle-realp (x)
  (if (typep x 'double-float) (autolisp-true) nil))

(defun builtin-vle-numberp (x)
  (if (numberp x) (autolisp-true) nil))

(defun builtin-vle-stringp (x)
  (if (typep x 'autolisp-string) (autolisp-true) nil))

(defun builtin-vle-pointp (x)
  ;; A point is a list of 2 or 3 numbers.
  (cond
    ((not (consp x)) nil)
    ((not (member (length x) '(2 3))) nil)
    ((every #'numberp x) (autolisp-true))
    (t nil)))

(defun builtin-vle-enamep (x)
  ;; Stub-style native: clautolisp has an autolisp-ename type but
  ;; the runtime test image doesn't always import it; fall back
  ;; to find-symbol guarded.
  (let ((class (find-symbol "AUTOLISP-ENAME" '#:clautolisp.autolisp-runtime)))
    (if (and class (typep x class))
        (autolisp-true)
        nil)))

;;; T for an object of the type, nil for anything else.
(defun builtin-vle-variantp (x)
  (if (typep x 'autolisp-variant) (autolisp-true) nil))
(defun builtin-vle-safearrayp (x)
  (if (typep x 'autolisp-safearray) (autolisp-true) nil))
(defun builtin-vle-vlaobjectp (x)
  (if (typep x 'autolisp-vla-object) (autolisp-true) nil))

(defun builtin-vle-picksetp (x)
  ;; PICKSET is a real type in autolisp-runtime — promote out of
  ;; the stub group.
  (let ((class (find-symbol "AUTOLISP-PICKSET" '#:clautolisp.autolisp-runtime)))
    (if (and class (typep x class))
        (autolisp-true)
        nil)))

;;; ---- Number conversions (CEILING, FLOOR, ROUND, ROUNDTO, ATOI32, ITOA32, INT64TO32, TAN)

(defun clamp-to-int32 (n)
  "Sign-extending 32-bit truncation matching the VLE-*32 family's
contract: AutoCAD's 32-bit integer wrap."
  (let* ((mask (1- (ash 1 32)))
         (mod  (logand n mask)))
    (if (>= mod (ash 1 31))
        (- mod (ash 1 32))
        mod)))

(defun %vle-integer (rounded operator number)
  "ROUNDED(NUMBER) as an integer of the dialect. Beyond the integers it is the lowest of them, as VLE-FLOOR and VLE-ROUND
answer 1e20 on BricsCAD V25 (VLE-CEILING answers rubbish there)."
  (if (or (%nan-p number) (clautolisp.autolisp-reader:autolisp-infinity-p number))
      (- (ash 1 (1- (%integer-bits))))
      (let ((integer (funcall rounded (require-number number operator))))
        (if (typep integer (list 'signed-byte (%integer-bits))) integer (- (ash 1 (1- (%integer-bits))))))))

(defun builtin-vle-ceiling (x)
  (values (%vle-integer #'ceiling "VLE-CEILING" x)))

(defun builtin-vle-floor (x)
  (values (%vle-integer #'floor "VLE-FLOOR" x)))

(defun round-half-away-from-zero (n)
  "The integer nearest N, ties away from zero (2.5 -> 3, -2.5 -> -3)."
  (if (minusp n)
      (- (floor (+ (- n) 1/2)))
      (floor (+ n 1/2))))

(defun builtin-vle-round (x)
  ;;; Vendor: BricsCAD V26 / V25: (vle-round 2.5) -> 3, (vle-round -2.5) -> -3,
  ;;;   ties away from zero, not CL's ties-to-even
  ;;;   (vle-extension-documented-examples, 2026-12-09).
  (%vle-integer #'round-half-away-from-zero "VLE-ROUND" x))

(defun %vle-truncated (object)
  "OBJECT, a real truncated to the integer, as the VLE- functions of numbers of BricsCAD V25 take it."
  (if (and (typep object 'double-float) (not (%nan-p object)) (< (abs object) 1d18))
      (values (truncate object))
      object))

(defun builtin-vle-roundto (x digits)
  ;; (vle-roundto x digits) — round to DIGITS decimal places, ties away
  ;; from zero as VLE-ROUND. Real DIGITS are truncated, negative ones are 0
  ;; (BricsCAD V25, probe-vle-numbers-and-vectors.lsp).
  (let* ((n (coerce (require-number x "VLE-ROUNDTO") 'double-float))
         (d (max 0 (require-int32 (%vle-truncated digits) "VLE-ROUNDTO")))
         (factor (expt 10.0d0 d)))
    (/ (coerce (round-half-away-from-zero (* n factor)) 'double-float) factor)))

(defun builtin-vle-atoi32 (numstr)
  ;; (vle-atoi32 numstr) — parse string to 32-bit signed int.
  ;; Truncates 64-bit values to 32-bit (matching the BricsCAD
  ;; contract for x64 builds).
  ;;; Vendor: BricsCAD on Windows (V25.2.05, V27.1.05, V27.1.07)
  ;;;   SATURATES instead: (vle-atoi32 "2684354560") and (vle-atoi32
  ;;;   "4294967295") are 2147483647, where V26 macOS and the Bricsys
  ;;;   documentation wrap to -1610612736 (vle-extension-documented-examples,
  ;;;   2026-12-09; probe-int64 on V27, 2026-12-10). Feature :vle-atoi32-wraps.
  (let* ((s (autolisp-string-value (require-string numstr "VLE-ATOI32")))
         (parsed (or (ignore-errors (parse-integer s :junk-allowed t)) 0))
         (dialect (ignore-errors (current-evaluation-dialect))))
    (if (and dialect
             (eq :bricscad (ignore-errors
                            (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))
             (not (clautolisp.autolisp-reader:dialect-feature-for dialect :vle-atoi32-wraps)))
        (max (- (ash 1 31)) (min (1- (ash 1 31)) parsed))
        (clamp-to-int32 parsed))))

(defun %vle-any-integer (object operator)
  "OBJECT, an integer or a real, which is truncated, for a function that reduces it to 32 bits."
  (let ((integer (%vle-truncated object)))
    (if (eq integer object) (require-int32 object operator) integer)))

(defun builtin-vle-itoa32 (intval)
  ;; (vle-itoa32 intval) — render integer in 32-bit form.
  (let ((clamped (clamp-to-int32 (%vle-any-integer intval "VLE-ITOA32"))))
    (make-autolisp-string (format nil "~D" clamped))))

(defun builtin-vle-int64to32 (intval)
  ;; (vle-int64to32 intval) — truncate integer to 32-bit signed.
  (clamp-to-int32 (%vle-any-integer intval "VLE-INT64TO32")))

(defun builtin-vle-tan (x)
  (let ((n (coerce (require-number x "VLE-TAN") 'double-float)))
    (tan n)))

;;; --- end M3a ------------------------------------------------------

;;; --- M3b: VLE-VECTOR-* math ---------------------------------------
;;;
;;; All operators in this sub-batch take 2D or 3D point/vector
;;; lists (lists of 2 or 3 numbers) and return 3D vectors / numbers
;;; / T-or-nil predicates. Z defaults to 0.0d0 when omitted on
;;; input; outputs are always 3D unless the spec explicitly says
;;; otherwise (VLE-VECTOR-TO2D). Tolerance for equality /
;;; parallelism / codirectionality predicates is read from
;;; *vle-vector-tolerance*.

(defun coerce-vec3 (v operator-name)
  "Coerce a 2D or 3D point/vector list to three double-float
multiple values (x y z); Z defaults to 0.0d0 when V is a 2-element
list. Errors out via require-* helpers if V isn't a proper list of
numbers."
  (require-proper-list v operator-name)
  (let* ((len (length v)))
    (unless (member len '(2 3))
      (signal-builtin-argument-error
       :invalid-vector operator-name
       "~A vector must be a list of 2 or 3 numbers, got ~D-element list."
       operator-name len))
    (values (coerce (require-number (nth 0 v) operator-name) 'double-float)
            (coerce (require-number (nth 1 v) operator-name) 'double-float)
            (if (= len 3)
                (coerce (require-number (nth 2 v) operator-name) 'double-float)
                0.0d0))))

(defun vec3-list (x y z) (list x y z))

(defun vec3-dot (ax ay az bx by bz)
  (+ (* ax bx) (* ay by) (* az bz)))

(defun vec3-cross (ax ay az bx by bz)
  (vec3-list (- (* ay bz) (* az by))
             (- (* az bx) (* ax bz))
             (- (* ax by) (* ay bx))))

(defun vec3-length (x y z)
  (sqrt (+ (* x x) (* y y) (* z z))))

(defun vec3-zero-p (x y z &optional (tol *vle-vector-tolerance*))
  (<= (vec3-length x y z) (max 0d0 tol)))

(defun vec3-equal-p (ax ay az bx by bz)
  (vec3-zero-p (- ax bx) (- ay by) (- az bz) *vle-vector-equality*))

(defun vec3-normalize (x y z &optional (tol *vle-vector-tolerance*))
  "Return (values nx ny nz) for the unit vector; (values nil nil nil)
when the input is zero-length under TOL."
  (let ((len (vec3-length x y z)))
    (cond
      ((or (<= len tol) (zerop len)) (values nil nil nil))
      (t (values (/ x len) (/ y len) (/ z len))))))

(defun builtin-vle-vector-get (from to)
  ;; (vle-vector-get from to) -> 3D vector from FROM to TO.
  (multiple-value-bind (fx fy fz) (coerce-vec3 from "VLE-VECTOR-GET")
    (multiple-value-bind (tx ty tz) (coerce-vec3 to "VLE-VECTOR-GET")
      (vec3-list (- tx fx) (- ty fy) (- tz fz)))))

(defun builtin-vle-vector-add (v1 v2)
  (multiple-value-bind (ax ay az) (coerce-vec3 v1 "VLE-VECTOR-ADD")
    (multiple-value-bind (bx by bz) (coerce-vec3 v2 "VLE-VECTOR-ADD")
      (vec3-list (+ ax bx) (+ ay by) (+ az bz)))))

(defun builtin-vle-vector-sub (v1 v2)
  (multiple-value-bind (ax ay az) (coerce-vec3 v1 "VLE-VECTOR-SUB")
    (multiple-value-bind (bx by bz) (coerce-vec3 v2 "VLE-VECTOR-SUB")
      (vec3-list (- ax bx) (- ay by) (- az bz)))))

(defun builtin-vle-vector-negate (v)
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-NEGATE")
    (vec3-list (- x) (- y) (- z))))

(defun builtin-vle-vector-scale (v factor)
  (let ((f (coerce (require-number factor "VLE-VECTOR-SCALE") 'double-float)))
    (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-SCALE")
      (vec3-list (* x f) (* y f) (* z f)))))

(defun builtin-vle-vector-midpoint (p1 p2)
  (multiple-value-bind (ax ay az) (coerce-vec3 p1 "VLE-VECTOR-MIDPOINT")
    (multiple-value-bind (bx by bz) (coerce-vec3 p2 "VLE-VECTOR-MIDPOINT")
      (vec3-list (/ (+ ax bx) 2.0d0)
                 (/ (+ ay by) 2.0d0)
                 (/ (+ az bz) 2.0d0)))))

(defun builtin-vle-vector-normalise (v)
  ;; British spelling per the spec; AutoCAD docs use the same form.
  ;;; Vendor: BricsCAD V26 returns the ZERO VECTOR (0.0 0.0 0.0) for a
  ;;;   zero-length input, not nil -- measured by probe-vle.lsp 2026-10-24
  ;;;   (probe-results/bricscad/macos/20261024T201604Z). VLE-* is a BricsCAD
  ;;;   extension, so clautolisp follows BricsCAD.
  ;;;   vle-extension-vendor-divergences.issue.
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-NORMALISE")
    (multiple-value-bind (nx ny nz) (vec3-normalize x y z)
      ;; a vector within the tolerance is given back as it is
      (if nx (vec3-list nx ny nz) (vec3-list x y z)))))

(defun builtin-vle-vector-dotproduct (v1 v2)
  (multiple-value-bind (ax ay az) (coerce-vec3 v1 "VLE-VECTOR-DOTPRODUCT")
    (multiple-value-bind (bx by bz) (coerce-vec3 v2 "VLE-VECTOR-DOTPRODUCT")
      (vec3-dot ax ay az bx by bz))))

(defun builtin-vle-vector-crossproduct (v1 v2)
  (multiple-value-bind (ax ay az) (coerce-vec3 v1 "VLE-VECTOR-CROSSPRODUCT")
    (multiple-value-bind (bx by bz) (coerce-vec3 v2 "VLE-VECTOR-CROSSPRODUCT")
      (vec3-cross ax ay az bx by bz))))

(defun builtin-vle-vector-angleto (v1 v2)
  ;; Unsigned angle between v1 and v2 (radians, in [0, pi]), 0 for a zero vector.
  (multiple-value-bind (ax ay az) (coerce-vec3 v1 "VLE-VECTOR-ANGLETO")
    (multiple-value-bind (bx by bz) (coerce-vec3 v2 "VLE-VECTOR-ANGLETO")
      (let ((across (apply #'vec3-length (vec3-cross ax ay az bx by bz)))
            (along (vec3-dot ax ay az bx by bz)))
        (if (and (zerop across) (zerop along)) 0d0 (atan across along))))))

(defun builtin-vle-vector-angletoref (v1 v2 normal)
  ;; The angle from v1 to v2 seen against NORMAL, in 0..2pi; the plain
  ;; angle when NORMAL is nil (BricsCAD V25). (cross v1 v2) · normal is
  ;; negative for an angle beyond pi.
  (multiple-value-bind (ax ay az) (coerce-vec3 v1 "VLE-VECTOR-ANGLETOREF")
    (multiple-value-bind (bx by bz) (coerce-vec3 v2 "VLE-VECTOR-ANGLETOREF")
      (multiple-value-bind (nx ny nz) (coerce-vec3 (or normal (list 0 0 0)) "VLE-VECTOR-ANGLETOREF")
        (let* ((unsigned (builtin-vle-vector-angleto v1 v2))
               (cross (vec3-cross ax ay az bx by bz))
               (sign-dot (vec3-dot (nth 0 cross) (nth 1 cross) (nth 2 cross)
                                   nx ny nz)))
          (if (minusp sign-dot) (- (* 2 pi) unsigned) unsigned))))))

(defun builtin-vle-vector-length (v)
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-LENGTH")
    (vec3-length x y z)))

(defun builtin-vle-vector-length2d (v)
  ;; XY-plane projection length.
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-LENGTH2D")
    (declare (ignore z))
    (vec3-length x y 0.0d0)))

(defun builtin-vle-vector-length2dxz (v)
  ;; XZ-plane projection length.
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-LENGTH2DXZ")
    (declare (ignore y))
    (vec3-length x 0.0d0 z)))

(defun builtin-vle-vector-length2dyz (v)
  ;; YZ-plane projection length.
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-LENGTH2DYZ")
    (declare (ignore x))
    (vec3-length 0.0d0 y z)))

(defun builtin-vle-vector-isunitlength (v)
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-ISUNITLENGTH")
    (if (<= (abs (- (vec3-length x y z) 1.0d0)) (max 0d0 *vle-vector-tolerance*))
        (autolisp-true) nil)))

(defun builtin-vle-vector-isequal (v1 v2)
  (multiple-value-bind (ax ay az) (coerce-vec3 v1 "VLE-VECTOR-ISEQUAL")
    (multiple-value-bind (bx by bz) (coerce-vec3 v2 "VLE-VECTOR-ISEQUAL")
      (if (vec3-equal-p ax ay az bx by bz) (autolisp-true) nil))))

(defun builtin-vle-vector-iszerolength (v)
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-ISZEROLENGTH")
    (if (vec3-zero-p x y z) (autolisp-true) nil)))

(defun builtin-vle-vector-isparallel (v1 v2)
  ;; Parallel iff the cross product is within the tolerance; a zero vector is
  ;; parallel to none.
  (multiple-value-bind (ax ay az) (coerce-vec3 v1 "VLE-VECTOR-ISPARALLEL")
    (multiple-value-bind (bx by bz) (coerce-vec3 v2 "VLE-VECTOR-ISPARALLEL")
      (if (and (not (vec3-zero-p ax ay az)) (not (vec3-zero-p bx by bz))
               (apply #'vec3-zero-p (vec3-cross ax ay az bx by bz)))
          (autolisp-true) nil))))

(defun builtin-vle-vector-iscodirectional (v1 v2)
  ;; Whether the normalised vectors are equal: two zero vectors are.
  (if (autolisp-true-p (builtin-vle-vector-isequal (progn (coerce-vec3 v1 "VLE-VECTOR-ISCODIRECTIONAL") (builtin-vle-vector-normalise v1))
                                                   (progn (coerce-vec3 v2 "VLE-VECTOR-ISCODIRECTIONAL") (builtin-vle-vector-normalise v2))))
      (autolisp-true) nil))

(defun builtin-vle-vector-isperpendicular (v1 v2)
  ;; Perpendicular iff dot product is zero.
  (multiple-value-bind (ax ay az) (coerce-vec3 v1 "VLE-VECTOR-ISPERPENDICULAR")
    (multiple-value-bind (bx by bz) (coerce-vec3 v2 "VLE-VECTOR-ISPERPENDICULAR")
      (if (<= (abs (vec3-dot ax ay az bx by bz)) (max 0d0 *vle-vector-tolerance*))
          (autolisp-true) nil))))



(defun builtin-vle-vector-isxaxis (v)
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-ISXAXIS")
    (if (vec3-equal-p x y z 1.0d0 0.0d0 0.0d0) (autolisp-true) nil)))

(defun builtin-vle-vector-isyaxis (v)
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-ISYAXIS")
    (if (vec3-equal-p x y z 0.0d0 1.0d0 0.0d0) (autolisp-true) nil)))

(defun builtin-vle-vector-iszaxis (v)
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-ISZAXIS")
    (if (vec3-equal-p x y z 0.0d0 0.0d0 1.0d0) (autolisp-true) nil)))

(defun builtin-vle-vector-getperpvector (v)
  "V turned by a right angle in the plane XY, normalised; for a vector along Z the X axis, turned with it
(BricsCAD V25, probe-vle-numbers-and-vectors.lsp, probe-vle-vector-tolerance.lsp)."
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-GETPERPVECTOR")
    (if (and (vec3-zero-p x y 0d0) (not (vec3-zero-p 0d0 0d0 z)))
        (vec3-list (float (signum z) 1d0) 0d0 0d0)
        (multiple-value-bind (nx ny) (vec3-normalize x y 0d0 *vle-vector-equality*)
          (if nx (vec3-list (- ny) nx 0d0) (vec3-list (- y) x 0d0))))))

(defun builtin-vle-vector-getucs (normal)
  ;; AutoCAD's "Arbitrary Axis Algorithm" — given a Z-axis (NORMAL),
  ;; return the (X-axis Y-axis) basis pair that defines the
  ;; entity's OCS / UCS. The 1/64 threshold, the orientation at
  ;; +/- world-Z, near-Z, the world axes, a diagonal and a non-unit
  ;; normal all give BricsCAD's basis (probe-getucs.lsp, V25 Windows and
  ;; V26 macOS, 2026-12-10; vle-extension-vendor-divergences). The zero
  ;; normal has no basis: BricsCAD answers two zero vectors.
  (multiple-value-bind (nx ny nz) (coerce-vec3 normal "VLE-VECTOR-GETUCS")
    (multiple-value-bind (unx uny unz) (vec3-normalize nx ny nz)
      (when (null unx)
        (return-from builtin-vle-vector-getucs
          (list (list 0.0d0 0.0d0 0.0d0) (list 0.0d0 0.0d0 0.0d0))))
      (let* ((threshold (/ 1.0d0 64.0d0))
             ;; Reference up: world-Y if normal is near vertical,
             ;; otherwise world-Z.
             (use-world-y-p (and (< (abs unx) threshold)
                                 (< (abs uny) threshold)))
             (ref (if use-world-y-p
                      (list 0.0d0 1.0d0 0.0d0)
                      (list 0.0d0 0.0d0 1.0d0)))
             (ax-cross (vec3-cross (nth 0 ref) (nth 1 ref) (nth 2 ref)
                                    unx uny unz))
             (ax-vec (multiple-value-bind (x y z)
                         (vec3-normalize (nth 0 ax-cross)
                                          (nth 1 ax-cross)
                                          (nth 2 ax-cross))
                       (and x (vec3-list x y z))))
             (ay-cross (and ax-vec
                            (vec3-cross unx uny unz
                                         (nth 0 ax-vec) (nth 1 ax-vec) (nth 2 ax-vec))))
             (ay-vec  (and ay-cross
                           (multiple-value-bind (x y z)
                               (vec3-normalize (nth 0 ay-cross)
                                                (nth 1 ay-cross)
                                                (nth 2 ay-cross))
                             (and x (vec3-list x y z))))))
        (and ax-vec ay-vec (list ax-vec ay-vec))))))

(defun builtin-vle-vector-to2d (v)
  ;; Drop Z; return a 2-element list.
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-TO2D")
    (declare (ignore z))
    (list x y)))

(defun builtin-vle-vector-to3d (v)
  ;; Pad Z to 0.0 if input is 2D; pass through if already 3D.
  (multiple-value-bind (x y z) (coerce-vec3 v "VLE-VECTOR-TO3D")
    (vec3-list x y z)))

(defun builtin-vle-vector-gettolerance ()
  *vle-vector-tolerance*)

(defun builtin-vle-vector-settolerance (tol)
  "Sets the tolerance; T (BricsCAD V25 and V27, probe-documented-variables.lsp)."
  (setf *vle-vector-tolerance* (coerce (require-number tol "VLE-VECTOR-SETTOLERANCE") 'double-float)
        *vle-vector-equality* *vle-vector-tolerance*)
  (autolisp-true))

;;; --- end M3b ------------------------------------------------------

;;; --- M3c: VLE-* string / file / color / misc ----------------------

(defun builtin-vle-string-replace (new-str old-str in-string)
  ;; (vle-string-replace newStr oldStr inString) — replace EVERY
  ;; occurrence of OLD-STR with NEW-STR in IN-STRING, as BricsCAD V25 / V27
  ;; do (probe-marked-questions.lsp, 2026-12-25).
  (let ((needle (autolisp-string-value (require-string old-str "VLE-STRING-REPLACE")))
        (rep    (autolisp-string-value (require-string new-str "VLE-STRING-REPLACE")))
        (hay    (autolisp-string-value (require-string in-string "VLE-STRING-REPLACE"))))
    (cond
      ((zerop (length needle)) (make-autolisp-string hay))
      (t
       (let ((out (make-string-output-stream))
             (cursor 0)
             (nl (length needle)))
         (loop
           (let ((pos (search needle hay :start2 cursor)))
             (cond
               ((null pos)
                (write-string (subseq hay cursor) out)
                (return))
               (t
                (write-string (subseq hay cursor pos) out)
                (write-string rep out)
                (setf cursor (+ pos nl))))))
         (make-autolisp-string (get-output-stream-string out)))))))

(defun builtin-vle-string-split (keys string)
  ;; (vle-string-split keys string) — tokenise STRING on any of
  ;; the characters in KEYS. Empty tokens between consecutive
  ;; delimiters are kept, as on BricsCAD V25 / V27
  ;; (probe-marked-questions.lsp, 2026-12-25).
  (let ((k (autolisp-string-value (require-string keys "VLE-STRING-SPLIT")))
        (s (autolisp-string-value (require-string string "VLE-STRING-SPLIT"))))
    (let ((result '())
          (cursor 0))
      (loop
        for i from cursor below (length s)
        when (find (char s i) k :test #'char=)
          do (push (make-autolisp-string (subseq s cursor i)) result)
             (setf cursor (1+ i)))
      (push (make-autolisp-string (subseq s cursor)) result)
      (nreverse result))))

(defun builtin-vle-file->list (filename comment-char)
  "The lines of the file FILENAME, looked for as FINDFILE does; nil if there is none. Without those that begin with the first
character of the string COMMENT-CHAR; blanks before it count. With \"\" the empty lines are left out. Measured with
BricsCAD V25: probe-lists-of-files-and-settings.lsp, 2026-12-29."
  (require-string filename "VLE-FILE->LIST")
  (when comment-char (require-string comment-char "VLE-FILE->LIST"))
  (let* ((errno (clautolisp.autolisp-runtime:autolisp-errno))
         (found (builtin-findfile filename))
         (file (and found (builtin-open found (make-autolisp-string "r"))))
         (comment (and comment-char (autolisp-string-value comment-char))))
    (flet ((left-out-p (line)
             (and comment
                  (if (or (string= comment "") (string= line ""))
                      (string= comment line)
                      (char= (char line 0) (char comment 0))))))
      (when file
        (let ((lines (unwind-protect (loop for line = (builtin-read-line file)
                                           while line
                                           unless (left-out-p (autolisp-string-value line)) collect line)
                       (builtin-close file))))
          (errno-and-return errno lines))))))

(defun builtin-vle-filep (obj)
  ;; (vle-filep obj) — T iff OBJ is an autolisp-file (OPEN'd handle).
  (let ((class (find-symbol "AUTOLISP-FILE" '#:clautolisp.autolisp-runtime)))
    (if (and class (typep obj class))
        (autolisp-true) nil)))

(defun builtin-vle-file-encoding (handle &optional encoding)
  ;; (vle-file-encoding HANDLE [ENCODING])
  ;; The actual BricsCAD function declares the encoding to use on
  ;; future I/O against HANDLE. Without a way to re-bind the
  ;; external-format on an already-open CL stream portably, we
  ;; surface this as a query-only stub: returns the session's
  ;; *autolisp-file-encoding* (which the CLI installs) and ignores
  ;; the per-handle ENCODING argument.
  ;;
  ;;; STUB: per-handle encoding re-bind. See deferred-stubbed-functions.issue
  ;;;   § VLE-FILE-ENCODING. (Possible upgrade: track the encoding in
  ;;;   the autolisp-file wrapper and re-open the underlying stream
  ;;;   on change — non-trivial but feasible.)
  (declare (ignore handle encoding))
  (multiple-value-bind (value boundp)
      (lookup-variable (intern-autolisp-symbol "*AUTOLISP-FILE-ENCODING*"))
    (cond
      ((and boundp (typep value 'autolisp-string)) value)
      (t (make-autolisp-string "UTF-8")))))

;;; ---- ACI palette + RGB conversions ----
;;;
;;; The AutoCAD Color Index (ACI) is a 256-entry palette. We ship a
;;; partial table covering the well-defined slots — 0 (ByBlock,
;;; black for paint purposes), 1-9 (basic colors), 250-255 (grayscale
;;; ramp). The 10-249 range is the algorithmic
;;; hue x saturation x brightness palette that AutoCAD computes
;;; from a fixed scheme; we leave those slots NIL until the full
;;; table is vendor-validated (entry queued in
;;; deferred-spec-research.issue § VLE-ACI2RGB).

(defun builtin-vle-aci2rgb (color)
  ;; (vle-aci2rgb color) -> (R G B) list.
  ;;; Vendor: the 10-249 hue ring follows ACI-HUE-RING-RGB, checked against
  ;;;   BricsCAD V26 samples and the vle-extension.lsp documentation
  ;;;   ((vle-aci2rgb 128) -> (0 76 57)); vle-extension-vendor-divergences.
  ;;; V25: reals are truncated; 0 and what is outside 1..256 are errors, and
  ;;;   256 is the colour of the screen (probe-vle-numbers-and-vectors.lsp).
  (let* ((idx (require-int32 (%vle-truncated color) "VLE-ACI2RGB"))
         (rgb (aci-palette-lookup idx)))
    (unless (<= 1 idx 256)
      (signal-builtin-argument-error :invalid-integer-argument "VLE-ACI2RGB" "VLE-ACI2RGB expects a colour of 1 to 256, got ~D." idx))
    (and rgb (list (nth 0 rgb) (nth 1 rgb) (nth 2 rgb)))))

(defun builtin-vle-rgb2aci (rgb &optional (green nil green-p) (blue nil blue-p))
  ;; (vle-rgb2aci rgb) / (vle-rgb2aci red green blue) — the nearest ACI
  ;; index (1..255) for a colour.
  ;;; Vendor: BricsCAD V26 accepts a packed integer (red in the low byte:
  ;;;   (vle-rgb2aci 255) -> 1) and three integers ((vle-rgb2aci 255 0 0)
  ;;;   -> 1, documented (vle-rgb2aci 0 76 57) -> 128), and rejects the
  ;;;   (R G B) list (probe-vle.lsp, B2 2026-10-24). clautolisp keeps the
  ;;;   list form as a lenient extension, since earlier clautolisp code
  ;;;   uses it; vle-extension-vendor-divergences.
  ;;; V25: reals are truncated, and a component outside 0..255 is an error.
  (setf rgb (%vle-truncated rgb) green (%vle-truncated green) blue (%vle-truncated blue))
  (when (and (listp rgb) (%bricscad-product-p)) (require-int32 rgb "VLE-RGB2ACI"))
  (multiple-value-bind (r g b)
      (cond
        ((or green-p blue-p)
         (unless (and green-p blue-p)
           (signal-builtin-argument-error
            :wrong-number-of-arguments "VLE-RGB2ACI"
            "too few arguments: VLE-RGB2ACI takes 1 or 3 arguments"))
         (values (require-int32 rgb "VLE-RGB2ACI")
                 (require-int32 green "VLE-RGB2ACI")
                 (require-int32 blue "VLE-RGB2ACI")))
        ((integerp rgb)
         (values (ldb (byte 8 0) rgb) (ldb (byte 8 8) rgb) (ldb (byte 8 16) rgb)))
        (t
         (require-proper-list rgb "VLE-RGB2ACI")
         (unless (= 3 (length rgb))
           (signal-builtin-argument-error
            :invalid-rgb "VLE-RGB2ACI"
            "VLE-RGB2ACI expects a 3-element (R G B) list, got ~D-element list."
            (length rgb)))
         (values (require-int32 (nth 0 rgb) "VLE-RGB2ACI")
                 (require-int32 (nth 1 rgb) "VLE-RGB2ACI")
                 (require-int32 (nth 2 rgb) "VLE-RGB2ACI"))))
    (dolist (component (list r g b))
      (unless (<= 0 component 255)
        (signal-builtin-argument-error :invalid-rgb "VLE-RGB2ACI" "VLE-RGB2ACI expects components of 0 to 255, got ~D." component)))
    (aci-nearest-index r g b)))

;;; ---- Misc ----

(defun builtin-vle-startapp (cmd args mode)
  ;; (vle-startapp cmd args mode) — launch CMD with optional ARGS
  ;; (string or NIL). MODE T waits for the process; NIL runs it
  ;; in the background. Returns the PID on success, NIL on failure.
  (let* ((cmd-str (autolisp-string-value (require-string cmd "VLE-STARTAPP")))
         (args-str (cond
                     ((null args) nil)
                     (t (autolisp-string-value (require-string args "VLE-STARTAPP")))))
         (argv (cond
                 ((and args-str (plusp (length args-str)))
                  (list* cmd-str (autolisp-string-tokenise args-str)))
                 (t (list cmd-str))))
         (wait-p (autolisp-true-p mode)))
    ;; Missing binary -> nil on every host (see %PROGRAM-LAUNCHABLE-P).
    (unless (%program-launchable-p cmd-str)
      (return-from builtin-vle-startapp nil))
    (handler-case
        (cond
          (wait-p
           (uiop:run-program argv :output nil :error-output nil
                                   :ignore-error-status t)
           (autolisp-true))
          (t
           (let ((proc (uiop:launch-program argv :output nil :error-output nil)))
             (or (ignore-errors (uiop:process-info-pid proc)) (autolisp-true)))))
      (error () nil))))

(defun autolisp-string-tokenise (s)
  "Naive whitespace split of S, returning a list of tokens. Used
by VLE-STARTAPP to convert the spec's single-string args form
into the argv list uiop:run-program wants."
  (let ((result '())
        (cursor 0))
    (loop for i from 0 below (length s)
          when (member (char s i) '(#\Space #\Tab))
            do (when (< cursor i)
                 (push (subseq s cursor i) result))
               (setf cursor (1+ i)))
    (when (< cursor (length s))
      (push (subseq s cursor) result))
    (nreverse result)))

(defun builtin-vle-ping-alive ()
  ;; (vle-ping-alive) — Windows "I'm still alive" signal; always
  ;; T in our headless engine.
  (autolisp-true))

;;; STUB: Bricsys LISP optimiser is a no-op in clautolisp (no
;;; bytecode compile step). See deferred-stubbed-functions.issue
;;; § VLE-OPTIMISER/OPTIMIZER.
(defun builtin-vle-optimiser  (flag) (and flag (autolisp-true)))
;;; STUB: alias of OPTIMISER (US spelling).
(defun builtin-vle-optimizer  (flag) (and flag (autolisp-true)))
;;; STUB: BricsCAD "Fast-COM" is a no-op in clautolisp (no COM).
(defun builtin-vle-fastcom    (flag) (and flag (autolisp-true)))

;;; --- end M3c ------------------------------------------------------

;;; --- M3d: VLE-* CAD / COM / UI stubs ------------------------------
;;;
;;; These VLE-* functions all need the entity database, the
;;; ActiveX/COM bridge, the SAFEARRAY type, the pickset/selection
;;; surface, the dictionary store, the table store, or the
;;; interactive Bricsys IDE — none of which the in-process
;;; clautolisp engine carries. Each ships as a register-and-return-
;;; documented-no-op stub with a `;;; STUB:` marker pointing at the
;;; matching entry in deferred-stubbed-functions.issue.

;;; STUB: VLE-ALERT — Bricsys' message dialog. Print to *error-output* + return nil.
(defun builtin-vle-alert (msg)
  (let ((text (autolisp-string-value (require-string msg "VLE-ALERT"))))
    (format *error-output* "~&[ALERT] ~A~%" text)
    (force-output *error-output*))
  nil)


(defun builtin-vle-collection->list (collection)
  "(vle-collection->list collection), and VLA-COLLECTION->LIST: the items of the
ActiveX COLLECTION; nil for an empty one, and for anything else (BricsCAD V25 /
V27, probe-activex-step1.lsp)."
  (and (typep collection 'autolisp-vla-object)
       (host-vlax-property-available-p (%vla-host collection) collection "Count")
       (host-vlax-collection-items (%vla-host collection) collection)))

;;; STUB: VLE-COMPILE-SHAPE — SHX shape compile; out of scope.
(defun builtin-vle-compile-shape (&rest _) (declare (ignore _)) nil)
;;; STUB: VLE-DISPLAYPAUSE — UI display pause; no-op in headless.
(defun builtin-vle-displaypause () nil)
;;; STUB: VLE-DISPLAYUPDATE — UI display refresh.
(defun builtin-vle-displayupdate () nil)
;;; STUB: VLE-EDITTEXTINPLACE — interactive in-place text edit.
(defun builtin-vle-edittextinplace (&rest _) (declare (ignore _)) nil)
;;; STUB: VLE-ENABLESERVERBUSY — Windows COM server-busy guard.
(defun builtin-vle-enableserverbusy (flag) (declare (ignore flag)) nil)
;;; STUB: VLE-HIDEPROMPTMENU — interactive UI menu; no-op in headless.
(defun builtin-vle-hidepromptmenu () nil)
;;; STUB: VLE-SHOWPROMPTMENU — interactive UI menu; no-op in headless.
(defun builtin-vle-showpromptmenu (&rest _) (declare (ignore _)) nil)
(defun builtin-vle-licenselevel ()
  "The levels of the licence, as BricsCAD Pro gives them; Communicator is an option of it."
  (mapcar #'make-autolisp-string '("CLASSIC" "LITE" "PROFESSIONAL")))
;;; STUB: VLE-LISPINSTALL — BricsCAD install path.
(defun builtin-vle-lispinstall () (make-autolisp-string ""))
;;; VLE-LISPVERSION — the LispEx version: "NN.0 (x64)" for BricsCAD VNN
;;; (\"25.0 (x64)\" V25 Windows, \"26.0 (x64)\" V26 macOS, \"27.0 (x64)\"
;;; V27 Windows -- probe-int64, 2026-12-10); "0.0" outside a BricsCAD
;;; dialect with a version.
(defun builtin-vle-lispversion ()
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (version (and dialect
                       (eq :bricscad (ignore-errors
                                      (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))
                       (ignore-errors
                        (clautolisp.autolisp-reader:autolisp-dialect-version dialect)))))
    (make-autolisp-string (if (integerp version)
                              (format nil "~D.0 (x64)" version)
                              "0.0"))))
(defun builtin-vle-safearray->list (safearray)
  "(vle-safearray->list safearray): its elements, in nested lists when it has
several dimensions; nil when it is empty, which VLAX-SAFEARRAY->LIST refuses. A
variant is an error (BricsCAD V25 / V27, probe-activex-step1.lsp)."
  (let* ((data (safearray-of safearray "VLE-SAFEARRAY->LIST"))
         (bounds (safearray-data-bounds data))
         (storage (safearray-data-storage data)))
    (cond ((zerop (length storage)) nil)
          ((rest bounds) (%safearray-nested-value bounds storage))
          (t (coerce storage 'list)))))

(defun builtin-vle-sunid ()
  ;; (vle-sunid) -> the ENAME of the drawing's sun, or NIL.
  ;;; Vendor: documented range "ENAME or NIL"; BricsCAD V26 returns the
  ;;;   sun's ENAME. clautolisp has no sun object, so NIL (it returned 0,
  ;;;   which SunStudy.lsp passed to entget); vle-extension-documented-examples.
  nil)

(defun builtin-vle-filename (path)
  ;; (vle-filename path) -> the file name part of PATH (with extension).
  ;;; Vendor: BricsCAD V26 macOS: (vle-filename "/tmp/TestFile.log") ->
  ;;;   "TestFile.log", and a Windows path is returned unchanged since only
  ;;;   / separates there; documented (Windows) "C:\\Example\\TestFile.log"
  ;;;   -> "TestFile.log". Absent from V25 (operator-versions.lisp).
  ;;;   vle-extension-documented-examples, 2026-12-09.
  (let* ((s (autolisp-string-value (require-string path "VLE-FILENAME")))
         (windows (let ((dialect (ignore-errors (current-evaluation-dialect))))
                    (if (and dialect
                             (ignore-errors
                              (clautolisp.autolisp-reader:autolisp-dialect-platform dialect)))
                        (eq :windows (clautolisp.autolisp-reader:autolisp-dialect-platform dialect))
                        (uiop:os-windows-p))))
         (cut (position-if (lambda (c) (or (char= c #\/) (and windows (char= c #\\))))
                           s :from-end t)))
    (make-autolisp-string (if cut (subseq s (1+ cut)) s))))
;;; --- end M3d ------------------------------------------------------

;;; --- M4: VLISP-* IDE stubs ----------------------------------------
;;;
;;; The Visual LISP IDE family — bytecode compile, VLX-namespace
;;; symbol export/import, optimiser toggle. clautolisp has no
;;; separate compile step and no VLX/application namespace
;;; structure (every loaded file lands in the single session
;;; namespace), so all five operators ship as register-and-stub
;;; with STUB markers. Two of them (EXPORT-SYMBOL and IMPORT-SYMBOL)
;;; do record arguments into a per-session table so debuggers can
;;; observe that the calls happened, but the recorded state is
;;; never consulted — there's no namespace for it to gate.

(defparameter *vlisp-exported-symbols* nil
  "Per-session list of symbol-name strings the user has handed to
VLISP-EXPORT-SYMBOL. clautolisp has no VLX namespace, so this
list is record-only — nothing consults it. Documented so an
upgrade path (when VLX namespaces land) doesn't have to invent
the parameter from scratch.")

(defun vlisp-symbol-or-list->names (arg operator-name)
  "VLISP-EXPORT-SYMBOL / IMPORT-SYMBOL accept either a single
symbol/string or a list of them. Returns a flat list of upcased
name strings."
  (cond
    ((null arg) nil)
    ((typep arg 'autolisp-symbol)
     (list (autolisp-symbol-name arg)))
    ((typep arg 'autolisp-string)
     (list (string-upcase (autolisp-string-value arg))))
    ((consp arg)
     (let ((names '()))
       (dolist (e arg)
         (cond
           ((typep e 'autolisp-symbol)
            (push (autolisp-symbol-name e) names))
           ((typep e 'autolisp-string)
            (push (string-upcase (autolisp-string-value e)) names))
           (t
            (signal-builtin-argument-error
             :invalid-symbol-designator operator-name
             "~A list entry must be a symbol or string, got ~S."
             operator-name e))))
       (nreverse names)))
    (t (signal-builtin-argument-error
        :invalid-symbol-designator operator-name
        "~A expects a symbol, string, or list of them, got ~S."
        operator-name arg))))

;;; STUB: VLISP-COMPILE — no separate compile step in clautolisp;
;;; future upgrade could emit FASL via compile-file. See
;;; deferred-stubbed-functions.issue § VLISP-* IDE stubs.
(defparameter +vlisp-compile-modes+ '("ST" "LSM" "LSA")
  "The build modes VLISP-COMPILE accepts: standard, and the two
optimize-and-link variants. They are the same setting the VLISP IDE
stores in its project files, so a call and a .prj can be read against
each other (autolisp-spec, VLISP-COMPILE, /Mode names outside the
function/).")

(defun builtin-vlisp-compile (mode source-file &optional out-file)
  "Compile SOURCE-FILE into a compiled application, the vendor way.

The clautolisp analogue of AutoCAD .fas and BricsCAD .des is .lap, so
this is CLAL-COMPILE-FILE under the specified vendor API: it returns T
when the output file was created and nil otherwise, which is the
contract both vendors document.

MODE is accepted and ignored, as it is in BricsCAD V26. That is not
laziness here but a fact about what the modes mean: \'ST versus
\'LSM / \'LSA is single-file versus optimize-and-link-ACROSS-files, and
a call that names ONE source has nothing to link across. clautolisp
already compiles each file as one unit; the cross-file form is
CLAL-COMPILE-SYSTEM, which is where a linking mode would have anything
to do.

An unknown mode signals rather than being ignored: ignoring \'st is
harmless because all three do the same thing here, but ignoring a
misspelling would hide a typo in a build script forever."
  (let ((mode-name (and (typep mode 'autolisp-symbol)
                        (string-upcase (autolisp-symbol-name mode)))))
    (unless (and mode-name
                 (member mode-name +vlisp-compile-modes+ :test #'string=))
      (signal-builtin-argument-error
       :bad-argument "VLISP-COMPILE"
       "VLISP-COMPILE mode must be one of ~{~A~^, ~}, got ~S."
       +vlisp-compile-modes+ mode))
    (builtin-clal-compile-file source-file out-file)))

;;; VLISP-EXPORT-SYMBOL and VLISP-IMPORT-SYMBOL: without separate
;;; namespaces of applications there is nothing to do, and both products give
;;; the value of the last symbol (probe-lists-of-files-and-settings.lsp,
;;; 2026-12-29). The names exported are kept in *vlisp-exported-symbols*.
(defun %last-symbol-value (names operator)
  (cond (names (multiple-value-bind (value boundp)
                   (clautolisp.autolisp-runtime:lookup-variable (intern-autolisp-symbol (first (last names))))
                 (and boundp value)))
        (t (%divergence "nil-argument" operator "nil" "an error" "nil")
           (when (%autocad-product-p) (require-string nil operator))
           nil)))

(defun builtin-vlisp-export-symbol (arg)
  (let ((names (vlisp-symbol-or-list->names arg "VLISP-EXPORT-SYMBOL")))
    (dolist (n names)
      (pushnew n *vlisp-exported-symbols* :test #'string=))
    (%last-symbol-value names "VLISP-EXPORT-SYMBOL")))

(defun builtin-vlisp-import-symbol (arg)
  (%last-symbol-value (vlisp-symbol-or-list->names arg "VLISP-IMPORT-SYMBOL") "VLISP-IMPORT-SYMBOL"))

;;; STUB: VLISP-IMPORT-EXSUBRS — pulls vendor-extension subrs
;;; into the current namespace. Already imported globally in
;;; clautolisp; no-op returning T.
(defun builtin-vlisp-import-exsubrs (&rest arguments)
  "Nothing is imported; the first argument, or nil (probe-unmeasured-functions.lsp, 2027-01-01)."
  (first arguments))

;;; STUB: VLISP-OPTIMIZER — no bytecode optimiser in clautolisp.
;;; Per the BricsCAD reference description: queries when called
;;; with no argument, toggles when called with T/NIL. BricsCAD V25
;;; refuses it without an argument, and gives back T or nil as it was
;;; told (probe-unmeasured-functions.lsp); there is nothing to toggle.
;;; See deferred-stubbed-functions.issue § VLISP-* IDE stubs.
(defun builtin-vlisp-optimizer (flag)
  (and flag (autolisp-true)))

;;; --- end M4 -------------------------------------------------------

;;; --- M5: core/misc rest (missing-functions.issue) -----------------
;;;
;;; The remaining 70-ish core/misc operators from
;;; missing-functions.issue: VL-* management, VL-ANNOTATIVE-*,
;;; VL-SUBENT-*, VL-VPLAYER-*, VL-LOCAL-UNDO-*, VL-REGISTRY-*,
;;; ActiveX property accessors, BricsCAD-specific flags, GETCFG /
;;; SETCFG, etc. Most are stubs (CAD/COM-coupled); ~8 ship with
;;; real behaviour, two families (registry, cfg) ship with
;;; session-table impls that preserve API round-trip semantics
;;; even though state doesn't yet survive process exit.
;;;
;;; CVUNIT and UNTIL stay deferred per missing-functions-plan.md
;;; (CVUNIT needs the acad.unt unit-definitions file; UNTIL needs
;;; Autodesk-side verification — Bricsys may or may not ship it).
;;; COMMAND / COMMAND-S ship as runtime special forms and VL-CMDF as
;;; a real wrapper since deferred-command-special-form was resolved.
;;; SPEC-UNCERTAIN markers point at deferred-spec-research.issue for
;;; the open questions.

;;; ---- Native M5 ----

(defun builtin-vl-init (&rest arguments)
  ;; Measured (probe-unmeasured-functions.lsp, 2027-01-01): AutoCAD 2022
  ;; takes any argument and answers as (princ) does; BricsCAD V25 takes none.
  (when arguments
    (%divergence "only-argument" "VL-INIT" "an argument" "it is taken" "an error")
    (unless (%autocad-product-p)
      (signal-builtin-argument-error :invalid-call "VL-INIT" "VL-INIT takes no argument.")))
  (when (%autocad-product-p) (return-from builtin-vl-init (%no-argument-printer-value :princ)))
  ;; (vl-init) — Bricsys' "load Visual LISP base" call. In
  ;; clautolisp the VLE-* set is always loaded; T (success).
  (autolisp-true))

(defun builtin-vl-load-com ()
  ;; Flip the COM-loaded flag that gates the dynamic vla-* accessor
  ;; facade (RESOLVE-VLA-ACCESSOR), matching Visual LISP where vla-*
  ;; names become resolvable only after (vl-load-com).
  (setf *com-loaded-p* t)
  ;; ... and bind the ActiveX enumeration constants (acAlignmentMiddleLeft,
  ;; acByLayer, acLnWt025, ...): INSTALL-ACTIVEX-ENUMERATION-CONSTANTS.
  (install-activex-enumeration-constants)
  ;; Measured (probe-activex-constants): AutoCAD 2022 answers NIL, BricsCAD
  ;; V25 / V26 T.
  (if (eq (%activex-constants-product) :autocad) nil (autolisp-true)))

;;; --- ActiveX enumeration constants (cador-activex-enumeration-constants-
;;; unbound.issue) -------------------------------------------------------
;;;
;;; AutoCAD and BricsCAD bind the enumerations of their ActiveX type library
;;; as AutoLISP global variables (acAlignmentMiddleLeft = 9, acByLayer = 256,
;;; acLnWt025 = 25 ...), with others: the constants of the message boxes
;;; (vlax-vbOK), of the Express Tools (acet:idYes), of ObjectARX
;;; (ACRX_CMD_MODAL), and on BricsCAD those of its BIM, sheet sets, civil and
;;; mechanical libraries. MEASURED, every one: probes/sunset/probe-constants.lsp
;;; on AutoCAD 2022, BricsCAD V25 and V27 wrote every variable that has a value.
;;; The table, *ACTIVEX-MEASURED-CONSTANTS* in activex-constants-table.lisp, is
;;; GENERATED from those results. Some names differ between the products (the
;;; AcViewportScale family is off by one, acNative 64 vs 60).
;;;
;;; With them the vlax-vb* VarType constants (vlax-vb-constants-unbound.issue):
;;; the documented VarType values on both products, except vlax-vbDecimal (14)
;;; which only BricsCAD binds, and vlax-vbByte (documented 17) which neither
;;; binds.
;;;
;;; WHICH: the dialect's product's -- AutoCAD's names and values under the
;;; AutoCAD dialects, BricsCAD's under the BricsCAD ones; under strict only
;;; the names both products bind to the SAME value (the portable subset);
;;; under clautolisp / lax every name, AutoCAD's value where they differ
;;; (Autodesk's type library is the one the API comes from).
;;;
;;; WHEN, measured with the probe FIRST in the run (before any suite loads
;;; COM): AutoCAD 2022 binds them at the first (vl-load-com) -- unbound
;;; before it (job 16978852020); BricsCAD has them from the start of the
;;; document, before any (vl-load-com) (V26, job 16978852021). On all three a
;;; later (vl-load-com) re-binds nothing -- not even a name the program set to
;;; nil -- and a value the program set (setq acRed 99) is kept. So: under the
;;; BricsCAD dialects at the start of every document (RUN-DOCUMENT-STARTUP-
;;; CHAIN, before on_doc_load.lsp and S::STARTUP), otherwise at the first
;;; (vl-load-com); ONCE per document either way, never over a non-nil value.

(defvar *activex-constants-installed*
  (or (clautolisp.autolisp-runtime:make-weak-key-eq-hash-table)
      (make-hash-table :test 'eq))
  "The documents (runtime document namespaces) whose (vl-load-com) has
installed the ActiveX constants: the second call installs nothing. Weak: a
closed document must not be kept.")

(defun %activex-constants-product ()
  "The current dialect's product for the constant table: :AUTOCAD,
:BRICSCAD, :STRICT (the portable subset) or :CLAUTOLISP (everything)."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (name (ignore-errors (clautolisp.autolisp-runtime:current-evaluation-dialect-name)))
         (product (and dialect (ignore-errors
                                (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))))
    (cond ((eq product :autocad) :autocad)
          ((eq product :bricscad) :bricscad)
          ((eq name :strict) :strict)
          (t :clautolisp))))

(defun %activex-constants-for-product (table product)
  "A fresh list of (NAME VALUE): the entries of TABLE, a list of (NAME
AUTOCAD-VALUE BRICSCAD-VALUE), that PRODUCT binds."
  (loop for (name autocad bricscad) in table
        for value = (ecase product
                      (:autocad autocad)
                      (:bricscad bricscad)
                      (:strict (and autocad (equal autocad bricscad) autocad))
                      (:clautolisp (or autocad bricscad)))
        when value collect (list name value)))

(defun activex-enumeration-constants (&optional (product (%activex-constants-product)))
  "A fresh list of (NAME VALUE) -- the MEASURED ActiveX constants PRODUCT
binds (see the section header)."
  (%activex-constants-for-product *activex-measured-constants* product))

(defun install-activex-enumeration-constants
    (&optional (context (clautolisp.autolisp-runtime:current-evaluation-context)))
  "Bind the ActiveX enumeration constants of the current dialect's product as
AutoLISP global variables in CONTEXT's document -- once per document, and
never over a name the program has given a non-nil value. Returns the number
of names bound (0 on a later call)."
  (let* ((document (or (ignore-errors
                        (clautolisp.autolisp-runtime:evaluation-context-current-document context))
                       :global))
         (count 0))
    (unless (gethash document *activex-constants-installed*)
      (setf (gethash document *activex-constants-installed*) t)
      (loop for (name value) in (activex-enumeration-constants)
            for symbol = (intern-autolisp-symbol (string-upcase name))
            when (null (clautolisp.autolisp-runtime:lookup-variable symbol context))
              do (clautolisp.autolisp-runtime:set-variable
                  symbol (if (stringp value) (make-autolisp-string value) value) context)
                 (incf count)))
    count))
(defun builtin-vl-load-reactors ()
  "T; on AutoCAD 2022 what (princ) gives (probe-unmeasured-functions.lsp, 2027-01-01)."
  (if (%autocad-product-p) (%no-argument-printer-value :princ) (autolisp-true)))
(defun builtin-vl-load-all (filename)
  "(vl-load-all filename) -- load FILENAME into every open document and every
document opened later in the session (pending-load list, D2 section I.9).
Returns T."
  ;; a file that is not there is an error on both products (probe-unmeasured-functions.lsp, 2027-01-01)
  (let ((name (autolisp-string-value (require-string filename "VL-LOAD-ALL"))))
    (unless (and (string/= name "")
                 (loop for type in '("" ".lsp" ".fas" ".vlx" ".lap")
                         thereis (builtin-findfile (make-autolisp-string (concatenate 'string name type)))))
      (signal-builtin-argument-error :file-not-found "VL-LOAD-ALL" "VL-LOAD-ALL: the file ~S is not there." name)))
  (let* ((path (autolisp-string-value (require-string filename "VL-LOAD-ALL")))
         (context (clautolisp.autolisp-runtime:current-evaluation-context))
         (session (clautolisp.autolisp-runtime:evaluation-context-session context)))
    (clautolisp.autolisp-runtime:add-runtime-session-pending-load session path)
    (maphash (lambda (name namespace)
               (declare (ignore name))
               (%load-into-namespace context namespace path))
             (clautolisp.autolisp-runtime.internal::runtime-session-document-namespaces session))
    (autolisp-true)))

;;; --- The startup hook chain (D2 section I.9; multi-document slice 6) -------
;;;
;;; What each product loads from the support path: SESSION-ONCE when it
;;; starts, PER DOCUMENT for every drawing it opens (the first included).
;;; AutoCAD: acad.lsp once (per document when ACADLSPASDOC is 1), acaddoc.lsp
;;; per document. BricsCAD: on_start.lsp / on_start_default.lsp once,
;;; on_doc_load.lsp / on_doc_load_default.lsp per document. clautolisp / lax:
;;; both products' files. strict: none. Then the VL-LOAD-ALL files, then
;;; S::STARTUP when defined. clautolisp's own init files (~/.clautolisp ...) is
;;; separate and loads first, once.

(defun %startup-hook-files (phase)
  "File names the current dialect loads at PHASE (:SESSION or :DOCUMENT)."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (product (and dialect (ignore-errors
                                (clautolisp.autolisp-reader:autolisp-dialect-product dialect))))
         (name (and dialect (ignore-errors
                             (clautolisp.autolisp-reader:autolisp-dialect-name dialect))))
         (acad-per-document (eql 1 (ignore-errors
                                    (host-getvar (current-evaluation-host) "ACADLSPASDOC"))))
         (autocad (if acad-per-document
                      (ecase phase (:session '()) (:document '("acad.lsp" "acaddoc.lsp")))
                      (ecase phase (:session '("acad.lsp")) (:document '("acaddoc.lsp")))))
         (bricscad (ecase phase
                     (:session '("on_start.lsp" "on_start_default.lsp"))
                     (:document '("on_doc_load.lsp" "on_doc_load_default.lsp")))))
    (case product
      (:autocad autocad)
      (:bricscad bricscad)
      (t (if (eq name :strict) '() (append autocad bricscad))))))

(defun %find-on-support-path (name)
  "NAME found in a support-path directory (the order findfile searches), or NIL."
  (loop for directory in (clautolisp.autolisp-runtime:autolisp-support-paths)
        for path = (present-file (merge-pathnames name (uiop:ensure-directory-pathname directory)))
        when path return (namestring path)))

(defun %load-into-namespace (context namespace path)
  "Load PATH with NAMESPACE as the current one (a document's own LISP
environment); errors are reported, not propagated, as a startup file's are."
  (let ((ctx (clautolisp.autolisp-runtime:make-evaluation-context
              :session (clautolisp.autolisp-runtime:evaluation-context-session context)
              :current-document namespace
              :current-namespace namespace)))
    (handler-case (clautolisp.autolisp-runtime:autolisp-load-file-in-context path ctx)
      (error (condition)
        (format *error-output* "~&; error loading ~A: ~A~%" path condition)))))

(defun run-startup-files (context names)
  (dolist (name names)
    (let ((path (%find-on-support-path name)))
      (when path
        (%load-into-namespace context (clautolisp.autolisp-runtime:evaluation-context-current-namespace context) path)))))

(defun run-document-startup-chain (context)
  "The per-document hooks for CONTEXT's (new) document: under the BricsCAD
dialects the ActiveX enumeration constants (bound from the start of the
document there, measured), the dialect's per-document files, the
VL-LOAD-ALL files, then S::STARTUP when defined."
  (when (eq (%activex-constants-product) :bricscad)
    (install-activex-enumeration-constants context))
  (run-startup-files context (%startup-hook-files :document))
  (dolist (path (clautolisp.autolisp-runtime:runtime-session-pending-loads
                 (clautolisp.autolisp-runtime:evaluation-context-session context)))
    (%load-into-namespace context (clautolisp.autolisp-runtime:evaluation-context-current-namespace context) path))
  (let ((startup (clautolisp.autolisp-runtime:intern-autolisp-symbol "S::STARTUP")))
    (when (clautolisp.autolisp-runtime:autolisp-symbol-function-bound-p startup)
      (handler-case
          (clautolisp.autolisp-runtime:autolisp-eval-progn
           (list (list startup)) context)
        (error (condition)
          (format *error-output* "~&; error in S::STARTUP: ~A~%" condition))))))

(defun run-session-startup-chain (context)
  "At launch: the session-once files, then the first document's chain."
  (run-startup-files context (%startup-hook-files :session))
  (run-document-startup-chain context))

(setf clautolisp.autolisp-runtime:*document-namespace-created-hook* 'run-document-startup-chain)

;;; The runtime's function-value checks (deferred-autocad-function-lambda-
;;; variable-call) print values and ask which AutoCAD engine is modelled;
;;; both answers live here, beside the printer and LISPSYS.
(defun %autocad-legacy-engine-p ()
  "True when the active dialect is AutoCAD's and runs its legacy engine:
before 2021, or LISPSYS 0 (the engine the function-value rule was measured
on)."
  (let* ((dialect (ignore-errors (current-evaluation-dialect)))
         (product (and dialect (ignore-errors (clautolisp.autolisp-reader:autolisp-dialect-product dialect))))
         (version (and dialect (ignore-errors (clautolisp.autolisp-reader:autolisp-dialect-version dialect)))))
    (and (eq product :autocad)
         (or (and (integerp version) (< version 2021))
             (eql 0 (%lispsys-value))))))

(setf clautolisp.autolisp-runtime:*autolisp-value-printer*
      (lambda (value) (autolisp-value->string value nil))
      clautolisp.autolisp-runtime:*autocad-legacy-engine-reader*
      '%autocad-legacy-engine-p)

;;; An object reactor fires for its owners only, the callback getting the
;;; owner (deferred-object-reactor-owner): which owner an event's ENAME is.
(defun %ename-equal (a b)
  (and (typep a 'autolisp-ename) (typep b 'autolisp-ename)
       (equal (autolisp-ename-value a) (autolisp-ename-value b))))

(defun %object-reactor-owner (owners args)
  "The owner, among OWNERS (VLA-objects or enames), that ARGS' ename is."
  (let ((ename (first args)))
    (and (typep ename 'autolisp-ename)
         (find-if (lambda (owner)
                    (cond
                      ((typep owner 'autolisp-ename) (%ename-equal owner ename))
                      ((typep owner 'autolisp-vla-object)
                       (%ename-equal (ignore-errors
                                      (host-vlax-vla-object->ename
                                       (current-evaluation-host) owner))
                                     ename))))
                  owners))))

(setf clautolisp.autolisp-runtime:*object-reactor-owner-resolver* '%object-reactor-owner)

(defun builtin-vl-enable-user-cancel (flag)
  ;; (vl-enable-user-cancel T|nil) — toggle whether Ctrl-C
  ;; interrupts user code. SBCL/CCL already deliver SIGINT to
  ;; the REPL, so we accept the flag and return T (success)
  ;; without rewiring the handler.
  ;;
  ;; BricsCAD V25 and V27 return the flag (probe-marked-questions.lsp,
  ;; 2026-12-25); AutoCAD 2022 has no such function.
  (if (autolisp-true-p flag) (autolisp-true) nil))

(defun builtin-layoutlist ()
  "(layoutlist) -- the drawing's PAPER-SPACE layout names; \"Model\" is never
one (the reference: \"a list of all paper space layouts\"). Measured
(probe-triage3, 2026-10-05): AutoCAD 2022 lists them SORTED by name --
(\"ProbeLayout\" \"Présentation1\" \"Présentation2\") right after LAYOUT New
ProbeLayout -- BricsCAD in the order in which they were made (V27, probe-layouts.lsp:
the tab of a new one is the first there)."
  (let* ((names (clautolisp.autolisp-host:host-layout-names (current-evaluation-host)))
         (dialect (ignore-errors (current-evaluation-dialect)))
         (product (and dialect (ignore-errors
                                (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))))
    (let ((sorted (sort (copy-list names) #'string-lessp)))
      (unless (equal sorted names)
        (%divergence "result-order" "LAYOUTLIST" "nothing"
                     "the layouts in the order of their names" "in the order in which they were made"))
      (mapcar #'make-autolisp-string (if (eq product :autocad) sorted names)))))

(defun builtin-acdimenableupdate (&rest flags)
  ;; (acdimenableupdate [flag]) — toggle dimension-auto-update.
  ;; Nothing waits for an update here. nil, whatever the arguments, on
  ;; BricsCAD V25 (probe-unmeasured-functions.lsp); AutoCAD 2022 has it not.
  (declare (ignore flags))
  nil)

(defun builtin-vports ()
  ;; (vports) -- the current layout's viewports, the current one first: the
  ;; host's (cador: viewports.lisp, measured by probe-viewports).
  (clautolisp.autolisp-host:host-viewports (current-evaluation-host)))

;;; ---- Session-state M5 (record-only registry / cfg) ----

(defun %registry-value->autolisp (stored &optional
                                           (product (ignore-errors
                                                     (clautolisp.autolisp-reader:autolisp-dialect-product
                                                      (current-evaluation-dialect)))))
  "The AutoLISP value of a host registry value: a string, an integer
(REG_DWORD), or (TYPE ITEM ...) -- REG_MULTI_SZ (7 \"s\" ...), REG_BINARY
(3 BYTE ...), which the AutoCAD dialects read as (3) alone: AutoCAD 2022
returns no bytes (probe-triage2, job 16923993438), BricsCAD V25 all of them
(job 16923716756)."
  (when (and (consp stored) (eql (car stored) 3) (cdr stored))
    (%divergence "host-answer" "VL-REGISTRY-READ" "the name of a binary value"
                 "(3), without its bytes" "3 and its bytes"))
  (cond
    ((stringp stored) (make-autolisp-string stored))
    ((integerp stored) stored)
    ((and (consp stored) (eql (car stored) 3) (eq product :autocad))
     (list 3))
    ((consp stored)
     (mapcar (lambda (item) (if (stringp item) (make-autolisp-string item) item))
             stored))
    (t nil)))

(defun %check-registry-root (key)
  "Under the AutoCAD dialects, an error for a registry KEY that does not start
with a root key: AutoCAD 2022 refuses it in VL-REGISTRY-READ and
VL-REGISTRY-DESCENDENTS, BricsCAD V25 / V27 answer nil (2026-12-22)."
  ;; the long names in capitals, before a backslash: anything else is an error there (probe-namespaces.lsp)
  (when (and (not (find (subseq key 0 (or (position #\\ key) (length key)))
                        '("HKEY_CURRENT_USER" "HKEY_LOCAL_MACHINE" "HKEY_CLASSES_ROOT"
                          "HKEY_USERS" "HKEY_CURRENT_CONFIG")
                        :test #'string=)))
    (%divergence "host-answer" nil "a key that does not start with the full name of a root key, in capitals" "an error" "the value, or nil")
    (when (eq :autocad (%vendor-product))
      (signal-builtin-argument-error
       :invalid-string-argument "VL-REGISTRY"
       "bad registry key name: ~S" key))))

(defun builtin-vl-registry-read (key &optional value-name)
  "(vl-registry-read reg-key [val-name]) — read the value stored at
VAL-NAME (the key's default value when omitted) under REG-KEY, or nil:
a string, an integer for a REG_DWORD, (7 \"s\" ...) for a REG_MULTI_SZ,
(3 byte ...) for a REG_BINARY (%REGISTRY-VALUE->AUTOLISP). Delegates to the
host (vl-registry.issue): the mock host reads the Windows registry / macOS
defaults, or a persistent per-user store."
  (let* ((k (let ((k (autolisp-string-value (require-string key "VL-REGISTRY-READ"))))
              (%check-registry-root k)
              k))
         (v (and value-name
                 (autolisp-string-value
                  (require-string value-name "VL-REGISTRY-READ"))))
         (stored (host-registry-read (current-evaluation-host) k v)))
    (%registry-value->autolisp stored)))

(defun builtin-vl-registry-write (key &optional value-name value)
  "(vl-registry-write reg-key [val-name val-data]) — store VAL-DATA (a
string) at VAL-NAME under REG-KEY (nil VAL-NAME = the key's default
value; creates the key). Returns the stored value, nil on failure."
  (let* ((k (autolisp-string-value (require-string key "VL-REGISTRY-WRITE")))
         (v (and value-name
                 (autolisp-string-value
                  (require-string value-name "VL-REGISTRY-WRITE"))))
         (data (if value
                   (autolisp-string-value (require-string value "VL-REGISTRY-WRITE"))
                   "")))                ; key-only write: create with an empty default
    (make-autolisp-string
     (host-registry-write (current-evaluation-host) k v data))))

(defun builtin-vl-registry-delete (key &optional value-name)
  "(vl-registry-delete reg-key [val-name]) — delete the VAL-NAME value
under REG-KEY, or the whole key (and its values) when VAL-NAME is
omitted. Returns T when something was deleted, nil otherwise."
  (let* ((k (autolisp-string-value (require-string key "VL-REGISTRY-DELETE")))
         (v (and value-name
                 (autolisp-string-value
                  (require-string value-name "VL-REGISTRY-DELETE")))))
    (if (host-registry-delete (current-evaluation-host) k v)
        (autolisp-true)
        nil)))

(defun builtin-vl-registry-descendents (key &optional value-names-p)
  "(vl-registry-descendents reg-key [val-names]) — the immediate sub-key
names of REG-KEY, or — with a non-nil VAL-NAMES — the value names stored
under it. A list of strings, nil when the key is absent or empty."
  (let* ((k (let ((k (autolisp-string-value
                      (require-string key "VL-REGISTRY-DESCENDENTS"))))
              (%check-registry-root k)
              k))
         (names (host-registry-descendents (current-evaluation-host) k
                                           (and value-names-p t))))
    (mapcar #'make-autolisp-string names)))

(defun builtin-getcfg (path)
  "(getcfg path) -- the string SETCFG stored at PATH, or nil. The host
keeps the values (HOST-CFG-READ): cador in a per-user file, so they
survive the session as they do in the product's .cfg file."
  (let* ((k (autolisp-string-value (require-string path "GETCFG")))
         (stored (host-cfg-read (current-evaluation-host) k)))
    (and stored (make-autolisp-string stored))))

(defun builtin-setcfg (path value)
  ;; (setcfg path value) — write a value into AppData. Returns
  ;; the new value on success. AutoCAD only writes under its AppData section:
  ;; (setcfg "NoSuchSection/x" "v") is nil there, while BricsCAD stores it
  ;; (sunset campaign B8, probe-host-fns.lsp, 2026-11-16).
  ;; The host keeps the value (HOST-CFG-WRITE): cador in a per-user file.
  (let* ((k (autolisp-string-value (require-string path "SETCFG")))
         (v (require-string value "SETCFG")))
    (unless (and (>= (length k) 8) (string-equal "AppData/" k :end2 8))
      (%divergence "host-answer" "SETCFG" "a path outside AppData/" "nil, nothing stored"
                   "the value, stored"))
    (if (and (not (%bricscad-product-p))
             (not (and (>= (length k) 8) (string-equal "AppData/" k :end2 8))))
        nil
        (progn (host-cfg-write (current-evaluation-host) k (autolisp-string-value v))
               v))))

;;; --- ARXLOAD / ARXUNLOAD, VL-VBALOAD / VL-VBARUN --------------------------
;;;
;;; clautolisp loads no ARX module and has no VBA, so every load fails; what
;;; matters is HOW, as the products answered a missing module / project /
;;; macro (sunset campaign B7, probe-arx-vba.lsp, 2026-11-16):
;;;
;;;                           AutoCAD 2022                 BricsCAD
;;;   ARXLOAD missing         error, ERRNO 93; with        error, ONFAILURE
;;;                           ONFAILURE: that, ERRNO 93    ignored
;;;   ARXUNLOAD not loaded    likewise, ERRNO 94           likewise
;;;   VL-VBALOAD missing      error (no VBA in batch)      nil
;;;   VL-VBARUN missing       T                            nil

(defun %arx-failure (operator errno file onfailure onfailure-p)
  (when onfailure-p
    (%divergence "host-answer" operator "a module it cannot load and a value for that case"
                 "that value" "an error"))
  (cond ((%bricscad-product-p)
         (clautolisp.autolisp-runtime:signal-autolisp-runtime-error-errno 0 :builtin-error "~A failed" operator))
        (onfailure-p (errno-and-return errno onfailure))
        (t (clautolisp.autolisp-runtime:signal-autolisp-runtime-error-errno errno :builtin-error
                                                "~A failed: ~S" operator file))))

(defun builtin-arxload (file &optional (onfailure nil onfailure-p))
  (%arx-failure "ARXLOAD" 93 (autolisp-string-value (require-string file "ARXLOAD"))
                onfailure onfailure-p))

(defun builtin-arxunload (file &optional (onfailure nil onfailure-p))
  (%arx-failure "ARXUNLOAD" 94 (autolisp-string-value (require-string file "ARXUNLOAD"))
                onfailure onfailure-p))

(defun builtin-vl-vbaload (file)
  (require-string file "VL-VBALOAD")
  (%divergence "host-answer" "VL-VBALOAD" "a project it cannot load" "an error" "nil")
  (if (%bricscad-product-p)
      nil
      (clautolisp.autolisp-runtime:signal-autolisp-runtime-error-errno 0 :builtin-error
                                           "VL-VBALOAD: no VBA is available")))

(defun builtin-vl-vbarun (macro)
  (require-string macro "VL-VBARUN")
  (%divergence "host-answer" "VL-VBARUN" "a macro that does not exist" "T" "nil")
  (if (%bricscad-product-p) nil (autolisp-true)))

;;; --- CVUNIT --------------------------------------------------------------
;;;
;;; (cvunit VALUE FROM TO): VALUE (a number or a 2D / 3D point) from unit FROM
;;; to unit TO, or nil when a unit is unknown or the two are not of one kind.
;;; AutoCAD reads acad.unt; the table here has the names it knows and what they
;;; are worth there, as measured (probe-cvunit.lsp, 2026-12-29). BricsCAD answers
;;; nil for the temperatures; its macOS build converts lengths (its Windows
;;; build answers nil for every unit, which is not followed).

(defparameter *cvunit-units*
  ;; (KIND (FACTOR NAME...)...): KIND the powers of metre, kilogram, second, ampere, kelvin and radian
  '(((1)
     (1 "meter" "meters" "metre" "metres" "m") (0.001d0 "mm" "millimeter" "millimeters" "millimetre" "millimetres")
     (0.01d0 "cm" "centimeter" "centimeters" "centimetre" "centimetres") (0.1d0 "dm" "decimeter")
     (10 "dam" "dekameter") (100 "hm" "hectometer")
     (1000 "km" "kilometer" "kilometers" "kilometre" "kilometres") (1000000000 "gigameter")
     (1d-6 "micron" "microns") (1d-9 "nm" "nanometer") (1d-10 "angstrom" "angstroms")
     (0.0254d0 "inch" "inches" "in" "\"") (0.3048d0 "foot" "feet" "ft" "'") (0.9144d0 "yard" "yards" "yd")
     (1609.344d0 "mile" "miles" "mi") (2.54d-5 "mil" "mils") (2.54d-8 "microinch") (1852 "inm")
     (1.8288d0 "fathom" "fathoms") (201.168d0 "furlong" "furlongs") (20.1168d0 "chain" "chains")
     (0.201168d0 "link" "links") (5.0292d0 "rod" "rods" "pole" "perch") (219.456d0 "cable") (0.1016d0 "hand")
     (0.2286d0 "span") (0.4572d0 "cubit") (0.762d0 "pace") (3.514598d-4 "point" "points")
     (4.2175176d-3 "pica" "picas") (36.576d0 "bolt") (109.728d0 "skein") (0.3048006096d0 "survey_foot")
     (9.46053d15 "light_year") (3.085677d16 "parsec" "parsecs"))
    ((2)
     (4046.85642d0 "acre" "acres") (100 "are" "ares") (10000 "hectare" "hectares") (1d-28 "barn" "barns")
     (2589988.096d0 "section") (93239571.456d0 "township") (1011.7141d0 "rood") (0.09290304d0 "sq_ft")
     (6.4516d-4 "sq_in") (1 "sq_m"))
    ((3)
     (0.001d0 "liter" "liters" "litre" "litres") (1d-6 "ml" "milliliter" "cc") (1 "stere") (1.000028d0 "kiloliter")
     (0.1d0 "hectoliter") (0.01d0 "dekaliter") (1d-5 "centiliter") (0.028316846592d0 "cu_ft") (1.6387064d-5 "cu_in")
     (3.7854118d-3 "gallon" "gallons" "gal") (9.463264d-4 "quart" "quarts" "qt") (4.731632d-4 "pint" "pints")
     (1.1829412d-4 "gill") (2.957373d-5 "fluid_ounce" "fluid_ounces") (3.6967162d-6 "dram" "drams")
     (6.160979d-8 "minim") (8.809521d-3 "peck") (0.03523907d0 "bushel" "bushels") (5.51d-4 "dry_pint")
     (1.101d-3 "dry_quart") (0.1589873d0 "barrel" "barrels" "bbl") (0.23848094d0 "hogshead") (0.03406775d0 "firkin")
     (3.6245734d0 "cord" "cords") (2.359737216d-3 "board_foot" "board_feet") (2.8316847d0 "register_ton"))
    ((0 1)
     (0.001d0 "gram" "grams" "gramme" "gm" "g") (1 "kg" "kilogram" "kilograms" "kilogramme") (1000 "tonne" "tonnes")
     (907.18474d0 "ton" "tons") (1016.0469088d0 "long_ton") (0.45359237d0 "pound" "pounds" "lb")
     (2.834952308447801d-2 "ounce" "ounces" "oz") (6.479891148196537d-5 "grain" "grains") (6.35029318d0 "stone")
     (14.5939d0 "slug" "slugs") (45.359337d0 "hundredweight" "cwt") (1.555173843319626d-3 "pennyweight")
     (1.295978196048117d-3 "scruple") (100 "quintal") (1.66053d-27 "dalton")
     (1.019716212977928d-6 "dyne" "dynes") (1.409808190661332d-2 "poundal" "poundals"))
    ((0 0 1)
     (1 "second" "seconds" "sec") (60 "minute" "minutes" "min") (3600 "hour" "hours" "hr" "h") (86400 "day" "days")
     (604800 "week" "weeks") (1209600 "fortnight") (31536000 "year" "years" "yr") (315360000 "decade")
     (3153600000 "century") (31558149.504d0 "sidereal_year"))
    ((0 0 0 1) (1 "ampere" "amperes" "amp" "amps"))
    ((0 0 0 0 1)
     (1 "kelvin" "K") ((1 27315/100) "celsius" "centigrade" "c") ((5/9 45967/180) "fahrenheit") (5/9 "rankine"))
    ((0 0 0 0 0 1)
     (1 "radian" "radians") ((:pi 1/180) "degree" "degrees") ((:pi 1/200) "grad" "grads")
     ((:pi 2) "circle" "circles" "sphere") ((:pi 1/2) "quadrant") ((:pi 1) "hemisphere")
     (0.4999999846558394d0 "steradian"))
    ((0 0 -1) (1 "hertz" "hz"))
    ((1 1 -2) (1 "newton" "newtons" "n"))
    ((2 1 -2) (1 "joule" "joules"))
    ((2 1 -3) (1 "watt" "watts" "w" "candela" "cd"))
    ((-1 1 -2) (1 "pascal" "Pa"))
    ((0 0 1 1) (1 "coulomb" "coulombs"))
    ((2 1 -3 -1) (1 "volt" "volts" "v"))
    ((2 1 -3 -2) (1 "ohm" "ohms"))
    ((-2 -1 3 2) (1 "siemens"))
    ((-2 -1 4 2) (1 "farad" "farads"))
    ((2 1 -2 -2) (1 "henry" "henries"))
    ((2 1 -2 -1) (1 "weber" "webers"))
    ((0 1 -2 -1) (1 "tesla" "teslas")))
  "The units of CVUNIT. A FACTOR is a number, (FACTOR OFFSET) of a temperature, or (:PI N).")

(defparameter *cvunit-more-units*
  '(((0 0 0 0 0 1) ((:pi 1/180) "deg") (1 "rad") ((:pi 1/200) "gradian" "gradians") ((:pi 2) "revolution" "revolutions")))
  "Names that AutoCAD does not know.")

(defun %cvunit-named (name)
  "The unit NAME: (values FACTOR KIND OFFSET), or NIL. The case does not count."
  (flet ((look (table)
           (loop for (kind . units) in table
                 do (loop for (factor . names) in units
                          when (member name names :test #'string-equal)
                            do (return-from %cvunit-named
                                 (cond ((realp factor) (values (rationalize factor) kind 0))
                                       ((eq :pi (first factor)) (values (* (rational pi) (second factor)) kind 0))
                                       (t (values (first factor) kind (second factor)))))))))
    (look *cvunit-units*)
    (unless (eq (%vendor-product) :autocad) (look *cvunit-more-units*))
    nil))

(defun %cvunit-tokens (text)
  "The words of the unit TEXT, with * and / apart, or :BAD when one stands where a unit is wanted."
  (let ((tokens '()) (start nil))
    (flet ((end (i) (when start (push (subseq text start i) tokens) (setf start nil))))
      (loop for i from 0 below (length text)
            do (case (char text i)
                 ((#\Space #\Tab) (end i))
                 ((#\* #\/) (end i) (push (char text i) tokens))
                 (t (unless start (setf start i)))))
      (end (length text)))
    (setf tokens (nreverse tokens))
    (if (or (characterp (first tokens)) (characterp (car (last tokens)))
            (loop for (a b) on tokens thereis (and (characterp a) (characterp b))))
        :bad
        tokens)))

(defun %cvunit-word (word)
  "WORD of a unit text, 12, ft or ft^2: (values FACTOR KIND OFFSET), or NIL. A power that is 0 or no integer counts as 1."
  (let ((hat (position #\^ word)))
    (multiple-value-bind (number end) (%split-angle-number word 0)
      (if (and number (= end (length word)))
          (values number '() 0)
          (multiple-value-bind (factor kind offset) (%cvunit-named (subseq word 0 hat))
            (cond ((null factor) nil)
                  ((null hat) (values factor kind offset))
                  (t (multiple-value-bind (power end whole) (%split-angle-number word (1+ hat))
                       (when (and power (= end (length word)))
                         (let ((power (if (and whole (/= 0 power) (< (abs power) 100)) power 1)))
                           (values (expt factor power) (mapcar (lambda (n) (* n power)) kind)
                                   (if (= power 1) offset 0))))))))))))

(defun %cvunit-unit (text)
  "The unit TEXT, ft or kilogram*meter/second^2 or sq ft or 12 inch: (values FACTOR KIND OFFSET), or NIL. A value in it
is VALUE * FACTOR + OFFSET in the base units; only a temperature alone has an offset."
  (let ((tokens (%cvunit-tokens text)) (factor 1) (kind (make-list 6 :initial-element 0)) (offset 0) (power 1) (sign 1)
        (words 0))
    (when (listp tokens)
      (dolist (token tokens)
        (cond ((eql token #\/) (setf sign -1))
              ((eql token #\*))
              ((member token '("sq" "square") :test #'string-equal) (setf power (* 2 power)))
              ((member token '("cu" "cubic") :test #'string-equal) (setf power (* 3 power)))
              (t (multiple-value-bind (more its-kind its-offset) (%cvunit-word token)
                   (unless (and more (not (and (zerop more) (minusp sign)))) (return-from %cvunit-unit nil))
                   (let ((times (* sign power)))
                     (setf factor (* factor (expt more times)) offset its-offset
                           kind (loop for n in kind
                                      for rest = its-kind then (rest rest)
                                      collect (+ n (* times (or (first rest) 0)))))
                     (incf words)
                     (unless (= times 1) (incf words)))
                   (setf power 1 sign 1)))))
      (when (and (plusp words) (= power 1) (= sign 1) (plusp factor))
        (values factor kind (if (= words 1) offset 0))))))

(defun builtin-cvunit (value from to)
  ;; A value that is no number and no 2D or 3D point is an error on both products
  ;; (catalogue case 72, probe-catalogue-gaps-7.lsp).
  (if (consp value)
      (%require-point value "CVUNIT")
      (require-number value "CVUNIT"))
  (multiple-value-bind (factor kind offset) (%cvunit-unit (autolisp-string-value (require-string from "CVUNIT")))
    (multiple-value-bind (to-factor to-kind to-offset) (%cvunit-unit (autolisp-string-value (require-string to "CVUNIT")))
      (let ((temperature (equal kind '(0 0 0 0 1 0))))
        (when (and factor to-factor (equal kind to-kind))
          (when temperature
            (%divergence "host-answer" "CVUNIT" "units of temperature" "the value converted" "nil"))
          (unless (and temperature (%bricscad-product-p))
            ;; In exact rationals, floated at the end: AutoCAD's 100 celsius ->
            ;; fahrenheit is 212.0.
            (flet ((convert (x)
                     (coerce (/ (- (+ (* (rational x) factor) offset) to-offset) to-factor) 'double-float)))
              (cond ((realp value) (convert value))
                    ((every #'realp value) (mapcar #'convert value))))))))))

;;; ---- Stubs (CAD/COM/UI-coupled, no host) ----
;;;
;;; All return nil unless documented otherwise; STUB markers point
;;; at deferred-stubbed-functions.issue § M5 stubs.

;;; STUB: ACDIM-style read-onlys. See deferred-stubbed-functions.issue § M5 stubs.
(defun builtin-ads () nil)
;;; STUB: INITDIA — initial-dialog flag.
(defun builtin-initdia (&optional flag) (declare (ignore flag)) nil)
;;; STUB: INSPECTOR — Visual LISP IDE inspector.
(defun builtin-inspector (&optional obj) (declare (ignore obj)) nil)
;;; STUB: DLG-SYSVARS — sysvar dialog (Visual LISP UI).
(defun builtin-dlg-sysvars (&rest _) (declare (ignore _)) nil)
;;; STUB: EXPAND — Lisp memory-area expansion. Auto-managed by CL GC.
(defun builtin-expand (segments)
  (require-int32 segments "EXPAND"))
;;; STUB: LISP$INSTALL — VLISP install info.
(defun builtin-lisp$install () nil)
;;; STUB: LISP$ENABLEFASTCOM — VLISP fast-COM toggle.
(defun builtin-lisp$enablefastcom (&optional flag) (declare (ignore flag)) nil)
(defun builtin-bpoly (point)
  "The polyline made around POINT, or nil (BricsCAD V25 and V27, 2026-12-24)."
  (clautolisp.autolisp-host:host-boundary-polyline (current-evaluation-host) (%curve-point-arg point "BPOLY")))

;;; STUB: BricsCAD-specific status helpers.
(defun builtin-bcad$licenselevels () nil)

;;; STUB: VMON — Visual LISP memory monitor toggle.
(defun builtin-vmon () nil)
;;; STUB: _VLAX-SAFEARRAY-MODE — internal ActiveX SAFEARRAY policy.
(defun builtin-_vlax-safearray-mode (&optional mode) (declare (ignore mode)) nil)

;;; --- Generic object properties ----------------------------------------------
;;;
;;; Measured 2026-12-23 on AutoCAD 2022, BricsCAD V25.2 and V27.1
;;; (probes/sunset/probe-activex-step1.lsp, probe-property-values.lsp). The
;;; properties are the host's (HOST-OBJECT-PROPERTY); here are the arguments, the
;;; results and the errors. BricsCAD takes a VLA-object too, AutoCAD only an ename.

(defun %property-object-ename (object operator-name)
  "The ename of OBJECT, the first argument of the property operators."
  (cond ((typep object 'autolisp-ename) object)
        ((and (typep object 'autolisp-vla-object)
              (not (%autocad-dialect-p))
              (host-vlax-vla-object->ename (current-evaluation-host) object)))
        ((%autocad-dialect-p)
         (signal-builtin-argument-error :invalid-ename operator-name "bad ADS request"))
        (t (signal-builtin-argument-error
            :invalid-ename operator-name
            "bad argument type <~A> ; expected ENTITYNAME at [~(~A~)]"
            (autolisp-value->string object nil) operator-name))))

(defun %unknown-property (name operator-name)
  (if (%autocad-dialect-p)
      (signal-builtin-argument-error :unknown-property operator-name "bad ADS request")
      (signal-builtin-argument-error
       :unknown-property operator-name
       "~(~A~) : Unknown Property :  <\"~A\">" operator-name name)))

(defun %object-properties (object operator-name)
  "The properties of OBJECT, a list of (NAME READ-ONLY-P)."
  (multiple-value-bind (properties known-p)
      (clautolisp.autolisp-host:host-object-properties
       (current-evaluation-host) (%property-object-ename object operator-name))
    (unless known-p
      (signal-builtin-argument-error :invalid-ename operator-name
                                     "~A: the object is erased or unknown." operator-name))
    properties))

(defun %object-property (object name operator-name)
  "(values VALUE ACCESS) of the property NAME of OBJECT; an error when it has none."
  (let ((ename (%property-object-ename object operator-name))
        (name (autolisp-string-value (require-string name operator-name))))
    (multiple-value-bind (value access)
        (clautolisp.autolisp-host:host-object-property (current-evaluation-host) ename name)
      (unless access (%unknown-property name operator-name))
      (values value access))))

(defun builtin-getpropertyvalue (object name)
  "(getpropertyvalue ename name): the value of the property NAME, of any case."
  (values (%object-property object name "GETPROPERTYVALUE")))

(defun builtin-ispropertyreadonly (object name)
  "(ispropertyreadonly ename name): 1 when the property cannot be set, else 0."
  (if (eq :ro (nth-value 1 (%object-property object name "ISPROPERTYREADONLY"))) 1 0))

(defun builtin-setpropertyvalue (object name value)
  "(setpropertyvalue ename name value): nil on AutoCAD, T on BricsCAD. An unknown
or read-only property, or a value it does not take, is an error."
  (let ((ename (%property-object-ename object "SETPROPERTYVALUE"))
        (name (autolisp-string-value (require-string name "SETPROPERTYVALUE"))))
    (unless (clautolisp.autolisp-host:host-put-object-property
             (current-evaluation-host) ename name value)
      (%unknown-property name "SETPROPERTYVALUE"))
    (if (%bricscad-product-p) (autolisp-true) nil)))

(defun %property-list-name (name)
  "NAME as BricsCAD's LISTALLPROPERTIES gives it."
  (make-autolisp-string (concatenate 'string name "~Native")))

(defun builtin-listallproperties (object)
  "(listallproperties ename): \"NAME~Native\" of each property, sorted."
  (mapcar (lambda (property) (%property-list-name (first property)))
          (%object-properties object "LISTALLPROPERTIES")))

(defun builtin-ispropertyvalid (object name)
  "(ispropertyvalid ename name): \"NAME~Native\", as LISTALLPROPERTIES has it, or nil."
  (let* ((name (autolisp-string-value (require-string name "ISPROPERTYVALID")))
         (property (assoc name (%object-properties object "ISPROPERTYVALID")
                          :test #'string-equal)))
    (and property (%property-list-name (first property)))))

(defun builtin-dumpallproperties (object &optional style)
  "(dumpallproperties ename [style]): print each property and its value; nil."
  (declare (ignore style))
  (loop for (name read-only-p) in (%object-properties object "DUMPALLPROPERTIES")
        do (format *standard-output* "~A~:[~; (RO)~] = ~A~%" name read-only-p
                   (autolisp-value->string
                    (%object-property object (make-autolisp-string name)
                                      "DUMPALLPROPERTIES")
                    nil)))
  (finish-output *standard-output*)
  nil)

;;; STUB: VL-* management surface.
(defun builtin-vl-list-loaded-lisp (&rest ignored)
  "The paths of the files that LOAD has read, the newest first, each once; nil with an argument. Measured with BricsCAD V25:
probe-list-of-loaded-files.lsp, 2026-12-29."
  (unless ignored
    (mapcar #'make-autolisp-string (clautolisp.autolisp-runtime:loaded-files))))
(defun builtin-vl-list-loaded-vlx ()   nil) ; no VLX system
(defun builtin-vl-vlx-loaded-p (name)
  (cond ((null name)
         (%divergence "nil-argument" "VL-VLX-LOADED-P" "nil" "an error" "nil")
         (when (%autocad-product-p) (require-string name "VL-VLX-LOADED-P")))
        (t (require-string name "VL-VLX-LOADED-P")))
  nil)
(defun builtin-vl-unload-vlx (name)
  (%namespace-divergence "VL-UNLOAD-VLX" "an application that is not loaded" "an error" "T")
  (cond ((%bricscad-product-p) (autolisp-true))
        ((%autocad-product-p)
         (signal-builtin-argument-error :invalid-argument "VL-UNLOAD-VLX" "VL-UNLOAD-VLX: ~S is no loaded application." name))))
(defun builtin-vl-list-exported-functions (&optional name)
  (when name
    (%namespace-divergence "VL-LIST-EXPORTED-FUNCTIONS" "an application that is not loaded" "an error" "all functions")
    (when (%autocad-product-p)
      (signal-builtin-argument-error
       :invalid-argument "VL-LIST-EXPORTED-FUNCTIONS" "VL-LIST-EXPORTED-FUNCTIONS: ~S is no loaded application." name)))
  nil)
(defun builtin-command-function (&rest arguments)
  ;; The FUNCTION binding of COMMAND. A direct call
  ;; (command ...) is still the special form (EVAL-COMMAND-FORM), but on
  ;; AutoCAD and BricsCAD COMMAND is an ordinary function, so
  ;; (apply 'command lst), (mapcar 'command ...) and (funcall ...) work
  ;; there -- and failed here with "Undefined AutoLISP function COMMAND"
  ;; (found by probes/sources/probe-commands.lsp, 2026-10-03). Same
  ;; routing, same nil return.
  (dispatch-autolisp-command arguments)
  nil)

;;; The functions of SET, AND and OR, whose direct calls are special forms too: APPLY, MAPCAR,
;;; VL-EVERY and the others call these, on values. Measured on BricsCAD V26
;;; (probes/sunset/probe-special-forms-as-functions.lsp, 2026-12-24), where the other special forms
;;; -- SETQ, IF, PROGN, QUOTE, COND ... -- are refused there, as here.

(defun builtin-set-function (place value)
  (clautolisp.autolisp-runtime:set-autolisp-place place value (current-evaluation-context)))

(defun builtin-and-function (&rest arguments)
  (if (every #'identity arguments) (autolisp-true) nil))

(defun builtin-or-function (&rest arguments)
  (if (some #'identity arguments) (autolisp-true) nil))

(defun builtin-command-s-function (&rest arguments)
  ;; The same for COMMAND-S, whose unknown command is an error on AutoCAD.
  (dispatch-autolisp-command arguments (current-evaluation-context) t)
  nil)

(defun builtin-vl-cmdf (&rest arguments)
  ;; (vl-cmdf ...) — the Visual LISP COMMAND wrapper. As an ordinary
  ;; subr its arguments arrive already evaluated — exactly Autodesk's
  ;; documented contrast with COMMAND ("vl-cmdf evaluates all
  ;; arguments before command execution begins"). Shares the
  ;; runtime's token normalization + HAL routing
  ;; (deferred-command-special-form issue) and returns T on success.
  ;; When the active backend has no command channel (the bare
  ;; NullHost) it returns nil instead of surfacing
  ;; :host-not-supported — the documented T / nil success contract.
  (handler-case
      (progn
        (dispatch-autolisp-command arguments)
        ;; BricsCAD's vl-cmdf returns T / nil from V22 (release notes);
        ;; before, nil. AutoCAD 2022 and BricsCAD V26 return T (probe-triage2).
        (let* ((dialect (ignore-errors (current-evaluation-dialect)))
               (product (and dialect (ignore-errors
                                      (clautolisp.autolisp-reader:autolisp-dialect-product dialect))))
               (version (and dialect (ignore-errors
                                      (clautolisp.autolisp-reader:autolisp-dialect-version dialect)))))
          (if (and (eq product :bricscad) (integerp version) (< version 22))
              nil
              (autolisp-true))))
    (autolisp-runtime-error (condition)
      (if (eq :host-not-supported (autolisp-runtime-error-code condition))
          nil
          (error condition)))))
;;; VL-ACAD-DEFUN / VL-ACAD-UNDEFUN take ONE argument, the function's name
;;; (Autodesk documents (vl-acad-defun 'symbol)). Measured on BricsCAD
;;; V27.1.07 en_US (2026-12-13): a symbol -- defined or not --, a string and
;;; nil give T, a number nil, and zero or two arguments are "too few / too
;;; many arguments"; the function stays callable. AutoCAD 2022 answered 2095
;;; for an undefined symbol (error catalogue case 228); clautolisp answers
;;; BricsCAD's T under every dialect (deferred-error-catalogue-system). They
;;; used to require a second argument, so any documented call was an error.
(defun %vl-acad-defun-name-p (object)
  (or (null object)
      (typep object 'autolisp-symbol)
      (typep object 'autolisp-string)))

(defvar *acad-functions* '()
  "The (NAME . NUMBER) of the functions that VL-ACAD-DEFUN made external.")

(defun %acad-function-name (sym operator)
  "The name of the function SYM, or NIL where BricsCAD gives nil; an error on AutoCAD."
  (unless (and sym (%vl-acad-defun-name-p sym))
    (%namespace-divergence operator "what is no name" "an error" "T for nil, nil for the rest")
    (when (%autocad-product-p) (%refuse-namespace-name sym operator)))
  (cond ((not (%vl-acad-defun-name-p sym)) nil)
        ((null sym) "NIL")
        ((typep sym 'autolisp-string) (string-upcase (autolisp-string-value sym)))
        (t (autolisp-symbol-name sym))))

(defun builtin-vl-acad-defun (sym)
  "The number of the function on AutoCAD, as documented; T on BricsCAD."
  (let ((name (%acad-function-name sym "VL-ACAD-DEFUN")))
    (when name
      (%namespace-divergence "VL-ACAD-DEFUN" "a name" "a number" "T")
      (if (%bricscad-product-p)
          (autolisp-true)
          (cdr (or (assoc name *acad-functions* :test #'string=)
                   (first (push (cons name (1+ (reduce #'max *acad-functions* :key #'cdr :initial-value 0))) *acad-functions*))))))))

(defun builtin-vl-acad-undefun (sym)
  "The number the function had, nil when it had none; T on BricsCAD."
  (let ((name (%acad-function-name sym "VL-ACAD-UNDEFUN")))
    (when name
      (if (%bricscad-product-p)
          (autolisp-true)
          (let ((entry (assoc name *acad-functions* :test #'string=)))
            (setf *acad-functions* (remove entry *acad-functions*))
            (cdr entry))))))

(defun builtin-grtext (&optional box text highlight)
  "(grtext [BOX TEXT [HIGHLIGHT]]): no status line to write to. TEXT is returned
as the products do (2026-12-22): for the mode and coordinate boxes, -1 and -2,
on AutoCAD 2022; for any box on BricsCAD V25 / V27; else nil."
  (declare (ignore highlight))
  (when text                            ; 2 is an error on both products
    (require-string text "GRTEXT")
    (unless (member box '(-1 -2))
      (%divergence "host-answer" "GRTEXT" "a box other than -1 and -2" "nil" "the text")))
  (and text
       (or (member box '(-1 -2)) (%bricscad-product-p))
       text))

(defun builtin-vl-get-resource (name)
  "No resource is ever found: nil, \"\" on BricsCAD V25 / V27 (2026-12-22)."
  (declare (ignore name))
  (%divergence "host-answer" "VL-GET-RESOURCE" "the name of no resource" "nil" "\"\"")
  (if (%bricscad-product-p) (make-autolisp-string "") nil))
(defun builtin-vl-getgeomextents (object) (%geometric-extents object "VL-GETGEOMEXTENTS"))
;;; nil on BricsCAD V25, and the menu is a text (probe-unmeasured-functions.lsp, 2027-01-01).
(defun builtin-vl-hidepromptmenu () nil)
(defun builtin-vl-showpromptmenu (menu) (require-string menu "VL-SHOWPROMPTMENU") nil)

;;; --- end M5 -------------------------------------------------------

;;; ====================================================================
;;; M6: ALERT (real impl) + register-and-stub of the remaining
;;; AutoLISP / Visual LISP inventory.
;;;
;;; Resolves issues/closed/missing-functions.issue. After M1-M5, ~411
;;; documented operators were still not bound to anything. M6 closes
;;; the gap surface-level:
;;;
;;;   * ALERT lands as a real builtin. Vendor docs document it as a
;;;     modal-dialog UI; clautolisp is headless so the in-process
;;;     fallback the user proposed (princ "WARNING: " + message +
;;;     newline) ships as the default behaviour.
;;;
;;;   * Every other family-listed identifier is registered as a
;;;     nil-returning stub. The point is to make
;;;     (boundp 'X), (functionp #'X), and (X args...) all not signal
;;;     :undefined-function — portable code that probes the surface
;;;     for feature detection keeps running, and rather than crashing
;;;     mid-script on an unknown call, the call evaluates to nil
;;;     (the documented "no-op stub" convention used throughout M3/
;;;     M4/M5).
;;;
;;; Real implementations are gated on the Host Abstraction Layer
;;; phases (entity DB, selection sets, dictionary store, COM bridge,
;;; ActiveX SAFEARRAY type, reactor dispatch) and tracked per-family
;;; in issues/open/deferred-stubbed-functions.issue.
;;;
;;; Families covered (count from the missing-functions.issue inventory):
;;;   ACET::* internal (8)
;;;   ACET-* (258)
;;;   VLAX-* (46)
;;;   VLA-* (2)
;;;   VLR-* (4)
;;;   DOS_* (22)
;;;   ARX* (5)
;;;   ACAD* (7)
;;;   Entity / selection-set / table / dictionary database (14)
;;;   DCL dialogs / tiles (3)
;;;   GR* graphics primitives (7)
;;;   GET* / INITGET interactive prompts (6, including ALERT)

(defun builtin-alert (message)
  "(ALERT message) — surface MESSAGE to the user. AutoCAD / BricsCAD
ship a modal dialog with an OK button; clautolisp is headless, so
the in-process implementation emits a single-line
`WARNING: MESSAGE' to *standard-output*. Returns nil. Real
dialog-bridging upgrade tracked in
issues/open/deferred-stubbed-functions.issue § ALERT."
  (let ((text (autolisp-string-value (require-string message "ALERT"))))
    (princ "WARNING: ")
    (princ text)
    (terpri)
    nil))


;;; --- Express Tools string / list / system utilities (B10) -----------
;;;
;;; Measured 2026-12-18 in GUI AutoCAD 2022 (fr, Express Tools loaded:
;;; ACET-STR-FIND is an EXRXSUBR) and GUI BricsCAD V25.2, which has them too
;;; (probes/sunset/probe-gui-b10-b11.lsp, results/gui-b10-b11-*.txt). Both
;;; agree but where noted. With the REGEX flag, ACET-STR-FIND and
;;; ACET-STR-REPLACE take a pattern in the syntax of the dialect's product --
;;; AutoCAD's small regular expressions, BricsCAD's wildcards; the other
;;; dialects AutoCAD's (acet-regex.lisp).

(defun %acet-search (pattern text ignore-case start)
  (search pattern text :start2 start :test (if ignore-case #'char-equal #'char=)))

(defun builtin-acet-str-find (pattern text &optional ignore-case regex)
  "(acet-str-find PATTERN STRING [IGNORE-CASE] [REGEX]): the 1-based position
of PATTERN in STRING, or nil -- (acet-str-find \"b\" \"abcb\") is 2."
  (let ((p (autolisp-string-value (require-string pattern "ACET-STR-FIND")))
        (s (autolisp-string-value (require-string text "ACET-STR-FIND"))))
    (cond
      ((not regex)
       (let ((at (%acet-search p s ignore-case 0)))
         (and at (1+ at))))
      (t (let ((at (acet-regex-find p s ignore-case (%acet-product))))
           ;; an invalid pattern: -1 on AutoCAD
           (cond ((eq at :invalid) -1)
                 (at (1+ at))))))))

(defun %acet-product ()
  "The product whose pattern syntax the dialect follows: BricsCAD's, else
AutoCAD's."
  (if (eq :bricscad (clautolisp.autolisp-runtime::%current-dialect-product))
      :bricscad
      :autocad))

(defun builtin-acet-str-replace (old new text &optional ignore-case regex)
  "(acet-str-replace OLD NEW STRING [IGNORE-CASE] [REGEX]): STRING with
every OLD replaced by NEW -- (acet-str-replace \"a\" \"x\" \"banana\") is
\"bxnxnx\"."
  (let ((o (autolisp-string-value (require-string old "ACET-STR-REPLACE")))
        (n (autolisp-string-value (require-string new "ACET-STR-REPLACE")))
        (s (autolisp-string-value (require-string text "ACET-STR-REPLACE"))))
    (cond
      (regex
       (make-autolisp-string (acet-regex-replace o n s ignore-case (%acet-product))))
      ((zerop (length o)) (make-autolisp-string s))
      (t
       (make-autolisp-string
        (with-output-to-string (out)
          (loop with start = 0
                for at = (%acet-search o s ignore-case start)
                while at
                do (write-string s out :start start :end at)
                   (write-string n out)
                   (setf start (+ at (length o)))
                finally (write-string s out :start start))))))))

(defun builtin-acet-str-format (control &rest arguments)
  "(acet-str-format CONTROL ARG ...): CONTROL with %1 .. %9 replaced by the
arguments -- (acet-str-format \"%1 and %2\" \"one\" \"two\") is \"one and two\"."
  (let ((c (autolisp-string-value (require-string control "ACET-STR-FORMAT"))))
    (make-autolisp-string
     (with-output-to-string (out)
       (loop with i = 0
             while (< i (length c))
             do (let ((ch (char c i)))
                  (if (and (char= ch #\%) (< (1+ i) (length c))
                           (digit-char-p (char c (1+ i)))
                           (plusp (digit-char-p (char c (1+ i)))))
                      (let ((arg (nth (1- (digit-char-p (char c (1+ i)))) arguments)))
                        (when arg
                          (write-string (if (typep arg 'autolisp-string)
                                            (autolisp-string-value arg)
                                            (autolisp-value->string arg t))
                                        out))
                        (incf i 2))
                      (progn (write-char ch out) (incf i)))))))))

(defun builtin-acet-str-equal (a b)
  "(acet-str-equal A B): T when the strings are equal ignoring case."
  (if (string-equal (autolisp-string-value (require-string a "ACET-STR-EQUAL"))
                    (autolisp-string-value (require-string b "ACET-STR-EQUAL")))
      (autolisp-true)
      nil))

(defun builtin-acet-str-wcmatch (text pattern)
  "(acet-str-wcmatch STRING PATTERN): WCMATCH ignoring case --
(acet-str-wcmatch \"ABC\" \"a*\") is T."
  (if (wcmatch-pattern-p
       (string-upcase (autolisp-string-value (require-string text "ACET-STR-WCMATCH")))
       (string-upcase (autolisp-string-value (require-string pattern "ACET-STR-WCMATCH"))))
      (autolisp-true)
      nil))

(defun builtin-acet-str-collate (a b)
  "(acet-str-collate A B): the strings' order, 0 when equal. The products
disagree on the sign: AutoCAD 2022 gives -1 for (\"a\" \"b\"), BricsCAD
V25.2 gives 1 (measured 2026-12-18); each dialect follows its product, the
others AutoCAD."
  (let* ((x (autolisp-string-value (require-string a "ACET-STR-COLLATE")))
         (y (autolisp-string-value (require-string b "ACET-STR-COLLATE")))
         (order (cond ((string< x y) -1) ((string> x y) 1) (t 0))))
    (if (eq :bricscad (clautolisp.autolisp-runtime::%current-dialect-product))
        (- order)
        order)))

(defun builtin-acet-file-cwd ()
  "(acet-file-cwd): the current directory, without a trailing separator."
  (make-autolisp-string
   (string-right-trim "/\\" (autolisp-current-directory))))

(defun builtin-acet-sys-procid ()
  "(acet-sys-procid): the process id, an integer."
  (builtin-getpid))

(defun builtin-acet-sys-lasterr ()
  "(acet-sys-lasterr): the last system error code; 0 (measured 0 on both)."
  0)

(defun builtin-acet-str-to-list (delimiter text)
  "(acet-str-to-list DELIMITER STRING): the fields of STRING, empty ones
kept -- (acet-str-to-list \",\" \"a,b,,c\") is (\"a\" \"b\" \"\" \"c\")."
  (let ((d (autolisp-string-value (require-string delimiter "ACET-STR-TO-LIST")))
        (s (autolisp-string-value (require-string text "ACET-STR-TO-LIST"))))
    (if (zerop (length d))
        (list (make-autolisp-string s))
        (loop with start = 0
              for at = (search d s :start2 start)
              collect (make-autolisp-string (subseq s start (or at (length s))))
              while at
              do (setf start (+ at (length d)))))))

(defun builtin-acet-list-remove-duplicates (list &optional fuzz)
  "(acet-list-remove-duplicates LIST FUZZ): LIST without its later
duplicates, compared with EQUAL (and FUZZ, when a number)."
  (let ((result '()))
    (dolist (item (require-proper-list list "ACET-LIST-REMOVE-DUPLICATES") (nreverse result))
      (unless (member item result
                      :test (lambda (a b)
                              (autolisp-true-p
                               (if (numberp fuzz)
                                   (builtin-equal a b fuzz)
                                   (builtin-equal a b)))))
        (push item result)))))
(defun %builtin-m6-stub (&rest arguments)
  "Generic nil-returning stub the M6 inventory installs under every
documented-but-unimplemented operator. The function ignores its
arguments and returns nil. Per-family upgrade paths are tracked in
issues/open/deferred-stubbed-functions.issue."
  (declare (ignore arguments))
  nil)

(defun make-m6-stub-subr (name)
  "Build an autolisp-subr that registers NAME as a nil-returning
stub. Used by CORE-BUILTINS to bulk-install the M6 inventory. Its availability
is documented too: ACAD_HELPDLG is AutoCAD's, ACET-LOAD-EXPRESSTOOLS came with
AutoCAD 2025."
  (%mark-subr-availability (make-autolisp-subr name #'%builtin-m6-stub)))

(defvar *express-functions* '()
  "(NAME . FUNCTION) of each function of the Express Tools that express-tools.lisp defines.")

(defparameter *m6-stub-names*
  ;; The 411-item inventory from issues/closed/missing-functions.issue.
  ;; ALERT is intentionally NOT in this list — it has a real impl
  ;; above. Each line below is one family from the inventory.
  '(;; ACET::* internal (8)
    ;; ACET-* (258)

 "ACET-APPID-DELETE"
 "ACET-BLK-MATCH"
 "ACET-BLKTBL-MATCH"
 "ACET-COPYM"
 "ACET-COPYTOLAYER" "ACET-DCL-LIST-MAKE"
 "ACET-FILE-READDIALOG"
 "ACET-FILE-WRITEDIALOG"
 "ACET-FSCREEN-TOGGLE"
 "ACET-HELP-TRAP"
 "ACET-LAYTRANS"

 "ACET-SS-DRAG-MOVE" "ACET-SS-DRAG-ROTATE" "ACET-SS-DRAG-SCALE"
 "ACET-SS-FILTER"

 "ACET-UI-GETFILE"
 "ACET-UI-PICKDIR"

 "ACET-UI-TABLE-NAME-GET"
 "ACET-UI-TABLE-NAME-GET-CMD" "ACET-UI-TABLE-NAME-GET-DLG"
 "ACET-UI-TXTED"
 "ACET-WMFIN"
    ;; VLAX-* — all now real: vlax-for is a runtime special form,
    ;; vlax-map-collection a builtin; nothing left to stub here.
    ;; VLR-*
 "VLR-BEEP-REACTION" "VLR-REACTION-NAME"
    ;; DOS_* (6)
 "DOS_COMMAND"
 "DOS_ENCRYPT" "DOS_ENCRYPT_V25"
 "DOS_GETDIR" "DOS_GETFILEM"
 "DOS_POPUPMENU"
    ;; LAYERSTATE-* / VL-LAYERSTATES-* are real (layer-states.lisp).
    ;; ARX* (5)
    ;; ARXLOAD / ARXUNLOAD are real (they fail, as the products do for a
    ;; missing module: BUILTIN-ARXLOAD).
 "ARX" "AUTOARXLOAD"
    ;; ACAD* (6) — ACAD_STRLSORT is a real builtin (pure string-list
    ;; sort, see BUILTIN-ACAD-STRLSORT), so it is NOT in this list.
   "ACAD_COLORDLG"
 "ACAD_HELPDLG" "ACAD_TRUECOLORCLI"
 "ACAD_TRUECOLORDLG"
    ;; Entity / selection-set / table / dictionary database.
    ;; DICTADD/DICTNEXT/DICTOBJNAME/DICTREMOVE/DICTRENAME/DICTSEARCH/
    ;; NAMEDOBJDICT/REGAPP are now real (drawing-data-structures parity);
    ;; XDROOM/XDSIZE are real too (provisional byte table, see
    ;; BUILTIN-XDSIZE); the ones left here stay nil stubs (interactive
    ;; picking).
    ;; DCL dialogs / tiles (2)
    ;; GET_ATTR is real (BUILTIN-GET-ATTR).
 "INIT_DIALOG" "REDRAW_DIALOG"
    ;; Graphics primitives (GR*) (7)
    ;; GRREAD is no longer a nil stub — it has a real keyboard (code 2)
    ;; implementation (see builtin-grread / host-grread on cador).

    ;; Interactive prompts (GET*/INITGET) (5) — ALERT is the real
    ;; impl above and is NOT in this list. GETPROPERTYVALUE landed in
    ;; M2-M5 per the issue text and is excluded here.
    ;; GETCNAME is real (BUILTIN-GETCNAME, the host's measured tables).
 "GETFILED" "GET_DISKSERIALID")
 "Names registered as nil-returning M6 stubs. See *m6-stub-names*'s
docstring above the def for the upgrade-path reference.")

;;; --- BricsCAD predefined operators clautolisp lacked ------------------------
;;;
;;; deferred-bricscad-predefined-operators-missing: every one of these was
;;; measured on BricsCAD V27.1.07 Windows (probes/sources/probe-vle-more.lsp,
;;; 2026-12-10). Several are other names for an existing VLE-* function --
;;; BricsCAD's own error messages name the function they delegate to
;;; ("... at [vle-member]" for VLE-FIND) -- and are registered as such.

(defun builtin-vle-set-cassoc (key alist value)
  "(vle-set-cassoc key lst val): a COPY of LST where every pair whose car is
KEY has VAL as its cdr; LST itself is unchanged, and a missing KEY returns
the copy as it was."
  (mapcar (lambda (pair)
            (if (autolisp-value= (%vle-key-of pair) key)
                (cons (%vle-key-of pair) value)
                pair))
          (%vle-elements alist "VLE-SET-CASSOC")))

;;; VL-SYSVAR-LIST / VL-SYSVAR-P / VL-SYSVAR-READ-ONLY-P (BricsCAD V26+).

(defun %sysvar-designator-name (object operator-name)
  "The upcased name a VL-SYSVAR-* argument designates: a string or a symbol;
anything else is a bad argument (`expected <STRING>')."
  (string-upcase
   (cond ((typep object 'autolisp-symbol) (autolisp-symbol-name object))
         (t (autolisp-string-value (require-string object operator-name))))))

(defun %bricscad-sysvar-name< (a b)
  "BricsCAD's VL-SYSVAR-LIST order: by character code, except that `_' sorts
between the digits and the letters (\"3DOSMODE\" \"_LINFO\" \"ACADVER\",
\"RASTERPREVIEW\" \"RE_INIT\" \"REALWORLDSCALE\")."
  (flet ((key (s) (substitute #\: #\_ s)))
    (string< (key a) (key b))))

(defun builtin-vl-sysvar-list ()
  "The names of every system variable, upcased, in BricsCAD's order."
  (mapcar #'make-autolisp-string
          (sort (copy-list (host-sysvar-names (current-evaluation-host)))
                #'%bricscad-sysvar-name<)))

(defun builtin-vl-sysvar-p (name)
  (if (host-sysvar-access (current-evaluation-host)
                          (%sysvar-designator-name name "VL-SYSVAR-P"))
      (autolisp-true)
      nil))

(defun builtin-vl-sysvar-read-only-p (name)
  "T for a read-only system variable; NIL for a writable one AND for an
unknown name, as on BricsCAD."
  (if (eq :read-only
          (host-sysvar-access (current-evaluation-host)
                              (%sysvar-designator-name name "VL-SYSVAR-READ-ONLY-P")))
      (autolisp-true)
      nil))

;;; VL-GETGEOMEXTENTS and VLE-GETBOUNDINGBOX: the ((minx miny minz) (maxx maxy maxz)) box that GetBoundingBox gives.
;;; NIL answers the empty box ((1e80 1e80 1e80) (-1e80 -1e80 -1e80)), an erased entity and an empty set NIL; a
;;; VLA-object is a bad argument. As on BricsCAD V25 and V27 (probes/sunset/probe-boundaries.lsp).

(defun %geometric-extents (object operator)
  "The box around OBJECT, an entity name, a list of them or a selection set."
  (if (null object)
      (list (list 1d80 1d80 1d80) (list -1d80 -1d80 -1d80))
      (let ((host (current-evaluation-host)) (low nil) (high nil))
        (dolist (ename (typecase object
                         (autolisp-pickset
                          (loop for index below (host-sslength host object) collect (host-ssname host object index)))
                         (cons object)
                         (t (list object))))
          (when (host-entget host (require-ename ename operator) nil)
            (let ((box (host-vlax-invoke-method host (host-vlax-ename->vla-object host ename) "GetBoundingBox" '())))
              (when (consp box)
                (destructuring-bind (from to) (mapcar (lambda (point) (mapcar (lambda (c) (coerce c 'double-float)) point)) box)
                  (setf low (if low (mapcar #'min low from) from)
                        high (if high (mapcar #'max high to) to)))))))
        (and low (list low high)))))

(defun builtin-vle-getboundingbox (object) (%geometric-extents object "VLE-GETBOUNDINGBOX"))

;;; VL-UCS-WORLD / VL-UCS-PREVIOUS / VL-UCS-VIEW / VL-UCS-ENTITY (BricsCAD
;;; V27.1.07; not in 27.1.05). Each sets the current UCS -- UCSORG UCSXDIR
;;; UCSYDIR WORLDUCS -- the way the UCS command's World / Previous / View /
;;; Object options do:
;;;
;;;   - VL-UCS-WORLD, VL-UCS-VIEW and VL-UCS-ENTITY return T;
;;;   - VL-UCS-PREVIOUS restores the UCS before the last change and returns
;;;     NIL, whether or not there was one to restore;
;;;   - (vl-ucs-entity nil) returns NIL and leaves the UCS alone; it takes an
;;;     entity name or a VLA-object;
;;;   - a LINE: origin its start point, X along it, Y = normal x X; a CIRCLE:
;;;     origin its centre, X and Y its OCS axes.
;;;
;;; They share the previous-UCS stack, *UCS-PREVIOUS-STACKS*, with the command
;;; UCS (cador/source/command-ucs.lisp), whose Object option gives the axes of the other
;;; entity kinds. SPEC-UNCERTAIN (not measured):
;;; VL-UCS-VIEW off the top view (X and Y the arbitrary axes of VIEWDIR, the
;;; origin kept).

(defun %current-ucs (host)
  (list (host-getvar host "UCSORG")
        (host-getvar host "UCSXDIR")
        (host-getvar host "UCSYDIR")
        (let ((name (host-getvar host "UCSNAME")))
          (if (typep name 'autolisp-string) (autolisp-string-value name) name))))

(defun %install-ucs (host origin xdir ydir)
  (flet ((d (v) (mapcar (lambda (c) (coerce c 'double-float)) v)))
    (let ((origin (d origin)) (xdir (d xdir)) (ydir (d ydir)))
      (host-set-derived-sysvar host "UCSORG" origin)
      (host-set-derived-sysvar host "UCSXDIR" xdir)
      (host-set-derived-sysvar host "UCSYDIR" ydir)
      (host-set-derived-sysvar host "UCSNAME" "")
      (host-set-derived-sysvar
       host "WORLDUCS"
       (if (and (every #'zerop origin)
                (equal xdir '(1d0 0d0 0d0))
                (equal ydir '(0d0 1d0 0d0)))
           1 0)))))

(defun %change-ucs (origin xdir ydir)
  "Remember the current UCS for VL-UCS-PREVIOUS, then make ORIGIN XDIR YDIR
current. Returns T."
  (let ((host (current-evaluation-host)))
    (push-previous-ucs host (%current-ucs host))
    (%install-ucs host origin xdir ydir)
    (autolisp-true)))

(defun builtin-vl-ucs-world ()
  (%change-ucs '(0 0 0) '(1 0 0) '(0 1 0)))

(defun builtin-vl-ucs-previous ()
  (let* ((host (current-evaluation-host))
         (previous (pop-previous-ucs host)))
    (when previous
      (destructuring-bind (origin xdir ydir &optional name) previous
        (%install-ucs host origin xdir ydir)
        (when (and name (not (equal name "*NO NAME*"))) (host-set-derived-sysvar host "UCSNAME" name))))
    nil))

(defun %normal-axes (normal)
  "The arbitrary-axis (X Y) pair of NORMAL, VLE-VECTOR-GETUCS's."
  (builtin-vle-vector-getucs normal))

(defun builtin-vl-ucs-view ()
  (let* ((host (current-evaluation-host))
         (axes (%normal-axes (or (host-getvar host "VIEWDIR") '(0d0 0d0 1d0)))))
    (%change-ucs (host-getvar host "UCSORG") (first axes) (second axes))))

(defun %group (data code)
  (cdr (assoc code data :test #'eql)))

(defun %ocs->wcs (point xdir ydir normal)
  (destructuring-bind (px py &optional (pz 0d0)) point
    (loop for x in xdir for y in ydir for z in normal
          collect (+ (* px x) (* py y) (* pz z)))))

(defun %unit (v)
  (let ((length (sqrt (reduce #'+ (mapcar (lambda (c) (* c c)) v)))))
    (and (> length 1d-12) (mapcar (lambda (c) (/ c length)) v))))

(defun %cross (a b)
  (destructuring-bind (ax ay az) a
    (destructuring-bind (bx by bz) b
      (list (- (* ay bz) (* az by))
            (- (* az bx) (* ax bz))
            (- (* ax by) (* ay bx))))))

(defparameter *ocs-point-entity-kinds*
  '("CIRCLE" "ARC" "TEXT" "ATTRIB" "ATTDEF" "INSERT" "SHAPE" "SOLID" "TRACE")
  "The entity kinds whose group 10 is in OCS coordinates.")

(defun builtin-vl-ucs-entity (object)
  (when (null object)
    (return-from builtin-vl-ucs-entity nil))
  (let* ((host (current-evaluation-host))
         (ename (if (typep object 'autolisp-vla-object)
                    (host-vlax-vla-object->ename host object)
                    (require-ename object "VL-UCS-ENTITY")))
         (data (host-entget host ename nil))
         (kind (let ((k (%group data 0)))
                 (string-upcase (if (typep k 'autolisp-string) (autolisp-string-value k) (or k "")))))
         (normal (or (%unit (mapcar (lambda (c) (coerce c 'double-float))
                                    (or (%group data 210) '(0 0 1))))
                     '(0d0 0d0 1d0)))
         (start (%group data 10)))
    (unless (consp start)
      (return-from builtin-vl-ucs-entity nil))
    (let* ((start (mapcar (lambda (c) (coerce c 'double-float))
                          (if (= (length start) 2) (append start '(0)) start)))
           (axes (%normal-axes normal)))
      (cond
        ((string= kind "LINE")
         (let* ((end (mapcar (lambda (c) (coerce c 'double-float))
                             (or (%group data 11) start)))
                (xdir (%unit (mapcar #'- end start)))
                (ydir (and xdir (%unit (%cross normal xdir)))))
           (if ydir
               (%change-ucs start xdir ydir)
               (%change-ucs start (first axes) (second axes)))))
        (t
         (let* ((ocs-p (member kind *ocs-point-entity-kinds* :test #'string=))
                (origin (if ocs-p (%ocs->wcs start (first axes) (second axes) normal) start))
                (rotation (let ((r (%group data 50)))
                            (if (and (realp r)
                                     (member kind '("TEXT" "ATTRIB" "ATTDEF" "INSERT" "SHAPE")
                                             :test #'string=))
                                r 0)))
                (c (cos rotation)) (s (sin rotation))
                (xdir (mapcar (lambda (x y) (+ (* c x) (* s y))) (first axes) (second axes)))
                (ydir (mapcar (lambda (x y) (- (* c y) (* s x))) (first axes) (second axes))))
           (%change-ucs origin xdir ydir)))))))

(defun core-builtins ()
  (append
   (list
   (make-core-builtin-subr "TYPE" #'autolisp-type)
   (make-core-builtin-subr "NULL" #'autolisp-null)
   (make-core-builtin-subr "NOT" #'autolisp-not)
   (make-core-builtin-subr "ATOM" #'autolisp-atom)
   (make-core-builtin-subr "VL-SYMBOLP" #'autolisp-vl-symbolp)
   (make-core-builtin-subr "VL-SYMBOL-NAME" #'builtin-vl-symbol-name)
   (make-core-builtin-subr "VL-SYMBOL-VALUE" #'builtin-vl-symbol-value)
   (make-core-builtin-subr "VL-BB-REF" #'builtin-vl-bb-ref)
   (make-core-builtin-subr "VL-BB-SET" #'builtin-vl-bb-set)
   (make-core-builtin-subr "VL-PROPAGATE" #'builtin-vl-propagate)
   (make-core-builtin-subr "VL-DOC-REF" #'builtin-vl-doc-ref)
   (make-core-builtin-subr "VL-DOC-SET" #'builtin-vl-doc-set)
   (make-core-builtin-subr "VL-DOC-EXPORT" #'builtin-vl-doc-export)
   (make-core-builtin-subr "VL-DOC-IMPORT" #'builtin-vl-doc-import)
   (make-core-builtin-subr "MAPCAR" #'builtin-mapcar)
   (make-core-builtin-subr "APPLY" #'builtin-apply)
   (make-core-builtin-subr "FUNCALL" #'builtin-funcall)
   (make-core-builtin-subr "EVAL" #'builtin-eval)
   (make-core-builtin-subr "EQ" #'builtin-eq)
   (make-core-builtin-subr "EQUAL" #'builtin-equal)
   (make-core-builtin-subr "ERROR" #'builtin-error)
   ;; Phase 7 — math
   (make-core-builtin-subr "SQRT" #'builtin-sqrt)
   (make-core-builtin-subr "EXP" #'builtin-exp)
   (make-core-builtin-subr "LOG" #'builtin-log)
   (make-core-builtin-subr "LOG10" #'builtin-log10)
   (make-core-builtin-subr "SIN" #'builtin-sin)
   (make-core-builtin-subr "COS" #'builtin-cos)
   (make-core-builtin-subr "TAN" #'builtin-tan)
   (make-core-builtin-subr "SINH" #'builtin-sinh)
   (make-core-builtin-subr "COSH" #'builtin-cosh)
   (make-core-builtin-subr "TANH" #'builtin-tanh)
   (make-core-builtin-subr "ATANH" #'builtin-atanh)
   (make-core-builtin-subr "POWER" #'builtin-power)
   (make-core-builtin-subr "VL-NANP" #'builtin-vl-nanp)
   (make-core-builtin-subr "VL-INFP" #'builtin-vl-infp)
   (make-core-builtin-subr "POSITION" #'builtin-position)
   (make-core-builtin-subr "VL-REMOVE" #'builtin-vl-remove)
   (make-core-builtin-subr "STRING-SPLIT" #'builtin-vl-string-split)
   (make-core-builtin-subr "VL-STRING-SPLIT" #'builtin-vl-string-split)
   (make-core-builtin-subr "ASIN" #'builtin-asin)
   (make-core-builtin-subr "ACOS" #'builtin-acos)
   (make-core-builtin-subr "ATAN" #'builtin-atan)
   (make-core-builtin-subr "EXPT" #'builtin-expt)
   (make-core-builtin-subr "MOD" #'builtin-mod)
   (make-core-builtin-subr "FLOOR" #'builtin-floor)
   (make-core-builtin-subr "CEILING" #'builtin-ceiling)
   (make-core-builtin-subr "ROUND" #'builtin-round)
   (make-core-builtin-subr "RANDOM" #'builtin-random)
   ;; Phase 7 — bitwise
   (make-core-builtin-subr "LOGXOR" #'builtin-logxor)
   (make-core-builtin-subr "BOOLE" #'builtin-boole)
   ;; Phase 7 — list
   (make-core-builtin-subr "VL-LIST-LENGTH" #'builtin-vl-list-length)
   (make-core-builtin-subr "VL-POSITION" #'builtin-vl-position)
   (make-core-builtin-subr "REMOVE" #'builtin-remove)
   (make-core-builtin-subr "ACONS" #'builtin-acons)
   (make-core-builtin-subr "ATAN2" #'builtin-atan2)
   (make-core-builtin-subr "CONSP" #'builtin-consp)
   (make-core-builtin-subr "NCONC" #'builtin-nconc)
   (make-core-builtin-subr "SYMBOLP" #'builtin-symbolp)
   (make-core-builtin-subr "SYMBOL-NAME" #'builtin-symbol-name)
   (make-core-builtin-subr "SYMBOL-FUNCTION" #'builtin-symbol-function)
   (make-core-builtin-subr "GENSYM" #'builtin-gensym)
   (make-core-builtin-subr "VL-SORT" #'builtin-vl-sort)
   (make-core-builtin-subr "VL-SORT-I" #'builtin-vl-sort-i)
   ;; Express Tools string-list sort — a pure builtin, not an M6 stub.
   (make-core-builtin-subr "ACAD_STRLSORT" #'builtin-acad-strlsort)
   ;; Phase 7 — geometry
   (make-core-builtin-subr "DISTANCE" #'builtin-distance)
   (make-core-builtin-subr "ANGLE" #'builtin-angle)
   (make-core-builtin-subr "POLAR" #'builtin-polar)
   (make-core-builtin-subr "INTERS" #'builtin-inters)
   ;; Phase 7 — string / conversion
   (make-core-builtin-subr "ITOA" #'builtin-itoa)
   (make-core-builtin-subr "RTOS" #'%call-rtos)
   (make-core-builtin-subr "ANGTOS" #'%call-angtos)
   (make-core-builtin-subr "DISTOF" #'%call-distof)
   (make-core-builtin-subr "ANGTOF" #'%call-angtof)
   (make-core-builtin-subr "SNVALID" #'builtin-snvalid)
   (make-core-builtin-subr "GRTEXT" #'builtin-grtext)
   (make-core-builtin-subr "WCMATCH" #'builtin-wcmatch)
   (make-core-builtin-subr "XSTRCASE" #'builtin-xstrcase)
   ;; Phase 7 — predicate / introspection
   (make-core-builtin-subr "ATOMS-FAMILY" #'builtin-atoms-family)
   ;; Phase 7 — help / tracing (headless stubs)
   (make-core-builtin-subr "SETFUNHELP" #'builtin-setfunhelp)
   (make-core-builtin-subr "INITCOMMANDVERSION" #'builtin-initcommandversion)
   ;; clautolisp-only: surface the per-binding doc captured by
   ;; eval-defun-form / eval-setq-form from a preceding ;|…|; block
   ;; comment in the source (source-aware-defun-documentation).
   (make-core-builtin-subr "CLAUTOLISP-DOCUMENTATION"
                           #'builtin-clautolisp-documentation)
   (make-core-builtin-subr "CLAUTOLISP-DOCUMENTATION-KIND"
                           #'builtin-clautolisp-documentation-kind)
   (make-core-builtin-subr "VL-BT" #'builtin-vl-bt)
   (make-core-builtin-subr "VL-BT-ON" #'builtin-vl-bt-on)
   (make-core-builtin-subr "VL-BT-OFF" #'builtin-vl-bt-off)
   ;; Phase 10 — entity API (thin wrappers over the HAL)
   (make-core-builtin-subr "ENTGET"   #'builtin-entget)
   (make-core-builtin-subr "ENTMOD"   #'builtin-entmod)
   (make-core-builtin-subr "ENTMAKE"  #'builtin-entmake)
   (make-core-builtin-subr "ENTMAKEX" #'builtin-entmakex)
   (make-core-builtin-subr "ENTDEL"   #'builtin-entdel)
   (make-core-builtin-subr "ENTUPD"   #'builtin-entupd)
   (make-core-builtin-subr "ENTLAST"  #'builtin-entlast)
   (make-core-builtin-subr "ENTNEXT"  #'builtin-entnext)
   (make-core-builtin-subr "HANDENT"  #'builtin-handent)
   ;; Phase 11 — selection sets, table walkers, sysvars
   (make-core-builtin-subr "SSGET"      #'builtin-ssget)
   (make-core-builtin-subr "ENTSEL"     #'builtin-entsel)
   (make-core-builtin-subr "NENTSEL"    #'builtin-nentsel)
   (make-core-builtin-subr "NENTSELP"   #'builtin-nentselp)
   (make-core-builtin-subr "SSADD"      #'builtin-ssadd)
   (make-core-builtin-subr "SSDEL"      #'builtin-ssdel)
   (make-core-builtin-subr "SSNAME"     #'builtin-ssname)
  (make-core-builtin-subr "SSNAMEX"    #'builtin-ssnamex)
   (make-core-builtin-subr "SSLENGTH"   #'builtin-sslength)
   (make-core-builtin-subr "SSMEMB"     #'builtin-ssmemb)
   (make-core-builtin-subr "SSGETFIRST" #'builtin-ssgetfirst)
   (make-core-builtin-subr "SSSETFIRST" #'builtin-sssetfirst)
   (make-core-builtin-subr "TBLSEARCH"  #'builtin-tblsearch)
   (make-core-builtin-subr "TBLNEXT"    #'builtin-tblnext)
   (make-core-builtin-subr "TBLOBJNAME" #'builtin-tblobjname)
   ;; Named-object dictionaries + registered applications.
   (make-core-builtin-subr "NAMEDOBJDICT" #'builtin-namedobjdict)
   (make-core-builtin-subr "DICTSEARCH"   #'builtin-dictsearch)
   (make-core-builtin-subr "DICTNEXT"     #'builtin-dictnext)
   (make-core-builtin-subr "DICTADD"      #'builtin-dictadd)
   (make-core-builtin-subr "DICTREMOVE"   #'builtin-dictremove)
   (make-core-builtin-subr "DICTRENAME"   #'builtin-dictrename)
   (make-core-builtin-subr "DICTOBJNAME"  #'builtin-dictobjname)
   (make-core-builtin-subr "REGAPP"       #'builtin-regapp)
   (make-core-builtin-subr "XDSIZE"       #'builtin-xdsize)
   (make-core-builtin-subr "XDROOM"       #'builtin-xdroom)
   (make-core-builtin-subr "GETCNAME"   #'builtin-getcname)
   (make-core-builtin-subr "CLAL-READ-PGP"        #'builtin-clal-read-pgp)
   (make-core-builtin-subr "CLAL-LOAD-PGP"        #'builtin-clal-load-pgp)
   (make-core-builtin-subr "CLAL-COMMAND-ALIAS"   #'builtin-clal-command-alias)
   (make-core-builtin-subr "CLAL-COMMAND-ALIASES" #'builtin-clal-command-aliases)
   (make-core-builtin-subr "CLAL-OPTION-KEYWORDS" #'builtin-clal-option-keywords)
   (make-core-builtin-subr "CLAL-OPTION-KEYWORD"  #'builtin-clal-option-keyword)
   (make-core-builtin-subr "CLAL-INTERNATIONAL-OPTION-KEYWORD"
                           #'builtin-clal-international-option-keyword)
   (make-core-builtin-subr "GETVAR"     #'builtin-getvar)
   (make-core-builtin-subr "SETVAR"     #'builtin-setvar)
   ;; clautolisp exit-status channel: autolisp-set-status keeps the CAD
   ;; bootstrap name (portable C:MAIN); autolisp-status is the native
   ;; reader. See autolisp-set-status-and-quit-status.issue.
   (make-core-builtin-subr "AUTOLISP-SET-STATUS" #'builtin-autolisp-set-status)
   (make-core-builtin-subr "AUTOLISP-STATUS"     #'builtin-autolisp-status)
   ;; clautolisp extensions (CLAL-*): not documented by Autodesk or
   ;; Bricsys; see autolisp-spec §16 ~clautolisp Extensions~.
   (make-core-builtin-subr "CLAL-COMMAND-LOG"    #'builtin-clal-command-log)
   (make-core-builtin-subr "CLAL-SYSVAR-LIST"    #'builtin-clal-sysvar-list)
   (make-core-builtin-subr "CLAL-SYSVAR-APROPOS" #'builtin-clal-sysvar-apropos)
   (make-core-builtin-subr "CLAL-SYSTEM-CODEPAGE"     #'builtin-clal-system-codepage)
   (make-core-builtin-subr "CLAL-DRAWING-CODEPAGE"    #'builtin-clal-drawing-codepage)
   (make-core-builtin-subr "CLAL-CODEPAGE-MISMATCH-P" #'builtin-clal-codepage-mismatch-p)
   (make-core-builtin-subr "CLAL-LOAD-ALDO-CONFIGURATION" #'builtin-clal-load-aldo-configuration)
   (make-core-builtin-subr "CLAL-SAVE-ALDO-CONFIGURATION" #'builtin-clal-save-aldo-configuration)
   (make-core-builtin-subr "CLAL-BREAK"            #'builtin-clal-break)
   (make-core-builtin-subr "CLAL-INVOKE-DEBUGGER"  #'builtin-clal-invoke-debugger)
   (make-core-builtin-subr "CLAL-OPTIMIZATION"     #'builtin-clal-optimization)
   (make-core-builtin-subr "CLAL-OPTIMIZE"         #'builtin-clal-optimize)
   (make-core-builtin-subr "CLAL-COMPILE"          #'builtin-clal-compile)
   (make-core-builtin-subr "CLAL-COMPILE-FILE"     #'builtin-clal-compile-file)
   (make-core-builtin-subr "CLAL-COMPILE-SYSTEM"   #'builtin-clal-compile-system)
   (make-core-builtin-subr "CLAL-DEFINE-DEBUGGER-COMMAND" #'builtin-clal-define-debugger-command)
   (make-core-builtin-subr "CLAL-DEFINE-COMMAND" #'builtin-clal-define-command)
   (make-core-builtin-subr "CLAL-BINDING"          #'builtin-clal-binding)
   (make-core-builtin-subr "CLAL-REMOVE-BINDING"   #'builtin-clal-remove-binding)
   (make-core-builtin-subr "CLAL-BINDING-LOOKUP"   #'builtin-clal-binding-lookup)
   (make-core-builtin-subr "CLAL-MAP-BINDINGS"     #'builtin-clal-map-bindings)
   (make-core-builtin-subr "CLAL-DEFINE-UI-COMMAND" #'builtin-clal-define-ui-command)
   (make-core-builtin-subr "CLAL-MAKE-FRAME"       #'builtin-clal-make-frame)
   (make-core-builtin-subr "CLAL-FRAME-LIST"       #'builtin-clal-frame-list)
   (make-core-builtin-subr "CLAL-SELECTED-FRAME"   #'builtin-clal-selected-frame)
   (make-core-builtin-subr "CLAL-SELECT-FRAME"     #'builtin-clal-select-frame)
   (make-core-builtin-subr "CLAL-DELETE-FRAME"     #'builtin-clal-delete-frame)
   (make-core-builtin-subr "CLAL-FRAME-NAME"       #'builtin-clal-frame-name)
   (make-core-builtin-subr "CLAL-MAKE-WINDOW"      #'builtin-clal-make-window)
   (make-core-builtin-subr "CLAL-WINDOW-LIST"      #'builtin-clal-window-list)
   (make-core-builtin-subr "CLAL-SELECTED-WINDOW"  #'builtin-clal-selected-window)
   (make-core-builtin-subr "CLAL-SELECT-WINDOW"    #'builtin-clal-select-window)
   (make-core-builtin-subr "CLAL-DELETE-WINDOW"    #'builtin-clal-delete-window)
   (make-core-builtin-subr "CLAL-SET-WINDOW-NAME"  #'builtin-clal-set-window-name)
   (make-core-builtin-subr "CLAL-SET-FRAME-NAME"   #'builtin-clal-set-frame-name)
   (make-core-builtin-subr "CLAL-FRAME-WIDTH"      #'builtin-clal-frame-width)
   (make-core-builtin-subr "CLAL-FRAME-HEIGHT"     #'builtin-clal-frame-height)
   (make-core-builtin-subr "CLAL-SET-FRAME-WIDTH"  #'builtin-clal-set-frame-width)
   (make-core-builtin-subr "CLAL-SET-FRAME-HEIGHT" #'builtin-clal-set-frame-height)
   (make-core-builtin-subr "CLAL-FRAME-DEVICE"     #'builtin-clal-frame-device)
   (make-core-builtin-subr "CLAL-FRAME-MINIBUFFER" #'builtin-clal-frame-minibuffer)
   (make-core-builtin-subr "CLAL-TERMINAL-DEVICE-SUPPORTS-VDT-P" #'builtin-clal-terminal-device-supports-vdt-p)
   (make-core-builtin-subr "CLAL-WINDOW-NAME"      #'builtin-clal-window-name)
   (make-core-builtin-subr "CLAL-DEFINE-FACE"      #'builtin-clal-define-face)
   (make-core-builtin-subr "CLAL-FACE-PARAMETERS"  #'builtin-clal-face-parameters)
   (make-core-builtin-subr "CLAL-LIST-FACES"       #'builtin-clal-list-faces)
   (make-core-builtin-subr "CLAL-CLEAR-WINDOW"     #'builtin-clal-clear-window)
   (make-core-builtin-subr "CLAL-MOVE-CURSOR-TO"   #'builtin-clal-move-cursor-to)
   (make-core-builtin-subr "CLAL-WINDOW-PUT"       #'builtin-clal-window-put)
   (make-core-builtin-subr "CLAL-CALL-WITH-TEMP-WINDOW" #'builtin-clal-call-with-temp-window)
   (make-core-builtin-subr "CLAL-LIST-INTERACTOR-NAMES" #'builtin-clal-list-interactor-names)
   (make-core-builtin-subr "CLAL-DRIBBLE"          #'builtin-clal-dribble)
   (make-core-builtin-subr "CLAL-NAV-FUNCTION"     #'builtin-clal-nav-function)
   (make-core-builtin-subr "CLAL-NAV-FILE"         #'builtin-clal-nav-file)
   (make-core-builtin-subr "CLAL-NAV-DIRECTORY"    #'builtin-clal-nav-directory)
   (make-core-builtin-subr "CLAL-SELECT-FILE"      #'builtin-clal-select-file)
   (make-core-builtin-subr "CLAL-INSPECT"              #'builtin-clal-inspect)
   (make-core-builtin-subr "CLAL-SEDIT"                #'builtin-clal-sedit)
   (make-core-builtin-subr "CLAL-CLIPBOARD-PUT-TEXT"   #'builtin-clal-clipboard-put-text)
   (make-core-builtin-subr "CLAL-CLIPBOARD-GET-TEXT"   #'builtin-clal-clipboard-get-text)
   (make-core-builtin-subr "CLAL-CLIPBOARD-COPY-SEXP"  #'builtin-clal-clipboard-copy-sexp)
   (make-core-builtin-subr "CLAL-CLIPBOARD-PASTE-SEXP" #'builtin-clal-clipboard-paste-sexp)
   (make-core-builtin-subr "CLAL-FILE-ENCODING"       #'builtin-clal-file-encoding)
   (make-core-builtin-subr "CLAL-SUPPRESS-ENC-DIAGNOSTIC" #'builtin-clal-suppress-enc-diagnostic)
   (make-core-builtin-subr "CLAL-ENABLE-ENC-DIAGNOSTIC"   #'builtin-clal-enable-enc-diagnostic)
   (make-core-builtin-subr "CLAL-LINT-ENCODING-EXTENSIONS" #'builtin-clal-lint-encoding-extensions)
   (make-core-builtin-subr "CLAL-MODULE-EXTENSION" #'builtin-clal-module-extension)
   ;; Phase 12 — headless interaction channel (PROMPT is registered
   ;; once already as a *standard-output* writer; we keep that)
   (make-core-builtin-subr "INITGET"    #'builtin-initget)
   (make-core-builtin-subr "GETSTRING"  #'builtin-getstring)
   (make-core-builtin-subr "GETINT"     #'builtin-getint)
   (make-core-builtin-subr "GRREAD"     #'builtin-grread)
   (make-core-builtin-subr "GETREAL"    #'builtin-getreal)
   (make-core-builtin-subr "GETPOINT"   #'builtin-getpoint)
   (make-core-builtin-subr "GETCORNER"  #'builtin-getcorner)
   (make-core-builtin-subr "GETDIST"    #'builtin-getdist)
   (make-core-builtin-subr "GETANGLE"   #'builtin-getangle)
   (make-core-builtin-subr "GETORIENT"  #'builtin-getorient)
   (make-core-builtin-subr "GETKWORD"   #'builtin-getkword)
   ;; Phase 13 — COM bridge (vlax-* + safearray + variant)
   (make-core-builtin-subr "VLAX-CREATE-OBJECT"           #'builtin-vlax-create-object)
   (make-core-builtin-subr "VLAX-GET-OBJECT"              #'builtin-vlax-get-object)
   (make-core-builtin-subr "VLAX-GET-OR-CREATE-OBJECT"    #'builtin-vlax-get-or-create-object)
   (make-core-builtin-subr "VLAX-RELEASE-OBJECT"          #'builtin-vlax-release-object)
   (make-core-builtin-subr "VLAX-OBJECT-RELEASED-P"       #'builtin-vlax-object-released-p)
   (make-core-builtin-subr "VLAX-GET-PROPERTY"            #'builtin-vlax-get-property)
   (make-core-builtin-subr "VLAX-PUT-PROPERTY"            #'builtin-vlax-put-property)
   (make-core-builtin-subr "VLAX-INVOKE-METHOD"           #'builtin-vlax-invoke-method)
   (make-core-builtin-subr "VLAX-INVOKE"                  #'builtin-vlax-invoke)
   (make-core-builtin-subr "VLAX-GET"                     #'builtin-vlax-get)
   (make-core-builtin-subr "VLAX-PUT"                     #'builtin-vlax-put)
   (make-core-builtin-subr "VLAX-GET-ACAD-OBJECT"         #'builtin-vlax-get-acad-object)
   (make-core-builtin-subr "VLAX-2D-POINT"                #'builtin-vlax-2d-point)
   (make-core-builtin-subr "VLAX-3D-POINT"                #'builtin-vlax-3d-point)
   (make-core-builtin-subr "VLAX-TMATRIX"                 #'builtin-vlax-tmatrix)
   (make-core-builtin-subr "VLAX-SAFEARRAY-GET-DIM"       #'builtin-vlax-safearray-get-dim)
   (make-core-builtin-subr "VLAX-SAFEARRAY-VALUE"         #'builtin-vlax-safearray-value)
   (make-core-builtin-subr "VLAX-ENAME->VLA-OBJECT"       #'builtin-vlax-ename->vla-object)
   (make-core-builtin-subr "VLAX-VLA-OBJECT->ENAME"       #'builtin-vlax-vla-object->ename)
   (make-core-builtin-subr "VLAX-ERASED-P"                #'builtin-vlax-erased-p)
   (make-core-builtin-subr "VLAX-TYPEINFO-AVAILABLE-P"    #'builtin-vlax-typeinfo-available-p)
   (make-core-builtin-subr "VLAX-READ-ENABLED-P"          #'builtin-vlax-read-enabled-p)
   (make-core-builtin-subr "VLAX-WRITE-ENABLED-P"         #'builtin-vlax-write-enabled-p)
   (make-core-builtin-subr "VLAX-IMPORT-TYPE-LIBRARY"     #'builtin-vlax-import-type-library)
   (make-core-builtin-subr "VLAX-DUMP-OBJECT"             #'builtin-vlax-dump-object)
   (make-core-builtin-subr "VLAX-LDATA-PUT"               #'builtin-vlax-ldata-put)
   (make-core-builtin-subr "VLAX-LDATA-GET"               #'builtin-vlax-ldata-get)
   (make-core-builtin-subr "VLAX-LDATA-DELETE"            #'builtin-vlax-ldata-delete)
   (make-core-builtin-subr "VLAX-LDATA-LIST"              #'builtin-vlax-ldata-list)
   (make-core-builtin-subr "VLAX-LDATA-TEST"              #'builtin-vlax-ldata-test)
   (make-core-builtin-subr "VLAX-MACHINE-PRODUCT-KEY"     #'builtin-vlax-machine-product-key)
   (make-core-builtin-subr "VLAX-USER-PRODUCT-KEY"        #'builtin-vlax-user-product-key)
   (make-core-builtin-subr "VLAX-PRODUCT-KEY"             #'builtin-vlax-product-key)
   (make-core-builtin-subr "VLAX-ADD-CMD"                 #'builtin-vlax-add-cmd)
   (make-core-builtin-subr "VLAX-REMOVE-CMD"              #'builtin-vlax-remove-cmd)
   (make-core-builtin-subr "VLAX-QUEUEEXPR"               #'builtin-vlax-queueexpr)
   (make-core-builtin-subr "VLAX-CURVE-GETSTARTPOINT"     #'builtin-vlax-curve-getstartpoint)
   (make-core-builtin-subr "VLAX-CURVE-GETENDPOINT"       #'builtin-vlax-curve-getendpoint)
   (make-core-builtin-subr "VLAX-CURVE-GETSTARTPARAM"     #'builtin-vlax-curve-getstartparam)
   (make-core-builtin-subr "VLAX-CURVE-GETENDPARAM"       #'builtin-vlax-curve-getendparam)
   (make-core-builtin-subr "VLAX-CURVE-GETPOINTATPARAM"   #'builtin-vlax-curve-getpointatparam)
   (make-core-builtin-subr "VLAX-CURVE-GETPOINTATDIST"    #'builtin-vlax-curve-getpointatdist)
   (make-core-builtin-subr "VLAX-CURVE-GETPARAMATPOINT"   #'builtin-vlax-curve-getparamatpoint)
   (make-core-builtin-subr "VLAX-CURVE-GETPARAMATDIST"    #'builtin-vlax-curve-getparamatdist)
   (make-core-builtin-subr "VLAX-CURVE-GETDISTATPARAM"    #'builtin-vlax-curve-getdistatparam)
   (make-core-builtin-subr "VLAX-CURVE-GETDISTATPOINT"    #'builtin-vlax-curve-getdistatpoint)
   (make-core-builtin-subr "VLAX-CURVE-GETFIRSTDERIV"     #'builtin-vlax-curve-getfirstderiv)
   (make-core-builtin-subr "VLAX-CURVE-GETSECONDDERIV"    #'builtin-vlax-curve-getsecondderiv)
   (make-core-builtin-subr "VLAX-CURVE-GETCLOSESTPOINTTO" #'builtin-vlax-curve-getclosestpointto)
   (make-core-builtin-subr "VLAX-CURVE-GETCLOSESTPOINTTOPROJECTION" #'builtin-vlax-curve-getclosestpointtoprojection)
   (make-core-builtin-subr "VLAX-CURVE-GETAREA"           #'builtin-vlax-curve-getarea)
   (make-core-builtin-subr "VLAX-CURVE-GETPERIMETER"      #'builtin-vlax-curve-getperimeter)
   (make-core-builtin-subr "VLAX-CURVE-ISCLOSED"          #'builtin-vlax-curve-isclosed)
   (make-core-builtin-subr "VLAX-CURVE-ISPERIODIC"        #'builtin-vlax-curve-isperiodic)
   (make-core-builtin-subr "VLAX-CURVE-ISPLANAR"          #'builtin-vlax-curve-isplanar)
   (make-core-builtin-subr "VLAX-MAP-COLLECTION"          #'builtin-vlax-map-collection)
   (make-core-builtin-subr "VLAX-PROPERTY-AVAILABLE-P"    #'builtin-vlax-property-available-p)
   (make-core-builtin-subr "VLAX-METHOD-APPLICABLE-P"     #'builtin-vlax-method-applicable-p)
   (make-core-builtin-subr "VLAX-MAKE-SAFEARRAY"          #'builtin-vlax-make-safearray)
   (make-core-builtin-subr "VLAX-SAFEARRAY-FILL"          #'builtin-vlax-safearray-fill)
   (make-core-builtin-subr "VLAX-SAFEARRAY-PUT-ELEMENT"   #'builtin-vlax-safearray-put-element)
   (make-core-builtin-subr "VLAX-SAFEARRAY-GET-ELEMENT"   #'builtin-vlax-safearray-get-element)
   (make-core-builtin-subr "VLAX-SAFEARRAY->LIST"         #'builtin-vlax-safearray->list)
   (make-core-builtin-subr "VLAX-SAFEARRAY-TYPE"          #'builtin-vlax-safearray-type)
   (make-core-builtin-subr "VLAX-SAFEARRAY-GET-L-BOUND"   #'builtin-vlax-safearray-get-l-bound)
   (make-core-builtin-subr "VLAX-SAFEARRAY-GET-U-BOUND"   #'builtin-vlax-safearray-get-u-bound)
   (make-core-builtin-subr "VLAX-MAKE-VARIANT"            #'builtin-vlax-make-variant)
   (make-core-builtin-subr "VLAX-VARIANT-TYPE"            #'builtin-vlax-variant-type)
   (make-core-builtin-subr "VLAX-VARIANT-VALUE"           #'builtin-vlax-variant-value)
   (make-core-builtin-subr "VLAX-VARIANT-CHANGE-TYPE"     #'builtin-vlax-variant-change-type)
   ;; Phase 14b — reactor (vlr-*) family
   (make-core-builtin-subr "VLR-ACDB-REACTOR"          #'builtin-vlr-acdb-reactor)
   (make-core-builtin-subr "VLR-COMMAND-REACTOR"       #'builtin-vlr-command-reactor)
   (make-core-builtin-subr "VLR-DEEPCLONE-REACTOR"     #'builtin-vlr-deepclone-reactor)
   (make-core-builtin-subr "VLR-DOCUMENT-REACTOR"      #'builtin-vlr-document-reactor)
   (make-core-builtin-subr "VLR-DWG-REACTOR"           #'builtin-vlr-dwg-reactor)
   (make-core-builtin-subr "VLR-DXF-REACTOR"           #'builtin-vlr-dxf-reactor)
   (make-core-builtin-subr "VLR-INSERT-REACTOR"        #'builtin-vlr-insert-reactor)
   (make-core-builtin-subr "VLR-MOUSE-REACTOR"         #'builtin-vlr-mouse-reactor)
   (make-core-builtin-subr "VLR-OBJECT-REACTOR"        #'builtin-vlr-object-reactor)
   (make-core-builtin-subr "VLR-SYSVAR-REACTOR"        #'builtin-vlr-sysvar-reactor)
   (make-core-builtin-subr "VLR-TOOLBAR-REACTOR"       #'builtin-vlr-toolbar-reactor)
   (make-core-builtin-subr "VLR-UNDO-REACTOR"          #'builtin-vlr-undo-reactor)
   (make-core-builtin-subr "VLR-WBLOCK-REACTOR"        #'builtin-vlr-wblock-reactor)
   (make-core-builtin-subr "VLR-WINDOW-REACTOR"        #'builtin-vlr-window-reactor)
   (make-core-builtin-subr "VLR-XREF-REACTOR"          #'builtin-vlr-xref-reactor)
   (make-core-builtin-subr "VLR-DOCMANAGER-REACTOR"    #'builtin-vlr-docmanager-reactor)
   (make-core-builtin-subr "VLR-EDITOR-REACTOR"        #'builtin-vlr-editor-reactor)
   (make-core-builtin-subr "VLR-LINKER-REACTOR"        #'builtin-vlr-linker-reactor)
   (make-core-builtin-subr "VLR-LISP-REACTOR"          #'builtin-vlr-lisp-reactor)
   (make-core-builtin-subr "VLR-MISCELLANEOUS-REACTOR" #'builtin-vlr-miscellaneous-reactor)
   (make-core-builtin-subr "VLR-DOCUMENT"              #'builtin-vlr-document)
   (make-core-builtin-subr "VLR-ADD"                   #'builtin-vlr-add)
   (make-core-builtin-subr "VLR-REMOVE"                #'builtin-vlr-remove)
   (make-core-builtin-subr "VLR-REMOVE-ALL"            #'builtin-vlr-remove-all)
   (make-core-builtin-subr "VLR-DATA"                  #'builtin-vlr-data)
   (make-core-builtin-subr "VLR-DATA-SET"              #'builtin-vlr-data-set)
   (make-core-builtin-subr "VLR-OWNERS"                #'builtin-vlr-owners)
   (make-core-builtin-subr "VLR-OWNER-ADD"             #'builtin-vlr-owner-add)
   (make-core-builtin-subr "VLR-OWNER-REMOVE"          #'builtin-vlr-owner-remove)
   (make-core-builtin-subr "VLR-SET-NOTIFICATION"      #'builtin-vlr-set-notification)
   (make-core-builtin-subr "VLR-NOTIFICATION"          #'builtin-vlr-notification)
   (make-core-builtin-subr "VLR-CURRENT-REACTION-NAME" #'builtin-vlr-current-reaction-name)
   (make-core-builtin-subr "VLR-REACTIONS"             #'builtin-vlr-reactions)
   (make-core-builtin-subr "VLR-REACTION-SET"          #'builtin-vlr-reaction-set)
   (make-core-builtin-subr "VLR-ADDED-P"               #'builtin-vlr-added-p)
   (make-core-builtin-subr "VLR-TYPE"                  #'builtin-vlr-type)
   (make-core-builtin-subr "VLR-TYPES"                 #'builtin-vlr-types)
   (make-core-builtin-subr "VLR-REACTORS"              #'builtin-vlr-reactors)
   (make-core-builtin-subr "VLR-TRACE-REACTION"        #'builtin-vlr-trace-reaction)
   (make-core-builtin-subr "VLR-PERS"                  #'builtin-vlr-pers)
   (make-core-builtin-subr "VLR-PERS-RELEASE"          #'builtin-vlr-pers-release)
   (make-core-builtin-subr "VLR-PERS-LIST"             #'builtin-vlr-pers-list)
   (make-core-builtin-subr "VLR-PERS-P"                #'builtin-vlr-pers-p)
   (make-core-builtin-subr "VLR-PERS-DICTNAME"         #'builtin-vlr-pers-dictname)
   ;; Phase 15a — DCL (Dialog Control Language) builtins
   (make-core-builtin-subr "LOAD_DIALOG"        #'builtin-load-dialog)
   (make-core-builtin-subr "UNLOAD_DIALOG"      #'builtin-unload-dialog)
   (make-core-builtin-subr "NEW_DIALOG"         #'builtin-new-dialog)
   (make-core-builtin-subr "START_DIALOG"       #'builtin-start-dialog)
   (make-core-builtin-subr "DONE_DIALOG"        #'builtin-done-dialog)
   (make-core-builtin-subr "ACTION_TILE"        #'builtin-action-tile)
   (make-core-builtin-subr "SET_TILE"           #'builtin-set-tile)
   (make-core-builtin-subr "GET_TILE"           #'builtin-get-tile)
   (make-core-builtin-subr "GET_ATTR"           #'builtin-get-attr)
   (make-core-builtin-subr "MODE_TILE"          #'builtin-mode-tile)
   (make-core-builtin-subr "CLIENT_DATA_TILE"   #'builtin-client-data-tile)
   (make-core-builtin-subr "DIMX_TILE"          #'builtin-dimx-tile)
   (make-core-builtin-subr "DIMY_TILE"          #'builtin-dimy-tile)
   (make-core-builtin-subr "START_IMAGE"        #'builtin-start-image)
   (make-core-builtin-subr "END_IMAGE"          #'builtin-end-image)
   (make-core-builtin-subr "FILL_IMAGE"         #'builtin-fill-image)
   (make-core-builtin-subr "VECTOR_IMAGE"       #'builtin-vector-image)
   (make-core-builtin-subr "SLIDE_IMAGE"        #'builtin-slide-image)
   (make-core-builtin-subr "START_LIST"         #'builtin-start-list)
   (make-core-builtin-subr "ADD_LIST"           #'builtin-add-list)
   (make-core-builtin-subr "END_LIST"           #'builtin-end-list)
   (make-core-builtin-subr "TERM_DIALOG"        #'builtin-term-dialog)
   (make-core-builtin-subr "VL-EVERY" #'builtin-vl-every)
   (make-core-builtin-subr "VL-MEMBER-IF" #'builtin-vl-member-if)
   (make-core-builtin-subr "VL-MEMBER-IF-NOT" #'builtin-vl-member-if-not)
   (make-core-builtin-subr "VL-REMOVE-IF" #'builtin-vl-remove-if)
   (make-core-builtin-subr "VL-REMOVE-IF-NOT" #'builtin-vl-remove-if-not)
   (make-core-builtin-subr "VL-SOME" #'builtin-vl-some)
   (make-core-builtin-subr "+" #'builtin-+)
   (make-core-builtin-subr "-" #'builtin--)
   (make-core-builtin-subr "*" #'builtin-*)
   (make-core-builtin-subr "/" #'builtin-/)
   (make-core-builtin-subr "1+" #'builtin-1+)
   (make-core-builtin-subr "1-" #'builtin-1-)
   (make-core-builtin-subr "MAX" #'builtin-max)
   (make-core-builtin-subr "MIN" #'builtin-min)
   (make-core-builtin-subr "REM" #'builtin-rem)
   (make-core-builtin-subr "GCD" #'builtin-gcd)
   (make-core-builtin-subr "LCM" #'builtin-lcm)
   (make-core-builtin-subr "~" #'builtin-~)
   (make-core-builtin-subr "LOGAND" #'builtin-logand)
   (make-core-builtin-subr "LOGIOR" #'builtin-logior)
   (make-core-builtin-subr "LSH" #'builtin-lsh)
   (make-core-builtin-subr "STRCAT" #'builtin-strcat)
   (make-core-builtin-subr "STRLEN" #'builtin-strlen)
   (make-core-builtin-subr "SUBSTR" #'builtin-substr)
   (make-core-builtin-subr "STRCASE" #'builtin-strcase)
   (make-core-builtin-subr "VL-STRING-TRIM" #'builtin-vl-string-trim)
   (make-core-builtin-subr "VL-STRING-LEFT-TRIM" #'builtin-vl-string-left-trim)
   (make-core-builtin-subr "VL-STRING-RIGHT-TRIM" #'builtin-vl-string-right-trim)
   (make-core-builtin-subr "VL-STRING-SEARCH" #'builtin-vl-string-search)
   (make-core-builtin-subr "VL-STRING-POSITION" #'builtin-vl-string-position)
   (make-core-builtin-subr "VL-STRING-TRANSLATE" #'builtin-vl-string-translate)
   (make-core-builtin-subr "VL-STRING-SUBST" #'builtin-vl-string-subst)
   (make-core-builtin-subr "VL-STRING-MISMATCH" #'builtin-vl-string-mismatch)
   (make-core-builtin-subr "VL-STRING-ELT" #'builtin-vl-string-elt)
   (make-core-builtin-subr "VL-STRING->LIST" #'builtin-vl-string->list)
   (make-core-builtin-subr "VL-LIST->STRING" #'builtin-vl-list->string)
   (make-core-builtin-subr "ASCII" #'builtin-ascii)
   (make-core-builtin-subr "CHR" #'builtin-chr)
   (make-core-builtin-subr "ATOI" #'builtin-atoi)
   (make-core-builtin-subr "ATOF" #'builtin-atof)
   (make-core-builtin-subr "READ" #'builtin-read)
   (make-core-builtin-subr "LOAD" #'builtin-load)
   (make-core-builtin-subr "AUTOLOAD" #'builtin-autoload)
   (make-core-builtin-subr "OPEN" #'builtin-open)
   (make-core-builtin-subr "CLOSE" #'builtin-close)
   (make-core-builtin-subr "READ-LINE" #'builtin-read-line)
   (make-core-builtin-subr "READ-CHAR" #'builtin-read-char)
   (make-core-builtin-subr "WRITE-LINE" #'builtin-write-line)
   (make-core-builtin-subr "WRITE-CHAR" #'builtin-write-char)
   (make-core-builtin-subr "FINDFILE" #'builtin-findfile)
   (make-core-builtin-subr "FINDTRUSTEDFILE" #'builtin-findtrustedfile)
   (make-core-builtin-subr "VL-DIRECTORY-FILES" #'builtin-vl-directory-files)
   (make-core-builtin-subr "VL-FILE-DIRECTORY-P" #'builtin-vl-file-directory-p)
   (make-core-builtin-subr "VL-FILENAME-BASE" #'builtin-vl-filename-base)
   (make-core-builtin-subr "VL-FILENAME-DIRECTORY" #'builtin-vl-filename-directory)
   (make-core-builtin-subr "VL-FILENAME-EXTENSION" #'builtin-vl-filename-extension)
   (make-core-builtin-subr "VL-FILE-DELETE" #'builtin-vl-file-delete)
   (make-core-builtin-subr "VL-FILE-RENAME" #'builtin-vl-file-rename)
   (make-core-builtin-subr "VL-FILE-SIZE" #'builtin-vl-file-size)
   (make-core-builtin-subr "VL-FILE-SYSTIME" #'builtin-vl-file-systime)
   (make-core-builtin-subr "VL-FILE-COPY" #'builtin-vl-file-copy)
   (make-core-builtin-subr "VL-FILENAME-MKTEMP" #'builtin-vl-filename-mktemp)
   (make-core-builtin-subr "VL-MKDIR" #'builtin-vl-mkdir)
   (make-core-builtin-subr "PRIN1" #'builtin-prin1)
   (make-core-builtin-subr "PRINC" #'builtin-princ)
   (make-core-builtin-subr "PRINT" #'builtin-print)
   (make-core-builtin-subr "TERPRI" #'builtin-terpri)
   (make-core-builtin-subr "PROMPT" #'builtin-prompt)
   (make-core-builtin-subr "EXIT" #'builtin-exit)
   (make-core-builtin-subr "QUIT" #'builtin-quit)
   (make-core-builtin-subr "VL-PRIN1-TO-STRING" #'builtin-vl-prin1-to-string)
   (make-core-builtin-subr "VL-PRINC-TO-STRING" #'builtin-vl-princ-to-string)
   (make-core-builtin-subr "VL-CATCH-ALL-APPLY" #'builtin-vl-catch-all-apply)
   (make-core-builtin-subr "VL-CATCH-ALL-ERROR-P" #'builtin-vl-catch-all-error-p)
   (make-core-builtin-subr "VL-CATCH-ALL-ERROR-MESSAGE"
                           #'builtin-vl-catch-all-error-message)
   (make-core-builtin-subr "VL-CATCH-ALL-ERROR-STACK"
                           #'builtin-vl-catch-all-error-stack)
   (make-core-builtin-subr "VL-EXIT-WITH-ERROR" #'builtin-vl-exit-with-error)
   (make-core-builtin-subr "VL-EXIT-WITH-VALUE" #'builtin-vl-exit-with-value)
   (make-core-builtin-subr "DEFUN-Q-LIST-REF" #'builtin-defun-q-list-ref)
   (make-core-builtin-subr "DEFUN-Q-LIST-SET" #'builtin-defun-q-list-set)
   (make-core-builtin-subr "BOUNDP" #'builtin-boundp)
   (make-core-builtin-subr "CAR" #'builtin-car)
   (make-core-builtin-subr "CDR" #'builtin-cdr)
   (make-core-builtin-subr "CAAR"  #'builtin-caar)
   (make-core-builtin-subr "CADR"  #'builtin-cadr)
   (make-core-builtin-subr "CDAR"  #'builtin-cdar)
   (make-core-builtin-subr "CDDR"  #'builtin-cddr)
   (make-core-builtin-subr "CAAAR" #'builtin-caaar)
   (make-core-builtin-subr "CAADR" #'builtin-caadr)
   (make-core-builtin-subr "CADAR" #'builtin-cadar)
   (make-core-builtin-subr "CADDR" #'builtin-caddr)
   (make-core-builtin-subr "CDAAR" #'builtin-cdaar)
   (make-core-builtin-subr "CDADR" #'builtin-cdadr)
   (make-core-builtin-subr "CDDAR" #'builtin-cddar)
   (make-core-builtin-subr "CDDDR" #'builtin-cdddr)
   (make-core-builtin-subr "CAAAAR" #'builtin-caaaar)
   (make-core-builtin-subr "CAAADR" #'builtin-caaadr)
   (make-core-builtin-subr "CAADAR" #'builtin-caadar)
   (make-core-builtin-subr "CAADDR" #'builtin-caaddr)
   (make-core-builtin-subr "CADAAR" #'builtin-cadaar)
   (make-core-builtin-subr "CADADR" #'builtin-cadadr)
   (make-core-builtin-subr "CADDAR" #'builtin-caddar)
   (make-core-builtin-subr "CADDDR" #'builtin-cadddr)
   (make-core-builtin-subr "CDAAAR" #'builtin-cdaaar)
   (make-core-builtin-subr "CDAADR" #'builtin-cdaadr)
   (make-core-builtin-subr "CDADAR" #'builtin-cdadar)
   (make-core-builtin-subr "CDADDR" #'builtin-cdaddr)
   (make-core-builtin-subr "CDDAAR" #'builtin-cddaar)
   (make-core-builtin-subr "CDDADR" #'builtin-cddadr)
   (make-core-builtin-subr "CDDDAR" #'builtin-cdddar)
   (make-core-builtin-subr "CDDDDR" #'builtin-cddddr)
   (make-core-builtin-subr "CONS" #'builtin-cons)
   (make-core-builtin-subr "LIST" #'builtin-list)
   (make-core-builtin-subr "APPEND" #'builtin-append)
   (make-core-builtin-subr "ASSOC" #'builtin-assoc)
   (make-core-builtin-subr "LENGTH" #'builtin-length)
   (make-core-builtin-subr "NTH" #'builtin-nth)
   (make-core-builtin-subr "REVERSE" #'builtin-reverse)
   (make-core-builtin-subr "LAST" #'builtin-last)
   (make-core-builtin-subr "MEMBER" #'builtin-member)
   (make-core-builtin-subr "SUBST" #'builtin-subst)
   (make-core-builtin-subr "LISTP" #'autolisp-listp)
   (make-core-builtin-subr "VL-CONSP" #'builtin-vl-consp)
   (make-core-builtin-subr "VL-LIST*" #'builtin-vl-list*)
   (make-core-builtin-subr "NUMBERP" #'builtin-numberp)
   (make-core-builtin-subr "=" #'builtin-=)
   (make-core-builtin-subr "/=" #'builtin-/=)
   (make-core-builtin-subr "<" #'builtin-<)
   (make-core-builtin-subr "<=" #'builtin-<=)
   (make-core-builtin-subr ">" #'builtin->)
   (make-core-builtin-subr ">=" #'builtin->=)
   (make-core-builtin-subr "ABS" #'builtin-abs)
   (make-core-builtin-subr "FIX" #'builtin-fix)
   (make-core-builtin-subr "FLOAT" #'builtin-float)
   (make-core-builtin-subr "ZEROP" #'builtin-zerop)
   (make-core-builtin-subr "MINUSP" #'builtin-minusp)
   ;; --- M2 OS / process / filesystem ---
   (make-core-builtin-subr "GETENV"             #'builtin-getenv)
   (make-core-builtin-subr "SETENV"             #'builtin-setenv)
   (make-core-builtin-subr "GETPID"             #'builtin-getpid)
   (make-core-builtin-subr "SLEEP"              #'builtin-sleep)
   (make-core-builtin-subr "GC"                 #'builtin-gc)
   (make-core-builtin-subr "STARTAPP"           #'builtin-startapp)
   (make-core-builtin-subr "VL-GETCURRENTDIR"   #'builtin-vl-getcurrentdir)
   (make-core-builtin-subr "VL-SETCURRENTDIR"   #'builtin-vl-setcurrentdir)
   (make-core-builtin-subr "VL-GETSTARTUPDIR"   #'builtin-vl-getstartupdir)
   (make-core-builtin-subr "VL-RMDIR"           #'builtin-vl-rmdir)
   (make-core-builtin-subr "FNSPLITL"           #'builtin-fnsplitl)
   (make-core-builtin-subr "DOS_CLIPBOARD"      #'builtin-doc-clipboard)
   (make-core-builtin-subr "DOC_CLIPBOARD"      #'builtin-doc-clipboard)
   ;; --- M2 version / inspection ---
   (make-core-builtin-subr "VER"                #'builtin-ver)
   (make-core-builtin-subr "LISP$VERSION"       #'builtin-lisp$version)
   (make-core-builtin-subr "MEM"                #'builtin-mem)
   (make-core-builtin-subr "ALLOC"              #'builtin-alloc)
   (make-core-builtin-subr "HELP"               #'builtin-help)
   ;; --- M2 geometry / math ---
   (make-core-builtin-subr "TRANS"              #'builtin-trans)
   (make-core-builtin-subr "TEXTBOX"            #'builtin-textbox)
   ;; --- M2 CLI no-ops ---
   (make-core-builtin-subr "GRAPHSCR"           #'builtin-graphscr)
   (make-core-builtin-subr "TEXTSCR"            #'builtin-textscr)
   (make-core-builtin-subr "TEXTPAGE"           #'builtin-textpage)
   (make-core-builtin-subr "REDRAW"             #'builtin-redraw)
   (make-core-builtin-subr "SETVIEW"            #'builtin-setview)
   (make-core-builtin-subr "TABLET"             #'builtin-tablet)
   (make-core-builtin-subr "MENUCMD"            #'builtin-menucmd)
   (make-core-builtin-subr "MENUGROUP"          #'builtin-menugroup)
   (make-core-builtin-subr "SHOWHTMLMODALWINDOW"#'builtin-showhtmlmodalwindow)
   ;; --- M2 *error* mode helpers ---
   (make-core-builtin-subr "*PUSH-ERROR-USING-COMMAND*"
                           #'builtin-push-error-using-command)
   (make-core-builtin-subr "*PUSH-ERROR-USING-STACK*"
                           #'builtin-push-error-using-stack)
   (make-core-builtin-subr "*POP-ERROR-MODE*"
                           #'builtin-pop-error-mode)
   ;; --- M3a VLE-* list/predicate/number helpers ---
   (make-core-builtin-subr "VLE-NTH0"          #'builtin-vle-nth0)
   (make-core-builtin-subr "VLE-NTH1"          #'builtin-vle-nth1)
   (make-core-builtin-subr "VLE-NTH2"          #'builtin-vle-nth2)
   (make-core-builtin-subr "VLE-NTH3"          #'builtin-vle-nth3)
   (make-core-builtin-subr "VLE-NTH4"          #'builtin-vle-nth4)
   (make-core-builtin-subr "VLE-NTH5"          #'builtin-vle-nth5)
   (make-core-builtin-subr "VLE-NTH6"          #'builtin-vle-nth6)
   (make-core-builtin-subr "VLE-NTH7"          #'builtin-vle-nth7)
   (make-core-builtin-subr "VLE-NTH8"          #'builtin-vle-nth8)
   (make-core-builtin-subr "VLE-NTH9"          #'builtin-vle-nth9)
   (make-core-builtin-subr "VLE-PUT-NTH"       #'builtin-vle-put-nth)
   (make-core-builtin-subr "VLE-SUBST-NTH"     #'builtin-vle-subst-nth)
   (make-core-builtin-subr "VLE-REMOVE-NTH"    #'builtin-vle-remove-nth)
   (make-core-builtin-subr "VLE-REMOVE-ALL"    #'builtin-vle-remove-all)
   (make-core-builtin-subr "VLE-REMOVE-FIRST"  #'builtin-vle-remove-first)
   (make-core-builtin-subr "VLE-REMOVE-LAST"   #'builtin-vle-remove-last)
   (make-core-builtin-subr "VLE-LIST-SPLIT"    #'builtin-vle-list-split)
   (make-core-builtin-subr "VLE-SUBLIST"       #'builtin-vle-sublist)
   (make-core-builtin-subr "VLE-LIST-DIFF"     #'builtin-vle-list-diff)
   (make-core-builtin-subr "VLE-LIST-INTERSECT" #'builtin-vle-list-intersect)
   (make-core-builtin-subr "VLE-LIST-SUBTRACT" #'builtin-vle-list-subtract)
   (make-core-builtin-subr "VLE-LIST-UNION"    #'builtin-vle-list-union)
   (make-core-builtin-subr "VLE-CDRASSOC"      #'builtin-vle-cdrassoc)
   (make-core-builtin-subr "VLE-CADRASSOC"     #'builtin-vle-cadrassoc)
   (make-core-builtin-subr "VLE-SET-CDRASSOC"  #'builtin-vle-set-cdrassoc)
   (make-core-builtin-subr "VLE-LIST-MASSOC"   #'builtin-vle-list-massoc)
   (make-core-builtin-subr "VLE-APPEND"        #'builtin-vle-append)
   (make-core-builtin-subr "VLE-MEMBER"        #'builtin-vle-member)
   (make-core-builtin-subr "VLE-SEARCH"        #'builtin-vle-search)
   ;; BricsCAD's other names for these (probe-vle-more.lsp, V27.1.07):
   (make-core-builtin-subr "VLE-CASSOC"        #'builtin-vle-cdrassoc)
   (make-core-builtin-subr "VLE-GET-CASSOC"    #'builtin-vle-cdrassoc)
   (make-core-builtin-subr "VLE-GET-CDRASSOC"  #'builtin-vle-cdrassoc)
   (make-core-builtin-subr "VLE-GET-CADRASSOC" #'builtin-vle-cadrassoc)
   (make-core-builtin-subr "VLE-SET-CASSOC"    #'builtin-vle-set-cassoc)
   (make-core-builtin-subr "VLE-FIND"          #'builtin-vle-member)
   (make-core-builtin-subr "VLE-REMOVE-IDX"    #'builtin-vle-remove-nth)
   (make-core-builtin-subr "VLE-REPLACE"       #'builtin-vle-subst-nth)
   (make-core-builtin-subr "VLE-ENTGETOLD"     #'builtin-vle-entget)
   (make-core-builtin-subr "VLE-GETBOUNDINGBOX" #'builtin-vle-getboundingbox)
   (make-core-builtin-subr "VL-SYSVAR-LIST"    #'builtin-vl-sysvar-list)
   (make-core-builtin-subr "VL-SYSVAR-P"       #'builtin-vl-sysvar-p)
   (make-core-builtin-subr "VL-SYSVAR-READ-ONLY-P" #'builtin-vl-sysvar-read-only-p)
   (make-core-builtin-subr "VL-UCS-WORLD"      #'builtin-vl-ucs-world)
   (make-core-builtin-subr "VL-UCS-PREVIOUS"   #'builtin-vl-ucs-previous)
   (make-core-builtin-subr "VL-UCS-VIEW"       #'builtin-vl-ucs-view)
   (make-core-builtin-subr "VL-UCS-ENTITY"     #'builtin-vl-ucs-entity)
   (make-core-builtin-subr "VLE-READ-STRING"   #'builtin-vle-read-string)
   (make-core-builtin-subr "VLE-WRITE-STRING"  #'builtin-vle-write-string)
   (make-core-builtin-subr "VLE-INTEGERP"      #'builtin-vle-integerp)
   (make-core-builtin-subr "VLE-REALP"         #'builtin-vle-realp)
   (make-core-builtin-subr "VLE-NUMBERP"       #'builtin-vle-numberp)
   (make-core-builtin-subr "VLE-STRINGP"       #'builtin-vle-stringp)
   (make-core-builtin-subr "VLE-POINTP"        #'builtin-vle-pointp)
   (make-core-builtin-subr "VLE-ENAMEP"        #'builtin-vle-enamep)
   (make-core-builtin-subr "VLE-PICKSETP"      #'builtin-vle-picksetp)
   (make-core-builtin-subr "VLE-VARIANTP"      #'builtin-vle-variantp)
   (make-core-builtin-subr "VLE-SAFEARRAYP"    #'builtin-vle-safearrayp)
   (make-core-builtin-subr "VLE-VLAOBJECTP"    #'builtin-vle-vlaobjectp)
   (make-core-builtin-subr "VLE-CEILING"       #'builtin-vle-ceiling)
   (make-core-builtin-subr "VLE-FLOOR"         #'builtin-vle-floor)
   (make-core-builtin-subr "VLE-ROUND"         #'builtin-vle-round)
   (make-core-builtin-subr "VLE-ROUNDTO"       #'builtin-vle-roundto)
   (make-core-builtin-subr "VLE-ATOI32"        #'builtin-vle-atoi32)
   (make-core-builtin-subr "VLE-ITOA32"        #'builtin-vle-itoa32)
   (make-core-builtin-subr "VLE-INT64TO32"     #'builtin-vle-int64to32)
   (make-core-builtin-subr "VLE-TAN"           #'builtin-vle-tan)
   ;; --- M3b VLE-VECTOR-* math ---
   (make-core-builtin-subr "VLE-VECTOR-GET"             #'builtin-vle-vector-get)
   (make-core-builtin-subr "VLE-VECTOR-ADD"             #'builtin-vle-vector-add)
   (make-core-builtin-subr "VLE-VECTOR-SUB"             #'builtin-vle-vector-sub)
   (make-core-builtin-subr "VLE-VECTOR-NEGATE"          #'builtin-vle-vector-negate)
   (make-core-builtin-subr "VLE-VECTOR-SCALE"           #'builtin-vle-vector-scale)
   (make-core-builtin-subr "VLE-VECTOR-MIDPOINT"        #'builtin-vle-vector-midpoint)
   (make-core-builtin-subr "VLE-VECTOR-NORMALISE"       #'builtin-vle-vector-normalise)
   (make-core-builtin-subr "VLE-VECTOR-DOTPRODUCT"      #'builtin-vle-vector-dotproduct)
   (make-core-builtin-subr "VLE-VECTOR-CROSSPRODUCT"    #'builtin-vle-vector-crossproduct)
   (make-core-builtin-subr "VLE-VECTOR-ANGLETO"         #'builtin-vle-vector-angleto)
   (make-core-builtin-subr "VLE-VECTOR-ANGLETOREF"      #'builtin-vle-vector-angletoref)
   (make-core-builtin-subr "VLE-VECTOR-LENGTH"          #'builtin-vle-vector-length)
   (make-core-builtin-subr "VLE-VECTOR-LENGTH2D"        #'builtin-vle-vector-length2d)
   (make-core-builtin-subr "VLE-VECTOR-LENGTH2DXZ"      #'builtin-vle-vector-length2dxz)
   (make-core-builtin-subr "VLE-VECTOR-LENGTH2DYZ"      #'builtin-vle-vector-length2dyz)
   (make-core-builtin-subr "VLE-VECTOR-ISUNITLENGTH"    #'builtin-vle-vector-isunitlength)
   (make-core-builtin-subr "VLE-VECTOR-ISEQUAL"         #'builtin-vle-vector-isequal)
   (make-core-builtin-subr "VLE-VECTOR-ISZEROLENGTH"    #'builtin-vle-vector-iszerolength)
   (make-core-builtin-subr "VLE-VECTOR-ISPARALLEL"      #'builtin-vle-vector-isparallel)
   (make-core-builtin-subr "VLE-VECTOR-ISCODIRECTIONAL" #'builtin-vle-vector-iscodirectional)
   (make-core-builtin-subr "VLE-VECTOR-ISPERPENDICULAR" #'builtin-vle-vector-isperpendicular)
   (make-core-builtin-subr "VLE-VECTOR-ISXAXIS"         #'builtin-vle-vector-isxaxis)
   (make-core-builtin-subr "VLE-VECTOR-ISYAXIS"         #'builtin-vle-vector-isyaxis)
   (make-core-builtin-subr "VLE-VECTOR-ISZAXIS"         #'builtin-vle-vector-iszaxis)
   (make-core-builtin-subr "VLE-VECTOR-GETPERPVECTOR"   #'builtin-vle-vector-getperpvector)
   (make-core-builtin-subr "VLE-VECTOR-GETUCS"          #'builtin-vle-vector-getucs)
   (make-core-builtin-subr "VLE-VECTOR-TO2D"            #'builtin-vle-vector-to2d)
   (make-core-builtin-subr "VLE-VECTOR-TO3D"            #'builtin-vle-vector-to3d)
   (make-core-builtin-subr "VLE-VECTOR-GETTOLERANCE"    #'builtin-vle-vector-gettolerance)
   (make-core-builtin-subr "VLE-VECTOR-SETTOLERANCE"    #'builtin-vle-vector-settolerance)
   ;; --- M3c VLE-* string/file/color/misc ---
   (make-core-builtin-subr "VLE-STRING-REPLACE"  #'builtin-vle-string-replace)
   (make-core-builtin-subr "VLE-STRING-SPLIT"    #'builtin-vle-string-split)
   (make-core-builtin-subr "VLE-FILE->LIST"      #'builtin-vle-file->list)
   (make-core-builtin-subr "VLE-FILEP"           #'builtin-vle-filep)
   (make-core-builtin-subr "VLE-FILE-ENCODING"   #'builtin-vle-file-encoding)
   (make-core-builtin-subr "VLE-ACI2RGB"         #'builtin-vle-aci2rgb)
   (make-core-builtin-subr "VLE-RGB2ACI"         #'builtin-vle-rgb2aci)
   (make-core-builtin-subr "VLE-STARTAPP"        #'builtin-vle-startapp)
   (make-core-builtin-subr "VLE-PING-ALIVE"      #'builtin-vle-ping-alive)
   (make-core-builtin-subr "VLE-OPTIMISER"       #'builtin-vle-optimiser)
   (make-core-builtin-subr "VLE-OPTIMIZER"       #'builtin-vle-optimizer)
   (make-core-builtin-subr "VLE-FASTCOM"         #'builtin-vle-fastcom)
   ;; --- M3d VLE-* CAD / COM / UI stubs ---
   (make-core-builtin-subr "VLE-ALERT"               #'builtin-vle-alert)
   (make-core-builtin-subr "VLE-COLLECTION->LIST"    #'builtin-vle-collection->list)
   (make-core-builtin-subr "VLA-COLLECTION->LIST"    #'builtin-vle-collection->list)
   (make-core-builtin-subr "VLE-COMPILE-SHAPE"       #'builtin-vle-compile-shape)
   (make-core-builtin-subr "VLE-CURVE-GETPERIMETER"  #'builtin-vle-curve-getperimeter)
   (make-core-builtin-subr "VLE-DICTIONARY-LIST"     #'builtin-vle-dictionary-list)
   (make-core-builtin-subr "VLE-DICTOBJNAME"         #'builtin-vle-dictobjname)
   (make-core-builtin-subr "VLE-DICTSEARCH"          #'builtin-vle-dictsearch)
   (make-core-builtin-subr "VLE-DISPLAYPAUSE"        #'builtin-vle-displaypause)
   (make-core-builtin-subr "VLE-DISPLAYUPDATE"       #'builtin-vle-displayupdate)
   (make-core-builtin-subr "VLE-EDITTEXTINPLACE"     #'builtin-vle-edittextinplace)
   (make-core-builtin-subr "VLE-ENABLESERVERBUSY"    #'builtin-vle-enableserverbusy)
   (make-core-builtin-subr "VLE-ENAME-VALID"         #'builtin-vle-ename-valid)
   (make-core-builtin-subr "VLE-END-TRANSACTION"     #'builtin-vle-end-transaction)
   (make-core-builtin-subr "VLE-ENTGET"              #'builtin-vle-entget)
   (make-core-builtin-subr "VLE-ENTGET-M"            #'builtin-vle-entget-m)
   (make-core-builtin-subr "VLE-ENTGET-MASSOC"       #'builtin-vle-entget-massoc)
   (make-core-builtin-subr "VLE-ENTMOD"              #'builtin-vle-entmod)
   (make-core-builtin-subr "VLE-ENTMOD-M"            #'builtin-vle-entmod-m)
   ;; The same function as VLE-GETBOUNDINGBOX on BricsCAD V27.1.07: same
   ;; boxes, and its errors name vle-getboundingbox (probe-vle-entget.lsp).
   (make-core-builtin-subr "VLE-GETGEOMEXTENTS"      #'builtin-vle-getboundingbox)
   (make-core-builtin-subr "VLE-HIDEPROMPTMENU"      #'builtin-vle-hidepromptmenu)
   (make-core-builtin-subr "VLE-SHOWPROMPTMENU"      #'builtin-vle-showpromptmenu)
   (make-core-builtin-subr "VLE-IS-CURVE"            #'builtin-vle-is-curve)
   (make-core-builtin-subr "VLE-LICENSELEVEL"        #'builtin-vle-licenselevel)
   (make-core-builtin-subr "VLE-LISPINSTALL"         #'builtin-vle-lispinstall)
   (make-core-builtin-subr "VLE-LISPVERSION"         #'builtin-vle-lispversion)
   (make-core-builtin-subr "VLE-SAFEARRAY->LIST"     #'builtin-vle-safearray->list)
   (make-core-builtin-subr "VLE-SELECTIONSET->LIST"  #'builtin-vle-selectionset->list)
   (make-core-builtin-subr "VLE-START-TRANSACTION"   #'builtin-vle-start-transaction)
   (make-core-builtin-subr "VLE-SUNID"               #'builtin-vle-sunid)
   (make-core-builtin-subr "VLE-FILENAME"            #'builtin-vle-filename)
   (make-core-builtin-subr "VLE-TABLE-LIST"          #'builtin-vle-table-list)
   (make-core-builtin-subr "VLE-TABLE-LIST-ALL"      #'builtin-vle-table-list-all)
   (make-core-builtin-subr "VLE-TBLSEARCH"           #'builtin-vle-tblsearch)
   ;; --- M4 VLISP-* IDE stubs ---
   (make-core-builtin-subr "VLISP-COMPILE"           #'builtin-vlisp-compile)
   (make-core-builtin-subr "VLISP-EXPORT-SYMBOL"     #'builtin-vlisp-export-symbol)
   (make-core-builtin-subr "VLISP-IMPORT-SYMBOL"     #'builtin-vlisp-import-symbol)
   (make-core-builtin-subr "VLISP-IMPORT-EXSUBRS"    #'builtin-vlisp-import-exsubrs)
   (make-core-builtin-subr "VLISP-OPTIMIZER"         #'builtin-vlisp-optimizer)
   ;; --- M5 core/misc rest ---
   ;; native
   (make-core-builtin-subr "VL-INIT"                 #'builtin-vl-init)
   (make-core-builtin-subr "VL-LOAD-COM"             #'builtin-vl-load-com)
   (make-core-builtin-subr "VL-LOAD-REACTORS"        #'builtin-vl-load-reactors)
   (make-core-builtin-subr "VL-LOAD-ALL"             #'builtin-vl-load-all)
   (make-core-builtin-subr "VL-ENABLE-USER-CANCEL"   #'builtin-vl-enable-user-cancel)
   (make-core-builtin-subr "LAYOUTLIST"              #'builtin-layoutlist)
   (make-core-builtin-subr "ACDIMENABLEUPDATE"       #'builtin-acdimenableupdate)
   (make-core-builtin-subr "VPORTS"                  #'builtin-vports)
   ;; session-state (registry + cfg)
   (make-core-builtin-subr "VL-REGISTRY-READ"        #'builtin-vl-registry-read)
   (make-core-builtin-subr "VL-REGISTRY-WRITE"       #'builtin-vl-registry-write)
   (make-core-builtin-subr "VL-REGISTRY-DELETE"      #'builtin-vl-registry-delete)
   (make-core-builtin-subr "VL-REGISTRY-DESCENDENTS" #'builtin-vl-registry-descendents)
   (make-core-builtin-subr "GETCFG"                  #'builtin-getcfg)
   (make-core-builtin-subr "SETCFG"                  #'builtin-setcfg)
   (make-core-builtin-subr "ARXLOAD"                 #'builtin-arxload)
   (make-core-builtin-subr "ARXUNLOAD"               #'builtin-arxunload)
   (make-core-builtin-subr "CVUNIT"                  #'builtin-cvunit)
   ;; misc stubs
   (make-core-builtin-subr "ADS"                     #'builtin-ads)
   (make-core-builtin-subr "INITDIA"                 #'builtin-initdia)
   (make-core-builtin-subr "INSPECTOR"               #'builtin-inspector)
   (make-core-builtin-subr "DLG-SYSVARS"             #'builtin-dlg-sysvars)
   (make-core-builtin-subr "EXPAND"                  #'builtin-expand)
   (make-core-builtin-subr "LISP$INSTALL"            #'builtin-lisp$install)
   (make-core-builtin-subr "LISP$ENABLEFASTCOM"      #'builtin-lisp$enablefastcom)
   (make-core-builtin-subr "BPOLY"                   #'builtin-bpoly)
   (make-core-builtin-subr "BCAD$LICENSELEVELS"      #'builtin-bcad$licenselevels)
   (make-core-builtin-subr "VMON"                    #'builtin-vmon)
   (make-core-builtin-subr "_VLAX-SAFEARRAY-MODE"    #'builtin-_vlax-safearray-mode)
   ;; ActiveX property accessors
   (make-core-builtin-subr "LISTALLPROPERTIES"       #'builtin-listallproperties)
   (make-core-builtin-subr "DUMPALLPROPERTIES"       #'builtin-dumpallproperties)
   (make-core-builtin-subr "ISPROPERTYREADONLY"      #'builtin-ispropertyreadonly)
   (make-core-builtin-subr "ISPROPERTYVALID"         #'builtin-ispropertyvalid)
   (make-core-builtin-subr "GETPROPERTYVALUE"        #'builtin-getpropertyvalue)
   (make-core-builtin-subr "SETPROPERTYVALUE"        #'builtin-setpropertyvalue)
   ;; VL-* management stubs
   (make-core-builtin-subr "VL-LIST-LOADED-LISP"     #'builtin-vl-list-loaded-lisp)
   (make-core-builtin-subr "VL-LIST-LOADED-VLX"      #'builtin-vl-list-loaded-vlx)
   (make-core-builtin-subr "VL-VLX-LOADED-P"         #'builtin-vl-vlx-loaded-p)
   (make-core-builtin-subr "VL-UNLOAD-VLX"           #'builtin-vl-unload-vlx)
   (make-core-builtin-subr "VL-LIST-EXPORTED-FUNCTIONS" #'builtin-vl-list-exported-functions)
   (make-core-builtin-subr "VL-VBALOAD"              #'builtin-vl-vbaload)
   (make-core-builtin-subr "VL-VBARUN"               #'builtin-vl-vbarun)
   (make-core-builtin-subr "VL-CMDF"                 #'builtin-vl-cmdf)
   (make-core-builtin-subr "SET"                     #'builtin-set-function)
   (make-core-builtin-subr "AND"                     #'builtin-and-function)
   (make-core-builtin-subr "OR"                      #'builtin-or-function)
   (make-core-builtin-subr "COMMAND"                 #'builtin-command-function)
   (make-core-builtin-subr "COMMAND-S"               #'builtin-command-s-function)
   (make-core-builtin-subr "VL-ACAD-DEFUN"           #'builtin-vl-acad-defun)
   (make-core-builtin-subr "VL-ACAD-UNDEFUN"         #'builtin-vl-acad-undefun)
   (make-core-builtin-subr "VL-GET-RESOURCE"         #'builtin-vl-get-resource)
   (make-core-builtin-subr "VL-GETGEOMEXTENTS"       #'builtin-vl-getgeomextents)
   (make-core-builtin-subr "VL-HIDEPROMPTMENU"       #'builtin-vl-hidepromptmenu)
   (make-core-builtin-subr "VL-SHOWPROMPTMENU"       #'builtin-vl-showpromptmenu)
   ;; VL-LOCAL-UNDO-* (5)
   (make-core-builtin-subr "VL-LOCAL-UNDO-CLEAR"     #'builtin-vl-local-undo-clear)
   (make-core-builtin-subr "VL-LOCAL-UNDO-POP"       #'builtin-vl-local-undo-pop)
   (make-core-builtin-subr "VL-LOCAL-UNDO-PUSH"      #'builtin-vl-local-undo-push)
   (make-core-builtin-subr "VL-LOCAL-UNDO-RESET"     #'builtin-vl-local-undo-reset)
   (make-core-builtin-subr "VL-LOCAL-UNDO-STEPS"     #'builtin-vl-local-undo-steps)
   ;; VL-ANNOTATIVE-* (11)
   (make-core-builtin-subr "VL-ANNOTATIVE-ADDSCALE"    #'builtin-vl-annotative-addscale)
   (make-core-builtin-subr "VL-ANNOTATIVE-GET"         #'builtin-vl-annotative-get)
   (make-core-builtin-subr "VL-ANNOTATIVE-GETSCALES"   #'builtin-vl-annotative-getscales)
   (make-core-builtin-subr "VL-ANNOTATIVE-REMOVE"      #'builtin-vl-annotative-remove)
   (make-core-builtin-subr "VL-ANNOTATIVE-REMOVESCALE" #'builtin-vl-annotative-removescale)
   (make-core-builtin-subr "VL-ANNOTATIVE-RESET"       #'builtin-vl-annotative-reset)
   (make-core-builtin-subr "VL-ANNOTATIVE-SCALELIST"   #'builtin-vl-annotative-scalelist)
   (make-core-builtin-subr "VL-ANNOTATIVE-SET"         #'builtin-vl-annotative-set)
   (make-core-builtin-subr "VL-ANNOTATIVE-SETSCALES"   #'builtin-vl-annotative-setscales)
   (make-core-builtin-subr "VL-ANNOTATIVE-SUPPORTED"   #'builtin-vl-annotative-supported)
   ;; VL-SUBENT-* (5)
   (make-core-builtin-subr "VL-SUBENT-ATPOINT"       #'builtin-vl-subent-atpoint)
   (make-core-builtin-subr "VL-SUBENT-SELECT"        #'builtin-vl-subent-select)
   (make-core-builtin-subr "VL-SUBENT-SSADD"         #'builtin-vl-subent-ssadd)
   (make-core-builtin-subr "VL-SUBENT-SSDEL"         #'builtin-vl-subent-ssdel)
   (make-core-builtin-subr "VL-SUBENT-SSMEMB"        #'builtin-vl-subent-ssmemb)
   ;; LAYERSTATE-* and VL-LAYERSTATES-* (24)
   (make-core-builtin-subr "LAYERSTATE-ADDLAYERS" #'builtin-layerstate-addlayers)
   (make-core-builtin-subr "LAYERSTATE-COMPARE" #'builtin-layerstate-compare)
   (make-core-builtin-subr "LAYERSTATE-DELETE" #'builtin-layerstate-delete)
   (make-core-builtin-subr "LAYERSTATE-EXPORT" #'builtin-layerstate-export)
   (make-core-builtin-subr "LAYERSTATE-GETLASTRESTORED" #'builtin-layerstate-getlastrestored)
   (make-core-builtin-subr "LAYERSTATE-GETLAYERS" #'builtin-layerstate-getlayers)
   (make-core-builtin-subr "LAYERSTATE-GETNAMES" #'builtin-layerstate-getnames)
   (make-core-builtin-subr "LAYERSTATE-HAS" #'builtin-layerstate-has)
   (make-core-builtin-subr "LAYERSTATE-IMPORT" #'builtin-layerstate-import)
   (make-core-builtin-subr "LAYERSTATE-IMPORTFROMDB" #'builtin-layerstate-importfromdb)
   (make-core-builtin-subr "LAYERSTATE-REMOVELAYERS" #'builtin-layerstate-removelayers)
   (make-core-builtin-subr "LAYERSTATE-RENAME" #'builtin-layerstate-rename)
   (make-core-builtin-subr "LAYERSTATE-RESTORE" #'builtin-layerstate-restore)
   (make-core-builtin-subr "LAYERSTATE-SAVE" #'builtin-layerstate-save)
   (make-core-builtin-subr "VL-LAYERSTATES-DELETE" #'builtin-vl-layerstates-delete)
   (make-core-builtin-subr "VL-LAYERSTATES-GETDESCRIPTION" #'builtin-vl-layerstates-getdescription)
   (make-core-builtin-subr "VL-LAYERSTATES-GETPROPERTYMASK" #'builtin-vl-layerstates-getpropertymask)
   (make-core-builtin-subr "VL-LAYERSTATES-HAS" #'builtin-vl-layerstates-has)
   (make-core-builtin-subr "VL-LAYERSTATES-LIST" #'builtin-vl-layerstates-list)
   (make-core-builtin-subr "VL-LAYERSTATES-RENAME" #'builtin-vl-layerstates-rename)
   (make-core-builtin-subr "VL-LAYERSTATES-RESTORE" #'builtin-vl-layerstates-restore)
   (make-core-builtin-subr "VL-LAYERSTATES-SAVE" #'builtin-vl-layerstates-save)
   (make-core-builtin-subr "VL-LAYERSTATES-SETDESCRIPTION" #'builtin-vl-layerstates-setdescription)
   (make-core-builtin-subr "VL-LAYERSTATES-SETPROPERTYMASK" #'builtin-vl-layerstates-setpropertymask)
   ;; VL-VPLAYER-* (9)
   (make-core-builtin-subr "VL-VPLAYER-GET-COLOR"        #'builtin-vl-vplayer-get-color)
   (make-core-builtin-subr "VL-VPLAYER-GET-LINETYPE"     #'builtin-vl-vplayer-get-linetype)
   (make-core-builtin-subr "VL-VPLAYER-GET-LINEWEIGHT"   #'builtin-vl-vplayer-get-lineweight)
   (make-core-builtin-subr "VL-VPLAYER-GET-TRANSPARENCY" #'builtin-vl-vplayer-get-transparency)
   (make-core-builtin-subr "VL-VPLAYER-SET-COLOR"        #'builtin-vl-vplayer-set-color)
   (make-core-builtin-subr "VL-VPLAYER-SET-LINETYPE"     #'builtin-vl-vplayer-set-linetype)
   (make-core-builtin-subr "VL-VPLAYER-SET-LINEWEIGHT"   #'builtin-vl-vplayer-set-lineweight)
   (make-core-builtin-subr "VL-VPLAYER-SET-TRANSPARENCY" #'builtin-vl-vplayer-set-transparency)
   (make-core-builtin-subr "VL-VPLAYER-SET-TRUECOLOR"    #'builtin-vl-vplayer-set-truecolor)
   ;; misc geometry-coupled
   (make-core-builtin-subr "VL-VECTOR-PROJECT-POINTTOENTITY"
                           #'builtin-vl-vector-project-pointtoentity)
   ;; --- M6: ALERT real, individual + bulk stubs through APPEND ----
   ;; See the M6 block comment above *m6-stub-names* for the contract
   ;; and the upgrade-path reference. ALERT is the real impl; the
   ;; rest of the M6 inventory is spliced in below via the APPEND
   ;; the defun opens with.
   ;; Express Tools utilities measured in GUI AutoCAD / BricsCAD (B10)
   (make-core-builtin-subr "ACET-STR-FIND" #'builtin-acet-str-find)
   (make-core-builtin-subr "ACET-STR-REPLACE" #'builtin-acet-str-replace)
   (make-core-builtin-subr "ACET-STR-FORMAT" #'builtin-acet-str-format)
   (make-core-builtin-subr "ACET-STR-EQUAL" #'builtin-acet-str-equal)
   (make-core-builtin-subr "ACET-STR-WCMATCH" #'builtin-acet-str-wcmatch)
   (make-core-builtin-subr "ACET-STR-COLLATE" #'builtin-acet-str-collate)
   (make-core-builtin-subr "ACET-FILE-CWD" #'builtin-acet-file-cwd)
   (make-core-builtin-subr "ACET-SYS-PROCID" #'builtin-acet-sys-procid)
   (make-core-builtin-subr "ACET-SYS-LASTERR" #'builtin-acet-sys-lasterr)
   (make-core-builtin-subr "ACET-STR-TO-LIST" #'builtin-acet-str-to-list)
   (make-core-builtin-subr "ACET-LIST-REMOVE-DUPLICATES" #'builtin-acet-list-remove-duplicates)
   (make-core-builtin-subr "OSNAP" #'builtin-osnap)
   (make-core-builtin-subr "GRDRAW" #'builtin-grdraw)
   (make-core-builtin-subr "GRVECS" #'builtin-grvecs)
   (make-core-builtin-subr "ALERT" #'builtin-alert))
   ;; VLE-READ-<type>[-BE] / VLE-WRITE-<type>[-BE] (DEFINE-VLE-BINARY-IO).
   (loop for type in *vle-binary-io-types*
         append (loop for (prefix suffix) in '(("READ" "") ("READ" "-BE")
                                               ("WRITE" "") ("WRITE" "-BE"))
                      for name = (format nil "VLE-~A-~A~A" prefix type suffix)
                      collect (make-core-builtin-subr
                               name (symbol-function
                                     (find-symbol (format nil "BUILTIN-~A" name)
                                                  '#:clautolisp.autolisp-builtins-core)))))
   (loop for (name . function) in *express-functions* collect (make-core-builtin-subr name (symbol-function function)))
   (mapcar #'make-m6-stub-subr *m6-stub-names*)))

(defun find-core-builtin (name)
  (find name (core-builtins)
        :key #'autolisp-subr-name
        :test #'string=))

(defparameter +clal-extension-variables+
  '("*CLAL-CLIPBOARD*"
    "*CLAL-SEDIT-INITIAL-FORM*" "*CLAL-SEDIT-LAST-RESULT*"
    "*CLAL-FORM*" "*CLAL-FORM-1*" "*CLAL-FORM-2*"
    "*CLAL-RESULT*" "*CLAL-RESULT-1*" "*CLAL-RESULT-2*"
    "*CLAL-SOURCE-FORM*" "*CLAL-SOURCE-FORM-1*" "*CLAL-SOURCE-FORM-2*")
  "The public clautolisp extension *variables* (sedit spec §2/§5.4/§5.6) that are
bound to nil at startup so AutoLISP code can read them, and so `alref-apropos'
finds them (it lists only BOUND symbols); operations then set them.")

(defun install-clal-extension-variables ()
  "Bind the public *clal-* extension variables in the current namespace so they
are AVAILABLE before any operation sets them (sedit spec §2/§5.4/§5.6). Each is
left untouched if already bound (so a user value / a prior session survives)."
  (dolist (name +clal-extension-variables+)
    (let ((sym (intern-autolisp-symbol name)))
      (unless (autolisp-symbol-value-bound-p sym)
        (%clal-set-autolisp-var name nil))))
  ;; *CLAL-ON-ERROR* / *CLAL-ON-INTERRUPT* / *CLAL-ON-QUIT* /
  ;; *CLAL-DEBUGGER-UI* mirror the runtime event policies and the UI
  ;; selection as AutoLISP symbols (debugger-public-interface-and-on-error
  ;; Part B/C: the CLI options seed the runtime variables, these mirrors
  ;; expose them; *CLAL-ON-INTERRUPT* and *CLAL-ON-QUIT* are re-read LIVE
  ;; at each event, so setting them overrides the CLI option).
  (loop :for (name value)
          :in (list (list "*CLAL-ON-ERROR*"
                          clautolisp.autolisp-runtime:*clal-on-error*)
                    (list "*CLAL-ON-INTERRUPT*"
                          clautolisp.autolisp-runtime:*clal-on-interrupt*)
                    (list "*CLAL-ON-QUIT*"
                          clautolisp.autolisp-runtime:*clal-on-quit*)
                    (list "*CLAL-DEBUGGER-UI*"
                          clautolisp.autolisp-runtime:*clal-debugger-ui*))
        :do (let ((sym (intern-autolisp-symbol name)))
              (unless (autolisp-symbol-value-bound-p sym)
                (%clal-set-autolisp-var
                 name
                 (intern-autolisp-symbol (string-upcase (symbol-name value)))))))
  ;; *CLAL-ALDB-LISTEN* — an "ADDRESS:PORT" string, the symbol STDIO, or nil
  ;; (no explicit CLI request; the default-aldb-listening-* settings apply).
  (let ((sym (intern-autolisp-symbol "*CLAL-ALDB-LISTEN*")))
    (unless (autolisp-symbol-value-bound-p sym)
      (%clal-set-autolisp-var
       "*CLAL-ALDB-LISTEN*"
       (let ((listen clautolisp.autolisp-runtime:*clal-aldb-listen*))
         (cond ((stringp listen) (make-autolisp-string listen))
               ((eq listen :stdio) (intern-autolisp-symbol "STDIO"))
               (t nil))))))
  ;; *CLAL-ALDO-CONFIGURATION* — seed the default so it too is visible at once
  (let ((sym (aldo-config-symbol)))
    (unless (autolisp-symbol-value-bound-p sym)
      (clautolisp.autolisp-runtime:set-autolisp-symbol-value sym (default-aldo-configuration-value))))
  t)

(defparameter *express-constants*
  '(("ACET:ABORTRETRYIGNORE" . 2) ("ACET:ARCHIVE" . 32) ("ACET:DEFBUTTON1" . 0) ("ACET:DEFBUTTON2" . 256)
    ("ACET:DEFBUTTON3" . 512) ("ACET:DEFBUTTON4" . 768) ("ACET:DIRECTORY" . 16) ("ACET:HIDDEN" . 2)
    ("ACET:ICONINFORMATION" . 64) ("ACET:ICONQUESTION" . 32) ("ACET:ICONSTOP" . 16) ("ACET:ICONWARNING" . 48)
    ("ACET:IDABORT" . 3) ("ACET:IDCANCEL" . 2) ("ACET:IDCLOSE" . 8) ("ACET:IDHELP" . 9) ("ACET:IDIGNORE" . 5)
    ("ACET:IDNO" . 7) ("ACET:IDOK" . 1) ("ACET:IDRETRY" . 4) ("ACET:IDYES" . 6) ("ACET:OK" . 0) ("ACET:OKCANCEL" . 1)
    ("ACET:READONLY" . 1) ("ACET:RETRYCANCEL" . 5) ("ACET:SYSTEM" . 4) ("ACET:VARALL" . 7) ("ACET:VARDWG" . 1)
    ("ACET:VARFIX" . 4) ("ACET:VARPRO" . 2) ("ACET:YESNO" . 4) ("ACET:YESNOCANCEL" . 3))
  "The variables of the Express Tools, with the values of AutoCAD 2022, BricsCAD V27 and V25
(probes/sunset/probe-express-measured.lsp).")

(defun install-predefined-variables ()
  "Bind the three vendor-predefined AutoLISP variables — the complete
set the spec classifies as /Predefined Variable/ (autolisp-spec ch.:
Variable Entries T, PI, PAUSE):

- T     — bound to the truth symbol itself. T already self-evaluates, but
          without the value-cell binding (boundp 'T) and (vl-symbol-value
          'T) reported it unbound, unlike AutoCAD where T is a predefined
          variable whose value is itself.
- PI    — the real 3.141592653589793, so idioms like (* 2 pi r) and
          (/ pi 2) work out of the box; without it `pi' read as nil and
          arithmetic on it errored.
- PAUSE — the one-backslash string \"\\\\\", the token that hands control
          to the user inside a (command ...) sequence (Special Form
          Entry: COMMAND).

Each is left untouched when already bound, matching the extension-
variable convention below."
  (let ((sym (autolisp-true)))
    (unless (autolisp-symbol-value-bound-p sym)
      (%clal-set-autolisp-var "T" sym)))
  (let ((sym (intern-autolisp-symbol "PI")))
    (unless (autolisp-symbol-value-bound-p sym)
      (%clal-set-autolisp-var "PI" (coerce pi 'double-float))))
  (let ((sym (intern-autolisp-symbol "PAUSE")))
    (unless (autolisp-symbol-value-bound-p sym)
      (%clal-set-autolisp-var "PAUSE" (make-autolisp-string "\\"))))
  ;; :VLAX-TRUE / :VLAX-FALSE -- the ActiveX booleans (VARIANT_TRUE /
  ;; VARIANT_FALSE) COM properties return and take, each a symbol whose
  ;; value is itself, so (= (vla-get-active doc) :vlax-true) compares
  ;; symbols (BricsCAD V26 returns :VLAX-TRUE for Document.Active).
  ;; The keywords of VLAX-IMPORT-TYPE-LIBRARY are their own values too.
  ;; So are :VLAX-NULL and the names of reactors and their events, before
  ;; VL-LOAD-COM too (probes/sunset/probe-colon-symbols.lsp on BricsCAD V26,
  ;; 2026-12-25; AutoCAD 2022 predefines the same names). Another symbol with a
  ;; colon is unbound.
  (dolist (name (list* ":TLB-FILENAME"
                       (loop for name being the hash-keys of clautolisp.autolisp-runtime::*autocad-shown-symbol-names*
                             when (char= #\: (char name 0)) collect name)))
    (let ((sym (intern-autolisp-symbol name)))
      (unless (autolisp-symbol-value-bound-p sym)
        (%clal-set-autolisp-var name sym))))
  (loop for (name . value) in *express-constants*
        unless (autolisp-symbol-value-bound-p (intern-autolisp-symbol name))
          do (%clal-set-autolisp-var name value)))

(defun install-core-builtins ()
  (dolist (builtin (core-builtins))
    (let ((symbol (intern-autolisp-symbol (autolisp-subr-name builtin))))
      (set-autolisp-symbol-function symbol builtin)))
  (install-predefined-variables)
  (install-clal-extension-variables)
  ;; Make the runtime's gates agree with *CLAL-OPTIMIZATION* from the
  ;; start, rather than only from the first CLAL-OPTIMIZE call.
  (apply-clal-optimization)
  ;; Fresh builtin world: COM is not loaded yet, and the runtime's
  ;; unbound-function hook resolves the dynamic vla-* accessor façade.
  ;; The hooks set below are process-wide on purpose (the installed
  ;; builtins are the whole program's); code that needs the bare
  ;; runtime/host state below them binds it with
  ;; WITHOUT-BUILTIN-LAYER-HOOKS, which lists every one of them -- keep
  ;; that list in step with this function.
  (setf *com-loaded-p* nil
        *imported-prefixes* '())
  (setf clautolisp.autolisp-runtime:*resolve-unbound-function-hook*
        #'resolve-vla-accessor)
  (setf clautolisp.autolisp-runtime:*resolve-unbound-variable-hook*
        #'resolve-variable-of-product)
  ;; The VLAX-FOR special form (in the runtime) gets its collection
  ;; members through this hook, since the runtime cannot reach the host
  ;; COM protocol directly.
  (setf clautolisp.autolisp-runtime:*vlax-collection-items-hook*
        (lambda (collection)
          (%collection-items collection "VLAX-FOR")))
  ;; Point-valued COM properties (InsertionPoint, …) cross the
  ;; host/builtins boundary through these hooks: the host hands a plain
  ;; doubles list up, the builtins layer (which owns the safearray
  ;; representation) wraps it as the VARIANT(SAFEARRAY of doubles) the
  ;; vendor surface returns — and unwraps one for the write direction.
  (setf clautolisp.autolisp-runtime:*com-point-wrap-hook*
        (lambda (doubles &optional (element-type :double))
          (let ((array (%doubles->safearray doubles)))
            (setf (safearray-data-type-tag (safearray-of array "COM-POINT"))
                  element-type)
            (%safearray-variant array))))
  (setf clautolisp.autolisp-runtime:*com-variant-wrap-hook*
        (lambda (type value) (make-autolisp-variant :value (cons type value))))
  (setf clautolisp.autolisp-runtime:*com-utility-method-hook* 'utility-method)
  (setf clautolisp.autolisp-runtime:*com-array-wrap-hook*
        (lambda (type values)
          (if (eq type :matrix)
              (builtin-vlax-tmatrix values)
              (make-autolisp-safearray
               :value (make-safearray-data
                       :type-tag type
                       :bounds (list (list 0 (1- (length values))))
                       :storage (coerce values 'vector))))))
  (setf clautolisp.autolisp-runtime:*com-point-unwrap-hook*
        (lambda (value)
          (and (or (typep value 'autolisp-safearray)
                   (and (typep value 'autolisp-variant)
                        (consp (autolisp-variant-value value))
                        (typep (cdr (autolisp-variant-value value))
                               'autolisp-safearray)))
               ;; the elements of an array of variants without their variants
               (map 'list
                    (lambda (element)
                      (if (and (typep element 'autolisp-variant) (consp (autolisp-variant-value element))
                               (not (eq :array (car (autolisp-variant-value element)))))
                          (cdr (autolisp-variant-value element))
                          element))
                    (safearray-data-storage (safearray-of (%as-safearray value "COM-POINT") "COM-POINT"))))))
  ;; Object-array results (GetAttributes, …) are VARIANT-wrapped
  ;; SAFEARRAYs of VLA-objects on the vendor surface.
  (setf clautolisp.autolisp-runtime:*com-objects-wrap-hook*
        (lambda (values)
          (let ((n (length values)))
            (%safearray-variant
             (make-autolisp-safearray
              :value (make-safearray-data
                      :type-tag :vla-object
                      :bounds (list (list 0 (1- n)))
                      :storage (make-array n :initial-contents values)))))))
  t)
