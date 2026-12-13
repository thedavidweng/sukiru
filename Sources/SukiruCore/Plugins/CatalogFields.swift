import Foundation

enum CatalogFields {
    static func authorObject(_ entry: [String: Any]) -> String? {
        (entry["author"] as? [String: Any])?["name"] as? String
    }

    static func authorObjectOrString(
        _ entry: [String: Any], interface: [String: Any]? = nil
    ) -> String? {
        authorObject(entry) ?? entry["author"] as? String ?? interface?["developerName"] as? String
    }

    static func categoryStringOrArray(_ entry: [String: Any]) -> [String]? {
        (entry["category"] as? String).map { [$0] } ?? entry["category"] as? [String]
    }

    static func categoryString(_ entry: [String: Any]) -> [String]? {
        (entry["category"] as? String).map { [$0] }
    }

    static func homepage(_ entry: [String: Any], interface: [String: Any]? = nil) -> String? {
        entry["homepage"] as? String ?? interface?["websiteURL"] as? String
    }

    static func license(_ entry: [String: Any]) -> String? {
        entry["license"] as? String
    }

    static func strings(_ key: String, in entry: [String: Any]) -> [String]? {
        entry[key] as? [String]
    }

    static func keywords(
        in entry: [String: Any], preferred: String = "keywords", alternate: String? = nil
    ) -> [String]? {
        strings(preferred, in: entry) ?? alternate.flatMap { strings($0, in: entry) }
    }
}
