# 07 - Third round: why people switch, and what to build next

Read on 2026-12-24, after nearly all of the [second round's](06-second-round.md) top 13 was built ([parity](../docs/PARITY.md)). Data: [`data/candidates-3.csv`](data/candidates-3.csv) (24 scored ideas, C26 to C49), [`data/demand-3.csv`](data/demand-3.csv) (190 rows, D533 to D722), and the sources from S724 on in [`data/sources.csv`](data/sources.csv). **[J]** marks my judgement. Statements about our own code come from reading it at commit `960e0ab`; nothing was run.

## Bottom line

1. **People leave over speed, heat and lost work far more than over missing features.** Of 23 posts that say someone has switched or is looking for another app, 13 name lag, heat or crashes, 6 are about getting content out, 3 name lost work, 2 the price, and one just calls Freeform far worse than Goodnotes. A post can count twice.
2. **Heat and battery deserve their own work.** 39 rows name them. The most liked complaint found anywhere this round, with 156 likes, is that Freeform "eats battery life like crazy" ([D533](https://www.youtube.com/watch?v=kQdSIXLzauc&lc=UgxE9XPp7IF2Tt9L_t54AaABAg)). We have measured neither.
3. **Turning sync on or off is where work disappears.** It happened with Freeform ([D644](https://www.reddit.com/r/applefreeform/comments/1m4jfp9/), [D645](https://www.reddit.com/r/applefreeform/comments/1tqgrmc/), [D646](https://www.reddit.com/r/applefreeform/comments/1sdkq6y/)) and with Goodnotes ([D647](https://www.reddit.com/r/GoodNotes/comments/1xj48eb/)). Ours is built differently, but it never tells anyone their work is safe.
4. **There is now a way out of Freeform that keeps things editable.** BoardEject, on a Mac, turns copied Freeform items into Excalidraw files [S726], which this app opens. 06 said no such route existed. It covers a limited set and I have not tried the whole path.
5. **Open source is no longer rare on the iPad.** Besides OwlLuna there are now OpenNotes, with 15,400 downloads by its maker's count [S739] [S740], and Graphite [S741]. They are for notes, not boards, but they are easier to install than this app.
6. **The cheapest wins are repairs.** Four gaps found while reading the code will meet a new user in the first hour (see "Repairs first").

## Why people switch, and why they stay

| | What they say | What it means here |
|---|---|---|
| **Speed and heat** | A lifetime Goodnotes customer left in mid-term over vanishing strokes, sync, exports and a battery gone in two hours ([D654](https://www.reddit.com/r/GoodNotes/comments/1ybjjm4/)). Others left Freeform for Concepts or Notability ([D552](https://www.youtube.com/watch?v=4rgxEjm-Sz0&lc=Ugw-s3escc3EvOSNXgN4AaABAg), [D543](https://www.youtube.com/watch?v=tDBQgJIh7M8&lc=Ugx2PXULkkcxtRDtUQJ4AaABAg)) | Big boards are measured on a Mac. Battery, heat and Pencil delay are not measured at all |
| **Trust** | "Absolutely ruined any trust I had for it" ([D580](https://www.youtube.com/watch?v=4rgxEjm-Sz0&lc=UgzLlsOIWCPb2Q7XRyR4AaABAg)). Five years of Notability notes gone ([D651](https://www.reddit.com/r/notabilityapp/comments/1rctaca/)) | The safety is built. Nobody can see it |
| **Price** | People ask for one payment or none ([D635](https://www.reddit.com/r/ipad/comments/1sqkzxt/), [D636](https://www.reddit.com/r/ipad/comments/1owqw61/)). Bought features turned into a subscription at Concepts ([D690](https://www.reddit.com/r/ConceptsApp/comments/1n969af/)). Notability brought back a single payment, "you asked, we listened" [S758]. A Harvest customer reports prices up 800% after Bending Spoons, which has also bought Miro, took over [S756] | Free is worth saying, but Freeform is free too, so it does not win anyone on its own **[J]** |
| **Lock-in** | "Notes are being held hostage in this app by a proprietary file format" ([D664](https://www.reddit.com/r/notabilityapp/comments/1t54tz4/)). A freelancer cannot move hundreds of Miro boards ([D686](https://www.reddit.com/r/miro/comments/1wpp3l3/)) | Our formats are open and documented. Few people will look before they need it |
| **First run** | "Have always abandoned it, as I don't really have a reason to use it" ([D603](https://www.youtube.com/watch?v=4rgxEjm-Sz0&lc=Ugzg7E9H6OPJjO50DqN4AaABAg), 33 likes). 15 comments say much the same | They could find the tools. They did not know what a board was for |
| **Limits** | Goodnotes' "infinite" whiteboard fills up ([D658](https://www.reddit.com/r/GoodNotes/comments/1nr4mwb/), [D659](https://www.reddit.com/r/GoodNotes/comments/1nv8g1q/), [D660](https://www.reddit.com/r/GoodNotes/comments/1nqspvw/)) | We have no such limit. Say so with a measured number |

**What keeps people** is thinly documented, because people who are content rarely post. The Goodnotes user above stayed with Noteful because it looked almost the same, wrote better and spared the battery ([D654](https://www.reddit.com/r/GoodNotes/comments/1ybjjm4/)). A medical student praises the same app for quick, natural strokes and still hesitates, because it cannot read handwriting ([D637](https://www.reddit.com/r/ipad/comments/1w8m0bo/)). People stay with what is familiar, quick under the pen, and has not yet failed them **[J]**.

**Reach.** OpenNotes grew to 90 to 100 downloads a day on the App Store with little publicity, and its maker mentions one spike from an institution buying it [S740]. Ours has to be built or sideloaded and, with a free account, stops after 7 days [S717]. Nothing below matters as much as that.

## Moving in: what is possible today

I read each converter's own notes. I did not run any of them.

| From | What comes out | What this app does with it now |
|---|---|---|
| **Freeform** | A PDF [S013]. On a Mac, BoardEject makes an Excalidraw file from copied items: shapes, text, tables, images, ink and lines between two shapes, for Freeform 4.5 only. Pencil pressure from an iPad is unproven [S726] [S727] | Opens both. The PDF is a picture; the Excalidraw file stays editable |
| **Apple Notes** | Handwriting copied from an app that uses PencilKit has a public data type [S734]. OwlLuna says it can paste ink to and from Notes [S672] | Ignores that type, so ink does not stay ink |
| **Goodnotes, Notability** | Their own files, PDF and pictures. Free converters read the files and write Excalidraw with the ink still editable [S729] [S730] [S731] | Opens the Excalidraw file, up to 20,000 elements and 128 MB. gnnote turns pages into Excalidraw frames [S729], which our importer leaves out |
| **Miro** | PDF, JPG, SVG, and the text as CSV without its layout [S732]. The full backup only goes back into Miro [S733] | Opens PDF and pictures. Cannot read a CSV |
| **Microsoft Whiteboard** | Boards of personal accounts were to be deleted after closing ([D692](https://www.reddit.com/r/microsoft/comments/1v1hpus/)) | Too late |
| **Excalidraw, Obsidian Canvas** | Their files | Opens them |

**Do now, without code:** put this table on a help page in plain words, with a warning to keep the originals. Reading Goodnotes files ourselves (C46) can wait, because the converters are free, run in a browser and are kept up by others.

Freeform's own store on a Mac can also be read, by tools that need Full Disk Access [S760]. That is too much to ask of people **[J]**.

## People without the app, classrooms and distance

- **Without the app.** Freeform links open only on Apple devices [S652]. Clients and film crews ([D585](https://www.youtube.com/watch?v=E-uaSnBVEQA&lc=Ugwn3D7Uvig_-LYGqXp4AaABAg), [D586](https://www.youtube.com/watch?v=3mRCld22G4o&lc=UgxlKO5n0hKXCzEMihB4AaABAg)) and people who use Windows at work ([D582](https://www.youtube.com/watch?v=E-uaSnBVEQA&lc=UgyNuhGWzQy2YXTTw_l4AaABAg)) are shut out. Most only want to look. That needs no server: see C28.
- **Teaching from an iPad.** iPadOS 27 showed a teacher's private notes to the class whenever another app was touched, and 609 points on Hacker News followed [S724] [S725]. A Reddit user reports that 27.3 fixed it ([D684](https://www.reddit.com/r/iPadOS/comments/1wc7sa2/)). Our Audience View relies on the same system and has not met a real second screen. Until it has, tell teachers to use 27.3 or later. An OwlLuna user also asks for the whole page to be shown, not just the part the teacher has zoomed to [S675]. Lumary Canvas, a paid app, is built around one case: write on the iPad while the Mac shows the same board on the projector [S743].
- **Shared iPads.** Apple says Shared iPad "works best" with apps that keep their data in iCloud [S735]. It makes room by removing a user whose data has finished syncing, and it deletes a guest's data at once on signing out [S736]. Our boards are in the app's private folder, which nothing uploads. **[Inference]** A pupil could lose every board. Schools should be told not to use the app on Shared iPads unless sync or daily backup points at a cloud folder, and to test even that first.
- **Working at a distance without our server.** Tutors want both people writing at once ([D679](https://www.reddit.com/r/applefreeform/comments/1qnc59b/), [D680](https://www.reddit.com/r/TutorsHelpingTutors/comments/1ijh85p/)), quickly enough for a lesson ([D638](https://www.reddit.com/r/ipad/comments/1yr6d6o/)). Folder sync is not live. SharePlay and iCloud need a paid membership [S716]. OwlLuna plans invitations through iCloud, with a relay on Cloudflare only if iCloud proves too slow [S738]. Two people could already choose the same shared folder for sync, but then each would see every board of the other **[Inference]**. **Say plainly that live sharing works in one room only.** For a lesson, share the Mac's Audience View window in the call.

## Accessibility

AppleVis has little on whiteboards, which is itself a finding. One member called Freeform "useless" for blind people in 2023 [S746]; another found it surprisingly good in 2025, because objects come as a list and handles read out x and y [S745]. We match the list and the actions, but do not read positions out as numbers. A Georgia Tech team was recruiting VoiceOver users for whiteboard research in May 2026 [S748] and would be worth writing to. One thread asks how to print simple SVG drawings to be felt [S747]; we already export SVG, so nothing needs building.

## The open-source request lists

Sorted by reactions, the top of each list is mostly built here already: tables and text styles at Excalidraw [S749], tables at tldraw [S750], an infinite canvas at Xournal++ [S752], PDF marking and layers at Rnote [S753], pages without edges at Saber [S754]. What is left:

- **Choose your own keys**: 256 reactions at Xournal++, 37 at Excalidraw, 36 at Rnote, 6 at AFFiNE.
- **Erase part of a line**: 26 at Saber, 25 at Rnote (for shapes).
- **Insert space and push the rest down**: 32 and 19 at Xournal++.
- **Text from right to left**: 23 at AFFiNE [S751].
- **Keep a PDF of every note up to date**: 13 at Saber. OpenNotes already does it [S739].

On Hacker News two people say that Excalidraw's web-based ink is slow with a Pencil on an iPad, inside Obsidian too [S757]. We open Excalidraw and Obsidian Canvas files with native ink, which is worth telling those people **[J]**.

OwlLuna's list is short, recent and useful as a warning: it is full of small first-day troubles such as a palm that opens a menu, a setting nobody can find and a toolbar that is too full [S755].

## 24 candidates

Same formula as 06: `score = round((2 x demand + distinctiveness) / (effort + risk), 2)`.

- **Demand, 0 to 3:** 3 = at least 15 posts, comments or reviews read. 2 = 5 of them, or 300 votes with a post. 1 = fewer. 0 = none. Rows from earlier rounds count too. An issue counts as one post; likes, reactions and points count as votes.
- **Distinctiveness, 0 to 3; effort, 1 to 5; risk, 1 to 3:** as in 06. Effort and risk are guesses **[J]**, and so is distinctiveness where 06 had no data.

| Rank | Idea | For | Demand | Distinct | Effort | Risk | Score |
|---|---|---|---|---|---|---|---|
| 1 | **C27 Is my work safe?** One page and one line that say so | everyone; students | 3 | 2 | 2 | 1 | 2.67 |
| 2 | **C28 A board anyone can open:** one file, any browser | people with clients, teams or pupils outside Apple | 3 | 2 | 2 | 1 | 2.67 |
| 3 | **C26 New boards that say what they are for** | new users; children; older people | 3 | 1 | 2 | 1 | 2.33 |
| 4 | **C29 Handwriting that stays with its note** | everyone with a Pencil; planners | 2 | 2 | 2 | 1 | 2.0 |
| 5 | **C30 What takes the space, and making it smaller** | people with video and photo boards; schools | 2 | 2 | 2 | 1 | 2.0 |
| 6 | **C35 Cool and quiet:** heat and battery, measured and published | everyone with a Pencil; students | 3 | 2 | 3 | 2 | 1.6 |
| 7 | C32 Hold the second screen, or show the whole page | teachers; presenters | 2 | 1 | 1 | 2 | 1.67 |
| 8 | C45 Choose your own keys | people with a keyboard under the other hand | 2 | 1 | 2 | 1 | 1.67 |
| 9 | C36 Open a board where you left it | everyone | 1 | 1 | 1 | 1 | 1.5 |
| 10 | C31 Paste handwriting from Notes and Freeform as ink | people moving in; students | 2 | 2 | 2 | 2 | 1.5 |
| 11 | C37 An eraser for part of a stroke, or for the highlighter only | everyone with a Pencil | 2 | 0 | 2 | 1 | 1.33 |
| 12 | C38 Make room: push things apart | students; anyone annotating | 1 | 2 | 2 | 1 | 1.33 |
| 13 | C33 A readable copy of every board that keeps itself up to date | Obsidian users; people afraid of lock-in | 1 | 1 | 2 | 1 | 1.0 |
| 14 | C34 Rows become notes: paste or open a list | people leaving Miro; teams | 1 | 1 | 2 | 1 | 1.0 |
| 15 | C43 A map on the board | travellers; geography teachers; field workers | 1 | 2 | 2 | 2 | 1.0 |
| 16 | C42 Boards you can see in Files | people afraid of lock-in; people with several apps | 2 | 1 | 3 | 2 | 1.0 |
| 17 | C44 Set square, protractor and compass | maths teachers and students | 2 | 1 | 3 | 2 | 1.0 |
| 18 | C40 Follow along in a browser on the same network | classrooms; meetings | 1 | 3 | 3 | 3 | 0.83 |
| 19 | C41 Share one board through a folder two people have | families; tutors; small teams | 1 | 3 | 3 | 3 | 0.83 |
| 20 | C47 A set-up file for schools | school administrators | 1 | 2 | 2 | 3 | 0.8 |
| 21 | C46 Open Goodnotes and Notability notebooks | people moving in | 2 | 1 | 4 | 3 | 0.71 |
| 22 | C39 Join by address, for networks that hide devices | schools; people with a private network | 0 | 2 | 1 | 2 | 0.67 |
| 23 | C48 A share extension | everyone | 1 | 0 | 2 | 2 | 0.5 |
| 24 | C49 Other languages, and text from right to left | people who do not read English | 1 | 0 | 3 | 3 | 0.33 |

Order follows the score, then lower effort, then higher demand, with one exception **[J]**: C35 is sixth, ahead of C32 and C45. They score 0.07 more, less than the guesses behind the numbers, and heat is what people actually leave over. C27 comes before C28 on a tie because trust comes first.

**C43 without Apple's maps.** Apple's terms do not let an app store Map Data, which includes imagery, other than for a limited time, or copy or publish it, unless Apple expressly permits that ([Developer Program License Agreement](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/), Attachment 6, 2.3 and 2.5, read on 2026-12-25), and its page on [map snapshots](https://developer.apple.com/documentation/mapkit/mkmapsnapshotter) permits nothing more. So instead of a map that is searched for, any picture or PDF page that people add themselves can be given a scale (F340).

### Evidence and proof

| ID | Evidence, this round and earlier | What proves it done |
|---|---|---|
| C27 | 19 rows here; 27 on lost data in round one, 14 in round two | See specification |
| C28 | 10 rows; 10 in round one (D106 to D108, D110, D111, D113 to D117), one with 182 votes | See specification |
| C26 | 15 rows; 34 of the 755 reviews in 06 could not work out how to use Freeform | See specification |
| C29 | 10 rows, 14 likes: 8 about sticky notes, 2 about grouping writing with a shape or a line | See specification |
| C30 | 7 rows; D032, a board of 93 GB; D044 | See specification |
| C35 | 40 rows, 276 likes; round one's 31 rows on speed and heat | See specification |
| C32 | 4 rows, 609 points; C07 in 06 had 10 reviews | A held picture does not change while the presenter scrolls, writes and opens another board; tried on a real screen with 27.3 |
| C45 | 5 rows, 335 reactions, mostly from Linux apps | Any command takes any free key; a clash is refused by name; menus show the new key |
| C36 | 4 rows, 19 likes | Close, quit and reopen: the same place and zoom, on each device separately; a board shrunk elsewhere never opens on empty space |
| C31 | 6 rows, 22 likes; D192 (51 votes), D527 | Ink copied from Notes on a real iPad pastes with the same strokes, colour and width, and can be erased and searched |
| C37 | 6 rows, 61 reactions | Rub out the middle of a line: two pieces stay, and look the same after saving, sync and export |
| C38 | 2 rows, 51 reactions | Items beyond the line move together, attached lines follow, one undo restores it |
| C33 | 2 rows, 25 reactions | Change a board: its copy is right within a minute of closing it, and a covered answer is not in it |
| C34 | 4 rows, 26 reactions; D109, D125 | A CSV from Miro with 500 stickies gives 500 notes with the right words; a formula is kept as text |
| C43 | 2 rows, 20 likes | A place found by name lands as a picture with its credit line and scale, and works offline afterwards |
| C42 | 6 rows, 36 likes; D060 (84 votes), D062, D107, D131 | A board edited in place survives the folder being renamed, moved or offline |
| C44 | 2 rows, 20 reactions; D365; D470 (517 votes) | A 60° angle and a 50 mm radius drawn with a real Pencil measure right to 1° and 1 mm |
| C40 | 3 rows; D115 | Thirty browsers on a real school network follow within two seconds. Many school networks stop devices seeing each other **[J]** |
| C41 | 5 rows, but they want it live | Two accounts edit one shared iCloud folder and lose nothing. How long it takes is not ours to control |
| C47 | 1 row; D200 | A real device-management system applies it. We have none to try |
| C46 | 5 rows, 14 reactions | 50 notebooks from volunteers open with every stroke. gnnote's list of what is lost runs to pages [S729] |
| C39 | None. Nobody asked for it by name | Two devices that cannot see each other connect by a typed address and code |
| C48 | 2 rows; D184 | A page shared from Safari appears on the board chosen, with the app closed |
| C49 | 3 rows. English-only searches would miss most of these people | A native speaker uses the app without meeting English |

## Repairs first

These came from reading the code, not from wishes. They are small, and I would do them before the list **[J]**.

1. **A board opens fitted to its contents, not where you left it.** `AppModel.openUnlocked` always calls `viewport.show` on the whole area. Losing one's place is one of two complaints in the clearest Freeform switching post found ([D627](https://www.reddit.com/r/ipad/comments/1wws905/)). This is C36.
2. **The eraser takes whole strokes only.** `Editor.erase` says so. OwlLuna erases whole or partial strokes [S672], and Freeform's own data has room for partly erased ones [S728], so people will expect it. This is C37.
3. **Copied handwriting does not stay handwriting.** The paste code reads pictures, PDFs, links, text and files, not PencilKit's public type. `PKDrawing(data:)` does the decoding, and we already turn its strokes into ours. This is C31.
4. **Excalidraw frames are dropped on import,** although we have had frames of our own since. Converted Goodnotes pages arrive as frames.

## The first six, specified

New fields are optional, so older copies of the app still open the board.

### 1. Is my work safe? (C27)

**Why.** Backups, history and sync are built, but backup and sync are off until someone finds them in Library Options, and nothing says how things stand.

**Behaviour.**
- One line at the foot of the library, always there, always one of these: "Only on this iPad", "Backed up today at 14:10", "In sync with Boards, 2 minutes ago", or a warning with its cause, such as "No backup for 9 days: the folder cannot be opened". The worst state wins.
- Tapping it opens **Where Your Boards Are**: how many boards are on this device and when the last was saved; the backup folder, last backup and Back Up Now; the sync folder, last sync and what is waiting; how long history and Recently Deleted are kept. It ends with one fixed sentence: "Deleting the app deletes the boards on this iPad."
- One suggestion, as a card in the library and never an alert, once there are three boards or a week has passed with neither backup nor sync: "Your boards are only on this iPad. Keep a copy in a folder?" with Choose Folder and Not Now. Not Now hides it for 30 days; a second Not Now hides it for good.
- Before syncing with a folder that already holds boards, say what will happen: "This folder has 31 boards. They will be added to your 12. Nothing here is removed." Afterwards: "43 boards here, 43 in the folder." After Stop Syncing: "Your 43 boards are still on this iPad."

**Edge cases.** The folder is on a drive that is unplugged, in iCloud Drive with no network, full, or no longer allowed: each has its own words. Locked boards are left out of sync and, unless allowed, of backups: count them ("41 of 43; 2 locked boards are only on this iPad"). A backup marked incomplete never counts as the last backup. Clocks may differ or go backwards: never show a time in the future. The Mac says "Mac". Ages change while the page is open.

**Do not build.** A cloud account, a check of iCloud's own state (we cannot see it), scores, badges or notifications. Do not promise "safe": say where the copies are and how old.

**Proof.** A table test covers every combination of backup, sync, lock and failure and checks the one line shown. A property test turns sync on, off and on again against empty, shared, damaged and foreign folders, and the number of boards on the device never falls. A UI test makes three boards, sees the card, declines twice and never sees it again. Then ask five people "If this iPad broke now, what would you lose?"; at least four answer correctly.

### 2. A board anyone can open (C28)

**Why.** 20 posts over three rounds are about people who cannot open a board because they lack the app or the device. draw.io exports HTML, but it needs the network and draw.io's own script to show anything [S744].

**Behaviour.** Export, then **Web Page…** makes one `.html` file that opens in a current browser on any computer, phone or tablet, with no network. It shows the board as we draw it, fitted to the window. Drag, wheel, pinch and the arrow keys move and zoom; there are buttons for Fit, plus and minus. Frames and scenes are listed in a menu that goes to them. Links work. Text can be selected and found with the browser's own search. A choice asks "Include sound and video (84 MB)", off by default above 20 MB, and the size is shown before saving. A selection or a frame can be exported the same way. Build it on the SVG exporter, with one small hand-written script and no third-party code.

**Edge cases.** Without scripts (some mail previews block them) the whole board still shows, fitted, only without zoom buttons. Covered answers follow the existing question and, when kept covered, are not in the file at all. Titles and text are escaped, and only `http`, `https` and `mailto` links are kept, as SVG export does now. A content security policy in the file forbids every network request. Links to other boards show the name and do nothing. PDF pages become pictures, as in SVG. Dark boards stay dark; paper grids are drawn. A locked board asks as other exports do, and the file is not encrypted: say so. Past 20,000 drawn elements, or 100 MB, warn and offer PDF. A cancelled export leaves no file.

**Do not build.** Editing, comments, hosting, links, expiry, analytics or a viewer that loads from the web.

**Proof.** With the network off, the file opens in Safari, Chrome and Firefox and matches our own PNG within the usual tolerance; the browser logs no request. A test searches the bytes of a covered export for the answer and finds nothing. A board whose title and text contain script tags runs none. The 5,000-item board opens in under three seconds on an ordinary laptop. A person with a Windows computer, sent the file by mail, finds a named frame without help.

### 3. New boards that say what they are for (C26)

**Why.** New Board opens an empty board called "Untitled". Our 14 templates are under Insert, then Template…, as a list of names without pictures.

**Behaviour.** New Board opens a small sheet: **Blank** first and largest, then eight starting points, each a picture, a name and a few words: Lesson or Lecture, Mind Map, Plan a Week, Meeting, Work Through a Problem (grid paper), Mood Board, Trip, Game Map (hexagon paper). "All Templates" leads to the rest. Pictures are drawn by the app from the template itself, so they cannot go stale, in light and dark. The board opens with a few sample items and a bar: "These are examples. Clear Examples / Keep". It is named after the choice and the day, "Meeting, 24 December", in the person's own date format. Command-N, and Return in the sheet, make a blank board at once. "Always Start Blank" in the sheet skips it. The same pictures replace the list under Insert.

**Edge cases.** In a folder, the board is made there. Clear Examples removes only untouched samples; one that was edited or moved stays. It is one undo step. VoiceOver reads name and words, not the picture. At the largest text size the pictures give way to a list. Shortcuts and `anycolour://` links never show the sheet. The Start Here board stays as it is.

**Do not build.** An online gallery, templates made by AI, categories, a tour, or questions about who the person is.

**Proof.** Every starting point is built, saved, opened and drawn in a test, and Clear Examples leaves exactly the empty structure. A UI test makes a blank board with two keys. Then show the sheet to five people who have never seen the app; four pick one within ten seconds and can say what they would use it for.

### 4. Handwriting that stays with its note (C29)

**Why.** Eight people describe the same surprise: move a sticky note and the writing stays behind ([D590](https://www.youtube.com/watch?v=4rgxEjm-Sz0&lc=UgxBB2ryDkBQFx5j2vd4AaABAg), [D593](https://www.youtube.com/watch?v=TZJ8X5seMBE&lc=UgyIJnHCe2XJkG40sQF4AaABAg), [D670](https://www.reddit.com/r/applefreeform/comments/1obbkdn/)). We do the same unless both are grouped by hand. Frames already hold what is drawn in them, through `ItemMeta.container`.

**Behaviour.** A stroke that starts on a sticky note and has at least four fifths of its length inside belongs to that note. Moving, copying, duplicating, deleting, turning, locking, hiding, reordering, tidying or connecting the note takes the writing along, as one undo step. Resizing the note leaves the writing its size and its distance from the top left corner. Tapping the writing selects the note; a second tap selects the writing alone. Dragging writing off the note frees it; dropping writing wholly on a note attaches it. The menu has **Attach to Note** and **Detach from Note**. The outline and Find treat attached writing as the note's text.

**Edge cases.** Two overlapping notes: the top one takes it. A stroke across two notes, or one that circles a note, belongs to neither. Strokes are saved in groups, so one on the note must not join one beside it. Notes in frames: the writing belongs to the note, the note to the frame. A locked note still takes writing. Erasing works as before. If one person deletes the note while another writes on it, the new writing stays on the board. Old boards are not changed on opening; select a note and its writing and choose Attach. An older app shows everything in place but moves the note alone.

**Do not build.** The same for shapes, pictures or tables, where people draw round things as often as on them. PDF pages can follow if this works.

**Proof.** Core tests for each verb above, for the four-fifths rule at its edges, and for undo. The fuzzer adds attached ink to its boards; sync and live sharing end with the same board on both sides. A UI test writes on a note, drags it, and compares the pictures. On a real iPad, 20 notes written and moved at normal speed all keep their writing, and no arrow drawn past a note is captured.

### 5. What takes the space, and making it smaller (C30)

**Why.** Boards of 2 to 3 GB filled one person's iCloud ([D672](https://www.reddit.com/r/applefreeform/comments/1vvpz1a/)); an earlier one reached 93 GB (D032). Our boards travel through the same folders and backups.

**Behaviour.** Library Options, then **Storage…**: the total for this device, then boards by size, each split into video, sound, pictures, PDFs, drawing and earlier versions, and Recently Deleted as a line of its own with Empty. A board opens its largest items, each with a picture and Show on Board. **Make Smaller…** on a board offers three ticks with the saving beside each: pictures to twice the sharpness they need at 100% on the board (never under 2,048 pixels on the long side), video to 1080p, and earlier versions older than 30 days removed. It says what will be lost, shows progress, and can be cancelled.

**Edge cases.** Earlier versions keep the large originals, so shrinking alone may free nothing: work out the true saving and say when versions must go too. A picture used twice is counted once. Cropped pictures keep what the crop hides. Transparency, orientation and wide colour survive. Something already small is left alone, never made larger. Locked boards show only a total until opened. A board open on another device: the new, smaller file wins only if nobody changed the item. If the device is nearly full, there must be room to write the new file before the old one goes; if not, say so. Nothing happens by itself.

**Do not build.** Automatic clean-up, thinning of ink, compression settings, or moving files to a cloud.

**Proof.** The parts add up to the size on disk to within 1%, checked on boards of every kind. A 1 GB test board shrinks by at least the amount promised. Exported at normal size, before and after differ by no more than the usual tolerance. Killing the app at each step leaves a board that opens, with either the old files or the new. Opening the page on 500 boards takes under a second and reads no contents.

### 6. Cool and quiet (C35)

**Why.** 39 rows name heat or battery, from an iPad mini ([D554](https://www.youtube.com/watch?v=2sUbuL-vtw4&lc=UgyPudAbh52HPBE9scd4AaABAg)) to an M4 iPad Pro ([D543](https://www.youtube.com/watch?v=tDBQgJIh7M8&lc=Ugx2PXULkkcxtRDtUQJ4AaABAg)), "hotter than when I play games" ([D629](https://www.reddit.com/r/ipad/comments/1le74hj/)). Notability is accused as well ([D547](https://www.youtube.com/watch?v=4KuktdHkARs&lc=UgyYCkOJZTwPcMqvsf94AaABAg)). OwlLuna publishes its measurements and lists battery and Pencil delay as "pending" [S737]. Being first with an honest number is worth more than a feature **[J]**.

**Behaviour, in three steps.**
1. *Still means still.* With a board open and nobody touching it, nothing is drawn and no timer runs. Allowed: the countdown timer once a second, a playing video, live sharing messages.
2. *Writing costs the stroke, not the board.* Reading handwriting, search indexing, thumbnails and the minimap wait until the pen has rested for a few seconds, run at low priority, and stop when the pen comes back. In Low Power Mode, or when the system reports heat as serious, they wait until the app is left or asked.
3. *Measure and publish.* A page in `docs/` with the method, the device, the app version, and the numbers, good or bad.

**Edge cases.** A second screen doubles the drawing: measure it apart. Finding something must still work when indexing has waited: read on demand and say "Reading handwriting…". Waiting work must not be lost when the app is closed. Backup and sync keep their promises even in Low Power Mode, but not in the middle of a stroke. A 120 Hz screen must not cause drawing at 120 Hz when nothing moves.

**Do not build.** A battery meter, a performance switch, or reports sent to us.

**Proof.** `make bench` gains two steps on the Mac: a minute of stillness on the 5,000-item board uses under half a percent of one core and draws no frame; and one stroke costs the same, within a fifth, on 50 items and on 20,000. Then, on a real iPad (A16), an hour of writing from the same script at fixed brightness, unplugged, with the heat state logged, in this app, Freeform and Apple Notes, twice each in different order. Target **[J]**: never "serious", and no more than a quarter above Apple Notes. Publish whatever comes out.

**Next in line:** hold the second screen (C32), one small change once a real screen has been tried, then the keys (C45).

## Do not build, or not yet

| Idea | Why |
|---|---|
| Our own reader for Goodnotes files (C46) | Undocumented, large and changing; free converters exist. Import their output well instead |
| A reader for Freeform's own clipboard format | Its best description calls it private and liable to change with any update [S728]. Pencil ink comes through the public type (C31) |
| A live page for a class on the school network (C40) | One clear request ([D682](https://www.reddit.com/r/edtech/comments/1ssu52w/)), and school networks decide whether it works. Do C28 first: the same page, sent as a file |
| Editing boards in place in Files (C42) | visualOS and Graphite are built that way [S742] [S741]. For us it is a second way of saving, and saving is what must not break **[J]** |
| Infinite zoom | One post. We go from 5% to 800%, where Freeform stops at 10% and 400% ([thread](https://www.reddit.com/r/ipad/comments/1no18zu/)) |
| More AI | Nothing new this round changes 06's view. Two switchers praise its absence or complain of it ([D654](https://www.reddit.com/r/GoodNotes/comments/1ybjjm4/), and a review quoted in [S740]) |

## Ten things most likely to disappoint a new user

From the README, PARITY and `Sources/AnyColourUI`. Order is my guess at how many people each will meet **[J]**.

1. **They cannot simply install it.** A Mac with Xcode, or sideloading, and seven days with a free account. OwlLuna and OpenNotes are one tap away.
2. **Their iPad is refused.** Anything before the A16 or M-series is greeted with "This iPad Is Not Supported". That includes the 9th and 10th generation iPads and older Airs. It opens, but the first words are a refusal.
3. **The pen may not feel right.** Nobody has written on it with a real Pencil. Every number that decides about palms is a guess, by its own test notes. If the first line lags or the board jumps, the rest does not matter.
4. **The eraser takes the whole stroke.** Rubbing out one letter of a joined word removes the word.
5. **Writing on a sticky note stays behind when the note moves.** The same surprise Freeform gives.
6. **New Board is a blank page called "Untitled".** Templates are two menus down and have no pictures. The Start Here board is offered on an empty library, later only under Library Options.
7. **Coming back, they are somewhere else.** Every board opens fitted to its contents, so on a large board the place they were working at is lost.
8. **They cannot bring their old notes.** Goodnotes, Notability and Freeform come in as pictures of pages, unless they find a converter on their own. Pasted handwriting stops being handwriting.
9. **"Share Live" ends at the wall of the room.** There is no link to send, nothing for a friend with a Windows computer or a phone, and no iPhone app. A Mac or iPad on the same network is the only partner.
10. **Nothing says the boards are safe.** Backup and sync are off, both sit in a menu, the Files app shows no boards, and deleting the app deletes them.

Close behind: English only; no share extension, so pages cannot be sent from Safari; sixteen stickers, all emoji; and many tools behind More for someone who switches on every tool.

## Limits

**What could not be read, and what was tried**

| Place | Result |
|---|---|
| **Reddit** | Plain requests, its search, its feeds and two public archives (PullPush, Arctic Shift) all failed or refused. Threads were found through web search and opened one at a time, signed out, in a headless browser that passed Reddit's automatic check. 168 threads had readable posts; about a dozen did not, and pages that refused were left alone. Often only the opening post loaded. Scores were not shown, so no Reddit row has a number |
| **r/dndnext, r/ApplePencil, r/Teachers** | Search returned mostly old threads. Nothing about tabletop play was found that would change 06 |
| **Apple Support Communities** | Closed [S657]; addresses now lead to Apple's support page. The Internet Archive was offline again, so nothing new since round one |
| **Apple Developer Forums** | The list of PencilKit threads loads [S722]; single threads stop at a security check. Only titles were read. Two describe finger drawing being cut off by the Pencil or a resting palm on iPadOS, which bears on our Draw with Finger |
| **Mastodon** | Read through two servers' public tag pages. "Freeform" is mostly a radio station [S759]; the rest is sticker shops and news. No request was found |
| **YouTube** | Descriptions and up to 160 comments a video could be read: 959 comments under 16 videos. Videos were not watched. A keyword search chose about 400 comments to read |
| **Goodnotes help pages** | Blocked. Its export options come from the converters' notes |

**What the numbers do not say**

- **None of this is a poll.** Comments under videos that praise Freeform lean towards praise, and searches for trouble find trouble. The counts are what turned up.
- **Many complaints are old.** Of the 32 YouTube rows on heat, 6 are from 2024 or before and 9 from 2025. A list of changes in the OS 27 releases, copied by a Reddit user, promises smoother Freeform boards ([thread](https://www.reddit.com/r/applefreeform/comments/1u21dsx/)). Reports of crashes on 27 continue ([D639](https://www.reddit.com/r/applefreeform/comments/1wih65s/)).
- **Dates** for Reddit and YouTube are worked out from "3 months ago" and are good to a month, or to a year for older ones.
- **Some posts are by makers of rival apps.** They show what is being built, not what is wanted, and are marked as makers' posts in the data.
- **Downloads and ratings of OpenNotes** are its maker's word.
- **Branches still being built** (graphs of functions, a shape library of your own, hexagon paper) were taken as done and not proposed again.
- **Effort, risk and the targets in the six specifications are guesses.** Nobody has been interviewed, and nothing was tried on a device.
