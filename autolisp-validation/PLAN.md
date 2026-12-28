# autolisp-validation / alv — plan

Status: discovery and specification, revision 0.29. All specification sections have a recorded disposition. Phase 0 design and inventory substantially complete; remaining external/semantic evidence and runnable fixture/baseline work stay open. Phase 3 adds optional bounded analyses, architecture and performance checks, project benchmarks and integration checks. See the manual for coverage limits.

See [Phase 0 study](documentation/alv-phase-0-study.org) for design decisions, provenance and limits.

## Phase 0 — inventory and decisions

- [x] Survey the accessible Informatimago XREF drivers and source-form implementation, algorithms, dialect assumptions, license and tests.
- [x] Identify lisp-analyse as the CI job of a separate AutoLISP parser and review its accessible source read-only; internal implementation and provenance are not redistributed. Execution and dependency reproducibility are not verified.
- [x] Review five public Lisp linter rule catalogues (339 entries), selected other tools and style guides; record per-rule portability decisions, dialect counterexamples and one additional policy-qualified undo grouping candidate. See documentation/alv-lisp-prior-art.org.
- [ ] Optional follow-up: review remaining lower-priority tools/style guides, exact native tool diagnostics and full external rule catalogues where only a documented subset was available; collect independently authorized comparative execution evidence.
- [x] Inventory existing reader diagnostics, source-map, compiler, portability families, availability/version tables, builtin signatures, system variables and probe evidence; identify reusable APIs and gaps.
- [x] Study MISRA, CERT, SPARK/GNATprove, avionics practices, general linters and static analyzers; derive AutoLISP-specific rules, not a claim of compliance.
- [x] Inventory operator families and command-specific prompt contracts separately; see documentation/alv-cad-rule-families.org.
- [x] Elaborate the 4,494 scenario worklist with explicit facts and expected outcomes; runnable fixtures remain below.
- [x] Consolidate 93 ALV families and 69 comparison entries into 297 atomic candidate IDs with positive/negative scenarios and a coverage crosswalk; separate engine tests and define diagnostic ownership.
- [x] Formalize registry in data-only S-expressions (1498 candidates; 4494 scenarios), profiles, fact dependencies, parameters, ownership and generated Org; validate build-time tooling.
- [x] Specify default Unix diagnostics and additive/primary JUnit XML reporting.
- [x] Inventory and structurally triage all 4,727 AutoLISP Spec 0.14.87 sections, reconcile companion name inventories, add 94 specific candidates and 606 draft sysvar scenario triples; review ledger and reproducible checks.
- [x] Review all 180 remaining pending general, reader, normative, type and index sections; 4,727 decisions (2,079 mapped, 1,610 candidate, 116 no-new-rule, 922 unresolved).
- [ ] Complete residual description-specific adjudication and resolve exact target/version evidence, including dictionary key grammar, command automata and alias/option contexts; generated evidence backlog preserves 922 records.
- [x] Implement and unit-test a bounded, inert code-value design prototype across EVAL, DEFUN-Q and selected list functions; unknown executable content remains explicit. Production integration is in Phase 2.
- [x] Adjudicate core language entries in chapters 3–15 and four targeted sysvars (147 decisions); add 37 candidates and correct ERRNO draft count to 605. Preserve explicit pending/unresolved coverage.
- [x] Adjudicate 271 vendor-facing function entries in chapters 16–21; add 43 candidate predicates for CAD, DCL, automation and reactor contracts.
- [x] Review all 43 chapter 16 implementation extensions, 16 packaging functions, 63 Express Tools entries and 161 BricsCAD extensions; add 60 rules and 84 generated binary test triples.
- [x] Review another 156 BricsCAD extension entries (43 new atomic rules and 129 acceptance scenarios), including VLE, ACET and DOS contracts; record unresolved evidence separately.
- [x] Adjudicate the final 217 BricsCAD extension entries; add 74 rules and 222 scenarios. All 534 chapter 24 entries (and all 1,051 function entries across the spec) now have a recorded decision; 30 chapter 24 decisions remain unresolved.
- [x] Review environment profiles and delivery chapters 25–27; specify distinct native/emulated targets, runtime modes and static policy. Generate draft contracts for all 1,840 system variables and 2,662 additional scenario triples; review 107 prioritized variables and add 17 rules.
- [x] Generate source-linked command evidence catalogue (1,621 entries, 1,314 cador-effect scenario triples); review 112 further sysvars and 50 commands and add 19 atomic predicates.
- [x] Review 146 further sysvars and 75 command entries for dimensions, hatches, annotation, text and regeneration; add 30 predicates and extend existing code-flow and trust predicates for TEXTEVAL.
- [x] Review 174 further system variables and 99 commands for geometry editing, selection, mesh, surface and solid operations, visibility and export; add 38 rules and 24 supplemental source-level fixtures.
- [x] Review 158 further system variables and 100 commands for exchange, persistence, publication, clipboard and external resources; add 49 predicates and 24 source-level scenarios.
- [x] Review 104 further system variables and 166 command entries for external references, blocks, layout and document lifecycle, mechanical components and constraints; add 64 predicates, generalize CMD-092 and add 30 source-level scenarios.
- [x] Review 162 further system variables and 177 commands for BIM, 2D and 3D constraints, direct modeling, mechanical and sheet-metal features; add 102 predicates and 36 source-level scenarios; generalize CMD-154 to BIMPROPAGATE.
- [x] Review 198 further system variables and 119 command entries, plus two reactor normative sections and revisit 41 decisions. Add 102 predicates, 45 source examples, and a 48-row source-digested reactor/event evidence catalogue covering 19 constructor families.
- [x] Review 57 further system variables and 58 commands for drawing access, cloud collaboration, dependencies, UI and customization; add 61 predicates and 45 source-level scenarios.
- [x] Review 42 further system variables and 97 command entries for civil drawing, survey, geographic systems, TIN and point-cloud workflows, revisit 9 earlier entries; add 140 predicates and 78 source-level examples. Distinguish NURBS CV commands from civil CV settings.
- [x] Review 57 further system variables and 92 commands for geometry construction, curves, NURBS, meshes, surfaces, ACIS tessellation and transformations; add 133 predicates and 72 conditional source examples; extend existing CMD-066 and CMD-184.
- [x] Review 45 further system variables and 14 commands for plotting, page setup, publication, plot styles, raster printing and SVG export; add 29 predicates and 30 conditional source examples.
- [x] Record source-linked decisions for the remaining 474 system variables and 574 commands; add 61 target-qualified candidate rules and 183 conditional source scenarios. All 1,840 sysvars and 1,621 commands now have decisions.
- [ ] Resolve 454 system-variable and 404 command evidence gaps, including 698 new residual decisions requiring description-specific or target evidence; validate actual command automata and complete target/event-family callback contracts (the 48-row evidence catalogue is partial).
- [ ] Materialize runnable fixtures for each atomic ID, exact spans, rule-level contracts and parameters, uncertainty/target cases, precision limits and profile defaults; review independent semantic evidence and remaining overlap.
- [x] Study public legacy code (macro, reactor, formatter and native probe harness) and project formats; record analysis implications.
- [ ] Collect approved representative multi-file CAD corpus and measure false-positive baselines once the analyzer exists.
- [x] Study ALPM definition format v1 and VLISP PRJ/PRV formats from ogamita/alpm; decide supported subsets and uncertainty reporting.
- [x] Decide default dialect/profile, severity vs confidence, remaining CLI/exit details, config syntax, extension API, namespace/entry-point assumptions and limits.
- [x] Define the formal semantic subset including dynamic scope, name resolution, quoted forms, callbacks and dialect-specific constructs.

- [x] Refine evidence for TRACE, UNTRACE, DEFUN-Q-LIST-SET, ATOM, VL-SYMBOL-VALUE and UNDOCTL from vendor documentation. All six remain open for remaining probe/target obligations; see rules/spec-evidence-refinements-0.14.87.tsv.

## Phase 1 — minimal static validator

See [initial implementation](documentation/alv-phase-1-implementation.org).

- [x] Add initial portable ASDF library, reader adapter and development alv CLI.
- [x] Run phase 1 runtime tests on thalassa under SBCL 2.6.9 and CCL 1.12.1.
- [x] Build standalone alv with SBCL and CCL and test relocated executables on thalassa.
- [x] Integrate ALV into stage-programs and install-programs and verify both installed Lisp images on thalassa.
- [x] Initial reader acquisition, source spans, structural checks for a restricted syntax preview and Unix diagnostics.
- [x] Map reader and structural diagnostics, operational errors and byte spans for the phase 1 input surface.
- [x] Sort Unix diagnostics by source location and rule and collapse duplicate findings while preserving ordered input and raw results.
- [x] Implement ordered loose-file inputs and reader encoding selection for the preview.
- [x] Verify missing-file paths and strict UTF-8 error offsets on SBCL and CCL.
- [x] Verify UTF-16LE/BE, BOM conflicts and legacy single-byte input alongside strict UTF-8.
- [x] Implement single Lisp-1 logical name index, parameter/slash-local declarations, read/write/definition/call/designator occurrences, unresolved dynamic/global references, and a separate abstract invocation-frame lookup primitive.
- [x] Separate NIL value semantics from internal binding provenance; preserve NIL shadowing, model BOUNDP result without assuming symbol existence, and require explicit policy for undeclared-read findings.
- [x] Resolve dynamic reads, writes and direct calls on straight-line invocation chains. Check fixed DEFUN signatures and selected strict builtins with ALV-CALL-002.
- [x] Follow IF and ordered COND paths, restore dynamic cells between alternatives and join known values and common direct-call arities.
- [x] Analyze WHILE, REPEAT and FOREACH with bounded iteration, dynamic iteration bindings and joins across possible exits.
- [x] Summarize direct and mutual recursion.
- [x] Check variadic DEFUN signatures.
- [x] Select builtin signatures by dialect.
- [x] Declare global suppliers and check namespace writes.
- [x] Check reader grammar, source encodings and byte spans.
- [x] Load the versioned registry and validate data-only configuration.
- [x] Render Unix, JSON, S-expression and JUnit reports.
- [x] Gate phase 1 correctness on coverage.

## Phase 2 — project-aware analysis

- [x] Declarative PRJ/PRV and ALPM adapters; dependency graph, provenance, ordered top-level forms, exports, namespaces and external assumptions.
- [x] Control-flow graphs, reaching definitions, liveness, call graphs, dynamic scope/capture and escaping function values.
- [x] Integrate bounded data-to-code flow (EVAL, callable lists, DEFUN-Q, runtime transformations), dynamic frames and source provenance; report unresolved sinks.
- [x] Build argument/result/effect summaries from spec and source; fixed point over recursive SCCs; track unknown targets.
- [x] Project-specific rules, configuration inheritance, waivers, baseline and SARIF.
- [x] Implement separate exception files and next-form/line and nested push/exception/pop comments according to documentation/alv-exceptions.org; test authorization, scope isolation and audit.
- [x] Differential validation with vendor probes wherever semantic assumptions are doubtful.

See [phase 2 vendor evidence and replay limits](documentation/alv-vendor-evidence.org).

## Phase 3 — advanced and integration

- [x] Abstract interpretation (types, ranges, nilability), effects, resource lifecycles, CAD command sequences, sysvar restoration and callback restrictions.
- [x] Architecture rules, complexity, cost and duplication metrics; optional dependency inference report for ALPM.
- [x] Safe declarative rule language, trusted plugin API if needed, performance budgets and incremental cache.
- [x] Benchmark full projects and measure false positives/negatives per rule.
- [x] Integrate with make/build/install/release conventions, CI (GitLab and common GitHub lanes), documentation rendering, shell/editor integration; versioning and release notes.
- [x] Review all four documentation tracks on every user-visible change.

Acceptance: each implemented rule has a precise specification, positive and negative tests (including dialects and unknown cases), stable ID, location and useful message. An incomplete analysis cannot masquerade as a clean one.

## Command-to-API migration

- [x] Expand independent candidate inventory by command and option trace.
- [x] Establish dialect/version/platform contracts and machine-checkable proof obligations.
- [x] Implement and test ALV-CMD-015 and structured suggestions (see documentation/alv-command-migration.org).

## BricsCAD V26 migration

- [x] Probe and gate ORTHO on BricsCAD V26 for macOS.
- [x] Compare GRID with GRIDMODE.
- [x] Compare SNAP with SNAPMODE.
- [x] Compare LIMITS with LIMCHECK.
- [x] Compare single POINT erasure with ENTDEL, including OOPS and selection.

## Windows CAD migration

- [x] BricsCAD V25 fr_FR
- [x] BricsCAD V27 fr_FR
- [x] BricsCAD V27 en_US
- [x] AutoCAD 2022 Core Console

## Command portability

- [x] Recommend international command names using the measured GETCNAME tables (ALV-CMD-001).

## Command option portability

- [x] Resolve localized keywords against product, dialect version, locale and prompt choices.
- [x] Enable ALV-CMD-002 for initial option prompts and all portability reports.
- [x] Follow later option prompts and protect data arguments, including layer names and text.
- [x] Replay every BricsCAD V27 French/English initial prompt and handle measured multiword shortcuts.

## Command identity

- [x] Define explicit project contracts and resolve native command identities.
- [x] Report ALV-CMD-003 for proven contract contradictions across profiles and formats.
- [x] Track UNDEFINE and REDEFINE across ordered statements and replay CAD probes.

## Command protocol checks

Review ALV-CMD-004 through ALV-CMD-538 in order. Validate each change under SBCL and CCL before publication.

- [x] ALV-CMD-004 Detect forbidden PAUSE tokens.
- [x] ALV-CMD-005 Check LINE completion in COMMAND-S.
- [x] ALV-CMD-006 Detect premature entity queries.
- [x] ALV-CMD-007 Check driver returns in conditions.
- [x] ALV-CMD-008 Reject misplaced TEXT options.
- [x] ALV-CMD-009 Validate TEXT content type.
- [x] ALV-CMD-010 Locate data after command completion.
- [x] ALV-CMD-011 Check premature LINE termination.
- [x] ALV-CMD-012 Detect conflicting command starts.
- [x] ALV-CMD-013 Report unresolved command inputs.
- [x] ALV-CMD-014 Check prompt entry arity.
- [x] ALV-CMD-015 Verify the migration rule against its target matrix.
- [x] ALV-CMD-016 Detect freezing the current layer.
- [x] ALV-CMD-017 Check protected scale deletion.
- [x] ALV-CMD-018 Verify drawing space requirements.
- [x] ALV-CMD-019 Reject EXPLODE of a known MINSERT.
- [x] ALV-CMD-020 Check required effects against Cador dispatch.
- [x] ALV-CMD-021 Check required effects of Cador no-ops.
- [x] ALV-CMD-022 Check GUI INSERT arguments.
- [x] ALV-CMD-023 Check fixed-height TEXT traces.
- [x] ALV-CMD-024 Check noninteractive QSAVE.
- [x] ALV-CMD-025 Check SAVE drawing identity.
- [x] ALV-CMD-026 Check BLOCKEDITLOCK before BEDIT.
- [x] ALV-CMD-027 Check repeated COPY placement.
- [x] ALV-CMD-028 Check BIMCLASSIFY selection scope.
- [x] ALV-CMD-029 Check array associativity requirements.
- [x] ALV-CMD-030 Check multi-segment LINE results.
- [x] ALV-CMD-031 Check direct plotting on PDF-only platforms.
- [x] ALV-CMD-032 Check continued dimension settings.
- [x] ALV-CMD-033 Check center mark update requirements.
- [x] ALV-CMD-034 Check locked dimensions before disassociation.
- [x] ALV-CMD-035 Distinguish dimension text restoration from reassociation.
- [x] ALV-CMD-036 Check obsolete automatic regeneration toggles.
- [x] ALV-CMD-037 Check viewport regeneration scope.
- [x] ALV-CMD-038 Check SOLID presentation with FILLMODE off.
- [x] ALV-CMD-039 Check TEXTFIT selections against entity bindings.
- [x] ALV-CMD-040 Check nested text ordering.
- [x] ALV-CMD-041 Check hatch boundary update requirements.
- [x] ALV-CMD-042 Check drawing-wide hatch ordering.
- [x] ALV-CMD-043 Check preservation of scale offsets.
- [x] ALV-CMD-044 Check annotation scale removal.
- [x] ALV-CMD-045 Check jogged dimension distance assumptions.
- [x] ALV-CMD-046 Check planar SOLID result requirements.
- [x] ALV-CMD-047 Check CHAMFER distance writes against CHAMMODE.
- [x] ALV-CMD-048 Check FILLET and CHAMFER trimming of original edges.
- [x] ALV-CMD-049 Detect standard TRIM and EXTEND sequences in Quick mode.
- [x] ALV-CMD-050 Track erased OFFSET sources through ENTGET.
- [x] ALV-CMD-051 Check PEDIT confirmation after automatic conversion.
- [x] ALV-CMD-052 Check CHAMFER picks on distinct polylines.
- [x] ALV-CMD-053 Reject closed BREAKATPOINT selections on AutoCAD.
- [x] ALV-CMD-054 Check projected BREAK points against line geometry.
- [x] ALV-CMD-055 Check individual STRETCH picks requiring a fixed endpoint.
- [x] ALV-CMD-056 Check JOIN result type against segment geometry.
- [x] ALV-CMD-057 Track multiple REGION outputs read through ENTLAST.
- [x] ALV-CMD-058 Check mixed UNION selections against single-solid intent.
- [x] ALV-CMD-059 Check BricsCAD Lite Boolean operations on solids.
- [x] ALV-CMD-060 Check SUBTRACT selection order against intended operands.
- [x] ALV-CMD-061 Check INTERSECT preservation of disjoint inputs.
- [x] ALV-CMD-062 Check interference highlighting against persistent solid intent.
- [x] ALV-CMD-063 Validate both 3DMESH dimensions.
- [x] ALV-CMD-064 Check 3DMESH vertex counts at command completion.
- [x] ALV-CMD-065 Check LOFT cross-section selection before Enter.
- [x] ALV-CMD-066 Check open profiles consumed as solids.
- [x] ALV-CMD-067 Check SURFSCULPT selections for known gaps.
- [x] ALV-CMD-068 Check SURFUNTRIM against trim provenance.
- [x] ALV-CMD-069 Check propagation of surface edge changes.
- [x] ALV-CMD-070 Check parent changes in BricsCAD Auto mode.
- [x] ALV-CMD-071 Check SELECTSIMILAR property masks.
- [x] ALV-CMD-072 Check SELECTCOUNT outside an active count.
- [x] ALV-CMD-073 Check global object visibility restoration.
- [x] ALV-CMD-074 Track layer property edits across isolation.
- [x] ALV-CMD-075 Check single-pass purge of nested names.
- [x] ALV-CMD-076 Check WBLOCK output axes against the active UCS.
- [x] ALV-CMD-077 Check XCLIP intent against display-only clipping.
- [x] ALV-CMD-078 Check protected properties in OVERKILL selections.
- [x] ALV-CMD-079 Check EXPLODE selections on locked or frozen layers.
- [x] ALV-CMD-080 Check DXF repair assumptions in drawing recovery.
- [x] ALV-CMD-081 Check RECOVERALL against the authorized drawing set.
- [x] ALV-CMD-082 Check AutoCAD ACIS input format and SAT version.
- [x] ALV-CMD-083 Check BricsCAD ACIS import unit assumptions.
- [x] ALV-CMD-084 Check ACISOUT selection coverage.
- [x] ALV-CMD-085 Check DGN delivery against separately converted references.
- [x] ALV-CMD-086 Check DGNIMPORT destination against DGNIMPORTMODE.
- [x] ALV-CMD-087 Check report-only transmittals against ZIP delivery.
- [x] ALV-CMD-088 Check save-all commands against document write scope.
- [x] ALV-CMD-089 Track stale drawing handles after SAVE-CLOSEALL.
- [x] ALV-CMD-090 Track CUTCLIP erasure through entity reads.
- [x] ALV-CMD-091 Check PASTEORIG clipboard type and source drawing.
- [x] ALV-CMD-092 Check paper space for BricsCAD layout insertion.
- [x] ALV-CMD-093 Check OLEOPEN source links on BricsCAD for Windows.
- [x] ALV-CMD-094 Check STLOUT mesh watertightness.
- [x] ALV-CMD-095 Check command-line import dialog requests in batch mode.
- [x] ALV-CMD-096 Check PDF SHX recovery for unsupported big fonts.
- [x] ALV-CMD-097 Track active in-place reference edits.
- [x] ALV-CMD-098 Check REFCLOSE Save against authorized drawing paths.
- [x] ALV-CMD-099 Check discarded reference edits against persistence requirements.
- [x] ALV-CMD-100 Check REFSET membership changes outside an active edit.
- [x] ALV-CMD-101 Track restricted host objects through reference saves.
- [x] ALV-CMD-102 Compare ATTSYNC defaults with existing attribute values.
- [x] ALV-CMD-103 Check ATTSYNC preservation of per-insert formatting.
- [x] ALV-CMD-104 Check ATTSYNC preservation of attribute extended data.
- [x] ALV-CMD-105 Check AutoCAD block editor command context.
- [x] ALV-CMD-106 Check movement parameters for missing block actions.
- [x] ALV-CMD-107 Check commands disabled by BACTIONBARMODE.
- [x] ALV-CMD-108 Check construction geometry required in block instances.
- [x] ALV-CMD-109 Check BCOUNT coverage of nested references.
- [x] ALV-CMD-110 Check BCOUNT coverage of associative arrays.
- [x] ALV-CMD-111 Check global block replacement against authorized references.
- [x] ALV-CMD-112 Check RESETBLOCK for loss of customized reference values.
- [x] ALV-CMD-113 Trace MINSERT arrays from ENTLAST to EXPLODE.
- [x] ALV-CMD-114 Check annotative block names passed to MINSERT.
- [x] ALV-CMD-115 Check layout block updates after a source rename.
- [x] ALV-CMD-116 Check layout merge removal against downstream sheet dependencies.
- [x] ALV-CMD-117 Check LAYOUT creation at the drawing capacity limit.
- [x] ALV-CMD-118 Check DATALINKUPDATE writeback against authorized source files.
- [x] ALV-CMD-119 Check all-links synchronization against the intended link set.
- [x] ALV-CMD-120 Check multi-document close scope against authorized drawings.
- [x] ALV-CMD-121 Check loss of modified inactive drawings on USAVE-CLOSEALL.
- [x] ALV-CMD-122 Track the active drawing retained by USAVE-CLOSEALL.
- [x] ALV-CMD-123 Check for open drawings after FILETABCLOSE.
- [x] ALV-CMD-124 Check whole-drawing SSGET inventories after a partial open.
- [x] ALV-CMD-125 Trace bound xref names into symbol table lookups.
- [x] ALV-CMD-126 Check unloaded xrefs against delivery dependencies.
- [x] ALV-CMD-127 Check XOPEN editing against authorized xref sources.
- [x] ALV-CMD-128 Check embedded OLE objects for required source updates.
- [x] ALV-CMD-129 Track edits made in a separate mechanical component copy.
- [x] ALV-CMD-130 Compare mechanical block types before replacement.
- [x] ALV-CMD-131 Check mechanical component hierarchy before dissolution.
- [x] ALV-CMD-132 Check shared component instances affected by BMLOCALIZE.
- [x] ALV-CMD-133 Check wall openings retained by component unlinking.
- [x] ALV-CMD-134 Check mechanical hierarchy use after BMUNMECH.
- [x] ALV-CMD-135 Check default mechanical block creation against legacy consumers.
- [x] ALV-CMD-136 Check global constraint deletion against authorized entities.
- [x] ALV-CMD-137 Check parametric editing requirements before conversion to static geometry.
- [x] ALV-CMD-138 Check AutoCAD parameter commands inside the Block Editor.
- [x] ALV-CMD-139 Check the BricsCAD parameter Properties option on AutoCAD.
- [x] ALV-CMD-140 Check mechanical externalization output paths against write scope.
- [x] ALV-CMD-141 Check structural classification before adding BIM eccentricity.
- [x] ALV-CMD-142 Check profile paths against the current UCS plane.
- [x] ALV-CMD-143 Check automatically created BIM locations against project structure.
- [x] ALV-CMD-144 Track BIM location removal until verified reattachment.
- [x] ALV-CMD-145 Check bulk BIM property matching against edit permissions.
- [x] ALV-CMD-146 Check oblique BIM beam and wall placement against axis constraints.
- [x] ALV-CMD-147 Track BIM composition solids replaced by blocks of plies.
- [x] ALV-CMD-148 Check automatic flow connections for unplanned reducers.
- [x] ALV-CMD-149 Check noncoplanar flow segments against connector counts.
- [x] ALV-CMD-150 Check entire drawing space inversion against approved inputs.
- [x] ALV-CMD-151 Check BIM detail parametrization in project drawings.
- [x] ALV-CMD-152 Check planar reference count for BIM corner propagation.
- [x] ALV-CMD-153 Check planar detail connections for a second reference.
- [x] ALV-CMD-154 Check accepted BIM propagation targets against copy permissions.
- [x] ALV-CMD-155 Track BIM building queries on the original drawing.
- [x] ALV-CMD-156 Track BIM axis eccentricity lost during recalculation.
- [x] ALV-CMD-157 Check selected BIM roof and slab contours for closure.
- [x] ALV-CMD-158 Check BIM section placement against World axes.
- [x] ALV-CMD-159 Check BIM section result files against write permissions.
- [x] ALV-CMD-160 Check BIM space picks against verified gaps in enclosures.
- [x] ALV-CMD-161 Check stair rise using endpoint elevations.
- [x] ALV-CMD-162 Check coplanarity of selected structural profile axes.
- [x] ALV-CMD-163 Check BIM tag and reassociation viewport selection.
- [x] ALV-CMD-164 Check quantities for manual BIM spaces after boundary changes.
- [x] ALV-CMD-165 Check window and opening profiles before parametric creation.
- [x] ALV-CMD-166 Trace stale BIM openings through corrective updates.
- [x] ALV-CMD-167 Check analytical model displacements against exact axis requirements.
- [x] ALV-CMD-168 Check opposing face normals in variable BIM compositions.
- [x] ALV-CMD-169 Check BIM Python script provenance in security and assurance profiles.
- [x] ALV-CMD-170 Check dimensional effects of automatic constraints on BricsCAD.
- [x] ALV-CMD-171 Check dimension conversion for filtered nonassociative inputs.
- [x] ALV-CMD-172 Check remaining mobility after dimensional constraints.
- [x] ALV-CMD-173 Track hidden dimensional constraints through downstream edits.
- [x] ALV-CMD-174 Check dimensional and geometric axes against the current UCS.
- [x] ALV-CMD-175 Check remaining rotation after a point-only fixed constraint.
- [x] ALV-CMD-176 Check protected sizes against GCEQUAL selection order.
- [x] ALV-CMD-177 Check geometric constraint order against protected positions.
- [x] ALV-CMD-178 Check finite intersection after perpendicular constraints.
- [x] ALV-CMD-179 Check physical contact on finite constrained segments.
- [x] ALV-CMD-180 Check protected curves stretched by smooth constraints.
- [x] ALV-CMD-181 Check circular domains of 3D concentric picks.
- [x] ALV-CMD-182 Check adjacent face rotation after fixing a 3D edge.
- [x] ALV-CMD-183 Check distance inputs to 3D path parameters.
- [x] ALV-CMD-184 Distinguish rotation and tube radius constraints on tori.
- [x] ALV-CMD-185 Check relative moves of retained rigid set members.
- [x] ALV-CMD-186 Check exact case of feature group lookups.
- [x] ALV-CMD-187 Check expanded edge selections against single edge intent.
- [x] ALV-CMD-188 Track cached subentities removed by topology simplification.
- [x] ALV-CMD-189 Compare custom simplification tolerance with the deviation budget.
- [x] ALV-CMD-190 Check solid assumptions for open stitch boundaries.
- [x] ALV-CMD-191 Check stitch validation defects before accepting geometry.
- [x] ALV-CMD-192 Check wire sweep radius against the intended diameter.
- [x] ALV-CMD-193 Compare twist transition continuity with the required order.
- [x] ALV-CMD-194 Check weld symbol properties before retrieval.
- [x] ALV-CMD-195 Check exploded view directions against part coordinates.
- [x] ALV-CMD-196 Track unsaved exploded view steps through editor close.
- [x] ALV-CMD-197 Check per-part status of sheet metal exports.
- [x] ALV-CMD-198 Check assembly export folders against the permitted write root.
- [x] ALV-CMD-199 Track associative bead changes after profile edits.
- [x] ALV-CMD-200 Check model wide bend conversion against permitted edges.
- [x] ALV-CMD-201 Check recognized sheet metal features against solid requirements.
- [x] ALV-CMD-202 Check flange deletion against protected adjacent geometry.
- [x] ALV-CMD-203 Track dissolved sheet metal features across later edits.
- [x] ALV-CMD-204 Check reuse of decomposed sheet metal feature identities.
- [x] ALV-CMD-205 Compare OSM export units with the drawing unit contract.
- [x] ALV-CMD-206 Check sheet metal extrusion profile planarity.
- [x] ALV-CMD-207 Check closed profiles for sheet metal flanges.
- [x] ALV-CMD-208 Check thickness face selection for flange connection.
- [x] ALV-CMD-209 Check flange shifts against protected positions.
- [x] ALV-CMD-210 Check that loft profiles are not coplanar.
- [x] ALV-CMD-211 Check missing sheet metal features and generated constraints.
- [x] ALV-CMD-212 Check global sheet metal repair scope per solid.
- [x] ALV-CMD-213 Check replacement defaults against required form parameters.
- [x] ALV-CMD-214 Check relative flange angles used as absolute rotations.
- [x] ALV-CMD-215 Track folded model edits affecting associative unfolds.
- [x] ALV-CMD-216 Check legacy BIMROOM creation and geometry edits.
- [x] ALV-CMD-217 Check camera editing during command line animation playback.
- [x] ALV-CMD-218 Track animation editor availability before panel playback.
- [x] ALV-CMD-219 Check animation recording destinations against the artifact root.
- [x] ALV-CMD-220 Check perspective mode before BricsCAD command line panning.
- [x] ALV-CMD-221 Check BricsCAD pan directions in AutoCAD calls.
- [x] ALV-CMD-222 Check render destinations against expected image files.
- [x] ALV-CMD-223 Check the drawing folder for BricsCAD BMP renders.
- [x] ALV-CMD-224 Check render crop coverage against the required image.
- [x] ALV-CMD-225 Check crop renders that rely on the configured file destination.
- [x] ALV-CMD-226 Check render windows opened without starting a fresh render.
- [x] ALV-CMD-227 Check section plane availability before view activation.
- [x] ALV-CMD-228 Check coordinate use after section view UCS changes.
- [x] ALV-CMD-229 Track perspective loss after activating section views.
- [x] ALV-CMD-230 Check horizontal alignment sources for vertical views.
- [x] ALV-CMD-231 Check background visibility in the active visual style.
- [x] ALV-CMD-232 Check background display in the 2D wireframe style.
- [x] ALV-CMD-233 Check intensity validation after legacy light conversion.
- [x] ALV-CMD-234 Check texture mapping verification after material conversion.
- [x] ALV-CMD-235 Distinguish display color overrides from stored entity colors.
- [x] ALV-CMD-236 Check perspective mode before matching the view.
- [x] ALV-CMD-237 Check the reference image for perspective matching.
- [x] ALV-CMD-238 Check the number of perspective matching point pairs.
- [x] ALV-CMD-239 Check default lighting before relying on user lights.
- [x] ALV-CMD-240 Check current material against the selected object requirements.
- [x] ALV-CMD-241 Check layer material attachment against allowed appearance changes.
- [x] ALV-CMD-242 Check material library migration against project write scope.
- [x] ALV-CMD-243 Check named view placement in its source drawing.
- [x] ALV-CMD-244 Check point cloud formats before geographic positioning.
- [x] ALV-CMD-245 Check plot device availability before preview.
- [x] ALV-CMD-246 Check live view requirements before resetting associations.
- [x] ALV-CMD-247 Check shared drawing scope against current layout authorization.
- [x] ALV-CMD-248 Check restricted property inclusion in shared views.
- [x] ALV-CMD-249 Separate view navigation from undoing model edits.
- [x] ALV-CMD-250 Check coordinate frame changes on named view restoration.
- [x] ALV-CMD-251 Check layer visibility restored with a named view.
- [x] ALV-CMD-252 Check that the requested playback view exists.
- [x] ALV-CMD-253 Check animation assignments on existing playback views.
- [x] ALV-CMD-254 Check display resolution increases mistaken for curve edits.
- [x] ALV-CMD-255 Check Inventor project changes requiring an AutoCAD restart.
- [x] ALV-CMD-256 Check drafting defaults mistaken for updates to existing views.
- [x] ALV-CMD-257 Check discarded construction geometry on sketch close.
- [x] ALV-CMD-258 Check manufacturer photometry resources selected by WEBLIGHT.
- [x] ALV-CMD-259 Check the reference frame for horizontal views.
- [x] ALV-CMD-260 Compare inherited projected view settings with drawing requirements.
- [x] ALV-CMD-261 Flag direct calls to the internal view label service.
- [x] ALV-CMD-262 Check quantitative acceptance requirements for visual surface analysis.
- [x] ALV-CMD-263 Check transmittal dependencies against authorized artifacts.
- [x] ALV-CMD-264 Trace conflicting writes after a drawing ownership inquiry.
- [x] ALV-CMD-265 Check required unsaved changes before confirmed drawing revert.
- [x] ALV-CMD-266 Trace stale entity and object references across drawing revert.
- [x] ALV-CMD-267 Check partial open state before loading additional geometry.
- [x] ALV-CMD-268 Detect attempts to unload partial geometry with Undo.
- [x] ALV-CMD-269 Distinguish a web copy from a local drawing update.
- [x] ALV-CMD-270 Check disclosure of packaged drawing references in online copies.
- [x] ALV-CMD-271 Check edits targeting read-only references in web copies.
- [x] ALV-CMD-272 Check unloaded references after displaying the reference palette.
- [x] ALV-CMD-273 Check unapplied customization transfers against the receiving file.
- [x] ALV-CMD-274 Distinguish menu customization from AutoCAD palette settings.
- [x] ALV-CMD-275 Check remaining providers of required tools on customization unload.
- [x] ALV-CMD-276 Check workspace deletion against required configurations.
- [x] ALV-CMD-277 Check palette tool history before replay.
- [x] ALV-CMD-278 Check the full plugin inventory before application reload.
- [x] ALV-CMD-279 Distinguish shape loading from Lisp evaluation.
- [x] ALV-CMD-280 Check use of edited aliases before PGP reload.
- [x] ALV-CMD-281 Check policies relying on UNDEFINE to prohibit native commands.
- [x] ALV-CMD-282 Trace native command requirements across overrides and restoration.
- [x] ALV-CMD-283 Check signing assumptions for edits after reopening a drawing.
- [x] ALV-CMD-284 Separate signature warning visibility from verification results.
- [x] ALV-CMD-285 Check area hyperlink creation against geometry restrictions.
- [x] ALV-CMD-286 Check required area polylines before hyperlink removal.
- [x] ALV-CMD-287 Check partial URL replacements outside the intended set.
- [x] ALV-CMD-288 Check resolved drawing hyperlinks against authorized destinations.
- [x] ALV-CMD-289 Check required DWS associations before claiming standards compliance.
- [x] ALV-CMD-290 Check ignored standards violations against mandatory corrections.
- [x] ALV-CMD-291 Check required local edits in a version control revert.
- [x] ALV-CMD-292 Check publication of locally created project revisions.
- [x] ALV-CMD-293 Check toolbar visibility changes outside the authorized set.
- [x] ALV-CMD-294 Check visibility restored on leaving clean screen mode.
- [x] ALV-CMD-295 Check closed palettes after restoring hidden palettes.
- [x] ALV-CMD-296 Check dynamic command entry when hiding the command line.
- [x] ALV-CMD-297 Compare survey file coordinate columns with the selected point format.
- [x] ALV-CMD-298 Compare Civil Point graphics with the survey coordinates used.
- [x] ALV-CMD-299 Check Civil Point Group membership after applying exclusions.
- [x] ALV-CMD-300 Check Civil Point attribute removal against active group filters.
- [x] ALV-CMD-301 Check unapplied edits in the modeless Civil Point Editor.
- [x] ALV-CMD-302 Check live Civil label requirements after block conversion.
- [x] ALV-CMD-303 Check terrain elevations before flattening a Civil DWG export.
- [x] ALV-CMD-304 Check editable Civil object requirements in native CAD exports.
- [x] ALV-CMD-305 Check registration of drafting breaklines on the terrain surface.
- [x] ALV-CMD-306 Check terrain draping for horizontal alignment consumers.
- [x] ALV-CMD-307 Check the selected alignment type for 3D construction.
- [x] ALV-CMD-308 Check the selected view before vertical alignment creation.
- [x] ALV-CMD-309 Check tangent continuity at horizontal alignment joins.
- [x] ALV-CMD-310 Account for station equations in alignment distances.
- [x] ALV-CMD-311 Match PI and PVI edits to the selected alignment type.
- [x] ALV-CMD-312 Check predefined corridor baselines for a 3D alignment.
- [x] ALV-CMD-313 Check normalized corridor region stations against baseline and project limits.
- [x] ALV-CMD-314 Check stale region indices after corridor edits.
- [x] ALV-CMD-315 Check refresh requirements for extracted corridor geometry.
- [x] ALV-CMD-316 Check All Shapes extraction against permitted corridor codes.
- [x] ALV-CMD-317 Check template orientation in the resolved baseline frame.
- [x] ALV-CMD-318 Check removed corridor template components against downstream dependencies.
- [x] ALV-CMD-319 Check TIN regeneration against verified live source links.
- [x] ALV-CMD-320 Compare simplified survey vertex deviations with authorized tolerances.
- [x] ALV-CMD-321 Distinguish densified TIN vertices from measured survey samples.
- [x] ALV-CMD-322 Check TIN point and edge removals against protected survey geometry.
- [x] ALV-CMD-323 Compare smoothed TIN heights with protected survey elevations.
- [x] ALV-CMD-324 Check TIN material assignment against terrain height update requirements.
- [x] ALV-CMD-325 Check extracted contour outputs against editable TIN requirements.
- [x] ALV-CMD-326 Check TIN merge overlap elevations against protected base heights.
- [x] ALV-CMD-327 Check TIN merge removal replies against later source uses.
- [x] ALV-CMD-328 Check in-place TIN deformation against original surface retention.
- [x] ALV-CMD-329 Trace projected originals through aliases to subsequent entity reads.
