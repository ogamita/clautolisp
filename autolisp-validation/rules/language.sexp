;; ALV registry volume; data only, edit this file then regenerate docs.
(:alv-rules :schema 1 :volume :language :rules (
  (:id "ALV-READ-001" :revision 1 :category :read :volume :language
   :title "Invalid byte sequence for declared encoding"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "Invalid byte sequence for declared encoding" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-001")
   :tests (
    (:id "ALV-READ-001-POS" :kind :positive :status :scenario :fixture "UTF-8 source contains isolated continuation byte" :expect :finding)
    (:id "ALV-READ-001-NEG" :kind :negative :status :scenario :fixture "valid UTF-8 accented string" :expect :no-finding)
    (:id "ALV-READ-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-002" :revision 1 :category :read :volume :language
   :title "Token rejected by target lexical grammar"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "Token rejected by target lexical grammar" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-002")
   :tests (
    (:id "ALV-READ-002-POS" :kind :positive :status :scenario :fixture "token outside validated target alphabet" :expect :finding)
    (:id "ALV-READ-002-NEG" :kind :negative :status :scenario :fixture "supported punctuation in symbol" :expect :no-finding)
    (:id "ALV-READ-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-003" :revision 1 :category :read :volume :language
   :title "List not closed before EOF"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "List not closed before EOF" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-003")
   :tests (
    (:id "ALV-READ-003-POS" :kind :positive :status :scenario :fixture "opening parenthesis with no closing delimiter" :expect :finding)
    (:id "ALV-READ-003-NEG" :kind :negative :status :scenario :fixture "balanced nested list" :expect :no-finding)
    (:id "ALV-READ-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-004" :revision 1 :category :read :volume :language
   :title "Integer literal outside target range"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "Integer literal outside target range" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-004")
   :tests (
    (:id "ALV-READ-004-POS" :kind :positive :status :scenario :fixture "literal one greater than contract maximum" :expect :finding)
    (:id "ALV-READ-004-NEG" :kind :negative :status :scenario :fixture "maximum representable literal" :expect :no-finding)
    (:id "ALV-READ-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-005" :revision 1 :category :read :volume :language
   :title "Input is protected or binary rather than supported text"
   :class :r :scope :file :requires (:source-bytes)
   :applicability (:input-supplied) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :never
   :parameters ()
   :message "Input is protected or binary rather than supported text" :anchor "Source identity or relevant source span"
   :references ("catalogue@c0be72cd:ALV-READ-005")
   :tests (
    (:id "ALV-READ-005-POS" :kind :positive :status :scenario :fixture "compiled binary supplied as LSP" :expect :finding)
    (:id "ALV-READ-005-NEG" :kind :negative :status :scenario :fixture "plain text LSP" :expect :no-finding)
    (:id "ALV-READ-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-006" :revision 1 :category :read :volume :language
   :title "Identifier contains configured confusable character"
   :class :p :scope :token :requires (:cst :policy :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:confusable-policy :type :contract-ref :default :required :unit :none :description "Approved confusable character classes and exceptions"))
   :message "Identifier contains configured confusable character" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-006")
   :tests (
    (:id "ALV-READ-006-POS" :kind :positive :status :scenario :fixture "Latin name mixed with lookalike Cyrillic letter" :expect :finding)
    (:id "ALV-READ-006-NEG" :kind :negative :status :scenario :fixture "ordinary Latin identifier" :expect :no-finding)
    (:id "ALV-READ-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-007" :revision 1 :category :read :volume :language
   :title "Source accepted only by lax reader, rejected by target"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "Source accepted only by lax reader, rejected by target" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-007")
   :tests (
    (:id "ALV-READ-007-POS" :kind :positive :status :scenario :fixture "fixture known to require lax extension" :expect :finding)
    (:id "ALV-READ-007-NEG" :kind :negative :status :scenario :fixture "form accepted by strict target" :expect :no-finding)
    (:id "ALV-READ-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-101" :revision 1 :category :read :volume :language
   :title "BOM conflicts with explicit encoding"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "BOM conflicts with explicit encoding" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-101")
   :tests (
    (:id "ALV-READ-101-POS" :kind :positive :status :scenario :fixture "UTF-16 BOM with declared UTF-8" :expect :finding)
    (:id "ALV-READ-101-NEG" :kind :negative :status :scenario :fixture "matching UTF-8 BOM" :expect :no-finding)
    (:id "ALV-READ-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-102" :revision 1 :category :read :volume :language
   :title "Lossy decoding silently substitutes source characters"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "Lossy decoding silently substitutes source characters" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-102")
   :tests (
    (:id "ALV-READ-102-POS" :kind :positive :status :scenario :fixture "replacement required for an invalid byte" :expect :finding)
    (:id "ALV-READ-102-NEG" :kind :negative :status :scenario :fixture "lossless legacy decoding" :expect :no-finding)
    (:id "ALV-READ-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-103" :revision 1 :category :read :volume :language
   :title "Escape sequence forbidden by selected reader contract"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "Escape sequence forbidden by selected reader contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-103")
   :tests (
    (:id "ALV-READ-103-POS" :kind :positive :status :scenario :fixture "fixture containing a contract-invalid escape" :expect :finding)
    (:id "ALV-READ-103-NEG" :kind :negative :status :scenario :fixture "supported escaped quote" :expect :no-finding)
    (:id "ALV-READ-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-104" :revision 1 :category :read :volume :language
   :title "String not terminated"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "String not terminated" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-104")
   :tests (
    (:id "ALV-READ-104-POS" :kind :positive :status :scenario :fixture "opening double quote followed by EOF" :expect :finding)
    (:id "ALV-READ-104-NEG" :kind :negative :status :scenario :fixture "closed string containing escaped quote" :expect :no-finding)
    (:id "ALV-READ-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-105" :revision 1 :category :read :volume :language
   :title "Unexpected closing delimiter"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "Unexpected closing delimiter" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-105")
   :tests (
    (:id "ALV-READ-105-POS" :kind :positive :status :scenario :fixture "extra closing parenthesis after complete form" :expect :finding)
    (:id "ALV-READ-105-NEG" :kind :negative :status :scenario :fixture "balanced top-level forms" :expect :no-finding)
    (:id "ALV-READ-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-106" :revision 1 :category :read :volume :language
   :title "Invalid dotted-list grammar"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "Invalid dotted-list grammar" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-106")
   :tests (
    (:id "ALV-READ-106-POS" :kind :positive :status :scenario :fixture "quote followed by list with two dots" :expect :finding)
    (:id "ALV-READ-106-NEG" :kind :negative :status :scenario :fixture "quoted pair (a . b)" :expect :no-finding)
    (:id "ALV-READ-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-107" :revision 1 :category :read :volume :language
   :title "Quotation prefix lacks operand"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "Quotation prefix lacks operand" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-107")
   :tests (
    (:id "ALV-READ-107-POS" :kind :positive :status :scenario :fixture "quote prefix at EOF" :expect :finding)
    (:id "ALV-READ-107-NEG" :kind :negative :status :scenario :fixture "quoted symbol" :expect :no-finding)
    (:id "ALV-READ-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-108" :revision 1 :category :read :volume :language
   :title "Unterminated block comment where supported"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "Unterminated block comment where supported" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-108")
   :tests (
    (:id "ALV-READ-108-POS" :kind :positive :status :scenario :fixture "block-comment opener without terminator" :expect :finding)
    (:id "ALV-READ-108-NEG" :kind :negative :status :scenario :fixture "closed block comment" :expect :no-finding)
    (:id "ALV-READ-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-109" :revision 1 :category :read :volume :language
   :title "Literal representation differs across selected targets"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Literal representation differs across selected targets" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-109")
   :tests (
    (:id "ALV-READ-109-POS" :kind :positive :status :scenario :fixture "same literal parsed as integer vs real in verified contracts" :expect :finding)
    (:id "ALV-READ-109-NEG" :kind :negative :status :scenario :fixture "same value and representation in both" :expect :no-finding)
    (:id "ALV-READ-109-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-110" :revision 1 :category :read :volume :language
   :title "Forbidden control character in source token"
   :class :r :scope :token :requires (:decoded-source :reader-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("reader-only") :waiver :policy
   :parameters ()
   :message "Forbidden control character in source token" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-110")
   :tests (
    (:id "ALV-READ-110-POS" :kind :positive :status :scenario :fixture "identifier containing contract-forbidden control byte" :expect :finding)
    (:id "ALV-READ-110-NEG" :kind :negative :status :scenario :fixture "tab between forms" :expect :no-finding)
    (:id "ALV-READ-110-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-READ-111" :revision 1 :category :read :volume :language
   :title "Identifier contains configured invisible character"
   :class :p :scope :token :requires (:cst :policy :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:invisible-policy :type :contract-ref :default :required :unit :none :description "Invisible code points and permitted contexts"))
   :message "Identifier contains configured invisible character" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-READ-111")
   :tests (
    (:id "ALV-READ-111-POS" :kind :positive :status :scenario :fixture "name with zero-width character" :expect :finding)
    (:id "ALV-READ-111-NEG" :kind :negative :status :scenario :fixture "visible name" :expect :no-finding)
    (:id "ALV-READ-111-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SYN-001" :revision 1 :category :syn :volume :language
   :title "Operator position violates target application grammar"
   :class :s :scope :form :requires (:source-spans :ast :grammar-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Operator position violates target application grammar" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SYN-001")
   :tests (
    (:id "ALV-SYN-001-POS" :kind :positive :status :scenario :fixture "numeric literal as call head where forbidden" :expect :finding)
    (:id "ALV-SYN-001-NEG" :kind :negative :status :scenario :fixture "known function symbol as head" :expect :no-finding)
    (:id "ALV-SYN-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SYN-002" :revision 1 :category :syn :volume :language
   :title "Function parameter list violates target grammar"
   :class :s :scope :form :requires (:source-spans :ast :grammar-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Function parameter list violates target grammar" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SYN-002")
   :tests (
    (:id "ALV-SYN-002-POS" :kind :positive :status :scenario :fixture "DEFUN parameter list is a number" :expect :finding)
    (:id "ALV-SYN-002-NEG" :kind :negative :status :scenario :fixture "DEFUN parameter list is a proper list" :expect :no-finding)
    (:id "ALV-SYN-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SYN-003" :revision 1 :category :syn :volume :language
   :title "Special form has invalid operand count"
   :class :s :scope :form :requires (:source-spans :ast :grammar-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Special form has invalid operand count" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SYN-003")
   :tests (
    (:id "ALV-SYN-003-POS" :kind :positive :status :scenario :fixture "(if t 4 5 6)" :expect :finding)
    (:id "ALV-SYN-003-NEG" :kind :negative :status :scenario :fixture "(if t 4 5)" :expect :no-finding)
    (:id "ALV-SYN-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SYN-004" :revision 1 :category :syn :volume :language
   :title "Assignment target is not a legal variable designator"
   :class :s :scope :form :requires (:source-spans :ast :grammar-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Assignment target is not a legal variable designator" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SYN-004")
   :tests (
    (:id "ALV-SYN-004-POS" :kind :positive :status :scenario :fixture "(setq 2 3)" :expect :finding)
    (:id "ALV-SYN-004-NEG" :kind :negative :status :scenario :fixture "(setq count 3)" :expect :no-finding)
    (:id "ALV-SYN-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SYN-005" :revision 1 :category :syn :volume :language
   :title "Association-list element violates known pair schema"
   :class :f :scope :form :requires (:code-flow :source-spans :cfg :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Association-list element violates known pair schema" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SYN-005")
   :tests (
    (:id "ALV-SYN-005-POS" :kind :positive :status :scenario :fixture "(assoc 'a '(3 4)) under alist contract" :expect :finding)
    (:id "ALV-SYN-005-NEG" :kind :negative :status :scenario :fixture "(assoc 'a '((a . 4)))" :expect :no-finding)
    (:id "ALV-SYN-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SYN-101" :revision 1 :category :syn :volume :language
   :title "Application argument list is improper"
   :class :s :scope :form :requires (:source-spans :ast :grammar-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Application argument list is improper" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SYN-101")
   :tests (
    (:id "ALV-SYN-101-POS" :kind :positive :status :scenario :fixture "unquoted call with dotted atomic tail" :expect :finding)
    (:id "ALV-SYN-101-NEG" :kind :negative :status :scenario :fixture "proper argument list" :expect :no-finding)
    (:id "ALV-SYN-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SYN-102" :revision 1 :category :syn :volume :language
   :title "Slash delimiter occurs in invalid position or multiplicity"
   :class :s :scope :form :requires (:source-spans :ast :grammar-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Slash delimiter occurs in invalid position or multiplicity" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SYN-102")
   :tests (
    (:id "ALV-SYN-102-POS" :kind :positive :status :scenario :fixture "two slash delimiters in DEFUN list" :expect :finding)
    (:id "ALV-SYN-102-NEG" :kind :negative :status :scenario :fixture "one legal delimiter" :expect :no-finding)
    (:id "ALV-SYN-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SYN-103" :revision 1 :category :syn :volume :language
   :title "Duplicate canonical binding name in one parameter/local list"
   :class :s :scope :form :requires (:source-spans :ast :grammar-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Duplicate canonical binding name in one parameter/local list" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SYN-103")
   :tests (
    (:id "ALV-SYN-103-POS" :kind :positive :status :scenario :fixture "(defun f (item / ITEM) item)" :expect :finding)
    (:id "ALV-SYN-103-NEG" :kind :negative :status :scenario :fixture "(defun f (item / temp) item); duplicate severity governed by target, not assumed invalid" :expect :no-finding)
    (:id "ALV-SYN-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SYN-104" :revision 1 :category :syn :volume :language
   :title "Binding position contains non-symbol"
   :class :s :scope :form :requires (:source-spans :ast :grammar-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Binding position contains non-symbol" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SYN-104")
   :tests (
    (:id "ALV-SYN-104-POS" :kind :positive :status :scenario :fixture "(defun f (17) 1)" :expect :finding)
    (:id "ALV-SYN-104-NEG" :kind :negative :status :scenario :fixture "(defun f (n) n)" :expect :no-finding)
    (:id "ALV-SYN-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SYN-105" :revision 1 :category :syn :volume :language
   :title "Required function body absent under target grammar"
   :class :s :scope :form :requires (:source-spans :ast :grammar-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Required function body absent under target grammar" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SYN-105")
   :tests (
    (:id "ALV-SYN-105-POS" :kind :positive :status :scenario :fixture "bodyless DEFUN on target requiring a body" :expect :finding)
    (:id "ALV-SYN-105-NEG" :kind :negative :status :scenario :fixture "DEFUN with body" :expect :no-finding)
    (:id "ALV-SYN-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SYN-106" :revision 1 :category :syn :volume :language
   :title "SETQ has unmatched binding/value operand"
   :class :s :scope :form :requires (:source-spans :ast :grammar-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "SETQ has unmatched binding/value operand" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SYN-106")
   :tests (
    (:id "ALV-SYN-106-POS" :kind :positive :status :scenario :fixture "(setq item 1 other)" :expect :finding)
    (:id "ALV-SYN-106-NEG" :kind :negative :status :scenario :fixture "(setq item 1 other 2)" :expect :no-finding)
    (:id "ALV-SYN-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SYN-107" :revision 1 :category :syn :volume :language
   :title "COND clause has illegal structure under target grammar"
   :class :s :scope :form :requires (:source-spans :ast :grammar-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "COND clause has illegal structure under target grammar" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SYN-107")
   :tests (
    (:id "ALV-SYN-107-POS" :kind :positive :status :scenario :fixture "(cond 7)" :expect :finding)
    (:id "ALV-SYN-107-NEG" :kind :negative :status :scenario :fixture "(cond ((> x 0) x))" :expect :no-finding)
    (:id "ALV-SYN-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SYN-108" :revision 1 :category :syn :volume :language
   :title "Binding or assignment prohibited by target protection contract"
   :class :s :scope :form :requires (:source-spans :ast :grammar-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Binding or assignment prohibited by target protection contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SYN-108")
   :tests (
    (:id "ALV-SYN-108-POS" :kind :positive :status :scenario :fixture "assignment to protected constant in strict mode" :expect :finding)
    (:id "ALV-SYN-108-NEG" :kind :negative :status :scenario :fixture "assignment to permitted local" :expect :no-finding)
    (:id "ALV-SYN-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-001" :revision 1 :category :dia :volume :language
   :title "Operator unavailable in reachable target context"
   :class :c :scope :invocation :requires (:source-spans :ast :target :availability)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Operator unavailable in reachable target context" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-001")
   :tests (
    (:id "ALV-DIA-001-POS" :kind :positive :status :scenario :fixture "call to verified vendor-only primitive on unsupported target" :expect :finding)
    (:id "ALV-DIA-001-NEG" :kind :negative :status :scenario :fixture "call guarded to supporting product" :expect :no-finding)
    (:id "ALV-DIA-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-002" :revision 1 :category :dia :volume :language
   :title "Deprecated but still supported API violates selected policy"
   :class :p :scope :invocation :requires (:source-spans :ast :policy :target :availability :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ((:deprecated-api-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Deprecated but still supported API violates selected policy" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-002")
   :tests (
    (:id "ALV-DIA-002-POS" :kind :positive :status :scenario :fixture "use of contract-marked deprecated operator" :expect :finding)
    (:id "ALV-DIA-002-NEG" :kind :negative :status :scenario :fixture "approved replacement" :expect :no-finding)
    (:id "ALV-DIA-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-003" :revision 1 :category :dia :volume :language
   :title "Reachable operation depends on cross-target semantic divergence"
   :class :c :scope :invocation :requires (:source-spans :ast :target :availability)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Reachable operation depends on cross-target semantic divergence" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-003")
   :tests (
    (:id "ALV-DIA-003-POS" :kind :positive :status :scenario :fixture "contracted result differs and both targets required" :expect :finding)
    (:id "ALV-DIA-003-NEG" :kind :negative :status :scenario :fixture "required behavior same across target contracts or product branches provide equivalents" :expect :no-finding)
    (:id "ALV-DIA-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-004" :revision 1 :category :dia :volume :language
   :title "Required host library initialization does not dominate call"
   :class :f :scope :invocation :requires (:source-spans :cfg :abstract-values :target :availability :load-graph :effects)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Required host library initialization does not dominate call" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-004")
   :tests (
    (:id "ALV-DIA-004-POS" :kind :positive :status :scenario :fixture "COM call with initialization required and missing" :expect :finding)
    (:id "ALV-DIA-004-NEG" :kind :negative :status :scenario :fixture "bootstrap dominates all such calls" :expect :no-finding)
    (:id "ALV-DIA-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-005" :revision 1 :category :dia :volume :language
   :title "Path syntax incompatible with declared target OS"
   :class :c :scope :invocation :requires (:source-spans :ast :target :availability)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Path syntax incompatible with declared target OS" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-005")
   :tests (
    (:id "ALV-DIA-005-POS" :kind :positive :status :scenario :fixture "Windows-only drive path used under POSIX contract" :expect :finding)
    (:id "ALV-DIA-005-NEG" :kind :negative :status :scenario :fixture "target-appropriate resolved path" :expect :no-finding)
    (:id "ALV-DIA-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-006" :revision 1 :category :dia :volume :language
   :title "Target-dependent guard unresolved; required availability cannot be established"
   :class :f :scope :invocation :requires (:source-spans :cfg :abstract-values :target :availability :load-graph :effects)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Target-dependent guard unresolved; required availability cannot be established" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-006")
   :tests (
    (:id "ALV-DIA-006-POS" :kind :positive :status :scenario :fixture "unknown product predicate guards vendor API" :expect :finding)
    (:id "ALV-DIA-006-NEG" :kind :negative :status :scenario :fixture "guard contract excludes unsupported target" :expect :no-finding)
    (:id "ALV-DIA-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-007" :revision 1 :category :dia :volume :language
   :title "Namespace/packaging contract differs across required target builds"
   :class :c :scope :invocation :requires (:source-spans :ast :target :availability)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Namespace/packaging contract differs across required target builds" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-007")
   :tests (
    (:id "ALV-DIA-007-POS" :kind :positive :status :scenario :fixture "private binding assumed visible across isolated modules" :expect :finding)
    (:id "ALV-DIA-007-NEG" :kind :negative :status :scenario :fixture "explicit exported contract on both" :expect :no-finding)
    (:id "ALV-DIA-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-101" :revision 1 :category :dia :volume :language
   :title "Host member absent for required class/target"
   :class :c :scope :invocation :requires (:source-spans :ast :target :availability)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Host member absent for required class/target" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-101")
   :tests (
    (:id "ALV-DIA-101-POS" :kind :positive :status :scenario :fixture "call to unsupported property on known class" :expect :finding)
    (:id "ALV-DIA-101-NEG" :kind :negative :status :scenario :fixture "supported property on that class" :expect :no-finding)
    (:id "ALV-DIA-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-102" :revision 1 :category :dia :volume :language
   :title "Argument alternative unavailable in target version"
   :class :c :scope :invocation :requires (:source-spans :ast :target :availability)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Argument alternative unavailable in target version" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-102")
   :tests (
    (:id "ALV-DIA-102-POS" :kind :positive :status :scenario :fixture "OPEN encoding argument in verified legacy target lacking alternative" :expect :finding)
    (:id "ALV-DIA-102-NEG" :kind :negative :status :scenario :fixture "same call on compatible target/version/engine mode" :expect :no-finding)
    (:id "ALV-DIA-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-103" :revision 1 :category :dia :volume :language
   :title "Syntax extension not supported on target"
   :class :c :scope :invocation :requires (:source-spans :ast :target :availability)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Syntax extension not supported on target" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-103")
   :tests (
    (:id "ALV-DIA-103-POS" :kind :positive :status :scenario :fixture "target rejects known extension form" :expect :finding)
    (:id "ALV-DIA-103-NEG" :kind :negative :status :scenario :fixture "same form in supporting dialect" :expect :no-finding)
    (:id "ALV-DIA-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-104" :revision 1 :category :dia :volume :language
   :title "Declared file encoding incompatible with target engine or implicit default"
   :class :c :scope :invocation :requires (:source-spans :ast :target :availability)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Declared file encoding incompatible with target engine or implicit default" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-104")
   :tests (
    (:id "ALV-DIA-104-POS" :kind :positive :status :scenario :fixture "UTF-8 contract with incompatible legacy default" :expect :finding)
    (:id "ALV-DIA-104-NEG" :kind :negative :status :scenario :fixture "supported explicit encoding" :expect :no-finding)
    (:id "ALV-DIA-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-105" :revision 1 :category :dia :volume :language
   :title "Locale-dependent parsing/formatting violates explicit portable data schema"
   :class :c :scope :invocation :requires (:source-spans :ast :target :availability :project-contracts)
   :applicability (:source-available :verified-target-contract :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ((:portable-data-schema :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Locale-dependent parsing/formatting violates explicit portable data schema" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-105")
   :tests (
    (:id "ALV-DIA-105-POS" :kind :positive :status :scenario :fixture "localized decimal output persisted to invariant format" :expect :finding)
    (:id "ALV-DIA-105-NEG" :kind :negative :status :scenario :fixture "explicit invariant format" :expect :no-finding)
    (:id "ALV-DIA-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-106" :revision 1 :category :dia :volume :language
   :title "Per-document initialization missing on reachable document context"
   :class :f :scope :invocation :requires (:source-spans :cfg :abstract-values :target :availability :load-graph :effects)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Per-document initialization missing on reachable document context" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-106")
   :tests (
    (:id "ALV-DIA-106-POS" :kind :positive :status :scenario :fixture "library loaded only in first drawing but required in second" :expect :finding)
    (:id "ALV-DIA-106-NEG" :kind :negative :status :scenario :fixture "verified per-document bootstrap" :expect :no-finding)
    (:id "ALV-DIA-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-001" :revision 1 :category :bind :volume :language
   :title "Read has no declared or resolved binding"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Read has no declared or resolved binding" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-001")
   :tests (
    (:id "ALV-BIND-001-POS" :kind :positive :status :scenario :fixture "free read in closed world with no supplier" :expect :finding)
    (:id "ALV-BIND-001-NEG" :kind :negative :status :scenario :fixture "declared global or parameter read" :expect :no-finding)
    (:id "ALV-BIND-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-002" :revision 1 :category :bind :volume :language
   :title "Write may escape declared bindings into global state"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:allowed-globals :type :string-list :default () :unit :names :description "Explicit global write exemptions; contracts may supply additional bindings"))
   :message "Write may escape declared bindings into global state" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-002")
   :tests (
    (:id "ALV-BIND-002-POS" :kind :positive :status :scenario :fixture "SETQ, resolved SET, iteration binding or documented output argument writes undeclared name under target contract" :expect :finding)
    (:id "ALV-BIND-002-NEG" :kind :negative :status :scenario :fixture "slash-local, active declared dynamic binding or approved global write" :expect :no-finding)
    (:id "ALV-BIND-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-003" :revision 1 :category :bind :volume :language
   :title "Implicit initial NIL local reaches consumer requiring non-NIL"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Implicit initial NIL local reaches consumer requiring non-NIL" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-003")
   :tests (
    (:id "ALV-BIND-003-POS" :kind :positive :status :scenario :fixture "(defun f (/ n) (+ 2 n))" :expect :finding)
    (:id "ALV-BIND-003-NEG" :kind :negative :status :scenario :fixture "(defun f (/ n) (setq n 4) (+ 2 n))" :expect :no-finding)
    (:id "ALV-BIND-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-004" :revision 1 :category :bind :volume :language
   :title "Parameter is never read, excluding mandated unused signature"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use :liveness :call-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:allowed-unused :type :string-list :default () :unit :names :description "Explicit unused parameter names in addition to signature contracts"))
   :message "Parameter is never read, excluding mandated unused signature" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-004")
   :tests (
    (:id "ALV-BIND-004-POS" :kind :positive :status :scenario :fixture "(defun f (n) 4), or reference to n only in inert quote" :expect :finding)
    (:id "ALV-BIND-004-NEG" :kind :negative :status :scenario :fixture "(defun f (n) (+ 4 n)), proven transitive read, or unused parameter required by signature" :expect :no-finding)
    (:id "ALV-BIND-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-005" :revision 1 :category :bind :volume :language
   :title "Dynamic variable capture proven at call edge"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use :call-graph :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:binding-intent-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Dynamic variable capture proven at call edge" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-005")
   :tests (
    (:id "ALV-BIND-005-POS" :kind :positive :status :scenario :fixture "callee free name resolves to unexpected caller local" :expect :finding)
    (:id "ALV-BIND-005-NEG" :kind :negative :status :scenario :fixture "callee parameter explicitly passed" :expect :no-finding)
    (:id "ALV-BIND-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-006" :revision 1 :category :bind :volume :language
   :title "Permitted redefinition of predefined callable violates policy"
   :class :c :scope :binding :requires (:code-flow :source-spans :ast :target :bindings :def-use :load-graph :project-contracts)
   :applicability (:source-available :verified-target-contract :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:redefinition-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Permitted redefinition of predefined callable violates policy" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-006")
   :tests (
    (:id "ALV-BIND-006-POS" :kind :positive :status :scenario :fixture "DEFUN uses builtin name under no-redefinition policy" :expect :finding)
    (:id "ALV-BIND-006-NEG" :kind :negative :status :scenario :fixture "ordinary private name" :expect :no-finding)
    (:id "ALV-BIND-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-007" :revision 1 :category :bind :volume :language
   :title "Required value read before its initialization (including cross-file bootstrap)"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use :load-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Required value read before its initialization (including cross-file bootstrap)" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-007")
   :tests (
    (:id "ALV-BIND-007-POS" :kind :positive :status :scenario :fixture "entry or load-time initializer reads value before bootstrap sets it" :expect :finding)
    (:id "ALV-BIND-007-NEG" :kind :negative :status :scenario :fixture "initializer dominates use" :expect :no-finding)
    (:id "ALV-BIND-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-008" :revision 1 :category :bind :volume :language
   :title "Multiple definitions of same callable execute in one load namespace contrary to policy"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use :load-graph :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:redefinition-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Multiple definitions of same callable execute in one load namespace contrary to policy" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-008")
   :tests (
    (:id "ALV-BIND-008-POS" :kind :positive :status :scenario :fixture "two files define same canonical function in one namespace" :expect :finding)
    (:id "ALV-BIND-008-NEG" :kind :negative :status :scenario :fixture "separate namespaces or authorized replacement" :expect :no-finding)
    (:id "ALV-BIND-008-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-009" :revision 1 :category :bind :volume :language
   :title "Recursive invocation shares a nonlocal temporary that is clobbered"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use :call-graph :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:binding-intent-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Recursive invocation shares a nonlocal temporary that is clobbered" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-009")
   :tests (
    (:id "ALV-BIND-009-POS" :kind :positive :status :scenario :fixture "recursive routine overwrites global accumulator needed by caller" :expect :finding)
    (:id "ALV-BIND-009-NEG" :kind :negative :status :scenario :fixture "per-invocation slash-local accumulator" :expect :no-finding)
    (:id "ALV-BIND-009-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-010" :revision 1 :category :bind :volume :language
   :title "Global access violates explicit allowed-state contract"
   :class :p :scope :binding :requires (:code-flow :source-spans :ast :policy :bindings :def-use :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:allowed-state :type :contract-ref :default :required :unit :none :description "Allowed global reads per role"))
   :message "Global access violates explicit allowed-state contract" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-010")
   :tests (
    (:id "ALV-BIND-010-POS" :kind :positive :status :scenario :fixture "function reads forbidden but declared global" :expect :finding)
    (:id "ALV-BIND-010-NEG" :kind :negative :status :scenario :fixture "function reads permitted global" :expect :no-finding)
    (:id "ALV-BIND-010-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-011" :revision 1 :category :bind :volume :language
   :title "Same name reused for incompatible declared roles"
   :class :p :scope :binding :requires (:code-flow :source-spans :ast :policy :bindings :def-use :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:name-role-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Same name reused for incompatible declared roles" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-011")
   :tests (
    (:id "ALV-BIND-011-POS" :kind :positive :status :scenario :fixture "identifier used as data and callable contrary to project name-role contract" :expect :finding)
    (:id "ALV-BIND-011-NEG" :kind :negative :status :scenario :fixture "separate identifiers" :expect :no-finding)
    (:id "ALV-BIND-011-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-012" :revision 1 :category :bind :volume :language
   :title "Binding name violates configured role pattern"
   :class :p :scope :binding :requires (:code-flow :source-spans :ast :policy :bindings :def-use :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:role-patterns :type :contract-ref :default :required :unit :none :description "Naming patterns by binding role"))
   :message "Binding name violates configured role pattern" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-012")
   :tests (
    (:id "ALV-BIND-012-POS" :kind :positive :status :scenario :fixture "global lacks requested earmuffs" :expect :finding)
    (:id "ALV-BIND-012-NEG" :kind :negative :status :scenario :fixture "global matches configured pattern" :expect :no-finding)
    (:id "ALV-BIND-012-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-101" :revision 1 :category :bind :volume :language
   :title "Free dynamic read not declared as intentional dependency"
   :class :p :scope :binding :requires (:code-flow :source-spans :ast :policy :bindings :def-use :call-graph :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:dynamic-dependencies :type :contract-ref :default :required :unit :none :description "Intentional dynamically supplied names"))
   :message "Free dynamic read not declared as intentional dependency" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-101")
   :tests (
    (:id "ALV-BIND-101-POS" :kind :positive :status :scenario :fixture "callee reads a caller local without contract" :expect :finding)
    (:id "ALV-BIND-101-NEG" :kind :negative :status :scenario :fixture "explicit dynamic dependency contract" :expect :no-finding)
    (:id "ALV-BIND-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-102" :revision 1 :category :bind :volume :language
   :title "Slash-local declaration is never referenced"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use :liveness :call-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ()
   :message "Slash-local declaration is never referenced" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-102")
   :tests (
    (:id "ALV-BIND-102-POS" :kind :positive :status :scenario :fixture "(defun f (/ unused) 4)" :expect :finding)
    (:id "ALV-BIND-102-NEG" :kind :negative :status :scenario :fixture "(defun f (/ used) (setq used 4) used)" :expect :no-finding)
    (:id "ALV-BIND-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-103" :revision 1 :category :bind :volume :language
   :title "Assigned value overwritten or abandoned without any read"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use :liveness :call-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ()
   :message "Assigned value overwritten or abandoned without any read" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-103")
   :tests (
    (:id "ALV-BIND-103-POS" :kind :positive :status :scenario :fixture "two assignments to local before its only read" :expect :finding)
    (:id "ALV-BIND-103-NEG" :kind :negative :status :scenario :fixture "read between assignments" :expect :no-finding)
    (:id "ALV-BIND-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-104" :revision 1 :category :bind :volume :language
   :title "Free variable capturable by another admitted caller"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use :call-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Free variable capturable by another admitted caller" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-104")
   :tests (
    (:id "ALV-BIND-104-POS" :kind :positive :status :scenario :fixture "open caller set permits same-name local" :expect :finding)
    (:id "ALV-BIND-104-NEG" :kind :negative :status :scenario :fixture "closed call graph or explicit capture contract" :expect :no-finding)
    (:id "ALV-BIND-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-105" :revision 1 :category :bind :volume :language
   :title "Local binding shadows intended enclosing binding"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:binding-intent-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Local binding shadows intended enclosing binding" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-105")
   :tests (
    (:id "ALV-BIND-105-POS" :kind :positive :status :scenario :fixture "nested binding hides referenced outer value against role contract" :expect :finding)
    (:id "ALV-BIND-105-NEG" :kind :negative :status :scenario :fixture "distinct binding names or intentional shadow" :expect :no-finding)
    (:id "ALV-BIND-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-106" :revision 1 :category :bind :volume :language
   :title "Local binding masks builtin callable under target lookup contract"
   :class :c :scope :binding :requires (:code-flow :source-spans :ast :target :bindings :def-use)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ()
   :message "Local binding masks builtin callable under target lookup contract" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-106")
   :tests (
    (:id "ALV-BIND-106-POS" :kind :positive :status :scenario :fixture "local named after callable shadows it" :expect :finding)
    (:id "ALV-BIND-106-NEG" :kind :negative :status :scenario :fixture "distinct local name" :expect :no-finding)
    (:id "ALV-BIND-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-107" :revision 1 :category :bind :volume :language
   :title "Write overwrites nonprotected predefined value contrary to policy"
   :class :c :scope :binding :requires (:code-flow :source-spans :ast :target :bindings :def-use :project-contracts)
   :applicability (:source-available :verified-target-contract :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:predefined-value-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Write overwrites nonprotected predefined value contrary to policy" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-107")
   :tests (
    (:id "ALV-BIND-107-POS" :kind :positive :status :scenario :fixture "assignment to predefined mutable constant-like name" :expect :finding)
    (:id "ALV-BIND-107-NEG" :kind :negative :status :scenario :fixture "explicitly permitted host update" :expect :no-finding)
    (:id "ALV-BIND-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-108" :revision 1 :category :bind :volume :language
   :title "Established persistent global reset unexpectedly"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use :load-graph :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:persistence-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Established persistent global reset unexpectedly" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-108")
   :tests (
    (:id "ALV-BIND-108-POS" :kind :positive :status :scenario :fixture "reload unconditionally resets session state declared persistent" :expect :finding)
    (:id "ALV-BIND-108-NEG" :kind :negative :status :scenario :fixture "guarded first initialization" :expect :no-finding)
    (:id "ALV-BIND-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-109" :revision 1 :category :bind :volume :language
   :title "Mutually exclusive definitions give incompatible callable contracts"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use :load-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ()
   :message "Mutually exclusive definitions give incompatible callable contracts" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-109")
   :tests (
    (:id "ALV-BIND-109-POS" :kind :positive :status :scenario :fixture "branches define same function with different arity" :expect :finding)
    (:id "ALV-BIND-109-NEG" :kind :negative :status :scenario :fixture "compatible branch signatures" :expect :no-finding)
    (:id "ALV-BIND-109-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-110" :revision 1 :category :bind :volume :language
   :title "Nested DEFUN mutates shared function environment contrary to policy"
   :class :p :scope :binding :requires (:code-flow :source-spans :ast :policy :bindings :def-use :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:nested-definition-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Nested DEFUN mutates shared function environment contrary to policy" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-110")
   :tests (
    (:id "ALV-BIND-110-POS" :kind :positive :status :scenario :fixture "entry defines global helper on each call" :expect :finding)
    (:id "ALV-BIND-110-NEG" :kind :negative :status :scenario :fixture "top-level private helper" :expect :no-finding)
    (:id "ALV-BIND-110-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-BIND-111" :revision 1 :category :bind :volume :language
   :title "Global write violates explicit allowed-state contract"
   :class :p :scope :binding :requires (:code-flow :source-spans :ast :policy :bindings :def-use :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:allowed-state :type :contract-ref :default :required :unit :none :description "Allowed global writes per role"))
   :message "Global write violates explicit allowed-state contract" :anchor "Declaration or offending reference; related reaching binding"
   :references ("catalogue@c0be72cd:ALV-BIND-111")
   :tests (
    (:id "ALV-BIND-111-POS" :kind :positive :status :scenario :fixture "function writes read-only declared global" :expect :finding)
    (:id "ALV-BIND-111-NEG" :kind :negative :status :scenario :fixture "function only reads it" :expect :no-finding)
    (:id "ALV-BIND-111-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-001" :revision 1 :category :call :volume :language
   :title "Direct callable has no provider in declared closed world"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Direct callable has no provider in declared closed world" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-001")
   :tests (
    (:id "ALV-CALL-001-POS" :kind :positive :status :scenario :fixture "misspelled function with no provider" :expect :finding)
    (:id "ALV-CALL-001-NEG" :kind :negative :status :scenario :fixture "declared external callable" :expect :no-finding)
    (:id "ALV-CALL-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-002" :revision 1 :category :call :volume :language
   :title "Resolved ordinary call argument count incompatible with signature"
   :class :s :scope :invocation :requires (:source-spans :ast :grammar-contracts :bindings :operator-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Resolved ordinary call argument count incompatible with signature" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-002")
   :tests (
    (:id "ALV-CALL-002-POS" :kind :positive :status :scenario :fixture "(sqrt 2 3)" :expect :finding)
    (:id "ALV-CALL-002-NEG" :kind :negative :status :scenario :fixture "(sqrt 2)" :expect :no-finding)
    (:id "ALV-CALL-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-003" :revision 1 :category :call :volume :language
   :title "Value used as callable is not callable under target contract"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Value used as callable is not callable under target contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-003")
   :tests (
    (:id "ALV-CALL-003-POS" :kind :positive :status :scenario :fixture "APPLY target is an integer" :expect :finding)
    (:id "ALV-CALL-003-NEG" :kind :negative :status :scenario :fixture "APPLY target is known callable designator" :expect :no-finding)
    (:id "ALV-CALL-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-004" :revision 1 :category :call :volume :language
   :title "Escaping function value refers to expired intended dynamic binding"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph :lifetimes :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:binding-intent-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Escaping function value refers to expired intended dynamic binding" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-004")
   :tests (
    (:id "ALV-CALL-004-POS" :kind :positive :status :scenario :fixture "returned lambda reads maker parameter after maker returns" :expect :finding)
    (:id "ALV-CALL-004-NEG" :kind :negative :status :scenario :fixture "returned callable takes required value explicitly" :expect :no-finding)
    (:id "ALV-CALL-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-005" :revision 1 :category :call :volume :language
   :title "Downward funarg executes under unintended intervening binding"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:binding-intent-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Downward funarg executes under unintended intervening binding" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-005")
   :tests (
    (:id "ALV-CALL-005-POS" :kind :positive :status :scenario :fixture "callback free name masked by intermediary local" :expect :finding)
    (:id "ALV-CALL-005-NEG" :kind :negative :status :scenario :fixture "direct invocation without mask" :expect :no-finding)
    (:id "ALV-CALL-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-006" :revision 1 :category :call :volume :language
   :title "Callable reference captured by unexpected dynamic binding"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Callable reference captured by unexpected dynamic binding" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-006")
   :tests (
    (:id "ALV-CALL-006-POS" :kind :positive :status :scenario :fixture "call resolves to caller-bound designator rather than intended global under verified lookup" :expect :finding)
    (:id "ALV-CALL-006-NEG" :kind :negative :status :scenario :fixture "call resolves to intended definition" :expect :no-finding)
    (:id "ALV-CALL-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-007" :revision 2 :category :call :volume :language
   :title "Executable value at EVAL or equivalent sink cannot be resolved statically"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness" "assurance") :waiver :policy
   :parameters ()
   :message "Executable value at EVAL or equivalent sink cannot be resolved statically" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-007" "AutoLISP Spec / Function Entry: EVAL")
   :tests (
    (:id "ALV-CALL-007-POS" :kind :positive :status :scenario :fixture "EVAL receives list assembled using runtime-dependent unknown operators or forms; warn about incomplete code coverage" :expect :finding)
    (:id "ALV-CALL-007-NEG" :kind :negative :status :scenario :fixture "EVAL receives a finite set of forms reconstructed through QUOTE, LIST, CONS, APPEND or SUBST; analyze all as code with provenance" :expect :no-finding)
    (:id "ALV-CALL-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Unknown target semantics or unresolved executable sink itself; report coverage uncertainty without claiming an EVAL-body violation." :expect :inconclusive)
   ))
  (:id "ALV-CALL-008" :revision 1 :category :call :volume :language
   :title "Private callable unreachable from complete declared entry set"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ()
   :message "Private callable unreachable from complete declared entry set" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-008")
   :tests (
    (:id "ALV-CALL-008-POS" :kind :positive :status :scenario :fixture "unused private helper in closed graph" :expect :finding)
    (:id "ALV-CALL-008-NEG" :kind :negative :status :scenario :fixture "helper referenced by registered callback" :expect :no-finding)
    (:id "ALV-CALL-008-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-009" :revision 1 :category :call :volume :language
   :title "Recursive SCC violates no-recursion policy"
   :class :p :scope :invocation :requires (:code-flow :source-spans :ast :policy :bindings :operator-contracts :call-graph :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("assurance") :waiver :policy
   :parameters ((:recursion-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Recursive SCC violates no-recursion policy" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-009")
   :tests (
    (:id "ALV-CALL-009-POS" :kind :positive :status :scenario :fixture "direct or mutual recursion" :expect :finding)
    (:id "ALV-CALL-009-NEG" :kind :negative :status :scenario :fixture "acyclic call graph" :expect :no-finding)
    (:id "ALV-CALL-009-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-010" :revision 1 :category :call :volume :language
   :title "Registered callback signature incompatible with event contract"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph :callback-graph :event-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Registered callback signature incompatible with event contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-010")
   :tests (
    (:id "ALV-CALL-010-POS" :kind :positive :status :scenario :fixture "wrong required arguments for known event" :expect :finding)
    (:id "ALV-CALL-010-NEG" :kind :negative :status :scenario :fixture "matching event signature" :expect :no-finding)
    (:id "ALV-CALL-010-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-101" :revision 1 :category :call :volume :language
   :title "Indirect callable cannot be resolved under required coverage"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("assurance") :waiver :policy
   :parameters ()
   :message "Indirect callable cannot be resolved under required coverage" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-101")
   :tests (
    (:id "ALV-CALL-101-POS" :kind :positive :status :scenario :fixture "APPLY target from unknown input" :expect :finding)
    (:id "ALV-CALL-101-NEG" :kind :negative :status :scenario :fixture "APPLY target from finite known callable set" :expect :no-finding)
    (:id "ALV-CALL-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-102" :revision 1 :category :call :volume :language
   :title "APPLY argument container is not proper list"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "APPLY argument container is not proper list" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-102")
   :tests (
    (:id "ALV-CALL-102-POS" :kind :positive :status :scenario :fixture "(apply '+ '(1 . 2))" :expect :finding)
    (:id "ALV-CALL-102-NEG" :kind :negative :status :scenario :fixture "(apply '+ '(1 2))" :expect :no-finding)
    (:id "ALV-CALL-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-103" :revision 1 :category :call :volume :language
   :title "Higher-order callback arity incompatible with invocation protocol"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph :callback-graph :event-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Higher-order callback arity incompatible with invocation protocol" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-103")
   :tests (
    (:id "ALV-CALL-103-POS" :kind :positive :status :scenario :fixture "one-argument predicate used by a two-argument comparator" :expect :finding)
    (:id "ALV-CALL-103-NEG" :kind :negative :status :scenario :fixture "two-argument comparator" :expect :no-finding)
    (:id "ALV-CALL-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-104" :revision 1 :category :call :volume :language
   :title "Reflective symbol access unresolved under coverage contract"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("assurance") :waiver :policy
   :parameters ()
   :message "Reflective symbol access unresolved under coverage contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-104")
   :tests (
    (:id "ALV-CALL-104-POS" :kind :positive :status :scenario :fixture "SET with unknown symbol target" :expect :finding)
    (:id "ALV-CALL-104-NEG" :kind :negative :status :scenario :fixture "SET with known quoted local symbol" :expect :no-finding)
    (:id "ALV-CALL-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-105" :revision 1 :category :call :volume :language
   :title "Recursive termination/depth bound not established when required"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("assurance") :waiver :policy
   :parameters ((:termination-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Recursive termination/depth bound not established when required" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-105")
   :tests (
    (:id "ALV-CALL-105-POS" :kind :positive :status :scenario :fixture "recursive call without decreasing measure or bound" :expect :finding)
    (:id "ALV-CALL-105-NEG" :kind :negative :status :scenario :fixture "contracted decreasing bounded measure" :expect :no-finding)
    (:id "ALV-CALL-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-106" :revision 1 :category :call :volume :language
   :title "Callback outlives required resource or document context"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph :callback-graph :event-contracts :lifetimes)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Callback outlives required resource or document context" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-106")
   :tests (
    (:id "ALV-CALL-106-POS" :kind :positive :status :scenario :fixture "callback kept after resource owner disposed" :expect :finding)
    (:id "ALV-CALL-106-NEG" :kind :negative :status :scenario :fixture "callback removed before disposal" :expect :no-finding)
    (:id "ALV-CALL-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-001" :revision 1 :category :flow :volume :language
   :title "Statement unreachable under verified CFG"
   :class :f :scope :form :requires (:code-flow :source-spans :cfg :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Statement unreachable under verified CFG" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-FLOW-001")
   :tests (
    (:id "ALV-FLOW-001-POS" :kind :positive :status :scenario :fixture "statement after unconditional exit" :expect :finding)
    (:id "ALV-FLOW-001-NEG" :kind :negative :status :scenario :fixture "statement on reachable branch" :expect :no-finding)
    (:id "ALV-FLOW-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-002" :revision 1 :category :flow :volume :language
   :title "Required decision outcome missing"
   :class :f :scope :form :requires (:code-flow :source-spans :cfg :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:result-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Required decision outcome missing" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-FLOW-002")
   :tests (
    (:id "ALV-FLOW-002-POS" :kind :positive :status :scenario :fixture "declared two-result contract but IF has no else and false result invalid" :expect :finding)
    (:id "ALV-FLOW-002-NEG" :kind :negative :status :scenario :fixture "both outcomes satisfy contract" :expect :no-finding)
    (:id "ALV-FLOW-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-003" :revision 1 :category :flow :volume :language
   :title "Loop progress absent under declared termination measure"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :proof-obligations :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:termination-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Loop progress absent under declared termination measure" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-FLOW-003")
   :tests (
    (:id "ALV-FLOW-003-POS" :kind :positive :status :scenario :fixture "WHILE tests immutable counter and body cannot change it" :expect :finding)
    (:id "ALV-FLOW-003-NEG" :kind :negative :status :scenario :fixture "counter advances toward bound" :expect :no-finding)
    (:id "ALV-FLOW-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-004" :revision 1 :category :flow :volume :language
   :title "Non-NIL return kind violates declared signature on feasible path"
   :class :f :scope :function :requires (:code-flow :source-spans :cfg :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:result-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Non-NIL return kind violates declared signature on feasible path" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-FLOW-004")
   :tests (
    (:id "ALV-FLOW-004-POS" :kind :positive :status :scenario :fixture "one branch returns string but contract number" :expect :finding)
    (:id "ALV-FLOW-004-NEG" :kind :negative :status :scenario :fixture "all branches return numbers" :expect :no-finding)
    (:id "ALV-FLOW-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-005" :revision 1 :category :flow :volume :language
   :title "Caught failure or cancellation silently ignored contrary to handling policy"
   :class :p :scope :form :requires (:code-flow :source-spans :ast :policy :cfg :abstract-values :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:failure-handling-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Caught failure or cancellation silently ignored contrary to handling policy" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-FLOW-005")
   :tests (
    (:id "ALV-FLOW-005-POS" :kind :positive :status :scenario :fixture "error branch does nothing then resumes unsafe operation" :expect :finding)
    (:id "ALV-FLOW-005-NEG" :kind :negative :status :scenario :fixture "error branch returns or reports according to policy" :expect :no-finding)
    (:id "ALV-FLOW-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-006" :revision 1 :category :flow :volume :language
   :title "Functional update result discarded with no effective mutation"
   :class :f :scope :form :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :effects)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Functional update result discarded with no effective mutation" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-FLOW-006")
   :tests (
    (:id "ALV-FLOW-006-POS" :kind :positive :status :scenario :fixture "(subst 'b 'a items) where intended updated list is never used" :expect :finding)
    (:id "ALV-FLOW-006-NEG" :kind :negative :status :scenario :fixture "assign returned list" :expect :no-finding)
    (:id "ALV-FLOW-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-101" :revision 1 :category :flow :volume :language
   :title "Predicate constant on every reaching state"
   :class :f :scope :form :requires (:code-flow :source-spans :cfg :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Predicate constant on every reaching state" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-FLOW-101")
   :tests (
    (:id "ALV-FLOW-101-POS" :kind :positive :status :scenario :fixture "IF of known always-true value" :expect :finding)
    (:id "ALV-FLOW-101-NEG" :kind :negative :status :scenario :fixture "predicate on unconstrained argument" :expect :no-finding)
    (:id "ALV-FLOW-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-102" :revision 1 :category :flow :volume :language
   :title "Later branch predicate duplicates already excluded predicate"
   :class :f :scope :form :requires (:code-flow :source-spans :cfg :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Later branch predicate duplicates already excluded predicate" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-FLOW-102")
   :tests (
    (:id "ALV-FLOW-102-POS" :kind :positive :status :scenario :fixture "COND repeats identical pure test after first clause" :expect :finding)
    (:id "ALV-FLOW-102-NEG" :kind :negative :status :scenario :fixture "distinct feasible predicates" :expect :no-finding)
    (:id "ALV-FLOW-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-103" :revision 1 :category :flow :volume :language
   :title "Assignment used as condition contrary to explicit intent policy"
   :class :p :scope :form :requires (:code-flow :source-spans :ast :policy :cfg :abstract-values :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:condition-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Assignment used as condition contrary to explicit intent policy" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-FLOW-103")
   :tests (
    (:id "ALV-FLOW-103-POS" :kind :positive :status :scenario :fixture "SETQ in branch predicate under prohibition" :expect :finding)
    (:id "ALV-FLOW-103-NEG" :kind :negative :status :scenario :fixture "separate assignment and predicate" :expect :no-finding)
    (:id "ALV-FLOW-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-104" :revision 1 :category :flow :volume :language
   :title "Required operation result discarded despite explicit result-use obligation"
   :class :p :scope :form :requires (:code-flow :source-spans :ast :policy :cfg :abstract-values :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:result-use-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Required operation result discarded despite explicit result-use obligation" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-FLOW-104")
   :tests (
    (:id "ALV-FLOW-104-POS" :kind :positive :status :scenario :fixture "creation, mutation or dialog status discarded before dependent work" :expect :finding)
    (:id "ALV-FLOW-104-NEG" :kind :negative :status :scenario :fixture "status consumed or explicit permitted ignore" :expect :no-finding)
    (:id "ALV-FLOW-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-105" :revision 1 :category :flow :volume :language
   :title "REPEAT count violates target count contract"
   :class :f :scope :form :requires (:code-flow :source-spans :cfg :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "REPEAT count violates target count contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-FLOW-105")
   :tests (
    (:id "ALV-FLOW-105-POS" :kind :positive :status :scenario :fixture "count outside verified allowed domain" :expect :finding)
    (:id "ALV-FLOW-105-NEG" :kind :negative :status :scenario :fixture "valid count" :expect :no-finding)
    (:id "ALV-FLOW-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-106" :revision 1 :category :flow :volume :language
   :title "Required traversal bound cannot be established"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :proof-obligations :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("assurance") :waiver :policy
   :parameters ((:termination-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Required traversal bound cannot be established" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-FLOW-106")
   :tests (
    (:id "ALV-FLOW-106-POS" :kind :positive :status :scenario :fixture "walk follows unbounded unknown links" :expect :finding)
    (:id "ALV-FLOW-106-NEG" :kind :negative :status :scenario :fixture "contracted finite bounded traversal" :expect :no-finding)
    (:id "ALV-FLOW-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-107" :revision 1 :category :flow :volume :language
   :title "Required non-NIL return absent on feasible path"
   :class :f :scope :function :requires (:code-flow :source-spans :cfg :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:result-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Required non-NIL return absent on feasible path" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-FLOW-107")
   :tests (
    (:id "ALV-FLOW-107-POS" :kind :positive :status :scenario :fixture "contract requires non-NIL but implicit NIL path" :expect :finding)
    (:id "ALV-FLOW-107-NEG" :kind :negative :status :scenario :fixture "all exits return required non-NIL value" :expect :no-finding)
    (:id "ALV-FLOW-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-FLOW-108" :revision 1 :category :flow :volume :language
   :title "Mutation through alias violates ownership contract"
   :class :f :scope :form :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :effects :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:ownership-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Mutation through alias violates ownership contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-FLOW-108")
   :tests (
    (:id "ALV-FLOW-108-POS" :kind :positive :status :scenario :fixture "shared host object modified through borrowed alias" :expect :finding)
    (:id "ALV-FLOW-108-NEG" :kind :negative :status :scenario :fixture "independent owned object modified" :expect :no-finding)
    (:id "ALV-FLOW-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-001" :revision 1 :category :type :volume :language
   :title "Argument kind incompatible with resolved contract outside named special cases"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Argument kind incompatible with resolved contract outside named special cases" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-001")
   :tests (
    (:id "ALV-TYPE-001-POS" :kind :positive :status :scenario :fixture "(strlen 42) or a quoted arithmetic form supplied to a numeric consumer" :expect :finding)
    (:id "ALV-TYPE-001-NEG" :kind :negative :status :scenario :fixture "(strlen \"abc\") or actual evaluated numeric result" :expect :no-finding)
    (:id "ALV-TYPE-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-002" :revision 1 :category :type :volume :language
   :title "Nullable result reaches consumer requiring non-NIL without dominating refinement"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Nullable result reaches consumer requiring non-NIL without dominating refinement" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-002")
   :tests (
    (:id "ALV-TYPE-002-POS" :kind :positive :status :scenario :fixture "SSGET result passed directly to SSLENGTH" :expect :finding)
    (:id "ALV-TYPE-002-NEG" :kind :negative :status :scenario :fixture "branch guards selection before SSLENGTH" :expect :no-finding)
    (:id "ALV-TYPE-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-003" :revision 1 :category :type :volume :language
   :title "Divisor can be zero on feasible path"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Divisor can be zero on feasible path" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-003")
   :tests (
    (:id "ALV-TYPE-003-POS" :kind :positive :status :scenario :fixture "(/ 11 0)" :expect :finding)
    (:id "ALV-TYPE-003-NEG" :kind :negative :status :scenario :fixture "(/ 11 3) or guarded divisor; deliberate caught error handled under explicit policy" :expect :no-finding)
    (:id "ALV-TYPE-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-004" :revision 1 :category :type :volume :language
   :title "Sequence index outside contract domain"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Sequence index outside contract domain" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-004")
   :tests (
    (:id "ALV-TYPE-004-POS" :kind :positive :status :scenario :fixture "NTH beyond known list length where element required" :expect :finding)
    (:id "ALV-TYPE-004-NEG" :kind :negative :status :scenario :fixture "valid index" :expect :no-finding)
    (:id "ALV-TYPE-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-005" :revision 1 :category :type :volume :language
   :title "Selection filter uses invalid typed group value"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :operator-contracts :abstract-values :selection-contracts)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Selection filter uses invalid typed group value" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-005")
   :tests (
    (:id "ALV-TYPE-005-POS" :kind :positive :status :scenario :fixture "literal filter key with incompatible value type" :expect :finding)
    (:id "ALV-TYPE-005-NEG" :kind :negative :status :scenario :fixture "matching type per filter schema" :expect :no-finding)
    (:id "ALV-TYPE-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-006" :revision 1 :category :type :volume :language
   :title "Quantity unit mismatches consumer contract"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Quantity unit mismatches consumer contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-006")
   :tests (
    (:id "ALV-TYPE-006-POS" :kind :positive :status :scenario :fixture "degree-tagged value passed to radians-only interface" :expect :finding)
    (:id "ALV-TYPE-006-NEG" :kind :negative :status :scenario :fixture "explicit degree-to-radian conversion" :expect :no-finding)
    (:id "ALV-TYPE-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-007" :revision 1 :category :type :volume :language
   :title "Exact equality of computed floating quantities violates tolerance policy"
   :class :p :scope :invocation :requires (:code-flow :source-spans :ast :policy :operator-contracts :abstract-values :geometry-contracts :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:tolerance-policy :type :contract-ref :default :required :unit :none :description "Units, scale and permitted comparison tolerances"))
   :message "Exact equality of computed floating quantities violates tolerance policy" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-007")
   :tests (
    (:id "ALV-TYPE-007-POS" :kind :positive :status :scenario :fixture "two computed coordinates compared exactly" :expect :finding)
    (:id "ALV-TYPE-007-NEG" :kind :negative :status :scenario :fixture "comparison with project tolerance" :expect :no-finding)
    (:id "ALV-TYPE-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-101" :revision 1 :category :type :volume :language
   :title "Arithmetic exceeds target numeric range"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Arithmetic exceeds target numeric range" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-101")
   :tests (
    (:id "ALV-TYPE-101-POS" :kind :positive :status :scenario :fixture "known multiplication outside representable range" :expect :finding)
    (:id "ALV-TYPE-101-NEG" :kind :negative :status :scenario :fixture "bounded multiplication" :expect :no-finding)
    (:id "ALV-TYPE-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-102" :revision 1 :category :type :volume :language
   :title "Argument outside mathematical domain"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Argument outside mathematical domain" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-102")
   :tests (
    (:id "ALV-TYPE-102-POS" :kind :positive :status :scenario :fixture "(sqrt -4) under real-only contract" :expect :finding)
    (:id "ALV-TYPE-102-NEG" :kind :negative :status :scenario :fixture "(sqrt 4)" :expect :no-finding)
    (:id "ALV-TYPE-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-103" :revision 1 :category :type :volume :language
   :title "Unintended precision loss through numeric conversion"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:precision-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Unintended precision loss through numeric conversion" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-103")
   :tests (
    (:id "ALV-TYPE-103-POS" :kind :positive :status :scenario :fixture "FIX discards required fractional part" :expect :finding)
    (:id "ALV-TYPE-103-NEG" :kind :negative :status :scenario :fixture "conversion with known integral input" :expect :no-finding)
    (:id "ALV-TYPE-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-104" :revision 1 :category :type :volume :language
   :title "Integer division truncates required fractional quantity"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:quantity-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Integer division truncates required fractional quantity" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-104")
   :tests (
    (:id "ALV-TYPE-104-POS" :kind :positive :status :scenario :fixture "integer operands used as fractional scaling factor" :expect :finding)
    (:id "ALV-TYPE-104-NEG" :kind :negative :status :scenario :fixture "one real operand or intentional quotient" :expect :no-finding)
    (:id "ALV-TYPE-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-105" :revision 1 :category :type :volume :language
   :title "Substring bounds violate target or intended slice contract"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Substring bounds violate target or intended slice contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-105")
   :tests (
    (:id "ALV-TYPE-105-POS" :kind :positive :status :scenario :fixture "known start beyond required string range" :expect :finding)
    (:id "ALV-TYPE-105-NEG" :kind :negative :status :scenario :fixture "valid start and length" :expect :no-finding)
    (:id "ALV-TYPE-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-106" :revision 1 :category :type :volume :language
   :title "Required association key absent"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Required association key absent" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-106")
   :tests (
    (:id "ALV-TYPE-106-POS" :kind :positive :status :scenario :fixture "consumer needs missing key in known alist" :expect :finding)
    (:id "ALV-TYPE-106-NEG" :kind :negative :status :scenario :fixture "key present or absence handled" :expect :no-finding)
    (:id "ALV-TYPE-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-107" :revision 1 :category :type :volume :language
   :title "Proper-list consumer receives improper list"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Proper-list consumer receives improper list" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-107")
   :tests (
    (:id "ALV-TYPE-107-POS" :kind :positive :status :scenario :fixture "LENGTH on known dotted pair under proper-list contract" :expect :finding)
    (:id "ALV-TYPE-107-NEG" :kind :negative :status :scenario :fixture "proper list" :expect :no-finding)
    (:id "ALV-TYPE-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-108" :revision 1 :category :type :volume :language
   :title "List has insufficient elements for declared shape"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "List has insufficient elements for declared shape" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-108")
   :tests (
    (:id "ALV-TYPE-108-POS" :kind :positive :status :scenario :fixture "two elements supplied to required triple contract" :expect :finding)
    (:id "ALV-TYPE-108-NEG" :kind :negative :status :scenario :fixture "three elements" :expect :no-finding)
    (:id "ALV-TYPE-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-109" :revision 1 :category :type :volume :language
   :title "DXF group code invalid for entity/operation schema"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :operator-contracts :abstract-values :dxf-schema)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DXF group code invalid for entity/operation schema" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-109")
   :tests (
    (:id "ALV-TYPE-109-POS" :kind :positive :status :scenario :fixture "unsupported code in known creation schema" :expect :finding)
    (:id "ALV-TYPE-109-NEG" :kind :negative :status :scenario :fixture "permitted code" :expect :no-finding)
    (:id "ALV-TYPE-109-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-110" :revision 1 :category :type :volume :language
   :title "DXF group value has wrong type for code"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :operator-contracts :abstract-values :dxf-schema)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DXF group value has wrong type for code" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-110")
   :tests (
    (:id "ALV-TYPE-110-POS" :kind :positive :status :scenario :fixture "numeric value supplied for text-valued code" :expect :finding)
    (:id "ALV-TYPE-110-NEG" :kind :negative :status :scenario :fixture "text value" :expect :no-finding)
    (:id "ALV-TYPE-110-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-111" :revision 1 :category :type :volume :language
   :title "Coordinate frame mismatches consumer contract"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Coordinate frame mismatches consumer contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-111")
   :tests (
    (:id "ALV-TYPE-111-POS" :kind :positive :status :scenario :fixture "OCS point passed to WCS consumer" :expect :finding)
    (:id "ALV-TYPE-111-NEG" :kind :negative :status :scenario :fixture "verified transformation to WCS" :expect :no-finding)
    (:id "ALV-TYPE-111-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-112" :revision 1 :category :type :volume :language
   :title "Identity test used where structural equality required"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Identity test used where structural equality required" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-112")
   :tests (
    (:id "ALV-TYPE-112-POS" :kind :positive :status :scenario :fixture "EQ on independently constructed point lists" :expect :finding)
    (:id "ALV-TYPE-112-NEG" :kind :negative :status :scenario :fixture "structural comparison or identity intended" :expect :no-finding)
    (:id "ALV-TYPE-112-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-113" :revision 1 :category :type :volume :language
   :title "Boolean-only result consumed as domain value"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Boolean-only result consumed as domain value" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-113")
   :tests (
    (:id "ALV-TYPE-113-POS" :kind :positive :status :scenario :fixture "numeric addition consumes OR as fallback number" :expect :finding)
    (:id "ALV-TYPE-113-NEG" :kind :negative :status :scenario :fixture "IF returns actual numeric fallback" :expect :no-finding)
    (:id "ALV-TYPE-113-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-114" :revision 1 :category :type :volume :language
   :title "Input keyword alternative reaches numeric/point consumer"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Input keyword alternative reaches numeric/point consumer" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-114")
   :tests (
    (:id "ALV-TYPE-114-POS" :kind :positive :status :scenario :fixture "keyword-enabled point input passed directly to geometry operation" :expect :finding)
    (:id "ALV-TYPE-114-NEG" :kind :negative :status :scenario :fixture "branch discriminates string alternative" :expect :no-finding)
    (:id "ALV-TYPE-114-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-115" :revision 1 :category :type :volume :language
   :title "Sort may discard occurrences required by multiplicity contract"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:multiplicity-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Sort may discard occurrences required by multiplicity contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-115")
   :tests (
    (:id "ALV-TYPE-115-POS" :kind :positive :status :scenario :fixture "VL-SORT applied to sample series requiring all observations" :expect :finding)
    (:id "ALV-TYPE-115-NEG" :kind :negative :status :scenario :fixture "index-based ordering or intentional deduplication" :expect :no-finding)
    (:id "ALV-TYPE-115-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-116" :revision 1 :category :type :volume :language
   :title "Comparator violates required ordering contract"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Comparator violates required ordering contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-116")
   :tests (
    (:id "ALV-TYPE-116-POS" :kind :positive :status :scenario :fixture "comparator returns true for equal operands where strict relation required" :expect :finding)
    (:id "ALV-TYPE-116-NEG" :kind :negative :status :scenario :fixture "strict comparator with verified contract" :expect :no-finding)
    (:id "ALV-TYPE-116-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-117" :revision 1 :category :type :volume :language
   :title "String pattern invalid under target wildcard grammar"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :operator-contracts :abstract-values)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "String pattern invalid under target wildcard grammar" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-117")
   :tests (
    (:id "ALV-TYPE-117-POS" :kind :positive :status :scenario :fixture "contract-rejected pattern passed to WCMATCH" :expect :finding)
    (:id "ALV-TYPE-117-NEG" :kind :negative :status :scenario :fixture "contract-accepted pattern" :expect :no-finding)
    (:id "ALV-TYPE-117-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-118" :revision 1 :category :type :volume :language
   :title "Required real quantity underflows target representable magnitude"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Required real quantity underflows target representable magnitude" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-118")
   :tests (
    (:id "ALV-TYPE-118-POS" :kind :positive :status :scenario :fixture "verified nonzero quantity rounds to zero outside declared precision" :expect :finding)
    (:id "ALV-TYPE-118-NEG" :kind :negative :status :scenario :fixture "quantity representable within required tolerance" :expect :no-finding)
    (:id "ALV-TYPE-118-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CALL-107" :revision 1 :category :call :volume :language
   :title "Known callable list definition becomes statically unresolved before invocation"
   :class :f :scope :invocation :requires (:source-spans :code-flow :bindings :call-graph :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness" "assurance") :waiver :policy
   :parameters ()
   :message "Known callable list definition becomes statically unresolved before invocation" :anchor "Invocation of known callable; related definition and last unresolved transformation"
   :references ("AutoLISP Spec / Special Form Entry: DEFUN-Q" "AutoLISP Spec / Function Entry: DEFUN-Q-LIST-REF" "AutoLISP Spec / Function Entry: DEFUN-Q-LIST-SET")
   :tests (
    (:id "ALV-CALL-107-POS" :kind :positive :status :scenario :fixture "Known DEFUN-Q list definition is replaced or extended using unknown runtime body before call; report incomplete body analysis" :expect :finding)
    (:id "ALV-CALL-107-NEG" :kind :negative :status :scenario :fixture "Known quoted list function or DEFUN-Q list definition updated by finite statically resolved APPEND; analyze reconstructed body at invocation with actual dynamic bindings" :expect :no-finding)
    (:id "ALV-CALL-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Target callable-list semantics or invocation reachability unavailable; report inconclusive coverage, not a definite invalid callable" :expect :inconclusive)
   ))
))
