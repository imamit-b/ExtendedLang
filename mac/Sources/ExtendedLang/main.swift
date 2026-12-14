import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let defaults = UserDefaults.standard
    private let overlay = OverlayController()
    private let capture = AudioCapture()
    private let client = CaptionClient(url: URL(string: "ws://127.0.0.1:8765")!)
    private var statusItem: NSStatusItem!
    private var serverProcess: Process?
    private var running = false
    private var serverConnected = false
    private var lastStatus = ""

    private var target: String {
        get { defaults.string(forKey: "target") ?? "en" }
        set { defaults.set(newValue, forKey: "target"); pushLanguages() }
    }
    private var source: String {
        get { defaults.string(forKey: "source") ?? "auto" }
        set { defaults.set(newValue, forKey: "source"); pushLanguages() }
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        overlay.fontSize = CGFloat(defaults.object(forKey: "fontSize") as? Double ?? 28)
        overlay.allScreens = defaults.object(forKey: "allScreens") as? Bool ?? true
        overlay.clickThrough = defaults.bool(forKey: "clickThrough")

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "CC"
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        capture.onPCM = { [client] data in client.sendAudio(data) }
        capture.onStopped = { [weak self] reason in
            DispatchQueue.main.async { self?.stop(); self?.overlay.message("Capture stopped: \(reason)") }
        }
        client.onCaption = { [weak self] text, final in self?.overlay.caption(text, final: final) }
        client.onStatus = { [weak self] message in
            guard let self, message != "connected" else { return }
            self.lastStatus = message
            self.overlay.message(message)
        }
        client.onConnection = { [weak self] up in
            guard let self else { return }
            self.serverConnected = up
            self.updateIcon()
            if up { self.pushLanguages(); if self.running { self.overlay.message("Listening…") } }
        }
        pushLanguages()
        start()
    }

    func applicationWillTerminate(_ note: Notification) {
        serverProcess?.terminate()
    }

    // MARK: Start / stop

    private func start() {
        guard !running else { return }
        running = true
        updateIcon()
        client.start()
        launchServerIfNeeded()
        Task { @MainActor in
            do {
                try await capture.start()
                overlay.message(serverConnected ? "Listening…" : "Starting caption server…")
            } catch {
                stop()
                showPermissionHelp(error)
            }
        }
    }

    private func stop() {
        running = false
        capture.stop()
        client.stop()
        overlay.clear()
        updateIcon()
    }

    private func pushLanguages() { client.setLanguages(target: target, source: source) }

    private func updateIcon() {
        statusItem.button?.title = running ? (serverConnected ? "CC ●" : "CC …") : "CC"
    }

    /// Starts server/run.sh from the repo if nothing answers on the port after a few seconds.
    private func launchServerIfNeeded() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let self, self.running, !self.serverConnected, self.serverProcess == nil,
                  let script = Bundle.main.object(forInfoDictionaryKey: "LCServerScript") as? String,
                  FileManager.default.fileExists(atPath: script) else { return }
            let logURL = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Logs/ExtendedLang-server.log")
            FileManager.default.createFile(atPath: logURL.path, contents: nil)
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/zsh")
            p.arguments = ["-lc", "exec \"\(script)\""]
            if let log = try? FileHandle(forWritingTo: logURL) {
                p.standardOutput = log
                p.standardError = log
            }
            do {
                try p.run()
                self.serverProcess = p
                self.overlay.message("Loading Whisper model… (first run downloads it)")
            } catch {
                self.overlay.message("Could not start server: \(error.localizedDescription)")
            }
        }
    }

    private func showPermissionHelp(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = "ExtendedLang needs permission to hear system audio"
        alert.informativeText = """
        Open System Settings › Privacy & Security › Screen & System Audio Recording, \
        turn on ExtendedLang, then start captions again.

        (\(error.localizedDescription))
        """
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(item(running ? "Stop Captions" : "Start Captions", #selector(toggle), key: ""))
        let server = NSMenuItem(title: serverConnected ? "Whisper server: connected"
                                                       : "Whisper server: not connected", action: nil, keyEquivalent: "")
        server.isEnabled = false
        menu.addItem(server)
        if !lastStatus.isEmpty {
            let s = NSMenuItem(title: lastStatus, action: nil, keyEquivalent: "")
            s.isEnabled = false
            menu.addItem(s)
        }
        menu.addItem(.separator())

        menu.addItem(languageMenu("Caption Language", current: target, firstCode: "original",
                                  firstName: "Original (no translation)", action: #selector(pickTarget(_:))))
        menu.addItem(languageMenu("Spoken Language", current: source, firstCode: "auto",
                                  firstName: "Auto-detect", action: #selector(pickSource(_:))))

        let sizes = NSMenu()
        for (name, size) in [("Small", 20.0), ("Medium", 28.0), ("Large", 36.0), ("Huge", 48.0)] {
            let i = item(name, #selector(pickSize(_:)))
            i.tag = Int(size)
            i.state = Int(overlay.fontSize) == Int(size) ? .on : .off
            sizes.addItem(i)
        }
        let sizeItem = NSMenuItem(title: "Text Size", action: nil, keyEquivalent: "")
        sizeItem.submenu = sizes
        menu.addItem(sizeItem)

        let all = item("Show on All Screens", #selector(toggleAllScreens))
        all.state = overlay.allScreens ? .on : .off
        menu.addItem(all)
        let lock = item("Click-Through (lock position)", #selector(toggleClickThrough))
        lock.state = overlay.clickThrough ? .on : .off
        menu.addItem(lock)
        menu.addItem(.separator())
        menu.addItem(item("Quit", #selector(quit), key: "q"))
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        return i
    }

    private func languageMenu(_ title: String, current: String, firstCode: String, firstName: String,
                              action: Selector) -> NSMenuItem {
        let sub = NSMenu()
        for (code, name) in [(firstCode, firstName)] + captionLanguages.map({ ($0.code, $0.name) }) {
            let i = item(name, action)
            i.representedObject = code
            i.state = code == current ? .on : .off
            sub.addItem(i)
        }
        let top = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        top.submenu = sub
        return top
    }

    @objc private func toggle() { running ? stop() : start() }
    @objc private func pickTarget(_ sender: NSMenuItem) { target = sender.representedObject as? String ?? "en" }
    @objc private func pickSource(_ sender: NSMenuItem) { source = sender.representedObject as? String ?? "auto" }
    @objc private func pickSize(_ sender: NSMenuItem) {
        overlay.fontSize = CGFloat(sender.tag)
        defaults.set(Double(sender.tag), forKey: "fontSize")
        overlay.message("Caption size preview")
    }
    @objc private func toggleAllScreens() {
        overlay.allScreens.toggle()
        defaults.set(overlay.allScreens, forKey: "allScreens")
    }
    @objc private func toggleClickThrough() {
        overlay.clickThrough.toggle()
        defaults.set(overlay.clickThrough, forKey: "clickThrough")
    }
    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
