import SwiftUI
import UIKit

struct ContentView: View {
    @State private var docs: [GoogleDocItem] = []
    @State private var selectedDocument: ImportedDocument?
    @State private var isBusy = false
    @State private var errorMessage: String?
    @State private var isShowingFilePicker = false
    @State private var presentingViewController: UIViewController?

    private let importer = GoogleDocsImportService()
    private let localImporter = LocalDocumentImportService()

    var body: some View {
        NavigationStack {
            Group {
                if docs.isEmpty {
                    ContentUnavailableView(
                        "No Documents Loaded",
                        systemImage: "doc.badge.plus",
                        description: Text("Connect Google or import a PDF/Word file from Files to annotate with Apple Pencil.")
                    )
                } else {
                    List(docs) { doc in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(doc.name)
                                .font(.headline)

                            if let modified = doc.modifiedTime {
                                Text(modified.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            Task {
                                await importDoc(doc)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Notes Over Docs")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Import File") {
                        isShowingFilePicker = true
                    }
                    .disabled(isBusy)

                    Button("Connect") {
                        Task {
                            await connectAndLoad()
                        }
                    }
                    .disabled(isBusy)

                    Button("Refresh") {
                        Task {
                            await loadDocs()
                        }
                    }
                    .disabled(isBusy)
                }
            }
            .overlay {
                if isBusy {
                    ProgressView("Working...")
                        .padding()
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .sheet(isPresented: $isShowingFilePicker) {
                LocalDocumentPicker { url in
                    Task {
                        await importLocalFile(from: url)
                    }
                }
            }
            .background(ViewControllerResolver(controller: $presentingViewController))
            .alert("Error", isPresented: Binding(get: {
                errorMessage != nil
            }, set: { newValue in
                if !newValue {
                    errorMessage = nil
                }
            })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .navigationDestination(item: $selectedDocument) { document in
                DocumentAnnotatorView(document: document)
            }
        }
    }

    @MainActor
    private func connectAndLoad() async {
        guard let presenter = presentingViewController else {
            errorMessage = "Could not find a view controller to present Google sign-in."
            return
        }

        isBusy = true
        defer { isBusy = false }

        do {
            try await importer.signInIfNeeded(presentingViewController: presenter)
            docs = try await importer.fetchGoogleDocs()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func loadDocs() async {
        isBusy = true
        defer { isBusy = false }

        do {
            docs = try await importer.fetchGoogleDocs()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func importDoc(_ doc: GoogleDocItem) async {
        isBusy = true
        defer { isBusy = false }

        do {
            let pdfData = try await importer.exportGoogleDocAsPDF(documentID: doc.id)
            selectedDocument = ImportedDocument(id: doc.id, title: doc.name, pdfData: pdfData)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func importLocalFile(from url: URL) async {
        isShowingFilePicker = false
        isBusy = true
        defer { isBusy = false }

        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            selectedDocument = try await localImporter.importDocument(from: url)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct ViewControllerResolver: UIViewControllerRepresentable {
    @Binding var controller: UIViewController?

    func makeUIViewController(context: Context) -> UIViewController {
        let viewController = UIViewController()
        DispatchQueue.main.async {
            controller = viewController
        }
        return viewController
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        DispatchQueue.main.async {
            controller = uiViewController
        }
    }
}
