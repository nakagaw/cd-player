import SwiftUI

/// メニューバーのアイコンをクリックしたときに出るパネル。これがアプリの UI 全部。
struct MenuBarPanel: View {
    @EnvironmentObject var player: CDPlayerModel
    @State private var scrubbing = false
    @State private var scrubValue: Double = 0
    @State private var showTracks = false
    @State private var volumeBeforeMute: Float = 0.8

    private var showingTracks: Bool { showTracks && !player.tracks.isEmpty }

    var body: some View {
        VStack(spacing: 14) {
            header
            // プレーヤー部分の大きさをそのまま使い、曲リストはその上に重ねて入れ替える
            // (パネルの高さが変わらず、すき間も均等になる)
            VStack(spacing: 14) {
                seekBar
                transport
                volume
            }
            .opacity(showingTracks ? 0 : 1)
            .allowsHitTesting(!showingTracks)
            .overlay {
                if showingTracks {
                    trackList.transition(.opacity)
                }
            }
            footer
            if player.mediaKeysNeedPermission && player.captureMediaKeys && !player.tracks.isEmpty {
                permissionNotice
            }
        }
        .padding(16)
        .frame(width: 300)
        .animation(.easeInOut(duration: 0.2), value: showTracks)
        .background(
            Button("Quit") { NSApp.terminate(nil) }
                .keyboardShortcut("q", modifiers: .command)
                .opacity(0)
                .allowsHitTesting(false)
        )
        .onChange(of: player.tracks.isEmpty) { empty in
            if empty { showTracks = false }
        }
    }

    // 曲名を大きく、ディスク名を小さく
    private var header: some View {
        HStack(spacing: 12) {
            Lucide(player.isPlaying ? "audio-lines" : "disc-3", size: 22)
                .foregroundStyle(player.tracks.isEmpty ? Color.secondary : Color.accentColor)
                .frame(width: 44, height: 44)
                .glassCircle()
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(player.message == nil ? Color.secondary : Color.red)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private var title: String {
        if let track = player.currentTrack { return track.title }
        if player.tracks.isEmpty { return "No disc" }
        return "\(player.tracks.count) tracks"
    }

    private var subtitle: String {
        if let message = player.message { return message }
        guard let disc = player.discName else { return "Insert an audio CD" }
        if let track = player.currentTrack { return "\(disc) · \(track.id)/\(player.tracks.count)" }
        return disc
    }

    private var seekBar: some View {
        let duration = player.currentTrack?.duration ?? 0
        return VStack(spacing: 2) {
            Slider(
                value: Binding(
                    get: { scrubbing ? scrubValue : player.elapsed },
                    set: { scrubValue = $0 }
                ),
                in: 0...max(duration, 1),
                onEditingChanged: { editing in
                    if editing {
                        scrubValue = player.elapsed
                        scrubbing = true
                    } else {
                        player.seek(to: scrubValue)
                        scrubbing = false
                    }
                }
            )
            .controlSize(.mini)
            .disabled(player.currentTrack == nil)
            HStack {
                // 曲を選ぶまでは時間を出さへん
                Text(player.currentTrack == nil ? "--:--" : formatTime(scrubbing ? scrubValue : player.elapsed))
                Spacer()
                Text(player.currentTrack == nil ? "--:--" : "-" + formatTime(max(0, duration - (scrubbing ? scrubValue : player.elapsed))))
            }
            .font(.system(size: 10, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.secondary)
        }
    }

    private var transport: some View {
        GlassGroup(spacing: 20) {
            HStack(spacing: 20) {
                Button { player.previous() } label: {
                    Lucide("skip-back", size: 18).frame(width: 40, height: 40).glassCircle()
                }
                .keyboardShortcut(.leftArrow, modifiers: [])
                .help("Previous")

                Button { player.togglePlayPause() } label: {
                    Lucide(player.isPlaying ? "pause" : "play", size: 24)
                        .frame(width: 58, height: 58)
                        .glassCircle(prominent: true)
                }
                .keyboardShortcut(.space, modifiers: [])
                .help(player.isPlaying ? "Pause" : "Play")

                Button { player.next() } label: {
                    Lucide("skip-forward", size: 18).frame(width: 40, height: 40).glassCircle()
                }
                .keyboardShortcut(.rightArrow, modifiers: [])
                .help("Next")
            }
        }
        .buttonStyle(.plain)
        .disabled(player.tracks.isEmpty)
    }

    private var volumeIcon: String {
        switch player.volume {
        case 0: return "volume-x"
        case ..<0.34: return "volume"
        case ..<0.67: return "volume-1"
        default: return "volume-2"
        }
    }

    private var volume: some View {
        HStack(spacing: 10) {
            Button {
                if player.volume > 0 {
                    volumeBeforeMute = player.volume
                    player.volume = 0
                } else {
                    player.volume = volumeBeforeMute > 0 ? volumeBeforeMute : 0.8
                }
            } label: {
                Lucide(volumeIcon, size: 15).foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help(player.volume == 0 ? "Unmute" : "Mute")
            Slider(value: $player.volume, in: 0...1)
                .controlSize(.mini)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .glassCard(cornerRadius: 14)
    }

    private var trackList: some View {
        ScrollView {
            VStack(spacing: 2) {
                ForEach(Array(player.tracks.enumerated()), id: \.element.id) { index, track in
                    let current = player.currentIndex == index
                    Button { player.play(index: index) } label: {
                        HStack(spacing: 10) {
                            Group {
                                if current {
                                    Lucide(player.isPlaying ? "audio-lines" : "pause", size: 13)
                                        .foregroundStyle(Color.accentColor)
                                } else {
                                    Text("\(track.id)").foregroundStyle(.secondary)
                                }
                            }
                            .frame(width: 18, alignment: .trailing)
                            Text(track.title)
                                .fontWeight(current ? .semibold : .regular)
                                .lineLimit(1)
                            Spacer()
                            Text(formatTime(track.duration)).foregroundStyle(.secondary)
                        }
                        .font(.system(size: 12, design: .rounded))
                        .monospacedDigit()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(current ? Color.accentColor.opacity(0.18) : .clear)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassCard()
    }

    // メディアキーの横取りにアクセシビリティの許可が要るときの案内
    private var permissionNotice: some View {
        HStack(spacing: 8) {
            Text("Allow Accessibility to capture media keys")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Spacer(minLength: 0)
            Button("Open") { player.openAccessibilitySettings() }
                .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .glassCard(cornerRadius: 12)
    }

    private var footer: some View {
        GlassGroup(spacing: 10) {
            HStack(spacing: 10) {
                Button { showTracks.toggle() } label: {
                    Lucide("list-music", size: 15)
                        .foregroundStyle(showTracks ? Color.accentColor : Color.primary)
                        .frame(width: 32, height: 32).glassCircle()
                }
                .help("Tracks")
                .disabled(player.tracks.isEmpty)

                Spacer()

                Button { player.eject() } label: {
                    Lucide("eject", size: 15).frame(width: 32, height: 32).glassCircle()
                }
                .help("Eject")
                .disabled(player.discURL == nil)

            }
        }
        .buttonStyle(.plain)
    }
}

func formatTime(_ t: TimeInterval) -> String {
    guard t.isFinite, t >= 0 else { return "0:00" }
    let s = Int(t.rounded(.down))
    return String(format: "%d:%02d", s / 60, s % 60)
}

