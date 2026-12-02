# Word Widget (macOS)

<p align="center">
  <img src="docs/linkedin-post.png" alt="Word Widget: English vocabulary widgets on the Mac desktop, each showing a word, its pronunciation and its Indonesian meaning in different background colors" width="600">
</p>

Learn English vocabulary right on your Mac desktop. Each word comes with its Indonesian
meaning, IPA pronunciation, an English definition, and an example sentence. It runs as a
native macOS widget, an optional floating widget, and a menu bar icon.

> The app's interface and the word meanings are in Indonesian (Bahasa Indonesia).

## Install on your Mac (free)

You build it yourself with your own Apple ID, so **no paid Apple Developer account is needed**.

**Requirements:**
- macOS 14 (Sonoma) or later
- [Xcode](https://apps.apple.com/app/xcode/id497799835) from the App Store
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- An Apple ID added in **Xcode → Settings → Accounts** (a regular, free Apple ID works)

**Then run:**

```bash
./build.sh --install
```

The script picks your signing team automatically (or asks if you have several), builds
the app, copies it to `/Applications`, and launches it.

Your team choice is saved in `.team-id` (not committed). You can also set it directly:

```bash
TEAM_ID=ABCDE12345 ./build.sh --install
```

If Xcode says the bundle identifier is already taken, use your own:

```bash
BUNDLE_ID=com.yourname.wordwidget ./build.sh --install
```

## Adding the widget

Right-click the desktop → **Edit Widgets…** → search for **Word Widget** → drag it onto
the desktop or into Notification Center. Small, medium, and large sizes are available.

## Features

- **Native macOS widget** that lines up with your other widgets, with "next" and "learned"
  buttons right on the widget. The 🔊 button opens the app to pronounce the word, and
  clicking the widget opens Settings.
- **Background colors**: 8 presets plus a custom color, shared by the native and floating widgets.
- **Floating widget** (optional) that you can drag anywhere on the desktop.
- **Menu bar** card with the full entry and buttons to speak, mark as learned, and go
  back or forward. The menu bar icon can be hidden.
- **Automatic word rotation** every 15 minutes, 1 hour, 3 hours, or daily.
- **8 built-in sets (220 words)**: Everyday, Academic, Business, Phrasal Verbs, Idioms,
  Tech, Travel & Daily Life, Feelings & Personality. You can also create your own sets
  and bulk-import words (`word - meaning | example sentence`).
- Words marked as learned stop appearing, and your progress is tracked.

## Project structure

| Path | Contents |
| --- | --- |
| `Sources/Shared/` | Models, widget style, and `WordCore` (the word schedule shared by the app and widget) |
| `Sources/App/` | Menu bar app, floating widget, and Settings |
| `Sources/Widget/` | WidgetKit extension |
| `Resources/words.json` | Built-in word sets; add new sets here |
| `project.yml` | XcodeGen project spec |
| `build.sh` | Build, sign, and install |

Shared data (current word, upcoming queue, learned words, custom sets, widget style) is
stored in `~/Library/Group Containers/<TEAM_ID>.app.wordwidget/word-widget.json`.

## Sharing the `.app` file (instead of the source)

Without a paid Apple Developer account the app can't be notarized, so other Macs will
show a "developer cannot be verified" warning. People can still open it via
**System Settings → Privacy & Security → Open Anyway**. Sharing the source code and
building it yourself (as above) avoids this.

## License

[MIT](LICENSE) © 2026 Reynaldi Pamungkas
