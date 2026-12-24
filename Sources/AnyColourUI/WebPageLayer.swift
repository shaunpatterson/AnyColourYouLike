import AnyColourCore
import SwiftUI
import WebKit

/// The web page showing on its card, kept in place as the board moves, with its controls above it.
struct WebPageLayer: View {
    let model: AppModel
    let controller: CanvasController

    var body: some View {
        if let visit = model.web.visit, let item = controller.editor.item(visit.item) {
            GeometryReader { canvas in
                let place = WebPlacement(
                    of: item, viewport: controller.viewport, bar: WebPageBar.size, width: canvas.size.width,
                    height: canvas.size.height)
                if let page = place.page, visit.problem == nil {
                    WebPageView(
                        visit: visit, origin: Point(x: page.x, y: page.y), magnification: place.magnification
                    ) { controller.isForPage($0, on: visit.item, presenting: model.presenting != nil) }
                    .frame(width: page.width, height: page.height)
                    .position(x: page.midX, y: page.midY)
                    FrontOfPage(model: model).allowsHitTesting(false).accessibilityHidden(true)
                }
                if let bar = place.bar {
                    WebPageBar(visit: visit) { model.closeWebPage() }
                        .frame(width: bar.width, height: bar.height)
                        .position(x: bar.midX, y: bar.midY)
                }
            }
            .clipped()
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
    }
}

/// Where the page is from, and reload, open in browser and close.
struct WebPageBar: View {
    let visit: WebVisit
    let close: () -> Void

    private static let margin = 8.0
    private static let wordWidth = 96.0

    static let size = WebPlacement.Bar(
        minimumWidth: 3 * HitTarget.side + wordWidth + 2 * margin, height: HitTarget.side + 4)

    var body: some View {
        HStack(spacing: 0) {
            Text(visit.problem ?? visit.host)
                .font(.caption)
                .lineLimit(2)
                .accessibilityIdentifier("webHost")
            Spacer(minLength: Self.margin)
            if visit.isLoading { ProgressView().controlSize(.small).padding(.horizontal, Self.margin) }
            Button("Reload Page", systemImage: "arrow.clockwise") { visit.reload() }
                .accessibilityIdentifier("webReload")
            Button("Open in Browser", systemImage: "safari") { visit.openPage() }
                .accessibilityIdentifier("webBrowser")
            Button("Close Web Page", systemImage: "xmark", action: close)
                .accessibilityIdentifier("webClose")
        }
        .buttonStyle(IconButtonStyle())
        .padding(.horizontal, Self.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Web page from \(visit.host)")
    }
}

/// Asks for a link card's page.
struct ShowWebPageButton: View {
    let show: () -> Void

    var body: some View { Button("Show Web Page on Board", systemImage: "globe", action: show) }
}

/// The menu bar's copy of the controls.
struct WebPageItems: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        let selected = model.selectedLink
        MenuCommand("Show Web Page on Board") { if let selected { model.showWebPage(on: selected) } }
            .disabled(selected == nil)
        MenuSection {
            MenuCommand("Reload Page") { model.web.visit?.reload() }
            MenuCommand("Open in Browser") { model.web.visit?.openPage() }
            MenuCommand("Close Web Page") { model.closeWebPage() }
        }
        .disabled(model.web.visit == nil)
    }
}
