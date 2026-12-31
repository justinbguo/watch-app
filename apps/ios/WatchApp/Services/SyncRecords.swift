import Foundation

enum JSONValue: Codable, Hashable, Sendable {
    case null
    case bool(Bool)
    case number(Decimal)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Decimal.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }

    init(_ value: String?) { self = value.map(JSONValue.string) ?? .null }
    init(_ value: Bool?) { self = value.map(JSONValue.bool) ?? .null }
    init(_ value: Int?) { self = value.map { .number(Decimal($0)) } ?? .null }

    var string: String? { if case .string(let value) = self { return value } else { return nil } }
    var bool: Bool? { if case .bool(let value) = self { return value } else { return nil } }
    var int: Int? { if case .number(let value) = self { return (value as NSDecimalNumber).intValue } else { return nil } }
    var strings: [String] { if case .array(let values) = self { return values.compactMap(\.string) } else { return [] } }
    var uuid: UUID? { string.flatMap(UUID.init(uuidString:)) }
}

typealias SyncRow = [String: JSONValue]

/// A row as the server last confirmed it. A local row that differs from it is waiting to upload.
struct SyncShadow: Codable, Hashable {
    /// Raw `updated_at`. Postgres keeps microseconds that `Date` parsing drops, so it stays a string.
    var version: String
    var values: SyncRow
}

/// Lives in `LocalStore`, so a wiped or corrupt store loses its shadows too.
/// Shadows without their rows would read as deletions of the whole collection.
struct SyncState: Codable, Hashable {
    /// A sync that started before a reset compares this and stops.
    var generation = UUID()
    var ownerID: UUID?
    var ownerIsAnonymous = true
    var watches: [UUID: SyncShadow] = [:]
    var valuations: Set<UUID> = []
    var wearLogs: [UUID: SyncShadow] = [:]
    var wishlist: [UUID: SyncShadow] = [:]
    var profile: SyncShadow?
    var settings: SyncShadow?

    enum CodingKeys: String, CodingKey {
        case generation, ownerID, ownerIsAnonymous, watches, valuations, wearLogs, wishlist, profile, settings
    }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        generation = try container.decodeIfPresent(UUID.self, forKey: .generation) ?? UUID()
        ownerID = try container.decodeIfPresent(UUID.self, forKey: .ownerID)
        ownerIsAnonymous = try container.decodeIfPresent(Bool.self, forKey: .ownerIsAnonymous) ?? true
        watches = try container.decodeIfPresent([UUID: SyncShadow].self, forKey: .watches) ?? [:]
        valuations = try container.decodeIfPresent(Set<UUID>.self, forKey: .valuations) ?? []
        wearLogs = try container.decodeIfPresent([UUID: SyncShadow].self, forKey: .wearLogs) ?? [:]
        wishlist = try container.decodeIfPresent([UUID: SyncShadow].self, forKey: .wishlist) ?? [:]
        profile = try container.decodeIfPresent(SyncShadow.self, forKey: .profile)
        settings = try container.decodeIfPresent(SyncShadow.self, forKey: .settings)
    }

    /// The server keeps its watches, and the next pull brings them back.
    mutating func forgetCollection() {
        watches = [:]
        valuations = []
        wearLogs = [:]
    }

    mutating func forgetAll() {
        forgetCollection()
        wishlist = [:]
        profile = nil
        settings = nil
    }
}

enum SyncDate {
    static func timestamp(_ date: Date) -> JSONValue {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return .string(formatter.string(from: date))
    }

    static func date(_ value: JSONValue?) -> Date? {
        value?.string.flatMap(SupabaseHTTPClient.parseISO8601)
    }

    static func day(_ date: Date) -> String {
        formatter("yyyy-MM-dd").string(from: date)
    }

    /// Noon keeps the calendar day when the collector changes time zone.
    static func noon(ofDay day: String) -> Date? {
        formatter("yyyy-MM-dd HH").date(from: "\(day) 12")
    }

    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        return formatter
    }
}

/// How a column travels. Local values are canonical, so equal data always compares equal.
enum SyncColumnKind {
    case plain
    /// Postgres `numeric` with this many decimals, held as an integer: cents for money.
    case scaled(Int)
    /// An unknown raw value from a newer app version reads as the fallback.
    case choice(isKnown: (String) -> Bool, fallback: String)
    /// Local file names. The server stores `<user id>/<file name>`.
    case photo
    case photos

    func fromWire(_ value: JSONValue) -> JSONValue {
        switch self {
        case .plain:
            return value
        case .scaled(let digits):
            let raw: Decimal
            switch value {
            case .number(let number): raw = number
            case .string(let text): raw = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) ?? 0
            default: return .null
            }
            var shifted = raw * pow(Decimal(10), digits)
            var rounded = Decimal()
            NSDecimalRound(&rounded, &shifted, 0, .plain)
            return .number(rounded)
        case .choice(let isKnown, let fallback):
            return .string(value.string.flatMap { isKnown($0) ? $0 : nil } ?? fallback)
        case .photo:
            return JSONValue(value.string.map(Self.fileName))
        case .photos:
            return .array(value.strings.map { .string(Self.fileName($0)) })
        }
    }

    func toWire(_ value: JSONValue, owner: UUID) -> JSONValue {
        switch self {
        case .plain, .choice:
            return value
        case .scaled(let digits):
            guard case .number(let number) = value else { return .null }
            // A string reaches Postgres `numeric` without passing through a binary double.
            return .string("\(number / pow(Decimal(10), digits))")
        case .photo:
            return JSONValue(value.string.map { Self.path($0, owner: owner) })
        case .photos:
            return .array(value.strings.map { .string(Self.path($0, owner: owner)) })
        }
    }

    /// Storage policies compare the folder with `auth.uid()::text`, which is lowercase.
    static func path(_ fileName: String, owner: UUID) -> String {
        "\(owner.uuidString.lowercased())/\(fileName)"
    }

    private static func fileName(_ path: String) -> String {
        (path as NSString).lastPathComponent
    }
}

struct SyncColumn<Model> {
    let name: String
    let kind: SyncColumnKind
    let get: (Model) -> JSONValue
    let set: (JSONValue, inout Model) -> Void

    static func text(_ name: String, _ path: WritableKeyPath<Model, String?>, kind: SyncColumnKind = .plain) -> Self {
        Self(name: name, kind: kind, get: { JSONValue($0[keyPath: path]) }, set: { $1[keyPath: path] = $0.string })
    }

    static func text(_ name: String, _ path: WritableKeyPath<Model, String>) -> Self {
        Self(name: name, kind: .plain, get: { .string($0[keyPath: path]) }, set: { value, model in
            if let text = value.string { model[keyPath: path] = text }
        })
    }

    static func uuid(_ name: String, _ path: WritableKeyPath<Model, UUID>) -> Self {
        Self(
            name: name,
            kind: .plain,
            get: { .string($0[keyPath: path].uuidString.lowercased()) },
            set: { value, model in
                if let id = value.uuid { model[keyPath: path] = id }
            }
        )
    }

    static func flag(_ name: String, _ path: WritableKeyPath<Model, Bool?>) -> Self {
        Self(name: name, kind: .plain, get: { JSONValue($0[keyPath: path]) }, set: { $1[keyPath: path] = $0.bool })
    }

    static func flag(_ name: String, _ path: WritableKeyPath<Model, Bool>) -> Self {
        Self(name: name, kind: .plain, get: { .bool($0[keyPath: path]) }, set: { value, model in
            if let flag = value.bool { model[keyPath: path] = flag }
        })
    }

    static func integer(_ name: String, _ path: WritableKeyPath<Model, Int?>, kind: SyncColumnKind = .plain) -> Self {
        Self(name: name, kind: kind, get: { JSONValue($0[keyPath: path]) }, set: { $1[keyPath: path] = $0.int })
    }

    static func decimal(_ name: String, _ path: WritableKeyPath<Model, Double?>, digits: Int) -> Self {
        let scale = pow(10.0, Double(digits))
        return Self(
            name: name,
            kind: .scaled(digits),
            get: { JSONValue($0[keyPath: path].map { Int(($0 * scale).rounded()) }) },
            set: { $1[keyPath: path] = $0.int.map { Double($0) / scale } }
        )
    }

    static func list(_ name: String, _ path: WritableKeyPath<Model, [String]>, kind: SyncColumnKind = .plain) -> Self {
        Self(
            name: name,
            kind: kind,
            get: { .array($0[keyPath: path].map(JSONValue.string)) },
            set: { $1[keyPath: path] = $0.strings }
        )
    }

    static func choice<Value: RawRepresentable>(
        _ name: String,
        _ path: WritableKeyPath<Model, Value>,
        fallback: Value
    ) -> Self where Value.RawValue == String {
        Self(
            name: name,
            kind: .choice(isKnown: { Value(rawValue: $0) != nil }, fallback: fallback.rawValue),
            get: { .string($0[keyPath: path].rawValue) },
            set: { value, model in
                if let match = value.string.flatMap(Value.init(rawValue:)) { model[keyPath: path] = match }
            }
        )
    }
}

struct SyncTable<Model> {
    let name: String
    var key = "id"
    var photoBucket: String?
    /// Pushed by its own call, so a difference here is not a row edit.
    var orderColumn: String?
    let columns: [SyncColumn<Model>]

    func encode(_ model: Model) -> SyncRow {
        Dictionary(uniqueKeysWithValues: columns.map { ($0.name, $0.get(model)) })
    }

    func apply(_ row: SyncRow, to model: inout Model) {
        let current = encode(model)
        for column in columns {
            if let value = row[column.name], value != current[column.name] { column.set(value, &model) }
        }
    }

    func shadow(fromWire row: SyncRow) -> SyncShadow {
        SyncShadow(
            version: row["updated_at"]?.string ?? "",
            values: Dictionary(uniqueKeysWithValues: columns.map { ($0.name, $0.kind.fromWire(row[$0.name] ?? .null)) })
        )
    }

    func toWire(_ values: SyncRow, owner: UUID) -> SyncRow {
        var wire: SyncRow = [:]
        for column in columns {
            if let value = values[column.name] { wire[column.name] = column.kind.toWire(value, owner: owner) }
        }
        return wire
    }

    /// Columns the collector changed since the server last confirmed the row.
    func changes(from base: SyncRow, to local: SyncRow) -> SyncRow {
        local.filter { $0.key != orderColumn && base[$0.key] != $0.value }
    }

    func photoNames(in values: SyncRow) -> Set<String> {
        var names: Set<String> = []
        for column in columns {
            switch column.kind {
            case .photo: names.formUnion([values[column.name]?.string].compactMap { $0 })
            case .photos: names.formUnion(values[column.name]?.strings ?? [])
            default: break
            }
        }
        return names
    }

    func removingPhotos(_ rejected: Set<String>, from values: SyncRow) -> SyncRow {
        guard !rejected.isEmpty else { return values }
        var result = values
        for column in columns {
            guard let value = values[column.name] else { continue }
            switch column.kind {
            case .photo where value.string.map(rejected.contains) == true:
                result[column.name] = nil
            case .photos:
                result[column.name] = .array(value.strings.filter { !rejected.contains($0) }.map(JSONValue.string))
            default:
                break
            }
        }
        return result
    }
}

/// The `user_settings` columns that sync. Onboarding progress stays on the device.
struct SyncedSettings: Hashable {
    var preferences: CollectorPreferences
    var dailyWearReminderEnabled: Bool
}

enum SyncTables {
    static let watches = SyncTable<Watch>(name: "watches", photoBucket: "watch-photos", columns: [
        .text("brand", \.brand),
        .text("model", \.model),
        .text("reference", \.reference),
        .integer("cost", \.costCents, kind: .scaled(2)),
        .text("currency_code", \.currencyCode),
        SyncColumn(
            name: "month_bought",
            kind: .plain,
            get: { JSONValue($0.monthBought.map(SyncDate.day)) },
            set: { $1.monthBought = $0.string.flatMap(SyncDate.noon(ofDay:)) }
        ),
        .flag("has_box", \.hasBox),
        .flag("has_papers", \.hasPapers),
        .text("condition", \.condition),
        .text("personal_notes", \.personalNotes),
        .list("photo_paths", \.photoPaths, kind: .photos),
        .choice("artwork_style", \.artworkStyle, fallback: .generic),
        .choice("identification_status", \.identificationStatus, fallback: .manual),
        .decimal("identification_confidence", \.identificationConfidence, digits: 3)
    ])

    /// `feed_post_id` stays off this list: FeedSync writes it after the post exists.
    static let wearLogs = SyncTable<WearLogEntry>(name: "wear_logs", photoBucket: "watch-photos", columns: [
        .uuid("watch_id", \.watchID),
        SyncColumn(
            name: "worn_on",
            kind: .plain,
            get: { JSONValue(SyncDate.day($0.wornOn)) },
            set: { value, entry in
                if let day = value.string, let date = SyncDate.noon(ofDay: day) { entry.wornOn = date }
            }
        ),
        .text("note", \.note),
        .text("photo_path", \.photoPath, kind: .photo)
    ])

    static let wishlist = SyncTable<WishlistItem>(name: "wishlist_items", orderColumn: "rank", columns: [
        .text("brand", \.brand),
        .text("model", \.model),
        .text("reference", \.reference),
        .text("photo_url", \.photoURL),
        .integer("estimated_price", \.estimatedPriceCents, kind: .scaled(2)),
        .text("currency_code", \.currencyCode),
        .integer("rating", \.rating),
        .text("notes", \.notes),
        SyncColumn(name: "rank", kind: .plain, get: { JSONValue($0.rank) }, set: { $1.rank = $0.int ?? 0 }),
        .choice("artwork_style", \.artworkStyle, fallback: .generic)
    ])

    /// `invite_code` and `feed_unlocked_at` are missing on purpose: the server rejects client writes to them.
    static let profile = SyncTable<Profile>(name: "profiles", photoBucket: "avatars", columns: [
        .text("display_name", \.displayName),
        .text("avatar_url", \.avatarURL, kind: .photo),
        .text("bio", \.bio),
        .text("handle", \.handle),
        .text("onboarding_watch_count", \.onboardingWatchCount),
        .list("favorite_makers", \.favoriteMakers),
        .integer("preferred_price_min", \.preferredPriceMinCents, kind: .scaled(2)),
        .integer("preferred_price_max", \.preferredPriceMaxCents, kind: .scaled(2)),
        .decimal("preferred_case_width_mm", \.preferredCaseWidthMm, digits: 1),
        .list("preferred_colors", \.preferredColors),
        .flag("show_collection_value", \.showCollectionValue)
    ])

    static let settings = SyncTable<SyncedSettings>(name: "user_settings", key: "user_id", columns: [
        .flag("haptics_enabled", \.preferences.hapticsEnabled),
        .text("currency_code", \.preferences.currencyCode),
        .choice("appearance", \.preferences.appearance, fallback: .system),
        .flag("daily_wear_reminder_enabled", \.dailyWearReminderEnabled),
        .list("custom_note_tags", \.preferences.customNoteTags)
    ])
}

extension LocalStore {
    var syncedSettings: SyncedSettings {
        get { SyncedSettings(preferences: preferences, dailyWearReminderEnabled: dailyWearReminderEnabled) }
        set {
            preferences = newValue.preferences
            dailyWearReminderEnabled = newValue.dailyWearReminderEnabled
        }
    }

    var holdsDemoCollection: Bool {
        SampleWatchCatalog.isDemoCollection(usedDemoCollection: onboarding.usedDemoCollection, watches: watches)
    }
}
