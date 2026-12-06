import AppKit
import CoreGraphics
import CoreServices
import QuartzCore

private let tips = [
    "离开屏幕，让眼睛和肩膀放松一下。",
    "看一眼窗外，让视线停在远一点的地方。",
    "慢慢吸一口气，再慢慢吐出来。",
    "给自己倒杯水，喝上几小口。",
    "站起来走几步，换个姿势。",
    "松开下巴，也松开握鼠标的手。",
    "轻轻转动手腕，让手指休息一下。",
    "把肩膀抬起，再慢慢放下。",
    "闭上眼睛片刻，感受脚踩在地板上。",
    "伸个懒腰，动到舒服的地方就好。",
    "留意周围的声音，不用急着做任何事。",
    "让舌头和眉心也放松一下。",
    "如果方便，走到窗边看看天色。",
    "你可以先把刚才的事放一放。",
    "休息一下，回来再接着做。"
]

private func chineseFont(_ size: CGFloat, light: Bool = false) -> NSFont {
    return NSFont(name: light ? "PingFangTC-Light" : "PingFangTC-Regular", size: size)
        ?? NSFont.systemFont(ofSize: size, weight: light ? .light : .regular)
}

private func clockText(_ seconds: Int) -> String {
    return String(format: "%02ld:%02ld", seconds / 60, seconds % 60)
}

private extension CAGradientLayer {
    func applyBreakPalette(_ palette: Palette) {
        startPoint = CGPoint(x: 0.06, y: 1)
        endPoint = CGPoint(x: 0.96, y: 0)
        colors = palette.stops.map { $0.cgColor }
        locations = palette.stops.count == 3 ? [0, 0.47, 1] : [0, 1]
    }
}

private final class RingView: NSView {
    var color = NSColor.clear {
        didSet { needsDisplay = true }
    }
    var fraction: CGFloat = 1 {
        didSet { if abs(fraction - oldValue) > 0.00001 { needsDisplay = true } }
    }

    override func draw(_ dirtyRect: NSRect) {
        let circle = bounds.insetBy(dx: 3, dy: 3)
        let track = NSBezierPath(ovalIn: circle)
        track.lineWidth = 2.5
        color.withAlphaComponent(0.19).setStroke()
        track.stroke()

        guard fraction > 0 else { return }
        let arc = fraction >= 1 ? track : NSBezierPath()
        if fraction < 1 {
            arc.appendArc(withCenter: NSPoint(x: circle.midX, y: circle.midY),
                          radius: circle.width / 2, startAngle: 90,
                          endAngle: 90 - 360 * fraction, clockwise: true)
        }
        arc.lineWidth = 2.5
        arc.lineCapStyle = .round
        color.setStroke()
        arc.stroke()
    }
}

private final class DimView: NSView {
    private let isPrimary: Bool
    var theme: BreakTheme {
        didSet { needsDisplay = true }
    }

    init(frame: NSRect, isPrimary: Bool, theme: BreakTheme) {
        self.isPrimary = isPrimary
        self.theme = theme
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { return nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let palette = Palette.resolve(theme: theme, appearance: effectiveAppearance)
        let tint = isPrimary ? palette.backdrop : palette.displayWash
        tint.withAlphaComponent(isPrimary ? 0.35 : 0.58).setFill()
        dirtyRect.fill(using: .copy)
    }
}

private final class BreakCard: NSView {
    var theme: BreakTheme {
        didSet { updatePalette() }
    }
    private let isPreview: Bool
    private let gradient = CAGradientLayer()
    private let ring = RingView()
    private let heading = NSTextField(labelWithString: "休 息 时 间")
    private let time = NSTextField(labelWithString: "")
    private let tip = NSTextField(wrappingLabelWithString: "")
    private let hint = NSTextField(labelWithString: "继续按住 Esc 键即可结束休息")
    private let holdTrack = CALayer()
    private let holdFill = CALayer()
    private var hintProgress: Double?

    init(frame: NSRect, theme: BreakTheme, isPreview: Bool = false) {
        self.theme = theme
        self.isPreview = isPreview
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = isPreview ? 14 : 32
        layer?.masksToBounds = true
        layer?.addSublayer(gradient)
        holdTrack.isHidden = true
        holdTrack.addSublayer(holdFill)
        layer?.addSublayer(holdTrack)
        addSubview(ring)
        for label in [heading, time, tip, hint] {
            label.alignment = .center
            addSubview(label)
        }
        tip.wantsLayer = true
        hint.font = chineseFont(11, light: true)
        hint.isHidden = true
        heading.isHidden = isPreview
        heading.setAccessibilityLabel("休息时间")
        time.cell?.usesSingleLineMode = true
        updatePalette()
        needsLayout = true
    }

    required init?(coder: NSCoder) { return nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updatePalette()
    }

    private func updatePalette() {
        let palette = Palette.resolve(theme: theme, appearance: effectiveAppearance)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer?.backgroundColor = palette.stops.first?.cgColor
        gradient.applyBreakPalette(palette)
        holdTrack.backgroundColor = palette.ink.withAlphaComponent(0.13).cgColor
        holdFill.backgroundColor = palette.ink.withAlphaComponent(0.36).cgColor
        CATransaction.commit()
        ring.color = palette.ring
        for label in [heading, time, tip] { label.textColor = palette.ink }
        hint.textColor = palette.ink.withAlphaComponent(0.34)
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = bounds
        CATransaction.commit()

        let diameter = isPreview ? min(66, bounds.width * 0.62, bounds.height * 0.60)
                                 : min(300, bounds.width * 0.62, bounds.height * 0.46)
        let center = NSPoint(x: bounds.midX, y: bounds.height * (isPreview ? 0.60 : 0.52))
        ring.frame = NSRect(x: center.x - diameter / 2, y: center.y - diameter / 2,
                            width: diameter, height: diameter)

        let numeralSize = max(1, min(diameter * 0.29, 82))
        time.font = NSFont.monospacedDigitSystemFont(ofSize: numeralSize, weight: .thin)
        let measured = time.intrinsicContentSize
        let fit = min(1, diameter * 0.81 / max(1, measured.width),
                      diameter * 0.45 / max(1, measured.height))
        if fit < 1 {
            time.font = NSFont.monospacedDigitSystemFont(ofSize: max(1, numeralSize * fit), weight: .thin)
        }
        let numeralHeight = time.intrinsicContentSize.height
        time.frame = NSRect(x: ring.frame.minX, y: center.y - numeralHeight / 2,
                            width: diameter, height: numeralHeight)

        if isPreview {
            tip.font = chineseFont(12)
            tip.frame = NSRect(x: 10, y: 8, width: bounds.width - 20, height: 21)
            return
        }

        let headSize = max(14, min(22, bounds.height * 0.035))
        let tipSize = max(14, min(24, bounds.height * 0.035))
        let gap = max(13, min(34, bounds.height * 0.04))
        heading.font = chineseFont(headSize)
        heading.frame = NSRect(x: 0, y: ring.frame.maxY + gap, width: bounds.width,
                               height: headSize * 1.6)
        tip.font = chineseFont(tipSize, light: true)
        tip.frame = NSRect(x: bounds.width * 0.09, y: ring.frame.minY - gap - tipSize * 3,
                           width: bounds.width * 0.82, height: tipSize * 3)

        let bottom = max(8, min(22, bounds.height * 0.025))
        hint.frame = NSRect(x: 0, y: bottom + 5, width: bounds.width, height: 16)
        let trackWidth = min(132, bounds.width * 0.4)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        holdTrack.frame = CGRect(x: bounds.midX - trackWidth / 2, y: bottom,
                                 width: trackWidth, height: 1)
        CATransaction.commit()
        updateHoldProgress()
    }

    private func updateHoldProgress() {
        hint.isHidden = hintProgress == nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        holdTrack.isHidden = hintProgress == nil
        holdFill.frame = CGRect(x: 0, y: 0, width: holdTrack.bounds.width * CGFloat(hintProgress ?? 0),
                                height: holdTrack.bounds.height)
        CATransaction.commit()
    }

    func update(seconds: Int, fraction: Double, tipIndex: Int, escapeProgress: Double?, fadeTip: Bool) {
        let countdown = clockText(seconds)
        if time.stringValue != countdown {
            if time.stringValue.count != countdown.count { needsLayout = true }
            time.stringValue = countdown
            let prefix = isPreview ? "预览，剩余" : "剩余"
            time.setAccessibilityLabel("\(prefix) \(seconds / 60) 分 \(seconds % 60) 秒")
        }
        if tip.stringValue != tips[tipIndex] {
            if fadeTip && !tip.stringValue.isEmpty {
                let transition = CATransition()
                transition.type = .fade
                transition.duration = 0.30
                tip.layer?.add(transition, forKey: "tipFade")
            }
            tip.stringValue = tips[tipIndex]
        }
        if hintProgress != escapeProgress {
            hintProgress = escapeProgress
            updateHoldProgress()
        }
        ring.fraction = CGFloat(fraction)
    }
}

private class RestWindow: NSWindow {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        // Keep the requested frame even where the Dock or menu bar reduces visibleFrame.
        return frameRect
    }
}

private final class BreakWindow: RestWindow {
    override var canBecomeKey: Bool { return true }
    override var canBecomeMain: Bool { return true }
    override func performClose(_ sender: Any?) {}
    override func performMiniaturize(_ sender: Any?) {}
    override func cancelOperation(_ sender: Any?) {}
}

private final class ThemeSwatchButton: NSButton {
    let theme: BreakTheme
    private let gradient = CAGradientLayer()
    private let swatchRadius: CGFloat = 8

    init(theme: BreakTheme, target: AnyObject, action: Selector) {
        self.theme = theme
        super.init(frame: .zero)
        title = theme.title
        self.target = target
        self.action = action
        setButtonType(.momentaryChange)
        isBordered = false
        focusRingType = .none
        setAccessibilityLabel(theme.title)
        toolTip = "选择后立即生效，明暗随系统外观切换。"
        wantsLayer = true
        gradient.cornerRadius = swatchRadius
        gradient.masksToBounds = true
        layer?.addSublayer(gradient)
        updateGradient()
    }

    required init?(coder: NSCoder) { return nil }

    override var isFlipped: Bool { return false }

    // Select on mouse-down so feedback is immediate and independent of AppKit's button tracking loop.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { return true }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        showSelection(true)
        sendAction(action, to: target)
    }

    private var swatchRect: NSRect {
        return NSRect(x: 4, y: 23, width: bounds.width - 8, height: bounds.height - 28)
    }

    private(set) var isSelected = false

    func showSelection(_ selected: Bool) {
        isSelected = selected
        state = selected ? .on : .off
        needsDisplay = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateGradient()
        needsDisplay = true
    }

    private func updateGradient() {
        let palette = Palette.resolve(theme: theme, appearance: effectiveAppearance)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.applyBreakPalette(palette)
        CATransaction.commit()
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = swatchRect
        CATransaction.commit()
    }

    override func highlight(_ flag: Bool) {
        super.highlight(flag)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.opacity = flag ? 0.8 : 1
        CATransaction.commit()
    }

    override func draw(_ dirtyRect: NSRect) {
        let selected = isSelected
        let outset: CGFloat = selected ? 2.5 : 0.4
        let outline = NSBezierPath(roundedRect: swatchRect.insetBy(dx: -outset, dy: -outset),
                                   xRadius: swatchRadius + outset, yRadius: swatchRadius + outset)
        outline.lineWidth = selected ? 1.5 : 0.8
        (selected ? NSColor.labelColor.withAlphaComponent(0.60) : NSColor.separatorColor).setStroke()
        outline.stroke()

        let label = title as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: chineseFont(12), .foregroundColor: NSColor.labelColor
        ]
        let size = label.size(withAttributes: attributes)
        label.draw(at: NSPoint(x: (bounds.width - size.width) / 2,
                               y: (swatchRect.minY - size.height) / 2),
                   withAttributes: attributes)
    }

    override var focusRingMaskBounds: NSRect { return bounds.insetBy(dx: 1, dy: 1) }

    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: focusRingMaskBounds, xRadius: 10, yRadius: 10).fill()
    }
}

private final class SettingsWindow: NSWindow {
    let workField = NSTextField()
    let restField = NSTextField()
    private let swatches: [ThemeSwatchButton]
    private let preview = BreakCard(frame: NSRect(x: 112, y: 77, width: 176, height: 110),
                                    theme: .sage, isPreview: true)
    private let message = NSTextField(labelWithString: "")

    init(target: AnyObject, applyAction: Selector, themeAction: Selector) {
        swatches = BreakTheme.allCases.map { ThemeSwatchButton(theme: $0, target: target, action: themeAction) }
        let frame = NSRect(x: 0, y: 0, width: 400, height: 396)
        super.init(contentRect: frame,
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "休息提醒设置"
        isReleasedWhenClosed = false
        isExcludedFromWindowsMenu = true
        let content = NSView(frame: frame)
        contentView = content

        for (name, field, y) in [("工作分钟", workField, CGFloat(344)),
                                 ("休息分钟", restField, CGFloat(302))] {
            let label = NSTextField(labelWithString: name)
            label.font = chineseFont(14)
            label.frame = NSRect(x: 28, y: y + 2, width: 90, height: 23)
            field.frame = NSRect(x: 242, y: y, width: 130, height: 25)
            field.alignment = .right
            field.setAccessibilityLabel(name)
            content.addSubview(label)
            content.addSubview(field)
        }

        let themeLabel = NSTextField(labelWithString: "休息主题")
        themeLabel.font = chineseFont(14)
        themeLabel.frame = NSRect(x: 28, y: 263, width: 90, height: 23)
        content.addSubview(themeLabel)

        let themeNote = NSTextField(labelWithString: "选择后立即生效")
        themeNote.font = chineseFont(12)
        themeNote.alignment = .right
        themeNote.textColor = .secondaryLabelColor
        themeNote.frame = NSRect(x: 224, y: 263, width: 148, height: 23)
        content.addSubview(themeNote)

        for (index, swatch) in swatches.enumerated() {
            swatch.frame = NSRect(x: 28 + CGFloat(index) * 118, y: 195, width: 108, height: 62)
            content.addSubview(swatch)
        }
        let sampleSeconds = 4 * 60 + 32
        preview.update(seconds: sampleSeconds, fraction: Double(sampleSeconds) / 300,
                       tipIndex: 4, escapeProgress: nil, fadeTip: false)
        content.addSubview(preview)

        message.frame = NSRect(x: 28, y: 48, width: 344, height: 19)
        message.font = chineseFont(12)
        content.addSubview(message)
        resetMessage()

        let apply = NSButton(title: "应用", target: target, action: applyAction)
        apply.frame = NSRect(x: 288, y: 12, width: 90, height: 32)
        apply.bezelStyle = .rounded
        apply.keyEquivalent = "\r"
        content.addSubview(apply)
        let keyViews: [NSView] = [workField, restField] + swatches + [apply]
        for (index, view) in keyViews.enumerated() {
            view.nextKeyView = keyViews[(index + 1) % keyViews.count]
        }
        initialFirstResponder = workField
        center()
    }

    func showTheme(_ theme: BreakTheme) {
        for swatch in swatches { swatch.showSelection(swatch.theme == theme) }
        if preview.theme != theme { preview.theme = theme }
    }

    override func fieldEditor(_ createFlag: Bool, for object: Any?) -> NSText? {
        let editor = super.fieldEditor(createFlag, for: object)
        if let editor = editor as? NSTextView, !editor.allowsUndo { editor.allowsUndo = true }
        return editor
    }

    func resetMessage() {
        message.textColor = .secondaryLabelColor
        message.stringValue = "应用分钟设置后会重新开始工作计时。"
    }

    func invalid(_ field: NSTextField) {
        message.textColor = .systemRed
        message.stringValue = "请输入整数分钟（工作 1–180，休息 1–60）。"
        makeFirstResponder(field)
    }
}

private final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let escapeKey: UInt16 = 53
    private let defaults = UserDefaults.standard
    private let workspace = NSWorkspace.shared
    private var workMinutes = 20
    private var restMinutes = 5
    private var theme = BreakTheme.sage
    private var lengths: CycleLengths {
        return CycleLengths(work: Double(workMinutes) * 60, rest: Double(restMinutes) * 60)
    }
    private var phase = Phase.paused(remaining: 1200)
    private var timer: Timer?
    private var screenRebuildTimer: Timer?
    private var sleepStartedAt: Date?
    private var sleepObservers = [NSObjectProtocol]()
    private var activity: NSObjectProtocol?
    private var statusItem: NSStatusItem?
    private let timeItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let settingsItem = NSMenuItem(title: "设置…", action: #selector(showSettings), keyEquivalent: "")
    private let toggleItem = NSMenuItem(title: "暂停", action: #selector(toggleWork), keyEquivalent: "")
    private let quitItem = NSMenuItem(title: "退出", action: #selector(quit), keyEquivalent: "q")
    private var trackingMenu = false
    private var settings: SettingsWindow?
    private var cardWindow: BreakWindow?
    private var card: BreakCard?
    private var overlays = [NSWindow]()
    private var tipOffset = 0
    private var nextTip = Int.random(in: 0..<tips.count)
    private var escapeHold = EscapeHold()
    private var keyMonitor: Any?
    private var lastRaise: TimeInterval = -.infinity

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults: ["workMinutes": 20, "restMinutes": 5])
        workMinutes = CycleLengths.clampMinutes(defaults.integer(forKey: "workMinutes"),
                                                to: CycleLengths.workMinuteRange)
        restMinutes = CycleLengths.clampMinutes(defaults.integer(forKey: "restMinutes"),
                                                to: CycleLengths.restMinuteRange)
        // Observe the key even when Settings is unavailable during a break.
        defaults.addObserver(self, forKeyPath: BreakTheme.defaultsKey, options: [], context: nil)
        refreshTheme()
        activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep,
                                                         reason: "Keep the work and break timers responsive")
        makeEditMenu()
        makeStatusItem()
        DispatchQueue.main.async { [weak self] in
            if !ProcessInfo.processInfo.arguments.contains("--test-break") { self?.showSettings() }
        }

        let workspaceEvents = workspace.notificationCenter
        sleepObservers = [
            workspaceEvents.addObserver(forName: NSWorkspace.willSleepNotification, object: nil,
                                        queue: .main) { [weak self] _ in self?.willSleep() },
            workspaceEvents.addObserver(forName: NSWorkspace.didWakeNotification, object: nil,
                                        queue: .main) { [weak self] _ in self?.didWake() }
        ]
        workspaceEvents.addObserver(self, selector: #selector(activeSpaceChanged),
                                    name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(displaysChanged),
                                               name: NSApplication.didChangeScreenParametersNotification,
                                               object: nil)
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            guard let self = self else { return event }
            return self.handleKey(event)
        }

        let now = Date()
        let args = CommandLine.arguments
        if let index = args.firstIndex(of: "--test-break"), index + 1 < args.count,
           let seconds = Int(args[index + 1]), (1...86400).contains(seconds) {
            setPhase(.rest(RestPeriod(start: now, end: now.addingTimeInterval(Double(seconds)))), now: now)
        } else {
            startWork(at: now)
        }
    }

    func applicationDidResignActive(_ notification: Notification) {
        if phase.isResting {
            escapeHold = EscapeHold()
            render(at: Date())
            DispatchQueue.main.async { [weak self] in self?.raiseCard() }
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard phase.isResting else { return .terminateNow }
        if let event = NSAppleEventManager.shared().currentAppleEvent,
           event.eventID == AEEventID(kAEQuitApplication) {
            let keyword = AEKeyword(kAEQuitReason)
            let reason = event.attributeDescriptor(forKeyword: keyword) ?? event.paramDescriptor(forKeyword: keyword)
            if let reason = reason {
                let systemReasons: Set<OSType> = [OSType(kAELogOut), OSType(kAEReallyLogOut),
                                                  OSType(kAEShutDown), OSType(kAERestart),
                                                  OSType(kAEShowShutdownDialog), OSType(kAEShowRestartDialog)]
                if systemReasons.contains(reason.enumCodeValue) ||
                   systemReasons.contains(reason.typeCodeValue) ||
                   systemReasons.contains(OSType(bitPattern: reason.int32Value)) {
                    return .terminateNow
                }
            }
        }
        return .terminateCancel
    }

    func applicationWillTerminate(_ notification: Notification) {
        defaults.removeObserver(self, forKeyPath: BreakTheme.defaultsKey)
        timer?.invalidate()
        screenRebuildTimer?.invalidate()
        if let monitor = keyMonitor { NSEvent.removeMonitor(monitor) }
        NotificationCenter.default.removeObserver(self)
        workspace.notificationCenter.removeObserver(self)
        for observer in sleepObservers { workspace.notificationCenter.removeObserver(observer) }
        dismissBreak(animated: false)
        settings?.close()
        if let activity = activity { ProcessInfo.processInfo.endActivity(activity) }
    }

    private func handleKey(_ event: NSEvent) -> NSEvent? {
        let key = event.charactersIgnoringModifiers?.lowercased()
        if phase.isResting {
            if event.keyCode == AppDelegate.escapeKey {
                let uptime = ProcessInfo.processInfo.systemUptime
                if event.type == .keyUp {
                    _ = escapeHold.update(isDown: false, at: uptime)
                } else if !event.isARepeat {
                    escapeHold.keyPressed(at: uptime)
                }
                render(at: Date())
                return nil
            }
            if event.modifierFlags.contains(.command), let key = key,
               ["w", "q", "h", "m"].contains(key) { return nil }
        } else if event.type == .keyDown, let window = settings, window.isKeyWindow {
            let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
            if event.keyCode == AppDelegate.escapeKey || (modifiers == .command && key == "w") {
                window.close()
                return nil
            }
            // Accessory apps have no visible main menu bar, so route its shortcuts here.
            if modifiers == .command, NSApp.mainMenu?.performKeyEquivalent(with: event) == true {
                return nil
            }
        }
        return event
    }

    private func startWork(at now: Date) {
        setPhase(.work(until: now.addingTimeInterval(lengths.work)), now: now)
    }

    private func makeEditMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        appItem.submenu = NSMenu()

        let edit = NSMenu(title: "编辑")
        let undo = edit.addItem(withTitle: "撤销", action: #selector(undoSettingsEdit), keyEquivalent: "z")
        undo.target = self
        edit.addItem(NSMenuItem.separator())
        edit.addItem(withTitle: "剪下", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let editItem = NSMenuItem(title: edit.title, action: nil, keyEquivalent: "")
        editItem.submenu = edit
        main.addItem(editItem)
        NSApp.mainMenu = main
    }

    @objc private func undoSettingsEdit() {
        guard let window = settings, window.isKeyWindow else { return }
        window.firstResponder?.undoManager?.undo()
    }

    private func makeStatusItem() {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        timeItem.isEnabled = false
        menu.addItem(timeItem)
        menu.addItem(NSMenuItem.separator())
        for item in [settingsItem, toggleItem, quitItem] {
            item.target = self
            if item === quitItem { menu.addItem(NSMenuItem.separator()) }
            menu.addItem(item)
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.menu = menu
        if let button = item.button {
            if let icon = NSImage(systemSymbolName: "timer", accessibilityDescription: "休息提醒") {
                button.image = icon
                icon.isTemplate = true
            } else {
                button.title = "休息"
            }
            button.toolTip = "休息提醒"
            button.setAccessibilityLabel("休息提醒")
        }
        statusItem = item
    }

    func menuWillOpen(_ menu: NSMenu) {
        trackingMenu = true
        tick()
    }

    func menuDidClose(_ menu: NSMenu) {
        trackingMenu = false
        raiseCard()
    }

    @objc private func showSettings() {
        guard !phase.isResting else { return }
        if settings == nil {
            settings = SettingsWindow(target: self, applyAction: #selector(applySettings),
                                      themeAction: #selector(selectTheme(_:)))
        }
        guard let window = settings else { return }
        if !window.isVisible {
            window.workField.stringValue = String(workMinutes)
            window.restField.stringValue = String(restMinutes)
            window.showTheme(theme)
            window.resetMessage()
            window.makeFirstResponder(window.workField)
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func selectTheme(_ sender: ThemeSwatchButton) {
        // Update the visible UI first; persisting must never delay the click feedback.
        let selected = sender.theme
        settings?.showTheme(selected)
        theme = selected
        card?.theme = selected
        for overlay in overlays { (overlay.contentView as? DimView)?.theme = selected }
        DispatchQueue.main.async { [defaults] in selected.save(in: defaults) }
    }

    override func observeValue(forKeyPath keyPath: String?, of object: Any?,
                               change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        guard keyPath == BreakTheme.defaultsKey, (object as? UserDefaults) === defaults else {
            super.observeValue(forKeyPath: keyPath, of: object, change: change, context: context)
            return
        }
        DispatchQueue.main.async { [weak self] in self?.refreshTheme() }
    }

    private func refreshTheme() {
        let selected = BreakTheme.saved(in: defaults)
        settings?.showTheme(selected)
        guard selected != theme else { return }
        theme = selected
        card?.theme = selected
        for overlay in overlays {
            (overlay.contentView as? DimView)?.theme = selected
        }
    }

    @objc private func applySettings() {
        guard !phase.isResting, let window = settings else { return }
        // Commit the active field editor before reading both text fields.
        guard window.makeFirstResponder(nil) else { return }
        func minutes(_ field: NSTextField) -> Int? {
            return Int(field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        guard let work = minutes(window.workField) else { window.invalid(window.workField); return }
        guard let rest = minutes(window.restField) else { window.invalid(window.restField); return }
        workMinutes = CycleLengths.clampMinutes(work, to: CycleLengths.workMinuteRange)
        restMinutes = CycleLengths.clampMinutes(rest, to: CycleLengths.restMinuteRange)
        defaults.set(workMinutes, forKey: "workMinutes")
        defaults.set(restMinutes, forKey: "restMinutes")
        window.close()
        startWork(at: Date())
    }

    @objc private func toggleWork() {
        tick()
        let now = Date()
        switch phase {
        case .work:
            setPhase(.paused(remaining: max(1, phase.remaining(at: now))), now: now)
        case .paused(let remaining):
            setPhase(.work(until: now.addingTimeInterval(max(1, remaining))), now: now)
        case .rest:
            break
        }
    }

    @objc private func quit() {
        guard !phase.isResting else { return }
        NSApp.terminate(nil)
    }

    private func willSleep() {
        guard sleepStartedAt == nil else { return }
        sleepStartedAt = Date()
        screenRebuildTimer?.invalidate()
        screenRebuildTimer = nil
    }

    private func didWake() {
        let now = Date()
        let next = phase.afterSleep(from: sleepStartedAt, to: now, lengths: lengths)
        sleepStartedAt = nil
        escapeHold = EscapeHold()
        setPhase(next, now: now, continuingRest: next.isResting)
        raiseCard(force: true)
        displaysChanged()
    }

    @objc private func activeSpaceChanged() {
        raiseCard(force: true)
    }

    @objc private func displaysChanged() {
        guard phase.isResting, sleepStartedAt == nil else { return }
        screenRebuildTimer?.invalidate()
        let rebuild = Timer(timeInterval: 0.2, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.screenRebuildTimer = nil
            self.tick()
            guard self.phase.isResting, self.sleepStartedAt == nil else { return }
            self.dismissBreak(animated: false)
            self.showBreak(at: Date(), animated: false)
        }
        RunLoop.main.add(rebuild, forMode: .common)
        screenRebuildTimer = rebuild
    }

    private func tick() {
        guard sleepStartedAt == nil else { return }
        let now = Date()
        let current = phase.advanced(to: now, lengths: lengths)
        if current != phase {
            setPhase(current, now: now)
            return
        }
        if phase.isResting {
            let held = CGEventSource.keyState(.combinedSessionState, key: AppDelegate.escapeKey)
            if escapeHold.update(isDown: held, at: ProcessInfo.processInfo.systemUptime) {
                startWork(at: now)
                return
            }
            raiseCard()
        }
        render(at: now)
    }

    private func setPhase(_ newPhase: Phase, now: Date, continuingRest: Bool = false) {
        let previous = phase
        phase = newPhase
        if previous.isResting && !phase.isResting { dismissBreak(animated: true) }
        if phase.isResting && previous != phase && !continuingRest {
            escapeHold = EscapeHold()
            _ = escapeHold.update(isDown: CGEventSource.keyState(.combinedSessionState,
                                                               key: AppDelegate.escapeKey),
                                  at: ProcessInfo.processInfo.systemUptime)
            tipOffset = nextTip
            nextTip = (nextTip + 1) % tips.count
            settings?.close()
            if cardWindow == nil { showBreak(at: now) }
        }
        timer?.invalidate()
        timer = nil
        if case .paused = phase {
            // Paused work keeps its remaining time without a background timer.
        } else {
            let interval = phase.isResting ? 0.08 : 0.25
            let heartbeat = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.tick() }
            heartbeat.tolerance = phase.isResting ? 0.012 : 0.04
            RunLoop.main.add(heartbeat, forMode: .common)
            timer = heartbeat
        }
        render(at: now)
    }

    private func render(at now: Date) {
        let remaining = phase.remaining(at: now)
        let seconds = Int(ceil(remaining))
        let prefix: String
        let title: String
        switch phase {
        case .work: prefix = "工作剩余"; title = "暂停"
        case .paused: prefix = "已暂停 · 剩余"; title = "开始"
        case .rest(let period):
            prefix = "休息剩余"
            title = "暂停"
            let elapsed = max(0, now.timeIntervalSince(period.start))
            let tipIndex = (tipOffset + Int(elapsed / 20)) % tips.count
            card?.update(seconds: seconds, fraction: period.remainingFraction(at: now), tipIndex: tipIndex,
                         escapeProgress: escapeHold.hintProgress,
                         fadeTip: !workspace.accessibilityDisplayShouldReduceMotion)
        }
        let label = "\(prefix)  \(clockText(seconds))"
        if timeItem.title != label { timeItem.title = label }
        let barTitle = " " + clockText(seconds)
        if let button = statusItem?.button, button.title != barTitle { button.title = barTitle }
        if toggleItem.title != title { toggleItem.title = title }
        let enabled = !phase.isResting
        for item in [settingsItem, toggleItem, quitItem] where item.isEnabled != enabled {
            item.isEnabled = enabled
        }
    }

    private func configure(_ window: NSWindow, level: NSWindow.Level) {
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = level
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.hidesOnDeactivate = false
        window.canHide = false
        window.ignoresMouseEvents = false
        window.isExcludedFromWindowsMenu = true
        window.isMovable = false
        window.tabbingMode = .disallowed
    }

    private func showBreak(at now: Date, animated: Bool = true) {
        let screens = NSScreen.screens
        guard let primary = screens.first(where: {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
                == CGMainDisplayID()
        }) ?? screens.first else { return }

        let backdropLevel = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue - 1)
        for screen in screens {
            let isPrimary = screen === primary
            if !isPrimary && screen.frame == primary.frame { continue } // Mirrored display.
            let bounds = screen.frame
            let overlay = RestWindow(contentRect: bounds, styleMask: .borderless, backing: .buffered,
                                     defer: false)
            configure(overlay, level: backdropLevel)
            overlay.setFrame(bounds, display: false)
            overlay.contentView = DimView(frame: NSRect(origin: .zero, size: bounds.size),
                                          isPrimary: isPrimary, theme: theme)
            overlay.hasShadow = false
            overlays.append(overlay)
        }
        let screen = primary.frame
        let frame = screen.insetBy(dx: screen.width * 0.10, dy: screen.height * 0.10)
        let window = BreakWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        configure(window, level: .screenSaver)
        window.setFrame(frame, display: false)
        window.hasShadow = true
        window.title = "休息时间"
        let view = BreakCard(frame: NSRect(origin: .zero, size: frame.size), theme: theme)
        view.autoresizingMask = [.width, .height]
        window.contentView = view
        cardWindow = window
        card = view
        render(at: now)
        view.layoutSubtreeIfNeeded()

        let windows = overlays + [window]
        let fade = animated && !workspace.accessibilityDisplayShouldReduceMotion
        for item in windows {
            item.alphaValue = fade ? 0 : 1
            item.orderFrontRegardless()
        }
        raiseCard(force: true)
        if fade {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.26
                for item in windows { item.animator().alphaValue = 1 }
            }
        }
    }

    private func raiseCard(force: Bool = false) {
        guard phase.isResting, sleepStartedAt == nil, let window = cardWindow else { return }
        if !force && (trackingMenu || (NSApp.isActive && window.isKeyWindow && window.isVisible)) { return }
        let uptime = ProcessInfo.processInfo.systemUptime
        if !force && uptime - lastRaise < 0.30 { return }
        lastRaise = uptime
        for overlay in overlays { overlay.orderFrontRegardless() }
        window.orderFrontRegardless()
        if !trackingMenu {
            if !NSApp.isActive { NSApp.activate(ignoringOtherApps: true) }
            if !window.isKeyWindow { window.makeKeyAndOrderFront(nil) }
        }
    }

    private func dismissBreak(animated: Bool) {
        screenRebuildTimer?.invalidate()
        screenRebuildTimer = nil
        let windows = overlays + (cardWindow.map { [$0 as NSWindow] } ?? [])
        overlays.removeAll()
        cardWindow = nil
        card = nil
        for window in windows { window.ignoresMouseEvents = true }
        if animated && !workspace.accessibilityDisplayShouldReduceMotion {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.20
                for window in windows { window.animator().alphaValue = 0 }
            }, completionHandler: {
                for window in windows { window.close() }
            })
        } else {
            for window in windows { window.close() }
        }
    }
}

if let bundleIdentifier = Bundle.main.bundleIdentifier,
   NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).contains(where: {
       $0.processIdentifier != ProcessInfo.processInfo.processIdentifier && !$0.isTerminated
   }) {
    exit(EXIT_SUCCESS)
}

let app = NSApplication.shared
private let delegate = AppDelegate()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
