import AppKit
import Foundation
import Observation
import ServiceManagement
import WidgetKit

/// App-side view model. Word data and the schedule live in `WordCore` (shared with the
/// WidgetKit extension); this class adds observation for SwiftUI plus the app-only
/// preferences for the floating desktop window and menu bar.
@MainActor
@Observable
final class WordStore {
    static let shared = WordStore()

    private enum Keys {
        static let size = "widgetSize"
        static let theme = "theme"
        static let showWidget = "showWidget"
        static let onTop = "alwaysOnTop"
        static let menuWord = "showWordInMenuBar"
        static let menuIcon = "showMenuBarIcon"
    }

    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var core = WordCore()
    @ObservationIgnored private var loaded = false
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var reloadTask: Task<Void, Never>?

    /// Bumped whenever `core` changes, so views reading through `core` refresh.
    private var tick = 0

    // MARK: App-only preferences

    var widgetSize: WidgetSize = .medium {
        didSet { defaults.set(widgetSize.rawValue, forKey: Keys.size); layoutChanged() }
    }
    var showWidget = true { didSet { defaults.set(showWidget, forKey: Keys.showWidget); layoutChanged() } }
    var alwaysOnTop = false { didSet { defaults.set(alwaysOnTop, forKey: Keys.onTop); layoutChanged() } }
    var showWordInMenuBar = false { didSet { defaults.set(showWordInMenuBar, forKey: Keys.menuWord) } }
    /// When false the menu bar icon is removed; reopening the app shows Settings instead.
    var showMenuBarIcon = true { didSet { defaults.set(showMenuBarIcon, forKey: Keys.menuIcon) } }

    private init() {
        migrateFromV1IfNeeded()
        widgetSize = WidgetSize(rawValue: defaults.string(forKey: Keys.size) ?? "") ?? .medium
        showWidget = defaults.object(forKey: Keys.showWidget) as? Bool ?? true
        alwaysOnTop = defaults.bool(forKey: Keys.onTop)
        showWordInMenuBar = defaults.bool(forKey: Keys.menuWord)
        showMenuBarIcon = defaults.object(forKey: Keys.menuIcon) as? Bool ?? true
        migrateFloatingThemeIfNeeded()
        if core.reconcile() { core.save() }
        loaded = true
    }

    /// The floating window used to keep its own theme in UserDefaults; carry it over once.
    private func migrateFloatingThemeIfNeeded() {
        guard core.state.style == nil else { return }
        var style = WidgetStyle()
        if let old = defaults.string(forKey: Keys.theme), old != "glass",
           let theme = WidgetTheme(rawValue: old) {
            style.theme = theme
        }
        core.style = style
        core.save()
        defaults.removeObject(forKey: Keys.theme)
    }

    // MARK: Look (shared with the native widget)

    var style: WidgetStyle {
        get { _ = tick; return core.style }
        set {
            core.style = newValue
            commit(reloadWidgets: false)
            scheduleWidgetReload()
        }
    }

    /// Dragging the color picker changes the style many times a second; refresh widgets once it settles.
    private func scheduleWidgetReload() {
        reloadTask?.cancel()
        reloadTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private func layoutChanged() {
        guard loaded else { return }
        WidgetWindowController.shared.sync()
    }

    /// Saves shared data, refreshes SwiftUI, and (for user actions) the native widgets.
    private func commit(reloadWidgets: Bool = true) {
        core.save()
        tick += 1
        if reloadWidgets { WidgetCenter.shared.reloadAllTimelines() }
    }

    // MARK: Shared data (read through `core`)

    var builtInSets: [WordSet] { _ = tick; return core.builtInSets }
    var customSets: [WordSet] { _ = tick; return core.customSets }
    var allSets: [WordSet] { _ = tick; return core.allSets }

    var enabledSetIDs: Set<String> {
        get { _ = tick; return core.enabledIDs }
        set {
            core.enabledIDs = newValue
            core.reconcile()
            commit()
        }
    }

    var learned: Set<String> { _ = tick; return Set(core.state.learned) }

    var interval: ChangeInterval {
        get { _ = tick; return core.state.interval }
        set {
            core.state.interval = newValue
            core.state.lastChange = Date()
            commit()
        }
    }

    var currentKey: String? { _ = tick; return core.state.currentKey }
    var current: Card? { _ = tick; return core.current }
    var progress: (learned: Int, total: Int) { _ = tick; return core.progress }
    var canGoBack: Bool { _ = tick; return !core.state.history.isEmpty }

    func card(for key: String) -> Card? { _ = tick; return core.card(for: key) }

    // MARK: Rotation & sync with the widget extension

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { _ in
            MainActor.assumeIsolated { WordStore.shared.checkRotation() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { WordStore.shared.checkRotation() }
        }
    }

    /// Picks up changes made by the widget (e.g. its "next" button) and advances
    /// the word when its time slot has passed.
    func checkRotation() {
        if WordCore.storedRevision != core.revision {
            core = WordCore()
            tick += 1
        }
        if core.reconcile() { commit(reloadWidgets: false) }
    }

    func next() {
        core.reconcile()
        core.next()
        commit()
    }

    func previous() {
        core.previous()
        commit()
    }

    func markLearned() {
        core.markLearned()
        commit()
    }

    func unlearn(_ key: String) {
        core.unlearn(key)
        commit()
    }

    func resetLearned() {
        core.setLearned([])
        commit()
    }

    // MARK: Custom sets

    @discardableResult
    func addCustomSet(name: String, emoji: String) -> String {
        let id = core.addCustomSet(name: name, emoji: emoji)
        commit()
        return id
    }

    func deleteCustomSet(_ id: String) {
        core.deleteCustomSet(id)
        core.reconcile()
        commit()
    }

    func addWord(_ entry: WordEntry, to setID: String) {
        core.addWord(entry, to: setID)
        core.reconcile()
        commit()
    }

    func removeWord(_ wordID: String, from setID: String) {
        core.removeWord(wordID, from: setID)
        core.reconcile()
        commit()
    }

    /// Parses lines like `word - arti | contoh kalimat`.
    @discardableResult
    func importWords(text: String, to setID: String) -> Int {
        var count = 0
        let separators = [" - ", " – ", " — ", " = ", "\t", " : ", ";"]
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmed
            guard !line.isEmpty else { continue }
            var main = line
            var example: String?
            if let bar = line.range(of: "|") {
                main = String(line[..<bar.lowerBound])
                example = String(line[bar.upperBound...]).nilIfEmpty
            }
            var word = main.trimmed
            var meaning = ""
            for sep in separators {
                if let r = main.range(of: sep) {
                    word = String(main[..<r.lowerBound]).trimmed
                    meaning = String(main[r.upperBound...]).trimmed
                    break
                }
            }
            guard !word.isEmpty else { continue }
            core.addWord(WordEntry(word: word, phonetic: nil, pos: nil, meaning: meaning,
                                   definition: nil, example: example), to: setID)
            count += 1
        }
        core.reconcile()
        commit()
        return count
    }

    // MARK: Launch at login

    func setLaunchAtLogin(_ on: Bool) throws {
        if on {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    // MARK: Migration from version 1 (data in standard UserDefaults)

    private func migrateFromV1IfNeeded() {
        guard !WordCore.hasSavedState else { return }
        if let ids = defaults.stringArray(forKey: "enabledSetIDs") { core.state.enabledSetIDs = ids }
        core.state.learned = defaults.stringArray(forKey: "learned") ?? []
        if let interval = ChangeInterval(rawValue: defaults.integer(forKey: "interval")) {
            core.state.interval = interval
        }
        core.state.currentKey = defaults.string(forKey: "currentKey")
        core.state.history = defaults.stringArray(forKey: "history") ?? []
        core.state.lastChange = defaults.object(forKey: "lastChange") as? Date ?? Date()

        let oldCustom = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Word Widget/custom-sets.json")
        if let data = try? Data(contentsOf: oldCustom),
           let sets = try? JSONDecoder().decode([WordSet].self, from: data) {
            core.customSets = sets
        }
        core.refreshQueue()
        core.save()
    }
}
