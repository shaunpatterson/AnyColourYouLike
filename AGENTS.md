# Any Colour You Like: working rules

## Invariants

- **The stored `Stroke` is the source of truth.** Never rebuild one from a `PKStroke` that was made from a `Stroke`. PencilKit quantizes points, and stroke height drifts further on every trip. Move by editing `transform`; erase by editing `mask`.
- **JSON is the only stored form of ink.** Never persist a `PKDrawing` blob.
- **A failed or killed save leaves the previous board readable.** Chunks first, then the manifest, each written atomically.
- **Board files are untrusted input.** Validate every name or path read from one.
- **`AnyColourCore` has no UI or PencilKit imports.**
- **No user content in logs, fixtures or bug reports.**

OpenGrep enforces the first, second, atomic writes and the core imports (`.opengrep/rules/`).

## Where a test goes

| Tier | Location | May use | Runs |
|---|---|---|---|
| Unit | `Tests/AnyColourCoreTests` | Core and a temporary directory | every push, CI |
| Integration | `Tests/AnyColourCanvasTests` | real PencilKit rendering and real files | every push, CI |
| End to end | `App/UITests` (not yet written) | the app in an iPad simulator | CI |

- Test behaviour a user could notice. No tests of wiring, defaults or source text.
- A bug fix starts with a test that fails without it.
- No sleeps. Wait for the event.
- Pixel comparisons allow 4 levels per channel: PencilKit rounding, not lost data.

## Before committing

`make check`. Do not silence a rule without a comment saying why at that spot.
A new convention that a linter cannot express gets an OpenGrep rule with a fixture.
A habit-hooks finding is fixed, or added to `.habit-hooks/snooze.json` with a reason.

## Writing style

Comments say why. Keep one convention: copy the neighbouring code.
