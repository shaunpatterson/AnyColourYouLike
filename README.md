<p align="center">
  <img src="docs/images/logo.svg" alt="Any Colour You Like: a pen line enters a sketched prism and leaves as six strokes of ink" width="820">
</p>

<p align="center">
  <b>An open-source infinite whiteboard for iPad and Apple Pencil.</b><br>
  Your boards are files on your device. No account, no subscription.
</p>

<p align="center">
  <img alt="Licence: Apache-2.0" src="https://img.shields.io/badge/licence-Apache--2.0-blue">
  <img alt="Platform: iPadOS 26 and macOS 26" src="https://img.shields.io/badge/platform-iPadOS%2026%20%7C%20macOS%2026-black">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-orange">
  <img alt="Third-party dependencies: none" src="https://img.shields.io/badge/dependencies-none-brightgreen">
</p>

<p align="center">
  <img src="docs/images/board.png" alt="A planning board with sticky notes, a flowchart, a table and red handwritten notes" width="900">
</p>

> **Early days.** It is tested on macOS and in an iPad (A16) simulator, but hardly on a physical iPad yet, and not with an Apple Pencil. [docs/TESTING.md](docs/TESTING.md) lists what to try.

## Why

Freeform is a good canvas that people keep outgrowing: reviews since iPadOS 27 still report lag, lost work and exports that fail, and Apple's guide describes no layers, no version history and no file format you can read. This project aims to be fast on big boards, careful with your work, and yours: open source, open files, no account. The research behind this project is in [market_research/](market_research/README.md).

## Features

<table>
<tr>
<td width="50%" valign="top">

### ✏️ Draw
- Apple Pencil draws the moment it touches, whatever tool is chosen
- Rest your hand on the screen; tap with two fingers to undo, three to redo
- Left-handed or right-handed layout
- PencilKit pens, pencil, marker, fountain pen, crayon and watercolor
- Up to eight favorite pens, one touch away on every board
- Draw and hold for lines, arrows, rectangles, ellipses, triangles, diamonds and stars
- Scratch out to erase, or use the eraser on whole strokes, on part of one, or on highlighter only
- Handwriting to text, and it solves your sums
- Neaten Handwriting: your own hand, evened out, with a strength slider
- Handwriting Gym: copy phrases, mark what it misreads, and it learns your hand, on your device
- Write on a sticky note and it stays there: move, copy, turn or delete the note and the writing goes too
- Lasso part of a drawing, break apart, join, fill

</td>
<td width="50%" valign="top">

### 🧱 Build
- 337 shapes, searchable, with boolean combine
- My Shapes: keep your own parts, use them on any board and every device, and give them away as a file
- Sticky notes and text with real formatting, checklists you can tick, and reusable styles
- Tables with their own cell colors and sizes, and items inside cells
- Connectors that stay attached, with labels and dashes, and a shape picker where you let go
- Frames that hold what you put in them, and Tidy Up
- Pages with their real size, and lined, grid or Cornell paper
- New boards that start from a lesson, a week, a meeting, a trip, a game map and more, with examples you clear in one tap
- 20 templates and keyboard-friendly mind maps
- A Start Here board that ticks itself, and a short tool strip until you want every tool
- Reading View that nothing can change, and an Audience View for a second screen that follows you, stands still while you look something up, or shows the whole page
- Find a Tool (Command-K): type what you want to do, in your own words
- Your own keyboard shortcuts: any command, any free key
- To Do: due dates on checklist lines, and everything unfinished on every board in one list
- Knowledge maps: type facts such as `Record -> Chunk`, or drag new nodes out of old ones; the map sets itself out, in five themes
- Graphs of functions: type `y = sin(x)/x` or `x^2 + y^2 = 9`, up to six on the same axes
- Sequence diagrams: say who takes part and what happens between them, step by step, and open them again to change them
- Draw to scale: real units, typed sizes, and lines that show their length
- Geometry tools: a set square, a protractor and a compass to draw along and with, in the units of the board
- Pictures with a scale: mark two points on a map or a floor plan, say how far apart they are, and lines on it show real distances, with a scale bar if you like
- Covers: hide an answer until you touch it, and leave it out of what you export
- Outline: the board as a searchable list, where you can add, re-order and connect things without dragging
- Make Room: drag a line across the board, and everything beyond it moves apart, or back together
- Layers, groups, locking, snapping, align and distribute

</td>
</tr>
<tr>
<td valign="top">

### 🤝 Work together
- Live sharing with nearby iPads and Macs, no server, with a code to join
- Join by address: where a school or guest network hides devices from each other, type the address the host shows, then the same code
- Sync through a folder you choose, such as iCloud Drive or Dropbox
- Scenes you can present, with a laser pointer
- Timer, voting and comments
- Undo only ever reverts your own changes

</td>
<td valign="top">

### 🗂 Stay organised
- Folders, tags, favorites and thumbnails
- Search typed text, handwriting and the words in pictures
- Version history and Recently Deleted
- A line that always says where your boards are and how old the last copy is
- Storage: what takes the space on every board, and Make Smaller for pictures, videos and old versions
- Boards that link to boards
- Locked boards are encrypted, and open with Face ID or a password

</td>
</tr>
<tr>
<td valign="top">

### 🎞 Bring things in
- Photos, camera, document scans, and PDFs that stay sharp at any zoom
- Select text in a PDF: copy it, highlight it, or make a note that leads back to its place on the page
- Live web pages on the board
- Voice notes and video that play on the board, and any file as a card
- Crop, adjust, filter and remove backgrounds
- Paste, drag and drop, or open files from other apps
- Handwriting copied in Notes or Freeform stays handwriting
- Import Excalidraw, with its images and frames, and JSON Canvas
- Turn a list or cells copied from Numbers, Excel or Google Sheets into sticky notes, one for each row, or open a `.csv` or `.tsv` file
- Paste a Mermaid flowchart or sequence diagram, as chatbots write them, and get shapes and lines you can move

</td>
<td valign="top">

### 📤 Take them out
- One web page that anyone can open, on any computer or phone, without this app and without a network: they move about, zoom, search, follow links and play your recordings
- PNG, PDF, SVG and JSON Canvas, the outline as Markdown, and a flowchart or sequence diagram as Mermaid
- Print one sheet for each page, or a poster over many, at its real size
- Export just the selection
- Send a whole board to someone else
- Shortcuts actions and `anycolour://` links
- Readable copies: a PDF, Markdown outline or web page of every board in a folder you choose, such as an Obsidian vault, kept up to date by itself
- A [documented package format](Sources/AnyColourCore/BoardStore.swift): JSON and your files

</td>
</tr>
</table>

There is also an **on-device assistant** (brainstorm, mind map, summarise, task table, rewrite, create an image) where Apple Intelligence is available, and **VoiceOver** access to every item on the canvas and to where its lines lead. A whole board can be built **from the keyboard**. Nothing is sent to a server.

## Screenshots

| Dark Mode | Your boards |
|---|---|
| ![The planning board in Dark Mode](docs/images/board-dark.png) | ![The library with four board thumbnails](docs/images/library.png) |
| **Mind maps** | **Shape library** |
| ![A mind map with three coloured branches](docs/images/mindmap.png) | ![The shape library sheet](docs/images/shapes.png) |
| **Inks** | **Templates** |
| ![Six wide strokes in different inks with the PencilKit tool picker](docs/images/ink.png) | ![A retrospective template with three columns of sticky notes](docs/images/retro.png) |
| **Knowledge maps**: type facts, get a map, in five themes | **Sequence diagrams**: who takes part, then what happens, with Mermaid beside it |
| ![The Knowledge Map sheet turning typed lines into a map of three linked circles](docs/images/knowledge-map.png) | ![The Sequence Diagram sheet with a live preview and its Mermaid text](docs/images/sequence-diagram.png) |
| **Graphs of functions** | **Geometry tools**: a compass drawing a circle of 90 points |
| ![A graph of y = x^2 on a board](docs/images/graph.png) | ![The compass tool on a board, showing its radius](docs/images/compass.png) |
| **Pictures with a scale**: a scale bar of 0.5 km on a picture | **Make Room**: drag a line, and everything below it moves down |
| ![A picture on a board with a scale bar reading 0.5 km](docs/images/picture-scale.png) | ![An orange line across a board, with one sticky note held above it and one pushed below](docs/images/make-room.png) |
| **A list or spreadsheet cells become sticky notes** | **Boards that start from a meeting, a lesson or a trip** |
| ![Three sticky notes, one for each pasted row](docs/images/rows-to-notes.png) | ![A meeting notes board with Keep and Clear Examples buttons](docs/images/new-board-examples.png) |
| **Join by address**: the sheet says what is wrong with an address | **Readable copies** of every board, in a folder you choose |
| ![The Join a Nearby Board sheet with an address that lacks its port, and the message about it](docs/images/join-address.png) | ![Where Your Boards Are, with Backup, Readable Copies and Sync](docs/images/readable-copies.png) |
| **Storage**: what each board takes, before you make it smaller | **Your own keyboard shortcuts**: search for a command, then give it a key |
| ![The Storage sheet with the size of the iPad's boards and the one board, split into drawing and text and earlier versions](docs/images/storage.png) | ![The Keyboard Shortcuts sheet searched for undo, showing Undo with Command Z](docs/images/keys.png) |
| **A board as one web page**: its size is shown before it is saved | |
| ![The Web Page sheet showing the size of the page, 11 kB, with Save](docs/images/web-page.png) | |

## Run it on your iPad

You need a Mac with Xcode 26.

1. In Xcode, add your Apple ID under **Settings → Accounts**.
2. `brew install xcodegen`, then `make app`, then open `App/AnyColour.xcodeproj`.
3. Under **Signing & Capabilities**, choose your team. `make app` regenerates the project, so choose it again if you rerun it.
4. Plug in the iPad, turn on **Developer Mode**, select it and press Run. This installs the fast build. Once it is there, open it from the Home Screen: started from Xcode, it is slowed down by the debugger.

A free Apple ID works; the app then stops opening after 7 days until you run it again.

**Supported iPads:** iPadOS 26 on A16 performance or better: iPad (A16), iPad mini (A17 Pro) and M-series iPads. iPadOS 26 also installs on A12 to A15 iPads, which are not supported: the app opens there, and says so.

To try it on a Mac without an iPad: `make run`.

`scripts/release.sh 0.1` builds an unsigned `.ipa` for AltStore or SideStore, and a Mac app that is not notarized, into `.build/release`.

## Develop

```bash
make setup     # tools (Homebrew), OpenGrep, habit-hooks, git hooks
make check     # lint, rules, tests and the coverage floor
make e2e-ipad  # XCUITests in an iPad simulator
make bench     # time scrolling, zooming, dragging, drawing, undo, saving and opening on large boards
make bench-check  # fail if a step has become slow on large boards
make quiet     # how busy the app is when left alone, and for each stroke
make ipad      # compile the iPad code without a simulator
make fuzz      # look for files, messages and edits that break something
make mutate FILE=… # break a file in small ways and list the breaks no test notices
```

| Path | What is there |
|---|---|
| `Sources/AnyColourCore` | Board model, editing, file format, collaboration merge. No UI |
| `Sources/AnyColourCanvas` | Drawing, PencilKit bridge, export, handwriting |
| `Sources/AnyColourUI` | SwiftUI app with UIKit and AppKit canvases |
| `Sources/AnyColour`, `App/` | Entry point, iPad project and UI tests |

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) and [AGENTS.md](AGENTS.md) first.

## Not there yet

Real-device testing, [heat and battery](docs/BATTERY.md) on an iPad, sync tried with real cloud folders, measured performance on iPad, and a few Freeform features. [docs/PARITY.md](docs/PARITY.md) tracks each one honestly.

## Licence

[Apache-2.0](LICENSE). The name is a nod to a certain 1973 album. The project is not affiliated with or endorsed by Pink Floyd or Apple.
