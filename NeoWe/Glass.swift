import SwiftUI

/// Native everything: Liquid Glass comes from iOS 26 itself — system
/// TabView/tab bar, toolbars, navigation, searchable, List/Form, and
/// .glass/.glassProminent button styles. No custom cards, bars, blur,
/// gradients or shine are drawn by NeoWe.
struct UsageRing: View {
    var fraction: Double
    var remainGB: Double
    var totalGB: Double
    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.10), lineWidth: 16)
            Circle().trim(from: 0, to: fraction)
                .stroke(Color.purple, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.6), value: fraction)
            VStack(spacing: 2) {
                Text("\(remainGB, specifier: "%.0f")").font(.system(size: 40, weight: .bold, design: .rounded))
                Text("جيجا متبقية").font(.subheadline).foregroundStyle(.secondary)
                Text("من \(totalGB, specifier: "%.0f") جيجا").font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(width: 190, height: 190)
    }
}

func egp(_ v: Double?) -> String {
    guard let v else { return "—" }
    return String(format: "%.2f جنيه", v)
}
func dateText(_ d: Date?) -> String {
    guard let d else { return "—" }
    let f = DateFormatter(); f.locale = Locale(identifier: "ar_EG"); f.dateStyle = .medium
    return f.string(from: d)
}
