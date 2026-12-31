<p align="center"><img src="docs/images/icon.png" width="112" alt="Clipboard icon"></p>
<h1 align="center">Clipboard</h1>
<p align="center">Clipboard history for the Mac, like <kbd>Win</kbd> + <kbd>V</kbd> on Windows.<br>
Native Swift, for Intel and Apple Silicon.</p>

<p align="center"><img src="docs/images/demo.gif" width="600" alt="Copy some text, press Option Command V, click an item and it is pasted"></p>

macOS remembers only the last thing you copied. Clipboard keeps all of it: press
<kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>V</kbd>, pick an item, and it is pasted into the app you were using.

## Features

- Saves text (with formatting), images and files as you copy them
- Search, pin, delete, and clear everything except pinned items
- Works from the keyboard or with a click
- Shows in the menu bar whether it is active or paused, with a tick on every copy
- History survives a restart
- Skips items that password managers mark as private
- Updates itself from GitHub when you ask it to
- No account, analytics or third-party dependencies

<p align="center">
<img src="docs/images/history.png" width="300" alt="The history panel with text, an image and files">
&nbsp;&nbsp;
<img src="docs/images/settings.png" width="330" alt="The settings window">
</p>

## Install

| Your Mac | Download |
| --- | --- |
| **Apple Silicon** (M1 or newer) | [Clipboard-Apple-Silicon.dmg](https://github.com/eyesreader/clipboard-mac/releases/latest/download/Clipboard-Apple-Silicon.dmg) |
| **Intel** | [Clipboard-Intel.dmg](https://github.com/eyesreader/clipboard-mac/releases/latest/download/Clipboard-Intel.dmg) |

Not sure which? Open **Apple menu → About This Mac**. "Chip: Apple…" means Apple Silicon;
"Processor: Intel…" means Intel. Clipboard needs macOS 12 or later.

1. Open the DMG and drag **Clipboard** to **Applications**.
2. Open it from Applications. It isn't signed with an Apple Developer ID, so macOS blocks the first launch.
3. Go to **System Settings → Privacy & Security**, scroll down and choose **Open Anyway**. On macOS 12,
   right-click the app and choose **Open** instead. You only do this once per version.

A short guide then shows how it works and asks whether to open it when your Mac starts.

### Update

Right-click the menu bar icon and choose **Check for Updates…**, then **Update Now**. Clipboard downloads
the new version, replaces itself and reopens. Your history and settings are kept, but macOS asks you to
allow direct paste again. Versions before 1.4 don't have this, so download the DMG once more.

### Build it yourself

With Xcode or its Command Line Tools (`xcode-select --install`):

```sh
git clone https://github.com/eyesreader/clipboard-mac.git
cd clipboard-mac
./build.sh
open dist/Clipboard.dmg
```

### Permission

Pasting for you requires **Accessibility** permission, because the app presses <kbd>⌘</kbd> <kbd>V</kbd>
on your behalf. It is optional: without it, picking an item copies it and you paste it yourself.

## Use

| Action | How |
| --- | --- |
| Open or close the history | <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>V</kbd>, or click the menu bar icon |
| Search | Start typing |
| Choose an item | <kbd>↑</kbd> <kbd>↓</kbd> then <kbd>Return</kbd>, or click it |
| Paste without formatting | <kbd>⇧</kbd> <kbd>Return</kbd> |
| Close | <kbd>Esc</kbd> |
| Settings, updates, pause, quit | Right-click the menu bar icon |

The menu bar icon has a green dot while copies are being saved and an orange dot while paused.

> **Finder:** <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>V</kbd> normally moves copied files in Finder. While Clipboard is
> running it opens the history instead. You can choose another shortcut in Settings.

## Settings

| Setting | Options | Default |
| --- | --- | --- |
| Open automatically when the Mac starts | On, off (macOS 13+) | Asked on first launch |
| Shortcut | Any key with ⌘, ⌥ or ⌃ | ⌥⌘V |
| Open history | Near the pointer, center of the screen | Near the pointer |
| Maximum items | 25, 50, 100, 200, 500, 1000 | 100 |
| Delete items after | Never, 1, 7 or 30 days | 7 days |
| Save images, save files | On, off | On |
| Paste directly when I pick an item | On, off | On |
| Always paste without formatting | On, off | Off |
| Show the number of items | On, off | Off |
| Play a sound when something is copied | On, off | Off |

Pinned items are never removed automatically and don't count toward the maximum.

## Privacy

History stays on your Mac, in `~/Library/Application Support/Copy Clipboard` (the app's original name).
Only your user account can read the files, but they are **not encrypted**.

Clipboard goes online only when you check for updates, and then only to GitHub. Nothing you copy is sent.

Items marked concealed or transient, following the [nspasteboard.org](http://nspasteboard.org) convention,
are never saved. An app that doesn't mark its passwords will have them recorded, so use
**Pause Recording** when copying something sensitive from one.

## Troubleshooting

- **Picking an item doesn't paste it.** Open Settings and choose **Allow…** under Pasting, then switch
  Clipboard on in the list. This is needed again after each update, because macOS treats every unsigned
  build as a different app. If it still doesn't work, run
  `tccutil reset Accessibility local.copyclipboard.app` and choose **Allow…** again.
- **The shortcut does nothing.** Another app may be using it. Right-click the menu bar icon to check, then
  choose a different one in Settings.
- **Something wasn't saved.** Check for the orange paused dot. Text over 5 MB is skipped.

## Uninstall

Turn off opening at login in Settings, quit the app, and move it to the Trash. To delete your history and
settings as well:

```sh
rm -r ~/Library/Application\ Support/Copy\ Clipboard
defaults delete local.copyclipboard.app
```

## Contributing

Bug reports and pull requests are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) covers the code and tests.

## License

[MIT](LICENSE)
