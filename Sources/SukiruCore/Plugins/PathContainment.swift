import Foundation

enum PathContainment {
    static func resolved(_ path: String) -> String {
        URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL.path
    }

    static func contains(_ path: String, in root: String) -> Bool {
        let candidate = resolved(path)
        let boundary = resolved(root)
        return candidate == boundary || candidate.hasPrefix(boundary + "/")
    }
}
