<h1 align="center">
  <img src="media/icon.svg" alt="" width="128"><br>
  Vassago
</h1>

<p align="center">
  <a href="https://github.com/quyennguyenvu/vassago/releases"><img src="https://img.shields.io/github/v/release/quyennguyenvu/vassago?label=release&color=E8590C" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/platform-macOS%2013%2B-1A1F28" alt="Platform: macOS 13 and newer">
  <img src="https://img.shields.io/badge/telemetry-none-2F9E44" alt="No telemetry">
</p>

A clipboard history for macOS. Copy several things in one place, then paste each of them somewhere else without going back for the next one. A hotkey opens the history at the mouse pointer, and one more key pastes the item you pick. The idea comes from Ditto on Windows. Swift, no dependencies, local only: no account, no telemetry.

<p align="center">
  <img src="media/panel.png" alt="The Vassago panel with the history switch, limits, hotkey and history" width="320">
</p>

## Why Vassago

**Copy many, then paste many.** Copy several things in a row, then paste the first with ⌃⌘V (Control + Command + V) and its digit, and each of the rest by pressing ⌃⌘V twice. No switching back for the next one.

<p align="center">
  <img src="media/list.png" alt="The Vassago list open at the pointer: numbered text clips, an image with its thumbnail and a file with its icon" width="360">
  <img src="media/paste-next.png" alt="The list after pasting clip 3 and then the next one with a double press: a tick marks ORD-58213, the clip pasted last" width="360">
</p>

**The list never takes your cursor.** It is an ordinary macOS menu, so the app you are pasting into keeps the keyboard focus and the paste lands where you were typing.

**Text, images and files.** Text keeps its formatting, or pastes without it when you hold Option. Screenshots show a thumbnail, copied files show their Finder icon and paste as files. The history survives a restart.

**Find an old clip in a few keys.** Press `/` in the open list and type: the list narrows as you go, ignoring case and accents, so `don hang` finds `Đơn hàng`.

<p align="center">
  <img src="media/list-search.png" alt="The list after typing / don hang, narrowed to the one clip that starts with Đơn hàng" width="400">
</p>

**It skips secrets.** Anything a password manager marks as concealed, as KeePassXC and 1Password do, is never recorded.

**Copy a secret without recording it.** For a password shown on a page or a token in a terminal, press ⇧⌘C (Shift + Command + C) in place of ⌘C. It pastes with ⌘V as usual, but it never enters the history and is never written to disk. The menu bar item turns into a crossed-out eye for 5 seconds, and nothing you copy while it shows is recorded.

<p align="center">
  <img src="media/copy-private.png" alt="The menu bar during a private copy: Vassago's item shows a crossed-out eye" width="160">
</p>

**The clipboard does not have to hold it forever.** Vassago can empty the macOS clipboard once it has held the same thing for a few minutes, while the clip stays in your list.

**It tells you when it cannot work, and why.** A small yellow sign on the menu bar item means a permission is missing, and the list and the panel say which one and take you to it.

<p align="center">
  <img src="media/warning-icon.png" alt="Vassago's menu bar item with a small yellow warning sign" width="50">
  <img src="media/warning.png" alt="The list with Accessibility missing: its first row, Grant Accessibility to paste directly, takes you to the setting" width="360">
</p>

**A problem report you can read before you send it.** One page shows what Vassago did and what is true right now, and copies as plain text. It never holds anything you copied.

<p align="center">
  <img src="media/diagnostics.png" alt="Vassago's Diagnostics page: the permissions, hotkeys and history at a glance, then each copy it recorded, by type and size only" width="320">
</p>

**Small and local.** About 2,500 lines of Swift with no third-party code. On its own, Vassago makes one network request: it asks GitHub for the latest release number, at most once a day and when you choose Check for Updates. It downloads an update only when you click to install one. Nothing you copy leaves your Mac.

In the Ars Goetia, Vassago is the prince "of the same nature as Agares" whose office is "to declare things past and to come, and to discover all things hid or lost".

## How a copy is kept private

```mermaid
flowchart LR
  subgraph atLaunch["once, when Vassago starts"]
    keyFile["key file<br/>on disk, works on this Mac only"]
    enclave["Secure Enclave<br/>hardware in your Mac"]
    aesKey["AES-256 key<br/>in memory, never on disk"]
  end
  subgraph perClip["for each clip"]
    copied["you copy<br/>text, image or files"]
    stored["disk<br/>index, clips, thumbnails"]
    picked["you pick it<br/>pasted"]
  end

  keyFile -->|"handed over"| enclave
  enclave -->|"rebuilds"| aesKey
  copied -->|"sealed"| stored
  stored -->|"opened"| picked
  aesKey -.->|"seals and opens"| stored
```

The Secure Enclave is asked only once, when Vassago starts. From then on a copy costs one pass of AES over that clip alone: a few millionths of a second for a text and under 4 thousandths for the largest clip Vassago keeps, measured on an M1 Mac.

## Install

Grab the `.dmg` from the [Releases page](https://github.com/quyennguyenvu/vassago/releases). One file runs on both Apple Silicon and Intel Macs, macOS 13 or newer.

Vassago isn't signed with a paid Apple certificate (it's a personal project), so macOS blocks the **first** launch with a warning. The warning only means the developer didn't buy a certificate. Allow it once and it never appears again.

1. Open the `.dmg` and drag **Vassago** onto **Applications**.
2. Open **Vassago** from Applications. macOS says **"Apple could not verify 'Vassago' is free of malware"**.
3. **Click "Done", not "Move to Trash".** Move to Trash is the highlighted button, and it deletes the app.
4. Allow it once, using either method below, then open Vassago again.
5. Switch Vassago on under **System Settings → Privacy & Security → Accessibility**. Vassago opens its panel with a button that takes you there. It needs this permission to press Command+V for you when you pick a clip.

**Without Terminal.** Open **System Settings → Privacy & Security** and scroll to the **Security** section. Click **Open Anyway** and confirm with Touch ID or your password.

**With Terminal.**

```sh
xattr -dr com.apple.quarantine /Applications/Vassago.app
```

> Right-click → **Open** used to work here. Apple removed it in macOS 15.

### Permissions

| Permission | Where | Why |
| --- | --- | --- |
| Accessibility | **Privacy & Security → Accessibility → Vassago** | Vassago presses Command+V for you when you pick a clip, and Command+C when you press ⇧⌘C to copy without recording. While the list is open, and only then, it also takes the digit and Return keys itself, so that the pick pastes at once. Without it, a pick only puts the clip on the clipboard, and ⇧⌘C needs your own ⌘C after it. |
| Clipboard access | Usually nothing to do | Vassago reads the clipboard each time you copy. On macOS 27.2 it is allowed to without asking. If macOS does ask, or the menu bar item has a yellow warning sign, choose **Always Allow** for Vassago under **Privacy & Security → Paste from Other Apps**. |

### Updating

Vassago tells you when a newer version exists. Once a day it asks GitHub for the latest release; if there is one, a dot appears on the menu bar item, the menu gains a **Version … Available…** item, and the panel shows a **Get …** button. Click either, and Vassago downloads the release from GitHub while you keep working. A small window shows each step, with a bar for the download. When the new version is ready, the window offers **Install and Relaunch**: Vassago restarts only when you click it, and **Later** leaves that for the menu or the panel. If you quit Vassago first, the new version is installed anyway and opens the next time. Nothing is downloaded or installed until you click.

Before it replaces anything, Vassago checks the download against the release's checksum, and checks that the new app is signed like the one you have. Every release is signed with the same certificate, so the Accessibility permission carries over. If an install fails, Vassago keeps running, says why, and offers [lemegeton.app/vassago](https://lemegeton.app/vassago/), where you can install by hand. A copy you renamed, or one in a folder Vassago cannot write to, opens that page instead of installing.

Versions up to 0.8.1 only open that page. Update those once by hand: replace the app in Applications with the newer version.

### Checking the download is genuine (optional)

Every release ships a `SHA256SUMS.txt`. In the folder holding both files:

```sh
shasum -a 256 -c SHA256SUMS.txt --ignore-missing
```

## Using it

- **Open the list** with ⌃⌘V. Digits 1 to 9 paste the nine newest clips; the arrow keys and Enter, or a click, reach the rest. Esc closes it.
- **The menu bar item** shows the nine newest clips too, for the mouse, with **Clear History…**, **Check for Updates…** and **Diagnostics…** below them.
- **A missing permission shows at the top of the list** as a row that takes you to it: **Clipboard access is off…** or **Grant Accessibility to paste directly…**.
- **Open the panel** from the menu bar item, or by opening Vassago again from Launchpad or Spotlight. It holds the on/off switch for the history, the limits, the clipboard clearing, the hotkey, the whole history with a search, Launch at login, Reset to Defaults, the state of both permissions and Check for Updates. A click on a row copies it back; the × deletes it. **Shortcuts…** beside the hotkey opens a page with every shortcut on it.
- **Find an older clip** in the open list by pressing `/` and typing. The list narrows to the rows that contain the text, and digits are typed like any other character. Return pastes the top match, ⌘1 to ⌘9 paste the first nine, and Delete takes back a character. Until you press `/`, the digits pick as before. This needs the Accessibility permission. The panel has a **Search** field that narrows its history in the same way.
- **A search ignores case and accents:** `don hang` finds `Đơn hàng`. Only the line a row shows is searched, not the rest of the clip.
- **Paste without the formatting** by holding Option (⌥) as you pick: ⌥ with the digit, with Return, or with the click. During a search it is ⌥⌘ with the digit. The text arrives with no font, colour or link, and the clip keeps its formatting in the list for next time. Images and files paste as they always do. The keys need the Accessibility permission.
- **Paste the next clip** by pressing the hotkey again while the list is open: keep ⌃⌘ held and tap V twice. It pastes the clip you copied right after the one you last pasted. So pick the first of a run with its digit, and each double press after that pastes the one that follows. A tick marks the row last pasted, and Vassago beeps when no newer clip is left. Copying the clip you last pasted again moves it to the top and ends the run. This needs the Accessibility permission.
- **Copy without recording** by pressing ⇧⌘C in place of ⌘C. The selection goes to the clipboard as you let go of the keys, and ⌘V pastes it as usual, but it never enters the history and is never written to disk. It is for a password shown on a page, or a token in a terminal. The menu bar item shows a crossed-out eye for 5 seconds, and while it shows nothing you copy is recorded, an ordinary ⌘C included. Without the Accessibility permission, press ⇧⌘C and then ⌘C within those 5 seconds. The shortcut is fixed. If you record ⇧⌘C as the hotkey for the list, the list has it and nothing copies without recording.
- **Change the hotkey** in the panel. Click one of the three ready-made chips, ⌃⌘V, ⌃⌥V or ⌃⇧V, or press **Record…** and then the shortcut you want. A recorded shortcut shows beside **Record…**, and a click on a ready-made chip takes you back without recording again. A recorded shortcut must include Control, Option or Command. Command+V alone is not accepted: Vassago presses it itself to paste a pick.
- **Vassago lives in the menu bar.** Its Dock icon is there only while the panel is open.
- **Closing the panel does not quit Vassago**, and neither do ⌘Q or the Dock's Quit. To quit, click the menu bar item and choose **Quit Vassago**.

### Good to know

- **The history is kept on your disk, encrypted,** under `~/Library/Application Support/Vassago`. The key is held by your Mac's Secure Enclave, so a copy of that folder, in a backup or on another disk, cannot be read on any other Mac. For the same reason the history does not move to a new Mac: it starts empty there. A program running under your account on this Mac can still read it, as it can read the clipboard itself. An Intel Mac without a T2 chip has no Secure Enclave, and there the history is stored unencrypted.
- **A history saved by an earlier version is encrypted the first time this one starts.** Backups made before then still hold it unencrypted.
- **A password copied with ⌘C is saved like any other text** when the app it comes from does not mark it as concealed, so copy it with ⇧⌘C instead. To remove one already saved, use the × in the panel, or clear everything with **Clear All**.
- **⇧⌘C hides a copy from Vassago only.** macOS's own clipboard history in Spotlight, if you have it switched on, still records it, and Universal Clipboard still offers it to your other devices. It also stays on the clipboard until you copy something else, or until **Clear the macOS clipboard** empties it.
- **100 clips or 200 MB**, whichever comes first. The oldest clips make room for new ones. A single copy over 20 MB is not kept.
- **Change either limit** with the two pop-ups beside **Keep clipboard history** in the panel: 25 to 500 clips, and 50 MB to 1 GB. Lowering a limit deletes the oldest clips that no longer fit, after asking you first.
- **Vassago can empty the macOS clipboard for you.** Set **Clear the macOS clipboard** in the panel to 1, 5, 10 or 30 minutes, or 1 hour. Once the clipboard has held the same thing that long, Vassago empties it: ⌘V then pastes nothing, and the clip is still in Vassago's list. The wait starts again with every copy and every pick. It is off (**Never**) by default.
- **Reset to Defaults…** in the panel puts the hotkey, the limits, the switches and the clearing back as a new install has them, after asking. It deletes clips only when the history is over 100 clips or 200 MB, and says how many first. Permissions stay as they are.
- **Pasting does not reorder the list,** so the numbers stay put while you work through a run of clips.
- **Copying the same thing again** moves it to the top instead of adding a second row.
- **Files are remembered by location.** If a file has moved or been deleted, its clip pastes nothing.
- **Images are kept as PNG.**
- **What you copy on your iPhone** and paste on the Mac through Universal Clipboard is not recorded.
- **What is on the clipboard when Vassago starts** is not recorded, and neither is a copy of nothing but spaces or blank lines.
- **Two copies within a third of a second** record only the second.

### If something looks off

- **A yellow warning sign on the menu bar item:** a permission is missing. Without clipboard access nothing is being recorded: open the panel and press **Allow Clipboard Access…**, then choose **Always Allow** for Vassago. Without Accessibility a pick is copied but not pasted: grant it from the menu or the panel.
- **Picking a clip copies but does not paste:** Accessibility is missing. Open the panel and press **Grant Accessibility…**. If Vassago is already switched on there, macOS is holding a permission from an older build: press **Reset Permission** instead, then switch it on again.
- **The hotkey does nothing:** another app may own that shortcut. Record a different one in the panel.
- **Something you copied is not in the list:** if the menu bar item showed a crossed-out eye, it was copied within 5 seconds of ⇧⌘C and was not recorded.
- **⇧⌘C no longer does what it did in an app:** Vassago takes that shortcut from every app while it runs, and has no setting for it yet. Browsers pick an element for the inspector with it, Finder opens Computer, and VS Code opens a terminal. Give the command another shortcut in the app where it lets you, or quit Vassago to give the shortcut back.

### Reporting a problem

Click the menu bar item and choose **Diagnostics…**, or press the small pulse button in the panel's top corner. The panel shows what Vassago did, what it noticed going wrong, and what is true right now. To send it to someone, press **Copy** and paste the text into an [issue](https://github.com/quyennguyenvu/vassago/issues). It holds three things:

- **What happened since Vassago started:** each copy it recorded or skipped and why, each pick, each opening of the list, a permission or a setting that changed, a file it could not write, an update check or an install that failed.
- **Your settings:** the hotkey, the limits and the switches.
- **What is true right now:** the two permissions, whether the hotkey and the ⇧⌘C shortcut are registered, how full the history is, whether the clipboard is being watched, whether macOS Secure Input is on, and the last app you were in.

It never holds anything you copied: no text, no title, no file name, and nothing you typed into a search. For each copy it does hold the size, the kinds of data on the clipboard (such as `public.html`), and the app that was in front. Nothing is sent anywhere. The report leaves your Mac only when you paste it, and copying it does not add it to the history.
