import AnyColourCore
import Foundation

#if canImport(UIKit)
    import UIKit

    /// Hands the sheets to the system's print panel, on the paper they were made for.
    @MainActor
    final class Printing: NSObject, UIPrintInteractionControllerDelegate {
        private let paper: PaperSize
        /// The panel does not keep its delegate.
        private static var current: Printing?

        private init(_ paper: PaperSize) { self.paper = paper }

        static func present(_ pdf: URL, named title: String, on paper: PaperSize) {
            let controller = UIPrintInteractionController.shared
            let info = UIPrintInfo.printInfo()
            info.jobName = title
            info.outputType = .general
            controller.printInfo = info
            controller.printingItem = pdf
            let printing = Printing(paper)
            (current, controller.delegate) = (printing, printing)
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            guard let view = scenes.lazy.compactMap(\.keyWindow).first else { return }
            // On an iPad the panel hangs from a place on the screen: here, from the top, where the sheet was.
            let place = CGRect(x: view.bounds.midX, y: view.safeAreaInsets.top, width: 1, height: 1)
            controller.present(from: place, in: view, animated: true) { _, _, _ in current = nil }
        }

        func printInteractionController(
            _: UIPrintInteractionController, choosePaper papers: [UIPrintPaper]
        ) -> UIPrintPaper {
            let wanted = CGSize(width: paper.width, height: paper.height)
            return UIPrintPaper.bestPaper(forPageSize: wanted, withPapersFrom: papers)
        }
    }
#else
    import AppKit
    import PDFKit

    @MainActor
    enum Printing {
        /// One sheet per PDF page, at its own size.
        static func operation(for pdf: URL, named title: String, on paper: PaperSize) -> NSPrintOperation? {
            guard let info = NSPrintInfo.shared.copy() as? NSPrintInfo else { return nil }
            info.paperSize = NSSize(width: paper.width, height: paper.height)
            // The sheets have margins of their own.
            (info.topMargin, info.bottomMargin, info.leftMargin, info.rightMargin) = (0, 0, 0, 0)
            let operation = PDFDocument(url: pdf)?
                .printOperation(for: info, scalingMode: .pageScaleNone, autoRotate: true)
            operation?.jobTitle = title
            return operation
        }

        static func present(_ pdf: URL, named title: String, on paper: PaperSize) {
            operation(for: pdf, named: title, on: paper)?.run()
        }
    }
#endif
