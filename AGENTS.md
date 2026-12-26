# Any Colour You Like: working rules

## Invariants

- **The stored `Stroke` is the source of truth.** Never rebuild one from a `PKStroke` that was made from a `Stroke`. PencilKit quantizes points, and stroke height drifts further on every trip. Move by editing `transform`; erase by editing `mask`.
- **JSON is the only stored form of ink.** Never persist a `PKDrawing` blob.
- **A failed or killed save leaves the previous board readable.** Chunks first, then the manifest, each written atomically.
- **Board files are untrusted input.** Validate every name or path read from one.
- **`AnyColourCore` has no UI or PencilKit imports.**
- **Platform views only forward input.** Behaviour belongs in `CanvasController` or `Editor`, where tests reach it.
- **No user content in logs, fixtures or bug reports.**

OpenGrep enforces the first, second, atomic writes and the core imports (`.opengrep/rules/`).

## Where a test goes

| Tier | Location | May use | Runs |
|---|---|---|---|
| Unit | `Tests/AnyColourCoreTests` | Core and a temporary directory | every push, CI |
| Integration | `Tests/AnyColourCanvasTests` | real PencilKit rendering and real files | every push, CI |
| End to end, Mac | `Tests/AnyColourAppTests` | the real views in a window, real mouse events | every push, CI |
| End to end, iPad | `App/UITests` | the app in an iPad simulator | CI, `make e2e-ipad` |

- Test behaviour a user could notice. No tests of wiring, defaults or source text.
- A bug fix starts with a test that fails without it.
- No sleeps. Wait for the event.
- The 85% line floor covers Core, Canvas, `AppModel`, the Mac canvas view and its painter. SwiftUI views are covered end to end.
- Pixel comparisons allow 4 levels per channel: PencilKit rounding, not lost data.

## A feature is done when

- It is in the README feature list, in the words of someone who has not seen the code.
- It has a picture in `docs/images` that shows it working, and the README shows that picture. The picture is one that
  the feature's iPad UI test keeps with `keep("name")`, put there by `scripts/screenshots.sh`, never a mock-up.
- `docs/PARITY.md` has its row, and the test count there is right.

What no simulator can show, such as a second screen, has no picture, and its row in `docs/PARITY.md` says so.
`scripts/readme-images.sh`, part of `make lint`, fails on a picture the README shows that is missing, and on one in
`docs/images` that the README does not show. That the feature has a line in the README is for the reviewer to see.
A feature without these is not finished, however well it is tested, and is not merged.

## Before committing

`make check`. Do not silence a rule without a comment saying why at that spot.
A new convention that a linter cannot express gets an OpenGrep rule with a fixture.
A habit-hooks finding is fixed, or added to `.habit-hooks/snooze.json` with a reason.

## Writing style

Comments say why. Keep one convention: copy the neighbouring code.
