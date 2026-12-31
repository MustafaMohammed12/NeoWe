import SwiftUI

// MARK: - Official portal services, native NeoWe interface
// Endpoints discovered 31 Dec 2026 in the PUBLIC my.te.eg web bundle
// (my.te.eg/echannel/static/js/main.*.js — endpoint path strings are plain
// in the bundle; payload keys are obfuscated, so payloads below use the
// session field names the bundle itself uses in plain calls:
// acctId / subscriberId / msisdn / serviceNumber / numberServiceType).
// Every call runs on the user's own logged-in session, memory-only.
// UNTESTED without a real login: responses are parsed tolerantly and any
// WE error is shown verbatim in Arabic. Money/order actions always ask
// for confirmation first and are attempted exactly once.

struct PortalRow: Identifiable {
    let id = UUID()
    var title: String
    var subtitle: String = ""
    var value: String = ""
    var offeringId: String = ""
    var amount: Double?
}

enum PortalParser {
    static func rows(from v: [String: Any]) -> [PortalRow] {
        var out: [PortalRow] = []
        collect(v["body"] ?? v, into: &out, depth: 0)
        return Array(out.prefix(60))
    }
    private static func collect(_ node: Any, into out: inout [PortalRow], depth: Int) {
        guard depth < 5, out.count < 80 else { return }
        if let arr = node as? [Any] {
            for item in arr { collect(item, into: &out, depth: depth + 1) }
            return
        }
        guard let d = node as? [String: Any] else { return }
        let titleKeys = ["offerArName", "offerEnName", "offeringName", "offerName", "name",
                         "title", "branchName", "storeName", "cityName", "serviceName",
                         "invoiceNo", "billNo", "date", "usageDate", "day", "month",
                         "servNumber", "serviceNumber", "msisdn", "appointmentDate"]
        let title = titleKeys.lazy.compactMap { d[$0] as? String }.first { !$0.isEmpty }
        let amount = ["amount", "totalAmount", "dueAmount", "invoiceAmount", "price",
                      "usage", "usedAmount", "totalUsage", "points", "pointBalance",
                      "balance", "remainAmount", "currentAmount"]
            .lazy.compactMap { num(d[$0]) }.first
        if let title, title.count > 1 {
            var sub: [String] = []
            for k in ["status", "statusName", "expiryDate", "expireTime", "renewalDate",
                      "address", "areaName", "description", "offerDesc", "type", "numberServiceType"] {
                if let s = d[k] as? String, !s.isEmpty, s != title { sub.append(s) }
                else if let n = num(d[k]), k.contains("Date") || k.contains("Time"), n > 1_000_000_000 {
                    sub.append(dateText(Date(timeIntervalSince1970: n / 1000)))
                }
            }
            let oid = ["offeringId", "offerId", "mainOfferingId", "id", "branchId", "serviceId", "cityId"]
                .lazy.compactMap { d[$0].map { String(describing: $0) } }.first { $0 != "<null>" && !$0.isEmpty } ?? ""
            out.append(PortalRow(title: title, subtitle: sub.prefix(3).joined(separator: " • "),
                                 value: amount.map { fmt($0) } ?? "", offeringId: oid, amount: amount))
        }
        for (_, child) in d where child is [Any] || child is [String: Any] {
            collect(child, into: &out, depth: depth + 1)
        }
    }
    static func num(_ v: Any?) -> Double? {
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String { return Double(s) }
        return nil
    }
    static func fmt(_ v: Double) -> String {
        v >= 10000 ? String(format: "%.2f", v / 10000) : String(format: "%.2f", v)
    }
    static func firstNumber(_ v: [String: Any], keys: [String]) -> Double? {
        func walk(_ node: Any, _ depth: Int) -> Double? {
            guard depth < 5 else { return nil }
            if let d = node as? [String: Any] {
                for k in keys { if let n = num(d[k]) { return n } }
                for child in d.values { if let n = walk(child, depth + 1) { return n } }
            } else if let a = node as? [Any] {
                for child in a { if let n = walk(child, depth + 1) { return n } }
            }
            return nil
        }
        return walk(v["body"] ?? v, 0)
    }
}

// MARK: - Service screen (one native interface per official flow)
struct PortalServiceView: View {
    @EnvironmentObject var store: Store
    let kind: String
    @State private var rows: [PortalRow] = []
    @State private var loading = false
    @State private var message: String?
    @State private var headline: String?
    @State private var input1 = ""   // voucher / other number / city query
    @State private var input2 = ""   // amount / note
    @State private var confirm: ConfirmAction?
    private struct ConfirmAction: Identifiable {
        let id = UUID(); let title: String; let body: String
        let path: String; let payload: [String: Any]
    }

    private var title: String {
        switch kind {
        case "usage-history": return "سجل الاستهلاك"
        case "invoices": return "الفواتير والمستحقات"
        case "logs": return "سجل الشحن والدفع"
        case "bonus": return "WE Bonus — نقطي"
        case "lines": return "خطوطي المرتبطة"
        case "early-renew": return "التجديد المبكر"
        case "change-plan": return "تغيير الباقة"
        case "buy-addon": return "شراء باقة إضافية"
        case "voucher": return "شحن بكارت"
        case "pay-others": return "الدفع لحد تاني"
        case "promise": return "وعد بالدفع"
        case "stores": return "فروع WE"
        case "appointment": return "حجز موعد في فرع"
        case "ticket": return "بلاغ / طلب خدمة"
        case "news": return "جديد WE والعروض"
        default: return "خدمة WE"
        }
    }
    private var isActionKind: Bool {
        ["early-renew", "voucher", "pay-others", "promise", "ticket", "appointment"].contains(kind)
    }

    var body: some View {
        ZStack {
            AuroraBackground()
            ScrollView {
                VStack(spacing: 14) {
                    if store.demoMode {
                        Text("بيانات تجريبية — الخدمة الحقيقية بتشتغل بعد تسجيل الدخول")
                            .font(.caption.bold()).foregroundStyle(.orange)
                    }
                    if let headline {
                        Text(headline).font(.title2.bold())
                            .frame(maxWidth: .infinity, alignment: .leading).padding().glassCard()
                    }
                    form
                    if loading { ProgressView() }
                    if let message {
                        Text(message).font(.subheadline).multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity).padding().glassCard()
                    }
                    ForEach(rows) { row in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.title).bold()
                                if !row.subtitle.isEmpty {
                                    Text(row.subtitle).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if !row.value.isEmpty { Text(row.value).bold().foregroundStyle(.purple) }
                            if (kind == "change-plan" || kind == "buy-addon"), !row.offeringId.isEmpty {
                                Button("اختيار") { confirmPlan(row) }
                                    .buttonStyle(.borderedProminent).tint(.purple)
                            }
                        }.padding().glassCard()
                    }
                    NavigationLink {
                        OfficialPageView(title: "بوابة WE الرسمية", urlString: WECatalog.portal)
                    } label: {
                        Label("نفس الخدمة على بوابة WE الرسمية", systemImage: "safari.fill")
                            .frame(maxWidth: .infinity).padding()
                    }.buttonStyle(.bordered).tint(.purple)
                    Text("الخدمة دي بتتنفذ على سيرفرات WE الرسمية بحسابك، وواجهتها هنا بنفس خطوات MyWE. لو WE رفضت الطلب هنعرض رسالتها زي ما هي.")
                        .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.padding()
            }
            .refreshable { await load() }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.layoutDirection, .rightToLeft)
        .task { await load() }
        .alert(item: $confirm) { c in
            Alert(title: Text(c.title), message: Text(c.body),
                  primaryButton: .default(Text("تأكيد التنفيذ")) { Task { await execute(c) } },
                  secondaryButton: .cancel(Text("إلغاء")))
        }
    }

    @ViewBuilder private var form: some View {
        switch kind {
        case "voucher":
            VStack(spacing: 10) {
                TextField("رقم كارت الشحن", text: $input1)
                    .keyboardType(.numberPad).padding().glassCard(radius: 16)
                actionButton("اشحن الكارت على خطي") {
                    guard input1.filter(\.isNumber).count >= 10 else {
                        message = "اكتب رقم الكارت كامل الأول"; return
                    }
                    confirm = ConfirmAction(
                        title: "شحن كارت؟",
                        body: "هيتشحن الكارت على خط الإنترنت المنزلي المسجل. العملية بتتنفذ مرة واحدة على WE.",
                        path: "cbs/ar/topUpByVoucher",
                        payload: basePayload(extra: ["voucherNo": input1.filter(\.isNumber),
                                                      "cardNo": input1.filter(\.isNumber)]))
                }
            }
        case "pay-others":
            VStack(spacing: 10) {
                TextField("رقم خدمة الشخص التاني (أرضي بكود المحافظة أو موبايل WE)", text: $input1)
                    .keyboardType(.phonePad).padding().glassCard(radius: 16)
                actionButton("اتحقق واعرض عروضه") { Task { await checkOther() } }
            }
        case "early-renew":
            VStack(spacing: 10) {
                if let s = store.snapshot {
                    Text("باقتك: \(s.offerName) — متبقي \(String(format: "%.1f", s.remainGB)) جيجا، التجديد \(dateText(s.expires))")
                        .font(.subheadline)
                }
                actionButton("تجديد مبكر دلوقتي") {
                    confirm = ConfirmAction(
                        title: "تجديد مبكر؟",
                        body: "WE هتجدد باقتك من النهاردة وتخصم تكلفة التجديد من رصيدك. اتأكد إن رصيدك يكفي شامل الضريبة.",
                        path: "cbs/bc/earlyRenew", payload: basePayload())
                }
            }
        case "promise":
            actionButton("طلب وعد بالدفع") {
                confirm = ConfirmAction(
                    title: "وعد بالدفع؟",
                    body: "طلب إمهال سداد من WE حسب شروطها. التنفيذ والقبول عند WE.",
                    path: "cz/v1/custom/promiseToPay", payload: basePayload())
            }
        case "ticket":
            VStack(spacing: 10) {
                TextField("اكتب المشكلة باختصار", text: $input1, axis: .vertical)
                    .lineLimit(3...6).padding().glassCard(radius: 16)
                actionButton("إرسال البلاغ لـ WE") {
                    guard input1.count >= 5 else { message = "اكتب وصف المشكلة الأول"; return }
                    confirm = ConfirmAction(
                        title: "إرسال البلاغ؟", body: input1,
                        path: "cz/v1/reserveyourturn/CreateIssueTicket",
                        payload: basePayload(extra: ["description": input1, "issueDesc": input1]))
                }
                Link(destination: URL(string: "tel://19777")!) {
                    Label("أو كلّم الدعم الفني 19777", systemImage: "phone.fill")
                        .frame(maxWidth: .infinity).padding()
                }.buttonStyle(.bordered).tint(.purple)
            }
        case "appointment":
            Text("اختر فرع وموعد من القائمة، والتأكيد النهائي عند WE. لو القائمة فاضية جرّب بوابة WE الرسمية تحت.")
                .font(.subheadline).foregroundStyle(.secondary)
        case "stores":
            HStack(spacing: 10) {
                TextField("ابحث بمدينة أو منطقة", text: $input1).padding().glassCard(radius: 16)
                Button("بحث") { Task { await load() } }.buttonStyle(.borderedProminent).tint(.purple)
            }
        default:
            EmptyView()
        }
    }

    private func actionButton(_ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).bold().frame(maxWidth: .infinity).padding()
        }.buttonStyle(.borderedProminent).tint(.purple).disabled(loading)
    }

    private func basePayload(extra: [String: Any] = [:]) -> [String: Any] {
        var p = WEAPI.shared.portalBasePayload
        extra.forEach { p[$0] = $1 }
        return p
    }

    private func confirmPlan(_ row: PortalRow) {
        let isChange = kind == "change-plan"
        confirm = ConfirmAction(
            title: isChange ? "تغيير الباقة؟" : "شراء الباقة الإضافية؟",
            body: "\(row.title)\(row.value.isEmpty ? "" : " — \(row.value)")\nالتنفيذ على WE وهيتخصم من رصيدك حسب سعرها الرسمي شامل الضريبة.",
            path: isChange ? "cz/v1/business/orderCommitForChangeMainOffering"
                           : "cz/v1/business/orderCommitForSupplementaryOffer",
            payload: basePayload(extra: ["offeringId": row.offeringId, "offerId": row.offeringId]))
    }

    private func execute(_ c: ConfirmAction) async {
        if store.demoMode { message = "وضع تجريبي: ما اتنفذش حاجة على WE."; return }
        loading = true; message = nil
        defer { loading = false }
        do {
            let v = try await WEAPI.shared.portalPost(c.path, json: c.payload)
            message = WEAPI.shared.portalOK(v)
                ? "تمام، WE نفذت الطلب. حدّث الصفحة الرئيسية عشان تشوف النتيجة."
                : "WE رفضت الطلب: \(WEAPI.shared.portalMessage(v))"
            await store.refresh()
        } catch { message = error.localizedDescription }
    }

    private func checkOther() async {
        let number = input1.filter(\.isNumber)
        guard number.count >= 9 else { message = "اكتب رقم الخدمة كامل الأول"; return }
        if store.demoMode {
            rows = [PortalRow(title: "باقة إضافية 20 جيجا", subtitle: "تجريبي", value: "60.00", offeringId: "demo")]
            return
        }
        loading = true; defer { loading = false }
        do {
            let check = try await WEAPI.shared.portalPost(
                "cz/v1/custom/validateServiceNumberPay4Others",
                json: basePayload(extra: ["serviceNumber": number, "servNumber": number]))
            guard WEAPI.shared.portalOK(check) else {
                message = "WE: \(WEAPI.shared.portalMessage(check))"; return
            }
            let offers = try await WEAPI.shared.portalPost(
                "cz/v1/custom/getEligibleOffersPay4Others",
                json: basePayload(extra: ["serviceNumber": number, "servNumber": number]))
            rows = PortalParser.rows(from: offers)
            if rows.isEmpty { message = "الرقم سليم، بس WE ما رجّعتش عروض متاحة للدفع ليه." }
        } catch { message = error.localizedDescription }
    }

    private func load() async {
        if store.demoMode { loadDemo(); return }
        guard WEAPI.shared.hasSession else {
            message = "سجّل دخول الأول عشان الخدمة تشتغل على حسابك."; return
        }
        if isActionKind && kind != "appointment" { return }
        loading = true; defer { loading = false }
        let paths: [String]
        switch kind {
        case "usage-history": paths = ["v1/analysis/queryDailyUsage", "v1/analysis/queryUsageStatistics", "cz/v1/resource/getBillingUsage"]
        case "invoices": paths = ["/cbs/ar/queryCustomerInvoice", "cz/v1/pay/queryFvDueInfo", "cbs/bb/queryUnbilledAmount"]
        case "logs": paths = ["/cbs/ar/queryPaymentLog", "/cbs/ar/queryRechargeLogCz", "cbs/ar/queryTransferLog"]
        case "bonus": paths = ["/cz/v1/auth/getLoyaltyPoints"]
        case "lines": paths = ["/cz/v1/account/getAssociatedLines", "/v1/account/getAssociatedLines"]
        case "change-plan": paths = ["cz/v1/offering/queryChangePlanList"]
        case "buy-addon": paths = ["v1/offering/queryChangeSupplementaryOfferings", "cz/v1/offering/queryChangePlanList"]
        case "stores": paths = ["cz/v1/store/queryWeStores", "cz/v1/store/queryCities"]
        case "appointment": paths = ["cz/v1/reserveyourturn/getCustomerAppointments", "cz/v1/reserveyourturn/getCities", "cz/v1/reserveyourturn/getBranches"]
        case "news": paths = ["/cz/v1/newfromwe/getNewFromWeList", "/cz/v1/promotion/queryPromotions"]
        default: paths = []
        }
        var collected: [PortalRow] = []
        var lastError: String?
        for path in paths {
            do {
                let v = try await WEAPI.shared.portalPost(path, json: basePayload())
                if WEAPI.shared.portalOK(v) {
                    if kind == "bonus",
                       let pts = PortalParser.firstNumber(v, keys: ["points", "pointBalance", "loyaltyPoints", "totalPoints", "balance"]) {
                        headline = "نقط WE Bonus: \(Int(pts))"
                    }
                    collected += PortalParser.rows(from: v)
                    if !collected.isEmpty && kind != "invoices" && kind != "logs" { break }
                } else { lastError = WEAPI.shared.portalMessage(v) }
            } catch { lastError = error.localizedDescription }
        }
        rows = collected
        if rows.isEmpty && headline == nil {
            message = lastError.map { "WE: \($0)" }
                ?? "WE ما رجّعتش بيانات للخدمة دي على حسابك دلوقتي."
        } else { message = nil }
    }

    private func loadDemo() {
        switch kind {
        case "usage-history":
            rows = (0..<7).map { i in
                PortalRow(title: "يوم \(i + 1)", subtitle: "استهلاك يومي",
                          value: String(format: "%.1f جيجا", Double(18 - i * 2)))
            }
        case "invoices":
            rows = [PortalRow(title: "فاتورة الإنترنت المنزلي", subtitle: "مستحقة", value: "273.60"),
                    PortalRow(title: "فاتورة الخط الأرضي", subtitle: "مدفوعة", value: "45.00")]
        case "logs":
            rows = [PortalRow(title: "شحن رصيد", subtitle: "بطاقة بنكية", value: "300.00"),
                    PortalRow(title: "تجديد باقة", subtitle: "خصم تلقائي", value: "273.60")]
        case "bonus": headline = "نقط WE Bonus: 1250"
            rows = [PortalRow(title: "كل نقطة = جنيه عند الشركاء", subtitle: "استبدال من فروع WE والشركاء")]
        case "lines":
            rows = [PortalRow(title: "إنترنت منزلي", subtitle: store.snapshot?.landlineMasked ?? ""),
                    PortalRow(title: "خط أرضي", subtitle: "مرتبط بنفس الحساب")]
        case "change-plan":
            rows = WECatalog.planCatalog.map { PortalRow(title: $0.0, subtitle: "من غير الضريبة", value: $0.1, offeringId: "demo") }
        case "buy-addon":
            rows = WECatalog.addOns.map { PortalRow(title: $0.0, subtitle: $0.1, offeringId: "demo") }
        case "stores":
            rows = [PortalRow(title: "فرع WE — فلمنج، إسكندرية", subtitle: "تجريبي")]
        case "appointment":
            rows = [PortalRow(title: "مفيش مواعيد محجوزة", subtitle: "احجز من بوابة WE أو 111")]
        case "news":
            rows = WEAPI.fallbackOffers.prefix(5).map { PortalRow(title: $0.title, subtitle: $0.summary) }
        default: break
        }
    }
}
