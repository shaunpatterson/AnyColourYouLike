import AnyColourCore
import Foundation

extension AppModel {
    private var textStylesURL: URL { root.appending(path: "textStyles.json") }

    /// Reads the saved styles from the library. A file that cannot be read counts as none.
    static func textStyles(in root: URL) -> TextStyleBook {
        guard let data = try? Data(contentsOf: root.appending(path: "textStyles.json")),
            let book = try? JSONDecoder().decode(TextStyleBook.self, from: data)
        else { return TextStyleBook() }
        return book
    }

    func saveTextStyle(_ style: TextStyle, as name: String) { changeTextStyles { $0.save(style, as: name) } }

    func deleteTextStyle(_ id: UUID) { changeTextStyles { $0.remove(id) } }

    private func changeTextStyles(_ body: (inout TextStyleBook) -> Void) {
        var next = textStyles
        body(&next)
        do {
            try JSONEncoder().encode(next).write(to: textStylesURL, options: .atomic)
            textStyles = next
        } catch {
            self.error = "Could not save your text styles."
        }
    }
}
