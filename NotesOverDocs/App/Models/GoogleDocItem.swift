import Foundation

struct GoogleDocItem: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let modifiedTime: Date?
}
