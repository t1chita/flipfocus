import Foundation

/// Tiny offline synthesizer. Every sound effect in the app is generated here, so there are no audio assets.
enum Synth {
    static let sr = 44_100.0
    typealias Partial = (ratio: Double, amp: Double, decay: Double)

    static let bellPartials: [Partial] = [(1, 1, 1), (2.0, 0.45, 0.7), (2.76, 0.3, 0.5), (5.4, 0.15, 0.3), (8.93, 0.06, 0.2)]

    // MARK: Building blocks

    static func mix(_ dst: inout [Float], _ src: [Float], at t: Double, gain: Float = 1) {
        let off = max(0, Int(t * sr))
        if dst.count < off + src.count {
            dst += [Float](repeating: 0, count: off + src.count - dst.count)
        }
        for i in 0..<src.count { dst[off + i] += src[i] * gain }
    }

    /// Sum of exponentially decaying sine partials.
    static func tone(_ f: Double, dur: Double, decay: Double, partials: [Partial] = [(1, 1, 1)],
                     attack: Double = 0.002) -> [Float] {
        let n = Int(dur * sr)
        var out = [Float](repeating: 0, count: n)
        for p in partials where f * p.ratio < sr / 2 {
            let w = 2 * Double.pi * f * p.ratio / sr
            let k = exp(-1 / (decay * p.decay * sr))
            var env = p.amp, ph = 0.0
            for i in 0..<n {
                out[i] += Float(sin(ph) * env)
                ph += w
                env *= k
                if env < 1e-5 { break }
            }
        }
        applyAttack(&out, attack)
        fadeTail(&out)
        return out
    }

    /// Filtered noise burst with exponential decay.
    static func noise(dur: Double, decay: Double, lp: Double = 12_000, hp: Double = 20, seed: UInt32 = 1) -> [Float] {
        let n = Int(dur * sr)
        var out = [Float](repeating: 0, count: n)
        var rng = seed &* 2_654_435_761 | 1
        let k = exp(-1 / (decay * sr))
        let aL = Float(1 - exp(-2 * .pi * lp / sr)), aH = Float(1 - exp(-2 * .pi * hp / sr))
        var env = 1.0, low: Float = 0, low2: Float = 0
        for i in 0..<n {
            rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5
            let w = Float(rng) / Float(UInt32.max) * 2 - 1
            low += aL * (w - low)
            low2 += aH * (low - low2)
            out[i] = (low - low2) * Float(env)
            env *= k
        }
        fadeTail(&out)
        return out
    }

    /// Sine with an exponential pitch glide.
    static func sweep(_ f0: Double, _ f1: Double, dur: Double, decay: Double) -> [Float] {
        let n = Int(dur * sr)
        var out = [Float](repeating: 0, count: n)
        var ph = 0.0, env = 1.0
        let k = exp(-1 / (decay * sr))
        for i in 0..<n {
            let f = f0 * pow(f1 / f0, Double(i) / Double(n))
            ph += 2 * .pi * f / sr
            out[i] = Float(sin(ph) * env)
            env *= k
        }
        applyAttack(&out, 0.001)
        fadeTail(&out)
        return out
    }

    /// Band-limited-ish pulse wave (additive), for retro / digital sounds.
    static func pulse(_ f: Double, dur: Double, decay: Double, duty: Double = 0.5) -> [Float] {
        var partials: [Partial] = []
        var k = 1
        while Double(k) * f < 6000 {
            let amp = abs(sin(Double.pi * Double(k) * duty)) / Double(k)
            if amp > 0.01 { partials.append((Double(k), amp, 1)) }
            k += 1
        }
        return tone(f, dur: dur, decay: decay, partials: partials, attack: 0.002)
    }

    /// Brass-like sawtooth (additive).
    static func saw(_ f: Double, dur: Double, decay: Double, attack: Double = 0.02) -> [Float] {
        var partials: [Partial] = []
        for k in 1...10 {
            let n = Double(k)
            partials.append((ratio: n, amp: 1.0 / n, decay: 1.0 / (1.0 + n * 0.15)))
        }
        return tone(f, dur: dur, decay: decay, partials: partials, attack: attack)
    }

    /// Karplus–Strong plucked string.
    static func pluck(_ f: Double, dur: Double, damping: Float = 0.996, seed: UInt32 = 7) -> [Float] {
        let n = Int(dur * sr), period = max(2, Int(sr / f))
        var ring = [Float](repeating: 0, count: period)
        var rng = seed | 1
        for i in 0..<period {
            rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5
            ring[i] = Float(rng) / Float(UInt32.max) * 2 - 1
        }
        var out = [Float](repeating: 0, count: n)
        var idx = 0
        for i in 0..<n {
            let next = (idx + 1) % period
            let v = (ring[idx] + ring[next]) * 0.5 * damping
            out[i] = ring[idx]
            ring[idx] = v
            idx = next
        }
        fadeTail(&out)
        return out
    }

    static func applyAttack(_ s: inout [Float], _ attack: Double) {
        let a = max(1, Int(attack * sr))
        for i in 0..<min(a, s.count) { s[i] *= Float(i) / Float(a) }
    }

    static func fadeTail(_ s: inout [Float]) {
        let n = min(400, s.count)
        for i in 0..<n { s[s.count - 1 - i] *= Float(i) / Float(n) }
    }

    static func normalized(_ s: [Float], peak: Float = 0.9) -> [Float] {
        let m = s.reduce(0) { max($0, abs($1)) }
        guard m > 0 else { return s }
        return s.map { $0 * peak / m }
    }

    // MARK: Sound designs

    static func alarm(_ a: AlarmSound) -> [Float] {
        var o: [Float] = []
        switch a {
        case .chime:
            for (i, f) in [1046.5, 1318.5, 1568.0, 2093.0].enumerated() {
                mix(&o, tone(f, dur: 2.2, decay: 0.55, partials: bellPartials), at: Double(i) * 0.16, gain: 0.8)
            }
        case .bell:
            let church: [Partial] = [(0.5, 0.5, 1.6), (1, 1, 1), (1.19, 0.45, 0.8), (1.5, 0.35, 0.6),
                                     (2, 0.5, 0.5), (2.5, 0.2, 0.35), (3, 0.2, 0.3), (4.2, 0.1, 0.2)]
            mix(&o, tone(330, dur: 4, decay: 1.6, partials: church), at: 0)
            mix(&o, tone(330, dur: 3.5, decay: 1.6, partials: church), at: 1.4, gain: 0.7)
        case .marimba:
            let m: [Partial] = [(1, 1, 1), (3.93, 0.3, 0.3), (9.2, 0.08, 0.12)]
            for (i, f) in [784.0, 987.8, 1174.7, 1568.0, 1174.7, 1568.0].enumerated() {
                mix(&o, tone(f, dur: 0.9, decay: 0.3, partials: m), at: Double(i) * 0.11)
            }
        case .ding:
            let p: [Partial] = [(1, 1, 1), (2.32, 0.45, 0.6), (4.25, 0.25, 0.35), (6.63, 0.12, 0.25)]
            for i in 0..<3 { mix(&o, tone(1760, dur: 1.6, decay: 0.7, partials: p), at: Double(i) * 0.32) }
        case .digital:
            for g in 0..<2 {
                for b in 0..<4 {
                    mix(&o, pulse(2048, dur: 0.07, decay: 1), at: Double(g) * 0.75 + Double(b) * 0.13, gain: 0.5)
                }
            }
        case .gong:
            let g: [Partial] = [(1, 1, 1), (1.47, 0.7, 0.9), (2.09, 0.6, 0.8), (2.56, 0.5, 0.7),
                                (3.0, 0.4, 0.6), (3.7, 0.35, 0.5), (4.4, 0.3, 0.4), (5.3, 0.2, 0.35)]
            mix(&o, tone(92, dur: 5.5, decay: 2.4, partials: g, attack: 0.04), at: 0)
            mix(&o, noise(dur: 0.4, decay: 0.08, lp: 900), at: 0, gain: 0.4)
        case .harp:
            for (i, f) in [523.25, 659.25, 784.0, 1046.5, 1318.5, 1568.0, 2093.0].enumerated() {
                mix(&o, pluck(f, dur: 2.5, damping: 0.997, seed: UInt32(i + 3)), at: Double(i) * 0.07, gain: 0.6)
            }
        case .musicBox:
            let p: [Partial] = [(1, 1, 1), (2.0, 0.2, 0.5), (3.0, 0.08, 0.3), (5.6, 0.05, 0.1)]
            for (i, f) in [1318.5, 1568.0, 2093.0, 1975.5, 1568.0, 1760.0, 2093.0].enumerated() {
                mix(&o, tone(f, dur: 1.6, decay: 0.5, partials: p), at: Double(i) * 0.2)
            }
        case .rising:
            for (i, f) in [523.25, 659.25, 784.0].enumerated() {
                let last = i == 2
                mix(&o, tone(f, dur: last ? 1.4 : 0.6, decay: last ? 0.8 : 0.35,
                             partials: [(1, 1, 1), (2, 0.15, 0.6)], attack: 0.015), at: Double(i) * 0.14)
            }
        case .arcade:
            for (i, f) in [523.25, 659.25, 784.0, 1046.5, 1318.5, 1568.0, 2093.0].enumerated() {
                mix(&o, pulse(f, dur: 0.07, decay: 0.2, duty: 0.25), at: Double(i) * 0.055, gain: 0.45)
            }
            mix(&o, pulse(2093, dur: 0.3, decay: 0.25, duty: 0.25), at: 0.42, gain: 0.45)
        case .bowl:
            let b: [Partial] = [(1, 1, 1), (1.005, 0.8, 1), (2.71, 0.35, 0.6), (2.716, 0.3, 0.6), (5.1, 0.12, 0.35)]
            mix(&o, tone(528, dur: 6, decay: 2.4, partials: b, attack: 0.01), at: 0)
            mix(&o, noise(dur: 0.1, decay: 0.02, lp: 2000), at: 0, gain: 0.2)
        case .fanfare:
            for (f, t, d) in [(392.0, 0.0, 0.18), (523.25, 0.18, 0.18), (659.25, 0.36, 0.18), (784.0, 0.54, 1.0)] {
                mix(&o, saw(f, dur: d + 0.3, decay: d > 0.5 ? 0.7 : 0.25), at: t, gain: 0.5)
            }
        case .glass, .hero, .ping, .submarine, .purr, .funk, .blow, .bottle:
            break
        }
        // Loudness balancing: dense sounds get a lower peak, sparse ones a higher one.
        let peak: Float = a == .digital ? 0.5 : a == .harp ? 1.0 : a == .arcade ? 0.75 : 0.9
        return normalized(o, peak: peak)
    }

    static func tick(_ t: TickSound, variant v: Int) -> [Float] {
        let j = 1 + (Double(v % 4) - 1.5) * 0.04   // small pitch jitter so ticks never sound robotic
        var o: [Float] = []
        switch t {
        case .off:
            return []
        case .flap:
            o = noise(dur: 0.05, decay: 0.005, lp: 6500 * j, hp: 1400, seed: UInt32(v + 1))
            mix(&o, noise(dur: 0.03, decay: 0.003, lp: 5000 * j, hp: 1800, seed: UInt32(v + 11)), at: 0.021, gain: 0.55)
            mix(&o, tone(170 * j, dur: 0.05, decay: 0.012), at: 0, gain: 0.5)
        case .click:
            o = tone(3200 * j, dur: 0.03, decay: 0.003)
            mix(&o, noise(dur: 0.02, decay: 0.0015, lp: 9000, hp: 3000, seed: UInt32(v + 5)), at: 0, gain: 0.4)
        case .wood:
            o = tone(1150 * j, dur: 0.08, decay: 0.018, partials: [(1, 1, 1), (2.72, 0.35, 0.5)])
        case .clock:
            let tickTock = v % 2 == 0 ? 2600.0 : 1900.0
            o = tone(tickTock, dur: 0.04, decay: 0.004, partials: [(1, 1, 1), (1.6, 0.5, 0.8)])
            mix(&o, noise(dur: 0.02, decay: 0.002, lp: 8000, hp: 2000, seed: UInt32(v + 9)), at: 0, gain: 0.5)
        case .typewriter:
            o = noise(dur: 0.06, decay: 0.008, lp: 9000, hp: 2200, seed: UInt32(v + 2))
            mix(&o, tone(140 * j, dur: 0.05, decay: 0.012), at: 0, gain: 0.6)
            mix(&o, tone(3600 * j, dur: 0.06, decay: 0.02), at: 0.004, gain: 0.12)
        case .drip:
            o = sweep(500 * j, 1500 * j, dur: 0.09, decay: 0.025)
        case .heartbeat:
            o = tone(58, dur: 0.25, decay: 0.07, partials: [(1, 1, 1), (2, 0.4, 0.6)], attack: 0.004)
            mix(&o, tone(72, dur: 0.25, decay: 0.06, partials: [(1, 1, 1), (2, 0.4, 0.6)], attack: 0.004), at: 0.2, gain: 0.75)
        }
        return normalized(o)
    }

    static func click(_ c: ClickSound, up: Bool) -> [Float] {
        let o: [Float]
        switch c {
        case .off: return []
        case .soft: o = noise(dur: 0.03, decay: 0.004, lp: up ? 5000 : 3500, hp: 600, seed: up ? 3 : 4)
        case .pop: o = sweep(up ? 380 : 900, up ? 900 : 380, dur: 0.06, decay: 0.02)
        case .wood: o = tone(up ? 1000 : 760, dur: 0.07, decay: 0.015, partials: [(1, 1, 1), (2.7, 0.3, 0.5)])
        case .glass: o = tone(up ? 2600 : 2000, dur: 0.4, decay: 0.12, partials: [(1, 1, 1), (2.76, 0.2, 0.5)])
        case .bubble: o = sweep(up ? 250 : 1200, up ? 1200 : 250, dur: 0.1, decay: 0.035)
        }
        return normalized(o)
    }

    static func beep(final: Bool) -> [Float] {
        normalized(tone(final ? 1318.5 : 1046.5, dur: 0.15, decay: 0.06, partials: [(1, 1, 1), (2, 0.15, 0.5)], attack: 0.003))
    }
}
