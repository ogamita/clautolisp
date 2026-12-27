(:name "cli-detached-is-a-usage-error-under-clautolisp"
 :description "--detached frees a CAD's GUI for a driver (alfe-detached-mode):
under the clautolisp backend there is no CAD GUI to free, so --detached, with
its --then, --detached-timeout and --at-resume, is a usage error (EX_USAGE,
64), before any engine starts."
 :classification :clautolisp-only
 :argv ("--clautolisp" "--detached" "--then" "driver.exe"
        "--detached-timeout" "60" "--at-resume" "(princ 2)" "-x" "(princ 1)")
 :expected-exit 64
 :expected-stderr-includes ("--detached needs a CAD backend")
 :covers-options ("--clautolisp" "--detached" "--then" "--detached-timeout"
                  "--at-resume" "-x"))
