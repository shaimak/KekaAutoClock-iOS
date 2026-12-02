import SwiftUI
import WebKit

/// Sign in on Keka's own page. When Keka hands the browser its tokens, we read them from
/// the page and store them along with the Keka address. No password is ever seen.
struct LoginView: UIViewRepresentable {
    var onDone: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onDone: onDone) }

    func makeUIView(context: Context) -> WKWebView {
        let web = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        web.navigationDelegate = context.coordinator
        let start = Prefs.shared.baseUrl.isEmpty ? "https://app.keka.com" : Prefs.shared.baseUrl
        if let url = URL(string: start) {
            web.load(URLRequest(url: url))
        }
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let onDone: () -> Void
        var captured = false

        init(onDone: @escaping () -> Void) { self.onDone = onDone }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            poll(webView)
        }

        private func poll(_ web: WKWebView) {
            if captured { return }
            let js = """
            (function(){
              try {
                var a = localStorage.getItem('access_token');
                var r = localStorage.getItem('refresh_token');
                if (!a) {
                  for (var i=0;i<localStorage.length;i++){
                    var v = localStorage.getItem(localStorage.key(i));
                    if (v && v.indexOf('access_token')>-1){ try{var o=JSON.parse(v); if(o && o.access_token){a=o.access_token; r=r||o.refresh_token||'';}}catch(e){} }
                  }
                }
                return JSON.stringify({a:a||'', r:r||'', o:location.origin});
              } catch(e){ return null; }
            })();
            """
            web.evaluateJavaScript(js) { [weak self, weak web] result, _ in
                guard let self = self else { return }
                guard let s = result as? String,
                      let data = s.data(using: .utf8),
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    self.retry(web)
                    return
                }
                let access = json["a"] as? String ?? ""
                let origin = json["o"] as? String ?? ""
                let host = URL(string: origin)?.host ?? ""
                let isIdentity = host == "app.keka.com" || host == "login.keka.com" || host.hasPrefix("identity")
                if access.isEmpty || isIdentity {
                    self.retry(web)
                    return
                }
                self.captured = true
                Prefs.shared.saveSession(
                    access: access,
                    refresh: json["r"] as? String ?? "",
                    base: origin,
                    email: Jwt.email(access)
                )
                DispatchQueue.main.async { self.onDone() }
            }
        }

        private func retry(_ web: WKWebView?) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                guard let self = self, let web = web else { return }
                self.poll(web)
            }
        }
    }
}
