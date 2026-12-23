# 03 - Feature matrix: Freeform vs 26 alternatives

Source data: [`data/matrix.csv`](data/matrix.csv) (783 cells; 29 features x 27 products) with feature definitions in [`data/features.csv`](data/features.csv). Each cell cites its sources by ID in the CSV; this page is generated from that file.

:::important What a cell means
- ● **yes**: a documented, working feature. ◐ **partial**: a limited form, or only on some platforms or plans. $ **paid**: exists but behind a paid tier. ✕ **no**: a source says it is absent, or an open request shows it is absent. · **unknown**: nothing found. **Unknown is not "no".**
- **Freeform "no" is weaker than a competitor "no".** It means the feature is absent from Apple's full Freeform guide ([S001], [S022]), which is 21 iPad pages (Get started plus 20 topics). It is not a vendor statement. Mind maps, templates, voting, nested boards, version history and self-hosting are the cells judged this way.
- 281 of 783 cells (36%) are unknown. Sparsely documented products therefore look weaker than they are; do not rank products by their count of ●.
:::

## Feature summary across the 26 alternatives

Sorted by how many alternatives have it as a plain **yes**.

| ID | Feature | Freeform | yes | partial | paid | no | unknown | Examples of yes |
|---|---|---|---|---|---|---|---|---|
| F214 | Runs beyond Apple platforms (web Windows Android Linux) | ✕ no | 23 | 1 | 0 | 2 | 0 | Miro, FigJam, Mural, Lucidspark |
| F211 | Export to PNG SVG or open file formats | ◐ partial | 22 | 3 | 0 | 0 | 1 | Miro, FigJam, Mural, Lucidspark |
| F001 | Boundless canvas that grows with content and has no page size | ● yes | 21 | 1 | 0 | 2 | 2 | Miro, FigJam, Mural, Lucidspark |
| F010 | Apple Pencil or finger drawing with a pen set (pen marker fill crayon fountain reed watercolor) | ● yes | 18 | 6 | 0 | 1 | 1 | Miro, FigJam, Mural, Lucidspark |
| F050 | Connector arrows that open a shape picker | ● yes | 16 | 3 | 0 | 0 | 7 | Miro, FigJam, Mural, Lucidspark |
| F110 | Real-time shared boards stored in the owner's iCloud | ● yes | 16 | 1 | 0 | 5 | 4 | Miro, FigJam, Mural, Lucidspark |
| F213 | Native iPad app | ● yes | 16 | 1 | 0 | 9 | 0 | Miro, Mural, Lucidspark, Canva Whiteboards |
| F205 | Web links and live embeds | ◐ partial | 15 | 3 | 0 | 0 | 8 | Miro, FigJam, Mural, Lucidspark |
| F202 | Board templates | ✕ no | 14 | 1 | 0 | 0 | 11 | Miro, FigJam, Mural, Lucidspark |
| F212 | Import of other apps' file formats | ◐ partial | 14 | 3 | 0 | 0 | 9 | Miro, FigJam, Lucidspark, Microsoft Whiteboard |
| F206 | PDF import with annotation | ◐ partial | 13 | 7 | 0 | 1 | 5 | Miro, Canva Whiteboards, Concepts, Goodnotes |
| F203 | Threaded comments on items | ◐ partial | 12 | 1 | 2 | 0 | 11 | Miro, FigJam, Mural, Lucidspark |
| F209 | Offline editing | · unknown | 12 | 4 | 0 | 3 | 7 | Canva Whiteboards, Goodnotes, Notability, Heptabase |
| F215 | Public API or plugin system | ◐ partial | 12 | 3 | 0 | 3 | 8 | Miro, FigJam, Mural, Lucidspark |
| F031 | Sticky notes with lists | ● yes | 11 | 1 | 0 | 0 | 14 | Miro, FigJam, Mural, Lucidspark |
| F044 | Hand-drawn strokes smoothed into shapes | ● yes | 10 | 0 | 0 | 3 | 13 | Miro, Lucidspark, Microsoft Whiteboard, Canva Whiteboards |
| F120 | Scenes: saved views to navigate rename reorder and reframe | ● yes | 10 | 6 | 0 | 0 | 10 | Miro, FigJam, Mural, Lucidspark |
| F200 | Mind-map tool | ✕ no | 9 | 5 | 0 | 1 | 11 | Miro, FigJam, Mural, Lucidspark |
| F133 | Search in one board or across all boards (handwriting text shapes filenames) | ● yes | 9 | 3 | 0 | 1 | 13 | Miro, FigJam, Mural, Lucidspark |
| F060 | Tables | ● yes | 8 | 1 | 0 | 4 | 13 | Miro, FigJam, Mural, Lucidspark |
| F073 | Crop mask background removal shadow corners and replace | ● yes | 8 | 6 | 0 | 1 | 11 | Miro, FigJam, Canva Whiteboards, Concepts |
| F080 | Generate image from prompt | $ paid | 7 | 3 | 5 | 2 | 9 | Miro, Lucidspark, Canva Whiteboards, Goodnotes |
| F201 | True layers (named stack with visibility and lock) | ◐ partial | 5 | 2 | 0 | 5 | 14 | Miro, Canva Whiteboards, Concepts, Endless Paper |
| F207 | Nested boards and backlinks | ✕ no | 5 | 8 | 0 | 2 | 11 | Milanote, Heptabase, Scrintal, Allume (Muse) |
| F017 | Handwriting recognised for search copy as text and translate | ● yes | 3 | 2 | 0 | 3 | 18 | Goodnotes, Notability, MyScript Notes (Nebo) |
| F208 | Version history and restore | ✕ no | 2 | 4 | 6 | 4 | 10 | FigJam, Heptabase |
| F210 | End-to-end encryption | ◐ partial | 2 | 0 | 1 | 3 | 20 | Excalidraw, Saber |
| F204 | Voting timer and facilitation tools | ✕ no | 1 | 4 | 2 | 0 | 19 | Mural |
| F216 | Self-hosting | ✕ no | 1 | 4 | 0 | 1 | 20 | Drawnix |

## Full grids

Legend: ● yes, ◐ partial, $ paid, ✕ no, · unknown.

### Canvas, ink and content

| Product | Infinite canvas | Pencil ink | Shape recog. | Handwriting search | Connectors | Mind maps | Sticky notes | Tables | Scenes / present | Layers | Templates | Image tools | Links / embeds | PDF annotate |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **Apple Freeform** | ● | ● | ● | ● | ● | ✕ | ● | ● | ● | ◐ | ✕ | ● | ◐ | ◐ |
| Miro | ● | ● | ● | ◐ | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● |
| FigJam | ● | ● | · | · | ● | ● | ● | ● | ● | · | ● | ● | ● | ◐ |
| Mural | ● | ● | · | ◐ | ● | ● | ● | ● | ● | · | ● | ◐ | ● | ◐ |
| Lucidspark | ● | ● | ● | · | ● | ● | ● | ● | ● | ✕ | ● | ◐ | ● | ◐ |
| Microsoft Whiteboard | ● | ● | ● | · | ◐ | · | ● | · | ◐ | · | ● | · | ● | ◐ |
| Canva Whiteboards | ● | ● | ● | · | ● | ● | ● | ● | ● | ● | ● | ● | · | ● |
| Concepts | ● | ● | ● | · | · | · | · | · | ◐ | ● | · | ● | · | ● |
| Goodnotes | ● | ● | ● | ● | ● | ◐ | ● | ✕ | · | ◐ | ● | · | ● | ● |
| Notability | ● | ● | ● | ● | ● | ◐ | ● | ✕ | · | · | ● | · | · | ● |
| Milanote | ● | ◐ | · | · | ◐ | ◐ | · | ● | ● | · | ● | ● | ● | · |
| Heptabase | ● | ● | · | · | ● | ● | · | ● | ◐ | · | ● | · | · | ● |
| Scrintal | ● | · | · | · | ● | · | · | · | · | · | ● | · | ● | · |
| Allume (Muse) | ◐ | ◐ | · | · | ◐ | · | · | · | · | · | · | · | ◐ | ● |
| Endless Paper | ● | ● | · | · | · | · | · | · | ● | ● | · | ● | ● | ● |
| Kinopio | · | ◐ | · | · | ● | ● | · | · | ◐ | · | ● | · | ● | ◐ |
| MyScript Notes (Nebo) | ● | ● | ● | ● | ● | ◐ | · | · | · | · | · | ◐ | · | ● |
| Excalidraw | ● | ◐ | ✕ | · | ● | ✕ | ● | ✕ | ● | ✕ | ◐ | ● | ● | ✕ |
| tldraw | ● | ● | ✕ | · | ● | ◐ | ● | ✕ | ● | ✕ | · | ● | ● | ◐ |
| AFFiNE | ● | ◐ | · | · | ● | ● | ● | ● | ● | · | ● | · | ● | · |
| Obsidian Canvas | ● | ✕ | · | · | ● | · | ◐ | ◐ | ◐ | · | · | · | ● | ◐ |
| Rnote | ● | ● | ✕ | ✕ | · | · | · | · | · | ✕ | · | · | · | ● |
| Xournal++ | ✕ | ● | ● | ✕ | · | · | · | · | · | ● | ● | ◐ | ◐ | ● |
| Saber | ✕ | ● | ● | ✕ | · | · | · | · | · | ✕ | · | · | · | ● |
| Lorien | ● | ● | · | · | · | · | · | · | · | · | · | ✕ | · | · |
| OpenBoard | · | ● | · | · | · | · | · | · | ◐ | ◐ | · | ◐ | ● | ● |
| Drawnix | ● | ◐ | · | · | ● | ● | · | · | · | · | · | ◐ | ◐ | · |

### Collaboration, intelligence, data and platform

| Product | Live collab | Comments | Vote / timer | AI images | Nested / backlinks | Search | Version history | Offline | E2EE | Export PNG/SVG/open | Import | iPad app | Non-Apple | API / plugins | Self-host |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **Apple Freeform** | ● | ◐ | ✕ | $ | ✕ | ● | ✕ | · | ◐ | ◐ | ◐ | ● | ✕ | ◐ | ✕ |
| Miro | ● | ● | $ | ● | ◐ | ● | $ | ✕ | · | ● | ● | ● | ● | ● | · |
| FigJam | ● | ● | ◐ | $ | ◐ | ● | ● | ◐ | · | ● | ● | ◐ | ● | ● | · |
| Mural | ● | ● | ● | $ | ◐ | ● | $ | ✕ | · | ● | · | ● | ● | ● | · |
| Lucidspark | ● | ● | $ | ● | ◐ | ● | $ | ◐ | · | ● | ● | ● | ● | ● | · |
| Microsoft Whiteboard | ● | ● | ◐ | $ | · | · | ◐ | · | · | ◐ | ● | ✕ | ◐ | · | · |
| Canva Whiteboards | ● | ● | ◐ | ● | · | · | $ | ● | · | ● | ◐ | ● | ● | ● | · |
| Concepts | · | · | · | ◐ | · | ◐ | · | · | · | ● | · | ● | ● | · | · |
| Goodnotes | ● | ● | · | ● | ◐ | · | ✕ | ● | · | · | · | ● | ● | ✕ | · |
| Notability | ● | ● | · | ● | ✕ | · | ◐ | ● | · | ● | ● | ● | ● | ◐ | · |
| Milanote | ● | ● | · | ✕ | ● | ● | ✕ | ✕ | · | ● | ● | ● | ● | ✕ | · |
| Heptabase | ● | ◐ | · | ● | ● | ● | ● | ● | ✕ | ● | ● | ● | ● | ● | ✕ |
| Scrintal | ● | · | · | $ | ● | · | · | ● | · | ● | ◐ | ✕ | ● | · | · |
| Allume (Muse) | ● | ● | · | · | ● | ● | · | ● | · | ● | · | ● | ✕ | · | · |
| Endless Paper | ✕ | · | · | · | ◐ | · | ◐ | · | · | ● | ● | ● | ✕ | · | · |
| Kinopio | ● | ● | · | ✕ | ◐ | ● | ◐ | ◐ | ✕ | ● | ◐ | ● | ● | ● | · |
| MyScript Notes (Nebo) | · | · | · | ◐ | · | · | · | · | · | ● | · | ● | ● | · | · |
| Excalidraw | ● | $ | · | ● | · | ● | · | ● | ● | ● | ● | ✕ | ● | ● | ◐ |
| tldraw | ● | $ | · | ◐ | ✕ | ◐ | ✕ | ● | · | ● | ● | ✕ | ● | ● | ◐ |
| AFFiNE | ● | ● | · | $ | ◐ | · | $ | ● | ✕ | ● | ● | ● | ● | ✕ | ◐ |
| Obsidian Canvas | ◐ | · | · | · | ● | · | $ | ● | $ | ◐ | · | ● | ● | ● | · |
| Rnote | ✕ | · | · | · | · | ✕ | · | ● | · | ● | · | ✕ | ● | ◐ | · |
| Xournal++ | ✕ | · | · | · | · | ◐ | ✕ | · | · | ● | ● | ✕ | ● | ● | · |
| Saber | · | · | · | · | · | · | · | ● | ● | ● | · | ● | ● | · | ◐ |
| Lorien | · | · | · | · | · | · | · | · | · | ◐ | · | ✕ | ● | · | · |
| OpenBoard | ✕ | · | ◐ | · | · | · | · | · | · | ● | ● | ✕ | ● | ◐ | · |
| Drawnix | ✕ | · | · | · | · | · | · | ◐ | · | ● | ● | ✕ | ● | ● | ● |

## What the matrix says

**Table stakes (documented in most alternatives and in Freeform):** an infinite canvas (21 of 26), Pencil or stylus ink (18 yes, 6 partial), connectors (16), real-time collaboration (16) and PNG, SVG or open-format export (22). A new app that lacks any of these is not a Freeform replacement.

**Where Freeform is behind the field.** Freeform is `no` or `partial` while at least 10 alternatives have a plain yes for:

| Feature | Freeform | Alternatives with yes |
|---|---|---|
| Runs beyond Apple platforms | no ([S024], [S652]) | 23 |
| Export to PNG, SVG or open formats | partial: PDF and print only ([S013]) | 22 |
| Web links and live embeds | partial: link cards only ([S008]) | 15 |
| Board templates | no | 14 |
| Import of other apps' formats | partial ([S008]) | 14 |
| PDF import with annotation | partial ([S008]) | 13 |
| Threaded comments | partial: sticky notes only ([S004]) | 12 |
| Public API or plugins | partial: Shortcuts actions ([S027]) | 12 |

**Where almost nobody delivers, so a new app could stand out.** These have a plain yes in 5 or fewer of 26 alternatives. Only two are established: **version history** (16 of 26 cells known) and **nested boards and backlinks** (15 known). Voting and timer (7 known), end-to-end encryption (6), self-hosting (6) and handwriting search (8) are mostly unknown, so "rare" is **not** shown for them; re-check before relying on them. The same limit applies to any statement that Freeform leads: handwriting search, for example, is documented for Freeform but unknown for 18 alternatives.

| Feature | yes | unknown | Note |
|---|---|---|---|
| Voting, timer and facilitation | 1 | 19 | Only Mural documents it free [S093]; Miro and Lucidspark gate it |
| Version history and restore | 2 | 10 | 6 alternatives put it behind a paid plan |
| End-to-end encryption | 2 | 20 | Excalidraw's free collaboration is the clear example [S376]. Freeform is partial: end-to-end only with opt-in Advanced Data Protection, otherwise Apple holds the keys [S662] |
| Self-hosting | 1 | 20 | Drawnix publishes a Docker image; most others unknown |
| Handwriting search or conversion | 3 | 18 | Freeform documents it [S003]; 18 alternatives unknown |
| Nested boards and backlinks | 5 | 11 | 8 partial; real nesting is Milanote, Heptabase and Allume ([S250] [S275] [S308]) |

**Open source has almost none of the iPad-ready ink.** Of the 9 open-source or source-available projects (Excalidraw, tldraw, AFFiNE, Rnote, Xournal++, Saber, Lorien, OpenBoard, Drawnix), only Saber and AFFiNE have an iPad app ([S571] [S462]); Saber is paged rather than infinite ([S564]) and AFFiNE's pencil support is reported as poor ([S455]). Cross-reference with the licence table in [02](02-competitors.md).

## What people like about the leaders

Popularity signals below are counts shown on the cited pages, not market share.

| Signal | Value | Source |
|---|---|---|
| Miro, G2 top praise: ease of use | 4,144 mentions | [S057] |
| Miro, G2 praise: real-time collaboration | 3,192 mentions | [S057] |
| Mural, G2 top pro tag: easy to learn | 31 mentions | [S109] |
| Goodnotes request: mind maps (shipped) | 4,793 votes | [S200] |
| Goodnotes request: infinite canvas (shipped) | 3,565 votes | [S192] |
| Goodnotes request: layers | 2,526 votes | [S218] |
| Goodnotes request: tables | 5,457 votes | [S204] |
| Goodnotes request: more pens | 6,731 votes | [S217] |
| Miro request: iPad offline mode | 1,896 votes | [S059] |
| Milanote request: offline editing | 1,041 votes | [S262] |
| Obsidian Canvas request: pen and Apple Pencil | 188 likes | [S485] |

Reading these together: handwriting apps are asked for structure (tables, layers, mind maps, canvas size); team tools are asked for offline and iPad quality; knowledge canvases are asked for offline and ink. The overlap is the gap in [02](02-competitors.md).

## Limits

- The grid mixes vendor documentation, vendor marketing and user reports; the evidence files give each cell's excerpt.
- A few cells are judgement calls on descriptive text, for example "export formats: SVG only" counted as partial. The rules are in the notes at the top of this page and the source IDs per cell are in the CSV.
- Heptabase ink (shipped 2026-12-21, [S270]) and Notability Whiteboard (2026-11-16, [S222]) are very new, so reviews of them barely exist.
