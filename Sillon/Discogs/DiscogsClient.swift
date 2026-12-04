import Foundation

enum DiscogsError: LocalizedError {
    case noToken
    case unauthorized
    case notFound
    case rateLimited
    case invalidResponse
    case http(Int, String?)

    var errorDescription: String? {
        switch self {
        case .noToken: return "Aucun token Discogs enregistré."
        case .unauthorized: return "Token Discogs invalide ou expiré."
        case .notFound: return "Introuvable sur Discogs."
        case .rateLimited: return "Trop de requêtes vers Discogs, réessaie dans une minute."
        case .invalidResponse: return "Réponse inattendue de Discogs."
        case .http(let code, let message): return message ?? "Erreur Discogs (\(code))."
        }
    }
}

/// Client minimal de l'API Discogs (https://www.discogs.com/developers).
/// Authentification par token personnel : 60 requêtes / minute.
final class DiscogsClient: @unchecked Sendable {
    static let shared = DiscogsClient()

    private let baseURL = URL(string: "https://api.discogs.com")!
    private let userAgent = "SillonApp/1.0"
    private let session: URLSession
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        session = URLSession(configuration: config)
    }

    // MARK: - Compte

    func identity(token: String) async throws -> DiscogsIdentity {
        try await get("/oauth/identity", token: token)
    }

    // MARK: - Collection

    func collectionPage(username: String, page: Int) async throws -> DiscogsCollectionResponse {
        try await get("/users/\(username)/collection/folders/0/releases", query: [
            .init(name: "page", value: "\(page)"),
            .init(name: "per_page", value: "100"),
            .init(name: "sort", value: "added"),
            .init(name: "sort_order", value: "desc")
        ])
    }

    func collectionValue(username: String) async throws -> DiscogsCollectionValue {
        try await get("/users/\(username)/collection/value")
    }

    /// Ajoute au dossier « Uncategorized » (id 1). Renvoie l'instance créée.
    func addToCollection(username: String, releaseId: Int) async throws -> DiscogsAddInstanceResponse {
        try await get("/users/\(username)/collection/folders/1/releases/\(releaseId)", method: "POST")
    }

    func removeFromCollection(username: String, folderId: Int, releaseId: Int, instanceId: Int) async throws {
        try await send("/users/\(username)/collection/folders/\(folderId)/releases/\(releaseId)/instances/\(instanceId)", method: "DELETE")
    }

    // MARK: - Wishlist (wantlist)

    func wantsPage(username: String, page: Int) async throws -> DiscogsWantsResponse {
        try await get("/users/\(username)/wants", query: [
            .init(name: "page", value: "\(page)"),
            .init(name: "per_page", value: "100")
        ])
    }

    func addWant(username: String, releaseId: Int) async throws {
        try await send("/users/\(username)/wants/\(releaseId)", method: "PUT")
    }

    func removeWant(username: String, releaseId: Int) async throws {
        try await send("/users/\(username)/wants/\(releaseId)", method: "DELETE")
    }

    // MARK: - Base de données

    func search(query: String? = nil, barcode: String? = nil, catno: String? = nil, page: Int = 1) async throws -> DiscogsSearchResponse {
        var items: [URLQueryItem] = [
            .init(name: "type", value: "release"),
            .init(name: "per_page", value: "50"),
            .init(name: "page", value: "\(page)")
        ]
        if let query, !query.isEmpty { items.append(.init(name: "q", value: query)) }
        if let barcode, !barcode.isEmpty { items.append(.init(name: "barcode", value: barcode)) }
        if let catno, !catno.isEmpty { items.append(.init(name: "catno", value: catno)) }
        return try await get("/database/search", query: items)
    }

    func release(id: Int, currency: String) async throws -> DiscogsRelease {
        try await get("/releases/\(id)", query: [.init(name: "curr_abbr", value: currency)])
    }

    func masterVersions(masterId: Int, page: Int) async throws -> DiscogsMasterVersionsResponse {
        try await get("/masters/\(masterId)/versions", query: [
            .init(name: "page", value: "\(page)"),
            .init(name: "per_page", value: "100")
        ])
    }

    // MARK: - Marché

    func marketplaceStats(releaseId: Int, currency: String) async throws -> DiscogsMarketplaceStats {
        try await get("/marketplace/stats/\(releaseId)", query: [.init(name: "curr_abbr", value: currency)])
    }

    /// Prix suggérés par état. Nécessite d'avoir rempli ses paramètres vendeur sur Discogs.
    func priceSuggestions(releaseId: Int) async throws -> [String: DiscogsPrice] {
        try await get("/marketplace/price_suggestions/\(releaseId)")
    }

    // MARK: - Plomberie HTTP

    private func get<T: Decodable>(_ path: String, query: [URLQueryItem] = [], method: String = "GET", token: String? = nil) async throws -> T {
        let request = try makeRequest(path: path, query: query, method: method, token: token)
        let data = try await perform(request)
        return try decoder.decode(T.self, from: data)
    }

    private func send(_ path: String, method: String) async throws {
        let request = try makeRequest(path: path, query: [], method: method, token: nil)
        _ = try await perform(request)
    }

    private func makeRequest(path: String, query: [URLQueryItem], method: String, token: String?) throws -> URLRequest {
        guard let token = token ?? Keychain.read(), !token.isEmpty else { throw DiscogsError.noToken }
        var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty {
            components.queryItems = query
            // « + » serait interprété comme un espace par le serveur.
            components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        guard let url = components.url else { throw DiscogsError.invalidResponse }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("Discogs token=\(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    private func perform(_ request: URLRequest, attempt: Int = 0) async throws -> Data {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw DiscogsError.invalidResponse }
        switch http.statusCode {
        case 200..<300:
            return data
        case 401, 403:
            throw DiscogsError.unauthorized
        case 404:
            throw DiscogsError.notFound
        case 429:
            guard attempt < 3 else { throw DiscogsError.rateLimited }
            try await Task.sleep(nanoseconds: UInt64(3 + attempt * 3) * 1_000_000_000)
            return try await perform(request, attempt: attempt + 1)
        default:
            let message = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["message"] as? String
            throw DiscogsError.http(http.statusCode, message)
        }
    }
}
