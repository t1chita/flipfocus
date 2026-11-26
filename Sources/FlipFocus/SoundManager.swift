import AppKit
import AVFoundation
import SwiftUI

// MARK: - Catalogs

protocol SoundOption: CaseIterable, Identifiable, Hashable, RawRepresentable where RawValue == String {
    var name: String { get }
    var symbol: String { get }
}

extension SoundOption {
    var id: String { rawValue }
}

enum AlarmSound: String, SoundOption {
    case chime, bell, marimba, ding, digital, gong, harp, musicBox, rising, arcade, bowl, fanfare
    case glass, hero, ping, submarine, purr, funk, blow, bottle

    static var synthesized: [AlarmSound] { allCases.filter { $0.systemName == nil } }
    static var system: [AlarmSound] { allCases.filter { $0.systemName != nil } }

    var systemName: String? {
        switch self {
        case .glass: "Glass"
        case .hero: "Hero"
        case .ping: "Ping"
        case .submarine: "Submarine"
        case .purr: "Purr"
        case .funk: "Funk"
        case .blow: "Blow"
        case .bottle: "Bottle"
        default: nil
        }
    }

    var name: String {
        switch self {
        case .chime: "Chime"
        case .bell: "Church Bell"
        case .marimba: "Marimba"
        case .ding: "Kitchen Ding"
        case .digital: "Digital Alarm"
        case .gong: "Gong"
        case .harp: "Harp"
        case .musicBox: "Music Box"
        case .rising: "Rising Tones"
        case .arcade: "Arcade Win"
        case .bowl: "Singing Bowl"
        case .fanfare: "Fanfare"
        default: systemName ?? rawValue
        }
    }

    var symbol: String {
        switch self {
        case .chime: "bell.and.waves.left.and.right"
        case .bell: "bell.fill"
        case .marimba: "pianokeys"
        case .ding: "frying.pan"
        case .digital: "alarm"
        case .gong: "circle.circle"
        case .harp: "music.quarternote.3"
        case .musicBox: "music.note"
        case .rising: "arrow.up.right"
        case .arcade: "gamecontroller"
        case .bowl: "circle.bottomhalf.filled"
        case .fanfare: "party.popper"
        default: "macwindow"
        }
    }
}

enum TickSound: String, SoundOption {
    case off, flap, click, wood, clock, typewriter, drip, heartbeat

    var name: String {
        switch self {
        case .off: "Off"
        case .flap: "Flip Flap"
        case .click: "Soft Click"
        case .wood: "Woodblock"
        case .clock: "Tick-Tock"
        case .typewriter: "Typewriter"
        case .drip: "Water Drip"
        case .heartbeat: "Heartbeat"
        }
    }

    var symbol: String {
        switch self {
        case .off: "speaker.slash"
        case .flap: "rectangle.split.1x2"
        case .click: "cursorarrow.click"
        case .wood: "square.stack.3d.down.forward"
        case .clock: "clock"
        case .typewriter: "keyboard"
        case .drip: "drop"
        case .heartbeat: "heart"
        }
    }
}

enum ClickSound: String, SoundOption {
    case off, soft, pop, wood, glass, bubble

    var name: String {
        switch self {
        case .off: "Off"
        case .soft: "Soft"
        case .pop: "Pop"
        case .wood: "Wood"
        case .glass: "Glass"
        case .bubble: "Bubble"
        }
    }

    var symbol: String {
        switch self {
        case .off: "speaker.slash"
        case .soft: "hand.tap"
        case .pop: "circle.dotted"
        case .wood: "square.fill"
        case .glass: "wineglass"
        case .bubble: "bubbles.and.sparkles"
        }
    }
}

enum Ambience: String, SoundOption {
    case off, rain, ocean, fire, brown, pink, white, drone

    var code: Int32 {
        switch self {
        case .off: 0
        case .white: 1
        case .pink: 2
        case .brown: 3
        case .rain: 4
        case .ocean: 5
        case .fire: 6
        case .drone: 7
        }
    }

    var name: String {
        switch self {
        case .off: "Off"
        case .rain: "Rain"
        case .ocean: "Ocean"
        case .fire: "Fireplace"
        case .brown: "Brown Noise"
        case .pink: "Pink Noise"
        case .white: "White Noise"
        case .drone: "Deep Space"
        }
    }

    var symbol: String {
        switch self {
        case .off: "speaker.slash"
        case .rain: "cloud.rain"
        case .ocean: "water.waves"
        case .fire: "flame"
        case .brown: "waveform.path"
        case .pink: "waveform"
        case .white: "waveform.badge.plus"
        case .drone: "moon.stars"
        }
    }
}

// MARK: - Real-time ambience generator

/// Renders endless procedural ambience on the audio thread. Plain stored values only, no allocation.
final class AmbientGenerator {
    var kind: Int32 = 0
    var target: Float = 0

    private var gain: Float = 0
    private var seed: UInt32 = 0x9E37_79B9
    private var b0: Float = 0, b1: Float = 0, b2: Float = 0, b3: Float = 0, b4: Float = 0, b5: Float = 0, b6: Float = 0
    private var brown: Float = 0
    private var lowA: Float = 0, lowB: Float = 0
    private var t: Double = 0
    private var dropEnv: Float = 0, dropPhase: Float = 0, dropFreq: Float = 3000
    private var crackEnv: Float = 0, popEnv: Float = 0

    @inline(__always) private func rand() -> Float {
        seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5
        return Float(seed) / Float(UInt32.max)
    }

    func render(_ n: Int, into out: UnsafeMutablePointer<Float>) {
        let dt = 1.0 / 44_100.0
        for i in 0..<n {
            gain += (target - gain) * 0.00004   // ~0.6 s fade
            if gain < 0.0002 && target == 0 {
                out[i] = 0
                continue
            }
            let w = rand() * 2 - 1
            // Pink noise (Paul Kellet) and brown noise are shared building blocks.
            b0 = 0.99886 * b0 + w * 0.0555179
            b1 = 0.99332 * b1 + w * 0.0750759
            b2 = 0.96900 * b2 + w * 0.1538520
            b3 = 0.86650 * b3 + w * 0.3104856
            b4 = 0.55000 * b4 + w * 0.5329522
            b5 = -0.7616 * b5 - w * 0.0168980
            let pink = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362) * 0.11
            b6 = w * 0.115926
            brown = (brown + 0.02 * w) / 1.02

            var s: Float = 0
            switch kind {
            case 1:
                s = w * 0.22
            case 2:
                s = pink * 0.7
            case 3:
                s = brown * 3.2
            case 4: // rain: hissy wash + random droplets
                lowA += 0.055 * (pink - lowA)
                s = (pink - lowA) * 0.8 + brown * 1.0
                if rand() < 0.0005 {
                    dropEnv = 0.15 + 0.45 * rand()
                    dropFreq = 1800 + 3500 * rand()
                }
                dropPhase += dropFreq / 44_100
                if dropPhase > 1 { dropPhase -= 1 }
                s += sinf(2 * .pi * dropPhase) * dropEnv * 0.25
                dropEnv *= 0.9975
            case 5: // ocean: brown noise swelling like waves
                let l = 0.5 + 0.5 * sin(2 * .pi * t / 9 + 0.6 * sin(2 * .pi * t / 23))
                let env = Float(0.3 + 0.7 * l * l)
                lowB += 0.2 * (w - lowB)
                s = brown * 6.5 * env + lowB * env * env * 0.2
            case 6: // fireplace: low rumble + crackles + pops
                lowA += 0.01 * (brown - lowA)
                s = lowA * 6
                if rand() < 0.00022 { crackEnv = 0.3 + 0.7 * rand() }
                if rand() < 0.0018 { popEnv = 0.05 + 0.12 * rand() }
                s += w * crackEnv * 0.7 + w * popEnv
                crackEnv *= 0.993
                popEnv *= 0.95
            case 7: // deep space drone
                let lfo = 0.8 + 0.2 * sin(2 * .pi * t / 7)
                s = Float((sin(2 * .pi * 55 * t) * 0.35 + sin(2 * .pi * 82.4 * t) * 0.2
                           + sin(2 * .pi * 110.6 * t) * 0.15) * lfo) + pink * 0.04
            default:
                s = 0
            }
            out[i] = max(-1, min(1, s * gain))
            t += dt
        }
    }
}

// MARK: - Manager

@MainActor
final class SoundManager: ObservableObject {
    static let shared = SoundManager()

    enum UIAction { case start, pause, reset, skip, select }

    @Published var enabled: Bool { didSet { save(enabled, "snd.enabled"); applyAmbience() } }
    @Published var masterVolume: Double { didSet { save(masterVolume, "snd.master"); engine.mainMixerNode.outputVolume = Float(masterVolume) } }
    @Published var focusAlarm: AlarmSound { didSet { save(focusAlarm.rawValue, "snd.focusAlarm") } }
    @Published var breakAlarm: AlarmSound { didSet { save(breakAlarm.rawValue, "snd.breakAlarm") } }
    @Published var alarmVolume: Double { didSet { save(alarmVolume, "snd.alarmVol") } }
    @Published var tick: TickSound { didSet { save(tick.rawValue, "snd.tick") } }
    @Published var tickVolume: Double { didSet { save(tickVolume, "snd.tickVol") } }
    @Published var click: ClickSound { didSet { save(click.rawValue, "snd.click") } }
    @Published var finalCountdown: Bool { didSet { save(finalCountdown, "snd.final") } }
    @Published var ambience: Ambience { didSet { save(ambience.rawValue, "snd.ambience"); applyAmbience() } }
    @Published var ambienceVolume: Double { didSet { save(ambienceVolume, "snd.ambVol"); applyAmbience() } }
    @Published var ambienceDuringBreaks: Bool { didSet { save(ambienceDuringBreaks, "snd.ambBreaks"); applyAmbience() } }
    @Published private(set) var ambiencePlaying = false

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayer = 0
    private var cache: [String: AVAudioPCMBuffer] = [:]
    private let ambient = AmbientGenerator()
    private var timerRunning = false, onBreak = false, previewing = false
    private var previewWork: DispatchWorkItem?
    private var systemSound: NSSound?

    private init() {
        let d = UserDefaults.standard
        d.register(defaults: [
            "snd.enabled": true, "snd.master": 0.9, "snd.focusAlarm": AlarmSound.chime.rawValue,
            "snd.breakAlarm": AlarmSound.marimba.rawValue, "snd.alarmVol": 0.9,
            "snd.tick": TickSound.flap.rawValue, "snd.tickVol": 0.25, "snd.click": ClickSound.soft.rawValue,
            "snd.final": true, "snd.ambience": Ambience.off.rawValue, "snd.ambVol": 0.5, "snd.ambBreaks": false,
        ])
        enabled = d.bool(forKey: "snd.enabled")
        masterVolume = d.double(forKey: "snd.master")
        focusAlarm = AlarmSound(rawValue: d.string(forKey: "snd.focusAlarm") ?? "") ?? .chime
        breakAlarm = AlarmSound(rawValue: d.string(forKey: "snd.breakAlarm") ?? "") ?? .marimba
        alarmVolume = d.double(forKey: "snd.alarmVol")
        tick = TickSound(rawValue: d.string(forKey: "snd.tick") ?? "") ?? .flap
        tickVolume = d.double(forKey: "snd.tickVol")
        click = ClickSound(rawValue: d.string(forKey: "snd.click") ?? "") ?? .soft
        finalCountdown = d.bool(forKey: "snd.final")
        ambience = Ambience(rawValue: d.string(forKey: "snd.ambience") ?? "") ?? .off
        ambienceVolume = d.double(forKey: "snd.ambVol")
        ambienceDuringBreaks = d.bool(forKey: "snd.ambBreaks")
        setUpEngine()
    }

    private func save(_ value: Any, _ key: String) { UserDefaults.standard.set(value, forKey: key) }

    private func setUpEngine() {
        for _ in 0..<8 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        let gen = ambient
        let source = AVAudioSourceNode(format: format) { _, _, frameCount, abl -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(abl)
            guard let first = buffers.first, let data = first.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            gen.render(Int(frameCount), into: data)
            for b in buffers.dropFirst() {
                if let m = b.mData { memcpy(m, data, Int(b.mDataByteSize)) }
            }
            return noErr
        }
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = Float(masterVolume)
        engine.prepare()
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.ensureRunning() }
        }
        ensureRunning()
    }

    private func ensureRunning() {
        guard !engine.isRunning else { return }
        try? engine.start()
    }

    private func buffer(_ key: String, _ make: () -> [Float]) -> AVAudioPCMBuffer? {
        if let b = cache[key] { return b }
        let samples = make()
        guard !samples.isEmpty,
              let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return nil }
        b.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { src in
            b.floatChannelData![0].update(from: src.baseAddress!, count: samples.count)
        }
        cache[key] = b
        return b
    }

    private func play(_ key: String, volume: Double, force: Bool = false, _ make: () -> [Float]) {
        guard enabled || force, volume > 0, let buf = buffer(key, make) else { return }
        ensureRunning()
        guard engine.isRunning else { return }
        let p = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        p.volume = Float(volume)
        p.scheduleBuffer(buf, at: nil, options: .interrupts)
        if !p.isPlaying { p.play() }
    }

    // MARK: Public API used by the timer

    func secondTick(seconds: Int, isCountdown: Bool) {
        guard enabled else { return }
        if isCountdown && finalCountdown && (1...3).contains(seconds) {
            play("beep", volume: alarmVolume * 0.8) { Synth.beep(final: false) }
            return
        }
        playTick(tick, seconds: seconds)
    }

    func ui(_ action: UIAction) {
        let up = action == .start || action == .skip || action == .select
        let c = click
        play("click-\(c.rawValue)-\(up)", volume: action == .select ? 0.35 : 0.55) { Synth.click(c, up: up) }
    }

    func phaseEnded(wasBreak: Bool) {
        playAlarm(wasBreak ? breakAlarm : focusAlarm, force: false)
    }

    /// Called by the timer whenever running state or phase changes.
    func timerState(running: Bool, onBreak: Bool) {
        timerRunning = running
        self.onBreak = onBreak
        applyAmbience()
    }

    // MARK: Previews (always audible, even when muted)

    func preview(alarm: AlarmSound) { playAlarm(alarm, force: true) }

    func preview(tick t: TickSound) {
        for i in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.6) {
                self.playTick(t, seconds: i, force: true)
            }
        }
    }

    func preview(click c: ClickSound) {
        play("click-\(c.rawValue)-true", volume: 0.6, force: true) { Synth.click(c, up: true) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            self.play("click-\(c.rawValue)-false", volume: 0.6, force: true) { Synth.click(c, up: false) }
        }
    }

    func previewAmbience() {
        previewWork?.cancel()
        previewing = true
        applyAmbience()
        let work = DispatchWorkItem { [weak self] in
            self?.previewing = false
            self?.applyAmbience()
        }
        previewWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
    }

    // MARK: Internals

    private func playTick(_ t: TickSound, seconds: Int, force: Bool = false) {
        guard t != .off else { return }
        let variant = t == .clock ? seconds % 2 : Int.random(in: 0..<4)
        play("tick-\(t.rawValue)-\(variant)", volume: tickVolume, force: force) { Synth.tick(t, variant: variant) }
    }

    private func playAlarm(_ a: AlarmSound, force: Bool) {
        guard enabled || force else { return }
        if let name = a.systemName {
            systemSound?.stop()
            systemSound = NSSound(named: name)
            systemSound?.volume = Float(alarmVolume * masterVolume)
            systemSound?.play()
        } else {
            play("alarm-\(a.rawValue)", volume: alarmVolume, force: force) { Synth.alarm(a) }
        }
    }

    private func applyAmbience() {
        let active = previewing || (enabled && timerRunning && (!onBreak || ambienceDuringBreaks))
        if ambience != .off { ambient.kind = ambience.code }
        ambient.target = active && ambience != .off ? Float(ambienceVolume) : 0
        ambiencePlaying = active && ambience != .off
        if active { ensureRunning() }
    }
}
