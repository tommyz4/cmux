# cmux Plus

cmux Plus is a personal fork of [cmux](https://github.com/manaflow-ai/cmux). It ships features that are
not yet in upstream cmux and leaves out upstream's hosted services. It is built from this repository
(`tommyz4/cmux`) and installed from the [`tommyz4/cmux-plus`](https://github.com/tommyz4/homebrew-cmux-plus)
Homebrew tap.

## Install and update

```sh
brew install --cask tommyz4/cmux-plus/cmux-plus
```

cmux Plus checks this repository's GitHub releases at launch and every few hours. When a newer
`plus-v<version>` release exists, an **Update Available** pill appears in the sidebar footer. Click it,
or choose **Check for Updates**, then **Upgrade**: cmux Plus opens a new workspace and runs

```sh
brew upgrade --cask tommyz4/cmux-plus/cmux-plus
```

Relaunch cmux Plus when Homebrew finishes. The app is ad-hoc signed and not notarized; the cask removes
the quarantine flag so Gatekeeper lets it open.

cmux Plus runs beside upstream cmux without sharing state: bundle id `com.cmuxterm.app.debug.plus`,
socket `/tmp/cmux-debug-plus.sock`, and the CLI is linked as `cmux-plus`.

## What's different from upstream cmux

Added:

- **Snippets**: reusable text you insert from the Snippets sidebar tab, the terminal's right-click
  **Snippets** menu or the Command Palette. Add, edit and remove them in **Settings > Snippets**; they are
  saved as `type: "text"` actions in `~/.config/cmux/cmux.json`.

Removed or changed:

- **No cmux Cloud**: Cloud Machines, the Cloud welcome window, Cloud Diagnostics and Cloud sign-in are
  hidden. Settings has no Account, Cloud or Devices section.
- **No paid plans**: every "Upgrade to cmux Pro" prompt, badge and command is hidden.
- **Updates** come from this repository's releases through Homebrew, not upstream's Sparkle feed.
- **Help links**: Changelog opens this repository's releases, GitHub and GitHub Issues open this
  repository, and Discord is removed.
- **Send Feedback** (Help menu, sidebar, shortcut, `cmux feedback`) opens a new issue here instead of
  sending feedback to cmux.com.

Everything else (docs at [cmux.com/docs](https://cmux.com/docs), the CLI, shortcuts, configuration)
matches upstream cmux at the version a release is built from.

## Release notes

Each release on the [releases page](https://github.com/tommyz4/cmux/releases) is tagged
`plus-v<upstream version>-plus.<n>` and lists what it adds on top of that upstream version.

## For maintainers

All fork-only behavior checks one switch, `CmuxPlusBuild.isActive`
(`Packages/macOS/CmuxFoundation/Sources/CmuxFoundation/CmuxPlus/CmuxPlusBuild.swift`). It is true for the
`com.cmuxterm.app.debug.plus` bundle id, when `CMUX_BUNDLE_ID` names that id (the CLI inside cmux Plus
terminals), or when `CMUX_PLUS_BUILD=1` is set (tagged dogfood builds; the tap's build script also sets it). Keeping every fork patch behind that one check keeps upstream merges small.

To release:

1. `scripts/merge-main.sh` on the snippets branch, then fast-forward `main`.
2. `scripts/build-cmux-plus.sh <checkout> <version>` from the tap. The version must look like `0.66.0-plus.1`;
   the script writes it into the app's `CmuxPlusVersion` Info.plist key.
3. `gh release create plus-v<version> <dmg> --repo tommyz4/cmux --target <sha> --latest=false` with notes
   listing the fork changes, then commit and push the cask.
