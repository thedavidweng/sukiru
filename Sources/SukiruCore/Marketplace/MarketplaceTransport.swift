import Foundation

/// HTTP capabilities needed by marketplace search and preview.
///
/// The scan/repair core is offline-deterministic by contract; search is the
/// ONE network surface, and it is
/// strictly read-only — a marketplace query or a raw SKILL.md fetch never
/// writes anything. The transport is injectable so core tests stay fully
/// offline (stub transports return fixture payloads).
public protocol MarketplaceTransport: Sendable {
    /// Fetches the URL under `cachePolicy` and returns the body. Throws on any
    /// transport error (unreachable, non-2xx, malformed body). Never returns
    /// partial data.
    func fetch(_ url: URL, cachePolicy: URLRequest.CachePolicy) async throws -> Data
}

extension MarketplaceTransport {
    /// The ordinary read: HTTP caching (ETag, 304) decides what is fresh.
    public func fetch(_ url: URL) async throws -> Data {
        try await fetch(url, cachePolicy: .useProtocolCachePolicy)
    }
}

/// The real URLSession-backed transport: `GET`, `Accept: application/json`,
/// a bounded timeout, and CI/telemetry hygiene matching the CLI probes.
public struct URLSessionMarketplaceTransport: MarketplaceTransport {
    /// Seconds before a marketplace fetch is abandoned. Search should feel
    /// responsive; the app renders a failure state, never a hang.
    public static let defaultTimeout: TimeInterval = 20

    private let session: URLSession
    private let timeout: TimeInterval

    public init(
        session: URLSession = .shared,
        timeout: TimeInterval = URLSessionMarketplaceTransport.defaultTimeout
    ) {
        self.session = session
        self.timeout = timeout
    }

    public func fetch(_ url: URL, cachePolicy: URLRequest.CachePolicy) async throws -> Data {
        var request = URLRequest(url: url, cachePolicy: cachePolicy, timeoutInterval: timeout)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // Probes stay hermetic and non-interactive (same discipline as the
        // CLI child environment).
        request.setValue("sukiru/1", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw MarketplaceError.transport("not an HTTP response")
        }
        guard (200..<300).contains(http.statusCode) else {
            let reason = Self.errorReason(data).map { ": \($0)" } ?? ""
            throw MarketplaceError.transport("HTTP \(http.statusCode)\(reason)")
        }
        return data
    }

    /// skills.sh explains refusals as `{"error": "..."}`.
    static func errorReason(_ body: Data) -> String? {
        struct Refusal: Decodable { let error: String }
        return try? JSONDecoder().decode(Refusal.self, from: body).error
    }
}

/// Search/preview failures, always surfaced to the user, never swallowed
/// (malformed data is a reported issue, never a crash).
public enum MarketplaceError: Error, Equatable, Sendable {
    case transport(String)
    /// The response body did not decode into the expected shape.
    case malformed(String)

    /// Human-readable refusal/diagnostic (English by design, like stderr).
    public var message: String {
        switch self {
        case .transport(let detail):
            return "marketplace request failed: \(detail)"
        case .malformed(let detail):
            return "marketplace response was malformed: \(detail)"
        }
    }
}

extension MarketplaceError {
    static func malformedDecode(_ error: Error) -> MarketplaceError {
        .malformed(String(describing: error))
    }
}

func stripANSIEscapes(_ text: String) -> String {
    text.replacingOccurrences(
        of: "\u{1B}\\[[0-9;?]*[A-Za-z]", with: "", options: .regularExpression)
}
