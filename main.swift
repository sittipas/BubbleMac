import AppKit

@MainActor final class App: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var panel: NSWindow?
    private let status = NSTextField(labelWithString: "")
    private var item: NSStatusItem!
    private var windows = [NSWindow]()
    private var scenes = [Bubbles]()
    private var timer: Timer?
    private var delay = 120
    private var autoStart = AutoStart()
    private var overlay = AutoStart.Overlay.hidden
    private let playbackNotice = NSMenuItem(title: "Auto-start paused during playback", action: nil, keyEquivalent: "")
    private var started = 0.0
    private var lastInput = 0.0
    private var popStart: Double?
    private var pops = [BubblePop]()
    private var previewPop = false
    private var sleeping = false
    private var idle: Double {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState,
            eventType: CGEventType(rawValue: UInt32.max)!)
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let icon = NSImage(size:NSSize(width:18,height:18), flipped:false) { _ in
            NSColor.black.setStroke()
            let large = NSBezierPath(ovalIn:NSRect(x:1.25,y:1.25,width:11.5,height:11.5))
            large.lineWidth = 1.5
            large.stroke()
            let small = NSBezierPath(ovalIn:NSRect(x:11.5,y:11.5,width:5.5,height:5.5))
            small.lineWidth = 1.4
            small.stroke()
            let glint = NSBezierPath()
            glint.appendArc(withCenter:NSPoint(x:7,y:7),radius:3.25,startAngle:105,endAngle:158)
            glint.lineWidth = 1.4
            glint.lineCapStyle = .round
            glint.stroke()
            return true
        }
        icon.isTemplate = true
        icon.accessibilityDescription = "BubbleMac"
        item.button?.image = icon
        item.button?.toolTip = "BubbleMac"
        let defaults = UserDefaults.standard
        defaults.register(defaults:["idleSeconds":120])
        delay = defaults.integer(forKey:"idleSeconds")
        updateMenu()
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            center.addObserver(self,selector:#selector(sleepNow),name:name,object:nil)
        }
        for name in [NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self,selector:#selector(wake),name:name,object:nil)
        }
        NotificationCenter.default.addObserver(self,selector:#selector(stop),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        Timer.scheduledTimer(timeInterval:1,target:self,selector:#selector(checkIdle),userInfo:nil,repeats:true)
        if CommandLine.arguments.contains("--preview") { show() }
        else { settings() }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settings()
        return true
    }
    func refresh() {
        let paused = delay > 0 && autoStart.playing
        playbackNotice.isHidden = !paused
        item.button?.toolTip = paused ? "BubbleMac • Auto-start paused during playback" : "BubbleMac"
        if timer != nil {
            status.stringValue = "Showing bubbles on \(windows.count) display(s)"
        } else if paused {
            status.stringValue = playbackNotice.title
        } else {
            status.stringValue = delay == 0 ? "Manual only" : "Starts after \(delay) seconds of inactivity"
        }
    }
    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
    @objc func settings() {
        stop()
        if idle >= Double(delay) { autoStart.disarm() }
        if panel == nil {
            let w = NSWindow(contentRect:NSRect(x:0,y:0,width:390,height:320),
                styleMask:[.titled,.closable],backing:.buffered,defer:false)
            w.delegate = self
            w.title = "BubbleMac"
            w.isReleasedWhenClosed = false
            w.center()
            let stack = NSStackView()
            stack.orientation = .vertical
            stack.spacing = 14
            stack.translatesAutoresizingMaskIntoConstraints = false
            let view = w.contentView!
            view.addSubview(stack)
            NSLayoutConstraint.activate([stack.centerXAnchor.constraint(equalTo:view.centerXAnchor),
                                         stack.centerYAnchor.constraint(equalTo:view.centerYAnchor)])
            let logo = NSImageView(image: NSImage(named:"BubbleMac") ?? NSApp.applicationIconImage)
            logo.imageScaling = .scaleProportionallyUpOrDown
            logo.widthAnchor.constraint(equalToConstant:80).isActive = true
            logo.heightAnchor.constraint(equalToConstant:80).isActive = true
            let title = NSTextField(labelWithString:"BubbleMac")
            title.font = .systemFont(ofSize:26,weight:.semibold)
            let preview = NSButton(title:"Show Bubbles Now",target:self,action:#selector(show))
            preview.bezelStyle = .rounded
            preview.controlSize = .large
            preview.keyEquivalent = "\r"
            let note = NSTextField(labelWithString:"Move the pointer or press a key to pop.")
            note.textColor = .secondaryLabelColor
            let options = NSButton(title:"Timing & Quit…",target:self,action:#selector(options(_:)))
            for element in [logo,title,status,preview,note,options] { stack.addArrangedSubview(element) }
            panel = w
        }
        refresh()
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps:true)
        panel?.makeKeyAndOrderFront(nil)
    }
    @objc func options(_ sender:NSButton) {
        item.menu?.popUp(positioning:nil,at:NSPoint(x:0,y:sender.bounds.height),in:sender)

    }
    func updateMenu() {
        let menu = NSMenu()
        playbackNotice.menu?.removeItem(playbackNotice)
        playbackNotice.isHidden = delay == 0 || !autoStart.playing
        menu.addItem(playbackNotice)
        menu.addItem(withTitle:"Show Bubbles Now",action:#selector(show),keyEquivalent:"").target = self
        menu.addItem(withTitle:"Preview Pop",action:#selector(preview),keyEquivalent:"").target = self
        menu.addItem(withTitle:"BubbleMac…",action:#selector(settings),keyEquivalent:"").target = self
        menu.addItem(.separator())
        for n in [30,60,120,300,0] {
            let title = n == 0 ? "Manual Only" : "After " + (n == 30 ? "30 seconds" : n == 60 ? "1 minute" : "\(n/60) minutes")
            let option = menu.addItem(withTitle:title,action:#selector(choose(_:)),keyEquivalent:"")
            option.tag = n
            option.target = self
            option.state = delay == n ? .on : .off
        }
        menu.addItem(.separator())
        menu.addItem(withTitle:"Quit BubbleMac",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        item.menu = menu
    }
    @objc func choose(_ sender:NSMenuItem) {
        stop()
        delay = sender.tag
        UserDefaults.standard.set(delay,forKey:"idleSeconds")
        updateMenu()
        refresh()
    }
    @objc func sleepNow() { sleeping = true; stop() }
    @objc func wake() { sleeping = false }
    @objc func checkIdle() {
        guard !sleeping, delay > 0 else { return }
        let wasPlaying = autoStart.playing
        let action = autoStart.check(playback: Playback.isActive(), at: CACurrentMediaTime(),
                                     idle: idle, delay: delay, overlay: overlay)
        if wasPlaying != autoStart.playing { refresh() }
        switch action {
        case .show: present(.automatic)
        case .hide: stop()
        case .wait: break
        }
    }
    @objc func preview() {
        guard timer == nil, !sleeping else { return }
        show()
        previewPop = true
    }
    @objc func show() {
        present(.manual)
    }
    private func present(_ mode: AutoStart.Overlay) {
        guard timer == nil, !sleeping else { return }
        panel?.orderOut(nil)
        NSApp.setActivationPolicy(.accessory)
        overlay = mode
        autoStart.disarm()
        for screen in NSScreen.screens {
            let window = NSWindow(contentRect:screen.frame,styleMask:.borderless,backing:.buffered,defer:false)
            window.title = "BubbleMac Overlay"
            // Above menu titles and status icons, below pop-up menus.
            window.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
            window.setFrame(screen.frame, display: false)
            window.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.ignoresMouseEvents = true
            let view = window.contentView!
            view.wantsLayer = true
            scenes.append(Bubbles(view.layer!))
            windows.append(window)
            window.orderFrontRegardless()
        }
        started = CACurrentMediaTime()
        lastInput = started - idle
        let animation = Timer(timeInterval:1/60,target:self,selector:#selector(frame),userInfo:nil,repeats:true)
        timer = animation
        RunLoop.main.add(animation, forMode: .common)
    }
    @objc func frame() {
        let now = CACurrentMediaTime()
        if let popStart {
            let elapsed = now - popStart
            if pops.allSatisfy({ elapsed >= $0.duration }) {
                stop()
            } else {
                pops.forEach { $0.draw(elapsed: elapsed) }
            }
            return
        }
        // Compare event timestamps so a short tap between frames also counts.
        let input = now - idle
        if input > lastInput + 0.005 || (previewPop && now - started >= 1.5) {
            let pointer = NSEvent.mouseLocation
            let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            pops = zip(scenes, windows).map { scene, window in
                BubblePop(scene, from: window.convertPoint(fromScreen: pointer), reduceMotion: reduceMotion)
            }
            popStart = now
            return
        }
        scenes.forEach { $0.tick() }
    }
    @objc func stop() {
        timer?.invalidate()
        timer = nil
        overlay = .hidden
        popStart = nil
        pops.removeAll()
        previewPop = false
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        scenes.removeAll()
        refresh()
    }
}
let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
