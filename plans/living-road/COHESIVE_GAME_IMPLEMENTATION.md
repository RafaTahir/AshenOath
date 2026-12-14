# A Cohesive Ashen Oath

## Delivery checkpoints, 26 November 2026

| Checkpoint | Status and evidence | Remaining delivery tasks |
| --- | --- | ---: |
| 1. Branch sync | Complete. Development fast-forwarded from `f522f3c` through all 16 commits on main to `0cccd3f`, including the four Wychwood hunts. | 3 |
| 2. Startup | Source complete. Both release manifests download together. Services, UI and Greyfen scenery can prepare while actor packs transfer. The optional cemetery soldier loads at the tracks before their clue can be consumed. Saved and returning Greyfen retain the full cast. Incoming Balanced size was 79,224,226 bytes. | 2 |
| 3. World travel | Source complete. Every eligible physical road uses the selected destination on approach. Construction starts within 18 m and persists to 22 m on retreat. Cold roads retain ordinary pack-ready travel. Ruins construction now has four stages, and an active-zone autosave delayed by adjacent construction is retried for the same arrival. | 1 |
| 4. Publication | Production package `first-road-20261126t152557z` from source `9ac7749`. This checkpoint ships with the package on development and main. | 0 on main |

**Release contents.** The full Web export is 178,226,010 bytes. Balanced opening dependencies total 77,649,853 bytes, down 1,574,373 bytes from the incoming release. Quality totals 84,804,817 bytes. At 20 Mbps, the Balanced files alone take at least 31.06 seconds to transfer. First control also depends on decompression, construction and rendering.

The export compiled all 24 registered services. Seven Wychwood script IDs now match the previous production package across checkouts. The engine and all actor packs retain their incoming artifact hashes. The packager retained the previous Web files for rollback. Package identities are recorded in the [release manifest](../../web/release_manifest.json).

**Accepted on 26 November 2026.** Rafa accepted release `7248219`, closing the startup and world-travel handoff with zero delivery tasks remaining. The 32-second target for first control remains unmeasured.

**Player review checklist retained for reference**

| Area | What remains to observe |
| --- | --- |
| Startup | Time a cold Balanced start to the first controllable frame against the 32-second goal. |
| Travel | Cross and reverse on cold and cached roads, starting with Greyfen, Wychwood and Deep Wood. Check control and footing when turning back during preparation. |
| Saved campaign | Continue an existing save, complete the optional grave-track encounter, and review the six supported endings across both revisions and their homecomings. |
| Presentation and performance | Review character appearance, dialogue and audio, phone controls, sustained frame rate and peak private memory. |

## Opening download and the northern forest road, 2026-11-24

The opening pack previously included modular roofs and a wall used by later castle scenery. Greyfen's houses use the four authored house meshes. Its shrine arch and other village pieces still use the shared wood trim. The environment dependency compiler assigns three modules and eight exclusive texture imports to the masonry pack. Their compiled payloads and bindings carry over intact. The castle approach and courtyard request this pack through ordinary travel and selected Continue. The road scheduler can prepare the wall mesh on approach without requesting it when entering Bandit Road.

The opt-in prepared-road path also constructs the selected Wychwood–Deep Wood destination on approach. Crossing uses the continuous handoff when the destination is ready and falls back to ordinary pack-ready travel when construction is unfinished. Elapsed loading and crossing times remain player-side measurements.

The Web export `first-road-20261124t153556z` uses 78,362,858 startup bytes on Balanced and 85,517,822 on Quality. Each is 18,289,466 bytes below the preceding release. At 20 Mbps the Balanced transfer floor is 31.35 seconds. The complete package is 173,982,914 bytes.

## Regional travel and cast delivery, 2026-11-24

Every available Atlas road shares the same approach scheduler. It downloads the likely destination, promotes its required packs near the road and prepares available scene resources in slices. A cold crossing keeps the current region and player controls active while its packs arrive. Deliberate travel takes priority and checks the journey, destination and story gate again before handoff. Full destination construction ahead of the boundary remains scoped to the prepared-road pilot. Construction and renderer cost at other boundaries still require measurement.

The Web exporter indexes the existing 881 dialogue takes by speaker and text. Dialogue pages load the matching performance record on demand. Captioned speakers receive their authored pose and listeners keep their eyeline through a dialogue pause. Returning to play restores each participant's previous animation clock. Audio and picture review, cold and cached road timings, older journeys, endings and homecoming remain Rafa's gameplay checks.

## First-route release checkpoint, 2026-11-24

The Web package pushed to development and main is `first-road-20261124t124304z`, release commit `18101bf`, from source `3d813e0`. The complete package is 173,937,386 bytes.

The previous package failed to compile the audio manager while creating the menu. The repair restores its regional soundscape method and reports a menu service failure through the browser reload screen. All 24 registered runtime services compiled from the repaired production root pack. The local first-route export now uses that same compiler on future packages before compression.

Rafa approved proceeding from the first route on November 24. The prepared-road pilot remains available with `?prepared-road=1`. Listening, character presentation and crossing timings have separate acceptance records.

## Campaign handoff, 2026-11-24

The return journal now follows the current chapter, the selected covenant and manually tracked work after homecoming. Lantern Reach and Hearthward read saved surveys, choices, passage and rota progress. Their public tables retain the local consequences of completed work. Both journey revisions use the existing quest and save owners. The [throughline](../../outputs/AshenOathTheRoadBetweenCrowns/docs/THROUGHLINE.md) records the chapter order, ending conditions and interruption points.

Rafa owns runtime qualification of the campaign build, including older saves, the six supported endings across the two revisions, homecoming, visuals, audio and performance. Export and Git publication establish the bytes available for that review.

## First-Route Handoff - 2026-11-23

The working checkout is `D:/Projects/AshenOath-Dev` on
`codex/masterpiece-rebuild`, starting at `e6fc0e5`. The older checkout retains
its own local deletions and unpublished work. The delivered Web baseline is
`monster-vitality-20261118-86f8425afa9f-r1`, preserved in publication commit
`4f5d628`. That commit includes the exported artifacts and generated pack
manifest. The export records `86f8425` plus a dirty build. The artifact is
available for baseline testing, with byte-for-byte reconstruction from source
still unproven. The later CI commit changes only the workflow.

| Handoff finding | Current status |
| --- | --- |
| Architecture refactor and direct road repair | Already integrated. The previous exact release's focused real-input round trip retains its own evidence. |
| Prepared-road option and atomic construction | The local pilot has played both directions on supported ground. Several construction inputs now arrive before scene construction. Renderer draws and remaining individual build steps still miss frame and crossing budgets. The direct path remains the production fallback. |
| Opening dependency cost | The retained release declared 96,841,959 transport bytes for Balanced/Potato and 103,996,923 for Quality. Local `road-review-20261123t185739z` declares 96,607,021 and 103,761,985 bytes respectively, including the selected opening voices. These are package byte totals. |
| Voice identity and expressive acting | The local Anwen pilot selects stable contextual takes and uses subtitles for unmatched text. Other lines retain existing lookup behavior. Listening and in-game acting acceptance remain open. |
| Campaign throughline and asset acceptance | The throughline now documents both saved campaign revisions and the expanded ending routes. Progression and endings still need runtime coverage. Monster inspection and prior art evidence remain scoped to the assets and views they exercised. |

### First Journey - Road of Crows

Start a fresh test journey at 1280×720 Balanced. Meet Anwen in Greyfen and
learn who is missing and why Kael must take the north road. At the Wychwood
cart and trail, separate identities from evidence of what happened. Bram's
ledger, Sella's red-thread feathers and the binding wire form the repeatable
comparison route. The retained group still accepts any valid three of five
clues. Recover the travelers' belongings from the Ghoulkin encounter, return
by the same road and give a private account to Anwen. Compare the actual
village response with the public or retained report when qualifying choices.
Save through the ordinary UI, reload and check that the response matches the
evidence and disclosure choice. The board remains an available reporting path.
Bracken's adoption and village side work stay optional. Kael, Anwen and the
Ghoulkin are the first visual and performance exemplars.

The comparison uses isolated fresh profiles and ordinary inputs. Record launch
to usable menu, accepted New Game to first usable control, approach to
destination control in each direction, frames during the handoffs, and memory
after comparable resident revisits. Keep disk and browser-cache conditions
visible. Measure local Web transfer separately from a declared 50 Mbps/50 ms
run. For the prepared crossing, record p95, p99 and worst frame, with the
handoff's 100 ms maximum freeze as a working target. The handoff's 60 FPS
native and 30 FPS Web objectives are diagnostic targets on the stated hardware.
The existing FINISH and publication thresholds continue to govern delivery.

Initial verification is the native first route and the packaged Web
Save/Continue route. The existing suite and exact release checks are retained.
Milestone acceptance requires direct evidence across the whole journey. Record
new results below before changing the prepared-road policy or claiming M1.

### First Measurements

- The committed Web package was served locally on a fresh isolated Chrome
  profile at 1280×720 Balanced using hardware ANGLE on the i5-7200U and Intel
  HD 620. The menu appeared at 60.74 seconds and the driver observed usable
  control at 70.00 seconds from navigation, including its ordinary intro skip.
  New Game activation to control observation took 8.60 seconds. The unshaped
  localhost transfer is a machine baseline, separate from CDN delivery.
- Required opening packs were mounted by 20.62 seconds. Greyfen preparation
  began at 26.40 seconds and reported 34.36 seconds overall. The initial
  construction accounted for 1.20 seconds of that span. New diagnostics report
  individual covered detail stages, finalization, first draw, and the work
  between the draw and menu readiness on the next candidate.
- The Web route reached Anwen with zero console errors and no failed HTTP
  requests. Its driver stopped advancing while the care scene was still
  visible. The driver now keeps the confirmed opening observation and retries
  missing dialogue samples before judging closure. No crossing, encounter or
  save/reload conclusion follows from this run.
- Native used the prepared import cache with the same tracked game source and
  an isolated app-data profile. The first attempt requested New Game before
  the button existed. The corrected menu wait observed it after 94.10 seconds
  from verifier initialization. That run reached Greyfen, then attempted
  movement during the introduction. The verifier now uses the visible Skip
  through keyboard input and waits for consecutive frames of real control.
- Raw reports remain in `.release-gate/first-route/`. The Web failure report
  is under `web-local-baseline-20261123T100529Z`. The native driver attempts are
  `native-baseline-20261123T100306Z` and `native-baseline-20261123T101108Z`.
  None establishes M1 or player acceptance.
- `web-warm-baseline-20261123T101659Z` reused the same isolated profile and
  localhost origin. The driver observed the menu in 49.43 seconds and control
  in 60.50 seconds from navigation. Shell timing reported 59.36 seconds to its
  own first-control event. The driver passed both Anwen conversations and the
  physical crossing, collected three clues and entered the Ghoulkin clearing.
  The engine reported 3.40 seconds for Wychwood activation. The 52.59-second
  route checkpoint includes walking and therefore cannot measure handoff cost.
  The browser driver lost its Runtime observation during combat. The last
  sampled Wychwood window was 15.59 FPS average and 10.64 FPS 1% low.
- `native-baseline-20261123T102459Z` reached confirmed control in 8.96 seconds
  after New Game. The driver walked both Greyfen bridge banks and completed
  Anwen's briefing. A straight northward hold ended before the authored
  dogleg and supplied no native crossing result. The driver now follows the
  existing connector points in both directions. The warm Web evidence also
  revealed that the driver's pointer-reacquisition click can strike the
  speaker. The driver now uses the game's ordinary camera-key capture gesture.
- `native-baseline-20261123T103244Z` followed the actual road in a fresh
  isolated journey. It observed the menu in 109.69 seconds, control in 19.97
  seconds after New Game, then crossed to Wychwood on foot, collected the
  three specified clues and defeated five Ghoulkin with ordinary input. The
  engine reported 20.76 seconds for the outward activation, with 19.94
  seconds elapsed by the systems-synced point. The frame observer recorded a
  39.65-second interval across the arrival wait, beyond the engine's reported
  activation duration. These two clocks cover different points in the
  handoff. Native Wychwood play before shutdown averaged 13.20 FPS in the
  sampled window, with 85.30 ms p95 and 1,184.86 ms p99 frame intervals.
  The test's camera steering missed its return bearing after the fight.
- `native-return-20261123T104242Z` continued a copy of that earned Wychwood
  autosave. It reached control 15.76 seconds after Continue and physically
  returned to Greyfen. The cold return took 7.23 seconds against the 900 ms
  gate. Continue exposed a freed cast-viewer reference and two player-null
  errors in the destination's activity setup. The report driver missed the
  visible `Commit: ` label prefix. The report and reload remained unproven
  in that run. Godot reported an ObjectDB leak during teardown in both
  baseline runs.
- `native-return-20261123T104717Z` ran the runtime fixes with the same earned
  Wychwood save. It reached Greyfen and chose the private Anwen report through
  the rendered dialogue. The visible sealed evidence appeared at its authored
  location, and the automatic save recorded the private choice and completed
  quest. The earlier Continue script errors did not recur. The cold return
  still took 7.22 seconds. The driver's first attempt to use the manual save
  looked for an outdated button label.
- `native-reload-20261123T105035Z` passed. A new process loaded the earned
  private report through Continue. The evidence projection appeared again,
  and the current Quick Save button produced a saved private report. This
  establishes the native consequence and persistence for that earned route.
  The startup diagnostics attributed 99.67 seconds to the first-draw wait in
  this run. Covered construction and validation took 1.01 seconds, followed
  by a further 1.17 seconds from the draw to menu readiness. Godot's teardown
  still emitted the ObjectDB warning.
- The saved-journey entry now shows the menu before it builds Greyfen. An
  early native pilot observed the usable menu in 7.18 seconds with an earned
  Wychwood save. The selected destination then began loading directly. That
  attempt reached the verifier's 45-second observation deadline before
  control. The wider diagnostic deadline preserves the actual wait in the
  result, while the performance targets and existing journey gates remain.
- `native-prepared-20261123T105854Z` observed the saved-journey menu in 6.83
  seconds and Wychwood control 58.38 seconds after Continue. Background
  Greyfen reached readiness after another 58.04 seconds, with sampled frame
  intervals of 221 ms p95, 1,522 ms p99 and 3,038 ms worst. By the time Kael
  reached the seam, the request used the direct fallback. The route and
  Quick Save worked, while the 9.67-second return and background stalls
  failed the prepared-road criteria. The next pilot checks the recorded
  activation mode and reports the slowest construction unit.
- `native-prepared-20261123T110851Z` reached Wychwood through ordinary
  Continue. The prepared Greyfen return missed the 60-second observation
  budget before reaching the entry draw. There were 208 individual warm-up
  draws, with a 2.14-second recent draw interval. Destination music setup was
  the slowest measured construction unit at 1.24 seconds. The next candidate
  requests that music through the shared resource loader and groups warm-up
  draws by material and vertex layout. The actual entry scene still draws as
  authored. Relief from these two measured costs requires a new run.
- `native-prepared-20261123T113828Z` stopped before Wychwood control. That
  attempt shared the machine with the headless Web export, so it supplies
  neither a comparable timing nor a handoff result. Qualification needs
  the machine free of export work.
- `native-prepared-20261123T121710Z` reached Wychwood control
  84.25 seconds after choosing Continue. The background scheduler did not
  select a destination while the verifier waited at the saved position.
  The verifier now walks through the source side of the authored connector
  before waiting and records combat, input and transition state if readiness
  is still missing. The first run supplies no prepared-crossing evidence.
- `native-prepared-20261123T122420Z` reached Wychwood control
  120.68 seconds after Continue. Ordinary movement advanced onto the
  continuous river bridge, with confirmed ground and a clear forward ray.
  The driver hit its 30-second movement observation limit well before the
  world boundary. During the interval from reported Wychwood playability
  to the failure, 137 sampled frames included 608.49 ms p95 and an
  11.93-second worst frame. This run supplies performance failure evidence
  and no result at the seam. The next diagnostic keeps the performance
  gates intact, allows each preparation-pilot walking leg up to 90 seconds,
  and traces the scheduler step and control state against frame time.
- `native-prepared-20261123T123050Z` reached the source side of the
  reciprocal road under ordinary movement. Greyfen's Anwen construction
  took 1.70 seconds in a single work unit and world-prop setup took 3.24
  seconds. The entry render took 11.30 seconds after 178 warm-up draws.
  The preparation observation ended before the destination became ready.
- `native-prepared-20261123T124210Z` verified a continuous, reused
  Wychwood-to-Greyfen activation. The warm handoff took 4.14 seconds with a
  350 ms limit. Threaded preparation supplied Anwen's resource in 0.04 ms
  at instantiation. Story activities, now separate from the world-prop
  setup, were the largest remaining construction unit at 1.67 seconds.
  173 individual draws preceded a 10.53-second entry render. The verifier
  then took the wrong line from the seam and hit the authored boundary wall
  before reaching Anwen. It now follows the reciprocal dogleg. This run
  supplies a continuous crossing result and no private-report result.
- `native-prepared-20261123T124909Z` recorded 0.04 ms for Kael's
  resource lookup during player creation, versus the earlier 1.53 seconds.
  The prepared cast likewise reused Anwen's resource. A surface-level
  warm-up experiment hit a typed-array error and recorded 263 draws before
  timing out. That experiment was removed. The previously qualified
  whole-geometry grouping is in the working source, with the camera
  transform calculated once per scan. There was no new crossing result.
- `native-prepared-20261123T125449Z` verified a second supported,
  continuous, reused Wychwood-to-Greyfen activation. The warm handoff took
  3.234 seconds against 350 ms. Kael followed all reciprocal bends and
  walked into Greyfen with ordinary movement. Its route autosave preserves
  the unreported, completed Wychwood fight. The report verifier stopped on
  its older seven-second walking deadline while input was held and the
  forward ray was clear. The report-only continuation copies the earned
  Greyfen save and keeps the same journey ID. The extended diagnostic
  walking allowance does not alter the strict performance gates.
- In that run, Greyfen completed 146 warm-up draws and recorded a
  12.32-second full entry render. The 1.95-second slowest construction unit
  was the common table. The current source requests the three existing
  social meshes with the selected Greyfen assets and removes a duplicate
  suspension walk during cache publication. The exact table collision is
  still built from its authored mesh. Those new changes require a fresh
  performance sample.
- `native-report-20261123T130234Z` resumed the copied Greyfen autosave
  with keyboard Continue, followed the reciprocal road and reached
  Anwen's care area. Cold Continue took 130.25 seconds to control. The
  nearby water cup held focus at the old fixed stopping point, so the
  verifier now approaches within conversational reach and requires the
  displayed Anwen action. This run leaves the current report and reload
  outstanding. The optional cup remains available.
- `native-report-20261123T130950Z` passed from the earned Greyfen
  crossing save. The player walked the full arrival path, reached Anwen
  and chose the private account through the displayed interaction. The
  sealed envelope appeared at its authored location and Quick Save
  recorded the outcome. A fresh-process reload of this exact save is a
  separate check. Cold native Continue took 79.57 seconds to control,
  and the historical engine ObjectDB warning was present at teardown.
- `native-reload-20261123T131618Z` opened a fresh process with a copy
  of that earned Quick Save. Keyboard Continue reached Greyfen control
  in 63.229 seconds. The sealed envelope was present at its authored
  location and Quick Save again recorded the private report. The run
  exited successfully and retained the ObjectDB teardown warning. This
  proves the specific report survives reload. A single fresh journey
  through the current candidate remains outstanding.
- The three Greyfen social meshes now share a 133,184-byte prepared
  collision resource in the opening pack. Its three source hashes and
  exact triangle faces passed the compiled-resource check. The furniture
  verifier found all 32 table collision sweeps blocked as expected and
  exposed three approach defects at Rook's table, Tor's bridge approach,
  and the common bench. Graphical frame impact remains unmeasured.
- The keepsake stand blocked Rook's old approach, Nera's worktable
  overlapped the bench, and a batched village prop blocked Tor's northern
  shortcut. Rook now approaches the open table corner, the bench sits
  clear of Nera's station, and table invitations validate their walking
  legs against live collision. A blocked leg can use a short, clear bend
  on the same bank. The complete furniture fixture passed 32 shape sweeps,
  both NPC arrivals, and chess at both tables. It emitted headless
  material diagnostics and the ObjectDB teardown warning.
- The unified source and headless gate passed after these changes.
  All five deterministic suites passed 367 assertions total. The campaign
  replay took 93.554 ms and the 600-tick combat/cast runs took 20.459 ms and
  21.040 ms. These are headless model times.
- `native-prepared-20261123T134313Z` reached Wychwood on supported ground
  using the prepared world. That handoff took 8.882 seconds. The opening
  renderer callback span was 57.558 seconds. Wychwood's complete offscreen
  entry draw took 8.516 seconds and the subsequent active-world draw took
  8.394 seconds. Three clues were recorded. The driver timed out 8 mm before
  its north-bank predicate while Kael was still moving and the forward ray
  was clear. A wider diagnostic walking allowance keeps the physical target
  and the strict performance objectives unchanged.
- `native-prepared-20261123T135255Z` passed a contiguous New Game route
  through Anwen's briefing, three clues, five enemies, both supported road
  handoffs and the visible private report with Quick Save. The isolated
  profile and candidate's copied scripts/data were recorded. This is the
  source version with compiled furniture collision and named encounter
  prefetch. The actual four creature resources were cached at acquisition
  (0.04–0.06 ms per lookup), and the slowest recorded Wychwood build step
  shifted from the Raider's 3.426-second step to the 1.762-second terrain
  integration step. The Greyfen return took 1.497 seconds and the outward
  crossing took 8.933 seconds. Both exceed budget. The renderer still spent
  50.361 seconds in the first Greyfen draw, 4.810 seconds in the complete
  Wychwood preparation draw and 7.895 seconds in the outgoing activation
  draw. Report-save reload from this exact run remains separate. Teardown
  retained the ObjectDB warning.
- The pack compiler now leaves Ghoulkin out of the fresh-start download set.
  It remains required for Wychwood, the cemetery and saved/returning Greyfen
  journeys. In-memory layout compilation confirmed this is the sole startup
  dependency change, corresponding to 842,390 bytes in the prior package.
  The updated package has not yet been exported.
- Wychwood now requests all six prepared ground meshes for the selected road
  and installs those meshes directly. The compiler and runtime use the same
  geometry inputs. The exact-path check reproduced all six meshes' bounds and
  faces from the current source and found them identical to the pre-existing
  resources. Published actors and effects resolve the actual gameplay camera
  through the retained viewport owner, so the disabled renderer no longer
  needs a full-resolution target and mirrored camera.
- `native-prepared-20261123T140240Z` passed the entire fresh route after
  the ground and camera changes, including both supported prepared handoffs,
  five enemies, the private report and Quick Save. The Wychwood terrain
  stage was no longer the slowest. The worst Wychwood construction step was
  story activities at 0.603 seconds, down from the 1.762-second terrain
  maximum in the preceding sample. Handoffs still took 8.312 seconds outward
  and 1.543 seconds on return. Across 2,033 gameplay-state frames, p95 was
  122.319 ms, p99 was 767.318 ms and the longest frame was 25,624.327 ms.
  Renderer callbacks attribute 25.606 seconds of that maximum to Greyfen's
  isolated full entry draw. The 48.560-second opening draw is separate.
  No ObjectDB warning appeared in this run.
- `native-reload-20261123T140745Z` used the exact earned Quick Save from
  that route in a fresh process. Continue again showed Anwen's envelope and
  Quick Save persisted the outcome. Control took 74.395 seconds and the
  historical ObjectDB warning returned. The same source also passed the
  unified gate with 328 architecture-scanned files and all 367 assertions.
- Checkout of the unused art archive for `first-route-20261123t140947z`
  remained at 35% after 18 minutes. The owned copy process was stopped and
  the partial checkout was preserved. The standard local build
  `first-route-20261123t143100z` ran from the development worktree with
  `-SkipWebCopy`. Its receipt includes the original modified input hashes
  and the archival copy of those files. It stopped when Rook's satchel
  compiler followed a historical absolute source path into the old checkout.
  The compiler now resolves the canonical project-local `Bag.obj` and still
  enforces the retained SHA-256. The focused satchel compile passed. The
  replacement local build `first-route-20261123t143812z` exported all 46
  runtime packs and passed exact Web package integrity across 55 files.
  The complete export is 173,895,412 bytes. Its root PCK SHA-256 is
  `84feb99f95e956c7ace963b38624110037c43cac95c9b331794775938a614f42`.
  The packaged browser run started on this exact export at 1280×720,
  Balanced, with the 50 Mbps / 50 ms profile and a new isolated Chrome
  profile. A complete browser route and performance remain unverified.
- The renderer change replaces a duplicate full-entry offscreen draw with
  separate material groups from the entry camera's frustum. The actual
  combined scene is still rendered by the gameplay viewport at the handoff.
  The camera uses the gameplay aspect and field of view. The source change
  passed the focused frustum check and standalone compilation. End-to-end
  frame and handoff measurements for this revision remain open.
- The browser comparison now primes the exact gzip startup-pack closure in
  memory and records when the server flushes it to the socket. CDP records
  browser receipt separately. A local HTTP check of the earlier package
  reproduced the manifest hashes, lengths, encoding and immutable cache
  headers for `opening.pck` and `actor_shared.pck`. The comparison will use
  the same private Anwen report as the native route and check it on reload.
- A focused ownership check reproduced a story refresh in a disabled
  destination when a deferred observer was invoked. The proposed guard
  compiled and kept preparing, cached and uncommitted destination owners
  inert. A published owner refreshed during neighbor preparation, and a
  queued refresh was discarded after travel. The patch and clean diagnostic
  log are in `.release-gate/first-route/saga-refresh-ownership/`. The
  ownership guard was integrated into source after the Web export finished.
  That package is the exact comparison for the earlier renderer revision.
  The integrated ownership change still needs the next native run and
  a source-aligned export before release qualification.
- All 44 existing acceptance-runner tests passed for campaign ending
  receipts, community input requirements and exact artifact freezing.
  Those tests qualify the runner's checks. Actual campaign paths and
  ending consequences still require played evidence.
- `web-shaped-baseline-20261123T110606Z` confirmed that Chromium applied the
  network rule to the engine and opening requests on a fresh isolated profile.
  The rule caps aggregate download at 50 Mbps and adds 50 ms request latency.
  The observed transport ran well below the configured maximum. The opening
  transfer was aborted by the old fixed deadline after 42,738,672 of
  45,221,564 decoded bytes. The run reached neither menu nor control within
  its 120-second observation budget. Its threshold miss remains recorded.

- `web-shaped-candidate-20261123T121409Z` checked the completed local
  package in fresh hardware Chrome at the same 50 Mbps cap and 50 ms delay.
  The opening transfer completed in 83.64 seconds, and all startup pack
  requests finished. The prior fixed-timeout failure did not recur.
  Greyfen prepared its first rendered frame in 28.01 seconds after the
  render wait began. Construction's covered phase was 1.44 seconds.
  The enabled New Game menu appeared 122.91 seconds after navigation,
  beyond the 120-second driver cutoff. It was visible in the final
  observation and no console errors were recorded. There is no first
  control result. Both startup targets remain unmet.
- `web-shaped-first-route-20261123t143812z` reached an enabled menu in
  137.067 seconds and confirmed explicit New Game control at 146.901
  seconds on the exact 173,895,412-byte package. It recorded no console
  errors. The opening pack reached Chromium in 77.106 seconds. The local
  server flushed the exact compressed bytes from memory in 42.72 ms.
  The game's opening first-draw wait was 47.145 seconds, with the covered
  build at 3.133 seconds. These observations separate disk service from
  browser transfer and rendering; all startup targets remain unmet.
  The driver timed out waiting for the read-only route to Anwen before
  moving Kael. His body and ordinary control were observed at the spawn.
  The run left its profile and both captures intact. It provides no
  browser crossing, report, or Continue evidence.
- The read-only route lookup now skips the direct route to the center of
  a speaker. That path was always discarded before checking proper
  conversation standoff points. The change preserves ordinary input and
  the existing route geometry and architecture rules. The exact frozen
  Web export predates this fix; the timeout's residual cause still needs
  observation with the corrected route and a sufficient diagnostic wait.
- The first-control Web capture showed Kael, the starting bridge and the
  north-shrine objective. The nearby shop prompt combined two verbs,
  `Use Browse Nessa's Kitchen`. `Interactable` now recognizes the authored
  `Browse` verb and retains the correct stock interaction and binding.
- The unified gate passed on the saga ownership and observer changes before
  the one-line prompt adjustment. It covered 328 architecture-scanned files
  and 367 assertions in 79.601 seconds. The focused ownership check also
  passed with the integrated zone-identity check. The native follow-up
  `native-prepared-20261123T152413Z` is comparing the renderer and integrated
  ownership changes on the same ordinary-input first route.
- The Saga installer additionally avoids refreshing an existing owner a
  second time after the activity director has already refreshed it. First
  install still refreshes the new object. This change followed the native
  input snapshot and needs validation on the combined next candidate.
- The native fresh run ended before New Game because the verifier reached
  its opening deadline. Its draw trace recorded one 70.567-second opening
  render interval. It supplied no crossing comparison. The follow-up
  `native-prepared-20261123T153022Z` uses a copy of the genuinely earned
  Wychwood autosave from `native-baseline-20261123T103244Z`. The save has
  the completed Ghoulkin encounter and an unreported road account. The
  copied save reached Wychwood control in 75.760 seconds after Continue.
  Ordinary inputs crossed the approach legs during Greyfen construction.
  The preparation deadline expired at the gate with the source still
  controllable and Greyfen in render preparation. It had drawn 306 unique
  groups with eight pending geometry entries. The slowest recorded build
  operation was story activities at 3.796 seconds. The two largest named
  entry-draw intervals were 3.794 seconds at the quench bucket and 3.021
  seconds at Anwen's hair. These identify the captured draw subjects. The
  trace does not isolate which backend operation blocked each frame. No
  Greyfen arrival was observed. The earlier return evidence and the new
  failed preparation remain separate.
- Compatibility's first real draw remains a measured bottleneck. The
  retained WebGL startup probe was stopped when the developer reserved all
  further testing and verification. Its partial output establishes no new
  result. Further agent work is source implementation and local packaging.
- Adjacent construction now schedules story owner setup, Saga activities,
  everyday activities and Greyfen-specific activities separately before it
  installs world props. The ordinary installation still completes the same
  work in its existing order. The local build consumes the retained pack
  layout and exports the current scripts through the production presets.
  Local build `first-route-20261123t154039z` exited successfully after
  exporting the 46 pack presets and assembling the Web package. The complete
  173,895,944-byte export is in
  `.release-gate/first-route/candidate-20261123t154039z/export/`.
  Its receipt records the tracked source patch and the accompanying archive
  preserves the nine untracked runtime inputs. The standard Web preset uses
  direct travel. The existing native `--prepare-first-route` option enables
  the staged Greyfen and Wychwood path where a destination is ready.
  This is a local build. Final testing and release approval remain
  developer-owned.
- The separate Web review preset exposes the first-road pilot with
  `?prepared-road=1`. Its physical gates, deliberate travel and adjacent
  scheduler use the same Greyfen and Wychwood preparation policy in both
  directions. While a destination prepares, the source owns control and
  the existing road interaction offers preparation or retry. A journey
  load releases any outstanding prepared neighbor. The standard Web preset
  retains direct travel.
- Entry warm-up groups now share the program identity for single-pass
  custom shaders and use the effective material when a mesh has an
  override. Materials, uniforms and surfaces remain attached to their
  original instances. The review build compiles a new Web root and carries
  forward the already built external packs, which do not own the edited
  scripts. Runtime timing and readiness remain for the developer's review.
- Local review build `road-review-20261123t165327z` exited successfully and
  produced a complete 173,910,545-byte package under
  `.release-gate/first-route/road-review-20261123t165327z/export/`.
  Its receipt identifies the source delta and the earlier package that
  supplied the external packs. Gameplay acceptance remains open.
- Opening preparation now submits surface textures while the environment
  catalog requests are still pending. Both consumers use the existing shared
  request owner. Four opening albedo paths overlap, and the original per-use
  resource and quality checks remain in place. Greyfen also skips a second
  forced lighting update when its opening budget is already off.
- Zone signatures still hash the same quest, story, removal and quality data.
  The lifecycle now hashes the current snapshots directly and shallow-copies
  only the flag map from which it removes live companion and clothing state.
  Signature calculations retain no references to mutable data. Startup and
  crossing timings remain for the developer's review.
- Local review build `road-review-20261123t165903z` packaged these changes
  successfully. Its complete export is 173,910,629 bytes at
  `.release-gate/first-route/road-review-20261123t165903z/export/`.
  The staged route is still opt-in with `?prepared-road=1` and the earlier
  candidates and live deployment remain preserved.
- The opening dialogue performance now waits for queued voice before starting
  the speaker's gesture, retains timed gestures on subtitle-only pages and
  clears the preceding page's facial gesture on advance. History pauses beat
  timing. The authored Anwen close-up can return to the two-shot immediately
  on quick advance, using the same opening composition and obstruction rules.
- The first Wychwood encounter now omits contact feedback when Kael's dodge
  absorbs the attempted strike. Stagger cancels the warning marker through
  the existing strike owner. Strike reach, damage, recovery time and enemy
  population keep their authored values.
- Combined Web review build `road-review-20261123t170839z` compiled and
  packaged successfully. The 173,910,608-byte export is in
  `.release-gate/first-route/road-review-20261123t170839z/export/`. Its
  adjacent receipt records the source delta and reused pack origin. In-game
  dialogue presentation, listening and encounter acceptance remain with Rafa.
- Dialogue pages now hand speaking ownership to one staged actor. Supporting
  speakers join the performance without restarting Kael's animation clock.
  Kael keeps the latest partner's eyeline when answering. The coordinator
  clears prior-page speech poses and restores each active participant on
  close, including Kael when the original speaker has left the scene.
- Anwen's existing token and water exchanges now have distinct head beats for
  hesitation and relief. The coat exchange returns from its close-up to both
  participants as the conversation turns to the missing travelers. The
  authored words, contextual take identities and story decisions are retained.
- The dialogue compiler produced 91 base scenes and seven deferred projections.
  The local combined Web build `road-review-20261123t171419z` compiled and
  packaged to 173,912,150 bytes in
  `.release-gate/first-route/road-review-20261123t171419z/export/`.
  Runtime and creative acceptance remain with Rafa.
- Greyfen now requests its environment resources, surface textures, opening
  props and actor bodies in the same preparation phase. The shared owner
  services overlapping paths and scans abandoned claims once per frame.
  The loading barrier still requires every requested asset to resolve.
- Opening scenery uses the adjacent-zone scheduler's resumable batch units.
  House and prop groups publish by key, installed connectors skip duplicate
  material setup, and a completed batch releases its queued callables.
  Whole terrain and foliage groups still have indivisible work.
- Local combined Web build `road-review-20261123t172155z` compiled and
  packaged to 173,911,904 bytes in
  `.release-gate/first-route/road-review-20261123t172155z/export/`.
  Opening and crossing timings remain for Rafa's review. The historical
  first-draw and transfer misses still apply to their recorded candidates.
- Staged terrain now appends up to eight patches per work unit while retaining
  one final mesh per material. Staged authored foliage prepares transforms and
  camera collision in batches of up to sixteen trees and retains one final
  MultiMesh per role. All authored sources resolve before emitting the first
  tree, preventing partial authored scenery from overlapping the existing
  procedural fallback when a source is unavailable.
- The opening requests now belong to Greyfen. Helper caches retain scopes for
  active, cached and preparing zones. Cancelling the neighbor schedules a
  cache trim through the lifecycle owner after renderer retirement takes
  ownership of the discarded root. Live roots keep their resource references.
- Local combined Web build `road-review-20261123t172948z` compiled and
  packaged to 173,914,772 bytes in
  `.release-gate/first-route/road-review-20261123t172948z/export/`.
  Frame timing, peak memory and visual acceptance remain with Rafa.
- Staged and immediate connectors now share the same zone-owned road finishes
  for a given quality preset, including the existing ground glow and culling
  settings. During render preparation the entry frustum is reused, and each
  shared base mesh is inspected once in the destination's resource pass.
  Instance-specific fallback repairs remain available. The renderer resource
  report is emitted once for the destination when that pass finishes.
- Local combined Web build `road-review-20261123t173801z` compiled and
  packaged to 173,916,062 bytes in
  `.release-gate/first-route/road-review-20261123t173801z/export/`.
  First-draw and crossing timings remain for Rafa's review.
- Staged roads now request the exact destination scenes, builder, and current
  encounter resources. A portal's earlier scene-only preload supplies any
  matching assets while the streamer loads the rest. The streamer polls its
  current resource, records missing inputs or timeouts, and releases only its
  outstanding claim when the selected road is abandoned or published.
  Retry state is tied to the source zone, journey generation and quality.
- Local combined Web build `road-review-20261123t174537z` compiled and
  packaged to 173,914,490 bytes in
  `.release-gate/first-route/road-review-20261123t174537z/export/`.
  The staged path remains available through `?prepared-road=1`. Runtime
  crossing, failure recovery and acceptance remain with Rafa.
- Cached previews now show and enable physics for the reciprocal road branch.
  Moving away or selecting another road returns the preview to its hidden
  cache once Kael has source-side support. If he still relies on the preview
  for footing, the source gate stays open for retreat. Return to that route
  still goes through normal readiness and arrival checks.
- Road status reuses the connector's weak reference to its entrance marker
  and updates gate transforms and collision layers when their values change.
  Local combined Web build `road-review-20261123t175604z` compiled and
  packaged to 173,916,722 bytes in
  `.release-gate/first-route/road-review-20261123t175604z/export/`.
  Preview behavior, crossings and timing remain for Rafa's review.
- The short-display HUD reserves a shared message area for the current Use
  prompt while a target is selected. Routine notices retain their reading
  time when preempted. If messages have their own area, live combat cues and
  error notices take priority there. Touch labels fit their existing safe
  layout regions, including the reserved control areas.
- The objective card fits its primary action before the title and supplemental
  lines. Its compact direction comes from the route model, which uses Kael's
  position when choosing between equally short exits. The detailed tracker
  and Journal retain the longer guidance.
- Local combined Web build `road-review-20261123t180448z` compiled and
  packaged to 173,919,869 bytes in
  `.release-gate/first-route/road-review-20261123t180448z/export/`.
  Phone readability and actual input behavior remain for Rafa's review.
- Visiting adopted Bracken now reaches his existing pet, feed and rest
  choices alongside access to his travel commands. The command menu offers
  Wait here only after he has reached supported ground in the current zone.
  A following Bracken who needs an unseen arrival can use a supported point
  near Kael when his saved point is blocked or in view. A waiting Bracken
  retains his saved zone. The safe-home decision projects a water bowl beside
  his perch at the north-road verge, using the existing choice and save fields.
- The dialogue build compiled 91 base scenes and seven deferred projections.
  Local combined Web build `road-review-20261123t181445z` compiled and
  packaged to 173,920,952 bytes in
  `.release-gate/first-route/road-review-20261123t181445z/export/`.
  Bracken's care, travel, safe-home presentation and save behavior await
  Rafa's runtime review.
- Remapping records the displaced key, mouse or controller control even
  when the affected action has no binding left in that input family. Older
  preference files keep their existing fallback behavior. Switching controller
  profiles uses the latest remap and starts from global sensitivity and
  deadzone before applying the selected profile. Changing Controller Look
  Sensitivity updates the global value and clears stale copies made by
  older remaps. Customize Bindings returns to the Controls screen or the
  exact Settings page that opened it, using the existing focus restore.
- Local combined Web build `road-review-20261123t182134z` compiled and
  packaged to 173,922,134 bytes in
  `.release-gate/first-route/road-review-20261123t182134z/export/`.
  This includes the preceding first-route changes. Controller behavior,
  saved bindings and the full first route remain for Rafa's runtime review.
- The opening now requests the authored gameplay layer, builder and three
  required landmark meshes through the existing Greyfen resource owner.
  Its construction stages share one builder and destination context. Actor
  setup failures are surfaced during construction, and the complete actor
  ownership check still runs before the first draw. Lighting binds once to
  the completed opening scenery for that draw.
- The environment work queue skips road branches and wildlife encounters
  already present in the destination. The construction owner retains the
  decoded wildlife catalog and schedules only pending environment work.
  Greyfen's opening navigation service is reused only when it belongs to the
  exact prepared root being activated with a matching signature.
- Local combined Web build `road-review-20261123t183213z` compiled and
  packaged to 173,924,485 bytes in
  `.release-gate/first-route/road-review-20261123t183213z/export/`.
  Loading time, first-view presentation and travel remain for Rafa's review.
- Godot now takes over the browser's startup download queue and joins the
  active transfers its request needs before starting new work. The saved
  journey menu leaves the shared opening download active and suspends its
  Greyfen actor queue. A selected Continue includes its saved encounter
  dependencies and retires unrelated, unmounted requests from the menu.
  Opening progress is weighted by the exact startup set. A rejected browser
  handoff now surfaces its failure and makes Retry fetch a fresh copy.
- Local combined Web build `road-review-20261123t184003z` compiled and
  packaged to 173,926,505 bytes in
  `.release-gate/first-route/road-review-20261123t184003z/export/`.
  Browser loading, Retry, Continue and timing remain for Rafa's review.
- First-route speech selects exact matching recordings from the packs that
  supply them. The published voice catalog is loaded independently of the
  general audio pack. Missing speech stays subtitled, with no replay when a
  later pack mounts. History and pause retain the playing voice position.
- Delayed regional ambience preserves foreground speech and a newer score
  request. A newer regional publication replaces an older queued handoff.
  The Wychwood victory keeps the cue and its immediate score transition,
  removing the duplicate delayed change. Startup cue preparation leaves the
  active playback pool alone, and a story score can adopt its authored stream
  once available.
- Local combined Web build `road-review-20261123t184807z` compiled and
  packaged to 173,927,081 bytes in
  `.release-gate/first-route/road-review-20261123t184807z/export/`.
  Dialogue, listening, pause and area audio remain for Rafa's runtime review.
- The asset layout derives the opening voice selection from the authored
  care and Anwen briefing pages. It resolves each selected take against its
  existing scene, speaker, subtitle and clip identity. It assigns those 14
  existing recordings to the opening pack and excludes them from the general
  audio pack. The take catalog and subtitle-only pages retain their authored
  identities. The remaining campaign audio uses its existing packs.
- Godot rebuilt the Web root, opening pack and general audio pack for
  `road-review-20261123t185739z`. The complete local package is 173,933,602
  bytes in `.release-gate/first-route/road-review-20261123t185739z/export/`.
  The opening and audio packs transferred 509,096 decoded bytes between
  them. Initial transport is 454,116 bytes higher than the preceding local
  candidate at each preset. The recorded takes, playback and loading time
  await Rafa's review.
- Road of Crows shows the current step and recovered evidence in Stories.
  On Return uses the purpose and directions for the selected step. The arrival
  recap includes the relevant route hint on New Game and Continue. The five-clue
  message presents its conclusion as an inference.
- The Greyfen road report summarizes the private, public or retained outcome
  from the recorded flag. The public board and retained dialogue mention the
  token only when Kael recovered it. For older journeys with an open report,
  Anwen and the notice board offer the existing choices. Local guidance keeps
  the report discoverable alongside the optional tour and manual tracking.
  The three-of-five evidence threshold, quest IDs and rewards are preserved.
- Godot exported and packaged the combined changes as
  `road-review-20261123t194106z`, totaling 173,936,213 bytes. The local export
  is in `.release-gate/first-route/road-review-20261123t194106z/export/`, with
  its exact source delta and build receipt in the parent directory. Rafa owns
  gameplay, presentation and performance review of this build.
- Reduced Motion now updates the existing prop controller when Settings changes.
  It stops ambient prop motion and finishes a moving interactive prop in its
  current state. The setting applies when returning to a prepared or cached
  world. Prop visibility, bell audio and saved decisions still use the
  existing state and sound owners.
- The Web export and packaging finished for `road-review-20261123t195304z`,
  totaling 173,937,093 bytes. The local build is in
  `.release-gate/first-route/road-review-20261123t195304z/export/`. Review of the
  setting during play and after travel remains with Rafa.
- The exact review package is served on this computer at
  `http://127.0.0.1:9413/?prepared-road=1`. The same origin without the query
  uses direct travel. The local server reads the export manifest for transport
  headers and serves the exported files. Its sibling `serve-review.py` accepts
  `--port 9413` when resuming this browser save origin. The player review
  covers the complete route, Anwen's performance, the Ghoulkin encounter
  and the saved village aftermath.
- The authorized production package is `first-road-20261123t201045z`
  at 173,918,554 bytes. It uses Godot's `Web Browser` export preset and
  the retained external asset packs. Standard visits use direct travel.
  The `?prepared-road=1` link enables the Greyfen–Wychwood pilot without
  requiring the QA export. Player acceptance remains pending.


### Local Implementation and Remaining Evidence

- Continue-safe activity construction now enumerates destination-owned
  interactables for work stations and wildlife. The two old lookups each
  scanned 251,001 cells at a 500 m radius and depended on a live player.
  Player wear is bound on the first playable update. The pose modifier checks
  the viewer reference before reading it.
- The prepared-road coordinator requires the actual committing epoch and
  a completed destination scope for new cache admission. A separately cached
  root cannot validate an incomplete scope. Road previews use cached roots.
  The local native pilot additionally checks navigation, a completed entry
  draw and collision across the reciprocal seam in the isolated physics
  world. The production direct-travel policy stays in place during
  qualification. In the pilot, cold roads can still use direct travel.
- Clothing weathering remains saved appearance state. It no longer invalidates
  zone construction as Kael walks. The preparation queue keeps only the
  selected road's downloads in scope. A fresh opening now waits for one
  eligible rendered frame with an actionable deadline.
- The browser shell now distinguishes an active transfer from a stalled one,
  retains a hard deadline, and passes the specific error through the runtime
  pack manager. A focused shell check exercised a transfer past 90 seconds,
  the inactivity deadline and the absolute deadline. This verifies those
  rules in isolation. Exported browser behavior still requires a candidate run.
- Local Web export `first-route-20261123t111559z` completed under
  `.release-gate/first-route/`. The source base is `e6fc0e5` plus the local
  startup and travel changes. Import, 24-service compilation, all 33 packed
  prepared-actor checks and community resource ownership passed. The
  read-only integrity check verified the transport and decoded identities
  of 54 artifacts. The full directory is 173,775,744 bytes, including the
  manifest, and below the 256 MiB ceiling. Balanced opening requirements are
  96,844,033 transfer bytes, a theoretical 15.50 seconds at 50 Mbps before
  request latency, loading and rendering. Root PCK transport SHA-256 is
  `bbfcc2c251b1818d79c99c8a6ca3aaad88cdaf1614d040d5142bbd17259b32d8`.
  Actual browser control and current prepared travel remain separate checks.
- The unified architecture, data, archive and five Godot suites passed after
  the prepared-road guard and opening timing changes. The later Continue
  source repairs passed the architecture ratchet. Candidate return and reload,
  exact Web packaging and the 50 Mbps/50 ms comparison remain separate checks.
- Current priorities are the measured construction and first-frame stalls,
  the large opening transfer and resource materialization, and return
  readiness across a resident revisit. The native earned-save return and Web
  report run cannot certify a contiguous fresh route. Performance and
  creative acceptance remain open.
- Pilot inputs are available in the current worktree. The editable Kael,
  Anwen and Ghoulkin sources include the retained lower-face, tailored and
  fitted-motion work. The voice collector now follows the living-cast model
  and Saga dialogue view extracted in Phase 4, with older snapshots using
  their original owners. Collection against `e6fc0e5` produced 1,556 runtime
  utterance records, and the 12 catalog tests passed. The two full inference
  fixture cases remained skipped. No new recording was generated. The
  directed pilot can build on the optional care exchange and Anwen's existing
  road briefing while retaining both cup/coat orders and the option to leave.
- Static inspection of the authored GLBs found weighted skin primitives for
  Kael, Anwen and the Ghoulkin, with 19,711, 51,066 and 14,550 triangles
  respectively. These are export-source totals across mesh nodes. In-level
  prepared geometry, LOD, equipment and deformation still need separate
  inspection. Anwen's raw count is the first place to check actual cost
  before changing her clothing or silhouette.

- The new preparation batch reuses the existing background loader for
  the named Greyfen cast and uses the same prepared Kael resource on
  Continue as the player body builder. The native comparison recorded
  a 1.53-second synchronous Kael load before this change. The retained
  renderer grouping still draws the complete entry view. A Continue and
  crossing performance pass remains open.
- Removed the earlier redundant audio preparation and moved authored
  arrival reactions and covenant completion to the supported-arrival
  publication. The north-road music tutorial now checks travel direction,
  so walking into Greyfen cannot trigger the outbound cue. This batch
  still needs rendered arrival and listening evidence.
- The exact local package includes 37,017,624 decoded texture bytes in
  `opening.pck`. The initial pack set has no byte-identical duplicate
  texture, mesh or prepared-scene paths across different packs. The
  opening texture budget reflects actual art dependencies. Reducing launch
  latency still requires tracing which surfaces the player needs first.


### Opening Performance Pilot

- Inspected the editable Kael, Anwen and Ghoulkin sources in Blender and the
  corresponding prepared Godot resources. The visible meshes have UVs and
  rig weights. Kael and Anwen have prepared LODs on every skinned surface.
  Ghoulkin body and eyes have LODs. Its small mouth and teeth remain intact.
  This evidence covers resource construction. Motion, actual LOD selection
  and frame cost still need an in-level check.
- Rendered Anwen's retained Blender source from the front, quarter and rear
  under neutral lighting. The straight front composition crops the hands.
  The quarter view includes them, and the rear shows the attached coat strip.
  The historical browser invitation screenshot places both people low in the
  frame, with the lower poses behind the dialogue panel. Current animations
  and the reported rear artifact still require actual game inspection.
- The local first-route audition has 18 spoken lines in the selected
  invitation, water, coat and briefing exchange. Twelve have byte-checked
  retained takes matching scene, canonical speaker and current text. Six
  use subtitles. The four narrator pages intentionally use subtitles.
  The optional care variants are included for comparison. All retained
  recordings still await listening approval.
- Contextual delivery now attaches stable authored IDs and
  selects exact takes for these scenes through the existing dialogue and
  audio owners. It adds a few authored framing cues and corrects the
  first briefing's older reference to the person Anwen is helping.
  The integrated dialogue and runtime owners passed 18 focused assertions in
  isolated Godot 4.6.3, covering both optional care orders, later greeting
  isolation, exact scheduling and rejection of wrong-scene or stale audio.
  The current isolated run attached the manager normally and produced no
  engine diagnostics. The architecture ratchet passed. The voice index
  also records these contexts and preserves exact selected recordings
  when a later generation batch deduplicates legacy lines.
  The completed Web export predates this edit. Its player checks
  remain distinct from the next integrated presentation check.

## Proximity-Driven Streaming - 2026-11-13

### All-Connection Travel Follow-Through - 2026-11-16

The activation-policy repair in `e8fab7f`/publication `9535929` is shared, not
Greyfen/Wychwood-specific. Source review now covers all **16 physical pairs /
32 directed connectors**, all **16 registered destination builders**, declared
destination/Quality pack dependency closure, boundary openings, authored/fallback
arrivals, failed-download recovery and the additional civic/legacy journey gates.
No extra gameplay run is authorized: the two earlier allocations are consumed.

| Physical Pair (Both Directions) | Retained Availability |
| --- | --- |
| Greyfen - Wychwood | Ordinary road |
| Wychwood - Deep Wood | Outward `main_teeth_in_rain/name_the_dead` |
| Deep Wood - Old Mill | Ordinary road |
| Old Mill - Burned Farmstead | Ordinary road |
| Burned Farmstead - Marsh Crossing | Ordinary road |
| Marsh Crossing - Bandit Road | Ordinary road |
| Bandit Road - Vargan Approach | Ordinary road |
| Vargan Approach - Vargan Court | Castle doorway/road |
| Vargan Court - Record Hall | Castle doorway/road |
| Record Hall - Undercroft | Outward `castle_haunting_cleared` |
| Greyfen - Deep Wood | Existing village shortcut |
| Greyfen - Vargan Approach | Existing village shortcut |
| Greyfen - Hart Glade | Outward confession objective |
| Hart Glade - Ruins | Return requires the retained Hart chapter/ending access |
| Old Mill - Lantern Reach | Expanded journeys; outward `main_empty_tables` |
| Undercroft - Hearthward | Expanded journeys; outward `main_house_many_names` |

Assembly/return-to-Greyfen, the legacy Ruins-to-Greyfen journey and homecoming
use the same foreground destination owner outside paired walking geometry.
Cemetery remains the existing Greyfen district, not a new standalone builder.
All explicit story/quest/revision gates, authored arrivals and source-support
recovery remain intact. No route is opened by fabricating progression.

A remaining source-confirmed blocker exists in legacy Oath Gate interaction:
every visual state except READY rejected Use, including ERROR and the TRAVELING
state left by a cancelled/failed journey or a cached return. These visual/preload
states no longer veto an explicit journey or retry. LOCKED remains blocking;
the existing destination loader still requires verified packs and supported
arrival before control. In direct mode, proximity does not start the redundant
legacy scene-preload requirement. Optional selected-road HTTP caching remains.

Both request entry points also reject overlapping download/restore work instead
of replacing its serial/destination. Destination preparation labels now name the
actual world instead of always Greyfen/Wychwood. These are scoped travel-owner
changes, not a replacement streaming system or art/content revision.

Static manifest inspection found every registered destination and its recursive
pack dependencies present, including Quality. Its first literal-parsing command
needed trailing-comma normalization for GDScript arrays; the corrected read-only
inspection completed. This is not runtime travel evidence. Compile/package
results will be recorded independently; previous Wychwood observations remain
attached to the previously tested artifact, not all 32 connectors or new changes.

Both changed GDScript owners compile. Candidate
`proximity-streaming-connections-20261116-6a9329a-r1`, source `6a9329a`, passes
base/Web export, retained metadata authority and complete package integrity:
**55 files, 173,598,000 bytes (165.556 MiB)**. Every asset-pack transport hash
matches the preceding release; no content or visual quality was reduced.
Root transport SHA-256:
`8cb740f1c4e930ff9cbf12341f6fb461f152f3ef87a1b243d114f7e1e4cde28e`.
Release manifest SHA-256:
`797cacb0aaeb9f3f584eb28c875d8cd2c440d5ade2f31648ced80e11d3031828`.
Select these exact bytes for development/main publication. The previous complete
package is retained under the new candidate's `previous-web/`. Vercel deploys
from Git; no manual deployment or rollout wait. No additional game execution,
browser run, screenshot, benchmark or test fixture was used. All-connection runtime
acceptance remains unverified; the source review and successful build do not
extend the earlier isolated Wychwood run to this new candidate or every world.

### Direct Activation Policy Repair - 2026-11-16

The creator authorized exactly two focused runtime runs. Run one used ordinary
Chrome keyboard/mouse input, a fresh isolated profile and the exact live
`proximity-streaming-direct-20261116-f72852b-r2` release. The remote manifest
matched local bytes. It reached the north road, passed the open leaf and triggered
travel, but never activated Wychwood within the 240-second functional bound.
No script/browser runtime error or failed HTTP response was recorded. The
failure screenshot shows the orphaned "Travelling to Wychwood" overlay.
Evidence: `D:/Temp/AshenOath/travel-two-runs-20261116/live-first.json` and its
adjacent evidence directory. No creator save or browser profile was touched.

Source isolation identifies a second prepared-neighbor requirement inside
`ZoneLifecycleService._load_zone()`. It ignored the direct-travel policy, requested
disabled speculative construction, then unlocked Greyfen without entering the
destination builder or clearing the overlay. Activation now uses the existing
`_wait_for_playable_road()` policy, matching entrance and physical-boundary entry.
Direct mode therefore reaches normal complete-world construction; prepared mode
retains its guard. No content, balance, geometry, save or hosting change is needed.

The existing focused browser driver accepts a manifest-matched production origin
and direct-travel policy, with passive HTTP/error capture. Its scoped sequence is
physical outward/return, earned Wychwood persistence and displayed-entrance Use.
No fixture, teleport or gameplay mutation is used. Run two is reserved for the
corrected production package; compilation is not its substitute. Historical
startup/performance failures and the separate creator save report remain intact.

Run two **PASS** on the corrected production package
`proximity-streaming-activation-20261116-e8fab7f-r1`, source `e8fab7f`:
ordinary New Game, physical Greyfen -> Wychwood, Quick Save with the same earned
journey confirmed by read-only IndexedDB inspection, physical Wychwood ->
Greyfen, then displayed northern-entrance Use -> playable Wychwood again.
The run used a fresh owned Chrome profile and unchanged production files served
locally with their real gzip headers. No fixture or gameplay mutation was used.
There were **zero recorded engine/browser runtime errors and zero failed HTTP
requests**. Screenshots show the actual Wychwood scene and Kael after both entries.
Evidence: `D:/Temp/AshenOath/travel-two-runs-20261116/corrected-second.json`
and `corrected-second_evidence/`. Both authorized runs are consumed; no third run
or unearned extrapolation to all routes is permitted by this result.

Compilation, retained metadata authority and full package integrity pass:
**55 files, 173,597,940 bytes (165.556 MiB)**. Every asset-pack transport hash is
unchanged. Tested root transport SHA-256:
`4411fb81fc6c393759f6550ccc77d2ba0b461e5bd6b5edd4aced49e0eb600833`.
Release manifest SHA-256:
`90a711e5b711ef86eb56fc19720dcb598b6a76cfc7d00f1a37974fce809803ab`.
The tested bytes are selected for development/main Git publication; the preceding
complete Web package is retained under this candidate's `previous-web/`.
Vercel deploys automatically; no CLI deployment or rollout wait. Local functional
results do not certify the creator's browser storage, production rollout, all
world connections, seamless travel, strict performance or actual phones.
No content, quality preset, save or creator browser storage was removed/reset.

### Direct Travel Restoration - 2026-11-16

The creator still cannot reach Wychwood and supplied a view of the closed
readiness leaf with a browser-save confirmation failure. The live release is
the entrance repair from `622add7`/publication `ecc6d35`; remote main/development
also match that publication. This is not explained by an older rollout. The
previous narrow local results do not override the creator's continuing failure.

Restore the existing demand-loaded travel path, traced against `a29972e`, rather
than another mandatory speculative-readiness repair. `REQUIRE_PREPARED_ROADS`
is false: available road leaves open during construction and remain open; Use
and physical boundary entry load the requested destination directly at its
authored arrival. Story-locked roads remain closed. Destination packs take
foreground priority and explicit attempts can retry previously failed downloads.
Existing complete-world construction, collision support checks, failure recovery,
camera setup and source-world retention remain authoritative. No readiness
result is faked, and no unsupported destination is made playable.

This is a targeted travel rollback, not a reset of content, saves, characters,
world geometry, quests or visual settings. Speculative scene construction and
whole-campaign cache scheduling are disabled in the active policy. Optional
selected-neighbor HTTP caching remains; normal loading presentation may appear
while the explicit destination prepares. Seamless/instant travel is not claimed.

Optional cache failures must not become required travel failures. Web prefetch
now reports `cache_skipped`, not a failed game pack, when CacheStorage is absent
or a speculative write fails. Required downloads still validate full identity and
can load without persistent cache. Promoting an in-flight speculative request
also promotes its shared browser operation, not only the Godot dictionary.
Cache open/match and speculative writes additionally have a bounded optional
wait under the existing operation abort owner. A stalled CacheStorage promise
cannot indefinitely prevent a required network download or pack handoff.
Save files, settings and the truthful pending/durable/failed storage receipt are
unchanged. The screenshot does not establish the exact save-confirmation cause;
do not suppress the warning or claim that durable storage has been repaired.

Four changed GDScript owners compile. Three inline JavaScript blocks parse
without execution after correcting the syntax-check command's extraction regex.
No new gameplay/browser run, automated runtime check, screenshot or benchmark is
authorized or performed. Package compilation and integrity remain separate from
runtime acceptance. Produce one source-aligned package and push development/main
once; Vercel deploys automatically, with no manual deployment or rollout wait.

The first direct-travel build (`proximity-streaming-direct-20261116-5779f10-r1`)
compiled and passed package integrity, but stays unpublished. Final static review
found unbounded CacheStorage waits still in the required fetch path. The bounded
shell correction requires a new source-aligned candidate; do not label the first
build as including it or publish that intermediate package.

Final direct-travel candidate: `proximity-streaming-direct-20261116-f72852b-r2`,
source `f72852b`. Base/Web export, retained metadata authority and full package
integrity pass: **55 files, 173,597,769 bytes (165.556 MiB)**. Existing asset-pack
hashes remain unchanged. Root transport SHA-256:
`b2648ab81f7dd9498e2f613c574881af2191ee7c8fa81c3ec67a021e40f74568`.
Release manifest SHA-256:
`2f8ea00c75d8b3da6b7e620f38b9170ebfdd499b172305c110f9a142a4e33559`.
These exact bytes are selected for the authorized combined Git push. No game
execution or browser acceptance is asserted, and save durability remains a
separate unresolved creator report. Keep the immediately preceding package for
rollback; do not reset browser storage or force reload the creator's session.

### Road Entrance Requests - 2026-11-14

The creator still could not leave the village after `d407e04`, and directed a
repair without more questions. Read-only production identity inspection confirms
the live manifest is the r3/`cc35158` package, not an older rollout. Adjacent,
campaign and actor pack URLs respond HTTP 200; raw adjacent headers include the
expected gzip encoding. No Vercel settings were changed.

The previous walking checks did not cover ordinary entrance Use. Source review
finds that connected gates were explicitly removed from interaction targeting and
monitoring. `_request_zone_load()` also discarded an explicit request after
asking for background preparation. A player could neither use the normal gate
nor rely on that request completing. Failed jobs recorded a retry time which the
background scheduler never consumed. These are additional source-confirmed
defects; the earlier narrow functional passes do not establish whole-road access.

Connected entrances now retain their existing IDs, physical routes and door
presentation while joining the normal nearby interaction index. This applies to
procedural and authored scene markers. Explicit Travel is retained by the
existing seamless service, pins destination selection, and uses the existing
activation path once complete readiness is true. No modal road loader is added.
Leaving the local entrance, death, quality/journey changes, a closed story gate
or another journey load invalidates the intent; deferred completion checks its
serial and ordinary control/dialogue/combat ownership. No menu preparation can
start a journey. Manual retry remains available; failed jobs get at most two
automatic retries after their existing backoff rather than permanent silence.

All six changed GDScript owners pass check-only compilation. An initial inferred
Node type compilation failure was corrected before the final compiler passes.
No new game/browser run, screenshot, benchmark, automated test or fixture is
authorized or performed in this continuation. Prior run evidence stays scoped to
its exact packages; entrance-use behavior and runtime acceptance of this repair
remain unverified. Content, population, quality, saves and story gates are retained.
Build and package identity will be recorded before one Git publication; Vercel
deploys automatically, without a CLI deployment or rollout wait.

Candidate `proximity-streaming-entrance-20261114-622add7-r1`, source `622add7`,
passes base/Web production export, metadata authority and full package integrity:
55 files, **173,593,931 bytes (165.552 MiB)**. Asset-pack content is unchanged.
Root transport SHA-256:
`e647eec5f3f9d3d93baf24a3fe91bd6bedee3c4db6bc5316b65685573a5c498e`.
Release manifest SHA-256:
`b50e0bd3ec315a8c4172751de6816b897f363dffcab237b1385d9afb2fca5b19`.
Select these exact bytes for the authorized Git push. Compilation/publication
does not convert the prior walking evidence into a runtime entrance-Use pass.

### Blocked-Road Follow-Up

The creator reported that roads remained blocked and authorized one focused
runtime verification. Source review confirmed the 30-second opening checkpoint
timer still gated all neighbor preparation, transient arrival generations could
discard valid work, and readiness waited for a per-object offscreen render of
the complete world while repeatedly charging the active world's frame time.
The correction starts after the two-second control grace, keys ownership to the
stable journey ID, deduplicates entry-view render groups, and requires one real
entry-view render rather than drawing every distant prop before opening a road.
The prepared reverse gate opens in its private viewport before that render.
Greyfen return construction retains its original gameplay-layer-only attachment
instead of attaching decoration twice. All world bodies, geometry and quality
remain present; no assets were changed. The read-only observer exposes progress.

Verification is one isolated desktop Chrome case on the exact rebuilt package:
ordinary New Game, eastern priority, northern reprioritization, a held adjacent
pack with source movement, then Greyfen/Wychwood travel and return. No existing
user save is imported or overwritten. Compilation/builds are separate from this
single runtime allocation; no passing outcome is asserted before its report.

The first run on `proximity-streaming-fix-20261113-b789b53-r1` reached real
New Game control without engine errors, then its optional eastern-route planner
returned no path before movement. Report:
`D:/Temp/AshenOath/proximity-road-fix-20261113/verification.json`.
The creator explicitly authorized one replacement crossing run on those same
bytes. The driver now attempts the authored northern road with ordinary input if
the optional route planner cannot produce a path; no teleport or state mutation.
The replacement reached `(5.75, 0.03, -23.36)` on Greyfen's northern connector,
with control enabled and no pause/modal loader, but failed waiting for its held
adjacent download: no background HTTP request had started. Report:
`D:/Temp/AshenOath/proximity-road-fix-20261113/replacement-verification.json`.
Neither report verifies crossing, return, east/west prioritization or performance.
Initial preparation was still very slow; no startup-speed target is claimed.

That second result exposed an additional source-confirmed queue deadlock:
Greyfen's general zone dependencies include optional `actor_m05`, while its
startup dependencies deliberately do not request it. `prioritize_zone()` pins the
general set, and the scheduler treated its unrequested member as outstanding,
therefore refusing every non-foreground download indefinitely. Queue reservation
now requires an actual outstanding request. Queued/downloading/verifying/mounting
foreground work still takes priority; an absent, cancelled or failed request does
not reserve all future slots. No pack requirement, asset or quality was removed.
The repaired manager passes Godot check-only compilation. A further targeted
runtime recheck requires explicit renewed authorization; none is implied by build
success. Rebuilds reuse the explicit preceding candidate's verified asset packs,
preserving all earlier packages and reports.

The creator authorized the corrected-package crossing recheck. Build
`proximity-streaming-fix-20261113-0add917-r2` compiled and passed package integrity.
`corrected-queue-verification.json` in the same report directory proves the
adjacent HTTP request started, ordinary movement continued while it was held,
and the released destination reached playable Wychwood without a modal loader.
The outward event's 277,681 ms includes route walking, deliberate hold and full
preparation; it is not a warm/cold transition timing result. The return failed
its 300-second functional deadline, with the source still controllable and no
engine/browser errors. No full crossing-case pass is claimed.

The cached-root fast path preceded missing-pack requests, while `has_prepared()`
still required all current destination packs. On return, optional `actor_m05`
had only been HTTP-cached, not mounted. Pack requests and failure handling now
precede that fast path; a retained world cannot permanently bypass the operation
which makes it eligible for control. The changed service passes check-only
compilation. The creator authorized one earned-save return-only recheck: preserve
the isolated profile/origin and use ordinary Continue into the earned Wychwood
checkpoint. Do not replay New Game, the held-download check or outward crossing,
import fabricated progress, or treat this authorization as another full campaign.

Final candidate: `proximity-streaming-fix-20261113-cc35158-r3`, source `cc35158`.
Compilation and complete package integrity pass: 55 files, **173,590,711 bytes
(165.549 MiB)**, unchanged asset-pack hashes. Root transport SHA-256:
`64fa19e3d53cddc3e17b8582336ea87ab5c3f365d2fddcbd64e1e11f74a02a86`.
Release manifest SHA-256:
`12b89724db30e63802defa2c20a263fb5a519bd0d7f34574f7d92df7bcca9ec6`.
The authorized `earned-return-verification.json` passes on these exact bytes:
read-only persistence inspection found the earned journey
`1794583915-219380`; ordinary Continue restored Wychwood; ordinary walking reached
playable Greyfen with no physical-road modal loader and no engine/browser errors.
The captured return view shows Kael and supported connector scenery, not a blank
world. The test-owned profile and origin were preserved; user saves were not used.
The 149,836-ms return event includes full destination preparation and movement,
not an isolated transition measurement. Its one-frame FPS sample cannot establish
frame-rate compliance. Startup/preparation remain slow; no speed target is passed.

The earlier r2 held-download/movement and outward observations are retained,
not re-run or relabelled as r3 observations. Continue retires prior runtime roots,
so this final case proves the earned return, not every same-session cached-root
permutation. The cached-root ordering repair is source-reviewed and compiled;
other routes, priority switching, phone behavior, audible mix and strict
performance remain outside these completed observations. No creator acceptance
is inferred. Publish these exact Web bytes through the existing combined Git
push; Vercel owns automatic deployment, with no CLI deployment or rollout wait.

Continue from `a29972e` on `codex/art-recovery-anwen`. This is the approved
proximity-streaming implementation, not the superseded upfront-Wychwood wait.
Greyfen's initial readiness is unchanged. Neighbor preparation starts after two
playable seconds; road distance, movement heading and the objective set priority
at 10 Hz. A 4-metre advantage sustained for 0.5 seconds changes focus; the
9-metre committed approach wins immediately. Camera rotation does not set focus.

All atlas destinations have jobs. Accessible destinations enter a breadth-first
HTTP/disk-cache queue; only one speculative transfer runs alongside required
traffic. Cache-only Web transfers do not copy packs into engine memory. Queue
reprioritization retains in-flight work. One inactive engine-resident destination
is built at a time, with shared assets retained after a change of road. Discarded
scene work is explicitly reset rather than reported as completed progress.

Construction uses 0.5-ms cooperative slices, up to 1.5 ms when recent frames have
headroom. Road geometry, static batch groups, ecology actors, scene resources,
audio preparation and finalization are separate work units. Required geometry
receives one-shot, one-group render preparation in a 64px isolated viewport,
with quiet frames after slow render completion. No continuously rendered second
world, population cut, texture downgrade or new engine-thread requirement.

Physical road requests never start a full-screen loader while unready. The source
world stays live behind its supported crossing guard; a local Use/Retry prompt
requests the road. Only a ready context can commit an arrival. Existing explicit
Continue, recovery and quality-loading presentations remain. Current story/quality
dependencies invalidate only the owned destination. Retiring geometry releases
in slices after the existing renderer grace period; animation owners clear before
meshes. Prepared audio retains the current mix until legitimate activation.

Build-only contract: source review, compiler invocations, asset export and package
integrity only. No game, browser, screenshot, automated runtime test, profiling or
benchmark is authorized. Runtime smoothness, all route crossings, memory, sound,
phone behavior and performance acceptance remain UNVERIFIED. Atomic resource
loads, pack mounting, driver work and final scene publication are not claimed to
fit a hard 1.5-ms ceiling. Earlier failed measurements remain historical evidence.

Delivery uses one combined Git publication; Vercel deploys automatically. No CLI
deployment or wait for its rollout. Keep 256-MiB total, 200-MiB warning and
individual Git files below 100 MiB. Implementation is not user acceptance.

Build result: `proximity-streaming-20261113-9031b9c-r2`, source `9031b9c`.
All changed GDScript owners compiled, and inline JavaScript parsed without
execution. The first packaging attempt stopped at a metadata-compactor helper
precondition; its output is preserved and was not published. The corrected build
passed Web export, retained metadata authority and package-integrity checks:
55 files, **173,587,908 complete bytes (165.546 MiB)**. All deployed asset packs
retain their preceding exact hashes; changed payloads are the Web root, shell
and manifests. Root transport SHA-256:
`405b81f392bf0beb551e4123d4881abab6e538f9ef6c08ecccd425132dc29b7a`.
Publication is the combined Git push following this source/export checkpoint.
No current gameplay or performance result is asserted.

Later acceptance scenarios: move toward north/east/west roads and change direction;
observe normal NPC/combat/input behavior while preparation progresses; approach
a cold road, turn away and Retry after an outage; cross and immediately return;
change quality and Continue the exact selected journey; check all physical links,
visible scenery, collision, audio continuity and phone input. These are pending
user checks, not an additional authorized agent verification run.

## Current Combined Implementation - 2026-11-06

Authorized scope: A Coherent, Living Campaign. Continue the retained game from
`1b3e397` on `codex/art-recovery-anwen`, physically in D:/Projects/AshenOath.
The older per-ticket stops below are historical. Current delivery is one combined
candidate, development/main Git pushes, no manual deployment or Vercel waiting.
This execution is build-only: no gameplay, browser, tests, screenshots or benchmark.
Compilation and package-integrity checks are permitted; runtime acceptance belongs
to Rafa. Historical failures and 0/16 FINISH user acceptance are unchanged.

### Implementation ledger

| Layer / existing owners | Changes in this candidate | Retained implementation, not a new completion claim |
| --- | --- | --- |
| Travel and resources / OPT, FINISH-001/014/016 | Compile prepared-actor dependency ownership into per-design packs plus one shared owner; authored potential-presence lists cover each destination and ecology. Startup and selected Continue expand dependency closure; only the selected neighbor gets speculative world preparation. Early browser downloads reuse existing verified promises and respond to destination priority. | Explicit zone contexts, bounded 1.5 ms main-thread publication, generation/dependency guards, source-side support, renderer-safe retirement, cached returns, 14 connector pairs and existing regional profiles. No active pack unmounting, content deletion or quality reduction. |
| Combat / PLAYFIX, FINISH-004/006 | One straight-arrow speed contract for real and training shots: ammo-authored 28/30/26 m/s at full draw, scaled 65-100%; retained damage. Real swept thrown bombs with gravity, impact/fuse, 45 damage, six-metre unobstructed blast; persistent supported traps, maximum three per region, first eligible hostile slowed four seconds. Equip from paused inventory; deployment uses normal input and consumes only a valid placement/release. | Existing bow alignment, muzzle obstruction, aim assist, action ownership, civilian protections, enemy balance and contact effects. No invented bodkin piercing or burning-arrow effect. |
| Living cast / CAST | Far but visible actors retain a coarse animation schedule instead of freezing. Scene dressing tracks the actual flags read by its current projection, avoiding unrelated rebuilding. | Current 33 asset candidates, merged canonical cast/aliases, absence handling, nearby perception, species habits, interruption priorities and approved music ownership. Candidate art is not user-accepted art. |
| Story / WORLD-SAGA, Living Road | Shorter optional opening with care, a practical repair and one personal road concern. Different work timing/acting for bell repair, snares, doors, lift, signals, forms and seeds; physical loop/post/brake movement follows work and resets to saved progress on interruption. Castle's correction repository uses records and shelving, distinct from the Hartlands' stone memorial. Correct the merged Nera crossing introduction. | All 21 base quests, 30 regional quests and six escort chapters retain IDs, rewards and branches. Existing regional performances, distinct main-quest structures, early clues, one-time rewards, private knowledge, four endings and homecoming stay authoritative. Strong existing dialogue is retained; this is not a wholesale prose replacement. |
| Usability and leisure / FINISH-005/006/013 | Six settings groups with toggles, selectors and sliders; retained remapping and touch sizes. Nessa/Rook/Tor provide casual/practised/skilled board opponents with bounded chess search, distinct responses, invitations through walking routines and one-time prizes. Correct side-to-move draughts termination and Three Marks concession rendering. Tool descriptions match actual behavior. Footstep material comes from supporting geometry, with regional fallback. | Three Marks, draughts, chess, archery, scrollable touch-sized boards, resumable sessions, existing economy/oils/fittings, camera settings, browser audio routing, subtitle fallback and text-matched recorded voices. No essential-evidence or relationship victory gate. |
| Delivery / FINISH-016 | Combined source-aligned export, resource/hash ownership and size accounting; intended paths only in Git. | Below 256 MiB total, warning at 200 MiB, individual tracked files below 100 MiB. Build bytes are not runtime memory. |

### Compatibility and review notes

- Traps add `world.field_devices`; absent legacy data starts empty. Saved records
  retain zone, ID, local position and yaw; unsupported restored devices stay dormant,
  not teleported or refunded. No offline simulation or free supplies.
- Existing campaign objective and partial-work IDs are unchanged. Work presentation
  reads progress; it does not award XP. Optional omissions remain unknown.
- Per-zone actor requirements include possible returns/aftermath, not just first
  arrival. Ecology augments the declared list at packaging. Required resources must
  mount before actor construction; the catalog and recovery resources are preserved.
- Settings write existing preference keys. No preset, save, quality, protagonist or
  equipment migration is introduced. Slow gameplay frames are no longer dropped by
  the optional monitor's former 250 ms filter; no new measurements were made.
- Historical connector geometry repairs remain intact, including the shared arch;
  this release does not claim a new visual pass on every connector.
- Existing regional stories already contain investigation, repair, bounded escort,
  social play, rescue, choice, handover and return. Retaining them avoids replacing
  strong authored scenes simply to inflate the change count. Distinct work timing
  and animation are implementation, not evidence that chores now feel enjoyable.
- Existing 33 character candidates and original sources remain untouched. No broader
  art-quality acceptance or realistic-character claim is made.

### Build and publication

Candidate: `coherent-campaign-20261106-r3`. The first export stopped because actor
partitioning correctly moved its textures but left the old Opening Materials
preset empty. The corrected compiler retires that empty preset/dependency only;
all its textures retain their declared actor owner. No dummy resource or quality
reduction is used. Static review also added Bell-Eater and its summons to Greyfen's
potential cast because their encounter can begin without a zone reload.
The second export exposed a preset-index gap after retiring that pack. Godot stops
reading at a missing numeric index; the compiler now renumbers all presets together
with their options. Both unsuccessful exports are retained under `.release-gate`.
The retry retains the already compiled audio/geometry; no gameplay was launched.
Compilation/export completed. The isolated exported-resource check passed for all
33 compiled actors and 32 safely omitted duplicate source scenes, with no gameplay.
The copied `web/` package passed the existing read-only hash/size/graph check:

| Package fact | Result |
| --- | --- |
| Complete directory, including manifests | 205,604,120 bytes / 196.08 MiB |
| Transport artifact inventory | 205,578,148 bytes, 50 artifacts |
| Decoded artifact inventory | 253,470,635 bytes; not runtime memory |
| Largest tracked Web file | opening.pck: 69,633,599 bytes |
| Balanced/Potato opening dependency inventory | 122,026,924 bytes |
| Quality opening dependency inventory | 129,251,193 bytes |
| Additional Wychwood dependencies after Greyfen | 11,339,916 bytes, previously 50,789,794 |
| Root PCK transport SHA-256 | 92a76263b89f97440a12d81d602bfab0b8090324bc05ad70b3e66583117166c0 |
| Root PCK decoded SHA-256 | 71b914b1a951c085430bd82111be891ad825c807c79ff6c0c05b0a4040473810 |

The destination split reduces Wychwood's additional download inventory by about
77.7%, not a measured transition time. Opening inventory increases 4,317,040 bytes
over 117,709,884 because it now explicitly covers potential Greyfen encounter and
ecology resources as well as partition overhead. Its ideal transfer floor at
20 Mbps is 48.81 seconds before preparation, versus 47.08 previously. This does
not meet the retained 15-second cold-control target and is not claimed as a startup
speed improvement. No bytes, population or quality were removed to conceal that
limitation. Future startup work must address the large scenery/resource inventory.

No automated behavioral test, browser, gameplay, screenshot, benchmark or profiling
run was performed. Static diff review passed. User acceptance remains pending.
The manifest honestly records the baseline commit with `source_dirty: true`; the
combined Git commit contains the changed source and these exact generated bytes.
Git delivery does not confirm Vercel success; hosting is intentionally not polled.

### Consolidated user acceptance

1. Cold/warm launch, immediate menu controls, destination-first Continue, Retry,
   persisted Quality and complete scenery/actors at first control.
2. Greyfen-Wychwood and regional crossings in both directions; cancellation,
   immediate reversal, cached returns, late-story cast and unchanged gates.
3. Bow in both cameras, partial/full draw, aim assist, wall clearance and practice
   ammunition; bomb tap/hold/cancel/cover; invalid trap placement and three-trap cap.
4. Save/reload and browser restart with exact journey, preferences, partial regional
   work, deployed traps, inventory, rewards, decisions and all four endings/homecoming.
5. Clear and obstructed Use, sword/casting ownership, actor work/interruption/return,
   Nera's single local identity, and people reacting without new civilian death rules.
6. Each game's three opponents, concession, interrupted board restoration, forced
   draughts captures, prize nonduplication, scrollable boards and actual-phone touch.
7. Optional introduction/skip, private/public accounts, alternate clue order, repaired
   mechanisms, six regional returns and Castle-versus-Hartlands memorial purposes.
8. Grouped settings/remapping, short screens, daylight/night materials, footsteps,
   music, dialogue ducking, focus/pause recovery and audible volume persistence.
9. Reference-PC startup, sustained play, slow frames, transitions and owned-process
   memory against the retained strict targets; phone performance reported separately.

## Historical Director Repair - 2026-10-28

The approved ten-child roadmap in [FINISH-000](../finish-line/FINISH-000.md) is
current. One child is implemented, verified and delivered at a time, then waits
for Rafa's acceptance. Existing systems and the seven cloud commits through
`2620ab8` remain the baseline; this is not a replacement recovery program.
Rafa subsequently authorized continuing through child 10 and removed Vercel waiting:
push development/main, do not poll hosting or perform a separate deployment.
No user acceptance is inferred from Continue or from successful compilation.

### FINISH-008/WATER-AFTERMATH (awaiting Rafa; Git receipt owns push status)

Continues opening-purpose push `08e5ef4`. The existing optional water quest now
projects its saved branch into a contained timber collection channel or an open
natural run with a relocated stand. Removed debris, screen/gate and individual
pots follow recorded work. Prompts and the pot objective use the same physical
stations; Iven/Edda acknowledge only the completed recorded outcome. Unknown legacy
branches stay unknown. No new quest, reward, save schema, bridge or river collision.

Isolated native work/save/reconstruction/once-only 500 XP checks pass, with two
distinct layout captures. First-run fixture unlock/process-order mistakes are
recorded as HARNESS failures, corrected before the successful rerun. This is not
an earned browser route or actual Wychwood interaction/phone acceptance. Existing
strict performance and parent 0/16 acceptance remain unchanged. Compilation and
package integrity pass at 162,891,255 complete bytes, with seven unchanged packs.
Git delivery is recorded by the publication receipt; stop after push, no Vercel wait.

### FINISH-007/OPENING-PURPOSE (awaiting Rafa; Git receipt owns push status)

Continues pushed child 8 `e3a8848`. Give Anwen's retained introduction a concrete
destination and purpose, with one northern-road objective. Care remains visibly
optional and does not interrupt a completed investigation; Maren stays separate.
The investigation still needs three of five clues, so the report and Anwen's
return variants now condition optional testimony on saved objective facts.
Neutral choice labels/receipts do not invent a token, wire or witness consent.
Remove the already-earned interview's redundant disabled completion action.
No quests, gates, rewards, actor art, encounter or save schema changes.

Existing dialogue checks pass: six isolated clue-order/report cases, early
evidence, unknown optional history after save/load, unchanged personal consent,
once-only completion and unified north-road guidance; general dialogue check pass.
Normal-input browser coverage reaches Anwen's main account without care chores,
the northern-road tracker, Wychwood crossing and three clues. Oren/drag marks are
deliberately undiscovered; Maren stays optional. One creature is defeated, but the
remaining fight/report is not completed: close strikes miss and cast direction is
inconsistent with the marked target; input-control versus game ownership is not
isolated. This is a disclosed coverage gap, not a combat pass or confirmed diagnosis.
Quick Save reports browser storage confirmed; no captured console warnings/errors.
The final r2 only shortens the new clipped Anwen hint; reuse unchanged route evidence.
Final compilation and package integrity pass at **162,887,031 complete bytes**;
seven asset packs remain unchanged. No replacement browser run or restart-durability
claim. The scoped report records exact hashes, evidence limits and owned-process cleanup.
No performance or user acceptance claim. Push this child only, without waiting for
Vercel; WATER-AFTERMATH remains next and has not started.

### FINISH-013/CONNECTOR-COMPOSITION (awaiting Rafa; Git receipt owns push status)

Continue from targeting delivery `d96d2d9`. Layer-isolated native gameplay-camera
views identify the soil `Bank`/`BackSlope` in `ConnectedRoads/RoadTo_*`; hiding the
frontier leaves the wedges, hiding the roads removes them. No frontier, boundary,
material, lighting or character change is justified by this finding. Closing the
ends alone leaves an oversized ridge and poor bend framing, so that first result
is not the delivered repair. The final contour has lower rounded shoulders,
ground-level runouts, identical crest stations and retained metre-scale soil UVs.
Outer slopes use existing exact camera-only clearance without new player bodies.
Keep the old arch on its existing piers, unchanged floors, gates and atlas.
Final native approach/entry/bend/return/west captures pass the named composition
review; 20 affected directional consumers and 60 capsule segments pass geometry/
physics. The partly roof-obstructed east baseline does not establish east visual
acceptance. A default-120s capture timeout and early fixture errors are disclosed,
not performance passes; the bounded composition capture allowance changes no game
deadline. Candidate `connector-composition-20261029` compiles and passes exact
transport/decoded hash and package checks at **162,886,424 complete bytes**; seven
unchanged packs reused. Normal-input in-app Chromium Continue and night Greyfen ->
Wychwood -> Greyfen pass on those bytes, without captured console warnings/errors.
Browser controller timeouts recover on the same tab. A mistaken return approach
contacts the existing piers; ordinary movement/look clears it. Some gate/pier
close-angle camera crowding and angle-dependent surface striping remain visible,
not claimed fixed by the named soil repair. Temporary tab/server cleaned up and
viewport reset. Source-aligned development/main pushes finish delivery; no Vercel
waiting, no child 9, and parent user acceptance remains 0/16.

[Connector evidence](../../outputs/AshenOathTheRoadBetweenCrowns/release_reports/connector_composition_20261029.json).

### FINISH-005/HONEST-TARGETING (awaiting Rafa; Git receipt owns push status)

Continue from child 6 at `16707bc`; retain its collision/approach changes and all
prior character fixes. Target visibility no longer infers ownership from 1.2 m
proximity or an arbitrary zone ancestor. Skip only descendant bodies or an
explicit collision-object owner and continue checking for other walls. Preserve
the ground-clue/player-eye and travel-volume rules, shop fallback, focus scoring
and dwell. Gameplay Use freshly validates the displayed target; stale virtual
requests cannot activate a previous prompt. Small Greyfen handling fixtures and
seats advertise only their actual activation reach, with explicit table ownership
for its pieces. Native visibility and dispatch probes pass; the latter includes
remapped key de-duplication and virtual requests. An initial fixture constructor
error and unattached test-service cleanup warning are HARNESS-owned, not runtime
game failures. Browser observation also finds an unclassified field-trial marker
crowding out the board: add its existing optional-companion focus metadata, not
another scoring system. Focused optional selection passes. Final
`honest-targeting-20261029-r2` compiles/packages at **162,885,942 complete bytes**,
reusing seven packs. Anwen dialogue and Mira shop access pass on unchanged
dependencies; genuine Continue, ordinary board Use and mouse Chess selection pass
on final bytes. Initial stale-server cache is a local HARNESS failure resolved
by restarting only that server; no further artifact change. A nonfatal Canvas
triangulation error during initial village movement remains an unresolved
presentation observation; final scoped use adds no new errors. No phone, round,
all-world or performance acceptance claim. Push only; do not wait for Vercel.
CONNECTOR-COMPOSITION follows this retained targeting baseline; see current section.

[Targeting evidence](../../outputs/AshenOathTheRoadBetweenCrowns/release_reports/honest_targeting_20261029.json).

### FINISH-007/SOLID-FURNITURE (awaiting Rafa; Git receipt owns push status)

Both existing game tables expose Chess through the current selector. Their
authored table/chair meshes were visual-only; construction now owns exact static
collision without adding it to GreyfenSocialPresentation. Native clothing/actor
repairs remain retained. The overlapping common bench/gathering positions move
clear, and finite opponent approach markers keep Rook off the table and Tor away
from the existing house. No replacement navigation or interaction authority.
The first fixture run passes 32 physical capsule sweeps but identifies Tor's house
obstruction; an old fixed-name boundary assertion is a separate harness defect.
Final native approach checks pass: Rook and Tor walk to their clear arrival
markers and the existing selector renders Chess. Invited actors remain scheduled
across ambient distance limits; the existing checked detour now handles stationary
walkers independently of lexical priority. No teleport, timeout increase or global
navigation replacement. Candidate `solid-furniture-20261029` compiles and passes
package integrity at **162,885,063 complete deployed bytes**; seven unchanged
packs are reused. Real mouse New Game and normal keyboard movement/common-table
blocking are observed without console warnings/errors. Existing decorative/quest
prompt priority limits the normal-input game check; Chess is covered natively,
not claimed browser-passed. Barrel-table and bench use remain user-unverified.
No performance gain or user acceptance claimed. Git pushes are the delivery
boundary; no Vercel wait and no child 7 implementation in this delivery.

[Furniture evidence](../../outputs/AshenOathTheRoadBetweenCrowns/release_reports/solid_furniture_20261029.json).

### FINISH-003/FACE-ARTIFACT Rear Correction (awaiting Rafa)

Rafa's rear-view screenshot demonstrates that the previous front opening left
an unwanted shell/cape. Remove both `hood` and `mantle` from the cleric recipe,
keeping native anatomy, hair, clothing, staff, palettes and animation. Do not
modify other professions or delete retained assets. Reconfiguration retires only
obsolete silhouette-owned attachments. The existing capture now checks stale
layer retirement and front/side/back/rear-quarter views across five face/motion
states for Anwen and the pilgrim. Native capture passes; rear views show the
reported shapes absent. Build `cleric-rear-cleanup-20261029` replaces the previous
candidate through base/root exports, then development/main pushes. No browser
replay, campaign, benchmark, Vercel wait or next-child work is part of this fix.
Compilation/package/push identity is recorded in the linked evidence/receipt;
formal FINISH acceptance remains 0/16.

[Rear correction evidence](../../outputs/AshenOathTheRoadBetweenCrowns/release_reports/cleric_rear_cleanup_20261029.json).

### FINISH-003/FACE-ARTIFACT First Repair (historical; rear view rejected)

- Isolated Anwen and `shrine_pilgrim` role captures identify the added
  `SilhouetteEquipment_hood/FittedLayer/RoleShape_hood` as the covering geometry.
  The Monk robe group is closed over the face despite excluding the separate
  face object; hiding that layer restores intact anatomy. Orientation alone
  fails. The unnamed walker in the original report remains an inferred match.
- Repair the retained mesh's face/hairline opening and crown fit, preserving
  native faces/hair, rigs, clips, materials, mantle, staff and identities. Update
  its existing compiler/provenance, not another facial system. Earlier narrow
  opening/fit candidates clipped hair and are not the delivered mesh.
- Paired front/side captures cover neutral, blink, speech, gaze and walking on
  both recipes. Final Web bytes pass mouse New Game, ordinary care-area approach,
  displayed Anwen Use and clear-approach dialogue with a visible native face.
  No console warnings/errors. Controller timeouts and viewport changes recovered
  on the same tab; no restart/reload or gameplay override. Not all-view art approval.
- Opening/root build and existing package integrity pass for
  `face-artifact-20261029`: 162,882,017 complete deployed-directory bytes including
  the manifest. Seven unchanged packs reused. No speed or memory gain claimed.
- Care furniture, targeting and approach-dependent camera crowding remain open
  under their bounded owners. Formal FINISH acceptance remains 0/16. Push this
  child, do not wait for Vercel, and stop before SOLID-FURNITURE.

[Face repair evidence](../../outputs/AshenOathTheRoadBetweenCrowns/release_reports/face_artifact_20261029.json).

### FINISH-003/ANIMATION-LIFECYCLE (developer-verified; push receipt owns delivery)

- Keep the existing AnimationTree, imported clips, prepared skins and cloud binding
  fixes. Configuration now checks the actual required clip-to-skeleton targets,
  rejects a second owner and tears down the old graph/timer on failed retry.
- Named/routine factories respect failure and register actor-specific diagnostics
  on their destination. Player/enemy/Hart witness drivers join the same weak-owner
  ledger. Existing construction, opening Retry and travel rollback cannot declare
  these failed actors ready. Invalid routines do not walk a bind pose.
- Cached activation reconciles each retained driver's existing frame/timer/external
  policy. A suspended or invalid driver is not reported as actively scheduled;
  death and committed action state are not replaced with a forced idle restart.
- Focused shared-animation and timer fixtures pass ownership, compatible bone
  motion, suspension, cache resume, failed reconfiguration, invalid bindings,
  readiness rejection, retry and death restoration. The timer fixture now uses a
  genuinely configured rig. One added death check initially used the wrong generic
  API; corrected to set_dead, passing on unchanged game code.
- One native graphical subsystem session on Intel HD 620 / ANGLE passes bone and
  skinned-mesh vertex readback for 15 opening actors and seven representative
  encounter rigs. Dialogue restores the previous clock; cached return resumes it.
  Readback is test-only, not added to gameplay, and establishes motion rather than
  merely counting AnimationPlayers. It does not approve anatomy or animation feel.
- Base/root and campaign compilation and package integrity pass for
  `animation-lifecycle-20261029`: 162,882,616 bytes / 155.34 MiB. Six unaffected
  packs are reused at unchanged input scope. Eleven campaign preparation/cancel
  checks pass; their existing shutdown ObjectDB warning remains disclosed.
- Final-package in-app Chromium mouse New Game, ordinary movement, displayed
  Anwen Use, dialogue open/close and post-dialogue movement pass. No console
  warnings/errors. Camera obstruction at the care area and malformed head/hood
  presentation remain observed GAME defects, not accepted visuals or a claimed
  face repair. Previous rigid-pose cause is not retrospectively declared proven.
- User acceptance remains 0/16. No new animation library, character replacement
  or performance claim is included. The QA server is stopped and the game tab
  closed; the failed initial server-start tab is temporary/end-of-turn cleanup.
  Stop after development/main push without waiting for Vercel; child 5 still
  needs Rafa's authorization.

[Child 4 evidence](../../outputs/AshenOathTheRoadBetweenCrowns/release_reports/animation_lifecycle_20261029.json).

### FINISH-014/SAFE-CONNECTOR-HANDOFF (pushed 5f43ab7; awaiting Rafa)

- Destination arrival and emergency fallback require actual, walkable collision
  owned by that destination. A foreign resident/preview floor cannot certify it.
  The old fallback that assigned y=0.95 without checking support is removed.
- The previous root, enemies and spatial owner are retained until handoff succeeds,
  including same-zone quality replacement. Failed destination support restores
  that source and rechecks its collision before releasing control.
- Arrival objectives, prepared story flags, consequence publication and autosave
  scheduling wait for confirmed support. Unsupported roots block all save capture;
  pending story persistence is retained, not silently discarded.
- Existing native checks pass: support failure/recovery and save gating; both
  directions of all 14 isolated connector strips and gate predicates; eleven
  prepared/cancelled campaign destinations; six Greyfen-adjacent collision/build
  crossings including immediate returns. Fixture placement is explicit and does
  not establish earned campaign or ordinary browser-input acceptance.
- The construction fixture's obsolete fixed-step assumption now awaits bounded
  ready/failure. It pauses the source simulation while comparing durable state,
  matching foreground travel preparation. Its shutdown ObjectDB warning remains
  disclosed. No strict timing, FPS, memory or phone acceptance is claimed.
- Source-aligned package `safe-connector-20261029` compiles and passes transport,
  decoded-hash, pack and budget checks: 162,875,328 bytes / 155.33 MiB. Base/root
  scripts were rebuilt; seven unaffected packs are identical to child 2.
- Normal-input in-app Chromium New Game and Greyfen -> Wychwood -> Greyfen pass,
  including immediate reversal and no console warnings/errors. Production saves
  were untouched (dedicated localhost port 43731). The temporary tab is closed
  and QA server stopped.
- Browser log observations: New Game handoff 947.5 ms, outward transition 4,846.1
  ms, return 574.7 ms. These are not controlled reference-PC measurements or a
  performance pass. Other connector pairs retain isolated geometry/gate coverage,
  not an earned all-regions browser journey. Phone/FPS/memory remain unverified.
- The matching FINISH-014 push receipt owns delivery. Stop after push; no Vercel
  polling and no animation-lifecycle work until Rafa authorizes the next child.

[Child 3 evidence](../../outputs/AshenOathTheRoadBetweenCrowns/release_reports/safe_connector_20261029.json).

### FINISH-001/RESPONSIVE-PREPARATION (pushed a587888; awaiting Rafa)

- The opening core is now six separately scheduled prerequisites, preserving
  authored ground, river collision, Anwen and all three gates. Every continuation
  validates the original generation/root; all full-village stages and the actual
  final-camera render still finish before control. Scene RNG continuity is retained.
- Gameplay dialogue/inventory UI preparation yields between its existing operations.
  Partial construction resumes without duplicating surfaces; Settings/save browsing
  keeps priority even while New Game is queued. Repeated New Game input queues once.
- Paused settings reloads advance their transition lifecycle without advancing
  gameplay or requiring an inaccessible Resume. Startup diagnostics distinguish the
  New Game input timestamp, its first rendered acknowledgement, and worst core step.
- Loading labels omit internal phase prose: known progress is percentage-only,
  non-ready progress never displays 100%, and missing-resource Retry details remain.
- Focused menu/UI cancellation/Continue selection/paused-transition checks pass.
  Prepared New Game also paints the accepted request before cached handoff, with
  repeated-input and cancellation coverage. Initial/final exports and exact package
  checks pass: `responsive-preparation-20261029-r2`, 162,872,366 bytes / 155.33 MiB.
- In-app Chromium reached complete Greyfen, and paused Balanced -> Quality now
  returns to usable Settings and Resume without reload or resource/runtime errors.
  This took approximately 48 seconds, which remains an explicit limitation.
- Browser controls timed out during the normal reload check; selected Continue on
  this candidate remains unverified. Initial candidate evidence is reused only for
  unchanged dependencies; the final acknowledgement boundary is fixture-covered,
  not represented as a second browser run. Controlled startup/100 ms response,
  phone and strict performance acceptance remain unproven, not relaxed.
- The QA server was stopped. Development/main were pushed as `a587888` without
  Vercel polling. No mandatory acceptance count changed. Child 3 was authorized
  subsequently and does not repeat these passed checks.

[Child 2 evidence](../../outputs/AshenOathTheRoadBetweenCrowns/release_reports/responsive_preparation_20261029.json).

### FINISH-016/PACK-CLOSURE (developer-verified; awaiting delivery receipt/Rafa)

- Reproduced all ten reported missing Texture2D imports from the current production
  root/opening packs, mounted in `D:/Temp/AshenOath/pack-closure-20261028/baseline`.
  Source checkout resources could not satisfy those requests. Baseline check failed.
- Environment OBJ/MTL texture references were not closed by export include filters.
  The compiler now derives a 32-texture environment dependency ledger from selected
  resources and material libraries. Export selections include texture import/remap
  payloads in one owner, preserving all authored texture data and material choices.
- New Game and selected Continue use the existing request owner and attempt guards
  to validate required environment textures before loading material parents. Missing,
  empty or wrong-type resources cannot become ready; Retry starts a fresh attempt
  without losing valid cached resources, saves or preferences.
- Isolated candidate package checks load 32/32 textures successfully. Required
  imports have one owner. Resource preflight/Retry, missing-pack/Quality readiness,
  stale-wait ownership and ten pack-integrity cases pass. The readiness fixture's
  obsolete missing adjacent-pack assumption was corrected, not relaxed.
- Production asset/script compilation and all eight packs passed. The complete
  17-file package is 162,869,651 bytes (155.32 MiB), below the 256 MiB ceiling.
  Largest Git artifact is 82,258,797 bytes. Required restored textures increase
  Balanced opening bytes to 97,940,318, a 39.18-second theoretical transfer floor
  at 20 Mbps; this is not a startup/performance pass.
- Final candidate `pack-closure-20261028-r2` restores three approved music streams
  byte-for-byte to retained HEAD after the old audio split step overwrote them.
  The standard build now reapplies the approved arrangements after that step.
  Only affected packs/root were re-exported. Runtime evidence remains from r1 at
  its unchanged texture, code, input and save dependency scope; no audio approval
  or second browser replay is claimed.
- An isolated in-app Chromium session at 1280x720 reached visible Greyfen by mouse
  New Game, moved over the bridge and earned a save. Saved Quality survived reload;
  selected Continue restored the journey and normal movement without resource or
  runtime warnings/errors. Production saves/preferences were untouched. Browser
  control timed out once during reload and reconnected to the same session.
- Separate GAME finding for child 2: changing quality while gameplay is paused
  leaves a blocking loading overlay. Session transition advancement is behind the
  paused-session return. Storage completed; fresh reload/Continue worked. Do not
  describe hot quality switching as passed or begin child 2 before acceptance.

Full bounded evidence and limitations:
[pack_closure_20261028.json](../../outputs/AshenOathTheRoadBetweenCrowns/release_reports/pack_closure_20261028.json).
The matching FINISH-016 publication receipt owns commit, deployment and HTTP
identity. Once delivery is confirmed, disposition is DELIVERED / AWAITING RAFA;
no mandatory FINISH acceptance count changes without the user.

Unchanged follow-ups remain: draughts adjudication, progression-gate assumptions,
Ranger facial parity, demonstrated stride defects, catalog-order recollections,
Castle/Hartlands memorial differentiation, regional interruption/endings,
sustained performance/memory, actual-phone and listening acceptance.

## Historical Combined Delivery - 2026-10-26

The user approved completing all FINISH source work and one push/deployment,
with runtime testing/acceptance owned solely by the user. Build/package and HTTP
identity safeguards are allowed; no further intermediate approval gate applies.
Current implementation: `finish-implementation-20261026`, based on published r14.

- Construction helpers now live in a zone-bound facade. Root metadata owns
  enemy/interaction collections, spatial service, batch buffers, lighting counters
  and world effects. The coordinator no longer substitutes its active fields.
  Destination callbacks and Area signals cannot mutate another active zone.
- Contexts carry generation, cursor and explicit progress/ready/cancel/failure
  results. Cancellation invalidates only its destination; scene RNG remains
  destination-owned. The facade retains the coordinator viewport while its root
  can reside in an isolated preparation viewport, and retires with that root.
- Seven geometry publication groups support bounded main-thread preparation.
  The opening yields on its existing budget rather than forcing a frame per
  detail; neighboring construction progresses each frame during movement.
- A concrete boss clock defect is repaired: leaving the arena cancelled the
  strike without releasing external animation ownership. Dialogue also restores
  the full earlier playback/suspension policy; manual and automatic clocks are
  mutually exclusive. This is a source-backed fix, not rendered-pose verification.
- Prepared-actor dependency metadata replaces blanket animation inclusion.
  Current generated libraries not referenced by prepared scenes are not shipped;
  retained embedded animations and authored recovery sources remain.
- Three direction-approved original music themes are developed and authorized
  for production replacement. Forest tension/combat belong to the adjacent pack;
  Greyfen no longer prepares them. Active/crossfading streams retain ownership;
  inactive regional music can release after playback. No listening pass is claimed.
- All 57 quests, region/secret/reward definitions, four endings, Maren, homecoming,
  existing facial assemblies, identities, saves, oil rules and visual presets remain.

Required compilation/package checks and publication are recorded in FINISH-000
and the latest FINISH-016 receipt. Actual runtime acceptance, reference-PC strict
performance, phone/WebKit behavior, art/feel and listening remain user-owned.
No r9 Anwen/Bell/Bog route or other unchanged passed check is rerun.

The final production package compiled and passed its integral artifact inspection:
17 files, 107,723,136 total deployment bytes. Root transport SHA-256:
`4b665aa89688463c27925dd336dec2da522c211dc26209a7dd04f86446b68d33`.
Build-only source/artifact corrections refreshed the affected base/opening/adjacent
outputs before the final freeze; other unchanged pack bytes were reused. No
gameplay implement/test/retest loop occurred. The final dependency payload still
implies approximately 19.23 seconds of transfer at 20 Mbps, before preparation;
strict startup and historical low-FPS/private-memory failures are not erased.

## Preserved Earlier Checkpoints


## Current Execution - 2026-10-25

Latest direct delivery instruction: "Stop asking for me to do anything. Finish
everything, then push and deploy. DO NOT STOP UNTIL YOU DO". Publish the combined
r14 implementation through the existing Git preview/staged-production/promotion
workflow without waiting for another user-run check. The zero-allocation game-QA
restriction remains; publication retains its existing package/HTTP delivery
safeguards. This authorizes delivery, not fabricated acceptance: rigid poses,
strict performance failures and remaining campaign/device/listening acceptance
stay open. No performance-certified or fully accepted release is claimed.

The publication receipt at
`.release-gate/living-road/FINISH-016-20261025T153542Z/publication.json`
owns the actual commit, preview, production deployment, promotion and live byte
identity outcome. Build IDs, preserved evidence and earlier unpublished states
below describe their original checkpoints; the receipt supersedes their delivery
status, not their acceptance results.

Continuation build baseline on `codex/masterpiece-rebuild`, HEAD
`0dcb4cd08e8d978692bd92253e9ea7ce72f28003`.
Last checked candidate **cohesive-foundation-r11-20261025**: 17 files, **104,922,005
bytes**; compilation, pack ownership and artifact integrity passed before the
current zero-allocation instruction. Root SHA-256:
`9289e4e22b360a573dd283ddd236ad9a3c003855383718f7e4484be81e13ea5b`.
Preserved build-only candidate **cohesive-foundation-r12-20261025**: production
export and transport packaging completed, **17 files / 104,924,932 bytes**
including the release manifest. Generated root transport SHA-256:
`49500889abec653dbea0310385a6e395f867a590f29eaeb7700d80b7b96c4011`.
No standalone package verification or runtime run was performed for r12. The
build's generated manifest is provenance, not independent artifact acceptance.
Location: `D:/Projects/AshenOath/.release-gate/cohesive-foundation-r12-20261025/export`.
Current combined build-only candidate **cohesive-foundation-r13-20261025**:
base, opening and production Web exports completed with no reported compiler or
parser error; transport packaging completed. **17 files / 104,926,223 bytes**
including the release manifest, below the current 256 MiB working ceiling.
Generated root transport SHA-256:
`a9fb60e902e7c3e827b6f23b21259cdbac02266a074194173efa1f0e075193f7`.
Location: `D:/Projects/AshenOath/.release-gate/cohesive-foundation-r13-20261025/export`.
No standalone artifact verification or runtime test was run for r13. r12 remains
intact; all candidates and the cumulative worktree remain unpublished.
Current combined candidate **cohesive-foundation-r14-20261025** includes the
bounded collision-ownership batch. Minimum base/root exports and transport
packaging completed: **17 files / 104,927,072 bytes**, including its manifest.
Generated root SHA-256:
`2c584eba1387b8c40c35488c525c06dbdeed8da29627d2d8f0d99cfe54e51a2c`.
Location: `D:/Projects/AshenOath/.release-gate/cohesive-foundation-r14-20261025/export`.
No standalone verification or runtime test was run. r13 remains preserved and
unpublished, along with the cumulative worktree and all genuine saves.
At the preserved build checkpoint, source was cumulative, dirty and unpublished;
`web/` and live production were unchanged. The latest authorized publication now
synchronizes the exact r14 Web bytes. No whole FINISH ticket or subjective/user
acceptance is inferred from this delivery.

Earned Wychwood combat/physical return/live Anwen report pass on r7; durable
settings/Quick Save/reload/Continue pass at their unchanged dependency scope.
The old report was not in that autosave; the r9 in-app-browser check below now
proves the actual automatic report checkpoint survives reload/normal Continue.
Post-control broad neighbor/campaign prefetch is now removed; selected saved
encounters and delayed recorded audio retain explicit dependency ownership.
The focused mounted-prefetch/saved-encounter contract passes cleanly.

**Browser-control blocker resolved in supported Codex in-app Chromium.** Desktop
Chrome/profile remain untouched. The actual earned return save was exported from
the preserved r4 report and imported through Saved Journeys into empty Manual1;
no flags, position or rewards were manufactured. Coverage is in-app Chromium,
not a claim of real Chrome or phone certification. Existing native/Chrome passed
checks remain valid at their unchanged scope.

Ordinary movement and displayed-target Use reached Anwen. The private report
completed Road of Crows and activated Bell Beneath Greyfen. Its automatic save
showed browser-storage confirmation. A real browser reload and mouse Continue
restored journey `1792911725-39238`, private evidence report, the Bell objective,
1,675 XP, four Marks, inventory/settings and health 113. Normal Export This
Journey before/after proves exact equality of all progression/quest/story data;
only timestamp, floor settling, world clock and last-world-position bookkeeping
changed in a later automatic save. Skipped optional Oren/drag-mark objectives
remain false despite overall quest completion. No duplicate report reward.

Evidence: `D:/Temp/AshenOath/cohesive-r9-anwen-before-reload.json` (SHA-256
`fe5ee8c9c75b67b1448525d8f0aba304113f4b16e2de89d21d73d3069ef4cde9`)
and `cohesive-r9-anwen-after-reload.json` (SHA-256
`f375e4d00816103fd83f73d8f99d715f947116fd56faf8b7906c0977edd0e9e4`).
This is focused persistence evidence, not whole-ticket/user acceptance.

The earned r9 route then completed cemetery Anwen, child/Harl grave inspections,
the Ghoulkin ambush, genuine iron discovery and chapel opening. A Bell-Eater
attempt failed through normal combat; recovery revealed a GAME defect: the
retained player's health restored but its animation driver's terminal `dead`
state did not. Kael remained horizontal while controllable. r10 fixes only this
new runtime owner: restore clears transient player action/hurt/IK/root poses and
resamples idle through the existing animation driver, without changing recorded
health, stamina, supplies, choices or rewards. Base/root rebuilt; seven unchanged
external packs reused. No game content, quality, population or balance change.

`cohesive-cached-player-restore-r1.log`: deferred creation and reuse of the same
dead actor PASS at exact health 47/stamina 31, no healing. The headless verifier
still emitted ObjectDB/one-resource shutdown warnings; do not claim a clean
overall shutdown. Its prior geometry probe had setup errors before the bounded
corrected run. `cohesive-cemetery-visibility-final.log` rules out index/wall
occlusion at the established Harl aisle points; the temporary probe was removed.
No collision or focus-threshold workaround was applied.

r10 in-app Chromium: normal Continue restored upright Kael and retained earned
progress. Bell-Eater defeated through ordinary guard/dodge/sword/potion input,
all three phases; shrine remained gated until defeat, then real UI chose cleanse.
Saved export `D:/Temp/AshenOath/cohesive-r10-earned-shrine.json` records journey
`1792911725-39238`, Bell resolved/dead, cleanse, Teeth in the Rain active, 3,250 XP,
five Marks, one Clasp, health 28.1296, no redroot potions, coin 15 and 24 arrows.
Soldier grave remains false; no optional-history fabrication. This is focused
technical progression evidence, not complete regional or subjective acceptance.
Current observed presentation issues remain: clutter competes for focus, canopy
can obscure care-area conversations, shrine entry briefly fills the camera with
masonry before settling, and large world labels compete with HUD text. Do not
mislabel combat tactics or these observations as an unexplained game hang.

r10 continuation completed Mira's briefing, chapel names, the real ritual-stone
action, physical return into Wychwood, and its single Bog Wretch through normal
Oathblade/heavy/guard input. Two potions cost 12 earned coin; both were consumed,
not manufactured healing. The real core choice returned the fragment to Oren.
Teeth in the Rain completed; Names They Burned is now active. Genuine export:
`D:/Temp/AshenOath/cohesive-r10-earned-bog.json`, SHA-256
`b3d4df2d757ec517b01a31c4879f93e43195f99568cf59ee44eaae17cd0e656b`.
Journey remains `1792911725-39238`; 4,750 XP/six Marks, health 81.1296. Optional
Moon Oil and the earlier omitted clues remain false. Browser storage confirmed.

Observed GAME presentation defects repaired in r11: full/titled speaker names
such as Mira Fen did not resolve to their live actor IDs, so her greeting was
falsely marked as a recorded account. Canonical bindings now match subsequent
lines; absent speakers retain their recorded-account fallback, including at the
core. Edric's legitimate Castle variant is also resolved. Focused greeting/reply
binding assertions PASS for eleven authored names; no broad dialogue replay.
The core no longer claims Moon Oil was used when heavy blows exposed it, and
Bog guidance names its authoritative Wychwood clearing, not obsolete Deep Wood.
Dialogue data, base and root rebuilt; all seven external packs remain unchanged.

Rigid-looking Bog poses remain a visual observation, not a proven frozen rig:
the bounded headless inspection found 46 valid animation tracks, changing bone
poses, one correctly driven visible skin, no invalid binds, 8,659 vertices and
17,898 positive weights. Logs: `cohesive-bog-animation-bindings.log` and
`cohesive-bog-animation-skins-final.log`. An intermediate probe edit had a parser
indentation error; corrected final run exited zero. The temporary probe is removed.
No speculative body replacement or visual acceptance. Connector traversal passes,
but the oversized dark screening geometry makes its dogleg hard to read.

**Current authorization: zero test and verification allocations.** The user
withdrew further testing after the evidence above. Do not launch a game/browser,
run a fixture, benchmark/profile, capture/review screenshots, or perform a separate
verification pass. Necessary compilation/package generation and source-only
implementation remain in scope. No new test fixtures or harness changes belong
to this build-only continuation. Historical testing allowances below do not
override this instruction.
Exact direct wording: "you are now given zero test and verification allocation".
It followed the r9 resume request and preceded the user's completed/remaining-work
status request. The status request did not renew testing. Later coordination
messages do not override that direct restriction; source-only work continues.

The r11 normal Continue restored the earned post-Bog journey, and ordinary input
crossed the physical Wychwood-to-Greyfen return. Greyfen register fragments have
not yet been collected. The IAB tab subsequently became unavailable; supported
browser inventory returned no tabs. Do not call that a failed save or reopen a
browser under zero allocation. Original Chrome profile and all genuine exports
remain preserved. Serve-only session 93134 was stopped; no QA server, browser
workload or native game remains owned/running. r11 package report:
`D:/Temp/AshenOath/cohesive-foundation-r11-package.json`.

Source-only route corrections now use the existing connector polygon in the
navigation dial, guide through actual dogleg bends, and check story availability
on every route leg. Compass directions prefer the physical passage, not obsolete
gate bearings; unavailable routes no longer receive a generic follow-road hint.
Forest passage banks and the bend cover use bounded contours with existing
materials instead of single flat sheets. Centerlines, ground, widths, gates,
population and textures are retained; the contoured bank/arch mesh owns its
matching collision. No appearance, clearance or performance pass is claimed.

The idle-restart source hypothesis does not explain the observed rigid poses:
the existing animation driver already restarts one-shot presentation clips.
Prior binding/skin evidence is also valid. No speculative animation change was
made and no further probe was run. Actual live pose/renderer ownership remains
unresolved, affecting character presentation acceptance.

### Source-Only Framing Continuation

The existing visibility solver tested the shared dialogue midpoint, not whether
both people remained visible. It also searched alternate orbit angles on every
tween callback, potentially changing the selected side during an entry. It now
selects one composition from midpoint and both participant sightlines, keeps
the chosen side through the transition, and retains the existing swept camera
collision. A best-visible fallback remains when no fully clear angle exists;
this is not a guarantee that an unknown foliage obstruction is resolved.

Greyfen's fitted shrine arch, oathstone and Mira's authored stall previously
had no camera-only surface collision covering their complete opaque geometry.
They now register their exact static mesh on the existing camera-only layer.
The arch aperture stays open; player movement, projectiles, Use visibility and
walkable support do not use this layer. Immutable triangle shapes are shared
by source mesh and weakly cached, with the owning visual/body retaining them.
No prop, actor, material, population or route was moved or removed.

Long interaction labels now wrap within a bounded width, retaining font size
and the complete text. Existing input-context changes already hide world prompts
for dialogue and restore target selection on return; no duplicate prompt owner
or new suppression mechanism was added. The existing HUD prompt remains intact.

Changed source: `scripts/camera_controller.gd`, `immutable_collision_shapes.gd`,
`greyfen_social_presentation.gd`, `game.gd` and `scripts/zones/greyfen_section.gd`.
Static diff review completed. No fixture, browser or other test was run. Rigid
poses are not claimed repaired. The exact care-area foliage owner and final
framing/clearance still require runtime/user observation. The r13 package rebuilt
opening as well as base/root because the changed Greyfen builder is opening-owned;
the six unaffected external packs were reused. Required Balanced transport is
48,125,380 bytes, not a measured navigation-to-control time. No startup/FPS/memory
gain is claimed. Build logs are in the r13 candidate's `logs/` directory. Build
session 9577 exited normally; no owned server, browser QA or native game remains
running. Generated sizes/hashes were read as build metadata, not reverified.

### Explicit Collision Ownership Continuation

The next bounded migration changes `scripts/zone_build_context.gd`, `game.gd`
and `zone_runtime_coordinator.gd`. Prop/tree collision batches now belong to their
zone root rather than mutable coordinator fields. Context box construction writes
directly to its explicit destination. Legacy game helpers resolve the same named
root-owned body, and legacy inspection/reset properties remain compatible views.
Two collision-body fields leave the compatibility swap list; the other builder
fields still use its existing synchronous scope. This is not a full context port.

Authored shape names, dimensions, transforms, layers/masks, construction order,
immutable shape sharing, scenery reservation policy and separate berm bodies
are retained. Each root reuses its own named collision batch, including on cached
returns, instead of losing that reference when coordinator fields reset. No
tree/prop placement, population, reward or save format changed. Existing contexts
for ordinary active construction still resolve the active root.

Source inspection also found a concrete cancellation hazard: after an owned root
was freed, its context's getter fell back to the active world's root, and
`set_story_flag` could fall through to a real campaign write. An explicit owned
destination lifetime now prevents those fallbacks. Cancelled context node/box
and story-flag writes cannot target the active world through those paths. Other
legacy helpers continue to require `run_step`; do not claim universal cancellation
proof or remove its existing guards.

Static source/diff review only; existing QA files were not modified or run.
The first r14 packaging invocation stopped before Godot compilation because a
reused ledger entry lacked optional `retained_from`. The in-memory build command
now adds/replaces that metadata property and resumes the same incomplete r14
directory, preserving r13. No game-source change or new test was involved in
that packaging repair. The minimum base/root exports and packaging then completed
without a reported compiler/parser error. Seven unchanged external packs were
reused. Build session 94749 exited; no owned build/server/game remains running.
Logs are under the r14 candidate's `logs/` directory. No numerical performance
gain, isolation/cancellation pass or user acceptance is claimed.

The single r12 build completed with no compiler/parser error reported by its
required base/root exports. Seven unchanged external packs were reused, not
re-exported. Logs are under the candidate's `logs/` directory. No new fixture,
test, browser, screenshot, benchmark, profiling or separate verification command
was run after zero allocation. Build session 44727 has exited; no owned process
requires attention. Static diff review covered the connector/navigation edits;
cumulative prior edits and unrelated untracked work remain intact.

**Exact continuation:** publish the exact r14 bytes under the latest direct
delivery instruction above; preserve the genuine post-Bog save and all evidence.
Collision ownership is migrated; interaction/enemy collections, construction
buffers and legacy helper scopes are not a completed explicit-context port.
Do not widen that shared migration on the assumption that compilation proves
cancel/activation isolation. The smallest affected runtime check is an existing
in-app-browser prepare/cancel/return sequence, checking that active and prepared
collision batches remain under their own roots and retain collision on return.
It has not been run and is not authorized by the current zero-allocation message.
No native-game or desktop-control fallback is permitted.

The rigid-pose owner remains unresolved despite valid bindings/skin and existing
idle restart. A later discriminating observation must inspect the live actor's
animation/evaluation and rendered skin together, not repeat ruled-out source
hypotheses or replace bodies speculatively. The remaining earned regional route
begins with normal Continue and Greyfen register fragments, then the campaign
through homecoming. Do not replay Bell/Bog, Anwen durability or settings without
an actual changed dependency. Strict startup, 1% low and private-memory failures
remain open. No paid/hardware/quality waiver or full-release readiness was inferred.
Earlier source-only continuations performed no commit, push or deployment.
The current publication receipt separately records the newly authorized delivery.

Strict startup, sustained/low FPS and owned-process memory remain red; no waiver
or measured improvement is claimed. Full regional/campaign, phone, listening,
appearance/feel and user acceptance remain open. Detailed evidence and historical
checkpoints follow; their older paused states, candidates and next actions do not
override this current capsule.

Approved scope: the personal-stakes opening, deeper consolidated journal stories,
reactive nonlethal civilians and scenery, original-score approval samples, improved
leisure/economy, connected existing spaces and an accurate atlas. Preserve earned
choices, all four endings, homecoming, recognizable cast and the strict complete
deployment budget. Extend existing owners rather than replace the game framework.

## Delivery 1: Bow and Conversation Camera

Implementation: present. Compilation and production packaging: complete.
Publication: through the existing CAST-010 delivery workflow; its receipt owns
the resulting commit/deployment identity.
User acceptance: pending; not inferred from a compiler or targeted fixture.

The focused native reproduction showed the retained bow becoming stretched brown
triangles while aiming/drawing. Inspection found centimetre-scaled Z-up FBX
vertices being bent as metre-scaled Y-up vertices: the old displacement exceeded
the source mesh dimensions several times over. Testing the untouched source mesh
isolated the deformation from Kael's skin. A compression-format hypothesis did
not fix it and was discarded; no engine workaround is retained.

Retained repairs:
- Measure/filter/bend bow geometry in the held-bow frame and convert back through
  the imported transform. Bound the bend by actual bow height, including tips.
- Relinquish equipment-reach rotation while the archery modifier owns the bow.
- Clamp both arm joints to the same reachable goal, keep the bow left of the
  first-person sightline, and connect the string to the solved hook fingers.
- Fit the existing arrow to 76 cm with its nock at the string. Use the same asset
  with its tip at the flight/contact origin; no luminous expanding rod.
- Move combat arrows at 48 m/s, sweep every travelled segment against scenery
  and current enemy capsules, and apply existing damage once at contact. Pause
  suspends travel; zone retirement owns cancellation. Preserve ammunition,
  source tags, full-draw bonuses, recovery and existing range width/balance.
- Hold one dialogue composition through ordinary pages/speaker changes; gentle
  entry/return, collision checks and reduced-motion behavior remain. Only explicit
  `authored_close` / `authored_two_shot` directions may request another angle.

Targeted evidence, D:/Temp/AshenOath:
- `bow-before-full.png`: distortion reproduced on the retained Kael assembly.
- `bow-original-full.png`: source-mesh isolation, distortion absent.
- `bow-aligned-*.png`: corrected equip/aim/partial/full/release/cancel and actual
  first-person camera captures using generated input events in a native fixture.
- Focused sequence: two releases, two arrows consumed; lowering Aim cancelled
  the partial draw without another release/ammunition cost.
- `arrow_contact_check.gd`: PASS, one unobstructed contact, one wall-blocked shot,
  exactly one damage application. This is not a full campaign or browser run.

Remaining acceptance: real mouse/touch/controller feel, moving-target combat,
dialogue pacing and actual-phone appearance. No numerical performance claim.

Candidate `cohesion-bow-camera-20261025`: **104,678,050 bytes**, 16 files,
**179,550 bytes below** the strict limit. The minimum base/production exports
reported no parser/compiler errors. All seven external packs and engine bytes
were reused only after decoded identity/ownership checks; source changes are
in the rebuilt root. No character, scenery, audio asset or quality preset was cut.

## Preserved Next Scope

Delivery 1 published as commit `7f84ec431f851da20c9eb6b4fab4200d7091262a`
to development and main. Vercel `dpl_Fgf8ZXXEZckvY9hh8N29Hk87tZaJ` is READY;
all 16 live artifact hashes and lengths matched the exact package. The local
identity receipt is `.release-gate/cohesion-bow-camera-20261025/live-identity.json`.

## Delivery 2: Published Greyfen Reference

Implemented and compiled; user acceptance remains pending:
- Optional 45-second in-engine Anwen/Tor/Maren opening, explicit New Game only.
  Existing cast/routine owner stages it; skip, Escape, pause/retirement cleanup,
  factual purpose reminder, no quest/reward completion and no Continue replay.
- Existing river surface/debris share a 0.62 m/s current and wave clock. Improve
  ripple contrast, replace rigid ripple boxes with planes, keep leaves at the
  actual wave height. Existing counts, routes and bridge collision remain.
- 28 journal-level stories group the existing 57 authoritative quest/chapter
  states. No state/reward migration or replay; unknown chapters stay concealed.
- Nearby registered civilians receive nonlethal sword/arrow reactions, pain,
  withdrawal and persistent personal boundaries. No civilian health, death,
  XP, crime authority or new ending gate. All six-world routine owners participate.
- One combat contact result drives material feedback. Scenery retains static
  batches and collision; pooled blood/chips are capped at three 12-particle bursts.
  Blood has a saved settings toggle; spirit contact does not bleed.
- Two brief layered foley assets use the already licensed/verified CC0 archive,
  not footstep aliases for flesh. Authored clips and five material cues are
  compiled into the existing opening audio catalog before gameplay.
- User approved the three original music sketches' direction on 2026-10-25.
  Opening exploration, threat and combat use those longer phrases. Other score
  states remain unchanged; this is not final-mix or runtime acceptance.
- Resource-prefetch neighbors now come from `WorldSectorManifest`, the same
  owner as traversal. This does NOT yet implement full adjacent-world residency.

Compilation-only checks completed for game, life and effect owners. No new
gameplay, browser run, benchmark or listening certification was performed for
Delivery 2. Candidate `greyfen-living-reference-20261025` rebuilt the opening,
audio and base packs and root production export. Remaining packs/engine were
reused at checked byte identity. Complete package: **104,672,024 bytes**, 16
files, **185,576 bytes below** the cap. Current publication uses WORLD-SAGA-101;
the existing delivery receipt records the actual commit/deployment outcome.

Published commit `2e7725c9c0e5579d36c801927175f257e2e0c9b9`, development and
main. Vercel `dpl_HJduyt5NsBFvRdbPWRnEH7R2CRKH` READY. All 16 live artifact
lengths/hashes match; receipt: `.release-gate/greyfen-living-reference-20261025/live-identity.json`.

## Delivery 3: Leisure and Useful Supply Exchanges

Implementation present; compilation/package/publication records follow below.
User gameplay acceptance remains pending.
- Chess uses pinned MIT `thearst3rd/stopwaitingforgodot-chess` rules, including
  castling, en passant, all four promotions, legal king safety and draw states.
  Authored timber/brass/silver board and geometric piece silhouettes, keyboard
  focus, 48-pixel cells, scrollable short-screen board, fixed Return/Resign.
- Actual Rook and Tor visit through their existing routines. Remove duplicate
  table bodies. Rook plays casually; Tor uses the retained search/evaluation
  with iterative deepening, 2-ms yield points, a 900-ms deadline and cancellation.
  No claimed Elo or measured performance gain.
- Three Marks and explicitly regional 6x6 Draughts remain. Draughts now preserves
  forced multi-captures, ends a turn on promotion and offers a quiet-move draw.
  Tor evaluates capture risk; Rook is less consistent. Games remain optional.
- Per-journey unfinished boards survive normal saves; chess restores validated
  legal move history, including repetition. Returning never auto-opens a game or
  reissues a result. First chess wins grant one prize per actual opponent only;
  old Rook/Tor hints and rewards retain their original owners.
- Existing shops buy a whitelist of surplus consumables. Practical reserves,
  fixed below-purchase buyback prices, fresh authoritative quotes and an atomic
  transaction exclude quest items, keepsakes, ingredients and fitted upgrades.
  Existing coin, stock, free emergency supplies and settings remain.
- Existing shop presentation adds five-item purchases when affordable/carryable,
  and explicit sell-one controls; all successful exchanges use the current save
  and inventory presentation owner.

Manual acceptance: visit both tables with the real opponent; play/resign/restart
each game, promote to each piece, save/Continue unfinished play, close during
opponent thinking, check short-screen/touch focus, once-only prizes, and buy/sell
surplus without losing reserves, evidence or coin. No agent runtime run authorized.

Candidate `greyfen-leisure-economy-20261025`: minimum base/production exports
compiled without parser/compiler errors. **104,712,154 bytes**, 16 files;
**145,446 bytes below** the cap. External packs and engine bytes are unchanged
and reused at checked identity. Publication uses existing WORLD-SAGA-101.

Published commit `69d692d98114e915542bb14c360826959412a2d2`, development and
main; Vercel `dpl_BX2RDUUsMCYiKVesUwMRmcoyiKEk` READY. All 16 live files match
their expected hashes/sizes. Identity receipt is under that candidate directory.

## Delivery 4: Accurate Atlas and Approval Correction

Implementation present; compilation/package/publication tracked separately.
- The existing journal includes a selectable, keyboard/touch-readable Road Atlas
  for all retained places. The manifest owns its graph, district/phase labels and
  directed shortcuts. The chart is explicitly a route diagram, not geographic
  scale or a claim of physical residency. Undiscovered encounters/secrets are not
  revealed. A current-location marker and visited state use existing journey data.
- North Wychwood automatic boundary travel now respects the same earned
  `name_the_dead` opening as its authored gate. The manifest previously bypassed
  that condition simply because an edge existed. Completed legacy quests qualify.
- Existing regional scenes, cast profiles, 57 chapter IDs, personal relationships,
  nonmodal exchanges and homecoming remain under their existing owners; the
  journal grouping and intro do not duplicate those authored libraries.
- Approval correction: Deliveries 2/3 mistakenly put the three direction-approved
  sketches into production. Direction approval was not final replacement approval.
  Restore ONLY those three original prepared music streams from `7f84ec4`, keep
  the new material-contact cues, and prevent the asset compiler from reapplying
  sketches. Sketches remain development material awaiting final listening approval.

No agent runtime test is authorized for this delivery. User checks: Road Atlas
selection/scroll/focus on short screens, directed return routes, Wychwood's earned
north opening, unchanged save destinations, retained score and contact sounds.

Candidate `road-atlas-score-preserved-20261025`: minimum opening/audio/base and
production exports compiled without parser/compiler errors. Complete deployment
**104,798,894 bytes**, 16 files; **58,706 bytes below** the strict cap. Retained
engine/other packs keep checked identity. The original three music resources
are byte-for-byte the pre-sketch streams; no new final-mix approval is implied.

Published as `ef924755bbae71749db4dfe58a2f7c80f1c80917` to development/main;
Vercel `dpl_EbmUfDJgaFqqiBkVd6LqpxfwYCLJ` READY.

## Delivery 5: Display-Space Touch Sizing

Static review identified a real units mismatch in the new leisure/atlas surfaces:
48 canvas pixels are not necessarily 48 displayed CSS pixels. Register the
existing minigame service with the current display-metrics bridge; use the
existing layout policy for safe areas, displayed minimum hit sizes, font sizes,
resizing and short-screen behavior. Keep the board scrollable instead of shrinking
chess cells below the touch minimum. Promotion choices use a two-column grid.
Atlas chart positions and labels use the same display conversion; its detail
has a bounded scrollable area and keyboard focus returns to the visible map.
This source correction has no new gameplay/testing authorization or performance
claim. Minimum compilation/package and publication are recorded independently.

Candidate `leisure-atlas-responsive-20261025`: base and production exports
compiled without parser/compiler errors. Complete package **104,801,746 bytes**,
**55,854 bytes below** the cap. External pack and engine bytes are unchanged
from the score-preserved candidate and reused at checked identity. Publication
receipt under WORLD-SAGA-000 owns the commit/deployment result. Runtime user
acceptance, mobile-device observations and numerical performance remain unverified.

## Delivery 6: Owned Neighbor Construction

Implementation present; compilation/package/publication are recorded separately.
This is a prerequisite for physical joins, not a completed stitched world.
- Extend the existing ZoneBuildContext with one owned root, spatial service,
  enemy/interaction sets, batch buffers and scene RNG. Legacy construction helpers
  receive those fields only inside a non-yielding scope; restore the active world
  before returning to gameplay or the next construction step.
- Prepare only the Greyfen/Wychwood neighbor, after complete opening readiness,
  while idle near its approach. Pause staging during movement, bow aim, combat,
  dialogue, menus and travel. Reuse valid cached scenes; never construct a duplicate
  active population or change current camera peers, companion state or rewards.
- Reuse the existing Greyfen stage list and divide the retained Wychwood builder
  along its authored construction phases. Include every existing layer, body,
  interaction, material, collision and navigation owner before publication.
- Keep preparation in an isolated, non-rendering World3D. Publication switches
  world ownership without removing/re-adding the hierarchy: tree-exit callbacks
  would otherwise destroy its navigation map and controller subscriptions. Its
  retained viewport does not render; a camera mirror supports actor visibility
  queries. Retirement frees this wrapper with its root.
- Suspend explicit ALWAYS/PAUSABLE descendants as well as the cached parent;
  a disabled parent alone does not suspend these modes. Restore exact modes on
  activation, leaving authored-disabled future waves disabled.
- Invalidate obsolete quality/story/quest contexts. Commit queued construction
  flags only on real activation. Reaching the exit finishes the same context with
  cancellable progress; failure/cancel retains the current world and journey.

No agent gameplay, browser run, screenshot, benchmark or profiling is authorized.
No numerical loading/FPS/memory improvement or physical continuity is certified.
Manual pair checks: cross north and return with/without an idle pause; cancel and
retry cold travel; change quality/state mid-preparation; Continue an unfinished
Wychwood wave; check complete actors, interactions, navigation, scenery, rewards,
camera and audio on arrival. Measure frame pacing and memory separately.

Candidate `neighbor-ownership-20261025`: opening, adjacent, base and production
exports compiled without parser/compiler errors. The already-completed opening
export was reused when the packaging dependency check identified the changed
Wychwood builder's adjacent-pack ownership. All other packs and engine bytes
retain checked identity. Complete deployment: **104,824,661 bytes**, 16 files,
**32,939 bytes below** the cap. The WORLD-SAGA-000 publication receipt records
the commit/deployment outcome. User runtime acceptance remains pending.

## Delivery 7: Connected Regional Passages and Castle Returns

Implementation: present. Compilation and packaging: complete. Publication outcome
is recorded by the WORLD-SAGA-000 receipt. User runtime and visual acceptance
remain pending.

- The manifest owns fourteen two-way passage pairs: the main regional spine,
  Castle rooms, Greyfen's forest/military spurs, Greyfen/Hartlands, and Hart/Ruins.
  Each pair has explicit entrance frames, supporting ground, bank/wall collision,
  a covered bend and a readiness gate. These are connected, compressed authored
  spaces with local frames, not a newly georeferenced open-world continent.
- Preserve Kael's heading, movement and camera frame through coordinate rebasing;
  keep support checks before control and retain normal local-coordinate saves.
  A saved passage position remains a passage position on Continue. Overhead
  architecture is not walkable support. Warm readiness reuses the complete scene;
  cold work shows honest cancellable progress, never an unchanging fake frame.
- Only the adjoining passage is visible/simulated in an inactive region, behind
  its occluding bend. The complete actor/scenery hierarchy remains resident and
  restores its exact visibility and process modes before control. Passage physics
  stays enabled independently, supporting feet and camera on both halves. Do not
  confuse this portal visibility ownership with removing population or content.
- Generalize owned construction to the retained core/campaign builders and civic
  phase. Keep conditional encounter-pack requests identical to ordinary travel.
  Commit queued construction flags and campaign arrival objectives only on actual
  activation. Inactive enemies ignore current-region sound cues. Caching restores
  the full transform, not merely position; camera interpolation no longer resets
  during every support frame of a connected crossing.
- Share immutable passage meshes and collision resources, retaining existing
  surface textures. Keep fitted Castle door masonry; open the retained timber
  leaf independently. Clear only the required Greyfen southern aperture, relocate
  obstructing trees rather than delete them, and move the retained distant keep
  out of the actual Castle entrance corridor. No NPC, quest or equipment asset
  has been removed, and no saved visual preference has been lowered.
- Return from the Undercroft through Record Hall, Court and Approach. Enter the
  Assembly explicitly at Greyfen's common table. Leaving the Assembly returns
  to Greyfen; the earned southern road reaches the Hart. Legacy Assembly saves
  still load that civic scene. All four covenant resolutions and full homecoming
  retain their existing owners and rewards. The old early-Ruins return journey
  remains explicit, with its marker separated from the Hart path.
- Update route signs, availability, objective guidance and the existing atlas.
  Closed Hart/Ruins and Castle passages retain their actual earned requirements.
  Ordinary props, chapter IDs, character identities, audio score, purchases,
  minigame histories and once-only XP/reward ledgers are unchanged.

The temporary independent idle-preview idea was not retained: portal visibility
is sufficient, without copying animation libraries or advancing inactive actors.
The existing facial-sample/final-music approval boundaries remain intact; approval
of musical direction does not authorize replacing the production score.

Candidate `connected-campaign-20261025`: opening, adjacent, campaign, base and
production exports compiled without parser/compiler errors. Completed external
packs were retained while the final root export incorporated the exact bend-floor
recovery boundary and cancellable destination-download handoff. Engine and
unaffected pack bytes retain their existing identity. Static source diff review
completed; the package manifest matches all 16 packaged artifacts. Complete
deployment: **104,849,183 bytes**, **8,417 bytes below** the cap. The generated
publication receipt and `.release-gate/connected-campaign-20261025/live-identity.json`
record publication and live byte identity separately from user acceptance.

### Consolidated User Acceptance

1. Cold/warm menu, explicit New Game, selected Continue, Retry and quality change:
   no automatic entry, missing Greyfen, changed save or duplicate player.
2. Bow equip/aim/draw/release/cancel, first person, arrow impacts, ammunition;
   dialogue entry/pages/return without involuntary cuts.
3. Opening skip/pause/resume, river current, people/journal stories, civilian
   weapon reactions and blood/material feedback with the blood setting off/on.
4. Rook/Tor table visits, all three games, saved unfinished play and once-only
   prizes; purchases/surplus sales without losing reserves or evidence.
5. Every passage in both directions: warm walk, cold progress, cancel/retry,
   repeated reversal, first-person view, held movement, pause and focus recovery.
   Check trees, feet, floor joins, camera, fitted doors and complete arrivals.
6. Save/Continue in a bend, unfinished Wychwood wave, changed regional outcome,
   and a quality change before a return. No duplicate actors, awards or choices.
7. Castle return, Greyfen Assembly, all four endings and actual homecoming;
   verify the Hart's appearance and that optional work remains optional.
8. Actual phone input/layout, audible mix and reference-PC timing/FPS/frame pacing/
   owned-process memory. Compilation is not evidence that these requirements pass.

No agent gameplay, browser QA, screenshots or benchmarks were run for this
delivery. No seconds-saved, numerical performance compliance or final listening
approval is claimed. All authorized source work in this cohesive-game scope is
implemented; user acceptance and the explicit art/music review gates remain open.

## Delivery 8: Greyfen Exit Repair

The user reported blocked exits on `connected-campaign-20261025`. Two authorized
test allocations were used; no additional gameplay run is claimed.

- Test 1, production in-app Chromium: real New Game and keyboard travel reached
  the north passage, then displayed the destination-preparation failure. Repeated
  missing `cast_viewer` metadata errors obscured earlier console messages.
- The Windows Chrome control bridge subsequently stopped Computer Use because
  it could not confidently determine the current browser URL. No further UI
  input was sent. This is not a successful Chrome verification.
- Test 2, focused native headless collision/build check in an isolated D: profile:
  Greyfen/Wychwood, Greyfen/Deep Wood and Greyfen/Castle Approach all activated
  in both directions with control restored after the fallback repair. The run
  was **FAIL**, not accepted: one Castle-return capsule sweep was blocked and
  preparation/lifetime errors remained. Raw evidence is preserved at
  `D:\Temp\AshenOath\route-repair-native-20261025\stdout.log` and `stderr.log`.
  Fixture positioning and collision sweeps are not ordinary-input browser proof.

The native trace identified the primary implementation error: the conditional
untyped layer array failed the loader's `Array[String]` argument at construction
step zero. Later steps could run despite the missing first stage, and full-build
destinations then failed their ground/bounds/return-gate contract. Use an explicit
typed layer list. Keep normal, fully validated destination construction available
when opportunistic preparation fails; an optimization cannot trap the player.

Post-run source corrections also open both readiness leaves after a cold
fallback, guard freed preview-camera references, and check optional tween/viewer
metadata before reading it. Cold travel begins before contact with the leaf.
Recognize the retained source half during early handoff and do not retire its
supporting floor while Kael is still on it; the ordinary world-recovery guard
must not relocate a player standing on that real passage.

These final corrections receive static review and minimum packaging only. Both
test allocations are consumed. Browser input, final collision clearance, visual
continuity, phone behavior and performance remain **UNVERIFIED** after those
corrections. Do not relabel the failed native run as a pass. Preserve all content,
quality preferences, saves, character identities and existing approval boundaries.

User checks: leave Greyfen north, west and east; walk back through each passage;
check cold/warm travel, cancellation/retry and pause; stop at the common boundary
without being relocated or having the floor retired; Save/Continue near each bend.
Publication and exact-byte identity are recorded separately in the existing
WORLD-SAGA-000 receipt and `.release-gate/route-repair-20261025/live-identity.json`.

Final candidate `route-repair-20261025` compiled and packaged after those source
corrections: **104,849,885 bytes**, **7,715 bytes below** the cap. External packs
and engine bytes were reused unchanged. The final root/base export is aligned
with the repaired scripts; successful compilation does not supersede the failed
runtime record or establish browser/gameplay acceptance.

## Original Handoff: Cohesive-Game Foundation, 2026-10-25

**Historical pause at the user's request for a model handoff; subsequently resumed.**
The current capsule above supersedes this original checkpoint. Deliveries are historical records, including
their old size limits, test allocations and completion statements. Do not
reinterpret those statements as completion of the newer approved plan,
"From Accumulated Features to a Cohesive Game."

### Preserved Baseline and Worktree

- Repository: `D:/Projects/AshenOath`; branch: `codex/masterpiece-rebuild`.
- Starting HEAD: `0dcb4cd08e8d978692bd92253e9ea7ce72f28003`.
- Published baseline: `vercel-headroom-20261025`, 104,901,758 bytes, 17 files;
  Vercel deployment `dpl_GxuQavNv2KkXvKmQ4NBZknkf8Kf4`.
- This turn's source changes remain **uncommitted and unpublished**. No export
  containing these changes exists. No ticket has been promoted to accepted.
- Preserve unrelated untracked `release_reports/opening_presence_20261003/`
  inside the Godot project and `outputs/AshenOath_Web_startup_fcf094c/`.
- No owned game, browser, benchmark, build or command session remains running.
  The last operation was a source read; no implementation edit was in flight.
- Current package policy is strictly below 268,435,456 bytes, warning at
  209,715,200 bytes, with individual Git files below 104,857,600 bytes.

### Implemented in the Foundation, Not Overall Acceptance

1. Quest completion retains actual completed-objective history separately from
   quest completion. Skipped optional objectives no longer become invented
   facts. Valid early evidence counts on activation; legacy optional history
   remains unknown without trustworthy evidence. Save sanitization includes
   the additive objective-history field.
2. Story changes expose affected keys. Prepared-world signatures track scoped
   story/quest reads; direct dictionary access conservatively depends on the
   whole bucket. Removed-interaction dependencies are zone-scoped.
3. Neighbor preparation can advance during ordinary movement. Construction
   steps return explicit success/failure, with dependency-specific cancellation.
   Campaign wilderness, Bandit Road, Castle and finale builders now expose
   ordered resumable stages while retaining their content and construction order.
4. Publishing a prepared viewport retains its old World3D through the ownership
   switch, fixing the observed rendering-world lifetime error. No additional
   RenderingServer force-sync workaround is retained.
5. Route search checks availability beyond the first leg. Waymark geometry is
   no longer rebuilt for every unrelated story notification. Ground-level Use
   candidates must pass a wall-aware visibility ray.
6. The early menu retains stable dialogue/inventory roots but defers their full
   gameplay UI construction to pre-control service preparation. Repeated
   preparation is idempotent.
7. Browser save confirmation is implemented but **not yet verified**: final
   filenames and expected hashes are queued after atomic writes; the shell reads
   the existing IDBFS store and confirms exact persisted bytes. Generation guards
   reject obsolete callbacks. States are pending, durable or failed, with a
   bounded deadline and actionable failure text. This does not yet complete
   settings-only confirmation or persistent status presentation in menus.

### Modified Files

Paths below are relative to `outputs/AshenOathTheRoadBetweenCrowns/`:

- `scripts/game.gd`, `scripts/story_state.gd`, `scripts/quest_manager.gd`,
  `scripts/save_manager.gd`.
- `scripts/seamless_world_service.gd`, `scripts/zone_build_context.gd`.
- `scripts/zones/campaign_section.gd`, `campaign_wilderness_section.gd`,
  `bandit_road_section.gd`, `castle_vargan_section.gd`,
  `campaign_finale_section.gd` (all under the same zones directory).
- `scripts/hud.gd`, `scripts/runtime_service_registry.gd`,
  `scripts/interaction_focus_service.gd`, `scripts/journey_flow_director.gd`.
- `web_boot_shell.html`.
- `tools/verify_quest_completion_checkpoint.gd`,
  `verify_menu_status_stability.gd`, `verify_interaction_visibility.gd`,
  `verify_world_snapshot_isolation.gd` (all under tools).
- This checkpoint is appended to the existing plan record; no new framework or
  ticket registry was created.

### Checks Actually Run

Raw evidence is under `D:/Temp/AshenOath/`.

- Quest-history targeted fixture: clean PASS, including optional omissions,
  early evidence, unknown IDs and legacy/save restoration. Latest log:
  `cohesive-quest-history-r2.log`.
- Menu fixture: initial run exposed a null-label error and was not accepted;
  corrected source then clean PASS in `cohesive-menu-r2.log`.
- Interaction fixture: clean PASS in `cohesive-interaction-r2.log`, covering
  wall-obstructed versus ground-supported clues. Its old vendor fixture was
  outside the real reach limit; repositioned the fixture, not production reach.
- Snapshot/dependency fixture assertions passed, but shutdown reported leaked
  ObjectDB instances and one resource still in use. Not a clean runtime pass.
- Check-only compilation was run for main/campaign/save paths. A dynamically
  loaded StoryState boolean-inference parser error escaped the first main-only
  check, was found by native execution and corrected with an explicit type.
- Connected Greyfen native fixture r1 stopped on that parser error. Run r2
  passed all six crossings but exposed a rendering-world lifetime error.
  Run r3 (`cohesive-exits-r3.log`) passed Greyfen/Wychwood, Greyfen/Deep Wood
  and Greyfen/Castle Approach in both directions without that rendering error.
  An ObjectDB shutdown warning remains. These are fixture positioning and
  capsule-sweep checks, **not ordinary-input browser proof**. Other campaign
  builders have not yet received equivalent construction checks after the split.
- One graphical native Greyfen baseline completed, on the actual Godot process
  (PID 16704), Intel HD 620/ANGLE, 1280x720 Balanced. Report:
  `cohesive-perf.json`; output: `cohesive-perf.stdout.log` and
  `cohesive-perf.stderr.log`; process sampling: `cohesive-perf-process.json`.
  Average **33.07198 FPS**, 1% low **20.98724 FPS**; sampled peak private memory
  **660,328,448 bytes (629.74 MiB)**. Menu preparation **31,700 ms**; usable menu
  approximately **10,175 ms**, prepared handoff approximately **1,991 ms**.
  Strict low-FPS, memory and startup requirements remain red. This stationary
  native diagnostic is not browser navigation or campaign acceptance.
- The existing performance verifier incorrectly reports empty post-control
  hydration samples as 0 FPS when preparation finished before control. That is
  an instrumentation defect, not measured 0 FPS; real low-FPS and memory misses
  remain. Its playable wait also needs to distinguish intro from actual control.
- No browser test, final package, new performance improvement claim, user art
  acceptance, phone acceptance or listening approval occurred this turn.

### Exact Next Action and Order

1. **Finish the current save-durability integration.** The last source read was
   `scripts/hud.gd`, `_save_status_text()` around line 4416. Inspect its existing
   `_save_service()` / `_on_save_operation_finished()` around lines 4708-4740
   and the settings write owner. Connect `durability_changed` to the existing
   menu/save presentation so pending cannot be mistaken for durable success;
   confirm settings-only writes through the same owner without a new storage
   authority. Avoid a toast for every routine autosave. Preserve exact selected
   journey, backups and generation guards. The shell confirmation bridge and
   SaveManager callback are written but still require focused JS/Godot checks.
2. Statically review the cumulative diff and run directly affected existing
   checks. Exercise all newly split campaign builders and cancellation without
   repeating unaffected quest or interaction evidence. Classify shutdown leaks
   rather than silently calling those logs clean.
3. Correct the existing performance verifier's empty-hydration/control-boundary
   reporting before using it for acceptance. Preserve thresholds and slow frames;
   do not erase the baseline failures. Investigate only evidence-backed owners.
4. Continue startup/resource ownership work. Balanced initial dependencies still
   total 48,103,738 compressed bytes: transfer alone is about 19.2 seconds at
   20 Mbps, before CPU preparation. Prepared actor role loading already avoids
   unnecessary raw-source requests. Do not repeat that previous optimization or
   remove fallback material/character resources. Read-only opening-pack analysis
   found large character atlas/normal and prepared-scene resources; no lossless
   deduplication opportunity has yet been proved or implemented. Inspect existing
   `tools/build_prepared_actors.gd` only if proving identical immutable resources
   can remove actual duplication. Shared animation externalization already exists.
5. Produce a source-aligned foundation candidate when its affected native
   correctness checks are green; use existing browser tooling for real-input
   menu, travel and exact save/reload/Continue durability. Old Web bytes cannot
   validate the new persistence bridge. No full campaign replay for a local fix.
6. Continue the approved opening, regional and release milestones, reusing
   unchanged implementations/evidence. Foundation work is not completion of
   the entire plan. Update existing FINISH and related owner records as results
   arrive; do not mark missing evidence accepted or invent new feature work.

### Remaining Risks and Constraints

- `ZoneBuildContext` still temporarily borrows main-game fields in a synchronous
  scope. The full explicit-context ownership repair is incomplete. Semantic
  construction stages are resumable, but an individual stage is not yet proven
  to fit a frame budget. Do not claim seamless frame pacing from this change.
- Save bridge timing, IndexedDB hashes, retry and stale-generation behavior are
  unverified; settings-only changes and menu acknowledgement remain unfinished.
- Performance attribution is unresolved. Current measured failures cannot be
  relabeled as disclosed-only limitations under this newer strict contract.
- Broader facial-rig rollout and final replacement music remain behind user
  approval. Direction approval is not final listening or appearance approval.
- Keep all work/scratch on D:, existing identities, 57 quests, population,
  content, saves and quality. One graphical workload at a time. After two failed
  interventions in one mechanism family, reassess attribution.
- Current plan authorizes targeted verification; older exhausted test allocations
  in historical sections do not revoke it. Actual-phone and subjective acceptance
  remain the user's responsibility. Do not claim either from desktop checks.
- Use the existing Git preview -> staged production -> explicit promotion flow
  at coherent verified milestone boundaries. No force push, rollback/reset of
  cumulative work, CLI upload, paid service or deployment solely for this handoff.

Continuation tooling: Godot 4.6.3 is under
`D:/Temp/AshenOath/godot-4.6.3/`. Native checks use isolated APPDATA/TEMP/TMP
profiles under `D:/Temp/AshenOath/`; benchmark the actual GUI executable/process,
not the console launcher. All owned sessions were complete before this checkpoint.

## Resumed Foundation Execution - 2026-10-25

The user explicitly resumed the preserved checkpoint. The paused handoff above
is historical; cumulative implementation and evidence remain preserved.

- Settings-only writes now request confirmation through the existing SaveManager.
  A separate failed write cannot be cleared by an unrelated successful write.
  Relevant menu/save/settings screens show a persistent pending/durable/failed
  status without moving focus or generating routine autosave success pop-ups.
- Five focused JavaScript cases pass: exact save plus pointer hashes, stale
  content rejection, obsolete generation suppression, blocked storage and missing
  storage. This is bridge logic evidence, not a real browser durability pass.
- The affected menu and settings roundtrip checks pass cleanly:
  `D:/Temp/AshenOath/cohesive-durability-menu.log` and
  `cohesive-durability-settings.log`. Runtime registry compilation also passed.
- All eleven newly staged campaign destinations passed construction and complete
  cancellation; partial Old Mill cancellation also passed. Each step restored
  active-world ownership and preparation left durable story unchanged. Evidence:
  `D:/Temp/AshenOath/cohesive-campaign-construction.log`. This is not route,
  combat, story, ordinary-input or visual acceptance.
- Snapshot/dependency assertions now pass with clean shutdown in
  `cohesive-snapshot-clean.log`. The earlier fixture instantiated a game and then
  replaced its script, abandoning constructor-created nodes. It now creates the
  intended test subclass directly and parents its owned residency service.
- The existing performance verifier separates world handoff from actual control
  after the unskipped introduction, measures first playable frames, reports empty
  completed-before-control hydration as not applicable, and no longer claims
  total performance certification from a diagnostic zone sample. Thresholds and
  slow frames remain unchanged. Check-only compilation passes.
- The existing startup driver now waits for two fresh controlled observations;
  an optional introduction is skipped only through its focused real Enter action.
  It never rescues a failed New Game mouse click with keyboard activation. Eleven
  combined startup/durability JS tests pass after repairing stale fixture globals;
  their first run had one fixture ReferenceError, not a game failure.
- One bounded run of the existing native owner profiler completed cleanly, after
  the introduction and actual control. Main-game controller work averaged about
  1.58 ms/frame (max 6.47 ms). Reported render CPU averaged 30.67 ms and peaked at
  645.72 ms; GPU timing was unavailable (zero is not free GPU work). The diagnostic
  contained 167 frames over eight seconds, average frame 47.93 ms, worst 669.78 ms;
  peak sampled owned-process private memory was 622.14 MiB. This excludes neither
  the hitch nor the failing memory requirement, and does not prove driver versus
  renderer submission attribution. Files: `cohesive-owner-profile.json`,
  `.stdout.log`, `.stderr.log`, `-process.json` under D:/Temp/AshenOath.
- Read-only PCK inspection found only 202,017 bytes of exact whole-file duplication
  between decoded opening/base packs (UID cache). No character-mesh deduplication
  saving has been proved; do not remove recovery assets or promise an initial
  download reduction from this observation.

Candidate build in progress: `.release-gate/cohesive-foundation-20261025`, using
the existing production packaging script with `-SkipWebCopy`. No new artifact is
published or accepted. Next: complete packaging, then Chrome on these exact bytes
for ordinary New Game, opening travel and exact earned Save/reload/Continue plus
settings persistence. Harness-only corrections reuse those bytes. Retained
strict startup/FPS/memory failures remain open; no numerical waiver was granted.

### Current Candidate and Browser Continuation

Current candidate: **cohesive-foundation-r3-20261025**, under
`D:/Projects/AshenOath/.release-gate/cohesive-foundation-r3-20261025/export`.
Artifact total excluding its self-describing release manifest: **104,911,272
bytes**. Complete 17-file package/hash/decoded-pack checks pass in
`D:/Temp/AshenOath/cohesive-foundation-r3-package.json` (use that report for the
complete directory size). Root transport SHA-256:
`d30638ccfd900469082a71214704ba937730fa8c8cceed93ee2bc7a0392cc53d`.
No web synchronization, commit, push, preview promotion or production deployment.

The initial full build produced all eight packs but its final Web export failed
because the isolated D: APPDATA profile lacked the pinned 4.6.3 Web templates.
Copied only the existing global Web templates/version into that D: profile,
then completed the required export; no repeated asset builds. Later r2/r3
packages rebuild base/root only and retain the seven unchanged external packs.
The former Web verifier wrongly rejected content-addressed engine paths; it now
checks the existing engine layout, directory identity, decoded JS/WASM hashes,
fileSizes and all original pack/ownership requirements. Ten focused package
checks pass, including missing/corrupt packs, path escape and dependency cycles.

Additional retained foundation repairs:
- Actual first-control reporting now occurs only after the optional introduction,
  transition/input handoff and player lock release. World-ready remains separate.
  The focused blocked-intro/control assertions pass in `cohesive-first-control.log`.
- Settings writes and the Continue pointer check write status/readback before
  acknowledgement or replacing the previous pointer. Settings checks pass in
  `cohesive-settings-write-confirm.log`.
- Retained skin branches previously left their retiring root before its normal
  suspension/collision pass. The focused reproduction failed for explicit ALWAYS
  processing and enabled collision ownership. These retained render-resource
  anchors now quiesce animation/audio, disable collision and suspend explicit
  descendant modes before detachment. The focused contract passes cleanly:
  `cohesive-retired-anchor-before.log` / `cohesive-retired-anchor-after.log`.
  No measured FPS or memory gain is claimed.
- Six Greyfen crossings still pass the native structural regression in
  `cohesive-connector-route-r4.log`; an ObjectDB shutdown warning remains. The
  outbound read-only route follows the real dogleg, not the old gate marker.
  Read-only routing also now includes the inbound passage before core navigation,
  including the actually resident source half. Physics/clearance checks remain;
  no gameplay mutation, teleport or availability bypass is added.

Chrome r1 (`cohesive-foundation-chrome-r1.json`) observed real mouse New Game,
complete textured Kael and normal control, then failed **HARNESS**: its speaker
route stopped at outer conversation range while the nearer coat activity held
focus. One ordinary closer approach fixed that owner; game priorities unchanged.
Chrome r2 restored the genuine arrival save through normal Continue and completed
Anwen's actual briefing, then failed **HARNESS**: the read-only route/driver used
the obsolete straight gate marker instead of the manifest's physical connector.
Those route assumptions are corrected. Neither failed run reached final
Save/settings/reload checks; do not call that coverage passed.

The r1 cold WebGL trace records **26,641.7 ms in getProgramParameter** plus
**2,129.1 ms in getShaderParameter**, versus 87.9 ms texture uploads and 32.9 ms
bufferData. This supports driver/compiler waits as a major cold first-view cost,
not distributed publication alone. It does not establish a safe shader-merging
implementation or explain every sustained low. Profile files are the r1
`_chrome.cpuprofile` and `.webgl.json` under D:/Temp/AshenOath. Instrumented r1
observed usable menu 12,089 ms and control 47,446 ms on localhost; these are not
unprofiled or 20-Mbps-network acceptance measurements and remain below target.

**Historical in-flight operation (now completed):** Chrome r3 on r3 candidate bytes, normal
Continue from the same earned Greyfen arrival profile and localhost origin, then
Wychwood/return, real save/settings and reload/Continue. Owned command session
35833. Report: `D:/Temp/AshenOath/cohesive-foundation-chrome-r3.json`.
Profile: `D:/Temp/AshenOath/cohesive-foundation-chrome-profile`; origin port 57833.
Preserve that profile and earned saves on failure. No second graphical workload.
Harness-only corrections reuse r3; runtime changes invalidate affected evidence.
After it completes, review the actual result, not this in-progress note. Strict
performance, full-campaign/regional and user appearance/phone/listening acceptance
remain open. No FINISH acceptance count changes are inferred.

### Continuation - Early Continue and Independent Durability

Chrome r3 completed with no captured runtime/network errors. The real dogleg
crossing reached Wychwood; the inbound passage route reached all three evidence
interactions. One Ghoulkin was defeated; the combat driver then failed to close
on the second. The earned one-kill unfinished encounter remains in the same
isolated profile. This is partial travel/evidence/combat proof, not opening or
encounter acceptance. Report: `cohesive-foundation-chrome-r3.json`.

The existing browser driver now has a targeted `--browser-smoke
--resume-durability` entry to exercise actual settings, Quick Save, IndexedDB
confirmation and normal reload/Continue without requiring campaign completion.
No teleport, generated progression or replacement save is used. Two attempts
on unchanged r3 bytes stopped before this check: both keyboard and real mouse
Continue left the main menu visible. Reports: `cohesive-foundation-durability-r1.json`
and `-r2.json`. Treat this as a launch failure with owner unresolved, not a proven
corrupt save or a numerical waiver. No repeated browser route until attribution.

The native menu callback check passes (`cohesive-continue-callback.log`). Using
the genuine persisted files from the earlier r3 browser report, native real-mouse
Continue also passes: Wychwood, exact story/inventory and saved location restored;
8,558 ms click-to-control, not a startup-target pass. Evidence:
`cohesive-earned-continue-native-r3.log`. Its first fixture invocation used a
report without persisted files and was safely interrupted after a Nil error;
the second incorrectly routed preferences/Continue metadata through game-save
schema validation. Those are harness failures, not additional game failures.
The fixture now checks its report and copies the actual recorded JSON without
inventing progression. No native or browser process from those runs remains.

Source-confirmed repair: save error presentation was connected only during
gameplay configuration, leaving early menu load failures without feedback.
The connection now belongs to menu configuration exactly once. Existing journey
diagnostics record requested slot/source, prepared destination or rejection
reason, never the save payload or identity token. Runtime changes require a
replacement base/root; seven unchanged external packs retain verified identity.

**Current operation:** minimum base/root packaging of
`cohesive-foundation-r4-20261025`, command session 82031. No web synchronization or
publication. Next: complete package integrity, then one targeted Chrome Continue
on r4 to attribute the actual load boundary from the existing diagnostics and
finish the independent durability check if executable. Do not mark it passed
from the native result. Preserve strict performance and all outstanding regional,
campaign, phone, subjective art/listening and user acceptance requirements.

#### Confirmed Continue Cause and Corrected Candidate

The r4/r5 diagnostics established that input selects and prepares the correct
save, then the Web-only destination request cancels before downloads begin.
Cause is **GAME**: `journey_load_runtime.gd` passed the untyped literal `[]`
through an untyped host into `request_zone_packs(..., Array[String], ...)`.
The native Continue path does not execute that Web branch; the earlier direct
typed scheduler fixture inferred the correct array and missed the failure.

The same dynamic call reproduces the exact argument-type error in
`cohesive-dynamic-destination-before.log`. An explicitly typed local array repairs
that call. The focused `--destination-queue-only` regression passes cleanly in
`cohesive-dynamic-destination-after.log`. All call sites of these pack APIs were
checked for the same literal-array boundary; no other matching case was found.
The general scheduler fixture also exposed seven older download-versus-mount
and failed-dependency assertions. Those are not declared passed by the focused
check; active dependent-transfer failure handling still needs reconciliation.

Current candidate is **cohesive-foundation-r6-20261025**. Complete 17-file package:
**104,919,482 bytes**, including its release manifest; artifact-only total:
104,911,764. Root transport SHA-256:
`14b4f3fe2978424818f82c06e7c3a875647c03713cd4562023be1dfa09ae5b31`.
Package, decoded hashes and unchanged external-pack ownership pass in
`cohesive-foundation-r6-package.json`. No web synchronization or publication.

**In flight:** Chrome targeted durability on r6, command session **22535**,
report `D:/Temp/AshenOath/cohesive-foundation-durability-r5.json`. Normal mouse
Continue has now reached Wychwood with the genuine one-kill save; the run is
exercising settings before Quick Save/reload/Continue and the physical return.
Do not infer final persistence acceptance from this in-progress observation.
Keep the same earned profile and port 57833. Finish this result before another
graphical workload. Driver-only corrections retain r6 bytes; actual source
repairs require replacing only affected base/root and preserving valid evidence.
Formal acceptance counts and strict performance failures remain unchanged.

#### Current Continuation - r7 and Earned Encounter Selection

Current candidate: **cohesive-foundation-r7-20261025**, complete 17-file package
**104,919,368 bytes**, including its release manifest. Root transport SHA-256:
`98c77e2bb3ed7960f6c21193733863706ee4a2a9735222da8cdddd0146201661`.
Minimum compilation, decoded hashes and complete pack ownership pass in
`D:/Temp/AshenOath/cohesive-foundation-r7-package.json`. Seven external packs
retain checked identity. No `web/` synchronization, commit or publication.

The completed r6 durability run (`cohesive-foundation-durability-r5.json`) proves
normal real-mouse Continue, settings/remapping, pause and resize, actual Quick
Save plus IndexedDB contents, browser reload and exact earned Quick Save restore,
including the unfinished Wychwood wave. It restored original preferences and
crossed back to Greyfen through the actual route. No captured fatal runtime or
network error. Overall **FAIL / PERFORMANCE LIMITATION** remains: sampled browser
memory 569.8 MiB exceeds 450 MiB; navigation-to-control 30,661 ms and
click-to-control 23,654 ms miss startup goals. The 61,929-ms return-route duration
includes ordinary walking/driver coordination and is not a transition latency.
Do not replay these valid functional cells solely because numerical gates fail.

Observed stale operation text claimed storage was syncing beside the confirmed
durability caption. r7 labels operation messages as local-copy acknowledgements;
the existing live pending/durable/failed caption remains authoritative. r7 also
stops an already-active dependent transfer when a prerequisite fails/cancels,
without cancelling an unrelated sibling. The real scheduler fixture now permits
parallel downloads while enforcing dependency-ordered mounting. Full dependency
and retry contracts pass in `cohesive-pack-lifecycle-final.log` and
`cohesive-pack-retry-final.log`; menu contract passes in `cohesive-menu-final.log`.
No new performance improvement is claimed.

Opening r4 (`cohesive-foundation-opening-r4.json`) is **HARNESS** failure: the
newer Greyfen autosave legitimately became the Continue selection after the
successful return. The separate earned Wychwood Quick Save remains intact with
one kill and the active wave. Continue correctly restored Greyfen; it did not
lose encounter progress. The targeted encounter driver now explicitly selects
that same-journey Quick Save through ordinary Saved Journeys UI, not by editing
the pointer/files. Syntax check passes. This is a driver-only correction on r7.

**In flight:** targeted opening combat/return/report on r7, command session
**74797**, report `D:/Temp/AshenOath/cohesive-foundation-opening-r5.json`, existing
earned Chrome profile and port 57833. Review that result before another graphical
workload. Next is the first actual remaining encounter/return failure, not a new
journey or repeated storage matrix. Strict performance and outstanding regional,
campaign, phone, subjective art/listening and user acceptance remain open.

#### Opening Continuation Complete; Strict Performance Still Red

Opening r5 stopped **HARNESS** before loading: pointer clicks aimed at the save
library's off-screen Next Page control. The same existing keyboard-focus helper
already scrolls those real controls into view, so explicit branch selection now
uses it. Pointer activation rejects off-screen geometry rather than pretending
an out-of-viewport click succeeded. No UI/game change or new artifact.

Opening r6 (`D:/Temp/AshenOath/cohesive-foundation-opening-r6.json`) completed
the actual earned Wychwood Quick Save load, all remaining waves, ordinary return
to Greyfen, real Anwen interaction/report and activation of
`main_bell_beneath_greyfen`. Existing normal input, damage, rewards, collision and
encounter gates remained authoritative. Combat took 30,381 ms. No captured
console error/warning. This closes the affected opening progression checks, not
the full regional/campaign or user acceptance contract.

Overall result remains **FAIL / PERFORMANCE LIMITATION**: browser memory
593.9 MiB exceeds 450 MiB. Usable menu 4,884 ms, explicit earned-copy load to
control 7,999 ms, navigation-to-control 19,234 ms; this targeted warm branch run
includes save-library input and does not establish the cold-network targets.
The 57,249-ms crossing route includes walking, not just transition publication.
Do not retry the functional opening merely to obtain a numerically green report.

**Current operation:** one bounded native diagnostic using the existing
`profile_opening_runtime.gd` plus Godot's built-in `--profiling` to cover all
script owners, including actors not timed by the earlier coordinator-only sample.
Command session **86946**. Logs/report:
`D:/Temp/AshenOath/cohesive-owner-full-script-profile.*`.
This is attribution, not an acceptance FPS measurement; no source experiment,
engine build, administrator trace or shader/prewarm shuffle is introduced.
After completion, use the actual hot owner to choose a bounded correction, or
record unresolved attribution and advance the next independent earned cemetery
check. No second graphical workload while it runs. r7 and production are unchanged.

The first diagnostic exited cleanly but `--profiling` alone did not activate a
debugger, so it supplied no all-script attribution. It is not reported as that
proof. Godot's existing local profiler requires `--debug --profiling`; the
corrected invocation completed with exit 0, with raw data under
`D:/Temp/AshenOath/cohesive-owner-full-script-profile-r2.*`. Retain its existing
shadowed-variable and ObjectDB-shutdown warnings. This instrumented run is not a
comparable FPS benchmark or a gain claim.

Typical last gameplay samples had 64-73-ms frames and 8-12 ms total script time
(12-16%). Input snapshots were roughly 4.2-4.6 ms inclusive, Greyfen life roughly
1.7-2.8 ms. These do not support attributing the entire sustained miss to NPC or
coordinator code. An earlier intro-end sample also records synchronous save work;
do not count that as proof that changing save scheduling fixes rendering. Existing
WebGL compiler-wait evidence remains relevant; dominant non-script time and peak
memory attribution are still unresolved. No speculative performance source edit
or quality/population reduction was made.

**In flight:** next independent cemetery/Bell-Eater/Bog route from the earned
post-report autosave, r7 unchanged, session **49854**. Report:
`D:/Temp/AshenOath/cohesive-foundation-cemetery-teeth-r1.json`. Same profile/origin,
`--through-teeth --resume-earned report`; no New Game, opening replay, fabricated
flags or repeated storage/settings matrix. Next: inspect its first actual failure
or completed cells, preserve that checkpoint, then continue the remaining region.

#### Post-Control Pack Ownership Repair

Cemetery/Teeth r1 restored the correct Greyfen autosave but its report-stage
guard failed: combat is durably complete; the final Anwen report is not in that
save. The previous opening run proved the live choice, not its durable boundary.
No lost-save cause is inferred. The driver now supports the exact earned
post-combat/pre-report `return` checkpoint and requires the actual report,
new chapter and matching Continue payload in IndexedDB before proceeding.
It never replays the already-earned Wychwood combat or manufactures progress.

r2/r3 stopped before reaching Anwen on camera alignment. Waiting for a fresh
post-key-release observation did not remove the stall. The r3 transport records
one key acknowledgement taking **8,530 ms** and a **13,789-ms** observation gap;
the camera did turn, but the 12-second operation budget elapsed during loading.
Do not describe this as a proven broken yaw control or keep varying pulse times.
Reports: `cohesive-foundation-cemetery-teeth-r1.json` through `-r3.json`.

Source-confirmed redundant ownership: every zone restoration's neighbor
prefetch can request missing content for all neighbors (including Greyfen's
later-world links); a separate timer can also enqueue every background pack.
Those unrelated mounts occur during control. The repair limits opportunistic
neighbor imports to already-mounted resources and removes the timer's full-pack
batch. Existing nearest-connection preparation and explicit travel still request
all missing destination/encounter dependencies and enforce complete readiness.
No scene, actor, texture, quality preference or recovery resource was removed.

Focused existing STREAM-001 contract passes with exit 0 in
`D:/Temp/AshenOath/cohesive-prefetch-contract.log`: no missing-content requests
from opportunistic prefetch, mounted Wychwood still prefetched, explicit Castle
destination still requests its complete content. This does not rerun or assert
the old unrelated STREAM-001 embedded-immediate-ready assumption.

**Current operation:** minimum base/root build of
**cohesive-foundation-r8-20261025**, session **27391**, seven external packs reused
only after identity comparison. Compilation/package result pending; no `web/`
sync or publication. Next: finish package integrity, then the single outstanding
Anwen-report durability boundary and cemetery/Bog route from the same earned
`return` save/profile/origin. Inspect actual post-control pack requests and input
gaps; no timing improvement or strict performance compliance is claimed yet.

r8 compilation/package integrity completed, but dependency review before any
runtime use found two obligations formerly masked by broad loading. It is an
intermediate candidate, not the final source-aligned result:
- Recorded voices/foley keep their existing delayed `audio` request rather than
  disappearing with the unrelated full-pack batch. Continue schedules that same
  owner; existing opening-route deferral remains.
- Continue now derives Greyfen encounter packs from the selected prepared save,
  not the old/empty live session. Pending Bell-Eater needs `monsters` before load
  acceptance; defeated/legacy-retired saved encounters do not request a replay.
  Progress, failure and readiness checks use the same explicit dependency set.

Focused saved-encounter/mounted-prefetch checks pass cleanly with exit 0 in
`cohesive-prefetch-encounter-contract-final.log`, including malformed optional
legacy boss state. The first fixture version passed assertions but leaked its
detached, never-readied coordinator's residency node. Fixture ownership was
corrected; the final run has no such warning/error. No game instance was played.
JavaScript syntax and scoped `git diff --check` pass.

**Current operation:** corrected minimal base/root candidate
**cohesive-foundation-r9-20261025**, session **92158**, unchanged external packs
reused at verified identity. Finish its compilation/integrity result, then run
`--through-teeth --resume-earned return` from the same real Greyfen post-combat
save, using report `cohesive-foundation-cemetery-teeth-r4.json`. No replay of
combat or settings/storage checks. First confirm the actual Anwen report reaches
IndexedDB; if not, classify that exact boundary rather than claiming persistence.
Keep r7 functional evidence at its unchanged dependency scope. The prefetch and
saved-dependency changes require their own affected runtime checks on r9.

r9 compilation and complete 17-file integrity passed: **104,920,197 bytes**,
root SHA-256 `800f1b805447d33e2c8f0285911d47f7297963fb68340e7a61c0c8c5c059ca62`.
Browser r4 (`cohesive-foundation-cemetery-teeth-r4.json`) requests/mounts opening,
adjacent, characters and monsters, not the formerly unrelated campaign pack.
It still fails camera convergence: maximum key acknowledgement 4,427 ms,
observation gap 8,270 ms. Those uncontrolled single-run differences are not a
performance gain or acceptance claim. Final-report durability remains untested.

r5 (`cohesive-foundation-cemetery-teeth-r5.json`) failed on a CDP Runtime read
timeout before the report; last observation is the paused Greyfen menu.
The newly launched isolated QA window was uniquely identified, but Computer Use
refused native activation/control because the current browser URL could not be
determined confidently enough for its policy. This is **EXTERNAL** for native
control; the CDP timeout remains a **HARNESS/TRANSPORT** failure with underlying
engine-versus-browser attribution unresolved. Do not infer a new gameplay defect
or bypass the control guard. The owned command finished and its isolated Chrome
processes exited; the profile, earned saves, reports and all candidates remain.
No commit, push, merge, `web/` sync or deployment occurred. Formal ticket
acceptance is unchanged; no whole FINISH ticket was accepted this continuation.

## Campaign cut 1 · player review

The local campaign branch starts at production source checkout `1655d2c`. New expanded journeys use the revised chapter order. Returning players keep their existing rules. The current sources of truth are the chapter receipts in `narrative/SCENES.md`, the road table in `narrative/CONTINUITY.md`, the design register in `narrative/CAST_PERFORMANCE.md` and the implementation ledger.

| Player route | Observable result |
|---|---|
| New Game, Anwen, north road, report | Control starts in Greyfen. The first greeting enters conversation directly. The journal offers Sella separately. His journal credits only evidence he found. Village work is optional. |
| Old Mill, Lantern Reach, Senn, Vargan | Rescue counts on arrival in the yard. The kitchen reflects the milling terms. Unloading completes the first passage. Senn’s account survives an unavailable speaker. The archive distinguishes the old closure, later order and abandoned escort. |
| Hearthward, Assembly, Hart | Shelter stays open to households that give no testimony. The performed alarm satisfies the hearing test. Completing optional rehearsals creates no new volunteer. An absent witness has no speaking turn. |
| Open Road to spring | After dismantling the ward, count four across, return empty, then take three across. Save at either bank. Check the goods lost and bow separately. Come home, then choose the six-month visit. |
| Witness, Mercy, Duty, Ash, Concord | Enact each from an earned checkpoint. Inspect the public copy, closed packet, watch, surviving land and voluntary rota respectively. Replay retains its source journey’s cut. |
| Travel, cast and device | Walk both lawful directions of the sixteen links. Reverse approach while a cold road prepares. Check Tor’s wrist, Rook’s duties, Hart presence and rear silhouettes. On iPhone 12 mini Chrome, move and look with separate thumbs while data downloads. Capture first control, frame pacing and peak memory on the reference hardware. |

Publication requires acceptance of the combined playable candidate. These are player review routes.

### Candidate handoff, 14 December 2026

Use `web-campaign-d3cb09b5b576` on the review branch for the six player routes above. Source, compilation and package integrity are recorded in `narrative/IMPLEMENTATION.md`. All six play routes await review. Leave production at `e8fc621` pending acceptance.

| Web delivery measure | Mint release e8fc621 | Review build |
|---|---:|---:|
| Complete bytes including manifest | 268,104,938 | 268,017,108 |
| Space below 256 MiB | 330,518 | 418,348 |
| Balanced opening bytes | 112,716,863 | 112,276,507 |
| Transfer floor at 20 Mbps | 45.09 s | 44.91 s |

Quality needs 119,428,695 opening bytes. The package remains above the 200 MiB warning level. Neither a 40 MB phone opening nor a 32-second cold start is established. The transfer floor omits connection overhead, decode, mounting and world preparation. The next savings depend on keeping later Greyfen work and its art out of the first playable area until needed while retaining every required scene, material and actor.

### Character review, 14 December 2026

Use `web-portraits-e4872327f323` for the current review. The preceding campaign routes remain open. Compare Kael, Anwen, Rook and Tor in conversation and movement. Check Senn's eyes and mouth in his oath ribbon, Nera's scar and Merrow's moustache. Revisit the field and Greyfen performances. The [asset comparison](../../art_source/cast_portrait_fit/comparison.png) records the neutral view.

| Web bytes | Direct Greyfen | Current review |
|---|---:|---:|
| Complete download including manifest | 268,007,822 | 266,745,219 |
| Space below 256 MiB | 427,634 | 1,690,237 |
| Balanced opening | 112,267,222 | 111,188,523 |

The package remains above the 200 MiB warning. The transfer floor for the Balanced opening is 44.48 seconds at 20 Mbps before overhead. No timing, memory or mobile acceptance is implied.

## Playable world work, 14 December 2026

This pass starts at review commit `e5796e7`. The full 266-page manuscript, companion and chapter map are in [narrative/source/2026-11-27](../../narrative/source/2026-11-27/). Use the 36 chapters as the source for motive and consequences. Keep Kael under player control at the start. No automatic film, forced journal reading or single mandatory ending.

| Stage | Work and player outcome | Review route |
|---|---|---|
| 1. Roads | Begin the likely journey from first control. Predict the next legal exit from Kael's path and tracked goal. Keep downloaded data separate from the one live prepared neighbour. Give a real wait artwork and measured progress. | Head north, change to the east road, return immediately, interrupt a slow download and come back. Check both directions of every connector. |
| 2. Solid places | Inventory doors, signs, furniture, buildings, bridges and interaction volumes. Fit colliders to visible surfaces and keep the door leaf, passability and story state together. | Approach from every side, open a door, leave and return. Check NPCs and lines of sight. |
| 3. Story and direction | Preserve the investigation and testimony limits. Give the player one next action, a reason and a route. Make optional work clearly distinct and allow deliberate tracking. | Skip optional work, discover clues early, follow a side activity, return to the chapter, resume a save. |
| 4. Play and consequences | Give places actions grounded in the novel. Add optional, replayable puzzles with understandable rules, feedback and persistent outcomes. Keep the main route independent. | Leave a puzzle, retry it, finish, revisit, reload. Check for duplicate rewards. |
| 5. Cast | Work from the existing dressed models. Improve silhouette, expression and material definition in dialogue and from behind. Carry the edits into the matching outfits. Preserve the existing rig, equipment and story variants. | Compare neutral front, side and rear views. Review in-motion and in dialogue on PC and phone. |
| 6. Review build | Reuse unchanged packs. Keep the whole release below 256 MiB, record actual bytes and compile the packaged scripts. Push the review branch. | Player judges motion, pacing, appearance and performance. Keep production unchanged pending acceptance. |

### Design commitments

- Walkable links are continuous where the destination is ready. A cold network, a changed quest or missing ground can still prevent a safe handoff. Never publish unsupported ground or fake a percentage with a clock.
- Interaction should answer a player's intention. A door opens or gives an honest reason it is closed. A work surface supports a useful action. Scenery has physical presence without a screen full of prompts.
- Greyfen asks who went missing. Wychwood asks what happened. The mill and road ask who paid for safety. The castle asks who authorized that cost. The refuge and the Hart ask who will accept what comes next. Carry the player's admissible evidence and actual choices through each turn.
- Reuse art and geometry before adding downloads. Keep the small-screen centre unobstructed, show one task at a time and support touch, keyboard and controller. New assets need a named use and an owner.

### First playable pass

| Stage | Implemented in source | Needs player review or further work |
|---|---|---|
| Roads | Direction, distance, legal routes and quest destination select one candidate across the physical links. The first Greyfen and Wychwood pair can construct before reaching the boundary. Up to three representative draws share a warm-up frame with headroom. A longer committed wait shows existing game artwork, a progress bar and a way to stay. | Cold and warm crossings in both directions, quick reversals, a slow connection, combat, cancel and retry. The bar reports weighted work, not seconds. Unavailable exits still respect the story. No instantaneous travel or performance claim. |
| Solid places | Two walk-in rooms in Greyfen with fitted walls, door pockets, plinths, raised lintels and solid worktables. The first unlatching is remembered. Two occupied homes respond to a knock. The board and its posts have a separate interaction owner. | Check diagonal approaches, camera, residents and resuming inside. The occupied houses remain private. The remainder of the world has not had a building-by-building conversion. |
| Narrative | Main and side headings, one selected action, motivations for fourteen main quests and actual first-leg directions. Manual tracking takes priority over optional practice. The manuscript and existing campaign remain the story sources. | Try a manual detour and an out-of-order discovery. Check ending and homecoming. This work adds context to the existing adaptation and preserves the campaign choices. |
| Play | Two Beds in the west lane washroom and Nessa's Ferry in the east lane provision room. Journal work entries lead to both. Moves and the first solution survive in story flags. Replay keeps the cloth or grain parcel on the table. | Try leaving midway, returning after travel, continuing a save and replaying. No experience, loot or required objective is attached to either game. |
| People | Thirteen dressed human actors, ten wardrobe and narrative pose copies, Anwen's folded wool, hair and skin coordinates and Kael's crown. See the [cast study](../../art_source/cast_portrait_fit/village-cast.png) and [turns](../../art_source/cast_portrait_fit/village-views.png). | Inspect dialogue, movement, cloth overlap and lighting on real devices. Keep a separate pass for creatures. |

### Next passes in order

1. Record the first cold and return walk for the north road and the castle approach on the reference PC and iPhone. Classify any wait by transfer, pack mount, construction, render or support. Tune the slowest phase. Keep one prepared neighbour on constrained devices and preserve every gate.
2. Extend the physical review from Greyfen to Wychwood, the mill, the crossing, Vargan and the refuge. For each reachable entrance record who owns the key, the room behind it, where occupants stand and what changes after a decision. Open only furnished, accessible interiors. Keep collision and visual changes under the same owner.
3. Check a round trip for each chapter's request, action, proof, reaction and remembered consequence against the novel. Add optional work when it reveals a livelihood or a relationship. Prioritise the woodworkers' watercourse, the mill handover and testimony at the record hall. Preserve alternate testimony and refusal.
4. Review silhouettes at walking distance and animated faces at speaking distance. Continue with creature silhouettes and contact points, then clothing deformation and prop handoffs. Retain the original sources and compare package deltas before admitting new maps or meshes.

Review package `web-world-70489e6f8508` is recorded in [the implementation ledger](../../narrative/IMPLEMENTATION.md).

## 14 December 2026 · Combined world and campaign update

The branch now includes the four follow-up stages from the world review. This is the implementation record. Play on the reference PC and iPhone remains with Rafa.

### Roads

The existing scheduler keeps one construction destination. A slow frame previously forced an extra 100 ms sleep even if the previous construction slice finished early. Cooldown now follows the slice overrun. A frame over 70 ms still triggers a yield. The committed artwork view may use the full 1.5 ms slice. Gates, collision support, the source world and the ability to stay remain under the existing travel owner.

Open [local timing display on the deployed game](https://ashenoath.vercel.app/?road_times=1) for a cold north walk, immediate return and the Vargan approach in each direction. The optional display reports wait and the longest phase. The console's `ROAD_TIMING` entry also distinguishes resident, mounted and cold approaches. The last sixteen entries stay in memory. Phases describe elapsed time observed at polling boundaries, can overlap player movement and do not represent frame costs. No physical device measurements were collected for this release.

### Access and work

| Place | Access and occupants | Furnishings and consequences |
|---|---|---|
| Greyfen | West washroom and east provision room open from the lane. The household controls private doors. | Solid thresholds and tables, Two Beds and Nessa’s Ferry. A finished table keeps its cloth or parcel. |
| Wychwood | The workers’ open shed west of the tracks has no key. Leave the workers at their camp and the water work on the far bank. | Two pots, a gauge and ties. The cut uses the second bucket and a screen. The natural run uses the high stand and a coiled line. An unknown decision stays unknown. |
| Old Mill | The front ramp belongs to the mill yard. The rear door backs onto a wall and stays shut. The workers’ tally bay stands apart from the rescue, dispatch and east arena. | Keep the sack division consistent with the mill’s recorded fate. The two loads must balance including their baskets. |
| Marsh Crossing | Public west bank beside the keeper, south of the mooring. No door or new path across the water. | Three independently set shutters remember the safe-footing signal. |
| Vargan | The gate, court, Record Hall and undercroft still require their own access conditions. The keeper remains at the west side of the entry. | Twenty fitted stack bodies, copy desks and chairs leave the central aisle and exits separate. The east slope takes proof of command or the existing ledger outcome. A private account stays folded. Leaving the work makes no statement. |
| Hearthward | The shift roster governs presence under the open roof. The bed station sits east of the bunks, clear of the separate public shelves. | A night arrival gets linen without waking another household. A folded parcel stays under seal. |

The five new work sites are voluntary. Their first correct operation remembers the version of the scene. Wrong attempts explain the problem and leave prior work intact. The work journal and physical marks read the same saved count. No new reward, evidence, consent, compulsory objective or save slot is created. Background shells remain closed.

### Cast and creature pass

The [twenty-creature fitting sheet](../../art_source/cast_portrait_fit/creature-contours.png) shows the native rigs in neutral light. It is an asset study, with different framing for different body lengths. The fittings share a material, one cached mesh per family and up to one extra draw per visible actor. Existing skin, motion clips, targeting and damage remain unchanged. Small accents can disappear at a distance. Assess the fringe and shoulder clearance in motion. Kael's hem now responds to travel direction, turn and draw. Work contacts return to the original transform. The loaf and coil settle between the two palms before leaving Rook's hand. Gaze is independent of root scale. Inspect blinking, cloth, Anwen's neck seam and the nape in dialogue on the target devices.

### Delivery

- Source `79e104b378e5d854e65e884b0a19508901b2bae8` and build `web-full-79e104b378e5`. The following Git commit carries the generated bundles and these notes.
- Complete package 267,065,940 bytes. Change from the review candidate +219,439 bytes. Remaining room 1,369,516 bytes. The 200 MiB warning remains active. Initial Balanced transport 111,477,350 bytes.
- Godot 4.6.3 compiled 830 shipped scripts. All 65 published file identities were compared against the local package. Reused content archives are unchanged from the integrated review candidate.
- Release manifest SHA-256 `f91eba465d13f8a32b41ecb248266c2d710b454f2c8fe4bb30c91df0582cb15f`. Root archive SHA-256 `d87e8b614a6f6f7d2b49dc3254f48f6c4f84ff33771ccec0c51cffd7f55546c6`.
- [Chapter source trace](../../narrative/IMPLEMENTATION.md) covers 96 scenes. No device, gameplay, browser, benchmark or production acceptance claim.
