import UIKit
import XCTest
@testable import WatchApp

final class WatchScanDecodingTests: XCTestCase {
    func testWatchStoryUsesTheResponseThenAnExactModelFallback() {
        XCTAssertEqual(WatchStoryFacts.resolve(serverFact: "  A curated story.  ", brand: "Rolex", model: "Datejust 41"), "A curated story.")
        XCTAssertEqual(WatchStoryFacts.resolve(serverFact: " \n", brand: "Rolex", model: "Datejust 41"), "The Jubilee bracelet was created for the Datejust’s debut in 1945.")
        XCTAssertNotNil(WatchStoryFacts.resolve(serverFact: nil, brand: "Cartier", model: "Cartier Santos Medium"))
        XCTAssertNil(WatchStoryFacts.resolve(serverFact: nil, brand: "Other maker", model: "Datejust 41"))
        XCTAssertNil(WatchStoryFacts.resolve(serverFact: nil, brand: "Rolex", model: "Datejust-inspired watch"))
        XCTAssertNil(WatchStoryFacts.resolve(serverFact: nil, brand: "Baltic", model: "Aquascaphe"))
    }
    func testObservedCasebackReferenceSelectsItsOwnPriceTicket() throws {
        var response = try JSONDecoder().decode(ScanResponse.self, from: Data(ScanJSON.text(match: ScanJSON.sure).utf8))
        XCTAssertNil(response.observedReference, "Older servers remain compatible")
        var payload = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(ScanJSON.text(match: ScanJSON.sure).utf8)) as? [String: Any])
        payload["observed_reference"] = "126300"
        response = try JSONDecoder().decode(ScanResponse.self, from: JSONSerialization.data(withJSONObject: payload))
        let result = try XCTUnwrap(ScanAnswer.identification(from: response))
        XCTAssertEqual(result.referenceNumber, "126300")
        XCTAssertEqual(result.scan?.ticket.reference, "126300")
        XCTAssertNil(result.estimatedMarketValueCents, "Wait for this version's price")
        XCTAssertNil(result.scan?.scanEstimate)
    }

    func testSureDecodesTheModelAndTheEstimate() throws {
        let response = try ScanJSON.response(match: ScanJSON.sure)
        guard case .sure(let model) = response.match else { return XCTFail("Expected sure") }
        XCTAssertEqual(model.name, "Datejust 41")
        XCTAssertEqual(response.estimate?.valueCents, 1_120_000)
        XCTAssertEqual(response.artwork, .pending(key: "look"))
        XCTAssertNil(response.estimate?.sampleCount)

        let result = try XCTUnwrap(ScanAnswer.identification(from: response))
        XCTAssertEqual(result.brand, "Rolex")
        XCTAssertEqual(result.model, "Datejust 41")
        XCTAssertEqual(result.referenceNumber, "", "The reference stays open until the person types one")
        XCTAssertNil(result.catalogID)
        XCTAssertEqual(result.scan?.lowCents, 980_000)
        XCTAssertEqual(result.scan?.highCents, 1_340_000)
    }

    func testChooseWaitsForThePersonAndDropsAPriceThatSpansModels() throws {
        let response = try ScanJSON.response(match: ScanJSON.choose)
        guard case .choose(let options) = response.match else { return XCTFail("Expected choose") }
        XCTAssertNil(ScanAnswer.identification(from: response))
        let picked = ScanAnswer.identification(picking: options[1], from: response)
        XCTAssertEqual(picked.model, "Sky-Dweller")
        XCTAssertNil(picked.estimatedMarketValueCents)
    }

    func testATypedReferenceShowsItsOwnPriceAndClearingItRestoresTheEstimate() throws {
        let response = try ScanJSON.response(match: ScanJSON.sure)
        let typical = try XCTUnwrap(ScanAnswer.identification(from: response))
        XCTAssertEqual(typical.scan?.isTypicalPrice, true)
        let picked = typical.choosing(reference: "126300")
        let scan = try XCTUnwrap(picked.scan)
        XCTAssertEqual(scan.ticket.reference, "126300")
        XCTAssertEqual(scan.price { _ in nil }, response.estimate, "The typical price stays while the version is looked up")
        let exact = try ScanJSON.listingsEstimate()
        let price = scan.price { $0.reference == "126300" ? exact : nil }
        XCTAssertEqual(price, exact)
        let shown = picked.withoutPrice().priced(price)
        XCTAssertEqual(shown.estimatedMarketValueCents, exact.valueCents)
        XCTAssertEqual(shown.scan?.isTypicalPrice, false)
        XCTAssertEqual(shown.choosing(reference: "").scan?.price { $0.reference == nil ? nil : exact }, response.estimate)
    }

    func testScanFeedbackEncodesRPCArgumentNames() throws {
        let data = try JSONEncoder().encode(ScanFeedback(
            scanID: "s", confirmedBrand: "Rolex", confirmedModel: "Submariner",
            confirmedReference: "124060", wasCorrected: true,
            prepareMs: 12, uploadMs: 40, idMs: 40, priceMs: 80
        ))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["p_scan_id"] as? String, "s")
        XCTAssertEqual(json["p_was_corrected"] as? Bool, true)
        XCTAssertEqual(json["p_prepare_ms"] as? Int, 12)
    }

    func testSampleCountAndRationaleDecodeWhenPresent() throws {
        let estimate = try JSONDecoder().decode(
            ScanEstimate.self,
            from: Data(#"{"value_cents":62500,"low_cents":55000,"high_cents":72500,"currency_code":"USD","basis":"listings","sample_count":12,"seller_count":4,"confidence":0.8}"#.utf8)
        )
        XCTAssertEqual(estimate.sampleCount, 12)
        XCTAssertEqual(estimate.sampleCaption, "based on 12 listings")
        let response = try ScanJSON.response(match: ScanJSON.sure)
        XCTAssertNil(response.rationale)
    }

    func testAWatchSavedBeforeVersionsStillDecodes() throws {
        let saved = try JSONDecoder().decode(PriceTicket.self, from: Data(#"{"scan_id":"s","model_id":"m"}"#.utf8))
        XCTAssertEqual(saved, PriceTicket(scanID: "s", modelID: "m"))
    }

    func testUnlistedWithoutAPriceKeepsTheNameEditable() throws {
        let response = try ScanJSON.response(match: ScanJSON.unlisted, estimate: "null", artwork: #"{"status":"none"}"#)
        let result = try XCTUnwrap(ScanAnswer.identification(from: response))
        XCTAssertEqual([result.brand, result.model], ["Baltic", "Aquascaphe"])
        XCTAssertNil(result.estimatedMarketValueCents)
        XCTAssertTrue(ConfirmWatchPresentation.allowsIdentityEditing(identification: result))
        XCTAssertNil(result.scan?.picture.url)
    }

    func testUnknownAndKindsFromANewerServerGiveNoWatch() throws {
        for match in [#"{"kind":"unknown"}"#, #"{"kind":"brand_new","payload":[1]}"#, #"{"kind":"choose","options":[]}"#] {
            let response = try ScanJSON.response(match: match)
            XCTAssertEqual(response.match, .unknown, match)
            XCTAssertNil(ScanAnswer.identification(from: response), match)
        }
    }

    func testAMissingOrZeroEstimateIsNoPrice() throws {
        for estimate in ["null", ScanJSON.estimate(value: 0)] {
            let response = try ScanJSON.response(match: ScanJSON.sure, estimate: estimate)
            let result = try XCTUnwrap(ScanAnswer.identification(from: response))
            XCTAssertNil(result.estimatedMarketValueCents)
            let shown = WatchScanCatalog.result(from: result)
            XCTAssertNil(shown.lowCents)
            XCTAssertNil(shown.highCents)
        }
    }

    func testArtworkStatesDecode() throws {
        let ready = try ScanJSON.response(match: ScanJSON.sure, artwork: #"{"status":"ready","key":"k","url":"https://x/y.png"}"#)
        XCTAssertEqual(ready.artwork, .ready(key: "k", url: "https://x/y.png"))
        let result = try XCTUnwrap(ScanAnswer.identification(from: ready))
        XCTAssertEqual(result.scan?.picture.isPending, false)
        XCTAssertEqual(try ScanJSON.response(match: ScanJSON.sure, artwork: #"{"status":"none"}"#).artwork, .none)
        XCTAssertEqual(try ScanJSON.response(match: ScanJSON.sure, artwork: #"{"status":"later"}"#).artwork, .none)
    }

    func testShownFactsComeOnlyFromThePhoto() throws {
        let response = try ScanJSON.response(match: ScanJSON.sure)
        let shown = WatchScanCatalog.result(from: try XCTUnwrap(ScanAnswer.identification(from: response)))
        XCTAssertEqual(shown.attributes.map(\.value), ["Green", "Steel", "Fluted", "Metal"])
        XCTAssertNil(shown.sample)
    }

    func testAnUnlistedWatchKeepsItsPictureAndPrice() throws {
        let result = try XCTUnwrap(ScanAnswer.identification(
            from: ScanJSON.response(match: ScanJSON.unlisted, estimate: ScanJSON.listings)
        ))
        XCTAssertEqual(result.estimatedMarketValueCents, 62_500)
        XCTAssertEqual(result.scan?.lowCents, 55_000)
        XCTAssertEqual(result.scan?.sources.count, 1)
        XCTAssertEqual(result.scan?.picture.isPending, true)
        XCTAssertNil(result.scan?.picture.modelID)
        XCTAssertEqual(result.confidence, 0, "The name stays editable")
    }

    func testANewNameDropsThePriceFoundForTheOldOne() throws {
        let result = try XCTUnwrap(ScanAnswer.identification(
            from: ScanJSON.response(match: ScanJSON.unlisted, estimate: ScanJSON.listings)
        ))
        XCTAssertFalse(result.isRenamed(brand: "baltic ", model: "Aquascaphe"))
        XCTAssertTrue(result.isRenamed(brand: "Baltic", model: "MR01"))
        XCTAssertNil(result.withoutPrice().estimatedMarketValueCents)
        XCTAssertEqual(result.withoutPrice().scan?.sources, [])
    }

    func testApplyingReferenceClearsStalePriceWhenSwitchingToUnpricedOrClearing() throws {
        let response = try ScanJSON.response(match: ScanJSON.sure, estimate: "null")
        let base = try XCTUnwrap(ScanAnswer.identification(from: response))
        let refAPrice = try ScanJSON.listingsEstimate()
        let lookup: (PriceTicket) -> ScanEstimate? = { $0.reference == "126300" ? refAPrice : nil }

        let priced = base.applyingReference("126300", price: lookup)
        XCTAssertEqual(priced.estimatedMarketValueCents, refAPrice.valueCents)
        XCTAssertEqual(priced.scan?.sources.count, 1)

        let switched = priced.applyingReference("999999", price: lookup)
        XCTAssertNil(switched.estimatedMarketValueCents)
        XCTAssertEqual(switched.scan?.sources, [])

        let cleared = priced.applyingReference("", price: lookup)
        XCTAssertNil(cleared.estimatedMarketValueCents)
        XCTAssertEqual(cleared.scan?.sources, [])
    }

    func testRenamedUnlistedScanDropsPendingGeneratedPicture() throws {
        let result = try XCTUnwrap(ScanAnswer.identification(
            from: ScanJSON.response(match: ScanJSON.unlisted, estimate: ScanJSON.listings)
        ))
        let unchanged = ConfirmWatchPresentation.resolvedPicture(
            identification: result,
            brand: "Baltic",
            model: "Aquascaphe",
            lookup: { $0.picture }
        )
        XCTAssertEqual(unchanged?.isPending, true)

        let renamed = ConfirmWatchPresentation.resolvedPicture(
            identification: result,
            brand: "Seiko",
            model: "Alpinist",
            lookup: { $0.picture }
        )
        XCTAssertNil(renamed)
    }

    func testManualWatchWithoutPhotoSavesManualValuationInsteadOfSample() {
        let draft = WatchDraft(
            brand: "Seiko",
            model: "Alpinist",
            reference: "SPB121",
            costCents: 60_000,
            identificationStatus: .manual,
            identificationConfidence: 0,
            artworkStyle: .generic,
            photoPath: nil,
            estimatedMarketValueCents: 75_000,
            historicalSeries: [],
            picture: nil,
            price: nil
        )
        let watch = makeWatch(from: draft, ownerID: UUID())
        let entries = valuations(for: watch, draft: draft)
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].source, "manual")
        XCTAssertEqual(entries[0].isSample, false)
    }

    func testEditWatchReconcilingScanMetadataClearsStalePriceAndPicture() {
        let source = PriceSource(site: "ebay.com", url: "https://ebay.com/itm/1")
        let ticket = PriceTicket(scanID: "scan", modelID: "dj41", reference: "126300")
        let original = Watch(
            id: UUID(),
            userID: UUID(),
            brand: "Rolex",
            model: "Datejust 41",
            reference: "126300",
            costCents: nil,
            currencyCode: CurrencyMath.usd,
            monthBought: nil,
            hasBox: nil,
            hasPapers: nil,
            condition: nil,
            personalNotes: nil,
            photoPaths: [],
            artworkStyle: .generic,
            identificationStatus: .identified,
            identificationConfidence: nil,
            createdAt: Date(),
            updatedAt: Date(),
            picture: WatchPicture(scanID: "scan", modelID: "dj41"),
            price: WatchPrice(ticket: ticket, sources: [source])
        )

        // Renaming brand/model clears price even with non-empty sources and clears picture.
        var renamed = original
        renamed.model = "Submariner"
        let reconciledRename = EditWatchSheet.reconcilingScanMetadata(updated: renamed, original: original)
        XCTAssertNil(reconciledRename.price)
        XCTAssertEqual(reconciledRename.picture, WatchPicture.unavailable)

        // Changing only reference clears stale ticket/price while keeping picture.
        var reRef = original
        reRef.reference = "126334"
        let reconciledRef = EditWatchSheet.reconcilingScanMetadata(updated: reRef, original: original)
        XCTAssertNil(reconciledRef.price)
        XCTAssertEqual(reconciledRef.picture, original.picture)

        // Editing notes/cost keeps price and picture intact.
        var editedNotes = original
        editedNotes.personalNotes = "Gift"
        let reconciledNotes = EditWatchSheet.reconcilingScanMetadata(updated: editedNotes, original: original)
        XCTAssertEqual(reconciledNotes.price, original.price)
        XCTAssertEqual(reconciledNotes.picture, original.picture)
    }

    func testABundledCutoutNeedsTheWholeLookToMatch() {
        var traits = ScanTraits()
        traits.dialColor = "blue"
        traits.caseMaterial = "steel"
        traits.bezelType = "fluted"
        traits.bezelColor = .silver
        traits.strapType = "metal_bracelet"
        func look(_ traits: ScanTraits) -> String? {
            BundledLook.id(brand: "Rolex", names: ["Datejust 41"], traits: traits, reference: nil)
        }
        XCTAssertEqual(look(traits), "rolex-datejust-126334")
        var green = traits
        green.dialColor = "green"
        XCTAssertNil(look(green))
        var unknown = traits
        unknown.strapType = "unknown"
        XCTAssertNil(look(unknown))
        var gold = traits
        gold.bezelColor = .gold
        XCTAssertNil(look(gold))
        var unread = traits
        unread.bezelColor = .unknown
        XCTAssertNil(look(unread))
    }

    func testBezelColorTellsApartWatchesThatOtherwiseMatch() {
        func cutout(_ model: String, _ bezel: String, _ color: BezelColor, reference: String? = nil) -> String? {
            var traits = ScanTraits()
            traits.dialColor = "black"
            traits.caseMaterial = "steel"
            traits.bezelType = bezel
            traits.bezelColor = color
            traits.strapType = "metal_bracelet"
            return BundledLook.id(brand: "Rolex", names: [model], traits: traits, reference: reference)
        }
        XCTAssertEqual(cutout("Submariner", "dive", .black), "rolex-submariner-124060")
        XCTAssertNil(cutout("Submariner", "dive", .green))
        XCTAssertEqual(cutout("GMT-Master II", "gmt", .blue), "rolex-gmt-master-ii-126710blnr")
        XCTAssertNil(cutout("GMT-Master II", "gmt", .multicolor))
        XCTAssertNil(cutout("GMT-Master II", "gmt", .blue, reference: "126710BLRO"), "The picked version has another bezel")
    }

    func testBezelColorDecodesWhenKnownNewOrMissing() throws {
        let cases: [(json: String?, color: BezelColor)] = [
            (#""blue""#, .blue), (#""multicolor""#, .multicolor), (#""chartreuse""#, .unknown), ("null", .unknown), ("7", .unknown), (nil, .unknown)
        ]
        for (json, color) in cases {
            let response = try ScanJSON.response(match: ScanJSON.sure, bezelColor: json)
            XCTAssertEqual(response.traits.bezelColor, color, json ?? "missing")
            XCTAssertEqual(response.traits.bezelType, "fluted")
            XCTAssertEqual(try JSONDecoder().decode(ScanTraits.self, from: JSONEncoder().encode(response.traits)), response.traits)
        }
    }

    func testBezelColorsMatchTheServerContract() throws {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        let contract = try String(
            contentsOf: root.appendingPathComponent("supabase/functions/_shared/scan/types.ts"), encoding: .utf8
        )
        let start = try XCTUnwrap(contract.range(of: "export const BEZEL_COLORS = [")).upperBound
        let end = try XCTUnwrap(contract.range(of: "]", range: start..<contract.endIndex)).lowerBound
        let values = contract[start..<end].split(separator: ",")
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\" \n")) }
            .filter { !$0.isEmpty }
        XCTAssertEqual(values, BezelColor.allCases.map(\.rawValue))
    }

    func testEveryBundledLookHasACutout() {
        let rendered = Set(WatchCatalog.renderedReferences.map(\.id))
        for look in BundledLook.all { XCTAssertTrue(rendered.contains(look.id), look.id) }
    }

    func testFailuresKeepTheirReason() {
        func backend(_ status: Int, _ code: String = "error") -> SupabaseBackendError {
            SupabaseBackendError(statusCode: status, code: code, message: "", requestID: nil)
        }
        XCTAssertEqual(ScanFailure(backend(401)), .signedOut)
        XCTAssertEqual(ScanFailure(backend(429)), .dailyLimit)
        XCTAssertEqual(ScanFailure(backend(504)), .server)
        XCTAssertEqual(ScanFailure(URLError(.notConnectedToInternet)), .offline)
        XCTAssertEqual(ScanFailure(URLError(.timedOut)), .server)
        XCTAssertEqual(ScanFailure(ScanFailure.notConnected), .notConnected)
    }
}

final class WatchScanClientTests: XCTestCase {
    override func tearDown() {
        ScanURLProtocol.handler = nil
    }

    func testScanSendsThePhotoAndDialTextAndDecodesTheAnswer() async throws {
        let client = try makeClient { request in
            if request.url?.path.hasSuffix("/auth/v1/signup") == true { return (200, ScanJSON.session) }
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertTrue(request.url?.path.hasSuffix("/functions/v1/identify-watch") == true)
            XCTAssertNotNil(request.value(forHTTPHeaderField: "Authorization"))
            return (200, Data(ScanJSON.text(match: ScanJSON.sure).utf8))
        }
        _ = try await client.signInAnonymously()
        let response = try await client.identifyWatch(imageData: Data([0xff, 0xd8, 0xff]), dialText: ["ROLEX"])
        XCTAssertEqual(response.match.kindName, "sure")
        let body = try XCTUnwrap(ScanURLProtocol.lastBody)
        XCTAssertTrue(String(decoding: body, as: UTF8.self).contains("ROLEX"))
    }

    func testScanSendsBothPhotosAndKeepsTheirTextSeparate() async throws {
        let client = try makeClient { request in
            if request.url?.path.hasSuffix("/auth/v1/signup") == true { return (200, ScanJSON.session) }
            return (200, Data(ScanJSON.text(match: ScanJSON.sure).utf8))
        }
        let front = Data([0xff, 0xd8, 1]), back = Data([0xff, 0xd8, 2])
        let scanner = RemoteWatchScanner(client: client, ensureSession: { _ = try await client.signInAnonymously() })
        _ = try await scanner.scan(jpeg: front, dialText: ["ROLEX"], casebackJPEG: back, casebackText: ["126300"])
        let data = try XCTUnwrap(ScanURLProtocol.lastBody)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(body["image_base64"] as? String, front.base64EncodedString())
        XCTAssertEqual(body["caseback_image_base64"] as? String, back.base64EncodedString())
        XCTAssertEqual(body["ocr_text"] as? [String], ["ROLEX"])
        XCTAssertEqual(body["caseback_ocr_text"] as? [String], ["126300"])
    }

    func testArtworkCallDecodesAPicture() async throws {
        let client = try makeClient { request in
            if request.url?.path.hasSuffix("/auth/v1/signup") == true { return (200, ScanJSON.session) }
            XCTAssertTrue(request.url?.path.hasSuffix("/functions/v1/watch-artwork") == true)
            return (200, Data(#"{"artwork":{"status":"ready","key":"k","url":"https://x/y.png"}}"#.utf8))
        }
        _ = try await client.signInAnonymously()
        let artwork = try await client.watchArtwork(scanID: "s", modelID: "m")
        XCTAssertEqual(artwork, .ready(key: "k", url: "https://x/y.png"))
    }

    func testPriceCallDecodesEveryStatus() async throws {
        var reply = ""
        let client = try makeClient { request in
            if request.url?.path.hasSuffix("/auth/v1/signup") == true { return (200, ScanJSON.session) }
            XCTAssertTrue(request.url?.path.hasSuffix("/functions/v1/watch-price") == true)
            return (200, Data(#"{"price":\#(reply)}"#.utf8))
        }
        _ = try await client.signInAnonymously()
        let ticket = PriceTicket(scanID: "s", modelID: nil)
        for (json, expected) in [
            (#"{"status":"pending"}"#, ScanPrice.pending), (#"{"status":"none"}"#, .none),
            (#"{"status":"ready","estimate":\#(ScanJSON.listings)}"#, .ready(try ScanJSON.listingsEstimate()))
        ] {
            reply = json
            let price = try await client.watchPrice(ticket)
            XCTAssertEqual(price, PriceAnswer(price: expected), "An older server sends no report")
        }
        let body = try XCTUnwrap(ScanURLProtocol.lastBody)
        XCTAssertEqual(String(decoding: body, as: UTF8.self), #"{"scan_id":"s"}"#)
    }

    func testPriceReportExplainsEachSearchAndSurvivesNewReasons() throws {
        let report = try JSONDecoder().decode(PriceReport.self, from: Data(ScanJSON.report.utf8))
        XCTAssertEqual(report.searches[0].outcome, "8 found, 0 matched, which is too few.")
        XCTAssertEqual(report.searches[0].leftOut, "Left out: another color (6), not a match (2)")
        XCTAssertEqual(report.searches[1].outcome, "This version is sold in another color, so it was skipped.")
        XCTAssertEqual([report.counted.count, report.leftOut.count], [1, 1])
        XCTAssertNil(report.leftOut[0].link, "Only web links open")
        XCTAssertEqual(report.note, "This search ran earlier. eBay listings are shown only right after a search.")
    }

    func testASessionFromAnotherProjectIsNotReused() throws {
        func session(_ issuer: String) -> SupabaseSession {
            let payload = Data(#"{"iss":"\#(issuer)"}"#.utf8).base64EncodedString().replacingOccurrences(of: "=", with: "")
            return SupabaseSession(accessToken: "h.\(payload).s", refreshToken: "r", userID: UUID(), expiresAt: nil)
        }
        let staging = try XCTUnwrap(URL(string: "https://staging.supabase.co")), local = try XCTUnwrap(URL(string: "http://127.0.0.1:54321"))
        XCTAssertFalse(session("https://old.supabase.co/auth/v1").isIssued(by: staging))
        XCTAssertTrue(session("https://staging.supabase.co/auth/v1").isIssued(by: staging))
        XCTAssertTrue(session("http://localhost:54321/auth/v1").isIssued(by: local))
        XCTAssertTrue(SupabaseSession(accessToken: "opaque", refreshToken: "r", userID: UUID(), expiresAt: nil).isIssued(by: staging))
    }

    func testConcurrentRefreshesCoalesceIntoOneGoTrueCallAndNotifyObserver() async throws {
        let lock = NSLock()
        var refreshCount = 0
        var refreshedTokens: [String] = []
        let userID = UUID()
        let expiring = SupabaseSession(
            accessToken: "old-token",
            refreshToken: "refresh-1",
            userID: userID,
            expiresAt: Date().addingTimeInterval(-10)
        )
        let client = try makeClient(initialSession: expiring, onRefresh: { session in
            lock.lock()
            refreshedTokens.append(session.refreshToken)
            lock.unlock()
        }) { request in
            if request.url?.path == "/auth/v1/token" {
                lock.lock()
                refreshCount += 1
                lock.unlock()
                Thread.sleep(forTimeInterval: 0.05)
                let body = Data("""
                {"access_token":"new-token","refresh_token":"refresh-2","expires_at":\(Date().addingTimeInterval(3600).timeIntervalSince1970),
                "user":{"id":"\(userID.uuidString.lowercased())","is_anonymous":true}}
                """.utf8)
                return (200, body)
            }
            if request.value(forHTTPHeaderField: "Authorization") == "Bearer new-token" {
                return (200, Data(#"{"artwork":{"status":"none"}}"#.utf8))
            }
            return (401, Data(#"{"code":"unauthorized","message":"expired"}"#.utf8))
        }

        async let first = client.watchArtwork(scanID: "scan", modelID: "m1")
        async let second = client.watchArtwork(scanID: "scan", modelID: "m2")
        let (a, b) = try await (first, second)
        XCTAssertEqual([a, b], [.none, .none])
        XCTAssertEqual(refreshCount, 1)
        XCTAssertEqual(refreshedTokens, ["refresh-2"])
    }

    func testRemoteWatchScannerEnsuresSessionForArtworkAndPrice() async throws {
        let lock = NSLock()
        var ensured = 0
        let client = try makeClient(initialSession: SupabaseSession(
            accessToken: "tok",
            refreshToken: "ref",
            userID: UUID(),
            expiresAt: Date().addingTimeInterval(3600)
        )) { request in
            if request.url?.path.contains("watch-artwork") == true {
                return (200, Data(#"{"artwork":{"status":"none"}}"#.utf8))
            }
            return (200, Data(#"{"price":{"status":"none"}}"#.utf8))
        }
        let scanner = RemoteWatchScanner(client: client) {
            lock.lock()
            ensured += 1
            lock.unlock()
        }
        _ = try await scanner.artwork(scanID: "s", modelID: "m")
        _ = try await scanner.price(PriceTicket(scanID: "s", modelID: "m"))
        XCTAssertEqual(ensured, 2)
    }

    private func makeClient(
        initialSession: SupabaseSession? = nil,
        onRefresh: (@Sendable (SupabaseSession) -> Void)? = nil,
        _ handler: @escaping (URLRequest) throws -> (Int, Data)
    ) throws -> SupabaseHTTPClient {
        ScanURLProtocol.handler = handler
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ScanURLProtocol.self]
        return SupabaseHTTPClient(
            configuration: try XCTUnwrap(
                SupabaseConfiguration(urlString: "http://127.0.0.1:54421", anonKey: "sb_publishable_test")
            ),
            urlSession: URLSession(configuration: configuration),
            initialSession: initialSession,
            onRefresh: onRefresh
        )
    }
}

@MainActor
final class WatchScanAppTests: XCTestCase {
    private var directory: URL!
    private let photo = PreparedWatchPhoto(jpeg: Data([0xff, 0xd8]), dialText: [], source: .camera, problem: nil)

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("watchapp-scan-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    /// The old stand-in hashed the photo into a catalog watch. Many photos, so a hash cannot slip through.
    func testAPhotoWithNoServerNeverBecomesAWatch() async {
        let state = makeState(DisconnectedWatchScanner())
        for byte in UInt8.min...UInt8.max {
            var varied = photo
            varied.jpeg = Data([0xff, 0xd8, byte])
            do {
                let response = try await state.scan(varied, caseback: photo)
                return XCTFail("Got \(response.match)")
            } catch {
                XCTAssertEqual(error as? ScanFailure, .notConnected)
            }
        }
        XCTAssertTrue(state.watches.isEmpty)
        let events = state.service.loadSnapshot().events
        XCTAssertFalse(events.contains { $0.name == "watch_identified" || $0.name == "ai_call" })
        XCTAssertEqual(events.last { $0.name == "scan_failed" }?.properties["reason"], "not_connected")
    }

    /// The default wiring, not only an injected stand-in.
    func testAnAppWithoutAServerAddressHasNoScanner() async {
        let state = AppState(
            service: LocalWatchAppService(directory: directory), authManager: AuthManager(client: nil)
        )
        do {
            _ = try await state.scan(photo, caseback: photo)
            XCTFail("A scan needs a server")
        } catch {
            XCTAssertEqual(error as? ScanFailure, .notConnected)
        }
    }

    func testScanWaitsForDownloadAndCanRetryAFailedImage() async throws {
        let response = try ScanJSON.response(match: ScanJSON.sure)
        let ready = ScanArtwork.ready(key: "gate", url: "https://example.invalid/gate.png")
        let scanner = StubScanner(response: response, artwork: [ready, ready])
        let loader = ScanPictureLoadProbe()
        let state = makeState(scanner, loadPicture: { _, _ in await loader.load() })
        let details = try XCTUnwrap(ScanAnswer.identification(from: response)?.scan)
        state.requestPicture(details.picture)
        for _ in 0..<200 {
            if await loader.calls > 0 { break }
            try await Task.sleep(for: .milliseconds(1))
        }
        XCTAssertEqual(state.pictureState(for: details), .generating, "A ready URL is not a displayed image")
        await loader.finish(false)
        for _ in 0..<200 where state.pictureState(for: details) == .generating {
            try await Task.sleep(for: .milliseconds(1))
        }
        XCTAssertEqual(state.pictureState(for: details), .failed)
        XCTAssertNil(state.picture(for: details).url)
        await loader.finish(true)
        state.requestPicture(details.picture)
        for _ in 0..<200 where state.pictureState(for: details) != .ready {
            try await Task.sleep(for: .milliseconds(1))
        }
        XCTAssertEqual(state.pictureState(for: details), .ready)
        XCTAssertEqual(state.picture(for: details).url, "https://example.invalid/gate.png")
        let calls = await loader.calls
        XCTAssertEqual(calls, 2)
    }

    func testScanImageTimeoutOffersRetryInsteadOfStayingBusyForever() async throws {
        let response = try ScanJSON.response(match: ScanJSON.sure)
        let scanner = StubScanner(response: response, artwork:
            Array(repeating: .pending(key: "gate"), count: 4) + [.ready(key: "gate", url: "https://example.invalid/gate.png")])
        let state = makeState(scanner)
        let details = try XCTUnwrap(ScanAnswer.identification(from: response)?.scan)
        state.requestPicture(details.picture)
        for _ in 0..<200 where state.pictureState(for: details) != .failed {
            try await Task.sleep(for: .milliseconds(1))
        }
        XCTAssertEqual(state.pictureState(for: details), .failed)
        state.requestPicture(details.picture)
        for _ in 0..<200 where state.pictureState(for: details) != .ready {
            try await Task.sleep(for: .milliseconds(1))
        }
        XCTAssertEqual(state.pictureState(for: details), .ready)
        let priceCalls = await scanner.priceCalls
        XCTAssertEqual(priceCalls, 0)
    }

    func testASavedWatchGetsItsPictureOnceItIsReady() async throws {
        let scanner = StubScanner(
            response: try ScanJSON.response(match: ScanJSON.sure),
            artwork: [.pending(key: "look"), .ready(key: "look", url: "https://example.invalid/look.png")]
        )
        let state = makeState(scanner)
        let response = try await state.scan(photo, caseback: photo)
        let details = try XCTUnwrap(ScanAnswer.identification(from: response)?.scan)
        try state.addWatch(draft(reference: "", cents: nil, picture: state.picture(for: details)))
        state.requestPicture(details.picture)
        for _ in 0..<200 where state.watches.first?.picture?.url == nil { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(state.watches.first?.picture?.url, "https://example.invalid/look.png")
        (state.service as? LocalWatchAppService)?.flushPendingEvents()
        let reopened = LocalWatchAppService(directory: directory).loadSnapshot()
        XCTAssertEqual(reopened.watches.first?.picture?.key, "look")
    }

    func testFreeScanAndReportNeverRequestPriceEvenAfterRelaunch() async throws {
        let scanner = StubScanner(response: try ScanJSON.response(match: ScanJSON.sure),
                                  prices: [.ready(try ScanJSON.listingsEstimate())])
        let state = makeState(scanner, paid: false)
        let response = try await state.scan(photo, caseback: photo)
        let result = try XCTUnwrap(ScanAnswer.identification(from: response)).identificationOnly()
        XCTAssertNil(result.estimatedMarketValueCents)
        XCTAssertNil(result.scan?.scanEstimate)
        XCTAssertTrue(result.historicalSeries.isEmpty)
        let ticket = try XCTUnwrap(result.scan?.ticket)
        state.requestPrice(ticket)
        state.loadPriceReport(ticket)
        XCTAssertFalse(state.isPricing(ticket))
        // Older saved tickets must also respect current access on relaunch.
        try state.addWatch(draft(reference: "", cents: nil, picture: .unavailable, price: WatchPrice(ticket: ticket)))
        (state.service as? LocalWatchAppService)?.flushPendingEvents()
        let reopened = makeState(scanner, paid: false)
        await Task.yield()
        let calls = await scanner.priceCalls
        XCTAssertEqual(calls, 0)
        XCTAssertTrue(reopened.valuations.isEmpty)
        XCTAssertFalse(reopened.canRevealCollectionValue)
    }

    func testPaidIdentificationDoesNotStartPricingUntilRequested() async throws {
        let scanner = StubScanner(response: try ScanJSON.response(match: ScanJSON.sure),
                                  prices: [.ready(try ScanJSON.listingsEstimate())])
        let state = makeState(scanner)
        let response = try await state.scan(photo, caseback: photo)
        let result = try XCTUnwrap(ScanAnswer.identification(from: response)).identificationOnly()
        let before = await scanner.priceCalls
        XCTAssertEqual(before, 0)
        XCTAssertNil(result.estimatedMarketValueCents)
        let ticket = try XCTUnwrap(result.scan?.ticket)
        state.requestPrice(ticket)
        for _ in 0..<200 where state.isPricing(ticket) { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(state.price(for: ticket)?.valueCents, 62_500)
    }

    func testCancelledPriceDoesNotPublishALateAnswerAndCanBeRetried() async throws {
        let found = try ScanJSON.listingsEstimate()
        let scanner = StubScanner(response: try ScanJSON.response(match: ScanJSON.sure), prices: [.ready(found), .ready(found)], priceDelay: .milliseconds(50))
        let state = makeState(scanner)
        let ticket = PriceTicket(scanID: "cancelled", modelID: "dj41")
        state.requestPrice(ticket)
        for _ in 0..<100 {
            if await scanner.priceCalls > 0 { break }
            try await Task.sleep(for: .milliseconds(1))
        }
        state.cancelPriceRequest(ticket)
        XCTAssertFalse(state.isPricing(ticket))
        try await Task.sleep(for: .milliseconds(80))
        XCTAssertNil(state.price(for: ticket))
        state.requestPrice(ticket)
        for _ in 0..<200 where state.isPricing(ticket) { try await Task.sleep(for: .milliseconds(5)) }
        XCTAssertEqual(state.price(for: ticket), found)
    }

    func testUnpricedIdentificationDoesNotAcquireAValueFromMarketRefresh() async throws {
        let state = makeState(DisconnectedWatchScanner())
        try state.addWatch(draft(reference: "126300", cents: nil, picture: .unavailable))
        let market = ScanMarketSpy()
        await state.refreshMarketPricing(client: market)
        let calls = await market.calls
        XCTAssertEqual(calls, 0)
        XCTAssertTrue(state.valuations.isEmpty)
    }

    func testPriceWaitsForVerifiedPurchaseButNeverRetriesALostSession() async throws {
        let response = try ScanJSON.response(match: ScanJSON.sure)
        let found = try ScanJSON.listingsEstimate()
        let ticket = PriceTicket(scanID: "scan", modelID: nil)
        let pending = SupabaseBackendError(statusCode: 403, code: "forbidden", message: "", requestID: nil)
        let scanner = StubScanner(response: response, prices: [.ready(found)], priceFailures: [pending])
        let polling = ScanPolling(waits: [.milliseconds(1)])
        let answer = await polling.price(ticket, scanner: scanner)
        XCTAssertEqual(answer?.price, .ready(found))
        let calls = await scanner.priceCalls
        XCTAssertEqual(calls, 2)

        let expired = StubScanner(response: response, priceFailures: [pending, pending])
        let unfinished = await polling.price(ticket, scanner: expired)
        XCTAssertNil(unfinished, "An entitlement that never verifies stops at the polling limit")
        let expiredCalls = await expired.priceCalls
        XCTAssertEqual(expiredCalls, 2)

        let signedOut = StubScanner(response: response, prices: [.ready(found)], priceFailures: [
            SupabaseBackendError(statusCode: 401, code: "unauthorized", message: "", requestID: nil)
        ])
        let refused = await polling.price(ticket, scanner: signedOut)
        XCTAssertEqual(refused?.price, ScanPrice.none)
        let signedOutCalls = await signedOut.priceCalls
        XCTAssertEqual(signedOutCalls, 1)
    }

    func testPriceDeadlineIncludesTheNetworkRequest() async throws {
        let scanner = StubScanner(response: try ScanJSON.response(match: ScanJSON.sure),
                                  prices: [.ready(try ScanJSON.listingsEstimate())], priceDelay: .seconds(5))
        let polling = ScanPolling(waits: [.seconds(5)], priceTimeout: .milliseconds(30))
        let start = ContinuousClock.now
        let result = await polling.priceResult(PriceTicket(scanID: "slow", modelID: nil), scanner: scanner)
        guard case .issue(.timedOut) = result else { return XCTFail("The network request must fit inside the deadline") }
        XCTAssertLessThan(start.duration(to: .now), .seconds(1))
    }

    func testPriceAccessDenialsHaveAShortRetryBudget() async throws {
        let refusal = SupabaseBackendError(statusCode: 403, code: "forbidden", message: "", requestID: nil)
        let scanner = StubScanner(response: try ScanJSON.response(match: ScanJSON.sure), priceFailures: Array(repeating: refusal, count: 20))
        let polling = ScanPolling(waits: Array(repeating: .milliseconds(1), count: 20))
        let result = await polling.priceResult(PriceTicket(scanID: "denied", modelID: nil), scanner: scanner)
        guard case .issue(.access) = result else { return XCTFail("Show an access problem, not missing market evidence") }
        let count = await scanner.priceCalls
        XCTAssertEqual(count, 4)
    }

    func testTimexT80HasTheVerifiedModelFamilyFact() {
        for name in ["T80", "T 80", "Timex T80", "T80 Digital"] {
            XCTAssertEqual(WatchStoryFacts.resolve(serverFact: nil, brand: "Timex", model: name),
                           "The T80 traces its digital roots to 1974, when Timex introduced its first LCD watch.")
        }
        XCTAssertNil(WatchStoryFacts.resolve(serverFact: nil, brand: "Casio", model: "T80"))
    }

    func testScanPriceRoutingKeepsDismissalSeparateFromPurchase() {
        XCTAssertEqual(ScanPricingStep.afterRequest(hasPaidAccess: false), .paywall)
        XCTAssertEqual(ScanPricingStep.afterRequest(hasPaidAccess: true), .price)
        XCTAssertEqual(ScanPricingStep.afterPaywall(didUnlock: false), .paywallDismissed)
        XCTAssertEqual(ScanPricingStep.afterPaywall(didUnlock: true), .price)
        XCTAssertTrue(ScanPricingStep.paywallDismissed.offersPriceLookup)
        XCTAssertFalse(ScanPricingStep.saveOnly.offersPriceLookup)
    }

    func testASavedWatchGetsItsPriceOnceItIsFound() async throws {
        let found = try ScanJSON.listingsEstimate()
        let state = makeState(StubScanner(
            response: try ScanJSON.response(match: ScanJSON.unlisted, estimate: "null"), prices: [.pending, .ready(found)]
        ))
        let ticket = PriceTicket(scanID: "scan", modelID: nil)
        try state.addWatch(draft(reference: "", cents: nil, picture: .unavailable, price: WatchPrice(ticket: ticket)))
        state.requestPrice(ticket)
        XCTAssertTrue(state.isPricing(ticket))
        for _ in 0..<200 where state.isPricing(ticket) { try await Task.sleep(for: .milliseconds(10)) }
        let watch = try XCTUnwrap(state.watches.first)
        XCTAssertEqual(state.latestValuation(for: watch.id)?.estimatedValueCents, 62_500)
        XCTAssertEqual(state.latestValuation(for: watch.id)?.source, "catalog", "The server refuses other sources")
        XCTAssertEqual(watch.price?.sources.map(\.site), ["hodinkee.com"])
        (state.service as? LocalWatchAppService)?.flushPendingEvents()
        XCTAssertEqual(LocalWatchAppService(directory: directory).loadSnapshot().watches.first?.price, watch.price)
    }

    func testOnlyAnOldPriceShowsItsDate() throws {
        let now = try Date("2026-12-30T12:00:00Z", strategy: .iso8601)
        XCTAssertNil(PriceAge.label("2026-12-29", now: now))
        XCTAssertNil(PriceAge.label("2026-11-30", now: now))
        XCTAssertEqual(PriceAge.label("2026-11-03", now: now), "Nov 3, 2026")
        XCTAssertNil(PriceAge.label(nil, now: now))
        XCTAssertNil(PriceAge.label("not a day", now: now))
    }

    func testAFoundPriceNeverReplacesAValue() throws {
        let service = LocalWatchAppService(directory: directory)
        let price = WatchPrice(ticket: PriceTicket(scanID: "scan", modelID: nil))
        let watch = try service.addWatch(draft(reference: "", cents: 90_000, picture: .unavailable, price: price))
        service.setPrice(try ScanJSON.listingsEstimate(), watchID: watch.id)
        XCTAssertEqual(service.loadSnapshot().valuations.map(\.estimatedValueCents), [90_000])
    }

    func testAWatchWithNoPriceAsksAgainOnTheNextLaunch() async throws {
        let ticket = PriceTicket(scanID: "scan", modelID: nil)
        let response = try ScanJSON.response(match: ScanJSON.unlisted, estimate: "null")
        let first = makeState(StubScanner(response: response, prices: [.none]))
        try first.addWatch(draft(reference: "", cents: nil, picture: .unavailable, price: WatchPrice(ticket: ticket)))
        first.requestPrice(ticket)
        for _ in 0..<200 where first.isPricing(ticket) { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(first.valuations.isEmpty)
        (first.service as? LocalWatchAppService)?.flushPendingEvents()

        let second = makeState(StubScanner(response: response, prices: [.ready(try ScanJSON.listingsEstimate())]))
        for _ in 0..<200 where second.valuations.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(second.valuations.map(\.estimatedValueCents), [62_500])
    }

    func testPollingStopsAtItsLimitAndGivesUpOnADailyLimit() async throws {
        let waits: [Duration] = [.milliseconds(1), .milliseconds(1)]
        let response = try ScanJSON.response(match: ScanJSON.sure)
        let slow = StubScanner(response: response, artwork: Array(repeating: .pending(key: "k"), count: 9))
        let unfinished = await ScanPolling(waits: waits).result(scanID: "s", modelID: "m", scanner: slow)
        XCTAssertNil(unfinished)
        let calls = await slow.artworkCalls
        XCTAssertEqual(calls, 3)
        let limited = StubScanner(response: response, artwork: [], failure: .dailyLimit)
        let refused = await ScanPolling(waits: waits).result(scanID: "s", modelID: "m", scanner: limited)
        XCTAssertEqual(refused, ScanArtwork.none)
    }

    func testAWatchWithNoReferenceAndNoValueWorksEverywhere() throws {
        let state = makeState(DisconnectedWatchScanner())
        try state.addWatch(draft(reference: "", cents: nil, cost: 500_000, picture: .unavailable))
        let watch = try XCTUnwrap(state.watches.first)
        XCTAssertNil(watch.reference)
        XCTAssertNil(state.latestValuation(for: watch.id))
        XCTAssertNil(state.gainLoss(for: watch), "The full cost is not a loss")
        XCTAssertTrue(state.lacksAnyValue)
        XCTAssertNil(state.collectorProfile(id: state.profile.id)?.collectionValueCents, "Others must not see $0")
        XCTAssertEqual(PortfolioAggregator.totals(watches: state.watches, valuations: state.valuations).gainLossCents, 0)

        let poster = CollectionShareSnapshot.make(watches: state.watches, valuations: state.valuations, hidesValues: false)
        XCTAssertNil(poster.watches.first?.valueCents)
        XCTAssertFalse(poster.showsTotal, "A total of nothing known would read as $0")
        XCTAssertNotNil(CollectionShareRenderer.render(poster))
    }

    func testAWishlistWatchWithNoReferenceOrPriceMovesWithoutAValue() throws {
        let state = makeState(DisconnectedWatchScanner())
        let item = try state.service.addWishlistItem(WishlistDraft(
            brand: "Baltic", model: "Aquascaphe", reference: "", estimatedPriceCents: nil,
            notes: nil, artworkStyle: .generic, catalogID: nil
        ))
        let moved = try state.service.moveWishlistItemToCollection(
            id: item.id,
            confirmation: MoveToCollectionDraft(costCents: nil, hasBox: nil, hasPapers: nil, monthBought: Date(), personalNotes: nil)
        )
        XCTAssertEqual(moved.brand, "Baltic")
        XCTAssertNil(moved.reference)
        XCTAssertNil(PortfolioAggregator.latestValuation(for: moved.id, in: state.service.loadSnapshot().valuations))
    }

    func testAStoreSavedBeforePicturesStillOpens() throws {
        let service = LocalWatchAppService(directory: directory)
        try service.addWatch(draft(reference: "124060", cents: 1_000_000, picture: WatchPicture(key: "k", url: "https://x/y.png")))
        service.flushPendingEvents()
        let file = directory.appendingPathComponent("store.json")
        var store = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        var watches = try XCTUnwrap(store["watches"] as? [[String: Any]])
        XCTAssertNotNil(watches[0].removeValue(forKey: "picture"))
        store["watches"] = watches
        try JSONSerialization.data(withJSONObject: store).write(to: file)

        let reopened = LocalWatchAppService(directory: directory).loadSnapshot()
        XCTAssertEqual(reopened.watches.map(\.reference), ["124060"])
        XCTAssertNil(reopened.watches.first?.picture)
    }

    func testChoosingReferenceOutsideBundledLookMakesPicturePendingAndFetchesArtwork() async throws {
        let subText = """
        {"scan_id":"sub","match":{"kind":"sure","model":{"id":"sub","brand":"Rolex","name":"Submariner","aliases":[],"rank":1}},
        "traits":{"brand":"Rolex","model_family":"Submariner","variant":"","dial_color":"black",
        "bezel_type":"dive","bezel_color":"black","complications":[],"case_shape":"round","case_material":"steel","strap_type":"metal_bracelet",
        "visible_dial_text":[],"optional_candidate_refs":["124060","126610LV"]},"estimate":\(ScanJSON.estimate(value: 1_200_000)),
        "artwork":{"status":"pending","key":"lv"},"model_used":"test","quota_remaining_24h":4}
        """
        let response = try JSONDecoder().decode(ScanResponse.self, from: Data(subText.utf8))
        let initial = try XCTUnwrap(ScanAnswer.identification(from: response))
        XCTAssertEqual(initial.scan?.picture.bundledID, "rolex-submariner-124060")
        XCTAssertEqual(initial.scan?.picture.isPending, false)

        let updated = initial.choosing(reference: "126610LV")
        let scan = try XCTUnwrap(updated.scan)
        XCTAssertNil(scan.picture.bundledID)
        XCTAssertTrue(scan.picture.isPending)

        let scanner = StubScanner(
            response: response,
            artwork: [.ready(key: "lv", url: "https://example.invalid/lv.png")]
        )
        let state = makeState(scanner)
        state.requestPicture(scan.picture)
        for _ in 0..<200 where state.picture(for: scan).url == nil { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(state.picture(for: scan).url, "https://example.invalid/lv.png")
    }

    func testDeleteAccountAndResetCancelInFlightScanRequestsAndClearProgress() async throws {
        let response = try ScanJSON.response(match: ScanJSON.unlisted, estimate: "null")
        let scanner = StubScanner(
            response: response,
            artwork: Array(repeating: .pending(key: "k"), count: 10),
            prices: Array(repeating: .pending, count: 10)
        )
        let state = AppState(
            service: LocalWatchAppService(directory: directory),
            authManager: AuthManager(client: nil),
            scanner: scanner,
            polling: ScanPolling(waits: Array(repeating: .seconds(5), count: 5))
        )
        let ticket = PriceTicket(scanID: "scan", modelID: nil)
        state.setTesterPlan(.standardAnnual)
        state.requestPrice(ticket)
        state.requestPicture(WatchPicture(scanID: "scan", modelID: nil))
        XCTAssertTrue(state.isPricing(ticket))

        state.resetToOnboarding()
        XCTAssertFalse(state.isPricing(ticket))
        XCTAssertNil(state.price(for: ticket))

        state.setTesterPlan(.standardAnnual)
        state.requestPrice(ticket)
        XCTAssertTrue(state.isPricing(ticket))
        state.deleteAccount()
        XCTAssertFalse(state.isPricing(ticket))
        XCTAssertNil(state.price(for: ticket))
    }

    func testAFollowUpDecodesItsQuestionAndOlderAnswersStillDecode() throws {
        let old = try ScanJSON.response(match: ScanJSON.choose)
        XCTAssertNil(old.question)
        XCTAssertNil(old.canFollowUp)
        XCTAssertNil(old.needsCaseback)
        let text = ScanJSON.text(match: ScanJSON.choose).replacingOccurrences(
            of: #""model_used""#,
            with: #""can_follow_up":true,"question":{"text":"Date window?","options":["Yes","No"]},"model_used""#
        )
        let asked = try JSONDecoder().decode(ScanResponse.self, from: Data(text.utf8))
        XCTAssertEqual(asked.question, ScanQuestion(text: "Date window?", options: ["Yes", "No"]))
        XCTAssertEqual(asked.canFollowUp, true)
    }

    func testAFollowUpSendsTheScanAndEveryAnswer() throws {
        let body = try JSONEncoder().encode(ScanFollowUp(
            scanID: "scan", answers: [ScanQuestionAnswer(question: "Date window?", answer: "")]
        ))
        let sent = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(sent["scan_id"] as? String, "scan")
        XCTAssertEqual(sent["answers"] as? [[String: String]], [["question": "Date window?", "answer": ""]])
        XCTAssertEqual(sent["can_type"] as? Bool, true)
        XCTAssertNil(sent["back_image_base64"])
    }

    func testAQuestionAboutTheBackHasNoOptions() throws {
        let json = #"{"text":"What’s on the back of the watch?","options":[],"kind":"back"}"#
        let question = try JSONDecoder().decode(ScanQuestion.self, from: Data(json.utf8))
        XCTAssertTrue(question.asksForBack)
        XCTAssertFalse(ScanQuestion(text: "Date window?", options: ["Yes", "No"]).asksForBack)
    }

    @MainActor
    func testAFailedFollowUpGivesNothingSoTheScanKeepsItsAnswer() async throws {
        let state = makeState(StubScanner(response: try ScanJSON.response(match: ScanJSON.choose), failure: .server))
        let photo = PreparedWatchPhoto(jpeg: Data(), dialText: [], source: .camera, problem: nil)
        let answer = await state.followUp(photo, scanID: "scan", answers: [])
        XCTAssertNil(answer)
    }

    private func makeState(
        _ scanner: WatchScanning,
        paid: Bool = true,
        loadPicture: @escaping @Sendable (String, String) async -> Bool = { _, _ in true }
    ) -> AppState {
        let service = LocalWatchAppService(directory: directory)
        if paid { service.setTesterPlan(.standardAnnual, offer: .listPrice) }
        return AppState(
            service: service,
            authManager: AuthManager(client: nil),
            scanner: scanner,
            polling: ScanPolling(waits: Array(repeating: .milliseconds(1), count: 3)),
            loadScanPicture: loadPicture
        )
    }

    private func draft(reference: String, cents: Int?, cost: Int? = nil, picture: WatchPicture?, price: WatchPrice? = nil) -> WatchDraft {
        WatchDraft(
            brand: "Rolex", model: "Datejust 41", reference: reference, costCents: cost,
            identificationStatus: .identified, identificationConfidence: nil, artworkStyle: .generic,
            photoPath: nil, estimatedMarketValueCents: cents, historicalSeries: [], picture: picture, price: price
        )
    }
}

private actor StubScanner: WatchScanning {
    let response: ScanResponse
    private var queue: [ScanArtwork]
    private var prices: [ScanPrice]
    private var priceFailures: [SupabaseBackendError]
    private let failure: ScanFailure?
    private let priceDelay: Duration?
    private(set) var artworkCalls = 0
    private(set) var priceCalls = 0

    var report: PriceReport?

    init(response: ScanResponse, artwork: [ScanArtwork] = [], prices: [ScanPrice] = [], failure: ScanFailure? = nil, priceFailures: [SupabaseBackendError] = [], priceDelay: Duration? = nil) {
        self.response = response
        self.prices = prices
        self.priceFailures = priceFailures
        queue = artwork
        self.failure = failure
        self.priceDelay = priceDelay
    }

    func scan(jpeg: Data, dialText: [String], casebackJPEG: Data, casebackText: [String]) async throws -> ScanResponse { response }

    func followUp(scanID: String, jpeg: Data, dialText: [String], answers: [ScanQuestionAnswer], back: Data?) async throws -> ScanResponse {
        if let failure { throw failure }
        return response
    }

    func artwork(scanID: String, modelID: String?) async throws -> ScanArtwork {
        artworkCalls += 1
        if let failure { throw failure }
        return queue.isEmpty ? .none : queue.removeFirst()
    }

    func price(_ ticket: PriceTicket) async throws -> PriceAnswer {
        priceCalls += 1
        if let priceDelay { try? await Task.sleep(for: priceDelay) }
        if !priceFailures.isEmpty { throw priceFailures.removeFirst() }
        if let failure { throw failure }
        return PriceAnswer(price: prices.isEmpty ? .none : prices.removeFirst(), report: report)
    }
}

private enum ScanJSON {
    static let unlisted = #"{"kind":"unlisted","brand":"Baltic","name":"Aquascaphe"}"#
    static let listings = """
    {"value_cents":62500,"low_cents":55000,"high_cents":72500,"currency_code":"USD","basis":"listings",
    "sources":[{"site":"hodinkee.com","url":"https://hodinkee.com/a"}]}
    """

    static func listingsEstimate() throws -> ScanEstimate {
        try JSONDecoder().decode(ScanEstimate.self, from: Data(listings.utf8))
    }

    static let sure = """
    {"kind":"sure","model":{"id":"dj41","brand":"Rolex","name":"Datejust 41","aliases":["Datejust II"],"rank":1}}
    """
    static let choose = """
    {"kind":"choose","options":[
    {"model_id":"dj41","model":"Datejust 41","difference":"One time zone"},
    {"model_id":"sky","model":"Sky-Dweller","difference":"Two time zones"}]}
    """
    static let report = """
    {"read":{"brand":"Timex","name":"T80","reference":null,"dial_color":"silver","case_material":"unknown","is_listed":false},
    "searches":[
    {"site":"ebay","query":"Timex T80, silver dial","is_guess":false,"found":8,"used":0,"dropped":{"other_color":6,"brand_new_reason":2},"result":"too_few"},
    {"site":"ebay","query":"Timex TW2R67000","is_guess":true,"found":8,"used":8,"dropped":{},"result":"other_color"}],
    "listings":[
    {"title":"Timex T80","price_cents":6000,"site":"shop.com","url":"https://shop.com/a","dropped":null},
    {"title":"Timex T80 Black","price_cents":9000,"site":"shop.com","url":"javascript:alert(1)","dropped":"other_color"}],
    "is_saved":true,"is_own_price":false}
    """
    static let session = Data("""
    {"access_token":"token","refresh_token":"refresh","expires_in":3600,"token_type":"bearer",
    "user":{"id":"\(UUID().uuidString.lowercased())","is_anonymous":true}}
    """.utf8)

    static func estimate(value: Int) -> String {
        """
        {"value_cents":\(value),"low_cents":980000,"high_cents":1340000,"currency_code":"USD","basis":"model"}
        """
    }

    static func text(
        match: String, estimate: String? = nil, artwork: String = #"{"status":"pending","key":"look"}"#,
        bezelColor: String? = #""silver""#
    ) -> String {
        """
        {"scan_id":"scan","match":\(match),"traits":{"brand":"Rolex","model_family":"Datejust","variant":"","dial_color":"green",
        "bezel_type":"fluted",\(bezelColor.map { "\"bezel_color\":\($0)," } ?? "")"complications":[],"case_shape":"round","case_material":"steel","strap_type":"metal_bracelet",
        "visible_dial_text":[],"optional_candidate_refs":["126334"]},"estimate":\(estimate ?? Self.estimate(value: 1_120_000)),
        "artwork":\(artwork),"model_used":"test","quota_remaining_24h":4}
        """
    }

    static func response(
        match: String, estimate: String? = nil, artwork: String = #"{"status":"pending","key":"look"}"#,
        bezelColor: String? = #""silver""#
    ) throws -> ScanResponse {
        try JSONDecoder().decode(ScanResponse.self, from: Data(
            text(match: match, estimate: estimate, artwork: artwork, bezelColor: bezelColor).utf8
        ))
    }
}

private final class ScanURLProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (Int, Data))?
    static var lastBody: Data?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler, let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        Self.lastBody = request.httpBody ?? request.httpBodyStream.map(Self.read)
        do {
            let (status, data) = try handler(request)
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    private static func read(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4_096)
        while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 {
            data.append(contentsOf: buffer.prefix(count))
        }
        return data
    }
}

private actor ScanMarketSpy: MarketPricingReading {
    private(set) var calls = 0
    func dailyCurve(referenceID: String, from: Date?) async -> [WatchPriceDaily] { [] }
    func latestEstimate(catalogID: String?, brand: String?, model: String?, reference: String?) async -> MarketPriceEstimate? {
        calls += 1
        return MarketPriceEstimate(catalogID: catalogID, referenceNumber: reference ?? "", valueCents: 865_000,
                                   series: [], source: "market")
    }
}

private actor ScanPictureLoadProbe {
    private(set) var calls = 0
    private var result: Bool?

    func load() async -> Bool {
        calls += 1
        while result == nil && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(1)) }
        return result ?? false
    }

    func finish(_ result: Bool) { self.result = result }
}
