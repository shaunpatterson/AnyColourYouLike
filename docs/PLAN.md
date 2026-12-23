# Any Colour You Like: plan

Open-source infinite-canvas board for iPad and Apple Pencil. Evidence and rationale: [`market_research/`](../market_research/README.md), especially [05](../market_research/05-recommended-features.md).

## Positioning

An infinite-canvas board that does not lose your work, keeps boards in an open file format you can take elsewhere, stays fast on large boards, and has no paywalled core.

## Decisions

| | Choice |
|---|---|
| Stack | Native Swift, iPad first |
| OS floor | iPadOS 26 |
| Device floor | iPad (A16) performance or better, on iPadOS 26. In practice: iPad (A16), iPad mini (A17 Pro), and every M-series iPad. Excludes A12 to A15 iPads (iPad mini 5 and 6, iPad 8th to 10th gen, Air 3 and 4, A12X and A12Z Pros), which iPadOS 26 otherwise admits. State this in the README. The chip lists come from memory and need checking against Apple's spec pages |
| Floor enforcement | iPadOS 26 installs on the excluded iPads, and the App Store blocks installs only through `UIRequiredDeviceCapabilities` keys. I could not confirm from Apple's pages whether a performance-tier key exists that excludes A12 to A15. Until one is found in Xcode's documentation, the floor is a **documented support policy plus a runtime check** (read the device model at launch and show a clear unsupported message). The README must say this |
| Ink | PencilKit for live capture and rendering; JSON stroke data is the only thing persisted |
| Licence | Apache-2.0 |
| v0.1 | Single-user, local-first. Sync and sharing in v1.0 |
| Name | Any Colour You Like (short display name "Any Colour"; Swift module prefix `AnyColour`; repo slug `any-colour-you-like`) |

Pencil Pro features (squeeze, barrel roll) are optional, since older iPads lack them.

## Ink design

- **Capture:** one `PKCanvasView` over the board captures strokes while the Pencil is down.
- **Commit:** on stroke end or a short idle, read each `PKStroke.path` (points, force, azimuth, altitude, time offset, size, ink type) into an **ink item** in the app's own model, then clear the capture view.
- **Store:** JSON only, never a PencilKit blob.
- **Render:** rebuild one `PKDrawing` from each run of ink items that are adjacent in z-order and call `PKDrawing.image(from:scale:)` for the viewport. PencilKit draws every ink, so looks match.
- **Z-order:** a shape, sticky or image splits the ink into separate runs, so ink still interleaves with them.
- **Fallback:** a custom Metal renderer, only if bitmap memory or re-render cost fails the large-board test.

## Architecture

```
AnyColourApp (SwiftUI + UIKit canvas host)
  -> AnyColourCanvas (viewport, tiling, PencilKit bridge, bitmap cache)
     -> AnyColourCore (board model, file format, autosave, snapshots, export)
        -> .anycolour document package on disk
```

- **AnyColourCore** is pure Swift with no UIKit, so it builds and tests on macOS.
- **File format:** a document-package directory: `manifest.json`, chunked objects and strokes, `assets/`, `snapshots/`. Atomic autosave and cheap snapshots answer the data-loss complaints.
- **Sync in v0.1:** document-based app in iCloud Drive; conflicts surface through `NSFileVersion`. Conflict-safe sync (CRDT) is v1.0.
- Start from JSON Canvas (MIT) as a reference; ink, shapes and stickies need extensions.

## M0 results so far (Mac only, not yet the A16)

| Finding | Consequence |
|---|---|
| Each `PKDrawing.image` call costs about 7 ms regardless of content. One bitmap per item took up to 7.8 s for 1,000 items | **Per-item bitmaps are out.** Draw each z-contiguous run of ink as one merged drawing over the viewport |
| One merged draw: 13 to 95 ms at zoom 0.5 and closer (up to 50,000 strokes); up to 1.2 s fully zoomed out | Redraw off the main thread and show the scaled previous bitmap until it is ready. Far zoom may need a cached overview |
| Bitmap memory stays at 15 MB for a merged viewport; whole process 300 to 700 MB in the benchmark, which holds every drawing in memory | Measure on the device; drawings may need to be built per visible region |
| 50,000 one-stroke items: 21 s first save, 8.5 s load. 16 per item: 2.6 s and 1.2 s | **Commit ink in groups** (about 16 or more strokes), not one item per stroke |
| About 1.3 KB of JSON per 20-point stroke | Acceptable for v0.1; a compact chunk encoding stays possible behind the format version |
| Re-reading a rebuilt `PKStroke` changes values, and height drifts without limit | The stored stroke is never re-derived; enforced by an OpenGrep rule |
| Reload draws within 3 of 255 colour levels for all eight inks, including an erase mask | Fidelity go |
| Ink between shapes and under a sticky note keeps its order through save and reload | Spike 4 go at the model level; on-screen compositing not built yet |

**Go/no-go:** go on the JSON stroke model and PencilKit rendering, with the render unit changed as above. Spikes 2, 3 (capture jump, latency) need the app on a device. Spike 5 (handwriting search) needs real handwriting.

## M0 spikes

Run first; they decide whether the document model stands. Memory thresholds are set from the first run on the weakest device chosen.

| # | Measure | Pass |
|---|---|---|
| 1 | Bitmap cache: memory and re-render time per zoom change at 10k then 50k strokes | Budget set from the first run; no memory kills on the weakest device |
| 2 | Capture-to-commit: visible jump when a stroke moves from the capture view to its cached bitmap | None at 2x zoom |
| 3 | Latency: Pencil down to ink on screen over a populated board | At or below native PencilKit |
| 4 | Z-order: ink between two shapes and under a sticky note, surviving save and reload | Correct |
| 5 | Vision handwriting search on committed ink items | Acceptable accuracy, or deferred past v1.0 |

## Milestones

| | Scope | Done when |
|---|---|---|
| **M0** | Scaffold, Apache-2.0, CI (macOS runner), SwiftPM core, spikes 1-5 with a go/no-go note | Spike thresholds met or plan revised |
| **M1** | Core model and format, autosave, snapshots, PNG/SVG/PDF export | Round-trip and crash-recovery tests pass on macOS |
| **M2** | Canvas: pan and zoom, PencilKit ink, undo, lasso, shapes, text, sticky notes | A real board is usable with a Pencil |
| **M3** | Connectors, images and files, layout (align, group, lock), scenes | Parity baseline (05 section 1) minus tables and handwriting search |
| **M4** | Folders, search, board library, version history UI, dark mode | **v0.1** |
| **v1.0** | Sync and sharing (CRDT), tables, handwriting search, nested boards, PDF annotation | Per 05 section 4 |

## Testing

- **Core:** unit and property tests for the format, including killing writes mid-save and checking the board still opens.
- **Performance:** XCTest metrics on a large-board fixture, with budgets from spike 1.
- **UI:** a few XCUITests (create, draw, reopen, export). Pencil input needs manual device checks.

## Risks

- PencilKit bitmap memory at high zoom, on low-RAM iPads.
- Pencil latency and heat cannot be judged without a device.
- Effort estimates in 05 are untested; the spikes test them.
- Xcode is required for the app and simulator. It is installed on the development Mac; its licence is not yet accepted.

## Open items

1. Project name is chosen (Any Colour You Like). Still to check: trademark, App Store and domain availability, and a short display name that fits under the home-screen icon.

Test device and floor: iPad (A16), so spike 1 on it is the floor's real test. Its RAM and Pencil features should be confirmed from Apple's spec page before setting the cache budget.
