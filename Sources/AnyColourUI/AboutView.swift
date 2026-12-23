import AnyColourCanvas
import SwiftUI

#if canImport(AppKit)
    import AppKit
#endif

/// Who made the app, where its source is and which version this is.
public struct AboutView: View {
    /// The About window's identifier on Mac.
    public static let window = "about"
    static let author = "Shaun Patterson"
    static let profile = "https://github.com/shaunpatterson"
    static let source = "https://github.com/shaunpatterson/AnyColourYouLike"

    @ScaledMetric private var iconSize = 112.0

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if let icon = AppIcon.image {
                    Image(decorative: icon, scale: 1).resizable().frame(width: iconSize, height: iconSize)
                }
                VStack(spacing: 4) {
                    Text("Any Colour You Like").font(.title.bold())
                    if let version = Self.version(in: Bundle.main.infoDictionary ?? [:]) {
                        Text(version).foregroundStyle(.secondary)
                    }
                }
                Text("An open-source infinite whiteboard. Your boards are files on your device.")
                VStack(spacing: 4) {
                    Text("Made by \(Self.author)").font(.headline)
                    link("github.com/shaunpatterson", Self.profile).accessibilityIdentifier("aboutAuthor")
                }
                VStack(spacing: 4) {
                    link("Source Code", Self.source)
                    link("Apache License 2.0", Self.source + "/blob/main/LICENSE")
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(32)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    @ViewBuilder private func link(_ title: String, _ address: String) -> some View {
        if let url = URL(string: address) { Link(title, destination: url) }
    }

    /// "Version 0.1 (1)", or nothing when run without an app bundle.
    nonisolated static func version(in info: [String: Any]) -> String? {
        guard let version = info["CFBundleShortVersionString"] as? String else { return nil }
        guard let build = info["CFBundleVersion"] as? String else { return "Version \(version)" }
        return "Version \(version) (\(build))"
    }
}

/// The About page as a sheet, with a way out.
struct AboutSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AboutView()
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .frame(minWidth: 360, minHeight: 420)
    }
}

public enum AppIcon {
    /// Read from the file: a picture outside an asset catalog is not found by name on iPad.
    static let image: CGImage? = Bundle.module.url(forResource: "AboutIcon", withExtension: "png")
        .flatMap { try? Data(contentsOf: $0) }
        .flatMap(Exporter.decode)

    #if canImport(AppKit)
        /// Shows the icon in the Dock when there is no app bundle to take it from.
        @MainActor public static func showInDock() {
            NSApplication.shared.applicationIconImage = image.map { NSImage(cgImage: $0, size: .zero) }
        }
    #endif
}
