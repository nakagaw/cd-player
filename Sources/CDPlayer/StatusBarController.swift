import AppKit
import SwiftUI
import Combine

/// メニューバーの項目。左クリックでパネル(ポップオーバー)、右クリックか control+クリックでメニュー。
@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    private let model: CDPlayerModel
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private let menu = NSMenu()
    private var cancellables: Set<AnyCancellable> = []
    private var hosting: NSHostingController<AnyView>?

    init(model: CDPlayerModel) {
        self.model = model
        super.init()

        let hosting = NSHostingController(rootView: AnyView(MenuBarPanel().environmentObject(model)))
        hosting.sizingOptions = .preferredContentSize
        popover.contentViewController = hosting
        self.hosting = hosting
        popover.behavior = .transient
        popover.animates = true

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageOnly
        }

        menu.delegate = self
        updateButton()
        // モデルが変わったらメニューバーの表示を描き直す(画像は文字列が変わったときだけ作り直される)
        model.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateButton() }
            .store(in: &cancellables)
    }

    private func updateButton() {
        guard let button = statusItem.button else { return }
        if model.currentTrack != nil {
            let name = model.isPlaying ? "play" : "pause"
            button.image = MenuBarLabelImage.image(icon: LucideIcon.image(name, size: MenuBarLabelImage.iconSize),
                                                   iconName: name,
                                                   time: formatTime(model.elapsed))
        } else {
            button.image = LucideIcon.image("disc-3", size: 16)
        }
        button.toolTip = "CD Player"
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showMenu()
        } else {
            togglePopover()
        }
    }

    private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            NSApp.activate(ignoringOtherApps: true) // ⌘Q やスペースが効くように
            // 下の段が切れへんように、開く前に中身の大きさに合わせる
            if let view = hosting?.view {
                view.layoutSubtreeIfNeeded()
                let size = view.fittingSize
                if size.width > 0 && size.height > 0 { popover.contentSize = size }
            }
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func showMenu() {
        popover.performClose(nil)
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil // 左クリックはパネルのままにする
    }

    // 開くたびに中身を作り直す(チェックマークを今の設定に合わせる)
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let sound = NSMenuItem(title: "Sound Effects", action: #selector(toggleSoundEffects), keyEquivalent: "")
        sound.target = self
        sound.state = model.soundEffectsEnabled ? .on : .off
        menu.addItem(sound)

        let capture = NSMenuItem(title: "Capture Media Keys", action: #selector(toggleCaptureMediaKeys), keyEquivalent: "")
        capture.target = self
        capture.state = model.captureMediaKeys ? .on : .off
        menu.addItem(capture)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit CD Player", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.keyEquivalentModifierMask = .command
        menu.addItem(quit)
    }

    @objc private func toggleSoundEffects() { model.soundEffectsEnabled.toggle() }
    @objc private func toggleCaptureMediaKeys() { model.captureMediaKeys.toggle() }
}
