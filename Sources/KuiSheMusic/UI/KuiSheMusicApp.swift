import SwiftUI
import AppKit
import Combine

@main
struct KuiSheMusicMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory) // Menu-bar resident lightweight utility (no Dock clutter)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var floatingWindow: NSPanel?
    private var isFloatingMode = false
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let engine = AudioTapEngine.shared

        // Setup Menu Bar Status Item
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.action = #selector(handleStatusBarClick(_:))
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            updateStatusIcon(isRunning: engine.isRunning, isBypassed: engine.isBypassed)
        }

        // Setup Popover
        popover = NSPopover()
        popover.contentSize = NSSize(width: 446, height: 670)
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = makeHostingController(floating: false)

        // Observe engine state to update menu bar icon live
        Publishers.CombineLatest(engine.$isRunning, engine.$isBypassed)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] running, bypassed in
                self?.updateStatusIcon(isRunning: running, isBypassed: bypassed)
            }
            .store(in: &cancellables)

        // Show popover automatically on launch so user immediately sees it after opening from /Applications
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.showPopover()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Ensure system audio returns to normal instantaneously upon quit
        AudioTapEngine.shared.stopTap()
    }

    private func makeHostingController(floating: Bool) -> NSHostingController<MainControlView> {
        let view = MainControlView(
            engine: AudioTapEngine.shared,
            isFloatingWindow: floating,
            onToggleFloating: { [weak self] in
                self?.toggleFloatingWindow()
            },
            onQuit: {
                NSApplication.shared.terminate(nil)
            }
        )
        return NSHostingController(rootView: view)
    }

    private func updateStatusIcon(isRunning: Bool, isBypassed: Bool) {
        guard let button = statusItem.button else { return }
        let symbolName: String
        if !isRunning {
            symbolName = "waveform.slash"
        } else if isBypassed {
            symbolName = "waveform"
        } else {
            symbolName = "waveform.circle.fill"
        }

        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: "KuiSheMusic")?
            .withSymbolConfiguration(config)
        img?.isTemplate = true
        button.image = img
        button.alphaValue = isRunning && !isBypassed ? 1.0 : 0.65
    }

    @objc private func handleStatusBarClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover()
            return
        }

        if event.type == .rightMouseUp {
            showContextMenu()
        } else {
            if isFloatingMode, let win = floatingWindow {
                if win.isVisible {
                    win.orderOut(nil)
                } else {
                    win.makeKeyAndOrderFront(nil)
                    NSApp.activate(ignoringOtherApps: true)
                }
            } else {
                togglePopover()
            }
        }
    }

    private func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem.button else { return }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func toggleFloatingWindow() {
        if isFloatingMode {
            // Switch back to menu bar popover
            floatingWindow?.orderOut(nil)
            isFloatingMode = false
            popover.contentViewController = makeHostingController(floating: false)
            showPopover()
        } else {
            // Pop out into sleek floating panel
            popover.performClose(nil)
            isFloatingMode = true
            if floatingWindow == nil {
                let panel = NSPanel(
                    contentRect: NSRect(x: 0, y: 0, width: 446, height: 670),
                    styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView, .utilityWindow],
                    backing: .buffered,
                    defer: false
                )
                panel.title = "KuiShe · 蝰蛇音效"
                panel.titlebarAppearsTransparent = true
                panel.isFloatingPanel = true
                panel.level = .floating
                panel.isMovableByWindowBackground = true
                panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
                panel.center()
                floatingWindow = panel
            }
            floatingWindow?.contentViewController = makeHostingController(floating: true)
            floatingWindow?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func showContextMenu() {
        let engine = AudioTapEngine.shared
        let menu = NSMenu()

        let masterItem = NSMenuItem(
            title: engine.config.masterEnabled ? "✓ 蝰蛇总开关（已开启）" : "开启蝰蛇总开关",
            action: #selector(toggleMasterFromMenu),
            keyEquivalent: ""
        )
        masterItem.target = self
        menu.addItem(masterItem)

        let bypassItem = NSMenuItem(
            title: engine.isBypassed ? "✓ 原声 A/B 对比（当前原声）" : "切换原声 A/B 对比",
            action: #selector(toggleBypassFromMenu),
            keyEquivalent: ""
        )
        bypassItem.target = self
        menu.addItem(bypassItem)

        menu.addItem(.separator())

        for preset in ViperPreset.builtInPresets {
            let item = NSMenuItem(title: preset.name, action: #selector(selectPresetFromMenu(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = preset.id
            if engine.activePresetID == preset.id {
                item.state = .on
            }
            menu.addItem(item)
        }

        menu.addItem(.separator())

        let openItem = NSMenuItem(title: "打开调音面板", action: #selector(openPanelFromMenu), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let quitItem = NSMenuItem(title: "退出 KuiSheMusic", action: #selector(quitFromMenu), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func toggleMasterFromMenu() {
        AudioTapEngine.shared.config.masterEnabled.toggle()
    }

    @objc private func toggleBypassFromMenu() {
        AudioTapEngine.shared.isBypassed.toggle()
    }

    @objc private func selectPresetFromMenu(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String,
              let preset = ViperPreset.builtInPresets.first(where: { $0.id == id }) else { return }
        AudioTapEngine.shared.applyPreset(preset)
    }

    @objc private func openPanelFromMenu() {
        if isFloatingMode {
            floatingWindow?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            showPopover()
        }
    }

    @objc private func quitFromMenu() {
        NSApplication.shared.terminate(nil)
    }
}
