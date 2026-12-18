# Homebrew cask, published in github.com/usmansaleem10/homebrew-tap as Casks/worktree-stacks.rb.
# For a new release: set version and sha256 (from build/WorktreeStacks-<version>.dmg.sha256),
# then copy this file to the tap.
cask "worktree-stacks" do
  version "2.0.0"
  sha256 "ca7e1723792fab84864f46066d433510eae3d9e06cbf0b21f7a349a2d4e2ab94"

  url "https://github.com/usmansaleem10/worktree-stacks/releases/download/v#{version}/WorktreeStacks-#{version}.dmg"
  name "Worktree Stacks"
  desc "Menu bar app that runs a local dev stack per git worktree, side by side"
  homepage "https://github.com/usmansaleem10/worktree-stacks"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sonoma

  app "Worktree Stacks.app"

  # Quits the menu bar app only; running stacks are separate processes and keep running.
  uninstall quit: "com.usmansaleem10.worktree-stacks"

  zap trash: [
    "~/Library/Application Support/WorktreeStacks",
    "~/Library/Caches/WorktreeStacks",
    "~/Library/Logs/WorktreeStacks",
    "~/Library/Preferences/com.usmansaleem10.worktree-stacks.plist",
  ]
end
