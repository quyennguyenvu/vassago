/// What a sealed file begins with. None of the files began so before sealing: a binary plist, a PNG, a JSON array.
private let mark = Array("VSG1".utf8)

public func isSealed<Bytes: Collection>(_ file: Bytes) -> Bool where Bytes.Element == UInt8 {
    file.starts(with: mark)
}

/// What rests on disk for a file the cipher has sealed: the mark, then the cipher's bytes.
public func marked<Bytes: RangeReplaceableCollection>(_ sealed: Bytes) -> Bytes where Bytes.Element == UInt8 {
    mark + sealed
}

/// What a file holds. One without the mark was written before sealing, or on a Mac with no key, and is
/// returned as it is. Otherwise it is what `open`, the cipher, makes of the bytes after the mark: nil
/// when it cannot open them, and when there is no `open` because there is no key.
public func unsealed<Bytes: Collection>(_ file: Bytes, open: ((Bytes.SubSequence) -> Bytes?)?) -> Bytes? where Bytes.Element == UInt8 {
    guard isSealed(file) else { return file }
    return open?(file.dropFirst(mark.count))
}
