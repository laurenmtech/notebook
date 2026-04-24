import Foundation
import UniformTypeIdentifiers
import WebKit

final class LocalDocumentImportService {
    enum ImportError: LocalizedError {
        case unsupportedFileType
        case fileReadFailed

        var errorDescription: String? {
            switch self {
            case .unsupportedFileType:
                return "Unsupported file type. Select a PDF, DOC, or DOCX file."
            case .fileReadFailed:
                return "Could not read the selected file."
            }
        }
    }

    private let wordConverter = WordToPDFConverter()

    func importDocument(from url: URL) async throws -> ImportedDocument {
        let extensionName = url.pathExtension.lowercased()
        let title = url.deletingPathExtension().lastPathComponent

        if extensionName == "pdf" {
            guard let data = try? Data(contentsOf: url) else {
                throw ImportError.fileReadFailed
            }
            return ImportedDocument(id: makeID(for: url), title: title, pdfData: data)
        }

        if extensionName == "doc" || extensionName == "docx" {
            let pdfData = try await wordConverter.convertWordFileToPDF(sourceURL: url)
            return ImportedDocument(id: makeID(for: url), title: title, pdfData: pdfData)
        }

        throw ImportError.unsupportedFileType
    }

    private func makeID(for url: URL) -> String {
        let fileName = url.lastPathComponent.replacingOccurrences(of: " ", with: "-")
        return "local-" + fileName.lowercased()
    }
}

@MainActor
private final class WordToPDFConverter: NSObject, WKNavigationDelegate {
    enum ConvertError: LocalizedError {
        case loadFailed
        case renderFailed

        var errorDescription: String? {
            switch self {
            case .loadFailed:
                return "Could not load Word document for conversion."
            case .renderFailed:
                return "Could not convert Word document to PDF."
            }
        }
    }

    private var continuation: CheckedContinuation<Data, Error>?
    private var webView: WKWebView?

    func convertWordFileToPDF(sourceURL: URL) async throws -> Data {
        let webView = WKWebView(frame: .zero)
        webView.navigationDelegate = self
        self.webView = webView

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let directory = sourceURL.deletingLastPathComponent()
            webView.loadFileURL(sourceURL, allowingReadAccessTo: directory)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let config = WKPDFConfiguration()
        webView.createPDF(configuration: config) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let data):
                self.continuation?.resume(returning: data)
            case .failure:
                self.continuation?.resume(throwing: ConvertError.renderFailed)
            }
            self.continuation = nil
            self.webView = nil
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        continuation?.resume(throwing: ConvertError.loadFailed)
        continuation = nil
        self.webView = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        continuation?.resume(throwing: ConvertError.loadFailed)
        continuation = nil
        self.webView = nil
    }
}
