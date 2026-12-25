import Testing

@testable import AnyColourCore

/// What every look of a knowledge map has to do, whatever its colors are.
@Suite struct MapThemeTests {
    private func brightness(_ color: RGBA) -> Double { 0.3 * color.r + 0.59 * color.g + 0.11 * color.b }

    @Test(arguments: MapTheme.all)
    func namesCanBeReadOnEveryKindOfNode(theme: MapTheme) {
        for kind in NodeKind.allCases {
            let look = theme.node(kind)
            let colors = [look.fill, look.edge, look.text.color].compactMap(\.self)
            #expect(colors.allSatisfy { [$0.r, $0.g, $0.b].allSatisfy((0...1).contains) }, "\(kind)")
            #expect(abs(brightness(look.fill) - brightness(look.text.color)) > 0.4, "\(kind)")
        }
    }

    @Test(arguments: MapTheme.all)
    func whatMattersMostStandsOut(theme: MapTheme) {
        let main = theme.node(.main)
        #expect(main.text.bold && main.size < 200 && main.text.size < 30 && main.edgeWidth < 5)
        for kind in NodeKind.allCases where kind != .main {
            let other = theme.node(kind)
            #expect(other.size < main.size && other.text.size < main.text.size && !other.text.bold, "\(kind)")
            #expect(theme == .plain || other.edgeWidth <= main.edgeWidth, "\(kind)")
        }
        let usual = theme.line(.solid)
        #expect(theme.line(.dashed).dash == .dashed && theme.line(.dashed).width == usual.width)
        for kind in [LineKind.strong, .accent] { #expect(theme.line(kind).width >= 3 * usual.width) }
        #expect(theme.line(.strong).width == theme.line(.accent).width)
    }
}
