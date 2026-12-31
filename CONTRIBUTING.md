# Contributing

There is no Xcode project and no package manager: two scripts call `swiftc` directly.

```sh
./build.sh               # universal app and all DMGs in dist/
./test.sh                # tests for this Mac's architecture
ARCH=x86_64 ./test.sh    # Intel tests; needs Rosetta on Apple Silicon
./test.sh /tmp/shots     # tests, plus PNG snapshots of each window
```

The tests use a private pasteboard and a temporary folder, so your own clipboard and history are untouched.

## Code

| File | Purpose |
| --- | --- |
| `Sources/ClipStore.swift` | Watches the pasteboard; stores, trims and restores items |
| `Sources/AppDelegate.swift` | Menu bar icon, panel, keyboard handling, global shortcut, pasting |
| `Sources/HistoryView.swift` | History panel |
| `Sources/OnboardingView.swift` | First-launch guide and its animation |
| `Sources/SettingsView.swift` | Settings window and shortcut recorder |
| `Sources/AppSettings.swift` | Saved preferences, shortcut model, open at login |
| `Sources/Updater.swift` | Checks GitHub Releases, verifies and installs updates |
| `Sources/AboutView.swift` | About window and update controls |
| `Resources/make-icon.swift` | Draws the app icon |
| `Tests/main.swift` | Tests and snapshots |

## Good to know

- **Polling.** macOS sends no notification when the pasteboard changes, so `ClipStore` compares
  `changeCount` every 0.4 seconds and reads the contents only when it differs.
- **Focus.** The history is a non-activating panel. The app you were typing in stays active, which is why
  the simulated ⌘V reaches it.
- **Shortcut.** It uses Carbon's `RegisterEventHotKey`, which needs no permission. Only pasting needs
  Accessibility.
- **Old name.** The bundle identifier and data folder still use "Copy Clipboard". Changing them would lose
  existing users' settings and history.

## Releasing

The updater relies on these, so keep them the same:

1. Raise `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist`.
2. Run `./build.sh` and the tests.
3. Publish a GitHub release tagged `v` plus the version, such as `v1.5`, with
   `Clipboard-Apple-Silicon.dmg` and `Clipboard-Intel.dmg` attached under exactly those names.

The updater checks the download against the SHA-256 digest GitHub publishes, then its signature, bundle
identifier and version.

## Pull requests

- Keep each one to a single change and explain why it is needed.
- Run `./test.sh`, and add a test when you change `ClipStore`.
- Support macOS 12: put newer APIs behind `#available`.
- For interface changes, include a screenshot.
- Global shortcuts and direct pasting have no automated tests, so try those by hand.
