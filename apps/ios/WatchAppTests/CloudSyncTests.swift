import XCTest
@testable import WatchApp

/// Two devices share one fake server that keeps the Postgres rules sync depends on:
/// `updated_at` versions, globally unique ids, the Free cap, and unique handles.
@MainActor
final class CloudSyncTests: XCTestCase {
    private var directories: [URL] = []

    override func tearDown() async throws {
        directories.forEach { try? FileManager.default.removeItem(at: $0) }
    }

    func testAddedWatchReachesASecondDevice() async throws {
        let server = FakeServer()
        let phone = makeDevice(server)
        let tablet = makeDevice(server)
        let watch = try phone.service.addWatch(draft("Rolex", cents: 1_085_001))
        try await expectSynced(phone)
        try await expectSynced(tablet)

        let copy = try XCTUnwrap(tablet.store.watches.first)
        XCTAssertEqual(copy.id, watch.id)
        XCTAssertEqual(copy.costCents, 1_085_001)
        XCTAssertEqual(copy.identificationConfidence, 0.97)
        XCTAssertEqual(tablet.store.valuations.count, phone.store.valuations.count)
        XCTAssertTrue(SyncMerge.pending(in: phone.store).isEmpty)
        XCTAssertTrue(SyncMerge.pending(in: tablet.store).isEmpty)
    }

    /// `watches` has no picture column, so a pull must leave the local one alone.
    func testSyncKeepsTheLocalPictureAndAnEmptyReference() async throws {
        let (phone, tablet, id) = try await twoDevicesWithOneWatch()
        try edit(phone, id) {
            $0.reference = nil
            $0.picture = WatchPicture(key: "look", url: "https://example.invalid/look.png")
        }
        try await expectSynced(phone)
        try await expectSynced(tablet)
        try edit(tablet, id) { $0.condition = "Good" }
        try await expectSynced(tablet)
        try await expectSynced(phone)

        XCTAssertEqual(phone.store.watches.first?.condition, "Good")
        XCTAssertEqual(phone.store.watches.first?.picture?.key, "look")
        XCTAssertNil(phone.store.watches.first?.reference)
        XCTAssertNil(tablet.store.watches.first?.reference)
    }

    func testOfflineEditsSurviveARelaunchAndUploadLater() async throws {
        let server = FakeServer()
        let phone = makeDevice(server)
        await server.setOffline(true)
        _ = try phone.service.addWatch(draft("Omega"))
        let outcome = await phone.sync.sync()
        XCTAssertEqual(outcome, .offline)
        XCTAssertEqual(phone.store.watches.count, 1)
        phone.service.flushPendingEvents()

        let relaunched = makeDevice(server, directory: phone.directory)
        await server.setOffline(false)
        try await expectSynced(relaunched)
        let count = await server.count("watches")
        XCTAssertEqual(count, 1)
    }

    func testEditsToDifferentFieldsBothSurvive() async throws {
        let (phone, tablet, id) = try await twoDevicesWithOneWatch()
        try edit(phone, id) { $0.personalNotes = "Bought in Geneva" }
        try edit(tablet, id) { $0.condition = "Good" }
        try await expectSynced(phone)
        try await expectSynced(tablet)
        try await expectSynced(phone)

        for device in [phone, tablet] {
            XCTAssertEqual(device.store.watches.first?.personalNotes, "Bought in Geneva")
            XCTAssertEqual(device.store.watches.first?.condition, "Good")
        }
    }

    func testAWriteBetweenPullAndPushIsNotOverwritten() async throws {
        let (phone, tablet, id) = try await twoDevicesWithOneWatch()
        try edit(phone, id) { $0.personalNotes = "Mine" }
        try edit(tablet, id) { $0.condition = "Fair" }
        await phone.server.beforeNextUpdate { _ = await tablet.sync.sync() }
        try await expectSynced(phone)

        XCTAssertEqual(phone.store.watches.first?.condition, "Fair")
        XCTAssertEqual(phone.store.watches.first?.personalNotes, "Mine")
    }

    func testDeleteReachesTheOtherDevice() async throws {
        let (phone, tablet, id) = try await twoDevicesWithOneWatch()
        _ = try tablet.service.logWear(watchID: id, on: Date(), note: nil)
        try phone.service.deleteWatch(id: id)
        try await expectSynced(phone)
        try await expectSynced(tablet)

        XCTAssertTrue(tablet.store.watches.isEmpty)
        XCTAssertTrue(tablet.store.valuations.isEmpty)
        XCTAssertTrue(tablet.store.wearLogs.isEmpty)
        let wearCount = await phone.server.count("wear_logs")
        XCTAssertEqual(wearCount, 0)
    }

    func testWearLogReachesASecondDevice() async throws {
        let (phone, tablet, id) = try await twoDevicesWithOneWatch()
        let wear = try phone.service.logWear(watchID: id, on: Date(), note: "Desk day")
        try await expectSynced(phone)
        try await expectSynced(tablet)

        let copy = try XCTUnwrap(tablet.store.wearLogs.first)
        XCTAssertEqual(copy.id, wear.id)
        XCTAssertEqual(copy.watchID, id)
        XCTAssertEqual(copy.note, "Desk day")
        XCTAssertTrue(SyncMerge.pending(in: phone.store).isEmpty)
        XCTAssertTrue(SyncMerge.pending(in: tablet.store).isEmpty)
    }

    func testWearNoteEditsReachTheOtherDevice() async throws {
        let (phone, tablet, id) = try await twoDevicesWithOneWatch()
        _ = try phone.service.logWear(watchID: id, on: Date(), note: "Morning")
        try await expectSynced(phone)
        try await expectSynced(tablet)
        _ = try tablet.service.logWear(watchID: id, on: Date(), note: "Evening")
        try await expectSynced(tablet)
        try await expectSynced(phone)

        XCTAssertEqual(phone.store.wearLogs.first?.note, "Evening")
        XCTAssertEqual(tablet.store.wearLogs.count, 1)
    }

    func testWearPhotoUploadsAndDownloads() async throws {
        let server = FakeServer()
        let phone = makeDevice(server)
        let tablet = makeDevice(server)
        let watch = try phone.service.addWatch(draft("Rolex"))
        try await expectSynced(phone)
        let wear = try phone.service.logWear(
            watchID: watch.id, on: Date(), note: nil, photoData: Data([9, 8, 7])
        )
        try await expectSynced(phone)
        try await expectSynced(tablet)
        let path = try XCTUnwrap(wear.photoPath)
        XCTAssertEqual(tablet.store.wearLogs.first?.photoPath, path)
        XCTAssertEqual(tablet.service.photoData(path: path), Data([9, 8, 7]))
    }

    func testAnEditBeatsADeleteFromEitherSide() async throws {
        let (phone, tablet, id) = try await twoDevicesWithOneWatch()
        try phone.service.deleteWatch(id: id)
        try edit(tablet, id) { $0.personalNotes = "Keep" }
        try await expectSynced(tablet)
        try await expectSynced(phone)
        XCTAssertEqual(phone.store.watches.first?.personalNotes, "Keep")
        XCTAssertFalse(phone.store.valuations.isEmpty)

        try phone.service.deleteWatch(id: id)
        try await expectSynced(phone)
        try edit(tablet, id) { $0.personalNotes = "Keep again" }
        try await expectSynced(tablet)
        try await expectSynced(phone)
        XCTAssertEqual(phone.store.watches.first?.personalNotes, "Keep again")
        XCTAssertEqual(phone.store.valuations.count, tablet.store.valuations.count)
    }

    func testFreeCapKeepsTheFourthWatchOnTheDevice() async throws {
        let server = FakeServer()
        let phone = makeDevice(server)
        phone.service.setTesterPlan(.standardAnnual, offer: .listPrice)
        for brand in ["A", "B", "C", "D"] { _ = try phone.service.addWatch(draft(brand)) }
        let outcome = await phone.sync.sync()
        XCTAssertEqual(outcome, .partial(rejected: 1))
        XCTAssertEqual(phone.store.watches.count, 4)

        await server.setCap(nil)
        try await expectSynced(phone)
        let count = await server.count("watches")
        XCTAssertEqual(count, 4)
    }

    func testWishlistOrderReachesTheOtherDevice() async throws {
        let server = FakeServer()
        let phone = makeDevice(server)
        let tablet = makeDevice(server)
        let ids = try ["A", "B", "C"].map { try phone.service.addWishlistItem(wish($0)).id }
        try await expectSynced(phone)
        try phone.service.reorderWishlist(ids: [ids[2], ids[0], ids[1]])
        try await expectSynced(phone)
        try await expectSynced(tablet)
        XCTAssertEqual(tablet.store.wishlist.map(\.brand), ["C", "A", "B"])
    }

    func testProfileFromOnboardingFillsANewAccountAndAReturningOneWins() async throws {
        let server = FakeServer()
        let phone = makeDevice(server)
        phone.service.updateProfile(displayName: "Sam", handle: "sam", bio: "Divers")
        phone.service.updatePreferences({ var p = CollectorPreferences.default; p.appearance = .dark; return p }())
        try await expectSynced(phone)

        let tablet = makeDevice(server)
        tablet.service.updateProfile(displayName: "Sammy", handle: "sammy", bio: nil)
        try await expectSynced(tablet)
        XCTAssertEqual(tablet.store.profile.displayName, "Sam")
        XCTAssertEqual(tablet.store.profile.handle, "@sam")
        XCTAssertEqual(tablet.store.profile.bio, "Divers")
        XCTAssertEqual(tablet.store.preferences.appearance, .dark)
    }

    func testATakenHandleRevertsAndTheOtherEditsStillSave() async throws {
        let server = FakeServer()
        await server.takeHandle("@taken")
        let phone = makeDevice(server)
        phone.service.updateProfile(displayName: "Sam", handle: "taken", bio: "Divers")
        try await expectSynced(phone)
        XCTAssertEqual(phone.store.profile.displayName, "Sam")
        XCTAssertNotEqual(phone.store.profile.handle, "@taken")
        XCTAssertTrue(SyncMerge.pending(in: phone.store).isEmpty)
    }

    func testDemoCollectionNeverUploadsOrDeletesTheRealOne() async throws {
        let server = FakeServer()
        let phone = makeDevice(server)
        let real = try phone.service.addWatch(draft("Rolex"))
        try await expectSynced(phone)
        phone.service.seedDemoCollection()
        try await expectSynced(phone)
        _ = try phone.service.addWatch(draft("Omega"))
        try await expectSynced(phone)

        let count = await server.count("watches")
        XCTAssertEqual(count, 2)
        XCTAssertTrue(phone.store.watches.contains { $0.id == real.id })
    }

    func testAResetStoreRestoresFromTheServer() async throws {
        let server = FakeServer()
        let phone = makeDevice(server)
        _ = try phone.service.addWatch(draft("Rolex"))
        try await expectSynced(phone)
        phone.service.resetForTesting()
        try await expectSynced(phone)
        XCTAssertEqual(phone.store.watches.count, 1)
    }

    func testAResetDuringASyncDoesNotDeleteServerRows() async throws {
        let (phone, _, id) = try await twoDevicesWithOneWatch()
        try edit(phone, id) { $0.personalNotes = "Edit" }
        await phone.server.beforeNextUpdate { @MainActor in phone.service.resetForTesting() }
        _ = await phone.sync.sync()
        try await expectSynced(phone)
        let count = await phone.server.count("watches")
        XCTAssertEqual(count, 1)
        XCTAssertEqual(phone.store.watches.count, 1)
    }

    func testGuestDataMovesToTheAppleAccount() async throws {
        let server = FakeServer()
        let phone = makeDevice(server)
        let watch = try phone.service.addWatch(draft("Rolex"))
        _ = try phone.service.logWear(watchID: watch.id, on: Date(), note: nil)
        try await expectSynced(phone)

        phone.account.value = CloudSyncAccount(userID: UUID(), isAnonymous: false)
        try await expectSynced(phone)
        let moved = try XCTUnwrap(phone.store.watches.first)
        XCTAssertEqual(phone.store.watches.count, 1)
        XCTAssertEqual(phone.store.wearLogs.first?.watchID, moved.id)
        XCTAssertFalse(phone.store.valuations.isEmpty)
        XCTAssertTrue(SyncMerge.pending(in: phone.store).isEmpty)
        XCTAssertEqual(phone.store.wearLogs.count, 1)
    }

    func testAppleDataNeverUploadsToAnotherAccount() async throws {
        let server = FakeServer()
        let phone = makeDevice(server)
        phone.account.value.isAnonymous = false
        _ = try phone.service.addWatch(draft("Rolex"))
        try await expectSynced(phone)

        phone.account.value = CloudSyncAccount(userID: UUID(), isAnonymous: true)
        let paused = await phone.sync.sync()
        XCTAssertEqual(paused, .paused)
        XCTAssertEqual(phone.store.watches.count, 1)

        phone.account.value = CloudSyncAccount(userID: UUID(), isAnonymous: false)
        try await expectSynced(phone)
        XCTAssertTrue(phone.store.watches.isEmpty)
        let count = await server.count("watches")
        XCTAssertEqual(count, 1)
    }

    func testPhotosUploadAndDownload() async throws {
        let server = FakeServer()
        let phone = makeDevice(server)
        let tablet = makeDevice(server)
        let path = try phone.service.savePhoto(Data([1, 2, 3]), watchID: UUID())
        var photographed = draft("Rolex")
        photographed.photoPath = path
        _ = try phone.service.addWatch(photographed)
        try await expectSynced(phone)
        try await expectSynced(tablet)
        XCTAssertEqual(tablet.store.watches.first?.photoPaths, [path])
        XCTAssertEqual(tablet.service.photoData(path: path), Data([1, 2, 3]))
    }

    func testALocalEditSchedulesASync() async throws {
        let server = FakeServer()
        let phone = makeDevice(server)
        phone.sync.start()
        try await expectSynced(phone)
        _ = try phone.service.addWatch(draft("Rolex"))
        for _ in 0..<100 where await server.count("watches") == 0 {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        let count = await server.count("watches")
        XCTAssertEqual(count, 1)
        await phone.sync.stop()
    }

    func testStoresFromBeforeSyncStillDecode() throws {
        let encoder = JSONEncoder()
        var json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: encoder.encode(LocalStore.fresh())) as? [String: Any]
        )
        json["sync"] = nil
        let decoded = try JSONDecoder().decode(LocalStore.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(decoded.sync.ownerID)

        var synced = try XCTUnwrap(
            JSONSerialization.jsonObject(with: encoder.encode(LocalStore.fresh())) as? [String: Any]
        )
        var sync = try XCTUnwrap(synced["sync"] as? [String: Any])
        sync.removeValue(forKey: "wearLogs")
        synced["sync"] = sync
        let withoutWears = try JSONDecoder().decode(
            LocalStore.self, from: JSONSerialization.data(withJSONObject: synced)
        )
        XCTAssertTrue(withoutWears.sync.wearLogs.isEmpty)
    }

    /// Needs a local stack:
    /// `TEST_RUNNER_SUPABASE_TEST_URL` and `TEST_RUNNER_SUPABASE_TEST_KEY` before `xcodebuild test`.
    func testLiveSupabaseRoundTrip() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let url = env["SUPABASE_TEST_URL"], let key = env["SUPABASE_TEST_KEY"] else {
            throw XCTSkip("Set SUPABASE_TEST_URL and SUPABASE_TEST_KEY to run against Supabase.")
        }
        let config = try XCTUnwrap(SupabaseConfiguration(urlString: url, anonKey: key))
        let client = SupabaseHTTPClient(configuration: config)
        let session = try await client.signInAnonymously()
        let account = AccountBox(CloudSyncAccount(userID: session.userID, isAnonymous: true))
        let phone = makeDevice(client, account: account)
        let tablet = makeDevice(client, account: account)

        let image = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).jpegData(withCompressionQuality: 0.8) {
            $0.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        let path = try phone.service.savePhoto(image, watchID: UUID())
        let handle = "sam\(UUID().uuidString.prefix(8).lowercased())"
        phone.service.updateProfile(displayName: "Sam", handle: handle, bio: "Divers")
        var photographed = draft("Rolex", cents: 1_085_001)
        photographed.photoPath = path
        let watch = try phone.service.addWatch(photographed)
        _ = try phone.service.logWear(watchID: watch.id, on: Date(), note: "Desk day")
        let wishes = try ["A", "B", "C"].map { try phone.service.addWishlistItem(wish($0)).id }
        try await expectSynced(phone)
        try await expectSynced(tablet)
        XCTAssertEqual(tablet.store.wearLogs.first?.note, "Desk day")
        XCTAssertEqual(tablet.store.profile.handle, "@\(handle)")
        XCTAssertEqual(tablet.store.watches.first?.costCents, 1_085_001)
        XCTAssertEqual(tablet.store.valuations.count, phone.store.valuations.count)
        XCTAssertEqual(tablet.service.photoData(path: path), image)

        try edit(phone, watch.id) { $0.personalNotes = "Geneva" }
        try edit(tablet, watch.id) { $0.costCents = 999_999 }
        try phone.service.reorderWishlist(ids: [wishes[2], wishes[0], wishes[1]])
        try await expectSynced(phone)
        try await expectSynced(tablet)
        try await expectSynced(phone)
        XCTAssertEqual(phone.store.watches.first?.costCents, 999_999)
        XCTAssertEqual(tablet.store.watches.first?.personalNotes, "Geneva")
        XCTAssertEqual(tablet.store.wishlist.map(\.brand), ["C", "A", "B"])

        phone.service.setTesterPlan(.standardAnnual, offer: .listPrice)
        for brand in ["B", "C", "D"] { _ = try phone.service.addWatch(draft(brand)) }
        let capped = await phone.sync.sync()
        XCTAssertEqual(capped, .partial(rejected: 1))

        // The Apple upgrade: a new account cannot see or reuse the guest's row ids.
        let second = SupabaseHTTPClient(configuration: config)
        let next = try await second.signInAnonymously()
        try phone.service.deleteWatch(id: try XCTUnwrap(phone.store.watches.first { $0.brand == "D" }).id)
        let moved = makeDevice(
            second,
            account: AccountBox(CloudSyncAccount(userID: next.userID, isAnonymous: false)),
            directory: flushed(phone)
        )
        // The first account still owns the handle, so the new one keeps its own.
        try await expectSynced(moved)
        XCTAssertEqual(moved.store.watches.count, 3)

        try tablet.service.deleteWatch(id: watch.id)
        try await expectSynced(tablet)
        let left = try await client.fetchAll("watch_valuations").filter {
            $0["watch_id"]?.uuid == watch.id
        }
        XCTAssertTrue(left.isEmpty)
        let wears = try await client.fetchAll("wear_logs").filter {
            $0["watch_id"]?.uuid == watch.id
        }
        XCTAssertTrue(wears.isEmpty)
    }

    // MARK: - Helpers

    private final class AccountBox {
        var value: CloudSyncAccount
        init(_ value: CloudSyncAccount) { self.value = value }
    }

    @MainActor
    private struct Device<Remote: CloudSyncRemote> {
        let service: LocalWatchAppService
        let sync: CloudSync
        let account: AccountBox
        let directory: URL
        let server: Remote
        var store: LocalStore { service.syncStore }
    }

    private func makeDevice(_ server: FakeServer, directory: URL? = nil) -> Device<FakeServer> {
        makeDevice(
            server,
            account: AccountBox(CloudSyncAccount(userID: server.firstUser, isAnonymous: true)),
            directory: directory
        )
    }

    private func makeDevice<Remote: CloudSyncRemote>(
        _ remote: Remote,
        account: AccountBox,
        directory: URL? = nil
    ) -> Device<Remote> {
        let directory = directory ?? FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        directories.append(directory)
        let service = LocalWatchAppService(directory: directory)
        let sync = CloudSync(cache: service, remote: remote, debounce: 0.05) {
            if let fake = remote as? FakeServer { await fake.signIn(account.value.userID) }
            return account.value
        }
        return Device(service: service, sync: sync, account: account, directory: directory, server: remote)
    }

    private func flushed<Remote>(_ device: Device<Remote>) -> URL {
        device.service.flushPendingEvents()
        return device.directory
    }

    private func twoDevicesWithOneWatch() async throws -> (Device<FakeServer>, Device<FakeServer>, UUID) {
        let server = FakeServer()
        let phone = makeDevice(server)
        let tablet = makeDevice(server)
        let watch = try phone.service.addWatch(draft("Rolex"))
        try await expectSynced(phone)
        try await expectSynced(tablet)
        return (phone, tablet, watch.id)
    }

    private func expectSynced<Remote>(
        _ device: Device<Remote>, file: StaticString = #filePath, line: UInt = #line
    ) async throws {
        let outcome = await device.sync.sync()
        XCTAssertEqual(outcome, .synced, file: file, line: line)
    }

    private func edit<Remote>(_ device: Device<Remote>, _ id: UUID, _ change: (inout Watch) -> Void) throws {
        var watch = try XCTUnwrap(device.store.watches.first { $0.id == id })
        change(&watch)
        try device.service.updateWatch(watch)
    }

    private func draft(_ brand: String, cents: Int = 500_000) -> WatchDraft {
        WatchDraft(
            brand: brand,
            model: "Model",
            reference: "REF-\(brand)",
            costCents: cents,
            identificationStatus: .identified,
            identificationConfidence: 0.97,
            artworkStyle: .generic,
            photoPath: nil,
            estimatedMarketValueCents: 600_000,
            historicalSeries: [
                PricePoint(date: Date(timeIntervalSince1970: 1_700_000_000), valueCents: 550_000),
                PricePoint(date: Date(timeIntervalSince1970: 1_710_000_000), valueCents: 600_000)
            ],
            monthBought: Date()
        )
    }

    private func wish(_ brand: String) -> WishlistDraft {
        WishlistDraft(brand: brand, model: "Model", reference: "", estimatedPriceCents: 100_050, artworkStyle: .generic)
    }
}

private actor FakeServer: CloudSyncRemote {
    nonisolated let firstUser = UUID()
    private var user = UUID()
    private var tables: [String: [String: SyncRow]] = [:]
    private var owners: [String: UUID] = [:]
    private var photos: [String: Data] = [:]
    private var clock = 0
    private var isOffline = false
    private var cap: Int? = 3
    private var takenHandles: Set<String> = []
    private var hook: (@Sendable () async -> Void)?

    func setOffline(_ value: Bool) { isOffline = value }
    func setCap(_ value: Int?) { cap = value }
    func takeHandle(_ handle: String) { takenHandles.insert(handle) }
    func beforeNextUpdate(_ hook: @escaping @Sendable () async -> Void) { self.hook = hook }
    func count(_ table: String) -> Int { tables[table]?.count ?? 0 }

    func signIn(_ id: UUID) {
        user = id
        let key = id.uuidString.lowercased()
        guard tables["profiles"]?[key] == nil else { return }
        let stamp = tick()
        tables["profiles", default: [:]][key] = [
            "id": .string(key), "display_name": .string("Collector"),
            "handle": .string("@collector_\(key.prefix(8))"), "favorite_makers": .array([]),
            "preferred_colors": .array([]), "show_collection_value": .bool(true),
            "created_at": stamp, "updated_at": stamp
        ]
        tables["user_settings", default: [:]][key] = [
            "user_id": .string(key), "haptics_enabled": .bool(true), "currency_code": .string("USD"),
            "appearance": .string("system"), "daily_wear_reminder_enabled": .bool(false),
            "custom_note_tags": .array([]), "created_at": stamp, "updated_at": stamp
        ]
    }

    func fetchAll(_ table: String) throws -> [SyncRow] {
        try checkOnline()
        return (tables[table] ?? [:]).filter { owners[$0.key] == user }.map(\.value)
    }

    func fetchOne(_ table: String, key: String, id: UUID) throws -> SyncRow? {
        try checkOnline()
        return tables[table]?[id.uuidString.lowercased()]
    }

    func insert(_ table: String, rows: [SyncRow], ignoringDuplicates: Bool) throws -> [SyncRow] {
        try checkOnline()
        return try rows.compactMap { row in
            let id = row["id"]?.string ?? ""
            if tables[table]?[id] != nil {
                if ignoringDuplicates { return nil }
                throw rejection("23505", status: 409)
            }
            let owned = (tables[table] ?? [:]).keys.filter { owners[$0] == user }.count
            if table == "watches", let cap, owned >= cap { throw rejection("P0001", status: 400) }
            if table == "wear_logs" {
                let watchID = row["watch_id"]?.string
                let day = row["worn_on"]?.string
                let clash = (tables[table] ?? [:]).contains { key, existing in
                    owners[key] == user
                        && existing["watch_id"]?.string == watchID
                        && existing["worn_on"]?.string == day
                }
                if clash { throw rejection("23505", status: 409) }
            }
            var saved = row
            saved["updated_at"] = tick()
            if saved["created_at"] == nil { saved["created_at"] = saved["updated_at"] }
            tables[table, default: [:]][id] = saved
            owners[id] = user
            return saved
        }
    }

    func update(_ table: String, key: String, id: UUID, version: String, changes: SyncRow) async throws -> SyncRow? {
        try checkOnline()
        if let hook {
            self.hook = nil
            await hook()
        }
        let rowID = id.uuidString.lowercased()
        guard var row = tables[table]?[rowID], row["updated_at"]?.string == version else { return nil }
        if let handle = changes["handle"]?.string, takenHandles.contains(handle) {
            throw rejection("23505", status: 409)
        }
        row.merge(changes) { $1 }
        row["updated_at"] = tick()
        tables[table]?[rowID] = row
        return row
    }

    func delete(_ table: String, id: UUID, version: String) throws -> Bool {
        try checkOnline()
        let rowID = id.uuidString.lowercased()
        guard tables[table]?[rowID]?["updated_at"]?.string == version else { return false }
        tables[table]?[rowID] = nil
        tables["watch_valuations"] = tables["watch_valuations"]?.filter { $0.value["watch_id"]?.string != rowID }
        tables["wear_logs"] = tables["wear_logs"]?.filter { $0.value["watch_id"]?.string != rowID }
        return true
    }

    func reorderWishlist(_ ids: [UUID]) throws {
        try checkOnline()
        for (rank, id) in ids.enumerated() {
            tables["wishlist_items"]?[id.uuidString.lowercased()]?["rank"] = JSONValue(rank)
            tables["wishlist_items"]?[id.uuidString.lowercased()]?["updated_at"] = tick()
        }
    }

    func uploadPhoto(_ data: Data, bucket: String, path: String) { photos["\(bucket)/\(path)"] = data }
    func removePhoto(bucket: String, path: String) { photos["\(bucket)/\(path)"] = nil }
    func downloadPhoto(bucket: String, path: String) throws -> Data {
        guard let data = photos["\(bucket)/\(path)"] else { throw rejection("not_found", status: 404) }
        return data
    }

    private func checkOnline() throws {
        if isOffline { throw URLError(.notConnectedToInternet) }
    }

    private func tick() -> JSONValue {
        clock += 1
        return .string(String(format: "2026-12-26T00:00:00.%06d+00:00", clock))
    }

    private func rejection(_ code: String, status: Int) -> SupabaseBackendError {
        SupabaseBackendError(statusCode: status, code: code, message: code, requestID: nil)
    }
}
