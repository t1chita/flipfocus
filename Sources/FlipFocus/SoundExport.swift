import AVFoundation
import Foundation

/// Debug helper: `FLIPFOCUS_EXPORT_SOUNDS=/some/dir FlipFocus` writes every generated sound as WAV and exits.
enum SoundExport {
    static func runIfRequested() {
        guard let dir = ProcessInfo.processInfo.environment["FLIPFOCUS_EXPORT_SOUNDS"] else { return }
        let url = URL(fileURLWithPath: dir)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        for a in AlarmSound.synthesized { write(Synth.alarm(a), to: url.appendingPathComponent("alarm-\(a.rawValue).wav")) }
        for t in TickSound.allCases where t != .off {
            var seq: [Float] = []
            for i in 0..<4 { Synth.mix(&seq, Synth.tick(t, variant: i), at: Double(i) * 0.5, gain: 0.6) }
            write(seq, to: url.appendingPathComponent("tick-\(t.rawValue).wav"))
        }
        for c in ClickSound.allCases where c != .off {
            var seq = Synth.click(c, up: true)
            Synth.mix(&seq, Synth.click(c, up: false), at: 0.35)
            write(seq, to: url.appendingPathComponent("click-\(c.rawValue).wav"))
        }
        for a in Ambience.allCases where a != .off {
            let gen = AmbientGenerator()
            gen.kind = a.code
            gen.target = 0.6
            var out = [Float](repeating: 0, count: 44_100 * 6)
            out.withUnsafeMutableBufferPointer { gen.render($0.count, into: $0.baseAddress!) }
            write(out, to: url.appendingPathComponent("ambience-\(a.rawValue).wav"))
        }
        write(Synth.beep(final: false), to: url.appendingPathComponent("beep.wav"))
        exit(0)
    }

    private static func write(_ samples: [Float], to url: URL) {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let file = try? AVAudioFile(forWriting: url, settings: format.settings) else { return }
        buf.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { buf.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count) }
        try? file.write(from: buf)
    }
}
