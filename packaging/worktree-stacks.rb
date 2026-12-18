# Homebrew cask template. Put it in a tap (e.g. github.com/<you>/homebrew-tap, Casks/worktree-stacks.rb),
# fill in the version, sha256 (from build/WorktreeStacks-<version>.dmg.sha256) and your GitHub user.
cask "worktree-stacks" do
  version "2.0.0"
  sha256 "REPLACE_WITH_SHA256"

  url "https://github.com/usmansaleem10/worktree-stacks/releases/download/v#{version}/WorktreeStacks-#{version}.dmg"
  name "Worktree Stacks"
  desc "Menu bar app that runs a local dev stack per git worktree, side by side"
  homepage "https://github.com/usmansaleem10/worktree-stacks"

  depends_on macos: ">= :sonoma"

  app "Worktree Stacks.app"

  zap trash: [
    "~/Library/Application Support/WorktreeStacks",
    "~/Library/Caches/WorktreeStacks",
    "~/Library/Logs/WorktreeStacks",
  ]
end
