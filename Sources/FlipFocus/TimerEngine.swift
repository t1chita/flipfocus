import AppKit
import SwiftUI
import UserNotifications

@MainActor
final class TimerEngine: ObservableObject {
    enum Phase: Equatable {
        case focus, shortBreak, longBreak, single
    }

    @Published private(set) var template: TimerTemplate
    @Published private(set) var phase: Phase = .focus { didSet { syncSound() } }
    /// Whole seconds shown on the clock (remaining, or elapsed for the stopwatch).
    @Published private(set) var seconds: Int = 0
    @Published private(set) var isRunning = false { didSet { syncSound() } }
    @Published private(set) var completedFocus = 0
    /// Increments on every finished phase; views use it as an animation trigger.
    @Published private(set) var completionCount = 0
    @Published private(set) var phaseLength = 0
    @Published private(set) var todaySessions = 0
    @Published private(set) var todayFocusSeconds = 0

    @Published var autoStart: Bool { didSet { UserDefaults.standard.set(autoStart, forKey: Keys.autoStart) } }

    private var remaining: TimeInterval = 0
    private var endDate: Date?
    private var stopwatchStart: Date?
    private var stopwatchAccum: TimeInterval = 0
    private var ticker: Timer?

    init() {
        Catalog.registerDefaults()
        let d = UserDefaults.standard
        autoStart = d.bool(forKey: Keys.autoStart)
        template = Catalog.template(d.string(forKey: Keys.templateID) ?? Catalog.defaultID)
            ?? Catalog.template(Catalog.defaultID)!
        loadStats()
        resetForTemplate()
        let t = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    // MARK: - Derived values

    var accent: Color {
        switch phase {
        case .shortBreak: Theme.shortBreak
        case .longBreak: Theme.longBreak
        default: template.accent
        }
    }

    var phaseLabel: String {
        switch phase {
        case .shortBreak: "SHORT BREAK"
        case .longBreak: "LONG BREAK"
        default: template.label
        }
    }

    var progress: Double {
        switch template.kind {
        case .stopwatch:
            return Double(seconds % 3600) / 3600
        case .event:
            guard let ev = template.event else { return 0 }
            let start = ev.spanStart(), end = ev.nextDate()
            let span = end.timeIntervalSince(start)
            return span > 0 ? min(1, max(0, Date().timeIntervalSince(start) / span)) : 0
        default:
            return phaseLength > 0 ? 1 - Double(seconds) / Double(phaseLength) : 0
        }
    }

    var groups: [String] { Self.groups(for: seconds) }

    var units: [String]? {
        guard template.kind == .event else { return nil }
        return Array(["DAYS", "HRS", "MIN", "SEC"].suffix(groups.count))
    }

    var isLive: Bool { template.kind == .event }

    static func groups(for total: Int) -> [String] {
        let s = max(0, total)
        let d = s / 86_400, h = (s % 86_400) / 3600, m = (s % 3600) / 60, sec = s % 60
        let two = { (v: Int) in String(format: "%02d", v) }
        if d > 0 { return [two(d), two(h), two(m), two(sec)] }
        if h > 0 { return [two(h), two(m), two(sec)] }
        return [two(m), two(sec)]
    }

    var clockString: String {
        let s = max(0, seconds)
        let d = s / 86_400, h = (s % 86_400) / 3600, m = (s % 3600) / 60, sec = s % 60
        if d > 0 { return String(format: "%dd %02d:%02d", d, h, m) }
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, sec) }
        return String(format: "%02d:%02d", m, sec)
    }

    // MARK: - Controls

    func select(_ t: TimerTemplate) {
        pauseInternal()
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
            template = t
            completedFocus = 0
            resetForTemplate()
        }
        UserDefaults.standard.set(t.id, forKey: Keys.templateID)
        SoundManager.shared.ui(.select)
    }

    /// Re-reads a custom template after the user edits it.
    func reloadTemplate() {
        guard let fresh = Catalog.template(template.id), fresh != template || fresh.kind == .event else { return }
        template = fresh
        if !isRunning { resetCurrentPhase() }
        tick()
    }

    func toggle() { isRunning ? pause() : start() }

    func start() {
        guard template.kind != .event else { return }
        SoundManager.shared.ui(.start)
        startInternal()
    }

    private func startInternal() {
        switch template.kind {
        case .event:
            return
        case .stopwatch:
            stopwatchStart = .now
        default:
            if remaining <= 0 { remaining = TimeInterval(phaseLength) }
            endDate = Date().addingTimeInterval(remaining)
        }
        isRunning = true
    }

    func pause() {
        guard isRunning else { return }
        SoundManager.shared.ui(.pause)
        pauseInternal()
    }

    func reset() {
        SoundManager.shared.ui(.reset)
        pauseInternal()
        if template.kind == .stopwatch {
            stopwatchAccum = 0
            seconds = 0
        } else {
            resetCurrentPhase()
        }
    }

    func restartCycle() {
        pauseInternal()
        completedFocus = 0
        resetForTemplate()
    }

    func skip() {
        guard template.kind == .pomodoro else { reset(); return }
        SoundManager.shared.ui(.skip)
        advancePhase(countSession: false)
    }

    func jump(to newPhase: Phase) {
        guard template.kind == .pomodoro, newPhase != phase else { return }
        SoundManager.shared.ui(.select)
        pauseInternal()
        phase = newPhase
        resetCurrentPhase()
    }

    // MARK: - Internals

    private func pauseInternal() {
        guard isRunning else { return }
        switch template.kind {
        case .stopwatch:
            if let s = stopwatchStart { stopwatchAccum += Date().timeIntervalSince(s) }
            stopwatchStart = nil
        default:
            if let end = endDate { remaining = max(0, end.timeIntervalSinceNow) }
            endDate = nil
        }
        isRunning = false
    }

    private func resetForTemplate() {
        stopwatchAccum = 0
        stopwatchStart = nil
        phase = template.kind == .pomodoro ? .focus : .single
        resetCurrentPhase()
        if template.kind == .event { tick() }
    }

    private func resetCurrentPhase() {
        switch template.kind {
        case .pomodoro:
            phaseLength = phase == .shortBreak ? template.shortBreak
                : phase == .longBreak ? template.longBreak : template.focus
        case .countdown:
            phaseLength = template.focus
        case .stopwatch, .event:
            phaseLength = 0
        }
        remaining = TimeInterval(phaseLength)
        endDate = nil
        if template.kind != .event { setSeconds(phaseLength) }
    }

    private func setSeconds(_ value: Int) {
        if seconds != value { seconds = value }
    }

    private func tick() {
        switch template.kind {
        case .event:
            let target = template.event?.nextDate() ?? .now
            setSeconds(max(0, Int(ceil(target.timeIntervalSinceNow))))
        case .stopwatch:
            guard isRunning, let start = stopwatchStart else { return }
            let value = Int(stopwatchAccum + Date().timeIntervalSince(start))
            if value != seconds {
                seconds = value
                SoundManager.shared.secondTick(seconds: value, isCountdown: false)
            }
        case .pomodoro, .countdown:
            guard isRunning, let end = endDate else { return }
            let r = end.timeIntervalSinceNow
            if r <= 0 {
                setSeconds(0)
                finishPhase()
            } else {
                let value = Int(ceil(r))
                if value != seconds {
                    seconds = value
                    SoundManager.shared.secondTick(seconds: value, isCountdown: true)
                }
            }
        }
        rollStatsDayIfNeeded()
    }

    private func finishPhase() {
        isRunning = false
        endDate = nil
        remaining = 0
        completionCount += 1
        SoundManager.shared.phaseEnded(wasBreak: phase == .shortBreak || phase == .longBreak)

        switch template.kind {
        case .pomodoro:
            let finished = phase
            Notifier.post(title: finished == .focus ? "Focus complete" : "Break's over",
                          body: finished == .focus ? "Nice work — time for a break." : "Back to it. You've got this.")
            advancePhase(countSession: true)
        case .countdown:
            Notifier.post(title: template.title.capitalized, body: "Time's up.")
        default:
            break
        }
    }

    private func advancePhase(countSession: Bool) {
        let wasRunning = isRunning
        pauseInternal()
        withAnimation(.spring(response: 0.55, dampingFraction: 0.75)) {
            if phase == .focus {
                completedFocus += 1
                if countSession { recordSession(seconds: template.focus) }
                phase = completedFocus % max(1, template.rounds) == 0 ? .longBreak : .shortBreak
            } else {
                if phase == .longBreak { completedFocus = 0 }
                phase = .focus
            }
            resetCurrentPhase()
        }
        if (countSession && autoStart) || (!countSession && wasRunning) { startInternal() }
    }

    private func syncSound() {
        SoundManager.shared.timerState(running: isRunning, onBreak: phase == .shortBreak || phase == .longBreak)
    }

    // MARK: - Stats (today only)

    private var statsDayKey: String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        return "stats-\(c.year!)-\(c.month!)-\(c.day!)"
    }

    private func loadStats() {
        let dict = UserDefaults.standard.dictionary(forKey: statsDayKey) as? [String: Int] ?? [:]
        todaySessions = dict["sessions"] ?? 0
        todayFocusSeconds = dict["seconds"] ?? 0
        loadedStatsKey = statsDayKey
    }

    private var loadedStatsKey = ""

    private func rollStatsDayIfNeeded() {
        if loadedStatsKey != statsDayKey { loadStats() }
    }

    private func recordSession(seconds s: Int) {
        todaySessions += 1
        todayFocusSeconds += s
        UserDefaults.standard.set(["sessions": todaySessions, "seconds": todayFocusSeconds], forKey: statsDayKey)
    }
}

enum Notifier {
    static var available: Bool { Bundle.main.bundleURL.pathExtension == "app" }

    static func setup(delegate: UNUserNotificationCenterDelegate) {
        guard available else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = delegate
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func post(title: String, body: String) {
        guard available else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
