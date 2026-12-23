# Evidence ledger: open-source canvas and handwriting projects

Researched 2026-12-23. Counts are a snapshot from the GitHub API on that day.

How to read this file:

- "n/s" means the page showed no date. "Accessed" is the date the page was opened.
- Excerpts are verbatim with Markdown marks removed. `en.json`, `en.ts` and similar rows quote the app's own interface text. They show that a feature exists, not how good it is.
- "Requested, open" means an open issue asks for the feature. The excerpt is the issue title. Absence of the feature is inferred from that request.
- `[INFERENCE]` marks a conclusion drawn from the source, not stated by it.
- README and product pages are vendor marketing. LICENSE files, source code and API data are primary.

## Licence summary

| Project | Licence in file | OSI-approved | Restriction that matters |
|---|---|---|---|
| Excalidraw | MIT | Yes | Keep the notice |
| tldraw SDK | tldraw license | No | No production use without a key; hobby key shows a watermark |
| AFFiNE client and editor | MIT | Yes | Licence files conflict in places (MIT or MPL-2.0) |
| AFFiNE back end, `packages/common/native` | AFFiNE EE license | No | Production needs a subscription; no redistribution |
| BlockSuite standalone repo | MPL-2.0 | Yes | Changed MPL files stay MPL |
| Obsidian app | Proprietary | No | No derivatives or decompiling |
| JSON Canvas | MIT | Yes | Keep the notice |
| Rnote | GPL-3.0-or-later | Yes | Whole derived app must be GPL |
| Xournal++ | GPL-2.0-or-later | Yes | Whole derived app must be GPL |
| Saber | GPL-3.0 | Yes | Whole derived app must be GPL |
| Lorien | MIT | Yes | Keep the notice |
| OpenBoard | GPL-3.0 only, OpenSSL exception | Yes | Whole derived app must be GPL-3.0 |
| Drawnix, Plait | MIT | Yes | Keep the notice |

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| MIT, MPL-2.0, GPL-2.0 and GPL-3.0 are listed as OSI approved | https://opensource.org/licenses | n/s | 2026-12-23 | "The MIT License … Mozilla Public License 2.0 … GNU General Public License version 2 … GNU General Public License version 3" |
| Open source may not bar a field of use, which a production ban does | https://opensource.org/osd | n/s | 2026-12-23 | "No Discrimination Against Fields of Endeavor" |

## 1. Excalidraw

Stack: TypeScript; React component plus PWA; rendering on HTML canvas with vendored rough.js (`@excalidraw/sloppy`) and perfect-freehand

### Licence

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Licence is MIT. OSI-approved. No production, watermark or commercial restriction found in the file; notice must be kept | https://github.com/excalidraw/excalidraw/blob/master/LICENSE | n/s | 2026-12-23 | "Permission is hereby granted, free of charge, to any person obtaining a copy" |
| Permitted acts include selling | https://github.com/excalidraw/excalidraw/blob/master/LICENSE | n/s | 2026-12-23 | "to use, copy, modify, merge, publish, distribute, sublicense, and/or sell" |
| Shape libraries site states MIT for all listed libraries | https://libraries.excalidraw.com/ | n/s | 2026-12-23 | "All the following libraries are under MIT License" |

### Activity (GitHub API)

| Repo | Stars | Latest release (date) | Last default-branch commit | Archived | GitHub licence id | Main languages | API URL | Accessed |
|---|---|---|---|---|---|---|---|---|
| [excalidraw/excalidraw](https://github.com/excalidraw/excalidraw) | 137,931 | v0.18.1 (2026-04-21) | 2026-12-22 | no | MIT | TypeScript, SCSS, JavaScript | https://api.github.com/repos/excalidraw/excalidraw | 2026-12-23 |
| [excalidraw/excalidraw-room](https://github.com/excalidraw/excalidraw-room) | 544 | none | 2023-12-15 | no | MIT | TypeScript, Dockerfile | https://api.github.com/repos/excalidraw/excalidraw-room | 2026-12-23 |

### File format and sync

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| `.excalidraw` is plain JSON, documented (vendor calls it open) | https://plus.excalidraw.com/docs/sdk/codebase/json-schema | n/s | 2026-12-23 | "The Excalidraw data format uses plaintext JSON." |
| Sync design: relay server, no central coordination (2020 post; since changed in detail) | https://plus.excalidraw.com/blog/building-excalidraw-p2p-collaboration-feature | 2020-03-29 | 2026-12-23 | "a central server relays end-to-end encrypted messages to all the peers in the room, but does no centralized coordination" |
| Merge = union by element id, tombstones, per-element version; whole-element last-writer-wins, not a CRDT [INFERENCE from code and post] | https://plus.excalidraw.com/blog/building-excalidraw-p2p-collaboration-feature | 2020-03-29 | 2026-12-23 | "we throw out old versions of each element and just keep the latest ones" |
| Tie-break in current code | https://github.com/excalidraw/excalidraw/blob/master/packages/excalidraw/data/reconcile.ts | n/s | 2026-12-23 | "resolve conflicting edits deterministically by taking the one with" |
| Encryption in current code is AES-GCM via Web Crypto | https://github.com/excalidraw/excalidraw/blob/master/packages/excalidraw/data/encryption.ts | n/s | 2026-12-23 | "name: "AES-GCM"" |
| Key travels in URL fragment, not to server | https://plus.excalidraw.com/blog/end-to-end-encryption | 2020-03-21 | 2026-12-23 | "Anything that's added after the # doesn't get sent to the server" |
| npm package has no built-in collaboration | https://plus.excalidraw.com/docs/sdk/excalidraw/faq | n/s | 2026-12-23 | "Excalidraw package doesn't come with collaboration built in, since the implementation is specific to each host app" |

### Features

| Feature: support | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| infinite canvas: yes | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "zoom and pan without running out of room" |
| pen/Apple Pencil inking: partial. Free-draw stores pressure | https://github.com/excalidraw/excalidraw/blob/master/packages/element/src/types.ts | n/s | 2026-12-23 | "pressures: readonly number[];" |
| pen: browser pen events switch on a pen mode | https://github.com/excalidraw/excalidraw/blob/master/packages/excalidraw/components/App.tsx | n/s | 2026-12-23 | "fires only once, if pen is detected, penMode is enabled" |
| pen: tracked tablet gaps (stylus buttons, palm rejection, iPad bugs) | https://github.com/excalidraw/excalidraw/issues/9705 | 2025-06-28 | 2026-12-23 | "Missing standard stylus button functionality and consistent palm rejection" (state open, 42 reactions) |
| pen: Pencil double-tap still requested | https://github.com/excalidraw/excalidraw/issues/7961 | 2024-04-28 | 2026-12-23 | "FR: Detect Apple Pencil's double tap on iPad" (state open, 7 reactions) |
| shape recognition: requested, open | https://github.com/excalidraw/excalidraw/issues/9227 | 2025-03-06 | 2026-12-23 | "Feature Request: Auto-convert Hand-drawn Shapes to Predefined Shapes in Freehand Mode" (state open, 7 reactions) |
| connectors/diagrams: yes | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "arrow binding, labeled arrows and elbow arrows" |
| diagrams: Mermaid to editable shapes | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "paste a Mermaid definition and get shapes you can keep editing" |
| mind maps: no dedicated tool documented; request open | https://github.com/excalidraw/excalidraw/issues/7244 | 2023-11-06 | 2026-12-23 | "Integration of Mind map with the shapes" (state open, 0 reactions) |
| sticky notes: yes on master/README; changelog lists it under Unreleased, after npm 0.18.x | https://github.com/excalidraw/excalidraw/blob/master/packages/excalidraw/CHANGELOG.md | entry 2026-09-06 | 2026-12-23 | "New stickynote element type and toolbar tool" |
| tables: not present; on Excalidraw+ backlog | https://plus.excalidraw.com/roadmap | n/s | 2026-12-23 | "Add tables to your drawings." |
| frames: yes | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "sticky notes, frames, web embeds, laser pointer, eraser and more" |
| presentation: Excalidraw+ only (paid) | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "turn frames into slides, present them live and export them to PDF or PPTX" |
| layers: requested, open | https://github.com/excalidraw/excalidraw/issues/7725 | 2024-02-25 | 2026-12-23 | "Layers" (state open, 30 reactions) |
| templates: partial, reusable shape libraries | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "reuse shapes from public libraries or your own" |
| real-time collaboration: yes on excalidraw.com | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "draw together in the same scene" |
| comments: Excalidraw+ only (paid) | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "Comments, voice hangouts and screensharing" |
| web links/embeds: yes; element link field | https://github.com/excalidraw/excalidraw/blob/master/packages/element/src/types.ts | n/s | 2026-12-23 | "link: string \| null;" |
| PDF import and annotation: requested, open | https://github.com/excalidraw/excalidraw/issues/7727 | 2024-02-26 | 2026-12-23 | "Add importing PDFs" (state open, 15 reactions) |
| PDF import: older open request | https://github.com/excalidraw/excalidraw/issues/5319 | 2022-06-16 | 2026-12-23 | "Feature Request: [Import PDF Button] Algorithm Concept Select PDF, convert PDF to Image, Import Image. Now everyone can write on PDF" (state open, 21 reactions) |
| image tools: insert and crop | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "drop in images and crop them" |
| AI features: yes, hosted; free plan 10 requests a day | https://plus.excalidraw.com/pricing | n/s | 2026-12-23 | "Generative AI, 10 requests a day" |
| search: text in scene | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "run any action, or find text in the scene, from the keyboard" |
| offline: yes (PWA) | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "PWA support: works offline." |
| end-to-end encryption: yes for free app collaboration and share links | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "the server can't read what you draw" |
| end-to-end encryption: Excalidraw+ lists only at-rest/in-transit encryption, so not E2EE there [INFERENCE] | https://plus.excalidraw.com/pricing | n/s | 2026-12-23 | "Encrypted at rest and in transit" |
| export formats: PNG, SVG, clipboard, `.excalidraw`; PDF/PPTX only in Plus | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "or save the drawing as an .excalidraw JSON file, an open format" |
| import formats: `.excalidraw`, Mermaid, pasted spreadsheet data, images | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "paste spreadsheet data and get a bar, line or radar chart" |
| platforms: web/PWA, npm package. No native iPad app found in sources opened | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "npm install react react-dom @excalidraw/excalidraw" |
| API/plugins: embed API in OSS; REST and MCP are Plus | https://github.com/excalidraw/excalidraw/blob/master/README.md | n/s | 2026-12-23 | "props, an imperative API and UI you can extend when you embed it" |
| self-hosting: Docker image of the client | https://plus.excalidraw.com/docs/sdk/development | n/s | 2026-12-23 | "We publish a Docker image with the Excalidraw client" |
| self-hosting: collaboration/sharing back ends are separate; umbrella issue open | https://github.com/excalidraw/excalidraw/issues/1772 | 2020-06-15 | 2026-12-23 | "Self hosting Excalidraw - Umbrella issue" (state open, 136 reactions) |
| self-hosting Plus: not yet available | https://plus.excalidraw.com/docs/self-hosting/excalidraw-plus-self-hosting | n/s | 2026-12-23 | "Self-hosting for Excalidraw Plus is in progress." |

Unknown (not documented in the sources opened): handwriting search/conversion; voting/timer; nested boards/backlinks (only a per-element link field confirmed); version history in the OSS app.

### Price

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Free tier: one scene, collaborators unlimited | https://plus.excalidraw.com/pricing | n/s | 2026-12-23 | "1 infinite scene" |
| Excalidraw+ costs USD 6 per user per month billed annually; page data also lists USD 7 per user per month billed monthly | https://plus.excalidraw.com/pricing | n/s | 2026-12-23 | "$6 a month per user" |
| Annual discount label | https://plus.excalidraw.com/pricing | n/s | 2026-12-23 | "save 14 %" |

Note: Comparison-table ticks on the pricing page are icons. Decoded from the page HTML: view-only links, comments, presentations, PDF/PPTX export, cloud saving and teams are Plus only.

### Most-reacted requests

Top 10 open issues by total reactions (2,263 open issues). Titles are verbatim. Accessed 2026-12-23.

| # | Reactions (thumbs up) | Title | URL | Opened |
|---|---|---|---|---|
| 1 | 328 (261) | Please add a "table" template so can be easily added to the drawings | https://github.com/excalidraw/excalidraw/issues/4847 | 2022-02-26 |
| 2 | 244 (186) | Highlight words in a paragraph | https://github.com/excalidraw/excalidraw/issues/5138 | 2022-05-03 |
| 3 | 170 (145) | Support colors for ranges in text | https://github.com/excalidraw/excalidraw/issues/1126 | 2020-03-29 |
| 4 | 136 (54) | Self hosting Excalidraw - Umbrella issue | https://github.com/excalidraw/excalidraw/issues/1772 | 2020-06-15 |
| 5 | 93 (83) | Adding Grid Background Feature like Math Notebook Background | https://github.com/excalidraw/excalidraw/issues/6773 | 2023-07-16 |
| 6 | 88 (88) | Tabs in Excalidraw | https://github.com/excalidraw/excalidraw/issues/1543 | 2020-05-04 |
| 7 | 87 (75) | Add LaTeX rendering support | https://github.com/excalidraw/excalidraw/issues/5265 | 2022-06-02 |
| 8 | 74 (68) | Pen / Stylus Eraser support (on button hold) | https://github.com/excalidraw/excalidraw/issues/5166 | 2022-05-09 |
| 9 | 67 (34) | Feature Request: Import GIF pictures | https://github.com/excalidraw/excalidraw/issues/5301 | 2022-06-14 |
| 10 | 42 (42) | Touch Device Support (Meta/collection issue) | https://github.com/excalidraw/excalidraw/issues/9705 | 2025-06-28 |

Top open discussions by upvotes, first 5 (387 open):

| Upvotes / reactions | Title | URL | Opened |
|---|---|---|---|
| 27 / 3 | Nested Collections | https://github.com/excalidraw/excalidraw/discussions/5284 | 2022-06-06 |
| 26 / 18 | For the love of God : introduce mouse mode for zooming and moving the canvas | https://github.com/excalidraw/excalidraw/discussions/5515 | 2022-07-30 |
| 24 / 15 | Feature request - animated arrow (connector) | https://github.com/excalidraw/excalidraw/discussions/7614 | 2024-01-26 |
| 21 / 0 | Option for Isometric Grid | https://github.com/excalidraw/excalidraw/discussions/5345 | 2022-06-22 |
| 15 / 0 | Quick Question on Margin and/or Padding with Text within an shape | https://github.com/excalidraw/excalidraw/discussions/6065 | 2023-01-04 |

## 2. tldraw

Stack: TypeScript; React SDK rendering shapes as HTML/CSS

### Licence

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Licence is the proprietary "tldraw license". NOT OSI-approved, source-available only | https://github.com/tldraw/tldraw/blob/main/LICENSE.md | n/s | 2026-12-23 | "Not to use the Software in Production Environments." |
| Permitted by default: development only | https://github.com/tldraw/tldraw/blob/main/LICENSE.md | n/s | 2026-12-23 | "Use the Software in Development Environments." |
| Licence key may not be bypassed | https://github.com/tldraw/tldraw/blob/main/LICENSE.md | n/s | 2026-12-23 | "Not to disable, change, or interfere with the Software's License Key enforcement." |
| No standalone redistribution | https://github.com/tldraw/tldraw/blob/main/LICENSE.md | n/s | 2026-12-23 | "Not to distribute the Software or modifications of the Software as a standalone product, but only as part of another application." |
| Watermark and data transmission are in the licence | https://github.com/tldraw/tldraw/blob/main/LICENSE.md | n/s | 2026-12-23 | "ensure proper watermark display" |
| Vendor says itself it is not open source | https://tldraw.dev/community/license | "Last edited" Sep 13, 2023 | 2026-12-23 | "any source code or packages covered by the tldraw SDK license would not be Open Source by any definition" |
| Open-source projects embedding it pass the restriction to every downstream user | https://tldraw.dev/community/license | "Last edited" Sep 13, 2023 | 2026-12-23 | "your downstream users will require their own trial, commercial, or hobby license in order to use the SDK in production" |
| Hobby licence is discretionary, non-commercial, watermarked | https://tldraw.dev/community/license | "Last edited" Sep 13, 2023 | 2026-12-23 | "the "made with tldraw" watermark must be shown on the canvas" |
| Without a key the production editor stops | https://tldraw.dev/sdk-features/license-key | n/s | 2026-12-23 | "after five seconds, stops rendering the editor" |
| Starter kits are MIT, but they depend on the restricted SDK | https://github.com/tldraw/tldraw/blob/main/README.md | n/s | 2026-12-23 | "Each kit is MIT-licensed." |
| Original tldraw v1 is MIT | https://github.com/tldraw/tldraw-v1/blob/main/LICENSE.md | n/s | 2026-12-23 | "Permission is hereby granted, free of charge" |
| tldraw v1 is discontinued (repo archived) | https://github.com/tldraw/tldraw-v1/blob/main/README.md | 2024 | 2026-12-23 | "this version is no longer actively maintained" |
| Trademark: README points to separate guidelines | https://github.com/tldraw/tldraw/blob/main/README.md | n/s | 2026-12-23 | "The tldraw name and logo are trademarks of tldraw." |

### Activity (GitHub API)

| Repo | Stars | Latest release (date) | Last default-branch commit | Archived | GitHub licence id | Main languages | API URL | Accessed |
|---|---|---|---|---|---|---|---|---|
| [tldraw/tldraw](https://github.com/tldraw/tldraw) | 51,945 | v5.7.0 (2026-12-02) | 2026-12-11 | no | NOASSERTION | TypeScript, MDX, CSS | https://api.github.com/repos/tldraw/tldraw | 2026-12-23 |
| [tldraw/tldraw-v1](https://github.com/tldraw/tldraw-v1) | 90 | none | 2024-01-10 | yes | MIT | TypeScript, JavaScript, CSS | https://api.github.com/repos/tldraw/tldraw-v1 | 2026-12-23 |

### File format and sync

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| File extension `.tldr`, JSON based | https://github.com/tldraw/tldraw/blob/main/packages/tldraw/src/lib/utils/tldr/file.ts | n/s | 2026-12-23 | "TLDRAW_FILE_EXTENSION = '.tldr'" |
| Snapshots are JSON | https://tldraw.dev/docs/persistence | n/s | 2026-12-23 | "to save and restore editor state as JSON" |
| Sync design: authoritative WebSocket room per document | https://tldraw.dev/docs/sync | n/s | 2026-12-23 | "provide a unique WebSocket server per room" |
| Hosted sync is a demo only; production is self-hosted | https://tldraw.dev/docs/sync | n/s | 2026-12-23 | "To use tldraw sync in production, you will need to host it yourself." |

### Features

| Feature: support | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| infinite canvas: yes | https://github.com/tldraw/tldraw/blob/main/README.md | n/s | 2026-12-23 | "feature-complete infinite canvas engine" |
| pen/Apple Pencil inking: yes, pressure from any browser pen | https://tldraw.dev/sdk-features/draw-shape | n/s | 2026-12-23 | "Uses actual pressure data for variable stroke width" |
| shape recognition: only auto-closing strokes and Shift-straight lines documented | https://tldraw.dev/sdk-features/draw-shape | n/s | 2026-12-23 | "closes shapes automatically when a stroke ends near its start" |
| shape recognition: autodraw issue closed; its PR #7186 was closed unmerged (GitHub API merged=false) | https://github.com/tldraw/tldraw/issues/7187 | 2025-11-24 | 2026-12-23 | "Add autodraw shape recognition" (state closed/completed, 0 reactions) |
| connectors/diagrams: yes | https://tldraw.dev/sdk-features/default-shapes | n/s | 2026-12-23 | "Lines that connect shapes together" |
| mind maps: through Mermaid mindmap import | https://tldraw.dev/docs/mermaid | n/s | 2026-12-23 | "Colored geo shapes, parent-child edges, tree hierarchy" |
| sticky notes: yes | https://tldraw.dev/sdk-features/note-shape | n/s | 2026-12-23 | "The note shape is a sticky note: a colored square with text." |
| tables: requested, open | https://github.com/tldraw/tldraw/issues/1780 | 2023-07-30 | 2026-12-23 | "Add table shape type" (state open/reopened, 24 reactions) |
| frames: yes | https://tldraw.dev/sdk-features/frame-shape | n/s | 2026-12-23 | "The frame shape is a container with a labeled header that holds other shapes." |
| presentation: sample code, not a default feature | https://tldraw.dev/examples/slides | n/s | 2026-12-23 | "A slideshow built from a custom slide shape" |
| layers: sample code only | https://tldraw.dev/examples/layer-panel | n/s | 2026-12-23 | "Build a minimal layers panel that lists, selects, renames, and hides shapes." |
| layers: product request closed as not planned | https://github.com/tldraw/tldraw/issues/1739 | 2023-07-15 | 2026-12-23 | "Add layers with opacity and visibility like draw.io" (state closed/not_planned, 7 reactions) |
| real-time collaboration: yes | https://github.com/tldraw/tldraw/blob/main/README.md | n/s | 2026-12-23 | "self-hostable real-time collaboration with @tldraw/sync" |
| comments: separate package needing a licence that includes it | https://tldraw.dev/docs/commenting | n/s | 2026-12-23 | "Commenting is a licensed feature." |
| web links/embeds: yes | https://tldraw.dev/sdk-features/embed-shape | n/s | 2026-12-23 | "When you paste a URL from a supported service onto the canvas, tldraw converts it to an embed" |
| PDF import and annotation: sample code | https://tldraw.dev/examples/pdf-editor | n/s | 2026-12-23 | "Annotate a PDF on the canvas and export the result back to a PDF." |
| PDF on tldraw.com: request closed as stale, so not evidence it shipped | https://github.com/tldraw/tldraw/issues/5231 | 2025-01-18 | 2026-12-23 | "Add PDF import to tldraw.com" (state closed/completed, 3 reactions) |
| image tools: crop mode exists | https://tldraw.dev/releases/v5.7.0 | 2026-12-02 | 2026-12-23 | "Exit crop mode when clicking any shape other than the one being cropped" |
| AI features: SDK patterns and agent kit | https://github.com/tldraw/tldraw/blob/main/README.md | n/s | 2026-12-23 | "AI agents that read, interpret, and modify canvas content" |
| nested boards/backlinks: internal object links requested, open | https://github.com/tldraw/tldraw/issues/6159 | 2025-05-30 | 2026-12-23 | "Navigation around a page using internal object links" (state open, 3 reactions) |
| search: sample code | https://tldraw.dev/examples/text-search | n/s | 2026-12-23 | "Search the text of every shape on the current page and zoom to a result." |
| version history: left to integrator | https://tldraw.dev/docs/sync | n/s | 2026-12-23 | "storing snapshots of documents over time for long-term history" |
| offline: local IndexedDB persistence | https://tldraw.dev/docs/persistence | n/s | 2026-12-23 | "automatically saves the document and any uploaded assets to IndexedDB" |
| export formats: SVG, PNG, JPEG, WebP, `.tldr` | https://tldraw.dev/sdk-features/image-export | n/s | 2026-12-23 | "converting those SVGs into PNG, JPEG, or WebP images" |
| import formats: Mermaid, images/video, iframe HTML, `.tldr` | https://tldraw.dev/docs/mermaid | n/s | 2026-12-23 | "turn Mermaid diagram syntax into native, editable tldraw shapes" |
| platforms: any browser; native only through a WebView | https://tldraw.dev/faq | n/s | 2026-12-23 | "you can also embed the SDK in a WebView to use it within a native app" |
| API/plugins: yes | https://github.com/tldraw/tldraw/blob/main/README.md | n/s | 2026-12-23 | "custom shapes, tools, bindings, UI components, side effects, and event hooks" |
| self-hosting: technically yes, licence key still needed | https://tldraw.dev/pricing | n/s | 2026-12-23 | "Host anywhere" |

Unknown (not documented in the sources opened): handwriting search/conversion; templates; voting/timer; end-to-end encryption.

### Price

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| SDK price is not published | https://tldraw.dev/pricing | n/s | 2026-12-23 | "Value-based pricing" |
| Free trial length | https://tldraw.dev/pricing | n/s | 2026-12-23 | "100-day free trial" |
| tldraw.com whiteboard is free; no paid tier found | https://www.tldraw.com/ | n/s | 2026-12-23 | "A free and instant collaborative whiteboarding tool." |

Note: External pull requests are auto-closed (issue 7695, January 2026).

### Most-reacted requests

Top 10 open issues by total reactions (462 open issues). Titles are verbatim. Accessed 2026-12-23.

| # | Reactions (thumbs up) | Title | URL | Opened |
|---|---|---|---|---|
| 1 | 291 (195) | Contributions policy | https://github.com/tldraw/tldraw/issues/7695 | 2026-01-15 |
| 2 | 24 (23) | Add table shape type | https://github.com/tldraw/tldraw/issues/1780 | 2023-07-30 |
| 3 | 4 (4) | Add server-side thumbnail generation service using Playwright | https://github.com/tldraw/tldraw/issues/7551 | 2026-01-02 |
| 4 | 3 (3) | Syntax-highlighted code blocks on tldraw.com | https://github.com/tldraw/tldraw/issues/5933 | 2025-04-19 |
| 5 | 3 (3) | Navigation around a page using internal object links | https://github.com/tldraw/tldraw/issues/6159 | 2025-05-30 |
| 6 | 2 (2) | Add configurable border radius for basic shapes | https://github.com/tldraw/tldraw/issues/8552 | 2026-04-15 |
| 7 | 2 (2) | Add example for custom fonts with CJK support | https://github.com/tldraw/tldraw/issues/5776 | 2025-03-30 |
| 8 | 2 (2) | Shortcut Keys Modification and Shortcuts for changing Colors and Pages. | https://github.com/tldraw/tldraw/issues/9060 | 2026-06-07 |
| 9 | 1 (0) | Pasting text into text shape causes editing issues | https://github.com/tldraw/tldraw/issues/6645 | 2025-08-25 |
| 10 | 1 (0) | Add a tldraw people avatar toy to tldraw.com | https://github.com/tldraw/tldraw/issues/9498 | 2026-07-05 |

No open GitHub discussions.

## 3. AFFiNE (and BlockSuite)

Stack: TypeScript (React, BlockSuite editor, Yjs), Rust and Swift/Kotlin shells; Electron desktop

### Licence

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Mixed licence. Default MIT (OSI-approved) outside named directories | https://github.com/toeverything/AFFiNE/blob/canary/LICENSE | n/s | 2026-12-23 | "is available under the "MIT" license as defined in "LICENSE-MIT"" |
| Back end carved out | https://github.com/toeverything/AFFiNE/blob/canary/LICENSE | n/s | 2026-12-23 | "All content that resides under the "packages/backend" and "packages/common/native" directory of this repository" |
| Back end is under the AFFiNE EE licence: NOT OSI-approved, production needs subscription | https://github.com/toeverything/AFFiNE/blob/canary/packages/backend/server/LICENSE | n/s | 2026-12-23 | "used in production, if you (and any entity that you represent) have agreed to" |
| EE licence forbids redistribution | https://github.com/toeverything/AFFiNE/blob/canary/packages/backend/server/LICENSE | n/s | 2026-12-23 | "it is forbidden to copy, merge, publish, distribute, sublicense, and/or sell the Software" |
| EE file says client-side parts are MPL 2.0, which conflicts with the root file saying MIT | https://github.com/toeverything/AFFiNE/blob/canary/packages/backend/server/LICENSE | n/s | 2026-12-23 | "copyrighted under the MPL2.0 license" |
| In-repo BlockSuite package metadata says MIT | https://github.com/toeverything/AFFiNE/blob/canary/blocksuite/affine/all/package.json | n/s | 2026-12-23 | ""license": "MIT"" |
| Standalone BlockSuite repo is MPL-2.0 (OSI-approved, file-level copyleft) | https://github.com/toeverything/blocksuite/blob/main/LICENSE | n/s | 2026-12-23 | "Mozilla Public License Version 2.0" |
| Vendor sells a separate code licence for embedding | https://affine.pro/pricing | n/s | 2026-12-23 | "Best for OEM, whitelabel, and embedding AFFiNE in your own product." |

### Activity (GitHub API)

| Repo | Stars | Latest release (date) | Last default-branch commit | Archived | GitHub licence id | Main languages | API URL | Accessed |
|---|---|---|---|---|---|---|---|---|
| [toeverything/AFFiNE](https://github.com/toeverything/AFFiNE) | 83,239 | v0.27.4 (2026-08-18) | 2026-12-23 | no | NOASSERTION | TypeScript, Rust, Swift | https://api.github.com/repos/toeverything/AFFiNE | 2026-12-23 |
| [toeverything/blocksuite](https://github.com/toeverything/blocksuite) | 6,139 | v0.22.4 (2025-07-01) | 2025-07-07 | no | MPL-2.0 | TypeScript, JavaScript, HTML | https://api.github.com/repos/toeverything/blocksuite | 2026-12-23 |

### File format and sync

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Editor state is CRDT based (Yjs) | https://github.com/toeverything/AFFiNE/blob/canary/blocksuite/framework/store/package.json | n/s | 2026-12-23 | ""yjs": "^13.6.27"" |
| Yjs is stated as the sync foundation | https://github.com/toeverything/AFFiNE/blob/canary/README.md | n/s | 2026-12-23 | "Fundamental support of CRDTs for our implementation on state management and data sync on web." |
| Local-first claim (vendor) | https://github.com/toeverything/AFFiNE/blob/canary/README.md | n/s | 2026-12-23 | "you always own your data on your disk, independent of the cloud" |

### Features

| Feature: support | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| infinite canvas: yes | https://github.com/toeverything/AFFiNE/blob/canary/README.md | n/s | 2026-12-23 | "put any building block on an edgeless canvas" |
| pen/Apple Pencil inking: pen tool exists | https://github.com/toeverything/AFFiNE/blob/canary/packages/frontend/i18n/src/resources/en.json | n/s | 2026-12-23 | ""com.affine.settings.editorSettings.edgeless.pen": "Pen"" |
| pen on iPad: poor by user report, open | https://github.com/toeverything/AFFiNE/issues/13782 | 2025-10-20 | 2026-12-23 | "without proper palm rejection etc, it is very difficult to use" (state open, 15 reactions) |
| connectors/diagrams: yes | https://github.com/toeverything/AFFiNE/blob/canary/packages/frontend/i18n/src/resources/en.json | n/s | 2026-12-23 | ""com.affine.settings.editorSettings.edgeless.connecter": "Connector"" |
| mind maps: yes | https://github.com/toeverything/AFFiNE/blob/canary/packages/frontend/i18n/src/resources/en.json | n/s | 2026-12-23 | ""com.affine.settings.editorSettings.edgeless.mind-map": "Mind Map"" |
| sticky notes, embeds, tables, shapes, slides: yes (vendor) | https://github.com/toeverything/AFFiNE/blob/canary/README.md | n/s | 2026-12-23 | "rich text, sticky notes, any embedded web pages, multi-view databases, linked pages, shapes and even slides" |
| frames/scenes/presentation: yes | https://github.com/toeverything/AFFiNE/blob/canary/packages/frontend/i18n/src/resources/en.json | n/s | 2026-12-23 | ""com.affine.cmdk.affine.editor.edgeless.presentation-start": "Start presentation"" |
| templates: yes | https://github.com/toeverything/AFFiNE/blob/canary/packages/frontend/i18n/src/resources/en.json | n/s | 2026-12-23 | "Mark this doc as a template, which can be used to create new docs." |
| real-time collaboration: yes | https://github.com/toeverything/AFFiNE/blob/canary/README.md | n/s | 2026-12-23 | "supports real-time sync and collaborations on web and cross-platform clients" |
| comments: yes, listed as a Pro cloud benefit | https://github.com/toeverything/AFFiNE/blob/canary/packages/frontend/i18n/src/resources/en.json | n/s | 2026-12-23 | ""com.affine.payment.cloud.pro.benefit.g1-6": "Add comments on Doc and Edgeless."" |
| AI features: paid add-on | https://affine.pro/ai | n/s | 2026-12-23 | "Turn your ideas into images, Mind-maps for easy, impactful communication." |
| nested boards/backlinks: linked pages on canvas | https://github.com/toeverything/AFFiNE/blob/canary/README.md | n/s | 2026-12-23 | "linked pages, shapes" |
| version history: needs AFFiNE Sync | https://github.com/toeverything/AFFiNE/blob/canary/packages/frontend/i18n/src/resources/en.json | n/s | 2026-12-23 | "Version history can't work with local workspace." |
| version history length: 7 days free, 30 days Pro | https://affine.pro/pricing | n/s | 2026-12-23 | "7-days Cloud Time Machine file version history" |
| offline: yes for local workspaces | https://affine.pro/self-host | checked Oct 2026 per page | 2026-12-23 | "The desktop app works offline with local workspaces" |
| end-to-end encryption: local encryption requested, open | https://github.com/toeverything/AFFiNE/issues/5491 | 2024-01-02 | 2026-12-23 | "Encryption for local storage​" (state open, 29 reactions) |
| export formats: HTML, Markdown, PDF, PNG, snapshot code paths | https://github.com/toeverything/AFFiNE/blob/canary/packages/frontend/core/src/components/hooks/affine/use-export-page.ts | n/s | 2026-12-23 | "case 'pdf-export':" |
| export: canvas/frame to PNG or SVG still an open request | https://github.com/toeverything/AFFiNE/issues/12128 | 2025-05-05 | 2026-12-23 | "[Bug]: Edgeless Export Frames as Image (PNG/SVG)" (state open, 14 reactions) |
| import formats: Markdown, HTML, Notion, Obsidian, Bear, OneNote, DOCX, snapshot | https://github.com/toeverything/AFFiNE/blob/canary/packages/frontend/core/src/desktop/dialogs/import/index.tsx | n/s | 2026-12-23 | "com.affine.import.onenote" |
| platforms: iPhone and iPad app, plus web, desktop, Android | https://apps.apple.com/us/app/affine-notes-whiteboard-ai/id6736937980 | v0.27.1, Jul 30 | 2026-12-23 | "iPhone, iPad" |
| API/plugins: not yet | https://github.com/toeverything/AFFiNE/blob/canary/README.md | n/s | 2026-12-23 | "Plugin community and third-party blocks are coming soon." |
| self-hosting: Docker Compose, free to 10 seats per workspace | https://affine.pro/self-host | checked Oct 2026 per page | 2026-12-23 | "Self-host Free covers up to 10 seats per workspace." |

Unknown (not documented in the sources opened): shape recognition; handwriting search/conversion; layers panel; voting/timer on the canvas; PDF annotation; image editing tools; whether AFFiNE Cloud is end-to-end encrypted (staff answer in [discussion 6160](https://github.com/toeverything/AFFiNE/discussions/6160#discussioncomment-10900120), 2024-10-10, says data is "stored in the database as unreadable binary code" and does not say yes).

### Price

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Free cloud: 10 GB, 3 members per workspace | https://affine.pro/pricing | n/s | 2026-12-23 | "Up to 3 members per Workspace" |
| Pro USD 6.75 per month, shown with annual billing; monthly-billing price not visible | https://affine.pro/pricing | n/s | 2026-12-23 | "$6.75 per month" |
| Team USD 10 per seat per month annually, USD 12 monthly (self-host page) | https://affine.pro/self-host | checked Oct 2026 per page | 2026-12-23 | "$12/seat/month when billed monthly." |
| AI add-on USD 8.9 per month billed annually | https://affine.pro/ai | n/s | 2026-12-23 | "$8.9 / month billed annually" |
| Believer plan USD 499.99 one-off, lifetime personal use | https://affine.pro/pricing | n/s | 2026-12-23 | "Life-time Personal usage" |

Note: Search module exists in the source tree (`packages/frontend/core/src/modules/docs-search`), depth on canvas not checked. docs.affine.pro was unreachable.

### Most-reacted requests

Top 10 open issues by total reactions (617 open issues). Titles are verbatim. Accessed 2026-12-23.

| # | Reactions (thumbs up) | Title | URL | Opened |
|---|---|---|---|---|
| 1 | 56 (56) | Make columns like Notion's columns | https://github.com/toeverything/AFFiNE/issues/7479 | 2024-07-12 |
| 2 | 29 (26) | Encryption for local storage | https://github.com/toeverything/AFFiNE/issues/5491 | 2024-01-02 |
| 3 | 23 (14) | RTL Text Direction Support | https://github.com/toeverything/AFFiNE/issues/8966 | 2024-11-29 |
| 4 | 20 (16) | Request for supporting Math input and mermaid graph | https://github.com/toeverything/AFFiNE/issues/7450 | 2024-07-08 |
| 5 | 19 (18) | [Feature Request]: Embedding drawio attachments | https://github.com/toeverything/AFFiNE/issues/12785 | 2025-06-11 |
| 6 | 17 (17) | [Feature Request]: Public doc share with edit permissions | https://github.com/toeverything/AFFiNE/issues/13517 | 2025-08-19 |
| 7 | 16 (16) | [Feature Request]: task reminder functionality for pages and databases | https://github.com/toeverything/AFFiNE/issues/12708 | 2025-06-04 |
| 8 | 15 (15) | Proper iPad pencil support | https://github.com/toeverything/AFFiNE/issues/13782 | 2025-10-20 |
| 9 | 15 (8) | [Feature Request] Support creating and updating documents in the MCP server | https://github.com/toeverything/AFFiNE/issues/15112 | 2026-06-15 |
| 10 | 14 (14) | [Bug]: Edgeless Export Frames as Image (PNG/SVG) | https://github.com/toeverything/AFFiNE/issues/12128 | 2025-05-05 |

Top open discussions by upvotes, first 5 (336 open):

| Upvotes / reactions | Title | URL | Opened |
|---|---|---|---|
| 76 / 42 | AI for selfhost | https://github.com/toeverything/AFFiNE/discussions/11722 | 2025-04-15 |
| 52 / 15 | Mass Export of Workspace | https://github.com/toeverything/AFFiNE/discussions/6409 | 2024-03-27 |
| 30 / 0 | Custom Doc Templates | https://github.com/toeverything/AFFiNE/discussions/6178 | 2024-03-08 |
| 25 / 0 | Are there any API Docs / Examples? | https://github.com/toeverything/AFFiNE/discussions/6052 | 2024-03-09 |
| 23 / 3 | Cloud encryption and data storage | https://github.com/toeverything/AFFiNE/discussions/6160 | 2024-03-17 |

## 4. Obsidian Canvas

Stack: Closed source app; built-in core plugin

### Licence

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Obsidian is NOT open source | https://github.com/obsidianmd/obsidian-releases/blob/master/README.md | n/s | 2026-12-23 | "Obsidian is not open source software and this repo DOES NOT contain the source code of Obsidian." |
| Free for all uses, including commercial | https://obsidian.md/license | 2025-02-20 | 2026-12-23 | "Obsidian is free for all purposes, including personal, commercial, and non-profit use." |
| Terms bar derivative works and decompiling | https://obsidian.md/terms | n/s | 2026-12-23 | "disassemble, reverse engineer or decompile the Services or Software" |
| OPEN: plugin API type definitions, MIT text | https://github.com/obsidianmd/obsidian-api/blob/master/LICENSE.md | n/s | 2026-12-23 | "Permission is hereby granted, free of charge" |
| OPEN: JSON Canvas spec and resources, MIT | https://github.com/obsidianmd/jsoncanvas/blob/main/readme.md | n/s | 2026-12-23 | "are open source under the MIT license" |
| Third-party Excalidraw plugin for Obsidian is AGPL-3.0, not made by Obsidian | https://github.com/zsviczian/obsidian-excalidraw-plugin/blob/master/LICENSE | n/s | 2026-12-23 | "GNU AFFERO GENERAL PUBLIC LICENSE" |

### Activity (GitHub API)

| Repo | Stars | Latest release (date) | Last default-branch commit | Archived | GitHub licence id | Main languages | API URL | Accessed |
|---|---|---|---|---|---|---|---|---|
| [obsidianmd/obsidian-releases](https://github.com/obsidianmd/obsidian-releases) | 24,404 | v1.16.2 (2026-12-22) | 2026-12-23 | no | None |  | https://api.github.com/repos/obsidianmd/obsidian-releases | 2026-12-23 |
| [obsidianmd/obsidian-api](https://github.com/obsidianmd/obsidian-api) | 2,371 | none | 2026-12-03 | no | MIT |  | https://api.github.com/repos/obsidianmd/obsidian-api | 2026-12-23 |

The releases repo holds binaries and the plugin list, so its stars and commits do not measure app source activity.

### File format and sync

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Stores `.canvas` files in JSON Canvas | https://obsidian.md/help/plugins/canvas | n/s | 2026-12-23 | "Obsidian saves canvases as .canvas files using the open JSON Canvas format." |
| Sync: optional paid service, or any file sync | https://obsidian.md/sync | n/s | 2026-12-23 | "When you're back online Sync merges changes for you." |

### Features

| Feature: support | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| infinite canvas: yes | https://obsidian.md/help/plugins/canvas | n/s | 2026-12-23 | "It gives you infinite space to lay out notes and connect them" |
| pen/Apple Pencil inking: not in Canvas; top feature request | https://forum.obsidian.md/t/canvas-drawing-and-pencil-or-pen-support/50245 | 2022-12-21 | 2026-12-23 | "having support for Apple Pencil, including things like Scribble support inside notes, would be incredible" |
| connectors/diagrams: yes, labelled lines | https://obsidian.md/help/plugins/canvas | n/s | 2026-12-23 | "Draw lines between cards to show relationships. Add colors and labels" |
| sticky notes: text cards | https://obsidian.md/help/plugins/canvas | n/s | 2026-12-23 | "You can add text-only cards that don't reference a file." |
| tables: through embedded bases | https://obsidian.md/help/plugins/canvas | n/s | 2026-12-23 | "drag the base file from the File explorer into the canvas" |
| frames: groups with label and background | https://obsidian.md/help/plugins/canvas | n/s | 2026-12-23 | "You can show an image behind the cards in a group." |
| collaboration: shared vault, paid Sync for everyone; live co-editing not confirmed | https://obsidian.md/help/sync/collaborate | n/s | 2026-12-23 | "All collaborators must have an active Sync subscription to access a shared vault." |
| web links/embeds: yes | https://obsidian.md/help/plugins/canvas | n/s | 2026-12-23 | "Right-click the canvas and then select Add web page." |
| PDF: embed on canvas; annotation unknown | https://obsidian.md/canvas | n/s | 2026-12-23 | "Embed your notes alongside images, PDFs, videos, audio, and even fully interactive web pages." |
| nested boards: yes | https://obsidian.md/canvas | n/s | 2026-12-23 | "Canvas views can be embedded in notes, and even nested within another Canvas." |
| backlinks: text cards excluded | https://obsidian.md/help/plugins/canvas | n/s | 2026-12-23 | "Text-only cards don't appear in Backlinks." |
| version history: with Sync | https://obsidian.md/sync | n/s | 2026-12-23 | "Obsidian Sync gives you version history for every note" |
| offline: yes | https://obsidian.md/sync | n/s | 2026-12-23 | "Obsidian is designed to work even without an internet connection." |
| end-to-end encryption: with Sync | https://obsidian.md/sync | n/s | 2026-12-23 | "Your data is automatically secured using AES‑256" |
| export formats: PNG, desktop only; `.canvas` is the file itself | https://obsidian.md/help/plugins/canvas | n/s | 2026-12-23 | "You can export a canvas as a PNG image on desktop." |
| platforms: Mac, Windows, Linux, iOS, Android | https://obsidian.md/sync | n/s | 2026-12-23 | "Seamlessly work across Mac, Windows, Linux, iOS, Android" |
| iPad: Canvas works on tablets by touch | https://obsidian.md/help/plugins/canvas | n/s | 2026-12-23 | "When you open a canvas on a phone or tablet, Obsidian shows three hints." |
| API/plugins: yes | https://obsidian.md/canvas | n/s | 2026-12-23 | "Our API makes it easy to create plugins that add new capabilities to Canvas." |

Unknown (not documented in the sources opened): shape recognition; handwriting search/conversion; mind maps; layers; comments; voting/timer; image tools; AI features. Search within a canvas and canvas templates are open requests (table below).

### Price

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| App is free | https://obsidian.md/license | 2025-02-20 | 2026-12-23 | "You can download and use Obsidian for free, forever, for any purpose" |
| Sync USD 4 per user per month billed annually, USD 5 monthly | https://obsidian.md/pricing | n/s | 2026-12-23 | "Per user, per month, billed annually" |
| Publish USD 8 per site per month annually, USD 10 monthly | https://obsidian.md/pricing | n/s | 2026-12-23 | "Per site, per month, billed annually" |
| Commercial licence optional, USD 50 per user per year | https://obsidian.md/pricing | n/s | 2026-12-23 | "You are not required to pay for a commercial license" |
| Catalyst USD 25 one-time | https://obsidian.md/pricing | n/s | 2026-12-23 | "One-time payment" |

### Most-reacted requests

Obsidian takes requests on its forum, not GitHub. Ten open feature requests tagged `canvas`, ordered by likes on the first post (https://forum.obsidian.md/tag/canvas.json?order=op_likes). Accessed 2026-12-23.

| # | Likes on request (whole thread) | Title | URL | Opened |
|---|---|---|---|---|
| 1 | 188 (511) | Canvas — Drawing and Pencil or Pen support | https://forum.obsidian.md/t/canvas-drawing-and-pencil-or-pen-support/50245 | 2022-12-21 |
| 2 | 116 (159) | Canvas: Process / Support tags in cards | https://forum.obsidian.md/t/canvas-process-support-tags-in-cards/51315 | 2023-01-03 |
| 3 | 104 (184) | Canvas: Add properties/YAML tied to a canvas (as a whole) | https://forum.obsidian.md/t/canvas-add-properties-yaml-tied-to-a-canvas-as-a-whole/49619 | 2022-12-13 |
| 4 | 100 (179) | Show a complete preview of the canvas (including text) when a canvas is embedded in a note | https://forum.obsidian.md/t/show-a-complete-preview-of-the-canvas-including-text-when-a-canvas-is-embedded-in-a-note/51614 | 2023-01-06 |
| 5 | 73 (145) | [With demo] Canvas: Hotkeys for adding items, navigating and changing color | https://forum.obsidian.md/t/with-demo-canvas-hotkeys-for-adding-items-navigating-and-changing-color/49318 | 2022-12-10 |
| 6 | 55 (114) | Canvas: collapsable groups | https://forum.obsidian.md/t/canvas-collapsable-groups/49542 | 2022-12-12 |
| 7 | 50 (99) | Local Find / Search within Canvas | https://forum.obsidian.md/t/local-find-search-within-canvas/51936 | 2023-01-10 |
| 8 | 49 (84) | Canvas element arrangement: bring-to-front, send-to-back | https://forum.obsidian.md/t/canvas-element-arrangement-bring-to-front-send-to-back/50140 | 2022-12-20 |
| 9 | 44 (83) | Canvas: Ability to link to a specific group / a selected section / a card of a Canvas | https://forum.obsidian.md/t/canvas-ability-to-link-to-a-specific-group-a-selected-section-a-card-of-a-canvas/49779 | 2022-12-15 |
| 10 | 39 (43) | Templates for Canvas | https://forum.obsidian.md/t/templates-for-canvas/50196 | 2022-12-21 |

## 5. JSON Canvas (format)

Stack: Specification and website; no app

### Licence

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Licence is MIT. OSI-approved. No restriction beyond keeping the notice | https://github.com/obsidianmd/jsoncanvas/blob/main/LICENSE | n/s | 2026-12-23 | "Permission is hereby granted, free of charge" |
| Explicit invitation to implement | https://github.com/obsidianmd/jsoncanvas/blob/main/readme.md | n/s | 2026-12-23 | "JSON Canvas can be implemented freely as an import, export, and storage format for any app or tool" |

### Activity (GitHub API)

| Repo | Stars | Latest release (date) | Last default-branch commit | Archived | GitHub licence id | Main languages | API URL | Accessed |
|---|---|---|---|---|---|---|---|---|
| [obsidianmd/jsoncanvas](https://github.com/obsidianmd/jsoncanvas) | 4,128 | none | 2026-12-08 | no | MIT | JavaScript, CSS, HTML | https://api.github.com/repos/obsidianmd/jsoncanvas | 2026-12-23 |

### File format and sync

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Version 1.0, two arrays | https://jsoncanvas.org/spec/1.0/ | 2024-03-11 | 2026-12-23 | "The top level of JSON Canvas contains two arrays" |
| Only four node types: no ink, shape, sticky, table, rotation, lock or comment [INFERENCE from full spec] | https://jsoncanvas.org/spec/1.0/ | 2024-03-11 | 2026-12-23 | "Nodes may be text, files, links, or groups." |
| Sizes and positions are whole pixels | https://jsoncanvas.org/spec/1.0/ | 2024-03-11 | 2026-12-23 | "is the width of the node in pixels" |
| Authors call it conservative | https://obsidian.md/blog/json-canvas/ | 2024-03-11 | 2026-12-23 | "it does not support every feature that canvas apps may want to implement" |
| Adoption list includes Obsidian, Kinopio, Flowchart Fun, OrgPad | https://github.com/obsidianmd/jsoncanvas/blob/main/docs/apps.md | n/s | 2026-12-23 | "JSON Canvas is supported by the following apps and tools." |

### Features

| Feature: support | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| connectors: yes, edges with side, arrow end, colour, label | https://jsoncanvas.org/spec/1.0/ | 2024-03-11 | 2026-12-23 | "Edges are lines that connect one node to another." |
| frames: groups only | https://jsoncanvas.org/spec/1.0/ | 2024-03-11 | 2026-12-23 | "Group type nodes are used as a visual container for nodes within it." |
| web links: yes | https://jsoncanvas.org/spec/1.0/ | 2024-03-11 | 2026-12-23 | "Link type nodes reference a URL." |
| PDF/images: by file path, not embedded | https://jsoncanvas.org/spec/1.0/ | 2024-03-11 | 2026-12-23 | "File type nodes reference other files or attachments, such as images, videos, etc." |

Unknown (not documented in the sources opened): all app features are not applicable to a file format. A shape node is only a proposal (issue 55). No version field (issue 8).

### Price

Not applicable.

Note: No GitHub releases or discussions.

### Most-reacted requests

Top 10 open issues by total reactions (23 open issues). Titles are verbatim. Accessed 2026-12-23.

| # | Reactions (thumbs up) | Title | URL | Opened |
|---|---|---|---|---|
| 1 | 12 (12) | Properly reference standards JSON Canvas is based on | https://github.com/obsidianmd/jsoncanvas/issues/26 | 2024-03-16 |
| 2 | 10 (10) | Proposal: canvasz — a zipped canvas file, which packages a the markdown files along with it | https://github.com/obsidianmd/jsoncanvas/issues/38 | 2024-03-28 |
| 3 | 10 (10) | Version property | https://github.com/obsidianmd/jsoncanvas/issues/8 | 2024-03-12 |
| 4 | 5 (5) | Proposal: Shape Node | https://github.com/obsidianmd/jsoncanvas/issues/55 | 2025-03-23 |
| 5 | 4 (3) | Custom node types or additional metadata? | https://github.com/obsidianmd/jsoncanvas/issues/13 | 2024-03-12 |
| 6 | 4 (4) | node width and height should be optional | https://github.com/obsidianmd/jsoncanvas/issues/15 | 2024-03-13 |
| 7 | 3 (0) | Diagram Types | https://github.com/obsidianmd/jsoncanvas/issues/7 | 2024-03-12 |
| 8 | 3 (3) | Create JSON Schema to further define and constrain the spec. | https://github.com/obsidianmd/jsoncanvas/issues/10 | 2024-03-12 |
| 9 | 3 (3) | Node Based Editing | https://github.com/obsidianmd/jsoncanvas/issues/2 | 2024-03-11 |
| 10 | 2 (2) | are file nodes always local relative paths? | https://github.com/obsidianmd/jsoncanvas/issues/17 | 2024-03-13 |

No open GitHub discussions.

## 6. Rnote

Stack: Rust, GTK4/libadwaita

### Licence

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| LICENSE file is GPL version 3. OSI-approved strong copyleft; commercial use allowed, no watermark | https://github.com/flxzt/rnote/blob/main/LICENSE | 2007-06-29 (licence) | 2026-12-23 | "GNU GENERAL PUBLIC LICENSE Version 3, 29 June 2007" |
| Crate metadata: GPL-3.0-or-later, engine included | https://github.com/flxzt/rnote/blob/main/Cargo.toml | n/s | 2026-12-23 | "license = "GPL-3.0-or-later"" |
| Copyleft covers a whole derived app | https://github.com/flxzt/rnote/blob/main/LICENSE | 2007-06-29 (licence) | 2026-12-23 | "You must license the entire work, as a whole, under this License" |

### Activity (GitHub API)

| Repo | Stars | Latest release (date) | Last default-branch commit | Archived | GitHub licence id | Main languages | API URL | Accessed |
|---|---|---|---|---|---|---|---|---|
| [flxzt/rnote](https://github.com/flxzt/rnote) | 12,013 | v0.14.2 (2026-05-01) | 2026-12-22 | no | GPL-3.0 | Rust, Meson, Just | https://api.github.com/repos/flxzt/rnote | 2026-12-23 |

### File format and sync

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| `.rnote` is gzipped JSON | https://github.com/flxzt/rnote/blob/main/README.md | n/s | 2026-12-23 | "The .rnote file format is a gzipped json file." |
| Format not stable | https://github.com/flxzt/rnote/blob/main/README.md | n/s | 2026-12-23 | "The file format is still unstable. It might change and break compatibility between versions." |

### Features

| Feature: support | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| infinite canvas: yes | https://github.com/flxzt/rnote/blob/main/README.md | n/s | 2026-12-23 | "fixed pages, continuous vertical, infinite in every direction" |
| pen inking: yes, pressure; Apple Pencil not applicable | https://github.com/flxzt/rnote/blob/main/README.md | n/s | 2026-12-23 | "Pressure-sensitive stylus input with different and configurable stroke styles" |
| shape recognition: requested, open | https://github.com/flxzt/rnote/issues/120 | 2022-02-20 | 2026-12-23 | "Add shape recognition" (state open, 24 reactions) |
| handwriting conversion: requested, open | https://github.com/flxzt/rnote/issues/327 | 2022-10-27 | 2026-12-23 | "Text/Math Recognition" (state open, 18 reactions) |
| shapes: manual shape tool | https://github.com/flxzt/rnote/blob/main/README.md | n/s | 2026-12-23 | "Create many different shapes with the shape tool" |
| layers: requested, open | https://github.com/flxzt/rnote/issues/1253 | 2024-10-14 | 2026-12-23 | "Add layers to document" (state open, 24 reactions) |
| real-time collaboration: requested, open since 2021 | https://github.com/flxzt/rnote/issues/2 | 2021-10-01 | 2026-12-23 | "Collaboration feature" (state open, 6 reactions) |
| PDF import: yes, onto canvas | https://github.com/flxzt/rnote/blob/main/README.md | n/s | 2026-12-23 | "Pdf, Bitmap and Svg image import" |
| PDF annotation mode: requested, open | https://github.com/flxzt/rnote/issues/153 | 2022-05-04 | 2026-12-23 | "PDF annotation mode" (state open, 63 reactions) |
| search: requested, open | https://github.com/flxzt/rnote/issues/224 | 2022-07-17 | 2026-12-23 | "text search feature (with highlighting)" (state open, 15 reactions) |
| offline: local desktop files, no service [INFERENCE] | https://github.com/flxzt/rnote/blob/main/README.md | n/s | 2026-12-23 | "Save and load the documents in the native .rnote file format" |
| export formats: SVG, PDF, Xopp, PNG, JPEG | https://github.com/flxzt/rnote/blob/main/README.md | n/s | 2026-12-23 | "Documents can be exported to Svg, Pdf and Xopp." |
| platforms: Linux, macOS (community build), Windows | https://github.com/flxzt/rnote/blob/main/README.md | n/s | 2026-12-23 | "the app is available on MacOS as an app bundle" |
| iPad: not available; requested | https://github.com/flxzt/rnote/issues/1499 | 2025-08-27 | 2026-12-23 | "Great addition if it can be used in an Ipad" (state open, 1 reactions) |
| API/plugins: command line only | https://github.com/flxzt/rnote/blob/main/README.md | n/s | 2026-12-23 | "CLI for automation" |

Unknown (not documented in the sources opened): connectors that follow shapes; mind maps; sticky notes; tables; frames/presentation; templates; comments; voting/timer; web embeds; image tools; AI features; nested boards/backlinks; version history; end-to-end encryption. Self-hosting not applicable.

### Price

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| No paid tier found; donations only | https://github.com/flxzt/rnote/blob/main/README.md | n/s | 2026-12-23 | "A huge thanks to the contributors, translators and to all that donated." |

### Most-reacted requests

Top 10 open issues by total reactions (412 open issues). Titles are verbatim. Accessed 2026-12-23.

| # | Reactions (thumbs up) | Title | URL | Opened |
|---|---|---|---|---|
| 1 | 65 (65) | Android Version | https://github.com/flxzt/rnote/issues/390 | 2022-12-04 |
| 2 | 63 (60) | PDF annotation mode | https://github.com/flxzt/rnote/issues/153 | 2022-05-04 |
| 3 | 36 (36) | Make all shortcuts customizable | https://github.com/flxzt/rnote/issues/590 | 2023-03-29 |
| 4 | 25 (25) | Partial Erasing of Shapes | https://github.com/flxzt/rnote/issues/596 | 2023-03-30 |
| 5 | 24 (24) | Consider applying for GNOME Circle. | https://github.com/flxzt/rnote/issues/30 | 2022-01-09 |
| 6 | 24 (24) | Add shape recognition | https://github.com/flxzt/rnote/issues/120 | 2022-02-20 |
| 7 | 24 (24) | Add layers to document | https://github.com/flxzt/rnote/issues/1253 | 2024-10-14 |
| 8 | 22 (22) | Markdown Support | https://github.com/flxzt/rnote/issues/659 | 2023-05-05 |
| 9 | 20 (20) | Implement helper tools like ruler, protractor, .. | https://github.com/flxzt/rnote/issues/147 | 2022-04-18 |
| 10 | 18 (16) | Text/Math Recognition | https://github.com/flxzt/rnote/issues/327 | 2022-10-27 |

Top open discussions by upvotes, first 5 (146 open):

| Upvotes / reactions | Title | URL | Opened |
|---|---|---|---|
| 19 / 6 | More keyboard shortcuts | https://github.com/flxzt/rnote/discussions/234 | 2022-07-31 |
| 9 / 0 | Just a Thank you. | https://github.com/flxzt/rnote/discussions/1520 | 2025-09-10 |
| 8 / 8 | Auto export to svg/integration with obsidian. | https://github.com/flxzt/rnote/discussions/1133 | 2024-07-04 |
| 7 / 0 | any plans for android version? | https://github.com/flxzt/rnote/discussions/756 | 2023-07-26 |
| 7 / 0 | Color Palettes, Pie Menus, Radical control, Stickers | https://github.com/flxzt/rnote/discussions/1616 | 2026-01-05 |

## 7. Xournal++

Stack: C++, GTK, Lua plugins

### Licence

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| LICENSE file is GPL version 2. OSI-approved strong copyleft; commercial use allowed, no watermark | https://github.com/xournalpp/xournalpp/blob/master/LICENSE | June 1991 (licence) | 2026-12-23 | "GNU GENERAL PUBLIC LICENSE Version 2, June 1991" |
| Source headers say "or later" | https://github.com/xournalpp/xournalpp/blob/master/src/core/control/shaperecognizer/ShapeRecognizer.h | n/s | 2026-12-23 | "@license GNU GPLv2 or later" |
| Copyright file agrees | https://github.com/xournalpp/xournalpp/blob/master/copyright.txt | n/s | 2026-12-23 | "License: GPL-2+" |

### Activity (GitHub API)

| Repo | Stars | Latest release (date) | Last default-branch commit | Archived | GitHub licence id | Main languages | API URL | Accessed |
|---|---|---|---|---|---|---|---|---|
| [xournalpp/xournalpp](https://github.com/xournalpp/xournalpp) | 15,859 | v1.3.8 (2026-09-26) | 2026-12-23 | no | GPL-2.0 | C++, Lua, CMake | https://api.github.com/repos/xournalpp/xournalpp | 2026-12-23 |

### File format and sync

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| `.xopp` is gzipped XML | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "The file extension .xopp is a gzipped XML file." |
| PDF background is external, link can break | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "PDFs are not embedded into the file, so if the PDF is deleted, the background is lost." |
| A bundled format is being introduced; no sync or collaboration design documented | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "new file format that can efficiently store attached PDF files and other attachments internally" |

### Features

| Feature: support | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| infinite canvas: no, page based; requested, open | https://github.com/xournalpp/xournalpp/issues/1174 | 2019-05-25 | 2026-12-23 | "Infinity canvas" (state open, 113 reactions) |
| pen inking: yes, pressure | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "Supports pressure-sensitive styluses and digital pen tables" |
| shape recognition: yes | https://xournalpp.github.io/guide/tools/pen/ | n/s | 2026-12-23 | "it will attempt to convert every stroke upon completion into either" |
| handwriting conversion: requested, open | https://github.com/xournalpp/xournalpp/issues/2152 | 2020-08-08 | 2026-12-23 | "Recognition of handwritten text" (state open, 25 reactions) |
| shapes: yes, no attached connectors documented | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "Shape drawing (line, arrow, circle, rectangle, spline)" |
| layers: yes | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "layers (can be individually hidden/edited)" |
| templates: page templates | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "Page template definitions" |
| real-time collaboration: requested, open | https://github.com/xournalpp/xournalpp/issues/2548 | 2020-12-17 | 2026-12-23 | "Collaboration mode" (state open, 12 reactions) |
| web links: follows PDF links | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "Follow links from the background PDF" |
| PDF import and annotation: yes, core strength | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "Annotate on top of PDFs" |
| PDF limits: exported ink is not editable | https://xournalpp.github.io/guide/pdfs/ | n/s | 2026-12-23 | "Once you export annotations to PDF format, the annotations in the PDF file cannot be edited." |
| image tools: insertion; cropping is an open request (issue 1842) | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "Enhanced support for image insertion" |
| search: PDF text | https://xournalpp.github.io/guide/pdfs/ | n/s | 2026-12-23 | "allow you to search for the given text on all PDF pages" |
| version history: autosave and backup only | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "Bug reporting, auto-save, and auto backup tools" |
| export formats: SVG, PNG, PDF, xoj | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "Export to a variety of formats including SVG, PNG and PDF" |
| import formats: xoj, xopp, PDF, images | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "Xournal++ is able to read .xoj files" |
| platforms: Linux, macOS, Windows | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "We provide binaries for Debian, Ubuntu, macOS and Windows." |
| iPad: never published | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "the iOS app is not published yet in the Apple App Store" |
| mobile port: abandoned | https://xournalpp.github.io/community/other-software/ | n/s | 2026-12-23 | "Currently Xournal++ mobile is unmaintained and no new features have been added since March 2021." |
| API/plugins: Lua | https://github.com/xournalpp/xournalpp/blob/master/README.md | n/s | 2026-12-23 | "Plugins using Lua scripting" |

Unknown (not documented in the sources opened): mind maps; sticky notes; tables; frames/presentation; comments; voting/timer; AI features; nested boards/backlinks; end-to-end encryption. Self-hosting not applicable.

### Price

No paid tier found in the sources opened.

Note: No paid tier found.

### Most-reacted requests

Top 10 open issues by total reactions (1,147 open issues). Titles are verbatim. Accessed 2026-12-23.

| # | Reactions (thumbs up) | Title | URL | Opened |
|---|---|---|---|---|
| 1 | 256 (197) | Configurable shortcuts/keybindings | https://github.com/xournalpp/xournalpp/issues/919 | 2019-02-22 |
| 2 | 113 (109) | Infinity canvas | https://github.com/xournalpp/xournalpp/issues/1174 | 2019-05-25 |
| 3 | 65 (65) | Rotate pdf pages | https://github.com/xournalpp/xournalpp/issues/1883 | 2020-04-21 |
| 4 | 39 (39) | Crop imported images | https://github.com/xournalpp/xournalpp/issues/1842 | 2020-04-07 |
| 5 | 33 (26) | Draw straight line with highlighter when pressing a modifier (CTRL or SHIFT) | https://github.com/xournalpp/xournalpp/issues/1771 | 2020-03-13 |
| 6 | 32 (32) | Keyboard + pen: Hold key for temporary tool activation | https://github.com/xournalpp/xournalpp/issues/2310 | 2020-10-11 |
| 7 | 32 (28) | Add feature to insert vertical space and move content of PDF to make space for notes | https://github.com/xournalpp/xournalpp/issues/1698 | 2020-01-07 |
| 8 | 30 (30) | Organize notes into notebooks | https://github.com/xournalpp/xournalpp/issues/799 | 2019-01-21 |
| 9 | 28 (18) | Promoting xournalpp | https://github.com/xournalpp/xournalpp/issues/2045 | 2020-06-07 |
| 10 | 25 (25) | Recognition of handwritten text | https://github.com/xournalpp/xournalpp/issues/2152 | 2020-08-08 |

Top open discussions by upvotes, first 5 (566 open):

| Upvotes / reactions | Title | URL | Opened |
|---|---|---|---|
| 22 / 51 | Redesign Xournal++ with Gtk4/libadwaita | https://github.com/xournalpp/xournalpp/discussions/4561 | 2023-01-04 |
| 10 / 0 | Laser pointer | https://github.com/xournalpp/xournalpp/discussions/2643 | 2021-01-09 |
| 10 / 12 | Comments feature for PDF | https://github.com/xournalpp/xournalpp/discussions/2681 | 2021-01-19 |
| 9 / 66 | Please don't use LibAdwaita library | https://github.com/xournalpp/xournalpp/discussions/5301 | 2023-10-28 |
| 8 / 0 | How to rotate a page | https://github.com/xournalpp/xournalpp/discussions/5472 | 2024-01-23 |

## 8. Saber

Stack: Dart/Flutter; perfect_freehand strokes; $1 unistroke recogniser

### Licence

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| LICENSE file is GPL version 3. OSI-approved strong copyleft; commercial use allowed, no watermark. "Or later" wording not checked | https://github.com/saber-notes/saber/blob/main/LICENSE.md | 2007-06-29 (licence) | 2026-12-23 | "GNU GENERAL PUBLIC LICENSE Version 3, 29 June 2007" |
| GPL text itself bars use inside proprietary programs | https://github.com/saber-notes/saber/blob/main/LICENSE.md | 2007-06-29 (licence) | 2026-12-23 | "does not permit incorporating your program into proprietary programs" |

### Activity (GitHub API)

| Repo | Stars | Latest release (date) | Last default-branch commit | Archived | GitHub licence id | Main languages | API URL | Accessed |
|---|---|---|---|---|---|---|---|---|
| [saber-notes/saber](https://github.com/saber-notes/saber) | 5,206 | v1.38.0 (2026-11-21) | 2026-12-21 | no | GPL-3.0 | Dart, C++, CMake | https://api.github.com/repos/saber-notes/saber | 2026-12-23 |

### File format and sync

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Native note format `.sbn2`, BSON, versioned | https://github.com/saber-notes/saber/blob/main/lib/data/editor/editor_core_info.dart | n/s | 2026-12-23 | "static const sbnVersion = 19;" |
| Sync: Nextcloud over WebDAV, whole files, newer file wins [INFERENCE from code] | https://github.com/saber-notes/saber/blob/main/lib/data/nextcloud/saber_syncer.dart | n/s | 2026-12-23 | "Remote file is newer or doesn't exist locally" |
| Client-side encryption before upload | https://github.com/saber-notes/saber/blob/main/lib/i18n/en.i18n.yaml | n/s | 2026-12-23 | ""scrambles" your data before it ever reaches the cloud" |

### Features

| Feature: support | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| infinite canvas: no, paged; top request, open | https://github.com/saber-notes/saber/issues/88 | 2022-11-29 | 2026-12-23 | "Pageless mode" (state open, 87 reactions) |
| pen inking: yes, built for handwriting | https://github.com/saber-notes/saber/blob/main/README.md | n/s | 2026-12-23 | "Saber is the notes app built for handwriting." |
| pen: finger drawing off when stylus seen | https://github.com/saber-notes/saber/blob/main/lib/i18n/en.i18n.yaml | n/s | 2026-12-23 | "Turn off finger drawing when a stylus is detected" |
| Apple Pencil double-tap: requested, open | https://github.com/saber-notes/saber/issues/1303 | 2024-06-30 | 2026-12-23 | "Apple Pencil double tap to switch between pen and eraser iPadOS" (state open, 23 reactions) |
| shape recognition: yes, shape pen | https://github.com/saber-notes/saber/blob/main/pubspec.yaml | n/s | 2026-12-23 | "one_dollar_unistroke_recognizer" |
| handwriting search/conversion and note search: requested, open | https://github.com/saber-notes/saber/issues/711 | 2023-06-15 | 2026-12-23 | "There is no search function at the moment" (state open, 39 reactions) |
| layers: requested, open | https://github.com/saber-notes/saber/issues/409 | 2023-02-24 | 2026-12-23 | "Layers (a beamer-like feature)" (state open, 0 reactions) |
| PDF import: yes | https://github.com/saber-notes/saber/blob/main/lib/i18n/en.i18n.yaml | n/s | 2026-12-23 | "Please select an sbn, sbn2, sba, or pdf file." |
| PDFs can be written on and inverted | https://github.com/saber-notes/saber/blob/main/README.md | n/s | 2026-12-23 | "Images and PDFs are also inverted, so you can still use a digital printout" |
| offline: files local first, sync optional [INFERENCE] | https://github.com/saber-notes/saber/blob/main/lib/data/nextcloud/saber_syncer.dart | n/s | 2026-12-23 | "Local file is newer, do nothing" |
| end-to-end encryption: yes, separate password | https://github.com/saber-notes/saber/blob/main/README.md | n/s | 2026-12-23 | "Saber uses a dual-password system to protect your notes from anyone but you" |
| export formats: SBA, PDF, PNG | https://github.com/saber-notes/saber/blob/main/lib/components/toolbar/export_bar.dart | n/s | 2026-12-23 | "required this.exportAsPng" |
| platforms: iPhone, iPad, Mac in App Store | https://apps.apple.com/us/app/saber-handwritten-notes/id1671523739 | v1.38.0, Nov 22 | 2026-12-23 | "iPhone, iPad, Mac" |
| platforms: also Android, Windows, Linux | https://github.com/saber-notes/saber/blob/main/README.md | n/s | 2026-12-23 | "Saber is available across all your devices, large and small" |
| self-hosting: own Nextcloud | https://github.com/saber-notes/saber/blob/main/README.md | n/s | 2026-12-23 | "another server, or even host your own" |

Unknown (not documented in the sources opened): connectors/diagrams; mind maps; sticky notes; tables; frames/presentation; templates; real-time collaboration; comments; voting/timer; web embeds; image tools; AI features; backlinks; version history; API/plugins.

### Price

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| App free; server storage 5 GB free | https://github.com/saber-notes/saber/blob/main/pricing.md | n/s | 2026-12-23 | "All accounts by default get 5GB of storage." |
| USD 5 or more per month: 50 GB (flat, per account) | https://github.com/saber-notes/saber/blob/main/pricing.md | n/s | 2026-12-23 | "Sponsor me $5 or more per month for 50GB of storage." |
| USD 7 or more per month: 100 GB | https://github.com/saber-notes/saber/blob/main/pricing.md | n/s | 2026-12-23 | "Sponsor me $7 or more per month for 100GB of storage." |

Note: App Store rating 3.9 from 22 US ratings. Saber shows a GPL-3.0 app can be on the App Store, but no App Store exception was found in its LICENSE; its author can license his own code separately [INFERENCE].

### Most-reacted requests

Top 10 open issues by total reactions (405 open issues). Titles are verbatim. Accessed 2026-12-23.

| # | Reactions (thumbs up) | Title | URL | Opened |
|---|---|---|---|---|
| 1 | 87 (77) | Pageless mode | https://github.com/saber-notes/saber/issues/88 | 2022-11-29 |
| 2 | 55 (55) | Saving files in custom data dir not working | https://github.com/saber-notes/saber/issues/1223 | 2024-04-21 |
| 3 | 47 (37) | Allow Text Field To Be Created Anywhere On A Page | https://github.com/saber-notes/saber/issues/486 | 2023-03-20 |
| 4 | 39 (39) | Handwriting recognition | https://github.com/saber-notes/saber/issues/711 | 2023-06-15 |
| 5 | 26 (26) | Erase parts of a line | https://github.com/saber-notes/saber/issues/40 | 2022-10-17 |
| 6 | 23 (23) | Apple Pencil double tap to switch between pen and eraser iPadOS | https://github.com/saber-notes/saber/issues/1303 | 2024-06-30 |
| 7 | 22 (22) | Landscape Page Orientation | https://github.com/saber-notes/saber/issues/829 | 2023-07-20 |
| 8 | 15 (12) | S-Pen button switches tool to Erase, but not erasing | https://github.com/saber-notes/saber/issues/1410 | 2024-12-14 |
| 9 | 14 (14) | Allow moving strokes from one page to another | https://github.com/saber-notes/saber/issues/405 | 2023-02-23 |
| 10 | 13 (12) | Add option to auto-export all notes to pdf | https://github.com/saber-notes/saber/issues/180 | 2022-12-28 |

Top open discussions by upvotes, first 5 (76 open):

| Upvotes / reactions | Title | URL | Opened |
|---|---|---|---|
| 11 / 3 | Moving selection to different page - is it possible? | https://github.com/saber-notes/saber/discussions/979 | 2023-10-28 |
| 9 / 6 | Putting text anywhere on the page | https://github.com/saber-notes/saber/discussions/1353 | 2024-09-08 |
| 8 / 0 | PDF annotations | https://github.com/saber-notes/saber/discussions/1168 | 2024-03-15 |
| 6 / 0 | Onyx Boox handwriting optimisation for Saber | https://github.com/saber-notes/saber/discussions/1152 | 2024-03-03 |
| 6 / 0 | Feature Requests for Improved Usability in Saber App | https://github.com/saber-notes/saber/discussions/1424 | 2025-02-14 |

## 9. Lorien

Stack: GDScript, Godot 4 (release 0.6.0 is Godot 3)

### Licence

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Licence is MIT. OSI-approved. No production, watermark or commercial restriction | https://github.com/mbrlabs/Lorien/blob/main/LICENSE | n/s | 2026-12-23 | "Permission is hereby granted, free of charge" |

### Activity (GitHub API)

| Repo | Stars | Latest release (date) | Last default-branch commit | Archived | GitHub licence id | Main languages | API URL | Accessed |
|---|---|---|---|---|---|---|---|---|
| [mbrlabs/Lorien](https://github.com/mbrlabs/Lorien) | 6,923 | v0.6.0 (2023-11-06) | 2025-09-22 | no | MIT | GDScript, GDShader | https://api.github.com/repos/mbrlabs/Lorien | 2026-12-23 |

### File format and sync

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Compressed binary: per stroke colour, size, float points, 8-bit pressure | https://github.com/mbrlabs/Lorien/blob/main/lorien/ProjectManager/Serializer.gd | n/s | 2026-12-23 | "const COMPRESSION_METHOD = FileAccess.COMPRESSION_DEFLATE" |
| Format may change | https://github.com/mbrlabs/Lorien/blob/main/README.md | n/s | 2026-12-23 | "The savefile format might also change in the future." |

### Features

| Feature: support | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| infinite canvas: yes | https://github.com/mbrlabs/Lorien/blob/main/README.md | n/s | 2026-12-23 | "infinite canvas drawing/note-taking app that is focused on performance, small savefiles and simplicity" |
| pen inking: yes, tablet pressure | https://github.com/mbrlabs/Lorien/blob/main/README.md | n/s | 2026-12-23 | "It also supports pressure sensitivity" |
| shapes: line, rectangle, ellipse tools | https://github.com/mbrlabs/Lorien/blob/main/README.md | n/s | 2026-12-23 | "Freehand brush, eraser, line tool, rectangle tool, circle/ellipse tool, selection tool" |
| images: requested, open | https://github.com/mbrlabs/Lorien/issues/100 | 2022-01-04 | 2026-12-23 | "Support for pasting images" (state open, 20 reactions) |
| text boxes: requested, open | https://github.com/mbrlabs/Lorien/issues/63 | 2021-10-01 | 2026-12-23 | "Add Ability to Use Text Boxes Alongside Writing" (state open, 12 reactions) |
| touch pan/zoom: requested, open | https://github.com/mbrlabs/Lorien/issues/165 | 2022-06-20 | 2026-12-23 | "Support panning and zooming on touch screens" (state open, 8 reactions) |
| export formats: SVG | https://github.com/mbrlabs/Lorien/blob/main/README.md | n/s | 2026-12-23 | "SVG export" |
| platforms: desktop only | https://github.com/mbrlabs/Lorien/blob/main/README.md | n/s | 2026-12-23 | "Runs on Windows, Linux & macOS" |
| iPad: not available; requested | https://github.com/mbrlabs/Lorien/issues/30 | 2021-06-18 | 2026-12-23 | "Adding android/ios support" (state open, 11 reactions) |

Unknown (not documented in the sources opened): shape recognition; handwriting search/conversion; connectors; mind maps; sticky notes; tables; frames; layers; templates; comments; voting/timer; embeds; PDF; AI features; backlinks; search; version history; end-to-end encryption; import formats other than its own; API/plugins. Real-time collaboration: only a user prototype ([discussion 51](https://github.com/mbrlabs/Lorien/discussions/51)).

### Price

No paid tier found in the sources opened.

Note: Slow or stalled: last release November 2023, last commit September 2025. Not archived and no notice of abandonment found. No paid tier found.

### Most-reacted requests

Top 10 open issues by total reactions (74 open issues). Titles are verbatim. Accessed 2026-12-23.

| # | Reactions (thumbs up) | Title | URL | Opened |
|---|---|---|---|---|
| 1 | 20 (20) | Support for pasting images | https://github.com/mbrlabs/Lorien/issues/100 | 2022-01-04 |
| 2 | 16 (16) | Image/Sticker placement | https://github.com/mbrlabs/Lorien/issues/198 | 2022-08-17 |
| 3 | 12 (12) | Add Ability to Use Text Boxes Alongside Writing | https://github.com/mbrlabs/Lorien/issues/63 | 2021-10-01 |
| 4 | 11 (8) | Adding android/ios support | https://github.com/mbrlabs/Lorien/issues/30 | 2021-06-18 |
| 5 | 10 (0) | Bump version | https://github.com/mbrlabs/Lorien/issues/343 | 2025-04-03 |
| 6 | 9 (9) | Interactive wheel shortcut | https://github.com/mbrlabs/Lorien/issues/79 | 2021-10-26 |
| 7 | 8 (8) | Export functionality (svg, png, etc.) | https://github.com/mbrlabs/Lorien/issues/93 | 2021-12-03 |
| 8 | 8 (8) | Support panning and zooming on touch screens | https://github.com/mbrlabs/Lorien/issues/165 | 2022-06-20 |
| 9 | 7 (7) | Flatpak? | https://github.com/mbrlabs/Lorien/issues/17 | 2021-06-04 |
| 10 | 6 (6) | Snap to grid | https://github.com/mbrlabs/Lorien/issues/230 | 2023-04-23 |

Top open discussions by upvotes, first 5 (37 open):

| Upvotes / reactions | Title | URL | Opened |
|---|---|---|---|
| 9 / 3 | PLS ADD IMAGE PASTE FUNCTION | https://github.com/mbrlabs/Lorien/discussions/196 | 2022-08-12 |
| 8 / 0 | Add image insert support | https://github.com/mbrlabs/Lorien/discussions/103 | 2022-01-07 |
| 5 / 1 | Zoom using ctrl + middle mouse drag | https://github.com/mbrlabs/Lorien/discussions/69 | 2021-10-08 |
| 4 / 0 | Bookmarks | https://github.com/mbrlabs/Lorien/discussions/262 | 2024-03-11 |
| 4 / 9 | Multiplayer Prototype | https://github.com/mbrlabs/Lorien/discussions/51 | 2021-08-08 |

## 10. OpenBoard

Stack: C++, Qt 6

### Licence

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| LICENSE file is GPL version 3. OSI-approved strong copyleft; commercial use allowed, no watermark | https://github.com/OpenBoard-org/OpenBoard/blob/master/LICENSE | 2007-06-29 (licence) | 2026-12-23 | "GNU GENERAL PUBLIC LICENSE Version 3, 29 June 2007" |
| Version 3 only, with an OpenSSL linking exception | https://github.com/OpenBoard-org/OpenBoard/blob/master/COPYRIGHT | 2010-2013 | 2026-12-23 | "with a specific linking exception for the OpenSSL project's" |

### Activity (GitHub API)

| Repo | Stars | Latest release (date) | Last default-branch commit | Archived | GitHub licence id | Main languages | API URL | Accessed |
|---|---|---|---|---|---|---|---|---|
| [OpenBoard-org/OpenBoard](https://github.com/OpenBoard-org/OpenBoard) | 3,146 | v1.7.7 (2026-03-30) | 2026-12-04 | no | GPL-3.0 | C++, JavaScript, HTML | https://api.github.com/repos/OpenBoard-org/OpenBoard | 2026-12-23 |

### File format and sync

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Native `.ubz`; sets as `.ubx`; PDF and IWB export | https://github.com/OpenBoard-org/OpenBoard/blob/master/resources/i18n/OpenBoard_en.ts | n/s | 2026-12-23 | "Export as UBZ File" |
| No collaboration or sync found; local documents | https://github.com/OpenBoard-org/OpenBoard/blob/master/AGENTS.md | n/s | 2026-12-23 | "Documents are shared between computers, users and OpenBoard versions." |

### Features

| Feature: support | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| infinite canvas: not documented; page based with multiple pages | https://github.com/OpenBoard-org/OpenBoard/blob/master/resources/i18n/OpenBoard_en.ts | n/s | 2026-12-23 | "Create a New Page" |
| pen inking: yes, pressure option | https://github.com/OpenBoard-org/OpenBoard/blob/master/resources/i18n/OpenBoard_en.ts | n/s | 2026-12-23 | "Pen is Pressure Sensitive" |
| shapes: drawing tools requested, open | https://github.com/OpenBoard-org/OpenBoard/issues/128 | 2018-03-29 | 2026-12-23 | "Request: tools for drawing shapes" (state open, 7 reactions) |
| presentation: control and display screens for class | https://openboard.ch/en | n/s | 2026-12-23 | "a dual-screen setup with a pen-tablet display and a beamer" |
| layers: object up/down only | https://github.com/OpenBoard-org/OpenBoard/blob/master/resources/i18n/OpenBoard_en.ts | n/s | 2026-12-23 | "Layer up" |
| real-time collaboration: requested, open | https://github.com/OpenBoard-org/OpenBoard/issues/208 | 2019-03-19 | 2026-12-23 | "Collaborate: share url" (state open, 7 reactions) |
| timer: bundled Stopwatch widget seen in source tree (`resources/library/applications/Stopwatch.wgt`) | https://github.com/OpenBoard-org/OpenBoard/blob/master/README.md | n/s | 2026-12-23 | "Web Widgets are websites that you can place and use directly on the board" |
| web links/embeds: yes | https://github.com/OpenBoard-org/OpenBoard/blob/master/resources/i18n/OpenBoard_en.ts | n/s | 2026-12-23 | "Embed Web Content" |
| PDF import: yes | https://github.com/OpenBoard-org/OpenBoard/blob/master/resources/i18n/OpenBoard_en.ts | n/s | 2026-12-23 | "Portable Document Format (*.pdf)" |
| import formats: JPG, PNG, SVG, UBZ, PDF | https://github.com/OpenBoard-org/OpenBoard/blob/master/resources/i18n/OpenBoard_en.ts | n/s | 2026-12-23 | "supported formats : jpg, png, svg, ubz, pdf" |
| image tools: screen capture | https://github.com/OpenBoard-org/OpenBoard/blob/master/resources/i18n/OpenBoard_en.ts | n/s | 2026-12-23 | "Capture Part of the Screen" |
| export formats: PDF, UBZ, UBX, IWB | https://github.com/OpenBoard-org/OpenBoard/blob/master/resources/i18n/OpenBoard_en.ts | n/s | 2026-12-23 | "Export as IWB File" |
| recording: podcast | https://github.com/OpenBoard-org/OpenBoard/blob/master/resources/i18n/OpenBoard_en.ts | n/s | 2026-12-23 | "Configure Podcast Recording" |
| platforms: Windows, macOS, Debian; no iPad build listed | https://github.com/OpenBoard-org/OpenBoard/blob/master/README.md | n/s | 2026-12-23 | "Windows 10+, macOS 12+ (for both x64_64 and arm64), Debian 12" |
| API/plugins: web widgets | https://github.com/OpenBoard-org/OpenBoard/blob/master/README.md | n/s | 2026-12-23 | "to turn a website to an OpenBoard web widget is really simple" |

Unknown (not documented in the sources opened): shape recognition; handwriting search/conversion; connectors; mind maps; sticky notes; tables as objects; templates; comments; voting; AI features; backlinks; search on the canvas; version history; end-to-end encryption. Self-hosting not applicable.

### Price

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Free | https://openboard.ch/en | n/s | 2026-12-23 | "Get OpenBoard for free" |

### Most-reacted requests

Top 10 open issues by total reactions (419 open issues). Titles are verbatim. Accessed 2026-12-23.

| # | Reactions (thumbs up) | Title | URL | Opened |
|---|---|---|---|---|
| 1 | 40 (40) | keyboard shortcuts are not documented anywhere | https://github.com/OpenBoard-org/OpenBoard/issues/82 | 2017-03-09 |
| 2 | 7 (7) | Collaborate: share url | https://github.com/OpenBoard-org/OpenBoard/issues/208 | 2019-03-19 |
| 3 | 7 (7) | Request: tools for drawing shapes | https://github.com/OpenBoard-org/OpenBoard/issues/128 | 2018-03-29 |
| 4 | 7 (7) | Adding a few shortcuts to speed up editing | https://github.com/OpenBoard-org/OpenBoard/issues/283 | 2020-03-22 |
| 5 | 7 (7) | Wacom cursor is invisible - OpenBoard v1.6.1 - Fedora 34 - Flatpak | https://github.com/OpenBoard-org/OpenBoard/issues/514 | 2021-09-09 |
| 6 | 6 (6) | Correct installation of files according to FHS | https://github.com/OpenBoard-org/OpenBoard/issues/638 | 2022-06-23 |
| 7 | 5 (0) | [Question] Not a question, just a thank you! | https://github.com/OpenBoard-org/OpenBoard/issues/908 | 2024-03-03 |
| 8 | 5 (5) | [Feature Request] A pen cursor would be better than the irritating crosswire cursor! And need the visibility of the pen cursor while writing | https://github.com/OpenBoard-org/OpenBoard/issues/1061 | 2024-08-19 |
| 9 | 4 (4) | Laser pen that automatically erases whatever it wrote after few seconds of inactivity | https://github.com/OpenBoard-org/OpenBoard/issues/643 | 2022-06-24 |
| 10 | 2 (2) | drawing on gnome desktop fails | https://github.com/OpenBoard-org/OpenBoard/issues/209 | 2019-03-20 |

Top open discussions by upvotes, first 5 (100 open):

| Upvotes / reactions | Title | URL | Opened |
|---|---|---|---|
| 4 / 1 | Most useful background patterns | https://github.com/OpenBoard-org/OpenBoard/discussions/1169 | 2024-11-22 |
| 3 / 0 | Show current time in the OpenBoard interface | https://github.com/OpenBoard-org/OpenBoard/discussions/1322 | 2025-08-28 |
| 2 / 0 | Text Tool in Desktop Mode + customizing the shortcuts feature | https://github.com/OpenBoard-org/OpenBoard/discussions/1333 | 2025-09-21 |
| 2 / 7 | straight lines in the desktop toolbar. please!!!! | https://github.com/OpenBoard-org/OpenBoard/discussions/1440 | 2026-02-28 |
| 2 / 0 | New version problem : The cursor disappears when I bring the stylus close to the tablet | https://github.com/OpenBoard-org/OpenBoard/discussions/1506 | 2026-06-24 |

## 11. Drawnix (and Plait)

Stack: TypeScript, React 19, Slate, Plait framework, rough.js

### Licence

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| Licence is MIT. OSI-approved. No production, watermark or commercial restriction | https://github.com/plait-board/drawnix/blob/develop/LICENSE | n/s | 2026-12-23 | "Permission is hereby granted, free of charge" |
| Plait framework is MIT too | https://github.com/worktile/plait/blob/develop/LICENSE | n/s | 2026-12-23 | "Permission is hereby granted, free of charge" |

### Activity (GitHub API)

| Repo | Stars | Latest release (date) | Last default-branch commit | Archived | GitHub licence id | Main languages | API URL | Accessed |
|---|---|---|---|---|---|---|---|---|
| [plait-board/drawnix](https://github.com/plait-board/drawnix) | 15,194 | v0.4.0 (2026-04-19) | 2026-09-07 | no | MIT | TypeScript, SCSS, HTML | https://api.github.com/repos/plait-board/drawnix | 2026-12-23 |
| [worktile/plait](https://github.com/worktile/plait) | 713 | v0.64.6 (2024-08-08) | 2026-12-23 | no | MIT | TypeScript, HTML, SCSS | https://api.github.com/repos/worktile/plait | 2026-12-23 |

### File format and sync

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| `.drawnix` JSON: elements, viewport, theme | https://github.com/plait-board/drawnix/blob/develop/packages/drawnix/src/data/types.ts | n/s | 2026-12-23 | "elements: PlaitElement[];" |
| Format version is 1 | https://github.com/plait-board/drawnix/blob/develop/packages/drawnix/src/constants.ts | n/s | 2026-12-23 | "drawnix: 1" |
| No sync shipped; browser storage | https://github.com/plait-board/drawnix/blob/develop/README_en.md | n/s | 2026-12-23 | "Auto-save (Browser Storage)" |
| Plait data model claims to allow collaboration | https://github.com/worktile/plait/blob/develop/README.md | n/s | 2026-12-23 | "Data model (supports collaboration)" |

### Features

| Feature: support | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| infinite canvas: yes | https://github.com/plait-board/drawnix/blob/develop/README_en.md | n/s | 2026-12-23 | "Infinite Canvas: Zoom, Pan" |
| pen inking: freehand pen and eraser; pressure and Apple Pencil not documented | https://github.com/plait-board/drawnix/blob/develop/packages/drawnix/src/i18n/translations/en.ts | n/s | 2026-12-23 | "'toolbar.pen': 'Pen — P'" |
| connectors/diagrams: yes | https://github.com/plait-board/drawnix/blob/develop/packages/drawnix/src/i18n/translations/en.ts | n/s | 2026-12-23 | "Elbow Arrow Line" |
| mind maps: yes, core feature | https://github.com/plait-board/drawnix/blob/develop/README_en.md | n/s | 2026-12-23 | "Mind Maps and Flowcharts" |
| real-time collaboration: requested, open; README says "collaborative" but none shipped | https://github.com/plait-board/drawnix/issues/131 | 2025-04-18 | 2026-12-23 | "是否有考虑链接分享和协作功能" (state open, 1 reactions) |
| web links: text links | https://github.com/plait-board/drawnix/blob/develop/packages/drawnix/src/i18n/translations/en.ts | n/s | 2026-12-23 | "Insert Link" |
| image tools: insert images | https://github.com/plait-board/drawnix/blob/develop/README_en.md | n/s | 2026-12-23 | "Image Support" |
| offline: data local in browser; PWA requested (issue 218) | https://github.com/plait-board/drawnix/blob/develop/packages/drawnix/src/i18n/translations/en.ts | n/s | 2026-12-23 | "All data is stored locally in your browser" |
| export formats: PNG, JPG, SVG, `.drawnix` | https://github.com/plait-board/drawnix/blob/develop/packages/drawnix/src/i18n/translations/en.ts | n/s | 2026-12-23 | "'menu.exportImage.svg': 'SVG'" |
| import formats: `.drawnix`, Mermaid, Markdown | https://github.com/plait-board/drawnix/blob/develop/README_en.md | n/s | 2026-12-23 | "Support markdown text conversion to mind map" |
| platforms: web; touch | https://github.com/plait-board/drawnix/blob/develop/README_en.md | n/s | 2026-12-23 | "Mobile-friendly" |
| API/plugins: plugin architecture | https://github.com/plait-board/drawnix/blob/develop/README_en.md | n/s | 2026-12-23 | "Plugin-based Architecture - Extensible" |
| self-hosting: Docker image | https://github.com/plait-board/drawnix/blob/develop/README_en.md | n/s | 2026-12-23 | "docker pull pubuzhixing/drawnix:latest" |

Unknown (not documented in the sources opened): handwriting search/conversion; sticky notes (only curly-note shapes seen); tables; frames/presentation; layers; templates; comments; voting/timer; PDF; AI features (roadmap says explore); backlinks; search; version history; end-to-end encryption. Shape recognition is a request ([discussion 304](https://github.com/plait-board/drawnix/discussions/304)); tablet text entry is reported broken ([discussion 338](https://github.com/plait-board/drawnix/discussions/338)).

### Price

No paid tier found in the sources opened.

Note: README calls it "SaaS", but no paid tier or price page was found.

### Most-reacted requests

Top 10 open issues by total reactions (36 open issues). Titles are verbatim. Accessed 2026-12-23.

| # | Reactions (thumbs up) | Title | URL | Opened |
|---|---|---|---|---|
| 1 | 4 (4) | Roadmap (August–December 2026) | https://github.com/plait-board/drawnix/issues/456 | 2026-07-22 |
| 2 | 3 (3) | 【建议】提供PWA支持，实现任务栏常驻。 | https://github.com/plait-board/drawnix/issues/218 | 2025-08-25 |
| 3 | 3 (3) | 思维导图增加以下方向 | https://github.com/plait-board/drawnix/issues/377 | 2026-03-09 |
| 4 | 2 (2) | 建议增加组件对齐功能和新建画布功能 | https://github.com/plait-board/drawnix/issues/413 | 2026-05-15 |
| 5 | 1 (0) | 是否有计划支持vscode插件 | https://github.com/plait-board/drawnix/issues/140 | 2025-05-28 |
| 6 | 1 (1) | 关于手机端画笔反映迟钝 | https://github.com/plait-board/drawnix/issues/179 | 2025-07-20 |
| 7 | 1 (1) | 能否增加tex公式渲染支持 | https://github.com/plait-board/drawnix/issues/251 | 2025-08-27 |
| 8 | 1 (1) | 【建议】支持思维导图转markdown内容 | https://github.com/plait-board/drawnix/issues/297 | 2025-09-14 |
| 9 | 1 (1) | 建议：增加保存和加载(以本地IndexedDB的形式) | https://github.com/plait-board/drawnix/issues/177 | 2025-07-16 |
| 10 | 1 (1) | 是否有考虑链接分享和协作功能 | https://github.com/plait-board/drawnix/issues/131 | 2025-04-18 |

Top open discussions by upvotes, first 5 (9 open):

| Upvotes / reactions | Title | URL | Opened |
|---|---|---|---|
| 10 / 15 | Welcome to drawnix Discussions! | https://github.com/plait-board/drawnix/discussions/245 | 2025-08-27 |
| 3 / 18 | v0.3.0 is now live ! 🚀 | https://github.com/plait-board/drawnix/discussions/298 | 2025-09-14 |
| 2 / 0 | Research real-time collaboration resolution | https://github.com/plait-board/drawnix/discussions/246 | 2025-08-27 |
| 2 / 1 | Ajustes | https://github.com/plait-board/drawnix/discussions/321 | 2025-10-20 |
| 1 / 0 | 平板使用问题-Tablet usage issues | https://github.com/plait-board/drawnix/discussions/338 | 2025-11-14 |

## What a new open-source app could reuse

This is a reading of the licence texts, not legal advice.

### Evidence

| Claim | URL | Page date | Accessed | Verbatim excerpt |
|---|---|---|---|---|
| perfect-freehand (ink strokes) is MIT | https://github.com/steveruizok/perfect-freehand/blob/main/LICENSE | n/s | 2026-12-23 | "Permission is hereby granted, free of charge" |
| Excalidraw already depends on it | https://github.com/excalidraw/excalidraw/blob/master/packages/element/package.json | n/s | 2026-12-23 | ""perfect-freehand": "1.2.0"" |
| Saber uses the Dart port | https://github.com/saber-notes/saber/blob/main/pubspec.yaml | n/s | 2026-12-23 | "perfect_freehand: ^2.5.1" |
| Yjs (CRDT sync) is MIT | https://github.com/yjs/yjs/blob/main/LICENSE | n/s | 2026-12-23 | "The MIT License (MIT)" |
| rough.js (sketch style) is MIT | https://github.com/rough-stuff/rough/blob/master/LICENSE | n/s | 2026-12-23 | "Permission is hereby granted, free of charge" |
| MPL-2.0 allows a larger work under other terms if MPL files stay MPL | https://github.com/toeverything/blocksuite/blob/main/LICENSE | n/s | 2026-12-23 | "You may create and distribute a Larger Work under terms of Your choice" |
| GPL-3.0 bars added restrictions | https://github.com/flxzt/rnote/blob/main/LICENSE | 2007-06-29 (licence) | 2026-12-23 | "You may not impose any further restrictions on the exercise of the" |
| FSF position: App Store terms conflict with every GPL version (advocacy source, about GNU Go; Apple terms may have changed since) | https://www.fsf.org/blogs/licensing/more-about-the-app-store-gpl-enforcement | see page | 2026-12-23 | "Apple's Terms of Service impose restrictive limits on use and distribution" |
| EU court: data file formats are not protected by program copyright | https://curia.europa.eu/site/upload/docs/application/pdf/2012-05/cp120053en.pdf | 2012-05-02 | 2026-12-23 | "neither the functionality of a computer program nor the programming language and the format of data files used in" |

### Conclusions [INFERENCE from the licences above]

| Source | Reuse in an MIT/Apache-style app | Reuse in a GPL-3.0 app | Condition |
|---|---|---|---|
| JSON Canvas format | Yes | Yes | Keep the MIT notice if the spec text or code is copied. Ink, shapes and stickies need extensions |
| Excalidraw code and `.excalidraw` format | Yes | Yes | Keep the MIT notice. Bundled fonts carry their own licences, which were not checked. The Excalidraw+ service is not in the repo |
| perfect-freehand, rough.js, Yjs | Yes | Yes | Keep the MIT notices |
| Drawnix and Plait | Yes | Yes | Keep the MIT notices |
| Lorien | Yes | Yes | Keep the MIT notice. Format is unstable and Godot-specific |
| tldraw v1 (archived) | Yes | Yes | Keep the MIT notice. Unmaintained. Do not use the tldraw name |
| tldraw starter kits | Own code only | Own code only | Kits are MIT but need the restricted SDK to run |
| tldraw SDK | No | No | Every downstream production user needs a key. It cannot be part of a fully open-source app |
| AFFiNE client code | Yes, with care | Yes, with care | Take files outside `packages/backend` and `packages/common/native`. Ask the vendor about the MIT/MPL conflict first |
| AFFiNE back end | No | No | EE licence |
| BlockSuite standalone repo | Yes, as separate MPL files | Yes | Publish changes to MPL files. Newer code lives in the AFFiNE repo |
| Rnote, Saber, OpenBoard code | No | Yes | Derived app must be GPL-3.0 |
| Xournal++ code, including its shape recogniser | No | Yes | "Or later" allows GPL-3.0 |
| `.rnote`, `.xopp`, `.sbn2`, `.ubz` formats | Write an independent reader or writer | Same | Do not copy GPL code. Formats can change; Rnote says its format is unstable |
| Obsidian app | No | No | Closed source. Only the API typings and JSON Canvas are open |

App Store point: GPL code from others is a risk for an iPad app, because the FSF says App Store terms conflict with the GPL. Saber is GPL-3.0 and is on the App Store today, so Apple does not block it in practice. The safer route is permissive dependencies only, or an explicit App Store exception from every copyright holder.

## Gaps and access limits

- docs.affine.pro returned a Cloudflare bot check in the reader and in a throwaway browser. It was not bypassed. AFFiNE feature rows rely on the repo, affine.pro and the App Store.
- gnu.org licence FAQ refused connections. GPL statements rest on the LICENSE files and the FSF post.
- openboard.ch old page URLs return 404; https://openboard.ch/en worked.
- tldraw SDK prices are not public. AFFiNE Pro's monthly-billing price was not visible.
- App Store data is from the US storefront. Exact AFFiNE in-app prices were not readable.
- Apps were not installed or tested, so ink latency and Apple Pencil quality are unmeasured.
- Obsidian forum likes and GitHub reactions are not comparable counts.
- JSON Canvas has few reactions, so its ranking is weak evidence of demand. The same holds for Drawnix and OpenBoard.
