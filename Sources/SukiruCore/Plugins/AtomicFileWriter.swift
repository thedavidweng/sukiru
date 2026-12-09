import Foundation

enum AtomicFileWriter {
    /// Writes beside the file and renames over it, keeping its permissions.
    static func writeAtomically(_ data: Data, to path: String) throws {
        let attributes = try FileManager.default.attributesOfItem(atPath: path)
        let mode = mode_t((attributes[.posixPermissions] as? NSNumber)?.uint16Value ?? 0o600)
        let url = URL(fileURLWithPath: path)
        let temporary = url.deletingLastPathComponent()
            .appendingPathComponent(".\(url.lastPathComponent).sukiru-\(UUID().uuidString)").path
        let descriptor = open(temporary, O_WRONLY | O_CREAT | O_EXCL, mode)
        guard descriptor >= 0 else {
            throw FileOperationError("Cannot create a temporary file beside \(path)")
        }
        let written = data.withUnsafeBytes { buffer -> Bool in
            guard let base = buffer.baseAddress else { return buffer.isEmpty }
            var offset = 0
            while offset < buffer.count {
                let count = write(descriptor, base + offset, buffer.count - offset)
                if count <= 0 { return false }
                offset += count
            }
            return true
        }
        let synced = fchmod(descriptor, mode) == 0 && fsync(descriptor) == 0
        close(descriptor)
        guard written, synced, rename(temporary, path) == 0 else {
            unlink(temporary)
            throw FileOperationError("Cannot write \(path)")
        }
    }
}
