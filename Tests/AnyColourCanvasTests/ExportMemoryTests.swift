import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

/// Drawings with other items between them, each as wide as the board, are made and let go of one after another.
/// Together their pictures would take gigabytes.
@MainActor
@Suite struct ExportMemoryTests {
    private static func board(drawings: Int, side: Double = 3_900) -> Board {
        let items = (0..<drawings).flatMap { n -> [Item] in
            let points = [0.0, side].map { place in
                StrokePoint(
                    x: place, y: abs(Double(n) * 60 - place), timeOffset: 0, width: 8, height: 8, opacity: 1, force: 1,
                    azimuth: 0, altitude: 1, secondaryScale: 1, threshold: 0)
            }
            let ink = Stroke(
                inkType: PenKind.monoline.rawValue, color: .black, createdAt: 0, randomSeed: 1, points: points)
            let note = Sticky(frame: Rect(x: Double(n) * 90, y: 0, width: 40, height: 40), color: .red)
            return [Item(content: .ink([ink])), Item(content: .sticky(note))]
        }
        return Board(title: "Large", items: items)
    }

    private static var megabytes: Int {
        var usage = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &usage) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0)
            }
        }
        return result == 0 ? Int(usage.ri_lifetime_max_phys_footprint >> 20) : 0
    }

    @Test func aLargeBoardIsExportedOneSheetAtATime() throws {
        let before = Self.megabytes
        let board = Self.board(drawings: 6)
        #expect(Exporter.decode(try Exporter.png(board))?.width ?? 0 > 7_800)
        #expect(!(try Exporter.pdf(board)).isEmpty)
        #expect(!(try Exporter.pdf(Self.board(drawings: 1, side: 30_000))).isEmpty)
        #expect(Self.megabytes - before < 2_000, "\(before) MB, then \(Self.megabytes) MB")
    }
}
