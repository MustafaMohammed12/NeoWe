import SwiftUI
import LocalAuthentication

// Native SwiftUI throughout: NavigationStack, List/Form/Section, native
// pickers/toggles, sheets, searchable, refreshable, SF Symbols, Dynamic
// Type. Liquid Glass comes from the system (tab bar, toolbars, glass
// button styles) — no custom cards/bars mimicking system UI.

// MARK: Login (official MyWE form & substance, native components)
struct LoginView: View {
    @EnvironmentObject var store: Store
    @State private var landline = ""
    @State private var password = ""
    @State private var captchaCode = ""
    @State private var remember = false
    @State private var accountType = "internet"
    @State private var officialPage: OfficialLoginPage?
    private struct OfficialLoginPage: Identifiable { let id: String; let title: String; let url: String }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 6) {
                        Image(systemName: "wifi.circle.fill").font(.system(size: 56)).foregroundStyle(.purple)
                        Text("NeoWe").font(.largeTitle.bold())
                        Text("برنامجك الشخصي لمتابعة خطك — غير رسمي، مش تابع لـ WE")
                            .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.frame(maxWidth: .infinity).listRowBackground(Color.clear)
                }
                Section {
                    Picker("نوع الحساب", selection: $accountType) {
                        Text("إنترنت منزلي").tag("internet")
                        Text("خط أرضي").tag("landline")
                        Text("موبايل").tag("mobile")
                    }.pickerStyle(.segmented)
                    TextField("رقم الخدمة", text: $landline)
                        .keyboardType(.phonePad).textContentType(.telephoneNumber)
                    SecureField("كلمة المرور", text: $password).textContentType(.password)
                    if let data = store.captchaImage, let img = UIImage(data: data) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("WE طلبت رمز التحقق — اكتبه بنفسك", systemImage: "lock.shield")
                                .font(.subheadline.bold())
                            Image(uiImage: img).resizable().scaledToFit()
                                .frame(height: 70).clipShape(RoundedRectangle(cornerRadius: 12))
                            TextField("رمز التحقق", text: $captchaCode)
                                .autocorrectionDisabled().textInputAutocapitalization(.never)
                        }
                    }
                    if let err = store.errorMessage {
                        Label(err, systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline).foregroundStyle(.red)
                    }
                    Button {
                        Task {
                            if store.captchaImage != nil { await store.submitCaptcha(code: captchaCode) }
                            else { await store.login(landline: landline, password: password, remember: remember, accountType: accountType) }
                        }
                    } label: {
                        HStack {
                            if store.isLoading { ProgressView() }
                            Text(store.captchaImage != nil ? "تأكيد" : "دخول").bold()
                        }.frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent).tint(.purple)
                    .disabled(store.isLoading || landline.isEmpty || password.isEmpty)
                    Toggle("افتكر تسجيل الدخول (Keychain)", isOn: $remember)
                    if store.hasRememberedLogin && store.captchaImage == nil && accountType == "internet" {
                        Button { unlockRemembered() } label: {
                            Label("دخول بالبيانات المحفوظة", systemImage: "faceid")
                        }
                    }
                } footer: {
                    Text(accountType == "mobile"
                         ? "رقم الخدمة: رقم موبايل WE (015...)"
                         : "رقم الخدمة: رقم الأرضي بكود المحافظة")
                }
                Section("حساب WE الرسمي") {
                    Button("نسيت كلمة السر؟") {
                        officialPage = .init(id: "forgot", title: "استعادة كلمة السر — WE الرسمي", url: "https://my.te.eg/user/reset-password")
                    }
                    Button("تسجيل حساب جديد") {
                        officialPage = .init(id: "signup", title: "إنشاء حساب — WE الرسمي", url: "https://my.te.eg/user/signup")
                    }
                    ForEach(["Facebook", "Google", "Huawei", "Apple"], id: \.self) { name in
                        Button("الدخول عن طريق \(name)") {
                            officialPage = .init(id: "social", title: "الدخول بحساب شخصي — WE الرسمي", url: "https://my.te.eg/")
                        }
                    }
                    Button("الدخول من بوابة WE الرسمية بدل كده") {
                        officialPage = accountType == "landline"
                            ? .init(id: "landline", title: "دخول الخط الأرضي — WE الرسمي", url: "https://billing.te.eg/ar-EG/Login")
                            : .init(id: "portal", title: "بوابة WE الرسمية", url: "https://my.te.eg/")
                    }
                }
                Section {
                    Text("إنشاء الحساب واستعادة كلمة السر بيتموا برمز تحقق SMS على رقم الموبايل المسجل في التعاقد، على صفحة WE الرسمية.")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("الخصوصية: مفيش أي بيانات بتتحفظ افتراضياً — الجلسة في الذاكرة بس وبتتمسح لما تقفل البرنامج. لو فعّلت «افتكر تسجيل الدخول» بيتحفظ رقم الأرضي وكلمة السر بس في Keychain على جهازك. مفيش تحليلات ولا تتبع ولا سيرفر وسيط؛ الاتصال بسيرفرات WE الرسمية بس.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("تسجيل الدخول")
            .sensoryFeedback(.success, trigger: store.isLoggedIn)
        }
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(item: $officialPage) { page in
            NavigationStack { OfficialPageView(title: page.title, urlString: page.url) }
                .environment(\.layoutDirection, .rightToLeft)
        }
    }
    private func unlockRemembered() {
        let ctx = LAContext(); var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else {
            Task { await store.loginRemembered() }; return
        }
        ctx.evaluatePolicy(.deviceOwnerAuthentication,
                           localizedReason: "تأكيد هويتك للدخول بالبيانات المحفوظة") { ok, _ in
            if ok { Task { @MainActor in await store.loginRemembered() } }
        }
    }
}

// MARK: Home — agreed WE Glass Light hierarchy (mockup 01): greeting + WE
// mark, home-internet card FIRST (ring, plan/total, renewal, early renew),
// mobile balance card, 4 quick actions, landline bill card, offer line.
// Real WE data only: unknown values show login/empty text, never numbers.
struct HomeView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            ScrollView {
                GlassEffectContainer(spacing: 16) {
                    VStack(spacing: 16) {
                        header
                        if let s = store.snapshot {
                            homeInternetCard(s)
                            mobileCard(s)
                            quickActions
                            landlineCard
                            if let offer = store.offers.first {
                                Link(destination: URL(string: offer.url) ?? URL(string: "https://www.te.eg/en/personal/promotions")!) {
                                    Label("عرض ليك: \(offer.title)", systemImage: "gift.fill")
                                        .font(.subheadline.bold()).foregroundStyle(.purple)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        } else {
                            ContentUnavailableView("سجّل دخول الأول", systemImage: "person.crop.circle.badge.exclamationmark",
                                description: Text(store.errorMessage ?? "سجّل دخول بحساب WE عشان تشوف استهلاكك ورصيدك الحقيقيين."))
                        }
                    }.padding()
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("الرئيسية")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable { await store.refresh() }
            .toolbar {
                Button { Task { await store.refresh() } } label: { Image(systemName: "arrow.clockwise") }
            }
            .task { if store.offers.isEmpty { await store.refreshOffers() } }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(store.snapshot?.ownerName.isEmpty == false
                     ? "أهلاً، \(store.snapshot!.ownerName)" : "أهلاً بيك")
                    .font(.title.bold())
                Text(store.snapshot.map { "\($0.offerName) • \($0.landlineMasked)" }
                     ?? "إنترنت منزلي وموبايل وأرضي في مكان واحد")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Text("WE").font(.headline.bold()).foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(Circle().fill(.purple))
                .accessibilityLabel("WE")
        }
    }

    private func homeInternetCard(_ s: AccountSnapshot) -> some View {
        HStack(spacing: 16) {
            UsageRing(fraction: s.usedFraction, remainGB: s.remainGB, totalGB: s.totalGB)
                .scaleEffect(0.72).frame(width: 138, height: 138)
            VStack(alignment: .leading, spacing: 8) {
                Label("الإنترنت المنزلي", systemImage: "house.fill").font(.headline).foregroundStyle(.purple)
                Text("من \(String(format: "%.0f", s.totalGB)) جيجا").font(.title3.bold())
                if let d = s.daysLeft {
                    Text("التجديد بعد \(Int(d.rounded())) يوم • \(dateText(s.expires))")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                if let daily = s.dailyAllowanceGB {
                    Text("حصتك \(String(format: "%.1f", daily)) جيجا/يوم").font(.caption).foregroundStyle(.secondary)
                }
                NavigationLink { PortalServiceView(kind: "early-renew") } label: {
                    Text("تجديد مبكر").bold().frame(maxWidth: .infinity)
                }.buttonStyle(.glassProminent).tint(.purple)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 28))
    }

    private func mobileCard(_ s: AccountSnapshot) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Label("رصيدك", systemImage: "iphone").font(.headline).foregroundStyle(.purple)
                Text(egp(s.balanceEGP)).font(.largeTitle.bold())
                Text(s.renewalEGP.map { "تكلفة التجديد \(egp($0))" }
                     ?? "رصيد حسابك على WE")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            NavigationLink { PortalServiceView(kind: "voucher") } label: {
                Text("اشحن الآن").bold()
            }.buttonStyle(.glassProminent).tint(.teal)
        }
        .padding(18)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 28))
    }

    private var quickActions: some View {
        HStack(spacing: 12) {
            quick("شحن رصيد", "plus.circle.fill") { PortalServiceView(kind: "voucher") }
            quick("دفع فاتورة", "doc.text.fill") { PortalServiceView(kind: "invoices") }
            quick("تجديد مبكر", "arrow.triangle.2.circlepath") { PortalServiceView(kind: "early-renew") }
            quick("باقات إضافية", "cart.fill") { PortalServiceView(kind: "buy-addon") }
        }
    }
    private func quick<Dest: View>(_ title: String, _ icon: String,
                                   @ViewBuilder dest: @escaping () -> Dest) -> some View {
        NavigationLink { dest() } label: {
            VStack(spacing: 8) {
                Image(systemName: icon).font(.title2).foregroundStyle(.purple)
                Text(title).font(.caption.bold()).foregroundStyle(.primary)
                    .multilineTextAlignment(.center).lineLimit(2)
            }.frame(maxWidth: .infinity).padding(.vertical, 14)
        }
        .buttonStyle(.glass)
    }

    private var landlineCard: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Label("فاتورة الخط الأرضي", systemImage: "phone.fill").font(.headline)
                Text("المستحق وتاريخ الاستحقاق من حسابك على WE")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            NavigationLink { PortalServiceView(kind: "invoices") } label: {
                Text("ادفع").bold()
            }.buttonStyle(.glassProminent).tint(.purple)
        }
        .padding(18)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 28))
    }
}

// MARK: Packages
struct PackagesView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            List {
                if let s = store.snapshot {
                    Section(s.offerName) {
                        LabeledContent("تكلفة التجديد", value: egp(s.renewalEGP))
                        LabeledContent("الرصيد الحالي", value: egp(s.balanceEGP))
                        LabeledContent("تاريخ التجديد", value: dateText(s.expires))
                        if let d = s.daysLeft { LabeledContent("الأيام المتبقية", value: "\(Int(d.rounded())) يوم") }
                        if let down = s.downMbps { LabeledContent("السرعة", value: "لحد \(Int(down)) ميجا") }
                    }
                    Section("باقاتك") {
                        ForEach(s.bundles) { b in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(b.name).bold()
                                    if b.isMain { Text("أساسية").font(.caption.bold()).foregroundStyle(.purple) }
                                    Spacer()
                                    Text("\(String(format: "%.1f", b.remainGB)) / \(String(format: "%.0f", b.totalGB)) جيجا")
                                        .font(.subheadline)
                                }
                                ProgressView(value: b.totalGB > 0 ? b.usedGB / b.totalGB : 0).tint(.purple)
                                Text("مستخدم \(String(format: "%.1f", b.usedGB)) جيجا • تنتهي \(dateText(b.expires))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section {
                        NavigationLink { PortalServiceView(kind: "early-renew") } label: {
                            Label("تجديد مبكر", systemImage: "arrow.triangle.2.circlepath")
                        }
                        NavigationLink { PortalServiceView(kind: "buy-addon") } label: {
                            Label("شراء باقة إضافية", systemImage: "cart.fill")
                        }
                        NavigationLink { PortalServiceView(kind: "change-plan") } label: {
                            Label("تغيير الباقة", systemImage: "arrow.up.arrow.down.circle.fill")
                        }
                    }
                } else {
                    ContentUnavailableView("سجّل دخول الأول", systemImage: "shippingbox",
                        description: Text("باقاتك الحقيقية هتظهر بعد تسجيل الدخول."))
                }
            }
            .navigationTitle("الباقات")
            .refreshable { await store.refresh() }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

// MARK: Offers & News (real te.eg data only)
struct OffersView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            List {
                if store.offers.isEmpty {
                    ContentUnavailableView("مفيش عروض دلوقتي", systemImage: "gift",
                        description: Text(store.offersError ?? "لسه بنجيب عروض WE الرسمية…"))
                    Button("تحديث العروض") { Task { await store.refreshOffers() } }
                        .buttonStyle(.glassProminent).tint(.purple)
                }
                ForEach(store.offers) { offer in
                    Link(destination: URL(string: offer.url) ?? URL(string: "https://www.te.eg/en/personal/promotions")!) {
                        VStack(alignment: .leading, spacing: 4) {
                            Label(offer.title, systemImage: offer.kind == "news" ? "newspaper.fill" : "gift.fill")
                                .bold().foregroundStyle(.primary)
                            Text(offer.summary).font(.subheadline).foregroundStyle(.secondary)
                            Text("المصدر: te.eg").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    .contextMenu {
                        if let url = URL(string: offer.url) {
                            ShareLink(item: url) { Label("مشاركة العرض", systemImage: "square.and.arrow.up") }
                            Link(destination: url) { Label("فتح على te.eg", systemImage: "safari") }
                        }
                    }
                    .swipeActions(edge: .trailing) {
                        if let url = URL(string: offer.url) {
                            ShareLink(item: url) { Label("مشاركة", systemImage: "square.and.arrow.up") }
                        }
                    }
                }
            }
            .navigationTitle("العروض والأخبار")
            .refreshable { await store.refreshOffers() }
            .toolbar {
                Button { Task { await store.refreshOffers() } } label: { Image(systemName: "arrow.clockwise") }
            }
            .task { if store.offers.isEmpty { await store.refreshOffers() } }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

// MARK: Recharge / payment
struct RechargeView: View {
    @EnvironmentObject var store: Store
    private let amounts = [20, 50, 100, 200, 300, 500]
    @State private var selected = 100
    @State private var confirmOfficial = false
    var body: some View {
        NavigationStack {
            Form {
                Section("حسابك") {
                    LabeledContent("الرصيد الحالي", value: egp(store.snapshot?.balanceEGP))
                    if let renewal = store.snapshot?.renewalEGP {
                        LabeledContent("تكلفة التجديد", value: egp(renewal))
                    }
                }
                Section("مبلغ الشحن") {
                    Picker("المبلغ", selection: $selected) {
                        ForEach(amounts, id: \.self) { Text("\($0) جنيه").tag($0) }
                    }.pickerStyle(.segmented)
                    Stepper("أو حدد بنفسك: \(selected) جنيه", value: $selected, in: 10...2000, step: 10)
                }
                Section {
                    NavigationLink { PortalServiceView(kind: "voucher") } label: {
                        Label("شحن بكارت WE", systemImage: "creditcard.fill")
                    }
                    NavigationLink { PortalServiceView(kind: "cards") } label: {
                        Label("كارت محفوظ / دفع تلقائي", systemImage: "creditcard.and.123")
                    }
                    NavigationLink { PortalServiceView(kind: "auto-recharge") } label: {
                        Label("الشحن التلقائي", systemImage: "arrow.triangle.2.circlepath.circle.fill")
                    }
                    Button { confirmOfficial = true } label: {
                        Label("اشحن \(selected) جنيه من بوابة WE الرسمية", systemImage: "safari.fill")
                    }
                } footer: {
                    Text("الدفع بالكارت الجديد وApple Pay بيتم على بوابة WE الرسمية نفسها — البرنامج مبيشوفش بيانات الكارت ولا بيخزنها.")
                }
                Section("طرق شحن تانية") {
                    Label("فوري / مصاري / أمان / ممكن / Bee / سهل", systemImage: "storefront")
                    Label("فروع WE", systemImage: "building.2")
                    Label("خدمة العملاء 111 / الدعم الفني 19777", systemImage: "phone")
                }
            }
            .navigationTitle("الشحن والدفع")
            .confirmationDialog("الشحن على بوابة WE الرسمية؟", isPresented: $confirmOfficial) {
                Link("افتح بوابة WE الرسمية", destination: URL(string: "https://my.te.eg/")!)
                Button("إلغاء", role: .cancel) {}
            } message: {
                Text("هتكمل دفع \(selected) جنيه على صفحة WE الرسمية.")
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

// MARK: Support
struct SupportView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("اتصل بـ WE") {
                    supportLink("خدمة عملاء WE موبايل — 111", "phone.fill", "tel://111")
                    supportLink("الدعم الفني إنترنت منزلي — 19777", "wrench.and.screwdriver.fill", "tel://19777")
                    supportLink("من شبكة تانية — 01555000111", "phone.arrow.up.right.fill", "tel://01555000111")
                    supportLink("الجهاز القومي لتنظيم الاتصالات — 155", "building.columns.fill", "tel://155")
                }
                Section("خدمات رسمية") {
                    NavigationLink { PortalServiceView(kind: "ticket") } label: {
                        Label("بلاغ / طلب خدمة", systemImage: "envelope.fill")
                    }
                    NavigationLink { PortalServiceView(kind: "stores") } label: {
                        Label("فروع WE", systemImage: "mappin.circle.fill")
                    }
                    NavigationLink { PortalServiceView(kind: "appointment") } label: {
                        Label("حجز موعد في فرع", systemImage: "calendar.badge.clock")
                    }
                    supportLink("الموقع الرسمي my.te.eg", "safari.fill", "https://my.te.eg/")
                }
                Section("عن البرنامج") {
                    Text("NeoWe برنامج شخصي مفتوح المصدر، غير رسمي ومش تابع لشركة WE / Telecom Egypt. بيقرا بيانات خطك من بوابة my.te.eg الرسمية بحسابك انت، على جهازك بس.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("الدعم")
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
    private func supportLink(_ title: String, _ icon: String, _ url: String) -> some View {
        Link(destination: URL(string: url)!) { Label(title, systemImage: icon) }
    }
}

// MARK: Account / settings
struct AccountView: View {
    @EnvironmentObject var store: Store
    @State private var confirmLogout = false
    var body: some View {
        NavigationStack {
            Form {
                if let s = store.snapshot {
                    Section {
                        VStack(spacing: 6) {
                            Image(systemName: "person.crop.circle.fill").font(.system(size: 52)).foregroundStyle(.purple)
                            Text(s.ownerName.isEmpty ? "حسابي" : s.ownerName).font(.title3.bold())
                            Text("\(s.offerName) • \(s.landlineMasked)").font(.subheadline).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity).listRowBackground(Color.clear)
                    }
                }
                Section("المظهر") {
                    Picker("المظهر", selection: $store.appearance) {
                        Text("النظام").tag("system")
                        Text("فاتح").tag("light")
                        Text("دارك").tag("dark")
                    }.pickerStyle(.segmented)
                }
                Section("التنبيهات") {
                    Stepper("تنبيه قرب نفاد الباقة عند \(Int(store.alertThreshold))٪",
                            value: $store.alertThreshold, in: 50...100, step: 5)
                }
                Section("الخصوصية") {
                    Text("بيانات حسابك (استهلاك/رصيد/اسم) في الذاكرة بس أثناء الجلسة ومبتتحفظش على الجهاز. الاستثناء الوحيد: لو فعّلت «افتكر تسجيل الدخول» بيتحفظ رقم الأرضي وكلمة السر في Keychain. مفيش تحليلات/تتبع/لوجز، ومفيش سيرفر وسيط — الاتصال بـ WE الرسمية بس. تسجيل الخروج بيمسح كل حاجة.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Section {
                    Button(role: .destructive) { confirmLogout = true } label: {
                        Label("تسجيل الخروج ومسح البيانات", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                } footer: {
                    Text("NeoWe — غير رسمي، مش تابع لـ WE")
                }
            }
            .navigationTitle("حسابي")
            .confirmationDialog("تسجيل الخروج ومسح كل البيانات؟", isPresented: $confirmLogout) {
                Button("تسجيل الخروج", role: .destructive) { store.logout() }
                Button("إلغاء", role: .cancel) {}
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}
