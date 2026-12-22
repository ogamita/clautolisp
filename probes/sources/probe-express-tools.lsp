;;;; probes/sources/probe-express-tools.lsp
;;;;
;;;; B10 -- Express Tools (autolisp-spec ch.23, acet-*). AUTOCAD-ONLY and
;;;; perishable: the Express Tools library ships with AutoCAD; BricsCAD has
;;;; no acet-* and every one of these is "Vendor-defined" in the spec, so
;;;; the AutoCAD answer is the whole of it.
;;;;
;;;; GATING is built in and already MEASURED (2026-12-22, pfenny AutoCAD
;;;; 2022): Express Tools do NOT bind under a headless accoreconsole (every
;;;; acet-* -> "no function definition"); they bind only in a GUI acad seat,
;;;; where acetutil.arx autoloads on first reference (findfile locates it in
;;;; the install's Express/ dir; an explicit (arxload "acetutil.arx") also
;;;; works). So this chapter needs a GUI AutoCAD seat -- run it there.
;;;;
;;;; Signatures below were corrected against the first GUI capture (the
;;;; probe is an instrument: a "wrong" arg order still reports the exhibited
;;;; behaviour, which is how the real signatures were learned):
;;;;   acet-str-equal  (s1 s2 [case-sensitive-p])  -> T/nil, default FOLDS case
;;;;   acet-str-find   (pattern subject)           -> 1-based index or nil
;;;;   acet-str-replace(pattern replacement subject) -> subject with subs
;;;;   acet-str-wcmatch(subject pattern)           -> T/nil
;;;;   acet-str-collate(s1 s2)                     -> ordering scalar
;;;;   acet-file-cwd   ()                          -> backslash path, no sep
;;;;   acet-sys-lasterr()/acet-sys-procid()        -> integers
;;;; acet-str-lcase/ucase/sub and acet-sys-pid are NOT ET functions (kept
;;;; as explicit absent-confirmations).
;;;;
;;;; Portability (probes/README.org): each form is held as a STRING and
;;;; (eval (read ...))'d, so a host that lacks or refuses one acet-* fails
;;;; THAT case only; the case name is the exact expression, re-evaluable.
;;;; The GUI-only dialog/pointer acet-ui-* / acad_colordlg are NOT probed.

(defun cad-probe--acet (case-text)
  (cad-probe-capture "express-tools" case-text
    (function (lambda () (vl-prin1-to-string (eval (read case-text)))))))

(defun cad-probe-run-express-tools-probes ()
  ;; -- gating + whether ET is bound (and how) on this host --
  (cad-probe-note "express-tools" "gating"
    "accoreconsole: no acet-* (not autoloaded). GUI acad: acetutil.arx autoloads.")
  (cad-probe--acet "(findfile \"acetutil.arx\")")
  (cad-probe--acet "(vl-catch-all-apply (quote arxload) (list \"acetutil.arx\"))")

  ;; -- acet-str-equal (s1 s2 [case-sensitive-p]) -> T/nil, default folds --
  (cad-probe-note "express-tools" "acet-str-equal"
    "default case-insensitive; optional 3rd non-nil = case-sensitive; T/nil")
  (cad-probe--acet "(acet-str-equal \"a\" \"a\")")
  (cad-probe--acet "(acet-str-equal \"a\" \"A\")")
  (cad-probe--acet "(acet-str-equal \"a\" \"A\" T)")

  ;; -- acet-str-find (pattern subject) -> 1-based index or nil --
  (cad-probe-note "express-tools" "acet-str-find"
    "1-based index, nil when absent")
  (cad-probe--acet "(acet-str-find \"a\" \"abc\")")
  (cad-probe--acet "(acet-str-find \"b\" \"abc\")")
  (cad-probe--acet "(acet-str-find \"z\" \"abc\")")
  (cad-probe--acet "(acet-str-find \"bc\" \"abcbc\")")

  ;; -- acet-str-replace (pattern replacement subject): one or all? --
  (cad-probe-note "express-tools" "acet-str-replace"
    "arg order (pattern replacement subject); does it replace one or all?")
  (cad-probe--acet "(acet-str-replace \"a\" \"X\" \"banana\")")
  (cad-probe--acet "(acet-str-replace \"na\" \"-\" \"banana\")")
  (cad-probe--acet "(acet-str-replace \"z\" \"Q\" \"banana\")")

  ;; -- acet-str-wcmatch (subject pattern) -> T/nil --
  (cad-probe-note "express-tools" "acet-str-wcmatch"
    "wildcard match return type")
  (cad-probe--acet "(acet-str-wcmatch \"abc\" \"a*\")")
  (cad-probe--acet "(acet-str-wcmatch \"abc\" \"z*\")")

  ;; -- acet-str-collate (s1 s2) -> ordering scalar --
  (cad-probe-note "express-tools" "acet-str-collate"
    "comparison ordering: sign/scalar for less / greater / equal")
  (cad-probe--acet "(acet-str-collate \"a\" \"b\")")
  (cad-probe--acet "(acet-str-collate \"b\" \"a\")")
  (cad-probe--acet "(acet-str-collate \"a\" \"a\")")

  ;; -- acet-str-format: exhibited directive handling (odd: see note) --
  (cad-probe-note "express-tools" "acet-str-format"
    "exhibited: %d/%s/%x returned unchanged; %5d -> ADS error. Capture as-is.")
  (cad-probe--acet "(acet-str-format \"%d\" 42)")
  (cad-probe--acet "(acet-str-format \"%s\" \"hi\")")

  ;; -- acet-file-* : path formats --
  (cad-probe-note "express-tools" "acet-file"
    "cwd (backslashes, no trailing sep); dir listing; mkdir return shape")
  (cad-probe--acet "(acet-file-cwd)")
  (cad-probe--acet "(acet-file-dir \"C:/msys64/tmp/b10-cfffa92a\")")
  (cad-probe--acet "(acet-file-mkdir \"C:/msys64/tmp/b10-cfffa92a/sub\")")

  ;; -- acet-sys-* : scalar types --
  (cad-probe-note "express-tools" "acet-sys"
    "lasterr integer; process id is acet-sys-procid (acet-sys-pid absent)")
  (cad-probe--acet "(acet-sys-lasterr)")
  (cad-probe--acet "(acet-sys-procid)")
  (cad-probe--acet "(acet-sys-pid)")

  ;; -- explicit absent-confirmations (guessed names, none are ET fns) --
  (cad-probe-note "express-tools" "absent"
    "names that are NOT Express Tools functions (confirm no-function)")
  (cad-probe--acet "(acet-str-lcase \"AbC\")")
  (cad-probe--acet "(acet-str-ucase \"AbC\")")
  (cad-probe--acet "(acet-str-sub \"abcdef\" 2 3)")
  (princ))
