import Foundation

/// The word schedule shared by the app and the WidgetKit extension.
///
/// Everything lives in one JSON file in the App Group container, so both processes
/// (the non-sandboxed app and the sandboxed widget) see the same current word, upcoming
/// words, learned words and custom sets. Each process creates a `WordCore`, mutates it,
/// then calls `save()`.
///
/// Schedule model: `currentKey` was shown at `lastChange`; `queue[k]` is shown at
/// `changeDate(k + 1)`. The widget turns that into timeline entries, and whoever runs
/// next calls `reconcile()` to catch up on slots that have passed.
final class WordCore {
    /// "<TEAM_ID>.app.wordwidget", filled into Info.plist at build time from DEVELOPMENT_TEAM.
    static let appGroup: String =
        Bundle.main.object(forInfoDictionaryKey: "WordWidgetAppGroup") as? String ?? "app.wordwidget"
    static let queueLength = 24

    struct State: Codable {
        var enabledSetIDs: [String]?          // nil = all built-in sets
        var learned: [String] = []
        var interval: ChangeInterval = .hour1
        var currentKey: String?
        var lastChange: Date = .distantPast
        var history: [String] = []
        var queue: [String] = []
        var style: WidgetStyle?               // nil = default look (optional so older files still decode)
        var knownBuiltInIDs: [String]?        // built-in sets that existed last time we looked
    }

    /// Sets that shipped before `knownBuiltInIDs` was tracked.
    private static let originalBuiltInIDs = ["essentials", "academic", "business", "phrasal", "idioms", "tech"]

    /// Switches on built-in sets added by an app update, so they don't stay hidden for people
    /// who already chose their sets. Sets the user turned off stay off. Returns true if it changed anything.
    @discardableResult
    private func enableNewBuiltInSets() -> Bool {
        let all = builtInSets.map(\.id)
        let known = Set(state.knownBuiltInIDs ?? WordCore.originalBuiltInIDs)
        let added = all.filter { !known.contains($0) }
        guard !added.isEmpty || state.knownBuiltInIDs == nil else { return false }
        if var enabled = state.enabledSetIDs {   // nil already means "all built-in sets"
            enabled.append(contentsOf: added.filter { !enabled.contains($0) })
            state.enabledSetIDs = enabled
        }
        state.knownBuiltInIDs = all
        return true
    }

    var style: WidgetStyle {
        get { state.style ?? WidgetStyle() }
        set { state.style = newValue }
    }

    private struct Stored: Codable {
        var revision: Int
        var state: State
        var customSets: [WordSet]
    }

    static let fileURL: URL = {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Word Widget", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("word-widget.json")
    }()

    let builtInSets: [WordSet]
    var customSets: [WordSet]
    var state: State
    /// Revision of the file this instance was loaded from / last saved to.
    private(set) var revision: Int

    init() {
        builtInSets = WordCore.loadBuiltIn()
        let stored = WordCore.readFile()
        customSets = stored?.customSets ?? []
        state = stored?.state ?? State()
        revision = stored?.revision ?? 0
    }

    private static func readFile() -> Stored? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(Stored.self, from: data)
    }

    static var hasSavedState: Bool { FileManager.default.fileExists(atPath: fileURL.path) }

    /// Increments on every save, so other processes can tell something changed.
    static var storedRevision: Int { readFile()?.revision ?? 0 }

    func save() {
        revision = max(revision, WordCore.storedRevision) + 1
        let stored = Stored(revision: revision, state: state, customSets: customSets)
        if let data = try? JSONEncoder().encode(stored) {
            try? data.write(to: WordCore.fileURL, options: .atomic)
        }
    }

    private static func loadBuiltIn() -> [WordSet] {
        guard let url = Bundle.main.url(forResource: "words", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let sets = try? JSONDecoder().decode([WordSet].self, from: data) else { return [] }
        return sets
    }

    // MARK: - Lookup

    var allSets: [WordSet] { builtInSets + customSets }

    var enabledIDs: Set<String> {
        get { Set(state.enabledSetIDs ?? builtInSets.map(\.id)) }
        set {
            state.enabledSetIDs = Array(newValue)
            refreshQueue()
        }
    }

    func card(for key: String) -> Card? {
        let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
        guard parts.count == 2,
              let set = allSets.first(where: { $0.id == parts[0] }),
              let entry = set.words.first(where: { $0.id == parts[1] }) else { return nil }
        return Card(set: set, entry: entry)
    }

    var current: Card? { state.currentKey.flatMap(card(for:)) }

    private var enabledCards: [Card] {
        let ids = enabledIDs
        return allSets.filter { ids.contains($0.id) }
            .flatMap { set in set.words.map { Card(set: set, entry: $0) } }
    }

    /// Keys that may be shown: enabled sets minus learned words
    /// (falls back to all enabled words once everything is learned).
    var poolKeys: [String] {
        let cards = enabledCards.map(\.key)
        let learned = Set(state.learned)
        let fresh = cards.filter { !learned.contains($0) }
        return fresh.isEmpty ? cards : fresh
    }

    var progress: (learned: Int, total: Int) {
        let cards = enabledCards.map(\.key)
        let learned = Set(state.learned)
        return (cards.filter { learned.contains($0) }.count, cards.count)
    }

    // MARK: - Schedule

    /// When the k-th word after the current one is due (k ≥ 1).
    func changeDate(_ k: Int) -> Date {
        if state.interval == .daily {
            let start = Calendar.current.startOfDay(for: state.lastChange)
            return Calendar.current.date(byAdding: .day, value: k, to: start) ?? start
        }
        return state.lastChange.addingTimeInterval(Double(k * state.interval.rawValue))
    }

    /// The current word plus upcoming ones with the time each becomes visible.
    func upcoming(_ count: Int, now: Date = Date()) -> [(date: Date, card: Card)] {
        var result: [(Date, Card)] = []
        if let current { result.append((now, current)) }
        for (i, key) in state.queue.prefix(max(0, count - 1)).enumerated() {
            if let card = card(for: key) { result.append((changeDate(i + 1), card)) }
        }
        return result
    }

    /// Catches up on slots that passed while nobody was running. Returns true if anything changed.
    @discardableResult
    func reconcile(now: Date = Date()) -> Bool {
        var changed = enableNewBuiltInSets()
        let pool = Set(poolKeys)
        if state.currentKey == nil || !pool.contains(state.currentKey!) || card(for: state.currentKey!) == nil {
            if pool.isEmpty {
                if state.currentKey != nil { state.currentKey = nil; changed = true }
                return changed
            }
            advance()
            state.lastChange = now
            return true
        }
        var steps = 0
        while changeDate(1) <= now && steps < 500 {
            state.lastChange = changeDate(1)
            advance()
            steps += 1
            changed = true
        }
        // Far behind (e.g. Mac was off for days): jump the schedule to now.
        if steps >= 500 { state.lastChange = now }
        if refreshQueue() { changed = true }
        return changed
    }

    func next(now: Date = Date()) {
        advance()
        state.lastChange = now
    }

    func previous(now: Date = Date()) {
        while let last = state.history.popLast() {
            if card(for: last) != nil {
                if let current = state.currentKey { state.queue.insert(current, at: 0) }
                state.currentKey = last
                state.lastChange = now
                refreshQueue()
                return
            }
        }
    }

    func markLearned(now: Date = Date()) {
        guard let key = state.currentKey else { return }
        if !state.learned.contains(key) { state.learned.append(key) }
        next(now: now)
    }

    func unlearn(_ key: String) {
        state.learned.removeAll { $0 == key }
        refreshQueue()
    }

    func setLearned(_ keys: [String]) {
        state.learned = keys
        refreshQueue()
    }

    /// Moves to the next valid word in the queue.
    private func advance() {
        refreshQueue()
        if let current = state.currentKey {
            state.history.append(current)
            if state.history.count > 100 { state.history.removeFirst(state.history.count - 100) }
        }
        if state.queue.isEmpty {
            state.currentKey = poolKeys.randomElement()
        } else {
            state.currentKey = state.queue.removeFirst()
        }
        refreshQueue()
    }

    /// Drops queued words that are no longer valid and tops the queue up. Returns true if it changed.
    @discardableResult
    func refreshQueue() -> Bool {
        let before = state.queue
        let poolList = poolKeys
        let pool = Set(poolList)
        state.queue = state.queue.filter { pool.contains($0) }
        guard !poolList.isEmpty else { return before != state.queue }

        let recent = Set(state.history.suffix(max(0, min(poolList.count - 1, 40))))
        var used = Set(state.queue)
        if let current = state.currentKey { used.insert(current) }
        var candidates = poolList.filter { !used.contains($0) && !recent.contains($0) }.shuffled()
        while state.queue.count < WordCore.queueLength {
            if candidates.isEmpty {
                // Small pool: allow repeats, but never the same word twice in a row.
                let last = state.queue.last ?? state.currentKey
                candidates = poolList.filter { $0 != last }.shuffled()
                if candidates.isEmpty { break }
            }
            state.queue.append(candidates.removeFirst())
        }
        return before != state.queue
    }

    // MARK: - Custom sets

    func addCustomSet(name: String, emoji: String) -> String {
        let id = "custom-" + UUID().uuidString
        customSets.append(WordSet(id: id, name: name.trimmed, emoji: emoji.nilIfEmpty ?? "⭐️", words: []))
        var ids = enabledIDs
        ids.insert(id)
        enabledIDs = ids
        return id
    }

    func deleteCustomSet(_ id: String) {
        customSets.removeAll { $0.id == id }
        state.learned.removeAll { $0.hasPrefix(id + "|") }
        var ids = enabledIDs
        ids.remove(id)
        enabledIDs = ids
    }

    func addWord(_ entry: WordEntry, to setID: String) {
        guard let index = customSets.firstIndex(where: { $0.id == setID }) else { return }
        customSets[index].words.removeAll { $0.id == entry.id }
        customSets[index].words.append(entry)
        refreshQueue()
    }

    func removeWord(_ wordID: String, from setID: String) {
        guard let index = customSets.firstIndex(where: { $0.id == setID }) else { return }
        customSets[index].words.removeAll { $0.id == wordID }
        state.learned.removeAll { $0 == "\(setID)|\(wordID)" }
        refreshQueue()
    }
}
