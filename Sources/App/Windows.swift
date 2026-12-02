import AppKit
import AVFoundation
import SwiftUI

/// Borderless panel that sits on the desktop like a widget.
final class WidgetPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Hosting view that reacts to the very first click, even when the app is in the background.
final class WidgetHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class WidgetWindowController {
    static let shared = WidgetWindowController()

    private var panel: WidgetPanel?
    private let autosaveName = "WordWidgetPanelFrame"

    static var desktopLevel: NSWindow.Level {
        NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    }

    func sync() {
        let store = WordStore.shared
        guard store.showWidget else {
            panel?.orderOut(nil)
            return
        }
        let isNew = panel == nil
        let p = panel ?? makePanel()
        p.level = store.alwaysOnTop ? .floating : Self.desktopLevel

        let size = store.widgetSize.dimensions
        if p.frame.size != size {
            var frame = p.frame
            frame.origin.y += frame.height - size.height  // keep the top edge in place
            frame.size = size
            p.setFrame(frame, display: true, animate: !isNew && p.isVisible)
        }
        p.orderFront(nil)
    }

    // MARK: Dragging
    // SwiftUI content swallows the mouse, so `isMovableByWindowBackground` does nothing here.
    // Instead the widget's DragGesture calls these, and we move the window by the
    // distance the pointer has travelled in screen coordinates.

    private var dragStartMouse: NSPoint?
    private var dragStartOrigin: NSPoint?

    func dragChanged() {
        guard let p = panel else { return }
        let mouse = NSEvent.mouseLocation
        if dragStartMouse == nil {
            dragStartMouse = mouse
            dragStartOrigin = p.frame.origin
        }
        guard let startMouse = dragStartMouse, let startOrigin = dragStartOrigin else { return }
        p.setFrameOrigin(NSPoint(x: startOrigin.x + mouse.x - startMouse.x,
                                 y: startOrigin.y + mouse.y - startMouse.y))
    }

    func dragEnded() {
        dragStartMouse = nil
        dragStartOrigin = nil
        guard let p = panel else { return }
        // If it was dropped (almost) entirely off-screen, bring it back.
        let visible = NSScreen.screens.contains { $0.visibleFrame.intersection(p.frame).width > 40 }
        if !visible { resetPosition() }
        p.saveFrame(usingName: autosaveName)
    }

    func resetPosition() {
        guard let p = panel, let screen = NSScreen.main else { return }
        let size = p.frame.size
        let vf = screen.visibleFrame
        p.setFrameOrigin(NSPoint(x: vf.maxX - size.width - 28, y: vf.maxY - size.height - 28))
        p.saveFrame(usingName: autosaveName)
    }

    private func makePanel() -> WidgetPanel {
        let size = WordStore.shared.widgetSize.dimensions
        let p = WidgetPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.isMovableByWindowBackground = false
        p.acceptsMouseMovedEvents = true
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]

        let host = WidgetHostingView(rootView: WidgetView().environment(WordStore.shared))
        host.sizingOptions = []
        host.frame = NSRect(origin: .zero, size: size)
        host.autoresizingMask = [.width, .height]
        p.contentView = host

        if !p.setFrameUsingName(autosaveName), let screen = NSScreen.main {
            let vf = screen.visibleFrame
            p.setFrame(NSRect(x: vf.maxX - size.width - 28, y: vf.maxY - size.height - 28,
                              width: size.width, height: size.height), display: false)
        }
        p.setFrameAutosaveName(autosaveName)
        panel = p
        return p
    }
}

@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let host = NSHostingController(rootView: SettingsView().environment(WordStore.shared))
            let w = NSWindow(contentViewController: host)
            w.title = "Pengaturan Word Widget"
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            w.setContentSize(NSSize(width: 720, height: 540))
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

@MainActor
final class Speaker {
    static let shared = Speaker()
    private let synth = AVSpeechSynthesizer()

    func speak(_ text: String) {
        synth.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.42
        synth.speak(utterance)
    }
}

/// Agent apps have no visible menu bar, so make sure Cmd+C / Cmd+V work in text fields.
enum EditMenu {
    @MainActor
    static func installIfNeeded() {
        let main = NSApp.mainMenu ?? NSMenu()
        let hasPaste = main.items.contains { item in
            item.submenu?.items.contains { $0.action == #selector(NSText.paste(_:)) } ?? false
        }
        guard !hasPaste else { return }

        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let item = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
        item.submenu = edit
        main.addItem(item)
        NSApp.mainMenu = main
    }
}
