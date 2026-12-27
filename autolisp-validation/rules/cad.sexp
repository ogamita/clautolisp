;; ALV registry volume; data only, edit this file then regenerate docs.
(:alv-rules :schema 1 :volume :cad :rules (
  (:id "ALV-EFF-001" :revision 1 :category :eff :volume :cad
   :title "Command dispatch directly violates declared function role"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :effects :roles :project-contracts)
   :applicability (:source-available :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:allowed-roles :type :string-list :default ("command-entry" "cad-adapter") :unit :roles :description "Roles allowed to dispatch commands"))
   :message "Command dispatch directly violates declared function role" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-EFF-001")
   :tests (
    (:id "ALV-EFF-001-POS" :kind :positive :status :scenario :fixture "pure geometry routine calls COMMAND" :expect :finding)
    (:id "ALV-EFF-001-NEG" :kind :negative :status :scenario :fixture "command allowed in designated adapter" :expect :no-finding)
    (:id "ALV-EFF-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-EFF-002" :revision 1 :category :eff :volume :cad
   :title "Calculation role performs interactive input/output"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :effects :roles :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:role-effects :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Calculation role performs interactive input/output" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-EFF-002")
   :tests (
    (:id "ALV-EFF-002-POS" :kind :positive :status :scenario :fixture "geometry helper calls GETPOINT or PROMPT" :expect :finding)
    (:id "ALV-EFF-002-NEG" :kind :negative :status :scenario :fixture "input/output confined to controller" :expect :no-finding)
    (:id "ALV-EFF-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-EFF-003" :revision 1 :category :eff :volume :cad
   :title "Declared pure function observes nonpermitted mutable state"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :effects :roles :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:purity-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Declared pure function observes nonpermitted mutable state" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-EFF-003")
   :tests (
    (:id "ALV-EFF-003-POS" :kind :positive :status :scenario :fixture "pure function reads current sysvar" :expect :finding)
    (:id "ALV-EFF-003-NEG" :kind :negative :status :scenario :fixture "pure function uses parameter" :expect :no-finding)
    (:id "ALV-EFF-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-EFF-004" :revision 1 :category :eff :volume :cad
   :title "Shared global channel violates architecture"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :effects :roles :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:layer-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Shared global channel violates architecture" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-EFF-004")
   :tests (
    (:id "ALV-EFF-004-POS" :kind :positive :status :scenario :fixture "unrelated components communicate via forbidden mutable global" :expect :finding)
    (:id "ALV-EFF-004-NEG" :kind :negative :status :scenario :fixture "explicit data parameter" :expect :no-finding)
    (:id "ALV-EFF-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-EFF-005" :revision 1 :category :eff :volume :cad
   :title "External effect prohibited by explicit capability policy"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :effects :roles :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:capability-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "External effect prohibited by explicit capability policy" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-EFF-005")
   :tests (
    (:id "ALV-EFF-005-POS" :kind :positive :status :scenario :fixture "process launch in restricted profile" :expect :finding)
    (:id "ALV-EFF-005-NEG" :kind :negative :status :scenario :fixture "approved effect in permitted role" :expect :no-finding)
    (:id "ALV-EFF-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-EFF-101" :revision 1 :category :eff :volume :cad
   :title "Transitive command dispatch violates declared function role"
   :class :f :scope :function :requires (:code-flow :source-spans :cfg :abstract-values :effects :roles :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:allowed-roles :type :string-list :default ("command-entry" "cad-adapter") :unit :roles :description "Roles allowed to have transitive command effect"))
   :message "Transitive command dispatch violates declared function role" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-EFF-101")
   :tests (
    (:id "ALV-EFF-101-POS" :kind :positive :status :scenario :fixture "geometry routine calls helper that dispatches" :expect :finding)
    (:id "ALV-EFF-101-NEG" :kind :negative :status :scenario :fixture "helper performs calculation only" :expect :no-finding)
    (:id "ALV-EFF-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-EFF-102" :revision 1 :category :eff :volume :cad
   :title "Calculation role performs drawing mutation"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :effects :roles :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:role-effects :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Calculation role performs drawing mutation" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-EFF-102")
   :tests (
    (:id "ALV-EFF-102-POS" :kind :positive :status :scenario :fixture "distance routine calls ENTMOD" :expect :finding)
    (:id "ALV-EFF-102-NEG" :kind :negative :status :scenario :fixture "mutation confined to adapter" :expect :no-finding)
    (:id "ALV-EFF-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-EFF-103" :revision 1 :category :eff :volume :cad
   :title "Calculation role performs external I/O"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :effects :roles :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:role-effects :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Calculation role performs external I/O" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-EFF-103")
   :tests (
    (:id "ALV-EFF-103-POS" :kind :positive :status :scenario :fixture "pure formula writes report file" :expect :finding)
    (:id "ALV-EFF-103-NEG" :kind :negative :status :scenario :fixture "orchestrator writes computed report" :expect :no-finding)
    (:id "ALV-EFF-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-EFF-104" :revision 1 :category :eff :volume :cad
   :title "Declared pure function mutates nonlocal state"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :effects :roles :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:purity-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Declared pure function mutates nonlocal state" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-EFF-104")
   :tests (
    (:id "ALV-EFF-104-POS" :kind :positive :status :scenario :fixture "pure function assigns global" :expect :finding)
    (:id "ALV-EFF-104-NEG" :kind :negative :status :scenario :fixture "pure function assigns own local" :expect :no-finding)
    (:id "ALV-EFF-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-EFF-105" :revision 1 :category :eff :volume :cad
   :title "Declared pure function observes nondeterministic value"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :effects :roles :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:purity-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Declared pure function observes nondeterministic value" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-EFF-105")
   :tests (
    (:id "ALV-EFF-105-POS" :kind :positive :status :scenario :fixture "pure function reads clock" :expect :finding)
    (:id "ALV-EFF-105-NEG" :kind :negative :status :scenario :fixture "clock value passed as argument" :expect :no-finding)
    (:id "ALV-EFF-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-EFF-106" :revision 1 :category :eff :volume :cad
   :title "Purity cannot be established because reachable effect unknown"
   :class :f :scope :function :requires (:code-flow :source-spans :cfg :abstract-values :effects :roles :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:purity-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Purity cannot be established because reachable effect unknown" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-EFF-106")
   :tests (
    (:id "ALV-EFF-106-POS" :kind :positive :status :scenario :fixture "pure routine invokes contractless external helper" :expect :finding)
    (:id "ALV-EFF-106-NEG" :kind :negative :status :scenario :fixture "helper has verified pure summary" :expect :no-finding)
    (:id "ALV-EFF-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-EFF-107" :revision 1 :category :eff :volume :cad
   :title "Load-time effect violates project bootstrap policy"
   :class :p :scope :project :requires (:code-flow :source-spans :ast :policy :effects :roles :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:bootstrap-policy :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Load-time effect violates project bootstrap policy" :anchor "Relevant manifest entry, dependency edge or project identity"
   :references ("catalogue@c0be72cd:ALV-EFF-107")
   :tests (
    (:id "ALV-EFF-107-POS" :kind :positive :status :scenario :fixture "top-level command dispatch or prompt forbidden by policy" :expect :finding)
    (:id "ALV-EFF-107-NEG" :kind :negative :status :scenario :fixture "top-level definition only" :expect :no-finding)
    (:id "ALV-EFF-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-EFF-108" :revision 1 :category :eff :volume :cad
   :title "Ambient environment dependency missing from contract"
   :class :p :scope :function :requires (:code-flow :source-spans :ast :policy :effects :roles :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:environment-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Ambient environment dependency missing from contract" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-EFF-108")
   :tests (
    (:id "ALV-EFF-108-POS" :kind :positive :status :scenario :fixture "computation reads undocumented environment setting" :expect :finding)
    (:id "ALV-EFF-108-NEG" :kind :negative :status :scenario :fixture "declared environment input" :expect :no-finding)
    (:id "ALV-EFF-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-001" :revision 1 :category :res :volume :cad
   :title "Owned file descriptor not closed on feasible exit"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Owned file descriptor not closed on feasible exit" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-001")
   :tests (
    (:id "ALV-RES-001-POS" :kind :positive :status :scenario :fixture "open succeeds then early return leaks descriptor" :expect :finding)
    (:id "ALV-RES-001-NEG" :kind :negative :status :scenario :fixture "close on all owning exits" :expect :no-finding)
    (:id "ALV-RES-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-002" :revision 1 :category :res :volume :cad
   :title "Successfully loaded dialog resource not unloaded"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts :dcl-tiles)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Successfully loaded dialog resource not unloaded" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-002")
   :tests (
    (:id "ALV-RES-002-POS" :kind :positive :status :scenario :fixture "LOAD_DIALOG succeeds then return without UNLOAD_DIALOG" :expect :finding)
    (:id "ALV-RES-002-NEG" :kind :negative :status :scenario :fixture "unload on all owning exits" :expect :no-finding)
    (:id "ALV-RES-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-003" :revision 1 :category :res :volume :cad
   :title "Owned COM reference leaks under target ownership contract"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Owned COM reference leaks under target ownership contract" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-003")
   :tests (
    (:id "ALV-RES-003-POS" :kind :positive :status :scenario :fixture "acquired reference retained with no release" :expect :finding)
    (:id "ALV-RES-003-NEG" :kind :negative :status :scenario :fixture "release or declared ownership transfer" :expect :no-finding)
    (:id "ALV-RES-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-004" :revision 1 :category :res :volume :cad
   :title "Owned temporary file survives required cleanup"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Owned temporary file survives required cleanup" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-004")
   :tests (
    (:id "ALV-RES-004-POS" :kind :positive :status :scenario :fixture "temp file created then error exits without deletion" :expect :finding)
    (:id "ALV-RES-004-NEG" :kind :negative :status :scenario :fixture "delete on all owning exits" :expect :no-finding)
    (:id "ALV-RES-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-101" :revision 1 :category :res :volume :cad
   :title "File operation uses descriptor after closure"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "File operation uses descriptor after closure" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-101")
   :tests (
    (:id "ALV-RES-101-POS" :kind :positive :status :scenario :fixture "WRITE-LINE after CLOSE" :expect :finding)
    (:id "ALV-RES-101-NEG" :kind :negative :status :scenario :fixture "write before close" :expect :no-finding)
    (:id "ALV-RES-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-102" :revision 1 :category :res :volume :cad
   :title "File descriptor closed more than once"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "File descriptor closed more than once" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-102")
   :tests (
    (:id "ALV-RES-102-POS" :kind :positive :status :scenario :fixture "two CLOSE calls on same live acquisition" :expect :finding)
    (:id "ALV-RES-102-NEG" :kind :negative :status :scenario :fixture "one close" :expect :no-finding)
    (:id "ALV-RES-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-103" :revision 1 :category :res :volume :cad
   :title "Open descriptor does not support requested operation"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Open descriptor does not support requested operation" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-103")
   :tests (
    (:id "ALV-RES-103-POS" :kind :positive :status :scenario :fixture "read from write-only descriptor per contract" :expect :finding)
    (:id "ALV-RES-103-NEG" :kind :negative :status :scenario :fixture "read from read-open descriptor" :expect :no-finding)
    (:id "ALV-RES-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-104" :revision 1 :category :res :volume :cad
   :title "Dialog transition violates lifecycle"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts :dcl-tiles)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dialog transition violates lifecycle" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-104")
   :tests (
    (:id "ALV-RES-104-POS" :kind :positive :status :scenario :fixture "START_DIALOG before successful NEW_DIALOG" :expect :finding)
    (:id "ALV-RES-104-NEG" :kind :negative :status :scenario :fixture "valid load/new/start sequence" :expect :no-finding)
    (:id "ALV-RES-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-105" :revision 1 :category :res :volume :cad
   :title "COM operation after release"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "COM operation after release" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-105")
   :tests (
    (:id "ALV-RES-105-POS" :kind :positive :status :scenario :fixture "method call on released reference" :expect :finding)
    (:id "ALV-RES-105-NEG" :kind :negative :status :scenario :fixture "call before release" :expect :no-finding)
    (:id "ALV-RES-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-106" :revision 1 :category :res :volume :cad
   :title "COM reference released twice"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "COM reference released twice" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-106")
   :tests (
    (:id "ALV-RES-106-POS" :kind :positive :status :scenario :fixture "double release of same ownership unit" :expect :finding)
    (:id "ALV-RES-106-NEG" :kind :negative :status :scenario :fixture "one release" :expect :no-finding)
    (:id "ALV-RES-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-107" :revision 1 :category :res :volume :cad
   :title "Selection sets retained beyond target resource limit"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts :selection-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Selection sets retained beyond target resource limit" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-107")
   :tests (
    (:id "ALV-RES-107-POS" :kind :positive :status :scenario :fixture "loop stores unbounded newly acquired sets" :expect :finding)
    (:id "ALV-RES-107-NEG" :kind :negative :status :scenario :fixture "reuse/drop references within bound" :expect :no-finding)
    (:id "ALV-RES-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-108" :revision 1 :category :res :volume :cad
   :title "Registered reactor not removed at required owner teardown"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts :callback-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Registered reactor not removed at required owner teardown" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-108")
   :tests (
    (:id "ALV-RES-108-POS" :kind :positive :status :scenario :fixture "document owner closes while registration retained" :expect :finding)
    (:id "ALV-RES-108-NEG" :kind :negative :status :scenario :fixture "remove at owner teardown" :expect :no-finding)
    (:id "ALV-RES-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-109" :revision 1 :category :res :volume :cad
   :title "Undo/transaction scope left unbalanced"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Undo/transaction scope left unbalanced" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-109")
   :tests (
    (:id "ALV-RES-109-POS" :kind :positive :status :scenario :fixture "undo mark opened then early return" :expect :finding)
    (:id "ALV-RES-109-NEG" :kind :negative :status :scenario :fixture "matching close on all supported exits" :expect :no-finding)
    (:id "ALV-RES-109-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-RES-110" :revision 1 :category :res :volume :cad
   :title "Dialog action uses tile outside active dialog lifetime"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :lifetimes :operator-contracts :dcl-tiles)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dialog action uses tile outside active dialog lifetime" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-RES-110")
   :tests (
    (:id "ALV-RES-110-POS" :kind :positive :status :scenario :fixture "SET_TILE after dialog closed" :expect :finding)
    (:id "ALV-RES-110-NEG" :kind :negative :status :scenario :fixture "SET_TILE in active dialog" :expect :no-finding)
    (:id "ALV-RES-110-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-001" :revision 1 :category :cad :volume :cad
   :title "Temporary sysvar change not restored to entry value on all exits"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :sysvar-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:temporary-state-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Temporary sysvar change not restored to entry value on all exits" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-CAD-001")
   :tests (
    (:id "ALV-CAD-001-POS" :kind :positive :status :scenario :fixture "temporary CMDECHO change left on error path" :expect :finding)
    (:id "ALV-CAD-001-NEG" :kind :negative :status :scenario :fixture "restore saved value on all exits, including cancellation; intentional persistent changes excluded" :expect :no-finding)
    (:id "ALV-CAD-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-002" :revision 2 :category :cad :volume :cad
   :title "System variable unknown or unavailable on target"
   :class :c :scope :invocation :requires (:source-spans :ast :target :operator-contracts :sysvar-contracts :host-state)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "System variable unknown or unavailable on target" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-002" "AutoLISP Spec 0.14.87 / Function Entry: GETVAR" "AutoLISP Spec 0.14.87 / Function Entry: SETVAR" "AutoLISP Spec 0.14.87 / System Variable Entry: LISPSYS")
   :tests (
    (:id "ALV-CAD-002-POS" :kind :positive :status :scenario :fixture "GETVAR name absent in complete verified target registry; do not infer missing support solely from lack of documentation" :expect :finding)
    (:id "ALV-CAD-002-NEG" :kind :negative :status :scenario :fixture "known supported variable; inconsistent LISPSYS evidence is inconclusive rather than absence" :expect :no-finding)
    (:id "ALV-CAD-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-003" :revision 1 :category :cad :volume :cad
   :title "Command driver forbidden in active error-handler mode"
   :class :c :scope :invocation :requires (:source-spans :ast :target :operator-contracts :host-state :callback-graph :command-contracts :command-traces)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Command driver forbidden in active error-handler mode" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-003")
   :tests (
    (:id "ALV-CAD-003-POS" :kind :positive :status :scenario :fixture "handler invokes driver lacking required mode preparation" :expect :finding)
    (:id "ALV-CAD-003-NEG" :kind :negative :status :scenario :fixture "permitted driver or verified mode; validate per product" :expect :no-finding)
    (:id "ALV-CAD-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-004" :revision 1 :category :cad :volume :cad
   :title "Command name unavailable under selected target contract"
   :class :c :scope :invocation :requires (:source-spans :ast :target :operator-contracts :command-contracts :command-traces)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Command name unavailable under selected target contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-004")
   :tests (
    (:id "ALV-CAD-004-POS" :kind :positive :status :scenario :fixture "literal unsupported command at command-name position" :expect :finding)
    (:id "ALV-CAD-004-NEG" :kind :negative :status :scenario :fixture "verified available command" :expect :no-finding)
    (:id "ALV-CAD-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-005" :revision 1 :category :cad :volume :cad
   :title "Entity reference used after proven deletion"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :lifetimes :host-state)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Entity reference used after proven deletion" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-005")
   :tests (
    (:id "ALV-CAD-005-POS" :kind :positive :status :scenario :fixture "ENTDEL invalidates reference then ENTMOD consumes it" :expect :finding)
    (:id "ALV-CAD-005-NEG" :kind :negative :status :scenario :fixture "live entity reference" :expect :no-finding)
    (:id "ALV-CAD-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-006" :revision 1 :category :cad :volume :cad
   :title "ENTLAST assumed to identify new entity without verified creation/identity"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :lifetimes :host-state)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ENTLAST assumed to identify new entity without verified creation/identity" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-006")
   :tests (
    (:id "ALV-CAD-006-POS" :kind :positive :status :scenario :fixture "creation may fail, old last entity then modified" :expect :finding)
    (:id "ALV-CAD-006-NEG" :kind :negative :status :scenario :fixture "new entity identity and expected creation established" :expect :no-finding)
    (:id "ALV-CAD-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-007" :revision 1 :category :cad :volume :cad
   :title "Interactive effect forbidden in registered reactor context"
   :class :c :scope :invocation :requires (:source-spans :ast :target :operator-contracts :callback-graph)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Interactive effect forbidden in registered reactor context" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-007")
   :tests (
    (:id "ALV-CAD-007-POS" :kind :positive :status :scenario :fixture "reactor callback transitively invokes forbidden input" :expect :finding)
    (:id "ALV-CAD-007-NEG" :kind :negative :status :scenario :fixture "read-only callback or deferred interaction; exclusions follow event-specific contract" :expect :no-finding)
    (:id "ALV-CAD-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-008" :revision 1 :category :cad :volume :cad
   :title "Displacement transformed as point"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Displacement transformed as point" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-008")
   :tests (
    (:id "ALV-CAD-008-POS" :kind :positive :status :scenario :fixture "vector-tagged argument to TRANS without displacement flag" :expect :finding)
    (:id "ALV-CAD-008-NEG" :kind :negative :status :scenario :fixture "TRANS with flag for displacement" :expect :no-finding)
    (:id "ALV-CAD-008-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-101" :revision 1 :category :cad :volume :cad
   :title "Cleanup restores state before successful acquisition/save"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :sysvar-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Cleanup restores state before successful acquisition/save" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-CAD-101")
   :tests (
    (:id "ALV-CAD-101-POS" :kind :positive :status :scenario :fixture "handler uses saved variable before save can run" :expect :finding)
    (:id "ALV-CAD-101-NEG" :kind :negative :status :scenario :fixture "validity flag guards restoration" :expect :no-finding)
    (:id "ALV-CAD-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-102" :revision 3 :category :cad :volume :cad
   :title "Read-only system variable assigned"
   :class :c :scope :invocation :requires (:source-spans :ast :target :operator-contracts :sysvar-contracts :host-state)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Read-only system variable assigned" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-102" "AutoLISP Spec 0.14.87 / System Variable Entry: ACADVER" "AutoLISP Spec 0.14.87 / Function Entry: SETVAR")
   :tests (
    (:id "ALV-CAD-102-POS" :kind :positive :status :scenario :fixture "(setvar \"ACADVER\" (getvar \"ACADVER\")) on verified read-only target; 143 parameterized draft variable cases in tests/spec-sysvar-cases-0.14.87.tsv" :expect :finding)
    (:id "ALV-CAD-102-NEG" :kind :negative :status :scenario :fixture "(getvar \"ACADVER\") or assign supported writable variable, with approved value; specifically measured ERRNO reset tolerance is not a confirmed refused write (see CAD-136)" :expect :no-finding)
    (:id "ALV-CAD-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-103" :revision 2 :category :cad :volume :cad
   :title "System variable value outside target domain"
   :class :c :scope :invocation :requires (:source-spans :ast :target :operator-contracts :sysvar-contracts :host-state)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "System variable value outside target domain" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-103" "AutoLISP Spec 0.14.87 / System Variable Entry: OSMODE" "AutoLISP Spec 0.14.87 / Function Entry: SETVAR")
   :tests (
    (:id "ALV-CAD-103-POS" :kind :positive :status :scenario :fixture "SETVAR known out-of-range value, e.g. (setvar \"OSMODE\" -1) on verified range; 462 parameterized draft closed-interval cases in tests/spec-sysvar-cases-0.14.87.tsv" :expect :finding)
    (:id "ALV-CAD-103-NEG" :kind :negative :status :scenario :fixture "value within verified domain, e.g. (setvar \"OSMODE\" 0) under matching contract" :expect :no-finding)
    (:id "ALV-CAD-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-104" :revision 1 :category :cad :volume :cad
   :title "Error mode push not matched by required pop"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :host-state :callback-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Error mode push not matched by required pop" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-CAD-104")
   :tests (
    (:id "ALV-CAD-104-POS" :kind :positive :status :scenario :fixture "push mode then normal/error path leaves mode active" :expect :finding)
    (:id "ALV-CAD-104-NEG" :kind :negative :status :scenario :fixture "matched restoration on all exits" :expect :no-finding)
    (:id "ALV-CAD-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-105" :revision 1 :category :cad :volume :cad
   :title "Previous error handler not restored when temporarily replaced"
   :class :f :scope :path :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :host-state :callback-graph :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:temporary-state-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Previous error handler not restored when temporarily replaced" :anchor "Operation or acquisition at failing edge; related path trace"
   :references ("catalogue@c0be72cd:ALV-CAD-105")
   :tests (
    (:id "ALV-CAD-105-POS" :kind :positive :status :scenario :fixture "handler replacement survives function exit against policy" :expect :finding)
    (:id "ALV-CAD-105-NEG" :kind :negative :status :scenario :fixture "previous handler restored" :expect :no-finding)
    (:id "ALV-CAD-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-106" :revision 1 :category :cad :volume :cad
   :title "Handler references dynamic local unavailable in verified active error mode"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :host-state :callback-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Handler references dynamic local unavailable in verified active error mode" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-106")
   :tests (
    (:id "ALV-CAD-106-POS" :kind :positive :status :scenario :fixture "handler reads abandoned stack binding" :expect :finding)
    (:id "ALV-CAD-106-NEG" :kind :negative :status :scenario :fixture "handler uses allowed saved state" :expect :no-finding)
    (:id "ALV-CAD-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-107" :revision 1 :category :cad :volume :cad
   :title "Entity/object reference used in wrong document context"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :lifetimes :host-state)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Entity/object reference used in wrong document context" :anchor "Offending token, form or invocation"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLR-DOCUMENT" "catalogue@c0be72cd:ALV-CAD-107")
   :tests (
    (:id "ALV-CAD-107-POS" :kind :positive :status :scenario :fixture "entity from drawing A edited while drawing B is current" :expect :finding)
    (:id "ALV-CAD-107-NEG" :kind :negative :status :scenario :fixture "owner document selected or explicit context" :expect :no-finding)
    (:id "ALV-CAD-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-108" :revision 1 :category :cad :volume :cad
   :title "Callback mutates notifying object where forbidden"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :callback-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Callback mutates notifying object where forbidden" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-108")
   :tests (
    (:id "ALV-CAD-108-POS" :kind :positive :status :scenario :fixture "callback updates its own event source" :expect :finding)
    (:id "ALV-CAD-108-NEG" :kind :negative :status :scenario :fixture "deferred update outside callback" :expect :no-finding)
    (:id "ALV-CAD-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-109" :revision 1 :category :cad :volume :cad
   :title "Callback can re-trigger same event without reentrancy control"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :callback-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Callback can re-trigger same event without reentrancy control" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-109")
   :tests (
    (:id "ALV-CAD-109-POS" :kind :positive :status :scenario :fixture "event handler performs operation raising same event" :expect :finding)
    (:id "ALV-CAD-109-NEG" :kind :negative :status :scenario :fixture "guarded or deferred operation" :expect :no-finding)
    (:id "ALV-CAD-109-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-110" :revision 1 :category :cad :volume :cad
   :title "Registration duplicated contrary to uniqueness contract"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :callback-graph)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Registration duplicated contrary to uniqueness contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-110")
   :tests (
    (:id "ALV-CAD-110-POS" :kind :positive :status :scenario :fixture "reload registers same callback twice" :expect :finding)
    (:id "ALV-CAD-110-NEG" :kind :negative :status :scenario :fixture "idempotent registration" :expect :no-finding)
    (:id "ALV-CAD-110-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-111" :revision 1 :category :cad :volume :cad
   :title "Noninteractive host API forbidden in registered callback context"
   :class :c :scope :invocation :requires (:source-spans :ast :target :operator-contracts :callback-graph)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Noninteractive host API forbidden in registered callback context" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-111")
   :tests (
    (:id "ALV-CAD-111-POS" :kind :positive :status :scenario :fixture "callback invokes prohibited entity method per event contract" :expect :finding)
    (:id "ALV-CAD-111-NEG" :kind :negative :status :scenario :fixture "permitted API in event" :expect :no-finding)
    (:id "ALV-CAD-111-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-112" :revision 1 :category :cad :volume :cad
   :title "Command dispatch forbidden in DCL action execution context"
   :class :c :scope :invocation :requires (:source-spans :ast :target :operator-contracts :command-contracts :command-traces :callback-graph)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Command dispatch forbidden in DCL action execution context" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-112")
   :tests (
    (:id "ALV-CAD-112-POS" :kind :positive :status :scenario :fixture "constant ACTION_TILE calls helper dispatching command" :expect :finding)
    (:id "ALV-CAD-112-NEG" :kind :negative :status :scenario :fixture "action sets intent, dispatch after START_DIALOG returns" :expect :no-finding)
    (:id "ALV-CAD-112-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-113" :revision 1 :category :cad :volume :cad
   :title "Command driver forbidden in modal/batch context other than specialized handler/reactor/DCL checks"
   :class :c :scope :invocation :requires (:source-spans :ast :target :operator-contracts :host-state :callback-graph :command-contracts :command-traces)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Command driver forbidden in modal/batch context other than specialized handler/reactor/DCL checks" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-113")
   :tests (
    (:id "ALV-CAD-113-POS" :kind :positive :status :scenario :fixture "interactive command in target-defined noninteractive context" :expect :finding)
    (:id "ALV-CAD-113-NEG" :kind :negative :status :scenario :fixture "supported noninteractive operation" :expect :no-finding)
    (:id "ALV-CAD-113-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-114" :revision 2 :category :cad :volume :cad
   :title "Symbol-table name invalid under known schema"
   :class :c :scope :invocation :requires (:source-spans :ast :target :operator-contracts :name-grammar :name-refinements)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Symbol-table name invalid under known schema" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-114" "AutoLISP Spec / Function Entry: SNVALID")
   :tests (
    (:id "ALV-CAD-114-POS" :kind :positive :status :scenario :fixture "name violates target symbol-table naming contract" :expect :finding)
    (:id "ALV-CAD-114-NEG" :kind :negative :status :scenario :fixture "name validated against matching symbol-table contract" :expect :no-finding)
    (:id "ALV-CAD-114-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-115" :revision 1 :category :cad :volume :cad
   :title "Required table/dictionary key absent before use"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :dictionary-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Required table/dictionary key absent before use" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-115")
   :tests (
    (:id "ALV-CAD-115-POS" :kind :positive :status :scenario :fixture "known missing key dereferenced without fallback" :expect :finding)
    (:id "ALV-CAD-115-NEG" :kind :negative :status :scenario :fixture "lookup checked or key proven present" :expect :no-finding)
    (:id "ALV-CAD-115-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-116" :revision 1 :category :cad :volume :cad
   :title "Insertion violates required dictionary key uniqueness"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :dictionary-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Insertion violates required dictionary key uniqueness" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-116")
   :tests (
    (:id "ALV-CAD-116-POS" :kind :positive :status :scenario :fixture "add already present key where operation forbids it" :expect :finding)
    (:id "ALV-CAD-116-NEG" :kind :negative :status :scenario :fixture "fresh key" :expect :no-finding)
    (:id "ALV-CAD-116-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-001" :revision 1 :category :cmd :volume :cad
   :title "Command name lacks required localization strategy"
   :class :c :scope :command-token :requires (:source-spans :ast :target :command-contracts :command-traces :project-contracts)
   :applicability (:source-available :verified-target-contract :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ((:locale-policy :type :contract-ref :default :required :unit :none :description "Required locales and internationalized command names"))
   :message "Command name lacks required localization strategy" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-001")
   :tests (
    (:id "ALV-CMD-001-POS" :kind :positive :status :scenario :fixture "literal localized command in multilingual policy" :expect :finding)
    (:id "ALV-CMD-001-NEG" :kind :negative :status :scenario :fixture "supported internationalized name" :expect :no-finding)
    (:id "ALV-CMD-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-002" :revision 1 :category :cmd :volume :cad
   :title "Command option lacks required localization strategy"
   :class :c :scope :command-token :requires (:source-spans :ast :target :command-contracts :command-traces :project-contracts)
   :applicability (:source-available :verified-target-contract :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ((:locale-policy :type :contract-ref :default :required :unit :none :description "Required locales and internationalized option names"))
   :message "Command option lacks required localization strategy" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-002")
   :tests (
    (:id "ALV-CMD-002-POS" :kind :positive :status :scenario :fixture "unprefixed locale-specific keyword at option state" :expect :finding)
    (:id "ALV-CMD-002-NEG" :kind :negative :status :scenario :fixture "internationalized option; data strings unchanged" :expect :no-finding)
    (:id "ALV-CMD-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-003" :revision 1 :category :cmd :volume :cad
   :title "Native/redefined command dispatch contradicts explicit identity contract"
   :class :c :scope :command-token :requires (:source-spans :ast :target :command-contracts :command-traces :project-contracts)
   :applicability (:source-available :verified-target-contract :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ((:command-identity-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Native/redefined command dispatch contradicts explicit identity contract" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-003")
   :tests (
    (:id "ALV-CMD-003-POS" :kind :positive :status :scenario :fixture "name resolves to redefined command when native required" :expect :finding)
    (:id "ALV-CMD-003-NEG" :kind :negative :status :scenario :fixture "verified native dispatch" :expect :no-finding)
    (:id "ALV-CMD-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-004" :revision 1 :category :cmd :volume :cad
   :title "Driver receives pause token forbidden by target"
   :class :c :scope :command-token :requires (:source-spans :ast :target :command-contracts :command-traces)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Driver receives pause token forbidden by target" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-004")
   :tests (
    (:id "ALV-CMD-004-POS" :kind :positive :status :scenario :fixture "AutoCAD profile whose contract forbids PAUSE in COMMAND-S: pass actual PAUSE token" :expect :finding)
    (:id "ALV-CMD-004-NEG" :kind :negative :status :scenario :fixture "all inputs preacquired; inert comment mentioning PAUSE has no effect" :expect :no-finding)
    (:id "ALV-CMD-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-005" :revision 1 :category :cmd :volume :cad
   :title "Driver call ends without reaching required terminal state"
   :class :c :scope :command-token :requires (:source-spans :ast :target :command-contracts :command-traces)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Driver call ends without reaching required terminal state" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-005")
   :tests (
    (:id "ALV-CMD-005-POS" :kind :positive :status :scenario :fixture "split LINE token trace across calls under a contract requiring each call complete" :expect :finding)
    (:id "ALV-CMD-005-NEG" :kind :negative :status :scenario :fixture "known complete trace under same contract" :expect :no-finding)
    (:id "ALV-CMD-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-006" :revision 1 :category :cmd :volume :cad
   :title "Argument reads effect unavailable before driver's eager evaluation"
   :class :f :scope :command-token :requires (:code-flow :source-spans :cfg :abstract-values :command-contracts :command-traces)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Argument reads effect unavailable before driver's eager evaluation" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-006")
   :tests (
    (:id "ALV-CMD-006-POS" :kind :positive :status :scenario :fixture "argument queries entity intended to be created by same call" :expect :finding)
    (:id "ALV-CMD-006-NEG" :kind :negative :status :scenario :fixture "query after completed call" :expect :no-finding)
    (:id "ALV-CMD-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-007" :revision 1 :category :cmd :volume :cad
   :title "Driver return used as proof of effect without appropriate contract"
   :class :f :scope :command-token :requires (:code-flow :source-spans :cfg :abstract-values :command-contracts :command-traces)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Driver return used as proof of effect without appropriate contract" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-007")
   :tests (
    (:id "ALV-CMD-007-POS" :kind :positive :status :scenario :fixture "boolean test of constant return assumed creation success" :expect :finding)
    (:id "ALV-CMD-007-NEG" :kind :negative :status :scenario :fixture "verify intended entity or postcondition" :expect :no-finding)
    (:id "ALV-CMD-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-008" :revision 1 :category :cmd :volume :cad
   :title "Token option invalid in proven prompt state"
   :class :c :scope :command-token :requires (:source-spans :ast :target :command-contracts :command-traces)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Token option invalid in proven prompt state" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-008")
   :tests (
    (:id "ALV-CMD-008-POS" :kind :positive :status :scenario :fixture "known TEXT prompt state does not accept supplied option under fixed-height style contract" :expect :finding)
    (:id "ALV-CMD-008-NEG" :kind :negative :status :scenario :fixture "accepted option at matching prompt state" :expect :no-finding)
    (:id "ALV-CMD-008-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-009" :revision 1 :category :cmd :volume :cad
   :title "Token type invalid in proven prompt state"
   :class :c :scope :command-token :requires (:source-spans :ast :target :command-contracts :command-traces)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Token type invalid in proven prompt state" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-009")
   :tests (
    (:id "ALV-CMD-009-POS" :kind :positive :status :scenario :fixture "known TEXT prompt state skips height and rejects supplied numeric height" :expect :finding)
    (:id "ALV-CMD-009-NEG" :kind :negative :status :scenario :fixture "tokens selected according to verified current text style" :expect :no-finding)
    (:id "ALV-CMD-009-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-010" :revision 1 :category :cmd :volume :cad
   :title "Extra token supplied after terminal state"
   :class :c :scope :command-token :requires (:source-spans :ast :target :command-contracts :command-traces)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Extra token supplied after terminal state" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-010")
   :tests (
    (:id "ALV-CMD-010-POS" :kind :positive :status :scenario :fixture "trailing token consumed as unintended next prompt" :expect :finding)
    (:id "ALV-CMD-010-NEG" :kind :negative :status :scenario :fixture "stop at intended terminal state" :expect :no-finding)
    (:id "ALV-CMD-010-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-011" :revision 1 :category :cmd :volume :cad
   :title "Termination/cancel token used before required state reached"
   :class :c :scope :command-token :requires (:source-spans :ast :target :command-contracts :command-traces)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Termination/cancel token used before required state reached" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-011")
   :tests (
    (:id "ALV-CMD-011-POS" :kind :positive :status :scenario :fixture "empty token terminates before required data under contract" :expect :finding)
    (:id "ALV-CMD-011-NEG" :kind :negative :status :scenario :fixture "complete required data then terminate" :expect :no-finding)
    (:id "ALV-CMD-011-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-012" :revision 1 :category :cmd :volume :cad
   :title "Command invoked while incompatible command state active"
   :class :c :scope :command-token :requires (:source-spans :ast :target :command-contracts :command-traces)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Command invoked while incompatible command state active" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-012")
   :tests (
    (:id "ALV-CMD-012-POS" :kind :positive :status :scenario :fixture "second command starts in forbidden active prompt" :expect :finding)
    (:id "ALV-CMD-012-NEG" :kind :negative :status :scenario :fixture "finish or cancel first" :expect :no-finding)
    (:id "ALV-CMD-012-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-013" :revision 1 :category :cmd :volume :cad
   :title "Dynamic token trace unresolved under required protocol coverage"
   :class :f :scope :command-token :requires (:code-flow :source-spans :cfg :abstract-values :command-contracts :command-traces)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("assurance") :waiver :policy
   :parameters ()
   :message "Dynamic token trace unresolved under required protocol coverage" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-013")
   :tests (
    (:id "ALV-CMD-013-POS" :kind :positive :status :scenario :fixture "opaque generated tokens with no contract" :expect :finding)
    (:id "ALV-CMD-013-NEG" :kind :negative :status :scenario :fixture "finite resolved token alternatives" :expect :no-finding)
    (:id "ALV-CMD-013-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-014" :revision 1 :category :cmd :volume :cad
   :title "Prompt-exposed C: entry requires Lisp arguments"
   :class :c :scope :function :requires (:source-spans :ast :target :command-contracts :command-traces)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Prompt-exposed C: entry requires Lisp arguments" :anchor "Function declaration or offending operation; related effect/metric evidence"
   :references ("catalogue@c0be72cd:ALV-CMD-014")
   :tests (
    (:id "ALV-CMD-014-POS" :kind :positive :status :scenario :fixture "C: command exported to prompt with one required parameter" :expect :finding)
    (:id "ALV-CMD-014-NEG" :kind :negative :status :scenario :fixture "zero-argument wrapper" :expect :no-finding)
    (:id "ALV-CMD-014-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CMD-015" :revision 2 :category :cmd :volume :cad
   :title "Command invocation has an applicable programmatic alternative under migration policy"
   :class :p :scope :command-token :requires (:source-spans :ast :policy :command-contracts :command-traces :command-alternatives :project-contracts :code-flow :effects :host-state :abstract-values)
   :applicability (:source-available :policy-selected :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture" "refactoring") :waiver :policy
   :parameters ((:approved-adapters :type :string-list :default () :unit :names :description "Additional approved project adapters with versioned equivalence contracts")
    (:preferred-apis :type :string-list :default ("autolisp" "activex") :unit :names :description "Ordered allowed API families; target availability and proof obligations dominate preferences"))
   :message "Command invocation has an applicable programmatic alternative under migration policy" :anchor "Offending token and related prompt state"
   :references ("catalogue@c0be72cd:ALV-CMD-015" "command-alternatives.sexp" "AutoLISP Spec / command and operator entries")
   :tests (
    (:id "ALV-CMD-015-POS" :kind :positive :status :scenario :fixture "Known terminal ERASE trace for a live eligible entity; verified equivalence recipe in target with all preconditions proven; warning includes structured suggestion" :expect :finding)
    (:id "ALV-CMD-015-NEG" :kind :negative :status :scenario :fixture "Already uses approved direct API, or interactive operation intentionally has no applicable equivalent; no recommendation" :expect :no-finding)
    (:id "ALV-CMD-015-UNKNOWN" :kind :unknown :status :scenario :fixture "Unknown command/option, target, snap state or required equivalence precondition: no concrete replacement or confirmed equivalence finding; report missing evidence under required coverage policy." :expect :inconclusive)
   ))
  (:id "ALV-DXF-001" :revision 1 :category :dxf :volume :cad
   :title "Required DXF creation group missing"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :dxf-schema :abstract-values :host-state :operator-contracts)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Required DXF creation group missing" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DXF-001")
   :tests (
    (:id "ALV-DXF-001-POS" :kind :positive :status :scenario :fixture "known creation schema requires radius and literal lacks it" :expect :finding)
    (:id "ALV-DXF-001-NEG" :kind :negative :status :scenario :fixture "all required groups supplied" :expect :no-finding)
    (:id "ALV-DXF-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DXF-002" :revision 1 :category :dxf :volume :cad
   :title "Created object lacks required owner before save"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :dxf-schema :host-state :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Created object lacks required owner before save" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DXF-002")
   :tests (
    (:id "ALV-DXF-002-POS" :kind :positive :status :scenario :fixture "owner-required object created then persisted without owner link" :expect :finding)
    (:id "ALV-DXF-002-NEG" :kind :negative :status :scenario :fixture "appropriate owner assigned before save" :expect :no-finding)
    (:id "ALV-DXF-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DXF-003" :revision 1 :category :dxf :volume :cad
   :title "ENTMOD changes field immutable under target schema"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :dxf-schema :abstract-values :host-state :operator-contracts)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ENTMOD changes field immutable under target schema" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DXF-003")
   :tests (
    (:id "ALV-DXF-003-POS" :kind :positive :status :scenario :fixture "modify entity type or handle where immutable" :expect :finding)
    (:id "ALV-DXF-003-NEG" :kind :negative :status :scenario :fixture "modify permitted field" :expect :no-finding)
    (:id "ALV-DXF-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DXF-004" :revision 1 :category :dxf :volume :cad
   :title "Entity kind cannot be modified by selected operator"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :dxf-schema :abstract-values :host-state :operator-contracts)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Entity kind cannot be modified by selected operator" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DXF-004")
   :tests (
    (:id "ALV-DXF-004-POS" :kind :positive :status :scenario :fixture "known excluded entity class passed to ENTMOD" :expect :finding)
    (:id "ALV-DXF-004-NEG" :kind :negative :status :scenario :fixture "supported entity kind" :expect :no-finding)
    (:id "ALV-DXF-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DXF-005" :revision 1 :category :dxf :volume :cad
   :title "Lower-priority color code change masked by higher-priority color data"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :dxf-schema :host-state :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Lower-priority color code change masked by higher-priority color data" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DXF-005")
   :tests (
    (:id "ALV-DXF-005-POS" :kind :positive :status :scenario :fixture "ACI change while overriding TrueColor remains" :expect :finding)
    (:id "ALV-DXF-005-NEG" :kind :negative :status :scenario :fixture "remove override or update effective color intentionally" :expect :no-finding)
    (:id "ALV-DXF-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DXF-006" :revision 1 :category :dxf :volume :cad
   :title "Vertex edit lacks required parent polyline context"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :dxf-schema :host-state :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Vertex edit lacks required parent polyline context" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DXF-006")
   :tests (
    (:id "ALV-DXF-006-POS" :kind :positive :status :scenario :fixture "interleaved vertex edits without establishing relevant parent" :expect :finding)
    (:id "ALV-DXF-006-NEG" :kind :negative :status :scenario :fixture "parent context established before edit" :expect :no-finding)
    (:id "ALV-DXF-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DXF-007" :revision 1 :category :dxf :volume :cad
   :title "DXF field extraction relies on non-guaranteed list position"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :dxf-schema :host-state :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DXF field extraction relies on non-guaranteed list position" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DXF-007")
   :tests (
    (:id "ALV-DXF-007-POS" :kind :positive :status :scenario :fixture "NTH used for layer field from unordered entity data" :expect :finding)
    (:id "ALV-DXF-007-NEG" :kind :negative :status :scenario :fixture "lookup by group code" :expect :no-finding)
    (:id "ALV-DXF-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DXF-008" :revision 1 :category :dxf :volume :cad
   :title "Representation block name used as effective business name"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :dxf-schema :host-state :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Representation block name used as effective business name" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DXF-008")
   :tests (
    (:id "ALV-DXF-008-POS" :kind :positive :status :scenario :fixture "dynamic block internal name compared to required effective name" :expect :finding)
    (:id "ALV-DXF-008-NEG" :kind :negative :status :scenario :fixture "supported effective-name resolution" :expect :no-finding)
    (:id "ALV-DXF-008-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DXF-009" :revision 1 :category :dxf :volume :cad
   :title "Polyline vertex traversal incompatible with known entity representation"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :dxf-schema :host-state :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Polyline vertex traversal incompatible with known entity representation" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DXF-009")
   :tests (
    (:id "ALV-DXF-009-POS" :kind :positive :status :scenario :fixture "walk child VERTEX chain for lightweight polyline" :expect :finding)
    (:id "ALV-DXF-009-NEG" :kind :negative :status :scenario :fixture "dispatch to correct representation-specific traversal" :expect :no-finding)
    (:id "ALV-DXF-009-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DXF-010" :revision 1 :category :dxf :volume :cad
   :title "Entity modification requires visual update per applicable contract"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :dxf-schema :host-state :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Entity modification requires visual update per applicable contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DXF-010")
   :tests (
    (:id "ALV-DXF-010-POS" :kind :positive :status :scenario :fixture "edit leaves required redraw pending" :expect :finding)
    (:id "ALV-DXF-010-NEG" :kind :negative :status :scenario :fixture "verified update performed" :expect :no-finding)
    (:id "ALV-DXF-010-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DXF-011" :revision 1 :category :dxf :volume :cad
   :title "Block definition edit can introduce prohibited cyclic reference"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :dxf-schema :host-state :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Block definition edit can introduce prohibited cyclic reference" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DXF-011")
   :tests (
    (:id "ALV-DXF-011-POS" :kind :positive :status :scenario :fixture "known insertion creates cycle in definition graph" :expect :finding)
    (:id "ALV-DXF-011-NEG" :kind :negative :status :scenario :fixture "acyclic insertion" :expect :no-finding)
    (:id "ALV-DXF-011-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-GEO-001" :revision 1 :category :geo :volume :cad
   :title "Calculated exact point exposed to unintended snap adjustment"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :geometry-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:precision-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Calculated exact point exposed to unintended snap adjustment" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-GEO-001")
   :tests (
    (:id "ALV-GEO-001-POS" :kind :positive :status :scenario :fixture "point enters snap-sensitive prompt with snaps active against exact-position contract" :expect :finding)
    (:id "ALV-GEO-001-NEG" :kind :negative :status :scenario :fixture "permitted snap suppression or explicit snap intention" :expect :no-finding)
    (:id "ALV-GEO-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-GEO-002" :revision 1 :category :geo :volume :cad
   :title "Point dimension violates target-specific geometric contract"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :geometry-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Point dimension violates target-specific geometric contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-GEO-002")
   :tests (
    (:id "ALV-GEO-002-POS" :kind :positive :status :scenario :fixture "contract requires 3D point and two coordinates supplied with no allowed default" :expect :finding)
    (:id "ALV-GEO-002-NEG" :kind :negative :status :scenario :fixture "supported point dimension" :expect :no-finding)
    (:id "ALV-GEO-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEL-001" :revision 1 :category :sel :volume :cad
   :title "Selection index outside known valid range"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :selection-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Selection index outside known valid range" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEL-001")
   :tests (
    (:id "ALV-SEL-001-POS" :kind :positive :status :scenario :fixture "index equal to known SSLENGTH" :expect :finding)
    (:id "ALV-SEL-001-NEG" :kind :negative :status :scenario :fixture "index strictly below length" :expect :no-finding)
    (:id "ALV-SEL-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEL-002" :revision 1 :category :sel :volume :cad
   :title "Selection index representation unsupported at magnitude"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :selection-contracts :abstract-values :host-state)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Selection index representation unsupported at magnitude" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEL-002")
   :tests (
    (:id "ALV-SEL-002-POS" :kind :positive :status :scenario :fixture "index 40000 as integer under verified contract requiring real above 32767" :expect :finding)
    (:id "ALV-SEL-002-NEG" :kind :negative :status :scenario :fixture "40000.0 with selection length greater than 40000" :expect :no-finding)
    (:id "ALV-SEL-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEL-003" :revision 1 :category :sel :volume :cad
   :title "Selection uniqueness assumed without guarantee"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :selection-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Selection uniqueness assumed without guarantee" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEL-003")
   :tests (
    (:id "ALV-SEL-003-POS" :kind :positive :status :scenario :fixture "nested selection mode can yield duplicate identity and destructive loop assumes uniqueness" :expect :finding)
    (:id "ALV-SEL-003-NEG" :kind :negative :status :scenario :fixture "deduplicate identities before destructive loop" :expect :no-finding)
    (:id "ALV-SEL-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEL-004" :revision 1 :category :sel :volume :cad
   :title "Selection main/subentity assumption violates mode contract"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :selection-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Selection main/subentity assumption violates mode contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEL-004")
   :tests (
    (:id "ALV-SEL-004-POS" :kind :positive :status :scenario :fixture "main entity result treated as subentity" :expect :finding)
    (:id "ALV-SEL-004-NEG" :kind :negative :status :scenario :fixture "resolve supported subentity metadata" :expect :no-finding)
    (:id "ALV-SEL-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEL-005" :revision 1 :category :sel :volume :cad
   :title "Selection space assumption violates document/space contract"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :selection-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Selection space assumption violates document/space contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEL-005")
   :tests (
    (:id "ALV-SEL-005-POS" :kind :positive :status :scenario :fixture "mixed-space selection processed as current space only" :expect :finding)
    (:id "ALV-SEL-005-NEG" :kind :negative :status :scenario :fixture "filter or partition space" :expect :no-finding)
    (:id "ALV-SEL-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEL-006" :revision 1 :category :sel :volume :cad
   :title "View-sensitive selection used under view-independent completeness requirement"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :selection-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:selection-completeness-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "View-sensitive selection used under view-independent completeness requirement" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEL-006")
   :tests (
    (:id "ALV-SEL-006-POS" :kind :positive :status :scenario :fixture "graphical selection for exhaustive batch scan with unknown viewport" :expect :finding)
    (:id "ALV-SEL-006-NEG" :kind :negative :status :scenario :fixture "non-view-dependent scan or verified controlled view" :expect :no-finding)
    (:id "ALV-SEL-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEL-007" :revision 1 :category :sel :volume :cad
   :title "Selection-filter logical group structure invalid"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :selection-contracts :abstract-values :host-state)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Selection-filter logical group structure invalid" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEL-007")
   :tests (
    (:id "ALV-SEL-007-POS" :kind :positive :status :scenario :fixture "unmatched logical group markers" :expect :finding)
    (:id "ALV-SEL-007-NEG" :kind :negative :status :scenario :fixture "balanced supported logical group" :expect :no-finding)
    (:id "ALV-SEL-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEL-008" :revision 1 :category :sel :volume :cad
   :title "Selection mode combination invalid for target"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :selection-contracts :abstract-values :host-state)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Selection mode combination invalid for target" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEL-008")
   :tests (
    (:id "ALV-SEL-008-POS" :kind :positive :status :scenario :fixture "mutually exclusive modes combined" :expect :finding)
    (:id "ALV-SEL-008-NEG" :kind :negative :status :scenario :fixture "supported mode" :expect :no-finding)
    (:id "ALV-SEL-008-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-SEL-009" :revision 1 :category :sel :volume :cad
   :title "Selection filter group code prohibited by filter schema"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :selection-contracts :abstract-values :host-state)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Selection filter group code prohibited by filter schema" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-SEL-009")
   :tests (
    (:id "ALV-SEL-009-POS" :kind :positive :status :scenario :fixture "literal filter includes unsupported group code" :expect :finding)
    (:id "ALV-SEL-009-NEG" :kind :negative :status :scenario :fixture "permitted filter group code" :expect :no-finding)
    (:id "ALV-SEL-009-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-001" :revision 1 :category :obj :volume :cad
   :title "Host object member invoked on incompatible class"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :object-contracts :abstract-values :lifetimes)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Host object member invoked on incompatible class" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-OBJ-001")
   :tests (
    (:id "ALV-OBJ-001-POS" :kind :positive :status :scenario :fixture "method on proven unsupported object class" :expect :finding)
    (:id "ALV-OBJ-001-NEG" :kind :negative :status :scenario :fixture "appropriate class" :expect :no-finding)
    (:id "ALV-OBJ-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-002" :revision 1 :category :obj :volume :cad
   :title "Variant/safearray shape violates host contract"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :object-contracts :abstract-values :lifetimes)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Variant/safearray shape violates host contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-OBJ-002")
   :tests (
    (:id "ALV-OBJ-002-POS" :kind :positive :status :scenario :fixture "rank-two array supplied to required rank-one argument" :expect :finding)
    (:id "ALV-OBJ-002-NEG" :kind :negative :status :scenario :fixture "matching rank and element kind" :expect :no-finding)
    (:id "ALV-OBJ-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-003" :revision 1 :category :obj :volume :cad
   :title "Object revision invalidates cached geometry reference"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :object-contracts :lifetimes)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Object revision invalidates cached geometry reference" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-OBJ-003")
   :tests (
    (:id "ALV-OBJ-003-POS" :kind :positive :status :scenario :fixture "cached subentity used after operation proven to replace it" :expect :finding)
    (:id "ALV-OBJ-003-NEG" :kind :negative :status :scenario :fixture "refresh reference after replacement" :expect :no-finding)
    (:id "ALV-OBJ-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DCL-001" :revision 1 :category :dcl :volume :cad
   :title "DCL action references absent tile key"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :dcl-tiles :abstract-values)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DCL action references absent tile key" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-DCL-001")
   :tests (
    (:id "ALV-DCL-001-POS" :kind :positive :status :scenario :fixture "literal key missing in known dialog definition" :expect :finding)
    (:id "ALV-DCL-001-NEG" :kind :negative :status :scenario :fixture "key present" :expect :no-finding)
    (:id "ALV-DCL-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-INPUT-001" :revision 1 :category :input :volume :cad
   :title "Input setup consumed before intended input operation"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Input setup consumed before intended input operation" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-INPUT-001")
   :tests (
    (:id "ALV-INPUT-001-POS" :kind :positive :status :scenario :fixture "setup applied to earlier compatible input then relied on for next" :expect :finding)
    (:id "ALV-INPUT-001-NEG" :kind :negative :status :scenario :fixture "fresh setup for intended input" :expect :no-finding)
    (:id "ALV-INPUT-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-INPUT-002" :revision 1 :category :input :volume :cad
   :title "Input setup flag inapplicable to receiving input operator"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :operator-contracts :host-state :abstract-values)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Input setup flag inapplicable to receiving input operator" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-INPUT-002")
   :tests (
    (:id "ALV-INPUT-002-POS" :kind :positive :status :scenario :fixture "verified ignored bit relied upon by receiving input operation" :expect :finding)
    (:id "ALV-INPUT-002-NEG" :kind :negative :status :scenario :fixture "supported flag for receiving operator (including high-order bits where documented)" :expect :no-finding)
    (:id "ALV-INPUT-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-INPUT-003" :revision 1 :category :input :volume :cad
   :title "Input setup uses unsupported flag bits"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :operator-contracts :host-state :abstract-values)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Input setup uses unsupported flag bits" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-INPUT-003")
   :tests (
    (:id "ALV-INPUT-003-POS" :kind :positive :status :scenario :fixture "mask includes bit absent from target contract" :expect :finding)
    (:id "ALV-INPUT-003-NEG" :kind :negative :status :scenario :fixture "mask contains only supported bits" :expect :no-finding)
    (:id "ALV-INPUT-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-INPUT-004" :revision 1 :category :input :volume :cad
   :title "Input keyword declaration violates target grammar"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :operator-contracts :host-state :abstract-values)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Input keyword declaration violates target grammar" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-INPUT-004")
   :tests (
    (:id "ALV-INPUT-004-POS" :kind :positive :status :scenario :fixture "invalid literal keyword list per target contract" :expect :finding)
    (:id "ALV-INPUT-004-NEG" :kind :negative :status :scenario :fixture "valid keyword list" :expect :no-finding)
    (:id "ALV-INPUT-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-INPUT-005" :revision 1 :category :input :volume :cad
   :title "Input setup not followed by intended compatible consumer on required path"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Input setup not followed by intended compatible consumer on required path" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-INPUT-005")
   :tests (
    (:id "ALV-INPUT-005-POS" :kind :positive :status :scenario :fixture "setup followed by incompatible operation then required input never occurs" :expect :finding)
    (:id "ALV-INPUT-005-NEG" :kind :negative :status :scenario :fixture "setup reaches intended compatible input" :expect :no-finding)
    (:id "ALV-INPUT-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-ERR-001" :revision 1 :category :err :volume :cad
   :title "Caught error object reaches normal-value consumer without discrimination"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :operator-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Caught error object reaches normal-value consumer without discrimination" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-ERR-001")
   :tests (
    (:id "ALV-ERR-001-POS" :kind :positive :status :scenario :fixture "VL-CATCH-ALL-APPLY result used as numeric value" :expect :finding)
    (:id "ALV-ERR-001-NEG" :kind :negative :status :scenario :fixture "error predicate guards normal-value branch" :expect :no-finding)
    (:id "ALV-ERR-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-IO-001" :revision 1 :category :io :volume :cad
   :title "File open mode contradicts declared persistence intent"
   :class :p :scope :invocation :requires (:code-flow :source-spans :ast :policy :file-contracts :abstract-values :project-contracts)
   :applicability (:source-available :policy-selected :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("architecture") :waiver :policy
   :parameters ((:persistence-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "File open mode contradicts declared persistence intent" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-IO-001")
   :tests (
    (:id "ALV-IO-001-POS" :kind :positive :status :scenario :fixture "cumulative log opened in truncating mode" :expect :finding)
    (:id "ALV-IO-001-NEG" :kind :negative :status :scenario :fixture "append mode or declared replacement intent" :expect :no-finding)
    (:id "ALV-IO-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-IO-002" :revision 1 :category :io :volume :cad
   :title "Relative path resolution does not meet explicit base-directory contract"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :file-contracts :abstract-values :project-contracts)
   :applicability (:source-available :verified-target-contract :required-parameters-resolved) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ((:path-base-contract :type :contract-ref :default :required :unit :none :description "Named project or externally supplied contract for this obligation"))
   :message "Relative path resolution does not meet explicit base-directory contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-IO-002")
   :tests (
    (:id "ALV-IO-002-POS" :kind :positive :status :scenario :fixture "relative file expected under project root but resolves under drawing root" :expect :finding)
    (:id "ALV-IO-002-NEG" :kind :negative :status :scenario :fixture "explicit approved base directory" :expect :no-finding)
    (:id "ALV-IO-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-IO-003" :revision 1 :category :io :volume :cad
   :title "File open mode unsupported by target contract"
   :class :c :scope :invocation :requires (:code-flow :source-spans :ast :target :file-contracts :abstract-values)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "File open mode unsupported by target contract" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-IO-003")
   :tests (
    (:id "ALV-IO-003-POS" :kind :positive :status :scenario :fixture "invalid literal mode" :expect :finding)
    (:id "ALV-IO-003-NEG" :kind :negative :status :scenario :fixture "supported mode" :expect :no-finding)
    (:id "ALV-IO-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DICT-001" :revision 1 :category :dict :volume :cad
   :title "Dictionary key may violate required name grammar"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :dictionary-contracts :host-state :operator-contracts :name-refinements :name-grammar)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dictionary key may violate required name grammar" :anchor "Offending token, form or invocation"
   :references ("AutoLISP Spec / Function Entry: DICTSEARCH" "AutoLISP Spec / Function Entry: SNVALID; DICTADD; DICTRENAME; DICTREMOVE")
   :tests (
    (:id "ALV-DICT-001-POS" :kind :positive :status :scenario :fixture "DICTADD receives arbitrary string key from user input without proof of required name grammar; invalid literal in a verified target fixture" :expect :finding)
    (:id "ALV-DICT-001-NEG" :kind :negative :status :scenario :fixture "key literal valid under effective target naming contract or dominating SNVALID guard with matching flag and EXTNAMES state" :expect :no-finding)
    (:id "ALV-DICT-001-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DICT-002" :revision 1 :category :dict :volume :cad
   :title "Dictionary removal mistaken for deletion of owned entity"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :dictionary-contracts :host-state :operator-contracts :lifetimes)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dictionary removal mistaken for deletion of owned entity" :anchor "Offending token, form or invocation"
   :references ("AutoLISP Spec / Function Entry: DICTSEARCH" "AutoLISP Spec / Function Entry: DICTREMOVE; ENTDEL")
   :tests (
    (:id "ALV-DICT-002-POS" :kind :positive :status :scenario :fixture "DICTREMOVE on dictionary whose contract retains object; subsequent logic assumes object deleted" :expect :finding)
    (:id "ALV-DICT-002-NEG" :kind :negative :status :scenario :fixture "explicit deletion when intended and permitted, or removal used solely to detach key; exception dictionaries modeled separately" :expect :no-finding)
    (:id "ALV-DICT-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-DICT-003" :revision 1 :category :dict :volume :cad
   :title "Dictionary iterator continuation invalidated by intervening lookup"
   :class :f :scope :invocation :requires (:code-flow :source-spans :cfg :abstract-values :dictionary-contracts :host-state :operator-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dictionary iterator continuation invalidated by intervening lookup" :anchor "Offending token, form or invocation"
   :references ("AutoLISP Spec / Function Entry: DICTSEARCH" "AutoLISP Spec / Function Entry: DICTNEXT")
   :tests (
    (:id "ALV-DICT-003-POS" :kind :positive :status :scenario :fixture "DICTSEARCH with non-nil setnext changes continuation before DICTNEXT loop resumes" :expect :finding)
    (:id "ALV-DICT-003-NEG" :kind :negative :status :scenario :fixture "lookup without iteration side effect or continuation explicitly reset under verified contract" :expect :no-finding)
    (:id "ALV-DICT-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-009" :revision 1 :category :obj :volume :cad
   :title "Automation Boolean representation assumed identical for different accessor variants"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Automation Boolean representation assumed identical for different accessor variants" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-GET-PROPERTY")
   :tests (
    (:id "ALV-OBJ-009-POS" :kind :positive :status :scenario :fixture "BricsCAD V25/V26; (eq (vlax-get layer 'LayerOn) :vlax-true) used as Boolean; integer -1 observed instead" :expect :finding)
    (:id "ALV-OBJ-009-NEG" :kind :negative :status :scenario :fixture "Use verified vla-get-LayerOn or normalize integer/symbol Boolean representations according to accessor contract" :expect :no-finding)
    (:id "ALV-OBJ-009-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-130" :revision 1 :category :cad :volume :cad
   :title "Nested local undo assumed to unwind distinct snapshots on BricsCAD"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :effects :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Nested local undo assumed to unwind distinct snapshots on BricsCAD" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-LOCAL-UNDO-PUSH" "AutoLISP Spec 0.14.87 / Function Entry: VL-LOCAL-UNDO-POP")
   :tests (
    (:id "ALV-CAD-130-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD local undo: PUSH, change A, PUSH, change B, POP, POP; code expects both A and B reverted" :expect :finding)
    (:id "ALV-CAD-130-NEG" :kind :negative :status :scenario :fixture "Use one nonnested transaction with explicit restore or independently verified implementation" :expect :no-finding)
    (:id "ALV-CAD-130-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-004" :revision 1 :category :io :volume :cad
   :title "VL-FILE-COPY append flag mistaken for overwrite"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "VL-FILE-COPY append flag mistaken for overwrite" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-FILE-COPY")
   :tests (
    (:id "ALV-IO-004-POS" :kind :positive :status :scenario :fixture "Existing destination; (vl-file-copy src dst T) required to replace entire file, not append" :expect :finding)
    (:id "ALV-IO-004-NEG" :kind :negative :status :scenario :fixture "Use verified replacement procedure with explicit authorization and error handling" :expect :no-finding)
    (:id "ALV-IO-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-005" :revision 1 :category :io :volume :cad
   :title "Temporary pathname generation mistaken for file creation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :lifetimes)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Temporary pathname generation mistaken for file creation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-FILENAME-MKTEMP")
   :tests (
    (:id "ALV-IO-005-POS" :kind :positive :status :scenario :fixture "After (setq p (vl-filename-mktemp)) assume file exists and immediately open for reading without creation" :expect :finding)
    (:id "ALV-IO-005-NEG" :kind :negative :status :scenario :fixture "Open/create and check returned descriptor before reading; do not treat generated name as reservation" :expect :no-finding)
    (:id "ALV-IO-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-006" :revision 1 :category :io :volume :cad
   :title "Rename used as replacement despite existing destination"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :host-state :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Rename used as replacement despite existing destination" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-FILE-RENAME")
   :tests (
    (:id "ALV-IO-006-POS" :kind :positive :status :scenario :fixture "Known existing destination; (vl-file-rename tmp dst) relied on as successful atomic overwrite" :expect :finding)
    (:id "ALV-IO-006-NEG" :kind :negative :status :scenario :fixture "Use explicit verified replacement procedure or prove destination absent and check result" :expect :no-finding)
    (:id "ALV-IO-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-007" :revision 1 :category :io :volume :cad
   :title "Explicit NIL file argument to input operator is not omitted"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Explicit NIL file argument to input operator is not omitted" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: READ-CHAR" "AutoLISP Spec 0.14.87 / Function Entry: READ-LINE")
   :tests (
    (:id "ALV-IO-007-POS" :kind :positive :status :scenario :fixture "Measured AutoCAD 2022 and BricsCAD V25/V26; (read-line nil) or (read-char nil)" :expect :finding)
    (:id "ALV-IO-007-NEG" :kind :negative :status :scenario :fixture "Use (read-line) for interactive input or pass checked live input descriptor" :expect :no-finding)
    (:id "ALV-IO-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-008" :revision 1 :category :io :volume :cad
   :title "Encoding request accepted but not effective for required file format"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Encoding request accepted but not effective for required file format" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: OPEN")
   :tests (
    (:id "ALV-IO-008-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS or V25 Windows measured; (open f \"w\" \"utf8-bom\") relied on to emit BOM" :expect :finding)
    (:id "ALV-IO-008-NEG" :kind :negative :status :scenario :fixture "Use verified encoding strategy and verify bytes; do not rely on successful OPEN alone" :expect :no-finding)
    (:id "ALV-IO-008-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-117" :revision 1 :category :cad :volume :cad
   :title "System-variable change assumed effective mid-command"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :command-traces)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "System-variable change assumed effective mid-command" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SETVAR")
   :tests (
    (:id "ALV-CAD-117-POS" :kind :positive :status :scenario :fixture "Target contract samples settings at command start; change after command begins then rely on new value in same command" :expect :finding)
    (:id "ALV-CAD-117-NEG" :kind :negative :status :scenario :fixture "Set variable before command start and restore appropriately" :expect :no-finding)
    (:id "ALV-CAD-117-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-118" :revision 1 :category :cad :volume :cad
   :title "ENTDEL used as idempotent deletion"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :lifetimes)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ENTDEL used as idempotent deletion" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-SS-ENTDEL" "AutoLISP Spec 0.14.87 / Function Entry: ENTDEL")
   :tests (
    (:id "ALV-CAD-118-POS" :kind :positive :status :scenario :fixture "Known entity e deleted via ENTDEL, then cleanup calls (entdel e) again intending deletion" :expect :finding)
    (:id "ALV-CAD-118-NEG" :kind :negative :status :scenario :fixture "Prove entity currently live before deleting or use verified guard; account for intentional undelete" :expect :no-finding)
    (:id "ALV-CAD-118-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-119" :revision 1 :category :cad :volume :cad
   :title "ENTDEL called on independently undeletable subentity or block-definition member"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :dxf-schema)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ENTDEL called on independently undeletable subentity or block-definition member" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ENTDEL")
   :tests (
    (:id "ALV-CAD-119-POS" :kind :positive :status :scenario :fixture "e known to be an ATTRIB or VERTEX subentity; (entdel e) requested" :expect :finding)
    (:id "ALV-CAD-119-NEG" :kind :negative :status :scenario :fixture "Delete eligible main entity only, or use verified parent-specific operation" :expect :no-finding)
    (:id "ALV-CAD-119-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-120" :revision 1 :category :cad :volume :cad
   :title "HANDENT existence mistaken for current entity liveness"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "HANDENT existence mistaken for current entity liveness" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: HANDENT")
   :tests (
    (:id "ALV-CAD-120-POS" :kind :positive :status :scenario :fixture "Known deleted object handle; (if (handent h) (entmod ...)) assumes live entity" :expect :finding)
    (:id "ALV-CAD-120-NEG" :kind :negative :status :scenario :fixture "Refine result with verified liveness check and handle absent/deleted cases" :expect :no-finding)
    (:id "ALV-CAD-120-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-121" :revision 1 :category :cad :volume :cad
   :title "Session-local entity name persisted as durable identity"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Session-local entity name persisted as durable identity" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: HANDENT" "AutoLISP Spec 0.14.87 / Function Entry: ENTGET")
   :tests (
    (:id "ALV-CAD-121-POS" :kind :positive :status :scenario :fixture "Persist ENAME from entget/entlast to file and reuse after reopening drawing" :expect :finding)
    (:id "ALV-CAD-121-NEG" :kind :negative :status :scenario :fixture "Persist drawing identity and handle; resolve again and verify current target object" :expect :no-finding)
    (:id "ALV-CAD-121-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-122" :revision 1 :category :cad :volume :cad
   :title "Symbol-table iterator position changed by intervening search or rewind"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Symbol-table iterator position changed by intervening search or rewind" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: TBLNEXT" "AutoLISP Spec 0.14.87 / Function Entry: TBLSEARCH")
   :tests (
    (:id "ALV-CAD-122-POS" :kind :positive :status :scenario :fixture "TBLNEXT loop on LAYER; TBLSEARCH of same table with setnext T between iterations" :expect :finding)
    (:id "ALV-CAD-122-NEG" :kind :negative :status :scenario :fixture "Use TBLSEARCH without setnext or save explicit stable enumerated values" :expect :no-finding)
    (:id "ALV-CAD-122-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-123" :revision 1 :category :cad :volume :cad
   :title "REGAPP NIL treated as proof that an application is absent"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "REGAPP NIL treated as proof that an application is absent" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: REGAPP")
   :tests (
    (:id "ALV-CAD-123-POS" :kind :positive :status :scenario :fixture "Known already registered valid APPID; (if (regapp \"APP\") (attach-xdata) (fail)) fails despite presence" :expect :finding)
    (:id "ALV-CAD-123-NEG" :kind :negative :status :scenario :fixture "Check APPID table membership or successful registration, allowing already registered case" :expect :no-finding)
    (:id "ALV-CAD-123-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-124" :revision 1 :category :cad :volume :cad
   :title "SSSETFIRST used while a command is active"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :command-traces :effects)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "SSSETFIRST used while a command is active" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SSSETFIRST")
   :tests (
    (:id "ALV-CAD-124-POS" :kind :positive :status :scenario :fixture "Known active command trace, perform (sssetfirst nil ss) before terminal state" :expect :finding)
    (:id "ALV-CAD-124-NEG" :kind :negative :status :scenario :fixture "Invoke between completed commands after verifying active state" :expect :no-finding)
    (:id "ALV-CAD-124-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-125" :revision 1 :category :cad :volume :cad
   :title "Ignored legacy grip-set parameter relied upon for selection"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Ignored legacy grip-set parameter relied upon for selection" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SSSETFIRST")
   :tests (
    (:id "ALV-CAD-125-POS" :kind :positive :status :scenario :fixture "AutoCAD contract; (sssetfirst ss) assumed to select ss through ignored first argument" :expect :finding)
    (:id "ALV-CAD-125-NEG" :kind :negative :status :scenario :fixture "Use (sssetfirst nil ss) outside active command" :expect :no-finding)
    (:id "ALV-CAD-125-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-126" :revision 1 :category :cad :volume :cad
   :title "Queued automation command assumed completed before following Lisp operation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-traces :host-state :effects :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Queued automation command assumed completed before following Lisp operation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLA-POSTCOMMAND")
   :tests (
    (:id "ALV-CAD-126-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25/V27 measured VLA-SENDCOMMAND queue behavior in VLA-POSTCOMMAND entry; queued LINE followed immediately by ENTLAST as new result" :expect :finding)
    (:id "ALV-CAD-126-NEG" :kind :negative :status :scenario :fixture "Use verified completion event or synchronous programmatic creation and resulting object" :expect :no-finding)
    (:id "ALV-CAD-126-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-127" :revision 1 :category :cad :volume :cad
   :title "BricsCAD empty extents sentinel treated as real bounding box"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BricsCAD empty extents sentinel treated as real bounding box" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-GETGEOMEXTENTS")
   :tests (
    (:id "ALV-CAD-127-POS" :kind :positive :status :scenario :fixture "BricsCAD V25.2/V27.1; (vl-getgeomextents nil) consumed as nonempty bounds, min > max" :expect :finding)
    (:id "ALV-CAD-127-NEG" :kind :negative :status :scenario :fixture "Check input nonempty and verify ordered extents; handle nil and empty sentinel" :expect :no-finding)
    (:id "ALV-CAD-127-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-128" :revision 1 :category :cad :volume :cad
   :title "SETSCALES adds scales rather than replacing existing scales"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "SETSCALES adds scales rather than replacing existing scales" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-ANNOTATIVE-SETSCALES")
   :tests (
    (:id "ALV-CAD-128-POS" :kind :positive :status :scenario :fixture "BricsCAD; known object has scale A; request only B, then assume A gone" :expect :finding)
    (:id "ALV-CAD-128-NEG" :kind :negative :status :scenario :fixture "Explicitly remove/reset previous scales and verify resulting named scales" :expect :no-finding)
    (:id "ALV-CAD-128-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-129" :revision 1 :category :cad :volume :cad
   :title "BricsCAD subentity add without existing set assumed to add requested part"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BricsCAD subentity add without existing set assumed to add requested part" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-SUBENT-SSADD")
   :tests (
    (:id "ALV-CAD-129-POS" :kind :positive :status :scenario :fixture "Measured implementation; (setq ss (vl-subent-ssadd def)) then assume nonempty" :expect :finding)
    (:id "ALV-CAD-129-NEG" :kind :negative :status :scenario :fixture "Create set and call (vl-subent-ssadd def ss), validate part and result" :expect :no-finding)
    (:id "ALV-CAD-129-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DXF-012" :revision 1 :category :dxf :volume :cad
   :title "Omitted DXF field in ENTMOD treated as deletion"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dxf-schema :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Omitted DXF field in ENTMOD treated as deletion" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ENTMOD")
   :tests (
    (:id "ALV-DXF-012-POS" :kind :positive :status :scenario :fixture "Measured both families; remove group 62 from ENTGET list and ENTMOD expecting color removed" :expect :finding)
    (:id "ALV-DXF-012-NEG" :kind :negative :status :scenario :fixture "Use explicit semantic reset (62 . 256) for ByLayer where supported, or verified field-specific deletion" :expect :no-finding)
    (:id "ALV-DXF-012-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DXF-013" :revision 1 :category :dxf :volume :cad
   :title "BricsCAD class-specific DXF edits omit required subclass marker"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dxf-schema :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BricsCAD class-specific DXF edits omit required subclass marker" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ENTMOD")
   :tests (
    (:id "ALV-DXF-013-POS" :kind :positive :status :scenario :fixture "BricsCAD V25.2/V27.1 measured; LINE ENTMOD partial list contains code 10 but no AcDbLine marker; assumes point changed" :expect :finding)
    (:id "ALV-DXF-013-NEG" :kind :negative :status :scenario :fixture "Include verified (100 . \"AcDbLine\") before LINE class data, check effect" :expect :no-finding)
    (:id "ALV-DXF-013-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DXF-014" :revision 1 :category :dxf :volume :cad
   :title "Conflicting duplicate singleton DXF fields in edit list"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dxf-schema :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Conflicting duplicate singleton DXF fields in edit list" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ENTMOD")
   :tests (
    (:id "ALV-DXF-014-POS" :kind :positive :status :scenario :fixture "ENTMOD on known LINE; two conflicting group 62 values, assume first wins although measured last wins" :expect :finding)
    (:id "ALV-DXF-014-NEG" :kind :negative :status :scenario :fixture "Supply one group 62 entry; do not flag legitimate repeatable schema groups" :expect :no-finding)
    (:id "ALV-DXF-014-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DXF-015" :revision 1 :category :dxf :volume :cad
   :title "Xdata uses application name absent from registered APPID table"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dxf-schema :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Xdata uses application name absent from registered APPID table" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: XDSIZE" "AutoLISP Spec 0.14.87 / Function Entry: REGAPP")
   :tests (
    (:id "ALV-DXF-015-POS" :kind :positive :status :scenario :fixture "AutoCAD documented; XDSIZE on valid extended data list with known unregistered app name" :expect :finding)
    (:id "ALV-DXF-015-NEG" :kind :negative :status :scenario :fixture "Register/check APPID before measuring or writing xdata" :expect :no-finding)
    (:id "ALV-DXF-015-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DXF-016" :revision 1 :category :dxf :volume :cad
   :title "Unbalanced xdata control braces"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dxf-schema :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Unbalanced xdata control braces" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: XDSIZE")
   :tests (
    (:id "ALV-DXF-016-POS" :kind :positive :status :scenario :fixture "XDSIZE on literal application data with unmatched group 1002 opening brace" :expect :finding)
    (:id "ALV-DXF-016-NEG" :kind :negative :status :scenario :fixture "Balanced 1002 open/close control groups under registered app name" :expect :no-finding)
    (:id "ALV-DXF-016-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DXF-017" :revision 1 :category :dxf :volume :cad
   :title "Xdata insertion exceeds remaining per-entity capacity"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dxf-schema :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Xdata insertion exceeds remaining per-entity capacity" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: XDROOM" "AutoLISP Spec 0.14.87 / Function Entry: XDSIZE" "AutoLISP Spec 0.14.87 / Function Entry: ENTMOD")
   :tests (
    (:id "ALV-DXF-017-POS" :kind :positive :status :scenario :fixture "Verified entity XDROOM 100 bytes, new XDSIZE 200 bytes, append without replacing existing data" :expect :finding)
    (:id "ALV-DXF-017-NEG" :kind :negative :status :scenario :fixture "Check net size against available room or reduce data before update" :expect :no-finding)
    (:id "ALV-DXF-017-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-003" :revision 1 :category :geo :volume :cad
   :title "Mixed-dimensional points silently discard Z in spatial calculation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Mixed-dimensional points silently discard Z in spatial calculation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: DISTANCE" "AutoLISP Spec 0.14.87 / Function Entry: INTERS")
   :tests (
    (:id "ALV-GEO-003-POS" :kind :positive :status :scenario :fixture "Require 3D distance; (distance '(0 0) '(0 0 8)) projects to 2D" :expect :finding)
    (:id "ALV-GEO-003-NEG" :kind :negative :status :scenario :fixture "Supply both explicit 3D points in same frame with intended elevations" :expect :no-finding)
    (:id "ALV-GEO-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-004" :revision 1 :category :geo :volume :cad
   :title "ANGLE result fed to POLAR assumes same angular reference on rotated plane"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ANGLE result fed to POLAR assumes same angular reference on rotated plane" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ANGLE" "AutoLISP Spec 0.14.87 / Function Entry: POLAR")
   :tests (
    (:id "ALV-GEO-004-POS" :kind :positive :status :scenario :fixture "Known non-world construction plane; (polar p (angle p q) d) requires intended direction preserved, frames differ under documented contract" :expect :finding)
    (:id "ALV-GEO-004-NEG" :kind :negative :status :scenario :fixture "Use verified explicit coordinate/angle conversion or prove frames coincide" :expect :no-finding)
    (:id "ALV-GEO-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-005" :revision 1 :category :geo :volume :cad
   :title "TEXTBOX local bounds used as absolute drawing coordinates"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "TEXTBOX local bounds used as absolute drawing coordinates" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: TEXTBOX")
   :tests (
    (:id "ALV-GEO-005-POS" :kind :positive :status :scenario :fixture "Text has nonzero insertion or rotation; use textbox corners directly as WCS rectangle" :expect :finding)
    (:id "ALV-GEO-005-NEG" :kind :negative :status :scenario :fixture "Transform local bounds with verified entity origin/orientation/OCS" :expect :no-finding)
    (:id "ALV-GEO-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-006" :revision 1 :category :geo :volume :cad
   :title "Unknown coordinate-system code passed to TRANS"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Unknown coordinate-system code passed to TRANS" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: TRANS")
   :tests (
    (:id "ALV-GEO-006-POS" :kind :positive :status :scenario :fixture "Known (trans '(1 2 3) 0 99) and required coordinate conversion; invalid code behavior diverges" :expect :finding)
    (:id "ALV-GEO-006-NEG" :kind :negative :status :scenario :fixture "Use documented 0/1/2/3 or valid entity/normal under target contract" :expect :no-finding)
    (:id "ALV-GEO-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-007" :revision 1 :category :geo :volume :cad
   :title "NENTSEL matrix used as NENTSELP or ActiveX 4x4 transformation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "NENTSEL matrix used as NENTSELP or ActiveX 4x4 transformation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: NENTSEL" "AutoLISP Spec 0.14.87 / Function Entry: NENTSELP" "AutoLISP Spec 0.14.87 / Function Entry: VLAX-TMATRIX")
   :tests (
    (:id "ALV-GEO-007-POS" :kind :positive :status :scenario :fixture "Known block pick, pass 4-by-3 NENTSEL matrix as required 4-by-4 format" :expect :finding)
    (:id "ALV-GEO-007-NEG" :kind :negative :status :scenario :fixture "Use verified conversion or NENTSELP with compatible orientation and shape" :expect :no-finding)
    (:id "ALV-GEO-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-008" :revision 1 :category :geo :volume :cad
   :title "Invalid OSNAP mode silently returns original point on some targets"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Invalid OSNAP mode silently returns original point on some targets" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: OSNAP")
   :tests (
    (:id "ALV-GEO-008-POS" :kind :positive :status :scenario :fixture "Measured AutoCAD 2022 and BricsCAD V25/V26; (osnap '(0 0) \"_bogus\") assumed snapped result" :expect :finding)
    (:id "ALV-GEO-008-NEG" :kind :negative :status :scenario :fixture "Use known supported mode and check result, allow missing snap" :expect :no-finding)
    (:id "ALV-GEO-008-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-INPUT-006" :revision 1 :category :input :volume :cad
   :title "GETSTRING default blank-termination violates whole-text input requirement"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "GETSTRING default blank-termination violates whole-text input requirement" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: GETSTRING")
   :tests (
    (:id "ALV-INPUT-006-POS" :kind :positive :status :scenario :fixture "Prompt for full name with (getstring \"Name: \") or omitted flag under contract with spaces" :expect :finding)
    (:id "ALV-INPUT-006-NEG" :kind :negative :status :scenario :fixture "Use (getstring T \"Name: \") and handle nil/length" :expect :no-finding)
    (:id "ALV-INPUT-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-INPUT-007" :revision 1 :category :input :volume :cad
   :title "GETINT cannot accept required value beyond interactive 16-bit range"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :project-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "GETINT cannot accept required value beyond interactive 16-bit range" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: GETINT")
   :tests (
    (:id "ALV-INPUT-007-POS" :kind :positive :status :scenario :fixture "Input contract requires 40000; GETINT loop cannot accept expected value on measured targets" :expect :finding)
    (:id "ALV-INPUT-007-NEG" :kind :negative :status :scenario :fixture "Use validated string/number input supporting required range instead" :expect :no-finding)
    (:id "ALV-INPUT-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-INPUT-008" :revision 1 :category :input :volume :cad
   :title "Transient vector list contains unmatched endpoint"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Transient vector list contains unmatched endpoint" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: GRVECS")
   :tests (
    (:id "ALV-INPUT-008-POS" :kind :positive :status :scenario :fixture "Measured (grvecs '(1 (0 0))) malformed color and single point" :expect :finding)
    (:id "ALV-INPUT-008-NEG" :kind :negative :status :scenario :fixture "Provide paired endpoints, e.g. (grvecs '(1 (0 0) (1 1)))" :expect :no-finding)
    (:id "ALV-INPUT-008-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DCL-002" :revision 1 :category :dcl :volume :cad
   :title "LOAD_DIALOG nonpositive handle tested only for Lisp truth"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :lifetimes)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "LOAD_DIALOG nonpositive handle tested only for Lisp truth" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: LOAD_DIALOG")
   :tests (
    (:id "ALV-DCL-002-POS" :kind :positive :status :scenario :fixture "Missing DCL file; (if (setq id (load_dialog file)) (new_dialog \"x\" id)) accepts negative failure integer" :expect :finding)
    (:id "ALV-DCL-002-NEG" :kind :negative :status :scenario :fixture "Check (and (numberp id) (> id 0)) before NEW_DIALOG or UNLOAD_DIALOG" :expect :no-finding)
    (:id "ALV-DCL-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DCL-003" :revision 1 :category :dcl :volume :cad
   :title "ADD_LIST or END_LIST outside active list update"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dcl-tiles :lifetimes :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ADD_LIST or END_LIST outside active list update" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: START_LIST" "AutoLISP Spec 0.14.87 / Function Entry: ADD_LIST" "AutoLISP Spec 0.14.87 / Function Entry: END_LIST")
   :tests (
    (:id "ALV-DCL-003-POS" :kind :positive :status :scenario :fixture "ADD_LIST reached without successful START_LIST" :expect :finding)
    (:id "ALV-DCL-003-NEG" :kind :negative :status :scenario :fixture "Successful START_LIST dominates ADD_LIST and paired END_LIST" :expect :no-finding)
    (:id "ALV-DCL-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DCL-004" :revision 1 :category :dcl :volume :cad
   :title "SET_TILE called during active list update"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dcl-tiles :lifetimes :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "SET_TILE called during active list update" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: START_LIST" "AutoLISP Spec 0.14.87 / Function Entry: END_LIST" "AutoLISP Spec 0.14.87 / Function Entry: SET_TILE")
   :tests (
    (:id "ALV-DCL-004-POS" :kind :positive :status :scenario :fixture "START_LIST success, SET_TILE before END_LIST" :expect :finding)
    (:id "ALV-DCL-004-NEG" :kind :negative :status :scenario :fixture "Finish END_LIST before SET_TILE" :expect :no-finding)
    (:id "ALV-DCL-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DCL-005" :revision 1 :category :dcl :volume :cad
   :title "Image drawing outside active image update"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dcl-tiles :lifetimes :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Image drawing outside active image update" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: START_IMAGE" "AutoLISP Spec 0.14.87 / Function Entry: END_IMAGE" "AutoLISP Spec 0.14.87 / Function Entry: FILL_IMAGE" "AutoLISP Spec 0.14.87 / Function Entry: SLIDE_IMAGE" "AutoLISP Spec 0.14.87 / Function Entry: VECTOR_IMAGE")
   :tests (
    (:id "ALV-DCL-005-POS" :kind :positive :status :scenario :fixture "FILL_IMAGE reached before successful START_IMAGE" :expect :finding)
    (:id "ALV-DCL-005-NEG" :kind :negative :status :scenario :fixture "Start image successfully, draw, and END_IMAGE" :expect :no-finding)
    (:id "ALV-DCL-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DCL-006" :revision 1 :category :dcl :volume :cad
   :title "GET_ATTR static DCL attribute mistaken for current tile value"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dcl-tiles :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "GET_ATTR static DCL attribute mistaken for current tile value" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: GET_ATTR" "AutoLISP Spec 0.14.87 / Function Entry: GET_TILE")
   :tests (
    (:id "ALV-DCL-006-POS" :kind :positive :status :scenario :fixture "User changes tile value; (get_attr \"field\" \"value\") consumed as current user value" :expect :finding)
    (:id "ALV-DCL-006-NEG" :kind :negative :status :scenario :fixture "Use (get_tile \"field\") in active dialog for live value" :expect :no-finding)
    (:id "ALV-DCL-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DCL-007" :revision 1 :category :dcl :volume :cad
   :title "Default START_LIST operation clears existing items despite append intent"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dcl-tiles :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Default START_LIST operation clears existing items despite append intent" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: START_LIST")
   :tests (
    (:id "ALV-DCL-007-POS" :kind :positive :status :scenario :fixture "Known populated tile; (start_list \"items\") then add_list expected to preserve old entries" :expect :finding)
    (:id "ALV-DCL-007-NEG" :kind :negative :status :scenario :fixture "Use (start_list \"items\" 2) for append, then END_LIST" :expect :no-finding)
    (:id "ALV-DCL-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-004" :revision 1 :category :obj :volume :cad
   :title "Property existence check mistaken for writability"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Property existence check mistaken for writability" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-PROPERTY-AVAILABLE-P" "AutoLISP Spec 0.14.87 / Function Entry: VLAX-PUT-PROPERTY")
   :tests (
    (:id "ALV-OBJ-004-POS" :kind :positive :status :scenario :fixture "Known read-only property; (if (vlax-property-available-p o 'P) (vlax-put-property o 'P value))" :expect :finding)
    (:id "ALV-OBJ-004-NEG" :kind :negative :status :scenario :fixture "Use writable check (vlax-property-available-p o 'P T) and target contract" :expect :no-finding)
    (:id "ALV-OBJ-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-005" :revision 1 :category :obj :volume :cad
   :title "Partial SAFEARRAY fill leaves elements with previous values"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Partial SAFEARRAY fill leaves elements with previous values" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-SAFEARRAY-FILL")
   :tests (
    (:id "ALV-OBJ-005-POS" :kind :positive :status :scenario :fixture "Known 3-element array; fill '(1 2) and consume all 3 as freshly initialized" :expect :finding)
    (:id "ALV-OBJ-005-NEG" :kind :negative :status :scenario :fixture "Provide exactly expected shape or explicitly initialize remaining elements" :expect :no-finding)
    (:id "ALV-OBJ-005-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-006" :revision 1 :category :obj :volume :cad
   :title "SAFEARRAY traversal assumes zero lower bound"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "SAFEARRAY traversal assumes zero lower bound" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-SAFEARRAY-GET-L-BOUND" "AutoLISP Spec 0.14.87 / Function Entry: VLAX-SAFEARRAY-GET-U-BOUND" "AutoLISP Spec 0.14.87 / Function Entry: VLAX-SAFEARRAY-GET-ELEMENT")
   :tests (
    (:id "ALV-OBJ-006-POS" :kind :positive :status :scenario :fixture "Safearray created with bounds (1 . 3); access indices 0 through 2" :expect :finding)
    (:id "ALV-OBJ-006-NEG" :kind :negative :status :scenario :fixture "Use actual lower/upper bounds per dimension, not assumed zero origin" :expect :no-finding)
    (:id "ALV-OBJ-006-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-007" :revision 1 :category :obj :volume :cad
   :title "Unsupported runtime value persisted as LDATA"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Unsupported runtime value persisted as LDATA" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-LDATA-PUT" "AutoLISP Spec 0.14.87 / Function Entry: VLAX-LDATA-TEST")
   :tests (
    (:id "ALV-OBJ-007-POS" :kind :positive :status :scenario :fixture "Target contract excludes FILE descriptor from persistent values; attempt VLAX-LDATA-PUT with live file descriptor" :expect :finding)
    (:id "ALV-OBJ-007-NEG" :kind :negative :status :scenario :fixture "Store supported data or guard via verified VLAX-LDATA-TEST" :expect :no-finding)
    (:id "ALV-OBJ-007-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-008" :revision 1 :category :obj :volume :cad
   :title "Persistent reactor installed without persistent callback availability"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :event-contracts :lifetimes :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Persistent reactor installed without persistent callback availability" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLR-PERS" "AutoLISP Spec 0.14.87 / Function Entry: VLR-PERS-RELEASE")
   :tests (
    (:id "ALV-OBJ-008-POS" :kind :positive :status :scenario :fixture "Save drawing with persistent reactor whose callback provider is only temporary session-loaded code, reopen under declared environment" :expect :finding)
    (:id "ALV-OBJ-008-NEG" :kind :negative :status :scenario :fixture "Ensure callback provider restored on reopen or use transient reactor and controlled registration" :expect :no-finding)
    (:id "ALV-OBJ-008-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-016" :revision 1 :category :cmd :volume :cad
   :title "Command attempts to freeze current layer"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-traces :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Command attempts to freeze current layer" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -LAYER" "AutoLISP Spec 0.14.87 / Command Entry: LAYFRZ")
   :tests (
    (:id "ALV-CMD-016-POS" :kind :positive :status :scenario :fixture "Known CLAYER \"A\"; verified -LAYER Freeze A option trace" :expect :finding)
    (:id "ALV-CMD-016-NEG" :kind :negative :status :scenario :fixture "Make another eligible layer current before freezing A, restore only if thawed" :expect :no-finding)
    (:id "ALV-CMD-016-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-017" :revision 1 :category :cmd :volume :cad
   :title "Command attempts to delete a protected or referenced scale"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-traces :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Command attempts to delete a protected or referenced scale" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -SCALELISTEDIT" "AutoLISP Spec 0.14.87 / Command Entry: SCALELISTEDIT")
   :tests (
    (:id "ALV-CMD-017-POS" :kind :positive :status :scenario :fixture "Known current/annotatively referenced scale; -SCALELISTEDIT Delete that scale" :expect :finding)
    (:id "ALV-CMD-017-NEG" :kind :negative :status :scenario :fixture "Use eligible unreferenced scale or change reference/state first" :expect :no-finding)
    (:id "ALV-CMD-017-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-018" :revision 1 :category :cmd :volume :cad
   :title "Command used outside its required drawing-space context"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-traces :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Command used outside its required drawing-space context" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: ALIGNSPACE" "AutoLISP Spec 0.14.87 / Command Entry: PLACEVIEW" "AutoLISP Spec 0.14.87 / Command Entry: VPSYNC" "AutoLISP Spec 0.14.87 / Command Entry: DMTHREAD" "AutoLISP Spec 0.14.87 / Command Entry: SOLPROF")
   :tests (
    (:id "ALV-CMD-018-POS" :kind :positive :status :scenario :fixture "Verified ALIGNSPACE trace in model-space-only situation; contract requires paper space" :expect :finding)
    (:id "ALV-CMD-018-NEG" :kind :negative :status :scenario :fixture "Use command in proven required space and other eligibility conditions" :expect :no-finding)
    (:id "ALV-CMD-018-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-019" :revision 1 :category :cmd :volume :cad
   :title "MINSERT result selected for EXPLODE despite nonexplodable contract"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-traces :host-state :abstract-values :dxf-schema)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "MINSERT result selected for EXPLODE despite nonexplodable contract" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: MINSERT")
   :tests (
    (:id "ALV-CMD-019-POS" :kind :positive :status :scenario :fixture "Known MINSERT rectangular array; EXPLODE trace selects only that entity intending ordinary exploded results" :expect :finding)
    (:id "ALV-CMD-019-NEG" :kind :negative :status :scenario :fixture "Use individually constructed inserts or verified compatible representation" :expect :no-finding)
    (:id "ALV-CMD-019-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DCL-008" :revision 1 :category :dcl :volume :cad
   :title "SET_TILE called during active image update"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dcl-tiles :lifetimes :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "SET_TILE called during active image update" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: START_IMAGE" "AutoLISP Spec 0.14.87 / Function Entry: END_IMAGE" "AutoLISP Spec 0.14.87 / Function Entry: SET_TILE")
   :tests (
    (:id "ALV-DCL-008-POS" :kind :positive :status :scenario :fixture "Successful START_IMAGE, SET_TILE before END_IMAGE" :expect :finding)
    (:id "ALV-DCL-008-NEG" :kind :negative :status :scenario :fixture "Call END_IMAGE before SET_TILE" :expect :no-finding)
    (:id "ALV-DCL-008-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-131" :revision 1 :category :cad :volume :cad
   :title "Unknown scale name silently omitted despite success"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Unknown scale name silently omitted despite success" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-ANNOTATIVE-SETSCALES")
   :tests (
    (:id "ALV-CAD-131-POS" :kind :positive :status :scenario :fixture "BricsCAD; request unknown scale name and treat T as proof it was added" :expect :finding)
    (:id "ALV-CAD-131-NEG" :kind :negative :status :scenario :fixture "Resolve scale names against current drawing and verify returned scale list" :expect :no-finding)
    (:id "ALV-CAD-131-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-SEL-010" :revision 1 :category :sel :volume :cad
   :title "Failed SSDEL result assigned over still-live selection set"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Failed SSDEL result assigned over still-live selection set" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SSDEL")
   :tests (
    (:id "ALV-SEL-010-POS" :kind :positive :status :scenario :fixture "Known ss lacks e, then (setq ss (ssdel e ss)) loses reference to the original set" :expect :finding)
    (:id "ALV-SEL-010-NEG" :kind :negative :status :scenario :fixture "Check membership before deletion or preserve ss and handle nil result" :expect :no-finding)
    (:id "ALV-SEL-010-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-SEL-011" :revision 1 :category :sel :volume :cad
   :title "SSNAMEX descriptor payload used without selection-kind discrimination"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "SSNAMEX descriptor payload used without selection-kind discrimination" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SSNAMEX")
   :tests (
    (:id "ALV-SEL-011-POS" :kind :positive :status :scenario :fixture "Known SSADD element has selection ID 0, yet code reads pick point payload" :expect :finding)
    (:id "ALV-SEL-011-NEG" :kind :negative :status :scenario :fixture "Branch by selection ID and validate descriptor shape before reading pick-only data" :expect :no-finding)
    (:id "ALV-SEL-011-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-010" :revision 1 :category :obj :volume :cad
   :title "BricsCAD-only entity-name argument to VLAX-ERASED-P used portably"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "BricsCAD-only entity-name argument to VLAX-ERASED-P used portably" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-ERASED-P")
   :tests (
    (:id "ALV-OBJ-010-POS" :kind :positive :status :scenario :fixture "BricsCAD V25.2/V27.1 accepts ENAME by probe; required AutoCAD contract expects VLA-object; (vlax-erased-p e)" :expect :finding)
    (:id "ALV-OBJ-010-NEG" :kind :negative :status :scenario :fixture "Use verified common VLA-object contract or target-guarded entity liveness test" :expect :no-finding)
    (:id "ALV-OBJ-010-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-009" :revision 1 :category :io :volume :cad
   :title "Path-component extraction treated as filesystem existence test"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Path-component extraction treated as filesystem existence test" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-FILENAME-BASE" "AutoLISP Spec 0.14.87 / Function Entry: VL-FILENAME-DIRECTORY")
   :tests (
    (:id "ALV-IO-009-POS" :kind :positive :status :scenario :fixture "Known nonexistent file; (if (vl-filename-base p) (load p)) assumes path exists" :expect :finding)
    (:id "ALV-IO-009-NEG" :kind :negative :status :scenario :fixture "Use FINDFILE or appropriate existence predicate and handle failure" :expect :no-finding)
    (:id "ALV-IO-009-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-132" :revision 1 :category :cad :volume :cad
   :title "CMDACTIVE bit mask compared to singleton value despite testing one active flag"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "CMDACTIVE bit mask compared to singleton value despite testing one active flag" :anchor "Offending system-variable use and state dependency"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: CMDACTIVE")
   :tests (
    (:id "ALV-CAD-132-POS" :kind :positive :status :scenario :fixture "Known target CMDACTIVE bit mask and intent ordinary command active independent of script flag; (= (getvar \"CMDACTIVE\") 1) fails when ordinary and script bits set" :expect :finding)
    (:id "ALV-CAD-132-NEG" :kind :negative :status :scenario :fixture "Use (not (zerop (logand (getvar \"CMDACTIVE\") 1))) under verified bit assignment; exact equality acceptable when intent is exact state" :expect :no-finding)
    (:id "ALV-CAD-132-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the verified target-specific state, bit assignment or restart semantics; do not emit confirmed finding." :expect :inconclusive)
   ))
  (:id "ALV-CAD-133" :revision 1 :category :cad :volume :cad
   :title "Restart-level LISPSYS change assumed immediately effective"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Restart-level LISPSYS change assumed immediately effective" :anchor "Offending system-variable use and state dependency"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: LISPSYS" "AutoLISP Spec 0.14.87 / Normative Rules: Source-File and File-Stream Encoding")
   :tests (
    (:id "ALV-CAD-133-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 Windows LISPSYS 0; (setvar \"LISPSYS\" 1) then immediately OPEN with Unicode engine-only optional argument; no restart" :expect :finding)
    (:id "ALV-CAD-133-NEG" :kind :negative :status :scenario :fixture "Choose verified current Unicode engine at session start or restart before relying on new mode; avoid assuming vendor coverage" :expect :no-finding)
    (:id "ALV-CAD-133-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the verified target-specific state, bit assignment or restart semantics; do not emit confirmed finding." :expect :inconclusive)
   ))
  (:id "ALV-CAD-134" :revision 1 :category :cad :volume :cad
   :title "GETCNAME success mistaken for proof of available executable command"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :availability :host-state :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness" "portability") :waiver :policy
   :parameters ()
   :message "GETCNAME success mistaken for proof of available executable command" :anchor "Offending command-availability inference"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: GETCNAME" "AutoLISP Spec companion / command-availability-measured.sexp and Function Entry: GETCNAME")
   :tests (
    (:id "ALV-CAD-134-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 measured command availability table marks name also a sysvar, GETCNAME returns untranslated name; code uses that alone as proof command is registered" :expect :finding)
    (:id "ALV-CAD-134-NEG" :kind :negative :status :scenario :fixture "Use target-qualified command catalogue and real executable-command capability evidence; do not infer availability from GETCNAME alone" :expect :no-finding)
    (:id "ALV-CAD-134-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove command identity, product/mode or registration evidence; no confirmed availability inference." :expect :inconclusive)
   ))
  (:id "ALV-CAD-135" :revision 1 :category :cad :volume :cad
   :title "GETCNAME failure mistaken for proof command is globally absent"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :availability :host-state :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness" "portability") :waiver :policy
   :parameters ()
   :message "GETCNAME failure mistaken for proof command is globally absent" :anchor "Offending command-availability inference"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: GETCNAME" "AutoLISP Spec companion / command-availability-measured.sexp and command-prompts-notes.sexp; Function Entry: GETCNAME")
   :tests (
    (:id "ALV-CAD-135-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 accoreconsole GETCNAME missing for GUI-only or on-demand command; code declares that command unavailable on all AutoCAD configurations" :expect :finding)
    (:id "ALV-CAD-135-NEG" :kind :negative :status :scenario :fixture "Qualify by host GUI/core console, lazy loading, installed modules and product version; unresolved if only missing measurement" :expect :no-finding)
    (:id "ALV-CAD-135-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove command identity, product/mode or registration evidence; no confirmed availability inference." :expect :inconclusive)
   ))
  (:id "ALV-DIA-136" :revision 1 :category :dia :volume :cad
   :title "Sunday weekday code assumed invariant between vendors"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Sunday weekday code assumed invariant between vendors" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-FILE-SYSTIME")
   :tests (
    (:id "ALV-DIA-136-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 Sunday=0, BricsCAD V25/V26 Sunday=7; (= (nth 2 stamp) 0) used as portable Sunday test" :expect :finding)
    (:id "ALV-DIA-136-NEG" :kind :negative :status :scenario :fixture "After validating stamp and day in 0..7, normalize (rem (nth 2 stamp) 7) or check both 0 and 7" :expect :no-finding)
    (:id "ALV-DIA-136-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-137" :revision 1 :category :dia :volume :cad
   :title "Exact locale code assumed invariant between vendors"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Exact locale code assumed invariant between vendors" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: LOCALE")
   :tests (
    (:id "ALV-DIA-137-POS" :kind :positive :status :scenario :fixture "French AutoCAD 2022 and BricsCAD V25/V26 required; (= (getvar \"LOCALE\") \"FR\") used as universal French guard" :expect :finding)
    (:id "ALV-DIA-137-NEG" :kind :negative :status :scenario :fixture "Normalize product-specific language codes under specified locale mapping" :expect :no-finding)
    (:id "ALV-DIA-137-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-138" :revision 1 :category :dia :volume :cad
   :title "Enabling LOGFILEMODE assumed to create a file in all host modes"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :file-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Enabling LOGFILEMODE assumed to create a file in all host modes" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: LOGFILEMODE" "AutoLISP Spec 0.14.87 / System Variable Entry: LOGFILENAME")
   :tests (
    (:id "ALV-DIA-138-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS batch measured no file; set LOGFILEMODE to 1 then assume log can be opened" :expect :finding)
    (:id "ALV-DIA-138-NEG" :kind :negative :status :scenario :fixture "Check actual file creation and provide explicit log sink where required" :expect :no-finding)
    (:id "ALV-DIA-138-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-139" :revision 1 :category :dia :volume :cad
   :title "Command history log assumed to include Lisp output"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Command history log assumed to include Lisp output" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: LOGFILEMODE" "AutoLISP Spec 0.14.87 / Function Entry: PRINC")
   :tests (
    (:id "ALV-DIA-139-POS" :kind :positive :status :scenario :fixture "BricsCAD V25 Windows measured; PRINC audit record assumed captured by enabled LOGFILEMODE" :expect :finding)
    (:id "ALV-DIA-139-NEG" :kind :negative :status :scenario :fixture "Write audit record through explicitly owned file sink" :expect :no-finding)
    (:id "ALV-DIA-139-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-010" :revision 1 :category :io :volume :cad
   :title "Recursive directory traversal follows dot or dot-dot entries"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Recursive directory traversal follows dot or dot-dot entries" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-DIRECTORY-FILES")
   :tests (
    (:id "ALV-IO-010-POS" :kind :positive :status :scenario :fixture "Verified directory-list contract includes \".\" and \"..\"; recursively visit every returned directory with no exclusion" :expect :finding)
    (:id "ALV-IO-010-NEG" :kind :negative :status :scenario :fixture "Exclude \".\" and \"..\", enforce root boundary and handle cycles" :expect :no-finding)
    (:id "ALV-IO-010-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-011" :revision 1 :category :io :volume :cad
   :title "Directory entry basename consumed as full pathname"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Directory entry basename consumed as full pathname" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-DIRECTORY-FILES")
   :tests (
    (:id "ALV-IO-011-POS" :kind :positive :status :scenario :fixture "Enumerate a directory different from explicit working/search base, then OPEN returned basename intending that directory" :expect :finding)
    (:id "ALV-IO-011-NEG" :kind :negative :status :scenario :fixture "Join returned name with enumerated directory using verified path semantics" :expect :no-finding)
    (:id "ALV-IO-011-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-012" :revision 1 :category :io :volume :cad
   :title "Zero file size mistaken for proof of empty regular file"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Zero file size mistaken for proof of empty regular file" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-FILE-SIZE" "AutoLISP Spec 0.14.87 / Function Entry: VL-FILE-DIRECTORY-P")
   :tests (
    (:id "ALV-IO-012-POS" :kind :positive :status :scenario :fixture "Known directory, (zerop (vl-file-size p)) used to assert empty regular file" :expect :finding)
    (:id "ALV-IO-012-NEG" :kind :negative :status :scenario :fixture "Discriminate directories and NIL failure before testing zero length" :expect :no-finding)
    (:id "ALV-IO-012-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-013" :revision 1 :category :io :volume :cad
   :title "Extension including period passed to extension contract excluding period"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Extension including period passed to extension contract excluding period" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-FILENAME-EXTENSION" "AutoLISP Spec 0.14.87 / Function Entry: VL-FILENAME-MKTEMP")
   :tests (
    (:id "ALV-IO-013-POS" :kind :positive :status :scenario :fixture "Known (vl-filename-extension \"a.txt\") returns \".txt\"; passed unchanged as MKTEMP extension where contract excludes period" :expect :finding)
    (:id "ALV-IO-013-NEG" :kind :negative :status :scenario :fixture "Remove one leading period after checking extension exists" :expect :no-finding)
    (:id "ALV-IO-013-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-014" :revision 1 :category :io :volume :cad
   :title "File timestamp list assumed to have exactly documented or measured arity"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "File timestamp list assumed to have exactly documented or measured arity" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-FILE-SYSTIME")
   :tests (
    (:id "ALV-IO-014-POS" :kind :positive :status :scenario :fixture "Required contract includes observed eight fields and documented seven; reject every timestamp not length 7 or read milliseconds unconditionally" :expect :finding)
    (:id "ALV-IO-014-NEG" :kind :negative :status :scenario :fixture "Require first seven fields; discriminate optional eighth before use" :expect :no-finding)
    (:id "ALV-IO-014-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-015" :revision 1 :category :io :volume :cad
   :title "Raw encoded byte mistaken for decoded character"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Raw encoded byte mistaken for decoded character" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: READ-CHAR")
   :tests (
    (:id "ALV-IO-015-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS UTF-8 file containing é; each READ-CHAR result interpreted as complete Unicode character" :expect :finding)
    (:id "ALV-IO-015-NEG" :kind :negative :status :scenario :fixture "Use verified decoding or line-oriented text input" :expect :no-finding)
    (:id "ALV-IO-015-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-016" :revision 1 :category :io :volume :cad
   :title "WRITE-CHAR used for exact byte serialization on multibyte platform"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "WRITE-CHAR used for exact byte serialization on multibyte platform" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: WRITE-CHAR" "AutoLISP Spec 0.14.87 / Function Entry: READ-CHAR")
   :tests (
    (:id "ALV-IO-016-POS" :kind :positive :status :scenario :fixture "Exact single byte 233 required; (write-char 233 f) on measured BricsCAD V26 macOS writes C3 A9" :expect :finding)
    (:id "ALV-IO-016-NEG" :kind :negative :status :scenario :fixture "Use verified binary output mechanism or explicitly select and verify single-byte contract" :expect :no-finding)
    (:id "ALV-IO-016-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-017" :revision 1 :category :io :volume :cad
   :title "Unrepresentable text silently replaced or escaped by output encoding"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Unrepresentable text silently replaced or escaped by output encoding" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: WRITE-LINE" "AutoLISP Spec 0.14.87 / Function Entry: PRINC" "AutoLISP Spec 0.14.87 / Function Entry: PRIN1" "AutoLISP Spec 0.14.87 / Function Entry: PRINT")
   :tests (
    (:id "ALV-IO-017-POS" :kind :positive :status :scenario :fixture "Lossless text contract; known U+4E2D written to measured BricsCAD V25 Windows default encoding via WRITE-LINE becomes question mark" :expect :finding)
    (:id "ALV-IO-017-NEG" :kind :negative :status :scenario :fixture "Use verified encoding and round-trip validation; representable ASCII is safe for this predicate" :expect :no-finding)
    (:id "ALV-IO-017-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-018" :revision 1 :category :io :volume :cad
   :title "Display printing mistaken for readable Lisp serialization"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Display printing mistaken for readable Lisp serialization" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: PRINC" "AutoLISP Spec 0.14.87 / Function Entry: PRIN1" "AutoLISP Spec 0.14.87 / Function Entry: READ")
   :tests (
    (:id "ALV-IO-018-POS" :kind :positive :status :scenario :fixture "String \"a b\" emitted with PRINC then expected to recover identical string via READ" :expect :finding)
    (:id "ALV-IO-018-NEG" :kind :negative :status :scenario :fixture "Use PRIN1 under verified reader/printer and encoding contract, validate complete input" :expect :no-finding)
    (:id "ALV-IO-018-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-ERR-002" :revision 1 :category :err :volume :cad
   :title "Undocumented ERROR message used as stable classification key"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Undocumented ERROR message used as stable classification key" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ERROR")
   :tests (
    (:id "ALV-ERR-002-POS" :kind :positive :status :scenario :fixture "Under BricsCAD scripted probes showing message loss, (error \"specific\") caught and compared to \"specific\"" :expect :finding)
    (:id "ALV-ERR-002-NEG" :kind :negative :status :scenario :fixture "Use explicit application error code or verified tagged result, not vendor message" :expect :no-finding)
    (:id "ALV-ERR-002-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-ERR-003" :revision 1 :category :err :volume :cad
   :title "Evaluation abort mistaken for CAD process termination"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Evaluation abort mistaken for CAD process termination" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: EXIT" "AutoLISP Spec 0.14.87 / Function Entry: QUIT")
   :tests (
    (:id "ALV-ERR-003-POS" :kind :positive :status :scenario :fixture "Explicit automation contract requires CAD process shutdown; (exit) used as sole shutdown operation" :expect :finding)
    (:id "ALV-ERR-003-NEG" :kind :negative :status :scenario :fixture "Use verified host shutdown mechanism distinct from Lisp evaluation abort" :expect :no-finding)
    (:id "ALV-ERR-003-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-ERR-004" :revision 1 :category :err :volume :cad
   :title "Sticky ERRNO mistaken for status of most recent successful operation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Sticky ERRNO mistaken for status of most recent successful operation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: ERRNO")
   :tests (
    (:id "ALV-ERR-004-POS" :kind :positive :status :scenario :fixture "Measured target leaves prior nonzero ERRNO on success; successful OPEN after failure then nonzero ERRNO treated as OPEN failure" :expect :finding)
    (:id "ALV-ERR-004-NEG" :kind :negative :status :scenario :fixture "Use OPEN result and handle its NIL; separate error context from historical ERRNO" :expect :no-finding)
    (:id "ALV-ERR-004-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-136" :revision 1 :category :cad :volume :cad
   :title "ERRNO assignment relies on undocumented tolerance"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "ERRNO assignment relies on undocumented tolerance" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: ERRNO")
   :tests (
    (:id "ALV-CAD-136-POS" :kind :positive :status :scenario :fixture "Documented-only portability contract; (setvar \"ERRNO\" 0) despite documented read-only status and measured tolerance" :expect :finding)
    (:id "ALV-CAD-136-NEG" :kind :negative :status :scenario :fixture "Avoid assignment or explicitly opt into verified target tolerance; do not claim portable documented write" :expect :no-finding)
    (:id "ALV-CAD-136-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-140" :revision 1 :category :dia :volume :cad
   :title "Extensionless LOAD resolves different artifacts on required vendors"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :load-graph :file-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Extensionless LOAD resolves different artifacts on required vendors" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: LOAD")
   :tests (
    (:id "ALV-DIA-140-POS" :kind :positive :status :scenario :fixture "Project contains same-name .des and .lsp with different definitions; (load \"foo\") on BricsCAD versus AutoCAD resolves different providers" :expect :finding)
    (:id "ALV-DIA-140-NEG" :kind :negative :status :scenario :fixture "Use explicit verified source path or target-specific manifest resolving equivalent artifacts" :expect :no-finding)
    (:id "ALV-DIA-140-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-148" :revision 1 :category :cad :volume :cad
   :title "VL-LOAD-ALL filename lacks required extension"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :load-graph :file-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "VL-LOAD-ALL filename lacks required extension" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-LOAD-ALL")
   :tests (
    (:id "ALV-CAD-148-POS" :kind :positive :status :scenario :fixture "Verified Autodesk contract; (vl-load-all \"library\") assumes LOAD extension search" :expect :finding)
    (:id "ALV-CAD-148-NEG" :kind :negative :status :scenario :fixture "Use explicit (vl-load-all \"library.lsp\") with verified provider" :expect :no-finding)
    (:id "ALV-CAD-148-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-137" :revision 1 :category :cad :volume :cad
   :title "ARXLOAD attempts to load an already loaded application"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ARXLOAD attempts to load an already loaded application" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ARXLOAD" "AutoLISP Spec 0.14.87 / Function Entry: ARX")
   :tests (
    (:id "ALV-CAD-137-POS" :kind :positive :status :scenario :fixture "Known application already loaded; (arxload \"x.arx\") reached again" :expect :finding)
    (:id "ALV-CAD-137-NEG" :kind :negative :status :scenario :fixture "Check target-normalized loaded application list or prove fresh process" :expect :no-finding)
    (:id "ALV-CAD-137-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-138" :revision 1 :category :cad :volume :cad
   :title "ARXUNLOAD attempts to unload a locked application"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ARXUNLOAD attempts to unload a locked application" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ARXUNLOAD")
   :tests (
    (:id "ALV-CAD-138-POS" :kind :positive :status :scenario :fixture "Verified currently loaded locked ObjectARX application; ARXUNLOAD reached" :expect :finding)
    (:id "ALV-CAD-138-NEG" :kind :negative :status :scenario :fixture "Unload only an eligible unlocked application and handle failure" :expect :no-finding)
    (:id "ALV-CAD-138-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-139" :revision 1 :category :cad :volume :cad
   :title "Dialog latch contradicts required command-line execution"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dialog latch contradicts required command-line execution" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: INITDIA" "AutoLISP Spec 0.14.87 / Function Entry: COMMAND-S")
   :tests (
    (:id "ALV-CAD-139-POS" :kind :positive :status :scenario :fixture "Verified INITDIA-compatible command reached in required noninteractive trace after (initdia 1)" :expect :finding)
    (:id "ALV-CAD-139-NEG" :kind :negative :status :scenario :fixture "Clear latch with (initdia 0) or use verified command-line form without modal UI" :expect :no-finding)
    (:id "ALV-CAD-139-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-140" :revision 1 :category :cad :volume :cad
   :title "Command version latch used for wrong command"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Command version latch used for wrong command" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: INITCOMMANDVERSION")
   :tests (
    (:id "ALV-CAD-140-POS" :kind :positive :status :scenario :fixture "Verified versioned command intended B, but preceding versioned A consumes latch before B" :expect :finding)
    (:id "ALV-CAD-140-NEG" :kind :negative :status :scenario :fixture "Set desired version immediately before intended command; prove no intervening consumer" :expect :no-finding)
    (:id "ALV-CAD-140-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-141" :revision 1 :category :cad :volume :cad
   :title "Command redefinition discards previously registered help"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :bindings :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Command redefinition discards previously registered help" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SETFUNHELP" "AutoLISP Spec 0.14.87 / Special Form Entry: DEFUN")
   :tests (
    (:id "ALV-CAD-141-POS" :kind :positive :status :scenario :fixture "Register (setfunhelp \"C:FOO\" \"foo.chm\") then redefine C:FOO with DEFUN; contract requires help remains registered" :expect :finding)
    (:id "ALV-CAD-141-NEG" :kind :negative :status :scenario :fixture "Define command first and register help after final redefinition" :expect :no-finding)
    (:id "ALV-CAD-141-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-142" :revision 1 :category :cad :volume :cad
   :title "SETFUNHELP success mistaken for proof function or help topic exists"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :bindings :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "SETFUNHELP success mistaken for proof function or help topic exists" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SETFUNHELP")
   :tests (
    (:id "ALV-CAD-142-POS" :kind :positive :status :scenario :fixture "Known absent C:FOO or missing topic; SETFUNHELP success taken as existence proof" :expect :finding)
    (:id "ALV-CAD-142-NEG" :kind :negative :status :scenario :fixture "Resolve command provider and topic from explicit assets independently" :expect :no-finding)
    (:id "ALV-CAD-142-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-141" :revision 1 :category :dia :volume :cad
   :title "MENUGROUP truth mistaken for loaded-menu test on no-op host"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "MENUGROUP truth mistaken for loaded-menu test on no-op host" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: MENUGROUP")
   :tests (
    (:id "ALV-DIA-141-POS" :kind :positive :status :scenario :fixture "Required Autodesk macOS/Web contract returns name regardless; (if (menugroup \"missing\") (use-menu))" :expect :finding)
    (:id "ALV-DIA-141-NEG" :kind :negative :status :scenario :fixture "Use verified platform-specific loaded group introspection or explicit project capability" :expect :no-finding)
    (:id "ALV-DIA-141-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-142" :revision 1 :category :dia :volume :cad
   :title "MENUCMD menu-area protocol unsupported in BricsCAD"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "MENUCMD menu-area protocol unsupported in BricsCAD" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: MENUCMD")
   :tests (
    (:id "ALV-DIA-142-POS" :kind :positive :status :scenario :fixture "Required BricsCAD contract supports P0-P16 only; known auxiliary A1 menu form under verified AutoCAD syntax" :expect :finding)
    (:id "ALV-DIA-142-NEG" :kind :negative :status :scenario :fixture "Restrict to common verified menu form or target-guard equivalent" :expect :no-finding)
    (:id "ALV-DIA-142-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-143" :revision 1 :category :dia :volume :cad
   :title "Recognized display operation assumed to have visual effect on no-op platform"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Recognized display operation assumed to have visual effect on no-op platform" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: GRAPHSCR" "AutoLISP Spec 0.14.87 / Function Entry: TEXTPAGE" "AutoLISP Spec 0.14.87 / Function Entry: TEXTSCR" "AutoLISP Spec 0.14.87 / Function Entry: GRTEXT")
   :tests (
    (:id "ALV-DIA-143-POS" :kind :positive :status :scenario :fixture "Autodesk macOS/Web target where TEXTSCR has no visible effect; required UI switch relies solely on it" :expect :finding)
    (:id "ALV-DIA-143-NEG" :kind :negative :status :scenario :fixture "Guard platform and provide verified alternative or declare optional display" :expect :no-finding)
    (:id "ALV-DIA-143-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-009" :revision 1 :category :geo :volume :cad
   :title "Temperature conversion treated as pure scale factor"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Temperature conversion treated as pure scale factor" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: CVUNIT")
   :tests (
    (:id "ALV-GEO-009-POS" :kind :positive :status :scenario :fixture "Contract converts Celsius to Fahrenheit; precompute (cvunit 1.0 \"celsius\" \"fahrenheit\") and multiply every value by it" :expect :finding)
    (:id "ALV-GEO-009-NEG" :kind :negative :status :scenario :fixture "Convert each value directly or use verified affine conversion with offset" :expect :no-finding)
    (:id "ALV-GEO-009-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-010" :revision 1 :category :geo :volume :cad
   :title "Normalized viewport bounds mistaken for paper-space coordinates"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :geometry-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Normalized viewport bounds mistaken for paper-space coordinates" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VPORTS")
   :tests (
    (:id "ALV-GEO-010-POS" :kind :positive :status :scenario :fixture "Known TILEMODE 1; VPORTS bounds consumed as absolute paper-space geometry" :expect :finding)
    (:id "ALV-GEO-010-NEG" :kind :negative :status :scenario :fixture "Discriminate TILEMODE and transform normalized screen bounds using verified geometry" :expect :no-finding)
    (:id "ALV-GEO-010-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-011" :revision 1 :category :geo :volume :cad
   :title "ENTSEL pick point assumed to lie on entity"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ENTSEL pick point assumed to lie on entity" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ENTSEL")
   :tests (
    (:id "ALV-GEO-011-POS" :kind :positive :status :scenario :fixture "Known selection hit within pickbox but off curve; (cadr (entsel)) used as exact point on curve" :expect :finding)
    (:id "ALV-GEO-011-NEG" :kind :negative :status :scenario :fixture "Project onto selected curve with verified closest-point operation and coordinate frame" :expect :no-finding)
    (:id "ALV-GEO-011-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-012" :revision 1 :category :geo :volume :cad
   :title "Numeric GETPOINT base mistaken for coordinate point"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Numeric GETPOINT base mistaken for coordinate point" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: GETPOINT")
   :tests (
    (:id "ALV-GEO-012-POS" :kind :positive :status :scenario :fixture "Contract requires explicit base point; scalar (getpoint 5.0) triggers LASTPOINT direct-distance entry" :expect :finding)
    (:id "ALV-GEO-012-NEG" :kind :negative :status :scenario :fixture "Pass a verified 2D/3D base point, or explicitly intend direct-distance entry" :expect :no-finding)
    (:id "ALV-GEO-012-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-INPUT-009" :revision 1 :category :input :volume :cad
   :title "Interactive string capacity violates declared complete-input requirement"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Interactive string capacity violates declared complete-input requirement" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: GETSTRING")
   :tests (
    (:id "ALV-INPUT-009-POS" :kind :positive :status :scenario :fixture "AutoCAD documented 132-character response ceiling; requirement accepts 200-character uninterrupted identifier via one GETSTRING call" :expect :finding)
    (:id "ALV-INPUT-009-NEG" :kind :negative :status :scenario :fixture "Use validated alternative input mechanism or constrain declared maximum to supported limit" :expect :no-finding)
    (:id "ALV-INPUT-009-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-SEL-012" :revision 1 :category :sel :volume :cad
   :title "First SSGETFIRST slot mistaken for current selection"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "First SSGETFIRST slot mistaken for current selection" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SSGETFIRST")
   :tests (
    (:id "ALV-SEL-012-POS" :kind :positive :status :scenario :fixture "Verified Autodesk contract first slot always NIL; (car (ssgetfirst)) used as actual selected set" :expect :finding)
    (:id "ALV-SEL-012-NEG" :kind :negative :status :scenario :fixture "Use second slot after testing result and selection set" :expect :no-finding)
    (:id "ALV-SEL-012-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-SEL-013" :revision 1 :category :sel :volume :cad
   :title "SSNAMEX retained descriptor mistaken for live entity proof"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "SSNAMEX retained descriptor mistaken for live entity proof" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SSNAMEX")
   :tests (
    (:id "ALV-SEL-013-POS" :kind :positive :status :scenario :fixture "Selected entity erased after selection; SSNAMEX still describes it and code assumes live geometry" :expect :finding)
    (:id "ALV-SEL-013-NEG" :kind :negative :status :scenario :fixture "Verify current entity liveness independently before dereference" :expect :no-finding)
    (:id "ALV-SEL-013-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-144" :revision 1 :category :dia :volume :cad
   :title "Explicit NIL SSNAMEX index relies on divergent omission semantics"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Explicit NIL SSNAMEX index relies on divergent omission semantics" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SSNAMEX")
   :tests (
    (:id "ALV-DIA-144-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 and BricsCAD V25/V27 required; (ssnamex ss nil) succeeds versus error" :expect :finding)
    (:id "ALV-DIA-144-NEG" :kind :negative :status :scenario :fixture "Omit index explicitly for all descriptors" :expect :no-finding)
    (:id "ALV-DIA-144-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-145" :revision 1 :category :dia :volume :cad
   :title "Implied selection descriptor ID assumed identical across targets"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Implied selection descriptor ID assumed identical across targets" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SSNAMEX")
   :tests (
    (:id "ALV-DIA-145-POS" :kind :positive :status :scenario :fixture "Measured AutoCAD implied selection ID 6 versus BricsCAD 0; code branches only on 6" :expect :finding)
    (:id "ALV-DIA-145-NEG" :kind :negative :status :scenario :fixture "Use independent selection provenance or normalize verified target-specific descriptor IDs" :expect :no-finding)
    (:id "ALV-DIA-145-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-146" :revision 1 :category :dia :volume :cad
   :title "Selection outline order assumed invariant across vendors"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Selection outline order assumed invariant across vendors" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SSNAMEX")
   :tests (
    (:id "ALV-DIA-146-POS" :kind :positive :status :scenario :fixture "Measured polygon outline reversed in AutoCAD versus input order on BricsCAD; code assigns meaning by vertex index" :expect :finding)
    (:id "ALV-DIA-146-NEG" :kind :negative :status :scenario :fixture "Normalize orientation and match geometric points without assuming vendor order" :expect :no-finding)
    (:id "ALV-DIA-146-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-147" :revision 1 :category :dia :volume :cad
   :title "NIL layer-state capture mask relies on divergent behavior"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "NIL layer-state capture mask relies on divergent behavior" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: LAYERSTATE-SAVE")
   :tests (
    (:id "ALV-DIA-147-POS" :kind :positive :status :scenario :fixture "Known AutoCAD documented NIL mask returns NIL; measured BricsCAD V26 macOS saves all and returns T" :expect :finding)
    (:id "ALV-DIA-147-NEG" :kind :negative :status :scenario :fixture "Use explicit non-NIL verified bit mask" :expect :no-finding)
    (:id "ALV-DIA-147-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-148" :revision 1 :category :dia :volume :cad
   :title "Layer-state restore result assumed list on BricsCAD"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Layer-state restore result assumed list on BricsCAD" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: LAYERSTATE-RESTORE")
   :tests (
    (:id "ALV-DIA-148-POS" :kind :positive :status :scenario :fixture "Documented AutoCAD list and measured BricsCAD V26 macOS T; apply CAR to successful restore result" :expect :finding)
    (:id "ALV-DIA-148-NEG" :kind :negative :status :scenario :fixture "Discriminate returned type or separately query layer names" :expect :no-finding)
    (:id "ALV-DIA-148-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-143" :revision 1 :category :cad :volume :cad
   :title "Viewport override requested without viewport"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Viewport override requested without viewport" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: LAYERSTATE-RESTORE")
   :tests (
    (:id "ALV-CAD-143-POS" :kind :positive :status :scenario :fixture "Verified contract (layerstate-restore \"S\" nil 4) requests override without viewport" :expect :finding)
    (:id "ALV-CAD-143-NEG" :kind :negative :status :scenario :fixture "Provide valid viewport entity or omit override flag" :expect :no-finding)
    (:id "ALV-CAD-143-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-144" :revision 1 :category :cad :volume :cad
   :title "Empty layer-state membership mistaken for absent state"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Empty layer-state membership mistaken for absent state" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: LAYERSTATE-GETLAYERS" "AutoLISP Spec 0.14.87 / Function Entry: LAYERSTATE-HAS")
   :tests (
    (:id "ALV-CAD-144-POS" :kind :positive :status :scenario :fixture "Known existing state with no layers; NIL result treated as proof state absent" :expect :finding)
    (:id "ALV-CAD-144-NEG" :kind :negative :status :scenario :fixture "Use LAYERSTATE-HAS with verified target contract" :expect :no-finding)
    (:id "ALV-CAD-144-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DCL-009" :revision 1 :category :dcl :volume :cad
   :title "Tile maximum coordinate interpreted as pixel count"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dcl-tiles :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Tile maximum coordinate interpreted as pixel count" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: DIMX_TILE" "AutoLISP Spec 0.14.87 / Function Entry: DIMY_TILE" "AutoLISP Spec 0.14.87 / Function Entry: VECTOR_IMAGE")
   :tests (
    (:id "ALV-DCL-009-POS" :kind :positive :status :scenario :fixture "Valid active tile; (1+ (dimx_tile \"image\")) used as rightmost VECTOR_IMAGE coordinate" :expect :finding)
    (:id "ALV-DCL-009-NEG" :kind :negative :status :scenario :fixture "Use DIMX_TILE directly as maximum coordinate; add one only for pixel count" :expect :no-finding)
    (:id "ALV-DCL-009-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DCL-010" :revision 1 :category :dcl :volume :cad
   :title "START_LIST item index relied on outside change operation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dcl-tiles :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "START_LIST item index relied on outside change operation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: START_LIST")
   :tests (
    (:id "ALV-DCL-010-POS" :kind :positive :status :scenario :fixture "Known (start_list \"items\" 2 3) expected to modify item 3; index ignored" :expect :finding)
    (:id "ALV-DCL-010-NEG" :kind :negative :status :scenario :fixture "Use operation 1 with validated zero-based index" :expect :no-finding)
    (:id "ALV-DCL-010-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-011" :revision 1 :category :obj :volume :cad
   :title "Default integer variant type assumed 16-bit"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Default integer variant type assumed 16-bit" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-MAKE-VARIANT")
   :tests (
    (:id "ALV-OBJ-011-POS" :kind :positive :status :scenario :fixture "External method explicitly requires VBInteger, (vlax-make-variant 1) defaults VBLong under Autodesk contract" :expect :finding)
    (:id "ALV-OBJ-011-NEG" :kind :negative :status :scenario :fixture "Specify verified vbInteger type constant and valid range" :expect :no-finding)
    (:id "ALV-OBJ-011-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-012" :revision 1 :category :obj :volume :cad
   :title "Multidimensional SAFEARRAY conversion assumed flat"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Multidimensional SAFEARRAY conversion assumed flat" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-SAFEARRAY->LIST")
   :tests (
    (:id "ALV-OBJ-012-POS" :kind :positive :status :scenario :fixture "Known rank-2 array converted then first item used as scalar" :expect :finding)
    (:id "ALV-OBJ-012-NEG" :kind :negative :status :scenario :fixture "Preserve nested shape or explicitly flatten for declared consumer" :expect :no-finding)
    (:id "ALV-OBJ-012-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-013" :revision 1 :category :obj :volume :cad
   :title "Possibly reused application assumed exclusively owned for shutdown"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :lifetimes :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Possibly reused application assumed exclusively owned for shutdown" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-GET-OR-CREATE-OBJECT")
   :tests (
    (:id "ALV-OBJ-013-POS" :kind :positive :status :scenario :fixture "External application may preexist; get-or-create then unconditionally quit despite ownership contract" :expect :finding)
    (:id "ALV-OBJ-013-NEG" :kind :negative :status :scenario :fixture "Only terminate instance with established exclusive ownership; release own reference otherwise" :expect :no-finding)
    (:id "ALV-OBJ-013-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-013" :revision 1 :category :geo :volume :cad
   :title "Off-curve point passed where curve membership required"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :object-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Off-curve point passed where curve membership required" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-CURVE-GETDISTATPOINT" "AutoLISP Spec 0.14.87 / Function Entry: VLAX-CURVE-GETPARAMATPOINT")
   :tests (
    (:id "ALV-GEO-013-POS" :kind :positive :status :scenario :fixture "Proven point off selected curve used for GETDISTATPOINT and treated as successful numeric result" :expect :finding)
    (:id "ALV-GEO-013-NEG" :kind :negative :status :scenario :fixture "Obtain on-curve point by verified projection or validate membership first" :expect :no-finding)
    (:id "ALV-GEO-013-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-014" :revision 1 :category :geo :volume :cad
   :title "Curve parameter mistaken for arc-length distance"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Curve parameter mistaken for arc-length distance" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-CURVE-GETPOINTATPARAM" "AutoLISP Spec 0.14.87 / Function Entry: VLAX-CURVE-GETPOINTATDIST")
   :tests (
    (:id "ALV-GEO-014-POS" :kind :positive :status :scenario :fixture "Known non-unit parameterization and distance value fed to GETPOINTATPARAM expecting arc length" :expect :finding)
    (:id "ALV-GEO-014-NEG" :kind :negative :status :scenario :fixture "Use GETPOINTATDIST for distance or convert through verified parameter mapping" :expect :no-finding)
    (:id "ALV-GEO-014-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-014" :revision 1 :category :obj :volume :cad
   :title "Ldata NIL mistaken for absent key where stored NIL permitted"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Ldata NIL mistaken for absent key where stored NIL permitted" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-LDATA-GET")
   :tests (
    (:id "ALV-OBJ-014-POS" :kind :positive :status :scenario :fixture "Contract stores NIL as valid value and (vlax-ldata-get dict \"k\") tested to distinguish absence" :expect :finding)
    (:id "ALV-OBJ-014-NEG" :kind :negative :status :scenario :fixture "Use a distinct default sentinel outside permitted value domain" :expect :no-finding)
    (:id "ALV-OBJ-014-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-015" :revision 1 :category :obj :volume :cad
   :title "Private LDATA confused with public data at same key"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Private LDATA confused with public data at same key" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-LDATA-GET" "AutoLISP Spec 0.14.87 / Function Entry: VLAX-LDATA-PUT")
   :tests (
    (:id "ALV-OBJ-015-POS" :kind :positive :status :scenario :fixture "Known separate-namespace VLX; write private record and read public record with same key expecting identical data" :expect :finding)
    (:id "ALV-OBJ-015-NEG" :kind :negative :status :scenario :fixture "Use matching verified privacy and namespace settings; public and private may coexist" :expect :no-finding)
    (:id "ALV-OBJ-015-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-145" :revision 1 :category :cad :volume :cad
   :title "Disabled reactor mistaken for destroyed reactor"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :event-contracts :lifetimes :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Disabled reactor mistaken for destroyed reactor" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLR-REMOVE" "AutoLISP Spec 0.14.87 / Function Entry: VLR-ADD")
   :tests (
    (:id "ALV-CAD-145-POS" :kind :positive :status :scenario :fixture "Remove reactor then retain reference assuming it cannot be enabled again; later VLR-ADD reactivates callbacks against closed owner" :expect :finding)
    (:id "ALV-CAD-145-NEG" :kind :negative :status :scenario :fixture "Track disabled state separately from reference lifetime and prevent reactivation after owner teardown" :expect :no-finding)
    (:id "ALV-CAD-145-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-146" :revision 1 :category :cad :volume :cad
   :title "Persistence release mistaken for disabling reactor"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :event-contracts :lifetimes :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Persistence release mistaken for disabling reactor" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLR-PERS-RELEASE" "AutoLISP Spec 0.14.87 / Function Entry: VLR-REMOVE")
   :tests (
    (:id "ALV-CAD-146-POS" :kind :positive :status :scenario :fixture "VLR-PERS-RELEASE called at owner teardown and active callbacks assumed disabled" :expect :finding)
    (:id "ALV-CAD-146-NEG" :kind :negative :status :scenario :fixture "Explicitly disable active reactor and release persistence when both obligations apply" :expect :no-finding)
    (:id "ALV-CAD-146-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-147" :revision 1 :category :cad :volume :cad
   :title "All-document reactor notification assumed active document context"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :event-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "All-document reactor notification assumed active document context" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLR-SET-NOTIFICATION")
   :tests (
    (:id "ALV-CAD-147-POS" :kind :positive :status :scenario :fixture "Set all-documents then callback uses current active drawing as if always originating drawing" :expect :finding)
    (:id "ALV-CAD-147-NEG" :kind :negative :status :scenario :fixture "Restrict scope or resolve originating document from verified callback context" :expect :no-finding)
    (:id "ALV-CAD-147-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-016" :revision 1 :category :obj :volume :cad
   :title "Numeric Boolean interpreted with Lisp truth test"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Numeric Boolean interpreted with Lisp truth test" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ISPROPERTYREADONLY" "AutoLISP Spec 0.14.87 / Function Entry: GETPROPERTYVALUE")
   :tests (
    (:id "ALV-OBJ-016-POS" :kind :positive :status :scenario :fixture "Measured AutoCAD 2022 and BricsCAD V25/V27 ISPROPERTYREADONLY returns 0 for writable; (if (ispropertyreadonly e \"P\") (reject)) incorrectly rejects" :expect :finding)
    (:id "ALV-OBJ-016-NEG" :kind :negative :status :scenario :fixture "Test (= 1 (ispropertyreadonly e \"P\")) or normalize verified 0/1 contract" :expect :no-finding)
    (:id "ALV-OBJ-016-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-149" :revision 1 :category :dia :volume :cad
   :title "SETPROPERTYVALUE return tested as success Boolean across vendors"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "SETPROPERTYVALUE return tested as success Boolean across vendors" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SETPROPERTYVALUE")
   :tests (
    (:id "ALV-DIA-149-POS" :kind :positive :status :scenario :fixture "Measured AutoCAD 2022 returns NIL on success, BricsCAD V25/V27 T; (if (setpropertyvalue e \"P\" v) (next-step))" :expect :finding)
    (:id "ALV-DIA-149-NEG" :kind :negative :status :scenario :fixture "Handle actual errors and verify resulting property when effect required rather than test NIL vs T" :expect :no-finding)
    (:id "ALV-DIA-149-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-150" :revision 1 :category :dia :volume :cad
   :title "Property write depends on vendor-specific writability"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Property write depends on vendor-specific writability" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SETPROPERTYVALUE" "AutoLISP Spec 0.14.87 / Function Entry: ISPROPERTYREADONLY")
   :tests (
    (:id "ALV-DIA-150-POS" :kind :positive :status :scenario :fixture "Measured CIRCLE Area writable in BricsCAD V25/V27 but not AutoCAD 2022; write Area directly under both targets" :expect :finding)
    (:id "ALV-DIA-150-NEG" :kind :negative :status :scenario :fixture "Use verified common writable geometric parameter or target guard; validate resulting geometry" :expect :no-finding)
    (:id "ALV-DIA-150-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-017" :revision 1 :category :obj :volume :cad
   :title "ActiveX property name reused in native property interface without mapping"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ActiveX property name reused in native property interface without mapping" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: GETPROPERTYVALUE" "AutoLISP Spec 0.14.87 / Function Entry: VLAX-GET-PROPERTY")
   :tests (
    (:id "ALV-OBJ-017-POS" :kind :positive :status :scenario :fixture "Known native property schema differs; GETPROPERTYVALUE supplied a name available only in ActiveX class" :expect :finding)
    (:id "ALV-OBJ-017-NEG" :kind :negative :status :scenario :fixture "Resolve names using native property schema, not blindly reuse ActiveX identifiers" :expect :no-finding)
    (:id "ALV-OBJ-017-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-151" :revision 1 :category :dia :volume :cad
   :title "Fence intersection count assumed invariant across vendors"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Fence intersection count assumed invariant across vendors" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SSNAMEX")
   :tests (
    (:id "ALV-DIA-151-POS" :kind :positive :status :scenario :fixture "Measured circle fence hit repeated on AutoCAD 2022 and once on BricsCAD V25/V27; count treated as unique intersections" :expect :finding)
    (:id "ALV-DIA-151-NEG" :kind :negative :status :scenario :fixture "Normalize duplicate geometric points with explicit tolerance or use independent intersection algorithm" :expect :no-finding)
    (:id "ALV-DIA-151-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-152" :revision 1 :category :dia :volume :cad
   :title "Selection rectangle outline treated as exact requested geometry"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Selection rectangle outline treated as exact requested geometry" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: SSNAMEX")
   :tests (
    (:id "ALV-DIA-152-POS" :kind :positive :status :scenario :fixture "Measured AutoCAD rectangle corners about half-pixel outside requested points, BricsCAD returns exact points; exact coordinate equality required" :expect :finding)
    (:id "ALV-DIA-152-NEG" :kind :negative :status :scenario :fixture "Retain original supplied coordinates or compare returned bounds with verified tolerance" :expect :no-finding)
    (:id "ALV-DIA-152-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-153" :revision 1 :category :dia :volume :cad
   :title "Compilation mode relied upon where ignored"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :project-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Compilation mode relied upon where ignored" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLISP-COMPILE")
   :tests (
    (:id "ALV-DIA-153-POS" :kind :positive :status :scenario :fixture "Project requires direct cross-file linking and passes 'lsa to BricsCAD V26 VLISP-COMPILE whose mode is ignored" :expect :finding)
    (:id "ALV-DIA-153-NEG" :kind :negative :status :scenario :fixture "Use product-specific build contract and verify linkage rather than assume mode semantics" :expect :no-finding)
    (:id "ALV-DIA-153-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-149" :revision 1 :category :cad :volume :cad
   :title "Function value stored in blackboard despite excluded type"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :namespace :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Function value stored in blackboard despite excluded type" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-BB-SET")
   :tests (
    (:id "ALV-CAD-149-POS" :kind :positive :status :scenario :fixture "Under Autodesk contract (vl-bb-set 'callback (function ...)) stores function value" :expect :finding)
    (:id "ALV-CAD-149-NEG" :kind :negative :status :scenario :fixture "Store supported data or resolvable symbolic provider name, not function object" :expect :no-finding)
    (:id "ALV-CAD-149-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-150" :revision 1 :category :cad :volume :cad
   :title "VLX error transfer invoked outside its error-handler context"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :namespace :callback-graph :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "VLX error transfer invoked outside its error-handler context" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-EXIT-WITH-VALUE" "AutoLISP Spec 0.14.87 / Function Entry: VL-EXIT-WITH-ERROR")
   :tests (
    (:id "ALV-CAD-150-POS" :kind :positive :status :scenario :fixture "Verified ordinary VLX function calls VL-EXIT-WITH-VALUE outside *error*" :expect :finding)
    (:id "ALV-CAD-150-NEG" :kind :negative :status :scenario :fixture "Use normal function return; invoke namespace transfer only in verified VLX error handler" :expect :no-finding)
    (:id "ALV-CAD-150-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-151" :revision 1 :category :cad :volume :cad
   :title "Separate-namespace VLX query mistaken for all loaded modules"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :namespace :load-graph :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Separate-namespace VLX query mistaken for all loaded modules" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-VLX-LOADED-P" "AutoLISP Spec 0.14.87 / Function Entry: VL-UNLOAD-VLX")
   :tests (
    (:id "ALV-CAD-151-POS" :kind :positive :status :scenario :fixture "Project has document-namespace VLX; VL-VLX-LOADED-P falsely assumed proof of absence then duplicate load" :expect :finding)
    (:id "ALV-CAD-151-NEG" :kind :negative :status :scenario :fixture "Distinguish separate namespace from document load with verified manifest" :expect :no-finding)
    (:id "ALV-CAD-151-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-019" :revision 1 :category :io :volume :cad
   :title "Registry write or deletion uses prohibited hive"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Registry write or deletion uses prohibited hive" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-REGISTRY-DELETE" "AutoLISP Spec 0.14.87 / Function Entry: VL-REGISTRY-WRITE")
   :tests (
    (:id "ALV-IO-019-POS" :kind :positive :status :scenario :fixture "Autodesk documented contract; (vl-registry-write \"HKEY_LOCAL_MACHINE\\\\Software\\\\ALV\" \"k\" \"v\")" :expect :finding)
    (:id "ALV-IO-019-NEG" :kind :negative :status :scenario :fixture "Use allowed user-level key in declared capability boundary" :expect :no-finding)
    (:id "ALV-IO-019-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-020" :revision 1 :category :io :volume :cad
   :title "Omitted registry value name deletes entire key despite single-value intent"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Omitted registry value name deletes entire key despite single-value intent" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-REGISTRY-DELETE")
   :tests (
    (:id "ALV-IO-020-POS" :kind :positive :status :scenario :fixture "Contract deletes only named value; (vl-registry-delete key) deletes key" :expect :finding)
    (:id "ALV-IO-020-NEG" :kind :negative :status :scenario :fixture "Supply verified value name" :expect :no-finding)
    (:id "ALV-IO-020-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-152" :revision 1 :category :cad :volume :cad
   :title "DBMOD restoration claimed without successful push"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DBMOD restoration claimed without successful push" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACAD-PUSH-DBMOD" "AutoLISP Spec 0.14.87 / Function Entry: ACAD-POP-DBMOD")
   :tests (
    (:id "ALV-CAD-152-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS POP returns T even without push; fresh routine POP relies on restored state" :expect :finding)
    (:id "ALV-CAD-152-NEG" :kind :negative :status :scenario :fixture "Establish balanced push/pop across exit paths and verify state" :expect :no-finding)
    (:id "ALV-CAD-152-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-021" :revision 1 :category :io :volume :cad
   :title "Negative missing-file attribute sentinel treated as truthy success"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Negative missing-file attribute sentinel treated as truthy success" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-FILE-ATTR")
   :tests (
    (:id "ALV-IO-021-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS (acet-file-attr missing) returns -1; IF treats it as present" :expect :finding)
    (:id "ALV-IO-021-NEG" :kind :negative :status :scenario :fixture "Compare documented missing sentinel explicitly or verify existence" :expect :no-finding)
    (:id "ALV-IO-021-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-022" :revision 1 :category :io :volume :cad
   :title "Directory-containing ACET file pattern used where separate directory required"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Directory-containing ACET file pattern used where separate directory required" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-FILE-DIR")
   :tests (
    (:id "ALV-IO-022-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS (acet-file-dir \"/tmp/*.lsp\" 0) gives NIL" :expect :finding)
    (:id "ALV-IO-022-NEG" :kind :negative :status :scenario :fixture "Supply basename pattern and directory as third argument; verify attributes" :expect :no-finding)
    (:id "ALV-IO-022-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-023" :revision 1 :category :io :volume :cad
   :title "File operation overwrites existing destination despite preservation obligation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "File operation overwrites existing destination despite preservation obligation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-FILE-MOVE" "AutoLISP Spec 0.14.87 / Function Entry: DOS_COPY")
   :tests (
    (:id "ALV-IO-023-POS" :kind :positive :status :scenario :fixture "Known existing destination, measured BricsCAD V26 macOS ACET-FILE-MOVE replaces it" :expect :finding)
    (:id "ALV-IO-023-NEG" :kind :negative :status :scenario :fixture "Check destination absent or use explicitly authorized replacement" :expect :no-finding)
    (:id "ALV-IO-023-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-024" :revision 1 :category :io :volume :cad
   :title "Wildcard removal assumed supported where only one file is removed"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Wildcard removal assumed supported where only one file is removed" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-FILE-REMOVE")
   :tests (
    (:id "ALV-IO-024-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS ACET-FILE-REMOVE with \"*.tmp\" returns NIL" :expect :finding)
    (:id "ALV-IO-024-NEG" :kind :negative :status :scenario :fixture "Enumerate verified intended files and handle each removal result" :expect :no-finding)
    (:id "ALV-IO-024-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-025" :revision 1 :category :io :volume :cad
   :title "INI default assumed to apply to missing file"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "INI default assumed to apply to missing file" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-INI-GET")
   :tests (
    (:id "ALV-IO-025-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS missing file yields NIL despite explicit string default" :expect :finding)
    (:id "ALV-IO-025-NEG" :kind :negative :status :scenario :fixture "Handle file absence separately from missing key default" :expect :no-finding)
    (:id "ALV-IO-025-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-026" :revision 1 :category :io :volume :cad
   :title "Omitted INI value deletes key or section despite update intent"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Omitted INI value deletes key or section despite update intent" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-INI-SET")
   :tests (
    (:id "ALV-IO-026-POS" :kind :positive :status :scenario :fixture "Measured ACET-INI-SET with file section key but no value deletes key; contract preserves it" :expect :finding)
    (:id "ALV-IO-026-NEG" :kind :negative :status :scenario :fixture "Pass valid value for update; explicit deletion only when intended" :expect :no-finding)
    (:id "ALV-IO-026-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-027" :revision 1 :category :io :volume :cad
   :title "INI setter assumed to create missing file"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "INI setter assumed to create missing file" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-INI-SET")
   :tests (
    (:id "ALV-IO-027-POS" :kind :positive :status :scenario :fixture "Known absent INI file; ACET-INI-SET returns NIL on BricsCAD V26 macOS" :expect :finding)
    (:id "ALV-IO-027-NEG" :kind :negative :status :scenario :fixture "Create appropriate file first or handle NIL without claiming persistence" :expect :no-finding)
    (:id "ALV-IO-027-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-154" :revision 1 :category :dia :volume :cad
   :title "Angle comparison relies on measured defective extension"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Angle comparison relies on measured defective extension" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-ANGLE-EQUAL")
   :tests (
    (:id "ALV-DIA-154-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS probe calls ACET-ANGLE-EQUAL and receives error" :expect :finding)
    (:id "ALV-DIA-154-NEG" :kind :negative :status :scenario :fixture "Use separately verified normalized tolerance test or exclude affected configuration" :expect :no-finding)
    (:id "ALV-DIA-154-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-155" :revision 1 :category :dia :volume :cad
   :title "Viewport conversion relies on measured NIL result"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Viewport conversion relies on measured NIL result" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-MS-TO-PS" "AutoLISP Spec 0.14.87 / Function Entry: ACET-PS-TO-MS")
   :tests (
    (:id "ALV-DIA-155-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS even with viewport argument returns NIL; code consumes number" :expect :finding)
    (:id "ALV-DIA-155-NEG" :kind :negative :status :scenario :fixture "Use verified viewport scaling computation and check viewport validity" :expect :no-finding)
    (:id "ALV-DIA-155-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DIA-156" :revision 1 :category :dia :volume :cad
   :title "Overlapping substring matches assumed identical across targets"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Overlapping substring matches assumed identical across targets" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-STR-M-FIND")
   :tests (
    (:id "ALV-DIA-156-POS" :kind :positive :status :scenario :fixture "Measured AutoCAD 2022 and BricsCAD V26 macOS search \"ana\" in \"banana\" yields (2) vs (2 4)" :expect :finding)
    (:id "ALV-DIA-156-NEG" :kind :negative :status :scenario :fixture "Implement verified overlapping/nonoverlapping algorithm according to contract" :expect :no-finding)
    (:id "ALV-DIA-156-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-015" :revision 1 :category :geo :volume :cad
   :title "Shared vector tolerance altered outside sanctioned setter or leaked beyond scope"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Shared vector tolerance altered outside sanctioned setter or leaked beyond scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-VECTOR-SETTOLERANCE" "AutoLISP Spec 0.14.87 / Function Entry: VLE_G_VECTOL")
   :tests (
    (:id "ALV-GEO-015-POS" :kind :positive :status :scenario :fixture "Routine writes VLE_G_VECTOL directly to alter vector tolerance under documented instruction to use setter" :expect :finding)
    (:id "ALV-GEO-015-NEG" :kind :negative :status :scenario :fixture "Use VLE-VECTOR-GETTOLERANCE and SETTOLERANCE with required restoration" :expect :no-finding)
    (:id "ALV-GEO-015-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-153" :revision 1 :category :cad :volume :cad
   :title "Nested VLE transactions assumed independent"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :lifetimes :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Nested VLE transactions assumed independent" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-START-TRANSACTION" "AutoLISP Spec 0.14.87 / Function Entry: VLE-END-TRANSACTION")
   :tests (
    (:id "ALV-CAD-153-POS" :kind :positive :status :scenario :fixture "Outer start, inner start then inner end; outer code assumes transaction still active under single-global-transaction contract" :expect :finding)
    (:id "ALV-CAD-153-NEG" :kind :negative :status :scenario :fixture "Coordinate ownership and avoid nested independent transaction boundaries" :expect :no-finding)
    (:id "ALV-CAD-153-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-154" :revision 1 :category :cad :volume :cad
   :title "Queued expression assumed complete before dependent operation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Queued expression assumed complete before dependent operation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-QUEUEEXPR")
   :tests (
    (:id "ALV-CAD-154-POS" :kind :positive :status :scenario :fixture "Known queued creation followed immediately by ENTLAST expecting created entity" :expect :finding)
    (:id "ALV-CAD-154-NEG" :kind :negative :status :scenario :fixture "Use synchronous API or verified completion continuation" :expect :no-finding)
    (:id "ALV-CAD-154-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-155" :revision 1 :category :cad :volume :cad
   :title "Queued command string lacks required terminating input"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-traces :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Queued command string lacks required terminating input" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLAX-QUEUEEXPR")
   :tests (
    (:id "ALV-CAD-155-POS" :kind :positive :status :scenario :fixture "Verified noninteractive command string requires trailing space or return but omitted" :expect :finding)
    (:id "ALV-CAD-155-NEG" :kind :negative :status :scenario :fixture "Supply verified complete queued input including required terminator" :expect :no-finding)
    (:id "ALV-CAD-155-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DXF-018" :revision 1 :category :dxf :volume :cad
   :title "VLE default-valued group lookup mistaken for evidence of explicit stored DXF group"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dxf-schema :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "VLE default-valued group lookup mistaken for evidence of explicit stored DXF group" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-ENTGET" "AutoLISP Spec 0.14.87 / Function Entry: VLE-ENTGET-M")
   :tests (
    (:id "ALV-DXF-018-POS" :kind :positive :status :scenario :fixture "Known ByLayer color with no 62 in ENTGET; (vle-entget 62 e) returns 256 and interpreted as physically stored group" :expect :finding)
    (:id "ALV-DXF-018-NEG" :kind :negative :status :scenario :fixture "Inspect ENTGET association for presence, VLE for effective/default value" :expect :no-finding)
    (:id "ALV-DXF-018-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DXF-019" :revision 1 :category :dxf :volume :cad
   :title "Successful VLE modification treated as proof of actual change"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dxf-schema :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Successful VLE modification treated as proof of actual change" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-ENTMOD" "AutoLISP Spec 0.14.87 / Function Entry: VLE-ENTMOD-M")
   :tests (
    (:id "ALV-DXF-019-POS" :kind :positive :status :scenario :fixture "Known original group equal to requested value; VLE-ENTMOD returns T for identical value" :expect :finding)
    (:id "ALV-DXF-019-NEG" :kind :negative :status :scenario :fixture "Compare before/after when actual change is required" :expect :no-finding)
    (:id "ALV-DXF-019-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-OBJ-018" :revision 1 :category :obj :volume :cad
   :title "ISPROPERTYVALID compared to T despite returning property name"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ISPROPERTYVALID compared to T despite returning property name" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ISPROPERTYVALID")
   :tests (
    (:id "ALV-OBJ-018-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V25/V27 (eq (ispropertyvalid e \"Length\") T) false for valid \"Length~Native\"" :expect :finding)
    (:id "ALV-OBJ-018-NEG" :kind :negative :status :scenario :fixture "Use non-NIL test and preserve full name when needed" :expect :no-finding)
    (:id "ALV-OBJ-018-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-156" :revision 1 :category :cad :volume :cad
   :title "BricsCAD native layer-state save assumed to overwrite existing state"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BricsCAD native layer-state save assumed to overwrite existing state" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-LAYERSTATES-SAVE")
   :tests (
    (:id "ALV-CAD-156-POS" :kind :positive :status :scenario :fixture "Known name already present; VL-LAYERSTATES-SAVE returns NIL on measured V26 macOS" :expect :finding)
    (:id "ALV-CAD-156-NEG" :kind :negative :status :scenario :fixture "Check existing state and explicit verified replacement procedure" :expect :no-finding)
    (:id "ALV-CAD-156-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-157" :revision 1 :category :cad :volume :cad
   :title "Native layer-state restore assumes saved property mask used by default"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Native layer-state restore assumes saved property mask used by default" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-LAYERSTATES-RESTORE")
   :tests (
    (:id "ALV-CAD-157-POS" :kind :positive :status :scenario :fixture "Measured V26 macOS restore with omitted mask restores all regardless of saved mask; contract limits properties" :expect :finding)
    (:id "ALV-CAD-157-NEG" :kind :negative :status :scenario :fixture "Pass explicit mask and account for current-layer restoration" :expect :no-finding)
    (:id "ALV-CAD-157-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-158" :revision 1 :category :cad :volume :cad
   :title "Scale removal return treated as proof protected current scale removed"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Scale removal return treated as proof protected current scale removed" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-ANNOTATIVE-REMOVESCALE")
   :tests (
    (:id "ALV-CAD-158-POS" :kind :positive :status :scenario :fixture "Measured documented example current 1:1 stays while return T" :expect :finding)
    (:id "ALV-CAD-158-NEG" :kind :negative :status :scenario :fixture "Verify resulting scale list and current/reference eligibility" :expect :no-finding)
    (:id "ALV-CAD-158-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-SEL-014" :revision 1 :category :sel :volume :cad
   :title "NIL ACET-SS-NEW start assumed to select only new entities"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "NIL ACET-SS-NEW start assumed to select only new entities" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-SS-NEW")
   :tests (
    (:id "ALV-SEL-014-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS NIL selects entire drawing including insert attributes; contract limits to new entities" :expect :finding)
    (:id "ALV-SEL-014-NEG" :kind :negative :status :scenario :fixture "Record verified pre-operation marker or track actual created identities" :expect :no-finding)
    (:id "ALV-SEL-014-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-SEL-015" :revision 1 :category :sel :volume :cad
   :title "Truthy empty result of ACET-EXPLODE assumed creation success"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Truthy empty result of ACET-EXPLODE assumed creation success" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-EXPLODE")
   :tests (
    (:id "ALV-SEL-015-POS" :kind :positive :status :scenario :fixture "Known nonexplodable entity returns empty set on measured BricsCAD V26 macOS, entity unchanged" :expect :finding)
    (:id "ALV-SEL-015-NEG" :kind :negative :status :scenario :fixture "Verify SSLENGTH positive and expected resulting identity/effect" :expect :no-finding)
    (:id "ALV-SEL-015-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-159" :revision 1 :category :cad :volume :cad
   :title "ACET table purge success sentinel mistaken for actual removal"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ACET table purge success sentinel mistaken for actual removal" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-TABLE-PURGE")
   :tests (
    (:id "ALV-CAD-159-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS T even when no entry purged" :expect :finding)
    (:id "ALV-CAD-159-NEG" :kind :negative :status :scenario :fixture "Verify table record absence and handle protected records" :expect :no-finding)
    (:id "ALV-CAD-159-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-160" :revision 1 :category :cad :volume :cad
   :title "ACET property setter result mistaken for in-place entity mutation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ACET property setter result mistaken for in-place entity mutation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GENERAL-PROPS-SET-PAIRS")
   :tests (
    (:id "ALV-CAD-160-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS ENAME case returns updated list but entity unchanged; result discarded" :expect :finding)
    (:id "ALV-CAD-160-NEG" :kind :negative :status :scenario :fixture "Use verified mutation operation on resulting entity data and check effect" :expect :no-finding)
    (:id "ALV-CAD-160-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-028" :revision 1 :category :io :volume :cad
   :title "NIL backup result mistaken for no backup side effect"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "NIL backup result mistaken for no backup side effect" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-FILE-BACKUP")
   :tests (
    (:id "ALV-IO-028-POS" :kind :positive :status :scenario :fixture "Measured V26 macOS creates a_bak.txt yet returns NIL; code retries assuming no backup" :expect :finding)
    (:id "ALV-IO-028-NEG" :kind :negative :status :scenario :fixture "Verify backup path and expected bytes, not Lisp truth of return" :expect :no-finding)
    (:id "ALV-IO-028-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-029" :revision 1 :category :io :volume :cad
   :title "Extension parser treats dot in directory as filename extension"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Extension parser treats dot in directory as filename extension" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET::FILETYPE")
   :tests (
    (:id "ALV-IO-029-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS (acet::filetype \"/a.b/c\") returns \".b/c\"" :expect :finding)
    (:id "ALV-IO-029-NEG" :kind :negative :status :scenario :fixture "Extract verified basename before extension or use appropriate path component API" :expect :no-finding)
    (:id "ALV-IO-029-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-030" :revision 1 :category :io :volume :cad
   :title "NIL file-to-list result treated as proof file absent"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "NIL file-to-list result treated as proof file absent" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-FILE->LIST")
   :tests (
    (:id "ALV-IO-030-POS" :kind :positive :status :scenario :fixture "Documented missing file or empty file both yield NIL" :expect :finding)
    (:id "ALV-IO-030-NEG" :kind :negative :status :scenario :fixture "Check existence independently and distinguish valid empty input" :expect :no-finding)
    (:id "ALV-IO-030-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-031" :revision 1 :category :io :volume :cad
   :title "BOM sniffer assumed to validate full encoding"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BOM sniffer assumed to validate full encoding" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: CLAL-FILE-ENCODING")
   :tests (
    (:id "ALV-IO-031-POS" :kind :positive :status :scenario :fixture "Known UTF-8 bytes with no BOM returns \"ANSI\"; code assumes content cannot be UTF-8" :expect :finding)
    (:id "ALV-IO-031-NEG" :kind :negative :status :scenario :fixture "Distinguish BOM detection from full content validation and declared encoding" :expect :no-finding)
    (:id "ALV-IO-031-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-161" :revision 1 :category :cad :volume :cad
   :title "Missing translation mistaken for unsupported command option"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Missing translation mistaken for unsupported command option" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: CLAL-OPTION-KEYWORDS" "AutoLISP Spec 0.14.87 / Function Entry: CLAL-OPTION-KEYWORD")
   :tests (
    (:id "ALV-CAD-161-POS" :kind :positive :status :scenario :fixture "CLAL-OPTION-KEYWORD returns NIL for untranslated English keyword; code rejects valid international option" :expect :finding)
    (:id "ALV-CAD-161-NEG" :kind :negative :status :scenario :fixture "Use verified command grammar and international spelling; NIL translation not absence" :expect :no-finding)
    (:id "ALV-CAD-161-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-162" :revision 1 :category :cad :volume :cad
   :title "MockHost command log mistaken for evidence drawing was modified"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-traces :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "MockHost command log mistaken for evidence drawing was modified" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: CLAL-COMMAND-LOG")
   :tests (
    (:id "ALV-CAD-162-POS" :kind :positive :status :scenario :fixture "Default MockHost records LINE token trace but has no command engine; code treats log as modification proof" :expect :finding)
    (:id "ALV-CAD-162-NEG" :kind :negative :status :scenario :fixture "Use log for token assertions and separate verified drawing-effect evidence" :expect :no-finding)
    (:id "ALV-CAD-162-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-163" :revision 1 :category :cad :volume :cad
   :title "Setting pending process status mistaken for terminating execution"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Setting pending process status mistaken for terminating execution" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: AUTOLISP-SET-STATUS" "AutoLISP Spec 0.14.87 / Function Entry: AUTOLISP-STATUS")
   :tests (
    (:id "ALV-CAD-163-POS" :kind :positive :status :scenario :fixture "Set status 1 then code assumes no following side effect; status is only pending" :expect :finding)
    (:id "ALV-CAD-163-NEG" :kind :negative :status :scenario :fixture "Explicitly stop evaluation or return from batch according to verified CLI contract" :expect :no-finding)
    (:id "ALV-CAD-163-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-164" :revision 1 :category :cad :volume :cad
   :title "Optimization change drops instrumentation despite required debug capability"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Optimization change drops instrumentation despite required debug capability" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: CLAL-OPTIMIZE" "AutoLISP Spec 0.14.87 / Function Entry: CLAL-OPTIMIZATION")
   :tests (
    (:id "ALV-CAD-164-POS" :kind :positive :status :scenario :fixture "Set DEBUG below SPACE then compile and require instrumented fork" :expect :finding)
    (:id "ALV-CAD-164-NEG" :kind :negative :status :scenario :fixture "Choose qualities satisfying documented instrumentation condition before compilation" :expect :no-finding)
    (:id "ALV-CAD-164-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-032" :revision 1 :category :io :volume :cad
   :title "Binary integer field silently wraps out-of-range exact value"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Binary integer field silently wraps out-of-range exact value" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT8" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT8-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT8" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT8-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT16" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT16-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT16" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT16-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT32-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT32-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT64" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT64-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT64" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT64-BE")
   :tests (
    (:id "ALV-IO-032-POS" :kind :positive :status :scenario :fixture "BricsCAD V27.1 Windows field schema unsigned 8-bit exact value; (vle-write-uint8 f 256) wraps to 0; a value must be representable as exact target integer first" :expect :finding)
    (:id "ALV-IO-032-NEG" :kind :negative :status :scenario :fixture "Validate target integer and field-specific signed bounds; (vle-write-uint8 f 255); deliberate modular wrap not a finding" :expect :no-finding)
    (:id "ALV-IO-032-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-033" :revision 1 :category :io :volume :cad
   :title "Binary field byte order differs from declared schema"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Binary field byte order differs from declared schema" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT16" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT16" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT16-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT16-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT16" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT16" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT16-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT16-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT32-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT32-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT32-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT32-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT64" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT64" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT64-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT64-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT64" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT64" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT64-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT64-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-FLOAT" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-FLOAT" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-FLOAT-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-FLOAT-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-DOUBLE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-DOUBLE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-DOUBLE-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-DOUBLE-BE")
   :tests (
    (:id "ALV-IO-033-POS" :kind :positive :status :scenario :fixture "Schema big-endian uint16; (vle-write-uint16 f 258) writes little-endian 02 01" :expect :finding)
    (:id "ALV-IO-033-NEG" :kind :negative :status :scenario :fixture "Use (vle-write-uint16-be f 258) for 01 02; byte order irrelevant for 8-bit fields" :expect :no-finding)
    (:id "ALV-IO-033-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-034" :revision 1 :category :io :volume :cad
   :title "Binary integer field signedness incompatible with declared schema"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Binary integer field signedness incompatible with declared schema" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT8" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT8" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT8-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT8-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT8" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT8" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT8-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT8-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT16" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT16" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT16-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT16-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT16" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT16" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT16-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT16-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT32-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT32-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT32-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT32-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT64" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT64" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT64-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-INT64-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT64" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT64" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT64-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-UINT64-BE")
   :tests (
    (:id "ALV-IO-034-POS" :kind :positive :status :scenario :fixture "Schema signed int16; read unsigned uint16 for bytes FF FF and interpret as signed -1" :expect :finding)
    (:id "ALV-IO-034-NEG" :kind :negative :status :scenario :fixture "Use signed read for signed field, or explicitly convert under width-aware policy" :expect :no-finding)
    (:id "ALV-IO-034-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-035" :revision 1 :category :io :volume :cad
   :title "Binary numeric EOF NIL reaches required numeric consumer"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Binary numeric EOF NIL reaches required numeric consumer" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT8" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT8-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT8" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT8-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT16" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT16-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT16" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT16-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT32-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT32" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT32-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT64" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-INT64-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT64" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-UINT64-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-FLOAT" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-FLOAT-BE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-DOUBLE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-DOUBLE-BE")
   :tests (
    (:id "ALV-IO-035-POS" :kind :positive :status :scenario :fixture "Read at verified end of file; (+ 1 (vle-read-int16 f))" :expect :finding)
    (:id "ALV-IO-035-NEG" :kind :negative :status :scenario :fixture "Guard NIL before numeric operations, distinguish zero from EOF" :expect :no-finding)
    (:id "ALV-IO-035-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-036" :revision 1 :category :io :volume :cad
   :title "Binary string EOF empty string tested only for Lisp truth"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Binary string EOF empty string tested only for Lisp truth" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-STRING")
   :tests (
    (:id "ALV-IO-036-POS" :kind :positive :status :scenario :fixture "Read loop (while (setq s (vle-read-string f 8)) ...) at EOF returns empty string which is truthy" :expect :finding)
    (:id "ALV-IO-036-NEG" :kind :negative :status :scenario :fixture "Use verified field length or stream boundary; empty valid field not distinguishable from EOF by truth alone" :expect :no-finding)
    (:id "ALV-IO-036-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-037" :revision 1 :category :io :volume :cad
   :title "Binary string requested count exceeds supplied string length"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Binary string requested count exceeds supplied string length" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-STRING")
   :tests (
    (:id "ALV-IO-037-POS" :kind :positive :status :scenario :fixture "(vle-write-string f \"abc\" 4) errors on measured BricsCAD V27.1 Windows" :expect :finding)
    (:id "ALV-IO-037-NEG" :kind :negative :status :scenario :fixture "Use count 3 for exact three bytes, or explicitly pad string according to format" :expect :no-finding)
    (:id "ALV-IO-037-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-038" :revision 1 :category :io :volume :cad
   :title "NUL-terminated versus fixed-width binary string framing mismatches schema"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "NUL-terminated versus fixed-width binary string framing mismatches schema" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-STRING" "AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-STRING")
   :tests (
    (:id "ALV-IO-038-POS" :kind :positive :status :scenario :fixture "Schema exactly three nonterminated bytes; (vle-write-string f \"abc\" 0) appends NUL and shifts next field" :expect :finding)
    (:id "ALV-IO-038-NEG" :kind :negative :status :scenario :fixture "Use (vle-write-string f \"abc\" 3) or explicitly match NUL-terminated schema" :expect :no-finding)
    (:id "ALV-IO-038-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-039" :revision 1 :category :io :volume :cad
   :title "Binary32 write loses precision required by external field contract"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Binary32 write loses precision required by external field contract" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-FLOAT" "AutoLISP Spec 0.14.87 / Function Entry: VLE-WRITE-FLOAT-BE")
   :tests (
    (:id "ALV-IO-039-POS" :kind :positive :status :scenario :fixture "Exact integer 16777217 written as IEEE binary32 real; exact roundtrip required" :expect :finding)
    (:id "ALV-IO-039-NEG" :kind :negative :status :scenario :fixture "Write verified binary64 or use integer format when schema permits; allow rounding only if contract specifies it" :expect :no-finding)
    (:id "ALV-IO-039-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-040" :revision 1 :category :io :volume :cad
   :title "Embedded NUL in fixed-width binary field silently truncates returned text"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Embedded NUL in fixed-width binary field silently truncates returned text" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-READ-STRING")
   :tests (
    (:id "ALV-IO-040-POS" :kind :positive :status :scenario :fixture "Known field bytes 41 00 42; (vle-read-string f 3) consumes three bytes but returns prefix A, lossless field required" :expect :finding)
    (:id "ALV-IO-040-NEG" :kind :negative :status :scenario :fixture "Read exact bytes using verified binary numeric API, or constrain field to non-NUL text" :expect :no-finding)
    (:id "ALV-IO-040-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-041" :revision 1 :category :io :volume :cad
   :title "External process exit code interpreted as Lisp Boolean"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "External process exit code interpreted as Lisp Boolean" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-SYS-COMMAND" "AutoLISP Spec 0.14.87 / Function Entry: ACET-SYS-WAIT")
   :tests (
    (:id "ALV-IO-041-POS" :kind :positive :status :scenario :fixture "Documented successful process exit 0 and failed -1 both Lisp truthy; (if (acet-sys-command cmd) ...) assumes success" :expect :finding)
    (:id "ALV-IO-041-NEG" :kind :negative :status :scenario :fixture "Compare explicit required exit code and handle -1/error/time-out" :expect :no-finding)
    (:id "ALV-IO-041-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-042" :revision 1 :category :io :volume :cad
   :title "Spawn result interpreted as exit code without wait flag"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Spawn result interpreted as exit code without wait flag" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-STARTAPP" "AutoLISP Spec 0.14.87 / Function Entry: ACET-SYS-SPAWN")
   :tests (
    (:id "ALV-IO-042-POS" :kind :positive :status :scenario :fixture "Documented flags 0 returns process ID, code compares it to expected exit code 0" :expect :finding)
    (:id "ALV-IO-042-NEG" :kind :negative :status :scenario :fixture "Set wait flag where synchronous result required or use process ID with verified wait" :expect :no-finding)
    (:id "ALV-IO-042-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-165" :revision 1 :category :cad :volume :cad
   :title "Debugger hook operation assumed to take effect outside active debugger"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Debugger hook operation assumed to take effect outside active debugger" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: CLAL-BREAK" "AutoLISP Spec 0.14.87 / Function Entry: CLAL-NAV-FUNCTION" "AutoLISP Spec 0.14.87 / Function Entry: CLAL-NAV-FILE" "AutoLISP Spec 0.14.87 / Function Entry: CLAL-NAV-DIRECTORY" "AutoLISP Spec 0.14.87 / Function Entry: CLAL-SELECT-FILE")
   :tests (
    (:id "ALV-CAD-165-POS" :kind :positive :status :scenario :fixture "Known no debug session, CLAL-BREAK relied on as mandatory stop" :expect :finding)
    (:id "ALV-CAD-165-NEG" :kind :negative :status :scenario :fixture "Require active debugger hook or use explicit runtime assertion independent of debugger" :expect :no-finding)
    (:id "ALV-CAD-165-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-166" :revision 1 :category :cad :volume :cad
   :title "Linter completion T mistaken for proof no diagnostic emitted"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Linter completion T mistaken for proof no diagnostic emitted" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: CLAL-LINT-ENCODING-EXTENSIONS")
   :tests (
    (:id "ALV-CAD-166-POS" :kind :positive :status :scenario :fixture "CLAL-LINT-ENCODING-EXTENSIONS reports encoding extension then returns T; caller treats T as clean" :expect :finding)
    (:id "ALV-CAD-166-NEG" :kind :negative :status :scenario :fixture "Collect diagnostic stream or use verified explicit diagnostic result instead of completion sentinel" :expect :no-finding)
    (:id "ALV-CAD-166-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-167" :revision 1 :category :cad :volume :cad
   :title "Pasted sexp assumed equal to in-process copied value despite external clipboard"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Pasted sexp assumed equal to in-process copied value despite external clipboard" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: CLAL-CLIPBOARD-COPY-SEXP" "AutoLISP Spec 0.14.87 / Function Entry: CLAL-CLIPBOARD-PASTE-SEXP")
   :tests (
    (:id "ALV-CAD-167-POS" :kind :positive :status :scenario :fixture "Copy then external clipboard changes before paste; system clipboard preferred and parsed as different object" :expect :finding)
    (:id "ALV-CAD-167-NEG" :kind :negative :status :scenario :fixture "Keep own explicit object reference or verify parsed clipboard value before use" :expect :no-finding)
    (:id "ALV-CAD-167-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-016" :revision 1 :category :geo :volume :cad
   :title "Boundary polyline treated as complete island-aware boundary set"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Boundary polyline treated as complete island-aware boundary set" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: BPOLY")
   :tests (
    (:id "ALV-GEO-016-POS" :kind :positive :status :scenario :fixture "BricsCAD V25.2/V27.1 BPOLY on a region with a known island is used as the sole boundary for hole-aware area computation" :expect :finding)
    (:id "ALV-GEO-016-NEG" :kind :negative :status :scenario :fixture "Enumerate and classify outer and inner loops using verified boundary operation" :expect :no-finding)
    (:id "ALV-GEO-016-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-168" :revision 1 :category :cad :volume :cad
   :title "Viewport property tuple mistaken for proof of override"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Viewport property tuple mistaken for proof of override" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-VPLAYER-GET-COLOR" "AutoLISP Spec 0.14.87 / Function Entry: VL-VPLAYER-GET-LINETYPE" "AutoLISP Spec 0.14.87 / Function Entry: VL-VPLAYER-GET-LINEWEIGHT" "AutoLISP Spec 0.14.87 / Function Entry: VL-VPLAYER-GET-TRANSPARENCY")
   :tests (
    (:id "ALV-CAD-168-POS" :kind :positive :status :scenario :fixture "Layer has no color override; (if (vl-vplayer-get-color layer vp) ...) classifies it as overridden despite the third element NIL" :expect :finding)
    (:id "ALV-CAD-168-NEG" :kind :negative :status :scenario :fixture "Check third element of color tuple or second of other property tuples" :expect :no-finding)
    (:id "ALV-CAD-168-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-169" :revision 1 :category :cad :volume :cad
   :title "Viewport color consumed without discriminating ACI and truecolor"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Viewport color consumed without discriminating ACI and truecolor" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-VPLAYER-GET-COLOR")
   :tests (
    (:id "ALV-CAD-169-POS" :kind :positive :status :scenario :fixture "Known result (420 16711680 T) second element passed to ACI-only consumer" :expect :finding)
    (:id "ALV-CAD-169-NEG" :kind :negative :status :scenario :fixture "Dispatch on first element 62 or 420 and use corresponding representation" :expect :no-finding)
    (:id "ALV-CAD-169-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-170" :revision 1 :category :cad :volume :cad
   :title "Nested display pause not balanced before required screen update"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Nested display pause not balanced before required screen update" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-DISPLAYPAUSE")
   :tests (
    (:id "ALV-CAD-170-POS" :kind :positive :status :scenario :fixture "Two calls with T one with NIL then feedback requires screen update before outermost Lisp execution ends" :expect :finding)
    (:id "ALV-CAD-170-NEG" :kind :negative :status :scenario :fixture "Balance each pause on normal and exceptional paths before required update" :expect :no-finding)
    (:id "ALV-CAD-170-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-171" :revision 1 :category :cad :volume :cad
   :title "File-load optimizer assumed effective for command-line Lisp input"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :load-graph :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "File-load optimizer assumed effective for command-line Lisp input" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-OPTIMIZER")
   :tests (
    (:id "ALV-CAD-171-POS" :kind :positive :status :scenario :fixture "Optimizer set then interactively supplied DEFUN assumed optimized" :expect :finding)
    (:id "ALV-CAD-171-NEG" :kind :negative :status :scenario :fixture "Use verified file load for optimization or remove performance assumption" :expect :no-finding)
    (:id "ALV-CAD-171-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-172" :revision 1 :category :cad :volume :cad
   :title "Unknown system variable treated as writable using read-only predicate alone"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Unknown system variable treated as writable using read-only predicate alone" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-SYSVAR-READ-ONLY-P" "AutoLISP Spec 0.14.87 / Function Entry: VL-SYSVAR-P")
   :tests (
    (:id "ALV-CAD-172-POS" :kind :positive :status :scenario :fixture "(if (not (vl-sysvar-read-only-p name)) (setvar name v)) with known nonexistent name" :expect :finding)
    (:id "ALV-CAD-172-NEG" :kind :negative :status :scenario :fixture "Check VL-SYSVAR-P and then read-only predicate before assignment" :expect :no-finding)
    (:id "ALV-CAD-172-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-173" :revision 1 :category :cad :volume :cad
   :title "UCS restoration inferred from constant NIL result"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "UCS restoration inferred from constant NIL result" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-UCS-PREVIOUS")
   :tests (
    (:id "ALV-CAD-173-POS" :kind :positive :status :scenario :fixture "Code branches on NIL from VL-UCS-PREVIOUS to conclude no restoration occurred despite known previous UCS" :expect :finding)
    (:id "ALV-CAD-173-NEG" :kind :negative :status :scenario :fixture "Observe actual UCS state or manage explicit saved UCS" :expect :no-finding)
    (:id "ALV-CAD-173-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-174" :revision 1 :category :cad :volume :cad
   :title "Modeless prompt menu assumed to wait for input"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Modeless prompt menu assumed to wait for input" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-SHOWPROMPTMENU")
   :tests (
    (:id "ALV-CAD-174-POS" :kind :positive :status :scenario :fixture "VLE-SHOWPROMPTMENU result used as chosen keyword before any input operation" :expect :finding)
    (:id "ALV-CAD-174-NEG" :kind :negative :status :scenario :fixture "Use compatible input consumer such as GRREAD and handle unavailable menu" :expect :no-finding)
    (:id "ALV-CAD-174-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-175" :revision 1 :category :cad :volume :cad
   :title "Table scan omits anonymous records required for complete audit"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Table scan omits anonymous records required for complete audit" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-TABLE-LIST" "AutoLISP Spec 0.14.87 / Function Entry: VLE-TABLE-LIST-ALL")
   :tests (
    (:id "ALV-CAD-175-POS" :kind :positive :status :scenario :fixture "Audit requiring every block definition uses VLE-TABLE-LIST with anonymous blocks known present" :expect :finding)
    (:id "ALV-CAD-175-NEG" :kind :negative :status :scenario :fixture "Use VLE-TABLE-LIST-ALL when anonymous records are required" :expect :no-finding)
    (:id "ALV-CAD-175-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-017" :revision 1 :category :geo :volume :cad
   :title "Unsigned vector angle consumed as full oriented angle"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Unsigned vector angle consumed as full oriented angle" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-ARC-D-ANGLE" "AutoLISP Spec 0.14.87 / Function Entry: VLE-VECTOR-ANGLETO" "AutoLISP Spec 0.14.87 / Function Entry: VLE-VECTOR-ANGLETOREF")
   :tests (
    (:id "ALV-GEO-017-POS" :kind :positive :status :scenario :fixture "VLE-VECTOR-ANGLETO from positive X toward negative Y used as 0..2pi oriented rotation" :expect :finding)
    (:id "ALV-GEO-017-NEG" :kind :negative :status :scenario :fixture "Use VLE-VECTOR-ANGLETOREF with verified reference normal" :expect :no-finding)
    (:id "ALV-GEO-017-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-018" :revision 1 :category :geo :volume :cad
   :title "Cross product consumed as unit normal without normalization"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Cross product consumed as unit normal without normalization" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-VECTOR-CROSSPRODUCT")
   :tests (
    (:id "ALV-GEO-018-POS" :kind :positive :status :scenario :fixture "Cross product of (2 0 0) and (0 3 0) passed to consumer requiring length one" :expect :finding)
    (:id "ALV-GEO-018-NEG" :kind :negative :status :scenario :fixture "Check nondegeneracy and normalize result before unit-normal consumer" :expect :no-finding)
    (:id "ALV-GEO-018-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-019" :revision 1 :category :geo :volume :cad
   :title "Unit-axis predicate used to test arbitrary direction"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Unit-axis predicate used to test arbitrary direction" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-VECTOR-ISXAXIS" "AutoLISP Spec 0.14.87 / Function Entry: VLE-VECTOR-ISYAXIS" "AutoLISP Spec 0.14.87 / Function Entry: VLE-VECTOR-ISZAXIS")
   :tests (
    (:id "ALV-GEO-019-POS" :kind :positive :status :scenario :fixture "VLE-VECTOR-ISXAXIS on (2 0 0) expected to prove positive X direction" :expect :finding)
    (:id "ALV-GEO-019-NEG" :kind :negative :status :scenario :fixture "Normalize known nonzero vector or use appropriate directional predicate" :expect :no-finding)
    (:id "ALV-GEO-019-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DXF-020" :revision 1 :category :dxf :volume :cad
   :title "APPID deletion pattern exceeds authorized XData scope"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :dxf-schema :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ()
   :message "APPID deletion pattern exceeds authorized XData scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-APPID-DELETE")
   :tests (
    (:id "ALV-DXF-020-POS" :kind :positive :status :scenario :fixture "Project authorizes only APPID MYAPP but ACET-APPID-DELETE receives \"*\" which can delete XData from all matching apps and entities" :expect :finding)
    (:id "ALV-DXF-020-NEG" :kind :negative :status :scenario :fixture "Pass verified exact APPID or explicitly authorize and enumerate matching scope" :expect :no-finding)
    (:id "ALV-DXF-020-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-176" :revision 1 :category :cad :volume :cad
   :title "Eager ACET-AUTOLOAD2 mistaken for deferred load"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :load-graph :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Eager ACET-AUTOLOAD2 mistaken for deferred load" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-AUTOLOAD2")
   :tests (
    (:id "ALV-CAD-176-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS file with known load-time changes supplied to ACET-AUTOLOAD2 before initialization assuming no effects yet" :expect :finding)
    (:id "ALV-CAD-176-NEG" :kind :negative :status :scenario :fixture "Use verified deferred loader or perform prerequisites before eager load" :expect :no-finding)
    (:id "ALV-CAD-176-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-177" :revision 1 :category :cad :volume :cad
   :title "Anonymous block creation assumed to replace source entities"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :selection-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Anonymous block creation assumed to replace source entities" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-BLOCK-MAKE-ANON")
   :tests (
    (:id "ALV-CAD-177-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS ACET-BLOCK-MAKE-ANON followed by insert assumes originals removed" :expect :finding)
    (:id "ALV-CAD-177-NEG" :kind :negative :status :scenario :fixture "Retain or remove originals explicitly under verified ownership and success conditions" :expect :no-finding)
    (:id "ALV-CAD-177-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-043" :revision 1 :category :io :volume :cad
   :title "Bare filename directory extraction redirects relative operation to root"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Bare filename directory extraction redirects relative operation to root" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-FILENAME-DIRECTORY" "AutoLISP Spec 0.14.87 / Function Entry: ACET::PATHONLY")
   :tests (
    (:id "ALV-IO-043-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS (acet-filename-directory \"c.dwg\") returns \"/\" used as base for sibling file intended in working directory" :expect :finding)
    (:id "ALV-IO-043-NEG" :kind :negative :status :scenario :fixture "Handle bare names separately and resolve explicit project base" :expect :no-finding)
    (:id "ALV-IO-043-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-044" :revision 1 :category :io :volume :cad
   :title "Expanded filename mistaken for canonical containment proof"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ()
   :message "Expanded filename mistaken for canonical containment proof" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET::NORMALIZE-FILENAME" "AutoLISP Spec 0.14.87 / Function Entry: ACET::EXPANDFN")
   :tests (
    (:id "ALV-IO-044-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS ACET::EXPANDFN with NIL preserves /a/b/../c.dwg and result used as proof path lies under /a/b" :expect :finding)
    (:id "ALV-IO-044-NEG" :kind :negative :status :scenario :fixture "Use verified canonical containment check including symlink policy" :expect :no-finding)
    (:id "ALV-IO-044-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-178" :revision 1 :category :cad :volume :cad
   :title "Raw ByLayer or ByBlock properties mistaken for effective values"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :dxf-schema :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Raw ByLayer or ByBlock properties mistaken for effective values" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GENERAL-PROPS-GET" "AutoLISP Spec 0.14.87 / Function Entry: ACET-GENERAL-PROPS-GET-PAIRS")
   :tests (
    (:id "ALV-CAD-178-POS" :kind :positive :status :scenario :fixture "Known raw color 256 from ACET-GENERAL-PROPS-GET-PAIRS treated as effective entity ACI" :expect :finding)
    (:id "ALV-CAD-178-NEG" :kind :negative :status :scenario :fixture "Resolve inherited property through layer or insertion context" :expect :no-finding)
    (:id "ALV-CAD-178-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-SEL-016" :revision 1 :category :sel :volume :cad
   :title "Selection deduplication mistaken for drawing entity deletion"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Selection deduplication mistaken for drawing entity deletion" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-SS-REMOVE-DUPS")
   :tests (
    (:id "ALV-SEL-016-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS ACET-SS-REMOVE-DUPS result used as proof database no longer contains duplicates" :expect :finding)
    (:id "ALV-SEL-016-NEG" :kind :negative :status :scenario :fixture "Explicitly delete authorized duplicate entities after verifying identities" :expect :no-finding)
    (:id "ALV-SEL-016-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-SEL-017" :revision 1 :category :sel :volume :cad
   :title "Selection deduplication assumed invariant under endpoint reversal"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Selection deduplication assumed invariant under endpoint reversal" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-SS-REMOVE-DUPS")
   :tests (
    (:id "ALV-SEL-017-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS reversed coincident lines known present and deduplication assumed to remove either one" :expect :finding)
    (:id "ALV-SEL-017-NEG" :kind :negative :status :scenario :fixture "Use verified orientation-independent geometric identity if required" :expect :no-finding)
    (:id "ALV-SEL-017-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-SEL-018" :revision 1 :category :sel :volume :cad
   :title "Visibility operation count consumed as selection set"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :selection-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Visibility operation count consumed as selection set" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-SS-VISIBLE")
   :tests (
    (:id "ALV-SEL-018-POS" :kind :positive :status :scenario :fixture "(sslength (acet-ss-visible ss 0)) passes integer count, not selection set" :expect :finding)
    (:id "ALV-SEL-018-NEG" :kind :negative :status :scenario :fixture "Use original selection set and separately inspect returned count" :expect :no-finding)
    (:id "ALV-SEL-018-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-179" :revision 1 :category :cad :volume :cad
   :title "Text justification assumes atomic failure on mixed selection"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Text justification assumes atomic failure on mixed selection" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-TJUST")
   :tests (
    (:id "ALV-CAD-179-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS ACET-TJUST receives text then LINE and caller assumes error leaves preceding text unchanged" :expect :finding)
    (:id "ALV-CAD-179-NEG" :kind :negative :status :scenario :fixture "Validate all selection types before mutation or wrap in verified rollback" :expect :no-finding)
    (:id "ALV-CAD-179-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-180" :revision 1 :category :cad :volume :cad
   :title "UCS orientation update assumed to preserve origin"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "UCS orientation update assumed to preserve origin" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-UCS-SET-Z")
   :tests (
    (:id "ALV-CAD-180-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS current nonzero UCS origin then ACET-UCS-SET-Z expected to retain it" :expect :finding)
    (:id "ALV-CAD-180-NEG" :kind :negative :status :scenario :fixture "Save and explicitly restore or construct intended UCS origin" :expect :no-finding)
    (:id "ALV-CAD-180-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-020" :revision 1 :category :geo :volume :cad
   :title "Closed polyline vertex list assumed to repeat first vertex"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Closed polyline vertex list assumed to repeat first vertex" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-VERTEX-LIST" "AutoLISP Spec 0.14.87 / Function Entry: ACET::PL-POINT-LIST")
   :tests (
    (:id "ALV-GEO-020-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS ACET::PL-POINT-LIST of closed polyline traversed only adjacent pairs and last-to-first segment required" :expect :finding)
    (:id "ALV-GEO-020-NEG" :kind :negative :status :scenario :fixture "Use closure flag and explicitly include last-to-first segment" :expect :no-finding)
    (:id "ALV-GEO-020-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-045" :revision 1 :category :io :volume :cad
   :title "Directory traversal result assumed to exclude input root"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Directory traversal result assumed to exclude input root" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: DOS_DIRTREE")
   :tests (
    (:id "ALV-IO-045-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS DOS_DIRTREE result used to delete only children but includes root as first item" :expect :finding)
    (:id "ALV-IO-045-NEG" :kind :negative :status :scenario :fixture "Filter input root using verified normalized identity before child-only effects" :expect :no-finding)
    (:id "ALV-IO-045-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-181" :revision 1 :category :cad :volume :cad
   :title "Inherited color sentinel converted as effective RGB"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :dxf-schema :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Inherited color sentinel converted as effective RGB" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-ACI2RGB" "AutoLISP Spec 0.14.87 / Function Entry: DOS_ACITORGB")
   :tests (
    (:id "ALV-CAD-181-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS DOS_ACITORGB of 256 yields black which is used as actual ByLayer color" :expect :finding)
    (:id "ALV-CAD-181-NEG" :kind :negative :status :scenario :fixture "Resolve ByLayer and ByBlock context before converting an explicit ACI" :expect :no-finding)
    (:id "ALV-CAD-181-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-021" :revision 1 :category :geo :volume :cad
   :title "Bidirectional line projection mistaken for directed ray intersection"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Bidirectional line projection mistaken for directed ray intersection" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-VECTOR-PROJECT-POINTTOENTITY")
   :tests (
    (:id "ALV-GEO-021-POS" :kind :positive :status :scenario :fixture "Object intersects only behind point relative to direction and result used as forward ray hit" :expect :finding)
    (:id "ALV-GEO-021-NEG" :kind :negative :status :scenario :fixture "Check signed projection along direction before accepting result" :expect :no-finding)
    (:id "ALV-GEO-021-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-022" :revision 1 :category :geo :volume :cad
   :title "Default Z normal mistaken for evidence entity is planar"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Default Z normal mistaken for evidence entity is planar" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-OBJECT-NORMAL-VECTOR" "AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-OBJECT-Z-AXIS")
   :tests (
    (:id "ALV-GEO-022-POS" :kind :positive :status :scenario :fixture "Known nonplanar entity returns (0 0 1) and caller infers its plane" :expect :finding)
    (:id "ALV-GEO-022-NEG" :kind :negative :status :scenario :fixture "Check planarity separately before interpreting normal" :expect :no-finding)
    (:id "ALV-GEO-022-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-023" :revision 1 :category :geo :volume :cad
   :title "Ignored scale argument relied on for expanded selection extents"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :selection-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Ignored scale argument relied on for expanded selection extents" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-SS-EXTENTS")
   :tests (
    (:id "ALV-GEO-023-POS" :kind :positive :status :scenario :fixture "ACET-GEOM-SS-EXTENTS with scale 2 expected to double bounding box for visibility margin" :expect :finding)
    (:id "ALV-GEO-023-NEG" :kind :negative :status :scenario :fixture "Compute documented extents then apply explicit margin" :expect :no-finding)
    (:id "ALV-GEO-023-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-024" :revision 1 :category :geo :volume :cad
   :title "Vector side number mistaken for Boolean side predicate"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Vector side number mistaken for Boolean side predicate" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-VECTOR-SIDE")
   :tests (
    (:id "ALV-GEO-024-POS" :kind :positive :status :scenario :fixture "(if (acet-geom-vector-side p a b) ...) intended to test left side but negative and zero are truthy" :expect :finding)
    (:id "ALV-GEO-024-NEG" :kind :negative :status :scenario :fixture "Explicitly compare result with 1.0 or use sign comparison" :expect :no-finding)
    (:id "ALV-GEO-024-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-025" :revision 1 :category :geo :volume :cad
   :title "First polygon self-intersection mistaken for complete intersection inventory"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "First polygon self-intersection mistaken for complete intersection inventory" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-SELF-INTERSECT")
   :tests (
    (:id "ALV-GEO-025-POS" :kind :positive :status :scenario :fixture "Polygon known to have multiple intersections; ACET-GEOM-SELF-INTERSECT result used as exhaustive point list" :expect :finding)
    (:id "ALV-GEO-025-NEG" :kind :negative :status :scenario :fixture "Use verified all-intersections algorithm or treat result only as first witness" :expect :no-finding)
    (:id "ALV-GEO-025-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-182" :revision 1 :category :cad :volume :cad
   :title "Safe-command sequence assumed completed without auto-end or terminating input"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-traces :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Safe-command sequence assumed completed without auto-end or terminating input" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-SAFE-COMMAND")
   :tests (
    (:id "ALV-CAD-182-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS ACET-SAFE-COMMAND with start T autoEnd NIL and incomplete command list followed by incompatible command" :expect :finding)
    (:id "ALV-CAD-182-NEG" :kind :negative :status :scenario :fixture "Finish or explicitly cancel active command before incompatible command" :expect :no-finding)
    (:id "ALV-CAD-182-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-SEL-019" :revision 1 :category :sel :volume :cad
   :title "Bulk entity erase treated as idempotent despite unerase semantics"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :object-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Bulk entity erase treated as idempotent despite unerase semantics" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-SS-ENTDEL")
   :tests (
    (:id "ALV-SEL-019-POS" :kind :positive :status :scenario :fixture "Selection retained across repeated ACET-SS-ENTDEL; known already erased entities expected to remain erased" :expect :finding)
    (:id "ALV-SEL-019-NEG" :kind :negative :status :scenario :fixture "Filter known live entities and track operation state before calling toggle-like erase" :expect :no-finding)
    (:id "ALV-SEL-019-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-183" :revision 1 :category :cad :volume :cad
   :title "NIL viewport override value unintentionally removes override"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "NIL viewport override value unintentionally removes override" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-VPLAYER-SET-COLOR" "AutoLISP Spec 0.14.87 / Function Entry: VL-VPLAYER-SET-LINETYPE" "AutoLISP Spec 0.14.87 / Function Entry: VL-VPLAYER-SET-LINEWEIGHT" "AutoLISP Spec 0.14.87 / Function Entry: VL-VPLAYER-SET-TRANSPARENCY" "AutoLISP Spec 0.14.87 / Function Entry: VL-VPLAYER-SET-TRUECOLOR")
   :tests (
    (:id "ALV-CAD-183-POS" :kind :positive :status :scenario :fixture "Existing viewport color override must be retained when lookup fails; failed lookup NIL flows into VL-VPLAYER-SET-COLOR and removes override" :expect :finding)
    (:id "ALV-CAD-183-NEG" :kind :negative :status :scenario :fixture "Guard unsuccessful lookup; pass NIL only for explicit removal" :expect :no-finding)
    (:id "ALV-CAD-183-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-184" :revision 1 :category :cad :volume :cad
   :title "Viewport lineweight outside discrete permitted values"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Viewport lineweight outside discrete permitted values" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-VPLAYER-SET-LINEWEIGHT")
   :tests (
    (:id "ALV-CAD-184-POS" :kind :positive :status :scenario :fixture "VL-VPLAYER-SET-LINEWEIGHT receives 17, absent from documented enumeration" :expect :finding)
    (:id "ALV-CAD-184-NEG" :kind :negative :status :scenario :fixture "Use documented 18 or other verified value" :expect :no-finding)
    (:id "ALV-CAD-184-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-185" :revision 1 :category :cad :volume :cad
   :title "Viewport transparency outside type-specific range"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Viewport transparency outside type-specific range" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-VPLAYER-SET-TRANSPARENCY")
   :tests (
    (:id "ALV-CAD-185-POS" :kind :positive :status :scenario :fixture "Integer 256 or real 1.5 passed as transparency" :expect :finding)
    (:id "ALV-CAD-185-NEG" :kind :negative :status :scenario :fixture "Integer 128 or real 0.5 in respective documented range" :expect :no-finding)
    (:id "ALV-CAD-185-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-186" :revision 1 :category :cad :volume :cad
   :title "Integer transparency used under fractional representation contract"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Integer transparency used under fractional representation contract" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VL-VPLAYER-SET-TRANSPARENCY")
   :tests (
    (:id "ALV-CAD-186-POS" :kind :positive :status :scenario :fixture "Code intending maximum normalized transparency supplies integer 1 instead of real 1.0; documented integer domain is 0..255" :expect :finding)
    (:id "ALV-CAD-186-NEG" :kind :negative :status :scenario :fixture "Use real 1.0 under normalized representation or convert explicitly to integer 255" :expect :no-finding)
    (:id "ALV-CAD-186-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-187" :revision 1 :category :cad :volume :cad
   :title "Fast-COM setter result mistaken for previous status"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :def-use :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Fast-COM setter result mistaken for previous status" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-FASTCOM")
   :tests (
    (:id "ALV-CAD-187-POS" :kind :positive :status :scenario :fixture "Save (vle-fastcom nil) and restore returned NIL despite initial enabled state; result is active status after call" :expect :finding)
    (:id "ALV-CAD-187-NEG" :kind :negative :status :scenario :fixture "Acquire verified prior status independently before toggling" :expect :no-finding)
    (:id "ALV-CAD-187-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-188" :revision 1 :category :cad :volume :cad
   :title "Refresh assumed to clear temporary graphics"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Refresh assumed to clear temporary graphics" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-DISPLAYUPDATE")
   :tests (
    (:id "ALV-CAD-188-POS" :kind :positive :status :scenario :fixture "Temporary GRDRAW geometry must disappear; VLE-DISPLAYUPDATE preserves it by contract" :expect :finding)
    (:id "ALV-CAD-188-NEG" :kind :negative :status :scenario :fixture "Use verified temporary graphics clearing operation such as ACET-CLEAR-TEMP-GRAPHICS" :expect :no-finding)
    (:id "ALV-CAD-188-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-046" :revision 1 :category :io :volume :cad
   :title "Compiled shape output assumed in current or requested directory rather than source folder"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Compiled shape output assumed in current or requested directory rather than source folder" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: VLE-COMPILE-SHAPE")
   :tests (
    (:id "ALV-IO-046-POS" :kind :positive :status :scenario :fixture "Known source found through support path /fonts/a.shp; code expects /project/a.shx after VLE-COMPILE-SHAPE" :expect :finding)
    (:id "ALV-IO-046-NEG" :kind :negative :status :scenario :fixture "Use returned path and account for source-folder output" :expect :no-finding)
    (:id "ALV-IO-046-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-189" :revision 1 :category :cad :volume :cad
   :title "Purge completion NIL interpreted as evidence block remains"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Purge completion NIL interpreted as evidence block remains" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-BLOCK-PURGE")
   :tests (
    (:id "ALV-CAD-189-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS returns void NIL; branch on NIL to declare purge unsuccessful" :expect :finding)
    (:id "ALV-CAD-189-NEG" :kind :negative :status :scenario :fixture "Check actual block table state after purge where deletion is required" :expect :no-finding)
    (:id "ALV-CAD-189-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-190" :revision 1 :category :cad :volume :cad
   :title "Missing dictionary confused with empty dictionary or missing entry"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dictionary-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Missing dictionary confused with empty dictionary or missing entry" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-DICT-NAME-LIST" "AutoLISP Spec 0.14.87 / Function Entry: ACET-DICT-ENAME")
   :tests (
    (:id "ALV-CAD-190-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS ACET-DICT-NAME-LIST returns NIL both for empty ACAD_GROUP and NOSUCH; code interprets NIL as existence of empty dictionary" :expect :finding)
    (:id "ALV-CAD-190-NEG" :kind :negative :status :scenario :fixture "Check dictionary existence independently and only then inspect contents" :expect :no-finding)
    (:id "ALV-CAD-190-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-DXF-021" :revision 1 :category :dxf :volume :cad
   :title "Default completion relied on without prerequisite DXF anchor groups"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :dxf-schema :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Default completion relied on without prerequisite DXF anchor groups" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-ELIST-ADD-DEFAULTS")
   :tests (
    (:id "ALV-DXF-021-POS" :kind :positive :status :scenario :fixture "Input ((0 . \"LINE\") (62 . 3)) then consumer requires layer and linetype fields; measured only 370 added" :expect :finding)
    (:id "ALV-DXF-021-NEG" :kind :negative :status :scenario :fixture "Explicitly ensure required layer and linetype fields or check actual association presence" :expect :no-finding)
    (:id "ALV-DXF-021-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-026" :revision 1 :category :geo :volume :cad
   :title "Curve scan resolution outside open unit interval"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Curve scan resolution outside open unit interval" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-ENT-CURVEPOINTS")
   :tests (
    (:id "ALV-GEO-026-POS" :kind :positive :status :scenario :fixture "ACET-ENT-CURVEPOINTS with resolution 0.0 or 1.0" :expect :finding)
    (:id "ALV-GEO-026-NEG" :kind :negative :status :scenario :fixture "Use numeric resolution strictly between 0 and 1" :expect :no-finding)
    (:id "ALV-GEO-026-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-047" :revision 1 :category :io :volume :cad
   :title "Global backup deletion violates per-file retention policy"
   :class :p :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :project-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract :required-parameters-resolved :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:backup-retention-policy :type :contract-ref :default :required :unit :none :description "Named project authorization or storage-scope policy; absent policy is not success"))
   :message "Global backup deletion violates per-file retention policy" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-FILE-BACKUP-DELETE")
   :tests (
    (:id "ALV-IO-047-POS" :kind :positive :status :scenario :fixture "Backups for A and B exist; policy permits deleting only A but ACET-FILE-BACKUP-DELETE deletes all backups created by ACET-FILE-BACKUP" :expect :finding)
    (:id "ALV-IO-047-NEG" :kind :negative :status :scenario :fixture "Use verified per-file removal within allowed scope" :expect :no-finding)
    (:id "ALV-IO-047-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-027" :revision 1 :category :geo :volume :cad
   :title "Measured unsigned minor arc angle used as signed sweep"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Measured unsigned minor arc angle used as signed sweep" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-ARC-3P-D-ANGLE")
   :tests (
    (:id "ALV-GEO-027-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS clockwise semicircle (1 0),(0 -1),(-1 0) yields positive pi; code uses sign to derive clockwise bulge" :expect :finding)
    (:id "ALV-GEO-027-NEG" :kind :negative :status :scenario :fixture "Compute verified oriented sweep from three points and plane normal" :expect :no-finding)
    (:id "ALV-GEO-027-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-028" :revision 1 :category :geo :volume :cad
   :title "Virtual extension intersection treated as intersection of original finite entities"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Virtual extension intersection treated as intersection of original finite entities" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-INTERSECTWITH")
   :tests (
    (:id "ALV-GEO-028-POS" :kind :positive :status :scenario :fixture "Intersection required on both finite segments but flags 1 or 2 permit extension past endpoint" :expect :finding)
    (:id "ALV-GEO-028-NEG" :kind :negative :status :scenario :fixture "Use flags 0 or independently verify intersection lies on each finite entity" :expect :no-finding)
    (:id "ALV-GEO-028-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-029" :revision 1 :category :geo :volume :cad
   :title "Coincident endpoints mistaken for zero-length closed curve"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Coincident endpoints mistaken for zero-length closed curve" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-OBJECT-END-POINTS")
   :tests (
    (:id "ALV-GEO-029-POS" :kind :positive :status :scenario :fixture "Measured circle yields identical start and end; caller computes zero curve length from endpoint distance and discards circle" :expect :finding)
    (:id "ALV-GEO-029-NEG" :kind :negative :status :scenario :fixture "Distinguish closed curve and use verified curve-length API" :expect :no-finding)
    (:id "ALV-GEO-029-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-030" :revision 1 :category :geo :volume :cad
   :title "View-dependent pixel size reused after zoom or viewport change"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "View-dependent pixel size reused after zoom or viewport change" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-PIXEL-UNIT")
   :tests (
    (:id "ALV-GEO-030-POS" :kind :positive :status :scenario :fixture "Pixel unit derived from VIEWSIZE and SCREENSIZE cached across changed view scale and used for display-sized geometry" :expect :finding)
    (:id "ALV-GEO-030-NEG" :kind :negative :status :scenario :fixture "Recompute after view/window changes or use explicit model-space units" :expect :no-finding)
    (:id "ALV-GEO-030-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-031" :revision 1 :category :geo :volume :cad
   :title "Zero bulge passed to arc-only information operation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Zero bulge passed to arc-only information operation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-PLINE-ARC-INFO")
   :tests (
    (:id "ALV-GEO-031-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS (acet-geom-pline-arc-info '(0 0) '(2 0) 0) errors" :expect :finding)
    (:id "ALV-GEO-031-NEG" :kind :negative :status :scenario :fixture "Branch on zero bulge and handle straight segment separately" :expect :no-finding)
    (:id "ALV-GEO-031-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-032" :revision 1 :category :geo :volume :cad
   :title "Planar point rotation assumed to preserve elevation of spatial point"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Planar point rotation assumed to preserve elevation of spatial point" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-POINT-ROTATE")
   :tests (
    (:id "ALV-GEO-032-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS rotation of (2 1 5) about (1 1 3) returns Z=3 rather than original 5" :expect :finding)
    (:id "ALV-GEO-032-NEG" :kind :negative :status :scenario :fixture "Use explicit axis/plane rotation preserving intended elevation" :expect :no-finding)
    (:id "ALV-GEO-032-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-033" :revision 1 :category :geo :volume :cad
   :title "Parallel predicate mistaken for proof of nonzero direction"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Parallel predicate mistaken for proof of nonzero direction" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GEOM-VECTOR-PARALLEL")
   :tests (
    (:id "ALV-GEO-033-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 measured zero vector parallel to (1 0 0); code uses T as proof of nonzero direction" :expect :finding)
    (:id "ALV-GEO-033-NEG" :kind :negative :status :scenario :fixture "Check nonzero length for both operands before accepting parallelism as a direction relation" :expect :no-finding)
    (:id "ALV-GEO-033-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-191" :revision 1 :category :cad :volume :cad
   :title "Batch custom-variable query assumed to return all requested values"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Batch custom-variable query assumed to return all requested values" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-GETVAR")
   :tests (
    (:id "ALV-CAD-191-POS" :kind :positive :status :scenario :fixture "Measured V26 macOS (acet-getvar '(\"XA1\" 1 \"XA2\" 1)) returns only \"one\"; caller treats result as two-value record" :expect :finding)
    (:id "ALV-CAD-191-NEG" :kind :negative :status :scenario :fixture "Query each variable individually with verified retrieval semantics" :expect :no-finding)
    (:id "ALV-CAD-191-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-192" :revision 1 :category :cad :volume :cad
   :title "Attribute query mode consumed using wrong result schema"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Attribute query mode consumed using wrong result schema" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-INSERT-ATTRIB-GET" "AutoLISP Spec 0.14.87 / Function Entry: ACET-GET-ATT")
   :tests (
    (:id "ALV-CAD-192-POS" :kind :positive :status :scenario :fixture "Mode 2 returns tags only; caller expects tag/value pairs and applies ASSOC" :expect :finding)
    (:id "ALV-CAD-192-NEG" :kind :negative :status :scenario :fixture "Request mode 1 for pairs or consume tags as strings" :expect :no-finding)
    (:id "ALV-CAD-192-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-193" :revision 1 :category :cad :volume :cad
   :title "Suppressed missing attribute hint mistaken for guaranteed update"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Suppressed missing attribute hint mistaken for guaranteed update" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-INSERT-ATTRIB-MOD" "AutoLISP Spec 0.14.87 / Function Entry: ACET-INSERT-ATTRIB-SET" "AutoLISP Spec 0.14.87 / Function Entry: ACET-MOD-ATT")
   :tests (
    (:id "ALV-CAD-193-POS" :kind :positive :status :scenario :fixture "Tag known absent; suppress T used and code assumes requested attribute updated" :expect :finding)
    (:id "ALV-CAD-193-NEG" :kind :negative :status :scenario :fixture "Check tag existence and verify postcondition rather than rely on no hint" :expect :no-finding)
    (:id "ALV-CAD-193-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-194" :revision 1 :category :cad :volume :cad
   :title "Layer state predicate used as safe test of layer existence"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Layer state predicate used as safe test of layer existence" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-LAYER-LOCKED" "AutoLISP Spec 0.14.87 / Function Entry: ACET-LAYER-OFF")
   :tests (
    (:id "ALV-CAD-194-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS unknown layer passed to ACET-LAYER-LOCKED expected NIL but errors" :expect :finding)
    (:id "ALV-CAD-194-NEG" :kind :negative :status :scenario :fixture "Check table entry existence before querying state" :expect :no-finding)
    (:id "ALV-CAD-194-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-034" :revision 1 :category :geo :volume :cad
   :title "Polyline segment extraction assumed to preserve arc bulges"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Polyline segment extraction assumed to preserve arc bulges" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-PLINE-SEGMENT-LIST")
   :tests (
    (:id "ALV-GEO-034-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS polyline with arcs is converted to short lines without bulge, consumed for exact rebuild" :expect :finding)
    (:id "ALV-GEO-034-NEG" :kind :negative :status :scenario :fixture "Extract exact vertices and bulges using verified entity schema before rebuilding" :expect :no-finding)
    (:id "ALV-GEO-034-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-035" :revision 1 :category :geo :volume :cad
   :title "Polyline rebuild assumed width-preserving on measured BricsCAD"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Polyline rebuild assumed width-preserving on measured BricsCAD" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-PLINES-REBUILD")
   :tests (
    (:id "ALV-GEO-035-POS" :kind :positive :status :scenario :fixture "Source polyline has nonzero variable widths and V26 macOS rebuild used for exact geometric/visual preservation despite measured width loss" :expect :finding)
    (:id "ALV-GEO-035-NEG" :kind :negative :status :scenario :fixture "Save widths and restore via verified exact reconstruction" :expect :no-finding)
    (:id "ALV-GEO-035-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-036" :revision 1 :category :geo :volume :cad
   :title "Text rotation assumed same pivot for TEXT and MTEXT"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Text rotation assumed same pivot for TEXT and MTEXT" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-ROTATE-TEXT")
   :tests (
    (:id "ALV-GEO-036-POS" :kind :positive :status :scenario :fixture "Measured BricsCAD V26 macOS TEXT rotates about box middle, MTEXT about insertion point; algorithm requires insertion-point pivot for both" :expect :finding)
    (:id "ALV-GEO-036-NEG" :kind :negative :status :scenario :fixture "Use verified explicit pivot transform for each type" :expect :no-finding)
    (:id "ALV-GEO-036-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-SEL-020" :revision 1 :category :sel :volume :cad
   :title "Annotation filtering assumed to retain block insert entities"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Annotation filtering assumed to retain block insert entities" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-SS-ANNOTATION-FILTER" "AutoLISP Spec 0.14.87 / Function Entry: ACET-ANNOTATION-SS")
   :tests (
    (:id "ALV-SEL-020-POS" :kind :positive :status :scenario :fixture "Input selection contains INSERT and caller requires block identity; operation replaces INSERT with its attributes" :expect :finding)
    (:id "ALV-SEL-020-NEG" :kind :negative :status :scenario :fixture "Preserve original block selection or explicitly map attribute owner" :expect :no-finding)
    (:id "ALV-SEL-020-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-SEL-021" :revision 1 :category :sel :volume :cad
   :title "Selection filtering result wrapper consumed as raw selection set"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Selection filtering result wrapper consumed as raw selection set" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-SS-MOD")
   :tests (
    (:id "ALV-SEL-021-POS" :kind :positive :status :scenario :fixture "(sslength (acet-ss-mod ss 1 nil)) receives list (selectionset 0 0 0), not pickset" :expect :finding)
    (:id "ALV-SEL-021-NEG" :kind :negative :status :scenario :fixture "Extract first element and handle NIL before SSLENGTH" :expect :no-finding)
    (:id "ALV-SEL-021-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-195" :revision 1 :category :cad :volume :cad
   :title "Previous selection retrieval relied on after explicit clear"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :selection-contracts :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Previous selection retrieval relied on after explicit clear" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-SS-CLEAR-PREV")
   :tests (
    (:id "ALV-CAD-195-POS" :kind :positive :status :scenario :fixture "ACET-SS-CLEAR-PREV then (ssget \"_P\") consumed as prior selection without intervening acquisition" :expect :finding)
    (:id "ALV-CAD-195-NEG" :kind :negative :status :scenario :fixture "Save selection before clearing or reacquire explicitly" :expect :no-finding)
    (:id "ALV-CAD-195-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-196" :revision 1 :category :cad :volume :cad
   :title "Text conversion assumed to delete original entity"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :object-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Text conversion assumed to delete original entity" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-TEXT2MTEXT")
   :tests (
    (:id "ALV-CAD-196-POS" :kind :positive :status :scenario :fixture "ACET-TEXT2MTEXT creates MTEXT but original TEXT remains; code assumes replacement and duplicate drawing text violates policy" :expect :finding)
    (:id "ALV-CAD-196-NEG" :kind :negative :status :scenario :fixture "Verify new MTEXT then explicitly remove authorized source if replacement intended" :expect :no-finding)
    (:id "ALV-CAD-196-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-197" :revision 1 :category :cad :volume :cad
   :title "Temporary segment redraw assumed additive"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Temporary segment redraw assumed additive" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-TEMP-SEGMENT")
   :tests (
    (:id "ALV-CAD-197-POS" :kind :positive :status :scenario :fixture "Two ACET-TEMP-SEGMENT calls intended to leave both previews visible; second clears first" :expect :finding)
    (:id "ALV-CAD-197-NEG" :kind :negative :status :scenario :fixture "Use a verified additive transient drawing API or redraw full preview" :expect :no-finding)
    (:id "ALV-CAD-197-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-RES-111" :revision 1 :category :res :volume :cad
   :title "Successfully acquired progress meter not closed on feasible exit"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :lifetimes)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Successfully acquired progress meter not closed on feasible exit" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-UI-PROGRESS-INIT" "AutoLISP Spec 0.14.87 / Function Entry: ACET-UI-PROGRESS-DONE" "AutoLISP Spec 0.14.87 / Function Entry: ACET-UI-PROGRESS-SAFE")
   :tests (
    (:id "ALV-RES-111-POS" :kind :positive :status :scenario :fixture "INIT succeeds then error/cancel branch exits without DONE against required UI cleanup" :expect :finding)
    (:id "ALV-RES-111-NEG" :kind :negative :status :scenario :fixture "Close successfully acquired meter on all required exits" :expect :no-finding)
    (:id "ALV-RES-111-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-198" :revision 1 :category :cad :volume :cad
   :title "Progress message update assumed to preserve position"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Progress message update assumed to preserve position" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-UI-PROGRESS-SAFE")
   :tests (
    (:id "ALV-CAD-198-POS" :kind :positive :status :scenario :fixture "Current progress 50, update with string, code expects position stays 50 despite documented reset to zero" :expect :finding)
    (:id "ALV-CAD-198-NEG" :kind :negative :status :scenario :fixture "Reapply desired absolute position after message update" :expect :no-finding)
    (:id "ALV-CAD-198-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-199" :revision 1 :category :cad :volume :cad
   :title "Positive progress number used as relative increment"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Positive progress number used as relative increment" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-UI-PROGRESS-SAFE")
   :tests (
    (:id "ALV-CAD-199-POS" :kind :positive :status :scenario :fixture "Multiple calls with 1 intended to advance one step; positive arguments set absolute position" :expect :finding)
    (:id "ALV-CAD-199-NEG" :kind :negative :status :scenario :fixture "Use documented negative increment or compute absolute position" :expect :no-finding)
    (:id "ALV-CAD-199-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-200" :revision 1 :category :cad :volume :cad
   :title "Dialog selector assumed modal under command-line fallback conditions"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :host-state :command-traces :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dialog selector assumed modal under command-line fallback conditions" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-UI-TABLE-NAME-GET" "AutoLISP Spec 0.14.87 / Function Entry: ACET-UI-TABLE-NAME-GET-DLG")
   :tests (
    (:id "ALV-CAD-200-POS" :kind :positive :status :scenario :fixture "CMDDIA=0 or outer script command known active; application assumes ACET-UI-TABLE-NAME-GET-DLG opens dialog" :expect :finding)
    (:id "ALV-CAD-200-NEG" :kind :negative :status :scenario :fixture "Account for command-line fallback or require verified modal context" :expect :no-finding)
    (:id "ALV-CAD-200-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-201" :revision 1 :category :cad :volume :cad
   :title "Table selector allowing new names interpreted as existence proof"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Table selector allowing new names interpreted as existence proof" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-UI-TABLE-NAME-GET" "AutoLISP Spec 0.14.87 / Function Entry: ACET-UI-TABLE-NAME-GET-CMD" "AutoLISP Spec 0.14.87 / Function Entry: ACET-UI-TABLE-NAME-GET-DLG")
   :tests (
    (:id "ALV-CAD-201-POS" :kind :positive :status :scenario :fixture "Flags include 1 permitting new name, then result used as existing table key without check" :expect :finding)
    (:id "ALV-CAD-201-NEG" :kind :negative :status :scenario :fixture "Disallow new names or verify/create selected entry before use" :expect :no-finding)
    (:id "ALV-CAD-201-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-048" :revision 1 :category :io :volume :cad
   :title "Default custom-variable storage writes beyond drawing-only policy"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract :required-parameters-resolved :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:custom-variable-storage-policy :type :contract-ref :default :required :unit :none :description "Named project authorization or storage-scope policy; absent policy is not success"))
   :message "Default custom-variable storage writes beyond drawing-only policy" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-SETVAR" "AutoLISP Spec 0.14.87 / Function Entry: ACET-VAR-SETVAR")
   :tests (
    (:id "ALV-IO-048-POS" :kind :positive :status :scenario :fixture "NIL saveMode used under dictionary-only policy; documented default writes dictionary and registry" :expect :finding)
    (:id "ALV-IO-048-NEG" :kind :negative :status :scenario :fixture "Specify mode 1 for dictionary-only storage" :expect :no-finding)
    (:id "ALV-IO-048-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-202" :revision 1 :category :cad :volume :cad
   :title "Viewport result tuple tested as truthy even when ID unavailable"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :def-use :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Viewport result tuple tested as truthy even when ID unavailable" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-VIEWPORT-NEXT-PICKABLE")
   :tests (
    (:id "ALV-CAD-202-POS" :kind :positive :status :scenario :fixture "Documented no-pickable result (NIL message) tested in IF as success" :expect :finding)
    (:id "ALV-CAD-202-NEG" :kind :negative :status :scenario :fixture "Test first element for valid viewport ID and handle message" :expect :no-finding)
    (:id "ALV-CAD-202-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-037" :revision 1 :category :geo :volume :cad
   :title "Negative maximum sweep interpreted as clockwise bounded raster"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Negative maximum sweep interpreted as clockwise bounded raster" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET::ARC-POINT-LIST")
   :tests (
    (:id "ALV-GEO-037-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS maxangle below zero produces whole turn; caller expects limited negative sweep" :expect :finding)
    (:id "ALV-GEO-037-NEG" :kind :negative :status :scenario :fixture "Use verified positive bound and explicit orientation" :expect :no-finding)
    (:id "ALV-GEO-037-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-049" :revision 1 :category :io :volume :cad
   :title "File metadata timestamp consumed as calendar component list instead of epoch seconds"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "File metadata timestamp consumed as calendar component list instead of epoch seconds" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: DOS_FILEEX")
   :tests (
    (:id "ALV-IO-049-POS" :kind :positive :status :scenario :fixture "BricsCAD V26 macOS DOS_FILEEX numeric timestamp passed to component-list formatter" :expect :finding)
    (:id "ALV-IO-049-NEG" :kind :negative :status :scenario :fixture "Convert from verified seconds-since-1970 representation explicitly" :expect :no-finding)
    (:id "ALV-IO-049-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-050" :revision 1 :category :io :volume :cad
   :title "Multi-file dialog result iterated as full paths including folder header"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Multi-file dialog result iterated as full paths including folder header" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: DOS_GETFILEM")
   :tests (
    (:id "ALV-IO-050-POS" :kind :positive :status :scenario :fixture "DOS_GETFILEM result (\"/p/\" \"a.dwg\" \"b.dwg\") passed directly to file loader for all entries" :expect :finding)
    (:id "ALV-IO-050-NEG" :kind :negative :status :scenario :fixture "Use first entry as directory and combine with remaining filenames, guard cancellation" :expect :no-finding)
    (:id "ALV-IO-050-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-051" :revision 1 :category :io :volume :cad
   :title "OS command string return mistaken for process exit status"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :file-contracts :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "OS command string return mistaken for process exit status" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: DOS_COMMAND")
   :tests (
    (:id "ALV-IO-051-POS" :kind :positive :status :scenario :fixture "DOS_COMMAND returns executed string or NIL; caller compares it to numeric exit code or claims successful external operation" :expect :finding)
    (:id "ALV-IO-051-NEG" :kind :negative :status :scenario :fixture "Use verified process-status mechanism and independently verify required effects" :expect :no-finding)
    (:id "ALV-IO-051-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-203" :revision 1 :category :cad :volume :cad
   :title "Multi-store custom-variable query assumed to reconcile all storage values"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Multi-store custom-variable query assumed to reconcile all storage values" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-VAR-GETVAR")
   :tests (
    (:id "ALV-CAD-203-POS" :kind :positive :status :scenario :fixture "saveMode 3 with distinct dictionary and registry values; code expects both or equality check though first successful retrieval short-circuits" :expect :finding)
    (:id "ALV-CAD-203-NEG" :kind :negative :status :scenario :fixture "Read each storage explicitly and reconcile conflicts" :expect :no-finding)
    (:id "ALV-CAD-203-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-204" :revision 1 :category :cad :volume :cad
   :title "Table name filter treated as inclusion rather than exclusion"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Table name filter treated as inclusion rather than exclusion" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-TABLE-NAME-LIST")
   :tests (
    (:id "ALV-CAD-204-POS" :kind :positive :status :scenario :fixture "Known table flags require selecting anonymous blocks but (acet-table-name-list (list \"block\" 1)) excludes flagged anonymous entries" :expect :finding)
    (:id "ALV-CAD-204-NEG" :kind :negative :status :scenario :fixture "Use verified inclusive filter or inspect group 70 flags directly" :expect :no-finding)
    (:id "ALV-CAD-204-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-205" :revision 1 :category :cad :volume :cad
   :title "NIL WMF import arguments inadvertently trigger interactive prompting"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :abstract-values :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "NIL WMF import arguments inadvertently trigger interactive prompting" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Function Entry: ACET-WMFIN")
   :tests (
    (:id "ALV-CAD-205-POS" :kind :positive :status :scenario :fixture "Batch import supplies NIL point or scale intending default; contract prompts for missing argument" :expect :finding)
    (:id "ALV-CAD-205-NEG" :kind :negative :status :scenario :fixture "Provide all required non-NIL values in noninteractive context" :expect :no-finding)
    (:id "ALV-CAD-205-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-206" :revision 1 :category :cad :volume :cad
   :title "Factory system-variable default assumed to be live drawing or user state"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Factory system-variable default assumed to be live drawing or user state" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: OSMODE" "AutoLISP Spec 0.14.87 / System Variable Entry: PICKADD" "AutoLISP Spec 0.14.87 / System Variable Entry: ANGBASE" "AutoLISP Spec 0.14.87 / System Variable Entry: ANGDIR")
   :tests (
    (:id "ALV-CAD-206-POS" :kind :positive :status :scenario :fixture "Source assumes OSMODE factory default and computes exact snap behavior without reading or setting OSMODE; target has known different current value" :expect :finding)
    (:id "ALV-CAD-206-NEG" :kind :negative :status :scenario :fixture "Read current value or set verified scoped value before relying on behavior" :expect :no-finding)
    (:id "ALV-CAD-206-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-207" :revision 1 :category :cad :volume :cad
   :title "System-variable snapshot restored in a different state owner"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :def-use :lifetimes :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract :required-parameters-resolved :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ((:temporary-state-contract :type :contract-ref :default :required :unit :none :description "Named project obligation; absent policy is not success"))
   :message "System-variable snapshot restored in a different state owner" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: OSMODE" "AutoLISP Spec 0.14.87 / System Variable Entry: LUNITS" "AutoLISP Spec 0.14.87 / System Variable Entry: ANGBASE")
   :tests (
    (:id "ALV-CAD-207-POS" :kind :positive :status :scenario :fixture "Drawing-scoped LUNITS saved in drawing A, active drawing switches to B, then snapshot assigned to B; requirement is restore A" :expect :finding)
    (:id "ALV-CAD-207-NEG" :kind :negative :status :scenario :fixture "Bind snapshot to drawing identity and restore on original owning drawing" :expect :no-finding)
    (:id "ALV-CAD-207-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-052" :revision 1 :category :io :volume :cad
   :title "Case-insensitive resolution widens exact-path authorization"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :file-contracts :host-state :abstract-values :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract :required-parameters-resolved :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ((:exact-path-policy :type :contract-ref :default :required :unit :none :description "Named project obligation; absent policy is not success"))
   :message "Case-insensitive resolution widens exact-path authorization" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: CLAUTOLISPCASEINSENSITIVEPATHS")
   :tests (
    (:id "ALV-IO-052-POS" :kind :positive :status :scenario :fixture "Policy authorizes exact case-sensitive source identity, mode 1 can match differently cased path and caller relies only on exact string check" :expect :finding)
    (:id "ALV-IO-052-NEG" :kind :negative :status :scenario :fixture "Keep exact mode or revalidate canonical real file identity and authorized trust roots after resolution" :expect :no-finding)
    (:id "ALV-IO-052-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-053" :revision 1 :category :io :volume :cad
   :title "Case-folded file lookup assumes arbitrary selection from ambiguous matches"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :file-contracts :abstract-values :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Case-folded file lookup assumes arbitrary selection from ambiguous matches" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: CLAUTOLISPCASEINSENSITIVEPATHS")
   :tests (
    (:id "ALV-IO-053-POS" :kind :positive :status :scenario :fixture "Mode 1, no exact match, two distinct case-insensitive matches on case-sensitive host; caller expects one chosen and load proceeds" :expect :finding)
    (:id "ALV-IO-053-NEG" :kind :negative :status :scenario :fixture "Require exact spelling or disambiguate to unique match; handle documented ambiguity error" :expect :no-finding)
    (:id "ALV-IO-053-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-054" :revision 1 :category :io :volume :cad
   :title "Secondary support-path setting assumed to override primary search paths"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :file-contracts :load-graph :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Secondary support-path setting assumed to override primary search paths" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: CLAUTOLISPSUPPORTFILESEARCHPATH")
   :tests (
    (:id "ALV-IO-054-POS" :kind :positive :status :scenario :fixture "Both primary support path and CLAUTOLISPSUPPORTFILESEARCHPATH contain same relative file; caller expects secondary copy wins" :expect :finding)
    (:id "ALV-IO-054-NEG" :kind :negative :status :scenario :fixture "Account for primary precedence or use verified explicit source identity" :expect :no-finding)
    (:id "ALV-IO-054-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-IO-055" :revision 1 :category :io :volume :cad
   :title "Log directory string concatenated under invariant trailing separator assumption"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :file-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Log directory string concatenated under invariant trailing separator assumption" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: LOGFILEPATH")
   :tests (
    (:id "ALV-IO-055-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 keeps assigned directory spelling, BricsCAD measured appends separator; raw STRCAT LOGFILEPATH and filename assumes separator exists" :expect :finding)
    (:id "ALV-IO-055-NEG" :kind :negative :status :scenario :fixture "Use verified pathname join or explicitly normalize separator" :expect :no-finding)
    (:id "ALV-IO-055-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-208" :revision 1 :category :cad :volume :cad
   :title "Default drawing format assumed to override explicit output format"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :file-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Default drawing format assumed to override explicit output format" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SAVEFORMAT" "AutoLISP Spec 0.14.87 / System Variable Entry: CLAUTOLISPDEFAULTDRAWINGFORMAT")
   :tests (
    (:id "ALV-CAD-208-POS" :kind :positive :status :scenario :fixture "clautolisp target with recognized .dxf destination and saved DWG fallback; caller expects DWG container solely from fallback setting" :expect :finding)
    (:id "ALV-CAD-208-NEG" :kind :negative :status :scenario :fixture "Select correct extension or explicit writer format, account for existing drawing format precedence" :expect :no-finding)
    (:id "ALV-CAD-208-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-209" :revision 1 :category :cad :volume :cad
   :title "Unrecognized drawing format fallback assumed to error"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :file-contracts :abstract-values :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Unrecognized drawing format fallback assumed to error" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: CLAUTOLISPDEFAULTDRAWINGFORMAT")
   :tests (
    (:id "ALV-CAD-209-POS" :kind :positive :status :scenario :fixture "clautolisp unrecognized container token is treated as DXF; caller expects rejection or exact DWG output" :expect :finding)
    (:id "ALV-CAD-209-NEG" :kind :negative :status :scenario :fixture "Validate token against verified supported format grammar before writing" :expect :no-finding)
    (:id "ALV-CAD-209-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-210" :revision 1 :category :cad :volume :cad
   :title "GUI list sort limit mistaken for general string-sort limit"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "GUI list sort limit mistaken for general string-sort limit" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: MAXSORT")
   :tests (
    (:id "ALV-CAD-210-POS" :kind :positive :status :scenario :fixture "MAXSORT changed to force acad_strlsort to keep list unsorted or limit sorted entries; documented scope is GUI listings" :expect :finding)
    (:id "ALV-CAD-210-NEG" :kind :negative :status :scenario :fixture "Use explicit algorithmic sort/limit and set MAXSORT only for relevant GUI listings" :expect :no-finding)
    (:id "ALV-CAD-210-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-211" :revision 1 :category :cad :volume :cad
   :title "Stored TEXTJUSTIFY value mistaken for effective TEXT command setting"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :command-traces :def-use :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Stored TEXTJUSTIFY value mistaken for effective TEXT command setting" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: TEXTJUSTIFY")
   :tests (
    (:id "ALV-CAD-211-POS" :kind :positive :status :scenario :fixture "AutoCAD 2022 measured SETVAR stores arbitrary text but -TEXT does not follow it; caller relies on setting alone to control justification" :expect :finding)
    (:id "ALV-CAD-211-NEG" :kind :negative :status :scenario :fixture "Specify verified command option or create text using explicit entity properties" :expect :no-finding)
    (:id "ALV-CAD-211-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-038" :revision 1 :category :geo :volume :cad
   :title "Hatch and linetype measurement setting mistaken for insertion unit scale"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :geometry-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Hatch and linetype measurement setting mistaken for insertion unit scale" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: MEASUREMENT" "AutoLISP Spec 0.14.87 / System Variable Entry: INSUNITS")
   :tests (
    (:id "ALV-GEO-038-POS" :kind :positive :status :scenario :fixture "MEASUREMENT 1 known; code assumes drawing length is millimeters despite independent INSUNITS" :expect :finding)
    (:id "ALV-GEO-038-NEG" :kind :negative :status :scenario :fixture "Use verified insertion-unit and project quantity contracts, not MEASUREMENT" :expect :no-finding)
    (:id "ALV-GEO-038-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-039" :revision 1 :category :geo :volume :cad
   :title "Insertion fallback units assumed effective when INSUNITS is nonzero"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :geometry-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Insertion fallback units assumed effective when INSUNITS is nonzero" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: INSUNITS" "AutoLISP Spec 0.14.87 / System Variable Entry: INSUNITSDEFSOURCE" "AutoLISP Spec 0.14.87 / System Variable Entry: INSUNITSDEFTARGET")
   :tests (
    (:id "ALV-GEO-039-POS" :kind :positive :status :scenario :fixture "Set INSUNITSDEFTARGET intending to override known nonzero INSUNITS for next insertion" :expect :finding)
    (:id "ALV-GEO-039-NEG" :kind :negative :status :scenario :fixture "Use actual nonzero INSUNITS or explicit scale; apply fallback only when documented condition holds" :expect :no-finding)
    (:id "ALV-GEO-039-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-212" :revision 1 :category :cad :volume :cad
   :title "Internal QAFLAGS mutation violates approved production subset"
   :class :p :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :abstract-values :host-state :policy :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract :required-parameters-resolved :policy-selected) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("assurance") :waiver :policy
   :parameters ((:production-subset-policy :type :contract-ref :default :required :unit :none :description "Named project obligation; absent policy is not success"))
   :message "Internal QAFLAGS mutation violates approved production subset" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: QAFLAGS")
   :tests (
    (:id "ALV-CAD-212-POS" :kind :positive :status :scenario :fixture "Production policy excludes internal mutable QA flags; reachable SETVAR QAFLAGS" :expect :finding)
    (:id "ALV-CAD-212-NEG" :kind :negative :status :scenario :fixture "Use supported documented operation or explicit approved exception for isolated test environment" :expect :no-finding)
    (:id "ALV-CAD-212-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-020" :revision 1 :category :cmd :volume :cad
   :title "Recognized cador command is unimplemented but its modeled effect is required"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :availability :project-contracts :effects)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Recognized cador command is unimplemented but its modeled effect is required" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMCLASSIFY" "AutoLISP Spec 0.14.87 / Command Entry: DMEXTRUDE")
   :tests (
    (:id "ALV-CMD-020-POS" :kind :positive :status :scenario :fixture "Pinned cador target lists BIMCLASSIFY as not implemented; reachable (command \"_BIMCLASSIFY\" ...) must classify an entity; console notice and log are not execution" :expect :finding)
    (:id "ALV-CMD-020-NEG" :kind :negative :status :scenario :fixture "Verified native BricsCAD target implementing BIMCLASSIFY, or cador probe explicitly requiring logging only" :expect :no-finding)
    (:id "ALV-CMD-020-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-021" :revision 1 :category :cmd :volume :cad
   :title "Cador model-only no-op relied on for a required effect"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :availability :project-contracts :effects)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Cador model-only no-op relied on for a required effect" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -PDFIMPORT" "AutoLISP Spec 0.14.87 / Command Entry: ARRAYCLASSIC")
   :tests (
    (:id "ALV-CMD-021-POS" :kind :positive :status :scenario :fixture "Pinned cador target lists -PDFIMPORT as recognized model-only no-op; subsequent code requires imported geometry" :expect :finding)
    (:id "ALV-CMD-021-NEG" :kind :negative :status :scenario :fixture "On a verified target that imports geometry, or explicit permitted no-effect test" :expect :no-finding)
    (:id "ALV-CMD-021-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-022" :revision 1 :category :cmd :volume :cad
   :title "GUI INSERT invocation assumes console prompt sequence on another host"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "GUI INSERT invocation assumes console prompt sequence on another host" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: INSERT" "AutoLISP Spec 0.14.87 / Command Entry: -INSERT")
   :tests (
    (:id "ALV-CMD-022-POS" :kind :positive :status :scenario :fixture "Scripted _INSERT with positional tokens targets AutoCAD 2026 GUI with Blocks palette; required terminal command-line trace instead matches -INSERT" :expect :finding)
    (:id "ALV-CMD-022-NEG" :kind :negative :status :scenario :fixture "Verified console target matching the supplied INSERT trace or verified -INSERT trace on GUI" :expect :no-finding)
    (:id "ALV-CMD-022-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-023" :revision 1 :category :cmd :volume :cad
   :title "Text height token supplied when selected text style fixes the height"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Text height token supplied when selected text style fixes the height" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: TEXT" "AutoLISP Spec 0.14.87 / Command Entry: -TEXT")
   :tests (
    (:id "ALV-CMD-023-POS" :kind :positive :status :scenario :fixture "Verified fixed-height style and TEXT trace skipping height; (command \"_TEXT\" pt height angle value) treats height as next token" :expect :finding)
    (:id "ALV-CMD-023-NEG" :kind :negative :status :scenario :fixture "Verified variable-height style with height prompt, or omit height where prompt is skipped" :expect :no-finding)
    (:id "ALV-CMD-023-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-024" :revision 1 :category :cmd :volume :cad
   :title "QSAVE treated as noninteractive on unnamed or read-only drawing"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "QSAVE treated as noninteractive on unnamed or read-only drawing" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: QSAVE")
   :tests (
    (:id "ALV-CMD-024-POS" :kind :positive :status :scenario :fixture "Proof drawing unnamed and Save As prompt required; (command \"_QSAVE\") under noninteractive contract" :expect :finding)
    (:id "ALV-CMD-024-NEG" :kind :negative :status :scenario :fixture "Named writable drawing under verified prompt-free QSAVE contract" :expect :no-finding)
    (:id "ALV-CMD-024-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-025" :revision 1 :category :cmd :volume :cad
   :title "SAVE assumed to switch current drawing identity on AutoCAD full edition"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :def-use :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "SAVE assumed to switch current drawing identity on AutoCAD full edition" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SAVE" "AutoLISP Spec 0.14.87 / Command Entry: SAVEAS")
   :tests (
    (:id "ALV-CMD-025-POS" :kind :positive :status :scenario :fixture "Verified full AutoCAD SAVE under new name; following logic treats DWGNAME as new name without reopening or SAVEAS" :expect :finding)
    (:id "ALV-CMD-025-NEG" :kind :negative :status :scenario :fixture "Verified SAVEAS then use current drawing identity; distinguish AutoCAD LT separately" :expect :no-finding)
    (:id "ALV-CMD-025-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-026" :revision 1 :category :cmd :volume :cad
   :title "Block editor required while BLOCKEDITLOCK prohibits entry"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :sysvar-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Block editor required while BLOCKEDITLOCK prohibits entry" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BEDIT" "AutoLISP Spec 0.14.87 / Command Entry: -BEDIT" "AutoLISP Spec 0.14.87 / System Variable Entry: BLOCKEDITLOCK")
   :tests (
    (:id "ALV-CMD-026-POS" :kind :positive :status :scenario :fixture "BLOCKEDITLOCK proven 1 and (command \"_BEDIT\" ...) expected to open editor" :expect :finding)
    (:id "ALV-CMD-026-NEG" :kind :negative :status :scenario :fixture "Verified unlocked state then invoke matching editor trace" :expect :no-finding)
    (:id "ALV-CMD-026-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-027" :revision 1 :category :cmd :volume :cad
   :title "COPY sequence assumes single placement while repeat mode remains active"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :sysvar-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "COPY sequence assumes single placement while repeat mode remains active" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: COPY" "AutoLISP Spec 0.14.87 / System Variable Entry: COPYMODE")
   :tests (
    (:id "ALV-CMD-027-POS" :kind :positive :status :scenario :fixture "Verified COPYMODE causes multiple placements, command tokens end immediately after first destination under required terminal-state contract" :expect :finding)
    (:id "ALV-CMD-027-NEG" :kind :negative :status :scenario :fixture "Verified Single mode or terminate repeated COPY with correct final token" :expect :no-finding)
    (:id "ALV-CMD-027-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-028" :revision 1 :category :cmd :volume :cad
   :title "BIMCLASSIFY empty selection expands scope beyond authorized entities"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :project-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BIMCLASSIFY empty selection expands scope beyond authorized entities" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMCLASSIFY")
   :tests (
    (:id "ALV-CMD-028-POS" :kind :positive :status :scenario :fixture "Verified native BIMCLASSIFY prompt accepts Enter for entire drawing; command emits empty selection under subset-only contract" :expect :finding)
    (:id "ALV-CMD-028-NEG" :kind :negative :status :scenario :fixture "Explicit nonempty permitted entity set or approved entire-drawing intent" :expect :no-finding)
    (:id "ALV-CMD-028-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-029" :revision 1 :category :cmd :volume :cad
   :title "Legacy array creation assumed to produce associative array"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Legacy array creation assumed to produce associative array" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: ARRAYCLASSIC" "AutoLISP Spec 0.14.87 / Command Entry: ARRAY" "AutoLISP Spec 0.14.87 / System Variable Entry: ARRAYASSOCIATIVITY")
   :tests (
    (:id "ALV-CMD-029-POS" :kind :positive :status :scenario :fixture "Verified native ARRAYCLASSIC creates non-associative copies; later code requires associative array editing" :expect :finding)
    (:id "ALV-CMD-029-NEG" :kind :negative :status :scenario :fixture "Use verified associative ARRAY mode, or independent-copy intent" :expect :no-finding)
    (:id "ALV-CMD-029-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-030" :revision 1 :category :cmd :volume :cad
   :title "LINE chain assumed to be a single polyline entity"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "LINE chain assumed to be a single polyline entity" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: LINE" "AutoLISP Spec 0.14.87 / Command Entry: PLINE")
   :tests (
    (:id "ALV-CMD-030-POS" :kind :positive :status :scenario :fixture "Three-point LINE trace produces separate line objects; consumer expects one polyline encompassing entire chain" :expect :finding)
    (:id "ALV-CMD-030-NEG" :kind :negative :status :scenario :fixture "Use verified PLINE trace or collect each LINE segment independently" :expect :no-finding)
    (:id "ALV-CMD-030-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-213" :revision 1 :category :cad :volume :cad
   :title "Block-record edit assumes synchronized attribute text values on BricsCAD"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Block-record edit assumes synchronized attribute text values on BricsCAD" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: ATTFULLUPDATE")
   :tests (
    (:id "ALV-CAD-213-POS" :kind :positive :status :scenario :fixture "ATTFULLUPDATE on; program assumes existing attribute text changes to new definition default on edit although synchronization excludes text" :expect :finding)
    (:id "ALV-CAD-213-NEG" :kind :negative :status :scenario :fixture "Update attribute text explicitly or rely only on synchronized positions under verified target" :expect :no-finding)
    (:id "ALV-CAD-213-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-040" :revision 1 :category :geo :volume :cad
   :title "Insertion base point consumed as WCS despite current-space UCS coordinates"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Insertion base point consumed as WCS despite current-space UCS coordinates" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: INSBASE")
   :tests (
    (:id "ALV-GEO-040-POS" :kind :positive :status :scenario :fixture "Non-world UCS with verified INSBASE contract; (getvar \"INSBASE\") passed directly to WCS-only consumer" :expect :finding)
    (:id "ALV-GEO-040-NEG" :kind :negative :status :scenario :fixture "Transform from actual UCS to WCS before consumer or proven coincident frames" :expect :no-finding)
    (:id "ALV-GEO-040-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-041" :revision 1 :category :geo :volume :cad
   :title "Object snap result assumed to preserve source Z despite projection mode"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Object snap result assumed to preserve source Z despite projection mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: OSNAPZ")
   :tests (
    (:id "ALV-GEO-041-POS" :kind :positive :status :scenario :fixture "Known OSNAPZ projects onto current elevation; downstream uses snap Z as entity elevation" :expect :finding)
    (:id "ALV-GEO-041-NEG" :kind :negative :status :scenario :fixture "Proven projection off or explicitly derive source geometry Z" :expect :no-finding)
    (:id "ALV-GEO-041-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-214" :revision 1 :category :cad :volume :cad
   :title "BricsCAD insertion scaling assumed determined by INSUNITS alone"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "BricsCAD insertion scaling assumed determined by INSUNITS alone" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: INSUNITSSCALING" "AutoLISP Spec 0.14.87 / System Variable Entry: INSUNITS")
   :tests (
    (:id "ALV-CAD-214-POS" :kind :positive :status :scenario :fixture "Known BricsCAD insertion scaling option changes INSUNITS application during import and code assumes fixed conversion despite conflicting option" :expect :finding)
    (:id "ALV-CAD-214-NEG" :kind :negative :status :scenario :fixture "Establish both variables and import operation contract before relying on scale" :expect :no-finding)
    (:id "ALV-CAD-214-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-215" :revision 1 :category :cad :volume :cad
   :title "PDF import sub-clipping flag assumed effective with master clipping disabled"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :command-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "PDF import sub-clipping flag assumed effective with master clipping disabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: PDFIMPORTUSECLIPPING" "AutoLISP Spec 0.14.87 / System Variable Entry: PDFIMPORTUSEIMAGECLIPPING" "AutoLISP Spec 0.14.87 / System Variable Entry: PDFIMPORTUSEPAGEBORDERCLIPPING" "AutoLISP Spec 0.14.87 / Command Entry: PDFIMPORT")
   :tests (
    (:id "ALV-CAD-215-POS" :kind :positive :status :scenario :fixture "BricsCAD PDFIMPORTUSECLIPPING proven 0; PDFIMPORTUSEIMAGECLIPPING set 1 then import relies on clipped image" :expect :finding)
    (:id "ALV-CAD-215-NEG" :kind :negative :status :scenario :fixture "Prove master clipping enabled as well, or import with no clipping obligation" :expect :no-finding)
    (:id "ALV-CAD-215-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-042" :revision 1 :category :geo :volume :cad
   :title "BIM object snapping assumed determined solely by ordinary OSMODE"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "BIM object snapping assumed determined solely by ordinary OSMODE" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: BIMOSMODE" "AutoLISP Spec 0.14.87 / System Variable Entry: OSMODE")
   :tests (
    (:id "ALV-GEO-042-POS" :kind :positive :status :scenario :fixture "BricsCAD BIM entity snap with BIMOSMODE overriding OSMODE; code assumes OSMODE alone determines snapped point" :expect :finding)
    (:id "ALV-GEO-042-NEG" :kind :negative :status :scenario :fixture "Establish BIMOSMODE and entity category or use exact explicitly unsnapped point" :expect :no-finding)
    (:id "ALV-GEO-042-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-216" :revision 1 :category :cad :volume :cad
   :title "Negative BLOCKIFYTOLERANCE assumed to select literal negative tolerance"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Negative BLOCKIFYTOLERANCE assumed to select literal negative tolerance" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: BLOCKIFYTOLERANCE")
   :tests (
    (:id "ALV-CAD-216-POS" :kind :positive :status :scenario :fixture "BricsCAD (setvar \"BLOCKIFYTOLERANCE\" -1.0) followed by reasoning that equality threshold is negative; contract chooses automatic optimal tolerance" :expect :finding)
    (:id "ALV-CAD-216-NEG" :kind :negative :status :scenario :fixture "Set confirmed nonnegative explicit tolerance or accept host-calibrated tolerance" :expect :no-finding)
    (:id "ALV-CAD-216-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-031" :revision 1 :category :cmd :volume :cad
   :title "Native BricsCAD plot requires physical printer on PDF-only platform"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :availability :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Native BricsCAD plot requires physical printer on PDF-only platform" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: PLOT")
   :tests (
    (:id "ALV-CMD-031-POS" :kind :positive :status :scenario :fixture "BricsCAD macOS/Linux target with PDF-only plot capability verified and PLOT required to print directly to physical device" :expect :finding)
    (:id "ALV-CMD-031-NEG" :kind :negative :status :scenario :fixture "PDF output accepted by policy or verified physical-device-capable target" :expect :no-finding)
    (:id "ALV-CMD-031-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-217" :revision 1 :category :cad :volume :cad
   :title "Obsolete DIMASO assignment relied on to establish dimension associativity"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Obsolete DIMASO assignment relied on to establish dimension associativity" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DIMASO" "AutoLISP Spec 0.14.87 / System Variable Entry: DIMASSOC")
   :tests (
    (:id "ALV-CAD-217-POS" :kind :positive :status :scenario :fixture "Verified target where DIMASO is compatibility-only; (setvar \"DIMASO\" 1) then create dimension requiring associative link" :expect :finding)
    (:id "ALV-CAD-217-NEG" :kind :negative :status :scenario :fixture "Set verified DIMASSOC mode instead and establish required associativity" :expect :no-finding)
    (:id "ALV-CAD-217-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-218" :revision 1 :category :cad :volume :cad
   :title "Individual arrowhead block relied on with separate-arrowhead mode disabled"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Individual arrowhead block relied on with separate-arrowhead mode disabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DIMBLK1" "AutoLISP Spec 0.14.87 / System Variable Entry: DIMBLK2" "AutoLISP Spec 0.14.87 / System Variable Entry: DIMSAH")
   :tests (
    (:id "ALV-CAD-218-POS" :kind :positive :status :scenario :fixture "DIMSAH proven off; (setvar \"DIMBLK1\" \"arrow-a\") then dimension required to use first arrow independently" :expect :finding)
    (:id "ALV-CAD-218-NEG" :kind :negative :status :scenario :fixture "Verified DIMSAH enabled and valid arrowhead block, or no independent-arrow requirement" :expect :no-finding)
    (:id "ALV-CAD-218-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-219" :revision 1 :category :cad :volume :cad
   :title "Fraction-display setting relied on with incompatible dimension unit format"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Fraction-display setting relied on with incompatible dimension unit format" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DIMFRAC" "AutoLISP Spec 0.14.87 / System Variable Entry: DIMLUNIT")
   :tests (
    (:id "ALV-CAD-219-POS" :kind :positive :status :scenario :fixture "DIMLUNIT proven decimal; (setvar \"DIMFRAC\" 1) then rely on fractional format" :expect :finding)
    (:id "ALV-CAD-219-NEG" :kind :negative :status :scenario :fixture "Verified architectural or fractional DIMLUNIT with matching display contract" :expect :no-finding)
    (:id "ALV-CAD-219-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-220" :revision 1 :category :cad :volume :cad
   :title "Fixed extension-line length relied on with fixed-length mode disabled"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Fixed extension-line length relied on with fixed-length mode disabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DIMFXL" "AutoLISP Spec 0.14.87 / System Variable Entry: DIMFXLON")
   :tests (
    (:id "ALV-CAD-220-POS" :kind :positive :status :scenario :fixture "DIMFXLON proven off; (setvar \"DIMFXL\" 5.0) then expect exact fixed length" :expect :finding)
    (:id "ALV-CAD-220-NEG" :kind :negative :status :scenario :fixture "Verified DIMFXLON enabled before dimension creation" :expect :no-finding)
    (:id "ALV-CAD-220-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-221" :revision 1 :category :cad :volume :cad
   :title "Dimension text height assumed to override fixed-height text style"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dimension text height assumed to override fixed-height text style" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DIMTXT" "AutoLISP Spec 0.14.87 / System Variable Entry: DIMTXSTY")
   :tests (
    (:id "ALV-CAD-221-POS" :kind :positive :status :scenario :fixture "Proof selected dimension text style fixed at 2.5; (setvar \"DIMTXT\" 5.0) and rely on height 5.0" :expect :finding)
    (:id "ALV-CAD-221-NEG" :kind :negative :status :scenario :fixture "Variable-height style or adjust fixed-height style explicitly and verify result" :expect :no-finding)
    (:id "ALV-CAD-221-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-222" :revision 1 :category :cad :volume :cad
   :title "Tolerance values relied on while tolerance and limit display are disabled"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Tolerance values relied on while tolerance and limit display are disabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DIMTP" "AutoLISP Spec 0.14.87 / System Variable Entry: DIMTM" "AutoLISP Spec 0.14.87 / System Variable Entry: DIMTOL" "AutoLISP Spec 0.14.87 / System Variable Entry: DIMLIM")
   :tests (
    (:id "ALV-CAD-222-POS" :kind :positive :status :scenario :fixture "Both DIMTOL and DIMLIM proven inactive; set DIMTP and DIMTM then require visible limit/tolerance text" :expect :finding)
    (:id "ALV-CAD-222-NEG" :kind :negative :status :scenario :fixture "Verified active appropriate tolerance or limit mode before creating dimension" :expect :no-finding)
    (:id "ALV-CAD-222-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-223" :revision 1 :category :cad :volume :cad
   :title "Multi-character dimension decimal separator violates single-character contract"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Multi-character dimension decimal separator violates single-character contract" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DIMDSEP")
   :tests (
    (:id "ALV-CAD-223-POS" :kind :positive :status :scenario :fixture "Verified decimal separator contract; (setvar \"DIMDSEP\" \"::\")" :expect :finding)
    (:id "ALV-CAD-223-NEG" :kind :negative :status :scenario :fixture "Same target (setvar \"DIMDSEP\" \".\") satisfies character count" :expect :no-finding)
    (:id "ALV-CAD-223-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-043" :revision 1 :category :geo :volume :cad
   :title "Dimension annotation value consumed as exact geometric distance despite active formatting transform"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dimension annotation value consumed as exact geometric distance despite active formatting transform" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DIMLFAC" "AutoLISP Spec 0.14.87 / System Variable Entry: DIMSCALE" "AutoLISP Spec 0.14.87 / System Variable Entry: DIMRND")
   :tests (
    (:id "ALV-GEO-043-POS" :kind :positive :status :scenario :fixture "Active DIMLFAC or DIMRND proven to change a specific displayed measurement from geometric distance; program reuses formatted numeric dimension as actual geometric distance" :expect :finding)
    (:id "ALV-GEO-043-NEG" :kind :negative :status :scenario :fixture "Measure geometry directly or prove displayed numeric transform preserves required value; DIMSCALE concerns annotation size" :expect :no-finding)
    (:id "ALV-GEO-043-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-032" :revision 1 :category :cmd :volume :cad
   :title "Continued dimension assumes current style and layer despite inherited start dimension"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Continued dimension assumes current style and layer despite inherited start dimension" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DIMCONTINUE" "AutoLISP Spec 0.14.87 / Command Entry: DIMBASELINE" "AutoLISP Spec 0.14.87 / System Variable Entry: DIMCONTINUEMODE")
   :tests (
    (:id "ALV-CMD-032-POS" :kind :positive :status :scenario :fixture "Verified DIMCONTINUEMODE selects inherited style/layer, prior dimension differs; continue command then rely on current style/layer" :expect :finding)
    (:id "ALV-CMD-032-NEG" :kind :negative :status :scenario :fixture "Explicit verified style/layer mode or start dimension shares required settings" :expect :no-finding)
    (:id "ALV-CMD-032-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-033" :revision 1 :category :cmd :volume :cad
   :title "Non-associative center mark assumed to follow source geometry"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Non-associative center mark assumed to follow source geometry" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DIMCENTER" "AutoLISP Spec 0.14.87 / Command Entry: CENTERMARK")
   :tests (
    (:id "ALV-CMD-033-POS" :kind :positive :status :scenario :fixture "Verified DIMCENTER creates non-associative mark; modify source circle then rely on automatic mark update" :expect :finding)
    (:id "ALV-CMD-033-NEG" :kind :negative :status :scenario :fixture "Use verified associative CENTERMARK or explicitly regenerate mark" :expect :no-finding)
    (:id "ALV-CMD-033-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-034" :revision 1 :category :cmd :volume :cad
   :title "Disassociation assumed applied to filtered-out dimensions"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :object-contracts :selection-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Disassociation assumed applied to filtered-out dimensions" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DIMDISASSOCIATE")
   :tests (
    (:id "ALV-CMD-034-POS" :kind :positive :status :scenario :fixture "Selection contains locked-layer associative dimension; command contract excludes it, later logic assumes all selection disassociated" :expect :finding)
    (:id "ALV-CMD-034-NEG" :kind :negative :status :scenario :fixture "Filter and prove dimensions eligible or verify each resulting association state" :expect :no-finding)
    (:id "ALV-CMD-034-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-035" :revision 1 :category :cmd :volume :cad
   :title "Text override reset mistaken for geometry reassociation"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Text override reset mistaken for geometry reassociation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DIMREASSOC" "AutoLISP Spec 0.14.87 / Command Entry: DIMREASSOCIATE")
   :tests (
    (:id "ALV-CMD-035-POS" :kind :positive :status :scenario :fixture "Verified DIMREASSOC restores original text value; program relies on geometric association to source entity" :expect :finding)
    (:id "ALV-CMD-035-NEG" :kind :negative :status :scenario :fixture "Use verified DIMREASSOCIATE and provide association points then verify link" :expect :no-finding)
    (:id "ALV-CMD-035-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-GEO-044" :revision 1 :category :geo :volume :cad
   :title "Ordinate dimension interpreted as coordinate relative to world origin"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :geometry-contracts :host-state :command-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Ordinate dimension interpreted as coordinate relative to world origin" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DIMORDINATE")
   :tests (
    (:id "ALV-GEO-044-POS" :kind :positive :status :scenario :fixture "Known translated UCS; DIMORDINATE X datum value reused as WCS X coordinate" :expect :finding)
    (:id "ALV-GEO-044-NEG" :kind :negative :status :scenario :fixture "Convert from verified UCS datum to WCS or prove frames coincide" :expect :no-finding)
    (:id "ALV-GEO-044-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-224" :revision 1 :category :cad :volume :cad
   :title "Successful gap-tolerant hatch treated as proof of exactly closed boundary"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Successful gap-tolerant hatch treated as proof of exactly closed boundary" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: HPGAPTOL" "AutoLISP Spec 0.14.87 / Command Entry: HATCH" "AutoLISP Spec 0.14.87 / Command Entry: -HATCH")
   :tests (
    (:id "ALV-CAD-224-POS" :kind :positive :status :scenario :fixture "Verified HPGAPTOL positive accommodates known gap; successful HATCH used as topological closure proof" :expect :finding)
    (:id "ALV-CAD-224-NEG" :kind :negative :status :scenario :fixture "Independently verify exact closure or accept tolerance-based closure by explicit contract" :expect :no-finding)
    (:id "ALV-CAD-224-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-225" :revision 1 :category :cad :volume :cad
   :title "Hatch boundary entity assumed created despite retention setting"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Hatch boundary entity assumed created despite retention setting" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: HPBOUNDRETAIN" "AutoLISP Spec 0.14.87 / System Variable Entry: HPBOUND" "AutoLISP Spec 0.14.87 / Command Entry: HATCH")
   :tests (
    (:id "ALV-CAD-225-POS" :kind :positive :status :scenario :fixture "Host trace establishes no boundary retention; code uses ENTLAST as separate newly created boundary" :expect :finding)
    (:id "ALV-CAD-225-NEG" :kind :negative :status :scenario :fixture "Explicit verified boundary creation or verify retained boundary identity and type" :expect :no-finding)
    (:id "ALV-CAD-225-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-226" :revision 1 :category :cad :volume :cad
   :title "Multiple hatch boundaries assumed to produce one hatch despite separate-object setting"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Multiple hatch boundaries assumed to produce one hatch despite separate-object setting" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: HPSEPARATE" "AutoLISP Spec 0.14.87 / Command Entry: HATCH" "AutoLISP Spec 0.14.87 / Command Entry: -HATCH")
   :tests (
    (:id "ALV-CAD-226-POS" :kind :positive :status :scenario :fixture "Verified HPSEPARATE creates separate hatches for disjoint boundaries; code processes only last entity as entire hatch result" :expect :finding)
    (:id "ALV-CAD-226-NEG" :kind :negative :status :scenario :fixture "Prove combined-hatch mode or enumerate created objects" :expect :no-finding)
    (:id "ALV-CAD-226-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-227" :revision 1 :category :cad :volume :cad
   :title "BricsCAD hatch renderability assumed despite contour point limit"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BricsCAD hatch renderability assumed despite contour point limit" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: HPMAXCONTOURPOINTS" "AutoLISP Spec 0.14.87 / Command Entry: HATCH")
   :tests (
    (:id "ALV-CAD-227-POS" :kind :positive :status :scenario :fixture "Verified native BricsCAD limit 1000 and proven contour 1001 points; visible hatch required" :expect :finding)
    (:id "ALV-CAD-227-NEG" :kind :negative :status :scenario :fixture "Contour within verified limit or limit zero disables check" :expect :no-finding)
    (:id "ALV-CAD-227-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-036" :revision 1 :category :cmd :volume :cad
   :title "REGENAUTO relied on for automatic regeneration on obsolete no-effect target"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :availability :sysvar-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "REGENAUTO relied on for automatic regeneration on obsolete no-effect target" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: REGENAUTO" "AutoLISP Spec 0.14.87 / System Variable Entry: REGENMODE")
   :tests (
    (:id "ALV-CMD-036-POS" :kind :positive :status :scenario :fixture "Verified AutoCAD target where REGENAUTO obsolete and no longer functional; code requires toggled automatic regeneration" :expect :finding)
    (:id "ALV-CMD-036-NEG" :kind :negative :status :scenario :fixture "Verified BricsCAD target supporting toggle or explicit supported regeneration strategy" :expect :no-finding)
    (:id "ALV-CMD-036-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-037" :revision 1 :category :cmd :volume :cad
   :title "Current-viewport regeneration mistaken for all-viewport regeneration"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Current-viewport regeneration mistaken for all-viewport regeneration" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: REGEN" "AutoLISP Spec 0.14.87 / Command Entry: REGENALL")
   :tests (
    (:id "ALV-CMD-037-POS" :kind :positive :status :scenario :fixture "Multiple viewports and required regeneration of all; (command \"_REGEN\") only regenerates active viewport" :expect :finding)
    (:id "ALV-CMD-037-NEG" :kind :negative :status :scenario :fixture "Verified (command \"_REGENALL\") or required scope is current viewport" :expect :no-finding)
    (:id "ALV-CMD-037-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-038" :revision 1 :category :cmd :volume :cad
   :title "Filled SOLID display required despite disabled FILLMODE"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Filled SOLID display required despite disabled FILLMODE" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SOLID" "AutoLISP Spec 0.14.87 / System Variable Entry: FILLMODE")
   :tests (
    (:id "ALV-CMD-038-POS" :kind :positive :status :scenario :fixture "FILLMODE proven off and SOLID geometry created, subsequent presentation contract requires visible fill" :expect :finding)
    (:id "ALV-CMD-038-NEG" :kind :negative :status :scenario :fixture "Enable verified FILLMODE and orthogonal view or only require geometry" :expect :no-finding)
    (:id "ALV-CMD-038-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-039" :revision 1 :category :cmd :volume :cad
   :title "TEXTFIT applied to multiline text despite single-line contract"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "TEXTFIT applied to multiline text despite single-line contract" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: TEXTFIT")
   :tests (
    (:id "ALV-CMD-039-POS" :kind :positive :status :scenario :fixture "Verified MTEXT selected for TEXTFIT with required fit result" :expect :finding)
    (:id "ALV-CMD-039-NEG" :kind :negative :status :scenario :fixture "Use supported single-line TEXT or verified multiline fitting API" :expect :no-finding)
    (:id "ALV-CMD-039-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-040" :revision 1 :category :cmd :volume :cad
   :title "Nested annotation assumed independently reorderable by TEXTTOFRONT"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Nested annotation assumed independently reorderable by TEXTTOFRONT" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: TEXTTOFRONT")
   :tests (
    (:id "ALV-CMD-040-POS" :kind :positive :status :scenario :fixture "Required front ordering of text inside block versus external entities; command cannot reorder nested text independently of container" :expect :finding)
    (:id "ALV-CMD-040-NEG" :kind :negative :status :scenario :fixture "Reorder appropriate container or use supported block-edit strategy" :expect :no-finding)
    (:id "ALV-CMD-040-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-228" :revision 1 :category :cad :volume :cad
   :title "Literal text case assumed preserved despite TEXTALLCAPS"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Literal text case assumed preserved despite TEXTALLCAPS" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: TEXTALLCAPS" "AutoLISP Spec 0.14.87 / Command Entry: TEXT" "AutoLISP Spec 0.14.87 / Command Entry: MTEXT")
   :tests (
    (:id "ALV-CAD-228-POS" :kind :positive :status :scenario :fixture "Verified AutoCAD TEXTALLCAPS on; command creates mixed-case text required to preserve case" :expect :finding)
    (:id "ALV-CAD-228-NEG" :kind :negative :status :scenario :fixture "Prove case-preserving setting or use verified API preserving content" :expect :no-finding)
    (:id "ALV-CAD-228-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-229" :revision 1 :category :cad :volume :cad
   :title "Expression-shaped literal text unintentionally evaluated by command text mode"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :command-traces :code-values :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Expression-shaped literal text unintentionally evaluated by command text mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: TEXTEVAL" "AutoLISP Spec 0.14.87 / Command Entry: TEXT")
   :tests (
    (:id "ALV-CAD-229-POS" :kind :positive :status :scenario :fixture "Verified target text interpretation with TEXTEVAL 1; pass string \"(* pi 2)\" intending literal annotation" :expect :finding)
    (:id "ALV-CAD-229-NEG" :kind :negative :status :scenario :fixture "Prove TEXTEVAL 0 for actual text prompt or use verified literal text API; restore temporary setting" :expect :no-finding)
    (:id "ALV-CAD-229-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-041" :revision 1 :category :cmd :volume :cad
   :title "Generated hatch boundary assumed associative"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Generated hatch boundary assumed associative" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: HATCHGENERATEBOUNDARY")
   :tests (
    (:id "ALV-CMD-041-POS" :kind :positive :status :scenario :fixture "Verified HATCHGENERATEBOUNDARY produces non-associative polyline; later edit hatch and rely on boundary updating" :expect :finding)
    (:id "ALV-CMD-041-NEG" :kind :negative :status :scenario :fixture "Recompute boundary explicitly or use verified associative operation" :expect :no-finding)
    (:id "ALV-CMD-041-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-042" :revision 1 :category :cmd :volume :cad
   :title "Drawing-wide hatch reorder exceeds authorized subset"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :project-contracts :selection-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Drawing-wide hatch reorder exceeds authorized subset" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: HATCHTOBACK")
   :tests (
    (:id "ALV-CMD-042-POS" :kind :positive :status :scenario :fixture "HATCHTOBACK implicitly selects drawing-wide hatches; project authorizes only selected hatch subset and others proven present" :expect :finding)
    (:id "ALV-CMD-042-NEG" :kind :negative :status :scenario :fixture "Use verified subset draw-order operation or explicit drawing-wide authorization" :expect :no-finding)
    (:id "ALV-CMD-042-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-043" :revision 1 :category :cmd :volume :cad
   :title "Reset of annotation representations loses required independent positions"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Reset of annotation representations loses required independent positions" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: ANNORESET")
   :tests (
    (:id "ALV-CMD-043-POS" :kind :positive :status :scenario :fixture "Known separately positioned scale representations required to preserve offsets; ANNORESET synchronizes to current representation" :expect :finding)
    (:id "ALV-CMD-043-NEG" :kind :negative :status :scenario :fixture "Explicit intent to synchronize or preserve independent positions without reset" :expect :no-finding)
    (:id "ALV-CMD-043-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-044" :revision 1 :category :cmd :volume :cad
   :title "Annotation style conversion discards required alternate scale representations"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Annotation style conversion discards required alternate scale representations" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: ANNOUPDATE")
   :tests (
    (:id "ALV-CMD-044-POS" :kind :positive :status :scenario :fixture "Verified ANNOUPDATE converts annotative entity to non-annotative style; required alternate representations exist" :expect :finding)
    (:id "ALV-CMD-044-NEG" :kind :negative :status :scenario :fixture "Preserve annotative style or explicitly authorize representation removal" :expect :no-finding)
    (:id "ALV-CMD-044-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-045" :revision 1 :category :cmd :volume :cad
   :title "Jogged dimension annotation mistaken for measured drawing distance"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Jogged dimension annotation mistaken for measured drawing distance" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DIMJOGLINE")
   :tests (
    (:id "ALV-CMD-045-POS" :kind :positive :status :scenario :fixture "Verified dimension jog depicts a break and annotation denotes actual object distance, proven different from drawn geometry; code treats displayed value as measured length" :expect :finding)
    (:id "ALV-CMD-045-NEG" :kind :negative :status :scenario :fixture "Determine drawing distance from geometry or use annotation for its actual-size intent" :expect :no-finding)
    (:id "ALV-CMD-045-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-046" :revision 1 :category :cmd :volume :cad
   :title "Two-dimensional SOLID result consumed as 3D solid"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Two-dimensional SOLID result consumed as 3D solid" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SOLID")
   :tests (
    (:id "ALV-CMD-046-POS" :kind :positive :status :scenario :fixture "Verified SOLID command creates planar filled polygon; subsequent consumer requires 3DSOLID" :expect :finding)
    (:id "ALV-CMD-046-NEG" :kind :negative :status :scenario :fixture "Use verified 3D creation operation or consumer accepting 2D SOLID" :expect :no-finding)
    (:id "ALV-CMD-046-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-047" :revision 1 :category :cmd :volume :cad
   :title "Chamfer distance pair relied on while angle method is active"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :sysvar-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Chamfer distance pair relied on while angle method is active" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: CHAMFER" "AutoLISP Spec 0.14.87 / System Variable Entry: CHAMMODE" "AutoLISP Spec 0.14.87 / System Variable Entry: CHAMFERA" "AutoLISP Spec 0.14.87 / System Variable Entry: CHAMFERB" "AutoLISP Spec 0.14.87 / System Variable Entry: CHAMFERC" "AutoLISP Spec 0.14.87 / System Variable Entry: CHAMFERD")
   :tests (
    (:id "ALV-CMD-047-POS" :kind :positive :status :scenario :fixture "Verified CHAMMODE 1; set CHAMFERA and CHAMFERB then rely on two-distance chamfer without changing mode" :expect :finding)
    (:id "ALV-CMD-047-NEG" :kind :negative :status :scenario :fixture "Verified CHAMMODE 0 and valid distances, or set length and angle for method 1" :expect :no-finding)
    (:id "ALV-CMD-047-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-048" :revision 1 :category :cmd :volume :cad
   :title "Original edges assumed unchanged despite trimming mode"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :object-contracts :sysvar-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Original edges assumed unchanged despite trimming mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: CHAMFER" "AutoLISP Spec 0.14.87 / Command Entry: FILLET" "AutoLISP Spec 0.14.87 / System Variable Entry: TRIMMODE")
   :tests (
    (:id "ALV-CMD-048-POS" :kind :positive :status :scenario :fixture "Verified TRIMMODE enables trimming and successful FILLET modifies original edges; downstream requires original untrimmed geometry" :expect :finding)
    (:id "ALV-CMD-048-NEG" :kind :negative :status :scenario :fixture "Prove nontrimming mode or keep independent copy of originals" :expect :no-finding)
    (:id "ALV-CMD-048-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-049" :revision 1 :category :cmd :volume :cad
   :title "Standard cutting-edge token sequence used in Quick mode"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :sysvar-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Standard cutting-edge token sequence used in Quick mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: TRIM" "AutoLISP Spec 0.14.87 / Command Entry: EXTEND" "AutoLISP Spec 0.14.87 / System Variable Entry: TRIMEXTENDMODE")
   :tests (
    (:id "ALV-CMD-049-POS" :kind :positive :status :scenario :fixture "Verified Quick mode where first selection is object to trim; trace supplies cutting-edge selection and terminator intended for Standard mode" :expect :finding)
    (:id "ALV-CMD-049-NEG" :kind :negative :status :scenario :fixture "Select explicit verified Standard mode before supplying boundary selection, or valid Quick trace" :expect :no-finding)
    (:id "ALV-CMD-049-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-050" :revision 1 :category :cmd :volume :cad
   :title "Offset source reused despite erase-source setting"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :sysvar-contracts :lifetimes :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Offset source reused despite erase-source setting" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: OFFSET" "AutoLISP Spec 0.14.87 / System Variable Entry: OFFSETERASE")
   :tests (
    (:id "ALV-CMD-050-POS" :kind :positive :status :scenario :fixture "Verified OFFSETERASE enabled, successful OFFSET with erase-source effect; later ENTGET of source requires live entity" :expect :finding)
    (:id "ALV-CMD-050-NEG" :kind :negative :status :scenario :fixture "Prove Erase No effective for this operation or retain independent source copy" :expect :no-finding)
    (:id "ALV-CMD-050-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-051" :revision 1 :category :cmd :volume :cad
   :title "Polyline conversion confirmation supplied despite automatic conversion setting"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :sysvar-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Polyline conversion confirmation supplied despite automatic conversion setting" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: PEDIT" "AutoLISP Spec 0.14.87 / System Variable Entry: PEDITACCEPT")
   :tests (
    (:id "ALV-CMD-051-POS" :kind :positive :status :scenario :fixture "Verified selected LINE and PEDITACCEPT auto-converts without confirmation; sequence supplies Yes intended as response to missing prompt" :expect :finding)
    (:id "ALV-CMD-051-NEG" :kind :negative :status :scenario :fixture "Prove confirmation prompt occurs or omit token with automatic conversion" :expect :no-finding)
    (:id "ALV-CMD-051-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-052" :revision 1 :category :cmd :volume :cad
   :title "Two separate polylines chosen for unsupported chamfer branch"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Two separate polylines chosen for unsupported chamfer branch" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: CHAMFER")
   :tests (
    (:id "ALV-CMD-052-POS" :kind :positive :status :scenario :fixture "Verified two-polyline object selection under CHAMFER branch rejecting two polylines" :expect :finding)
    (:id "ALV-CMD-052-NEG" :kind :negative :status :scenario :fixture "Use verified supported line/polyline combination or single polyline vertex mode" :expect :no-finding)
    (:id "ALV-CMD-052-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-053" :revision 1 :category :cmd :volume :cad
   :title "Single-point break requested on known closed object"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Single-point break requested on known closed object" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BREAKATPOINT")
   :tests (
    (:id "ALV-CMD-053-POS" :kind :positive :status :scenario :fixture "Verified CIRCLE selected for BREAKATPOINT; contract accepts only open 2D objects" :expect :finding)
    (:id "ALV-CMD-053-NEG" :kind :negative :status :scenario :fixture "Verified open LINE or open polyline" :expect :no-finding)
    (:id "ALV-CMD-053-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-054" :revision 1 :category :cmd :volume :cad
   :title "Off-object break point assumed to remain a literal split point"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Off-object break point assumed to remain a literal split point" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BREAK" "AutoLISP Spec 0.14.87 / Command Entry: BREAKATPOINT")
   :tests (
    (:id "ALV-CMD-054-POS" :kind :positive :status :scenario :fixture "Known off-curve supplied point and verified projection behavior; consumer assumes split at supplied coordinates" :expect :finding)
    (:id "ALV-CMD-054-NEG" :kind :negative :status :scenario :fixture "Project point explicitly or prove point lies on object" :expect :no-finding)
    (:id "ALV-CMD-054-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-055" :revision 1 :category :cmd :volume :cad
   :title "Individual entity selection assumed to stretch only some vertices"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :selection-contracts :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Individual entity selection assumed to stretch only some vertices" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: STRETCH")
   :tests (
    (:id "ALV-CMD-055-POS" :kind :positive :status :scenario :fixture "Verified entity individually selected by STRETCH; code requires one endpoint stationary but whole object moves" :expect :finding)
    (:id "ALV-CMD-055-NEG" :kind :negative :status :scenario :fixture "Verified crossing selection including only intended vertices of stretchable entity" :expect :no-finding)
    (:id "ALV-CMD-055-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-056" :revision 1 :category :cmd :volume :cad
   :title "JOIN result assumed fixed entity type despite input types and coplanarity"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "JOIN result assumed fixed entity type despite input types and coplanarity" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: JOIN")
   :tests (
    (:id "ALV-CMD-056-POS" :kind :positive :status :scenario :fixture "Known mixed or noncoplanar joinable segments; verified output not a lightweight 2D polyline, but consumer assumes that class" :expect :finding)
    (:id "ALV-CMD-056-NEG" :kind :negative :status :scenario :fixture "Prove input and coplanarity establish desired output type or branch on result" :expect :no-finding)
    (:id "ALV-CMD-056-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-057" :revision 1 :category :cmd :volume :cad
   :title "Multiple closed loops assumed to produce a single region"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Multiple closed loops assumed to produce a single region" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: REGION" "AutoLISP Spec 0.14.87 / System Variable Entry: DELOBJ")
   :tests (
    (:id "ALV-CMD-057-POS" :kind :positive :status :scenario :fixture "Known two separate closed loops selected; verified REGION creates one per loop, consumer handles last as entire result" :expect :finding)
    (:id "ALV-CMD-057-NEG" :kind :negative :status :scenario :fixture "One loop or enumerate all created regions before combining if needed" :expect :no-finding)
    (:id "ALV-CMD-057-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-058" :revision 1 :category :cmd :volume :cad
   :title "Mixed-type Boolean union assumed to produce one object"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Mixed-type Boolean union assumed to produce one object" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: UNION")
   :tests (
    (:id "ALV-CMD-058-POS" :kind :positive :status :scenario :fixture "Verified mixed supported type selection joins separate subsets; consumer assumes one solid encompasses both" :expect :finding)
    (:id "ALV-CMD-058-NEG" :kind :negative :status :scenario :fixture "Perform verified union per homogeneous type and handle results separately" :expect :no-finding)
    (:id "ALV-CMD-058-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-059" :revision 1 :category :cmd :volume :cad
   :title "BricsCAD Lite Boolean operation supplied 3D solid"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :availability :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "BricsCAD Lite Boolean operation supplied 3D solid" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: UNION" "AutoLISP Spec 0.14.87 / Command Entry: SUBTRACT" "AutoLISP Spec 0.14.87 / Command Entry: INTERSECT")
   :tests (
    (:id "ALV-CMD-059-POS" :kind :positive :status :scenario :fixture "Verified Lite target restricts selected Boolean operation to regions; source supplies 3DSOLID" :expect :finding)
    (:id "ALV-CMD-059-NEG" :kind :negative :status :scenario :fixture "Use verified supported edition or 2D region operation" :expect :no-finding)
    (:id "ALV-CMD-059-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-060" :revision 1 :category :cmd :volume :cad
   :title "Boolean subtraction reverses explicitly intended minuend and subtrahend"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Boolean subtraction reverses explicitly intended minuend and subtrahend" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SUBTRACT")
   :tests (
    (:id "ALV-CMD-060-POS" :kind :positive :status :scenario :fixture "Contract requires A minus B, verified selection trace selects B as first set and A as second" :expect :finding)
    (:id "ALV-CMD-060-NEG" :kind :negative :status :scenario :fixture "Use A in first selection and B in second" :expect :no-finding)
    (:id "ALV-CMD-060-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-061" :revision 1 :category :cmd :volume :cad
   :title "Intersection assumed to preserve disjoint input solids"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts :lifetimes)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Intersection assumed to preserve disjoint input solids" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: INTERSECT")
   :tests (
    (:id "ALV-CMD-061-POS" :kind :positive :status :scenario :fixture "Known disjoint selected solids; successful INTERSECT erases nonintersecting objects, program requires originals" :expect :finding)
    (:id "ALV-CMD-061-NEG" :kind :negative :status :scenario :fixture "Use separately retained copies or non-destructive interference query" :expect :no-finding)
    (:id "ALV-CMD-061-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-062" :revision 1 :category :cmd :volume :cad
   :title "Interference highlight assumed persistent geometry without creation option"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Interference highlight assumed persistent geometry without creation option" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -INTERFERE" "AutoLISP Spec 0.14.87 / Command Entry: INTERFERE")
   :tests (
    (:id "ALV-CMD-062-POS" :kind :positive :status :scenario :fixture "Verified -INTERFERE trace only highlights temporary volume; later code requires persisted solid" :expect :finding)
    (:id "ALV-CMD-062-NEG" :kind :negative :status :scenario :fixture "Enable verified persistent creation option and confirm resulting entity identity" :expect :no-finding)
    (:id "ALV-CMD-062-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-063" :revision 1 :category :cmd :volume :cad
   :title "3DMESH dimension outside verified 2 to 256 contract"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "3DMESH dimension outside verified 2 to 256 contract" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: 3DMESH")
   :tests (
    (:id "ALV-CMD-063-POS" :kind :positive :status :scenario :fixture "Verified 3DMESH target: M=1, N=2" :expect :finding)
    (:id "ALV-CMD-063-NEG" :kind :negative :status :scenario :fixture "M=2,N=2 with four valid points" :expect :no-finding)
    (:id "ALV-CMD-063-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-064" :revision 1 :category :cmd :volume :cad
   :title "3DMESH point count contradicts M times N grid"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "3DMESH point count contradicts M times N grid" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: 3DMESH")
   :tests (
    (:id "ALV-CMD-064-POS" :kind :positive :status :scenario :fixture "Verified M=2,N=3 and only five vertex points before terminal expectation" :expect :finding)
    (:id "ALV-CMD-064-NEG" :kind :negative :status :scenario :fixture "Six valid row-major vertices for M=2,N=3" :expect :no-finding)
    (:id "ALV-CMD-064-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-065" :revision 1 :category :cmd :volume :cad
   :title "Loft supplied fewer than two cross sections"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :selection-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :error :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Loft supplied fewer than two cross sections" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: LOFT")
   :tests (
    (:id "ALV-CMD-065-POS" :kind :positive :status :scenario :fixture "Verified LOFT trace completes cross-section selection with one section" :expect :finding)
    (:id "ALV-CMD-065-NEG" :kind :negative :status :scenario :fixture "At least two valid ordered cross sections" :expect :no-finding)
    (:id "ALV-CMD-065-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-066" :revision 1 :category :cmd :volume :cad
   :title "Open profile result consumed as solid despite surface contract"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Open profile result consumed as solid despite surface contract" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SWEEP" "AutoLISP Spec 0.14.87 / Command Entry: REVOLVE" "AutoLISP Spec 0.14.87 / Command Entry: EXTRUDE")
   :tests (
    (:id "ALV-CMD-066-POS" :kind :positive :status :scenario :fixture "Verified open profile yields surface, consumer requires 3DSOLID" :expect :finding)
    (:id "ALV-CMD-066-NEG" :kind :negative :status :scenario :fixture "Use closed eligible profile with verified solid mode or surface consumer" :expect :no-finding)
    (:id "ALV-CMD-066-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-067" :revision 1 :category :cmd :volume :cad
   :title "Non-watertight enclosure supplied to surface sculpt"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Non-watertight enclosure supplied to surface sculpt" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SURFSCULPT")
   :tests (
    (:id "ALV-CMD-067-POS" :kind :positive :status :scenario :fixture "Proven gap between surface edges under verified watertight volume requirement" :expect :finding)
    (:id "ALV-CMD-067-NEG" :kind :negative :status :scenario :fixture "Verified closed continuous enclosure" :expect :no-finding)
    (:id "ALV-CMD-067-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-068" :revision 1 :category :cmd :volume :cad
   :title "Untrim assumed to restore automatically trimmed surface"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Untrim assumed to restore automatically trimmed surface" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SURFUNTRIM" "AutoLISP Spec 0.14.87 / System Variable Entry: SURFACEAUTOTRIM")
   :tests (
    (:id "ALV-CMD-068-POS" :kind :positive :status :scenario :fixture "Verified original trim came from SURFACEAUTOTRIM; later SURFUNTRIM relied upon to restore removed area" :expect :finding)
    (:id "ALV-CMD-068-NEG" :kind :negative :status :scenario :fixture "Retain original surface copy or restore from an operation with verified recoverability" :expect :no-finding)
    (:id "ALV-CMD-068-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-069" :revision 1 :category :cmd :volume :cad
   :title "Surface update relied on despite disabled associativity"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :sysvar-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Surface update relied on despite disabled associativity" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SURFBLEND" "AutoLISP Spec 0.14.87 / Command Entry: SURFTRIM" "AutoLISP Spec 0.14.87 / System Variable Entry: SURFACEASSOCIATIVITY")
   :tests (
    (:id "ALV-CMD-069-POS" :kind :positive :status :scenario :fixture "Verified native AutoCAD SURFACEASSOCIATIVITY off when creating trimmed/blend surface; later source edge edit assumed to propagate" :expect :finding)
    (:id "ALV-CMD-069-NEG" :kind :negative :status :scenario :fixture "Enable verified association for supported operation or rebuild surface" :expect :no-finding)
    (:id "ALV-CMD-069-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-070" :revision 1 :category :cmd :volume :cad
   :title "BricsCAD Auto extrusion/revolution assumes independent new geometry despite parent modification mode"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :sysvar-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "BricsCAD Auto extrusion/revolution assumes independent new geometry despite parent modification mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: REVOLVE" "AutoLISP Spec 0.14.87 / Command Entry: EXTRUDE" "AutoLISP Spec 0.14.87 / System Variable Entry: EXTRUDEINSIDE" "AutoLISP Spec 0.14.87 / System Variable Entry: EXTRUDEOUTSIDE")
   :tests (
    (:id "ALV-CMD-070-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD Auto option and setting that modifies touching/intersecting parent; project requires parent unchanged" :expect :finding)
    (:id "ALV-CMD-070-NEG" :kind :negative :status :scenario :fixture "Select verified independent-new-entity mode or approve parent modification" :expect :no-finding)
    (:id "ALV-CMD-070-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-071" :revision 1 :category :cmd :volume :cad
   :title "Similar selection assumes property match absent from effective settings"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :selection-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Similar selection assumes property match absent from effective settings" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SELECTSIMILAR" "AutoLISP Spec 0.14.87 / System Variable Entry: SELECTSIMILARMODE")
   :tests (
    (:id "ALV-CMD-071-POS" :kind :positive :status :scenario :fixture "Verified SELECTSIMILAR settings do not include color; program relies on all results matching sample color" :expect :finding)
    (:id "ALV-CMD-071-NEG" :kind :negative :status :scenario :fixture "Set verified color-match option or filter resulting selection" :expect :no-finding)
    (:id "ALV-CMD-071-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-072" :revision 1 :category :cmd :volume :cad
   :title "SELECTCOUNT invoked outside active counting operation"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :selection-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "SELECTCOUNT invoked outside active counting operation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SELECTCOUNT")
   :tests (
    (:id "ALV-CMD-072-POS" :kind :positive :status :scenario :fixture "Verified AutoCAD target and counting operation inactive; expects matching objects" :expect :finding)
    (:id "ALV-CMD-072-NEG" :kind :negative :status :scenario :fixture "Establish active count before invoking or use independent selection" :expect :no-finding)
    (:id "ALV-CMD-072-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-073" :revision 1 :category :cmd :volume :cad
   :title "Unisolation assumed to restore only locally hidden entities"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Unisolation assumed to restore only locally hidden entities" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: UNISOLATEOBJECTS" "AutoLISP Spec 0.14.87 / Command Entry: ISOLATEOBJECTS" "AutoLISP Spec 0.14.87 / Command Entry: HIDEOBJECTS" "AutoLISP Spec 0.14.87 / System Variable Entry: OBJECTISOLATIONMODE")
   :tests (
    (:id "ALV-CMD-073-POS" :kind :positive :status :scenario :fixture "Earlier hidden entities exist and verified UNISOLATEOBJECTS restores hidden objects globally; local cleanup must preserve earlier hidden set" :expect :finding)
    (:id "ALV-CMD-073-NEG" :kind :negative :status :scenario :fixture "Snapshot and restore required visibility state with supported mechanism or prove no preexisting hidden entities" :expect :no-finding)
    (:id "ALV-CMD-073-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-074" :revision 1 :category :cmd :volume :cad
   :title "Layer unisolation mistaken for complete rollback of intervening edits"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Layer unisolation mistaken for complete rollback of intervening edits" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: LAYUNISO" "AutoLISP Spec 0.14.87 / Command Entry: LAYISO")
   :tests (
    (:id "ALV-CMD-074-POS" :kind :positive :status :scenario :fixture "After LAYISO code changes a layer property; verified LAYUNISO preserves later layer edits, caller expects original state" :expect :finding)
    (:id "ALV-CMD-074-NEG" :kind :negative :status :scenario :fixture "Explicitly restore changed properties or require only isolation reversal" :expect :no-finding)
    (:id "ALV-CMD-074-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-075" :revision 1 :category :cmd :volume :cad
   :title "Single command-line purge assumed to remove every nesting level"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Single command-line purge assumed to remove every nesting level" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -PURGE" "AutoLISP Spec 0.14.87 / Command Entry: PURGE")
   :tests (
    (:id "ALV-CMD-075-POS" :kind :positive :status :scenario :fixture "Verified ordinary -PURGE removes one level and deeper unused nested names present; caller claims complete cleanup" :expect :finding)
    (:id "ALV-CMD-075-NEG" :kind :negative :status :scenario :fixture "Repeat verified purge to fixed point or use documented all-level mode, including BricsCAD Batch all where supported" :expect :no-finding)
    (:id "ALV-CMD-075-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-076" :revision 1 :category :cmd :volume :cad
   :title "Exported drawing assumed to preserve WCS despite UCS-aligned output"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :geometry-contracts :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Exported drawing assumed to preserve WCS despite UCS-aligned output" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -WBLOCK")
   :tests (
    (:id "ALV-CMD-076-POS" :kind :positive :status :scenario :fixture "Verified -WBLOCK output drawing WCS aligned to nonworld UCS; consumer assumes original WCS axes" :expect :finding)
    (:id "ALV-CMD-076-NEG" :kind :negative :status :scenario :fixture "Set required UCS or explicitly transform imported coordinates" :expect :no-finding)
    (:id "ALV-CMD-076-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-230" :revision 1 :category :cad :volume :cad
   :title "Absence of displayed grips interpreted as empty selection"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :selection-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Absence of displayed grips interpreted as empty selection" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: GRIPOBJLIMIT")
   :tests (
    (:id "ALV-CAD-230-POS" :kind :positive :status :scenario :fixture "Verified selected 101 entities and GRIPOBJLIMIT 100 suppresses grips; program infers no selected objects from visual absence" :expect :finding)
    (:id "ALV-CAD-230-NEG" :kind :negative :status :scenario :fixture "Inspect actual selection set rather than grip display" :expect :no-finding)
    (:id "ALV-CAD-230-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-231" :revision 1 :category :cad :volume :cad
   :title "Layer filter warning threshold mistaken for hard creation limit"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Layer filter warning threshold mistaken for hard creation limit" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: LAYERFILTEREXCESS" "AutoLISP Spec 0.14.87 / System Variable Entry: LAYERFILTERALERT")
   :tests (
    (:id "ALV-CAD-231-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD LAYERFILTEREXCESS 250 and more filters than layers; code assumes creating filter 251 rejected, but setting controls later warning" :expect :finding)
    (:id "ALV-CAD-231-NEG" :kind :negative :status :scenario :fixture "Check actual filter existence and program-defined quota separately; zero suppresses warning" :expect :no-finding)
    (:id "ALV-CAD-231-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-232" :revision 1 :category :cad :volume :cad
   :title "Disabled solid checking relied on as geometric validity proof"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Disabled solid checking relied on as geometric validity proof" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SOLIDCHECK")
   :tests (
    (:id "ALV-CAD-232-POS" :kind :positive :status :scenario :fixture "Verified SOLIDCHECK off; creation success assumed to establish solid validation required by policy" :expect :finding)
    (:id "ALV-CAD-232-NEG" :kind :negative :status :scenario :fixture "Validate solid explicitly with verified check or establish required validation mode" :expect :no-finding)
    (:id "ALV-CAD-232-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-233" :revision 1 :category :cad :volume :cad
   :title "Negative hidden-line resolution treated as literal negative distance"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :geometry-contracts :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("portability") :waiver :policy
   :parameters ()
   :message "Negative hidden-line resolution treated as literal negative distance" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: ACISHLRRESOLUTION")
   :tests (
    (:id "ALV-CAD-233-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD (setvar \"ACISHLRRESOLUTION\" -1.0) selects auto-calibration; downstream assumes literal tolerance" :expect :finding)
    (:id "ALV-CAD-233-NEG" :kind :negative :status :scenario :fixture "Use verified explicit positive resolution or accept auto-calibration" :expect :no-finding)
    (:id "ALV-CAD-233-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-234" :revision 1 :category :cad :volume :cad
   :title "Hidden state assumed session-only despite persistent isolation mode"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Hidden state assumed session-only despite persistent isolation mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: OBJECTISOLATIONMODE" "AutoLISP Spec 0.14.87 / Command Entry: HIDEOBJECTS")
   :tests (
    (:id "ALV-CAD-234-POS" :kind :positive :status :scenario :fixture "Verified mode persists hidden objects across sessions, code hides object and saves without restoration under transient-only policy" :expect :finding)
    (:id "ALV-CAD-234-NEG" :kind :negative :status :scenario :fixture "Prove transient mode or restore visibility before save" :expect :no-finding)
    (:id "ALV-CAD-234-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-077" :revision 1 :category :cmd :volume :cad
   :title "Clipping an xref mistaken for deleting clipped geometry"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Clipping an xref mistaken for deleting clipped geometry" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: XCLIP" "AutoLISP Spec 0.14.87 / System Variable Entry: XCLIPFRAME")
   :tests (
    (:id "ALV-CMD-077-POS" :kind :positive :status :scenario :fixture "Verified XCLIP hides geometry outside boundary without modifying source xref; consumer treats hidden geometry as absent from source file" :expect :finding)
    (:id "ALV-CMD-077-NEG" :kind :negative :status :scenario :fixture "Use verified geometric editing or explicitly rely on display scope only" :expect :no-finding)
    (:id "ALV-CMD-077-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-078" :revision 1 :category :cmd :volume :cad
   :title "Geometry deduplication ignores a property required to preserve distinct objects"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Geometry deduplication ignores a property required to preserve distinct objects" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -OVERKILL" "AutoLISP Spec 0.14.87 / Command Entry: OVERKILL")
   :tests (
    (:id "ALV-CMD-078-POS" :kind :positive :status :scenario :fixture "Verified ignore-layer option permits merging overlapping identical lines on distinct semantic layers; policy requires both preserved" :expect :finding)
    (:id "ALV-CMD-078-NEG" :kind :negative :status :scenario :fixture "Do not ignore protected property; restrict duplicate scope with verified equivalence" :expect :no-finding)
    (:id "ALV-CMD-078-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-079" :revision 1 :category :cmd :volume :cad
   :title "Explosion assumed to affect locked or frozen layer objects"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Explosion assumed to affect locked or frozen layer objects" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: EXPLODE")
   :tests (
    (:id "ALV-CMD-079-POS" :kind :positive :status :scenario :fixture "Verified EXPLODE excludes selected object on locked layer, code requires resulting primitive objects" :expect :finding)
    (:id "ALV-CMD-079-NEG" :kind :negative :status :scenario :fixture "Prove eligible source and verify resulting entity types; MINSERT separately covered" :expect :no-finding)
    (:id "ALV-CMD-079-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-080" :revision 1 :category :cmd :volume :cad
   :title "DXF opened by RECOVER assumed repaired"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DXF opened by RECOVER assumed repaired" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: RECOVER" "AutoLISP Spec 0.14.87 / Command Entry: RECOVERALL")
   :tests (
    (:id "ALV-CMD-080-POS" :kind :positive :status :scenario :fixture "Known DXF input to RECOVER followed by release step relying on repair" :expect :finding)
    (:id "ALV-CMD-080-NEG" :kind :negative :status :scenario :fixture "For DXF use independent validation or prove supported DWG repair input" :expect :no-finding)
    (:id "ALV-CMD-080-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-081" :revision 1 :category :cmd :volume :cad
   :title "RECOVERALL writes nested reference files outside authorized repair scope"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :file-contracts :project-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "RECOVERALL writes nested reference files outside authorized repair scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: RECOVERALL")
   :tests (
    (:id "ALV-CMD-081-POS" :kind :positive :status :scenario :fixture "Verified nested xref outside permitted write set; RECOVERALL invoked to repair only root drawing" :expect :finding)
    (:id "ALV-CMD-081-NEG" :kind :negative :status :scenario :fixture "Use isolated copy of entire dependency graph or authorize all recovered files" :expect :no-finding)
    (:id "ALV-CMD-081-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-082" :revision 1 :category :cmd :volume :cad
   :title "ACIS input format unsupported by selected AutoCAD contract"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ACIS input format unsupported by selected AutoCAD contract" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: ACISIN")
   :tests (
    (:id "ALV-CMD-082-POS" :kind :positive :status :scenario :fixture "Known SAT version greater than 7 under verified AutoCAD contract" :expect :finding)
    (:id "ALV-CMD-082-NEG" :kind :negative :status :scenario :fixture "Known supported SAT version at most 7" :expect :no-finding)
    (:id "ALV-CMD-082-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-083" :revision 1 :category :cmd :volume :cad
   :title "ACIS import assumed to rescale from file units in BricsCAD"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :file-contracts :geometry-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "ACIS import assumed to rescale from file units in BricsCAD" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: ACISIN")
   :tests (
    (:id "ALV-CMD-083-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD contract treats input units as DWG units; file units differ and downstream assumes automatic conversion" :expect :finding)
    (:id "ALV-CMD-083-NEG" :kind :negative :status :scenario :fixture "Explicit conversion with verified scale or matching units" :expect :no-finding)
    (:id "ALV-CMD-083-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-084" :revision 1 :category :cmd :volume :cad
   :title "Unsupported selected entity silently omitted from ACIS export"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Unsupported selected entity silently omitted from ACIS export" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: ACISOUT")
   :tests (
    (:id "ALV-CMD-084-POS" :kind :positive :status :scenario :fixture "Selection includes known LINE and export required to preserve every selected entity" :expect :finding)
    (:id "ALV-CMD-084-NEG" :kind :negative :status :scenario :fixture "Selection restricted to verified exportable 3D solids surfaces regions or bodies" :expect :no-finding)
    (:id "ALV-CMD-084-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-085" :revision 1 :category :cmd :volume :cad
   :title "Parent DGN export assumed to convert dependent reference files"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :file-contracts :project-contracts :sysvar-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Parent DGN export assumed to convert dependent reference files" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -DGNEXPORT" "AutoLISP Spec 0.14.87 / System Variable Entry: DGNEXPXREFMODE")
   :tests (
    (:id "ALV-CMD-085-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD export with known xrefs; delivery expects converted dependent files without separate conversion" :expect :finding)
    (:id "ALV-CMD-085-NEG" :kind :negative :status :scenario :fixture "Convert dependencies separately or prove no reference files required" :expect :no-finding)
    (:id "ALV-CMD-085-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-086" :revision 1 :category :cmd :volume :cad
   :title "DGNIMPORT target drawing assumed despite contrary import mode"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :sysvar-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DGNIMPORT target drawing assumed despite contrary import mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DGNIMPORT" "AutoLISP Spec 0.14.87 / System Variable Entry: DGNIMPORTMODE")
   :tests (
    (:id "ALV-CMD-086-POS" :kind :positive :status :scenario :fixture "AutoCAD verified new-drawing target mode while subsequent code assumes import into original drawing" :expect :finding)
    (:id "ALV-CMD-086-NEG" :kind :negative :status :scenario :fixture "Set and verify intended mode and obtain target document explicitly" :expect :no-finding)
    (:id "ALV-CMD-086-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-087" :revision 1 :category :cmd :volume :cad
   :title "Report-only transmittal treated as delivered package"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :file-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Report-only transmittal treated as delivered package" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -ETRANSMIT")
   :tests (
    (:id "ALV-CMD-087-POS" :kind :positive :status :scenario :fixture "Verified report-only setup and trace; next step requires ZIP package" :expect :finding)
    (:id "ALV-CMD-087-NEG" :kind :negative :status :scenario :fixture "Verify packaging setup and produced archive" :expect :no-finding)
    (:id "ALV-CMD-087-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-088" :revision 1 :category :cmd :volume :cad
   :title "All-drawing save exceeds declared document write scope"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "All-drawing save exceeds declared document write scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SAVEALL" "AutoLISP Spec 0.14.87 / Command Entry: SAVE-CLOSEALL")
   :tests (
    (:id "ALV-CMD-088-POS" :kind :positive :status :scenario :fixture "Multiple modified documents including one outside permitted scope; SAVEALL invoked" :expect :finding)
    (:id "ALV-CMD-088-NEG" :kind :negative :status :scenario :fixture "Save only intended document or authorize all modified documents" :expect :no-finding)
    (:id "ALV-CMD-088-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-089" :revision 1 :category :cmd :volume :cad
   :title "Closed drawing reused following SAVE-CLOSEALL"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :lifetimes :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Closed drawing reused following SAVE-CLOSEALL" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SAVE-CLOSEALL")
   :tests (
    (:id "ALV-CMD-089-POS" :kind :positive :status :scenario :fixture "Verified successful closing of document and later access through old document handle" :expect :finding)
    (:id "ALV-CMD-089-NEG" :kind :negative :status :scenario :fixture "Reopen and reacquire a live document handle" :expect :no-finding)
    (:id "ALV-CMD-089-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-090" :revision 1 :category :cmd :volume :cad
   :title "Original entity reused after successful CUTCLIP"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :lifetimes :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Original entity reused after successful CUTCLIP" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: CUTCLIP")
   :tests (
    (:id "ALV-CMD-090-POS" :kind :positive :status :scenario :fixture "Known selected entity erased by CUTCLIP; later ENTGET requires live original" :expect :finding)
    (:id "ALV-CMD-090-NEG" :kind :negative :status :scenario :fixture "COPYCLIP or reacquire valid pasted entity when appropriate" :expect :no-finding)
    (:id "ALV-CMD-090-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-091" :revision 1 :category :cmd :volume :cad
   :title "PASTEORIG used without CAD clipboard from another drawing"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "PASTEORIG used without CAD clipboard from another drawing" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: PASTEORIG")
   :tests (
    (:id "ALV-CMD-091-POS" :kind :positive :status :scenario :fixture "Proven clipboard copied from active drawing or contains only plain text" :expect :finding)
    (:id "ALV-CMD-091-NEG" :kind :negative :status :scenario :fixture "Prove CAD objects copied from a different drawing" :expect :no-finding)
    (:id "ALV-CMD-091-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-092" :revision 2 :category :cmd :volume :cad
   :title "Layout insertion invoked outside paper space"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Layout insertion invoked outside paper space" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -INSERTMULTIPLELAYOUT" "AutoLISP Spec 0.14.87 / Command Entry: -INSERTLAYOUT" "AutoLISP Spec 0.14.87 / Command Entry: INSERTLAYOUT")
   :tests (
    (:id "ALV-CMD-092-POS" :kind :positive :status :scenario :fixture "Verified active model space with command requiring paper space" :expect :finding)
    (:id "ALV-CMD-092-NEG" :kind :negative :status :scenario :fixture "Activate verified paper-space context" :expect :no-finding)
    (:id "ALV-CMD-092-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-093" :revision 1 :category :cmd :volume :cad
   :title "OLEOPEN assumes broken source link can open source application"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "OLEOPEN assumes broken source link can open source application" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: OLEOPEN")
   :tests (
    (:id "ALV-CMD-093-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD Windows OLE object with broken source link" :expect :finding)
    (:id "ALV-CMD-093-NEG" :kind :negative :status :scenario :fixture "Resolve link and verify source application availability first" :expect :no-finding)
    (:id "ALV-CMD-093-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-094" :revision 1 :category :cmd :volume :cad
   :title "STL export requires watertight mesh"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "STL export requires watertight mesh" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: STLOUT")
   :tests (
    (:id "ALV-CMD-094-POS" :kind :positive :status :scenario :fixture "Known nonwatertight mesh selected for STLOUT" :expect :finding)
    (:id "ALV-CMD-094-NEG" :kind :negative :status :scenario :fixture "Verified watertight mesh or supported solid" :expect :no-finding)
    (:id "ALV-CMD-094-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-095" :revision 1 :category :cmd :volume :cad
   :title "Tilde in command-line import opens file dialog"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Tilde in command-line import opens file dialog" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -IMPORT")
   :tests (
    (:id "ALV-CMD-095-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD -IMPORT trace supplies tilde in noninteractive context" :expect :finding)
    (:id "ALV-CMD-095-NEG" :kind :negative :status :scenario :fixture "Provide resolved complete supported file path" :expect :no-finding)
    (:id "ALV-CMD-095-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-096" :revision 1 :category :cmd :volume :cad
   :title "SHX geometry conversion assumed to support Asian big fonts"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "SHX geometry conversion assumed to support Asian big fonts" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: PDFSHXTEXT" "AutoLISP Spec 0.14.87 / Command Entry: -PDFSHXTEXT")
   :tests (
    (:id "ALV-CMD-096-POS" :kind :positive :status :scenario :fixture "Verified imported geometry represents unsupported Asian big font and workflow requires recovered editable text" :expect :finding)
    (:id "ALV-CMD-096-NEG" :kind :negative :status :scenario :fixture "Use supported font with checked conversion result or alternative source text" :expect :no-finding)
    (:id "ALV-CMD-096-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-235" :revision 1 :category :cad :volume :cad
   :title "DGN import selects different design model than required"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DGN import selects different design model than required" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DGNIMPIMPORTACTIVEMODELTOMODELSPACE")
   :tests (
    (:id "ALV-CAD-235-POS" :kind :positive :status :scenario :fixture "Verified setting off and required active model differs from first design model" :expect :finding)
    (:id "ALV-CAD-235-NEG" :kind :negative :status :scenario :fixture "Set verified active-model import when required or prove both models identical" :expect :no-finding)
    (:id "ALV-CAD-235-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-236" :revision 1 :category :cad :volume :cad
   :title "Invisible DGN elements omitted despite completeness requirement"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Invisible DGN elements omitted despite completeness requirement" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DGNIMPIMPORTINVISIBLEELEMENTS")
   :tests (
    (:id "ALV-CAD-236-POS" :kind :positive :status :scenario :fixture "Known invisible required entities and import-invisible off" :expect :finding)
    (:id "ALV-CAD-236-NEG" :kind :negative :status :scenario :fixture "Enable inclusion or prove required set excludes invisible elements" :expect :no-finding)
    (:id "ALV-CAD-236-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-237" :revision 1 :category :cad :volume :cad
   :title "DGN sheet models omitted despite required layout import"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DGN sheet models omitted despite required layout import" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DGNIMPIMPORTPAPERSPACEMODELS")
   :tests (
    (:id "ALV-CAD-237-POS" :kind :positive :status :scenario :fixture "Known required sheet models and paper-space import off" :expect :finding)
    (:id "ALV-CAD-237-NEG" :kind :negative :status :scenario :fixture "Enable sheet imports or prove none required" :expect :no-finding)
    (:id "ALV-CAD-237-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-238" :revision 1 :category :cad :volume :cad
   :title "DGN import breaks required dimension associations"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DGN import breaks required dimension associations" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DGNIMPBREAKDIMENSIONASSOCIATION")
   :tests (
    (:id "ALV-CAD-238-POS" :kind :positive :status :scenario :fixture "Verified break option on and downstream requires associative dimensions" :expect :finding)
    (:id "ALV-CAD-238-NEG" :kind :negative :status :scenario :fixture "Preserve association option or explicitly rebuild and validate associations" :expect :no-finding)
    (:id "ALV-CAD-238-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-239" :revision 1 :category :cad :volume :cad
   :title "Exploded DGN text nodes treated as MTEXT"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Exploded DGN text nodes treated as MTEXT" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DGNIMPEXPLODETEXTNODES")
   :tests (
    (:id "ALV-CAD-239-POS" :kind :positive :status :scenario :fixture "Verified explode enabled and downstream expects single MTEXT object per node" :expect :finding)
    (:id "ALV-CAD-239-NEG" :kind :negative :status :scenario :fixture "Switch to verified MTEXT conversion or handle constituent entities" :expect :no-finding)
    (:id "ALV-CAD-239-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-240" :revision 1 :category :cad :volume :cad
   :title "DGN view and layer mask assumed imported with index minus one"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DGN view and layer mask assumed imported with index minus one" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DGNIMPIMPORTVIEWINDEX")
   :tests (
    (:id "ALV-CAD-240-POS" :kind :positive :status :scenario :fixture "Known required view settings and index -1" :expect :finding)
    (:id "ALV-CAD-240-NEG" :kind :negative :status :scenario :fixture "Choose verified required view index or explicitly reconstruct view settings" :expect :no-finding)
    (:id "ALV-CAD-240-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-241" :revision 1 :category :cad :volume :cad
   :title "IGES-specific simplification overrides assumed global setting"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "IGES-specific simplification overrides assumed global setting" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTIGESSIMPLIFY" "AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTSIMPLIFY")
   :tests (
    (:id "ALV-CAD-241-POS" :kind :positive :status :scenario :fixture "Verified IGES simplification on and global off; workflow requires unsimplified geometry" :expect :finding)
    (:id "ALV-CAD-241-NEG" :kind :negative :status :scenario :fixture "Disable effective IGES simplification or accept verified transformation" :expect :no-finding)
    (:id "ALV-CAD-241-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-242" :revision 1 :category :cad :volume :cad
   :title "IGES-specific stitching overrides assumed global setting"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "IGES-specific stitching overrides assumed global setting" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTIGESSTITCH" "AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTSTITCH")
   :tests (
    (:id "ALV-CAD-242-POS" :kind :positive :status :scenario :fixture "Verified IGES stitch on and global off; workflow requires separate faces" :expect :finding)
    (:id "ALV-CAD-242-NEG" :kind :negative :status :scenario :fixture "Disable effective IGES stitching or explicitly account for stitched topology" :expect :no-finding)
    (:id "ALV-CAD-242-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-243" :revision 1 :category :cad :volume :cad
   :title "Imported PMI treated as compound annotation entities"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Imported PMI treated as compound annotation entities" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTPMI")
   :tests (
    (:id "ALV-CAD-243-POS" :kind :positive :status :scenario :fixture "Enabled PMI import under verified exploded-data contract; downstream expects compound entities" :expect :finding)
    (:id "ALV-CAD-243-NEG" :kind :negative :status :scenario :fixture "Handle lines and text or obtain compound semantic data from verified alternative" :expect :no-finding)
    (:id "ALV-CAD-243-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-244" :revision 1 :category :cad :volume :cad
   :title "Automatic import repair conflicts with required original geometry"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Automatic import repair conflicts with required original geometry" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTREPAIR")
   :tests (
    (:id "ALV-CAD-244-POS" :kind :positive :status :scenario :fixture "Verified repair enabled and workflow requires unhealed original topology" :expect :finding)
    (:id "ALV-CAD-244-NEG" :kind :negative :status :scenario :fixture "Disable repair or validate allowed geometric changes" :expect :no-finding)
    (:id "ALV-CAD-244-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-245" :revision 1 :category :cad :volume :cad
   :title "Imported model assumed to retain source axes despite axis conversion"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Imported model assumed to retain source axes despite axis conversion" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTSTEPROTATEYZ" "AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTSOLIDWORKSROTATEYZ")
   :tests (
    (:id "ALV-CAD-245-POS" :kind :positive :status :scenario :fixture "Verified applicable Y-to-Z mapping on and downstream uses untransformed source coordinates" :expect :finding)
    (:id "ALV-CAD-245-NEG" :kind :negative :status :scenario :fixture "Transform downstream coordinates or disable applicable conversion" :expect :no-finding)
    (:id "ALV-CAD-245-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-246" :revision 1 :category :cad :volume :cad
   :title "Document switch triggers save outside intended write scope"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :project-contracts :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Document switch triggers save outside intended write scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SAVEONDOCSWITCH")
   :tests (
    (:id "ALV-CAD-246-POS" :kind :positive :status :scenario :fixture "Verified save-on-switch enabled and modified document outside authorized write set" :expect :finding)
    (:id "ALV-CAD-246-NEG" :kind :negative :status :scenario :fixture "Disable automatic save for operation or authorize save before switching" :expect :no-finding)
    (:id "ALV-CAD-246-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-247" :revision 1 :category :cad :volume :cad
   :title "PDF image DPI exceeds vector resolution DPI"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "PDF image DPI exceeds vector resolution DPI" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: PDFIMAGEDPI" "AutoLISP Spec 0.14.87 / System Variable Entry: PDFVECTORRESOLUTIONDPI")
   :tests (
    (:id "ALV-CAD-247-POS" :kind :positive :status :scenario :fixture "Known requested image DPI 600 with effective vector DPI 300" :expect :finding)
    (:id "ALV-CAD-247-NEG" :kind :negative :status :scenario :fixture "Image DPI 300 and vector DPI 600" :expect :no-finding)
    (:id "ALV-CAD-247-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-248" :revision 1 :category :cad :volume :cad
   :title "PDF paper dimensions set with size override disabled"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "PDF paper dimensions set with size override disabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: PDFPAPERWIDTH" "AutoLISP Spec 0.14.87 / System Variable Entry: PDFPAPERHEIGHT" "AutoLISP Spec 0.14.87 / System Variable Entry: PDFPAPERSIZEOVERRIDE")
   :tests (
    (:id "ALV-CAD-248-POS" :kind :positive :status :scenario :fixture "Set effective width and height in millimeters but override off; workflow relies on custom paper size" :expect :finding)
    (:id "ALV-CAD-248-NEG" :kind :negative :status :scenario :fixture "Enable override with verified dimensions or use correct page setup" :expect :no-finding)
    (:id "ALV-CAD-248-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-249" :revision 1 :category :cad :volume :cad
   :title "PDF layout scale assumed preserved in zoom-to-extents mode"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "PDF layout scale assumed preserved in zoom-to-extents mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: PDFZOOMTOEXTENTSMODE")
   :tests (
    (:id "ALV-CAD-249-POS" :kind :positive :status :scenario :fixture "Verified mode on and required sheet scale would differ from fitted extent" :expect :finding)
    (:id "ALV-CAD-249-NEG" :kind :negative :status :scenario :fixture "Disable zoom-to-extents and check page setup scale" :expect :no-finding)
    (:id "ALV-CAD-249-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-250" :revision 1 :category :cad :volume :cad
   :title "PDF text extraction required while relevant font exported as geometry"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "PDF text extraction required while relevant font exported as geometry" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: PDFSHXTEXTASGEOMETRY" "AutoLISP Spec 0.14.87 / System Variable Entry: PDFTTFTEXTASGEOMETRY")
   :tests (
    (:id "ALV-CAD-250-POS" :kind :positive :status :scenario :fixture "Known applicable font geometry option on and PDF expected to contain extractable text" :expect :finding)
    (:id "ALV-CAD-250-NEG" :kind :negative :status :scenario :fixture "Disable relevant geometry conversion and validate exported text" :expect :no-finding)
    (:id "ALV-CAD-250-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-251" :revision 1 :category :cad :volume :cad
   :title "IFC export omits non-IDS properties required by consumer"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "IFC export omits non-IDS properties required by consumer" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IFCEXPORTIDSPROPERTIESONLY")
   :tests (
    (:id "ALV-CAD-251-POS" :kind :positive :status :scenario :fixture "IDS imported and filter enabled; known required property absent from IDS" :expect :finding)
    (:id "ALV-CAD-251-NEG" :kind :negative :status :scenario :fixture "Export all properties or include required properties in verified IDS" :expect :no-finding)
    (:id "ALV-CAD-251-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-252" :revision 1 :category :cad :volume :cad
   :title "IFC2x3 center-of-gravity export may displace linear solids"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "IFC2x3 center-of-gravity export may displace linear solids" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IFCEXPORTPROFILECENTEROFGRAVITY")
   :tests (
    (:id "ALV-CAD-252-POS" :kind :positive :status :scenario :fixture "Verified IFC2x3 and option enabled with linear solids whose positions must be preserved" :expect :finding)
    (:id "ALV-CAD-252-NEG" :kind :negative :status :scenario :fixture "Disable option or verify round-trip positions within tolerance" :expect :no-finding)
    (:id "ALV-CAD-252-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-253" :revision 1 :category :cad :volume :cad
   :title "IFC schema validation enabled but export errors ignored"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "IFC schema validation enabled but export errors ignored" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IFCEXPORTVALIDATEMODEL")
   :tests (
    (:id "ALV-CAD-253-POS" :kind :positive :status :scenario :fixture "Workflow treats enabled validation as successful certification without checking generated log" :expect :finding)
    (:id "ALV-CAD-253-NEG" :kind :negative :status :scenario :fixture "Check validation log and required independent acceptance criteria" :expect :no-finding)
    (:id "ALV-CAD-253-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-254" :revision 1 :category :cad :volume :cad
   :title "IFC export includes hidden layers outside declared delivery scope"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "IFC export includes hidden layers outside declared delivery scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IFCEXPORTELEMENTSONOFFANDFROZENLAYER")
   :tests (
    (:id "ALV-CAD-254-POS" :kind :positive :status :scenario :fixture "Verified option on and excluded deliverable content exists on off or frozen layers" :expect :finding)
    (:id "ALV-CAD-254-NEG" :kind :negative :status :scenario :fixture "Disable option and verify selected deliverable scope or authorize hidden content" :expect :no-finding)
    (:id "ALV-CAD-254-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-255" :revision 1 :category :cad :volume :cad
   :title "STL export assumed to retain absolute positions despite positive-quadrant adjustment"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "STL export assumed to retain absolute positions despite positive-quadrant adjustment" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: STLPOSITIVEQUADRANT" "AutoLISP Spec 0.14.87 / Command Entry: STLOUT")
   :tests (
    (:id "ALV-CAD-255-POS" :kind :positive :status :scenario :fixture "Verified adjustment enabled and model contains negative coordinates needed downstream" :expect :finding)
    (:id "ALV-CAD-255-NEG" :kind :negative :status :scenario :fixture "Disable adjustment or record and apply verified translation" :expect :no-finding)
    (:id "ALV-CAD-255-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-256" :revision 1 :category :cad :volume :cad
   :title "IFC current faceting assumed to meet independent mesh tolerance"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "IFC current faceting assumed to meet independent mesh tolerance" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IFCEXPORTTESSELATION" "AutoLISP Spec 0.14.87 / System Variable Entry: FACETRES")
   :tests (
    (:id "ALV-CAD-256-POS" :kind :positive :status :scenario :fixture "Verified Current faceting and existing facets insufficient for required tolerance" :expect :finding)
    (:id "ALV-CAD-256-NEG" :kind :negative :status :scenario :fixture "Choose suitable verified faceting and measure output against required tolerance" :expect :no-finding)
    (:id "ALV-CAD-256-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-257" :revision 1 :category :cad :volume :cad
   :title "DGN import removes unused resources required by later drafting"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DGN import removes unused resources required by later drafting" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DGNIMPERASEUNUSEDRESOURCES")
   :tests (
    (:id "ALV-CAD-257-POS" :kind :positive :status :scenario :fixture "Erase unused enabled and unreferenced text style required by subsequent code" :expect :finding)
    (:id "ALV-CAD-257-NEG" :kind :negative :status :scenario :fixture "Disable erase or explicitly recreate required resource" :expect :no-finding)
    (:id "ALV-CAD-257-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-258" :revision 1 :category :cad :volume :cad
   :title "DGN imported colors assumed to remain indexed despite RGB conversion"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DGN imported colors assumed to remain indexed despite RGB conversion" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DGNIMPCONVERTDGNCOLORINDICESTOTRUECOLORS")
   :tests (
    (:id "ALV-CAD-258-POS" :kind :positive :status :scenario :fixture "True-color conversion on and downstream requires indexed color representation" :expect :finding)
    (:id "ALV-CAD-258-NEG" :kind :negative :status :scenario :fixture "Disable conversion or handle RGB color values" :expect :no-finding)
    (:id "ALV-CAD-258-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-259" :revision 1 :category :cad :volume :cad
   :title "DGN empty field replacement disagrees with downstream sentinel"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "DGN empty field replacement disagrees with downstream sentinel" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DGNIMPCONVERTEMPTYDATAFIELDSTOSPACES")
   :tests (
    (:id "ALV-CAD-259-POS" :kind :positive :status :scenario :fixture "Conversion off creates underscore while consumer tests space only" :expect :finding)
    (:id "ALV-CAD-259-NEG" :kind :negative :status :scenario :fixture "Use effective setting or recognize both documented sentinels" :expect :no-finding)
    (:id "ALV-CAD-259-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-260" :revision 1 :category :cad :volume :cad
   :title "Communicator preview representation required with background mode disabled"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Communicator preview representation required with background mode disabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTCATIAV5REPRESENTATION" "AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTSOLIDWORKSREPRESENTATION" "AutoLISP Spec 0.14.87 / System Variable Entry: COMMUNICATORBACKGROUNDMODE")
   :tests (
    (:id "ALV-CAD-260-POS" :kind :positive :status :scenario :fixture "Verified target CATIA V5 or SolidWorks preview requested but background mode off" :expect :finding)
    (:id "ALV-CAD-260-NEG" :kind :negative :status :scenario :fixture "Enable background mode and verify preview availability" :expect :no-finding)
    (:id "ALV-CAD-260-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-261" :revision 1 :category :cad :volume :cad
   :title "Communicator search path preference assumed effective in foreground import"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Communicator search path preference assumed effective in foreground import" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTCATIAV5SEARCHPATHSPREFERENCE" "AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTINVENTORSEARCHPATHSPREFERENCE" "AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTNXSEARCHPATHSPREFERENCE" "AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTSOLIDEDGESEARCHPATHSPREFERENCE" "AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTSOLIDWORKSSEARCHPATHSPREFERENCE" "AutoLISP Spec 0.14.87 / System Variable Entry: COMMUNICATORBACKGROUNDMODE")
   :tests (
    (:id "ALV-CAD-261-POS" :kind :positive :status :scenario :fixture "Verified applicable format preference set and background mode off; resolution depends on preference" :expect :finding)
    (:id "ALV-CAD-261-NEG" :kind :negative :status :scenario :fixture "Use verified background mode or explicitly resolve dependencies" :expect :no-finding)
    (:id "ALV-CAD-261-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-262" :revision 1 :category :cad :volume :cad
   :title "Communicator alternate search path list contains relative component"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :file-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Communicator alternate search path list contains relative component" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTCREOALTERNATESEARCHPATHS" "AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTINVENTORALTERNATESEARCHPATHS" "AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTNXALTERNATESEARCHPATHS" "AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTSOLIDEDGEALTERNATESEARCHPATHS" "AutoLISP Spec 0.14.87 / System Variable Entry: IMPORTSOLIDWORKSALTERNATESEARCHPATHS")
   :tests (
    (:id "ALV-CAD-262-POS" :kind :positive :status :scenario :fixture "Known literal list containing a relative path under verified absolute semicolon-separated contract" :expect :finding)
    (:id "ALV-CAD-262-NEG" :kind :negative :status :scenario :fixture "All nonempty entries fully qualified for target OS and separated by semicolons" :expect :no-finding)
    (:id "ALV-CAD-262-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-263" :revision 1 :category :cad :volume :cad
   :title "Autosave expected after view-only changes despite first-bit-only mode"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Autosave expected after view-only changes despite first-bit-only mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: AUTOSAVECHECKSONLYFIRSTBITDBMOD")
   :tests (
    (:id "ALV-CAD-263-POS" :kind :positive :status :scenario :fixture "Verified first-bit-only mode and only pan or zoom changed before relying on autosave" :expect :finding)
    (:id "ALV-CAD-263-NEG" :kind :negative :status :scenario :fixture "Explicit save for intended view changes or verified autosave mode covering them" :expect :no-finding)
    (:id "ALV-CAD-263-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-264" :revision 1 :category :cad :volume :cad
   :title "Automatic save file confused with last explicitly saved drawing"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Automatic save file confused with last explicitly saved drawing" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SAVEFILE" "AutoLISP Spec 0.14.87 / System Variable Entry: SAVENAME")
   :tests (
    (:id "ALV-CAD-264-POS" :kind :positive :status :scenario :fixture "Read SAVEFILE then treat as path of most recently saved drawing" :expect :finding)
    (:id "ALV-CAD-264-NEG" :kind :negative :status :scenario :fixture "Read SAVENAME for that purpose and validate output" :expect :no-finding)
    (:id "ALV-CAD-264-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-265" :revision 1 :category :cad :volume :cad
   :title "Experimental PDF PRC BRep export used for required reliable representation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Experimental PDF PRC BRep export used for required reliable representation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: PDFPRCEXPORT")
   :tests (
    (:id "ALV-CAD-265-POS" :kind :positive :status :scenario :fixture "Verified experimental BRep mode and project requires validated reliable output without checks" :expect :finding)
    (:id "ALV-CAD-265-NEG" :kind :negative :status :scenario :fixture "Use verified mesh mode when acceptable or validate BRep output independently" :expect :no-finding)
    (:id "ALV-CAD-265-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-266" :revision 1 :category :cad :volume :cad
   :title "IFC export geometry representation defeats required parametric editability"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "IFC export geometry representation defeats required parametric editability" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IFCEXPORTSUBTRACTOPENINGS" "AutoLISP Spec 0.14.87 / System Variable Entry: IFCEXPORTSWEPTSOLIDSASBREP")
   :tests (
    (:id "ALV-CAD-266-POS" :kind :positive :status :scenario :fixture "Verified pre-subtracted openings or BRep conversion and downstream requires corresponding editable semantic geometry" :expect :finding)
    (:id "ALV-CAD-266-NEG" :kind :negative :status :scenario :fixture "Preserve appropriate parametric representation or explicitly validate downstream editability" :expect :no-finding)
    (:id "ALV-CAD-266-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-097" :revision 1 :category :cmd :volume :cad
   :title "Second in-place reference edit started before ending active session"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :command-traces)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Second in-place reference edit started before ending active session" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: REFEDIT" "AutoLISP Spec 0.14.87 / Command Entry: -REFEDIT")
   :tests (
    (:id "ALV-CMD-097-POS" :kind :positive :status :scenario :fixture "Verified existing active REFEDIT session; attempt another reference edit without REFCLOSE" :expect :finding)
    (:id "ALV-CMD-097-NEG" :kind :negative :status :scenario :fixture "End first session successfully before editing another reference" :expect :no-finding)
    (:id "ALV-CMD-097-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-098" :revision 1 :category :cmd :volume :cad
   :title "In-place reference save writes source outside authorized scope"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :project-contracts :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "In-place reference save writes source outside authorized scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: REFCLOSE" "AutoLISP Spec 0.14.87 / Command Entry: REFEDIT" "AutoLISP Spec 0.14.87 / Command Entry: -REFEDIT")
   :tests (
    (:id "ALV-CMD-098-POS" :kind :positive :status :scenario :fixture "Verified editing external reference outside project write scope and REFCLOSE Save requested" :expect :finding)
    (:id "ALV-CMD-098-NEG" :kind :negative :status :scenario :fixture "Authorize source write or discard edits" :expect :no-finding)
    (:id "ALV-CMD-098-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-099" :revision 1 :category :cmd :volume :cad
   :title "Discarded working-set edits treated as persisted"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Discarded working-set edits treated as persisted" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: REFCLOSE")
   :tests (
    (:id "ALV-CMD-099-POS" :kind :positive :status :scenario :fixture "Successful REFCLOSE Discard followed by downstream requirement for the discarded change" :expect :finding)
    (:id "ALV-CMD-099-NEG" :kind :negative :status :scenario :fixture "Save authorized changes successfully or avoid relying on discarded edit" :expect :no-finding)
    (:id "ALV-CMD-099-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-100" :revision 1 :category :cmd :volume :cad
   :title "REFSET used outside in-place reference editing session"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "REFSET used outside in-place reference editing session" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: REFSET")
   :tests (
    (:id "ALV-CMD-100-POS" :kind :positive :status :scenario :fixture "Proven no active REFEDIT session and REFSET Add attempted" :expect :finding)
    (:id "ALV-CMD-100-NEG" :kind :negative :status :scenario :fixture "Begin verified reference-edit session and valid working set" :expect :no-finding)
    (:id "ALV-CMD-100-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-101" :revision 1 :category :cmd :volume :cad
   :title "Reference working-set addition widens source modification scope"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :project-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Reference working-set addition widens source modification scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: REFSET" "AutoLISP Spec 0.14.87 / Command Entry: REFCLOSE")
   :tests (
    (:id "ALV-CMD-101-POS" :kind :positive :status :scenario :fixture "REFSET Add includes host entity forbidden in external definition; working set saved" :expect :finding)
    (:id "ALV-CMD-101-NEG" :kind :negative :status :scenario :fixture "Check allowed working-set membership before save or discard" :expect :no-finding)
    (:id "ALV-CMD-101-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-102" :revision 1 :category :cmd :volume :cad
   :title "Existing attribute value assumed replaced by changed default after synchronization"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Existing attribute value assumed replaced by changed default after synchronization" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: ATTSYNC")
   :tests (
    (:id "ALV-CMD-102-POS" :kind :positive :status :scenario :fixture "Changed ATTDEF default, existing insert has old value; ATTSYNC and consumer assumes new default" :expect :finding)
    (:id "ALV-CMD-102-NEG" :kind :negative :status :scenario :fixture "Explicitly update existing values or limit assumption to new insertion" :expect :no-finding)
    (:id "ALV-CMD-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-103" :revision 1 :category :cmd :volume :cad
   :title "Attribute synchronization removes required per-reference formatting"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Attribute synchronization removes required per-reference formatting" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: ATTSYNC")
   :tests (
    (:id "ALV-CMD-103-POS" :kind :positive :status :scenario :fixture "Existing ATTEDIT formatting required by output and successful ATTSYNC removes it" :expect :finding)
    (:id "ALV-CMD-103-NEG" :kind :negative :status :scenario :fixture "Capture and restore required formatting or avoid synchronization" :expect :no-finding)
    (:id "ALV-CMD-103-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-104" :revision 1 :category :cmd :volume :cad
   :title "Attribute synchronization removes required extended data"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Attribute synchronization removes required extended data" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: ATTSYNC")
   :tests (
    (:id "ALV-CMD-104-POS" :kind :positive :status :scenario :fixture "Verified attributes carry required xdata and ATTSYNC deletes it under target contract" :expect :finding)
    (:id "ALV-CMD-104-NEG" :kind :negative :status :scenario :fixture "Preserve and restore verified xdata or avoid synchronization" :expect :no-finding)
    (:id "ALV-CMD-104-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-105" :revision 1 :category :cmd :volume :cad
   :title "Block-editor-only command invoked outside editor"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Block-editor-only command invoked outside editor" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BATTORDER" "AutoLISP Spec 0.14.87 / Command Entry: BPARAMETER" "AutoLISP Spec 0.14.87 / Command Entry: BTESTBLOCK" "AutoLISP Spec 0.14.87 / Command Entry: BACTION" "AutoLISP Spec 0.14.87 / Command Entry: BACTIONTOOL" "AutoLISP Spec 0.14.87 / Command Entry: BCPARAMETER" "AutoLISP Spec 0.14.87 / Command Entry: BCYCLEORDER" "AutoLISP Spec 0.14.87 / Command Entry: BTABLE" "AutoLISP Spec 0.14.87 / Command Entry: BCONSTRUCTION")
   :tests (
    (:id "ALV-CMD-105-POS" :kind :positive :status :scenario :fixture "Proven normal model-space context; invoke BPARAMETER with no BEDIT session" :expect :finding)
    (:id "ALV-CMD-105-NEG" :kind :negative :status :scenario :fixture "Invoke supported command in a verified Block Editor session" :expect :no-finding)
    (:id "ALV-CMD-105-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-106" :revision 1 :category :cmd :volume :cad
   :title "Dynamic block parameter assumed to change geometry without associated action"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dynamic block parameter assumed to change geometry without associated action" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BPARAMETER" "AutoLISP Spec 0.14.87 / Command Entry: BACTION" "AutoLISP Spec 0.14.87 / Command Entry: BACTIONTOOL")
   :tests (
    (:id "ALV-CMD-106-POS" :kind :positive :status :scenario :fixture "New parameter under verified action-based contract and no associated action; expect movement of entities" :expect :finding)
    (:id "ALV-CMD-106-NEG" :kind :negative :status :scenario :fixture "Associate suitable action to parameter and test behavior" :expect :no-finding)
    (:id "ALV-CMD-106-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-107" :revision 1 :category :cmd :volume :cad
   :title "Action command unavailable in action-bar mode"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :sysvar-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Action command unavailable in action-bar mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BACTIONSET" "AutoLISP Spec 0.14.87 / Command Entry: BASSOCIATE" "AutoLISP Spec 0.14.87 / Command Entry: BLOOKUPTABLE" "AutoLISP Spec 0.14.87 / System Variable Entry: BACTIONBARMODE")
   :tests (
    (:id "ALV-CMD-107-POS" :kind :positive :status :scenario :fixture "Verified BACTIONBARMODE 1 and active editor; invoke BACTIONSET" :expect :finding)
    (:id "ALV-CMD-107-NEG" :kind :negative :status :scenario :fixture "Use verified supported mode or appropriate alternative command" :expect :no-finding)
    (:id "ALV-CMD-107-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-108" :revision 1 :category :cmd :volume :cad
   :title "Construction geometry expected visible in block instances"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Construction geometry expected visible in block instances" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BCONSTRUCTION")
   :tests (
    (:id "ALV-CMD-108-POS" :kind :positive :status :scenario :fixture "Converted required visible geometry into construction geometry in block editor then expect it in inserted block" :expect :finding)
    (:id "ALV-CMD-108-NEG" :kind :negative :status :scenario :fixture "Keep required visible geometry normal or adjust output requirement" :expect :no-finding)
    (:id "ALV-CMD-108-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-109" :revision 1 :category :cmd :volume :cad
   :title "Block count assumed to include nested references"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Block count assumed to include nested references" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BCOUNT")
   :tests (
    (:id "ALV-CMD-109-POS" :kind :positive :status :scenario :fixture "Verified AutoCAD BCOUNT and nested blocks in required count set" :expect :finding)
    (:id "ALV-CMD-109-NEG" :kind :negative :status :scenario :fixture "Traverse nested definitions and reference multiplicity explicitly" :expect :no-finding)
    (:id "ALV-CMD-109-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-110" :revision 1 :category :cmd :volume :cad
   :title "Block count assumed to include associative-array instances"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Block count assumed to include associative-array instances" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BCOUNT")
   :tests (
    (:id "ALV-CMD-110-POS" :kind :positive :status :scenario :fixture "Verified AutoCAD BCOUNT with required blocks in associative arrays" :expect :finding)
    (:id "ALV-CMD-110-NEG" :kind :negative :status :scenario :fixture "Account for array multiplicity by separately verified enumeration" :expect :no-finding)
    (:id "ALV-CMD-110-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-111" :revision 1 :category :cmd :volume :cad
   :title "Global block replacement exceeds intended reference scope"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :project-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Global block replacement exceeds intended reference scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BLOCKREPLACE" "AutoLISP Spec 0.14.87 / Command Entry: -BLOCKREPLACE")
   :tests (
    (:id "ALV-CMD-111-POS" :kind :positive :status :scenario :fixture "Verified all-instance replacement with another instance outside authorized set" :expect :finding)
    (:id "ALV-CMD-111-NEG" :kind :negative :status :scenario :fixture "Use verified selected-instance branch or authorize entire replacement" :expect :no-finding)
    (:id "ALV-CMD-111-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-112" :revision 1 :category :cmd :volume :cad
   :title "Customized dynamic or parametric values assumed preserved by reset"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Customized dynamic or parametric values assumed preserved by reset" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: RESETBLOCK")
   :tests (
    (:id "ALV-CMD-112-POS" :kind :positive :status :scenario :fixture "Known nondefault reference property required after successful RESETBLOCK" :expect :finding)
    (:id "ALV-CMD-112-NEG" :kind :negative :status :scenario :fixture "Avoid reset or restore verified required property" :expect :no-finding)
    (:id "ALV-CMD-112-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-113" :revision 1 :category :cmd :volume :cad
   :title "MINSERT result assumed explodable"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "MINSERT result assumed explodable" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: MINSERT")
   :tests (
    (:id "ALV-CMD-113-POS" :kind :positive :status :scenario :fixture "Verified MINSERT result and subsequent operation requires exploding its block array" :expect :finding)
    (:id "ALV-CMD-113-NEG" :kind :negative :status :scenario :fixture "Use separately inserted explodable block references where appropriate" :expect :no-finding)
    (:id "ALV-CMD-113-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-114" :revision 1 :category :cmd :volume :cad
   :title "Annotative block passed to MINSERT despite incompatibility"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Annotative block passed to MINSERT despite incompatibility" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: MINSERT")
   :tests (
    (:id "ALV-CMD-114-POS" :kind :positive :status :scenario :fixture "Verified annotative block selected for MINSERT under target restriction" :expect :finding)
    (:id "ALV-CMD-114-NEG" :kind :negative :status :scenario :fixture "Use compatible nonannotative block or explicit individual insertions" :expect :no-finding)
    (:id "ALV-CMD-114-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-115" :revision 1 :category :cmd :volume :cad
   :title "Layout block update relies on renamed source drawing"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :file-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Layout block update relies on renamed source drawing" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: UPDATELAYOUTBLOCK" "AutoLISP Spec 0.14.87 / Command Entry: INSERTLAYOUT" "AutoLISP Spec 0.14.87 / Command Entry: -INSERTLAYOUT")
   :tests (
    (:id "ALV-CMD-115-POS" :kind :positive :status :scenario :fixture "Known source file renamed after INSERTLAYOUT and UPDATELAYOUTBLOCK requires original source name" :expect :finding)
    (:id "ALV-CMD-115-NEG" :kind :negative :status :scenario :fixture "Preserve original source name or recreate reference from new source" :expect :no-finding)
    (:id "ALV-CMD-115-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-116" :revision 1 :category :cmd :volume :cad
   :title "Layout merge removes empty source layouts still required downstream"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Layout merge removes empty source layouts still required downstream" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: LAYOUTMERGE" "AutoLISP Spec 0.14.87 / Command Entry: -LAYOUTMERGE")
   :tests (
    (:id "ALV-CMD-116-POS" :kind :positive :status :scenario :fixture "Verified Remove empty layouts option and later dependency on removed layout" :expect :finding)
    (:id "ALV-CMD-116-NEG" :kind :negative :status :scenario :fixture "Preserve source layouts or update dependent sheet and layout references" :expect :no-finding)
    (:id "ALV-CMD-116-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-117" :revision 1 :category :cmd :volume :cad
   :title "Layout creation exceeds documented drawing layout capacity"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Layout creation exceeds documented drawing layout capacity" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: LAYOUT")
   :tests (
    (:id "ALV-CMD-117-POS" :kind :positive :status :scenario :fixture "Verified target limit 255 and current count already 255; add layout" :expect :finding)
    (:id "ALV-CMD-117-NEG" :kind :negative :status :scenario :fixture "Prove count below verified target limit or split into another drawing" :expect :no-finding)
    (:id "ALV-CMD-117-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-118" :revision 1 :category :cmd :volume :cad
   :title "Data link writeback exceeds authorized external-file scope"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Data link writeback exceeds authorized external-file scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DATALINKUPDATE")
   :tests (
    (:id "ALV-CMD-118-POS" :kind :positive :status :scenario :fixture "Verified Write data link on spreadsheet outside allowed write set" :expect :finding)
    (:id "ALV-CMD-118-NEG" :kind :negative :status :scenario :fixture "Use verified drawing-update direction or authorize source write" :expect :no-finding)
    (:id "ALV-CMD-118-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-119" :revision 1 :category :cmd :volume :cad
   :title "All-data-links update exceeds intended link set"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :project-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "All-data-links update exceeds intended link set" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DATALINKUPDATE")
   :tests (
    (:id "ALV-CMD-119-POS" :kind :positive :status :scenario :fixture "Verified all-links branch with additional link excluded by project obligation" :expect :finding)
    (:id "ALV-CMD-119-NEG" :kind :negative :status :scenario :fixture "Select only authorized data links" :expect :no-finding)
    (:id "ALV-CMD-119-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-120" :revision 1 :category :cmd :volume :cad
   :title "All-document close exceeds declared document close scope"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "All-document close exceeds declared document close scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: CLOSEALL" "AutoLISP Spec 0.14.87 / Command Entry: CLOSEALLOTHER" "AutoLISP Spec 0.14.87 / Command Entry: WCLOSEALL")
   :tests (
    (:id "ALV-CMD-120-POS" :kind :positive :status :scenario :fixture "Known open unrelated document outside allowed close scope and CLOSEALLOTHER successful" :expect :finding)
    (:id "ALV-CMD-120-NEG" :kind :negative :status :scenario :fixture "Close only intended document or authorize all affected documents" :expect :no-finding)
    (:id "ALV-CMD-120-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-121" :revision 1 :category :cmd :volume :cad
   :title "Modified inactive documents discarded by unsaved close-all"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Modified inactive documents discarded by unsaved close-all" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: USAVE-CLOSEALL")
   :tests (
    (:id "ALV-CMD-121-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD USAVE-CLOSEALL and modified inactive drawing requiring persistence" :expect :finding)
    (:id "ALV-CMD-121-NEG" :kind :negative :status :scenario :fixture "Save required changes before invoking or use selective close" :expect :no-finding)
    (:id "ALV-CMD-121-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-122" :revision 1 :category :cmd :volume :cad
   :title "Active drawing assumed closed by unsaved close-all"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Active drawing assumed closed by unsaved close-all" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: USAVE-CLOSEALL")
   :tests (
    (:id "ALV-CMD-122-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD command preserves active drawing; subsequent external operation requires it closed" :expect :finding)
    (:id "ALV-CMD-122-NEG" :kind :negative :status :scenario :fixture "Explicitly close active drawing with verified save/discard intent" :expect :no-finding)
    (:id "ALV-CMD-122-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-123" :revision 1 :category :cmd :volume :cad
   :title "Hidden file tabs treated as closed documents"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Hidden file tabs treated as closed documents" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: FILETABCLOSE")
   :tests (
    (:id "ALV-CMD-123-POS" :kind :positive :status :scenario :fixture "FILETABCLOSE followed by operation requiring no open drawings" :expect :finding)
    (:id "ALV-CMD-123-NEG" :kind :negative :status :scenario :fixture "Use a verified actual document-close operation and check remaining documents" :expect :no-finding)
    (:id "ALV-CMD-123-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-124" :revision 1 :category :cmd :volume :cad
   :title "Partial drawing enumeration treated as complete drawing inventory"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Partial drawing enumeration treated as complete drawing inventory" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: PARTIALOPEN" "AutoLISP Spec 0.14.87 / Command Entry: OPEN" "AutoLISP Spec 0.14.87 / System Variable Entry: FULLOPEN")
   :tests (
    (:id "ALV-CMD-124-POS" :kind :positive :status :scenario :fixture "Verified partially open view or layers; selection inventory used as complete drawing result" :expect :finding)
    (:id "ALV-CMD-124-NEG" :kind :negative :status :scenario :fixture "Fully open drawing or restrict obligation to proven loaded subset" :expect :no-finding)
    (:id "ALV-CMD-124-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-125" :revision 1 :category :cmd :volume :cad
   :title "Bound named object looked up using original xref-dependent pipe name"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Bound named object looked up using original xref-dependent pipe name" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -XBIND" "AutoLISP Spec 0.14.87 / Command Entry: XBIND")
   :tests (
    (:id "ALV-CMD-125-POS" :kind :positive :status :scenario :fixture "Verified -XBIND of xrefname pipe symbolname and later lookup assumes identical pipe name" :expect :finding)
    (:id "ALV-CMD-125-NEG" :kind :negative :status :scenario :fixture "Resolve newly bound local name using verified naming contract" :expect :no-finding)
    (:id "ALV-CMD-125-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-126" :revision 1 :category :cmd :volume :cad
   :title "Unloaded reference assumed detached from dependency graph"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :file-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Unloaded reference assumed detached from dependency graph" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -XREF")
   :tests (
    (:id "ALV-CMD-126-POS" :kind :positive :status :scenario :fixture "Verified Unload branch and delivery logic excludes xref path as if Detach performed" :expect :finding)
    (:id "ALV-CMD-126-NEG" :kind :negative :status :scenario :fixture "Distinguish unloaded attachment from detached dependency" :expect :no-finding)
    (:id "ALV-CMD-126-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-127" :revision 1 :category :cmd :volume :cad
   :title "Externally referenced drawing opened for edit outside intended source scope"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :project-contracts :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Externally referenced drawing opened for edit outside intended source scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: XOPEN")
   :tests (
    (:id "ALV-CMD-127-POS" :kind :positive :status :scenario :fixture "Known selected xref outside authorized editing scope; XOPEN used to edit it" :expect :finding)
    (:id "ALV-CMD-127-NEG" :kind :negative :status :scenario :fixture "Open authorized source or isolated copy" :expect :no-finding)
    (:id "ALV-CMD-127-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-128" :revision 1 :category :cmd :volume :cad
   :title "Embedded OLE object assumed to update with source file"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :file-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Embedded OLE object assumed to update with source file" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: INSERTOBJ")
   :tests (
    (:id "ALV-CMD-128-POS" :kind :positive :status :scenario :fixture "Verified embedded rather than linked OLE object and source change required reflected" :expect :finding)
    (:id "ALV-CMD-128-NEG" :kind :negative :status :scenario :fixture "Use supported linked object and verify source availability" :expect :no-finding)
    (:id "ALV-CMD-128-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-129" :revision 1 :category :cmd :volume :cad
   :title "Mechanical component copy edit assumed to modify original definition"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Mechanical component copy edit assumed to modify original definition" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BMOPENCOPY")
   :tests (
    (:id "ALV-CMD-129-POS" :kind :positive :status :scenario :fixture "BMOPENCOPY creates separate drawing; changes made only in copy; original expected updated" :expect :finding)
    (:id "ALV-CMD-129-NEG" :kind :negative :status :scenario :fixture "Explicitly replace or update the intended component" :expect :no-finding)
    (:id "ALV-CMD-129-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-130" :revision 1 :category :cmd :volume :cad
   :title "Mechanical replacement crosses incompatible component types"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Mechanical replacement crosses incompatible component types" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BMREPLACE")
   :tests (
    (:id "ALV-CMD-130-POS" :kind :positive :status :scenario :fixture "Known mechanical block replaced with incompatible type under verified same-type restriction" :expect :finding)
    (:id "ALV-CMD-130-NEG" :kind :negative :status :scenario :fixture "Use verified same-type component or explicit conversion" :expect :no-finding)
    (:id "ALV-CMD-130-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-131" :revision 1 :category :cmd :volume :cad
   :title "Nested mechanical component dissolved without first dissolving parent"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Nested mechanical component dissolved without first dissolving parent" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BMDISSOLVE")
   :tests (
    (:id "ALV-CMD-131-POS" :kind :positive :status :scenario :fixture "Known lower-level component selected while parent remains" :expect :finding)
    (:id "ALV-CMD-131-NEG" :kind :negative :status :scenario :fixture "Dissolve authorized parent first or select first-level component" :expect :no-finding)
    (:id "ALV-CMD-131-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-132" :revision 1 :category :cmd :volume :cad
   :title "Localizing external component affects all instances despite single-instance intent"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Localizing external component affects all instances despite single-instance intent" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BMLOCALIZE")
   :tests (
    (:id "ALV-CMD-132-POS" :kind :positive :status :scenario :fixture "Known shared external component with another instance outside intended localization" :expect :finding)
    (:id "ALV-CMD-132-NEG" :kind :negative :status :scenario :fixture "Use unique component or authorize all instances" :expect :no-finding)
    (:id "ALV-CMD-132-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-133" :revision 1 :category :cmd :volume :cad
   :title "Component unlink assumed to heal opening"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Component unlink assumed to heal opening" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BMUNLINK")
   :tests (
    (:id "ALV-CMD-133-POS" :kind :positive :status :scenario :fixture "Verified BMUNLINK disconnects window insert while preserving wall opening; downstream requires closed wall" :expect :finding)
    (:id "ALV-CMD-133-NEG" :kind :negative :status :scenario :fixture "Explicitly heal opening with authorized geometry operation" :expect :no-finding)
    (:id "ALV-CMD-133-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-134" :revision 1 :category :cmd :volume :cad
   :title "Mechanical structure assumed preserved after conversion to plain drawing"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Mechanical structure assumed preserved after conversion to plain drawing" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BMUNMECH")
   :tests (
    (:id "ALV-CMD-134-POS" :kind :positive :status :scenario :fixture "Successful BMUNMECH and subsequent mechanical hierarchy traversal assumes same structure" :expect :finding)
    (:id "ALV-CMD-134-NEG" :kind :negative :status :scenario :fixture "Retain mechanical drawing or explicitly handle ordinary blocks and xrefs" :expect :no-finding)
    (:id "ALV-CMD-134-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-135" :revision 1 :category :cmd :volume :cad
   :title "Mechanical command result assumed legacy component while mechanical blocks enabled"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :sysvar-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Mechanical command result assumed legacy component while mechanical blocks enabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BMNEW" "AutoLISP Spec 0.14.87 / Command Entry: BMFORM" "AutoLISP Spec 0.14.87 / System Variable Entry: MECHANICALBLOCKS")
   :tests (
    (:id "ALV-CMD-135-POS" :kind :positive :status :scenario :fixture "Verified enabled setting and default BMNEW or BMFORM; consumer requires legacy component" :expect :finding)
    (:id "ALV-CMD-135-NEG" :kind :negative :status :scenario :fixture "Select supported explicit legacy mode where available or handle mechanical block result" :expect :no-finding)
    (:id "ALV-CMD-135-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-267" :revision 1 :category :cad :volume :cad
   :title "Block edit relies on automatic reassociation with service data disabled"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Block edit relies on automatic reassociation with service data disabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: BEDITASSOCMODE" "AutoLISP Spec 0.14.87 / Command Entry: BEDIT")
   :tests (
    (:id "ALV-CAD-267-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD mode off and external reference constraints required to reassociate automatically" :expect :finding)
    (:id "ALV-CAD-267-NEG" :kind :negative :status :scenario :fixture "Enable required service data or explicitly verify and repair associations" :expect :no-finding)
    (:id "ALV-CAD-267-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-268" :revision 1 :category :cad :volume :cad
   :title "View-only modifications assumed to trigger save prompt on close"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :project-contracts :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "View-only modifications assumed to trigger save prompt on close" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: CLOSECHECKSONLYFIRSTBITDBMOD")
   :tests (
    (:id "ALV-CAD-268-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD first-bit-only mode and required unsaved pan or zoom changes" :expect :finding)
    (:id "ALV-CAD-268-NEG" :kind :negative :status :scenario :fixture "Explicitly save intended view or use verified close-check mode" :expect :no-finding)
    (:id "ALV-CAD-268-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-269" :revision 1 :category :cad :volume :cad
   :title "Non-working-set entity modification attempted while reference edit lock active"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Non-working-set entity modification attempted while reference edit lock active" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: REFEDITLOCKNOTINWORKSET" "AutoLISP Spec 0.14.87 / Command Entry: REFEDIT")
   :tests (
    (:id "ALV-CAD-269-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD reference-edit lock enabled and target entity outside xref working set" :expect :finding)
    (:id "ALV-CAD-269-NEG" :kind :negative :status :scenario :fixture "End reference edit or perform permitted working-set operation" :expect :no-finding)
    (:id "ALV-CAD-269-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-270" :revision 1 :category :cad :volume :cad
   :title "Proxy graphical representation expected preserved while proxy graphics disabled"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Proxy graphical representation expected preserved while proxy graphics disabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: PROXYGRAPHICS")
   :tests (
    (:id "ALV-CAD-270-POS" :kind :positive :status :scenario :fixture "Known required proxy graphics saved with option off; recipient depends on saved proxy image" :expect :finding)
    (:id "ALV-CAD-270-NEG" :kind :negative :status :scenario :fixture "Enable verified proxy graphics output or deliver compatible native object representation" :expect :no-finding)
    (:id "ALV-CAD-270-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-271" :revision 1 :category :cad :volume :cad
   :title "Smart-block content sharing conflicts with declared non-disclosure policy"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness" "security") :waiver :policy
   :parameters ()
   :message "Smart-block content sharing conflicts with declared non-disclosure policy" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: BLOCKSDATACOLLECTION")
   :tests (
    (:id "ALV-CAD-271-POS" :kind :positive :status :scenario :fixture "Verified AutoCAD content sharing enabled with smart-block operation on restricted content" :expect :finding)
    (:id "ALV-CAD-271-NEG" :kind :negative :status :scenario :fixture "Disable verified sharing or authorize data collection for content" :expect :no-finding)
    (:id "ALV-CAD-271-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-272" :revision 1 :category :cad :volume :cad
   :title "Legacy DXF output assumed to retain source code page across measured dialects"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :file-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Legacy DXF output assumed to retain source code page across measured dialects" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DWGCODEPAGE")
   :tests (
    (:id "ALV-CAD-272-POS" :kind :positive :status :scenario :fixture "Verified measured AutoCAD 2022 and BricsCAD V27 legacy DXF with source page differing from system; consumer requires same source page" :expect :finding)
    (:id "ALV-CAD-272-NEG" :kind :negative :status :scenario :fixture "Check actual emitted code page and decode accordingly or use verified output encoding" :expect :no-finding)
    (:id "ALV-CAD-272-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-273" :revision 1 :category :cad :volume :cad
   :title "Modern DXF Unicode escape assumed decoded identically by measured dialects"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :file-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Modern DXF Unicode escape assumed decoded identically by measured dialects" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DWGCODEPAGE")
   :tests (
    (:id "ALV-CAD-273-POS" :kind :positive :status :scenario :fixture "Verified post-2007 DXF escape and measured BricsCAD V27 target; consumer assumes AutoCAD 2022 decoding behavior" :expect :finding)
    (:id "ALV-CAD-273-NEG" :kind :negative :status :scenario :fixture "Use verified target representation and test decoding" :expect :no-finding)
    (:id "ALV-CAD-273-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-274" :revision 1 :category :cad :volume :cad
   :title "Original selected entities assumed retained despite WBLOCK post-save mode"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :lifetimes :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Original selected entities assumed retained despite WBLOCK post-save mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: WBLOCKCREATEMODE" "AutoLISP Spec 0.14.87 / Command Entry: WBLOCK" "AutoLISP Spec 0.14.87 / Command Entry: -WBLOCK")
   :tests (
    (:id "ALV-CAD-274-POS" :kind :positive :status :scenario :fixture "Verified target mode removes or replaces originals after successful WBLOCK; later original entity identity required" :expect :finding)
    (:id "ALV-CAD-274-NEG" :kind :negative :status :scenario :fixture "Prove retain mode or reacquire valid resulting reference" :expect :no-finding)
    (:id "ALV-CAD-274-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-275" :revision 1 :category :cad :volume :cad
   :title "Reference bind relies on naming behavior inconsistent with effective BINDTYPE"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :command-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Reference bind relies on naming behavior inconsistent with effective BINDTYPE" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: BINDTYPE" "AutoLISP Spec 0.14.87 / Command Entry: -XREF" "AutoLISP Spec 0.14.87 / Command Entry: REFEDIT")
   :tests (
    (:id "ALV-CAD-275-POS" :kind :positive :status :scenario :fixture "Verified effective bind or edit-in-place naming contract differs from required local naming scheme" :expect :finding)
    (:id "ALV-CAD-275-NEG" :kind :negative :status :scenario :fixture "Select verified intended naming mode or resolve resulting names without assuming mode" :expect :no-finding)
    (:id "ALV-CAD-275-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-276" :revision 1 :category :cad :volume :cad
   :title "Demand-loaded xref copy mistaken for original file location"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Demand-loaded xref copy mistaken for original file location" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: XLOADCTL" "AutoLISP Spec 0.14.87 / System Variable Entry: XLOADPATH")
   :tests (
    (:id "ALV-CAD-276-POS" :kind :positive :status :scenario :fixture "Verified target demand-load mode opens temporary copy and downstream treats copy pathname as source" :expect :finding)
    (:id "ALV-CAD-276-NEG" :kind :negative :status :scenario :fixture "Resolve stored original reference path separately" :expect :no-finding)
    (:id "ALV-CAD-276-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-277" :revision 1 :category :cad :volume :cad
   :title "RegApp records assumed copied during reference load despite effective suppression"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "RegApp records assumed copied during reference load despite effective suppression" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: XREFREGAPPCTL")
   :tests (
    (:id "ALV-CAD-277-POS" :kind :positive :status :scenario :fixture "Verified target setting suppresses copying and consumer expects xref RegApp record in host" :expect :finding)
    (:id "ALV-CAD-277-NEG" :kind :negative :status :scenario :fixture "Verify record presence or register required application explicitly" :expect :no-finding)
    (:id "ALV-CAD-277-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-278" :revision 1 :category :cad :volume :cad
   :title "New reference path mode conflicts with declared portable delivery layout"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "New reference path mode conflicts with declared portable delivery layout" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: REFPATHTYPE" "AutoLISP Spec 0.14.87 / Command Entry: XATTACH" "AutoLISP Spec 0.14.87 / Command Entry: -XREF")
   :tests (
    (:id "ALV-CAD-278-POS" :kind :positive :status :scenario :fixture "Verified effective default stores absolute path while project relocation requires relative attachment paths; no explicit overriding trace" :expect :finding)
    (:id "ALV-CAD-278-NEG" :kind :negative :status :scenario :fixture "Select verified relative path mode or supply validated explicit portable reference path" :expect :no-finding)
    (:id "ALV-CAD-278-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-279" :revision 1 :category :cad :volume :cad
   :title "In-place edit attempted on referenced drawing that disallows it"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :command-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "In-place edit attempted on referenced drawing that disallows it" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: XEDIT" "AutoLISP Spec 0.14.87 / Command Entry: REFEDIT" "AutoLISP Spec 0.14.87 / Command Entry: -REFEDIT")
   :tests (
    (:id "ALV-CAD-279-POS" :kind :positive :status :scenario :fixture "Verify referenced source drawing has XEDIT disabling in-place edit; attempt REFEDIT" :expect :finding)
    (:id "ALV-CAD-279-NEG" :kind :negative :status :scenario :fixture "Prove source permits in-place editing or open separately with authorization" :expect :no-finding)
    (:id "ALV-CAD-279-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-280" :revision 1 :category :cad :volume :cad
   :title "New drawing assumed to use project template with empty default template path"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "New drawing assumed to use project template with empty default template path" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: BASEFILE" "AutoLISP Spec 0.14.87 / Command Entry: NEW" "AutoLISP Spec 0.14.87 / Command Entry: QNEW")
   :tests (
    (:id "ALV-CAD-280-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD BASEFILE empty and project requires specific template but code relies on built-in defaults" :expect :finding)
    (:id "ALV-CAD-280-NEG" :kind :negative :status :scenario :fixture "Supply or configure verified required template" :expect :no-finding)
    (:id "ALV-CAD-280-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-281" :revision 1 :category :cad :volume :cad
   :title "Automatic sheet-set backup outside permitted file-write scope"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Automatic sheet-set backup outside permitted file-write scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SHEETSETAUTOBACKUP" "AutoLISP Spec 0.14.87 / Command Entry: -OPENSHEETSET")
   :tests (
    (:id "ALV-CAD-281-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD automatic backup enabled and derived .ds$ sibling path outside allowed writes" :expect :finding)
    (:id "ALV-CAD-281-NEG" :kind :negative :status :scenario :fixture "Open authorized isolated copy or disable backup under verified project policy" :expect :no-finding)
    (:id "ALV-CAD-281-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-282" :revision 1 :category :cad :volume :cad
   :title "Modified 3D constraints consumed before model recalculation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Modified 3D constraints consumed before model recalculation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DMAUTOUPDATE" "AutoLISP Spec 0.14.87 / Command Entry: DMUPDATE")
   :tests (
    (:id "ALV-CAD-282-POS" :kind :positive :status :scenario :fixture "Verified automatic recalculation off; constraint change followed by geometry query needing updated model without DMUPDATE" :expect :finding)
    (:id "ALV-CAD-282-NEG" :kind :negative :status :scenario :fixture "Prove recalculation enabled or successfully DMUPDATE before querying" :expect :no-finding)
    (:id "ALV-CAD-282-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-283" :revision 1 :category :cad :volume :cad
   :title "Mechanical connection assumed constrained while connection parametrization disabled"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Mechanical connection assumed constrained while connection parametrization disabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: PARAMETRIZECONNECTIONS" "AutoLISP Spec 0.14.87 / Command Entry: BMCONNECT" "AutoLISP Spec 0.14.87 / Command Entry: BMCONVERT" "AutoLISP Spec 0.14.87 / Command Entry: BMINSERT")
   :tests (
    (:id "ALV-CAD-283-POS" :kind :positive :status :scenario :fixture "Verified applicable mode disabled and consumer relies on generated connection constraints" :expect :finding)
    (:id "ALV-CAD-283-NEG" :kind :negative :status :scenario :fixture "Enable effective mode or explicitly create and check required constraints" :expect :no-finding)
    (:id "ALV-CAD-283-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-284" :revision 1 :category :cad :volume :cad
   :title "Automatic connection healing changes other solids outside intended edit scope"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Automatic connection healing changes other solids outside intended edit scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: KEEPCONNECTIONS" "AutoLISP Spec 0.14.87 / Command Entry: TCONNECT" "AutoLISP Spec 0.14.87 / Command Entry: BIMUPDATETHICKNESS" "AutoLISP Spec 0.14.87 / Command Entry: BIMATTACHCOMPOSITION" "AutoLISP Spec 0.14.87 / Command Entry: BIMAUTOMATCH")
   :tests (
    (:id "ALV-CAD-284-POS" :kind :positive :status :scenario :fixture "Verified keep-connections mode on and affected solid interference or gap with unauthorized neighboring solid" :expect :finding)
    (:id "ALV-CAD-284-NEG" :kind :negative :status :scenario :fixture "Authorize affected solids or disable automatic healing and explicitly validate connections" :expect :no-finding)
    (:id "ALV-CAD-284-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-285" :revision 1 :category :cad :volume :cad
   :title "Configured polling interval assumed to check resources while corresponding notification disabled"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Configured polling interval assumed to check resources while corresponding notification disabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: XNOTIFYTIME" "AutoLISP Spec 0.14.87 / System Variable Entry: XREFNOTIFY" "AutoLISP Spec 0.14.87 / System Variable Entry: IMAGENOTIFY" "AutoLISP Spec 0.14.87 / System Variable Entry: PDFNOTIFY")
   :tests (
    (:id "ALV-CAD-285-POS" :kind :positive :status :scenario :fixture "Verified relevant notification off and application relies on interval to detect changes" :expect :finding)
    (:id "ALV-CAD-285-NEG" :kind :negative :status :scenario :fixture "Enable relevant check or independently inspect resource status" :expect :no-finding)
    (:id "ALV-CAD-285-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-286" :revision 1 :category :cad :volume :cad
   :title "Smart-block search initially includes existing references outside conversion intent"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Smart-block search initially includes existing references outside conversion intent" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: BSEARCHINCLUDEEXISTINGBLOCKS" "AutoLISP Spec 0.14.87 / Command Entry: BSEARCH")
   :tests (
    (:id "ALV-CAD-286-POS" :kind :positive :status :scenario :fixture "Verified selection default includes existing block instances and reviewed selection proven unchanged; some instances excluded by policy" :expect :finding)
    (:id "ALV-CAD-286-NEG" :kind :negative :status :scenario :fixture "Adjust reviewed selection to permitted entities before conversion" :expect :no-finding)
    (:id "ALV-CAD-286-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-136" :revision 1 :category :cmd :volume :cad
   :title "Global constraint deletion expands beyond intended entity set"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Global constraint deletion expands beyond intended entity set" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DELCONSTRAINT")
   :tests (
    (:id "ALV-CMD-136-POS" :kind :positive :status :scenario :fixture "Verified ALL option and existing constraints outside permitted modification set" :expect :finding)
    (:id "ALV-CMD-136-NEG" :kind :negative :status :scenario :fixture "Select intended entities only or explicitly authorize global deletion" :expect :no-finding)
    (:id "ALV-CMD-136-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-137" :revision 1 :category :cmd :volume :cad
   :title "Converted static block assumed to retain parametric behavior"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Converted static block assumed to retain parametric behavior" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DEPARAMETRIZE")
   :tests (
    (:id "ALV-CMD-137-POS" :kind :positive :status :scenario :fixture "Known successful deparametrization and consumer requires editable parametric operation" :expect :finding)
    (:id "ALV-CMD-137-NEG" :kind :negative :status :scenario :fixture "Keep parametric source or adjust downstream operation to static geometry" :expect :no-finding)
    (:id "ALV-CMD-137-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-138" :revision 1 :category :cmd :volume :cad
   :title "Command-line parameters invoked within unsupported AutoCAD Block Editor"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Command-line parameters invoked within unsupported AutoCAD Block Editor" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -PARAMETERS")
   :tests (
    (:id "ALV-CMD-138-POS" :kind :positive :status :scenario :fixture "Verified AutoCAD editor context rejects -PARAMETERS" :expect :finding)
    (:id "ALV-CMD-138-NEG" :kind :negative :status :scenario :fixture "Use verified supported context or alternative API" :expect :no-finding)
    (:id "ALV-CMD-138-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-139" :revision 1 :category :cmd :volume :cad
   :title "BricsCAD parameter Properties option supplied to AutoCAD prompt"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BricsCAD parameter Properties option supplied to AutoCAD prompt" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: -PARAMETERS")
   :tests (
    (:id "ALV-CMD-139-POS" :kind :positive :status :scenario :fixture "Verified AutoCAD target lacks Properties branch; trace attempts it to set bounds" :expect :finding)
    (:id "ALV-CMD-139-NEG" :kind :negative :status :scenario :fixture "Use supported target-specific alternative or select BricsCAD contract" :expect :no-finding)
    (:id "ALV-CMD-139-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-140" :revision 1 :category :cmd :volume :cad
   :title "Mechanical externalization writes outside authorized dependency directory"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :file-contracts :project-contracts :command-traces)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Mechanical externalization writes outside authorized dependency directory" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BMEXTERNALIZE")
   :tests (
    (:id "ALV-CMD-140-POS" :kind :positive :status :scenario :fixture "Verified output component file path outside write scope and externalization required" :expect :finding)
    (:id "ALV-CMD-140-NEG" :kind :negative :status :scenario :fixture "Set verified authorized output paths and validate dependency graph" :expect :no-finding)
    (:id "ALV-CMD-140-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-141" :revision 1 :category :cmd :volume :cad
   :title "BIM eccentricity applied to nonstructural solid"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BIM eccentricity applied to nonstructural solid" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMADDECCENTRICITY")
   :tests (
    (:id "ALV-CMD-141-POS" :kind :positive :status :scenario :fixture "Verified selected linear MEP solid not classified structural element; BIMADDECCENTRICITY attempted" :expect :finding)
    (:id "ALV-CMD-141-NEG" :kind :negative :status :scenario :fixture "Prove selected linear solid is a supported structural element" :expect :no-finding)
    (:id "ALV-CMD-141-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-142" :revision 1 :category :cmd :volume :cad
   :title "BIM profile path does not lie in required current UCS plane"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :geometry-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BIM profile path does not lie in required current UCS plane" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMAPPLYPROFILE")
   :tests (
    (:id "ALV-CMD-142-POS" :kind :positive :status :scenario :fixture "Verified path geometry outside current UCS XY plane for branch requiring planar path" :expect :finding)
    (:id "ALV-CMD-142-NEG" :kind :negative :status :scenario :fixture "Transform path or choose UCS so path lies in verified required plane" :expect :no-finding)
    (:id "ALV-CMD-142-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-143" :revision 1 :category :cmd :volume :cad
   :title "Automatic spatial attachment introduces unintended building or story"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :project-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Automatic spatial attachment introduces unintended building or story" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMATTACHSPATIALLOCATION")
   :tests (
    (:id "ALV-CMD-143-POS" :kind :positive :status :scenario :fixture "Verified automatic branch creates new building or story outside declared project spatial structure" :expect :finding)
    (:id "ALV-CMD-143-NEG" :kind :negative :status :scenario :fixture "Attach to existing approved space or authorize creation" :expect :no-finding)
    (:id "ALV-CMD-143-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-144" :revision 1 :category :cmd :volume :cad
   :title "Spatial location assumed retained after explicit unattach"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Spatial location assumed retained after explicit unattach" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMATTACHSPATIALLOCATION")
   :tests (
    (:id "ALV-CMD-144-POS" :kind :positive :status :scenario :fixture "Successful Unattach current location followed by code requiring prior assignment" :expect :finding)
    (:id "ALV-CMD-144-NEG" :kind :negative :status :scenario :fixture "Reattach verified intended location before use or preserve assignment" :expect :no-finding)
    (:id "ALV-CMD-144-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-145" :revision 1 :category :cmd :volume :cad
   :title "Bulk BIM property matching exceeds selected entity scope"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :project-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Bulk BIM property matching exceeds selected entity scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMAUTOMATCH")
   :tests (
    (:id "ALV-CMD-145-POS" :kind :positive :status :scenario :fixture "Verified matching branch applies to similar entities outside permitted property edit set" :expect :finding)
    (:id "ALV-CMD-145-NEG" :kind :negative :status :scenario :fixture "Restrict matching scope and review resulting set or authorize bulk changes" :expect :no-finding)
    (:id "ALV-CMD-145-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-146" :revision 1 :category :cmd :volume :cad
   :title "Axis-constrained single placement used for required oblique path"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :host-state :command-traces)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Axis-constrained single placement used for required oblique path" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMBEAM" "AutoLISP Spec 0.14.87 / Command Entry: BIMWALL")
   :tests (
    (:id "ALV-CMD-146-POS" :kind :positive :status :scenario :fixture "Verified single-beam or axis-constrained single-wall branch; requested segment oblique to current UCS axes" :expect :finding)
    (:id "ALV-CMD-146-NEG" :kind :negative :status :scenario :fixture "Choose verified unconstrained polyline or placement mode" :expect :no-finding)
    (:id "ALV-CMD-146-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-147" :revision 1 :category :cmd :volume :cad
   :title "Decomposed BIM composition consumed as original single solid"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Decomposed BIM composition consumed as original single solid" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMDECOMPOSE")
   :tests (
    (:id "ALV-CMD-147-POS" :kind :positive :status :scenario :fixture "Successful BIMDECOMPOSE groups separate plies into block; downstream expects original solid representation" :expect :finding)
    (:id "ALV-CMD-147-NEG" :kind :negative :status :scenario :fixture "Traverse resulting block and plies or retain original solid when required" :expect :no-finding)
    (:id "ALV-CMD-147-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-148" :revision 1 :category :cmd :volume :cad
   :title "Different flow cross-sections assumed connected without reducer"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Different flow cross-sections assumed connected without reducer" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMFLOWCONNECT")
   :tests (
    (:id "ALV-CMD-148-POS" :kind :positive :status :scenario :fixture "Verified differing cross-sections and automatic flow-connection branch inserts reducer; project requires no extra part" :expect :finding)
    (:id "ALV-CMD-148-NEG" :kind :negative :status :scenario :fixture "Select compatible cross-sections or explicitly accept reducer and inventory it" :expect :no-finding)
    (:id "ALV-CMD-148-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-149" :revision 1 :category :cmd :volume :cad
   :title "Noncoplanar flow connection assumed not to introduce extra connector"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Noncoplanar flow connection assumed not to introduce extra connector" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMFLOWCONNECT")
   :tests (
    (:id "ALV-CMD-149-POS" :kind :positive :status :scenario :fixture "Known noncoplanar flow segments and automatic connection; assembly requires exact component count without additional connectors" :expect :finding)
    (:id "ALV-CMD-149-NEG" :kind :negative :status :scenario :fixture "Use coplanar verified connection or account for generated components" :expect :no-finding)
    (:id "ALV-CMD-149-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-150" :revision 1 :category :cmd :volume :cad
   :title "Entire-drawing space inversion creates building elements outside declared selection"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :project-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Entire-drawing space inversion creates building elements outside declared selection" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMINVERTSPACES")
   :tests (
    (:id "ALV-CMD-150-POS" :kind :positive :status :scenario :fixture "Verified Entire drawing branch and additional input outside authorized generation scope" :expect :finding)
    (:id "ALV-CMD-150-NEG" :kind :negative :status :scenario :fixture "Select approved input entities and verify output scope" :expect :no-finding)
    (:id "ALV-CMD-150-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-151" :revision 1 :category :cmd :volume :cad
   :title "Detail parametrization invoked from project model instead of detail file"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Detail parametrization invoked from project model instead of detail file" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMPARAMETRIZEDETAIL")
   :tests (
    (:id "ALV-CMD-151-POS" :kind :positive :status :scenario :fixture "Verified active project drawing not a supported detail file; attempt BIMPARAMETRIZEDETAIL" :expect :finding)
    (:id "ALV-CMD-151-NEG" :kind :negative :status :scenario :fixture "Open verified detail file and operate there" :expect :no-finding)
    (:id "ALV-CMD-151-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-152" :revision 1 :category :cmd :volume :cad
   :title "Corner-detail propagation lacks three planar corner references"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Corner-detail propagation lacks three planar corner references" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMPROPAGATECORNER")
   :tests (
    (:id "ALV-CMD-152-POS" :kind :positive :status :scenario :fixture "Verified only two planar reference solids selected for corner detail" :expect :finding)
    (:id "ALV-CMD-152-NEG" :kind :negative :status :scenario :fixture "Select at least three supported planar reference solids forming corner" :expect :no-finding)
    (:id "ALV-CMD-152-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-153" :revision 1 :category :cmd :volume :cad
   :title "Planar detail propagation lacks required connected reference solids"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Planar detail propagation lacks required connected reference solids" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMPROPAGATEPLANAR")
   :tests (
    (:id "ALV-CMD-153-POS" :kind :positive :status :scenario :fixture "Verified only one planar reference where planar connection branch needs two or more" :expect :finding)
    (:id "ALV-CMD-153-NEG" :kind :negative :status :scenario :fixture "Select verified connected planar solids" :expect :no-finding)
    (:id "ALV-CMD-153-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-154" :revision 2 :category :cmd :volume :cad
   :title "Accepted propagation suggestions include locations outside authorized copy scope"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :project-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Accepted propagation suggestions include locations outside authorized copy scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMPROPAGATE" "AutoLISP Spec 0.14.87 / Command Entry: BIMPROPAGATEPATTERN" "AutoLISP Spec 0.14.87 / Command Entry: BIMPROPAGATECORNER" "AutoLISP Spec 0.14.87 / Command Entry: BIMPROPAGATEEDGES" "AutoLISP Spec 0.14.87 / Command Entry: BIMPROPAGATELINEAR" "AutoLISP Spec 0.14.87 / Command Entry: BIMPROPAGATEPLANAR")
   :tests (
    (:id "ALV-CMD-154-POS" :kind :positive :status :scenario :fixture "Verified suggestion or Entire drawing branch copies details to excluded location despite detail-only scope" :expect :finding)
    (:id "ALV-CMD-154-NEG" :kind :negative :status :scenario :fixture "Select approved search space and reject excluded suggestions; accept only authorized locations" :expect :no-finding)
    (:id "ALV-CMD-154-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-155" :revision 1 :category :cmd :volume :cad
   :title "Generated building assumed placed in original active document"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :file-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Generated building assumed placed in original active document" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMQUICKBUILDING")
   :tests (
    (:id "ALV-CMD-155-POS" :kind :positive :status :scenario :fixture "Successful BIMQUICKBUILDING creates separate drawing; consumer queries original document for generated walls" :expect :finding)
    (:id "ALV-CMD-155-NEG" :kind :negative :status :scenario :fixture "Resolve actual new document and perform intended query there" :expect :no-finding)
    (:id "ALV-CMD-155-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-156" :revision 1 :category :cmd :volume :cad
   :title "Recalculated linear axis assumed to preserve prior eccentricity"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Recalculated linear axis assumed to preserve prior eccentricity" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMRECALCULATEAXIS" "AutoLISP Spec 0.14.87 / Command Entry: BIMADDECCENTRICITY")
   :tests (
    (:id "ALV-CMD-156-POS" :kind :positive :status :scenario :fixture "Verified deliberately eccentric axis; BIMRECALCULATEAXIS repositions to centerline; downstream relies on eccentric reference" :expect :finding)
    (:id "ALV-CMD-156-NEG" :kind :negative :status :scenario :fixture "Avoid recalc or apply required eccentricity explicitly after recalc" :expect :no-finding)
    (:id "ALV-CMD-156-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-157" :revision 1 :category :cmd :volume :cad
   :title "Open boundary supplied for roof or slab closed-profile branch"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Open boundary supplied for roof or slab closed-profile branch" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMROOF" "AutoLISP Spec 0.14.87 / Command Entry: BIMSLAB")
   :tests (
    (:id "ALV-CMD-157-POS" :kind :positive :status :scenario :fixture "Known open polyline selected for closed boundary creation branch" :expect :finding)
    (:id "ALV-CMD-157-NEG" :kind :negative :status :scenario :fixture "Select verified closed contour" :expect :no-finding)
    (:id "ALV-CMD-157-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-158" :revision 1 :category :cmd :volume :cad
   :title "BIM section assumed World XY while current UCS rotated"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BIM section assumed World XY while current UCS rotated" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMSECTION")
   :tests (
    (:id "ALV-CMD-158-POS" :kind :positive :status :scenario :fixture "Verified rotated UCS and section created in its XY plane with negative Z view; downstream assumes WCS orientation" :expect :finding)
    (:id "ALV-CMD-158-NEG" :kind :negative :status :scenario :fixture "Choose WCS or transform expected section plane and direction" :expect :no-finding)
    (:id "ALV-CMD-158-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-159" :revision 1 :category :cmd :volume :cad
   :title "Section regeneration writes associated drawing outside allowed write scope"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :file-contracts :project-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Section regeneration writes associated drawing outside allowed write scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMSECTIONUPDATE")
   :tests (
    (:id "ALV-CMD-159-POS" :kind :positive :status :scenario :fixture "Verified existing section result file excluded from permitted outputs; successful update writes it" :expect :finding)
    (:id "ALV-CMD-159-NEG" :kind :negative :status :scenario :fixture "Generate into authorized section result path or authorize update" :expect :no-finding)
    (:id "ALV-CMD-159-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-160" :revision 1 :category :cmd :volume :cad
   :title "BIM space point not inside a verified enclosed region"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BIM space point not inside a verified enclosed region" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMSPACE")
   :tests (
    (:id "ALV-CMD-160-POS" :kind :positive :status :scenario :fixture "Proven gap in required boundary and point in unenclosed area for enclosed-space creation" :expect :finding)
    (:id "ALV-CMD-160-NEG" :kind :negative :status :scenario :fixture "Repair boundary or select verified enclosed region" :expect :no-finding)
    (:id "ALV-CMD-160-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-161" :revision 1 :category :cmd :volume :cad
   :title "Stair creation assumes planar distance supplies floor elevation difference"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Stair creation assumes planar distance supplies floor elevation difference" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMSTAIR")
   :tests (
    (:id "ALV-CMD-161-POS" :kind :positive :status :scenario :fixture "Verified intended positive stair height but start and end have equal Z under target coordinate convention" :expect :finding)
    (:id "ALV-CMD-161-NEG" :kind :negative :status :scenario :fixture "Supply verified elevation difference matching required height" :expect :no-finding)
    (:id "ALV-CMD-161-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-162" :revision 1 :category :cmd :volume :cad
   :title "Structural connection requested for noncoplanar profile axes"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Structural connection requested for noncoplanar profile axes" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMSTRUCTURALCONNECT")
   :tests (
    (:id "ALV-CMD-162-POS" :kind :positive :status :scenario :fixture "Known skew axes in selected structural solids; verified command requires coplanarity" :expect :finding)
    (:id "ALV-CMD-162-NEG" :kind :negative :status :scenario :fixture "Choose coplanar axes or supported alternative connection method" :expect :no-finding)
    (:id "ALV-CMD-162-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-163" :revision 1 :category :cmd :volume :cad
   :title "BIM tag or reassociation invoked outside section viewport context"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BIM tag or reassociation invoked outside section viewport context" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMTAG" "AutoLISP Spec 0.14.87 / Command Entry: BIMREASSOCIATE")
   :tests (
    (:id "ALV-CMD-163-POS" :kind :positive :status :scenario :fixture "Verified selected ordinary viewport not BIM section viewport; BIMTAG or BIMREASSOCIATE attempted" :expect :finding)
    (:id "ALV-CMD-163-NEG" :kind :negative :status :scenario :fixture "Select verified BIM section viewport" :expect :no-finding)
    (:id "ALV-CMD-163-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-164" :revision 1 :category :cmd :volume :cad
   :title "Manual-update BIM space assumed automatically recalculated"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Manual-update BIM space assumed automatically recalculated" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMUPDATESPACE")
   :tests (
    (:id "ALV-CMD-164-POS" :kind :positive :status :scenario :fixture "Known space Update method Manual and changed boundary; BIMUPDATESPACE followed by assumed refreshed quantity" :expect :finding)
    (:id "ALV-CMD-164-NEG" :kind :negative :status :scenario :fixture "Select verified Automatic update mode or explicitly recalculate by supported method" :expect :no-finding)
    (:id "ALV-CMD-164-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-165" :revision 1 :category :cmd :volume :cad
   :title "Parametric window creation uses open profile"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Parametric window creation uses open profile" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMWINDOWCREATE")
   :tests (
    (:id "ALV-CMD-165-POS" :kind :positive :status :scenario :fixture "Known open polyline selected under closed-profile contract" :expect :finding)
    (:id "ALV-CMD-165-NEG" :kind :negative :status :scenario :fixture "Provide verified closed entity or boundary" :expect :no-finding)
    (:id "ALV-CMD-165-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-166" :revision 1 :category :cmd :volume :cad
   :title "Changed opening definition assumed corrected without required update"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Changed opening definition assumed corrected without required update" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMWINDOWUPDATE")
   :tests (
    (:id "ALV-CMD-166-POS" :kind :positive :status :scenario :fixture "Verified automatic opening update failed and downstream relies on new geometry; no corrective update" :expect :finding)
    (:id "ALV-CMD-166-NEG" :kind :negative :status :scenario :fixture "Successfully run verified BIMWINDOWUPDATE or otherwise validate opening geometry" :expect :no-finding)
    (:id "ALV-CMD-166-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-167" :revision 1 :category :cmd :volume :cad
   :title "Generated analytical axes assumed identical to physical center axes"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Generated analytical axes assumed identical to physical center axes" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMANALYTICALMODEL")
   :tests (
    (:id "ALV-CMD-167-POS" :kind :positive :status :scenario :fixture "Verified automatic proposal moves axes within selected deviation, consumer requires exact physical axis geometry" :expect :finding)
    (:id "ALV-CMD-167-NEG" :kind :negative :status :scenario :fixture "Set verified appropriate deviation and validate exported axes against intended model" :expect :no-finding)
    (:id "ALV-CMD-167-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-168" :revision 1 :category :cmd :volume :cad
   :title "Variable-thickness composition assumed to have parallel opposing faces"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Variable-thickness composition assumed to have parallel opposing faces" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMSETREFERENCEFACE")
   :tests (
    (:id "ALV-CMD-168-POS" :kind :positive :status :scenario :fixture "Known variable thickness with nonparallel faces; reference-face downstream logic assumes parallel opposite" :expect :finding)
    (:id "ALV-CMD-168-NEG" :kind :negative :status :scenario :fixture "Use verified selected opposite face and actual thickness geometry" :expect :no-finding)
    (:id "ALV-CMD-168-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-169" :revision 1 :category :cmd :volume :cad
   :title "Untrusted script selected for BIM Python execution"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :taint :project-contracts :policy :file-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("security") :waiver :policy
   :parameters ()
   :message "Untrusted script selected for BIM Python execution" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMPYTHON")
   :tests (
    (:id "ALV-CMD-169-POS" :kind :positive :status :scenario :fixture "Verified BIMPYTHON runs chosen Python script from path controlled by untrusted input without approval" :expect :finding)
    (:id "ALV-CMD-169-NEG" :kind :negative :status :scenario :fixture "Use approved script identity and validated path or trusted selection" :expect :no-finding)
    (:id "ALV-CMD-169-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-170" :revision 1 :category :cmd :volume :cad
   :title "Automatic constraint result assumed geometric-only on BricsCAD"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Automatic constraint result assumed geometric-only on BricsCAD" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: AUTOCONSTRAIN")
   :tests (
    (:id "ALV-CMD-170-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD contract permits dimensional constraints; known input and tolerances generate a dimensional constraint inconsistent with geometric-only obligation" :expect :finding)
    (:id "ALV-CMD-170-NEG" :kind :negative :status :scenario :fixture "Select required geometric constraints explicitly or verify resulting set" :expect :no-finding)
    (:id "ALV-CMD-170-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-171" :revision 1 :category :cmd :volume :cad
   :title "Nonassociative selected dimension assumed converted to dynamic constraint"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Nonassociative selected dimension assumed converted to dynamic constraint" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DCCONVERT" "AutoLISP Spec 0.14.87 / Command Entry: DIMCONSTRAINT")
   :tests (
    (:id "ALV-CMD-171-POS" :kind :positive :status :scenario :fixture "Known nonassociative dimension filtered out in conversion branch; consumer expects constraint for every selection" :expect :finding)
    (:id "ALV-CMD-171-NEG" :kind :negative :status :scenario :fixture "Preselect associative dimensions or explicitly create missing constraints" :expect :no-finding)
    (:id "ALV-CMD-171-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-172" :revision 1 :category :cmd :volume :cad
   :title "Dimensional constraint mistaken for complete position lock"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dimensional constraint mistaken for complete position lock" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DCALIGNED" "AutoLISP Spec 0.14.87 / Command Entry: DCDIAMETER" "AutoLISP Spec 0.14.87 / Command Entry: DCRADIUS")
   :tests (
    (:id "ALV-CMD-172-POS" :kind :positive :status :scenario :fixture "Only aligned length or radius/diameter constrained; downstream requires fixed position or orientation" :expect :finding)
    (:id "ALV-CMD-172-NEG" :kind :negative :status :scenario :fixture "Apply and verify sufficient positional and orientation constraints" :expect :no-finding)
    (:id "ALV-CMD-172-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-173" :revision 1 :category :cmd :volume :cad
   :title "Hidden dimensional constraints treated as removed"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Hidden dimensional constraints treated as removed" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DCDISPLAY")
   :tests (
    (:id "ALV-CMD-173-POS" :kind :positive :status :scenario :fixture "Verified hide operation or initially hidden drawing constraints; downstream assumes entities unconstrained" :expect :finding)
    (:id "ALV-CMD-173-NEG" :kind :negative :status :scenario :fixture "Query actual constraint model or explicitly delete intended constraints" :expect :no-finding)
    (:id "ALV-CMD-173-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-174" :revision 1 :category :cmd :volume :cad
   :title "Horizontal or vertical constraint interpreted in wrong coordinate system"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Horizontal or vertical constraint interpreted in wrong coordinate system" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DCHORIZONTAL" "AutoLISP Spec 0.14.87 / Command Entry: DCVERTICAL" "AutoLISP Spec 0.14.87 / Command Entry: GCHORIZONTAL" "AutoLISP Spec 0.14.87 / Command Entry: GCVERTICAL")
   :tests (
    (:id "ALV-CMD-174-POS" :kind :positive :status :scenario :fixture "Verified rotated UCS and constraint direction defined relative to current axes, but downstream assumes WCS axis" :expect :finding)
    (:id "ALV-CMD-174-NEG" :kind :negative :status :scenario :fixture "Set and verify intended UCS or transform expected direction" :expect :no-finding)
    (:id "ALV-CMD-174-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-175" :revision 1 :category :cmd :volume :cad
   :title "Point-fixed entity assumed fully immovable"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Point-fixed entity assumed fully immovable" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: GCFIX")
   :tests (
    (:id "ALV-CMD-175-POS" :kind :positive :status :scenario :fixture "Verified point-only Fix branch; downstream assumes entity cannot rotate around point" :expect :finding)
    (:id "ALV-CMD-175-NEG" :kind :negative :status :scenario :fixture "Fix whole object or add verified remaining constraints" :expect :no-finding)
    (:id "ALV-CMD-175-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-176" :revision 1 :category :cmd :volume :cad
   :title "Equal constraint selection order changes protected entity size"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :command-traces :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Equal constraint selection order changes protected entity size" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: GCEQUAL")
   :tests (
    (:id "ALV-CMD-176-POS" :kind :positive :status :scenario :fixture "Verified first selection retained and later selected protected entity must resize to match" :expect :finding)
    (:id "ALV-CMD-176-NEG" :kind :negative :status :scenario :fixture "Select protected target first if appropriate or avoid unauthorized resize" :expect :no-finding)
    (:id "ALV-CMD-176-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-177" :revision 1 :category :cmd :volume :cad
   :title "Geometric constraint selection order moves protected reference"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :command-traces :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Geometric constraint selection order moves protected reference" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: GCPARALLEL" "AutoLISP Spec 0.14.87 / Command Entry: GCPERPENDICULAR" "AutoLISP Spec 0.14.87 / Command Entry: GCCONCENTRIC" "AutoLISP Spec 0.14.87 / Command Entry: GCCOLINEAR" "AutoLISP Spec 0.14.87 / Command Entry: GCSYMMETRIC" "AutoLISP Spec 0.14.87 / Command Entry: GCTANGENT")
   :tests (
    (:id "ALV-CMD-177-POS" :kind :positive :status :scenario :fixture "Verified branch fixes first entity and adjusts second; protected second entity requires movement to satisfy relation" :expect :finding)
    (:id "ALV-CMD-177-NEG" :kind :negative :status :scenario :fixture "Choose supported ordering keeping protected reference fixed or authorize adjustment" :expect :no-finding)
    (:id "ALV-CMD-177-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-178" :revision 1 :category :cmd :volume :cad
   :title "Perpendicular constraint assumed to force intersection"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Perpendicular constraint assumed to force intersection" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: GCPERPENDICULAR")
   :tests (
    (:id "ALV-CMD-178-POS" :kind :positive :status :scenario :fixture "Verified perpendicular nonintersecting lines; consumer requires shared intersection" :expect :finding)
    (:id "ALV-CMD-178-NEG" :kind :negative :status :scenario :fixture "Add and verify coincidence or intersection requirement" :expect :no-finding)
    (:id "ALV-CMD-178-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-179" :revision 1 :category :cmd :volume :cad
   :title "Curve extension constraint assumed contact within finite geometry"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Curve extension constraint assumed contact within finite geometry" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: GCTANGENT" "AutoLISP Spec 0.14.87 / Command Entry: GCCOINCIDENT")
   :tests (
    (:id "ALV-CMD-179-POS" :kind :positive :status :scenario :fixture "Verified constraint satisfied on extension outside actual segment and consumer requires physical contact" :expect :finding)
    (:id "ALV-CMD-179-NEG" :kind :negative :status :scenario :fixture "Verify finite-curve containment of contact point" :expect :no-finding)
    (:id "ALV-CMD-179-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-180" :revision 1 :category :cmd :volume :cad
   :title "Smooth constraint modifies protected adjoining curve"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Smooth constraint modifies protected adjoining curve" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: GCSMOOTH")
   :tests (
    (:id "ALV-CMD-180-POS" :kind :positive :status :scenario :fixture "Verified second selected curve must stretch to achieve continuity and endpoint coincidence despite preservation obligation" :expect :finding)
    (:id "ALV-CMD-180-NEG" :kind :negative :status :scenario :fixture "Choose permitted order or authorize adjustment and check geometry" :expect :no-finding)
    (:id "ALV-CMD-180-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-181" :revision 1 :category :cmd :volume :cad
   :title "3D concentric constraint supplied noncircular subentities"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "3D concentric constraint supplied noncircular subentities" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DMCONCENTRIC3D")
   :tests (
    (:id "ALV-CMD-181-POS" :kind :positive :status :scenario :fixture "Known planar rectangular face without circular domain selected" :expect :finding)
    (:id "ALV-CMD-181-NEG" :kind :negative :status :scenario :fixture "Select supported circular surface or circular edge" :expect :no-finding)
    (:id "ALV-CMD-181-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-182" :revision 1 :category :cmd :volume :cad
   :title "Fixed 3D edge assumed to prevent adjacent face rotation"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Fixed 3D edge assumed to prevent adjacent face rotation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DMFIX3D")
   :tests (
    (:id "ALV-CMD-182-POS" :kind :positive :status :scenario :fixture "Verified fixed-edge branch only prevents edge movement, downstream assumes adjacent faces cannot rotate" :expect :finding)
    (:id "ALV-CMD-182-NEG" :kind :negative :status :scenario :fixture "Fix required face or whole solid and verify remaining degrees of freedom" :expect :no-finding)
    (:id "ALV-CMD-182-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-183" :revision 1 :category :cmd :volume :cad
   :title "3D path constraint value assumed arc-length distance rather than curve parameter"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "3D path constraint value assumed arc-length distance rather than curve parameter" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DMPATH3D")
   :tests (
    (:id "ALV-CMD-183-POS" :kind :positive :status :scenario :fixture "Verified non-unit-speed path and supplied physical distance used as curve parameter" :expect :finding)
    (:id "ALV-CMD-183-NEG" :kind :negative :status :scenario :fixture "Convert using verified parameterization or select parameter directly" :expect :no-finding)
    (:id "ALV-CMD-183-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-184" :revision 1 :category :cmd :volume :cad
   :title "Torus tube radius confused with rotation radius"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :command-traces)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Torus tube radius confused with rotation radius" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DMRADIUS3D")
   :tests (
    (:id "ALV-CMD-184-POS" :kind :positive :status :scenario :fixture "Verified torus radius branch selects rotation radius while downstream requires tube radius" :expect :finding)
    (:id "ALV-CMD-184-NEG" :kind :negative :status :scenario :fixture "Use verified Tube radius branch for corresponding dimension" :expect :no-finding)
    (:id "ALV-CMD-184-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-185" :revision 1 :category :cmd :volume :cad
   :title "Rigid-set member assumed independently movable relative to other members"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Rigid-set member assumed independently movable relative to other members" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DMRIGIDSET3D")
   :tests (
    (:id "ALV-CMD-185-POS" :kind :positive :status :scenario :fixture "Verified rigid-set membership and requested relative move while set retained" :expect :finding)
    (:id "ALV-CMD-185-NEG" :kind :negative :status :scenario :fixture "Modify rigid membership or move entire set consistently" :expect :no-finding)
    (:id "ALV-CMD-185-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-186" :revision 1 :category :cmd :volume :cad
   :title "Case-folded feature group name fails exact case-sensitive lookup"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :abstract-values :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Case-folded feature group name fails exact case-sensitive lookup" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DMGROUP")
   :tests (
    (:id "ALV-CMD-186-POS" :kind :positive :status :scenario :fixture "Known DMGROUP name mixed case; lookup folds case despite exact name contract" :expect :finding)
    (:id "ALV-CMD-186-NEG" :kind :negative :status :scenario :fixture "Preserve exact feature group identifier" :expect :no-finding)
    (:id "ALV-CMD-186-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-187" :revision 1 :category :cmd :volume :cad
   :title "All edges of selected face used despite specific edge intent"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :selection-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "All edges of selected face used despite specific edge intent" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DMSELECTEDGES")
   :tests (
    (:id "ALV-CMD-187-POS" :kind :positive :status :scenario :fixture "Verified DMSELECTEDGES selects additional edges and downstream edits all despite single-edge scope" :expect :finding)
    (:id "ALV-CMD-187-NEG" :kind :negative :status :scenario :fixture "Filter resulting edge selection or explicitly select intended edge" :expect :no-finding)
    (:id "ALV-CMD-187-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-188" :revision 1 :category :cmd :volume :cad
   :title "Topology simplification invalidates cached edge or vertex identity"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts :lifetimes :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Topology simplification invalidates cached edge or vertex identity" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DMSIMPLIFY" "AutoLISP Spec 0.14.87 / Command Entry: DMSIMPLIFYALL")
   :tests (
    (:id "ALV-CMD-188-POS" :kind :positive :status :scenario :fixture "Verified chosen simplification removes cached edge and subsequent reference used as still valid" :expect :finding)
    (:id "ALV-CMD-188-NEG" :kind :negative :status :scenario :fixture "Reacquire subentity after simplification and verify identity" :expect :no-finding)
    (:id "ALV-CMD-188-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-189" :revision 1 :category :cmd :volume :cad
   :title "Simplification tolerance exceeds explicit allowable geometric deviation"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Simplification tolerance exceeds explicit allowable geometric deviation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DMSIMPLIFY" "AutoLISP Spec 0.14.87 / Command Entry: DMSIMPLIFYALL")
   :tests (
    (:id "ALV-CMD-189-POS" :kind :positive :status :scenario :fixture "Verified custom simplification tolerance incompatible with required tolerance budget" :expect :finding)
    (:id "ALV-CMD-189-NEG" :kind :negative :status :scenario :fixture "Use bounded verified tolerance and validate resulting geometry" :expect :no-finding)
    (:id "ALV-CMD-189-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-190" :revision 1 :category :cmd :volume :cad
   :title "Stitch result assumed solid despite nonwatertight boundary"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Stitch result assumed solid despite nonwatertight boundary" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DMSTITCH")
   :tests (
    (:id "ALV-CMD-190-POS" :kind :positive :status :scenario :fixture "Known open boundary and verified surface result possible; consumer expects volumetric solid" :expect :finding)
    (:id "ALV-CMD-190-NEG" :kind :negative :status :scenario :fixture "Check closed watertight boundary and resulting entity type" :expect :no-finding)
    (:id "ALV-CMD-190-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-191" :revision 1 :category :cmd :volume :cad
   :title "Stitch issues ignored before accepting valid geometry"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Stitch issues ignored before accepting valid geometry" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DMSTITCH")
   :tests (
    (:id "ALV-CMD-191-POS" :kind :positive :status :scenario :fixture "Verified validation reports free or nonmanifold edges; project treats completion as proof model valid" :expect :finding)
    (:id "ALV-CMD-191-NEG" :kind :negative :status :scenario :fixture "Inspect geometry validation and reject unacceptable issues" :expect :no-finding)
    (:id "ALV-CMD-191-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-192" :revision 1 :category :cmd :volume :cad
   :title "Wire thickening value interpreted as diameter despite sweep radius semantics"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Wire thickening value interpreted as diameter despite sweep radius semantics" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DMTHICKEN")
   :tests (
    (:id "ALV-CMD-192-POS" :kind :positive :status :scenario :fixture "Verified wire branch sweeps circle using supplied radius; value was intended as diameter" :expect :finding)
    (:id "ALV-CMD-192-NEG" :kind :negative :status :scenario :fixture "Pass verified radius half required diameter" :expect :no-finding)
    (:id "ALV-CMD-192-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-193" :revision 1 :category :cmd :volume :cad
   :title "Twist continuity selection below declared transition requirement"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Twist continuity selection below declared transition requirement" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: DMTWIST")
   :tests (
    (:id "ALV-CMD-193-POS" :kind :positive :status :scenario :fixture "Verified G0 transition chosen when project requires G2 at interface" :expect :finding)
    (:id "ALV-CMD-193-NEG" :kind :negative :status :scenario :fixture "Choose verified appropriate continuity mode and check resulting boundary" :expect :no-finding)
    (:id "ALV-CMD-193-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-194" :revision 1 :category :cmd :volume :cad
   :title "Weld symbol retrieval assumes property-free weld body has symbol data"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Weld symbol retrieval assumes property-free weld body has symbol data" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BMWELDSYMRETRIEVE")
   :tests (
    (:id "ALV-CMD-194-POS" :kind :positive :status :scenario :fixture "Verified weld body lacks Add weld symbol properties data and query expects symbols" :expect :finding)
    (:id "ALV-CMD-194-NEG" :kind :negative :status :scenario :fixture "Create verified symbol properties or attach required annotations explicitly" :expect :no-finding)
    (:id "ALV-CMD-194-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-195" :revision 1 :category :cmd :volume :cad
   :title "Exploded-view direction treated as already local despite WCS conversion"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :host-state)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Exploded-view direction treated as already local despite WCS conversion" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BMEXPLODECONFIG")
   :tests (
    (:id "ALV-CMD-195-POS" :kind :positive :status :scenario :fixture "Verified rotated part and local vector supplied as WCS vector when command converts WCS to local" :expect :finding)
    (:id "ALV-CMD-195-NEG" :kind :negative :status :scenario :fixture "Convert local direction to WCS input or use verified branch" :expect :no-finding)
    (:id "ALV-CMD-195-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-196" :revision 1 :category :cmd :volume :cad
   :title "Exploded-view steps assumed persisted without save and close"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Exploded-view steps assumed persisted without save and close" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BMEXPLODESTEPEDIT")
   :tests (
    (:id "ALV-CMD-196-POS" :kind :positive :status :scenario :fixture "Verified steps modified and editor discarded or not saved; consumer uses persisted new steps" :expect :finding)
    (:id "ALV-CMD-196-NEG" :kind :negative :status :scenario :fixture "Save authorized changes using verified BCLOSE branch" :expect :no-finding)
    (:id "ALV-CMD-196-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-197" :revision 1 :category :cmd :volume :cad
   :title "Sheet-metal assembly export report assumed proof every part was exported"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :file-contracts :project-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Sheet-metal assembly export report assumed proof every part was exported" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMASSEMBLYEXPORT")
   :tests (
    (:id "ALV-CMD-197-POS" :kind :positive :status :scenario :fixture "Known report contains poor sheet-metal or unprocessed solid; caller treats report existence as complete DXF delivery" :expect :finding)
    (:id "ALV-CMD-197-NEG" :kind :negative :status :scenario :fixture "Validate report status and expected per-part output before declaring delivery complete" :expect :no-finding)
    (:id "ALV-CMD-197-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-198" :revision 1 :category :cmd :volume :cad
   :title "Assembly sheet-metal export uses unauthorized output tree"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Assembly sheet-metal export uses unauthorized output tree" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMASSEMBLYEXPORT")
   :tests (
    (:id "ALV-CMD-198-POS" :kind :positive :status :scenario :fixture "Verified output folder produces DXF and HTML report outside authorized write root" :expect :finding)
    (:id "ALV-CMD-198-NEG" :kind :negative :status :scenario :fixture "Set authorized output directory and verify derived files stay within allowed scope" :expect :no-finding)
    (:id "ALV-CMD-198-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-199" :revision 1 :category :cmd :volume :cad
   :title "Associative bead assumed independent of defining profile edits"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Associative bead assumed independent of defining profile edits" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMBEAD")
   :tests (
    (:id "ALV-CMD-199-POS" :kind :positive :status :scenario :fixture "Verified bead created associatively and defining profile changed; caller assumes original bead geometry stable" :expect :finding)
    (:id "ALV-CMD-199-NEG" :kind :negative :status :scenario :fixture "Preserve defining profile or account for associative changes" :expect :no-finding)
    (:id "ALV-CMD-199-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-200" :revision 1 :category :cmd :volume :cad
   :title "Entire-model sheet-metal bend conversion exceeds authorized edges"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Entire-model sheet-metal bend conversion exceeds authorized edges" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMBEND")
   :tests (
    (:id "ALV-CMD-200-POS" :kind :positive :status :scenario :fixture "Verified Entire Model branch affects qualifying edges beyond selected target flange" :expect :finding)
    (:id "ALV-CMD-200-NEG" :kind :negative :status :scenario :fixture "Select authorized edges or permit model-wide conversion" :expect :no-finding)
    (:id "ALV-CMD-200-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-201" :revision 1 :category :cmd :volume :cad
   :title "Solid conversion assumed to recognize all sheet-metal features without checking"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Solid conversion assumed to recognize all sheet-metal features without checking" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMCONVERT")
   :tests (
    (:id "ALV-CMD-201-POS" :kind :positive :status :scenario :fixture "Verified SMCONVERT input includes unrecognized required feature and downstream assumes complete feature recognition" :expect :finding)
    (:id "ALV-CMD-201-NEG" :kind :negative :status :scenario :fixture "Inspect resulting feature set and explicitly recognize or repair missing feature" :expect :no-finding)
    (:id "ALV-CMD-201-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-202" :revision 1 :category :cmd :volume :cad
   :title "Deleting flange assumed not to affect adjacent bend features"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Deleting flange assumed not to affect adjacent bend features" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMDELETE")
   :tests (
    (:id "ALV-CMD-202-POS" :kind :positive :status :scenario :fixture "Verified selected flange deletion removes adjacent bends and extends nearby flanges, contrary to required preservation" :expect :finding)
    (:id "ALV-CMD-202-NEG" :kind :negative :status :scenario :fixture "Authorize affected features or use operation preserving required neighbor geometry" :expect :no-finding)
    (:id "ALV-CMD-202-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-203" :revision 1 :category :cmd :volume :cad
   :title "Dissolved sheet-metal feature assumed still present in mechanical model"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Dissolved sheet-metal feature assumed still present in mechanical model" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMDISSOLVE")
   :tests (
    (:id "ALV-CMD-203-POS" :kind :positive :status :scenario :fixture "Verified SMDISSOLVE removes feature semantics; subsequent operation requires original feature" :expect :finding)
    (:id "ALV-CMD-203-NEG" :kind :negative :status :scenario :fixture "Retain original feature or re-recognize and verify new feature" :expect :no-finding)
    (:id "ALV-CMD-203-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-204" :revision 1 :category :cmd :volume :cad
   :title "Original composite sheet-metal feature used after decomposition removes it"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :object-contracts :lifetimes :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Original composite sheet-metal feature used after decomposition removes it" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMEXPLODE")
   :tests (
    (:id "ALV-CMD-204-POS" :kind :positive :status :scenario :fixture "Known original form decomposed into primitive flanges and bends; original identifier still required" :expect :finding)
    (:id "ALV-CMD-204-NEG" :kind :negative :status :scenario :fixture "Resolve resulting primitives or retain independent original" :expect :no-finding)
    (:id "ALV-CMD-204-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-205" :revision 1 :category :cmd :volume :cad
   :title "OSM output units assumed equal drawing units without conversion"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :sysvar-contracts :host-state :file-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "OSM output units assumed equal drawing units without conversion" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMEXPORTOSM" "AutoLISP Spec 0.14.87 / System Variable Entry: MEASUREMENT" "AutoLISP Spec 0.14.87 / System Variable Entry: INSUNITS")
   :tests (
    (:id "ALV-CMD-205-POS" :kind :positive :status :scenario :fixture "Verified MEASUREMENT selects mm or inch output and INSUNITS scaled source; consumer reads numbers as original drawing-unit values" :expect :finding)
    (:id "ALV-CMD-205-NEG" :kind :negative :status :scenario :fixture "Read actual OSM output units and convert to expected units" :expect :no-finding)
    (:id "ALV-CMD-205-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-206" :revision 1 :category :cmd :volume :cad
   :title "Sheet-metal extrusion selected polyline is nonplanar"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Sheet-metal extrusion selected polyline is nonplanar" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMEXTRUDE")
   :tests (
    (:id "ALV-CMD-206-POS" :kind :positive :status :scenario :fixture "Verified nonplanar 3D polyline supplied to planar-profile branch" :expect :finding)
    (:id "ALV-CMD-206-NEG" :kind :negative :status :scenario :fixture "Provide verified planar polyline" :expect :no-finding)
    (:id "ALV-CMD-206-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-207" :revision 1 :category :cmd :volume :cad
   :title "Sheet-metal flange creation supplied open contour"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Sheet-metal flange creation supplied open contour" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMFLANGE" "AutoLISP Spec 0.14.87 / Command Entry: SMFLANGECONTOUR")
   :tests (
    (:id "ALV-CMD-207-POS" :kind :positive :status :scenario :fixture "Known open curve where closed planar profile or closed contour is required" :expect :finding)
    (:id "ALV-CMD-207-NEG" :kind :negative :status :scenario :fixture "Select supported closed contour" :expect :no-finding)
    (:id "ALV-CMD-207-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-208" :revision 1 :category :cmd :volume :cad
   :title "Flange connection selected broad faces instead of thickness faces"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Flange connection selected broad faces instead of thickness faces" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMFLANGECONNECT")
   :tests (
    (:id "ALV-CMD-208-POS" :kind :positive :status :scenario :fixture "Verified selection of broad flange faces when command expects planar thickness faces" :expect :finding)
    (:id "ALV-CMD-208-NEG" :kind :negative :status :scenario :fixture "Select verified planar thickness faces" :expect :no-finding)
    (:id "ALV-CMD-208-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-209" :revision 1 :category :cmd :volume :cad
   :title "Flange reference-side flip unexpectedly shifts geometry by thickness"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Flange reference-side flip unexpectedly shifts geometry by thickness" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMFLIP")
   :tests (
    (:id "ALV-CMD-209-POS" :kind :positive :status :scenario :fixture "Verified shift-enabled branch and project requires fixed absolute flange coordinates" :expect :finding)
    (:id "ALV-CMD-209-NEG" :kind :negative :status :scenario :fixture "Use reference-side-only branch or validate allowed displacement" :expect :no-finding)
    (:id "ALV-CMD-209-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-210" :revision 1 :category :cmd :volume :cad
   :title "Sheet-metal loft expects noncoplanar profiles but curves coplanar"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Sheet-metal loft expects noncoplanar profiles but curves coplanar" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMLOFT")
   :tests (
    (:id "ALV-CMD-210-POS" :kind :positive :status :scenario :fixture "Known two coplanar curves selected under noncoplanar profile contract" :expect :finding)
    (:id "ALV-CMD-210-NEG" :kind :negative :status :scenario :fixture "Provide verified noncoplanar curves or appropriate planar flange operation" :expect :no-finding)
    (:id "ALV-CMD-210-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-211" :revision 1 :category :cmd :volume :cad
   :title "Automatic sheet-metal parametrization assumed complete despite missing feature set"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Automatic sheet-metal parametrization assumed complete despite missing feature set" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMPARAMETRIZE")
   :tests (
    (:id "ALV-CMD-211-POS" :kind :positive :status :scenario :fixture "Verified missing bend/junction/relief features and actual required constraint absent from result; caller assumes complete parametrization" :expect :finding)
    (:id "ALV-CMD-211-NEG" :kind :negative :status :scenario :fixture "Verify required feature and constraint sets and supply missing constraints" :expect :no-finding)
    (:id "ALV-CMD-211-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-212" :revision 1 :category :cmd :volume :cad
   :title "Global sheet-metal repair exceeds intended feature repair scope"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Global sheet-metal repair exceeds intended feature repair scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMREPAIR")
   :tests (
    (:id "ALV-CMD-212-POS" :kind :positive :status :scenario :fixture "Verified global repair branch affects another feature outside allowed modification set" :expect :finding)
    (:id "ALV-CMD-212-NEG" :kind :negative :status :scenario :fixture "Use local repair branch for authorized feature" :expect :no-finding)
    (:id "ALV-CMD-212-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-213" :revision 1 :category :cmd :volume :cad
   :title "Replacement form feature assumed to inherit prior parameter values while defaults selected"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :command-traces :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Replacement form feature assumed to inherit prior parameter values while defaults selected" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMREPLACE")
   :tests (
    (:id "ALV-CMD-213-POS" :kind :positive :status :scenario :fixture "Verified Component Defaults branch and old nondefault values required downstream" :expect :finding)
    (:id "ALV-CMD-213-NEG" :kind :negative :status :scenario :fixture "Use verified Inherit branch or restore validated required parameters" :expect :no-finding)
    (:id "ALV-CMD-213-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-214" :revision 1 :category :cmd :volume :cad
   :title "Relative flange angle interpreted as absolute rotation"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :command-traces)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Relative flange angle interpreted as absolute rotation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMROTATE")
   :tests (
    (:id "ALV-CMD-214-POS" :kind :positive :status :scenario :fixture "Verified displayed relative angle between selected and base flange used as absolute rotation" :expect :finding)
    (:id "ALV-CMD-214-NEG" :kind :negative :status :scenario :fixture "Switch to verified absolute-angle field or transform angle appropriately" :expect :no-finding)
    (:id "ALV-CMD-214-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-215" :revision 1 :category :cmd :volume :cad
   :title "Associated unfolded model assumed independent of folded geometry edits"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :geometry-contracts :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Associated unfolded model assumed independent of folded geometry edits" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: SMUNFOLD")
   :tests (
    (:id "ALV-CMD-215-POS" :kind :positive :status :scenario :fixture "Verified associative unfolded representation and subsequent change of folded model; consumer assumes frozen unfolded data" :expect :finding)
    (:id "ALV-CMD-215-NEG" :kind :negative :status :scenario :fixture "Save verified nonassociated snapshot or account for bidirectional association" :expect :no-finding)
    (:id "ALV-CMD-215-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-287" :revision 1 :category :cad :volume :cad
   :title "Nested IFC element GUID uniqueness assumed despite disabled generation mode"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Nested IFC element GUID uniqueness assumed despite disabled generation mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IFCCREATEUNIQUEGUID" "AutoLISP Spec 0.14.87 / Command Entry: IFCEXPORT")
   :tests (
    (:id "ALV-CAD-287-POS" :kind :positive :status :scenario :fixture "Verified target mode does not generate required nested unique identifiers; known duplicates in exported scope" :expect :finding)
    (:id "ALV-CAD-287-NEG" :kind :negative :status :scenario :fixture "Choose verified unique-GUID generation mode and validate output identifiers" :expect :no-finding)
    (:id "ALV-CAD-287-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-288" :revision 1 :category :cad :volume :cad
   :title "IFC export assumes intact reference structure despite explosion setting"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "IFC export assumes intact reference structure despite explosion setting" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: IFCEXPLODEEXTERNALREFERENCES" "AutoLISP Spec 0.14.87 / Command Entry: IFCEXPORT")
   :tests (
    (:id "ALV-CAD-288-POS" :kind :positive :status :scenario :fixture "Verified explosion enabled and project expects external references retained as corresponding structure" :expect :finding)
    (:id "ALV-CAD-288-NEG" :kind :negative :status :scenario :fixture "Disable explosion or check transformed IFC structure meets declared obligation" :expect :no-finding)
    (:id "ALV-CAD-288-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-289" :revision 1 :category :cad :volume :cad
   :title "Generated view dimensions assumed associative while associative drawings disabled"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Generated view dimensions assumed associative while associative drawings disabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: GENERATEASSOCVIEWS" "AutoLISP Spec 0.14.87 / Command Entry: BIMSECTIONUPDATE" "AutoLISP Spec 0.14.87 / Command Entry: VIEWBASE" "AutoLISP Spec 0.14.87 / Command Entry: VIEWSECTION")
   :tests (
    (:id "ALV-CAD-289-POS" :kind :positive :status :scenario :fixture "Verified option off and consumer expects generated dimension updates after model changes" :expect :finding)
    (:id "ALV-CAD-289-NEG" :kind :negative :status :scenario :fixture "Enable verified associative views or update dimensions explicitly" :expect :no-finding)
    (:id "ALV-CAD-289-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-290" :revision 1 :category :cad :volume :cad
   :title "Push-pull subtraction modifies intersected solid outside authorized scope"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Push-pull subtraction modifies intersected solid outside authorized scope" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DMPUSHPULLSUBTRACT" "AutoLISP Spec 0.14.87 / Command Entry: DMPUSHPULL")
   :tests (
    (:id "ALV-CAD-290-POS" :kind :positive :status :scenario :fixture "Verified enabled effective subtract branch touches protected intersected solid and subtracts overlap" :expect :finding)
    (:id "ALV-CAD-290-NEG" :kind :negative :status :scenario :fixture "Disable subtract for intended operation or authorize other solid changes" :expect :no-finding)
    (:id "ALV-CAD-290-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-291" :revision 1 :category :cad :volume :cad
   :title "Push-pull overlap assumed automatically subtracted despite disabled setting"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Push-pull overlap assumed automatically subtracted despite disabled setting" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: DMPUSHPULLSUBTRACT" "AutoLISP Spec 0.14.87 / Command Entry: DMPUSHPULL")
   :tests (
    (:id "ALV-CAD-291-POS" :kind :positive :status :scenario :fixture "Verified subtract disabled and solid intersection remains although consumer assumes subtraction" :expect :finding)
    (:id "ALV-CAD-291-NEG" :kind :negative :status :scenario :fixture "Enable applicable subtract branch or perform verified explicit Boolean subtraction" :expect :no-finding)
    (:id "ALV-CAD-291-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-292" :revision 1 :category :cad :volume :cad
   :title "Chamfer feature expected in Mechanical Browser despite disabled sketch-feature generation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Chamfer feature expected in Mechanical Browser despite disabled sketch-feature generation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: CREATESKETCHFEATURE" "AutoLISP Spec 0.14.87 / Command Entry: DMCHAMFER")
   :tests (
    (:id "ALV-CAD-292-POS" :kind :positive :status :scenario :fixture "Verified BricsCAD option disabled and consumer requires chamfer feature record" :expect :finding)
    (:id "ALV-CAD-292-NEG" :kind :negative :status :scenario :fixture "Enable verified feature generation or validate explicit alternative representation" :expect :no-finding)
    (:id "ALV-CAD-292-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-293" :revision 1 :category :cad :volume :cad
   :title "Sheet-metal bevel recognition lower angle exceeds upper angle"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Sheet-metal bevel recognition lower angle exceeds upper angle" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMCONVERTMINIMALBEVELANGLE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMCONVERTMAXIMALBEVELANGLE")
   :tests (
    (:id "ALV-CAD-293-POS" :kind :positive :status :scenario :fixture "Known effective minimum 60 and maximum 30 degrees under verified bounds semantics" :expect :finding)
    (:id "ALV-CAD-293-NEG" :kind :negative :status :scenario :fixture "Minimum 30 and maximum 60 degrees" :expect :no-finding)
    (:id "ALV-CAD-293-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-294" :revision 1 :category :cad :volume :cad
   :title "Recognized hole features assumed present while hole recognition disabled"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Recognized hole features assumed present while hole recognition disabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMCONVERTRECOGNIZEHOLES" "AutoLISP Spec 0.14.87 / Command Entry: SMCONVERT")
   :tests (
    (:id "ALV-CAD-294-POS" :kind :positive :status :scenario :fixture "Verified recognition off, input hole geometry and consumer requires recognized hole feature" :expect :finding)
    (:id "ALV-CAD-294-NEG" :kind :negative :status :scenario :fixture "Enable recognition and check features or create required hole feature explicitly" :expect :no-finding)
    (:id "ALV-CAD-294-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-295" :revision 1 :category :cad :volume :cad
   :title "Recognized bevel features assumed present while bevel recognition disabled"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Recognized bevel features assumed present while bevel recognition disabled" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMCONVERTRECOGNIZEBEVELS" "AutoLISP Spec 0.14.87 / Command Entry: SMCONVERT")
   :tests (
    (:id "ALV-CAD-295-POS" :kind :positive :status :scenario :fixture "Verified recognition off and bevel feature record required" :expect :finding)
    (:id "ALV-CAD-295-NEG" :kind :negative :status :scenario :fixture "Enable recognition and verify recognized features" :expect :no-finding)
    (:id "ALV-CAD-295-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-296" :revision 1 :category :cad :volume :cad
   :title "Thickness deviation value interpreted under wrong absolute-versus-ratio mode"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Thickness deviation value interpreted under wrong absolute-versus-ratio mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMCONVERTWRONGFEATURETHICKNESSDEVIATIONTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMCONVERTWRONGFEATURETHICKNESSDEVIATIONVALUE")
   :tests (
    (:id "ALV-CAD-296-POS" :kind :positive :status :scenario :fixture "Verified relative mode and model thickness 2 drawing units with numeric deviation intended as absolute 0.1" :expect :finding)
    (:id "ALV-CAD-296-NEG" :kind :negative :status :scenario :fixture "Use verified absolute mode or compute ratio from actual thickness" :expect :no-finding)
    (:id "ALV-CAD-296-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-297" :revision 1 :category :cad :volume :cad
   :title "Sheet-metal conversion overrides existing bend radius contrary to preservation requirement"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Sheet-metal conversion overrides existing bend radius contrary to preservation requirement" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTBENDRADIUSTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTBENDRADIUSVALUE" "AutoLISP Spec 0.14.87 / Command Entry: SMCONVERT")
   :tests (
    (:id "ALV-CAD-297-POS" :kind :positive :status :scenario :fixture "Verified override bend radius mode selected and effective default radius differs from required original model radius" :expect :finding)
    (:id "ALV-CAD-297-NEG" :kind :negative :status :scenario :fixture "Choose verified use-model radius mode or validate allowed override" :expect :no-finding)
    (:id "ALV-CAD-297-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-298" :revision 1 :category :cad :volume :cad
   :title "Negative bend-line extent mistaken for extension beyond contour"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Negative bend-line extent mistaken for extension beyond contour" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTBENDLINEEXTENTTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTBENDLINEEXTENTVALUE")
   :tests (
    (:id "ALV-CAD-298-POS" :kind :positive :status :scenario :fixture "Verified negative value and output intent requires bend line beyond contour" :expect :finding)
    (:id "ALV-CAD-298-NEG" :kind :negative :status :scenario :fixture "Use verified positive extent with correct unit mode" :expect :no-finding)
    (:id "ALV-CAD-298-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-299" :revision 1 :category :cad :volume :cad
   :title "Automatic corner relief sentinel consumed as literal negative diameter"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Automatic corner relief sentinel consumed as literal negative diameter" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTCORNERRELIEFDIAMETERVALUE")
   :tests (
    (:id "ALV-CAD-299-POS" :kind :positive :status :scenario :fixture "Known -1.0 sentinel used in geometry calculation as physical relief diameter" :expect :finding)
    (:id "ALV-CAD-299-NEG" :kind :negative :status :scenario :fixture "Resolve automatically selected actual diameter or specify legal explicit value" :expect :no-finding)
    (:id "ALV-CAD-299-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-300" :revision 1 :category :cad :volume :cad
   :title "OSM approximation tolerance exceeds project deviation budget"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "OSM approximation tolerance exceeds project deviation budget" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMEXPORTOSMAPPROXIMATIONACCURACY")
   :tests (
    (:id "ALV-CAD-300-POS" :kind :positive :status :scenario :fixture "Verified configured absolute deviation greater than required maximum in same drawing units" :expect :finding)
    (:id "ALV-CAD-300-NEG" :kind :negative :status :scenario :fixture "Use allowable tolerance and verify exported approximation" :expect :no-finding)
    (:id "ALV-CAD-300-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-301" :revision 1 :category :cad :volume :cad
   :title "OSM minimum edge length exceeds required retained feature edge"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "OSM minimum edge length exceeds required retained feature edge" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMEXPORTOSMMINIMALEDGELENGTH")
   :tests (
    (:id "ALV-CAD-301-POS" :kind :positive :status :scenario :fixture "Verified relevant minimum-edge setting would exclude required short feature edge under target contract" :expect :finding)
    (:id "ALV-CAD-301-NEG" :kind :negative :status :scenario :fixture "Choose sufficiently small minimum and validate output geometry" :expect :no-finding)
    (:id "ALV-CAD-301-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-302" :revision 1 :category :cad :volume :cad
   :title "Sheet-metal repair merges touching lofted bends needed as distinct features"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Sheet-metal repair merges touching lofted bends needed as distinct features" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMREPAIRLOFTEDBENDMERGE" "AutoLISP Spec 0.14.87 / Command Entry: SMREPAIR")
   :tests (
    (:id "ALV-CAD-302-POS" :kind :positive :status :scenario :fixture "Verified merge enabled and touching bends individually required after repair" :expect :finding)
    (:id "ALV-CAD-302-NEG" :kind :negative :status :scenario :fixture "Disable merge or explicitly reestablish required feature identities" :expect :no-finding)
    (:id "ALV-CAD-302-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-303" :revision 1 :category :cad :volume :cad
   :title "Sheet-metal split converts bend into junction despite required bend retention"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Sheet-metal split converts bend into junction despite required bend retention" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMSPLITCONVERTBENDTOJUNCTION" "AutoLISP Spec 0.14.87 / Command Entry: SMSPLIT")
   :tests (
    (:id "ALV-CAD-303-POS" :kind :positive :status :scenario :fixture "Verified split crosses bend and convert enabled; shortest side must remain bend by obligation" :expect :finding)
    (:id "ALV-CAD-303-NEG" :kind :negative :status :scenario :fixture "Disable conversion and validate retained bends" :expect :no-finding)
    (:id "ALV-CAD-303-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-304" :revision 1 :category :cad :volume :cad
   :title "Bend split assumes tangential direction despite orthogonal mode"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Bend split assumes tangential direction despite orthogonal mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMSPLITORTHOGONALBENDSPLIT" "AutoLISP Spec 0.14.87 / Command Entry: SMSPLIT")
   :tests (
    (:id "ALV-CAD-304-POS" :kind :positive :status :scenario :fixture "Verified orthogonal mode on and nonorthogonal desired continuation through bend" :expect :finding)
    (:id "ALV-CAD-304-NEG" :kind :negative :status :scenario :fixture "Choose verified tangential mode or accept orthogonal direction" :expect :no-finding)
    (:id "ALV-CAD-304-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-305" :revision 1 :category :cad :volume :cad
   :title "Hole parametrization transforms individual holes assumed still independent into arrays"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Hole parametrization transforms individual holes assumed still independent into arrays" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMPARAMETRIZEHOLESPARAMETRIZATION" "AutoLISP Spec 0.14.87 / Command Entry: SMPARAMETRIZE")
   :tests (
    (:id "ALV-CAD-305-POS" :kind :positive :status :scenario :fixture "Verified Convert holes to array mode and qualifying holes become rectangular array; downstream requires individual control" :expect :finding)
    (:id "ALV-CAD-305-NEG" :kind :negative :status :scenario :fixture "Select verified independent-hole mode or handle array representation" :expect :no-finding)
    (:id "ALV-CAD-305-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-306" :revision 1 :category :cad :volume :cad
   :title "Sheet-metal assembly report stores absolute paths contrary to relocation requirement"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Sheet-metal assembly report stores absolute paths contrary to relocation requirement" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMASSEMBLYEXPORTREPORTPATHTYPE" "AutoLISP Spec 0.14.87 / Command Entry: SMASSEMBLYEXPORT")
   :tests (
    (:id "ALV-CAD-306-POS" :kind :positive :status :scenario :fixture "Verified absolute-path mode and delivery report must resolve in relocated output directory" :expect :finding)
    (:id "ALV-CAD-306-NEG" :kind :negative :status :scenario :fixture "Choose verified relative paths or rewrite paths under explicit delivery contract" :expect :no-finding)
    (:id "ALV-CAD-306-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-307" :revision 1 :category :cad :volume :cad
   :title "Sheet-metal dimensional setting interpreted under wrong absolute-versus-thickness-ratio mode"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :abstract-values :geometry-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Sheet-metal dimensional setting interpreted under wrong absolute-versus-thickness-ratio mode" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTBENDLINEEXTENTTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTBENDLINEEXTENTVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTBENDRELIEFWIDTHTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTBENDRELIEFWIDTHVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTFLANGESPLITEXTENSIONTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTFLANGESPLITEXTENSIONVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTFLANGESPLITGAPTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTFLANGESPLITGAPVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTGUSSETFILLETRADIUSTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTGUSSETFILLETRADIUSVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTGUSSETWIDTHTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTGUSSETWIDTHVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTHEMGAPTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTHEMGAPVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTJOGHEIGHTTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTJOGHEIGHTVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTJOGRADIUSTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTJOGRADIUSVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTJUNCTIONGAPTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTJUNCTIONGAPVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTRIBFILLETRADIUSTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTRIBFILLETRADIUSVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTRIBPROFILERADIUSTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTRIBPROFILERADIUSVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTRIBROUNDRADIUSTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTRIBROUNDRADIUSVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABCHAMFERDISTANCETYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABCHAMFERDISTANCEVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABCLEARANCETYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABCLEARANCEVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABDISTANCETYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABDISTANCEVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABFILLETRADIUSTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABFILLETRADIUSVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABHEIGHTTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABHEIGHTVALUE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABLENGTHTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABLENGTHVALUE")
   :tests (
    (:id "ALV-CAD-307-POS" :kind :positive :status :scenario :fixture "Verified applicable mode/value pair is in thickness-ratio mode, actual thickness 2 drawing units, configured numeric 3 interpreted as 3 drawing units by consumer although physical value is 6" :expect :finding)
    (:id "ALV-CAD-307-NEG" :kind :negative :status :scenario :fixture "Use verified absolute mode or compute ratio from actual thickness, respecting applicable sentinel semantics" :expect :no-finding)
    (:id "ALV-CAD-307-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-308" :revision 1 :category :cad :volume :cad
   :title "New-document sheet-metal default assumed to overwrite existing document properties"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "New-document sheet-metal default assumed to overwrite existing document properties" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTBENDLINEEXTENTTYPE" "AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTBENDLINEEXTENTVALUE")
   :tests (
    (:id "ALV-CAD-308-POS" :kind :positive :status :scenario :fixture "Verified extent default initializes document settings only; already initialized document uses different effective extent and caller relies solely on registry assignment" :expect :finding)
    (:id "ALV-CAD-308-NEG" :kind :negative :status :scenario :fixture "Set verified document-specific property or prove default used when initializing document" :expect :no-finding)
    (:id "ALV-CAD-308-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-309" :revision 1 :category :cad :volume :cad
   :title "Closed-hem deduction ratio treated as absolute length"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :geometry-contracts :abstract-values)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Closed-hem deduction ratio treated as absolute length" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTHEMRELATIVEBENDDEDUCTION")
   :tests (
    (:id "ALV-CAD-309-POS" :kind :positive :status :scenario :fixture "Verified closed-hem unfolding contract defines deduction relative to thickness; caller consumes value as absolute drawing-unit length" :expect :finding)
    (:id "ALV-CAD-309-NEG" :kind :negative :status :scenario :fixture "Use actual thickness and verified hem deduction relationship, or resolve measured unfolded length" :expect :no-finding)
    (:id "ALV-CAD-309-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-310" :revision 1 :category :cad :volume :cad
   :title "BIM section sheet-set template changed for inactive measurement system"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :file-contracts :project-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "BIM section sheet-set template changed for inactive measurement system" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SECTIONSHEETSETTEMPLATEIMPERIAL" "AutoLISP Spec 0.14.87 / System Variable Entry: SECTIONSHEETSETTEMPLATEMETRIC" "AutoLISP Spec 0.14.87 / System Variable Entry: MEASUREMENT" "AutoLISP Spec 0.14.87 / Command Entry: BIMSECTIONUPDATE")
   :tests (
    (:id "ALV-CAD-310-POS" :kind :positive :status :scenario :fixture "Verified metric MEASUREMENT 1 and only imperial template set, new section relies on modified template" :expect :finding)
    (:id "ALV-CAD-310-NEG" :kind :negative :status :scenario :fixture "Set verified metric template for active measurement or change measurement intentionally" :expect :no-finding)
    (:id "ALV-CAD-310-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-311" :revision 1 :category :cad :volume :cad
   :title "Automatic stair section setting assumed to govern explicit stair-symbol generation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Automatic stair section setting assumed to govern explicit stair-symbol generation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: AUTOMATICSTAIRSECTIONBEHAVIOR" "AutoLISP Spec 0.14.87 / Command Entry: BIMGENERATE2DSTAIR")
   :tests (
    (:id "ALV-CAD-311-POS" :kind :positive :status :scenario :fixture "Verified caller relies solely on automatic stair setting to control explicit BIMGENERATE2DSTAIR output despite automatic-only applicability" :expect :finding)
    (:id "ALV-CAD-311-NEG" :kind :negative :status :scenario :fixture "Use verified explicit command options or restrict setting assumption to automatic generation" :expect :no-finding)
    (:id "ALV-CAD-311-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CMD-216" :revision 1 :category :cmd :volume :cad
   :title "Legacy BIMROOM used to create or modify room geometry despite documented restriction"
   :class :f :scope :command-token :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :command-contracts :host-state :object-contracts)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Legacy BIMROOM used to create or modify room geometry despite documented restriction" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / Command Entry: BIMROOM")
   :tests (
    (:id "ALV-CMD-216-POS" :kind :positive :status :scenario :fixture "Verified target legacy BIMROOM only opens existing rooms; workflow requires creating new room or changing its geometry" :expect :finding)
    (:id "ALV-CMD-216-NEG" :kind :negative :status :scenario :fixture "Use verified BIMSPACE functionality for intended creation or geometry edit" :expect :no-finding)
    (:id "ALV-CMD-216-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
  (:id "ALV-CAD-312" :revision 1 :category :cad :volume :cad
   :title "Sheet-metal recognition preference conflicts with required feature representation"
   :class :f :scope :invocation :requires (:source-spans :ast :target :operator-contracts :cfg :code-flow :sysvar-contracts :host-state :object-contracts :def-use)
   :applicability (:source-available :reachable-or-project-obligation :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Sheet-metal recognition preference conflicts with required feature representation" :anchor "Offending invocation or token; relate source of value and target contract"
   :references ("AutoLISP Spec 0.14.87 / System Variable Entry: SMCONVERTPREFERFORMFEATURES" "AutoLISP Spec 0.14.87 / System Variable Entry: SMCONVERTPREFERHEMFEATURES" "AutoLISP Spec 0.14.87 / System Variable Entry: SMCONVERTPREFERJOGFEATURES" "AutoLISP Spec 0.14.87 / System Variable Entry: SMCONVERTPREFERZEROBENDFEATURES" "AutoLISP Spec 0.14.87 / Command Entry: SMCONVERT")
   :tests (
    (:id "ALV-CAD-312-POS" :kind :positive :status :scenario :fixture "Verified preference produces single hem feature from input geometry while consumer expects separate flanges and bends" :expect :finding)
    (:id "ALV-CAD-312-NEG" :kind :negative :status :scenario :fixture "Choose verified compatible recognition mode or handle actual recognized feature type" :expect :no-finding)
    (:id "ALV-CAD-312-UNKNOWN" :kind :unknown :status :scenario :fixture "Same source and intent as POS, but remove a decisive target/version, abstract-value, host-state or intent fact; no confirmed diagnostic or replacement; report incomplete coverage if required." :expect :inconclusive)
   ))
))
