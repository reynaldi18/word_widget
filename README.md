# Word Widget (macOS)

Kosakata bahasa Inggris dengan arti Bahasa Indonesia, langsung di desktop Mac:
widget asli macOS, widget mengambang, dan ikon di menu bar.

## Pasang di Mac kamu (gratis)

Kamu build sendiri dengan Apple ID-mu, jadi **tidak perlu akun Apple Developer berbayar**.

**Yang dibutuhkan:**
- macOS 14 (Sonoma) atau lebih baru
- [Xcode](https://apps.apple.com/app/xcode/id497799835) dari App Store
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- Apple ID yang sudah ditambahkan di **Xcode → Settings → Accounts** (Apple ID biasa sudah cukup)

**Lalu jalankan:**

```bash
./build.sh --install
```

Skrip ini memilih team signing kamu secara otomatis (atau menanyakannya kalau ada beberapa),
build aplikasinya, menyalinnya ke `/Applications`, lalu menjalankannya.

Pilihan team disimpan di `.team-id` (tidak ikut ter-commit). Bisa juga diatur langsung:

```bash
TEAM_ID=ABCDE12345 ./build.sh --install
```

Kalau Xcode bilang bundle identifier sudah dipakai, ganti dengan milikmu sendiri:

```bash
BUNDLE_ID=com.namamu.wordwidget ./build.sh --install
```

## Menambah widget

Klik kanan di desktop → **Edit Widgets…** → cari **Word Widget** → seret ke desktop
atau Notification Center. Tersedia ukuran kecil, sedang, dan besar.

## Fitur

- Widget asli macOS: tersusun rapi dengan widget lain, dengan tombol "berikutnya" dan "hafal"
  langsung di widget. Tombol 🔊 membuka aplikasi untuk mengucapkan kata.
- Widget mengambang (opsional) dengan 6 tema, bisa digeser.
- Menu bar: kartu kata lengkap, tombol ucapkan, hafal, sebelumnya/berikutnya.
- Kata berganti otomatis (15 menit, 1 jam, 3 jam, atau harian).
- 8 set bawaan (220 kata): Everyday, Academic, Business, Phrasal Verbs, Idioms, Tech, Travel & Daily Life, Feelings & Personality. Bisa juga membuat set sendiri dan impor massal (`kata - arti | contoh`).

## Struktur

| Path | Isi |
| --- | --- |
| `Sources/Shared/` | Model dan `WordCore` (jadwal kata, dipakai aplikasi dan widget) |
| `Sources/App/` | Aplikasi menu bar, widget mengambang, pengaturan |
| `Sources/Widget/` | Ekstensi WidgetKit |
| `Resources/words.json` | Daftar kata bawaan; tambah set baru di sini |
| `project.yml` | Spesifikasi proyek XcodeGen |
| `build.sh` | Build, tanda tangan, dan instalasi |

Data bersama (kata sekarang, antrean, hafalan, set buatan sendiri) disimpan di
`~/Library/Group Containers/<TEAM_ID>.app.wordwidget/word-widget.json`.

## Membagikan file `.app` (bukan kode)

Tanpa akun Apple Developer berbayar, aplikasi tidak bisa dinotarisasi. Di Mac orang lain
akan muncul peringatan "developer tidak dapat diverifikasi". Mereka masih bisa membukanya
lewat **System Settings → Privacy & Security → Open Anyway**. Membagikan kode sumber
lalu build sendiri (seperti di atas) tidak punya masalah ini.

## Lisensi

[MIT](LICENSE) © 2026 Reynaldi Pamungkas
