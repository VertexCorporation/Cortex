import Foundation
import ImageIO
import UIKit

// Built into both Runner and the extension. Publish one protected, atomic
// file per share so interrupted writes never pair the wrong image and text.
struct SharedDraft: Codable {
    let text: String
    let image: Data?

    static func jpeg(_ source: CGImageSource?) throws -> Data {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2560
        ]
        guard let source = source,
              let bitmap = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let data = UIImage(cgImage: bitmap).jpegData(compressionQuality: 0.92)
        else { throw CocoaError(.fileReadCorruptFile) }
        return data
    }

    private static func contents() throws -> (URL, [URL]) {
        let fm = FileManager.default
        guard let group = fm.containerURL(forSecurityApplicationGroupIdentifier: "group.com.vertex.cortex")
        else { throw CocoaError(.fileNoSuchFile) }
        var dir = group.appendingPathComponent("SystemDrafts", isDirectory: true)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try dir.setResourceValues(attributes)
        let items = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.creationDateKey])
            .filter { url in
                guard url.pathExtension == "draft" else { return false }
                if let date = try? url.resourceValues(forKeys: [.creationDateKey]).creationDate,
                   date.timeIntervalSinceNow < -86400 {
                    try? fm.removeItem(at: url)
                    return false
                }
                return true
            }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        return (dir, items)
    }

    func save() throws {
        let (dir, items) = try Self.contents()
        guard items.count < 8 else { throw CocoaError(.fileWriteOutOfSpace) }
        let name = "\(Int64(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString).draft"
        let draft = SharedDraft(text: String(text.prefix(32000)), image: image)
        try JSONEncoder().encode(draft).write(to: dir.appendingPathComponent(name),
                                              options: [.atomic, .completeFileProtection])
    }

    static func take() throws -> [String: String]? {
        let fm = FileManager.default
        let (_, files) = try contents()
        for file in files {
            let data = try Data(contentsOf: file)
            guard let draft = try? JSONDecoder().decode(Self.self, from: data) else {
                try fm.removeItem(at: file)
                continue
            }
            var result = ["text": draft.text]
            if let image = draft.image {
                let dir = fm.temporaryDirectory.appendingPathComponent("cortex-imports", isDirectory: true)
                try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                for old in try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.creationDateKey]) {
                    if let date = try? old.resourceValues(forKeys: [.creationDateKey]).creationDate,
                       date.timeIntervalSinceNow < -86400 { try? fm.removeItem(at: old) }
                }
                let dest = dir.appendingPathComponent(UUID().uuidString + ".jpg")
                try image.write(to: dest, options: [.atomic, .completeFileProtection])
                result["image"] = dest.path
            }
            try fm.removeItem(at: file)
            return result
        }
        return nil
    }
}
