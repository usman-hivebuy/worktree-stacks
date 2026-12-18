import AppKit
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: Store
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginMessage: String?

    var body: some View {
        Form {
            Section {
                if store.repos.isEmpty {
                    Text("No repositories yet.").foregroundStyle(.secondary)
                }
                ForEach(store.repos, id: \.self) { repo in
                    RepoRow(store: store, repo: repo)
                }
                Button("Add Repository…") { store.addRepository() }
            } header: {
                Text("Repositories")
            } footer: {
                Text("Choose a main checkout or any of its worktrees. Each repository describes how to start its stack in \(ConfigLoader.fileName).")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("General") {
                Toggle("Open at login", isOn: Binding(get: { launchAtLogin }, set: { setLaunchAtLogin($0) }))
                if let loginMessage {
                    Text(loginMessage).font(.caption).foregroundStyle(.secondary)
                }
                Stepper(value: $store.recentDays, in: 1...365) {
                    Text("Show worktrees changed in the last \(store.recentDays) day\(store.recentDays == 1 ? "" : "s")")
                }
            }

            Section {
                HStack {
                    Button("Open Logs Folder") { NSWorkspace.shared.open(URL(fileURLWithPath: Paths.logs)) }
                    Button("Reload Shell Environment") { store.reloadEnvironment() }
                        .help("Read PATH and other variables from your login shell again, e.g. after installing a tool.")
                }
            } header: {
                Text("Troubleshooting")
            }

            Section {
                LabeledContent("Version", value: Bundle.main.version)
            }
        }
        .formStyle(.grouped)
        .frame(width: 540, height: 500)
        .onAppear { launchAtLogin = SMAppService.mainApp.status == .enabled }
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginMessage = nil
        } catch {
            loginMessage = error.localizedDescription
        }
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled
        if status == .requiresApproval {
            loginMessage = "Allow Worktree Stacks under System Settings → General → Login Items."
            SMAppService.openSystemSettingsLoginItems()
        }
    }
}

struct RepoRow: View {
    @ObservedObject var store: Store
    let repo: String

    var body: some View {
        let config = store.configPath(repo: repo)
        let problem = store.configProblem(repo: repo)
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text((repo as NSString).lastPathComponent).fontWeight(.medium)
                Text(repo).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                if let problem {
                    Text(problem).font(.caption).foregroundStyle(.red).lineLimit(3)
                } else if let config {
                    Text(config == ConfigLoader.privateCopy(repo) ? "Private configuration kept by Worktree Stacks" : "Configuration in the repository")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("No stack configuration yet").font(.caption).foregroundStyle(.orange)
                }
            }
            Spacer()
            if config != nil {
                Button("Edit") { store.openConfig(repo: repo) }
            } else {
                Button("Create…") { store.offerConfig(repo: repo) }
            }
            Button { store.removeRepository(repo) } label: { Image(systemName: "minus.circle") }
                .buttonStyle(.borderless)
                .help("Remove from the list. Nothing on disk is changed.")
        }
    }
}
