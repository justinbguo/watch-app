import XCTest
@testable import WatchApp

final class ServerWatchStoreTests: XCTestCase {
    private let base = URL(string: "https://example.supabase.co")!
    private let t80 = ServerModel(
        id: "timex-t80", brand: "Timex", name: "T80", catalogIDs: [],
        pictureKey: "timex-t80.silver", picturePath: "timex-t80/a.webp", valueCents: 8_000
    )
    private let marlin = ServerModel(id: "timex-marlin", brand: "Timex", name: "Marlin", catalogIDs: [])
    private let seamaster = ServerModel(id: "omega-seamaster", brand: "Omega", name: "Seamaster", catalogIDs: [])

    override func tearDown() {
        WatchCatalog.setServerWatches([])
        super.tearDown()
    }

    private func list(_ models: [ServerModel]) {
        WatchCatalog.setServerWatches(ServerWatchStore.watches(from: models, baseURL: base))
    }

    func testAServerModelCanBeSearchedAndHasItsOwnBrandTab() throws {
        XCTAssertTrue(WatchCatalog.search("T80").isEmpty)
        list([marlin, t80])
        let found = try XCTUnwrap(WatchCatalog.search("t80").first)
        XCTAssertEqual(found.picture?.url, "https://example.supabase.co/storage/v1/object/public/watch-artwork/timex-t80/a.webp")
        XCTAssertEqual(found.estimatedMarketValueCents, 8_000)
        XCTAssertEqual(WatchLinkImporter.catalogMatch(from: "Timex T80 watch")?.id, "timex-t80")
        XCTAssertEqual(WatchCatalog.brands.last, "Timex")
        XCTAssertEqual(
            WishlistDiscovery.watches(for: "Timex", favoriteBrand: nil).map(\.model), ["T80", "Marlin"], "Pictures come first"
        )
        let all = WishlistDiscovery.watches(for: WishlistDiscovery.allTab, favoriteBrand: nil)
        XCTAssertTrue(all.contains { $0.id == "timex-t80" })
        XCTAssertFalse(all.contains { $0.id == "timex-marlin" }, "All shows only watches with a picture")
        XCTAssertTrue(WishlistDiscovery.recommended(favoriteBrand: "Timex").allSatisfy(\.isBuiltIn))
    }

    func testAModelTheAppAlreadyHasIsNotListedTwice() {
        list([ServerModel(id: "rolex-submariner", brand: "Rolex", name: "Submariner", catalogIDs: ["rolex-submariner-124060"]), t80])
        XCTAssertNil(WatchCatalog.reference(id: "rolex-submariner"))
        XCTAssertEqual(WatchCatalog.listed.count, WatchCatalog.references.count + 1)
    }

    /// `catalog_id` is a foreign key on the server, so a model id there would make every sync of the watch fail.
    func testAServerModelNeverSavesItsIDAsACatalogIDOrShowsMadeUpHistory() throws {
        list([t80, seamaster])
        let sample = try XCTUnwrap(WatchCatalog.reference(id: "timex-t80"))
        let result = sample.identification(confidence: 0.9)
        XCTAssertNil(result.catalogID)
        XCTAssertTrue(result.historicalSeries.isEmpty)
        XCTAssertNil(WishlistWatch(sample: sample).draft(targetCents: nil, notes: nil).catalogID)
        let page = WatchScanCatalog.result(from: sample)
        XCTAssertTrue(page.attributes.isEmpty)
        XCTAssertNil(page.lowCents)
        // The built-in Seamaster 300M has the same line name, and is a different watch.
        XCTAssertNil(WatchCatalog.bundledArtworkID(for: try XCTUnwrap(WatchCatalog.reference(id: "omega-seamaster"))))
    }

    func testAWishlistWatchKeepsItsPictureAndPriceInTheCollection() throws {
        list([t80])
        var store = LocalStore.fresh()
        let sample = try XCTUnwrap(WatchCatalog.reference(id: "timex-t80"))
        let item = LocalStoreMutations.addWishlistItem(WishlistWatch(sample: sample).draft(targetCents: 5_000, notes: nil), to: &store)
        XCTAssertEqual(WishlistDiscovery.catalogSample(for: item)?.id, "timex-t80")
        let watch = try LocalStoreMutations.moveWishlistItemToCollection(id: item.id, confirmation: MoveToCollectionDraft(monthBought: Date()), in: &store)
        XCTAssertEqual(watch.picture, sample.picture)
        XCTAssertEqual(store.valuations.first { $0.watchID == watch.id }?.estimatedValueCents, 8_000)
    }

    func testTheListIsSavedPagedAndNotFetchedAgainForTenMinutes() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let models = (0..<1_001).map { ServerModel(id: "m\($0)", brand: "Brand", name: "Model \($0)", catalogIDs: []) }
        let calls = Calls()
        let list = ServerWatchStore(baseURL: base, file: file) { offset, limit in
            await calls.add(offset)
            return Array(models.dropFirst(offset).prefix(limit))
        }
        let now = Date()
        let first = await list.refreshIfOld(now: now)
        XCTAssertEqual(first?.count, 1_001)
        let again = await list.refreshIfOld(now: now.addingTimeInterval(599))
        XCTAssertNil(again)
        let offsets = await calls.offsets
        XCTAssertEqual(offsets, [0, 1_000])

        let offline = ServerWatchStore(baseURL: base, file: file) { _, _ in throw URLError(.notConnectedToInternet) }
        let failed = await offline.refreshIfOld(now: now)
        XCTAssertNil(failed)
        let saved = await offline.saved()
        XCTAssertEqual(saved?.count, 1_001)
    }

    func testARowFromTheServerDecodes() throws {
        let json = #"[{"id":"a","brand":"B","name":"C","catalog_ids":[],"picture_key":null,"picture_path":null,"value_cents":null}]"#
        XCTAssertNil(try JSONDecoder().decode([ServerModel].self, from: Data(json.utf8)).first?.valueCents)
    }

    private actor Calls {
        var offsets: [Int] = []
        func add(_ offset: Int) { offsets.append(offset) }
    }
}
