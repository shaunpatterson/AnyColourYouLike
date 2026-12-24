/// Why a text is not a formula, in words for the person who typed it.
public enum FormulaProblem: Error, Equatable, Sendable {
    case tooLong, tooDeep, unfinished, unclosed, unclosedBars
    case unexpected(Character)
    /// A decimal comma, or one between thousands.
    case comma
    case unknown(String)
    /// `x2`, which could be `2x` or `x²`.
    case numberAfter
    case inverse
    case comparison, severalEquals
    /// Something with `y` in it that equals nothing.
    case noEquals
    case noVariable

    public var message: String {
        switch self {
        case .tooLong: "This is too long for a formula."
        case .tooDeep: "There are too many parentheses inside each other."
        case .unfinished: "Something is missing at the end."
        case .unclosed: "A parenthesis is not closed."
        case .unclosedBars: "A | is not closed."
        case .unexpected(let character): "“\(character)” does not belong here."
        case .comma: "Write decimals with a point, as in 1.5."
        case .unknown(let name): "“\(name)” is not known. Use x, y, pi, e, or a function such as sin or sqrt."
        case .numberAfter: "Write 2x for 2 times x, or x^2 for a power."
        case .inverse: "Only sin, cos and tan can be written with -1. For anything else, write 1/."
        case .comparison: "Only equations can be drawn, so use = here."
        case .severalEquals: "There is more than one =."
        case .noEquals: "Say what it equals, as in x^2 + y^2 = 9."
        case .noVariable: "There is no x or y in it."
        }
    }
}
