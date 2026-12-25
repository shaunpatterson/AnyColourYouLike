import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

public extension AppModel {
    // MARK: Picture adjustments

    /// Gives a picture an adjusted copy of its pixels, as one undo step. The original stays in the board.
    func apply(_ effect: PictureEffect, to id: UUID) async {
        guard let editor, let picture = editablePicture(id) else { return }
        do {
            let store = await library.store(for: editor.board.id)
            if effect == .rotate, images.pdf(picture.asset) != nil {
                turnPage(id)
                return
            }
            let source =
                if let page = try pageImage(of: picture) { page } else { try await store.asset(picture.asset) }
            let data = try await ImageEffects.apply(effect, to: source)
            guard let image = Exporter.decode(data) else { throw ImageEffects.Failure.cannotRender }
            let asset = try await store.addAsset(data)
            // The board may have closed, or the picture changed, while this ran.
            guard self.editor === editor, let now = editablePicture(id), now.asset == picture.asset,
                now.page == picture.page
            else { return }
            images[asset] = image
            editor.update(id) { content in
                guard case .picture(var next) = content else { return }
                (next.asset, next.page) = (asset, nil)
                if effect == .rotate { next.turnClockwise() }
                content = .picture(next)
            }
        } catch ImageEffects.Failure.noSubject {
            error = "No subject was found to separate from the background."
        } catch {
            self.error = "Could not adjust that picture."
        }
    }

    private func editablePicture(_ id: UUID) -> Picture? {
        guard let editor, let item = editor.item(id), editor.board.isEditable(item),
            case .picture(let picture) = item.content
        else { return nil }
        return picture
    }

    // MARK: Camera

    /// Places photographs, or the pages of a scan, in a row in the middle of the view, as one undo step.
    func insertPictures(_ pages: [Data]) async {
        guard let editor, !pages.isEmpty else { return }
        var pictures: [Picture] = []
        do {
            let store = await library.store(for: editor.board.id)
            for page in pages {
                guard let image = Exporter.decode(page) else {
                    error = "That picture could not be read."
                    return
                }
                let asset = try await store.addAsset(page)
                images[asset] = image
                let width = min(480, Double(image.width))
                let height = width * Double(image.height) / Double(image.width)
                pictures.append(Picture(frame: centred(width: width, height: height), asset: asset))
            }
        } catch {
            self.error = "Could not save the picture."
            return
        }
        guard self.editor === editor else { return }
        let gap = 24.0
        let total = pictures.reduce(-gap) { $0 + $1.frame.width + gap }
        var x = (visibleRect?.center.x ?? 0) - total / 2
        controller?.tool = .select
        editor.beginTransaction()
        let ids = pictures.map { picture in
            var placed = picture
            placed.frame.x = x
            x += placed.frame.width + gap
            return editor.insert(.picture(placed))
        }
        editor.endTransaction()
        editor.selection = Set(ids)
    }
}

private extension Picture {
    /// Follows the pixels through a clockwise quarter turn about the middle of the frame.
    mutating func turnClockwise() {
        let centre = frame.center
        frame = Rect(
            x: centre.x - frame.height / 2, y: centre.y - frame.width / 2, width: frame.height, height: frame.width)
        crop = Rect(x: 1 - crop.y - crop.height, y: crop.x, width: crop.height, height: crop.width)
        scale?.turnQuarter()
        // Turning a mirrored image is mirroring the turned image the other way.
        (flipHorizontal, flipVertical) = (flipVertical, flipHorizontal)
    }
}
