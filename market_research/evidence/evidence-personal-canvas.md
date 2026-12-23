# Evidence ledger: personal and pen-first canvas tools

Accessed 2026-12-23. US store and USD unless stated. 370 sourced rows.

How to read:
- Each row: claim | URL opened | page or post date | accessed | verbatim excerpt.
- Every excerpt was string-matched against the fetched page. Markdown marks and table pipes were removed before matching, so table quotes read as "Feature ✓ ✓" (first tick iOS/iPadOS, second Windows/Android/ChromeOS for Concepts).
- Vendor pages, including feature and comparison pages, are marketing. Treat quality claims in them as claims.
- App Store reviews come from Apple's public review feed (JSON). Feeds return a rolling sample, so page numbers will drift.
- PARTIAL means a workaround or limited form is documented. "Unknown" means not found, not "no".

## Cross-product findings

1. Nesting and linking are the clearest gap over plain whiteboards. Milanote, Heptabase, Scrintal and Allume (Muse) document true boards inside boards. Heptabase and Scrintal add backlinks. Allume offers live linked cards. Goodnotes links only from typed text to a whole page. Notability, Endless Paper and Nebo document no nesting.
2. No product here documents strong ink AND nested boards AND backlinks. The pen leaders (Concepts, Goodnotes, Notability, Nebo) lack nesting. The nesting leaders have basic ink (Milanote, Allume), brand-new ink (Heptabase, 21 Dec 2026) or none found (Scrintal). [INFERENCE from the rows below]
3. The pen incumbents have just moved onto the canvas: Goodnotes Whiteboard (Sept 2025) and Notability Whiteboard (16 Nov 2026).
4. Votes show demand. Goodnotes: more pens 6,731; tables 5,457; mind maps 4,793 (done); infinite canvas 3,565 (done); layers 2,526 (rolling out); link notebooks 890 (done). Milanote: offline editing 1,041; shapes 877; public API 507; board links and backlinks 442; board history 317.
5. Pricing is the most common low-star theme for Concepts, Goodnotes, Endless Paper and Nebo, often from past buyers who lost features or were moved to a subscription. Notability splits evenly between pricing and pen/ink, with sync and crashes close behind. See the table below.
6. End-to-end encryption is explicitly absent in Heptabase and Kinopio, and undocumented in the rest. None documents self-hosting.
7. No open-source licence was found for any of the ten. Kinopio's client code is public, but under PolyForm Noncommercial.
8. Two direct Freeform comparisons from users: a Notability reviewer dropped Freeform for the new whiteboard; a Setapp reviewer credits Allume with more depth through boards.

## Status, price and rating snapshot

| Product | Status | Free tier | Lowest paid | US App Store |
|---|---|---|---|---|
| Concepts | active | 5 layers, no stroke editing, JPG only | 29.99/yr or 39.99 once | 4.7 (26,736) |
| Goodnotes | active | 3 notebooks + 3 docs + 3 whiteboards | 11.99/yr; real-time needs 35.99/yr | 4.7 (~477K) |
| Notability | active | 5 notes | 11.99/yr promo (14.99 list); 39.99 once on web | 4.8 (~469K) |
| Milanote | active | 100 items, 10 uploads | 9.99/mo billed yearly | 4.7 (4,304) |
| Heptabase | active | none self-serve | 107.88/yr | 4.3 (73) |
| Scrintal | sold; low visible activity | none listed | 9/mo billed yearly | no app found |
| Muse → Allume | active, renamed Jun 2026 | 100 cards x 2 workspaces | 99.99/yr | 4.6 (340) |
| Endless Paper | active | viewing only, per user reports | 29.99/yr | 3.2 (523) |
| Kinopio | active | 100 cards | 80/yr or 250 once | 4.7 (14) |
| Nebo → MyScript Notes | active, renamed Sept 2025 | 5-page notebooks, no sync | 7.99/yr (third-party figure) | 4.7 (38,810) |

None of the ten is discontinued. Notability's Starter-to-Pro prices were shown under a "20% off" banner.

## Complaint themes in low-star reviews

Rough keyword counts, not hand-coded; one review can count in several columns. Source: Apple review feeds, `sortby=mostrecent`, pages 1-3, fetched 2026-12-23 (URL pattern in the review rows).

| product | sample (feed) | dates | ≤2★ | price/subscription | sync or lost notes | crash/bug/lag | pen/ink |
|---|---|---|---|---|---|---|---|
| concepts | 150 most recent, US | 2025-02-24 to 2026-12-20 | 41 | 23 | 3 | 4 | 3 |
| goodnotes | 100 most recent, US | 2026-11-29 to 2026-12-21 | 43 | 25 | 7 | 8 | 7 |
| notability | 100 most recent, US | 2026-11-27 to 2026-12-20 | 37 | 10 | 8 | 9 | 10 |
| milanote | 100 most recent, US | 2025-06-11 to 2026-05-23 | 18 | 3 | 0 | 4 | 1 |
| endless | 100 most recent, US | 2024-10-08 to 2026-05-05 | 52 | 30 | 0 | 1 | 3 |
| nebo | 100 most recent, US | 2025-08-01 to 2026-03-17 | 45 | 19 | 5 | 8 | 9 |


## 1. Concepts (TopHatch)

### Status and platforms

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Actively maintained; iOS 6.38.1 shipped 15 Dec 2026 | https://apps.apple.com/us/app/id560586497?platform=ipad | version dated Dec 15 | 2026-12-23 | "6.38.1 Dec 15" |
| Platforms: iPhone/iPad, Windows, Android, ChromeOS. Feature parity is incomplete | https://concepts.app/en/features | not shown | 2026-12-23 | "some differences exist between the two versions" |
| iOS and Windows/Android files are not interchangeable | https://concepts.app/en/features | not shown | 2026-12-23 | "The file format used on iOS is not yet compatible with the Windows/Android file format" |

### Pricing and free tier

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Free: infinite canvas, unlimited drawings, five layers. Selecting/editing strokes is NOT in the free tier (see Essentials row) | https://itunes.apple.com/lookup?id=560586497&country=us | app v6.38.1 | 2026-12-23 | "Five layers" |
| Free export is JPG only | https://itunes.apple.com/lookup?id=560586497&country=us | app v6.38.1 | 2026-12-23 | "JPG exports" |
| Subscription: USD 4.99/month or 29.99/year, flat individual, all platforms; varies by region | https://concepts.app/pricing-explained | not shown | 2026-12-23 | "$4.99 / month or $29.99 / year" |
| Essentials: USD 39.99 one-time, single platform; adds selection and editing, infinite layers, shape guides, exports | https://concepts.app/pricing-explained | not shown | 2026-12-23 | "$39.99 one-time purchase" |
| Teams: USD 10/month or 100/year per teammate | https://concepts.app/pricing-explained | not shown | 2026-12-23 | "$10 / mo or $100 / yr per teammate" |
| US store sells PDF separately from Essentials (USD 4.99) | https://apps.apple.com/us/app/id560586497?platform=ipad | not shown | 2026-12-23 | "PDF Essentials $4.99" |
| Vendor says ~93% of users pay nothing (vendor claim) | https://concepts.app/pricing-explained | not shown | 2026-12-23 | "about 93% of our users don’t pay anything" |

### Features

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| infinite canvas: YES | https://concepts.app/en/features | not shown | 2026-12-23 | "Infinite Canvas ✓ ✓" |
| pen/Apple Pencil inking: YES. Pens, pencils, marker, airbrush, watercolor; pressure, tilt, velocity, azimuth | https://concepts.app/en/features | not shown | 2026-12-23 | "Pressure, Tilt, Velocity, Azimuth Support ✓ ✓" |
| pen tools: strokes stay editable vectors, including tool, colour, size and smoothing after drawing | https://itunes.apple.com/lookup?id=560586497&country=us | not shown | 2026-12-23 | "Editable vector-based sketching – move, organize and edit the tool, color, size, scale, smoothing, opacity" |
| pen tools: 120Hz rendering, live smoothing, hover previews | https://concepts.app/en/features | not shown | 2026-12-23 | "120Hz Rendering ✓ ✓" |
| pen tools: custom brushes are iOS-only and paid | https://concepts.app/en/features | not shown | 2026-12-23 | "Custom Brushes ¹ ✓ -" |
| shape recognition: YES (added March 2025) | https://concepts.app/ios/roadmap | March 2025 | 2026-12-23 | "Draw perfect lines, circles, squares, and other shapes by pausing at the end of a stroke" |
| layers: YES, unlimited when paid; automatic layering | https://concepts.app/en/features | not shown | 2026-12-23 | "Infinite Layers ¹ ✓ ✓" |
| frames/scenes/presentation: PARTIAL. Artboards plus iOS Presentation Mode | https://concepts.app/en/features | not shown | 2026-12-23 | "Presentation Mode ✓ -" |
| PDF import and annotation: YES, paid | https://concepts.app/en/features | not shown | 2026-12-23 | "PDF Support (Vector + Raster) ¹ ✓ ✓" |
| image tools: YES. Pexels library (6.35) | https://concepts.app/ios/roadmap | September 2026 | 2026-12-23 | "tap into millions of free stock images powered by Pexels" |
| AI features: PARTIAL. Apple Image Playground import only, iOS 27+ | https://concepts.app/ios/roadmap | September 2026 | 2026-12-23 | "Effortlessly generate images and drop them straight onto your canvas on iOS 27 and later" |
| search: PARTIAL. Spotlight on iOS | https://concepts.app/en/features | not shown | 2026-12-23 | "Search via Spotlight" |
| export formats: JPG, PNG, PSD, SVG, DXF, PDF | https://concepts.app/en/ | not shown | 2026-12-23 | "Export files to PDF, PNG, PSD, SVG, DXF (AutoCAD) and other file types" |
| real-time collaboration: only object/colour/brush sharing is documented; live co-editing of a drawing not found | https://itunes.apple.com/lookup?id=560586497&country=us | app v6.38.1 | 2026-12-23 | "live-sharing of object libraries, color palettes & brushes" |
| offline/storage: drawings live on device or user cloud | https://concepts.app/pricing-explained | not shown | 2026-12-23 | "Drawings live on your devices or cloud services (where available)" |

### Praise

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| US App Store: 4.7, 26,736 ratings; Editors’ Choice | https://apps.apple.com/us/app/id560586497?platform=ipad | not shown | 2026-12-23 | "27K Ratings" |
| Theme: infinite canvas (US App Store review, 5★, v5.10.12, helpful votes 4/5) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=560586497/sortby=mosthelpful/json | 2022-07-30 | 2026-12-23 | "the infinite canvas is a game changer for me" |
| Theme: running out of room elsewhere (US App Store review, 5★, v6.27.4, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=560586497/sortby=mosthelpful/json | 2025-09-10 | 2026-12-23 | "i would always run out of room" |
| Theme: editable ink (US App Store review, 5★, v4.6.2, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=560586497/sortby=mosthelpful/json | 2017-10-07 | 2026-12-23 | "the freedom to sketch without a feeling of commitment on every operation" |
| Theme: canvas won over other pro apps (US App Store review, 5★, v5.5.1, helpful votes 1/1) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=560586497/sortby=mosthelpful/json | 2019-09-17 | 2026-12-23 | "it was ultimately the infinite canvas that won my admiration" |

### Complaints

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Lost paid entitlements (US App Store review, 2★, v6.37.1, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=560586497/sortby=mostrecent/json | 2026-11-09 | 2026-12-23 | "I have to restore my purchases at least every couple weeks to get the functionality I paid for" |
| Upsell after one-time purchase (US App Store review, 1★, v6.37.1, helpful votes 1/1) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=560586497/sortby=mostrecent/json | 2026-11-03 | 2026-12-23 | "I now get full screen ads saying my" |
| Editing is paywalled (US App Store review, 3★, v6.37.1, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=560586497/sortby=mostrecent/json | 2026-11-04 | 2026-12-23 | "Editing is a paid feature" |
| Weak text tool (US App Store review, 2★, v6.16.1, helpful votes 1/1) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=560586497/sortby=mosthelpful/json | 2024-09-29 | 2026-12-23 | "the major issue that is a complete deal breaker for me is the text feature" |
| Slows on large documents (US App Store review, 3★, v5.10.2, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=2/id=560586497/sortby=mosthelpful/json | 2021-07-26 | 2026-12-23 | "the software becomes unbearable once you" |

Unknown / not found: handwriting search/conversion; connectors; mind-map mode; sticky notes; tables; templates; live co-editing; comments; voting/timer; web links/embeds; nested boards/backlinks; version history; E2EE; API; self-hosting.

## 2. Goodnotes

### Status and platforms

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Actively maintained; 7.2.2 released 21 Dec 2026 | https://itunes.apple.com/lookup?id=1444383602&country=us | 2026-12-21 | 2026-12-23 | ""version": "7.2.2"" |
| Platforms: iPhone, iPad, Mac, Vision, Android, Windows, Web | https://support.goodnotes.com/hc/en-us/articles/7378735557519-Goodnotes-for-Android-Windows-and-Web-general-FAQs | not shown | 2026-12-23 | "Goodnotes for Android, Windows, and Web: General FAQs" |
| Whiteboard (infinite canvas) shipped with the September 2025 update | https://feedback.goodnotes.com/forums/191274-customer-suggestions-for-goodnotes-apple/suggestions/47479160-infinite-canvas | reply Oct 17, 2025 | 2026-12-23 | "this feature is now available as Whiteboard, a new document type" |

### Pricing and free tier

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Free: 3 notebooks, 3 text docs, 3 whiteboards | https://support.goodnotes.com/hc/en-us/articles/13808767840015-Compare-Goodnotes-Plans-and-Features | not shown | 2026-12-23 | "Up to 3 notebooks, 3 text documents, and 3 whiteboards" |
| Free: 100 MB storage, 5 MB imports, watermarked exports, 20-minute recordings, no sync or sharing | https://support.goodnotes.com/hc/en-us/articles/13808767840015-Compare-Goodnotes-Plans-and-Features | not shown | 2026-12-23 | "Up to 3 folders and 100 MB storage" |
| Essential USD 11.99/year; Pro USD 35.99/year; Teams USD 120/seat/year | https://www.goodnotes.com/pricing | not shown | 2026-12-23 | "Free, Essential ($11.99/year), Pro ($35.99/year), Teams ($120/year), and Enterprise" |
| AI Pass add-on USD 9.99/month | https://www.goodnotes.com/pricing | not shown | 2026-12-23 | "AI Pass +$9.99 /month Unlock full AI experience" |
| One-time "Special Edition" on Apple devices; US store shows USD 35.99 | https://apps.apple.com/us/app/id1444383602?platform=ipad | not shown | 2026-12-23 | "Special Edition $35.99" |
| Real-time collaboration and cross-platform library sync need Pro, not Essential | https://support.goodnotes.com/hc/en-us/articles/13808767840015-Compare-Goodnotes-Plans-and-Features | not shown | 2026-12-23 | "This does not include private link sharing, real-time collaboration, or Google Drive integration" |
| Free: 3 notebooks, 3 text docs, 3 whiteboards | https://support.goodnotes.com/hc/en-us/articles/13808767840015-Compare-Goodnotes-Plans-and-Features | not shown | 2026-12-23 | "Up to 3 notebooks, 3 text documents, and 3 whiteboards" |

### Features

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| infinite canvas: YES, as a separate Whiteboard document holding several boards | https://support.goodnotes.com/hc/en-us/articles/13693350308751-Whiteboard | not shown | 2026-12-23 | "A Whiteboard is a document with an infinite canvas" |
| infinite canvas: content is capped | https://support.goodnotes.com/hc/en-us/articles/13662989983503-What-are-Board-Limits | not shown | 2026-12-23 | "Every Whiteboard has a maximum content limit" |
| pen/Apple Pencil inking: YES. Handwriting can be reflowed (Smart Ink) | https://www.goodnotes.com/features/tablet-stylus-experience | not shown | 2026-12-23 | "Adjust the width and alignment of your handwriting, and your notes automatically reformat" |
| pen tools: gesture editing | https://www.goodnotes.com/features/tablet-stylus-experience | not shown | 2026-12-23 | "Use natural pen gestures like Scribble To Erase and Circle To Lasso" |
| shape recognition: YES, draw and hold | https://support.goodnotes.com/hc/en-us/articles/13682939148943-Draw-shapes-and-build-diagrams-in-Goodnotes | not shown | 2026-12-23 | "Draw the shape in one stroke and hold at the end" |
| connectors/diagrams: YES, sticky connectors | https://support.goodnotes.com/hc/en-us/articles/13682939148943-Draw-shapes-and-build-diagrams-in-Goodnotes | not shown | 2026-12-23 | "Connectors remain attached when you move or resize connected shapes" |
| mind maps: PARTIAL. Shapes plus a Spider Map template | https://feedback.goodnotes.com/forums/191274-customer-suggestions-for-goodnotes-apple/suggestions/42627367-mind-maps | reply Oct 19, 2025 | 2026-12-23 | "Using the Spider Map template for Whiteboard documents" |
| handwriting search/conversion: YES | https://www.goodnotes.com/ai | not shown | 2026-12-23 | "Search across typed text, handwriting, PDFs, images, and diagrams" |
| handwriting search on whiteboards: user request says not searchable (Oct 2025); current state unverified | https://feedback.goodnotes.com/forums/191274-customer-suggestions-for-goodnotes-apple/suggestions/50616197-infinite-canvas-is-not-searchable | Oct 21, 2025 | 2026-12-23 | "it would help a lot if we could search handwriting and text within the infinite canvas" |
| sticky notes: YES | https://www.goodnotes.com/features/collaboration | not shown | 2026-12-23 | "Everyone can actively contribute with sticky notes, comments and annotations" |
| tables in notebooks/whiteboards: open request, users still asking Oct 2026 | https://feedback.goodnotes.com/forums/191274-customer-suggestions-for-goodnotes-apple/suggestions/44822932-tables-in-notebooks-whiteboard | comment Aug 13, 2026 | 2026-12-23 | "It will be incredible to get tables in notebooks and whiteboard" |
| layers: PARTIAL. Experimental, Pro only, notebooks, five layers | https://support.goodnotes.com/hc/en-us/articles/16536297803535--Apple-only-Organize-content-with-layers | not shown | 2026-12-23 | "Layers is an experimental feature. Available on Goodnotes Pro, but not during the Pro trial" |
| templates: YES (paid) | https://www.goodnotes.com/tools/whiteboard | not shown | 2026-12-23 | "Skip the setup and get to work with ready made layouts for meetings, mind maps or project planning" |
| real-time collaboration: YES incl. whiteboards (Pro) | https://support.goodnotes.com/hc/en-us/articles/13693350308751-Whiteboard | not shown | 2026-12-23 | "Whiteboards support real-time collaboration, including visible edits and laser pointer" |
| comments: YES | https://www.goodnotes.com/features/collaboration | not shown | 2026-12-23 | "Comments in Goodnotes let you and your collaborators respond directly on the page" |
| nested boards/backlinks: PARTIAL. Links to a page in any notebook/whiteboard; no nesting or backlinks documented | https://support.goodnotes.com/hc/en-us/articles/7353743248143-Create-external-and-internal-links | not shown | 2026-12-23 | "You can link to a specific page in the same or another notebook or whiteboard" |
| linking limit: cannot target a spot on a board | https://support.goodnotes.com/hc/en-us/articles/7353743248143-Create-external-and-internal-links | not shown | 2026-12-23 | "You cannot link to a specific section or location on a page or whiteboard" |
| linking limit: not from handwriting | https://support.goodnotes.com/hc/en-us/articles/7353743248143-Create-external-and-internal-links | not shown | 2026-12-23 | "Links can be added to typed text only" |
| web links: YES | https://support.goodnotes.com/hc/en-us/articles/7353743248143-Create-external-and-internal-links | not shown | 2026-12-23 | "Enter or paste a complete web address" |
| PDF import and annotation: YES | https://www.goodnotes.com/features/pdf-annotation | not shown | 2026-12-23 | "Handwrite, highlight and type directly on your PDFs with ease" |
| AI features: YES. Summaries, quizzes, math, image and diagram generation | https://www.goodnotes.com/ai | not shown | 2026-12-23 | "Turn ideas into diagrams, visual frameworks, and reusable templates" |
| version history: open request, 22 votes; no doc found | https://feedback.goodnotes.com/forums/191274-customer-suggestions-for-goodnotes-apple/suggestions/43145124-track-changes-made-and-view-previous-versions | not shown | 2026-12-23 | "allow users to see any previous saved versions of their document" |
| offline: YES on Android/Windows/Web per help page | https://support.goodnotes.com/hc/en-us/articles/7922907940367-Frequently-requested-features-for-Android-Windows-and-Web | not shown | 2026-12-23 | "Offline support is available on Android, Windows, and Web" |
| end-to-end encryption: unknown. Docs say "encrypted", not E2EE | https://support.goodnotes.com/hc/en-us/articles/10779870669711-Goodnotes-Cloud-FAQs-privacy-storage-and-data | not shown | 2026-12-23 | "Your data is securely stored and encrypted" |
| export formats (Apple): Goodnotes, PDF, image | https://support.goodnotes.com/hc/en-us/articles/7353742824975-Export-documents-or-pages | not shown | 2026-12-23 | "Goodnotes document - can only be opened in Goodnotes" |
| import formats (iOS): PDF, JPG/PNG, Word, PowerPoint, Goodnotes, CSV/TSV flashcards | https://support.goodnotes.com/hc/en-us/articles/7353717816463-Import-files-into-Goodnotes | not shown | 2026-12-23 | "Word (.doc, .docx) and PowerPoint (.ppt, .pptx) (iPadOS/iOS only)" |
| API/plugins: integrations only (calendars, storage, tasks); public API not found | https://www.goodnotes.com/integrations | not shown | 2026-12-23 | "Turn an action item in Goodnotes into a task in Asana" |

### Praise

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| US App Store: 4.7, ~477K ratings; Editors’ Choice | https://apps.apple.com/us/app/id1444383602?platform=ipad | not shown | 2026-12-23 | "477K Ratings" |
| Theme: Apple Pencil handwriting (US App Store review, 5★, v5.6.9, helpful votes 504/512) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1444383602/sortby=mosthelpful/json | 2020-10-17 | 2026-12-23 | "its perfect for hand writing notes" |
| Theme: study workflow (US App Store review, 5★, v6.3.1, helpful votes 8/8) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1444383602/sortby=mosthelpful/json | 2024-02-08 | 2026-12-23 | "Being able to take handwritten digital notes saved me so much time and frustration" |
| Demand signal: "Infinite Canvas" got 3,565 votes, then shipped | https://feedback.goodnotes.com/forums/191274-customer-suggestions-for-goodnotes-apple/suggestions/47479160-infinite-canvas | posted Nov 18, 2023 | 2026-12-23 | "3,565 votes" |
| Demand signal: "Mind Maps" 4,793 votes, marked completed | https://feedback.goodnotes.com/forums/191274-customer-suggestions-for-goodnotes-apple/suggestions/42627367-mind-maps | posted Feb 4, 2021 | 2026-12-23 | "4,793 votes" |
| Demand signal: "Link other notebooks" 890 votes, completed | https://feedback.goodnotes.com/forums/191274-customer-suggestions-for-goodnotes-apple/suggestions/48770363--hyperlinks-link-other-notebooks | posted Aug 23, 2024 | 2026-12-23 | "890 votes" |

### Complaints

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Top open request: more pens/markers, 6,731 votes | https://feedback.goodnotes.com/forums/191274-customer-suggestions-for-goodnotes-apple/suggestions/32436316-insert-new-pens-markers | posted Nov 30, 2017 | 2026-12-23 | "6,731 votes" |
| Tables: 5,457 votes, open | https://feedback.goodnotes.com/forums/191274-customer-suggestions-for-goodnotes-apple/suggestions/44822932-tables-in-notebooks-whiteboard | posted Feb 21, 2022 | 2026-12-23 | "5,457 votes" |
| Layers: 2,526 votes, open since 2013, now rolling out | https://feedback.goodnotes.com/forums/191274-customer-suggestions-for-goodnotes-apple/suggestions/3827377-layers | posted Apr 8, 2013 | 2026-12-23 | "2,526 votes" |
| Revert new floating toolbar: 663 votes | https://feedback.goodnotes.com/forums/191274-customer-suggestions-for-goodnotes-apple/suggestions/50579222--toolbar-make-the-new-floating-toolbar-optional | posted Oct 12, 2025 | 2026-12-23 | "663 votes" |
| Ink regression on new hardware (US App Store review, 3★, v7.0.52, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1444383602/sortby=mosthelpful/json | 2026-04-28 | 2026-12-23 | "The pen performance is not as good" |
| Phantom strokes (US App Store review, 2★, v7.2.0, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1444383602/sortby=mostrecent/json | 2026-12-19 | 2026-12-23 | "will start writing but my pencil is hovering just above the screen" |
| Buyers feel locked out by plan changes (US App Store review, 1★, v7.2.0, helpful votes 1/1) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1444383602/sortby=mostrecent/json | 2026-12-19 | 2026-12-23 | "now they have locked all my documents to view only" |
| Freezing (US App Store review, 1★, v7.2.2, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1444383602/sortby=mostrecent/json | 2026-12-21 | 2026-12-23 | "the app keeps freezing up mid work" |

Unknown / not found: voting/timer; frames; full version history; E2EE; public API; self-hosting; nested boards; backlinks.

## 3. Notability (Ginger Labs)

### Status and platforms

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Actively maintained; 16.16.2 released 21 Dec 2026 | https://support.gingerlabs.com/en-us/articles/16300041-latest-ios-app-updates | updated Dec 22, 2026 ("yesterday") | 2026-12-23 | "New in 16.16.2" |
| Infinite-canvas Whiteboard launched 16 Nov 2026 on iOS, Android, web, desktop | https://blog.notability.com/post/introducing-whiteboard-made-for-your-biggest-ideas | November 16, 2026 | 2026-12-23 | "Notability's Whiteboard is out on iOS, Android, web, and desktop today" |
| Platforms: iPad, iPhone, Mac, Android, Windows, web | https://notability.com/ | not shown | 2026-12-23 | "Also available for macOS, iOS, Android, and web" |

### Pricing and free tier

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Free Starter: 5 notes, all editing tools, 7-day version history | https://notability.com/pricing | not shown | 2026-12-23 | "5 free notes" |
| Yearly prices displayed under a 20%-off promotion: Lite USD 11.99 (list 14.99), Plus 15.99 (19.99), Pro 79.99 (99.99) | https://notability.com/pricing | not shown | 2026-12-23 | "Get 20% off all plans" |
| US App Store in-app prices: Lite 14.99, Plus 19.99, Pro 99.99 (periods not labelled in listing) | https://apps.apple.com/us/app/id360593530?platform=ipad | not shown | 2026-12-23 | "Notability Plus $19.99" |
| Classic one-time: USD 39.99 web, 49.99 App Store | https://support.gingerlabs.com/en-us/articles/16300007-notability-classic | updated this week | 2026-12-23 | "notability.com: $39.99" |
| Business USD 60 and Business Pro USD 180, per user per year | https://notability.com/pricing | not shown | 2026-12-23 | "/yr, per user" |
| Handwriting search/conversion is not in free tier | https://itunes.apple.com/lookup?id=360593530&country=us | not shown | 2026-12-23 | "Search your handwriting, typed notes, and PDFs (Classic, Plus, and Pro)" |

### Features

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| infinite canvas: YES, no stated size limit | https://support.gingerlabs.com/en-us/articles/18531368-getting-started-with-whiteboards | November 21, 2026 | 2026-12-23 | "There’s no size limit. Your whiteboard keeps growing as you add content" |
| infinite canvas: whiteboard and page notes cannot be converted into each other | https://support.gingerlabs.com/en-us/articles/18531368-getting-started-with-whiteboards | November 21, 2026 | 2026-12-23 | "A note is either a whiteboard or a regular note from the start" |
| infinite canvas on iPhone: help article (21 Nov) says no, but 16.16.1 added it | https://support.gingerlabs.com/en-us/articles/16300041-latest-ios-app-updates | not shown | 2026-12-23 | "Whiteboards come to iPhone, with Dot, Lined, and None backgrounds" |
| pen/Apple Pencil inking: YES. Pencil has pressure, tilt shading and texture | https://support.gingerlabs.com/en-us/articles/16300131-pencil | not shown | 2026-12-23 | "The Pencil has pressure sensitivity and texture" |
| pen tools: ink stabilisation added in 16.14 | https://support.gingerlabs.com/en-us/articles/16300041-latest-ios-app-updates | not shown | 2026-12-23 | "Introducing ink stabilization: smoother, steadier strokes with the pen, pencil, and highlighter" |
| shape recognition: YES | https://support.gingerlabs.com/en-us/articles/16300159-creating-and-styling-perfect-shapes | not shown | 2026-12-23 | "Draw a shape, then hold the stroke until the ink snaps into place" |
| handwriting search/conversion: YES, plus math to image/LaTeX | https://support.gingerlabs.com/en-us/articles/16300114-handwriting-and-math-conversion | not shown | 2026-12-23 | "You can search for handwriting across all of your notes or within a specific note" |
| connectors/diagrams: YES | https://blog.notability.com/post/introducing-whiteboard-made-for-your-biggest-ideas | November 16, 2026 | 2026-12-23 | "Draw an arrow from one shape to another and it stays attached to both" |
| sticky notes: YES on whiteboards | https://support.gingerlabs.com/en-us/articles/18531368-getting-started-with-whiteboards | November 21, 2026 | 2026-12-23 | "Stickies for quick ideas" |
| mind maps: PARTIAL. Marketed use of shapes/connectors; no automatic mind-map mode found | https://blog.notability.com/post/introducing-whiteboard-made-for-your-biggest-ideas | November 16, 2026 | 2026-12-23 | "a mind map can branch in every direction at once" |
| templates: YES | https://notability.com/pricing | not shown | 2026-12-23 | "Access to 20,000+ note-taking templates" |
| real-time collaboration: YES | https://support.gingerlabs.com/en-us/articles/16300019-live-collaboration | not shown | 2026-12-23 | "View or edit the same note in real time" |
| comments: YES | https://notability.com/pricing/compare | not shown | 2026-12-23 | "Comments" |
| PDF import and annotation: YES | https://notability.com/pricing | not shown | 2026-12-23 | "Add PDFs and docs directly into your notes" |
| AI features: YES | https://notability.com/ | not shown | 2026-12-23 | "AI-powered quizzes and flashcards" |
| API/plugins: read-only connection to Claude and ChatGPT | https://notability.com/pricing/compare | not shown | 2026-12-23 | "Use your notes in Claude & ChatGPT (read only)" |
| nested boards/backlinks: note-to-note links shown as a roadmap item; no nested boards found | https://portal.productboard.com/gingerlabs/1-notability/c/66-infinite-paper | not shown | 2026-12-23 | "Ability to link notes to one another" |
| version history: 7, 30 or 90 days by plan; restores as a copy | https://support.gingerlabs.com/en-us/articles/16300010-notability-cloud-version-history | not shown | 2026-12-23 | "restore previous versions of any note as a new copy" |
| offline: YES | https://support.gingerlabs.com/en-us/articles/16300035-notability-cloud-faq | updated this week | 2026-12-23 | "No. Edit offline, sync when you're back online" |
| export formats: PDF, Note, JPEG, PNG, NTB; whiteboards PDF or Notability file | https://support.gingerlabs.com/en-us/articles/16300163-sharing-notes | not shown | 2026-12-23 | "Choose from PDF, Note, JPEG, PNG, or NTB" |
| import formats: PDF, PowerPoint, spreadsheets, Markdown, images | https://support.gingerlabs.com/en-us/articles/16300142-importing-files | not shown | 2026-12-23 | "Import files from other apps like PDFs, PowerPoints, and spreadsheets" |
| tables: listed under "Actively considering" on the vendor roadmap | https://portal.productboard.com/gingerlabs/1-notability | not shown | 2026-12-23 | "Ability to make tables with rows and columns in a note" |
| search in scans/imported images (OCR): "Actively considering" | https://portal.productboard.com/gingerlabs/1-notability | not shown | 2026-12-23 | "Ability to search through text in images, etc." |

### Praise

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| US App Store: 4.8, ~469K ratings; Editors’ Choice | https://apps.apple.com/us/app/id360593530?platform=ipad | not shown | 2026-12-23 | "469K Ratings" |
| DIRECT FREEFORM COMPARISON: new whiteboard replaces Freeform for this user (US App Store review, 5★, v16.14.1, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=2/id=360593530/sortby=mostrecent/json | 2026-11-30 | 2026-12-23 | "I don’t need to use the horribly optimized Freeform app anymore" |
| Theme: Apple Pencil (US App Store review, 5★, v11.0.16, helpful votes 16/29) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=360593530/sortby=mosthelpful/json | 2022-03-25 | 2026-12-23 | "The Apple Pencil support is BEAUTIFUL!" |
| Theme: searchable handwriting plus audio (US App Store review, 5★, v16.2, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=360593530/sortby=mosthelpful/json | 2026-04-30 | 2026-12-23 | "years of text searchable, handwritten, typed, and audio recorded notes" |
| Infinite canvas sat on the public roadmap from Aug 2018 until Nov 2026 | https://portal.productboard.com/gingerlabs/1-notability/c/66-infinite-paper | August 2018 | 2026-12-23 | "expand horizontally and vertically and create without paper boundaries" |

### Complaints

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Data loss / iCloud sync (US App Store review, 1★, v16.16, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=360593530/sortby=mostrecent/json | 2026-12-09 | 2026-12-23 | "all my notes (over 1,000) have deleted" |
| Forced move to vendor cloud (US App Store review, 1★, v16.16.1, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=360593530/sortby=mostrecent/json | 2026-12-18 | 2026-12-23 | "Don’t force user to use Notability cloud version" |
| Toolbar obstructs writing (US App Store review, 1★, v16.16.1, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=360593530/sortby=mostrecent/json | 2026-12-18 | 2026-12-23 | "The color selector and pen selector is in the way" |
| Complexity creep (US App Store review, 1★, v16.16.1, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=360593530/sortby=mostrecent/json | 2026-12-14 | 2026-12-23 | "It was simple and elegant. Now it complicated and full of bugs" |

Unknown / not found: nested boards; backlinks; layers; frames/presentation; voting (a study timer exists in help); E2EE; public API; self-hosting. The plan comparison page loads feature names but its tick marks were not readable, so per-plan claims above rely on other pages.

## 4. Milanote

### Status and platforms

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Actively maintained; release notes dated 22 Dec 2026 | https://milanote.com/releases | 22 Dec 2026 | 2026-12-23 | "22nd December, 2026" |
| Desktop and phone apps besides web | https://milanote.com/ | not shown | 2026-12-23 | "capture quick thoughts and ideas on the go with Milanote’s mobile apps" |
| iPad app | https://help.milanote.com/en/articles/6280198-milanote-ipad-app | June 24, 2024 | 2026-12-23 | "Get the full Milanote experience on your iPad" |

### Pricing and free tier

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Free: 100 notes, images or links; 10 uploads; unlimited shared boards; no time limit | https://milanote.com/plans | not shown | 2026-12-23 | "100 notes, images or links" |
| Pay per person: USD 9.99/month billed annually, or 12.50 monthly | https://milanote.com/plans | not shown | 2026-12-23 | "or $12.50 billed monthly" |
| Team: USD 49/month billed annually, flat for up to 10 people | https://milanote.com/plans | not shown | 2026-12-23 | "$49/ month" |
| US App Store: Professional Monthly 12.49, Annual 119.99 | https://apps.apple.com/us/app/id1433852790?platform=ipad | not shown | 2026-12-23 | "Professional Annual $119.99" |

### Features

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| infinite canvas: YES (vendor marketing) | https://milanote.com/product/online-whiteboard | not shown | 2026-12-23 | "side-by-side on an infinite virtual canvas" |
| pen/Apple Pencil inking: BASIC. Freehand on board, Sketch card, or image | https://help.milanote.com/en/articles/5537688-drawing | June 24, 2024 | 2026-12-23 | "You can draw with your mouse, stylus, or Apple Pencil on an iPad" |
| pen tools: described by vendor as a simple set | https://help.milanote.com/en/articles/5537688-drawing | June 24, 2024 | 2026-12-23 | "a simple set of tools at the bottom of the screen" |
| nested boards/backlinks: YES nested boards; permissions inherit | https://help.milanote.com/en/articles/9860073-nesting-boards | November 18, 2024 | 2026-12-23 | "boards can be placed inside of one another" |
| nested boards: breadcrumb navigation shows path | https://help.milanote.com/en/articles/9860073-nesting-boards | November 18, 2024 | 2026-12-23 | "It shows the list of boards you navigated through to get to your current board" |
| linking: shortcuts (aliases) let one board appear in several places | https://help.milanote.com/en/articles/2110465-create-a-shortcut-to-a-board | June 25, 2024 | 2026-12-23 | "You can create quick links between boards to make it easier to navigate around" |
| linking: synced notes across boards | https://help.milanote.com/en/articles/5147264-synced-notes | June 24, 2024 | 2026-12-23 | "When you update one note, the other will update too" |
| backlinks: open request, 442 votes | https://poll.milanote.com/tabs/1-all-platforms | not shown | 2026-12-23 | "follow those links and see backlinks to a board" |
| shapes: open request, 877 votes (highest on All Platforms tab) | https://poll.milanote.com/tabs/1-all-platforms | not shown | 2026-12-23 | "A palette of common vector shapes (circles, triangles etc) which could be added to boards" |
| connectors/diagrams: PARTIAL. Lines attach to cards, with labels and curves | https://help.milanote.com/en/articles/111391-lines | June 24, 2024 | 2026-12-23 | "Lines are a fast way to map out steps in a process" |
| mind maps: PARTIAL. Marketed use case with templates | https://milanote.com/product/mind-mapping | not shown | 2026-12-23 | "Bring your ideas to life using Milanote's mind mapping tool" |
| tables: YES with formulas; mobile editing since 27 Oct 2026 (help article still says no) | https://milanote.com/releases | 27 Oct 2026 | 2026-12-23 | "You can now edit tables on mobile" |
| frames/scenes/presentation: YES, presentation mode | https://help.milanote.com/en/articles/6815489-presentation-mode | June 25, 2024 | 2026-12-23 | "It hides all the editing tools and goes full-screen" |
| templates: YES, built-in and custom | https://help.milanote.com/en/articles/1945249-custom-templates | June 25, 2024 | 2026-12-23 | "Alongside Milanote's library of pre-made templates, you can create your own custom templates" |
| real-time collaboration: YES, on free plan too | https://help.milanote.com/en/articles/425042-collaborating-in-real-time | June 24, 2024 | 2026-12-23 | "You don't have to be on a Pro plan to collaborate in real-time" |
| comments: YES, with replies, mentions and reactions | https://help.milanote.com/en/articles/10684379-comments | April 30, 2025 | 2026-12-23 | "You can attach a comment to a note, image, or other card" |
| web links/embeds: YES, plus web clipper | https://help.milanote.com/en/articles/1722065-links | not shown | 2026-12-23 | "When you paste a link, Milanote displays a preview image and description" |
| image tools: YES. Background removal: 100/month Pro, 20/month free | https://milanote.com/releases | 25 Aug 2026 | 2026-12-23 | "Pro users get 100/month, Free users get 20/month" |
| AI features: text-generation integration is an open request (462 votes) | https://poll.milanote.com/tabs/1-all-platforms | not shown | 2026-12-23 | "Integrate text generation AI" |
| API/plugins: public API is an open request (507 votes); MCP server in progress (151 votes) | https://poll.milanote.com/tabs/1-all-platforms | not shown | 2026-12-23 | "Connect Milanote to other apps, import content automatically etc." |
| search: YES, all boards | https://help.milanote.com/en/articles/1116205-search | June 25, 2024 | 2026-12-23 | "You can instantly search your current board and the contents of every other board" |
| version history: open request (317 votes); trash keeps items 3 months | https://poll.milanote.com/tabs/1-all-platforms | not shown | 2026-12-23 | "See the evolution/timeline of a board, revert to a previous state etc." |
| offline: NO editing offline today; "Up next" (1,041 votes, posted Dec 2020) | https://poll.milanote.com/tabs/2-planned | posted December 2020 | 2026-12-23 | "For situations where an internet connection isn't available (or isn't reliable)" |
| encryption: at rest and in transit; E2EE not mentioned (unknown). Keys held by providers | https://help.milanote.com/en/articles/382480-security-practices-at-milanote | not shown | 2026-12-23 | "The encryption keys are managed by our database storage providers" |
| export formats: PDF, PNG, Word, Markdown, plain text, ZIP | https://help.milanote.com/en/articles/111395-exporting-your-work | June 25, 2024 | 2026-12-23 | "PDF Standard, PDF Large, PNG, Word, Markdown, Plain text" |
| import formats: images, PDF, Office, Adobe, video, audio as files | https://help.milanote.com/en/articles/1159010-what-kind-of-files-can-i-upload | June 24, 2024 | 2026-12-23 | "A full list of files supported by Milanote" |
| API/plugins: MCP server "In progress", 151 votes | https://poll.milanote.com/ | not shown | 2026-12-23 | "An easy way to connect third-party AI tools to Milanote" |

### Praise

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| US App Store: 4.7, 4,304 ratings | https://apps.apple.com/us/app/id1433852790?platform=ipad | not shown | 2026-12-23 | "4.3K Ratings" |
| Theme: boards within boards (US App Store review, 4★, v3.18.10, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1433852790/sortby=mosthelpful/json | 2025-05-20 | 2026-12-23 | "I like the ability to creat boards within boards so I can really label and sort each project" |
| Theme: nesting (US App Store review, 5★, v3.4.7, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1433852790/sortby=mosthelpful/json | 2022-11-22 | 2026-12-23 | "You can nest boards to your heart’s content!" |
| Theme: nested boards as layered files (US App Store review, 5★, v3.18.111, helpful votes 1/1) | https://itunes.apple.com/us/rss/customerreviews/page=2/id=1433852790/sortby=mosthelpful/json | 2026-06-28 | 2026-12-23 | "put boards inside other boards like layered files" |
| Theme: simple visual organisation (US App Store review, 5★, v3.17.15, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1433852790/sortby=mosthelpful/json | 2025-01-04 | 2026-12-23 | "Milanote is like a whiteboard but with the best organizing and categorization tools" |

### Complaints

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Offline editing: 1,041 votes, plus 540 for read-only offline browsing | https://poll.milanote.com/tabs/2-planned | posted December 2020 | 2026-12-23 | "1041" |
| No offline (US App Store review, 1★, v3.18.72, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1433852790/sortby=mostrecent/json | 2026-01-31 | 2026-12-23 | "You will not have any of your notes if you are not connected to the internet" |
| Free limit (US App Store review, 1★, v3.18.98, helpful votes 2/2) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1433852790/sortby=mostrecent/json | 2026-05-08 | 2026-12-23 | "100 images in total" |
| Pencil drops strokes on iPad (US App Store review, 2★, v3.18.81, helpful votes 1/1) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1433852790/sortby=mostrecent/json | 2026-03-15 | 2026-12-23 | "It skips every other stroke unless I wait 2 seconds between which makes it unusable" |
| Palm rejection (US App Store review, 4★, v3.18.7, helpful votes 1/1) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1433852790/sortby=mosthelpful/json | 2025-05-09 | 2026-12-23 | "Anytime anything touches my screen when im drawing with it, the drawing tool cuts out" |
| Mobile weaker than desktop (US App Store review, 2★, v3.18.82, helpful votes 1/1) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1433852790/sortby=mosthelpful/json | 2026-03-18 | 2026-12-23 | "Desktop works as expected, App does not" |

Unknown / not found: shape recognition (no shape tool at all: 877-vote request); handwriting search/conversion; layers; voting/timer; E2EE; self-hosting; PDF annotation.

## 5. Heptabase

### Status and platforms

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Actively maintained; v1.120.1 dated 22 Dec 2026 | https://wiki.heptabase.com/changelog | December 22, 2026 | 2026-12-23 | "v1.120.1 December 22, 2026" |
| Downloads offered: Mac, Windows, Linux, iOS, Android | https://heptabase.com/pricing | not shown | 2026-12-23 | "Mac (Apple Silicon)" |
| Handwriting runs on desktop, web, iPhone and iPad | https://wiki.heptabase.com/changelog | December 21, 2026 | 2026-12-23 | "Handwriting is available on desktop, web, iPhone, and iPad" |

### Pricing and free tier

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| No self-serve free tier; free seat only by invitation from a payer | https://support.heptabase.com/en/articles/10519305-does-heptabase-offer-a-free-plan | November 4, 2026 | 2026-12-23 | "Heptabase only offers a free plan through collaboration" |
| Pro USD 11.99 monthly or 107.88/year; Premium 23.99 or 215.88; Premium+ 71.99 or 647.88; before tax; per-user basis not stated | https://support.heptabase.com/en/articles/12990121-plans-and-pricing | November 4, 2026 | 2026-12-23 | "Pro $11.99 $107.88" |
| 7-day trial | https://support.heptabase.com/en/articles/12990121-plans-and-pricing | November 4, 2026 | 2026-12-23 | "The subscription trial lasts seven days" |
| After lapse: read and export only | https://support.heptabase.com/en/articles/10364273-what-happens-to-my-notes-after-my-subscription-or-free-trial-ends | September 22, 2026 | 2026-12-23 | "You can still access and export all your content in Heptabase indefinitely" |

### Features

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| infinite canvas: YES | https://wiki.heptabase.com/fundamental-elements | not shown | 2026-12-23 | "Consider it as an unlimited desktop for placing cards" |
| pen/Apple Pencil inking: NEW. Shipped 21 Dec 2026, two days before access | https://wiki.heptabase.com/changelog | December 21, 2026 | 2026-12-23 | "You can now write and draw directly on PDFs and whiteboards, as well as in note cards and journals" |
| nested boards/backlinks: YES sub-whiteboards | https://wiki.heptabase.com/fundamental-elements | not shown | 2026-12-23 | "you can create sub-whiteboards for researching subtopics under the main topic" |
| nested boards/backlinks: YES block-level backlinks | https://wiki.heptabase.com/fundamental-elements | not shown | 2026-12-23 | "you can see all the block-level backlinks in the info section of the card" |
| linking: same card can sit on many boards | https://wiki.heptabase.com/fundamental-elements | not shown | 2026-12-23 | "Whiteboards do not own cards" |
| nested boards: preview of sub-board contents on parent | https://wiki.heptabase.com/roadmap | 2026/11/03 | 2026-12-23 | "Whiteboard: Sub-whiteboard preview mode" |
| mind maps: YES, native | https://wiki.heptabase.com/fundamental-elements | not shown | 2026-12-23 | "creating mind maps to quickly brainstorm and clarify your thinking" |
| connectors/diagrams: YES; shape elements added 20 Nov 2026 | https://wiki.heptabase.com/roadmap | 2026/11/20 | 2026-12-23 | "Whiteboard: Shape elements" |
| tables: YES, in cards and tag databases | https://wiki.heptabase.com/roadmap | 2026/08/27 | 2026-12-23 | "Editor: Merge, split, and add color to selected table cells" |
| frames/scenes/presentation: PARTIAL. Sections group objects; presentation mode not found | https://wiki.heptabase.com/fundamental-elements | not shown | 2026-12-23 | "creating sections to group whiteboard objects" |
| templates: YES for editor content | https://wiki.heptabase.com/roadmap | 2026/3/18 | 2026-12-23 | "Mobile App: Editor Template" |
| real-time collaboration: YES, four permission levels | https://wiki.heptabase.com/collaborate-and-discuss-with-others | not shown | 2026-12-23 | "Heptabase supports four collaboration permissions for whiteboards" |
| comments: PARTIAL. Per-whiteboard chat | https://wiki.heptabase.com/roadmap | 2025/06/25 | 2026-12-23 | "Chat: Chat with collaborators and extract messages on a whiteboard" |
| PDF import and annotation: YES; mobile since May 2026 | https://wiki.heptabase.com/roadmap | 2026/5/4 | 2026-12-23 | "Mobile App: PDF highlight and annotation" |
| AI features: YES. Agent, tutor, OCR | https://heptabase.com/pricing | not shown | 2026-12-23 | "AI agent (Gemini models only)" |
| API/plugins: MCP, CLI, ChatGPT/Claude plugins | https://heptabase.com/pricing | not shown | 2026-12-23 | "MCP & CLI" |
| search: YES incl. semantic | https://support.heptabase.com/en/articles/10448141-is-my-data-safe-in-heptabase | November 4, 2026 | 2026-12-23 | "Turbopuffer is used for AI semantic/hybrid search" |
| version history: YES, 60 days | https://support.heptabase.com/en/articles/10448124-restore-from-version-history | November 4, 2026 | 2026-12-23 | "We keep 60 days of version history" |
| offline: YES on desktop (local database) | https://support.heptabase.com/en/articles/10448141-is-my-data-safe-in-heptabase | November 4, 2026 | 2026-12-23 | "The desktop app stores data in a local database for offline use" |
| end-to-end encryption: NO | https://support.heptabase.com/en/articles/10448141-is-my-data-safe-in-heptabase | November 4, 2026 | 2026-12-23 | "Encryption in transit and server-side encryption at rest are different from end-to-end encryption" |
| export formats: Markdown plus JSON backup; whiteboard as image; layout may not survive elsewhere | https://support.heptabase.com/en/articles/10364279-business-sustainability-and-data-portability | November 4, 2026 | 2026-12-23 | "export all notes as Markdown files" |
| import formats: md, txt, docx, Notion, Obsidian, Roam, Logseq | https://support.heptabase.com/en/articles/10447948-import-notes-from-other-apps | November 4, 2026 | 2026-12-23 | "You can import Markdown (.md), plain text (.txt), and Word (.docx) files" |
| self-hosting: not offered; vendor promises to open-source if it shuts down | https://support.heptabase.com/en/articles/10364279-business-sustainability-and-data-portability | November 4, 2026 | 2026-12-23 | "we would open-source Heptabase and maintain it together with the user community" |

### Praise

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| US App Store: 4.3 from only 73 ratings; Google Play 3.7 | https://apps.apple.com/us/app/id6445801508?platform=ipad | not shown | 2026-12-23 | "73 Ratings" |
| Theme: visual second brain (US App Store review, 5★, v1.2.3, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=6445801508/sortby=mosthelpful/json | 2023-09-15 | 2026-12-23 | "helping me organize the info and develop a logical knowledge-net" |
| Theme: whiteboard plus journal (US App Store review, 5★, v1.17.1, helpful votes 1/1) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=6445801508/sortby=mosthelpful/json | 2024-06-25 | 2026-12-23 | "the journal + notion features does wonders for mental clarity/brain dumping" |
| Theme: visual overview (DE App Store review, 5★, v1.30.1) | https://itunes.apple.com/de/rss/customerreviews/page=1/id=6445801508/sortby=mostrecent/json | 2025-09-16 | 2026-12-23 | "you can visualize viewing it like a map of your brain" |
| Mobile app improved (GB App Store review, 5★, v1.26.2) | https://itunes.apple.com/gb/rss/customerreviews/page=1/id=6445801508/sortby=mostrecent/json | 2025-02-20 | 2026-12-23 | "have really made the app a proper mobile version of Heptabase" |

### Complaints

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| iPad historically weak (2023; pre-dates 2024-26 fixes) (US App Store review, 2★, v1.10.1, helpful votes 2/3) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=6445801508/sortby=mosthelpful/json | 2023-11-26 | 2026-12-23 | "I am unable to do so until I am capable of doing any real work on my iPad" |
| iPad PDF annotation missing (2024; since shipped) (US App Store review, 1★, v1.17.1, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=6445801508/sortby=mosthelpful/json | 2024-07-01 | 2026-12-23 | "PDF annotation is the main feature that differentiates them" |
| PDF annotation still failing (DE App Store review, 1★, v1.32.6) | https://itunes.apple.com/de/rss/customerreviews/page=1/id=6445801508/sortby=mostrecent/json | 2026-01-23 | 2026-12-23 | "I was not able to annotate anything within the PDF once it was opened" |
| Hard to cancel from mobile (US App Store review, 1★, v1.44.0, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=6445801508/sortby=mosthelpful/json | 2026-12-04 | 2026-12-23 | "This company makes it so impossible to cancel your subscription" |

Unknown / not found: handwriting search/conversion for the new ink; ink recognition of shapes; layers; voting/timer; presentation mode; offline behaviour on iPad; self-hosting.

## 6. Scrintal

### Status and platforms

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Still sold | https://scrintal.com/pricing | not shown | 2026-12-23 | "Unlimited docs & boards" |
| MOMENTUM FLAG: newest dated blog post found is 20 Aug 2025; site banners push sister product Gobu | https://scrintal.com/blog/new-features-faq-on-scrintal-and-gobu | 2025-08-20 | 2026-12-23 | "Don't worry. Scrintal is not going anywhere." |
| Gobu shares Scrintal's engine but drops backlinks | https://scrintal.gitbook.io/scrintal-support-docs/what-is-gobu.md | not shown | 2026-12-23 | "Gobu doesn't include backlinks between docs" |
| Platforms: web app; no dedicated mobile/iPad app, runs in tablet browser | https://scrintal.com/comparisons/heptabase-alternative | not shown | 2026-12-23 | "while we currently don't have a dedicated mobile app, Scrintal is fully operational on both phones and tablets" |

### Pricing and free tier

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Pro USD 9/month, billed annually; per-user basis and month-to-month option not stated | https://scrintal.com/pricing | not shown | 2026-12-23 | "$9 /month billed annually" |
| No free tier listed and no open trial; 14-day trial by user invite | https://scrintal.gitbook.io/scrintal-support-docs/faq/before-subscribing | not shown | 2026-12-23 | "we do not offer a direct trial program" |
| 30% student discount | https://scrintal.gitbook.io/scrintal-support-docs/faq/before-subscribing | not shown | 2026-12-23 | "Scrintal offers a 30% student discount" |

### Features

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| infinite canvas: YES | https://scrintal.gitbook.io/scrintal-support-docs/basics/interactive-blocks.md | not shown | 2026-12-23 | "blank, infinite canvases" |
| pen/Apple Pencil inking: only a marketing line about tablets; no drawing tool found in docs | https://scrintal.com/comparisons/heptabase-alternative | not shown | 2026-12-23 | "Scrintal can be easily used on tablets with a pencil" |
| nested boards/backlinks: YES boards in boards | https://scrintal.gitbook.io/scrintal-support-docs/advanced-features.md | not shown | 2026-12-23 | "Boards can be embedded in other boards" |
| nested boards/backlinks: YES bi-directional links | https://scrintal.gitbook.io/scrintal-support-docs/working-with-links-and-connectors.md | not shown | 2026-12-23 | "Links are bi-directional connections between items in your library" |
| connectors/diagrams: YES, board-local | https://scrintal.gitbook.io/scrintal-support-docs/working-with-links-and-connectors.md | not shown | 2026-12-23 | "Connectors are visual lines that link items on a board" |
| templates: YES (Kanban, Cornell, matrix, planners) | https://scrintal.gitbook.io/scrintal-support-docs/templates.md | not shown | 2026-12-23 | "Prioritization Matrix" |
| real-time collaboration: YES | https://scrintal.com/pricing | not shown | 2026-12-23 | "Real-time collaboration" |
| web links/embeds: YES | https://scrintal.com/comparisons/heptabase-alternative | not shown | 2026-12-23 | "You can embed any media in docs or blocks" |
| AI features: in separate product Gobu, credit-based | https://scrintal.gitbook.io/scrintal-support-docs/what-is-gobu.md | not shown | 2026-12-23 | "Each PDF analysis in Gobu costs 1 credit" |
| offline: YES per vendor marketing | https://scrintal.com/comparisons/heptabase-alternative | not shown | 2026-12-23 | "Scrintal supports offline work and syncs when the internet connection returns" |
| export formats: Markdown, PDF | https://scrintal.gitbook.io/scrintal-support-docs/faq/before-subscribing | not shown | 2026-12-23 | "You can download your entire archive as Markdown files" |
| import formats: Markdown | https://scrintal.gitbook.io/scrintal-support-docs/basics/import-and-export-markdown-and-pdf.md | not shown | 2026-12-23 | "Import Markdown Files" |

### Praise

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Independent user (2023): structured a literature review | https://www.knowledgeecology.me/thoughts-on-scrintal-for-structuring-and-writing-notes | 2023-04-22 | 2026-12-23 | "I literally created my whole literature review structure with it" |
| Independent blogger (Jul 2025) on the canvas update | https://medium.com/@danielasgharian/scrintals-crossroads-innovation-communication-and-the-cost-of-divided-focus-beafe333fe1c | 2025-07-16 | 2026-12-23 | "it was one of the most exciting updates I have seen in the productivity space" |
| AlternativeTo user (2022): visual linked notes | https://alternativeto.net/software/scrintal/about/ | Apr 13, 2022 | 2026-12-23 | "Scrintal puts a new spin on PKMs with bi-directional linking" |
| Weak signal: AlternativeTo shows 16 likes; site excludes several 5★ reviews from new accounts | https://alternativeto.net/software/scrintal/about/ | not shown | 2026-12-23 | "Review from a new or low-activity account — shown here, but not counted in the app rating" |
| Caution: one 5★ AlternativeTo review is by "furkan3ayraktar"; co-founder is Furkan Bayraktar [INFERENCE: likely vendor-affiliated] | https://alternativeto.net/software/scrintal/about/ | Apr 1, 2022 | 2026-12-23 | "furkan3ayraktar" |

### Complaints

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Slowness, quoted by the vendor itself | https://scrintal.com/blog/scrintals-major-performance-overhaul-is-out | 2024-05-02 | 2026-12-23 | "Scrintal is slow!" |
| No mobile app; focus split with Gobu | https://medium.com/@danielasgharian/scrintals-crossroads-innovation-communication-and-the-cost-of-divided-focus-beafe333fe1c | 2025-07-16 | 2026-12-23 | "We still don't have a mobile app" |
| Less suited to long-form writing | https://www.knowledgeecology.me/thoughts-on-scrintal-for-structuring-and-writing-notes | 2023-04-22 | 2026-12-23 | "I don't think it is built for long form content as much" |

Unknown / not found: any drawing tool; shape recognition; handwriting; layers; sticky notes; tables; comments; voting/timer; presentation; version history; E2EE; public API; self-hosting; PDF annotation; App Store app (none found in US store search).

## 7. Muse, now Allume (Milestone Made)

### Status and platforms

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| RENAMED: Muse became Allume with v4.0 (11 Jun 2026) | https://allume.com/updates | Jun 11th, 2026 | 2026-12-23 | "Muse is now Allume" |
| Reason: Muse name and trademarks were sold | https://allume.com/allume-faq | not shown | 2026-12-23 | "An opportunity came up regarding the Muse name and trademarks. These have now been sold" |
| Run by one person, Adam Wulf; latest version 4.0.2 (30 Jun 2026) | https://allume.com/allume-faq | not shown | 2026-12-23 | "The company and app are still run by Adam Wulf" |
| Platforms: iPad, iPhone, Mac, Vision Pro | https://allume.com/vs-freeform | not shown | 2026-12-23 | "Allume runs on Mac, iPad, iPhone, and Apple Vision Pro" |

### Pricing and free tier

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Free: 2 workspaces, 100 cards per workspace, small board size, 1 collaborator | https://museapp.com/ | not shown | 2026-12-23 | "100 cards per workspace" |
| Unlimited: USD 9.99/month or 99.99/year | https://museapp.com/ | not shown | 2026-12-23 | "$9.99/month $99.99/year" |
| Also in Setapp at USD 14.99/month (bundle; Mac required) | https://museapp.com/ | not shown | 2026-12-23 | "Mac device is required for Setapp; iPad and iPhone are optional" |

### Features

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| nested boards/backlinks: YES, the core idea | https://museapp.com/ | not shown | 2026-12-23 | "Each Allume board is like a whiteboard that can hold even more whiteboards" |
| nested boards: pinch in/out to move between levels (vendor-selected user quote) | https://allume.com/vs-freeform | not shown | 2026-12-23 | "I can zoom in here, work on this, zoom out" |
| linking: linked cards are live copies in several places, with location switching instead of backlinks | https://allume.com/memos/2022-09-linked-cards/ | Sep 1, 2022 | 2026-12-23 | "Any changes you make to one linked card will be reflected on all others" |
| infinite canvas: PARTIAL by design. Boards are bounded ("small"/"huge"); no free zoom | https://museapp.com/ | not shown | 2026-12-23 | "Endless canvas zooming or rotation? Nay" |
| pen/Apple Pencil inking: BASIC by design | https://museapp.com/ | not shown | 2026-12-23 | "Drawing brushes? No" |
| pen tools: stroke eraser, tape and ink smoothing gated to Backstage Pass | https://allume.com/updates | Jun 30th, 2026 | 2026-12-23 | "Backstage Pass members can now turn on Custom Ink Smoothing for an iPad-tuned pen feel" |
| connectors/diagrams: PARTIAL, card connections | https://museapp.com/ | not shown | 2026-12-23 | "Create connections between cards" |
| PDF import and annotation: YES, with linked excerpts | https://allume.com/vs-freeform | not shown | 2026-12-23 | "pull quotes into cards with source links" |
| web links/embeds: links and YouTube thumbnails, no embeds documented | https://allume.com/updates | Feb 22nd, 2026 | 2026-12-23 | "Paste YouTube URLs to automatically import video thumbnails as image cards" |
| search: YES, incl. text inside images, on device | https://allume.com/updates | Jun 11th, 2026 | 2026-12-23 | "Board search now finds image cards by the text inside them, with images scanned privately on-device" |
| real-time collaboration and comments: YES | https://museapp.com/ | not shown | 2026-12-23 | "live cursors, comments, following, and templates" |
| AI features / API: Mac-only MCP server and CLI, off by default | https://allume.com/memos/2026-07-allume-v4/ | May 2, 2026 | 2026-12-23 | "By default, the MCP and CLI are both turned off" |
| offline: YES | https://allume.com/vs-freeform | not shown | 2026-12-23 | "not degraded mode, full functionality" |
| export formats: PDF, PNG; CLI export; shared board bundle (.allume) | https://museapp.com/ | not shown | 2026-12-23 | "Export boards as PDFs or PNGs" |
| item locking: NO per vendor | https://allume.com/vs-freeform | not shown | 2026-12-23 | "Item locking ❌ Not available ✅ Supported" |
| VENDOR MARKETING vs Freeform: claims Freeform lacks nesting, card linking and full search, and slows at ~12 screens. Not independently verified here | https://allume.com/vs-freeform | not shown | 2026-12-23 | "when your mind needs more space than one whiteboard" |

### Praise

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| US App Store: 4.6, 340 ratings; Editors’ Choice; App of the Day Oct 2025 | https://apps.apple.com/us/app/id1501563902?platform=ipad | not shown | 2026-12-23 | "340 Ratings" |
| Setapp: 92% from 219 ratings | https://setapp.com/apps/allume/customer-reviews | not shown | 2026-12-23 | "92% • 219 ratings" |
| Theme: nested boards vs Miro (GB App Store review, 5★, v3.3.14) | https://itunes.apple.com/gb/rss/customerreviews/page=1/id=1501563902/sortby=mostrecent/json | 2025-05-17 | 2026-12-23 | "I absolutely love the nested boards and quick navigation" |
| Theme: many boards in one place (AU App Store review, 5★, v3.3.14) | https://itunes.apple.com/au/rss/customerreviews/page=1/id=1501563902/sortby=mostrecent/json | 2025-05-16 | 2026-12-23 | "uncomplicated multiverse of whiteboards is perfect for organising multiple projects" |
| Theme: nesting and linking (Setapp, v4.0) | https://setapp.com/apps/allume/customer-reviews | Jun 24, 2026 | 2026-12-23 | "the nested board structure and linking are very good" |
| DIRECT FREEFORM COMPARISON (Setapp) | https://setapp.com/apps/allume/customer-reviews | May 29, 2025 | 2026-12-23 | "A little more depth with boards (like internal folders) compared to freeform by apple" |
| v4 restored the feel for a lapsed user (DE App Store review, 5★, v4.0) | https://itunes.apple.com/de/rss/customerreviews/page=1/id=1501563902/sortby=mostrecent/json | 2026-06-18 | 2026-12-23 | "Everything that once made Muse a great and unique App seem to be restored" |

### Complaints

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Price (US App Store review, 4★, v1.6.0, helpful votes 4/5) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1501563902/sortby=mostrecent/json | 2021-04-20 | 2026-12-23 | "$99 per year is too much" |
| No zoom out over a board (US App Store review, 4★, v1.6.0, helpful votes 4/5) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1501563902/sortby=mostrecent/json | 2021-04-20 | 2026-12-23 | "Why cant I zoom in and out so i can see all the contents of a board?" |
| Nesting praised, Pencil detection criticised (French; left-handers) (FR App Store review, 3★, v4.0.2) | https://itunes.apple.com/fr/rss/customerreviews/page=1/id=1501563902/sortby=mostrecent/json | 2026-10-10 | 2026-12-23 | "mauvaise détection du Pencil notamment pour les gauchers" |
| Clunky drag and drop (CA App Store review, 2★, v3.5.2) | https://itunes.apple.com/ca/rss/customerreviews/page=1/id=1501563902/sortby=mostrecent/json | 2026-04-18 | 2026-12-23 | "I spent 5-10 mins just trying to put a photo from the inbox onto a board" |
| Search unreliable after moves (German) (DE App Store review, 3★, v4.0.2) | https://itunes.apple.com/de/rss/customerreviews/page=1/id=1501563902/sortby=mostrecent/json | 2026-09-29 | 2026-12-23 | "insbesondere nach Verschieben zwischen Boards" |
| iPhone app cannot view boards | https://setapp.com/apps/allume/customer-reviews | Jun 24, 2026 | 2026-12-23 | "the iPhone app is completely useless" |

Unknown / not found: shape recognition; handwriting search/conversion; mind-map mode; sticky notes; tables; layers; voting/timer; version history; E2EE (privacy page has no mention); self-hosting. Recent US App Store reviews: the US feed only returned reviews up to May 2022, so 2023-26 evidence comes from GB/CA/AU/DE/FR feeds and Setapp.

## 8. Endless Paper (Epiphanie)

### Status and platforms

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Actively maintained; 2.2.1 released 17 Dec 2026 | https://itunes.apple.com/lookup?id=1294105620&country=us | 2026-12-17 | 2026-12-23 | ""version": "2.2.1"" |
| Platforms: iPad only; iPhone "planned" | https://www.endlesspaper.app/manual/ | not shown | 2026-12-23 | "We are planning on offering an iPhone support in the future" |

### Pricing and free tier

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| US store: Premium 5.99/month or 29.99/year; Pro 99.99/year. Vendor page gives no figures | https://apps.apple.com/us/app/id1294105620?platform=ipad | not shown | 2026-12-23 | "Premium Yearly $29.99" |
| Regional pricing note | https://www.endlesspaper.app/pricing/ | not shown | 2026-12-23 | "The different plans’ prices vary depending on market" |
| Free tier cannot create a canvas (user reports; exact limits not published) (US App Store review, 1★, v2.2.0, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1294105620/sortby=mosthelpful/json | 2026-12-17 | 2026-12-23 | "You can’t draw for free on this app" |
| Lapsed subscription means read-only canvases | https://www.endlesspaper.app/pricing/ | not shown | 2026-12-23 | "once your subscription ends, the app switches to read-only mode" |
| Was a one-time purchase before 2.0; legacy buyers keep old features | https://www.endlesspaper.app/pricing/ | not shown | 2026-12-23 | "If you bought Endless Paper as a one-time purchase, you continue to enjoy full access" |

### Features

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| infinite canvas: YES, infinite zoom; vector rendering at 120fps (vendor claim) | https://www.endlesspaper.app/ | not shown | 2026-12-23 | "even with millions of strokes simultaneously on screen" |
| pen/Apple Pencil inking: YES, four brushes | https://www.endlesspaper.app/manual/ | not shown | 2026-12-23 | "There are 4 types of brushes in Endless Paper" |
| pen tools: lock stroke thickness across zoom levels | https://www.endlesspaper.app/manual/ | not shown | 2026-12-23 | "Your stroke will stay the same whatever you do!" |
| pen tools: Pencil Pro squeeze and double-tap | https://www.endlesspaper.app/manual/ | not shown | 2026-12-23 | "squeeze functionality is only compatible with the Apple Pencil Pro" |
| shape recognition: not documented; ruler for straight lines | https://www.endlesspaper.app/manual/ | not shown | 2026-12-23 | "you can use the ruler to turn your strokes into straight lines" |
| layers: YES, four fixed | https://www.endlesspaper.app/manual/ | not shown | 2026-12-23 | "There are four different layers that you can choose from" |
| frames/scenes/presentation: YES. Bookmarks become slides; video export | https://www.endlesspaper.app/manual/ | not shown | 2026-12-23 | "bookmarks designed to be used as slides" |
| nested boards/backlinks: PARTIAL. No nesting; bookmarks with internal links on one infinite canvas | https://www.endlesspaper.app/manual/ | not shown | 2026-12-23 | "internal bookmark links" |
| web links/embeds: links yes; canvas publishes as an embeddable site | https://www.endlesspaper.app/webxp/ | not shown | 2026-12-23 | "A webxp can be shared as is or be embedded in your own website" |
| real-time collaboration: NO co-editing documented; view-only live broadcast | https://itunes.apple.com/lookup?id=1294105620&country=us | app v2.2.1 | 2026-12-23 | "Broadcast a live view of your canvas to the web" |
| PDF import and annotation: YES, up to 2048 pages | https://www.endlesspaper.app/manual/ | not shown | 2026-12-23 | "Endless Paper supports PDF files with up to 2048 pages!" |
| image tools: YES, vectorise pictures | https://www.endlesspaper.app/manual/ | not shown | 2026-12-23 | "converts the picture into vectorized shapes" |
| version history: PARTIAL. Manual revisions via archives | https://www.endlesspaper.app/manual/ | not shown | 2026-12-23 | "all canvases that originate from the same canvas will be viewed as a group of revisions" |
| export formats: image, PDF, video, web, .epa archive | https://itunes.apple.com/lookup?id=1294105620&country=us | app v2.2.1 | 2026-12-23 | "Export high-resolution images, PDFs, and videos with automatic zoom" |
| import formats: JPEG, PNG, WEBP, PDF, .epa | https://www.endlesspaper.app/manual/ | not shown | 2026-12-23 | "You can import pictures into your canvas in multiple formats (JPEG, PNG, WEBP, and more)" |

### Praise

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| US App Store: 3.2, 523 ratings (lowest of the ten) | https://apps.apple.com/us/app/id1294105620?platform=ipad | not shown | 2026-12-23 | "523 Ratings" |
| Theme: best zoom (US App Store review, 5★, v1.3.3, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1294105620/sortby=mosthelpful/json | 2023-12-02 | 2026-12-23 | "The super smooth zoom-in capability is a game-changer, and EP implements it better than any other app" |
| Theme: spatial notes with bookmarks (US App Store review, 5★, v1.4.5, helpful votes 3/4) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1294105620/sortby=mosthelpful/json | 2024-03-01 | 2026-12-23 | "all my work is now organized, bookmarked, and easy to find and access" |

### Complaints

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Switch to subscription locked users out (US App Store review, 1★, v2.2.0, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1294105620/sortby=mosthelpful/json | 2026-10-26 | 2026-12-23 | "I am now essentially locked out of my own artwork unless I pay for it" |
| Sparse pen tools (US App Store review, 2★, v2.0.7, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1294105620/sortby=mosthelpful/json | 2026-04-05 | 2026-12-23 | "No smoothing options to ensure lines look nice" |
| No one-time option (US App Store review, 2★, v2.0.7, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=2/id=1294105620/sortby=mosthelpful/json | 2026-04-14 | 2026-12-23 | "subscription only with no one-time option is an automatic non starter" |
| Lasso was missing for years (2024; since added) (US App Store review, 3★, v1.5.1, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1294105620/sortby=mosthelpful/json | 2024-06-23 | 2026-12-23 | "I just can’t stand the lack of a lasso tool" |

Unknown / not found: shape recognition; handwriting search/conversion; typed text; connectors; mind maps; sticky notes; tables; templates; comments; voting/timer; AI; content search; cloud sync; E2EE; API; self-hosting; exact free-tier limits.

## 9. Kinopio

### Status and platforms

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Actively maintained; forum active 23 Dec 2026 | https://kinopio.club/forum | Dec 23, 2026 | 2026-12-23 | "December 23, 2026, 3:24pm UTC" |
| Platforms: web, Mac/Windows/Linux desktop, iOS; Android via home screen | https://kinopio.club/help/apps | not shown | 2026-12-23 | "add the site to your Android phone homescreen" |
| Native iOS app is slower-moving: 1.0.11 on 25 Feb 2026 | https://apps.apple.com/us/app/id6448743101?platform=ipad | Feb 25 | 2026-12-23 | "1.0.11 Feb 25" |
| NOT open source: client code is public under PolyForm Noncommercial | https://raw.githubusercontent.com/kinopio-club/kinopio-client/main/LICENSE.md | not shown | 2026-12-23 | "PolyForm Noncommercial License 1.0.0" |
| Repo: 908 stars | https://github.com/kinopio-club/kinopio-client | not shown | 2026-12-23 | "Stars: 908" |

### Pricing and free tier

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Free: all features up to 100 cards, 5 MB uploads | https://kinopio.club/help/how-much-does-kinopio-cost | not shown | 2026-12-23 | "up to a limit of 100 cards and an upload file size limit of 5mb" |
| USD 8/month, 80/year or 250 lifetime on web | https://kinopio.club/help/how-much-does-kinopio-cost | not shown | 2026-12-23 | "Kinopio costs $8/month, $80/year, or $250/life (USD)" |
| iOS in-app: USD 9/month, 90/year | https://apps.apple.com/us/app/id6448743101?platform=ipad | not shown | 2026-12-23 | "Yearly Subscription $90.00" |

### Features

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| pen/Apple Pencil inking: BASIC. Colour, size, eraser; Pencil pressure not documented | https://kinopio.club/help/drawing | not shown | 2026-12-23 | "You can change color, stroke size, and toggle eraser mode" |
| nested boards/backlinks: PARTIAL. No nesting; space links with a backlink list | https://kinopio.club/help/backlinks | not shown | 2026-12-23 | "see all the other spaces with links to your current space" |
| backlinks: YES through tags | https://kinopio.club/help/tags | not shown | 2026-12-23 | "Click on a card tag to change it’s color or to jump to other cards with that tag" |
| deep links: YES to a single card | https://kinopio.club/help/sharing | not shown | 2026-12-23 | "This URL will open the space, scroll to the card, and highlight it" |
| connectors/diagrams and mind maps: YES | https://help.kinopio.club/ | not shown | 2026-12-23 | "Connect related ideas by dragging from the connector" |
| frames/scenes/presentation: PARTIAL. Boxes as slides | https://kinopio.club/about | not shown | 2026-12-23 | "Use boxes to represent slides, chapters, or major themes" |
| templates: YES | https://kinopio.club/help/templates | not shown | 2026-12-23 | "Make your own spaces into easy to duplicate personal templates" |
| real-time collaboration: YES | https://kinopio.club/help/sharing | not shown | 2026-12-23 | "you’ll see their cursors, paint strokes, and other actions in real time" |
| comments: YES | https://kinopio.club/help/comments | not shown | 2026-12-23 | "Comment cards are smaller than normal cards and a bit transparent" |
| PDF: pages can be converted to image cards for annotating | https://kinopio.club/roadmap | not shown | 2026-12-23 | "convert pdf pages to image cards for note-taking/annotating" |
| web links/embeds: YES | https://help.kinopio.club/ | not shown | 2026-12-23 | "Paste URLs to create links and play YouTube videos" |
| AI features: none, by stance; third parties built MCP on the API | https://kinopio.club/about | not shown | 2026-12-23 | "An oasis for the mind, with no ads, tracking, or AI bloat" |
| search: YES, current space or all | https://kinopio.club/help/searching | not shown | 2026-12-23 | "find cards in the current space or across all your other spaces" |
| offline: PARTIAL. Marketing says "Works Offline"; help says cannot open while offline yet | https://kinopio.club/help/offline-support | not shown | 2026-12-23 | "Full offline support, including the ability to open Kinopio while offline is on the longer term" |
| end-to-end encryption: NO | https://kinopio.club/help/encryption | not shown | 2026-12-23 | "data is not currently end-to-end encrypted" |
| export formats: PDF, text, JSON, CANVAS | https://kinopio.club/help/exporting | not shown | 2026-12-23 | "You can export your space in a plain text, JSON and PDF formats" |
| import formats: Kinopio JSON, Are.na | https://kinopio.club/help/importing | not shown | 2026-12-23 | "Import are.na channels to make collaborative mood boards" |
| API/plugins: YES, public API | https://kinopio.club/help/public-api | not shown | 2026-12-23 | "almost anything you can do in the Kinopio UI, you’re also able to do programmatically" |
| version history: removed items restorable; board history not found | https://kinopio.club/help/restoring-removed-cards-and-spaces | not shown | 2026-12-23 | "Removed items are never permanently deleted without you explicitly doing so" |

### Praise

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| US App Store: 4.7 from only 14 ratings | https://apps.apple.com/us/app/id6448743101?platform=ipad | not shown | 2026-12-23 | "14 Ratings" |
| Theme: charm (US App Store review, 5★, v1.0, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=6448743101/sortby=mosthelpful/json | 2023-07-27 | 2026-12-23 | "It’s so freeing to use it to organize my thoughts" |
| Theme: ADHD-friendly (US App Store review, 5★, v1.0.2, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=6448743101/sortby=mosthelpful/json | 2023-12-01 | 2026-12-23 | "It’s intuitive and fun to use" |
| Independent blog (2020): frees from organising | https://bentsai.org/posts/i-joined-the-kinopio-club | 2020-08-06 | 2026-12-23 | "It frees me from thinking about organization" |

### Complaints

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Nested spaces requested; manual linking called tedious | https://forum.kinopio.club/t/nested-spaces/1836 | 2026-07-20 | 2026-12-23 | "The space, initial card, backlink, and link have to be manually created" |
| Distant cards in big spaces are hard to connect | https://forum.kinopio.club/t/portals-not-nesting-spaces-or-payment-methods-this-is-something-different/1952 | 2026-12-22 | 2026-12-23 | "the two cards are so far apart that trying to follow that connection" |
| Free limit seen as false advertising (US App Store review, 1★, v1.0.11, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=6448743101/sortby=mosthelpful/json | 2026-07-31 | 2026-12-23 | "This app says it’s free" |
| iOS app reloads and loses viewport | https://kinopio.club/forum | Dec 4, 2026 | 2026-12-23 | "iOS app reloads constantly when switching to other apps" |

Unknown / not found: explicit "infinite" canvas wording (help calls it a spatial canvas); shape recognition; handwriting search/conversion; layers; tables; voting/timer (roadmap lists card timer and due dates as done); self-hosting of the server.

## 10. Nebo, now MyScript Notes

### Status and platforms

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| RENAMED: Nebo became MyScript Notes on iOS and Android, Sept 2025; still Nebo on Windows | https://help.myscript.com/notes/versions/ios/ | not shown | 2026-12-23 | "Nebo was renamed MyScript Notes on Android and iOS in September 2025" |
| Actively maintained; 7.5.6 released 19 Dec 2026 | https://itunes.apple.com/lookup?id=1119601770&country=us | 2026-12-19 | 2026-12-23 | ""version": "7.5.6"" |
| Platforms: iPad, iPhone, Android; Windows licence separate | https://help.myscript.com/notes/ | not shown | 2026-12-23 | "Nebo on Windows is a separate purchase" |

### Pricing and free tier

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Free after 7-day trial: notebooks up to five pages, no sync, no AI | https://help.myscript.com/notes/faq/ | not shown | 2026-12-23 | "The free version lets you create notebooks of up to five pages each" |
| Monthly, yearly or lifetime; vendor page lists no figures | https://help.myscript.com/notes/faq/ | not shown | 2026-12-23 | "monthly subscription, yearly subscription or a lifetime purchase" |
| US prices per independent review: 1.99/month, 7.99/year, 24.99 one-time | https://beingpaperless.com/about-nebo-handwriting-app-rebranded-to-myscript-notes | December 2026 | 2026-12-23 | "$1.99 a month, $7.99 a year or $24.99 one-time" |
| CONFLICT: US store in-app list shows "Full Access" at 7.99, 1.99 and 29.99, with no period labels | https://apps.apple.com/us/app/id1119601770?platform=ipad | not shown | 2026-12-23 | "MyScript Notes – Full Access $7.99" |
| Past Nebo buyers keep lifetime access | https://help.myscript.com/notes/ | not shown | 2026-12-23 | "If you’ve ever bought Nebo, you have lifetime access to MyScript Notes at no extra cost" |

### Features

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| infinite canvas: YES (Boards) | https://help.myscript.com/notes/overview/notes/ | not shown | 2026-12-23 | "Boards offer a zoomable, expandable canvas" |
| pen/Apple Pencil inking: YES | https://help.myscript.com/notes/overview/handwriting/ | not shown | 2026-12-23 | "Active pens are designed to detect pressure and angles" |
| pen tools: gesture editing without switching tools | https://help.myscript.com/notes/edit-content/pen-gestures-and-interactions/ | not shown | 2026-12-23 | "Scratch out words or letters to delete them" |
| handwriting search/conversion: YES, 66 languages; one language plus English per note | https://itunes.apple.com/lookup?id=1119601770&country=us | app v7.5.6 | 2026-12-23 | "MyScript Notes understands every word you write in your choice of 66 languages" |
| handwriting search covers boards and PDFs | https://help.myscript.com/notes/organize-notes/search-notes/ | not shown | 2026-12-23 | "search works across notebooks, documents, boards, and imported PDFs" |
| shape recognition: YES | https://help.myscript.com/notes/create-content/shapes/ | not shown | 2026-12-23 | "Draw a shape in a single stroke, then hold your pen on the screen to convert it" |
| connectors/diagrams: YES, editable in PowerPoint | https://itunes.apple.com/lookup?id=1119601770&country=us | app v7.5.6 | 2026-12-23 | "Diagrams stay editable when pasted into PowerPoint!" |
| mind maps: PARTIAL, marketed board use | https://itunes.apple.com/lookup?id=1119601770&country=us | app v7.5.6 | 2026-12-23 | "ideal for brainstorming, mind mapping and freeform note-taking" |
| PDF import and annotation: YES | https://itunes.apple.com/lookup?id=1119601770&country=us | app v7.5.6 | 2026-12-23 | "Import existing files as PDFs, ready to annotate" |
| image tools: crop, rotate | https://help.myscript.com/notes/create-content/images/ | not shown | 2026-12-23 | "Tap your image and use the rotation arrow below" |
| AI features: beta, 30-day credits, can be turned off | https://help.myscript.com/notes/ai-beta-features/introducing-ai/ | not shown | 2026-12-23 | "A monthly usage quota applies during the beta phase" |
| nested boards/backlinks: internal links documented only inside PDFs; no nesting found | https://help.myscript.com/notes/customize-content/internal-and-web-links/ | not shown | 2026-12-23 | "Internal links allow you to navigate within your PDFs" |
| sharing: view-only web link; not for notebooks; co-editing not found | https://help.myscript.com/notes/export-sync-and-back-up/export-and-share/ | not shown | 2026-12-23 | "share your notes with a secure link that others can view in a web browser" |
| offline/privacy: account optional; content not stored without consent | https://itunes.apple.com/lookup?id=1119601770&country=us | app v7.5.6 | 2026-12-23 | "never stores content on our servers without your explicit consent" |
| sync: iCloud, Dropbox or Google Drive; paid | https://help.myscript.com/notes/export-sync-and-back-up/cloud-sync/ | not shown | 2026-12-23 | "Sync with iCloud, Dropbox, or Google Drive" |
| export formats: PDF, PNG, SVG, .nebo; documents also text and Word | https://help.myscript.com/notes/export-sync-and-back-up/export-and-share/ | not shown | 2026-12-23 | "Text, PDF, Word (.docx), or MyScript Notes (.nebo)" |

### Praise

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| US App Store: 4.7, 38,810 ratings | https://apps.apple.com/us/app/id1119601770?platform=ipad | not shown | 2026-12-23 | "39K Ratings" |
| Theme: recognition (US App Store review, 2★, v2.0.5, helpful votes 1/1) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1119601770/sortby=mosthelpful/json | 2019-01-08 | 2026-12-23 | "It smoothly understands 95% of my handwriting" |
| Theme: gesture editing beats rivals (US App Store review, 5★, v2.1.1, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1119601770/sortby=mosthelpful/json | 2019-06-16 | 2026-12-23 | "what sets Nebo far above any other note app is the gesture editing" |
| Theme: writing feel (2026) (US App Store review, 3★, v7.1.4, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1119601770/sortby=mosthelpful/json | 2026-03-21 | 2026-12-23 | "it genuinely feels natural and fluid" |

### Complaints

| claim | URL | page/post date | accessed | excerpt |
|---|---|---|---|---|
| Sync between iPads (US App Store review, 3★, v7.1.4, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1119601770/sortby=mosthelpful/json | 2026-03-21 | 2026-12-23 | "the main issue that prevents me from fully relying on it is the sync system" |
| Paid features moved to subscription (user claim; conflicts with vendor lifetime promise) (US App Store review, 2★, v7.0.12, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1119601770/sortby=mostrecent/json | 2025-12-21 | 2026-12-23 | "I am now no longer able to transcribe my handwriting to text unless I subscribe" |
| Instability (US App Store review, 1★, v7.1.1, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1119601770/sortby=mostrecent/json | 2026-02-22 | 2026-12-23 | "If I zoom in, it goes black. Will crash constantly" |
| Unwanted automatic conversion (US App Store review, 1★, v5.5.1, helpful votes 0/0) | https://itunes.apple.com/us/rss/customerreviews/page=1/id=1119601770/sortby=mosthelpful/json | 2023-10-30 | 2026-12-23 | "most of hand-writing becomes messed up because of this" |

Unknown / not found: sticky notes; tables; frames/presentation (laser pointer exists); layers; templates; real-time co-editing; comments; voting/timer; version history; E2EE; API in the consumer app; self-hosting.

## Conflicts and cautions

- Notability: the whiteboard help article (21 Nov 2026) says "iPhone: not available"; release notes for 16.16.1 say whiteboards came to iPhone. The newer notes win.
- Milanote: the tables help article (31 Mar 2025) says no mobile editing; release notes of 27 Oct 2026 say it now works.
- MyScript Notes: one-time price is 24.99 in a December 2026 third-party review, but the US store list shows a 29.99 "Full Access" item. Confirm in the app before publishing.
- Kinopio: the About page says "Works Offline"; the help page says it cannot be opened offline yet.
- Scrintal: MakerStack's March 2026 review (https://makerstack.co/reviews/scrintal-review) lists a free plan and USD 5/month. The vendor page contradicts both, so that review was not used.
- Scrintal's own comparison page says Heptabase is single-user. Heptabase's docs show collaboration, so the vendor comparison is outdated.
- Allume's Freeform comparison is vendor marketing. Its claims about Freeform need checking against Apple's documentation.
- Allume's v4 memo page shows "May 2, 2026" although its URL says 2026-07; the changelog dates v4.0 to 11 Jun 2026.

## Unreachable

- Reddit: every thread tried was blocked (HTTP 403) in the reader and in a throwaway browser. Not opened, not cited: r/GoodNotes 1nqspvw, 1nr4mwb, 1jr8es8; r/heptabase 1r9okuj, 1q9xxi7; r/PKMS 1ls6lxc, 1cdqsu6; r/Milanote 1aw6dh7; r/ipad 1o609vb, 196gsh9; r/Notedrafts 1jzuu0u; r/Zettelkasten 14cslx1.
- Product Hunt and Capterra reviews for Scrintal: bot check, not passed.
- Apptisan Substack post on Kinopio: HTTP 403.
- Medium article on Scrintal: only the public preview was readable.
- Discord communities (Allume, Kinopio, Heptabase): need sign-in, not attempted.
- No prices were checked inside the apps themselves.
