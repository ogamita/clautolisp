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

;; Logging callback for the firing-detail suite: records, per firing,
;; (current-reaction-name  the-params-argument). Deliberately 2-arg, the
;; AutoLISP reactor-callback convention; if AutoCAD passed a different arity
;; this would error and the case would be captured as such.
(setq *car-evlog* nil)
(defun %car-log-cb (rx params)
  (setq *car-evlog*
        (cons (list (vlr-current-reaction-name) params) *car-evlog*)))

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

  ;; -- event VOCABULARY per reactor type (vlr-reaction-names) --
  ;; The authoritative per-kind valid-event list: feeds clautolisp's
  ;; reaction-name validation table (#5). Try each type keyword from
  ;; (vlr-types), and also a constructed reactor object.
  (cad-probe-note "activex-reactors" "vocabulary"
    "vlr-reaction-names per reactor type -- the valid :vlr-* events each accepts")
  (foreach ty (vlr-types)
    (cad-probe--car (strcat "reaction-names:" (vl-prin1-to-string ty))
      (function (lambda () (vl-prin1-to-string (vlr-reaction-names ty))))))
  (cad-probe--car-x
    "(vlr-reaction-names (vlr-editor-reactor nil '((:vlr-commandEnded . %car-cmd-ended))))")
  (cad-probe--car-x "(vlr-remove-all)")

  ;; -- callback CONVENTION + firing detail (editor) --
  ;; How many arguments AutoCAD passes a callback, what the second (params)
  ;; argument holds per event, whether vlr-current-reaction-name works inside,
  ;; and the order events fire for one command. Feeds #6.
  (cad-probe-note "activex-reactors" "callback-convention"
    "args to a reactor callback + vlr-current-reaction-name + event order for a command")
  (setq *car-evlog* nil)
  (cad-probe--car-x
    "(if (vlr-editor-reactor nil '((:vlr-commandWillStart . %car-log-cb)
                                   (:vlr-commandEnded . %car-log-cb)
                                   (:vlr-commandCancelled . %car-log-cb)
                                   (:vlr-commandFailed . %car-log-cb))) \"installed\" \"nil\")")
  (cad-probe--car "fire:line-command"
    (function (lambda ()
      (command "_.LINE" "0,0" "1,1" "")
      (vl-prin1-to-string (reverse *car-evlog*)))))
  (cad-probe--car-x "(reverse *car-evlog*)")
  (cad-probe--car-x "(vlr-remove-all)")

  ;; -- does a :command reactor ALSO get command events, or only :editor? --
  (cad-probe-note "activex-reactors" "which-kind"
    "install a vlr-command-reactor commandEnded; does it fire too, or only editor?")
  (setq *car-evlog* nil)
  (cad-probe--car-x
    "(if (vlr-command-reactor nil '((:vlr-commandEnded . %car-log-cb))) \"installed\" \"nil\")")
  (cad-probe--car "fire:line-command-reactor"
    (function (lambda ()
      (command "_.LINE" "0,0" "2,2" "")
      (vl-prin1-to-string (reverse *car-evlog*)))))
  (cad-probe--car-x "(vlr-remove-all)")
  (princ))
