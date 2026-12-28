import Foundation

/// One attempt to learn the answer: token, request, at most two more tries while Apple has no record
/// yet. Whatever fails is left for the next launch, which makes a new token.
struct AppleAdsResolver {
    /// Apple: retry a 404 "at intervals of 5 seconds, with a maximum of three attempts".
    static let attempts = 3
    static let retryDelay: TimeInterval = 5

    let isAnswered: () async -> Bool
    let token: () throws -> String
    /// Status code and body.
    let send: (String) async throws -> (Int, Data)
    let sleep: (TimeInterval) async -> Void
    let report: (AppleAdsAnswer) -> Void

    func resolve() async {
        if await isAnswered() { return }
        let token: String
        do {
            token = try self.token()
        } catch {
            log("no token on this launch: \(error)")
            return
        }
        for attempt in 1...Self.attempts {
            guard let (status, body) = try? await send(token) else {
                log("Apple could not be reached; next launch will ask again")
                return
            }
            switch status {
            case 200:
                accept(body)
                return
            case 404 where attempt < Self.attempts:
                await sleep(Self.retryDelay)
            default:
                log("Apple answered \(status); next launch will ask again")
                return
            }
        }
    }

    private func accept(_ body: Data) {
        guard let answer = AppleAdsAnswer(json: body) else {
            log("Apple's answer was not readable; next launch will ask again")
            return
        }
        if answer.isSample {
            log("Apple's test answer (a development build); ignored")
            return
        }
        report(answer)
    }

    private func log(_ message: String) {
        NSLog("[Amply] Apple Ads: %@", message)
    }
}

enum AppleAdsRequest {
    static let url = URL(string: "https://api-adservices.apple.com/api/v1/")!

    static func make(token: String) -> URLRequest {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("text/plain", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(token.utf8)
        return request
    }

    /// `URLSession.data(for:)` needs iOS 15.
    static func send(token: String) async throws -> (Int, Data) {
        try await withCheckedThrowingContinuation { continuation in
            URLSession.shared.dataTask(with: make(token: token)) { data, response, error in
                if let http = response as? HTTPURLResponse {
                    continuation.resume(returning: (http.statusCode, data ?? Data()))
                } else {
                    continuation.resume(throwing: error ?? URLError(.badServerResponse))
                }
            }.resume()
        }
    }
}
