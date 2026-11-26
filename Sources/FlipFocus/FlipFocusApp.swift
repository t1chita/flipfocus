import AppKit
import SwiftUI
import UserNotifications

@MainActor
enum AppActions {
    static var openMain: (() -> Void)?

    static func showMain() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { !($0 is NSPanel) && $0.canBecomeMain }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            openMain?()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        Notifier.setup(delegate: self)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { MainActor.assumeIsolated { AppActions.showMain() } }
        return true
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}

@main
struct FlipFocusApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var engine: TimerEngine
    @StateObject private var floating: FloatingController

    init() {
        SoundExport.runIfRequested()
        let engine = TimerEngine()
        _engine = StateObject(wrappedValue: engine)
        _floating = StateObject(wrappedValue: FloatingController(engine: engine))
    }

    var body: some Scene {
        Window("FlipFocus", id: "main") {
            MainView()
                .environmentObject(engine)
                .environmentObject(floating)
                .frame(minWidth: 820, minHeight: 560)
                .preferredColorScheme(.dark)
        }
        .defaultSize(width: 1040, height: 680)
        .windowResizability(.contentMinSize)
        .commands {
            CommandMenu("Timer") {
                Button(engine.isRunning ? "Pause" : "Start") { engine.toggle() }
                    .keyboardShortcut(.space, modifiers: [])
                    .disabled(engine.isLive)
                Button("Reset") { engine.reset() }
                    .keyboardShortcut("r", modifiers: .command)
                Button("Skip Phase") { engine.skip() }
                    .keyboardShortcut(.rightArrow, modifiers: .command)
                Divider()
                Button(floating.isVisible ? "Hide Floating Timer" : "Show Floating Timer") { floating.toggle() }
                    .keyboardShortcut("f", modifiers: .command)
            }
        }

        Settings {
            SoundSettingsView()
        }

        MenuBarExtra {
            MenuBarContent()
                .environmentObject(engine)
                .environmentObject(floating)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: engine.isRunning ? "timer" : "timer.circle")
                Text(engine.clockString).monospacedDigit()
            }
        }
    }
}

private struct MenuBarContent: View {
    @EnvironmentObject private var engine: TimerEngine
    @EnvironmentObject private var floating: FloatingController
    @ObservedObject private var sound = SoundManager.shared

    var body: some View {
        Text("\(engine.template.name) — \(engine.phaseLabel.capitalized)")
        if !engine.isLive {
            Button(engine.isRunning ? "Pause" : "Start") { engine.toggle() }
            Button("Reset") { engine.reset() }
            if engine.template.kind == .pomodoro {
                Button("Skip Phase") { engine.skip() }
            }
        }
        Divider()
        Button(floating.isVisible ? "Hide Floating Timer" : "Show Floating Timer") { floating.toggle() }
        Menu("Templates") {
            ForEach(Catalog.sections, id: \.0) { section, items in
                Section(section.rawValue) {
                    ForEach(items) { t in
                        Button(t.name) { engine.select(t) }
                    }
                }
            }
        }
        Divider()
        Toggle("Sound Effects", isOn: $sound.enabled)
        Picker("Focus Ambience", selection: $sound.ambience) {
            ForEach(Ambience.allCases) { Text($0.name).tag($0) }
        }
        Divider()
        Button("Open FlipFocus") { AppActions.showMain() }
        Button("Quit") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
