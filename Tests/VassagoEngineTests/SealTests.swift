import Testing
@testable import VassagoEngine

/// Stands in for the cipher: it can be undone, and `open` refuses what `seal` did not make.
private func seal(_ plain: [UInt8]) -> [UInt8] { [7] + plain.reversed() }
private func open(_ sealed: ArraySlice<UInt8>) -> [UInt8]? { sealed.first == 7 ? sealed.dropFirst().reversed() : nil }

private let text = Array("the password is hunter2".utf8)

@Test func aSealedFileOpensToWhatWasSealed() {
    let file = marked(seal(text))
    #expect(isSealed(file))
    #expect(unsealed(file, open: open) == text)
}

@Test func aFileFromBeforeSealingIsReadAsItIs() {
    // How the three kinds of file began before they were sealed: a binary plist, a PNG, the index. And an empty one.
    for plain in [Array("bplist00".utf8) + text, [0x89, 0x50, 0x4e, 0x47] + text, Array("[{\"id\": \"A\"}]".utf8), []] {
        #expect(!isSealed(plain))
        #expect(unsealed(plain, open: open) == plain)
        #expect(unsealed(plain, open: nil) == plain)
    }
}

@Test func aSealedFileIsNotReadWithoutAKey() {
    #expect(unsealed(marked(seal(text)), open: nil) == nil)
}

@Test func aSealedFileTheKeyDoesNotOpenIsNotRead() {
    #expect(unsealed(marked(text), open: open) == nil)
    // Cut short right after the mark.
    #expect(unsealed(marked([UInt8]()), open: open) == nil)
}

@Test func theCipherIsHandedTheFileWithoutItsMark() {
    var handed: [UInt8] = []
    _ = unsealed(marked(seal(text)), open: { handed = Array($0); return nil })
    #expect(handed == seal(text))
}
