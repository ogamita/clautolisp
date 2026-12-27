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
  (:id "ALV-DIA-102" :revision 2 :category :dia :volume :language
   :title "Argument alternative unavailable in target version"
   :class :c :scope :invocation :requires (:source-spans :ast :target :availability)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Argument alternative unavailable in target version" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-102" "AutoLISP Spec 0.14.87 / Function Entry: OPEN" "AutoLISP Spec 0.14.87 / Function Entry: MENUCMD")
   :tests (
    (:id "ALV-DIA-102-POS" :kind :positive :status :scenario :fixture "OPEN third encoding argument on AutoCAD 2022 LISPSYS 0; MENUCMD DIESEL area on target with verified only P0/P1-P16 contract" :expect :finding)
    (:id "ALV-DIA-102-NEG" :kind :negative :status :scenario :fixture "same call on compatible target/version/engine mode or supported menu area" :expect :no-finding)
    (:id "ALV-DIA-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DIA-103" :revision 2 :category :dia :volume :language
   :title "Syntax extension not supported on target"
   :class :c :scope :invocation :requires (:source-spans :ast :target :availability)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Syntax extension not supported on target" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DIA-103" "AutoLISP Spec 0.14.87 / Special Form Entry: DEFUN" "AutoLISP Spec 0.14.87 / Special Form Entry: LAMBDA" "AutoLISP Spec / BricsCAD V26 Undocumented Common-Lisp Extensions sections 3.2-3.5")
   :tests (
    (:id "ALV-DIA-103-POS" :kind :positive :status :scenario :fixture "AutoCAD target reaches BricsCAD-only LET or &rest; BricsCAD V26 reaches LET* or uses a bare & as rest separator; no project implementation provides these constructs" :expect :finding)
    (:id "ALV-DIA-103-NEG" :kind :negative :status :scenario :fixture "BricsCAD V26 measured LET and &rest are admitted by target policy; portable slash-local parameter list works on both; guarded unavailable construct unreachable" :expect :no-finding)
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
  (:id "ALV-BIND-001" :revision 2 :category :bind :volume :language
   :title "Read violates explicit project binding declaration obligation"
   :class :f :scope :binding :requires (:code-flow :source-spans :cfg :abstract-values :bindings :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:binding-declaration-contract :type :contract-ref :default :required :unit :none :description "Explicit project obligation to declare or supply bindings; ordinary absent reads yield NIL and are not language violations"))
   :message "Read violates explicit project binding declaration obligation" :anchor "Offending reference and project obligation; relate dynamic or namespace supplier evidence"
   :references ("catalogue@c0be72cd:ALV-BIND-001")
   :tests (
    (:id "ALV-BIND-001-POS" :kind :positive :status :scenario :fixture "Explicit selected project policy requires declared supplier; closed project read has no permitted supplier" :expect :finding)
    (:id "ALV-BIND-001-NEG" :kind :negative :status :scenario :fixture "Declared supplier or intentional absent/NIL read permitted by policy; without selected obligation (if feature-flag ...) is valid even if never assigned" :expect :no-finding)
    (:id "ALV-BIND-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Selected declaration obligation, but unknown caller or namespace may supply the name; no confirmed violation" :expect :inconclusive)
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
  (:id "ALV-CALL-002" :revision 2 :category :call :volume :language
   :title "Resolved ordinary call argument count incompatible with signature"
   :class :s :scope :invocation :requires (:source-spans :ast :grammar-contracts :bindings :operator-contracts)
   :applicability (:source-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Resolved ordinary call argument count incompatible with signature" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CALL-002" "AutoLISP Spec 0.14.87 / Function Entry: TERPRI")
   :tests (
    (:id "ALV-CALL-002-POS" :kind :positive :status :scenario :fixture "(sqrt 2 3); measured BricsCAD V26 macOS (terpri stream) when builtin resolved and target does not accept extension" :expect :finding)
    (:id "ALV-CALL-002-NEG" :kind :negative :status :scenario :fixture "(sqrt 2); (terpri) or newline written through PRINC with verified live stream" :expect :no-finding)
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
  (:id "ALV-CALL-007" :revision 3 :category :call :volume :language
   :title "Executable value at EVAL or equivalent sink cannot be resolved statically"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :bindings :operator-contracts :call-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness" "assurance") :waiver :policy
   :parameters ()
   :message "Executable value at EVAL or equivalent sink cannot be resolved statically" :anchor "Offending token, form or invocation"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: TEXTEVAL" "AutoLISP Spec 0.14.87 / Function Entry: ACET-SS-SORT" "catalogue@c0be72cd:ALV-CALL-007" "AutoLISP Spec / Function Entry: EVAL")
   :tests (
    (:id "ALV-CALL-007-POS" :kind :positive :status :scenario :fixture "EVAL receives list assembled using runtime-dependent unknown operators or forms; warn about incomplete code coverage; also a verified TEXTEVAL-enabled text prompt receives a runtime-assembled expression string whose executable forms cannot be bounded" :expect :finding)
    (:id "ALV-CALL-007-NEG" :kind :negative :status :scenario :fixture "EVAL receives a finite set of forms reconstructed through QUOTE, LIST, CONS, APPEND or SUBST; analyze all as code with provenance; for a verified TEXTEVAL prompt parse finite known strings using the target reader without evaluating them" :expect :no-finding)
    (:id "ALV-CALL-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Unknown TEXTEVAL mode or target text interpretation, unknown target semantics or unresolved executable sink itself; report coverage uncertainty without claiming an EVAL-body violation." :expect :inconclusive)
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
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-DTOR" "AutoLISP Spec 0.14.87 / Function Entry: ACET-RTOD" "AutoLISP Spec 0.14.87 / Function Entry: SLEEP" "catalogue@c0be72cd:ALV-TYPE-006")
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
  (:id "ALV-TYPE-113" :revision 2 :category :type :volume :language
   :title "Boolean-only result consumed as domain value"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Boolean-only result consumed as domain value" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-TYPE-113" "AutoLISP Spec 0.14.87 / Special Form Entry: AND" "AutoLISP Spec 0.14.87 / Special Form Entry: OR")
   :tests (
    (:id "ALV-TYPE-113-POS" :kind :positive :status :scenario :fixture "numeric addition consumes OR as fallback number; (setq x (or x 5)) required to preserve numeric x, or (setq r (and ok (compute))) required to keep compute value" :expect :finding)
    (:id "ALV-TYPE-113-NEG" :kind :negative :status :scenario :fixture "(if x x 5) or explicit conditional computing actual value; AND/OR pure Boolean use" :expect :no-finding)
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
  (:id "ALV-DIA-107" :revision 1 :category :dia :volume :language
   :title "Tolerance boundary yields different equality on AutoCAD and BricsCAD"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Tolerance boundary yields different equality on AutoCAD and BricsCAD" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: EQUAL")
   :tests (
    (:id "ALV-DIA-107-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25 Windows required; (if (equal 1.0 1.5 0.5) (accept) (reject)); exactly the boundary changes control flow" :expect :finding)
    (:id "ALV-DIA-107-NEG" :kind :negative :status :scenario :fixture "Same targets, explicitly compare absolute difference with <= 0.5 consistently; or (equal 1.0 1.25 0.5) away from boundary" :expect :no-finding)
    (:id "ALV-DIA-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-108" :revision 1 :category :dia :volume :language
   :title "Result of bodyless FOREACH differs between required targets"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Result of bodyless FOREACH differs between required targets" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Special Form Entry: FOREACH")
   :tests (
    (:id "ALV-DIA-108-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25/V26; (if (foreach e '(1 2)) (accept) (reject)) observes nil versus list" :expect :finding)
    (:id "ALV-DIA-108-NEG" :kind :negative :status :scenario :fixture "Use (foreach e '(1 2) e) or discard the result of bodyless iteration" :expect :no-finding)
    (:id "ALV-DIA-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-109" :revision 1 :category :dia :volume :language
   :title "Callable representation is not accepted by all required evaluation sinks"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :bindings)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Callable representation is not accepted by all required evaluation sinks" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Special Form Entry: FUNCTION" "AutoLISP Spec 0.14.87 / Function Entry: APPLY" "AutoLISP Spec 0.14.87 / Function Entry: EVAL")
   :tests (
    (:id "ALV-DIA-109-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 LISPSYS 0 and BricsCAD V25.2; (setq f (lambda (x) (1+ x))) then (apply f '(2)); raw function value differs in APPLY" :expect :finding)
    (:id "ALV-DIA-109-NEG" :kind :negative :status :scenario :fixture "Use (apply '(lambda (x) (1+ x)) '(2)) with both measured targets; do not treat direct call, APPLY and EVAL as interchangeable" :expect :no-finding)
    (:id "ALV-DIA-109-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-110" :revision 1 :category :dia :volume :language
   :title "Integer base and negative integer exponent yield divergent results"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Integer base and negative integer exponent yield divergent results" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: EXPT")
   :tests (
    (:id "ALV-DIA-110-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 versus BricsCAD V25.2/V27.1 Windows; (setq ratio (expt 2 -1)) with result used in geometry" :expect :finding)
    (:id "ALV-DIA-110-NEG" :kind :negative :status :scenario :fixture "Use (/ 1.0 2.0) or (expt 2.0 -1.0) if target real-number contract established" :expect :no-finding)
    (:id "ALV-DIA-110-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-111" :revision 1 :category :dia :volume :language
   :title "Zero to negative exponent has divergent exceptional behavior"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Zero to negative exponent has divergent exceptional behavior" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: EXPT")
   :tests (
    (:id "ALV-DIA-111-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25/V26 measured; (expt 0 -1) used as a finite result; error versus infinity" :expect :finding)
    (:id "ALV-DIA-111-NEG" :kind :negative :status :scenario :fixture "Explicitly handle zero base and negative exponent before EXPT; (expt 2 -1.0) under verified real contract" :expect :no-finding)
    (:id "ALV-DIA-111-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-112" :revision 1 :category :dia :volume :language
   :title "Legacy character engine loses or changes code point across targets"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Legacy character engine loses or changes code point across targets" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: CHR" "AutoLISP Spec 0.14.87 / Function Entry: ASCII" "AutoLISP Spec 0.14.87 / Function Entry: VL-STRING->LIST")
   :tests (
    (:id "ALV-DIA-112-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 LISPSYS 0 and BricsCAD V25 Windows/V26 macOS; (= (ascii (chr 8364)) 8364) relies on Unicode round trip" :expect :finding)
    (:id "ALV-DIA-112-NEG" :kind :negative :status :scenario :fixture "Use ASCII code 65 with same engines or require measured Unicode engine and guard supported repertoire" :expect :no-finding)
    (:id "ALV-DIA-112-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-113" :revision 1 :category :dia :volume :language
   :title "Duplicate source characters in translation table have different precedence"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Duplicate source characters in translation table have different precedence" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-STRING-TRANSLATE")
   :tests (
    (:id "ALV-DIA-113-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25.2/V27.1; result of (vl-string-translate \"aa\" \"xy\" \"abc\") used as identifier" :expect :finding)
    (:id "ALV-DIA-113-NEG" :kind :negative :status :scenario :fixture "Deduplicate mapping: (vl-string-translate \"a\" \"x\" \"abc\") under same targets" :expect :no-finding)
    (:id "ALV-DIA-113-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-114" :revision 1 :category :dia :volume :language
   :title "Directory enumeration treated as a guaranteed order across products"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :def-use :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Directory enumeration treated as a guaranteed order across products" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-DIRECTORY-FILES")
   :tests (
    (:id "ALV-DIA-114-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25/V26; (nth 2 (vl-directory-files dir nil)) assumed to select first sorted project file" :expect :finding)
    (:id "ALV-DIA-114-NEG" :kind :negative :status :scenario :fixture "Filter dot entries and directories, sort using explicit deterministic comparison before selecting" :expect :no-finding)
    (:id "ALV-DIA-114-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-115" :revision 1 :category :dia :volume :language
   :title "Layout enumeration order assumed to be tab or creation order"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :def-use :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Layout enumeration order assumed to be tab or creation order" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: LAYOUTLIST")
   :tests (
    (:id "ALV-DIA-115-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25/V26; (car (layoutlist)) assumed oldest paper layout in known multi-layout drawing" :expect :finding)
    (:id "ALV-DIA-115-NEG" :kind :negative :status :scenario :fixture "Select by explicit layout name or separately proven tab-order contract" :expect :no-finding)
    (:id "ALV-DIA-115-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-116" :revision 1 :category :dia :volume :language
   :title "Explicit NIL output stream accepted on some targets but rejected on others"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Explicit NIL output stream accepted on some targets but rejected on others" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: PRINC" "AutoLISP Spec 0.14.87 / Function Entry: PRIN1" "AutoLISP Spec 0.14.87 / Function Entry: PRINT")
   :tests (
    (:id "ALV-DIA-116-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 LISPSYS 0 and BricsCAD V26 macOS; (princ \"hello\" nil) as console output" :expect :finding)
    (:id "ALV-DIA-116-NEG" :kind :negative :status :scenario :fixture "Omit optional file argument: (princ \"hello\"), or use valid live output descriptor" :expect :no-finding)
    (:id "ALV-DIA-116-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-117" :revision 1 :category :dia :volume :language
   :title "Command control prefixes passed to GETCNAME without target normalization"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Command control prefixes passed to GETCNAME without target normalization" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: GETCNAME")
   :tests (
    (:id "ALV-DIA-117-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25 French Windows; (getcname \"_.LINE\") needed to return non-nil" :expect :finding)
    (:id "ALV-DIA-117-NEG" :kind :negative :status :scenario :fixture "Use (getcname \"_LINE\") in same locale; preserve hyphen for command-line variant" :expect :no-finding)
    (:id "ALV-DIA-117-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-119" :revision 1 :category :dia :volume :language
   :title "Fractional value used for integral system variable with divergent coercion"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Fractional value used for integral system variable with divergent coercion" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SETVAR")
   :tests (
    (:id "ALV-DIA-119-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 versus BricsCAD V25/V26; (setvar \"CMDECHO\" 0.7) rejected or stored as 0" :expect :finding)
    (:id "ALV-DIA-119-NEG" :kind :negative :status :scenario :fixture "Validate and supply (setvar \"CMDECHO\" 0) after establishing intended integer value" :expect :no-finding)
    (:id "ALV-DIA-119-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-120" :revision 1 :category :dia :volume :language
   :title "System-variable rejection inferred from product-specific ERRNO"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "System-variable rejection inferred from product-specific ERRNO" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SETVAR")
   :tests (
    (:id "ALV-DIA-120-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25/V26; caught invalid CMDECHO assignment classified only by ERRNO 22" :expect :finding)
    (:id "ALV-DIA-120-NEG" :kind :negative :status :scenario :fixture "Classify caught failure using error object and verify value, not one vendor ERRNO" :expect :no-finding)
    (:id "ALV-DIA-120-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-121" :revision 1 :category :dia :volume :language
   :title "Selection assumed to update LASTPOINT identically"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Selection assumed to update LASTPOINT identically" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ENTSEL")
   :tests (
    (:id "ALV-DIA-121-POS" :kind :positive :status :scenario :fixture "Both measured GUI products; (entsel) followed by (getvar \"LASTPOINT\") assumed current pick coordinates" :expect :finding)
    (:id "ALV-DIA-121-NEG" :kind :negative :status :scenario :fixture "Use (cadr hit) after non-nil ENTSEL result; no ambient LASTPOINT dependency" :expect :no-finding)
    (:id "ALV-DIA-121-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-122" :revision 1 :category :dia :volume :language
   :title "Selection ordering used to infer newest entity across spaces and products"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Selection ordering used to infer newest entity across spaces and products" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SSGET")
   :tests (
    (:id "ALV-DIA-122-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25.2/V27.1; (ssname (ssget \"_X\") 0) treated as newest across model and paper space" :expect :finding)
    (:id "ALV-DIA-122-NEG" :kind :negative :status :scenario :fixture "Track entity identity at creation or use explicit verified ordering independent of SSGET sequence" :expect :no-finding)
    (:id "ALV-DIA-122-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-123" :revision 1 :category :dia :volume :language
   :title "Angle wraparound assumed to be same at zero direction"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Angle wraparound assumed to be same at zero direction" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-ANGLE-FORMAT" "AutoLISP Spec 0.14.87 / Function Entry: GETANGLE" "AutoLISP Spec 0.14.87 / Function Entry: GETORIENT")
   :tests (
    (:id "ALV-DIA-123-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD measured; ANGDIR=1, typed 0, branch compares raw GETANGLE result to 0; 2*pi differs" :expect :finding)
    (:id "ALV-DIA-123-NEG" :kind :negative :status :scenario :fixture "Normalize angles modulo full turn before comparing; handle nil" :expect :no-finding)
    (:id "ALV-DIA-123-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-124" :revision 1 :category :dia :volume :language
   :title "Compilation artifact assumed to have same format across products"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :project-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Compilation artifact assumed to have same format across products" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLISP-COMPILE")
   :tests (
    (:id "ALV-DIA-124-POS" :kind :positive :status :scenario :fixture "AutoCAD 2026 and BricsCAD V26 required; VLISP-COMPILE then unconditionally load a .fas filename" :expect :finding)
    (:id "ALV-DIA-124-NEG" :kind :negative :status :scenario :fixture "Select .fas/.des using verified target build contract, check success before load" :expect :no-finding)
    (:id "ALV-DIA-124-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-125" :revision 1 :category :dia :volume :language
   :title "Imperial input assumed accepted under all required host unit settings"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Imperial input assumed accepted under all required host unit settings" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: GETREAL" "AutoLISP Spec 0.14.87 / Function Entry: GETDIST" "AutoLISP Spec 0.14.87 / Function Entry: GETPOINT")
   :tests (
    (:id "ALV-DIA-125-POS" :kind :positive :status :scenario :fixture "Both measured families, numeric input contract requires feet/inches while GETREAL used; BricsCAD accepts, AutoCAD refuses" :expect :finding)
    (:id "ALV-DIA-125-NEG" :kind :negative :status :scenario :fixture "Use explicit validated unit parser, or select documented supported GETDIST/LUNITS combination by target" :expect :no-finding)
    (:id "ALV-DIA-125-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-127" :revision 1 :category :dia :volume :language
   :title "Annotation scale enumeration assumed to have stable order"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Annotation scale enumeration assumed to have stable order" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-ANNOTATIVE-GETSCALES")
   :tests (
    (:id "ALV-DIA-127-POS" :kind :positive :status :scenario :fixture "BricsCAD V25 and V27, choose scale with car assuming identical enumeration order" :expect :finding)
    (:id "ALV-DIA-127-NEG" :kind :negative :status :scenario :fixture "Find scale by name rather than by index or normalize order explicitly" :expect :no-finding)
    (:id "ALV-DIA-127-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-128" :revision 1 :category :dia :volume :language
   :title "Runtime READ depends on divergent tokenization of a known string"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :reader-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Runtime READ depends on divergent tokenization of a known string" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: READ")
   :tests (
    (:id "ALV-DIA-128-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25/V26, (read \"a.b\") consumed as canonical symbol; different parsed symbol" :expect :finding)
    (:id "ALV-DIA-128-NEG" :kind :negative :status :scenario :fixture "Use an unambiguous portable spelling or approved explicit parser; (read \"ab\") on same targets" :expect :no-finding)
    (:id "ALV-DIA-128-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-119" :revision 1 :category :type :volume :language
   :title "READ first form mistaken for validation of entire input"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :reader-contracts :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "READ first form mistaken for validation of entire input" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: READ")
   :tests (
    (:id "ALV-TYPE-119-POS" :kind :positive :status :scenario :fixture "Complete-form data schema; (read \"1 2\") result accepted as validation of a single integer token" :expect :finding)
    (:id "ALV-TYPE-119-NEG" :kind :negative :status :scenario :fixture "Use approved parser or check full lexical consumption; fixed literal \"1\" under verified grammar" :expect :no-finding)
    (:id "ALV-TYPE-119-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-120" :revision 1 :category :type :volume :language
   :title "Numeric conversion of valid prefix with trailing junk used as full-field validation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Numeric conversion of valid prefix with trailing junk used as full-field validation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ATOI" "AutoLISP Spec 0.14.87 / Function Entry: ATOF")
   :tests (
    (:id "ALV-TYPE-120-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS measured; (atoi \"17x\") treated as validated integer field or (atof \"3,5\") treated as full decimal" :expect :finding)
    (:id "ALV-TYPE-120-NEG" :kind :negative :status :scenario :fixture "Validate complete numeric field before conversion; (atoi \"17\") after whole-field grammar check" :expect :no-finding)
    (:id "ALV-TYPE-120-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-121" :revision 1 :category :type :volume :language
   :title "Numeric conversion zero treated as proof of valid input"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Numeric conversion zero treated as proof of valid input" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ATOI" "AutoLISP Spec 0.14.87 / Function Entry: ATOF")
   :tests (
    (:id "ALV-TYPE-121-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS measured; (atoi \"x\") yields 0 and accepted as valid zero" :expect :finding)
    (:id "ALV-TYPE-121-NEG" :kind :negative :status :scenario :fixture "Distinguish invalid text with full grammar check before conversion, accept \"0\" explicitly" :expect :no-finding)
    (:id "ALV-TYPE-121-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-122" :revision 1 :category :type :volume :language
   :title "Single substring substitution used where all occurrences must be replaced"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Single substring substitution used where all occurrences must be replaced" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-STRING-SUBST")
   :tests (
    (:id "ALV-TYPE-122-POS" :kind :positive :status :scenario :fixture "Contract requires removing all occurrences; (vl-string-subst \"_\" \"/\" \"a/b/c\") leaves one slash" :expect :finding)
    (:id "ALV-TYPE-122-NEG" :kind :negative :status :scenario :fixture "Repeat replacement with advancing index/termination guard or use verified replace-all routine" :expect :no-finding)
    (:id "ALV-TYPE-122-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-123" :revision 1 :category :type :volume :language
   :title "Wildcard approximate length limit violates complete validation requirement"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Wildcard approximate length limit violates complete validation requirement" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: WCMATCH")
   :tests (
    (:id "ALV-TYPE-123-POS" :kind :positive :status :scenario :fixture "Under target documented approximate 500-character comparison, validate long external filename using WCMATCH as whole-string proof" :expect :finding)
    (:id "ALV-TYPE-123-NEG" :kind :negative :status :scenario :fixture "Reject inputs beyond a verified safe bound or use exact full-input parser" :expect :no-finding)
    (:id "ALV-TYPE-123-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-124" :revision 1 :category :type :volume :language
   :title "Zero-based search position passed directly to one-based SUBSTR"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Zero-based search position passed directly to one-based SUBSTR" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-STRING-SEARCH" "AutoLISP Spec 0.14.87 / Function Entry: SUBSTR")
   :tests (
    (:id "ALV-TYPE-124-POS" :kind :positive :status :scenario :fixture "After successful match at index 0, (substr s (vl-string-search \"X\" s) 1) treats result as 1-based" :expect :finding)
    (:id "ALV-TYPE-124-NEG" :kind :negative :status :scenario :fixture "Guard nil and add 1 to matched index before SUBSTR" :expect :no-finding)
    (:id "ALV-TYPE-124-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-125" :revision 1 :category :type :volume :language
   :title "Lockstep list traversal silently omits excess elements under completeness contract"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Lockstep list traversal silently omits excess elements under completeness contract" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-EVERY" "AutoLISP Spec 0.14.87 / Function Entry: VL-SOME")
   :tests (
    (:id "ALV-TYPE-125-POS" :kind :positive :status :scenario :fixture "Pairwise full-coverage contract; (vl-every '= '(1 2) '(1)) accepted as list equality" :expect :finding)
    (:id "ALV-TYPE-125-NEG" :kind :negative :status :scenario :fixture "Check equal lengths or use verified complete structural comparison before lockstep" :expect :no-finding)
    (:id "ALV-TYPE-125-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-126" :revision 1 :category :type :volume :language
   :title "GRREAD proper event list mistaken for dotted pair"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "GRREAD proper event list mistaken for dotted pair" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: GRREAD")
   :tests (
    (:id "ALV-TYPE-126-POS" :kind :positive :status :scenario :fixture "Keyboard event (2 102); (= (cdr ev) 102) or numeric consumer of CDR" :expect :finding)
    (:id "ALV-TYPE-126-NEG" :kind :negative :status :scenario :fixture "Check event type and use (cadr ev)" :expect :no-finding)
    (:id "ALV-TYPE-126-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-127" :revision 1 :category :type :volume :language
   :title "Default real printing loses precision required for serialization"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Default real printing loses precision required for serialization" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: PRIN1" "AutoLISP Spec 0.14.87 / Function Entry: VL-PRIN1-TO-STRING")
   :tests (
    (:id "ALV-TYPE-127-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 measured six significant digits; (read (vl-prin1-to-string 12345678.0)) required to round trip exactly" :expect :finding)
    (:id "ALV-TYPE-127-NEG" :kind :negative :status :scenario :fixture "Use verified lossless serialization or restrict input to exactly representable round-trip values" :expect :no-finding)
    (:id "ALV-TYPE-127-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-128" :revision 1 :category :type :volume :language
   :title "Character-set trimming used as exact prefix or suffix removal"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Character-set trimming used as exact prefix or suffix removal" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-STRING-TRIM" "AutoLISP Spec 0.14.87 / Function Entry: VL-STRING-LEFT-TRIM" "AutoLISP Spec 0.14.87 / Function Entry: VL-STRING-RIGHT-TRIM")
   :tests (
    (:id "ALV-TYPE-128-POS" :kind :positive :status :scenario :fixture "Required remove exact prefix \"ab\"; (vl-string-left-trim \"ab\" \"baaX\") removes nonprefix characters" :expect :finding)
    (:id "ALV-TYPE-128-NEG" :kind :negative :status :scenario :fixture "Test exact prefix then slice by its length" :expect :no-finding)
    (:id "ALV-TYPE-128-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-129" :revision 1 :category :type :volume :language
   :title "Incomplete translation map leaves characters required to be translated"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Incomplete translation map leaves characters required to be translated" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-STRING-TRANSLATE")
   :tests (
    (:id "ALV-TYPE-129-POS" :kind :positive :status :scenario :fixture "Measured both targets; (vl-string-translate \"ab\" \"x\" \"aabb\") leaves b when contract requires mapping both" :expect :finding)
    (:id "ALV-TYPE-129-NEG" :kind :negative :status :scenario :fixture "Supply equal-length source/destination mapping and verify requested character mapping" :expect :no-finding)
    (:id "ALV-TYPE-129-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-129" :revision 1 :category :dia :volume :language
   :title "Zero to zero exponent has divergent exceptional behavior"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Zero to zero exponent has divergent exceptional behavior" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: EXPT")
   :tests (
    (:id "ALV-DIA-129-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25.2/V27.1 measured; (expt 0 0) used as a finite normal value; error versus 1" :expect :finding)
    (:id "ALV-DIA-129-NEG" :kind :negative :status :scenario :fixture "Explicitly handle zero base and zero exponent before EXPT" :expect :no-finding)
    (:id "ALV-DIA-129-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-BIND-112" :revision 1 :category :bind :volume :language
   :title "BricsCAD undocumented SETF used as an actual assignment"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :bindings :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BricsCAD undocumented SETF used as an actual assignment" :anchor "Offending form and reaching value"
   :references ("AutoLISP Spec / BricsCAD V26 Undocumented Common-Lisp Extensions section 3.1")
   :tests (
    (:id "ALV-BIND-112-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS measured vendor builtin SETF, no user redefinition; (setq x nil) (setf x 42) then read x expecting 42; the operation did not assign" :expect :finding)
    (:id "ALV-BIND-112-NEG" :kind :negative :status :scenario :fixture "Same target: (setq x 42) then read x, or use proven project function with a different contract" :expect :no-finding)
    (:id "ALV-BIND-112-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove builtin identity, measured target or explicit intended reaching-value fact; no confirmed diagnostic." :expect :inconclusive)
   ))
  (:id "ALV-BIND-113" :revision 1 :category :bind :volume :language
   :title "BricsCAD parallel LET initializer reads outer binding despite explicit sequential intent"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :bindings :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BricsCAD parallel LET initializer reads outer binding despite explicit sequential intent" :anchor "Offending form and reaching value"
   :references ("AutoLISP Spec / BricsCAD V26 Undocumented Common-Lisp Extensions section 3.2")
   :tests (
    (:id "ALV-BIND-113-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS measured vendor LET; (setq x 10) (let ((x 1) (y x)) y), explicit contract y must be 1; initializer reads outer x=10" :expect :finding)
    (:id "ALV-BIND-113-NEG" :kind :negative :status :scenario :fixture "Nested LETs with outer binding x=1 enclosing initializer of y, or parallel LET with independent initializers" :expect :no-finding)
    (:id "ALV-BIND-113-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove builtin identity, measured target or explicit intended reaching-value fact; no confirmed diagnostic." :expect :inconclusive)
   ))
  (:id "ALV-BIND-114" :revision 1 :category :bind :volume :language
   :title "BOUNDP mistaken for distinction between unbound and bound to NIL"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :bindings :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BOUNDP mistaken for distinction between unbound and bound to NIL" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: BOUNDP")
   :tests (
    (:id "ALV-BIND-114-POS" :kind :positive :status :scenario :fixture "Explicit initialization contract permits NIL; (setq x nil) then (boundp 'x) used to distinguish initialized from never assigned" :expect :finding)
    (:id "ALV-BIND-114-NEG" :kind :negative :status :scenario :fixture "Use a separate initialization flag or distinct sentinel, or use BOUNDP solely to test non-NIL" :expect :no-finding)
    (:id "ALV-BIND-114-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-BIND-115" :revision 1 :category :bind :volume :language
   :title "Symbol-table observation modified by BOUNDP on unknown name"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :bindings :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Symbol-table observation modified by BOUNDP on unknown name" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: BOUNDP" "AutoLISP Spec 0.14.87 / Function Entry: ATOMS-FAMILY")
   :tests (
    (:id "ALV-BIND-115-POS" :kind :positive :status :scenario :fixture "Under verified symbol-creation behavior, snapshot of ATOMS-FAMILY assumed unchanged after (boundp 'fresh-name) with previously absent name" :expect :finding)
    (:id "ALV-BIND-115-NEG" :kind :negative :status :scenario :fixture "Avoid the mutating observation or explicitly account for the introduced symbol" :expect :no-finding)
    (:id "ALV-BIND-115-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-BIND-116" :revision 1 :category :bind :volume :language
   :title "ATOMS-FAMILY filtered result mistaken for boolean presence test"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ATOMS-FAMILY filtered result mistaken for boolean presence test" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ATOMS-FAMILY")
   :tests (
    (:id "ALV-BIND-116-POS" :kind :positive :status :scenario :fixture "Known absent name and (if (atoms-family 1 '(\"ALV-MISSING\")) (use-provider)); result (nil) is truthy" :expect :finding)
    (:id "ALV-BIND-116-NEG" :kind :negative :status :scenario :fixture "Test the corresponding returned element, not the nonempty list" :expect :no-finding)
    (:id "ALV-BIND-116-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-130" :revision 1 :category :dia :volume :language
   :title "FUNCTION reaches unresolved name before its definition on eager-resolution target"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :bindings :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "FUNCTION reaches unresolved name before its definition on eager-resolution target" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Special Form Entry: FUNCTION")
   :tests (
    (:id "ALV-DIA-130-POS" :kind :positive :status :scenario :fixture "Required AutoCAD and BricsCAD measured target contracts; (setq f (function later)) before (defun later (x) x), then (apply f '(1))" :expect :finding)
    (:id "ALV-DIA-130-NEG" :kind :negative :status :scenario :fixture "Define provider before FUNCTION is evaluated" :expect :no-finding)
    (:id "ALV-DIA-130-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CALL-108" :revision 1 :category :call :volume :language
   :title "DEFUN-Q-LIST-REF assumed to reflect ordinary DEFUN body"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :bindings :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DEFUN-Q-LIST-REF assumed to reflect ordinary DEFUN body" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: DEFUN-Q-LIST-REF" "AutoLISP Spec 0.14.87 / Special Form Entry: DEFUN" "AutoLISP Spec 0.14.87 / Special Form Entry: DEFUN-Q")
   :tests (
    (:id "ALV-CALL-108-POS" :kind :positive :status :scenario :fixture "Known ordinary (defun f (x) x); use (defun-q-list-ref 'f) as non-NIL editable body" :expect :finding)
    (:id "ALV-CALL-108-NEG" :kind :negative :status :scenario :fixture "Use known list-defined DEFUN-Q or discriminate NIL before list operations" :expect :no-finding)
    (:id "ALV-CALL-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-130" :revision 1 :category :type :volume :language
   :title "Adjacent inequality mistaken for pairwise distinctness"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Adjacent inequality mistaken for pairwise distinctness" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: /=")
   :tests (
    (:id "ALV-TYPE-130-POS" :kind :positive :status :scenario :fixture "Contract requires all three values distinct; (/= 1 2 1) returns T" :expect :finding)
    (:id "ALV-TYPE-130-NEG" :kind :negative :status :scenario :fixture "Explicitly compare every pair or implement verified distinctness; adjacent inequality intentional is not a finding" :expect :no-finding)
    (:id "ALV-TYPE-130-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-131" :revision 1 :category :type :volume :language
   :title "Ordering comparison mistaken for numeric type validation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Ordering comparison mistaken for numeric type validation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: <" "AutoLISP Spec 0.14.87 / Function Entry: <=" "AutoLISP Spec 0.14.87 / Function Entry: >" "AutoLISP Spec 0.14.87 / Function Entry: >=")
   :tests (
    (:id "ALV-TYPE-131-POS" :kind :positive :status :scenario :fixture "Contract requires number; (< x 10) used as sole numeric guard, x can be NIL under documented NIL ordering" :expect :finding)
    (:id "ALV-TYPE-131-NEG" :kind :negative :status :scenario :fixture "Guard (numberp x) before ordering comparison" :expect :no-finding)
    (:id "ALV-TYPE-131-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-132" :revision 1 :category :type :volume :language
   :title "TYPE LIST guard incorrectly excludes allowed empty list"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "TYPE LIST guard incorrectly excludes allowed empty list" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: TYPE" "AutoLISP Spec 0.14.87 / Function Entry: LISTP")
   :tests (
    (:id "ALV-TYPE-132-POS" :kind :positive :status :scenario :fixture "Contract accepts empty list; (eq (type xs) 'LIST) rejects NIL on feasible path" :expect :finding)
    (:id "ALV-TYPE-132-NEG" :kind :negative :status :scenario :fixture "Use LISTP for list-or-NIL; test properness separately if required" :expect :no-finding)
    (:id "ALV-TYPE-132-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-131" :revision 1 :category :dia :volume :language
   :title "Real NTH index relies on target-specific truncation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Real NTH index relies on target-specific truncation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: NTH")
   :tests (
    (:id "ALV-DIA-131-POS" :kind :positive :status :scenario :fixture "Required targets include AutoCAD rejecting real index and BricsCAD truncating it; (nth 1.5 '(a b c))" :expect :finding)
    (:id "ALV-DIA-131-NEG" :kind :negative :status :scenario :fixture "Use verified integer index; (nth 1 '(a b c))" :expect :no-finding)
    (:id "ALV-DIA-131-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-132" :revision 1 :category :dia :volume :language
   :title "LAST of improper list relies on divergent target behavior"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "LAST of improper list relies on divergent target behavior" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: LAST")
   :tests (
    (:id "ALV-DIA-132-POS" :kind :positive :status :scenario :fixture "Required AutoCAD and BricsCAD measured contracts; (last '(1 . 2)) used as ordinary result" :expect :finding)
    (:id "ALV-DIA-132-NEG" :kind :negative :status :scenario :fixture "Use proper list (last '(1 2)) or explicitly handle dotted pair" :expect :no-finding)
    (:id "ALV-DIA-132-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-133" :revision 1 :category :type :volume :language
   :title "AutoLISP LAST result mistaken for final cons cell"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "AutoLISP LAST result mistaken for final cons cell" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: LAST")
   :tests (
    (:id "ALV-TYPE-133-POS" :kind :positive :status :scenario :fixture "Known (last '(1 2 3)) then CAR of result as in Common Lisp; result is 3" :expect :finding)
    (:id "ALV-TYPE-133-NEG" :kind :negative :status :scenario :fixture "Use the returned element directly or implement final-cell traversal" :expect :no-finding)
    (:id "ALV-TYPE-133-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-134" :revision 1 :category :type :volume :language
   :title "Shallow SUBST mistaken for recursive substitution"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Shallow SUBST mistaken for recursive substitution" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SUBST")
   :tests (
    (:id "ALV-TYPE-134-POS" :kind :positive :status :scenario :fixture "Contract requires replacing nested A; (subst 'b 'a '((a) a)) expected ((b) b)" :expect :finding)
    (:id "ALV-TYPE-134-NEG" :kind :negative :status :scenario :fixture "Use recursive traversal or declare only top-level substitution" :expect :no-finding)
    (:id "ALV-TYPE-134-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-135" :revision 1 :category :type :volume :language
   :title "Membership suffix mistaken for matched element"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Membership suffix mistaken for matched element" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: MEMBER" "AutoLISP Spec 0.14.87 / Function Entry: VL-MEMBER-IF" "AutoLISP Spec 0.14.87 / Function Entry: VL-MEMBER-IF-NOT")
   :tests (
    (:id "ALV-TYPE-135-POS" :kind :positive :status :scenario :fixture "Contract expects B; (setq item (member 'b '(a b c))) used as element, result (B C)" :expect :finding)
    (:id "ALV-TYPE-135-NEG" :kind :negative :status :scenario :fixture "Use CAR after successful match; suffix or truth test as intended is valid" :expect :no-finding)
    (:id "ALV-TYPE-135-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-136" :revision 1 :category :type :volume :language
   :title "All-occurrences removal used where exactly one occurrence must be removed"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "All-occurrences removal used where exactly one occurrence must be removed" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: REMOVE" "AutoLISP Spec 0.14.87 / Function Entry: VL-REMOVE")
   :tests (
    (:id "ALV-TYPE-136-POS" :kind :positive :status :scenario :fixture "Contract removes one A; (vl-remove 'a '(a b a)) removes both" :expect :finding)
    (:id "ALV-TYPE-136-NEG" :kind :negative :status :scenario :fixture "Implement single-occurrence removal or use VL-REMOVE with all-occurrences intent" :expect :no-finding)
    (:id "ALV-TYPE-136-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-137" :revision 1 :category :type :volume :language
   :title "Logical right shift mistaken for sign-extending arithmetic shift"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Logical right shift mistaken for sign-extending arithmetic shift" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: LSH")
   :tests (
    (:id "ALV-TYPE-137-POS" :kind :positive :status :scenario :fixture "Contract requires signed arithmetic right shift of negative integer; (lsh -4 -1) used under verified logical-shift contract" :expect :finding)
    (:id "ALV-TYPE-137-NEG" :kind :negative :status :scenario :fixture "Implement arithmetic shift explicitly using verified signed arithmetic" :expect :no-finding)
    (:id "ALV-TYPE-137-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-138" :revision 1 :category :type :volume :language
   :title "ANGTOS silently normalizes a negative angle despite signed output contract"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ANGTOS silently normalizes a negative angle despite signed output contract" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ANGTOS")
   :tests (
    (:id "ALV-TYPE-138-POS" :kind :positive :status :scenario :fixture "Signed angular error -0.5 radians must preserve sign; (angtos -0.5 3 6) normalizes positive" :expect :finding)
    (:id "ALV-TYPE-138-NEG" :kind :negative :status :scenario :fixture "Format signed numeric radians with explicit sign-preserving conversion" :expect :no-finding)
    (:id "ALV-TYPE-138-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-133" :revision 1 :category :dia :volume :language
   :title "Zero-argument LOGAND depends on dialect-specific identity"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Zero-argument LOGAND depends on dialect-specific identity" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: LOGAND")
   :tests (
    (:id "ALV-DIA-133-POS" :kind :positive :status :scenario :fixture "Required AutoCAD and BricsCAD measured targets; (logand) used as initial all-bits mask (0 vs -1)" :expect :finding)
    (:id "ALV-DIA-133-NEG" :kind :negative :status :scenario :fixture "Use explicit intended constant or nonempty operand list" :expect :no-finding)
    (:id "ALV-DIA-133-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-134" :revision 1 :category :dia :volume :language
   :title "Surveyor formatting at rounding boundary depends on product or locale"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Surveyor formatting at rounding boundary depends on product or locale" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ANGTOS")
   :tests (
    (:id "ALV-DIA-134-POS" :kind :positive :status :scenario :fixture "Required AutoCAD 2022 and BricsCAD V26; exact result of (angtos 1.5707963268 4 0) assumed identical (W vs E; French O possible)" :expect :finding)
    (:id "ALV-DIA-134-NEG" :kind :negative :status :scenario :fixture "Use numeric angle contract or normalize explicitly with specified rounding and locale" :expect :no-finding)
    (:id "ALV-DIA-134-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-135" :revision 1 :category :dia :volume :language
   :title "Real ANGTOS mode or precision relies on target-specific coercion"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Real ANGTOS mode or precision relies on target-specific coercion" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ANGTOS")
   :tests (
    (:id "ALV-DIA-135-POS" :kind :positive :status :scenario :fixture "Required AutoCAD 2022 and BricsCAD V25/V27; (angtos 1.0 0.5 2) or (angtos 1.0 0 2.5) relies on truncation" :expect :finding)
    (:id "ALV-DIA-135-NEG" :kind :negative :status :scenario :fixture "Use integer mode and precision within verified contract" :expect :no-finding)
    (:id "ALV-DIA-135-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-139" :revision 1 :category :type :volume :language
   :title "NTH receives empty list on target where NIL is an error"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "NTH receives empty list on target where NIL is an error" :anchor "NTH argument and its reaching NIL source"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: NTH")
   :tests (
    (:id "ALV-TYPE-139-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25/V27 measured; (nth 0 nil) is an error" :expect :finding)
    (:id "ALV-TYPE-139-NEG" :kind :negative :status :scenario :fixture "(nth 0 '(a)) or (nth 0 '(1 . 2)) under measured contract; no NIL-list finding" :expect :no-finding)
    (:id "ALV-TYPE-139-UNKNOWN" :kind :unknown :status :scenario :fixture "(nth 0 xs) where list shape and NIL possibility are unresolved" :expect :inconclusive)
   ))
  (:id "ALV-TYPE-140" :revision 1 :category :type :volume :language
   :title "32-bit compatibility conversion wraps out-of-range value despite exactness obligation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "32-bit compatibility conversion wraps out-of-range value despite exactness obligation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-ITOA32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-INT64TO32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-ATOI32")
   :tests (
    (:id "ALV-TYPE-140-POS" :kind :positive :status :scenario :fixture "BricsCAD x64 (vle-atoi32 \"2684354560\") gives -1610612736; contract preserves nonnegative quantity" :expect :finding)
    (:id "ALV-TYPE-140-NEG" :kind :negative :status :scenario :fixture "Validate signed 32-bit bounds or preserve wide integer using verified target path" :expect :no-finding)
    (:id "ALV-TYPE-140-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-141" :revision 1 :category :type :volume :language
   :title "Optimized VLE predicate consumed as original search result"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Optimized VLE predicate consumed as original search result" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-FIND" "AutoLISP Spec 0.14.87 / Function Entry: VLE-MEMBER" "AutoLISP Spec 0.14.87 / Function Entry: VLE-TBLSEARCH" "AutoLISP Spec 0.14.87 / Function Entry: VLE-DICTSEARCH")
   :tests (
    (:id "ALV-TYPE-141-POS" :kind :positive :status :scenario :fixture "Measured VLE-DICTSEARCH returns T for present key; (cdr (assoc 1 (vle-dictsearch d k))) expects alist" :expect :finding)
    (:id "ALV-TYPE-141-NEG" :kind :negative :status :scenario :fixture "Use DICTSEARCH for record, MEMBER for suffix, or use VLE only as predicate" :expect :no-finding)
    (:id "ALV-TYPE-141-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-142" :revision 1 :category :type :volume :language
   :title "VLE capability variable invoked as function"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :bindings :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "VLE capability variable invoked as function" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-EXTENSIONS-ACTIVE")
   :tests (
    (:id "ALV-TYPE-142-POS" :kind :positive :status :scenario :fixture "BricsCAD V25/V27 (vle-extensions-active) signals error" :expect :finding)
    (:id "ALV-TYPE-142-NEG" :kind :negative :status :scenario :fixture "Read vle-extensions-active as variable in a verified dialect" :expect :no-finding)
    (:id "ALV-TYPE-142-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-143" :revision 1 :category :type :volume :language
   :title "Out-of-range list update pads with NIL despite required list shape"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Out-of-range list update pads with NIL despite required list shape" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-LIST-PUT-NTH" "AutoLISP Spec 0.14.87 / Function Entry: VLE-PUT-NTH" "AutoLISP Spec 0.14.87 / Function Entry: ACET-LIST-INSERT-NTH")
   :tests (
    (:id "ALV-TYPE-143-POS" :kind :positive :status :scenario :fixture "Contract no NIL fillers; (vle-put-nth '(a) 3 'b) pads before B" :expect :finding)
    (:id "ALV-TYPE-143-NEG" :kind :negative :status :scenario :fixture "Validate index within intended length or explicitly allow padding" :expect :no-finding)
    (:id "ALV-TYPE-143-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-144" :revision 1 :category :type :volume :language
   :title "Functional VLE edit assumed to guarantee requested change despite absent key or index"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Functional VLE edit assumed to guarantee requested change despite absent key or index" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-REPLACE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-SUBST-NTH" "AutoLISP Spec 0.14.87 / Function Entry: VLE-REMOVE-IDX" "AutoLISP Spec 0.14.87 / Function Entry: ACET-LIST-REMOVE-NTH" "AutoLISP Spec 0.14.87 / Function Entry: ACET-LIST-ASSOC-REMOVE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-PUT-NTH" "AutoLISP Spec 0.14.87 / Function Entry: VLE-REMOVE-NTH" "AutoLISP Spec 0.14.87 / Function Entry: VLE-SET-CDRASSOC" "AutoLISP Spec 0.14.87 / Function Entry: VLE-SET-CASSOC")
   :tests (
    (:id "ALV-TYPE-144-POS" :kind :positive :status :scenario :fixture "Known absent key; VLE-SET-CDRASSOC result treated as proof key was created" :expect :finding)
    (:id "ALV-TYPE-144-NEG" :kind :negative :status :scenario :fixture "Validate key/index and insert explicitly if absent; unchanged result permitted only by contract" :expect :no-finding)
    (:id "ALV-TYPE-144-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-145" :revision 1 :category :type :volume :language
   :title "Split list delimiter incorrectly assumed removed"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Split list delimiter incorrectly assumed removed" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-LIST-SPLIT" "AutoLISP Spec 0.14.87 / Function Entry: VLE-LIST-SPLIT")
   :tests (
    (:id "ALV-TYPE-145-POS" :kind :positive :status :scenario :fixture "List splitting contract excludes separator; (vle-list-split '(a sep b) 'sep) right list starts with SEP" :expect :finding)
    (:id "ALV-TYPE-145-NEG" :kind :negative :status :scenario :fixture "Remove leading delimiter after verifying found; preserve missing-item behavior" :expect :no-finding)
    (:id "ALV-TYPE-145-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-146" :revision 1 :category :type :volume :language
   :title "Delimiter character set mistaken for multi-character separator"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Delimiter character set mistaken for multi-character separator" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-STRING-SPLIT")
   :tests (
    (:id "ALV-TYPE-146-POS" :kind :positive :status :scenario :fixture "Contract split only literal \"::\"; (vle-string-split \"::\" \"a:b::c\") splits on individual colon" :expect :finding)
    (:id "ALV-TYPE-146-NEG" :kind :negative :status :scenario :fixture "Use verified substring splitter or explicitly intend character set" :expect :no-finding)
    (:id "ALV-TYPE-146-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-147" :revision 1 :category :type :volume :language
   :title "Numeric dialog response mistaken for Boolean consent"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Numeric dialog response mistaken for Boolean consent" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-ALERT")
   :tests (
    (:id "ALV-TYPE-147-POS" :kind :positive :status :scenario :fixture "(if (vle-alert title msg flags) (perform-change)) for Yes/No flags accepts numeric response 7 No" :expect :finding)
    (:id "ALV-TYPE-147-NEG" :kind :negative :status :scenario :fixture "Compare response explicitly with 6 Yes and handle other responses" :expect :no-finding)
    (:id "ALV-TYPE-147-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-148" :revision 1 :category :type :volume :language
   :title "VLE-APPEND argument unnecessarily wrapped for single-item append"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "VLE-APPEND argument unnecessarily wrapped for single-item append" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-APPEND")
   :tests (
    (:id "ALV-TYPE-148-POS" :kind :positive :status :scenario :fixture "(vle-append '(a b) (list 'c)) violates expected flat result (A B C)" :expect :finding)
    (:id "ALV-TYPE-148-NEG" :kind :negative :status :scenario :fixture "Use (vle-append '(a b) 'c) or ordinary append with one-item list" :expect :no-finding)
    (:id "ALV-TYPE-148-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-157" :revision 1 :category :dia :volume :language
   :title "Server-busy dialog setting assumed effective on non-Windows host"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Server-busy dialog setting assumed effective on non-Windows host" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-ENABLESERVERBUSY")
   :tests (
    (:id "ALV-DIA-157-POS" :kind :positive :status :scenario :fixture "Known BricsCAD macOS target assumes returned T proves server-busy message disabled" :expect :finding)
    (:id "ALV-DIA-157-NEG" :kind :negative :status :scenario :fixture "Treat no-op targets separately; require supported Windows host for COM-specific behavior" :expect :no-finding)
    (:id "ALV-DIA-157-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-158" :revision 1 :category :dia :volume :language
   :title "Windows path separator interpreted on non-Windows host"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Windows path separator interpreted on non-Windows host" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-FILENAME")
   :tests (
    (:id "ALV-DIA-158-POS" :kind :positive :status :scenario :fixture "BricsCAD macOS (vle-filename \"C:\\\\dir\\\\a.dwg\") expected basename a.dwg" :expect :finding)
    (:id "ALV-DIA-158-NEG" :kind :negative :status :scenario :fixture "Normalize using explicit input path dialect rather than host-only separators" :expect :no-finding)
    (:id "ALV-DIA-158-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-159" :revision 1 :category :dia :volume :language
   :title "RGB-list overload used with non-BricsCAD VLE emulation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "RGB-list overload used with non-BricsCAD VLE emulation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-RGB2ACI")
   :tests (
    (:id "ALV-DIA-159-POS" :kind :positive :status :scenario :fixture "Known emulation target uses (vle-rgb2aci '(255 0 0))" :expect :finding)
    (:id "ALV-DIA-159-NEG" :kind :negative :status :scenario :fixture "Use (vle-rgb2aci 255 0 0) in common subset" :expect :no-finding)
    (:id "ALV-DIA-159-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-149" :revision 1 :category :type :volume :language
   :title "VLE-SEARCH result consumed in wrong representation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "VLE-SEARCH result consumed in wrong representation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-SEARCH")
   :tests (
    (:id "ALV-TYPE-149-POS" :kind :positive :status :scenario :fixture "(car (vle-search 'b '(a b) T)) uses zero-based integer as list" :expect :finding)
    (:id "ALV-TYPE-149-NEG" :kind :negative :status :scenario :fixture "Use NIL flag for suffix and guard missing result or use integer index directly" :expect :no-finding)
    (:id "ALV-TYPE-149-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-150" :revision 1 :category :type :volume :language
   :title "Truncated sublist assumed padded to requested length"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Truncated sublist assumed padded to requested length" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-SUBLIST")
   :tests (
    (:id "ALV-TYPE-150-POS" :kind :positive :status :scenario :fixture "(vle-sublist '(a b) 1 4) consumed as four-element record without length guard" :expect :finding)
    (:id "ALV-TYPE-150-NEG" :kind :negative :status :scenario :fixture "Check result length or explicitly pad under declared record contract" :expect :no-finding)
    (:id "ALV-TYPE-150-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-160" :revision 1 :category :dia :volume :language
   :title "Explicit anonymous block name relies on unsupported measured overload"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Explicit anonymous block name relies on unsupported measured overload" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-BLOCK-MAKE-ANON")
   :tests (
    (:id "ALV-DIA-160-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS ACET-BLOCK-MAKE-ANON receives non-NIL name" :expect :finding)
    (:id "ALV-DIA-160-NEG" :kind :negative :status :scenario :fixture "Use NIL for automatic anonymous name on measured target" :expect :no-finding)
    (:id "ALV-DIA-160-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-161" :revision 1 :category :dia :volume :language
   :title "New association insertion position assumed invariant across CAD targets"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "New association insertion position assumed invariant across CAD targets" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-LIST-ASSOC-PUT")
   :tests (
    (:id "ALV-DIA-161-POS" :kind :positive :status :scenario :fixture "ACET-LIST-ASSOC-PUT of absent key 9 into ((1 . 2) (3 . 4)) followed by LAST assumes new item last on AutoCAD 2022 and BricsCAD V26 macOS" :expect :finding)
    (:id "ALV-DIA-161-NEG" :kind :negative :status :scenario :fixture "Lookup by key or explicitly impose ordering after insertion" :expect :no-finding)
    (:id "ALV-DIA-161-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-151" :revision 1 :category :type :volume :language
   :title "NoEmptyParts assumed to remove trailing empty token"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "NoEmptyParts assumed to remove trailing empty token" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: DOS_STRTOKENS")
   :tests (
    (:id "ALV-TYPE-151-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS (dos_strtokens \"a,,b,\" \",\" T) consumed under nonempty-token invariant though last item empty" :expect :finding)
    (:id "ALV-TYPE-151-NEG" :kind :negative :status :scenario :fixture "Filter empty strings explicitly or guarantee no trailing separator" :expect :no-finding)
    (:id "ALV-TYPE-151-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-162" :revision 1 :category :dia :volume :language
   :title "Emulated license level mistaken for proof of native CAD feature"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Emulated license level mistaken for proof of native CAD feature" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-LICENSELEVEL")
   :tests (
    (:id "ALV-DIA-162-POS" :kind :positive :status :scenario :fixture "Non-BricsCAD emulation returns PROFESSIONAL but caller dispatches BricsCAD-only capability on that membership" :expect :finding)
    (:id "ALV-DIA-162-NEG" :kind :negative :status :scenario :fixture "Check actual operator/product capability independently of emulated label" :expect :no-finding)
    (:id "ALV-DIA-162-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-163" :revision 1 :category :dia :volume :language
   :title "Backspace stripping assumed effective on measured AutoCAD"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Backspace stripping assumed effective on measured AutoCAD" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-BS-STRIP")
   :tests (
    (:id "ALV-DIA-163-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 measured ACET-BS-STRIP leaves embedded character 8; caller requires no backspace in result" :expect :finding)
    (:id "ALV-DIA-163-NEG" :kind :negative :status :scenario :fixture "Use verified explicit character filtering on required targets" :expect :no-finding)
    (:id "ALV-DIA-163-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-152" :revision 1 :category :type :volume :language
   :title "Empty bit decomposition mistaken for an error with valid zero mask"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Empty bit decomposition mistaken for an error with valid zero mask" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-CALC-BITLIST")
   :tests (
    (:id "ALV-TYPE-152-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS (acet-calc-bitlist 0) returns NIL; code rejects valid zero mask as failed conversion" :expect :finding)
    (:id "ALV-TYPE-152-NEG" :kind :negative :status :scenario :fixture "Validate mask domain separately and treat NIL as empty decomposition for zero" :expect :no-finding)
    (:id "ALV-TYPE-152-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-153" :revision 1 :category :type :volume :language
   :title "Negative mask decomposition assumed to expose set sign bits"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Negative mask decomposition assumed to expose set sign bits" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-CALC-BITLIST")
   :tests (
    (:id "ALV-TYPE-153-POS" :kind :positive :status :scenario :fixture "Measured AutoCAD 2022 (acet-calc-bitlist -1) returns NIL, consumed as full signed mask expansion" :expect :finding)
    (:id "ALV-TYPE-153-NEG" :kind :negative :status :scenario :fixture "Require nonnegative bounded bitmask or use explicitly verified signed bit algorithm" :expect :no-finding)
    (:id "ALV-TYPE-153-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-164" :revision 1 :category :dia :volume :language
   :title "Windows association lookup relied on under Linux or macOS"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Windows association lookup relied on under Linux or macOS" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-FILENAME-ASSOCIATED-APP")
   :tests (
    (:id "ALV-DIA-164-POS" :kind :positive :status :scenario :fixture "Non-Windows target uses ACET-FILENAME-ASSOCIATED-APP to select mandatory application" :expect :finding)
    (:id "ALV-DIA-164-NEG" :kind :negative :status :scenario :fixture "Use verified platform-specific association mechanism or configure application explicitly" :expect :no-finding)
    (:id "ALV-DIA-164-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-165" :revision 1 :category :dia :volume :language
   :title "Unused arc-bulge point arguments passed NIL on target that rejects them"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Unused arc-bulge point arguments passed NIL on target that rejects them" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-ARC-BULGE")
   :tests (
    (:id "ALV-DIA-165-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 measured (acet-geom-arc-bulge nil nil 0) errors although BricsCAD returns 0.0" :expect :finding)
    (:id "ALV-DIA-165-NEG" :kind :negative :status :scenario :fixture "Supply valid points on both targets or compute verified tangent of quarter sweep" :expect :no-finding)
    (:id "ALV-DIA-165-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-166" :revision 1 :category :dia :volume :language
   :title "Nonhorizontal arc center calculation differs across CAD targets"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Nonhorizontal arc center calculation differs across CAD targets" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-ARC-CENTER")
   :tests (
    (:id "ALV-DIA-166-POS" :kind :positive :status :scenario :fixture "Same three points (1 0 2),(0 1 3),(-1 0 2) yield different centers on measured AutoCAD 2022 and BricsCAD V26 macOS" :expect :finding)
    (:id "ALV-DIA-166-NEG" :kind :negative :status :scenario :fixture "Use verified spatial circumcenter calculation or explicit plane transform" :expect :no-finding)
    (:id "ALV-DIA-166-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-167" :revision 1 :category :dia :volume :language
   :title "Arc recognition relies on measured defective extension"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Arc recognition relies on measured defective extension" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-IS-ARC")
   :tests (
    (:id "ALV-DIA-167-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS measured ACET-GEOM-IS-ARC call faults even for four concyclic points" :expect :finding)
    (:id "ALV-DIA-167-NEG" :kind :negative :status :scenario :fixture "Use independently verified concyclicity test on affected version or target guard" :expect :no-finding)
    (:id "ALV-DIA-167-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-168" :revision 1 :category :dia :volume :language
   :title "Polyline arc-info tail assumed documented start and end angles on measured BricsCAD"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Polyline arc-info tail assumed documented start and end angles on measured BricsCAD" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-PLINE-ARC-INFO")
   :tests (
    (:id "ALV-DIA-168-POS" :kind :positive :status :scenario :fixture "Measured semicircle yields ((1 0) 1 pi pi 1); fourth and fifth values used as start/end angles although measured length and height" :expect :finding)
    (:id "ALV-DIA-168-NEG" :kind :negative :status :scenario :fixture "Use verified field schema or compute actual angular endpoints" :expect :no-finding)
    (:id "ALV-DIA-168-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-169" :revision 1 :category :dia :volume :language
   :title "Band containment relies on measured ray-crossing implementation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Band containment relies on measured ray-crossing implementation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-POINT-INSIDE")
   :tests (
    (:id "ALV-DIA-169-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS point (1 0.5) near segment (0 0)-(4 0), halfwidth 1, expected T but returns NIL" :expect :finding)
    (:id "ALV-DIA-169-NEG" :kind :negative :status :scenario :fixture "Use independently verified distance-to-segment band containment" :expect :no-finding)
    (:id "ALV-DIA-169-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-170" :revision 1 :category :dia :volume :language
   :title "Vector or point result assumed fixed dimensionality across measured targets"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Vector or point result assumed fixed dimensionality across measured targets" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-ARC-CENTER" "AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-DELTA-VECTOR" "AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-VECTOR-ADD" "AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-VECTOR-SCALE")
   :tests (
    (:id "ALV-DIA-170-POS" :kind :positive :status :scenario :fixture "2D input ACET-GEOM-VECTOR-SCALE yields three coordinates on BricsCAD V26 macOS and two on AutoCAD 2022; CADDR consumed as numeric" :expect :finding)
    (:id "ALV-DIA-170-NEG" :kind :negative :status :scenario :fixture "Normalize result dimensions explicitly and check target contract" :expect :no-finding)
    (:id "ALV-DIA-170-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-171" :revision 1 :category :dia :volume :language
   :title "Opposite-vector angle assumed identical across measured targets"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Opposite-vector angle assumed identical across measured targets" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-VECTOR-D-ANGLE")
   :tests (
    (:id "ALV-DIA-171-POS" :kind :positive :status :scenario :fixture "Opposite nonzero vectors return pi on BricsCAD V26 macOS and zero on AutoCAD 2022; code requires pi" :expect :finding)
    (:id "ALV-DIA-171-NEG" :kind :negative :status :scenario :fixture "Use verified dot-product angle calculation with nonzero vectors" :expect :no-finding)
    (:id "ALV-DIA-171-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-172" :revision 1 :category :dia :volume :language
   :title "Unlock-all snapshot consumed as list despite measured comma-separated string"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Unlock-all snapshot consumed as list despite measured comma-separated string" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-LAYER-UNLOCK-ALL")
   :tests (
    (:id "ALV-DIA-172-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS returns comma-separated names when layers unlocked; FOREACH expects list" :expect :finding)
    (:id "ALV-DIA-172-NEG" :kind :negative :status :scenario :fixture "Use verified snapshot representation or save layer flags independently" :expect :no-finding)
    (:id "ALV-DIA-172-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-154" :revision 1 :category :type :volume :language
   :title "Association grouping assumed to sort keys"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Association grouping assumed to sort keys" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-LIST-GROUP-BY-ASSOC")
   :tests (
    (:id "ALV-TYPE-154-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS groups keys in reverse encounter order; caller requires sorted output" :expect :finding)
    (:id "ALV-TYPE-154-NEG" :kind :negative :status :scenario :fixture "Explicitly sort grouped result by declared comparator" :expect :no-finding)
    (:id "ALV-TYPE-154-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-155" :revision 1 :category :type :volume :language
   :title "Adjacent duplicate removal assumed global"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Adjacent duplicate removal assumed global" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-LIST-REMOVE-ADJACENT-DUPS")
   :tests (
    (:id "ALV-TYPE-155-POS" :kind :positive :status :scenario :fixture "Measured (acet-list-remove-adjacent-dups '(1 1 2 1)) retains separated 1, violating unique-item contract" :expect :finding)
    (:id "ALV-TYPE-155-NEG" :kind :negative :status :scenario :fixture "Use verified global deduplication or group equal keys before adjacent removal" :expect :no-finding)
    (:id "ALV-TYPE-155-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-156" :revision 1 :category :type :volume :language
   :title "Fuzzy deduplication assumed pairwise tolerance uniqueness"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Fuzzy deduplication assumed pairwise tolerance uniqueness" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-LIST-REMOVE-DUPLICATES")
   :tests (
    (:id "ALV-TYPE-156-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 measured (1.0 1.05 2.0 1.02) at 0.1 retains both 1.0 and 1.05 despite required pairwise spacing" :expect :finding)
    (:id "ALV-TYPE-156-NEG" :kind :negative :status :scenario :fixture "Check all retained pairs under declared metric/tolerance or implement verified clustering" :expect :no-finding)
    (:id "ALV-TYPE-156-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-173" :revision 1 :category :dia :volume :language
   :title "Polyline creation return assumed entity name on all targets despite documented void"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Polyline creation return assumed entity name on all targets despite documented void" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-LWPLINE-MAKE")
   :tests (
    (:id "ALV-DIA-173-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS ENAME differs from documented void; caller unconditionally uses returned value in portability profile" :expect :finding)
    (:id "ALV-DIA-173-NEG" :kind :negative :status :scenario :fixture "Verify target return contract and resolve actual created entity without relying on void" :expect :no-finding)
    (:id "ALV-DIA-173-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-174" :revision 1 :category :dia :volume :language
   :title "Successful segment-list apply assumed in-place mutation on measured BricsCAD"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Successful segment-list apply assumed in-place mutation on measured BricsCAD" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-PLINE-SEGMENT-LIST-APPLY")
   :tests (
    (:id "ALV-DIA-174-POS" :kind :positive :status :scenario :fixture "Measured V26 macOS call with ENAME returns T but polyline unchanged; code assumes new geometry" :expect :finding)
    (:id "ALV-DIA-174-NEG" :kind :negative :status :scenario :fixture "Verify actual entity geometry or use verified modification path" :expect :no-finding)
    (:id "ALV-DIA-174-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-157" :revision 1 :category :type :volume :language
   :title "Explode result passed as definition records despite measured two-slot wrapper"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Explode result passed as definition records despite measured two-slot wrapper" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-PLINES-EXPLODE" "AutoLISP Spec 0.14.87 / Function Entry: ACET-PLINES-REBUILD")
   :tests (
    (:id "ALV-TYPE-157-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS ACET-PLINES-EXPLODE returns (selectionset records); full result passed to ACET-PLINES-REBUILD which expects second element" :expect :finding)
    (:id "ALV-TYPE-157-NEG" :kind :negative :status :scenario :fixture "Discriminate target-specific return shape and extract records" :expect :no-finding)
    (:id "ALV-TYPE-157-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-175" :revision 1 :category :dia :volume :language
   :title "SHX reload relies on missing internal function on measured host"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :availability :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "SHX reload relies on missing internal function on measured host" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-SHX-RELOAD")
   :tests (
    (:id "ALV-DIA-175-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS measured ACET-SHX-RELOAD errors because required internal function missing" :expect :finding)
    (:id "ALV-DIA-175-NEG" :kind :negative :status :scenario :fixture "Guard verified working target or use supported font-reload mechanism" :expect :no-finding)
    (:id "ALV-DIA-175-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-158" :revision 1 :category :type :volume :language
   :title "Unsupported list value silently fails custom-variable persistence"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Unsupported list value silently fails custom-variable persistence" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-VAR-SETVAR")
   :tests (
    (:id "ALV-TYPE-158-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS mode 1 ACET-VAR-SETVAR of '(1 2.5 \"a\") returns NIL and value not saved; caller expects persistence" :expect :finding)
    (:id "ALV-TYPE-158-NEG" :kind :negative :status :scenario :fixture "Use supported string/number encoding and check success" :expect :no-finding)
    (:id "ALV-TYPE-158-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-176" :revision 1 :category :dia :volume :language
   :title "Adaptive raster mode used on measured host where it faults"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Adaptive raster mode used on measured host where it faults" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET::ARC-POINT-LIST")
   :tests (
    (:id "ALV-DIA-176-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS ACET::ARC-POINT-LIST alt T errors despite documented adaptive resolution" :expect :finding)
    (:id "ALV-DIA-176-NEG" :kind :negative :status :scenario :fixture "Use verified NIL mode or independent arc sampling under required tolerance" :expect :no-finding)
    (:id "ALV-DIA-176-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-159" :revision 1 :category :type :volume :language
   :title "Popup menu index interpreted against list including separators"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Popup menu index interpreted against list including separators" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: DOS_POPUPMENU")
   :tests (
    (:id "ALV-TYPE-159-POS" :kind :positive :status :scenario :fixture "Menu contains empty separator before target item; selected index excludes separators but used against raw menu list" :expect :finding)
    (:id "ALV-TYPE-159-NEG" :kind :negative :status :scenario :fixture "Map selectable menu entries without separators and guard cancellation" :expect :no-finding)
    (:id "ALV-TYPE-159-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-177" :revision 1 :category :dia :volume :language
   :title "NIL scaling factor relies on target-specific default"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "NIL scaling factor relies on target-specific default" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-POINT-SCALE")
   :tests (
    (:id "ALV-DIA-177-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 measured ACET-GEOM-POINT-SCALE with NIL errors despite BricsCAD factor default 1.0" :expect :finding)
    (:id "ALV-DIA-177-NEG" :kind :negative :status :scenario :fixture "Pass explicit factor 1.0 or perform verified identity operation" :expect :no-finding)
    (:id "ALV-DIA-177-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-178" :revision 1 :category :dia :volume :language
   :title "Spatial point scaling relies on divergent measured geometry"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Spatial point scaling relies on divergent measured geometry" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-POINT-SCALE")
   :tests (
    (:id "ALV-DIA-178-POS" :kind :positive :status :scenario :fixture "Inputs (2 4 6),(1 1 1),2 yield (3 7 11) on BricsCAD V26 macOS and (4.74166 12.225 1) on AutoCAD 2022" :expect :finding)
    (:id "ALV-DIA-178-NEG" :kind :negative :status :scenario :fixture "Use explicit verified affine scaling around reference point" :expect :no-finding)
    (:id "ALV-DIA-178-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-179" :revision 1 :category :dia :volume :language
   :title "Indexed sort assumed stable among equal keys"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Indexed sort assumed stable among equal keys" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-LIST-ISORT")
   :tests (
    (:id "ALV-DIA-179-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 reverses equal-key records ((3 1) (1 1) (2 1)) while BricsCAD V26 macOS preserves order; consumer depends on original tie order" :expect :finding)
    (:id "ALV-DIA-179-NEG" :kind :negative :status :scenario :fixture "Use explicit stable sort or unique secondary key" :expect :no-finding)
    (:id "ALV-DIA-179-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-160" :revision 1 :category :type :volume :language
   :title "Subscripted duplicate attribute tags used as original insertion tag keys"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Subscripted duplicate attribute tags used as original insertion tag keys" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-ATT-SUBSCRIPT-DUPLICATES")
   :tests (
    (:id "ALV-TYPE-160-POS" :kind :positive :status :scenario :fixture "ACET-ATT-SUBSCRIPT-DUPLICATES on case-insensitive duplicate TAG rows returns indexed names then used unchanged to update original tag" :expect :finding)
    (:id "ALV-TYPE-160-NEG" :kind :negative :status :scenario :fixture "Retain original tag and attribute identity separately from display/disambiguation labels" :expect :no-finding)
    (:id "ALV-TYPE-160-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-161" :revision 1 :category :type :volume :language
   :title "Dotted-pair predicate mistaken for general improper-list test"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dotted-pair predicate mistaken for general improper-list test" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-LIST-IS-DOTTED-PAIR")
   :tests (
    (:id "ALV-TYPE-161-POS" :kind :positive :status :scenario :fixture "Measured predicate returns NIL for (1 2 . 3); code treats NIL as proof of proper list" :expect :finding)
    (:id "ALV-TYPE-161-NEG" :kind :negative :status :scenario :fixture "Use verified proper-list traversal rather than negate dotted-pair predicate" :expect :no-finding)
    (:id "ALV-TYPE-161-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-TYPE-162" :revision 1 :category :type :volume :language
   :title "Multi-keyword selection used as a single string"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Multi-keyword selection used as a single string" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-UI-M-GET-NAMES")
   :tests (
    (:id "ALV-TYPE-162-POS" :kind :positive :status :scenario :fixture "Documented wildcard * returns list of multiple uppercase choices; passed to STRCASE as though GETKWORD result" :expect :finding)
    (:id "ALV-TYPE-162-NEG" :kind :negative :status :scenario :fixture "Process list of keywords and validate allowed cardinality" :expect :no-finding)
    (:id "ALV-TYPE-162-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-180" :revision 1 :category :dia :volume :language
   :title "Behavior depends on semantically different target factory defaults"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Behavior depends on semantically different target factory defaults" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: OSMODE" "AutoLISP Spec 0.14.87 / System Variable Entry: PICKADD" "AutoLISP Spec 0.14.87 / System Variable Entry: DIMSTYLE")
   :tests (
    (:id "ALV-DIA-180-POS" :kind :positive :status :scenario :fixture "Fresh verified product profiles have different OSMODE defaults and code requires same snap behavior without explicit initialization" :expect :finding)
    (:id "ALV-DIA-180-NEG" :kind :negative :status :scenario :fixture "Initialize/read/refine live state and enforce required behavior; numerically equal alternate spellings do not trigger" :expect :no-finding)
    (:id "ALV-DIA-180-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-181" :revision 1 :category :dia :volume :language
   :title "System-variable persistence assumed identical across targets"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "System-variable persistence assumed identical across targets" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SECURELOAD" "AutoLISP Spec 0.14.87 / System Variable Entry: TRUSTEDPATHS" "AutoLISP Spec 0.14.87 / System Variable Entry: LEGACYCODESEARCH")
   :tests (
    (:id "ALV-DIA-181-POS" :kind :positive :status :scenario :fixture "Project requires setting survives close/restart; verified target stores value only in session while other target persists in registry" :expect :finding)
    (:id "ALV-DIA-181-NEG" :kind :negative :status :scenario :fixture "Save or initialize explicitly in supported scope; do not infer persisted behavior from SETVAR result" :expect :no-finding)
    (:id "ALV-DIA-181-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-182" :revision 1 :category :dia :volume :language
   :title "Emulated dialect acceptance mistaken for native product availability"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :availability :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Emulated dialect acceptance mistaken for native product availability" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: CLAUTOLISPCASEINSENSITIVEPATHS" "AutoLISP Spec 0.14.87 / System Variable Entry: CLAUTOLISPDEFAULTDRAWINGFORMAT")
   :tests (
    (:id "ALV-DIA-182-POS" :kind :positive :status :scenario :fixture "Under clautolisp --autocad path case extension is accepted, CI assumes native AutoCAD accepts same variable" :expect :finding)
    (:id "ALV-DIA-182-NEG" :kind :negative :status :scenario :fixture "Analyze explicit native target in addition to emulation and guard engine-specific extension" :expect :no-finding)
    (:id "ALV-DIA-182-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
))
