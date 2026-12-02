import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Timeline

struct WordEntryTL: TimelineEntry {
    let date: Date
    let card: Card?
    let progress: (learned: Int, total: Int)
    let style: WidgetStyle
}

struct WordProvider: TimelineProvider {
    func placeholder(in context: Context) -> WordEntryTL {
        WordEntryTL(date: Date(), card: WordProvider.sampleCard, progress: (0, 220), style: WidgetStyle())
    }

    func getSnapshot(in context: Context, completion: @escaping (WordEntryTL) -> Void) {
        let core = WordCore()
        if core.reconcile() { core.save() }
        completion(WordEntryTL(date: Date(), card: core.current ?? WordProvider.sampleCard,
                               progress: core.progress, style: core.style))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WordEntryTL>) -> Void) {
        let core = WordCore()
        if core.reconcile() { core.save() }
        let progress = core.progress
        let style = core.style
        var entries = core.upcoming(12).map { WordEntryTL(date: $0.date, card: $0.card, progress: progress, style: style) }
        if entries.isEmpty {
            entries = [WordEntryTL(date: Date(), card: nil, progress: progress, style: style)]
        }
        // After the last scheduled word, ask again so the queue gets advanced and saved.
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    static let sampleCard = Card(
        set: WordSet(id: "essentials", name: "Everyday Essentials", emoji: "🌱", words: []),
        entry: WordEntry(word: "resilient", phonetic: "/rɪˈzɪliənt/", pos: "adjective",
                         meaning: "tangguh; cepat bangkit",
                         definition: "Able to recover quickly from difficulties.",
                         example: "Kids are often more resilient than we think."))
}

// MARK: - Intents (buttons on the widget)

struct NextWordIntent: AppIntent {
    static var title: LocalizedStringResource = "Kata berikutnya"
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult {
        let core = WordCore()
        core.reconcile()
        core.next()
        core.save()
        return .result()
    }
}

struct MarkLearnedIntent: AppIntent {
    static var title: LocalizedStringResource = "Tandai sudah hafal"
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult {
        let core = WordCore()
        core.reconcile()
        core.markLearned()
        core.save()
        return .result()
    }
}

// MARK: - Views

struct WordWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: WordEntryTL

    var body: some View {
        Group {
            if let card = entry.card {
                switch family {
                case .systemSmall: small(card)
                case .systemLarge: large(card)
                default: medium(card)
                }
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "books.vertical").font(.title2)
                    Text("Pilih set kosakata di aplikasi Word Widget")
                        .font(.system(size: 12, design: .rounded))
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(.secondary)
            }
        }
        .modifier(SchemeModifier(scheme: entry.style.scheme))
        .containerBackground(for: .widget) {
            if entry.style.theme == .system {
                LinearGradient(colors: [Color.orange.opacity(0.10), Color.pink.opacity(0.06)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            } else {
                entry.style.fill
            }
        }
        .widgetURL(URL(string: "wordwidget://settings"))
    }

    private var accent: Color { renderingMode == .fullColor ? entry.style.accent : .primary }

    // MARK: Layouts

    private func small(_ card: Card) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(card.setEmoji).font(.system(size: 12))
                Spacer()
                nextButton
            }
            Spacer(minLength: 0)
            word(card, size: card.entry.word.count > 12 ? 18 : 23)
            if let phonetic = card.entry.phonetic {
                Text(phonetic).font(.system(size: 11, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            meaning(card, size: 13, lines: 3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func medium(_ card: Card) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            header(card)
            Spacer(minLength: 0)
            word(card, size: card.entry.word.count > 14 ? 22 : 28)
            meta(card)
            meaning(card, size: 14, lines: 2)
            if let example = card.entry.example {
                exampleText(example, lines: 1)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func large(_ card: Card) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            header(card)
            Spacer(minLength: 0)
            word(card, size: card.entry.word.count > 14 ? 26 : 34)
            meta(card)
            meaning(card, size: 16, lines: 3)
            if let definition = card.entry.definition {
                Text(definition)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
            if let example = card.entry.example {
                exampleText(example, lines: 3)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Button(intent: MarkLearnedIntent()) {
                    Label("Hafal", systemImage: "checkmark")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                }
                .tint(.orange)
                Text("\(entry.progress.learned)/\(entry.progress.total) dihafal")
                    .font(.system(size: 10, design: .rounded))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Spacer()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: Pieces

    private func header(_ card: Card) -> some View {
        HStack(spacing: 6) {
            Text(card.setEmoji).font(.system(size: 12))
            Text(card.setName.uppercased())
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(0.6)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            Link(destination: card.speakURL) { circleIcon("speaker.wave.2.fill") }
            nextButton
        }
    }

    private var nextButton: some View {
        Button(intent: NextWordIntent()) { circleIcon("arrow.right") }
            .buttonStyle(.plain)
    }

    private func circleIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 10, weight: .bold))
            .frame(width: 22, height: 22)
            .background(Color.primary.opacity(0.09), in: Circle())
    }

    private func word(_ card: Card, size: CGFloat) -> some View {
        Text(card.entry.word)
            .font(.system(size: size, weight: .bold, design: .serif))
            .lineLimit(2)
            .minimumScaleFactor(0.5)
    }

    private func meta(_ card: Card) -> some View {
        HStack(spacing: 6) {
            if let phonetic = card.entry.phonetic { Text(phonetic) }
            if card.entry.phonetic != nil, card.entry.pos != nil { Text("·") }
            if let pos = card.entry.pos { Text(pos).italic() }
        }
        .font(.system(size: 12, design: .rounded))
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    private func meaning(_ card: Card, size: CGFloat, lines: Int) -> some View {
        Text(card.entry.meaning)
            .font(.system(size: size, weight: .semibold, design: .rounded))
            .foregroundStyle(accent)
            .widgetAccentable()
            .lineLimit(lines)
    }

    private func exampleText(_ example: String, lines: Int) -> some View {
        Text("“\(example)”")
            .font(.system(size: 12, design: .serif))
            .italic()
            .foregroundStyle(.secondary)
            .lineLimit(lines)
    }
}

// MARK: - Widget

struct WordWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WordWidget", provider: WordProvider()) { entry in
            WordWidgetView(entry: entry)
        }
        .configurationDisplayName("Kata Bahasa Inggris")
        .description("Kosakata bahasa Inggris dengan arti Bahasa Indonesia, berganti otomatis.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct WordWidgetBundle: WidgetBundle {
    var body: some Widget {
        WordWidget()
    }
}
