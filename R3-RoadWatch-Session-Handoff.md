# R3 RoadWatch — Engineering Session Handoff

**Handoff date:** 25 December 2026  
**Project status:** Frontend concept prototype created; product architecture and Agent-OS reuse plan established; native Android implementation has not started.  
**Priority:** Preserve existing work, review the UI prototype, complete the remaining read-only Agent-OS checks, then establish a separate RoadWatch repository and implementation plan.

---

## 1. Executive summary

The project is to create **R3 RoadWatch**, a lightweight, standalone Android driving-awareness application with a modern, futuristic R3 visual identity.

The user’s intended architecture is:

- RoadWatch must be its **own application and repository**, not a screen or feature embedded inside Agent-OS.
- It should reuse selected Agent-OS engineering logic, patterns, contracts, automation and quality resources where those components are proven appropriate.
- It must remain lightweight and operational when Agent-OS is offline or unavailable.
- Agent-OS should act as a development/orchestration foundation, not as a required runtime dependency inside the Android app.
- The initial product is phone-only: no radar detector, Bluetooth adapter, USB accessory or other external hardware.
- The first UI milestone has been produced as a standalone HTML prototype. It is a design/interaction reference, **not** the production Android application.

The project must be developed with evidence-based gates, backups, isolated changes, independent review and tests. “99% accurate” is an engineering aspiration to be translated into separate measurable targets; it is not a guarantee of real-world police-report accuracy.

### Essential technical boundary

A normal Android phone cannot reliably receive police X-, K- or Ka-band radar transmissions using its built-in hardware. Without a dedicated RF receiver, RoadWatch cannot truthfully claim physical radar detection. The phone-only product can provide GPS-based speed and proximity features, fixed-camera information, community-submitted police sightings, road hazards and other validated location intelligence.

Every report must be labelled according to its evidence and freshness. A crowdsourced sighting is not proof that police are currently present.

---

## 2. Current deliverables — verified files

Two prototype artifacts are available as separate downloads in the originating conversation.

| Artifact | Exact path in build workspace | Size | SHA-256 |
|---|---|---:|---|
| Standalone HTML prototype | `/mnt/data/R3-RoadWatch-UI-Prototype.html` | 47,988 bytes | `451b936658a7dff0e2d7d387e9ee0a9e2200fba885dc2a77cb8f47ad22542781` |
| Source package ZIP | `/mnt/data/R3-RoadWatch-UI-Prototype.zip` | 13,211 bytes | `1e44768b1aa5adf215cafaac49b99599e694ea066f2b225e98cd50376a3d450d` |

The ZIP was inspected. It contains:

```text
r3_roadwatch_ui_prototype/
├── README.md          # 1,508 bytes
└── index.html         # 47,988 bytes
```

`unzip -t` completed successfully with no archive errors. The ZIP contains three entries including its root directory entry.

### Prototype features implemented

- Dashboard, map, reports and settings navigation.
- Simulated speed/trip dashboard.
- Start/stop demo-drive state.
- Sample police, camera and road-hazard entries.
- Report submission modal.
- Report-category filtering.
- Sample map-marker interactions.
- Preview preference toggles.
- Browser text-to-speech preview, with an explicit demo message.
- Responsive layout and reduced-motion styling.
- R3 visual tokens: Neon Native Green `#B7FF00`, Midnight Black `#080808`, Graphite `#242424`, Titanium Silver `#E6E6E6`, and White `#FFFFFF`.

### Prototype limitations — do not misrepresent these

The prototype README and source inspection confirm:

- Speed, trip, coordinates, distances, reports and map positions are sample/demo data.
- It does not request or read GPS location.
- It does not detect radar signals or connect to a radar detector.
- It does not connect to live police-report or camera feeds.
- It does not provide real navigation.
- It does not send or store reports remotely.
- User-created report entries exist only in in-memory browser state and are lost when the page is reloaded.
- It does not use Web Bluetooth, `localStorage`, IndexedDB or `fetch`.
- It contains no remote asset URLs or third-party runtime dependencies.
- It is intended as a design reference for a native Kotlin/Jetpack Compose application, not a production WebView wrapper.

### Static verification performed for this handoff

The following checks were rerun against the exact files in the current working environment:

1. HTML parsed successfully using Python’s standard-library `HTMLParser`.
2. The inline JavaScript passed `node --check`.
3. The document contains 32 IDs; all 32 are unique (no duplicate IDs).
4. Structural count: 24 buttons, 1 form, 3 inputs and 2 select elements.
5. The ZIP archive passed `unzip -t`.
6. SHA-256 hashes were calculated for both artifacts and recorded above.

**Not yet verified:** visual appearance in an actual browser session, responsive behavior on a physical Android screen, accessibility with assistive technology, and real-device interaction. A previous attempt at automated headless-browser screenshot testing timed out. Do not claim visual/browser acceptance until those checks are successfully performed.

---

## 3. Agent-OS repository — exact observed state

**Repository path:** `/home/r3/Agent-OS`  
**Branch:** `main`  
**HEAD:** `2cebd22fadb47c3184996bb80d0fdcef0ece50f9`  
**Upstream:** `origin/main`  
**Observed relationship:** 0 commits behind and 2 commits ahead of `origin/main`.  
**Observed working tree:** clean; `git status` printed `## main...origin/main [ahead 2]`.

The two local commits are unpublished relative to the configured upstream. They must be preserved.

| Commit | Subject | Files affected |
|---|---|---|
| `89d7f22efabe5ab8844007121c3d6469e70761d6` | Bundle the runtime worker during build | `packages/runtime/package.json` |
| `2cebd22fadb47c3184996bb80d0fdcef0ece50f9` | Fix worker lifecycle handling in AgentRunner | `packages/runtime/src/agent-runner.ts` |

The upstream-to-HEAD diff summary showed 142 insertions and 98 deletions across those two files. `git diff --check` reported no whitespace errors.

### What has and has not been reviewed

- The first commit changes the runtime build script to run TypeScript compilation and then bundle `src/worker-entry.ts` with esbuild as a Node CJS bundle at `dist/worker-entry.bundle.cjs`.
- The second commit changes `AgentRunner` worker lifecycle handling. The pasted `git show` output was truncated during the displayed diff. The full lifecycle change has **not** been semantically reviewed in this session.
- No build or test was run as part of the read-only audits.
- Do not push, amend, reset, rebase, cherry-pick, switch branches, clean or discard these commits without a separate reviewed decision and backup plan.

### Agent-OS workspace facts observed

- Root package: `agent-os-ecosystem`, version `1.0.0`, private ESM package.
- Root scripts include `build`, `dev`, `test`, `tsc`, `typecheck`, `lint` and `test:coverage`.
- Root `build` runs `pnpm -r build`.
- Root `test` runs `pnpm -r test`.
- Root `tsc` runs `pnpm -r tsc --noEmit`.
- Root `typecheck` runs plain `tsc --noEmit`.
- Workspace definitions include `packages/*` and `apps/*`.
- Lockfile version is `9.0`.
- The root `package.json` output did not declare an exact `packageManager` field or Node `engines` constraint.
- The workspace inventory showed many packages, including `core`, `events`, `api-types`, `evidence-engine`, `rbac`, `telemetry`, `sdk`, `runtime`, `cli`, `db`, `memory`, `scheduler` and others. Their suitability for RoadWatch has not yet been established.

---

## 4. Agent-OS CLI diagnostic — resolved explanation, incomplete product validation

The user ran:

```bash
node packages/cli/src/index.ts doctor 2>&1 || true
```

It failed with:

```text
ERR_MODULE_NOT_FOUND
Cannot find module '/home/r3/Agent-OS/packages/cli/src/commands/approve.js'
imported from .../packages/cli/src/index.ts
```

The source tree contains `packages/cli/src/commands/approve.ts` and `reject.ts`; the CLI entry source imports them using `.js` specifiers. The CLI package manifest declares its executable as `./dist/index.js` and its build script as `tsc`.

The direct invocation ran the TypeScript source entry rather than the declared compiled executable. Node then attempted to resolve `approve.js` alongside the TypeScript source, where the listed file is `approve.ts`. This explains the observed missing-module error without proving that the compiled CLI is healthy or unhealthy.

A further issue: the inspected CLI entry registers the commands `approve`, `reject` and `status`. It does **not** register a `doctor` command. The existing CI workflow’s “Verify agos doctor” step is therefore not a valid success check based on the source inspected. It also ends in `|| true`, which masks any nonzero exit status.

**Do not rerun the source command or attempt a repair yet.** Next inspect whether the expected `dist/index.js` and compiled command files exist, inspect `packages/cli/tsconfig.json`, and establish the intended CLI build/run procedure. Do not build until the repository’s preservation and resource plan authorizes it.

---

## 5. CI findings requiring a later design decision

Two workflow files were inspected: `.github/workflows/ci.yml` and `.github/workflows/test.yml`.

Observed differences and gaps:

1. `ci.yml` uses pnpm 10 and Node 20; `test.yml` uses pnpm 11 and Node 22.
2. The lockfile is version 9.0, but the root package does not pin the package manager version.
3. `ci.yml` invokes `pnpm typecheck`, which maps to the root plain `tsc --noEmit` script. The root also defines a distinct recursive `tsc` script. Whether the current workflow fully checks every intended workspace package must be verified against the TypeScript project references and package configurations.
4. The CLI smoke step invokes `doctor` directly from the source entry, while `doctor` is not registered by the inspected CLI source. The `|| true` suffix means the step cannot fail the workflow for that command failure.
5. There is no Android/Gradle build workflow in the supplied workflow files.
6. The test workflow starts a PostgreSQL 16 service and runs workspace tests and coverage.

These are reasons to improve and validate the pipeline before trusting it as a release gate. They are not authorization to edit current workflows.

---

## 6. Sensitive and stateful Agent-OS files — preservation warning

The audit classified these files:

| File | Observed state | Required handling |
|---|---|---|
| `.env` | Exists, 180 bytes, mode 600, ignored, not tracked | Never display or paste contents; preserve permissions. |
| `ENV_REFERENCE.env` | Tracked, 2,025 bytes, mode 644 | Review for secret patterns without printing values. |
| `agent-os.db` | Tracked, 16,384 bytes, mode 644 | Treat as stateful data; do not modify/delete. |
| `agent-os.db-shm` | Tracked, 32,768 bytes, mode 644 | Do not delete or alter. |
| `agent-os.db-wal` | Tracked, 0 bytes, mode 644 | Do not assume it is safe to remove merely because it is empty. |

The SQLite files were tracked from the initial repository commit `a39164be` according to the displayed history. Their being tracked does not establish whether they are fixtures or live state. A separate database lifecycle/backup investigation is required. Do not make an ordinary live-file copy of the SQLite database and assume it is consistent; use a SQLite-aware backup/checkpoint strategy only after the database’s usage and service state are understood.

The CI workflows and repository contain other stateful/runtime artifacts as well. Do not broadly clean files or “fix” repository hygiene during the RoadWatch work.

---

## 7. Chromebook / ChromeOS Linux environment — observed inventory

The latest read-only environment audit reported:

| Resource | Observed value |
|---|---|
| OS | Debian GNU/Linux 13 (trixie) |
| Kernel | Linux 6.6.147-09723-g76038b445ba2 |
| Architecture | `aarch64` / Debian `arm64` |
| CPU | 8 reported CPUs; Cortex-A55 and Cortex-A76 listed |
| Total RAM | 2.7 GiB |
| Available RAM at audit time | 508 MiB |
| Swap | 0 B |
| Filesystem | Btrfs on `/dev/vdb` |
| Device size reported by Btrfs | 13.50 GiB |
| Btrfs used | 3.01 GiB |
| Btrfs estimated free | 10.21 GiB |
| `df` display | 14G total, 3.1G used, 11G available (rounded) |

Available executables included Git 2.47.3, Node.js 22.24.0, npm, pnpm, Corepack, GitHub CLI and Python 3.13. `java`, `javac`, `gradle`, `adb` and `sdkmanager` were not found. Android SDK/Gradle user directories and Android environment variables were not present at audit time.

### Development environment decision

Use the Chromebook as the lightweight control/development machine for repository review, documentation, Agent-OS orchestration and lightweight source work. Do not install a full Android Studio + emulator stack into this constrained ARM64 container as the default approach.

Use a remote x86-64 build runner/CI environment for Android SDK, Gradle, compilation and emulator-based jobs. Use a physical Android device for GPS, permission, background execution, battery and real-world acceptance tests.

Do not choose exact Android Gradle Plugin, Gradle, JDK, compile SDK, target SDK or minimum SDK versions until they are verified against current official Android documentation and the selected dependency compatibility matrix.

---

## 8. Project directory discrepancy

The audits checked the following paths and did not find them:

```text
/home/r3/Projects
/home/r3/Projects/Agi-Suite
/home/r3/Projects/Experiments
/home/r3/Projects/Production
/home/r3/Projects/Backups
```

This establishes only that these exact paths were absent during the audit. It does **not** prove that Agi-Suite or prior work has been deleted. Do not create replacement directories or clone a replacement repository until a careful location check is authorized and performed.

A future RoadWatch checkout location must be chosen explicitly. Proposed location only (not created): a dedicated path such as `~/Projects/Experiments/R3-RoadWatch`, after the parent-directory plan and backups are confirmed.

---

## 9. Product architecture decision

### Separation of responsibilities

**Agent-OS:** development orchestration, planning, specialized code review, testing workflows, quality gates, traceability, build provenance and selected reusable engineering logic.

**R3 RoadWatch Android app:** native Kotlin/Jetpack Compose application, GPS and speed display, map experience, user-facing alerts, report submission, local data and offline cache.

**RoadWatch backend (optional/independent service):** community report intake, synchronization, report validation, rate limiting and data distribution. Community reporting/synchronization needs connectivity; core cached UI and offline functions should remain useful without it.

### Reuse policy

Treat Agent-OS packages as **candidates**, not dependencies already approved for reuse. Inspect each candidate’s:

- package manifest and dependency graph;
- public exports and API stability;
- build output and platform assumptions;
- unit/integration test quality;
- license and transitive license obligations;
- Node-specific or server-specific behavior;
- data model and security assumptions;
- memory/CPU overhead and maintenance burden.

Potential candidates for investigation include `packages/core`, `packages/events`, `packages/api-types`, `packages/evidence-engine`, `packages/rbac`, `packages/telemetry` and `packages/sdk`. No reuse decision has been approved yet.

Do not embed the full Agent-OS worker runtime, swarm runtime, scheduler, CLI, control plane or dashboard inside the Android client merely to reuse the ecosystem. RoadWatch should have its own lifecycle and release process.

For cross-language sharing, prefer language-neutral contracts (for example, reviewed OpenAPI/JSON Schema definitions) and generated Kotlin/TypeScript types where suitable. Do not attempt to import ordinary TypeScript workspace packages directly into Kotlin.

### Proposed initial product capabilities

1. GPS-based speed and trip display.
2. Nearby community-submitted police sightings.
3. Fixed speed-camera and red-light-camera information from validated data sources.
4. Road-hazard reports.
5. Distance-, direction- and freshness-aware notifications.
6. Voice alerts and configurable accessibility controls.
7. Local caching for offline use.
8. Report submission, corroboration, expiration and abuse controls.
9. Transparent source labels and report confidence.
10. Privacy controls and minimal permission collection.

The map provider, data sources, backend stack, Android package ID and distribution strategy remain unselected.

---

## 10. Accuracy, reliability and product-trust requirements

Do not advertise one aggregate “99% accurate” number. Define independent metrics and test datasets for each function.

Proposed quality framework (targets are proposals, not achieved results):

- Every critical user requirement maps to implementation, tests and acceptance evidence.
- Every mandatory release gate passes before release.
- No unresolved critical security issue at release.
- Crash-free session objective may be set at 99% or better after sufficient field data exists.
- Camera-coordinate accuracy is measured against authoritative/validated coordinates.
- GPS distance and speed behavior is tested on physical devices under varied reception conditions.
- Police-report quality is measured against independently verified, time-bounded outcomes; unverified crowdsourced reports remain labelled unverified.
- Report age, direction, distance, duplicate reports, corroboration and source provenance influence alert ranking.
- The app must distinguish a reported sighting, corroborated report, historical enforcement location and verified fixed camera.

A confidence score is not the same as a probability unless it is calibrated against a representative, labelled dataset. Avoid presenting arbitrary scores as scientifically validated probabilities.

---

## 11. Four-pass verification record for this handoff

This handoff was cross-checked in four passes:

### Pass 1 — Repository and environment facts

Compared the handoff against the user-provided Phase 0, Agent-OS integrity and Gate 4 terminal outputs. Exact branch, HEAD, upstream relationship, two local commits, workspace scripts, workflows, CLI source layout, database tracking state, system architecture, RAM and storage were captured with their observed limitations.

### Pass 2 — Prototype artifact integrity

Confirmed both artifact paths exist in the current working environment; recorded byte sizes and SHA-256 hashes; listed ZIP contents; ran archive integrity test successfully.

### Pass 3 — Frontend static checks

Parsed the HTML, checked inline JavaScript syntax with Node, counted structural elements, confirmed 32 unique IDs, and inspected for GPS, Bluetooth, remote fetches, persistent browser storage and external remote assets. The source confirms these integrations are not present.

### Pass 4 — Gap and risk review

Explicitly recorded the incomplete runtime commit review, CLI source/build distinction, nonexistent `doctor` command in the inspected source, invalid CI smoke-check behavior, SQLite tracked-file concern, CI toolchain mismatch, ARM64/RAM limitations, missing project paths and lack of physical-device/browser visual acceptance.

**Verification scope limitation:** These checks establish the integrity and documented state of the supplied material. They do not prove that the current Agent-OS build passes, that all Agent-OS code is correct, or that the prototype’s visual design has been accepted on target devices.

---

## 12. Mandatory safety and preservation rules for the next session

Until a separate authorization follows a completed plan:

- Do not modify Agent-OS source, manifests, workflows, lockfiles or Git history.
- Do not push the two local commits.
- Do not run `git reset`, `git clean`, rebase, cherry-pick or branch-switch operations.
- Do not run broad dependency installation or workspace builds in the Chromebook container.
- Do not install Android Studio/emulator/SDK into this container as an exploratory step.
- Do not delete, move, overwrite or casually copy Agent-OS SQLite files.
- Do not display or paste `.env` contents or credentials.
- Do not claim `doctor` works; the inspected CLI source has no `doctor` command.
- Do not rerun `node packages/cli/src/index.ts doctor`.
- Do not create the RoadWatch repository, directories, GitHub repository or cloud resources until the plan and location are confirmed.
- Do not treat any prototype sample report, speed, coordinate or camera as real information.
- Do not imply phone-only X/K/Ka radar detection.
- Do not run the prototype as a driving aid or rely on its demo alerts on public roads.

Use read-only inspection first. Before any eventual edit: document scope, inspect target files, assess risks, preserve a recoverable baseline, work on an isolated RoadWatch branch/repository and review the complete diff. Never claim a tool succeeded unless its result was observed.

---

## 13. Recommended next-session execution order

### Gate A — Review the visual baseline

1. Open `R3-RoadWatch-UI-Prototype.html` in a desktop browser.
2. Inspect dashboard, map, reports, report modal and settings.
3. Review at narrow phone dimensions and larger displays.
4. Check keyboard and assistive-technology behavior where possible.
5. Record requested visual/interaction changes. Do not silently change the product scope.

### Gate B — Finish Agent-OS read-only inspection

1. Inspect `packages/cli/tsconfig.json` and check whether `packages/cli/dist/index.js` plus compiled command modules exist.
2. Establish the correct build/run strategy for the CLI; do not use the source invocation that failed.
3. Review the complete second local commit diff and the complete runtime worker entry/build path.
4. Inspect package metadata, exports, dependency graphs, licenses and tests for each proposed reusable Agent-OS component.
5. Determine whether the SQLite DB/SHM files are fixtures or operational state, and design an appropriate backup strategy before changing anything.
6. Review all existing CI jobs and propose corrected, enforceable quality gates. Do not edit the workflows during inspection.

### Gate C — Produce the RoadWatch engineering specification

Before creating the app repository, specify:

- Android user journeys and screen behavior;
- UI design tokens, components, typography and interaction states;
- Android architecture and module boundaries;
- minimum/target SDK and build-tool matrix, verified from current official sources;
- map provider and licensing/attribution requirements;
- US camera and road-data source coverage, update frequency and terms;
- police-report provenance, moderation, expiry and confidence model;
- privacy/data-retention policy and permission justification;
- offline behavior and backend availability requirements;
- performance/battery targets;
- unit, integration, UI, security and physical-device test plans;
- measurable acceptance criteria and release/rollback gates.

### Gate D — Establish the independent repository and remote build

Only after Gates A–C are accepted:

1. Confirm the intended project parent path; note that `~/Projects` was absent at the last audit.
2. Create a new, separate RoadWatch repository with an explicit backup and Git strategy.
3. Establish pinned Kotlin/Gradle/Android build versions on an x86-64 CI runner.
4. Keep Agent-OS integration optional and outside the Android runtime.
5. Add CI with frozen dependency resolution, compile, unit tests, lint, dependency/license/security checks and artifact provenance.
6. Build the first native screen and compare against the approved HTML prototype.
7. Add GPS, local store and sample-data repository interfaces only after the UI baseline is accepted.
8. Add real data providers only after their coverage, license, terms, quality and update semantics are verified.

### Gate E — Field validation and production readiness

Validate on physical Android devices: location permission flows, GPS quality, speed calculation, background limits, battery impact, notification delivery, network loss, stale/duplicate reports, accessibility, privacy and crash behavior. Use controlled testing, not reliance on live enforcement events.

---

## 14. Copy/paste continuation brief for the next ChatGPT session

> Continue the R3 RoadWatch project from this handoff. Treat all repository and hardware details as the recorded baseline, not as permission to make changes. The user wants an independent, lightweight native Android application that selectively reuses Agent-OS logic/resources while remaining operational without Agent-OS. The initial HTML UI prototype and ZIP are companion artifacts; inspect them before proposing frontend changes. Preserve `/home/r3/Agent-OS` exactly as observed: branch `main`, HEAD `2cebd22fadb47c3184996bb80d0fdcef0ece50f9`, two unpublished local commits ahead of `origin/main`, clean working tree. Do not push, reset, clean, switch branches, install dependencies, build, alter tracked SQLite files, or expose environment secrets. The CLI `doctor` attempt failed because the TypeScript source was invoked directly and its `.js` import was absent from the source directory; inspected CLI source registers `approve`, `reject`, and `status`, not `doctor`; CI masks that command failure with `|| true`. The full AgentRunner commit diff remains to be reviewed. The ChromeOS container is Debian 13 ARM64 with only 2.7 GiB RAM and about 508 MiB available at the audit snapshot; no Java/Gradle/Android SDK/ADB were present. Use remote x86-64 CI for Android builds. First review the HTML prototype visually, complete remaining read-only Agent-OS/component/license/SQLite/CI inspections, and produce an approved architecture and test specification. Do not start implementation until the user approves the plan. Be explicit about known facts, unresolved questions and evidence; never guess or overstate accuracy. Phone-only Android cannot physically detect X/K/Ka radar signals.

---

## 15. Final state at handoff

**Completed:**

- Product direction clarified: independent phone-only Android app; Agent-OS provides selective development intelligence/resources.
- Initial R3 RoadWatch HTML frontend prototype created.
- Prototype ZIP created and integrity-checked.
- HTML/JavaScript static syntax and structure checks passed in this handoff session.
- Agent-OS, CI, CLI, Git and device limitations inventoried through user-supplied read-only terminal audits.
- Critical known gaps and preservation rules documented.

**Not completed:**

- Visual approval of the prototype on a real browser/device.
- Complete semantic review of both unpublished Agent-OS commits.
- Agent-OS package reuse/license/security review.
- SQLite state classification and safe backup plan.
- Corrected Agent-OS CI plan or implementation.
- RoadWatch repository creation.
- Native Kotlin/Jetpack Compose application.
- Android build pipeline.
- GPS integration, map provider, live feeds, report backend or production alert engine.
- Physical-device, field, battery, accessibility or production security testing.

**Next action:** Review the prototype visually, then complete the remaining read-only Agent-OS inspections. No repository modifications are currently authorized by this handoff.
