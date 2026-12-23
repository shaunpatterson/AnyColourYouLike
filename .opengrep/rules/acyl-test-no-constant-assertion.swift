import XCTest

func check() {
    // ruleid: acyl-test-no-constant-assertion
    XCTAssertTrue(true)
}

func swiftTesting() {
    // ruleid: acyl-test-no-constant-assertion
    #expect(true)
}
