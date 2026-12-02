import ServiceManagement
import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralTab()
                .tabItem { Label("Umum", systemImage: "gearshape") }
            SetsTab()
                .tabItem { Label("Set Kosakata", systemImage: "books.vertical") }
            LearnedTab()
                .tabItem { Label("Sudah Hafal", systemImage: "checkmark.seal") }
        }
        .padding()
        .frame(minWidth: 680, minHeight: 500)
    }
}

// MARK: - General

private struct GeneralTab: View {
    @Environment(WordStore.self) private var store
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        @Bindable var store = store
        Form {
            Section("Widget macOS") {
                Label {
                    Text("Klik kanan di desktop → **Edit Widgets…** → cari **Word Widget**, lalu seret ke desktop atau Notification Center. Widget ini ikut tersusun rapi dengan widget lain.")
                } icon: {
                    Image(systemName: "square.grid.2x2")
                }
            }
            Section {
                ThemePicker()
            } header: {
                Text("Warna latar widget")
            } footer: {
                Text("Berlaku untuk widget macOS dan widget mengambang. Kalau widget di desktop terlihat pucat atau tanpa warna, pilih **System Settings → Desktop & Dock → Widget style → Full-color**.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Widget mengambang") {
                Toggle("Tampilkan widget mengambang", isOn: $store.showWidget)
                Picker("Ukuran", selection: $store.widgetSize) {
                    ForEach(WidgetSize.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Selalu di atas jendela lain", isOn: $store.alwaysOnTop)
                HStack {
                    Text("Geser widget ke mana saja. Klik kanan widget untuk menu cepat.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Kembalikan posisi") { WidgetWindowController.shared.resetPosition() }
                        .disabled(!store.showWidget)
                }
            }
            Section("Kata") {
                Picker("Ganti kata", selection: $store.interval) {
                    ForEach(ChangeInterval.allCases) { Text($0.label).tag($0) }
                }
            }
            Section {
                Toggle("Tampilkan ikon di menu bar", isOn: $store.showMenuBarIcon)
                Toggle("Tampilkan kata di menu bar", isOn: $store.showWordInMenuBar)
                    .disabled(!store.showMenuBarIcon)
            } header: {
                Text("Menu bar")
            } footer: {
                if !store.showMenuBarIcon {
                    Text("Ikon disembunyikan. Untuk membuka Pengaturan lagi, buka aplikasi Word Widget dari Launchpad atau Spotlight, atau klik widget-nya.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Section("Sistem") {
                Toggle("Buka otomatis saat login", isOn: Binding(
                    get: { launchAtLogin },
                    set: { on in
                        do {
                            try store.setLaunchAtLogin(on)
                            loginError = nil
                        } catch {
                            loginError = error.localizedDescription
                        }
                        launchAtLogin = SMAppService.mainApp.status == .enabled
                    }))
                if let loginError {
                    Text(loginError).font(.caption).foregroundStyle(.red)
                }
                HStack {
                    Text("Widget macOS tetap tampil walaupun aplikasi ditutup.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Keluar dari Word Widget") { NSApp.terminate(nil) }
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// Grid of background swatches, plus a color well for "Warna sendiri".
private struct ThemePicker: View {
    @Environment(WordStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 8)], spacing: 10) {
                ForEach(WidgetTheme.allCases) { theme in
                    swatchButton(theme)
                }
            }
            if store.style.theme == .custom {
                ColorPicker("Pilih warna", selection: Binding(
                    get: { store.style.custom.color },
                    set: { store.style.custom = RGBColor($0) }),
                    supportsOpacity: false)
            }
        }
        .padding(.vertical, 4)
    }

    private func swatchButton(_ theme: WidgetTheme) -> some View {
        let selected = store.style.theme == theme
        var preview = store.style
        preview.theme = theme
        return Button {
            store.style.theme = theme
        } label: {
            VStack(spacing: 5) {
                ZStack {
                    if theme == .system {
                        LinearGradient(colors: [Color(white: 0.93), Color(white: 0.30)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                    } else {
                        preview.fill
                    }
                    Text("Aa")
                        .font(.system(size: 13, weight: .bold, design: .serif))
                        .foregroundStyle(preview.accent)
                        .modifier(SchemeModifier(scheme: preview.scheme))
                }
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.15),
                                      lineWidth: selected ? 3 : 1))
                Text(theme.label)
                    .font(.caption2)
                    .lineLimit(1)
                    .foregroundStyle(selected ? .primary : .secondary)
            }
            .frame(width: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(theme.label)
    }
}

extension RGBColor {
    init(_ color: Color) {
        let ns = NSColor(color).usingColorSpace(.sRGB) ?? NSColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 1)
        self.init(r: Double(ns.redComponent), g: Double(ns.greenComponent), b: Double(ns.blueComponent))
    }
}

// MARK: - Word sets

private struct SetsTab: View {
    @Environment(WordStore.self) private var store
    @State private var selection: String?
    @State private var showingNewSet = false

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                List(selection: $selection) {
                    Section("Bawaan") {
                        ForEach(store.builtInSets) { SetRow(set: $0).tag($0.id) }
                    }
                    Section("Buatan sendiri") {
                        ForEach(store.customSets) { SetRow(set: $0).tag($0.id) }
                        if store.customSets.isEmpty {
                            Text("Belum ada").foregroundStyle(.secondary)
                        }
                    }
                }
                Divider()
                HStack {
                    Button {
                        showingNewSet = true
                    } label: {
                        Label("Set baru", systemImage: "plus")
                    }
                    .buttonStyle(.borderless)
                    Spacer()
                }
                .padding(8)
            }
            .frame(width: 260)

            Divider()

            Group {
                if let id = selection, let set = store.allSets.first(where: { $0.id == id }) {
                    SetDetail(set: set).id(set.id)
                } else {
                    ContentUnavailableView("Pilih set", systemImage: "books.vertical",
                                           description: Text("Centang set yang ingin muncul di widget."))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .sheet(isPresented: $showingNewSet) {
            NewSetSheet { selection = $0 }
        }
        .onAppear {
            if selection == nil { selection = store.builtInSets.first?.id }
        }
    }
}

private struct SetRow: View {
    @Environment(WordStore.self) private var store
    let set: WordSet

    var body: some View {
        HStack(spacing: 6) {
            Toggle("", isOn: Binding(
                get: { store.enabledSetIDs.contains(set.id) },
                set: { on in
                    if on { store.enabledSetIDs.insert(set.id) } else { store.enabledSetIDs.remove(set.id) }
                }))
            .labelsHidden()
            .toggleStyle(.checkbox)
            Text(set.emoji)
            Text(set.name).lineLimit(1)
            Spacer()
            Text("\(set.words.count)")
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }
}

private struct SetDetail: View {
    @Environment(WordStore.self) private var store
    let set: WordSet

    @State private var newWord = ""
    @State private var newMeaning = ""
    @State private var newExample = ""
    @State private var showingImport = false
    @State private var confirmDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text(set.emoji).font(.largeTitle)
                VStack(alignment: .leading) {
                    Text(set.name).font(.headline)
                    Text("\(set.words.count) kata").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if set.isCustom {
                    Button("Impor…") { showingImport = true }
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Image(systemName: "trash")
                    }
                    .help("Hapus set")
                }
            }
            .padding(12)

            Divider()

            if set.words.isEmpty {
                ContentUnavailableView("Set masih kosong", systemImage: "text.badge.plus",
                                       description: Text("Tambah kata di bawah, atau impor banyak sekaligus."))
            } else {
                List {
                    ForEach(set.words) { word in
                        WordRow(set: set, word: word)
                    }
                }
            }

            if set.isCustom {
                Divider()
                VStack(spacing: 8) {
                    HStack {
                        TextField("Kata (English)", text: $newWord)
                        TextField("Arti", text: $newMeaning)
                    }
                    HStack {
                        TextField("Contoh kalimat (opsional)", text: $newExample)
                        Button("Tambah", action: add)
                            .keyboardShortcut(.defaultAction)
                            .disabled(newWord.trimmed.isEmpty)
                    }
                }
                .textFieldStyle(.roundedBorder)
                .padding(10)
            }
        }
        .sheet(isPresented: $showingImport) { ImportSheet(setID: set.id) }
        .confirmationDialog("Hapus set “\(set.name)”?", isPresented: $confirmDelete) {
            Button("Hapus", role: .destructive) { store.deleteCustomSet(set.id) }
        } message: {
            Text("Semua kata di set ini ikut terhapus.")
        }
    }

    private func add() {
        let word = newWord.trimmed
        guard !word.isEmpty else { return }
        store.addWord(WordEntry(word: word, phonetic: nil, pos: nil, meaning: newMeaning.trimmed,
                                definition: nil, example: newExample.nilIfEmpty), to: set.id)
        newWord = ""
        newMeaning = ""
        newExample = ""
    }
}

private struct WordRow: View {
    @Environment(WordStore.self) private var store
    let set: WordSet
    let word: WordEntry

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(word.word).fontWeight(.semibold)
                if !word.meaning.isEmpty {
                    Text(word.meaning).font(.callout).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if store.learned.contains("\(set.id)|\(word.id)") {
                Image(systemName: "checkmark.seal.fill").foregroundStyle(.green).help("Sudah hafal")
            }
            Button {
                Speaker.shared.speak(word.word)
            } label: {
                Image(systemName: "speaker.wave.2")
            }
            .buttonStyle(.borderless)
            .help("Ucapkan")
            if set.isCustom {
                Button {
                    store.removeWord(word.id, from: set.id)
                } label: {
                    Image(systemName: "minus.circle")
                }
                .buttonStyle(.borderless)
                .help("Hapus kata")
            }
        }
    }
}

private struct NewSetSheet: View {
    @Environment(WordStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let onCreate: (String) -> Void

    @State private var name = ""
    @State private var emoji = "⭐️"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Set kosakata baru").font(.headline)
            HStack {
                TextField("Emoji", text: $emoji).frame(width: 60)
                TextField("Nama set, mis. Kosakata Kuliah", text: $name)
            }
            .textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button("Batal") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Buat") {
                    onCreate(store.addCustomSet(name: name, emoji: emoji))
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmed.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 420)
    }
}

private struct ImportSheet: View {
    @Environment(WordStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let setID: String

    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Impor kata").font(.headline)
            Text("Satu kata per baris:  kata - arti | contoh kalimat (opsional)\nContoh:  serendipity - kebetulan yang menyenangkan | Meeting you was pure serendipity.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            TextEditor(text: $text)
                .font(.system(.body, design: .monospaced))
                .frame(minHeight: 240)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
            HStack {
                Spacer()
                Button("Batal") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Impor (⌘↩)") {
                    store.importWords(text: text, to: setID)
                    dismiss()
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(text.trimmed.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 560)
    }
}

// MARK: - Learned

private struct LearnedTab: View {
    @Environment(WordStore.self) private var store

    var body: some View {
        let cards = store.learned.compactMap(store.card(for:))
            .sorted { $0.entry.word.lowercased() < $1.entry.word.lowercased() }
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(cards.count) kata sudah dihafal").font(.headline)
                Spacer()
                Button("Reset semua", role: .destructive) { store.resetLearned() }
                    .disabled(cards.isEmpty)
            }
            if cards.isEmpty {
                ContentUnavailableView(
                    "Belum ada", systemImage: "checkmark.seal",
                    description: Text("Tandai kata sebagai “hafal” dari widget atau menu bar. Kata yang sudah hafal tidak akan muncul lagi."))
            } else {
                List(cards) { card in
                    HStack {
                        Text(card.setEmoji)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(card.entry.word).fontWeight(.semibold)
                            Text(card.entry.meaning).font(.callout).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Kembalikan") { store.unlearn(card.key) }
                    }
                }
            }
        }
        .padding()
    }
}
