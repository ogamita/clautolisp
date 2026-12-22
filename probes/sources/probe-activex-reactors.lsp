;;;; probes/sources/probe-activex-reactors.lsp
;;;;
;;;; B11 -- ActiveX / reactors (autolisp-spec ch.19/20/21). The AutoCAD
;;;; answers perish with the Windows runner; the BricsCAD-parity items
;;;; (vlax-tmatrix, the vlr-* constructor set, vlr-pers) are NOT perishable
;;;; (macOS, after sunset) and are left out here.
;;;;
;;;; Needs a LIVE ActiveX object model: a collection to iterate and a command
;;;; to fire a reactor. A headless accoreconsole has no live COM document, so
;;;; (vlax-get-acad-object) and everything downstream record `error' there --
;;;; which is itself the feasibility datum (the chapter needs a GUI seat).
;;;; clautolisp has an in-process drawing model, so its baseline answers for
;;;; the collection cases.
;;;;
;;;; THE QUESTIONS (campaign B11):
;;;;   - vlax-map-collection: what does it RETURN (nil? a list? the count?),
;;;;     and how many times is the function called?
;;;;   - reactors: which constructors exist (vlr-types), which :vlr-* event
;;;;     names a vlr-editor-reactor / vlr-acdb-reactor accepts, a bogus one,
;;;;     and whether a commandEnded reactor actually FIRES under /b.
;;;;
;;;; Portability (probes/README.org): string-held forms, (eval (read ...))'d
;;;; under vl-catch-all-apply; a missing / refused call fails THAT case only.
;;;; Reactors are removed with vlr-remove-all after each group so none linger.

;; globals the map and reactor callbacks write to
(setq *car-map-count* 0)
(setq *car-fired* nil)

(defun %car-map-cb (obj)
  (setq *car-map-count* (1+ *car-map-count*)))

(defun %car-cmd-ended (reactor args)
  (setq *car-fired* (cons "commandEnded" *car-fired*)))

(defun %car-layers ()
  (vla-get-layers (vla-get-activedocument (vlax-get-acad-object))))

(defun cad-probe--car-x (case-text)
  (cad-probe-capture "activex-reactors" case-text
    (function (lambda () (vl-prin1-to-string (eval (read case-text)))))))

(defun cad-probe--car (case thunk)
  (cad-probe-capture "activex-reactors" case thunk))

(defun cad-probe-run-activex-reactors-probes ()
  (cad-probe--car-x "(vl-load-com)")

  ;; -- feasibility: is the ActiveX object model live here? --
  (cad-probe-note "activex-reactors" "feasibility"
    "live ActiveX object model? (headless accoreconsole has none)")
  (cad-probe--car "acad-object"
    (function (lambda () (vl-prin1-to-string (type (vlax-get-acad-object))))))
  (cad-probe--car "layers-count"
    (function (lambda () (vl-prin1-to-string (vla-get-count (%car-layers))))))

  ;; -- vlax-map-collection: aggregate return + call count --
  (cad-probe-note "activex-reactors" "vlax-map-collection"
    "RETURN value of vlax-map-collection, and how many times the fn runs")
  (setq *car-map-count* 0)
  (cad-probe--car "vlax-map-collection:return"
    (function (lambda ()
      (vl-prin1-to-string
        (vlax-map-collection (%car-layers) (function %car-map-cb))))))
  (cad-probe--car-x "*car-map-count*")

  ;; -- reactor constructors + accepted :vlr-* event vocabulary --
  ;; NB: the callback list is QUOTED -- '((:vlr-commandEnded . cb)) -- because
  ;; an AutoLISP :keyword does NOT self-evaluate (it is nil unquoted), so the
  ;; event name must reach the constructor as a literal symbol.
  (cad-probe-note "activex-reactors" "reactor-vocab"
    "vlr-types; which :vlr-* events vlr-editor-reactor / vlr-acdb-reactor accept")
  (cad-probe--car-x "(vlr-types)")
  ;; acceptance via the constructor's own return: a reactor (non-nil) means
  ;; the event was accepted, an error means rejected. Works on both hosts
  ;; (vlr-reactor-p is undefined on clautolisp). (type reactor) is captured
  ;; once -- AutoCAD returns a type designator, clautolisp errors (a gap).
  (cad-probe--car-x
    "(if (vlr-editor-reactor nil '((:vlr-commandWillStart . %car-cmd-ended))) \"constructed\" \"nil\")")
  (cad-probe--car-x "(vlr-remove-all)")
  (cad-probe--car-x
    "(if (vlr-editor-reactor nil '((:vlr-commandEnded . %car-cmd-ended))) \"constructed\" \"nil\")")
  (cad-probe--car-x
    "(type (vlr-editor-reactor nil '((:vlr-commandEnded . %car-cmd-ended))))")
  (cad-probe--car-x "(vlr-remove-all)")
  (cad-probe--car-x
    "(if (vlr-acdb-reactor nil '((:vlr-objectAppended . %car-cmd-ended))) \"constructed\" \"nil\")")
  (cad-probe--car-x "(vlr-remove-all)")
  (cad-probe--car-x
    "(if (vlr-editor-reactor nil '((:vlr-totally-bogus . %car-cmd-ended))) \"constructed\" \"nil\")")
  (cad-probe--car-x "(vlr-remove-all)")

  ;; -- firing: does a commandEnded editor reactor fire under /b? --
  (cad-probe-note "activex-reactors" "firing"
    "install commandEnded reactor, run a benign command (REGENALL), did it fire?")
  (setq *car-fired* nil)
  (cad-probe--car-x
    "(if (vlr-editor-reactor nil '((:vlr-commandEnded . %car-cmd-ended))) \"constructed\" \"nil\")")
  (cad-probe--car "run-command-regenall"
    (function (lambda ()
      (command "_.REGENALL")
      (vl-prin1-to-string *car-fired*))))
  (cad-probe--car-x "*car-fired*")
  (cad-probe--car-x "(vlr-remove-all)")
  (princ))
