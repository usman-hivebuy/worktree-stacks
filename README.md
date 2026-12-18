# Worktree Stacks

A macOS menu bar app for running a local development stack per git worktree, several at once and side by side.

If you work on several branches in [git worktrees](https://git-scm.com/docs/git-worktree), each one needs its own backend, workers and frontends, and they all want the same ports. Worktree Stacks starts each worktree's stack on its own set of ports, shows what's running where, and stops, restarts and cleans up worktrees from one menu.

- **Any repository.** Describe the stack once in `.worktree-stacks.json`: processes (or a Procfile), ports, environment, setup steps.
- **Side by side.** The first stack gets the usual ports; the next one gets the next free *slot*, with every port shifted and the parts of the stack pointed at each other.
- **At a glance.** Every worktree with its branch, status, clickable ports, and any Claude Code sessions open in it.
- **Safe stops.** Each process runs in its own process group; Stop ends the whole tree, and KILLs what's left after a timeout. Editors and Claude sessions in the same folder are never touched.
- **Clear failures.** If a start fails, or a running stack dies, you see the error line and can open the log.
- **Worktree cleanup.** Delete a worktree after a warning about uncommitted files, unpushed commits and open Claude sessions.
- **Independent of the app.** Stacks keep running when you quit it and are found again when it starts.

Requires macOS 14 (Sonoma) or later.

## Install

### Homebrew

```bash
brew update
brew trust usmansaleem10/tap
brew install --cask usmansaleem10/tap/worktree-stacks
```

To update, refresh the tap first: Homebrew keeps a local copy of it and only refreshes it about once a day, so without `brew update` it can keep installing the previous version.

```bash
brew update
brew upgrade --cask worktree-stacks
```

`brew uninstall --zap --cask worktree-stacks` removes it along with its settings and logs.

### Download

Download the latest `WorktreeStacks-<version>.dmg` from [Releases](../../releases), open it and drag **Worktree Stacks** to Applications. Releases are signed and notarized by Apple.

### Build from source

You need the Xcode command line tools (`xcode-select --install`).

```bash
git clone https://github.com/usmansaleem10/worktree-stacks.git
cd worktree-stacks
./build.sh --install
```

This builds a universal app (Apple Silicon and Intel), installs it to `~/Applications/Worktree Stacks.app` and opens it. A build from source is signed ad hoc, which is fine on the Mac that built it.

## Getting started

1. Click the server icon in the menu bar, then **Add Repository…**, and choose a repository (its main checkout or any worktree).
2. If the repository has no `.worktree-stacks.json`, Worktree Stacks offers to create one from a template, either in the repository (commit it so the whole team gets it) or as a private copy. Edit it to describe your stack; see [Configuration](#configuration).
3. Click **Start** next to a worktree.

To open the app at login, turn on **Settings → Open at login**.

## Using it

| Control | What it does |
| --- | --- |
| **Start** | Starts the stack. If another stack of the same repository is running, you choose: stop it and use the usual ports, or run alongside on the next free slot. If the configuration has setup steps, you choose **Quick Start** or **Full Setup**. |
| **Stop** | Stops the stack. |
| **:port** | Opens `http://localhost:<port>`. |
| **⋯** | Show Log, Open in Finder, Open in Terminal, Copy Path, Edit Stack Configuration, Delete Worktree. |
| **↻** | Rescans worktrees now. Worktrees are rescanned every minute; stacks every 4 seconds. |
| **⚙︎** | Settings: repositories and their configurations, open at login, how far back to list worktrees, logs, reload the shell environment. |
| **⏻** | Quits the app. Running stacks keep running. |

The list shows worktrees that are running, open in Claude Code, failed, or changed recently (14 days by default). Search by folder or branch finds the rest. With several repositories, worktrees are grouped by repository.

**Status:** green means every port of the stack is listening. Orange means it's *setting up* or *starting*. *slot N* means it runs on shifted ports. *started outside the app* means Worktree Stacks found a stack you started yourself (by its processes and ports); Stop works on it too. A red *failed* shows the reason on hover.

## Configuration

Put `.worktree-stacks.json` in the repository root:

```json
{
  "name": "My app",
  "ports": { "api": 8000, "web": 5173 },
  "slotStep": 10,
  "copyFromMain": ["backend/.env"],
  "env": { "VITE_API_URL": "http://localhost:{port.api}" },
  "setup": [
    { "name": "Python dependencies", "run": "uv sync", "cwd": "backend" },
    { "name": "Node dependencies", "run": "pnpm install", "cwd": "frontend" }
  ],
  "processes": [
    { "name": "api", "run": "uv run python manage.py runserver {port.api}", "cwd": "backend" },
    { "name": "web", "run": "pnpm vite --port {port.web} --strictPort", "cwd": "frontend" }
  ]
}
```

With `"slotStep": 10`, slot 0 uses 8000 and 5173, slot 1 uses 8010 and 5183, and so on. `{port.api}` is the API port of whichever slot the stack runs on.

Other things a configuration can do:

- read processes from a **Procfile**, with per-process text replacements and additions
- set environment variables always, only when your shell doesn't set them, or only on non-default slots
- check for required files (like `node_modules`) before starting, with your own message
- find stacks started outside the app by keywords in their command lines

The full reference is in [docs/configuration.md](docs/configuration.md), with a [JSON Schema](docs/worktree-stacks.schema.json) and [examples](examples).

> **Shared services.** Stacks of one repository usually share a local database, Redis and the like. Running alongside is great for comparing branches, but background workers may pick up each other's jobs, and a migration run by one stack changes the database for all of them.

## Files

| Path | Contents |
| --- | --- |
| `~/Library/Logs/WorktreeStacks/<worktree>-<id>.log` | Each stack's output (opens in Console) |
| `~/Library/Application Support/WorktreeStacks/stacks/` | One file per running stack |
| `~/Library/Application Support/WorktreeStacks/configs/` | Private configurations |
| `~/Library/Caches/WorktreeStacks/<worktree>-<id>/` | `{stateDir}` for each worktree |

## Command line

The app's executable has a few commands, useful for scripts and debugging:

```bash
WTS="/Applications/Worktree Stacks.app/Contents/MacOS/WorktreeStacks"   # or ~/Applications/…
"$WTS" --scan                 # print the worktrees, stacks and Claude sessions it sees
"$WTS" --stop ~/src/app-feat  # stop that worktree's stack
"$WTS" --run ~/src/app-feat --main ~/src/app --slot 1 --setup   # run a stack in the foreground
"$WTS" --help
```

## Troubleshooting

- **A tool isn't found** (`node`, `pnpm`, `uv`, …): Worktree Stacks reads `PATH` from your login shell when it starts. Make sure the tool works in a new Terminal window, then use **Settings → Reload Shell Environment**.
- **"port … is already in use"**: another process holds one of the slot's ports. The error names it. Stop it, or run alongside so a free slot is picked.
- **"… is missing. Start again with Full Setup."**: a `requires` check failed; start with **Full Setup**.
- **Stuck on "starting"**: the processes are up but not every port listens yet, or one process listens on a different port than configured. Check the log.
- **Open at login needs approval**: allow Worktree Stacks under **System Settings → General → Login Items**.

## Development

```
Sources/WorktreeStacks/
  App.swift           entry point, menu bar scene, command line
  Store.swift         state and actions behind the menu
  Views.swift         menu bar panel
  SettingsView.swift  Settings window
  Scanner.swift       finds worktrees, stacks, ports and Claude sessions; stopping
  Supervisor.swift    runs one stack (the --run mode)
  Config.swift        .worktree-stacks.json
  Shell.swift         login-shell environment, running commands
  Spawn.swift         posix_spawn with process groups
  Paths.swift         file locations
Resources/            Info.plist template, icon
scripts/              release.sh, make-icon.swift
examples/             example configurations
docs/                 configuration reference and JSON Schema
packaging/            Homebrew cask template
```

`./build.sh` builds `build/Worktree Stacks.app`; `./build.sh --install` also installs and opens it. To work in Xcode, open `Package.swift`.

### Releasing

Releases are signed with a Developer ID certificate and notarized, so they open without Gatekeeper warnings. You need a paid Apple Developer account.

1. Install your **Developer ID Application** certificate (Xcode → Settings → Accounts → Manage Certificates).
2. Store notary credentials once:
   ```bash
   xcrun notarytool store-credentials worktree-stacks \
     --apple-id you@example.com --team-id TEAMID --password <app-specific password>
   ```
3. Set the version in `VERSION`, add the changes to `CHANGELOG.md`, commit and tag (`git tag v2.0.0`).
4. Build the release:
   ```bash
   DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)" \
   NOTARY_PROFILE=worktree-stacks \
   BUNDLE_ID=com.yourname.worktree-stacks \
   scripts/release.sh
   ```
5. Upload `build/WorktreeStacks-<version>.dmg` to a GitHub release:
   ```bash
   gh release create v2.0.0 build/WorktreeStacks-2.0.0.dmg --notes-file CHANGELOG.md
   ```
6. Update the Homebrew cask: set `version` and `sha256` in [packaging/worktree-stacks.rb](packaging/worktree-stacks.rb), copy it to `Casks/worktree-stacks.rb` in [usmansaleem10/homebrew-tap](https://github.com/usmansaleem10/homebrew-tap) and push.

Keep `BUNDLE_ID` the same from release to release; settings are stored under it.

## License

[MIT](LICENSE)
