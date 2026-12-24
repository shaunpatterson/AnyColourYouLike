# 06 - Second round: what to build next

Read on 2026-12-23 and 2026-12-24, after the first list was mostly built ([parity](../docs/PARITY.md)). Data: [`data/candidates.csv`](data/candidates.csv) (25 scored ideas), [`data/demand-2.csv`](data/demand-2.csv) (293 rows, D240 to D532), and the sources from S663 on in [`data/sources.csv`](data/sources.csv). **[J]** marks my judgement.

## Bottom line

1. **There is now a direct open-source rival.** OwlLuna is MIT-licensed, free, and already on the App Store. It has whiteboards with no edges, study tape, flashcards, audio that replays the ink, a clean second screen, two-finger undo, a left-handed layout and a one-file backup [S672] [S673]. The first round said no open-source native iPad app offered an infinite canvas with good Pencil support. That is no longer true.
2. **It is a notebook with a whiteboard in it; this app is a whiteboard.** Its feature list has no connectors that stay attached, tables, nested boards, live sharing or version history [S672]. Absence from a list is weak evidence, but diagrams, sharing and history are the ground to hold **[J]**.
3. **Freeform still fails at the basics.** Of 755 App Store reviews since iPadOS 27 (14 September to 22 December 2026, ten countries), 82 report crashes, lag, heat, lost work or trouble getting work out. The commonest: 49 crashes or freezes [S663].
4. **The next most common complaint was not in the first round at all:** 34 of the 755 cannot work out how to use it. This app has far more tools and no introduction.
5. **Fix writing before adding to it.** iPadOS 27 changed what a resting palm does inside PencilKit [S674] [S676], and nobody has yet written on this app with a real Pencil.
6. **Reach is the largest limit, and no feature fixes it.** Without a paid membership people must build the app themselves every 7 days [S717].

## What changed

### Freeform and iPadOS

| Change | Meaning here | Source |
|---|---|---|
| iPadOS 27.3 (December): text styles, preset board colours; shapes from text and Pixelmator editing for subscribers | All but Pixelmator already matched | [S656] |
| Folders and an adaptive dark canvas in iPadOS 27 | Folders are praised. Dark Mode drew complaints from people who want the board white | [S026] [S027] [S663] |
| Version 2.13 on 19 December; 4.5 from 459,000 US ratings | Still being updated. Only 54 of the 755 reviews are on 2.12 or 2.13, too few to say whether 27.3 helped | [S723] [S663] |
| Apple opened its handwriting recogniser to other apps: 29 languages, on the device, works on any canvas | Could replace or back up the present Vision-based reading. Needs the iPadOS 27 SDK | [S670] [S671] |
| On iPadOS 27, PencilKit opens a "Select All, Insert Space" menu when a finger rests on ink, and a palm counts as a finger. Notability separately fixed "handwriting cutting out when your palm rested on the screen on iOS 27.3" | This app uses a PencilKit view to catch ink, so it may be affected. Untested | [S674] [S676] |
| iPhone Duo (7.6-inch inner screen) takes Apple Pencil since iOS 27.2 | A small Pencil tablet that this iPad-only app cannot be installed on | [S668] [S669] |

### Other apps

| App | What is new | Source |
|---|---|---|
| OwlLuna | First App Store release in December 2026; one US rating so far | [S672] [S673] |
| Goodnotes | Layers in early access for paying users, a selective eraser, connected diagrams, tidied handwriting | [S677] [S678] |
| Notability | Whiteboards on 16 November; a setting to turn off pinch zoom while writing | [S222] [S676] |
| Concepts | iPhone Duo layout (6.37); choose and lay out many PDF pages (6.38) | [S697] [S698] |
| Allume (was Muse) | Tape that reveals on a tap, for paying testers (March); a command-line app and an AI connection, both off by default (v4) | [S689] [S305] |
| tldraw | A free desktop app with local files (July), then a server for teams to host (December). Neither is an iPad app | [S690] [S691] |
| Excalidraw+ | Minimap, more Mermaid diagrams, AI connectors (November) | [S692] |
| Miro | 57 new features by its own count, led by AI. Offline mode is still open at 1,896 votes | [S693] [S694] [S060] |
| FigJam | An AI agent on the board, 23 November | [S695] |
| Heptabase | Handwriting on whiteboards and PDFs, 21 December | [S270] |
| Obsidian | Mobile 1.16 draws a sketch and embeds it as an image. Drawing on Canvas is still an open request | [S696] [S485] |
| Scrintal | Both founders left to lead teams at Lovable (January) | [S700] |
| Kinopio | Cards that snap into lists, a whole-stroke eraser. The changelog is mostly undated | [S701] |
| Procreate Dreams | A movable flipbook in 2.1. Animation, not a rival | [S699] |
| Apple Notes | No new drawing feature found in Apple's iPadOS 27 update notes | [S667] |
| Mena | An infinite canvas for iPad with flashcards and 9,000 shapes, by its own description | [S702] |

Two more open-source iPad notes apps are worth knowing: Manicule (maths, with an AI assistant) [S720] and LocalNotesPad, which ships an unsigned app file for people to install themselves [S719].

## Top unmet needs

Counts are reviews I read myself, listed in `demand-2.csv`. They show what turned up, not how common a view is.

| Need | Evidence | Where this app stands |
|---|---|---|
| **A board that opens, keeps up and is not lost** | 49 crash or freeze, 25 lag, 14 lost or damaged work, 7 heat, in 755 Freeform reviews. "5 days worth of work making a mind map lost" ([D315](https://apps.apple.com/ca/app/id6443742539?see-all=reviews)) | Designed for it and measured on a Mac. Nothing measured on an iPad |
| **To get work out** | 19 of the 755, of which 11 say PDF export or printing fails outright ([D429](https://apps.apple.com/us/app/id6443742539?see-all=reviews), [D276](https://apps.apple.com/gb/app/id6443742539?see-all=reviews), [D384](https://apps.apple.com/in/app/id6443742539?see-all=reviews)) | Exports exist, but export on large boards is not in `make bench` |
| **To know where to start** | 34 of the 755. "Need a simpler version before all of the advanced features are displayed" ([D437](https://apps.apple.com/us/app/id6443742539?see-all=reviews)) | No introduction, no search for tools |
| **A hand can rest on the glass** | 15 reviews across 9 apps, 5 from left-handed people. "Every single time I start writing the board moves around because of my palm" ([D346](https://apps.apple.com/us/app/id6443742539?see-all=reviews)) | The code has the same flaw: with Draw chosen and finger drawing off, any palm contact that reaches the app scrolls the board |
| **Undo without reaching** | 5 Freeform reviews ask for a two- or three-finger tap or double tap ([D386](https://apps.apple.com/ph/app/id6443742539?see-all=reviews), [D262](https://apps.apple.com/ca/app/id6443742539?see-all=reviews)); 762 votes at Goodnotes [S685] | Not built |
| **White stays white** | 7 Freeform reviews since iPadOS 27 ([D335](https://apps.apple.com/us/app/id6443742539?see-all=reviews), [D458](https://apps.apple.com/us/app/id6443742539?see-all=reviews)) and one for Fineliner | Same flaw: a white board always turns dark in Dark Mode |
| **Dates and to-dos** | Goodnotes votes: date stamps 5,479 [S683], to-do management 2,949, reminders 1,086 [S679] | Checklists exist on each board, with no dates and no overview |

### Groups the first round covered thinly

| Group | What they say | What it points to |
|---|---|---|
| **Students** | Praise recording lectures, hiding answers and flashcards; lose exam notes to crashes ([D279](https://apps.apple.com/ca/app/id6443742539?see-all=reviews), [D254](https://apps.apple.com/us/app/id1587904334?see-all=reviews), [D415](https://apps.apple.com/us/app/id1587904334?see-all=reviews)) | C11, C03. OwlLuna already serves lecture audio and flashcards |
| **Teachers** | A second screen without the tools ([D414](https://apps.apple.com/us/app/id1540956268?see-all=reviews)), set squares and graphs ([D365](https://apps.apple.com/ie/app/id6443742539?see-all=reviews)), no crashes in class ([D251](https://apps.apple.com/za/app/id6443742539?see-all=reviews)). Microsoft's iPad whiteboard closed in October [S140] | C07, C12, C13 |
| **Researchers** | Four reviews. Link a passage in a PDF to the board, as LiquidText does ([D528](https://apps.apple.com/in/app/id6443742539?see-all=reviews)); read, mark and copy text from a PDF in place ([D529](https://apps.apple.com/in/app/id6443742539?see-all=reviews)). A retired physician has largely given up LiquidText over its price ([D530](https://apps.apple.com/us/app/id922765270?see-all=reviews)). 434 Goodnotes votes ask to lift text and pictures out of PDFs [S680] | C19, once vector PDFs land |
| **Tabletop and game planning** | An Encounter+ user values running a game from an iPad ([D308](https://apps.apple.com/us/app/id1170693487?see-all=reviews)). A canvas for game masters drew 2 points on Hacker News [S709] | A small kit on top of covers, not a game system |
| **ADHD and visual thinkers** | Two reviews name ADHD; one uses a Milanote board and one a mind map to see what to do next ([D460](https://apps.apple.com/us/app/id1433852790?see-all=reviews), [D240](https://apps.apple.com/us/app/id1286983622?see-all=reviews)). Others plan weeks as bubbles ([D291](https://apps.apple.com/us/app/id6443742539?see-all=reviews)) | C09, C04. No review named autism or dyslexia |
| **Designers and engineers** | Typed measurements, units, drawing to scale ([D281](https://apps.apple.com/us/app/id6443742539?see-all=reviews), [D360](https://apps.apple.com/us/app/id560586497?see-all=reviews), [D267](https://apps.apple.com/ca/app/id6443742539?see-all=reviews)); tidy up a sketched diagram [S708] | C12, C14 |
| **People with disabilities** | App reviews are nearly silent, so this rests on studies. In a survey of 155 blind and low-vision workers, whiteboards were among the hardest tools, and 3% used them weekly [S705]. A 2024 interview study of 19 disabled professionals reports calls for keyboard-only and dictated control for people with arm impairments too [S704]. A 2026 study built an editable outline of a board; 13 blind and low-vision people tested it, and it helped them follow the structure [S706] | C04 |
| **Left-handed people** | 5 reviews in 4 apps: the board shifts, tools sit under the hand, edges are hard to reach ([D346](https://apps.apple.com/us/app/id6443742539?see-all=reviews), [D339](https://apps.apple.com/us/app/id6820516041?see-all=reviews), [D436](https://apps.apple.com/us/app/id1540956268?see-all=reviews)) | C01 |

## 25 candidates

`score = round((2 x demand + distinctiveness) / (effort + risk), 2)`. Demand counts double because a rare feature nobody wants is worth nothing.

- **Demand, 0 to 3:** 3 = at least 15 reviews read, or 1,000 votes with two or more reviews. 2 = 5 reviews, or 300 votes with a review, or user studies. 1 = less than that. Votes come from other apps' users.
- **Distinctiveness, 0 to 3:** 0 = OwlLuna or several big apps have it free; 1 = some have it; 2 = rare or paid; 3 = in none of the product pages read.
- **Effort, 1 to 5 [J]:** 1 = one small change; 2 = Core, Canvas and UI once each; 3 = a new subsystem; 4 = several, or a new class of device; 5 = a new platform.
- **Risk, 1 to 3 [J]:** 1 = provable in this repository; 2 = needs a real iPad and Pencil; 3 = depends on something outside our control.

| Rank | Idea | For | Demand | Distinct | Effort | Risk | Score |
|---|---|---|---|---|---|---|---|
| 1 | **C01 Palm guard and left-handed set-up** | students; left-handed; everyone with a Pencil | 3 | 1 | 2 | 2 | 1.75 |
| 2 | **C11 Exports that always finish, and a backup of the whole library** | everyone; students | 3 | 1 | 2 | 1 | 2.33 |
| 3 | **C10 A first five minutes, and a search for tools** | new users; children; teachers | 3 | 1 | 2 | 1 | 2.33 |
| 4 | **C02 Two fingers undo, three redo** | everyone | 2 | 0 | 1 | 1 | 2.0 |
| 5 | **C25 Keep a board light in Dark Mode** | everyone; people sensitive to dark screens | 2 | 0 | 1 | 1 | 2.0 |
| 6 | **C04 Outline: the board as a list, worked by keyboard, voice or VoiceOver** | people with disabilities; ADHD; researchers | 2 | 3 | 3 | 1 | 1.75 |
| 7 | **C09 Dates and to-dos across boards** | ADHD; planners; students | 3 | 1 | 3 | 1 | 1.75 |
| 8 | **C03 Covers: hide it, tap to reveal** | students; teachers; game masters | 2 | 1 | 2 | 1 | 1.67 |
| 9 | **C24 Real pages, and printing across several sheets** | students; teachers; designers | 2 | 1 | 2 | 1 | 1.67 |
| 10 | **C08 Favourite pens** | students; artists | 3 | 0 | 2 | 2 | 1.5 |
| 11 | C12 Drawing to scale: typed sizes, units, set squares | designers; engineers; teachers | 2 | 2 | 3 | 1 | 1.5 |
| 12 | C19 PDF passages that link back to their page | researchers; students | 2 | 2 | 3 | 1 | 1.5 |
| 13 | C07 Reading view, and a clean second screen | teachers; presenters; game masters | 3 | 1 | 3 | 2 | 1.4 |
| 14 | C13 Graphs of functions | maths teachers and students | 1 | 2 | 2 | 1 | 1.33 |
| 15 | C21 Tabletop kit: hex paper, tokens, fog | game masters | 1 | 2 | 2 | 1 | 1.33 |
| 16 | C05 Apple's handwriting recogniser on iPadOS 27 | students; researchers; people who do not write in English | 2 | 1 | 2 | 3 | 1.0 |
| 17 | C14 Your own shape library | engineers; designers | 1 | 1 | 2 | 1 | 1.0 |
| 18 | C23 Flashcards with spaced repetition | students | 2 | 0 | 3 | 1 | 1.0 |
| 19 | C06 Lecture audio that replays the ink | students | 2 | 0 | 3 | 2 | 0.8 |
| 20 | C15 Mermaid in and out | engineers | 1 | 1 | 3 | 1 | 0.75 |
| 21 | C18 iPhone and iPhone Duo | people without an iPad | 2 | 0 | 4 | 2 | 0.67 |
| 22 | C16 Turn a rough sketch into a clean diagram afterwards | engineers; designers | 1 | 1 | 3 | 2 | 0.6 |
| 23 | C17 A command-line tool for boards, with an optional AI connection | engineers | 1 | 1 | 3 | 2 | 0.6 |
| 24 | C20 Turn the canvas | artists; people who write at an angle | 1 | 1 | 4 | 2 | 0.5 |
| 25 | C22 Typeset maths | students; researchers | 1 | 0 | 4 | 2 | 0.33 |

Order follows the score, then lower effort, then higher demand, with one exception **[J]**: C01 comes first because it decides whether anyone can write at all.

## The top 10

Each reuses what is there. New fields are optional, so older copies of the app still open the board.

### 1. Palm guard and left-handed set-up (C01)

A small state machine in Core, next to `TouchRouting`, sees every touch (kind, size, place, time) and answers accept, wait or ignore. While the Pencil is down, and for a moment after, one-finger touches do nothing. A palm that lands just before the Pencil is undone: the scroll it caused is put back. Once a Pencil has been used, scrolling takes two fingers, with a setting to go back to one. The system's "Only Draw with Apple Pencil" preference sets the first value of Draw with Finger. A guard recogniser stops PencilKit's own hold gesture for anything but one lone fingertip, as OwlLuna found necessary [S674]. "Writing Hand: Left or Right" moves the tool strip, selection bar and minimap away from the hand. **Proof:** tests replay touch sequences (palm first, palm with Pencil, sliding palm, two-finger scroll) and the viewport ends exactly where it started. Then on a real iPad with 27.3: ten lines written with the palm down, by a left- and a right-handed person, with no lost stroke, no scroll and no menu. A simulator cannot send a palm.

### 2. Exports that always finish, and a backup of the whole library (C11)

Write PDF pages straight to a file instead of holding the document in memory, show progress, and allow cancel. "Export All" in the library writes a PDF and a board package for each board, in its folders. "Back Up Library" writes a dated copy to a folder the owner picks, by hand or once a day after a board closes, and keeps the last few. Restoring adds copies and never replaces a board. Backup differs from sync, which passes deletions on. Encrypted boards are backed up still encrypted; if one cannot be, the app says so by name. **Proof:** an export step in `make bench` finishes the 20,000-item and 50,000-stroke boards, with time and peak memory recorded; a damaged picture costs that picture, not the export; a restored board equals the original; a backup killed part-way leaves the previous one usable.

### 3. A first five minutes, and a search for tools (C10)

New installs start with six tools (Select, Draw, Erase, Note, Text, Undo) and More, which shows the rest; one switch shows everything, and existing users keep what they have. A "Start here" board has five small tasks whose checklist ticks itself as each is done. "Find a Tool" (Command-K, and a button) searches every command by name and by everyday words such as "photo", "undo" or "print", runs it, and says where it lives. It is built from the same list as the menus so it cannot drift. **Proof:** a test that every menu command is found by its own name. Then five people who have never seen the app draw, add a photo, move it, undo and export without help; at least four of five manage each. Anything they miss is the next fix.

### 4. Two fingers undo, three redo (C02)

A quick tap with two fingers undoes, with three redoes, and the canvas shows what was undone for a moment. It counts only if the fingers come down together, barely move and lift quickly, and never while the Pencil is down or text is being edited. The choice in Settings is Undo and Redo, or Off. The system's own three-finger editing gestures are turned off on the canvas so the two do not clash. **Proof:** Core tests of the decision (tap, slow tap, pinch, scroll, palm plus finger), and an iPad UI test that draws, taps and sees the ink go and come back. On a real iPad, 50 pinches and 50 scrolls cause no undo.

### 5. Keep a board light in Dark Mode (C25)

A board setting, "In Dark Mode: Follow the System, Stay Light, Always Dark", saved with the board and synced, plus a default for new boards. Today three views each work out for themselves whether to go dark (white background and dark system); one function in Core should decide for all, including the text being edited and the thumbnail. **Proof:** the same board drawn in a dark system with Stay Light matches the light picture within the usual 4 levels per channel, on iPad and Mac; typing in a note does not change colour when editing starts; an older board opens as Follow the System.

### 6. Outline: the board as a list (C04)

A panel lists the board as frames, then groups, then items, each with its text and where its lines lead ("Budget, leads to Approval"). It can be searched, and choosing a row goes there. Rows can be edited, added, deleted, moved to another frame and connected through "Connect to…", with no dragging, which is the point of WCAG 2.5.7 [S703]. On the canvas, arrow keys move to the nearest item, a key follows a line, and Return edits. VoiceOver gets rotors for frames and lines, and hears connections, which it does not today. Handwriting uses the recognised text. The outline exports as Markdown. Build it after frames land. **Proof:** a window test makes ten notes in three frames with four arrows and re-orders them by keyboard alone; every item and line appears once in the outline and in the VoiceOver tree. Then one VoiceOver user and one Switch or Voice Control user try the same task. No study has tested this app, so their results decide whether to call it accessible.

### 7. Dates and to-dos across boards (C09)

"Insert Date" and "Insert Time" put the present date in the person's own format as ordinary text. A checklist line can carry an optional due date, shown beside it. A "To Do" view in the library gathers every unticked line on every board under Overdue, Today, Later and No Date; ticking there ticks it on the board, and a tap opens the board at that line. Reminders are local notifications and off until asked for. Locked boards are left out and the view says so. **Proof:** ticking in either place changes both, survives sync with an edit made elsewhere, and can be undone; dates hold across time zones and a clock change; opening the view on 500 boards is timed in `make bench` and reads only what changed.

### 8. Covers (C03)

Any shape or note can be made a cover: tapping it shows what is underneath, tapping again hides it. A command makes one over the selection. "Cover All", "Reveal All" and "Reveal Next" work for quizzes and lessons. What is revealed is each person's own view: it is not saved, synced or undone. Goodnotes users asked separately for showing and hiding all at once [S688]. A game master gets fog from the same thing: one large cover per room. Stored as an optional mark on the item, so an older app shows a solid shape and still hides the answer. Export asks "Covered" or "Revealed". The app says plainly that a cover is not a lock: the content is still in the board file. **Proof:** covered text appears neither in the pixels nor in the extractable text of a covered PDF, PNG or SVG; two people on a shared board reveal different things; VoiceOver says "covered" and does not read the answer.

### 9. Real pages, and printing across several sheets (C24)

Frames get sizes: A4, Letter, A3 and 16:9, upright or sideways, with lined, grid or Cornell paper inside. Print offers three choices with a preview: fit to one sheet, one sheet per frame, or a poster across several sheets at a chosen scale with overlap and cut marks. A selected area can be printed too ([D270](https://apps.apple.com/in/app/id6443742539?see-all=reviews)). Someone recently printed a Freeform timeline as a 3 by 30 foot banner [S710]. Build it after frames land. **Proof:** a line 100 mm long prints as 100 mm at full scale, checked in the PDF to half a point; a banner of that size gives the expected number of sheets with every item on at least one; Letter and A4 both work whatever the region.

### 10. Favourite pens (C08)

A strip of up to eight pens, each a kind, colour, width and opacity. Plus saves the pen in hand; a hold offers Replace, Move and Remove. It sits on the side away from the writing hand, folds to a dot, and is the same on every board and, through the sync folder, on every device. On iPad a favourite sets PencilKit's tool and the system palette stays available. Check colour changes on iPadOS 27 first: a developer reports that setting an ink's colour in code no longer shows [S722]. **Proof:** a stroke drawn after choosing a favourite is stored with exactly its ink, colour, width and opacity; two devices that add different pens while apart both keep both; on a real iPad, switching pens takes one tap and the next stroke is right.

**Next in line:** drawing to scale (C12) and PDF passages that link back to their page (C19), which tie with the tenth, then the clean second screen (C07), which teachers would notice first. When the project moves to the iPadOS 27 SDK, try Apple's recogniser (C05) against the present reading on the same handwriting, and keep whichever reads better.

## Before any of this

- **Write on a real iPad.** One hour with the list in [TESTING.md](../docs/TESTING.md) is worth more than any item above.
- **Decide how people get the app.** OwlLuna is on the App Store. The free Apple tier allows 3 devices, and apps stop after 7 days [S717]. An unsigned app file on each release would let people install through AltStore or SideStore, as LocalNotesPad does [S719]; AltStore renews the 7 days in the background when it can [S718]. That reaches enthusiasts, not schools.
- **What the free tier rules out:** iCloud, push notifications and SharePlay need a paid membership. App groups do not, so a Share Extension is possible now [S716].

## Do not build

| Idea | Why not |
|---|---|
| Quizzes, study guides or chat written by AI | 29 reviews across 10 apps reject AI features or praise their absence (tag `no-ai`). The big apps lead here, and the on-device assistant already covers the useful part **[J]** |
| Flashcards with spaced repetition (C23) | OwlLuna and Mena do this free or free to start [S672] [S702]. Covers give most of the benefit. Export to a flashcard app before building one |
| Lecture audio that replays the ink (C06), for now | Loved by students, but free in OwlLuna [S672], and people take lecture notes in notebooks. Stroke times are already stored, so nothing is lost by waiting |
| Smudge, blending, more artistic brushes | 7 Freeform reviews want it (tag `smudge`). PencilKit has no such ink, so it means writing a paint engine and leaving the stroke format **[J]** |
| Mirror drawing; turning the canvas (C20) | 2 and 3 reviews. Turning touches every coordinate in the canvas code for little demand |
| Animation | 3 reviews (tag `animation`). Procreate Dreams exists for it [S699] |
| Sharing over the internet | Asked for (tag `remote`), but needs a server, or SharePlay and a paid membership [S716]. Folder sync and nearby sharing cover the rest |
| A full virtual tabletop: rules, characters, dice | Encounter+ users lost years of data in an update and still depend on it [S721]. Offer hex paper and covers, no rules |
| iPhone and iPhone Duo (C18), yet | A second layout for every screen before the first has been tried on a device. Revisit after the iPad app is proven; the Duo is the reason to |
| An AI connection as a headline (C17) | The most-backed request found, at AFFiNE, has 15 reactions [S469]; the audience is developers. A plain command-line tool that reads and writes the package is fine if it is needed for our own tests. Off by default |
| Typeset maths (C22) | 87 reactions at Excalidraw [S397], but without third-party code it is a layout engine. OwlLuna has it |
| A Freeform importer | One request ([D527](https://apps.apple.com/us/app/id1545810067?see-all=reviews)). No documented Freeform file format was found, so the route is Freeform's PDF, which is the export that fails |
| A template or sticker store, streaks, badges | Freeform users do ask for more stickers, but a store means content and moderation for one person to keep up **[J]** |

## Checked at the source

I opened each of these myself, not through a search summary.

| Claim | Source |
|---|---|
| 755 Freeform reviews since 14 September; every counted review read at least in its title and opening lines | [S663] |
| OwlLuna's features and licence; its App Store listing | [S672] [S673] |
| The palm menu on iPadOS 27, its cause and the fix | [S674] |
| Notability's palm fix for iOS 27.3 | [S676] |
| 29 languages, on device, any canvas | [S670] [S671] |
| 5,479, 1,922 and 762 votes | [S683] [S684] [S685] |
| The outline study and the survey of 155 people. For the first, only the abstract was read | [S706] [S705] |
| Tape and the command-line app in Allume | [S689] [S305] |
| 7 days, 3 devices, and what the free tier allows | [S717] [S716] |
| Pencil on iPhone Duo | [S668] [S669] |

Two mistakes this avoided: a store listing named "Excalidraw+" is by an unrelated developer, so it is not evidence of an official iPad app; and a search summary said 41% of blind workers use whiteboards, where the paper says 3% weekly (41% is collaborative writing) [S705].

## Limits

- **Reviews are not a poll.** Many are by children, most are short, and praise is common: 463 of the 755 give five stars. Apple's feed returns at most 500 per country, so the US sample starts on 19 September. The other apps' reviews are US only and cover different periods.
- **How reviews were chosen.** A classifier and keyword searches picked which of about 3,000 reviews from 2026 to read; the counts are from reading, so they are minimums.
- **Votes are old and belong to other apps.** The Goodnotes date-stamp request dates from 2022 and the pens one from 2015.
- **Reddit was not read.** The Internet Archive was offline on the day, and no way round that was tried.
- **The code statements are from reading it,** at commit `fc3f650`. Frames, vector PDFs with web embeds, and encrypted boards were still being built on other branches.
- **Effort and risk are guesses.** So is the claim that people would switch. Nobody has been interviewed.
