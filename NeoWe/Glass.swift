import SwiftUI

/// REAL native Liquid Glass (iOS 26+ deployment target — Mustafa's iPhone
/// runs iOS 27). No hand-rolled blur/gradient/shine anywhere: every card and
/// control uses Apple's own glassEffect / glass button styles, the tab bar
/// and navigation/search are the system ones.
struct GlassCard: ViewModifier {
    var radius: CGFloat = 24
    var interactive: Bool = false
    func body(content: Content) -> some View {
        content.glassEffect(interactive ? .regular.interactive() : .regular,
                            in: RoundedRectangle(cornerRadius: radius))
    }
}
extension View {
    func glassCard(radius: CGFloat = 24, interactive: Bool = false) -> some View {
        modifier(GlassCard(radius: radius, interactive: interactive))
    }
}

/// Clean system background with a whisper of WE purple so the glass has
/// something real to refract — no pastel blobs, no blur circles.
struct AuroraBackground: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            LinearGradient(
                colors: [Color.purple.opacity(scheme == .dark ? 0.22 : 0.10), .clear],
                startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        }
    }
}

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
