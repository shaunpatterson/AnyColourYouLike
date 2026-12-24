import Foundation

#if canImport(UIKit)
    import UIKit

    @MainActor
    enum Printing {
        static func present(_ pdf: URL, named title: String) {
            let controller = UIPrintInteractionController.shared
            let info = UIPrintInfo.printInfo()
            info.jobName = title
            info.outputType = .general
            controller.printInfo = info
            controller.printingItem = pdf
            controller.present(animated: true)
        }
    }
#else
    import AppKit
    import PDFKit

    @MainActor
    enum Printing {
        /// One sheet per PDF page, each scaled to fit the paper.
        static func operation(for pdf: URL, named title: String) -> NSPrintOperation? {
            let operation = PDFDocument(url: pdf)?
                .printOperation(for: .shared, scalingMode: .pageScaleToFit, autoRotate: true)
            operation?.jobTitle = title
            return operation
        }

        static func present(_ pdf: URL, named title: String) {
            operation(for: pdf, named: title)?.run()
        }
    }
#endif
