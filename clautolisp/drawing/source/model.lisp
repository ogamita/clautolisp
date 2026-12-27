(in-package #:clautolisp.drawing)

;;;; The drawing value object and its data carriers (Phase 17a).
;;;;
;;;; These structures were extracted verbatim from
;;;; clautolisp.cador (model.lisp) so the in-memory
;;;; drawing database becomes a first-class CL value that can be held
;;;; outside any host, loaded from / written to a file (Phase 17b/c),
;;;; and enumerated by pure-CL tools (Phase 17d). cador now holds
;;;; one of these and delegates its entity / table / sysvar surface to
;;;; the active drawing; it re-exports the carriers so older code and
;;;; tests that imported them from the cador package keep working.

;;; --- Entity handle ----------------------------------------------

(defstruct entity-handle
  "Opaque handle for one CAD object. The :data slot holds the
DXF group-code list as exchanged with AutoLISP via entget /
entmod (a list of dotted pairs of integer group-codes and values,
plus the canonical group-0 marker giving the entity kind)."
  (id        (gensym "ENT-") :type t)
  (kind      nil :type symbol)
  (block     nil)
  (layer     nil)
  (data      nil :type list)
  (deleted-p nil :type boolean)
  ;; T for an object read from a file's OBJECTS section: never graphical,
  ;; whatever its type (an unknown type would otherwise count as one).
  (object-p  nil :type boolean))

;;; --- Symbol-table record ---------------------------------------

(defstruct symbol-table-record
  "Row in one of the named symbol tables: BLOCK, LAYER, LTYPE,
STYLE, VIEW, UCS, VPORT, DIMSTYLE, APPID."
  (id   (gensym "TBL-") :type t)
  (kind nil :type symbol)
  (name "" :type string)
  (data nil :type list))

;;; --- Dictionary -------------------------------------------------

(defstruct dictionary
  "Generic key->object container anchored at the named-object
dictionary or at any sub-dictionary. The :entries slot maps a
case-folded string key to an opaque value (an entity handle, an
xrecord representation, or another dictionary)."
  (id      (gensym "DICT-") :type t)
  (entries (make-hash-table :test #'equal)))

;;; --- Sysvar / header-variable cell ------------------------------

(defstruct sysvar-cell
  "Single AutoLISP system variable / drawing header variable. KIND
is one of :integer, :short, :real, :string, :point, :symbol — used
by getvar / setvar to validate type coercions.

HOST-DERIVED-P is T when the cell's initial value was sourced from
a non-literal default marker in the inventory ((:host-specific) /
(:drawing) / (:session) / (:registry) / (:preference) / (:unknown)).
A host-derived cell still holds a kind-appropriate stand-in value
so GETVAR returns the right AutoLISP type, but conformance tests
must not assert a specific value against it: the vendor docs state
the value is computed from host / drawing / session / user context
rather than fixed."
  (name           "" :type string)
  (kind           :integer :type keyword)
  (value          nil)
  (read-only-p    nil :type boolean)
  (host-derived-p nil :type boolean)
  ;; The scope tier (D1 §4, C4): :DRAWING (saved in the drawing, one per
  ;; document), :REGISTRY (the application's, persisted in the profile) or
  ;; :NOT-SAVED (the session's); NIL when unknown.
  (scope          nil :type symbol))

;;; --- The drawing value object -----------------------------------

(defclass drawing ()
  ((name :initarg :name
         :initform "Drawing.dwg"
         :accessor drawing-name
         :documentation "Drawing name (the DWGNAME the host reports).")
   (dbmod :initform 0
          :accessor drawing-dbmod
          :documentation "The DBMOD bits: 1 when the database (entities,
tables, blocks, objects) changed since the drawing was read, created or
last written. Set by the mutation functions, cleared by READ-DRAWING /
WRITE-DRAWING.")
   (dbtick :initform 0
           :accessor drawing-dbtick
           :documentation "A monotonic change counter, incremented by
NOTE-DRAWING-MODIFIED on EVERY database change and never cleared. Unlike
DBMOD (bits cleared on write), it only grows, so a GUI that cached the
drawing at tick N re-renders exactly when the tick has moved. Added for
the cadgui port (qt6-gui epic); master's own code does not read it.")
   (path :initarg :path
         :initform nil
         :accessor drawing-path
         :documentation "Source / target pathname this drawing was
read from or last written to, or NIL for an in-memory drawing.")
   (format :initarg :format
           :initform nil
           :accessor drawing-format
           :documentation "Persisted format: one of :dxf-ascii,
:dxf-binary, :dwg, :native, or NIL when never serialised.")
   (version :initarg :version
            :initform nil
            :accessor drawing-version
            :documentation "Drawing format version keyword
(e.g. :ac1027 for R2013), or NIL.")
   (codepage :initarg :codepage
             :initform nil
             :accessor drawing-codepage
             :documentation "Drawing codepage string (DWGCODEPAGE),
or NIL. Drives non-ASCII text decoding in the codec.")
   (entities :initform (make-hash-table :test #'equal)
             :accessor drawing-entities
             :documentation "Hash-table mapping the entity's hex
handle string (e.g. \"10\") to its ENTITY-HANDLE. The handle string
is what AutoLISP user code sees through the group-code 5 entry and
through HANDENT.")
   (creation-order :initform '()
                   :accessor drawing-creation-order
                   :documentation "Reverse-order list of handle
strings, in allocation order. Walked by entlast / entnext.")
   (handle-seed :initarg :handle-seed
                :initform 16
                :accessor drawing-handle-seed
                :documentation "Allocator state for hex-string
handles (the DXF HEADER $HANDSEED). The first allocated handle is
\"10\" (= 16), matching AutoCAD's customary minimum visible handle.
A loader MUST set this from the file's HANDSEED so freshly created
entities never collide with loaded handles.")
   (tables :initform (make-hash-table :test #'eq)
           :accessor drawing-tables
           :documentation "Hash-table mapping a table-kind keyword
(e.g. :layer) to a hash-table mapping the table-record name
(case-folded string) to a SYMBOL-TABLE-RECORD.")
   (named-object-dictionary :initform (make-dictionary)
                            :accessor drawing-named-object-dictionary
                            :documentation "Legacy struct-based root
named-object dictionary carrier. Superseded by the handle-addressed
DICTIONARY-object representation reached through
DRAWING-ROOT-DICTIONARY-HANDLE (dictionary.lisp): dictionaries and
xrecords are stored as handle-bearing objects in the ENTITIES table so
they round-trip through enames / ENTGET / ENTMOD. Kept only so
COPY-DRAWING and older tests that referenced this slot keep working.")
   (root-dictionary-handle :initform nil
                           :accessor drawing-root-dictionary-handle
                           :documentation "Hex handle string of the
root named-object dictionary (the AutoLISP (namedobjdict) object), or
NIL until first ensured. The root dictionary is a handle-addressed
DICTIONARY object living in the ENTITIES table (see dictionary.lisp);
this slot caches its handle so NAMEDOBJDICT is stable across calls.")
   (header-variables :initform (make-hash-table :test #'equalp)
                     :accessor drawing-header-variables
                     :documentation "Hash-table mapping a
case-insensitive variable name string to a SYSVAR-CELL. This is the
DXF HEADER section: the drawing-resident system variables. (The
session/registry/preference-scoped sysvars are a host concern; a
later phase may overlay them rather than store them here.)")
   (classes :initform '()
            :accessor drawing-classes
            :documentation "DXF/DWG CLASSES-section metadata, carried
opaquely for round-trip fidelity. A list of class descriptors, or
NIL.")
   (properties :initform '()
               :accessor drawing-properties
               :documentation "What the user says of the drawing (the SummaryInfo of ActiveX):
((NAME . STRING) ...), NAME one of *DRAWING-PROPERTY-NAMES*.")
   (custom-properties :initform '()
                      :accessor drawing-custom-properties
                      :documentation "The properties that the user named: ((KEY VALUE) ...), in their order.")
   (blocks :initform (make-hash-table :test #'equalp)
           :accessor drawing-blocks
           :documentation "Hash-table mapping a block name
(case-insensitive string) to its BLOCK-definition header group-code
list (the DXF (0 . \"BLOCK\") (2 . name) (10 base) … pairs). The
entities a block owns live in the ENTITIES table with their
ENTITY-HANDLE-BLOCK slot set to the block name; model-space entities
have a NIL block slot.")
   (objects :initform (make-hash-table :test #'equalp)
            :accessor drawing-objects
            :documentation "Hash-table mapping a hex handle string to a
non-graphical OBJECTS-section object's group-code list (XRECORD and any
object type that is not a DICTIONARY). Dictionaries themselves live in
the named-object-dictionary tree; this table carries everything else so
the OBJECTS section round-trips losslessly. Dictionary entries that
point at one of these objects hold its handle string."))
  (:documentation "A first-class CAD drawing database as a pure
Common-Lisp value. Holds entities, symbol tables, the named-object
dictionary, header variables, the handle allocator, the class table,
and file provenance. Independent of any host backend: a host holds
zero or more drawings and delegates its AutoLISP entity / table /
sysvar surface to the active one."))

(defun make-drawing (&key (name "Drawing.dwg") path format version codepage
                          (handle-seed 16))
  "Construct a fresh, empty DRAWING. The symbol tables, entity table,
and header are empty; the named-object dictionary is a fresh empty
dictionary; the handle allocator starts at HANDLE-SEED (default 16)."
  (make-instance 'drawing
                 :name name :path path :format format
                 :version version :codepage codepage
                 :handle-seed handle-seed))

(defun drawing-p (object)
  "True iff OBJECT is a DRAWING."
  (typep object 'drawing))
