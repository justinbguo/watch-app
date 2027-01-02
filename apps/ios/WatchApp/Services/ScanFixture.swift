#if DEBUG
import CoreImage
import UIKit

/// Scripted scans for UI tests: `-UITestMode -UITestScan <name>`. Release builds leave this file out.
struct ScanFixture: WatchScanning {
    enum Name: String, CaseIterable {
        case sure
        case casebackGlare = "caseback-glare"
        case casebackReference = "caseback-reference"
        /// `sure` after a wait as long as a real scan.
        case slow
        case pending
        case slowArtwork = "slow-artwork"
        case artworkFailure = "artwork-failure"
        case noEstimate = "no-estimate"
        case pricing
        case priceAccess = "price-access"
        case priceReady = "price-ready"
        case choose
        /// An unlisted name the reader doubts, so a question comes before any answer.
        case doubt
        /// `sure`, with versions that differ in price.
        case caseback
        case unlisted
        /// Only a brand, so the back is asked about first.
        case back
        case oldPrice = "old-price"
        case unknown
        case glare
        case blur
        case offline
        case dailyLimit = "daily-limit"
    }

    let name: Name

    static var launched: ScanFixture? {
        let arguments = LaunchConfiguration.arguments
        guard LaunchConfiguration.isUITestMode,
              let flag = arguments.firstIndex(of: "-UITestScan"),
              arguments.indices.contains(flag + 1) else { return nil }
        return Name(rawValue: arguments[flag + 1]).map { ScanFixture(name: $0) }
    }

    func scan(jpeg: Data, dialText: [String], casebackJPEG: Data, casebackText: [String]) async throws -> ScanResponse {
        switch name {
        case .offline: throw ScanFailure.offline
        case .dailyLimit: throw ScanFailure.dailyLimit
        default:
            if name == .slow { try await Task.sleep(for: .seconds(9)) }
            if name == .priceReady { try await Task.sleep(for: .seconds(LaunchConfiguration.shortensScan ? 5 : 11)) }
            var response = try JSONDecoder().decode(ScanResponse.self, from: Data(json.utf8))
            response.estimate = nil
            if name == .casebackReference { response.observedReference = "126300" }
            return response
        }
    }

    /// Two questions, then the model. `Not sure` twice leaves the first answer.
    func followUp(scanID: String, jpeg: Data, dialText: [String], answers: [ScanQuestionAnswer], back: Data?) async throws -> ScanResponse {
        var response = try JSONDecoder().decode(ScanResponse.self, from: Data(json.utf8))
        if name == .back {
            if answers.isEmpty {
                response.question = ScanQuestion(text: "What’s on the back of the watch?", options: [], kind: "back")
            } else if answers.last?.answer.isEmpty == false {
                response = try JSONDecoder().decode(ScanResponse.self, from: Data(ScanFixture(name: .sure).json.utf8))
            }
            return response
        }
        switch answers.count {
        case 0: response.question = ScanQuestion(text: "How wide is the case, without the crown?", options: ["About 36 mm", "About 41 mm"])
        case 1: response.question = ScanQuestion(text: "Is there a second time zone on the dial?", options: ["Yes", "No"])
        default:
            guard answers.contains(where: { !$0.answer.isEmpty }) else { break }
            response = try JSONDecoder().decode(ScanResponse.self, from: Data(ScanFixture(name: .sure).json.utf8))
        }
        return response
    }

    func artwork(scanID: String, modelID: String?) async throws -> ScanArtwork {
        guard name != .pending else { return .pending(key: Self.key) }
        if name == .artworkFailure { return .none }
        if name == .slowArtwork { try await Task.sleep(for: .seconds(15)) }
        if let image = Self.greenDial()?.pngData() { WatchPictureStore.shared.store(image, key: Self.key) }
        return .ready(key: Self.key, url: "https://example.invalid/\(Self.key).png")
    }

    func price(_ ticket: PriceTicket) async throws -> PriceAnswer {
        if name == .priceAccess { throw SupabaseBackendError(statusCode: 403, code: "forbidden", message: "Access pending", requestID: nil) }
        if name == .priceReady { try await Task.sleep(for: .seconds(LaunchConfiguration.shortensScan ? 5 : 11)) }
        let price = scanPrice(ticket)
        return PriceAnswer(price: price, report: price == .pending ? nil : try JSONDecoder().decode(PriceReport.self, from: Data(report.utf8)))
    }

    private func scanPrice(_ ticket: PriceTicket) -> ScanPrice {
        switch name {
        case .pricing: return .pending
        // One version has its own listings. The server prices any other from similar watches.
        case .sure where ticket.reference == "126300", .casebackReference where ticket.reference == "126300":
            return .ready(ScanEstimate(
                valueCents: 865_000, lowCents: 820_000, highCents: 910_000, currencyCode: "USD", basis: "listings",
                sources: [PriceSource(site: "ebay.com", url: "https://www.ebay.com/sch/i.html?_nkw=Rolex+126300")],
                sampleCount: 12
            ))
        case .sure, .priceReady:
            return .ready(ScanEstimate(
                valueCents: 1_120_000, lowCents: 980_000, highCents: 1_340_000, currencyCode: "USD", basis: "model",
                sampleCount: 18
            ))
        case .oldPrice:
            return .ready(ScanEstimate(
                valueCents: 865_000, lowCents: 690_000, highCents: 1_080_000, currencyCode: "USD", basis: "model",
                sources: [PriceSource(site: "ebay.com", url: "https://www.ebay.com/sch/i.html?_nkw=Rolex+126334")],
                pricedOn: "2026-03-05"
            ))
        case .unlisted:
            return .ready(ScanEstimate(
                valueCents: 62_500, lowCents: 55_000, highCents: 72_500, currencyCode: "USD", basis: "listings",
                sources: ["hodinkee.com", "analogshift.com", "bobswatches.com"].map {
                    PriceSource(site: $0, url: "https://\($0)/baltic-aquascaphe")
                },
                hasOtherColors: true
            ))
        default: return .none
        }
    }

    // MARK: Photo

    /// Stands in for the camera, which Simulator lacks. It runs through the real crop and checks.
    var photo: Data? {
        let size = CGSize(width: 900, height: 1200)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor(red: 0.62, green: 0.5, blue: 0.4, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            guard let watch = Self.greenDial() else { return }
            let height: CGFloat = 520
            let width = height * watch.size.width / max(watch.size.height, 1)
            watch.draw(in: CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height))
            if name == .glare {
                UIColor.white.setFill()
                context.cgContext.fillEllipse(in: CGRect(x: 330, y: 480, width: 230, height: 230))
            }
        }
        return (name == .blur ? Self.blurred(image) : image).jpegData(compressionQuality: 0.9)
    }

    /// What browse shows for server models: one with a picture and a price, and one with neither.
    static func serverWatches() -> [SampleWatchReference] {
        if let image = greenDial()?.pngData() { WatchPictureStore.shared.store(image, key: key) }
        let base = URL(string: "https://example.invalid")!
        return ServerWatchStore.watches(from: [
            ServerModel(id: "timex-t80", brand: "Timex", name: "T80", catalogIDs: [], pictureKey: key, picturePath: "t80.png", valueCents: 8_000),
            ServerModel(id: "timex-marlin", brand: "Timex", name: "Marlin", catalogIDs: [], pictureKey: nil, picturePath: nil, valueCents: nil)
        ], baseURL: base)
    }

    /// No bundled cutout has a green Datejust dial, so this takes the generated-picture path.
    private static func greenDial() -> UIImage? {
        filtered(UIImage(named: "watch-rolex-datejust-126334"), "CIHueAdjust", [kCIInputAngleKey: -1.4])
    }

    private static func blurred(_ image: UIImage) -> UIImage {
        filtered(image, "CIGaussianBlur", [kCIInputRadiusKey: 14]) ?? image
    }

    private static func filtered(_ image: UIImage?, _ filter: String, _ parameters: [String: Any]) -> UIImage? {
        guard let input = image.flatMap({ CIImage(image: $0) }) else { return nil }
        let output = input.applyingFilter(filter, parameters: parameters)
        return CIContext().createCGImage(output, from: input.extent).map { UIImage(cgImage: $0) }
    }

    // MARK: Answers

    private static let key = "fixture-green-datejust"

    private var json: String {
        """
        {"scan_id":"fixture-\(name.rawValue)","match":\(match),"traits":\(traits),"estimate":\(estimate),
        "artwork":{"status":"pending","key":"\(Self.key)"},"model_used":"fixture","quota_remaining_24h":9,
        "rationale":\(rationale),"fun_fact":\(funFact),
        "can_follow_up":\([.choose, .doubt, .back].contains(name)),"needs_caseback":\(name == .caseback)}
        """
    }

    private var match: String {
        switch name {
        case .choose:
            return """
            {"kind":"choose","options":[
            {"model_id":"rolex-datejust-36","model":"Datejust 36","difference":"36 mm case, sits smaller on the wrist"},
            {"model_id":"rolex-datejust-41","model":"Datejust 41","difference":"41 mm case, wider bracelet"},
            {"model_id":"rolex-sky-dweller","model":"Sky-Dweller","difference":"42 mm case, second time zone on the dial"}]}
            """
        case .unlisted, .doubt:
            return #"{"kind":"unlisted","brand":"Baltic","name":"Aquascaphe"}"#
        case .back:
            return #"{"kind":"unlisted","brand":"Fossil","name":""}"#
        case .unknown:
            return #"{"kind":"unknown"}"#
        default:
            return """
            {"kind":"sure","model":{"id":"rolex-datejust-41","brand":"Rolex","name":"Datejust 41","aliases":[],"rank":1}}
            """
        }
    }

    private var traits: String {
        """
        {"brand":"Rolex","model_family":"Datejust","variant":"","dial_color":"green","bezel_type":"fluted","bezel_color":"silver","complications":["date"],
        "case_shape":"round","case_material":"steel","strap_type":"metal_bracelet","visible_dial_text":[],"optional_candidate_refs":[]}
        """
    }

    private var report: String {
        let isUnlisted = name == .unlisted
        return """
        {"read":{"brand":"\(isUnlisted ? "Baltic" : "Rolex")","name":"\(isUnlisted ? "Aquascaphe" : "Datejust 41")","reference":null,
        "dial_color":"green","case_material":"steel","is_listed":\(!isUnlisted)},
        "searches":[
        {"site":"ebay","query":"Baltic Aquascaphe, green dial, steel case","is_guess":false,"found":14,"used":1,"dropped":{"other_color":9,"special_edition":3,"duplicate":1},"result":"too_few"},
        {"site":"web","query":"Baltic Aquascaphe, steel case, green dial","is_guess":false,"found":4,"used":3,"dropped":{"other_model":1},"result":"priced"}],
        "listings":[
        {"title":"Baltic Aquascaphe Green 39mm, full set","price_cents":62500,"site":"hodinkee.com","url":"https://hodinkee.com/baltic-aquascaphe","dropped":null},
        {"title":"Baltic Aquascaphe 39mm on steel bracelet","price_cents":72500,"site":"windvintage.com","url":"https://windvintage.com/baltic-aquascaphe","dropped":null},
        {"title":"Baltic Aquascaphe Classic Blue Gilt","price_cents":55000,"site":"analogshift.com","url":"https://analogshift.com/baltic-aquascaphe","dropped":null},
        {"title":"Baltic Aquascaphe Bronze Limited Edition","price_cents":98000,"site":"ebay.com","url":"https://www.ebay.com/itm/1","dropped":"special_edition"}],
        "is_saved":false,"is_own_price":false}
        """
    }

    private var estimate: String {
        guard [.sure, .slow, .pending, .glare, .blur, .caseback].contains(name) else { return "null" }
        return #"{"value_cents":1120000,"low_cents":980000,"high_cents":1340000,"currency_code":"USD","basis":"model","sample_count":18}"#
    }

    /// Offline captions for the scan result. Other fixtures leave these empty.
    private var rationale: String {
        [.sure, .slow, .glare, .blur].contains(name)
            ? #""The green dial, fluted bezel, and steel bracelet match a Datejust 41.""#
            : "null"
    }

    private var funFact: String {
        [.sure, .slow, .glare, .blur].contains(name)
            ? #""Rolex launched the Datejust in 1945 as the first self-winding watch with a date window.""#
            : "null"
    }
}
#endif
