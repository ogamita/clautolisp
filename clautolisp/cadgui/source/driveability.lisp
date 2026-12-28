;;;; cadgui action layer -- SLICE D: the driveability guard.
;;;; cadgui-action-layer.issue.
;;;;
;;;; The invariant the whole epic rests on: the app is AI-driveable AND testable
;;;; because EVERY user-facing operation is a registered action reachable only
;;;; through CADGUI-INVOKE-ACTION, with no GUI back-door, and each is covered by a
;;;; headless test that drives it offscreen. This file turns that from a hope into
;;;; a CHECKED INVARIANT: CADGUI-DRIVEABILITY-VIOLATIONS returns the list of
;;;; violations (empty = green), and the runner (run-cadgui-driveability.sh) exits
;;;; non-zero on any -- wired like scripts/ci-classify-changes.py.
;;;;
;;;; The three checks (a/b/c in the issue):
;;;;   (a) registered: every action has a non-empty docstring and TYPED params
;;;;       (each param a (NAME TYPE DOC) triple).
;;;;   (b) no back-door: every declared GUI binding (*cadgui-gui-bindings*) names
;;;;       a REGISTERED action -- a widget that mutated state directly would be a
;;;;       binding to no action, or no binding at all; the shell is required to
;;;;       route every signal through this table, so enumerating it enumerates the
;;;;       GUI's entry points.
;;;;   (c) headlessly tested: every registered action was actually DISPATCHED
;;;;       through CADGUI-INVOKE-ACTION under coverage (the guard self-drives each
;;;;       one using its sample args; a new action with no sample args and no test
;;;;       that drives it shows up as :untested).

(in-package #:clautolisp.cadgui)

(defmacro %drive-guarded (&body body)
  "Run BODY as part of a headless self-drive, swallowing whatever a driven
action raises -- any ERROR, and also an AutoLISP termination (QUIT / EXIT),
which is a SERIOUS-CONDITION and so escapes IGNORE-ERRORS. The guard cares
only that the action was DISPATCHED (reachable), not how these sample args
make it end; coverage is recorded before the fn runs, so a terminating action
still counts. Returns BODY's value on normal completion, NIL otherwise."
  `(handler-case (progn ,@body)
     (error () nil)
     (clautolisp.autolisp-runtime:autolisp-termination () nil)))

;;; --- (b) the GUI binding registry: the enumerable set of GUI entry points ---

(defvar *cadgui-gui-bindings* (make-hash-table :test 'equal)
  "SIGNAL (a string: a widget signal / menu path / ribbon id) -> ACTION id. The
ONE place the GUI's state-mutating entry points are declared, so the guard can
assert each dispatches a registered action and nothing mutates by another route.")

(defun cadgui-register-gui-binding (signal id)
  "Declare that GUI SIGNAL (a string) dispatches action ID. The shell calls this
for every widget / menu / ribbon entry point; the guard checks ID is registered."
  (check-type signal string)
  (check-type id keyword)
  (setf (gethash signal *cadgui-gui-bindings*) id))

(defun cadgui-gui-bindings ()
  "The declared GUI bindings as a list of (SIGNAL . ID), sorted by signal."
  (sort (loop for s being the hash-keys of *cadgui-gui-bindings* using (hash-value id)
              collect (cons s id))
        #'string< :key #'car))

;;; --- (c) sample args: how the guard self-drives each action headless --------

(defvar *cadgui-action-sample-args* (make-hash-table :test 'eq)
  "ACTION id -> a list of representative ARGS the guard applies to drive the
action headless (proving it is reachable + exercised through CADGUI-INVOKE-ACTION).
An action with neither sample args here nor a test that dispatches it is :untested.")

(defun cadgui-register-action-sample-args (id args)
  "Declare representative ARGS for driving action ID in the guard. Returns ID."
  (check-type id keyword)
  (setf (gethash id *cadgui-action-sample-args*) args)
  id)

(defvar *cadgui-dialog-sample-values* (make-hash-table :test 'eq)
  "DIALOG id -> a list of representative field VALUES the guard submits to drive
the dialog headless (proving it is submittable + dispatches its action through
CADGUI-SUBMIT-DIALOG -> CADGUI-INVOKE-ACTION). A dialog with neither sample values
here nor a test that submits it is :dialog-untested.")

(defun cadgui-register-dialog-sample-values (id values)
  "Declare representative field VALUES for driving dialog ID in the guard. Returns ID."
  (check-type id keyword)
  (setf (gethash id *cadgui-dialog-sample-values*) values)
  id)

(defun cadgui-register-builtin-driveability ()
  "Declare the GUI bindings and sample args for the built-in actions. Idempotent."
  ;; The live shell's command line submits its text through the :eval-command
  ;; action (the only GUI state-mutating entry point today; menus/ribbon arrive
  ;; with later phases, each declaring its binding here).
  (cadgui-register-gui-binding "command-line-submit" :eval-command)
  (cadgui-register-action-sample-args :add-line '(0 0 1 1))
  (cadgui-register-action-sample-args :add-circle '(0 0 1))
  (cadgui-register-action-sample-args :eval-command '("(+ 1 2)"))
  (cadgui-register-action-sample-args :entity-count '())
  (cadgui-register-action-sample-args :selection '())
  ;; The live shell's menu bar: each state-mutating menu item dispatches a named
  ;; action through cadgui-invoke-action (the shell posts the invoke form to its
  ;; runner thread). Declaring the binding here is what makes the guard enforce
  ;; "no GUI back-door" for the menus -- a menu that mutated state by a direct
  ;; eval would be a binding to no action, or no binding at all. Zoom-extents and
  ;; Quit mutate no model state and so are not bound.
  (cadgui-register-action-sample-args :new-drawing '())
  (cadgui-register-action-sample-args :draw-line '())
  (cadgui-register-action-sample-args :draw-circle '())
  (cadgui-register-action-sample-args :draw-lines '())
  (cadgui-register-action-sample-args :draw-arc '())
  (cadgui-register-action-sample-args :draw-rectangle '())
  (cadgui-register-action-sample-args :draw-polygon '())
  (cadgui-register-action-sample-args :draw-ellipse '())
  (cadgui-register-action-sample-args :draw-point '())
  (cadgui-register-action-sample-args :draw-spline '())
  (cadgui-register-action-sample-args :draw-donut '())
  (cadgui-register-action-sample-args :draw-polyline '())
  (cadgui-register-action-sample-args :draw-solid '())
  (cadgui-register-action-sample-args :draw-mline '())
  (cadgui-register-action-sample-args :hatch '())
  (cadgui-register-action-sample-args :boundary '())
  (cadgui-register-action-sample-args :hatchedit '())
  (cadgui-register-action-sample-args :draw-text '())
  (cadgui-register-action-sample-args :draw-mtext '())
  (cadgui-register-action-sample-args :dim '())
  (cadgui-register-action-sample-args :dim-linear '())
  (cadgui-register-action-sample-args :dim-aligned '())
  (cadgui-register-action-sample-args :dim-angular '())
  (cadgui-register-action-sample-args :dim-radius '())
  (cadgui-register-action-sample-args :dim-diameter '())
  (cadgui-register-action-sample-args :dim-ordinate '())
  (cadgui-register-action-sample-args :dim-center '())
  (cadgui-register-action-sample-args :qdim '())
  (cadgui-register-action-sample-args :leader '())
  (cadgui-register-action-sample-args :qleader '())
  (cadgui-register-action-sample-args :mleader '())
  ;; the sysvar-set surface: USERI1 is a user integer scratch sysvar (writable, no
  ;; side effects), so the guard can drive :set-sysvar through every route.
  (cadgui-register-action-sample-args :set-sysvar '("USERI1" 7))
  ;; the editing actions: MOVE / ERASE / COPY. Driven with no args like the draw
  ;; commands -- in the headless self-drive their entsel/getpoints hit end of input
  ;; and they cancel (record-only); the guard records DISPATCH through the entry
  ;; point, not a result.
  (cadgui-register-action-sample-args :grip-stretch '())
  (cadgui-register-action-sample-args :move '())
  (cadgui-register-action-sample-args :erase '())
  (cadgui-register-action-sample-args :copy '())
  ;; the transform editing actions: ROTATE / SCALE / MIRROR. Same no-arg self-drive
  ;; as MOVE/ERASE/COPY -- their entsel/getpoints/getreal hit end of input and cancel
  ;; (record-only); the guard records DISPATCH through the entry point.
  (cadgui-register-action-sample-args :rotate '())
  (cadgui-register-action-sample-args :scale '())
  (cadgui-register-action-sample-args :mirror '())
  (cadgui-register-action-sample-args :offset '())
  (cadgui-register-action-sample-args :explode '())
  (cadgui-register-action-sample-args :break '())
  (cadgui-register-action-sample-args :fillet '())
  (cadgui-register-action-sample-args :chamfer '())
  (cadgui-register-action-sample-args :stretch '())
  (cadgui-register-action-sample-args :lengthen '())
  (cadgui-register-action-sample-args :matchprop '())
  (cadgui-register-action-sample-args :trim '())
  (cadgui-register-action-sample-args :extend '())
  (cadgui-register-action-sample-args :array-rect '())
  (cadgui-register-action-sample-args :array-polar '())
  (cadgui-register-action-sample-args :array-3d '())
  (cadgui-register-action-sample-args :align '())
  (cadgui-register-action-sample-args :overkill '())
  (cadgui-register-action-sample-args :xplode '())
  (cadgui-register-action-sample-args :rotate3d '())
  (cadgui-register-action-sample-args :chprop '())
  (cadgui-register-action-sample-args :change '())
  (cadgui-register-action-sample-args :flatten '())
  (cadgui-register-action-sample-args :array-path '())
  (cadgui-register-action-sample-args :join '())
  (cadgui-register-action-sample-args :divide '())
  (cadgui-register-action-sample-args :measure '())
  (cadgui-register-action-sample-args :setbylayer '())
  (cadgui-register-action-sample-args :add-selected '())
  (cadgui-register-action-sample-args :pedit '())
  (cadgui-register-action-sample-args :convertpoly '())
  ;; dynamic-block grips: :dynamic-grip drives CLAL-DYNGRIP (entsel + getpoint, like
  ;; grip-stretch -- no args, cancels at end of input under the self-drive); :dynamic-state
  ;; drives CLAL-DYNSTATE with a parameter name and a value (a flip/visibility/lookup state --
  ;; "F"/"1" here is a harmless sample; with no selection the entsel cancels record-only).
  (cadgui-register-action-sample-args :dynamic-grip '())
  (cadgui-register-action-sample-args :dynamic-state '("F" "1"))
  (cadgui-register-gui-binding "menu/File/New" :new-drawing)
  (cadgui-register-gui-binding "menu/Draw/Line" :draw-line)
  (cadgui-register-gui-binding "menu/Draw/Lines" :draw-lines)
  (cadgui-register-gui-binding "menu/Draw/Circle" :draw-circle)
  (cadgui-register-gui-binding "menu/Draw/Arc" :draw-arc)
  (cadgui-register-gui-binding "menu/Draw/Rectangle" :draw-rectangle)
  (cadgui-register-gui-binding "menu/Draw/Polygon" :draw-polygon)
  (cadgui-register-gui-binding "menu/Draw/Ellipse" :draw-ellipse)
  (cadgui-register-gui-binding "menu/Draw/Point" :draw-point)
  (cadgui-register-gui-binding "menu/Draw/Spline" :draw-spline)
  (cadgui-register-gui-binding "menu/Draw/Donut" :draw-donut)
  (cadgui-register-gui-binding "menu/Draw/Polyline" :draw-polyline)
  (cadgui-register-gui-binding "menu/Draw/Solid" :draw-solid)
  (cadgui-register-gui-binding "menu/Draw/Multiline" :draw-mline)
  (cadgui-register-gui-binding "menu/Draw/Hatch" :hatch)
  (cadgui-register-gui-binding "menu/Draw/Boundary" :boundary)
  (cadgui-register-gui-binding "menu/Draw/HatchEdit" :hatchedit)
  (cadgui-register-gui-binding "menu/Annotate/Text" :draw-text)
  (cadgui-register-gui-binding "menu/Annotate/MText" :draw-mtext)
  (cadgui-register-gui-binding "menu/Annotate/Linear" :dim-linear)
  (cadgui-register-gui-binding "menu/Annotate/Aligned" :dim-aligned)
  (cadgui-register-gui-binding "menu/Annotate/Angular" :dim-angular)
  (cadgui-register-gui-binding "menu/Annotate/Radius" :dim-radius)
  (cadgui-register-gui-binding "menu/Annotate/Diameter" :dim-diameter)
  (cadgui-register-gui-binding "menu/Annotate/Ordinate" :dim-ordinate)
  (cadgui-register-gui-binding "menu/Annotate/Center" :dim-center)
  (cadgui-register-gui-binding "menu/Annotate/Leader" :leader)
  (cadgui-register-gui-binding "menu/Annotate/QLeader" :qleader)
  (cadgui-register-gui-binding "menu/Annotate/MLeader" :mleader)
  (cadgui-register-gui-binding "menu/Modify/Grip Stretch" :grip-stretch)
  (cadgui-register-gui-binding "menu/Modify/Dynamic Grip" :dynamic-grip)
  (cadgui-register-gui-binding "menu/Modify/Dynamic State" :dynamic-state)
  (cadgui-register-gui-binding "menu/Modify/Move" :move)
  (cadgui-register-gui-binding "menu/Modify/Erase" :erase)
  (cadgui-register-gui-binding "menu/Modify/Copy" :copy)
  (cadgui-register-gui-binding "menu/Modify/Rotate" :rotate)
  (cadgui-register-gui-binding "menu/Modify/Scale" :scale)
  (cadgui-register-gui-binding "menu/Modify/Mirror" :mirror)
  (cadgui-register-gui-binding "menu/Modify/Offset" :offset)
  (cadgui-register-gui-binding "menu/Modify/Explode" :explode)
  (cadgui-register-gui-binding "menu/Modify/Break" :break)
  (cadgui-register-gui-binding "menu/Modify/Fillet" :fillet)
  (cadgui-register-gui-binding "menu/Modify/Chamfer" :chamfer)
  (cadgui-register-gui-binding "menu/Modify/Stretch" :stretch)
  (cadgui-register-gui-binding "menu/Modify/Lengthen" :lengthen)
  (cadgui-register-gui-binding "menu/Modify/MatchProp" :matchprop)
  (cadgui-register-gui-binding "menu/Modify/Trim" :trim)
  (cadgui-register-gui-binding "menu/Modify/Extend" :extend)
  (cadgui-register-gui-binding "menu/Modify/ArrayRect" :array-rect)
  (cadgui-register-gui-binding "menu/Modify/ArrayPolar" :array-polar)
  (cadgui-register-gui-binding "menu/Modify/Array3D" :array-3d)
  (cadgui-register-gui-binding "menu/Modify/Align" :align)
  (cadgui-register-gui-binding "menu/Modify/Overkill" :overkill)
  (cadgui-register-gui-binding "menu/Modify/Xplode" :xplode)
  (cadgui-register-gui-binding "menu/Modify/Rotate3D" :rotate3d)
  (cadgui-register-gui-binding "menu/Modify/ChProp" :chprop)
  (cadgui-register-gui-binding "menu/Modify/Change" :change)
  (cadgui-register-gui-binding "menu/Modify/Flatten" :flatten)
  (cadgui-register-gui-binding "menu/Modify/ArrayPath" :array-path)
  (cadgui-register-gui-binding "menu/Modify/Join" :join)
  (cadgui-register-gui-binding "menu/Modify/Divide" :divide)
  (cadgui-register-gui-binding "menu/Modify/Measure" :measure)
  (cadgui-register-gui-binding "menu/Modify/SetByLayer" :setbylayer)
  (cadgui-register-gui-binding "menu/Modify/AddSelected" :add-selected)
  (cadgui-register-gui-binding "menu/Modify/PEdit" :pedit)
  (cadgui-register-gui-binding "menu/Modify/ConvertPoly" :convertpoly)
  ;; The MDI multi-window shell: each per-document window's command line and Draw
  ;; menu dispatch the SAME registered actions, but through the workspace route
  ;; (cadgui-workspace-invoke-action), which feeds the command text to that
  ;; document's loop. The signals are namespaced "mdi-..." so they are distinct
  ;; GUI entry points, each still naming a registered (and here, feedable) action.
  (cadgui-register-gui-binding "mdi-command-line-submit" :eval-command)
  (cadgui-register-gui-binding "mdi-menu/Draw/Line" :draw-line)
  (cadgui-register-gui-binding "mdi-menu/Draw/Lines" :draw-lines)
  (cadgui-register-gui-binding "mdi-menu/Draw/Circle" :draw-circle)
  (cadgui-register-gui-binding "mdi-menu/Draw/Arc" :draw-arc)
  (cadgui-register-gui-binding "mdi-menu/Draw/Rectangle" :draw-rectangle)
  (cadgui-register-gui-binding "mdi-menu/Draw/Polygon" :draw-polygon)
  (cadgui-register-gui-binding "mdi-menu/Draw/Ellipse" :draw-ellipse)
  (cadgui-register-gui-binding "mdi-menu/Draw/Point" :draw-point)
  (cadgui-register-gui-binding "mdi-menu/Draw/Spline" :draw-spline)
  (cadgui-register-gui-binding "mdi-menu/Draw/Donut" :draw-donut)
  (cadgui-register-gui-binding "mdi-menu/Draw/Polyline" :draw-polyline)
  (cadgui-register-gui-binding "mdi-menu/Draw/Solid" :draw-solid)
  (cadgui-register-gui-binding "mdi-menu/Draw/Multiline" :draw-mline)
  (cadgui-register-gui-binding "mdi-menu/Draw/Hatch" :hatch)
  (cadgui-register-gui-binding "mdi-menu/Draw/Boundary" :boundary)
  (cadgui-register-gui-binding "mdi-menu/Draw/HatchEdit" :hatchedit)
  (cadgui-register-gui-binding "mdi-menu/Annotate/Text" :draw-text)
  (cadgui-register-gui-binding "mdi-menu/Annotate/MText" :draw-mtext)
  (cadgui-register-gui-binding "mdi-menu/Annotate/Linear" :dim-linear)
  (cadgui-register-gui-binding "mdi-menu/Annotate/Aligned" :dim-aligned)
  (cadgui-register-gui-binding "mdi-menu/Annotate/Angular" :dim-angular)
  (cadgui-register-gui-binding "mdi-menu/Annotate/Radius" :dim-radius)
  (cadgui-register-gui-binding "mdi-menu/Annotate/Diameter" :dim-diameter)
  (cadgui-register-gui-binding "mdi-menu/Annotate/Ordinate" :dim-ordinate)
  (cadgui-register-gui-binding "mdi-menu/Annotate/Center" :dim-center)
  (cadgui-register-gui-binding "mdi-menu/Annotate/Leader" :leader)
  (cadgui-register-gui-binding "mdi-menu/Annotate/QLeader" :qleader)
  (cadgui-register-gui-binding "mdi-menu/Annotate/MLeader" :mleader)
  (cadgui-register-gui-binding "mdi-menu/Modify/Grip Stretch" :grip-stretch)
  (cadgui-register-gui-binding "mdi-menu/Modify/Dynamic Grip" :dynamic-grip)
  (cadgui-register-gui-binding "mdi-menu/Modify/Dynamic State" :dynamic-state)
  (cadgui-register-gui-binding "mdi-menu/Modify/Move" :move)
  (cadgui-register-gui-binding "mdi-menu/Modify/Erase" :erase)
  (cadgui-register-gui-binding "mdi-menu/Modify/Copy" :copy)
  (cadgui-register-gui-binding "mdi-menu/Modify/Rotate" :rotate)
  (cadgui-register-gui-binding "mdi-menu/Modify/Scale" :scale)
  (cadgui-register-gui-binding "mdi-menu/Modify/Mirror" :mirror)
  (cadgui-register-gui-binding "mdi-menu/Modify/Offset" :offset)
  (cadgui-register-gui-binding "mdi-menu/Modify/Explode" :explode)
  (cadgui-register-gui-binding "mdi-menu/Modify/Break" :break)
  (cadgui-register-gui-binding "mdi-menu/Modify/Fillet" :fillet)
  (cadgui-register-gui-binding "mdi-menu/Modify/Chamfer" :chamfer)
  (cadgui-register-gui-binding "mdi-menu/Modify/Stretch" :stretch)
  (cadgui-register-gui-binding "mdi-menu/Modify/Lengthen" :lengthen)
  (cadgui-register-gui-binding "mdi-menu/Modify/MatchProp" :matchprop)
  (cadgui-register-gui-binding "mdi-menu/Modify/Trim" :trim)
  (cadgui-register-gui-binding "mdi-menu/Modify/Extend" :extend)
  (cadgui-register-gui-binding "mdi-menu/Modify/ArrayRect" :array-rect)
  (cadgui-register-gui-binding "mdi-menu/Modify/ArrayPolar" :array-polar)
  (cadgui-register-gui-binding "mdi-menu/Modify/Array3D" :array-3d)
  (cadgui-register-gui-binding "mdi-menu/Modify/Align" :align)
  (cadgui-register-gui-binding "mdi-menu/Modify/Overkill" :overkill)
  (cadgui-register-gui-binding "mdi-menu/Modify/Xplode" :xplode)
  (cadgui-register-gui-binding "mdi-menu/Modify/Rotate3D" :rotate3d)
  (cadgui-register-gui-binding "mdi-menu/Modify/ChProp" :chprop)
  (cadgui-register-gui-binding "mdi-menu/Modify/Change" :change)
  (cadgui-register-gui-binding "mdi-menu/Modify/Flatten" :flatten)
  (cadgui-register-gui-binding "mdi-menu/Modify/ArrayPath" :array-path)
  (cadgui-register-gui-binding "mdi-menu/Modify/Join" :join)
  (cadgui-register-gui-binding "mdi-menu/Modify/Divide" :divide)
  (cadgui-register-gui-binding "mdi-menu/Modify/Measure" :measure)
  (cadgui-register-gui-binding "mdi-menu/Modify/SetByLayer" :setbylayer)
  (cadgui-register-gui-binding "mdi-menu/Modify/AddSelected" :add-selected)
  (cadgui-register-gui-binding "mdi-menu/Modify/PEdit" :pedit)
  (cadgui-register-gui-binding "mdi-menu/Modify/ConvertPoly" :convertpoly)
  ;; The MDI windows' ribbon toolbar + Add-Circle dialog -- the same surfaces as
  ;; the single-document shell, but routed through the workspace dispatch
  ;; (cadgui-workspace-invoke-action / cadgui-workspace-submit-dialog) against the
  ;; window's document. Each names a registered, feedable action (the dialog's
  ;; :add-circle is now feedable), so they draw into the right document's model.
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Line" :draw-line)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Lines" :draw-lines)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Circle" :draw-circle)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Arc" :draw-arc)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Rectangle" :draw-rectangle)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Polygon" :draw-polygon)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Ellipse" :draw-ellipse)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Point" :draw-point)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Spline" :draw-spline)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Donut" :draw-donut)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Polyline" :draw-polyline)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Solid" :draw-solid)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Multiline" :draw-mline)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Hatch" :hatch)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/Boundary" :boundary)
  (cadgui-register-gui-binding "mdi-ribbon/Draw/HatchEdit" :hatchedit)
  (cadgui-register-gui-binding "mdi-ribbon/Annotate/Text" :draw-text)
  (cadgui-register-gui-binding "mdi-ribbon/Annotate/MText" :draw-mtext)
  (cadgui-register-gui-binding "mdi-ribbon/Annotate/Linear" :dim-linear)
  (cadgui-register-gui-binding "mdi-ribbon/Annotate/Aligned" :dim-aligned)
  (cadgui-register-gui-binding "mdi-ribbon/Annotate/Angular" :dim-angular)
  (cadgui-register-gui-binding "mdi-ribbon/Annotate/Radius" :dim-radius)
  (cadgui-register-gui-binding "mdi-ribbon/Annotate/Diameter" :dim-diameter)
  (cadgui-register-gui-binding "mdi-ribbon/Annotate/Ordinate" :dim-ordinate)
  (cadgui-register-gui-binding "mdi-ribbon/Annotate/Center" :dim-center)
  (cadgui-register-gui-binding "mdi-ribbon/Annotate/Leader" :leader)
  (cadgui-register-gui-binding "mdi-ribbon/Annotate/QLeader" :qleader)
  (cadgui-register-gui-binding "mdi-ribbon/Annotate/MLeader" :mleader)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Grip Stretch" :grip-stretch)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Dynamic Grip" :dynamic-grip)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Dynamic State" :dynamic-state)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Move" :move)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Erase" :erase)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Copy" :copy)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Rotate" :rotate)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Scale" :scale)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Mirror" :mirror)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Offset" :offset)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Explode" :explode)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Break" :break)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Fillet" :fillet)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Chamfer" :chamfer)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Stretch" :stretch)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Lengthen" :lengthen)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/MatchProp" :matchprop)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Trim" :trim)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Extend" :extend)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/ArrayRect" :array-rect)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/ArrayPolar" :array-polar)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Array3D" :array-3d)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Align" :align)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Overkill" :overkill)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Xplode" :xplode)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Rotate3D" :rotate3d)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/ChProp" :chprop)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Change" :change)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Flatten" :flatten)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/ArrayPath" :array-path)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Join" :join)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Divide" :divide)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/Measure" :measure)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/SetByLayer" :setbylayer)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/AddSelected" :add-selected)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/PEdit" :pedit)
  (cadgui-register-gui-binding "mdi-ribbon/Modify/ConvertPoly" :convertpoly)
  (cadgui-register-gui-binding "mdi-dialog/add-circle" :add-circle)
  (cadgui-register-gui-binding "mdi-dialog/set-sysvar" :set-sysvar)
  ;; The RIBBON (the single-document shell's toolbar) is another GUI surface over
  ;; the same registered actions; the DIALOG surface submits an action from a
  ;; typed form (the OK button goes through cadgui-submit-dialog -> invoke-action).
  ;; Each is a declared, guard-checked binding to a registered action -- so a
  ;; ribbon button or dialog that mutated state by another route would be a
  ;; binding to no action, or no binding at all.
  (cadgui-register-gui-binding "ribbon/File/New" :new-drawing)
  (cadgui-register-gui-binding "ribbon/Draw/Line" :draw-line)
  (cadgui-register-gui-binding "ribbon/Draw/Lines" :draw-lines)
  (cadgui-register-gui-binding "ribbon/Draw/Circle" :draw-circle)
  (cadgui-register-gui-binding "ribbon/Draw/Arc" :draw-arc)
  (cadgui-register-gui-binding "ribbon/Draw/Rectangle" :draw-rectangle)
  (cadgui-register-gui-binding "ribbon/Draw/Polygon" :draw-polygon)
  (cadgui-register-gui-binding "ribbon/Draw/Ellipse" :draw-ellipse)
  (cadgui-register-gui-binding "ribbon/Draw/Point" :draw-point)
  (cadgui-register-gui-binding "ribbon/Draw/Spline" :draw-spline)
  (cadgui-register-gui-binding "ribbon/Draw/Donut" :draw-donut)
  (cadgui-register-gui-binding "ribbon/Draw/Polyline" :draw-polyline)
  (cadgui-register-gui-binding "ribbon/Draw/Solid" :draw-solid)
  (cadgui-register-gui-binding "ribbon/Draw/Multiline" :draw-mline)
  (cadgui-register-gui-binding "ribbon/Draw/Hatch" :hatch)
  (cadgui-register-gui-binding "ribbon/Draw/Boundary" :boundary)
  (cadgui-register-gui-binding "ribbon/Draw/HatchEdit" :hatchedit)
  (cadgui-register-gui-binding "ribbon/Annotate/Text" :draw-text)
  (cadgui-register-gui-binding "ribbon/Annotate/MText" :draw-mtext)
  (cadgui-register-gui-binding "ribbon/Annotate/Linear" :dim-linear)
  (cadgui-register-gui-binding "ribbon/Annotate/Aligned" :dim-aligned)
  (cadgui-register-gui-binding "ribbon/Annotate/Angular" :dim-angular)
  (cadgui-register-gui-binding "ribbon/Annotate/Radius" :dim-radius)
  (cadgui-register-gui-binding "ribbon/Annotate/Diameter" :dim-diameter)
  (cadgui-register-gui-binding "ribbon/Annotate/Ordinate" :dim-ordinate)
  (cadgui-register-gui-binding "ribbon/Annotate/Center" :dim-center)
  (cadgui-register-gui-binding "ribbon/Annotate/Leader" :leader)
  (cadgui-register-gui-binding "ribbon/Annotate/QLeader" :qleader)
  (cadgui-register-gui-binding "ribbon/Annotate/MLeader" :mleader)
  (cadgui-register-gui-binding "ribbon/Modify/Grip Stretch" :grip-stretch)
  (cadgui-register-gui-binding "ribbon/Modify/Dynamic Grip" :dynamic-grip)
  (cadgui-register-gui-binding "ribbon/Modify/Dynamic State" :dynamic-state)
  (cadgui-register-gui-binding "ribbon/Modify/Move" :move)
  (cadgui-register-gui-binding "ribbon/Modify/Erase" :erase)
  (cadgui-register-gui-binding "ribbon/Modify/Copy" :copy)
  (cadgui-register-gui-binding "ribbon/Modify/Rotate" :rotate)
  (cadgui-register-gui-binding "ribbon/Modify/Scale" :scale)
  (cadgui-register-gui-binding "ribbon/Modify/Mirror" :mirror)
  (cadgui-register-gui-binding "ribbon/Modify/Offset" :offset)
  (cadgui-register-gui-binding "ribbon/Modify/Explode" :explode)
  (cadgui-register-gui-binding "ribbon/Modify/Break" :break)
  (cadgui-register-gui-binding "ribbon/Modify/Fillet" :fillet)
  (cadgui-register-gui-binding "ribbon/Modify/Chamfer" :chamfer)
  (cadgui-register-gui-binding "ribbon/Modify/Stretch" :stretch)
  (cadgui-register-gui-binding "ribbon/Modify/Lengthen" :lengthen)
  (cadgui-register-gui-binding "ribbon/Modify/MatchProp" :matchprop)
  (cadgui-register-gui-binding "ribbon/Modify/Trim" :trim)
  (cadgui-register-gui-binding "ribbon/Modify/Extend" :extend)
  (cadgui-register-gui-binding "ribbon/Modify/ArrayRect" :array-rect)
  (cadgui-register-gui-binding "ribbon/Modify/ArrayPolar" :array-polar)
  (cadgui-register-gui-binding "ribbon/Modify/Array3D" :array-3d)
  (cadgui-register-gui-binding "ribbon/Modify/Align" :align)
  (cadgui-register-gui-binding "ribbon/Modify/Overkill" :overkill)
  (cadgui-register-gui-binding "ribbon/Modify/Xplode" :xplode)
  (cadgui-register-gui-binding "ribbon/Modify/Rotate3D" :rotate3d)
  (cadgui-register-gui-binding "ribbon/Modify/ChProp" :chprop)
  (cadgui-register-gui-binding "ribbon/Modify/Change" :change)
  (cadgui-register-gui-binding "ribbon/Modify/Flatten" :flatten)
  (cadgui-register-gui-binding "ribbon/Modify/ArrayPath" :array-path)
  (cadgui-register-gui-binding "ribbon/Modify/Join" :join)
  (cadgui-register-gui-binding "ribbon/Modify/Divide" :divide)
  (cadgui-register-gui-binding "ribbon/Modify/Measure" :measure)
  (cadgui-register-gui-binding "ribbon/Modify/SetByLayer" :setbylayer)
  (cadgui-register-gui-binding "ribbon/Modify/AddSelected" :add-selected)
  (cadgui-register-gui-binding "ribbon/Modify/PEdit" :pedit)
  (cadgui-register-gui-binding "ribbon/Modify/ConvertPoly" :convertpoly)
  (cadgui-register-gui-binding "dialog/add-circle" :add-circle)
  (cadgui-register-gui-binding "dialog/set-sysvar" :set-sysvar)
  ;; Sample field values for the built-in dialogs, so the guard self-submits each
  ;; through cadgui-submit-dialog (centre 0,0 radius 1 for Add-Circle; the user
  ;; string sysvar USERS1 for Set-Sysvar).
  (cadgui-register-dialog-sample-values :add-circle-dialog '(0 0 1))
  (cadgui-register-dialog-sample-values :set-sysvar-dialog '("USERS1" "cadgui")))

(defun cadgui-register-cador-command-sample-args ()
  "Declare sample args for each adapted cador-command action (the *cador-commands*
adapter in actions.lisp), so the guard self-drives -- i.e. DISPATCHES -- it.
Empty args just issue the command; in the headless self-drive its reads hit end of
input and it cancels, which is enough: the guard records DISPATCH through the single
entry point, not a particular result. Idempotent."
  (dolist (name (clautolisp.cador:cador-command-names))
    (cadgui-register-action-sample-args
     (cadgui-cador-command-action-id name) '(""))))

(cadgui-register-builtin-driveability)
(cadgui-register-cador-command-sample-args)

;;; --- the checks -------------------------------------------------------------

(defun %cadgui-param-well-typed-p (param)
  "A param is well-typed when it is a (NAME TYPE DOC) triple: a symbol name, a
non-nil type spec, and a string doc."
  (and (consp param) (= 3 (length param))
       (symbolp (first param)) (first param)
       (second param)
       (stringp (third param))))

(defun cadgui-drive-all-actions (&key (reset t))
  "Self-drive every registered action that has sample args, through
CADGUI-INVOKE-ACTION, under a coverage table; return that table. With RESET
(default) start a fresh cadgui session first so the drive is deterministic.
Errors from an individual action are swallowed -- the guard cares that the action
was DISPATCHED (reachable), not that these sample args produce a particular
result."
  (when reset (cadgui-start))
  (let ((*cadgui-action-coverage* (make-hash-table :test 'eq)))
    (dolist (id (cadgui-list-actions))
      (multiple-value-bind (args present) (gethash id *cadgui-action-sample-args*)
        (when present
          (%drive-guarded (apply #'cadgui-invoke-action id args)))))
    *cadgui-action-coverage*))

(defun cadgui-drive-all-actions-through-workspace ()
  "Self-drive every FEEDABLE action (one with a GUI-COMMAND renderer) through the
MDI WORKSPACE route -- CADGUI-WORKSPACE-INVOKE-ACTION, against a throwaway
document -- and return a coverage table of the ids that dispatched WITHOUT error.
Proves each feedable action is reachable through the workspace route and its
renderer runs; the fed line is left unserved (no driver drains it), so this checks
REACHABILITY, not command completion (that is covered by the per-action tests).
Unlike CADGUI-INVOKE-ACTION's own coverage (recorded before the fn, so an erroring
action still counts), coverage here is recorded only on SUCCESS -- so a feedable
action whose GUI-COMMAND renderer breaks shows up :workspace-untested."
  (let ((ws (cadgui-make-workspace))
        (cov (make-hash-table :test 'eq)))
    (unwind-protect
         (let ((doc (cadgui-open-document ws :guard #'cadgui-document-command-loop)))
           (dolist (id (cadgui-list-actions))
             (let ((a (gethash id *cadgui-actions*)))
               (when (action-gui-command a)
                 (multiple-value-bind (args present) (gethash id *cadgui-action-sample-args*)
                   (when (and present
                              (%drive-guarded
                               (apply #'cadgui-workspace-invoke-action ws doc id args) t))
                     (setf (gethash id cov) t)))))))
      (cadgui-workspace-shutdown ws))
    cov))

(defun cadgui-drive-all-dialogs (&key (reset t))
  "Self-submit every registered dialog that has sample values, through
CADGUI-SUBMIT-DIALOG (which dispatches its action via the single entry point), and
return a coverage table of the dialog ids submitted WITHOUT error. With RESET
(default) start a fresh cadgui session first. A dialog whose submit errors (e.g. a
field/arg mismatch against its action) is NOT recorded -- it shows :dialog-untested."
  (when reset (cadgui-start))
  (let ((cov (make-hash-table :test 'eq)))
    (dolist (id (cadgui-list-dialogs))
      (multiple-value-bind (vals present) (gethash id *cadgui-dialog-sample-values*)
        (when (and present (%drive-guarded (cadgui-submit-dialog id vals) t))
          (setf (gethash id cov) t))))
    cov))

(defun cadgui-driveability-violations (&key (coverage nil coverage-p)
                                            (workspace-coverage nil ws-p)
                                            (dialog-coverage nil dlg-p))
  "The list of driveability violations -- each a (:kind K :id ID :detail S) plist;
an EMPTY list means the app is fully driveable and introspectable (green). Checks
(a) every action documented + typed, (b) every GUI binding names a registered
action, and -- when the corresponding coverage hash is supplied -- the headless
dispatch checks: (c) COVERAGE: every registered action was dispatched through
CADGUI-INVOKE-ACTION; (c-ws) WORKSPACE-COVERAGE: every FEEDABLE action was
dispatched through the MDI workspace route; (c-dlg) DIALOG-COVERAGE: every
registered dialog was submitted through CADGUI-SUBMIT-DIALOG."
  (let ((violations '()))
    (flet ((note (kind id detail) (push (list :kind kind :id id :detail detail) violations)))
      ;; (a) registered: documented + typed params
      (dolist (id (cadgui-list-actions))
        (let ((a (gethash id *cadgui-actions*)))
          (when (zerop (length (action-doc a)))
            (note :no-doc id "action has no docstring"))
          (dolist (p (action-params a))
            (unless (%cadgui-param-well-typed-p p)
              (note :bad-params id (format nil "param ~S is not a (NAME TYPE DOC) triple" p))))))
      ;; (b) no back-door: every GUI binding dispatches a registered action
      (loop for (signal . id) in (cadgui-gui-bindings)
            unless (gethash id *cadgui-actions*)
              do (note :binding-unknown-action id
                       (format nil "GUI binding ~S dispatches unregistered action ~S" signal id)))
      ;; (c) headlessly tested: every registered action was dispatched
      (when coverage-p
        (dolist (id (cadgui-list-actions))
          (unless (gethash id coverage)
            (note :untested id "no headless dispatch (add sample args or a test that drives it)"))))
      ;; (c-ws) every FEEDABLE action is driveable through the MDI workspace route
      (when ws-p
        (dolist (id (cadgui-list-actions))
          (when (and (action-gui-command (gethash id *cadgui-actions*))
                     (not (gethash id workspace-coverage)))
            (note :workspace-untested id
                  "feedable action not dispatched through cadgui-workspace-invoke-action (add sample args, or fix its gui-command renderer)"))))
      ;; (c-dlg) every registered dialog is submittable headless
      (when dlg-p
        (dolist (id (cadgui-list-dialogs))
          (unless (gethash id dialog-coverage)
            (note :dialog-untested id
                  "no headless submit (add sample values or a test that submits it via cadgui-submit-dialog)")))))
    (nreverse violations)))

(defun cadgui-run-driveability-check ()
  "Run the full guard: self-drive every action (CADGUI-INVOKE-ACTION), every
FEEDABLE action through the MDI workspace route (CADGUI-WORKSPACE-INVOKE-ACTION),
and every dialog through CADGUI-SUBMIT-DIALOG, then compute violations with all
three coverage tables. Returns the violation list (empty = green). This is what
the CI runner and the self-test call."
  (let ((coverage    (cadgui-drive-all-actions))
        (ws-coverage  (cadgui-drive-all-actions-through-workspace))
        (dlg-coverage (cadgui-drive-all-dialogs)))
    (cadgui-driveability-violations :coverage coverage
                                    :workspace-coverage ws-coverage
                                    :dialog-coverage dlg-coverage)))

(defun cadgui-driveability-report (&optional (stream *standard-output*))
  "Run the guard and print a human/CI-readable report to STREAM. Returns the
number of violations (0 = green). The runner exits with this as its status."
  (let ((violations (cadgui-run-driveability-check)))
    (dolist (v violations)
      (format stream "VIOLATION ~A ~S -- ~A~%"
              (getf v :kind) (getf v :id) (getf v :detail)))
    (format stream "DRIVEABILITY-VIOLATIONS ~D~%" (length violations))
    (length violations)))

;;; --- MENULOAD / CUILOAD -> menu model + action routing ----------------------
;;;
;;; app-shell item 4 (deferred-cadgui-app-shell-palettes). The engine's MENULOAD /
;;; CUILOAD parses a simplified customisation file into
;;;   (:menu-bar (:menu LABEL (:item LABEL :action CMD) ...) ...)
;;;   (:band LABEL (:button LABEL :action CMD) ...)
;;; forms and fires the :menu-loaded UI hook (cador command-file.lisp). Nothing
;;; consumed it; the Qt menu bar was hand-built. This consumer turns those forms
;;; into a flat, ordered menu MODEL -- one entry per item/button carrying its path
;;; and the cadgui ACTION it dispatches -- and declares a GUI binding for each, so
;;; the shell builds its menu bar / bands from the model and every entry routes
;;; through CADGUI-INVOKE-ACTION (nothing mutates state by another route). The
;;; :action token in the file is a command NAME: it resolves to the interactive
;;; draw/dim action registered for that command (*cadgui-command-actions*), else to
;;; :eval-command run on the command text.

(defstruct (cadgui-menu-entry (:conc-name menu-entry-))
  (kind   nil :type symbol)   ; :menu-bar or :band (the surface it came from)
  (path   nil)                ; (GROUP-LABEL ITEM-LABEL), e.g. ("File" "New")
  (label  ""  :type string)   ; the item / button label (last of PATH)
  (command "" :type string)   ; the :action command NAME from the file
  (action nil :type symbol)   ; the cadgui action id it dispatches
  (signal ""  :type string))  ; the GUI-binding signal registered for it

(defvar *cadgui-menu-model* nil
  "The cadgui-menu-entry list built from the last MENULOAD / CUILOAD, in file
order, newest load replacing the previous -- the model the Qt shell builds its
menu bar and bands from. NIL until a customisation file is loaded.")

(defun cadgui-command-action (command)
  "The cadgui action id a menu / band entry naming COMMAND (a command-name string)
dispatches: the interactive draw/dim action registered for that command name
(*cadgui-command-actions*) when there is one, else :eval-command (run on the
command text)."
  (or (cdr (assoc (string-upcase (string command)) *cadgui-command-actions*
                  :test #'string=))
      :eval-command))

(defun %cadgui-menu-signal (kind path)
  "The GUI-binding signal string for a menu entry: \"menu:File>New\" /
\"band:Draw>Line\"."
  (format nil "~A:~{~A~^>~}" (if (eq kind :band) "band" "menu") path))

(defun %cadgui-make-menu-entry (kind path command)
  (let ((cmd (if (stringp command) command "")))
    (make-cadgui-menu-entry
     :kind kind :path path :label (or (car (last path)) "")
     :command cmd :action (cadgui-command-action cmd)
     :signal (%cadgui-menu-signal kind path))))

(defun %cadgui-parse-menu-form (form)
  "One (:menu-bar ...) / (:band ...) FORM -> its list of cadgui-menu-entry, in
order. Malformed sub-forms are skipped."
  (case (first form)
    (:menu-bar
     (loop for menu in (rest form)
           when (and (consp menu) (eq (first menu) :menu) (stringp (second menu)))
             append (loop with group = (second menu)
                          for item in (cddr menu)
                          when (and (consp item) (eq (first item) :item)
                                    (stringp (second item)))
                            collect (%cadgui-make-menu-entry
                                     :menu-bar (list group (second item))
                                     (getf (cddr item) :action)))))
    (:band
     (when (stringp (second form))
       (loop with group = (second form)
             for button in (cddr form)
             when (and (consp button) (eq (first button) :button)
                       (stringp (second button)))
               collect (%cadgui-make-menu-entry
                        :band (list group (second button))
                        (getf (cddr button) :action)))))))

(defun cadgui-build-menu-model (forms)
  "FORMS (the :menu-bar / :band forms MENULOAD parsed) -> the flat ordered
cadgui-menu-entry list."
  (loop for form in forms
        when (and (consp form) (member (first form) '(:menu-bar :band)))
          append (%cadgui-parse-menu-form form)))

(defun cadgui-install-menu-forms (forms)
  "Build the menu model from FORMS, store it in *CADGUI-MENU-MODEL*, and declare a
GUI binding (signal -> action) for every entry so each routes through
CADGUI-INVOKE-ACTION. Returns the entry list."
  (let ((entries (cadgui-build-menu-model forms)))
    (setf *cadgui-menu-model* entries)
    (dolist (e entries)
      (cadgui-register-gui-binding (menu-entry-signal e) (menu-entry-action e)))
    entries))

(defun cadgui-invoke-menu-entry (entry)
  "Dispatch ENTRY through CADGUI-INVOKE-ACTION. An entry resolving to :eval-command
runs its command NAME as a command line; a specific draw/dim action is invoked with
no args (it reads its geometry interactively). Returns the action's value."
  (if (eq (menu-entry-action entry) :eval-command)
      (cadgui-invoke-action :eval-command (menu-entry-command entry))
      (cadgui-invoke-action (menu-entry-action entry))))

(defun cadgui-menu-ui-hook (host event &rest args)
  "A *CADOR-COMMAND-UI-HOOK* consumer: on :MENU-LOADED (FORMS PATH), build the
cadgui menu model + GUI bindings from FORMS; other events are ignored."
  (declare (ignore host))
  (when (eq event :menu-loaded)
    (cadgui-install-menu-forms (first args)))
  (values))

(defun cadgui-install-menu-ui-hook ()
  "Install CADGUI-MENU-UI-HOOK as the cador command UI hook, CHAINING any hook
already installed (the prior hook runs first, then the menu consumer). When no
other hook is present this is idempotent (re-installing does not stack the
consumer twice). Returns the new hook."
  (let ((prior clautolisp.cador:*cador-command-ui-hook*))
    (if (eq prior #'cadgui-menu-ui-hook)
        prior
        (setf clautolisp.cador:*cador-command-ui-hook*
              (if prior
                  (lambda (host event &rest args)
                    (apply prior host event args)
                    (apply #'cadgui-menu-ui-hook host event args))
                  #'cadgui-menu-ui-hook)))))
