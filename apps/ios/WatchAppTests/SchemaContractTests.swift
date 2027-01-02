import XCTest
@testable import WatchApp

/// Keeps Swift models aligned with all ordered SQL migrations in `supabase/migrations/*.sql`.
/// No database is required: the test reads the migration files and Swift model sources from disk.
final class SchemaContractTests: XCTestCase {
    /// Swift types that persist to a Postgres table across `supabase/migrations/*.sql`.
    private let tableModels: [(swiftType: String, table: String, sourceFile: String)] = [
        ("Profile", "profiles", "Profile.swift"),
        ("Watch", "watches", "Watch.swift"),
        ("WatchValuation", "watch_valuations", "WatchValuation.swift"),
        ("WishlistItem", "wishlist_items", "WishlistItem.swift"),
        ("WearLogEntry", "wear_logs", "WearLogEntry.swift"),
        ("Entitlement", "entitlements", "Entitlement.swift"),
        ("Invite", "invites", "Social.swift"),
        ("Friendship", "friendships", "Social.swift"),
        ("FeedPost", "feed_posts", "Social.swift"),
        ("Follow", "follows", "SocialActivity.swift"),
        ("ContentReport", "content_reports", "Social.swift"),
        ("UserBlock", "user_blocks", "Social.swift"),
        ("Referral", "invites", "Social.swift"),
        ("BlockedUser", "user_blocks", "Social.swift"),
        ("AnalyticsEvent", "events", "AnalyticsEvent.swift"),
        ("WatchReference", "watch_references", "MarketPricing.swift"),
        ("WatchPriceDaily", "watch_price_daily", "MarketPricing.swift")
    ]

    /// CodingKeys that exist only on the client (projected by RPCs or local display labels).
    private let clientOnlyColumns: [String: Set<String>] = [
        "FeedPost": [
            "author_display_name",
            "author_handle",
            "liked_by_me"
        ],
        "Referral": ["invitee_display_name"],
        "BlockedUser": ["display_name", "handle"],
        // Where a scanned watch's picture and price come from. The server has no columns for them.
        "Watch": ["picture", "price"]
    ]

    /// Postgres columns managed server-side (RPCs, webhooks, catalog links, ownership FKs)
    /// that the client model intentionally omits from its local Codable CodingKeys.
    private let serverOnlyColumns: [String: Set<String>] = [
        "Profile": ["country_code"],
        "Watch": ["catalog_id"],
        "WishlistItem": ["catalog_id"],
        "WearLogEntry": ["user_id", "updated_at"],
        "Entitlement": ["plan", "offer", "trial_ends_at", "original_transaction_id", "environment", "last_event_at"],
        "FeedPost": ["comment_count"],
        "WatchReference": ["price_group_id", "distinguishing_traits"]
    ]

    /// Swift stores money as integer cents. Postgres stores the same amounts as `numeric(12, 2)` dollars.
    /// Conversion belongs at the service boundary (`MoneyConverter`).
    private let moneyColumns: [String: Set<String>] = [
        "profiles": ["preferred_price_min", "preferred_price_max"],
        "watches": ["cost"],
        "watch_valuations": ["estimated_value"],
        "wishlist_items": ["estimated_price"],
        "watch_catalog": ["estimated_market_value"],
        "catalog_price_history": ["estimated_value"],
        "watch_references": ["retail_msrp_usd"],
        "watch_price_comps": ["price_usd"],
        "watch_price_daily": ["median_usd", "smoothed_usd", "p25_usd", "p75_usd"]
    ]

    /// Nested Swift enums whose raw values must match `CHECK (... IN (...))` constraints.
    private let enumContracts: [(swiftType: String, enumName: String, sourceFile: String, table: String, column: String)] = [
        ("Watch", "IdentificationStatus", "Watch.swift", "watches", "identification_status"),
        ("Invite", "Status", "Social.swift", "invites", "status"),
        ("Friendship", "Status", "Social.swift", "friendships", "status"),
        ("ContentReport", "TargetType", "Social.swift", "content_reports", "target_type"),
        ("ContentReport", "Status", "Social.swift", "content_reports", "status"),
        ("Entitlement", "Tier", "Entitlement.swift", "entitlements", "tier"),
        ("Entitlement", "Status", "Entitlement.swift", "entitlements", "status"),
        ("FeedNotification", "Kind", "SocialActivity.swift", "notifications", "kind"),
        ("WatchReference", "LiquidityTier", "MarketPricing.swift", "watch_references", "liquidity_tier"),
        ("WatchPriceComp", "CompType", "MarketPricing.swift", "watch_price_comps", "comp_type"),
        ("WatchPriceComp", "Source", "MarketPricing.swift", "watch_price_comps", "source")
    ]

    func testMigrationsAreReadableFromRepoRoot() throws {
        let files = try loadMigrationSQLFiles()
        XCTAssertGreaterThanOrEqual(files.count, 5, "Expected at least 0001 through 0005 migrations")
        let combined = files.map(\.sql).joined(separator: "\n")
        XCTAssertTrue(combined.contains("create table public.profiles"))
        XCTAssertTrue(combined.contains("create table public.watch_catalog"))
        XCTAssertTrue(combined.contains("create table public.watch_references"))
        XCTAssertTrue(combined.contains("create table public.watch_price_daily"))
    }

    func testSwiftCodingKeysMatchPostgresColumns() throws {
        let schema = try PostgresSchema.parse(migrations: try loadMigrationSQLFiles().map(\.sql))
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
            let allowedClientExtras = clientOnlyColumns[model.swiftType] ?? []
            let allowedServerOnly = serverOnlyColumns[model.swiftType] ?? []
            let sqlColumns = table.columns

            let missing = sqlColumns.subtracting(mapped).subtracting(allowedServerOnly).sorted()
            if !missing.isEmpty {
                failures.append(
                    "\(model.swiftType) is missing CodingKeys for public.\(model.table) columns: \(missing.joined(separator: ", "))"
                )
            }

            let unexpected = mapped.subtracting(sqlColumns).subtracting(allowedClientExtras).sorted()
            if !unexpected.isEmpty {
                failures.append(
                    "\(model.swiftType) CodingKeys are not columns of public.\(model.table) and are not documented client-only fields: \(unexpected.joined(separator: ", "))"
                )
            }

            let staleClientOnly = allowedClientExtras.subtracting(mapped).sorted()
            if !staleClientOnly.isEmpty {
                failures.append(
                    "\(model.swiftType) documents client-only fields that are no longer CodingKeys: \(staleClientOnly.joined(separator: ", "))"
                )
            }

            let promotedClientOnly = allowedClientExtras.intersection(sqlColumns).sorted()
            if !promotedClientOnly.isEmpty {
                failures.append(
                    "\(model.swiftType) documents client-only fields that are now real columns of public.\(model.table): \(promotedClientOnly.joined(separator: ", "))"
                )
            }

            let staleServerOnly = allowedServerOnly.subtracting(sqlColumns).sorted()
            if !staleServerOnly.isEmpty {
                failures.append(
                    "\(model.swiftType) documents server-only columns not found on public.\(model.table): \(staleServerOnly.joined(separator: ", "))"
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

    func testSyncedColumnsExistInPostgres() throws {
        let schema = try PostgresSchema.parse(migrations: try loadMigrationSQLFiles().map(\.sql))
        let synced: [(table: String, columns: [String])] = [
            (SyncTables.watches.name, SyncTables.watches.columns.map(\.name)),
            (SyncTables.wearLogs.name, SyncTables.wearLogs.columns.map(\.name)),
            (SyncTables.wishlist.name, SyncTables.wishlist.columns.map(\.name)),
            (SyncTables.profile.name, SyncTables.profile.columns.map(\.name)),
            (SyncTables.settings.name, SyncTables.settings.columns.map(\.name))
        ]
        for entry in synced {
            let table = try XCTUnwrap(schema.tables[entry.table])
            XCTAssertEqual(Set(entry.columns).subtracting(table.columns), [], entry.table)
        }
    }

    func testSwiftEnumRawValuesMatchCheckConstraints() throws {
        let schema = try PostgresSchema.parse(migrations: try loadMigrationSQLFiles().map(\.sql))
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

    func testBackendTablesAndClientSnapshotTypesAreAligned() throws {
        let schema = try PostgresSchema.parse(migrations: try loadMigrationSQLFiles().map(\.sql))
        // Computed client snapshots remain non-tables.
        XCTAssertNil(schema.tables["onboarding_states"])
        XCTAssertNil(schema.tables["entitlement_states"])
        XCTAssertNil(schema.tables["user_profiles"])
        let migrations = try loadMigrationSQLFiles().map(\.sql).joined(separator: "\n")
        XCTAssertTrue(migrations.contains("create or replace function public.get_invite_gate()"))
        XCTAssertTrue(migrations.contains("create or replace function public.get_feed_comments(p_post_ids uuid[])"))

        // Full backend domain tables exist in migrations.
        let requiredTables = [
            "profiles",
            "user_settings",
            "watch_catalog",
            "catalog_price_history",
            "watch_references",
            "watch_price_comps",
            "watch_price_daily",
            "watches",
            "watch_valuations",
            "wishlist_items",
            "wear_logs",
            "entitlements",
            "invites",
            "friendships",
            "feed_posts",
            "feed_post_likes",
            "feed_comments",
            "feed_comment_likes",
            "follows",
            "notifications",
            "message_threads",
            "direct_messages",
            "message_reactions",
            "content_reports",
            "user_blocks",
            "events",
            "ai_calls",
            "webhook_events",
            "watch_scan_feedback",
            "watch_fact_cache" // Server-only shared facts; scans project fun_fact to Swift.
        ]
        for table in requiredTables {
            XCTAssertNotNil(schema.tables[table], "Missing required Postgres table public.\(table)")
        }
    }

    func testLocalSnapshotModelsStayDocumented() throws {
        let profile = try loadModelSource("Profile.swift")
        XCTAssertTrue(profile.contains("struct UserProfile"))
        XCTAssertTrue(profile.contains("var handle: String"))
        let social = try loadModelSource("Social.swift")
        XCTAssertTrue(social.contains("struct Referral"))
        XCTAssertTrue(social.contains("struct BlockedUser"))
        XCTAssertTrue(social.contains("rating_tenths"))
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

    private func loadMigrationSQLFiles() throws -> [(name: String, sql: String)] {
        let dir = try repoRoot().appendingPathComponent("supabase/migrations")
        let urls = try FileManager.default
            .contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "sql" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        return try urls.map { ($0.lastPathComponent, try String(contentsOf: $0, encoding: .utf8)) }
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

    static func parse(migrations: [String]) throws -> PostgresSchema {
        var tables: [String: Table] = [:]
        var enums: [String: [String: Set<String>]] = [:]

        let createTable = try NSRegularExpression(
            pattern: #"create\s+table\s+(?:if\s+not\s+exists\s+)?public\.([a-z_]+)\s*\("#,
            options: [.caseInsensitive]
        )
        let alterTable = try NSRegularExpression(
            pattern: #"alter\s+table\s+(?:if\s+exists\s+)?public\.([a-z_]+)\s+([^;]+);"#,
            options: [.caseInsensitive, .dotMatchesLineSeparators]
        )
        let addColumn = try NSRegularExpression(
            pattern: #"add\s+column\s+(?:if\s+not\s+exists\s+)?([a-z_][a-z0-9_]*)\b"#,
            options: [.caseInsensitive]
        )

        for rawSQL in migrations {
            let sql = stripSQLComments(rawSQL)
            let nsSQL = sql as NSString
            let fullRange = NSRange(location: 0, length: nsSQL.length)

            for match in createTable.matches(in: sql, range: fullRange) {
                let tableName = nsSQL.substring(with: match.range(at: 1)).lowercased()
                let bodyStart = match.range.location + match.range.length
                guard let body = tableBody(in: nsSQL, startingAt: bodyStart) else {
                    throw ContractError.parseFailed("Unclosed CREATE TABLE public.\(tableName)")
                }

                var cols = tables[tableName]?.columns ?? []
                cols.formUnion(columns(in: body))
                tables[tableName] = Table(columns: cols)

                var tableEnums = enums[tableName] ?? [:]
                for (col, vals) in checkInConstraints(in: body) {
                    tableEnums[col] = vals
                }
                enums[tableName] = tableEnums
            }

            for match in alterTable.matches(in: sql, range: fullRange) {
                let tableName = nsSQL.substring(with: match.range(at: 1)).lowercased()
                let alterBody = nsSQL.substring(with: match.range(at: 2))
                let nsAlter = alterBody as NSString
                let alterRange = NSRange(location: 0, length: nsAlter.length)

                var cols = tables[tableName]?.columns ?? []
                for colMatch in addColumn.matches(in: alterBody, range: alterRange) {
                    let colName = nsAlter.substring(with: colMatch.range(at: 1)).lowercased()
                    cols.insert(colName)
                }
                if !cols.isEmpty {
                    tables[tableName] = Table(columns: cols)
                }

                var tableEnums = enums[tableName] ?? [:]
                for (col, vals) in checkInConstraints(in: alterBody) {
                    tableEnums[col] = vals
                }
                if !tableEnums.isEmpty {
                    enums[tableName] = tableEnums
                }
            }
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
            let line = clause.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            let lowered = line.lowercased()
            if lowered.hasPrefix("constraint ")
                || lowered.hasPrefix("primary key")
                || lowered.hasPrefix("unique ")
                || lowered.hasPrefix("unique(")
                || lowered.hasPrefix("check ")
                || lowered.hasPrefix("check(")
                || lowered.hasPrefix("foreign key") {
                continue
            }
            guard let name = line.split(whereSeparator: { $0.isWhitespace }).first else { continue }
            let column = String(name).trimmingCharacters(in: CharacterSet(charactersIn: ","))
            if column.range(of: #"^[a-z_][a-z0-9_]*$"#, options: .regularExpression) != nil {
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
