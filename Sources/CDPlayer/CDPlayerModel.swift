import Foundation
import AVFoundation
import AppKit

struct Track: Identifiable, Equatable {
    let id: Int          // トラック番号
    let title: String
    let url: URL
    let duration: TimeInterval
}

/// macOS はオーディオCDを /Volumes/<ディスク名> に「1 Audio Track.aiff」みたいな
/// 仮想AIFFファイルとしてマウントするので、それをそのまま AVAudioPlayer で鳴らす。
@MainActor
final class CDPlayerModel: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var discName: String?
    @Published private(set) var discURL: URL?
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var currentIndex: Int?
    @Published private(set) var isPlaying = false
    @Published var elapsed: TimeInterval = 0
    @Published var message: String?
    /// 音量 0...1。次に起動したときも覚えとく。
    @Published var volume: Float = UserDefaults.standard.object(forKey: "volume") as? Float ?? 0.8 {
        didSet {
            audioPlayer?.volume = volume
            UserDefaults.standard.set(volume, forKey: "volume")
        }
    }

    /// 再生・一時停止の効果音。オンかどうかも覚えとく。
    @Published var soundEffectsEnabled: Bool = UserDefaults.standard.object(forKey: "soundEffects") as? Bool ?? true {
        didSet { UserDefaults.standard.set(soundEffectsEnabled, forKey: "soundEffects") }
    }
    private let soundEffects = SoundEffects()

    /// キーボードのメディアキーを横取りするか(右クリックメニューで切り替え)
    @Published var captureMediaKeys: Bool = UserDefaults.standard.object(forKey: "captureMediaKeys") as? Bool ?? true {
        didSet { UserDefaults.standard.set(captureMediaKeys, forKey: "captureMediaKeys") }
    }
    /// 横取りしたいのにアクセシビリティの許可がないとき true(パネルに案内を出す)
    @Published var mediaKeysNeedPermission = false
    /// システム設定のアクセシビリティを開く(AppDelegate が入れる)
    var openAccessibilitySettings: () -> Void = {}

    private var audioPlayer: AVAudioPlayer?
    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []

    override init() {
        super.init()
        let nc = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            observers.append(nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.scan() }
            })
        }
        setupRemoteCommands()
        scan()
    }

    var currentTrack: Track? {
        guard let i = currentIndex, tracks.indices.contains(i) else { return nil }
        return tracks[i]
    }

    // MARK: - ディスク検出

    func scan() {
        let fm = FileManager.default
        let volumes = fm.mountedVolumeURLs(includingResourceValuesForKeys: [.volumeNameKey],
                                           options: [.skipHiddenVolumes]) ?? []
        for vol in volumes {
            guard let items = try? fm.contentsOfDirectory(at: vol, includingPropertiesForKeys: [.fileSizeKey], options: []) else { continue }
            let aiffs = items.filter { $0.pathExtension.lowercased() == "aiff" }
            let hasTOC = items.contains { $0.lastPathComponent == ".TOC.plist" }
            let visible = items.filter { !$0.lastPathComponent.hasPrefix(".") }
            guard !aiffs.isEmpty, hasTOC || aiffs.count == visible.count else { continue }

            if discURL == vol { return } // 同じディスクのまま
            stop()
            discURL = vol
            discName = vol.lastPathComponent
            tracks = aiffs.map(makeTrack).sorted { $0.id < $1.id }
            message = nil
            updateNowPlaying()
            claimMediaKeys()
            return
        }
        // CD が見つからへん
        if discURL != nil { stop() }
        discURL = nil
        discName = nil
        tracks = []
        updateNowPlaying()
    }

    private func makeTrack(_ url: URL) -> Track {
        let name = url.deletingPathExtension().lastPathComponent
        let numberPart = name.prefix { $0.isNumber }
        let number = Int(numberPart) ?? 0
        var title = String(name.dropFirst(numberPart.count)).trimmingCharacters(in: .whitespaces)
        // macOS が付ける「Audio Track」は情報がないので「Track 3」にする
        if title.isEmpty || title == "Audio Track" { title = "Track \(number)" }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        // CD音声: 44.1kHz * 16bit * 2ch = 176,400 byte/秒
        let duration = max(0, Double(size - 54) / 176_400)
        return Track(id: number, title: title, url: url, duration: duration)
    }

    // MARK: - 再生操作

    func play(index: Int) {
        guard tracks.indices.contains(index) else { return }
        stopTimer()
        audioPlayer?.stop()
        do {
            let p = try AVAudioPlayer(contentsOf: tracks[index].url)
            p.delegate = self
            p.volume = volume
            p.prepareToPlay()
            p.play()
            audioPlayer = p
            currentIndex = index
            elapsed = 0
            isPlaying = true
            message = nil
            startTimer()
        } catch {
            message = "Couldn't play: \(error.localizedDescription)"
            isPlaying = false
        }
        updateNowPlaying()
    }

    func togglePlayPause() {
        if audioPlayer?.isPlaying == true { pause() } else { resume() }
    }

    /// 再生(止まってたら1曲目から、一時停止中なら続きから)
    func resume() {
        if !isPlaying && !tracks.isEmpty { playSoundEffect(.play) }
        guard let p = audioPlayer else {
            if !tracks.isEmpty { play(index: currentIndex ?? 0) }
            return
        }
        guard !p.isPlaying else { return }
        p.play()
        isPlaying = true
        startTimer()
        updateNowPlaying()
    }

    func pause() {
        guard let p = audioPlayer, p.isPlaying else { return }
        playSoundEffect(.pause)
        p.pause()
        elapsed = p.currentTime
        isPlaying = false
        stopTimer()
        updateNowPlaying()
    }

    func next() {
        guard let i = currentIndex else { play(index: 0); return }
        if i + 1 < tracks.count { play(index: i + 1) } else { stop() }
    }

    func previous() {
        guard let i = currentIndex else { play(index: 0); return }
        if elapsed > 3 || i == 0 {
            seek(to: 0)
        } else {
            play(index: i - 1)
        }
    }

    func seek(to time: TimeInterval) {
        guard let p = audioPlayer else { return }
        p.currentTime = max(0, min(time, p.duration))
        elapsed = p.currentTime
        updateNowPlaying()
    }

    func stop() {
        stopTimer()
        audioPlayer?.stop()
        audioPlayer = nil
        isPlaying = false
        currentIndex = nil
        elapsed = 0
        updateNowPlaying()
    }

    func eject() {
        guard let url = discURL else { return }
        stop()
        do {
            try NSWorkspace.shared.unmountAndEjectDevice(at: url)
        } catch {
            message = "Couldn't eject: \(error.localizedDescription)"
        }
    }

    /// 無音を鳴らしてから Now Playing を出し直し、メディアキーをこのアプリに向ける。
    func claimMediaKeys() {
        guard !tracks.isEmpty, !isPlaying else { return }
        updateNowPlaying()
        soundEffects.playSilence()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.updateNowPlaying()
        }
    }

    private func playSoundEffect(_ kind: SoundEffects.Kind) {
        guard soundEffectsEnabled else { return }
        soundEffects.play(kind, volume: volume)
    }

    // MARK: - タイマー / デリゲート

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let p = self.audioPlayer else { return }
                self.elapsed = p.currentTime
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.next() }
    }
}
