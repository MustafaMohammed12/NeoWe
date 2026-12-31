import SwiftUI
import LocalAuthentication

// MARK: Login
struct LoginView: View {
    @EnvironmentObject var store: Store
    @State private var landline = ""
    @State private var password = ""
    @State private var captchaCode = ""
    @State private var remember = false // default OFF: session only, nothing saved
    // Official MyWE account types: home internet / landline / mobile.
    @State private var accountType = "internet" // internet | landline | mobile
    @State private var officialPage: OfficialLoginPage?
    private struct OfficialLoginPage: Identifiable { let id: String; let title: String; let url: String }
    var body: some View {
        ZStack {
            AuroraBackground()
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 6) {
                        Image(systemName: "wifi.circle.fill").font(.system(size: 64)).foregroundStyle(.purple)
                        Text("NeoWe").font(.largeTitle.bold())
                        Text("برنامجك الشخصي لمتابعة خطك — غير رسمي، مش تابع لـ WE")
                            .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.padding(.top, 40)
                    VStack(spacing: 14) {
                        Picker("نوع الحساب", selection: $accountType) {
                            Text("إنترنت منزلي").tag("internet")
                            Text("خط أرضي").tag("landline")
                            Text("موبايل").tag("mobile")
                        }.pickerStyle(.segmented)
                        Text(accountType == "internet"
                             ? "رقم الخدمة: رقم الأرضي المشترك عليه الإنترنت بكود المحافظة"
                             : accountType == "landline"
                             ? "رقم الخدمة: رقم الخط الأرضي بكود المحافظة"
                             : "رقم الخدمة: رقم موبايل WE (015...)")
                            .font(.caption).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        TextField("رقم الخدمة", text: $landline)
                            .keyboardType(.phonePad).textContentType(.telephoneNumber)
                            .padding().glassCard(radius: 16)
                        SecureField("كلمة المرور", text: $password)
                            .textContentType(.password)
                            .padding().glassCard(radius: 16)
                        if let data = store.captchaImage, let img = UIImage(data: data) {
                            VStack(spacing: 10) {
                                Text("WE طلبت رمز التحقق — اكتبه بنفسك").font(.subheadline.bold())
                                Image(uiImage: img).resizable().scaledToFit()
                                    .frame(height: 70).clipShape(RoundedRectangle(cornerRadius: 12))
                                TextField("رمز التحقق", text: $captchaCode)
                                    .multilineTextAlignment(.center).autocorrectionDisabled()
                                    .textInputAutocapitalization(.never)
                                    .padding().glassCard(radius: 16)
                            }
                        }
                        if let err = store.errorMessage {
                            Text(err).font(.subheadline).foregroundStyle(.red).multilineTextAlignment(.center)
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
                            }.frame(maxWidth: .infinity).padding()
                        }
                        .buttonStyle(.glassProminent).tint(.purple)
                        .disabled(store.isLoading || landline.isEmpty || password.isEmpty)
                        HStack(spacing: 18) {
                            Button("نسيت كلمة السر؟") {
                                officialPage = OfficialLoginPage(id: "forgot", title: "استعادة كلمة السر — WE الرسمي", url: "https://my.te.eg/user/reset-password")
                            }
                            Button("تسجيل") {
                                officialPage = OfficialLoginPage(id: "signup", title: "إنشاء حساب — WE الرسمي", url: "https://my.te.eg/user/signup")
                            }
                        }.font(.subheadline)
                        VStack(spacing: 8) {
                            Text("الدخول عن طريق حساب شخصي").font(.caption).foregroundStyle(.secondary)
                            HStack(spacing: 14) {
                                ForEach(["Facebook", "Google", "Huawei", "Apple"], id: \.self) { name in
                                    Button(name) {
                                        officialPage = OfficialLoginPage(id: "social", title: "الدخول بحساب شخصي — WE الرسمي", url: "https://my.te.eg/")
                                    }.font(.caption.bold())
                                }
                            }
                        }
                        Button("الدخول من بوابة WE الرسمية بدل كده") {
                            officialPage = accountType == "landline"
                                ? OfficialLoginPage(id: "landline", title: "دخول الخط الأرضي — WE الرسمي", url: "https://billing.te.eg/ar-EG/Login")
                                : OfficialLoginPage(id: "portal", title: "بوابة WE الرسمية", url: "https://my.te.eg/")
                        }.font(.caption)
                        Text("إنشاء الحساب واستعادة كلمة السر بيتموا برمز تحقق SMS على رقم الموبايل المسجل في التعاقد، على صفحة WE الرسمية. الدخول بحسابات التواصل (Facebook/Google/Apple) متاح هناك برضه.")
                            .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        Toggle("افتكر تسجيل الدخول (Keychain)", isOn: $remember)
                            .font(.subheadline)
                        if store.hasRememberedLogin && store.captchaImage == nil && accountType == "internet" {
                            Button("دخول بالبيانات المحفوظة (بصمة/وجه)") { unlockRemembered() }
                        }
                        Text("الخصوصية: مفيش أي بيانات بتتحفظ افتراضياً — الجلسة في الذاكرة بس وبتتمسح لما تقفل البرنامج. لو فعّلت «افتكر تسجيل الدخول» بيتحفظ رقم الأرضي وكلمة السر بس في Keychain على جهازك. مفيش تحليلات ولا تتبع ولا سيرفر وسيط؛ الاتصال بسيرفرات WE الرسمية بس.")
                            .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.padding().glassCard()
                }.padding()
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(item: $officialPage) { page in
            NavigationStack { OfficialPageView(title: page.title, urlString: page.url) }
                .environment(\.layoutDirection, .rightToLeft)
        }
    }
    private func unlockRemembered() {
        let ctx = LAContext()
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else {
            Task { await store.loginRemembered() }; return
        }
        ctx.evaluatePolicy(.deviceOwnerAuthentication,
                           localizedReason: "تأكيد هويتك للدخول بالبيانات المحفوظة") { ok, _ in
            if ok { Task { @MainActor in await store.loginRemembered() } }
        }
    }
}

// MARK: Home
struct HomeView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    if let s = store.snapshot {
                        VStack(spacing: 16) {
                            header(s)
                            VStack(spacing: 12) {
                                UsageRing(fraction: s.usedFraction, remainGB: s.remainGB, totalGB: s.totalGB)
                                HStack(spacing: 12) {
                                    stat("المستخدم", "\(String(format: "%.1f", s.usedGB)) جيجا", "chart.bar.fill")
                                    stat("المتبقي", "\(String(format: "%.1f", s.remainGB)) جيجا", "checkmark.circle.fill")
                                    stat("نسبة الاستخدام", "\(Int(s.usedFraction * 100))٪", "percent")
                                }
                                if let daily = s.dailyAllowanceGB {
                                    Label("حصتك اليومية لحد التجديد: \(String(format: "%.1f", daily)) جيجا/يوم",
                                          systemImage: "calendar").font(.subheadline)
                                }
                            }.padding().glassCard()
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Label("الرصيد", systemImage: "wallet.pass.fill").font(.subheadline).foregroundStyle(.secondary)
                                    Text(egp(s.balanceEGP)).font(.title2.bold())
                                }.frame(maxWidth: .infinity, alignment: .leading).padding().glassCard()
                                VStack(alignment: .leading, spacing: 4) {
                                    Label("التجديد", systemImage: "arrow.triangle.2.circlepath").font(.subheadline).foregroundStyle(.secondary)
                                    Text(dateText(s.expires)).font(.headline)
                                    if let d = s.daysLeft { Text("فاضل \(Int(d.rounded())) يوم").font(.caption).foregroundStyle(.secondary) }
                                }.frame(maxWidth: .infinity, alignment: .leading).padding().glassCard()
                            }
                            Text("آخر تحديث: \(dateText(s.syncedAt))").font(.caption).foregroundStyle(.secondary)
                        }.padding()
                    } else {
                        VStack(spacing: 12) {
                            Image(systemName: "person.crop.circle.badge.exclamationmark").font(.system(size: 44)).foregroundStyle(.purple)
                            Text(store.errorMessage ?? "سجّل دخول بحساب WE عشان تشوف استهلاكك الحقيقي.").multilineTextAlignment(.center)
                        }.padding().glassCard().padding()
                    }
                }
                .refreshable { await store.refresh() }
            }
            .navigationTitle("الرئيسية")
            .toolbar {
                Button { Task { await store.refresh() } } label: { Image(systemName: "arrow.clockwise") }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
    private func header(_ s: AccountSnapshot) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(s.ownerName.isEmpty ? "أهلاً بيك" : "أهلاً، \(s.ownerName)").font(.title2.bold())
                Text("\(s.offerName) • \(s.landlineMasked)").font(.subheadline).foregroundStyle(.secondary)
                if let down = s.downMbps {
                    Text("سرعة لحد \(Int(down)) ميجا\(s.upMbps.map { " / رفع \(Int($0))" } ?? "")")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Image(systemName: "person.crop.circle.fill").font(.system(size: 40)).foregroundStyle(.purple)
        }
    }
    private func stat(_ title: String, _ value: String, _ icon: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).foregroundStyle(.purple)
            Text(value).font(.headline)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity)
    }
}

// MARK: Packages
struct PackagesView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    VStack(spacing: 14) {
                        if let s = store.snapshot {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(s.offerName).font(.title3.bold())
                                row("تكلفة التجديد", egp(s.renewalEGP))
                                row("الرصيد الحالي", egp(s.balanceEGP))
                                row("تاريخ التجديد", dateText(s.expires))
                                if let d = s.daysLeft { row("الأيام المتبقية", "\(Int(d.rounded())) يوم") }
                                if let down = s.downMbps { row("السرعة", "لحد \(Int(down)) ميجا") }
                            }.frame(maxWidth: .infinity, alignment: .leading).padding().glassCard()
                            ForEach(s.bundles) { b in
                                VStack(alignment: .leading, spacing: 8) {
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
                                }.padding().glassCard()
                            }
                            Link(destination: URL(string: "https://my.te.eg/")!) {
                                Label("تجديد / باقات إضافية من موقع WE الرسمي", systemImage: "safari")
                                    .frame(maxWidth: .infinity).padding()
                            }.buttonStyle(.glassProminent).tint(.purple)
                        }
                    }.padding()
                }.refreshable { await store.refresh() }
            }
            .navigationTitle("الباقات")
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
    private func row(_ k: String, _ v: String) -> some View {
        HStack { Text(k).foregroundStyle(.secondary); Spacer(); Text(v).bold() }.font(.subheadline)
    }
}

// MARK: Offers & News
struct OffersView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    VStack(spacing: 14) {
                        if let updated = store.offersUpdated {
                            Text("آخر تحديث من te.eg: \(dateText(updated))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        if store.offers.isEmpty {
                            VStack(spacing: 10) {
                                Text(store.offersError ?? "لسه بنجيب عروض WE الرسمية…").multilineTextAlignment(.center)
                                Button("تحديث العروض") { Task { await store.refreshOffers() } }
                                    .buttonStyle(.glassProminent).tint(.purple)
                            }.frame(maxWidth: .infinity).padding().glassCard()
                        }
                        ForEach(store.offers) { offer in
                            Link(destination: URL(string: offer.url) ?? URL(string: "https://www.te.eg/en/personal/promotions")!) {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Image(systemName: offer.kind == "news" ? "newspaper.fill" : "gift.fill")
                                            .foregroundStyle(.purple)
                                        Text(offer.title).bold().foregroundStyle(.primary)
                                        Spacer()
                                        Image(systemName: "arrow.up.left").font(.caption).foregroundStyle(.secondary)
                                    }
                                    Text(offer.summary).font(.subheadline).foregroundStyle(.secondary)
                                        .multilineTextAlignment(.leading)
                                    Text("المصدر: te.eg").font(.caption2).foregroundStyle(.secondary)
                                }.frame(maxWidth: .infinity, alignment: .leading).padding().glassCard()
                            }
                        }
                    }.padding()
                }.refreshable { await store.refreshOffers() }
            }
            .navigationTitle("العروض والأخبار")
            .toolbar {
                Button { Task { await store.refreshOffers() } } label: { Image(systemName: "arrow.clockwise") }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .task { if store.offers.isEmpty { await store.refreshOffers() } }
    }
}

// MARK: Recharge / payment (official web flow only)
struct RechargeView: View {
    @EnvironmentObject var store: Store
    private let amounts = [20, 50, 100, 200, 300, 500]
    @State private var selected = 100
    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("الرصيد الحالي", systemImage: "wallet.pass.fill").foregroundStyle(.secondary)
                            Text(egp(store.snapshot?.balanceEGP)).font(.largeTitle.bold())
                            if let renewal = store.snapshot?.renewalEGP {
                                Text("تكلفة التجديد: \(egp(renewal))").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading).padding().glassCard()
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach(amounts, id: \.self) { amount in
                                Button { selected = amount } label: {
                                    Text("\(amount) جنيه").bold().frame(maxWidth: .infinity).padding(.vertical, 14)
                                }
                                .buttonStyle(.glass)
                                .tint(selected == amount ? .purple : .gray)
                            }
                        }
                        Link(destination: URL(string: "https://my.te.eg/")!) {
                            Label("اشحن \(selected) جنيه من موقع WE الرسمي", systemImage: "creditcard.fill")
                                .frame(maxWidth: .infinity).padding()
                        }.buttonStyle(.glassProminent).tint(.purple)
                        Text("الدفع بيتم على صفحة WE الرسمية نفسها — البرنامج مبيشوفش بيانات الكارت ولا بيخزنها.")
                            .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        VStack(alignment: .leading, spacing: 10) {
                            Text("طرق شحن تانية").bold()
                            Label("فوري / مصاري / أمان / ممكن / Bee / سهل", systemImage: "storefront")
                            Label("فروع WE", systemImage: "building.2")
                            Label("خدمة العملاء 111 (موبايل) / 19777 (إنترنت منزلي)", systemImage: "phone")
                        }.frame(maxWidth: .infinity, alignment: .leading).padding().glassCard()
                    }.padding()
                }
            }
            .navigationTitle("الشحن والدفع")
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

// MARK: Support
struct SupportView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    VStack(spacing: 14) {
                        supportLink("خدمة عملاء WE موبايل — 111", "phone.fill", "tel://111")
                        supportLink("الدعم الفني إنترنت منزلي — 19777", "wrench.and.screwdriver.fill", "tel://19777")
                        supportLink("الموقع الرسمي my.te.eg", "safari.fill", "https://my.te.eg/")
                        supportLink("عروض WE الرسمية", "gift.fill", "https://www.te.eg/en/personal/promotions")
                        supportLink("أقرب فرع WE", "mappin.circle.fill", "https://www.te.eg/en/personal/stores")
                        VStack(alignment: .leading, spacing: 8) {
                            Text("عن البرنامج").bold()
                            Text("NeoWe برنامج شخصي مفتوح المصدر، غير رسمي ومش تابع لشركة WE / Telecom Egypt. بيقرا بيانات خطك من بوابة my.te.eg الرسمية بحسابك انت، على جهازك بس.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity, alignment: .leading).padding().glassCard()
                    }.padding()
                }
            }
            .navigationTitle("الدعم")
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
    private func supportLink(_ title: String, _ icon: String, _ url: String) -> some View {
        Link(destination: URL(string: url)!) {
            HStack {
                Image(systemName: icon).foregroundStyle(.purple).frame(width: 32)
                Text(title).foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.left").font(.caption).foregroundStyle(.secondary)
            }.padding().glassCard()
        }
    }
}

// MARK: Account / settings
struct AccountView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    VStack(spacing: 14) {
                        if let s = store.snapshot {
                            VStack(spacing: 6) {
                                Image(systemName: "person.crop.circle.fill").font(.system(size: 56)).foregroundStyle(.purple)
                                Text(s.ownerName.isEmpty ? "حسابي" : s.ownerName).font(.title3.bold())
                                Text("\(s.offerName) • \(s.landlineMasked)").font(.subheadline).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity).padding().glassCard()
                        }
                        VStack(alignment: .leading, spacing: 12) {
                            Text("المظهر").bold()
                            Picker("المظهر", selection: $store.appearance) {
                                Text("النظام").tag("system")
                                Text("فاتح").tag("light")
                                Text("دارك").tag("dark")
                            }.pickerStyle(.segmented)
                            Text("تنبيه قرب نفاد الباقة عند \(Int(store.alertThreshold))٪").bold()
                            Slider(value: $store.alertThreshold, in: 50...100, step: 5).tint(.purple)
                        }.frame(maxWidth: .infinity, alignment: .leading).padding().glassCard()
                        VStack(alignment: .leading, spacing: 8) {
                            Text("الخصوصية").bold()
                            Text("بيانات حسابك (استهلاك/رصيد/اسم) في الذاكرة بس أثناء الجلسة ومبتتحفظش على الجهاز. الاستثناء الوحيد: لو فعّلت «افتكر تسجيل الدخول» بيتحفظ رقم الأرضي وكلمة السر في Keychain. مفيش تحليلات/تتبع/لوجز، ومفيش سيرفر وسيط — الاتصال بـ WE الرسمية بس. تسجيل الخروج بيمسح كل حاجة.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity, alignment: .leading).padding().glassCard()
                        Button(role: .destructive) { store.logout() } label: {
                            Label("تسجيل الخروج ومسح البيانات", systemImage: "rectangle.portrait.and.arrow.right")
                                .frame(maxWidth: .infinity).padding()
                        }.buttonStyle(.glass)
                        Text("NeoWe — غير رسمي، مش تابع لـ WE").font(.caption).foregroundStyle(.secondary)
                    }.padding()
                }
            }
            .navigationTitle("حسابي")
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}
