import SwiftUI

@main
struct NeoWeApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(store.colorScheme)
                .tint(.purple)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    // -tab launch arg is used only by scripts/screenshots.sh (simulator).
    @State private var tab: Int = {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-tab"), i + 1 < args.count {
            return Int(args[i + 1]) ?? 0
        }
        return 0
    }()
    var body: some View {
        if store.isLoggedIn {
            // Native iOS 26 TabView: system Liquid Glass tab bar that
            // minimizes on scroll — no custom tab bar, no fake glass.
            TabView(selection: $tab) {
                Tab("الرئيسية", systemImage: "house.fill", value: 0) { HomeView() }
                Tab("الباقات", systemImage: "shippingbox.fill", value: 1) { PackagesView() }
                Tab("خدمات", systemImage: "square.grid.2x2.fill", value: 2) { ServicesView() }
                Tab("العروض", systemImage: "gift.fill", value: 3) { OffersView() }
                Tab("الشحن", systemImage: "creditcard.fill", value: 4) { RechargeView() }
                Tab("الدعم", systemImage: "lifepreserver.fill", value: 5) { SupportView() }
                Tab("حسابي", systemImage: "person.crop.circle.fill", value: 6) { AccountView() }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
            .environment(\.layoutDirection, .rightToLeft)
            .task { await store.refresh() }
        } else {
            LoginView()
        }
    }
}
