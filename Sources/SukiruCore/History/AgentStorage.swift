import Darwin
import Foundation

private struct StorageError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

/// Storage maintenance never reads prompt text into the inventory or execution history.
public struct AgentStorage {
    public struct Summary: Encodable {
        public let host: String
        public fileprivate(set) var files = 0
        public fileprivate(set) var allocatedBytes: Int64 = 0
        public fileprivate(set) var compressed = 0
        public fileprivate(set) var savedBytes: Int64 = 0
    }

    private struct Source {
        let host: ExtensionHost
        let folder: String
        let matches: (String) -> Bool
    }

    private static var sources: [Source] {
        [
            Source(host: .claude, folder: ".claude/projects") { $0.hasSuffix(".jsonl") },
            Source(host: .droid, folder: ".factory/sessions") { $0.hasSuffix(".jsonl") },
            Source(host: .droid, folder: ".factory/logs") {
                $0.wholeMatch(of: /droid-log-single\.log\.20[0-9]{2}-[0-9]{2}-[0-9]{2}(\.[0-9]+)?/)
                    != nil
            },
            Source(host: .grok, folder: ".grok/sessions") { $0.hasSuffix(".jsonl") },
            Source(host: .omp, folder: ".omp/agent/sessions") { $0.hasSuffix(".jsonl") },
            Source(host: .devin, folder: ".local/share/devin/cli/summaries") {
                $0.hasSuffix(".md")
            },
            Source(host: .codex, folder: "Library/Logs/com.openai.codex") { $0.hasSuffix(".log") }
        ]
    }

    private let home: URL
    private var candidates: [String: [ColdFile]] = [:]

    public init(environment: SukiruEnvironment, host: String? = nil) throws {
        let probe = DefaultFileSystemProbe()
        guard let base = probe.resolvedPath(atPath: environment.home) else {
            throw CocoaError(.fileNoSuchFile)
        }
        home = URL(fileURLWithPath: base)
        let sources = Self.sources.filter { host == nil || $0.host.agentID == host }
        guard !sources.isEmpty else { throw StorageError("Unsupported agent storage host") }
        let cutoff = Date().timeIntervalSince1970 - 7 * 86400
        for source in sources {
            let root = home.appendingPathComponent(source.folder)
            guard probe.resolvedPath(atPath: root.path) == root.path
            else { continue }
            let volume = try root.resourceValues(forKeys: [.volumeSupportsCompressionKey])
            guard volume.volumeSupportsCompression == true, Self.isAPFS(root) else { continue }
            var failure: Error?
            let entries = FileManager.default.enumerator(
                at: root, includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) { _, error in
                failure = error
                return false
            }
            guard let entries else { throw CocoaError(.fileReadNoPermission) }
            for case let url as URL in entries where source.matches(url.lastPathComponent) {
                guard let file = ColdFile(url: url, cutoff: cutoff) else { continue }
                candidates[source.host.agentID, default: []].append(file)
            }
            if let failure { throw failure }
        }
    }

    private static func isAPFS(_ root: URL) -> Bool {
        var info = statfs()
        guard statfs(root.path, &info) == 0 else { return false }
        return withUnsafeBytes(of: info.f_fstypename) { $0.prefix(5).elementsEqual("apfs\0".utf8) }
    }

    public func report(compress: Bool = false) throws -> [Summary] {
        let lock = ExecutionLock(
            path: home.appendingPathComponent("Library/Application Support/Sukiru/execution.lock")
                .path)
        if compress && !candidates.isEmpty { try lock.acquire() }
        defer { if compress && !candidates.isEmpty { lock.release() } }
        return try candidates.keys.sorted().map { host in
            var summary = Summary(host: host)
            for file in candidates[host, default: []] {
                summary.files += 1
                summary.allocatedBytes += file.allocated
                if compress, let saved = try file.compress() {
                    summary.compressed += 1
                    summary.savedBytes += saved
                }
            }
            return summary
        }
    }
}

private func matches(_ first: timespec, _ second: timespec) -> Bool {
    first.tv_sec == second.tv_sec && first.tv_nsec == second.tv_nsec
}

private struct ColdFile {
    let url: URL
    let original: stat
    var allocated: Int64 { original.st_blocks * 512 }

    init?(url: URL, cutoff: TimeInterval) {
        var info = stat()
        guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
            info.st_uid == geteuid(), info.st_nlink == 1, info.st_flags == 0,
            info.st_mode & 0o7111 == 0, info.st_size >= 65536,
            Double(info.st_mtimespec.tv_sec) < cutoff,
            DefaultFileSystemProbe().resolvedPath(atPath: url.path) == url.path,
            Self.attributes(url.path) != nil
        else { return nil }
        self.url = url
        original = info
    }

    // Refuse custom metadata and ACLs. Preserve macOS provenance when present.
    private static func attributes(_ path: String) -> Data? {
        if let acl = acl_get_file(path, ACL_TYPE_EXTENDED) {
            acl_free(UnsafeMutableRawPointer(acl))
            return nil
        }
        guard errno == ENOENT else { return nil }
        var names = [CChar](repeating: 0, count: 256)
        let length = listxattr(path, &names, names.count, XATTR_NOFOLLOW)
        if length == 0 { return Data() }
        let key = "com.apple.provenance"
        guard length == key.utf8.count + 1, names.prefix(length).elementsEqual(key.utf8CString)
        else { return nil }
        var bytes = [UInt8](repeating: 0, count: 256)
        let count = getxattr(path, key, &bytes, bytes.count, 0, XATTR_NOFOLLOW)
        return count > 0 ? Data(bytes.prefix(count)) : nil
    }

    private func unchanged() -> Bool {
        var info = stat()
        var pid: pid_t = 0
        let flags = UInt32(PROC_LISTPIDSPATH_EXCLUDE_EVTONLY)
        let size = Int32(MemoryLayout<pid_t>.size)
        guard proc_listpidspath(UInt32(PROC_ALL_PIDS), 0, url.path, flags, &pid, size) == 0 else {
            return false
        }
        return lstat(url.path, &info) == 0 && info.st_ino == original.st_ino
            && info.st_dev == original.st_dev && matches(info.st_ctimespec, original.st_ctimespec)
            && matches(info.st_mtimespec, original.st_mtimespec) && info.st_size == original.st_size

    }

    func compress() throws -> Int64? {
        guard unchanged(), let metadata = Self.attributes(url.path) else { return nil }
        let directory = url.deletingLastPathComponent().appendingPathComponent(
            ".sukiru-" + UUID().uuidString)
        let copy = directory.appendingPathComponent("copy")
        let manager = FileManager.default
        try manager.createDirectory(
            at: directory, withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700])
        var staged = true
        defer { if staged { try? manager.removeItem(at: directory) } }
        let invocation = SubprocessInvocation(
            argv: ["ditto", "--noclone", "--hfsCompression", url.path, copy.path],
            executablePath: "/usr/bin/ditto", environment: [:], workingDirectory: nil,
            stdoutPath: "/dev/null", stderrPath: "/dev/null")
        let result = try Subprocess.run(invocation, timeout: 120)
        guard result.termination == .exited(0), !result.timedOut else {
            throw StorageError("ditto could not compress an agent history file")
        }
        guard let saved = try verify(copy, metadata: metadata), unchanged() else { return nil }
        // Exchange atomically. Never unlink an unexpected file raced into the source path.
        guard renamex_np(url.path, copy.path, UInt32(RENAME_SWAP | RENAME_NOFOLLOW_ANY)) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        staged = false
        var old = stat()
        guard lstat(copy.path, &old) == 0, old.st_ino == original.st_ino,
            old.st_dev == original.st_dev,
            matches(old.st_mtimespec, original.st_mtimespec), old.st_size == original.st_size
        else {
            throw StorageError(
                "History changed during compression. Original retained at " + copy.path)
        }
        guard unlink(copy.path) == 0, rmdir(directory.path) == 0 else {
            throw StorageError("Could not remove staging files at " + directory.path)
        }
        return saved
    }

    private func verify(_ copy: URL, metadata: Data) throws -> Int64? {
        var info = stat()
        guard lstat(copy.path, &info) == 0, info.st_flags == UF_COMPRESSED,
            info.st_blocks < original.st_blocks, info.st_mode == original.st_mode,
            info.st_uid == original.st_uid, info.st_gid == original.st_gid,
            Self.attributes(copy.path) == metadata
        else { return nil }
        var attrs = attrlist()
        attrs.bitmapcount = UInt16(ATTR_BIT_MAP_COUNT)
        attrs.commonattr = attrgroup_t(ATTR_CMN_CRTIME | ATTR_CMN_MODTIME | ATTR_CMN_ACCTIME)
        var dates = [original.st_birthtimespec, original.st_mtimespec, original.st_atimespec]
        guard
            setattrlist(
                copy.path, &attrs, &dates, MemoryLayout<timespec>.stride * 3, UInt32(FSOPT_NOFOLLOW)
            ) == 0,
            lstat(copy.path, &info) == 0, matches(info.st_mtimespec, original.st_mtimespec),
            matches(info.st_birthtimespec, original.st_birthtimespec),
            FileManager.default.contentsEqual(atPath: url.path, andPath: copy.path)
        else { throw StorageError("Could not verify compressed history. Original unchanged.") }
        return allocated - info.st_blocks * 512
    }
}
