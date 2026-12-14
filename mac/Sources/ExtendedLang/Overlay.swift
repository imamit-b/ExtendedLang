import AppKit

/// Floating caption bar that stays above every app, on every Space and over full-screen apps.
final class CaptionPanel: NSPanel {
    let label = NSTextField(wrappingLabelWithString: "")
    private let box = NSView()

    init(screen: NSScreen) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 800, height: 80),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        alphaValue = 0

        box.wantsLayer = true
        box.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.72).cgColor
        box.layer?.cornerRadius = 12
        label.alignment = .center
        label.isSelectable = false
        label.drawsBackground = false
        label.isBordered = false
        label.maximumNumberOfLines = 3
        label.lineBreakMode = .byWordWrapping
        box.addSubview(label)
        contentView = box
        place(on: screen)
    }

    override var canBecomeKey: Bool { false }

    /// Bottom-centre of the given screen.
    func place(on screen: NSScreen) {
        let vf = screen.visibleFrame
        let w = min(vf.width * 0.75, 1100)
        setFrame(NSRect(x: vf.midX - w / 2, y: vf.minY + 60, width: w, height: frame.height), display: false)
    }

    func show(_ text: NSAttributedString) {
        label.attributedStringValue = text
        let pad: CGFloat = 16
        let width = frame.width
        label.preferredMaxLayoutWidth = width - pad * 2
        let h = ceil(label.sizeThatFits(NSSize(width: width - pad * 2, height: .greatestFiniteMagnitude)).height)
        // Grow upward from the bottom edge so dragging the bar keeps its position.
        setFrame(NSRect(x: frame.minX, y: frame.minY, width: width, height: h + pad * 1.4), display: true)
        label.frame = NSRect(x: pad, y: pad * 0.7, width: width - pad * 2, height: h)
        orderFrontRegardless()
        if alphaValue < 1 { animator().alphaValue = 1 }
    }

    func fadeOut() { NSAnimationContext.runAnimationGroup { _ in animator().alphaValue = 0 } }
}

/// Owns one panel per screen (or just the main one) and the caption text.
final class OverlayController {
    var fontSize: CGFloat = 28 { didSet { render() } }
    var allScreens = true { didSet { rebuild() } }
    var clickThrough = false { didSet { panels.forEach { $0.ignoresMouseEvents = clickThrough } } }

    private var panels: [CaptionPanel] = []
    private var finals: [String] = []
    private var partial = ""
    private var hideTimer: Timer?

    init() {
        rebuild()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.rebuild() }
    }

    func caption(_ text: String, final: Bool) {
        if final {
            if !text.isEmpty { finals.append(text) }
            if finals.count > 2 { finals.removeFirst(finals.count - 2) }
            partial = ""
        } else {
            partial = text
        }
        render()
    }

    func message(_ text: String) {
        finals = [text]
        partial = ""
        render()
    }

    func clear() {
        finals = []
        partial = ""
        panels.forEach { $0.fadeOut() }
    }

    private func rebuild() {
        panels.forEach { $0.orderOut(nil) }
        let screens = allScreens ? NSScreen.screens : [NSScreen.main].compactMap { $0 }
        panels = screens.map { CaptionPanel(screen: $0) }
        panels.forEach { $0.ignoresMouseEvents = clickThrough }
        if !finals.isEmpty || !partial.isEmpty { render() }
    }

    private func render() {
        guard !finals.isEmpty || !partial.isEmpty else { return }
        let font = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
        let shadow = NSShadow()
        shadow.shadowColor = .black
        shadow.shadowBlurRadius = 3
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        let base: [NSAttributedString.Key: Any] = [.font: font, .paragraphStyle: para, .shadow: shadow]

        let out = NSMutableAttributedString()
        // Older line dimmed, newest line bright, live (unfinished) text slightly dimmed.
        let lines = Array(finals.suffix(partial.isEmpty ? 2 : 1))
        for (i, line) in lines.enumerated() {
            let latest = i == lines.count - 1 && partial.isEmpty
            var attrs = base
            attrs[.foregroundColor] = NSColor.white.withAlphaComponent(latest ? 1 : 0.6)
            out.append(NSAttributedString(string: (out.length > 0 ? "\n" : "") + line, attributes: attrs))
        }
        if !partial.isEmpty {
            var attrs = base
            attrs[.foregroundColor] = NSColor(calibratedRed: 1, green: 0.93, blue: 0.6, alpha: 1)
            out.append(NSAttributedString(string: (out.length > 0 ? "\n" : "") + partial, attributes: attrs))
        }
        panels.forEach { $0.show(out) }

        hideTimer?.invalidate()
        hideTimer = Timer.scheduledTimer(withTimeInterval: 7, repeats: false) { [weak self] _ in
            self?.finals = []
            self?.panels.forEach { $0.fadeOut() }
        }
    }
}
