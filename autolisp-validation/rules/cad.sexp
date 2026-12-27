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
  (:id "ALV-CAD-002" :revision 1 :category :cad :volume :cad
   :title "System variable unknown or unavailable on target"
   :class :c :scope :invocation :requires (:source-spans :ast :target :operator-contracts :sysvar-contracts :host-state)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "System variable unknown or unavailable on target" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-002")
   :tests (
    (:id "ALV-CAD-002-POS" :kind :positive :status :scenario :fixture "GETVAR name absent in complete target registry" :expect :finding)
    (:id "ALV-CAD-002-NEG" :kind :negative :status :scenario :fixture "known supported variable" :expect :no-finding)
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
  (:id "ALV-CAD-102" :revision 1 :category :cad :volume :cad
   :title "Read-only system variable assigned"
   :class :c :scope :invocation :requires (:source-spans :ast :target :operator-contracts :sysvar-contracts :host-state)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "Read-only system variable assigned" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-102")
   :tests (
    (:id "ALV-CAD-102-POS" :kind :positive :status :scenario :fixture "SETVAR on contract read-only variable" :expect :finding)
    (:id "ALV-CAD-102-NEG" :kind :negative :status :scenario :fixture "SETVAR on supported writable variable" :expect :no-finding)
    (:id "ALV-CAD-102-UNKNOWN" :kind :unknown :status :scenario :fixture "Remove the decisive required fact or target/policy contract from the positive fixture; preserve all other facts. No confirmed finding is permitted." :expect :inconclusive)
   ))
  (:id "ALV-CAD-103" :revision 1 :category :cad :volume :cad
   :title "System variable value outside target domain"
   :class :c :scope :invocation :requires (:source-spans :ast :target :operator-contracts :sysvar-contracts :host-state)
   :applicability (:source-available :verified-target-contract) :status :candidate :implementation :none
   :severity (:confirmed :warning :possible :warning :unresolved :off) :profiles ("correctness") :waiver :policy
   :parameters ()
   :message "System variable value outside target domain" :anchor "Offending token, form or invocation"
   :references ("catalogue@c0be72cd:ALV-CAD-103")
   :tests (
    (:id "ALV-CAD-103-POS" :kind :positive :status :scenario :fixture "SETVAR with known out-of-range value" :expect :finding)
    (:id "ALV-CAD-103-NEG" :kind :negative :status :scenario :fixture "value within domain" :expect :no-finding)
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
   :references ("catalogue@c0be72cd:ALV-CAD-107")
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
))
