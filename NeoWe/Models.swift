import Foundation

struct BundleQuota: Identifiable, Codable, Equatable {
    var id: String { name }
    var name: String
    var isMain: Bool
    var totalGB: Double
    var usedGB: Double
    var remainGB: Double
    var expires: Date?
}

struct AccountSnapshot: Codable, Equatable {
    var ownerName: String = ""
    var landlineMasked: String = ""
    var offerName: String = ""
    var balanceEGP: Double?
    var renewalEGP: Double?
    var downMbps: Double?
    var upMbps: Double?
    var bundles: [BundleQuota] = []
    var expires: Date?
    var daysLeft: Double?
    var syncedAt: Date = Date()

    var totalGB: Double { bundles.reduce(0) { $0 + $1.totalGB } }
    var remainGB: Double { bundles.reduce(0) { $0 + $1.remainGB } }
    var usedGB: Double { max(totalGB - remainGB, 0) }
    var usedFraction: Double { totalGB > 0 ? min(max(usedGB / totalGB, 0), 1) : 0 }
    var dailyAllowanceGB: Double? {
        guard let d = daysLeft, d > 0 else { return nil }
        return remainGB / max(d, 1)
    }

    // Screenshot seeding ONLY: reachable solely via the -screenshot-seed
    // launch argument used by scripts/screenshots.sh in the simulator.
    // No UI path sets this; production always shows real WE data or an
    // empty/login state.
    static var screenshotSeed: AccountSnapshot {
        AccountSnapshot(ownerName: "مستخدم WE", landlineMasked: "03****4567",
            offerName: "WE Space Super 200 GB", balanceEGP: 86.50, renewalEGP: 240,
            downMbps: 30, upMbps: 3,
            bundles: [BundleQuota(name: "الباقة الأساسية", isMain: true, totalGB: 200, usedGB: 124, remainGB: 76, expires: Date().addingTimeInterval(12*86400)),
                      BundleQuota(name: "باقة إضافية", isMain: false, totalGB: 20, usedGB: 5, remainGB: 15, expires: Date().addingTimeInterval(12*86400))],
            expires: Date().addingTimeInterval(12*86400), daysLeft: 12, syncedAt: Date())
    }
}

struct OfferItem: Identifiable, Codable, Equatable {
    var id: String { url }
    var title: String
    var summary: String
    var url: String
    var kind: String // offer | news
}

enum WEError: LocalizedError {
    case message(String)
    case captchaNeeded(imageData: Data)
    case sessionExpired
    var errorDescription: String? {
        switch self {
        case .message(let m): return m
        case .captchaNeeded: return "WE طلبت رمز التحقق"
        case .sessionExpired: return "الجلسة انتهت، سجل دخول تاني"
        }
    }
}
