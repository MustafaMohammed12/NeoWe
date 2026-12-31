import SwiftUI
import WebKit

// MARK: - Official WE service catalogue (MyWE parity layer)
// Native where NeoWe already has real account data; official WE web page
// inside the app where the transaction needs WE's own login/payment;
// plain info where the service lives in another WE app/channel.
// No private APIs, no credential handling here, nothing saved.

enum ServiceAction {
    case officialWeb(String)   // opened in-app, labelled official
    case call(String)
    case info(String)          // Arabic explanation sheet
    case native(String)        // native NeoWe flow on official portal endpoints
}

struct WEService: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let group: String
    let action: ServiceAction
    var badge: String? = nil
}

enum WECatalog {
    static let portal = "https://my.te.eg/"
    static let weSpace = "https://www.te.eg/en/personal/home/we-internet/we-space/"
    static let promotions = "https://www.te.eg/en/personal/promotions"
    static let wePay = "https://te.eg/en/personal/we-pay"
    static let weBonus = "https://te.eg/en/w/we-bonus-service"
    static let fixedVoiceFAQ = "https://www.te.eg/about-te/faq/fixed-voice"
    static let broadbandFAQ = "https://www.te.eg/en/about-te/faq/fixed-broadband"
    static let mobileFAQ = "https://te.eg/en/about-te/faq"
    static let deleteAccount = "https://www.te.eg/en/delete-my-account"

    static let services: [WEService] = [
        // Home internet transactions (official portal flow)
        .init(id: "early-renew", title: "التجديد المبكر", subtitle: "جدّد باقتك قبل معادها بنفس خطوات MyWE", icon: "arrow.triangle.2.circlepath", group: "الإنترنت المنزلي", action: .native("early-renew")),
        .init(id: "change-plan", title: "تغيير الباقة", subtitle: "ترقية أو تخفيض باقة WE Space", icon: "arrow.up.arrow.down.circle.fill", group: "الإنترنت المنزلي", action: .native("change-plan")),
        .init(id: "addons", title: "الباقات الإضافية", subtitle: "إكسترا 20/50/100 جيجا وGiga Tank", icon: "plus.circle.fill", group: "الإنترنت المنزلي", action: .info("addons")),
        .init(id: "gaming", title: "باقات الألعاب", subtitle: "PlayStation وGAME ON من غير ما تاكل من باقتك", icon: "gamecontroller.fill", group: "الإنترنت المنزلي", action: .info("gaming")),
        .init(id: "salefny", title: "سلفني إنترنت", subtitle: "5 جيجا بـ10 جنيه ليومين لو الخط وقف لعدم السداد", icon: "bolt.fill", group: "الإنترنت المنزلي", action: .info("salefny")),
        .init(id: "plan-catalog", title: "كل باقات WE Space", subtitle: "السرعات والسعات والأسعار الرسمية", icon: "list.bullet.rectangle.fill", group: "الإنترنت المنزلي", action: .info("catalog")),
        .init(id: "router", title: "الراوتر والواي فاي", subtitle: "فحص سريع وحل مشاكل الاتصال في البيت", icon: "wifi.router.fill", group: "الإنترنت المنزلي", action: .info("router")),
        .init(id: "usage-history", title: "سجل الاستهلاك", subtitle: "استهلاكك اليومي والشهري من WE", icon: "chart.bar.fill", group: "الإنترنت المنزلي", action: .native("usage-history")),
        .init(id: "buy-addon", title: "شراء باقة إضافية", subtitle: "اشتري إكسترا من رصيدك بنفس خطوات MyWE", icon: "cart.fill", group: "الإنترنت المنزلي", action: .native("buy-addon")),
        // Bills & recharge
        .init(id: "invoices", title: "الفواتير والمستحقات", subtitle: "فواتيرك والمبالغ المستحقة على حسابك", icon: "doc.text.fill", group: "الشحن والفواتير", action: .native("invoices")),
        .init(id: "voucher", title: "شحن بكارت", subtitle: "اشحن كارت WE على خطك من هنا", icon: "creditcard.fill", group: "الشحن والفواتير", action: .native("voucher")),
        .init(id: "logs", title: "سجل الشحن والدفع", subtitle: "آخر عمليات الشحن والدفع والتحويل", icon: "clock.arrow.circlepath", group: "الشحن والفواتير", action: .native("logs")),
        .init(id: "pay-others", title: "الدفع لحد تاني", subtitle: "اتحقق من رقمه واعرض عروضه وادفعله", icon: "person.2.fill", group: "الشحن والفواتير", action: .native("pay-others")),
        .init(id: "promise", title: "وعد بالدفع", subtitle: "طلب إمهال سداد لو الفاتورة واقفة", icon: "hand.raised.fill", group: "الشحن والفواتير", action: .native("promise")),
        .init(id: "recharge-calc", title: "حاسبة الشحن بالضريبة", subtitle: "اعرف تشحن كام بالظبط عشان التجديد يعدي", icon: "calculator.fill", group: "الشحن والفواتير", action: .info("calc")),
        .init(id: "landline", title: "الخط الأرضي وباقاته", subtitle: "WE أرضي، إكسترا دقائق، تجديد وتغيير", icon: "phone.fill", group: "الشحن والفواتير", action: .officialWeb(fixedVoiceFAQ), badge: "رسمي"),
        .init(id: "we-pay", title: "WE Pay", subtitle: "المحفظة: تحويل، فواتير، كاش إن/آوت — 565", icon: "wallet.pass.fill", group: "الشحن والفواتير", action: .officialWeb(wePay), badge: "رسمي"),
        // Mobile
        .init(id: "mobile-codes", title: "أكواد خط WE موبايل", subtitle: "رصيد، متبقي الباقة، تحويل، سلفني، كلمني", icon: "number.circle.fill", group: "الموبايل", action: .info("codes")),
        .init(id: "mobile-plans", title: "باقات الموبايل", subtitle: "Control وNitro وWE Gold من الموقع الرسمي", icon: "iphone", group: "الموبايل", action: .officialWeb(mobileFAQ), badge: "رسمي"),
        .init(id: "we-air", title: "WE Air", subtitle: "إنترنت هوائي 4G/5G: باقات وتجديد وإضافات", icon: "antenna.radiowaves.left.and.right", group: "الموبايل", action: .officialWeb("https://te.eg/en/personal/we-air-prepaid"), badge: "رسمي"),
        // Rewards & offers
        .init(id: "we-bonus", title: "WE Bonus", subtitle: "نقطك وقيمتها واستبدالها عند الشركاء", icon: "star.circle.fill", group: "المكافآت والعروض", action: .native("bonus")),
        .init(id: "bonus-deals", title: "Bonus Deals", subtitle: "خصومات مطاعم وإلكترونيات وغيرها", icon: "tag.fill", group: "المكافآت والعروض", action: .officialWeb(weBonus), badge: "رسمي"),
        .init(id: "news", title: "جديد WE والعروض", subtitle: "أحدث عروض وأخبار WE من حسابك", icon: "newspaper.fill", group: "المكافآت والعروض", action: .native("news")),
        // Support
        .init(id: "fault", title: "الإبلاغ عن عطل", subtitle: "إنترنت فاصل أو بطيء أو حرارة الأرضي", icon: "wrench.and.screwdriver.fill", group: "الدعم", action: .info("fault")),
        .init(id: "complaint", title: "بلاغ / طلب خدمة", subtitle: "ابعت بلاغك لـ WE من هنا", icon: "envelope.fill", group: "الدعم", action: .native("ticket")),
        .init(id: "appointment", title: "حجز موعد في فرع", subtitle: "مواعيدك وفروع WE", icon: "calendar.badge.clock", group: "الدعم", action: .native("appointment")),
        .init(id: "stores", title: "فروع WE", subtitle: "دوّر على أقرب فرع", icon: "mappin.circle.fill", group: "الدعم", action: .native("stores")),
        .init(id: "chat", title: "شات خدمة العملاء", subtitle: "محادثة رسمية من موقع WE", icon: "bubble.left.and.bubble.right.fill", group: "الدعم", action: .officialWeb("https://www.te.eg/"), badge: "رسمي"),
        .init(id: "call111", title: "خدمة العملاء 111", subtitle: "من خط WE أو الأرضي", icon: "phone.circle.fill", group: "الدعم", action: .call("tel://111")),
        .init(id: "call19777", title: "الدعم الفني 19777", subtitle: "إنترنت منزلي وأعطال", icon: "headphones", group: "الدعم", action: .call("tel://19777")),
        .init(id: "call-other", title: "من شبكة تانية", subtitle: "01555000111", icon: "phone.arrow.up.right.fill", group: "الدعم", action: .call("tel://01555000111")),
        .init(id: "ntra", title: "تصعيد للجهاز القومي 155", subtitle: "لو الشكوى ما اتحلتش مع WE", icon: "building.columns.fill", group: "الدعم", action: .call("tel://155")),
        // Account
        .init(id: "multi-line", title: "خطوطي المرتبطة", subtitle: "أرضي وإنترنت وموبايل في حساب واحد", icon: "rectangle.stack.fill", group: "حسابي", action: .native("lines")),
        .init(id: "delete-account", title: "حذف حساب MyWE", subtitle: "الخطوات الرسمية من WE", icon: "trash.fill", group: "حسابي", action: .officialWeb(deleteAccount), badge: "رسمي"),
    ]

    static let groups = ["الإنترنت المنزلي", "الشحن والفواتير", "الموبايل", "المكافآت والعروض", "الدعم", "حسابي"]

    // Official WE Space add-ons (te.eg, VAT excluded, Dec 2026)
    static let addOns: [(String, String)] = [
        ("إكسترا 20 جيجا", "60 جنيه — مرة واحدة أو تجديد تلقائي كل 30 يوم"),
        ("إكسترا 50 جيجا", "120 جنيه — مرة واحدة أو تجديد تلقائي كل 30 يوم"),
        ("إكسترا 100 جيجا", "190 جنيه — مرة واحدة أو تجديد تلقائي كل 30 يوم"),
        ("Giga Tank 400 جيجا", "500 جنيه — مرة واحدة"),
        ("Giga Tank 2000 جيجا", "2000 جنيه — مرة واحدة"),
        ("سلفني 5 جيجا", "10 جنيه — يومين، لو الخط واقف لعدم السداد"),
    ]
    static let gaming: [(String, String)] = [
        ("PlayStation 150 جيجا", "120 جنيه / 30 يوم — ألعاب PS بس"),
        ("PlayStation 300 جيجا", "240 جنيه / 30 يوم — ألعاب PS بس"),
        ("GAME ON 40 جيجا", "40 جنيه / 30 يوم — ألعاب مختارة"),
    ]
    // Sample of official WE Space catalogue (VAT excluded)
    static let planCatalog: [(String, String)] = [
        ("Super 100 جيجا — 30 ميجا", "150 جنيه/شهر"),
        ("Super 150 جيجا — 30 ميجا", "260 جنيه/شهر"),
        ("Super 200 جيجا — 30 ميجا", "330 جنيه/شهر"),
        ("Super 250 جيجا — 30 ميجا", "395 جنيه/شهر"),
        ("Super 500 جيجا — 30 ميجا", "660 جنيه/شهر"),
        ("750 جيجا — 30 ميجا", "925 جنيه/شهر"),
        ("250 جيجا — 70 ميجا", "590 جنيه/شهر"),
        ("250 جيجا — 100 ميجا", "785 جنيه/شهر"),
        ("1500 جيجا — 200 ميجا", "2350 جنيه/شهر"),
        ("3 تيرا — 1 جيجا", "3500 جنيه/شهر"),
    ]
    static let mobileCodes: [(String, String)] = [
        ("الرصيد", "*550#"),
        ("متبقي الباقة", "*414#"),
        ("شحن كارت", "*555*رقم الكارت#"),
        ("تحويل رصيد", "*551*الرقم*المبلغ#"),
        ("سلفني", "*504#"),
        ("كلمني شكراً", "*515*الرقم#"),
        ("رقمي", "*688#"),
        ("باقات النت Nitro", "*999#"),
        ("تجديد باقة النت بدري", "*999*2#"),
        ("إلغاء باقة النت", "*999*0#"),
        ("WE Pay", "*7#"),
    ]
}

// MARK: - In-app official page (non-persistent: no cookies/cache saved)
struct OfficialWebView: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .nonPersistent()
        let web = WKWebView(frame: .zero, configuration: cfg)
        web.load(URLRequest(url: url))
        return web
    }
    func updateUIView(_ web: WKWebView, context: Context) {}
}

struct OfficialPageView: View {
    let title: String
    let urlString: String
    var body: some View {
        VStack(spacing: 0) {
            Label("صفحة WE الرسمية — NeoWe مبيشوفش بيانات الدفع", systemImage: "lock.shield.fill")
                .font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity).padding(.vertical, 8)
            if let url = URL(string: urlString) { OfficialWebView(url: url) }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Services tab
struct ServicesView: View {
    @EnvironmentObject var store: Store
    @State private var query = ""
    @State private var infoKey: String?
    private var filtered: [WEService] {
        query.isEmpty ? WECatalog.services
            : WECatalog.services.filter { $0.title.contains(query) || $0.subtitle.contains(query) }
    }
    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        if let s = store.snapshot { forecastCard(s) }
                        ForEach(WECatalog.groups, id: \.self) { group in
                            let items = filtered.filter { $0.group == group }
                            if !items.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text(group).font(.headline)
                                    ForEach(items) { serviceRow($0) }
                                }
                            }
                        }
                        Text("الخدمات اللي عليها «رسمي» بتفتح صفحة WE الرسمية جوه البرنامج، وتسجيل الدخول والدفع هناك على سيرفرات WE بس.")
                            .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.padding()
                }
            }
            .navigationTitle("خدمات WE")
            .searchable(text: $query, prompt: "دوّر على خدمة")
            .sheet(item: Binding(get: { infoKey.map { InfoKey(id: $0) } },
                                 set: { infoKey = $0?.id })) { key in
                ServiceInfoView(key: key.id).environmentObject(store)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    private struct InfoKey: Identifiable { let id: String }

    @ViewBuilder private func serviceRow(_ s: WEService) -> some View {
        switch s.action {
        case .officialWeb(let url):
            NavigationLink { OfficialPageView(title: s.title, urlString: url) } label: { rowLabel(s) }
        case .call(let url):
            Link(destination: URL(string: url)!) { rowLabel(s) }
        case .info(let key):
            Button { infoKey = key } label: { rowLabel(s) }
        case .native(let kind):
            NavigationLink { PortalServiceView(kind: kind) } label: { rowLabel(s) }
        }
    }
    private func rowLabel(_ s: WEService) -> some View {
        HStack(spacing: 12) {
            Image(systemName: s.icon).foregroundStyle(.purple).frame(width: 34)
                .font(.system(size: 20))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(s.title).bold().foregroundStyle(.primary)
                    if let b = s.badge {
                        Text(b).font(.caption2.bold()).foregroundStyle(.white)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(.purple))
                    }
                }
                Text(s.subtitle).font(.caption).foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }
            Spacer()
            Image(systemName: "chevron.left").font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding().glassCard()
    }

    private func forecastCard(_ s: AccountSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("توقع استهلاكك", systemImage: "chart.line.uptrend.xyaxis").bold()
            if let daily = s.dailyAllowanceGB {
                Text("متبقي \(String(format: "%.1f", s.remainGB)) جيجا — حصتك \(String(format: "%.1f", daily)) جيجا/يوم لحد التجديد.")
                    .font(.subheadline)
            }
            if let d = s.daysLeft, d < 30, s.usedGB > 0 {
                let elapsed = max(30 - d, 1)
                let projected = s.usedGB / elapsed * 30
                Text("بمعدل استهلاكك الحالي هتوصل لحوالي \(String(format: "%.0f", projected)) جيجا آخر الشهر من \(String(format: "%.0f", s.totalGB)) جيجا.")
                    .font(.subheadline).foregroundStyle(projected > s.totalGB ? .red : .secondary)
            }
            if let renewal = s.renewalEGP, let bal = s.balanceEGP {
                let need = max(renewal * 1.14 - bal, 0)
                Text(need > 0
                     ? "عشان التجديد يعدي محتاج تشحن حوالي \(String(format: "%.2f", need)) جنيه (شامل ضريبة القيمة المضافة)."
                     : "رصيدك يكفي التجديد الجاي.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding().glassCard()
    }
}

// MARK: - Info sheets
struct ServiceInfoView: View {
    @EnvironmentObject var store: Store
    let key: String
    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView { content.padding() }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
    private var title: String {
        switch key {
        case "addons": return "الباقات الإضافية"
        case "gaming": return "باقات الألعاب"
        case "salefny": return "سلفني إنترنت"
        case "catalog": return "باقات WE Space"
        case "router": return "الراوتر والواي فاي"
        case "calc": return "حاسبة الشحن"
        case "codes": return "أكواد WE موبايل"
        case "fault": return "الإبلاغ عن عطل"
        case "multiline": return "أكتر من خط"
        default: return "خدمة WE"
        }
    }
    @ViewBuilder private var content: some View {
        VStack(spacing: 14) {
            switch key {
            case "addons": priceList(WECatalog.addOns, note: "الأسعار من te.eg من غير ضريبة القيمة المضافة، وقابلة للتغيير. الشراء من بوابة WE الرسمية.")
            case "gaming": priceList(WECatalog.gaming, note: "بتتجدد كل 30 يوم ومبتاكلش من الباقة الأساسية. الاشتراك من بوابة WE الرسمية أو 111.")
            case "catalog": priceList(WECatalog.planCatalog, note: "عيّنة من كتالوج WE Space الرسمي، الأسعار من غير الضريبة. القائمة الكاملة على te.eg.")
            case "codes": priceList(WECatalog.mobileCodes, note: "الأكواد دي بتتطلب من خط WE موبايل نفسه في تطبيق التليفون.")
            case "salefny":
                textCard("لو خطك واقف عشان فاتورة/تجديد ما اتدفعش، سلفني بيديك 5 جيجا بـ10 جنيه (من غير الضريبة) صالحة يومين بالسرعة الأصلية، والمبلغ بيتخصم لما تشحن. التفعيل من بوابة WE الرسمية أو 111.")
            case "router":
                textCard("1) افصل الراوتر 30 ثانية وشغّله تاني.\n2) اتأكد إن لمبة DSL/Internet ثابتة مش بترعش.\n3) قرّب من الراوتر وجرّب كابل لو تقدر عشان تفرّق بين عطل خط وعطل واي فاي.\n4) صفحة الراوتر غالباً 192.168.1.1 — غيّر اسم/باسورد الواي فاي من هناك، ومتشاركش باسورد الأدمن.\n5) لو السرعة واقعة لـ256K غالباً الباقة خلصت — شوف المتبقي في الرئيسية.")
            case "fault":
                textCard("قبل ما تبلّغ: جرّب ريستارت الراوتر، واتأكد إن الباقة ما خلصتش وإن مفيش فاتورة واقفة.\n\nالبلاغ: 19777 أو 111 من الأرضي نفسه، أو شات/طلب من موقع WE الرسمي. جهّز رقم الأرضي ووقت بداية المشكلة، واحتفظ برقم الشكوى.\n\nلو ما اتحلتش بعد بلاغ WE، صعّد للجهاز القومي لتنظيم الاتصالات 155.")
            case "multiline":
                textCard("MyWE الرسمي بيربط الأرضي والإنترنت المنزلي وخطوط الموبايل في حساب واحد. NeoWe حالياً بيتابع خط إنترنت منزلي واحد بالدخول الرسمي، وخدمات الموبايل/الأرضي موجودة هنا كأكواد وصفحات رسمية. إدارة الخطوط المتعددة كاملة من بوابة WE الرسمية.")
            case "calc":
                calcCard
            default:
                textCard("الخدمة دي على قنوات WE الرسمية.")
            }
            NavigationLink { OfficialPageView(title: "بوابة WE الرسمية", urlString: WECatalog.portal) } label: {
                Label("افتح بوابة WE الرسمية", systemImage: "safari.fill")
                    .frame(maxWidth: .infinity).padding()
            }.buttonStyle(.borderedProminent).tint(.purple)
        }
    }
    private var calcCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let s = store.snapshot, let renewal = s.renewalEGP {
                let bal = s.balanceEGP ?? 0
                Text("تكلفة التجديد: \(egp(renewal))").bold()
                Text("بالضريبة 14٪: \(egp(renewal * 1.14))").font(.subheadline)
                Text("رصيدك الحالي: \(egp(bal))").font(.subheadline)
                Text("المطلوب شحنه: \(egp(max(renewal * 1.14 - bal, 0)))")
                    .font(.title3.bold()).foregroundStyle(.purple)
                Text("WE بتخصم 14٪ ضريبة قيمة مضافة من مبلغ الشحن، فاشحن الرقم ده أو أكتر عشان التجديد يعدي من أول مرة.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("سجّل دخول عشان نحسب على باقتك ورصيدك الحقيقيين.").font(.subheadline)
            }
        }.frame(maxWidth: .infinity, alignment: .leading).padding().glassCard()
    }
    private func priceList(_ rows: [(String, String)], note: String) -> some View {
        VStack(spacing: 10) {
            ForEach(rows, id: \.0) { r in
                HStack {
                    Text(r.0).bold()
                    Spacer()
                    Text(r.1).font(.subheadline).foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                }.padding().glassCard()
            }
            Text(note).font(.caption).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }
    private func textCard(_ text: String) -> some View {
        Text(text).font(.subheadline)
            .frame(maxWidth: .infinity, alignment: .leading).padding().glassCard()
    }
}
