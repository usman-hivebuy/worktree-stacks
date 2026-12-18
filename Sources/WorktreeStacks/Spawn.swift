import Darwin
import Foundation

struct SpawnError: LocalizedError {
    let code: Int32
    var errorDescription: String? { String(cString: strerror(code)) }
}

enum Spawn {
    // <spawn.h> flags
    private static let setPGroup: Int16 = 0x0002
    private static let setSigDef: Int16 = 0x0004
    private static let setSigMask: Int16 = 0x0008
    private static let setSID: Int16 = 0x0400
    private static let cloexecDefault: Int16 = 0x4000

    /// Starts `argv` with stdin from /dev/null and only stdout and stderr inherited.
    /// `newSession` detaches it from the caller, so stacks outlive the app; otherwise it leads its
    /// own process group, so it and everything it starts can be signalled at once.
    static func start(_ argv: [String], env: [String: String], stdout: Int32, stderr: Int32, newSession: Bool) throws -> pid_t {
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_addopen(&actions, 0, "/dev/null", O_RDONLY, 0)
        posix_spawn_file_actions_adddup2(&actions, stdout, 1)
        posix_spawn_file_actions_adddup2(&actions, stderr, 2)

        var attr: posix_spawnattr_t?
        posix_spawnattr_init(&attr)
        defer { posix_spawnattr_destroy(&attr) }
        posix_spawnattr_setflags(&attr, (newSession ? setSID : setPGroup) | setSigDef | setSigMask | cloexecDefault)
        posix_spawnattr_setpgroup(&attr, 0)
        var mask = sigset_t()
        sigemptyset(&mask)
        posix_spawnattr_setsigmask(&attr, &mask)
        var defaults = sigset_t()
        sigfillset(&defaults)
        posix_spawnattr_setsigdefault(&attr, &defaults)

        let cArgs: [UnsafeMutablePointer<CChar>?] = argv.map { strdup($0) } + [nil]
        let cEnv: [UnsafeMutablePointer<CChar>?] = env.map { strdup("\($0.key)=\($0.value)") } + [nil]
        defer { cArgs.forEach { free($0) }; cEnv.forEach { free($0) } }

        var pid: pid_t = 0
        let rc = posix_spawn(&pid, argv[0], &actions, &attr, cArgs, cEnv)
        guard rc == 0 else { throw SpawnError(code: rc) }
        return pid
    }

    static func pipe() -> (read: Int32, write: Int32) {
        var fds: [Int32] = [-1, -1]
        _ = Darwin.pipe(&fds)
        return (fds[0], fds[1])
    }

    /// Waits for a child, retrying on EINTR. Returns the raw wait status, or -1.
    static func wait(_ pid: pid_t) -> Int32 {
        var status: Int32 = 0
        while waitpid(pid, &status, 0) == -1 {
            if errno != EINTR { return -1 }
        }
        return status
    }

    static func describe(_ status: Int32) -> String {
        if status == -1 { return "ended (status unknown)" }
        let signal = status & 0x7f
        return signal == 0 ? "exited with code \((status >> 8) & 0xff)" : "was killed by signal \(signal)"
    }

    static func isAlive(_ pid: pid_t) -> Bool { kill(pid, 0) == 0 || errno == EPERM }
    static func groupAlive(_ pgid: pid_t) -> Bool { kill(-pgid, 0) == 0 || errno == EPERM }
}
