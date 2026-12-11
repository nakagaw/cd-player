import AppKit
import ApplicationServices

/// キーボードの ⏯ ⏭ ⏮ を macOS が処理する前に横取りする(CGEventTap)。
/// CD が入ってて「Capture Media Keys」がオンのあいだだけイベントを捨てて CD Player で処理する。
/// それ以外は素通しするので、Spotify やミュージックはふだんどおり動く。
/// 横取りにはアクセシビリティの許可が要る。
@MainActor
final class MediaKeyTap {
    // NX_SYSDEFINED と、その中のメディアキーの種類(IOKit の ev_keymap.h)
    private static let systemDefinedType: UInt32 = 14
    private static let mediaKeySubtype: Int16 = 8
    private static let keyPlay = 16, keyNext = 17, keyPrevious = 18, keyFast = 19, keyRewind = 20

    private weak var model: CDPlayerModel?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var retryTimer: Timer?
    private var prompted = false

    init(model: CDPlayerModel) {
        self.model = model
    }

    var isRunning: Bool { tap != nil }

    /// 横取りしたいとき(CD あり + 設定オン)に呼ぶ。許可がなかったら一度だけ許可を求めて、2秒ごとにやり直す。
    func ensureRunning() {
        guard tap == nil else { return }
        if !AXIsProcessTrusted() {
            if !prompted {
                prompted = true
                let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
                _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
            }
            model?.mediaKeysNeedPermission = true
            scheduleRetry()
            return
        }
        if createTap() {
            model?.mediaKeysNeedPermission = false
            retryTimer?.invalidate()
            retryTimer = nil
        } else {
            model?.mediaKeysNeedPermission = true
            scheduleRetry()
        }
    }

    private func scheduleRetry() {
        guard retryTimer == nil else { return }
        retryTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                guard self.tap == nil else {
                    self.retryTimer?.invalidate()
                    self.retryTimer = nil
                    return
                }
                self.ensureRunning()
            }
        }
    }

    private func createTap() -> Bool {
        let mask = CGEventMask(1) << CGEventMask(Self.systemDefinedType)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap,
                                          place: .headInsertEventTap,
                                          options: .defaultTap,
                                          eventsOfInterest: mask,
                                          callback: mediaKeyTapCallback,
                                          userInfo: refcon) else { return false }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        // メインの RunLoop に載せるので、コールバックはメインスレッドで呼ばれる
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        self.source = source
        return true
    }

    /// コールバック本体。速く返すこと(遅いと macOS がタップを止める)。
    fileprivate func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        guard type.rawValue == Self.systemDefinedType,
              let nsEvent = NSEvent(cgEvent: event),
              nsEvent.subtype.rawValue == Self.mediaKeySubtype else {
            return Unmanaged.passUnretained(event)
        }
        let data1 = nsEvent.data1
        let keyCode = (data1 & 0xFFFF_0000) >> 16
        let flags = data1 & 0x0000_FFFF
        let isDown = ((flags & 0xFF00) >> 8) == 0xA
        let isRepeat = (flags & 0x1) != 0

        guard [Self.keyPlay, Self.keyNext, Self.keyPrevious, Self.keyFast, Self.keyRewind].contains(keyCode),
              let model, model.captureMediaKeys, !model.tracks.isEmpty else {
            return Unmanaged.passUnretained(event)
        }

        if isDown && !isRepeat {
            // 実際の処理はコールバックを返してから
            DispatchQueue.main.async {
                switch keyCode {
                case Self.keyPlay: model.togglePlayPause()
                case Self.keyNext, Self.keyFast: model.next()
                case Self.keyPrevious, Self.keyRewind: model.previous()
                default: break
                }
            }
        }
        return nil // 押したときも離したときも捨てる(ミュージックを起動させへん)
    }
}

private func mediaKeyTapCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
                                 refcon: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<MediaKeyTap>.fromOpaque(refcon).takeUnretainedValue()
    return MainActor.assumeIsolated { tap.handle(type: type, event: event) }
}
