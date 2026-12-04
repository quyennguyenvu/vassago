# Vassago features & verification

A complete inventory of what Vassago does, where each feature lives, and how it is verified. It doubles as a regression checklist: after any change, everything here should still hold. "Verified" names the automated test that asserts it; "Manual" means it needs a hand check on a real Mac, listed at the bottom.

## Verification at a glance

- `bash scripts/test.sh` runs the Swift Testing suite in `Tests/VassagoEngineTests`, which covers everything in `Sources/VassagoEngine`: the history and its limits, titles, skip markers, plain text, the next clip, clipboard emptying, the list's keys, the hotkey rules, version comparison, the diagnostics log and what tells a sealed file from a plain one.
- `Sources/Vassago` (the watcher, the store, the list, pasting, hotkeys, menu bar item, panel, update check) has no automated tests. It needs the permissions and real apps, so it is checked by hand.
- `scripts/release.sh` runs the tests before tagging, and the release workflow re-runs them and checks the signer before publishing.

## Recording what you copy

- **Watching**: the clipboard's change counter is read every 0.3 seconds on a background queue, and the contents only when it has moved. What is on the clipboard at launch is not recorded. Impl: `Clipboard.start`, `poll`, `look`. Verified: Manual.
- **A copy that lands late**: an empty clipboard after a change is looked at again on the next tick, since the copying app writes after clearing. Impl: `Clipboard.look`. Verified: Manual.
- **Text with its formatting**: plain text, RTF and HTML are kept for each item; a copy of only whitespace is not text. Impl: `Clipboard.read`. Verified: Manual.
- **Images** kept as PNG, a TIFF converted, titled `Image <w> × <h>`, with a thumbnail of at most 128 pixels. Impl: `Clipboard.read`, `converted`. Verified: Manual.
- **Files** kept as references, titled by the first file's name (`… and 2 more`), with its Finder icon. Impl: `Clipboard.read`, `icon(of:)`. Verified: Manual.
- **Text wins over an image**, because Office apps add a picture of the text they copy; files win over both. Impl: `Clipboard.read`. Verified: Manual.
- **Titles**: the first non-empty line, each run of whitespace one space, at most 60 characters. Impl: `title(forText:)`. Verified: `HistoryTests` (`theTitleIsTheFirstLineWithItsWhitespaceTidied`, `aLongTitleIsCutToSixtyCharacters`).
- **Skipped copies**: anything marked concealed, transient or auto-generated (nspasteboard.org), Universal Clipboard copies still on another device, and Vassago's own writes. Impl: `skipMarker(among:)`, `ownMarker`. Verified: `HistoryTests` (`aCopyWithAMarkerIsNotRecorded`, `aCopyWithoutAMarkerIsRecorded`).
- **Over 20 MB is not kept.** Impl: `Clipboard.largest`. Verified: Manual.
- **Copying the same thing again** moves it to the top instead of adding a row, by a SHA-256 digest of its types and data in any order. Impl: `History.add`, `Store.digest`. Verified: `HistoryTests.copyingTheSameContentAgainReplacesTheOlderClip`.
- **Keep clipboard history** switch, on by default. Off, a change is passed over unread. Impl: `AppModel.keepsHistory`, `Clipboard.setRecording`. Verified: Manual.

## Limits and storage

- **100 clips or 200 MB** by default, whichever comes first; the oldest leave, and the newest stays even when it alone is over the size. Impl: `History.trim`. Verified: `HistoryTests` (`theOldestClipLeavesWhenTheCountIsPassed`, `theOldestClipsLeaveUntilTheSizeFits`, `theClipJustAddedStaysEvenWhenItAloneIsOverTheSize`).
- **Changing the limits**: 25, 50, 100, 200 or 500 clips and 50 MB to 1 GB. Lowering one asks before deleting the clips it pushes out. A stored limit the panel does not offer falls back to the default. Impl: `AppModel.setLimits`, `clipsOver`, `History.limit`. Verified: `HistoryTests` (`aLowerCountReturnsTheOldestClipsOverIt`, `aLowerSizeReturnsTheOldestClipsUntilTheRestFits`, `higherLimitsDropNothingAndHoldForTheNextClips`, `theNewestClipStaysWhateverTheNewLimits`); the alert is Manual.
- **Saved to disk** under `~/Library/Application Support/Vassago`: `index.json` and one `<id>.plist` (with an optional `<id>.png`) per clip, the folder `0700`. Data is written before the index. Impl: `Store.swift`. Verified: Manual.
- **Encrypted on disk**: the index, each clip's data and each thumbnail are sealed with AES-256-GCM, and a sealed file begins with the mark `VSG1`. The key is never on disk: it is agreed with a private key that stays in the Mac's Secure Enclave, and the file `key` beside the index holds what it is rebuilt from, so the folder opens on no other Mac. A Mac without a Secure Enclave stores the files plain, and the diagnostics say so. Impl: `Store.key`, `Store.sealed`, `Store.contents`, `marked`, `unsealed`. Verified: `SealTests` (`aSealedFileOpensToWhatWasSealed`, `aSealedFileIsNotReadWithoutAKey`, `aSealedFileTheKeyDoesNotOpenIsNotRead`, `theCipherIsHandedTheFileWithoutItsMark`); the key and the cipher are Manual.
- **A history from before encryption** is sealed at the first launch, file by file. A file without the mark is read as it is. Impl: `Store.sealPlain`, `isSealed`. Verified: `SealTests` (`aFileFromBeforeSealingIsReadAsItIs`); the launch is Manual.
- **A key that will not open**, as after the folder is moved to another Mac, is replaced by a new one, and the history starts empty. Impl: `Store.key`, `Store.load`. Verified: Manual.
- **Launch clean-up**: a clip whose data is gone is dropped and files no clip owns are deleted; a folder that cannot be listed is left alone. Impl: `reconcile`, `Store.load`. Verified: `HistoryTests` (`atLaunchClipsWithoutDataAreDroppedAndStrayFilesAreListed`, `anIndexSavedByAnEarlierVersionStillLoads`).
- **Delete one clip, or Clear All** (asks first). Impl: `AppModel.delete`, `clearHistory`, `History.remove`, `removeAll`. Verified: `HistoryTests` (`removingAClipReturnsItForDeletion`, `clearingReturnsEveryClip`); the alert is Manual.

## The list

- **Opens at the mouse pointer** with the hotkey, as a native menu, so the app in front keeps the keyboard focus. Impl: `HistoryMenu.popUp`. Verified: Manual.
- **Digits 1 to 9 pick the nine newest**, arrows and Return or a click pick any row, Esc closes. With Accessibility a key tap takes the digit and Return keys so the pick pastes at once. Impl: `HistoryMenu.addClips`, `keyTap`, `take`, `ListKeys`. Verified: `ListKeysTests` (`aBareDigitPicksUntilASearchStarts`, `returnAndEnterPickTheCurrentRow`, `theRestStaysWithTheMenu`); the tap is Manual.
- **Titles cut to fit about 240 points**, with thumbnails in front of images and files; each cut title is cached by id. Impl: `shortened(_:toFit:)`, `HistoryMenu.cut`. Verified: `HistoryTests` (`aTitleThatFitsTheListIsLeftAlone`, `aTitleTooWideForTheListKeepsAsMuchAsFits`, `whenNothingFitsOnlyTheEllipsisIsLeft`).
- **Search with `/`**: later keys are typed, Delete takes one back, the list narrows and renumbers, ⌘1 to ⌘9 pick, Return takes the top match. Left out without the key tap and with an empty history. Impl: `ListKeys.keyPressed`, `HistoryMenu.showMatches`. Verified: `ListKeysTests` (`commandWithADigitPicksDuringASearch`, `slashStartsASearchAndIsTextOnceInIt`, `aSearchTakesWhatCanBeRead`, `deleteTakesBackACharacterOfASearch`); the menu is Manual.
- **A search ignores case and accents**, and `đ` matches `d`. Only the title is searched. Impl: `matches(title:query:)`. Verified: Manual.
- **Paste as plain text** with Option held at the digit, Return or click (⌥⌘ with a digit during a search). Only text clips change; the stored clip keeps its formatting. Impl: `ListKeys`, `plainText(of:)`, `Clipboard.put`, `HistoryMenu.pick`. Verified: `ListKeysTests` (`optionWithADigitPicksAsPlainText`, `optionWithReturnOrEnterPicksTheCurrentRowAsPlainText`, `optionWithAnyOtherKeyStaysWithTheMenu`), `HistoryTests.aPlainPickKeepsOnlyEachItemsPlainText`.
- **The hotkey again pastes the next clip**, the one copied right after the one last pasted; a tick marks the row last pasted, and a beep says there is none. Ignored during a search and on key repeat. Impl: `HistoryMenu.pickNext`, `clip(after:in:)`, `AppModel.lastPicked`. Verified: `HistoryTests.theNextClipIsTheOneCopiedRightAfter`; the press is Manual.
- **Permission rows** at the top: "Clipboard access is off…" and "Grant Accessibility to paste directly…". Impl: `HistoryMenu.addPermissionRows`. Verified: Manual.
- **"Nothing copied yet"** as a disabled row when the history is empty. Impl: `HistoryMenu.addClips`. Verified: Manual.

## Pasting

- **A pick writes the clip back** with every type it was recorded with, plus the own marker, so the list keeps its order and the clip stays on the clipboard. Impl: `AppModel.pick`, `Clipboard.put`. Verified: Manual.
- **Then Command+V** is posted to the app in front when Accessibility is granted; without it the pick only copies. Impl: `Clipboard.press`. Verified: Manual.
- **A clip whose data is gone** is dropped with a beep, and a refused write beeps. Impl: `Clipboard.put`. Verified: Manual.

## Copy without recording

- **⇧⌘C** opens a 5-second window in which no clipboard change is read, then posts Command+C once its keys are released (2 seconds at most). Without Accessibility the user presses ⌘C within the window. Impl: `AppModel.copyPrivately`, `Clipboard.copyPrivately`, `Clipboard.look`. Verified: `HotkeyTests.thePrivateCopyIsShiftCommandC`; the copy is Manual.
- **A crossed-out eye** replaces the menu bar symbol for those 5 seconds, at the same width. Impl: `StatusMenu.refreshItem`. Verified: Manual.
- **Fixed shortcut, and none while the list has it**: if ⇧⌘C is recorded as the list's hotkey there is no private copy; it is unregistered while recording and while the list is open. Impl: `AppModel.registerPrivateCopy`, `GlobalHotkey`. Verified: Manual.

## Clearing the macOS clipboard

- **Empties the clipboard** once it has held the same thing for 1, 5, 10 or 30 minutes or 1 hour; off by default. Counted by the wall clock, so sleep counts. Every copy and pick restarts the wait, and an emptied clipboard is left alone until the next copy. The clip stays in the history. Impl: `Expiry`, `Clipboard.look`, `AppModel.clearMinutes`. Verified: `ExpiryTests` (`theClipboardIsEmptiedOnceItHasHeldTheSameThingLongEnough`, `aNewCopyStartsTheWaitAgain`, `nothingIsEmptiedWhileTheSettingIsNever`, `anEmptiedClipboardIsLeftAloneUntilTheNextCopy`).

## The hotkey

- **⌃⌘V by default**, with ⌃⌥V and ⌃⇧V as ready-made chips. Registered with `RegisterEventHotKey`, so it needs no permission. Impl: `Hotkey.standard`, `presets`, `GlobalHotkey`. Verified: `HotkeyTests` (`theDefaultIsControlCommandV`, `thePresetsAreTheDefaultAndTwoMore`).
- **Recording**: the next valid shortcut pressed in the panel; it needs Control, Option or Command, and Command+Tab and Command+V alone are refused. Esc or leaving the panel cancels. If macOS refuses it the previous one stays and the panel says so. A stored invalid hotkey falls back to the default. Impl: `HotkeyRecorder`, `Hotkey.isValid`, `AppModel.record`, `finishRecording`, `storedHotkey`. Verified: `HotkeyTests` (`aShortcutNeedsControlOptionOrCommand`, `commandTabStaysWithTheAppSwitcher`, `commandVStaysThePasteVassagoPresses`, `recordsAKeyWithModifiers`, `ignoresWhatCannotBeAShortcut`, `escapeAloneCancelsARecording`); the panel side is Manual.
- **Shown as keycaps and in words** ("Control + Command + V"). Impl: `Hotkey.keycaps`, `name`, `Panel.swift` (`Keycaps`). Verified: `HotkeyTests.showsKeycapsInMacOSOrder`.
- **Unregistered while the list is open**, so a second press reaches the key tap instead of reopening the list. Impl: `AppModel.start`. Verified: Manual.

## The menu bar item

- **A clipboard symbol**, a crossed-out eye during a private copy. Impl: `StatusMenu.refreshItem`. Verified: Manual.
- **A yellow warning sign** while a permission is missing, and **a dot** when a newer release is waiting, both laid over the item so it keeps its width. Impl: `StatusMenu.warningBadge`, `updateDot`, `Badge`. Verified: Manual.
- **The menu**: permission rows; Version … Available… (when there is one); the nine newest clips; Open Vassago…; Clear History…; Check for Updates…; Diagnostics…; Quit Vassago. Impl: `StatusMenu.menuNeedsUpdate`. Verified: Manual.

## The panel

- **What it holds**: the history switch with the two limit pop-ups, Clear the macOS clipboard, the hotkey chips and Record…, the history with a Search field and Clear All, Launch at login, Reset to Defaults…, the state of both permissions with Allow Clipboard Access…, Grant Accessibility… and Reset Permission, the running version with Check for Updates… or Get …, and the Diagnostics button. Impl: `Panel.swift`. Verified: Manual.
- **A click on a row copies it back** with a short highlight; the × deletes it. Impl: `ClipRow`, `AppModel.pick(paste: false)`, `flash`. Verified: Manual.
- **Search** narrows the history the same way as the list. Impl: `PanelView.shown`, `matches`. Verified: Manual.
- **Reset to Defaults…** puts the hotkey, the limits, the switches, the clearing and Launch at login back, after an alert that says how many clips would go. Permissions stay. Impl: `AppModel.resetSettings`. Verified: Manual.
- **Opens at launch while a permission is missing**, and whenever Vassago is opened again from Launchpad, Spotlight or the Dock. Impl: `StatusMenu.applicationDidFinishLaunching`, `applicationShouldHandleReopen`. Verified: Manual.
- **A Dock icon only while the panel is open.** Impl: `Panel.show`, `windowWillClose`, `main.swift`. Verified: Manual.
- **Only the menu bar item quits**: ⌘Q, ⌘W and the Dock's Quit close the panel. Logout, restart and shutdown still quit. Impl: `StatusMenu.applicationShouldTerminate`, `systemIsShuttingDown`, `mainMenu`. Verified: Manual.
- **Cut, copy, paste and select all work in the search field.** Impl: `StatusMenu.mainMenu`. Verified: Manual.
- **Launch at login**, with the system's alert and a diagnostics line on failure. Impl: `AppModel.setLaunchAtLogin`. Verified: Manual.

## Permissions

- **Accessibility**: asked for at launch, re-read every two seconds. Impl: `AppModel.requestAccessibility`, `tick`. Verified: Manual.
- **Clipboard access** (macOS 15.4 and later): one read at launch makes macOS ask and list Vassago; Allow Clipboard Access… opens Paste from Other Apps. Re-read every two seconds. Impl: `Clipboard.access`, `ask`, `AppModel.allowClipboardAccess`. Verified: Manual.
- **Reset Permission** clears a grant left behind by another signer with `tccutil`, then asks again; if that fails, an alert explains the manual removal. Impl: `AppModel.resetPermission`. Verified: Manual.

## Updates

- **A quiet check once a day** that only switches the dot, the menu item and the panel's Get … button. A check with no answer is retried an hour later. Impl: `AppModel.checkForUpdatesIfDue`, `note`. Verified: Manual.
- **Check for Updates…** always answers with an alert: newer, up to date, or could not check. Impl: `AppModel.checkForUpdates`, `UpdateCheck.report`. Verified: Manual.
- **Vassago never downloads or installs anything.** The release page URL is built from the hardcoded repository and a validated version. Impl: `UpdateCheck.releasePage`. Verified: Manual.
- **Versions are three plain numbers**, with or without a leading `v`, compared by number. Impl: `Version.swift`. Verified: `VersionTests` (`readsPlainVersionsAndReleaseTags`, `refusesAnythingElse`, `ordersByNumberNotByText`).

## Diagnostics

- **The page**: facts read at that moment (clipboard access, Accessibility, hotkey, private copy, history fill, watcher, Secure Input, last app), each with a green or amber dot, above the log lines, newest first. It refreshes when a line is written and every two seconds while open. Impl: `Diagnostics.page`, `AppModel.facts`, `Panel.swift` (`DiagnosticsPage`). Verified: Manual.
- **The lines** are tagged `[app]`, `[clip]`, `[pick]`, `[list]`, `[history]`, `[store]`, `[hotkey]`, `[perm]`, `[settings]`, `[input]`, `[update]` and `[login]`: each copy recorded or skipped and why, each pick, each opening of the list, permission and setting changes, file errors, a stalled or slow watcher, sleep and wake. Impl: `Diagnostics.note` and its callers. Verified: Manual.
- **Never anything copied**: no text, title, file name or search; sizes, type names, id prefixes and bundle ids only. The log keeps the newest 500 lines. Impl: `DiagnosticLog.swift`. Verified: `DiagnosticLogTests.keepsTheNewestLinesAndDropsTheOldest`.
- **Copy** puts a report on the clipboard without recording it: version, macOS version and uptime, the settings, the current state, then every line oldest first. Impl: `AppModel.copyDiagnostics`, `Diagnostics.report`, `Clipboard.put(text:)`. Verified: `DiagnosticLogTests` (`reportPutsTheHeaderFirstThenTheLinesOldestFirst`, `reportOfAnEmptyLogIsTheHeaderAlone`).
- **Text Vassago did not write cannot forge a line**: cut to ASCII letters, digits, `.`, `-` and `_`, at most 80 characters. Impl: `DiagnosticLog.clean`. Verified: `DiagnosticLogTests` (`cleanLeavesABundleIdOrATypeNameAsItIs`, `cleanDropsWhatCouldForgeALine`, `cleanClipsAtEightyCharacters`).
- **Timestamps**: today's lines show the time, older ones the day and the time to the minute. Impl: `DiagnosticLog.parts`, `Parts.stamp`. Verified: `DiagnosticLogTests` (`takesAStoredLineApart`, `refusesALineOfAnotherShape`, `stampsTodayWithTheTimeAndOlderLinesWithTheDay`).
- **Every line also goes to the macOS unified log.** Impl: `Diagnostics.note`. Verified: Manual (the `log show` command in [DEVELOPING.md](DEVELOPING.md)).

## Privacy and network

- **One network request**: GitHub's latest-release endpoint for this repository, at most once a day and on demand. Impl: `UpdateCheck.latest`. Verified: Manual.
- **Settings stay in `UserDefaults`**: `keepsHistory`, `maxClips`, `maxMegabytes`, `clearMinutes`, `hotkeyModifiers`, `hotkeyKeyCode` and `nextUpdateCheck`. Impl: `AppModel`. Verified: Manual.

## Distribution

- **One universal `.dmg`** for Apple Silicon and Intel, macOS 13 or newer, with the app and an Applications shortcut laid out on a background. Impl: `scripts/bundle.sh`, `.github/workflows/release.yml`. Verified: the release workflow builds it.
- **The same signer on every build and release**, so the Accessibility permission carries over an update. Impl: `scripts/bundle.sh`. Verified: the workflow's "Check the signer" step.
- **A checksum file and a build-provenance attestation** on every release. Impl: `.github/workflows/release.yml`. Verified: `shasum -c` and `gh attestation verify`, as the README shows.
- **The tag must equal the version in `Info.plist`.** Impl: `scripts/release.sh`. Verified: the workflow's first step.

## Not included, and known limits

- **The search looks at titles only**, not the text past a clip's first line, and the menu bar item's list has no search.
- **The encryption stops a copy of the folder, not a program on this Mac.** Anything running under the user's account can have the key rebuilt, as it can read the clipboard itself. The history cannot be carried to another Mac, and a Mac without a Secure Enclave stores it unencrypted.
- **No pinned clips, no editing, no sync between Macs, no per-app exclusions.**
- **Files are references**: a moved or deleted file pastes nothing.
- **Two copies within 0.3 seconds** record only the second.
- **A private copy is hidden from Vassago only**: Spotlight's clipboard history and Universal Clipboard still see it. A copy that takes longer than 5 seconds to land is recorded, and an ordinary copy within the window is lost to the history.
- **⇧⌘C is taken from every app** while Vassago runs, with no setting.
- **Hotkeys of modifiers alone** are not possible with the system hotkey API.
- **No automatic update.** Vassago only says a newer version exists.
- **Not notarized.** A downloaded copy meets the Gatekeeper warning on first launch; the README's Install section walks through it.

## Manual checks (no automated coverage)

Run these by hand after touching the watcher, the store, the list, pasting, the hotkeys, the menu bar item or the panel. Save and restore the clipboard around them.

| Where | Check |
| --- | --- |
| Recording | Text, formatted text, a screenshot and two Finder files are each recorded with the right title and thumbnail; a KeePassXC password is not; the same text twice gives one row |
| The store | After a quit and a reopen the history is still there, thumbnails included, and a pick pastes. `index.json` and every file in `clips` begin with `VSG1`. With one byte of `key` changed, the next launch starts empty and the diagnostics say why |
| The list | ⌃⌘V opens at the pointer; a digit pastes into a browser address bar, VS Code and Terminal; Esc leaves the cursor where it was |
| Search | `/`, typing and Delete narrow and renumber the rows; ⌘1 and Return pick; `don hang` finds `Đơn hàng` |
| Plain text | ⌥ with a digit, Return or a click pastes bold text unformatted |
| Next clip | Pick the first of five codes, then ⌃⌘ held with V tapped twice pastes each of the rest; the tick moves; a beep at the end |
| Private copy | ⇧⌘C on a selection: the eye shows for 5 seconds, ⌘V pastes it, and it is not in the list |
| Clearing | Set 1 minute: the clipboard is emptied and the clip stays |
| Limits | Lowering a limit asks first and deletes the oldest |
| Hotkey | Each chip and a recorded shortcut work; Esc and leaving the panel cancel a recording |
| Menu bar | The warning sign with a permission off, the update dot, the eye; the item does not change width |
| Panel | Opens at launch without a permission; ⌘Q, ⌘W and the Dock's Quit only close it; Quit Vassago quits; Reset to Defaults… |
| Permissions | Granting Accessibility makes picks paste with no relaunch; Reset Permission clears a stale grant |
| Updates | Check for Updates… in each of its three outcomes |
| Diagnostics | The page updates live; Copy puts the report on the clipboard and not in the history |
