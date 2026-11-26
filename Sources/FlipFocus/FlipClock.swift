import SwiftUI

// MARK: - One half of a split-flap card

private struct DigitHalf: View {
    enum Part { case top, bottom }

    let text: String
    let part: Part
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let r = width * 0.16
        let shape = part == .top
            ? UnevenRoundedRectangle(topLeadingRadius: r, bottomLeadingRadius: 0,
                                     bottomTrailingRadius: 0, topTrailingRadius: r, style: .continuous)
            : UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: r,
                                     bottomTrailingRadius: r, topTrailingRadius: 0, style: .continuous)

        Text(text)
            .font(.system(size: height * 0.76, weight: .semibold, design: .default))
            .monospacedDigit()
            .foregroundStyle(Theme.ink)
            .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
            .frame(width: width, height: height)
            .frame(width: width, height: height / 2, alignment: part == .top ? .top : .bottom)
            .clipped()
            .background(
                shape.fill(LinearGradient(
                    colors: part == .top ? [Theme.cardTop, Theme.cardMid] : [Theme.cardMid, Theme.cardBottom],
                    startPoint: .top, endPoint: .bottom))
            )
            .clipShape(shape)
    }
}

// MARK: - Split-flap digit

/// A single split-flap digit. When `value` changes, the top flap falls forward
/// revealing the new digit, then the bottom flap lands with a small bounce.
struct FlipDigit: View {
    let value: String
    let width: CGFloat
    let height: CGFloat
    /// Delay used to cascade multi-digit changes (odometer feel).
    var delay: Double = 0

    @State private var current: String
    @State private var previous: String
    @State private var topAngle: Double = 0
    @State private var bottomAngle: Double = 0
    @State private var token = 0

    init(value: String, width: CGFloat, height: CGFloat, delay: Double = 0) {
        self.value = value
        self.width = width
        self.height = height
        self.delay = delay
        _current = State(initialValue: value)
        _previous = State(initialValue: value)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                DigitHalf(text: current, part: .top, width: width, height: height)
                DigitHalf(text: previous, part: .top, width: width, height: height)
                    .overlay(Color.black.opacity(min(0.6, -topAngle / 90 * 0.6)))
                    .rotation3DEffect(.degrees(topAngle), axis: (x: 1, y: 0, z: 0),
                                      anchor: .bottom, perspective: 0.5)
            }
            .zIndex(topAngle < -1 ? 1 : 0)

            ZStack {
                DigitHalf(text: previous, part: .bottom, width: width, height: height)
                    .overlay(Color.black.opacity(bottomAngle > 1 ? (1 - bottomAngle / 90) * 0.35 : 0))
                DigitHalf(text: current, part: .bottom, width: width, height: height)
                    .overlay(Color.black.opacity(max(0, bottomAngle / 90) * 0.55))
                    .rotation3DEffect(.degrees(bottomAngle), axis: (x: 1, y: 0, z: 0),
                                      anchor: .top, perspective: 0.5)
                    .opacity(bottomAngle >= 89.5 ? 0 : 1)
            }
        }
        .overlay {
            // Center split + side hinges, like a real flip clock.
            ZStack {
                Rectangle()
                    .fill(Color.black.opacity(0.8))
                    .frame(height: max(1, height * 0.014))
                HStack {
                    Capsule().fill(Theme.hinge).frame(width: width * 0.045, height: height * 0.1)
                    Spacer()
                    Capsule().fill(Theme.hinge).frame(width: width * 0.045, height: height * 0.1)
                }
            }
            .allowsHitTesting(false)
        }
        .frame(width: width, height: height)
        .shadow(color: .black.opacity(0.45), radius: height * 0.05, y: height * 0.03)
        .onChange(of: value) { _, new in flip(to: new) }
    }

    private func flip(to new: String) {
        guard new != current else { return }
        token += 1
        let t = token
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            previous = current
            current = new
            topAngle = 0
            bottomAngle = 90
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.01 + delay) {
            guard t == token else { return }
            withAnimation(.easeIn(duration: 0.2)) { topAngle = -90 }
            withAnimation(.interpolatingSpring(stiffness: 280, damping: 14).delay(0.2)) { bottomAngle = 0 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9 + delay) {
            guard t == token else { return }
            withTransaction(instant) {
                previous = current
                topAngle = 0
            }
        }
    }
}

// MARK: - Colon

private struct ClockColon: View {
    let height: CGFloat
    let scale: CGFloat
    let dim: Bool

    var body: some View {
        VStack(spacing: height * 0.24) {
            Circle().frame(width: 7 * scale, height: 7 * scale)
            Circle().frame(width: 7 * scale, height: 7 * scale)
        }
        .foregroundStyle(Theme.faint)
        .opacity(dim ? 0.35 : 1)
        .animation(.easeInOut(duration: 0.45), value: dim)
        .frame(height: height)
    }
}

// MARK: - Full clock card

struct FlipClockCard: View {
    var title: String
    var label: String
    var groups: [String]
    var units: [String]? = nil
    var pillColor: Color
    var blink = false
    var scale: CGFloat = 1
    var showsPill = true

    static let digitW: CGFloat = 62
    static let digitH: CGFloat = 92

    /// Width of the card at scale 1 — used to fit the clock to its container.
    static func baseWidth(groups: [String]) -> CGFloat {
        let digits = groups.reduce(0) { $0 + $1.count }
        let digitGaps = CGFloat(digits - groups.count) * 6
        let colons = CGFloat(max(0, groups.count - 1)) * (7 + 12 * 2)
        return CGFloat(digits) * digitW + digitGaps + colons + 30 * 2
    }

    private struct Group: Identifiable {
        let id: Int
        let value: String
        let unit: String?
        let isFirst: Bool
    }

    var body: some View {
        let s = scale
        let w = Self.digitW * s, h = Self.digitH * s
        let items = groups.enumerated().map { i, v in
            Group(id: groups.count - i, value: v,
                  unit: units.flatMap { i < $0.count ? $0[i] : nil }, isFirst: i == 0)
        }

        VStack(spacing: 16 * s) {
            Text(title)
                .font(.system(size: 15 * s, weight: .heavy))
                .tracking(3 * s)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .contentTransition(.opacity)

            HStack(alignment: .top, spacing: 12 * s) {
                ForEach(items) { item in
                    HStack(alignment: .top, spacing: 12 * s) {
                        if !item.isFirst {
                            ClockColon(height: h, scale: s, dim: blink)
                        }
                        VStack(spacing: 7 * s) {
                            HStack(spacing: 6 * s) {
                                let chars = Array(item.value).map(String.init)
                                ForEach(Array(chars.enumerated()), id: \.offset) { idx, ch in
                                    // Rightmost digits flip first, then cascade left.
                                    let fromRight = (item.id - 1) * 2 + (chars.count - 1 - idx)
                                    FlipDigit(value: ch, width: w, height: h, delay: Double(fromRight) * 0.045)
                                }
                            }
                            if let unit = item.unit {
                                Text(unit)
                                    .font(.system(size: 9 * s, weight: .bold))
                                    .tracking(2 * s)
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                    }
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.5, anchor: .trailing).combined(with: .opacity),
                        removal: .scale(scale: 0.5, anchor: .leading).combined(with: .opacity)))
                }
            }
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: groups.count)

            if showsPill {
                ZStack {
                    Text(label)
                        .id(label)
                        .transition(.asymmetric(
                            insertion: .move(edge: .bottom).combined(with: .opacity),
                            removal: .move(edge: .top).combined(with: .opacity)))
                }
                .font(.system(size: 10.5 * s, weight: .heavy))
                .tracking(1.4 * s)
                .foregroundStyle(Color.black.opacity(0.82))
                .padding(.horizontal, 12 * s)
                .padding(.vertical, 4 * s)
                .background(Capsule().fill(pillColor))
                .clipShape(Capsule())
                .animation(.spring(response: 0.45, dampingFraction: 0.8), value: label)
                .animation(.easeInOut(duration: 0.5), value: pillColor)
            }
        }
        .padding(.horizontal, 30 * s)
        .padding(.top, 20 * s)
        .padding(.bottom, showsPill ? 18 * s : 24 * s)
        .background(
            RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
                .fill(LinearGradient(colors: [Theme.panelTop, Theme.panelBottom],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(
                    RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.06), lineWidth: 1)
                )
        )
    }
}
