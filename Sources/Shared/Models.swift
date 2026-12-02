import Foundation

struct WordEntry: Codable, Hashable, Identifiable {
    var word: String
    var phonetic: String?
    var pos: String?
    var meaning: String
    var definition: String?
    var example: String?

    var id: String { word.lowercased() }
}

struct WordSet: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var emoji: String
    var words: [WordEntry]

    var isCustom: Bool { id.hasPrefix("custom-") }
}

/// One word as shown on a widget, together with the set it came from.
struct Card: Hashable, Identifiable {
    let setID: String
    let setName: String
    let setEmoji: String
    let entry: WordEntry

    init(set: WordSet, entry: WordEntry) {
        setID = set.id
        setName = set.name
        setEmoji = set.emoji
        self.entry = entry
    }

    var key: String { "\(setID)|\(entry.id)" }
    var id: String { key }

    /// URL the app opens to pronounce this word.
    var speakURL: URL {
        var c = URLComponents()
        c.scheme = "wordwidget"
        c.host = "speak"
        c.queryItems = [URLQueryItem(name: "w", value: entry.word)]
        return c.url!
    }
}

enum ChangeInterval: Int, CaseIterable, Identifiable, Codable {
    case minutes15 = 900
    case hour1 = 3600
    case hours3 = 10800
    case daily = 86400

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .minutes15: return "Setiap 15 menit"
        case .hour1: return "Setiap 1 jam"
        case .hours3: return "Setiap 3 jam"
        case .daily: return "Setiap hari"
        }
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilIfEmpty: String? { trimmed.isEmpty ? nil : trimmed }
}
