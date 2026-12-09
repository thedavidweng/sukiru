import Foundation

/// Stable, deterministic identifiers for findings — the keys of the
/// decisions file.
///
/// The base ID is `<ruleID>:<workspaceID>:<skillName or "-">`. When several
/// findings share one base (e.g. per-placement drift findings), repeats are
/// suffixed `#2`, `#3`, … in the report's defined sorted order. IDs are never
/// parsed back; they are minted from a scan and compared by equality, which
/// is exactly what makes stale references rejectable at batch construction:
/// an ID minted from an older scan no longer appears in a
/// fresh one.
public enum FindingID {
    /// Assigns IDs to every finding, in the report's deterministic order.
    public static func assignments(for findings: [Finding]) -> [(id: String, finding: Finding)] {
        var counts: [String: Int] = [:]
        return findings.sorted(by: Finding.deterministicOrder).map { finding in
            let base = baseID(for: finding)
            let seen = (counts[base] ?? 0) + 1
            counts[base] = seen
            return (seen == 1 ? base : base + "#\(seen)", finding)
        }
    }

    /// The base identifier for one finding (no repeat suffix).
    public static func baseID(for finding: Finding) -> String {
        finding.ruleID + ":" + finding.workspaceID + ":" + (finding.skillName ?? "-")
    }
}
