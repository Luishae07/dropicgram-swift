import Foundation

enum APIConfig {
    // Change this to your live tunnel URL
    static let base = "https://dose-introduces-hughes-workflow.trycloudflare.com"

    static var token: String? {
        get { UserDefaults.standard.string(forKey: "dropic_token") }
        set { UserDefaults.standard.set(newValue, forKey: "dropic_token") }
    }
    static var hasToken: Bool {
        (token ?? "").isEmpty == false
    }
    static func clearSession() {
        UserDefaults.standard.removeObject(forKey: "dropic_token")
    }
}

enum APIError: LocalizedError {
    case badStatus(Int, String)
    case decode(String)

    var errorDescription: String? {
        switch self {
        case .badStatus(_, let msg): return msg
        case .decode(let s): return "Decode error: \(s)"
        }
    }
}

struct API {
    static func request<T: Decodable>(
        _ path: String,
        method: String = "GET",
        body: Data? = nil,
        contentType: String = "application/json"
    ) async throws -> T {
        var req = URLRequest(url: URL(string: APIConfig.base + path)!)
        req.httpMethod = method
        req.setValue(contentType, forHTTPHeaderField: "Content-Type")
        if let token = APIConfig.token {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = body
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else {
            throw APIError.decode("no response")
        }
        guard (200..<300).contains(http.statusCode) else {
            let msg = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error
                ?? "HTTP \(http.statusCode)"
            throw APIError.badStatus(http.statusCode, msg)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    static func upload<T: Decodable>(_ path: String, form: [String: String], image: (data: Data, filename: String, mime: String)? = nil) async throws -> T {
        let boundary = "Boundary-\(UUID().uuidString)"
        var req = URLRequest(url: URL(string: APIConfig.base + path)!)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        if let token = APIConfig.token {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        var data = Data()
        for (k, v) in form {
            data.append("--\(boundary)\r\n".data(using: .utf8)!)
            data.append("Content-Disposition: form-data; name=\"\(k)\"\r\n\r\n".data(using: .utf8)!)
            data.append("\(v)\r\n".data(using: .utf8)!)
        }
        if let image {
            data.append("--\(boundary)\r\n".data(using: .utf8)!)
            data.append("Content-Disposition: form-data; name=\"image\"; filename=\"\(image.filename)\"\r\n".data(using: .utf8)!)
            data.append("Content-Type: \(image.mime)\r\n\r\n".data(using: .utf8)!)
            data.append(image.data)
            data.append("\r\n".data(using: .utf8)!)
        }
        data.append("--\(boundary)--\r\n".data(using: .utf8)!)
        req.httpBody = data

        let (rdata, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw APIError.decode("no response") }
        guard (200..<300).contains(http.statusCode) else {
            let msg = (try? JSONDecoder().decode(ErrorBody.self, from: rdata))?.error ?? "HTTP \(http.statusCode)"
            throw APIError.badStatus(http.statusCode, msg)
        }
        return try JSONDecoder().decode(T.self, from: rdata)
    }

    static func assetURL(_ p: String?) -> URL? {
        guard let p, !p.isEmpty else { return nil }
        if p.hasPrefix("http") { return URL(string: p) }
        return URL(string: APIConfig.base + p)
    }
}

struct ErrorBody: Decodable { let error: String? }
