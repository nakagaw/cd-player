import AVFoundation

/// 再生・一時停止のときに鳴らす小さな「ポロン」。音声ファイルは使わず、コードで合成する。
/// CD の音とは別の AVAudioEngine で鳴らすので、CD の再生を止めたり小さくしたりはせえへん。
final class SoundEffects {
    enum Kind { case play, pause }

    static let sampleRate: Double = 44_100
    /// ピークを -18 dBFS くらいに
    static let peak: Float = 0.126

    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
    private lazy var buffers: [Kind: AVAudioPCMBuffer] = [
        .play: Self.makeBuffer(Self.render(.play), format: format),
        .pause: Self.makeBuffer(Self.render(.pause), format: format),
    ]

    init() {
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
    }

    func play(_ kind: Kind, volume: Float) {
        guard let buffer = buffers[kind] else { return }
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        node.stop()
        node.volume = volume
        node.scheduleBuffer(buffer, at: nil, options: [.interrupts])
        node.play()
    }

    /// 無音を少しだけ鳴らす。macOS は実際に音を出したアプリを「再生中」の候補にするので、
    /// CD を見つけたときにこれを鳴らして、メディアキーがミュージックに行かへんようにする。
    func playSilence(seconds: Double = 0.5) {
        let buffer = Self.makeBuffer([Float](repeating: 0, count: Int(seconds * Self.sampleRate)), format: format)
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        node.stop()
        node.volume = 1
        node.scheduleBuffer(buffer, at: nil, options: [.interrupts])
        node.play()
    }

    // MARK: - 合成

    /// 2つの音をはじくように重ねる。play は上がる(E6→B6)、pause は下がる(B6→E6)。
    static func render(_ kind: Kind) -> [Float] {
        let e6 = 1318.51, b6 = 1975.53
        let notes: [(freq: Double, start: Double)] = kind == .play
            ? [(e6, 0), (b6, 0.07)]
            : [(b6, 0), (e6, 0.07)]
        let length = 0.6
        var samples = [Float](repeating: 0, count: Int(length * sampleRate))
        let attack = 0.005
        let decay = 0.08 // 時定数。250ms あたりで聞こえへんくらいまで減る
        for note in notes {
            let start = Int(note.start * sampleRate)
            for i in start..<samples.count {
                let t = Double(i - start) / sampleRate
                let env = (t < attack ? t / attack : 1) * exp(-t / decay)
                let phase = 2 * Double.pi * note.freq * t
                samples[i] += Float(env * (sin(phase) + 0.2 * sin(2 * phase)))
            }
        }
        let maxValue = samples.map(abs).max() ?? 1
        return samples.map { $0 / maxValue * peak }
    }

    static func makeBuffer(_ samples: [Float], format: AVAudioFormat) -> AVAudioPCMBuffer {
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))!
        buffer.frameLength = buffer.frameCapacity
        samples.withUnsafeBufferPointer { src in
            buffer.floatChannelData![0].update(from: src.baseAddress!, count: samples.count)
        }
        return buffer
    }
}
