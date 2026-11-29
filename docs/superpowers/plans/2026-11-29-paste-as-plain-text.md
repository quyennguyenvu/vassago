# Paste as Plain Text Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, inline in the main session. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Holding Option while picking a clip pastes its plain text only, by digit, by Return or by click.

**Architecture:** Two rules go into the `VassagoEngine` library with unit tests: which keys ask for plain text (`ListKeys`), and what a clip's items look like with only their plain text left (`plainText(of:)`). In the app, `HistoryMenu` reads Option from the key tap or from the click, and `Clipboard.put` writes a text clip with one type instead of all of them. Nothing stored changes. Spec: `docs/superpowers/specs/2026-11-25-vassago-design.md`, sections 5.1 and 5.2.

**Tech Stack:** Swift 6 toolchain (language mode 5), SwiftPM, AppKit, Swift Testing. No third-party dependencies.

## Global Constraints

- The repository is `/Users/lap02445/workspace/gh_leo/vassago`. Every path in this plan is relative to it, and every command runs from it.
- Minimum macOS 13. No third-party dependencies.
- `Sources/VassagoEngine` imports nothing: no Foundation, no AppKit.
- Nothing that reads or writes the clipboard, or touches the disk, runs on the main thread. It all goes through `Clipboard`'s queue.
- A diagnostics line never holds anything that was copied: no text, no title, no file name, no search.
- Never run `git commit`. The plan has one commit checkpoint, at its end: stop and ask the user to run `/grimoire:seal`, offering the suggested message.
- Run `swift build`, `bash scripts/test.sh` and `bash scripts/bundle.sh` one at a time, from the main session only, each with a ten-minute timeout. This Mac has 16 GB of RAM.
- The test command is `bash scripts/test.sh`. If it fails with `Invalid manifest`, prefix it, and every `swift` command, with `SWIFTPM_CUSTOM_LIBS_DIR="$HOME/.cache/agares-pm"`.
- Steps marked **User step** need the user at the screen. Never launch the app, or run `bash scripts/bundle.sh install`, without the user there.
- Never test with `pbcopy` or any copy of your own: the installed app records it, and with the history at its limit that deletes the user's oldest clip. The copies in Task 3 are the user's own.
- Never delete, skip or weaken a test to make a change pass. One existing expectation changes, in Task 2, Step 1, and the step names the requirement.
- Comments explain why, in one line where one line is enough. No comments that restate the code.
- Any Markdown you touch must pass `npx --yes markdownlint-cli2 <file>`. Prose is never hard-wrapped.

## What has been checked

On 2026-11-29, with the Command Line Tools on this Mac (Swift 6.4.2), outside the repository:

- The new `ListKeys.keyPressed` and `plainText(of:)` of this plan were compiled and run against every expectation in the tests below, old and new. All held.
- A key event made for the 1 key with Option held reports `¡` as its `characters`, and `1` from `characters(byApplyingModifiers:)` with Option taken off. Option with Return reports Return either way.
- The expressions this plan adds to `HistoryMenu.pick` and `Clipboard.put` type-check on their own.

Not checked: the edited app target built as a whole, and everything in Task 3, which needs the running app and the user.

## File Structure

| File | Change |
| --- | --- |
| `Sources/VassagoEngine/History.swift` | Gains `plainText(of:)`, beside the other clipboard-type rules |
| `Sources/VassagoEngine/ListKeys.swift` | Two new outcomes, `pickPlain` and `pickCurrentPlain`, and the Option rule |
| `Sources/Vassago/Clipboard.swift` | `put` takes `plain` and writes a text clip's plain text only |
| `Sources/Vassago/AppModel.swift` | `pick` passes `plain` through |
| `Sources/Vassago/HistoryMenu.swift` | Reads Option from the key tap and from a click |
| `Tests/VassagoEngineTests/HistoryTests.swift` | One new test |
| `Tests/VassagoEngineTests/ListKeysTests.swift` | Three new tests, one expectation moved |
| `README.md` | One bullet under "Using it", one clause under "Why Vassago" |
| `docs/superpowers/specs/2026-11-25-vassago-design.md` | Section 10 and risk 13 record what Task 3 found |

---

### Task 1: Write a text clip back as plain text

Nothing asks for plain text after this task. It adds the rule and the parameter, and every caller still passes `false`.

**Files:**

- Modify: `Sources/VassagoEngine/History.swift` (append at the end)
- Modify: `Sources/Vassago/Clipboard.swift` (`put(_:done:)`)
- Modify: `Sources/Vassago/AppModel.swift` (`pick(_:paste:)`)
- Test: `Tests/VassagoEngineTests/HistoryTests.swift`

**Interfaces:**

- Consumes: nothing from other tasks.
- Produces: `public func plainText<Value>(of items: [[String: Value]]) -> [[String: Value]]` in the engine; `Clipboard.put(_ clip: Clip, plain: Bool, done: @escaping (Bool) -> Void)`; `AppModel.pick(_ clip: Clip, paste: Bool, plain: Bool = false)`.

- [ ] **Step 1: Write the failing test**

Append to `Tests/VassagoEngineTests/HistoryTests.swift`:

```swift

@Test func aPlainPickKeepsOnlyEachItemsPlainText() {
    let items = [
        ["public.utf8-plain-text": "a", "public.rtf": "b", "public.html": "c"],
        ["public.png": "d"],
        ["public.utf8-plain-text": "e"],
    ]
    #expect(plainText(of: items) == [["public.utf8-plain-text": "a"], ["public.utf8-plain-text": "e"]])
    #expect(plainText(of: [["public.png": "d"]]).isEmpty)
}
```

- [ ] **Step 2: Run the tests to see it fail**

Run: `bash scripts/test.sh 2>&1 | tail -15`

Expected: the build fails with `cannot find 'plainText' in scope`.

- [ ] **Step 3: Add the rule to the engine**

Append to `Sources/VassagoEngine/History.swift`:

```swift

/// A clip's clipboard items with only their plain text kept, as a pick with Option held writes them.
/// An item with none is left out.
public func plainText<Value>(of items: [[String: Value]]) -> [[String: Value]] {
    items.map { $0.filter { $0.key == "public.utf8-plain-text" } }.filter { !$0.isEmpty }
}
```

- [ ] **Step 4: Run the tests to see them pass**

Run: `bash scripts/test.sh 2>&1 | tail -5`

Expected: the summary line reports 53 tests passed and none failed (52 before this task).

- [ ] **Step 5: Give `Clipboard.put` the flag**

In `Sources/Vassago/Clipboard.swift`, replace the whole of `func put(_ clip: Clip, done:)`, doc comment included, with:

```swift
    /// Puts the clip back on the clipboard, then calls `done` on the main thread: false when its data is gone
    /// or macOS refused the write. `plain` leaves a text clip only its plain text.
    func put(_ clip: Clip, plain: Bool, done: @escaping (Bool) -> Void) {
        queue.async { [self] in
            guard let payload = store.payload(of: clip.id) else {
                Diagnostics.note("[pick] \(clip.kind.rawValue) \(clip.id.prefix(8)): its data is gone, clip dropped")
                drop(history.remove(id: clip.id).map { [$0] } ?? [])
                DispatchQueue.main.async { done(false) }
                return
            }
            // An image has no plain text, and a files clip's is only the file's name.
            let plain = plain && clip.kind == .text
            let items = (plain ? plainText(of: payload) : payload).map { types -> NSPasteboardItem in
                let item = NSPasteboardItem()
                for (type, data) in types {
                    item.setData(data, forType: NSPasteboard.PasteboardType(type))
                }
                return item
            }
            // The marker keeps the watcher from recording this write, so the list keeps its order.
            items.first?.setString("1", forType: Self.own)
            let count = pasteboard.clearContents()
            let written = pasteboard.writeObjects(items)
            Diagnostics.note("[pick] \(clip.kind.rawValue) \(clip.id.prefix(8)) · \(clip.bytes) bytes · \(plain ? "as plain text · " : "")"
                + (written ? "put on the clipboard as change \(count)" : "macOS REFUSED the write, the clipboard is empty"))
            DispatchQueue.main.async { done(written) }
        }
    }
```

`put(text:)`, just below it, stays as it is.

- [ ] **Step 6: Pass the flag through `AppModel.pick`**

In `Sources/Vassago/AppModel.swift`, replace these two lines:

```swift
    func pick(_ clip: Clip, paste: Bool) {
        clipboard.put(clip) { [weak self] found in
```

with:

```swift
    func pick(_ clip: Clip, paste: Bool, plain: Bool = false) {
        clipboard.put(clip, plain: plain) { [weak self] found in
```

The rest of the function is unchanged. The panel's row keeps calling `model.pick(clip, paste: false)`: a click there copies every type (spec, 5.2).

- [ ] **Step 7: Build the app**

Run: `swift build 2>&1 | tail -5`

Expected: `Build complete!`

---

### Task 2: Option with a pick, by key and by click

**Files:**

- Modify: `Sources/VassagoEngine/ListKeys.swift` (the whole file)
- Modify: `Sources/Vassago/HistoryMenu.swift` (five places)
- Test: `Tests/VassagoEngineTests/ListKeysTests.swift`

**Interfaces:**

- Consumes: `AppModel.pick(_ clip: Clip, paste: Bool, plain: Bool = false)` from Task 1.
- Produces: `ListKeys.Outcome.pickPlain(Int)` and `ListKeys.Outcome.pickCurrentPlain`.

- [ ] **Step 1: Write the failing tests**

In `Tests/VassagoEngineTests/ListKeysTests.swift`, delete this one line from `theRestStaysWithTheMenu`:

```swift
    #expect(ListKeys.keyPressed("1", held: [.option], searching: searching) == .pass)
```

It is the one existing expectation the feature changes. Spec 5.1, "Plain text", now has Option with a digit pick a row before a search. During a search it still stays with the menu, and the first new test below keeps that half.

Then append:

```swift

@Test func optionWithADigitPicksAsPlainText() {
    #expect(ListKeys.keyPressed("3", held: [.option], searching: false) == .pickPlain(3))
    // A layout that types digits with Shift held.
    #expect(ListKeys.keyPressed("1", held: [.option, .shift], searching: false) == .pickPlain(1))
    #expect(ListKeys.keyPressed("0", held: [.option], searching: false) == .pass)
    // During a search a pick takes Command, with Option as without.
    #expect(ListKeys.keyPressed("3", held: [.option, .command], searching: true) == .pickPlain(3))
    #expect(ListKeys.keyPressed("1", held: [.option], searching: true) == .pass)
    #expect(ListKeys.keyPressed("3", held: [.option, .command], searching: false) == .pass)
}

@Test(arguments: [false, true])
func optionWithReturnOrEnterPicksTheCurrentRowAsPlainText(searching: Bool) {
    #expect(ListKeys.keyPressed("\r", held: [.option], searching: searching) == .pickCurrentPlain)
    #expect(ListKeys.keyPressed("\u{3}", held: [.option], searching: searching) == .pickCurrentPlain)
}

@Test(arguments: [false, true])
func optionWithAnyOtherKeyStaysWithTheMenu(searching: Bool) {
    // A letter, the key that starts a search, Delete, and a dead key.
    for typed in ["a", "/", "\u{7F}", ""] {
        #expect(ListKeys.keyPressed(typed, held: [.option], searching: searching) == .pass)
    }
}
```

- [ ] **Step 2: Run the tests to see them fail**

Run: `bash scripts/test.sh 2>&1 | tail -15`

Expected: the build fails with `type 'ListKeys.Outcome' has no member 'pickPlain'`.

- [ ] **Step 3: Add the rule to the engine**

Replace the whole of `Sources/VassagoEngine/ListKeys.swift` with:

```swift
/// Decides what a key pressed in the open list does.
public enum ListKeys {
    public enum Outcome: Equatable {
        /// Paste the row with this number, 1 to 9.
        case pick(Int)
        /// The same, as plain text.
        case pickPlain(Int)
        /// Return or Enter: paste the highlighted row.
        case pickCurrent
        /// The same, as plain text.
        case pickCurrentPlain
        case startSearch
        case type(String)
        case erase
        /// Left to the menu.
        case pass
    }

    /// `characters` is what the key types with the modifiers held, less Option. A bare digit picks its row until `/`
    /// starts a search. From then on every character is typed, digits too, and Command with a digit picks.
    /// Option held with a pick makes it plain text.
    public static func keyPressed(_ characters: String, held: Modifiers, searching: Bool) -> Outcome {
        let plain = held.contains(.option)
        // Shift only decides which character the key types.
        let held = held.subtracting([.shift, .option])
        if held == (searching ? .command : []), characters.count == 1, let digit = Int(characters), digit > 0 {
            return plain ? .pickPlain(digit) : .pick(digit)
        }
        guard held.isEmpty else { return .pass }
        switch characters {
        case "\r", "\u{3}": return plain ? .pickCurrentPlain : .pickCurrent
        // Option with any other key is not typed into a search.
        case _ where plain: return .pass
        case "\u{7F}" where searching: return .erase
        case "/" where !searching: return .startSearch
        default:
            // Leaves out the arrow keys, Esc and Tab, which type a character nobody reads.
            let readable = !characters.isEmpty && characters.allSatisfy { $0.isLetter || $0.isNumber || $0.isPunctuation || $0.isSymbol || $0 == " " }
            return searching && readable ? .type(characters) : .pass
        }
    }
}
```

The app no longer builds after this step: the `switch` in `HistoryMenu.take` does not handle the new outcomes. Step 4 mends it.

- [ ] **Step 4: Read Option in `HistoryMenu`**

Five edits in `Sources/Vassago/HistoryMenu.swift`.

One. Below the `picked` property, add `pickedPlain`:

```swift
    /// The row a key picked, until the pop-up has closed.
    private var picked: NSMenuItem?
    /// Whether that key asked for plain text. Nil when no key picked: a click's own event says.
    private var pickedPlain: Bool?
```

Two. At the end of `popUp()`, forget it once the action has run:

```swift
        if let picked {
            self.picked = nil
            NSApp.sendAction(picked.action!, to: picked.target, from: picked)
        }
        pickedPlain = nil
    }
```

Three. In `take(_:)`, replace everything from its `guard` down to the end of the `.pickCurrent` case:

```swift
        guard let list, let key = NSEvent(cgEvent: event), let typed = key.characters else { return false }
        let shown = list.items.filter { $0.representedObject != nil && !$0.isHidden }
        switch ListKeys.keyPressed(typed, held: AppModel.modifiers(key.modifierFlags), searching: query != nil) {
        case .pick(let number):
            return close(picking: number <= shown.count ? shown[number - 1] : nil)
        case .pickCurrent:
            let highlighted = list.highlightedItem.flatMap { $0.isHidden ? nil : $0 }
            // No row can be highlighted from code, so Return on a search takes its top match.
            return close(picking: highlighted ?? (query == nil ? nil : shown.first))
```

with:

```swift
        guard let list, let key = NSEvent(cgEvent: event) else { return false }
        let flags = key.modifierFlags
        // Option changes what a key types: Option+1 is ¡. Asked only then, since a key another app
        // typed as text has that text in `characters` alone.
        guard let typed = flags.contains(.option) ? key.characters(byApplyingModifiers: flags.subtracting(.option)) : key.characters else { return false }
        let shown = list.items.filter { $0.representedObject != nil && !$0.isHidden }
        let outcome = ListKeys.keyPressed(typed, held: AppModel.modifiers(flags), searching: query != nil)
        switch outcome {
        case .pick(let number), .pickPlain(let number):
            return close(picking: number <= shown.count ? shown[number - 1] : nil, plain: outcome == .pickPlain(number))
        case .pickCurrent, .pickCurrentPlain:
            let highlighted = list.highlightedItem.flatMap { $0.isHidden ? nil : $0 }
            // No row can be highlighted from code, so Return on a search takes its top match.
            return close(picking: highlighted ?? (query == nil ? nil : shown.first), plain: outcome == .pickCurrentPlain)
```

The cases after it (`.startSearch`, `.type`, `.erase`, `.pass`) are unchanged.

Four. Replace `close(picking:)`, keeping its doc comment:

```swift
    private func close(picking row: NSMenuItem?, plain: Bool) -> Bool {
        guard let row, row.action != nil else { return false }
        picked = row
        pickedPlain = plain
        list?.cancelTrackingWithoutAnimation()
        return true
    }
```

Five. In `pick(_:)`, replace `model.pick(clip, paste: true)` with:

```swift
        // A click's Option is read from its own event: the action arrives after the menu's closing
        // animation, when the key may already be up.
        model.pick(clip, paste: true, plain: pickedPlain ?? (NSApp.currentEvent?.modifierFlags.contains(.option) == true))
```

A key pick never reads `NSApp.currentEvent`. That event is whatever the app handled last, which for a hotkey with Option in it could still carry Option.

- [ ] **Step 5: Build, then run the tests**

Run: `swift build 2>&1 | tail -5`

Expected: `Build complete!`

Run: `bash scripts/test.sh 2>&1 | tail -5`

Expected: the summary line reports 56 tests passed and none failed (53 after Task 1).

---

### Task 3: The README, then the checks in the running app

**Files:**

- Modify: `README.md`
- Modify: `docs/superpowers/specs/2026-11-25-vassago-design.md` (section 10's "Plain text" row, risk 13, and section 5.1 only if Step 5 runs)
- Modify: `Sources/Vassago/HistoryMenu.swift` (only if Step 5 runs)

**Interfaces:**

- Consumes: the finished feature of Tasks 1 and 2.
- Produces: nothing other tasks use.

- [ ] **Step 1: Document it in the README**

In `README.md`, under "Why Vassago", replace:

```markdown
**Text, images and files.** Text keeps its formatting, screenshots show a thumbnail, and copied files paste as files. The history survives a restart.
```

with:

```markdown
**Text, images and files.** Text keeps its formatting, or pastes without it when you hold Option. Screenshots show a thumbnail, and copied files paste as files. The history survives a restart.
```

Under "Using it", after the bullet that begins `- **A search ignores case and accents:**`, add:

```markdown
- **Paste without the formatting** by holding Option (⌥) as you pick: ⌥ with the digit, with Return, or with the click. During a search it is ⌥⌘ with the digit. The text arrives with no font, colour or link, and the clip keeps its formatting in the list for next time. Images and files paste as they always do. The keys need the Accessibility permission.
```

Run: `npx --yes markdownlint-cli2 README.md 2>&1 | tail -2`

Expected: `Summary: 0 issues in 0 files`

- [ ] **Step 2: Install the build (User step)**

Ask the user to confirm they are at the screen, and tell them the installed Vassago will restart. Then run:

`bash scripts/bundle.sh install 2>&1 | tail -5`

Expected: the script ends without an error and Vassago is in the menu bar again.

- [ ] **Step 3: Check it by hand (User step)**

Ask the user to do these in order and say what was pasted each time. Each copy below is the user's own and is recorded like any other. With the history at its limit it pushes out the oldest clip, so say so before they start.

| # | What the user does | What must be pasted |
| --- | --- | --- |
| 1 | In TextEdit, in a rich text document, copy a bold word. The hotkey, then `1`. | The word, bold |
| 2 | The hotkey, then Option+`1`. | The word, not bold |
| 3 | The hotkey, arrow down to the first clip, then Option+Return. | The word, not bold |
| 4 | The hotkey, then a click on the first clip with Option held. | The word, not bold |
| 5 | The hotkey, `/`, the first letters of the word, then Option+Command+`1`. | The word, not bold |
| 6 | The hotkey, then `1`. | The word, bold again |
| 7 | Click the menu bar item, then click the first clip with Option held. | The word, not bold |
| 8 | Take a screenshot to the clipboard. The hotkey, then Option+`1`. | The image |
| 9 | In the panel, set the hotkey to Control+Option+V. Press it, then click the bold word's clip without Option. Press it again, then its digit. Put the hotkey back. | The word, bold, both times |
| 10 | With Agares on and Vietnamese switched on: the hotkey, then Option with the bold word's digit. | The word, not bold |

Then read what the app recorded:

`/usr/bin/log show --predicate 'subsystem == "com.quyennguyenvu.vassago"' --last 20m --style compact | grep -F '[pick]' | grep -F 'put on the clipboard'`

Expected: eleven lines, one per pick, in the order of the table. The lines for rows 2, 3, 4, 5, 7 and 10 hold `as plain text`. The lines for rows 1, 6 and 8, and both lines for row 9, do not: row 8 is an image clip, which is never plain.

- [ ] **Step 4: Decide whether Step 5 is needed**

Skip Step 5 when rows 4, 7 and 9 all passed.

Run Step 5 when row 4 or row 7 pasted bold (the click's event did not carry Option), or when the click in row 9 pasted plain (the event was a stale one that did). A failure in any other row is a bug in Task 2: stop, and debug it from the log before going on.

- [ ] **Step 5: Only if Step 4 says so, read the keyboard at the click instead**

In `Sources/Vassago/HistoryMenu.swift`, in `pick(_:)`, replace the comment and the `model.pick` line of Task 2, Step 4 with:

```swift
        // shortcut: reads the keyboard when the action arrives, a third of a second after a click, so Option
        // let go sooner is missed. Read it in menuDidClose if that bites.
        model.pick(clip, paste: true, plain: pickedPlain ?? NSEvent.modifierFlags.contains(.option))
```

Run `swift build 2>&1 | tail -5` (expected: `Build complete!`), then, with the user at the screen, `bash scripts/bundle.sh install 2>&1 | tail -5`. Ask the user to repeat rows 4, 7 and 9 holding Option until the paste has landed, and read the log as in Step 3.

In the spec, section 5.1, replace the click's sub-bullet:

```markdown
  - Option held at a click does the same, in this list and in the menu bar item's. It is read from the click's own event: the menu's action arrives after the closing animation, when the key may already be up.
```

with (the date is the day of the check):

```markdown
  - Option held at a click does the same, in this list and in the menu bar item's. It is read from the keyboard when the menu's action arrives, about a third of a second after the click, so Option has to be held until the paste lands. The click's own event does not carry it (tried YYYY-MM-DD).
```

- [ ] **Step 6: Record what was found in the spec**

In `docs/superpowers/specs/2026-11-25-vassago-design.md`, section 10, put `Run on YYYY-MM-DD.` (the day of the check) at the start of the "Plain text" row's second cell, before `Bold text copied from`.

Then, in section 13, if Step 5 was skipped, delete the whole of item 13 (`13. **Pasting as plain text rests on two things not yet tried** …`): both held.

If Step 5 ran, replace item 13 with:

```markdown
13. **Option let go straight after a click is missed.** A plain pick by click reads the keyboard when the menu's action arrives, about a third of a second after the click (section 5.1). A pick by key has no such wait.
```

Run: `npx --yes markdownlint-cli2 docs/superpowers/specs/2026-11-25-vassago-design.md 2>&1 | tail -2`

Expected: `Summary: 0 issues in 0 files`

- [ ] **Step 7: Run the tests one last time**

Run: `bash scripts/test.sh 2>&1 | tail -5`

Expected: the summary line reports 56 tests passed and none failed.

- [ ] **Step 8: Commit checkpoint**

Stop. Ask the user to run `/grimoire:seal`, and offer this message:

```text
feat: paste a clip as plain text with Option held
```

Ask too whether this plan file should be deleted now that it has run, as the first plan was.
