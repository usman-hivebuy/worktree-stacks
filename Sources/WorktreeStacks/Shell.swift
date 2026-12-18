import Foundation

final class LockedData: @unchecked Sendable {
    private let lock = NSLock()
    private var buffer = Data()
    func append(_ d: Data) { lock.lock(); buffer.append(d); lock.unlock() }
    var data: Data { lock.lock(); defer { lock.unlock() }; return buffer }
}

enum Shell {
    static let standardPath = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"]
    private static let readyKey = "WORKTREE_STACKS_ENV_READY"
    private static let lock = NSLock()
    private static var cached: [String: String]?

    /// The user's login-shell environment (PATH from nvm, Homebrew, asdf, mise, …). Apps opened from
    /// Finder don't inherit it, so it is read once from an interactive login shell and reused.
    static var environment: [String: String] {
        lock.lock(); defer { lock.unlock() }
        if let cached { return cached }
        let env = capture()
        cached = env
        return env
    }

    /// Reads the shell environment again, e.g. after installing a tool.
    static func reload() {
        lock.lock(); cached = nil; lock.unlock()
        _ = environment
    }

    private static func capture() -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        // A stack supervisor started by the app already has it.
        if env[readyKey] == "1" { return env }
        let shell = env["SHELL"].flatMap { FileManager.default.isExecutableFile(atPath: $0) ? $0 : nil } ?? "/bin/zsh"
        let marker = "__WORKTREE_STACKS_ENV__"
        let (status, out) = run(shell, ["-ilc", "printf '%s' '\(marker)'; /usr/bin/env -0"], env: env, timeout: 15)
        if status == 0, let r = out.range(of: marker) {
            for entry in out[r.upperBound...].split(separator: "\0") {
                guard let eq = entry.firstIndex(of: "=") else { continue }
                env[String(entry[..<eq])] = String(entry[entry.index(after: eq)...])
            }
        }
        var path = (env["PATH"] ?? "").split(separator: ":").map(String.init)
        for p in standardPath where !path.contains(p) { path.append(p) }
        env["PATH"] = path.joined(separator: ":")
        for k in ["SHLVL", "_", "PWD", "OLDPWD"] { env[k] = nil }
        env[readyKey] = "1"
        return env
    }

    /// Runs a program and returns its exit status and output. Never blocks much longer than `timeout`.
    @discardableResult
    static func run(_ exe: String, _ args: [String], env: [String: String]? = nil, cwd: String? = nil,
                    timeout: TimeInterval = 60, mergeStderr: Bool = true) -> (Int32, String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        p.environment = env ?? environment
        if let cwd { p.currentDirectoryURL = URL(fileURLWithPath: cwd) }
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = mergeStderr ? pipe : FileHandle.nullDevice
        p.standardInput = FileHandle.nullDevice
        let exited = DispatchSemaphore(value: 0), drained = DispatchSemaphore(value: 0)
        p.terminationHandler = { _ in exited.signal() }
        let buffer = LockedData()
        do { try p.run() } catch { return (-1, error.localizedDescription) }
        let reader = pipe.fileHandleForReading
        Thread.detachNewThread {
            while true {
                let d = reader.availableData
                if d.isEmpty { break }
                buffer.append(d)
            }
            drained.signal()
        }
        if exited.wait(timeout: .now() + timeout) == .timedOut {
            p.terminate()
            _ = exited.wait(timeout: .now() + 2)
        }
        _ = drained.wait(timeout: .now() + 2)
        let status = p.isRunning ? -1 : p.terminationStatus
        return (status, String(decoding: buffer.data, as: UTF8.self))
    }

    /// Runs a bash command with the login environment; returns stdout.
    @discardableResult
    static func sh(_ command: String, timeout: TimeInterval = 60) -> String {
        run("/bin/bash", ["-c", command], timeout: timeout, mergeStderr: false).1
    }

    /// Runs a program from the login PATH (git, …); returns status and combined output.
    static func tool(_ args: [String], timeout: TimeInterval = 60) -> (Int32, String) {
        run("/usr/bin/env", args, timeout: timeout)
    }
}
