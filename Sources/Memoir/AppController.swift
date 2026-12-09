import AppKit
import Carbon.HIToolbox
import ServiceManagement
import SwiftUI

/// Borderless panel that can take keyboard focus without activating the app,
/// so the app you were in stays frontmost (and receives the paste).
final class GlassPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class AppController: NSObject, NSApplicationDelegate {
    static let panelSize = NSSize(width: 640, height: 460)

    private let store = HistoryStore()
    private var monitor: ClipboardMonitor?
    private var hotKey: HotKey?
    private var statusItem: NSStatusItem!
    private var panel: GlassPanel!
    private var keyMonitor: Any?
    private var lastHide = Date.distantPast
    private var glassView: NSView?

    private var theme: GlassTheme {
        get { GlassTheme(rawValue: UserDefaults.standard.string(forKey: "theme") ?? "") ?? .aurora }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "theme") }
    }

    private var appearance: PanelAppearance {
        get { PanelAppearance(rawValue: UserDefaults.standard.string(forKey: "appearance") ?? "") ?? .system }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "appearance") }
    }

    private var autoPaste: Bool {
        get { UserDefaults.standard.bool(forKey: "autoPaste") }
        set { UserDefaults.standard.set(newValue, forKey: "autoPaste") }
    }

    // MARK: Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildPanel()
        buildStatusItem()

        monitor = ClipboardMonitor { [weak self] text in self?.store.record(text) }
        monitor?.start()

        enableLaunchAtLoginOnFirstRun()

        hotKey = HotKey(keyCode: kVK_ANSI_V, modifiers: cmdKey | shiftKey) { [weak self] in
            self?.togglePanel(fromMenuBar: false)
        }
    }

    // MARK: Panel

    private func buildPanel() {
        let panel = GlassPanel(
            contentRect: NSRect(origin: .zero, size: Self.panelSize),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

        let root = HistoryView(store: store) { [weak self] item in self?.choose(item) }
        let hosting = NSHostingView(rootView: root)
        hosting.frame = NSRect(origin: .zero, size: Self.panelSize)
        hosting.sizingOptions = [] // fixed-size panel
        if #available(macOS 26.0, *) {
            // Native Liquid Glass: follows the system Liquid Glass setting and Reduce Transparency.
            let glass = NSGlassEffectView(frame: hosting.frame)
            glass.cornerRadius = 22
            glass.style = .regular
            glass.contentView = hosting
            panel.contentView = glass
            glassView = glass
            store.nativeGlass = true
        } else {
            panel.contentView = hosting
        }

        NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.hidePanel() }
        }
        self.panel = panel
        applyLook()
    }

    /// Applies theme, appearance and the current system Liquid Glass level.
    private func applyLook() {
        let level = GlassLevel.current()
        store.glassLevel = level
        store.theme = theme
        panel.appearance = appearance.nsAppearance
        if #available(macOS 26.0, *), let glass = glassView as? NSGlassEffectView {
            glass.tintColor = theme.glassTint?.withAlphaComponent(0.06 + 0.30 * level)
        }
    }

    private func enableLaunchAtLoginOnFirstRun() {
        let key = "didEnableLaunchAtLogin"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        do {
            if SMAppService.mainApp.status != .enabled { try SMAppService.mainApp.register() }
            UserDefaults.standard.set(true, forKey: key)
        } catch {
            NSLog("Memoir: launch at login failed: \(error)")
        }
    }

    private func togglePanel(fromMenuBar: Bool) {
        if panel.isVisible { hidePanel(); return }
        // Clicking the menu bar icon while open first hides the panel (it loses focus); don't reopen it.
        if fromMenuBar, Date().timeIntervalSince(lastHide) < 0.3 { return }
        showPanel(fromMenuBar: fromMenuBar)
    }

    private func showPanel(fromMenuBar: Bool) {
        store.autoPasteActive = autoPaste && Paster.isTrusted
        store.prepareForShow()
        applyLook() // picks up Liquid Glass level changes made in System Settings
        panel.setFrameOrigin(panelOrigin(fromMenuBar: fromMenuBar))
        panel.makeKeyAndOrderFront(nil)
        panel.invalidateShadow()
        installKeyMonitor()
    }

    private func hidePanel() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        lastHide = Date()
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    private func panelOrigin(fromMenuBar: Bool) -> NSPoint {
        let size = Self.panelSize
        if fromMenuBar, let buttonWindow = statusItem.button?.window {
            let anchor = buttonWindow.frame
            let screen = buttonWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
            let x = min(max(anchor.midX - size.width / 2, screen.minX + 8), screen.maxX - size.width - 8)
            return NSPoint(x: x, y: anchor.minY - size.height - 6)
        }
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        let frame = screen?.visibleFrame ?? .zero
        return NSPoint(x: frame.midX - size.width / 2, y: frame.minY + frame.height * 0.62 - size.height / 2)
    }

    private func choose(_ item: ClipItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(item.content, forType: .string)
        hidePanel()
        if autoPaste && Paster.isTrusted {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { Paster.pasteCommandV() }
        }
    }

    // MARK: Keyboard

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let code = Int(event.keyCode)
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""
            let handled = MainActor.assumeIsolated {
                self?.handleKey(code: code, flags: flags, chars: chars) ?? false
            }
            return handled ? nil : event
        }
    }

    /// Returns true when the key was consumed.
    private func handleKey(code: Int, flags: NSEvent.ModifierFlags, chars: String) -> Bool {
        let command = flags.contains(.command)
        switch code {
        case kVK_Escape:
            hidePanel()
        case kVK_DownArrow:
            store.moveSelection(1)
        case kVK_UpArrow:
            store.moveSelection(-1)
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if let item = store.selectedItem { choose(item) }
        case kVK_Tab:
            store.cycleFilter(flags.contains(.shift) ? -1 : 1)
        case kVK_Delete where command:
            if let id = store.selectedID { store.delete(id) }
        case kVK_ANSI_P where command:
            if let id = store.selectedID { store.togglePin(id) }
        default:
            if command, let n = Int(chars), (1...ClipFilter.ordered.count).contains(n) {
                store.filter = ClipFilter.ordered[n - 1]
            } else {
                return false
            }
        }
        return true
    }

    // MARK: Menu bar

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = statusItem.button else { return }
        button.image = MenuBarGlyph.image()
        button.target = self
        button.action = #selector(statusItemClicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.toolTip = "Mémoir — ⌘⇧V"
    }

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            togglePanel(fromMenuBar: true)
        }
    }

    private func showMenu() {
        let menu = NSMenu()
        menu.addItem(item("Open Clipboard History", #selector(openFromMenu), key: "v", modifiers: [.command, .shift]))
        menu.addItem(.separator())
        menu.addItem(submenu("Theme", GlassTheme.allCases.map { ($0.title, $0.rawValue, $0 == theme) }, #selector(pickTheme)))
        menu.addItem(submenu("Appearance", PanelAppearance.allCases.map { ($0.title, $0.rawValue, $0 == appearance) }, #selector(pickAppearance)))
        menu.addItem(.separator())
        menu.addItem(item("Auto-Paste on Select", #selector(toggleAutoPaste), on: autoPaste))
        menu.addItem(item("Launch at Login", #selector(toggleLaunchAtLogin), on: SMAppService.mainApp.status == .enabled))
        menu.addItem(.separator())
        menu.addItem(item("Clear History…", #selector(clearFromMenu)))
        menu.addItem(.separator())
        menu.addItem(item("Quit Mémoir", #selector(quit), key: "q"))

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    private func item(_ title: String, _ action: Selector, key: String = "",
                      modifiers: NSEvent.ModifierFlags = .command, on: Bool? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = self
        if let on { item.state = on ? .on : .off }
        return item
    }

    private func submenu(_ title: String, _ options: [(String, String, Bool)], _ action: Selector) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let menu = NSMenu()
        for (name, value, on) in options {
            let entry = item(name, action, on: on)
            entry.representedObject = value
            menu.addItem(entry)
        }
        parent.submenu = menu
        return parent
    }

    @objc private func pickTheme(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? String, let picked = GlassTheme(rawValue: value) else { return }
        theme = picked
        applyLook()
    }

    @objc private func pickAppearance(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? String, let picked = PanelAppearance(rawValue: value) else { return }
        appearance = picked
        applyLook()
    }

    @objc private func openFromMenu() { showPanel(fromMenuBar: true) }

    @objc private func toggleAutoPaste() {
        autoPaste.toggle()
        if autoPaste && !Paster.isTrusted { Paster.requestTrust() }
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            NSLog("Memoir: launch at login failed: \(error)")
        }
    }

    @objc private func clearFromMenu() {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Clear clipboard history?"
        alert.informativeText = "All entries except pinned snippets will be removed. This can't be undone."
        alert.addButton(withTitle: "Clear History")
        alert.addButton(withTitle: "Cancel")
        alert.buttons.first?.hasDestructiveAction = true
        if alert.runModal() == .alertFirstButtonReturn { store.clearHistory() }
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
