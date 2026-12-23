import Foundation

#if canImport(UIKit)
    import UIKit

    @MainActor
    enum Printing {
        static func present(_ pdf: Data, named title: String) {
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
        static func operation(for pdf: Data, named title: String) -> NSPrintOperation? {
            let operation = PDFDocument(data: pdf)?
                .printOperation(for: .shared, scalingMode: .pageScaleToFit, autoRotate: true)
            operation?.jobTitle = title
            return operation
        }

        static func present(_ pdf: Data, named title: String) {
            operation(for: pdf, named: title)?.run()
        }
    }
#endif
