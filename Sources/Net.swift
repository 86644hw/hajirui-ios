import Foundation

struct HttpResult {
    var status: Int
    var data: Data

    var text: String {
        String(data: data, encoding: .utf8) ?? "<\(data.count) bytes>"
    }

    var json: Any? {
        try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    }
}

enum NetError: LocalizedError {
    case invalidURL(String)
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL(let value): return "URL 无效：\(value)"
        case .transport(let value): return value
        }
    }
}

struct RequestSpec {
    var base: String
    var path: String
    var method: String = "POST"
    var headers: [String: String] = [:]
    var query: [String: String] = [:]
    var json: [String: Any]? = nil
    var asForm: Bool = false

    func makeURL() throws -> URL {
        let root = base.hasSuffix("/") ? String(base.dropLast()) : base
        let tail = path.hasPrefix("/") ? path : "/" + path
        guard let composed = URL(string: root + tail) else { throw NetError.invalidURL(root + tail) }
        guard var comps = URLComponents(url: composed, resolvingAgainstBaseURL: false) else {
            throw NetError.invalidURL(root + tail)
        }
        if !query.isEmpty {
            comps.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = comps.url else { throw NetError.invalidURL(base + path) }
        return url
    }
}

enum HttpClient {
    static func send(_ spec: RequestSpec) async throws -> HttpResult {
        var request = URLRequest(url: try spec.makeURL())
        request.httpMethod = spec.method
        request.timeoutInterval = 20
        for (key, value) in spec.headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        if let json = spec.json {
            if spec.asForm {
                var comps = URLComponents()
                comps.queryItems = json.map { URLQueryItem(name: $0.key, value: "\($0.value)") }
                request.httpBody = (comps.percentEncodedQuery ?? "").data(using: .utf8)
                request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            } else {
                request.httpBody = try JSONSerialization.data(withJSONObject: json, options: [])
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            return HttpResult(status: status, data: data)
        } catch {
            throw NetError.transport(error.localizedDescription)
        }
    }
}

enum JSONProbe {
    static func string(_ value: Any?) -> String? {
        switch value {
        case let text as String: return text
        case let number as NSNumber: return number.stringValue
        case let bool as Bool: return bool ? "true" : "false"
        default: return nil
        }
    }

    static func findValue(in any: Any, keys: [String], depth: Int = 0) -> Any? {
        guard depth < 8 else { return nil }
        if let dict = any as? [String: Any] {
            for key in keys {
                if let value = dict[key] { return value }
            }
            for (_, value) in dict {
                if let hit = findValue(in: value, keys: keys, depth: depth + 1) { return hit }
            }
            return nil
        }
        if let array = any as? [Any] {
            for item in array {
                if let hit = findValue(in: item, keys: keys, depth: depth + 1) { return hit }
            }
        }
        return nil
    }

    static func pretty(_ any: Any?) -> String {
        guard let any = any else { return "<空>" }
        if JSONSerialization.isValidJSONObject(any),
           let data = try? JSONSerialization.data(withJSONObject: any, options: [.prettyPrinted, .sortedKeys]),
           let text = String(data: data, encoding: .utf8) {
            return text
        }
        return "\(any)"
    }
}

enum Store {
    static var documentDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static func url(_ name: String) -> URL {
        documentDirectory.appendingPathComponent(name)
    }

    static func load<T: Decodable>(_ type: T.Type, name: String) -> T? {
        guard let data = try? Data(contentsOf: url(name)) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func save<T: Encodable>(_ value: T, name: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: url(name), options: .atomic)
    }

    static func remove(_ name: String) {
        try? FileManager.default.removeItem(at: url(name))
    }
}