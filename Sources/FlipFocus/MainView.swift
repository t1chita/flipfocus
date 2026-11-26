import SwiftUI

struct MainView: View {
    @EnvironmentObject private var engine: TimerEngine
    @EnvironmentObject private var floating: FloatingController
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @State private var showEditor = false
    @State private var showSounds = false
    @ObservedObject private var sound = SoundManager.shared

    var body: some View {
        NavigationSplitView {
            Sidebar()
                .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 320)
        } detail: {
            TimerDetail(showEditor: $showEditor)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if engine.template.isCustom {
                    Button { showEditor.toggle() } label: {
                        Label("Edit", systemImage: "slider.horizontal.3")
                    }
                    .help("Edit this template")
                    .popover(isPresented: $showEditor, arrowEdge: .bottom) {
                        CustomEditor()
                    }
                }
                Button { showSounds.toggle() } label: {
                    Label("Sounds", systemImage: sound.enabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.variableColor.iterative, isActive: sound.ambiencePlaying)
                }
                .help("Alarms, ticking, clicks and focus ambience")
                .popover(isPresented: $showSounds, arrowEdge: .bottom) {
                    SoundSettingsView(accent: engine.accent)
                }
                Button { floating.toggle() } label: {
                    Label(floating.isVisible ? "Hide Floating Timer" : "Float Timer",
                          systemImage: floating.isVisible ? "pip.exit" : "pip.enter")
                        .contentTransition(.symbolEffect(.replace))
                }
                .help("Keep a mini timer on top of every app and Space (⌘F)")
                Menu {
                    Toggle("Auto-start next phase", isOn: $engine.autoStart)
                    Toggle("Sound Effects", isOn: $sound.enabled)
                    Divider()
                    Button("Restart Cycle") { engine.restartCycle() }
                } label: {
                    Label("Options", systemImage: "gearshape")
                }
            }
        }
        .onAppear {
            AppActions.openMain = { openWindow(id: "main") }
            if ProcessInfo.processInfo.environment["FLIPFOCUS_SHOW_SETTINGS"] != nil { openSettings() }
        }
    }
}

// MARK: - Sidebar

private struct Sidebar: View {
    @EnvironmentObject private var engine: TimerEngine

    var body: some View {
        let selection = Binding<String?>(
            get: { engine.template.id },
            set: { id in
                if let id, id != engine.template.id, let t = Catalog.template(id) { engine.select(t) }
            })

        List(selection: selection) {
            ForEach(Catalog.sections, id: \.0) { section, items in
                Section(section.rawValue) {
                    ForEach(items) { t in
                        TemplateRow(template: t, isActive: t.id == engine.template.id && engine.isRunning)
                            .tag(t.id)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) { TodayStats() }
    }
}

private struct TemplateRow: View {
    let template: TimerTemplate
    let isActive: Bool

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(template.accent.opacity(0.18))
                Image(systemName: template.symbol)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(template.accent)
                    .symbolEffect(.pulse, isActive: isActive)
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 1) {
                Text(template.name).font(.system(size: 13, weight: .medium))
                Text(template.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}

private struct TodayStats: View {
    @EnvironmentObject private var engine: TimerEngine

    var body: some View {
        let mins = engine.todayFocusSeconds / 60
        HStack(spacing: 10) {
            Image(systemName: "flame.fill")
                .foregroundStyle(Theme.orange)
                .symbolEffect(.bounce, value: engine.todaySessions)
            VStack(alignment: .leading, spacing: 1) {
                Text("Today").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                Text("\(engine.todaySessions) sessions · \(mins / 60)h \(mins % 60)m")
                    .font(.system(size: 12, weight: .medium))
                    .contentTransition(.numericText())
                    .animation(.spring, value: engine.todaySessions)
            }
            Spacer()
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.04)))
        .padding(10)
        .background(.regularMaterial)
    }
}

// MARK: - Detail

private struct TimerDetail: View {
    @EnvironmentObject private var engine: TimerEngine
    @Binding var showEditor: Bool

    var body: some View {
        GeometryReader { geo in
            let groups = engine.groups
            let fit = (geo.size.width - 80) / FlipClockCard.baseWidth(groups: groups)
            let scale = min(1.9, max(0.7, min(fit, (geo.size.height - 340) / 150)))

            ZStack {
                GlowBackground(color: engine.accent, active: engine.isRunning || engine.isLive)

                VStack(spacing: 26) {
                    if engine.template.kind == .pomodoro {
                        PhasePicker()
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    FlipClockCard(
                        title: engine.template.title,
                        label: engine.phaseLabel,
                        groups: groups,
                        units: engine.units,
                        pillColor: engine.accent,
                        blink: (engine.isRunning || engine.isLive) && engine.seconds % 2 == 0,
                        scale: scale
                    )
                    .shadow(color: .black.opacity(0.6), radius: 40, y: 20)
                    .keyframeAnimator(initialValue: 1.0, trigger: engine.completionCount) { view, s in
                        view.scaleEffect(s)
                    } keyframes: { _ in
                        KeyframeTrack {
                            SpringKeyframe(1.05, duration: 0.18, spring: .snappy)
                            SpringKeyframe(1.0, duration: 0.6, spring: .bouncy)
                        }
                    }

                    ProgressBar(progress: engine.progress, color: engine.accent)
                        .frame(width: min(geo.size.width - 120, FlipClockCard.baseWidth(groups: groups) * scale))

                    if engine.template.kind == .pomodoro {
                        RoundDots()
                    }

                    if engine.isLive {
                        LiveBadge(date: engine.template.event?.nextDate() ?? .now)
                    } else {
                        Controls()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.spring(response: 0.5, dampingFraction: 0.85), value: engine.template.kind)
            }
        }
        .background(Theme.background)
        .navigationTitle(engine.template.name)
    }
}

private struct GlowBackground: View {
    let color: Color
    let active: Bool
    @State private var breathe = false

    var body: some View {
        ZStack {
            Theme.background
            RadialGradient(colors: [color.opacity(active ? 0.24 : 0.12), .clear],
                           center: .center, startRadius: 0, endRadius: 520)
                .scaleEffect(breathe ? 1.12 : 0.92)
                .blur(radius: 30)
        }
        .animation(.easeInOut(duration: 0.8), value: color)
        .animation(.easeInOut(duration: 0.8), value: active)
        .onAppear {
            withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) { breathe = true }
        }
        .ignoresSafeArea()
    }
}

private struct PhasePicker: View {
    @EnvironmentObject private var engine: TimerEngine
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 4) {
            item("Focus", .focus, engine.template.accent)
            item("Short Break", .shortBreak, Theme.shortBreak)
            item("Long Break", .longBreak, Theme.longBreak)
        }
        .padding(4)
        .background(Capsule().fill(Color.white.opacity(0.05)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.06)))
    }

    private func item(_ title: String, _ phase: TimerEngine.Phase, _ color: Color) -> some View {
        let selected = engine.phase == phase
        return Button {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { engine.jump(to: phase) }
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(selected ? Color.black.opacity(0.85) : Theme.muted)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background {
                    if selected {
                        Capsule().fill(color).matchedGeometryEffect(id: "phase", in: ns)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct ProgressBar: View {
    let progress: Double
    let color: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.06))
                Capsule()
                    .fill(LinearGradient(colors: [color.opacity(0.7), color], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(4, geo.size.width * progress))
                    .shadow(color: color.opacity(0.6), radius: 6)
            }
        }
        .frame(height: 4)
        .animation(.linear(duration: 0.95), value: progress)
        .animation(.easeInOut(duration: 0.6), value: color)
    }
}

private struct RoundDots: View {
    @EnvironmentObject private var engine: TimerEngine

    var body: some View {
        let rounds = max(1, engine.template.rounds)
        let done = engine.completedFocus % rounds == 0 && engine.phase == .longBreak ? rounds : engine.completedFocus % rounds
        HStack(spacing: 8) {
            ForEach(0..<rounds, id: \.self) { i in
                let isCurrent = i == done && engine.phase == .focus
                Capsule()
                    .fill(i < done ? engine.template.accent : Color.white.opacity(isCurrent ? 0.3 : 0.1))
                    .frame(width: isCurrent ? 28 : 10, height: 10)
                    .phaseAnimator([false, true], trigger: isCurrent && engine.isRunning) { v, p in
                        v.opacity(isCurrent && engine.isRunning && p ? 0.6 : 1)
                    }
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.7), value: done)
        .animation(.spring(response: 0.45, dampingFraction: 0.7), value: engine.phase)
        .help("\(engine.completedFocus) of \(rounds) focus rounds before a long break")
    }
}

private struct Controls: View {
    @EnvironmentObject private var engine: TimerEngine

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 22) {
                circleButton("arrow.counterclockwise", size: 44, help: "Reset (⌘R)") { engine.reset() }

                Button { engine.toggle() } label: {
                    ZStack {
                        Circle()
                            .fill(engine.accent)
                            .shadow(color: engine.accent.opacity(engine.isRunning ? 0.6 : 0.3), radius: engine.isRunning ? 22 : 10)
                        Image(systemName: engine.isRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(Color.black.opacity(0.85))
                            .contentTransition(.symbolEffect(.replace.downUp))
                            .offset(x: engine.isRunning ? 0 : 2)
                    }
                    .frame(width: 72, height: 72)
                }
                .buttonStyle(PressableStyle(scale: 0.88))
                .help("Start / Pause (Space)")
                .animation(.easeInOut(duration: 0.4), value: engine.isRunning)

                circleButton(engine.template.kind == .pomodoro ? "forward.end.fill" : "stop.fill",
                             size: 44, help: engine.template.kind == .pomodoro ? "Skip (⌘→)" : "Stop") { engine.skip() }
            }
        }
    }

    private func circleButton(_ symbol: String, size: CGFloat, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: size, height: size)
                .background(Circle().fill(Color.white.opacity(0.07)))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.08)))
        }
        .buttonStyle(PressableStyle())
        .help(help)
    }
}

private struct LiveBadge: View {
    let date: Date

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(Color.red).frame(width: 7, height: 7)
                .phaseAnimator([1.0, 0.3]) { v, o in v.opacity(o) } animation: { _ in .easeInOut(duration: 0.9) }
            Text("LIVE · \(date.formatted(date: .complete, time: .shortened))")
                .font(.system(size: 11, weight: .semibold))
                .tracking(1)
                .foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Capsule().fill(Color.white.opacity(0.05)))
    }
}

// MARK: - Custom template editor

struct CustomEditor: View {
    @EnvironmentObject private var engine: TimerEngine
    @AppStorage(Keys.customFocus) private var focus = 40
    @AppStorage(Keys.customShort) private var short = 8
    @AppStorage(Keys.customLong) private var long = 20
    @AppStorage(Keys.customRounds) private var rounds = 4
    @AppStorage(Keys.customLabel) private var label = "MY FOCUS"
    @AppStorage(Keys.customTimer) private var timerMinutes = 5
    @AppStorage(Keys.customEventName) private var eventName = "LAUNCH DAY"
    @AppStorage(Keys.customEventDate) private var eventDate: Double = 0
    @AppStorage(Keys.customEventSetAt) private var eventSetAt: Double = 0

    var body: some View {
        Form {
            switch engine.template.id {
            case "custompomo":
                Stepper("Focus: \(focus) min", value: $focus, in: 1...240)
                Stepper("Short break: \(short) min", value: $short, in: 1...60)
                Stepper("Long break: \(long) min", value: $long, in: 1...120)
                Stepper("Rounds before long break: \(rounds)", value: $rounds, in: 1...10)
                TextField("Label", text: $label)
            case "customtimer":
                Stepper("Duration: \(TimerTemplate.minutesText(timerMinutes * 60))", value: $timerMinutes, in: 1...720)
                HStack {
                    ForEach([1, 5, 15, 30, 60, 120], id: \.self) { m in
                        Button(m >= 60 ? "\(m / 60)h" : "\(m)m") { timerMinutes = m }
                    }
                }
            case "myevent":
                TextField("Event name", text: $eventName)
                DatePicker("Date", selection: Binding(
                    get: { Date(timeIntervalSince1970: eventDate) },
                    set: { eventDate = $0.timeIntervalSince1970; eventSetAt = Date().timeIntervalSince1970 }),
                           in: Date()...)
            default:
                EmptyView()
            }
        }
        .formStyle(.grouped)
        .frame(width: 340)
        .onChange(of: focus) { engine.reloadTemplate() }
        .onChange(of: short) { engine.reloadTemplate() }
        .onChange(of: long) { engine.reloadTemplate() }
        .onChange(of: rounds) { engine.reloadTemplate() }
        .onChange(of: label) { engine.reloadTemplate() }
        .onChange(of: timerMinutes) { engine.reloadTemplate() }
        .onChange(of: eventName) { engine.reloadTemplate() }
        .onChange(of: eventDate) { engine.reloadTemplate() }
    }
}
