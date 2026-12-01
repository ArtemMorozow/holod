# Holod

**English** · [Русский](README.ru.md)

A native window switcher for Apple Silicon Macs. Holod uses the Accessibility API to list windows and lets you switch directly to a specific window.

## Install on macOS

Requires Apple Silicon and macOS 26 or later.

1. Download `holod-<version>-macos-arm64.dmg` from the **Assets** section of the latest release. Open the disk image and drag **Holod** to **Applications**. [Download Holod](https://github.com/ArtemMorozow/holod/releases/latest)
2. Open Holod from Applications. On first launch, click **Open System Settings**. Under **Privacy & Security → Accessibility**, turn on access for Holod. If it is missing from the list, click **+** and select `/Applications/Holod.app`.
3. Open Holod again. Press a shortcut such as `⌃⌥K`, or quickly press and release the same key twice, for example `⌘ → ⌘`. Click **Save Shortcut**. Click **Skip** to keep the default double-tap of `Option`.
4. To launch Holod when you log in to macOS, click **Start at Login**. Click **Not Now** to dismiss the prompt. You can enable **Start at Login** later from the snowflake menu.
5. A snowflake with an **H** appears in the menu bar. Open the panel with your shortcut or choose **Search Windows**. To quit, choose **Quit Holod** from the snowflake menu or press `⌘Q` in the search panel.

If macOS blocks an ad hoc-signed build, try opening it once, then go to **System Settings → Privacy & Security**. If **Open Anyway** is available and you trust the source, click it. [Apple Support](https://support.apple.com/en-us/102445)

## Update

While Holod is running, Sparkle periodically checks stable GitHub releases. When a newer version is available, choose to install and relaunch or postpone. To check now, choose **Check for Updates…** from the snowflake menu.

For older copies without this menu item (including the published 0.1.6), install the first update-enabled release once from its DMG. To test your current checkout on this Mac, run:

```sh
./packaging/macos/install-local.swift
```

The script builds and verifies the app before quitting Holod, replaces `/Applications/Holod.app`, and launches the new copy. It requires write access to Applications. The script selects the sole valid Apple Development identity. If several are available, set `HOLOD_SIGN_IDENTITY` to the desired fingerprint. Switching from ad hoc signing may require granting Accessibility once more. Use the same signing identity for subsequent local installs. For continuity between public releases, sign them with Developer ID from the same team.

## Build

You need stable Rust with support for the 2024 edition and the Xcode command line tools (`xcode-select --install`).

```sh
./packaging/macos/build.sh
```

The script uses the version from `Cargo.toml` and creates `dist/Holod.app` and `dist/holod-<version>-macos-arm64.dmg`. It signs the app with a local ad hoc signature. Apple provides Developer ID signing and notarization for distributing downloadable builds. [Apple's packaging documentation](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution)

To build the binary for use from a terminal, run the following command.

```sh
cargo build --release --locked
```

## Publish a GitHub release

When you push a `vX.Y.Z` tag, GitHub Actions uses an Apple Silicon `macos-26` runner to build `Holod.app`, package it in a DMG, and publish the disk image under the release's **Assets**. The tag version must match the `holod` package version in `Cargo.toml` and `Cargo.lock`. Standard GitHub-hosted runners are free for public repositories. [GitHub-hosted runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners#standard-github-hosted-runners-for-public-repositories)

Merge the version bump into `main` before creating the tag. Only the repository owner can push a version tag, and GitHub prevents moving or deleting it once created. Fetch `main` and verify that it contains the intended version before tagging it. For example, to publish version 0.1.7, use these commands.

```sh
git fetch origin main
git tag -a v0.1.7 -m "Holod 0.1.7" origin/main
git push origin refs/tags/v0.1.7
```

Every release also publishes a signed `appcast.xml` with the DMG. Set the Actions secret `HOLOD_SPARKLE_PRIVATE_KEY` to the Sparkle private key matching `SUPublicEDKey` in `packaging/macos/Info.plist`. The maintainer's Keychain account is `io.github.artemmorozow.holod`. Keep that key across releases. Sparkle verifies both the feed and the update before installation.

Public releases require Developer ID signing and notarization. Add these values under **Settings → Secrets and variables → Actions**.

| Name | Type | Value |
| --- | --- | --- |
| `HOLOD_RELEASE_TEAM_ID` | Variable | Apple Developer Team ID for Holod releases |
| `HOLOD_SIGN_IDENTITY` | Variable | Developer ID Application certificate name or SHA-1 fingerprint |
| `HOLOD_SIGN_P12_BASE64` | Secret | Base64-encoded `.p12` certificate with its private key |
| `HOLOD_SIGN_P12_PASSWORD` | Secret | `.p12` export password |
| `HOLOD_NOTARY_KEY` | Secret | Full contents of the Apple team API key `.p8` file |
| `HOLOD_NOTARY_KEY_ID` | Secret | API key ID |
| `HOLOD_NOTARY_ISSUER_ID` | Secret | API key issuer ID |

With these settings, GitHub Actions uploads the signed DMG to Apple's notarization service and staples the notarization ticket to the disk image before publishing it. [Developer ID](https://developer.apple.com/developer-id/) · [Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

## macOS permissions

To run Holod from a terminal, grant your terminal app access in **System Settings → Privacy & Security → Accessibility**, then quit and reopen the terminal app. If macOS lists the binary itself, add `target/release/holod`. Holod uses this permission to list and switch windows and detect double taps. [Apple's Accessibility instructions](https://support.apple.com/guide/mac-help/mh43185/mac)

## CLI

```sh
./target/release/holod list
./target/release/holod focus '<id from the first column>'
```

`list` prints three tab-separated columns for the ID, app, and title. Use a fresh ID. It can change when a window is renamed, moved, or resized, when the app restarts, or when the binary is rebuilt. If several windows from the same app have identical accessible metadata, the list shows distinct IDs with numeric suffixes, and `focus` reports an ambiguity. Move one of the windows and refresh the list.

The list includes standard windows and dialogs that apps expose through Accessibility. Holod skips system windows, utility panels, and apps that time out. Run the CLI with `RUST_LOG=debug` for diagnostics.

## Search panel

```sh
./target/release/holod gui
```

The panel uses Liquid Glass and requires macOS 26 or later. Running Holod without arguments also starts the search interface. The process runs without a Dock icon. By default, quickly press and release either `Option` key twice to open the panel. Repeat the shortcut to hide it.

To reassign the shortcut, choose **Change Shortcut…** from the snowflake menu, press the new keys, and click **Save Shortcut**. **Use Double Option** restores the double-tap of `Option`. Holod keeps your shortcut between launches.

You can double-tap `Command`, `Option`, `Control`, `Shift`, or a regular key. A regular key still works in the active app. In the shortcut dialog, `Esc`, `Return`, and `Tab` control the dialog.

When the panel opens, the previously used window is selected. Recent windows appear higher in the list, and the current window is last. Holod tracks switches since launch, including switches between windows of the same app. The compact rows fit about ten results at once.

Type part of a window title or app name. Results stay ordered by recency. Press `↑` or `↓` to change the selection, then press `Enter` or double-click to switch to the window. Press `Esc` or focus another window to dismiss the panel. To stop the process, press `Ctrl+C` in the terminal where you started it.

Search recognizes queries typed with an English keyboard layout in place of a Russian one and vice versa. For example, `мы-сщву` and `мы-сжву` both find VS Code. If there are no exact matches, search allows one mistyped key after converting the layout for queries of five or more letters.

Press `⌘W` in the panel to close the selected window. The panel selects a neighboring result while search retains focus. If the app asks for confirmation, complete the action in its dialog.

## Spaces

When switching windows, macOS can move to a Space where the app already has a window. Turn on **When switching to an application, switch to a Space with open windows for the application** under **System Settings → Desktop & Dock → Mission Control**. The public APIs offer no way to address an arbitrary Space by ID. If macOS leaves focus on the current window, move to the target Space and try again. [Apple's Spaces guide](https://support.apple.com/guide/mac-help/work-in-multiple-spaces-mh14112/mac)

## Manual testing

1. Open two VS Code windows with different titles and confirm that `list` gives each one its own ID.
2. Run `focus` for each window in turn. Repeat with a minimized window, a window from another app, and a window on another regular Space.
3. Close a window and run `focus` again with its old ID. Check for an error message and a nonzero exit code.
4. Run `list` from a process without Accessibility access and check for the permission instructions.
5. Run `gui` and double-tap `Option` in another app. Start typing while the list loads. Confirm that search captures the first character, the arrow keys change the selection, `Enter` switches to the selected window, and `Esc` dismisses the panel. Reopen the panel and check that clicking another window or switching with `⌘Tab` also dismisses it. Verify that holding `Option` or pressing `Option+←` leaves the panel closed.
6. After launching Holod, manually switch between two windows of the same app and a window from a different app. Open the panel. Check that the previous window is selected at the top and that filtering preserves the order. Press `Enter`, then reopen the panel and verify that the window you switched away from is now first.
7. Open the panel, type part of a title shared by two test windows, and select one. Press `⌘W` and check that only the selected window closes and that the query and panel stay open. Repeat with a window that asks you to confirm whether to save changes.
8. Open Holod from one VS Code window and select a second VS Code window. Check that the panel closes and keyboard input immediately goes to the second window. Repeat in the opposite direction and then switch to a window from another app.
9. On first launch after granting Accessibility access, click **Skip** and test the double-tap of `Option`. Restart Holod and make sure the dialog stays closed.
10. Open **Change Shortcut…**, press `⌃⌥K`, check the key display, and save the shortcut. Verify that it shows and hides the panel from another app and still works after a restart. Open the dialog again, press a different shortcut, and click **Cancel**. Confirm that `⌃⌥K` still works. Then restore the double-tap of `Option` with **Use Double Option**.
11. Record `⌘ → ⌘` in **Change Shortcut…** and verify that two quick taps show and hide the panel. A single tap, holding `Command`, and pressing `⌘C` should leave the panel closed. Repeat the test with a double-tap of a regular key.
12. Open VS Code and enter `vs-code`, `мы-сщву`, and `мы-сжву` in the search panel. Each query should show VS Code windows. Open a window titled «Документ» and verify that the query `ljrevtyn` finds it.
13. Launch the installed Holod with fresh settings and click **Not Now** in the login prompt. Restart the app and confirm that the prompt stays closed. Enable **Start at Login** from the snowflake menu and check that Holod appears in macOS Login Items. If macOS asks for confirmation, complete it in System Settings. Log out and back in to verify that Holod starts.
14. Repeat with fresh settings and choose **Start at Login** on first launch. A checkmark should appear next to **Start at Login** once it is enabled. Remove Holod from Login Items in System Settings and check that the menu item lets you enable it again.

## Contributing and license

To report a bug or suggest a feature, use [GitHub Issues](https://github.com/ArtemMorozow/holod/issues). For window-switching bugs, include your macOS version, Holod version, and steps to reproduce. To propose changes, open a pull request.

When updating the README, keep [the Russian version](README.ru.md) in sync in the same change.

Holod is available under the [MIT license](LICENSE).
