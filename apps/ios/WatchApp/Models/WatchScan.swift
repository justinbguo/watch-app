import Foundation

/// Transient presentation context. The photo is never persisted with the paywall.
struct ScanPaywallContext {
    let identification: WatchIdentificationResult
    let photoData: Data?
}

/// Client timings for one scan. Upload and identify share one round trip.
struct ScanTimings: Equatable, Sendable {
    var prepareMs: Int?
    var uploadMs: Int?
    var idMs: Int?
    var priceMs: Int?
}

/// Confirmed scan fields and client timings. The RPC checks the scan belongs to the caller.
struct ScanFeedback: Encodable, Equatable, Sendable {
    var scanID: String
    var confirmedBrand: String
    var confirmedModel: String
    var confirmedReference: String?
    var wasCorrected: Bool
    var prepareMs: Int?
    var uploadMs: Int?
    var idMs: Int?
    var priceMs: Int?

    enum CodingKeys: String, CodingKey {
        case scanID = "p_scan_id"
        case confirmedBrand = "p_confirmed_brand"
        case confirmedModel = "p_confirmed_model"
        case confirmedReference = "p_confirmed_reference"
        case wasCorrected = "p_was_corrected"
        case prepareMs = "p_prepare_ms"
        case uploadMs = "p_upload_ms"
        case idMs = "p_id_ms"
        case priceMs = "p_price_ms"
    }
}

/// Mirrors `supabase/functions/_shared/scan/types.ts`. Change that file first.
struct ScanResponse: Decodable, Equatable, Sendable {
    var scanID: String
    var match: ScanMatch
    var traits: ScanTraits
    /// Legacy response field. Identification now returns `nil`; pricing has its own endpoint.
    var estimate: ScanEstimate?
    var artwork: ScanArtwork
    var modelUsed: String
    var quotaRemaining24h: Int
    /// One line on what the photo matched. `nil` when the server sent none.
    var rationale: String? = nil
    /// A curated model fact. `nil` when the server sent none.
    var funFact: String? = nil
    /// A complete catalog reference read from the back and corroborated by phone OCR.
    var observedReference: String? = nil
    /// True when likely versions differ in value, so the number on the caseback would help.
    var needsCaseback: Bool? = nil
    /// True when a question could narrow the model.
    var canFollowUp: Bool? = nil
    /// Only in the answer to a follow-up. `nil` when nothing useful is left to ask.
    var question: ScanQuestion? = nil

    enum CodingKeys: String, CodingKey {
        case needsCaseback = "needs_caseback"
        case canFollowUp = "can_follow_up"
        case question
        case scanID = "scan_id"
        case match
        case traits
        case estimate
        case artwork
        case modelUsed = "model_used"
        case quotaRemaining24h = "quota_remaining_24h"
        case rationale
        case funFact = "fun_fact"
        case observedReference = "observed_reference"
    }
}

/// One question about this watch. The screen adds `Type it` and `Not sure`.
struct ScanQuestion: Decodable, Equatable, Sendable {
    var text: String
    var options: [String]
    /// `back` has no options. A photo of the back answers it.
    var kind: String? = nil

    var asksForBack: Bool { kind == "back" }
}

struct ScanQuestionAnswer: Encodable, Equatable, Sendable {
    /// The server refuses a longer answer.
    static let maxLength = 120
    /// What the server hears when a photo is the answer.
    static let photoOfBack = "Photo of the back"

    var question: String
    /// Empty when the person was not sure.
    var answer: String
}

/// How the app came to know a reference. The raw values are the server's.
enum ReferenceSource: String, Codable, Hashable, Sendable {
    case typed
    /// Picked from the likely references.
    case suggested
    /// Read in a photo of the watch.
    case photo

    func caption(for reference: String) -> String {
        switch self {
        case .typed, .suggested: "Reference \(reference), confirmed by you"
        case .photo: "Reference \(reference), read from your photo"
        }
    }
}

enum ScanMatch: Decodable, Equatable, Sendable {
    case sure(CanonicalModel)
    case choose([CloseMatch])
    case unlisted(brand: String, name: String)
    case unknown

    private enum CodingKeys: String, CodingKey {
        case kind, model, options, brand, name
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .kind) {
        case "sure":
            self = .sure(try container.decode(CanonicalModel.self, forKey: .model))
        case "choose":
            let options = try container.decode([CloseMatch].self, forKey: .options)
            self = options.isEmpty ? .unknown : .choose(options)
        case "unlisted":
            self = .unlisted(
                brand: try container.decode(String.self, forKey: .brand),
                name: try container.decode(String.self, forKey: .name)
            )
        default:
            // A newer server can add kinds. The unknown screen still offers every way forward.
            self = .unknown
        }
    }

    var isChoice: Bool {
        if case .choose = self { true } else { false }
    }

    var kindName: String {
        switch self {
        case .sure: "sure"
        case .choose: "choose"
        case .unlisted: "unlisted"
        case .unknown: "unknown"
        }
    }
}

struct CanonicalModel: Codable, Hashable, Sendable {
    var id: String
    var brand: String
    var name: String
    var aliases: [String]
    var rank: Int
}

struct CloseMatch: Codable, Hashable, Identifiable, Sendable {
    var modelID: String
    var model: String
    var difference: String

    var id: String { modelID }

    enum CodingKeys: String, CodingKey {
        case modelID = "model_id"
        case model
        case difference
    }
}

/// The ring around the dial. Bare metal is `silver`. Black with one other color is the other color,
/// so a blue and black GMT is `blue` and a blue and red one is `multicolor`.
enum BezelColor: String, Codable, CaseIterable, Sendable {
    case black, blue, red, green, silver, gold, white, grey, brown, multicolor, other, unknown

    /// A newer server can add colors, and one new color must not fail the whole scan.
    init(from decoder: Decoder) throws {
        let raw = try? decoder.singleValueContainer().decode(String.self)
        self = raw.flatMap(BezelColor.init(rawValue:)) ?? .unknown
    }
}

extension KeyedDecodingContainer {
    /// `ScanTraits` decodes through this. Traits from before bezel color was read have no such key.
    func decode(_ type: BezelColor.Type, forKey key: Key) throws -> BezelColor {
        try decodeIfPresent(type, forKey: key) ?? .unknown
    }
}

/// The other colors, metals and types stay raw strings, so a value this build does not know still decodes.
struct ScanTraits: Codable, Hashable, Sendable {
    var brand = ""
    var modelFamily = ""
    var variant = ""
    var dialColor = "unknown"
    var bezelType = "unknown"
    var bezelColor = BezelColor.unknown
    var complications: [String] = []
    var caseShape = "unknown"
    var caseMaterial = "unknown"
    var strapType = "unknown"
    var visibleDialText: [String] = []
    /// Evidence for the server. Never show these as the answer.
    var optionalCandidateRefs: [String] = []

    enum CodingKeys: String, CodingKey {
        case brand
        case modelFamily = "model_family"
        case variant
        case dialColor = "dial_color"
        case bezelType = "bezel_type"
        case bezelColor = "bezel_color"
        case complications
        case caseShape = "case_shape"
        case caseMaterial = "case_material"
        case strapType = "strap_type"
        case visibleDialText = "visible_dial_text"
        case optionalCandidateRefs = "optional_candidate_refs"
    }

    /// `yellow_gold` becomes `Yellow gold`. `nil` for a trait the scan could not read.
    static func label(_ raw: String) -> String? {
        guard !["", "unknown", "other"].contains(raw) else { return nil }
        let words = raw.replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }
}

struct ScanEstimate: Codable, Hashable, Sendable {
    var valueCents: Int
    var lowCents: Int
    var highCents: Int
    var currencyCode: String
    /// `model` spans every version that fits. `reference` is one exact version. `listings` is asking prices found online.
    var basis: String
    /// The pages a `listings` price came from. The screen that shows the price must link to them.
    var sources: [PriceSource]? = nil
    /// The day an online price was found, as `YYYY-MM-DD` in UTC.
    var pricedOn: String? = nil
    /// True when too few listings had this watch's color, so other colors of the model count too.
    var hasOtherColors: Bool? = nil
    var sampleCount: Int? = nil
    var sellerCount: Int? = nil
    var confidence: Double? = nil

    enum CodingKeys: String, CodingKey {
        case valueCents = "value_cents"
        case lowCents = "low_cents"
        case highCents = "high_cents"
        case currencyCode = "currency_code"
        case basis
        case sources
        case pricedOn = "priced_on"
        case hasOtherColors = "has_other_colors"
        case sampleCount = "sample_count"
        case sellerCount = "seller_count"
        case confidence
    }

    /// `based on 12 listings` when a count is present.
    var sampleCaption: String? {
        guard let sampleCount, sampleCount > 0 else { return nil }
        return sampleCount == 1 ? "based on 1 listing" : "based on \(sampleCount) listings"
    }
}

/// The server keeps an old price when eBay cannot refresh it, so the screen has to say how old it is.
enum PriceAge {
    static let freshDays = 30

    /// `nil` while the price is recent.
    static func label(_ pricedOn: String?, now: Date = Date()) -> String? {
        let style = Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day()
        guard let pricedOn, let day = try? style.parse(pricedOn),
              now.timeIntervalSince(day) > Double(freshDays + 1) * 86_400 else { return nil }
        var format = Date.FormatStyle.dateTime.month(.abbreviated).day().year()
        format.timeZone = .gmt
        return day.formatted(format)
    }
}

struct PriceSource: Codable, Hashable, Sendable {
    var site: String
    var url: String
}

enum ScanPrice: Decodable, Equatable, Sendable {
    case ready(ScanEstimate)
    case pending
    case none

    private enum CodingKeys: String, CodingKey { case status, estimate }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .status) {
        case "ready": self = .ready(try container.decode(ScanEstimate.self, forKey: .estimate))
        case "pending": self = .pending
        default: self = .none
        }
    }
}

/// Which scan can price a watch. A saved watch with no value asks again with it.
struct PriceTicket: Codable, Hashable, Sendable {
    var scanID: String
    /// `nil` for a watch that is not on our list.
    var modelID: String?
    /// The reference chosen by the person or corroborated from the caseback. `nil` asks for the typical range of the model.
    var reference: String?

    enum CodingKeys: String, CodingKey {
        case scanID = "scan_id"
        case modelID = "model_id"
        case reference
    }
}

/// Where a scanned watch's value comes from. Saved on this phone only, like its picture.
struct WatchPrice: Codable, Hashable, Sendable {
    var ticket: PriceTicket
    /// Empty until a price is found online.
    var sources: [PriceSource] = []
    var pricedOn: String?
    var hasOtherColors: Bool?
}

enum ScanArtwork: Decodable, Equatable, Sendable {
    case ready(key: String, url: String)
    case pending(key: String)
    case none

    private enum CodingKeys: String, CodingKey {
        case status, key, url
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .status) {
        case "ready":
            self = .ready(
                key: try container.decode(String.self, forKey: .key),
                url: try container.decode(String.self, forKey: .url)
            )
        case "pending":
            self = .pending(key: try container.decode(String.self, forKey: .key))
        default:
            self = .none
        }
    }
}

/// Why a scan gave no answer. None of these may turn into a watch.
enum ScanFailure: String, Error, Equatable, Sendable {
    case offline
    case signedOut = "signed_out"
    case dailyLimit = "daily_limit"
    case server
    /// This build has no server address.
    case notConnected = "not_connected"
    case unreadablePhoto = "unreadable_photo"

    init(_ error: Error) {
        switch error {
        case let failure as ScanFailure:
            self = failure
        case let error as SupabaseBackendError:
            switch error.statusCode {
            case 401, 403: self = .signedOut
            case 429: self = .dailyLimit
            // GoTrue answers 400 when the saved session is no longer valid.
            case 400 where error.code.contains("refresh_token"): self = .signedOut
            default: self = .server
            }
        case let error as URLError where Self.offlineCodes.contains(error.code):
            self = .offline
        default:
            self = .server
        }
    }

    private static let offlineCodes: Set<URLError.Code> = [
        .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff,
        .cannotFindHost, .dnsLookupFailed
    ]
}

/// Progress through a photo scan requires artwork that can actually be displayed.
enum ScanPictureState: Equatable {
    case generating
    case ready
    case failed
}

/// Where a scanned watch gets its picture. Saved on the watch, on this phone only: the server has no column for it.
struct WatchPicture: Codable, Hashable, Sendable {
    /// Catalog id of a bundled cutout with this exact look.
    var bundledID: String?
    /// The generated picture. `url` is `nil` until it is ready.
    var key: String?
    var url: String?
    /// Lets the app keep asking for a picture after the watch is saved.
    var scanID: String?
    var modelID: String?

    var isPending: Bool { bundledID == nil && url == nil && scanID != nil }

    /// Scanned, but with no picture to show. The person's own photo stands in.
    static let unavailable = WatchPicture()

    enum CodingKeys: String, CodingKey {
        case bundledID = "bundled_id"
        case key
        case url
        case scanID = "scan_id"
        case modelID = "model_id"
    }
}

/// What a scan adds to an identification.
struct ScanDetails: Codable, Hashable, Sendable {
    var scanID: String
    var modelID: String?
    var modelAliases: [String] = []
    var traits: ScanTraits
    var lowCents: Int?
    var highCents: Int?
    var sources: [PriceSource] = []
    var pricedOn: String?
    var hasOtherColors: Bool?
    var picture: WatchPicture
    /// The reference chosen by the person or corroborated from the caseback.
    var reference: String?
    var referenceSource: ReferenceSource? = nil
    var needsCaseback: Bool? = nil
    /// The model price from the explicit lookup, retained while a reference is priced.
    var scanEstimate: ScanEstimate?
    /// True while the shown price comes from similar watches instead of a known version.
    var isTypicalPrice: Bool?
    var sampleCount: Int? = nil
    var rationale: String? = nil
    var funFact: String? = nil

    var ticket: PriceTicket { PriceTicket(scanID: scanID, modelID: modelID, reference: reference) }
    var modelTicket: PriceTicket { PriceTicket(scanID: scanID, modelID: modelID) }

    /// The price of the picked version, or the model's while that one is unknown.
    func price(_ found: (PriceTicket) -> ScanEstimate?) -> ScanEstimate? {
        found(ticket) ?? found(modelTicket) ?? scanEstimate
    }
}

enum ScanAnswer {
    /// The strip and the picker stay short enough to compare at a glance.
    static let maxOptions = 3

    /// `nil` for `choose` and `unknown`, which need the person first.
    static func identification(from response: ScanResponse) -> WatchIdentificationResult? {
        switch response.match {
        case .sure(let model):
            let result = known(
                brand: model.brand,
                name: model.name,
                modelID: model.id,
                aliases: model.aliases,
                estimate: response.estimate,
                response: response
            )
            guard let reference = response.observedReference, !reference.isEmpty else { return result }
            // A model-wide estimate must not masquerade as this observed reference's price.
            var exact = result.choosing(reference: reference).withoutPrice()
            exact.scan?.scanEstimate = nil
            return exact
        case .unlisted(let brand, let name):
            return WatchIdentificationResult(
                brand: brand,
                model: name,
                referenceNumber: "",
                estimatedMarketValueCents: nil,
                currencyCode: CurrencyMath.usd,
                // Zero keeps the name editable. The server has no such model to confirm it.
                confidence: 0,
                historicalSeries: [],
                artworkStyle: .generic,
                catalogID: nil,
                scan: ScanDetails(
                    scanID: response.scanID,
                    traits: response.traits,
                    picture: picture(bundledID: nil, artwork: response.artwork, scanID: response.scanID, modelID: nil),
                    scanEstimate: response.estimate,
                    rationale: response.rationale,
                    funFact: response.funFact
                )
            ).priced(response.estimate)
        case .choose, .unknown:
            return nil
        }
    }

    /// The person picked one of the `choose` options.
    static func identification(picking option: CloseMatch, from response: ScanResponse) -> WatchIdentificationResult {
        guard case .choose(let options) = response.match else {
            return .manual
        }
        // The estimate covers the scan as a whole, so it only fits when every option is the same model.
        let isOneModel = Set(options.map(\.modelID)).count == 1
        return known(
            brand: response.traits.brand,
            name: option.model,
            modelID: option.modelID,
            aliases: [],
            estimate: isOneModel ? response.estimate : nil,
            response: response
        )
    }

    private static func known(
        brand: String,
        name: String,
        modelID: String,
        aliases: [String],
        estimate: ScanEstimate?,
        response: ScanResponse
    ) -> WatchIdentificationResult {
        let bundled = BundledLook.id(brand: brand, names: [name] + aliases, traits: response.traits, reference: nil)
        return WatchIdentificationResult(
            brand: brand,
            model: WatchNameFormatting.displayModel(brand: brand, model: name),
            referenceNumber: "",
            estimatedMarketValueCents: nil,
            currencyCode: CurrencyMath.usd,
            confidence: 1,
            historicalSeries: [],
            artworkStyle: .generic,
            catalogID: nil,
            scan: ScanDetails(
                scanID: response.scanID,
                modelID: modelID,
                modelAliases: aliases,
                traits: response.traits,
                picture: picture(bundledID: bundled, artwork: response.artwork, scanID: response.scanID, modelID: modelID),
                needsCaseback: response.needsCaseback,
                scanEstimate: estimate,
                rationale: response.rationale,
                funFact: response.funFact
            )
        ).priced(estimate)
    }

    private static func picture(
        bundledID: String?, artwork: ScanArtwork, scanID: String, modelID: String?
    ) -> WatchPicture {
        var picture = WatchPicture(bundledID: bundledID, scanID: scanID, modelID: modelID)
        switch artwork {
        case .ready(let key, let url):
            picture.key = key
            picture.url = url
        case .pending(let key):
            picture.key = key
        case .none:
            break
        }
        return picture
    }
}

/// Pricing is an explicit second step, including for existing subscribers.
enum ScanPricingStep: Equatable {
    case identification, paywall, paywallDismissed, price, saveOnly

    var offersPriceLookup: Bool { self == .identification || self == .paywallDismissed }

    static func afterRequest(hasPaidAccess: Bool) -> Self { hasPaidAccess ? .price : .paywall }
    static func afterPaywall(didUnlock: Bool) -> Self { didUnlock ? .price : .paywallDismissed }
}

extension WatchIdentificationResult {
    /// Discards legacy scan estimates until the collector explicitly requests pricing.
    func identificationOnly() -> WatchIdentificationResult {
        var copy = withoutPrice()
        copy.historicalSeries = []
        copy.scan?.scanEstimate = nil
        copy.scan?.sampleCount = nil
        return copy
    }

    func priced(_ estimate: ScanEstimate?) -> WatchIdentificationResult {
        guard let estimate, estimate.valueCents > 0 else { return self }
        var copy = self
        copy.estimatedMarketValueCents = estimate.valueCents
        copy.currencyCode = estimate.currencyCode
        copy.scan?.lowCents = min(estimate.lowCents, estimate.valueCents)
        copy.scan?.highCents = max(estimate.highCents, estimate.valueCents)
        copy.scan?.sources = estimate.sources ?? []
        copy.scan?.pricedOn = estimate.pricedOn
        copy.scan?.hasOtherColors = estimate.hasOtherColors
        copy.scan?.sampleCount = estimate.sampleCount
        copy.scan?.isTypicalPrice = estimate.basis == "model"
        return copy
    }

    /// A scan's price belongs to the name it read, so it must not follow the person to another watch.
    func isRenamed(brand: String, model: String) -> Bool {
        func key(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        return scan != nil && (key(brand) != key(self.brand) || key(model) != key(self.model))
    }

    func withoutPrice() -> WatchIdentificationResult {
        var copy = self
        copy.estimatedMarketValueCents = nil
        copy.scan?.lowCents = nil
        copy.scan?.highCents = nil
        copy.scan?.sources = []
        copy.scan?.pricedOn = nil
        copy.scan?.hasOtherColors = nil
        copy.scan?.isTypicalPrice = nil
        return copy
    }

    /// Adds the exact version. The price from similar watches stays until the version has its own.
    func choosing(reference: String) -> WatchIdentificationResult {
        var copy = self
        copy.referenceNumber = reference
        if var scan = copy.scan, scan.modelID != nil {
            scan.reference = reference.isEmpty ? nil : reference
            scan.picture.bundledID = BundledLook.id(
                brand: brand, names: [model] + scan.modelAliases, traits: scan.traits, reference: reference
            )
            copy.scan = scan
        }
        return copy
    }

    /// Recomputes the displayed price for a chosen or cleared reference so an older reference's price never sticks.
    func applyingReference(_ value: String, price lookup: (PriceTicket) -> ScanEstimate?) -> WatchIdentificationResult {
        let chosen = choosing(reference: value)
        guard let scan = chosen.scan else { return chosen }
        return chosen.withoutPrice().priced(scan.price(lookup))
    }
}

/// The bundled cutouts, described the way a scan describes a watch.
/// A cutout stands in for a generated picture only when every part matches.
struct BundledLook {
    let id: String
    let brand: String
    let names: Set<String>
    let dials: Set<String>
    let material: String
    let bezels: Set<String>
    let bezelColor: BezelColor
    let strap: String
    /// These models sell in several bezel colors. A picked reference outside this set overrules a misread color.
    var references: Set<String> = []

    /// `nil` when no cutout shows this exact watch.
    static func id(brand: String, names: [String], traits: ScanTraits, reference: String?) -> String? {
        let reference = key(reference ?? "")
        let names = Set(names.map { key(WatchNameFormatting.displayModel(brand: brand, model: $0)) })
        return all.first { look in
            key(look.brand) == key(brand)
                && !look.names.isDisjoint(with: names)
                && look.dials.contains(traits.dialColor)
                && look.material == traits.caseMaterial
                && look.bezels.contains(traits.bezelType)
                && look.bezelColor == traits.bezelColor
                && look.strap == traits.strapType
                && (reference.isEmpty || look.references.isEmpty || look.references.contains(reference))
        }?.id
    }

    private static func key(_ text: String) -> String { WatchArtworkAsset.normalizedSlug(text) }

    /// Read off the cutouts themselves. White and silver dials look alike in a photo, so both match.
    static let all: [BundledLook] = [
        look("rolex-submariner-124060", "Rolex", ["submariner"], ["black"], "steel", ["dive"], .black, "metal_bracelet",
             references: ["124060", "126610ln"]),
        look("rolex-gmt-master-ii-126710blnr", "Rolex", ["gmt-master-ii"], ["black"], "steel", ["gmt"], .blue, "metal_bracelet",
             references: ["126710blnr"]),
        look("rolex-datejust-126334", "Rolex", ["datejust", "datejust-41"], ["blue"], "steel", ["fluted"], .silver, "metal_bracelet"),
        look("rolex-daytona-126500ln", "Rolex", ["daytona", "cosmograph-daytona"], ["white"], "steel", ["tachymeter"], .black, "metal_bracelet"),
        look("omega-speedmaster-professional", "Omega", ["speedmaster-professional", "speedmaster-moonwatch"],
             ["black"], "steel", ["tachymeter"], .black, "metal_bracelet"),
        look("omega-seamaster-300m", "Omega", ["seamaster-diver-300m", "seamaster-300m"], ["black"], "steel", ["dive"], .black, "metal_bracelet"),
        look("tudor-black-bay-58", "Tudor", ["black-bay-58"], ["black"], "steel", ["dive"], .black, "metal_bracelet"),
        look("tudor-pelagos-25600tn", "Tudor", ["pelagos"], ["black"], "titanium", ["dive"], .black, "metal_bracelet"),
        look("cartier-santos-medium", "Cartier", ["santos", "santos-de-cartier", "santos-medium"],
             ["white", "silver"], "steel", ["screwed", "smooth"], .silver, "metal_bracelet"),
        look("cartier-tank-must", "Cartier", ["tank-must"], ["white", "silver"], "steel", ["smooth"], .silver, "leather"),
        look("seiko-skx007", "Seiko", ["skx007"], ["black"], "steel", ["dive"], .black, "metal_bracelet"),
        look("grand-seiko-snowflake", "Grand Seiko", ["snowflake"], ["white", "silver"], "titanium", ["smooth"], .silver, "metal_bracelet"),
        look("ap-royal-oak-15500", "Audemars Piguet", ["royal-oak"], ["blue"], "steel", ["screwed"], .silver, "metal_bracelet"),
        look("ap-royal-oak-offshore", "Audemars Piguet", ["royal-oak-offshore"], ["blue"], "steel", ["screwed"], .silver, "rubber"),
        look("breitling-superocean", "Breitling", ["superocean"], ["black"], "steel", ["dive"], .black, "metal_bracelet"),
        look("iwc-portugieser", "IWC", ["portugieser-chronograph"], ["white", "silver"], "steel", ["smooth"], .silver, "leather"),
        look("panerai-luminor", "Panerai", ["luminor-marina"], ["black"], "steel", ["smooth"], .silver, "leather"),
        look("patek-nautilus-5711", "Patek Philippe", ["nautilus"], ["blue"], "steel", ["smooth"], .silver, "metal_bracelet"),
        look("patek-aquanaut-5167a", "Patek Philippe", ["aquanaut"], ["black"], "steel", ["smooth"], .silver, "rubber"),
        look("tag-heuer-monaco", "TAG Heuer", ["monaco"], ["blue"], "steel", ["smooth"], .silver, "leather")
    ]

    private static func look(
        _ id: String, _ brand: String, _ names: Set<String>, _ dials: Set<String>,
        _ material: String, _ bezels: Set<String>, _ bezelColor: BezelColor, _ strap: String, references: Set<String> = []
    ) -> BundledLook {
        BundledLook(
            id: id, brand: brand, names: names, dials: dials,
            material: material, bezels: bezels, bezelColor: bezelColor, strap: strap, references: references
        )
    }
}
