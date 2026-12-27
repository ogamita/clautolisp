;; ALV registry volume; data only, edit this file then regenerate docs.
(:alv-rules :schema 1 :volume :project :rules (
  (:id "ALV-PROJ-001" :revision 1 :category :proj :volume :project
   :title "Required source input missing"
   :class :j :scope :project :requires (:manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :never
   :parameters ()
   :message "Required source input missing" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-001")
   :tests (
    (:id "ALV-PROJ-001-POS" :kind :positive :status :scenario :fixture "manifest references absent LSP" :expect :finding)
    (:id "ALV-PROJ-001-NEG" :kind :negative :status :scenario :fixture "existing source" :expect :no-finding)
    (:id "ALV-PROJ-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-002" :revision 1 :category :proj :volume :project
   :title "Declared load-order constraints contain cycle"
   :class :j :scope :project :requires (:manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Declared load-order constraints contain cycle" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-002")
   :tests (
    (:id "ALV-PROJ-002-POS" :kind :positive :status :scenario :fixture "A requires B before load and B requires A" :expect :finding)
    (:id "ALV-PROJ-002-NEG" :kind :negative :status :scenario :fixture "acyclic load DAG" :expect :no-finding)
    (:id "ALV-PROJ-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-003" :revision 1 :category :proj :volume :project
   :title "Source uses dependency not declared under required dependency policy"
   :class :j :scope :project :requires (:manifest :load-graph :namespace :project-contracts)
   :applicability (:project-model-available :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:dependency-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Source uses dependency not declared under required dependency policy" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-003")
   :tests (
    (:id "ALV-PROJ-003-POS" :kind :positive :status :scenario :fixture "call supplied only by unlisted module" :expect :finding)
    (:id "ALV-PROJ-003-NEG" :kind :negative :status :scenario :fixture "declared module dependency" :expect :no-finding)
    (:id "ALV-PROJ-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-004" :revision 1 :category :proj :volume :project
   :title "Export lacks corresponding visible definition"
   :class :j :scope :project :requires (:manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Export lacks corresponding visible definition" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-004")
   :tests (
    (:id "ALV-PROJ-004-POS" :kind :positive :status :scenario :fixture "manifest exports absent callable" :expect :finding)
    (:id "ALV-PROJ-004-NEG" :kind :negative :status :scenario :fixture "export resolves" :expect :no-finding)
    (:id "ALV-PROJ-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-005" :revision 1 :category :proj :volume :project
   :title "Module dependency violates allowed layer direction"
   :class :p :scope :project :requires (:source-spans :ast :policy :manifest :load-graph :namespace :project-contracts)
   :applicability (:project-model-available :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:layer-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Module dependency violates allowed layer direction" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-005")
   :tests (
    (:id "ALV-PROJ-005-POS" :kind :positive :status :scenario :fixture "geometry module imports UI module against policy" :expect :finding)
    (:id "ALV-PROJ-005-NEG" :kind :negative :status :scenario :fixture "UI imports geometry" :expect :no-finding)
    (:id "ALV-PROJ-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-006" :revision 1 :category :proj :volume :project
   :title "Nonliteral load target cannot be resolved under required dependency coverage"
   :class :f :scope :project :requires (:code-flow :source-spans :cfg :abstract-values :manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Nonliteral load target cannot be resolved under required dependency coverage" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-006")
   :tests (
    (:id "ALV-PROJ-006-POS" :kind :positive :status :scenario :fixture "LOAD of opaque pathname with no external contract" :expect :finding)
    (:id "ALV-PROJ-006-NEG" :kind :negative :status :scenario :fixture "literal or finite declared targets" :expect :no-finding)
    (:id "ALV-PROJ-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-101" :revision 1 :category :proj :volume :project
   :title "Required source unreadable"
   :class :j :scope :project :requires (:manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :never
   :parameters ()
   :message "Required source unreadable" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-101")
   :tests (
    (:id "ALV-PROJ-101-POS" :kind :positive :status :scenario :fixture "file permissions prevent reading" :expect :finding)
    (:id "ALV-PROJ-101-NEG" :kind :negative :status :scenario :fixture "readable source" :expect :no-finding)
    (:id "ALV-PROJ-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-102" :revision 1 :category :proj :volume :project
   :title "Dependency resolution ambiguous"
   :class :j :scope :project :requires (:manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dependency resolution ambiguous" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-102")
   :tests (
    (:id "ALV-PROJ-102-POS" :kind :positive :status :scenario :fixture "two equally eligible providers with no tie rule" :expect :finding)
    (:id "ALV-PROJ-102-NEG" :kind :negative :status :scenario :fixture "unique provider" :expect :no-finding)
    (:id "ALV-PROJ-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-103" :revision 1 :category :proj :volume :project
   :title "Descriptor violates supported schema"
   :class :j :scope :project :requires (:manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :never
   :parameters ()
   :message "Descriptor violates supported schema" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-103")
   :tests (
    (:id "ALV-PROJ-103-POS" :kind :positive :status :scenario :fixture "ALPM definition has malformed required entry" :expect :finding)
    (:id "ALV-PROJ-103-NEG" :kind :negative :status :scenario :fixture "valid declarative entry" :expect :no-finding)
    (:id "ALV-PROJ-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-104" :revision 1 :category :proj :volume :project
   :title "Descriptor version unsupported"
   :class :j :scope :project :requires (:manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :never
   :parameters ()
   :message "Descriptor version unsupported" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-104")
   :tests (
    (:id "ALV-PROJ-104-POS" :kind :positive :status :scenario :fixture "unknown ALPM schema version" :expect :finding)
    (:id "ALV-PROJ-104-NEG" :kind :negative :status :scenario :fixture "supported v1" :expect :no-finding)
    (:id "ALV-PROJ-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-105" :revision 1 :category :proj :volume :project
   :title "Same canonical source identity repeated contrary to load policy"
   :class :j :scope :project :requires (:manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ()
   :message "Same canonical source identity repeated contrary to load policy" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-105")
   :tests (
    (:id "ALV-PROJ-105-POS" :kind :positive :status :scenario :fixture "same LSP listed twice unintentionally" :expect :finding)
    (:id "ALV-PROJ-105-NEG" :kind :negative :status :scenario :fixture "one identity occurrence" :expect :no-finding)
    (:id "ALV-PROJ-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-106" :revision 1 :category :proj :volume :project
   :title "Conflicting encoding declarations for same source"
   :class :j :scope :project :requires (:manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Conflicting encoding declarations for same source" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-106")
   :tests (
    (:id "ALV-PROJ-106-POS" :kind :positive :status :scenario :fixture "same file assigned incompatible encodings" :expect :finding)
    (:id "ALV-PROJ-106-NEG" :kind :negative :status :scenario :fixture "consistent encoding" :expect :no-finding)
    (:id "ALV-PROJ-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-107" :revision 1 :category :proj :volume :project
   :title "Project variants impose incompatible build constraints"
   :class :j :scope :project :requires (:manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Project variants impose incompatible build constraints" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-107")
   :tests (
    (:id "ALV-PROJ-107-POS" :kind :positive :status :scenario :fixture "two selected variants require conflicting namespace modes" :expect :finding)
    (:id "ALV-PROJ-107-NEG" :kind :negative :status :scenario :fixture "compatible or separately selected variants" :expect :no-finding)
    (:id "ALV-PROJ-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-108" :revision 1 :category :proj :volume :project
   :title "Callable or value consumed before load provider becomes available"
   :class :f :scope :project :requires (:code-flow :source-spans :cfg :abstract-values :manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Callable or value consumed before load provider becomes available" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-108")
   :tests (
    (:id "ALV-PROJ-108-POS" :kind :positive :status :scenario :fixture "top-level call precedes provider loading" :expect :finding)
    (:id "ALV-PROJ-108-NEG" :kind :negative :status :scenario :fixture "provider loaded first" :expect :no-finding)
    (:id "ALV-PROJ-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-109" :revision 1 :category :proj :volume :project
   :title "Declared dependency proven redundant under closed-world policy"
   :class :j :scope :project :requires (:manifest :load-graph :namespace :project-contracts)
   :applicability (:project-model-available :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:dependency-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Declared dependency proven redundant under closed-world policy" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-109")
   :tests (
    (:id "ALV-PROJ-109-POS" :kind :positive :status :scenario :fixture "unused provider with no load effect or dynamic references" :expect :finding)
    (:id "ALV-PROJ-109-NEG" :kind :negative :status :scenario :fixture "provider required by contract" :expect :no-finding)
    (:id "ALV-PROJ-109-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-110" :revision 1 :category :proj :volume :project
   :title "Cross-module access violates private visibility"
   :class :j :scope :project :requires (:manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Cross-module access violates private visibility" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-110")
   :tests (
    (:id "ALV-PROJ-110-POS" :kind :positive :status :scenario :fixture "module calls unexported private routine" :expect :finding)
    (:id "ALV-PROJ-110-NEG" :kind :negative :status :scenario :fixture "call via exported API" :expect :no-finding)
    (:id "ALV-PROJ-110-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-111" :revision 1 :category :proj :volume :project
   :title "Conflicting exports share visible canonical name"
   :class :j :scope :project :requires (:manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Conflicting exports share visible canonical name" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-111")
   :tests (
    (:id "ALV-PROJ-111-POS" :kind :positive :status :scenario :fixture "two incompatible public definitions in same namespace" :expect :finding)
    (:id "ALV-PROJ-111-NEG" :kind :negative :status :scenario :fixture "distinct exports" :expect :no-finding)
    (:id "ALV-PROJ-111-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-112" :revision 1 :category :proj :volume :project
   :title "Exported signature incompatible with declared interface"
   :class :j :scope :project :requires (:code-flow :manifest :load-graph :namespace :operator-contracts :bindings)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Exported signature incompatible with declared interface" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-112")
   :tests (
    (:id "ALV-PROJ-112-POS" :kind :positive :status :scenario :fixture "definition arity differs from public contract" :expect :finding)
    (:id "ALV-PROJ-112-NEG" :kind :negative :status :scenario :fixture "matching interface" :expect :no-finding)
    (:id "ALV-PROJ-112-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-113" :revision 1 :category :proj :volume :project
   :title "Module dependency cycle violates acyclic architecture policy"
   :class :p :scope :project :requires (:source-spans :ast :policy :manifest :load-graph :namespace :project-contracts)
   :applicability (:project-model-available :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:layer-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Module dependency cycle violates acyclic architecture policy" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-113")
   :tests (
    (:id "ALV-PROJ-113-POS" :kind :positive :status :scenario :fixture "two runtime modules depend mutually despite policy" :expect :finding)
    (:id "ALV-PROJ-113-NEG" :kind :negative :status :scenario :fixture "acyclic module graph" :expect :no-finding)
    (:id "ALV-PROJ-113-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-114" :revision 1 :category :proj :volume :project
   :title "Call bypasses required architectural adapter"
   :class :p :scope :project :requires (:source-spans :ast :policy :manifest :load-graph :namespace :project-contracts)
   :applicability (:project-model-available :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:adapter-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Call bypasses required architectural adapter" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-114")
   :tests (
    (:id "ALV-PROJ-114-POS" :kind :positive :status :scenario :fixture "domain module directly calls restricted host primitive" :expect :finding)
    (:id "ALV-PROJ-114-NEG" :kind :negative :status :scenario :fixture "call via approved adapter" :expect :no-finding)
    (:id "ALV-PROJ-114-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-115" :revision 1 :category :proj :volume :project
   :title "Dependency path escapes approved project roots"
   :class :j :scope :project :requires (:manifest :load-graph :namespace :project-contracts)
   :applicability (:project-model-available :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:approved-roots :type :string-list :default :required :unit :paths :description "Approved project roots relative to declared project root"))
   :message "Dependency path escapes approved project roots" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-115")
   :tests (
    (:id "ALV-PROJ-115-POS" :kind :positive :status :scenario :fixture "resolved source outside approved roots" :expect :finding)
    (:id "ALV-PROJ-115-NEG" :kind :negative :status :scenario :fixture "source inside approved root" :expect :no-finding)
    (:id "ALV-PROJ-115-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-PROJ-116" :revision 1 :category :proj :volume :project
   :title "Search path collisions under target filesystem identity"
   :class :j :scope :project :requires (:manifest :load-graph :namespace)
   :applicability (:project-model-available) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Search path collisions under target filesystem identity" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-PROJ-116")
   :tests (
    (:id "ALV-PROJ-116-POS" :kind :positive :status :scenario :fixture "two sources differ only by case on case-insensitive target" :expect :finding)
    (:id "ALV-PROJ-116-NEG" :kind :negative :status :scenario :fixture "distinct canonical identities" :expect :no-finding)
    (:id "ALV-PROJ-116-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-001" :revision 1 :category :met :volume :project
   :title "Executable form count exceeds configured limit"
   :class :p :scope :function :requires (:source-spans :ast :policy :metrics)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-forms :type :positive-integer :default 60 :unit :forms :description "Maximum allowed forms; violation is strictly greater than threshold"))
   :message "Executable form count exceeds configured limit" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-001")
   :tests (
    (:id "ALV-MET-001-POS" :kind :positive :status :scenario :fixture "function has 61 executable forms with max 60" :expect :finding)
    (:id "ALV-MET-001-NEG" :kind :negative :status :scenario :fixture "function has 60" :expect :no-finding)
    (:id "ALV-MET-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-002" :revision 1 :category :met :volume :project
   :title "Normalized CFG cyclomatic complexity exceeds configured limit"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :metrics :cfg)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-cyclomatic :type :positive-integer :default 10 :unit :cfg-complexity :description "Maximum allowed cfg-complexity; violation is strictly greater than threshold"))
   :message "Normalized CFG cyclomatic complexity exceeds configured limit" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-002")
   :tests (
    (:id "ALV-MET-002-POS" :kind :positive :status :scenario :fixture "CFG M=11 with max 10" :expect :finding)
    (:id "ALV-MET-002-NEG" :kind :negative :status :scenario :fixture "CFG M=10" :expect :no-finding)
    (:id "ALV-MET-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-003" :revision 1 :category :met :volume :project
   :title "Executable nesting depth exceeds configured limit"
   :class :p :scope :function :requires (:source-spans :ast :policy :metrics)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-depth :type :positive-integer :default 4 :unit :levels :description "Maximum allowed levels; violation is strictly greater than threshold"))
   :message "Executable nesting depth exceeds configured limit" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-003")
   :tests (
    (:id "ALV-MET-003-POS" :kind :positive :status :scenario :fixture "five levels with max four" :expect :finding)
    (:id "ALV-MET-003-NEG" :kind :negative :status :scenario :fixture "four levels" :expect :no-finding)
    (:id "ALV-MET-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-004" :revision 1 :category :met :volume :project
   :title "Structural clone exceeds configured similarity/size threshold"
   :class :p :scope :function :requires (:source-spans :ast :policy :metrics)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:min-clone-forms :type :positive-integer :default 10 :unit :forms :description "Minimum clone length")
    (:min-similarity-percent :type :percent :default 100 :unit :percent :description "Minimum normalized similarity"))
   :message "Structural clone exceeds configured similarity/size threshold" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-004")
   :tests (
    (:id "ALV-MET-004-POS" :kind :positive :status :scenario :fixture "two normalized bodies identical above minimum" :expect :finding)
    (:id "ALV-MET-004-NEG" :kind :negative :status :scenario :fixture "short incidental idiom below minimum" :expect :no-finding)
    (:id "ALV-MET-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-005" :revision 1 :category :met :volume :project
   :title "Count of mutable globals exceeds project budget"
   :class :p :scope :project :requires (:code-flow :source-spans :ast :policy :metrics :bindings)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-globals :type :positive-integer :default 10 :unit :bindings :description "Maximum allowed bindings; violation is strictly greater than threshold"))
   :message "Count of mutable globals exceeds project budget" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-MET-005")
   :tests (
    (:id "ALV-MET-005-POS" :kind :positive :status :scenario :fixture "eleven globals with budget ten" :expect :finding)
    (:id "ALV-MET-005-NEG" :kind :negative :status :scenario :fixture "ten" :expect :no-finding)
    (:id "ALV-MET-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-101" :revision 1 :category :met :volume :project
   :title "Physical source line count exceeds configured limit"
   :class :p :scope :function :requires (:source-spans :ast :policy :metrics)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-lines :type :positive-integer :default 100 :unit :physical-lines :description "Maximum allowed physical-lines; violation is strictly greater than threshold"))
   :message "Physical source line count exceeds configured limit" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-101")
   :tests (
    (:id "ALV-MET-101-POS" :kind :positive :status :scenario :fixture "function span 101 lines with max 100" :expect :finding)
    (:id "ALV-MET-101-NEG" :kind :negative :status :scenario :fixture "100 lines" :expect :no-finding)
    (:id "ALV-MET-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-102" :revision 1 :category :met :volume :project
   :title "Logical executable line count exceeds configured limit"
   :class :p :scope :function :requires (:source-spans :ast :policy :metrics)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-logical-lines :type :positive-integer :default 20 :unit :executable-lines :description "Maximum allowed executable-lines; violation is strictly greater than threshold"))
   :message "Logical executable line count exceeds configured limit" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-102")
   :tests (
    (:id "ALV-MET-102-POS" :kind :positive :status :scenario :fixture "21 executable lines with max 20" :expect :finding)
    (:id "ALV-MET-102-NEG" :kind :negative :status :scenario :fixture "20 executable lines" :expect :no-finding)
    (:id "ALV-MET-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-103" :revision 1 :category :met :volume :project
   :title "Required parameter count exceeds configured limit"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :metrics :bindings)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-parameters :type :positive-integer :default 5 :unit :bindings :description "Maximum allowed bindings; violation is strictly greater than threshold"))
   :message "Required parameter count exceeds configured limit" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-103")
   :tests (
    (:id "ALV-MET-103-POS" :kind :positive :status :scenario :fixture "six required parameters with max five" :expect :finding)
    (:id "ALV-MET-103-NEG" :kind :negative :status :scenario :fixture "five" :expect :no-finding)
    (:id "ALV-MET-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-104" :revision 1 :category :met :volume :project
   :title "Slash-local count exceeds configured limit"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :metrics :bindings)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-locals :type :positive-integer :default 10 :unit :bindings :description "Maximum allowed bindings; violation is strictly greater than threshold"))
   :message "Slash-local count exceeds configured limit" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-104")
   :tests (
    (:id "ALV-MET-104-POS" :kind :positive :status :scenario :fixture "eleven locals with max ten" :expect :finding)
    (:id "ALV-MET-104-NEG" :kind :negative :status :scenario :fixture "ten" :expect :no-finding)
    (:id "ALV-MET-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-105" :revision 1 :category :met :volume :project
   :title "Distinct caller count exceeds configured coupling limit"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :metrics :call-graph)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-callers :type :positive-integer :default 8 :unit :callables :description "Maximum allowed callables; violation is strictly greater than threshold"))
   :message "Distinct caller count exceeds configured coupling limit" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-105")
   :tests (
    (:id "ALV-MET-105-POS" :kind :positive :status :scenario :fixture "nine known callers with max eight" :expect :finding)
    (:id "ALV-MET-105-NEG" :kind :negative :status :scenario :fixture "eight callers" :expect :no-finding)
    (:id "ALV-MET-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-106" :revision 1 :category :met :volume :project
   :title "Distinct direct callee count exceeds configured limit"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :metrics :call-graph)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-callees :type :positive-integer :default 8 :unit :callables :description "Maximum allowed callables; violation is strictly greater than threshold"))
   :message "Distinct direct callee count exceeds configured limit" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-106")
   :tests (
    (:id "ALV-MET-106-POS" :kind :positive :status :scenario :fixture "nine known callees with max eight" :expect :finding)
    (:id "ALV-MET-106-NEG" :kind :negative :status :scenario :fixture "eight callees" :expect :no-finding)
    (:id "ALV-MET-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-107" :revision 1 :category :met :volume :project
   :title "Modeled exit count exceeds configured limit"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :metrics :cfg)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-exits :type :positive-integer :default 4 :unit :cfg-exits :description "Maximum allowed cfg-exits; violation is strictly greater than threshold"))
   :message "Modeled exit count exceeds configured limit" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-107")
   :tests (
    (:id "ALV-MET-107-POS" :kind :positive :status :scenario :fixture "five CFG exits with max four" :expect :finding)
    (:id "ALV-MET-107-NEG" :kind :negative :status :scenario :fixture "four exits" :expect :no-finding)
    (:id "ALV-MET-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-108" :revision 1 :category :met :volume :project
   :title "Known maximum acyclic call depth exceeds configured limit"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :metrics :call-graph)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-call-depth :type :positive-integer :default 5 :unit :call-edges :description "Maximum allowed call-edges; violation is strictly greater than threshold"))
   :message "Known maximum acyclic call depth exceeds configured limit" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-108")
   :tests (
    (:id "ALV-MET-108-POS" :kind :positive :status :scenario :fixture "chain depth six with max five" :expect :finding)
    (:id "ALV-MET-108-NEG" :kind :negative :status :scenario :fixture "depth five" :expect :no-finding)
    (:id "ALV-MET-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-109" :revision 1 :category :met :volume :project
   :title "Module size exceeds configured metric limit"
   :class :p :scope :project :requires (:source-spans :ast :policy :metrics)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-definitions :type :positive-integer :default 100 :unit :definitions :description "Maximum allowed definitions; violation is strictly greater than threshold"))
   :message "Module size exceeds configured metric limit" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-MET-109")
   :tests (
    (:id "ALV-MET-109-POS" :kind :positive :status :scenario :fixture "module has 101 definitions with max 100" :expect :finding)
    (:id "ALV-MET-109-NEG" :kind :negative :status :scenario :fixture "100 definitions" :expect :no-finding)
    (:id "ALV-MET-109-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-110" :revision 1 :category :met :volume :project
   :title "Redundant pure computation repeated with same reaching operands"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :metrics :effects :def-use :cfg :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:cost-policy :type :contract-ref :default :required :unit :none :description "Cost classes for repeated expressions"))
   :message "Redundant pure computation repeated with same reaching operands" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-110")
   :tests (
    (:id "ALV-MET-110-POS" :kind :positive :status :scenario :fixture "same costly pure expression twice on path with no changes" :expect :finding)
    (:id "ALV-MET-110-NEG" :kind :negative :status :scenario :fixture "operand changed between computations" :expect :no-finding)
    (:id "ALV-MET-110-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-111" :revision 1 :category :met :volume :project
   :title "Nested linear traversal violates configured complexity heuristic"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :metrics :cfg :def-use :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:complexity-policy :type :contract-ref :default :required :unit :none :description "Traversal cost heuristic and limits"))
   :message "Nested linear traversal violates configured complexity heuristic" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-111")
   :tests (
    (:id "ALV-MET-111-POS" :kind :positive :status :scenario :fixture "linear lookup inside loop over another collection" :expect :finding)
    (:id "ALV-MET-111-NEG" :kind :negative :status :scenario :fixture "preindexed lookup with verified contract" :expect :no-finding)
    (:id "ALV-MET-111-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-112" :revision 1 :category :met :volume :project
   :title "Distinct free dynamic dependencies exceed function budget"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :metrics :call-graph)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-dynamic-dependencies :type :positive-integer :default 3 :unit :bindings :description "Maximum allowed bindings; violation is strictly greater than threshold"))
   :message "Distinct free dynamic dependencies exceed function budget" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-112")
   :tests (
    (:id "ALV-MET-112-POS" :kind :positive :status :scenario :fixture "four undeclared dependencies with maximum three" :expect :finding)
    (:id "ALV-MET-112-NEG" :kind :negative :status :scenario :fixture "three" :expect :no-finding)
    (:id "ALV-MET-112-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-113" :revision 1 :category :met :volume :project
   :title "Distinct effect categories exceed role budget"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :metrics :effects)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-effect-categories :type :positive-integer :default 3 :unit :categories :description "Maximum allowed categories; violation is strictly greater than threshold"))
   :message "Distinct effect categories exceed role budget" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-MET-113")
   :tests (
    (:id "ALV-MET-113-POS" :kind :positive :status :scenario :fixture "four effect categories with max three" :expect :finding)
    (:id "ALV-MET-113-NEG" :kind :negative :status :scenario :fixture "three" :expect :no-finding)
    (:id "ALV-MET-113-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-MET-114" :revision 1 :category :met :volume :project
   :title "Unresolved call-site fraction exceeds project threshold"
   :class :p :scope :project :requires (:code-flow :source-spans :ast :policy :metrics :call-graph)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-unresolved-percent :type :percent :default 20 :unit :percent :description "Maximum allowed percent; violation is strictly greater than threshold"))
   :message "Unresolved call-site fraction exceeds project threshold" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-MET-114")
   :tests (
    (:id "ALV-MET-114-POS" :kind :positive :status :scenario :fixture "3 unresolved of 10 with max 20 percent" :expect :finding)
    (:id "ALV-MET-114-NEG" :kind :negative :status :scenario :fixture "2 of 10" :expect :no-finding)
    (:id "ALV-MET-114-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-STYLE-001" :revision 1 :category :style :volume :project
   :title "Identifier shorter than configured role minimum"
   :class :p :scope :form :requires (:code-flow :source-spans :ast :policy :formatting :bindings)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:min-name-length :type :nonnegative-integer :default 3 :unit :characters :description "Minimum canonical name length")
    (:allowed-names :type :string-list :default () :unit :names :description "Permitted short names"))
   :message "Identifier shorter than configured role minimum" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-STYLE-001")
   :tests (
    (:id "ALV-STYLE-001-POS" :kind :positive :status :scenario :fixture "local name has two characters with minimum three and no allowance" :expect :finding)
    (:id "ALV-STYLE-001-NEG" :kind :negative :status :scenario :fixture "three characters or approved index name" :expect :no-finding)
    (:id "ALV-STYLE-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-STYLE-002" :revision 1 :category :style :volume :project
   :title "Literal violates named-constant policy in configured context"
   :class :p :scope :form :requires (:source-spans :ast :policy :formatting :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:literal-policy :type :contract-ref :default :required :unit :none :description "Contexts and literals requiring names"))
   :message "Literal violates named-constant policy in configured context" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-STYLE-002")
   :tests (
    (:id "ALV-STYLE-002-POS" :kind :positive :status :scenario :fixture "unnamed project-specific threshold number" :expect :finding)
    (:id "ALV-STYLE-002-NEG" :kind :negative :status :scenario :fixture "declared named constant" :expect :no-finding)
    (:id "ALV-STYLE-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-STYLE-003" :revision 1 :category :style :volume :project
   :title "Declarations violate explicit ordering convention"
   :class :p :scope :form :requires (:code-flow :source-spans :ast :policy :formatting :bindings :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:ordering-policy :type :contract-ref :default :required :unit :none :description "Declaration ordering convention"))
   :message "Declarations violate explicit ordering convention" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-STYLE-003")
   :tests (
    (:id "ALV-STYLE-003-POS" :kind :positive :status :scenario :fixture "local list unordered where sorted order required" :expect :finding)
    (:id "ALV-STYLE-003-NEG" :kind :negative :status :scenario :fixture "ordered list" :expect :no-finding)
    (:id "ALV-STYLE-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-STYLE-101" :revision 1 :category :style :volume :project
   :title "Function/file prefix violates configured project naming policy"
   :class :p :scope :form :requires (:code-flow :source-spans :ast :policy :formatting :bindings :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:prefix-policy :type :contract-ref :default :required :unit :none :description "Module/file/name prefix scheme"))
   :message "Function/file prefix violates configured project naming policy" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-STYLE-101")
   :tests (
    (:id "ALV-STYLE-101-POS" :kind :positive :status :scenario :fixture "export name lacks module prefix" :expect :finding)
    (:id "ALV-STYLE-101-NEG" :kind :negative :status :scenario :fixture "export matches prefix" :expect :no-finding)
    (:id "ALV-STYLE-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-STYLE-102" :revision 1 :category :style :volume :project
   :title "Required documentation absent"
   :class :p :scope :form :requires (:source-spans :ast :policy :formatting :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:documentation-policy :type :contract-ref :default :required :unit :none :description "Entities and documentation required"))
   :message "Required documentation absent" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-STYLE-102")
   :tests (
    (:id "ALV-STYLE-102-POS" :kind :positive :status :scenario :fixture "public function lacks required contract comment" :expect :finding)
    (:id "ALV-STYLE-102-NEG" :kind :negative :status :scenario :fixture "documented function" :expect :no-finding)
    (:id "ALV-STYLE-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-STYLE-103" :revision 1 :category :style :volume :project
   :title "Indentation violates configured formatting rule"
   :class :p :scope :file :requires (:source-spans :ast :policy :formatting :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:indentation-policy :type :contract-ref :default :required :unit :none :description "Indentation rules and tab policy"))
   :message "Indentation violates configured formatting rule" :anchor "Source identity or relevant source span"
   :references ("catalogue@c0be72cd:ALV-STYLE-103")
   :tests (
    (:id "ALV-STYLE-103-POS" :kind :positive :status :scenario :fixture "misindented body under chosen style" :expect :finding)
    (:id "ALV-STYLE-103-NEG" :kind :negative :status :scenario :fixture "consistent indentation" :expect :no-finding)
    (:id "ALV-STYLE-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-STYLE-104" :revision 1 :category :style :volume :project
   :title "Line exceeds configured maximum width"
   :class :p :scope :file :requires (:source-spans :ast :policy :formatting)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-columns :type :positive-integer :default 80 :unit :columns :description "Maximum columns, tab/display width per formatting policy"))
   :message "Line exceeds configured maximum width" :anchor "Source identity or relevant source span"
   :references ("catalogue@c0be72cd:ALV-STYLE-104")
   :tests (
    (:id "ALV-STYLE-104-POS" :kind :positive :status :scenario :fixture "81 columns with max 80" :expect :finding)
    (:id "ALV-STYLE-104-NEG" :kind :negative :status :scenario :fixture "80 columns" :expect :no-finding)
    (:id "ALV-STYLE-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-STYLE-105" :revision 1 :category :style :volume :project
   :title "Trailing whitespace forbidden by style policy"
   :class :p :scope :file :requires (:source-spans :ast :policy :formatting)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ()
   :message "Trailing whitespace forbidden by style policy" :anchor "Source identity or relevant source span"
   :references ("catalogue@c0be72cd:ALV-STYLE-105")
   :tests (
    (:id "ALV-STYLE-105-POS" :kind :positive :status :scenario :fixture "line ends in spaces" :expect :finding)
    (:id "ALV-STYLE-105-NEG" :kind :negative :status :scenario :fixture "no trailing whitespace" :expect :no-finding)
    (:id "ALV-STYLE-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-STYLE-106" :revision 1 :category :style :volume :project
   :title "Required final newline absent"
   :class :p :scope :file :requires (:source-spans :ast :policy :formatting)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ()
   :message "Required final newline absent" :anchor "Source identity or relevant source span"
   :references ("catalogue@c0be72cd:ALV-STYLE-106")
   :tests (
    (:id "ALV-STYLE-106-POS" :kind :positive :status :scenario :fixture "nonempty source ends before newline" :expect :finding)
    (:id "ALV-STYLE-106-NEG" :kind :negative :status :scenario :fixture "terminal newline present" :expect :no-finding)
    (:id "ALV-STYLE-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-STYLE-107" :revision 1 :category :style :volume :project
   :title "Repeated literal exceeds configured repetition threshold"
   :class :p :scope :form :requires (:source-spans :ast :policy :formatting :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-repetitions :type :positive-integer :default 2 :unit :occurrences :description "Maximum repeated nontrivial literal occurrences")
    (:literal-policy :type :contract-ref :default :required :unit :none :description "Scope and exclusions for repeated literal counting"))
   :message "Repeated literal exceeds configured repetition threshold" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-STYLE-107")
   :tests (
    (:id "ALV-STYLE-107-POS" :kind :positive :status :scenario :fixture "same nontrivial literal three times with max two" :expect :finding)
    (:id "ALV-STYLE-107-NEG" :kind :negative :status :scenario :fixture "shared named value" :expect :no-finding)
    (:id "ALV-STYLE-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-STYLE-108" :revision 1 :category :style :volume :project
   :title "Condition expression exceeds configured local complexity limit"
   :class :p :scope :form :requires (:source-spans :ast :policy :formatting)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:max-boolean-operands :type :positive-integer :default 4 :unit :operands :description "Maximum boolean operands in predicate"))
   :message "Condition expression exceeds configured local complexity limit" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-STYLE-108")
   :tests (
    (:id "ALV-STYLE-108-POS" :kind :positive :status :scenario :fixture "predicate with five boolean operands above limit" :expect :finding)
    (:id "ALV-STYLE-108-NEG" :kind :negative :status :scenario :fixture "predicate within limit" :expect :no-finding)
    (:id "ALV-STYLE-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-STYLE-109" :revision 1 :category :style :volume :project
   :title "Noncanonical idiom prohibited by a verified style pattern"
   :class :p :scope :form :requires (:source-spans :ast :policy :formatting :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:idiom-policy :type :contract-ref :default :required :unit :none :description "Verified banned syntax patterns"))
   :message "Noncanonical idiom prohibited by a verified style pattern" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-STYLE-109")
   :tests (
    (:id "ALV-STYLE-109-POS" :kind :positive :status :scenario :fixture "explicit configured pattern matched in code position" :expect :finding)
    (:id "ALV-STYLE-109-NEG" :kind :negative :status :scenario :fixture "canonical allowed form or quoted data" :expect :no-finding)
    (:id "ALV-STYLE-109-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-STYLE-110" :revision 1 :category :style :volume :project
   :title "Comment looks like disabled executable code under opt-in heuristic"
   :class :p :scope :file :requires (:source-spans :ast :policy :formatting)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :info :possible :info :unresolved :off) :profiles ("maintainability") :waiver :policy
   :parameters ((:min-comment-lines :type :positive-integer :default 5 :unit :physical-lines :description "Minimum contiguous comment lines for heuristic"))
   :message "Comment looks like disabled executable code under opt-in heuristic" :anchor "Source identity or relevant source span"
   :references ("catalogue@c0be72cd:ALV-STYLE-110")
   :tests (
    (:id "ALV-STYLE-110-POS" :kind :positive :status :scenario :fixture "large commented-out function body" :expect :finding)
    (:id "ALV-STYLE-110-NEG" :kind :negative :status :scenario :fixture "ordinary prose comment" :expect :no-finding)
    (:id "ALV-STYLE-110-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-001" :revision 2 :category :sec :volume :project
   :title "Untrusted data reaches executable evaluation sink without trust refinement"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :policy :taint :effects :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:trust-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Untrusted data reaches executable evaluation sink without trust refinement" :anchor "Offending token, form or invocation"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: TEXTEVAL" "AutoLISP Spec 0.14.87 / Function Entry: ACET-SS-SORT" "catalogue@c0be72cd:ALV-SEC-001")
   :tests (
    (:id "ALV-SEC-001-POS" :kind :positive :status :scenario :fixture "external text parsed then EVAL receives result; also an untrusted expression string reaches a verified TEXTEVAL-enabled command text prompt" :expect :finding)
    (:id "ALV-SEC-001-NEG" :kind :negative :status :scenario :fixture "parse and validate as data without execution; verified literal text prompt with TEXTEVAL off" :expect :no-finding)
    (:id "ALV-SEC-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-002" :revision 1 :category :sec :volume :project
   :title "Untrusted pathname escapes intended filesystem root"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :policy :taint :effects :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:trust-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Untrusted pathname escapes intended filesystem root" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-002")
   :tests (
    (:id "ALV-SEC-002-POS" :kind :positive :status :scenario :fixture "user pathname reaches file write outside approved root" :expect :finding)
    (:id "ALV-SEC-002-NEG" :kind :negative :status :scenario :fixture "canonicalized confined path" :expect :no-finding)
    (:id "ALV-SEC-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-003" :revision 1 :category :sec :volume :project
   :title "Literal secret matches configured credential detector"
   :class :p :scope :invocation :requires (:source-spans :ast :policy :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:credential-detectors :type :contract-ref :default :required :unit :none :description "Secret detector patterns with redaction requirements"))
   :message "Literal secret matches configured credential detector" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-003")
   :tests (
    (:id "ALV-SEC-003-POS" :kind :positive :status :scenario :fixture "synthetic test credential in assignment with matching pattern" :expect :finding)
    (:id "ALV-SEC-003-NEG" :kind :negative :status :scenario :fixture "reference to approved secret store" :expect :no-finding)
    (:id "ALV-SEC-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-004" :revision 1 :category :sec :volume :project
   :title "External data exceeds required validated type/schema"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :policy :taint :effects :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:input-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "External data exceeds required validated type/schema" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-004")
   :tests (
    (:id "ALV-SEC-004-POS" :kind :positive :status :scenario :fixture "unvalidated external decoded object reaches trusted domain boundary" :expect :finding)
    (:id "ALV-SEC-004-NEG" :kind :negative :status :scenario :fixture "schema validated before crossing" :expect :no-finding)
    (:id "ALV-SEC-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-005" :revision 1 :category :sec :volume :project
   :title "Reflective operation forbidden by restricted subset"
   :class :p :scope :invocation :requires (:source-spans :ast :policy :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("assurance") :waiver :policy
   :parameters ((:restricted-subset :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Reflective operation forbidden by restricted subset" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-005")
   :tests (
    (:id "ALV-SEC-005-POS" :kind :positive :status :scenario :fixture "EVAL in profile disallowing reflection" :expect :finding)
    (:id "ALV-SEC-005-NEG" :kind :negative :status :scenario :fixture "ordinary explicitly resolved computation" :expect :no-finding)
    (:id "ALV-SEC-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-006" :revision 1 :category :sec :volume :project
   :title "Required precondition contract missing"
   :class :p :scope :function :requires (:source-spans :ast :policy :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("assurance") :waiver :policy
   :parameters ((:contract-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Required precondition contract missing" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-SEC-006")
   :tests (
    (:id "ALV-SEC-006-POS" :kind :positive :status :scenario :fixture "public routine lacks mandated precondition" :expect :finding)
    (:id "ALV-SEC-006-NEG" :kind :negative :status :scenario :fixture "required precondition declared" :expect :no-finding)
    (:id "ALV-SEC-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-101" :revision 1 :category :sec :volume :project
   :title "Untrusted value controls executable load target"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :policy :taint :effects :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:trust-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Untrusted value controls executable load target" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-101")
   :tests (
    (:id "ALV-SEC-101-POS" :kind :positive :status :scenario :fixture "input-derived filename passed to LOAD without allowlist" :expect :finding)
    (:id "ALV-SEC-101-NEG" :kind :negative :status :scenario :fixture "resolution constrained to approved code origins" :expect :no-finding)
    (:id "ALV-SEC-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-102" :revision 1 :category :sec :volume :project
   :title "Untrusted value controls external process invocation"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :policy :taint :effects :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:trust-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Untrusted value controls external process invocation" :anchor "Offending token, form or invocation"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: DOS_COMMAND" "catalogue@c0be72cd:ALV-SEC-102")
   :tests (
    (:id "ALV-SEC-102-POS" :kind :positive :status :scenario :fixture "external string forms interpreter argument without validated contract" :expect :finding)
    (:id "ALV-SEC-102-NEG" :kind :negative :status :scenario :fixture "fixed executable and approved argument schema" :expect :no-finding)
    (:id "ALV-SEC-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-103" :revision 1 :category :sec :volume :project
   :title "Untrusted value controls command identity or command-control token without trust refinement"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :policy :taint :effects :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:trust-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Untrusted value controls command identity or command-control token without trust refinement" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-103")
   :tests (
    (:id "ALV-SEC-103-POS" :kind :positive :status :scenario :fixture "external text used as command-name token without validation" :expect :finding)
    (:id "ALV-SEC-103-NEG" :kind :negative :status :scenario :fixture "allowlisted command identity and validated argument roles" :expect :no-finding)
    (:id "ALV-SEC-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-104" :revision 1 :category :sec :volume :project
   :title "Untrusted value reaches executable DCL action string"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :policy :taint :effects :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:trust-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Untrusted value reaches executable DCL action string" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-104")
   :tests (
    (:id "ALV-SEC-104-POS" :kind :positive :status :scenario :fixture "external data interpolated into ACTION_TILE code" :expect :finding)
    (:id "ALV-SEC-104-NEG" :kind :negative :status :scenario :fixture "fixed action code and separate validated data" :expect :no-finding)
    (:id "ALV-SEC-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-105" :revision 1 :category :sec :volume :project
   :title "File deletion or overwrite violates explicit authorization policy"
   :class :p :scope :invocation :requires (:source-spans :ast :policy :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:filesystem-policy :type :contract-ref :default :required :unit :none :description "Allowed write and deletion roots"))
   :message "File deletion or overwrite violates explicit authorization policy" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-105")
   :tests (
    (:id "ALV-SEC-105-POS" :kind :positive :status :scenario :fixture "delete target outside allowed write set" :expect :finding)
    (:id "ALV-SEC-105-NEG" :kind :negative :status :scenario :fixture "authorized scoped operation" :expect :no-finding)
    (:id "ALV-SEC-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-106" :revision 1 :category :sec :volume :project
   :title "Trust enforcement setting weakened contrary to target security policy"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :policy :taint :effects :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:trust-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Trust enforcement setting weakened contrary to target security policy" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-106")
   :tests (
    (:id "ALV-SEC-106-POS" :kind :positive :status :scenario :fixture "known security setting lowered below project minimum" :expect :finding)
    (:id "ALV-SEC-106-NEG" :kind :negative :status :scenario :fixture "policy-compliant setting retained" :expect :no-finding)
    (:id "ALV-SEC-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-107" :revision 1 :category :sec :volume :project
   :title "Executable trust roots expanded to unapproved location"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :policy :taint :effects :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:trust-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Executable trust roots expanded to unapproved location" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-107")
   :tests (
    (:id "ALV-SEC-107-POS" :kind :positive :status :scenario :fixture "append unapproved directory to trusted root setting" :expect :finding)
    (:id "ALV-SEC-107-NEG" :kind :negative :status :scenario :fixture "install within already approved location" :expect :no-finding)
    (:id "ALV-SEC-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-108" :revision 1 :category :sec :volume :project
   :title "Sensitive value reaches logging sink without redaction"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :policy :taint :effects :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:trust-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Sensitive value reaches logging sink without redaction" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-108")
   :tests (
    (:id "ALV-SEC-108-POS" :kind :positive :status :scenario :fixture "credential value sent to log" :expect :finding)
    (:id "ALV-SEC-108-NEG" :kind :negative :status :scenario :fixture "redacted marker logged" :expect :no-finding)
    (:id "ALV-SEC-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-109" :revision 1 :category :sec :volume :project
   :title "External data exceeds required size/resource budget"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :policy :taint :effects :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:resource-budget :type :contract-ref :default :required :unit :none :description "Per input schema resource limits"))
   :message "External data exceeds required size/resource budget" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-109")
   :tests (
    (:id "ALV-SEC-109-POS" :kind :positive :status :scenario :fixture "unbounded user collection allocated despite declared limit" :expect :finding)
    (:id "ALV-SEC-109-NEG" :kind :negative :status :scenario :fixture "length checked before allocation" :expect :no-finding)
    (:id "ALV-SEC-109-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-110" :revision 1 :category :sec :volume :project
   :title "Nondeterministic operation forbidden by restricted subset"
   :class :p :scope :invocation :requires (:source-spans :ast :policy :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("assurance") :waiver :policy
   :parameters ((:restricted-subset :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Nondeterministic operation forbidden by restricted subset" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-110")
   :tests (
    (:id "ALV-SEC-110-POS" :kind :positive :status :scenario :fixture "random or clock primitive in deterministic profile" :expect :finding)
    (:id "ALV-SEC-110-NEG" :kind :negative :status :scenario :fixture "deterministic input argument" :expect :no-finding)
    (:id "ALV-SEC-110-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-111" :revision 1 :category :sec :volume :project
   :title "Mutation forbidden by restricted subset"
   :class :p :scope :invocation :requires (:source-spans :ast :policy :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("assurance") :waiver :policy
   :parameters ((:restricted-subset :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Mutation forbidden by restricted subset" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-111")
   :tests (
    (:id "ALV-SEC-111-POS" :kind :positive :status :scenario :fixture "destructive host update in immutable profile" :expect :finding)
    (:id "ALV-SEC-111-NEG" :kind :negative :status :scenario :fixture "functional result construction" :expect :no-finding)
    (:id "ALV-SEC-111-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-112" :revision 1 :category :sec :volume :project
   :title "Required postcondition contract missing"
   :class :p :scope :function :requires (:source-spans :ast :policy :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("assurance") :waiver :policy
   :parameters ((:contract-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Required postcondition contract missing" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-SEC-112")
   :tests (
    (:id "ALV-SEC-112-POS" :kind :positive :status :scenario :fixture "public routine lacks mandated postcondition" :expect :finding)
    (:id "ALV-SEC-112-NEG" :kind :negative :status :scenario :fixture "required postcondition declared" :expect :no-finding)
    (:id "ALV-SEC-112-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-113" :revision 1 :category :sec :volume :project
   :title "Required loop invariant missing"
   :class :p :scope :invocation :requires (:source-spans :ast :policy :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:contract-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Required loop invariant missing" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-113")
   :tests (
    (:id "ALV-SEC-113-POS" :kind :positive :status :scenario :fixture "loop in assurance subset lacks invariant" :expect :finding)
    (:id "ALV-SEC-113-NEG" :kind :negative :status :scenario :fixture "declared invariant" :expect :no-finding)
    (:id "ALV-SEC-113-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-114" :revision 1 :category :sec :volume :project
   :title "Required contract obligation cannot be established"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :policy :taint :effects :proof-obligations :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("assurance") :waiver :policy
   :parameters ((:contract-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Required contract obligation cannot be established" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEC-114")
   :tests (
    (:id "ALV-SEC-114-POS" :kind :positive :status :scenario :fixture "reachable call argument not proven to satisfy precondition" :expect :finding)
    (:id "ALV-SEC-114-NEG" :kind :negative :status :scenario :fixture "guard or proof establishes precondition" :expect :no-finding)
    (:id "ALV-SEC-114-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEC-115" :revision 1 :category :sec :volume :project
   :title "Strict dialect assumed to enforce blocking of untrusted code loads"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values :policy :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract :required-parameters-resolved :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:trust-policy :type :contract-ref :default :required :unit :none :description "Named project policy requiring blocking of untrusted code"))
   :message "Strict dialect assumed to enforce blocking of untrusted code loads" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SECURELOAD")
   :tests (
    (:id "ALV-SEC-115-POS" :kind :positive :status :scenario :fixture "clautolisp strict documented SECURELOAD default 1 warns and proceeds; explicit security policy requires blocking untrusted load" :expect :finding)
    (:id "ALV-SEC-115-NEG" :kind :negative :status :scenario :fixture "Require verified blocking configuration 2 and approved trust model; strict portability alone is not hardening" :expect :no-finding)
    (:id "ALV-SEC-115-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
))
