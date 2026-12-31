import Foundation
import SwiftUI
import UserNotifications

@MainActor
final class Store: ObservableObject {
    @Published var snapshot: AccountSnapshot?
    @Published var offers: [OfferItem] = []
    @Published var offersUpdated: Date?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var captchaImage: Data?
    @AppStorage("appearance") var appearance = "system" // system | light | dark
    @Published var demoMode = false // session only, never saved
    @AppStorage("alertThreshold") var alertThreshold = 90.0

    var isLoggedIn: Bool { snapshot != nil }
    var colorScheme: ColorScheme? {
        appearance == "light" ? .light : appearance == "dark" ? .dark : nil
    }

    init() {
        // Purge legacy on-disk snapshot cache from older builds; account
        // data is session-only now and is never written to disk.
        try? FileManager.default.removeItem(at: Self.cacheURL)
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-demo") {
            snapshot = .demo; demoMode = true
            offers = WEAPI.fallbackOffers; offersUpdated = Date()
        }
    }

    private static var cacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("snapshot.json")
    }

    func login(landline: String, password: String, remember: Bool = false, accountType: String = "internet") async {
        guard !isLoading else { return } // one login attempt at a time, ever
        isLoading = true; errorMessage = nil
        defer { isLoading = false }
        do {
            snapshot = try await WEAPI.shared.loginBegin(landline: landline, password: password, remember: remember, accountType: accountType)
            demoMode = false; checkQuotaAlert()
        } catch WEError.captchaNeeded(let data) {
            captchaImage = data
        } catch { errorMessage = error.localizedDescription }
    }
    func submitCaptcha(code: String) async {
        guard !isLoading else { return }
        isLoading = true; errorMessage = nil
        defer { isLoading = false }
        do {
            snapshot = try await WEAPI.shared.loginSubmitCaptcha(code: code)
            captchaImage = nil; demoMode = false; checkQuotaAlert()
        } catch WEError.captchaNeeded(let data) {
            captchaImage = data; errorMessage = "رمز التحقق غلط — اكتب الرمز اللي في الصورة الجديدة"
        } catch { errorMessage = error.localizedDescription }
    }
    func refresh() async {
        if demoMode { snapshot = .demo; await refreshOffers(); return }
        guard WEAPI.shared.hasSession else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            snapshot = try await WEAPI.shared.fetchSnapshot()
            checkQuotaAlert()
        } catch WEError.sessionExpired {
            // Never auto re-login: a stale saved password would burn WE's
            // limited incorrect-attempt slots without the user tapping.
            snapshot = nil; errorMessage = WEError.sessionExpired.localizedDescription
        } catch { errorMessage = error.localizedDescription }
        await refreshOffers()
    }
    func refreshOffers() async {
        if let items = try? await WEAPI.shared.fetchOffers(), !items.isEmpty {
            offers = items; offersUpdated = Date()
        }
    }
    var hasRememberedLogin: Bool { WEAPI.shared.hasRememberedLogin }
    func loginRemembered() async {
        guard let ll = Keychain.get("landline"), let pw = Keychain.get("password") else { return }
        await login(landline: ll, password: pw, remember: true)
    }
    func enterDemo() {
        demoMode = true; snapshot = .demo
        offers = WEAPI.fallbackOffers; offersUpdated = Date()
    }
    func logout() {
        WEAPI.shared.logout()
        snapshot = nil; demoMode = false
        try? FileManager.default.removeItem(at: Self.cacheURL)
    }

    private func checkQuotaAlert() {
        guard let s = snapshot, !s.isDemo, s.usedFraction * 100 >= alertThreshold else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "NeoWe — الباقة قربت تخلص"
            content.body = "افتح NeoWe عشان تشوف المتبقي" // no account numbers in notifications
            let req = UNNotificationRequest(identifier: "quota-\(Int(s.usedFraction * 100))",
                                            content: content, trigger: nil)
            center.add(req)
        }
    }
}
