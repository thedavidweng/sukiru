import Foundation

/// Direct file-operation commands for placements no official CLI can repair
/// (ADR-0007). Each is danger-flagged, snapshot-protected by the batch
/// pipeline, and never writes a ledger.
extension BatchCommandFactory {
    /// Deletes a symlink whose target is gone (or an ownerless skill's
    /// link). `npx skills remove` only deletes names its lock records, so a
    /// dead link with no lock entry has no CLI path.
    static func deleteLink(name: String, path: String, intent: String) -> BatchCommand {
        fileOperation(
            .deleteLink(path),
            display: "delete link " + BatchCommand.display(for: [path]),
            intent: intent,
            flags: [.directFileOperation],
            warning: "Direct removal of the link '\(path)' for '\(name)'. The link is "
                + "captured in the batch snapshot.")
    }

    /// Deletes a directory placement of a GitHub-ledger skill: `gh skill`
    /// has no uninstall command, and its ledger lives in the deleted
    /// SKILL.md, so removing the folder is the whole uninstall.
    static func deleteGitHubSkillDirectory(
        name: String, path: String, intent: String
    ) -> BatchCommand {
        fileOperation(
            .deleteDirectory(path),
            display: "delete directory " + BatchCommand.display(for: [path]),
            intent: intent,
            flags: [.directFileOperation],
            warning: "Direct deletion of '\(path)' for '\(name)': gh skill has no uninstall "
                + "command. The full payload is captured in the batch snapshot before "
                + "deletion.")
    }

    /// Creates a host's missing global link to the shared-store copy. No
    /// official CLI performs this for a universal agent whose global folder
    /// differs from the shared store (the pinned `skills` release returns the
    /// shared path before creating the agent link), and it writes no ledger.
    static func link(
        name: String, path: String, storePath: String, hosts: String, intent: String
    ) -> BatchCommand {
        fileOperation(
            .link(path: path, target: storePath),
            display: "link " + BatchCommand.display(for: [path]) + " → "
                + BatchCommand.display(for: [storePath]),
            intent: intent,
            flags: [.directFileOperation],
            warning: "Direct file operation: '\(path)' becomes a link to '\(storePath)' so "
                + "\(hosts) reads '\(name)'. The snapshot captures the link and any folder the "
                + "batch creates; rollback removes them.")
    }

    /// Replaces a host-folder copy with a link to the shared-store copy.
    /// `diverged` marks a copy whose content differs from the store's, so
    /// its local edits are discarded (kept only in the snapshot).
    static func relink(
        name: String, path: String, storePath: String, diverged: Bool, intent: String
    ) -> BatchCommand {
        var warning = "Direct file operation: '\(path)' becomes a link to '\(storePath)'."
        if diverged {
            warning +=
                " This copy differs from the shared copy; its changes are kept "
                + "only in the batch snapshot."
        }
        return fileOperation(
            .relink(path: path, target: storePath),
            display: "link " + BatchCommand.display(for: [path]) + " → "
                + BatchCommand.display(for: [storePath]),
            intent: intent,
            flags: diverged
                ? [.directFileOperation, .discardsLocalChanges] : [.directFileOperation],
            warning: warning)
    }

    /// Replaces a link with an independent copy of the directory it points
    /// to.
    static func materialize(name: String, path: String, intent: String) -> BatchCommand {
        fileOperation(
            .materialize(path),
            display: "copy into " + BatchCommand.display(for: [path]),
            intent: intent,
            flags: [.directFileOperation],
            warning: "Direct file operation: the link '\(path)' becomes a standalone copy "
                + "of '\(name)'. Later updates to the shared copy no longer reach it.")
    }

    /// Removes a leftover host skills folder that holds only links, plus its
    /// emptied parent.
    static func removeLeftoverSkillsDir(
        path: String, hosts: String, intent: String
    ) -> BatchCommand {
        fileOperation(
            .removeLeftoverSkillsDir(path),
            display: "remove leftover folder " + BatchCommand.display(for: [path]),
            intent: intent,
            flags: [.directFileOperation],
            warning: "Direct removal of '\(path)', left behind for \(hosts), which is not "
                + "installed. It holds only links, which are captured in the batch "
                + "snapshot; the skills they point to are untouched.")
    }

    // MARK: - ownerless direct file operations

    /// Flagged direct deletion of an ownerless skill's directory placements:
    /// no CLI owns the skill, so cleanup is a file
    /// operation — explicitly flagged, and always snapshotted before
    /// execution by the batch pipeline.
    static func ownerlessCleanups(
        name: String, paths: [String], finding: Finding
    ) -> [BatchCommand] {
        paths.map { path in
            let argv = FileOperation.deleteDirectory(path).argv
            return BatchCommand(
                argv: argv,
                displayString: "delete directory "
                    + BatchCommand.display(for: [path])
                    + " (direct file operation; ownerless skill cleanup)",
                owningCLI: .file,
                intent: "Clean up ownerless skill '\(name)' (finding \(finding.ruleID)): "
                    + "delete \(path) directly, since no official CLI manages this skill.",
                dangerFlags: [.directFileOperation, .ownerlessCleanup],
                warning: "Direct file deletion of ownerless skill '\(name)': no CLI owns "
                    + "this skill. The full payload is captured in the batch snapshot "
                    + "before deletion."
            )
        }
    }

    private static func fileOperation(
        _ operation: FileOperation, display: String, intent: String,
        flags: [DangerFlag], warning: String
    ) -> BatchCommand {
        BatchCommand(
            argv: operation.argv,
            displayString: display + " (direct file operation)",
            owningCLI: .file,
            intent: intent,
            dangerFlags: flags,
            warning: warning)
    }
}
