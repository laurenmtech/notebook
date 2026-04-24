import SwiftUI
import PDFKit
import PencilKit

struct PDFDocumentView: UIViewRepresentable {
    let data: Data
    let documentID: String

    func makeCoordinator() -> Coordinator {
        Coordinator(documentID: documentID)
    }

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.displaysPageBreaks = true
        view.backgroundColor = .secondarySystemBackground
        context.coordinator.configureOverlayProvider(for: view)
        view.document = PDFDocument(data: data)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        context.coordinator.documentID = documentID
        if uiView.document?.dataRepresentation() != data {
            uiView.document = PDFDocument(data: data)
            context.coordinator.resetCanvases()
        }
    }
}

extension PDFDocumentView {
    final class Coordinator {
        var documentID: String {
            didSet {
                provider?.documentID = documentID
            }
        }

        private var provider: PageOverlayProvider?

        init(documentID: String) {
            self.documentID = documentID
        }

        func configureOverlayProvider(for pdfView: PDFView) {
            let overlayProvider = PageOverlayProvider(documentID: documentID)
            overlayProvider.attach(pdfView: pdfView)
            provider = overlayProvider
            pdfView.pageOverlayViewProvider = overlayProvider
        }

        func resetCanvases() {
            provider?.clearInMemoryCanvases()
        }
    }
}

private final class PageOverlayProvider: NSObject, PDFPageOverlayViewProvider, PKCanvasViewDelegate {
    var documentID: String

    private weak var pdfView: PDFView?
    private var toolPicker: PKToolPicker?
    private var canvasesByPage = [Int: AnnotatedCanvasView]()

    init(documentID: String) {
        self.documentID = documentID
    }

    func attach(pdfView: PDFView) {
        self.pdfView = pdfView
    }

    func clearInMemoryCanvases() {
        canvasesByPage.removeAll()
    }

    func pdfView(_ view: PDFView, overlayViewFor page: PDFPage) -> UIView? {
        let pageIndex = view.document?.index(for: page) ?? -1
        guard pageIndex >= 0 else {
            return nil
        }

        if let existing = canvasesByPage[pageIndex] {
            return existing
        }

        let canvas = AnnotatedCanvasView(pageIndex: pageIndex)
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.drawingPolicy = .pencilOnly
        canvas.delegate = self
        canvas.drawing = AnnotationStore.shared.loadPageDrawing(for: documentID, pageIndex: pageIndex)
        canvasesByPage[pageIndex] = canvas
        return canvas
    }

    func pdfView(_ view: PDFView, willDisplayOverlayView overlayView: UIView, for page: PDFPage) {
        guard let canvas = overlayView as? AnnotatedCanvasView else {
            return
        }

        if toolPicker == nil {
            toolPicker = PKToolPicker()
        }

        toolPicker?.setVisible(true, forFirstResponder: canvas)
        toolPicker?.addObserver(canvas)
        canvas.becomeFirstResponder()
    }

    func pdfView(_ view: PDFView, willEndDisplayingOverlayView overlayView: UIView, for page: PDFPage) {
        guard let canvas = overlayView as? AnnotatedCanvasView else {
            return
        }

        AnnotationStore.shared.savePageDrawing(canvas.drawing, for: documentID, pageIndex: canvas.pageIndex)
    }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        guard let canvas = canvasView as? AnnotatedCanvasView else {
            return
        }

        AnnotationStore.shared.savePageDrawing(canvas.drawing, for: documentID, pageIndex: canvas.pageIndex)
    }
}

private final class AnnotatedCanvasView: PKCanvasView {
    let pageIndex: Int

    init(pageIndex: Int) {
        self.pageIndex = pageIndex
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
