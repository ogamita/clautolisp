(in-package #:clautolisp.drawing.dwg.tests)

(in-suite drawing-dwg-suite)

(defun sample-dwg (name)
  "A DWG fixture from the vendored libredwg test corpus."
  (asdf:system-relative-pathname
   :clautolisp/drawing-dwg
   (format nil "third-party/libredwg/test/test-data/~A" name)))

;;; --- Read real DWGs via libredwg ---------------------------------

(test dwg-reads-real-sample-2000
  (let ((d (clautolisp.drawing:read-drawing (sample-dwg "example_2000.dwg"))))
    (is (eq :dwg (clautolisp.drawing:drawing-format d)))
    (is (plusp (clautolisp.drawing:drawing-entity-count d)))
    (is (plusp (hash-table-count (clautolisp.drawing:drawing-blocks d))))
    (let ((layers 0))
      (clautolisp.drawing:map-table-records
       (lambda (r) (declare (ignore r)) (incf layers)) d :layer)
      (is (plusp layers)))))

(test dwg-reads-multiple-versions
  (dolist (f '("example_r14.dwg" "example_2010.dwg" "example_2018.dwg"))
    (let ((d (clautolisp.drawing:read-drawing (sample-dwg f))))
      (is (plusp (clautolisp.drawing:drawing-entity-count d))
          "~A should yield entities" f))))

;;; --- Write a DWG, then read it back ------------------------------
;;;
;;; The write path goes drawing -> DXF -> libredwg -> DWG. libredwg's
;;; DXF reader needs a reasonably complete document, so we exercise the
;;; round trip with a drawing that already carries full structure (read
;;; from a real DWG). Exact write fidelity (entity counts, handle
;;; preservation) is not yet guaranteed — the read path is the Phase-17e
;;; priority — so we assert the round trip *completes* and yields a
;;; non-empty drawing, not an exact match.

(test dwg-write-then-read-round-trips
  (uiop:with-temporary-file (:pathname p :type "dwg")
    (let ((original (clautolisp.drawing:read-drawing (sample-dwg "example_2000.dwg"))))
      (clautolisp.drawing:write-drawing original p :format :dwg)
      (is (probe-file p))
      (let ((restored (clautolisp.drawing:read-drawing p)))
        (is (eq :dwg (clautolisp.drawing:drawing-format restored)))
        (is (plusp (clautolisp.drawing:drawing-entity-count restored)))))))

;;; --- finding the native libraries of an installed release -----------
;;;
;;; clautolisp-distributed-native-libraries-not-loaded: a complete
;;; installation carried the native DWG libraries and still answered "no
;;; writer codec registered for format :DWG", because the standalone
;;; program did not contain the code that REGISTERS the codec, and
;;; because the only installed search candidate was derived from the
;;; installed ASDF SOURCES -- which a programs+libraries release does not
;;; ship. The prefix is knowable at run time from the running program,
;;; and that is now the candidate that matters.

(test dwg-tool-program-depends-on-the-codec
  "The shipped standalone must CONTAIN the DWG codec: nothing below
clautolisp-tool depends on clautolisp/drawing-dwg, so the program that
assembles the image has to, exactly as it does for the compiler. Without
the dependency a release ships the drawing core with no :DWG codec
registered, whatever native libraries sit beside it."
  (let ((deps (asdf:system-depends-on
               (asdf:find-system "clautolisp/clautolisp-tool"))))
    (is (member "clautolisp/drawing-dwg" deps :test #'equal)
        "clautolisp-tool must depend on clautolisp/drawing-dwg; deps: ~S"
        deps)))

(test dwg-running-program-prefix-candidates-knows-both-layouts
  "RUNNING-PROGRAM-PREFIX-CANDIDATES derives the installation prefix from
the program's own pathname, for the two layouts a release uses: the
bin/ one and anywhere below libexec/ (where the per-platform binaries
live and the bin/ trampoline does not pass the prefix on). The deepest
libexec wins, so a prefix that itself contains a libexec resolves."
  (flet ((cands (path)
           (mapcar #'namestring
                   (clautolisp.drawing.dwg::running-program-prefix-candidates
                    (pathname path)))))
    (is (equal '("/opt/local/") (cands "/opt/local/bin/clautolisp-sbcl")))
    (is (equal '("/opt/local/")
               (cands "/opt/local/libexec/clautolisp/binaries/linux/x86-64/clautolisp-sbcl")))
    ;; A prefix that contains a libexec component of its own.
    (is (equal '("/opt/libexec/x/")
               (cands "/opt/libexec/x/libexec/clautolisp/binaries/linux/x86-64/clautolisp-sbcl")))
    ;; Neither layout: no prefix claimed, rather than a wrong one.
    (is (null (cands "/tmp/clautolisp-sbcl")))
    (is (null (clautolisp.drawing.dwg::running-program-prefix-candidates nil)))))

(test dwg-native-library-directories-order-and-override
  "Every kind of candidate is PRESENT: the development tree, and the prefixes
of the RUNNING program (lib/clautolisp/<os>/<arch>/) -- the latter is what
makes a release work with no environment variable and no ASDF sources -- with
no duplicates.

This test only ever checked PRESENCE, although its docstring used to recite an
order (override, dev tree, program, installed). It therefore passed unchanged
when the order was corrected to put the program's own library BEFORE the
development tree, which is a fair warning about prose that claims more than the
assertions below it. The order itself is asserted by
NATIVE-LIBRARY-ORDER-PUTS-THE-PROGRAM-BEFORE-THE-DEVELOPMENT-TREE."
  (let* ((dirs (mapcar #'namestring
                       (clautolisp.drawing.dwg::native-library-directories)))
         (platform (format nil "lib/clautolisp/~A/~A/"
                           (clautolisp.drawing.dwg::%os)
                           (clautolisp.drawing.dwg::%arch))))
    (is (plusp (length dirs)))
    ;; The development tree is always a candidate.
    (is (find-if (lambda (d) (search "drawing-dwg/source/" d)) dirs)
        "the dev tree must be searched: ~S" dirs)
    ;; When the implementation names the running program and it is a
    ;; clautolisp / alfe image, its prefix is searched, with the platform
    ;; subdirectory appended; a bare Lisp's prefix is not (it is the Lisp's).
    (let ((exe (clautolisp.drawing.dwg::running-program-pathname)))
      (when (clautolisp.drawing.dwg::running-program-prefix-candidates exe)
        (if (clautolisp.drawing.dwg::bare-lisp-runtime-p exe)
            (is (not (find-if (lambda (d) (search platform d)) dirs))
                "a bare Lisp's prefix must not be searched: ~S" dirs)
            (is (find-if (lambda (d) (search platform d)) dirs)
                "a program-derived lib/clautolisp/<os>/<arch>/ must be searched: ~S"
                dirs))))
    ;; No duplicates: the same directory must not be probed twice.
    (is (= (length dirs) (length (remove-duplicates dirs :test #'equal))))))

;;; --- a drawing BUILT here, written as DWG ---------------------------
;;;
;;; dwg-write-rejects-a-drawing-built-in-memory: dwg-write-then-read-
;;; round-trips above starts from a PARSED DWG, whose header and tables
;;; come from the file, so it never exercised what a clautolisp session
;;; actually produces. Every such session's SaveAs to .dwg failed, for two
;;; header reasons (a second $ACADVER carrying the product version, and an
;;; integer sysvar over the 16-bit group-70 range), plus the need for the
;;; standard symbol tables.

(test dwg-writes-a-drawing-built-in-memory
  "A drawing created in this process -- standard tables, a product-version
ACADVER sysvar, an out-of-16-bit-range sysvar, and an entity -- writes as
DWG and reads back as one. Both header traps are in place, so this fails
before the 2.2.101 header fixes: DWG_ERR_INVALIDDWG for the duplicate
$ACADVER, DWG_ERR_IOERROR for the group-70 overflow."
  (let* ((d (clautolisp.drawing:make-drawing :version :ac1027))
         (out (format nil "/tmp/clal-dwg-fresh-~D.dwg" (get-internal-real-time))))
    ;; The symbol tables every real drawing has; without them libredwg
    ;; cannot build a DWG at all (DWG_ERR_IOERROR).
    (dolist (spec '((:block-record "*Model_Space" "*Paper_Space")
                    (:layer "0") (:ltype "BYBLOCK" "BYLAYER" "Continuous")
                    (:style "Standard") (:dimstyle "Standard")
                    (:vport "*Active") (:appid "ACAD")))
      (dolist (name (cdr spec))
        (clautolisp.drawing:add-table-record
         d (clautolisp.drawing:make-symbol-table-record
            :kind (car spec) :name name
            :data (list (cons 0 (string-upcase (symbol-name (car spec))))
                        (cons 2 name))))))
    ;; The two header traps, as a cador document carries them.
    (clautolisp.drawing:ensure-drawing-variable d "ACADVER" :kind :string
                                                            :value "2.2.99")
    (clautolisp.drawing:ensure-drawing-variable d "CMPDIFFLIMIT"
                                                :kind :integer :value 10000000)
    (clautolisp.drawing:add-entity
     d (list (cons 0 "LINE") (cons 8 "0")
             (cons 10 0.0d0) (cons 20 0.0d0) (cons 30 0.0d0)
             (cons 11 10.0d0) (cons 21 10.0d0) (cons 31 0.0d0)))
    (unwind-protect
         (progn
           (clautolisp.drawing:write-drawing d out :format :dwg)
           (is (probe-file out))
           (let ((back (clautolisp.drawing:read-drawing out)))
             (is (eq :dwg (clautolisp.drawing:drawing-format back))
                 "the file written must read back as a DWG")
             ;; The ENTITY still does not survive from a drawing built
             ;; ENTIRELY here, and the reason is now known precisely
             ;; (dwg-round-trip-loses-entities): libredwg needs the
             ;; entity's owner handle to RESOLVE -- which it now does,
             ;; group 330 is written and the record carries the handle --
             ;; AND a properly formed BLOCKS section, with the
             ;; *Model_Space BLOCK header carrying its own handle, owner
             ;; and AcDbEntity / AcDbBlockBegin markers. Our writer emits
             ;; a bare BLOCK / ENDBLK pair, so the second half is missing.
             ;; A drawing PARSED from a DWG has both and round-trips its
             ;; entities (dwg-parsed-drawing-keeps-its-entities below).
             (is (zerop (clautolisp.drawing:drawing-entity-count back))
                 "documents what a bare skeleton still loses; see ~
dwg-round-trip-loses-entities")))
      (ignore-errors (delete-file out)))))

(test dwg-writes-a-drawing-with-no-version
  "A drawing created without a version -- what a session's new Drawing.dwg
is -- saves as DWG with no :VERSION: DWG-WRITE-DRAWING falls back to the
drawing's own version (NIL, then the codec's newest). That fallback called
an UNIMPORTED DRAWING-VERSION, an undefined function in this package, and
every such save failed with COM-SAVE-FAILED; the tests above all carry a
version, so only verify:packaged-dwg:windows saw it (2026-10-03)."
  (let ((d (clautolisp.drawing:make-drawing))
        (out (format nil "/tmp/clal-dwg-noversion-~D.dwg" (get-internal-real-time))))
    (dolist (spec '((:block-record "*Model_Space" "*Paper_Space")
                    (:layer "0") (:ltype "BYBLOCK" "BYLAYER" "Continuous")
                    (:style "Standard") (:dimstyle "Standard")
                    (:vport "*Active") (:appid "ACAD")))
      (dolist (name (cdr spec))
        (clautolisp.drawing:add-table-record
         d (clautolisp.drawing:make-symbol-table-record
            :kind (car spec) :name name
            :data (list (cons 0 (string-upcase (symbol-name (car spec))))
                        (cons 2 name))))))
    (is (null (clautolisp.drawing:drawing-version d)) "the premise: no version")
    (unwind-protect
         (progn
           (clautolisp.drawing.dwg:dwg-write-drawing d out)
           (is (probe-file out)))
      (ignore-errors (delete-file out)))))

(test dwg-parsed-drawing-keeps-its-entities
  "A drawing read from a DWG, given one more entity, comes back from a DWG
round trip with ONE MORE than the same drawing round-tripped unchanged.
That is the half dwg-round-trip-loses-entities fixed: an entity is now
written with its owner block record (group 330), which libredwg requires
and our writer did not emit -- a LINE used to vanish into a successful
save.

The comparison is against the SAME drawing round-tripped without the
addition, not against the source, because libredwg's own writer does not
keep every entity type of a rich sample: example_2000.dwg goes in with
228 entities and comes out with 183, and an entity ADDED to it is lost
among them. sample_2000.dwg is small and lossless (6 in, 6 out), which is
why it is the fixture here; example_r13 and example_r14 behave too. What
must hold is the DELTA: adding one entity adds one."
  (let* ((source (sample-dwg "sample_2000.dwg"))
         (plain (clautolisp.drawing:read-drawing source))
         (with-line (clautolisp.drawing:read-drawing source))
         (out-plain (format nil "/tmp/clal-dwg-plain-~D.dwg" (get-internal-real-time)))
         (out-line (format nil "/tmp/clal-dwg-line-~D.dwg" (get-internal-real-time))))
    (clautolisp.drawing:add-entity
     with-line (list (cons 0 "LINE") (cons 8 "0")
                     (cons 10 0.0d0) (cons 20 0.0d0) (cons 30 0.0d0)
                     (cons 11 7.0d0) (cons 21 7.0d0) (cons 31 0.0d0)))
    (unwind-protect
         (progn
           (clautolisp.drawing:write-drawing plain out-plain :format :dwg)
           (clautolisp.drawing:write-drawing with-line out-line :format :dwg)
           (let ((back-plain (clautolisp.drawing:drawing-entity-count
                              (clautolisp.drawing:read-drawing out-plain)))
                 (back-line (clautolisp.drawing:drawing-entity-count
                             (clautolisp.drawing:read-drawing out-line))))
             (is (plusp back-plain) "the sample's entities must survive at all")
             (is (= (1+ back-plain) back-line)
                 "the added entity must survive: ~D without it, ~D with it"
                 back-plain back-line)))
      (ignore-errors (delete-file out-plain))
      (ignore-errors (delete-file out-line)))))

(test dwg-a-drawing-from-the-template-keeps-its-entities
  "dwg-round-trip-loses-entities, the other half: a drawing created from
the DXF TEMPLATE -- not hand-assembled -- writes as DWG and reads back
WITH its entity. The template carries what a bare skeleton cannot: real
symbol table records and properly formed *Model_Space / *Paper_Space block
definitions, which libredwg needs on top of a resolving owner handle.

It is DXF, so creating the drawing needs no native library; only this test
needs one, to write the DWG."
  (let* ((d (clautolisp.drawing:make-drawing-from-template :name "T.dwg"))
         (out (format nil "/tmp/clal-dwg-template-~D.dwg" (get-internal-real-time))))
    (is (probe-file (clautolisp.drawing:drawing-template-path))
        "the template must ship with the drawing system")
    (is (zerop (clautolisp.drawing:drawing-entity-count d))
        "a new drawing from the template starts with no entities")
    (is (plusp (hash-table-count (clautolisp.drawing:drawing-blocks d)))
        "but it does carry block definitions")
    (clautolisp.drawing:add-entity
     d (list (cons 0 "LINE") (cons 8 "0")
             (cons 10 0.0d0) (cons 20 0.0d0) (cons 30 0.0d0)
             (cons 11 7.0d0) (cons 21 7.0d0) (cons 31 0.0d0)))
    (unwind-protect
         (progn
           (clautolisp.drawing:write-drawing d out :format :dwg)
           (let ((back (clautolisp.drawing:read-drawing out)))
             (is (eq :dwg (clautolisp.drawing:drawing-format back)))
             (is (= 1 (clautolisp.drawing:drawing-entity-count back))
                 "the entity must survive: this is what a hand-built ~
skeleton loses")))
      (ignore-errors (delete-file out)))))

(test dwg-has-what-a-dxf-file-leaves-out
  ;; libredwg takes 0 for the groups that a DXF file may leave out (2.6.213): a dimension style of the name alone had texts and
  ;; arrows of size 0, and AutoCAD found errors, or refused the file for a spline
  (let ((d (clautolisp.drawing:make-drawing-from-template :name "T.dwg"))
        (style (clautolisp.drawing:make-symbol-table-record
                :kind :dimstyle :name "BARE"
                :data (list (cons 0 "DIMSTYLE") (cons 100 "AcDbSymbolTableRecord") (cons 100 "AcDbDimStyleTableRecord")
                            (cons 2 "BARE") (cons 70 0) (cons 42 0.5d0)))))
    (clautolisp.drawing:add-table-record d style)
    (clautolisp.drawing:add-table-record
     d (clautolisp.drawing:make-symbol-table-record
        :kind :block-record :name "*D1"
        :data (list (cons 0 "BLOCK_RECORD") (cons 100 "AcDbSymbolTableRecord") (cons 100 "AcDbBlockTableRecord") (cons 2 "*D1"))))
    (clautolisp.drawing:add-block
     d "*D1" (list (cons 0 "BLOCK") (cons 100 "AcDbEntity") (cons 8 "0") (cons 100 "AcDbBlockBegin") (cons 2 "*D1") (cons 70 1)
                   (list 10 0d0 0d0 0d0) (cons 3 "*D1") (cons 1 "")))
    (clautolisp.drawing:add-entity
     d (list (cons 0 "SPLINE") (cons 100 "AcDbEntity") (cons 8 "0") (cons 100 "AcDbSpline") (cons 70 1064) (cons 71 3)
             (cons 72 0) (cons 73 0) (cons 74 3) (cons 44 0d0)
             (list 11 0d0 0d0 0d0) (list 11 5d0 5d0 0d0) (list 11 10d0 0d0 0d0)))
    (flet ((value (code data) (cdr (find-if (lambda (pair) (and (consp pair) (eql code (car pair)))) data))))
      (dolist (version '(:ac1021 :ac1032))
        (uiop:with-temporary-file (:pathname out :type "dwg")
          (clautolisp.drawing:write-drawing d out :format :dwg :version version)
          (let* ((back (clautolisp.drawing:read-drawing out))
                 (record (clautolisp.drawing:find-table-record back :dimstyle "BARE"))
                 (data (and record (clautolisp.drawing:symbol-table-record-data record))))
            (is (not (null record)))
            (is (eql 0.5d0 (value 42 data)) "~A: its own value stays" version)
            ;; left out again where it is the default
            (is (member (value 140 data) '(nil 0.18d0)) "~A: the height of the texts is ~S" version (value 140 data))
            (is (member (value 41 data) '(nil 0.18d0)) "~A: the size of the arrows is ~S" version (value 41 data))
            (is (member (value 271 data) '(nil 4)) "~A: the decimals are ~S" version (value 271 data))
            (is (not (null (clautolisp.drawing:find-block back "*D1"))) "~A: no *D1" version)
            (is (= 1 (clautolisp.drawing:drawing-entity-count back)) "~A" version)))))
    ;; an ordinary DXF file goes on leaving them out
    (uiop:with-temporary-file (:pathname out :type "dxf")
      (clautolisp.drawing:write-drawing d out :format :dxf-ascii :version :ac1032)
      (let ((data (clautolisp.drawing:symbol-table-record-data
                   (clautolisp.drawing:find-table-record (clautolisp.drawing:read-drawing out) :dimstyle "BARE"))))
        (is (null (find-if (lambda (pair) (and (consp pair) (eql 140 (car pair)))) data)))))))

;;; --- choosing among candidate native libraries --------------------
;;;
;;; clautolisp-distributed-native-libraries-not-loaded, measured on the
;;; Windows runner 2026-09-26: a complete installed release FAILED to save a
;;; DWG because the search took the first candidate that EXISTED -- the
;;; development tree's clal_dwg.dll, which has no libredwg.dll beside it --
;;; and died on it, although the program's own lib/clautolisp/<os>/<arch>/
;;; carried a complete pair. On ELF the same wrong pick is invisible (the dev
;;; copy's rpath resolves its dependency), which is why the Linux check had
;;; been passing without ever loading the installed library.
;;;
;;; The choice is tested here with injected probe/try functions: no real
;;; library, no platform dependency, and the Windows case reproducible on
;;; Linux.

(defun %fake-shim-selection (candidates existing usable)
  "Run the selection over CANDIDATES where EXISTING names the ones on disk and
USABLE the ones that load. Returns (values PATH SKIPPED-NAMES)."
  (multiple-value-bind (path skipped)
      (clautolisp.drawing.dwg::%select-usable-shim
       candidates
       :probe (lambda (p) (member p existing :test #'equal))
       :try (lambda (p)
              (if (member p usable :test #'equal)
                  t
                  (values nil "no libredwg.dll beside it"))))
    (values path (mapcar #'car skipped))))

(test shim-selection-falls-through-an-existing-but-unusable-candidate
  (let ((dev "/checkout/drawing-dwg/source/clal_dwg.dll")
        (installed "/prefix/lib/clautolisp/windows/x86-64/clal_dwg.dll"))
    ;; The reported case: both exist, the dev one cannot load.
    (multiple-value-bind (path skipped)
        (%fake-shim-selection (list dev installed) (list dev installed) (list installed))
      (is (equal installed path)
          "the installed library must be used when the dev copy cannot load")
      (is (equal (list dev) skipped)
          "and the skipped candidate is reported, so nobody silently runs an ~
older library"))))

(test shim-selection-prefers-the-first-usable-candidate
  (let ((dev "/checkout/drawing-dwg/source/clal_dwg.so")
        (installed "/prefix/lib/clautolisp/linux/x86-64/clal_dwg.so"))
    ;; A developer's own build still wins when it works: the order is right,
    ;; only the give-up-on-first-existing was wrong.
    (multiple-value-bind (path skipped)
        (%fake-shim-selection (list dev installed) (list dev installed)
                              (list dev installed))
      (is (equal dev path))
      (is (null skipped)))))

(test shim-selection-skips-what-is-not-on-disk
  (let ((absent "/nowhere/clal_dwg.so")
        (installed "/prefix/lib/clautolisp/linux/x86-64/clal_dwg.so"))
    (multiple-value-bind (path skipped)
        (%fake-shim-selection (list absent installed) (list installed) (list installed))
      (is (equal installed path))
      (is (null skipped) "a candidate that does not exist is not a rejection"))))

(test shim-selection-reports-every-rejection-when-none-works
  (let ((a "/a/clal_dwg.dll") (b "/b/clal_dwg.dll"))
    (multiple-value-bind (path skipped)
        (%fake-shim-selection (list a b) (list a b) '())
      (is (null path))
      (is (equal (list a b) skipped)
          "all of them, in order: the error message names each one and why"))))

;;; --- the ORDER of the candidate directories -----------------------
;;;
;;; The fall-through above keeps a broken candidate from ending the search;
;;; this is the root cause it was masking. A library shipped BESIDE THE
;;; PROGRAM belongs to that program; a build tree merely happens to be on the
;;; same machine. The Windows run of 2026-09-26 had an installed release load
;;; the checkout's clal_dwg.dll and fail to save.

(test native-library-order-puts-the-program-before-the-development-tree
  (let ((program "/prefix/lib/clautolisp/windows/x86-64/")
        (dev "/checkout/clautolisp/drawing-dwg/source/")
        (installed "/usr/share/common-lisp/.../")
        (override "/from/the/environment/"))
    ;; the whole order, with every piece present
    (is (equal (list override program dev installed)
               (clautolisp.drawing.dwg::%native-library-directories
                :override override :program-dirs (list program)
                :dev-dir dev :installed-libdir installed)))
    ;; an explicit instruction still outranks everything
    (is (equal override
               (first (clautolisp.drawing.dwg::%native-library-directories
                       :override override :program-dirs (list program)
                       :dev-dir dev))))
    ;; the case that was wrong: program before dev tree
    (is (equal (list program dev)
               (clautolisp.drawing.dwg::%native-library-directories
                :program-dirs (list program) :dev-dir dev)))))

(test native-library-order-leaves-a-developer-with-the-development-tree
  ;; Running from a checkout there is no program-owned library at all (the host
  ;; Lisp's prefix carries none), so the dev tree is still first -- which is
  ;; why this order costs a developer nothing.
  (let ((dev "/checkout/clautolisp/drawing-dwg/source/"))
    (is (equal (list dev)
               (clautolisp.drawing.dwg::%native-library-directories
                :program-dirs '() :dev-dir dev)))))

(test native-library-order-keeps-several-program-prefixes-in-order
  ;; Two layouts ship (below libexec, and plain bin/); both are candidates and
  ;; the more specific one stays first.
  (let ((a "/prefix/lib/clautolisp/linux/x86-64/")
        (b "/other/lib/clautolisp/linux/x86-64/")
        (dev "/checkout/clautolisp/drawing-dwg/source/"))
    (is (equal (list a b dev)
               (clautolisp.drawing.dwg::%native-library-directories
                :program-dirs (list a b) :dev-dir dev)))))

(test native-library-directories-is-duplicate-free-and-ordered-for-real
  ;; The real function, in this image: whatever it yields, it must be free of
  ;; duplicates and must not put the development tree before a program
  ;; directory. (In the test image the host Lisp owns no clautolisp library, so
  ;; this mostly proves the wiring is the pure function above.)
  (let* ((dirs (clautolisp.drawing.dwg::native-library-directories))
         (dev (uiop:pathname-directory-pathname
               (asdf:system-relative-pathname
                :clautolisp/drawing-dwg "drawing-dwg/source/x")))
         (dev-at (position dev dirs :test #'equal))
         (program-at (position-if (lambda (d)
                                    (search "lib/clautolisp/"
                                            (namestring d)))
                                  dirs)))
    (is (equal dirs (remove-duplicates dirs :test #'equal :from-end t)))
    (is (integerp dev-at) "the development tree is among the candidates")
    ;; FIVEAM:IS-TRUE, not IS: IS evaluates the arguments of the form it checks to
    ;; report them, so (< program-at dev-at) ran even when PROGRAM-AT was NIL --
    ;; never the case until a bare Lisp stopped counting as the program.
    (fiveam:is-true (or (null program-at) (< program-at dev-at))
                    "a program-owned directory, when there is one, comes first")))

;;; --- the libredwg DLL's name is toolchain-dependent ----------------
;;;
;;; Measured on the Windows runner (2026-09-26): MSYS2 links libredwg as
;;; msys-redwg.dll. The pre-load check hard-coded "libredwg.dll", so a
;;; correctly installed pair was reported as a shim without its dependency --
;;; twice, once blaming the development tree and once the installed prefix.

(test libredwg-dependency-is-recognised-under-every-toolchain-spelling
  (flet ((found (&rest names)
           (let ((hit (clautolisp.drawing.dwg::%libredwg-dependency-in
                       (mapcar #'pathname names))))
             (and hit (file-namestring hit)))))
    ;; the spelling that actually shipped on the runner
    (is (equal "msys-redwg.dll" (found "/lib/clal_dwg.dll" "/lib/msys-redwg.dll")))
    ;; and the others in the wild
    (is (equal "libredwg.dll" (found "/lib/libredwg.dll")))
    (is (equal "libredwg-0.dll" (found "/lib/libredwg-0.dll")))
    (is (equal "cygredwg-0.dll" (found "/lib/cygredwg-0.dll")))
    (is (equal "redwg.dll" (found "/lib/redwg.dll")))
    ;; case does not decide it
    (is (equal "LibReDWG.dll" (found "/lib/LibReDWG.dll")))))

(test libredwg-dependency-does-not-mistake-the-shim-for-itself
  ;; clal_dwg contains "dwg" but not "redwg" -- which is why that is the test.
  (is (null (clautolisp.drawing.dwg::%libredwg-dependency-in
             (list (pathname "/lib/clal_dwg.dll")))))
  (is (null (clautolisp.drawing.dwg::%libredwg-dependency-in '())))
  ;; an unrelated DLL beside it is not the dependency either
  (is (null (clautolisp.drawing.dwg::%libredwg-dependency-in
             (list (pathname "/lib/clal_dwg.dll") (pathname "/lib/zlib1.dll"))))))

(defun %write-pe-importing (path dll-names)
  "Write at PATH a minimal PE32+ image whose import table names DLL-NAMES: a
DOS header, PE/COFF header, optional header with the import data directory,
one section holding the import descriptors and the names. Enough for
%PE-IMPORTED-DLL-NAMES, which is all it is for."
  (let ((v (make-array #x400 :element-type '(unsigned-byte 8) :initial-element 0)))
    (flet ((u16 (at x) (setf (aref v at) (ldb (byte 8 0) x) (aref v (1+ at)) (ldb (byte 8 8) x)))
           (u32 (at x) (loop for i below 4 do (setf (aref v (+ at i)) (ldb (byte 8 (* 8 i)) x)))))
      (u16 0 #x5A4D) (u32 #x3C #x80)                      ; MZ, e_lfanew
      (u32 #x80 #x00004550)                               ; PE\0\0
      (u16 #x84 #x8664) (u16 #x86 1) (u16 #x94 #xF0)      ; machine, 1 section, opt size
      (u16 #x98 #x20B)                                    ; PE32+
      (u32 (+ #x98 108) 16)                               ; NumberOfRvaAndSizes
      (u32 (+ #x98 112 8) #x1000) (u32 (+ #x98 112 12) 60) ; import directory
      (let ((s (+ #x98 #xF0)))                            ; the section header
        (u32 (+ s 8) #x200) (u32 (+ s 12) #x1000) (u32 (+ s 16) #x200) (u32 (+ s 20) #x200))
      (loop for name in dll-names
            for i from 0
            for d = (+ #x200 (* 20 i))                    ; descriptor (file = rva - #xE00)
            for name-rva = (+ #x1100 (* 32 i))
            do (u32 (+ d 12) name-rva)
               (u32 (+ d 16) (+ #x1180 (* 8 i)))
               (loop for c across name
                     for j from 0
                     do (setf (aref v (+ (- name-rva #xE00) j)) (char-code c)))))
    (with-open-file (out path :direction :output :element-type '(unsigned-byte 8)
                              :if-exists :supersede)
      (write-sequence v out))
    path))

(test pe-import-table-names-the-shims-dependencies
  (uiop:with-temporary-file (:pathname shim :type "dll" :keep nil)
    (%write-pe-importing shim '("KERNEL32.dll" "msys-redwg.dll"))
    (is (equal '("KERNEL32.dll" "msys-redwg.dll")
               (clautolisp.drawing.dwg::%pe-imported-dll-names shim))))
  ;; not a PE image: NIL, never an error
  (uiop:with-temporary-file (:pathname junk :type "dll" :keep nil)
    (with-open-file (out junk :direction :output :if-exists :supersede)
      (write-string "not a library" out))
    (is (null (clautolisp.drawing.dwg::%pe-imported-dll-names junk)))))

(test a-stale-libredwg-beside-the-shim-is-not-chosen
  "windows-upgrade-selects-stale-libredwg: after an upgrade the prefix held the
obsolete libredwg.dll AND the current msys-redwg.dll; the first redwg name in
directory order -- the stale one -- was preloaded, and every DWG save failed.
The dependency is the one the shim's import table names."
  (let ((dir (uiop:ensure-directory-pathname
              (merge-pathnames (format nil "clal-dwg-upgrade-~36R/"
                                       (random (expt 36 8) (make-random-state t)))
                               (uiop:temporary-directory)))))
    (unwind-protect
         (progn
           (ensure-directories-exist dir)
           (%write-pe-importing (merge-pathnames "clal_dwg.dll" dir)
                                '("KERNEL32.dll" "msys-redwg.dll"))
           (dolist (stale '("libredwg.dll" "msys-redwg.dll"))
             (with-open-file (out (merge-pathnames stale dir) :direction :output
                                                               :if-exists :supersede)
               (write-string stale out)))
           (is (equal "msys-redwg.dll"
                      (file-namestring
                       (clautolisp.drawing.dwg::%libredwg-dependency-beside
                        dir (merge-pathnames "clal_dwg.dll" dir)))))
           ;; without the shim to read: the name search, as before
           (is (search "redwg" (file-namestring
                                (clautolisp.drawing.dwg::%libredwg-dependency-beside dir))))
           ;; a shim that cannot be read falls back to the name search too
           (with-open-file (out (merge-pathnames "broken.dll" dir) :direction :output
                                                                   :if-exists :supersede)
             (write-string "x" out))
           (is (search "redwg" (file-namestring
                                (clautolisp.drawing.dwg::%libredwg-dependency-beside
                                 dir (merge-pathnames "broken.dll" dir))))))
      (uiop:delete-directory-tree dir :validate t :if-does-not-exist :ignore))))

(test a-bare-lisp-runtime-is-not-the-program
  "alfe-clautolisp-backend-semantic-parity: a checkout runs in a bare Lisp,
whose prefix is the Lisp's -- on the macOS runner /opt/local, clautolisp's own
default install prefix -- so its lib/clautolisp/ must not be searched. A
clautolisp / alfe executable image's prefix is searched."
  (dolist (bare '("/opt/local/bin/sbcl" "/usr/local/bin/SBCL"
                  "/opt/ccl/dx86cl64" "C:/ccl/wx86cl64.exe" "/usr/bin/ccl"))
    (is (clautolisp.drawing.dwg::bare-lisp-runtime-p (pathname bare))
        "~A is a bare Lisp" bare))
  (dolist (program '("/opt/local/libexec/clautolisp/binaries/darwin/arm64/clautolisp-sbcl"
                     "/opt/local/bin/alfe-sbcl" "C:/clautolisp/bin/clautolisp-sbcl.exe"))
    (is (not (clautolisp.drawing.dwg::bare-lisp-runtime-p (pathname program)))
        "~A is a clautolisp program" program))
  (is (not (clautolisp.drawing.dwg::bare-lisp-runtime-p nil))))
;;; --- Real vendor templates (.dwt) ---------------------------------
;;;
;;; A .dwt is a .dwg (the same format; only the extension differs), and
;;; PROBE-DRAWING-FORMAT reads it as one. The vendors' templates cannot be
;;; committed (they are theirs), so this test reads the ones installed where
;;; it runs, named by CLAUTOLISP_TEST_DWT: entries separated by ";", each
;;; PATH or PATH|PRODUCT-UNITS[-VERSION] (bricscad-imperial-26, autocad-metric ...). It
;;; checks what a reader must get right -- the format, the header, the
;;; named-object dictionary as handle-addressed objects -- and, for an entry
;;; naming the set the entget-pointers probe measured on that very template
;;; (cador's *MEASURED-DEFAULT-OBJECTS*), that the NOD's entries ARE those the
;;; CAD listed and MEASUREMENT is the template's. The test:dwt:macos job sets
;;; it to thalassa's BricsCAD V26 and AutoCAD 2026 templates. Unset: nothing
;;; to read, the test passes vacuously.

(defun %vendor-template-entries ()
  "((PATH . SET-KEY-or-NIL) ...) from CLAUTOLISP_TEST_DWT."
  (let ((value (uiop:getenv "CLAUTOLISP_TEST_DWT")))
    (loop for entry in (and value (uiop:split-string value :separator ";"))
          for (path key) = (uiop:split-string entry :separator "|")
          unless (string= "" (string-trim " " path))
            collect (cons (string-trim " " path)
                          ;; PRODUCT-UNITS[-VERSION] -> (PRODUCT UNITS VERSION), the
                          ;; key cador's measured sets have had since 2.3.61; no
                          ;; version: the newest set (CADOR's %MEASURED-SET)
                          (and key (plusp (length key))
                               (destructuring-bind (product units &optional version)
                                   (uiop:split-string key :separator "-")
                                 (list (intern (string-upcase product) :keyword)
                                       (intern (string-upcase units) :keyword)
                                       (and version (parse-integer version :junk-allowed t)))))))))

(defun %dwg-version-number (path)
  "The release number of the DWG at PATH, from its AC10nn magic (1014 for
R14, 1015 for R2000 ...), or 0."
  (with-open-file (in path :element-type '(unsigned-byte 8))
    (let ((magic (make-array 6 :element-type '(unsigned-byte 8))))
      (read-sequence magic in)
      (or (ignore-errors (parse-integer (map 'string #'code-char (subseq magic 2))))
          0))))

(defparameter *nod-entries-by-release*
  ;; (ENTRY . FIRST-RELEASE): what a drawing's NOD holds from that release on
  '(("ACAD_GROUP" . 1012) ("ACAD_LAYOUT" . 1015) ("ACAD_PLOTSTYLENAME" . 1015)
    ("ACAD_MATERIAL" . 1021)))

(defun %nod-keys (drawing)
  (mapcar #'car (clautolisp.drawing:dictionary-object-entries
                 drawing (clautolisp.drawing:drawing-root-dictionary-handle drawing))))

(test dwg-reads-vendor-templates
  (dolist (entry (%vendor-template-entries))
    (destructuring-bind (path . key) entry
      (is (probe-file path) "~A: no such template" path)
      (when (probe-file path)
        (let* ((drawing (clautolisp.drawing:read-drawing path))
               (keys (%nod-keys drawing))
               (measurement (clautolisp.drawing:drawing-variable drawing "MEASUREMENT")))
          (is (eq :dwg (clautolisp.drawing:drawing-format drawing)) "~A read as DWG" path)
          (is (not (null (clautolisp.drawing:drawing-root-dictionary-handle drawing)))
              "~A: its named-object dictionary" path)
          ;; the entries its release has (an R14 template has no layouts)
          (let ((release (%dwg-version-number path)))
            (loop for (k . since) in *nod-entries-by-release*
                  when (>= release since)
                    do (is (member k keys :test #'string=)
                           "~A (AC~D): NOD lacks ~A (has ~S)" path release k keys))
            (when (>= release 1015)
              (let ((layouts (clautolisp.drawing:dictionary-member-handle
                              drawing (clautolisp.drawing:drawing-root-dictionary-handle drawing)
                              "ACAD_LAYOUT")))
                (is (and layouts
                         (clautolisp.drawing:dictionary-member-handle drawing layouts "Model"))
                    "~A: no Model layout" path))))
          (is (member measurement '(0 1)) "~A: MEASUREMENT ~S" path measurement)
          (when key
            (let ((measured (clautolisp.cador::%measured-set
                             key clautolisp.cador::*measured-default-objects*)))
              (is (not (null measured)) "~A: no measured set ~S" path key)
              (when measured
                (is (equal (mapcar #'first measured) keys)
                    "~A: NOD ~S, but the CAD listed ~S" path keys (mapcar #'first measured))
                (is (eql (if (eq (second key) :imperial) 0 1) measurement)
                    "~A: MEASUREMENT ~S for ~S" path measurement key)))))))))

(test an-attribute-definition-of-several-lines-stays-one
  (let* ((d (clautolisp.drawing:make-drawing-from-template :name "T.dwg"))
         (out (format nil "~Aclal-dwg-lines-~D.dwg" (namestring (uiop:temporary-directory)) (get-internal-real-time)))
         (lines '((101 . "Embedded Object") (10 3d0 6.5d0 0d0) (40 . 2.5d0) (41 . 12d0) (46 . 0d0) (71 . 1) (72 . 5) (1 . "one\\Ptwo")
                  (7 . "Standard") (210 0d0 0d0 1d0) (11 1d0 0d0 0d0) (42 . 5.5d0) (43 . 6.7d0) (73 . 1) (44 . 1d0))))
    (clautolisp.drawing:add-entity
     d (clautolisp.drawing:joined-attribute
        '((0 . "ATTDEF") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbText") (10 3d0 4d0 0d0) (40 . 2.5d0) (1 . "val") (7 . "Standard")
          (72 . 0) (11 3d0 6.5d0 0d0) (100 . "AcDbAttributeDefinition") (3 . "P") (2 . "TAG") (70 . 0) (74 . 3))
        lines))
    (unwind-protect
         (progn
           (clautolisp.drawing:write-drawing d out :format :dwg :version :ac1032)
           (let ((back nil))
             (clautolisp.drawing:map-entities (lambda (entity) (when (eq :attdef (clautolisp.drawing:entity-handle-kind entity)) (setf back entity)))
                                              (clautolisp.drawing:read-drawing out))
             (multiple-value-bind (own rest) (clautolisp.drawing:attribute-parts (clautolisp.drawing:entity-handle-data back))
               (is (equal '("val" "TAG" "0" 3) (loop for code in '(1 2 8 74) collect (cdr (assoc code own)))))
               (is (equal "one\\Ptwo" (cdr (assoc 1 rest))))
               (is (equal '(12d0 5.5d0 6.7d0) (loop for code in '(41 42 43) collect (cdr (assoc code rest))))))))
      (ignore-errors (delete-file out)))))

(test section-planes-stay-out-of-a-dwg-file-and-that-is-said
  (let ((d (clautolisp.drawing:make-drawing-from-template :name "T.dwg"))
        (out (format nil "~Aclal-dwg-section-~D.dwg" (namestring (uiop:temporary-directory)) (get-internal-real-time)))
        (said nil) (types '()))
    (clautolisp.drawing:add-entity d '((0 . "SECTIONOBJECT") (8 . "0") (100 . "AcDbSection") (90 . 1) (91 . 4) (1 . "A") (10 0d0 0d0 1d0)
                                       (40 . 5d0) (41 . 5d0) (70 . 70) (62 . 9) (92 . 2) (11 0d0 0d0 0d0) (11 9d0 0d0 0d0) (93 . 0)))
    (clautolisp.drawing:add-entity d '((0 . "LINE") (8 . "0") (10 0d0 0d0 0d0) (11 1d0 0d0 0d0)))
    (unwind-protect
         (progn
           (setf said (with-output-to-string (*error-output*) (clautolisp.drawing:write-drawing d out :format :dwg :version :ac1032)))
           (clautolisp.drawing:map-entities (lambda (entity) (push (clautolisp.drawing:entity-handle-kind entity) types))
                                            (clautolisp.drawing:read-drawing out))
           (is (search "without 1 section plane:" said))
           (is (member :line types))
           (is (not (member :sectionobject types))))
      (ignore-errors (delete-file out)))))

(test the-values-of-ldata-stay-out-of-a-dwg-file-and-that-is-said
  (let ((d (clautolisp.drawing:make-drawing-from-template :name "T.dwg")) (said nil)
        (out (format nil "~Aclal-dwg-ldata-~D.dwg" (namestring (uiop:temporary-directory)) (get-internal-real-time))))
    (dotimes (number 2)
      (clautolisp.drawing:add-entity d `((0 . "VLO-VL") (330 . "C") (100 . "vlo_VL") (90 . -64512) (91 . ,number))))
    (unwind-protect
         (progn
           (setf said (with-output-to-string (*error-output*) (clautolisp.drawing:write-drawing d out :format :dwg :version :ac1032)))
           (is (search "without 2 values of VLAX-LDATA-PUT" said)))
      (ignore-errors (delete-file out)))))

(defun %cell-groups (text &key (flags 0) (merged 0) (wide 1) field right)
  "The groups of a cell of a table that shows TEXT; RIGHT is the lineweight of its right line."
  `((171 . 1) (172 . ,(if right 2 0)) (173 . ,merged) (174 . 0) (175 . ,wide) (176 . 1) (91 . ,(if right (+ 2048 flags) flags))
    (178 . 0) (145 . 0d0) ,@(when right `((275 . ,right))) (92 . 0)
    ,@(when field `((344 . ,field)))
    (301 . "CELL_VALUE") (93 . 6) (90 . 4) (1 . ,text) (94 . 0) (300 . "") (302 . ,text) (304 . "ACVALUE_END")))

(defun %row-style-groups (text-style height alignment fill hidden weight color)
  "The groups of one kind of rows of a table style; HIDDEN is the number of the line that is not shown."
  `((7 . ,text-style) (140 . ,height) (170 . ,alignment) (62 . ,color) (63 . ,fill) (283 . 1) (90 . 4) (91 . 0) (1 . "")
    ,@(loop for line below 6
            append `((,(+ 274 line) . ,weight) (,(+ 284 line) . ,(if (= line hidden) 0 1)) (,(+ 64 line) . ,(+ line color))))))

(test a-table-style-keeps-its-rows-in-a-dwg-file
  (dolist (version '(:ac1015 :ac1018 :ac1021 :ac1024 :ac1032))
    (let* ((d (clautolisp.drawing:make-drawing-from-template :name "T.dwg"))
           (out (format nil "~Aclal-dwg-style-~D.dwg" (namestring (uiop:temporary-directory)) (get-internal-real-time)))
           (rows (append (%row-style-groups "Standard" 0.31d0 4 2 1 30 1) (%row-style-groups "Standard" 0.42d0 6 7 5 50 11)
                         (%row-style-groups "Standard" 0.53d0 8 30 3 -1 21)))
           (codes '(7 140 170 62 63 283 274 284 64 275 285 65 276 286 66 277 287 67 278 288 68 279 289 69))
           (data nil))
      (clautolisp.drawing:add-entity
       d `((0 . "TABLESTYLE") (330 . ,(clautolisp.drawing:drawing-root-dictionary-handle d)) (100 . "AcDbTableStyle") (280 . 0)
           (3 . "Mine") (70 . 1) (71 . 0) (40 . 0.25d0) (41 . 0.125d0) (280 . 0) (281 . 0) ,@rows))
      (unwind-protect
           (progn
             (clautolisp.drawing:write-drawing d out :format :dwg :version version)
             (clautolisp.drawing:map-entities (lambda (entity)
                                                (let ((groups (clautolisp.drawing:entity-handle-data entity)))
                                                  (when (equal "TABLESTYLE" (cdr (assoc 0 groups))) (setf data groups))))
                                              (clautolisp.drawing:read-drawing out))
             (is (equalp '("Mine" 1 0.25d0 0.125d0) (loop for code in '(3 70 40 41) collect (cdr (assoc code data))))
                 "~A: head ~S" version data)
             (flet ((of-rows (groups) (remove-if-not (lambda (pair) (member (car pair) codes)) (member 7 groups :key #'car))))
               (is (equalp (of-rows rows) (of-rows data)) "~A: rows ~S" version (of-rows data))))
        (ignore-errors (delete-file out))))))

(test a-table-keeps-its-cells-in-a-dwg-file
  ;; and its field, which names an object that LibreDWG's reader gives up
  (dolist (version '(:ac1015 :ac1018 :ac1021 :ac1024 :ac1032))
    (let* ((d (clautolisp.drawing:make-drawing-from-template :name "T.dwg"))
           (out (format nil "~Aclal-dwg-table-~D.dwg" (namestring (uiop:temporary-directory)) (get-internal-real-time)))
           (field (clautolisp.drawing:entity-handle-id
                   (clautolisp.drawing:add-entity
                    d `((0 . "FIELD") (330 . ,(clautolisp.drawing:drawing-root-dictionary-handle d)) (100 . "AcDbField") (1 . "AcExpr")
                        (2 . "\\AcExpr (1+2)") (90 . 0) (97 . 0) (91 . 63) (92 . 0) (94 . 59) (95 . 2) (96 . 0) (300 . "")
                        (93 . 1) (6 . "KEY") (93 . 2) (90 . 1) (91 . 63) (94 . 0) (300 . "") (302 . "") (304 . "ACVALUE_END")
                        (7 . "ACFD_FIELD_VALUE") (93 . 4) (90 . 2) (140 . 3d0) (94 . 0) (300 . "") (302 . "3.0") (304 . "ACVALUE_END")
                        (301 . "3.0") (98 . 3))))))
      (clautolisp.drawing:add-entity
       d `((0 . "ACAD_TABLE") (8 . "0") (100 . "AcDbEntity") (100 . "AcDbBlockReference") (2 . "*T1") (10 40d0 30d0 0d0) (100 . "AcDbTable")
           (280 . 0) (342 . "0") (11 1d0 0d0 0d0) (90 . 6) (91 . 2) (92 . 2) (93 . 13) (94 . 40960) (95 . 40960) (96 . 0)
           (70 . 0) (40 . 2.5d0) (280 . 1) (275 . 15) (65 . 3) (277 . 20) (63 . 4) (141 . 9d0) (141 . 11d0) (142 . 40d0) (142 . 50d0)
           ,@(%cell-groups "côté" :wide 2) ,@(%cell-groups "" :merged 1) ,@(%cell-groups "one") ,@(%cell-groups "3.0" :field field :right 35)))
      (unwind-protect
           (let ((data nil) (value nil))
             (clautolisp.drawing:write-drawing d out :format :dwg :version version)
             (clautolisp.drawing:map-entities (lambda (entity)
                                                (let ((groups (clautolisp.drawing:entity-handle-data entity)))
                                                  (cond ((equal "ACAD_TABLE" (cdr (assoc 0 groups))) (setf data groups))
                                                        ((equal "FIELD" (cdr (assoc 0 groups))) (setf value groups)))))
                                              (clautolisp.drawing:read-drawing out))
             (flet ((all (code) (loop for (c . v) in data when (eql c code) collect v)))
               (is (equal '(40d0 30d0 0d0) (cdr (assoc 10 data))) "~A: place ~S" version (cdr (assoc 10 data)))
               (is (equal '(9d0 11d0) (all 141)) "~A: heights ~S" version (all 141))
               (is (equal '(40d0 50d0) (all 142)) "~A: widths ~S" version (all 142))
               (is (equal '(2 1 1 1) (all 175)) "~A: merged ~S" version (all 175))
               (is (equal '("côté" "one") (remove "" (subseq (append (all 1) (list "" "" "")) 0 3) :test #'equal))
                   "~A: texts ~S" version (all 1))
               (is (equal 1 (car (last (all 280)))) "~A: title suppressed ~S" version (all 280))
               (is (equalp (list field) (all 344)) "~A: fields ~S" version (all 344))
               ;; the lines of the rows of data: inside, across, and left
               (is (equal '(40960 40960 0) (mapcar (lambda (code) (first (all code))) '(94 95 96)))
                   "~A: lines ~S" version (mapcar #'all '(94 95 96)))
               (is (equal '((275 15 35) (65 3) (277 20) (63 4)) (loop for code in '(275 65 277 63) collect (cons code (all code))))
                   "~A: their looks ~S" version (mapcar #'all '(275 65 277 63)))
               (is (equal "\\AcExpr (1+2)" (cdr (assoc 2 value))) "~A: field ~S" version value)
               (is (equal 3d0 (cdr (assoc 140 value))) "~A: value ~S" version value)))
        (ignore-errors (delete-file out))))))

;;; The drawings that LibreDWG is tested with are full of rich objects. They come with its sources, which a build that has the
;;; library only does not have: the test passes then.

(defun %sample (year)
  (probe-file (asdf:system-relative-pathname "clautolisp" (format nil "third-party/libredwg/test/test-data/example_~A.dwg" year))))

(defun %objects-by-handle (drawing)
  (let ((table (make-hash-table :test #'equalp)))
    (clautolisp.drawing:map-entities
     (lambda (entity) (setf (gethash (clautolisp.drawing:entity-handle-id entity) table) (clautolisp.drawing:entity-handle-data entity)))
     drawing)
    table))

(defun %same-value-p (a b)
  (cond ((and (realp a) (realp b)) (< (abs (- a b)) (* 1d-9 (+ 1 (abs a) (abs b)))))
        ((and (consp a) (consp b)) (and (%same-value-p (car a) (car b)) (%same-value-p (cdr a) (cdr b))))
        (t (equalp a b))))

(test drawings-read-from-dwg-files-are-saved-again-whole
  "Each sample in three formats has all its objects but those that are left out, which is said; those that a format holds as they are
come back so. AutoCAD 2022 opened all eighteen files without an error in its AUDIT."
  (dolist (year '(2000 2007 2013 2018))
    (when (%sample year)
      (let* ((d (let ((*error-output* (make-broadcast-stream))) (clautolisp.drawing:read-drawing (%sample year)))) (before (%objects-by-handle d)))
        (dolist (version '(:ac1015 :ac1021 :ac1032))
          (let ((out (format nil "~Aclal-dwg-again-~D.dwg" (namestring (uiop:temporary-directory)) (get-internal-real-time))) (said nil))
            (unwind-protect
                 (progn
                   (setf said (with-output-to-string (*error-output*)
                                (clautolisp.drawing:write-drawing d out :format :dwg :version version)))
                   (is (search "without 1 associative action (" said) "~A ~A: ~A" year version said)
                   (let ((after (%objects-by-handle (clautolisp.drawing:read-drawing out))) (gone '()) (changed '()))
                     (maphash (lambda (handle data)
                                (let ((type (cdr (assoc 0 data))) (again (gethash handle after)))
                                  (cond ((null again) (pushnew type gone :test #'equal))
                                        ;; the solids: of the same records, whatever their version
                                        ((member type '("3DSOLID" "REGION") :test #'equal)
                                         (flet ((names (data) (mapcar #'first (clautolisp.drawing:acis-typed-records (clautolisp.drawing:acis-lines data)))))
                                           (is (< 5 (length (names data))) "~A ~A" year handle)
                                           (is (equal (names data) (names again)) "~A ~A ~A" year version handle)))
                                        ((and (member type '("INSERT" "POLYLINE" "VERTEX" "SPLINE" "HATCH" "LWPOLYLINE" "TEXT" "DIMASSOC" "GROUP" "SCALE"
                                                             "ACSH_SWEEP_CLASS" "ACSH_HISTORY_CLASS" "ACAD_EVALUATION_GRAPH" "MLINESTYLE")
                                                      :test #'equal)
                                              ;; what not every format has
                                              (set-exclusive-or (remove-if (lambda (pair) (member (car pair) '(440 347 -3))) data)
                                                                (remove-if (lambda (pair) (member (car pair) '(440 347 -3))) again)
                                                                :test #'%same-value-p))
                                         (push (list type handle) changed)))))
                              before)
                     (is (null (remove-if (lambda (type)
                                            (or (clautolisp.drawing:type-listed-p type '("ACDBASSOC*")) (equal type "TABLEGEOMETRY")
                                                (and (eq version :ac1015) (equal type "CELLSTYLEMAP"))))
                                          gone))
                         "~A ~A: gone ~S" year version gone)
                     (is (null changed) "~A ~A: changed ~S" year version changed)))
              (ignore-errors (delete-file out)))))))))

(test what-dxf-groups-say-reaches-the-dwg-file
  "Groups that LibreDWG's reader of DXF files drops or misreads, and that the shim puts back."
  (dolist (version '(:ac1015 :ac1018 :ac1021 :ac1024 :ac1032))
    (let* ((d (clautolisp.drawing:make-drawing-from-template :name "T.dwg"))
           (root (clautolisp.drawing:drawing-root-dictionary-handle d))
           (out (format nil "~Aclal-dwg-groups-~D.dwg" (namestring (uiop:temporary-directory)) (get-internal-real-time)))
           (values `((90 . 7) (102 . "{MINE") (330 . ,root) (102 . "}") (350 . ,root) (360 . ,root) (280 . 3) (1 . "") (40 . 1.5d0) (1 . "end")))
           (line (clautolisp.drawing:entity-handle-id
                  (clautolisp.drawing:add-entity
                   d '((0 . "LINE") (100 . "AcDbEntity") (8 . "0") (440 . 33554559) (100 . "AcDbLine") (10 0d0 0d0 0d0) (11 9d0 0d0 0d0)
                       (-3 ("ACAD" (1000 . "") (1070 . 4) (1000 . "x")))))))
           (record (clautolisp.drawing:entity-handle-id
                    (clautolisp.drawing:add-entity d `((0 . "XRECORD") (330 . ,root) (100 . "AcDbXrecord") (280 . 1) ,@values))))
           (ordinate (clautolisp.drawing:entity-handle-id
                      (clautolisp.drawing:add-entity
                       d '((0 . "DIMENSION") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbDimension") (2 . "*D1") (10 0d0 0d0 0d0) (11 5d0 9d0 0d0)
                           (70 . 230) (1 . "") (71 . 5) (42 . 5d0) (3 . "STANDARD") (100 . "AcDbOrdinateDimension")
                           (13 5d0 1d0 0d0) (14 5d0 8d0 0d0))))))
      (unwind-protect
           (progn
             (clautolisp.drawing:write-drawing d out :format :dwg :version version)
             (let ((after (%objects-by-handle (clautolisp.drawing:read-drawing out))))
               (flet ((of (handle code) (cdr (assoc code (gethash handle after)))))
                 (is (equal (if (member version '(:ac1015)) nil 33554559) (of line 440)) "~A: ~S" version (gethash line after))
                 (is (equal '((1000 . "") (1070 . 4) (1000 . "x"))
                            (let ((data (gethash line after)))
                              (or (rest (second (assoc -3 data))) (rest (member 1001 data :key #'car)))))
                     "~A: ~S" version (gethash line after))
                 (is (equalp values (rest (member 280 (gethash record after) :key #'car))) "~A: ~S" version (gethash record after))
                 (is (eql 230 (of ordinate 70)) "~A: ~S" version (of ordinate 70)))))
        (ignore-errors (delete-file out))))))

(test extended-data-of-a-text-style-name-their-application
  "The table of the text styles comes before that of the applications in a DXF file, and LibreDWG takes it that ACAD has the handle 12:
where it has another, AutoCAD refused the file."
  (let* ((d (clautolisp.drawing:make-drawing-from-template :name "T.dwg"))
         (dxf (format nil "~Aclal-dwg-acad-~D.dxf" (namestring (uiop:temporary-directory)) (get-internal-real-time)))
         (out (concatenate 'string dxf ".dwg")))
    (unwind-protect
         (progn
           (clautolisp.drawing:write-drawing d dxf :format :dxf-ascii :version :ac1032)
           (let* ((lines (uiop:read-file-lines dxf :external-format :utf-8))
                  (name (loop for at from 0 for (a b c) on lines
                              when (and (equal "AcDbRegAppTableRecord" (string-trim " " a)) (equal "2" (string-trim " " b))
                                        (equal "ACAD" (string-trim " " c)))
                                return at))
                  (handle (loop for at downfrom name when (equal "APPID" (string-trim " " (nth at lines)))
                                  return (loop for k from (1+ at) by 2 when (equal "5" (string-trim " " (nth k lines))) return (1+ k)))))
             (setf (nth handle lines) "F12")
             (with-open-file (s dxf :direction :output :if-exists :supersede :external-format :utf-8)
               (format s "~{~A~%~}" lines)))
           ;; the style of the template says that it is Arial
           (let ((d (clautolisp.drawing:read-drawing dxf)))
             (dolist (version '(:ac1015 :ac1021 :ac1032))
               (clautolisp.drawing:write-drawing d out :format :dwg :version version)
               (let* ((again (clautolisp.drawing:read-drawing out))
                      (data (clautolisp.drawing:symbol-table-record-data (clautolisp.drawing:find-table-record again :style "Standard"))))
                 (is (equalp "F12" (clautolisp.drawing:symbol-table-record-id (clautolisp.drawing:find-table-record again :appid "ACAD"))))
                 (is (or (equal '(-3 ("ACAD" (1000 . "Arial") (1071 . 0))) (assoc -3 data))
                         (equal '((1001 . "ACAD") (1000 . "Arial") (1071 . 0)) (member 1001 data :key #'car)))
                     "~A: ~S" version data)))))
      (ignore-errors (delete-file dxf)) (ignore-errors (delete-file out)))))

(test what-a-rich-drawing-lost-in-a-dwg-file
  "The angle of a rotated dimension came back as that of its extension lines, a multileader whose block has attributes was gone, a hatch
that fills with one colour lost its point, a face its invisible edges, a field its texts; the colours of a dimension style were raw numbers."
  (dolist (version '(:ac1015 :ac1018 :ac1021 :ac1024 :ac1032))
    (let* ((d (clautolisp.drawing:make-drawing-from-template :name "T.dwg"))
           (root (clautolisp.drawing:drawing-root-dictionary-handle d))
           (out (format nil "~Aclal-dwg-rich-~D.dwg" (namestring (uiop:temporary-directory)) (get-internal-real-time))))
      (flet ((put (data &rest keys) (clautolisp.drawing:entity-handle-id (apply #'clautolisp.drawing:add-entity d data keys)))
             (dimension (type name &rest more)
               `((0 . "DIMENSION") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbDimension") (2 . "*D1") (10 5d0 9d0 0d0) (11 5d0 9d0 0d0)
                 (70 . ,type) (1 . "") (71 . 5) (42 . 5d0) (3 . "STANDARD") (100 . "AcDbAlignedDimension")
                 (13 1d0 1d0 0d0) (14 4d0 5d0 0d0) ,@more ,@(when name `((100 . ,name))))))
        (let* ((turned (put (dimension 32 "AcDbRotatedDimension" '(50 . 90d0))))
               (both (put (dimension 32 "AcDbRotatedDimension" '(50 . 30d0) '(52 . 75d0))))
               (aligned (put (dimension 33 nil '(52 . 60d0))))
               (face (put '((0 . "3DFACE") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbFace") (10 0d0 0d0 0d0) (11 1d0 0d0 0d0)
                            (12 1d0 1d0 0d0) (13 0d0 1d0 0d0) (70 . 5))))
               (hatch (put '((0 . "HATCH") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbHatch") (10 0d0 0d0 0d0) (210 0d0 0d0 1d0) (2 . "SOLID")
                             (70 . 1) (71 . 0) (91 . 1) (92 . 3) (72 . 0) (73 . 1) (93 . 3) (10 0d0 0d0) (10 4d0 0d0) (10 0d0 4d0) (97 . 0)
                             (75 . 1) (76 . 1) (98 . 2) (10 0d0 0d0) (10 1d0 0.5d0))))
               (leader (put `((0 . "MULTILEADER") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbMLeader") (270 . 2) (300 . "CONTEXT_DATA{") (40 . 1d0)
                              (10 9d0 9d0 0d0) (41 . 3d0) (140 . 2.5d0) (145 . 1.5d0) (174 . 1) (175 . 1) (176 . 0) (177 . 0) (290 . 0) (296 . 0)
                              (110 0d0 0d0 0d0) (111 1d0 0d0 0d0) (112 0d0 1d0 0d0) (297 . 0) (272 . 9) (273 . 9) (301 . "}") (340 . ,root)
                              (90 . 0) (170 . 1) (91 . -1056964608) (341 . "0") (171 . -2) (290 . 1) (291 . 1) (41 . 5d0) (42 . 2.5d0) (172 . 1)
                              (343 . "0") (173 . 1) (95 . 1) (174 . 1) (175 . 0) (92 . -1056964608) (292 . 0) (344 . "0") (93 . -1056964608)
                              (10 1d0 1d0 1d0) (43 . 0d0) (176 . 0) (293 . 0) (330 . ,face) (302 . "one") (177 . 1) (44 . 0d0)
                              (330 . ,hatch) (302 . "two") (177 . 2) (44 . 1.5d0) (294 . 0) (178 . 0) (179 . 1) (45 . 1d0) (271 . 0)
                              (272 . 9) (273 . 9) (295 . 0))))
               (field (put `((0 . "FIELD") (102 . "{ACAD_REACTORS") (330 . ,root) (102 . "}") (330 . ,root) (100 . "AcDbField") (1 . "AcVar")
                             (2 . "\\AcVar Filename") (90 . 0) (97 . 0) (91 . 63) (92 . 0) (94 . 59) (95 . 2) (96 . 0) (300 . "") (93 . 1)
                             (6 . "Variable") (93 . 2) (90 . 4) (1 . "Filename") (94 . 0) (300 . "") (302 . "") (304 . "ACVALUE_END")
                             (7 . "ACFD_FIELD_VALUE") (93 . 4) (90 . 4) (1 . "été.dwg") (94 . 0) (300 . "%fn2") (302 . "été")
                             (304 . "ACVALUE_END") (301 . "été") (98 . 3)))))
          (unwind-protect
               (progn
                 (let ((style (clautolisp.drawing:find-table-record d :dimstyle "ISO-25")))
                   (setf (clautolisp.drawing:symbol-table-record-data style)
                         (append (remove-if (lambda (pair) (member (car pair) '(176 177 178))) (clautolisp.drawing:symbol-table-record-data style))
                                 '((176 . 1) (177 . 256) (178 . 30)))))
                 (loop for (name . value) in '(("DIMCLRD" . 1) ("DIMCLRE" . 256) ("DIMCLRT" . 30) ("CECOLOR" . 5))
                       do (setf (clautolisp.drawing:sysvar-cell-value
                                 (clautolisp.drawing:ensure-drawing-variable d name :kind :short :value value))
                                value))
                 (clautolisp.drawing:write-drawing d out :format :dwg :version version)
                 (let* ((back (clautolisp.drawing:read-drawing out)) (after (%objects-by-handle back)))
                   (is (equal '(1 256 30 "5") (loop for name in '("DIMCLRD" "DIMCLRE" "DIMCLRT" "CECOLOR")
                                                    collect (clautolisp.drawing:drawing-variable back name)))
                       "~A" version)
                   (labels ((data (handle) (gethash handle after))
                            (of (handle code) (cdr (assoc code (data handle))))
                            (angle (handle code) (let ((angle (of handle code))) (if angle (round angle 1/1000) 0)))
                            (all (handle codes) (loop for pair in (data handle) when (member (car pair) codes) collect (cdr pair))))
                     (is (equal '(90000 0) (list (angle turned 50) (angle turned 52))) "~A: ~S" version (data turned))
                     (is (equal '(30000 75000) (list (angle both 50) (angle both 52))) "~A: ~S" version (data both))
                     (is (equal '(0 60000) (list (angle aligned 50) (angle aligned 52))) "~A: ~S" version (data aligned))
                     (is (eql 5 (of face 70)) "~A: ~S" version (data face))
                     (is (equalp '((0d0 0d0) (1d0 0.5d0))
                                 (mapcar (lambda (pair) (list (second pair) (third pair)))
                                         (remove 10 (rest (member 98 (data hatch) :key #'car)) :key #'car :test-not #'eql)))
                         "~A: ~S" version (data hatch))
                     (is (data leader) "~A: no multileader" version)
                     (is (equal '("one" "two") (remove "LEADER{" (all leader '(302)) :test #'equal)) "~A: ~S" version (data leader))
                     (let ((labels (rest (member 301 (data leader) :key #'car))))
                       (is (equalp (list face hatch) (loop for (code . value) in labels when (eql code 330) collect value)) "~A: ~S" version labels)
                       (is (equal '(1 2) (loop for (code . value) in labels when (eql code 177) collect value)) "~A: ~S" version labels))
                     (is (member "Filename" (all field '(1)) :test #'equal) "~A: ~S" version (data field))
                     (is (member "été.dwg" (all field '(1)) :test #'equal) "~A: ~S" version (data field))
                     (is (member '(102 . "{ACAD_REACTORS") (data field) :test #'equal) "~A: ~S" version (data field))
                     (let ((style (clautolisp.drawing:symbol-table-record-data (clautolisp.drawing:find-table-record back :dimstyle "ISO-25"))))
                       (is (equal '(1 256 30) (loop for code in '(176 177 178) collect (cdr (assoc code style)))) "~A: ~S" version style)))))
            (ignore-errors (delete-file out))))))))

(test surfaces-reach-the-dwg-file
  "LibreDWG drops an entity whose class the DXF file does not name, and AutoCAD refused such a file. The surface that is neither plane nor
extruded is no type of LibreDWG, and a lofted one is an unfinished one there: they are bodies with the same faces."
  (dolist (version '(:ac1015 :ac1018 :ac1021 :ac1024 :ac1027 :ac1032))
    (let* ((host (clautolisp.cador:make-cador))
           (d (clautolisp.cador::cador-active-drawing host))
           (out (format nil "~Aclal-dwg-surfaces-~D.dwg" (namestring (uiop:temporary-directory)) (get-internal-real-time))))
      (flet ((put (data) (clautolisp.drawing:add-entity d data)))
        (let* ((line (clautolisp.drawing:entity-handle-id
                      (put (clautolisp.cador::%surface-of host (put '((0 . "LINE") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbLine") (39 . 4d0)
                                                                      (10 0d0 0d0 0d0) (11 9d0 0d0 0d0)))))))
               (square (put '((0 . "LWPOLYLINE") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbPolyline") (90 . 4) (70 . 1) (43 . 0d0)
                              (10 0d0 0d0) (10 5d0 0d0) (10 5d0 5d0) (10 0d0 5d0))))
               (data (clautolisp.cador::%surface-of host square))
               (plane (clautolisp.drawing:entity-handle-id (put data)))
               (other (clautolisp.drawing:entity-handle-id (put (cons '(0 . "SURFACE") (rest data)))))
               (lofted (clautolisp.drawing:entity-handle-id
                        (put (append (list '(0 . "LOFTEDSURFACE")) (rest data) (list '(100 . "AcDbLoftedSurface") '(70 . 0) '(41 . 1.5d0)))))))
          (unwind-protect
               (let ((said (with-output-to-string (*error-output*)
                             (clautolisp.drawing:write-drawing d out :format :dwg :version version))))
                 (is (search "2 surfaces are bodies in the DWG file" said) "~A: ~A" version said)
                 (let ((after (%objects-by-handle (clautolisp.drawing:read-drawing out))))
                   (flet ((of (handle code) (cdr (assoc code (gethash handle after)))))
                     (is (equal '("EXTRUDEDSURFACE" "PLANESURFACE" "BODY" "BODY") (loop for handle in (list line plane other lofted) collect (of handle 0)))
                         "~A: ~S" version (gethash line after))
                     (is (eql 19 (of line 90)) "~A: ~S" version (gethash line after))
                     (is (= 16 (count 40 (gethash line after) :key #'car)) "~A: ~S" version (gethash line after))
                     ;; what AutoCAD wants up to 2004, and is taken off on reading
                     (is (not (search "AcDbSavedByObjectVersion" (prin1-to-string (gethash line after)))) "~A" version)
                     ;; the faces are there
                     (dolist (handle (list line plane other lofted))
                       (is (some (lambda (pair) (member (car pair) '(1 310))) (gethash handle after)) "~A: ~S" version (gethash handle after))))))
            (ignore-errors (delete-file out))))))))

(test page-setups-reach-the-dwg-file
  "Without the CLASS of PLOTSETTINGS in the DXF file LibreDWG leaves them out."
  (dolist (version '(:ac1015 :ac1018 :ac1021 :ac1024 :ac1027 :ac1032))
    (let* ((host (clautolisp.cador:make-cador))
           (dictionary (clautolisp.cador::%page-setup-dictionary host))
           (out (format nil "~Aclal-dwg-setups-~36R.dwg" (namestring (uiop:temporary-directory)) (random (expt 36 8) (make-random-state t)))))
      (clautolisp.cador::%add-dictionary-object
       host dictionary "PSA" '((0 . "PLOTSETTINGS") (100 . "AcDbPlotSettings") (1 . "PSA") (2 . "none_device") (70 . 1712) (72 . 1) (73 . 1)))
      (unwind-protect
           (progn
             (clautolisp.drawing:write-drawing (clautolisp.cador::cador-active-drawing host) out :format :dwg :version version)
             (let ((setups (clautolisp.cador::%page-setups-in-file host (clautolisp.drawing:read-drawing out))))
               (is (equal '("PSA") (mapcar #'first setups)) "~A: ~S" version setups)
               (is (eql 1712 (cdr (assoc 70 (rest (first setups))))) "~A: ~S" version setups)))
        (ignore-errors (delete-file out))))))

(test a-dwg-name-gives-a-dwg-file
  "A drawing that was written as DXF before went on in that form under every name, .dwg among them."
  (let* ((host (clautolisp.cador:make-cador)) (drawing (clautolisp.cador::cador-active-drawing host))
         (base (format nil "~Aclal-dwg-name-~36R" (namestring (uiop:temporary-directory)) (random (expt 36 8) (make-random-state t))))
         (dxf (concatenate 'string base ".dxf")) (dwg (concatenate 'string base ".dwg")))
    (flet ((first-bytes (path)
             (with-open-file (in path :element-type '(unsigned-byte 8)) (map 'string #'code-char (loop repeat 4 collect (read-byte in))))))
      (unwind-protect
           (progn
             (clautolisp.cador::cador-save-drawing host drawing dxf :format :dxf-ascii)
             (clautolisp.cador::cador-save-drawing host drawing dwg)
             (is (equal "AC10" (first-bytes dwg)) "~S" (first-bytes dwg))
             ;; what is asked for goes before the name
             (clautolisp.cador::cador-save-drawing host drawing dwg :format :dxf-ascii)
             (is (not (equal "AC10" (first-bytes dwg))) "~S" (first-bytes dwg)))
        (ignore-errors (delete-file dxf)) (ignore-errors (delete-file dwg))))))

(test a-spline-with-weights-keeps-them-in-a-dwg-file
  "LibreDWG wrote a spline that is rational and has no weights, and AutoCAD refused the whole file (2026-12-28)."
  (dolist (version '(:ac1015 :ac1018 :ac1021 :ac1024 :ac1032))
    (let* ((host (clautolisp.cador:make-cador)) (drawing (clautolisp.cador::cador-active-drawing host))
           (out (format nil "~Aclal-dwg-spline-~36R.dwg" (namestring (uiop:temporary-directory)) (random (expt 36 8) (make-random-state t))))
           (groups (append '((0 . "SPLINE") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbSpline") (210 0d0 0d0 1d0) (70 . 12) (71 . 3) (72 . 9) (73 . 5) (74 . 0)
                             (42 . 1d-7) (43 . 1d-7))
                           (loop for knot in '(0d0 0d0 0d0 0d0 1d0 2d0 2d0 2d0 2d0) collect (cons 40 knot))
                           (loop for (x y w) in '((0d0 0d0 1d0) (2d0 5d0 2d0) (6d0 6d0 0.5d0) (9d0 4d0 3d0) (10d0 0d0 1d0)) collect (list 10 x y 0d0) collect (cons 41 w))))
           (weighted (clautolisp.drawing:entity-handle-id (clautolisp.cador::%host-add-entity host groups 'command)))
           ;; the flag says weights, and there are none
           (plain (clautolisp.drawing:entity-handle-id (clautolisp.cador::%host-add-entity host (remove 41 groups :key #'first) 'command))))
      (unwind-protect
           (progn
             (clautolisp.drawing:write-drawing drawing out :format :dwg :version version)
             (let ((after (%objects-by-handle (clautolisp.drawing:read-drawing out))))
               (flet ((all (handle code) (loop for (group . value) in (gethash handle after) when (eql group code) collect value)))
                 (is (equal '(1d0 2d0 0.5d0 3d0 1d0) (all weighted 41)) "~A: ~S" version (gethash weighted after))
                 (is (equal '(12) (all weighted 70)) "~A: ~S" version (gethash weighted after))
                 (is (equal '(5 5) (list (length (all weighted 10)) (length (all plain 10)))) "~A: ~S" version (gethash plain after))
                 (is (equal '(8) (all plain 70)) "~A: ~S" version (gethash plain after)))))
        (ignore-errors (delete-file out))))))

(test files-of-shapes-and-vertical-styles-in-a-dwg-file
  "LibreDWG took the one for the other, and AutoCAD's AUDIT found a style without a name (2027-01-01)."
  (dolist (version '(:ac1015 :ac1018 :ac1021 :ac1024 :ac1032))
    (let* ((host (clautolisp.cador:make-cador)) (drawing (clautolisp.cador::cador-active-drawing host))
           (out (format nil "~Aclal-dwg-style-~36R.dwg" (namestring (uiop:temporary-directory)) (random (expt 36 8) (make-random-state t)))))
      (loop for (name flags file) in '(("" 1 "ltypeshp.shx") ("" 1 "other.shx") ("UPRIGHT" 4 "txt.shx") ("LEVEL" 0 "romans.shx"))
            do (clautolisp.cador::cador-add-table-record
                host (clautolisp.drawing:make-symbol-table-record
                      :kind :style :name name
                      :data (list '(0 . "STYLE") '(100 . "AcDbSymbolTableRecord") '(100 . "AcDbTextStyleTableRecord") (cons 2 name) (cons 70 flags)
                                  '(40 . 0d0) '(41 . 1d0) '(50 . 0d0) '(71 . 0) '(42 . 0.2d0) (cons 3 file) '(4 . "")))))
      (unwind-protect
           (progn
             (clautolisp.drawing:write-drawing drawing out :format :dwg :version version)
             (let ((flags (loop for record being the hash-values of (gethash :style (clautolisp.drawing:drawing-tables (clautolisp.drawing:read-drawing out)))
                                for data = (clautolisp.drawing:symbol-table-record-data record)
                                collect (cons (rest (assoc 3 data)) (logand 5 (rest (assoc 70 data)))))))
               (loop for (file . expected) in '(("ltypeshp.shx" . 1) ("other.shx" . 1) ("txt.shx" . 4) ("romans.shx" . 0))
                     do (is (member (cons file expected) flags :test #'equal) "~A: ~S" version flags))))
        (ignore-errors (delete-file out))))))

(test a-mesh-keeps-its-creases-in-a-dwg-file
  "LibreDWG lost the creases of a MESH, and AutoCAD refused the whole file (2026-12-29)."
  (dolist (version '(:ac1015 :ac1018 :ac1021 :ac1024 :ac1032))
    (let* ((host (clautolisp.cador:make-cador)) (drawing (clautolisp.cador::cador-active-drawing host))
           (out (format nil "~Aclal-dwg-mesh-~36R.dwg" (namestring (uiop:temporary-directory)) (random (expt 36 8) (make-random-state t))))
           (own (append '((71 . 2) (72 . 0) (91 . 1) (92 . 4) (10 0d0 0d0 0d0) (10 4d0 0d0 0d0) (10 4d0 4d0 1d0) (10 0d0 4d0 0d0) (93 . 5))
                        (loop for n in '(4 0 1 2 3) collect (cons 90 n)) '((94 . 4)) (loop for n in '(0 1 1 2 2 3 0 3) collect (cons 90 n))
                        '((95 . 4) (140 . -1d0) (140 . 0.5d0) (140 . 2d0) (140 . 0d0) (90 . 0))))
           (mesh (clautolisp.drawing:entity-handle-id
                  (clautolisp.cador::%host-add-entity host (append '((0 . "MESH") (100 . "AcDbEntity") (8 . "0") (100 . "AcDbSubDMesh")) own) 'command))))
      (unwind-protect
           (progn
             (clautolisp.drawing:write-drawing drawing out :format :dwg :version version)
             (let ((after (gethash mesh (%objects-by-handle (clautolisp.drawing:read-drawing out)))))
               (is (equal own (rest (member "AcDbSubDMesh" after :key #'cdr :test #'equal))) "~A: ~S" version after)))
        (ignore-errors (delete-file out))))))

(test pdf-underlays-in-a-dwg-file
  "Both types, the one of BricsCAD as a PDFUNDERLAY, the only one that LibreDWG knows; the rotation is in degrees on the way (2026-12-29)."
  (dolist (type '("PDFUNDERLAY" "PDFREFERENCE"))
    (dolist (version '(:ac1015 :ac1018 :ac1024 :ac1032))
      (let* ((host (clautolisp.cador:make-cador)) (drawing (clautolisp.cador::cador-active-drawing host))
             (out (format nil "~Aclal-dwg-underlay-~36R.dwg" (namestring (uiop:temporary-directory)) (random (expt 36 8) (make-random-state t))))
             (definition (clautolisp.cador::%define-underlay host "/none/sheets.pdf" #P"/none/sheets.pdf" "2"))
             (own (list (list 10 1d0 2d0 0d0) '(41 . 2d0) '(42 . 3d0) '(43 . 1d0) '(50 . 0.5d0) (list 210 0d0 0d0 1d0) '(280 . 15) '(281 . 60)
                        '(282 . 40) (list 11 1d0 1.5d0 0d0) (list 11 3d0 0.5d0 0d0)))
             (underlay (clautolisp.drawing:entity-handle-id
                        (clautolisp.cador::%host-add-entity
                         host (append (list (cons 0 type) (cons 100 "AcDbEntity") (cons 8 "0") (cons 100 "AcDbUnderlayReference") (cons 340 definition))
                                      (copy-tree own))
                         'command))))
        (unwind-protect
             (progn
               (clautolisp.drawing:write-drawing drawing out :format :dwg :version version)
               (let* ((objects (%objects-by-handle (clautolisp.drawing:read-drawing out))) (after (gethash underlay objects)))
                 (is (equal "PDFUNDERLAY" (cdr (assoc 0 after))) "~A ~A: ~S" type version after)
                 (is (equal '("/none/sheets.pdf" "2") (loop for code in '(1 2) collect (cdr (assoc code (gethash definition objects))))))
                 (is (loop for (code . value) in own for (code-2 . value-2) in (rest (member 340 after :key #'car))
                           always (and (eql code code-2)
                                       (if (consp value) (every (lambda (a b) (< (abs (- a b)) 1d-9)) value value-2) (< (abs (- value value-2)) 1d-9))))
                     "~A ~A: ~S" type version after)))
          (ignore-errors (delete-file out)))))))
