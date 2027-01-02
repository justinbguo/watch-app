import Foundation

enum ScanEvidenceCopy {
    static func summary(modelID: String?, reference: String?) -> String {
        if let reference, !reference.isEmpty { return "Reference recorded · \(reference)" }
        return modelID == nil ? "Watch described · Not in the catalog" : "Model identified · Reference unconfirmed"
    }
}
