## Install

**macOS (Apple Silicon), with Homebrew**:

```bash
brew tap neicureuil/squirken https://github.com/neicureuil/squirken
brew install --cask squirken
```

The cask clears the quarantine flag for you, and `brew upgrade --cask squirken` follows new releases.

**macOS (Apple Silicon), by hand**: download `Squirken-{{VERSION}}-macos-arm64.zip`, unzip it and move `Squirken.app` to
`/Applications`. The app is signed ad hoc, not notarized, so macOS blocks its first launch. Clear the quarantine flag
once:

```bash
xattr -dr com.apple.quarantine /Applications/Squirken.app
```

**Windows**: download `Squirken-{{VERSION}}-windows-x64.zip` (or `Squirken-{{VERSION}}-windows-arm64.zip` on an Arm
machine), unzip it anywhere and run `squirken.exe` (keep the files next to it). The executable isn't signed, so
SmartScreen may ask you to confirm the first launch (*More info* → *Run anyway*).

**Linux (x64)**: download `Squirken-{{VERSION}}-linux-x64.zip`, unzip it anywhere and run `squirken/squirken` (keep the
files next to it). It needs GTK 3 and glibc 2.39 or later (Ubuntu 24.04, Debian 13, Fedora 40…).
