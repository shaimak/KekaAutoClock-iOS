import Foundation

/// Minimal JWT payload decoding (base64url) for expiry, issuer, client id and email.
enum Jwt {
    static func payload(_ token: String) -> [String: Any]? {
        let parts = token.split(separator: ".")
        guard parts.count >= 2 else { return nil }
        var b64 = String(parts[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while b64.count % 4 != 0 { b64 += "=" }
        guard let data = Data(base64Encoded: b64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return json
    }

    /// Expiry in milliseconds since epoch, or nil.
    static func expiryMs(_ token: String) -> Double? {
        guard let p = payload(token), let exp = p["exp"] as? Double else { return nil }
        return exp * 1000
    }

    static func issuer(_ token: String) -> String? { payload(token)?["iss"] as? String }

    static func clientId(_ token: String) -> String? {
        guard let p = payload(token) else { return nil }
        if let c = p["client_id"] as? String { return c }
        if let a = p["aud"] as? String { return a }
        if let arr = p["aud"] as? [String], let first = arr.first { return first }
        return nil
    }

    static func email(_ token: String) -> String {
        guard let p = payload(token) else { return "" }
        return (p["email"] as? String) ?? (p["preferred_username"] as? String) ?? ""
    }
}
