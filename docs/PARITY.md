# Freeform parity

Against the feature IDs in [`market_research/data/features.csv`](../market_research/data/features.csv).

**Read this first:** the shared code is tested on macOS. The iPad app builds, and all 60 of its UI tests pass in an iPad (A16) simulator with iPadOS 27.3. It starts on a physical iPad, but nothing here has been checked on one, or with an Apple Pencil. "Unverified" below means no test exercises it.

- **Done:** works in the shared code.
- **Partial:** works with the stated gap.
- **Missing:** not built.

| ID | Feature | State | Gap or note |
|---|---|---|---|
| F001 | Boundless canvas | Done | |
| F002 | Pinch zoom and zoom menu | Done | Pinch is unverified |
| F003 | Autosave and rename | Done | |
| F004 | Dot grid toggle | Done | |
| F005 | Canvas colour | Done | Presets and the system colour picker |
| F006 | Dark Mode canvas | Done | White boards draw dark, unless a board is set to Always Light or Always Dark; exports stay light |
| F010 | Pen set | Done | Pen, monoline, pencil, marker, fountain pen, crayon and watercolor on iPad and Mac; erasing is the board's own tool |
| F011 | Thickness, opacity, angle | Partial | Mac: width and opacity for each pen, remembered; nib angle is fixed. iPad: via the system tool picker (unverified) |
| F012 | Fill tool | Done | Shapes, and areas closed by drawn strokes |
| F013 | Ruler | Partial | Comes with the iPad tool picker (unverified) |
| F014 | Draw and hold to snap | Done | Line, arrow, rectangle, ellipse, triangle, diamond, star |
| F015 | Drawing grouping and lasso | Done | Break apart and join drawings; the lasso also takes strokes out of a drawing |
| F016 | Scribble | Partial | System text fields only (unverified) |
| F017 to F019, F021 | Handwriting recognition, refine, maths, scratch-out | Partial | Convert to text, solve sums, scratch to erase; the Handwriting Gym learns one person's words; Neaten Handwriting evens baseline, slant, size and word spacing with a strength slider; synthetic ink only in tests |
| F020 | Draw with finger toggle | Done | iPad, unverified. Starts as the system's Apple Pencil setting says. A resting hand is ignored and what it moved is put back; one-finger scrolling stops once a Pencil is used, unless turned back on |
| F030 to F033 | Text, sticky notes, text in shapes, styles and lists | Done | Formatting on part of the text: bold, italic, underline, strikethrough, color, highlight, size, font and web links; bullets, numbers and checklists per line with indents, ticked by a tap on the canvas. Table cells have one style each; typing on iPad is unverified; checklist lines can carry a due date, with or without a time; Insert Date and Insert Time |
| F040 | Shape library | Done | 337 shapes in 10 categories, searchable |
| F041 | Shape handles | Done | Corner and side handles; Shift keeps the aspect on Mac |
| F042 | Combine shapes | Done | Unite, intersect, subtract, exclude, break apart |
| F043 | Lines and arrows | Done | |
| F044 | Smoothing strokes into shapes | Partial | Only when held at the end, as F014 |
| F045 | Shapes from text | Partial | Finds library shapes by name or synonym; otherwise draws a rough shape with the on-device model, which needs Apple Intelligence |
| F050 | Connector with shape picker | Done | Let go over empty canvas to add a shape, note or text; touch and Pencil unverified |
| F051 | Connector routes and endpoints | Done | Ends drag to re-attach |
| F052 | Add connected shapes | Done | Button on the selected item |
| F060 | Tables | Done | Double-click a cell to edit it; Return moves on |
| F061 | Table styling | Done | Fill, text style and size for a cell, row or column; insert and delete rows and columns anywhere; no setting to lock proportions |
| F062 | Items in cells | Done | Drop an item on a cell: the cell grows to fit and the item stays with the table; dragging with a finger or Pencil unverified |
| F070 | Media | Done | Images, PDF pages, links, stickers, any file as a card; voice notes and video play in place on the board, with a full player for video; not tried on a device |
| F071, F075 | File attachments and preview | Done | Quick Look |
| F072 | Masking | Done | Six mask shapes |
| F074 | Scan and camera | Partial | iPad only; never run on a device |
| F076 | Share sheet | Partial | Opens images, PDFs, text, saved web addresses, boards, JSON Canvas and Excalidraw files; no Share Extension, so not live web pages or selected text; not tried on a device |
| F077 | Stock images | Missing | Openverse asks apps to register, and Wikimedia Commons search refused our requests |
| F073 | Crop and image effects | Done | Crop, flip, rotate, adjustments, filters, remove background |
| F080 to F085 | AI features | Partial | On-device brainstorm, mind map, summary, tasks, rewrite; and images from words or a sketch with Image Playground; needs Apple Intelligence, so image creation is untried |
| F090 | Copy and paste style, default style | Done | |
| F091 | Reusable text styles | Done | Four built in, plus your own by name; kept on each device, not synced |
| F100 | Move, rotate, resize | Done | Shift constrains on Mac; turned items resize along their own axes |
| F101 | Match size | Done | A button, not a gesture |
| F102 | Multi-select | Done | Marquee, lasso, Select All; Shift-click on Mac |
| F103 to F106 | Align, distribute, group, order, lock, snapping and guides | Done | |
| F110 to F116 | Collaboration | Partial | Nearby devices, or by address (F341), join with a code; not tried on two real devices |
| F120 | Scenes | Done | A frame can be made a scene |
| F121 | Scene export and print | Done | One page per scene |
| F130 | Folders and subfolders | Done | |
| F131 | Favourites, duplicate, sort, grid | Done | Grid with thumbnails when no board is open |
| F132 | Recently Deleted, 30 days | Done | |
| F133 | Search | Done | Titles, tags, typed text, handwriting and words in pictures, on one board or across the library |
| F140 | Send a copy | Done | Saves a board package; importable |
| F144 | Shortcuts | Done | Create board, add note, export PDF; not tried in the Shortcuts app |
| F142 | Print | Done | One sheet, a sheet for each frame or scene, or a poster over many sheets, with a preview; see F318 |
| F141 | PDF export | Done | Any size of board, with progress and Cancel; pages stay sharp and their text can be selected. 20,000 items take 4–6 seconds and about 560 MB on an M4 Max Mac |
| F143 | PNG | Done | Any size of board, up to 8192 pixels a side, with progress and Cancel |
| F145 | Keyboard shortcuts | Done | Listed in the menu bar; those of the outline are tested, the rest are not. They can be changed, see F333 |
| F150 | VoiceOver | Partial | Every item can be reached and acted on, and says where its lines lead; rotors for frames and lines; not tried with VoiceOver on a device. Checklist lines are read with their state and can be ticked |
| F151 | Analytics opt-out | Done | There is no analytics |
| F160 | Apple platforms | Done | iPad and Mac |
| F161 | visionOS | Missing | |
| F162 | Sync | Partial | Through a folder you choose (iCloud Drive, Dropbox, a server); edits made apart are merged. Locked boards and version history stay on the device. Not yet tried with real cloud folders |

## Competitor and quality rows

| ID | Feature | State | Note |
|---|---|---|---|
| F200 | Mind map | Done | Add child and sibling topics, tidy |
| F201 | Layers | Done | Hide, lock, move to layer |
| F202 | Templates | Done | 18, each with a picture drawn from the template itself |
| F203 | Comments | Done | Notes on items; single user |
| F204 | Voting and timer | Done | Vote counts and a countdown |
| F207 | Nested boards | Done | Cards that open another board |
| F208 | Version history | Done | Automatic and named versions, restore |
| F205 | Web links and embeds | Done | Link cards and links on any item; a card can show its live web page on the board, one at a time and only when asked; not tried on an iPad |
| F206 | PDF import and annotation | Done | Choose pages, in a column or grid; sharp at any zoom; words found by Find and library search, scans included; export with annotations keeps the original text |
| F209 | Offline | Done | Everything is local |
| F210 | Privacy | Done | Locked boards are encrypted, with their history and tags; opened by Face ID, the passcode or a password. Names stay visible. Face ID and the keychain are not tried on a device |
| F214, F216 | Other platforms, self-hosting | Missing | |
| F215 | API | Partial | anycolour:// links and Shortcuts |
| F211 | Open formats | Done | PNG, PDF, SVG, JSON Canvas, documented package. SVG keeps text formatting and the thickness of ink; JSON Canvas gets the plain text |
| F212 | Import other apps' formats | Partial | Excalidraw, with its images, and JSON Canvas; SVG images inside Excalidraw files are skipped on iPad |
| F213 | Native iPad app | Partial | Simulator only so far |
| F300 | Performance on large boards | Partial | On an M4 Max Mac with 5,000 items, scrolling, pinching and moving a note take 1–4 ms a frame; drawing with the mouse takes about 12 ms. Measured with `make bench` up to 20,000 items and 50,000 strokes; nothing measured on an iPad |
| F301 | Data safety | Done | Flushed atomic saves, at most 3 seconds behind while someone keeps writing; boards with impossible numbers in them are refused; version history, and dated backups of the whole library that are read back to check them; power loss untested, backups not tried on a device |
| F302 | Sync and sharing reliability | Partial | Live nearby sharing, and folder sync tested for offline edits, conflicts, deletions, and late or damaged files; not yet tried on real devices |
| F303 | Pricing | Done | Free, Apache-2.0 |
| F304 | Frames | Done | Titled regions that hold items; nest, export alone, become scenes; not rotatable; not imported from other apps |
| F305 | Tidy Up | Done | Row, column or grid in reading order; sticky notes stacked by color; loose lines stay put |
| F309 | First minutes | Done | A Start Here board whose list ticks itself; new people start with a short tool strip and can show every tool. Not yet watched with real newcomers |
| F306 | Find a Tool | Done | Every command, by its name or an everyday word, with where it lives |
| F307 | Two-finger undo, three-finger redo | Done | iPad, unverified on a device. A note says what changed; can be turned off |
| F308 | Left-handed layout | Done | iPad. Moves the pens, map, zoom, timer and selection bar; the tool strip stays across the top |
| F310 | Reading View | Done | Hides the tools and lets nothing change; a tap opens cards |
| F311 | Audience View | Done | The board alone on a second screen or in a Mac window, following the presenter or the scene; playing videos and live web pages do not show there. Not tried with a real second screen |
| F312 | Drawing to scale | Partial | Units and scales such as 1:50, typed sizes and angles, sizes shown while drawing, lengths on lines, paper ruled in round numbers; set squares, a protractor and a compass are F339 |
| F313 | To Do across boards | Done | Unticked checklist lines on every board under Overdue, Today, Later and No Date, with due dates and optional reminders; ticking works in both places; locked boards are left out and counted. Notifications and the long-press menu are not tried on a device |
| F314 | Outline | Done | The board as a searchable list of frames, groups, items and lines; add, rename, delete, re-order, move to a frame and connect without dragging; exports as Markdown. Re-ordering moves things on the board. No blind, switch or voice user has tried it, and the iPad keyboard is untried |
| F315 | Keyboard on the canvas | Done | Arrows go to the nearest item, J follows a line and Shift-J goes back, Return edits; Option with an arrow nudges, Shift nudges further. Untried with an iPad keyboard |
| F316 | Covers | Done | Hide an answer, touch to reveal it, one at a time or all in reading order. Exports leave covered answers out of the file unless you ask for them; JSON Canvas and Markdown drop what is even partly covered, and an annotated PDF refuses when a cover lies over a page. The board file itself still holds the answers |
| F317 | Pages | Done | Frames the size of A4, A3, Letter or a 16:9 slide, either way up, with lined, grid or Cornell paper. They print and export at their real size |
| F318 | Posters | Done | Any scale, over up to 500 sheets of A4, A3, Letter, Legal or Tabloid, with a shared strip, cut marks and a label on each. Lengths are checked in the PDF and in what the Mac hands its printer; nothing has been on real paper, and on iPad the paper is only suggested to the printer |
| F319 | PDF passages that link back | Done | Select words on a PDF page by dragging, tapping or with the arrow keys; copy, highlight, or make a note whose Go to Source finds the words again after the page was moved, resized, turned or cropped, or in another copy of the page. Whole words only; scans have no text to select. A highlight is a shape grouped with its page. Not tried with a finger, a Pencil or VoiceOver on a device |
| F320 | Graphs of functions | Done | Up to six typed formulas on the same axes, among them circles and other equations in x and y, with an automatic or chosen range; drawn as lines at any zoom and in PDF and SVG. No sliders, inequalities, polar or parametric curves, and nothing to trace along a curve. Older versions show a box with the formulas in it. Not tried with VoiceOver or an iPad keyboard, nor with real handwriting |
| F321 | My Shapes | Done | Keep anything selected but PDF pages, videos and files under a name, with pictures up to 2 MB; use, rename and delete it in the Shape Library; synced, in backups, and given away as an `.acylshapes` file. A deletion on one device holds on all. Added by a tap, not by dragging. Not tried on a device |
| F322 | Mermaid flowcharts | Done | Paste, drop or import `.mmd`: nodes, arrows, labels, colors and nested subgraphs become shapes, attached lines and frames, laid out in layers. Copy As, Mermaid turns them back. Sequence diagrams have a row of their own (F335), and other kinds of Mermaid diagram are pasted as text; `click` and `linkStyle` are passed over |
| F323 | Where your boards are | Done | A line at the foot of the library says where the copies are and how old, or why there is no new one; a page behind it has the rest. Suggests a backup folder at three boards or after a week, twice at most. Says what syncing with a folder will do before it starts, and turning sync on, off and on again never removes a board. Whether iCloud Drive has sent a file on cannot be seen. Drives, servers and iCloud Drive are not tried on an iPad, and nobody has been asked yet what they think they would lose |
| F324 | Web page | Done | A board, a selection or a frame as one `.html` file: pan, zoom, a menu of frames and scenes, links, the browser's own search, and sound and video if wanted. It fetches nothing and runs only its own script. Without scripts the whole board still shows. A board set to be dark stays dark; one that follows the system is light. The grain of pencils and crayons becomes an even tint. Attached files show by name only, and some browsers cannot play video from an iPhone. The file is not encrypted. Checked in Chromium and WebKit on a Mac; not in Firefox, on Windows, or on a phone |
| F325 | New boards that say what they are for | Done | New Board offers Blank and eight starting points, such as Lesson or Lecture, Meeting and Trip, with pictures; twelve more under All Templates. Examples on the board go away together, but for those you have changed or used. Command-N makes a blank board at once, and Always Start Blank skips the question. Once a board has been closed, its examples are ordinary items. Return in the sheet makes a blank board on a Mac; on iPad that is unknown: in the simulator no key reaches a sheet, not even the Escape that closes any, and nobody has tried it with a real keyboard. Not yet shown to newcomers, nor tried on a device or with VoiceOver |
| F326 | Handwriting that stays with its note | Done | A stroke that starts on a sticky note, with four fifths of its length on it, goes wherever the note does, and is found and listed with it. Tap once for the note, again for the writing; drag it off to free it. Older boards change only with Attach to Note. Not on shapes, pictures or tables. An older version of the app shows the writing in place, but moves the note alone. Not tried with a real Pencil |
| F327 | Erasing | Done | Whole strokes, or only what the eraser touches, in three widths; highlighter only if wanted. What is rubbed out is stored as a mask, so the rest keeps its texture |
| F328 | A board opens where you left it | Done | Place and zoom, on each device by itself. Shows everything when nothing is left there |
| F329 | Paste handwriting as ink | Done | From apps that copy PencilKit ink, such as Notes and Freeform. Tested with ink put on the Mac pasteboard by a test, not with those apps |
| F330 | Storage | Done | What each board takes, split into video, sound, pictures, PDFs, other files, drawing and earlier versions, and its largest items. Make Smaller shrinks pictures to twice the detail they need, videos to 1080p, and removes old versions, saying first what that frees; the board closes for a moment, and Undo starts afresh. Large files that a remaining version needs are left alone. Not for a board shared live. Large videos, and the app being left half-way, are not tried on a device |
| F331 | Hold the second screen, or show the whole page | Done | Follow Me, Hold and Whole Page, in a bar above the board while a second screen or the Audience View window is there. A held picture is let go when its board is locked or deleted, and when a locked board closes. Whole Page keeps to one frame or page until you turn it. Tested with the Mac window; not tried with a real second screen, and so without a picture in the README: the simulator cannot show one |
| F332 | Cool and quiet | Partial | With nobody touching it the app uses about 0.02% of a core on a Mac, and rapid strokes are saved together. No iPad has been measured: [BATTERY.md](BATTERY.md) has the numbers and the method |
| F333 | Your own keyboard shortcuts | Done | Keyboard Shortcuts… under View, or More on iPad: any command takes any free key, or none. A key in use is refused with the name of the command that has it, and so are those the system or the canvas needs. Menus, buttons and the canvas follow the choice, which stays on the device. Cut, Copy and Paste keep their keys, and so do Delete and Select All on iPad; board links, saved styles and My Shapes cannot have one, nor can function keys. Tested on a Mac; not tried with an iPad keyboard or VoiceOver |
| F334 | Knowledge maps | Done | By typing: a fact on each line (`A -> B`, `A -knows-> B`, `A -- rel -- B`), or three parts from a table, with a live preview; an existing map opens as text and keeps its places. By hand: drag the plus beside a node to empty board for a new node, or to another node for a line. Arrange Nodes sets out anything joined by lines, around what is locked. Four kinds of node, four of line, five themes; a kind survives a change of theme. All of it is ordinary shapes and lines; an older version of the app shows curves between nodes as its own S-shaped ones. At most about 400 nodes from text. Not tried on a device, and its iPad test has not been run |
| F335 | Sequence diagrams | Done | A builder with a live preview: name who takes part, then add messages, replies, notes, bars and blocks (repeat, if and otherwise, maybe, at the same time), and put them in order by dragging or from the keyboard. The same diagram as Mermaid text beside it, either side changing the other, with what is wrong said in plain words. On the board it is ordinary shapes and lines in a frame; a double tap opens it again, and what you moved, recolored or retyped by hand is kept until you ask to put it back. Paste or import `sequenceDiagram` text, and Copy As, Mermaid. Boxes around participants are left out, and people created or destroyed on the way are there from start to end. An older version shows the diagram but cannot open it. Not tried on an iPad, with VoiceOver or with an iPad keyboard |
| F336 | Make Room | Done | Drag anywhere with the tool: things below move down, or things to the right move right; drag back to close a gap. The line and what will move are marked on the press, before anything moves. Groups, frames, tables, notes with their writing, knowledge maps, sequence diagrams and marks on a picture stay whole and go by their middle; attached lines follow. Locked and hidden things stay, with all that belongs to them; making room can push things onto something locked, but closing stops before things touch. Started on a page (a frame of a paper size, or with ruled lines), it moves only what is on that page and stops at the page's edges; started beside it, pages move whole. Lines do not hold anything back. Also by keyboard and from a bar for VoiceOver, where each press is a step to undo. Not tried on a device or with VoiceOver, and its iPad test has not been run |
| F337 | Rows become sticky notes | Done | Paste as Sticky Notes makes a note of each line of a list, without its marks, or of each row copied from a spreadsheet, with a line for each cell. Opening or dropping a `.csv` or `.tsv` file does the same; pasting or attaching one keeps it as a file. The notes stand in a grid beside what is there and go with one undo. A heading row becomes a note too, and formulas stay text. At most 20,000 rows, and 100 cells or 10,000 characters in each; it says so when something is left out. Commas in copied text count as columns only when every line looks like a CSV. Tested with text made by the tests, not with those apps; the iPad test for it has not been run |
| F338 | Readable copies | Done | Off until you choose a folder. Then every board has a file of its own there, as PDF, Markdown outline or web page, written when you close the board or leave the app, and never while somebody draws. What covers hide is left out; locked and empty boards have no copy, and locking a board deletes its file. Renaming renames it, and it goes when the board is gone from Recently Deleted. A file changed by somebody else is never replaced or deleted: the next copy goes beside it. On a disk that cannot promise that a name is free, such as ExFAT, that is looked at just before. When something fails the last copy stays, and the page Where Your Boards Are says why. Quitting the Mac app right after closing a board puts its copy off until the next start. A web page goes without sound and video over 20 MB. Two devices need a folder each. They cannot be turned back into boards. Not tried on an iPad: iCloud Drive, being stopped in the background, and whether ink can be drawn there at all; if not, the copy is made when you come back |
| F339 | Set squares, protractor and compass | Done | Geometry Tools, under Tools on a Mac and More on iPad: a set square of 45°, one of 30° and 60°, a protractor and a compass, one at a time. They lie on the canvas and are never part of the board. A finger or the pointer moves them, two fingers or a handle turn them, catching at every 15°; the Pencil draws. A line begun beside an edge lands on it and stops where the edge does; the protractor's arm and curve work the same. On iPad the line runs freely under the Pencil and moves onto the edge when you lift it, because PencilKit does not let its live ink be bent; on a Mac it is straight from the start. The compass shows its radius in the board's units, takes a typed one, and draws an arc or a circle live with the pen in hand. Set squares and protractor keep their size on screen at any zoom, and the marks of the set squares follow the scale of the board. The angle, the turn and the radius can be typed and are read by VoiceOver. An audience on a second screen does not see the tools, and the reading view has none. Not tried on a device or with VoiceOver, and the iPad test has not been run |
| F340 | Pictures with a scale | Done | Set Scale of Picture…, for a map or plan that you add yourself, or a page of a PDF: drag two points to places you know and type how far apart they really are, in any unit from millimeters to miles. From then on a line with both ends on the picture shows its length on the ground, and so do sizes while you draw there. It stays right when the picture is resized, stretched, cropped, turned, mirrored or copied. Scale Bar draws a round length in a corner, which every export has; it lies along the picture's own width, so on a turned picture it is turned too. A line that ends beside the picture, or on another one, goes by the units of the board. Lines drawn on such a picture are not attached to it. A flat scale: a map of a whole continent is stretched towards its edges, and lengths there are only about right. An older version of the app opens the board but forgets the scale if it saves it. There is no map to search for places: Apple's terms do not let an app keep one. Not tried on a device, and its iPad test has not been run |
| F341 | Join by address | Done | For networks that hide devices from each other. Share Live, Show Join Code, Cannot See This Board? shows the device's addresses with the port, likeliest first, IPv4 and IPv6, to read out or copy; Join a Nearby Board, Enter an Address takes one, or the name of a device, with its port. The code, the encryption and the limits are the same as for a board found nearby. The port stays the same while the board is shared. A dropped connection does not come back by itself: join again with the same address and code, which makes a new copy of the board. Nothing listens that did not before: while a board is shared, the port is open on every network the device is on. Only addresses that the internet does not carry are shown, so a network that gives out public ones shows none. Guest networks that let no device reach another block this too. No QR code. Tested on one Mac with real connections to itself, and its sheets in an iPad simulator; not tried on two devices, on such a network, over a VPN or with VoiceOver |

## Beyond the research list

Favorite pens, paper styles, minimap, floating selection actions, board tags, file attachments, paste and drag and drop from other apps, export of a selection, and import and export of single boards.
