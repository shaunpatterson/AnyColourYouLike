# 05 - Recommended feature set for an open-source Freeform alternative

Inputs: [`data/priorities.csv`](data/priorities.csv) (scores), [`data/matrix.csv`](data/matrix.csv), [`data/demand.csv`](data/demand.csv). Items marked **[J]** are my judgement; everything else traces to a cited row.

**First round.** What to build next, and a correction about open-source rivals, is in [06](06-second-round.md).

## Positioning [J]

*An infinite-canvas board for iPad and Apple Pencil that does not lose your work, keeps boards in an open file you can take elsewhere, stays fast on large boards, and has no paywalled core.*

Why this and not "Freeform with more features":

- The largest block of unaddressed Freeform complaints is reliability: 31 posts on lag, heat and crashes, 27 on data loss and backup, 14 on sync, with no documented fix found ([04](04-user-demand.md)).
- Portability gaps recur: PNG export, non-Apple access, a portable file. Apple's own pages confirm PDF and print as the documented exports [S013] and Apple-only links [S652].
- The pen leaders (Goodnotes, Notability, Concepts) are moving onto the canvas ([S192] [S222]) but are subscription products; the nesting leaders have basic ink. None of the nine open or source-available projects sampled combines an infinite canvas with well-supported Apple Pencil on iPad, and no open-source native iPad app does; small browser projects found later were not tested ([02](02-competitors.md)).
- Freeform's own loudest requests (folders, dark mode, Mac drawing) shipped, so they are baseline now, not a pitch.

## 1. Parity baseline: ship these or users will not switch

Not scored, because Freeform already has them and the gap is zero. Each is documented in Freeform ([01](01-freeform-features.md)) and present in most alternatives ([03](03-feature-matrix.md)).

| Area | Match this Freeform behaviour | Rows | Alternatives with yes |
|---|---|---|---|
| Canvas | Boundless, no page size, pinch zoom, dot grid, canvas colour, dark mode | F001-F006 | 21 of 26 |
| Ink | Pencil and finger, a pen set, fill, ruler, hold-to-straighten, lasso on strokes, Pencil-only draw mode | F010-F015, F020 | 18 yes, 6 partial |
| Text and notes | Text boxes, sticky notes with lists, text in shapes | F030-F033 | sticky notes 11 |
| Shapes and diagrams | Shape library, edit handles, connectors with re-attachable ends, quick-add | F040-F044, F050-F052 | connectors 16 |
| Media | Photos, files, links, scan, crop, mask, background removal | F070-F075 | image tools 8 yes, 6 partial |
| Layout | Multi-select, align, distribute, group, lock, snap and guides, back or front | F100-F106 | not individually tracked |
| Present and organise | Scenes, folders and subfolders, favourites, search across boards, 30-day recovery | F120, F130-F133 | scenes 10 yes, 6 partial |
| Share | PDF export, print, send a copy, basic real-time collaboration | F110-F114, F140-F142 | collaboration 16 |

Tables (F060) are in Freeform since iPadOS 26.2 [S023] and in 8 alternatives; the 5,457-vote Goodnotes request [S204] and the 328-reaction Excalidraw request [S392] show demand elsewhere. Include them by v1.

## 2. Foundations [J]

These are architecture decisions, not features, so a feature score would understate them. Each answers a complaint cluster that Apple's pages do not show as fixed.

| Foundation | Answers | Evidence |
|---|---|---|
| **Local-first storage, autosave, snapshots, and a documented open file format** | Data loss (F301; 24 posts) and offline use (F209) | Top loss threads: [D055](https://web.archive.org/web/20261116203043/https://discussions.apple.com/thread/254578035) 398 me-too, [D056](https://web.archive.org/web/20261116203111/https://discussions.apple.com/thread/254514152) 194, [D057](https://web.archive.org/web/20261116094747/https://discussions.apple.com/thread/254494746) 98; Apple documents 30-day Recently Deleted only [S018] |
| **A performance budget measured on large boards and on iPad Pro-class hardware, with Pencil latency tested** | Lag, heat and crashes (F300; 31 posts) | [D024](https://web.archive.org/web/20261119144107/https://discussions.apple.com/thread/254532549) 314 me-too, [D025](https://web.archive.org/web/20261116220503/https://discussions.apple.com/thread/255677061) 212; G2 reviewers also report slow large boards on Miro (821 mentions) [S057] |
| **Sync that is conflict-safe and does not delete boards when toggled** | Sync and sharing failures (F302; 14 posts) | [D082](https://web.archive.org/web/20261116095151/https://discussions.apple.com/thread/254485610) 868 me-too, [D083](https://web.archive.org/web/20261116204700/https://discussions.apple.com/thread/254545902) 291 |
| **No paywalled core; AI and premium content strictly optional** | Subscription anxiety (F303) | [D211](https://forums.macrumors.com/threads/apple-creator-studio-and-final-cut-camera-get-new-features.2490753/?post=34832062#post-34832062), [D212](https://forums.macrumors.com/threads/ios-27-3-features-everything-new-in-ios-27-3.2496597/page-2?post=35004817#post-35004817); pricing is the top low-star theme for four pen apps (keyword count, [02](02-competitors.md)) |

Open file format starting point: JSON Canvas is MIT and open [S498], but covers only text, file, link and group nodes, so ink, shapes and stickies need an extension. A plain-JSON file like Excalidraw's is the other documented precedent [S366].

## 3. Scored candidates

Formula: `score = round((demand + gap + differentiation) / effort, 2)`. Inputs, all reproducible from the data files:

- **demand 0-3**: Freeform-user posts not shipped, mapped to the feature: 15 or more = 3, 7 or more = 2, 3 or more = 1. Competitor-board votes can raise it to at most 2 (a different population): 1,000 or more votes = 3 before the cap, 300 or more = 2, 100 or more = 1.
- **gap 0-3**: Freeform's cell in the matrix: no = 3, partial = 2, paid = 1, unknown = 1, yes = 0. For F301 and F302 the gap is **[J]** 3, as the Apple pages show no fix. F300 likewise.
- **differentiation 0-3**: how rare a plain yes is among the 26 alternatives: 10% or fewer = 3, 30% or fewer = 2, 60% or fewer = 1, else 0. For F300 and F301 **[J]** 3; F302 **[J]** 2.
- **effort 1-5**: **[J]** my estimate for a small team on iPad; it is the weakest input and the one most worth re-estimating.
- **Tier** from score: 2.5 or more = P0, 1.5 or more = P1, 1.0 or more = P2, below = P3. **Rule:** with zero Freeform-user posts the tier is capped at P2, because competitor votes alone are weaker evidence. F303 (pricing model) is a policy and is handled in section 2.

:::important Tiers measure leverage, not importance
A cheap feature with moderate evidence outscores an expensive one with overwhelming evidence. Performance (F300) is P1 only because its effort is 4, although it has the most posts. Treat section 2 as non-negotiable regardless of tier.
:::

| ID | Feature | Demand | Gap | Diff. | Effort | Score | Tier | Evidence for demand |
|---|---|---|---|---|---|---|---|---|
| F301 | Data safety (no board loss and backup or recovery) | 3 | 3 | 3 | 2 | 4.5 | **P0** | 24 posts ([D055](https://web.archive.org/web/20261116203043/https://discussions.apple.com/thread/254578035), [D056](https://web.archive.org/web/20261116203111/https://discussions.apple.com/thread/254514152), [D057](https://web.archive.org/web/20261116094747/https://discussions.apple.com/thread/254494746)) |
| F209 | Offline editing | 2 | 1 | 1 | 1 | 4.0 | **P2** | 0 Freeform posts; Miro iPad offline 1,896 votes [S059]; Milanote 1,041 [S262] |
| F200 | Mind-map tool | 2 | 3 | 1 | 2 | 3.0 | **P2** | 0 Freeform posts; Goodnotes mind maps 4,793 votes, shipped [S200] |
| F204 | Voting timer and facilitation tools | 0 | 3 | 3 | 2 | 3.0 | **P2** | 0 Freeform posts |
| F208 | Version history and restore | 2 | 3 | 3 | 3 | 2.67 | **P0** | 3 posts ([D061](https://web.archive.org/web/20261118124305/https://discussions.apple.com/thread/254745638), [D063](https://web.archive.org/web/20261116110445/https://discussions.apple.com/thread/254704894), [D068](https://web.archive.org/web/20250327171708/https://www.reddit.com/r/applefreeform/comments/1fj281t/is_there_a_backup/)); Milanote board history 317 votes [S253] |
| F216 | Self-hosting | 1 | 3 | 3 | 3 | 2.33 | **P2** | 0 Freeform posts; Excalidraw self-hosting issue, 136 reactions [S390] |
| F300 | Performance and stability on large boards and with Pencil | 3 | 3 | 3 | 4 | 2.25 | **P1** | 31 posts ([D024](https://web.archive.org/web/20261119144107/https://discussions.apple.com/thread/254532549), [D025](https://web.archive.org/web/20261116220503/https://discussions.apple.com/thread/255677061), [D026](https://web.archive.org/web/20261116203630/https://discussions.apple.com/thread/254926450)) |
| F201 | True layers (named stack with visibility and lock) | 2 | 2 | 2 | 3 | 2.0 | **P2** | 1 posts ([D198](https://apps.apple.com/gb/app/freeform/id6443742539?see-all=reviews&platform=ipad)); Goodnotes layers 2,526 votes [S218] |
| F202 | Board templates | 0 | 3 | 1 | 2 | 2.0 | **P2** | 1 posts ([D155](https://apps.apple.com/ph/app/freeform/id6443742539?see-all=reviews)) |
| F205 | Web links and live embeds | 1 | 2 | 1 | 2 | 2.0 | **P1** | 0 Freeform posts |
| F211 | Export to PNG SVG or open file formats | 2 | 2 | 0 | 2 | 2.0 | **P1** | 13 posts ([D118](https://web.archive.org/web/20261116222550/https://discussions.apple.com/thread/256014895), [D119](https://web.archive.org/web/20261116232807/https://discussions.apple.com/thread/255023810), [D121](https://web.archive.org/web/20261118125454/https://discussions.apple.com/thread/255453886)) |
| F207 | Nested boards and backlinks | 2 | 3 | 2 | 4 | 1.75 | **P1** | 11 posts ([D177](https://web.archive.org/web/20261116101606/https://discussions.apple.com/thread/255453341), [D010](https://web.archive.org/web/20241202225702/https://old.reddit.com/r/applefreeform/), [D178](https://web.archive.org/web/20261116112534/https://discussions.apple.com/thread/256000931)); Milanote backlinks 442 votes [S253] |
| F302 | Sync and sharing reliability | 2 | 3 | 2 | 4 | 1.75 | **P1** | 14 posts ([D082](https://web.archive.org/web/20261116095151/https://discussions.apple.com/thread/254485610), [D083](https://web.archive.org/web/20261116204700/https://discussions.apple.com/thread/254545902), [D084](https://web.archive.org/web/20261116111958/https://discussions.apple.com/thread/254919594)) |
| F206 | PDF import with annotation | 2 | 2 | 1 | 3 | 1.67 | **P1** | 7 posts ([D137](https://web.archive.org/web/20241003084822/https://www.reddit.com/r/applefreeform/comments/1bkisdt/render_all_pdf_pages_directly_in_the_canvas/), [D132](https://web.archive.org/web/20261118120233/https://discussions.apple.com/thread/254488782), [D133](https://web.archive.org/web/20261119102158/https://discussions.apple.com/thread/256023053)); Excalidraw PDF import requests, 21 and 15 reactions [S387] [S386] |
| F215 | Public API or plugin system | 2 | 2 | 1 | 3 | 1.67 | **P2** | 0 Freeform posts; Milanote API 507 votes [S253] |
| F203 | Threaded comments on items | 0 | 2 | 1 | 3 | 1.0 | **P2** | 0 Freeform posts |
| F210 | End-to-end encryption | 0 | 2 | 3 | 4 | 1.25 | **P2** | 0 Freeform posts; AFFiNE local-encryption request [S458] |
| F212 | Import of other apps' file formats | 0 | 2 | 1 | 3 | 1.0 | **P2** | 0 Freeform posts |
| F214 | Runs beyond Apple platforms (web Windows Android Linux) | 2 | 3 | 0 | 5 | 1.0 | **P2** | 12 posts ([D106](https://web.archive.org/web/20261116100500/https://discussions.apple.com/thread/254491264), [D116](https://web.archive.org/web/20241003084822/https://www.reddit.com/r/applefreeform/comments/1c7nbla/web_access/), [D114](https://forums.macrumors.com/threads/ios-18-and-macos-15-to-include-updated-freeform-app-with-scenes-feature.2421654/?post=33002107#post-33002107)) |

Reading the table:

- **P0 is two items:** data safety (F301) and version history with restore (F208). Both are cheap on a local-first design, which is why their effort is low.
- **F300, F205, F211, F207, F302 and F206 are P1.** F205's evidence is about deep links and URL schemes ([D178](https://web.archive.org/web/20261116112534/https://discussions.apple.com/thread/256000931), [D180](https://discourse.devontechnologies.com/t/apples-freeform-app-and-devonthink-urls/74089/1)), not live embeds; treat it as link handling.
- **High score but P2 only through the cap:** offline editing (F209, 4.0), mind maps (F200, 3.0), voting and timer (F204, 3.0), self-hosting (F216, 2.33). They have no Freeform-user posts. Offline editing comes with local-first storage anyway; mind maps and voting are cheap and differentiating but unproven. Validate with users before building.
- **Cross-platform (F214) scores 1.0 because its effort is 5 and it is common among alternatives**, yet 12 posts ask for web or non-Apple access, and Apple confirms the limit [S652]. **[J]** Choose a stack that can reach web or Android later even though v1 targets iPad.

## 4. Suggested release cut [J]

| Release | Scope | Why |
|---|---|---|
| **v0.1: can replace Freeform for sketching and single-user boards** | Parity rows for canvas, ink, text, shapes, connectors, media, layout, scenes and folders; local-first storage with snapshots (F301, F208); PNG, SVG and PDF export (F211); performance budget (F300) | Matches what users already do while delivering the two things no Apple page shows fixed: no data loss, real export |
| **v1.0** | Sync and sharing (F302) with a CRDT; tables; handwriting search; nested boards and backlinks (F207); PDF import and annotation (F206); link handling (F205) | Shared boards are Freeform's headline, so a gap blocks switching; the others have the most unshipped posts after reliability |
| **Later, if validated** | Templates (F202), layers (F201), mind maps (F200), comments (F203), API and plugins (F215), end-to-end encryption (F210), self-hosting (F216), web and Android (F214) | Little or no Freeform-user evidence, or high effort |

## 5. Not recommended [J]

| Item | Reason |
|---|---|
| AI image generation (F080) | Paid in Freeform [S009]; no Freeform user posts mapped to it; 7 alternatives have it and 5 gate it. It is an ongoing cost and an off-brand dependency for an open project |
| Facilitation suite: voting, timers, anonymous input (F204) | Team-whiteboard territory ([02](02-competitors.md)). Freeform users in the sample do not ask for it |
| Matching Creator Studio integrations (Pixelmator Pro round trip, Content Hub) | Apple-subscription features with no equivalent in an open project; users did not ask for them |
| Real-time sync of live strokes in v0.1 | High effort, and the sample's reliability complaints argue for solid single-user storage first |

## 6. Open-source and licensing implications

| Choice | Consequence | Source |
|---|---|---|
| Permissive core (MIT or Apache-2.0) | Can reuse Excalidraw, Drawnix and Plait, Lorien, JSON Canvas, perfect-freehand, rough.js and Yjs; keep notices | [S366] [S626] [S585] [S498] [S659] [S661] [S660] |
| GPL-3.0 core | Could reuse Rnote, Xournal++, Saber and OpenBoard code, but the whole derived app must be GPL | [S513] [S535] [S559] [S604] |
| tldraw SDK | Not usable in a fully open app: it needs a licence key and shows a watermark in hobby use | [S405] [S406] |
| AFFiNE | Client MIT, back end under a non-OSI licence, and the licence files conflict; ask the vendor first | [S445] [S446] |
| App Store distribution | The FSF says App Store terms conflict with the GPL, yet Saber (GPL-3.0) is on the App Store. A permissive core avoids the question | [S658] [S571] [S559] |

**[J] Recommendation:** a permissive licence for the app and file format, an independent reader and writer for other formats (do not copy GPL code), and a name and artwork that do not use Apple's. This is a reading of the licence files, not legal advice; get a lawyer's review before choosing.

## 7. What to validate next

1. **Re-check unknowns.** 281 matrix cells are unknown; the P2 features with large unknown counts (voting, E2EE, self-hosting) may be rarer or commoner than shown.
2. **Fresh Freeform evidence after OS 27.** Only 8 posts postdate Apple's OS 27 announcements, and recent Reddit threads could not be read ([04](04-user-demand.md)). Reliability may have improved or worsened.
3. **Measure Freeform itself.** Build a large-board test and time Pencil latency and memory on the same iPad. The reliability claims here come from users, not measurements.
4. **Test the effort estimates.** Prototype ink rendering, the file format and CRDT sync before committing to the v1 scope.
5. **Interview 5 to 10 users** across the pen-first and team groups on whether they would move for local-first reliability and export.
