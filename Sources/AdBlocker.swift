import Foundation
import WebKit

@MainActor
final class AdBlocker {
    static let shared = AdBlocker()

    private(set) var ruleList: WKContentRuleList?
    private let ruleIdentifier = "shield_browser_adblock_v1"

    private init() {}

    func prepare(completion: @escaping (WKContentRuleList?) -> Void) {
        if let existing = ruleList {
            completion(existing)
            return
        }

        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: ruleIdentifier,
            encodedContentRuleList: Self.rulesJSON
        ) { [weak self] compiled, _ in
            Task { @MainActor in
                self?.ruleList = compiled
                completion(compiled)
            }
        }
    }

    private static let rulesJSON: String = """
    [
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?doubleclick\\\\.net/","load-type":["third-party"]},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?googlesyndication\\\\.com/","load-type":["third-party"]},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?googleadservices\\\\.com/","load-type":["third-party"]},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?adnxs\\\\.com/","load-type":["third-party"]},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?taboola\\\\.com/","load-type":["third-party"]},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?outbrain\\\\.com/","load-type":["third-party"]},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?popads\\\\.net/"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?popcash\\\\.net/"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?propellerads\\\\.com/"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?exoclick\\\\.com/"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?juicyads\\\\.com/"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?mgid\\\\.com/","load-type":["third-party"]},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?criteo\\\\.com/","load-type":["third-party"]},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?amazon-adsystem\\\\.com/","load-type":["third-party"]},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?scorecardresearch\\\\.com/","load-type":["third-party"]},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?rubiconproject\\\\.com/","load-type":["third-party"]},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?pubmatic\\\\.com/","load-type":["third-party"]},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?clickadu\\\\.com/"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?hilltopads\\\\.net/"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?adsterra\\\\.com/"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://([a-z0-9-]+\\\\.)?google-analytics\\\\.com/","load-type":["third-party"]},"action":{"type":"block"}},
      {"trigger":{"url-filter":"^https?://connect\\\\.facebook\\\\.net/.*/fbevents\\\\.js","load-type":["third-party"]},"action":{"type":"block"}}
    ]
    """
}
