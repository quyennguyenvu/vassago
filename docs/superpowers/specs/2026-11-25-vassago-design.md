# Vassago — Clipboard History for macOS: Design Spec

**Date:** 2026-11-25 **Status:** Implemented 2026-11-26 **Author:** quyennv + Claude

## 1. Summary

Vassago is a personal menu bar tool for macOS that remembers what you copy. You copy several things in one place, then paste each of them somewhere else without going back for the next one. A hotkey opens the history as a list at the mouse pointer, and picking an item pastes it into the app you are in.

The case it is built for: a page lists order codes, and each one has to be opened in its own browser tab. Without a history that is copy, switch, paste, switch back, once per code. With Vassago it is all the copies first, then one hotkey and one digit per tab.

The idea comes from Ditto on Windows. The app is named after the third spirit of the Ars Goetia, "of the same nature as Agares", whose office is "to declare things past and to come, and to discover all things hid or lost".

Vassago is a separate app from Agares and changes nothing in it. It copies Agares's app shell (menu bar item, panel, update check, build and release scripts) and adds the clipboard work.

**Priorities:** never takes the cursor away from the app being pasted into, never records what a password manager marks as secret, small enough to read in one sitting.

## 2. Decisions & alternatives considered

| Decision | Chosen | Rejected alternatives |
| --- | --- | --- |
| Where it lives | **A new app in its own repository.** Nothing has to be shared with Agares at run time, and a slow clipboard read or a clipboard bug can never stall or crash Vietnamese typing. Agares stays a typing tool that never writes what you copy to disk. | Inside Agares, as a tab in its panel and a second hotkey on its key hook: about a third of the lines, one icon, but clipboard reads and disk writes would share a process with the key hook, where nothing may wait (Agares spec, 5.1). macOS's own clipboard history in Spotlight (Command+Space, then Command+4), which is switched on on this Mac with a 30-minute limit: no code, but no hotkey-then-digit pick and at most seven days of history. |
| Paste flow | **Pick from a list**, as in Ditto: hotkey, then a digit, or arrows and Enter. | A second hotkey that pastes the copied items one after another in the order copied: fastest for the order-code case, but a second feature with its own state. |
| What is kept | **Text with its formatting, images, and files.** | Plain text only: smallest, but no screenshots and no copied files. |
| Persistence | **Saved to disk**, so the history survives a quit or a restart. | Memory only: nothing copied ever reaches the disk, but the history is gone after a restart. |
| At rest | **Sealed with a key from the Secure Enclave** (added 2026-12-04, section 4.1). A copy of the folder opens on no other Mac, and nothing ever prompts. | The login keychain, where Goetia keeps the key of its pins: a second build signed with "Agares Dev" was refused the first build's item, so macOS would ask for the login password after every update. A key made from a passcode: one more thing to type, and a forgotten one loses the history. Left plain, as it was up to 0.5.0. |
| Finding an older item | **Scroll, or press `/` and type** (the search was added on 2026-11-27). Digits pick the nine newest until `/` starts a search. From then on they are typed like any other character, and Command with a digit picks. | Type to filter from the first key, as in Ditto: digits would then belong to the search, and hotkey-then-digit would be gone. A bare digit that always picks, with Option held to type one: one rule, but a chord for every digit of an order code. A text field in the list: it would take the keyboard focus from the app in front. |
| The pop-up list | **A native macOS menu** opened at the mouse pointer. macOS supplies the arrow keys, Enter, Esc, scrolling, screen edges, full-screen apps and several displays, and a menu does not take focus from the app in front. | A floating window in the panel's style, driven by a key hook: full control of the look, but all of the above written by hand. A window that takes focus, as Spotlight does: some apps lose their cursor or close a pop-over when focus leaves, so the paste can land in the wrong place. |
| Hotkey mechanism | **The system hotkey API** (`RegisterEventHotKey`). It needs no permission and no key hook. | An event tap, as Agares uses: needs Accessibility just to see the hotkey, and puts Vassago in the path of every keystroke. |
| Default hotkey | **Control+Command+V**, recordable in the panel: pinky, thumb and index finger of one hand. | Control+Option+V, the first default: an awkward stretch for one hand. Control+` (Ditto's default): VS Code's terminal toggle. Command+Shift+V: paste and match style in many apps. |
| Watching the clipboard | **Ask for the clipboard's change counter every 0.3 seconds** on a background queue, and read the contents only when it has moved. macOS has no notification for a clipboard change. | A slower poll, such as Agares's 2-second tick: two copies made inside one interval would record only the second. |
| Clearing the macOS clipboard | **Off by default. When set, the clipboard is emptied once it has held the same thing for 1, 5, 10 or 30 minutes, or 1 hour** (added 2026-11-27). The 0.3-second tick that already reads the change counter asks the rule, and the clip stays in the history. | A timer of its own: a second source of wake-ups for one comparison. Counting by uptime: the hours a Mac sleeps would not count, and a copy could wait on the clipboard overnight. |
| After a paste | **The list keeps its order, and the picked item stays on the clipboard.** Working down a run of items, each one stays at the number it had. | Moving the pasted item to the top, as Ditto does by default: every paste would renumber the rest. Putting the earlier clipboard back afterwards: needs a guessed delay for the target app to finish pasting. |
| Pasting without formatting | **Option held with a pick pastes the clip's plain text** (added 2026-11-29): Option with the digit, with Return, or with the click. It is chosen paste by paste, and adds no setting and no hotkey. | Shift with a pick: Shift already decides which character a key types, and on a keyboard layout with its digits on Shift every pick by digit would be plain. A second hotkey that opens the list for plain picks: one more shortcut to register, record and store. A switch in the panel: all or nothing, and while it is on no formatting is ever pasted. Tab in the open list to switch between the two: one more key for every plain paste. |
| Pasting the next clip | **The hotkey pressed again while the list is open pastes the clip copied right after the one last pasted** (added 2026-11-29). A run starts with an ordinary pick, and nothing is switched on. | A hotkey of its own: one chord for each paste and the list never shows, but a second shortcut to register, record and store, with a default that takes that shortcut away from every app. A collecting mode switched on before copying: no digit at all, but a mode to start and stop, and a count to show. Starting from the oldest clip copied since Vassago last pasted: Vassago cannot see the user's own Command+V, so after ordinary copying and pasting the first press would paste something old. |
| Secrets | **Skip anything the copying app marks as concealed or transient** (the nspasteboard.org markers, which KeePassXC and 1Password set). | Recognising password managers by name: every one is a new case. |
| A secret no app marks | **A second hotkey, Shift+Command+C, copies without recording** (added 2026-12-01, section 3.7). Vassago presses Command+C in the app in front, and for 5 seconds from the press it reads no clipboard change. Nothing of the copy is read, so nothing reaches the disk. The shortcut is fixed: Command+C with Shift held, the user's choice. | Reading the selection through the Accessibility API and writing it with Vassago's own marker: no window of time at all, but only text, and apps that do not answer that query would need the Command+C route as well (Chrome and Electron apps are said not to answer by default; not tried here). A wait that ends a second after the copy lands, with 10 seconds for it to come, the first design: a slower copy is still caught and fewer ordinary copies are lost, but it is a rule with two times and a state to report, for a slow copy nobody has seen yet. A hotkey that deletes the newest clip after an ordinary copy: no key press to post, but two chords, and the secret is on disk until the second. A hotkey that switches recording off until it is pressed again: three presses for one password, and a pause left on loses copies without a sign. The list hotkey's modifiers with C, so that the two move together: a list hotkey with one modifier would take Control+C, the interrupt in a terminal, or Option+C, which types ç, or Command+C itself. A shortcut recorded in the panel: a second recorder and a second stored setting, in a panel with no height to spare. Control+Command+C, the first shortcut, the default list hotkey moved one key to the left: no app is known to have a command on it, where Shift+Command+C is taken from browsers, Finder and VS Code (section 6). Replaced the day it was built, at the user's wish. |
| Signing | **The existing "Agares Dev" certificate.** It is already in the login keychain, and the permissions are tied to the signer, so they survive rebuilds. | A new "Vassago Dev" certificate: a second keychain item and a second pair of release secrets for no gain. Ad hoc signing: the Accessibility grant would be lost on every build. |
| Shared code | **Copied from Agares** and cut down, about 950 lines. | A Swift package shared by both apps: a third repository and a version to manage, for code that is small and rarely changes. |

## 3. What is recorded

### 3.1 Watching

A timer on a background queue reads `NSPasteboard.general.changeCount` every 0.3 seconds. When the number has not moved, nothing else happens but the check of section 3.6. When it has moved, Vassago reads the clipboard if the history is switched on and clipboard access is allowed (section 8), and otherwise only remembers the new number.

A copying app clears the clipboard first, which moves the counter, and writes its data afterwards without moving the counter again. Measured on 2026-11-26 over thirteen scripted copies, a reader that looked the moment the counter moved found the clipboard empty every time, and in one of them it was still empty 50 ms later. So while the clipboard is empty the change does not count as seen, and Vassago looks again on the next tick. The first build counted it as seen at once, and a copy whose data arrived after that look was never recorded.

What is already on the clipboard when Vassago starts is not recorded.

### 3.2 What is read

For every item on the clipboard, the data of these types, when the item has them:

| Type | Kept as |
| --- | --- |
| Plain text (`public.utf8-plain-text`) | As is |
| Rich text (`public.rtf`), HTML (`public.html`) | As is, and only alongside plain text |
| PNG (`public.png`) | As is |
| TIFF (`public.tiff`) | Converted to PNG. Dropped when the item also has a PNG. |
| File URL (`public.file-url`) | The reference only, never the file's contents |

An item that is a file keeps only its file URL and its plain text, which is the file's name. Other types are not read. Reading every type would make the copying app render formats nobody will paste, which for a large spreadsheet selection can take seconds.

### 3.3 What is skipped

A copy is not recorded when:

- the clipboard carries `org.nspasteboard.ConcealedType`, `org.nspasteboard.TransientType` or `org.nspasteboard.AutoGeneratedType`;
- it carries `com.quyennguyenvu.vassago.own`, the marker Vassago adds to what it writes itself (section 5.2);
- it carries `com.apple.is-remote-clipboard`, which means it arrived from another device through Universal Clipboard, and reading it would make macOS fetch from that device;
- nothing of section 3.2 is on it, or its only content is text that is empty or all whitespace;
- what would be kept of it, after section 3.2, adds up to more than 20 MB;
- it is a private copy (section 3.7, added 2026-12-01). Unlike the others, it is passed over before anything of it is read.

### 3.4 Kind and title

Each recorded copy is a clip with a kind and a one-line title for the list.

| Kind | When | Title |
| --- | --- | --- |
| Files | Any item has a file URL | The first file's name, then "and 2 more" when there are others |
| Text | Otherwise, any item has plain text | The first line that is not empty, with each run of whitespace turned into one space, at most 60 characters: a longer line shows its first 59 and "…" |
| Image | Otherwise | "Image 1200 × 800", in pixels |

Text decides before an image does, because Word and Excel put a picture of the selection on the clipboard beside its text. Such a clip is listed as text and still pastes with its picture.

An image clip and a files clip also get a thumbnail, a PNG made when the clip is recorded: the image scaled to at most 128 pixels on its longer side, or the Finder icon of the first file at 64 pixels. The list can then be drawn without loading any clip's data.

### 3.5 Duplicates and limits

Two clips are the same when the SHA-256 digest of their data is the same. Copying something already in the history removes the older clip and puts the new one at the top.

The history holds at most 100 clips and at most 200 MB of data. When either limit is passed, the oldest clips are dropped until both hold. Those are the defaults: both limits can be changed in the panel (section 7.1).

### 3.6 Clearing the macOS clipboard

Added 2026-11-27, and off by default. In the panel the user picks Never, 1, 5, 10 or 30 minutes, or 1 hour (section 7.1). Once the clipboard has held the same thing for that long, Vassago empties it with `clearContents()`. The clip stays in the history, so it can still be picked from the list.

- **On the same tick.** The 0.3-second watch of section 3.1 already reads the change counter, so the rule is asked there and adds no timer. Measured on 2026-11-27 against the running app: a tick costs about 0.11 ms of CPU, which is 0.04% of one core, and emptying the clipboard takes about 0.15 ms, or 1.5 ms with 20 MB on it.
- **From the last change.** The wait starts when the counter moves: a copy in any app, or a pick from Vassago's list. What is on the clipboard at launch counts from the launch. Switching the setting on does not start a new wait, so a clipboard already older than the time chosen is emptied on the next tick.
- **By the wall clock.** The hours the Mac sleeps count, so a copy does not outlast a night.
- **Once.** Emptying moves the counter. Vassago takes the new number as seen, so the empty clipboard is not looked at as a copy, and it is not emptied again until something is copied.
- **Whatever the other settings.** It runs with the history switched off and without clipboard access: emptying reads nothing.

The rule is a value type with no OS imports:

```swift
public struct Expiry {
    // True when the clipboard is to be emptied now. `after` is in the unit of `time`; nil never empties it.
    public mutating func check(count: Int, at time: Double, after: Double?) -> Bool
    // The clipboard was emptied, which moved its counter to `count`.
    public mutating func emptied(count: Int)
}
```

### 3.7 A private copy

Added 2026-12-01. Shift+Command+C copies what is selected in the app in front and keeps it out of the history: a password shown on a web page, a token in a terminal. Section 3.3 skips a secret only when the copying app marks it, and a browser or a terminal marks nothing. Before this, such a copy was recorded and had to be deleted in the panel afterwards.

Vassago cannot make the copy itself: only the app in front knows what is selected. It can ask that app to copy, and the clipboard's counter does not say which change is the answer. So the rule goes by time: **for 5 seconds from the press, no clipboard change is read.**

1. The shortcut is a hotkey of its own (section 6). Its press starts the 5 seconds, on the clipboard queue.
2. Then, from that same queue, Vassago waits for the shortcut's keys to come up and posts Command+C to the app in front, as it posts Command+V for a pick (section 5.2). The 5 seconds start first, and on the queue that looks at the clipboard, so no look can fall between the two.
3. The app in front copies, as it does for the user's own Command+C.
4. A look that finds the counter moved within the 5 seconds takes the new number as seen and reads nothing of the change: neither its types nor its data. Nothing is written to disk.

The copy is on the clipboard at once, like any other, and Command+V pastes it. The 5 seconds are not a delay. They are how long Vassago goes on not reading.

- **Five seconds,** because most copies land within one tick. The rest is for a slow app, and for the user's own key (below).
- **Every change in the window** is passed over, not only the first, since an app may move the counter twice for one copy. A change counts from the look that finds it, which can be 0.3 seconds after it landed.
- **An empty clipboard counts.** Section 3.1 looks again when it finds the clipboard empty. A change in the window is taken as seen even then, so the data written a moment later without moving the counter is never looked at.
- **The keys come up first.** A Command+C posted while Shift, Command and C are still down copies nothing: the scripted check of section 10 held them for 0.8 seconds, and the clipboard did not change. So Vassago waits until C is up and no modifier but Command is held, looking every 10 ms, and posts then. After 2 seconds it posts anyway. The 5 seconds still run from the press.
- **Without Accessibility** no key is posted. The press only starts the 5 seconds, and the user presses Command+C within them. The same serves an app that copies with another key: the posted Command+C does nothing there, and the app's own copy made in the window is passed over.
- **An ordinary copy made in the window is not recorded,** whether or not anything was copied privately. The menu bar item shows the window (section 7.2).
- **A copy that lands after the window is recorded** like any other.
- **Pressed again in the window,** the shortcut starts the 5 seconds again.
- **Whatever the other settings.** With the history switched off, or without clipboard access, a change is not read anyway.
- **Clearing** (section 3.6) treats a private copy as any other: it moved the counter, so the clipboard is emptied when its time is up. A private copy is in no list, so after that it is gone.
- **Only Vassago passes it over.** Spotlight's clipboard history, Universal Clipboard and any other clipboard manager see a private copy as they see every copy.

The window is one stored time and one comparison in the watcher. It has no type in the engine and no unit test, and section 10 has the checks made by hand.

## 4. Storage

Everything is under `~/Library/Application Support/Vassago/`, a directory only the user's account can read (mode 0700). The index, the data and the thumbnails are sealed (changed 2026-12-04, section 4.1).

```text
Vassago/
  index.json          the clips, newest first: id, kind, title, bytes, digest
  key                 what the key of the files is rebuilt from (section 4.1)
  clips/<id>.plist    one clip's data: for each clipboard item, a dictionary of type to data
  clips/<id>.png      the thumbnail, for image and files clips
```

- The list is drawn from `index.json` and the thumbnails. A clip's data is loaded only when it is pasted or copied back.
- Adding a clip writes its data first and the index after, each atomically. Dropping a clip writes the index first and deletes its files after.
- At launch, an index entry whose data file is missing is dropped, and a file in `clips/` that no entry names is deleted. An index that cannot be read starts the history empty, and the files left behind are then deleted by the same rule.
- All reads and writes happen on the clipboard queue of section 3.1, never on the main thread.

The pure part of this is a value type with no OS imports:

```swift
public struct Clip: Codable, Equatable {
    public enum Kind: String, Codable { case text, image, files }
    public let id: String       // names the files in clips/
    public let kind: Kind
    public let title: String
    public let bytes: Int       // size of the data
    public let digest: String   // equal digests mean equal content
}

public struct History {
    public init(clips: [Clip] = [], maxCount: Int = 100, maxBytes: Int = 200_000_000)
    public private(set) var clips: [Clip]              // newest first
    public mutating func add(_ clip: Clip) -> [Clip]   // the clips this pushed out: a duplicate, or the oldest
    public mutating func limit(maxCount: Int, maxBytes: Int) -> [Clip]   // new limits: the clips now over them
    public mutating func remove(id: String) -> Clip?
    public mutating func removeAll() -> [Clip]
}

public func title(forText text: String) -> String      // section 3.4

// The launch rule above: the clips whose data file is among `files`, and the names to delete.
public func reconcile(index: [Clip], files: Set<String>) -> (clips: [Clip], strays: [String])
```

Whatever `add`, `limit`, `remove` and `removeAll` return is what the store deletes from disk. `reconcile` is pure so that the rule that deletes files at launch has a unit test.

### 4.1 Sealing (added 2026-12-04)

Up to 0.5.0 the files were plain, and a copy of the folder gave away everything copied, the titles included: a Time Machine backup, a cloned disk, the disk read from another account. The files are now sealed, as Goetia seals its pins (Goetia's spec of 2026-09-23), with one difference: where the key lives.

- **What is sealed:** `index.json`, every `<id>.plist` and every `<id>.png`, each as a whole, with AES-256-GCM. A sealed file is the four bytes `VSG1`, then the nonce, the ciphertext and the tag. The names stay as they were, so `reconcile` is unchanged.
- **The key** is never on disk. The file `key` holds a P-256 private key in the form that only this Mac's Secure Enclave can use, and a public key made once beside it. The key of the files is what the two agree on (ECDH, then HKDF with SHA-256), and it is rebuilt at the first use after launch, which took 13 ms in a test program. The private key is made with the after-first-unlock access level, so that a launch behind a locked screen can use it, and it never asks for anything.
- **Why not the login keychain.** Tried on 2026-12-04 with two builds of a test program, both signed with "Agares Dev": with prompts switched off, the second build was refused the item the first had made (`errSecAuthFailed`). macOS ties a keychain item to the code hash of a build that Apple did not sign, so every update would have asked for the login password. The Secure Enclave key reopened from the second build with no prompt.
- **A history from before sealing** is read as it is: a file without the mark is plain. At the first launch every such file is sealed in place, so nothing waits for its next write.
- **A key that will not open** is replaced. This is what a move to another Mac looks like: the folder arrives, and the Secure Enclave is another one. The history starts empty with a new key, and the files the old key sealed are deleted by the launch rule of section 4, as after an index that cannot be read. Goetia instead keeps a file it cannot read and refuses to write, because its keychain prompt can be denied on one launch and allowed on the next. Here nothing can be denied, and a history that will never open again would otherwise stop Vassago from recording for good.
- **No Secure Enclave**, as on an Intel Mac without a T2 chip, or no key can be made: the files are stored plain as before, and one diagnostics line says so.
- **What it does not stop:** a program running under the user's account, which can ask the Secure Enclave for the same agreement, as it can read the clipboard itself. And it does not take back what a backup made before sealing already holds.

The engine holds the part with no OS imports: what marks a sealed file, and that a file without the mark is read as it is. The cipher is the store's and is handed in, as the measuring is handed to `shortened(_:toFit:)`.

```swift
public func isSealed<Bytes: Collection>(_ file: Bytes) -> Bool where Bytes.Element == UInt8
public func marked<Bytes: RangeReplaceableCollection>(_ sealed: Bytes) -> Bytes where Bytes.Element == UInt8
// Nil when the file is sealed and `open` cannot open it, or there is no `open` because there is no key.
public func unsealed<Bytes: Collection>(_ file: Bytes, open: ((Bytes.SubSequence) -> Bytes?)?) -> Bytes? where Bytes.Element == UInt8
```

## 5. The list and pasting

### 5.1 The list

The hotkey opens a native menu at the mouse pointer, with every clip, newest first.

```text
┌──────────────────────────────────────┐
│ ⌕ Type / to search                   │
│ ──────────────────────────────────── │
│ ORD-10005                          1 │
│ ORD-10004                          2 │
│ ▣ Image 1200 × 800                 3 │
│ https://example.com/orders/10003   4 │
│ ▤ invoice.pdf and 2 more           5 │
│ …                                    │
└──────────────────────────────────────┘
```

- A row shows the title. An image clip and a files clip have their thumbnail in front (section 3.4).
- The title is cut with … to fit 240 points, about 39 characters, less the width of a thumbnail (added 2026-11-27). A menu is as wide as its widest row: with whole 60-character titles the list measured 562 points, close to a third of a 1920-point screen, and it is now about 300. The menu bar item's list is cut the same way. A search still looks in the whole title. Each cut title is kept by clip id until its clip leaves the history, so only the first opening after launch measures them. With every title 60 characters long, that opening took 19 ms for 100 clips and 89 ms for 500, and the later ones 6 ms and 30 ms, the same as with uncut titles (measured off screen, 2026-11-27).
- The nine newest rows have the digits 1 to 9 as key equivalents, with no modifier. Arrow keys and Enter, or a click, pick any row. Esc closes the list.
- While the list is open and Accessibility is granted, an event tap takes the digit keys and Return before the menu does, closes the menu without its animation, and picks the row. Picked through the menu itself, a row arrives only after the closing animation, about 350 ms later (measured on macOS 27.2.1, 2026-11-26). The tap is removed when the list closes. A click, and the menu bar item's list, still go through the menu.
- **Search** (added 2026-11-27). The first row reads "Type / to search". It is at the top because that is the one edge of a menu that stays put: with a long history the last row is off the screen, and it would move with every row a search hides. The row is not a text field, which would take the keyboard focus from the app in front. The event tap reads the keys instead and the row shows what was typed, as "Search: ord".
  - `/` starts a search. Until then every key does what it did before, so hotkey-then-digit is unchanged.
  - During a search every character is typed, digits and `/` too, and Delete takes one back. The list shows only the clips whose title contains the text, compared as in the panel (section 7.1), and the first nine shown carry ⌘1 to ⌘9.
  - Return and Enter pick the highlighted row. A menu's highlight cannot be set from code, so with no row highlighted they pick the top match. Command with a digit picks that row. The arrow keys and Esc stay with the menu.
  - When no clip matches, the row says so. The search ends when the list closes.
  - The row is left out when the tap is missing (no Accessibility), since nothing could be typed, and when the history is empty. The menu bar item's list has no search.
- **Plain text** (added 2026-11-29). Option held with a pick pastes the clip as plain text (section 5.2).
  - Option with a digit, or with Return or Enter, picks the row that key picks without it, and the pick is plain. During a search, where a bare digit is typed, the digit takes Option and Command. Every other key pressed with Option stays with the menu, a digit during a search among them, and none is typed into a search.
  - Option changes the character a key types: Option+1 is `¡` on the US layout. So the event tap asks the key event for its character without Option. Shift still counts, as it must on a layout with its digits on Shift.
  - Option held at a click does the same, in this list and in the menu bar item's. It is read from the click's own event: the menu's action arrives after the closing animation, when the key may already be up.
  - Without the tap (no Accessibility) only the click can ask for plain text. The menu's own key equivalents are the bare digits, and Option with a digit matches none of them.
- **The next clip** (added 2026-11-29). The hotkey pressed again while the list is open pastes the clip copied right after the one last pasted, which is the row above it, and closes the list at once, as a digit does. With five order codes copied, the hotkey then 5 pastes the first, and after that the hotkey pressed twice pastes each of the rest in the order copied.
  - The clip last pasted is the one the last pick wrote to the clipboard, whichever way it was picked: in this list, in the menu bar item's, by this press, or by a click in the panel. It is kept in memory only, so after a restart there is none until a pick. It is set when the pick starts, not when the write is done: the hotkey works again before then, and a quick press would otherwise paste the same clip twice. A pick whose data is gone still sets it, and that clip leaves the history.
  - Its row carries a tick, in this list and in the menu bar item's.
  - A copy made in between does not end the run. It is the newest clip, and is reached in its turn. A copy of a clip already in the history is the exception (section 3): the older clip leaves and the copy is a new clip on top. Copied again, the clip last pasted ends the run, and the next press beeps. A clip not yet reached moves to the top and comes last.
  - When there is no next clip, the system beep sounds and the list stays open. That is so when nothing was picked since launch, when the clip last pasted is the newest, and when it has left the history.
  - During a search the press does nothing, and neither do the repeats of a key held down.
  - The clip is pasted with its formatting. Option cannot ask for plain text here: with Option added the keys are no longer the hotkey, and a hotkey that has Option in it would make every such paste plain.
  - It needs the event tap, and so Accessibility. While the list is open the hotkey is an ordinary key (section 6), and only the tap reads it.
- With an empty history the list is one disabled row, "Nothing copied yet".
- Each missing permission adds a row above the clips, clipboard access first: "Clipboard access is off…", which opens the panel, and "Grant Accessibility to paste directly…", which opens the Settings pane.

### 5.2 Picking a clip

1. The clip's data is loaded from disk. If it cannot be read, the clip is dropped from the history, the system beep sounds, and nothing is pasted.
2. The data is written to the clipboard, every type it was recorded with, plus the marker `com.quyennguyenvu.vassago.own`. The watcher sees the marker and does not record the write, so the list keeps its order. If macOS refuses the write, the system beep sounds and nothing is pasted; the clip stays in the history.
3. If Accessibility is granted, Vassago posts Command+V, a key press and a release, to the app in front. If it is not, nothing more happens: the clip is on the clipboard and the user presses Command+V.

The clip stays on the clipboard afterwards, so Command+V pastes it again.

**As plain text** (added 2026-11-29). A text clip picked with Option held (section 5.1) is written with one type only, its plain text (`public.utf8-plain-text`), plus the marker. Its rich text, its HTML and the picture an Office app adds are left out. The stored clip is not changed, so a pick without Option pastes it with its formatting again. What stays on the clipboard afterwards is the plain text, so Command+V pastes it plain as well. An image clip and a files clip are written as they are without Option: an image has no plain text, and a files clip's plain text is only the file's name (section 3.2). A click on a row of the panel (section 7.1) copies the clip with every type, Option held or not.

A files clip is written back as the same file references. If a file has since been moved or deleted, what happens is up to the app pasted into; Finder pastes nothing.

### 5.3 Alongside Agares

Agares's key hook sees the Command+V that Vassago posts. It passes it through untouched: by default it leaves alone every key another app typed, and with that option off it still passes any key pressed with Command (Agares spec, 3.2). Digits typed into the open list are not letters, so Agares does not convert them. The Command+C posted for a private copy (section 3.7) is a key pressed with Command too, and passes the same way.

## 6. The hotkey

A hotkey is a set of modifiers (Control, Option, Shift, Command) with one key. It is valid when Control, Option or Command is among the modifiers; Command+Tab is never a hotkey, and neither is Command+V alone, which Vassago presses to paste a pick (section 5.2) and which would open the list again. The modifiers-alone shape that Agares has is left out, because the system hotkey API cannot register it.

- **Default:** Control+Command+V.
- **Presets** (added 2026-11-29): Control+Command+V, Control+Option+V and Control+Shift+V. The panel offers them ready-made (section 7.1), so going back to one needs no recording. Shift+Command+V and Option+Command+V are not among them: apps have paste commands of their own on those, and a registered hotkey takes its shortcut away from every app.
- **Registration:** `RegisterEventHotKey`, when the app starts and whenever the hotkey changes. If macOS refuses a new hotkey, the panel says the shortcut could not be registered and the previous one stays.
- **While the list is open** (added 2026-11-29) the hotkey is unregistered, and it is registered again when the list closes. macOS delivers a hotkey press made while a menu is open only once the menu has closed, so each extra press opened the list again after it closed (seen on macOS 27.2.1). Unregistered, the shortcut pressed again is an ordinary key, which the event tap of section 5.1 takes. Registering again leaves a `[hotkey]` line only when macOS refuses. A press made while another menu is open, the menu bar item's for one, is still held back and opens the list afterwards.
- **Recording:** Record… in the panel unregisters the current hotkey, so that pressing it again can be captured, and sends the panel window's key presses to the recorder. The next valid combination becomes the hotkey. Escape alone, or the panel losing focus, cancels and registers the previous hotkey again.
- **Storage:** `UserDefaults` keys `hotkeyModifiers` (bit set) and `hotkeyKeyCode`. A stored value that is not valid falls back to the default.
- **The private copy** (added 2026-12-01, section 3.7) has a hotkey of its own, Shift+Command+C. It is fixed: no recorder, nothing stored, and Reset to Defaults has nothing to put back.
  - It is registered when the app starts, under an id of its own. Until now one hotkey was registered and its handler answered every press. Each handler now reads the id of the hotkey pressed and passes on a press that is not its own.
  - While the list is open it is unregistered together with the list's hotkey. A press held back by the open menu would copy once the list had closed.
  - While a hotkey is being recorded it is unregistered too, so Shift+Command+C can be recorded as the list's hotkey. For as long as the list has that shortcut there is no private copy.
  - It takes Shift+Command+C from every app, as any registered hotkey takes its shortcut: a browser's element picker, Finder's Computer, VS Code's external terminal. There is no setting for it. The user gives the app's command another shortcut, or goes without it.
  - If macOS refuses it there is no private copy. A `[hotkey]` line and the Diagnostics page say so; the panel shows nothing.
  - Like every registered hotkey, it takes its shortcut away from every app.

## 7. The panel and the menu bar

### 7.1 The panel

One fixed-size window, 420 points wide, in Agares's dark style with ember accents (control-panel spec, section 5).

```text
┌──────────────────────────────────────────┐
│                 Vassago                  │
│                                          │
│  ☑ Keep clipboard history [100] [200 MB] │
│                                          │
│  Clear the macOS clipboard       [Never] │
│                                          │
│  HOTKEY                                  │
│  (⌃ ⌘ V) (⌃ ⌥ V) (⌃ ⇧ V)                 │
│  Press Control + Command + V to open the │
│  list.                                   │
│  [Record…]                               │
│                                          │
│  HISTORY  [Search          ] [Clear All] │
│  ┌────────────────────────────────────┐  │
│  │ ORD-10005                        × │  │
│  │ ORD-10004                        × │  │
│  │ ▣ Image 1200 × 800               × │  │
│  │ ▤ invoice.pdf and 2 more         × │  │
│  │ …                                  │  │
│  └────────────────────────────────────┘  │
│                                          │
│  ☑ Launch at login  [Reset to Defaults…] │
│                                          │
│  ● Clipboard access allowed              │
│  ● Accessibility granted                 │
│  Vassago 0.1.0      [Check for Updates…] │
└──────────────────────────────────────────┘
```

- **Keep clipboard history:** on by default, saved as `keepsHistory`. While it is off nothing new is recorded. The clips already kept stay, and can still be pasted.
- **The two limits** (added 2026-11-27): two small pop-ups in the same row, so the panel is no taller. One sets the most clips kept (25, 50, 100, 200 or 500), the other the most data (50, 100, 200 or 500 MB, or 1 GB). They are saved as `maxClips` and `maxMegabytes`, and a saved value that is not one of the choices counts as the default. A new limit applies at once. When clips have to be deleted to fit it, an alert says how many and asks first, since they cannot be brought back; Cancel leaves the limit as it was.
- **Clear the macOS clipboard** (added 2026-11-27): a row of its own under the switch, with a small pop-up: Never, or after 1, 5, 10 or 30 minutes, or 1 hour. It is saved as `clearMinutes`, where 0 is Never, and applies at once. Section 3.6 has the rule.
- **Hotkey:** the presets as chips, with the one in use outlined in ember (added 2026-11-29; before, only the hotkey in use was shown). A click on a preset makes it the hotkey, registered as a recording of it would be, and ends a recording that is running. Under the presets the hotkey in use is spelled out in words, on two lines when it is long, and each chip has the words as its tooltip. Then Record… (section 6). A recorded hotkey that is not a preset sits beside Record… as an outlined chip, as in Agares since its commit `952947c`: in the presets' row it is wider than the panel. It gives way to the note while a recording runs and after macOS refused a shortcut. Once a preset is chosen the recorded chip is gone until the shortcut is recorded again. The keycaps are Agares's with a point less beside each key: at Agares's size the three presets take 340 points, and the row has 336. With a recorded hotkey in use the Record… row is about 14 points taller, and a long hotkey's second line of words adds about 15: worked out, not seen.
- **History:** every clip, newest first, in a list five rows high that scrolls. With eight rows the panel measured 819 points tall, too tall for a 900-point screen with the Dock showing; with six it was 751. The sixth row went on 2026-11-27 to make room for the clear setting's row, and the panel now comes to about 762: worked out from the rows as measured, not seen. The rows look as they do in the pop-up list. Clicking a row writes the clip back to the clipboard and highlights the row for a moment; it does not paste, because the panel is the app in front. The × on a row deletes that clip. Clear All deletes every clip after an alert asks to confirm, since it cannot be undone.
- **Search** (added 2026-11-27): a text field in the heading's row, so the panel is no taller. While it holds text, the list shows only the clips whose title contains it, compared as Finder compares names: case and accents do not count, and đ counts as d. Only the title is searched, not the rest of a clip's text, which is on disk and not loaded for the list (section 4). With no clip left the list says "No clip matches". The field is disabled while a hotkey is being recorded, so that a key the recorder ignores is not typed into it. Clear All still deletes every clip, not only the ones shown.
- **Launch at login:** `SMAppService.mainApp`, as in Agares.
- **Reset to Defaults…** (added 2026-11-27), in the Launch at login row. It puts back the hotkey (Control+Command+V), the limits (100 clips, 200 MB), the history switch (on), the clearing (Never) and Launch at login (off). An alert lists these and asks first. The alert also says how many of the oldest clips the default limits delete, or that none is. Permissions are not touched. If macOS refuses the standard hotkey, the current one stays, as after a refused recording.
- **Footer:** one line for each permission, with the buttons of section 8 while it is missing; the version and Check for Updates, as in Agares.

Each row is labelled for VoiceOver with its title and kind, and each × with "Delete" and the title.

The panel opens at launch only while Accessibility is missing, or the history is switched on and clipboard access is not allowed.

No control holds the keyboard focus when the panel opens (added 2026-11-29). With keyboard navigation switched on in System Settings, macOS gave the focus and its ring to the first control, the Diagnostics button, at every opening. The window now takes the focus itself as it opens, and Tab still starts at the first control.

### 7.2 The menu bar item

The item shows the SF Symbol `doc.on.clipboard`, with a dot in the margin at its upper right when a newer release is known. The dot is a view laid over the button, as the warning sign is, and takes no room (changed 2026-12-01). As a bullet in the item's title it made the item 16 points wider, and the items beside it moved when it came and went. Seen on 2026-12-01 in a copy of the app marked one version lower, photographed on two displays: the dot is whole on both, and the items beside it are where they are without it. While Accessibility is missing, or the history is switched on but clipboard access is not allowed, a small yellow warning sign sits at the lower right of the symbol.

For the 5 seconds of a private copy (section 3.7, added 2026-12-01) the symbol is `eye.slash`, whether or not anything was copied. For as long as it shows, a copy is not recorded. It is drawn at the small symbol scale, and for as long as it shows, the item's length is pinned to what the clipboard symbol takes, so the items beside it stay where they are. No scale of the eye is as wide as the clipboard: at the default scale the item grew by 4 points for those seconds, and at the small one alone it shrank by 1. Measured through the AX tree on 2026-12-01 with the length pinned: none of the 12 other menu bar items moved. The button is narrower than the item for those seconds, so the dot and the warning sign lie partly outside it. Outside the button a mark shows on the focused display and is cut off on the others, as Agares found for its badge, so for those seconds they may be cut off there. Not tried. The main thread times the symbol itself, from the same press as the clipboard queue's window, so the two can differ by a few milliseconds. VoiceOver reads the item as "Vassago, private copy" meanwhile.

Its menu, top to bottom:

- "Clipboard access is off…" and "Grant Accessibility to paste directly…" (each only while that permission is missing)
- Version 0.2.0 Available… (only when a newer release is known)
- The nine newest clips, as in the pop-up list. Picking one pastes it into the app in front.
- Open Vassago…
- Clear History… (with the same confirmation as Clear All)
- Check for Updates…
- Diagnostics… (added 2026-11-27, section 7.4)
- Quit Vassago

The Dock icon, the main menu and the quitting rules are Agares's (control-panel spec, section 6): a Dock icon only while the panel is open, and only the menu bar item's Quit quits, apart from logout, restart and shutdown. The main menu has an Edit menu with Cut, Copy, Paste and Select All, which is what gives the panel's search field ⌘X, ⌘C, ⌘V and ⌘A.

### 7.3 Updates

The update check is Agares's (control-panel spec, section 7), against the repository `quyennguyenvu/vassago`: quiet once a day, and on demand with an alert. Nothing is downloaded or installed. Its key is `nextUpdateCheck`.

### 7.4 Diagnostics

Added 2026-11-27. It follows Agares's diagnostics (Agares diagnostics spec) for the store, the mirror and the page. Vassago records what it did and what went wrong, shows it on a page of the panel, and copies it as text. The log exists for debugging: a copy that was not recorded, or a pick that did not paste, otherwise leaves no trace.

- **What earns a line.** Unlike Agares, routine successes too, because the question is usually "what happened to this copy". One line for each event in the table below, and never one per 0.3-second look.
- **What is never recorded.** Nothing that was copied: no text, no title, no file name, no search. A line holds sizes, the names of clipboard types, the first eight characters of a clip's id, error domains and codes, and the bundle ids of apps. Text Vassago did not write (bundle ids, type names, error domains) goes through `DiagnosticLog.clean` first, so a line break in it cannot forge a line.
- **Store.** `DiagnosticLog`, in the engine, is a ring of the newest 500 lines in memory. `Diagnostics`, in the app, stamps each line to the millisecond and appends it under a lock, since the clipboard queue writes lines as well as the main thread.
- **Mirror.** Each line also goes to the unified log (subsystem `com.quyennguyenvu.vassago`, category `diagnostics`, level notice, marked public), so the history outlives a crash and a restart.
- **The page** is laid over the panel's settings, which stay underneath and keep the window's size. It has Back, Copy, the state of this moment, then the lines, newest first. It is reached from Diagnostics… in the menu bar menu and from the pulse icon in the panel's top right corner (Agares's; a text link until 2026-11-29), and closing the panel puts it back on its settings. A line written while the page is open appears at once; the state is read again on the two-second tick.
- **Copy** puts the report on the clipboard: three header lines (version, macOS and uptime; the settings; the state), a blank line, then the ring, oldest first. The write carries Vassago's own marker (section 3.3), so the report is not recorded in the history.

To read the history from Terminal, across launches:

```sh
/usr/bin/log show --predicate 'subsystem == "com.quyennguyenvu.vassago"' --last 1d --style compact
```

| Tag | Lines |
| --- | --- |
| `[app]` | Started, with the version, macOS and process id; going to sleep; woke from sleep; quitting. A start with no quit before it was a crash or a force-quit. |
| `[settings]` | Every setting at launch, then each change, and Reset to Defaults |
| `[perm]` | Both permissions at launch, then each change; the one read that asks for clipboard access; how Reset Permission ended |
| `[hotkey]` | Registered, or refused with macOS's status, for the list's hotkey and for the private copy's; a recording started or cancelled |
| `[list]` | Opened, with the number of clips, whether its key tap runs, and the app in front; closed, with whether a key picked a row and whether a search ran; the hotkey pressed while the list is open, and whether that picked the next clip; the key tap switched off by macOS |
| `[pick]` | The clip put on the clipboard, the change it became, and whether it went as plain text; Command+V pressed and the app in front, or not pasted for want of Accessibility; a clip whose data is gone |
| `[clip]` | Each change, by the clipboard's counter: recorded (kind, bytes, types kept, app in front, clips pushed out), skipped (the marker; the types offered when none is kept; over 20 MB; an image that cannot be read), not read while recording is off, not read as a private copy, or found empty. A private copy asked for, with whether Command+C will be pressed and the app in front, then the Command+C posted, with how long the shortcut's keys were held (section 3.7). The clipboard emptied (section 3.6). A look that took over 100 ms. Looks more than 2 seconds apart, noted at most once a minute, and not between going to sleep and the wake, when macOS runs the watcher only now and then. |
| `[history]` | A clip deleted, the history cleared, clips pushed out by new limits |
| `[store]` | What launch loaded, dropped and deleted; an index or a clip that could not be read or written, by error domain and code |
| `[input]` | macOS Secure Input on, with the app holding it, or off, checked on the tick. While it is on, the list's key tap gets no keys. |
| `[update]`, `[login]` | The latest release found, or why a check named none; a login item that could not be changed |

The state on the page and in the report's `Now:` line: clipboard access, Accessibility, the hotkey (registered or not), the private copy's hotkey (registered, refused, or off because the list has its shortcut), the history (on or off, clips and megabytes against their limits), the watcher (running, or stalled when it has not looked for 3 seconds), Secure Input, and the app most recently in front other than Vassago.

## 8. Permissions and failure handling

Vassago needs two permissions, for two different things.

| Permission | Needed for | Without it |
| --- | --- | --- |
| Clipboard access: Paste from Other Apps set to Always Allow | Recording | Nothing is recorded. Clips already kept can still be pasted. |
| Accessibility | Posting Command+V, and Command+C for a private copy | Picking a clip only puts it on the clipboard. A private copy needs the user's own Command+C within its 5 seconds (section 3.7). |

**Clipboard access.** From macOS 15.4, macOS asks the user before an app reads the clipboard on its own. `NSPasteboard.general.accessBehavior` gives the setting. On earlier versions there is no such setting and access counts as allowed.

| Setting | Behaviour |
| --- | --- |
| Always Allow | The watcher reads every change. |
| Default (the app has never asked) | At launch with the history switched on, or when the history is switched on, Vassago makes one read. macOS then shows its prompt and starts listing Vassago in System Settings. After that the setting is Ask. |
| Ask | The watcher never reads, because every read could raise a prompt. The panel shows Allow Clipboard Access…, which opens the Settings pane where the user picks Always Allow. |
| Always Deny | The same as Ask. |

The setting is read again on the 2-second tick that also watches Accessibility, so recording starts without a relaunch once it is allowed.

Observed on macOS 27.2.1 (section 11): a new build that has never asked already reports Always Allow, no prompt appears, and the Paste from Other Apps pane does not list Vassago. So on this macOS recording needs no permission step. The Default, Ask and Always Deny rows follow the SDK's documentation and could not be exercised.

**Accessibility.** As in Agares: macOS is asked to show its prompt once at launch, the panel shows Grant Accessibility… and Reset Permission while it is missing, and the 2-second tick notices when it is granted or withdrawn.

| Condition | Behaviour |
| --- | --- |
| A clip's data cannot be written to disk | The clip is not added. Nothing else changes. |
| A clip's data cannot be read when picked | The clip is dropped from the history and the system beep sounds (5.2). |
| macOS refuses the write of a picked clip | The system beep sounds and nothing is pasted. The clip stays in the history (5.2). |
| The index cannot be read at launch | The history starts empty (section 4). |
| The key cannot be opened at launch | A new key is made and the history starts empty (4.1). |
| The Mac has no Secure Enclave, or no key can be made | The files are stored unencrypted, and the diagnostics say so (4.1). |
| Two copies less than 0.3 seconds apart | Only the second is recorded. |
| The clipboard is cleared and left empty | Nothing is recorded. Vassago looks again on each tick until something is on it (3.1). |
| The hotkey cannot be registered | The panel says so, and the previous hotkey stays (section 6). |
| The front app pastes with something other than Command+V | The clip is on the clipboard, and the user pastes by hand. |
| The front app copies with something other than Command+C | The private copy's key copies nothing. The window still opens, so the app's own copy made within 5 seconds is not recorded (3.7). |
| A private copy lands more than 5 seconds after the press | It is recorded as an ordinary copy (3.7). |
| An ordinary copy made within 5 seconds of Shift+Command+C | It is not recorded. The menu bar symbol shows the window (7.2). |
| Shift+Command+C cannot be registered | There is no private copy. A `[hotkey]` line and the Diagnostics page say so (section 6). |
| Shift+Command+C held for more than 2 seconds | Command+C is posted anyway and may copy nothing. Its `[clip]` line says the keys were still held (section 3.7). |

## 9. Code layout

```text
vassago/
  Package.swift
  Sources/VassagoEngine/     pure logic, no OS imports: History, Expiry, Hotkey, ListKeys, Version, DiagnosticLog, Seal
  Sources/Vassago/           Clipboard, Store, GlobalHotkey, HistoryMenu, AppModel, StatusMenu, Panel, UpdateCheck, Diagnostics, main
  Tests/VassagoEngineTests/
  Resources/                 Info.plist, icon.svg
  scripts/test.sh            runs the tests
  scripts/bundle.sh          release build → build/Vassago.app → codesign; install or dmg
  scripts/release.sh         test, bump the version, tag, push
  .github/                   release workflow and the header of the release notes
```

One process, a menu bar app (`LSUIElement`), with no telemetry. Bundle id `com.quyennguyenvu.vassago`, minimum macOS 13, Swift with no dependencies, built with SwiftPM and Command Line Tools as Agares is.

| File | From | What it holds |
| --- | --- | --- |
| `Sources/VassagoEngine/History.swift` | New | `Clip`, `History`, `title(forText:)`, `reconcile(index:files:)` (section 4), `skipMarker(among:)`, the markers of section 3.3, and `clip(after:in:)`, the next clip of section 5.1 |
| `Sources/VassagoEngine/Expiry.swift` | New | When the macOS clipboard is emptied (section 3.6) |
| `Sources/VassagoEngine/Hotkey.swift` | Agares, cut down | `Modifiers`, `Hotkey` with a key always present, its presets and the private copy's shortcut (section 6), `HotkeyRecorder`, the key labels. No matcher, no modifiers-alone shape. |
| `Sources/VassagoEngine/ListKeys.swift` | New | What a key pressed in the open list does: pick a row, with its formatting or as plain text, start a search, type into it, or stay with the menu (section 5.1) |
| `Sources/VassagoEngine/Version.swift` | Agares, unchanged | Three-number versions and their ordering |
| `Sources/VassagoEngine/DiagnosticLog.swift` | Agares, 500 lines for 200 | The ring, the report text, `clean`, and a stored line taken apart for the page (section 7.4) |
| `Sources/Vassago/Clipboard.swift` | New | The 0.3-second watch, the read with its skip rules, the write-back, emptying the clipboard, the private copy's window (section 3.7), Command+V and Command+C |
| `Sources/VassagoEngine/Seal.swift` | New, 2026-12-04 | The mark of a sealed file, and reading a file with or without it (section 4.1) |
| `Sources/Vassago/Store.swift` | New | The index, data and thumbnail files, their key and their sealing (section 4.1), and the digest |
| `Sources/Vassago/GlobalHotkey.swift` | New | Registers a hotkey with macOS under an id of its own and calls back when that one is pressed. The app has two: the list's and the private copy's. |
| `Sources/Vassago/HistoryMenu.swift` | New | Builds the rows for the pop-up list and the menu bar item |
| `Sources/Vassago/AppModel.swift` | Agares's shape | Settings, the permission tick, the update schedule, and the history's actions |
| `Sources/Vassago/StatusMenu.swift` | Agares, adapted | The menu bar item, the Dock and quit rules |
| `Sources/Vassago/Panel.swift` | Agares's window, palette, keycaps and footer | The body of section 7.1 |
| `Sources/Vassago/UpdateCheck.swift` | Agares, repository name changed | The GitHub request and its alert |
| `Sources/Vassago/Diagnostics.swift` | Agares, adapted | The one ring behind a lock, the unified-log mirror, the state that only it can read (the watcher's last look, Secure Input, the app in front), the sleep and wake observers |
| `main.swift`, `Info.plist`, `scripts/`, `.github/` | Agares, renamed | |

Not copied: the Telex engine, `KeyTap`, `Typist`, `scripts/make-cert.sh` (the certificate already exists; Agares's script makes it on another Mac) and `scripts/sync-plans.py`.

- **Signing:** `codesign --sign "Agares Dev" --identifier com.quyennguyenvu.vassago`.
- **Icon:** Agares's ember ring around three stacked bars, a list, in place of the letter â.
- **Releases:** the same workflow as Agares (Agares spec, 7.1). The repository `quyennguyenvu/vassago` needs the secrets `SIGNING_P12_BASE64` and `SIGNING_P12_PASSWORD` before the first release.

## 10. Testing

**Unit tests**, with Swift Testing, run by `bash scripts/test.sh`:

- `History`: a new clip goes to the top; a clip with a known digest replaces the older one and returns it; passing 100 clips returns the oldest; passing 200 MB returns the oldest clips until the total fits; `remove` and `removeAll` return what the store must delete; new limits return the oldest clips over them, keep the newest whatever its size, and hold for the clips added after.
- `title(forText:)`: leading blank lines, runs of whitespace, a line of exactly 60 characters, a longer line.
- `shortened(_:toFit:)`: a title that fits is left alone, a wider one keeps its longest beginning that fits, and when nothing fits only the … is left.
- `reconcile(index:files:)`: a clip whose data file is missing is dropped, and files no kept clip names are listed for deletion.
- `Hotkey` validity, keycaps and name, the recorder, and `Version`: Agares's tests, less the cases for the parts left out. Vassago's own presets have a test of their own, and so has the private copy's shortcut: Shift+Command+C, valid, and not the default hotkey.
- `Expiry`: the clipboard is emptied once it has held the same thing long enough; a new copy starts the wait again; nothing is emptied while the setting is Never, and switching it on counts from the copy; an emptied clipboard is left alone until the next copy.
- `DiagnosticLog`: Agares's tests. The ring keeps the newest 500 lines; the report puts the header first and the lines oldest first; `clean` drops line breaks and anything outside its set, and clips at 80; a stored line is taken apart, a line of another shape is refused, and the stamp shows the time for today and the day for an earlier date.
- `Seal` (added 2026-12-04), with a stand-in for the cipher: a sealed file opens to what was sealed; a file from before sealing is read as it is, with a key or without, whether it is a binary plist, a PNG, the index or empty; a sealed file is not read without a key, nor when the cipher refuses it, nor when it stops after the mark; the cipher is handed the file without its mark.
- `clip(after:in:)`: the clip after a given one is the row above it; there is none after the newest, after a clip that is not in the history, and after no clip.
- `ListKeys`: a bare digit picks until a search starts and is typed after; Command with a digit picks only during a search; `/` starts a search and is text inside one; Delete, Return and Enter; Option with a digit, Return or Enter picks as plain text, with Command as well during a search, and Option with any other key stays with the menu; arrows, Esc, Tab and the other modifiers stay with the menu.

**By hand**, since the rest needs the real clipboard, the permissions and other apps:

| Where | Check |
| --- | --- |
| A browser | Copy five order codes from one page. In five new tabs, the hotkey then 5, 4, 3, 2, 1 pastes them in the order copied, and the address bar keeps its cursor each time. |
| VS Code, Terminal | The hotkey and a pick put the text at the cursor |
| TextEdit | Bold text copied from a rich text document pastes bold |
| A screenshot to the clipboard | It appears with a thumbnail and pastes into Preview's New from Clipboard |
| Finder | Two copied files show as "a.pdf and 1 more", and paste into another folder |
| KeePassXC | Copying a password adds nothing to the history |
| The same text copied twice | One row, at the top |
| A slow writer | A script that clears the clipboard and writes half a second later is still recorded (3.1) |
| Quit and reopen | The history is still there, thumbnails included |
| Each clipboard access setting | Section 8's behaviour, and recording starts within two seconds of Always Allow |
| Accessibility withdrawn | A pick only copies |
| A full-screen app, a second display | The list opens there, at the pointer |
| Agares running with Vietnamese on | Digits pick, and the paste arrives unconverted |
| The panel's search | Typing `ord` leaves only the rows with it in their title, `don hang` finds `Đơn hàng`, and ⌘V pastes into the field |
| The list's search | The hotkey then a digit pastes as before. The hotkey, `/`, then `ord-10` narrows the rows while the menu stays open, and the typed text is readable in the first row. Return pastes the top match, ⌘2 the second, and Delete widens the list again. The address bar keeps its cursor throughout. |
| The clear setting | With After 1 minute, a copied word is gone from ⌘V a minute later and is still in the list. A second copy inside the minute starts the wait again. With Never nothing is cleared. |
| Diagnostics | Run on 2026-11-27. A copy marked concealed, a copy of an unknown type, an emptied clipboard and an ordinary copy each leave their `[clip]` line. The hotkey then a digit leaves `[list] opened`, `[list] closed`, and two `[pick]` lines. The page shows them newest first, Back returns to the settings, and Copy puts the report on the clipboard without adding a clip. The `log show` command of section 7.4 prints the same lines from earlier launches. |
| Reset to Defaults | With another hotkey recorded, 25 clips, After 5 minutes and Launch at login on, Reset puts all four back after its alert, and names the clips it deletes when there are more than 100. Cancel changes nothing. |
| The list's search with Agares on | Letters typed after `/` reach the search, with Vietnamese switched on and off |
| The hotkey pressed again | Run on 2026-11-29. With the list open, the hotkey pressed five more times and then Esc: the list closes and stays closed, and each extra press leaves a `[list]` line. |
| The next clip | Run on 2026-11-29 with five clips already in the list. Straight after a restart the hotkey pressed twice beeps and leaves the list open. The hotkey then 5 pastes the clip of row 5. The hotkey pressed twice, four times over, pastes the clips of rows 4 to 1 in that order, and the tick moves up a row each time. One more such press beeps and leaves the list open. A click on a row in the panel, then the hotkey pressed twice, pastes the clip above that row. During a search the second press does nothing, and neither does the hotkey held down. Not tried: a copy made in the middle of a run. |
| Plain text | Run on 2026-11-29. Bold text copied from a rich text document in TextEdit. The hotkey then a digit pastes it bold. The hotkey then Option with the same digit pastes it plain, and so do Option+Return on the highlighted row, Option held at a click in the list and in the menu bar item's list, and Option+Command with a digit during a search. A pick without Option afterwards is bold again. A screenshot picked with Option pastes as an image. With Agares on, Option with a digit still picks. |
| The focus at opening | Run on 2026-11-29 with keyboard navigation on. The panel opens with no focus ring. Tab goes to Diagnostics, then to Keep clipboard history. Closed with that checkbox focused and opened again, it has no ring again. With the icon that replaced the link the panel still opens with no ring, and Tab was not pressed again. Not tried: keyboard navigation off, where the search field used to take the focus. |
| A private copy | Run on 2026-12-01 by a script that posted the keys, not by hand. A word selected in TextEdit, then Shift+Command+C with Shift, Command and C held down for 0.8 seconds: the word is on the clipboard, the history has the same 100 clips as before, and the log has a `[clip]` line for the press, one for the Command+C posted 826 ms later, and one for the change not read. Before the wait of section 3.7 was built, the same run copied nothing. A write to the clipboard two seconds after the press is not read either. The list's hotkey opens the list as before, and each hotkey's press leaves only its own lines. Not tried, and all of it needs real keys or eyes: the shortcut held down by hand, in a browser, Terminal and VS Code; the `eye.slash` symbol for 5 seconds; a Command+C made after the symbol has gone, which must be recorded; Accessibility withdrawn; Shift+Command+C pressed while the list is open; Shift+Command+C recorded as the list's hotkey; Agares on. |
| Sealing | Run on 2026-12-04 against the installed app and the real history, and checked by a script that rebuilt the key outside the app. At the first launch 123 files were sealed in 0.1 seconds and all 100 clips loaded. Every file began with the mark and opened to the bytes it had held before, and none of the 78 titles could be found in the files as stored. A copy made after that was recorded sealed. After a relaunch the 100 clips loaded again and nothing was sealed anew. With one byte of `key` changed, the launch made a new key, started empty and deleted the 122 files, and with the folder put back the 100 clips loaded. Not tried in the running app: the paste of a pick, and the thumbnails in the list. |

## 11. To settle before building

Two behaviours of macOS that the design rests on were tried on 2026-11-26, on macOS 27.2.1, before anything was built on them. A small test bench in the menu bar item's menu did the reading and the pasting.

**Reading the clipboard in the background.** It works, and on this macOS it needs no permission.

| # | Result |
| --- | --- |
| A1 | At first launch, before Vassago had read anything, the setting was already `always allow`. |
| A2 | A read made with no user action raised no prompt. |
| A3, A6 | Not reported from the test bench. Confirmed with the real watcher instead: copies made from the shell were recorded within 0.6 seconds, with no prompt. |
| A4 | The link `x-apple.systempreferences:com.apple.preference.security?Privacy_Pasteboard` opens the pane, which is called Paste from Other Apps. It was empty, under the note "Applications that have requested access to pasteboard contents from other applications at any time will appear here." |
| A5 | Not possible: Vassago is not listed in the pane, so there is nothing to set. |
| A7 | Recording went on working after two more builds, signed with the same certificate, were installed. |

The SDK header says the default is to ask. Why this build is allowed without asking is not known.

**A menu opened by an app that is not in front.** It works as designed.

| # | Result |
| --- | --- |
| B1 | Control+Option+V opened the menu at the mouse pointer, with the digits shown as key equivalents. |
| B2 to B4 | In a browser's address bar, a digit pasted its row, the arrow keys and Return pasted theirs, and Esc left the cursor in the address bar. No delay was needed before Command+V. |
| B5 | The same in a VS Code editor and in Terminal. |
| B6 | The same over a full-screen window. |

## 12. Out of scope

- Searching a clip's text beyond its title, and a search in the menu bar item's list
- A hotkey of its own for the next clip, the next clip as plain text, going back a clip, and remembering the place across a restart
- A setting that pastes every pick as plain text, plain text from a click in the panel, and a hint in the list that Option does this
- A shortcut of the user's choosing for the private copy, a switch that turns it off, and a row for it in the panel or the menu bar item's menu
- Hiding a private copy from Spotlight's clipboard history, Universal Clipboard and other clipboard managers, and emptying the clipboard sooner after one
- Pinned or favourite clips, and editing a clip
- Sync between Macs
- A passcode or Touch ID in front of the stored clips, and carrying the history to another Mac
- Excluding particular apps from recording
- Opening the list at the text cursor instead of the mouse pointer
- Hotkeys made of modifiers alone
- A light theme
- Downloading or installing updates

## 13. Risks

1. **Three of the four clipboard access settings have never run.** macOS 27.2.1 gives a new build Always Allow from the start (section 11), so the code for Default, Ask and Always Deny follows the SDK header and is untried. If a later macOS starts asking, that code is what keeps a prompt from appearing on every copy.
2. **The sealing stops a copy of the folder, not a program on this Mac** (changed 2026-12-04, section 4.1). A password copied from an app that does not mark it as concealed is still recorded, until it is deleted, cleared, or pushed out by newer clips, unless it is copied with Shift+Command+C (section 3.7). Anything running under the user's account can have the key rebuilt, as it can read the clipboard itself. A backup made before sealing still holds the plain files. A key that fails to open even once costs the whole history, and no such failure has been seen other than the one made on purpose. Not tried: a launch behind a locked screen, a Mac without a Secure Enclave, and a real move to another Mac.
3. **A copy can be missed** when another follows within 0.3 seconds, or when the copying app's data comes to more than 20 MB.
4. **Files are references.** A files clip pastes nothing useful once its files have moved.
5. **Reading can be slow.** An app that prepares its data only when asked does that work when Vassago reads it. This happens on the background queue, so only recording waits.
6. **Images lose their original format.** A TIFF is kept as a PNG, and formats other than PNG and TIFF are not kept at all.
7. **Spotlight's clipboard history is on on this Mac** and keeps recording independently. The two do not interfere.
8. **The update check and releases find nothing** until `quyennguyenvu/vassago` is public, has the signing secrets, and has a release tagged `v<version>`.
9. **Some checks of section 10 were not made by hand.** Checked on 2026-11-26 against the installed app: a pick that pastes in a browser, the panel's controls, five order codes into five tabs, bold text, a screenshot, two Finder files, a KeePassXC password, and picking with Agares on. Not tried: an Office copy, the limit of 100 against the running app (the rule is unit-tested), withdrawing Accessibility, a second display, Universal Clipboard, and anything that needs Vassago listed under Paste from Other Apps. VS Code, Terminal and a full-screen window were tried with the test bench of section 11, not with the finished app.
10. **The two searches have not been tried in the running app.** The panel's field and the list's search (both added 2026-11-27) were built, and the key rules and the comparison are tested, but nobody has yet watched them work. Open for the list: that rows hide and renumber while the menu is open, that the typed text in the first row is not dimmed, and what reaches the search when Agares is converting.
11. **The clear setting, Reset to Defaults and the panel's new rows have not been tried in the running app** (all added 2026-11-27). The rule for when the clipboard is emptied is unit-tested, and copies of the two new rows were rendered and measured. Nobody has yet watched the clipboard being emptied, pressed Reset, or seen the whole panel at its new height. Untried too: emptying under a clipboard access setting other than Always Allow.
12. **The diagnostics name apps and sizes.** Each copy leaves a line with its size, its clipboard types and the app in front, in memory and in the macOS unified log, which macOS keeps on disk for some days. Nothing that was copied is in it, and the README says what the report holds.
13. **The private copy has run only under a script** (added 2026-12-01; sections 3.7, 6 and 7.2). The scripted check of section 10 passed against the installed app, and with it the two hotkey handlers side by side. Still untried:
    - The shortcut held down by real fingers. The script held Shift, Command and C through posted key events, and the wait of section 3.7 was built against that. Real keys are expected to behave the same, and nobody has watched them.
    - Which other apps lose a command to Shift+Command+C. Browsers, Finder and VS Code are known to (section 6), and no survey was made.
    - That `eye.slash` reads at the small symbol scale. Also the rest of what the row "A private copy" of section 10 lists as not tried.
14. **A private copy is kept out of Vassago's history and nowhere else** (added 2026-12-01). Spotlight's clipboard history (risk 7) records it with every other copy, and Universal Clipboard offers it to the user's other devices. It stays on the clipboard until something replaces it or section 3.6 empties it. A copy that takes more than 5 seconds to land is recorded like any other, and an ordinary copy made within 5 seconds of the shortcut is lost to the history (section 8).
