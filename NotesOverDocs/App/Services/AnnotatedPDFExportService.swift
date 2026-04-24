import Foundation
import PDFKit
import PencilKit
import UIKit

final class AnnotatedPDFExportService {
    enum ExportError: LocalizedError {
        case invalidPDF
        case renderFailed

        var errorDescription: String? {
            switch self {
            case .invalidPDF:
                return "Could not read the source PDF for export."
            case .renderFailed:
                return "Could not render annotated PDF."
            }
        }
    }

    private let annotationStore: AnnotationStore

    init(annotationStore: AnnotationStore = .shared) {
        self.annotationStore = annotationStore
    }

    func exportAnnotatedPDF(sourcePDFData: Data, documentID: String) throws -> Data {
        guard let sourceDocument = PDFDocument(data: sourcePDFData) else {
            throw ExportError.invalidPDF
        }

        let outputDocument = PDFDocument()

        for pageIndex in 0..<sourceDocument.pageCount {
            guard let page = sourceDocument.page(at: pageIndex) else {
                continue
            }

            let pageBounds = page.bounds(for: .mediaBox)
            let pageSize = pageBounds.size

            let renderer = UIGraphicsImageRenderer(size: pageSize)
            let renderedImage = renderer.image { context in
                UIColor.white.setFill()
                context.fill(CGRect(origin: .zero, size: pageSize))

                // PDF drawing uses bottom-left origin; flip context for page rendering.
                context.cgContext.saveGState()
                context.cgContext.translateBy(x: 0, y: pageSize.height)
                context.cgContext.scaleBy(x: 1, y: -1)
                page.draw(with: .mediaBox, to: context.cgContext)
                context.cgContext.restoreGState()

                let drawing = annotationStore.loadPageDrawing(for: documentID, pageIndex: pageIndex)
                let drawingImage = drawing.image(from: CGRect(origin: .zero, size: pageSize), scale: 1)
                drawingImage.draw(in: CGRect(origin: .zero, size: pageSize))
            }

            guard let outputPage = PDFPage(image: renderedImage) else {
                throw ExportError.renderFailed
            }

            outputDocument.insert(outputPage, at: outputDocument.pageCount)
        }

        guard let data = outputDocument.dataRepresentation() else {
            throw ExportError.renderFailed
        }

        return data
    }

    func writeTempPDF(_ data: Data, title: String) throws -> URL {
        let safeTitle = title
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: "\\", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let fileName = (safeTitle.isEmpty ? "AnnotatedDocument" : safeTitle) + "-annotated.pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try data.write(to: url, options: .atomic)
        return url
    }
}
