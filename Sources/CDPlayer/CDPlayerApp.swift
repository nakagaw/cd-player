import SwiftUI
import AppKit
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: CDPlayerModel!
    private var statusBar: StatusBarController!
    private var mediaKeys: MediaKeyTap!
    private var cancellables: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        // メニューバーだけのアプリ(Dock には出さへん)
        NSApp.setActivationPolicy(.accessory)

        // メニューは表示されへんけど、⌘Q を効かせるために「終了」だけ入れとく
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit CD Player", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)
        NSApp.mainMenu = mainMenu

        model = CDPlayerModel()
        statusBar = StatusBarController(model: model)
        mediaKeys = MediaKeyTap(model: model)
        model.openAccessibilitySettings = {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        }

        // CD が入ってて「Capture Media Keys」がオンになったら、メディアキーの横取りを始める
        Publishers.CombineLatest(model.$tracks.map { !$0.isEmpty }, model.$captureMediaKeys)
            .removeDuplicates { $0 == $1 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] hasDisc, capture in
                guard let self else { return }
                if hasDisc && capture { self.mediaKeys.ensureRunning() }
            }
            .store(in: &cancellables)
    }
}

/// SwiftUI の App は使わへん(空の Settings シーンを置くと、アプリを前に出したときに
/// 空の「CD Player Settings」ウィンドウが開いてしまうため)。AppKit で直接起動する。
@main
enum CDPlayerMain {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
        _ = delegate // run() が終わるまで delegate を生かしとく
    }
}
