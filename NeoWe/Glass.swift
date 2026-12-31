import SwiftUI

/// Real Liquid Glass on iOS 26+, material fallback below. Fast: no blur animation.
struct GlassCard: ViewModifier {
    var radius: CGFloat = 24
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: RoundedRectangle(cornerRadius: radius))
        } else {
            content
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius))
                .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(.white.opacity(0.25), lineWidth: 0.5))
        }
    }
}
extension View {
    func glassCard(radius: CGFloat = 24) -> some View { modifier(GlassCard(radius: radius)) }
}

struct AuroraBackground: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ZStack {
            (scheme == .dark ? Color(red: 0.04, green: 0.03, blue: 0.10)
                             : Color(red: 0.95, green: 0.94, blue: 1.0)).ignoresSafeArea()
            Circle().fill(Color.purple.opacity(scheme == .dark ? 0.45 : 0.30))
                .frame(width: 340, height: 340).blur(radius: 90)
                .offset(x: -120, y: -260)
            Circle().fill(Color.teal.opacity(scheme == .dark ? 0.35 : 0.22))
                .frame(width: 300, height: 300).blur(radius: 90)
                .offset(x: 140, y: 280)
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
                .stroke(AngularGradient(colors: [.purple, .indigo, .teal],
                                        center: .center),
                        style: StrokeStyle(lineWidth: 16, lineCap: .round))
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
