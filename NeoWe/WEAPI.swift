import Foundation

/// Personal client for the official WE (Telecom Egypt) e-channel portal endpoints
/// used by my.te.eg itself. Unofficial; WE may change these at any time.
/// Protocol verified Dec 2026 against open-source we-quota-monitor:
/// warm portal -> captcha.te.eg token (human solves if requireInteraction)
/// -> v1/auth/userAuthenticate -> queryBalance / getSubscribedOfferings / queryFreeUnit.
/// (Older guest-JWT + AES password flow was replaced by WE; password now goes
/// over TLS exactly as the portal sends it. No captcha bypass, ever.)
final class WEAPI {
    static let shared = WEAPI()
    private let apiBase = "https://api-my.te.eg/echannel/service/besapp/base/rest/busiservice"
    private let captchaURL = "https://captcha.te.eg/api/Captcha/GenerateCaptcha"
    private let portal = "https://my.te.eg/"
    private let session: URLSession
    private var pendingCaptchaToken: String?
    private var pendingLandline: String?
    private var pendingPassword: String?
    private var pendingRemember = false
    private var pendingAccountType = "internet" // internet | landline | mobile
    private var sessAccountType = "internet"
    // Session-only (memory): never written to disk/Keychain.
    private var sessLandline: String?
    private var sessCsrf: String?
    private var sessUtoken: String?
    private var sessSubscriberId: String?
    private var sessAccountId: String?
    private var sessOwnerName = ""
    // Real subscribed main-offering identifiers (memory only), needed by
    // order endpoints (early renew / change plan / add-on).
    private(set) var sessMainOfferId = ""
    private(set) var sessOfferingInstId = ""
    private(set) var sessParentOfferId = ""
    private(set) var sessPOfferingInstId = ""
    private(set) var sessServNumber = ""
    private let deviceId = UUID().uuidString
    private let initTimeMs = String(Int(Date().timeIntervalSince1970 * 1000))
    // Memory-only lockout guard: after WE reports max incorrect attempts,
    // refuse further network login attempts until the hour WE asked for.
    private var loginLockedUntil: Date?

    private init() {
        // Ephemeral: cookies/cache live in memory only, nothing on disk.
        let cfg = URLSessionConfiguration.ephemeral
        cfg.httpCookieAcceptPolicy = .always
        cfg.httpShouldSetCookies = true
        cfg.urlCache = nil
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.timeoutIntervalForRequest = 25
        session = URLSession(configuration: cfg)
    }

    // MARK: helpers
    static func normalizeLandline(_ raw: String) throws -> String {
        var digits = raw.unicodeScalars.filter { CharacterSet.decimalDigits.contains($0) }
            .map { String($0) }.joined()
        // Arabic-Indic digits -> latin
        let map: [Character: Character] = ["٠":"0","١":"1","٢":"2","٣":"3","٤":"4","٥":"5","٦":"6","٧":"7","٨":"8","٩":"9"]
        digits = String(raw.map { map[$0] ?? $0 }.filter { $0.isNumber })
        if digits.hasPrefix("0020") { digits = "0" + digits.dropFirst(4).drop(while: { $0 == "0" }) }
        else if digits.hasPrefix("20"), digits.count >= 11 { digits = "0" + digits.dropFirst(2) }
        guard digits.hasPrefix("0"), !digits.hasPrefix("00"), (9...10).contains(digits.count) else {
            throw WEError.message("رقم الأرضي لازم يبدأ بكود المحافظة (9 أو 10 أرقام، مثال 034567890)")
        }
        return digits
    }
    static func normalizeMobile(_ raw: String) throws -> String {
        let map: [Character: Character] = ["٠":"0","١":"1","٢":"2","٣":"3","٤":"4","٥":"5","٦":"6","٧":"7","٨":"8","٩":"9"]
        var digits = String(raw.map { map[$0] ?? $0 }.filter { $0.isNumber })
        if digits.hasPrefix("0020") { digits = "0" + digits.dropFirst(4) }
        else if digits.hasPrefix("20"), digits.count == 12 { digits = "0" + digits.dropFirst(2) }
        guard digits.count == 11, digits.hasPrefix("01") else {
            throw WEError.message("رقم الموبايل لازم يكون 11 رقم ويبدأ بـ 01")
        }
        return digits
    }
    static func mask(_ landline: String) -> String {
        guard landline.count > 6 else { return landline }
        return "\(landline.prefix(2))\(String(repeating: "*", count: landline.count - 6))\(landline.suffix(4))"
    }

    // Match upstream we-quota-monitor exactly: desktop Chrome UA (payload
    // says isMobile:"N"), en-US, Sec-Fetch cors headers. Captcha request
    // uses these WITHOUT channelid/isselfcare; API calls add them.
    private func corsHeaders() -> [String: String] {
        ["User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36",
         "Accept": "application/json, text/plain, */*",
         "Accept-Language": "en-US,en;q=0.9,ar;q=0.8",
         "Origin": "https://my.te.eg", "Referer": portal,
         "Content-Type": "application/json",
         "Sec-Fetch-Dest": "empty", "Sec-Fetch-Mode": "cors", "Sec-Fetch-Site": "same-site"]
    }
    private func headers(csrf: String? = nil, utoken: String? = nil) -> [String: String] {
        // Exact header set the public my.te.eg bundle interceptor adds to
        // every busiservice call (decoded 31 Dec 2026): csrftoken,
        // languageCode, isMobile, isCoporate, isSelfcare, channelId (702 =
        // ECARE_WEB), delegatorSubsId, systemType, deviceId, x-client-time,
        // x-init-time. Missing these made portal pages fail with WE 9999
        // while login/balance/offerings (upstream protocol) worked.
        var h = corsHeaders()
        h["channelid"] = "702"; h["channelId"] = "702"
        h["isselfcare"] = "true"; h["isSelfcare"] = "true"
        h["isMobile"] = "false"; h["isCoporate"] = "false"
        h["languageCode"] = "ar-EG"
        h["delegatorSubsId"] = ""; h["systemType"] = ""
        h["deviceId"] = deviceId
        h["x-client-time"] = String(Int(Date().timeIntervalSince1970 * 1000))
        h["x-init-time"] = initTimeMs
        if let csrf { h["csrftoken"] = csrf }
        if let utoken, !utoken.isEmpty { h["u-token"] = utoken }
        return h
    }

    private func post(_ urlString: String, headers: [String: String], json: [String: Any]) async throws -> [String: Any] {
        guard let url = URL(string: urlString) else { throw WEError.message("رابط غير صالح") }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        headers.forEach { req.setValue($1, forHTTPHeaderField: $0) }
        req.httpBody = try JSONSerialization.data(withJSONObject: json)
        let (data, resp) = try await session.data(for: req)
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw WEError.message("رد غير متوقع من WE (HTTP \((resp as? HTTPURLResponse)?.statusCode ?? 0))")
        }
        return obj
    }
    private func retOK(_ v: [String: Any]) -> Bool {
        String(describing: (v["header"] as? [String: Any])?["retCode"] ?? "") == "0"
    }
    private func headerMsg(_ v: [String: Any]) -> String {
        let h = v["header"] as? [String: Any] ?? [:]
        let b = v["body"] as? [String: Any] ?? [:]
        var parts: [String] = []
        for src in [h, b] {
            for k in ["retMsg", "resultMsg", "errorMsg", "description", "message"] {
                if let s = src[k] as? String, !s.trimmingCharacters(in: .whitespaces).isEmpty,
                   !parts.contains(s) { parts.append(s) }
            }
        }
        let code = String(describing: h["retCode"] ?? b["resultCode"] ?? b["retCode"] ?? "")
        if !parts.isEmpty {
            return code.isEmpty || code == "0" ? parts.joined(separator: " — ")
                : "\(parts.joined(separator: " — ")) (رمز WE \(code))"
        }
        return "رمز الخطأ \(code.isEmpty ? "?" : code)"
    }
    private func num(_ v: Any?) -> Double? {
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String { return Double(s) }
        return nil
    }

    // MARK: login
    /// Step 1. Throws WEError.captchaNeeded(imageData:) when WE wants a human code.
    func loginBegin(landline raw: String, password: String, remember: Bool = false,
                    authenticateIfNoCaptcha: Bool = true,
                    accountType: String = "internet") async throws -> AccountSnapshot {
        if let until = loginLockedUntil, until > Date() {
            let mins = max(Int(ceil(until.timeIntervalSinceNow / 60)), 1)
            throw WEError.message("WE قفلت محاولات الدخول مؤقتاً — جرّب بعد حوالي \(mins) دقيقة، ومتحاولش قبل كده")
        }
        let landline = accountType == "mobile"
            ? try Self.normalizeMobile(raw) : try Self.normalizeLandline(raw)
        guard !password.isEmpty else { throw WEError.message("اكتب كلمة السر بتاعة حساب my.te.eg") }
        // warm portal session cookies (upstream: UA header only)
        if let url = URL(string: portal) {
            var req = URLRequest(url: url)
            req.setValue(corsHeaders()["User-Agent"], forHTTPHeaderField: "User-Agent")
            _ = try? await session.data(for: req)
        }
        _ = try? await post("\(apiBase)/v1/common/querySysParams", headers: headers(), json: [:])

        let cap = try await post(captchaURL, headers: corsHeaders(),
                                 json: ["merchantName": "E-Care", "serviceName": "Login", "identifier": landline])
        let token = (cap["token"] as? String) ?? ""
        let status = (cap["status"] as? String ?? "").lowercased()
        if status == "blocked" || token.isEmpty {
            throw WEError.message("WE أوقفت محاولات الدخول مؤقتاً — استنى شوية وحاول تاني")
        }
        let needHuman = (cap["requireInteraction"] as? Bool) ?? false
        if needHuman {
            // Never authenticate without the human code: a codeless attempt
            // can burn one of WE's limited incorrect-attempt slots.
            guard let img = cap["captcha"] as? String else {
                throw WEError.message("WE طلبت رمز تحقق بس الصورة ما وصلتش — دوس تسجيل الدخول تاني")
            }
            let b64 = img.contains(",") ? String(img.split(separator: ",", maxSplits: 1)[1]) : img
            guard let data = Data(base64Encoded: b64) else {
                throw WEError.message("WE طلبت رمز تحقق بس الصورة ما وصلتش — دوس تسجيل الدخول تاني")
            }
            pendingCaptchaToken = token; pendingLandline = landline; pendingPassword = password; pendingRemember = remember; pendingAccountType = accountType
            throw WEError.captchaNeeded(imageData: data)
        }
        guard authenticateIfNoCaptcha else {
            throw WEError.message("رمز التحقق غلط — دوس تسجيل الدخول تاني بنفسك")
        }
        return try await authenticate(landline: landline, password: password, capToken: token, imgCode: nil, remember: remember, accountType: accountType)
    }

    func loginSubmitCaptcha(code: String) async throws -> AccountSnapshot {
        guard let token = pendingCaptchaToken, let landline = pendingLandline, let password = pendingPassword else {
            throw WEError.message("ابدأ تسجيل الدخول من الأول")
        }
        do {
            let snap = try await authenticate(landline: landline, password: password, capToken: token, imgCode: code, remember: pendingRemember, accountType: pendingAccountType)
            pendingCaptchaToken = nil; pendingLandline = nil; pendingPassword = nil; pendingRemember = false
            return snap
        } catch let e as WEError {
            if case .message(let m) = e, m.contains("رمز التحقق") {
                // Fresh captcha image only — never auto-authenticate again
                // (that would burn another incorrect-attempt slot unseen).
                return try await loginBegin(landline: landline, password: password,
                                            remember: pendingRemember, authenticateIfNoCaptcha: false,
                                            accountType: pendingAccountType)
            }
            throw e
        }
    }

    private func authenticate(landline: String, password: String, capToken: String, imgCode: String?, remember: Bool,
                              accountType: String = "internet") async throws -> AccountSnapshot {
        // Official account types: home internet + landline use the FBB
        // service id; mobile uses the WE mobile number itself.
        let acct = accountType == "mobile" ? landline : "FBB" + landline.dropFirst()
        var payload: [String: Any] = ["acctId": acct, "password": password, "appLocale": "en-US",
                                      "isSelfcare": "Y", "isMobile": accountType == "mobile" ? "Y" : "N",
                                      "imgCacheKey": capToken]
        if let imgCode { payload["imgCode"] = imgCode.trimmingCharacters(in: .whitespaces) }
        let v = try await post("\(apiBase)/v1/auth/userAuthenticate", headers: headers(), json: payload)
        guard retOK(v) else {
            let errNo = String(describing: (v["header"] as? [String: Any])?["errorNo"] ?? "")
            switch errNo {
            case "60301023110815001": throw WEError.message("رقم الأرضي أو كلمة السر غير صحيحة — وقّف ومتكررش المحاولة بنفس كلمة السر")
            case "60301023110815002":
                loginLockedUntil = Date().addingTimeInterval(3600)
                throw WEError.message("WE قفلت محاولات الدخول مؤقتاً عشان وصلت للحد الأقصى للمحاولات الغلط — جرّب بعد ساعة")
            case "60301024031920530": throw WEError.message("رقم الأرضي غير مسجل — تأكد من كود المحافظة")
            case "60301024031920531": throw WEError.message("حالة الخط غير نشطة على WE")
            case "60301025072100004": throw WEError.message("رمز التحقق غير صحيح أو منتهي — جرّب تاني")
            default:
                // WE also returns the lock with an unmapped errorNo; upstream
                // sniffs the message. Map it to Arabic + arm the lock guard.
                let msg = headerMsg(v).lowercased()
                if ["maximum number", "too many", "try again after", "الحد الأقصى"].contains(where: { msg.contains($0) }) {
                    loginLockedUntil = Date().addingTimeInterval(3600)
                    throw WEError.message("WE قفلت محاولات الدخول مؤقتاً عشان وصلت للحد الأقصى للمحاولات الغلط — جرّب بعد ساعة، ومتحاولش قبل كده")
                }
                if ["captcha", "verification code", "verify code", "image code", "imgcode", "check code"].contains(where: { msg.contains($0) }) {
                    throw WEError.message("رمز التحقق غير صحيح أو منتهي — جرّب تاني")
                }
                throw WEError.message("فشل الدخول من WE: \(headerMsg(v))")
            }
        }
        loginLockedUntil = nil
        let body = v["body"] as? [String: Any] ?? [:]
        // Upstream reads body.token as the csrf token (was missing here:
        // a successful login would have failed session setup).
        let csrf = (body["token"] as? String) ?? (body["csrfToken"] as? String) ?? (body["csrftoken"] as? String) ?? ""
        let subId = String(describing: (body["subscriber"] as? [String: Any])?["subscriberId"] ?? "")
        let acctId = String(describing: (body["account"] as? [String: Any])?["acctId"] ?? "")
        guard !csrf.isEmpty, !subId.isEmpty, subId != "<null>" else {
            throw WEError.message("سيرفر WE ما رجّعش بيانات الجلسة كاملة")
        }
        // Session tokens/ids/owner: memory only. Keychain holds ONLY the
        // landline+password, and only if the user enabled "remember me".
        sessLandline = landline; sessCsrf = csrf; sessAccountType = accountType
        sessUtoken = (body["utoken"] as? String) ?? (body["uToken"] as? String) ?? ""
        sessSubscriberId = subId; sessAccountId = acctId; sessOwnerName = ownerName(body)
        sessServNumber = String(describing: (body["subscriber"] as? [String: Any])?["servNumber"] ?? "")
        if remember {
            Keychain.set(landline, for: "landline")
            Keychain.set(password, for: "password")
        } else {
            Keychain.delete("landline"); Keychain.delete("password")
        }
        // Purge legacy keys from older builds that saved session data.
        for k in ["csrf", "utoken", "subscriberId", "accountId", "ownerName", "cookies"] { Keychain.delete(k) }
        if accountType == "internet" { return try await fetchSnapshot() }
        // Landline/mobile session established on WE; home-internet snapshot
        // endpoints may not apply, so show the account shell and let the
        // portal services (invoices/lines/bonus) read their own data.
        if let snap = try? await fetchSnapshot() { return snap }
        return AccountSnapshot(ownerName: sessOwnerName,
                               landlineMasked: Self.mask(landline),
                               offerName: accountType == "mobile" ? "خط WE موبايل" : "خط أرضي WE",
                               syncedAt: Date())
    }

    private func ownerName(_ body: [String: Any]) -> String {
        if let cust = body["customer"] as? [String: Any] {
            for k in ["custName", "customerName", "name"] {
                if let s = cust[k] as? String, !s.isEmpty { return s }
            }
        }
        for k in ["custName", "customerName", "acctName", "subscriberName"] {
            if let s = body[k] as? String, !s.isEmpty { return s }
        }
        return ""
    }


    var hasSession: Bool { sessCsrf != nil }

    // MARK: official portal services (public my.te.eg bundle endpoints)
    /// Session identifiers the portal itself sends in plain calls.
    /// Minimal session identifiers. The portal sends ONLY the fields each
    /// endpoint needs (decoded call sites); our old kitchen-sink payload
    /// (appLocale/isSelfcare/msisdn/serviceNumber/servNumber/...) made WE
    /// reject portal pages with generic 9999.
    var portalBasePayload: [String: Any] {
        var p: [String: Any] = [:]
        if let sessSubscriberId, !sessSubscriberId.isEmpty { p["subscriberId"] = sessSubscriberId }
        if let sessAccountId, !sessAccountId.isEmpty { p["acctId"] = sessAccountId }
        return p
    }
    var portalIds: [String: String] {
        ["subscriberId": sessSubscriberId ?? "", "acctId": sessAccountId ?? "",
         "msisdn": sessLandline.map { "FBB" + $0.dropFirst() } ?? "",
         "servNumber": sessServNumber.isEmpty ? (sessLandline ?? "") : sessServNumber,
         "serviceNumber": sessLandline ?? "", "mainOfferId": sessMainOfferId,
         "offeringInstId": sessOfferingInstId, "parentOfferId": sessParentOfferId,
         "pOfferingInstId": sessPOfferingInstId]
    }
    func portalPost(_ path: String, json: [String: Any]) async throws -> [String: Any] {
        guard let csrf = sessCsrf else { throw WEError.sessionExpired }
        let clean = path.hasPrefix("/") ? String(path.dropFirst()) : path
        return try await post("\(apiBase)/\(clean)",
                              headers: headers(csrf: csrf, utoken: sessUtoken), json: json)
    }
    func portalOK(_ v: [String: Any]) -> Bool {
        if retOK(v) { return true }
        let b = v["body"] as? [String: Any] ?? [:]
        return String(describing: b["resultCode"] ?? b["retCode"] ?? "") == "0"
    }
    func portalMessage(_ v: [String: Any]) -> String { headerMsg(v) }
    var hasRememberedLogin: Bool { Keychain.get("landline") != nil && Keychain.get("password") != nil }

    func logout() {
        Keychain.wipeAll()
        sessLandline = nil; sessCsrf = nil; sessUtoken = nil
        sessSubscriberId = nil; sessAccountId = nil; sessOwnerName = ""; sessMainOfferId = ""; sessOfferingInstId = ""; sessParentOfferId = ""; sessPOfferingInstId = ""; sessServNumber = ""
        pendingCaptchaToken = nil; pendingLandline = nil; pendingPassword = nil; pendingRemember = false
        session.configuration.httpCookieStorage?.removeCookies(since: .distantPast)
    }

    // MARK: data
    func fetchSnapshot() async throws -> AccountSnapshot {
        guard let landline = sessLandline, let csrf = sessCsrf,
              let subId = sessSubscriberId else { throw WEError.sessionExpired }
        let h = headers(csrf: csrf, utoken: sessUtoken)
        let fbb = "FBB" + landline.dropFirst()

        var balance: Double?
        if let acctId = sessAccountId, !acctId.isEmpty,
           let bv = try? await post("\(apiBase)/cbs/ar/queryBalance", headers: h, json: ["acctId": acctId]),
           retOK(bv),
           let list = (bv["body"] as? [String: Any])?["balanceInfo"] as? [[String: Any]],
           let amt = num(list.first?["totalAmount"]) {
            balance = (amt / 10000 * 100).rounded() / 100
        }

        let offers = try await post("\(apiBase)/cz/v1/auth/getSubscribedOfferings", headers: h,
                                    json: ["msisdn": fbb, "numberServiceType": "FBB", "groupId": ""])
        guard retOK(offers) else { throw WEError.sessionExpired }
        let meta = parseOfferings(offers)
        sessMainOfferId = meta.mainOfferId; sessOfferingInstId = meta.offeringInstId
        sessParentOfferId = meta.parentOfferId; sessPOfferingInstId = meta.pOfferingInstId
        guard !meta.mainOfferId.isEmpty else { throw WEError.message("تعذّر تحديد الباقة الأساسية للخط") }

        let units = try await post("\(apiBase)/cz/cbs/bb/queryFreeUnit", headers: h,
                                   json: ["subscriberId": subId, "mainOfferId": meta.mainOfferId])
        guard retOK(units) else { throw WEError.sessionExpired }
        return parseFreeUnits(units, meta: meta, balance: balance,
                              owner: sessOwnerName, landline: landline)
    }

    struct OfferMeta {
        var mainOfferId = ""; var nameAr = ""; var nameEn = ""
        var offeringInstId = ""; var parentOfferId = ""; var pOfferingInstId = ""
        var downMbps: Double?; var upMbps: Double?; var renewalEGP: Double?
        var renews: Date?; var remainingDays: Double?
    }

    private func parseOfferings(_ v: [String: Any]) -> OfferMeta {
        var meta = OfferMeta()
        guard let list = (v["body"] as? [String: Any])?["offeringList"] as? [[String: Any]], !list.isEmpty else { return meta }
        var main = list.first { ($0["main"] as? Bool) == true || String(describing: $0["main"] ?? "").lowercased() == "true" }
        var mainId = main.map { String(describing: $0["mainOfferingId"] ?? $0["offerId"] ?? "") } ?? ""
        if mainId.isEmpty || mainId == "<null>" {
            for o in list where o["mainOfferingId"] != nil { mainId = String(describing: o["mainOfferingId"]!); break }
        }
        if main == nil { main = list.first { String(describing: $0["offerId"] ?? "") == mainId } ?? list[0] }
        meta.mainOfferId = mainId
        meta.offeringInstId = String(describing: main?["offeringInstId"] ?? "")
        meta.parentOfferId = String(describing: main?["parentOfferId"] ?? "")
        meta.pOfferingInstId = String(describing: main?["pOfferingInstId"] ?? "")
        meta.nameAr = (main?["offerArName"] as? String ?? "").trimmingCharacters(in: .whitespaces)
        meta.nameEn = ((main?["offerEnName"] as? String) ?? (main?["offeringName"] as? String) ?? "").trimmingCharacters(in: .whitespaces)
        for p in (main?["property"] as? [[String: Any]] ?? []) {
            let pid = String(describing: p["id"] ?? "").uppercased()
            if let val = num(p["value"]), val > 0 {
                if pid == "C_O_DOWNLOAD_RATE_NORMAL" { meta.downMbps = (val / 1024 * 10).rounded() / 10 }
                if pid == "C_O_UPLOAD_RATE_NORMAL" { meta.upMbps = (val / 1024 * 10).rounded() / 10 }
            }
        }
        var renewal = 0.0
        for o in list {
            let isMainOrAddon = (o["main"] as? Bool ?? false) || (o["addOn"] as? Bool ?? false)
            let renewable = (o["renewable"] as? Bool) != false
            let oneTime = (o["property"] as? [[String: Any]] ?? []).contains {
                String(describing: $0["id"] ?? "") == "C_O_One_Time_Quota" &&
                String(describing: $0["value"] ?? "").uppercased() == "Y"
            }
            if isMainOrAddon, renewable, !oneTime, let price = num(o["price"]), price > 0 { renewal += price / 10000 }
        }
        meta.renewalEGP = renewal > 0 ? (renewal * 100).rounded() / 100 : nil
        let renewInfo = main?["offeringRenewInfo"] as? [String: Any]
        if let ms = num(main?["renewalDate"]) ?? num(renewInfo?["offerRenewDate"]) { meta.renews = date(ms: ms) }
        meta.remainingDays = num(main?["remainingDaysForRenewal"])
        return meta
    }

    private func date(ms: Double) -> Date? {
        guard ms > 0 else { return nil }
        let d = Date(timeIntervalSince1970: ms / 1000)
        return Calendar.current.component(.year, from: d) > 2090 ? nil : d
    }
    private func toGB(_ amount: Double, unit: String) -> Double? {
        switch unit.uppercased() {
        case "GB", "1109", "": return amount
        case "MB", "1108": return amount / 1024
        case "KB", "1107": return amount / 1048576
        case "BYTES", "BYTE", "1106": return amount / 1073741824
        case "TB", "1110": return amount * 1024
        default: return nil
        }
    }

    private func parseFreeUnits(_ v: [String: Any], meta: OfferMeta, balance: Double?,
                                owner: String, landline: String) -> AccountSnapshot {
        var bundles: [BundleQuota] = []
        for group in (v["body"] as? [[String: Any]] ?? []) {
            let gUnit = String(describing: group["measureUnit"] ?? group["measureUnitName"] ?? "")
            let gName = ((group["offeringName"] as? String) ?? (group["freeUnitTypeName"] as? String) ?? "").trimmingCharacters(in: .whitespaces)
            if let details = group["freeUnitBeanDetailList"] as? [[String: Any]], !details.isEmpty {
                for det in details {
                    guard let totRaw = num(det["initialAmount"]), let remRaw = num(det["currentAmount"]) else { continue }
                    let unit = String(describing: det["measureUnitName"] ?? det["measureUnit"] ?? det["unitName"] ?? gUnit)
                    guard let tot = toGB(totRaw, unit: unit), let rem = toGB(remRaw, unit: unit), tot > 0 else { continue }
                    let origin = String(describing: det["originType"] ?? "").lowercased()
                    let isMain = origin.contains("main quota") || origin.contains("main bundle") ||
                        String(describing: det["itemCode"] ?? "").lowercased().contains("_primary_")
                    let name = ((det["offeringName"] as? String) ?? (det["freeUnitTypeName"] as? String) ??
                                (isMain ? nil : det["originType"] as? String) ?? (gName.isEmpty ? nil : gName) ??
                                (isMain || bundles.isEmpty ? "الباقة الأساسية" : "باقة إضافية"))
                    bundles.append(BundleQuota(name: name, isMain: isMain, totalGB: tot,
                                               usedGB: max(tot - rem, 0), remainGB: rem,
                                               expires: num(det["expireTime"]).flatMap { date(ms: $0) }))
                }
            } else if let tot = num(group["total"]), let rem = num(group["remain"]) {
                bundles.append(BundleQuota(name: (group["offerName"] as? String) ?? "باقة WE",
                                           isMain: bundles.isEmpty, totalGB: tot,
                                           usedGB: max(tot - rem, 0), remainGB: rem,
                                           expires: num(group["expireTime"]).flatMap { date(ms: $0) }))
            }
        }
        if !bundles.contains(where: { $0.isMain }), !bundles.isEmpty { bundles[0].isMain = true }
        bundles.sort { ($0.isMain ? 0 : 1, -$0.totalGB) < ($1.isMain ? 0 : 1, -$1.totalGB) }
        let expires = bundles.first?.expires ?? meta.renews
        var daysLeft: Double?
        if let expires { daysLeft = max(expires.timeIntervalSinceNow / 86400, 0) }
        else { daysLeft = meta.remainingDays }
        return AccountSnapshot(ownerName: owner, landlineMasked: Self.mask(landline),
                               offerName: meta.nameAr.isEmpty ? meta.nameEn : meta.nameAr,
                               balanceEGP: balance, renewalEGP: meta.renewalEGP,
                               downMbps: meta.downMbps, upMbps: meta.upMbps,
                               bundles: bundles, expires: expires, daysLeft: daysLeft,
                               syncedAt: Date())
    }

    // MARK: offers & news (official public te.eg pages)
    func fetchOffers() async throws -> [OfferItem] {
        let pages: [(String, String)] = [
            ("https://www.te.eg/en/personal/promotions", "offer"),
            ("https://www.te.eg/en/personal/promotions/we-internet-promotions", "offer")
        ]
        var items: [OfferItem] = []
        var seen = Set<String>()
        for (page, kind) in pages {
            guard let url = URL(string: page),
                  let (data, _) = try? await session.data(from: url),
                  let html = String(data: data, encoding: .utf8) else { continue }
            for item in Self.parsePromoHTML(html, kind: kind) where !seen.contains(item.url) {
                seen.insert(item.url); items.append(item)
            }
        }
        return Array(items.prefix(30))
    }

    static func parsePromoHTML(_ html: String, kind: String) -> [OfferItem] {
        // Liferay promo cards: headings + short text + "Read More" links to /w/<slug>
        var out: [OfferItem] = []
        let pattern = #"<a[^>]+href="([^"]*/w/[^"]+)"[^>]*>(.*?)</a>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else { return out }
        let ns = html as NSString
        for m in regex.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            var href = ns.substring(with: m.range(at: 1))
            let inner = ns.substring(with: m.range(at: 2))
            let text = inner.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            if href.hasPrefix("/") { href = "https://www.te.eg" + href }
            href = href.replacingOccurrences(of: "&amp;", with: "&")
            guard text.count >= 8, !text.lowercased().contains("read more") else { continue }
            let parts = text.split(separator: " ", maxSplits: 6)
            let title = parts.prefix(6).joined(separator: " ")
            out.append(OfferItem(title: title, summary: text, url: href, kind: kind))
        }
        return out
    }

}
