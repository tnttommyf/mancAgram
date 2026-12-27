import Foundation

// Both targets use the same lookup. A profile is a source of candidate names
// only. The OS must actually grant the process access to the named container.
enum ShareContainer {
    private static let original = "group.com.mancagram.app"

    static func profileGroups(_ data: Data) -> [String] {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil
              ) as? [String:Any],
              let entitlements = plist["Entitlements"] as? [String:Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String]
        else { return [] }
        return groups
    }

    static func allowed(_ name: String) -> Bool {
        if name == original { return true }
        guard name.hasPrefix(original + ".") else { return false }
        let suffix = name.dropFirst(original.count + 1)
        return suffix.count == 10 && suffix.utf8.allSatisfy {
            (48...57).contains($0) || (65...90).contains($0)
        }
    }

    static let root: URL? = {
        let bundle = Bundle.main
        var candidates = [original]
        if let url = bundle.url(forResource: "embedded", withExtension: "mobileprovision"),
           let data = try? Data(contentsOf: url) {
            candidates += profileGroups(data)
        }
        candidates += (bundle.object(forInfoDictionaryKey:"ALTAppGroups") as? [String]) ?? []
        for id in candidates where allowed(id) {
            if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) {
                return url
            }
        }
        return nil
    }()
}
