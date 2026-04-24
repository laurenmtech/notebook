import SwiftUI
import UIKit

struct DocumentAnnotatorView: View {
    let document: ImportedDocument
    @State private var refreshID = UUID()
    @State private var isExporting = false
    @State private var exportURL: URL?
    @State private var errorMessage: String?

    private let exporter = AnnotatedPDFExportService()

    var body: some View {
        PDFDocumentView(data: document.pdfData, documentID: document.id)
            .id(refreshID)
            .ignoresSafeArea(edges: .bottom)
        .navigationTitle(document.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Export") {
                    Task {
                        await exportAnnotatedPDF()
                    }
                }
                .disabled(isExporting)

                Button("Clear") {
                    AnnotationStore.shared.clearAllPageDrawings(for: document.id)
                    refreshID = UUID()
                }
                .disabled(isExporting)
            }
        }
        .overlay {
            if isExporting {
                ProgressView("Exporting PDF...")
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .sheet(isPresented: Binding(get: {
            exportURL != nil
        }, set: { shown in
            if !shown {
                exportURL = nil
            }
        })) {
            if let url = exportURL {
                ActivityView(items: [url])
            }
        }
        .alert("Export Error", isPresented: Binding(get: {
            errorMessage != nil
        }, set: { shown in
            if !shown {
                errorMessage = nil
            }
        })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @MainActor
    private func exportAnnotatedPDF() async {
        isExporting = true
        defer { isExporting = false }

        do {
            let data = try exporter.exportAnnotatedPDF(
                sourcePDFData: document.pdfData,
                documentID: document.id
            )
            exportURL = try exporter.writeTempPDF(data, title: document.title)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
