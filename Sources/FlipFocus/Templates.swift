import SwiftUI

enum TemplateKind {
    case pomodoro, countdown, event, stopwatch
}

enum TemplateSection: String, CaseIterable {
    case pomodoro = "Pomodoro"
    case timers = "Timers"
    case events = "Countdowns"
    case custom = "Custom"
}

enum EventTarget {
    case newYear, midnight, weekend, custom

    func nextDate(now: Date = .now) -> Date {
        let cal = Calendar.current
        switch self {
        case .newYear:
            let year = cal.component(.year, from: now)
            return cal.date(from: DateComponents(year: year + 1, month: 1, day: 1))!
        case .midnight:
            return cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now))!
        case .weekend:
            // Saturday 00:00 (weekday 7 in the Gregorian calendar)
            return cal.nextDate(after: now,
                                matching: DateComponents(hour: 0, minute: 0, second: 0, weekday: 7),
                                matchingPolicy: .nextTime) ?? now
        case .custom:
            return Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: Keys.customEventDate))
        }
    }

    /// Start of the span, used to draw progress toward the event.
    func spanStart(now: Date = .now) -> Date {
        let cal = Calendar.current
        switch self {
        case .newYear:
            return cal.date(from: DateComponents(year: cal.component(.year, from: now), month: 1, day: 1))!
        case .midnight:
            return cal.startOfDay(for: now)
        case .weekend:
            return nextDate(now: now).addingTimeInterval(-7 * 86_400)
        case .custom:
            let set = UserDefaults.standard.double(forKey: Keys.customEventSetAt)
            return set > 0 ? Date(timeIntervalSince1970: set) : now
        }
    }
}

struct TimerTemplate: Identifiable, Equatable {
    static func == (lhs: TimerTemplate, rhs: TimerTemplate) -> Bool {
        lhs.id == rhs.id && lhs.title == rhs.title && lhs.label == rhs.label
            && lhs.focus == rhs.focus && lhs.shortBreak == rhs.shortBreak
            && lhs.longBreak == rhs.longBreak && lhs.rounds == rhs.rounds
    }

    let id: String
    let section: TemplateSection
    let name: String
    let title: String
    let label: String
    let symbol: String
    let accent: Color
    let kind: TemplateKind
    var focus: Int = 0          // seconds
    var shortBreak: Int = 0
    var longBreak: Int = 0
    var rounds: Int = 4
    var event: EventTarget? = nil
    var isCustom = false

    var subtitle: String {
        switch kind {
        case .pomodoro:
            return "\(focus / 60) focus · \(shortBreak / 60) break · ×\(rounds)"
        case .countdown:
            return Self.minutesText(focus)
        case .stopwatch:
            return "Counts up"
        case .event:
            let date = event?.nextDate() ?? .now
            return date.formatted(.dateTime.month(.abbreviated).day().year())
        }
    }

    static func minutesText(_ seconds: Int) -> String {
        let m = seconds / 60
        if m >= 60 { return m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min" }
        return "\(m) min"
    }
}

enum Keys {
    static let customFocus = "customFocus"
    static let customShort = "customShort"
    static let customLong = "customLong"
    static let customRounds = "customRounds"
    static let customLabel = "customLabel"
    static let customTimer = "customTimer"
    static let customEventName = "customEventName"
    static let customEventDate = "customEventDate"
    static let customEventSetAt = "customEventSetAt"
    static let templateID = "templateID"
    static let autoStart = "autoStart"
    static let sound = "soundOn"
    static let floatVisible = "floatVisible"
    static let floatScale = "floatScale"
}

enum Catalog {
    static let defaultID = "study"

    static func registerDefaults() {
        let d = UserDefaults.standard
        d.register(defaults: [
            Keys.customFocus: 40, Keys.customShort: 8, Keys.customLong: 20, Keys.customRounds: 4,
            Keys.customLabel: "MY FOCUS", Keys.customTimer: 5, Keys.customEventName: "LAUNCH DAY",
            Keys.autoStart: true, Keys.sound: true, Keys.floatScale: 0.6,
        ])
        if d.object(forKey: Keys.customEventDate) == nil {
            let now = Date()
            d.set(now.addingTimeInterval(30 * 86_400).timeIntervalSince1970, forKey: Keys.customEventDate)
            d.set(now.timeIntervalSince1970, forKey: Keys.customEventSetAt)
        }
    }

    private static func pomodoro(_ id: String, _ name: String, _ title: String, _ label: String,
                                 _ symbol: String, _ hex: UInt32,
                                 _ f: Int, _ s: Int, _ l: Int, _ rounds: Int) -> TimerTemplate {
        TimerTemplate(id: id, section: .pomodoro, name: name, title: title, label: label, symbol: symbol,
                      accent: Color(hex: hex), kind: .pomodoro,
                      focus: f * 60, shortBreak: s * 60, longBreak: l * 60, rounds: rounds)
    }

    private static func timer(_ id: String, _ name: String, _ title: String, _ label: String,
                              _ symbol: String, _ hex: UInt32, minutes: Int) -> TimerTemplate {
        TimerTemplate(id: id, section: .timers, name: name, title: title, label: label, symbol: symbol,
                      accent: Color(hex: hex), kind: .countdown, focus: minutes * 60)
    }

    private static func event(_ id: String, _ name: String, _ title: String, _ label: String,
                              _ symbol: String, _ hex: UInt32, _ target: EventTarget) -> TimerTemplate {
        TimerTemplate(id: id, section: .events, name: name, title: title, label: label, symbol: symbol,
                      accent: Color(hex: hex), kind: .event, event: target)
    }

    static var all: [TimerTemplate] {
        let d = UserDefaults.standard
        let nextYear = Calendar.current.component(.year, from: .now) + 1
        let cf = d.integer(forKey: Keys.customFocus), cs = d.integer(forKey: Keys.customShort)
        let cl = d.integer(forKey: Keys.customLong), cr = d.integer(forKey: Keys.customRounds)
        let ct = d.integer(forKey: Keys.customTimer)
        let label = (d.string(forKey: Keys.customLabel) ?? "MY FOCUS").uppercased()
        let eventName = (d.string(forKey: Keys.customEventName) ?? "MY EVENT").uppercased()

        return [
            // Pomodoro cycles
            pomodoro("classic", "Classic", "POMODORO 25/5", "FOCUS TIME", "timer", 0xE8573A, 25, 5, 15, 4),
            pomodoro("study", "Study Session", "POMODORO 50/10", "STUDY WITH ME", "book.closed.fill", 0xE8793A, 50, 10, 30, 3),
            pomodoro("deep", "Deep Work", "DEEP WORK 90/20", "DO NOT DISTURB", "brain.head.profile", 0x8B7CF6, 90, 20, 30, 2),
            pomodoro("flow", "Flow State", "FLOW 52/17", "IN THE ZONE", "water.waves", 0x2BB3A3, 52, 17, 30, 3),
            pomodoro("sprint", "Sprint", "SPRINT 15/3", "QUICK WINS", "hare.fill", 0xE9B949, 15, 3, 10, 4),
            pomodoro("coder", "Code Session", "CODE 45/15", "SHIP IT", "chevron.left.forwardslash.chevron.right", 0x5BC0EB, 45, 15, 25, 3),

            // Single countdowns
            timer("tea", "Tea", "TEA TIMER", "STEEPING", "cup.and.saucer.fill", 0xD9A441, minutes: 3),
            timer("eggs", "Soft Eggs", "SOFT EGGS", "KITCHEN", "frying.pan.fill", 0xF2C14E, minutes: 6),
            timer("breathe", "Meditation", "MEDITATION", "BREATHE", "leaf.fill", 0x7FB685, minutes: 10),
            timer("nap", "Power Nap", "POWER NAP", "REST UP", "moon.zzz.fill", 0x6C7BF2, minutes: 20),
            timer("meeting", "Meeting", "MEETING", "TIME BOXED", "person.2.fill", 0x4C8DF6, minutes: 30),
            timer("workout", "Workout", "WORKOUT", "PUSH HARDER", "figure.run", 0xE5484D, minutes: 45),
            timer("reading", "Reading Hour", "READING HOUR", "ONE MORE PAGE", "books.vertical.fill", 0xE07A9A, minutes: 60),
            TimerTemplate(id: "stopwatch", section: .timers, name: "Stopwatch", title: "STOPWATCH", label: "OPEN FOCUS",
                          symbol: "stopwatch.fill", accent: Color(hex: 0xC8C3B8), kind: .stopwatch),

            // Countdowns to a moment
            event("midnight", "End of Day", "END OF DAY", "UNTIL MIDNIGHT", "moon.stars.fill", 0x9D8CF0, .midnight),
            event("weekend", "Weekend", "WEEKEND", "ALMOST THERE", "sun.max.fill", 0xF2994A, .weekend),
            event("newyear", "New Year", "NEW YEAR \(nextYear)", "COUNTDOWN", "sparkles", 0xF5C451, .newYear),
            TimerTemplate(id: "myevent", section: .events, name: "My Event", title: eventName, label: "COUNTING DOWN",
                          symbol: "calendar", accent: Color(hex: 0xEF6F6C), kind: .event, event: .custom, isCustom: true),

            // User-defined
            TimerTemplate(id: "custompomo", section: .custom, name: "Custom Pomodoro",
                          title: "POMODORO \(cf)/\(cs)", label: label, symbol: "slider.horizontal.3",
                          accent: Color(hex: 0xE8793A), kind: .pomodoro,
                          focus: cf * 60, shortBreak: cs * 60, longBreak: cl * 60, rounds: max(1, cr), isCustom: true),
            TimerTemplate(id: "customtimer", section: .custom, name: "Custom Timer",
                          title: "TIMER \(ct) MIN", label: "COUNTDOWN", symbol: "hourglass",
                          accent: Color(hex: 0x4FD1C5), kind: .countdown, focus: max(1, ct) * 60, isCustom: true),
        ]
    }

    static func template(_ id: String) -> TimerTemplate? { all.first { $0.id == id } }

    static var sections: [(TemplateSection, [TimerTemplate])] {
        let items = all
        return TemplateSection.allCases.map { section in (section, items.filter { $0.section == section }) }
    }
}
