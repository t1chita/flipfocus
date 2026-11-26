// Renders the app icon (1024×1024 PNG) — run: swift Scripts/make-icon.swift out.png
import SwiftUI
import AppKit

struct Icon: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 230, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 0.13), Color(white: 0.05)], startPoint: .top, endPoint: .bottom))
                .frame(width: 824, height: 824)
            HStack(spacing: 24) {
                card("2"); card("5")
            }
            .offset(y: -30)
            Capsule().fill(Color(red: 0.91, green: 0.47, blue: 0.23))
                .frame(width: 300, height: 52)
                .offset(y: 290)
        }
        .frame(width: 1024, height: 1024)
    }
    func card(_ t: String) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 44, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 0.18), Color(white: 0.11)], startPoint: .top, endPoint: .bottom))
            Text(t).font(.system(size: 330, weight: .semibold)).foregroundStyle(Color(red: 0.93, green: 0.91, blue: 0.87))
            Rectangle().fill(Color.black).frame(height: 8)
        }
        .frame(width: 280, height: 420)
    }
}

@MainActor func run() {
    let r = ImageRenderer(content: Icon())
    r.scale = 1
    guard let img = r.cgImage else { fatalError("render failed") }
    let rep = NSBitmapImageRep(cgImage: img)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
}
MainActor.assumeIsolated { run() }
