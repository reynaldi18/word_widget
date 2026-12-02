import SwiftUI

struct WidgetView: View {
    @Environment(WordStore.self) private var store
    @State private var hovering = false

    var body: some View {
        let style = store.style
        let size = store.widgetSize
        ZStack {
            if style.theme == .system {
                VisualEffect(material: .popover)
            } else {
                style.fill
            }
            Group {
                if let card = store.current {
                    WidgetContent(card: card, size: size, style: style, hovering: hovering)
                        .id(card.key)
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "books.vertical").font(.title2)
                        Text("Pilih set kosakata di Pengaturan")
                            .font(.system(size: 12, design: .rounded))
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(.secondary)
                }
            }
            .padding(size == .small ? 14 : 18)
        }
        .frame(width: size.dimensions.width, height: size.dimensions.height)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        .modifier(SchemeModifier(scheme: style.scheme))
        .animation(.easeInOut(duration: 0.35), value: store.currentKey)
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .gesture(
            DragGesture(minimumDistance: 2, coordinateSpace: .global)
                .onChanged { _ in WidgetWindowController.shared.dragChanged() }
                .onEnded { _ in WidgetWindowController.shared.dragEnded() }
        )
        .onHover { hovering = $0 }
        .contextMenu { WidgetMenu() }
    }
}

private struct WidgetContent: View {
    @Environment(WordStore.self) private var store
    let card: Card
    let size: WidgetSize
    let style: WidgetStyle
    let hovering: Bool

    private var entry: WordEntry { card.entry }

    var body: some View {
        switch size {
        case .small: small
        case .medium: medium
        case .large: large
        }
    }

    // MARK: Layouts

    private var small: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(card.setEmoji).font(.system(size: 13))
                Spacer()
                controls
            }
            Spacer(minLength: 0)
            word
            if let phonetic = entry.phonetic {
                Text(phonetic).font(.system(size: 11, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            meaning(lines: 3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 5) {
            header
            Spacer(minLength: 0)
            word
            meta
            meaning(lines: 2)
            if let example = entry.example {
                exampleText(example, lines: 2)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 7) {
            header
            Spacer(minLength: 0)
            word
            meta
            meaning(lines: 3)
            if let definition = entry.definition {
                Text(definition)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
            if let example = entry.example {
                exampleText(example, lines: 3)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            Spacer(minLength: 0)
            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: Pieces

    private var header: some View {
        HStack(spacing: 6) {
            Text(card.setEmoji).font(.system(size: 12))
            Text(card.setName.uppercased())
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(0.6)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            controls
        }
    }

    private var controls: some View {
        HStack(spacing: 4) {
            IconButton("speaker.wave.2.fill", help: "Ucapkan") { Speaker.shared.speak(entry.word) }
            IconButton("arrow.right", help: "Kata berikutnya") { store.next() }
        }
        .opacity(hovering ? 1 : 0.55)
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Button {
                store.markLearned()
            } label: {
                Label("Hafal", systemImage: "checkmark")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(style.accent.opacity(0.22), in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .help("Tandai sudah hafal — kata ini tidak akan muncul lagi")

            let p = store.progress
            Text("\(p.learned)/\(p.total) dihafal")
                .font(.system(size: 10, design: .rounded))
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Spacer()
            IconButton("arrow.left", help: "Kata sebelumnya") { store.previous() }
                .disabled(!store.canGoBack)
        }
    }

    private var wordFontSize: CGFloat {
        let long = entry.word.count > 14
        switch size {
        case .small: return long ? 18 : 24
        case .medium: return long ? 24 : 30
        case .large: return long ? 28 : 34
        }
    }

    private var word: some View {
        Text(entry.word)
            .font(.system(size: wordFontSize, weight: .bold, design: .serif))
            .lineLimit(2)
            .minimumScaleFactor(0.5)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var meta: some View {
        HStack(spacing: 6) {
            if let phonetic = entry.phonetic { Text(phonetic) }
            if entry.phonetic != nil, entry.pos != nil { Text("·") }
            if let pos = entry.pos { Text(pos).italic() }
        }
        .font(.system(size: 12, design: .rounded))
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    private func meaning(lines: Int) -> some View {
        Text(entry.meaning)
            .font(.system(size: size == .small ? 13 : 15, weight: .semibold, design: .rounded))
            .foregroundStyle(style.accent)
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

struct IconButton: View {
    let systemName: String
    let help: String
    let action: () -> Void

    init(_ systemName: String, help: String, action: @escaping () -> Void) {
        self.systemName = systemName
        self.help = help
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10, weight: .bold))
                .frame(width: 24, height: 24)
                .background(Color.primary.opacity(0.09), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

/// Right-click menu on the widget.
struct WidgetMenu: View {
    @Environment(WordStore.self) private var store

    var body: some View {
        @Bindable var store = store
        Button("Ucapkan") {
            if let word = store.current?.entry.word { Speaker.shared.speak(word) }
        }
        Button("Kata berikutnya") { store.next() }
        Button("Kata sebelumnya") { store.previous() }.disabled(!store.canGoBack)
        Button("Tandai sudah hafal") { store.markLearned() }.disabled(store.current == nil)
        Divider()
        Picker("Ukuran", selection: $store.widgetSize) {
            ForEach(WidgetSize.allCases) { Text($0.label).tag($0) }
        }
        Picker("Warna latar", selection: $store.style.theme) {
            ForEach(WidgetTheme.allCases) { Text($0.label).tag($0) }
        }
        Toggle("Selalu di atas jendela lain", isOn: $store.alwaysOnTop)
        Button("Kembalikan posisi widget") { WidgetWindowController.shared.resetPosition() }
        Divider()
        Button("Pengaturan…") { SettingsWindowController.shared.show() }
        Button("Sembunyikan widget") { store.showWidget = false }
    }
}
