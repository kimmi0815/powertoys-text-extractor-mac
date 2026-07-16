import Foundation

private struct IconEntry {
    let type: String
    let filename: String
}

private func appendBigEndian(_ value: UInt32, to data: inout Data) {
    var bigEndian = value.bigEndian
    withUnsafeBytes(of: &bigEndian) { data.append(contentsOf: $0) }
}

guard CommandLine.arguments.count == 3 else {
    FileHandle.standardError.write(Data("Usage: build-icon.swift <iconset> <output.icns>\n".utf8))
    exit(2)
}

private let iconsetURL = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
private let outputURL = URL(fileURLWithPath: CommandLine.arguments[2])
private let entries = [
    IconEntry(type: "icp4", filename: "icon_16x16.png"),
    IconEntry(type: "icp5", filename: "icon_32x32.png"),
    IconEntry(type: "icp6", filename: "icon_32x32@2x.png"),
    IconEntry(type: "ic07", filename: "icon_128x128.png"),
    IconEntry(type: "ic08", filename: "icon_256x256.png"),
    IconEntry(type: "ic09", filename: "icon_512x512.png"),
    IconEntry(type: "ic10", filename: "icon_512x512@2x.png")
]

var chunks = Data()
for entry in entries {
    let pngURL = iconsetURL.appendingPathComponent(entry.filename)
    let png = try Data(contentsOf: pngURL)
    chunks.append(contentsOf: entry.type.utf8)
    appendBigEndian(UInt32(png.count + 8), to: &chunks)
    chunks.append(png)
}

var output = Data("icns".utf8)
appendBigEndian(UInt32(chunks.count + 8), to: &output)
output.append(chunks)
try output.write(to: outputURL, options: .atomic)
