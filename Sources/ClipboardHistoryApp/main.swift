import Cocoa
import CoreGraphics
import ApplicationServices

// ============================================================
// Clipboard History App — giống Windows Win+V
// Phím tắt: Option + V (toàn hệ thống)
// ============================================================

enum ClipboardItem {
    case text(String)
    case image(NSImage)
}

final class ClipboardMonitor: NSObject {

    private(set) var history: [ClipboardItem] = []
    private let maxItems = 50
    private var lastChangeCount = NSPasteboard.general.changeCount
    private var timer: Timer?
    private var eventTap: CFMachPort?

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.checkClipboard()
        }
        setupEventTap()
    }

    private func checkClipboard() {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChangeCount else { return }
        lastChangeCount = pb.changeCount

        // Uu tien kiem tra anh truoc
        if let imageData = pb.data(forType: .tiff), let image = NSImage(data: imageData) {
            if case .image(let lastImg)? = history.first, lastImg.tiffRepresentation == imageData {
                return
            }
            history.insert(.image(image), at: 0)
            trimHistory()
            return
        }

        if let str = pb.string(forType: .string), !str.isEmpty {
            if case .text(let last)? = history.first, last == str {
                return
            }
            history.insert(.text(str), at: 0)
            trimHistory()
        }
    }

    private func trimHistory() {
        if history.count > maxItems {
            history.removeLast(history.count - maxItems)
        }
    }

    // ---------------- Global hotkey (Option+V) qua CGEventTap ----------------

    private func setupEventTap() {
        let eventMask = (1 << CGEventType.keyDown.rawValue)

        let callback: CGEventTapCallBack = { proxy, type, event, refcon in
            guard let refcon = refcon else { return Unmanaged.passRetained(event) }
            let monitor = Unmanaged<ClipboardMonitor>.fromOpaque(refcon).takeUnretainedValue()
            return monitor.handle(type: type, event: event)
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(eventMask),
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            print("Khong the tao event tap. Can cap quyen Accessibility trong System Settings > Privacy & Security > Accessibility, sau do mo lai app. Se thu lai sau 3 giay...")
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                self?.setupEventTap()
            }
            return
        }

        eventTap = tap
        let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        print("Event tap da san sang. Nhan Option+V de mo lich su clipboard.")
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .keyDown {
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            let flags = event.flags
            let isV = keyCode == 9 // ANSI 'V'
            let optionOnly = flags.contains(.maskAlternate)
                && !flags.contains(.maskCommand)
                && !flags.contains(.maskControl)
                && !flags.contains(.maskShift)

            if isV && optionOnly {
                DispatchQueue.main.async { [weak self] in
                    self?.showHistoryMenu()
                }
                return nil // chan khong cho ky tu "v" di qua
            }
        }
        return Unmanaged.passRetained(event)
    }

    // ---------------- Menu hien thi lich su ----------------

    private func showHistoryMenu() {
        let menu = NSMenu()

        if history.isEmpty {
            let item = NSMenuItem(title: "Chua co lich su clipboard nao", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        } else {
            for (index, entry) in history.enumerated() {
                let menuItem = NSMenuItem()
                switch entry {
                case .text(let str):
                    let oneLine = str.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\t", with: " ")
                    let preview = String(oneLine.prefix(70))
                    menuItem.title = "\(index + 1). \(preview)"
                case .image(let img):
                    menuItem.title = "\(index + 1). [Hinh anh]"
                    let thumb = NSImage(size: NSSize(width: 32, height: 32))
                    thumb.lockFocus()
                    img.draw(in: NSRect(x: 0, y: 0, width: 32, height: 32),
                              from: NSRect(origin: .zero, size: img.size),
                              operation: .sourceOver,
                              fraction: 1.0)
                    thumb.unlockFocus()
                    menuItem.image = thumb
                }
                menuItem.representedObject = index
                menuItem.target = self
                menuItem.action = #selector(menuItemSelected(_:))
                menu.addItem(menuItem)
            }
        }

        menu.addItem(NSMenuItem.separator())
        let clearItem = NSMenuItem(title: "Xoa lich su", action: #selector(clearHistory), keyEquivalent: "")
        clearItem.target = self
        menu.addItem(clearItem)

        let mouseLocation = NSEvent.mouseLocation
        menu.popUp(positioning: nil, at: mouseLocation, in: nil)
    }

    @objc private func menuItemSelected(_ sender: NSMenuItem) {
        guard let index = sender.representedObject as? Int, index < history.count else { return }
        let entry = history[index]
        let pb = NSPasteboard.general
        pb.clearContents()

        switch entry {
        case .text(let str):
            pb.setString(str, forType: .string)
        case .image(let img):
            pb.writeObjects([img])
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            self.simulatePaste()
        }
    }

    @objc private func clearHistory() {
        history.removeAll()
    }

    private func simulatePaste() {
        let src = CGEventSource(stateID: .hidSystemState)
        let keyVDown = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: true)
        let keyVUp = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: false)
        keyVDown?.flags = .maskCommand
        keyVUp?.flags = .maskCommand
        keyVDown?.post(tap: .cgSessionEventTap)
        keyVUp?.post(tap: .cgSessionEventTap)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let monitor = ClipboardMonitor()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let promptKey = kAXTrustedCheckOptionPrompt.takeRetainedValue() as String
        let options: [String: Any] = [promptKey: true]
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.title = "\u{1F4CB}" // icon clipboard

        let menu = NSMenu()
        let infoItem = NSMenuItem(title: "Clipboard History (Option+V)", action: nil, keyEquivalent: "")
        infoItem.isEnabled = false
        menu.addItem(infoItem)
        menu.addItem(NSMenuItem.separator())
        let quitItem = NSMenuItem(title: "Thoat", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        statusItem.menu = menu

        monitor.start()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
