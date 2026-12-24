import Testing

@testable import AnyColourCore

struct SupportedDeviceTests {
    @Test(arguments: [
        "iPad8,9", "iPad11,1", "iPad11,6", "iPad12,1", "iPad13,1", "iPad13,18", "iPad14,1",
    ])
    func olderIPadsAreNotSupported(model: String) { #expect(!SupportedDevice.isSupported(model)) }

    @Test(arguments: [
        "iPad13,4", "iPad13,16", "iPad14,3", "iPad14,8", "iPad15,3", "iPad15,7", "iPad16,1", "iPad17,4",
        // Not out yet, and not an iPad.
        "iPad21,3", "Mac16,1", "arm64", "iPad", "",
    ])
    func everythingElseIs(model: String) { #expect(SupportedDevice.isSupported(model)) }

    @Test func thisDeviceHasAModel() { #expect(!SupportedDevice.model.isEmpty) }
}
