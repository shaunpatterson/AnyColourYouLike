import AnyColourCore
import Foundation

/// The part of the board a second screen shows.
struct AudienceArea: Equatable {
    let rect: Rect
    /// Whether what is around it stays dark, as the next page may be one with the answers.
    var isCut = false
}

/// What the second screen shows, and what the person presenting may do about it.
extension AppModel {
    /// Whether the second screen shows something of ours. A held picture stays after its board is closed.
    var showsAudience: Bool { audience.isOn && (controller != nil || audience.mode == .held) }

    /// Whether there is a second screen to choose for, and something to show on it.
    var canDirectAudience: Bool { audience.isConnected && showsAudience }

    /// The part of the open board an audience sees: the scene being presented, or else the page chosen, or else what
    /// is on the presenter's screen.
    var audienceArea: AudienceArea? {
        guard let editor else { return nil }
        if let presenting, editor.board.scenes.indices.contains(presenting) {
            return AudienceArea(rect: editor.board.scenes[presenting].rect)
        }
        guard case .wholePage(let page) = audience.sight else { return lookedAt }
        if let page {
            // Without its frame the page is still the same place on the board.
            return AudienceArea(rect: editor.item(page.frame)?.bounds ?? page.place, isCut: true)
        }
        return contentBounds.map { AudienceArea(rect: $0.steadied) } ?? lookedAt
    }

    private var lookedAt: AudienceArea? {
        guard viewSize.width > 0, viewSize.height > 0 else { return nil }
        return visibleRect.map { AudienceArea(rect: $0) }
    }

    /// Chooses what the second screen shows from now on.
    func showAudience(_ mode: AudienceMode) {
        switch mode {
        case .following: audience.follow()
        case .held: if let openID { audience.hold(openID, isLocked: openInfo?.locked == true) }
        case .wholePage:
            audience.show(pageInView.map { AudiencePage(frame: $0.id, place: $0.bounds) })
        }
    }

    /// The page under the middle of the presenter's view: a sheet of paper, or else the smallest frame there.
    private var pageInView: Item? {
        guard let controller, let middle = visibleRect?.center else { return nil }
        let frames = controller.frames.filter { $0.bounds.contains(middle) }
        let papers = frames.filter { Page($0)?.paper != nil }
        return (papers.isEmpty ? frames : papers).min {
            $0.bounds.width * $0.bounds.height < $1.bounds.width * $1.bounds.height
        }
    }

    /// The page the presenter has gone to while the audience still sees another.
    var nextAudiencePage: Item? {
        guard presenting == nil, case .wholePage(let page) = audience.sight, let next = pageInView else { return nil }
        return next.id == page?.frame ? nil : next
    }

    /// The name of the page the audience sees.
    var audiencePageName: String? {
        guard presenting == nil, case .wholePage(let page?) = audience.sight else { return nil }
        return editor?.item(page.frame).map(FrameTitle.text)
    }

    /// Takes a held picture off the screen once its board has been deleted, or locked since, here or elsewhere.
    func checkHeldPicture() async {
        guard case .held(let held) = audience.sight, let board = held.board else { return }
        let info = await library.info(board)
        if let info, info.deleted == nil, info.locked != true || held.wasLocked { return }
        audience.blank(board)
    }
}

private extension Rect {
    /// Grown to the lines of a coarse grid, so that the picture does not shrink a little with each stroke at the edge
    /// of the board, and the first word on it does not fill the screen.
    var steadied: Rect {
        let margin = 40.0
        let room = insetBy(-margin)
        let step = max(512, exp2(log2(max(room.width, room.height) / 8).rounded(.up)))
        return Rect(
            Point(x: (room.minX / step).rounded(.down) * step, y: (room.minY / step).rounded(.down) * step),
            Point(x: (room.maxX / step).rounded(.up) * step, y: (room.maxY / step).rounded(.up) * step))
    }
}
