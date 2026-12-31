import SwiftUI

@main
struct NeoWeApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(store.colorScheme)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @State private var tab: Int = {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-tab"), i + 1 < args.count {
            return Int(args[i + 1]) ?? 0
        }
        return 0
    }()
    private let tabs: [(String, String)] = [
        ("الرئيسية", "house.fill"), ("الباقات", "shippingbox.fill"),
        ("خدمات", "square.grid.2x2.fill"), ("العروض", "gift.fill"),
        ("الشحن", "creditcard.fill"), ("الدعم", "lifepreserver.fill"),
        ("حسابي", "person.crop.circle.fill")
    ]
    var body: some View {
        if store.isLoggedIn {
            ZStack(alignment: .bottom) {
                Group {
                    switch tab {
                    case 1: PackagesView()
                    case 2: ServicesView()
                    case 3: OffersView()
                    case 4: RechargeView()
                    case 5: SupportView()
                    case 6: AccountView()
                    default: HomeView()
                    }
                }
                .padding(.bottom, 64)
                HStack(spacing: 0) {
                    ForEach(Array(tabs.enumerated()), id: \.offset) { i, t in
                        Button {
                            withAnimation(.easeOut(duration: 0.18)) { tab = i }
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: t.1).font(.system(size: 17))
                                Text(t.0).font(.caption2)
                            }
                            .foregroundStyle(tab == i ? Color.purple : Color.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 6)
                .glassCard(radius: 28)
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
                .environment(\.layoutDirection, .rightToLeft)
            }
            .task { await store.refresh() }
        } else {
            LoginView()
        }
    }
}
