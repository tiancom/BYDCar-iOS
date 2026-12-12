import UIKit
import WebKit

final class WebViewController: UIViewController, WKUIDelegate, WKNavigationDelegate {
    private var webView: WKWebView!
    private let bridgeTag = "__QINL_BRIDGE__"

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(named: "LaunchBG") ?? .systemBackground

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        config.defaultWebpagePreferences = prefs

        // Inject bridge shim before any page script runs.
        let shim = loadShim()
        let script = WKUserScript(source: shim, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        config.userContentController.addUserScript(script)

        webView = WKWebView(frame: .zero, configuration: config)
        webView.uiDelegate = self
        webView.navigationDelegate = self
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = .clear
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        BridgeDispatcher.shared.webView = webView
        BridgeDispatcher.shared.push = { [weak self] fn, payload in self?.push(fn, payload) }

        loadUI()
        NotificationCenter.default.addObserver(self, selector: #selector(themeChanged),
                                               name: .appThemeChanged, object: nil)
    }

    private func loadShim() -> String {
        if let url = Bundle.main.url(forResource: "bridge-shim", withExtension: "js",
                                     subdirectory: "Bridge"),
           let s = try? String(contentsOf: url, encoding: .utf8) { return s }
        // Fallback: look at bundle root
        if let url = Bundle.main.url(forResource: "bridge-shim", withExtension: "js"),
           let s = try? String(contentsOf: url, encoding: .utf8) { return s }
        return ""
    }

    private func loadUI() {
        guard let url = Bundle.main.url(forResource: "index", withExtension: "html",
                                        subdirectory: "UIAssets/ui") else {
            webView.loadHTMLString("<h3 style='font-family:system-ui'>界面资源缺失</h3>", baseURL: nil)
            return
        }
        webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }

    // MARK: - Synchronous bridge via prompt interception

    func webView(_ webView: WKWebView,
                 runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        if prompt == bridgeTag {
            let result = BridgeDispatcher.shared.handle(defaultText ?? "")
            completionHandler(result)
        } else {
            completionHandler("")
        }
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let ac = UIAlertController(title: "BYD 控车", message: message, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "好的", style: .default) { _ in completionHandler() })
        present(ac, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let ac = UIAlertController(title: "BYD 控车", message: message, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
        ac.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
        present(ac, animated: true)
    }

    // MARK: - Push to window.Q

    private func push(_ fn: String, _ payload: String) {
        let js = "window.Q && window.Q.\(fn) && window.Q.\(fn)(\(payload));"
        DispatchQueue.main.async { [weak self] in
            self?.webView.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    // MARK: - Navigation

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        applyTheme()
        // Feed an initial state so the UI doesn't look empty
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.push("onBleState", "{\"ok\":false,\"state\":\"unknown\"}")
        }
    }

    private func applyTheme() {
        let pref = ConfigStore.shared.get("theme", "system")
        let dark: Bool
        if pref == "system" {
            dark = UITraitCollection.current.userInterfaceStyle == .dark
        } else {
            dark = pref == "dark"
        }
        let js = "document.documentElement.setAttribute('data-theme','\(dark ? "dark" : "light")');"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    @objc private func themeChanged() { applyTheme() }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if ConfigStore.shared.get("theme", "system") == "system" { applyTheme() }
    }
}

extension Notification.Name {
    static let appThemeChanged = Notification.Name("appThemeChanged")
}
