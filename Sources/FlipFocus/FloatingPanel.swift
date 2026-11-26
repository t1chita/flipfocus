import AppKit
import SwiftUI

/// Borderless panel that floats above every app, on every Space, including full-screen apps.
final class FloatingPanel: NSPanel {
    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 320, height: 160),
                   styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false   // SwiftUI draws its own soft shadow
        animationBehavior = .utilityWindow
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class FloatingController: ObservableObject {
    @Published private(set) var isVisible = false
    private var panel: FloatingPanel?
    private let engine: TimerEngine

    init(engine: TimerEngine) {
        self.engine = engine
        if UserDefaults.standard.bool(forKey: Keys.floatVisible) {
            DispatchQueue.main.async { self.show() }
        }
        if ProcessInfo.processInfo.environment["FLIPFOCUS_STRESS"] != nil { runStressTest() }
    }

    /// Debug: rapidly switches templates, floating sizes and start/pause to shake out layout bugs.
    private func runStressTest() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.show() }
        let templates = Catalog.all
        let scales = [0.45, 0.6, 0.8, 1.0]
        for i in 0..<(templates.count * 3) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5 + Double(i) * 0.3) {
                self.engine.select(templates[i % templates.count])
                UserDefaults.standard.set(scales[i % scales.count], forKey: Keys.floatScale)
                if i % 2 == 0 { self.engine.toggle() }
                if i % 7 == 0 { self.engine.skip() }
            }
        }
    }

    func toggle() { isVisible ? hide() : show() }

    func show() {
        let panel = panel ?? makePanel()
        self.panel = panel
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.25
            panel.animator().alphaValue = 1
        }
        isVisible = true
        UserDefaults.standard.set(true, forKey: Keys.floatVisible)
    }

    func hide() {
        guard let panel else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.2
            panel.animator().alphaValue = 0
        }, completionHandler: {
            panel.orderOut(nil)
        })
        isVisible = false
        UserDefaults.standard.set(false, forKey: Keys.floatVisible)
    }

    private func makePanel() -> FloatingPanel {
        let panel = FloatingPanel()
        let root = FloatingTimerView()
            .environmentObject(engine)
            .environmentObject(self)
        let host = NSHostingView(rootView: root)
        // No automatic window sizing: SwiftUI-driven window resizing caused a layout loop.
        host.sizingOptions = []
        host.wantsLayer = true
        host.layer?.backgroundColor = .clear
        panel.contentView = host
        let initial = host.fittingSize
        panel.setContentSize(initial)

        if !panel.setFrameUsingName("FlipFocusFloating") {
            let size = initial
            if let screen = NSScreen.main?.visibleFrame {
                panel.setFrameOrigin(NSPoint(x: screen.maxX - size.width - 16, y: screen.maxY - size.height - 16))
            }
        }
        panel.setFrameAutosaveName("FlipFocusFloating")
        return panel
    }

    /// Called by the SwiftUI content when its natural size changes. Keeps the top-right corner fixed.
    func contentSizeChanged(_ size: CGSize) {
        guard let panel, size.width > 1, size.height > 1 else { return }
        let old = panel.frame
        guard abs(old.width - size.width) > 0.5 || abs(old.height - size.height) > 0.5 else { return }
        var frame = NSRect(x: old.maxX - size.width, y: old.maxY - size.height, width: size.width, height: size.height)
        // Keep the panel fully on screen.
        if let visible = (panel.screen ?? NSScreen.main)?.visibleFrame {
            frame.origin.x = min(max(frame.minX, visible.minX), visible.maxX - frame.width)
            frame.origin.y = min(max(frame.minY, visible.minY), visible.maxY - frame.height)
        }
        DispatchQueue.main.async { panel.setFrame(frame, display: true, animate: false) }
    }
}

struct FloatingTimerView: View {
    @EnvironmentObject private var engine: TimerEngine
    @EnvironmentObject private var floating: FloatingController
    @AppStorage(Keys.floatScale) private var scale: Double = 0.6
    @State private var hovering = false

    var body: some View {
        FlipClockCard(
            title: engine.template.title,
            label: engine.phaseLabel,
            groups: engine.groups,
            units: engine.units,
            pillColor: engine.accent,
            blink: (engine.isRunning || engine.isLive) && engine.seconds % 2 == 0,
            scale: scale
        )
        .overlay(alignment: .bottom) {
            if hovering && !engine.isLive {
                controls
                    .padding(.bottom, 8 * scale)
                    .transition(.move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.8)))
            }
        }
        .overlay(alignment: .topTrailing) {
            if hovering {
                Button { floating.hide() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(PressableStyle())
                .padding(8)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .overlay(alignment: .bottom) {
            // Thin progress line hugging the bottom edge.
            GeometryReader { geo in
                Capsule()
                    .fill(engine.accent)
                    .frame(width: max(0, geo.size.width * engine.progress), height: 2)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .animation(.linear(duration: 0.95), value: engine.progress)
            }
            .padding(.horizontal, 24 * scale)
            .padding(.bottom, 3)
            .opacity(hovering ? 0 : 0.9)
        }
        .scaleEffect(hovering ? 1.02 : 1)
        .shadow(color: .black.opacity(0.55), radius: 18, y: 8)
        .keyframeAnimator(initialValue: 1.0, trigger: engine.completionCount) { v, s in
            v.scaleEffect(s)
        } keyframes: { _ in
            KeyframeTrack {
                SpringKeyframe(1.08, duration: 0.18, spring: .snappy)
                SpringKeyframe(1.0, duration: 0.6, spring: .bouncy)
            }
        }
        .padding(24)   // room for the shadow and hover scale
        .fixedSize()
        .background(GeometryReader { geo in
            Color.clear
                .onAppear { floating.contentSizeChanged(geo.size) }
                .onChange(of: geo.size) { _, new in floating.contentSizeChanged(new) }
        })
        .onHover { h in withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { hovering = h } }
        .contextMenu {
            Picker("Size", selection: $scale) {
                Text("Small").tag(0.45)
                Text("Medium").tag(0.6)
                Text("Large").tag(0.8)
                Text("Extra Large").tag(1.0)
            }
            Divider()
            Button("Open FlipFocus") { AppActions.showMain() }
            Button("Hide Floating Timer") { floating.hide() }
        }
        .preferredColorScheme(.dark)
    }

    private var controls: some View {
        HStack(spacing: 6) {
            miniButton("arrow.counterclockwise") { engine.reset() }
            miniButton(engine.isRunning ? "pause.fill" : "play.fill", prominent: true) { engine.toggle() }
            if engine.template.kind == .pomodoro {
                miniButton("forward.end.fill") { engine.skip() }
            }
            miniButton("arrow.up.left.and.arrow.down.right") { AppActions.showMain() }
        }
        .padding(5)
        .background(Capsule().fill(.ultraThinMaterial))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.1)))
    }

    private func miniButton(_ symbol: String, prominent: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(prominent ? Color.black.opacity(0.85) : Theme.ink)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 26, height: 26)
                .background(Circle().fill(prominent ? AnyShapeStyle(engine.accent) : AnyShapeStyle(Color.white.opacity(0.08))))
        }
        .buttonStyle(PressableStyle(scale: 0.85))
    }
}
