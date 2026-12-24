import Foundation
import Testing

@testable import AnyColourCore

enum SequenceFixture {
    /// Has one of everything that can be written.
    static let login = """
        sequenceDiagram
            title: Sign In with OAuth
            autonumber
            actor User
            participant App as Photo App
            participant Auth as Sign-In Service
            participant API as Photo Server
            User->>App: Tap “Sign In”
            App->>+Auth: Ask for a code (client ID, redirect address, state)
            Auth-->>User: Show the sign-in page
            User->>Auth: Name and password
            Note over User,Auth: The app never sees the password
            alt Password is right
                Auth-->>-App: Send back with a code
                activate App
                App->>+Auth: Trade the code for a token
                Auth->>Auth: Check the code and the secret
                Auth-->>-App: Access token and refresh token
                loop Until every photo is there
                    App->>API: Get the next page, with the token
                    API-->>App: 50 photos
                end
                deactivate App
            else Password is wrong
                Auth-->>User: Try again
            end
            opt Token has run out
                App-)Auth: Ask for a new one
            end
            Note right of API: Tokens last one hour
            App-->User: Show the photos

        """

    static let everyone: SequenceDiagram = {
        var diagram = SequenceDiagram(title: "Order to Doorstep")
        diagram.addParticipants(
            """
            Customer, Web Shop, Basket, Checkout, Payments, Bank, Fraud Check, Stock, Warehouse, Label Printer, Courier,
            Mail
            """)
        let ids = diagram.participants.map(\.id)
        let said = [
            (0, 1, "Open the page of a lamp", false), (1, 7, "How many are left?", false), (7, 1, "Three", true),
            (0, 2, "Add to basket", false), (2, 3, "Check out", false), (3, 4, "Charge 89 euros", false),
            (4, 6, "Is this card all right?", false), (6, 4, "Yes", true), (4, 5, "Take the money", false),
            (5, 4, "Done", true), (4, 3, "Paid", true), (3, 7, "Take one out of stock", false),
            (7, 8, "Pick lamp 4711 from shelf B, row 12, and pack it with care", false), (8, 9, "Print", false),
            (9, 8, "Label", true), (8, 10, "Collect one parcel", false), (10, 11, "Tell the customer when", false),
            (11, 0, "Your lamp comes on Tuesday", true),
        ]
        for (from, to, words, isReply) in said {
            diagram.steps.append(.init(.message(.init(from: ids[from], to: ids[to], words: words, isDashed: isReply))))
        }
        return diagram
    }()

    /// A board with one diagram on it, and its frame.
    static func editor(_ text: String) throws -> (Editor, UUID) { try editor(text, at: Point(x: 300, y: 200)) }

    static func editor(_ text: String, at corner: Point) throws -> (Editor, UUID) {
        let editor = Editor(board: Board(title: "t"))
        let diagram = try #require(SequenceDiagram(text))
        let frame = try #require(editor.insert(diagram, .spectrum, at: corner))
        return (editor, frame)
    }
}
