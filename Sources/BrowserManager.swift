import Combine
import Foundation
import UIKit
import WebKit

@MainActor
final class BrowserManager: ObservableObject {
    @Published var tabs: [BrowserTab] = []
    @Published var activeTabID: UUID = UUID()
    @Published var bookmarks: [BookmarkItem] = BookmarkItem.defaults
    @Published var isPrivateMode: Bool = true
    @Published var adBlockEnabled: Bool = true
    @Published var desktopMode: Bool = false
    @Published var searchEngine: SearchEngine = .duckDuckGo
    @Published var proxySettings: ProxySettings = ProxySettings()
    @Published var isSystemVPNActive: Bool = false
    @Published var statusToast: String?
    @Published var webViewReloadToken: UUID = UUID()

    private var compiledRuleList: WKContentRuleList?

    private let bookmarksKey = "shield_bookmarks_v1"
    private let proxyKey = "shield_proxy_v1"
    private let privateKey = "shield_private_v1"
    private let adBlockKey = "shield_adblock_v1"
    private let desktopKey = "shield_desktop_v1"
    private let engineKey = "shield_engine_v1"

    var activeTab: BrowserTab {
        if let found = tabs.first(where: { $0.id == activeTabID }) {
            return found
        }
        if let first = tabs.first {
            return first
        }
        let created = createTab()
        tabs = [created]
        activeTabID = created.id
        return created
    }

    var isProtectedConnection: Bool {
        isSystemVPNActive || proxySettings.isActivelyConfigured
    }

    init() {
        loadSavedPreferences()
        refreshVPNStatus()

        let initial = createTab()
        tabs = [initial]
        activeTabID = initial.id

        AdBlocker.shared.prepare { [weak self] list in
            guard let self = self else { return }
            self.compiledRuleList = list
            for tab in self.tabs {
                tab.applyRuleList(list, enabled: self.adBlockEnabled)
            }
        }
    }

    func refreshVPNStatus() {
        let active = VPNStatusDetector.isVPNActive()
        if isSystemVPNActive != active {
            isSystemVPNActive = active
        }
    }

    private func createTab() -> BrowserTab {
        BrowserTab(
            isPrivateMode: isPrivateMode,
            adBlockEnabled: adBlockEnabled,
            desktopMode: desktopMode,
            proxySettings: proxySettings,
            ruleList: compiledRuleList
        ) { [weak self] url in
            self?.openInNewTab(url: url)
        }
    }

    func addNewTab(andActivate: Bool = true) {
        let tab = createTab()
        tabs.append(tab)
        if andActivate {
            activeTabID = tab.id
        }
    }

    func openInNewTab(url: URL) {
        let tab = createTab()
        tabs.append(tab)
        activeTabID = tab.id
        tab.load(url: url)
    }

    func selectTab(_ tab: BrowserTab) {
        activeTabID = tab.id
    }

    func closeTab(_ tab: BrowserTab) {
        tabs.removeAll { $0.id == tab.id }
        if tabs.isEmpty {
            let fresh = createTab()
            tabs = [fresh]
            activeTabID = fresh.id
        } else if activeTabID == tab.id {
            activeTabID = tabs.last!.id
        }
    }

    func closeAllTabs() {
        let fresh = createTab()
        tabs = [fresh]
        activeTabID = fresh.id
    }

    func openInput(_ input: String) {
        guard let url = URLInputResolver.resolve(input, searchEngine: searchEngine) else { return }
        activeTab.load(url: url)
    }

    func applySettingsAndRebuildTabs(toast: String? = nil) {
        savePreferences()
        for tab in tabs {
            let previousURL = tab.isHomePage ? nil : URL(string: tab.urlString)
            tab.configureWebView(
                isPrivateMode: isPrivateMode,
                adBlockEnabled: adBlockEnabled,
                desktopMode: desktopMode,
                proxySettings: proxySettings,
                ruleList: compiledRuleList
            )
            if let url = previousURL {
                tab.load(url: url)
            }
        }
        webViewReloadToken = UUID()
        if let toast = toast {
            showToast(toast)
        }
    }

    func nukeAllData() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: Date(timeIntervalSince1970: 0)) {}
        closeAllTabs()
        webViewReloadToken = UUID()
        showToast("Đã xóa toàn bộ tab, cookie và cache!")
    }

    var isCurrentPageBookmarked: Bool {
        guard !activeTab.isHomePage, !activeTab.urlString.isEmpty else { return false }
        return bookmarks.contains { $0.urlString.lowercased() == activeTab.urlString.lowercased() }
    }

    func toggleBookmarkForCurrentPage() {
        guard !activeTab.isHomePage, !activeTab.urlString.isEmpty else {
            showToast("Hãy mở một trang web trước khi lưu dấu trang.")
            return
        }
        if let idx = bookmarks.firstIndex(where: { $0.urlString.lowercased() == activeTab.urlString.lowercased() }) {
            bookmarks.remove(at: idx)
            saveBookmarks()
            showToast("Đã bỏ lưu dấu trang.")
        } else {
            let name = activeTab.title.isEmpty ? URLInputResolver.displayHost(for: activeTab.urlString) : activeTab.title
            bookmarks.insert(
                BookmarkItem(title: String(name.prefix(24)), urlString: activeTab.urlString, iconName: "star.fill"),
                at: 0
            )
            saveBookmarks()
            showToast("Đã lưu vào Trang chủ nhanh.")
        }
    }

    func addBookmark(title: String, urlString: String) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URLInputResolver.resolve(urlString, searchEngine: searchEngine) else { return }
        let finalTitle = cleanTitle.isEmpty ? URLInputResolver.displayHost(for: url.absoluteString) : cleanTitle
        bookmarks.insert(
            BookmarkItem(title: String(finalTitle.prefix(24)), urlString: url.absoluteString, iconName: "globe"),
            at: 0
        )
        saveBookmarks()
    }

    func removeBookmark(_ item: BookmarkItem) {
        bookmarks.removeAll { $0.id == item.id }
        saveBookmarks()
    }

    func openWarpApp() {
        if let warpURL = URL(string: "com.cloudflare.warp://"), UIApplication.shared.canOpenURL(warpURL) {
            UIApplication.shared.open(warpURL, options: [:], completionHandler: nil)
        } else if let appStoreURL = URL(string: "https://apps.apple.com/app/id1423538627") {
            UIApplication.shared.open(appStoreURL, options: [:], completionHandler: nil)
        }
    }

    func runWarpShortcut() {
        if let shortcutURL = URL(string: "shortcuts://run-shortcut?name=WARP"), UIApplication.shared.canOpenURL(shortcutURL) {
            UIApplication.shared.open(shortcutURL, options: [:], completionHandler: nil)
        } else {
            openWarpApp()
        }
    }

    func openIPhoneSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }

    func showToast(_ message: String) {
        statusToast = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in
            if self?.statusToast == message {
                self?.statusToast = nil
            }
        }
    }

    private func loadSavedPreferences() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: bookmarksKey),
           let decoded = try? JSONDecoder().decode([BookmarkItem].self, from: data),
           !decoded.isEmpty {
            bookmarks = decoded
        }
        if let data = defaults.data(forKey: proxyKey),
           let decoded = try? JSONDecoder().decode(ProxySettings.self, from: data) {
            proxySettings = decoded
        }
        if defaults.object(forKey: privateKey) != nil {
            isPrivateMode = defaults.bool(forKey: privateKey)
        }
        if defaults.object(forKey: adBlockKey) != nil {
            adBlockEnabled = defaults.bool(forKey: adBlockKey)
        }
        if defaults.object(forKey: desktopKey) != nil {
            desktopMode = defaults.bool(forKey: desktopKey)
        }
        if let raw = defaults.string(forKey: engineKey), let engine = SearchEngine(rawValue: raw) {
            searchEngine = engine
        }
    }

    private func savePreferences() {
        let defaults = UserDefaults.standard
        defaults.set(isPrivateMode, forKey: privateKey)
        defaults.set(adBlockEnabled, forKey: adBlockKey)
        defaults.set(desktopMode, forKey: desktopKey)
        defaults.set(searchEngine.rawValue, forKey: engineKey)
        if let data = try? JSONEncoder().encode(proxySettings) {
            defaults.set(data, forKey: proxyKey)
        }
    }

    private func saveBookmarks() {
        if let data = try? JSONEncoder().encode(bookmarks) {
            UserDefaults.standard.set(data, forKey: bookmarksKey)
        }
    }
}
