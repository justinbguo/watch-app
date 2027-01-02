import CoreVideo
import Foundation
import Vision

enum ScanFraming: Equatable {
    case searching, moveCloser, center, ready

    var caption: String {
        switch self {
        case .searching: "Align watch dial"
        case .moveCloser: "Move a little closer"
        case .center: "Center the watch"
        case .ready: "Hold steady"
        }
    }
}

/// On-device watch-in-frame check. No network. Target under 300 ms per frame.
enum WatchInFrame {
    /// Same floor the library crop uses: smaller than this is not a believable watch.
    static let minimumShare = PhotoCheckLimits.smallestSubject

    static func containsWatch(box: CGRect?) -> Bool {
        guard let box else { return false }
        return box.width * box.height >= minimumShare
    }

    static func detect(pixelBuffer: CVPixelBuffer) -> Bool {
        guidance(pixelBuffer: pixelBuffer, frame: nil) == .ready
    }

    /// Saliency provides positioning advice, never an identification or a sharpness claim.
    static func guidance(box: CGRect?, image: CGSize, frame: ReticleFrame?) -> ScanFraming {
        guard let box, image.width > 0, image.height > 0 else { return .searching }
        guard let frame, frame.preview.width > 0, frame.preview.height > 0 else {
            return containsWatch(box: box) ? .ready : .moveCloser
        }
        let scale = max(frame.preview.width / image.width, frame.preview.height / image.height)
        let subject = CGRect(x: box.minX * image.width * scale - (image.width * scale - frame.preview.width) / 2,
                             y: (1 - box.maxY) * image.height * scale - (image.height * scale - frame.preview.height) / 2,
                             width: box.width * image.width * scale, height: box.height * image.height * scale)
        let target = frame.reticle
        guard target.width > 0, target.height > 0 else { return .searching }
        let center = CGPoint(x: subject.midX, y: subject.midY)
        guard target.insetBy(dx: target.width * 0.2, dy: target.height * 0.2).contains(center) else { return .center }
        guard min(subject.width / target.width, subject.height / target.height) >= 0.28 else { return .moveCloser }
        return .ready
    }

    static func guidance(pixelBuffer: CVPixelBuffer, frame: ReticleFrame?) -> ScanFraming {
        let request = VNGenerateObjectnessBasedSaliencyImageRequest()
        try? VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right).perform([request])
        let box = request.results?.first?.salientObjects?
            .map(\.boundingBox)
            .max { $0.width * $0.height < $1.width * $1.height }
        // Vision's .right orientation swaps the buffer axes into portrait preview coordinates.
        return guidance(box: box,
                        image: CGSize(width: CVPixelBufferGetHeight(pixelBuffer), height: CVPixelBufferGetWidth(pixelBuffer)),
                        frame: frame)
    }
}
