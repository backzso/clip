<p align="center">
  <img src="images/icon.png" width="112" alt="Clip app icon">
</p>

<h1 align="center">Clip: a clipboard manager for Mac</h1>

<p align="center">
  Free and open source. Keeps a searchable history of the text, images, files and links you copy,<br>
  and pastes any of it back with one shortcut.
</p>

<p align="center">
  <a href="https://github.com/backzso/clip/releases/latest"><img src="https://img.shields.io/github/v/release/backzso/clip?label=download&color=FF7A1A" alt="Download the latest release"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-2C8C7C" alt="macOS 14 or later">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/backzso/clip?color=2C8C7C" alt="GPL-3.0 license"></a>
</p>

<p align="center">
  <img src="images/demo.gif" width="800" alt="Clip on a Mac: opening the clipboard history, finding a screenshot by the text in it, formatting JSON and pasting several entries at once">
</p>

<p align="center">
  <b><a href="https://github.com/backzso/clip/releases/latest">Download Clip for macOS</a></b>
</p>

Press ⇧⌘V, type a few letters of what you copied, press Return and Clip pastes it into the app you were using.

## What it does

### Finds screenshots by the text in them

Copy a screenshot of an error, a receipt or a slide. Later, type a word you remember from it and Clip finds the picture. You can copy the text out of it too. Clip reads the text on your Mac with Apple's Vision, so the picture never leaves it.

<img src="images/text-in-images.png" width="720" alt="Searching the clipboard history for 'refused' finds a screenshot of a connection error and shows the text read from it">

### Formats JSON, Base64, URLs and Unix times

Copy some JSON and the preview offers Format JSON. Copy a Unix time and it offers the date. You see the result first, then press Return to paste it or ⌘Return to copy it.

<img src="images/transforms.png" width="720" alt="Clip showing copied JSON formatted, with buttons to paste or copy the result">

### Comes in five themes

System, Full Dark, Cyberpunk, Green Rain and Aubergine, each with its own icons, and a background opacity setting.

<img src="images/themes.png" width="800" alt="The Cyberpunk, Green Rain, Aubergine and Full Dark themes of Clip">

### And the rest

- Keeps text, images, files and links, each with a preview. Click a picture to see it large
- Searches as you type, ignoring case and accents: "sifre" finds "Şifre"
- Filters by kind: text, images, files or links
- Pins the entries you use often, so they stay at the top
- Pastes several entries at once: select them with ⌘-click or ⇧↑ ⇧↓ and they are pasted in order, one per line (files are pasted as files)
- Pastes with the original formatting or as plain text
- Works with any keyboard layout, including Turkish F and Dvorak
- Keeps history for as long as you choose (1 day to 1 year) and as many entries (500 to 10,000)
- Opens in under 50 ms, searches 10,000 entries as you type and uses no CPU while idle
- Speaks English and Turkish

## Clip and the clipboard history in Spotlight

Recent versions of macOS have a basic clipboard history in Spotlight. This is how the two differ, as of December 2026:

| | Spotlight | Clip |
| --- | --- | --- |
| Shortcut | ⌘Space, then ⌘4 | ⇧⌘V, or your own |
| Keeps history for | up to 7 days | up to 1 year |
| Pinned entries | No | Yes |
| Pasting several entries at once | No | Yes |
| Leaving out apps you choose | No | Yes |
| JSON, Base64 and URL tools | No | Yes |
| Themes | No | Five |

## Install

Download the DMG from the [latest release](https://github.com/backzso/clip/releases/latest), open it and drag Clip into Applications. The app is signed and notarized by Apple.

You can also [build Clip from source](#build-from-source).

Clip needs macOS 14 Sonoma or later. It is a universal app for Apple silicon and Intel Macs.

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

## Privacy

- History stays on your Mac in `~/Library/Application Support/Clip`, readable only by your user account.
- Clip makes no network connections. Links are not previewed online. "Check for Updates" only opens the releases page in your browser.
- Copies that apps mark as concealed or transient, as password managers do, are skipped without being read.
- Copies from apps you exclude are skipped too. Keychain Access, Passwords, 1Password, Bitwarden and Kaspersky Password Manager are excluded from the start.
- Delete an entry with ⌘⌫ or clear the whole history in Settings.

## Why Clip asks for permission to control apps

To paste into the app you were using, Clip presses ⌘V for you. macOS allows that only with your permission, which it lists in System Settings > Privacy & Security under a name that depends on the version: Accessibility up to macOS 26, Device Control and Data Access in 27.0 to 27.2 and System & App Protection Override since 27.3.

macOS 27.3 warns that such an app can control your Mac. Clip uses the permission only to press ⌘V. You can click Choose Apps and allow only the apps you paste into: Clip then asks about each new app the first time you paste there. The setup guide, which opens on first launch and from Settings > General, walks you through it step by step.

Without the permission Clip still works: choosing an entry copies it and you press ⌘V yourself. You can also turn automatic pasting off in Settings.

## Questions

**How do I see my clipboard history on a Mac?**
Install Clip and press ⇧⌘V. Everything you copy from then on is in the list. What you copied before installing it isn't, because macOS keeps only the last copy.

**Does Clip save my passwords?**
Password managers mark what they copy as private and Clip skips it. It also ignores the common password managers by name, and you can add any other app in Settings > Privacy.

**Does it send anything anywhere?**
No. Clip has no account and makes no network connections.

**Does it work with macOS Sonoma, Sequoia and Tahoe?**
Yes, with macOS 14 Sonoma and everything after it, on Apple silicon and Intel.

**Is it free?**
Yes, and the source is here.

Something missing or broken? [Open an issue](https://github.com/backzso/clip/issues).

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
