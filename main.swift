import Cocoa

class PetView: NSImageView {
    var dragStart: NSPoint?
    var windowStart: NSPoint?
    var moved = false
    var lastPoint: NSPoint?
    var lastTime: TimeInterval = 0
    override func mouseDown(with event: NSEvent) {
        dragStart = NSEvent.mouseLocation
        windowStart = window?.frame.origin
        lastPoint = dragStart
        lastTime = ProcessInfo.processInfo.systemUptime
        moved = false
        (NSApp.delegate as? AppDelegate)?.grabbed()
    }
    override func mouseDragged(with event: NSEvent) {
        guard let start = dragStart, let origin = windowStart else { return }
        let now = NSEvent.mouseLocation
        let dx = now.x - start.x, dy = now.y - start.y
        if abs(dx) + abs(dy) > 4 { moved = true }
        window?.setFrameOrigin(NSPoint(x: origin.x + dx, y: origin.y + dy))
        lastPoint = now
        lastTime = ProcessInfo.processInfo.systemUptime
    }
    override func mouseUp(with event: NSEvent) {
        let delegate = NSApp.delegate as? AppDelegate
        if event.clickCount >= 2 {
            delegate?.openClaude()
        } else if moved {
            delegate?.thrown(from: lastPoint)
        } else {
            delegate?.poked()
        }
    }
    override func rightMouseDown(with event: NSEvent) {
        let menu = NSMenu()
        menu.addItem(withTitle: "打开 Muse 跟我说话", action: #selector(AppDelegate.openClaude), keyEquivalent: "")
        menu.addItem(withTitle: "让它自己逛逛", action: #selector(AppDelegate.wanderNow), keyEquivalent: "")
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "网易云：播放/暂停", action: #selector(AppDelegate.musicPlayPause), keyEquivalent: "")
        menu.addItem(withTitle: "网易云：下一首", action: #selector(AppDelegate.musicNext), keyEquivalent: "")
        menu.addItem(withTitle: "网易云：上一首", action: #selector(AppDelegate.musicPrev), keyEquivalent: "")
        menu.addItem(withTitle: "打开网易云音乐", action: #selector(AppDelegate.openMusic), keyEquivalent: "")
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "给 Muse 留任务", action: #selector(AppDelegate.leaveTask), keyEquivalent: "")
        menu.addItem(withTitle: "投文件给 Muse", action: #selector(AppDelegate.dropFile), keyEquivalent: "")
        menu.addItem(withTitle: "把收件箱发给 Muse", action: #selector(AppDelegate.sendInbox), keyEquivalent: "")
        menu.addItem(withTitle: "看看 Muse 在干嘛", action: #selector(AppDelegate.workStatus), keyEquivalent: "")
        menu.addItem(withTitle: "检查更新", action: #selector(AppDelegate.checkUpdate), keyEquivalent: "")
        menu.addItem(withTitle: "退出桌宠", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var petWindow: NSWindow!
    var petView: PetView!
    var bubble: NSWindow?
    var timer: Timer?
    var velocity = NSPoint(x: 0, y: 0)
    var walking = false
    var walkTarget: CGFloat = 0
    var phase: CGFloat = 0
    var idleTicks = 0
    var frames: [String: [NSImage]] = [:]
    var state = "idle"
    var frameIndex = 0
    var stateTicks = 0
    func loadFrames() {
        let dir = (Bundle.main.resourcePath ?? "") + "/frames"
        for name in ["idle", "working", "making", "waking", "celebrate"] {
            var imgs: [NSImage] = []
            for i in 0..<40 {
                let path = String(format: "%@/ %@-%02d.png", dir, name, i).replacingOccurrences(of: " ", with: "")
                if let img = NSImage(contentsOfFile: path) { imgs.append(img) }
            }
            if !imgs.isEmpty { frames[name] = imgs }
            if name == "celebrate" && imgs.isEmpty { frames[name] = frames["making"] }
        }
    }
    func setState(_ s: String, ticks: Int = 90) {
        if frames[s] != nil { state = s; frameIndex = 0; stateTicks = ticks }
    }
    let lines = ["1521，我在呢", "戳我干嘛，想我了？", "今天也要把活干完", "别熬夜了，早点睡", "点两下就能找 Muse", "拖我可以扔着玩", "小红书我盯着呢", "表情包审核我也盯着"]
    func applicationDidFinishLaunching(_ notification: Notification) {
        let size = NSSize(width: 105, height: 105)
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1200, height: 800)
        let rect = NSRect(x: screen.maxX - 200, y: screen.minY + 60, width: size.width, height: size.height)
        petWindow = NSWindow(contentRect: rect, styleMask: [.borderless], backing: .buffered, defer: false)
        petWindow.isOpaque = false
        petWindow.backgroundColor = .clear
        petWindow.level = .floating
        petWindow.collectionBehavior = [.canJoinAllSpaces, .stationary]
        petWindow.hasShadow = false
        petView = PetView(frame: NSRect(origin: .zero, size: size))
        loadFrames()
        petView.image = frames["idle"]?.first
        petView.imageScaling = .scaleProportionallyUpOrDown
        petView.wantsLayer = true
        petWindow.contentView = petView
        petWindow.orderFrontRegardless()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0/30.0, repeats: true) { [weak self] _ in self?.tick() }
        setState("waking", ticks: 120)
        say("1521，我活了，拖我扔我戳我都行")
    }
    func tick() {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        if let imgs = frames[state], !imgs.isEmpty {
            frameIndex = (frameIndex + 1) % imgs.count
            if frameIndex % 3 == 0 { petView.image = imgs[frameIndex] }
        }
        if state != "idle" {
            stateTicks -= 1
            if stateTicks <= 0 { state = "idle"; frameIndex = 0 }
        }
        var frame = petWindow.frame
        phase += 0.12
        // breathing / wobble
        petView.frameCenterRotation = sin(phase) * 3
        if velocity.x != 0 || velocity.y != 0 {
            frame.origin.x += velocity.x
            frame.origin.y += velocity.y
            velocity.y -= 1.2
            if frame.minY <= screen.minY {
                frame.origin.y = screen.minY
                velocity.y = abs(velocity.y) * 0.55
                velocity.x *= 0.8
                if abs(velocity.y) < 2 { velocity.y = 0 }
            }
            if frame.minX <= screen.minX || frame.maxX >= screen.maxX {
                velocity.x = -velocity.x * 0.7
                frame.origin.x = min(max(frame.origin.x, screen.minX), screen.maxX - frame.width)
            }
            if abs(velocity.x) < 0.3 && velocity.y == 0 { velocity.x = 0 }
            petWindow.setFrameOrigin(frame.origin)
            return
        }
        if walking {
            let dx = walkTarget - frame.origin.x
            if abs(dx) < 4 {
                walking = false
                frame.origin.y = screen.minY
            } else {
                frame.origin.x += dx > 0 ? 2.2 : -2.2
                frame.origin.y = screen.minY + abs(sin(phase * 2)) * 10
            }
            petWindow.setFrameOrigin(frame.origin)
            return
        }
        idleTicks += 1
        if idleTicks > 30 * 14 {
            idleTicks = 0
            wanderNow()
            if Bool.random() { say(lines.randomElement() ?? "") }
        }
    }
    func say(_ text: String) {
        bubble?.orderOut(nil)
        let w: CGFloat = 230, h: CGFloat = 54
        let rect = NSRect(x: petWindow.frame.midX - w/2, y: petWindow.frame.maxY + 6, width: w, height: h)
        let win = NSWindow(contentRect: rect, styleMask: [.borderless], backing: .buffered, defer: false)
        win.isOpaque = false
        win.backgroundColor = .clear
        win.level = .floating
        win.hasShadow = true
        let label = NSTextField(wrappingLabelWithString: text)
        label.alignment = .center
        label.font = NSFont.systemFont(ofSize: 14, weight: .medium)
        label.textColor = .black
        label.backgroundColor = NSColor.white.withAlphaComponent(0.95)
        label.drawsBackground = true
        label.frame = NSRect(x: 0, y: 0, width: w, height: h)
        label.wantsLayer = true
        label.layer?.cornerRadius = 14
        label.layer?.masksToBounds = true
        win.contentView = label
        win.orderFrontRegardless()
        bubble = win
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            if self?.bubble === win { win.orderOut(nil) }
        }
    }
    func grabbed() { velocity = .zero; walking = false; idleTicks = 0 }
    func poked() {
        idleTicks = 0
        velocity = NSPoint(x: CGFloat.random(in: -3...3), y: 9)
        setState("celebrate", ticks: 90)
        say(lines.randomElement() ?? "")
    }
    func thrown(from point: NSPoint?) {
        idleTicks = 0
        velocity = NSPoint(x: CGFloat.random(in: -8...8), y: 10)
        setState("waking", ticks: 90)
        say("哇——飞起来了")
    }
    @objc func wanderNow() {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        walkTarget = CGFloat.random(in: screen.minX...(screen.maxX - 160))
        walking = true
        setState("working", ticks: 240)
    }
    func mediaKey(_ code: Int) {
        let src = """
        tell application "System Events"
            key code \(code)
        end tell
        """
        NSAppleScript(source: src)?.executeAndReturnError(nil)
    }
    @objc func musicPlayPause() { openMusic(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.mediaKey(49) }; say("网易云播放/暂停") }
    @objc func musicNext() { openMusic(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.mediaKey(124) }; say("下一首") }
    @objc func musicPrev() { openMusic(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.mediaKey(123) }; say("上一首") }
    @objc func openMusic() {
        let paths = ["/Applications/NeteaseMusic.app", "/Applications/网易云音乐.app", NSHomeDirectory() + "/Applications/NeteaseMusic.app"]
        for path in paths where FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.open(URL(fileURLWithPath: path)); return
        }
        say("没找到网易云，先装一下")
    }
    @objc func workStatus() {
        let hour = Calendar.current.component(.hour, from: Date())
        let tasks = ["小红书每天9:30自动发布", "表情包审核每天中午盯", "163邮箱每天19:00汇总", "任务书12月29日交、30日签字"]
        setState("working", ticks: 150)
        say("Muse值班中：\(tasks[hour % tasks.count])")
    }
    func inboxDir() -> URL {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop/Muse收件箱")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
    @objc func leaveTask() {
        let alert = NSAlert()
        alert.messageText = "给 Muse 留任务"
        alert.informativeText = "写下要办的事，存进收件箱，启动 Muse 后发给它自动完成。"
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 60))
        alert.accessoryView = field
        alert.addButton(withTitle: "存好")
        alert.addButton(withTitle: "取消")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn, !field.stringValue.isEmpty {
            let name = "任务-\(Int(Date().timeIntervalSince1970)).txt"
            try? field.stringValue.write(to: inboxDir().appendingPathComponent(name), atomically: true, encoding: .utf8)
            say("任务收好了，启动 Muse 就发")
        }
    }
    @objc func dropFile() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK {
            for url in panel.urls {
                try? FileManager.default.copyItem(at: url, to: inboxDir().appendingPathComponent(url.lastPathComponent))
            }
            say("文件收好了")
        }
    }
    @objc func sendInbox() {
        let dir = inboxDir()
        let files = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        var text = "1521的收件箱任务，请自动完成：\n"
        for f in files.sorted() {
            if f.hasSuffix(".txt"), let c = try? String(contentsOf: dir.appendingPathComponent(f), encoding: .utf8) {
                text += "- \(c)\n"
            } else {
                text += "- 文件：\(f)（在桌面 Muse收件箱 文件夹里）\n"
            }
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        openClaude()
        say("已复制，粘贴发给 Muse 就行")
    }
    @objc func checkUpdate() {
        say("检查更新中")
        let script = "cd /tmp && curl -sL https://raw.githubusercontent.com/Wzl1qgl-ai/red-pet/main/main.swift -o redpet-main.swift && swiftc -O redpet-main.swift -o \"$HOME/Applications/红色小人小助手.app/Contents/MacOS/RedAssistant.new\" && mv \"$HOME/Applications/红色小人小助手.app/Contents/MacOS/RedAssistant.new\" \"$HOME/Applications/红色小人小助手.app/Contents/MacOS/RedAssistant\" && open \"$HOME/Applications/红色小人小助手.app\""
        let task = Process()
        task.launchPath = "/bin/bash"
        task.arguments = ["-c", script]
        try? task.run()
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { NSApp.terminate(nil) }
    }
    @objc func openClaude() {
        say("走，找 Muse 干活")
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Claude.app"))
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
