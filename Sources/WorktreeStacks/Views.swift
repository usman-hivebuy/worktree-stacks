import AppKit
import SwiftUI

struct ContentView: View {
    @ObservedObject var store: Store
    /// Repositories whose list is folded away, and ones showing every worktree.
    @State private var collapsed: Set<String> = []
    @State private var expanded: Set<String> = []
    @State private var contentHeight: CGFloat = 0

    /// Rows a repository shows before "Show N more", so every repository stays in view.
    static let rowsPerRepo = 3

    private var maxListHeight: CGFloat {
        max(240, (NSScreen.main?.visibleFrame.height ?? 800) * 0.75 - 110)
    }

    /// Running, failed and Claude-open worktrees always show; quiet ones fill up to `rowsPerRepo`.
    private func rows(of group: RepoGroup, all: Bool? = nil) -> [Worktree] {
        if !store.search.isEmpty || (all ?? expanded.contains(group.repo)) { return group.items }
        let important = group.items.filter {
            store.stacks[$0.path] != nil || store.claude[$0.path] != nil || store.failed[$0.path] != nil
        }
        let quiet = group.items.filter { wt in !important.contains(wt) }
        return important + quiet.prefix(max(0, Self.rowsPerRepo - important.count))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Worktree Stacks").font(.headline)
                Spacer()
                Button { store.refresh(force: true) } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless).help("Rescan worktrees")
                SettingsButton { Image(systemName: "gearshape") }
                    .buttonStyle(.borderless).help("Settings")
                Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                    .buttonStyle(.borderless).help("Quit (running stacks keep running)")
            }

            if store.repos.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Add a git repository to see its worktrees.").foregroundStyle(.secondary)
                    Button("Add Repository…") { store.addRepository() }
                }
                .padding(.vertical, 8)
            } else if store.loadingEnvironment {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Reading your shell environment…").foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            } else {
                TextField("Search all worktrees by folder or branch", text: $store.search)
                    .textFieldStyle(.roundedBorder)
                let groups = store.groups
                if groups.isEmpty {
                    Text(store.search.isEmpty ? "Nothing running or changed in the last \(store.recentDays) days." : "No match.")
                        .foregroundStyle(.secondary).padding(.vertical, 12)
                } else {
                    let showHeaders = store.repos.count > 1 || groups.count > 1
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(groups) { group in
                                let isCollapsed = showHeaders && collapsed.contains(group.repo)
                                let shown = isCollapsed ? [] : rows(of: group)
                                if showHeaders {
                                    GroupHeader(repo: group.repo, count: group.items.count, collapsed: isCollapsed) {
                                        if isCollapsed { collapsed.remove(group.repo) } else { collapsed.insert(group.repo) }
                                    }
                                }
                                ForEach(shown) { wt in
                                    Row(store: store, wt: wt)
                                    Divider()
                                }
                                if !isCollapsed, shown.count < group.items.count {
                                    Button("Show \(group.items.count - shown.count) more") { expanded.insert(group.repo) }
                                        .buttonStyle(.link).font(.caption).padding(.vertical, 6)
                                } else if !isCollapsed, expanded.contains(group.repo), store.search.isEmpty,
                                          rows(of: group, all: false).count < group.items.count {
                                    Button("Show fewer") { expanded.remove(group.repo) }
                                        .buttonStyle(.link).font(.caption).padding(.vertical, 6)
                                }
                            }
                        }
                        // Keep the row buttons clear of the overlay scrollbar.
                        .padding(.trailing, 16)
                        .background(GeometryReader { g in Color.clear.preference(key: ContentHeight.self, value: g.size.height) })
                    }
                    // A ScrollView has no intrinsic height in a menu bar window: size it to its content,
                    // up to most of the screen.
                    .frame(height: min(contentHeight, maxListHeight))
                    .onPreferenceChange(ContentHeight.self) { contentHeight = $0 }
                }
                Text(store.search.isEmpty
                     ? "Running, open in Claude, or changed in the last \(store.recentDays) days. Search finds the rest."
                     : "\(store.visible.count) of \(store.allWorktrees.count) worktrees")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(width: 460)
    }
}

private struct ContentHeight: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// A repository's name; click to fold its worktrees away.
struct GroupHeader: View {
    let repo: String
    let count: Int
    let collapsed: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 4) {
                Image(systemName: collapsed ? "chevron.right" : "chevron.down").font(.caption2.weight(.semibold))
                Text(verbatim: (repo as NSString).lastPathComponent).font(.caption.weight(.semibold))
                Text(verbatim: String(count)).font(.caption).foregroundStyle(.tertiary)
                Spacer()
            }
            .foregroundStyle(.secondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 10).padding(.bottom, 4)
        .help(collapsed ? "Show this repository's worktrees" : "Hide this repository's worktrees")
    }
}

/// Opens the Settings window and brings it to the front (a menu bar app isn't active by default).
struct SettingsButton<Label: View>: View {
    @ViewBuilder let label: () -> Label
    var body: some View {
        SettingsLink(label: label)
            .simultaneousGesture(TapGesture().onEnded { NSApp.activate(ignoringOtherApps: true) })
    }
}

struct Row: View {
    @ObservedObject var store: Store
    let wt: Worktree

    private var info: StackInfo? { store.stacks[wt.path] }
    private var isBusy: Bool { store.busy.contains(wt.path) }

    private var statusColor: Color {
        guard let info else { return .gray.opacity(0.4) }
        return info.isReady ? .green : .orange
    }

    private var statusText: String? {
        guard let info else { return nil }
        if info.isExternal { return "started outside the app" }
        if info.managed?.phase == "setup" { return "setting up" }
        if !info.isReady { return "starting" }
        if let slot = info.slot, slot > 0 { return "slot \(slot)" }
        return nil
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Circle().fill(statusColor).frame(width: 9, height: 9).padding(.top, 5)
                .accessibilityLabel(info == nil ? "Stopped" : info!.isReady ? "Running" : "Starting")
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(wt.name).fontWeight(info != nil ? .semibold : .regular).lineLimit(1)
                    if let statusText { Text(statusText).font(.caption).foregroundStyle(.orange).lineLimit(1).fixedSize() }
                    if info == nil, let reason = store.failed[wt.path] {
                        Text("failed").font(.caption).foregroundStyle(.red).help(reason)
                    }
                    if let n = store.claude[wt.path] {
                        Label(n > 1 ? "Claude ×\(n)" : "Claude", systemImage: "sparkle")
                            .font(.caption).foregroundStyle(.purple)
                            .help("\(n) Claude Code session\(n > 1 ? "s" : "") open in this worktree. Stop leaves them running.")
                    }
                }
                Text(wt.branch).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                if let info, !info.listening.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(info.listening, id: \.self) { port in
                            // Not ":\(port)", which SwiftUI localizes into ":5,173" or ":5.173".
                            Button(":" + String(port)) { store.openURL(port) }
                                .buttonStyle(.link).font(.caption.monospacedDigit())
                                .help("Open http://localhost:\(port)")
                        }
                    }
                } else if info == nil {
                    Text(wt.lastChange == .distantPast ? "" : wt.lastChange.formatted(.relative(presentation: .named)))
                        .font(.caption2).foregroundStyle(.tertiary)
                }
            }
            Spacer(minLength: 4)
            HStack(spacing: 6) {
                if isBusy {
                    ProgressView().controlSize(.small)
                } else if info != nil {
                    Button("Stop") { store.stop(wt) }
                } else {
                    Button("Start") { store.start(wt) }
                }
                Menu {
                    Button("Show Log") { store.openLog(wt.path) }.disabled(!store.hasLog(wt))
                    Button("Open in Finder") { store.reveal(wt) }
                    Button("Open in Terminal") { store.terminal(wt) }
                    Button("Copy Path") { store.copyPath(wt) }
                    Button("Edit Stack Configuration") { store.openConfig(repo: wt.repo) }
                    if !wt.isMain {
                        Divider()
                        Button("Delete Worktree…", role: .destructive) { store.delete(wt) }
                    }
                } label: { Image(systemName: "ellipsis.circle") }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            }
        }
        .padding(.vertical, 6)
    }
}
