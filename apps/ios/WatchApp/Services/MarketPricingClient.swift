import Foundation

protocol MarketPricingReading: Sendable {
    func latestEstimate(catalogID: String?, brand: String?, model: String?, reference: String?) async -> MarketPriceEstimate?
    func dailyCurve(referenceID: String, from: Date?) async -> [WatchPriceDaily]
}

/// Read-only PostgREST client for cached `watch_price_daily`. Writes stay on the server.
actor MarketPricingClient: MarketPricingReading {
    private let configuration: SupabaseConfiguration
    private let session: URLSession
    private let decoder: JSONDecoder

    init(configuration: SupabaseConfiguration, urlSession: URLSession = .shared) {
        self.configuration = configuration
        self.session = urlSession
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            if let date = MarketPricingClient.parseDate(raw) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date \(raw)")
        }
        self.decoder = decoder
    }

    func latestEstimate(
        catalogID: String?,
        brand: String?,
        model: String?,
        reference: String?
    ) async -> MarketPriceEstimate? {
        do {
            if let remote = try await lookupCached(catalogID: catalogID, reference: reference) {
                return remote
            }
            return try await lookupOnDemand(catalogID: catalogID, brand: brand, model: model, reference: reference)
        } catch {
            return nil
        }
    }

    func dailyCurve(referenceID: String, from: Date?) async -> [WatchPriceDaily] {
        var path = "/rest/v1/watch_price_daily?reference_id=eq.\(referenceID)&order=priced_on.asc"
        if let from {
            path += "&priced_on=gte.\(Self.dayString(from))"
        }
        return (try? await get(path: path)) ?? []
    }

    private func lookupCached(catalogID: String?, reference: String?) async throws -> MarketPriceEstimate? {
        let referenceID: String?
        if let catalogID, !catalogID.isEmpty {
            referenceID = catalogID
        } else if let reference, !reference.isEmpty {
            let encoded = reference.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? reference
            let rows: [WatchReference] = try await get(
                path: "/rest/v1/watch_references?reference_number=eq.\(encoded)&select=*&limit=1"
            )
            referenceID = rows.first?.id
        } else {
            referenceID = nil
        }
        guard let referenceID else { return nil }
        let curve = await dailyCurve(referenceID: referenceID, from: nil)
        guard let latest = curve.last else { return nil }
        let series = curve.map { PricePoint(date: $0.pricedOn, valueCents: $0.smoothedCents) }
        return MarketPriceEstimate(
            catalogID: catalogID ?? referenceID,
            referenceNumber: reference ?? referenceID,
            valueCents: latest.smoothedCents,
            series: series,
            source: "market"
        )
    }

    private func lookupOnDemand(
        catalogID: String?,
        brand: String?,
        model: String?,
        reference: String?
    ) async throws -> MarketPriceEstimate? {
        struct Payload: Encodable {
            let action = "lookup"
            let catalog_id: String?
            let brand: String?
            let model: String?
            let reference_number: String?
        }
        struct Latest: Decodable {
            let smoothed_usd: FlexibleDecimal
            let priced_on: String
        }
        struct Point: Decodable {
            let priced_on: String
            let smoothed_usd: FlexibleDecimal
        }
        struct Response: Decodable {
            let latest: Latest?
            let series: [Point]?
            let reference: WatchReference?
        }

        let body = try JSONEncoder().encode(
            Payload(catalog_id: catalogID, brand: brand, model: model, reference_number: reference)
        )
        let response: Response = try await send(
            path: "/functions/v1/market-pricing",
            method: "POST",
            body: body
        )
        guard let latest = response.latest else { return nil }
        let series = (response.series ?? []).compactMap { point -> PricePoint? in
            guard let date = Self.parseDate(point.priced_on) else { return nil }
            return PricePoint(date: date, valueCents: point.smoothed_usd.cents)
        }
        return MarketPriceEstimate(
            catalogID: catalogID ?? response.reference?.id,
            referenceNumber: reference ?? response.reference?.referenceNumber ?? "",
            valueCents: latest.smoothed_usd.cents,
            series: series,
            source: "market"
        )
    }

    private func get<T: Decodable>(path: String) async throws -> T {
        try await send(path: path, method: "GET", body: nil)
    }

    private func send<T: Decodable>(path: String, method: String, body: Data?) async throws -> T {
        guard let url = URL(string: path, relativeTo: configuration.url)?.absoluteURL else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(configuration.anonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(configuration.anonKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw SupabaseBackendError(statusCode: status, code: "http_error", message: "Market pricing request failed.", requestID: nil)
        }
        return try decoder.decode(T.self, from: data)
    }

    private static func dayString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    static func parseDate(_ raw: String) -> Date? {
        if raw.count == 10 {
            let formatter = DateFormatter()
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = "yyyy-MM-dd"
            return formatter.date(from: raw)
        }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: raw) { return date }
        iso.formatOptions = [.withInternetDateTime]
        return iso.date(from: raw)
    }
}

/// PostgREST returns `numeric` as a JSON number or string.
struct FlexibleDecimal: Decodable {
    let cents: Int

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(Double.self) {
            cents = MoneyConverter.dollarsToCents(Decimal(value))
            return
        }
        if let value = try? container.decode(String.self), let cents = MoneyConverter.dollarStringToCents(value) {
            self.cents = cents
            return
        }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected numeric USD")
    }
}

enum MarketPricingSync {
    static func makeDefaultClient() -> MarketPricingClient? {
        guard let configuration = SupabaseConfiguration.current() else { return nil }
        return MarketPricingClient(configuration: configuration)
    }

    static func refreshIdentification(
        _ identification: WatchIdentificationResult,
        client: MarketPricingReading?
    ) async -> WatchIdentificationResult {
        guard let client else { return identification }
        let estimate = await client.latestEstimate(
            catalogID: identification.catalogID,
            brand: identification.brand,
            model: identification.model,
            reference: identification.referenceNumber
        )
        if let estimate {
            MarketPricingCache.store(estimate)
        }
        return MarketPricingResolver.apply(to: identification, estimate: estimate)
    }
}
