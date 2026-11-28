import Foundation

/// Folds a Responses stream, one `data:` line at a time, into the reply text and the completed
/// response. Each event's JSON sits on one `data:` line, so blank lines and `event:` lines are skipped.
struct StreamFold {
    var text = ""
    var completed: [String: Any]?
    var failed: String?
    var firstToken = false

    /// Takes one line; returns true for the stream's first text delta.
    mutating func feed(_ line: String) -> Bool {
        guard line.hasPrefix("data:") else { return false }
        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
        guard payload != "[DONE]", let event = (try? JSONSerialization.jsonObject(with: Data(payload.utf8))) as? [String: Any],
              let type = event["type"] as? String else { return false }
        switch type {
        case "response.output_text.delta":
            text += event["delta"] as? String ?? ""
            if !firstToken {
                firstToken = true
                return true
            }
        case "response.completed":
            completed = event["response"] as? [String: Any]
        case "response.failed", "response.incomplete", "error":
            failed = type
        default:
            break
        }
        return false
    }

    var model: String? { completed?["model"] as? String }
    private var usage: [String: Any]? { completed?["usage"] as? [String: Any] }
    var inputTokens: Int? { usage?["input_tokens"] as? Int }
    var cachedTokens: Int? { (usage?["input_tokens_details"] as? [String: Any])?["cached_tokens"] as? Int }
    var outputTokens: Int? { usage?["output_tokens"] as? Int }
}

struct CallReport {
    var status: Int
    var fold = StreamFold()
    var msFirstToken: Int?
    var msTotal = 0
    var error: String?
}

enum Responses {
    /// One streamed call with `store: false`, as Sign in with ChatGPT requires.
    static func call(token: String, instructions: String, input: String) async -> CallReport {
        var request = URLRequest(url: URL(string: "\(SIWC.api)/responses")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "authorization")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        let body: [String: Any] = [
            "model": SIWC.model,
            "instructions": instructions,
            "input": [["role": "user", "content": input]],
            "store": false,
            "stream": true,
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        let start = Date()
        let ms = { Int(Date().timeIntervalSince(start) * 1000) }
        do {
            let (bytes, response) = try await URLSession.shared.bytes(for: request)
            var report = CallReport(status: (response as? HTTPURLResponse)?.statusCode ?? 0)
            if report.status != 200 {
                var text = ""
                for try await line in bytes.lines {
                    text += line
                    if text.count > 600 { break }
                }
                report.error = String(text.prefix(600))
                report.msTotal = ms()
                return report
            }
            for try await line in bytes.lines {
                if report.fold.feed(line) { report.msFirstToken = ms() }
            }
            report.msTotal = ms()
            if report.fold.completed == nil { report.error = report.fold.failed ?? "the stream ended without response.completed" }
            return report
        } catch {
            return CallReport(status: 0, msTotal: ms(), error: "\(error)")
        }
    }
}
