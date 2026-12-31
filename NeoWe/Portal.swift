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
        case "auto-recharge": return "الشحن التلقائي"
        case "cards": return "الكروت المحفوظة والدفع التلقائي"
        case "transfer": return "تحويل رصيد"
        case "salefny": return "سلفني إنترنت"
        case "family": return "المشاركة العائلية"
        case "ott": return "خدمات OTT"
        case "esim": return "eSIM"
        case "consumption-limit": return "حد الاستهلاك"
        case "suspend-resume": return "إيقاف / إعادة تشغيل الخدمة"
        case "messages": return "رسائل وإشعارات WE"
        case "orders": return "طلباتي"
        case "cdr": return "تفاصيل المكالمات والاستخدام"
        default: return "خدمة WE"
        }
    }
    private var isActionKind: Bool {
        ["early-renew", "voucher", "pay-others", "promise", "ticket"].contains(kind)
    }

    var body: some View {
        ZStack {
            AuroraBackground()
            ScrollView {
                GlassEffectContainer(spacing: 14) { VStack(spacing: 14) {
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
                            if ["change-plan", "buy-addon", "pay-others", "ott"].contains(kind), !row.offeringId.isEmpty {
                                Button("اختيار") { confirmPlan(row) }
                                    .buttonStyle(.glassProminent).tint(.purple)
                            }
                        } }.padding().glassCard()
                    }
                    NavigationLink {
                        OfficialPageView(title: "بوابة WE الرسمية", urlString: WECatalog.portal)
                    } label: {
                        Label("نفس الخدمة على بوابة WE الرسمية", systemImage: "safari.fill")
                            .frame(maxWidth: .infinity).padding()
                    }.buttonStyle(.glass).tint(.purple)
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
                }.buttonStyle(.glass).tint(.purple)
            }
        case "stores":
            HStack(spacing: 10) {
                TextField("ابحث بمدينة أو منطقة", text: $input1).padding().glassCard(radius: 16)
                Button("بحث") { Task { await load() } }.buttonStyle(.glassProminent).tint(.purple)
            }
        case "auto-recharge":
            VStack(spacing: 10) {
                Text("حالة الشحن التلقائي من WE تحت. التفعيل/التعديل بيخصم من وسيلة الدفع المسجلة عند WE.")
                    .font(.subheadline).foregroundStyle(.secondary)
                TextField("مبلغ الشحن التلقائي (جنيه)", text: $input2)
                    .keyboardType(.decimalPad).padding().glassCard(radius: 16)
                actionButton("تفعيل الشحن التلقائي") {
                    guard let amt = Double(input2), amt > 0 else { message = "اكتب مبلغ صحيح الأول"; return }
                    confirm = ConfirmAction(title: "تفعيل الشحن التلقائي؟",
                        body: "WE هتشحن \(amt) جنيه تلقائياً من وسيلة دفعك المسجلة حسب شروطها.",
                        path: "cz/v1/business/activateAutoRecharge",
                        payload: basePayload(extra: ["amount": amt, "rechargeAmount": amt]))
                }
                actionButton("تعديل الشحن التلقائي") {
                    guard let amt = Double(input2), amt > 0 else { message = "اكتب مبلغ صحيح الأول"; return }
                    confirm = ConfirmAction(title: "تعديل الشحن التلقائي؟",
                        body: "المبلغ الجديد \(amt) جنيه، والتنفيذ عند WE.",
                        path: "cz/v1/business/modifyAutoRecharge",
                        payload: basePayload(extra: ["amount": amt, "rechargeAmount": amt]))
                }
            }
        case "cards":
            VStack(spacing: 10) {
                Text("كروتك المحفوظة وحالة الدفع التلقائي من WE تحت — NeoWe مش بيشوف رقم الكارت. الدفع بكارت محفوظ أو Apple Pay بيتم تأكيده عند WE.")
                    .font(.subheadline).foregroundStyle(.secondary)
                TextField("مبلغ الدفع (جنيه)", text: $input2)
                    .keyboardType(.decimalPad).padding().glassCard(radius: 16)
                actionButton("ادفع بالكارت المحفوظ") {
                    guard let amt = Double(input2), amt > 0 else { message = "اكتب مبلغ صحيح الأول"; return }
                    confirm = ConfirmAction(title: "دفع بالكارت المحفوظ؟",
                        body: "هيتخصم \(amt) جنيه من كارتك المحفوظ عند WE. العملية مرة واحدة.",
                        path: "cz/v1/pay/paymentWithSavedCard",
                        payload: basePayload(extra: ["amount": amt, "payAmount": amt]))
                }
                NavigationLink { OfficialPageView(title: "الدفع — WE الرسمي", urlString: WECatalog.portal) } label: {
                    Label("Apple Pay / كارت جديد على بوابة WE الرسمية", systemImage: "applelogo")
                        .frame(maxWidth: .infinity).padding()
                }.buttonStyle(.glass).tint(.purple)
            }
        case "transfer":
            VStack(spacing: 10) {
                TextField("رقم الخط اللي هتحوله", text: $input1)
                    .keyboardType(.phonePad).padding().glassCard(radius: 16)
                TextField("المبلغ (جنيه)", text: $input2)
                    .keyboardType(.decimalPad).padding().glassCard(radius: 16)
                actionButton("حوّل الرصيد") {
                    let number = input1.filter(\.isNumber)
                    guard number.count >= 9, let amt = Double(input2), amt > 0 else {
                        message = "اكتب الرقم والمبلغ صح الأول"; return }
                    confirm = ConfirmAction(title: "تحويل رصيد؟",
                        body: "هيتحول \(amt) جنيه لرقم \(number) من رصيدك، وWE ممكن تخصم رسوم تحويل. العملية مرة واحدة ومش بتتلغي.",
                        path: "cbs/ar/transferBalance",
                        payload: basePayload(extra: ["toMsisdn": number, "targetNumber": number,
                                                     "serviceNumber": number, "amount": amt, "transferAmount": amt]))
                }
            }
        case "salefny":
            VStack(spacing: 10) {
                Text("سلفني: 5 جيجا ليومين بالسرعة الأصلية لو خطك واقف لعدم السداد، والمبلغ بيتخصم لما تشحن — السعر والشروط النهائية عند WE.")
                    .font(.subheadline).foregroundStyle(.secondary)
                actionButton("اشترك في سلفني") {
                    confirm = ConfirmAction(title: "سلفني إنترنت؟",
                        body: "WE هتفعّل سلفني على خطك وتخصم تكلفته من أول شحنة جاية حسب شروطها.",
                        path: "cz/v1/order/subscribeToSalfnyOffer", payload: basePayload())
                }
            }
        case "consumption-limit":
            VStack(spacing: 10) {
                TextField("حد الاستهلاك (جيجا)", text: $input2)
                    .keyboardType(.decimalPad).padding().glassCard(radius: 16)
                actionButton("غيّر حد الاستهلاك") {
                    guard let gb = Double(input2), gb > 0 else { message = "اكتب حد صحيح الأول"; return }
                    confirm = ConfirmAction(title: "تغيير حد الاستهلاك؟",
                        body: "حد الاستهلاك الجديد \(gb) جيجا، والتنفيذ عند WE.",
                        path: "cz/v1/consumptionlimit/changeConsumptionLimit",
                        payload: basePayload(extra: ["limit": gb, "consumptionLimit": gb, "quota": gb]))
                }
            }
        case "suspend-resume":
            VStack(spacing: 10) {
                Text("إيقاف الخدمة مؤقتاً أو إعادة تشغيلها بيتنفذ عند WE وممكن يأثر على الفاتورة/التجديد.")
                    .font(.subheadline).foregroundStyle(.secondary)
                actionButton("إيقاف الخدمة مؤقتاً") {
                    confirm = ConfirmAction(title: "إيقاف الخدمة؟",
                        body: "WE هتوقف خدمتك مؤقتاً حسب شروطها. متأكد؟",
                        path: "cz/v1/subs/suspendResumeService",
                        payload: basePayload(extra: ["action": "suspend", "operationType": "SUSPEND"]))
                }
                actionButton("إعادة تشغيل الخدمة") {
                    confirm = ConfirmAction(title: "إعادة تشغيل الخدمة؟",
                        body: "WE هتعيد تشغيل خدمتك حسب شروطها.",
                        path: "cz/v1/subs/suspendResumeService",
                        payload: basePayload(extra: ["action": "resume", "operationType": "RESUME"]))
                }
            }
        case "appointment":
            VStack(spacing: 10) {
                Text("مواعيدك وفروع WE من حسابك تحت. لحجز موعد اكتب رقم الفرع (من القائمة) والتاريخ، والتأكيد النهائي عند WE.")
                    .font(.subheadline).foregroundStyle(.secondary)
                TextField("رقم/كود الفرع", text: $input1).padding().glassCard(radius: 16)
                TextField("التاريخ والوقت (مثال 2027-01-05 12:00)", text: $input2).padding().glassCard(radius: 16)
                actionButton("احجز الموعد") {
                    guard !input1.isEmpty, !input2.isEmpty else { message = "اكتب الفرع والتاريخ الأول"; return }
                    confirm = ConfirmAction(title: "حجز موعد؟",
                        body: "فرع \(input1) — \(input2). التأكيد عند WE.",
                        path: "cz/v1/reserveyourturn/takeAppointment",
                        payload: basePayload(extra: ["branchId": input1, "appointmentDate": input2, "date": input2]))
                }
            }
        case "family", "ott", "esim", "messages", "orders", "cdr":
            Text("البيانات اللي تحت جاية من حسابك على WE مباشرة. لو فاضية، WE ما رجّعتش حاجة للخدمة دي على خطك.")
                .font(.subheadline).foregroundStyle(.secondary)
        default:
            EmptyView()
        }
    }

    private func actionButton(_ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).bold().frame(maxWidth: .infinity).padding()
        }.buttonStyle(.glassProminent).tint(.purple).disabled(loading)
    }

    private func basePayload(extra: [String: Any] = [:]) -> [String: Any] {
        var p = WEAPI.shared.portalBasePayload
        extra.forEach { p[$0] = $1 }
        return p
    }

    private func confirmPlan(_ row: PortalRow) {
        let path: String; let title: String
        var extra: [String: Any] = ["offeringId": row.offeringId, "offerId": row.offeringId]
        switch kind {
        case "change-plan": path = "cz/v1/business/orderCommitForChangeMainOffering"; title = "تغيير الباقة؟"
        case "pay-others":
            path = "cz/v1/custom/subscribeOfferForOthers"; title = "الدفع لحد تاني؟"
            let number = input1.filter(\.isNumber)
            extra["serviceNumber"] = number; extra["servNumber"] = number
        case "ott": path = "cz/v1/resource/changeOtt"; title = "تفعيل خدمة OTT؟"
        default: path = "cz/v1/business/orderCommitForSupplementaryOffer"; title = "شراء الباقة الإضافية؟"
        }
        confirm = ConfirmAction(
            title: title,
            body: "\(row.title)\(row.value.isEmpty ? "" : " — \(row.value)")
التنفيذ على WE وهيتخصم من رصيدك/وسيلة دفعك حسب سعرها الرسمي شامل الضريبة.",
            path: path, payload: basePayload(extra: extra))
    }

    private func execute(_ c: ConfirmAction) async {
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
        case "auto-recharge": paths = ["cz/v1/business/queryAutoRechargeInfo"]
        case "cards": paths = ["/cz/v1/pay/getCustomerTokens", "/cz/v1/pay/hasBoundCard", "/cz/v1/pay/queryDefaultCardForAutoPaymentEcare"]
        case "family": paths = ["cz/cbs/bb/queryFamilyUsage", "cz/cbs/bb/queryFamilyShared"]
        case "ott": paths = ["cz/v1/resource/getOttList"]
        case "esim": paths = ["cz/v1/esim/queryESimDetail"]
        case "messages": paths = ["/v1/message/queryMessages", "/v1/notice/queryNoticeList"]
        case "orders": paths = ["/v1/order/getCustOrders"]
        case "cdr": paths = ["cbs/bb/queryCdr"]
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

}
