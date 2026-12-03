# Homebrew cask for Squirken, tapped straight from this repository:
#
#   brew tap neicureuil/squirken https://github.com/neicureuil/squirken
#   brew install --cask squirken
#
# `version` and `sha256` are rewritten by .github/workflows/cask.yml each time a release is published.
cask "squirken" do
  version "0.0.4"
  sha256 "328fac933e707838661938ce774cec1c557038fb3cb14cb35924a5e15c73af8f"

  url "https://github.com/neicureuil/squirken/releases/download/v#{version}/Squirken-#{version}-macos-arm64.zip"
  name "Squirken"
  desc "Graph-first Git client"
  homepage "https://github.com/neicureuil/squirken"

  livecheck do
    url :url
    strategy :github_latest
  end

  # The app replaces itself in place (Settings › General › Updates).
  auto_updates true

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Squirken.app"

  # Signed ad hoc, not notarized: without this, Gatekeeper refuses the first launch.
  postflight_steps do
    run "/usr/bin/xattr",
        args:           ["-dr", "com.apple.quarantine", "{{appdir}}/Squirken.app"],
        writable_paths: ["Squirken.app"],
        writable_base:  :appdir
  end

  # The keychain items (tokens, passphrases) stay: remove them in Keychain Access if needed.
  zap trash: [
    "~/Library/Application Support/fr.neicureuil.squirken",
    "~/Library/Caches/fr.neicureuil.squirken",
    "~/Library/Preferences/fr.neicureuil.squirken.plist",
    "~/Library/Saved Application State/fr.neicureuil.squirken.savedState",
  ]
end
