;;;; -*- mode:lisp; coding:utf-8 -*-
;;;; probe-int64-literals.lsp -- wide integer literals written in a source
;;;; file (the LOAD reader, which may differ from READ). Loaded by
;;;; probe-int64.lsp under vl-catch-all-apply: a reader refusal shows as the
;;;; literals-file ERROR line.

(pi64-emit (strcat "PROBE-INT64 src-2^32 | 4294967296 => "
               (vl-prin1-to-string 4294967296) " ["
               (vl-prin1-to-string (type 4294967296)) "]"))
(pi64-emit (strcat "PROBE-INT64 src-int64-max | 9223372036854775807 => "
               (vl-prin1-to-string 9223372036854775807)))
(pi64-emit (strcat "PROBE-INT64 src-2^63 | 9223372036854775808 => "
               (vl-prin1-to-string 9223372036854775808) " ["
               (vl-prin1-to-string (type 9223372036854775808)) "]"))
(pi64-emit (strcat "PROBE-INT64 src-20digits | 99999999999999999999 => "
               (vl-prin1-to-string 99999999999999999999) " ["
               (vl-prin1-to-string (type 99999999999999999999)) "]"))
'literals-done
