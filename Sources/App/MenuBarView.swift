import SwiftUI

struct MenuBarView: View {
    @Environment(WordStore.self) private var store

    var body: some View {
        @Bindable var store = store
        VStack(alignment: .leading, spacing: 12) {
            if let card = store.current {
                CardDetail(card: card)
            } else {
                Text("Belum ada kata. Aktifkan set kosakata di Pengaturan.")
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Button {
                    if let word = store.current?.entry.word { Speaker.shared.speak(word) }
                } label: {
                    Label("Ucapkan", systemImage: "speaker.wave.2.fill")
                }
                Button {
                    store.markLearned()
                } label: {
                    Label("Hafal", systemImage: "checkmark")
                }
                .help("Tandai sudah hafal — kata ini tidak akan muncul lagi")
                Spacer()
                Button { store.previous() } label: { Image(systemName: "chevron.left") }
                    .disabled(!store.canGoBack)
                    .help("Kata sebelumnya")
                Button { store.next() } label: { Image(systemName: "chevron.right") }
                    .help("Kata berikutnya")
            }
            .controlSize(.small)
            .disabled(store.current == nil)

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Toggle("Tampilkan widget di desktop", isOn: $store.showWidget)
                Toggle("Tampilkan kata di menu bar", isOn: $store.showWordInMenuBar)
            }
            .toggleStyle(.switch)
            .controlSize(.small)

            Divider()

            HStack {
                let p = store.progress
                Text("\(p.learned)/\(p.total) kata dihafal")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Spacer()
                Button("Pengaturan…") { SettingsWindowController.shared.show() }
                Button("Keluar") { NSApp.terminate(nil) }
            }
            .controlSize(.small)
        }
        .padding(16)
        .frame(width: 340)
    }
}

struct CardDetail: View {
    let card: Card
    private var entry: WordEntry { card.entry }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(card.setEmoji)  \(card.setName.uppercased())")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(0.6)
                .foregroundStyle(.secondary)
            Text(entry.word)
                .font(.system(size: 28, weight: .bold, design: .serif))
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            HStack(spacing: 6) {
                if let phonetic = entry.phonetic { Text(phonetic) }
                if entry.phonetic != nil, entry.pos != nil { Text("·") }
                if let pos = entry.pos { Text(pos).italic() }
            }
            .font(.system(size: 12, design: .rounded))
            .foregroundStyle(.secondary)
            Text(entry.meaning)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.orange)
            if let definition = entry.definition {
                Text(definition)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let example = entry.example {
                Text("“\(example)”")
                    .font(.system(size: 13, design: .serif))
                    .italic()
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
