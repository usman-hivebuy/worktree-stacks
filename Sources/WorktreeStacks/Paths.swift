import Foundation

enum Paths {
    static let home = NSHomeDirectory()
    static let support = home + "/Library/Application Support/WorktreeStacks"
    static let state = support + "/stacks"
    static let configs = support + "/configs"
    static let logs = home + "/Library/Logs/WorktreeStacks"
    static let caches = home + "/Library/Caches/WorktreeStacks"

    /// A stable, file-name-safe id for a worktree path: its folder name plus a short hash of the
    /// full path, so two worktrees with the same folder name never share a log or state file.
    static func id(_ path: String) -> String {
        let name = (path as NSString).lastPathComponent
        let safe = String(name.map { $0.isLetter || $0.isNumber || "-_.".contains($0) ? $0 : "_" })
        return "\(safe)-\(hash(path))"
    }

    static func hash(_ s: String) -> String {
        var h: UInt32 = 2_166_136_261
        for b in s.utf8 { h ^= UInt32(b); h = h &* 16_777_619 }
        return String(format: "%08x", h)
    }

    static func log(_ worktree: String) -> String { "\(logs)/\(id(worktree)).log" }
    static func stateFile(_ worktree: String) -> String { "\(state)/\(id(worktree)).json" }
    static func cache(_ worktree: String) -> String { "\(caches)/\(id(worktree))" }

    static func ensure() {
        for dir in [state, configs, logs, caches] {
            try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        }
    }
}

/// Single-quotes a string for bash.
func q(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }

extension Bundle {
    var version: String {
        let v = infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
        let b = infoDictionary?["CFBundleVersion"] as? String
        return b.map { "\(v) (\($0))" } ?? v
    }
}
