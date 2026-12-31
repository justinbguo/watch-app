import CoreVideo
import Foundation
import Vision

/// On-device watch-in-frame check. No network. Target under 300 ms per frame.
enum WatchInFrame {
    /// Same floor the library crop uses: smaller than this is not a believable watch.
    static let minimumShare = PhotoCheckLimits.smallestSubject

    static func containsWatch(box: CGRect?) -> Bool {
        guard let box else { return false }
        return box.width * box.height >= minimumShare
    }

    static func detect(pixelBuffer: CVPixelBuffer) -> Bool {
        let request = VNGenerateObjectnessBasedSaliencyImageRequest()
        try? VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right).perform([request])
        let box = request.results?.first?.salientObjects?
            .map(\.boundingBox)
            .max { $0.width * $0.height < $1.width * $1.height }
        return containsWatch(box: box)
    }
}
