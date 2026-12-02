import Foundation

/// Everything that talks to Keka. Mirrors the Android app:
///   liveClockedIn() -> are you clocked in right now?
///   run(wantIn:)    -> check status, then clock in/out if needed
///   refreshToken()  -> swap the refresh token for a fresh access token
struct KekaClient {
    let prefs = Prefs.shared

    enum Result {
        case clockedIn, clockedOut, alreadyIn, alreadyOut, notLoggedIn, statusFailed, failed
    }

    private enum Punch { case ok, auth, fail }

    func run(wantIn: Bool) async -> Result {
        guard prefs.signedIn, !prefs.baseUrl.isEmpty else { return .notLoggedIn }
        await ensureFreshToken()
        guard let inNow = await liveClockedIn() else { return .statusFailed } // fail safe
        if inNow && wantIn { return .alreadyIn }
        if !inNow && !wantIn { return .alreadyOut }

        var r = await postPunch(wantIn: wantIn)
        if r == .auth, await refreshToken() { r = await postPunch(wantIn: wantIn) }
        switch r {
        case .ok: return wantIn ? .clockedIn : .clockedOut
        case .auth: return .notLoggedIn
        case .fail: return .failed
        }
    }

    /// true = clocked in, false = clocked out, nil = couldn't tell.
    func liveClockedIn() async -> Bool? {
        await ensureFreshToken()
        guard let json = await get("\(prefs.baseUrl)/k/attendance/api/mytime/attendance/attendancedayrequests"),
              let data = json["data"] as? [String: Any] else { return nil }
        let keys = ["webclockinLastEntry", "remoteclockinLastEntry", "ondutyLastEntry",
                    "workfromhomeLastEntry", "forgotIdclockinLastEntry"]
        var latestTs = ""
        var latestStatus = -1
        for k in keys {
            if let e = data[k] as? [String: Any], let ts = e["timestamp"] as? String, ts > latestTs {
                latestTs = ts
                latestStatus = (e["punchStatus"] as? Int) ?? -1
            }
        }
        if latestStatus == -1 { return false }
        return latestStatus == 0
    }

    func ensureFreshToken() async {
        guard let exp = Jwt.expiryMs(prefs.accessToken) else { return }
        if exp <= Date().timeIntervalSince1970 * 1000 + 60000 {
            _ = await refreshToken()
        }
    }

    @discardableResult
    func refreshToken() async -> Bool {
        let refresh = prefs.refreshToken
        guard !refresh.isEmpty, let clientId = Jwt.clientId(prefs.accessToken) else { return false }
        let issuer = Jwt.issuer(prefs.accessToken) ?? "https://app.keka.com"
        guard let url = URL(string: "\(issuer)/connect/token") else { return false }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.httpBody = "grant_type=refresh_token&refresh_token=\(enc(refresh))&client_id=\(enc(clientId))".data(using: .utf8)
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(code),
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let access = json["access_token"] as? String, !access.isEmpty else { return false }
            let nextRefresh = (json["refresh_token"] as? String) ?? refresh
            prefs.saveSession(access: access, refresh: nextRefresh, base: prefs.baseUrl, email: Jwt.email(access))
            return true
        } catch {
            return false
        }
    }

    private func postPunch(wantIn: Bool) async -> Punch {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        let payload: [String: Any] = [
            "timestamp": f.string(from: Date()),
            "attendanceLogSource": 1,
            "locationAddress": NSNull(),
            "manualClockinType": 1,
            "note": wantIn ? prefs.comment : "",
            "originalPunchStatus": wantIn ? 0 : 1
        ]
        let urls = ["\(prefs.baseUrl)/k/attendance/api/mytime/attendance/webclockin",
                    "\(prefs.baseUrl)/k/dashboard/api/mytime/attendance/webclockin"]
        for (i, u) in urls.enumerated() {
            guard let url = URL(string: u) else { continue }
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("Bearer \(prefs.accessToken)", forHTTPHeaderField: "Authorization")
            req.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
            req.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
            req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
            req.setValue("\(prefs.baseUrl)/", forHTTPHeaderField: "Referer")
            req.httpBody = try? JSONSerialization.data(withJSONObject: payload)
            do {
                let (body, resp) = try await URLSession.shared.data(for: req)
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if code == 401 || code == 403 { return .auth }
                if code == 404 && i == 0 { continue }
                let text = String(data: body, encoding: .utf8) ?? ""
                if (200..<300).contains(code) && !text.contains("\"succeeded\":false") { return .ok }
                return .fail
            } catch {
                if i == urls.count - 1 { return .fail }
            }
        }
        return .fail
    }

    private func get(_ urlStr: String) async -> [String: Any]? {
        let now = Int(Date().timeIntervalSince1970 * 1000)
        let bust = urlStr.contains("?") ? "\(urlStr)&_=\(now)" : "\(urlStr)?_=\(now)"
        guard let url = URL(string: bust) else { return nil }
        var req = URLRequest(url: url)
        req.setValue("Bearer \(prefs.accessToken)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        req.setValue("\(prefs.baseUrl)/", forHTTPHeaderField: "Referer")
        req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(code) else { return nil }
            return try JSONSerialization.jsonObject(with: data) as? [String: Any]
        } catch {
            return nil
        }
    }

    private func enc(_ v: String) -> String {
        v.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? v
    }
}
