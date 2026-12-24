# Market research: an open-source alternative to Apple Freeform

Research date: 2026-12-23. Scope: Apple Freeform on iPad, 26 alternatives (paid, free and open source), and what users ask for. The aim is a prioritised, evidence-backed feature set for a new open-source app, not code.

**Second round, 2026-12-24:** [06](06-second-round.md) covers what changed, what people asked for since, and what to build next. It corrects finding 4 below: OwlLuna, an open-source iPad app with an unbounded whiteboard, is now on the App Store [S672] [S673].

**Third round, 2026-12-24:** [07](07-third-round.md) adds Reddit, YouTube comments, Hacker News, GitHub and AppleVis, asks why people switch and stay, and ranks 24 new ideas. It corrects 06 on one point: tools that take boards out of Freeform in an editable form now exist [S726] [S728].

## Bottom line (first round)

1. **Freeform is free, Apple-only and iCloud-bound.** Its documented baseline is wide (81 rows in [01](01-freeform-features.md)). The only paid layer is Apple Creator Studio (AI images, upscaling, shape generation, premium content), $12.99/month or $129/year at the January 2026 launch [S025]. Links open only on Apple devices [S652].
2. **The loudest Freeform requests have already shipped:** folders (906 "me too"), dark mode (715), Mac drawing, snap to grid. Do not pitch on them ([04](04-user-demand.md)).
3. **What looks unaddressed is reliability:** 72 posts about lag and heat, lost boards and broken sync, with no documented Apple fix found. The loudest threads: boards not syncing (868 me-too), toggling iCloud wiped boards (398), Pencil lag and heat (314). Each of those counts was re-checked on its archived page.
4. **No alternative combines strong ink, an infinite canvas and nested boards with backlinks on iPad.** Pen apps lack nesting; nesting apps have basic or brand-new ink; none of the nine open or source-available projects sampled has an iPad-ready infinite canvas with good Pencil support ([02](02-competitors.md), [03](03-feature-matrix.md)). A later sweep found small browser projects (1 star each) that were not tested with a Pencil, so the gap is established only for open-source native apps (see the addendum in [02](02-competitors.md)).
5. **The market moved this year:** Microsoft Whiteboard left the iPad (2026-10-16), Miro was acquired (2026-10-26), and Goodnotes and Notability both added infinite-canvas whiteboards ([02](02-competitors.md)).
6. **Recommendation** ([05](05-recommended-features.md)): position on *not losing your work, an open file format, speed on big boards and no paywalled core*. Match Freeform's baseline, make local-first storage, a performance budget and conflict-safe sync non-negotiable, then add export, version history, nested boards and PDF annotation. Use a permissive licence: GPL code and the tldraw SDK do not fit a fully open iPad app.

## Answers to the questions asked

| Question | Where |
|---|---|
| What does Freeform on iPad do? | [01](01-freeform-features.md), [`data/features.csv`](data/features.csv) |
| What do the paid and other alternatives offer, and which features are best? | [02](02-competitors.md), [03](03-feature-matrix.md) |
| What do people ask for? | [04](04-user-demand.md), [`data/demand.csv`](data/demand.csv) |
| Which features are most popular among alternatives? | [03](03-feature-matrix.md), section "What the matrix says" |
| What should the new app build, in what order? | [05](05-recommended-features.md), [`data/priorities.csv`](data/priorities.csv) |
| What should be built after that? | [06](06-second-round.md), [`data/candidates.csv`](data/candidates.csv), then [07](07-third-round.md), [`data/candidates-3.csv`](data/candidates-3.csv) |
| Why do people switch, and how do they move their work? | [07](07-third-round.md) |
| What will disappoint a new user today? | [07](07-third-round.md), last section before the limits |

## Files

| Path | Contents |
|---|---|
| `01-freeform-features.md` | Freeform inventory, commercial model, structural limits |
| `02-competitors.md` | Market changes, 26 profiles, open-source licences and reuse |
| `03-feature-matrix.md` | Freeform vs 26 alternatives on 29 features |
| `04-user-demand.md` | 239 posts: requests, complaints, praise, what shipped |
| `05-recommended-features.md` | Parity baseline, foundations, scored priorities, release cut, non-goals, licensing |
| `06-second-round.md` | Changes since, unmet needs, 25 scored ideas, a top 10 with specs, what not to build |
| `07-third-round.md` | Why people switch and stay, ways in and out, 24 scored ideas, six specifications, ten likely disappointments |
| `data/*.csv` | `sources` (760 rows), `features` (102), `competitors` (28), `matrix` (783 cells), `demand` (239), `priorities` (19); second round: `candidates` (25), `demand-2` (293); third round: `candidates-3` (24), `demand-3` (190) |
| `evidence/` | The four raw evidence ledgers: every claim with its URL, date and a verbatim excerpt of under 25 words |
| `check.py` | Consistency checker; run `python3 market_research/check.py market_research` |

## Method

- **Primary sources first.** Freeform facts come from Apple's own iPad guide (21 pages read), release notes and newsroom posts. Competitor facts come from vendor docs, pricing pages, repositories and licence files; user views from forums, vendor request boards and store reviews.
- **Citations.** `[S123]` resolves through `data/sources.csv`. Titles of the ledger-derived sources are generated from the URL, not the page title. Post IDs `D001` resolve through `data/demand.csv`.
- **Evidence ledgers.** Four research agents gathered rows into `evidence/`; excerpts were string-matched against the fetched pages by the agents. I re-verified a sample myself: the ten highest "me too" counts, the Apple pages behind the "shipped" column, and the Apple Communities closure.
- **Matrix cells:** yes, partial, paid, no or unknown. Only a source can support yes, partial, paid or no; **unknown means not found, not absent.** 281 of 783 cells (36%) are unknown, so do not rank products by how many yes cells they have.
- **Freeform "no" cells** mean absent from Apple's full guide, a weaker claim than a competitor "no" (see [03](03-feature-matrix.md)).
- **Scores** in `priorities.csv` follow `round((demand + gap + differentiation) / effort, 2)` with explicit input rules in [05](05-recommended-features.md). Effort and a few quality inputs are my judgement and are labelled **[J]**.

## Limits that matter

- **User demand is a keyword sample, not a poll,** and weighted to 2022-2024. Only 8 posts are dated after Apple announced the OS 27 releases, so reliability may have changed.
- **Apple Support Communities closed on 2026-11-20** [S657]; those rows come from archive snapshots. **Reddit** was read only through snapshots, with almost nothing after mid-2025.
- **Prices** are US dollars on 2026-12-23 and can be regional or promotional. Some conflict between sources (MyScript Notes, Microsoft Whiteboard); conflicts are flagged in the evidence files.
- **Effort estimates are untested.** Prototype before committing to scope.
- **Licence notes are a reading of licence files, not legal advice.**
- Several products have very few store ratings (Kinopio 14, Lucidspark 30).

## Deviations from the original plan

- `demand.csv` has an extra `shipped` column so requests Apple has since fulfilled are not counted as open gaps.
- `evidence/` (the four raw ledgers) and `check.py` are included for traceability.
- Parity features are not scored, because Freeform's gap on them is zero; they are listed as a baseline in [05](05-recommended-features.md).
