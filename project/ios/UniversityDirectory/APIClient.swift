import Foundation

enum APIError: LocalizedError {
    case serverAddress
    case invalidResponse
    case transport(URLError)
    case rejected(status: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .serverAddress:
            "Задайте HTTPS-адрес сервера в настройках сборки."
        case .invalidResponse:
            "Не удалось прочитать ответ сервера."
        case .transport(let error):
            error.code == .timedOut
                ? "Сервер не ответил вовремя."
                : "Нет связи с сервером. Проверьте подключение."
        case .rejected(_, let message):
            message
        }
    }

    var unauthorized: Bool {
        status == 401
    }

    var status: Int? {
        if case .rejected(let status, _) = self { return status }
        return nil
    }
}

struct APIClient: Sendable {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    private let baseURL: URL?
    private let transport: Transport

    static var live: Self {
        let configuredURL = Bundle.main.object(forInfoDictionaryKey: "UniversityDirectoryAPIURL") as? String
        let url = Self.serverURL(configuredURL)
        let session = URLSession(configuration: .ephemeral)
        return Self(baseURL: url) { request in
            try await session.data(for: request)
        }
    }

    init(baseURL: URL?, transport: @escaping Transport) {
        self.baseURL = baseURL
        self.transport = transport
    }

    static func serverURL(_ value: String?) -> URL? {
        let raw = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !raw.isEmpty {
            guard let url = URL(string: raw), url.scheme?.lowercased() == "https",
                  let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
                  url.query == nil, url.fragment == nil else { return nil }
            return url
        }
        #if DEBUG && targetEnvironment(simulator)
        return URL(string: "http://127.0.0.1:8086")
        #else
        return nil
        #endif
    }

    func signIn(_ credentials: Credentials, register: Bool) async throws -> SignInResponse {
        let path = register ? "auth/register" : "auth/login"
        return try await send(path, method: "POST", body: encode(credentials))
    }

    func me(token: String) async throws -> Account {
        try await send("auth/me", token: token)
    }

    func signOut(token: String) async throws {
        _ = try await response("auth/logout", method: "POST", token: token)
    }

    func entries(_ filter: EntryFilter, token: String) async throws -> [Entry] {
        let query = [
            URLQueryItem(name: "q", value: filter.query),
            URLQueryItem(name: "sort", value: filter.sort.rawValue),
            URLQueryItem(name: "direction", value: filter.direction.rawValue)
        ]
        return try await send("entries", query: query, token: token)
    }

    func entry(id: Int64, token: String) async throws -> Entry {
        try await send("entries/\(id)", token: token)
    }

    func saveEntry(_ draft: EntryDraft, id: Int64?, token: String) async throws -> Entry {
        let path = id.map { "entries/\($0)" } ?? "entries"
        return try await send(path, method: id == nil ? "POST" : "PUT", token: token, body: encode(draft))
    }

    func deleteEntry(id: Int64, token: String) async throws {
        _ = try await response("entries/\(id)", method: "DELETE", token: token)
    }

    func changeEntryStatus(id: Int64, status: EntryStatus, token: String) async throws -> Entry {
        try await send(
            "entries/\(id)/status", method: "PATCH", token: token, body: encode(["status": status])
        )
    }

    func statistics(token: String) async throws -> Statistics {
        try await send("statistics", token: token)
    }

    func users(token: String) async throws -> [Account] {
        try await send("users", token: token)
    }

    func changeRole(id: Int64, role: UserRole, token: String) async throws -> Account {
        try await send("users/\(id)/role", method: "PATCH", token: token, body: encode(["role": role]))
    }

    private func encode<T: Encodable>(_ body: T) throws -> Data {
        try JSONEncoder().encode(body)
    }

    private func send<T: Decodable>(
        _ path: String,
        method: String = "GET",
        query: [URLQueryItem] = [],
        token: String? = nil,
        body: Data? = nil
    ) async throws -> T {
        let data = try await response(path, method: method, query: query, token: token, body: body)
        do {
            return try Self.decoder().decode(T.self, from: data)
        } catch {
            throw APIError.invalidResponse
        }
    }

    private func response(
        _ path: String,
        method: String = "GET",
        query: [URLQueryItem] = [],
        token: String? = nil,
        body: Data? = nil
    ) async throws -> Data {
        guard let baseURL else { throw APIError.serverAddress }
        let endpoint = baseURL.appendingPathComponent("api/v1").appendingPathComponent(path)
        guard var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else {
            throw APIError.serverAddress
        }
        if !query.isEmpty {
            components.queryItems = query
            // Servers commonly parse a raw plus as a space in query strings.
            components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        guard let url = components.url else { throw APIError.serverAddress }
        var request = URLRequest(url: url, timeoutInterval: 75)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let data: Data
        let rawResponse: URLResponse
        do {
            (data, rawResponse) = try await transport(request)
            try Task.checkCancellation()
        } catch let error as URLError {
            if error.code == .cancelled { throw CancellationError() }
            throw APIError.transport(error)
        }
        guard let response = rawResponse as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard (200..<300).contains(response.statusCode) else {
            struct Rejection: Decodable { let message: String }
            let message = (try? JSONDecoder().decode(Rejection.self, from: data))?.message
            let fallback = response.statusCode == 403
                ? "У вашей роли нет доступа к этому действию."
                : "Запрос не выполнен. Код ответа: \(response.statusCode)."
            throw APIError.rejected(status: response.statusCode, message: message ?? fallback)
        }
        return data
    }

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            let iso = ISO8601DateFormatter()
            iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = iso.date(from: value) { return date }
            iso.formatOptions = [.withInternetDateTime]
            if let date = iso.date(from: value) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected ISO 8601 timestamp")
        }
        return decoder
    }
}
