import UIKit

enum FeedMediaError: Error, Equatable {
    case unsupportedType
    case tooLarge
    case unreadable
}

/// Wrist-shot bytes ready for `create-upload-url` and `feed-photos`.
struct PreparedFeedPhoto: Equatable {
    var data: Data
    var contentType: String
    var byteSize: Int { data.count }
}

enum FeedMedia {
    static let bucket = "feed-photos"
    static let maxBytes = 10 * 1_024 * 1_024
    static let maxPixel: CGFloat = 1_600
    static let jpegQuality: CGFloat = 0.82

    static let allowedContentTypes: Set<String> = [
        "image/jpeg", "image/png", "image/webp", "image/heic"
    ]

    /// Storage paths are `<user id>/<file>`. Local files stay a single path component.
    static func localFileName(for path: String) -> String {
        path.replacingOccurrences(of: "/", with: "_")
    }

    static func detectContentType(_ data: Data) -> String? {
        let bytes = [UInt8](data.prefix(12))
        guard bytes.count >= 12 else { return nil }
        if bytes[0] == 0xff, bytes[1] == 0xd8, bytes[2] == 0xff { return "image/jpeg" }
        if bytes[0] == 0x89, bytes[1] == 0x50, bytes[2] == 0x4e, bytes[3] == 0x47 { return "image/png" }
        if bytes[0] == 0x52, bytes[1] == 0x49, bytes[2] == 0x46, bytes[3] == 0x46,
           bytes[8] == 0x57, bytes[9] == 0x45, bytes[10] == 0x42, bytes[11] == 0x50 {
            return "image/webp"
        }
        if bytes[4] == 0x66, bytes[5] == 0x74, bytes[6] == 0x79, bytes[7] == 0x70 {
            let brand = String(bytes: bytes[8..<12], encoding: .ascii) ?? ""
            if ["heic", "heix", "hevc", "mif1", "msf1"].contains(brand) { return "image/heic" }
        }
        return nil
    }

    /// Rejects unknown types, then resizes and re-encodes as JPEG under the bucket cap.
    static func prepareForUpload(_ data: Data) throws -> PreparedFeedPhoto {
        guard let detected = detectContentType(data), allowedContentTypes.contains(detected) else {
            throw FeedMediaError.unsupportedType
        }
        guard data.count <= maxBytes else { throw FeedMediaError.tooLarge }
        guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else {
            throw FeedMediaError.unreadable
        }
        let longest = max(image.size.width, image.size.height)
        let scale = longest > maxPixel ? maxPixel / longest : 1
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        guard let jpeg = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: jpegQuality, actions: { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }) else {
            throw FeedMediaError.unreadable
        }
        guard jpeg.count <= maxBytes else { throw FeedMediaError.tooLarge }
        return PreparedFeedPhoto(data: jpeg, contentType: "image/jpeg")
    }
}
