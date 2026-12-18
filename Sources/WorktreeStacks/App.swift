import AppKit
import SwiftUI

@main
enum EntryPoint {
    static func main() {
        let args = CommandLine.arguments
        if args.contains("--run") { Supervisor.main(args) }
        if args.contains("--help") || args.contains("-h") { CLI.usage(); exit(0) }
        if args.contains("--version") { print(Bundle.main.version); exit(0) }
        if args.contains("--scan") { CLI.scan(); exit(0) }
        if let i = args.firstIndex(of: "--stop") {
            guard i + 1 < args.count else { CLI.usage(); exit(2) }
            exit(CLI.stop(args[i + 1]))
        }
        WorktreeStacksApp.main()
    }
}

struct WorktreeStacksApp: App {
    @StateObject private var store = Store()

    private var label: String {
        let running = store.running
        switch running.count {
        case 0: return ""
        case 1: return " " + running[0].shortName
        default: return " \(running.count) stacks"
        }
    }

    var body: some Scene {
        MenuBarExtra {
            ContentView(store: store)
        } label: {
            Image(systemName: store.running.isEmpty ? "server.rack" : "bolt.horizontal.circle.fill")
            Text(label)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(store: store)
        }
    }
}

enum CLI {
    static func usage() {
        print("""
        Worktree Stacks \(Bundle.main.version)

        Without arguments, runs the menu bar app.

          --scan                 Print the worktrees, stacks and Claude sessions the app sees.
          --stop <worktree>      Stop that worktree's stack, like the Stop button.
          --run <worktree> --main <main checkout> --slot <n> [--setup]
                                 Run a stack in the foreground (what Start does, without the app).
          --version              Print the version.
        """)
    }

    static func repos() -> [String] {
        let d = UserDefaults.standard
        let list = d.stringArray(forKey: "repos") ?? []
        return list.isEmpty ? (d.string(forKey: "repoRoot").map { [$0] } ?? []) : list
    }

    static func worktrees() -> [Worktree] {
        var seen = Set<String>()
        return repos().flatMap { Scanner.worktrees(repo: $0) }.filter { seen.insert($0.path).inserted }
    }

    static func scan() {
        let wts = worktrees()
        let (stacks, claude) = Scanner.scan(worktrees: wts, keywords: Scanner.keywords(for: wts))
        print("repositories: \(repos().count)  worktrees: \(wts.count)")
        for repo in repos() {
            print("  \(repo)  config: \(ConfigLoader.path(worktree: repo, main: repo) ?? "none")")
        }
        for (path, n) in claude.sorted(by: { $0.key < $1.key }) { print("claude ×\(n)  \(path)") }
        for (path, info) in stacks.sorted(by: { $0.key < $1.key }) {
            let kind = info.managed.map { "managed pid \($0.pid) slot \($0.slot) \($0.phase)" } ?? "external pids=\(info.pids.count)"
            print("\(path)  \(kind)  listening=\(info.listening)  ready=\(info.isReady)")
        }
    }

    static func stop(_ path: String) -> Int32 {
        let target = URL(fileURLWithPath: (path as NSString).expandingTildeInPath).standardizedFileURL.path
        let wts = worktrees()
        let keywords = Scanner.keywords(for: wts)
        guard let info = Scanner.scan(worktrees: wts, keywords: keywords).stacks[target] else {
            print("No stack is running for \(target).")
            return 1
        }
        StackControl.stop(info, path: target, worktrees: wts, keywords: keywords)
        print("Stopped \(target).")
        return 0
    }
}
