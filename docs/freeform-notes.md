# Freeform: observations for reference

Metadata only: linked libraries and `Info.plist` of the Mac app (Freeform 4.4, build 630.101.1, macOS 26.4.1), read with `otool -L` and `plutil`. **No disassembly or decompilation.** Do not add anything derived from decompiled code to this repository.

## Observed

- Links PencilKit, Metal, MetalKit, CloudKit, PDFKit, RealityKit and USD libraries, and a private Apple framework named `Coherence`.
- Exports two document types, `com.apple.freeform.board` (`.board`) and `com.apple.freeform.folder` (`.folder`). Both are declared as opaque data.
- Ships a sharing extension and a USD renderer extension.

## Inferences, not facts

- `Coherence` may be its shared-editing data layer. Linking it does not show that.
- Linking PencilKit does not show that the canvas renders ink with it.

## Still to observe on an iPad (black box, by hand)

- Zoom a board with many strokes: does ink blur and then sharpen, and after how long?
- Draw ink, then a shape, then ink: can each sit at its own depth?
- Pixel eraser, then move the stroke: does the erased part stay erased?
- Kill the app mid-stroke and reopen: what survives?
- What do PDF export and copy-to-another-app keep?
