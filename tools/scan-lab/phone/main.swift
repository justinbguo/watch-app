// Runs the app's own crop and text reading over a folder of photos.
// Usage: phone <photo folder> <output folder>
import Foundation

let input = URL(fileURLWithPath: CommandLine.arguments[1]), output = URL(fileURLWithPath: CommandLine.arguments[2])
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
var texts: [String: [String]] = [:]
let photos = try FileManager.default.contentsOfDirectory(at: input, includingPropertiesForKeys: nil)
    .filter { $0.pathExtension == "jpg" }
for photo in photos {
    guard let ready = await WatchPhotoPreparer.prepare(try Data(contentsOf: photo), reticle: nil) else { continue }
    try ready.jpeg.write(to: output.appendingPathComponent(photo.lastPathComponent))
    texts[photo.lastPathComponent] = ready.dialText
}
let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
try encoder.encode(texts).write(to: output.appendingPathComponent("text.json"))
print("\(texts.count) of \(photos.count) photos, \(texts.values.filter { !$0.isEmpty }.count) with text")
