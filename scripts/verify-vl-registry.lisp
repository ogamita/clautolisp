;;;; scripts/verify-vl-registry.lisp
;;;;
;;;; Platform verification for the vl-registry backends (vl-registry.issue):
;;;; exercises the REAL platform store — the Windows registry (reg.exe), the
;;;; macOS defaults database, or the unix sexp store — through the host
;;;; protocol, then cleans up after itself. Run from the repo root:
;;;;   sbcl --non-interactive --load scripts/verify-vl-registry.lisp
;;;; Exits 0 on success, 1 on a failed check, 2 when the system cannot load.
(require :asdf)
(let ((ql (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname))))
  (when (probe-file ql) (load ql)))
;; cl-ppcre (the builtins' patterns, deferred-acet-regex): quickloaded, so
;; a Quicklisp without it fetches it
(when (find-package "QL")
  (funcall (find-symbol "QUICKLOAD" "QL") "cl-ppcre" :silent t))
;; cador reaches the registry through CFFI (registry-native.lisp): ASDF does
;; not install a missing quicklisp dependency, so fetch them here.
(when (find-package :ql)
  (funcall (find-symbol "QUICKLOAD" :ql) '("babel" "cffi") :silent t))
(handler-case
    (progn
      ;; resolve the repo root from $CI_PROJECT_DIR when set (a userinit or
      ;; runner shell may have moved the cwd), else the cwd
      (asdf:load-asd (truename (merge-pathnames
                                "clautolisp/clautolisp.asd"
                                (uiop:ensure-directory-pathname
                                 (or (uiop:getenv "CI_PROJECT_DIR")
                                     (uiop:getcwd))))))
      (asdf:load-system "clautolisp/cador"))
  (error (e) (format t "~&LOAD FAILED: ~A~%" e) (uiop:quit 2)))
(let* ((root "HKCU\\Software\\clautolisp-vlreg-test")
       (key  (concatenate 'string root "\\Sub"))
       (host (clautolisp.cador:make-cador))
       (fails 0))
  (flet ((chk (label ok)
           (format t "~&~:[FAIL~;ok  ~]  ~A~%" ok label)
           (unless ok (incf fails))))
    (clautolisp.autolisp-host:host-registry-write host key "k1" "v1")
    (let ((got (clautolisp.autolisp-host:host-registry-read host key "k1")))
      (chk "write/read round trip" (equal "v1" got))
      (unless (equal "v1" got)
        ;; diagnose: the exact value (readably), its char codes, and the raw
        ;; platform-tool output the backend parsed
        (format t "  got: ~S~@[  codes: ~S~]~%"
                got (and (stringp got) (map 'list #'char-code got)))
        #+(or win32 windows mswindows os-windows)
        (format t "  raw reg query: ~S~%"
                (uiop:run-program (list "reg" "query" key "/v" "k1")
                                  :output :string :ignore-error-status t))
        #+darwin
        (format t "  raw defaults read: ~S~%"
                (uiop:run-program (list "defaults" "read"
                                        "org.clautolisp.vl-registry"
                                        (format nil "~A|k1" key))
                                  :output :string :ignore-error-status t))))
    (chk "value names list k1"
         (member "k1" (clautolisp.autolisp-host:host-registry-descendents host key t)
                 :test #'string-equal))
    (chk "sub-keys list Sub"
         (member "Sub" (clautolisp.autolisp-host:host-registry-descendents host root nil)
                 :test #'string-equal))
    (chk "delete the value"
         (clautolisp.autolisp-host:host-registry-delete host key "k1"))
    (chk "value gone"
         (null (clautolisp.autolisp-host:host-registry-read host key "k1")))
    ;; Values by registry type, read off standard values every Windows has
    ;; (the ones probe-triage2 measured on the vendors).
    #+(or win32 windows mswindows os-windows)
    (flet ((rd (k v) (clautolisp.autolisp-host:host-registry-read host k v)))
      (let ((expand (rd "HKEY_LOCAL_MACHINE\\SYSTEM\\CurrentControlSet\\Control\\Session Manager\\Environment" "TEMP"))
            (dword (rd "HKEY_LOCAL_MACHINE\\SYSTEM\\CurrentControlSet\\Control\\Session Manager" "ProtectionMode"))
            (multi (rd "HKEY_LOCAL_MACHINE\\SYSTEM\\CurrentControlSet\\Control\\ServiceGroupOrder" "List"))
            (binary (rd "HKEY_LOCAL_MACHINE\\SYSTEM\\CurrentControlSet\\Control\\Windows" "ShutdownTime")))
        (format t "  REG_EXPAND_SZ ~S~%  REG_DWORD ~S~%  REG_MULTI_SZ ~S...~%  REG_BINARY ~S~%"
                expand dword (and (consp multi) (subseq multi 0 (min 3 (length multi)))) binary)
        (chk "REG_EXPAND_SZ read expanded"
             (and (stringp expand) (not (find #\% expand))))
        (chk "REG_DWORD read as an integer" (integerp dword))
        (chk "REG_MULTI_SZ read as (7 string ...)"
             (and (consp multi) (eql 7 (first multi)) (every #'stringp (rest multi))))
        (chk "REG_BINARY read as (3 byte ...)"
             (and (consp binary) (eql 3 (first binary)) (every #'integerp (rest binary))
                  (= 9 (length binary))))))
    ;; cleanup: remove the test keys entirely
    (clautolisp.autolisp-host:host-registry-delete host key nil)
    (clautolisp.autolisp-host:host-registry-delete host root nil)
    (if (zerop fails)
        (progn (format t "~&vl-registry platform verification: OK (~A)~%"
                       (or #+(or win32 windows mswindows os-windows) "windows registry"
                           #+darwin "macOS defaults"
                           "unix sexp store"))
               (uiop:quit 0))
        (uiop:quit 1))))
