import CFNetwork
import Foundation
import SwiftUI
import UIKit

enum ShieldTheme {
    static let bgDark = Color(red: 9.0 / 255.0, green: 13.0 / 255.0, blue: 26.0 / 255.0)
    static let cardDark = Color(red: 18.0 / 255.0, green: 24.0 / 255.0, blue: 42.0 / 255.0)
    static let surfaceDark = Color(red: 26.0 / 255.0, green: 34.0 / 255.0, blue: 56.0 / 255.0)
    static let emerald = Color(red: 16.0 / 255.0, green: 185.0 / 255.0, blue: 129.0 / 255.0)
    static let cyan = Color(red: 6.0 / 255.0, green: 182.0 / 255.0, blue: 212.0 / 255.0)
    static let amber = Color(red: 245.0 / 255.0, green: 158.0 / 255.0, blue: 11.0 / 255.0)
    static let danger = Color(red: 239.0 / 255.0, green: 68.0 / 255.0, blue: 68.0 / 255.0)
    static let bgUIColor = UIColor(red: 9.0 / 255.0, green: 13.0 / 255.0, blue: 26.0 / 255.0, alpha: 1.0)
    static let emeraldUIColor = UIColor(red: 16.0 / 255.0, green: 185.0 / 255.0, blue: 129.0 / 255.0, alpha: 1.0)
}

struct BookmarkItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var urlString: String
    var iconName: String

    static let defaults: [BookmarkItem] = [
        BookmarkItem(title: "Sinh Store", urlString: "https://iphonebaclieu.com/noi_bo/tra_cuu.php", iconName: "iphone"),
        BookmarkItem(title: "DuckDuckGo", urlString: "https://duckduckgo.com", iconName: "magnifyingglass"),
        BookmarkItem(title: "Google", urlString: "https://www.google.com", iconName: "globe"),
        BookmarkItem(title: "YouTube", urlString: "https://m.youtube.com", iconName: "play.rectangle.fill"),
        BookmarkItem(title: "Reddit", urlString: "https://www.reddit.com", iconName: "bubble.left.and.bubble.right.fill"),
        BookmarkItem(title: "Wikipedia", urlString: "https://vi.wikipedia.org", iconName: "book.fill"),
        BookmarkItem(title: "Check 1.1.1.1", urlString: "https://1.1.1.1/help", iconName: "checkmark.shield.fill"),
        BookmarkItem(title: "Check IP", urlString: "https://browserleaks.com/ip", iconName: "network")
    ]
}

enum SearchEngine: String, CaseIterable, Codable, Identifiable {
    case duckDuckGo = "DuckDuckGo"
    case google = "Google"
    case brave = "Brave Search"

    var id: String { rawValue }

    func searchURL(for query: String) -> URL? {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        switch self {
        case .duckDuckGo:
            return URL(string: "https://duckduckgo.com/?q=\(encoded)")
        case .google:
            return URL(string: "https://www.google.com/search?q=\(encoded)")
        case .brave:
            return URL(string: "https://search.brave.com/search?q=\(encoded)")
        }
    }
}

enum ProxyProtocolType: String, CaseIterable, Codable, Identifiable {
    case socks5 = "SOCKS5"
    case http = "HTTP"

    var id: String { rawValue }
}

struct ProxySettings: Codable, Equatable {
    var isEnabled: Bool = false
    var protocolType: ProxyProtocolType = .socks5
    var host: String = ""
    var port: String = "1080"
    var username: String = ""
    var password: String = ""

    var trimmedHost: String {
        host.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var portNumber: UInt16? {
        UInt16(port.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    var isValid: Bool {
        !trimmedHost.isEmpty && portNumber != nil && (portNumber ?? 0) > 0
    }

    var isActivelyConfigured: Bool {
        if #available(iOS 17.0, *) {
            return isEnabled && isValid
        }
        return false
    }
}

enum VPNStatusDetector {
    static func isVPNActive() -> Bool {
        guard let settings = CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String: Any],
              let scoped = settings["__SCOPED__"] as? [String: Any] else {
            return false
        }
        let vpnPrefixes = ["tap", "tun", "ppp", "ipsec", "utun"]
        for key in scoped.keys {
            let lower = key.lowercased()
            if vpnPrefixes.contains(where: { lower.hasPrefix($0) }) {
                return true
            }
        }
        return false
    }
}

enum URLInputResolver {
    static func resolve(_ rawInput: String, searchEngine: SearchEngine) -> URL? {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if trimmed.contains("://"), let url = URL(string: trimmed) {
            return url
        }

        let hasSpace = trimmed.contains(" ")
        let looksLikeDomain = !hasSpace && trimmed.contains(".") && !trimmed.hasPrefix(".") && !trimmed.hasSuffix(".")
        if looksLikeDomain || trimmed.lowercased().hasPrefix("localhost") {
            return URL(string: "https://\(trimmed)")
        }

        return searchEngine.searchURL(for: trimmed)
    }

    static func displayHost(for urlString: String) -> String {
        guard let url = URL(string: urlString), let host = url.host, !host.isEmpty else {
            return urlString
        }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
