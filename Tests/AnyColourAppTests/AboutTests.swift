import CoreGraphics
import Testing

@testable import AnyColourUI

@Suite struct AboutTests {
    @Test func versionShowsBuildWhenKnown() {
        #expect(
            AboutView.version(in: ["CFBundleShortVersionString": "0.1", "CFBundleVersion": "7"]) == "Version 0.1 (7)")
        #expect(AboutView.version(in: ["CFBundleShortVersionString": "0.1"]) == "Version 0.1")
        #expect(AboutView.version(in: [:]) == nil)
    }

    @Test func theIconIsInTheBundle() {
        #expect(AppIcon.image?.width == 512)
    }
}
