# R3 RoadWatch — Product Strategy & Execution Roadmap

- **Version:** 1.0
- **Prepared:** 2026-12-29
- **Product direction:** Trustworthy, hands-free road-awareness companion
- **Status:** Strategy and execution baseline; not a claim that the application is production-ready.

---

## 1. Executive decision

Build R3 RoadWatch as an **independent driving-awareness companion**, not as another full navigation application and not as a device that detects or guarantees police presence.

Its job is to help a driver become aware of relevant, time-sensitive road information along the direction of travel while leaving route planning to the navigation application the driver already prefers.

The product promise should be deliberately modest and testable:

> RoadWatch surfaces timely, location-relevant community reports and clearly communicates their age, direction, and verification status. Reports are informational, may be inaccurate, and are not emergency or official government information.

The strongest long-term asset would not be the visual radar. It would be a trusted, geographically useful, privacy-conscious road-information network supported by a reliable driving experience.

**Strategic recommendation:** preserve and harden the existing prototype and Supabase foundation; prove the data and safety model; then validate a native background-location path before promising continuous real-time alerts when the app is not in the foreground.

## 2. Evidence baseline — what is known and what is not

This section records the latest project evidence supplied in the conversation. It is not a fresh inspection of the user's local computer.

### 2.1 Established from prior audits

- The project checkout was `~/Downloads/R3-RoadWatch`, branch `main`, at commit `ef3fea8` (`feat: v5 UI with v2.1 styling, fix duplicate quick reports`) and one commit ahead of `origin/main` at the last reported Git check.
- The working tree contained important untracked artifacts and a deleted v2.1 HTML file. Those items must be preserved; no `git clean`, `git reset`, blanket restore, or `git add -A` is part of this plan.
- The v5 deliverable is a standalone HTML prototype. Its audited features included a driving interface, foreground GPS and simulated driving, direction-aware alerts and speech, wake lock/reduced-motion handling, an SVG radar visualization, filters/details/report sheet, Supabase submission, and a nearby-reports RPC.
- The current visualization is a custom SVG radar, not a geographic road map. MapLibre and Turf were not present in the audited v5 implementation.
- The frontend submission path calls `signInAnonymously()` when no session exists. Anonymous sign-in was previously confirmed disabled in the RoadWatch Supabase project, so this path is not ready to work until authentication is deliberately designed and tested.
- The original report migrations `20261228023000_create_reports.sql` and `20261228030000_fix_report_expiry.sql` were previously reported as deployed to the RoadWatch development project.
- The original hardening migration `20261228040000_harden_reports.sql` and retention migration `20261228041000_report_retention.sql` were local-only and not applied remotely at the last audit.
- The original hardening migration had two identified defects: coordinate construction occurred before safe validation, and the count-only rate limit was race-prone under concurrent insert transactions.
- `pg_cron` was available on the hosted development database but not installed at the last audit. The retention migration therefore has a separate prerequisite and must not be part of automatic core migration replay until that prerequisite is proven.
- The attempted local Supabase native stack was registered but never reached a running PostgreSQL service. The saved state had empty service instances/composition; no PostgreSQL process was visible; the archive cache contained only a lock file; no database files were initialized. Do not treat this as a successful local test.
- The Chromebook environment had no Docker, Podman, `psql`, or PostgreSQL server binaries and only about 245 MiB available RAM in the last inspection. Do not retry native startup on that evidence.

### 2.2 Current evidence status

| Area | Evidence status | Interpretation |
|---|---|---|
| v5 user interface | Prototype inspected in a previous audit | Demonstrable starting point, not a released mobile app |
| Foreground GPS/simulation | Present in the audited prototype | Requires real-device accuracy and stability testing |
| Background tracking | Not proven | Must not be advertised as reliable yet |
| Geographic basemap | Not present in audited v5 | Product feature remains to be implemented |
| Supabase schema | Core migrations previously deployed | Backend exists, but security/runtime gates remain |
| Public report submission | Authentication path blocked by disabled anonymous sign-in | Must design authentication before public pilot |
| Hardening patch | A local patch bundle was prepared and checksum-verified in this workspace | Not known to be applied to the user's checkout; SQL not run on PostgreSQL |
| CI database tests | Workflow and test suite included in the patch bundle | Not known to have run in GitHub Actions |
| Paying users / active users | No evidence supplied | No customer traction or business valuation can be claimed |

**Never infer that a previous local or remote state is unchanged.** Before applying the patch, use its guards and inspect the current `git status`, HEAD, source hashes, and resulting diff.

## 3. Product definition

### 3.1 Primary user problem

Drivers may want concise awareness of relevant temporary events near their current road and direction of travel without switching away from their primary navigation app or continuously looking at a phone.

### 3.2 Target users — hypotheses to validate

1. Regular commuters who travel a small set of routes.
2. Frequent drivers whose work involves significant time on the road.
3. Later, fleet operators that need aggregated, appropriately governed road-hazard intelligence.

These are target hypotheses, not validated customer segments. Validate them through interviews and pilot usage before expanding scope.

### 3.3 Product boundaries

**In scope for the first useful release**

- A deliberate, user-started driving session.
- Reliable location and heading/speed confidence handling.
- Nearby, direction-aware, time-sensitive community reports.
- Clear report age, category, direction, and verification state.
- Short, configurable audio alerts with duplicate suppression and cooldowns.
- A geographic map for pre-trip review and passenger use.
- Safe report submission when the vehicle is stopped or through a separately validated hands-free flow.
- Privacy controls and clear location permission explanations.

**Out of scope for the first release**

- Turn-by-turn navigation or route replacement.
- Claims of guaranteed police detection, official enforcement data, or guaranteed accuracy.
- Emergency dispatch or emergency-service replacement.
- Continuous user route-history collection.
- Fleet employee tracking or a fleet dashboard before individual privacy and consent rules are designed.
- Public user-to-user chat or unrestricted free-text feeds.

### 3.4 Trust language

Call user-submitted events **community reports** or **unverified reports** until corroborated. Do not describe a sighting as a confirmed detection unless there is a defined, auditable verification source.

Every alert should be capable of showing:

- Category and direction.
- Approximate age of the report.
- Whether it is unverified, corroborated, disputed, stale, or expired.
- Whether the driver's current heading is reliable enough to apply a direction filter.

Do not display reporter identity publicly. Do not imply that GPS proves a reporter was physically present.

## 4. Platform strategy — an explicit technical gate

### 4.1 Do not promise background reliability from the current HTML prototype

Browser geolocation is available in secure contexts and requires permission, but it does not provide a native guarantee that a page keeps executing or receiving timely location updates after the operating system backgrounds or suspends it. The current v5 foreground behavior is a prototype capability, not proof of a production-grade background service. See the [MDN Geolocation API reference](https://developer.mozilla.org/en-US/docs/Web/API/Geolocation).

The operating systems impose real constraints:

- **iOS:** the system can suspend most background apps. A real-time location app must deliberately use Core Location background support and the appropriate background capability/session, explain the behavior to the user, and handle termination/relaunch and queued updates. See [Apple's background location guide](https://developer.apple.com/documentation/corelocation/handling-location-updates-in-the-background) and [authorization guidance](https://developer.apple.com/documentation/corelocation/requesting-authorization-to-use-location-services).
- **Android:** background location is restricted, and long-running user-visible location work uses a correctly declared location foreground service with the required permissions and while-in-use constraints. Background services cannot simply be started from any arbitrary background state. See [Android background location](https://developer.android.com/develop/sensors-and-location/location/background) and [location foreground service requirements](https://developer.android.com/develop/background-work/services/fgs/service-types).
- **Capacitor:** its standard Geolocation plugin supports current/continuous position APIs, but its own documentation explicitly says it does not support background geolocation directly. A plugin alone is therefore not an acceptable proof of the RoadWatch background requirement. See [Capacitor Geolocation](https://capacitorjs.com/docs/apis/geolocation).

### 4.2 Architecture hypothesis to test, not a locked decision

Because the existing interface is an HTML/CSS/JavaScript prototype, the lowest-rewrite option worth testing is:

- Preserve the user interface as a web layer.
- Build a small Capacitor proof-of-concept shell.
- Implement native iOS Core Location handling and a native Android location foreground service through a maintained plugin or a carefully scoped custom native bridge.
- Keep location acquisition, background lifecycle handling, and local notification scheduling in native code when the WebView is not running.
- Expose only the minimum events/state to the web UI when it is active.

This is a hypothesis, not a final architecture decision. The technical spike must measure reliability, battery impact, permission friction, lifecycle behavior, and maintainability on real devices. If the bridge is brittle or cannot satisfy the lifecycle requirements, compare a native-first or React Native/Flutter approach before investing further.

### 4.3 Required platform spike before committing

The spike must prove, separately on a supported iPhone and Android device:

1. User explicitly starts a driving session while the app is foregrounded.
2. Location updates continue as designed after the app is backgrounded or the screen is locked, within OS policy.
3. The app handles permission downgrade, location services disabled, low-accuracy fixes, process termination, restart, and network loss.
4. Alerts are generated locally without requiring JavaScript to run continuously.
5. The user can stop tracking immediately and see clear active-tracking status.
6. Battery use is measured over a defined test drive, not estimated.
7. No trip-history data is retained by default.

Do not state “works in the background” until this test is passed on the supported device/OS matrix.

## 5. Technical architecture direction

### 5.1 Client

- Treat the existing v5 HTML as a design/interaction prototype to be decomposed, not as the final source architecture by assumption.
- Separate domain logic from the visual interface: location state, heading confidence, alert ranking, expiry/freshness, deduplication, user preferences, and report submission should be independently testable modules.
- Use a location provider adapter so browser simulation, foreground browser GPS, Android native location, and iOS Core Location can be tested without rewriting alert logic.
- Keep the map layer separate from the report/alert domain model.
- Avoid manual interaction while the vehicle is moving. Driving mode should emphasize audio, a minimal glanceable state, and a simple stop control; report creation and settings should be handled before departure or by a passenger/safely validated flow.

### 5.2 Map

The audited prototype currently uses an SVG radar visualization. A proper geographic map is a separate feature.

Before selecting a map implementation, make a small proof that establishes:

- Road geometry and labels are readable at driving-relevant scales.
- The map provider's tiles/styles may legally be used in the intended commercial product.
- Attribution requirements are met.
- Tile hosting, caching, quotas, and costs are understood.
- The map does not encourage drivers to interact with it while moving.

Do not assume that an open-source map renderer includes free production map tiles. Preserve the radar visualization as an optional diagnostic/compact view if it remains useful, but do not confuse it with a road map.

### 5.3 Backend and data flow

Keep Supabase/PostgreSQL/PostGIS as the current backend candidate until measurements justify a change.

- Use the nearby-report RPC as the controlled public read surface; do not grant direct table reads to clients as a shortcut.
- Query only around the device's current location and direction when the driving session is active.
- Avoid writing a breadcrumb trail of the driver's location to the backend.
- Keep precise report coordinates private to the database; public result coordinates should follow the approved precision-reduction policy.
- Apply short-lived report expiry server-side. Static camera records require a source, last-verified timestamp, and review process before being treated as permanent data.
- Filter and deduplicate results server-side or in a deterministic client service; do not send every database change to every driver.
- Benchmark the chosen Supabase Realtime pattern before using it broadly. Supabase notes that Postgres Changes performs authorization work per subscriber and recommends considering Broadcast for higher subscriber scale. See [Postgres Changes](https://supabase.com/docs/guides/realtime/postgres-changes) and [Realtime subscriptions](https://supabase.com/docs/guides/realtime/subscribing-to-database-changes).

### 5.4 Authentication and abuse prevention

The audited v5 submission code expects anonymous sign-in, while anonymous sign-in was disabled in the RoadWatch project at the last audit. Do not silently enable it.

Choose deliberately between:

- Anonymous/guest identities with CAPTCHA, strict RLS, report limits, cleanup of abandoned anonymous users, and a path to link a permanent identity; or
- A low-friction permanent identity flow such as email magic link or supported OAuth.

Supabase documents that anonymous users use the `authenticated` Postgres role, can lose their account when they sign out/clear data/change devices, and should be protected with CAPTCHA to reduce abuse. See [Supabase anonymous sign-ins](https://supabase.com/docs/guides/auth/auth-anonymous) and [CAPTCHA protection](https://supabase.com/docs/guides/auth/auth-captcha).

A per-user report limit is not a complete anti-abuse system because a bad actor may create multiple identities. Add server-side abuse signals, moderation, CAPTCHA/risk controls, and a way to dispute/report abuse before a public launch.

### 5.5 Data model additions to consider only after tests and specification

Do not add columns/tables merely because they sound useful. First define acceptance criteria and privacy impact. Candidate later concepts:

- Report status and moderation reason.
- Confirmation/dispute events with distinct-user constraints and abuse protections.
- Provenance/source/last-verified fields for static camera data.
- A minimal audit trail for moderation actions.
- Aggregated, privacy-preserving pilot telemetry that does not retain personal trip histories.

## 6. MVP feature contract

The first MVP is complete only when every row below is demonstrable on a real device and covered by an appropriate test.

| Capability | Acceptance condition |
|---|---|
| Driving session | User explicitly starts and stops it; visible status makes tracking state clear |
| Location | Real GPS is used; stale/low-accuracy fixes are surfaced and not treated as precise |
| Heading | Direction filtering is disabled or softened when heading confidence is insufficient |
| Nearby reports | Only current, relevant reports are returned; server enforces bounded radius and result count |
| Alert relevance | Alert uses category, freshness, direction confidence, distance and deduplication rules |
| Audio | Short, non-repeating speech/audio cues; mute and quiet preferences work |
| Background behavior | Meets the native lifecycle spike on the published device matrix |
| Map | Geographic road map uses an identified, licensed tile/style source and correct attribution |
| Report submission | Authenticated and authorized end-to-end; no camera submissions from ordinary users |
| Moderation/trust | Report age and status are visible; disputed/stale reports are handled deterministically |
| Offline/network loss | App displays connection/data freshness honestly; it does not label stale cached data as live |
| Privacy | No route history by default; location use and retention are documented and controllable |
| Security | RLS, grants, definer functions, rate limiting, retention and concurrency tests pass |

## 7. Development gates — execute in this order

### Gate 0 — Preserve and harden the database

**Objective:** make the report path safe enough to test with real users.

1. Recheck current branch, commit, dirty tree, source migration hashes, and all existing artifacts.
2. Review the prepared database-hardening patch package and its manifest.
3. Apply it locally only if the installer preconditions still match. The installer must be allowed to abort if the checkout has changed.
4. Inspect the backup location, `git status`, every migration diff, tests, workflow, and retention files.
5. Run the disposable PostgreSQL 17 CI workflow. Require green migration replay, pgTAP, and independent concurrent-session tests.
6. Keep the retention setup separate until pg_cron installation, permissions, scheduling, idempotence and deletion-boundary tests pass.
7. Do not push migrations to the hosted project as part of this gate.

**Exit criteria:** tests pass on PostgreSQL 17 in an isolated database; no unresolved ACL/RLS/trigger/concurrency defect; CI does not contact the hosted project.

### Gate 1 — Product/data contract

Write and approve the definitions before coding:

- Exact report categories and allowed direction values.
- Per-category expiry and retention.
- What “confirmed”, “disputed”, “stale” and “expired” mean.
- How duplicate reports are identified and merged or suppressed.
- What data is visible publicly and at what coordinate precision.
- Which identity types may submit, confirm, dispute, or moderate.
- How stale/incorrect reports are removed and appealed.

**Exit criteria:** written state model, permission matrix, retention table, and acceptance tests. No ambiguous UI copy such as “detected” for an unverified community report.

### Gate 2 — Foreground functional MVP

- Refactor prototype logic into testable modules without losing the existing visual direction.
- Add a real road map only after the tile/style source and licensing are selected.
- Replace simulated-drive dependence with explicit test mode and clear real-GPS state.
- Complete nearby report retrieval, alert matching, cooldowns, deduplication, and report submission.
- Add instrumentation for errors and latency without logging precise driver coordinates.

**Exit criteria:** repeated, scripted foreground drive tests on real devices; no mock data mistaken for live data; report submission and nearby query work against a test backend.

### Gate 3 — Native background feasibility

- Run the platform spike described in Section 4.3.
- Start with the platform(s) for which actual test devices and development signing are available; do not assume both platform matrices are accessible.
- Record OS/device version, permission path, background state, location cadence, alert latency, process-restart behavior and measured battery impact.
- Decide whether the existing HTML UI can remain inside a Capacitor shell with custom native services or whether a different client architecture is warranted.

**Exit criteria:** supported device matrix and repeatable evidence. If background reliability cannot be delivered within platform rules, narrow the product promise rather than implying support.

### Gate 4 — Closed pilot

- Select one bounded geography based on actual access to testers and enough report density; do not select a city from inferred location.
- Recruit a small, consented group of test drivers and independent report reviewers.
- Test at varied times, routes, device models, network conditions, weather and GPS environments.
- Have a clear data deletion and incident-report procedure.
- Do not encourage users to enter reports or manipulate the phone while driving.

**Exit criteria:** the pilot has independently reviewed alert samples, measured false-positive/false-negative behavior, battery use, background reliability and repeat usage. Do not expand geography until the initial area supplies enough trustworthy report density.

### Gate 5 — Public beta and monetization

Only after pilot evidence:

- Publish clear privacy policy, terms, user-generated-content rules, support and deletion process.
- Complete relevant App Store/Google Play location permission disclosures and review requirements.
- Keep essential hazard awareness available without requiring a subscription.
- Test optional premium value only after a demonstrated repeat-use habit: advanced preferences, personalization, optional saved settings, or other non-essential conveniences.
- Consider fleet/enterprise products only after separate consent, data governance and commercial discovery.

**Exit criteria:** reliability, trust, support burden and unit economics are measured. Do not infer a valuation from downloads or an unvalidated revenue model.

## 8. Measurement plan

Do not invent numeric pass thresholds before a baseline exists. Establish instrumentation and collect a controlled pilot baseline, then set explicit release gates.

### Product quality metrics

- **Alert precision:** independently reviewed delivered alerts that were correct and relevant divided by all reviewed delivered alerts.
- **Alert timeliness:** time between a report becoming available and the relevant driver receiving an alert; report median and p95.
- **Freshness at delivery:** report age when shown/spoken, by category.
- **Direction accuracy:** whether the alert direction matched the driver's actual direction; separately track cases where heading was unavailable/uncertain.
- **Stale-alert rate:** delivered alerts that should already have been expired or suppressed.
- **Duplicate-alert rate:** repeated announcements for the same report/road segment during one driving session.
- **Background continuity:** proportion of supported test drives meeting the documented background update/alert behavior.
- **Battery impact:** measured battery consumption over a defined drive compared with a matched baseline device run.

### Network quality metrics

- Active reports per road segment and time window.
- Percentage of reports independently corroborated.
- Median time to first independent confirmation.
- Reports disputed/removed as false or misleading.
- Coverage gaps by road segment/time, without exposing individual users' routes.

### Business metrics

- Activated drivers (completed onboarding and first legitimate drive session).
- Weekly and monthly retained drivers.
- Trips per retained driver.
- Cost per active driving hour (maps, API, database, realtime, support).
- Conversion to optional paid features, if/when tested.
- Refunds, cancellations, moderation incidents and support burden.

A useful primary product-quality measure is **the independently audited precision of alerts delivered in supported driving sessions**, reported together with coverage and false-negative testing. Optimizing only alert volume or report count would reward noisy data.

## 9. Trust, safety and privacy requirements

- Driving mode should discourage interaction; do not require reading, typing, browsing a map or submitting reports while moving.
- Default to audio/brief cues and allow the user to mute or stop the session.
- Never represent a community sighting as official, guaranteed, or proof of law-enforcement activity.
- Avoid storing user trip paths. Use location to query relevant reports; discard the transient query coordinate unless a documented, consented operational reason requires retention.
- Explain location collection before requesting permission. Make driving-session tracking status obvious and provide a one-action stop control.
- Minimize report metadata and precise-coordinate exposure. Keep reporter identities private.
- Prevent harassment, doxxing, or person-specific targeting. Report categories must describe road events, not identify or track people.
- Create moderation, appeal, abuse-reporting and data-deletion procedures before public user-generated content.
- Treat security controls and privacy minimization as release gates, not post-launch cleanup.

Apple's App Review Guidelines require location services to be directly relevant to app features and require notice/consent before location data is collected, transmitted or used. See [App Review Guidelines, Location Services](https://developer.apple.com/app-store/review/guidelines/). These platform rules do not replace jurisdiction-specific legal review.

## 10. Monetization strategy

Do not monetize before the product is trusted and repeatedly useful.

**Free core:** essential hazard alerts, report freshness/status, safe driving mode, basic nearby map and report quality feedback.

**Potential premium tests later:** advanced alert customization, optional voice/visual themes, enhanced personalization or convenience features that do not gate essential hazard information.

**Later B2B hypothesis:** fleet-level road hazard intelligence, subject to separate customer discovery, consent, data governance, and strict limits on employee surveillance.

Avoid intrusive advertising during driving sessions. Do not build a subscription forecast until retention and willingness-to-pay interviews/tests produce evidence.

## 11. Risk register

| Risk | Why it matters | Required response |
|---|---|---|
| OS suspends background app | Alerts may arrive late or not at all | Native lifecycle spike; narrow claims to proven behavior |
| Sparse local reports | Nearby service has little value in low-density areas | Bounded pilot; measure coverage before expansion |
| False or malicious reports | Damages trust and may cause distraction | Corroboration, dispute tools, moderation, abuse controls |
| GPS/heading uncertainty | Wrong direction matching can create false alerts | Accuracy/confidence gates and fallback behavior |
| Driver distraction | Product itself could increase road risk | Hands-free design, minimal visual demands, no interaction flow while moving |
| Account farming | Per-user quota can be evaded with multiple identities | CAPTCHA, abuse signals, moderation and rate controls |
| Location privacy | Precise location is sensitive | Data minimization, short retention, transparency and access controls |
| Map/tile cost or licensing | Renderer and map data are separate concerns | Choose provider/style only after rights, attribution, quotas and cost review |
| Platform review rejection | Background location is restricted | Document core-function justification, permission flows and store declarations |
| Unproven unit economics | Download counts do not equal a business | Measure retention, costs, conversion and support before scaling |

## 12. Immediate execution checklist

This is the next sequence, not a promise that work has already been applied to the user's checkout:

1. Preserve current repository and failed native-stack artifacts.
2. Recheck current Git HEAD/status and the four original migration hashes.
3. Review and apply the prepared DB patch only if its exact guards pass.
4. Inspect every changed/untracked file and private backup path.
5. Run the database-security GitHub Actions workflow on a branch/PR. Do not use `--remote` or any command that targets the hosted database.
6. Resolve any CI failures before feature work.
7. Define the report lifecycle/authentication contract.
8. Perform native background-location feasibility spikes on actual available test devices.
9. Only then choose the shipping client architecture and build the geographic map/foreground MVP.

### Protected boundaries

- No `supabase db push`, remote migration, anonymous-auth enablement, pg_cron enablement, production deployment, or credential change without a separate explicit approval and fresh target verification.
- Never target the separate `r3v` Supabase project. The RoadWatch development project is a distinct project.
- Do not `git clean`, `git reset`, blanket-restore files, or stage all files.
- Do not retry the Chromebook native stack on the previously observed memory conditions.
- Do not claim production background reliability, data verification, active users, traction, or revenue without measured evidence.

---

## 13. Official technical references

- [Apple — Handling location updates in the background](https://developer.apple.com/documentation/corelocation/handling-location-updates-in-the-background)
- [Apple — Requesting authorization to use location services](https://developer.apple.com/documentation/corelocation/requesting-authorization-to-use-location-services)
- [Apple — App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Android — Access location in the background](https://developer.android.com/develop/sensors-and-location/location/background)
- [Android — Location foreground service type](https://developer.android.com/develop/background-work/services/fgs/service-types)
- [Capacitor — Geolocation](https://capacitorjs.com/docs/apis/geolocation)
- [MDN — Geolocation API](https://developer.mozilla.org/en-US/docs/Web/API/Geolocation)
- [Supabase — Anonymous sign-ins](https://supabase.com/docs/guides/auth/auth-anonymous)
- [Supabase — CAPTCHA protection](https://supabase.com/docs/guides/auth/auth-captcha)
- [Supabase — Postgres Changes](https://supabase.com/docs/guides/realtime/postgres-changes)
- [Supabase — Subscribing to database changes](https://supabase.com/docs/guides/realtime/subscribing-to-database-changes)
