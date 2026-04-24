import Foundation
import PencilKit

final class AnnotationStore {
    static let shared = AnnotationStore()

    private let defaults = UserDefaults.standard
    private let prefix = "annotation-drawing-"
    private let pagePrefix = "annotation-page-drawing-"

    private init() {}

    func saveDrawing(_ drawing: PKDrawing, for documentID: String) {
        let key = prefix + documentID
        defaults.set(drawing.dataRepresentation(), forKey: key)
    }

    func loadDrawing(for documentID: String) -> PKDrawing {
        let key = prefix + documentID
        guard let data = defaults.data(forKey: key) else {
            return PKDrawing()
        }

        return (try? PKDrawing(data: data)) ?? PKDrawing()
    }

    func clearDrawing(for documentID: String) {
        let key = prefix + documentID
        defaults.removeObject(forKey: key)
    }

    func savePageDrawing(_ drawing: PKDrawing, for documentID: String, pageIndex: Int) {
        let key = pageKey(documentID: documentID, pageIndex: pageIndex)
        defaults.set(drawing.dataRepresentation(), forKey: key)
    }

    func loadPageDrawing(for documentID: String, pageIndex: Int) -> PKDrawing {
        let key = pageKey(documentID: documentID, pageIndex: pageIndex)
        guard let data = defaults.data(forKey: key) else {
            return PKDrawing()
        }

        return (try? PKDrawing(data: data)) ?? PKDrawing()
    }

    func clearAllPageDrawings(for documentID: String) {
        let keyPrefix = pagePrefix + documentID + "-"
        let keys = defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix(keyPrefix) }
        for key in keys {
            defaults.removeObject(forKey: key)
        }
    }

    private func pageKey(documentID: String, pageIndex: Int) -> String {
        pagePrefix + documentID + "-" + String(pageIndex)
    }
}
