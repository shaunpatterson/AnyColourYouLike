import Compression
import CoreGraphics
import Foundation

/// Pixels kept compressed until they are drawn. A PDF holds on to every picture of a page until the page ends, and
/// ink is mostly empty space.
final class PackedPixels {
    /// A picture whose pixels are at hand.
    struct Sheet {
        let image: CGImage
        let space: CGColorSpace
        let bytes: Data

        init?(_ image: CGImage) {
            guard let pixels = image.dataProvider?.data, let colors = image.colorSpace,
                image.bitsPerPixel.isMultiple(of: 8)
            else { return nil }
            (self.image, space, bytes) = (image, colors, pixels as Data)
        }
    }

    private let bytes: UnsafeMutableRawBufferPointer
    private let count: Int
    private let onRead: () -> Void

    private init(_ bytes: UnsafeMutableRawBufferPointer, count: Int, onRead: @escaping () -> Void) {
        (self.bytes, self.count, self.onRead) = (bytes, count, onRead)
    }

    deinit { bytes.deallocate() }

    /// The part of `sheet` in `part`, or `nil` when nothing is on it. `onRead` is told whenever it is drawn.
    static func image(of part: PixelRect, in sheet: Sheet, onRead: @escaping () -> Void) -> CGImage? {
        let source = sheet.image
        let pixel = source.bitsPerPixel / 8
        let row = part.width * pixel
        guard part.minX >= 0, part.minY >= 0, part.maxX <= source.width, part.maxY <= source.height,
            !part.isEmpty, sheet.bytes.count >= (part.maxY - 1) * source.bytesPerRow + part.maxX * pixel
        else { return nil }
        let raw = UnsafeMutableRawBufferPointer.allocate(byteCount: row * part.height, alignment: 16)
        defer { raw.deallocate() }
        sheet.bytes.withUnsafeBytes { all in
            for y in 0..<part.height {
                let start = (part.minY + y) * source.bytesPerRow + part.minX * pixel
                UnsafeMutableRawBufferPointer(rebasing: raw[(y * row)..<((y + 1) * row)])
                    .copyMemory(from: UnsafeRawBufferPointer(rebasing: all[start..<(start + row)]))
            }
        }
        guard !raw.isBlank, let pixels = Self(packing: raw, onRead: onRead)?.provider else { return nil }
        return CGImage(
            width: part.width, height: part.height, bitsPerComponent: source.bitsPerComponent,
            bitsPerPixel: source.bitsPerPixel, bytesPerRow: row, space: sheet.space, bitmapInfo: source.bitmapInfo,
            provider: pixels, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    private convenience init?(packing raw: UnsafeMutableRawBufferPointer, onRead: @escaping () -> Void) {
        guard let source = raw.baseAddress else { return nil }
        // Pixels that do not compress grow by a few bytes for every block.
        let room = UnsafeMutableRawBufferPointer.allocate(byteCount: raw.count + raw.count / 64 + 4_096, alignment: 16)
        defer { room.deallocate() }
        guard let target = room.baseAddress else { return nil }
        let size = compression_encode_buffer(target, room.count, source, raw.count, nil, COMPRESSION_LZ4)
        guard size > 0 else { return nil }
        let kept = UnsafeMutableRawBufferPointer.allocate(byteCount: size, alignment: 16)
        kept.copyMemory(from: UnsafeRawBufferPointer(rebasing: room[..<size]))
        self.init(kept, count: raw.count, onRead: onRead)
    }

    private var provider: CGDataProvider? {
        let letGo: CGDataProviderReleaseInfoCallback = { info in
            if let info { Unmanaged<PackedPixels>.fromOpaque(info).release() }
        }
        var callbacks = CGDataProviderDirectCallbacks(
            version: 0,
            getBytePointer: { info in
                info.flatMap { Unmanaged<PackedPixels>.fromOpaque($0).takeUnretainedValue().unpacked() }
            },
            releaseBytePointer: { _, pointer in free(UnsafeMutableRawPointer(mutating: pointer)) },
            getBytesAtPosition: nil, releaseInfo: letGo)
        return CGDataProvider(
            directInfo: Unmanaged.passRetained(self).toOpaque(), size: off_t(count), callbacks: &callbacks)
    }

    private func unpacked() -> UnsafeRawPointer? {
        onRead()
        guard let raw = calloc(count, 1) else { return nil }
        // Nobody will see the page any more, so let it end quickly.
        if Task.isCancelled { return UnsafeRawPointer(raw) }
        if let source = bytes.baseAddress {
            _ = compression_decode_buffer(raw, count, source, bytes.count, nil, COMPRESSION_LZ4)
        }
        return UnsafeRawPointer(raw)
    }
}

private extension UnsafeMutableRawBufferPointer {
    /// Whether every byte is zero: the first is, and each is the same as the next.
    var isBlank: Bool {
        guard let start = baseAddress, let first else { return true }
        return first == 0 && memcmp(start, start + 1, count - 1) == 0
    }
}
