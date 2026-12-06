import Foundation

enum SyncError: Error {
    case noEndpoint
    case invalidResponse
    case serverError(Int)
}

/// Pushes config edits, albums, sessions and reports to the operator's laptop.
/// No media bytes leave the device: the packet contains metadata and the
/// wrapped album keys only, so the backup cannot reconstruct images.
final class NetworkSync: ObservableObject {

    static let shared = NetworkSync()
    private let albums = AlbumManager.shared
    private let crypto = CryptoManager.shared

    @Published var isSyncing = false
    @Published var lastSync: Date?
    @Published var lastError: String?

    private let endpointKey = "sync.endpoint"
    private let deviceKey = "sync.deviceID"

    var endpoint: String {
        get { UserDefaults.standard.string(forKey: endpointKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: endpointKey) }
    }

    var deviceID: String {
        if let id = UserDefaults.standard.string(forKey: deviceKey) { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: deviceKey)
        return id
    }

    func sync() async throws {
        guard !endpoint.isEmpty, let url = URL(string: endpoint) else { throw SyncError.noEndpoint }
        await MainActor.run { isSyncing = true }
        defer { Task { @MainActor in self.isSyncing = false } }

        var wrappedKeys: [String: String] = [:]
        for album in albums.albums {
            if let w = try? crypto.wrapAlbumKey(album.id) { wrappedKeys[album.id] = w.base64EncodedString() }
        }

        let packet = SyncPacket(
            deviceID: deviceID,
            sentAt: Date(),
            config: albums.config,
            albums: albums.albums,
            sessions: Array(albums.sessions.values),
            reports: Array(albums.reports.values)
        )
        var body: [String: Any] = [:]
        body["packet"] = try JSONSerialization.jsonObject(
            with: try JSONEncoder().encode(packet), options: []
        )
        body["wrappedKeys"] = wrappedKeys

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (_, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw SyncError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw SyncError.serverError(http.statusCode) }
        await MainActor.run {
            lastSync = Date()
            lastError = nil
        }
    }

    func syncQuietly() {
        Task { try? await sync() }
    }
}
