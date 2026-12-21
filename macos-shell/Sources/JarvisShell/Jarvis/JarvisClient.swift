import Foundation

/// OpenJarvis serveri bilan ishlash (`jarvis serve`, OpenAI'ga mos API).
enum JarvisClient {
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    static func complete(baseURL: String, model: String, apiKey: String,
                         messages: [[String: String]]) async throws -> String {
        guard let base = URL(string: baseURL.trimmingCharacters(in: .whitespacesAndNewlines)),
              base.scheme != nil else {
            throw Failure(message: "Server manzili noto'g'ri: \(baseURL)")
        }
        var modelName = model.trimmingCharacters(in: .whitespaces)
        if modelName.isEmpty { modelName = try await firstModel(base: base, apiKey: apiKey) }

        var request = URLRequest(url: base.appendingPathComponent("v1/chat/completions"))
        request.httpMethod = "POST"
        request.timeoutInterval = 180
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        authorize(&request, apiKey)
        let body: [String: Any] = ["model": modelName, "messages": messages, "stream": false]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        try check(response, data)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        if let choices = json?["choices"] as? [[String: Any]],
           let message = choices.first?["message"] as? [String: Any],
           let content = message["content"] as? String {
            return content.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        throw Failure(message: "Server javobini o'qib bo'lmadi.")
    }

    private static func firstModel(base: URL, apiKey: String) async throws -> String {
        var request = URLRequest(url: base.appendingPathComponent("v1/models"))
        request.timeoutInterval = 10
        authorize(&request, apiKey)
        let (data, response) = try await URLSession.shared.data(for: request)
        try check(response, data)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        if let list = json?["data"] as? [[String: Any]], let id = list.first?["id"] as? String {
            return id
        }
        throw Failure(message: "Serverda model topilmadi. Sozlamalarda model nomini kiriting.")
    }

    private static func authorize(_ request: inout URLRequest, _ apiKey: String) {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !key.isEmpty { request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
    }

    private static func check(_ response: URLResponse, _ data: Data) throws {
        guard let http = response as? HTTPURLResponse else { throw Failure(message: "Server javob bermadi.") }
        guard (200..<300).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8).map { String($0.prefix(300)) } ?? ""
            if http.statusCode == 401 { throw Failure(message: "Ruxsat yo'q (401). Sozlamalarda API kalitini kiriting.") }
            throw Failure(message: "Server xatosi \(http.statusCode). \(text)")
        }
    }
}
