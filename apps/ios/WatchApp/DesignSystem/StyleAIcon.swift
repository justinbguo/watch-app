import SwiftUI

/// Bundled Style A enamel / metal icons. Rendering stays original so the
/// natural colors are not flattened into a template tint.
struct StyleAIcon: View {
    let name: String
    var size: CGFloat = 36

    var body: some View {
        Image(name)
            .renderingMode(.original)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

enum StyleAIconName {
    static let boxPapers = "icon-box-papers"
    static let calendarYears = "icon-calendar-years"
    static let clockFrequency = "icon-clock-frequency"
    static let collectionWatch = "icon-collection-watch"
    static let gearMovement = "icon-gear-movement"
    static let grailTrophy = "icon-grail-trophy"
    static let priceChart = "icon-price-chart"
    static let priceTag = "icon-price-tag"
    static let rulerCase = "icon-ruler-case"
    static let scannerCamera = "icon-scanner-camera"
    static let shieldVerified = "icon-shield-verified"
    static let sparkAI = "icon-spark-ai"

    static let all: [String] = [
        boxPapers, calendarYears, clockFrequency, collectionWatch, gearMovement,
        grailTrophy, priceChart, priceTag, rulerCase, scannerCamera, shieldVerified, sparkAI
    ]
}
