import AppKit
import ImageIO
import UniformTypeIdentifiers
import VassagoEngine

/// Watches the clipboard, records what is copied, and puts a clip back.
/// Everything that touches the clipboard or the disk runs on one background queue, never on the main thread.
final class Clipboard {
    /// What macOS lets Vassago do with the clipboard when nobody pressed Paste.
    enum Access: String {
        case allowed, neverAsked = "never asked", notAllowed = "NOT ALLOWED"
    }

    /// Privacy & Security → Paste from Other Apps.
    static let settingsPane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Pasteboard")!

    /// macOS 15.4 and later ask the user before an app reads the clipboard on its own.
    static var access: Access {
        guard #available(macOS 15.4, *) else { return .allowed }
        switch NSPasteboard.general.accessBehavior {
        case .alwaysAllow: return .allowed
        case .default: return .neverAsked
        default: return .notAllowed
        }
    }

    /// Called on the main thread with the clips, newest first, whenever they change.
    var onChange: ([Clip]) -> Void = { _ in }

    private static let own = NSPasteboard.PasteboardType(ownMarker)
    private static let largest = 20_000_000

    private let queue = DispatchQueue(label: "com.quyennguyenvu.vassago.clipboard", qos: .utility)
    private let pasteboard = NSPasteboard.general
    private let store = Store()
    private var history = History()
    private var timer: DispatchSourceTimer?
    private var seen = 0
    /// The change last found with nothing on the clipboard, so the wait for its data is noted once.
    private var foundEmpty = 0
    /// The longest wait between two looks since one was last noted, and when that was.
    private var longestGap = 0.0
    private var gapNoted = Date.distantPast
    private var recording = false
    private var expiry = Expiry()
    /// Seconds the clipboard may hold the same thing before it is emptied. Nil never empties it.
    private var clearAfter: Double?
    /// Seconds from the private copy's shortcut in which no clipboard change is read.
    static let privateWindow = 5.0
    /// Until then no change is read: a private copy is landing.
    private var privateUntil = Date.distantPast

    /// Loads the saved clips and starts watching. The limits take effect with the next clip recorded.
    func start(maxCount: Int, maxBytes: Int) {
        queue.async { [self] in
            history = History(clips: store.load(), maxCount: maxCount, maxBytes: maxBytes)
            publish()
            // What is already on the clipboard is not recorded.
            seen = pasteboard.changeCount
            Diagnostics.note("[clip] watching from change \(seen) · limits \(maxCount) clips, \(maxBytes) bytes")
            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.schedule(deadline: .now() + 0.3, repeating: 0.3)
            timer.setEventHandler { [weak self] in self?.poll() }
            timer.resume()
            self.timer = timer
        }
    }

    /// Whether a change is read: the history is switched on and macOS allows the read.
    func setRecording(_ on: Bool) {
        queue.async { [self] in
            if on != recording { Diagnostics.note("[clip] recording \(on ? "on" : "off")") }
            recording = on
        }
    }

    /// How long the Mac's clipboard may hold the same thing before it is emptied. 0 never empties it.
    func setClearing(afterMinutes minutes: Int) {
        queue.async { self.clearAfter = minutes > 0 ? Double(minutes) * 60 : nil }
    }

    /// One read, made so that macOS shows its prompt and lists Vassago in System Settings.
    func ask() {
        queue.async { [self] in
            _ = pasteboard.string(forType: .string)
            Diagnostics.note("[perm] made the one read that asks macOS for clipboard access")
        }
    }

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

    /// Puts plain text on the clipboard without recording it: the diagnostics report.
    func put(text: String) {
        queue.async { [self] in
            let item = NSPasteboardItem()
            item.setString(text, forType: .string)
            item.setString("1", forType: Self.own)
            pasteboard.clearContents()
            pasteboard.writeObjects([item])
        }
    }

    /// Opens the window in which no change is read, then has the app in front copy. Without `press` the
    /// user presses Command+C: there is no Accessibility to do it with.
    func copyPrivately(press: Bool) {
        queue.async { [self] in
            // The window first, and on this queue, so no look falls between it and the copy.
            privateUntil = Date().addingTimeInterval(Self.privateWindow)
            guard press else { return }
            // A Command+C posted while the shortcut is still held copies nothing: wait for its keys, 2 seconds at most.
            let asked = Date()
            while Self.shortcutHeld, Date().timeIntervalSince(asked) < 2 { usleep(10_000) }
            // Read before the press: the C it posts counts as held too.
            let held = Self.shortcutHeld
            Self.press(8)
            Diagnostics.note("[clip] Command+C posted \(Int(Date().timeIntervalSince(asked) * 1000)) ms after the shortcut\(held ? ", still held" : "")")
        }
    }

    /// C is down, or a modifier other than Command.
    private static var shortcutHeld: Bool {
        CGEventSource.keyState(.combinedSessionState, key: 8)
            || !CGEventSource.flagsState(.combinedSessionState).isDisjoint(with: [.maskShift, .maskControl, .maskAlternate])
    }

    func delete(_ clip: Clip) {
        queue.async { [self] in
            let gone = history.remove(id: clip.id).map { [$0] } ?? []
            Diagnostics.note("[history] \(clip.kind.rawValue) \(clip.id.prefix(8)) \(gone.isEmpty ? "was to be deleted, but is not in the history" : "deleted") · \(history.clips.count) kept")
            drop(gone)
        }
    }

    func clear() {
        queue.async { [self] in
            let gone = history.removeAll()
            Diagnostics.note("[history] cleared \(gone.count) clips")
            drop(gone)
        }
    }

    /// New limits for the history. The clips now over them are deleted.
    func setLimits(maxCount: Int, maxBytes: Int) {
        queue.async { [self] in
            let gone = history.limit(maxCount: maxCount, maxBytes: maxBytes)
            Diagnostics.note("[history] limits \(maxCount) clips, \(maxBytes) bytes pushed out \(gone.count) · \(history.clips.count) kept")
            drop(gone)
        }
    }

    /// Presses Command with V (key 9) or C (key 8) in the app in front. macOS ignores it unless Accessibility is granted.
    static func press(_ key: CGKeyCode) {
        let source = CGEventSource(stateID: .combinedSessionState)
        for keyDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: keyDown) else {
                Diagnostics.note(key == 9 ? "[pick] macOS made no key event for Command+V" : "[clip] macOS made no key event for Command+C")
                return
            }
            event.flags = .maskCommand
            event.post(tap: .cgSessionEventTap)
        }
    }

    /// One look, timed: a late or slow one is how two quick copies become one clip.
    private func poll() {
        let started = Date()
        longestGap = max(longestGap, Diagnostics.looked(at: started))
        // At most once a minute: looks held back by macOS would otherwise write a line each.
        if longestGap > 2, started.timeIntervalSince(gapNoted) > 60 {
            Diagnostics.note("[clip] no look at the clipboard for \(Int(longestGap)) s")
            longestGap = 0
            gapNoted = started
        }
        look()
        let ms = Int(Date().timeIntervalSince(started) * 1000)
        if ms > 100 { Diagnostics.note("[clip] slow look: \(ms) ms") }
    }

    private func look() {
        let count = pasteboard.changeCount
        // By the wall clock, so the hours the Mac sleeps count too.
        if expiry.check(count: count, at: Date().timeIntervalSinceReferenceDate, after: clearAfter) {
            // Emptying moves the counter; marked as seen, it is not taken for a copy.
            seen = pasteboard.clearContents()
            expiry.emptied(count: seen)
            Diagnostics.note("[clip] emptied the clipboard, unchanged for \(Int((clearAfter ?? 0) / 60)) min · now change \(seen)")
            return
        }
        guard count != seen else { return }
        // A private copy: taken as seen with nothing of it read, not even its types.
        guard Date() >= privateUntil else {
            Diagnostics.note("[clip] change \(count) not read: private copy")
            seen = count
            return
        }
        guard recording else {
            Diagnostics.note("[clip] change \(count) not read: recording is off")
            seen = count
            return
        }
        // A copying app clears the clipboard, which moves the counter, and writes a moment later
        // without moving it again. So an empty clipboard is looked at again on the next tick.
        guard let types = pasteboard.types, !types.isEmpty else {
            if foundEmpty != count { Diagnostics.note("[clip] change \(count): nothing on the clipboard yet, looking again") }
            foundEmpty = count
            return
        }
        seen = count
        guard let (payload, clip, thumbnail) = read(change: count) else { return }
        // Data first and the index after, so the index never names data that is not there.
        guard store.write(payload, thumbnail: thumbnail, id: clip.id) else { return }
        let gone = history.add(clip)
        let kept = Set(payload.flatMap(\.keys)).sorted().joined(separator: ", ")
        Diagnostics.note("[clip] change \(count) recorded as \(clip.kind.rawValue) \(clip.id.prefix(8)) · \(clip.bytes) bytes in \(payload.count) items · \(kept) · from \(Diagnostics.front) · pushed out \(gone.count) · \(history.clips.count) kept")
        drop(gone)
    }

    /// Notes why a change is not kept, by the names of its types and never by what it holds.
    private func skip(_ change: Int, _ why: String) -> (Payload, Clip, Data?)? {
        Diagnostics.note("[clip] change \(change) skipped: \(why) · from \(Diagnostics.front)")
        return nil
    }

    /// Saves the index, deletes the files of the clips that left, and tells the main thread.
    private func drop(_ gone: [Clip]) {
        store.save(history.clips)
        store.delete(gone.map(\.id))
        publish()
    }

    private func publish() {
        let clips = history.clips
        DispatchQueue.main.async { self.onChange(clips) }
    }

    /// What is on the clipboard as a clip to keep, or nil when it is to be skipped.
    private func read(change: Int) -> (Payload, Clip, Data?)? {
        let offered = (pasteboard.types ?? []).map(\.rawValue)
        if let marker = skipMarker(among: offered) { return skip(change, "marked \(marker)") }
        var payload: Payload = []
        var files: [URL] = []
        var text: String?
        var image: Data?
        for item in pasteboard.pasteboardItems ?? [] {
            var kept: [String: Data] = [:]
            let string = item.string(forType: .string)
            let hasText = string.map { !$0.allSatisfy(\.isWhitespace) } ?? false
            if let reference = item.data(forType: .fileURL), let url = URL(dataRepresentation: reference, relativeTo: nil) {
                // Finder copies a reference by file id; the path form has the file's name.
                files.append((url as NSURL).filePathURL ?? url)
                kept[NSPasteboard.PasteboardType.fileURL.rawValue] = reference
                if hasText { kept[NSPasteboard.PasteboardType.string.rawValue] = item.data(forType: .string) }
            } else {
                if hasText {
                    for type in [.string, .rtf, .html] as [NSPasteboard.PasteboardType] {
                        kept[type.rawValue] = item.data(forType: type)
                    }
                    text = text ?? string
                }
                if let png = item.data(forType: .png) ?? item.data(forType: .tiff).flatMap(Self.converted) {
                    kept[NSPasteboard.PasteboardType.png.rawValue] = png
                    image = image ?? png
                }
            }
            if !kept.isEmpty { payload.append(kept) }
        }
        let bytes = payload.reduce(0) { $0 + $1.values.reduce(0) { $0 + $1.count } }
        guard !payload.isEmpty else {
            return skip(change, "nothing to keep among \(offered.map(DiagnosticLog.clean).joined(separator: ", "))")
        }
        guard bytes <= Self.largest else { return skip(change, "\(bytes) bytes, and the most kept is \(Self.largest)") }

        let kind: Clip.Kind
        let title: String
        var thumbnail: Data?
        if let first = files.first {
            kind = .files
            title = files.count == 1 ? first.lastPathComponent : "\(first.lastPathComponent) and \(files.count - 1) more"
            thumbnail = Self.icon(of: first)
        } else if let text {
            // Office apps add a picture of the text they copy, so text decides before an image does.
            kind = .text
            title = VassagoEngine.title(forText: text)
        } else {
            guard let image, let source = CGImageSourceCreateWithData(image as CFData, nil),
                  let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let width = properties[kCGImagePropertyPixelWidth] as? Int,
                  let height = properties[kCGImagePropertyPixelHeight] as? Int else {
                return skip(change, "its image could not be read")
            }
            kind = .image
            title = "Image \(width) × \(height)"
            // At most 128 pixels on its longer side.
            let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 128] as [CFString: Any]
            thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary).flatMap(Self.encoded)
        }
        let clip = Clip(id: UUID().uuidString, kind: kind, title: title, bytes: bytes, digest: Store.digest(of: payload))
        return (payload, clip, thumbnail)
    }

    /// PNG data for an image in another format, or nil if it cannot be read.
    private static func converted(_ data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil).flatMap(encoded)
    }

    private static func encoded(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }

    /// The file's Finder icon, 64 pixels square.
    private static func icon(of file: URL) -> Data? {
        var frame = CGRect(x: 0, y: 0, width: 64, height: 64)
        return NSWorkspace.shared.icon(forFile: file.path).cgImage(forProposedRect: &frame, context: nil, hints: nil).flatMap(encoded)
    }
}
