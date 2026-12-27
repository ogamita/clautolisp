(:name "cli-session-post-needs-a-protocol-session"
 :description "alfe --session WORKDIR --post -x FORM is a GUI driver's client
of a detached run (alfe-detached-mode): it posts FORM to WORKDIR's protocol
files, with no backend and no engine. A WORKDIR that holds no protocol
session is reported, EX_NOINPUT (66)."
 :classification :portable
 :argv ("--session" "alfe-no-such-detached-session" "--post" "-x" "(princ 1)")
 :expected-exit 66
 :expected-stderr-includes ("no protocol session")
 :covers-options ("--session" "--post" "-x"))
