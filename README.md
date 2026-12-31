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
- No network access, account, analytics or third-party dependencies

<p align="center">
<img src="docs/images/history.png" width="300" alt="The history panel with text, an image and files">
&nbsp;&nbsp;
<img src="docs/images/settings.png" width="330" alt="The settings window">
</p>

## Install

You need macOS 12 or later to run it, and Xcode or its Command Line Tools to build it
(`xcode-select --install`).

```sh
git clone https://github.com/eyesreader/clipboard-mac.git
cd clipboard-mac
./build.sh
open "dist/Clipboard.dmg"
```

Drag **Clipboard** to **Applications** and open it from there. A short guide shows how it works and
asks whether to open it when your Mac starts.

**Copying the app to another Mac?** It isn't signed with an Apple Developer ID, so macOS may block the
first launch. Go to **System Settings → Privacy & Security** and choose **Open Anyway**.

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
| Settings, pause, quit | Right-click the menu bar icon |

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
| Delete items after | Never, 1, 7 or 30 days | Never |
| Save images, save files | On, off | On |
| Paste directly when I pick an item | On, off | On |
| Always paste without formatting | On, off | Off |
| Show the number of items | On, off | Off |
| Play a sound when something is copied | On, off | Off |

Pinned items are never removed automatically and don't count toward the maximum.

## Privacy

History stays on your Mac, in `~/Library/Application Support/Copy Clipboard` (the app's original name).
Only your user account can read the files, but they are **not encrypted**.

Items marked concealed or transient, following the [nspasteboard.org](http://nspasteboard.org) convention,
are never saved. An app that doesn't mark its passwords will have them recorded, so use
**Pause Recording** when copying something sensitive from one.

## Troubleshooting

- **Picking an item doesn't paste it.** Check that Clipboard is allowed under **Privacy & Security →
  Accessibility**. After rebuilding or updating, remove the old entry with **−** and allow it again:
  macOS treats each unsigned build as a different app.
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
