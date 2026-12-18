import Combine
import Foundation
import Network
import UIKit
import WebKit

@MainActor
final class BrowserTab: ObservableObject, Identifiable {
    let id = UUID()

    @Published var title: String = "Trang mới"
    @Published var urlString: String = ""
    @Published var isHomePage: Bool = true
    @Published var isLoading: Bool = false
    @Published var estimatedProgress: Double = 0.0
    @Published var canGoBack: Bool = false
    @Published var canGoForward: Bool = false
    @Published var errorMessage: String?

    var webView: WKWebView!
    var onOpenNewTab: ((URL) -> Void)?

    private var delegateProxy: TabWebDelegate?
    private var observations: [NSKeyValueObservation] = []

    init(
        isPrivateMode: Bool,
        adBlockEnabled: Bool,
        desktopMode: Bool,
        proxySettings: ProxySettings,
        ruleList: WKContentRuleList?,
        onOpenNewTab: ((URL) -> Void)? = nil
    ) {
        self.onOpenNewTab = onOpenNewTab
        configureWebView(
            isPrivateMode: isPrivateMode,
            adBlockEnabled: adBlockEnabled,
            desktopMode: desktopMode,
            proxySettings: proxySettings,
            ruleList: ruleList
        )
    }

    func configureWebView(
        isPrivateMode: Bool,
        adBlockEnabled: Bool,
        desktopMode: Bool,
        proxySettings: ProxySettings,
        ruleList: WKContentRuleList?
    ) {
        observations.forEach { $0.invalidate() }
        observations.removeAll()

        let userContentController = WKUserContentController()
        if adBlockEnabled, let ruleList = ruleList {
            userContentController.add(ruleList)
        }

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = userContentController
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.defaultWebpagePreferences.preferredContentMode = desktopMode ? .desktop : .mobile

        let dataStore: WKWebsiteDataStore = isPrivateMode ? .nonPersistent() : .default()
        if #available(iOS 17.0, *) {
            if proxySettings.isEnabled,
               let portVal = proxySettings.portNumber,
               let nwPort = NWEndpoint.Port(rawValue: portVal),
               !proxySettings.trimmedHost.isEmpty {
                let endpoint = NWEndpoint.hostPort(
                    host: NWEndpoint.Host(proxySettings.trimmedHost),
                    port: nwPort
                )
                var proxyConfig: ProxyConfiguration
                switch proxySettings.protocolType {
                case .socks5:
                    proxyConfig = ProxyConfiguration(socksv5Proxy: endpoint)
                case .http:
                    proxyConfig = ProxyConfiguration(httpCONNECTProxy: endpoint)
                }
                let user = proxySettings.username.trimmingCharacters(in: .whitespacesAndNewlines)
                if !user.isEmpty {
                    proxyConfig.applyCredential(username: user, password: proxySettings.password)
                }
                dataStore.proxyConfigurations = [proxyConfig]
            } else {
                dataStore.proxyConfigurations = []
            }
        }
        configuration.websiteDataStore = dataStore

        let wv = WKWebView(frame: .zero, configuration: configuration)
        wv.allowsBackForwardNavigationGestures = true
        wv.isOpaque = false
        wv.backgroundColor = ShieldTheme.bgUIColor
        wv.scrollView.backgroundColor = ShieldTheme.bgUIColor
        wv.scrollView.contentInsetAdjustmentBehavior = .automatic
        if desktopMode {
            wv.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
        }

        let proxy = TabWebDelegate(tab: self)
        wv.navigationDelegate = proxy
        wv.uiDelegate = proxy

        let refreshControl = UIRefreshControl()
        refreshControl.tintColor = ShieldTheme.emeraldUIColor
        refreshControl.addTarget(proxy, action: #selector(TabWebDelegate.handleRefresh(_:)), for: .valueChanged)
        wv.scrollView.refreshControl = refreshControl
        proxy.refreshControl = refreshControl

        delegateProxy = proxy
        webView = wv

        observations = [
            wv.observe(\.isLoading, options: [.new]) { [weak self] view, _ in
                Task { @MainActor [weak self, weak view] in
                    guard let self = self, let view = view else { return }
                    self.isLoading = view.isLoading
                    if !view.isLoading {
                        self.delegateProxy?.refreshControl?.endRefreshing()
                    }
                }
            },
            wv.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
                Task { @MainActor [weak self, weak view] in
                    guard let self = self, let view = view else { return }
                    self.estimatedProgress = view.estimatedProgress
                }
            },
            wv.observe(\.canGoBack, options: [.new]) { [weak self] view, _ in
                Task { @MainActor [weak self, weak view] in
                    guard let self = self, let view = view else { return }
                    self.canGoBack = view.canGoBack
                }
            },
            wv.observe(\.canGoForward, options: [.new]) { [weak self] view, _ in
                Task { @MainActor [weak self, weak view] in
                    guard let self = self, let view = view else { return }
                    self.canGoForward = view.canGoForward
                }
            },
            wv.observe(\.title, options: [.new]) { [weak self] view, _ in
                Task { @MainActor [weak self, weak view] in
                    guard let self = self, let view = view else { return }
                    if let t = view.title, !t.isEmpty {
                        self.title = t
                    }
                }
            },
            wv.observe(\.url, options: [.new]) { [weak self] view, _ in
                Task { @MainActor [weak self, weak view] in
                    guard let self = self, let view = view else { return }
                    if let u = view.url?.absoluteString, !u.isEmpty, u != "about:blank" {
                        self.urlString = u
                        self.isHomePage = false
                    }
                }
            }
        ]
    }

    func applyRuleList(_ ruleList: WKContentRuleList?, enabled: Bool) {
        let ucc = webView.configuration.userContentController
        ucc.removeAllContentRuleLists()
        if enabled, let ruleList = ruleList {
            ucc.add(ruleList)
        }
    }

    func load(url: URL) {
        isHomePage = false
        errorMessage = nil
        urlString = url.absoluteString
        if title == "Trang mới" {
            title = URLInputResolver.displayHost(for: url.absoluteString)
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 25
        webView.load(req)
    }

    func goHome() {
        webView.stopLoading()
        errorMessage = nil
        isHomePage = true
        title = "Trang mới"
    }

    func goBack() {
        if webView.canGoBack {
            errorMessage = nil
            webView.goBack()
        } else if !isHomePage {
            goHome()
        }
    }

    func goForward() {
        if webView.canGoForward {
            errorMessage = nil
            isHomePage = false
            webView.goForward()
        }
    }

    func reload() {
        errorMessage = nil
        if webView.url != nil, webView.url?.absoluteString != "about:blank" {
            webView.reload()
        } else if let url = URL(string: urlString) {
            load(url: url)
        }
    }

    func stopLoading() {
        webView.stopLoading()
    }
}

private final class TabWebDelegate: NSObject, WKNavigationDelegate, WKUIDelegate {
    weak var tab: BrowserTab?
    weak var refreshControl: UIRefreshControl?

    init(tab: BrowserTab) {
        self.tab = tab
    }

    @objc func handleRefresh(_ sender: UIRefreshControl) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        Task { @MainActor in
            if let tab = self.tab, !tab.isHomePage {
                tab.reload()
            } else {
                sender.endRefreshing()
            }
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        Task { @MainActor in
            self.tab?.errorMessage = nil
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        Task { @MainActor in
            self.tab?.errorMessage = nil
            self.refreshControl?.endRefreshing()
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleError(error)
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        handleError(error)
    }

    private func handleError(_ error: Error) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return
        }
        let message: String
        switch nsError.code {
        case NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost:
            message = "Không có kết nối Internet. Kiểm tra Wi-Fi/4G hoặc cấu hình VPN/Proxy."
        case NSURLErrorTimedOut, NSURLErrorCannotConnectToHost, NSURLErrorCannotFindHost, NSURLErrorSecureConnectionFailed:
            message = "Trang web không phản hồi hoặc có thể đang bị nhà mạng chặn. Hãy bật 1.1.1.1 WARP hoặc Proxy trong app rồi thử lại."
        default:
            message = "Không thể tải trang.\n(\(error.localizedDescription))"
        }
        Task { @MainActor in
            self.refreshControl?.endRefreshing()
            self.tab?.errorMessage = message
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        let scheme = (url.scheme ?? "").lowercased()
        let allowedWebSchemes: Set<String> = ["http", "https", "about", "blob", "data"]
        if !scheme.isEmpty && !allowedWebSchemes.contains(scheme) {
            if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let url = navigationAction.request.url {
            Task { @MainActor in
                if let openNew = self.tab?.onOpenNewTab {
                    openNew(url)
                } else {
                    webView.load(navigationAction.request)
                }
            }
        }
        return nil
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        guard let presenter = topViewController() else {
            completionHandler()
            return
        }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        presenter.present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        guard let presenter = topViewController() else {
            completionHandler(false)
            return
        }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "Đồng ý", style: .default) { _ in completionHandler(true) })
        presenter.present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        guard let presenter = topViewController() else {
            completionHandler(nil)
            return
        }
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text)
        })
        presenter.present(alert, animated: true)
    }

    private func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let keyWindow = scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow })
        var top = keyWindow?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
