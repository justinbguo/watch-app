import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

/// First guesses. Nobody has tuned these on real watch photos yet, so expect to move them.
enum PhotoCheckLimits {
    /// Extra room around the reticle, as a share of its side, so the case and lugs stay in the photo.
    static let reticleMargin: CGFloat = 0.2
    /// Extra room around a watch that Vision found in a library photo.
    static let subjectMargin: CGFloat = 0.12
    /// Smaller than this share of the photo is not a believable watch, so the whole photo is used.
    static let smallestSubject: CGFloat = 0.04
    /// Variance of the Laplacian on a 320 px gray copy. Lower means softer edges.
    static let sharpness = 40.0
    /// Gray level, out of 255, that counts as blown out.
    static let blownOut: UInt8 = 250
    /// Share of blown-out pixels in the middle of the photo that hides a dial.
    static let glareShare = 0.12
    static let minimumTextConfidence: Float = 0.4
    static let maxTextLines = 12
    static let longestSide = 1024
    static let jpegQuality = 0.78
}

/// Where the reticle sat over the preview when the shutter fired. Both use the preview's own points.
struct ReticleFrame: Equatable, Sendable {
    var preview: CGSize
    var reticle: CGRect
}

enum PhotoProblem: String, Equatable, Sendable {
    case glare
    case blur
}

struct PreparedWatchPhoto: Equatable, Sendable {
    enum Source: String, Sendable {
        case camera
        case library
    }

    /// Prepared for upload. Only the front photo is saved with the watch.
    var jpeg: Data
    var dialText: [String]
    var source: Source
    var problem: PhotoProblem?
}

/// Crops, reads and checks a photo on the phone, before any network call.
enum WatchPhotoPreparer {
    /// `nil` when the data is not a photo or the task was cancelled.
    static func prepare(_ data: Data, reticle: ReticleFrame?, isCaseback: Bool = false, preservesCrop: Bool = false) async -> PreparedWatchPhoto? {
        await runOffMain {
            guard !Task.isCancelled, let image = uprightImage(data) else { return nil }
            let size = CGSize(width: image.width, height: image.height)
            let area = reticle.map { cropRect(image: size, frame: $0) } ?? ((isCaseback || preservesCrop) ? CGRect(origin: .zero, size: size) : subjectRect(in: image, size: size))
            guard !Task.isCancelled, let cropped = image.cropping(to: area), let jpeg = jpegData(cropped) else { return nil }
            PhotoCache.prewarm(jpeg)
            guard !Task.isCancelled else { return nil }
            let text = isCaseback ? Array(recognizeText(in: cropped).prefix(20)) : dialText(in: cropped)
            guard !Task.isCancelled else { return nil }
            return PreparedWatchPhoto(
                jpeg: jpeg,
                dialText: text,
                source: reticle == nil ? .library : .camera,
                problem: grayPixels(cropped).flatMap { problem(in: $0) }
            )
        }
    }

    private static func runOffMain<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        let task = Task.detached(priority: .userInitiated, operation: work)
        return await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
    }

    // MARK: Crop

    /// The preview fills its frame, so it hides part of the photo on one axis.
    static func cropRect(image: CGSize, frame: ReticleFrame) -> CGRect {
        let whole = CGRect(origin: .zero, size: image)
        guard image.width > 0, image.height > 0, frame.preview.width > 0, frame.preview.height > 0 else { return whole }
        let scale = max(frame.preview.width / image.width, frame.preview.height / image.height)
        let hidden = CGSize(
            width: (image.width * scale - frame.preview.width) / 2,
            height: (image.height * scale - frame.preview.height) / 2
        )
        let area = frame.reticle.insetBy(
            dx: -frame.reticle.width * PhotoCheckLimits.reticleMargin,
            dy: -frame.reticle.height * PhotoCheckLimits.reticleMargin
        )
        return clamped(
            CGRect(
                x: (area.minX + hidden.width) / scale,
                y: (area.minY + hidden.height) / scale,
                width: area.width / scale,
                height: area.height / scale
            ),
            to: whole
        )
    }

    /// `subject` is a Vision box: shares of the photo, measured from the bottom left.
    static func cropRect(image: CGSize, subject: CGRect?) -> CGRect {
        let whole = CGRect(origin: .zero, size: image)
        guard let subject, subject.width * subject.height >= PhotoCheckLimits.smallestSubject else { return whole }
        let area = CGRect(
            x: subject.minX * image.width,
            y: (1 - subject.maxY) * image.height,
            width: subject.width * image.width,
            height: subject.height * image.height
        )
        return clamped(
            area.insetBy(
                dx: -area.width * PhotoCheckLimits.subjectMargin,
                dy: -area.height * PhotoCheckLimits.subjectMargin
            ),
            to: whole
        )
    }

    private static func clamped(_ rect: CGRect, to whole: CGRect) -> CGRect {
        let visible = rect.integral.intersection(whole)
        return visible.isNull || visible.width < 1 || visible.height < 1 ? whole : visible
    }

    private static func subjectRect(in image: CGImage, size: CGSize) -> CGRect {
        let request = VNGenerateObjectnessBasedSaliencyImageRequest()
        try? VNImageRequestHandler(cgImage: image).perform([request])
        let box = request.results?.first?.salientObjects?
            .map(\.boundingBox)
            .max { $0.width * $0.height < $1.width * $1.height }
        return cropRect(image: size, subject: box)
    }

    // MARK: Read

    private static func recognizeText(in image: CGImage) -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        // Correction turns names such as Nomos into dictionary words.
        request.usesLanguageCorrection = false
        try? VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? [])
            .compactMap { $0.topCandidates(1).first }
            .filter { $0.confidence >= PhotoCheckLimits.minimumTextConfidence }
            .map(\.string)
    }

    /// Empty when Vision reads nothing. The scan works without it.
    private static func dialText(in image: CGImage) -> [String] {
        keptLines(recognizeText(in: image))
    }

    /// Names first. A bezel's numbers can use up the whole limit before the model name is reached.
    static func keptLines(_ lines: [String]) -> [String] {
        let isName = { (line: String) in line.filter(\.isLetter).count >= 3 }
        return Array((lines.filter(isName) + lines.filter { !isName($0) }).prefix(PhotoCheckLimits.maxTextLines))
    }

    /// Reads reference-like codes from a caseback or lug photo, on device.
    static func readReferences(in data: Data) async -> [String] {
        await runOffMain {
            guard !Task.isCancelled, let image = uprightImage(data) else { return [] }
            guard !Task.isCancelled else { return [] }
            return extractReferences(from: recognizeText(in: image))
        }
    }

    /// Picks reference-like tokens from OCR lines: 4–24 chars, at least 3 digits, no plain years or water-resistance ratings.
    static func extractReferences(from lines: [String]) -> [String] {
        var found: [String] = []
        var seen: Set<String> = []
        let pattern = /[A-Za-z0-9][A-Za-z0-9.\-\/]{2,22}[A-Za-z0-9]/
        for line in lines {
            for match in line.matches(of: pattern) {
                let raw = String(match.output).uppercased()
                let digits = raw.filter(\.isNumber).count
                guard digits >= 3 else { continue }
                if raw.count == 4, raw.allSatisfy(\.isNumber), let year = Int(raw), (1900...2099).contains(year) { continue }
                if raw.hasSuffix("M") || raw.hasSuffix("FT") || raw.hasSuffix("ATM") || raw.hasSuffix("BAR") { continue }
                if seen.insert(raw).inserted { found.append(raw) }
            }
        }
        return Array(found.prefix(4))
    }

    // MARK: Check

    struct GrayPixels {
        var width: Int
        var height: Int
        var values: [UInt8]
    }

    /// Glare first: tilting the watch is the easier fix, and glare also softens edges.
    static func problem(in pixels: GrayPixels) -> PhotoProblem? {
        if glareShare(pixels) > PhotoCheckLimits.glareShare { return .glare }
        if sharpness(pixels) < PhotoCheckLimits.sharpness { return .blur }
        return nil
    }

    /// Looks only at the middle half, because a bright wall behind the watch is fine.
    static func glareShare(_ pixels: GrayPixels) -> Double {
        let columns = pixels.width / 4..<max(pixels.width * 3 / 4, pixels.width / 4 + 1)
        let rows = pixels.height / 4..<max(pixels.height * 3 / 4, pixels.height / 4 + 1)
        var blown = 0
        for y in rows {
            for x in columns where pixels.values[y * pixels.width + x] >= PhotoCheckLimits.blownOut { blown += 1 }
        }
        return Double(blown) / Double(columns.count * rows.count)
    }

    static func sharpness(_ pixels: GrayPixels) -> Double {
        guard pixels.width > 2, pixels.height > 2 else { return .infinity }
        var sum = 0.0
        var squares = 0.0
        var count = 0.0
        for y in 1..<(pixels.height - 1) {
            for x in 1..<(pixels.width - 1) {
                let index = y * pixels.width + x
                let sides = Int(pixels.values[index - 1]) + Int(pixels.values[index + 1])
                let ends = Int(pixels.values[index - pixels.width]) + Int(pixels.values[index + pixels.width])
                let edge = Double(sides + ends - 4 * Int(pixels.values[index]))
                sum += edge
                squares += edge * edge
                count += 1
            }
        }
        let mean = sum / count
        return squares / count - mean * mean
    }

    static func grayPixels(_ image: CGImage) -> GrayPixels? {
        let scale = min(1, 320 / CGFloat(max(image.width, image.height)))
        let width = max(1, Int(CGFloat(image.width) * scale))
        let height = max(1, Int(CGFloat(image.height) * scale))
        var values = [UInt8](repeating: 0, count: width * height)
        let isDrawn = values.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return isDrawn ? GrayPixels(width: width, height: height, values: values) : nil
    }

    // MARK: Image data

    /// Camera photos store their rotation as a tag. The crop needs it applied first.
    private static func uprightImage(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 4032
        ] as CFDictionary)
    }

    private static func jpegData(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, [
            kCGImageDestinationLossyCompressionQuality: PhotoCheckLimits.jpegQuality,
            // ImageIO enlarges a smaller photo up to this size, so never pass more than it has.
            kCGImageDestinationImageMaxPixelSize: min(PhotoCheckLimits.longestSide, max(image.width, image.height))
        ] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
