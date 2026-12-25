import XCTest

/// Keeps local-first Swift models aligned with `supabase/migrations/0001_initial_schema.sql`.
/// No database is required: the test reads the SQL file and the Swift model sources from disk.
final class SchemaContractTests: XCTestCase {
    /// Swift types that persist to a Postgres table in `0001_initial_schema.sql`.
    private let tableModels: [(swiftType: String, table: String, sourceFile: String)] = [
        ("Profile", "profiles", "Profile.swift"),
        ("Watch", "watches", "Watch.swift"),
        ("WatchValuation", "watch_valuations", "WatchValuation.swift"),
        ("WishlistItem", "wishlist_items", "WishlistItem.swift"),
        ("Entitlement", "entitlements", "Entitlement.swift"),
        ("Invite", "invites", "Social.swift"),
        ("Friendship", "friendships", "Social.swift"),
        ("FeedPost", "feed_posts", "Social.swift"),
        ("ContentReport", "content_reports", "Social.swift"),
        ("UserBlock", "user_blocks", "Social.swift"),
        ("Referral", "invites", "Social.swift"),
        ("BlockedUser", "user_blocks", "Social.swift"),
        ("AnalyticsEvent", "events", "AnalyticsEvent.swift")
    ]

    /// CodingKeys that exist only on the client. Document every addition here.
    /// - `artwork_style`: local sample-identification artwork, not a Postgres column.
    /// - `currency_code` on Watch / WishlistItem: Swift money helper; those tables have no currency column.
    ///   `watch_valuations.currency` is a real column and is mapped by `WatchValuation`.
    /// - `rank` on WishlistItem: persisted locally for ranked wishlist order. `wishlist_items` has no rank column.
    /// - `artwork_style` on WishlistItem: local catalog artwork for wishlist cards.
    /// - `handle` on Profile: local collector handle. `profiles` has no handle column yet.
    /// - FeedPost display fields (`author_display_name`, `author_handle`, `watch_name`, `artwork_style`,
    ///   `photo_path`, `like_count`, `liked_by_me`) are local feed presentation. `feed_posts` has no like table yet.
    /// - `rating_tenths` on FeedPost: local 0.0...10.0 rating in tenths. Postgres `feed_posts.rating` stays a 1...10 smallint.
    /// - `Follow` has no table yet. Follows persist in the local JSON store.
    /// - `invitee_display_name` on Referral: local label for a redeemed friend code.
    /// - `display_name` and `handle` on BlockedUser: local labels for the blocked-users list.
    /// - `MessageThread`, `DirectMessage`, and `MessageWatchContext` are session-only mock
    ///   messaging models. `0001_initial_schema.sql` has no message tables yet.
    private let clientOnlyColumns: [String: Set<String>] = [
        "Watch": ["artwork_style", "currency_code"],
        "WishlistItem": ["currency_code", "rank", "artwork_style"],
        "Profile": ["handle"],
        "FeedPost": [
            "author_display_name",
            "author_handle",
            "watch_name",
            "artwork_style",
            "photo_path",
            "rating_tenths",
            "like_count",
            "liked_by_me"
        ],
        "Referral": ["invitee_display_name"],
        "BlockedUser": ["display_name", "handle"]
    ]

    /// Swift stores money as integer cents. Postgres stores the same amounts as `numeric(12, 2)` dollars.
    /// CodingKeys use the SQL column names. Conversion belongs at the service boundary when a live
    /// Supabase client lands.
    private let moneyColumns: [String: Set<String>] = [
        "profiles": ["preferred_price_min", "preferred_price_max"],
        "watches": ["cost"],
        "watch_valuations": ["estimated_value"],
        "wishlist_items": ["estimated_price"]
    ]

    /// Nested Swift enums whose raw values must match `CHECK (... IN (...))` constraints.
    private let enumContracts: [(swiftType: String, enumName: String, sourceFile: String, table: String, column: String)] = [
        ("Watch", "IdentificationStatus", "Watch.swift", "watches", "identification_status"),
        ("Invite", "Status", "Social.swift", "invites", "status"),
        ("Friendship", "Status", "Social.swift", "friendships", "status"),
        ("ContentReport", "TargetType", "Social.swift", "content_reports", "target_type"),
        ("ContentReport", "Status", "Social.swift", "content_reports", "status"),
        ("Entitlement", "Tier", "Entitlement.swift", "entitlements", "tier"),
        ("Entitlement", "Status", "Entitlement.swift", "entitlements", "status")
    ]

    func testMigrationFileIsReadableFromRepoRoot() throws {
        let sql = try loadMigrationSQL()
        XCTAssertTrue(sql.contains("create table public.profiles"), "0001_initial_schema.sql is missing profiles")
        XCTAssertFalse(sql.isEmpty)
    }

    func testSwiftCodingKeysMatchPostgresColumns() throws {
        let schema = try PostgresSchema.parse(try loadMigrationSQL())
        var failures: [String] = []

        for model in tableModels {
            guard let table = schema.tables[model.table] else {
                failures.append("SQL is missing table public.\(model.table) for \(model.swiftType)")
                continue
            }

            let source = try loadModelSource(model.sourceFile)
            let codingKeys = SwiftModelParser.codingKeys(in: source, typeName: model.swiftType)
            XCTAssertFalse(
                codingKeys.isEmpty,
                "\(model.swiftType) in \(model.sourceFile) has no CodingKeys"
            )

            let mapped = Set(codingKeys.values)
            let allowedExtras = clientOnlyColumns[model.swiftType] ?? []
            let sqlColumns = table.columns

            let missing = sqlColumns.subtracting(mapped).sorted()
            if !missing.isEmpty {
                failures.append(
                    "\(model.swiftType) is missing CodingKeys for public.\(model.table) columns: \(missing.joined(separator: ", "))"
                )
            }

            let unexpected = mapped.subtracting(sqlColumns).subtracting(allowedExtras).sorted()
            if !unexpected.isEmpty {
                failures.append(
                    "\(model.swiftType) CodingKeys are not columns of public.\(model.table) and are not documented client-only fields: \(unexpected.joined(separator: ", "))"
                )
            }

            let staleClientOnly = allowedExtras.subtracting(mapped).sorted()
            if !staleClientOnly.isEmpty {
                failures.append(
                    "\(model.swiftType) documents client-only fields that are no longer CodingKeys: \(staleClientOnly.joined(separator: ", "))"
                )
            }

            if let money = moneyColumns[model.table] {
                let missingMoney = money.subtracting(sqlColumns).sorted()
                if !missingMoney.isEmpty {
                    failures.append(
                        "Documented money columns missing from public.\(model.table): \(missingMoney.joined(separator: ", "))"
                    )
                }
            }
        }

        XCTAssertTrue(failures.isEmpty, failures.joined(separator: "\n"))
    }

    func testSwiftEnumRawValuesMatchCheckConstraints() throws {
        let schema = try PostgresSchema.parse(try loadMigrationSQL())
        var failures: [String] = []

        for contract in enumContracts {
            guard let allowed = schema.enums[contract.table]?[contract.column] else {
                failures.append(
                    "SQL is missing CHECK (... IN (...)) for public.\(contract.table).\(contract.column)"
                )
                continue
            }

            let source = try loadModelSource(contract.sourceFile)
            let rawValues = SwiftModelParser.enumRawValues(
                in: source,
                typeName: contract.swiftType,
                enumName: contract.enumName
            )
            XCTAssertFalse(
                rawValues.isEmpty,
                "\(contract.swiftType).\(contract.enumName) has no String raw values"
            )

            if rawValues != allowed {
                failures.append(
                    """
                    \(contract.swiftType).\(contract.enumName) raw values \(rawValues.sorted()) \
                    do not match public.\(contract.table).\(contract.column) CHECK \(allowed.sorted())
                    """
                )
            }
        }

        XCTAssertTrue(failures.isEmpty, failures.joined(separator: "\n"))
    }

    func testClientOnlyTypesAreNotRequiredToMatchATable() throws {
        let schema = try PostgresSchema.parse(try loadMigrationSQL())
        XCTAssertNil(schema.tables["onboarding_states"])
        XCTAssertNil(schema.tables["entitlement_states"])
        XCTAssertNil(schema.tables["wear_logs"])
        XCTAssertNil(schema.tables["user_profiles"])
        XCTAssertNotNil(schema.tables["profiles"])
        XCTAssertNotNil(schema.tables["watches"])
        XCTAssertNotNil(schema.tables["wishlist_items"])
        XCTAssertNotNil(schema.tables["feed_posts"])
        XCTAssertNotNil(schema.tables["invites"])
        XCTAssertNotNil(schema.tables["content_reports"])
        XCTAssertNotNil(schema.tables["user_blocks"])
    }

    func testPhase3ClientOnlyModelsStayDocumented() throws {
        let profile = try loadModelSource("Profile.swift")
        XCTAssertTrue(profile.contains("struct UserProfile"))
        XCTAssertTrue(profile.contains("var handle: String"))
        let social = try loadModelSource("Social.swift")
        XCTAssertTrue(social.contains("struct Referral"))
        XCTAssertTrue(social.contains("struct BlockedUser"))
        XCTAssertTrue(social.contains("rating_tenths"))
        let sql = try loadMigrationSQL()
        XCTAssertTrue(sql.contains("rating smallint check (rating is null or (rating >= 1 and rating <= 10))"))
        XCTAssertFalse(sql.contains("create table public.user_profiles"))
    }

    func testWearLogEntriesStayClientOnly() throws {
        let source = try loadModelSource("WearLogEntry.swift")
        XCTAssertTrue(source.contains("struct WearLogEntry"))
        XCTAssertTrue(source.contains("watch_id"))
        let sql = try loadMigrationSQL()
        XCTAssertFalse(sql.contains("create table public.wear_logs"))
    }

    // MARK: - Paths

    private func repoRoot() throws -> URL {
        var url = URL(fileURLWithPath: #filePath)
        while url.path != "/" {
            let candidate = url.appendingPathComponent("supabase/migrations/0001_initial_schema.sql")
            if FileManager.default.fileExists(atPath: candidate.path) {
                return url
            }
            url.deleteLastPathComponent()
        }
        throw ContractError.repoRootNotFound(#filePath)
    }

    private func loadMigrationSQL() throws -> String {
        let url = try repoRoot().appendingPathComponent("supabase/migrations/0001_initial_schema.sql")
        return try String(contentsOf: url, encoding: .utf8)
    }

    private func loadModelSource(_ fileName: String) throws -> String {
        let url = try repoRoot()
            .appendingPathComponent("apps/ios/WatchApp/Models")
            .appendingPathComponent(fileName)
        return try String(contentsOf: url, encoding: .utf8)
    }
}

private enum ContractError: Error {
    case repoRootNotFound(String)
    case parseFailed(String)
}

// MARK: - SQL parser

private struct PostgresSchema {
    struct Table {
        var columns: Set<String>
    }

    var tables: [String: Table]
    /// table -> column -> allowed CHECK IN values
    var enums: [String: [String: Set<String>]]

    static func parse(_ sql: String) throws -> PostgresSchema {
        var tables: [String: Table] = [:]
        var enums: [String: [String: Set<String>]] = [:]

        let createTable = try NSRegularExpression(
            pattern: #"create table public\.([a-z_]+)\s*\("#,
            options: [.caseInsensitive]
        )
        let nsSQL = sql as NSString
        let matches = createTable.matches(in: sql, range: NSRange(location: 0, length: nsSQL.length))

        for match in matches {
            let tableName = nsSQL.substring(with: match.range(at: 1))
            let bodyStart = match.range.location + match.range.length
            guard let body = tableBody(in: nsSQL, startingAt: bodyStart) else {
                throw ContractError.parseFailed("Unclosed CREATE TABLE public.\(tableName)")
            }

            tables[tableName] = Table(columns: columns(in: body))
            enums[tableName] = checkInConstraints(in: body)
        }

        return PostgresSchema(tables: tables, enums: enums)
    }

    private static func tableBody(in sql: NSString, startingAt start: Int) -> String? {
        var depth = 1
        var index = start
        while index < sql.length {
            let char = sql.character(at: index)
            if char == 40 { depth += 1 } // (
            if char == 41 { // )
                depth -= 1
                if depth == 0 {
                    return sql.substring(with: NSRange(location: start, length: index - start))
                }
            }
            index += 1
        }
        return nil
    }

    private static func columns(in body: String) -> Set<String> {
        var columns: Set<String> = []
        for clause in topLevelClauses(in: body) {
            let line = stripSQLComments(clause).trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            let lowered = line.lowercased()
            if lowered.hasPrefix("constraint ")
                || lowered.hasPrefix("primary key")
                || lowered.hasPrefix("unique ")
                || lowered.hasPrefix("check ")
                || lowered.hasPrefix("foreign key") {
                continue
            }
            guard let name = line.split(whereSeparator: { $0.isWhitespace }).first else { continue }
            let column = String(name).trimmingCharacters(in: CharacterSet(charactersIn: ","))
            if column.range(of: #"^[a-z_]+$"#, options: .regularExpression) != nil {
                columns.insert(column)
            }
        }
        return columns
    }

    /// Split a CREATE TABLE body on commas that are not inside nested parentheses.
    private static func topLevelClauses(in body: String) -> [String] {
        var clauses: [String] = []
        var current = ""
        var depth = 0
        for character in body {
            if character == "(" {
                depth += 1
                current.append(character)
            } else if character == ")" {
                depth = max(0, depth - 1)
                current.append(character)
            } else if character == "," && depth == 0 {
                clauses.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        if !current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            clauses.append(current)
        }
        return clauses
    }

    private static func stripSQLComments(_ sql: String) -> String {
        sql.split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> String in
                if let range = line.range(of: "--") {
                    return String(line[..<range.lowerBound])
                }
                return String(line)
            }
            .joined(separator: "\n")
    }

    private static func checkInConstraints(in body: String) -> [String: Set<String>] {
        var result: [String: Set<String>] = [:]
        let pattern = #"check\s*\(\s*([a-z_]+)\s+in\s*\(([^)]+)\)\s*\)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return result
        }
        let nsBody = body as NSString
        let matches = regex.matches(in: body, range: NSRange(location: 0, length: nsBody.length))
        for match in matches {
            let column = nsBody.substring(with: match.range(at: 1)).lowercased()
            let list = nsBody.substring(with: match.range(at: 2))
            let values = list.split(separator: ",").compactMap { item -> String? in
                let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.hasPrefix("'"), trimmed.hasSuffix("'"), trimmed.count >= 2 else { return nil }
                return String(trimmed.dropFirst().dropLast())
            }
            result[column] = Set(values)
        }
        return result
    }
}

// MARK: - Swift source parser

private enum SwiftModelParser {
    static func codingKeys(in source: String, typeName: String) -> [String: String] {
        guard let typeBody = typeBody(in: source, kind: "struct", name: typeName) else { return [:] }
        guard let keysBody = nestedEnumBody(in: typeBody, name: "CodingKeys") else { return [:] }

        var keys: [String: String] = [:]
        let pattern = #"case\s+([A-Za-z_][A-Za-z0-9_]*)(?:\s*=\s*"([^"]+)")?"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [:] }
        let nsBody = keysBody as NSString
        for match in regex.matches(in: keysBody, range: NSRange(location: 0, length: nsBody.length)) {
            let swiftName = nsBody.substring(with: match.range(at: 1))
            let column: String
            if match.range(at: 2).location != NSNotFound {
                column = nsBody.substring(with: match.range(at: 2))
            } else {
                column = snakeCase(swiftName)
            }
            keys[swiftName] = column
        }
        return keys
    }

    static func enumRawValues(in source: String, typeName: String, enumName: String) -> Set<String> {
        guard let typeBody = typeBody(in: source, kind: "struct", name: typeName) else { return [] }
        guard let enumBody = nestedEnumBody(in: typeBody, name: enumName) else { return [] }

        var values: Set<String> = []
        let pattern = #"case\s+([A-Za-z_][A-Za-z0-9_]*)(?:\s*=\s*"([^"]+)")?"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let nsBody = enumBody as NSString
        for match in regex.matches(in: enumBody, range: NSRange(location: 0, length: nsBody.length)) {
            if match.range(at: 2).location != NSNotFound {
                values.insert(nsBody.substring(with: match.range(at: 2)))
            } else {
                values.insert(nsBody.substring(with: match.range(at: 1)))
            }
        }
        return values
    }

    private static func typeBody(in source: String, kind: String, name: String) -> String? {
        let pattern = #"\#(kind)\s+\#(name)\b[^{]*\{"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let nsSource = source as NSString
        guard let match = regex.firstMatch(in: source, range: NSRange(location: 0, length: nsSource.length)) else {
            return nil
        }
        let start = match.range.location + match.range.length
        return bracedBody(in: nsSource, startingAt: start)
    }

    private static func nestedEnumBody(in typeBody: String, name: String) -> String? {
        let pattern = #"enum\s+\#(name)\b[^{]*\{"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let nsBody = typeBody as NSString
        guard let match = regex.firstMatch(in: typeBody, range: NSRange(location: 0, length: nsBody.length)) else {
            return nil
        }
        let start = match.range.location + match.range.length
        return bracedBody(in: nsBody, startingAt: start)
    }

    private static func bracedBody(in source: NSString, startingAt start: Int) -> String? {
        var depth = 1
        var index = start
        while index < source.length {
            let char = source.character(at: index)
            if char == 123 { depth += 1 } // {
            if char == 125 { // }
                depth -= 1
                if depth == 0 {
                    return source.substring(with: NSRange(location: start, length: index - start))
                }
            }
            index += 1
        }
        return nil
    }

    /// Fallback when a CodingKey case has no explicit string: convert camelCase to snake_case.
    private static func snakeCase(_ name: String) -> String {
        var output = ""
        for (index, character) in name.enumerated() {
            if character.isUppercase {
                if index > 0 { output.append("_") }
                output.append(character.lowercased())
            } else {
                output.append(character)
            }
        }
        return output
    }
}
