import Foundation
import MacmojiCore
import MacmojiUI

final class JevRequest: SuggestionRequest {
    fileprivate var task: URLSessionDataTask?
    fileprivate var isCancelled = false

    func cancel() {
        isCancelled = true
        task?.cancel()
    }
}

final class JevSearch: SuggestionProvider {
    private struct Category {
        let key: String
        let title: String
        let emojis: [Emoji]
    }

    private let endpoint = URL(string: "https://api.typesafe.ai/v1/systemone")!
    private let model = "jev-latest"
    private let maxSuggestions = 18
    private let maxCategories = 3
    private let categoryConfidenceTarget = 0.8
    private let categories: [Category]
    private var cache: [String: [String]] = [:]

    var isAvailable: Bool { Settings.shared.hasJevKey }

    init(store: EmojiStore) {
        let browse = store.results(for: "")
        categories = browse.sections.filter { $0.title != EmojiStore.recentSectionTitle }.enumerated().map { index, section in
            Category(key: "c\(index)", title: section.title, emojis: Array(browse.emojis[section.indices]))
        }
    }

    func suggestions(for phrase: String, completion: @escaping ([String]) -> Void) -> SuggestionRequest? {
        guard let apiKey = Settings.shared.jevKey else { return nil }
        if let cached = cache[phrase] {
            DispatchQueue.main.async { completion(cached) }
            return nil
        }

        let request = JevRequest()
        post(apiKey: apiKey, state: phrase, questions: ["category": categoryQuestion()], into: request) { [weak self] answers in
            guard let self else { return }
            let likely = self.likelyCategories(from: answers["category"])
            guard !likely.isEmpty else { return completion([]) }

            let questions = Dictionary(uniqueKeysWithValues: likely.map { ($0.category.key, self.emojiQuestion(for: $0.category)) })
            self.post(apiKey: apiKey, state: phrase, questions: questions, into: request) { [weak self] answers in
                guard let self else { return }
                let ranked = self.rank(likely, answers: answers)
                self.cache[phrase] = ranked
                completion(ranked)
            }
        }
        return request
    }

    private func categoryQuestion() -> [String: Any] {
        [
            "type": "choice",
            "instructions": "Someone is searching for an emoji. Pick the emoji category that best fits what they describe.",
            "criteria": Dictionary(uniqueKeysWithValues: categories.map { category in
                let examples = category.emojis.prefix(12).map(\.name).joined(separator: ", ")
                return (category.key, "\(category.title), for example: \(examples)")
            })
        ]
    }

    private func emojiQuestion(for category: Category) -> [String: Any] {
        [
            "type": "choice",
            "instructions": "Someone is searching for an emoji. Pick the emoji that best matches what they describe.",
            "criteria": Dictionary(category.emojis.compactMap { emoji in
                emoji.aliases.first.map { ($0, "\(emoji.character) \(emoji.name) (\(emoji.tags.joined(separator: ", ")))") }
            }, uniquingKeysWith: { first, _ in first })
        ]
    }

    private func likelyCategories(from answer: [String: Any]?) -> [(category: Category, probability: Double)] {
        let probabilities = Self.probabilities(in: answer)
        var cumulative = 0.0
        var chosen: [(category: Category, probability: Double)] = []
        for (key, probability) in probabilities.sorted(by: { $0.value > $1.value }) {
            guard chosen.count < maxCategories, cumulative < categoryConfidenceTarget,
                  let category = categories.first(where: { $0.key == key }) else { break }
            chosen.append((category, probability))
            cumulative += probability
        }
        return chosen
    }

    private func rank(_ categories: [(category: Category, probability: Double)], answers: [String: [String: Any]]) -> [String] {
        var scored: [(emoji: String, score: Double)] = []
        for (category, categoryProbability) in categories {
            let byAlias = Dictionary(category.emojis.compactMap { emoji in emoji.aliases.first.map { ($0, emoji.character) } }, uniquingKeysWith: { first, _ in first })
            for (alias, probability) in Self.probabilities(in: answers[category.key]) {
                if let character = byAlias[alias] { scored.append((character, categoryProbability * probability)) }
            }
        }
        return scored.sorted { $0.score > $1.score }.prefix(maxSuggestions).map(\.emoji)
    }

    private static func probabilities(in answer: [String: Any]?) -> [String: Double] {
        guard let answer else { return [:] }
        if let probabilities = answer["probabilities"] as? [String: Any] {
            let parsed = probabilities.compactMapValues { ($0 as? NSNumber)?.doubleValue }
            if !parsed.isEmpty { return parsed }
        }
        guard let choice = answer["choice"] as? String else { return [:] }
        return [choice: (answer["confidence"] as? NSNumber)?.doubleValue ?? 1]
    }

    private func post(apiKey: String, state: String, questions: [String: Any], into request: JevRequest, completion: @escaping ([String: [String: Any]]) -> Void) {
        guard !request.isCancelled,
              let body = try? JSONSerialization.data(withJSONObject: ["model": model, "state": state, "questions": questions]) else { return }

        var urlRequest = URLRequest(url: endpoint, timeoutInterval: 10)
        urlRequest.httpMethod = "POST"
        urlRequest.httpBody = body
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        request.task = URLSession.shared.dataTask(with: urlRequest) { data, _, _ in
            let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            let answers = json?["answers"] as? [String: [String: Any]] ?? [:]
            DispatchQueue.main.async {
                guard !request.isCancelled else { return }
                completion(answers)
            }
        }
        request.task?.resume()
    }
}
