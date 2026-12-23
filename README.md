# Any Colour You Like

An open-source infinite-canvas board for iPad and Apple Pencil, licensed under [Apache-2.0](LICENSE).

**Status: M0.** There is a board file format and a PencilKit bridge, but no app yet. See the [plan](docs/PLAN.md) and the [research](market_research/README.md) behind it.

## Supported devices

iPadOS 26 on an **iPad (A16) performance or better**: iPad (A16), iPad mini (A17 Pro) and M-series iPads.
iPadOS 26 also installs on A12 to A15 iPads. Those are not supported.

## Develop

```bash
make setup   # tools (Homebrew), OpenGrep, habit-hooks, git hooks
make check   # everything CI's lint and test jobs run
```

Tests and formatting work with the Command Line Tools alone. SwiftLint needs Xcode installed, and the iOS build needs its licence accepted.

| Layout | |
|---|---|
| `Sources/AnyColourCore` | Board model and `.anycolour` package format. No UI imports |
| `Sources/AnyColourCanvas` | PencilKit capture and rendering |
| `Sources/anycolour-bench` | `make bench`: redraw and save cost on large boards |

Rules for contributors and coding agents are in [AGENTS.md](AGENTS.md).
