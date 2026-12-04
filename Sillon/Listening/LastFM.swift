import Foundation
import CryptoKit

enum LastFMError: LocalizedError {
    case notConfigured
    case api(String)
    var errorDescription: String? {
        switch self {
        case .notConfigured: return "Last.fm n'est pas configuré."
        case .api(let message): return message
        }
    }
}

/// Scrobbling Last.fm. Chacun crée gratuitement sa clé d'API sur last.fm/api/account/create.
enum LastFM {
    private static let endpoint = URL(string: "https://ws.audioscrobbler.com/2.0/")!

    static var username: String? { UserDefaults.standard.string(forKey: "lastfmUser") }
    static var isConfigured: Bool {
        Keychain.read(account: "lastfm.key") != nil && Keychain.read(account: "lastfm.secret") != nil
            && Keychain.read(account: "lastfm.session") != nil
    }

    /// Connexion mobile (auth.getMobileSession). Le mot de passe n'est pas conservé.
    static func signIn(apiKey: String, secret: String, username: String, password: String) async throws {
        struct Response: Decodable { struct Session: Decodable { let name: String; let key: String }; let session: Session }
        let data = try await call(["method": "auth.getMobileSession", "username": username,
                                   "password": password, "api_key": apiKey], secret: secret)
        let response = try JSONDecoder().decode(Response.self, from: data)
        Keychain.save(apiKey, account: "lastfm.key")
        Keychain.save(secret, account: "lastfm.secret")
        Keychain.save(response.session.key, account: "lastfm.session")
        UserDefaults.standard.set(response.session.name, forKey: "lastfmUser")
    }

    static func signOut() {
        ["lastfm.key", "lastfm.secret", "lastfm.session"].forEach { Keychain.delete(account: $0) }
        UserDefaults.standard.removeObject(forKey: "lastfmUser")
    }

    static func updateNowPlaying(artist: String, track: String, album: String, duration: Int) async {
        var params = ["method": "track.updateNowPlaying", "artist": artist, "track": track]
        if !album.isEmpty { params["album"] = album }
        if duration > 0 { params["duration"] = String(duration) }
        _ = try? await authenticatedCall(params)
    }

    static func scrobble(artist: String, track: String, album: String, startedAt: Date, duration: Int) async throws {
        var params = ["method": "track.scrobble", "artist": artist, "track": track,
                      "timestamp": String(Int(startedAt.timeIntervalSince1970))]
        if !album.isEmpty { params["album"] = album }
        if duration > 0 { params["duration"] = String(duration) }
        _ = try await authenticatedCall(params)
    }

    // MARK: - Requêtes signées

    private static func authenticatedCall(_ params: [String: String]) async throws -> Data {
        guard let key = Keychain.read(account: "lastfm.key"),
              let secret = Keychain.read(account: "lastfm.secret"),
              let session = Keychain.read(account: "lastfm.session") else { throw LastFMError.notConfigured }
        var all = params
        all["api_key"] = key
        all["sk"] = session
        return try await call(all, secret: secret)
    }

    private static func call(_ params: [String: String], secret: String) async throws -> Data {
        // Signature : clés triées, « clévaleur » concaténés, puis le secret, en MD5.
        let base = params.keys.sorted().map { $0 + params[$0]! }.joined() + secret
        let signature = Insecure.MD5.hash(data: Data(base.utf8)).map { String(format: "%02x", $0) }.joined()
        var body = params
        body["api_sig"] = signature
        body["format"] = "json"

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("SillonApp/1.0", forHTTPHeaderField: "User-Agent")
        request.httpBody = body.map { "\(encode($0.key))=\(encode($0.value))" }.joined(separator: "&").data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: request)
        if let error = try? JSONDecoder().decode([String: AnyDecodable].self, from: data),
           let message = error["message"]?.string, error["error"] != nil {
            throw LastFMError.api(message)
        }
        return data
    }

    private static func encode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}

/// Décodage souple des réponses d'erreur Last.fm ({"error": 4, "message": "…"}).
private struct AnyDecodable: Decodable {
    let string: String?
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let s = try? container.decode(String.self) { string = s }
        else if let i = try? container.decode(Int.self) { string = String(i) }
        else { string = nil }
    }
}
