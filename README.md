# Any Colour You Like

An open-source infinite-canvas board for iPad and Apple Pencil, licensed under [Apache-2.0](LICENSE).

**Status: early.** Tested on macOS and in an iPad (A16) simulator; not yet on a physical iPad or with an Apple Pencil.

- **Draw:** PencilKit inks, draw-and-hold shapes, scratch to erase, handwriting to text, solve sums.
- **Build:** 337 shapes, sticky notes, text, connectors, tables, stickers, 14 templates, mind maps.
- **Media:** photos, PDFs, scans, picture adjustments and background removal, any file as a card.
- **Organise:** folders, tags, favorites, search, layers, board links, Face ID lock, version history.
- **Work together:** live sharing with nearby devices, scenes and presenting, timer, voting, comments, laser pointer.
- **Move data:** PNG, PDF, SVG and JSON Canvas export; JSON Canvas and Excalidraw import; paste, drag and drop, Shortcuts, `anycolour://` links.
- **On-device assistant:** brainstorm, mind map, summary, task table and rewrite, where Apple Intelligence is available.

There is no cloud sync. [docs/PARITY.md](docs/PARITY.md) lists every Freeform feature and its state, and [docs/TESTING.md](docs/TESTING.md) what to try on a real iPad.

## Supported devices

iPadOS 26 on an **iPad (A16) performance or better**: iPad (A16), iPad mini (A17 Pro) and M-series iPads.
iPadOS 26 also installs on A12 to A15 iPads. Those are not supported.

## Run it on your iPad

1. In Xcode, add your Apple ID under Settings → Accounts.
2. `make app`, then open `App/AnyColour.xcodeproj`.
3. Under Signing & Capabilities, choose your team. `make app` regenerates the project, so choose it again after running it.
4. Plug in the iPad, turn on Developer Mode, select it and press Run.

A free Apple ID works; the app then expires after 7 days.

## Develop

```bash
make setup   # tools (Homebrew), OpenGrep, habit-hooks, git hooks
make check   # everything CI's lint and test jobs run
make run     # the Mac build of the app
make e2e-ipad  # XCUITests in an iPad simulator (needs Xcode)
```

Tests and formatting work with the Command Line Tools alone. SwiftLint needs Xcode installed, and the iOS build needs its licence accepted.

| Layout | |
|---|---|
| `Sources/AnyColourCore` | Board model and `.anycolour` package format. No UI imports |
| `Sources/AnyColourCanvas` | Rendering, PencilKit bridge, export |
| `Sources/AnyColourUI` | App model and views: SwiftUI, with UIKit and AppKit canvases |
| `Sources/AnyColour`, `App/` | App entry point, iPad project and UI tests |
| `Sources/anycolour-bench` | `make bench`: redraw and save cost on large boards |

Rules for contributors and coding agents are in [AGENTS.md](AGENTS.md).
