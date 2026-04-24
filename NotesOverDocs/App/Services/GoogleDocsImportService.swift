import Foundation
import GoogleSignIn

final class GoogleDocsImportService {
    enum ImportError: LocalizedError {
        case missingClientID
        case missingAccessToken
        case invalidResponse

        var errorDescription: String? {
            switch self {
            case .missingClientID:
                return "Missing Google client ID. Add GIDClientID to your Info.plist."
            case .missingAccessToken:
                return "Missing Google access token. Please sign in again."
            case .invalidResponse:
                return "Google returned an invalid response."
            }
        }
    }

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func signInIfNeeded(presentingViewController: UIViewController) async throws {
        if GIDSignIn.sharedInstance.currentUser != nil {
            return
        }

        guard let clientID = Bundle.main.object(forInfoDictionaryKey: "GIDClientID") as? String,
              !clientID.isEmpty else {
            throw ImportError.missingClientID
        }

        let config = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.configuration = config

        _ = try await GIDSignIn.sharedInstance.signIn(withPresenting: presentingViewController)
    }

    func signOut() {
        GIDSignIn.sharedInstance.signOut()
    }

    func fetchGoogleDocs() async throws -> [GoogleDocItem] {
        let token = try await accessToken()
        let encodedQuery = "mimeType='application/vnd.google-apps.document'"
            .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""

        let endpoint = "https://www.googleapis.com/drive/v3/files?q=\(encodedQuery)&fields=files(id,name,modifiedTime)&orderBy=modifiedTime desc&pageSize=50"
        guard let url = URL(string: endpoint) else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw ImportError.invalidResponse
        }

        let decoded = try JSONDecoder.driveDecoder.decode(DriveFilesResponse.self, from: data)
        return decoded.files.map {
            GoogleDocItem(id: $0.id, name: $0.name, modifiedTime: $0.modifiedTime)
        }
    }

    func exportGoogleDocAsPDF(documentID: String) async throws -> Data {
        let token = try await accessToken()
        let endpoint = "https://www.googleapis.com/drive/v3/files/\(documentID)/export?mimeType=application/pdf"

        guard let url = URL(string: endpoint) else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw ImportError.invalidResponse
        }

        return data
    }

    private func accessToken() async throws -> String {
        guard let user = GIDSignIn.sharedInstance.currentUser else {
            throw ImportError.missingAccessToken
        }

        let refreshed = try await user.refreshTokensIfNeeded()
        guard let token = refreshed.accessToken.tokenString.isEmpty ? nil : refreshed.accessToken.tokenString else {
            throw ImportError.missingAccessToken
        }

        return token
    }
}

private struct DriveFilesResponse: Codable {
    let files: [DriveFile]
}

private struct DriveFile: Codable {
    let id: String
    let name: String
    let modifiedTime: Date?
}

private extension JSONDecoder {
    static var driveDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
