import AnyColourCore
import SwiftUI

/// The line at the foot of the library. Always there.
struct CopyLineButton: View {
    let copies: CopySession

    var body: some View {
        TimelineView(.everyMinute) { _ in
            let line = copies.facts.line(at: copies.time)
            Button {
                copies.isShown = true
            } label: {
                Label {
                    VStack(alignment: .leading) {
                        Text(line.words).font(.footnote)
                        if let detail = line.detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
                    }
                } icon: {
                    Image(systemName: Self.icon(line.tone))
                        .foregroundStyle(line.tone == .trouble ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                        .accessibilityHidden(true)
                }
                .padding(.horizontal)
                .padding(.vertical, HitTarget.spacing)
                .frame(maxWidth: .infinity, minHeight: HitTarget.side, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Shows where your boards are")
            .accessibilityIdentifier("copyLine")
        }
        .background(.bar)
    }

    /// None of them is a tick or a shield: nobody can promise that boards are safe.
    private static func icon(_ tone: CopyLine.Tone) -> String {
        switch tone {
        case .fine: "externaldrive"
        case .waiting: "clock"
        case .onlyHere: CopySession.device == "Mac" ? "desktopcomputer" : "ipad.landscape"
        case .trouble: "exclamationmark.triangle"
        }
    }
}

/// Suggests keeping a copy elsewhere, once there is something to lose.
struct CopySuggestion: View {
    let model: AppModel

    var body: some View {
        Section {
            VStack(alignment: .leading) {
                Text("Your boards are only on this \(CopySession.device). Keep a copy in a folder?")
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("copySuggestion")
                ViewThatFits(in: .horizontal) {
                    HStack { buttons }
                    VStack(alignment: .leading) { buttons }
                }
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder private var buttons: some View {
        Button {
            model.archive.isChoosingCopyFolder = true
        } label: {
            Text("Choose Folder").frame(minHeight: Self.height)
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier("suggestedFolder")
        Button {
            model.copies.notNow()
        } label: {
            Text("Not Now").frame(minHeight: Self.height)
        }
        .buttonStyle(.bordered)
        .accessibilityIdentifier("notNow")
    }

    /// With the button's own edges it is as high as a finger needs.
    private static let height: CGFloat = 32
}

/// The page. On the window, because the library may be hidden behind a board.
struct CopyPresentation: ViewModifier {
    @Bindable var copies: CopySession

    func body(content: Content) -> some View {
        content.sheet(isPresented: $copies.isShown, onDismiss: copies.pageClosed) {
            if let model = copies.model { WhereBoardsView(model: model) }
        }
    }
}
