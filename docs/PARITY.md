# Freeform parity

Against the feature IDs in [`market_research/data/features.csv`](../market_research/data/features.csv).

**Read this first:** the shared code is tested on macOS. The iPad app builds and its four UI tests (ink surviving a relaunch; shape, sticky note and undo; draw-and-hold; print) pass in an iPad (A16) simulator. Nothing has run on a physical iPad or with an Apple Pencil. "Unverified" below means no test exercises it.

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
| F006 | Dark Mode canvas | Done | White boards draw dark; exports stay light |
| F010 | Pen set | Partial | iPad: seven PencilKit inks, erasing is the board's own tool; Mac has one pen |
| F011 | Thickness, opacity, angle | Partial | Via the iPad tool picker (unverified); Mac has width only |
| F012 | Fill tool | Partial | Shapes have a fill colour; no fill tool for drawn outlines |
| F013 | Ruler | Partial | Comes with the iPad tool picker (unverified) |
| F014 | Draw and hold to snap | Done | Line, rectangle, ellipse; tested on iPad with a finger, not a Pencil |
| F015 | Drawing grouping and lasso | Partial | Nearby strokes form one item; lasso selects items, not strokes; no break apart |
| F016 | Scribble | Partial | System text fields only (unverified) |
| F017 to F019, F021 | Handwriting recognition, refine, maths, scratch-out | Partial | Convert to text and solve sums (on request, tested on synthetic ink only); no refine or scratch-out |
| F020 | Draw with finger toggle | Done | iPad, unverified |
| F030 to F033 | Text, sticky notes, text in shapes, styles and lists | Done | |
| F040 | Shape library | Done | 337 shapes in 10 categories, searchable |
| F041 | Shape handles | Done | Corner and side handles; Shift keeps the aspect on Mac |
| F042 | Combine shapes | Partial | Unite, intersect, subtract, exclude; no break apart |
| F043 | Lines and arrows | Done | |
| F044 | Smoothing strokes into shapes | Partial | Only when held at the end, as F014 |
| F045 | Shapes from text | Missing | |
| F050 | Connector with shape picker | Partial | Connectors attach to items; no picker |
| F051 | Connector routes and endpoints | Done | Ends drag to re-attach |
| F052 | Hold connector to add shapes | Missing | |
| F060 | Tables | Done | Cells are picked from a list while editing |
| F061 | Table styling | Partial | Whole-table text style and line colour |
| F062 | Items in cells | Missing | |
| F070 | Media | Partial | Images, PDF pages, links, stickers, any file as a card; no inline video |
| F071, F075 | File attachments and preview | Done | Quick Look |
| F072 | Masking | Done | Six mask shapes |
| F074, F076, F077 | Scan, share sheet, stock images | Missing | |
| F073 | Crop and image effects | Partial | Crop and flip; no colour adjustments |
| F080 to F085 | AI features | Missing | |
| F090 | Copy and paste style, default style | Done | |
| F091 | Reusable text styles | Missing | |
| F100 | Move, rotate, resize | Done | Shift constrains on Mac; turned items resize along their own axes |
| F101 | Match size | Done | A button, not a gesture |
| F102 | Multi-select | Done | Marquee, lasso, Select All; Shift-click on Mac |
| F103 to F106 | Align, distribute, group, order, lock, snapping and guides | Done | |
| F110 to F116 | Collaboration | Missing | v0.1 was scoped single-user |
| F120 | Scenes | Done | |
| F121 | Scene export and print | Done | One page per scene |
| F130 | Folders and subfolders | Done | |
| F131 | Favourites, duplicate, sort, grid | Done | Grid with thumbnails when no board is open |
| F132 | Recently Deleted, 30 days | Done | |
| F133 | Search | Partial | Titles and typed text across boards; find within a board; not handwriting |
| F140 | Send a copy | Done | Saves a board package; importable |
| F144 | Shortcuts | Missing | |
| F142 | Print | Done | |
| F141 | PDF export | Done | |
| F143 | PNG | Done | A real export |
| F145 | Keyboard shortcuts | Done | Not covered by tests |
| F150 | VoiceOver | Partial | The canvas reports a summary; items are not individually reachable |
| F151 | Analytics opt-out | Done | There is no analytics |
| F160 | Apple platforms | Done | iPad and Mac |
| F161 | visionOS | Missing | |
| F162 | Sync | Missing | |

## Competitor and quality rows

| ID | Feature | State | Note |
|---|---|---|---|
| F200 | Mind map | Done | Add child and sibling topics, tidy |
| F201 | Layers | Done | Hide, lock, move to layer |
| F202 | Templates | Done | 14 |
| F203 | Comments | Done | Notes on items; single user |
| F204 | Voting and timer | Done | Vote counts and a countdown |
| F207 | Nested boards | Done | Cards that open another board |
| F208 | Version history | Done | Automatic and named versions, restore |
| F205 | Web links and embeds | Partial | Link cards and links on any item; no live embed |
| F206 | PDF import and annotation | Partial | Pages become images you can draw over |
| F209 | Offline | Done | Everything is local |
| F210, F214 to F216 | Encryption, other platforms, API, self-hosting | Missing | |
| F211 | Open formats | Done | PNG, PDF, SVG, JSON Canvas, documented package |
| F212 | Import other apps' formats | Partial | Excalidraw and JSON Canvas; Excalidraw images are skipped |
| F213 | Native iPad app | Partial | Simulator only so far |
| F300 | Performance on large boards | Partial | M0 benchmark only; nothing measured on an iPad |
| F301 | Data safety | Done | Flushed atomic saves and version history; power loss untested |
| F302 | Sync and sharing reliability | Missing | No sync |
| F303 | Pricing | Done | Free, Apache-2.0 |
