import CryptoKit
import Foundation
import VassagoEngine

/// A clip's data as it sat on the clipboard: for each clipboard item, its types and their data.
typealias Payload = [[String: Data]]

/// The files under ~/Library/Application Support/Vassago, sealed with a key that only this Mac can rebuild.
/// Used only on the clipboard queue, apart from `thumbnail(of:)`, which the main thread calls.
final class Store {
    private static let clips = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Vassago/clips", isDirectory: true)
    private static let index = clips.deletingLastPathComponent().appendingPathComponent("index.json")

    /// The key the files are sealed with. Nil on a Mac with no Secure Enclave, where they are stored plain.
    /// It is agreed between a private key that never leaves this Mac's Secure Enclave and a public key made
    /// once, both kept in the file `key`, so a copy of the folder opens on no other Mac.
    private static let key: SymmetricKey? = {
        guard SecureEnclave.isAvailable else {
            Diagnostics.note("[store] this Mac has no Secure Enclave: the history is stored unencrypted")
            return nil
        }
        let file = clips.deletingLastPathComponent().appendingPathComponent("key")
        do {
            if let saved = try? PropertyListDecoder().decode([Data].self, from: Data(contentsOf: file)), saved.count == 2 {
                do {
                    let enclave = try SecureEnclave.P256.KeyAgreement.PrivateKey(dataRepresentation: saved[0])
                    return try agreed(enclave, P256.KeyAgreement.PublicKey(rawRepresentation: saved[1]))
                } catch {
                    // As after a move to another Mac. What the old key sealed cannot be read, and `load` clears it away.
                    Diagnostics.note("[store] the key could not be opened, the history starts over with a new one: \(Diagnostics.cause(error))")
                }
            }
            // Usable for as long as the user is logged in, a locked screen included.
            let access = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, .privateKeyUsage, nil)!
            let enclave = try SecureEnclave.P256.KeyAgreement.PrivateKey(accessControl: access)
            let other = P256.KeyAgreement.PrivateKey().publicKey
            // Saved before anything is sealed with it.
            try PropertyListEncoder().encode([enclave.dataRepresentation, other.rawRepresentation]).write(to: file, options: .atomic)
            Diagnostics.note("[store] made a new key")
            return try agreed(enclave, other)
        } catch {
            Diagnostics.note("[store] no key could be made, the history is stored unencrypted: \(Diagnostics.cause(error))")
            return nil
        }
    }()

    private static func agreed(_ enclave: SecureEnclave.P256.KeyAgreement.PrivateKey, _ other: P256.KeyAgreement.PublicKey) throws -> SymmetricKey {
        try enclave.sharedSecretFromKeyAgreement(with: other)
            .hkdfDerivedSymmetricKey(using: SHA256.self, salt: Data(), sharedInfo: Data("Vassago clips".utf8), outputByteCount: 32)
    }

    private let files = FileManager.default

    init() {
        try? files.createDirectory(at: Self.clips, withIntermediateDirectories: true)
        // Only this account may read what was copied.
        try? files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: Self.clips.deletingLastPathComponent().path)
    }

    /// The thumbnail as a PNG. Nil when the clip has none.
    static func thumbnail(of id: String) -> Data? {
        try? contents(of: thumbnailFile(of: id))
    }

    private static func thumbnailFile(of id: String) -> URL {
        clips.appendingPathComponent(id + ".png")
    }

    private static func data(of id: String) -> URL {
        clips.appendingPathComponent(id + ".plist")
    }

    /// What goes to disk for `data`: the mark, then AES-GCM's nonce, ciphertext and tag.
    private static func sealed(_ data: Data) throws -> Data {
        guard let key else { return data }
        // `combined` is nil only for a nonce of another length than the default one used here.
        return marked(try AES.GCM.seal(data, using: key).combined!)
    }

    /// What a file holds, opened if it is sealed.
    private static func contents(of url: URL) throws -> Data {
        let open = key.map { key in { (sealed: Data) in try? AES.GCM.open(AES.GCM.SealedBox(combined: sealed), using: key) } }
        guard let data = unsealed(try Data(contentsOf: url), open: open) else { throw CocoaError(.fileReadCorruptFile) }
        return data
    }

    /// The clips kept from the last run, less those whose data is gone. Files that no clip names are deleted.
    func load() -> [Clip] {
        var index: [Clip] = []
        do {
            index = try JSONDecoder().decode([Clip].self, from: Self.contents(of: Self.index))
        } catch {
            // NSCocoaErrorDomain 260 is no file yet, as on a first launch. Anything else lost the history:
            // 259 is an index the key does not open.
            Diagnostics.note("[store] index not read: \(Diagnostics.cause(error))")
        }
        // A folder that cannot be listed is left alone, not taken for empty.
        guard let names = try? files.contentsOfDirectory(atPath: Self.clips.path) else {
            Diagnostics.note("[store] the clips folder could not be listed · \(index.count) clips in the index")
            return index
        }
        let kept = reconcile(index: index, files: Set(names))
        for name in kept.strays {
            try? files.removeItem(at: Self.clips.appendingPathComponent(name))
        }
        sealPlain(Set(names).subtracting(kept.strays).map(Self.clips.appendingPathComponent) + [Self.index])
        Diagnostics.note("[store] loaded \(kept.clips.count) clips · \(index.count - kept.clips.count) without data dropped · \(kept.strays.count) stray files deleted")
        return kept.clips
    }

    /// Seals the files written before sealing, so that what they hold leaves the disk at this launch
    /// and not when each is next written.
    private func sealPlain(_ urls: [URL]) {
        guard Self.key != nil else { return }
        var count = 0
        for url in urls {
            // Mapped, so telling that a file is sealed already reads only its first page.
            guard let data = try? Data(contentsOf: url, options: .mappedIfSafe), !isSealed(data) else { continue }
            do {
                try Self.sealed(data).write(to: url, options: .atomic)
                count += 1
            } catch {
                Diagnostics.note("[store] a file from before sealing was not sealed: \(Diagnostics.cause(error))")
            }
        }
        if count > 0 { Diagnostics.note("[store] sealed \(count) files written before sealing") }
    }

    /// False when the data could not be written. Nothing is left behind then.
    func write(_ payload: Payload, thumbnail: Data?, id: String) -> Bool {
        do {
            let data = try PropertyListSerialization.data(fromPropertyList: payload, format: .binary, options: 0)
            try Self.sealed(data).write(to: Self.data(of: id), options: .atomic)
            try thumbnail.map(Self.sealed)?.write(to: Self.thumbnailFile(of: id), options: .atomic)
            return true
        } catch {
            Diagnostics.note("[store] clip \(id.prefix(8)) not written: \(Diagnostics.cause(error))")
            delete([id])
            return false
        }
    }

    func save(_ clips: [Clip]) {
        do {
            try Self.sealed(JSONEncoder().encode(clips)).write(to: Self.index, options: .atomic)
        } catch {
            Diagnostics.note("[store] index not saved: \(Diagnostics.cause(error))")
        }
    }

    func delete(_ ids: [String]) {
        for id in ids {
            try? files.removeItem(at: Self.data(of: id))
            try? files.removeItem(at: Self.thumbnailFile(of: id))
        }
    }

    func payload(of id: String) -> Payload? {
        guard let data = try? Self.contents(of: Self.data(of: id)) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? Payload
    }

    /// The same for two copies of the same content, whatever order their types came in.
    static func digest(of payload: Payload) -> String {
        var hash = SHA256()
        for item in payload {
            for type in item.keys.sorted() {
                hash.update(data: Data(type.utf8))
                hash.update(data: item[type]!)
            }
        }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
