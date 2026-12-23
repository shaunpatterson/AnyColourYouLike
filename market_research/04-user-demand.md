# 04 - What users ask for, complain about and praise

Data: [`data/demand.csv`](data/demand.csv) (239 posts, each with a URL, date, the signal shown on the page, a feature ID and a `shipped` flag). The raw rows with excerpts are in [`evidence/evidence-user-demand.md`](evidence/evidence-user-demand.md). Post IDs below link to the page that was read.

:::warning Read the limits first
- **This is a keyword-search sample, not a poll.** Counts show what turned up, not how common a view is. Loud threads show intensity, not market share.
- **Signals are not comparable across channels.** "Me too" (Apple Communities), Reddit score, MacRumors reactions and star ratings measure different things.
- **Apple Support Communities closed on 2026-11-20** and the threads were removed [S657]. Every Apple Communities row was read from a November 2026 archive snapshot.
- **Reddit could not be read live.** It was read through archive snapshots, mostly 2022 to mid-2025, so recent Reddit evidence is almost absent.
- **Most requests are old.** 177 of 239 posts predate 2025, and only 8 are dated on or after 2026-09-14, when Apple announced the OS 27 releases. Several loud requests have since shipped (next section).
:::

## Headline findings

1. **Reliability dominates what is still unaddressed.** By primary theme: lag, heat and crashes 31 posts; data loss, backup and recovery 27; sync and sharing failures 14. All 72 have no documented fix in the Apple pages found. Complaints continue into October and November 2026 (App Store reviews of crashes and delayed strokes: [D053](https://apps.apple.com/gb/app/freeform/id6443742539?see-all=reviews&platform=ipad), [D054](https://apps.apple.com/ph/app/freeform/id6443742539?see-all=reviews)) [evidence/evidence-user-demand.md](evidence/evidence-user-demand.md). Two forum users report no trouble, so it is not universal.
2. **The loudest feature requests were folders, dark mode and Mac drawing, and all shipped.** A new app cannot win on those alone.
3. **No answer was found for web, Windows or Android access.** Apple's own page says Freeform links open on iPhone, iPad, Mac and Vision Pro [S652], and 10 posts asking for web or non-Apple access have "not found" as their shipped status.
4. **Export is a recurring pain.** 14 posts on PNG or image quality, PDF output and printing. Apple documents PDF and print; PNG only by screenshot or paste [S013].
5. **Structure beyond folders is requested and unanswered:** boards inside boards, links between boards, layers, PDF annotation (7 posts) and link handling (9 posts).
6. **People like Freeform for being free, simple and infinite.** 26 praise posts. Some now worry about Creator Studio upselling ([D211](https://forums.macrumors.com/threads/apple-creator-studio-and-final-cut-camera-get-new-features.2490753/?post=34832062#post-34832062), [D212](https://forums.macrumors.com/threads/ios-27-3-features-everything-new-in-ios-27-3.2496597/page-2?post=35004817#post-35004817)).

## Requested, then shipped

These should not be counted as open gaps.

| Post | Request | Me-too | Apple shipped | Source |
|---|---|---|---|---|
| [D001](https://web.archive.org/web/20261117015148/https://discussions.apple.com/thread/254604329) | Folders for boards | 906 | Folders and subfolders; sharing of folders | [S016] [S026] [S027] |
| [D152](https://web.archive.org/web/20261116212250/https://discussions.apple.com/thread/255246714) | Dark board background | 715 | Adaptive Dark Mode; canvas colours (27.3 per iPad guide) | [S021] [S027] |
| [D096](https://web.archive.org/web/20261118142107/https://discussions.apple.com/thread/255437822) | Draw on Mac with mouse or tablet | 133 | Drawing on Mac arrives with macOS 27 | [S026] [S653] |
| [D165](https://web.archive.org/web/20261116203935/https://discussions.apple.com/thread/254485478) | Snap to grid | 185 | Snap to Grid, iPadOS 18 | [S650] |
| [D157](https://web.archive.org/web/20261116211319/https://discussions.apple.com/thread/254921850) | Mouse pan and zoom on Mac | 266 | Space-drag pan and scroll zoom (macOS 27 guide), so mostly | [S654] [S655] |

## The ten loudest threads (Apple Communities "me too")

Each count was re-checked against its archived page on 2026-12-23. The ten threads match exactly.

| Post | Me-too | Posted | Request or problem | Shipped since? |
|---|---|---|---|---|
| [D001](https://web.archive.org/web/20261117015148/https://discussions.apple.com/thread/254604329) | 906 | 2023-01-31 | Organise boards into folders | Yes |
| [D082](https://web.archive.org/web/20261116095151/https://discussions.apple.com/thread/254485610) | 868 | 2022-12-21 | Boards do not sync between iPad, iPhone and Mac | No evidence found |
| [D152](https://web.archive.org/web/20261116212250/https://discussions.apple.com/thread/255246714) | 715 | 2023-11-01 | Dark board background | Yes |
| [D204](https://web.archive.org/web/20261116100045/https://discussions.apple.com/thread/254470987) | 400 | 2022-12-16 | Cannot delete Freeform from Mac | No evidence found |
| [D055](https://web.archive.org/web/20261116203043/https://discussions.apple.com/thread/254578035) | 398 | 2023-01-22 | Toggling iCloud sync wiped boards | No evidence found |
| [D024](https://web.archive.org/web/20261119144107/https://discussions.apple.com/thread/254532549) | 314 | 2023-01-06 | Pencil lag and heat on iPad Air | No evidence found |
| [D083](https://web.archive.org/web/20261116204700/https://discussions.apple.com/thread/254545902) | 291 | 2023-01-10 | Shared boards arrive with handwriting missing | No evidence found |
| [D157](https://web.archive.org/web/20261116211319/https://discussions.apple.com/thread/254921850) | 266 | 2023-06-11 | No mouse pan or zoom on Mac | Partly |
| [D025](https://web.archive.org/web/20261116220503/https://discussions.apple.com/thread/255677061) | 212 | 2024-07-11 | iPad Pro M4 too hot to use in Freeform | No evidence found |
| [D056](https://web.archive.org/web/20261116203111/https://discussions.apple.com/thread/254514152) | 194 | 2022-12-31 | Boards gone after iCloud off/on and "merge" | No evidence found |
| [D165](https://web.archive.org/web/20261116203935/https://discussions.apple.com/thread/254485478) | 185 | 2022-12-21 | Snap to grid | Yes |
| [D106](https://web.archive.org/web/20261116100500/https://discussions.apple.com/thread/254491264) | 182 | 2022-12-23 | Freeform on iCloud.com | Not found in Apple docs |

Note: "Cannot delete Freeform from Mac" ([D204](https://web.archive.org/web/20261116100045/https://discussions.apple.com/thread/254470987), 400) is an uninstall complaint about macOS, not a feature request.

## Everything by theme

| Theme | Posts | Not shipped or no evidence | Loudest example |
|---|---|---|---|
| Lag, heat, battery drain, crashes, large boards | 31 | 31 | [D024](https://web.archive.org/web/20261119144107/https://discussions.apple.com/thread/254532549) Pencil lag and heat on iPad Air |
| Data loss, recovery, backup, version history | 27 | 27 | [D055](https://web.archive.org/web/20261116203043/https://discussions.apple.com/thread/254578035) Toggling iCloud sync wiped boards |
| Praise | 26 | 0 | [D217](https://web.archive.org/web/20241002174528/https://www.reddit.com/r/apple/comments/yv3saj/freeform_apples_new_productivity_app/) Replaced OneNote for idea boards |
| Organisation: folders, sorting, nested boards | 23 | 4 | [D001](https://web.archive.org/web/20261117015148/https://discussions.apple.com/thread/254604329) Organise boards into folders |
| Sync and sharing failures | 14 | 14 | [D082](https://web.archive.org/web/20261116095151/https://discussions.apple.com/thread/254485610) Boards do not sync between iPad, iPhone and Mac |
| Export, image/PDF quality, printing | 14 | 14 | [D118](https://web.archive.org/web/20261116222550/https://discussions.apple.com/thread/256014895) High-resolution PNG/JPEG export |
| Pen tools, shape and handwriting recognition, palette | 13 | 8 | [D139](https://web.archive.org/web/20261118124747/https://discussions.apple.com/thread/255274206) Handwriting to text as in Notes |
| Cross-platform and web access | 12 | 12 | [D106](https://web.archive.org/web/20261116100500/https://discussions.apple.com/thread/254491264) Freeform on iCloud.com |
| Connectors, shapes, dimensions, text boxes | 12 | 11 | [D165](https://web.archive.org/web/20261116203935/https://discussions.apple.com/thread/254485478) Snap to grid |
| No freehand drawing / tablet input on Mac | 10 | 0 | [D105](https://web.archive.org/web/20250410134654/https://www.reddit.com/r/apple/comments/zo6777/how_come_freeform_doesnt_allow_free_form_drawing/) Pencil or brush tool on Mac |
| Purpose, abandonment, uninstall, subscription | 10 | 9 | [D213](https://web.archive.org/web/20250627082956/https://www.reddit.com/r/ios/comments/1kwsmaf/which_default_ios_app_have_you_never_opened_and/) Names Freeform the default app never opened |
| Links, backlinks, automation | 9 | 9 | [D177](https://web.archive.org/web/20261116101606/https://discussions.apple.com/thread/255453341) Link one board to another |
| Navigation, shortcuts, undo gestures | 8 | 8 | [D157](https://web.archive.org/web/20261116211319/https://discussions.apple.com/thread/254921850) No mouse pan or zoom on Mac |
| PDF import and annotation | 7 | 7 | [D137](https://web.archive.org/web/20241003084822/https://www.reddit.com/r/applefreeform/comments/1bkisdt/render_all_pdf_pages_directly_in_the_canvas/) Render all PDF pages on the canvas |
| Layers, selection, grouping, images | 7 | 7 | [D192](https://web.archive.org/web/20261116230739/https://discussions.apple.com/thread/255175769) Move sketches from Notes into Freeform |
| Canvas edge, zoom and size limits | 6 | 6 | [D186](https://web.archive.org/web/20261118133201/https://discussions.apple.com/thread/255549170) Canvas ends at 10% zoom |
| Dark mode, background colour, paper templates | 5 | 1 | [D152](https://web.archive.org/web/20261116212250/https://discussions.apple.com/thread/255246714) Dark board background |
| Collaboration features (notifications, ownership, access) | 5 | 5 | [D203](https://apps.apple.com/nz/app/freeform/id6443742539?see-all=reviews) Biometric lock on boards |

"Not shipped or no evidence" counts posts whose `shipped` flag is `unknown`, `not-found` or `partial`. `unknown` means no Apple source was found either way, not that the problem persists.

## Channels in the sample

| Channel | Posts |
|---|---|
| Apple Communities | 73 |
| Reddit | 48 |
| App Store | 41 |
| MacRumors | 32 |
| Hacker News | 17 |
| MPU Talk | 16 |
| Blog/review | 5 |
| TidBITS Talk | 3 |
| DEVONtechnologies forum | 2 |
| Blog comment | 1 |
| Hookmark forum | 1 |

## Why people leave and why they come

The ledger records 8 posts about moving to Freeform and 12 about leaving or looking to leave [evidence/evidence-user-demand.md](evidence/evidence-user-demand.md).

- **To Freeform:** mostly from Miro (cost: [D125](https://web.archive.org/web/20241201012523/https://www.reddit.com/r/applefreeform/comments/zrg13d/freeform_is_a_private_version_of_miro/), [D091](https://forums.macrumors.com/threads/freeform-sync-issues.2373534/?post=31834868#post-31834868), [D215](https://joshuawold.com/freeform-is-the-best-ipad-sketching-app)), plus OneNote ([D217](https://web.archive.org/web/20241002174528/https://www.reddit.com/r/apple/comments/yv3saj/freeform_apples_new_productivity_app/)) and Goodnotes ([D069](https://talk.macpowerusers.com/t/anyone-using-freeform-regularly/36695/11)).
- **Away from Freeform:** crashes and heat ([D043](https://web.archive.org/web/20250324121855/https://www.reddit.com/r/iPadOS/comments/18qjnib/best_alternatives_for_freeform/), [D049](https://apps.apple.com/us/app/freeform/id6443742539?see-all=reviews), [D047](https://apps.apple.com/za/app/freeform/id6443742539?see-all=reviews), [D036](https://talk.macpowerusers.com/t/scenes-in-freeform-is-a-significant-boost-in-functionality/37807/5), [D028](https://web.archive.org/web/20261118133956/https://discussions.apple.com/thread/255736337)), slow sync or sharing failures ([D092](https://forums.macrumors.com/threads/ios-18-and-macos-15-to-include-updated-freeform-app-with-scenes-feature.2421654/page-2?post=33002280#post-33002280), [D089](https://hn.algolia.com/api/v1/items/37974770)), no Mac pen ([D101](https://talk.macpowerusers.com/t/anyone-using-freeform-regularly/36695/5), [D102](https://talk.tidbits.com/t/what-is-freeform-and-does-anyone-use-it/32508/9)) and Windows users ([D110](https://talk.tidbits.com/t/what-is-freeform-and-does-anyone-use-it/32508/6)).
- **Praise** centres on the infinite canvas, being free without a subscription, ease of use, and sketching on iPad then continuing on Mac.

## Demand signals on competitors' own boards

Different user populations, so these are context, not Freeform demand. Each is a vote count on a vendor-run request page.

| Product | Request | Votes | Status | Source |
|---|---|---|---|---|
| Miro | iPad offline mode | 1,896 | open since 2020 | [S059] |
| Miro | Dark mode | 2,448 | open | [S060] |
| Goodnotes | More pens | 6,731 | open | [S217] |
| Goodnotes | Tables | 5,457 | open | [S204] |
| Goodnotes | Mind maps | 4,793 | shipped | [S200] |
| Goodnotes | Infinite canvas | 3,565 | shipped | [S192] |
| Goodnotes | Layers | 2,526 | rolling out | [S218] |
| Milanote | Offline editing | 1,041 | planned | [S262] |
| Milanote | Shapes | 877 | open | [S253] |
| Milanote | Public API | 507 | open | [S253] |
| Milanote | Board links and backlinks | 442 | open | [S253] |
| Excalidraw | Tables | 328 reactions | open | [S392] |
| Obsidian Canvas | Pen and Apple Pencil support | 188 likes | open | [S485] |

## What this implies

- **Trust is the opening.** The biggest unaddressed complaint cluster is losing boards and boards not syncing. A local-first app with a plain file format and visible backups answers it directly. This is judgement drawn from the clusters above, not a measured preference.
- **Portability is the second opening.** Export quality and non-Apple access recur, and Apple's own pages confirm the limits ([S013], [S652]).
- **Do not lead with folders, dark mode or Mac drawing.** They shipped.
- **Nested boards, layers, PDF annotation and link handling are real but smaller**, with 7 to 9 posts each, so they rank by effort rather than urgency (see [05](05-recommended-features.md)).
