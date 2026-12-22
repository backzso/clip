# Clip

Clip keeps a history of what you copy on your Mac (text, images, files and links) and pastes any of it back with one shortcut.

Press ⇧⌘V, type a few letters of what you copied, press Return and Clip pastes it into the app you were using.

## Why

The clipboard history built into recent versions of macOS is basic: it has no pinning and no shortcut of its own. Many clipboard managers keep text only, need an account or a subscription, or send your data to a server. Clip keeps images and files too, never leaves your Mac and is free and open source.

## Features

- Text, images, files and links, each with a preview. Click a picture to see it large
- Search as you type, ignoring case and accents: "sifre" finds "Şifre"
- Filter by kind: text, images, files or links
- Pin the entries you use often; pinned entries stay at the top. Right-click a row for every action, or click the pin at its edge
- Finds images by the text in them: Clip reads it on your Mac with Apple's Vision, in a short-lived helper so the app stays small
- Paste several entries at once: select them with ⌘-click or ⇧↑ ⇧↓ and they are pasted in order, one per line (files are pasted as files)
- Developer actions: format or minify JSON, decode or encode Base64 and URLs, turn a Unix time into a date. The ones that fit the text are buttons in the preview and all are under Transform in the ⌘K menu. Check the result, then press Return to paste it
- Five themes (System, Full Dark, Cyberpunk, Green Rain and Aubergine) and a background opacity setting
- Paste the original with its formatting or paste plain text
- Works with any keyboard layout, including Turkish F and Dvorak
- You choose how long history is kept (1 day to 1 year) and how many entries (500 to 10,000)
- Fast: opens in under 50 ms, searches 10,000 entries as you type and uses no CPU while idle
- English and Turkish

## Privacy

- History stays on your Mac in `~/Library/Application Support/Clip`, readable only by your user account.
- Clip makes no network connections. Links are not previewed online. "Check for Updates" only opens the releases page in your browser.
- Copies that apps mark as concealed or transient, as password managers do, are skipped without being read.
- Copies from apps you exclude are skipped too. Keychain Access, Passwords, 1Password, Bitwarden and Kaspersky Password Manager are excluded from the start.
- Delete an entry with ⌘⌫ or clear the whole history in Settings.

## Install

Download the DMG from the [latest release](https://github.com/backzso/clip/releases/latest), open it and drag Clip into Applications. The app is signed and notarized by Apple.

You can also [build Clip from source](#build-from-source).

Clip needs macOS 14 Sonoma or later. It is a universal app for Apple silicon and Intel Macs.

## Why Clip asks for permission to control apps

To paste into the app you were using, Clip presses ⌘V for you. macOS allows that only with your permission, which it lists in System Settings > Privacy & Security under a name that depends on the version: Accessibility up to macOS 26, Device Control and Data Access in 27.0 to 27.2 and System & App Protection Override since 27.3.

macOS 27.3 warns that such an app can control your Mac. Clip uses the permission only to press ⌘V. You can click Choose Apps and allow only the apps you paste into: Clip then asks about each new app the first time you paste there. The setup guide, which opens on first launch and from Settings > General, walks you through it step by step.

Without the permission Clip still works: choosing an entry copies it and you press ⌘V yourself. You can also turn automatic pasting off in Settings.

## Shortcuts

| Keys | Action |
| --- | --- |
| ⇧⌘V | Open or close the history (you can change it in Settings) |
| ↑ ↓ | Move the selection |
| ⇧↑ ⇧↓ or ⌘-click | Select several entries to paste together |
| Return or double-click | Paste |
| ⇧Return | Paste as plain text |
| ⌘Return | Copy without pasting |
| ⌘1 to ⌘9 | Paste one of the first nine entries |
| ⌘P | Pin or unpin |
| ⌘⌫ | Delete |
| ⌘Y | Show the selected image large |
| ⌘K | More actions |
| ⌘T | Next kind filter |
| ⌘, or the gear in the footer | Settings |
| Esc | Clear the search, then close |

## Build from source

Clip is a Swift package with no dependencies beyond Apple's frameworks. It needs Swift 5.10 or later and is built and tested with Xcode 27.3.

```sh
git clone https://github.com/backzso/clip.git
cd clip
swift test
scripts/build-app.sh release
open build/Clip.app
```

The app is signed ad hoc unless you set `CLIP_SIGN_IDENTITY` (see `scripts/build-app.sh`). `scripts/release.sh` builds the universal, notarized DMG.

The Aubergine theme uses the Ubuntu fonts when they are bundled. `scripts/fetch-fonts.sh` downloads them into `Resources/Fonts`, and the build scripts include that folder. The fonts are under the Ubuntu Font Licence 1.0, which comes with them as `UFL.txt`. Without them the theme uses the system fonts.

## License

Clip is free software under the GNU General Public License version 3. See [LICENSE](LICENSE).
