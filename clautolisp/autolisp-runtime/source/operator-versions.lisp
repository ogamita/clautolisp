;;;; -*- mode:lisp; coding:utf-8 -*-
;;;;
;;;; Version-gated AutoLISP operators (dialect-platform-version-axis).
;;;;
;;;; pjb 2026-10-03: "when we have definite reference material specifying
;;;; differences between versions, we must implement them in different
;;;; dialect versions, even if we can't test them (yet)." Each row below is
;;;; a function the vendor documentation says appeared, or disappeared, in a
;;;; given release; its source is cited. A call of a gated operator under a
;;;; dialect of that product whose VERSION lacks it gets the
;;;; `[version-operator]' notice (once per operator per session; an error
;;;; under PORTABILITY-WARNING-MODE :error) -- the same treatment as a
;;;; vendor-only operator out of its dialect. Dialects without a version
;;;; (strict, clautolisp, lax) are never gated.
;;;;
;;;; Versions: AutoCAD by year (2014), BricsCAD by major version (21). A
;;;; BricsCAD point release (V22.2) is gated at its major version: the
;;;; dialects carry no minor version.

(in-package #:clautolisp.autolisp-runtime)

(defparameter *version-gated-operators*
  ;; (NAME PRODUCT SINCE UNTIL) -- available when SINCE <= version < UNTIL
  ;; (NIL = unbounded). Several rows of one product are alternatives: an
  ;; operator removed and later restored has a row per period. Sources: help.autodesk.com "What's New or Changed
  ;; with AutoLISP" (GUID-037BF4D4-755E-4A5C-8136-80E85CCEDF3E) and the
  ;; function pages; BricsCAD release notes (boa.bricscad.octave.com
  ;; releasenotes.jsp) and the DevRef history pages.
  '(;; AutoCAD 2013: new, Windows only.
    ("VLAX-MACHINE-PRODUCT-KEY" :autocad 2013 nil)
    ;; AutoCAD 2014: new.
    ("FINDTRUSTEDFILE" :autocad 2014 nil)
    ("SHOWHTMLMODALWINDOW" :autocad 2014 nil)
    ;; AutoCAD 2025: new, Windows only.
    ("ACET-LOAD-EXPRESSTOOLS" :autocad 2025 nil)
    ;; BricsCAD V18.1: dos_command added.
    ("DOS_COMMAND" :bricscad 18 nil)
    ;; BricsCAD V19.2.14: (vle-enableserverbusy).
    ("VLE-ENABLESERVERBUSY" :bricscad 19 nil)
    ;; BricsCAD V21.1.04: property functions, vl-infp / vl-nanp.
    ("DUMPALLPROPERTIES" :bricscad 21 nil)
    ("GETPROPERTYVALUE" :bricscad 21 nil)
    ("ISPROPERTYVALID" :bricscad 21 nil)
    ("VL-INFP" :bricscad 21 nil)
    ("VL-NANP" :bricscad 21 nil)
    ;; BricsCAD V22: vla-PostCommand (22.1.04), vle-file-encoding (22.2.04).
    ("VLA-POSTCOMMAND" :bricscad 22 nil)
    ("VLE-FILE-ENCODING" :bricscad 22 nil)
    ;; BricsCAD V23.1: vl-subent-*, vle-sunid.
    ("VL-SUBENT-ATPOINT" :bricscad 23 nil)
    ("VLE-SUNID" :bricscad 23 nil)
    ;; BricsCAD V24: local undo.
    ("VL-LOCAL-UNDO-PUSH" :bricscad 24 nil)
    ;; BricsCAD V25.1.06: vle-vector-to2d.
    ("VLE-VECTOR-TO2D" :bricscad 25 nil)
    ;; BricsCAD V26: vle-filename (measured: absent from V25.2.05, present
    ;; in V26.2.7; vle-extension-documented-examples, 2026-12-09).
    ("VLE-FILENAME" :bricscad 26 nil)
    ;; BricsCAD V26.1.07: "We removed the (mod) and (round) functions, as
    ;; they are not compatible with AutoLISP."
    ("MOD" :bricscad nil 26)
    ("ROUND" :bricscad nil 26)
    ;; ... and back in BricsCAD V27.1.07: (type mod) is SUBR, (mod 7 3) 1,
    ;; (round 2.5) 3 (one argument), while V27.1.05 and V26.2.07 lack both
    ;; (measured on pfenny / thalassa, 2026-12-10). A dialect has no minor
    ;; version, so V27 follows its latest build.
    ("MOD" :bricscad 27 nil)
    ("ROUND" :bricscad 27 nil)
    ;; BricsCAD V26.2: vl-sysvar-list / -p / -read-only-p (V26 release
    ;; notes; absent from V25.2.05's atoms-family, 2026-12-10).
    ("VL-SYSVAR-LIST" :bricscad 26 nil)
    ("VL-SYSVAR-P" :bricscad 26 nil)
    ("VL-SYSVAR-READ-ONLY-P" :bricscad 26 nil)
    ;; BricsCAD V26: initcommandversion (in its atoms-family; V25 has no such
    ;; function: probe-array-commands-4.lsp, 2026-12-27).
    ("INITCOMMANDVERSION" :bricscad 26 nil)
    ;; BricsCAD V27.1.07: the vl-ucs-* family (absent from V27.1.05;
    ;; probe-vle-more.lsp, 2026-12-10).
    ("VL-UCS-ENTITY" :bricscad 27 nil)
    ("VL-UCS-PREVIOUS" :bricscad 27 nil)
    ("VL-UCS-VIEW" :bricscad 27 nil)
    ("VL-UCS-WORLD" :bricscad 27 nil))
  "(NAME PRODUCT SINCE UNTIL): the operators a product's documentation says
appeared (SINCE) or were removed (UNTIL) in a given version.")

(defun version-gated-operator-gates (name)
  "The (PRODUCT SINCE UNTIL) gates of operator NAME, or NIL."
  (loop for (row-name product since until) in *version-gated-operators*
        when (string-equal row-name name)
          collect (list product since until)))

(defun %version-gate-violation (gates product version)
  "The gate GATES PRODUCT / VERSION falls outside, or NIL. PRODUCT's rows
are alternatives (an operator removed, then restored): VERSION violates
them only when it lies in none, and the first row it misses is returned."
  (when (integerp version)
    (flet ((outside (gate)
             (destructuring-bind (since until) (rest gate)
               (or (and since (< version since))
                   (and until (>= version until))))))
      (let ((rows (remove product gates :key #'first :test-not #'eq)))
        (and rows
             (every #'outside rows)
             (first rows))))))
