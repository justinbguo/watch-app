import ImageIO
import UIKit

/// Photos decoded once, at screen size. Views ask for them on every render.
enum PhotoCache {
    /// Covers a full-width photo at 3x.
    static let maxPixels = 1_400

    private static let images: NSCache<NSData, UIImage> = {
        let cache = NSCache<NSData, UIImage>()
        cache.totalCostLimit = 80 * 1_024 * 1_024
        return cache
    }()

    static func image(from data: Data) -> UIImage? {
        let key = data as NSData
        if let cached = images.object(forKey: key) { return cached }
        guard let image = decode(data) else { return nil }
        images.setObject(image, forKey: key, cost: Int(image.size.width * image.size.height * image.scale * image.scale) * 4)
        return image
    }

    private static func decode(_ data: Data) -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return UIImage(data: data)
        }
        return UIImage(cgImage: image)
    }
}
