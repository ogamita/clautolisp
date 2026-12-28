(in-package #:clautolisp.alv)

;; Independent allowlist. Inventory additions cannot authorize new rewrites.
(defparameter *migration-recipes*
  (let* ((data (registry-data (getf *registry* :command-alternatives)))
         (entries (getf (rest data) :entries)))
    (assert (and (eq (first data) :alv-command-alternatives) (eql 2 (getf (rest data) :schema))))
    (loop for (id command variable) in
          '(("ORTHO-EXPLICIT" "ORTHO" "ORTHOMODE")
            ("GRID-EXPLICIT" "GRID" "GRIDMODE")
            ("SNAP-EXPLICIT" "SNAP" "SNAPMODE")
            ("LIMITS-CHECK" "LIMITS" "LIMCHECK")
            ("ERASE-SINGLE" "ERASE" nil))
          for entry = (find id entries :test #'equal :key (lambda (e) (getf e :id)))
          do (assert (and (equal command (getf entry :command))
                          (eq :candidate (getf entry :status))
                          (eq :autolisp (getf entry :family))
                          (equal (getf entry :drivers) '(:command :command-s :vl-cmdf))
                          (equal (getf entry :trace) (if variable '("ON-OFF") '("ENTITY" "END")))
                          (equal (getf entry :apis) (if variable '("setvar") '("entdel")))))
          collect (list (concatenate 'string "_." command) entry variable))))

(defparameter *command-assumptions*
  '("idle" "same-document" "unmodified-apis" "writable" "success"
    "no-reactors" "no-undo-observers" "no-command-observers"))
(defparameter *erase-assumptions*
  '("no-oops" "no-selection-observers" "unlocked"))

(defun point-name-p (name)
  (and (stringp name) (plusp (length name))
       (not (member name '("T" "NIL" "PAUSE") :test #'equal))
       (char<= #\A (char name 0) #\Z)
       (every (lambda (c) (or (char<= #\A c #\Z) (char<= #\0 c #\9) (char= c #\_))) name)))

(defun migration-proof (policy dialect driver tokens ignored)
  "Check one resolved pure trace. Caller proves binding provenance and API identity."
  (destructuring-bind (&optional command entry variable)
      (assoc (first tokens) *migration-recipes* :test #'equal)
    (let* ((facts (if variable *command-assumptions* (append *command-assumptions* *erase-assumptions*)))
           (arg (second tokens))
           (bit (cond ((equal arg "_ON") 1) ((equal arg "_OFF") 0))))
      (flet ((reject (why) (return-from migration-proof (values nil why))))
        (unless (and (equal dialect "clautolisp") (equal (getf policy :host) "cador")
                     (equal (getf policy :version) "2.6.218") (equal (getf policy :platform) "macos"))
          (reject "Unverified CAD target"))
        (unless (and command (member driver (getf entry :drivers)))
          (reject "Unverified driver or command"))
        (unless ignored (reject "Command result may be observed"))
        (unless (member "autolisp" (getf policy :preferred-apis '("autolisp")) :test #'equal)
          (reject "No eligible API family"))
        (unless (subsetp facts (getf policy :assume) :test #'equal)
          (reject "Missing command assumptions"))
        (unless (if variable
                    (and bit (= 2 (length tokens)))
                    (and (= 3 (length tokens)) (equal "" (third tokens))
                         (consp arg) (eq :entity (first arg)) (point-name-p (second arg))
                         (member (second arg) (getf policy :live-points) :test #'equal)))
          (reject "Unverified prompt or entity"))
        (list :id (getf entry :id) :command (getf entry :command)
              :driver (symbol-name driver) :target "clautolisp/cador/2.6.218/macos"
              :family "autolisp" :apis (getf entry :apis) :proof "conditional"
              :assumptions (if variable facts (cons (format nil "live-point ~A" (second arg)) facts))
              :evidence (list "tests/migration-probe.lsp" "discarded result" command
                              (if variable arg "single POINT and empty terminator"))
              :unmet nil :expression (if variable (format nil "(setvar ~S ~D)" variable bit)
                                        (format nil "(entdel ~A)" (second arg))))))))
