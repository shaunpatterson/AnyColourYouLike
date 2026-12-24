import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import Observation

/// What a new board starts with, while that is being chosen.
@MainActor
@Observable
final class BoardStart {
    static let alwaysBlankKey = "alwaysStartsBlank"
    private static let pictureWidth = 480

    /// Whether the sheet is open.
    var isChoosing = false
    /// Where the board just made was put in view, to tell whether the person has moved it since.
    @ObservationIgnored var framed: Viewport?
    @ObservationIgnored private var pictures: [String: CGImage] = [:]
    /// Whether `pictures` are for Dark Mode.
    @ObservationIgnored private var areDark = false

    /// What a board looks like that starts with a template; `nil` is a blank one. Kept in memory only.
    func picture(of template: BoardTemplate?, inDarkMode dark: Bool) async -> CGImage? {
        if dark != areDark { (pictures, areDark) = ([:], dark) }
        let name = template?.id ?? "blank"
        if let known = pictures[name] { return known }
        let blank = Board(title: "")
        let picture = await BoardRenderer.picture(
            of: template?.fill(blank).board ?? blank, width: Self.pictureWidth, inDarkMode: dark)
        if dark == areDark { pictures[name] = picture }
        return picture
    }

    /// "Meeting, December 24", with the day as people write it where they are.
    static func title(of template: BoardTemplate, on day: Date, in locale: Locale) -> String {
        "\(template.name), \(day.formatted(.dateTime.day().month(.wide).locale(locale)))"
    }
}
