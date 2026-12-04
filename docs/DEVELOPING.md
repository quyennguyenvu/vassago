# Developing Vassago

Everything needed to build, test, sign and release Vassago, and how it works inside. Install and usage instructions for users live in the [README](../README.md). The inventory of every feature, with where it lives and how it is checked, is [FEATURES.md](FEATURES.md).

## Where each kind of writing goes

- **`README.md` is the showcase.** What Vassago does, why someone would want it, how to install it and how to use it, in the user's words. No source file names, no build steps, no explanation of how anything works inside.
- **`docs/FEATURES.md` is the inventory.** Every feature, the file it lives in and the test or hand check that covers it. A change that adds, removes or alters a feature updates it, and updates the README too when a user can see the difference.
- **`docs/DEVELOPING.md` is this file.** Building, signing, releasing, the architecture and the rules that keep it right.
- **`docs/superpowers/` holds the design spec**, the record of why each decision was made.
- **The README's Install section and `.github/release-body.md` say the same thing.** The second is put on top of every release's notes, so change them together.

All Markdown must pass `npx --yes markdownlint-cli2 "docs/**/*.md" README.md`. Prose is never hard-wrapped.

## Build from source

You need macOS 13 or newer, a Swift 6 toolchain (the Command Line Tools are enough, no Xcode), `librsvg` for the icon, and `create-dmg` for the disk image (`brew install librsvg create-dmg`).

```sh
bash scripts/test.sh             # run the tests
bash scripts/bundle.sh install   # build, sign, copy to /Applications and launch
bash scripts/bundle.sh dmg       # build, sign and write build/Vassago-<version>.dmg
```

`scripts/test.sh` exists because of the Command Line Tools: without Xcode, the first test build after a clean leaves out the test macro plugin path and fails with `plugin for module 'TestingMacros' not found`, so the script passes the path explicitly.

`bundle.sh install` waits for LaunchServices to forget the old instance before copying, because `open` fails with error -600 or -609 for a moment after the old process is gone.

If `swift build` fails with `Invalid manifest` and `Undefined symbols … swiftLanguageVersions`, the Command Line Tools contain leftover files from an older Swift. Remove them with `sudo find /Library/Developer/CommandLineTools/usr/lib/swift/pm -name '*.private.swiftinterface' -delete`.

## Signing

Builds are signed with the self-signed "Agares Dev" certificate, the one [Agares](https://github.com/quyennguyenvu/agares) uses, so the Accessibility permission survives every rebuild: macOS ties that permission to the signer, not to the build. Create it once with `scripts/make-cert.sh` from the Agares repository. Releases use that same certificate; a certificate you create yourself is a different signer, so your builds and the released ones do not share a permission.

The certificate is not Apple's, so a downloaded copy still meets the Gatekeeper warning on first launch. A locally built copy is not quarantined and opens with no warning.

## Reading the diagnostics log

Every diagnostics line also goes to the macOS unified log, so the history outlives a crash or a restart of the app:

```sh
/usr/bin/log show --predicate 'subsystem == "com.quyennguyenvu.vassago"' --last 1d --style compact
```

An `[app] started` line with no `[app] quitting` before it means the previous run crashed or was force-quit.

## Releasing

```sh
scripts/release.sh 0.2.0            # test, bump Resources/Info.plist, commit, tag, push
scripts/release.sh 0.2.0 --dry-run  # show what it would do
```

Pushing the `v0.2.0` tag starts `.github/workflows/release.yml`, which checks the tag against `Info.plist`, re-runs the tests, builds a universal app, signs it with the "Agares Dev" certificate, packages `Vassago-0.2.0.dmg`, attaches a provenance attestation and `SHA256SUMS.txt`, and publishes the GitHub release with `.github/release-body.md` on top of the generated notes. Tags are always `v` plus three numbers; the in-app update check ignores anything else.

The workflow reads the certificate from two repository secrets, set once under **Settings → Secrets and variables → Actions**:

| Secret | Value |
| --- | --- |
| `SIGNING_P12_BASE64` | The certificate and its private key, exported and base64-encoded |
| `SIGNING_P12_PASSWORD` | The passphrase you chose for that export |

They hold the same values as in the Agares repository, whose `docs/DEVELOPING.md` shows how to export them. The workflow refuses to publish a build whose signer is not that exact certificate, because a different signer would cost every user their Accessibility permission.

## Layout

| Path | What lives there |
| --- | --- |
| `Sources/VassagoEngine` | Pure logic with no imports: the history and its limits, titles, skip markers, when the clipboard is emptied, the keys of the open list, the hotkey rules, version comparison, the diagnostics log, what marks a sealed file |
| `Sources/Vassago` | The app: clipboard watcher, files on disk, hotkeys, the list, menu bar item, panel, update check, diagnostics |
| `Tests/VassagoEngineTests` | Unit tests for everything in the engine |
| `Resources` | `Info.plist`, the icon and the disk image background, both as SVG |
| `scripts` | Test, bundle and release scripts |
| `docs/media` | The README's screenshots |
| `docs/superpowers` | Design spec |

| File | Role |
| --- | --- |
| `main.swift` | Starts the app as a menu bar accessory |
| `StatusMenu.swift` | The app delegate: the menu bar item and its badges, the menu, Dock behaviour, and the rule that only the menu quits |
| `AppModel.swift` | Settings, state and actions shared by the menu bar item, the list and the panel; the two-second tick; permissions; hotkey recording; updates |
| `Clipboard.swift` | The watcher, reading a copy into a clip, putting a clip back, the private copy, emptying the clipboard |
| `Store.swift` | The files under `~/Library/Application Support/Vassago`, their key and their sealing |
| `HistoryMenu.swift` | The rows of the list, the pop-up at the pointer, and the key tap that runs while it is open |
| `GlobalHotkey.swift` | One shortcut registered with `RegisterEventHotKey` |
| `Panel.swift` | The SwiftUI control panel and the diagnostics page |
| `Diagnostics.swift` | The log, the facts read at the moment, the report, and the unified log |
| `UpdateCheck.swift` | The GitHub latest-release request |

## How a copy becomes a clip

1. **The watcher looks every 0.3 seconds** on one background queue (`Clipboard`), asking only for the clipboard's change counter. macOS has no notification for a change. Everything that touches the clipboard or the disk runs on that queue, never on the main thread.
2. **A moved counter is read, unless it should not be.** It is passed over while the history is off or macOS does not allow the read, and for 5 seconds after the private-copy shortcut, when not even its types are read. An empty clipboard is looked at again on the next tick, because a copying app clears it, which moves the counter, and writes a moment later without moving it again.
3. **Skip markers are checked first.** `org.nspasteboard.ConcealedType`, `TransientType` and `AutoGeneratedType` (set by password managers), `com.apple.is-remote-clipboard` (Universal Clipboard) and Vassago's own `com.quyennguyenvu.vassago.own` keep a copy out.
4. **Each clipboard item keeps what Vassago can paste back.** A file reference (with its text), or text as plain, RTF and HTML when it is not only whitespace, and an image as PNG (a TIFF is converted). A copy over 20 MB is skipped.
5. **The kind and title follow.** Files win, then text (Office apps add a picture of the text they copy), then an image. A text title is its first non-empty line, whitespace tidied, at most 60 characters. An image is titled by its size and gets a thumbnail of at most 128 pixels; a files clip gets the first file's Finder icon.
6. **Data first, index after.** The payload is written as a binary plist `<id>.plist` with an optional `<id>.png` thumbnail, then `History.add` puts the clip on top, drops an older clip with the same SHA-256 digest and trims to the limits, and the index `index.json` is saved. All three are sealed on their way to the disk. The index never names data that is not there.
7. **At launch** `reconcile` drops index entries whose data is gone and deletes files no clip owns, and a file written before sealing is sealed. What is already on the clipboard is not recorded.

## How a pick is pasted

1. **The hotkey opens a native `NSMenu` at the pointer** (`HistoryMenu.popUp`). A menu does not take the keyboard focus from the app in front. The hotkey is unregistered while the list is open, because macOS delivers a press made during a menu only after it closes, where it would open the list again.
2. **With Accessibility, a session event tap takes keys while the list is open.** `ListKeys` decides what each does: a digit, Return or Enter closes the menu without its animation and picks (a pick through the menu itself arrives about 350 ms later); `/` starts a search and later keys are typed into it; the hotkey again picks the clip copied after the one last pasted. The tap is invalidated when the menu closes.
3. **`Clipboard.put` writes the clip back** with every type it was recorded with, or only `public.utf8-plain-text` for a plain pick, plus the own marker so the watcher does not record it and the list keeps its order.
4. **`Clipboard.press(9)` posts Command+V** to the app in front when Accessibility is granted. Without it the clip is only on the clipboard.

The private copy (⇧⌘C) is a second `GlobalHotkey`. It opens the 5-second window on the clipboard queue first, waits up to 2 seconds for the shortcut's keys to be released (a Command+C posted while Shift is held copies nothing), then posts Command+C.

`AppModel` owns the settings and the state the menu bar item, the list and the panel share. `StatusMenu` is the menu bar item and the app delegate, and `Panel` is the SwiftUI control panel. A two-second timer in `AppModel` re-reads both permissions, reads Secure Input, refreshes an open diagnostics page and runs the daily update check when it is due.

## Rules that keep it right

- **Nothing touches the clipboard or the disk on the main thread.** It all runs on the clipboard queue, so a slow app that prepares its data when asked only delays recording.
- **Nothing that was copied reaches the disk unsealed.** Every write goes through `Store.sealed` and every read through `Store.contents`. The key itself is never written: the file `key` holds a private key that only this Mac's Secure Enclave can use, and the public key it is agreed with.
- **The list never takes the keyboard focus.** It is a menu, not a window or a text field; the search is typed through the key tap and shown in the first row.
- **A pick never reorders the list.** The own marker keeps Vassago's writes out of the history.
- **`VassagoEngine` stays pure.** No imports, no clock, no system calls, so every rule in it has a test. Whatever needs macOS lives in `Sources/Vassago`.
- **Diagnostics never holds anything that was copied**: no text, no title, no file name, no search. A line holds sizes, clipboard type names, the first 8 characters of a clip's id and app bundle ids. Text Vassago did not write goes through `DiagnosticLog.clean` so it cannot forge a line in a report that is meant to be sent. The log keeps the newest 500 lines.
- **Command+V alone can never be the hotkey**, because Vassago presses it to paste a pick, and Command+Tab stays with the app switcher.
- **One signer, always.** `scripts/bundle.sh` always signs with "Agares Dev" and the release workflow checks the certificate's fingerprint before publishing.
- **The release page is never built from the network's answer.** The update check reads only a version from GitHub's response, refuses anything but three plain numbers, and opens a URL built from the hardcoded repository name.

## Notes

- The key comes from the Secure Enclave and not from the login keychain, where Goetia keeps its own. macOS ties a keychain item to the code hash of a build that Apple did not sign: tried on 2026-12-04, a second build signed with "Agares Dev" was refused the item the first had made, so every update would have asked for the login password. The Secure Enclave key reopened from the second build with no prompt. The price is that the history opens only on the Mac that recorded it.
- A key that will not open is replaced and the history starts empty, so never test a change to `Store.key` on a history you want to keep without a copy of the `Vassago` folder set aside first.
- The `Vassago` folder is set to `0700`, so only the user's account can read it.
- Clipboard access (macOS 15.4 and later) has four settings; on macOS 27.2 a new build is given Always Allow from the start, so the code for the other three follows the SDK header and has not run.
- The list, the key tap, the pasting and the panel have no automated tests, because they need the Accessibility grant and real apps. The hand checklist is at the bottom of [FEATURES.md](FEATURES.md).
- When testing on your own Mac, save and restore the clipboard around a test, and remember that a plain test copy pushes the oldest real clip out of a full history.
- The panel uses Goetia's dark palette and is dark in both system appearances.
- The design spec is `docs/superpowers/specs/2026-11-25-vassago-design.md`.
