# Any Colour You Like

An open-source infinite-canvas board for iPad and Apple Pencil, licensed under [Apache-2.0](LICENSE).

**Status: early.** Boards, ink, shapes, sticky notes, text, connectors, tables, images, scenes, a board library and PDF/PNG export work and are tested on macOS. The iPad app builds, and its UI tests pass in an iPad (A16) simulator; it has not been tried on a physical iPad or with an Apple Pencil. There is no sync or collaboration. [docs/PARITY.md](docs/PARITY.md) lists every Freeform feature and its state.

## Supported devices

iPadOS 26 on an **iPad (A16) performance or better**: iPad (A16), iPad mini (A17 Pro) and M-series iPads.
iPadOS 26 also installs on A12 to A15 iPads. Those are not supported.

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
