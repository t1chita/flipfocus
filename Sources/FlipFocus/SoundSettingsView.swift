import SwiftUI

struct SoundSettingsView: View {
    @ObservedObject private var sound = SoundManager.shared
    var accent: Color = Theme.orange

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                Group {
                    SoundSection(title: "Alarms", symbol: "bell.fill") {
                        AlarmRow(title: "Focus ends", selection: $sound.focusAlarm)
                        AlarmRow(title: "Break / timer ends", selection: $sound.breakAlarm)
                        VolumeRow(value: $sound.alarmVolume)
                    }

                    SoundSection(title: "Ticking", symbol: "metronome.fill") {
                        ChipGrid(selection: $sound.tick, accent: accent) { sound.preview(tick: $0) }
                        VolumeRow(value: $sound.tickVolume)
                        Toggle("Beep on the final 3 seconds", isOn: $sound.finalCountdown)
                            .toggleStyle(.switch).controlSize(.small)
                    }

                    SoundSection(title: "Button clicks", symbol: "hand.tap.fill") {
                        ChipGrid(selection: $sound.click, accent: accent) { sound.preview(click: $0) }
                    }

                    SoundSection(title: "Focus ambience", symbol: "headphones",
                                 trailing: sound.ambiencePlaying ? "Playing" : "Plays while the timer runs") {
                        ChipGrid(selection: $sound.ambience, accent: accent) { a in
                            if a != .off { sound.previewAmbience() }
                        }
                        VolumeRow(value: $sound.ambienceVolume)
                        Toggle("Keep playing during breaks", isOn: $sound.ambienceDuringBreaks)
                            .toggleStyle(.switch).controlSize(.small)
                    }
                }
                .opacity(sound.enabled ? 1 : 0.4)
                .allowsHitTesting(sound.enabled)
                .animation(.easeInOut(duration: 0.25), value: sound.enabled)
            }
            .padding(18)
        }
        .frame(width: 420, height: 620)
        .tint(accent)
        .background(Theme.background)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: sound.enabled ? "speaker.wave.3.fill" : "speaker.slash.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(sound.enabled ? accent : Theme.muted)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.variableColor.iterative, isActive: sound.ambiencePlaying)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 6) {
                Toggle(isOn: $sound.enabled) {
                    Text("Sound effects").font(.system(size: 14, weight: .semibold))
                }
                .toggleStyle(.switch)
                Slider(value: $sound.masterVolume, in: 0...1) {
                    Text("Master")
                }
                .controlSize(.small)
                .disabled(!sound.enabled)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.05)))
    }
}

private struct SoundSection<Content: View>: View {
    let title: String
    let symbol: String
    var trailing: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(title, systemImage: symbol)
                    .font(.system(size: 12, weight: .bold))
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.muted)
                Spacer()
                if let trailing {
                    Text(trailing).font(.system(size: 11)).foregroundStyle(Theme.muted.opacity(0.8))
                        .contentTransition(.opacity)
                }
            }
            content
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.04)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.05)))
    }
}

private struct AlarmRow: View {
    let title: String
    @Binding var selection: AlarmSound

    var body: some View {
        HStack {
            Text(title).font(.system(size: 13))
            Spacer()
            Picker(title, selection: $selection) {
                Section("FlipFocus") {
                    ForEach(AlarmSound.synthesized) { Label($0.name, systemImage: $0.symbol).tag($0) }
                }
                Section("macOS") {
                    ForEach(AlarmSound.system) { Text($0.name).tag($0) }
                }
            }
            .labelsHidden()
            .frame(width: 160)
            Button {
                SoundManager.shared.preview(alarm: selection)
            } label: {
                Image(systemName: "play.fill").font(.system(size: 10, weight: .bold))
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(PressableStyle(scale: 0.8))
            .help("Preview")
        }
        .onChange(of: selection) { _, new in SoundManager.shared.preview(alarm: new) }
    }
}

private struct VolumeRow: View {
    @Binding var value: Double

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "speaker.fill").font(.system(size: 10)).foregroundStyle(Theme.muted)
            Slider(value: $value, in: 0...1).controlSize(.small)
            Image(systemName: "speaker.wave.3.fill").font(.system(size: 10)).foregroundStyle(Theme.muted)
        }
    }
}

private struct ChipGrid<Option: SoundOption>: View {
    @Binding var selection: Option
    let accent: Color
    var onPick: (Option) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], spacing: 8) {
            ForEach(Array(Option.allCases)) { option in
                let selected = option == selection
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { selection = option }
                    onPick(option)
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: option.symbol)
                            .font(.system(size: 14, weight: .semibold))
                            .symbolEffect(.bounce, value: selected)
                            .frame(height: 18)
                        Text(option.name)
                            .font(.system(size: 10.5, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(selected ? Color.black.opacity(0.85) : Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(selected ? AnyShapeStyle(accent) : AnyShapeStyle(Color.white.opacity(0.06)))
                    )
                    .scaleEffect(selected ? 1.0 : 0.97)
                }
                .buttonStyle(PressableStyle(scale: 0.92))
            }
        }
    }
}
